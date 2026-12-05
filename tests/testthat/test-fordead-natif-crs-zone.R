# Mission 162 (spec 075) : le CRS de la grille native est fixe par la zone (fuseau UTM nord de son
# centre), plus par la premiere scene. Donnees synthetiques, aucune base, aucun Python.

zone_en <- function(lon, lat = 46, demi = 0.001) {
  sf::st_as_sfc(sf::st_bbox(c(xmin = lon - demi, xmax = lon + demi, ymin = lat - demi, ymax = lat + demi),
                            crs = sf::st_crs(4326)))
}

test_that("crs_zone : 5,99 E -> 31, 6,01 E -> 32, zones hors France, bornes du globe", {
  skip_if_not_installed("sf")
  expect_identical(.fordead_natif_crs_zone(zone_en(5.99)), "EPSG:32631")
  expect_identical(.fordead_natif_crs_zone(zone_en(6.01)), "EPSG:32632")
  expect_identical(.fordead_natif_crs_zone(zone_en(-73.5, 45.5)), "EPSG:32618")  # Quebec
  expect_identical(.fordead_natif_crs_zone(zone_en(139.7, 35.7)), "EPSG:32654")  # Japon
  expect_identical(.fordead_natif_crs_zone(zone_en(25, -30)), "EPSG:32635")      # hemisphere sud : nord quand meme
  expect_identical(.fordead_natif_crs_zone(zone_en(-179.99, 0, 1e-4)), "EPSG:32601")
  expect_identical(.fordead_natif_crs_zone(zone_en(179.99, 0, 1e-4)), "EPSG:32660")
})

test_that("crs_zone : centre de l'emprise, quel que soit le CRS de la zone", {
  skip_if_not_installed("sf")
  z <- sf::st_as_sfc(sf::st_bbox(c(xmin = 5.95, xmax = 5.97, ymin = 46.4, ymax = 46.42),
                                 crs = sf::st_crs(4326)))
  expect_identical(.fordead_natif_crs_zone(z), "EPSG:32631")
  expect_identical(.fordead_natif_crs_zone(sf::st_transform(z, 2154)), "EPSG:32631")
  expect_identical(.fordead_natif_crs_zone(sf::st_sf(geometry = z)), "EPSG:32631")
  # boite a cheval sur 6 E : le centre decide
  a <- sf::st_as_sfc(sf::st_bbox(c(xmin = 5.9, xmax = 6.2, ymin = 46, ymax = 46.1), crs = sf::st_crs(4326)))
  b <- sf::st_as_sfc(sf::st_bbox(c(xmin = 5.8, xmax = 6.1, ymin = 46, ymax = 46.1), crs = sf::st_crs(4326)))
  expect_identical(.fordead_natif_crs_zone(a), "EPSG:32632")
  expect_identical(.fordead_natif_crs_zone(b), "EPSG:32631")
})

# Cache de 20 dates, bandes UTM 31N 10 m ; les `n32` premieres dates sont reecrites en EPSG:32632.
faire_cache_crs <- function(n32 = 0L) {
  cache <- tempfile("natif-cache-"); dir.create(cache)
  dates <- c(seq(as.Date("2017-03-01"), by = "50 days", length.out = 14),
             as.Date("2019-03-01") + 20 * (0:5))
  ids <- sprintf("S2A_MSIL2A_%s_N0300_R008_T31TGM_%sT120000", format(dates, "%Y%m%dT104021"),
                 format(dates, "%Y%m%d"))
  nx <- 12L; ny <- 9L
  for (k in seq_along(dates)) {
    d <- file.path(cache, .s2_safe_scene_id(ids[k])); dir.create(d)
    for (b in FORDEAD_BANDS) {
      r <- terra::rast(nrows = ny, ncols = nx, xmin = 500000, xmax = 500000 + 10 * nx,
                       ymin = 5100000, ymax = 5100000 + 10 * ny, crs = "EPSG:32631")
      v <- switch(b, B02 = 300, B04 = 400, B05 = 400, B8A = 3000, B11 = 1800, B12 = 1500)
      terra::values(r) <- as.vector(t(matrix(v + (seq_len(ny) %o% rep(1, nx)) * 2 + k, ny, nx)))
      f <- file.path(d, paste0(b, ".tif"))
      if (k <= n32) r <- terra::project(r, "EPSG:32632", method = "near")
      terra::writeRaster(r, f, datatype = "INT2U", overwrite = TRUE)
    }
  }
  list(cache = cache, dates = dates, ids = ids)
}

aoi_crs <- function(nx = 12L, ny = 9L) {
  sf::st_sf(geometry = sf::st_as_sfc(sf::st_bbox(c(xmin = 500010, ymin = 5100010,
    xmax = 500000 + 10 * (nx - 1), ymax = 5100000 + 10 * (ny - 1)), crs = sf::st_crs(32631))))
}

test_that("meme zone, deux periodes dont la premiere scene change de fuseau : meme grille", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  fx <- faire_cache_crs(n32 = 2L); aoi <- aoi_crs()
  items <- .fordead_natif_scenes(data.frame(scene_id = fx$ids, obs_date = fx$dates), fx$cache)
  code <- function(it) terra::crs(terra::rast(it$band_paths[[1]]), describe = TRUE)$code
  expect_identical(code(items[[1]]), "32632")   # periode A : premiere scene en 32632
  expect_identical(code(items[[3]]), "32631")   # periode B : premiere scene en 32631
  rA <- .fordead_natif_executer(items, aoi, tempfile("natif-A-"), as.Date("2018-12-31"))
  rB <- .fordead_natif_executer(items[-(1:2)], aoi, tempfile("natif-B-"), as.Date("2018-12-31"))
  expect_true(terra::same.crs(rA$grille$crs, rB$grille$crs))
  expect_true(terra::same.crs(rA$grille$crs, "EPSG:32631"))
  expect_equal(unlist(rA$grille[c("x0", "y0", "res", "nx", "ny")]),
               unlist(rB$grille[c("x0", "y0", "res", "nx", "ny")]))
})

test_that("zone d'un seul fuseau, centre dans ce fuseau : meme CRS que la premiere scene (aucun changement)", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  fx <- faire_cache_crs(0L); aoi <- aoi_crs()
  items <- .fordead_natif_scenes(data.frame(scene_id = fx$ids, obs_date = fx$dates), fx$cache)
  crs_scene <- terra::crs(terra::rast(items[[1]]$band_paths[[1]]))
  expect_true(terra::same.crs(crs_scene, .fordead_natif_crs_zone(aoi)))
  r <- .fordead_natif_executer(items, aoi, tempfile("natif-out-"), as.Date("2018-12-31"))
  expect_true(terra::same.crs(r$grille$crs, crs_scene))
  expect_equal(c(r$grille$nx, r$grille$ny), c(10L, 7L))   # emprise de l'AOI, comme avant
})

test_that("zone d'un fuseau mais centre dans l'autre : toutes les scenes sont reprojetees", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  # scenes en 31T, mais AOI a cheval sur 6 E avec son centre a 6,05 E (fuseau 32)
  p <- sf::st_as_sfc(sf::st_bbox(c(xmin = 5.99, xmax = 6.11, ymin = 46.0, ymax = 46.001),
                                 crs = sf::st_crs(4326)))
  expect_identical(.fordead_natif_crs_zone(p), "EPSG:32632")
  # la lecture d'une bande 31T sur une grille 32632 passe par la reprojection native (mission 160)
  fx <- faire_cache_crs(0L)
  f <- list.files(file.path(fx$cache, .s2_safe_scene_id(fx$ids[1])), "\\.tif$", full.names = TRUE)[1]
  g <- .fordead_natif_grille(x0 = 1000, y0 = 5100000, res = 10, nx = 2, ny = 2, crs = "EPSG:32632")
  expect_no_error(.fordead_natif_lire_bande(f, g))
})
