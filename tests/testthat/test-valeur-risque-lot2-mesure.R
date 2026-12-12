# Spec 076 lot 2 (mission 234, rôle testeur) : accroissement net (deux inventaires), LMDI,
# taux, prélèvements, ventes sans lot, effet des cours. L2-T5 à T9, T12, T20, T25, T26, T31.
# Rouge attendu : sautés tant que production_valeur() n'existe pas. Interface : INTERFACE-lot2.md.
testthat::local_edition(3)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

mesure_t5 <- function(..., env = parent.frame()) {
  vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5(env = env), ...)
}

test_that("L2-T5 : accroissement net (L2-A, lot de 30 m3 vendu 2 100 EUR)", {
  skip_si_absent("production_valeur")
  r <- mesure_t5()
  p <- r$production
  expect_identical(r$mode, "mesure")
  expect_match(r$libelle, "accroissement net", fixed = TRUE)
  expect_equal(p$croissance_valeur_eur, 10700, tolerance = 1e-9)
  expect_equal(p$croissance_volume_m3, 130, tolerance = 1e-9)
  expect_equal(r$prelevement$volume_m3, 30, tolerance = 1e-9)
  expect_equal(r$prelevement$valeur_eur, 2100, tolerance = 1e-9)
  expect_equal(p$delta_eur_ha_an, 10700 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(p$delta_eur_ha_an, 213.9122, tolerance = 1e-6)
})

test_that("L2-T6 : decomposition LMDI de L2-T5, exacte, composition indicative", {
  skip_si_absent("production_valeur")
  r <- mesure_t5()
  p <- r$production
  expect_equal(p$part_volume_eur_ha_an, 196.3136, tolerance = 1e-6)
  expect_equal(p$part_composition_eur_ha_an, 17.5985, tolerance = 1e-5)
  expect_equal(p$part_volume_eur_ha_an + p$part_composition_eur_ha_an, p$delta_eur_ha_an, tolerance = 1e-9)
  expect_equal(p$part_composition_pct, 8.23, tolerance = 1e-3)
  expect_true("recrutement_non_separe" %in% r$indicatif_raisons)
})

test_that("L2-T7 : taux mesures (fonctionnement sur capital moyen, prelevement, capitalisation)", {
  skip_si_absent("production_valeur")
  r <- mesure_t5()
  tf <- r$taux_fonctionnement
  expect_identical(tf$denominateur, "capital_moyen")
  expect_equal(tf$vc_eur_ha, 3110, tolerance = 1e-9)
  expect_equal(tf$valeur, 213.9122 / 3110, tolerance = 1e-6)
  expect_equal(tf$valeur, 0.0687820, tolerance = 1e-5)
  expect_equal(r$prelevement$taux_volume, 30 / 130, tolerance = 1e-9)
  expect_equal(r$prelevement$taux_valeur, 2100 / 10700, tolerance = 1e-9)
  expect_identical(r$prelevement$lecture, "capitalisation")
})

test_that("L2-T8 : decapitalisation, puis croissance nulle", {
  skip_si_absent("production_valeur")
  t1 <- vr_inv_arbres(VR_T1, c(`40` = 250, `45` = 60))          # V = 330, Vc = 24 700
  r <- vr_prod(t1 = t1, t0 = vr_t0_l2a(),
               flux = vr_paquet_t5(volume = 60, montant = 4200))
  expect_equal(r$capital$vc_t1_eur, 24700, tolerance = 1e-9)
  expect_equal(r$production$croissance_volume_m3, 30, tolerance = 1e-9)
  expect_equal(r$production$croissance_valeur_eur, 2100, tolerance = 1e-9)
  expect_equal(r$prelevement$taux_volume, 2, tolerance = 1e-9)
  expect_equal(r$prelevement$taux_valeur, 2, tolerance = 1e-9)
  expect_identical(r$prelevement$lecture, "decapitalisation")
  # variante : lot de 30 m3 -> croissance nulle, taux NA
  r0 <- vr_prod(t1 = t1, t0 = vr_t0_l2a(), flux = vr_paquet_t5(volume = 30, montant = 2100))
  expect_equal(r0$production$croissance_volume_m3, 0, tolerance = 1e-9)
  expect_true(is.na(r0$prelevement$taux_volume))
  expect_identical(r0$statut, "croissance_nulle_ou_negative")
})

test_that("L2-T9 : reconciliation avec le lot 1 corrige (mission 232), ecart des ventes sans lot", {
  skip_si_absent("production_valeur", "bilan_valeur_risque")
  lot1 <- function(flux) suppressWarnings(bilan_valeur_risque(
    inventaire_t1 = vr_t1_l2a(), inventaire_t0 = vr_t0_l2a(), flux = flux, prix = vr_prix_l2a(),
    deflateur = vr_deflateur_plat()))
  ca <- lot1(vr_paquet_t5())$comptes_actifs
  s <- function(x) sum(x, na.rm = TRUE)
  expect_equal(s(ca$ouverture) + s(ca$croissance) - s(ca$prelevements) - s(ca$pertes), s(ca$cloture),
               tolerance = 1e-9)
  expect_equal(c(s(ca$ouverture), s(ca$croissance), s(ca$prelevements), s(ca$cloture)),
               c(26800, 10700, 2100, 35400), tolerance = 1e-9)
  expect_equal(s(ca$prelevements_m3), 30, tolerance = 1e-9)
  expect_equal(s(ca$croissance_m3), 130, tolerance = 1e-9)
  expect_equal(lot1(vr_paquet_t5())$bilan$variation_capital_eur, 8600, tolerance = 1e-9)
  # croissance du lot 1 = croissance_valeur du lot 2 ; avec une vente sans lot, l'ecart est rendu
  r <- mesure_t5()
  expect_equal(r$production$croissance_valeur_eur, s(ca$croissance), tolerance = 1e-9)
  vsl <- vr_recette("bois_sur_pied", "2022-09-01", 1400, quantite = 20, unite = "m3",
                    essence = "CHSE", ug = "U1", id = vr_id(3))
  r2 <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5(list(vsl)))
  ca2 <- lot1(vr_paquet_t5(list(vsl)))$comptes_actifs
  expect_equal(r2$production$croissance_valeur_eur - s(ca2$croissance),
               r2$production$ecart_ventes_sans_lot_eur, tolerance = 1e-9)
})

test_that("L2-T12 : garantie pour le lot 3, Vc_moyen / delta = 1 / taux de fonctionnement", {
  skip_si_absent("production_valeur")
  r <- mesure_t5()
  expect_equal(r$taux_fonctionnement$vc_eur_ha / r$production$delta_eur_ha_an,
               1 / r$taux_fonctionnement$valeur, tolerance = 1e-9)
  expect_equal(1 / r$taux_fonctionnement$valeur, 14.5387, tolerance = 1e-5)
})

test_that("L2-T20 : effet des cours pour memoire, hors de delta", {
  skip_si_absent("production_valeur")
  pt0 <- vr_prix_l2a(p40 = 60, annee = 2020L)
  avec <- mesure_t5(prix_t0 = pt0)
  sans <- mesure_t5()
  expect_equal(avec$effet_des_cours$reevaluation_pour_memoire_eur, 300 * (70 - 60), tolerance = 1e-9)
  expect_true(is.na(sans$effet_des_cours$reevaluation_pour_memoire_eur))
  expect_equal(avec$production$delta_eur_ha_an, sans$production$delta_eur_ha_an, tolerance = 1e-12)
  expect_equal(avec$production$delta_eur_ha_an, 213.9122, tolerance = 1e-6)
  expect_equal(avec$production$croissance_valeur_eur, 10700, tolerance = 1e-9)
})

test_that("L2-T25 : deux inventaires et une table, mode mesure + reference, ecart a 1e-9", {
  skip_si_absent("production_valeur")
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), g = vr_g(c(`40` = 0.4, `45` = 0.3)))
  expect_identical(r$mode, "mesure")
  expect_equal(r$reference$delta_eur_ha_an, 121.36813, tolerance = 1e-6)
  expect_equal(r$production$delta_eur_ha_an, 8600 / 10 / VR_DUREE, tolerance = 1e-9)   # 171,9294
  expect_equal(r$ecart_reference_mesure_eur_ha_an,
               r$reference$delta_eur_ha_an - r$production$delta_eur_ha_an, tolerance = 1e-9)
  expect_length(r$ecart_reference_mesure_causes, 3)       # vigueur, recrutement, mortalité (proposition)
})

test_that("L2-T26 : vente sans lot valorisee par la regle C.2 (avec quantite) / ordre de grandeur (sans)", {
  skip_si_absent("production_valeur")
  vsl <- function(q) vr_recette("bois_sur_pied", "2022-09-01", 1400, quantite = q, unite = "m3",
                                essence = "CHSE", ug = "U1", id = vr_id(3))
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5(list(vsl(20))))
  p <- r$production
  prix_moyen <- (300 * 70 + 160 * 90) / 460                    # 76,9565
  expect_equal(r$prelevement$volume_m3, 30 + 20, tolerance = 1e-9)
  expect_equal(p$ecart_ventes_sans_lot_eur, prix_moyen * 20, tolerance = 1e-6)    # 1 539,13
  expect_equal(p$croissance_valeur_eur, 10700 + prix_moyen * 20, tolerance = 1e-6)
  expect_equal(p$croissance_volume_m3, 150, tolerance = 1e-9)
  cl <- vr_avertissements(vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5(list(vsl(20)))))
  expect_true("nemeton_vr_prix_moyen_toutes_classes" %in% cl)
  # sans quantite : delta de L2-T5, indicatif, ordre de grandeur au prix de vente
  r0 <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5(list(vsl(NA))))
  expect_equal(r0$production$delta_eur_ha_an, 213.9122, tolerance = 1e-6)
  expect_identical(r0$statut, "indicatif")
  expect_true("vente_sans_volume" %in% r0$indicatif_raisons)
  expect_equal(r0$production$ordre_grandeur_vente_sans_volume_eur_ha_an, 1400 / 10 / VR_DUREE,
               tolerance = 1e-6)                                # 27,9885
})

test_that("L2-T26 (D12) : vente sans lot recente (moins de 2 ans avant t1) reste indicatif meme avec quantite", {
  skip_si_absent("production_valeur")
  vsl <- vr_recette("bois_sur_pied", "2024-06-01", 1400, quantite = 20, unite = "m3",
                    essence = "CHSE", ug = "U1", id = vr_id(3))
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5(list(vsl)))
  expect_identical(r$statut, "indicatif")
  expect_true("ventes_sans_lot_recentes" %in% r$indicatif_raisons)
})

test_that("L2-T31 : delta negatif rendu tel quel, decroissance nette", {
  skip_si_absent("production_valeur")
  t1 <- vr_inv_arbres(VR_T1, c(`40` = 200, `45` = 60))          # Vc = 21 200 < 26 800, sans prelevement
  r <- vr_prod(t1 = t1, t0 = vr_t0_l2a())
  expect_equal(r$production$delta_eur_ha_an, -5600 / 10 / VR_DUREE, tolerance = 1e-9)   # -111,954
  expect_lt(r$taux_fonctionnement$valeur, 0)
  expect_identical(r$statut, "indicatif")
  expect_true("accroissement_net_negatif" %in% r$indicatif_raisons)
  expect_match(r$libelle, "décroissance nette", fixed = TRUE)
})
