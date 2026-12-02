# Missions 144 : A6 (pouvoir tampon thermique) et B6 (refuge microclimatique).
# Rasters synthetiques, sans reseau. Coordonnees : EPSG:2154, x puis y, metres.

# Raster de pente construit a la main : `lp` est une matrice nrow x ncol de
# log(pente) (ligne 1 = nord). Pas de couche `classe` : elle est derivee du
# seuil du jeu de coefficients (0,069).
.pente_main <- function(lp, cote = 10) {
  r <- terra::rast(nrows = nrow(lp), ncols = ncol(lp), xmin = 0,
                   xmax = cote * ncol(lp), ymin = 0, ymax = cote * nrow(lp),
                   crs = "EPSG:2154")
  terra::values(r) <- as.vector(t(lp))
  names(r) <- "log_pente"
  r
}

.rect <- function(x0, y0, x1, y1) {
  sf::st_polygon(list(rbind(c(x0, y0), c(x1, y0), c(x1, y1), c(x0, y1), c(x0, y0))))
}
.unites <- function(...) {
  sf::st_sf(id = seq_along(list(...)), geometry = sf::st_sfc(..., crs = 2154))
}

test_that("A6 : log(pente) moyen et parts de surface calcules a la main", {
  # 4 x 4 cellules de 10 m. Moitie gauche (x 0-20) : -0.2 (plus frais).
  # Moitie droite (x 20-40) : colonne 3 a 0 (couple), colonne 4 a 0.2 (plus chaud).
  lp <- matrix(rep(c(-0.2, -0.2, 0, 0.2), 4), 4, 4, byrow = TRUE)
  u <- .unites(.rect(0, 0, 20, 40), .rect(20, 0, 40, 40))
  res <- indicateur_a6_pouvoir_tampon(u, pente = .pente_main(lp))
  expect_equal(res$A6, c(-0.2, 0.1))
  expect_equal(res$a6_part_plus_frais, c(1, 0))
  expect_equal(res$a6_part_couple, c(0, 0.5))
  expect_equal(res$a6_part_plus_chaud, c(0, 0.5))
  expect_equal(res$a6_status, c("calculated", "calculated"))
  expect_equal(res$a6_part_plus_frais + res$a6_part_couple + res$a6_part_plus_chaud, c(1, 1))
})

test_that("A6 : bornes de classe incluses dans couple, comme microclimat_pente()", {
  lp <- matrix(c(-0.069, 0.069, -0.0691, 0.0691), 2, 2)
  u <- .unites(.rect(0, 0, 20, 20))
  res <- indicateur_a6_pouvoir_tampon(u, pente = .pente_main(lp))
  expect_equal(c(res$a6_part_plus_frais, res$a6_part_couple, res$a6_part_plus_chaud),
               c(0.25, 0.5, 0.25))
})

test_that("A6 : sens decroissant, une unite plus fraiche a un meilleur score", {
  lp <- matrix(rep(c(-0.2, -0.2, 0, 0.2), 4), 4, 4, byrow = TRUE)
  u <- .unites(.rect(0, 0, 20, 40), .rect(20, 0, 40, 40))
  res <- indicateur_a6_pouvoir_tampon(u, pente = .pente_main(lp))
  sc <- normalize_indicator("indicateur_a6_pouvoir_tampon", res$A6)
  expect_gt(sc[1], sc[2])
  # plage observee -0.38 -> 100, +0.36 -> 0 ; hors plage ecrete
  expect_equal(normalize_indicator("A6", c(-0.38, 0.36, -1, 1)), c(100, 0, 100, 0))
  expect_equal(normalize_indicator("A6", -0.2), (0.36 + 0.2) / 0.74 * 100)
})

test_that("A6 : depuis les metriques, valeur de la fiche (30 m, 5, 0.85 -> -0.247)", {
  r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0, ymax = 20,
                   crs = "EPSG:2154")
  m <- c(r, r, r)
  names(m) <- c("Hmax", "PAI", "VCI")
  terra::values(m) <- cbind(rep(30, 4), rep(5, 4), rep(0.85, 4))
  u <- .unites(.rect(0, 0, 20, 20))
  res <- indicateur_a6_pouvoir_tampon(u, pente = m)
  expect_equal(res$A6, -0.247, tolerance = 0.002)
  expect_equal(res$a6_part_plus_frais, 1)
})

test_that("A6 et B6 : un point de la foret tombe au bon endroit (CRS different)", {
  # Unite donnee en WGS84 (x = longitude, y = latitude) : une unite en France
  # doit retrouver les cellules du raster en Lambert-93.
  lp <- matrix(-0.2, 2, 2)
  r <- terra::rast(nrows = 2, ncols = 2, xmin = 650000, xmax = 650020,
                   ymin = 6860000, ymax = 6860020, crs = "EPSG:2154")
  terra::values(r) <- as.vector(t(lp)); names(r) <- "log_pente"
  centre <- sf::st_sfc(sf::st_point(c(650010, 6860010)), crs = 2154)
  ll <- sf::st_transform(centre, 4326)
  xy <- sf::st_coordinates(ll)
  expect_true(xy[1] > -5 && xy[1] < 10 && xy[2] > 41 && xy[2] < 52)  # en France
  u <- sf::st_sf(id = 1, geometry = sf::st_buffer(sf::st_transform(centre, 2154), 8))
  u <- sf::st_transform(u, 4326)
  expect_equal(indicateur_a6_pouvoir_tampon(u, pente = r)$A6, -0.2)
  expect_equal(indicateur_b6_refuge_microclimatique(u, pente = r, surface_min_ha = 0)$B6, 1)
})

test_that("A6 et B6 : sans raster, NA avec le statut, jamais d'erreur", {
  u <- .unites(.rect(0, 0, 20, 20))
  a <- suppressMessages(indicateur_a6_pouvoir_tampon(u))
  b <- suppressMessages(indicateur_b6_refuge_microclimatique(u))
  expect_true(is.na(a$A6)); expect_equal(a$a6_status, "skipped_no_pente")
  expect_true(is.na(b$B6)); expect_equal(b$b6_status, "skipped_no_pente")
})

test_that("A6 et B6 : unite hors du raster -> skipped_no_coverage", {
  u <- .unites(.rect(1000, 1000, 1020, 1020))
  pente <- .pente_main(matrix(-0.2, 2, 2))
  a <- indicateur_a6_pouvoir_tampon(u, pente = pente)
  b <- indicateur_b6_refuge_microclimatique(u, pente = pente)
  expect_true(is.na(a$A6)); expect_equal(a$a6_status, "skipped_no_coverage")
  expect_true(is.na(b$B6)); expect_equal(b$b6_status, "skipped_no_coverage")
})

test_that("A6 et B6 : refusent une entree qui n'est pas un raster de pente", {
  u <- .unites(.rect(0, 0, 20, 20))
  r <- .pente_main(matrix(0, 2, 2)); r <- c(r, r); names(r) <- c("autre", "encore")
  expect_error(indicateur_a6_pouvoir_tampon(u, pente = r))
  expect_error(indicateur_b6_refuge_microclimatique(u, pente = r))
  expect_error(indicateur_a6_pouvoir_tampon(u, pente = 3))
  expect_error(indicateur_b6_refuge_microclimatique(u, pente = r, surface_min_ha = -1))
  expect_error(indicateur_b6_refuge_microclimatique(u, pente = r, directions = 6))
})

test_that("traçabilité : le jeu de coefficients est dans chaque resultat", {
  u <- .unites(.rect(0, 0, 20, 20))
  pente <- .pente_main(matrix(-0.2, 2, 2))
  a <- indicateur_a6_pouvoir_tampon(u, pente = pente)
  b <- indicateur_b6_refuge_microclimatique(u, pente = pente)
  expect_equal(a$a6_jeu, "blois_2023")
  expect_equal(b$b6_jeu, "blois_2023")
  expect_equal(attr(a, "microclimat_jeu"), "blois_2023")
  local <- utils::modifyList(microclimat_coefs(), list(jeu = "local_essai"))
  a2 <- indicateur_a6_pouvoir_tampon(u, pente = pente, coefs = local)
  b2 <- indicateur_b6_refuge_microclimatique(u, pente = pente, coefs = local)
  expect_equal(a2$a6_jeu, "local_essai")
  expect_equal(attr(b2, "microclimat_jeu"), "local_essai")
  # meme sans source, la trace est la
  a3 <- suppressMessages(indicateur_a6_pouvoir_tampon(u, coefs = local))
  expect_equal(a3$a6_jeu, "local_essai")
})

test_that("B6 : part de surface en refuge, taille minimale respectee", {
  # 10 x 10 cellules de 10 m (0.01 ha, 1 ha au total). Plus frais : bloc 3 x 3
  # (lignes 2-4, colonnes 2-4, 0.09 ha), une cellule isolee (ligne 8, colonne
  # 8), une cellule en diagonale du bloc (ligne 5, colonne 5).
  lp <- matrix(0.2, 10, 10)
  lp[2:4, 2:4] <- -0.2
  lp[8, 8] <- -0.2
  lp[5, 5] <- -0.2
  u <- .unites(.rect(0, 0, 100, 100))
  pente <- .pente_main(lp)
  f <- function(...) indicateur_b6_refuge_microclimatique(u, pente = pente, ...)
  # aucune taille minimale : 11 cellules sur 100
  expect_equal(f(surface_min_ha = 0)$B6, 0.11)
  expect_equal(f(surface_min_ha = 0)$b6_surface_ha, 0.11)
  # 0.05 ha : bloc + diagonale (8 directions : 10 cellules)
  expect_equal(f(surface_min_ha = 0.05)$B6, 0.10)
  expect_equal(f(surface_min_ha = 0.05)$b6_surface_ha, 0.10)
  # 4 directions : le bloc seul (9 cellules)
  expect_equal(f(surface_min_ha = 0.05, directions = 4)$B6, 0.09)
  # seuil inclus : 0.10 ha atteint avec 8 directions
  expect_equal(f(surface_min_ha = 0.10)$B6, 0.10)
  # seuil au-dessus de toute tache : 0, calcule (pas NA)
  r <- f(surface_min_ha = 0.5)
  expect_equal(r$B6, 0); expect_equal(r$b6_surface_ha, 0)
  expect_equal(r$b6_status, "calculated")
  expect_equal(f(surface_min_ha = 0.05)$b6_surface_min_ha, 0.05)
})

test_that("B6 : une part, donc comparable entre unites de tailles differentes", {
  # meme motif frais (3 x 3 cellules) dans une petite et une grande unite
  lp <- matrix(0.2, 10, 10)
  lp[1:3, 1:3] <- -0.2          # coin nord-ouest, x 0-30, y 70-100
  u <- .unites(.rect(0, 70, 30, 100), .rect(0, 0, 100, 100))
  res <- indicateur_b6_refuge_microclimatique(u, pente = .pente_main(lp),
                                              surface_min_ha = 0.05)
  expect_equal(res$B6, c(1, 0.09))
  expect_equal(res$b6_surface_ha, c(0.09, 0.09))
})

test_that("B6 : une tache a cheval sur deux unites compte pour sa taille entiere", {
  # bloc plus frais lignes 2-4, colonnes 4-6 (0.09 ha) a cheval sur x = 50
  lp <- matrix(0.2, 10, 10)
  lp[2:4, 4:6] <- -0.2
  u <- .unites(.rect(0, 0, 50, 100), .rect(50, 0, 100, 100))
  res <- indicateur_b6_refuge_microclimatique(u, pente = .pente_main(lp),
                                              surface_min_ha = 0.05)
  expect_equal(res$b6_surface_ha, c(0.06, 0.03))
  expect_equal(res$B6, c(0.06 / 0.5, 0.03 / 0.5))
})

test_that("B6 : sens croissant, score = part x 100", {
  expect_equal(normalize_indicator("indicateur_b6_refuge_microclimatique", c(0, 0.05, 0.5, 1)),
               c(0, 5, 50, 100))
  expect_equal(normalize_indicator("B6", 0.25), 25)
})

test_that("A6 et B6 sont des indicateurs conditionnels des familles A et B", {
  d <- list_indicators(return_type = "details")
  expect_true(all(c("A6", "B6") %in% d$code))
  expect_true(all(d$conditionnel[d$code %in% c("A6", "B6")]))
  expect_equal(d$family[d$code == "A6"], "A")
  expect_equal(d$family[d$code == "B6"], "B")
  expect_false(any(c("A6", "B6") %in% list_indicators(conditionnels = FALSE, return_type = "details")$code))
  expect_length(list_indicators(conditionnels = FALSE), 31)
  expect_length(list_indicators(), 47)
  expect_true(all(c("indicateur_a6_pouvoir_tampon", "indicateur_b6_refuge_microclimatique") %in%
                    get_all_column_names()))
  # aucun avertissement de repli naif : regle declaree
  expect_no_warning(normalize_indicator("indicateur_a6_pouvoir_tampon", 0))
  expect_no_warning(normalize_indicator("indicateur_b6_refuge_microclimatique", 1))
})

test_that("A6 et B6 entrent dans l'indice de leur famille, sens respecte", {
  lp <- matrix(rep(c(-0.2, -0.2, 0, 0.2), 4), 4, 4, byrow = TRUE)
  u <- .unites(.rect(0, 0, 20, 40), .rect(20, 0, 40, 40))
  pente <- .pente_main(lp)
  d <- indicateur_a6_pouvoir_tampon(u, pente = pente)
  d$indicateur_a6_pouvoir_tampon <- d$A6
  fa <- create_family_index(d[, "indicateur_a6_pouvoir_tampon"], family_codes = "A")
  col <- grep("^famille_", names(fa), value = TRUE)
  expect_length(col, 1)
  expect_gt(fa[[col]][1], fa[[col]][2])
  expect_equal(fa[[col]], normalize_indicator("A6", d$A6))
})

test_that("nemeton_compute() calcule A6 et B6 depuis une couche microclimat_pente", {
  lp <- matrix(rep(c(-0.2, -0.2, 0, 0.2), 4), 4, 4, byrow = TRUE)
  f <- tempfile(fileext = ".tif")
  terra::writeRaster(.pente_main(lp), f)
  layers <- nemeton_layers(rasters = list(microclimat_pente = f))
  u <- .unites(.rect(0, 0, 20, 40), .rect(20, 0, 40, 40))
  res <- suppressMessages(nemeton_compute(
    u, layers, progress = FALSE,
    indicators = c("indicateur_a6_pouvoir_tampon", "indicateur_b6_refuge_microclimatique"),
    surface_min_ha = 0.05))
  expect_equal(res$indicateur_a6_pouvoir_tampon, c(-0.2, 0.1), tolerance = 1e-6)
  expect_equal(res$a6_status, c("calculated", "calculated"))
  expect_equal(res$b6_status, c("calculated", "calculated"))
  expect_equal(res$indicateur_b6_refuge_microclimatique, c(1, 0), tolerance = 1e-6)
})
