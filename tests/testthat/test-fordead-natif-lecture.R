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

test_that("CRS different de la grille : plus d'erreur, la bande est reprojetee (mission 160)", {
  f <- fn_bande(1:4, nr = 2, nc = 2, res = 10)
  g <- .fordead_natif_grille(700000, 5100000, 10, 2, 2, crs = "EPSG:2154")
  expect_no_error(m <- .fordead_natif_lire_bande(f, g))
  expect_equal(dim(m), c(2L, 2L))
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

# ---- Reprojection native (mission 160) : bande dans un autre fuseau UTM que la grille cible ----
# Reference : stackstac (`stack(epsg = 32631, resolution = 10, bounds = <grille>, snap_bounds = FALSE,
# xy_coords = "center", rescale = FALSE)`, plus proche voisin) sur la meme bande 32632, calculee UNE FOIS
# (mission 160) puis ecrite en dur : pas de Python en CI. Ecart mesure : 0.
# NB : stackstac refuse seul des items de CRS differents sans `epsg=` (prepare.py:195-202) ; la
# reference fixe donc epsg = CRS du premier item, la regle du natif.
fn_zone_deux_fuseaux <- function(env = parent.frame()) {
  pt <- terra::project(cbind(5.95, 46.5), from = "EPSG:4326", to = "EPSG:32631")
  x0 <- floor(pt[1] / 10) * 10; y0 <- floor(pt[2] / 10) * 10
  e <- terra::ext(terra::project(terra::as.polygons(terra::ext(x0, x0 + 120, y0 - 120, y0),
                                                    crs = "EPSG:32631"), "EPSG:32632"))
  bx0 <- floor(e$xmin / 10) * 10 - 20; by1 <- ceiling(e$ymax / 10) * 10 + 20
  nxb <- ceiling((e$xmax - bx0) / 10) + 2; nyb <- ceiling((by1 - e$ymin) / 10) + 2
  b <- terra::rast(nrows = nyb, ncols = nxb, xmin = bx0, xmax = bx0 + nxb * 10,
                   ymin = by1 - nyb * 10, ymax = by1, crs = "EPSG:32632",
                   vals = 100 + (seq_len(nxb * nyb) * 37) %% 4900)
  f <- withr::local_tempfile(fileext = ".tif", .local_envir = env)
  terra::writeRaster(b, f, datatype = "INT2U", NAflag = 0)
  # variante qui ne couvre qu'une partie de la grille (bords -> NA)
  b2 <- terra::crop(b, terra::ext(bx0 + 60, bx0 + nxb * 10, by1 - nyb * 10, by1 - 50))
  f2 <- withr::local_tempfile(fileext = ".tif", .local_envir = env)
  terra::writeRaster(b2, f2, datatype = "INT2U", NAflag = 0)
  list(x0 = x0, y0 = y0, f = f, f2 = f2,
       grille = .fordead_natif_grille(x0, y0, 10, 12, 12, crs = "EPSG:32631"))
}

test_that("reprojection native : bande 32632 sur grille 32631 = stackstac (plus proche voisin), ecart 0", {
  skip_if_not_installed("terra")
  z <- fn_zone_deux_fuseaux()
  attendu <- matrix(c(
    2135,2172,2209,2246,2283,2320,2357,2394,2431,3097,3134,3171,2764,2801,2838,2875,2912,2949,2986,3023,3060,3726,3763,3800,3393,3430,3467,3504,3541,3578,3615,3652,3689,4355,4392,4429,4022,4059,4096,4133,4170,4207,4244,4281,4318,4984,121,158,4651,4688,4725,4762,4799,4836,4873,4910,4947,713,750,787,380,417,454,491,528,528,565,602,639,1305,1342,1379,972,1009,1046,1083,1120,1157,1194,1231,1268,1934,1971,2008,1601,1638,1675,1712,1749,1786,1823,1860,1897,2563,2600,2637,2230,2267,2304,2341,2378,2415,2452,2489,2526,2563,3229,3266,2859,2896,2933,2970,3007,3044,3081,3118,3155,3192,3858,3895,3488,3525,3562,3599,3636,3673,3710,3747,3784,3821,4487,4524,4117,4154,4191,4228,4265,4302,4339,4376,4413,4450,216,253
  ), 12, 12, byrow = TRUE)
  expect_identical(.fordead_natif_lire_bande(z$f, z$grille), attendu)
  # decalage applique apres la reprojection, comme pour une bande dans le CRS de la grille
  expect_identical(.fordead_natif_lire_bande(z$f, z$grille, decalage = -1000), attendu - 1000)
  # blocs de lignes : meme resultat quelle que soit la taille de bloc
  expect_identical(.fordead_natif_lire_bande(z$f, z$grille, lignes_par_bloc = 5L), attendu)
})

test_that("reprojection native : source partielle -> NA aux bords comme stackstac, masque applique", {
  skip_if_not_installed("terra")
  z <- fn_zone_deux_fuseaux()
  attendu <- matrix(c(
    NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,NA,3726,3763,3800,NA,NA,NA,3504,3541,3578,3615,3652,3689,4355,4392,4429,NA,NA,NA,4133,4170,4207,4244,4281,4318,4984,121,158,NA,NA,NA,4762,4799,4836,4873,4910,4947,713,750,787,NA,NA,NA,491,528,528,565,602,639,1305,1342,1379,NA,NA,NA,NA,1120,1157,1194,1231,1268,1934,1971,2008,NA,NA,NA,NA,1749,1786,1823,1860,1897,2563,2600,2637,NA,NA,NA,NA,2378,2415,2452,2489,2526,2563,3229,3266,NA,NA,NA,NA,3007,3044,3081,3118,3155,3192,3858,3895,NA,NA,NA,NA,3636,3673,3710,3747,3784,3821,4487,4524,NA,NA,NA,NA,4265,4302,4339,4376,4413,4450,216,253
  ), 12, 12, byrow = TRUE)
  m <- .fordead_natif_lire_bande(z$f2, z$grille)
  expect_equal(m, attendu)
  expect_equal(sum(is.na(m)), 57L)
  g <- z$grille; g$masque <- matrix(FALSE, 12, 12); g$masque[3:4, 3:4] <- TRUE
  expect_equal(sum(!is.na(.fordead_natif_lire_bande(z$f, g))), 4L)
})

test_that("bornes des sources : l'emprise d'un autre CRS est reprojetee par ses 4 coins (stackstac)", {
  skip_if_not_installed("terra")
  z <- fn_zone_deux_fuseaux()
  r <- terra::rast(z$f)
  b <- .fordead_natif_bornes_sources(z$f, crs = "EPSG:32631")
  coins <- terra::project(cbind(c(rep(terra::xmin(r), 2), rep(terra::xmax(r), 2)),
                                c(terra::ymax(r), terra::ymin(r), terra::ymin(r), terra::ymax(r))),
                          from = "EPSG:32632", to = "EPSG:32631")
  expect_equal(unname(b[c("xmin", "ymin", "xmax", "ymax")]),
               c(min(coins[, 1]), min(coins[, 2]), max(coins[, 1]), max(coins[, 2])))
  # sans CRS demande : emprise brute
  expect_equal(unname(.fordead_natif_bornes_sources(z$f)[c("xmin", "xmax")]),
               c(terra::xmin(r), terra::xmax(r)))
})
