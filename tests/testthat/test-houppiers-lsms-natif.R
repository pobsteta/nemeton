# test-houppiers-lsms-natif.R — spec 051 section 9 : LSMS sans OTB ni LiDAR.
# Noyau Rust et repli en R pur doivent rendre les MEMES etiquettes.

# Trois « couronnes » rondes et bruitees sur fond sombre, 3 bandes entieres.
.image_couronnes <- function(larg = 40L, haut = 30L) {
  withr::local_seed(42)
  x <- rep(seq_len(larg), haut)
  y <- rep(seq_len(haut), each = larg)
  v <- matrix(30, larg * haut, 3)
  centres <- rbind(c(9, 9), c(27, 10), c(18, 22))
  teintes <- rbind(c(180, 70, 80), c(120, 60, 110), c(210, 120, 60))
  for (k in 1:3) {
    d <- (x - centres[k, 1])^2 + (y - centres[k, 2])^2 <= 36
    v[d, ] <- rep(teintes[k, ], each = sum(d))
  }
  round(v + stats::rnorm(length(v), sd = 4))
}

.raster_couronnes <- function() {
  r <- terra::rast(nrows = 30, ncols = 40, nlyrs = 3, xmin = 700000,
                   xmax = 700008, ymin = 6600000, ymax = 6600006,
                   crs = "EPSG:2154")
  terra::values(r) <- .image_couronnes()
  r
}

test_that("the R engine finds the three crowns and the background", {
  l <- .lsms_etiquettes(.image_couronnes(), 40, 30, 3, 40, 20, "r")
  expect_equal(max(l), 4L)
  # Etiquettes 1..n dans l'ordre de lecture : le fond (coin haut gauche) est 1.
  expect_equal(l[1], 1L)
  centres <- l[c(8 * 40 + 9, 9 * 40 + 27, 21 * 40 + 18)]
  expect_equal(length(unique(c(1L, centres))), 4L)
  # Disque de rayon 6 : 113 pixels.
  expect_equal(tabulate(l)[centres], rep(113L, 3))
})

test_that("Rust and pure R return identical labels", {
  skip_if_not(.lsms_rust_disponible(), "crate Rust non compile")
  v <- .image_couronnes()
  v[c(1, 50, 611), ] <- NA           # pixels manquants, dont un coin
  v[700, 2] <- NA                    # une seule bande suffit
  for (p in list(c(5, 30, 20), c(3, 12, 1), c(4, 18, 6), c(2.5, 60, 200))) {
    a <- .lsms_etiquettes(v, 40, 30, p[1], p[2], p[3], "rust")
    b <- .lsms_etiquettes(v, 40, 30, p[1], p[2], p[3], "r")
    expect_identical(a, b, info = paste(p, collapse = "/"))
    expect_equal(which(a == 0L), c(1L, 50L, 611L, 700L))
  }
  # Bruit pur, une bande : beaucoup de petites regions a fusionner.
  w <- matrix(withr::with_seed(1, round(stats::runif(1200, 0, 100))), ncol = 1)
  expect_identical(.lsms_etiquettes(w, 40, 30, 3, 25, 15, "rust"),
                   .lsms_etiquettes(w, 40, 30, 3, 25, 15, "r"))
})

test_that("the number of Rust threads does not change the labels", {
  skip_if_not(.lsms_rust_disponible(), "crate Rust non compile")
  un <- withr::with_options(list(nemeton.lsms_fils = 1),
    .lsms_etiquettes(.image_couronnes(), 40, 30, 4, 18, 6, "rust"))
  trois <- withr::with_options(list(nemeton.lsms_fils = 3),
    .lsms_etiquettes(.image_couronnes(), 40, 30, 4, 18, 6, "rust"))
  expect_identical(un, trois)
})

test_that("no region stays under minsize", {
  w <- matrix(withr::with_seed(2, round(stats::runif(1200, 0, 100))), ncol = 1)
  l <- .lsms_etiquettes(w, 40, 30, 3, 25, 15, "r")
  expect_gte(min(tabulate(l)), 15)
  expect_gt(max(.lsms_etiquettes(w, 40, 30, 3, 25, 0, "r")), max(l))
})

# --- Tuilage (spec 051 section 10) ------------------------------------------

test_that("tiles give the labels of the whole image, whatever their size", {
  v <- .image_couronnes()
  v[c(1, 50, 611), ] <- NA
  moteurs <- c("r", if (.lsms_rust_disponible()) "rust")
  for (p in list(c(3, 40, 20), c(4, 18, 6), c(5, 30, 1))) {
    entier <- .lsms_etiquettes(v, 40, 30, p[1], p[2], p[3], "r", cote = 40)
    expect_gt(max(entier), 3)
    for (m in moteurs) for (d in list(c(15, 40), c(11, 2), c(7, 0))) {
      # Marges de 2 et 0 : les tuiles se relisent avec une marge plus large.
      t <- .lsms_etiquettes(v, 40, 30, p[1], p[2], p[3], m, cote = d[1], marge = d[2])
      expect_identical(t, entier, info = paste(m, paste(c(p, d), collapse = "/")))
    }
  }
})

test_that("a margin too short is reported, not silently truncated", {
  v <- .image_couronnes()
  geo <- c(0, 0, 21, 21, 0, 0, 21, 21, 20, 20, 40, 30)
  fen <- v[rep(0:20, each = 21) * 40 + rep(1:21, 21), ]
  for (m in c("r", if (.lsms_rust_disponible()) "rust")) {
    expect_true(.lsms_tuile(fen, geo, 4, 30, m)$sortie)
  }
})

test_that("the tile side does not change the polygons", {
  r <- .raster_couronnes()
  f <- function(tuile) {
    segment_houppiers(image = r, algorithme = "lsms", usage = "couvert",
                      moteur_lsms = "r",
                      lsms = list(spatialr = 3, ranger = 40, minsize = 20, tuile = tuile))
  }
  a <- f(2000)
  b <- f(13)
  expect_equal(a$surface_m2, b$surface_m2)
  expect_true(all(sf::st_equals(a, b, sparse = FALSE)[cbind(1:4, 1:4)]))
})

test_that("pixels outside the grown AOI are neither segmented nor budgeted", {
  r <- .raster_couronnes()
  aoi <- sf::st_as_sfc(sf::st_bbox(c(xmin = 700001, ymin = 6600003.5,
                                     xmax = 700002.4, ymax = 6600004.9),
                                   crs = sf::st_crs(2154)))
  out <- segment_houppiers(image = r, aoi = aoi, algorithme = "lsms",
                           usage = "couvert", moteur_lsms = "r", marge_m = 0.6,
                           lsms = list(spatialr = 3, ranger = 40, minsize = 5))
  expect_lt(sum(out$surface_m2), 8)
})

test_that("an all-missing image yields no label, and no polygon", {
  v <- matrix(NA_real_, 1200, 3)
  expect_equal(.lsms_etiquettes(v, 40, 30, 3, 20, 5, "r"), integer(1200))
  r <- .raster_couronnes()
  terra::values(r) <- NA_real_
  out <- segment_houppiers(image = r, algorithme = "lsms", usage = "couvert",
                           moteur_lsms = "r")
  expect_equal(nrow(out), 0L)
  expect_named(out, c("houppier_id", "surface_m2", "geometry"))
})

test_that("segment_houppiers() needs neither LiDAR, CHM nor OTB", {
  r <- .raster_couronnes()
  reglage <- list(spatialr = 3, ranger = 40, minsize = 20)
  local_mocked_bindings(.lsms_otb_dir = function() "")
  for (m in c("auto", "r")) {
    out <- segment_houppiers(image = r, algorithme = "lsms", usage = "couvert",
                             lsms = reglage, moteur_lsms = m)
    expect_s3_class(out, "sf")
    expect_equal(nrow(out), 4L)
    expect_false("h_max" %in% names(out))
    expect_equal(sf::st_crs(out)$epsg, 2154L)
    expect_true(all(sf::st_is_valid(out)))
    # Partition exacte de l'image : 8 x 6 m ; couronne : 113 px de 0,04 m2.
    expect_equal(sum(out$surface_m2), 48, tolerance = 1e-4)
    expect_equal(out$surface_m2[2:4], rep(113 * 0.04, 3), tolerance = 1e-4)
  }
})

test_that("with a CHM, martelage fills h_max from it", {
  r <- .raster_couronnes()
  chm <- terra::rast(r, nlyrs = 1)
  terra::values(chm) <- ifelse(terra::values(r)[, 1] > 90, 20, 0)
  out <- segment_houppiers(chm = chm, image = r, algorithme = "lsms",
                           lsms = list(spatialr = 3, ranger = 40, minsize = 20),
                           moteur_lsms = "r")
  expect_equal(out$h_max, rep(20, 3))   # le fond, a 0 m, est ecarte
})

test_that("the engine is chosen and refused explicitly", {
  local_mocked_bindings(.lsms_rust_disponible = function() FALSE,
                        .lsms_otb_dir = function() "")
  expect_equal(.lsms_moteur("auto"), "r")
  expect_error(.lsms_moteur("rust"), "not available")
  expect_error(.lsms_moteur("otb"), "OTB_DIR")
  local_mocked_bindings(.lsms_otb_dir = function() "/otb/factice")
  expect_equal(.lsms_moteur("auto"), "otb")
  local_mocked_bindings(.lsms_rust_disponible = function() TRUE)
  expect_equal(.lsms_moteur("auto"), "rust")
})

test_that("options(nemeton.rust = FALSE) forces the R fallback", {
  local_mocked_bindings(.lsms_otb_dir = function() "")
  withr::local_options(nemeton.rust = FALSE)
  expect_equal(.lsms_moteur("auto"), "r")
})

test_that("the budget guard applies to the native engines", {
  withr::local_options(nemeton.lsms_fils = 2)
  # 1 Mpx : mesure 21 s (Rust, 2 fils) ; l'estimation est un majorant.
  expect_gt(lsms_duree_estimee(1e6, moteur = "rust"), 21)
  expect_lt(lsms_duree_estimee(1e6, moteur = "rust"), 40)
  # 0,16 Mpx : mesure 244 s pour le repli R.
  expect_gt(lsms_duree_estimee(1.6e5, moteur = "r"), 244)
  for (m in c("rust", "r", "otb")) {
    expect_equal(lsms_duree_estimee(lsms_budget_pixels(600, moteur = m), moteur = m),
                 600, tolerance = 1e-6)
  }
  r <- .raster_couronnes()
  expect_error(segment_houppiers(image = r, algorithme = "lsms", budget_s = 0.1,
                                 usage = "couvert", moteur_lsms = "r"), "affords")
})

test_that("more than 8 bands is refused by name", {
  r <- terra::rast(nrows = 4, ncols = 4, nlyrs = 9, crs = "EPSG:2154",
                   xmin = 0, xmax = 4, ymin = 0, ymax = 4, vals = 1)
  expect_error(segment_houppiers(image = r, algorithme = "lsms",
                                 usage = "couvert", moteur_lsms = "r"), "1 to 8 bands")
})
