# Spec 076 lot 2 (mission 234, rôle testeur) : echantillonnage et fourchette de delta.
# L2-T13, T14, T27. Chiffres recalcules par script contre les fixtures (annexe C.2 du lot 1) :
# T13 demi-largeur 65 736,32 (la spec arrondit a 65 736,33), bornes [-97,3232 ; 1 216,8635] ;
# T27 delta 319,8686 et +/-714,4953 : tous confirmes.
# Rouge attendu : sautes tant que production_valeur() n'existe pas. Interface : INTERFACE-lot2.md.
testthat::local_edition(3)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

# t0 plein : 1 500 tiges de 1 m3 (classe 40) sur U2 (20 ha) ; prix 80 EUR/m3.
vr_t0_plein_u2 <- function() vr_inv_arbres(VR_T0, c(`40` = 1500), id_ugf = "U2", surf = 20)

test_that("L2-T13 : echantillonnage a t1, plein a t0 ; delta, taux, fourchette independante", {
  skip_si_absent("production_valeur")
  r <- vr_prod(t1 = vr_inv_echantillon(VR_T1), t0 = vr_t0_plein_u2(), prix = vr_prix(80))
  p <- r$production
  expect_equal(r$capital$vc_t1_eur, 176000, tolerance = 1e-9)
  expect_equal(r$capital$vc_t0_eur, 120000, tolerance = 1e-9)
  expect_equal(p$croissance_valeur_eur, 56000, tolerance = 1e-9)
  expect_equal(p$delta_eur_ha_an, 559.7701, tolerance = 1e-6)
  expect_equal(r$taux_fonctionnement$vc_eur_ha, 7400, tolerance = 1e-9)
  expect_equal(r$taux_fonctionnement$valeur, 0.0756446, tolerance = 1e-6)
  demi <- qt(0.975, 3) * 12.909944 * 20 * 80                       # 65 736,32 EUR
  expect_equal(demi, 65736.33, tolerance = 1e-6)
  expect_equal(r$fourchette$delta_eur_ha_an,
               p$delta_eur_ha_an + c(-1, 1) * demi / 20 / VR_DUREE, tolerance = 1e-6)
  expect_equal(r$fourchette$delta_eur_ha_an, c(-97.3232, 1216.8635), tolerance = 1e-6)
  expect_identical(r$fourchette$methode, "independante")
  expect_true(all(r$par_classe$niveau == "classe"))
})

test_that("L2-T14 : plan inconnu (sans poids), indicatif, pas de fourchette", {
  skip_si_absent("production_valeur")
  t1 <- vr_inv_echantillon(VR_T1)
  t1$poids <- NULL
  r <- vr_prod(t1 = t1, t0 = vr_t0_plein_u2(), prix = vr_prix(80))
  expect_identical(r$statut, "indicatif")
  expect_null(r$fourchette)
})

# Deux echantillons aux memes 4 placettes ; ecarts tous egaux a 20 m3/ha.
vr_paire_appariee <- function(deplacement_m = 0) {
  xy <- function(d, dx = 0) { d$x_placette <- seq(100, by = 100, length.out = 4) + c(dx, 0, 0, 0)
                              d$y_placette <- 500; d }
  list(t0 = xy(vr_inv_echantillon(VR_T0, vol_placette = c(6, 8, 10, 12))),
       t1 = xy(vr_inv_echantillon(VR_T1, vol_placette = c(8, 10, 12, 14)), deplacement_m))
}

test_that("L2-T27 : fourchette appariee (memes placettes), variance des ecarts nulle", {
  skip_si_absent("production_valeur")
  pp <- vr_paire_appariee()
  r <- vr_prod(t1 = pp$t1, t0 = pp$t0, prix = vr_prix(80))
  expect_equal(r$production$croissance_valeur_eur, 32000, tolerance = 1e-9)
  expect_equal(r$production$delta_eur_ha_an, 319.8686, tolerance = 1e-6)
  expect_identical(r$fourchette$methode, "appariee")
  expect_equal(r$fourchette$delta_eur_ha_an, rep(319.8686, 2), tolerance = 1e-6)   # reduite au point
})

test_that("L2-T27 : placette deplacee de 50 m, avertissement et retour a l'independant", {
  skip_si_absent("production_valeur")
  pp <- vr_paire_appariee(deplacement_m = 50)
  r <- NULL
  cl <- vr_avertissements(r <- vr_prod(t1 = pp$t1, t0 = pp$t0, prix = vr_prix(80)))
  expect_true("nemeton_vr_placette_deplacee" %in% cl)
  expect_identical(r$fourchette$methode, "independante")
  demi <- qt(0.975, 6) * 18.257419 * 20 * 80                        # 71 478,87 EUR
  expect_equal(demi, 71478.87, tolerance = 1e-6)
  expect_equal(r$fourchette$delta_eur_ha_an, 319.8686 + c(-1, 1) * 714.4953, tolerance = 1e-6)
})
