# test-plan-calibration-lidar.R : plan_calibration_lidar() (mission 140).
# Rasters synthetiques, sans reseau. Lambert-93, coordonnees (x, y) en metres.

fabrique_cas <- function(crs = 2154) {
  skip_if_not_installed("terra")
  skip_if_not_installed("exactextractr")
  zone <- sf::st_sf(geometry = sf::st_sfc(sf::st_polygon(list(rbind(
    c(900000, 6500000), c(900600, 6500000), c(900600, 6500600),
    c(900000, 6500600), c(900000, 6500000)))), crs = crs))
  r <- terra::rast(xmin = 900000, xmax = 900600, ymin = 6500000, ymax = 6500600,
                   resolution = 10, crs = "EPSG:2154")
  # types : moitie ouest 1 (feuillus), moitie est 2 (resineux)
  types <- r
  terra::values(types) <- rep(rep(c(1L, 2L), each = 30), times = 60)
  levels(types) <- data.frame(id = 1:2, type = c("FEU", "RES"))
  # hauteur : moitie sud 10 m, moitie nord 20 m ; x = colonne, y = ligne
  haut <- r
  terra::values(haut) <- rep(c(20, 10), each = 30 * 60)
  hpot <- r
  terra::values(hpot) <- terra::xFromCell(hpot, seq_len(terra::ncell(hpot))) - 900000
  hpot <- hpot / 600 * 40
  list(zone = zone, types = types, haut = haut, hpot = hpot)
}

test_that("toutes les strates sont couvertes, l'effort est respecte", {
  x <- fabrique_cas()
  p <- plan_calibration_lidar(x$zone, x$types, x$haut, n_par_strate = 4, seed = 1)
  expect_s3_class(p, "sf")
  expect_equal(nrow(p), 16)
  expect_setequal(unique(p$type_peuplement), c("FEU", "RES"))
  expect_setequal(unique(p$classe_hauteur), c("<15", ">=15"))
  tab <- table(p$strate)
  expect_length(tab, 4)
  expect_true(all(tab == 4))
  expect_true(all(p$objet == "calibration_lidar"))
  expect_true(all(c("plot_id", "ip", "wgt") %in% names(p)))
  expect_false(anyDuplicated(p$plot_id) > 0)
  expect_true(all(is.na(p$h_pot_m)))
})

test_that("un point tombe dans la bonne strate (type a l'ouest/est, hauteur au sud/nord)", {
  x <- fabrique_cas()
  p <- plan_calibration_lidar(x$zone, x$types, x$haut, n_par_strate = 5, seed = 2)
  xy <- sf::st_coordinates(p)  # colonnes X (est), Y (nord), Lambert-93
  est <- xy[, "X"] >= 900300
  nord <- xy[, "Y"] >= 6500300
  expect_true(all((p$type_peuplement == "RES") == est))
  # la ligne 1 du raster est au nord : valeurs 20 m au nord, 10 m au sud
  expect_true(all((p$classe_hauteur == ">=15") == nord))
  expect_true(all(xy[, "X"] >= 900000 & xy[, "X"] <= 900600))
  expect_true(all(xy[, "Y"] >= 6500000 & xy[, "Y"] <= 6500600))
})

test_that("la graine rend le meme plan, et ne touche pas la graine de la session", {
  x <- fabrique_cas()
  a <- plan_calibration_lidar(x$zone, x$types, x$haut, n_par_strate = 3, seed = 7)
  set.seed(99); avant <- .Random.seed
  b <- plan_calibration_lidar(x$zone, x$types, x$haut, n_par_strate = 3, seed = 7)
  expect_identical(.Random.seed, avant)
  expect_equal(sf::st_coordinates(a), sf::st_coordinates(b))
  d <- plan_calibration_lidar(x$zone, x$types, x$haut, n_par_strate = 3, seed = 8)
  expect_false(isTRUE(all.equal(sf::st_coordinates(a), sf::st_coordinates(d))))
})

test_that("une strate trop petite est signalee par son nom, pas remplie", {
  x <- fabrique_cas()
  # types sans categories, puis un ilot de 3 x 3 pixels (30 m) de type 3 au sud-ouest
  types <- x$types
  levels(types) <- NULL
  idx <- terra::cellFromRowCol(types, rep(56:58, each = 3), rep(2:4, times = 3))
  types[idx] <- 3L
  expect_warning(
    p <- plan_calibration_lidar(x$zone, types, x$haut, n_par_strate = 6, seed = 3),
    "too small")
  bil <- attr(p, "strates")
  ilot <- bil[grepl("^3_", bil$strate), ]
  expect_equal(nrow(ilot), 1L)
  expect_lt(ilot$tirees, 6L)
  expect_equal(sum(p$type_peuplement == "3"), ilot$tirees)
})

test_that("strate absente de la zone : aucune placette n'y est inventee", {
  x <- fabrique_cas()
  haut <- x$haut
  terra::values(haut) <- 20  # une seule classe de hauteur
  p <- plan_calibration_lidar(x$zone, x$types, haut, n_par_strate = 3, seed = 1)
  expect_setequal(unique(p$classe_hauteur), ">=15")
  expect_equal(nrow(p), 6)
})

test_that("effort impossible : avertissement nomme la strate et les effectifs", {
  x <- fabrique_cas()
  expect_warning(
    p <- plan_calibration_lidar(x$zone, x$types, x$haut, n_par_strate = 500, seed = 1),
    "FEU_<15")
  expect_lt(nrow(p), 4 * 500)
  bil <- attr(p, "strates")
  expect_true(all(bil$tirees <= bil$candidats))
})

test_that("h_pot_m est lu au centre de la placette", {
  x <- fabrique_cas()
  p <- plan_calibration_lidar(x$zone, x$types, x$haut, n_par_strate = 4,
                              raster_h_pot = x$hpot, seed = 5)
  xy <- sf::st_coordinates(p)
  attendu <- (xy[, "X"] - 900000) / 600 * 40
  expect_false(anyNA(p$h_pot_m))
  expect_equal(p$h_pot_m, attendu, tolerance = 40 / 60 / 2 + 1e-6)
})

test_that("le CRS de la zone est garde, y compris une zone en WGS84", {
  x <- fabrique_cas()
  p <- plan_calibration_lidar(x$zone, x$types, x$haut, n_par_strate = 2, seed = 1)
  expect_equal(sf::st_crs(p), sf::st_crs(2154))
  zg <- sf::st_transform(x$zone, 4326)
  pg <- plan_calibration_lidar(zg, x$types, x$haut, n_par_strate = 2, seed = 1)
  expect_equal(sf::st_crs(pg), sf::st_crs(4326))
  # longitude puis latitude : un point de la zone tombe en France (pas en Somalie)
  xy <- sf::st_coordinates(pg)
  expect_true(all(xy[, "X"] > -5 & xy[, "X"] < 10 & xy[, "Y"] > 41 & xy[, "Y"] < 52))
})

test_that("classes de hauteur : bornes multiples et defauts provisoires signales", {
  x <- fabrique_cas()
  p <- plan_calibration_lidar(x$zone, x$types, x$haut, bornes_hauteur_m = c(5, 15),
                              n_par_strate = 2, seed = 1)
  expect_setequal(unique(p$classe_hauteur), c("5-15", ">=15"))
  expect_length(attr(p, "defauts_provisoires"), 0L)  # les deux sont donnes
  d <- plan_calibration_lidar(x$zone, x$types, x$haut, seed = 1)
  expect_setequal(attr(d, "defauts_provisoires"), c("bornes_hauteur_m", "n_par_strate"))
  expect_error(plan_calibration_lidar(x$zone, x$types, x$haut, bornes_hauteur_m = c(15, 5)),
               "increasing")
})

test_that("la sortie passe telle quelle a creer_projet_inventaire_video()", {
  skip_if_not_installed("RSQLite")
  skip_if_terra_write_broken()
  x <- fabrique_cas()
  p <- plan_calibration_lidar(x$zone, x$types, x$haut, n_par_strate = 2,
                              raster_h_pot = x$hpot, seed = 1)
  withr::with_tempdir({
    qgz <- suppressWarnings(suppressMessages(creer_projet_inventaire_video(
      p, avec_lidar = FALSE, output_dir = "s", objet = "calibration_lidar",
      h_pot_m = stats::setNames(p$h_pot_m, p$plot_id))))
    utils::unzip(qgz, exdir = "x")
    pl <- sf::st_read(file.path("x", "inventaire_video.gpkg"), layer = "placettes", quiet = TRUE)
    expect_equal(nrow(pl), nrow(p))
    expect_true(all(pl$objet == "calibration_lidar"))
    expect_equal(sort(pl$h_pot_m), sort(p$h_pot_m), tolerance = 1e-6)
  })
})
