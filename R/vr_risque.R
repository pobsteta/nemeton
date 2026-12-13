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

# Vecteur nomme (une UGF) ou matrice (plusieurs).
.vr_collapse <- function(m, ids) {
  if (nrow(m) == 1L) return(m[1L, ])
  rownames(m) <- ids
  m
}

# Ligne de la mortalite pour une essence (et une SER si connue) : la SER de la foret choisit la ligne ;
# sinon le niveau le plus fin (ser, greco, national, groupe), puis le plus de placettes.
.vr_ligne_mortalite <- function(mortalite, essence, ser = NA_character_) {
  if (is.null(mortalite) || is.na(essence) || !"essence" %in% names(mortalite)) return(NULL)
  m <- mortalite[!is.na(mortalite$essence) & as.character(mortalite$essence) == essence, , drop = FALSE]
  if (!nrow(m)) return(NULL)
  if (!is.na(ser) && "ser" %in% names(m)) {
    s <- m[!is.na(m$ser) & as.character(m$ser) == ser, , drop = FALSE]
    if (nrow(s)) return(s[1L, , drop = FALSE])
  }
  rang <- if ("niveau" %in% names(m)) match(tolower(as.character(m$niveau)), c("ser", "greco", "national", "groupe")) else rep(1L, nrow(m))
  rang[is.na(rang)] <- 5L
  npl <- if ("n_placettes" %in% names(m)) m$n_placettes else rep(0, nrow(m))
  npl[is.na(npl)] <- 0
  m[order(rang, -npl)[1L], , drop = FALSE]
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
#' interval of `m_cata` carried by `k` is the only range after calibration. The
#' row of `mortalite` is chosen by the `ser` column of `ugf` when present, else
#' the finest level then the most plots. For a mixed UGF (list column
#' `composition`, `essence` and `part_capital`), `k` is the mean weighted by the
#' share of capital. `m_fond` is never counted in a hazard (it is withdrawn from
#' `delta` in the `reference` mode only). Without `mortalite`, no hazard is
#' calibrated (reason `ifn_mortalite_absente`).
#'
#' **Mode of `delta`** (column `mode_delta` of `ugf`, default `p4`): `p4`,
#' `reference`, `mesure_avec_sinistres`, `mesure_sans_sinistres`; the losses
#' withdrawn follow the table of section 4.4.
#'
#' **Not done here.** The calibration on the claims file (`sinistres`,
#' Buhlmann credibility) and the `pertes` account are left to a later mission:
#' `sinistres` and `bilan` are accepted and recorded, `calage_sommier$statut`
#' says `non_implemente`.
#'
#' @param ugf Data frame, one row per UGF: `id_ugf`, `vocation`, `capital` (Vc,
#'   EUR/ha), `gain_valeur` (delta, EUR/ha/yr), `surface_ha`, `R1_norm` to
#'   `R4_norm`; optional `essence`, `ser`, `composition`, `mode_delta`.
#'   (`p4_capital` and `p4_gain_valeur` are read when `capital` / `gain_valeur`
#'   are absent.)
#' @param production,bilan Reserved (output of [production_valeur()] and
#'   [bilan_valeur_risque()]); not read yet.
#' @param sinistres Reserved (claims file); not read yet.
#' @param mortalite Output of [ifn_mortalite()] (columns `essence`, `m_fond`,
#'   `m_cata`, `m_cata_ic_bas`, `m_cata_ic_haut`, `niveau`, optional `r_ref`),
#'   or `NULL`.
#' @param parametres `NULL`, a path, or a list merged over
#'   `vr_risque_parametres.yml` (a `p4` element is passed to [p4_parametres()]).
#' @param taux_proprietaire Owner rate `r`; `NULL` = the `taux_exige` of the
#'   vocation (the decision is then that of P4).
#' @param statut_foret,date_calcul Recorded in the output.
#' @return A list: `lambda`, `d`, `ell` (`bas`, `central`, `haut`),
#'   `perte_si_sinistre`, `perte_si_sinistre_foret`, `perte_attendue_annuelle`
#'   (`bas`, `central`, `haut`), `decision` (`bas`, `central`, `haut`,
#'   `affichee`, `decision_incertaine`, `mode_delta`, `ecart`), `calage` (`k`,
#'   `niveau`, `niveau_fond`, `source`), `calage_sommier`,
#'   `parametres_provisoires`, `statut`, `indicatif_raisons`. For one UGF the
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
  r_ref_defaut <- FALSE; calage_manque <- FALSE
  if (is.null(mortalite)) {
    raisons <- c(raisons, "ifn_mortalite_absente")
  } else {
    ess_u <- if ("essence" %in% names(ugf)) as.character(ugf$essence) else rep(NA_character_, n)
    ser_u <- if ("ser" %in% names(ugf)) as.character(ugf$ser) else rep(NA_character_, n)
    pm <- vapply(calables, function(a) p4$aleas[[a]]$part_perdue, numeric(1)) * lambda[calables]
    for (i in seq_len(n)) {
      comp <- if ("composition" %in% names(ugf) && is.data.frame(ugf$composition[[i]])) ugf$composition[[i]] else
        data.frame(essence = ess_u[i], part_capital = 1, stringsAsFactors = FALSE)
      part <- comp$part_capital / sum(comp$part_capital)
      ke <- kb <- kh <- mf <- numeric(length(part)); niv <- nf <- character(length(part))
      for (j in seq_along(part)) {
        lg <- .vr_ligne_mortalite(mortalite, as.character(comp$essence[j]), ser_u[i])
        if (is.null(lg) || is.na(lg$m_cata)) { ke[j] <- kb[j] <- kh[j] <- mf[j] <- NA_real_; next }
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
  mf_retire <- ifelse(mode == "reference", if (is.null(mortalite)) 0 else m_fond, 0)

  ecart_borne <- function(s, favorable = FALSE) {
    pertes <- s + mf_retire
    if (favorable) pertes[mode == "mesure_sans_sinistres"] <- 0   # borne favorable : rien retire (D47)
    e <- delta / vc - pertes - taux
    e[!vc_ok] <- NA_real_
    e
  }
  e_bas <- ecart_borne(s_bas, TRUE); e_cen <- ecart_borne(s_cen); e_hau <- ecart_borne(s_hau)
  regle <- function(e) ifelse(is.na(e), NA_character_,
                       ifelse(e > seuil, "capitaliser", ifelse(e >= -seuil, "equilibre", lecture)))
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

  sommier <- list(d_obs = NA_real_, Z_d = NA_real_, d_cal = NA_real_, lambda_obs = NA_real_, Z_lambda = NA_real_,
                  lambda_cal = NA_real_, ic_lambda = list(bas = NA_real_, haut = NA_real_), s_obs = NA_real_,
                  s_obs_assure = NA_real_, ecart_part_perdue = NA_real_, n_evenements = NA_integer_,
                  statut = if (is.null(sinistres)) "absent" else "non_implemente")
  provisoire <- isTRUE(vp$provisoire)
  statut <- if (provisoire || length(raisons)) "indicatif" else "complet"

  list(lambda = lambda, d = .vr_collapse(d, ids),
       ell = list(bas = .vr_collapse(bas, ids), central = .vr_collapse(central, ids), haut = .vr_collapse(haut, ids)),
       perte_si_sinistre = .vr_collapse(pss, ids),
       perte_si_sinistre_foret = .vr_collapse(pss * surf, ids),
       perte_attendue_annuelle = pertes_att,
       decision = list(bas = dec_b, central = dec_c, haut = dec_h, affichee = dec_c,
                       decision_incertaine = incertaine, mode_delta = mode,
                       ecart = list(bas = unname(e_bas), central = unname(e_cen), haut = unname(e_hau))),
       calage = list(k = k_out, niveau = niv_out, niveau_fond = nf_out,
                     source = if (is.null(mortalite)) NA_character_ else "ifn_mortalite"),
       calage_sommier = sommier, parametres_provisoires = provisoire, statut = statut,
       indicatif_raisons = unique(raisons), statut_foret = statut_foret, date_calcul = date_calcul)
}
