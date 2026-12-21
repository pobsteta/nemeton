# Spec 064 : embedding_summary(), distance_reference(), N5. Embeddings
# synthetiques, aucun reseau.

# 20 UGF de 100 x 100 m (10 colonnes x 2 rangees) sur un raster de 10 m :
# chaque UGF couvre exactement 100 pixels.
.emb_units <- function() {
  carres <- lapply(0:19, function(i) {
    x0 <- (i %% 10) * 100
    y0 <- (i %/% 10) * 100
    sf::st_polygon(list(rbind(c(x0, y0), c(x0 + 100, y0), c(x0 + 100, y0 + 100),
                              c(x0, y0 + 100), c(x0, y0))))
  })
  sf::st_sf(id = 1:20, geometry = sf::st_sfc(carres, crs = 2154))
}

# Raster d bandes dont chaque pixel vaut le vecteur `v[ugf, ]` (+ bruit).
.emb_raster <- function(v, bruit = 0, seed = 1) {
  set.seed(seed)
  d <- ncol(v)
  r <- terra::rast(terra::ext(0, 1000, 0, 200), resolution = 10, nlyrs = d,
                   crs = "EPSG:2154")
  xy <- terra::xyFromCell(r, seq_len(terra::ncell(r)))
  ugf <- (xy[, 2] %/% 100) * 10 + (xy[, 1] %/% 100) + 1
  vals <- v[ugf, , drop = FALSE]
  if (bruit > 0) vals <- vals + matrix(stats::rnorm(length(vals), 0, bruit), nrow(vals))
  terra::values(r) <- vals
  names(r) <- sprintf("A%02d", seq_len(d) - 1L)
  r
}

# Reference = UGF 1 a 15 (nuage autour de 0) ; UGF 16 a 20 de plus en plus loin.
.emb_vecteurs <- function(d = 4, seed = 2) {
  set.seed(seed)
  v <- matrix(stats::rnorm(20 * d, 0, 0.1), 20, d)
  v[16:20, 1] <- c(0.5, 1, 2, 4, 8)
  v
}

# ── embedding_summary() ─────────────────────────────────────────────────

test_that("embedding_summary returns the per-unit mean, sd and pixel count", {
  skip_if_not_installed("exactextractr")
  v <- .emb_vecteurs()
  r <- .emb_raster(v)
  s <- embedding_summary(.emb_units(), r)

  expect_equal(dim(s$mean), c(20L, 4L))
  expect_equal(unname(s$mean), v, tolerance = 1e-6)
  expect_true(all(abs(s$sd) < 1e-6))
  expect_equal(s$n_pixels, rep(100, 20), tolerance = 1e-6)
  expect_equal(colnames(s$mean), names(r))
  expect_equal(s$meta$dimension, 4L)
})

test_that("embedding_summary leaves NA below min_pixels and outside the raster", {
  skip_if_not_installed("exactextractr")
  r <- .emb_raster(.emb_vecteurs())
  u <- .emb_units()
  dehors <- sf::st_sf(id = 21, geometry = sf::st_sfc(sf::st_polygon(list(rbind(
    c(5000, 5000), c(5100, 5000), c(5100, 5100), c(5000, 5100), c(5000, 5000)
  ))), crs = 2154))
  # moitie dedans, moitie dehors : 50 pixels
  moitie <- sf::st_sf(id = 22, geometry = sf::st_sfc(sf::st_polygon(list(rbind(
    c(950, 0), c(1050, 0), c(1050, 100), c(950, 100), c(950, 0)
  ))), crs = 2154))
  s <- embedding_summary(rbind(u, dehors, moitie), r, min_pixels = 60)
  expect_true(all(is.na(s$mean[21, ])))
  expect_equal(s$n_pixels[21], 0)
  expect_equal(s$n_pixels[22], 50, tolerance = 1e-6)
  expect_true(all(is.na(s$mean[22, ])))
  expect_false(anyNA(s$mean[1:20, ]))
})

test_that("embedding_summary rejects non-sf units and non-raster layers", {
  expect_error(embedding_summary(data.frame(x = 1), terra::rast()), "sf")
  expect_error(embedding_summary(.emb_units(), matrix(1)), "SpatRaster")
})

# ── distance_reference() ────────────────────────────────────────────────

test_that("distance_reference recovers a known Mahalanobis distance", {
  set.seed(3)
  ref <- cbind(stats::rnorm(4000, 0, 1), stats::rnorm(4000, 0, 2))
  d <- distance_reference(rbind(c(2, 0), c(0, 4), c(0, 0)), ref)
  expect_equal(d$distance, c(2, 2, 0), tolerance = 0.06)
  expect_lt(d$shrinkage, 0.05)
  expect_length(d$distance_loo, 4000)
  expect_equal(d$n_reference, 4000L)
})

test_that("distance_reference euclidean is the plain distance to the centroid", {
  ref <- rbind(c(-1, 0), c(1, 0), c(0, 1), c(0, -1))
  d <- distance_reference(rbind(c(3, 4)), ref, method = "euclidean")
  expect_equal(d$distance, 5)
  expect_true(is.na(d$shrinkage))
})

test_that("Ledoit-Wolf keeps 15 references in 64 dimensions invertible", {
  set.seed(4)
  ref <- matrix(stats::rnorm(15 * 64), 15, 64)
  x <- rbind(rep(0, 64), rep(3, 64))
  d <- distance_reference(x, ref)
  expect_true(all(is.finite(d$distance)))
  expect_gt(d$shrinkage, 0)
  expect_lte(d$shrinkage, 1)
  expect_lt(d$distance[1], d$distance[2])
  expect_true(all(is.finite(d$distance_loo)))
})

test_that("a reference without spread falls back on the identity", {
  ref <- matrix(1, 5, 3)
  d <- distance_reference(rbind(c(1, 1, 1)), ref)
  expect_equal(d$shrinkage, 1)
  expect_equal(d$distance, 0)
})

test_that("distance_reference checks its inputs", {
  expect_error(distance_reference(matrix(0, 1, 2), matrix(0, 5, 3)), "same number")
  expect_error(distance_reference(matrix(0, 1, 2), matrix(0, 2, 2)), "At least 3")
  # lignes non finies de la reference ecartees, ligne NA de x rendue NA
  ref <- rbind(diag(2), -diag(2), c(NA, 1))
  d <- distance_reference(rbind(c(0, 0), c(NA, 0)), ref, method = "euclidean")
  expect_equal(d$n_reference, 4L)
  expect_true(is.na(d$distance[2]))
})

# ── N5 ──────────────────────────────────────────────────────────────────

test_that("N5 without embedding is NA with status skipped_no_embedding", {
  res <- suppressMessages(indicateur_n5_distance_reference(.emb_units()))
  expect_true(all(is.na(res$N5)))
  expect_true(all(res$n5_status == "skipped_no_embedding"))
  expect_s3_class(res, "sf")
  expect_equal(nrow(res), 20L)
})

test_that("N5 with the default reference needs foret_ancienne and N1", {
  skip_if_not_installed("exactextractr")
  r <- .emb_raster(.emb_vecteurs())
  res <- suppressMessages(indicateur_n5_distance_reference(.emb_units(), r))
  expect_true(all(is.na(res$N5)))
  expect_true(all(res$n5_status == "skipped_no_reference"))
  expect_true(all(res$n5_reference == "defaut"))
})

test_that("N5 scores against a user reference: far units score low", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  res <- suppressMessages(
    indicateur_n5_distance_reference(u, r, reference = u[1:15, ])
  )
  expect_true(all(res$n5_status == "calculated"))
  expect_true(all(res$n5_reference == "utilisateur"))
  expect_true(all(res$n5_source == "aef"))
  expect_true(all(res$N5 >= 0 & res$N5 <= 100))
  # 16 a 20 s'eloignent : N5 decroit, et les plus lointaines valent 0
  expect_true(all(diff(res$N5[16:20]) <= 0))
  expect_equal(res$N5[19:20], c(0, 0))
  expect_true(all(diff(res$n5_distance[16:20]) > 0))
})

test_that("N5 projet score spreads the project from 100 (closest) to 0", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  res <- suppressMessages(
    indicateur_n5_distance_reference(u, r, reference = u[1:15, ], score = "projet")
  )
  expect_equal(max(res$N5), 100)
  expect_equal(res$N5[20], 0)
})

test_that("N5 refuses a reference below min_reference", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  trop_peu <- suppressMessages(indicateur_n5_distance_reference(u, r, reference = u[1:14, ]))
  expect_true(all(trop_peu$n5_status == "skipped_reference_too_small"))
  expect_true(all(is.na(trop_peu$N5)))
  assez <- suppressMessages(indicateur_n5_distance_reference(u, r, reference = u[1:15, ]))
  expect_true(all(assez$n5_status == "calculated"))
})

test_that("N5 default reference = top ancient-forest tier and N1 >= n1_min", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  u$N1 <- c(rep(90, 15), rep(50, 5))
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  # palier 2 sur la rangee du bas (UGF 1-10) et sur UGF 11-15 ; palier 1 partout
  fa <- sf::st_sf(
    anciennete = c(2L, 2L, 1L),
    geometry = sf::st_sfc(
      sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 100), c(0, 100), c(0, 0)))),
      sf::st_polygon(list(rbind(c(0, 100), c(500, 100), c(500, 200), c(0, 200), c(0, 100)))),
      sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 200), c(0, 200), c(0, 0)))),
      crs = 2154
    )
  )
  dans <- nemeton:::.n5_reference_defaut(u, fa, n1_min = 80, couverture_min = 0.5)
  expect_equal(which(dans), 1:15)

  res <- suppressMessages(indicateur_n5_distance_reference(u, r, foret_ancienne = fa))
  expect_true(all(res$n5_status == "calculated"))
  expect_true(all(res$n5_reference == "defaut"))
  expect_equal(res$N5[19:20], c(0, 0))

  # N1 sous le seuil : la reference fond sous 15
  u$N1[1] <- 70
  res2 <- suppressMessages(
    indicateur_n5_distance_reference(u, r, foret_ancienne = fa, repli = FALSE)
  )
  expect_true(all(res2$n5_status == "skipped_reference_too_small"))
})

test_that("N5 resolves the embedding and foret_ancienne from layers", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  u$N1 <- 90
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  withr::with_tempdir({
    terra::writeRaster(r, "aef.tif")
    fa <- sf::st_sf(geometry = sf::st_as_sfc(sf::st_bbox(u)))
    sf::st_write(fa, "fa.gpkg", quiet = TRUE)
    layers <- nemeton_layers(rasters = list(aef_embedding = "aef.tif"),
                             vectors = list(foret_ancienne = "fa.gpkg"))
    res <- suppressMessages(indicateur_n5_distance_reference(u, layers = layers))
  })
  # toutes les UGF sont dans la reference : chacune notee sur sa distance LOO
  expect_true(all(res$n5_status == "calculated"))
  expect_false(anyNA(res$N5))
})

test_that("N5 picks the most recent year of a list, or the one asked", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  emb <- list("2023" = .emb_raster(.emb_vecteurs(seed = 5), bruit = 0.01),
              "2024" = .emb_raster(.emb_vecteurs(seed = 6), bruit = 0.01))
  res <- suppressMessages(indicateur_n5_distance_reference(u, emb, reference = u[1:15, ]))
  expect_true(all(res$n5_annee == 2024L))
  res23 <- suppressMessages(
    indicateur_n5_distance_reference(u, emb, reference = u[1:15, ], annee = 2023)
  )
  expect_true(all(res23$n5_annee == 2023L))
  expect_error(
    suppressMessages(indicateur_n5_distance_reference(u, emb, reference = u[1:15, ], annee = 2020)),
    "not in"
  )
})

test_that("N5 marks a unit outside the embedding as skipped_no_coverage", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  dehors <- sf::st_sf(id = 21, geometry = sf::st_sfc(sf::st_polygon(list(rbind(
    c(5000, 5000), c(5100, 5000), c(5100, 5100), c(5000, 5100), c(5000, 5000)
  ))), crs = 2154))
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  res <- suppressMessages(
    indicateur_n5_distance_reference(rbind(u, dehors), r, reference = u[1:15, ])
  )
  expect_equal(res$n5_status[21], "skipped_no_coverage")
  expect_true(is.na(res$N5[21]))
  expect_true(all(res$n5_status[1:20] == "calculated"))
})

test_that("N5 is registered as a conditional N indicator, native 0-100", {
  lab <- indicator_labels()
  expect_true("N5" %in% lab$code)
  expect_equal(lab$family[lab$code == "N5"], "N")
  det <- list_indicators(return_type = "details")
  expect_true(det$conditionnel[det$code == "N5"])
  expect_equal(det$source_conditionnelle[det$code == "N5"], "embedding")
  expect_equal(as.numeric(normalize_indicator("N5", c(0, 42, 100))), c(0, 42, 100))
})

test_that("detect_ndp flags embedding_ml without changing the level", {
  df <- data.frame(x = 1)
  attr(df, "embedding_source") <- "aef"
  r <- detect_ndp(df)
  expect_equal(r$level, 0L)
  expect_true("embedding_ml" %in% r$augmented)
  expect_true("aef_embedding" %in% r$sources)
  expect_false("embedding_ml" %in% detect_ndp(data.frame(x = 1))$augmented)
})

# Mission 293 : N5 en WGS84 avec une couche forêt ancienne à sommet dupliqué
.n5_wgs84_cas <- function() {
  u <- .emb_units()
  sf::st_crs(u) <- 2154
  u$N1 <- 90
  list(u = u, r = .emb_raster(.emb_vecteurs()))
}

test_that("N5 default reference works in EPSG:4326 with a duplicated vertex (mission 293)", {
  skip_if_not_installed("exactextractr")
  cas <- .n5_wgs84_cas()
  u <- cas$u
  fa <- sf::st_sf(
    anciennete = 2L,
    geometry = sf::st_sfc(
      sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 0), c(1000, 100),
                                c(0, 100), c(0, 0)))), crs = 2154)
  )
  # reference de non-regression : calcul en Lambert-93
  dans_l93 <- nemeton:::.n5_reference_defaut(u, fa, n1_min = 80, couverture_min = 0.5)
  # meme couche et memes unites en 4326, sommet duplique conserve
  u4 <- sf::st_transform(u, 4326)
  fa4 <- sf::st_transform(fa, 4326)
  dans_4326 <- nemeton:::.n5_reference_defaut(u4, fa4, n1_min = 80, couverture_min = 0.5)
  expect_equal(dans_4326, dans_l93)
  expect_true(any(dans_4326))
})

test_that("N5 reports an unusable ancient-forest layer instead of failing (mission 293)", {
  skip_if_not_installed("exactextractr")
  cas <- .n5_wgs84_cas()
  fa <- sf::st_sf(anciennete = 1L, geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 2154))
  testthat::local_mocked_bindings(
    .n5_part_ancienne = function(...) stop("Loop 1 is not valid"),
    .package = "nemeton"
  )
  res <- suppressMessages(
    indicateur_n5_distance_reference(cas$u, cas$r, foret_ancienne = fa, repli = FALSE)
  )
  expect_true(all(is.na(res$N5)))
  expect_true(all(res$n5_status == "skipped_reference_unusable"))
  # avec le repli (defaut), la couche inutilisable n'empeche plus le calcul
  rep <- suppressMessages(
    indicateur_n5_distance_reference(cas$u, cas$r, foret_ancienne = fa)
  )
  expect_true(all(rep$n5_status == "calculated"))
  expect_true(all(rep$n5_reference == "relative_massif"))
})

test_that("N5 only catches geometric errors, others propagate (mission 293)", {
  skip_if_not_installed("exactextractr")
  cas <- .n5_wgs84_cas()
  fa <- sf::st_sf(anciennete = 1L, geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 2154))
  testthat::local_mocked_bindings(
    .n5_part_ancienne = function(...) stop("object 'zzz' not found"),
    .package = "nemeton"
  )
  expect_error(
    suppressMessages(indicateur_n5_distance_reference(cas$u, cas$r, foret_ancienne = fa)),
    "zzz"
  )
})

# Mission 299 : cascade de reference, repli relatif au massif
.n5_fa_bas <- function() {
  # palier max sur UGF 1-10 (rangee du bas), seule
  sf::st_sf(anciennete = 2L, geometry = sf::st_sfc(
    sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 100), c(0, 100), c(0, 0)))),
    crs = 2154))
}

test_that("N5 falls back on a project-relative reference when no unit reaches N1 >= n1_min (mission 299)", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  u$N1 <- seq(40, 2, length.out = 20)       # aucune UGF a 80
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  # sans forêt ancienne exploitable : relative au massif
  res <- suppressMessages(indicateur_n5_distance_reference(u, r))
  expect_true(all(res$n5_status == "calculated"))
  expect_true(all(res$n5_reference == "relative_massif"))
  expect_false(anyNA(res$N5))
  # les 15 UGF de plus fort N1 (1-15) font la reference : 16-20 s'eloignent
  expect_equal(res$N5[19:20], c(0, 0))
  # repli = FALSE : comportement d'avant
  sans <- suppressMessages(indicateur_n5_distance_reference(u, r, repli = FALSE))
  expect_true(all(sans$n5_status == "skipped_no_reference"))
  expect_true(all(is.na(sans$N5)))
})

test_that("N5 relative reference prefers ancient forest, then the whole project (mission 299)", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  u$N1 <- c(rep(50, 10), rep(10, 10))
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  # forêt ancienne sur 1-10 seulement : 10 < 15, retombe sur le massif
  res <- suppressMessages(
    indicateur_n5_distance_reference(u, r, foret_ancienne = .n5_fa_bas())
  )
  expect_true(all(res$n5_reference == "relative_massif"))
  # forêt ancienne sur toutes les UGF : relative_foret_ancienne
  fa_tout <- sf::st_sf(anciennete = 2L, geometry = sf::st_as_sfc(sf::st_bbox(u)))
  res2 <- suppressMessages(
    indicateur_n5_distance_reference(u, r, foret_ancienne = fa_tout)
  )
  expect_true(all(res2$n5_reference == "relative_foret_ancienne"))
  expect_true(all(res2$n5_status == "calculated"))
})

test_that("N5 default reference (b) is unchanged when it suffices (mission 299)", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  u$N1 <- c(rep(90, 15), rep(50, 5))
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  fa_tout <- sf::st_sf(anciennete = 2L, geometry = sf::st_as_sfc(sf::st_bbox(u)))
  avec <- suppressMessages(indicateur_n5_distance_reference(u, r, foret_ancienne = fa_tout))
  expect_true(all(avec$n5_reference == "defaut"))
  # valeurs figées : notes de l'ancien code (v2026.12.20) sur ce jeu, mesurées avant la PR
  fige <- c(20, 6.6667, 40, 13.3333, 86.6667, 0, 60, 93.3333, 53.3333,
            66.6667, 80, 26.6667, 73.3333, 46.6667, 33.3333, 0, 0, 0, 0, 0)
  expect_equal(avec$N5, fige, tolerance = 1e-4)
  expect_equal(avec$n5_distance[16:20],
               c(4.8580218, 9.2936306, 18.304621, 36.725678, 73.617073), tolerance = 1e-6)
})

test_that(".n5_top_n1 keeps ties at the threshold and refuses a too small pool (mission 299)", {
  n1 <- c(10, 9, 8, 8, 8, 1)
  ok <- rep(TRUE, 6)
  # k = 3 : seuil 8, les trois ex aequo sont gardes (4 unites >= 8 : 10, 9, 8, 8, 8 = 5)
  expect_equal(which(nemeton:::.n5_top_n1(n1, ok, 3)), 1:5)
  expect_equal(which(nemeton:::.n5_top_n1(n1, ok, 2)), 1:2)
  expect_null(nemeton:::.n5_top_n1(n1, ok, 7))
  # N1 NA exclu, candidat respecte
  expect_equal(which(nemeton:::.n5_top_n1(c(5, NA, 4, 3), c(TRUE, TRUE, TRUE, FALSE), 2)), c(1, 3))
})

test_that("N5 stays NA without N1 or with too few covered units, repli or not (mission 299)", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  # pas de N1 : rien a classer, rien de fabrique
  sansn1 <- suppressMessages(indicateur_n5_distance_reference(u, r))
  expect_true(all(sansn1$n5_status == "skipped_no_reference"))
  # moins de 15 unites couvertes en tout
  u$N1 <- 20
  petit <- suppressMessages(indicateur_n5_distance_reference(u[1:14, ], r))
  expect_true(all(petit$n5_status == "skipped_reference_too_small"))
  expect_true(all(is.na(petit$N5)))
  petit2 <- suppressMessages(
    indicateur_n5_distance_reference(u[1:14, ], r, foret_ancienne = .n5_fa_bas())
  )
  expect_true(all(petit2$n5_status == "skipped_reference_too_small"))
})

test_that("N5 relative score: reference units score on leave-one-out, far units 0 (mission 299, contre-epreuve)", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  u$N1 <- c(seq(30, 16, by = -1), 5, 4, 3, 2, 1)   # 1-15 plus fort N1
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  rel <- suppressMessages(indicateur_n5_distance_reference(u, r))
  usr <- suppressMessages(indicateur_n5_distance_reference(u, r, reference = u[1:15, ]))
  # meme reference (UGF 1-15) : meme distance pour les unites hors reference
  expect_equal(rel$n5_distance[16:20], usr$n5_distance[16:20])
  expect_equal(rel$N5[16:20], usr$N5[16:20])
  expect_true(all(rel$n5_reference == "relative_massif"))
})

# ── Mission 324 : pas de score N5 inventé sous 3 UGF ────────────────────

test_that("N5 score = 'projet' sous 3 UGF couvertes : NA et skipped_reference_too_small", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  for (k in 1:2) {
    res <- suppressMessages(
      indicateur_n5_distance_reference(u[1:k, ], r, reference = u[1:15, ],
                                       score = "projet")
    )
    expect_true(all(is.na(res$N5)), info = paste("k =", k))
    expect_true(all(res$n5_status == "skipped_reference_too_small"),
                info = paste("k =", k))
  }
  # contre-épreuve : 3 UGF -> score rendu, de 100 à 0
  res3 <- suppressMessages(
    indicateur_n5_distance_reference(u[c(1, 10, 20), ], r, reference = u[1:15, ],
                                     score = "projet")
  )
  expect_equal(range(res3$N5), c(0, 100))
})

test_that("N5 : pas de repli relatif sous 3 UGF (non-régression ; .n5_top_n1() l'écartait déjà)", {
  skip_if_not_installed("exactextractr")
  u <- .emb_units()
  u$N1 <- 90
  r <- .emb_raster(.emb_vecteurs(), bruit = 0.01)
  res <- suppressMessages(
    indicateur_n5_distance_reference(u[1:2, ], r, min_reference = 2L)
  )
  expect_true(all(is.na(res$N5)))
  expect_true(all(res$n5_status == "skipped_reference_too_small"))
})
