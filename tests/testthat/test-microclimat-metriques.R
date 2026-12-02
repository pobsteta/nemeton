# test-microclimat-metriques.R : metrics_microclimat(), mission 143.
# Nuage synthetique construit ici, Lambert-93 (x, y en metres), sans reseau.
# Les tests qui appellent lidR sautent proprement s'il manque.

# Nuage : 20 m x 20 m, quatre pixels de 10 m. Origine (900000, 6500000).
#   SO (x 0-10, y 0-10)  : foret haute, Hmax 30 m
#   SE (x 10-20, y 0-10) : foret basse, Hmax 15 m
#   NO (x 0-10, y 10-20) : sol nu, retours entre 0 et 1 m
#   NE (x 10-20, y 10-20): aucun retour
nuage_synthetique <- function(seed = 1) {
  set.seed(seed)
  x0 <- 900000; y0 <- 6500000
  bloc <- function(dx, dy, n, zmax, classe) {
    z <- c(zmax, stats::runif(n - 1L, 0, zmax))
    data.frame(X = x0 + dx + stats::runif(n, 0.1, 9.9),
               Y = y0 + dy + stats::runif(n, 0.1, 9.9),
               Z = z, Classification = classe)
  }
  d <- rbind(bloc(0, 0, 4000, 30, 5L), bloc(10, 0, 3000, 15, 4L),
             bloc(0, 10, 300, 1, 2L))
  d$Classification <- as.integer(d$Classification)
  d
}

emprise_synthetique <- c(900000, 6500000, 900020, 6500020)

test_that("la grille de travail est calee sur des multiples de res", {
  g <- .microclimat_modele_grille(c(900003, 6500004, 900017, 6500012), 10, 2154)
  expect_equal(as.vector(terra::ext(g)), c(xmin = 900000, xmax = 900020,
                                           ymin = 6500000, ymax = 6500020))
  expect_equal(terra::res(g), c(10, 10))
  expect_match(terra::crs(g, describe = TRUE)$code, "2154")
  expect_error(.microclimat_modele_grille("ailleurs", 10, 2154),
               class = "nemeton_microclimat_entree")
})

test_that("metrics_microclimat refuse des arguments faux avant tout calcul", {
  e <- emprise_synthetique
  expect_error(metrics_microclimat(tempdir(), e, res = -1),
               class = "nemeton_microclimat_entree")
  expect_error(metrics_microclimat(tempdir(), e, k = NA),
               class = "nemeton_microclimat_entree")
  expect_error(metrics_microclimat(tempdir(), e, normaliser = NA),
               class = "nemeton_microclimat_entree")
  expect_error(metrics_microclimat(tempdir(), e, classes = "a"),
               class = "nemeton_microclimat_entree")
  expect_error(metrics_microclimat(tempdir(), "nulle part"),
               class = "nemeton_microclimat_entree")
  cf <- microclimat_coefs(); cf$hmax_plancher <- NULL
  expect_error(metrics_microclimat(tempdir(), e, coefs = cf),
               class = "nemeton_microclimat_entree")
})

test_that("sans lidR, l'erreur dit quoi installer", {
  local_mocked_bindings(.b5_lidr_ok = function() FALSE)
  expect_error(metrics_microclimat(tempdir(), emprise_synthetique),
               class = "nemeton_microclimat_lidr")
})

test_that("pixel sans vegetation au-dessus de 1,5 m : PAI 0, VCI 0, Hmax au plancher", {
  cf <- microclimat_coefs()
  r <- .microclimat_pixel(c(0, 0.2, 0.9, 1.4), k = 0.5,
                          plancher = cf$hmax_plancher)
  expect_identical(r$PAI, 0)
  expect_identical(r$VCI, 0)
  expect_identical(r$Hmax, cf$hmax_plancher)
  # le plancher vient du jeu de coefficients, pas d'une valeur en dur
  r2 <- .microclimat_pixel(c(0, 0.5), k = 0.5, plancher = 2.5)
  expect_identical(r2$Hmax, 2.5)
  # aucun retour (ou seulement des hauteurs negatives) : NA
  expect_true(is.na(.microclimat_pixel(numeric(0), 0.5, 1)$Hmax))
  expect_true(is.na(.microclimat_pixel(c(-1, -2), 0.5, 1)$PAI))
})

test_that("l'ecriture rend un GeoTIFF relisible, COG si le pilote existe", {
  r <- terra::rast(nrows = 2, ncols = 2, xmin = 900000, xmax = 900020,
                   ymin = 6500000, ymax = 6500020, crs = "EPSG:2154", nlyrs = 3)
  names(r) <- c("Hmax", "PAI", "VCI")
  terra::values(r) <- cbind(c(30, 15, 1, NA), c(5, 3, 0, NA), c(0.8, 0.7, 0, NA))
  f <- withr::local_tempfile(fileext = ".tif")
  ec <- suppressWarnings(.microclimat_ecrire(r, f))
  expect_true(file.exists(f))
  expect_true(ec$format %in% c("COG", "GTiff"))
  lu <- terra::rast(f)
  expect_equal(terra::nlyr(lu), 3)
  expect_equal(unname(terra::values(lu)[1, ]), c(30, 5, 0.8),
               tolerance = 1e-6)
  expect_equal(terra::res(lu), c(10, 10))
})

test_that("metrics_microclimat sur un nuage synthetique : trois couches, valeurs justes", {
  skip_if_not_installed("lidR")
  las <- lidR::LAS(nuage_synthetique(), crs = sf::st_crs(2154))
  m <- metrics_microclimat(las, emprise_synthetique, res = 10,
                           normaliser = FALSE)
  expect_s4_class(m, "SpatRaster")
  expect_identical(names(m), c("Hmax", "PAI", "VCI"))
  expect_equal(terra::res(m), c(10, 10))
  expect_equal(as.vector(terra::ext(m)), c(xmin = 900000, xmax = 900020,
                                           ymin = 6500000, ymax = 6500020))

  # Point du terrain a la bonne place : (x, y) en Lambert-93, metres.
  v <- function(x, y) unlist(terra::extract(m, cbind(x, y)))
  foret_haute <- v(900005, 6500005)
  foret_basse <- v(900015, 6500005)
  sol_nu      <- v(900005, 6500015)
  vide        <- v(900015, 6500015)

  # pas de NA en foret
  expect_false(anyNA(foret_haute)); expect_false(anyNA(foret_basse))
  # Hmax = hauteur maximale du nuage dans le pixel
  expect_equal(foret_haute[["Hmax"]], 30, tolerance = 1e-6)
  expect_equal(foret_basse[["Hmax"]], 15, tolerance = 1e-6)
  expect_gt(foret_haute[["PAI"]], foret_basse[["PAI"]] - 1e-9)
  expect_gt(foret_haute[["PAI"]], 0)
  expect_gte(foret_haute[["VCI"]], 0); expect_lte(foret_haute[["VCI"]], 1)
  # sol nu : PAI = 0, VCI = 0, Hmax au plancher du jeu de coefficients
  expect_equal(sol_nu[["PAI"]], 0)
  expect_equal(sol_nu[["VCI"]], 0)
  expect_equal(sol_nu[["Hmax"]], microclimat_coefs()$hmax_plancher)
  # pas de retour : NA
  expect_true(all(is.na(vide)))
})

test_that("k est un argument qui change le PAI", {
  skip_if_not_installed("lidR")
  las <- lidR::LAS(nuage_synthetique(), crs = sf::st_crs(2154))
  a <- metrics_microclimat(las, emprise_synthetique, k = 0.5, normaliser = FALSE)
  b <- metrics_microclimat(las, emprise_synthetique, k = 0.25, normaliser = FALSE)
  pa <- terra::extract(a[["PAI"]], cbind(900005, 6500005))[[1]]
  pb <- terra::extract(b[["PAI"]], cbind(900005, 6500005))[[1]]
  expect_false(isTRUE(all.equal(pa, pb)))
})

test_that("les metriques passent bout a bout dans microclimat_pente()", {
  skip_if_not_installed("lidR")
  las <- lidR::LAS(nuage_synthetique(), crs = sf::st_crs(2154))
  m <- metrics_microclimat(las, emprise_synthetique, normaliser = FALSE)
  r <- suppressWarnings(microclimat_pente(m))
  expect_identical(names(r), c("log_pente", "classe"))
  expect_true(is.finite(terra::extract(r[["log_pente"]],
                                       cbind(900005, 6500005))[[1]]))
  # le sol nu est plus chaud que la foret haute
  lp <- function(x, y) terra::extract(r[["log_pente"]], cbind(x, y))[[1]]
  expect_gt(lp(900005, 6500015), lp(900005, 6500005))
})

test_that("normalisation d'un nuage en altitudes, ecriture COG et relecture", {
  skip_if_not_installed("lidR")
  d <- nuage_synthetique()
  # sol plat a 120 m : on ajoute les retours sol (classe 2) et l'altitude
  sol <- data.frame(X = 900000 + stats::runif(2000, 0, 20),
                    Y = 6500000 + stats::runif(2000, 0, 20),
                    Z = 0, Classification = 2L)
  d <- rbind(d, sol); d$Z <- d$Z + 120
  las <- lidR::LAS(d, crs = sf::st_crs(2154))
  f <- withr::local_tempfile(fileext = ".tif")
  m <- suppressWarnings(metrics_microclimat(las, emprise_synthetique,
                                            normaliser = TRUE, sortie = f))
  expect_true(file.exists(f))
  expect_identical(names(m), c("Hmax", "PAI", "VCI"))
  h <- terra::extract(m[["Hmax"]], cbind(900005, 6500005))[[1]]
  expect_equal(h, 30, tolerance = 0.5)
})

test_that("un dossier de dalles est lu par LAScatalog et rend la meme grille", {
  skip_if_not_installed("lidR")
  d <- nuage_synthetique()
  dossier <- withr::local_tempdir()
  for (i in 1:2) {
    sel <- if (i == 1) d$X < 900010 else d$X >= 900010
    las <- lidR::LAS(d[sel, ], crs = sf::st_crs(2154))
    lidR::writeLAS(las, file.path(dossier, sprintf("dalle_%d.laz", i)))
  }
  m <- metrics_microclimat(dossier, emprise_synthetique, normaliser = FALSE,
                           buffer = 0)
  expect_identical(names(m), c("Hmax", "PAI", "VCI"))
  expect_equal(terra::extract(m[["Hmax"]], cbind(900005, 6500005))[[1]], 30,
               tolerance = 1e-3)
  expect_equal(terra::extract(m[["Hmax"]], cbind(900015, 6500005))[[1]], 15,
               tolerance = 1e-3)
  expect_error(metrics_microclimat(withr::local_tempdir(), emprise_synthetique),
               class = "nemeton_microclimat_entree")
})

test_that("des retours sous 1,5 m ne changent plus le VCI", {
  skip_if_not_installed("lidR")
  set.seed(7)
  haut <- c(30, stats::runif(400, 1.5, 30))
  bas <- stats::runif(300, 0, 1.49)
  a <- .microclimat_pixel(haut, k = 0.5, plancher = 1)
  b <- .microclimat_pixel(c(haut, bas), k = 0.5, plancher = 1)
  expect_false(is.na(a$VCI))
  expect_equal(b$VCI, a$VCI)
  expect_gte(a$VCI, 0); expect_lte(a$VCI, 1)
})

test_that("les tranches ou LAD() n'est pas fini sont signalees", {
  skip_if_not_installed("lidR")
  local_mocked_bindings(
    .microclimat_pixel = function(z, k, plancher, ...) {
      list(Hmax = max(z), PAI = 1, VCI = 0.5, LADinf = 2L)
    })
  las <- lidR::LAS(nuage_synthetique(), crs = sf::st_crs(2154))
  expect_warning(
    m <- metrics_microclimat(las, emprise_synthetique, normaliser = FALSE),
    class = "nemeton_microclimat_lad_inf")
  expect_gt(attr(m, "n_pixels_lad_inf"), 0)
  expect_identical(names(m), c("Hmax", "PAI", "VCI"))
})

test_that("dossier de dalles avec normalisation et tampon", {
  skip_if_not_installed("lidR")
  d <- nuage_synthetique()
  sol <- data.frame(X = 900000 + stats::runif(4000, 0, 20),
                    Y = 6500000 + stats::runif(4000, 0, 20),
                    Z = 0, Classification = 2L)
  d <- rbind(d, sol); d$Z <- d$Z + 120
  dossier <- withr::local_tempdir()
  for (i in 1:2) {
    sel <- if (i == 1) d$X < 900010 else d$X >= 900010
    lidR::writeLAS(lidR::LAS(d[sel, ], crs = sf::st_crs(2154)),
                   file.path(dossier, sprintf("dalle_%d.laz", i)))
  }
  m <- suppressWarnings(metrics_microclimat(dossier, emprise_synthetique,
                                            normaliser = TRUE, buffer = 10))
  expect_identical(names(m), c("Hmax", "PAI", "VCI"))
  expect_equal(terra::extract(m[["Hmax"]], cbind(900005, 6500005))[[1]], 30,
               tolerance = 0.5)
  expect_equal(terra::extract(m[["Hmax"]], cbind(900015, 6500005))[[1]], 15,
               tolerance = 0.5)
  expect_false(anyNA(terra::extract(m, cbind(900005, 6500005))))
})
