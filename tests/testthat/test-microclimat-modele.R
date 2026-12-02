# test-microclimat-modele.R : modele de pente de Gril et al. (2023), mission 142.
# Valeurs de reference du brief (section 4.6), calculees a la main.
# Rasters synthetiques en Lambert-93 (x, y en metres), sans reseau.

metriques <- function(hmax, pai, vci) {
  n <- length(hmax)
  r <- terra::rast(nrows = 1, ncols = n, xmin = 900000, xmax = 900000 + 10 * n,
                   ymin = 6500000, ymax = 6500010, crs = "EPSG:2154")
  m <- c(r, r, r)
  names(m) <- c("Hmax", "PAI", "VCI")
  terra::values(m) <- cbind(hmax, pai, vci)
  m
}

test_that("microclimat_coefs rend le jeu blois_2023, sans valeur inventee", {
  cf <- microclimat_coefs()
  expect_identical(cf$jeu, "blois_2023")
  expect_equal(cf$seuil_classe, 0.069)
  expect_equal(unname(cf$modeles$complet$coefficients),
               c(0.39287, -0.07405, -0.04435, -0.19524))
  expect_equal(unname(cf$modeles$hmax_seul$coefficients), c(0.43690, -0.19924))
  expect_equal(cf$modeles$complet$r2, 0.911)
  expect_equal(cf$plage$hmax, c(2.6, 38))
  expect_true(nzchar(cf$citation))
  expect_error(microclimat_coefs("ailleurs"),
               class = "nemeton_microclimat_jeu_inconnu")
})

test_that("les trois cas chiffres du brief", {
  m <- metriques(c(30, 15, 2.6), c(5, 3, 0.04), c(0.85, 0.75, 0))
  r <- expect_no_warning(microclimat_pente(m))
  lp <- terra::values(r[["log_pente"]])[, 1]
  expect_equal(lp, c(-0.247, -0.087, 0.320), tolerance = 0.0006)
  expect_equal(exp(lp), c(0.781, 0.917, 1.378), tolerance = 0.001)
  cl <- as.character(terra::values(r[["classe"]], dataframe = TRUE)[, 1])
  expect_equal(cl, c("plus frais", "plus frais", "plus chaud"))
})

test_that("une valeur entre -0,069 et +0,069 est couplee", {
  # calcules a la main : (10 ; 2 ; 0,6) -> +0,017 ; (12 ; 3 ; 0,5) -> -0,022
  m <- metriques(c(10, 12), c(2, 3), c(0.6, 0.5))
  r <- microclimat_pente(m)
  lp <- terra::values(r[["log_pente"]])[, 1]
  expect_equal(lp, c(0.017, -0.022), tolerance = 0.001)
  cl <- as.character(terra::values(r[["classe"]], dataframe = TRUE)[, 1])
  expect_equal(cl, c("couple", "couple"))
})

test_that("le seuil vient du jeu de coefficients, bornes incluses dans couple", {
  cf <- microclimat_coefs()
  cf$seuil_classe <- 0.25
  m <- metriques(30, 5, 0.85)  # -0.247 : couple si seuil 0.25
  r <- microclimat_pente(m, cf)
  expect_equal(as.character(terra::values(r[["classe"]], dataframe = TRUE)[, 1]),
               "couple")
})

test_that("avertissement hors plage de calibration, sans toucher au calcul", {
  m <- metriques(c(45, 15), c(5, 3), c(0.85, 0.75))
  expect_warning(r <- microclimat_pente(m),
                 class = "nemeton_microclimat_hors_plage")
  expect_true(all(is.finite(terra::values(r[["log_pente"]]))))
  m2 <- metriques(15, 9, 0.75)
  expect_warning(microclimat_pente(m2), class = "nemeton_microclimat_hors_plage")
})

test_that("Hmax seul utilise le modele univarie ; plancher avant le logarithme", {
  h <- metriques(c(30, 0), c(5, 0), c(0.85, 0))[["Hmax"]]
  r <- suppressWarnings(microclimat_pente(h))
  lp <- terra::values(r[["log_pente"]])[, 1]
  expect_equal(lp[1], 0.43690 - 0.19924 * log(30), tolerance = 1e-6)
  expect_true(is.finite(lp[2]))   # Hmax = 0 : logarithme defini
})

test_that("NA reste NA", {
  m <- metriques(c(30, NA), c(5, 3), c(0.85, 0.75))
  lp <- terra::values(microclimat_pente(m)[["log_pente"]])[, 1]
  expect_true(is.na(lp[2]))
})

test_that("scenario : baisser Hmax et PAI dans la zone augmente log(pente), rien ailleurs", {
  m <- metriques(rep(30, 4), rep(5, 4), rep(0.85, 4))
  # zone = les deux pixels de droite (x de 900020 a 900040)
  zone <- sf::st_sf(geometry = sf::st_sfc(sf::st_polygon(list(rbind(
    c(900020, 6500000), c(900040, 6500000), c(900040, 6500010),
    c(900020, 6500010), c(900020, 6500000)))), crs = 2154))
  sc <- suppressWarnings(
    microclimat_scenario(m, zone, hmax = 3, pai = 0.5, vci = 0.1))
  avant <- terra::values(microclimat_pente(m)[["log_pente"]])[, 1]
  apres <- terra::values(sc$raster[["log_pente"]])[, 1]
  expect_equal(apres[1:2], avant[1:2])
  expect_true(all(apres[3:4] > avant[3:4]))
  expect_equal(terra::values(sc$metrics[["Hmax"]])[, 1], c(30, 30, 3, 3))
  expect_equal(terra::values(sc$metrics[["PAI"]])[, 1], c(5, 5, 0.5, 0.5))
  tb <- sc$tableau
  expect_named(tb, c("grandeur", "avant", "apres"))
  expect_equal(tb$grandeur, c("log_pente_moyen", "part_plus_frais",
                              "part_couple", "part_plus_chaud"))
  expect_equal(tb$avant[tb$grandeur == "part_plus_frais"], 1)
  expect_equal(tb$apres[tb$grandeur == "part_plus_chaud"], 1)
  expect_gt(tb$apres[1], tb$avant[1])
})

test_that("scenario : zone hors raster et entrees invalides sont refusees", {
  m <- metriques(rep(30, 2), rep(5, 2), rep(0.85, 2))
  loin <- sf::st_sf(geometry = sf::st_sfc(sf::st_polygon(list(rbind(
    c(800000, 6400000), c(800010, 6400000), c(800010, 6400010),
    c(800000, 6400010), c(800000, 6400000)))), crs = 2154))
  expect_error(microclimat_scenario(m, loin, hmax = 3),
               class = "nemeton_microclimat_zone")
  expect_error(microclimat_scenario(m, loin, hmax = c(1, 2)),
               class = "nemeton_microclimat_entree")
})

test_that("extrapolation de log(pente) : avertit avec le nombre de pixels, pas dans la plage", {
  # Hmax = 1 (plancher), PAI 0, VCI 0 : 0,393 > 0,36 ; 2 pixels sur 3
  m <- metriques(c(1, 1, 30), c(0, 0, 5), c(0, 0, 0.85))
  w <- tryCatch(
    withCallingHandlers(microclimat_pente(m),
      nemeton_microclimat_hors_plage = function(c) invokeRestart("muffleWarning")),
    nemeton_microclimat_extrapolation = function(w) w)
  expect_s3_class(w, "nemeton_microclimat_extrapolation")
  expect_match(conditionMessage(w), "2")
  # plage lue dans le jeu : elargie, plus d'avertissement d'extrapolation
  cf <- microclimat_coefs()
  cf$plage$log_pente <- c(-1, 1)
  expect_no_warning(suppressWarnings(microclimat_pente(m, cf)),
                    class = "nemeton_microclimat_extrapolation")
  # cas dans la plage : aucun avertissement
  expect_no_warning(microclimat_pente(metriques(30, 5, 0.85)))
  expect_true(microclimat_coefs()$hmax_plancher_provisoire)
})
