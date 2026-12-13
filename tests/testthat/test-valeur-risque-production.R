# Spec 076 lot 2, mission 245 : assemblage de production_valeur() (R/vr_production_valeur.R).
# Complete les tests d'acceptation du testeur (test-valeur-risque-lot2-*.R, non modifies) : valeurs de
# la table d'accroissement (D9), garde-fou d'essence hors inventaire, statuts, mode double.
testthat::local_edition(3)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

test_that("accroissement_diametre : valeurs de D9 verifiees, sans repli silencieux", {
  g <- vr_g(c(`40` = 0.4, `45` = 0.3))
  inconnue <- g; inconnue$convention_classe <- "milieu"
  expect_error(.vr_accroissement_lire(inconnue), class = "nemeton_vr_prod_accroissement_invalide")
  grandeur <- g; grandeur$grandeur <- "hauteur"
  expect_error(.vr_accroissement_lire(grandeur), class = "nemeton_vr_prod_accroissement_invalide")
  ecorce <- g; ecorce$ecorce <- "autre"
  expect_error(.vr_accroissement_lire(ecorce), class = "nemeton_vr_prod_accroissement_invalide")
  expect_error(production_valeur(vr_t1_l2a(), accroissement_diametre = inconnue, tarif_volume = vr_tarif(),
                                 prix = vr_prix_l2a(), deflateur = vr_deflateur_plat()),
               class = "nemeton_vr_prod_accroissement_invalide")
})

test_that("ecorce = sous_ecorce : indicatif, raison ecorce_sous_ecorce (D19)", {
  g <- vr_g(c(`40` = 0.4, `45` = 0.3)); g$ecorce <- "sous_ecorce"
  r <- vr_prod(g = g)
  expect_identical(r$statut, "indicatif")
  expect_true("ecorce_sous_ecorce" %in% r$indicatif_raisons)
  expect_equal(r$production$delta_eur_ha_an, 121.36813, tolerance = 1e-6)   # aucune conversion inventee
})

test_that("reference sans reserve : statut sans_second_inventaire ; un NA n'est jamais complet", {
  r <- vr_prod(g = vr_g(c(`40` = 0.4, `45` = 0.3)))
  expect_identical(r$statut, "sans_second_inventaire")
  expect_identical(r$libelle, "accroissement de référence")
  expect_identical(vr_prod(g = NULL)$libelle, "production non calculable")
})

test_that("garde-fou : un lot exploite d'une essence absente des deux inventaires est signale", {
  paquet <- vr_paquet(list(vr_recette("bois_sur_pied", "2022-06-01", 500, quantite = 10, unite = "m3",
                                      essence = "HETR", ug = "U1", id = vr_id(1))),
                      prelevements = vr_lot("L1", essence = "HETR", volume = 10, id_flux = vr_id(1),
                                            classe = 40, ug = "U1", date_exploitation = "2022-06-01"))
  cl <- vr_avertissements(vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = paquet,
                                  prix = rbind(vr_prix_l2a(), data.frame(essence = "HETR", classe_diametre_cm = 40,
                                                                          prix_eur_m3 = 50, annee_prix = 2025L))))
  expect_true("nemeton_vr_prod_essence_hors_inventaire" %in% cl)
  # sans lot hors inventaire : pas d'avertissement
  expect_false("nemeton_vr_prod_essence_hors_inventaire" %in%
                 vr_avertissements(vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5())))
})

test_that("mesure avec grille sans classe : composition NA (jamais zero), delta inchange", {
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), prix = vr_prix(80))
  expect_true(is.na(r$production$part_composition_eur_ha_an))
  expect_true("part_composition_non_mesurable" %in% r$indicatif_raisons)
  expect_false(is.na(r$production$delta_eur_ha_an))
})

test_that("croissance nulle avec un paquet de flux : statut dedie, taux NA ; sans paquet : indicatif", {
  t1 <- vr_inv_arbres(VR_T1, c(`40` = 250, `45` = 60))
  r <- vr_prod(t1 = t1, t0 = vr_t0_l2a(), flux = vr_paquet_t5(volume = 30, montant = 2100))
  expect_identical(r$statut, "croissance_nulle_ou_negative")
  expect_true(is.na(r$prelevement$taux_valeur))
  # le mode double garde la reference a cote, et l'ecart porte ses trois causes
  d <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), g = vr_g(c(`40` = 0.4, `45` = 0.3)))
  expect_length(d$ecart_reference_mesure_causes, 3)
  expect_identical(d$mode, "mesure")
})

# --- reprise 1 (relecture de la mission 245) : D80 a D83 et decalage de la fourchette -----------------
# Valeurs attendues calculees a la main depuis la spec (par. 4.2, 4.4, 5.2), jamais depuis la sortie.
# Foret L2-A (U1, 10 ha) : t0 280 tiges de 40 cm (1 m3) + 60 de 45 cm (4/3 m3) ; t1 300 + 120 ; prix 70 / 90.
# Vc_t0 = 280 x 70 + 80 x 90 = 26 800 ; Vc_t1 = 300 x 70 + 160 x 90 = 35 400 ; V_t0 = 360, V_t1 = 460 m3.

test_that("D80 : l'accroissement net mesure sans autre reserve est complet (recrutement_non_separe en raison)", {
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5())
  expect_identical(r$statut, "complet")
  expect_identical(r$indicatif_raisons, "recrutement_non_separe")
  # une autre reserve rend bien indicatif : grille sans classe, composition non mesurable
  r2 <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), prix = vr_prix(80))
  expect_identical(r2$statut, "indicatif")
  expect_true(all(c("recrutement_non_separe", "part_composition_non_mesurable") %in% r2$indicatif_raisons))
})

test_that("D81 : par_ugf et par_classe rendent delta, delta en volume et taux (une UGF, L2-T5)", {
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5())
  u <- r$par_ugf
  expect_identical(u$id_ugf, "U1")
  expect_equal(u$delta_eur_ha_an, 10700 / 10 / VR_DUREE, tolerance = 1e-9)        # 213,9122
  expect_equal(u$delta_volume_m3_ha_an, 130 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(u$prelevement_volume_m3, 30, tolerance = 1e-9)
  expect_equal(u$prelevement_valeur_eur, 2100, tolerance = 1e-9)
  expect_equal(u$taux_fonctionnement, 10700 / 10 / VR_DUREE / 3110, tolerance = 1e-9)
  expect_equal(u$taux_prelevement_volume, 30 / 130, tolerance = 1e-9)
  expect_equal(u$taux_prelevement_valeur, 2100 / 10700, tolerance = 1e-9)
  expect_equal(u$variation_capital_eur_ha_an, 8600 / 10 / VR_DUREE, tolerance = 1e-9)
  # par classe : classe 40 = (300 - 280 + 30) m3 et (21 000 - 19 600 + 2 100) EUR ; classe 45 = 80 m3, 7 200 EUR
  cl <- r$par_classe
  c40 <- cl[cl$classe_diametre_cm == 40, ]
  c45 <- cl[cl$classe_diametre_cm == 45, ]
  expect_equal(c40$delta_eur_ha_an, 3500 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(c45$delta_eur_ha_an, 7200 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(c40$delta_volume_m3_ha_an, 50 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(c45$delta_volume_m3_ha_an, 80 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(sum(cl$delta_eur_ha_an), r$production$delta_eur_ha_an, tolerance = 1e-9)
  expect_true(all(cl$niveau == "arbre"))
})

test_that("D81 : deux UGF, les deltas par UGF somment au delta de la foret", {
  # U2 (20 ha) : 1 000 tiges de 40 cm a t0, 1 100 a t1 ; lot de 20 m3 (classe 40) exploite en 2023, 1 400 EUR
  t0 <- rbind(vr_t0_l2a(), vr_inv_arbres(VR_T0, c(`40` = 1000), id_ugf = "U2", surf = 20))
  t1 <- rbind(vr_t1_l2a(), vr_inv_arbres(VR_T1, c(`40` = 1100), id_ugf = "U2", surf = 20))
  paquet <- vr_paquet(list(vr_recette("bois_sur_pied", "2022-06-01", 2100, quantite = 30, unite = "m3",
                                      essence = "CHSE", ug = "U1", id = vr_id(1)),
                           vr_recette("bois_sur_pied", "2023-03-01", 1400, quantite = 20, unite = "m3",
                                      essence = "CHSE", ug = "U2", id = vr_id(2))),
                      prelevements = rbind(
                        vr_lot("L1", volume = 30, id_flux = vr_id(1), classe = 40, ug = "U1",
                               date_exploitation = "2022-06-01"),
                        vr_lot("L2", volume = 20, id_flux = vr_id(2), classe = 40, ug = "U2",
                               date_exploitation = "2023-03-01")))
  r <- vr_prod(t1 = t1, t0 = t0, flux = paquet)
  u <- r$par_ugf
  u1 <- u[u$id_ugf == "U1", ]
  u2 <- u[u$id_ugf == "U2", ]
  # U2 : Vc 70 000 -> 77 000, prelevement 20 m3 et 1 400 EUR : croissance 8 400 EUR et 120 m3
  expect_equal(u1$delta_eur_ha_an, 10700 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(u2$delta_eur_ha_an, 8400 / 20 / VR_DUREE, tolerance = 1e-9)
  expect_equal(u2$delta_volume_m3_ha_an, 120 / 20 / VR_DUREE, tolerance = 1e-9)
  expect_equal(u2$taux_prelevement_volume, 20 / 120, tolerance = 1e-9)
  expect_equal(u2$taux_prelevement_valeur, 1400 / 8400, tolerance = 1e-9)
  expect_equal(r$production$delta_eur_ha_an, (10700 + 8400) / 30 / VR_DUREE, tolerance = 1e-9)
  expect_equal(sum(u$delta_eur_ha_an * u$surface_ugf_ha) / sum(u$surface_ugf_ha), r$production$delta_eur_ha_an,
               tolerance = 1e-9)
  # par classe : la somme des classes d'une UGF rend celle de l'UGF
  cl <- r$par_classe
  expect_equal(cl$delta_eur_ha_an[cl$id_ugf == "U2"], 8400 / 20 / VR_DUREE, tolerance = 1e-9)
  expect_equal(sum(cl$delta_eur_ha_an[cl$id_ugf == "U1"]), u1$delta_eur_ha_an, tolerance = 1e-9)
})

test_that("D81 : un lot sans UGF dans une foret a deux UGF rend NA par UGF (jamais zero), pas pour la foret", {
  t0 <- rbind(vr_t0_l2a(), vr_inv_arbres(VR_T0, c(`40` = 1000), id_ugf = "U2", surf = 20))
  t1 <- rbind(vr_t1_l2a(), vr_inv_arbres(VR_T1, c(`40` = 1100), id_ugf = "U2", surf = 20))
  paquet <- vr_paquet(list(vr_recette("bois_sur_pied", "2022-06-01", 2100, quantite = 30, unite = "m3",
                                      essence = "CHSE", id = vr_id(1))),
                      prelevements = vr_lot("L1", volume = 30, id_flux = vr_id(1), classe = 40,
                                            date_exploitation = "2022-06-01"))
  r <- vr_prod(t1 = t1, t0 = t0, flux = paquet)
  expect_true(all(is.na(r$par_ugf$delta_eur_ha_an)))
  expect_false(is.na(r$production$delta_eur_ha_an))
  expect_true(any(grepl("aucune UGF", r$notes)))
})

test_that("D81 : par classe sans classe sur les lots, delta par classe NA (jamais zero), stock rendu", {
  paquet <- vr_paquet(list(vr_recette("bois_sur_pied", "2022-06-01", 2100, quantite = 30, unite = "m3",
                                      essence = "CHSE", ug = "U1", id = vr_id(1))),
                      prelevements = vr_lot("L1", volume = 30, id_flux = vr_id(1), ug = "U1",
                                            date_exploitation = "2022-06-01"))
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = paquet)
  expect_true(all(is.na(r$par_classe$delta_eur_ha_an)))
  expect_equal(r$par_classe$valeur_t1_eur[r$par_classe$classe_diametre_cm == 45], 14400, tolerance = 1e-9)
  # sans classe, le lot est valorise au prix moyen pondere (C.2) : 30 x 35 400 / 460 EUR ; l'UGF unique le rattache
  expect_equal(r$par_ugf$delta_eur_ha_an, (8600 + 30 * 35400 / 460) / 10 / VR_DUREE, tolerance = 1e-9)
})

test_that("D82 : reference, les prelevements comptent lots exploites, lots vendus non exploites, ventes sans lot", {
  fl <- list(
    vr_recette("bois_sur_pied", "2027-06-01", 1750, quantite = 25, unite = "m3", essence = "CHSE", ug = "U1",
               id = vr_id(2)),
    vr_recette("bois_sur_pied", "2027-04-01", 1400, quantite = 20, unite = "m3", essence = "CHSE", ug = "U1",
               id = vr_id(3)),
    vr_recette("bois_sur_pied", "2027-03-01", 800, quantite = 10, unite = "m3", essence = "CHSE", ug = "U1",
               id = vr_id(4)))
  lots <- rbind(
    vr_lot("L2", volume = 25, id_flux = vr_id(2), classe = 40, ug = "U1", date_exploitation = "2027-06-01"),
    vr_lot("L3", volume = 20, id_flux = vr_id(3), classe = 40, ug = "U1", exploite = FALSE))
  paquet <- vr_paquet(fl, prelevements = lots)
  g <- vr_g(c(`40` = 0.4, `45` = 0.3))
  r <- vr_prod(g = g, flux = paquet, date_calcul = as.Date("2030-01-01"), deflateur = vr_deflateur_plat(2027L))
  d_prime <- 1826 / 365.25
  # 25 m3 exploites (1 750 EUR) + 20 m3 vendus non exploites retires a t1 (20 x 70 = 1 400 EUR)
  # + vente sans lot de 10 m3 au prix moyen des classes pondere par le volume de l'inventaire :
  # (70 x 300 + 90 x 160) / 460 = 76,95652 EUR/m3 -> 769,5652 EUR
  expect_equal(r$prelevement$volume_m3, 55, tolerance = 1e-9)
  expect_equal(r$prelevement$valeur_eur, 1750 + 1400 + 10 * 35400 / 460, tolerance = 1e-9)
  expect_equal(r$production$ecart_ventes_sans_lot_eur, 10 * 35400 / 460, tolerance = 1e-9)
  expect_equal(r$prelevement$taux_volume, 55 / (9.316988 * d_prime), tolerance = 1e-6)
  expect_equal(r$prelevement$taux_valeur, (3150 + 10 * 35400 / 460) / (121.36813 * 10 * d_prime), tolerance = 1e-6)
  expect_true("coupes_apres_inventaire" %in% r$indicatif_raisons)
  expect_identical(r$statut, "indicatif")
  # une vente sans lot sans quantite : volume inconnu, raison et ordre de grandeur au prix de vente
  sans_q <- vr_paquet(list(vr_recette("bois_sur_pied", "2027-03-01", 700, essence = "CHSE", ug = "U1")))
  r2 <- vr_prod(g = g, flux = sans_q, date_calcul = as.Date("2030-01-01"), deflateur = vr_deflateur_plat(2027L))
  expect_true("vente_sans_volume" %in% r2$indicatif_raisons)
  expect_equal(r2$production$ordre_grandeur_vente_sans_volume_eur_ha_an, 700 / 10 / d_prime, tolerance = 1e-9)
})

test_that("D83 : croissance nulle ou negative = croissance en VOLUME ; valeur negative seule : indicatif", {
  # t0 : 100 tiges de 45 cm (400/3 m3, 12 000 EUR) ; t1 : 150 tiges de 40 cm (150 m3, 10 500 EUR) ;
  # lot de 1 m3 a 70 EUR : croissance en volume 150 - 133,33 + 1 = 17,67 m3 > 0 ; en valeur
  # 10 500 - 12 000 + 70 = -1 430 EUR < 0
  r <- vr_prod(t1 = vr_inv_arbres(VR_T1, c(`40` = 150)), t0 = vr_inv_arbres(VR_T0, c(`45` = 100)),
               flux = vr_paquet_t5(volume = 1, montant = 70))
  expect_equal(r$production$croissance_volume_m3, 150 - 400 / 3 + 1, tolerance = 1e-9)
  expect_equal(r$production$croissance_valeur_eur, -1430, tolerance = 1e-9)
  expect_identical(r$statut, "indicatif")
  expect_true("accroissement_net_negatif" %in% r$indicatif_raisons)
  expect_true(is.na(r$prelevement$taux_valeur))
  expect_equal(r$prelevement$taux_volume, 1 / (150 - 400 / 3 + 1), tolerance = 1e-9)
})

test_that("fourchette : decalee des prelevements (echantillonnage, lot exploite de 10 m3 a 80 EUR)", {
  # meme jeu que L2-T13 (U2, 20 ha, prix 80 EUR/m3) plus un lot de 10 m3 exploite en 2022 : 800 EUR.
  # Croissance = 56 000 + 800 = 56 800 ; la demi-largeur (65 736,32 EUR) ne depend pas d'un prelevement exact.
  t0 <- vr_inv_arbres(VR_T0, c(`40` = 1500), id_ugf = "U2", surf = 20)
  paquet <- vr_paquet(list(vr_recette("bois_sur_pied", "2022-06-01", 800, quantite = 10, unite = "m3",
                                      essence = "CHSE", ug = "U2", id = vr_id(1))),
                      prelevements = vr_lot("L1", volume = 10, id_flux = vr_id(1), classe = 40, ug = "U2",
                                            date_exploitation = "2022-06-01"))
  r <- vr_prod(t1 = vr_inv_echantillon(VR_T1), t0 = t0, flux = paquet, prix = vr_prix(80))
  expect_equal(r$production$delta_eur_ha_an, 56800 / 20 / VR_DUREE, tolerance = 1e-9)
  demi <- qt(0.975, 3) * 12.909944 * 20 * 80
  attendu <- c(56000 - demi + 800, 56000 + demi + 800) / 20 / VR_DUREE
  expect_equal(r$fourchette$delta_eur_ha_an, attendu, tolerance = 1e-6)
  expect_equal(mean(r$fourchette$delta_eur_ha_an), r$production$delta_eur_ha_an, tolerance = 1e-9)
  expect_equal(r$fourchette$delta_eur_ha_an, c(-97.3232, 1216.8635) + 800 / 20 / VR_DUREE, tolerance = 1e-6)
})

test_that("mission 246 : par_ugf en mode mesure avec un lot vendu non exploite, net du retrait, sans nom de ligne parasite", {
  # 20 m3 vendus en 2022 (1 400 EUR) et non exploites a t1 : retires du capital de cloture par UGF
  # Vc_t1 brut 35 400 -> net 34 000 ; Vc_t0 = 26 800 ; capital moyen = (26 800 + 34 000) / 2 / 10 ha = 3 040
  fl <- list(vr_recette("bois_sur_pied", "2022-06-01", 1400, quantite = 20, unite = "m3", essence = "CHSE",
                        ug = "U1", id = vr_id(1)))
  paquet <- vr_paquet(fl, prelevements = vr_lot("L1", volume = 20, id_flux = vr_id(1), classe = 40, ug = "U1",
                                                exploite = FALSE))
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = paquet)
  u <- r$par_ugf
  expect_identical(rownames(u), "1")
  # variation du capital par UGF NETTE du retrait ((35 400 - 1 400) - 26 800), celle du lot 1 est brute (8 600)
  expect_equal(u$variation_capital_eur_ha_an, 7200 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(u$croissance_valeur_eur, 8600, tolerance = 1e-9)
  expect_equal(u$prelevement_volume_m3, 20, tolerance = 1e-9)
  # capital moyen par UGF net du retrait : s'il l'etait oublie (3 110), le taux changerait
  expect_equal(u$taux_fonctionnement, u$delta_eur_ha_an / 3040, tolerance = 1e-9)
  expect_equal(r$taux_fonctionnement$vc_eur_ha, 3040, tolerance = 1e-9)
  expect_equal(u$taux_fonctionnement, r$taux_fonctionnement$valeur, tolerance = 1e-9)
})
