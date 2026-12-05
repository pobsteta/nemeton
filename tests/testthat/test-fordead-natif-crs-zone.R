# Mission 162 (spec 075) : CRS de la grille native. Si toutes les scenes ont le meme CRS, la grille
# prend ce CRS (aucune reprojection) ; si les CRS sont melanges, fuseau UTM nord du centre de la zone.
# Donnees synthetiques, aucune base, aucun Python.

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
  expect_identical(.fordead_natif_crs_zone(zone_en(25, -30)), "EPSG:32635")      # hemisphere sud : nord (non traite)
  expect_identical(.fordead_natif_crs_zone(zone_en(-179.99, 0, 1e-4)), "EPSG:32601")
  expect_identical(.fordead_natif_crs_zone(zone_en(179.99, 0, 1e-4)), "EPSG:32660")
})

test_that("crs_zone : zone sans CRS -> EPSG:4326 suppose", {
  skip_if_not_installed("sf")
  poly <- function(x0, y0) sf::st_sfc(sf::st_polygon(list(rbind(
    c(x0, y0), c(x0 + 0.1, y0), c(x0 + 0.1, y0 + 0.1), c(x0, y0 + 0.1), c(x0, y0)))))
  z <- poly(6.5, 46)
  expect_true(is.na(sf::st_crs(z)))
  expect_identical(.fordead_natif_crs_zone(z), "EPSG:32632")
  expect_identical(.fordead_natif_crs_zone(poly(5, 46)), "EPSG:32631")
})

test_that("crs_zone : centre de l'emprise, quel que soit le CRS de la zone", {
  skip_if_not_installed("sf")
  z <- sf::st_as_sfc(sf::st_bbox(c(xmin = 5.95, xmax = 5.97, ymin = 46.4, ymax = 46.42),
                                 crs = sf::st_crs(4326)))
  expect_identical(.fordead_natif_crs_zone(z), "EPSG:32631")
  expect_identical(.fordead_natif_crs_zone(sf::st_transform(z, 2154)), "EPSG:32631")
  expect_identical(.fordead_natif_crs_zone(sf::st_sf(geometry = z)), "EPSG:32631")
  a <- sf::st_as_sfc(sf::st_bbox(c(xmin = 5.9, xmax = 6.2, ymin = 46, ymax = 46.1), crs = sf::st_crs(4326)))
  b <- sf::st_as_sfc(sf::st_bbox(c(xmin = 5.8, xmax = 6.1, ymin = 46, ymax = 46.1), crs = sf::st_crs(4326)))
  expect_identical(.fordead_natif_crs_zone(a), "EPSG:32632")
  expect_identical(.fordead_natif_crs_zone(b), "EPSG:32631")
})

# Zone du Jura de l'essai : centre a 6,08 E (fuseau 32 par le centre), scenes en T31TGM (32631).
jura_xy <- function() {
  p <- sf::st_transform(sf::st_sfc(sf::st_point(c(6.08, 46.4)), crs = 4326), 32631)
  unname(sf::st_coordinates(p)[1, ])
}

# Cache de 20 dates, bandes 10 m sur la zone du Jura (32631) ; les dates d'indice `en32` sont
# reecrites en EPSG:32632 (meme zone, autre fuseau).
faire_cache_crs <- function(en32 = integer(0)) {
  cache <- tempfile("natif-cache-"); dir.create(cache)
  dates <- c(seq(as.Date("2017-03-01"), by = "50 days", length.out = 14),
             as.Date("2019-03-01") + 20 * (0:5))
  ids <- sprintf("S2A_MSIL2A_%s_N0300_R008_T31TGM_%sT120000", format(dates, "%Y%m%dT104021"),
                 format(dates, "%Y%m%d"))
  nx <- 12L; ny <- 9L; xy <- jura_xy(); x0 <- round(xy[1], -1); y0 <- round(xy[2], -1)
  for (k in seq_along(dates)) {
    d <- file.path(cache, .s2_safe_scene_id(ids[k])); dir.create(d)
    for (b in FORDEAD_BANDS) {
      r <- terra::rast(nrows = ny, ncols = nx, xmin = x0, xmax = x0 + 10 * nx,
                       ymin = y0, ymax = y0 + 10 * ny, crs = "EPSG:32631")
      v <- switch(b, B02 = 300, B04 = 400, B05 = 400, B8A = 3000, B11 = 1800, B12 = 1500)
      terra::values(r) <- as.vector(t(matrix(v + (seq_len(ny) %o% rep(1, nx)) * 2 + k, ny, nx)))
      if (k %in% en32) r <- terra::project(r, "EPSG:32632", method = "near")
      terra::writeRaster(r, file.path(d, paste0(b, ".tif")), datatype = "INT2U", overwrite = TRUE)
    }
  }
  list(cache = cache, dates = dates, ids = ids, x0 = x0, y0 = y0, nx = nx, ny = ny)
}

aoi_crs <- function(fx) {
  sf::st_sf(geometry = sf::st_as_sfc(sf::st_bbox(c(xmin = fx$x0 + 10, ymin = fx$y0 + 10,
    xmax = fx$x0 + 10 * (fx$nx - 1), ymax = fx$y0 + 10 * (fx$ny - 1)), crs = sf::st_crs(32631))))
}

items_de <- function(fx) {
  .fordead_natif_scenes(data.frame(scene_id = fx$ids, obs_date = fx$dates), fx$cache)
}
chemins_de <- function(items) {
  unlist(lapply(items, function(s) s$band_paths[.FORDEAD_NATIF_BANDES]), use.names = FALSE)
}
code_crs <- function(it) terra::crs(terra::rast(it$band_paths[[1]]), describe = TRUE)$code
champs <- c("x0", "y0", "res", "nx", "ny")

test_that("(i) Jura : centre a l'est de 6 E, scenes toutes en 32631 -> 32631, grille de l'ancien comportement", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  fx <- faire_cache_crs(); aoi <- aoi_crs(fx); items <- items_de(fx)
  expect_identical(.fordead_natif_crs_zone(aoi), "EPSG:32632")   # le centre dirait 32632...
  r <- .fordead_natif_executer(items, aoi, tempfile("natif-out-"), as.Date("2018-12-31"))
  expect_true(terra::same.crs(r$grille$crs, "EPSG:32631"))          # ... les scenes l'emportent
  # ancien comportement (mission 160) : CRS de la premiere scene, aucune reprojection
  tous <- chemins_de(items)
  crs_ancien <- terra::crs(terra::rast(tous[1L]))
  geo <- sf::st_transform(sf::st_transform(sf::st_union(sf::st_geometry(aoi)), 4326), sf::st_crs(crs_ancien))
  g_ancien <- .fordead_natif_grille_zone(.fordead_natif_bornes_sources(tous, crs_ancien), res = 10,
                                         geometrie = geo, crs = crs_ancien)
  expect_equal(unlist(r$grille[champs]), unlist(g_ancien[champs]))
  expect_identical(r$grille$masque, g_ancien$masque)
  expect_false(.fordead_natif_crs_grille(tous, aoi)$melange)
})

test_that("(ii) scenes melangees : fuseau UTM du centre de la zone", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  fx <- faire_cache_crs(en32 = 2L); aoi <- aoi_crs(fx); items <- items_de(fx)
  g <- .fordead_natif_crs_grille(chemins_de(items), aoi)
  expect_true(g$melange)
  expect_identical(g$crs, "EPSG:32632")
  r <- .fordead_natif_executer(items, aoi, tempfile("natif-out-"), as.Date("2018-12-31"))
  expect_true(terra::same.crs(r$grille$crs, "EPSG:32632"))
})

test_that("(iii) deux periodes a scenes melangees, premiere scene de fuseau different : meme grille", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  fxA <- faire_cache_crs(en32 = 1:2)    # periode A : premiere scene en 32632
  fxB <- faire_cache_crs(en32 = 3:4)    # periode B : premiere scene en 32631, melange quand meme
  aoi <- aoi_crs(fxA)
  iA <- items_de(fxA); iB <- items_de(fxB)
  expect_identical(code_crs(iA[[1]]), "32632"); expect_identical(code_crs(iB[[1]]), "32631")
  rA <- .fordead_natif_executer(iA, aoi, tempfile("natif-A-"), as.Date("2018-12-31"))
  rB <- .fordead_natif_executer(iB, aoi, tempfile("natif-B-"), as.Date("2018-12-31"))
  expect_true(terra::same.crs(rA$grille$crs, rB$grille$crs))
  expect_equal(unlist(rA$grille[champs]), unlist(rB$grille[champs]))
})

test_that("limite : une scene de l'autre fuseau dans une periode change la grille de la zone", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  fx0 <- faire_cache_crs(); fx1 <- faire_cache_crs(en32 = 3L); aoi <- aoi_crs(fx0)
  expect_true(terra::same.crs(.fordead_natif_crs_grille(chemins_de(items_de(fx0)), aoi)$crs, "EPSG:32631"))
  expect_identical(.fordead_natif_crs_grille(chemins_de(items_de(fx1)), aoi)$crs, "EPSG:32632")
})
