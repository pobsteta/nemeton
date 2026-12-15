# Spec 076 lot 4 : bilan elargi (spec-lot4.md par. 8). Deux blocs a cote du bilan bois du lot 1,
# qui ne s'additionnent a rien : carbone en euros (flux seul) et biodiversite sans monetisation.
# Parametres : inst/extdata/vr_scenarios_parametres.yml (lecteur .vr_scenarios_parametres()).

# Fraction de carbone par essence (colonne carbon_content_fraction de wood_density.csv) ; repli : mediane
# de la colonne, raison `fraction_par_defaut`.
.vr_fraction_carbone <- function(essence) {
  f <- system.file("extdata", "wood_density.csv", package = "nemeton")
  d <- utils::read.csv(f, stringsAsFactors = FALSE)
  col <- d$carbon_content_fraction
  out <- col[match(essence, d$species_code)]
  groupe <- rep(FALSE, length(out))
  # 2. comme infradensite_espar() : code ESPAR / nom -> code du fichier de densites
  pend <- is.na(out) & !is.na(essence)
  if (any(pend)) {
    e <- suppressWarnings(resoudre_espar(essence[pend]))
    corr <- ifn_espar_correspondance()
    out[pend] <- col[match(corr$code_p1[match(e, corr$espar)], d$species_code)]
  }
  # 3. repli par groupe (resineux / feuillu), comme infradensite_espar()
  pend <- is.na(out) & !is.na(essence)
  if (any(pend)) {
    med_r <- stats::median(col[grepl("softwood", d$notes)], na.rm = TRUE)
    med_f <- stats::median(col[grepl("hardwood", d$notes)], na.rm = TRUE)
    out[pend] <- ifelse(is_conifer(essence[pend]), med_r, med_f)
    groupe <- pend
  }
  defaut <- is.na(out)
  out[defaut] <- stats::median(col, na.rm = TRUE)
  list(valeur = out, defaut = defaut, groupe = groupe)
}

# Stock de carbone aerien en tC/ha d'un inventaire (essence, volume_m3_ha).
.vr_stock_carbone <- function(inv, infradensite, bef, fraction = NULL) {
  if (is.null(inv) || nrow(inv) == 0L) return(list(c = NA_real_, fraction = NA_real_, raisons = character()))
  ess <- as.character(inv$essence)
  rho <- if (!is.null(infradensite) && !is.null(names(infradensite))) unname(infradensite[ess]) else rep(NA_real_, length(ess))
  manque <- is.na(rho)
  if (any(manque)) rho[manque] <- infradensite_espar(ess[manque])$infradensite_g_cm3
  fr <- .vr_fraction_carbone(ess)
  frac <- if (is.null(fraction)) fr$valeur else rep(fraction, length(ess))
  w <- inv$volume_m3_ha * rho
  list(c = sum(w * bef * frac), fraction = if (sum(w) > 0) sum(w * frac) / sum(w) else mean(frac),
       raisons = if (is.null(fraction)) c(if (any(fr$defaut)) "fraction_par_defaut", if (any(fr$groupe & !fr$defaut)) "fraction_par_groupe") else character())
}

# Valeur de l'action pour le climat a une annee (euros de l'edition) ; NA + raison hors trajectoire.
.vr_prix_edition <- function(edition, annee, p) {
  v <- p$prix_carbone$vac
  if (identical(edition, "fs_2025")) {
    e <- v$edition_2025
    if (annee < e$point_depart$annee) return(list(valeur = NA_real_, raison = "annee_hors_trajectoire", euros = e$euros_annee))
    n <- min(annee, e$annee_plateau) - e$point_depart$annee
    return(list(valeur = e$point_depart$valeur * (1 + e$taux_croissance)^n, raison = character(), euros = e$euros_annee))
  }
  e <- v$edition_2019
  pts <- e$points
  an <- as.numeric(names(pts)); va <- unlist(pts, use.names = FALSE)
  if (annee < an[1] || annee > an[length(an)]) return(list(valeur = NA_real_, raison = "annee_hors_trajectoire", euros = e$euros_annee))
  k <- findInterval(annee, an, rightmost.closed = TRUE)
  k <- min(k, length(an) - 1L)
  t <- (annee - an[k]) / (an[k + 1L] - an[k])
  # 2040-2050 : geometrique (Hotelling) ; avant : lineaire (hypothese dite pour 2030-2040)
  val <- if (an[k] >= e$hotelling_depuis) va[k] * (va[k + 1L] / va[k])^t else va[k] + (va[k + 1L] - va[k]) * t
  list(valeur = val, raison = character(), euros = e$euros_annee)
}

.vr_biodiv_groupes <- function(biodiversite) {
  sens_gestion <- c("B2", "B3", "N3", "B5", "IBP")
  contexte <- c("B1", "N1", "N2", "B4", "N5")
  proxys <- c("B4", "N5")
  b <- biodiversite
  if (is.null(b)) b <- data.frame(indicateur = character(), t0 = numeric(), t1 = numeric(),
                                  methode_t0 = character(), methode_t1 = character(), stringsAsFactors = FALSE)
  # Une ligne par indicateur ; `raison` = colonne-liste (vecteur de caracteres par ligne, character(0) si aucune).
  ligne <- function(ind) {
    r <- b[b$indicateur == ind, , drop = FALSE]
    raisons <- character()
    if (nrow(r) == 0L || is.na(r$t0[1]) || is.na(r$t1[1])) {
      t0 <- if (nrow(r)) r$t0[1] else NA_real_
      t1 <- if (nrow(r)) r$t1[1] else NA_real_
      return(data.frame(indicateur = ind, t0 = t0, t1 = t1, difference = NA_real_, sens = NA_character_,
                        raison = I(list("indicateur_absent")), stringsAsFactors = FALSE))
    }
    m0 <- if ("methode_t0" %in% names(r)) r$methode_t0[1] else NA_character_
    m1 <- if ("methode_t1" %in% names(r)) r$methode_t1[1] else NA_character_
    meme <- !is.na(m0) && !is.na(m1) && identical(as.character(m0), as.character(m1))
    if (!meme) raisons <- c(raisons, "methode_differente")
    if (ind %in% proxys) raisons <- c(raisons, "proxy_teledetection")
    if (ind == "B5") raisons <- c(raisons, "lidar_sous_echantillonne")
    d <- if (meme) r$t1[1] - r$t0[1] else NA_real_
    s <- if (is.na(d)) NA_character_ else if (d > 0) "hausse" else if (d < 0) "baisse" else "stable"
    data.frame(indicateur = ind, t0 = r$t0[1], t1 = r$t1[1], difference = d, sens = s,
               raison = I(list(raisons)), stringsAsFactors = FALSE)
  }
  groupe <- function(ids) {
    ids <- ids[ids != "IBP" | "IBP" %in% b$indicateur]   # IBP : en option
    do.call(rbind, lapply(ids, ligne))
  }
  list(sensibles = groupe(sens_gestion), contexte = groupe(contexte),
       message = "La biodiversit\u00e9 n'est pas mon\u00e9tis\u00e9e ; elle ne s'ajoute ni au bilan bois ni au carbone.")
}

#' Extended balance sheet: carbon in euros and biodiversity without monetisation
#'
#' Spec 076, lot 4 (par. 8). Two blocks beside the timber balance of lot 1, which
#' add up to nothing. **Carbon**: the stock of above-ground carbon is computed from
#' the same volumes as the asset account of lot 1 (per species: volume x
#' basic density x BEF x carbon fraction; C1 is not used); only the flux
#' \eqn{\Delta C} is valued, at one of three reference prices shown with their
#' meaning (Label bas carbone, **the default** since the decision of 2026-12-15: what the owner can hope to
#' receive; value of climate action, France Strategie, edition of March 2025 or February 2019, asked with
#' `edition` and always returned beside as `valeur_action_climat`, a value for the community; EU ETS quota). With a single
#' inventory \eqn{\Delta C} is `NA` (reason `second_inventaire_absent`) and the
#' stock is returned without euros. The disasters of the period are not removed.
#' **Biodiversity**: two groups never merged (sensitive to management; context),
#' no euro, no sum; the difference is returned only when method and source are
#' identical at `t0` and `t1`. The timber balance is returned untouched.
#'
#' The value of the chosen edition is taken at the year of the balance in the
#' euros of the edition, then deflated to euros of the year of the balance with
#' the CPI series of lot 1 ([lire_deflateur_ipc()]); a missing index gives `NA`
#' with the reason `deflateur_manquant`. An injected price is taken as is.
#'
#' @param bilan Result of [bilan_valeur_risque()], returned as is in `bilan_bois`.
#' @param volumes List: `t0` / `t1` (data.frames `essence`, `volume_m3_ha`; `t1 = NULL`
#'   for a single inventory), `surface_ha`, `duree_ans`, `annee` (year of the balance),
#'   optional `infradensite` (named vector, t/m3), `bef`, `sinistres` (ignored).
#' @param biodiversite Data.frame `indicateur`, `t0`, `t1`, `methode_t0`, `methode_t1`.
#' @param prix_carbone `NULL` (default: Label bas carbone, taken as is), a number (EUR/tCO2)
#'   or `list(edition = "fs_2025" | "fs_2019", annee = )`.
#' @return A named list: `carbone`, `biodiversite`, `bilan_bois`, `indicatif_raisons`.
#'   `carbone` holds the stocks (`C_t0_tC_ha`, `C_t1_tC_ha`), `dC_*`, `valeur_carbone_eur`
#'   (after deflator), `valeur_avant_deflateur_eur`, `euros_annee_resultat`,
#'   `fraction` (carbon fraction averaged over the dry mass of the `t0` inventory),
#'   `fraction_source` (where it is read), the controls, `reservoirs_exclus`
#'   (and `perimetre`), `prix`, `references` and `comparaison_editions`.
#'   `biodiversite$sensibles` and `$contexte` have one row per indicator; `raison` is a
#'   list column (a character vector per row, `character(0)` when none).
#' @details Errors: `nemeton_vr_prix_invalide` for a negative or non-numeric price.
#' @export
bilan_elargi <- function(bilan, volumes = NULL, biodiversite = NULL, prix_carbone = NULL) {
  if (!is.null(prix_carbone) && !is.numeric(prix_carbone) && !is.list(prix_carbone)) {
    cli::cli_abort("{.arg prix_carbone} must be NULL, a number or a list.", class = "nemeton_vr_prix_invalide")
  }
  if (is.numeric(prix_carbone) && (length(prix_carbone) != 1L || is.na(prix_carbone) || prix_carbone < 0)) {
    cli::cli_abort("{.arg prix_carbone} must be a single number >= 0.", class = "nemeton_vr_prix_invalide")
  }
  if (is.list(prix_carbone) && !is.null(prix_carbone$edition) && !prix_carbone$edition %in% c("fs_2025", "fs_2019")) {
    cli::cli_abort("Unknown carbon price edition {.val {prix_carbone$edition}}.", class = "nemeton_vr_prix_invalide")
  }
  p <- .vr_scenarios_parametres()
  bef <- if (!is.null(volumes$bef)) volumes$bef else .vr_sv(p$carbone$bef)
  giec <- .vr_sv(p$carbone$fraction_giec)
  ign <- .vr_sv(p$carbone$controle_ign_tc_ha)
  raisons <- character()

  s0 <- .vr_stock_carbone(volumes$t0, volumes$infradensite, bef)
  s1 <- .vr_stock_carbone(volumes$t1, volumes$infradensite, bef)
  raisons <- c(raisons, s0$raisons, s1$raisons)
  if (is.null(volumes$t0)) raisons <- c(raisons, "volumes_absents")
  else if (is.null(volumes$t1)) raisons <- c(raisons, "second_inventaire_absent")
  surf <- if (is.null(volumes$surface_ha)) NA_real_ else volumes$surface_ha
  duree <- if (is.null(volumes$duree_ans)) NA_real_ else volumes$duree_ans
  annee <- if (is.null(volumes$annee)) NA_real_ else volumes$annee
  if (is.na(surf)) raisons <- c(raisons, "surface_absente")
  if (is.na(duree)) raisons <- c(raisons, "duree_absente")
  else if (duree <= 0) raisons <- c(raisons, "duree_nulle")

  dc_ha <- s1$c - s0$c
  dc <- dc_ha * surf
  dco2 <- dc * 44 / 12
  g0 <- .vr_stock_carbone(volumes$t0, volumes$infradensite, bef, fraction = giec)
  g1 <- .vr_stock_carbone(volumes$t1, volumes$infradensite, bef, fraction = giec)
  dco2_giec <- (g1$c - g0$c) * surf * 44 / 12

  # prix : defaut = Label bas carbone (decision de Pascal du 2026-12-15, remplace D75) ; la valeur de l'action pour
  # le climat (France Strategie) n'est prise que demandee (`edition`) et reste rendue a cote (valeur_action_climat)
  v <- p$prix_carbone$vac
  defaut_cle <- .vr_sv(p$prix_carbone$defaut)                   # cle `defaut` du yml ; repli lbc
  if (is.null(defaut_cle) || !defaut_cle %in% c("lbc", "vac")) defaut_cle <- "lbc"
  defaut_lbc <- is.null(prix_carbone) && identical(defaut_cle, "lbc")
  fixe <- is.numeric(prix_carbone) || defaut_lbc                 # prix pris tel quel : aucune conversion d'euros
  if (is.numeric(prix_carbone)) {
    pr <- list(valeur = prix_carbone, raison = character(), euros = NA_real_)
    edition <- "injecte"; source <- "prix injecte par l'appelant"
    sens <- "valeur de reference, pas un revenu"
  } else if (defaut_lbc) {
    pr <- list(valeur = .vr_sv(p$prix_carbone$lbc$valeur), raison = character(), euros = NA_real_)
    edition <- "lbc"
    source <- "Label bas carbone, prix moyen des ventes 2025 (InfoCC, Etat des lieux 2026, p. 14)"
    sens <- "ce que le proprietaire peut esperer toucher (Label bas carbone)"
  } else {      # edition demandee, ou defaut `vac` du yml
    edition <- if (is.list(prix_carbone) && !is.null(prix_carbone$edition)) prix_carbone$edition else "fs_2025"
    an <- if (is.list(prix_carbone) && !is.null(prix_carbone$annee)) prix_carbone$annee else annee
    pr <- if (is.na(an)) list(valeur = NA_real_, raison = "annee_absente", euros = NA_real_) else .vr_prix_edition(edition, an, p)
    source <- if (edition == "fs_2025") "France Strategie, mars 2025 (valeur de l'action pour le climat)" else
      "France Strategie, fevrier 2019 (valeur de l'action pour le climat)"
    sens <- "valeur pour la collectivite (action pour le climat), pas un revenu pour le proprietaire"
  }
  raisons <- c(raisons, pr$raison)
  valeur_avant <- dco2 * pr$valeur
  # deflateur du lot 1 (serie IPC) : euros de l'edition -> euros de l'annee du bilan ; prix fixe : aucune conversion
  defl_eur <- function(prx) {
    if (is.na(prx$valeur)) return(NA_real_)
    defl <- lire_deflateur_ipc()
    defl$indice[match(annee, defl$annee)] / defl$indice[match(prx$euros, defl$annee)]
  }
  facteur <- 1
  if (!fixe && !is.na(pr$valeur)) {
    facteur <- defl_eur(pr)
    if (is.na(facteur)) raisons <- c(raisons, if (is.na(annee)) "annee_absente" else "deflateur_manquant")
  }
  valeur <- valeur_avant * facteur
  valeur_an <- if (is.na(duree) || duree <= 0) NA_real_ else valeur / duree
  fs2019 <- function(a) .vr_prix_edition("fs_2019", a, p)$valeur
  pub <- v$edition_2025$points_publies; eq <- v$edition_2019$equivalent_euros_2023
  comparaison <- lapply(c("2025", "2030"), function(a) list(
    fs_2019_euros_2018 = fs2019(as.numeric(a)), fs_2019_euros_2023 = eq[[a]], fs_2025 = pub[[a]]))
  names(comparaison) <- c("2025", "2030")
  rs <- p$carbone$reservoirs_ecosysteme
  reservoirs <- data.frame(reservoir = c("arbres_vivants", "arbres_morts", "litiere", "sol_30_cm"),
                           part_ecosysteme = c(rs$arbres_vivants, rs$arbres_morts, rs$litiere, rs$sol_30_cm),
                           perimetre = c("part_aerienne_seule_incluse", rep("exclu", 3)), stringsAsFactors = FALSE)

  # valeur de l'action pour le climat (France Strategie, edition 2025) a l'annee du bilan, rendue a cote : valeur pour la collectivite
  pv <- if (is.na(annee)) list(valeur = NA_real_, euros = NA_real_) else .vr_prix_edition("fs_2025", annee, p)
  fv <- if (is.na(pv$valeur)) NA_real_ else defl_eur(pv)
  raison_vac <- if (is.na(annee)) "annee_absente" else if (!is.null(pv$raison) && length(pv$raison)) pv$raison else
    if (is.na(pv$valeur) || is.na(fv)) "deflateur_manquant" else character()
  vac <- list(valeur_edition = pv$valeur, euros_annee = pv$euros, raison = raison_vac, valeur_carbone_eur = dco2 * pv$valeur * fv,
              sens = "valeur pour la collectivite (action pour le climat), pas un revenu pour le proprietaire")

  carbone <- list(
    C_t0_tC_ha = s0$c, C_t1_tC_ha = s1$c, dC_tC_ha = dc_ha, dC_tC = dc, dC_tCO2 = dco2,
    valeur_carbone_eur = valeur, valeur_par_an_eur = valeur_an, valeur_avant_deflateur_eur = valeur_avant, euros_annee_resultat = if (fixe) NA_real_ else annee,
    valeur_action_climat = vac,
    fraction = s0$fraction, fraction_source = "carbon_content_fraction (wood_density.csv), par essence",
    bef = bef,
    controle_fraction = list(dC_tCO2 = dco2_giec, fraction_giec = giec,
                             ecart = if (is.na(dco2) || dco2 == 0) NA_real_ else dco2_giec / dco2 - 1),
    controle_ign = list(rapport = s0$c / ign, reference_tC_ha = ign, bloquant = FALSE),
    reservoirs_exclus = reservoirs,
    perimetre = paste0("biomasse a\u00e9rienne seule (tige x BEF) ; elle ne couvre qu'une part des ", rs$arbres_vivants * 100,
                       " % du carbone de l'ecosysteme que representent les arbres vivants ; les ", round((1 - rs$arbres_vivants) * 100),
                       " % restants (arbres morts, litiere, sol) sont exclus"),
    prix = list(valeur_edition = pr$valeur, edition = edition, euros_annee = pr$euros,
                source = source, deflateur_lot1_applique = !fixe && !is.na(facteur), facteur_deflateur = facteur,
                conversion = if (is.numeric(prix_carbone)) "prix injecte, pris tel quel (aucune conversion)" else
                  if (defaut_lbc) "prix du Label bas carbone pris tel quel (aucune conversion)" else .vr_sv(p$prix_carbone$conversion),
                defaut = defaut_cle, sens = sens),
    references = list(lbc = c(list(valeur = .vr_sv(p$prix_carbone$lbc$valeur), plage_forestiere = unlist(p$prix_carbone$lbc$plage_forestiere),
                                   sens = "defaut : ce que le proprietaire peut esperer toucher"),
                              p$prix_carbone$lbc[c("par_methode", "part_porteur", "seuil_difficulte_vente", "seuil_non_viable")]),
                      eu_ets = list(valeur = .vr_sv(p$prix_carbone$eu_ets$valeur), date = p$prix_carbone$eu_ets$date, sens = "pour memoire (quota europeen)")),
    comparaison_editions = comparaison, raisons = unique(raisons))
  list(carbone = carbone, biodiversite = .vr_biodiv_groupes(biodiversite), bilan_bois = bilan,
       indicatif_raisons = unique(raisons))
}
