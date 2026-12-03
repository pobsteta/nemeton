# Etape 2 du moteur natif (spec 074) : bandes FRE en bicubique sur la grille de
# reference. Scene synthetique construite dans le test, sans reseau.

nb_raster <- function(vals, nr, nc, res, x0 = 840000, y0 = 6690000,
                      crs = "EPSG:2154") {
  r <- terra::rast(nrows = nr, ncols = nc, xmin = x0, xmax = x0 + nc * res,
                   ymin = y0 - nr * res, ymax = y0, crs = crs)
  terra::values(r) <- vals
  r
}

# Scene : B2 et B4 a 10 m (grille 8 x 12), B5 a 20 m (4 x 6) valant `v20`.
nb_scene <- function(v20, env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  pre <- "SENTINEL2A_20250101-104753-241_L2A_T31TFN_C_V4-0"
  sc <- file.path(dir, pre)
  dir.create(sc)
  ecrire <- function(r, b) {
    terra::writeRaster(r, file.path(sc, paste0(pre, "_FRE_", b, ".tif")),
                       datatype = "INT2S")
  }
  v10 <- rep(seq(100, by = 10, length.out = 12), times = 8)
  ecrire(nb_raster(v10, 8, 12, 10), "B2")
  ecrire(nb_raster(v10 + 5, 8, 12, 10), "B4")
  ecrire(nb_raster(v20, 4, 6, 20), "B5")
  sc
}

test_that("la grille de sortie est celle de reference (etendue, resolution, CRS)", {
  sc <- nb_scene(rep(1000, 24))
  out <- .reconfort_natif_bandes_scene(sc, bandes = c("B4", "B5"), lignes = 3L)
  ref <- nb_raster(0, 8, 12, 10)
  expect_true(terra::compareGeom(out, ref, stopOnError = FALSE))
  expect_equal(names(out), c("B4", "B5"))
  expect_equal(terra::res(out), c(10, 10))
  expect_true(terra::same.crs(out, ref))
})

test_that("B4 a 10 m sur sa propre grille reste inchangee", {
  sc <- nb_scene(rep(1000, 24))
  out <- .reconfort_natif_bandes_scene(sc, bandes = "B4", lignes = 3L)
  attendu <- rep(seq(105, by = 10, length.out = 12), times = 8)
  expect_equal(as.numeric(terra::values(out)[, 1]), attendu)
})

test_that("valeur bicubique calculee a la main (noyau de Keys, a = -0.5), tronquee vers 0", {
  # Colonnes sources 0, 100, 400, 902, 1600, 2500 ; une cellule de sortie a 10 m
  # tombe a +0.25 pixel source du centre de la colonne 3 : poids 1D de Keys en
  # t = 0.25. Parties decimales >= 0.5 : trunc et round departagent.
  w <- c(-0.0703125, 0.8671875, 0.2265625, -0.0234375)
  for (signe in c(1, -1)) {
    col <- signe * c(0, 100, 400, 902, 1600, 2500)
    sc <- nb_scene(rep(col, times = 4))
    out <- .reconfort_natif_bandes_scene(sc, bandes = "B5", lignes = 4L)
    v <- terra::values(out, mat = FALSE)
    exact_d <- sum(w * col[2:5])        # moitie droite de la colonne source 3
    exact_g <- sum(rev(w) * col[2:5])   # moitie gauche de la colonne source 4
    expect_gte(abs(exact_d - trunc(exact_d)), 0.5)
    expect_gte(abs(exact_g - trunc(exact_g)), 0.5)
    expect_false(trunc(exact_d) == round(exact_d))
    expect_equal(v[4 * 12 + 6], trunc(exact_d))
    expect_equal(v[4 * 12 + 7], trunc(exact_g))
  }
})

test_that("le masque est applique : pixels masques a NA", {
  sc <- nb_scene(rep(1000, 24))
  m <- nb_raster(0, 8, 12, 10)
  mv <- rep(0, 96); mv[c(1, 50)] <- 1
  terra::values(m) <- mv
  out <- .reconfort_natif_bandes_scene(sc, bandes = c("B4", "B5"),
                                       masque = m, lignes = 3L)
  v <- terra::values(out)
  expect_true(all(is.na(v[c(1, 50), ])))
  expect_equal(sum(is.na(v)), 4L)
})

test_that("un CRS different est reprojete en bicubique sur la grille", {
  sc <- nb_scene(rep(1000, 24))
  grille <- nb_raster(0, 8, 12, 10)
  pre <- basename(sc)
  # B5 reecrite en WGS84 : la fonction doit la reprojeter
  f <- file.path(sc, paste0(pre, "_FRE_B5.tif"))
  b5 <- terra::project(terra::rast(f), "EPSG:4326")
  terra::values(b5) <- 1000
  terra::writeRaster(b5, f, datatype = "INT2S", overwrite = TRUE)
  out <- .reconfort_natif_bandes_scene(sc, grille = grille, bandes = "B5")
  expect_true(terra::compareGeom(out, grille, stopOnError = FALSE))
  expect_true(all(terra::values(out, mat = FALSE) == 1000, na.rm = TRUE))
  expect_gt(sum(!is.na(terra::values(out, mat = FALSE))), 0)
})

test_that("une bande absente ou en double est une erreur claire", {
  sc <- nb_scene(rep(1000, 24))
  expect_error(.reconfort_natif_bandes_scene(sc, bandes = "B12"),
               "Expected exactly one")
})
