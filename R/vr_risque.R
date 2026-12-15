# Spec 076 lot 3 : risque_valeur() -- lambda, d, ell par alea, perte si sinistre, regle de decision en
# fourchette, calage sur la mortalite IFN (multiplicateur k). Constantes dans vr_risque_parametres.yml.
# Les fonctions de P4 sont reutilisees (.p4_dommages, p4_parametres), pas recodees.

#' Parameters of the risk lot of "Valeur & risque" (spec 076, lot 3)
#'
#' Reads `inst/extdata/vr_risque_parametres.yml` (provisional starting values,
#' none of them sourced) and applies an optional override.
#'
#' @param fichier Path of a parameter file, or `NULL` for the packaged one.
#' @param surcharge Named list merged over the file.
#' @return A named list.
#' @keywords internal
#' @noRd
.vr_risque_parametres <- function(fichier = NULL, surcharge = NULL) {
  if (is.null(fichier)) fichier <- system.file("extdata", "vr_risque_parametres.yml", package = "nemeton")
  if (!nzchar(fichier) || !file.exists(fichier)) {
    cli::cli_abort("Risk parameter file not found: {.file {fichier}}.",
                   class = "nemeton_vr_risque_parametres_invalides")
  }
  p <- yaml::read_yaml(fichier)
  if (!is.null(surcharge)) p <- .p4_fusionner(p, surcharge)
  p
}

# Regle de decision du lot 3 (4.4) : une seule definition, reutilisee par le lot 4 (coefficient_climatique).
.vr_regle_decision <- function(e, seuil, lecture) {
  ifelse(is.na(e), NA_character_, ifelse(e > seuil, "capitaliser", ifelse(e >= -seuil, "equilibre", lecture)))
}

# Valeur par defaut d'un parametre des fonctions ifn_*() : le yml du lot 3 est la source unique.
.vr_param_ifn <- function(nom) {
  vp <- .vr_risque_parametres()
  if (identical(nom, "branches_mortes_codes")) return(as.character(0:vp$branches_mortes_max))
  vp[[nom]]
}

# Vecteur nomme (une UGF) ou matrice (plusieurs).
.vr_collapse <- function(m, ids) {
  if (nrow(m) == 1L) return(m[1L, ])
  rownames(m) <- ids
  m
}

# Code d'essence de l'UGF -> code ESPAR, par les referentiels du paquet (D90) : un code deja ESPAR passe tel
# quel ; sinon code_p4 (p4_prix_essences.csv), code_p1 (ifn_espar_correspondance.csv), puis la table
# d'alias vr_essence_espar.csv. NA si aucune correspondance (jamais de code invente).
.vr_essence_espar <- function(code) {
  code <- as.character(code)
  if (!length(code) || is.na(code[1L]) || !nzchar(code[1L])) return(NA_character_)
  code <- code[1L]
  ifn <- .p4_lire_csv("ifn_espar_correspondance.csv")
  if (code %in% ifn$espar) return(code)
  p4 <- .p4_lire_csv("p4_prix_essences.csv")
  if (code %in% p4$code_p4) return(p4$espar[match(code, p4$code_p4)])
  if (code %in% ifn$code_p1) return(ifn$espar[match(code, ifn$code_p1)])
  al <- .p4_lire_csv("vr_essence_espar.csv")
  if (code %in% al$code) return(al$espar[match(code, al$code)])
  NA_character_
}

# Moyenne ponderee par n_placettes de lignes de mortalite d'une meme essence (niveau voulu, dit dans `niveau`).
.vr_agreger_mortalite <- function(m, niveau) {
  m <- m[!duplicated(m[, intersect(c("niveau", "m_fond", "m_cata", "n_placettes"), names(m)), drop = FALSE]), , drop = FALSE]
  w <- if ("n_placettes" %in% names(m)) as.numeric(m$n_placettes) else rep(1, nrow(m))
  if (anyNA(w) || sum(w) <= 0) w <- rep(1, nrow(m))
  moy <- function(x) if (is.null(x)) NA_real_ else sum(w * x) / sum(w)   # NA si une ligne est NA
  out <- m[1L, , drop = FALSE]
  for (col in intersect(c("m_fond", "m_cata", "m_cata_ic_bas", "m_cata_ic_haut", "r_ref"), names(m))) out[[col]] <- moy(m[[col]])
  if ("n_placettes" %in% names(m)) out$n_placettes <- sum(w)
  if ("ser" %in% names(out)) out$ser <- NA_character_
  out$niveau <- paste0(niveau, "_agrege")
  if ("niveau_fond" %in% names(out)) out$niveau_fond <- paste0(niveau, "_agrege")
  out
}

# Ligne de la mortalite pour une essence (codes candidats, ESPAR d'abord) et une SER (D91).
# La SER de la foret choisit la ligne. SER inconnue ou absente de la sortie : la ligne GRECO si la GRECO est
# connue, sinon la ligne nationale (rendue par ifn_mortalite() ou, a defaut, moyenne ponderee par n_placettes
# des lignes de la sortie) ; jamais la SER d'une autre region. Sans colonne `ser` dans la mortalite : parmi les
# lignes de l'essence, UNE seule est prise, celle du niveau le plus fin (ordre ser, greco, national, groupe ;
# niveau absent ou autre = dernier rang) puis, a rang egal, celle de plus grand n_placettes (NA = 0) ; en cas
# d'egalite, la premiere dans l'ordre de la sortie. Aucune moyenne ni agregation dans ce cas. Rend list(ligne, ser_inconnue).
.vr_ligne_mortalite <- function(mortalite, essences, ser = NA_character_, greco = NA_character_) {
  vide <- list(ligne = NULL, ser_inconnue = FALSE)
  essences <- unique(essences[!is.na(essences) & nzchar(essences)])
  if (is.null(mortalite) || !length(essences) || !"essence" %in% names(mortalite)) return(vide)
  ser <- toupper(ser); greco <- toupper(greco)       # SER et GRECO en majuscules avant toute deduction
  m <- NULL
  for (e in essences) {
    m <- mortalite[!is.na(mortalite$essence) & as.character(mortalite$essence) == e, , drop = FALSE]
    if (nrow(m)) break
  }
  if (is.null(m) || !nrow(m)) return(vide)
  niv <- if ("niveau" %in% names(m)) tolower(as.character(m$niveau)) else rep(NA_character_, nrow(m))
  npl <- if ("n_placettes" %in% names(m)) m$n_placettes else rep(0, nrow(m))
  npl[is.na(npl)] <- 0
  if (!"ser" %in% names(m)) {
    rang <- match(niv, c("ser", "greco", "national", "groupe")); rang[is.na(rang)] <- 5L
    return(list(ligne = m[order(rang, -npl)[1L], , drop = FALSE], ser_inconnue = FALSE))
  }
  if (!is.na(ser)) {
    s <- m[!is.na(m$ser) & toupper(as.character(m$ser)) == ser, , drop = FALSE]
    if (nrow(s)) return(list(ligne = s[1L, , drop = FALSE], ser_inconnue = FALSE))
  }
  # SER inconnue ou absente de la sortie
  if (is.na(greco) && !is.na(ser) && grepl("^[A-K][0-9]{2}$", ser)) greco <- substr(ser, 1L, 1L)   # la lettre de la SER est sa GRECO
  if (!is.na(greco)) {
    g <- m[!is.na(m$ser) & substr(as.character(m$ser), 1L, 1L) == greco, , drop = FALSE]
    gn <- niv[!is.na(m$ser) & substr(as.character(m$ser), 1L, 1L) == greco]
    if (any(gn == "greco", na.rm = TRUE)) return(list(ligne = g[which(gn == "greco")[1L], , drop = FALSE], ser_inconnue = TRUE))
    if (nrow(g)) return(list(ligne = .vr_agreger_mortalite(g, "greco"), ser_inconnue = TRUE))
  }
  if (any(niv == "national", na.rm = TRUE)) return(list(ligne = m[which(niv == "national")[1L], , drop = FALSE], ser_inconnue = TRUE))
  list(ligne = .vr_agreger_mortalite(m, "national"), ser_inconnue = TRUE)
}

#' Risk of a forest: lambda, d, loss given a disaster and the decision rule (spec 076, lot 3)
#'
#' For each management unit (UGF) and each hazard, `lambda` is the yearly
#' probability of a disaster (`p_max` of [p4_parametres()]), `d` the share of the
#' capital a disaster takes away (`part_perdue * (1 - R/100)`, as in P4) and
#' `ell = lambda * d` the expected yearly loss as a share of the capital. The
#' decision rule compares `delta / Vc` with `r` plus the losses not already in
#' `delta` (spec 076 lot 3, section 4.4), for the low, central and high bounds of
#' `ell`.
#'
#' **Calibration on the IFN.** With `mortalite` (the output of [ifn_mortalite()],
#' used as is), the hazards `tempete` and `secheresse_sanitaire` are scaled by a
#' multiplier `k = m_cata / sum(p_max * part_perdue * (1 - R_ref/100))`, then
#' `ell = k * p_max * part_perdue * (1 - R/100)` with the R of the UGF. The
#' interval of `m_cata` carried by `k` is the only range after calibration.
#'
#' *Species.* The species code of the UGF is first translated to an ESPAR code
#' with the package tables (a code already ESPAR is kept; else `code_p4` of
#' `p4_prix_essences.csv`, `code_p1` of `ifn_espar_correspondance.csv`, then
#' the aliases of `vr_essence_espar.csv`, where `CHSE` = ESPAR 03); a code that
#' is not translated is still looked up as it is in `mortalite`. A code with no
#' line at all is not calibrated (P4 `ell` kept, reasons `calage_absent` and
#' `essence_sans_correspondance`, status `indicatif`).
#'
#' *Row of `mortalite`.* The `ser` of the UGF picks the row. A SER that is
#' unknown or absent from the output (reason `ser_inconnue`) takes the GRECO row
#' when the GRECO is known (column `greco` of `ugf`, else the letter of a SER
#' code such as `A11`), else the national row; never the SER of another region.
#' When the output holds only SER rows, they are averaged weighted by
#' `n_placettes` and `niveau` says it (`greco_agrege`, `national_agrege`). Without
#' a `ser` column in `mortalite`, the finest level then the most plots. For a
#' mixed UGF (list column `composition`, `essence` and `part_capital`), `k` is
#' the mean weighted by the share of capital. `m_fond` is never counted in a
#' hazard (it is withdrawn from `delta` in the `reference` mode only; without
#' `m_fond`, nothing is withdrawn and the decision is not `NA`). Without
#' `mortalite`, no hazard is calibrated (reason `ifn_mortalite_absente`).
#'
#' **Hazards.** The four hazards of P4 enter `ell` and the decision, including
#' `abroutissement` (not calibrated); it is excluded by default only from the
#' rotation (`aleas_rotation`, spec 4.9), a later mission.
#'
#' **Mode of `delta`** (column `mode_delta` of `ugf`, default `p4`): `p4`,
#' `reference`, `mesure_avec_sinistres`, `mesure_sans_sinistres`; the losses
#' withdrawn follow the table of section 4.4.
#'
#' **Calibration on the claims (mission 251).** `calage_sommier` gives the observed
#' severity `d_obs` (per event, `perte_totale / (Vc_avant x S)`, forest scale for a
#' systemic hazard), the observed frequency of a localised hazard (UGF-years hit /
#' observed, Garwood interval), the Buhlmann credibility (`k_freq`, `k_sev`) and
#' `s_obs`. It needs `annees_observees` (else `periode_observation_absente`) and the
#' losses of `bilan`. It is **returned, not injected** into `ell` nor the decision
#' (`statut` says `calage_non_injecte_dans_ell`).
#'
#' @param ugf Data frame, one row per UGF: `id_ugf`, `vocation`, `capital` (Vc,
#'   EUR/ha), `gain_valeur` (delta, EUR/ha/yr), `surface_ha`, `R1_norm` to
#'   `R4_norm`; optional `essence`, `ser` (upper-cased before use; lower case
#'   accepted), `greco` (else the letter of the SER), `composition`, `mode_delta`.
#'   (`p4_capital` and `p4_gain_valeur` are read when `capital` / `gain_valeur`
#'   are absent.)
#' @param production Production in volume (m3/ha/yr): a list with `central` (or `production_m3_ha_an`),
#'   optional `bas`/`haut`; read only for the `volume` element. The column `production_m3_ha_an` of `ugf`
#'   takes precedence. Anything else is ignored.
#' @param bilan Output of [bilan_valeur_risque()] on the same package: its `sinistres` table
#'   gives the loss of each claim (`perte_totale_eur`).
#' @param sinistres Path of a flux package 1.1, or the result of [lire_paquet_flux()], with its
#'   `sinistres` resource (claims). Gives `calage_sommier` (Buhlmann credibility, Garwood
#'   interval). The calibration is returned, not injected into `ell` nor the decision.
#' @param mortalite Output of [ifn_mortalite()] (columns `essence`, `m_fond`,
#'   `m_cata`, `m_cata_ic_bas`, `m_cata_ic_haut`, `niveau`, optional `r_ref`),
#'   or `NULL`.
#' @param parametres `NULL`, a path, or a list merged over
#'   `vr_risque_parametres.yml` (a `p4` element is passed to [p4_parametres()]).
#' @param taux_proprietaire Owner rate `r`; `NULL` = the `taux_exige` of the
#'   vocation (the decision is then that of P4).
#' @param statut_foret,date_calcul Recorded in the output.
#' @return A list: `lambda`, `d`, `portee` (`systemique` or `localisee` per
#'   hazard, from [p4_parametres()]), `ell` (`bas`, `central`, `haut`),
#'   `perte_si_sinistre`, `perte_si_sinistre_foret`, `perte_attendue_annuelle`
#'   (`bas`, `central`, `haut`), `decision` (`bas`, `central`, `haut`,
#'   `affichee`, `decision_incertaine`, `mode_delta`, `ecart`), `calage` (`k`,
#'   `niveau`, `niveau_fond`, `source`), `calage_sommier`,
#'   `parametres_provisoires`, `statut`, `indicatif_raisons`, `valeur` (`unite =
#'   "EUR"`: capital, gain and losses are in euros, so the simulation of
#'   [simulation_rotation()] is "in value"), `ugf` (data frame
#'   `id_ugf`, `capital`, `surface_ha`, `gain_valeur`, `mode_delta`, kept for
#'   [simulation_rotation()]), `volume` (added 2026-12-15, nothing removed: `unite = "m3_ha"`,
#'   `capital_m3_ha` and `gain_m3_ha_an` per UGF (the production, net of `m_fond` x V in the `reference` mode only, as in value: D120), `perte_m3_ha_si_sinistre`
#'   (`d * V` per UGF and hazard; a named vector for one UGF) and `raison_ugf` (per UGF, `NA` when complete), `part_perdue_volume` per hazard (`NA` = not measured, `d` is then the
#'   upper bound, reason `part_perdue_volume_absente`), `raisons`; the volume of an UGF is `NA` with its
#'   reason when `volume_m3_ha` or the production is missing). For one UGF the
#'   per-hazard results are named vectors, for several a matrix (rows = UGF).
#' @export
risque_valeur <- function(ugf, production = NULL, bilan = NULL, sinistres = NULL, mortalite = NULL,
                          parametres = NULL, taux_proprietaire = NULL, statut_foret = NULL,
                          date_calcul = NULL) {
  if (!is.data.frame(ugf)) cli::cli_abort("{.arg ugf} must be a data frame.", class = "nemeton_vr_risque_ugf")
  n <- nrow(ugf)
  pv <- if (is.list(parametres) && !is.null(parametres$p4)) parametres$p4 else NULL
  p4 <- p4_parametres(surcharge = pv)
  vp <- if (is.character(parametres)) .vr_risque_parametres(fichier = parametres) else
    .vr_risque_parametres(surcharge = if (is.list(parametres)) parametres[setdiff(names(parametres), "p4")] else NULL)
  aleas <- names(p4$aleas)
  calables <- intersect(unlist(vp$aleas_calables), aleas)
  ids <- if ("id_ugf" %in% names(ugf)) as.character(ugf$id_ugf) else as.character(seq_len(n))

  lambda <- vapply(aleas, function(a) p4$aleas[[a]]$p_max, numeric(1))
  d <- as.matrix(.p4_dommages(ugf, p4))                       # n x 4, NA si score absent
  ell_p4 <- sweep(d, 2L, lambda, `*`)

  vc <- .p4_colonne_valeur(ugf, "capital", "p4_capital")
  delta <- .p4_colonne_valeur(ugf, "gain_valeur", "p4_gain_valeur")
  vc_ok <- !is.na(vc) & vc > 0
  vc[!vc_ok] <- NA_real_

  raisons <- character()
  if (isTRUE(p4$provisoire) || isTRUE(vp$provisoire)) raisons <- c(raisons, "lambda_provisoire")

  # --- Calage par multiplicateur sur la mortalite IFN ---------------------------------------------
  central <- ell_p4; bas <- ell_p4 * vp$facteur_ell_bas; haut <- ell_p4 * vp$facteur_ell_haut
  m_fond <- rep(NA_real_, n)
  k_liste <- vector("list", n); niveau_l <- vector("list", n); niveau_fond_l <- vector("list", n)
  r_ref_defaut <- FALSE; calage_manque <- FALSE; ser_inconnue <- FALSE; sans_corresp <- FALSE
  if (is.null(mortalite)) {
    raisons <- c(raisons, "ifn_mortalite_absente")
  } else {
    ess_u <- if ("essence" %in% names(ugf)) as.character(ugf$essence) else rep(NA_character_, n)
    ser_u <- if ("ser" %in% names(ugf)) as.character(ugf$ser) else rep(NA_character_, n)
    gre_u <- if ("greco" %in% names(ugf)) as.character(ugf$greco) else rep(NA_character_, n)
    pm <- vapply(calables, function(a) p4$aleas[[a]]$part_perdue, numeric(1)) * lambda[calables]
    for (i in seq_len(n)) {
      comp <- if ("composition" %in% names(ugf) && is.data.frame(ugf$composition[[i]])) ugf$composition[[i]] else
        data.frame(essence = ess_u[i], part_capital = 1, stringsAsFactors = FALSE)
      part <- comp$part_capital / sum(comp$part_capital)
      ke <- kb <- kh <- mf <- numeric(length(part)); niv <- nf <- rep(NA_character_, length(part))   # NA (jamais "") sans calage
      for (j in seq_along(part)) {
        code <- as.character(comp$essence[j])
        espar <- .vr_essence_espar(code)                      # D90 : ESPAR d'abord, puis le code tel quel
        lm <- .vr_ligne_mortalite(mortalite, c(espar, code), ser_u[i], gre_u[i])
        lg <- lm$ligne
        if (isTRUE(lm$ser_inconnue)) ser_inconnue <- TRUE
        if (is.null(lg) && is.na(espar)) sans_corresp <- TRUE
        if (is.null(lg) || is.na(lg$m_cata)) {
          ke[j] <- kb[j] <- kh[j] <- NA_real_
          mf[j] <- if (is.null(lg)) NA_real_ else lg$m_fond       # m_fond sans m_cata : aleas non cales, fond retire (lot 4)
          next
        }
        rref <- if ("r_ref" %in% names(lg) && !is.na(lg$r_ref)) lg$r_ref else { r_ref_defaut <- TRUE; vp$R_ref }
        denom <- sum(pm * (1 - rref / 100))
        ke[j] <- lg$m_cata / denom
        kb[j] <- if (!is.na(lg$m_cata_ic_bas)) lg$m_cata_ic_bas / denom else NA_real_
        kh[j] <- if (!is.na(lg$m_cata_ic_haut)) lg$m_cata_ic_haut / denom else NA_real_
        mf[j] <- lg$m_fond
        niv[j] <- if ("niveau" %in% names(lg)) as.character(lg$niveau) else NA_character_
        nf[j] <- if ("niveau_fond" %in% names(lg)) as.character(lg$niveau_fond) else NA_character_
      }
      names(ke) <- comp$essence
      k_liste[[i]] <- c(ke, UGF = sum(part * ke))
      niveau_l[[i]] <- stats::setNames(niv, comp$essence); niveau_fond_l[[i]] <- stats::setNames(nf, comp$essence)
      m_fond[i] <- sum(part * mf)
      if (anyNA(ke)) { calage_manque <- TRUE; next }
      kc <- sum(part * ke); kbi <- sum(part * kb); khi <- sum(part * kh)
      for (a in calables) {
        base <- d[i, a] * lambda[[a]]            # p_max * part_perdue * (1 - R/100), R de l'UGF
        central[i, a] <- kc * base
        bas[i, a] <- if (is.na(kbi)) vp$facteur_ell_bas * central[i, a] else kbi * base
        haut[i, a] <- if (is.na(khi)) vp$facteur_ell_haut * central[i, a] else khi * base
      }
    }
    if (calage_manque) raisons <- c(raisons, "calage_absent")
    if (sans_corresp) raisons <- c(raisons, "essence_sans_correspondance")
    if (ser_inconnue) raisons <- c(raisons, "ser_inconnue")
    if (r_ref_defaut) raisons <- c(raisons, "r_ref_provisoire")
  }
  # haut ecrete a d ; bas jamais au-dessus du central
  haut <- pmin(haut, d); bas <- pmin(bas, central)
  haut[is.na(haut) & !is.na(d)] <- NA_real_

  somme <- function(m) rowSums(m)                              # NA si un alea est NA, jamais zero
  s_bas <- somme(bas); s_cen <- somme(central); s_hau <- somme(haut)

  # --- Decision en fourchette ---------------------------------------------------------------------
  mode <- if ("mode_delta" %in% names(ugf)) as.character(ugf$mode_delta) else rep("p4", n)
  mode[is.na(mode)] <- "p4"
  inconnu <- setdiff(unique(mode), c("p4", "reference", "mesure_avec_sinistres", "mesure_sans_sinistres"))
  if (length(inconnu)) cli::cli_abort("Unknown {.field mode_delta}: {.val {inconnu}}.", class = "nemeton_vr_risque_mode_delta")
  voc <- if ("vocation" %in% names(ugf)) as.character(ugf$vocation) else rep(NA_character_, n)
  inconnue <- setdiff(unique(voc[!is.na(voc)]), names(p4$vocations))
  if (length(inconnue)) cli::cli_abort("Unknown vocation {.val {inconnue}}.", class = "nemeton_p4_vocation_inconnue")
  taux <- if (!is.null(taux_proprietaire)) rep(as.numeric(taux_proprietaire), n) else
    vapply(voc, function(v) if (is.na(v)) NA_real_ else p4$vocations[[v]]$taux_exige, numeric(1))
  lecture <- vapply(voc, function(v) if (is.na(v)) NA_character_ else p4$vocations[[v]]$si_ecart_negatif, character(1))
  seuil <- p4$seuil_decision
  # m_fond manquant (pas de mortalite, essence sans ligne) : rien de retire, jamais de decision NA (4.4)
  mf_retire <- ifelse(mode == "reference" & !is.na(m_fond), m_fond, 0)

  ecart_borne <- function(s, favorable = FALSE) {
    pertes <- s + mf_retire
    if (favorable) pertes[mode == "mesure_sans_sinistres"] <- 0   # borne favorable : rien retire (D47)
    e <- delta / vc - pertes - taux
    e[!vc_ok] <- NA_real_
    e
  }
  e_bas <- ecart_borne(s_bas, TRUE); e_cen <- ecart_borne(s_cen); e_hau <- ecart_borne(s_hau)
  regle <- function(e) .vr_regle_decision(e, seuil, lecture)
  dec_b <- unname(regle(e_bas)); dec_c <- unname(regle(e_cen)); dec_h <- unname(regle(e_hau))
  incertaine <- ifelse(is.na(dec_c) | is.na(dec_b) | is.na(dec_h), NA, !(dec_b == dec_c & dec_c == dec_h))
  if (any(is.na(delta))) raisons <- c(raisons, "delta_absent")
  if (any(mode == "reference")) raisons <- c(raisons, "delta_reference_brut")
  if (any(mode == "mesure_sans_sinistres")) raisons <- c(raisons, "pertes_catastrophiques_dans_delta")

  # --- Pertes si sinistre et pertes attendues --------------------------------------------------------
  surf <- if ("surface_ha" %in% names(ugf)) as.numeric(ugf$surface_ha) else rep(NA_real_, n)
  pss <- d * vc
  pertes_att <- list(bas = s_bas * vc, central = s_cen * vc, haut = s_hau * vc)

  k_out <- if (n == 1L) k_liste[[1L]] else stats::setNames(k_liste, ids)
  niv_out <- if (n == 1L) niveau_l[[1L]] else stats::setNames(niveau_l, ids)
  nf_out <- if (n == 1L) niveau_fond_l[[1L]] else stats::setNames(niveau_fond_l, ids)
  if (n == 1L && is.null(k_out)) { k_out <- NA_real_; niv_out <- NA_character_; nf_out <- NA_character_ }

  # calage sur le sommier (par. 4.7) : `sinistres` = chemin d'un paquet ou sortie de lire_paquet_flux()
  paquet_s <- if (is.null(sinistres)) NULL else if (is.character(sinistres)) lire_paquet_flux(sinistres) else sinistres
  if (!is.null(paquet_s) && !is.data.frame(paquet_s$sinistres)) paquet_s <- NULL
  sommier <- .vr_calage_sommier(paquet_s, bilan, ugf, lambda, d, p4, vp)
  if (!is.null(sinistres) && is.null(paquet_s)) sommier$statut <- "sans_sinistres"
  raisons <- c(raisons, sommier$raisons)
  provisoire <- isTRUE(vp$provisoire)
  statut <- if (provisoire || length(raisons)) "indicatif" else "complet"

  list(lambda = lambda, d = .vr_collapse(d, ids),
       ell = list(bas = .vr_collapse(bas, ids), central = .vr_collapse(central, ids), haut = .vr_collapse(haut, ids)),
       perte_si_sinistre = .vr_collapse(pss, ids),
       perte_si_sinistre_foret = .vr_collapse(pss * surf, ids),
       perte_attendue_annuelle = pertes_att,
       portee = vapply(aleas, function(a) as.character(p4$aleas[[a]]$portee), character(1)),
       decision = list(bas = dec_b, central = dec_c, haut = dec_h, affichee = dec_c,
                       decision_incertaine = incertaine, mode_delta = mode,
                       ecart = list(bas = unname(e_bas), central = unname(e_cen), haut = unname(e_hau))),
       calage = list(k = k_out, niveau = niv_out, niveau_fond = nf_out,
                     m_fond = if (n == 1L) m_fond else stats::setNames(m_fond, ids),
                     source = if (is.null(mortalite)) NA_character_ else "ifn_mortalite"),
       valeur = list(unite = "EUR", source = "capital_et_gain_valeur"),   # K, G et pertes sont en euros
       volume = .vr_risque_volume(ugf, d, production, mf_retire, ids),       # decision du 2026-12-15 : le volume toujours
       calage_sommier = sommier, parametres_provisoires = provisoire, statut = statut,
       indicatif_raisons = unique(raisons), statut_foret = statut_foret, date_calcul = date_calcul,
       # entrees conservees pour simulation_rotation() (lot 4) : K_u = capital x surface, gain, mode
       ugf = data.frame(id_ugf = ids, capital = vc, surface_ha = surf, gain_valeur = delta, mode_delta = mode,
                        stringsAsFactors = FALSE))
}

# Bloc volume de risque_valeur() : ce dont la simulation en volume a besoin, sans nouvelle hypothese.
# Capital V = ugf$volume_m3_ha ; production = ugf$production_m3_ha_an, sinon `production` (meme lecture que
# temps_rotation_capital()) ; mortalite de fond retiree selon la meme regle qu'en valeur (D120) : m_fond * V
# seulement en mode `reference` (mf_retire, par UGF, 0 sinon : la croissance mesuree est deja nette) ; part perdue en
# volume = celle du descripteur si mesuree (NA ici : lot 3 section 4.8), sinon d en borne haute.
.vr_risque_volume <- function(ugf, d, production, mf_retire, ids) {
  n <- nrow(ugf)
  V <- if ("volume_m3_ha" %in% names(ugf)) suppressWarnings(as.numeric(ugf$volume_m3_ha)) else rep(NA_real_, n)
  V[!is.na(V) & V <= 0] <- NA_real_
  P <- if ("production_m3_ha_an" %in% names(ugf)) suppressWarnings(as.numeric(ugf$production_m3_ha_an)) else {
    pr <- .vr_rot_production(if (is.list(production)) production else NULL, NULL)
    rep(if (is.null(pr)) NA_real_ else pr$central, n)
  }
  mf <- ifelse(is.na(mf_retire), 0, mf_retire)
  raisons <- "part_perdue_volume_absente"
  if (anyNA(V)) raisons <- c(raisons, "volume_capital_absent")
  if (anyNA(P)) raisons <- c(raisons, "production_volume_absente")
  dm <- as.matrix(d)
  list(unite = "m3_ha", capital_m3_ha = stats::setNames(V, ids), gain_m3_ha_an = stats::setNames(P - mf * V, ids),
       perte_m3_ha_si_sinistre = .vr_collapse(dm * V, ids),
       raison_ugf = stats::setNames(ifelse(is.na(V), "volume_capital_absent", ifelse(is.na(P), "production_volume_absente", NA_character_)), ids),
       part_perdue_volume = stats::setNames(rep(NA_real_, ncol(dm)), colnames(dm)),
       borne = "part_perdue_borne_haute", raisons = raisons)
}
