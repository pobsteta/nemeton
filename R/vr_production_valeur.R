#' Value production of a forest (spec 076, lot 2)
#'
#' Net annual increment of the value of the stock, in euros per hectare and year,
#' with its split into a volume effect and a composition effect (better-paid
#' wood), the operating rate of the capital, the withdrawal rate and a sampling
#' interval. Euros of the year of `t1`, one price grid (the revaluation is a
#' memo item, outside the result).
#'
#' Mode: two inventories give `mesure` (net increment, LMDI split); one
#' inventory and an increment table give `reference` (diameter growth, logarithms
#' for a full inventory, passage probability for a sample); both give `mesure`
#' with the `reference` beside it and the gap; one inventory alone gives
#' `sans_accroissement`.
#'
#' Statuses: `sans_accroissement`, `croissance_nulle_ou_negative` (a flux package
#' is given and the growth is zero or negative: no withdrawal rate),
#' `sans_second_inventaire` (reference mode with no caveat), `indicatif`,
#' `complet`. A `NA` result is never `complet`. The reasons of `indicatif` are in
#' `indicatif_raisons` (among them `recrutement_non_separe`,
#' `part_composition_non_mesurable`, `vente_sans_volume`, `tarif_absent`,
#' `tarif_different`, `precomptage_different`, `coupes_apres_inventaire`,
#' `accroissement_net_negatif`, `gradient_prix_negatif`, `ecorce_sous_ecorce`,
#' `prix_date_apres_t1`, `deflateur_annee_non_publiee`, `essence_nouvelle`,
#' `essence_disparue`, `accroissement_absent`, `prix_classe_suivante_absent`).
#' Classed warnings: `nemeton_vr_prod_accroissement_absent`,
#' `nemeton_vr_prod_classe_sans_prix`, `nemeton_vr_prod_precomptage`,
#' `nemeton_vr_prod_essence_nouvelle`, `nemeton_vr_prod_essence_hors_inventaire`,
#' `nemeton_vr_qualite_ignoree`, and those of [bilan_valeur_risque()].
#'
#' The column `qualite` of the inventories and of `prix` is ignored. The optional
#' column `precomptage_cm` of an inventory (one value per inventory) is compared
#' between `t0` and `t1`; the optional column `inventaire` (`t0` / `t1`) of
#' `tarif_volume` lets the cubing tariff differ between the two dates.
#'
#' @inheritParams bilan_valeur_risque
#' @param accroissement_diametre Data frame `essence`, `classe_diametre_cm`,
#'   `accroissement_cm_an`, `convention_classe` (`centree` / `borne_inf`),
#'   `grandeur` (`diametre`), `ecorce` (`sous_ecorce` / `sur_ecorce`), `source`;
#'   optional `n_arbres`. A missing column is the error
#'   `nemeton_vr_prod_accroissement_colonne`, a negative, non-finite or unknown
#'   value `nemeton_vr_prod_accroissement_invalide`. `sous_ecorce` makes the
#'   result `indicatif` (`ecorce_sous_ecorce`).
#' @param tarif_volume Data frame `essence`, `type` (Schaeffer `SCHR`, `SCHI`,
#'   `SCHL`, `SCHTL`), `numero`: only the ratio `v(D + 5) / v(D)` is read.
#'
#' @return A list: `statut`, `indicatif_raisons`, `mode`, `libelle`, `periode`,
#'   `production` (`delta_eur_ha_an`, `part_composition_eur_ha_an`,
#'   `part_volume_eur_ha_an`, `part_composition_pct`, `delta_volume_m3_ha_an`,
#'   `croissance_valeur_eur`, `croissance_volume_m3`, `delta_partiel_eur_ha_an`,
#'   `essences_sans_prix`, `classes_sans_prix`, `classes_sans_gradient`,
#'   `ecart_ventes_sans_lot_eur`, `ordre_grandeur_vente_sans_volume_eur_ha_an`),
#'   `taux_fonctionnement` (`valeur`, `denominateur`, `vc_eur_ha`, `taux_r`,
#'   `source_taux_r`, `ecart`), `prelevement` (`volume_m3`, `valeur_eur`,
#'   `taux_volume`, `taux_valeur`, `lecture`, `nature`), `effet_des_cours`
#'   (`reevaluation_pour_memoire_eur`), `fourchette` (`delta_eur_ha_an`,
#'   `methode`; `NULL` when not computable), `par_ugf`, `par_classe`, `reference`
#'   and `ecart_reference_mesure_eur_ha_an` (both modes), `ecart_reference_mesure_causes`,
#'   `notes`, and `capital`, `taux`, `prix`, `deflateur`, `ugf_exclues` taken from
#'   the lot 1.
#'
#' @section Lifecycle:
#' Experimental (spec 076, lot 2).
#'
#' @examples
#' inv <- function(date, n) {
#'   data.frame(id_ugf = "U1", surface_ugf_ha = 10, date_inventaire = date,
#'              mode_inventaire = "plein", essence = "CHSE", diametre_cm = 40,
#'              volume_m3 = 1, nb_tiges = 1L)[rep(1, n), ]
#' }
#' prix <- data.frame(essence = "CHSE", prix_eur_m3 = 80, annee_prix = 2025L)
#' defl <- data.frame(annee = 2015:2026, indice = 100, serie_id = "demo", source = "demo")
#' r <- production_valeur(inv("2025-01-01", 500), inv("2020-01-01", 400),
#'                        prix = prix, deflateur = defl)
#' r$libelle
#' r$production$delta_eur_ha_an
#' @md
#' @export
production_valeur <- function(inventaire_t1, inventaire_t0 = NULL, flux = NULL,
                              accroissement_diametre = NULL, tarif_volume = NULL, date_calcul = NULL,
                              prix = NULL, prix_t0 = NULL, deflateur = NULL,
                              taux_proprietaire = NULL, statut_foret = NULL) {
  taux_p <- .vr_taux_valider(taux_proprietaire)
  g <- .vr_accroissement_lire(accroissement_diametre)
  tarif <- .vr_tarif_lire(tarif_volume)

  # qualite : ignoree (licence PUafi bloquante, spec par. 6), jamais lue
  a_qualite <- any(vapply(list(inventaire_t1, inventaire_t0, prix), function(x) {
    !is.null(x) && "qualite" %in% names(x)
  }, logical(1)))
  if (a_qualite) {
    rlang::warn("The column `qualite` is ignored by production_valeur() (no grid by quality).",
                class = "nemeton_vr_qualite_ignoree")
    sans_q <- function(x) if (!is.null(x) && "qualite" %in% names(x)) x[, setdiff(names(x), "qualite"), drop = FALSE] else x
    inventaire_t1 <- sans_q(as.data.frame(inventaire_t1, stringsAsFactors = FALSE))
    if (!is.null(inventaire_t0)) inventaire_t0 <- sans_q(as.data.frame(inventaire_t0, stringsAsFactors = FALSE))
    prix <- sans_q(prix)
  }
  raisons <- character()
  notes <- character()

  # precomptage : une valeur par inventaire (colonne facultative `precomptage_cm`)
  if (!is.null(inventaire_t0) && "precomptage_cm" %in% names(inventaire_t1) &&
      "precomptage_cm" %in% names(inventaire_t0)) {
    p1 <- unique(stats::na.omit(inventaire_t1$precomptage_cm))
    p0 <- unique(stats::na.omit(inventaire_t0$precomptage_cm))
    if (length(p0) && length(p1) && !setequal(p0, p1)) {
      rlang::warn(sprintf("Different pre-count threshold between t0 (%s) and t1 (%s) : the increment is indicative.",
                          paste(p0, collapse = ", "), paste(p1, collapse = ", ")),
                  class = "nemeton_vr_prod_precomptage")
      raisons <- c(raisons, "precomptage_different")
    }
  }

  # prix dates apres t1 (spec par. 10, L2-T19 ; D17) : ramenes a t1, aucune deflation ; l'annee
  # n'est pas publiee si elle depasse la serie du deflateur
  deflateur_serie <- if (is.null(deflateur)) lire_deflateur_ipc() else deflateur
  t1_prevu <- if (!is.null(inventaire_t0) || is.null(date_calcul)) {
    as.Date(as.character(inventaire_t1$date_inventaire[1]))
  } else as.Date(date_calcul)
  if (!is.null(prix) && all(c("annee_prix", "essence") %in% names(prix)) && !is.na(t1_prevu)) {
    prix <- as.data.frame(prix, stringsAsFactors = FALSE)
    ap <- suppressWarnings(as.integer(prix$annee_prix))
    apres <- !is.na(ap) & ap > .vr_annee(t1_prevu)
    if (any(apres)) {
      raisons <- c(raisons, "prix_date_apres_t1")
      if (any(ap[apres] > max(deflateur_serie$annee))) {
        raisons <- c(raisons, "deflateur_annee_non_publiee")
        rlang::warn(sprintf("Price year(s) after the last published deflator year %d, brought back to t1 with no deflation.",
                            max(deflateur_serie$annee)), class = "nemeton_vr_deflateur_annee_non_publiee")
      }
      prix$annee_prix[apres] <- .vr_annee(t1_prevu)
    }
  }

  # lot 1 : meme montage, l'etat interne est rendu par .vr_bilan()
  etat <- new.env()
  etat$plan <- list()
  bilan <- .vr_muet_plan_inconnu(
    .vr_bilan(inventaire_t1, inventaire_t0, flux, date_calcul, prix, prix_t0, deflateur_serie, taux_p,
              statut_foret, etat))
  if (length(etat$plan)) {
    rlang::warn(sprintf("Incomplete sampling plan in inventory %s: %s",
                        paste(names(etat$plan), collapse = " and "),
                        paste(unique(unlist(etat$plan)), collapse = " | ")),
                class = "nemeton_vr_plan_inconnu")
  }
  it <- etat$interne
  deux <- it$deux
  t0 <- it$t0
  t1 <- it$t1
  an1 <- .vr_annee(t1)
  surf <- it$cap1$surface_ha
  duree <- as.numeric(t1 - t0) / 365.25
  mode <- if (deux) "mesure" else if (!is.null(g)) "reference" else "sans_accroissement"

  # raisons communes, venues du lot 1 (plan d'echantillonnage, deflateur, ventes sans lot recentes)
  raisons <- c(raisons, setdiff(bilan$indicatif_raisons, "bilan_non_calculable"))
  if (deux && length(.vr_tarif_differents(tarif))) raisons <- c(raisons, "tarif_different")
  if (!is.null(g) && any(g$ecorce == "sous_ecorce")) raisons <- c(raisons, "ecorce_sous_ecorce")

  # grille etendue aux classes c + 5 (delta de reference) ; les avertissements sont deja sortis
  grille_ext <- suppressWarnings(
    .vr_grille_prix(it$inv_g, t1, it$deflateur, flux = it$fl, lots = it$lots, prix = prix,
                    statut_foret = it$statut, correspondance_essences = it$correspondance,
                    etendre = TRUE))
  nonsuiv <- !grille_ext$prix$suivante
  sans_classe <- !any(grille_ext$prix$prix_par_classe[nonsuiv], na.rm = TRUE)

  # --- reference (un inventaire + table) ---
  ref <- NULL
  if (!is.null(g)) {
    ref <- .vr_delta_reference(it$inv1, grille_ext$prix, g, tarif, "t1")
  }
  nature_ref <- "de r\u00e9f\u00e9rence, brut, arbres sains \u2014 non comparable \u00e0 ifn_taux_prelevement()"

  prel <- list(volume_m3 = NA_real_, valeur_eur = NA_real_, taux_volume = NA_real_,
               taux_valeur = NA_real_, lecture = NA_character_, nature = NA_character_)
  prod_vide <- list(delta_eur_ha_an = NA_real_, part_composition_eur_ha_an = NA_real_,
                    part_volume_eur_ha_an = NA_real_, part_composition_pct = NA_real_,
                    delta_volume_m3_ha_an = NA_real_, croissance_valeur_eur = NA_real_,
                    croissance_volume_m3 = NA_real_, delta_partiel_eur_ha_an = NA_real_,
                    essences_sans_prix = character(), classes_sans_prix = character(),
                    classes_sans_gradient = character(), ecart_ventes_sans_lot_eur = NA_real_,
                    ordre_grandeur_vente_sans_volume_eur_ha_an = NA_real_)
  fusion <- function(base, nouveau) { base[names(nouveau)] <- nouveau; base }
  lecture <- function(taux) {
    if (is.na(taux)) return(NA_character_)
    if (abs(taux - 1) < 1e-9) "stable" else if (taux < 1) "capitalisation" else "decapitalisation"
  }
  fourchette <- NULL
  libelle <- "production non calculable"
  par_classe <- NULL
  par_ugf <- NULL
  reevaluation <- NA_real_
  vc_moyen_ha <- NA_real_
  denominateur <- NA_character_
  croissance_nulle <- FALSE

  if (mode == "mesure") {
    net <- .vr_accroissement_net(it$cap0, it$cap1, it$var, it$fp, it$lots, it$grille, it$inv1, t0, t1,
                                 correspondance_essences = it$correspondance, affouage = it$aff)
    production <- fusion(prod_vide, net$production)
    raisons <- c(raisons, net$raisons)
    libelle <- net$libelle
    if (sans_classe) {
      # une grille sans classe ne mesure pas la composition (spec par. 7) : jamais zero
      production$part_composition_eur_ha_an <- NA_real_
      production$part_composition_pct <- NA_real_
      raisons <- c(raisons, "part_composition_non_mesurable")
    }
    vc_moyen_ha <- (it$cap0$vc_eur + it$var$cloture) / 2 / surf
    denominateur <- "capital_moyen"
    cv <- production$croissance_volume_m3
    cval <- production$croissance_valeur_eur
    ok_c <- !is.na(cv) && cv > 0
    prel <- list(volume_m3 = net$prelevements$volume_m3, valeur_eur = net$prelevements$valeur_eur,
                 taux_volume = if (ok_c) net$prelevements$volume_m3 / cv else NA_real_,
                 taux_valeur = if (!is.na(cval) && cval > 0) net$prelevements$valeur_eur / cval else NA_real_,
                 lecture = NA_character_, nature = "mesur\u00e9 (comptes d'actifs)")
    prel$lecture <- lecture(prel$taux_volume)
    croissance_nulle <- !is.null(flux) && ((!is.na(cv) && cv <= 0) || (!is.na(cval) && cval <= 0))
    reevaluation <- it$var$comptes$reevaluation
    # fourchette : celle de variation_capital du lot 1, decalee des prelevements (exacts)
    fv <- bilan$fourchette$variation_capital
    if (!is.null(bilan$fourchette) && !anyNA(fv) && !is.na(cval)) {
      decalage <- cval - bilan$bilan$variation_capital_eur
      fourchette <- list(delta_eur_ha_an = (fv + decalage) / surf / duree,
                         methode = bilan$fourchette$methode)
    }
    # niveau et table par classe / par UGF (variation du capital, avant retrait des prelevements)
    pc <- it$cap1$par_classe
    echant <- any(it$inv1$mode_inventaire == "echantillon") || any(it$inv0$mode_inventaire == "echantillon")
    par_classe <- data.frame(essence = pc$essence, classe_diametre_cm = pc$classe_diametre_cm,
                             niveau = if (echant) "classe" else "arbre",
                             methode_passage = NA_character_, gradient = NA_character_,
                             stringsAsFactors = FALSE)[seq_len(nrow(pc)), , drop = FALSE]
    pu <- it$cap1$par_ugf
    pu0 <- it$cap0$par_ugf
    par_ugf <- data.frame(id_ugf = pu$id_ugf,
                          variation_capital_eur_ha_an = (pu$vc_eur - pu0$vc_eur[match(pu$id_ugf, pu0$id_ugf)]) /
                            pu$surface_ugf_ha / duree,
                          stringsAsFactors = FALSE)
    if (!is.null(ref)) {
      d_ref <- ref$production$delta_eur_ha_an
      notes <- c(notes, "l'\u00e9cart r\u00e9f\u00e9rence \u2212 mesur\u00e9 a trois causes, non chiffr\u00e9es s\u00e9par\u00e9ment : vigueur des arbres sains (la r\u00e9f\u00e9rence est une borne haute), recrutement (absent de la r\u00e9f\u00e9rence), mortalit\u00e9 (absente de la r\u00e9f\u00e9rence)")
    }
  } else if (mode == "reference") {
    production <- fusion(prod_vide, ref$production)
    libelle <- "accroissement de r\u00e9f\u00e9rence"
    raisons <- c(raisons, ref$raisons)
    vc_moyen_ha <- it$cap1$vc_eur / surf
    denominateur <- "vc_t1"
    par_classe <- ref$par_classe
    par_ugf <- if (nrow(par_classe)) {
      stats::aggregate(delta_eur_ha_an ~ id_ugf, par_classe, function(x) if (anyNA(x)) NA_real_ else sum(x),
                       na.action = stats::na.pass)
    } else data.frame(id_ugf = character(), delta_eur_ha_an = numeric())
    notes <- c(notes, "borne basse (pas de recrutement) ; borne haute si la table d'accroissement est celle des arbres sains")
    # prelevements de la fenetre ]date_inventaire, date_calcul] ; NA sans date_calcul
    prel$nature <- nature_ref
    if (!is.null(date_calcul) && duree > 0) {
      l <- it$lots
      vol <- 0
      val <- 0
      coupes <- FALSE
      if (!is.null(l) && nrow(l)) {
        de <- as.Date(l$date_exploitation)
        k <- !is.na(de) & de > t0 & de <= t1
        coupes <- any(k)
        lk <- data.frame(code = .vr_prix_code_essence(l$essence[k], it$correspondance),
                         classe_diametre_cm = as.numeric(l$classe_diametre_cm[k]),
                         volume_m3 = as.numeric(l$volume_m3[k]), stringsAsFactors = FALSE)
        vol <- sum(lk$volume_m3)
        v <- .vr_variation_valeur_lots(lk, it$grille$prix, it$inv1)$valeur
        val <- if (anyNA(v)) NA_real_ else sum(v)
      }
      aff_v <- if (is.null(it$aff)) 0 else as.numeric(it$aff$volume_delivre_m3)
      aff_c <- if (is.null(it$aff)) 0 else as.numeric(it$aff$valeur_sur_pied_eur)
      if (coupes) raisons <- c(raisons, "coupes_apres_inventaire")
      cv <- production$delta_volume_m3_ha_an * surf * duree
      cval <- production$delta_eur_ha_an * surf * duree
      production$croissance_volume_m3 <- cv
      production$croissance_valeur_eur <- cval
      prel$volume_m3 <- vol + aff_v
      prel$valeur_eur <- val + aff_c
      prel$taux_volume <- if (!is.na(cv) && cv > 0) prel$volume_m3 / cv else NA_real_
      prel$taux_valeur <- if (!is.na(cval) && cval > 0) prel$valeur_eur / cval else NA_real_
      prel$lecture <- lecture(prel$taux_volume)
      croissance_nulle <- !is.null(flux) && !is.na(cv) && cv <= 0
    }
    if (any(par_classe$methode_passage == "passage")) {
      notes <- c(notes, paste("\u00e9chantillonnage : formule de passage (probabilit\u00e9 g/5 x saut de valeur), non comparable en niveau",
                              "\u00e0 un inventaire en plein (logarithmes ; environ +29 % sur la for\u00eat d'essai L2-A)"))
    }
  } else {
    production <- prod_vide
  }

  if (!is.null(g) && any(g$convention_classe == "centree")) {
    notes <- c(notes, "convention `centree` : accroissement d'une classe = moyenne des deux classes centr\u00e9es qui l'encadrent")
  }

  # taux de fonctionnement (D10) : delta / capital moyen (mesure) ou Vc_t1 (reference), a cote de r
  delta <- production$delta_eur_ha_an
  taux_fct <- if (is.na(delta) || is.na(vc_moyen_ha) || vc_moyen_ha == 0) NA_real_ else delta / vc_moyen_ha
  tr <- bilan$taux
  r_val <- if (length(tr$valeur) == 1L) as.numeric(tr$valeur) else NA_real_
  taux_fonctionnement <- list(valeur = taux_fct, denominateur = denominateur, vc_eur_ha = vc_moyen_ha,
                              taux_r = if (length(tr$valeur) == 1L) r_val else tr$valeur,
                              source_taux_r = tr$source,
                              ecart = if (is.na(taux_fct) || is.na(r_val)) NA_real_ else taux_fct - r_val)

  # mode double : reference a cote, ecart et ses trois causes
  reference <- NULL
  ecart <- NULL
  causes <- NULL
  if (mode == "mesure" && !is.null(ref)) {
    reference <- c(fusion(prod_vide, ref$production), list(par_classe = ref$par_classe, raisons = ref$raisons))
    ecart <- ref$production$delta_eur_ha_an - delta
    causes <- c("vigueur des arbres sains (la r\u00e9f\u00e9rence est une borne haute)",
                "recrutement (absent de la r\u00e9f\u00e9rence, pr\u00e9sent du mesur\u00e9)",
                "mortalit\u00e9 (absente de la r\u00e9f\u00e9rence, pr\u00e9sente du mesur\u00e9)")
  }

  raisons <- unique(raisons)
  statut <- if (mode == "sans_accroissement") {
    "sans_accroissement"
  } else if (croissance_nulle) {
    "croissance_nulle_ou_negative"
  } else if (length(raisons) || is.na(delta)) {
    "indicatif"
  } else if (mode == "reference") {
    "sans_second_inventaire"
  } else {
    "complet"
  }

  c(list(statut = statut, indicatif_raisons = raisons, mode = mode, libelle = libelle,
         periode = bilan$periode, production = production,
         taux_fonctionnement = taux_fonctionnement, prelevement = prel,
         effet_des_cours = list(reevaluation_pour_memoire_eur = reevaluation),
         fourchette = fourchette, par_ugf = par_ugf, par_classe = par_classe,
         reference = reference, ecart_reference_mesure_eur_ha_an = ecart,
         ecart_reference_mesure_causes = causes, notes = notes,
         capital = bilan$capital, taux = bilan$taux, prix = bilan$prix,
         deflateur = bilan$deflateur, ugf_exclues = bilan$ugf_exclues))
}
