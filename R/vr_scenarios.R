# Spec 076 lot 4 : coefficient climatique k_climat et test de crise (spec-lot4.md par. 4 et 5).
# Parametres : inst/extdata/vr_scenarios_parametres.yml (lecteur .vr_scenarios_parametres(), reutilise par
# les missions suivantes : simulation, regret, bilan elargi). La regle de decision est celle du lot 3
# (.vr_regle_decision) ; rien de p4_parametres.yml ni de vr_risque_parametres.yml n'est repete.

#' Parameters of the scenario lot of "Valeur & risque" (spec 076, lot 4)
#'
#' Reads `inst/extdata/vr_scenarios_parametres.yml` (provisional) and applies an
#' optional override, as [p4_parametres()] does.
#'
#' @param fichier Path of a parameter file, or `NULL` for the packaged one.
#' @param surcharge Named list merged over the file (a `p4` element is ignored here).
#' @return A named list.
#' @keywords internal
#' @noRd
.vr_scenarios_parametres <- function(fichier = NULL, surcharge = NULL) {
  if (is.null(fichier)) fichier <- system.file("extdata", "vr_scenarios_parametres.yml", package = "nemeton")
  if (!nzchar(fichier) || !file.exists(fichier)) {
    cli::cli_abort("Scenario parameter file not found: {.file {fichier}}.",
                   class = "nemeton_vr_scenarios_parametres_invalides")
  }
  p <- yaml::read_yaml(fichier)
  if (!is.null(surcharge)) p <- .p4_fusionner(p, surcharge[setdiff(names(surcharge), "p4")])
  p
}

# Une valeur du yml est un scalaire ou {valeur:, statut:}.
.vr_sv <- function(x) if (is.list(x) && !is.null(x$valeur)) x$valeur else x
.vr_sv_statut <- function(x) if (is.list(x) && !is.null(x$statut)) as.character(x$statut) else NA_character_

#' Climate growth coefficient `k_climat` (spec 076, lot 4)
#'
#' Scales the growth in value `delta` by `k_climat` (`delta_k = k_climat * delta`)
#' and re-reads the decision rule of lot 3 (the same function as
#' [risque_valeur()]) and the net rotation time. `k_climat` touches growth only:
#' neither prices, nor `lambda`, nor `d`. In the `reference` mode the scaling is
#' exact (`delta` is proportional to growth); it is also applied to a measured
#' `delta`, as a projection of future growth. The production in volume
#' (`P_k = k_climat * P`, column `production` when present) is an
#' **approximation**: recruitment, which does not depend on growth, is not
#' scaled.
#'
#' @param x Data frame, one row per case: `capital` (Vc, EUR/ha), `gain_valeur`
#'   (delta, EUR/ha/yr), `pertes_retirees` (losses not already in delta,
#'   EUR/ha/yr), `r` (required rate), `seuil_decision`; optional `mode_delta`,
#'   `production` (m3/ha/yr), `lecture` (decision when the gap is below the
#'   threshold: `recolter` by default), `decision_lot3` and `ecart_lot3` (the decision and
#'   gap of [risque_valeur()] on the same inputs, checked at `k_climat = 1`).
#' @param k_climat Non-negative number, 1 by default. Above 1 is accepted
#'   (`indicatif`, reason `k_superieur_a_1`); negative, `NA` or non finite is an
#'   error of class `nemeton_vr_k_invalide`.
#' @param mode_delta Mode of delta; `NULL` = column `mode_delta` of `x`.
#' @return A list: `valeurs` (`k_climat`, `delta_k`, `ecart`, `decision`,
#'   `T_net`, `k_capitaliser`, `k_recolter`, `P_k`), `statut`,
#'   `indicatif_raisons`, `hypotheses`, `controle`.
#' @export
coefficient_climatique <- function(x, k_climat = 1, mode_delta = NULL) {
  if (!is.data.frame(x)) cli::cli_abort("{.arg x} must be a data frame.", class = "nemeton_vr_k_invalide")
  if (!is.numeric(k_climat) || length(k_climat) != 1L || !is.finite(k_climat) || k_climat < 0) {
    cli::cli_abort("{.arg k_climat} must be a finite number >= 0.", class = "nemeton_vr_k_invalide")
  }
  col <- function(nom, defaut = NA_real_) if (nom %in% names(x)) as.numeric(x[[nom]]) else rep(defaut, nrow(x))
  vc <- col("capital"); delta <- col("gain_valeur"); pertes <- col("pertes_retirees")
  r <- col("r"); seuil <- col("seuil_decision")
  raisons <- character()
  if (anyNA(seuil)) {                                     # seuil de P4 par defaut, dit
    seuil[is.na(seuil)] <- p4_parametres()$seuil_decision
    raisons <- c(raisons, "seuil_decision_defaut")
  }
  if (anyNA(r)) raisons <- c(raisons, "r_absent")
  mode <- if (!is.null(mode_delta)) rep(as.character(mode_delta), nrow(x)) else
    if ("mode_delta" %in% names(x)) as.character(x$mode_delta) else rep(NA_character_, nrow(x))
  lecture <- if ("lecture" %in% names(x)) as.character(x$lecture) else rep("recolter", nrow(x))
  vc_ok <- !is.na(vc) & vc > 0
  vc[!vc_ok] <- NA_real_

  if (k_climat > 1) raisons <- c(raisons, "k_superieur_a_1")
  if (any(is.na(delta))) raisons <- c(raisons, "delta_absent")
  if (any(is.na(pertes))) raisons <- c(raisons, "pertes_retirees_absentes")
  if (any(!vc_ok)) raisons <- c(raisons, "capital_nul")

  delta_k <- k_climat * delta
  net <- delta_k - pertes                                  # gain net de pertes, EUR/ha/yr
  ecart <- net / vc - r                                    # lot 3, 4.2 et 4.4
  decision <- unname(.vr_regle_decision(ecart, seuil, lecture))
  # Temps de rotation net : Vc / (k delta - pertes), infini (NA, jamais 0) si le gain net est nul ou negatif
  t_net <- ifelse(!is.na(net) & vc_ok & net > 0, vc / net, NA_real_)
  if (any(!is.na(net) & net <= 0)) raisons <- c(raisons, "rotation_infinie")
  # Valeurs de k qui font basculer la decision (formules fermees, spec 4)
  k_cap <- ifelse(!is.na(delta) & delta > 0, (r * vc + pertes + seuil * vc) / delta, NA_real_)
  k_rec <- ifelse(!is.na(delta) & delta > 0, (r * vc + pertes - seuil * vc) / delta, NA_real_)
  if (any(!is.na(delta) & delta <= 0)) raisons <- c(raisons, "gain_nul")
  p_k <- if ("production" %in% names(x)) k_climat * as.numeric(x$production) else rep(NA_real_, nrow(x))

  # Controle : a k = 1, l'ecart et la decision doivent etre ceux de risque_valeur() (lot 3). Ils sont lus de
  # colonnes facultatives de `x` (`decision_lot3`, `ecart_lot3`, p. ex. risque$decision$central et
  # risque$decision$ecart$central) ; sans elles, ou k different de 1, le controle est NA (non verifiable).
  k_egal_1 <- NA
  if (k_climat == 1 && any(c("decision_lot3", "ecart_lot3") %in% names(x))) {
    ok <- TRUE
    if ("decision_lot3" %in% names(x)) ok <- ok && identical(decision, as.character(x$decision_lot3))
    if ("ecart_lot3" %in% names(x)) ok <- ok && isTRUE(all.equal(ecart, as.numeric(x$ecart_lot3), tolerance = 1e-9))
    k_egal_1 <- ok
  }
  raisons <- unique(raisons)
  list(
    valeurs = list(k_climat = k_climat, delta_k = delta_k, ecart = ecart, decision = decision, T_net = t_net,
                   k_capitaliser = k_cap, k_recolter = k_rec, P_k = p_k),
    statut = if (length(raisons)) "indicatif" else "complet",
    indicatif_raisons = raisons,
    hypotheses = c(
      "k_climat ne touche que la croissance : ni les prix, ni lambda, ni d (al\u00e9as ind\u00e9pendants, probabilit\u00e9s constantes)",
      "delta_k = k_climat * delta : exact en mode r\u00e9f\u00e9rence, projection de la croissance \u00e0 venir en mode mesur\u00e9",
      "P_k = k_climat * P : approximation (le recrutement, ind\u00e9pendant de la croissance, n'est pas mis \u00e0 l'\u00e9chelle)"),
    controle = list(mode_delta = mode, k_egal_1_redonne_lot3 = k_egal_1))
}

#' Crisis test: a disaster and a price drop at the same time (spec 076, lot 4)
#'
#' A disaster of hazard `a` (share `d` of the capital) and a drop `pi` of the
#' price of the remaining sound wood, lasting `duree_pi` years. The physical
#' loss (`d * Vc`) and the effect of prices (`(1 - d) * pi * Vc`, latent, not
#' realised if one does not sell) are returned **separately and never added**;
#' their sum without double counting, `Vc (d + pi - d pi)`, is only a check, in
#' `controle`. `pi` bears on the sound wood left only: the price of storm-felled
#' or bark-beetle wood is already in `d` (lot 3, discount). The reconstitution
#' time is in value with `d`, at constant prices (D105). The carbon of the disaster is returned
#' here and nowhere else (spec 076, lot 4, D71): all the volume lost leaves the
#' stand, salvaged or not.
#'
#' @param ugf Data frame, one row per species group (column `essence`: `epicea`,
#'   `sapin`, `hetre`, `chene`, `resineux_autres`, ...) of the same UGF:
#'   `capital` (EUR/ha, constant prices), `gain_valeur` (EUR/ha/yr), `R1_norm`
#'   to `R5_norm` as in P4. A species outside `pi_par_groupe` takes `pi_crise`.
#' @param alea Hazard name (`incendie`, `tempete`, `secheresse_sanitaire`,
#'   `abroutissement`); `NULL` = the one with the largest loss (a tie goes to the
#'   order of P4). Without `alea` and without `parametres$d`, the choice is made.
#' @param pi Price drop in `[0, 1]`: a number (all species) or a vector named by
#'   species; `NULL` = defaults of the parameter file.
#' @param duree_pi Years of the price drop; `NULL` = `duree_pi_ans`.
#' @param annee_crise Year of the disaster in the horizon; `NULL` = file.
#' @param stock_carbone Carbon stock (tC/ha) **at the date of the disaster**, optional.
#' @param prix_carbone EUR per tCO2, optional (it does not touch the physical stock).
#' @param parametres `NULL` or a list merged over `vr_scenarios_parametres.yml`;
#'   `d` and `part_perdue_volume` inject the share lost (in value, in volume; the volume
#'   share serves the carbon only),
#'   a `p4` element is passed to [p4_parametres()].
#' @return A list: `valeurs` (`alea`, `portee`, `d`, `pi`, `duree_pi`,
#'   `annee_crise`, `perte_physique`, `effet_des_cours`, `manque_a_gagner_cours`,
#'   `T_reconstitution`, `annees_de_gain_perdues_physique`,
#'   `annees_de_gain_perdues_cours`, `delta_choc` (`pendant`, `apres`),
#'   `sensibilite_duree_pi`, `carbone`), `statut`, `indicatif_raisons`,
#'   `hypotheses`, `controle` (`perte_instantanee`).
#' @export
test_de_crise <- function(ugf, alea = NULL, pi = NULL, duree_pi = NULL, annee_crise = NULL,
                          stock_carbone = NULL, prix_carbone = NULL, parametres = NULL) {
  if (!is.data.frame(ugf) || !nrow(ugf)) cli::cli_abort("{.arg ugf} must be a non-empty data frame.",
                                                         class = "nemeton_vr_crise_ugf")
  n <- nrow(ugf)
  p4 <- p4_parametres(surcharge = if (is.list(parametres)) parametres$p4 else NULL)
  vp <- .vr_scenarios_parametres(surcharge = if (is.list(parametres)) parametres else NULL)
  base <- .vr_scenarios_parametres()
  raisons <- character()
  if (isTRUE(vp$provisoire)) raisons <- c(raisons, "parametres_provisoires")

  surcharge_de <- function(nom) is.list(parametres) && !is.null(parametres[[nom]])
  vc <- .p4_colonne_valeur(ugf, "capital", "p4_capital")
  delta <- .p4_colonne_valeur(ugf, "gain_valeur", "p4_gain_valeur")
  if (anyNA(vc)) {
    na <- NA_real_
    return(list(valeurs = list(alea = if (is.null(alea)) NA_character_ else as.character(alea), portee = NA_character_,
                               d = na, pi = na, duree_pi = na, annee_crise = na, perte_physique = na,
                               effet_des_cours = na, manque_a_gagner_cours = na, T_reconstitution = na,
                               annees_de_gain_perdues_physique = na, annees_de_gain_perdues_cours = na,
                               delta_choc = list(pendant = na, apres = na), sensibilite_duree_pi = NULL,
                               carbone = NULL),
                statut = "indicatif", indicatif_raisons = unique(c(raisons, "capital_absent")),
                hypotheses = character(), controle = list()))
  }

  # --- d : injecte, ou celui de l'alea (impose, ou de plus grande perte, egalite a l'ordre de P4) ----------
  d_inj <- if (is.list(parametres)) parametres$d else NULL
  nom_alea <- NA_character_
  if (is.null(d_inj)) {
    dm <- .p4_dommages(ugf, p4)
    if (is.null(alea)) {
      perte <- vapply(dm, function(v) sum(v * vc), numeric(1))
      if (all(is.na(perte))) cli::cli_abort("No hazard can be evaluated: the {.field R*_norm} columns are missing.",
                                            class = "nemeton_vr_crise_alea")
      m <- max(perte, na.rm = TRUE)
      nom_alea <- names(perte)[which(!is.na(perte) & perte >= m - 1e-9 * abs(m))[1L]]
    } else {
      nom_alea <- as.character(alea)
      if (!nom_alea %in% names(dm)) cli::cli_abort("Unknown hazard {.val {nom_alea}}.", class = "nemeton_vr_crise_alea")
    }
    d <- dm[[nom_alea]]
    if (anyNA(d)) cli::cli_abort("Hazard {.val {nom_alea}} has no score in {.arg ugf}.", class = "nemeton_vr_crise_alea")
  } else {
    d <- rep(as.numeric(d_inj), length.out = n)
    if (!is.null(alea)) nom_alea <- as.character(alea)
  }
  if (anyNA(d) || any(d < 0 | d > 1)) cli::cli_abort("{.field d} must lie in [0, 1].", class = "nemeton_vr_crise_d")
  portee <- if (!is.na(nom_alea) && nom_alea %in% names(p4$aleas)) as.character(p4$aleas[[nom_alea]]$portee) else NA_character_

  # --- pi : donne (scalaire ou nomme), sinon defauts par groupe puis scalaire ---------------------------
  essence <- if ("essence" %in% names(ugf)) as.character(ugf$essence) else rep(NA_character_, n)
  defaut_pi <- function(e) {
    g <- if (!is.na(e)) vp$pi_par_groupe[[e]] else NULL
    # une valeur surchargee par l'utilisateur n'est pas provisoire : statut surcharge
    if (is.null(g)) list(v = as.numeric(.vr_sv(vp$pi_crise)),
                         s = if (surcharge_de("pi_crise")) "surcharge" else .vr_sv_statut(vp$pi_crise))
    else list(v = as.numeric(.vr_sv(g)),
              s = if (!is.null(parametres$pi_par_groupe[[e]])) "surcharge" else .vr_sv_statut(g))
  }
  pi_v <- numeric(n); provisoire_pi <- FALSE
  for (i in seq_len(n)) {
    if (!is.null(pi) && is.null(names(pi))) {
      if (length(pi) != 1L) cli::cli_abort("An unnamed {.arg pi} must be a single number; name it by species otherwise.",
                                           class = "nemeton_vr_crise_pi")
      pi_v[i] <- as.numeric(pi[[1L]])
    } else if (!is.null(pi) && !is.na(essence[i]) && essence[i] %in% names(pi)) {
      pi_v[i] <- as.numeric(pi[[essence[i]]])
    } else {
      z <- defaut_pi(essence[i]); pi_v[i] <- z$v
      if (!z$s %in% c("source", "surcharge")) provisoire_pi <- TRUE
    }
  }
  if (anyNA(pi_v) || any(pi_v < 0 | pi_v > 1)) cli::cli_abort("{.arg pi} must lie in [0, 1].", class = "nemeton_vr_crise_pi")
  if (provisoire_pi) raisons <- c(raisons, "pi_provisoire")

  duree <- if (!is.null(duree_pi)) as.numeric(duree_pi) else as.numeric(.vr_sv(vp$duree_pi_ans))
  if (is.null(duree_pi) && !surcharge_de("duree_pi_ans") && !identical(.vr_sv_statut(vp$duree_pi_ans), "source")) raisons <- c(raisons, "duree_pi_provisoire")
  an_crise <- if (!is.null(annee_crise)) annee_crise else vp$annee_crise
  if (!is.finite(duree) || duree < 0) cli::cli_abort("{.arg duree_pi} must be >= 0.", class = "nemeton_vr_crise_pi")

  # --- composantes, separees ----------------------------------------------------------------------------
  vc_tot <- sum(vc)
  perte_phys <- sum(d * vc)
  effet <- sum((1 - d) * pi_v * vc)
  delta_ok <- !anyNA(delta)
  d_tot <- sum(delta)
  delta_apres <- if (delta_ok) sum((1 - d) * delta) else NA_real_
  delta_pend <- if (delta_ok) sum((1 - d) * (1 - pi_v) * delta) else NA_real_
  mag <- if (delta_ok) sum((1 - d) * delta * pi_v) * duree else NA_real_
  t_rec <- NA_real_; a_phys <- NA_real_; a_cours <- NA_real_
  if (!delta_ok) {
    raisons <- c(raisons, "delta_absent")
  } else if (all(d >= 1)) {
    raisons <- c(raisons, "capital_nul")                       # d = 1 : plus de capital a reconstituer
  } else if (delta_apres <= 0) {
    raisons <- c(raisons, "gain_nul")
  } else {
    t_rec <- perte_phys / delta_apres
  }
  if (delta_ok && d_tot > 0) { a_phys <- perte_phys / d_tot; a_cours <- effet / d_tot }

  sens <- if (is.list(vp$duree_pi_ans) && !is.null(vp$duree_pi_ans$sensibilite)) vp$duree_pi_ans$sensibilite else
    base$duree_pi_ans$sensibilite
  sens_tab <- if (!is.null(sens) && delta_ok) data.frame(
    duree_pi = as.numeric(unlist(sens)),
    manque_a_gagner_cours = sum((1 - d) * delta * pi_v) * as.numeric(unlist(sens))) else NULL

  # --- carbone du sinistre (D71) : ici seulement ---------------------------------------------------------
  carbone <- NULL
  if (!is.null(prix_carbone) && (!is.numeric(prix_carbone) || length(prix_carbone) != 1L || !is.finite(prix_carbone) ||
                                  prix_carbone < 0)) {
    cli::cli_abort("{.arg prix_carbone} must be a finite number >= 0.", class = "nemeton_vr_prix_invalide")
  }
  if (!is.null(stock_carbone) && (length(stock_carbone) != 1L || is.na(stock_carbone))) {
    raisons <- c(raisons, "stock_carbone_absent")
  } else if (!is.null(stock_carbone)) {
    pv <- if (is.list(parametres)) parametres$part_perdue_volume else NULL
    if (is.null(pv)) {
      if (!is.na(nom_alea) && nom_alea %in% names(p4$aleas)) {
        pv <- p4$aleas[[nom_alea]]$part_perdue
        raisons <- c(raisons, "part_perdue_borne_haute")
      } else {                                                # d injecte, aleas inconnu : d en valeur, dit
        pv <- sum(d * vc) / vc_tot
        raisons <- c(raisons, "part_perdue_volume_absente_d_utilise")
      }
    }
    dc <- -as.numeric(pv) * as.numeric(stock_carbone)           # tC/ha, a la date du sinistre
    carbone <- list(part_perdue_volume = as.numeric(pv), dC_tC_ha = dc, dC_tCO2_ha = dc * 44 / 12,
                    valeur_eur_ha = if (is.null(prix_carbone)) NA_real_ else dc * 44 / 12 * as.numeric(prix_carbone))
  }

  raisons <- unique(raisons)
  list(
    valeurs = list(alea = nom_alea, portee = portee, d = perte_phys / vc_tot, pi = pi_v, duree_pi = duree,
                   annee_crise = an_crise, perte_physique = perte_phys, effet_des_cours = effet,
                   manque_a_gagner_cours = mag, T_reconstitution = t_rec,
                   annees_de_gain_perdues_physique = a_phys, annees_de_gain_perdues_cours = a_cours,
                   delta_choc = list(pendant = delta_pend, apres = delta_apres),
                   sensibilite_duree_pi = sens_tab, carbone = carbone),
    statut = if (length(raisons)) "indicatif" else "complet",
    indicatif_raisons = raisons,
    hypotheses = c(
      "pi ne porte que sur le bois sain restant : le prix des bois chablis ou scolyt\u00e9s est d\u00e9j\u00e0 dans d",
      "pi est temporaire (duree_pi ans) ; la reconstitution du prix est plus longue que le creux observ\u00e9",
      "perte physique et effet des cours sont s\u00e9par\u00e9s, jamais additionn\u00e9s ; l'effet des cours est latent, non r\u00e9alis\u00e9 si l'on ne vend pas",
      "T_reconstitution est en valeur avec d, \u00e0 prix constants, sans nouveau sinistre (D105)",
      "carbone : tout le volume sinistr\u00e9 quitte le peuplement, r\u00e9cup\u00e9r\u00e9 ou non ; devenir du bois r\u00e9cup\u00e9r\u00e9 hors p\u00e9rim\u00e8tre"),
    controle = list(perte_instantanee = perte_phys + effet,
                    perte_instantanee_formule = sum(vc * (d + pi_v - d * pi_v))))
}

#' Price-drop group of a species code (spec 076, lot 4, D112)
#'
#' Maps the species codes of the BD Foret rules (`.BDFORET_ESSENCE_RULES`) and of
#' the P4 reference to the group of `pi_par_groupe` of `vr_scenarios_parametres.yml`
#' (`epicea`, `sapin`, `hetre`, `chene`, `resineux_autres`). The table is data
#' (`inst/extdata/vr_groupes_pi.csv`). A code outside the table, or without a
#' group of its own (`BROADLEAF_GENUS`, `CASA`, `POSP`), gives `NA`: the caller
#' then applies the provisional `pi` with its reason; nothing is invented.
#'
#' @param code Character vector of species codes (upper-cased before use).
#' @return Character vector of the same length: the group, or `NA`.
#' @export
vr_groupe_pi <- function(code) {
  tab <- utils::read.csv(system.file("extdata", "vr_groupes_pi.csv", package = "nemeton"),
                         stringsAsFactors = FALSE, na.strings = c("", "NA"))
  code <- toupper(as.character(code))
  g <- tab$groupe[match(code, tab$code)]
  g[is.na(code)] <- NA_character_
  g
}
