# Date d'acquisition lue dans l'identifiant de scene (.s2_scene_date).
# Incident 2026-11-29 : FAST sur THEIA, « No cached NDVI scene » alors que
# `sentinel2_theia/` portait 226 scenes, parce que la date etait lue sur le
# seul 3e champ `_` (qui vaut `L2A` chez THEIA).

THEIA_SID <- "SENTINEL2A_20170403-104749-373_L2A_T31TFN_C"

test_that(".s2_scene_date lit les noms sen2cor, ESA et THEIA", {
  ids <- c(
    "S2A_MSIL2A_20170314T104011_R008_T31TFN_20210712T220257",        # Planetary
    "S2B_MSIL2A_20230705T103629_N0509_R008_T31TFN_20230705T134512",  # ESA / CDSE
    THEIA_SID,                                                       # THEIA (MAJA)
    "SENTINEL2C_20260705-104752-221_L2A_T31TFN_C_V4-0",              # THEIA, suffixe
    "S2A_MSIL2A_20250115T103041_R108_T31TFM_x"                       # fixtures
  )
  expect_equal(nemeton:::.s2_scene_date(ids),
               as.Date(c("2017-03-14", "2023-07-05", "2017-04-03",
                         "2026-07-05", "2025-01-15")))
})

test_that(".s2_scene_date ne prend jamais la date de traitement, et rend NA sans date", {
  # sen2cor : le 3e champ gagne sur le dernier (traitement 2021).
  expect_equal(nemeton:::.s2_scene_date(
    "S2A_MSIL2A_20170314T104011_R008_T31TFN_20210712T220257"),
    as.Date("2017-03-14"))
  # Pas de date, ou une date impossible : NA, jamais d'erreur.
  out <- nemeton:::.s2_scene_date(c("SENTINEL2A_X", "scene", NA, "a_b_20251399T0"))
  expect_true(all(is.na(out)))
  expect_s3_class(out, "Date")
  expect_length(nemeton:::.s2_scene_date(character()), 0L)
})

test_that(".enumerate_cache_scenes et .icd_scenes_cache retiennent les scenes THEIA", {
  cache <- withr::local_tempdir()
  for (sid in c(THEIA_SID, "SENTINEL2B_20260620-104751-323_L2A_T31TFN_C")) {
    d <- file.path(cache, sid); dir.create(d)
    for (b in nemeton:::.ICD_BANDES) file.create(file.path(d, paste0(b, ".tif")))
  }
  x <- nemeton:::.enumerate_cache_scenes(cache, "NDVI",
                                         as.Date("2017-01-01"), as.Date("2026-11-29"))
  expect_equal(nrow(x), 2L)
  expect_equal(x$obs_date, as.Date(c("2017-04-03", "2026-06-20")))
  # la fenetre de dates filtre toujours
  x2 <- nemeton:::.enumerate_cache_scenes(cache, "NDVI",
                                          as.Date("2020-01-01"), as.Date("2026-11-29"))
  expect_equal(nrow(x2), 1L)
  y <- nemeton:::.icd_scenes_cache(cache, as.Date("2017-01-01"), as.Date("2026-11-29"))
  expect_equal(nrow(y), 2L)
})

test_that("read_fast_alert_raster calcule sur un cache THEIA nomme comme THEIA", {
  skip_if_terra_write_broken()
  skip_if_not_installed("terra")
  base <- withr::local_tempdir()
  cache <- file.path(base, "sentinel2")
  theia <- paste0(cache, "_theia")
  dir.create(cache); dir.create(theia)
  # Une scene au vrai format THEIA, B04/B08 en alerte (NDVI < 0).
  d <- file.path(theia, "SENTINEL2A_20250530-104749-373_L2A_T31TFM_C")
  dir.create(d)
  for (b in c("B04", "B08")) {
    r <- terra::rast(nrows = 10, ncols = 10, xmin = 0, xmax = 100, ymin = 0,
                     ymax = 100, crs = "EPSG:32631",
                     vals = rep(if (b == "B04") 0.6 else 0.1, 100))
    terra::writeRaster(r, file.path(d, paste0(b, ".tif")), overwrite = TRUE)
  }
  con <- structure(list(), class = c("FakeConn", "DBIConnection"))
  r <- suppressWarnings(suppressMessages(read_fast_alert_raster(
    con, 1L, index = "NDVI", date_from = "2025-05-01", date_to = "2025-06-01",
    mode = "count", cache_dir = cache, apply_zone_mask = FALSE,
    result_cache_dir = withr::local_tempdir(), source_s2 = "theia")))
  expect_s4_class(r, "SpatRaster")
  expect_identical(attr(r, "source_s2"), "theia")
  expect_equal(max(terra::values(r), na.rm = TRUE), 1)   # 1 date en alerte
})
