# Accroissement net du lot 2 « Production de valeur » (spec 076, spec-lot2.md par. 4.2 et 4.4,
# mission 241 ; L2-T5, T6, T26, T31). Fonction interne : production_valeur() (mission 5 de
# l'annexe A) l'assemblera avec les taux, le statut et la fourchette.
#
# Accroissement net = croissance du compte d'actifs du lot 1 (grille unique de t1), rapportee a la
# surface et a la duree. Decomposition LMDI (Ang 2004) par essence puis somme, exacte :
#   Vc* = Vc_t1 + prelevements_valeur ; V* = V_t1 + prelevements_volume ;
#   L = (Vc* - Vc_t0) / ln(Vc*/Vc_t0) ;
#   effet_volume = L ln(V*/V_t0) ; effet_composition = L ln((Vc*/V*)/(Vc_t0/V_t0)).
# Le retrait des ventes non exploitees s'annule des deux cotes : seuls les lots exploites, les
# ventes sans lot et l'affouage entrent dans Vc* et V*. Jamais de zero invente : un manque rend NA.

# Ventes `bois_sur_pied` de la periode sans lot (D7). flux : flux de la periode, en euros de t1 ;
# lots : lots du paquet. Rend une ligne par vente : id_flux, date_evenement, montant_eur, code,
# volume_m3 (NA sans quantite en m3), recente (moins de deux ans avant t1, indicatif du lot 1).
.vr_ventes_sans_lot <- function(flux, lots, t0, t1, correspondance_essences = NULL) {
  vide <- data.frame(id_flux = character(), date_evenement = as.Date(character()),
                     montant_eur = numeric(), code = character(), volume_m3 = numeric(),
                     recente = logical(), id_ugf = character(), stringsAsFactors = FALSE)
  if (is.null(flux) || !nrow(flux)) return(vide)
  ids_lots <- if (!is.null(lots) && nrow(lots)) as.character(lots$id_flux) else character()
  d <- as.Date(flux$date_evenement)
  k <- flux$poste == "bois_sur_pied" & flux$sens == "recette" & !flux$id_flux %in% ids_lots &
    !is.na(d) & d > t0 & d <= t1
  v <- flux[k, , drop = FALSE]
  if (!nrow(v)) return(vide)
  ess <- if ("essence" %in% names(v)) as.character(v$essence) else rep(NA_character_, nrow(v))
  code <- .vr_prix_code_essence(ess, correspondance_essences, avertir = TRUE)
  q <- if ("quantite" %in% names(v)) suppressWarnings(as.numeric(v$quantite)) else rep(NA_real_, nrow(v))
  u <- if ("unite" %in% names(v)) as.character(v$unite) else rep(NA_character_, nrow(v))
  q[is.na(u) | u != "m3"] <- NA_real_              # seule une quantite en m3 donne un volume
  borne <- seq(as.Date(t1), by = paste0("-", .vr_variation_fenetre_ventes_ans, " years"), length.out = 2)[2]
  data.frame(id_flux = as.character(v$id_flux), date_evenement = as.Date(v$date_evenement),
             montant_eur = as.numeric(v$montant_eur), code = code, volume_m3 = q,
             recente = as.Date(v$date_evenement) > borne,
             id_ugf = if ("id_ugf" %in% names(v)) as.character(v$id_ugf) else NA_character_,
             stringsAsFactors = FALSE)
}

# Ventes sans lot valorisees (D7, C.2), communes aux modes mesure et reference : prix unique, ou
# moyenne ponderee par le volume d'inventaire (avertissement nemeton_vr_prix_moyen_toutes_classes) ;
# `prix` : grille de prix de t1 ; `inv1` : inventaire (poids) ; surf, duree : surface (ha) et duree
# (ans) de la periode. Rend list(sl, avec_q, val_sl, ecart_eur, vol_sl, ordre) : `ecart_eur` NA si un
# prix manque (jamais zero), `ordre` = ordre de grandeur des ventes sans quantite (D13, EUR/ha/an).
.vr_ventes_sans_lot_valorisees <- function(flux, lots, t0, t1, prix, inv1, surf, duree,
                                           correspondance_essences = NULL) {
  sl <- .vr_ventes_sans_lot(flux, lots, t0, t1, correspondance_essences)
  avec_q <- !is.na(sl$volume_m3)
  val_sl <- rep(NA_real_, nrow(sl))
  moyen <- character()
  for (i in which(avec_q)) {
    p <- .vr_affouage_prix(prix, sl$code[i], NA_real_, inv1)
    if (!is.na(p$prix)) val_sl[i] <- sl$volume_m3[i] * p$prix
    if (isTRUE(p$moyen)) moyen <- c(moyen, sl$code[i])
  }
  if (length(moyen)) {
    rlang::warn(sprintf("Ventes sans lot : prix moyen des classes applique pour %s.",
                        paste(unique(moyen), collapse = ", ")),
                class = "nemeton_vr_prix_moyen_toutes_classes")
  }
  if (any(avec_q & is.na(val_sl))) {
    rlang::warn("Ventes sans lot : pas de prix pour l'essence, prelevement non valorise (NA, jamais zero).",
                class = "nemeton_vr_prelevement_prix_absent")
  }
  sans_q <- !avec_q
  list(sl = sl, avec_q = avec_q, val_sl = val_sl,
       ecart_eur = if (any(avec_q)) { if (anyNA(val_sl[avec_q])) NA_real_ else sum(val_sl[avec_q]) } else 0,
       vol_sl = sum(sl$volume_m3[avec_q]),
       ordre = if (any(sans_q)) sum(sl$montant_eur[sans_q]) / surf / duree else NA_real_)
}

# Somme par essence d'un vecteur ; NA si une valeur de l'essence est NA.
.vr_somme_essence <- function(x, essence, essences) {
  vapply(essences, function(e) {
    z <- x[!is.na(essence) & essence == e]
    if (!length(z)) 0 else if (anyNA(z)) NA_real_ else sum(z)
  }, numeric(1))
}

# Accroissement net et sa decomposition LMDI.
# cap0, cap1 : .vr_capital() de t0 et t1 (grille de t1) ; var : .vr_variation_capital() ;
# flux, lots : flux de la periode (euros de t1) et lots du paquet ; grille : prix de t1 ;
# inv1 : inventaire de t1 (poids du prix moyen, C.2) ; affouage : .vr_affouage() ou NULL.
# Rend list(production, prelevements, par_essence, raisons, libelle) ; production :
#   delta_eur_ha_an, part_volume_eur_ha_an, part_composition_eur_ha_an, part_composition_pct,
#   delta_volume_m3_ha_an, croissance_valeur_eur, croissance_volume_m3, ecart_ventes_sans_lot_eur,
#   ordre_grandeur_vente_sans_volume_eur_ha_an ;
#   prelevements : volume_m3, valeur_eur (lot 1 + ventes sans lot avec quantite).
# raisons : `recrutement_non_separe` (toujours, au niveau de la part ; ne compte pas dans le statut),
#   `vente_sans_volume`, `ventes_sans_lot_recentes`, `accroissement_net_negatif`,
#   `essence_nouvelle`, `essence_disparue`.
.vr_accroissement_net <- function(cap0, cap1, var, flux, lots, grille, inv1, t0, t1,
                                  correspondance_essences = NULL, affouage = NULL) {
  prix <- if (is.data.frame(grille)) grille else grille$prix
  surf <- cap1$surface_ha
  duree <- as.numeric(as.Date(t1) - as.Date(t0)) / 365.25
  vsl <- .vr_ventes_sans_lot_valorisees(flux, lots, t0, t1, prix, inv1, surf, duree, correspondance_essences)
  sl <- vsl$sl
  avec_q <- vsl$avec_q
  val_sl <- vsl$val_sl
  ecart_eur <- vsl$ecart_eur
  vol_sl <- vsl$vol_sl
  sans_q <- !avec_q
  ordre <- vsl$ordre

  prel_vol <- var$comptes$prelevements_m3 + vol_sl
  prel_val <- var$prelevements + ecart_eur
  croiss_val <- var$croissance + ecart_eur
  croiss_vol <- var$comptes$croissance_m3 + vol_sl

  # --- LMDI par essence ---
  pc0 <- cap0$par_classe
  pc1 <- cap1$par_classe
  ess <- sort(unique(c(pc0$essence, pc1$essence)))
  agr <- function(pc, col) .vr_somme_essence(pc[[col]], pc$essence, ess)
  v0 <- agr(pc0, "volume_m3"); vc0 <- agr(pc0, "valeur_eur")
  v1 <- agr(pc1, "volume_m3"); vc1 <- agr(pc1, "valeur_eur")
  ex <- var$exploites_par_essence
  ex_v <- .vr_somme_essence(ex$volume_m3, ex$code, ess)
  ex_c <- .vr_somme_essence(ex$valeur_eur, ex$code, ess)
  sl_v <- .vr_somme_essence(sl$volume_m3[avec_q], sl$code[avec_q], ess)
  sl_c <- .vr_somme_essence(val_sl[avec_q], sl$code[avec_q], ess)
  # affouage sans essence : reparti au prorata du volume de t1 (choix prudent, note au statut)
  aff_v <- aff_c <- rep(0, length(ess))
  if (!is.null(affouage)) {
    part <- if (sum(v1, na.rm = TRUE) > 0) v1 / sum(v1) else rep(1 / length(ess), length(ess))
    aff_v <- as.numeric(affouage$volume_delivre_m3) * part
    aff_c <- as.numeric(affouage$valeur_sur_pied_eur) * part
  }
  vstar <- v1 + ex_v + sl_v + aff_v
  cstar <- vc1 + ex_c + sl_c + aff_c

  # garde-fou : un lot exploite (ou une vente sans lot) dont l'essence n'est dans aucun des deux
  # inventaires ne s'additionne a aucune essence : la somme des parts s'ecarterait de delta en silence
  hors <- sort(unique(stats::na.omit(c(ex$code[!ex$code %in% ess],
                                       sl$code[avec_q & !sl$code %in% ess]))))
  if (length(hors)) {
    rlang::warn(sprintf("Prelevement d'essence absente des deux inventaires, hors de la decomposition : %s.",
                        paste(hors, collapse = ", ")),
                class = "nemeton_vr_prod_essence_hors_inventaire")
  }
  nouvelle <- !is.na(v0) & v0 <= 0
  disparue <- !nouvelle & !is.na(vstar) & !is.na(cstar) & (vstar <= 0 | cstar <= 0)
  dec <- !nouvelle & !disparue
  L <- .vr_lmdi_poids(vc0, cstar)
  eff_vol <- ifelse(dec, L * log(vstar / v0), cstar - vc0)          # croissance entiere en volume
  eff_comp <- ifelse(dec, L * log((cstar / vstar) / (vc0 / v0)), NA_real_)
  if (any(nouvelle)) {
    rlang::warn(sprintf("Essence nouvelle (absente a t0), croissance classee en effet de volume : %s.",
                        paste(ess[nouvelle], collapse = ", ")),
                class = "nemeton_vr_prod_essence_nouvelle")
  }
  par_essence <- data.frame(essence = ess, volume_t0_m3 = v0, volume_t1_m3 = v1, capital_t0_eur = vc0,
                            capital_t1_eur = vc1, prelevements_volume_m3 = ex_v + sl_v + aff_v,
                            prelevements_valeur_eur = ex_c + sl_c + aff_c,
                            effet_volume_eur = eff_vol, effet_composition_eur = eff_comp,
                            stringsAsFactors = FALSE)
  # composition totale : somme des essences mesurables (une essence nouvelle ou disparue n'en a pas)
  somme <- function(x) if (!length(x) || anyNA(x)) NA_real_ else sum(x)
  tot_vol <- somme(eff_vol)
  tot_comp <- somme(eff_comp[!nouvelle & !disparue])
  # la part de composition est NA quand aucune essence ne la mesure
  if (!any(dec)) tot_comp <- NA_real_

  delta <- croiss_val / surf / duree
  production <- list(
    delta_eur_ha_an = delta,
    part_volume_eur_ha_an = tot_vol / surf / duree,
    part_composition_eur_ha_an = tot_comp / surf / duree,
    part_composition_pct = NA_real_,
    delta_volume_m3_ha_an = croiss_vol / surf / duree,
    croissance_valeur_eur = croiss_val,
    croissance_volume_m3 = croiss_vol,
    ecart_ventes_sans_lot_eur = ecart_eur,
    ordre_grandeur_vente_sans_volume_eur_ha_an = ordre)
  production$part_composition_pct <- 100 * production$part_composition_eur_ha_an / delta

  neg <- !is.na(croiss_val) && croiss_val < 0
  raisons <- c("recrutement_non_separe",
               if (any(sans_q)) "vente_sans_volume",
               if (isTRUE(var$indicatif_ventes_sans_lot) || any(sl$recente)) "ventes_sans_lot_recentes",
               if (neg) "accroissement_net_negatif",
               if (any(nouvelle)) "essence_nouvelle",
               if (any(disparue)) "essence_disparue")
  list(production = production,
       prelevements = list(volume_m3 = prel_vol, valeur_eur = prel_val),
       ventes_sans_lot = cbind(sl[avec_q, , drop = FALSE], valeur_eur = val_sl[avec_q]),
       par_essence = par_essence, raisons = raisons,
       libelle = if (neg) "d\u00e9croissance nette" else "accroissement net")
}
