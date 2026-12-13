# Assembleur du bilan Valeur et risque (spec 076 lot 1, par. 4.2 a 4.8 et 5, mission 175,
# T1 a T5, T10, T11, T19, T20, T23, T26). Il assemble les briques internes des missions 168 a 174 :
# lecteur du paquet, deflateur, grille de prix, capital, classement des postes, affouage,
# variation du capital. Aucun prix, taux ni code n'est invente ici.

# Taux proprietaire : proportion/an dans [0 ; 0,20] (spec 5). NULL = pas de surcharge.
.vr_taux_valider <- function(x) {
  if (is.null(x)) return(NULL)
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || x < 0 || x > 0.20) {
    rlang::abort("`taux_proprietaire` must be a single number in [0, 0.20] (proportion per year).",
                 class = "nemeton_vr_taux_invalide", call = NULL)
  }
  as.numeric(x)
}

# Taux utilise et sa source (spec 5) : taux_proprietaire (un seul pour toute la foret) remplace
# le taux_exige de la vocation de chaque UGF ; vocation absente ou inconnue : NA, jamais un taux invente.
.vr_taux <- function(taux_proprietaire, inv, ugf) {
  if (!is.null(taux_proprietaire)) return(list(valeur = taux_proprietaire, source = "proprietaire"))
  p <- p4_parametres()
  voc <- if ("vocation" %in% names(inv)) as.character(inv$vocation) else rep(NA_character_, nrow(inv))
  v <- vapply(ugf, function(u) {
    x <- voc[inv$id_ugf == u]
    x <- x[!is.na(x)]
    if (length(x)) x[1] else NA_character_
  }, character(1))
  t <- vapply(v, function(x) {
    f <- if (is.na(x)) NULL else p$vocations[[x]]
    if (is.null(f)) NA_real_ else as.numeric(f$taux_exige)
  }, numeric(1))
  names(t) <- ugf
  list(valeur = if (length(unique(t)) == 1L) unname(t[1]) else t, source = "vocation")
}

# Inventaire valide (valider_inventaire_vr, mission 191) ; la colonne `vocation`, que le
# validateur ne connait pas, est rattachee telle quelle.
.vr_bilan_inventaire <- function(inv, etat, nom) {
  orig <- as.data.frame(inv, stringsAsFactors = FALSE)
  # le validateur avertit d'un plan incomplet : on note quel inventaire, l'avertissement unique
  # de l'appel est emis par bilan_valeur_risque()
  v <- withCallingHandlers(valider_inventaire_vr(orig),
    nemeton_vr_plan_inconnu = function(w) {
      etat$plan[[nom]] <- conditionMessage(w)
      invokeRestart("muffleWarning")
    })
  if (!nrow(v)) .vr_inv_err("vide", "The inventory has no row.")
  if ("vocation" %in% names(orig)) v$vocation <- as.character(orig$vocation)
  # coordonnees facultatives des placettes (metres) : controle de deplacement de la fourchette appariee
  if (all(c("x_placette", "y_placette") %in% names(orig)) && nrow(orig) == nrow(v)) {
    v$x_placette <- as.numeric(orig$x_placette)
    v$y_placette <- as.numeric(orig$y_placette)
  }
  v
}

# nemeton_vr_plan_inconnu ne sort qu'une fois par appel (validateur puis .vr_capital le diraient
# deux fois) : tous les avertissements internes sont retenus, bilan_valeur_risque() en emet un seul.
.vr_muet_plan_inconnu <- function(expr) {
  withCallingHandlers(expr, nemeton_vr_plan_inconnu = function(w) invokeRestart("muffleWarning"))
}

# Avertissement unique de plan incomplet, apres l'appel : etat$plan note quel inventaire (commun a
# bilan_valeur_risque() et production_valeur()).
.vr_avertir_plan_inconnu <- function(etat) {
  if (length(etat$plan)) {
    rlang::warn(sprintf("Incomplete sampling plan in inventory %s: %s",
                        paste(names(etat$plan), collapse = " and "),
                        paste(unique(unlist(etat$plan)), collapse = " | ")),
                class = "nemeton_vr_plan_inconnu")
  }
  invisible(NULL)
}

# Raisons d'un statut indicatif tirees du plan d'echantillonnage (spec 4.8) : placettes non
# comptables, surface de placette ou poids absents, moins de deux placettes par UGF.
.vr_plan_raisons <- function(inv) {
  e <- inv[inv$mode_inventaire == "echantillon", , drop = FALSE]
  if (!nrow(e)) return(character())
  sans_id <- is.na(e$id_placette) | !nzchar(e$id_placette)
  n <- tapply(e$id_placette[!sans_id], e$id_ugf[!sans_id], function(x) length(unique(x)))
  c(if (any(sans_id)) "id_placette_absent",
    if (anyNA(e$surface_placette_m2)) "surface_placette_absente",
    if (anyNA(e$poids)) "poids_absent",
    if (!any(sans_id) && any(n < 2L)) "moins_de_deux_placettes")
}

.vr_annee <- function(d) as.integer(format(as.Date(d), "%Y"))

# Ce qui est affiche a cote du bilan (spec 4.3) : serie, source, annee des euros, base de l'indice.
# Serie de l'appelant sans annee a 100 : annee_base_indice = NA et libelle dedie (decision de
# l'orchestrateur, mission 169).
.vr_bilan_deflateur <- function(deflateur, annee_euros) {
  i <- .vr_deflateur_infos(deflateur, annee_euros)
  i$base_libelle <- if (is.na(i$annee_base_indice)) {
    "base de l'indice non \u00e0 100 (s\u00e9rie fournie)"
  } else {
    sprintf("base %d = 100", i$annee_base_indice)
  }
  i
}

#' Value-and-risk balance sheet of a forest over a period
#'
#' Assembles the management balance of a forest between two inventories
#' (spec 076, lot 1): recettes minus management expenses (flux package of
#' contract 1.0, in euros of the year of `t1`) plus the change of the standing
#' capital `Vc` between the two inventories, with and without subsidies. The
#' capital change follows the SEEA asset-account structure (opening + growth -
#' withdrawals - losses + revaluation = closing). Investments and the
#' inhabitants' advantage of the firewood allocation (affouage) are returned
#' apart, outside the balance.
#'
#' Period: a flux counts when `t0 < date_evenement <= t1`; `t1 <= t0` is the
#' error `nemeton_vr_periode_invalide`. Surface `S` is the surface of the UGF
#' present in **both** inventories; a UGF on one side only is listed in
#' `ugf_exclues`, excluded together with its flux (warning
#' `nemeton_vr_surface_changee`); forest-level flux (no UGF) are kept, not
#' distributed (warning `nemeton_vr_flux_non_reparti`; `flux_non_repartis_eur`
#' is their net amount, recettes minus expenses).
#'
#' `statut` is, in this order: `sans_second_inventaire` (balance `NA`; the
#' capital `Vc_t1` and `solde_tresorerie_eur`, the net of the flux between the
#' inventory date, excluded, and `date_calcul`, included, are returned, never
#' called a balance), `sans_flux` (`flux = NULL`: capital view only),
#' `sans_flux_en_periode` (warning `nemeton_vr_flux_hors_periode`; balance on
#' zero flux), `indicatif` (sampling plan unknown, or a stand sale without lot
#' in the two years before `t1`; reasons in `indicatif_raisons`) or `complet`.
#'
#' Owner rate: `taux_proprietaire` (a proportion per year in `[0, 0.20]`,
#' else `nemeton_vr_taux_invalide`) replaces the `taux_exige` of every UGF's
#' vocation; the rate used and its source (`vocation`, `proprietaire`) are
#' returned. The balance does not depend on it. The vocation is read from the
#' optional `vocation` column of the inventory; without it the rate is `NA`.
#'
#' A flux of the package whose `id_ugf` is unknown to both inventories is
#' counted among the not-distributed flux (warning `nemeton_vr_ugf_flux_inconnue`
#' naming the identifiers), never dropped from `par_ugf` silently; the status
#' stays `complet` when the totals are right. A flux dated outside the period
#' while others fall inside gives the warning `nemeton_vr_flux_hors_periode_partiel`
#' (count and net amount, not deflated).
#'
#' Condition classes of the balance (stable; the caller translates, the message
#' text is not a contract). Errors: `nemeton_vr_periode_invalide`,
#' `nemeton_vr_surface_changee` (no common UGF), `nemeton_vr_taux_invalide`,
#' `nemeton_vr_statut_invalide`, `nemeton_vr_inventaire_colonne`,
#' `nemeton_vr_deflateur_invalide`, `nemeton_vr_deflateur_manquant`, and the
#' family `nemeton_vr_contrat_*` (all also of class `nemeton_vr_contrat`) of
#' [lire_paquet_flux()]. Warnings: `nemeton_vr_surface_changee`,
#' `nemeton_vr_flux_hors_periode`, `nemeton_vr_flux_hors_periode_partiel`,
#' `nemeton_vr_flux_non_reparti` (flux with no UGF, or UGF unknown to the
#' inventory), `nemeton_vr_ugf_flux_inconnue`, `nemeton_vr_plan_inconnu`,
#' `nemeton_vr_prix_absent`, `nemeton_vr_statut_absent`,
#' `nemeton_vr_poste_de_repli`, `nemeton_vr_affouage_prix_absent`,
#' `nemeton_vr_volume_affouage_absent`, `nemeton_vr_prelevement_prix_absent`,
#' `nemeton_vr_vente_non_exploitee_excedent`, the family `nemeton_vr_contrat_*`
#' (warnings of the package reader), and `nemeton_vr_prix_moyen_toutes_classes`
#' (a mean price replaces possible per-class prices; no longer raised when the
#' essence has only one price entered, a single class), and
#' `nemeton_vr_deflateur_annee_non_publiee` (a year after the end of the deflator
#' series; see below), `nemeton_vr_placette_deplacee`, `nemeton_vr_contrat_ugf_sans_lien` (family of the package reader).
#'
#' Years the CPI does not cover yet (a date `t1` or a price dated after the
#' last published year, e.g. 2026 with a series ending in 2025) are brought back
#' to the **last published year**: no deflation between that year and the next.
#' Nothing blocks: the warning `nemeton_vr_deflateur_annee_non_publiee` names the
#' years, `deflateur$annees_ramenees` lists them and the balance is `indicatif`
#' with the reason `deflateur_annee_non_publiee` (for a single inventory the status
#' stays `sans_second_inventaire`, the reason is still listed). A year **before**
#' the series stays an error (`nemeton_vr_deflateur_manquant`).
#'
#' When both inventories are sampled and **all** the plots are the same at both dates
#' in every UGF (same `id_placette`), the interval of the capital change is computed
#' on the plot-by-plot differences, which narrows it; in every other case (partial
#' overlap included) the independent computation is kept. `fourchette$methode` says
#' which method was used (`independante`, `appariee`). The pairing assumes a stable
#' `id_placette` from one campaign to the next; weights and strata of `t1` are used.
#' If the optional columns `x_placette` and `y_placette` (metres) exist at both dates
#' and a shared plot moved by more than 30 m (provisional value), the warning
#' `nemeton_vr_placette_deplacee` is raised and the independent computation is kept.
#'
#' Statuses, in this order: `sans_second_inventaire`, `sans_flux`,
#' `sans_flux_en_periode`, `indicatif`, `complet`. Reasons of `indicatif`
#' (`indicatif_raisons`): `id_placette_absent`, `surface_placette_absente`,
#' `poids_absent`, `moins_de_deux_placettes`, `fourchette_non_calculable`,
#' `ventes_sans_lot_recentes`, `deflateur_annee_non_publiee`, `bilan_non_calculable`.
#' Only years actually deflated count for the deflator: `t1`, the flux of the
#' period and the entered prices of the inventory essences; a flux outside the
#' period dated after the CPI series changes nothing.
#'
#' The deflator defaults to the INSEE CPI series of [lire_deflateur_ipc()];
#' `deflateur$annee_base_indice` is `NA` for a caller's series with no year at
#' 100 (the label `base_libelle` says so). The inventory tables are checked by
#' [valider_inventaire_vr()]. The warning `nemeton_vr_plan_inconnu` is raised
#' once per call.
#'
#' @param inventaire_t1 Data frame, inventory of `t1` (spec 076 section 7). With
#'   no `inventaire_t0` it is the only inventory.
#' @param inventaire_t0 Data frame of the inventory of `t0`, or `NULL`.
#' @param flux Path of a flux package (directory or `.zip`, see
#'   [lire_paquet_flux()]), the list it returns, or `NULL` (capital view only). On that list, an optional
#'   element `mortalite` (output of [ifn_mortalite()], columns `essence`, `m_fond`) lets the bilan
#'   estimate `pertes_naturelles` (spec 076 lot 3, section 4.5, see `comptes_actifs`).
#' @param date_calcul Date of `t1` when there is no second inventory (ignored
#'   otherwise). Defaults to the inventory date.
#' @param prix Data frame `essence`, `prix_eur_m3`, optional `annee_prix` and
#'   `classe_diametre_cm`: free price input, which always wins.
#' @param prix_t0 Same, a price grid dated `t0` (default year: that of `t0`);
#'   without it the revaluation is `NA`.
#' @param deflateur Data frame `annee`, `indice`, `serie_id`, `source`; default
#'   the INSEE CPI.
#' @param taux_proprietaire Owner rate, a proportion per year in `[0, 0.20]`.
#' @param statut_foret `"privee"` or `"publique"`; wins over the descriptor.
#'
#' @return A list: `statut`, `periode` (`t0`, `t1`, `duree_ans`), `bilan`,
#'   `solde_tresorerie_eur`, `capital`, `comptes_actifs`, `fourchette`
#'   (95 % sampling interval `c(low, high)` of `vc_t0`, `vc_t1`,
#'   `variation_capital` and `bilan_sans_aide`; `NULL` when both inventories are
#'   full or the sampling plan is unknown; element `methode`: `independante`, `appariee`
#'   or `appariee`), `prix`, `taux`,
#'   `deflateur`, `ugf_exclues`, `flux_non_repartis_eur`,
#'   `ventes_sans_lot_recentes`, `par_ugf`, `indicatif_raisons` (reasons of
#'   an `indicatif` status: `id_placette_absent`, `surface_placette_absente`,
#'   `poids_absent`, `moins_de_deux_placettes`, `fourchette_non_calculable`, `ventes_sans_lot_recentes`,
#'   `deflateur_annee_non_publiee`,
#'   `bilan_non_calculable`; a `NA` balance is never `complet`) and
#'   `lots_non_exploites` (one row per lot sold and not harvested at `t1`: `id_prelevement`,
#'   `id_flux`, `code`, `volume_m3`, `ug_uuid`, `retrait_eur` and `retrait_m3`, the value and the volume
#'   withdrawn from the closing stock). Contents:
#'   * `bilan`: `recettes_gestion_eur`, `depenses_gestion_eur`,
#'     `subventions_eur`, `solde_gestion_sans_aide_eur`,
#'     `solde_gestion_avec_aide_eur`, `variation_capital_eur`,
#'     `bilan_sans_aide_eur`, `bilan_avec_aide_eur`, their `_ha_an` versions
#'     (per hectare and year), `investissements_durables_eur` and
#'     `avantage_habitants_eur` (both outside the balance) and
#'     `depenses_par_ligne` (`travaux`, `gestion`, `impots`, `assurances`,
#'     `autres`). All in euros of the year of `t1`; `NA` when not computable.
#'   * `capital`: `vc_t0_eur`, `vc_t1_eur` (closing value, corrected for stand
#'     sales not yet harvested at `t1`), `vc_partiel_eur`, `essences_sans_prix`,
#'     `surface_ha` (UGF present in both inventories) and `par_classe`.
#'   * `comptes_actifs`: `ouverture`, `croissance`, `prelevements`, `pertes`,
#'     `reevaluation` (`NA` without `prix_t0`; memo item, outside the identity)
#'     and `cloture`, with opening + growth - withdrawals - losses = closing
#'     (opening and closing share the `t1` price grid, so revaluation does not
#'     enter the account). The same account in volume: `prelevements_m3` (harvested
#'     lots, unharvested stand sales capped at the volume present, fuelwood
#'     delivered) and `croissance_m3` (`V_t1 - V_t0 + prelevements_m3`), `NA` when a
#'     volume is unknown. Losses (spec 076 lot 3, section 4.5), from the `sinistres`
#'     resource of a flux package 1.1: `pertes_catastrophiques` and `pertes_naturelles`
#'     (EUR) with `pertes_catastrophiques_m3` and `pertes_naturelles_m3`, and
#'     `pertes_naturelles_source` (`"observe"`, `"estime_ifn"` or `NA`). `pertes` is
#'     `pertes_catastrophiques`; `croissance = closing - opening + withdrawals +
#'     pertes_catastrophiques`. Without a `sinistres` file, or when it is not declared
#'     `exhaustif`, the losses are `NA`, never 0. `pertes_naturelles` is the observed
#'     non-exceptional claims; when none is observed in an exhaustive file it is the
#'     estimate `m_fond x V_moyen x D x S` if `flux$mortalite` is given, else `NA`, minus the claims observed in the period (D100: `max(0, estimate_m3 - volume_sinistre_m3)` and `max(0, estimate_eur - perte_stock_eur)`, computed separately).
#'   * `sinistres`: `NULL` without the resource, else one row per claim
#'     (`id_sinistre`, `id_evenement`, `id_ugf`, `alea`, `exceptionnel`, `date_evenement`,
#'     `essence`, `volume_sinistre_m3`, `volume_recupere_m3`, `valeur_saine_eur`,
#'     `valeur_recuperee_eur`, `indemnite_assurance_eur`, `s`, `s_assure`,
#'     `perte_totale_eur`, `perte_stock_eur`, `decote_eur`, `perte_stock_m3`,
#'     `en_periode`, `statut`); a claim outside `]t0 ; t1]` is listed but kept out of the
#'     account. `sinistres_meta`: `exhaustif` and `annees_observees` read from the package.
#'   * `par_ugf`: `id_ugf`, `variation_capital_eur` (gross value, before the
#'     withdrawal of unharvested sales), `flux_eur` (net of ALL the flux
#'     attached to the UGF, subsidies and investments included) and its
#'     components `flux_gestion_sans_aide_eur` (recettes minus management
#'     expenses: the perimeter of `solde_gestion_sans_aide_eur`),
#'     `flux_subventions_eur` and `flux_investissements_eur`
#'     (`flux_eur` = sum of the three). The sum of
#'     `flux_gestion_sans_aide_eur` over the UGF plus
#'     `flux_non_repartis_sans_aide_eur` equals `solde_gestion_sans_aide_eur`.
#'     `flux_non_repartis_eur` is the net of all not-distributed flux.
#'
#' @section Lifecycle:
#' Experimental (spec 076, lot 1).
#'
#' @examples
#' inv <- function(date, n) {
#'   data.frame(id_ugf = "U1", surface_ugf_ha = 10, date_inventaire = date,
#'              mode_inventaire = "plein", essence = "CHSE", diametre_cm = 40,
#'              volume_m3 = 1, nb_tiges = 1L)[rep(1, n), ]
#' }
#' prix <- data.frame(essence = "CHSE", prix_eur_m3 = 80, annee_prix = 2025L)
#' defl <- data.frame(annee = 2015:2026, indice = 100, serie_id = "demo", source = "demo")
#' r <- bilan_valeur_risque(inv("2025-01-01", 500), inv("2020-01-01", 400),
#'                          prix = prix, deflateur = defl)
#' r$statut
#' r$capital$vc_t1_eur
#' @md
#' @export
bilan_valeur_risque <- function(inventaire_t1, inventaire_t0 = NULL, flux = NULL, date_calcul = NULL,
                                prix = NULL, prix_t0 = NULL, deflateur = NULL,
                                taux_proprietaire = NULL, statut_foret = NULL) {
  taux_p <- .vr_taux_valider(taux_proprietaire)
  etat <- new.env()
  etat$plan <- list()
  res <- .vr_muet_plan_inconnu(
    .vr_bilan(inventaire_t1, inventaire_t0, flux, date_calcul, prix, prix_t0, deflateur, taux_p,
              statut_foret, etat))
  .vr_avertir_plan_inconnu(etat)
  res
}

.vr_bilan <- function(inventaire_t1, inventaire_t0, flux, date_calcul, prix, prix_t0, deflateur,
                      taux_p, statut_foret, etat) {
  inv1 <- .vr_bilan_inventaire(inventaire_t1, etat, "t1")
  inv0 <- if (!is.null(inventaire_t0)) .vr_bilan_inventaire(inventaire_t0, etat, "t0")
  deux <- !is.null(inv0)

  # periode (spec 4.6) : t1 > t0 obligatoire
  if (deux) {
    t0 <- inv0$date_inventaire[1]
    t1 <- inv1$date_inventaire[1]
  } else {
    t0 <- inv1$date_inventaire[1]
    t1 <- if (is.null(date_calcul)) t0 else as.Date(date_calcul)
  }
  if (is.na(t1) || (t1 <= t0 && (deux || !is.null(date_calcul)))) {
    rlang::abort("The period is invalid: t1 must be strictly after t0.",
                 class = "nemeton_vr_periode_invalide", call = NULL)
  }
  an1 <- .vr_annee(t1)

  # euros de t1 : une annee sans indice est une erreur, jamais une extrapolation (spec 4.3)
  if (is.null(deflateur)) deflateur <- lire_deflateur_ipc()

  paquet <- NULL
  if (!is.null(flux)) {
    paquet <- if (is.character(flux)) {
      lire_paquet_flux(flux)
    } else if (is.list(flux) && is.data.frame(flux$flux)) {
      flux
    } else {
      .vr_erreur("colonne", "`flux` must be the path of a flux package or the result of lire_paquet_flux().")
    }
  }
  # annees non publiees (mission 205) : ramenees a la derniere annee de la serie, le bilan devient
  # indicatif et un avertissement classe nomme les annees. Une annee anterieure a la serie reste
  # une erreur (nemeton_vr_deflateur_manquant).
  # Seules comptent les annees reellement deflatees : t1 ; les flux de la periode (]t0, t1], donc
  # jamais apres t1 : un flux hors periode n'est pas deflate) ; les prix saisis des essences
  # presentes dans les inventaires. Un flux hors periode posterieur a la serie ne change rien.
  ess_inv <- unique(c(inv1$essence, if (deux) inv0$essence))
  annee_prix_utiles <- function(p) {
    if (is.null(p) || !"annee_prix" %in% names(p) || !"essence" %in% names(p)) return(integer())
    as.integer(p$annee_prix[p$essence %in% ess_inv])
  }
  annees_utiles <- c(an1, annee_prix_utiles(prix), if (deux) annee_prix_utiles(prix_t0))
  ram <- .vr_deflateur_ramener(deflateur, annees_utiles)
  deflateur <- ram$deflateur
  info_defl <- .vr_bilan_deflateur(deflateur, an1)
  if (length(ram$ramenees)) {
    info_defl$annee_max <- ram$derniere_annee_publiee
    rlang::warn(sprintf("Deflator year(s) not published, brought back to the last published year %d (no deflation between them): %s.",
                        ram$derniere_annee_publiee, paste(ram$ramenees, collapse = ", ")),
                class = "nemeton_vr_deflateur_annee_non_publiee")
  }
  info_defl$annees_ramenees <- ram$ramenees
  statut <- .vr_statut_foret(statut_foret, paquet$contrat)

  # surfaces (spec 4.6) : UGF presentes aux deux inventaires seulement
  ids1 <- unique(inv1$id_ugf)
  ids0_tous <- if (deux) unique(inv0$id_ugf) else character()
  if (deux) {
    ids0 <- unique(inv0$id_ugf)
    communes <- intersect(ids1, ids0)
    exclues <- sort(setdiff(union(ids0, ids1), communes))
    if (!length(communes)) {
      rlang::abort("No UGF is present in both inventories.", class = "nemeton_vr_surface_changee", call = NULL)
    }
    if (length(exclues)) {
      rlang::warn(sprintf("UGF present in one inventory only, excluded from the balance: %s.",
                          paste(exclues, collapse = ", ")), class = "nemeton_vr_surface_changee")
    }
    inv0 <- inv0[inv0$id_ugf %in% communes, , drop = FALSE]
    inv1 <- inv1[inv1$id_ugf %in% communes, , drop = FALSE]
  } else {
    communes <- ids1
    exclues <- character()
  }

  # flux et lots : UGF exclues ecartees, flux de foret gardes (non repartis)
  fl <- lots <- fp <- NULL
  if (!is.null(paquet)) {
    corr <- paquet$correspondance_ugf
    fl <- paquet$flux
    fl$id_ugf <- if (is.null(corr)) rep(NA_character_, nrow(fl)) else corr$id_ugf[match(fl$ug_uuid, corr$ug_uuid)]
    # id_ugf du paquet inconnu des deux inventaires : le flux est compte parmi les non repartis
    # (jamais perdu de par_ugf), avec un avertissement qui nomme les identifiants.
    inconnu <- !is.na(fl$id_ugf) & !fl$id_ugf %in% union(ids0_tous, ids1)
    if (any(inconnu)) {
      rlang::warn(sprintf("Flux attached to UGF unknown to the inventory, counted as not distributed: %s.",
                          paste(sort(unique(fl$id_ugf[inconnu])), collapse = ", ")),
                  class = "nemeton_vr_ugf_flux_inconnue")
      fl$id_ugf[inconnu] <- NA_character_
    }
    retire <- !is.na(fl$id_ugf) & fl$id_ugf %in% exclues
    lots <- paquet$prelevements
    if (!is.null(lots) && nrow(lots)) {
      lot_ugf <- if (is.null(corr)) rep(NA_character_, nrow(lots)) else corr$id_ugf[match(lots$ug_uuid, corr$ug_uuid)]
      lots <- lots[!(lots$id_flux %in% fl$id_flux[retire]) & !(!is.na(lot_ugf) & lot_ugf %in% exclues), , drop = FALSE]
    }
    fl <- fl[!retire, , drop = FALSE]
    fp <- fl[fl$date_evenement > t0 & fl$date_evenement <= t1, , drop = FALSE]
    hors <- fl[!(fl$date_evenement > t0 & fl$date_evenement <= t1), , drop = FALSE]
    if (nrow(fp) && nrow(hors)) {
      net <- sum(ifelse(hors$sens == "recette", 1, -1) * hors$montant_eur)
      rlang::warn(sprintf("%d flux dated outside the period (%s, %s] are ignored: net amount %.2f EUR (not deflated).",
                          nrow(hors), format(t0), format(t1), net),
                  class = "nemeton_vr_flux_hors_periode_partiel")
    }
    if (nrow(fp)) {
      fp$montant_eur <- .vr_deflater(fp$montant_eur, .vr_annee(fp$date_evenement), deflateur, an1)
    }
    if (!nrow(fp)) {
      rlang::warn(if (deux) {
        "No flux falls inside the period: the balance is computed on zero flux."
      } else {
        paste("No flux falls inside the period; there is no balance without a second inventory,",
              "only the cash balance (solde_tresorerie_eur) is returned.")
      }, class = "nemeton_vr_flux_hors_periode")
    }
  }
  signe <- function(f) ifelse(f$sens == "recette", 1, -1) * f$montant_eur
  non_repartis <- if (is.null(fp)) NA_real_ else sum(signe(fp[is.na(fp$id_ugf), , drop = FALSE]))
  lignes_gestion <- c("recette", "travaux", "gestion", "impots", "assurances", "autres")
  somme_ligne <- function(f, l) {
    if (is.null(f) || !nrow(f)) return(0)
    sum(signe(f[.vr_classer_postes(f, FALSE)$ligne %in% l, , drop = FALSE]))
  }
  # meme perimetre que le solde de gestion sans aide : ni subventions ni investissements
  non_repartis_sans_aide <- if (is.null(fp)) NA_real_ else
    somme_ligne(fp[is.na(fp$id_ugf), , drop = FALSE], lignes_gestion)
  if (!is.null(fp) && any(is.na(fp$id_ugf))) {
    rlang::warn("Flux with no UGF (forest level, or UGF unknown to the inventory) are kept, not distributed over the UGF.",
                class = "nemeton_vr_flux_non_reparti")
  }

  # prix (spec 6) puis capital ; la grille couvre les classes des deux inventaires
  cols <- .vr_inv_colonnes
  inv_g <- if (deux) rbind(inv0[, cols, drop = FALSE], inv1[, cols, drop = FALSE]) else inv1[, cols, drop = FALSE]
  grille <- .vr_grille_prix(inv_g, t1, deflateur, flux = fl, lots = lots, prix = prix,
                            statut_foret = statut, correspondance_essences = paquet$correspondance_essences)
  cap1 <- .vr_capital(inv1, grille, "t1")
  cap0 <- if (deux) .vr_capital(inv0, grille, "t0")

  grille_t0 <- NULL
  if (deux && !is.null(prix_t0)) {
    p0 <- as.data.frame(prix_t0, stringsAsFactors = FALSE)
    if (!"annee_prix" %in% names(p0)) p0$annee_prix <- NA_integer_
    p0$annee_prix[is.na(p0$annee_prix)] <- .vr_annee(t0)
    # seule la saisie date de t0 : le repli sur la reference publique n'a pas de sens a t0, son
    # avertissement de statut est retenu ; les autres avertissements passent
    grille_t0 <- withCallingHandlers(
      .vr_grille_prix(inv_g, t1, deflateur, prix = p0, statut_foret = NA_character_),
      nemeton_vr_statut_absent = function(w) invokeRestart("muffleWarning"))
    ess0 <- unique(inv0$essence)
    sans0 <- sort(ess0[ess0 %in% grille_t0$prix$essence[is.na(grille_t0$prix$prix_eur_m3)]])
    if (length(sans0)) {
      rlang::warn(sprintf("No price at t0 for %s: the revaluation is NA.", paste(sans0, collapse = ", ")),
                  class = "nemeton_vr_prix_absent")
    }
  }

  aff <- if (!is.null(fp)) .vr_affouage(fp, lots, grille, inv1)
  var <- if (deux) {
    .vr_variation_capital(inv0, inv1, grille, grille_t0, flux = fp, lots = lots, t0 = t0, t1 = t1,
                          correspondance_essences = paquet$correspondance_essences,
                          affouage = aff, capital_t0 = cap0, capital_t1 = cap1)
  }

  # sinistres (contrat 1.1, lot 3 par. 4.5 et 4.6) : perte de chaque sinistre, puis poste "pertes"
  # du compte d'actifs. Sans fichier : pertes NA, jamais 0 ; le compte n'est pas touche.
  sin_tab <- NULL
  if (!is.null(paquet) && is.data.frame(paquet$sinistres)) {
    sin_tab <- .vr_sinistres_pertes(paquet$sinistres, grille, inv1, cap1, deflateur, an1, t0, t1,
                                    paquet$correspondance_essences)
    if (deux) .vr_sinistres_avertir(sin_tab, cap1)
  }
  # mortalite (sortie de ifn_mortalite()) : element facultatif `mortalite` de la liste `flux` (la signature de
  # bilan_valeur_risque() est gelee par L2-T24 / L3-T27) ; sert seulement a estimer les pertes naturelles (D98)
  mortalite <- if (is.list(paquet)) paquet[["mortalite"]]
  estim <- if (deux && !is.null(sin_tab) && is.data.frame(mortalite)) {
    .vr_pertes_naturelles_estimees(cap0, cap1, mortalite, t0, t1)
  }
  pc <- .vr_sinistres_comptes(sin_tab, if (is.null(paquet)) NA else paquet$exhaustif, estim)
  if (deux && !is.null(sin_tab) && !is.na(pc$cat_eur)) {
    # croissance = cloture - ouverture + prelevements + pertes catastrophiques (par. 4.5)
    var$croissance <- var$croissance + pc$cat_eur
    var$comptes$croissance <- var$croissance
    var$comptes$croissance_m3 <- var$comptes$croissance_m3 + pc$cat_m3
  }
  if (deux) {
    var$pertes <- pc$cat_eur
    var$comptes$pertes <- pc$cat_eur
    var$comptes$pertes_catastrophiques <- pc$cat_eur
    var$comptes$pertes_naturelles <- pc$nat_eur
    var$comptes$pertes_naturelles_source <- pc$nat_source
    var$comptes$pertes_catastrophiques_m3 <- pc$cat_m3
    var$comptes$pertes_naturelles_m3 <- pc$nat_m3
  }

  # bilan (spec 4.2) ; NA tant que le capital ou les flux manquent, jamais zero
  surface <- cap1$surface_ha
  duree <- as.numeric(t1 - t0) / 365.25
  sol <- if (!is.null(fp)) .vr_solde_postes(fp[, c("poste", "sens", "montant_eur"), drop = FALSE],
                                                postes_declares = paquet$postes_declares)
  na <- NA_real_
  vc_var <- if (deux) var$variation_capital else na
  sans_aide <- if (!is.null(sol) && deux) sol$solde_gestion_sans_aide_eur + vc_var else na
  avec_aide <- if (!is.null(sol) && deux) sol$solde_gestion_avec_aide_eur + vc_var else na
  par_na <- list(travaux = na, gestion = na, impots = na, assurances = na, autres = na)
  bilan <- list(
    recettes_gestion_eur = if (is.null(sol)) na else sol$recettes_gestion_eur,
    depenses_gestion_eur = if (is.null(sol)) na else sol$depenses_gestion_eur,
    subventions_eur = if (is.null(sol)) na else sol$subventions_eur,
    solde_gestion_sans_aide_eur = if (is.null(sol)) na else sol$solde_gestion_sans_aide_eur,
    solde_gestion_avec_aide_eur = if (is.null(sol)) na else sol$solde_gestion_avec_aide_eur,
    variation_capital_eur = vc_var,
    bilan_sans_aide_eur = sans_aide,
    bilan_avec_aide_eur = avec_aide,
    bilan_sans_aide_eur_ha_an = if (deux) sans_aide / surface / duree else na,
    bilan_avec_aide_eur_ha_an = if (deux) avec_aide / surface / duree else na,
    investissements_durables_eur = if (is.null(sol)) na else sol$investissements_durables_eur,
    avantage_habitants_eur = if (is.null(aff)) na else aff$avantage_habitants_eur,
    depenses_par_ligne = if (is.null(sol)) par_na else sol$depenses_par_ligne)

  indicatif <- c(.vr_plan_raisons(inv1), if (deux) .vr_plan_raisons(inv0),
                 if (deux && isTRUE(var$indicatif_ventes_sans_lot)) "ventes_sans_lot_recentes")
  # annee de deflateur non publiee, ramenee a la derniere annee de la serie (mission 205)
  if (length(ram$ramenees)) indicatif <- c(indicatif, "deflateur_annee_non_publiee")
  # un bilan NA n'est jamais complet (spec 4.6) : indicatif, avec sa raison
  if (deux && !is.null(paquet) && is.na(sans_aide)) indicatif <- c(indicatif, "bilan_non_calculable")
  # fourchette (spec 4.8) ; un echantillon sans fourchette n'est jamais complet (plan declare
  # connu mais fourchette impossible, ex. strate a une seule placette) : indicatif
  four <- if (deux) {
    .vr_fourchette(inv0, inv1, grille, cap0, cap1,
                   list(vc_t0 = cap0$vc_eur, vc_t1 = var$cloture,
                        variation_capital = vc_var, bilan_sans_aide = sans_aide))
  } else {
    .vr_fourchette(NULL, inv1, grille, NULL, cap1, list(vc_t1 = cap1$vc_eur))
  }
  echantillonne <- any(inv1$mode_inventaire == "echantillon") ||
    (deux && any(inv0$mode_inventaire == "echantillon"))
  if (echantillonne && is.null(four)) indicatif <- c(indicatif, "fourchette_non_calculable")
  indicatif <- unique(indicatif)
  statut_bilan <- if (!deux) {
    "sans_second_inventaire"
  } else if (is.null(paquet)) {
    "sans_flux"
  } else if (!nrow(fp)) {
    "sans_flux_en_periode"
  } else if (length(indicatif)) {
    "indicatif"
  } else {
    "complet"
  }

  comptes <- if (deux) var$comptes else
    list(ouverture = na, croissance = na, prelevements = na, pertes = na, reevaluation = na, cloture = na,
         prelevements_m3 = na, croissance_m3 = na, pertes_catastrophiques = na, pertes_naturelles = na,
         pertes_catastrophiques_m3 = na, pertes_naturelles_m3 = na)

  # par UGF : variation du capital (valeur brute, hors retrait des ventes non exploitees)
  vc_ug <- function(cap) cap$par_ugf$vc_eur[match(communes, cap$par_ugf$id_ugf)]
  par_ugf <- data.frame(
    id_ugf = communes,
    variation_capital_eur = if (deux) vc_ug(cap1) - vc_ug(cap0) else rep(na, length(communes)),
    flux_eur = if (is.null(fp)) rep(na, length(communes)) else
      vapply(communes, function(u) sum(signe(fp[!is.na(fp$id_ugf) & fp$id_ugf == u, , drop = FALSE])), numeric(1)),
    stringsAsFactors = FALSE)
  # decomposition de flux_eur : gestion (= solde sans aide du bilan), subventions, investissements
  par_ug <- function(l) if (is.null(fp)) rep(na, length(communes)) else
    vapply(communes, function(u) somme_ligne(fp[!is.na(fp$id_ugf) & fp$id_ugf == u, , drop = FALSE], l), numeric(1))
  par_ugf$flux_gestion_sans_aide_eur <- par_ug(lignes_gestion)
  par_ugf$flux_subventions_eur <- par_ug("subventions")
  par_ugf$flux_investissements_eur <- par_ug("investissement")

  # etat interne rendu a production_valeur() (lot 2) : memes calculs, aucune duplication
  sin_pertes <- NULL
  if (deux && !is.null(sin_tab) && !is.na(pc$cat_eur)) {
    t_ <- sin_tab[sin_tab$en_periode & sin_tab$exceptionnel, , drop = FALSE]
    if (nrow(t_)) {
      sin_pertes <- list(sans_ugf = anyNA(t_$id_ugf),
                         eur = tapply(t_$perte_stock_eur, t_$id_ugf, sum),
                         m3 = tapply(t_$perte_stock_m3, t_$id_ugf, sum))
    }
  }
  etat$interne <- list(sin_pertes = sin_pertes, inv0 = inv0, inv1 = inv1, inv_g = inv_g, t0 = t0, t1 = t1, deux = deux, grille = grille,
                       cap0 = cap0, cap1 = cap1, var = var, aff = aff, fp = fp, fl = fl, lots = lots,
                       deflateur = deflateur, statut = statut,
                       correspondance = paquet$correspondance_essences, correspondance_ugf = paquet$correspondance_ugf,
                       communes = communes)

  list(
    statut = statut_bilan,
    periode = list(t0 = t0, t1 = t1, duree_ans = duree),
    bilan = bilan,
    solde_tresorerie_eur = if (!deux && !is.null(fp)) sum(signe(fp)) else na,
    capital = list(
      vc_t0_eur = if (deux) cap0$vc_eur else na,
      vc_t1_eur = if (deux) var$cloture else cap1$vc_eur,
      vc_partiel_eur = cap1$vc_partiel_eur,
      essences_sans_prix = sort(unique(c(cap1$essences_sans_prix, cap0$essences_sans_prix))),
      surface_ha = surface,
      par_classe = rbind(cap0$par_classe, cap1$par_classe)),
    comptes_actifs = comptes,
    sinistres = sin_tab,
    sinistres_meta = if (is.null(paquet)) NULL else
      list(exhaustif = paquet$exhaustif, annees_observees = paquet$annees_observees),
    fourchette = four,
    prix = grille$prix,
    taux = .vr_taux(taux_p, inv1, communes),
    deflateur = info_defl,
    ugf_exclues = exclues,
    flux_non_repartis_eur = non_repartis,
    flux_non_repartis_sans_aide_eur = non_repartis_sans_aide,
    ventes_sans_lot_recentes = if (deux) var$ventes_sans_lot_recentes else
      data.frame(id_flux = character(), date_evenement = as.Date(character()),
                 montant_eur = numeric(), quantite = numeric(), stringsAsFactors = FALSE),
    par_ugf = par_ugf,
    indicatif_raisons = indicatif,
    lots_non_exploites = if (deux) var$lots_non_exploites else NULL)
}
