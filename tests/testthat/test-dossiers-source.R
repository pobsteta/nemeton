# Mission 108 : dossiers par source (migration, RECONFORT, FAST, resultat existant).
# Sans reseau, sans IOTA2 : tout est fabrique dans des dossiers temporaires.

ecrire_json <- function(x, f) {
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(x, auto_unbox = TRUE), f)
}
touch <- function(...) {
  f <- file.path(...)
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  writeLines("x", f)
  f
}
nouveau_projet <- function(env = parent.frame()) {
  base <- withr::local_tempdir(.local_envir = env)
  L <- file.path(base, "cache", "layers")
  dir.create(L, recursive = TRUE)
  L
}

test_that(".s2_dossier_frere suit le suffixe de cache_dir", {
  expect_identical(.s2_dossier_frere("/p/layers/sentinel2_theia", "fast_raster"),
                   "/p/layers/fast_raster_theia")
  expect_identical(.s2_dossier_frere("/p/layers/sentinel2_sen2cor/", "fast"),
                   "/p/layers/fast_sen2cor")
  expect_identical(.s2_dossier_frere("/p/layers/sentinel2", "fast"), "/p/layers/fast")
})

test_that(".reconfort_racine : frere de `reconfort`, sinon sous cache_dir", {
  expect_identical(.reconfort_racine("/p/layers/reconfort", "theia"),
                   "/p/layers/reconfort_theia")
  expect_identical(.reconfort_racine("/p/cache", "sen2cor"),
                   "/p/cache/reconfort_sen2cor")
})

test_that("migration : sans suffixe -> _sen2cor, bandes comprises ; rien n'est supprime", {
  L <- nouveau_projet()
  b <- touch(L, "sentinel2", "S2A_x", "B04.tif")
  touch(L, "fordead", "zone_1", "dieback_mask_a.tif")
  j <- s2_migrer_dossiers_source(L)
  expect_true(all(j$action == "renomme"))
  expect_true(file.exists(file.path(L, "sentinel2_sen2cor", "S2A_x", "B04.tif")))
  expect_true(file.exists(file.path(L, "fordead_sen2cor", "zone_1", "dieback_mask_a.tif")))
  expect_false(dir.exists(file.path(L, "sentinel2")))
  expect_true(file.exists(file.path(L, ".migration_source_s2.json")))
})

test_that("migration : la source lue dans les resultats prime (FORDEAD _theia -> _sen2cor, ICD)", {
  L <- nouveau_projet()
  touch(L, "fordead_theia", "zone_1", "dieback_mask_a.tif")
  ecrire_json(list(source_s2 = "sen2cor"),
              file.path(L, "fordead_theia", "zone_1", "model_1", "run_meta.json"))
  touch(L, "fordead_theia", "zone_2", "dieback_mask_b.tif")   # source illisible -> theia
  touch(L, "icd", "zone_3", "essence.tif")
  ecrire_json(list(source_s2 = "theia"), file.path(L, "icd", "zone_3", "meta.json"))
  j <- s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(L, "fordead_sen2cor", "zone_1", "dieback_mask_a.tif")))
  expect_true(file.exists(file.path(L, "fordead_theia", "zone_2", "dieback_mask_b.tif")))
  expect_true(file.exists(file.path(L, "icd_theia", "zone_3", "essence.tif")))
  expect_false(dir.exists(file.path(L, "icd")))
  expect_true(all(c("source", "action", "de", "vers", "dossier", "detail") %in% names(j)))
})

test_that("migration : `_theia` sans rien a lire reste `_theia`", {
  L <- nouveau_projet()
  touch(L, "sentinel2_theia", "S", "B04.tif")
  touch(L, "icd_theia", "zone_1", "essence.tif")
  j <- s2_migrer_dossiers_source(L)
  expect_true(all(j$action == "conforme"))
  expect_true(dir.exists(file.path(L, "icd_theia")))
})

test_that("migration FAST : source_fast, sinon sen2cor", {
  L <- nouveau_projet()
  touch(L, "fast_raster", "zone_1", "fast_NDVI.tif")
  touch(L, "fast", "zone_1", "fast_alert_a.tif")
  s2_migrer_dossiers_source(L, source_fast = "theia")
  expect_true(file.exists(file.path(L, "fast_raster_theia", "zone_1", "fast_NDVI.tif")))
  expect_true(file.exists(file.path(L, "fast_theia", "zone_1", "fast_alert_a.tif")))
  L2 <- nouveau_projet()
  touch(L2, "fast", "zone_1", "fast_alert_a.tif")
  s2_migrer_dossiers_source(L2)
  expect_true(dir.exists(file.path(L2, "fast_sen2cor", "zone_1")))
  expect_error(s2_migrer_dossiers_source(L2, source_fast = "x"),
               class = "nemeton_s2_source_invalide")
})

test_that("migration RECONFORT : sans source -> reconfort_theia ; acquisition sen2cor -> reconfort_sen2cor", {
  L <- nouveau_projet()
  touch(L, "reconfort", "zone_4", "reconfort_mask_a.tif")
  touch(L, "reconfort", "reconfort", "sharkrf", "m.rds")
  s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(L, "reconfort_theia", "zone_4", "reconfort_mask_a.tif")))
  expect_true(file.exists(file.path(L, "reconfort_theia", "reconfort", "sharkrf", "m.rds")))

  L2 <- nouveau_projet()
  touch(L2, "reconfort", "zone_4", "reconfort_mask_a.tif")
  ecrire_json(list(run_id = "a", s2_year = 2024, acquisition = "sen2cor"),
              file.path(L2, "reconfort", "reconfort", "run_z4_S22024", "results",
                        "iota2_results_classif_labels-z4-S2_2024", "final", "run_meta.json"))
  s2_migrer_dossiers_source(L2)
  expect_true(file.exists(file.path(L2, "reconfort_sen2cor", "zone_4", "reconfort_mask_a.tif")))
})

test_that("migration : zones de sources differentes -> chacune dans son dossier", {
  L <- nouveau_projet()
  touch(L, "icd", "zone_1", "essence.tif")
  touch(L, "icd", "zone_2", "essence.tif")
  ecrire_json(list(source_s2 = "theia"), file.path(L, "icd", "zone_2", "meta.json"))
  s2_migrer_dossiers_source(L)
  expect_true(dir.exists(file.path(L, "icd_sen2cor", "zone_1")))
  expect_true(dir.exists(file.path(L, "icd_theia", "zone_2")))
})

test_that("migration RECONFORT : copies de <cache>/zone_<id> sous reconfort_<source>", {
  L <- nouveau_projet()
  touch(dirname(L), "zone_9", "reconfort_mask_a.tif")
  s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(dirname(L), "reconfort_theia", "zone_9", "reconfort_mask_a.tif")))
})

test_that("migration : conflit -> fusion sans collision, collision signalee, ancien laisse", {
  L <- nouveau_projet()
  touch(L, "fordead", "zone_1", "ancien.tif")
  touch(L, "fordead", "zone_2", "ancien.tif")
  touch(L, "fordead_sen2cor", "zone_2", "nouveau.tif")
  j <- s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(L, "fordead_sen2cor", "zone_1", "ancien.tif")))
  expect_true("conflit" %in% j$action)
  expect_true(file.exists(file.path(L, "fordead", "zone_2", "ancien.tif")))
  expect_true(file.exists(file.path(L, "fordead_sen2cor", "zone_2", "nouveau.tif")))
})

test_that("migration : second appel sans effet, refaire = TRUE la rejoue", {
  L <- nouveau_projet()
  touch(L, "sentinel2", "S", "B04.tif")
  s2_migrer_dossiers_source(L)
  avant <- sort(list.files(L, recursive = TRUE, all.files = TRUE))
  j2 <- s2_migrer_dossiers_source(L)
  expect_equal(nrow(j2), 0L)
  expect_true(attr(j2, "deja_fait"))
  expect_identical(sort(list.files(L, recursive = TRUE, all.files = TRUE)), avant)
  dir.create(file.path(L, "icd", "zone_1"), recursive = TRUE)
  touch(L, "icd", "zone_1", "essence.tif")
  expect_equal(nrow(s2_migrer_dossiers_source(L)), 0L)
  expect_gt(nrow(s2_migrer_dossiers_source(L, refaire = TRUE)), 0L)
  expect_error(s2_migrer_dossiers_source(file.path(L, "absent")))
})

test_that("reconfort_resultat_existant : dernier run, filtre annee et source, repli ancien", {
  cache <- withr::local_tempdir()
  expect_null(reconfort_resultat_existant(cache, 7, 2024))
  expect_null(reconfort_resultat_existant(file.path(cache, "absent"), 7, 2024))
  ecrire_json(list(run_id = "20261101T100000", zone_id = 7, s2_year = 2024,
                   source_s2 = "theia"),
              file.path(cache, "reconfort_theia", "zone_7", "reconfort_run_20261101T100000.json"))
  ecrire_json(list(run_id = "20261120T100000", zone_id = 7, s2_year = 2024,
                   source_s2 = "sen2cor"),
              file.path(cache, "reconfort_sen2cor", "zone_7", "reconfort_run_20261120T100000.json"))
  ecrire_json(list(run_id = "20261125T100000", zone_id = 7, s2_year = 2023,
                   source_s2 = "theia"),
              file.path(cache, "reconfort_theia", "zone_7", "reconfort_run_20261125T100000.json"))
  r <- reconfort_resultat_existant(cache, 7, 2024)
  expect_identical(r$run_id, "20261120T100000")
  expect_identical(r$source, "sen2cor")
  expect_s3_class(r$date, "POSIXct")
  expect_identical(reconfort_resultat_existant(cache, 7, 2024, "theia")$run_id, "20261101T100000")
  expect_null(reconfort_resultat_existant(cache, 8, 2024))
  expect_null(reconfort_resultat_existant(cache, 7, 2022))
  expect_error(reconfort_resultat_existant(cache, 7, 2024, "x"),
               class = "nemeton_s2_source_invalide")
  # run_meta.json historique, sans source : theia
  ecrire_json(list(run_id = "20261001T100000", s2_year = 2025, zone_id = 7),
              file.path(cache, "reconfort", "run_z7_S22025", "results",
                        "iota2_results_classif_labels-z7-S2_2025", "final", "run_meta.json"))
  r2 <- reconfort_resultat_existant(cache, 7, 2025)
  expect_identical(r2$source, "theia")
})

test_that("reconfort_cache_manifest lit reconfort_<source>/zone_<id>, avec l'ancien emplacement en repli", {
  cache <- withr::local_tempdir()
  touch(cache, "zone_5", "reconfort_mask_20260101T000000.tif")        # ancien
  m_old <- reconfort_cache_manifest(cache, 5)
  expect_equal(nrow(m_old), 1L)
  touch(cache, "reconfort_sen2cor", "zone_5", "reconfort_mask_20261101T000000.tif")
  m_new <- reconfort_cache_manifest(cache, 5, source_s2 = "sen2cor")
  expect_match(m_new$path, "reconfort_sen2cor", fixed = TRUE)
  # source sans dossier : repli sur l'ancien
  m_th <- reconfort_cache_manifest(cache, 5, source_s2 = "theia")
  expect_match(m_th$path, "zone_5/reconfort_mask_20260101", fixed = TRUE)
  expect_error(reconfort_cache_manifest(cache, 5, source_s2 = "x"),
               class = "nemeton_s2_source_invalide")
})

test_that("read_reconfort_alert_mask lit le dossier de la source", {
  skip_if_not_installed("terra")
  cache <- withr::local_tempdir()
  f <- file.path(cache, "reconfort_theia", "zone_3", "reconfort_mask_a.tif")
  dir.create(dirname(f), recursive = TRUE)
  terra::writeRaster(terra::rast(nrows = 2, ncols = 2, vals = 1:4), f)
  expect_s4_class(read_reconfort_alert_mask(NULL, 3, cache_dir = cache,
                                            apply_zone_mask = FALSE), "SpatRaster")
  expect_null(read_reconfort_alert_mask(NULL, 3, cache_dir = cache, source_s2 = "sen2cor",
                                        apply_zone_mask = FALSE))
})

test_that("migration FAST : le tag source_s2 du COG prime sur source_fast", {
  skip_if_not_installed("terra")
  L <- nouveau_projet()
  f <- file.path(L, "fast_raster", "zone_1", "fast_NDVI.tif")
  dir.create(dirname(f), recursive = TRUE)
  r <- terra::rast(nrows = 2, ncols = 2, vals = 1:4)
  terra::metags(r) <- c(source_s2 = "theia")
  terra::writeRaster(r, f)
  s2_migrer_dossiers_source(L, source_fast = "sen2cor")
  expect_true(file.exists(file.path(L, "fast_raster_theia", "zone_1", "fast_NDVI.tif")))
})
