# Mission 199 : FORDEAD et RECONFORT lisent le run le plus recent de la zone,
# toutes sources confondues, et etiquettent la source reellement lue.

raster_test <- function(v = 1) {
  r <- terra::rast(nrows = 4, ncols = 5, xmin = 0, xmax = 50, ymin = 0, ymax = 40,
                   crs = "EPSG:2154")
  terra::values(r) <- as.numeric(v)
  r
}
# Run FORDEAD (masque + bundle) d'une source dans un projet range par source.
run_fordead <- function(L, source, run, valeur) {
  md <- file.path(L, paste0("fordead_", source), "zone_1", paste0("model_", run))
  dir.create(md, recursive = TRUE)
  terra::writeRaster(raster_test(valeur), file.path(md, "first_anomaly.tif"))
  terra::writeRaster(raster_test(valeur),
                     file.path(dirname(md), paste0("dieback_mask_", run, ".tif")))
}

test_that("FORDEAD : un run Sen2Cor frais l'emporte sur un ancien run THEIA declare", {
  withr::local_options(nemeton.dossiers_par_source = TRUE)
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  base <- withr::local_tempdir()
  L <- file.path(base, "cache", "layers"); dir.create(L, recursive = TRUE)
  run_fordead(L, "theia", "20260101T100000", 1)
  run_fordead(L, "sen2cor", "20261201T100000", 2)
  file.create(file.path(L, ".migration_source_s2.json"))
  d <- file.path(L, "fordead")

  m <- read_fordead_dieback_mask(NULL, 1L, cache_dir = d, apply_zone_mask = FALSE,
                                 source_s2 = "theia")
  expect_identical(attr(m, "source_s2"), "sen2cor")
  expect_true(attr(m, "source_s2_repli"))
  expect_equal(unname(terra::values(m)[1, 1]), 2)

  ly <- read_fordead_layer(NULL, 1L, "first_anomaly", cache_dir = d,
                           apply_zone_mask = FALSE, source_s2 = "theia")
  expect_identical(attr(ly, "source_s2"), "sen2cor")
  expect_equal(unname(terra::values(ly)[1, 1]), 2)

  # run_id explicite : on lit ce run-la, meme plus ancien
  m1 <- read_fordead_dieback_mask(NULL, 1L, run_id = "20260101T100000", cache_dir = d,
                                  apply_zone_mask = FALSE, source_s2 = "theia")
  expect_identical(attr(m1, "source_s2"), "theia")
  expect_false(attr(m1, "source_s2_repli"))
})

test_that("FORDEAD : a egalite de run_id, la source declaree l'emporte", {
  withr::local_options(nemeton.dossiers_par_source = TRUE)
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  base <- withr::local_tempdir()
  L <- file.path(base, "cache", "layers"); dir.create(L, recursive = TRUE)
  run_fordead(L, "theia", "20261201T100000", 1)
  run_fordead(L, "sen2cor", "20261201T100000", 2)
  file.create(file.path(L, ".migration_source_s2.json"))
  d <- file.path(L, "fordead")
  m <- read_fordead_dieback_mask(NULL, 1L, cache_dir = d, apply_zone_mask = FALSE,
                                 source_s2 = "theia")
  expect_identical(attr(m, "source_s2"), "theia")
  expect_false(attr(m, "source_s2_repli"))
})

test_that(".s2_fraicheur : run_id du nom, sinon date de run_meta.json", {
  expect_equal(.s2_fraicheur("/x/dieback_mask_20261201T101500.tif"),
               as.POSIXct("2026-12-01 10:15:00", tz = "UTC"))
  d <- withr::local_tempdir()
  expect_true(is.na(.s2_fraicheur(d)))
  jsonlite::write_json(list(created_at = "2026-11-30T08:00:00Z"),
                       file.path(d, "run_meta.json"), auto_unbox = TRUE)
  expect_equal(.s2_fraicheur(d), as.POSIXct("2026-11-30 08:00:00", tz = "UTC"))
})

test_that("RECONFORT suit la meme regle : masque le plus recent, source reelle", {
  withr::local_options(nemeton.dossiers_par_source = TRUE)
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  cache <- withr::local_tempdir()
  dir.create(file.path(cache, "layers"))
  file.create(file.path(cache, "layers", ".migration_source_s2.json"))
  ecrire <- function(src, run, v) {
    f <- file.path(cache, paste0("reconfort_", src), "zone_3",
                   paste0("reconfort_mask_", run, ".tif"))
    dir.create(dirname(f), recursive = TRUE)
    terra::writeRaster(raster_test(v), f)
  }
  ecrire("theia", "20260101T100000", 1)
  ecrire("sen2cor", "20261201T100000", 2)
  m <- read_reconfort_alert_mask(NULL, 3, cache_dir = cache, apply_zone_mask = FALSE,
                                 source_s2 = "theia")
  expect_identical(attr(m, "source_s2"), "sen2cor")
  expect_true(attr(m, "source_s2_repli"))
  expect_equal(unname(terra::values(m)[1, 1]), 2)
  m1 <- read_reconfort_alert_mask(NULL, 3, run_id = "20260101T100000", cache_dir = cache,
                                  apply_zone_mask = FALSE, source_s2 = "theia")
  expect_identical(attr(m1, "source_s2"), "theia")
})
