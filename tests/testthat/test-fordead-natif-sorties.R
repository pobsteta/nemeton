# Spec 075, etape 4 : sorties natives au format fordead + backward_start en R.
# Valeurs attendues de backward_start : calculees avec fordead 2.1.1 (fordead.utils.backward_start),
# dates 2019-01-01 + 10 j * i (indice i entre parentheses).

d10 <- as.Date("2019-01-01") + 10 * (0:7)

bs <- function(v) {
  v <- as.numeric(v)
  .fordead_natif_backward_start(matrix(v, nrow = 1L), d10[seq_along(v)])
}
idx <- function(i) as.numeric(d10[i + 1L])   # indice 0 = premiere date

test_that("backward_start : aucune anomalie, ou retour a 0 en fin de serie -> NA", {
  expect_true(is.na(bs(c(0, 0, 0, 0))))
  expect_true(is.na(bs(c(1, 1, 0, 0))))
  expect_true(is.na(bs(c(1, 0))))
  expect_true(is.na(bs(c(NA, NA))))
})

test_that("backward_start : anomalie des la premiere date -> premiere date", {
  expect_equal(bs(c(1, 1, 1, 1)), idx(0))
  expect_equal(bs(1), idx(0))
})

test_that("backward_start : debut de la derniere periode non nulle", {
  expect_equal(bs(c(0, 1)), idx(1))
  expect_equal(bs(c(0, 1, 0, 1)), idx(3))
  expect_equal(bs(c(0, 1, 1, 0, 1, 1)), idx(4))
})

test_that("backward_start : NA comme numpy (NaN ignores par le cumul, derniere valeur NA -> NA)", {
  expect_equal(bs(c(0, 1, NA, 1)), idx(1))
  expect_true(is.na(bs(c(1, 1, NA))))
  expect_equal(bs(c(NA, 1, 1)), idx(0))
  expect_equal(bs(c(NA, 0, 1)), idx(2))
  expect_equal(bs(c(NA, NA, 1)), idx(0))
  expect_equal(bs(c(1, NA, 0, 1)), idx(3))
})

test_that("backward_start : plusieurs pixels a la fois", {
  x <- rbind(c(0, 0, 0), c(0, 1, 1), c(1, 1, 1), c(1, 0, 1))
  expect_equal(.fordead_natif_backward_start(x, d10[1:3]),
               c(NA, idx(1), idx(0), idx(2)))
})

# --- sorties : format fordead -----------------------------------------------------------------
fabriquer <- function() {
  skip_if_not_installed("terra")
  grille <- .fordead_natif_grille(x0 = 500000, y0 = 5100050, res = 10, nx = 3L, ny = 2L,
                                  crs = "EPSG:32631")
  dates <- as.Date("2018-12-01") + c(0, 15, 30, 41, 56)
  np <- 6L
  crswir <- matrix(0.5, np, 5L); crswir[2, 4] <- NA
  invalide <- matrix(FALSE, np, 5L); invalide[1, 2] <- TRUE
  res <- list(
    coeff = matrix(seq_len(np * 5L) / 10, np, 5L), modelise = c(TRUE, TRUE, FALSE, TRUE, TRUE, TRUE),
    anomaly_confirmed = matrix(c(0L, 1L, 0L, 1L, 1L, 0L, 0L, 1L, 0L, 1L, 0L, 0L), np, 2L),
    consecutive_detections = matrix(c(0L, 3L, 0L, 7L, 12L, 0L, 0L, 4L, 0L, 8L, 0L, 0L), np, 2L),
    stop_confirmed = matrix(c(0L, 0L, 0L, 1L, 0L, 0L, 0L, 0L, 0L, 1L, 0L, 0L), np, 2L),
    anomaly_index = matrix(c(0, .2, 0, .3, 1.5, 0, 0, .25, 0, .35, 0, 0), np, 2L))
  list(grille = grille, dates = dates, crswir = crswir, invalide = invalide, res = res)
}

test_that("les sorties natives ont les types, remplissages et noms de fordead", {
  f <- fabriquer(); dossier <- withr::local_tempdir()
  .fordead_natif_ecrire_sorties(f$res, f$crswir, f$invalide, f$dates, as.Date("2018-12-31"),
                                f$grille, dossier)
  # dates suivies : 2019-01-11 et 2019-01-26
  for (l in c("ANOMALY_CONFIRMED", "CONSECUTIVE_DETECTIONS", "STOP_CONFIRMED", "ANOMALY_INDEX")) {
    expect_equal(basename(.list_layer_files(dossier, l)),
                 sprintf("fordead_%s_%s.tif", c("20190111", "20190126"), l))
  }
  expect_length(.list_layer_files(dossier, "CRSWIR"), 5L)
  expect_length(.list_layer_files(dossier, "INVALID_PIXEL_MASK"), 5L)
  r8 <- terra::rast(.list_layer_files(dossier, "ANOMALY_CONFIRMED")[1])
  expect_equal(terra::datatype(r8), "INT1U")
  expect_true(any(grepl("NoData Value=255", terra::describe(terra::sources(r8)), fixed = TRUE)))
  expect_equal(terra::datatype(terra::rast(.list_layer_files(dossier, "ANOMALY_INDEX")[1])), "FLT4S")
  expect_equal(terra::datatype(terra::rast(.list_layer_files(dossier, "CRSWIR")[1])), "FLT4S")
  m <- terra::rast(file.path(dossier, "fit", "model.tif"))
  expect_equal(terra::nlyr(m), 5L)
  expect_equal(terra::datatype(m)[1], "FLT4S")
  expect_equal(terra::datatype(terra::rast(file.path(dossier, "fit", "modelled_pixels.tif"))), "INT1U")
  # emprise et CRS
  expect_equal(as.vector(terra::ext(r8)), c(xmin = 500000, xmax = 500030, ymin = 5100030, ymax = 5100050),
               ignore_attr = TRUE)
  expect_equal(terra::crs(r8, describe = TRUE)$code, "32631")
})

test_that("les sorties natives conservent la place des pixels (ny != nx)", {
  f <- fabriquer(); dossier <- withr::local_tempdir()
  .fordead_natif_ecrire_sorties(f$res, f$crswir, f$invalide, f$dates, as.Date("2018-12-31"),
                                f$grille, dossier)
  r <- terra::rast(.list_layer_files(dossier, "CONSECUTIVE_DETECTIONS")[1])
  expect_equal(as.vector(terra::as.matrix(r, wide = TRUE)), f$res$consecutive_detections[, 1])
  # NaN du CRSWIR et pixel non modelise
  cr <- terra::rast(.list_layer_files(dossier, "CRSWIR")[4])
  expect_true(is.nan(terra::as.matrix(cr, wide = TRUE)[2]) || is.na(terra::as.matrix(cr, wide = TRUE)[2]))
  mp <- terra::rast(file.path(dossier, "fit", "modelled_pixels.tif"))
  expect_equal(as.vector(terra::as.matrix(mp, wide = TRUE)), c(0, 0, 1, 0, 0, 0))
  md <- terra::rast(file.path(dossier, "fit", "model.tif"))
  expect_equal(as.vector(terra::as.matrix(md[[1]], wide = TRUE)), f$res$coeff[, 1], tolerance = 1e-6)
})

test_that("les classes 0-4 se calculent inchangees sur les sorties natives", {
  f <- fabriquer(); dossier <- withr::local_tempdir()
  .fordead_natif_ecrire_sorties(f$res, f$crswir, f$invalide, f$dates, as.Date("2018-12-31"),
                                f$grille, dossier)
  cl <- .fordead_2x_status_to_classes(dossier)
  # derniere date : confirmees = px2, px4 ; cd = (0,4,0,8,0,0) ; stop = px4
  # confirmee & cd >= 3 -> 1 (px2) ; px4 : stop confirme -> 4
  expect_equal(as.vector(terra::as.matrix(cl, wide = TRUE)), c(0, 1, 0, 4, 0, 0))
  # le bundle lit CRSWIR + masque + modele
  st <- .build_crswir_masked_stack(dossier)
  expect_equal(terra::nlyr(st), 5L)
  expect_true(is.na(terra::as.matrix(st[[2]], wide = TRUE)[1]))   # pixel invalide a la date 2
})

test_that("premiere date de deperissement native depuis les couches ecrites", {
  f <- fabriquer(); dossier <- withr::local_tempdir()
  .fordead_natif_ecrire_sorties(f$res, f$crswir, f$invalide, f$dates, as.Date("2018-12-31"),
                                f$grille, dossier)
  r <- .compute_first_dieback_date_natif(dossier)
  expect_s4_class(r, "SpatRaster")
  expect_equal(names(r), "first_dieback_date")
  # ac = col1 (0,1,0,1,1,0), col2 (0,1,0,1,0,0) : derniere valeur > 0 pour px2 et px4, sans
  # transition -> premiere date suivie
  v <- as.vector(terra::as.matrix(r, wide = TRUE))
  d1 <- as.numeric(as.Date("2019-01-11"))
  expect_equal(v, c(NA, d1, NA, d1, NA, NA))
  expect_null(suppressWarnings(.compute_first_dieback_date_natif(withr::local_tempdir())))
})
