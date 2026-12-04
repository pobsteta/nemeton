# Spec 075, etape 1 : lecture native des bandes (comme ItemCollection.to_xarray / stackstac).
# Grille synthetique construite dans le test, sans Python ni dossier de reference.

fn_bande <- function(vals, nr, nc, res, x0 = 700000, y0 = 5100000, nodata = NULL, env = parent.frame()) {
  r <- terra::rast(nrows = nr, ncols = nc, xmin = x0, xmax = x0 + nc * res,
                   ymin = y0 - nr * res, ymax = y0, crs = "EPSG:32631")
  terra::values(r) <- vals
  f <- withr::local_tempfile(fileext = ".tif", .local_envir = env)
  if (is.null(nodata)) {
    terra::writeRaster(r, f, datatype = "INT2U")
  } else {
    terra::writeRaster(r, f, datatype = "INT2U", NAflag = nodata)
  }
  f
}

test_that("20 m -> 10 m : chaque cellule source est repetee 2 x 2 (plus proche voisin)", {
  f <- fn_bande(c(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12), nr = 3, nc = 4, res = 20)
  g <- .fordead_natif_grille(700000, 5100000, 10, 8, 6, crs = "EPSG:32631")
  m <- .fordead_natif_lire_bande(f, g)
  expect_equal(dim(m), c(6L, 8L))
  attendu <- matrix(c(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12), 3, byrow = TRUE)
  attendu <- attendu[rep(1:3, each = 2), rep(1:4, each = 2)]
  expect_identical(m, attendu)
  expect_type(m, "double")
})

test_that("accrochage de grille : fenetre decalee de 2 cellules 10 m = 1 cellule 20 m", {
  f <- fn_bande(1:12, nr = 3, nc = 4, res = 20)
  # grille 10 m rognee : demarre a la 2e colonne 20 m et a la 2e ligne 20 m, 4 x 4 px
  g <- .fordead_natif_grille(700020, 5100000 - 20, 10, 4, 4, crs = "EPSG:32631")
  m <- .fordead_natif_lire_bande(f, g)
  src <- matrix(1:12, 3, byrow = TRUE)
  expect_identical(m, src[c(2, 2, 3, 3), c(2, 2, 3, 3)] * 1)
})

test_that("meme resolution, lecture par blocs identique a une lecture d'un seul bloc", {
  v <- seq_len(10 * 7)
  f <- fn_bande(v, nr = 10, nc = 7, res = 10)
  g <- .fordead_natif_grille(700000, 5100000, 10, 7, 10, crs = "EPSG:32631")
  expect_identical(.fordead_natif_lire_bande(f, g, lignes_par_bloc = 3L),
                   .fordead_natif_lire_bande(f, g, lignes_par_bloc = 256L))
  expect_identical(.fordead_natif_lire_bande(f, g), matrix(v * 1, 10, 7, byrow = TRUE))
})

test_that("hors emprise de la source -> NA", {
  f <- fn_bande(1:4, nr = 2, nc = 2, res = 10)
  g <- .fordead_natif_grille(699990, 5100010, 10, 4, 4, crs = "EPSG:32631")
  m <- .fordead_natif_lire_bande(f, g)
  expect_true(all(is.na(m[1, ])) && all(is.na(m[, 1])) && all(is.na(m[4, ])) && all(is.na(m[, 4])))
  expect_identical(m[2:3, 2:3], matrix(c(1, 2, 3, 4) * 1, 2, byrow = TRUE))
})

test_that("nodata du fichier -> NA ; fichier sans balise : le 0 reste 0 (comme stackstac)", {
  f1 <- fn_bande(c(0, 5, 6, 7), nr = 2, nc = 2, res = 10, nodata = 0)
  f2 <- fn_bande(c(0, 5, 6, 7), nr = 2, nc = 2, res = 10)
  g <- .fordead_natif_grille(700000, 5100000, 10, 2, 2, crs = "EPSG:32631")
  expect_true(is.na(.fordead_natif_lire_bande(f1, g)[1, 1]))
  expect_identical(.fordead_natif_lire_bande(f2, g)[1, 1], 0)
})

test_that("decalage BOA : -1000 des la baseline 04.00 (comparaison de chaines), sinon 0", {
  expect_identical(.fordead_natif_decalage_boa(c("02.12", "03.00", "04.00", "05.00", "04.01")),
                   c(0, 0, -1000, -1000, -1000))
  expect_identical(.fordead_natif_decalage_boa(c(NA, "")), c(0, 0))
  f <- fn_bande(c(1500, 2000, 3000, 1000), nr = 2, nc = 2, res = 10)
  g <- .fordead_natif_grille(700000, 5100000, 10, 2, 2, crs = "EPSG:32631")
  m <- .fordead_natif_lire_bande(f, g, decalage = .fordead_natif_decalage_boa("04.00"))
  expect_identical(m, matrix(c(500, 1000, 2000, 0), 2, byrow = TRUE))
  # le decalage fait basculer le masque B02 > 700 de fordead
  expect_false(all((m > 700) == (matrix(c(1500, 2000, 3000, 1000), 2, byrow = TRUE) > 700)))
})

test_that("une date a la fois, ordre chronologique, 6 bandes par defaut", {
  d <- withr::local_tempdir()
  g <- .fordead_natif_grille(700000, 5100000, 10, 2, 2, crs = "EPSG:32631")
  for (id in c("sc_b", "sc_a")) {
    dir.create(file.path(d, id))
    for (b in c("B02", "B04", "B05", "B8A", "B11", "B12")) {
      r <- terra::rast(nrows = 2, ncols = 2, xmin = 700000, xmax = 700020, ymin = 5099980,
                       ymax = 5100000, crs = "EPSG:32631")
      terra::values(r) <- 1500
      terra::writeRaster(r, file.path(d, id, paste0(b, ".tif")), datatype = "INT2U")
    }
  }
  sc <- data.frame(id = c("sc_b", "sc_a"), date = c("2019-02-01", "2019-01-01"),
                   baseline = c("04.00", "02.12"), stringsAsFactors = FALSE)
  res <- .fordead_natif_lire_pile(d, sc, g, function(s, bandes) {
    list(date = s$date, noms = names(bandes), v = bandes$B02[1, 1])
  })
  expect_equal(vapply(res, `[[`, "", "date"), c("2019-01-01", "2019-02-01"))
  expect_equal(res[[1]]$noms, c("B02", "B04", "B05", "B8A", "B11", "B12"))
  expect_equal(vapply(res, `[[`, 0, "v"), c(1500, 500))
})

test_that("CRS different de la grille : erreur explicite", {
  f <- fn_bande(1:4, nr = 2, nc = 2, res = 10)
  g <- .fordead_natif_grille(700000, 5100000, 10, 2, 2, crs = "EPSG:2154")
  expect_error(.fordead_natif_lire_bande(f, g), "CRS")
})

# --- grille d'arrivee calculee comme fordead : snapped_bounds + clip_box + clip ------------------
fn_boite <- function(xmin, ymin, xmax, ymax) {
  sf::st_as_sfc(sf::st_bbox(c(xmin = xmin, ymin = ymin, xmax = xmax, ymax = ymax),
                            crs = sf::st_crs("EPSG:32631")))
}
fn_bornes <- c(xmin = 700003, ymin = 5099997, xmax = 700123, ymax = 5100107)

test_that("snapped_bounds : emprise arrondie vers l'exterieur au multiple de la resolution", {
  # a la main : x 700003 -> 700000, 700123 -> 700130 ; y 5099997 -> 5099990, 5100107 -> 5100110
  g <- .fordead_natif_grille_zone(fn_bornes, res = 10, crs = "EPSG:32631")
  expect_equal(c(g$x0, g$y0, g$nx, g$ny), c(700000, 5100110, 13, 12))
})

test_that("clip_box : fenetre [floor(debut), ceil(fin)) quand la boite tombe au milieu d'un pixel", {
  # bbox x 700033..700078 -> colonnes 3 a 7 (floor 3,3 ; ceil 7,8 = 8) ; y 5100012..5100057 ->
  # lignes 5 a 9 (floor 5,3 ; ceil 9,8 = 10) : 5 x 5 px, origine (700030 ; 5100060)
  g <- .fordead_natif_grille_zone(fn_bornes, res = 10, bbox = c(700033, 5100012, 700078, 5100057))
  expect_equal(c(g$x0, g$y0, g$nx, g$ny), c(700030, 5100060, 5, 5))
})

test_that("clip(geometry) : seules les cellules dont le centre est dans la geometrie restent", {
  # bbox -> colonnes 3 a 6 (700030..700070), lignes 6 a 9 (5100050..5100010) ; centres x 35 45 55 65,
  # y 45 35 25 15 ; geometrie x 700038..700068, y 5100017..5100047 : reste x 45 55 65 et y 45 35 25
  g <- .fordead_natif_grille_zone(fn_bornes, res = 10, geometrie = fn_boite(700038, 5100017, 700068, 5100047),
                                  crs = "EPSG:32631")
  expect_equal(c(g$x0, g$y0, g$nx, g$ny), c(700040, 5100050, 3, 3))
})

test_that("zone hors des sources : erreur explicite", {
  expect_error(.fordead_natif_grille_zone(fn_bornes, res = 10, bbox = c(710000, 5110000, 710100, 5110100)),
               "Aucune donnee")
})

test_that("piege 4 : COG 20 m decale d'un demi-pixel (10 m) puis de 5 m, lu sur la grille 10 m", {
  # source 20 m, origine x = 700010 (decalee de 10 m = un demi-pixel 20 m) : la grille 10 m s'accroche sur
  # 700010 ; cellules cibles de centres 15 25 35 45 -> colonnes source 1 1 2 2
  f <- fn_bande(c(1, 2), nr = 1, nc = 2, res = 20, x0 = 700010)
  g <- .fordead_natif_grille_zone(.fordead_natif_bornes_sources(f), res = 10, crs = "EPSG:32631")
  expect_equal(c(g$x0, g$nx, g$ny), c(700010, 4, 2))
  expect_identical(.fordead_natif_lire_bande(f, g)[1, ], c(1, 1, 2, 2))
  # origine x = 700005 : grille arrondie a 700000, 5 colonnes ; centres 05 15 25 35 45 ->
  # (c - 700005) / 20 = 0 0,5 1 1,5 2 -> colonnes 1 1 2 2 puis hors source (NA)
  f2 <- fn_bande(c(1, 2), nr = 1, nc = 2, res = 20, x0 = 700005)
  g2 <- .fordead_natif_grille_zone(.fordead_natif_bornes_sources(f2), res = 10, crs = "EPSG:32631")
  expect_equal(c(g2$x0, g2$nx), c(700000, 5))
  expect_identical(.fordead_natif_lire_bande(f2, g2)[1, ], c(1, 1, 2, 2, NA))
})

test_that("decalage BOA : comparaison numerique, independante de la locale", {
  expect_identical(.fordead_natif_decalage_boa(c("10.00", "9.99", "abc")), c(-1000, -1000, 0))
})
