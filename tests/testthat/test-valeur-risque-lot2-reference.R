# Spec 076 lot 2 (mission 234, rôle testeur) : δ de référence, à l'arbre et à la classe.
# L2-T1 à T4, T10, T11, T15 à T19, T28 à T30, T32. Écrits sans lire l'implémentation ;
# tous les chiffres sont recalculés par script (aucun chiffre de la spec n'est faux, arrondis près).
# Rouge attendu : sautés tant que production_valeur() n'existe pas. Interface : INTERFACE-lot2.md.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

DELTA_T1 <- 1213.6813          # €/an sur 10 ha, L2-T1
g_t1 <- function() vr_g(c(`40` = 0.4, `45` = 0.3))

test_that("L2-T1 : delta de reference a l'arbre (logarithmes, tarif SCHR)", {
  skip_si_absent("production_valeur")
  r <- vr_prod(g = g_t1())
  p <- r$production
  expect_identical(r$mode, "reference")
  expect_equal(p$part_composition_eur_ha_an, (422.2082 + 91.03149) / 10, tolerance = 1e-6)
  expect_equal(p$part_volume_eur_ha_an, (483.3059 + 217.1357) / 10, tolerance = 1e-6)
  expect_equal(p$delta_eur_ha_an, 121.36813, tolerance = 1e-6)
  expect_equal(p$part_composition_eur_ha_an + p$part_volume_eur_ha_an, p$delta_eur_ha_an,
               tolerance = 1e-9)
  expect_equal(p$part_composition_pct, 42.288, tolerance = 1e-5)
  expect_true(all(r$par_classe$niveau == "arbre"))
  expect_true(all(r$par_classe$methode_passage == "log"))
})

test_that("L2-T2 : taux de fonctionnement de reference (denominateur vc_t1) et ecart a r", {
  skip_si_absent("production_valeur")
  r <- vr_prod(g = g_t1(), taux_proprietaire = 0.025)
  tf <- r$taux_fonctionnement
  expect_equal(tf$valeur, DELTA_T1 / 35400, tolerance = 1e-6)
  expect_equal(tf$valeur, 0.0342848, tolerance = 1e-5)
  expect_identical(tf$denominateur, "vc_t1")
  expect_equal(tf$vc_eur_ha, 3540, tolerance = 1e-9)
  expect_equal(tf$taux_r, 0.025)
  expect_identical(tf$source_taux_r, "proprietaire")
  expect_equal(tf$ecart, 0.0092848, tolerance = 1e-4)
})

test_that("L2-T3 : accroissement en volume de reference", {
  skip_si_absent("production_valeur")
  p <- vr_prod(g = g_t1())$production
  expect_equal(p$delta_volume_m3_ha_an, 9.316988 / 10, tolerance = 1e-6)   # 0,931699
})

test_that("L2-T4 : taux de prelevement de reference, fenetre ]date_inventaire, date_calcul]", {
  skip_si_absent("production_valeur")
  r <- vr_prod(g = g_t1(), flux = vr_paquet_2027(), date_calcul = as.Date("2030-01-01"),
               deflateur = vr_deflateur_plat(2027L))
  pr <- r$prelevement
  d_prime <- 1826 / 365.25                                   # 2025-01-01 -> 2030-01-01
  expect_equal(pr$volume_m3, 25, tolerance = 1e-9)
  expect_equal(pr$taux_volume, 25 / (9.316988 * d_prime), tolerance = 1e-6)
  expect_equal(pr$taux_volume, 0.536728, tolerance = 1e-5)
  expect_match(pr$nature, "de référence, brut, arbres sains", fixed = TRUE)
  # sans date_calcul : NA
  r2 <- vr_prod(g = g_t1(), flux = vr_paquet_2027(), deflateur = vr_deflateur_plat(2027L))
  expect_true(is.na(r2$prelevement$taux_volume))
})

test_that("L2-T10 : grille sans classe, part de composition NA, delta = part de volume", {
  skip_si_absent("production_valeur")
  r <- vr_prod(g = g_t1(), prix = vr_prix(80), avertir = TRUE)   # prix unique 80 €/m3, sans classe
  p <- r$production
  # classe 40 : 300*80*1*0,08*ln(4/3) = 552,3496 ; classe 45 : 120*(80*4/3)*0,06*ln(9/7) = 193,0095
  expect_true(is.na(p$part_composition_eur_ha_an))
  expect_equal(p$part_volume_eur_ha_an, (552.3496 + 193.0095) / 10, tolerance = 1e-6)
  expect_equal(p$delta_eur_ha_an, 74.53591, tolerance = 1e-6)
  expect_identical(r$statut, "indicatif")
  expect_true("part_composition_non_mesurable" %in% r$indicatif_raisons)
})

test_that("L2-T10 (avertissement) : prix moyen toutes classes signale", {
  skip_si_absent("production_valeur")
  cl <- vr_avertissements(vr_prod(g = g_t1(), prix = vr_prix(80)))
  expect_true("nemeton_vr_prix_moyen_toutes_classes" %in% cl)
})

test_that("L2-T11 : garantie d'interface avec P4 (delta = P2 x prix, prix uniforme)", {
  skip_si_absent("production_valeur", "p4_parametres", ".p4_capital_gain")
  p <- vr_prod(g = g_t1(), prix = vr_prix(80))$production
  p2 <- p$delta_volume_m3_ha_an                    # P2 = 0,931699 m3/ha/an
  expect_equal(p$delta_eur_ha_an, p2 * 80, tolerance = 1e-9)
  expect_equal(p$delta_eur_ha_an, 74.5359, tolerance = 1e-6)
  # gain de P4 (p4_gain_valeur = P2 x prix) : meme nombre a 1e-9 ; P4 reste distinct, non modifie
  par <- p4_parametres()
  par$prix$par_essence <- list(CHSE = 80)
  gain <- .p4_capital_gain(data.frame(species = "CHSE", P1 = 46, P2 = p2), "species", par)$gain
  expect_equal(p$delta_eur_ha_an, gain, tolerance = 1e-9)
})

test_that("L2-T15 : essence sans prix, delta NA, partiel et liste rendus", {
  skip_si_absent("production_valeur")
  t1 <- rbind(vr_t1_l2a(), vr_inv_arbres(VR_T1, c(`40` = 50), essence = "HETR"))
  g <- rbind(g_t1(), vr_g(c(`40` = 0.4), essence = "HETR"))
  r <- vr_prod(t1 = t1, g = g, tarif = vr_tarif(c("CHSE", "HETR")))
  p <- r$production
  expect_true(is.na(p$delta_eur_ha_an))
  expect_equal(p$delta_partiel_eur_ha_an, 121.36813, tolerance = 1e-6)
  expect_true("HETR" %in% p$essences_sans_prix)
  expect_false(identical(r$statut, "complet"))
})

test_that("L2-T16 : un inventaire sans table, sans_accroissement, Vc_t1 rendu", {
  skip_si_absent("production_valeur")
  r <- vr_prod(g = NULL)
  expect_identical(r$statut, "sans_accroissement")
  expect_true(is.na(r$production$delta_eur_ha_an))
  expect_equal(r$capital$vc_t1_eur, 35400, tolerance = 1e-9)
})

test_that("L2-T17 : table d'accroissement invalide (colonne, valeur, essence absente)", {
  skip_si_absent("production_valeur")
  for (col in c("convention_classe", "grandeur", "ecorce", "source")) {
    g <- g_t1(); g[[col]] <- NULL
    expect_error(vr_prod(g = g), class = "nemeton_vr_prod_accroissement_colonne", info = col)
  }
  neg <- g_t1(); neg$accroissement_cm_an[1] <- -0.1
  expect_error(vr_prod(g = neg), class = "nemeton_vr_prod_accroissement_invalide")
  inf <- g_t1(); inf$accroissement_cm_an[1] <- Inf
  expect_error(vr_prod(g = inf), class = "nemeton_vr_prod_accroissement_invalide")
  # classe 45 absente de la table : NA + avertissement
  manque <- g_t1()[1, ]
  r <- NULL
  cl <- vr_avertissements(r <- vr_prod(g = manque))
  expect_true("nemeton_vr_prod_accroissement_absent" %in% cl)
  expect_true(is.na(r$production$delta_eur_ha_an))
})

test_that("L2-T18 : tarif absent pour l'essence", {
  skip_si_absent("production_valeur")
  r <- vr_prod(g = g_t1(), tarif = vr_tarif("HETR"))
  expect_true(is.na(r$production$delta_eur_ha_an))
  expect_true("tarif_absent" %in% r$indicatif_raisons)
})

test_that("L2-T19 : euros constants (prix dates 2023 x 1,1^2), puis prix date 2027", {
  skip_si_absent("production_valeur")
  r <- vr_prod(g = g_t1(), prix = vr_prix_l2a(annee = 2023L), deflateur = vr_deflateur_croissant())
  expect_equal(r$production$delta_eur_ha_an, DELTA_T1 * 1.21 / 10, tolerance = 1e-6)
  expect_equal(r$production$delta_eur_ha_an * 10, 1468.5544, tolerance = 1e-6)
  expect_equal(r$taux_fonctionnement$valeur, 0.0342848, tolerance = 1e-5)   # inchange
  # prix date 2027 (apres t1 et apres la serie, derniere annee publiee 2026) : ramene a t1, sans deflation
  r2 <- vr_prod(g = g_t1(), prix = vr_prix_l2a(annee = 2027L), deflateur = vr_deflateur_croissant())
  expect_equal(r2$production$delta_eur_ha_an, DELTA_T1 / 10, tolerance = 1e-6)
  expect_identical(r2$statut, "indicatif")
  expect_true(all(c("prix_date_apres_t1", "deflateur_annee_non_publiee") %in% r2$indicatif_raisons))
})

# t1 de L2-T28 : classes 40 (300 tiges de 1 m3) et 50 (100 tiges de 12/7 m3), 45 manquante.
test_that("L2-T28 : classe manquante, c' = c + 5 lu dans la grille et le tarif (pas la classe suivante)", {
  skip_si_absent("production_valeur")
  t1 <- vr_inv_arbres(VR_T1, c(`40` = 300, `50` = 100))
  r <- vr_prod(t1 = t1, g = vr_g(c(`40` = 0.4, `50` = 0.2)), prix = vr_prix_l2a(p55 = 105))
  p <- r$production
  expect_equal(p$part_composition_eur_ha_an, (422.2082 + 33.4561) / 10, tolerance = 1e-5)
  expect_equal(p$part_volume_eur_ha_an, (483.3059 + 153.0127) / 10, tolerance = 1e-5)
  expect_equal(p$delta_eur_ha_an, 109.1983, tolerance = 1e-6)
  cl40 <- r$par_classe[r$par_classe$classe_diametre_cm == 40, ]
  expect_equal(sum(cl40$delta_eur_ha_an) * 10, 422.2082 + 483.3059, tolerance = 1e-6)
})

test_that("L2-T29 : gradient de prix negatif garde, ni NA ni ecretage", {
  skip_si_absent("production_valeur")
  t1 <- vr_inv_arbres(VR_T1, c(`40` = 300))
  r <- vr_prod(t1 = t1, g = vr_g(c(`40` = 0.4)), prix = vr_prix_l2a(p40 = 70, p45 = 60))
  p <- r$production
  expect_equal(p$part_composition_eur_ha_an, -258.9731 / 10, tolerance = 1e-6)
  expect_equal(p$part_volume_eur_ha_an, 483.3059 / 10, tolerance = 1e-6)
  expect_equal(p$delta_eur_ha_an, 224.3327 / 10, tolerance = 1e-6)
  expect_true("gradient_prix_negatif" %in% r$indicatif_raisons)
})

# L2-A en echantillonnage « fidele » : 2 placettes de 5 000 m2, par placette 15 tiges de la classe 40
# (15 m3) et 6 tiges de la classe 45 (8 m3) -> N = 300 et 120 sur 10 ha.
vr_t1_echantillon_l2a <- function() {
  d <- data.frame(id_ugf = "U1", vocation = "production", surface_ugf_ha = 10,
                  date_inventaire = as.character(VR_T1), mode_inventaire = "echantillon",
                  essence = "CHSE", stringsAsFactors = FALSE)
  d <- rbind(cbind(d, classe_diametre_cm = 40, nb_tiges = 15, volume_m3 = 15),
             cbind(d, classe_diametre_cm = 45, nb_tiges = 6, volume_m3 = 8))
  d <- d[rep(1:2, each = 2), ]
  d$id_placette <- rep(c("P1", "P2"), 2)
  d$surface_placette_m2 <- 5000
  d$poids <- 5
  d
}

test_that("L2-T30 : a la classe (passage) contre a l'arbre (logarithmes), +29,38 %", {
  skip_si_absent("production_valeur")
  r <- vr_prod(t1 = vr_t1_echantillon_l2a(), g = g_t1())
  p <- r$production
  expect_equal(p$delta_eur_ha_an * 10, 1570.2857, tolerance = 1e-6)
  expect_equal(p$delta_eur_ha_an * 10 / DELTA_T1 - 1, 0.2938, tolerance = 1e-3)
  expect_true(all(r$par_classe$methode_passage == "passage"))
  expect_true(all(r$par_classe$niveau == "classe"))
  expect_equal(p$part_volume_eur_ha_an * 10, 640.4837 + 260.9046, tolerance = 1e-5)   # 901,3883
  expect_equal(p$part_composition_eur_ha_an * 10, 559.5163 + 109.3811, tolerance = 1e-5)  # 668,8974
  expect_equal(p$part_volume_eur_ha_an + p$part_composition_eur_ha_an, p$delta_eur_ha_an,
               tolerance = 1e-9)
})

test_that("L2-T32 : coupes apres l'inventaire (mode reference), indicatif", {
  skip_si_absent("production_valeur")
  r <- vr_prod(g = g_t1(), flux = vr_paquet_2027(), date_calcul = as.Date("2030-01-01"),
               deflateur = vr_deflateur_plat(2027L))
  expect_identical(r$statut, "indicatif")
  expect_true("coupes_apres_inventaire" %in% r$indicatif_raisons)
  expect_equal(r$production$delta_eur_ha_an, 121.36813, tolerance = 1e-6)   # delta conserve
})
