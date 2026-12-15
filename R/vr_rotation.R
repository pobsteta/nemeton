# Spec 076 lot 3 : temps_rotation_capital() -- temps de rotation du capital en volume et en valeur, brut
# et net du risque. Les ell et m_fond viennent de risque_valeur() (calage sur ifn_mortalite() tel quel),
# rien n'est recode ici.

# Une borne : list(bas, central, haut, raison) ; raison NA si calcule.
.vr_rot_borne <- function(bas = NA_real_, central = NA_real_, haut = NA_real_, raison = NA_character_) {
  list(bas = bas, central = central, haut = haut, raison = raison)
}
.vr_rot_na <- function(raison) .vr_rot_borne(raison = raison)

# T = num / den, NA et raison `rotation_infinie` si den <= 0 ou NA (jamais negatif ni infini).
.vr_rot_div <- function(num, den) {
  ok <- !is.na(num) & !is.na(den) & num > 0 & den > 0
  out <- rep(NA_real_, length(den))
  out[ok] <- num[ok] / den[ok]
  out
}
.vr_rot_trois <- function(num, den_bas, den_central, den_haut) {
  # den_* : denominateur pour la borne basse (T court), centrale et haute (T long)
  t <- c(bas = .vr_rot_div(num, den_bas), central = .vr_rot_div(num, den_central), haut = .vr_rot_div(num, den_haut))
  if (is.na(t[["central"]])) {
    return(.vr_rot_na(if (is.na(num) || is.na(den_central)) "donnee_absente" else "rotation_infinie"))
  }
  .vr_rot_borne(t[["bas"]], t[["central"]], t[["haut"]])
}

# Production : liste central / bas / haut / nature, ou sortie d'un ifn_production_*() a une ligne.
.vr_rot_production <- function(production, prod_ifn) {
  src <- if (!is.null(production)) production else prod_ifn
  if (is.null(src)) return(NULL)
  src <- as.list(src)
  nom <- function(cands) { n <- intersect(cands, names(src)); if (length(n)) as.numeric(src[[n[1L]]][1L]) else NA_real_ }
  cen <- nom(c("central", "production_m3_ha_an", "pv_ser", "pv", "estimate"))
  if (is.na(cen)) return(NULL)
  bas <- nom(c("bas", "ic_bas")); haut <- nom(c("haut", "ic_haut"))
  list(central = cen, bas = if (is.na(bas)) cen else bas, haut = if (is.na(haut)) cen else haut,
       nature = if (!is.null(src$nature)) as.character(src$nature) else NA_character_)
}

# Mercuriale par classe et qualite : NULL si exploitable, sinon la raison (T17, D43).
.vr_rot_raison_mercuriale <- function(accroissement_diametre, mercuriale) {
  if (is.null(accroissement_diametre)) return("table_accroissement_absente")
  if (is.null(mercuriale) || !is.data.frame(mercuriale) || !"qualite" %in% names(mercuriale) ||
      all(is.na(mercuriale$qualite))) return("mercuriale_classe_qualite_absente")
  if (!all(c("essence", "classe_diametre_cm", "prix_eur_m3") %in% names(mercuriale))) return("mercuriale_colonnes_absentes")
  cle <- paste(mercuriale$essence, mercuriale$classe_diametre_cm)
  n_qualites <- vapply(split(as.character(mercuriale$qualite), cle), function(q) length(unique(q)), numeric(1))
  multi <- names(n_qualites)[n_qualites > 1]
  if (length(multi)) {
    vol <- if ("volume_m3" %in% names(mercuriale)) mercuriale$volume_m3 else rep(NA_real_, nrow(mercuriale))
    # volumes absents ou tous nuls pour une classe a plusieurs qualites : pas de ponderation possible (D43)
    somme_vol <- vapply(multi, function(k) sum(vol[cle == k]), numeric(1))
    if (anyNA(vol[cle %in% multi]) || any(somme_vol <= 0)) return("qualite_non_ventilee")
  }
  NULL
}

# TRUE si une classe (essence, diametre) de la mercuriale porte plusieurs qualites.
.vr_rot_mercuriale_multi_qualites <- function(mercuriale) {
  if (!is.data.frame(mercuriale) || !all(c("essence", "classe_diametre_cm", "qualite") %in% names(mercuriale))) return(FALSE)
  cle <- paste(mercuriale$essence, mercuriale$classe_diametre_cm)
  any(vapply(split(as.character(mercuriale$qualite), cle), function(q) length(unique(q[!is.na(q)])) > 1L, logical(1)))
}

# D43 : prix de classe = moyenne des prix par qualite ponderee par les volumes par qualite (une seule
# qualite : son prix). NULL si la mercuriale n'est pas exploitable (voir .vr_rot_raison_mercuriale()).
.vr_prix_classe_qualite <- function(mercuriale) {
  if (is.null(mercuriale) || !all(c("essence", "classe_diametre_cm", "prix_eur_m3", "qualite") %in% names(mercuriale))) return(NULL)
  vol <- if ("volume_m3" %in% names(mercuriale)) mercuriale$volume_m3 else rep(NA_real_, nrow(mercuriale))
  cle <- paste(mercuriale$essence, mercuriale$classe_diametre_cm, sep = "|")
  out <- do.call(rbind, lapply(split(seq_len(nrow(mercuriale)), cle), function(i) {
    q <- unique(mercuriale$qualite[i])
    px <- if (length(q) == 1L) mean(mercuriale$prix_eur_m3[i]) else if (anyNA(vol[i]) || sum(vol[i]) <= 0) NA_real_ else
      stats::weighted.mean(mercuriale$prix_eur_m3[i], vol[i])
    ligne <- data.frame(essence = mercuriale$essence[i[1L]], classe_diametre_cm = mercuriale$classe_diametre_cm[i[1L]],
                        prix_eur_m3 = px, stringsAsFactors = FALSE)
    for (col in intersect(c("annee_prix", "source"), names(mercuriale))) ligne[[col]] <- mercuriale[[col]][i[1L]]
    ligne
  }))
  rownames(out) <- NULL
  out
}

# D101 (D43) : delta de reference et Vc_t1 au prix de classe pondere. Avec `production_args` (arguments de
# production_valeur() : inventaire_t1, tarif_volume, deflateur, ...), delta et Vc sont recalcules par
# production_valeur() avec la mercuriale ramenee a une grille par classe (sans colonne `qualite`) ; sans
# eux, le resultat recu n'est utilise que si ses prix sont ceux de la mercuriale ponderee.
# Rend list(delta, vc, raison).
.vr_rot_delta_reference <- function(resultat, mercuriale, g, production_args) {
  px <- .vr_prix_classe_qualite(mercuriale)
  if (!is.null(production_args)) {
    # D103 : ces deux arguments sont poses par la rotation (prix de classe et table de la rotation) ;
    # les laisser passer ferait deux valeurs pour un meme argument
    dedans <- intersect(c("prix", "accroissement_diametre"), names(production_args))
    if (length(dedans)) {
      cli::cli_abort("{.arg production_args} must not contain {.field {dedans}}: set by {.fn temps_rotation_capital}.",
                     class = "nemeton_vr_rotation_args")
    }
    pv <- suppressWarnings(do.call(production_valeur, c(production_args, list(accroissement_diametre = g, prix = px))))
    d <- if (identical(pv$mode, "reference")) pv$production$delta_eur_ha_an else pv$reference$delta_eur_ha_an
    vc <- pv$capital$vc_t1_eur / pv$capital$surface_ha
    return(list(delta = d, vc = vc, raison = NA_character_))
  }
  recu <- resultat$prix
  m <- if (is.data.frame(recu)) merge(recu[, c("essence", "classe_diametre_cm", "prix_eur_m3")], px,
                                      by = c("essence", "classe_diametre_cm"), suffixes = c("_recu", "_merc")) else NULL
  if (is.null(m) || nrow(m) < nrow(recu) || any(abs(m$prix_eur_m3_recu - m$prix_eur_m3_merc) > 1e-9, na.rm = TRUE) ||
      anyNA(m$prix_eur_m3_merc)) {
    return(list(delta = NA_real_, vc = NA_real_, raison = "prix_mercuriale_differents"))
  }
  d <- if (identical(resultat$mode, "reference")) resultat$production$delta_eur_ha_an else NA_real_
  list(delta = d, vc = resultat$taux_fonctionnement$vc_eur_ha, raison = NA_character_)
}

#' Capital rotation time, in volume and in value, gross and net of risk (spec 076, lot 3)
#'
#' Years needed for the production to renew the capital: `T = stock / flow`,
#' the inverse of the operating rate. Every time is a list `bas` / `central` /
#' `haut` with a `raison` (`NA` when computed); a time that cannot be computed
#' is `NA` with its reason, never zero, negative or infinite.
#'
#' **Volume** (`vol`, needs `volume_m3_ha` in `ugf` and `production`):
#' `brut = V / P`; `net_fond = V / (P - m_fond V)`; `net_risque = V /
#' (P - m_fond V - sum(ell) V)`. The bounds use the low and high bounds of
#' `production` and of `ell` (`bas = V / P_haut`). `m_fond` withdrawn once, and only when the growth
#' comes from a reference (`mode_delta` = `reference`, D121, as D120 does in [risque_valeur()]): a growth
#' measured between two inventories (`mesure_*`, `p4`) is already net of mortality, nothing is withdrawn
#' (`net_fond` = `brut`) and the reason `mortalite_fond_non_retiree_hors_reference` is given (only when a volume time is computed).
#' Per mode: `reference` withdraws `m_fond V`; `mesure_avec_sinistres` and `mesure_sans_sinistres` (growth
#' measured between two inventories) and `p4` (gross yield, not a reference growth, same rule as D120) withdraw nothing.
#' No loss share in volume exists (`part_perdue_volume_absente`): the share in
#' value stands in as an upper bound.
#'
#' **Value** (`val`): `reference = Vc / delta_ref` only with an increment table
#' (`accroissement_diametre`) AND a price list by class and quality
#' (`mercuriale`, several qualities of one class need `volume_m3` to be
#' averaged, else `qualite_non_ventilee`); `delta_ref`
#' is read from `ugf` (a [production_valeur()] result, or a data frame whose
#' `mode_delta` is `reference`), or, when `production_args` is given, recomputed by
#' [production_valeur()] at the class price (D101). A P4-style `ugf` with a price list
#' by quality and no `production_args` keeps `reference` computed from its own
#' delta and capital, with the reason `prix_classe_non_applique` (D103). `mesure = Vc_moyen / delta_mes`, only with
#' two inventories (else `second_inventaire_absent`). `net = Vc / (delta -
#' losses withdrawn)`, the losses following the mode of `delta` as in
#' [risque_valeur()] (`reference`: `m_fond` plus the hazards; `mesure_*`: the
#' hazards only; `mesure_sans_sinistres`: favourable bound withdraws nothing;
#' `p4`: `1 / (rendement_brut - pertes_attendues)`, all hazards, with the `ell` uncalibrated
#' even if `mortalite` is given: reason `mortalite_ignoree_mode_p4`, D102 and D104). The
#' calibration of `m_fond` and `niveau` does not depend on the mode of `delta`: it keeps
#' the calibration on `mortalite`, also in mode `p4` (D104, precised by D121); the volume withdrawal of
#' `m_fond V` follows the mode (D121, see **Volume**).
#'
#' **Hazards.** `aleas_rotation` (default from `vr_risque_parametres.yml`:
#' `incendie`, `tempete`, `secheresse_sanitaire`) lists the hazards withdrawn;
#' `abroutissement` (seedlings, not the standing capital) is excluded unless
#' listed (spec 4.9, D92).
#'
#' **Mortality** (`mortalite`, D73): the output of [ifn_mortalite()] as is, read
#' by [risque_valeur()] (species translated to ESPAR, SER row, GRECO or national
#' fallback). `NULL`: no `m_fond` withdrawn, no hazard calibrated, status
#' `indicatif` (`ifn_mortalite_absente`). `niveau` and `niveau_fond` are returned.
#'
#' @param ugf One-row data frame in the style of P4 (`capital`, `gain_valeur`,
#'   `R1_norm` to `R4_norm`, optional `volume_m3_ha`, `capital_moyen`,
#'   `mode_delta`, `essence`, `ser`), or a [production_valeur()] result.
#' @param production List `central`, `bas`, `haut` (m3/ha/yr) and `nature`
#'   (`mesuree` / `synthetique`; synthetic makes the status `indicatif`).
#' @param accroissement_diametre Increment table (see [production_valeur()]).
#' @param prod_ifn Alternative to `production`: a one-row IFN production.
#' @param mortalite Output of [ifn_mortalite()], or `NULL`.
#' @param mercuriale Prices by class and quality (`qualite`, optional `volume_m3`).
#' @param aleas_rotation Hazards withdrawn; `NULL` = the parameter file.
#' @param parametres As in [risque_valeur()].
#' @param production_args Optional list of arguments of [production_valeur()] (`inventaire_t1`, `tarif_volume`,
#'   `deflateur`, ...); it must not contain `prix` or `accroissement_diametre` (error
#'   `nemeton_vr_rotation_args`: both are set here). When it is given, the reference delta and `Vc_t1` come from
#'   it and `ugf` is not read for them (only `ugf` fields for the risk are read). With it, and a `mercuriale` with a `qualite` column, the reference delta and `Vc_t1`
#'   are recomputed at the class price averaged by quality weighted by volume (D43, D101). Without it, a
#'   [production_valeur()] result is used only if its prices equal that class price (else `NA`,
#'   `prix_mercuriale_differents`).
#' @return A list: `prix_classe` (class prices averaged by quality weighted by volume, D43; `NULL` when no
#'   usable price list), `vol` (`brut`, `net_fond`, `net_risque`), `val` (`reference`,
#'   `mesure`, `net`), `m_fond`, `aleas_rotation`, `niveau`, `niveau_fond`,
#'   `statut`, `indicatif_raisons`.
#' @export
temps_rotation_capital <- function(ugf, production = NULL, accroissement_diametre = NULL, prod_ifn = NULL,
                                   mortalite = NULL, mercuriale = NULL, aleas_rotation = NULL,
                                   parametres = NULL, production_args = NULL) {
  vp <- if (is.character(parametres)) .vr_risque_parametres(fichier = parametres) else
    .vr_risque_parametres(surcharge = if (is.list(parametres)) parametres[setdiff(names(parametres), "p4")] else NULL)
  if (is.null(aleas_rotation)) aleas_rotation <- unlist(vp$aleas_rotation)
  raisons <- character()
  na_vol <- function(r) list(brut = .vr_rot_na(r), net_fond = .vr_rot_na(r), net_risque = .vr_rot_na(r))

  # --- Entree : resultat de production_valeur() ----------------------------------------------------
  if (!is.data.frame(ugf)) {
    if (!is.list(ugf) || is.null(ugf$mode)) {
      cli::cli_abort("{.arg ugf} must be a data frame or a {.fn production_valeur} result.",
                     class = "nemeton_vr_rotation_ugf")
    }
    r_ref <- .vr_rot_raison_mercuriale(accroissement_diametre, mercuriale)
    # mode reference seulement : en mode mesure le Vc_t1 n'est pas dans le resultat (delta_reference_absent)
    ref <- if (!is.null(r_ref)) .vr_rot_na(r_ref) else {
      dr <- .vr_rot_delta_reference(ugf, mercuriale, accroissement_diametre, production_args)
      if (!is.na(dr$raison)) .vr_rot_na(dr$raison) else if (is.na(dr$delta) || is.na(dr$vc)) .vr_rot_na("delta_reference_absent") else
        { t <- .vr_rot_div(dr$vc, dr$delta); .vr_rot_borne(t, t, t) }
    }
    mes <- if (!identical(ugf$mode, "mesure")) .vr_rot_na("second_inventaire_absent") else {
      t <- .vr_rot_div(1, ugf$taux_fonctionnement$valeur); .vr_rot_borne(t, t, t)
    }
    if (!is.null(ugf$indicatif_raisons)) raisons <- c(raisons, ugf$indicatif_raisons)
    return(list(prix_classe = if (is.null(r_ref)) .vr_prix_classe_qualite(mercuriale) else NULL,
                vol = na_vol("ugf_sans_volume"), val = list(reference = ref, mesure = mes, net = .vr_rot_na("ugf_sans_risque")),
                m_fond = NA_real_, aleas_rotation = aleas_rotation, niveau = NA_character_, niveau_fond = NA_character_,
                statut = "indicatif", indicatif_raisons = unique(c(raisons, "ugf_sans_risque"))))
  }
  if (nrow(ugf) != 1L) {
    cli::cli_abort("{.arg ugf} must have exactly one row (one UGF).", class = "nemeton_vr_rotation_ugf")
  }

  # --- Risque : ell et m_fond de risque_valeur() ----------------------------------------------------
  rv <- suppressWarnings(risque_valeur(ugf, mortalite = mortalite, parametres = parametres))
  raisons <- c(raisons, rv$indicatif_raisons)
  mf <- rv$calage$m_fond[[1L]]
  mode <- rv$decision$mode_delta[[1L]]
  # D121 (decision de Pascal du 2026-12-15, comme D120 pour risque_valeur()) : m_fond n'est retire que si la
  # croissance vient d'une reference ; une croissance mesuree entre deux inventaires est deja nette de la mortalite
  mf_vol <- if (is.na(mf) || !identical(mode, "reference")) 0 else mf   # sans m_fond : rien de retire (L3-T18 d)
  ell_somme <- function(b) { e <- rv$ell[[b]]; sum(e[intersect(aleas_rotation, names(e))]) }
  s_bas <- ell_somme("bas"); s_cen <- ell_somme("central"); s_hau <- ell_somme("haut")

  # --- Volume ---------------------------------------------------------------------------------------
  V <- if ("volume_m3_ha" %in% names(ugf)) as.numeric(ugf$volume_m3_ha) else NA_real_
  P <- .vr_rot_production(production, prod_ifn)
  if (is.null(P) || is.na(V) || V <= 0) {
    vol <- na_vol(if (is.null(P)) "production_absente" else "volume_absent")
  } else {
    if (identical(P$nature, "synthetique")) raisons <- c(raisons, "production_synthetique")
    mv <- mf_vol * V
    if (!is.na(mf) && !identical(mode, "reference")) raisons <- c(raisons, "mortalite_fond_non_retiree_hors_reference")   # seulement si un temps est calcule
    vol <- list(
      brut = .vr_rot_trois(V, P$haut, P$central, P$bas),
      net_fond = .vr_rot_trois(V, P$haut - mv, P$central - mv, P$bas - mv),
      net_risque = .vr_rot_trois(V, P$haut - mv - s_bas * V, P$central - mv - s_cen * V, P$bas - mv - s_hau * V))
    raisons <- c(raisons, "part_perdue_volume_absente")
  }

  # --- Valeur ---------------------------------------------------------------------------------------
  vc <- .p4_colonne_valeur(ugf, "capital", "p4_capital")
  vcm <- if ("capital_moyen" %in% names(ugf)) as.numeric(ugf$capital_moyen) else NA_real_
  delta <- .p4_colonne_valeur(ugf, "gain_valeur", "p4_gain_valeur")
  mesure_mode <- mode %in% c("mesure_avec_sinistres", "mesure_sans_sinistres")
  r_ref <- .vr_rot_raison_mercuriale(accroissement_diametre, mercuriale)
  ref <- if (!is.null(r_ref)) .vr_rot_na(r_ref) else if (!identical(mode, "reference")) {
    .vr_rot_na("delta_reference_absent")
  } else {
    # avec production_args : delta et Vc_t1 recalcules au prix de classe pondere (D101) ; sinon ceux de l'UGF
    dr <- if (is.null(production_args)) list(delta = delta, vc = vc, raison = NA_character_) else
      .vr_rot_delta_reference(NULL, mercuriale, accroissement_diametre, production_args)
    t <- .vr_rot_div(dr$vc, dr$delta); if (is.na(t)) .vr_rot_na("donnee_absente") else .vr_rot_borne(t, t, t)
  }
  # D103 : UGF au format P4 + mercuriale a plusieurs qualites par classe sans `production_args` : le prix de
  # classe pondere n'est pas applique, T_val_ref reste rendu avec le delta et le capital de l'UGF
  if (is.null(r_ref) && identical(mode, "reference") && !is.na(ref$central) && is.null(production_args) &&
      .vr_rot_mercuriale_multi_qualites(mercuriale)) {
    raisons <- c(raisons, "prix_classe_non_applique")
  }
  if (!is.null(accroissement_diametre) && is.null(r_ref) && "source" %in% names(accroissement_diametre) &&
      any(grepl("sain", accroissement_diametre$source))) raisons <- c(raisons, "accroissement_sains_borne_haute")
  mes <- if (!mesure_mode) .vr_rot_na("second_inventaire_absent") else {
    t <- .vr_rot_div(vcm, delta); if (is.na(t)) .vr_rot_na("donnee_absente") else .vr_rot_borne(t, t, t)
  }
  if (identical(mode, "mesure_sans_sinistres")) raisons <- c(raisons, "pertes_catastrophiques_dans_delta")

  base_vc <- if (mesure_mode) vcm else vc
  if (identical(mode, "p4")) {
    # D102 (spec 5.3, a la lettre) : mode p4 = tous les aleas, aleas_rotation ne s'applique pas ;
    # T = 1 / (rendement brut - pertes attendues), memes ell que risque_valeur()
    # D104 : les ell du temps net en valeur ne sont pas calables en mode p4 (spec 5.3, "sans calage ni IFN"),
    # meme avec `mortalite` ; m_fond, niveau et le volume gardent le calage du premier appel
    rv_nc <- if (is.null(mortalite)) rv else suppressWarnings(risque_valeur(ugf, mortalite = NULL, parametres = parametres))
    if (!is.null(mortalite)) raisons <- c(raisons, "mortalite_ignoree_mode_p4")
    tous <- function(b) sum(rv_nc$ell[[b]])
    s_bas <- tous("bas"); s_cen <- tous("central"); s_hau <- tous("haut")
    rb <- delta / vc
    den <- function(s) rb - s
    net <- if (anyNA(c(rb, s_cen))) .vr_rot_na("donnee_absente") else .vr_rot_trois(1, den(s_bas), den(s_cen), den(s_hau))
  } else {
    pertes <- function(s, favorable = FALSE) {
      if (favorable && identical(mode, "mesure_sans_sinistres")) return(0)       # borne favorable (D47)
      s + (if (identical(mode, "reference")) mf_vol else 0)
    }
    net <- if (anyNA(c(base_vc, delta, s_cen)) || !(base_vc > 0)) .vr_rot_na("donnee_absente") else
      .vr_rot_trois(base_vc, delta - pertes(s_bas, TRUE) * base_vc, delta - pertes(s_cen) * base_vc,
                    delta - pertes(s_hau) * base_vc)
  }
  list(prix_classe = if (is.null(r_ref)) .vr_prix_classe_qualite(mercuriale) else NULL,
       vol = vol, val = list(reference = ref, mesure = mes, net = net), m_fond = mf,
       aleas_rotation = aleas_rotation, niveau = rv$calage$niveau, niveau_fond = rv$calage$niveau_fond,
       # statut fige a "indicatif" : lambda_provisoire (vr_risque_parametres.yml provisoire: true) est toujours
       # present dans les raisons, donc jamais "complet" tant que les parametres sont provisoires
       statut = "indicatif", indicatif_raisons = unique(raisons))
}
