# inst/scripts/points_sous_houppiers.R : enchaînement complet sur une placette
# synthétique, sans réseau.

charger_script <- function() {
  f <- system.file("scripts", "points_sous_houppiers.R", package = "nemeton")
  if (!nzchar(f)) f <- test_path("..", "..", "inst", "scripts", "points_sous_houppiers.R")
  e <- new.env()
  sys.source(f, envir = e)
  e
}

test_that("les arguments sont vérifiés avant tout calcul", {
  s <- charger_script()
  expect_error(s$lire_arguments(character()), "mnh-lidar est obligatoire")
  expect_error(s$lire_arguments(c("--inconnu", "1")), "Argument inconnu")
  expect_error(s$lire_arguments(c("--n")), "Valeur manquante")
})

test_that("le script interroge la couche IGN declaree dans FR.json", {
  s <- charger_script()
  d <- get_layer_service("lidar_copc", "FR")
  expect_identical(s$COUCHE_IGN, d$typename)
  expect_identical(s$WFS_IGN, d$url)
})

test_that("le script extrait les points sous les paires et retrouve le décalage", {
  skip_if_not_installed("lidR")
  s <- charger_script()
  withr::local_seed(1)
  dossier <- withr::local_tempdir()
  f <- function(x) file.path(dossier, x)

  # 100 cônes de 3 m de rayon, hauteurs différentes, sur 100 m x 100 m
  arbres <- expand.grid(x = 700005 + 10 * 0:9, y = 6600005 + 10 * 0:9)
  arbres$x <- arbres$x + stats::runif(100, -1.5, 1.5)
  arbres$y <- arbres$y + stats::runif(100, -1.5, 1.5)
  arbres$h <- stats::runif(100, 12, 20)
  hauteur <- function(x, y) {
    z <- numeric(length(x))
    for (i in seq_len(nrow(arbres))) {
      d <- sqrt((x - arbres$x[i])^2 + (y - arbres$y[i])^2)
      z <- pmax(z, ifelse(d < 4, arbres$h[i] * (1 - d / 8), 0))
    }
    z
  }
  r <- terra::rast(xmin = 699980, xmax = 700120, ymin = 6599980, ymax = 6600120,
                   resolution = 0.5, crs = "EPSG:2154")
  xy <- terra::xyFromCell(r, seq_len(terra::ncell(r)))
  terra::writeRaster(terra::setValues(r, hauteur(xy[, 1], xy[, 2])), f("lidar.tif"))
  # Modèle prédit : le même, décalé de 2 m vers l'est
  terra::writeRaster(terra::setValues(r, hauteur(xy[, 1] - 2, xy[, 2])), f("predit.tif"))
  ugf <- sf::st_sf(nom = "A", geometry = sf::st_as_sfc(sf::st_bbox(
    c(xmin = 700000, ymin = 6600000, xmax = 700100, ymax = 6600100),
    crs = sf::st_crs(2154))))
  sf::st_write(ugf, f("ugf.gpkg"), quiet = TRUE)

  # Nuage : sol à 300 m partout, un point sur les cônes là où il y a un arbre
  n <- 60000
  x <- round(stats::runif(n, 699985, 700115), 2)
  y <- round(stats::runif(n, 6599985, 6600115), 2)
  h <- hauteur(x, y)
  sol <- h == 0 | stats::runif(n) < 0.3
  dir.create(f("nuage"))
  las <- suppressMessages(suppressWarnings(lidR::LAS(data.frame(
    X = x, Y = y, Z = round(300 + ifelse(sol, 0, h), 2), Intensity = 1L,
    ReturnNumber = 1L, NumberOfReturns = 1L,
    Classification = ifelse(sol, 2L, 5L)), crs = sf::st_crs(2154), check = FALSE)))
  suppressWarnings(lidR::writeLAS(las, f("nuage/dalle.laz")))

  tab <- suppressWarnings(suppressMessages(s$principal(c(
    "--mnh-lidar", f("lidar.tif"), "--mnh-predit", f("predit.tif"),
    "--ugf", f("ugf.gpkg"), "--champ-ugf", "nom", "--nuage", f("nuage"),
    "--hors-ligne", "--sortie", f("sortie"), "--n", "6"))))

  expect_equal(nrow(tab), 6L)
  expect_equal(unique(tab$decalage_est_m), -2)
  expect_equal(unique(tab$decalage_nord_m), 0)
  expect_gt(min(tab$recouvrement_iou), 0.7)
  # Hauteurs lues au-dessus du sol, pas en altitude
  expect_lt(max(tab$hauteur_max_points_m_lidar), 21)
  expect_gt(min(tab$hauteur_max_points_m_lidar), 8)
  expect_true(all(file.exists(f(file.path("sortie", c(
    "houppiers.csv", "points_lidar.laz", "points_opencanopy.laz",
    "houppiers_3d.html", "houppiers_3d.png"))))))
  # Plus de 7 retours : le format LAS 1.2 les refuse, le LiDAR HD en a
  d <- data.frame(X = 700000.5, Y = 6600000.5, Z = 310, Intensity = 1L,
                  ReturnNumber = 9L, NumberOfReturns = 9L, Classification = 5L,
                  paire = 1L, h = 10, houppier_lidar = 3L)
  suppressMessages(s$ecrire_laz(d, f("retours.laz"), sf::st_crs(2154)))
  l <- lidR::readLAS(f("retours.laz"))
  expect_equal(l@data$ReturnNumber, 9L)
  expect_equal(sf::st_crs(l)$epsg, 2154L)

  l <- lidR::readLAS(f("sortie/points_lidar.laz"))
  expect_equal(lidR::npoints(l), sum(tab$points_lidar))
  expect_true(all(c("paire", "hauteur_sol", "houppier_lidar") %in% names(l@data)))

  # Reprendre les paires d'une exécution donne les mêmes paires
  bis <- suppressWarnings(suppressMessages(s$principal(c(
    "--mnh-lidar", f("lidar.tif"), "--mnh-predit", f("predit.tif"),
    "--ugf", f("ugf.gpkg"), "--nuage", f("nuage"), "--hors-ligne",
    "--sortie", f("bis"), "--paires", f("sortie/houppiers.csv")))))
  expect_equal(bis$houppier_id_lidar, tab$houppier_id_lidar)
  expect_equal(bis$points_opencanopy, tab$points_opencanopy)
})
