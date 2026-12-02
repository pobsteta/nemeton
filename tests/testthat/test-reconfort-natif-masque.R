# Etape 1 du moteur natif (spec 074) : masque par date a la regle d'IOTA2.
# Scene synthetique construite dans le test, sans reseau ni donnees reelles.

nm_raster <- function(vals, nr = 6, nc = 8, res = 10, x0 = 840000, y0 = 6690000) {
  r <- terra::rast(nrows = nr, ncols = nc, xmin = x0, xmax = x0 + nc * res,
                   ymin = y0 - nr * res, ymax = y0, crs = "EPSG:2154")
  terra::values(r) <- vals
  r
}

nm_scene <- function(clm, sat, edg, env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  pre <- "SENTINEL2A_20250101-104753-241_L2A_T31TFN_C_V4-0"
  sc <- file.path(dir, pre)
  dir.create(file.path(sc, "MASKS"), recursive = TRUE)
  ecrire <- function(r, m) {
    terra::writeRaster(r, file.path(sc, "MASKS", paste0(pre, "_", m, ".tif")),
                       datatype = "INT1U")
  }
  ecrire(clm, "CLM_R1")
  ecrire(sat, "SAT_R1")
  ecrire(edg, "EDG_R1")
  sc
}

test_that("toute valeur non nulle de CLM, SAT ou EDG masque, valeurs brutes (1 = masque)", {
  n <- 48
  clm <- rep(0, n); sat <- rep(0, n); edg <- rep(0, n)
  clm[c(1, 2)] <- c(3, 27)      # codes MAJA bruts, pas seulement 1
  sat[5] <- 1
  edg[c(10, 48)] <- 1
  sc <- nm_scene(nm_raster(clm), nm_raster(sat), nm_raster(edg))
  m <- .reconfort_natif_masque_scene(sc, lignes = 4L)
  v <- terra::values(m, mat = FALSE)
  expect_equal(as.integer(v), as.integer((clm + sat + edg) != 0))
  expect_equal(sum(v), 5)
  expect_true(terra::compareGeom(m, nm_raster(clm), stopOnError = FALSE))
})

test_that("la somme brute ne retombe pas a zero : 255 + 1 masque", {
  n <- 48
  a <- rep(0, n); a[7] <- 255
  b <- rep(0, n); b[7] <- 1
  sc <- nm_scene(nm_raster(a), nm_raster(b), nm_raster(rep(0, n)))
  m <- .reconfort_natif_masque_scene(sc)
  expect_equal(terra::values(m, mat = FALSE)[7], 1)
})

test_that("grille de reference plus fine : plus proche voisin, sans valeur intermediaire", {
  n <- 48
  clm <- rep(0, n); clm[c(10, 11)] <- 3
  sc <- nm_scene(nm_raster(clm), nm_raster(rep(0, n)), nm_raster(rep(0, n)))
  fine <- terra::rast(nrows = 12, ncols = 16, xmin = 840000, xmax = 840080,
                      ymin = 6689940, ymax = 6690000, crs = "EPSG:2154")
  m <- .reconfort_natif_masque_scene(sc, grille = fine, lignes = 5L)
  expect_equal(dim(m)[1:2], c(12, 16))
  expect_true(all(terra::values(m, mat = FALSE) %in% c(0, 1)))
  expect_equal(sum(terra::values(m, mat = FALSE)), 8)  # 2 cellules x 4 sous-cellules
})

test_that("cellule hors emprise = 0 (fv par defaut de Superimpose) ; scene sans masques : erreur", {
  z <- nm_raster(rep(0, 48))
  sc <- nm_scene(z, z, z)
  large <- terra::rast(nrows = 6, ncols = 10, xmin = 840000, xmax = 840100,
                       ymin = 6689940, ymax = 6690000, crs = "EPSG:2154")
  m <- .reconfort_natif_masque_scene(sc, grille = large)
  v <- matrix(terra::values(m, mat = FALSE), nrow = 6, byrow = TRUE)
  expect_true(all(v[, 9:10] == 0))
  expect_true(all(v[, 1:8] == 0))
  expect_error(.reconfort_natif_masque_scene(withr::local_tempdir()))
})

test_that("scene en UTM 31N, grille en 2154 : reprojection plus proche voisin, pas 100 % masque", {
  g <- terra::rast(nrows = 40, ncols = 40, xmin = 840000, xmax = 840400,
                   ymin = 6689600, ymax = 6690000, crs = "EPSG:2154")
  cl <- g
  terra::values(cl) <- 0
  cl[15:17, 20:22] <- 3
  utm <- terra::project(cl, "EPSG:32631", method = "near", res = 10)
  zero <- utm
  terra::values(zero) <- 0
  sc <- nm_scene(utm, zero, zero)
  m <- .reconfort_natif_masque_scene(sc, grille = g, lignes = 7L)
  v <- terra::values(m, mat = FALSE)
  expect_gt(sum(v), 0)
  expect_lt(sum(v), 40)  # le nuage, pas la tuile entiere
  expect_gt(mean(v[terra::values(cl, mat = FALSE) == 3]), 0.7)
})
