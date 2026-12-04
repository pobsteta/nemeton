# Tests for run_reconfort_dieback() orchestration (lot L2b.3). Every
# external step (conda env, model/mask fetch, S2 ingest, IOTA2
# subprocess) is mocked — no Python, no network, no GB of S2.

# Defaut du moteur = "natif" (mission 157) : ces tests mockent la voie IOTA2.
run_reconfort_dieback <- function(..., moteur = "iota2") {
  nemeton::run_reconfort_dieback(..., moteur = moteur)
}

# A throwaway DBIConnection just to satisfy con validation. tiles= is
# always passed so .get_zone_aoi() is never reached.
local_con <- function(env = parent.frame()) {
  testthat::skip_if_not_installed("RSQLite")
  con <- DBI::dbConnect(RSQLite::SQLite(), ":memory:")
  withr::defer(DBI::dbDisconnect(con), envir = env)
  con
}

# Install mocks where .reconfort_run_py fabricates the IOTA2 final
# rasters so output collection succeeds. `write_score` toggles whether
# the continuous-score raster is produced (to exercise the guard).
mock_pipeline <- function(calls_env, write_score = TRUE, exit = 0L) {
  bindings <- list(
    .ensure_reconfort_python = function(...) "test-env",
    .reconfort_conda_binary  = function() "/opt/conda/bin/conda",
    .reconfort_probamap_fixed = function(...) TRUE,
    .reconfort_chunk_mask_fixed = function(...) TRUE,
    .reconfort_env_defects = function(...) character(),
    # Aucun reseau dans les tests : catalogue THEIA joignable par defaut.
    .reconfort_stac_sonde_une = function(...) list(statut = 200L, cause = NA_character_),
    ensure_reconfort_model   = function(version, cache_dir = NULL, quiet = FALSE) {
      d <- withr::local_tempdir(.local_envir = calls_env$env)
      p <- file.path(d, "model_1_seed_0.txt"); writeLines("model", p); p
    },
    ensure_reconfort_oso_mask = function(...) {
      d <- withr::local_tempdir(.local_envir = calls_env$env)
      p <- file.path(d, RECONFORT_OSO_MASK$file); writeLines("mask", p); p
    },
    reconfort_ingest_s2 = function(aoi = NULL, tiles = NULL, date_from, date_to,
                                   s2_root, geodes_config = NULL, quiet = FALSE,
                                   acquisition = NA_character_, ...) {
      calls_env$ingest_acq <- acquisition
      ex <- file.path(s2_root, "extracted", tiles)
      for (e in ex) dir.create(e, recursive = TRUE, showWarnings = FALSE)
      calls_env$ingest <- TRUE
      calls_env$ingest_aoi <- aoi  # streaming mode passes the AOI
      list(tiles = tiles, s2_root = s2_root, extracted = ex)
    },
    .reconfort_run_py = function(conda_bin, env, script, cfg, workdir, quiet = FALSE) {
      calls_env$cfg <- readLines(cfg)
      calls_env$script <- basename(script)
      if (identical(as.integer(exit), 0L)) {
        kv <- calls_env$cfg
        getv <- function(k) sub(paste0("^", k, '="?([^"]*)"?$'), "\\1",
                                grep(paste0("^", k, "="), kv, value = TRUE))
        label <- getv("label"); year <- getv("S2_year")
        final <- file.path(workdir, "results",
                           sprintf("iota2_results_classif_labels-%s-S2_%s", label, year),
                           "final")
        dir.create(final, recursive = TRUE, showWarnings = FALSE)
        writeLines("x", file.path(final, "Classif_Seed_0.tif"))
        writeLines("x", file.path(final, "ProbabilityMap_seed_0.tif"))
        if (write_score) {
          writeLines("x", file.path(final, sprintf("Final_continuous_score_masked%s.tif", year)))
        }
      }
      # `as.integer()` deposerait l'attribut `systemd_result` que le vrai
      # `.reconfort_run_py()` accroche au statut (verdict systemd).
      exit
    }
  )
  # Bind the mocks to the *test's* environment so they survive past this
  # helper's own frame (otherwise local_mocked_bindings would undo them
  # the moment mock_pipeline returns).
  do.call(testthat::local_mocked_bindings, c(bindings, list(.env = calls_env$env)))
}

test_that("run_reconfort_dieback orchestrates the phases and collects outputs", {
  skip_if_terra_write_broken()   # clustering post-process writes a TIF (runner anomaly)
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)

  phases <- character(0)
  res <- run_reconfort_dieback(
    con = con, zone_id = 7L, cache_dir = cache,
    s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
    progress_callback = function(p) {
      if (identical(p$current, "reconfort:phase")) phases[[length(phases) + 1L]] <<- p$phase_name
    })

  expect_equal(res$status, "completed")
  expect_equal(res$tiles, "T31UDP")
  expect_equal(res$species, "CHE")              # v3 -> oak
  expect_true(file.exists(res$rasters$continuous_score))
  expect_true(file.exists(res$meta))            # run_meta.json written
  expect_true(calls$ingest)
  expect_identical(calls$script, "run_map_production_reconfort.py")
  # all 10 phases fired, in order (postprocess L3, persist L5, spec 021)
  expect_equal(phases, c("env","model","mask","tiles","ingest","stage","mapprod","collect","postprocess","persist"))
})

test_that("run_reconfort_dieback writes a cfg with masking on by default", {
  skip_if_terra_write_broken()   # clustering post-process writes a TIF (runner anomaly)
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)

  run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                        s2_year = 2024L, tiles = "T31UDP", quiet = TRUE)
  cfg <- calls$cfg
  expect_true(any(grepl('^v_model="v3"', cfg)))
  expect_true(any(grepl('^list_tiles="T31UDP"', cfg)))
  expect_true(any(grepl('^mask_final_maps="True"', cfg)))
  expect_true(any(grepl('^S2_year="2024"', cfg)))
})

test_that("run_reconfort_dieback warns when iota2 lacks the probamap fix (#12), and runs on", {
  skip_if_terra_write_broken()   # clustering post-process writes a TIF (runner anomaly)
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  testthat::local_mocked_bindings(.reconfort_probamap_fixed = function(...) FALSE)

  expect_warning(
    res <- run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                                 s2_year = 2024L, tiles = "T31UDP", quiet = TRUE),
    "defect #12")
  expect_equal(res$status, "completed")
})

test_that("run_reconfort_dieback with binary_mask = FALSE disables masking", {
  skip_if_terra_write_broken()   # clustering post-process writes a TIF (runner anomaly)
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)

  run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                        s2_year = 2024L, tiles = "T31UDP",
                        binary_mask = FALSE, quiet = TRUE)
  expect_true(any(grepl('^mask_final_maps="False"', calls$cfg)))
  # no mask staged
  wd <- file.path(cache, "reconfort", "run_z1_S22024")
  expect_false(file.exists(file.path(wd, "masks", RECONFORT_OSO_MASK$file)))
})

test_that("run_reconfort_dieback aborts when no continuous score is produced", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls, write_score = FALSE)

  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE),
    "continuous-score"
  )
})

test_that("run_reconfort_dieback aborts on a non-zero map-production exit", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls, exit = 1L)

  err <- expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE),
    "RECONFORT map production"
  )
  # Et l'etat d'IOTA2 voyage avec l'erreur : ici, pas meme de dossier results.
  expect_match(conditionMessage(err), "chain died before writing one")
})

test_that("le verdict systemd du sous-processus python remonte dans l'erreur", {
  # Le fond du brief du 2026-09-03 : `conda run` a renvoye 1 alors que le scope
  # avait ete tue par l'OOM killer (pic 11,5 Go sous un plafond de 12 Go). Lire
  # le code de sortie, c'est nommer le worker dask mort, pas la cause.
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls, exit = structure(1L, systemd_result = "oom-kill"))

  err <- expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE),
    "ran out of memory"
  )
  expect_match(conditionMessage(err), "NEMETON_MEMORY_MAX")
})

test_that(".reconfort_py_verdict lit l'attribut, et NA quand il n'y a rien", {
  expect_identical(.reconfort_py_verdict(structure(1L, systemd_result = "oom-kill")),
                   "oom-kill")
  expect_true(is.na(.reconfort_py_verdict(1L)))
  expect_true(is.na(.reconfort_py_verdict(structure(1L, systemd_result = NULL))))
})

test_that(".reconfort_iota2_diagnosis nomme les chunks manquants et le final vide", {
  # L'etat exact du run Couchey (2026-09-03) : 4 chunks demandes, seul le
  # SUBREGION_2 ecrit, `final/` vide. C'est ce que 20 h de calcul avaient
  # laisse, et qu'il a fallu reconstituer a la main.
  wd <- withr::local_tempdir()
  res <- file.path(wd, "results", "iota2_results_classif_labels-z49-S2_2025")
  dir.create(file.path(res, "classif"), recursive = TRUE)
  dir.create(file.path(res, "final"), recursive = TRUE)
  file.create(file.path(res, "classif",
                        "Classif_T31TFN_model_1_seed_0_SUBREGION_2.tif"))
  file.create(file.path(res, "IOTA2_tasks_status.txt"))

  msg <- .reconfort_iota2_diagnosis(wd, "z49", 2025L, number_of_chunks = 4L)
  expect_true(any(grepl("1 of 4 chunks", msg)))
  expect_true(any(grepl("Missing 3 chunks: 0, 1, and 3", msg)))
  expect_true(any(grepl("holds no raster", msg)))
  expect_true(any(grepl("IOTA2_tasks_status.txt", msg, fixed = TRUE)))
})

test_that(".reconfort_iota2_diagnosis reste muet plutot que faux", {
  wd <- withr::local_tempdir()
  # Pas de dossier results : une seule ligne, et surtout pas d'inventaire vide
  # presente comme un constat.
  msg <- .reconfort_iota2_diagnosis(wd, "z49", 2025L, 4L)
  expect_length(msg, 1L)
  expect_match(msg[[1]], "died before writing one")
})

test_that(".reconfort_reset_finished_results efface un run termine, garde un run a reprendre", {
  # Run termine (final/run_meta.json present) : sous -restart, IOTA2 sauterait
  # toutes ses taches et resservirait l'ancienne mosaique (ltcp, 2026-09-23).
  wd <- withr::local_tempdir()
  res <- file.path(wd, "results", "iota2_results_classif_labels-z9-S2_2025")
  autre <- file.path(wd, "results", "iota2_results_classif_labels-z9-S2_2026")
  dir.create(file.path(res, "final"), recursive = TRUE)
  dir.create(file.path(autre, "final"), recursive = TRUE)
  file.create(file.path(res, "final", "run_meta.json"))
  file.create(file.path(autre, "final", "run_meta.json"))

  expect_true(.reconfort_reset_finished_results(wd, "z9", 2025L, quiet = TRUE))
  expect_false(dir.exists(res))
  # Une autre annee du meme label n'est pas touchee.
  expect_true(file.exists(file.path(autre, "final", "run_meta.json")))

  # Run mort ou annule : pas de run_meta.json, on garde tout pour la reprise.
  dir.create(file.path(res, "classif"), recursive = TRUE)
  file.create(file.path(res, "IOTA2_tasks_status.txt"))
  expect_false(.reconfort_reset_finished_results(wd, "z9", 2025L, quiet = TRUE))
  expect_true(file.exists(file.path(res, "IOTA2_tasks_status.txt")))

  # Aucun dossier : rien a faire, pas d'erreur.
  expect_false(.reconfort_reset_finished_results(wd, "z53", 2025L, quiet = TRUE))
})

test_that("le nombre de chunks suit le plafond memoire, jamais au-dessus de 240 lignes", {
  skip_if_not_installed("terra")
  # L'AOI de Couchey : 1160 x 886. A 240 lignes fixes -> 4 chunks de 221 lignes,
  # soit 256 360 px, mesures a 11,46 Go de pic sous un plafond de 12 Go. Le
  # budget en pixels doit donc decouper plus fin que la regle des lignes.
  p <- file.path(withr::local_tempdir(), "mask.tif")
  terra::writeRaster(terra::rast(nrows = 886, ncols = 1160, vals = 1), p)

  # 7 chunks de 127 lignes : la configuration VALIDEE par le re-run du
  # 2026-09-03 (pic 10 250 Mo sous 12 Go, chaine complete). Cette valeur est
  # une mesure, pas une preference — la changer demande une nouvelle mesure.
  n12 <- .reconfort_chunk_count(p, memory_max = "12G")
  expect_identical(n12, 7L)
  # Un plafond plus large redecoupe moins fin...
  expect_lte(.reconfort_chunk_count(p, memory_max = "24G"), n12)
  # ...mais jamais moins que la regle historique des 240 lignes (ici 4).
  expect_gte(.reconfort_chunk_count(p, memory_max = "64G"), 4L)
  # Sans plafond lisible, on retombe exactement sur l'ancien comportement.
  expect_identical(.reconfort_chunk_count(p, memory_max = NULL), 4L)
})

test_that(".reconfort_chunk_count reste prudent quand l'emprise est inconnue", {
  expect_identical(.reconfort_chunk_count(NA_character_), 1L)
  expect_identical(.reconfort_chunk_count("nowhere.tif"), 1L)
})

test_that("sans masque, le decoupage suit la fenetre AOI a 10 m (audit 1.0)", {
  # AOI de 5 km x 5 km en Lambert-93 : fenetre + tampon 3 km = 11 km -> 1100 x 1100
  aoi <- sf::st_sf(geometry = sf::st_sfc(sf::st_polygon(list(rbind(
    c(900000, 6600000), c(905000, 6600000), c(905000, 6605000),
    c(900000, 6605000), c(900000, 6600000)))), crs = 2154))
  dims <- .reconfort_aoi_dims(aoi)
  expect_identical(dims, c(1100L, 1100L))
  expect_identical(.reconfort_aoi_dims(NULL), c(NA_integer_, NA_integer_))

  # binary_mask = FALSE -> mask_path NA : avant, une seule tranche
  n <- .reconfort_chunk_count(NA_character_, memory_max = NULL, aoi_dims = dims)
  expect_identical(n, 5L) # ceiling(1100 / 240)
  expect_gt(.reconfort_chunk_count(NA_character_, memory_max = "12G",
                                   aoi_dims = dims), 1L)
})

test_that("run_reconfort_dieback validates con and v_model", {
  expect_error(
    run_reconfort_dieback(con = list(), zone_id = 1L, cache_dir = tempdir(),
                          tiles = "T31UDP"),
    "DBIConnection"
  )
  con <- local_con()
  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = tempdir(),
                          v_model = "nope", tiles = "T31UDP"),
    "Unknown RECONFORT model"
  )
})

test_that(".reconfort_stage_s2_layout builds the year/tile view", {
  wd <- withr::local_tempdir()
  ex1 <- file.path(wd, "ex", "T31UDP"); dir.create(ex1, recursive = TRUE)
  writeLines("scene", file.path(ex1, "marker.txt"))
  root <- nemeton:::.reconfort_stage_s2_layout(wd, 2024L, "T31UDP", ex1)
  linked <- file.path(root, "2024", "T31UDP")
  expect_true(dir.exists(linked))
  expect_true(file.exists(file.path(linked, "marker.txt")))
})

test_that(".reconfort_stage_workdir copies the vendored glue", {
  wd <- withr::local_tempdir()
  glue <- nemeton:::.reconfort_glue_dir()
  nemeton:::.reconfort_stage_workdir(wd, glue)
  expect_true(file.exists(file.path(wd, "run_map_production_reconfort.py")))
  expect_true(file.exists(file.path(wd, "iota2", "external_features", "custom_index.py")))
})


# ---- cooperative cancellation (brief 2026-09-14) ---------------------
#
# Mirror of the FAST / FORDEAD coverage in test-ingest-cancel.R, adapted
# to RECONFORT's only checkpoint: the phase boundary.

test_that("run_reconfort_dieback with cancel_path = NULL never polls the filesystem", {
  skip_if_terra_write_broken()   # clustering post-process writes a TIF (runner anomaly)
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)

  n_polls <- 0L
  testthat::local_mocked_bindings(
    .cancel_flag_exists = function(path) {
      n_polls <<- n_polls + 1L
      FALSE
    })

  res <- run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                               s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
                               cancel_path = NULL)
  expect_equal(res$status, "completed")
  expect_identical(n_polls, 0L)   # historical path, zero fs calls
})

test_that("a flag present at entry is disarmed and the RECONFORT run goes to the end", {
  skip_if_terra_write_broken()   # clustering post-process writes a TIF (runner anomaly)
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)

  flag <- withr::local_tempfile(fileext = ".flag")
  file.create(flag)              # leftover the caller forgot to clear

  expect_warning(
    res <- run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                                 s2_year = 2024L, tiles = "T31UDP",
                                 quiet = TRUE, cancel_path = flag),
    "already present at entry")
  expect_equal(res$status, "completed")
})

test_that("a flag raised mid-run cancels at the next phase boundary", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)

  flag   <- withr::local_tempfile(fileext = ".flag")
  phases <- character(0)
  events <- list()
  cb <- function(p) {
    events[[length(events) + 1L]] <<- p
    if (identical(p$current, "reconfort:phase")) {
      phases[[length(phases) + 1L]] <<- p$phase_name
      # The user clicks "stop" while the mask phase runs.
      if (identical(p$phase_name, "mask")) file.create(flag)
    }
  }

  res <- run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                               s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
                               cancel_path = flag, progress_callback = cb)

  expect_equal(res$status, "cancelled")
  expect_equal(res$phase, "mask")           # last phase that completed
  # The run stopped there: "tiles" and everything after never started.
  expect_equal(phases, c("env", "model", "mask"))
  # IOTA2 was never invoked.
  expect_null(calls$script)

  currents <- vapply(events,
                     function(e) if (is.null(e$current)) "" else e$current,
                     character(1))
  expect_true("reconfort:cancelled" %in% currents)
  ev <- events[[which(currents == "reconfort:cancelled")[1]]]
  expect_identical(ev$phase_name, "mask")
  expect_identical(ev$completed, 3L)         # env, model, mask
})

test_that("a cancelled run keeps its working directory even with keep_workdir = FALSE", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)

  flag <- withr::local_tempfile(fileext = ".flag")
  cb <- function(p) {
    if (identical(p$current, "reconfort:phase") &&
        identical(p$phase_name, "ingest")) file.create(flag)
  }

  res <- run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                               s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
                               keep_workdir = FALSE, cancel_path = flag,
                               progress_callback = cb)

  expect_equal(res$status, "cancelled")
  expect_equal(res$phase, "ingest")
  # Whatever the ingest produced survives — cancelling must not cost as
  # much as failing (the scenes are re-read by a skip_ingest re-run).
  expect_true(dir.exists(res$workdir))
  expect_true(dir.exists(file.path(res$workdir, "s2_download", "extracted",
                                   "T31UDP")))
})

test_that("a malformed cancel_path reads as 'no cancel', never as an error", {
  skip_if_terra_write_broken()   # clustering post-process writes a TIF (runner anomaly)
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)

  bad <- file.path(tempfile(), "nope", "reconfort_cancel.flag")
  res <- run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                               s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
                               cancel_path = bad)
  expect_equal(res$status, "completed")
})

# --- garde-fous du workdir (audit 1.0, sécurité) ---------------------------

test_that(".reconfort_check_zone_id only accepts strictly positive integers", {
  expect_identical(.reconfort_check_zone_id(7L), 7L)
  expect_identical(.reconfort_check_zone_id(7), 7L)
  expect_identical(.reconfort_check_zone_id("12"), 12L)
  for (bad in list("../../etc", "1/../..", "1 ", 0L, -3L, 1.5, NA, NA_integer_,
                   c(1L, 2L), integer(0), list(1L), TRUE, 1e12, "007")) {
    expect_error(.reconfort_check_zone_id(bad), "strictly positive integer")
  }
})

test_that("run_reconfort_dieback rejects a path-like zone_id or tile before touching disk", {
  con <- local_con()
  cache <- withr::local_tempdir()
  expect_error(
    run_reconfort_dieback(con = con, zone_id = "../..", cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE),
    "strictly positive integer")
  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "../../x", quiet = TRUE),
    "MGRS")
  expect_length(list.files(cache, all.files = TRUE, no.. = TRUE), 0L)
})

test_that("a failed run with keep_workdir = FALSE never deletes a pre-existing output_dir", {
  con <- local_con()
  cache <- withr::local_tempdir()
  # output_dir préexistant ET égal au cache : l'ancien code l'effaçait.
  writeLines("precious", file.path(cache, "keep_me.txt"))
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls, exit = 1L)
  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
                          output_dir = cache, keep_workdir = FALSE),
    "RECONFORT dieback run failed")
  expect_true(file.exists(file.path(cache, "keep_me.txt")))
  # Le verrou est rendu même en cas d'échec.
  expect_false(file.exists(file.path(cache, ".lock")))
})

test_that("a failed run with keep_workdir = FALSE removes the default workdir it created", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls, exit = 1L)
  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
                          keep_workdir = FALSE),
    "RECONFORT dieback run failed")
  expect_false(dir.exists(file.path(cache, "reconfort", "run_z1_S22024")))
  expect_true(dir.exists(cache))
})

test_that(".reconfort_workdir_removable needs the marker and spares cache_dir and its ancestors", {
  root <- withr::local_tempdir()
  cache <- file.path(root, "proj", "cache")
  dir.create(cache, recursive = TRUE)
  wd <- file.path(cache, "reconfort", "run_z1_S22024")
  # Sans marqueur : jamais.
  dir.create(wd, recursive = TRUE)
  expect_false(.reconfort_workdir_removable(wd, cache))
  .reconfort_claim_workdir(wd, adopt = TRUE)
  expect_true(.reconfort_workdir_removable(wd, cache))
  # Marqueur posé sur le cache lui-même ou un ancêtre : jamais.
  for (d in c(cache, dirname(cache), root)) {
    .reconfort_claim_workdir(d, adopt = TRUE)
    expect_false(.reconfort_workdir_removable(d, cache))
  }
  # Un output_dir préexistant n'est pas adopté.
  other <- file.path(root, "other")
  dir.create(other)
  expect_false(.reconfort_claim_workdir(other, adopt = FALSE))
  expect_false(.reconfort_workdir_removable(other, cache))
})

test_that("the workdir lock refuses a live holder and replaces a stale one", {
  skip_on_os("windows")
  con <- local_con()
  cache <- withr::local_tempdir()
  wd <- file.path(cache, "reconfort", "run_z1_S22024")
  dir.create(wd, recursive = TRUE)

  # Détenteur vivant : un `sleep` lancé pour l'occasion.
  pid <- as.integer(system("sleep 60 > /dev/null 2>&1 & echo $!", intern = TRUE))
  withr::defer(tools::pskill(pid))
  writeLines(as.character(pid), file.path(wd, ".lock"))
  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE),
    "in use by")
  expect_identical(readLines(file.path(wd, ".lock")), as.character(pid))

  # Verrou périmé (processus terminé) : repris, puis rendu en fin de run.
  dead <- as.integer(system("sh -c 'echo $$'", intern = TRUE))
  writeLines(as.character(dead), file.path(wd, ".lock"))
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls, exit = 1L)
  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE),
    "RECONFORT dieback run failed")
  expect_false(file.exists(file.path(wd, ".lock")))
})

test_that("run_reconfort_dieback guards the s2_year season", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  seen_trigger <- NULL
  testthat::local_mocked_bindings(
    .reconfort_today = function() as.Date("2024-07-01"),
    # Capture la date de déclenchement des alertes, sans clustering réel.
    .postprocess_reconfort_rasters = function(rasters, species, trigger_date, ...) {
      seen_trigger <<- trigger_date
      NULL
    }
  )

  # Année future : aucune donnée Sentinel-2, refus net.
  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2025L, tiles = "T31UDP", quiet = TRUE),
    "future")

  # Saison en cours (fenêtre v3 close le 29 octobre) : avertissement, et des
  # alertes jamais datées dans le futur (date_to = 2024-12-31 par défaut).
  # (le mock ne pose aucune scène : la phase persist avertit aussi.)
  warns <- character(0)
  res <- withCallingHandlers(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE),
    warning = function(w) {
      warns <<- c(warns, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
  expect_true(any(grepl("incomplete", warns)))
  expect_equal(res$status, "completed")
  expect_identical(seen_trigger, as.Date("2024-07-01"))
})

# --- audit 1.0, constats mineurs ------------------------------------------

# Evalue `expr` en collectant ses avertissements (le mock ne pose aucune
# scene : la phase persist avertit aussi, en plus de celui qu'on teste).
collect_warnings <- function(expr) {
  warns <- character(0)
  withCallingHandlers(expr, warning = function(w) {
    warns <<- c(warns, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  warns
}

test_that("run_meta.json reste un marqueur de fin quand la serialisation echoue", {
  # La remise a zero d'un run termine repose sur final/run_meta.json : une
  # ecriture best-effort ratee en silence laissait le run suivant resservir
  # l'ancienne mosaique sous -restart.
  wd <- withr::local_tempdir()
  final <- file.path(wd, "results", "iota2_results_classif_labels-z1-S2_2024", "final")
  dir.create(final, recursive = TRUE)
  testthat::local_mocked_bindings(
    write_json = function(...) stop("objet non serialisable"),
    .package = "jsonlite")

  expect_warning(
    .reconfort_write_run_meta(file.path(final, "run_meta.json"), list(a = 1)),
    "run_meta")
  expect_true(file.exists(file.path(final, "run_meta.json")))
  expect_true(.reconfort_reset_finished_results(wd, "z1", 2024L, quiet = TRUE))
})

test_that("le defaut #11 est sonde aussi sans decoupage AOI", {
  skip_if_terra_write_broken()
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  testthat::local_mocked_bindings(.reconfort_chunk_mask_fixed = function(...) FALSE)

  # tiles= fourni, pas d'AOI -> pas de decoupage ; iota2 non patche : les
  # 200 chunks par defaut font avorter OTB sur le chunk 0.
  warns <- collect_warnings(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE))
  expect_true(any(grepl("defect #11", warns)))
  expect_true(any(grepl('^number_of_chunks="1"', calls$cfg)))
})

test_that("un nombre de chunks explicite sur iota2 non patche est signale", {
  skip_if_terra_write_broken()
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  testthat::local_mocked_bindings(.reconfort_chunk_mask_fixed = function(...) FALSE)

  warns <- collect_warnings(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
                          number_of_chunks = 8L))
  expect_true(any(grepl("defect #11", warns)))
  # Valeur explicite respectee.
  expect_true(any(grepl('^number_of_chunks="8"', calls$cfg)))
})

test_that("skip_ingest = TRUE refuse des dossiers extraits absents ou vides", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)

  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
                          skip_ingest = TRUE),
    "skip_ingest")
  expect_null(calls$cfg)   # IOTA2 jamais lance

  # Dossier present mais vide : meme refus.
  wd <- file.path(cache, "reconfort", "run_z1_S22024")
  dir.create(file.path(wd, "s2_download", "extracted", "T31UDP"), recursive = TRUE)
  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE,
                          skip_ingest = TRUE),
    "skip_ingest")
  expect_null(calls$cfg)
})

test_that("reconfort_reprise_possible() : coherence avec la garde du pipeline : un FALSE de scenes est refuse en skip_ingest", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  wd <- file.path(cache, "wd")
  dir.create(file.path(wd, "s2_download", "extracted", "T31UDP"), recursive = TRUE)
  # Run de 2024 present : seules les scenes decident du verdict.
  f <- file.path(wd, "results", "iota2_results_classif_labels-z1-S2_2024", "final")
  dir.create(f, recursive = TRUE)
  jsonlite::write_json(list(run_id = "20240701T000000", s2_year = 2024L),
                       file.path(f, "run_meta.json"), auto_unbox = TRUE)
  lance <- function() run_reconfort_dieback(
    con = con, zone_id = 1L, cache_dir = cache, s2_year = 2024L, tiles = "T31UDP",
    quiet = TRUE, skip_ingest = TRUE, output_dir = wd)

  # Tuile vide : la fonction dit FALSE et le pipeline refuse.
  expect_false(as.logical(reconfort_reprise_possible(wd, 2024, tiles = "T31UDP")))
  expect_error(lance(), "skip_ingest")
  expect_null(calls$cfg)

  # Tuile absente : meme verdict des deux cotes.
  unlink(file.path(wd, "s2_download", "extracted", "T31UDP"), recursive = TRUE)
  expect_false(as.logical(reconfort_reprise_possible(wd, 2024, tiles = "T31UDP")))
  expect_error(lance(), "skip_ingest")

  # Scene presente : la fonction dit TRUE, le pipeline
  # franchit la garde (aucune erreur "skip_ingest").
  d <- file.path(wd, "s2_download", "extracted", "T31UDP")
  dir.create(d, recursive = TRUE); file.create(file.path(d, "scene.tif"))
  expect_true(reconfort_reprise_possible(wd, 2024, tiles = "T31UDP"))
  res <- tryCatch(lance(), error = function(e) e)
  if (inherits(res, "error")) {
    expect_false(grepl("skip_ingest", conditionMessage(res)))
  } else {
    expect_false(identical(res$status, "failed_guard"))
  }
})

test_that("skip_ingest = TRUE : le dernier run d'une autre annee est refuse, meme annee et sans run_meta acceptes", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  wd <- file.path(cache, "wd")
  d <- file.path(wd, "s2_download", "extracted", "T31UDP")
  dir.create(d, recursive = TRUE); file.create(file.path(d, "scene.tif"))
  lance <- function(...) run_reconfort_dieback(
    con = con, zone_id = 1L, cache_dir = cache, s2_year = 2024L, tiles = "T31UDP",
    quiet = TRUE, skip_ingest = TRUE, output_dir = wd, ...)
  ecrit_run <- function(annee, rid) {
    f <- file.path(wd, "results", sprintf("iota2_results_classif_labels-z1-S2_%d", annee), "final")
    dir.create(f, recursive = TRUE)
    jsonlite::write_json(list(run_id = rid, s2_year = annee),
                         file.path(f, "run_meta.json"), auto_unbox = TRUE)
  }
  # Un run de 2023 : refus, par la meme regle que la fonction.
  ecrit_run(2023L, "20230701T000000")
  expect_false(as.logical(reconfort_reprise_possible(wd, 2024, tiles = "T31UDP")))
  expect_error(lance(), class = "nemeton_reconfort_reprise_autre_annee")
  expect_null(calls$cfg)   # IOTA2 jamais lance
  # Le refus nomme les deux annees.
  msg <- tryCatch(lance(), error = conditionMessage)
  expect_match(msg, "2023"); expect_match(msg, "2024")
  # Un run plus recent de 2024 : la garde est franchie.
  ecrit_run(2024L, "20240701T000000")
  calls$cfg <- NULL
  res <- tryCatch(lance(), error = function(e) e)
  expect_false(rlang::cnd_inherits(res, "nemeton_reconfort_reprise_autre_annee"))
  expect_false(is.null(calls$cfg))   # garde franchie : IOTA2 a ete prepare
  # Sans aucun run_meta : on laisse passer (reprise d'un run interrompu).
  unlink(file.path(wd, "results"), recursive = TRUE)
  calls$cfg <- NULL
  res <- tryCatch(lance(), error = function(e) e)
  expect_false(rlang::cnd_inherits(res, "nemeton_reconfort_reprise_autre_annee"))
  expect_false(is.null(calls$cfg))
  if (inherits(res, "error")) expect_false(grepl("skip_ingest", conditionMessage(res)))
})

test_that("skip_ingest = TRUE sur la voie Sen2Cor : le pipeline n'applique pas le controle d'annee", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  wd <- file.path(cache, "wd")
  f <- file.path(wd, "results", "iota2_results_classif_labels-z1-S2_2023", "final")
  dir.create(f, recursive = TRUE)
  jsonlite::write_json(list(run_id = "20230701T000000", s2_year = 2023L),
                       file.path(f, "run_meta.json"), auto_unbox = TRUE)
  res <- tryCatch(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache, s2_year = 2024L,
                          tiles = "T31UDP", quiet = TRUE, skip_ingest = TRUE,
                          output_dir = wd, source_s2 = "sen2cor"),
    error = function(e) e)
  expect_false(rlang::cnd_inherits(res, "nemeton_reconfort_reprise_autre_annee"))
})

test_that("les defauts #9 / #10 de l'env iota2 sont sondes et signales", {
  skip_on_os("windows")
  d <- withr::local_tempdir()
  fake <- file.path(d, "fake_conda.sh")
  # Faux conda : banner OTB puis l'identifiant d'un defaut restant.
  writeLines(c("#!/bin/sh", "echo '**** OTB environment setup complete ****'",
               "echo '#10'"), fake)
  Sys.chmod(fake, "0755")
  expect_identical(.reconfort_env_defects(fake, "envx"), "#10")
  # Sonde en echec (statut non nul) : rien n'est invente.
  writeLines(c("#!/bin/sh", "echo '#9'", "exit 1"), fake)
  expect_identical(.reconfort_env_defects(fake, "envx"), character())
  expect_identical(.reconfort_env_defects(NULL, "envx"), character())
})

test_that("run_reconfort_dieback avertit quand l'env n'est pas repare (#9/#10)", {
  skip_if_terra_write_broken()
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  testthat::local_mocked_bindings(.reconfort_env_defects = function(...) c("#9", "#10"))

  warns <- collect_warnings(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = cache,
                          s2_year = 2024L, tiles = "T31UDP", quiet = TRUE))
  expect_true(any(grepl("#9", warns) & grepl("#10", warns) &
                    grepl("repair", warns)))
})


# --- Choix de l'acquisition (mission 071) : voie reellement passee a l'ingest -

.aoi_zone_acq <- function() sf::st_sfc(sf::st_polygon(list(rbind(
  c(900000, 6500000), c(900400, 6500000), c(900400, 6500400),
  c(900000, 6500400), c(900000, 6500000)))), crs = 2154)

run_acq <- function(calls, ..., aoi = .aoi_zone_acq()) {
  testthat::local_mocked_bindings(
    .get_zone_aoi = function(con, zone_id) aoi, .env = calls$env)
  run_reconfort_dieback(con = local_con(env = calls$env), zone_id = 7L,
                        cache_dir = withr::local_tempdir(.local_envir = calls$env),
                        s2_year = 2024L, tiles = "T31UDP", binary_mask = FALSE,
                        quiet = TRUE, ...)
}

test_that("acquisition non explicite sans cles THEIA : avertissement puis archive", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "", TLD_SECRET_KEY = "")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  expect_warning(run_acq(calls), "falling back")
  expect_identical(calls$ingest_acq, "archive")
})

test_that("acquisition non explicite avec cles THEIA : voie fenetre", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  run_acq(calls)
  expect_identical(calls$ingest_acq, "fenetre")
})

test_that("acquisition 'fenetre' explicite sans cles : erreur, ingest jamais appele", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "", TLD_SECRET_KEY = "")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  expect_error(run_acq(calls, acquisition = "fenetre"),
               class = "reconfort_fenetre_sans_cles")
  expect_null(calls$ingest_acq)
})

test_that("aoi_crop = FALSE : voie archive, meme avec cles et 'fenetre' explicite", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  run_acq(calls, aoi_crop = FALSE, acquisition = "fenetre")
  expect_identical(calls$ingest_acq, "archive")
  expect_null(calls$ingest_aoi)
})

# --- Voie Sen2Cor (mission 095) : aucun appel conda, THEIA ni GEODES --------

.aoi_sen2cor <- function() {
  sf::st_sfc(sf::st_polygon(list(rbind(c(4.93, 47.21), c(4.97, 47.21), c(4.97, 47.25),
                                       c(4.93, 47.25), c(4.93, 47.21)))), crs = 4326)
}

mock_sen2cor <- function(calls_env) {
  bindings <- list(
    .get_zone_aoi = function(...) .aoi_sen2cor(),
    reconfort_sharkrf_lire = function(...) structure(list(), class = "reconfort_sharkrf"),
    .reconfort_carte_sen2cor = function(aoi, modele, s2_year, final_dir, ...) {
      calls_env$sen2cor <- TRUE
      calls_env$sen2cor_args <- list(...)
      dir.create(final_dir, recursive = TRUE, showWarnings = FALSE)
      f <- function(n) { p <- file.path(final_dir, n); writeLines("x", p); p }
      list(final_dir = final_dir, classif = f("Classif_Seed_0.tif"),
           classif_masked = f(sprintf("Final_Classif_masked_%s.tif", s2_year)),
           probability = f("ProbabilityMap_seed_0.tif"),
           probability_masked = f(sprintf("Final_Proba_map_masked%s.tif", s2_year)),
           continuous_score = f(sprintf("Final_continuous_score_masked%s.tif", s2_year)))
    },
    .postprocess_reconfort_rasters = function(...) NULL,
    .insert_reconfort_alerts = function(...) 0L)
  do.call(testthat::local_mocked_bindings, c(bindings, list(.env = calls_env$env)))
}

test_that("acquisition = 'sen2cor' n'appelle ni conda, ni THEIA, ni GEODES, et marque la sortie", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  testthat::local_mocked_bindings(
    .ensure_reconfort_python = function(...) stop("conda appele"),
    .reconfort_run_py = function(...) stop("IOTA2 appele"),
    reconfort_ingest_s2 = function(...) stop("ingestion THEIA/GEODES appelee"))
  mock_sen2cor(calls)
  res <- run_reconfort_dieback(con = con, zone_id = 3L, cache_dir = cache,
                               s2_year = 2024L, tiles = "T31TFN", quiet = TRUE,
                               acquisition = "sen2cor")
  expect_equal(res$status, "completed")
  expect_true(isTRUE(calls$sen2cor))
  expect_identical(calls$sen2cor_args$correction, "aucune")
  meta <- jsonlite::read_json(res$meta)
  expect_identical(meta$source_reflectances, "sen2cor")
  expect_null(meta$validee)
  expect_identical(meta$mention, nemeton:::.RECONFORT_SEN2COR_MENTION)
})

test_that("correction_sen2cor = 'biais' est transmise, jamais par defaut", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sen2cor(calls)
  run_reconfort_dieback(con = con, zone_id = 3L, cache_dir = cache, s2_year = 2024L,
                        tiles = "T31TFN", quiet = TRUE, acquisition = "sen2cor",
                        correction_sen2cor = "biais")
  expect_identical(calls$sen2cor_args$correction, "biais")
})

.lancer_capturant <- function(expr) {
  ws <- list()
  val <- withCallingHandlers(expr, warning = function(w) {
    ws[[length(ws) + 1L]] <<- w
    invokeRestart("muffleWarning")
  })
  list(val = val, warnings = ws)
}

test_that("fenetre indisponible ET archive en echec : repli Sen2Cor avec les deux causes", {
  con <- local_con()
  cache <- withr::local_tempdir()
  withr::local_envvar(TLD_ACCESS_KEY = "", TLD_SECRET_KEY = "")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  testthat::local_mocked_bindings(
    reconfort_ingest_s2 = function(...) stop("GEODES : compte absent"),
    .reconfort_run_py = function(...) stop("IOTA2 appele"))
  mock_sen2cor(calls)
  out <- .lancer_capturant(run_reconfort_dieback(
    con = con, zone_id = 3L, cache_dir = cache, s2_year = 2024L,
    tiles = "T31TFN", quiet = TRUE))
  expect_true(isTRUE(calls$sen2cor))
  repli <- Filter(function(w) inherits(w, "nemeton_reconfort_repli_sen2cor"), out$warnings)
  expect_length(repli, 1L)
  causes <- jsonlite::read_json(out$val$meta)$causes_repli
  expect_true(nzchar(causes$fenetre))   # THEIA : cles absentes
  expect_true(nzchar(causes$archive))   # GEODES : ingestion en echec
  expect_identical(jsonlite::read_json(out$val$meta)$source_reflectances, "sen2cor")
})

test_that("une seule voie en echec : pas de repli Sen2Cor", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sen2cor(calls)
  # Fenetre indisponible (pas de cles), archive qui marche : on reste sur IOTA2.
  withr::local_envvar(TLD_ACCESS_KEY = "", TLD_SECRET_KEY = "")
  out <- .lancer_capturant(run_reconfort_dieback(
    con = con, zone_id = 3L, cache_dir = cache, s2_year = 2024L,
    tiles = "T31TFN", quiet = TRUE))
  expect_null(calls$sen2cor)
  expect_true(calls$ingest)
  expect_false(any(vapply(out$warnings, inherits, NA, "nemeton_reconfort_repli_sen2cor")))
  # Fenetre en echec (hors indisponibilite du catalogue) avec des cles presentes :
  # aucun repli.
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  testthat::local_mocked_bindings(
    reconfort_ingest_s2 = function(...) stop("THEIA injoignable"))
  expect_error(suppressWarnings(run_reconfort_dieback(
    con = con, zone_id = 4L, cache_dir = cache, s2_year = 2024L,
    tiles = "T31TFN", quiet = TRUE)))
  expect_null(calls$sen2cor)
})

test_that("sans environnement conda, la voie par defaut se replie sur Sen2Cor, la voie imposee echoue", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  testthat::local_mocked_bindings(.ensure_reconfort_python = function(...) stop("no conda"))
  mock_sen2cor(calls)
  out <- .lancer_capturant(run_reconfort_dieback(
    con = con, zone_id = 3L, cache_dir = cache, s2_year = 2024L,
    tiles = "T31TFN", quiet = TRUE))
  expect_true(isTRUE(calls$sen2cor))
  expect_true(any(vapply(out$warnings, inherits, NA, "nemeton_reconfort_repli_sen2cor")))
  calls$sen2cor <- NULL
  expect_error(run_reconfort_dieback(con = con, zone_id = 5L, cache_dir = cache,
                                     s2_year = 2024L, tiles = "T31TFN", quiet = TRUE,
                                     acquisition = "archive"))
  expect_null(calls$sen2cor)
})

# --- Repli THEIA -> GEODES (mission 089) ------------------------------------

# Simule la sonde du catalogue : `statut` HTTP (NA = delai/connexion), sans reseau
# et sans attente entre les deux essais.
mock_sonde <- function(calls_env, statut, cause = NA_character_) {
  testthat::local_mocked_bindings(
    .reconfort_stac_sonde_une = function(url, timeout = 15L) {
      calls_env$sondes <- (calls_env$sondes %||% 0L) + 1L
      list(statut = statut, cause = cause)
    },
    .reconfort_stac_pause = function(...) invisible(NULL),
    .env = calls_env$env)
}

test_that("STAC en delai depasse : avertissement de repli, ingest en archive (089 cas 1)", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sonde(calls, NA_integer_, "Timeout was reached [api.stac.teledetection.fr]")
  out <- .lancer_capturant(run_acq(calls))
  expect_identical(calls$ingest_acq, "archive")
  expect_identical(calls$sondes, 2L)  # une nouvelle tentative
  repli <- Filter(function(w) inherits(w, "nemeton_reconfort_repli_archive"), out$warnings)
  expect_length(repli, 1L)
  expect_match(conditionMessage(repli[[1]]), "Timeout was reached", fixed = TRUE)
  expect_match(conditionMessage(repli[[1]]), "GEODES archives", fixed = TRUE)
  meta <- jsonlite::read_json(out$val$meta)
  expect_identical(meta$acquisition, "archive")
  expect_match(meta$causes_repli$fenetre, "unavailable")
})

test_that("STAC en 503 : repli sur l'archive (089 cas 2)", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sonde(calls, 503L)
  out <- .lancer_capturant(run_acq(calls))
  expect_identical(calls$ingest_acq, "archive")
  repli <- Filter(function(w) inherits(w, "nemeton_reconfort_repli_archive"), out$warnings)
  expect_length(repli, 1L)
  expect_match(conditionMessage(repli[[1]]), "HTTP 503", fixed = TRUE)
})

test_that("STAC en 401/403 : erreur claire, pas de repli, ingest jamais appele (089 cas 3)", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  for (st in c(401L, 403L)) {
    calls <- new.env(); calls$env <- environment()
    mock_pipeline(calls)
    mock_sonde(calls, st)
    expect_error(run_acq(calls), class = "nemeton_reconfort_stac_refuse")
    expect_null(calls$ingest_acq)
    expect_identical(calls$sondes, 1L)  # pas de nouvelle tentative sur un refus
  }
})

test_that("voie fenetre imposee + STAC injoignable : erreur nemeton_reconfort_stac_indisponible (089 cas 4)", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sonde(calls, NA_integer_, "Timeout was reached")
  expect_error(run_acq(calls, acquisition = "fenetre"),
               class = "nemeton_reconfort_stac_indisponible")
  expect_null(calls$ingest_acq)
})

test_that("STAC joignable : voie fenetre, aucun avertissement de repli (089 cas 5)", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sonde(calls, 200L)
  out <- .lancer_capturant(run_acq(calls))
  expect_identical(calls$ingest_acq, "fenetre")
  expect_identical(calls$sondes, 1L)
  expect_false(any(vapply(out$warnings, inherits, NA, "nemeton_reconfort_repli_archive")))
  meta <- jsonlite::read_json(out$val$meta)
  expect_identical(meta$acquisition, "fenetre")
  expect_null(meta$causes_repli)
})

test_that("catalogue lache en cours d'ingest : repli archive, ou erreur lisible si fenetre imposee", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  vus <- character()
  testthat::local_mocked_bindings(
    reconfort_ingest_s2 = function(aoi = NULL, tiles = NULL, s2_root, acquisition = NA_character_, ...) {
      vus <<- c(vus, acquisition)
      if (identical(acquisition, "fenetre")) {
        rlang::abort("search failed", class = "httr2_failure")
      }
      ex <- file.path(s2_root, "extracted", tiles)
      for (e in ex) dir.create(e, recursive = TRUE, showWarnings = FALSE)
      list(tiles = tiles, s2_root = s2_root, extracted = ex)
    })
  out <- .lancer_capturant(run_acq(calls))
  expect_identical(vus, c("fenetre", "archive"))
  expect_true(any(vapply(out$warnings, inherits, NA, "nemeton_reconfort_repli_archive")))
  expect_identical(jsonlite::read_json(out$val$meta)$acquisition, "archive")
  expect_error(run_acq(calls, acquisition = "fenetre"),
               class = "nemeton_reconfort_stac_indisponible")
})

test_that("THEIA indisponible puis GEODES en echec : Sen2Cor, causes dans l'ordre THEIA puis GEODES", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sen2cor(calls)
  mock_sonde(calls, 503L)
  testthat::local_mocked_bindings(
    reconfort_ingest_s2 = function(...) stop("GEODES : compte absent"))
  out <- .lancer_capturant(run_reconfort_dieback(
    con = local_con(), zone_id = 3L, cache_dir = withr::local_tempdir(),
    s2_year = 2024L, tiles = "T31TFN", quiet = TRUE))
  expect_true(isTRUE(calls$sen2cor))
  expect_true(any(vapply(out$warnings, inherits, NA, "nemeton_reconfort_repli_archive")))
  expect_true(any(vapply(out$warnings, inherits, NA, "nemeton_reconfort_repli_sen2cor")))
  meta <- jsonlite::read_json(out$val$meta)
  expect_identical(names(meta$causes_repli), c("fenetre", "archive"))
  expect_identical(meta$acquisition, "sen2cor")
})

test_that("la sonde STAC distingue delai, 5xx, 401/403 et reponse normale (httr2 simule)", {
  testthat::local_mocked_bindings(.theia_stac_api = function(...) "https://stac.exemple.test/api/")
  sonde_avec <- function(rep) {
    httr2::with_mocked_responses(function(req) rep, 
      .reconfort_stac_sonde(timeout = 1L, essais = 2L, pause = 0))
  }
  r <- sonde_avec(httr2::response(status_code = 200L))
  expect_identical(r$etat, "ok"); expect_identical(r$hote, "stac.exemple.test")
  expect_identical(sonde_avec(httr2::response(status_code = 503L))$etat, "indisponible")
  expect_identical(sonde_avec(httr2::response(status_code = 429L))$etat, "indisponible")
  expect_identical(sonde_avec(httr2::response(status_code = 401L))$etat, "refuse")
  expect_identical(sonde_avec(httr2::response(status_code = 403L))$etat, "refuse")
  expect_identical(sonde_avec(httr2::response(status_code = 404L))$etat, "ok")
  # Delai depasse : la requete simulee leve une erreur de connexion.
  to <- httr2::with_mocked_responses(
    function(req) rlang::abort("Timeout was reached [stac.exemple.test]"),
    .reconfort_stac_sonde(timeout = 1L, essais = 2L, pause = 0))
  expect_identical(to$etat, "indisponible")
  expect_match(to$cause, "Timeout was reached")
})

test_that("la classification des erreurs d'une recherche STAC", {
  e5 <- structure(class = c("httr2_http_503", "httr2_http", "httr2_error", "rlang_error", "error", "condition"),
                  list(message = "HTTP 503", resp = httr2::response(status_code = 503L)))
  e4 <- structure(class = c("httr2_http_403", "httr2_http", "httr2_error", "rlang_error", "error", "condition"),
                  list(message = "HTTP 403", resp = httr2::response(status_code = 403L)))
  ef <- structure(class = c("httr2_failure", "httr2_error", "rlang_error", "error", "condition"),
                  list(message = "Timeout was reached"))
  expect_identical(.reconfort_stac_classer_erreur(e5), "indisponible")
  expect_identical(.reconfort_stac_classer_erreur(e4), "refuse")
  expect_identical(.reconfort_stac_classer_erreur(ef), "indisponible")
  expect_identical(.reconfort_stac_classer_erreur(simpleError("autre")), "autre")
  # Erreur emboitee (cli_abort(parent = )).
  emb <- structure(class = c("rlang_error", "error", "condition"),
                   list(message = "wrap", parent = ef))
  expect_identical(.reconfort_stac_classer_erreur(emb), "indisponible")
})

# --- Retrocompatibilite (mission 096) : sans `source_s2`, rien ne bouge ------

# Cles de `run_meta.json` d'un run sans `source_s2`, telles qu'origin/main
# (2fae116, 089 et 095 comprises) les ecrit. `acquisition` et `causes_repli`
# viennent de la 089 ; aucune cle de la 096. Seul ecart voulu avec origin/main :
# `validee` (095) est supprime, decision de Pascal du 2026-11-27.
.cles_run_meta_main <- c(
  "tool", "status", "zone_id", "run_id", "tiles", "s2_year", "date_from",
  "date_to", "v_model", "species", "n_classes", "masked", "mask", "env",
  "scheduler_type", "rasters", "n_alerts", "features_bundle", "elapsed_sec",
  "generated_at", "acquisition")
.cles_096 <- c("source_s2", "source_s2_demandee", "calee_sur", "repli_sen2cor",
               "cause_repli", "mention_source", "validee")

# Lance `f()` en notant tous les avertissements (classes et messages).
.noter_avertissements <- function(f) {
  cl <- character(0); msgs <- character(0)
  res <- withCallingHandlers(f(),
    warning = function(w) {
      cl <<- c(cl, class(w)); msgs <<- c(msgs, conditionMessage(w))
      invokeRestart("muffleWarning")
    })
  list(res = res, classes = cl, messages = msgs)
}

test_that("RECONFORT sans source_s2 (voie fenetre) : memes cles qu'origin/main, aucun avertissement 096", {
  skip_if_terra_write_broken()
  withr::local_envvar(TLD_ACCESS_KEY = "a", TLD_SECRET_KEY = "b")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  out <- .noter_avertissements(function() run_acq(calls))
  expect_identical(calls$ingest_acq, "fenetre")
  expect_false(any(grepl("^nemeton_s2_", out$classes)))
  meta <- jsonlite::read_json(out$res$meta)
  expect_setequal(names(meta), .cles_run_meta_main)
  expect_false(any(.cles_096 %in% names(meta)))
  expect_identical(meta$acquisition, "fenetre")
  expect_identical(meta$tool, "reconfort")
})

test_that("RECONFORT acquisition = 'sen2cor' explicite, sans source_s2 : le comportement d'origin/main", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sen2cor(calls)
  msgs <- character(0)
  out <- .noter_avertissements(function() {
    withCallingHandlers(
      run_reconfort_dieback(con = con, zone_id = 3L, cache_dir = cache,
                            s2_year = 2024L, tiles = "T31TFN", quiet = TRUE,
                            acquisition = "sen2cor"),
      message = function(m) {
        msgs <<- c(msgs, conditionMessage(m)); invokeRestart("muffleMessage")
      })
  })
  # Un seul cli_alert_warning (un message), aucune condition `warning` de la 096.
  expect_false(any(grepl("^nemeton_s2_", out$classes)))
  expect_false(any(grepl("calibrated", out$messages)))
  expect_equal(sum(grepl("indicative|not validated|Sen2Cor", msgs, ignore.case = TRUE)), 1L)
  meta <- jsonlite::read_json(out$res$meta)
  expect_setequal(names(meta), c(.cles_run_meta_main, "source_reflectances",
                                 "mention", "correction_sen2cor"))
  expect_false(any(.cles_096 %in% names(meta)))
  expect_identical(meta$source_reflectances, "sen2cor")
  expect_identical(meta$mention, nemeton:::.RECONFORT_SEN2COR_MENTION)
  expect_identical(meta$acquisition, "sen2cor")
})

test_that("RECONFORT : source_s2 explicite avertit et inscrit la source ; `demandee` ne dit jamais theia sans demande", {
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sen2cor(calls)
  out <- NULL
  expect_warning(
    out <- run_reconfort_dieback(con = con, zone_id = 3L, cache_dir = cache,
                                 s2_year = 2024L, tiles = "T31TFN", quiet = TRUE,
                                 source_s2 = "sen2cor"),
    class = "nemeton_s2_source_non_calee")
  meta <- jsonlite::read_json(out$meta)
  expect_identical(meta$source_s2, "sen2cor")
  expect_identical(meta$source_s2_demandee, "sen2cor")
  expect_identical(meta$calee_sur, "theia")
  expect_false(isTRUE(meta$repli_sen2cor))
  expect_null(meta$validee)
  expect_false(is.null(meta$mention_source))
})

test_that("RECONFORT avec source_s2 : sorties sous reconfort_<source>, temoin ecrit ; sans : ancien chemin", {
  withr::local_options(nemeton.dossiers_par_source = TRUE)
  skip_if_terra_write_broken()
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  res <- run_reconfort_dieback(con = con, zone_id = 7L, cache_dir = cache,
    s2_year = 2024L, tiles = "T31UDP", quiet = TRUE, source_s2 = "theia",
    keep_workdir = TRUE)
  expect_true(startsWith(res$workdir, file.path(cache, "reconfort_theia", "reconfort")))
  expect_gt(length(Sys.glob(file.path(cache, "reconfort_theia", "zone_7", "reconfort_run_*.json"))), 0L)
  expect_false(dir.exists(file.path(cache, "zone_7")))
  r <- reconfort_resultat_existant(cache, 7, 2024)
  expect_identical(r$source, "theia")
  expect_identical(reconfort_resultat_existant(cache, 7, 2024, "theia")$run_id, res$run_id)
  expect_null(reconfort_resultat_existant(cache, 7, 2024, "sen2cor"))
  expect_equal(nrow(suppressWarnings(reconfort_cache_manifest(cache, 7, source_s2 = "theia"))) > 0, TRUE)

  cache2 <- withr::local_tempdir()
  res2 <- run_reconfort_dieback(con = con, zone_id = 7L, cache_dir = cache2,
    s2_year = 2024L, tiles = "T31UDP", quiet = TRUE, keep_workdir = TRUE)
  expect_true(startsWith(res2$workdir, file.path(cache2, "reconfort")))
  expect_true(dir.exists(file.path(cache2, "zone_7")))
  expect_false(dir.exists(file.path(cache2, "reconfort_theia")))
})

test_that("RECONFORT avec source_s2, interrupteur eteint : disposition de 2026.11.49, rien de nouveau ecrit", {
  skip_if_terra_write_broken()
  expect_false(s2_dossiers_par_source())
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  res <- run_reconfort_dieback(con = con, zone_id = 7L, cache_dir = cache,
    s2_year = 2024L, tiles = "T31UDP", quiet = TRUE, source_s2 = "theia",
    keep_workdir = TRUE)
  expect_true(startsWith(res$workdir, file.path(cache, "reconfort", "run_z7")))
  expect_true(dir.exists(file.path(cache, "zone_7")))
  expect_length(Sys.glob(file.path(cache, "zone_7", "reconfort_run_*.json")), 0L)
  expect_false(dir.exists(file.path(cache, "reconfort_theia")))
  expect_false(dir.exists(file.path(cache, "reconfort_sen2cor")))
  # `run_meta.json` garde la source (mission 096), le dossier non
  expect_identical(jsonlite::read_json(res$meta)$source_s2, "theia")
  expect_gt(nrow(suppressWarnings(reconfort_cache_manifest(cache, 7, source_s2 = "theia"))), 0L)
})

test_that("RECONFORT Sen2Cor, interrupteur allume : cache de bandes commun `sentinel2_sen2cor` (M4)", {
  withr::local_options(nemeton.dossiers_par_source = TRUE)
  skip_if_terra_write_broken()
  con <- local_con()
  base <- withr::local_tempdir()
  cache <- file.path(base, "cache", "layers", "reconfort"); dir.create(cache, recursive = TRUE)
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  mock_sen2cor(calls)
  suppressWarnings(run_reconfort_dieback(con = con, zone_id = 3L, cache_dir = cache, s2_year = 2024L,
                        tiles = "T31TFN", quiet = TRUE, acquisition = "sen2cor",
                        source_s2 = "sen2cor"))
  expect_identical(calls$sen2cor_args$s2_cache_dir,
                   file.path(base, "cache", "layers", "sentinel2_sen2cor"))
  expect_true(dir.exists(file.path(base, "cache", "layers", "reconfort_sen2cor", "zone_3")))
  # un cache explicite prend le suffixe de la source ; interrupteur eteint : tel quel
  suppressWarnings(run_reconfort_dieback(con = con, zone_id = 3L, cache_dir = cache, s2_year = 2024L,
                        tiles = "T31TFN", quiet = TRUE, acquisition = "sen2cor",
                        source_s2 = "sen2cor", s2_cache_dir = file.path(base, "mon_cache")))
  expect_identical(calls$sen2cor_args$s2_cache_dir, file.path(base, "mon_cache_sen2cor"))
  withr::local_options(nemeton.dossiers_par_source = FALSE)
  suppressWarnings(run_reconfort_dieback(con = con, zone_id = 3L, cache_dir = cache, s2_year = 2024L,
                        tiles = "T31TFN", quiet = TRUE, acquisition = "sen2cor",
                        source_s2 = "sen2cor", s2_cache_dir = file.path(base, "mon_cache")))
  expect_identical(calls$sen2cor_args$s2_cache_dir, file.path(base, "mon_cache"))
})

test_that("RECONFORT repli de voie THEIA -> Sen2Cor : le final/ est copie dans reconfort_sen2cor, celui de reconfort_theia est ecarte (M2)", {
  withr::local_options(nemeton.dossiers_par_source = TRUE)
  skip_if_terra_write_broken()
  con <- local_con()
  cache <- withr::local_tempdir()
  withr::local_envvar(TLD_ACCESS_KEY = "", TLD_SECRET_KEY = "")
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  testthat::local_mocked_bindings(
    reconfort_ingest_s2 = function(...) stop("GEODES : compte absent"),
    .reconfort_run_py = function(...) stop("IOTA2 appele"))
  mock_sen2cor(calls)
  out <- .lancer_capturant(run_reconfort_dieback(
    con = con, zone_id = 3L, cache_dir = cache, s2_year = 2024L,
    tiles = "T31TFN", quiet = TRUE, source_s2 = "theia"))
  res <- out$val
  expect_identical(jsonlite::read_json(res$meta)$source_s2, "sen2cor")
  # dossier de travail : la source prevue ; resultats et copie du final/ : la source effective
  expect_true(startsWith(res$workdir, file.path(cache, "reconfort_theia", "reconfort")))
  expect_true(dir.exists(file.path(cache, "reconfort_sen2cor", "zone_3")))
  expect_length(Sys.glob(file.path(cache, "reconfort_sen2cor", "zone_3", "reconfort_run_*.json")), 1L)
  copie <- file.path(cache, "reconfort_sen2cor", "reconfort", basename(res$workdir), "results",
                     "iota2_results_classif_labels-z3-S2_2024", "final")
  expect_true(file.exists(file.path(copie, "run_meta.json")))
  expect_true(file.exists(file.path(copie, "Classif_Seed_0.tif")))
  expect_true(file.exists(file.path(res$rasters$final_dir, "run_meta.json")))   # l'original reste
  # lecteurs : la source THEIA ne voit pas le final/ qui contredit, la source Sen2Cor voit la copie
  expect_equal(nrow(suppressWarnings(reconfort_cache_manifest(cache, 3, source_s2 = "theia"))), 0L)
  m <- suppressWarnings(reconfort_cache_manifest(cache, 3, source_s2 = "sen2cor"))
  expect_gt(nrow(m), 0L)
  expect_true(all(startsWith(m$path, copie)))
  expect_identical(attr(suppressWarnings(reconfort_cache_manifest(cache, 3)), "source_s2"), "sen2cor")
  r <- reconfort_resultat_existant(cache, 3, 2024)
  expect_identical(r$source, "sen2cor")
  expect_identical(r$run_id, res$run_id)
})

test_that("la voie iota2 ecrit run_meta.json sans cle moteur", {
  skip_if_terra_write_broken()
  con <- local_con()
  cache <- withr::local_tempdir()
  calls <- new.env(); calls$env <- environment()
  mock_pipeline(calls)
  res <- suppressWarnings(run_reconfort_dieback(
    con = con, zone_id = 7L, cache_dir = cache, s2_year = 2024L,
    tiles = "T31UDP", quiet = TRUE))
  expect_false("moteur" %in% names(jsonlite::fromJSON(res$meta)))
})
