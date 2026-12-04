# Spec 075, etape 2 : CRSWIR et masques par date (calculs faits a la main, sans reference ni Python).

fm_bandes <- function(...) {
  defaut <- list(B02 = 100, B05 = 100, B8A = 1000, B11 = 1000, B12 = 1000)
  b <- utils::modifyList(defaut, list(...))
  lapply(b, function(x) matrix(x, nrow = 1))
}

test_that("CRSWIR : formule de fordead (constantes 864 / 1610.4 / 2185.7)", {
  att <- 1200 / (1000 + ((800 - 1000) / (2185.7 - 864)) * (1610.4 - 864))
  expect_equal(.fordead_natif_crswir(1000, 1200, 800), att, tolerance = 0)
  expect_equal(att, 1.3528, tolerance = 1e-3)
  # B12 = B8A : denominateur = B8A, CRSWIR = B11 / B8A
  expect_identical(.fordead_natif_crswir(500, 250, 500), 0.5)
})

test_that("CRSWIR : division par zero comme numpy (Inf, NaN), NA propage, aucune erreur", {
  # B8A = 0 et B12 = 0 : denominateur = 0
  expect_identical(.fordead_natif_crswir(0, 5, 0), Inf)
  expect_identical(.fordead_natif_crswir(0, -5, 0), -Inf)
  expect_true(is.nan(.fordead_natif_crswir(0, 0, 0)))
  expect_true(is.na(.fordead_natif_crswir(NA_real_, 5, 5)))
  expect_true(is.na(.fordead_natif_crswir(5, NA_real_, 5)))
  expect_true(is.na(.fordead_natif_crswir(5, 5, NA_real_)))
})

test_that("CLOUD_SHADOW_MASK : (B02 > 700) | (B02 <= 0) | (B12 <= 0), egalites strictes", {
  nuage <- function(b02, b12) .fordead_natif_masques(fm_bandes(B02 = b02, B12 = b12))$nuage_ombre[1, 1]
  expect_false(nuage(700, 1000))      # 700 : pas > 700
  expect_true(nuage(700.0001, 1000))
  expect_true(nuage(0, 1000))         # 0 : <= 0
  expect_true(nuage(-1, 1000))
  expect_false(nuage(0.0001, 1000))
  expect_true(nuage(100, 0))          # B12 = 0
  expect_true(nuage(100, -3))
  expect_false(nuage(100, 0.0001))
})

test_that("INVALID_INDEX_MASK : bornes 0.25 et 2 strictes, NaN invalide, Inf invalide par > 2", {
  # B8A = B12 = 1000 : CRSWIR = B11 / 1000 ; B11 sert de curseur
  idx <- function(b11, ...) .fordead_natif_masques(fm_bandes(B11 = b11, ...))$indice_invalide[1, 1]
  expect_false(idx(250))              # = 0.25 : pas < 0.25
  expect_true(idx(249.9999))
  expect_false(idx(2000))             # = 2 : pas > 2
  expect_true(idx(2000.001))
  expect_false(idx(1000))
  expect_true(idx(NA_real_))          # isnull
  expect_true(idx(1000, B8A = NA_real_))
  expect_true(idx(5, B8A = 0, B12 = 0))      # Inf > 2
  expect_true(idx(0, B8A = 0, B12 = 0))      # 0/0 = NaN : isnull
})

test_that("INVALID_PIXEL_MASK = union ; STOP_MASK : B05 > 700 strict", {
  m <- .fordead_natif_masques(list(
    B02 = matrix(c(100, 800, 100, 800), 1), B05 = matrix(c(700, 701, 5000, 0), 1),
    B8A = matrix(1000, 1, 4), B11 = matrix(c(1000, 1000, 100, 1000), 1), B12 = matrix(1000, 1, 4)))
  expect_identical(m$nuage_ombre,     matrix(c(FALSE, TRUE, FALSE, TRUE), 1))
  expect_identical(m$indice_invalide, matrix(c(FALSE, FALSE, TRUE, FALSE), 1))
  expect_identical(m$pixel_invalide,  matrix(c(FALSE, TRUE, TRUE, TRUE), 1))
  expect_identical(m$stop,            matrix(c(FALSE, TRUE, TRUE, FALSE), 1))
})

test_that("bande NA (nodata) : comparaisons FALSE comme numpy, pixel invalide par l'indice nul", {
  m <- .fordead_natif_masques(fm_bandes(B02 = NA_real_, B05 = NA_real_, B8A = NA_real_,
                                        B11 = NA_real_, B12 = NA_real_))
  expect_false(m$nuage_ombre[1, 1])
  expect_false(m$stop[1, 1])
  expect_true(m$indice_invalide[1, 1])
  expect_true(m$pixel_invalide[1, 1])
})

test_that("masque de geometrie : polygone non rectangulaire, cellules a centre hors polygone -> NA", {
  # grille 10 m de 8 x 8 cellules ; triangle (0,0)-(80,0)-(0,80) (coordonnees locales) :
  # centre (x, y) = (5 + 10 j, 75 - 10 i), dedans si x + y < 80 <=> j < i ; diagonale (j = i) sur le bord : non testee
  bornes <- c(xmin = 700000, ymin = 5100000, xmax = 700080, ymax = 5100080)
  tri <- sf::st_sfc(sf::st_polygon(list(rbind(c(700000, 5100000), c(700080, 5100000),
                                              c(700000, 5100080), c(700000, 5100000)))),
                    crs = "EPSG:32631")
  g <- .fordead_natif_grille_zone(bornes, res = 10, geometrie = tri, crs = "EPSG:32631")
  expect_equal(c(g$nx, g$ny), c(8, 8))
  att <- outer(0:7, 0:7, function(i, j) j < i)
  hors_diag <- row(att) != col(att)
  expect_identical(g$masque[hors_diag], att[hors_diag])
  f <- withr::local_tempfile(fileext = ".tif")
  r <- terra::rast(nrows = 8, ncols = 8, xmin = 700000, xmax = 700080, ymin = 5100000, ymax = 5100080,
                   crs = "EPSG:32631", vals = 1)
  terra::writeRaster(r, f, datatype = "FLT4S")
  m <- .fordead_natif_lire_bande(f, g)
  expect_identical(is.na(m), !g$masque)
  expect_true(all(m[g$masque] == 1))
})

test_that("masque de geometrie : absent sans geometrie", {
  bornes <- c(xmin = 700000, ymin = 5100000, xmax = 700040, ymax = 5100040)
  g <- .fordead_natif_grille_zone(bornes, res = 10, crs = "EPSG:32631")
  expect_null(g$masque)
})
