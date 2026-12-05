# Spec 075, etape 5 : chaine native par blocs et `run_fordead_dieback(moteur = "natif")`.
# Donnees synthetiques (UTM 31N, 10 m) ; aucune base, aucun Python.

# Cache de scenes factice : <cache>/<scene_id sur>/<bande>.tif ; 14 dates d'apprentissage (2017-2018),
# 6 dates de suivi (2019) dont la moitie droite de l'image a un CRSWIR fortement releve (anomalie).
faire_cache <- function(nx = 12L, ny = 9L) {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  cache <- tempfile("natif-cache-"); dir.create(cache)
  dates <- c(seq(as.Date("2017-03-01"), by = "50 days", length.out = 14),
             as.Date("2019-03-01") + 20 * (0:5))
  ids <- sprintf("S2A_MSIL2A_%s_N0300_R008_T31TGM_%sT120000", format(dates, "%Y%m%dT104021"),
                 format(dates, "%Y%m%d"))
  for (k in seq_along(dates)) {
    d <- file.path(cache, .s2_safe_scene_id(ids[k])); dir.create(d)
    suivi <- dates[k] > as.Date("2018-12-31")
    for (b in FORDEAD_BANDS) {
      r <- terra::rast(nrows = ny, ncols = nx, xmin = 500000, xmax = 500000 + 10 * nx,
                       ymin = 5100000, ymax = 5100000 + 10 * ny, crs = "EPSG:32631")
      v <- switch(b, B02 = 300, B04 = 400, B05 = 400, B8A = 3000, B11 = 1800, B12 = 1500)
      val <- matrix(v + (seq_len(ny) %o% rep(1, nx)) * 2 + k, ny, nx)
      if (suivi && b == "B11") val[, (nx / 2 + 1):nx] <- val[, (nx / 2 + 1):nx] + 1200
      terra::values(r) <- as.vector(t(val))
      terra::writeRaster(r, file.path(d, paste0(b, ".tif")), datatype = "INT2U", overwrite = TRUE)
    }
  }
  list(cache = cache, dates = dates, ids = ids, nx = nx, ny = ny)
}

aoi_cache <- function(nx = 12L, ny = 9L) {
  sf::st_sf(geometry = sf::st_as_sfc(sf::st_bbox(c(xmin = 500010, ymin = 5100010,
    xmax = 500000 + 10 * (nx - 1), ymax = 5100000 + 10 * (ny - 1)), crs = sf::st_crs(32631))))
}

lire_toutes <- function(dossier) {
  f <- sort(list.files(dossier, "\\.tif$", recursive = TRUE, full.names = TRUE))
  stats::setNames(lapply(f, function(x) terra::values(terra::rast(x), mat = FALSE)),
                  sub(paste0(dossier, "/"), "", f, fixed = TRUE))
}

test_that("blocs de lignes : meme resultat quelle que soit la taille du bloc", {
  fx <- faire_cache(); aoi <- aoi_cache()
  scenes <- data.frame(scene_id = fx$ids, obs_date = fx$dates)
  items <- .fordead_natif_scenes(scenes, fx$cache)
  expect_length(items, 20L)
  sorties <- lapply(c(1000L, 4L, 1L), function(b) {
    o <- tempfile("natif-out-")
    .fordead_natif_executer(items, aoi, o, as.Date("2018-12-31"), lignes_par_bloc = b)
    o
  })
  ref <- lire_toutes(sorties[[1]])
  expect_true(length(ref) > 0)
  for (o in sorties[-1]) expect_identical(lire_toutes(o), ref)
})

test_that("sorties : trois couches a la derniere date seulement, les autres a toutes les dates", {
  fx <- faire_cache(); aoi <- aoi_cache()
  items <- .fordead_natif_scenes(data.frame(scene_id = fx$ids, obs_date = fx$dates), fx$cache)
  o <- tempfile("natif-out-")
  r <- .fordead_natif_executer(items, aoi, o, as.Date("2018-12-31"), lignes_par_bloc = 4L)
  n <- function(c) length(list.files(file.path(o, c), "\\.tif$"))
  expect_equal(n("CONSECUTIVE_DETECTIONS"), 1L)
  expect_equal(n("STOP_CONFIRMED"), 1L)
  expect_equal(n("ANOMALY_INDEX"), 1L)
  expect_equal(n("ANOMALY_CONFIRMED"), 6L)
  expect_equal(n("CRSWIR"), 20L)
  expect_equal(n("INVALID_PIXEL_MASK"), 20L)
  expect_true(file.exists(file.path(o, "fit", "model.tif")))
  expect_equal(r$n_suivi, 6L)
  # la chaine alimente le post-traitement R inchange : classes 0-4 et date de premier deperissement
  cl <- .fordead_2x_status_to_classes(o)
  v <- terra::values(cl, mat = FALSE)
  expect_true(any(v %in% 1:4, na.rm = TRUE))
  fd <- .compute_first_dieback_date_natif(o)
  expect_true(any(!is.na(terra::values(fd, mat = FALSE))))
})

test_that("premiere date de deperissement : par blocs = sans blocs", {
  fx <- faire_cache(); aoi <- aoi_cache()
  items <- .fordead_natif_scenes(data.frame(scene_id = fx$ids, obs_date = fx$dates), fx$cache)
  o <- tempfile("natif-out-")
  .fordead_natif_executer(items, aoi, o, as.Date("2018-12-31"), lignes_par_bloc = 4L)
  ref <- terra::values(.compute_first_dieback_date_natif(o, lignes_par_bloc = 1000L), mat = FALSE)
  expect_true(any(!is.na(ref)))
  for (b in c(1L, 3L)) {
    expect_identical(terra::values(.compute_first_dieback_date_natif(o, lignes_par_bloc = b), mat = FALSE), ref)
  }
})

test_that("bloc dimensionne en pixels x dates : moins de lignes si la largeur ou les dates augmentent", {
  f <- .fordead_natif_lignes_budget
  expect_equal(f(686, 110), 66L)               # ~ 64 lignes sur le Jura
  expect_lt(f(10980, 110), f(686, 110))
  expect_lt(f(686, 220), f(686, 110))
  expect_equal(f(1e6, 200), 1L)                # une ligne depasse le budget : plancher a 1
  # automatique (NULL) = meme resultat qu'un bloc fixe
  fx <- faire_cache(); aoi <- aoi_cache()
  items <- .fordead_natif_scenes(data.frame(scene_id = fx$ids, obs_date = fx$dates), fx$cache)
  o1 <- tempfile("natif-out-"); o2 <- tempfile("natif-out-")
  r1 <- .fordead_natif_executer(items, aoi, o1, as.Date("2018-12-31"))
  .fordead_natif_executer(items, aoi, o2, as.Date("2018-12-31"), lignes_par_bloc = 2L)
  expect_equal(r1$lignes_par_bloc, f(10L, 20L))
  expect_identical(lire_toutes(o1), lire_toutes(o2))
})

test_that("noyau : sorties_completes = FALSE rend les memes couches de suivi", {
  set.seed(1)
  np <- 6L; nt <- 14L
  dates <- as.Date("2018-01-01") + 30 * (0:(nt - 1))
  cr <- matrix(0.8 + stats::rnorm(np * nt, sd = 0.02), np, nt); cr[, 10:14] <- cr[, 10:14] + 0.4
  inv <- matrix(FALSE, np, nt); stp <- matrix(FALSE, np, nt)
  a <- .fordead_natif_noyau(cr, inv, stp, dates, dates[9], relecture_f32 = TRUE)
  b <- .fordead_natif_noyau(cr, inv, stp, dates, dates[9], relecture_f32 = TRUE, sorties_completes = FALSE)
  expect_false(any(c("prediction", "deviation", "anomaly_flag") %in% names(b)))
  expect_identical(a[names(b)], b)
})

test_that("des scenes sans toutes les bandes sont ignorees avec avertissement", {
  fx <- faire_cache()
  unlink(file.path(fx$cache, .s2_safe_scene_id(fx$ids[3]), "B12.tif"))
  expect_warning(it <- .fordead_natif_scenes(data.frame(scene_id = fx$ids, obs_date = fx$dates), fx$cache),
                 "missing bands")
  expect_length(it, 19L)
})

test_that("detections consecutives a 255 : relues NA comme fordead", {
  skip_if_not_installed("terra")
  g <- .fordead_natif_grille(500000, 5100020, 10, 2L, 2L, crs = "EPSG:32631")
  f <- tempfile(fileext = ".tif")
  .fordead_natif_ecrire_couche(c(0L, 254L, 255L, 3L), g, f, TRUE)
  v <- terra::values(terra::rast(f), mat = FALSE)
  expect_equal(sum(is.na(v)), 1L)
})

# ---- run_fordead_dieback(moteur = "natif") ----------------------------------------------------

test_that("moteur = 'natif' : aucun appel Python, run_meta porte le moteur", {
  fx <- faire_cache(); aoi <- aoi_cache()
  interdit <- function(...) stop("APPEL PYTHON INTERDIT")
  local_mocked_bindings(
    .ensure_fordead_python = interdit, .fordead_python_version = interdit,
    .build_fordead_config = interdit, .aoi_geometry_reticulate = interdit,
    .build_stac_collection_for_aoi = interdit, .fordead_default_env = interdit,
    .compute_first_dieback_date = interdit, .fordead_py_helpers = interdit,
    .get_zone_aoi = function(con, zone_id) sf::st_transform(aoi, 2154),
    ingest_s2_raw_bands_to_cache = function(...) list(
      scenes_df = data.frame(scene_id = fx$ids, obs_date = fx$dates)),
    .insert_fordead_alerts = function(con, alerts_sf, zone_id, ...) nrow(alerts_sf),
    .package = "nemeton")
  if (requireNamespace("reticulate", quietly = TRUE)) {
    local_mocked_bindings(import = interdit, py_capture_output = interdit,
                          py_discover_config = interdit, .package = "reticulate")
  }
  zone <- tempfile("natif-zone-")
  out <- run_fordead_dieback(
    con = structure(list(), class = c("FakeConnection", "DBIConnection")), zone_id = 1L,
    cache_dir = fx$cache, dates_training = c("2017-01-01", "2018-12-31"),
    dates_monitoring = c("2019-01-01", "2019-12-31"), output_dir = tempfile("natif-run-"),
    mask_cache_dir = zone, min_pixels = 1L, verbose = FALSE, moteur = "natif")
  expect_identical(out$status, "success")
  expect_identical(out$moteur, "natif")
  expect_true(is.na(out$python_env))
  expect_true(file.exists(out$rasters$dieback_mask))
  expect_false(is.na(out$rasters$model_dir))
  meta <- jsonlite::read_json(file.path(out$rasters$model_dir, "run_meta.json"))
  expect_identical(meta$moteur, "natif")
  expect_match(meta$mention_moteur, "portage de FORDEAD 2.1.1", fixed = TRUE)
})

test_that("moteur : valeur inconnue refusee, defaut natif", {
  expect_identical(eval(formals(run_fordead_dieback)$moteur)[1], "natif")
  expect_identical(eval(formals(run_fordead_dieback)$moteur)[2], "python")
  expect_error(run_fordead_dieback(con = NULL, zone_id = 1L, cache_dir = "x", moteur = "autre"),
               "should be one of")
})

test_that("natif : CRS differents entre dates -> arret precoce, message clair vers moteur = 'python'", {
  skip_if_not_installed("terra")
  d <- withr::local_tempdir()
  fait <- function(nom, crs) {
    f <- file.path(d, paste0(nom, ".tif"))
    terra::writeRaster(terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0, ymax = 20,
                                   crs = crs, vals = 1), f)
    f
  }
  a <- fait("a", "EPSG:32631"); b <- fait("b", "EPSG:32632"); c2 <- fait("c", "EPSG:32631")
  items <- function(...) lapply(c(...), function(p) list(band_paths = c(B02 = p)))
  expect_true(.fordead_natif_verifier_crs(items(a, c2)))
  expect_true(.fordead_natif_verifier_crs(items(a)))
  err <- expect_error(.fordead_natif_verifier_crs(items(a, b, c2)), class = "nemeton_fordead_natif_crs")
  msg <- cli::ansi_strip(conditionMessage(err))
  expect_match(msg, "EPSG:32631", fixed = TRUE)
  expect_match(msg, "EPSG:32632", fixed = TRUE)
  expect_match(msg, "moteur = \"python\"", fixed = TRUE)
})
