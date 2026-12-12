# Mission 236 (spec 076 lot 2, annexe A mission 2) : grille aux classes c + 5, tarif par essence,
# rapport du tarif au diametre de chaque arbre (D21), lecture D51 du volume ; comptes d'actifs en m3.
# Fonctions internes : L2-T18, L2-T28 et L2-T29 jusqu'a l'assemblage de production_valeur().
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

grille_l2 <- function(inv, prix, etendre = TRUE) {
  suppressWarnings(.vr_grille_prix(inv, VR_T1, vr_deflateur_plat(), prix = prix, etendre = etendre))
}

test_that("la grille etendue ajoute la classe c + 5, lue dans la grille et non dans l'inventaire (L2-T28)", {
  inv <- vr_inv_arbres(VR_T1, c(`40` = 300))
  inv50 <- vr_inv_arbres(VR_T1, c(`40` = 300))
  inv50 <- rbind(inv50, transform(inv50[1:100, ], diametre_cm = 50, volume_m3 = 12 / 7))
  p <- vr_prix_l2a(p55 = 105)
  g <- grille_l2(inv50, p)$prix
  expect_equal(g$classe_diametre_cm, c(40, 45, 50, 55))
  expect_equal(g$suivante, c(FALSE, TRUE, FALSE, TRUE))
  expect_equal(g$prix_eur_m3, c(70, 90, 100, 105))
  # sans extension : classes de l'inventaire seules, sans colonne `suivante` (lot 1 inchange)
  g0 <- grille_l2(inv50, p, etendre = FALSE)$prix
  expect_equal(g0$classe_diametre_cm, c(40, 50))
  expect_false("suivante" %in% names(g0))
  # une classe c + 5 deja presente a l'inventaire n'est pas dupliquee
  g2 <- grille_l2(vr_t1_l2a(), p)$prix
  expect_equal(g2$classe_diametre_cm, c(40, 45, 50))
  expect_equal(g2$suivante, c(FALSE, FALSE, TRUE))
})

test_that("la classe c + 5 sans prix n'est pas une essence sans prix", {
  g <- grille_l2(vr_t1_l2a(), vr_prix_l2a(p50 = NA)[1:2, ])
  expect_identical(g$essences_sans_prix, character())
  expect_true(is.na(g$prix$prix_eur_m3[g$prix$classe_diametre_cm == 50]))
})

test_that("rapport du tarif au diametre de chaque arbre, independant du numero (D21)", {
  t10 <- vr_tarif(); t30 <- transform(vr_tarif(), numero = 30)
  r <- function(d, t) .vr_tarif_rapport(rep("CHSE", length(d)), d, t)
  expect_equal(r(c(40, 45, 50), t10), c(4 / 3, 9 / 7, 5 / 4), tolerance = 1e-12)
  expect_equal(r(c(40, 45, 50), t30), c(4 / 3, 9 / 7, 5 / 4), tolerance = 1e-12)
  # diametre de l'arbre, pas la borne de classe : (47-5)(47-10) / ((42-5)(42-10))
  expect_equal(r(42, t10), 42 / 32, tolerance = 1e-12)
  expect_false(isTRUE(all.equal(r(42, t10), r(40, t10))))
  # autre type de tarif : rapport tire de volume_tarif_schaeffer, pas d'une formule codee en dur
  ti <- transform(vr_tarif(), type = "SCHI")
  expect_equal(r(40, ti), volume_tarif_schaeffer(10, 45, "SCHI") / volume_tarif_schaeffer(10, 40, "SCHI"))
})

test_that("essence sans tarif : NA et liste des essences absentes (L2-T18)", {
  r <- .vr_tarif_rapport(c("CHSE", "HETR"), c(40, 40), vr_tarif())
  expect_equal(r[1], 4 / 3, tolerance = 1e-12)
  expect_true(is.na(r[2]))
  expect_identical(.vr_tarif_absentes(c("CHSE", "HETR"), vr_tarif()), "HETR")
  expect_true(all(is.na(.vr_tarif_rapport("CHSE", 40, NULL))))
  # diametre sous le seuil du tarif : v(D) = 0, pas de rapport, jamais 0 ni 1
  expect_true(is.na(.vr_tarif_rapport("CHSE", 10, vr_tarif())))
})

test_that("tarif_volume invalide : erreur typee", {
  expect_error(.vr_tarif_lire(data.frame(essence = "CHSE", type = "SCHR")),
               class = "nemeton_vr_prod_tarif_invalide")
  expect_error(.vr_tarif_lire(data.frame(essence = "CHSE", type = "XXX", numero = 10)),
               class = "nemeton_vr_prod_tarif_invalide")
  expect_error(.vr_tarif_lire(data.frame(essence = "CHSE", type = "SCHR", numero = NA_real_)),
               class = "nemeton_vr_prod_tarif_invalide")
})

test_that("tarifs differents entre t0 et t1 reperes par essence (L2-T33)", {
  t <- data.frame(essence = c("CHSE", "CHSE", "HETR", "HETR"), type = "SCHR",
                  numero = c(10, 12, 9, 9), inventaire = c("t0", "t1", "t0", "t1"))
  expect_identical(.vr_tarif_differents(t), "CHSE")
  expect_identical(.vr_tarif_differents(vr_tarif()), character())
})

test_that("D51 : v(c + 5) = volume observe x rapport ; L2-T28 classe 50 (coefficient 685,7143)", {
  rap <- function(d) .vr_tarif_rapport("CHSE", d, vr_tarif())
  expect_equal(.vr_volume_classe_suivante(1, rap(40)), 4 / 3, tolerance = 1e-12)
  # le volume absolu du tarif (numero 10 : 1,35 m3) ne sert pas : 1 x 4/3, pas 1,8
  expect_false(isTRUE(all.equal(.vr_volume_classe_suivante(1, rap(40)), 1.8)))
  expect_equal(.vr_volume_classe_suivante(12 / 7, rap(50)), 15 / 7, tolerance = 1e-12)
  # classe 50 de L2-T28 : coefficient 100 x 171,4286 x 0,2/5, parts log(105/100) et log(5/4)
  coef <- 100 * (100 * 12 / 7) * 0.2 / 5
  expect_equal(coef, 685.7143, tolerance = 1e-6)
  expect_equal(coef * log(105 / 100), 33.4561, tolerance = 1e-5)
  expect_equal(coef * log(rap(50)), 153.0127, tolerance = 1e-5)
})

test_that("L2-T28 / L2-T29 : parts de la classe 40 depuis la grille et le tarif", {
  rap <- .vr_tarif_rapport("CHSE", 40, vr_tarif())
  g <- grille_l2(vr_t1_l2a(), vr_prix_l2a())$prix
  pu <- function(g, cl) g$prix_eur_m3[g$classe_diametre_cm == cl]
  coef <- 300 * 70 * 0.4 / 5
  expect_equal(coef * log(pu(g, 45) / pu(g, 40)), 422.2082, tolerance = 1e-6)
  expect_equal(coef * log(rap), 483.3059, tolerance = 1e-6)
  # gradient de prix negatif (D14, D52) : composition negative gardee, non NA, non ecretee
  gn <- grille_l2(vr_t1_l2a(), vr_prix_l2a(p45 = 60))$prix
  comp <- coef * log(pu(gn, 45) / pu(gn, 40))
  expect_equal(comp, -258.9731, tolerance = 1e-6)
  expect_equal(comp + coef * log(rap), 224.3327, tolerance = 1e-6)
})

test_that("comptes d'actifs : prelevements_m3 et croissance_m3 (L2-T9, mission 232)", {
  lot1 <- function(flux, t0 = vr_t0_l2a()) suppressWarnings(bilan_valeur_risque(
    inventaire_t1 = vr_t1_l2a(), inventaire_t0 = t0, flux = flux, prix = vr_prix_l2a(),
    deflateur = vr_deflateur_plat()))
  ca <- lot1(vr_paquet_t5())$comptes_actifs
  expect_equal(ca$prelevements_m3, 30, tolerance = 1e-9)
  expect_equal(ca$croissance_m3, 130, tolerance = 1e-9)
  # identite en volume : V_t0 + croissance - prelevements = V_t1 (360 + 130 - 30 = 460)
  expect_equal(360 + ca$croissance_m3 - ca$prelevements_m3, 460, tolerance = 1e-9)
  # valeur inchangee par l'ajout
  expect_equal(c(ca$ouverture, ca$croissance, ca$prelevements, ca$cloture),
               c(26800, 10700, 2100, 35400), tolerance = 1e-9)
  # sans flux : aucun prelevement, croissance = variation de volume
  sf <- lot1(NULL)$comptes_actifs
  expect_equal(sf$prelevements_m3, 0)
  expect_equal(sf$croissance_m3, 100, tolerance = 1e-9)
  # un seul inventaire : NA
  un <- suppressWarnings(bilan_valeur_risque(inventaire_t1 = vr_t1_l2a(), prix = vr_prix_l2a(),
                                             deflateur = vr_deflateur_plat(), date_calcul = as.Date("2026-01-01")))
  expect_true(is.na(un$comptes_actifs$prelevements_m3))
  expect_true(is.na(un$comptes_actifs$croissance_m3))
})
