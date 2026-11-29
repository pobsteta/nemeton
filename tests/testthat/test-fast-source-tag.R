# Source Sentinel-2 gravee dans les rasters FAST (tag GeoTIFF `source_s2`).
# Constat 2026-11-29 : l'app appelait compute_fast_alert_mask() sans source,
# ni le COG continu ni le masque 0-4 ne disaient s'ils venaient de Sen2Cor ou
# de THEIA.

.cont_factice <- function() {
  terra::rast(nrows = 3, ncols = 3, xmin = 0, xmax = 30, ymin = 0, ymax = 30,
              crs = "EPSG:2154", vals = c(0, 1, 2, 3, 5, 8, 13, 21, 34))
}

test_that("compute_fast_alert_mask transmet source_s2 et grave le tag du masque", {
  skip_if_terra_write_broken()
  vu <- new.env()
  local_mocked_bindings(read_fast_alert_raster = function(..., source_s2 = NULL) {
    vu$source <- source_s2
    .cont_factice()
  })
  td <- withr::local_tempdir()
  appel <- function(src) compute_fast_alert_mask(
    NULL, 1L, index = "NDVI", date_from = "2025-01-01", date_to = "2025-12-31",
    cache_dir = file.path(td, "sentinel2_theia"), mask_cache_dir = td,
    source_s2 = src)

  p_theia <- appel("theia")
  expect_identical(vu$source, "theia")
  expect_identical(nemeton:::.fast_tag_source(terra::rast(p_theia)), "theia")
  m <- read_fast_alert_mask(NULL, 1L, cache_dir = td, apply_zone_mask = FALSE)
  expect_identical(attr(m, "source_s2"), "theia")

  # Memes valeurs, autre source : un autre fichier, chacun avec son tag.
  p_s2c <- appel("sen2cor")
  expect_false(identical(p_theia, p_s2c))
  expect_identical(nemeton:::.fast_tag_source(terra::rast(p_s2c)), "sen2cor")
  expect_identical(nemeton:::.fast_tag_source(terra::rast(p_theia)), "theia")
})

test_that("sans source_s2 : nom de masque inchange, aucun tag, aucun attribut", {
  skip_if_terra_write_broken()
  local_mocked_bindings(read_fast_alert_raster = function(...) .cont_factice())
  td <- withr::local_tempdir()
  p <- compute_fast_alert_mask(
    NULL, 1L, index = "NDVI", date_from = "2025-01-01", date_to = "2025-12-31",
    cache_dir = file.path(td, "sentinel2"), mask_cache_dir = td)
  # Le nom est celui d'avant (hash sans la source).
  m <- terra::as.int(terra::rast(p)); names(m) <- "fast_alert_class"
  expect_identical(basename(p),
                   nemeton:::.fast_alert_mask_filename(m, "NDVI", "count"))
  expect_null(nemeton:::.fast_tag_source(terra::rast(p)))
  expect_null(attr(read_fast_alert_mask(NULL, 1L, cache_dir = td,
                                        apply_zone_mask = FALSE), "source_s2"))
  # Le nom avec source differe du nom sans source.
  expect_false(identical(
    nemeton:::.fast_alert_mask_filename(m, "NDVI", "count"),
    nemeton:::.fast_alert_mask_filename(m, "NDVI", "count", source_s2 = "theia")))
})

test_that(".fast_tag_source ne rend que sen2cor ou theia", {
  skip_if_not_installed("terra")
  r <- .cont_factice()
  expect_null(nemeton:::.fast_tag_source(r))
  terra::metags(r) <- c(source_s2 = "theia")
  expect_identical(nemeton:::.fast_tag_source(r), "theia")
  terra::metags(r) <- c(source_s2 = "autre")
  expect_null(nemeton:::.fast_tag_source(r))
})

test_that("un COG continu en cache sans tag est retague quand la source est donnee", {
  skip_if_terra_write_broken()
  skip_if_not_installed("terra")
  base <- withr::local_tempdir()
  cache <- file.path(base, "sentinel2")
  theia <- paste0(cache, "_theia")
  dir.create(cache); dir.create(theia)
  d <- file.path(theia, "SENTINEL2A_20250530-104749-373_L2A_T31TFM_C")
  dir.create(d)
  for (b in c("B04", "B08")) {
    r <- terra::rast(nrows = 10, ncols = 10, xmin = 0, xmax = 100, ymin = 0,
                     ymax = 100, crs = "EPSG:32631",
                     vals = rep(if (b == "B04") 0.6 else 0.1, 100))
    terra::writeRaster(r, file.path(d, paste0(b, ".tif")), overwrite = TRUE)
  }
  rcache <- withr::local_tempdir()
  con <- structure(list(), class = c("FakeConn", "DBIConnection"))
  args <- list(con, 1L, index = "NDVI", date_from = "2025-05-01",
               date_to = "2025-06-01", mode = "count", apply_zone_mask = FALSE,
               result_cache_dir = rcache)
  # Premier appel comme l'app avant correctif : le dossier THEIA, sans source.
  suppressMessages(do.call(read_fast_alert_raster, c(args, cache_dir = theia)))
  cog <- list.files(file.path(rcache, "zone_1"), pattern = "^fast_NDVI_",
                    full.names = TRUE)
  expect_length(cog, 1L)
  expect_null(nemeton:::.fast_tag_source(terra::rast(cog)))
  # Meme calcul avec la source : cache-hit, meme fichier, tag grave.
  r2 <- suppressWarnings(suppressMessages(do.call(read_fast_alert_raster,
    c(args, cache_dir = cache, source_s2 = "theia"))))
  expect_true(isTRUE(attr(r2, "cached")))
  expect_identical(list.files(file.path(rcache, "zone_1"), pattern = "^fast_NDVI_",
                              full.names = TRUE), cog)
  expect_identical(nemeton:::.fast_tag_source(terra::rast(cog)), "theia")
  expect_equal(max(terra::values(terra::rast(cog)), na.rm = TRUE), 1)
})
