# ============================================================
# reconfort_pipeline.R — RECONFORT dieback orchestration (L2b.3)
# ------------------------------------------------------------
# `run_reconfort_dieback()` ties the L1/L2a/L2b.1/L2b.2 pieces into a
# single end-to-end run: locate the conda/IOTA2 env, fetch the RF model
# and the broadleaf mask, resolve the AOI to MGRS tile(s), ingest the
# Sentinel-2 archives, then drive the vendored IOTA2 map-production
# (sampling + classification subprocess x2 + OSO masking + continuous
# score). It returns the result raster paths and a `run_meta.json`.
#
# The post-process -> `alert` table (patch centroids, confidence_class,
# stress_index = continuous score) stays in lot L3, NOT here.
#
# Staging note: the upstream `run_map_production_reconfort.py` chdir's
# to its own directory and writes `results/` + `generated_config_files/`
# there. To keep the installed package read-only, every run stages a
# self-contained working copy of the vendored glue (scripts + `iota2/`
# subtree + model + mask + a year-partitioned S2 view) under
# `cache_dir`, and runs from there.
#
# Real IOTA2 execution needs the conda env + a GEODES account + tens of
# GB of S2 + OTB/Shark (batch-heavy) — opt-in, never in CI.
# ============================================================


# Rows of the AOI raster per IOTA2 chunk. Chunking is what caps the peak
# memory of the classification: a single chunk materialises the whole
# multi-date feature stack (every gap-filled date x CRswir/CRre) plus the
# unpacked SharkRF model at once — > 20 GB on a 930x952 AOI, enough for
# systemd-oomd to kill the R session (2026-07-13). At ~240 rows the same run
# peaks at 13.4 GB.
.RECONFORT_ROWS_PER_CHUNK <- 240L

# Peak memory follows the chunk's AREA, not its height: 240 rows of a 930-column
# AOI and 240 rows of a 1160-column one are not the same chunk, and holding the
# ROW count fixed silently inflated the chunk by 15 % on the wider AOI. Hence
# the two constants below, which express the bound in pixels.

# Fraction of the memory ceiling a single chunk is allowed to reach. The 240-row
# calibration was measured at a 13.4 GB peak, which is ABOVE the 12 GB ceiling
# `.memory_ceiling()` computes on the reference workstation: the chunker's
# target and the ceiling were never reconciled, and the two only coexisted
# because no run had yet come close.
#
# One did, on 2026-09-03 (Couchey, zone 49, AOI 1160 x 886 -> 4 chunks of 221
# rows). Chunk 2 finished at an 11.46 GB peak; chunk 0 started 7 s later, while
# dask still held 6.56 GiB of "unmanaged" memory it had not returned to the OS,
# and the scope was OOM-killed:
#
#   run-r459be71b….scope: Failed with result 'oom-kill'
#   run-r459be71b….scope: Consumed 32min 52s CPU time, 11.5G memory peak
#
# 0.5 GB of headroom under a 12 G ceiling is not headroom. Hence a chunk budget
# expressed as a fraction of the ceiling rather than a fixed row count.
#
# WHAT THE VALIDATION RUN MEASURED (2026-09-03, same AOI, same 203 scenes)
# ------------------------------------------------------------------------
# Re-run under this rule: 7 chunks of 127 rows, peak 10 250 MB, no OOM, chain
# complete in 14.9 min. Two points on the same AOI now:
#
#   1160 x 221 = 256 360 px  ->  11 457 MB   (died)
#   1160 x 127 = 147 320 px  ->  10 250 MB   (survived)
#
# which fit peak ~= 8.42 GiB + 11.1 kB/px. So the peak is mostly a FIXED cost —
# the unpacked SharkRF model and the per-tile gap-filled stack — and only
# marginally proportional to the chunk. Halving the chunk bought 1.2 GB, not
# half the peak.
#
# Two consequences worth stating rather than rediscovering:
#   * chunking cannot take the peak below ~8.4 GiB. A ceiling near that figure
#     cannot be met by any chunk count; the levers are then fewer dates, a
#     smaller AOI, or a higher ceiling.
#   * the fraction and the per-pixel figure below are a conservative SIZING
#     RULE, not that fitted law. They are kept as they are because they are what
#     produced the validated configuration (7 chunks, 10.25 GB under 12 G, 1.75
#     GB of margin). Fitting the two points exactly would tune three constants
#     to one machine and one AOI — false precision on the strength of two
#     measurements.
.RECONFORT_CHUNK_PEAK_FRACTION <- 0.75

# Bytes of peak memory per chunk pixel. Read as a sizing rule, not a law: the
# figure comes from the 240-row calibration taken as if it were purely
# proportional (13.4 GB for 240 x 930 = 223 200 px -> ~60 kB/px), which
# overstates the marginal cost by a factor of five and therefore errs towards
# SMALLER chunks. The cost of being wrong that way is minutes of extra feature
# preparation; the cost of the other direction was a dead 20-hour run.
.RECONFORT_BYTES_PER_CHUNK_PX <- 60e3


# Chunk count for an AOI-cropped run, from the size of the cropped mask and the
# memory ceiling in force.
#
# Two bounds, and the tighter one wins:
#   * the historical row count (240), never exceeded — this function may only
#     make chunks smaller than before, never bigger;
#   * a pixel budget derived from the ceiling, which is what makes the result
#     depend on the AOI's WIDTH and on `NEMETON_MEMORY_MAX` rather than on a
#     constant calibrated on one AOI of one shape.
#
# With no readable ceiling (non-Linux, ceiling disabled) only the row bound
# applies: refusing to run is not an option, and the caller has already been
# warned that nothing is capped.
#
# Sans masque (`binary_mask = FALSE`), `mask_path` est NA : les dimensions sont
# alors prises dans `aoi_dims` (fenetre AOI a 10 m, cf. .reconfort_aoi_dims()).
# Avant, ce cas retombait sur une tranche unique, soit le pic memoire > 20 Go.
.reconfort_chunk_count <- function(mask_path,
                                   rows_per_chunk = .RECONFORT_ROWS_PER_CHUNK,
                                   memory_max = .memory_ceiling(),
                                   aoi_dims = NULL) {
  dims <- if (length(mask_path) == 1L && !is.na(mask_path) && file.exists(mask_path)) {
    tryCatch({
      r <- terra::rast(mask_path)
      c(terra::nrow(r), terra::ncol(r))
    }, error = function(e) c(NA_integer_, NA_integer_))
  } else c(NA_integer_, NA_integer_)
  if (is.na(dims[[1L]]) && length(aoi_dims) == 2L && !anyNA(aoi_dims)) {
    dims <- as.integer(aoi_dims)
  }
  n <- dims[[1L]]
  if (is.na(n) || n <= 0L) return(1L)   # unknown extent: stay on the safe path

  rows <- as.integer(rows_per_chunk)
  budget_px <- .reconfort_chunk_px_budget(memory_max)
  ncol <- dims[[2L]]
  if (!is.na(budget_px) && !is.na(ncol) && ncol > 0L) {
    rows <- min(rows, max(1L, as.integer(floor(budget_px / ncol))))
  }
  max(1L, as.integer(ceiling(n / rows)))
}


# Dimensions (lignes, colonnes) a 10 m de la fenetre AOI que verra IOTA2 :
# meme fenetre que le decoupage des scenes (.reconfort_aoi_window(), EPSG:2154,
# tampon .RECONFORT_AOI_BUFFER_M). NA si l'AOI est absente ou illisible.
.reconfort_aoi_dims <- function(aoi, res = 10, target_crs = 2154,
                                buffer_m = .RECONFORT_AOI_BUFFER_M) {
  if (is.null(aoi)) return(c(NA_integer_, NA_integer_))
  win <- tryCatch(.reconfort_aoi_window(aoi, target_crs, buffer_m),
                  error = function(e) NULL)
  if (is.null(win)) return(c(NA_integer_, NA_integer_))
  c(as.integer(ceiling((win[["ymax"]] - win[["ymin"]]) / res)),
    as.integer(ceiling((win[["xmax"]] - win[["xmin"]]) / res)))
}

# Pixels a chunk may cover under `memory_max` (a systemd size string, or NULL
# for "no ceiling"). NA when there is nothing to divide by.
.reconfort_chunk_px_budget <- function(memory_max) {
  bytes <- .memory_ceiling_bytes(memory_max)
  if (is.na(bytes)) return(NA_real_)
  bytes * .RECONFORT_CHUNK_PEAK_FRACTION / .RECONFORT_BYTES_PER_CHUNK_PX
}

# Is the installed iota2 free of defect #11 (chunk 0 is falsy, so its region
# mask is never cut and OTB aborts on a dimension mismatch)? Chunking is only
# safe once `repair_iota2_env.sh` has patched it — see that script.
.reconfort_chunk_mask_fixed <- function(conda_bin, env) {
  if (is.null(conda_bin) || !nzchar(conda_bin)) return(FALSE)
  expr <- paste(
    "import inspect, sys",
    "import iota2.classification.image_classifier as m",
    "sys.exit(0 if 'targeted_chunk is not None' in inspect.getsource(m) else 1)",
    sep = "; ")
  status <- tryCatch(
    suppressWarnings(system2(conda_bin,
                             args = c("run", "-n", env, "python", "-c", shQuote(expr)),
                             stdout = FALSE, stderr = FALSE)),
    error = function(e) 1L)
  identical(as.integer(status), 0L)
}

# v0.199.0 — Is the installed iota2 free of defect #12 (`probamap` inherits
# the classification pixType uint8, so the 0..1000 class probabilities are
# clamped at 255 and the continuous score is squashed to ~24..58)? Same
# probe as `.reconfort_chunk_mask_fixed()`, on the uint16 override that
# `repair_iota2_env.sh` inserts.
.reconfort_probamap_fixed <- function(conda_bin, env) {
  if (is.null(conda_bin) || !nzchar(conda_bin)) return(FALSE)
  expr <- paste(
    "import inspect, sys",
    "import iota2.classification.image_classifier as m",
    "src = inspect.getsource(m)",
    "sys.exit(0 if '\"probamap\", common_pix_type_to_otb(\"uint16\")' in src else 1)",
    sep = "; ")
  status <- tryCatch(
    suppressWarnings(system2(conda_bin,
                             args = c("run", "-n", env, "python", "-c", shQuote(expr)),
                             stdout = FALSE, stderr = FALSE)),
    error = function(e) 1L)
  identical(as.integer(status), 0L)
}

# Defects #9 (pandas >= 3 : `to_datetime(infer_datetime_format=)` removed) and
# #10 (`task_launcher.py` not on the env PATH) of `repair_iota2_env.sh`, probed
# in ONE subprocess. Returns the ids still present ("#9", "#10"); character(0)
# when the env is repaired OR when the probe itself could not run — a failed
# probe must never invent a defect (the iota2 import check has already passed).
# Audit 1.0 : seuls #11 et #12 etaient sondes cote R.
.reconfort_env_defects <- function(conda_bin, env) {
  if (is.null(conda_bin) || !nzchar(conda_bin)) return(character())
  expr <- paste(
    "import shutil, pandas",
    "print('#9') if int(pandas.__version__.split('.')[0]) >= 3 else None",
    "print('#10') if shutil.which('task_launcher.py') is None else None",
    sep = "; ")
  out <- tryCatch(
    suppressWarnings(system2(conda_bin,
                             args = c("run", "-n", env, "python", "-c", shQuote(expr)),
                             stdout = TRUE, stderr = FALSE)),
    error = function(e) character())
  if (!is.null(attr(out, "status"))) return(character())
  # Le banner OTB de l'env est filtre : on ne garde que les identifiants.
  intersect(trimws(out), c("#9", "#10"))
}

# Date du jour, isolée pour que les tests puissent la fixer (garde-fou de
# saison de `s2_year`, date de déclenchement des alertes).
.reconfort_today <- function() Sys.Date()

# --- garde-fous du workdir (audit 1.0, sécurité) -------------------------

# Validate a monitoring-zone id: a strictly positive integer (numeric or
# digit string). It is interpolated into paths the run may delete.
.reconfort_check_zone_id <- function(zone_id) {
  ok <- length(zone_id) == 1L && !is.list(zone_id) && !isTRUE(is.na(zone_id))
  if (ok && is.numeric(zone_id)) {
    ok <- is.finite(zone_id) && zone_id >= 1 && zone_id == round(zone_id) &&
      zone_id <= .Machine$integer.max
  } else if (ok && is.character(zone_id)) {
    ok <- grepl("^[1-9][0-9]{0,9}$", zone_id) &&
      as.numeric(zone_id) <= .Machine$integer.max
  } else {
    ok <- FALSE
  }
  if (!isTRUE(ok)) {
    cli::cli_abort("{.arg zone_id} must be a single strictly positive integer.")
  }
  as.integer(zone_id)
}

# Validate Sentinel-2 MGRS tile codes (`T31UDP` or `31UDP`): they become
# directory names under the workdir, re-created with unlink(recursive = TRUE).
.reconfort_check_tiles <- function(tiles) {
  if (!is.character(tiles) || !length(tiles) ||
      any(is.na(tiles) | !grepl("^T?[0-9]{2}[A-Z]{3}$", tiles))) {
    cli::cli_abort(c(
      "{.arg tiles} must be Sentinel-2 MGRS tile codes (e.g. {.val T31UDP}).",
      x = "Got {.val {tiles}}."))
  }
  invisible(tiles)
}

# Marqueur d'appartenance : seul un workdir qui le porte peut être supprimé.
.RECONFORT_WORKDIR_MARKER <- ".nemeton-reconfort-workdir"

# Create the run workdir and mark it as owned by nemeton. A directory that
# already existed is marked only when `adopt = TRUE` (the default
# `<cache_dir>/reconfort/run_z<id>_S2<year>` path, fully under our control);
# a pre-existing caller-supplied `output_dir` is never marked, hence never
# deleted. Returns TRUE when the directory was created by this call.
.reconfort_claim_workdir <- function(workdir, adopt = FALSE) {
  created <- !dir.exists(workdir)
  if (created) dir.create(workdir, recursive = TRUE, showWarnings = FALSE)
  if (!dir.exists(workdir)) {
    cli::cli_abort("Cannot create the RECONFORT working directory {.path {workdir}}.")
  }
  if (created || isTRUE(adopt)) {
    marker <- file.path(workdir, .RECONFORT_WORKDIR_MARKER)
    if (!file.exists(marker)) {
      writeLines(c("RECONFORT working directory created by nemeton.",
                   "It may be removed by run_reconfort_dieback(keep_workdir = FALSE)."),
                 marker)
    }
  }
  invisible(created)
}

# TRUE when the workdir may be deleted recursively: it carries the nemeton
# marker and it is neither `cache_dir` itself nor one of its ancestors.
.reconfort_workdir_removable <- function(workdir, cache_dir) {
  if (!dir.exists(workdir) ||
      !file.exists(file.path(workdir, .RECONFORT_WORKDIR_MARKER))) {
    return(FALSE)
  }
  norm <- function(p) {
    p <- normalizePath(p, winslash = "/", mustWork = FALSE)
    paste0(sub("/+$", "", p), "/")
  }
  wd <- norm(workdir)
  cd <- norm(cache_dir)
  # wd préfixe de cd <=> wd == cd ou wd ancêtre de cd.
  !startsWith(cd, wd)
}

# Is the process `pid` alive? Unix: signal 0. Elsewhere, assume it is
# (conservative: a lock is then only cleared by hand).
.reconfort_pid_alive <- function(pid) {
  if (.Platform$OS.type != "unix") return(TRUE)
  isTRUE(suppressWarnings(tools::pskill(pid, 0L)))
}

# Take the workdir lock (`<workdir>/.lock`, holding the PID). Created
# atomically through a hard link; a lock left by a dead process (or by this
# very process, whose calls are sequential) is stale and replaced. Aborts
# when another live process holds it. Returns the lock path.
.reconfort_lock_workdir <- function(workdir) {
  lock <- file.path(workdir, ".lock")
  me <- Sys.getpid()
  for (attempt in 1:2) {
    tmp <- tempfile(".lock-", tmpdir = workdir)
    writeLines(as.character(me), tmp)
    ok <- isTRUE(suppressWarnings(file.link(tmp, lock)))
    if (!ok && !file.exists(lock)) {
      # Système de fichiers sans liens durs : repli non atomique.
      ok <- isTRUE(file.rename(tmp, lock))
    }
    unlink(tmp, force = TRUE)
    if (ok) return(lock)
    holder <- tryCatch(
      suppressWarnings(as.integer(readLines(lock, n = 1L, warn = FALSE))),
      error = function(e) NA_integer_)
    if (length(holder) == 1L && !is.na(holder) && holder != me &&
        .reconfort_pid_alive(holder)) {
      cli::cli_abort(c(
        "The RECONFORT working directory {.path {workdir}} is in use by another process (PID {holder}).",
        i = "Wait for that run to finish, or remove {.path {lock}} if it is stale."))
    }
    unlink(lock, force = TRUE)   # verrou périmé
  }
  cli::cli_abort("Could not lock the RECONFORT working directory {.path {workdir}}.")
}

# Release the workdir lock if this process still holds it.
.reconfort_unlock_workdir <- function(lock) {
  if (is.null(lock) || !file.exists(lock)) return(invisible(FALSE))
  holder <- tryCatch(
    suppressWarnings(as.integer(readLines(lock, n = 1L, warn = FALSE))),
    error = function(e) NA_integer_)
  if (identical(holder, Sys.getpid())) unlink(lock, force = TRUE)
  invisible(TRUE)
}


# Stage a self-contained working copy of the vendored glue into workdir.
.reconfort_stage_workdir <- function(workdir, glue_dir) {
  dir.create(workdir, recursive = TRUE, showWarnings = FALSE)
  # Copy the whole vendored tree (scripts, utils/, iota2/) into workdir
  # so relative paths in the cfg (`iota2/...`, `masks/...`) resolve and
  # outputs land under workdir, not the installed package.
  entries <- list.files(glue_dir, full.names = TRUE, include.dirs = TRUE)
  ok <- file.copy(entries, workdir, recursive = TRUE, overwrite = TRUE)
  if (!all(ok)) {
    cli::cli_abort("Failed to stage the RECONFORT glue into {.path {workdir}}.")
  }
  # The vendored `run_map_production_reconfort.py` / `generate_cfg_*` open
  # `generated_config_files/<name>.cfg` for writing and IOTA2 lands its
  # outputs under `results/`, but neither script `makedirs` first — the
  # upstream repo simply shipped those folders. `file.copy()` does not
  # recreate empty dirs, so create them here (the function's contract).
  for (d in c("generated_config_files", "results")) {
    dir.create(file.path(workdir, d), recursive = TRUE, showWarnings = FALSE)
  }
  invisible(workdir)
}


# Place the RF model where run_map_production_reconfort.py expects it
# (`<workdir>/models/<v_model>/model_1_seed_0.txt`).
.reconfort_stage_model <- function(workdir, model_path, v_model) {
  dest_dir <- file.path(workdir, "models", v_model)
  dir.create(dest_dir, recursive = TRUE, showWarnings = FALSE)
  dest <- file.path(dest_dir, "model_1_seed_0.txt")
  if (!file.copy(model_path, dest, overwrite = TRUE)) {
    cli::cli_abort("Failed to stage the RECONFORT model into {.path {dest_dir}}.")
  }
  dest
}


# Place the broadleaf mask at the path the vendored masking step globs
# (`<workdir>/masks/<RECONFORT_OSO_MASK$file>`). Used for both the
# classification and probability masks (path_to_binary_mask left empty).
.reconfort_stage_mask <- function(workdir, mask_path) {
  dest_dir <- file.path(workdir, "masks")
  dir.create(dest_dir, recursive = TRUE, showWarnings = FALSE)
  dest <- file.path(dest_dir, RECONFORT_OSO_MASK$file)
  if (!file.copy(mask_path, dest, overwrite = TRUE)) {
    cli::cli_abort("Failed to stage the RECONFORT mask into {.path {dest_dir}}.")
  }
  dest
}


# Build the year-partitioned S2 view IOTA2 wants
# (`<S2_path>/<S2_year>/<tile>/`) from the flat per-tile extraction dirs
# produced by reconfort_ingest_s2 (`<s2_root>/extracted/<tile>/`). Uses
# symlinks (cheap; falls back to copy where symlinks are unavailable).
# Returns the S2_path root the cfg passes to IOTA2.
.reconfort_stage_s2_layout <- function(workdir, s2_year, tiles, extracted_dirs) {
  s2_root  <- file.path(workdir, "S2_data")
  year_dir <- file.path(s2_root, as.character(s2_year))
  dir.create(year_dir, recursive = TRUE, showWarnings = FALSE)
  for (i in seq_along(tiles)) {
    link <- file.path(year_dir, tiles[[i]])
    src  <- normalizePath(extracted_dirs[[i]], mustWork = FALSE)
    # Clear a pre-existing entry (real dir or live/broken symlink) so a
    # re-run restages cleanly.
    if (file.exists(link) || isTRUE(nzchar(Sys.readlink(link)))) {
      unlink(link, recursive = TRUE, force = TRUE)
    }
    linked <- suppressWarnings(file.symlink(src, link))
    if (!isTRUE(linked)) {
      dir.create(link, recursive = TRUE, showWarnings = FALSE)
      file.copy(list.files(src, full.names = TRUE), link, recursive = TRUE)
    }
  }
  s2_root
}


# Clear the IOTA2 results of a FINISHED run before launching a new one.
#
# Both IOTA2 parts run with `-restart` so that a crashed or cancelled run
# resumes where it stopped instead of redoing hours of work. But once a run has
# completed, IOTA2's task-status pickle marks every task done, and the next run
# under the same label and year re-executes almost nothing: the merge and
# mosaic keep their old rasters, and `final/` is rebuilt from them. Found on
# 2026-09-23 (zone 9 of project ltcp): the run after the iota2 #12 fix wrote two
# fresh uint16 chunks reaching 1000, while `final/` was still masked from the
# July mosaic, clamped at 255 (score 24-58). Without this, no run can ever pick
# up a fix to the environment, the model or the S2 scenes.
#
# The marker is `final/run_meta.json`, written only when the pipeline
# completes. A run that died or was cancelled leaves none, so it still resumes.
.reconfort_reset_finished_results <- function(workdir, label, s2_year,
                                              quiet = FALSE) {
  res <- file.path(
    workdir, "results",
    sprintf("iota2_results_classif_labels-%s-S2_%s", label, s2_year))
  if (!file.exists(file.path(res, "final", "run_meta.json"))) {
    return(invisible(FALSE))
  }
  unlink(res, recursive = TRUE)
  if (!quiet) cli::cli_alert_info(
    "RECONFORT: previous run for {.val {label}} / {.val {s2_year}} completed; its IOTA2 results are cleared so the classification is recomputed.")
  invisible(TRUE)
}


# Dernier run termine d'un dossier de travail : le `final/run_meta.json` au plus
# grand `run_id` (liste), ou NULL s'il n'y en a aucun. Partage par la garde
# `skip_ingest` du pipeline et par `reconfort_reprise_possible()`.
.reconfort_dernier_run <- function(workdir) {
  metas <- Sys.glob(file.path(workdir, "results", "*", "final", "run_meta.json"))
  lus <- Filter(Negate(is.null), lapply(metas, .migration_lire_json))
  ids <- vapply(lus, function(m) as.character(m$run_id %||% ""), character(1))
  lus <- lus[nzchar(ids)]
  ids <- ids[nzchar(ids)]
  if (!length(lus)) return(NULL)
  lus[[which(ids == max(ids))[1L]]]
}

# Annee du dernier run (entier, NA si non enregistree).
.reconfort_annee_run <- function(run) {
  suppressWarnings(as.integer(run$s2_year %||% NA))
}

# TRUE quand le dernier run du dossier est d'une autre annee que `s2_year` (les
# scenes extraites ne portent pas d'annee). Sans run (`NULL`), FALSE : rien ne
# dit l'annee des scenes, voir la garde du pipeline.
.reconfort_autre_annee <- function(run, s2_year) {
  !is.null(run) && !identical(.reconfort_annee_run(run), as.integer(s2_year))
}

# Tuiles dont le dossier extrait est absent ou vide. Regle UNIQUE de la reprise
# `skip_ingest = TRUE` : la garde du pipeline et `reconfort_reprise_possible()`
# l'appellent toutes deux, pour ne jamais diverger.
.reconfort_tuiles_sans_scene <- function(extracted_root, tiles) {
  dirs <- file.path(extracted_root, tiles)
  tiles[!dir.exists(dirs) | lengths(lapply(dirs, list.files)) == 0L]
}


# Collect the IOTA2 final rasters from the results dir. Missing files
# come back as NA (the masked/score files only exist when masking ran).
.reconfort_collect_outputs <- function(workdir, label, s2_year) {
  final <- file.path(
    workdir, "results",
    sprintf("iota2_results_classif_labels-%s-S2_%s", label, s2_year),
    "final"
  )
  pick <- function(name) {
    p <- file.path(final, name)
    if (file.exists(p)) normalizePath(p) else NA_character_
  }
  list(
    final_dir          = final,
    classif            = pick("Classif_Seed_0.tif"),
    classif_masked     = pick(sprintf("Final_Classif_masked_%s.tif", s2_year)),
    probability        = pick("ProbabilityMap_seed_0.tif"),
    probability_masked = pick(sprintf("Final_Proba_map_masked%s.tif", s2_year)),
    continuous_score   = pick(sprintf("Final_continuous_score_masked%s.tif", s2_year))
  )
}


# What IOTA2 left behind, read from the results dir and turned into cli
# bullets. Appended to the mapprod failure message so the error carries the
# state of the chain instead of sending the reader digging.
#
# The digging in question, done by hand on 2026-09-03 after a 20-hour run died
# with nothing but "exit 1": count the per-chunk rasters in `classif/`, compare
# with `number_of_chunks`, look at whether `final/` holds anything. That is
# mechanical, so it belongs here. In that incident it says, in three lines:
# chunk 2 of 4 classified, chunks 0/1/3 missing, `final/` empty — i.e. the
# chain died inside the chunked classification, before the merge step could
# assemble anything.
#
# Note that `_SUBREGION_<n>` is a CHUNK index, not a sub-region of the AOI:
# iota2 loops `for chunk in range(number_of_chunks)` and suffixes each
# classification with it (`classification_otb.py`, `sk_classifications_merge.py`
# rebuilds the same list to merge them). A gap in that series is therefore a
# missing chunk, and the merge step needs every one of them.
#
# Best-effort by construction: this runs on the failure path, and must never
# replace the failure it is describing with one of its own.
.reconfort_iota2_diagnosis <- function(workdir, label, s2_year,
                                       number_of_chunks = NA_integer_) {
  tryCatch({
    res <- file.path(
      workdir, "results",
      sprintf("iota2_results_classif_labels-%s-S2_%s", label, s2_year))
    if (!dir.exists(res)) {
      return(c(i = cli::format_inline(
        "No IOTA2 results dir under {.path {res}} \u2014 the chain died before writing one.")))
    }
    out <- character()

    chunks <- list.files(file.path(res, "classif"),
                         pattern = "^Classif_.*_SUBREGION_[0-9]+\\.tif$")
    done <- sort(unique(as.integer(sub(".*_SUBREGION_([0-9]+)\\.tif$", "\\1", chunks))))
    n <- suppressWarnings(as.integer(number_of_chunks))
    cdir <- file.path(res, "classif")
    if (!is.na(n) && n > 0L) {
      missing <- setdiff(seq_len(n) - 1L, done)
      out <- c(out, i = cli::format_inline(
        "Chunked classification: {length(done)} of {n} chunks written in {.path {cdir}}."))
      if (length(missing)) {
        out <- c(out, i = cli::format_inline(
          "Missing {length(missing)} chunk{?s}: {missing}.",
          " The merge step needs every one of them."))
      }
    } else if (length(done)) {
      out <- c(out, i = cli::format_inline(
        "Chunked classification: {length(done)} chunk{?s} written in ",
        "{.path {cdir}}: {done}."))
    }

    fin <- list.files(file.path(res, "final"), pattern = "\\.tif$")
    out <- c(out, i = if (length(fin)) {
      cli::format_inline("{.path final/} holds {length(fin)} raster{?s}: {.file {fin}}.")
    } else {
      cli::format_inline("{.path {file.path(res, 'final')}} holds no raster",
                         " \u2014 neither the merge nor the mosaic step completed.")
    })

    # The task-status file is a pickle, so it cannot be read here; say where it
    # is rather than pretend. `logs/<Step>/<task>.err` holds the per-task output.
    status <- file.path(res, "IOTA2_tasks_status.txt")
    if (file.exists(status)) {
      out <- c(out, i = cli::format_inline(
        "IOTA2's own task states are in {.path {status}} (a python pickle)",
        " and its per-task logs in {.path {file.path(res, 'logs')}}."))
    }
    out
  }, error = function(e) character())
}


# Write run_meta.json next to the results (parity with FORDEAD's run
# metadata). Best-effort: never aborts the run on a write failure.
#
# Le fichier est aussi le marqueur de fin lu par
# .reconfort_reset_finished_results() : s'il manque, le run suivant reprend
# sous -restart et ressert l'ancienne mosaique. Un echec de serialisation
# (meta non convertible en JSON) laisse donc un marqueur minimal, et tout
# echec est signale au lieu d'etre avale (audit 1.0).
.reconfort_write_run_meta <- function(path, meta) {
  tryCatch({
    jsonlite::write_json(meta, path, auto_unbox = TRUE, pretty = TRUE, null = "null")
    TRUE
  }, error = function(e) {
    fallback <- tryCatch({
      writeLines('{"tool": "reconfort", "status": "completed"}', path)
      TRUE
    }, error = function(e2) FALSE)
    cli::cli_warn(c(
      "RECONFORT: full {.file run_meta.json} could not be written: {conditionMessage(e)}",
      if (fallback) {
        c(i = "A minimal completion marker was written instead.")
      } else {
        c(x = "No completion marker either: the next run on this year will resume (-restart) instead of recomputing; delete {.path {dirname(path)}} by hand.")
      }
    ))
    FALSE
  })
  path
}


#' Run the RECONFORT broadleaf-dieback map production end-to-end
#'
#' Orchestrates a full RECONFORT run for one monitoring zone: fetch the
#' Random-Forest model (`ensure_reconfort_model()`) and the broadleaf mask
#' (`ensure_reconfort_oso_mask()`), resolve the AOI to Sentinel-2 MGRS
#' tile(s) (`reconfort_aoi_tiles()`), ingest the Sentinel-2 scenes
#' (`reconfort_ingest_s2()`), then produce the map (classification + OSO
#' masking + continuous score) with the engine chosen by `moteur`: the native
#' R/Rust chain (default, no conda, no IOTA2) or, with `moteur = "iota2"`, the
#' vendored IOTA2 map-production (which first validates the conda/IOTA2
#' environment). Produces the classification, probability and continuous-score
#' rasters (EPSG:2154) plus a `run_meta.json`.
#'
#' The downstream conversion of these rasters into `alert` rows (patch
#' centroids, `confidence_class`, `stress_index`) is lot L3 and is **not**
#' performed here.
#'
#' **Heavy and opt-in.** A real run reads tens of GB of Sentinel-2 and is
#' never exercised in CI; unit tests mock every external step. With the
#' default native engine and the default window route
#' (`acquisition = "fenetre"`), neither the conda environment nor a GEODES
#' account is needed (only the THEIA keys). The `nemeton-reconfort` conda
#' environment (with `pygeodes`) and a GEODES account are needed only for
#' `acquisition = "archive"` (explicit, or reached by fallback when the THEIA
#' keys are missing or the STAC catalogue is unavailable), and for
#' `moteur = "iota2"`, which also needs an OTB/Shark batch execution.
#'
#' @param con A `DBIConnection` to the monitoring database.
#' @param zone_id Scalar monitoring-zone id (see
#'   [`.get_zone_aoi`][nemeton] resolution via `monitoring_zone`). Must be a
#'   strictly positive integer.
#' @param cache_dir Project cache root. The per-run working directory is
#'   created under `<cache_dir>/reconfort/` (same caller-supplied
#'   convention as FORDEAD's `cache_dir`). When the option
#'   `nemeton.dossiers_par_source` is on ([s2_dossiers_par_source()]) and
#'   `source_s2` is given (mission 108), the run lives in the source folder
#'   `reconfort_sen2cor` or `reconfort_theia` (the sibling of `cache_dir` when it
#'   is itself named `reconfort`, else `<cache_dir>/reconfort_<source>`; see
#'   [s2_dossier_source()]): working directory
#'   `<folder>/reconfort/run_z<id>_S2<year>`, results `<folder>/zone_<id>/`, the
#'   latter in the folder of the EFFECTIVE source. Otherwise nothing changes.
#' @param s2_year Integer, the **last** year of the two-year Sentinel-2
#'   series — the single temporal control of a run (the app exposes only
#'   this, as a year picker). Default the current year. The download
#'   window, the analysis window and the output names all derive from it;
#'   see *Temporal window* below. A future year is refused; a year whose
#'   model analysis window has not yet elapsed (see
#'   [reconfort_latest_complete_year()]) runs with a warning (truncated
#'   last season). The alert trigger date never lies after the day of the
#'   run.
#' @param date_from,date_to Sentinel-2 **download** window
#'   (`"YYYY-MM-DD"`). `NULL` (default) derives a two-calendar-year window
#'   from `s2_year`: `date_from = (s2_year-1)-01-01`,
#'   `date_to = s2_year-12-31`. This only bounds what is fetched from
#'   Theia; the engine (native or IOTA2) then re-clips to the model's seasonal *analysis* window
#'   (`S2_start`/`S2_end`), so a custom download window cannot widen the
#'   analysis beyond what the pre-trained model expects. See
#'   *Temporal window*.
#' @param v_model RF model version (see `RECONFORT_MODELS`). Default
#'   `"v3"` (oak, 2-year series).
#' @param binary_mask Broadleaf mask control. `NULL` (default) fetches
#'   and uses the OSO 2021 deciduous mask; a path uses a custom mask;
#'   `FALSE` disables masking (continuous score from the raw probability
#'   map only). When `aoi_crop = TRUE` and `binary_mask = NULL`, the mask is
#'   cut from the national OSO (`oso_national`) for the AOI instead.
#' @param aoi_crop Logical. When `TRUE` (default) the Sentinel-2 scenes are
#'   streamed and clipped + reprojected to the zone AOI (+ buffer) in the
#'   output projection during ingestion (spec 021) — each archive is
#'   downloaded, extracted, cropped and deleted in turn. This turns a
#'   multi-hour full-tile run into minutes, fixes IOTA2's reference-grid
#'   handling, makes the broadleaf mask + ground truth AOI-local, and caps
#'   peak disk near a single archive. All operations are per-pixel, so
#'   clipping does not change the result for the kept pixels.
#' @param oso_national Character or `NULL`. National OSO land-cover raster
#'   used to cut the AOI broadleaf mask (default
#'   `<global cache>/oso/oso.tif`, overridable via
#'   `options(nemeton.reconfort_oso_national)`).
#' @param number_of_chunks IOTA2 RAM-saving chunk count. Default `200`; when
#'   `aoi_crop = TRUE` it is derived from the cropped raster height (~240 rows
#'   per chunk, so 4 chunks for a 930x952 AOI). This is what caps peak memory:
#'   a single chunk materialises the whole multi-date feature stack at once and
#'   goes past 20 GB even on a small AOI (the R session was killed by
#'   systemd-oomd on 2026-07-13; 13.4 GB once chunked). Chunking requires an
#'   iota2 patched for defect #11 (`repair_iota2_env.sh`) — without it, chunk 0
#'   keeps an uncut region mask and OTB aborts; the run then falls back to a
#'   single chunk with a warning, with or without `aoi_crop`. An explicit value
#'   is respected (a warning announces the expected chunk-0 abort).
#' @param scheduler_type IOTA2 scheduler. Default `"localCluster"`.
#'   IOTA2's `Iota2.py` only accepts `debug`, `cluster`, `PBS`, `Slurm`,
#'   `localCluster` (note the lower-case `l`) — `"LocalCluster"` 400s.
#'   When `aoi_crop = TRUE` the default is overridden to `"debug"`. Note this
#'   does NOT make the run sequential: IOTA2 spawns Dask `distributed.worker`s
#'   regardless (observed in the OTB classification logs on 2026-07-13, with
#'   the cfg reading `debug`). Memory is capped by `number_of_chunks`, not by
#'   this. An explicit non-default value is respected.
#'   PENDING : à revoir après alignement de la version d'iota2.
#' @param nb_parallel_tasks IOTA2 parallel-task count. Default `1`.
#' @param output_dir Explicit per-run working directory. Default
#'   `<cache_dir>/reconfort/run_z<zone_id>_S2<s2_year>` (under the
#'   `reconfort_<source>` folder when `source_s2` is given). The directory is
#'   locked (`.lock`, holding the PID) for the duration of the run; a second
#'   run on a directory held by a live process aborts. A pre-existing
#'   `output_dir` is never deleted, whatever `keep_workdir` says.
#' @param geodes_config Path to `pygeodes-config.json` (see
#'   `reconfort_ingest_s2()`). Default resolves the option / user dir.
#' @param model_cache_dir,mask_cache_dir Override caches for the model /
#'   mask fetches. Default per-user nemeton caches.
#' @param tiles Explicit MGRS tile code(s); resolved from the zone AOI
#'   when `NULL`.
#' @param skip_ingest Reuse an already-ingested S2 layout under the
#'   working dir instead of downloading. Default `FALSE`. Aborts before
#'   staging when a tile has no extracted scene, or when the latest run of
#'   the working dir (`final/run_meta.json`, greatest `run_id`) is of
#'   another year than `s2_year` (error class
#'   `nemeton_reconfort_reprise_autre_annee`, carried by the parent error:
#'   test it with `rlang::cnd_inherits()`). A working dir with no
#'   `run_meta.json` passes. Ignored on the Sen2Cor route. See
#'   [reconfort_reprise_possible()].
#' @param keep_workdir Keep the staged working directory after the run.
#'   Default `TRUE` (the rasters live there). With `FALSE`, only a
#'   directory created (or, for the default path, owned) by nemeton is
#'   removed, never `cache_dir` or one of its ancestors. The Sentinel-2 scenes
#'   clipped to the AOI are also kept in a durable cache outside the working
#'   directory, `<reconfort_<source> root>/reconfort/s2_scenes/<tile>/<key>/<item>/`
#'   (`<key>` = fingerprint of the AOI geometry, window and CRS; whole tiles are
#'   never kept), so a later run on the same AOI reads them without downloading.
#'   A different AOI never reuses them; an entry that is partial or whose files
#'   do not match its manifest (size, md5) is rebuilt.
#' @param quiet Suppress progress + subprocess output. Default `FALSE`.
#' @param progress_callback Optional function called with a named list
#'   at each phase (`current = "reconfort:phase"` / `"reconfort:..."`),
#'   for wiring into an app progress bar.
#' @param cancel_path Optional character path to a cooperative
#'   cancellation flag file. When `NULL` (default) no polling happens
#'   and behaviour is identical to before. When a path is given, the
#'   worker checks `file.exists(cancel_path)` **at phase boundaries
#'   only**: IOTA2 chunks inside the Python subprocess, so R never sees
#'   the classification loop and there is nothing finer to poll. The
#'   cancel therefore takes effect at the next phase change, not
#'   immediately — a `mapprod` phase running for tens of minutes runs to
#'   its end. The pipeline then returns `status = "cancelled"` with a
#'   `phase` field naming the last completed phase, and the working
#'   directory is **kept whatever `keep_workdir` says** so the scenes
#'   and rasters already produced stay usable (a resumed run reads them
#'   back with `skip_ingest = TRUE`). A flag already present at entry is
#'   ignored as a stale leftover — the caller must delete it before each
#'   call. A `reconfort:cancelled` progress event is emitted.
#'
#' @param acquisition How the Sentinel-2 scenes are acquired. `"sen2cor"`
#'   (see the Sen2Cor section) needs neither conda nor THEIA nor GEODES. `"fenetre"`
#'   (default) reads only the AOI window of each band and mask from the THEIA
#'   STAC catalogue (needs `TLD_ACCESS_KEY` / `TLD_SECRET_KEY`; no GEODES
#'   download) and writes the same files as `"archive"`, which downloads each
#'   full ~2 GB archive from GEODES. When left unset and the THEIA keys are
#'   missing, the run falls back to `"archive"` with a warning; an explicit
#'   `"fenetre"` without keys aborts. Without an AOI (`aoi_crop = FALSE`) the
#'   archive route is used. When left unset and the THEIA STAC catalogue does
#'   not answer (timeout, connection error, HTTP 5xx), the run also falls back
#'   to `"archive"`, with a warning of class `nemeton_reconfort_repli_archive`;
#'   an explicit `"fenetre"` then aborts with class
#'   `nemeton_reconfort_stac_indisponible`, and an HTTP 401/403 from the
#'   catalogue aborts with `nemeton_reconfort_stac_refuse` (never a silent
#'   fallback). The route taken is recorded as `acquisition` in
#'   `run_meta.json`, with the `causes_repli` of each fallback. The choice of
#'   engine (`moteur`) is independent of the route: both engines read the same
#'   ingested scenes.
#'
#' @param correction_sen2cor Only for the Sen2Cor route. `"aucune"` (default)
#'   uses the Sen2Cor reflectances as they are; `"biais"` subtracts the mean
#'   Sen2Cor - MAJA biases of CRswir and CRre measured on a single site
#'   (Couchey, study 092): not validated elsewhere.
#' @param s2_cache_dir Sentinel-2 band cache of the Sen2Cor route (the one of
#'   FAST / FORDEAD, `<project>/cache/layers/sentinel2`). Default: `<cache_dir>/layers/sentinel2`
#'   when `cache_dir` is the project `cache` folder or already holds that folder,
#'   otherwise `<cache_dir>/s2_bands` (a separate cache, not shared with FAST/FORDEAD).
#'   With the option `nemeton.dossiers_par_source` on and `source_s2` given, the
#'   default is the common `sentinel2_sen2cor` cache of the project (the sibling
#'   of `cache_dir` when it is named `reconfort`, else
#'   `<cache_dir>/layers/sentinel2_sen2cor`, else `<cache_dir>/s2_bands_sen2cor`)
#'   and an explicit `s2_cache_dir` takes the `_sen2cor` suffix.
#'
#' @section Sen2Cor route (indicative, not validated):
#' `acquisition = "sen2cor"` skips conda, IOTA2, THEIA and GEODES: the
#' Sentinel-2 L2A (Sen2Cor) scenes of Planetary Computer are read through the
#' FAST/FORDEAD band cache, a 134-feature stack (CRswir then CRre over 67
#' dates) is built and the v3 forest is applied in R
#' ([reconfort_sharkrf_lire()], [reconfort_caracteristiques_v3()]). Outputs have
#' the names and formats of the IOTA2 route; `run_meta.json` carries
#' `source_reflectances = "sen2cor"` and the indicative `mention`, and the GeoTIFFs
#' carry the tags `SOURCE_REFLECTANCES` and `MENTION`. The model was trained on MAJA
#' reflectances: with Sen2Cor about 24 % of pixels change class on the test
#' site (study 093), mostly towards class 3. The route is also the last resort,
#' with a warning of class `nemeton_reconfort_repli_sen2cor`, when `acquisition`
#' is left at its default and the IOTA2 routes are unavailable or fail.
#'
#' @section Temporal window (`s2_year` -> analysis dates):
#' RECONFORT does not diff two dates: it classifies a pixel's ~2-year
#' index trajectory with a pre-trained model. One run is driven entirely
#' by `s2_year` (the last year of the series). The dates flow as:
#'
#' \enumerate{
#'   \item \strong{Download window} (this function): from `s2_year`,
#'     `date_from = (s2_year-1)-01-01` and `date_to = s2_year-12-31`
#'     unless overridden -- two calendar years fetched from Theia.
#'   \item \strong{Analysis window} (IOTA2 cfg, and the same dates for the
#'     native engine; derived from `s2_year` +
#'     `v_model`, \emph{not} from `date_from`/`date_to`):
#'     `S2_start = (s2_year-1)<sdate>`, `S2_end = s2_year<edate>` with
#'     `sdate`/`edate` fixed by the model --
#'     \code{v3}/\code{v3_chestnut}/\code{v3_pine}: `0101` -> `1029`
#'     (Jan of `s2_year-1` to 29 Oct of `s2_year`, ~22 months, the
#'     "2y_nov" calibration); \code{v3_early_may}: `0101` -> `0531`
#'     (~1.5 year).
#'   \item \strong{Features}: the engine (native or IOTA2) gap-fills the cloud-masked S2
#'     acquisitions of the analysis window onto a regular date grid, then
#'     computes CRswir + CRre per date. The per-pixel feature vector is
#'     the full two-year trajectory of both indices.
#'   \item \strong{Classification}: the SharkRF `v_model` labels each
#'     pixel classes 1 healthy, 2 declining, 3 severely declining (2 classes
#'     for pine) plus a continuous score.
#' }
#'
#' Because the analysis window is model-bound, a custom
#' `date_from`/`date_to` only changes \emph{what is downloaded}, never the
#' window the model sees. To cover several years, call once per `s2_year`
#' (each run = a 2-year window ending end-October of its `s2_year`); the
#' app stacks the resulting yearly maps.
#'
#' @return Invisibly, a list: `status` (`"completed"` or
#'   `"cancelled"`), `zone_id`, `tiles`, `s2_year`, `v_model`,
#'   `species`, `workdir`, `rasters` (the collected output paths),
#'   `meta` (path to `run_meta.json`) and `elapsed_sec`. A
#'   `"cancelled"` result carries an extra `phase` field (the last
#'   completed phase) and `NA` / `NULL` in place of the outputs the
#'   cancelled phases would have produced. A genuine failure still
#'   aborts rather than returning a status.
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @param source_s2 Sentinel-2 reflectance source (mission 096): `NULL` (default:
#'   nothing changes, `acquisition` decides), `"theia"` (MAJA: the `"fenetre"` /
#'   `"archive"` routes) or `"sen2cor"` (Planetary Computer, same as
#'   `acquisition = "sen2cor"`). Contradicting `acquisition` is an error of class
#'   `nemeton_s2_source_incoherente`. When given, `source_s2 = "sen2cor"` warns
#'   (class `nemeton_s2_source_non_calee`: RECONFORT is calibrated on MAJA) and
#'   `run_meta.json` records `source_s2`, `source_s2_demandee`, `calee_sur`,
#'   `repli_sen2cor` and `mention_source`. Without `source_s2` none of these keys
#'   is written. With the option `nemeton.dossiers_par_source` on
#'   ([s2_dossiers_par_source()], mission 108), a given `source_s2` also selects
#'   the source folder: `reconfort_sen2cor` or `reconfort_theia` (working
#'   directory and `zone_<id>/` results, the latter in the folder of the effective
#'   source after a route fallback, see `cache_dir`), a run witness
#'   `zone_<id>/reconfort_run_<run_id>.json` is written and, after a route
#'   fallback, the `final/` folder is also copied to the effective source folder.
#'   With the option off, or without `source_s2`, the legacy
#'   `<cache_dir>/reconfort` and `<cache_dir>/zone_<id>` layout is kept. With the
#'   option on, pass `source_s2` in every call. See [s2_source_resoudre()],
#'   [s2_dossier_source()].
#' @param moteur Classification engine (spec 074). `"natif"` (default since
#'   2026-12-04, decision of the maintainer after two tile-years: zone 76 2026
#'   99.94 %, zone 67 2025 99.24 % of identical pixels, see
#'   `specs/074-reconfort-moteur-natif/equivalence.md`): the native chain,
#'   without conda, IOTA2 or OTB -- per-date mask, bicubic resampling, linear
#'   gap-filling, the SharkRF model in R (Rust when compiled), all by row blocks
#'   (one date open at a time, memory set by the block, not by the tile). The
#'   ingestion (`acquisition`) is unchanged: the default window route
#'   (`acquisition = "fenetre"`) needs neither the conda environment nor GEODES
#'   credentials (only the THEIA keys); only `acquisition = "archive"` still
#'   needs the environment (`pygeodes`) and a GEODES account to download the
#'   archives. `"iota2"`: the IOTA2 chain, unchanged and still available (no
#'   deprecation warning). Outputs have the file names of the IOTA2 route and
#'   `run_meta.json` records `moteur = "natif"` (the key is absent for
#'   `"iota2"`). Several MGRS tiles are computed each on their own grid and mosaicked as IOTA2 does
#'   (last tile wins where its value is not 0). With `acquisition = "sen2cor"` (chosen or
#'   by fallback) the indicative Sen2Cor route is used as before and `moteur` has
#'   no effect.
#' @export
run_reconfort_dieback <- function(con, zone_id, cache_dir,
                                  s2_year           = as.integer(format(Sys.Date(), "%Y")),
                                  date_from         = NULL,
                                  date_to           = NULL,
                                  v_model           = "v3",
                                  binary_mask       = NULL,
                                  aoi_crop          = TRUE,
                                  oso_national      = NULL,
                                  number_of_chunks  = 200L,
                                  scheduler_type    = "localCluster",
                                  nb_parallel_tasks = 1L,
                                  output_dir        = NULL,
                                  geodes_config     = NULL,
                                  model_cache_dir   = NULL,
                                  mask_cache_dir    = NULL,
                                  tiles             = NULL,
                                  skip_ingest       = FALSE,
                                  keep_workdir      = TRUE,
                                  quiet             = FALSE,
                                  progress_callback = NULL,
                                  cancel_path       = NULL,
                                  acquisition       = c("fenetre", "archive", "sen2cor"),
                                  correction_sen2cor = c("aucune", "biais"),
                                  s2_cache_dir      = NULL,
                                  source_s2         = NULL,
                                  moteur            = c("natif", "iota2")) {
  t0 <- Sys.time()
  acq_explicite <- !missing(acquisition)
  acquisition <- match.arg(acquisition)
  moteur <- match.arg(moteur)
  natif_demande <- identical(moteur, "natif")
  # Source Sentinel-2 (mission 096). NULL = defaut de RECONFORT (THEIA/MAJA, le
  # comportement d'avant) ; "sen2cor" = voie Sen2Cor ; "theia" = voies THEIA.
  source_s2 <- .s2_source_valider(source_s2)
  if (identical(source_s2, "sen2cor")) {
    if (acq_explicite && !identical(acquisition, "sen2cor")) {
      cli::cli_abort(
        "{.code source_s2 = \"sen2cor\"} contradicts {.code acquisition = \"{acquisition}\"}.",
        class = "nemeton_s2_source_incoherente")
    }
    acquisition <- "sen2cor"
    acq_explicite <- TRUE
  } else if (identical(source_s2, "theia") && acq_explicite &&
             identical(acquisition, "sen2cor")) {
    cli::cli_abort(
      "{.code source_s2 = \"theia\"} contradicts {.code acquisition = \"sen2cor\"}.",
      class = "nemeton_s2_source_incoherente")
  }
  # Avertissement hors calage : seulement quand l'appelant a ecrit `source_s2`
  # (`acquisition = "sen2cor"` seul garde le comportement d'avant : un
  # `cli_alert_warning`, pas de condition).
  if (!is.null(source_s2)) {
    .s2_avertir_non_calee("reconfort", if (identical(acquisition, "sen2cor")) "sen2cor" else "theia")
  }
  correction_sen2cor <- match.arg(correction_sen2cor)
  # Voie Sen2Cor (mission 095) : choisie, ou decidee plus bas par
  # `.reconfort_voie_suivante()` quand les routes THEIA/GEODES sont hors d'usage.
  voie_sen2cor <- identical(acquisition, "sen2cor")
  causes_voies <- list()
  # Voie finalement empruntee (mission 089) : inscrite dans `run_meta.json` et
  # dans la progression pour que l'app puisse la dire.
  voie_retenue <- acquisition
  # Dossier RECONFORT de la source (mission 108) : `reconfort_sen2cor` ou
  # `reconfort_theia` quand l'interrupteur `s2_dossiers_par_source()` est allume
  # ET que `source_s2` est donne ; sinon l'ancien `reconfort` (rien ne change). La
  # source PREVUE sert au dossier de travail ; la source EFFECTIVE (apres un repli
  # de voie) sert aux resultats persistes. Racine des sorties du run : `cache_dir`
  # lui-meme (historique) ou `reconfort_<source>` (voir `.reconfort_racine()`).
  dossiers_source <- !is.null(source_s2) && .s2_dossiers_actifs()
  source_prevue <- if (voie_sen2cor) "sen2cor" else "theia"
  reconfort_racine <- function() {
    if (!dossiers_source) return(cache_dir)
    .reconfort_racine(cache_dir, if (voie_sen2cor) "sen2cor" else "theia")
  }

  # --- argument validation ----------------------------------------
  if (!inherits(con, "DBIConnection")) {
    cli::cli_abort("{.arg con} must be a {.cls DBIConnection}.")
  }
  # zone_id est interpolé dans le workdir (supprimé récursivement quand
  # keep_workdir = FALSE) : entier strictement positif, rien d'autre.
  zone_id <- .reconfort_check_zone_id(zone_id)
  if (missing(cache_dir) || !is.character(cache_dir) || length(cache_dir) != 1L) {
    cli::cli_abort("{.arg cache_dir} must be a single directory path.")
  }
  if (!is.null(output_dir) &&
      (!is.character(output_dir) || length(output_dir) != 1L ||
       is.na(output_dir) || !nzchar(output_dir))) {
    cli::cli_abort("{.arg output_dir} must be NULL or a single directory path.")
  }
  if (!is.null(tiles)) .reconfort_check_tiles(tiles)
  info    <- reconfort_model_info(v_model)            # validates v_model
  s2_year <- as.integer(s2_year)
  if (is.na(s2_year)) cli::cli_abort("{.arg s2_year} must be an integer year.")
  # Garde-fou de saison : une année future n'a aucune donnée Sentinel-2 ;
  # une année dont la fenêtre d'analyse du modèle (fin `edate`) n'est pas
  # écoulée donne une dernière saison tronquée. Avertissement seulement
  # dans ce second cas (le défaut `s2_year` = année courante y tombe).
  today <- .reconfort_today()
  if (s2_year > as.integer(format(today, "%Y"))) {
    cli::cli_abort(c(
      "{.arg s2_year} = {.val {s2_year}} is in the future: no Sentinel-2 data yet.",
      i = "Latest complete season for {.val {v_model}}: {.val {reconfort_latest_complete_year(v_model, today = today)}}."
    ))
  }
  if (s2_year > reconfort_latest_complete_year(v_model, today = today)) {
    cli::cli_warn(c(
      "RECONFORT season {.val {s2_year}} is incomplete: the {.val {v_model}} analysis window ends on {.val {sprintf('%d-%s', s2_year, info$edate)}}.",
      i = "The last season is truncated and the classification degraded; prefer {.code s2_year = {reconfort_latest_complete_year(v_model, today = today)}} (see {.fn reconfort_year_bounds})."
    ))
  }
  if (is.null(date_from)) date_from <- sprintf("%d-01-01", s2_year - 1L)
  if (is.null(date_to))   date_to   <- sprintf("%d-12-31", s2_year)

  # Cooperative cancellation checker (no-op when cancel_path is NULL).
  # Polled at phase boundaries only — see .signal_cancel_reconfort().
  cancelled <- .make_cancel_checker(cancel_path)

  label   <- paste0("z", zone_id)
  workdir <- output_dir %||%
    file.path(reconfort_racine(), "reconfort", sprintf("run_z%d_S2%d", zone_id, s2_year))
  run_id  <- format(Sys.time(), "%Y%m%dT%H%M%S")

  # Le run ne supprimera (keep_workdir = FALSE / erreur) que le workdir qu'il
  # possède : marqueur posé à sa création (ou sur le chemin par défaut, sous
  # notre contrôle), jamais un output_dir préexistant. Verrou PID : deux runs
  # ne partagent jamais un même workdir.
  .reconfort_claim_workdir(workdir, adopt = is.null(output_dir))
  lock <- .reconfort_lock_workdir(workdir)
  on.exit(.reconfort_unlock_workdir(lock), add = TRUE)

  # --- progress plumbing ------------------------------------------
  phases <- c("env", "model", "mask", "tiles", "ingest", "stage", "mapprod",
              "collect", "postprocess", "persist")
  emit <- function(payload) {
    if (is.null(progress_callback)) return(invisible(NULL))
    tryCatch(progress_callback(payload), error = function(e) invisible(NULL))
  }
  idx <- 0L
  current_phase <- NA_character_
  begin <- function(name) {
    # The only cancellation checkpoint the run has: the phase about to
    # start is the first thing we can still decline to do. Raises the
    # classed condition caught below, naming the phase just completed.
    .signal_cancel_reconfort(cancelled, current_phase)
    idx <<- idx + 1L
    current_phase <<- name
    if (!quiet) cli::cli_alert_info("RECONFORT [{idx}/{length(phases)}] {name} ...")
    emit(list(current = "reconfort:phase", phase_name = name,
              completed = as.integer(idx - 1L), total = length(phases)))
  }
  emit(list(current = "reconfort:start", zone_id = zone_id,
            v_model = v_model, s2_year = s2_year))

  result <- tryCatch({
    # PHASE 1 — env (locate + validate conda/IOTA2) -----------------
    begin("env")
    env <- NA_character_
    conda_bin <- NULL
    if (!voie_sen2cor && (!natif_demande || identical(acquisition, "archive"))) {
      env_essai <- tryCatch(
        .ensure_reconfort_python(
          require_pygeodes = !skip_ingest && identical(acquisition, "archive"),
          quiet = quiet),
        error = function(e) e)
      if (inherits(env_essai, "error")) {
        # Sans environnement conda/IOTA2, ni THEIA ni GEODES ne servent : repli
        # sur Sen2Cor seulement si la voie n'a pas ete imposee.
        if (acq_explicite) stop(env_essai)
        causes_voies$fenetre <- causes_voies$archive <-
          paste("conda/IOTA2 environment unavailable:", conditionMessage(env_essai))
        .reconfort_avertir_repli_sen2cor(causes_voies)
        voie_sen2cor <- TRUE
        voie_retenue <- "sen2cor"
      } else {
        env <- env_essai
      }
    }
    if (!voie_sen2cor && !natif_demande) {
      conda_bin <- .reconfort_conda_binary()
      # defects #9 / #10: unpatched, IOTA2 crashes at its first steps (label
      # parsing, dask task launch). Warn up front rather than let it fail later.
      env_defects <- .reconfort_env_defects(conda_bin, env)
      if (length(env_defects)) {
        cli::cli_warn(c(
          "The RECONFORT env is missing the iota2 repair{?s} {.val {env_defects}} (pandas < 3, task_launcher.py on PATH).",
          i = "IOTA2 is expected to fail; run {.file repair_iota2_env.sh} on the {.val {env}} env, then re-run."
        ))
      }
      # defect #12: unpatched, the probability map is clamped at 255 and the
      # continuous score comes out compressed (~24..58 instead of 1..100). The
      # class map and the alerts are unaffected, so warn rather than abort.
      if (!.reconfort_probamap_fixed(conda_bin, env)) {
        cli::cli_warn(c(
          "iota2 is missing the probability-map fix (defect #12) \u2014 probabilities will be clamped at 255.",
          i = "The continuous score will be compressed (~24..58 instead of 1..100); classes and alerts are unaffected.",
          i = "Run {.file repair_iota2_env.sh} on the {.val {env}} env, then re-run."
        ))
      }
    }

    # PHASE 2 — model fetch ----------------------------------------
    begin("model")
    model_path <- ensure_reconfort_model(v_model, cache_dir = model_cache_dir,
                                         quiet = quiet)

    # AOI resolved once, up front: it drives the broadleaf mask, the scene
    # clip and the ground-truth points (all AOI-local — spec 021 prod).
    aoi <- if (!is.null(con) && !is.null(zone_id)) {
      tryCatch(.get_zone_aoi(con, zone_id), error = function(e) NULL)
    } else NULL
    # Project zones occasionally carry a degenerate ring (duplicate vertex)
    # that survives GEOS/terra planar ops (mask, crop) but aborts s2 later
    # (tile resolution against the longlat grid). Repair once at the source
    # so every AOI-local consumer downstream sees a valid geometry.
    if (!is.null(aoi)) {
      aoi <- tryCatch(sf::st_make_valid(aoi), error = function(e) aoi)
    }
    do_crop <- isTRUE(aoi_crop) && !is.null(aoi)

    # PHASE 3 — mask resolution ------------------------------------
    begin("mask")
    do_mask <- !isFALSE(binary_mask)
    oso_nat <- oso_national %||% .reconfort_oso_national_path()
    mask_path <- if (!do_mask) {
      NA_character_
    } else if (is.character(binary_mask)) {
      ensure_reconfort_oso_mask(local_path = binary_mask, verify = FALSE,
                                quiet = quiet)
    } else if (do_crop && !is.null(oso_nat) && file.exists(oso_nat)) {
      # Broadleaf mask cut from the national OSO for this AOI (the upstream
      # partial mask does not cover most of France — incl. the Jura).
      p <- file.path(cache_dir, sprintf("oso_broadleaf_zone_%s.tif", zone_id))
      dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
      .reconfort_oso_broadleaf_mask(oso_nat, aoi, p)
    } else {
      ensure_reconfort_oso_mask(cache_dir = mask_cache_dir, quiet = quiet)
    }

    # PHASE 4 — AOI -> tiles ---------------------------------------
    begin("tiles")
    if (is.null(tiles)) {
      if (is.null(aoi)) {
        cli::cli_abort("Cannot resolve AOI for zone {.val {zone_id}}.")
      }
      tiles <- reconfort_aoi_tiles(aoi, prefix = TRUE)
      if (length(tiles) == 0L) {
        cli::cli_abort("Zone {.val {zone_id}} resolved to no Sentinel-2 tile.")
      }
      .reconfort_check_tiles(tiles)
    }

    # PHASE 5 — ingest S2 ------------------------------------------
    # When cropping (AOI available), the ingestion streams each archive and
    # clips it to the AOI window in-flight — download+extract+crop+delete one
    # scene at a time. This turns a multi-hour full-tile run into minutes,
    # fixes IOTA2's reference-grid bug AND caps peak disk near a single
    # archive (~GB) instead of whole-tile archives + extracted (~460 GB).
    begin("ingest")
    s2_dl_root <- file.path(workdir, "s2_download")
    # Cache durable des scenes decoupees sur l'AOI (mission 110), hors du
    # dossier de travail : il survit a keep_workdir = FALSE.
    scenes_cache <- if (do_crop)
      file.path(reconfort_racine(), "reconfort", "s2_scenes")
    if (voie_sen2cor) {
      # Voie Sen2Cor : aucune archive, les scenes se lisent a l'etape suivante.
      extracted <- NULL
    } else if (skip_ingest) {
      # Streaming ingest writes the AOI-cropped scenes straight into
      # extracted/<tile>/, so a resumed run reads them as-is.
      extracted <- file.path(s2_dl_root, "extracted", tiles)
      # Reprise : chaque tuile doit avoir des scenes extraites, sinon IOTA2
      # tournerait des heures sur une serie vide (audit 1.0).
      vides <- .reconfort_tuiles_sans_scene(file.path(s2_dl_root, "extracted"), tiles)
      if (length(vides)) {
        cli::cli_abort(c(
          "{.arg skip_ingest} = TRUE but no extracted scene for tile{?s} {.val {vides}}.",
          i = "Expected under {.path {file.path(s2_dl_root, 'extracted')}}; re-run with {.code skip_ingest = FALSE}."
        ))
      }
      # Les scenes extraites ne portent pas d'annee : un dossier dont le dernier
      # run est d'une autre annee les a ecrasees. Sans aucun run termine, on ne
      # peut rien dire : on laisse passer (reprise d'un run interrompu).
      dernier_run <- .reconfort_dernier_run(workdir)
      if (.reconfort_autre_annee(dernier_run, s2_year)) {
        annee_trouvee <- .reconfort_annee_run(dernier_run)
        cli::cli_abort(c(
          "{.arg skip_ingest} = TRUE but the last run of the working directory is for year {.val {annee_trouvee}}, not {.val {s2_year}}.",
          i = "Its extracted scenes are not those of {.val {s2_year}}; re-run with {.code skip_ingest = FALSE}."
        ), class = "nemeton_reconfort_reprise_autre_annee")
      }
    } else {
      acq <- acquisition
      if (identical(acq, "fenetre") && !do_crop) {
        cli::cli_alert_info("No AOI crop: reading full archives ({.code acquisition = \"archive\"}).")
        causes_voies$fenetre <- "no AOI crop, window route needs an AOI"
        acq <- "archive"
      } else if (identical(acq, "fenetre") && !acq_explicite &&
                 !.reconfort_fenetre_cles_presentes()) {
        causes_voies$fenetre <- "THEIA keys (TLD_ACCESS_KEY / TLD_SECRET_KEY) not set"
        cli::cli_warn(c(
          "THEIA keys ({.envvar TLD_ACCESS_KEY} / {.envvar TLD_SECRET_KEY}) not set: falling back to {.code acquisition = \"archive\"} (full GEODES archives).",
          i = "Set the keys to read only the AOI windows."))
        acq <- "archive"
      }
      # Voie fenetre explicite sans cles : erreur claire avant tout travail.
      if (identical(acq, "fenetre")) .reconfort_fenetre_verifier_acces()
      # Sonde du catalogue THEIA (mission 089) : indisponible -> repli GEODES
      # (voie non imposee) ou erreur lisible (voie imposee) ; 401/403 -> erreur,
      # jamais de repli silencieux.
      if (identical(acq, "fenetre")) {
        sonde <- .reconfort_stac_sonde()
        if (identical(sonde$etat, "refuse")) {
          .reconfort_stac_abort_refuse(sonde$hote, sonde$cause)
        } else if (identical(sonde$etat, "indisponible")) {
          if (acq_explicite) .reconfort_stac_abort_indisponible(sonde$hote, sonde$cause)
          causes_voies$fenetre <- sprintf("THEIA STAC catalogue unavailable (%s): %s",
                                          sonde$hote, sonde$cause)
          .reconfort_avertir_repli_archive(sonde$cause)
          suivante <- .reconfort_voie_suivante("fenetre")
          if (!is.na(suivante)) acq <- suivante
        }
      }
      ingerer <- function(voie) {
        voie_retenue <<- voie
        emit(list(current = "reconfort:voie", acquisition = voie,
                  causes_repli = causes_voies))
        tryCatch(
          reconfort_ingest_s2(aoi = if (do_crop) aoi else NULL,
                              acquisition = voie,
                              tiles = tiles, date_from = date_from,
                              date_to = date_to, s2_root = s2_dl_root,
                              geodes_config = geodes_config, quiet = quiet,
                              progress_callback = progress_callback,
                              scenes_cache = scenes_cache),
          error = function(e) e)
      }
      ing <- ingerer(acq)
      # Le catalogue a lache en cours d'ingest alors que la sonde passait : meme
      # traitement que la sonde (repli GEODES, ou erreur lisible si imposee).
      if (inherits(ing, "error") && identical(acq, "fenetre") &&
          identical(.reconfort_stac_classer_erreur(ing), "indisponible")) {
        cause <- sub("\n.*$", "", conditionMessage(ing))
        if (acq_explicite) {
          .reconfort_stac_abort_indisponible(
            .reconfort_url_hote(.theia_stac_api("FR")), cause)
        }
        causes_voies$fenetre <- cause
        .reconfort_avertir_repli_archive(cause)
        acq <- .reconfort_voie_suivante("fenetre")
        if (!is.na(acq)) ing <- ingerer(acq) else acq <- "fenetre"
      }
      if (inherits(ing, "error")) {
        # Derniere voie IOTA2 en echec : Sen2Cor, sauf voie imposee par l'appelant.
        if (acq_explicite || !identical(.reconfort_voie_suivante(acq), "sen2cor")) {
          stop(ing)
        }
        causes_voies[[acq]] <- conditionMessage(ing)
        .reconfort_avertir_repli_sen2cor(causes_voies)
        voie_sen2cor <- TRUE
        voie_retenue <- "sen2cor"
        extracted <- NULL
      } else {
        extracted <- ing$extracted
      }
    }
    # Chaine native effective : moteur natif et pas de repli Sen2Cor.
    voie_natif <- natif_demande && !voie_sen2cor
    if (!voie_sen2cor && !voie_natif) {
    # Chunk by rows — the only lever that caps the classification's peak
    # memory (a single chunk goes past 20 GB on a 930x952 AOI and gets the R
    # session killed by systemd-oomd). Safe only on an iota2 patched for
    # defect #11: unpatched, chunk 0 keeps an uncut region mask and OTB
    # aborts on a dimension mismatch. Stay on the (memory-hungry) single
    # chunk rather than abort the run for those.
    # La sonde #11 vaut pour tout decoupage (> 1 chunk), avec ou sans AOI :
    # avant, elle n'etait faite qu'en mode decoupe et les 200 chunks par
    # defaut d'un run pleine tuile avortaient sur le chunk 0 (audit 1.0).
    default_chunks <- isTRUE(number_of_chunks == 200L)
    if (isTRUE(as.integer(number_of_chunks) > 1L) &&
        !.reconfort_chunk_mask_fixed(conda_bin, env)) {
      if (default_chunks) {
        cli::cli_warn(c(
          "iota2 is missing the chunk-0 mask fix (defect #11) \u2014 classifying in a single chunk.",
          i = "Peak memory goes past 20 GB and may get this session killed by the OOM killer.",
          i = "Run {.file repair_iota2_env.sh} on the {.val {env}} env to enable chunking."
        ))
        number_of_chunks <- 1L
      } else {
        # Valeur explicite respectee, mais l'echec previsible est annonce.
        cli::cli_warn(c(
          "iota2 is missing the chunk-0 mask fix (defect #11) but {.arg number_of_chunks} = {.val {number_of_chunks}}.",
          i = "OTB is expected to abort on chunk 0; run {.file repair_iota2_env.sh} on the {.val {env}} env, or pass {.code number_of_chunks = 1}."
        ))
      }
    } else if (default_chunks && do_crop) {
      number_of_chunks <- .reconfort_chunk_count(mask_path,
                                                 aoi_dims = .reconfort_aoi_dims(aoi))
    }
    if (do_crop) {
      # NOTE: this does NOT disable the Dask cluster — IOTA2 spawns
      # `distributed.worker`s whatever the scheduler_type (seen in the OTB
      # classification logs on 2026-07-13, cfg said "debug"). Kept because
      # every validated run so far carried it.
      if (identical(scheduler_type, "localCluster")) scheduler_type <- "debug"
    }

    # PHASE 6 — stage the working dir ------------------------------
    begin("stage")
    glue <- .reconfort_glue_dir()
    .reconfort_stage_workdir(workdir, glue)
    .reconfort_stage_model(workdir, model_path, v_model)
    if (do_mask) .reconfort_stage_mask(workdir, mask_path)
    s2_path <- .reconfort_stage_s2_layout(workdir, s2_year, tiles, extracted)
    # AOI-local ground truth so IOTA2's part-1 sampling has points inside the
    # clipped envelope (the global random_points.shp would not intersect).
    if (do_crop) {
      tryCatch(
        .reconfort_write_aoi_ground_truth(
          file.path(workdir, "iota2", "vector_db", "random_points.shp"),
          aoi, n_classes = info$n_classes),
        error = function(e) cli::cli_alert_warning(
          "AOI ground-truth generation failed: {conditionMessage(e)}"))
    }

    cfg <- file.path(workdir, "config_file_map_production_nemeton.cfg")
    .reconfort_write_cfg(cfg, list(
      label               = label,
      S2_year             = as.character(s2_year),
      S2_path             = normalizePath(s2_path, mustWork = FALSE),
      number_of_chunks    = as.character(number_of_chunks),
      list_tiles          = paste(tiles, collapse = " "),
      v_model             = v_model,
      mask_final_maps     = if (do_mask) "True" else "False",
      path_to_binary_mask = "",
      scheduler_type      = scheduler_type,
      nb_parallel_tasks   = as.character(nb_parallel_tasks)
    ))

    # PHASE 7 — map production (IOTA2 x2 + mask + score) -----------
    begin("mapprod")
    .reconfort_reset_finished_results(workdir, label, s2_year, quiet = quiet)
    st <-.reconfort_run_py(conda_bin, env,
                            file.path(workdir, "run_map_production_reconfort.py"),
                            cfg, workdir, quiet = quiet)
    if (!identical(as.integer(st), 0L)) {
      # Ask systemd what became of the scope instead of reading the exit status
      # (Couchey, 2026-09-03: `conda run` returned 1 while the scope had been
      # OOM-killed at an 11.5 G peak under a 12 G ceiling — the status named the
      # dead dask worker, not the cause), and carry IOTA2's own state along.
      cli::cli_abort(c(
        .capped_failure_message(
          sprintf("RECONFORT map production (zone %s)", zone_id),
          st, .reconfort_memory_max(), .reconfort_py_verdict(st)),
        .reconfort_iota2_diagnosis(workdir, label, s2_year, number_of_chunks)
      ))
    }

    }  # fin de la voie IOTA2 (stage + mapprod)

    # Voie Sen2Cor : modele SharkRF en R, pile de 134 caracteristiques, sorties de
    # la voie IOTA2. INDICATIF, NON VALIDE (mission 095).
    rasters_sc <- NULL
    if (voie_natif) {
      begin("stage")
      modele_rf <- reconfort_sharkrf_lire(model_path,
                                          cache_dir = file.path(reconfort_racine(), "reconfort", "sharkrf"))
      # Chaque tuile sur sa propre grille (B2 de sa premiere date), avec ses scenes ;
      # toutes les scenes ingerees, comme IOTA2 (qui interpole avec chaque date
      # d'entree, y compris apres la derniere date de grille du modele).
      begin("mapprod")
      final_natif <- file.path(workdir, "results",
                               sprintf("iota2_results_classif_labels-%s-S2_%s", label, s2_year),
                               "final")
      # Carte BRUTE comme IOTA2 (decision de Pascal du 2026-12-04) : toute l'image dans
      # l'empreinte, sans masque OSO ; le masque s'applique ensuite (etape ci-dessous).
      par_tuile <- lapply(seq_along(tiles), function(i) {
        ex_i <- extracted[basename(extracted) == tiles[[i]]]
        if (length(ex_i) != 1L) {
          cli::cli_abort("No single extracted directory for tile {.val {tiles[[i]]}}.")
        }
        sc <- .reconfort_natif_scenes(ex_i)
        .reconfort_carte_natif(
          scenes = sc, modele = modele_rf,
          grille = .reconfort_natif_fichier_bande(sc$dossier[[1L]], "B2"),
          masque_path = NULL,
          s2_year = s2_year, v_model = v_model,
          # Erosion de l'empreinte de 4 pixels comme IOTA2 ; l'option interne ne sert
          # qu'aux tests sur de minuscules grilles synthetiques.
          erosion_px = getOption("nemeton.reconfort_natif_erosion_px", 4L),
          final_dir = if (length(tiles) == 1L) final_natif else
            file.path(workdir, "natif_tuiles", tiles[[i]]),
          quiet = quiet)
      })
      names(par_tuile) <- tiles
      rasters_sc <- if (length(tiles) == 1L) par_tuile[[1L]] else
        .reconfort_natif_assembler(par_tuile, final_natif)
      # Les cartes par tuile ne servent plus une fois la zone assemblee.
      if (length(tiles) > 1L) {
        unlink(file.path(workdir, "natif_tuiles"), recursive = TRUE, force = TRUE)
      }
      # Masque OSO : meme regle que l'etape de masquage d'IOTA2 (phase 7), deux moteurs.
      if (do_mask) rasters_sc <- .reconfort_natif_appliquer_masque(rasters_sc, mask_path)
    }
    if (voie_sen2cor) {
      if (is.null(aoi)) {
        cli::cli_abort("{.code acquisition = \"sen2cor\"} needs the zone AOI (zone {.val {zone_id}} has none).")
      }
      begin("stage")
      modele_rf <- reconfort_sharkrf_lire(model_path,
                                          cache_dir = file.path(reconfort_racine(), "reconfort", "sharkrf"))
      begin("mapprod")
      cli::cli_alert_warning(.RECONFORT_SEN2COR_MENTION)
      rasters_sc <- .reconfort_carte_sen2cor(
        aoi = aoi, modele = modele_rf, s2_year = s2_year,
        final_dir = file.path(workdir, "results",
                              sprintf("iota2_results_classif_labels-%s-S2_%s", label, s2_year),
                              "final"),
        mask_path = if (do_mask) mask_path else NULL, tiles = tiles,
        v_model = v_model,
        s2_cache_dir = if (dossiers_source) {
          .s2_dossier_si_source(
            s2_cache_dir %||% .reconfort_s2_cache_source(cache_dir), "sen2cor")
        } else {
          s2_cache_dir %||% .reconfort_s2_cache_defaut(cache_dir)
        },
        work_dir = file.path(workdir, "sen2cor"),
        correction = correction_sen2cor, quiet = quiet)
    }

    # PHASE 8 — collect outputs ------------------------------------
    begin("collect")
    rasters <- rasters_sc %||% .reconfort_collect_outputs(workdir, label, s2_year)
    # The upstream driver does not check the IOTA2 subprocess return
    # code; verify the continuous score actually landed.
    if (is.na(rasters$continuous_score)) {
      cli::cli_abort(c(
        "RECONFORT produced no continuous-score raster for zone {.val {zone_id}}.",
        i = "Expected under {.path {rasters$final_dir}} \u2014 the IOTA2 run may have failed silently (RAM/scheduler/data).",
        .reconfort_iota2_diagnosis(workdir, label, s2_year, number_of_chunks)
      ))
    }

    # PHASE 9 — postprocess: rasters → centroïdes de cluster → table `alert`
    # (L3, spec 021). Best-effort : un run réel peut légitimement ne produire
    # aucun patch, et on ne veut jamais qu'un accroc de post-process jette un
    # run IOTA2 de plusieurs heures. Échecs → warn.
    #
    # Phase B (spec 008 §15 / ADR-013 A5) — re-persistance pixel. Les
    # centroïdes (`alerts_sf`) sont RENVOYÉS dans le résultat (consommés en
    # mémoire par `indicateur_r5_deperissement()`, parité FORDEAD) ET
    # ré-insérés dans `alert` comme entités raster/cluster géoréférencées
    # (sans placette), stratégie replace-by-window sur la fenêtre du run.
    begin("postprocess")
    classif_for_alerts <- if (!is.na(rasters$classif_masked))
      rasters$classif_masked else rasters$classif
    # Fin de la fenêtre de téléchargement, jamais postérieure au jour du run
    # (date_to vaut s2_year-12-31 par défaut : alertes datées dans le futur).
    trigger_date <- tryCatch(as.Date(date_to), error = function(e) today)
    if (is.na(trigger_date) || trigger_date > today) trigger_date <- today
    alerts_sf <- tryCatch(
      .postprocess_reconfort_rasters(
        list(classif = classif_for_alerts,
             continuous_score = rasters$continuous_score),
        species = info$species, trigger_date = trigger_date),
      error = function(e) {
        cli::cli_warn("RECONFORT post-process (clustering) failed: {conditionMessage(e)}")
        NULL
      })
    n_alerts <- tryCatch(
      # Idempotent : un re-run efface les alertes reconfort_dieback
      # antérieures de la zone avant ré-insertion (replace = TRUE).
      .insert_reconfort_alerts(con, alerts_sf, zone_id = zone_id,
                               replace = TRUE),
      error = function(e) {
        cli::cli_warn("RECONFORT alert insertion failed: {conditionMessage(e)}")
        NA_integer_
      })

    # PHASE 10 — persist CRswir/CRre features for the pixel diagnostic
    # (L5, spec 021). Best-effort, recomputed from the ingested S2
    # (option B). Skips quietly if no scene is enumerable so a heavy run
    # is never discarded over a diagnostic detail. Bundle lands at
    # <cache_dir>/zone_<id>/run_<run_id>/ for read_reconfort_pixel_series().
    begin("persist")
    # Persist the classified raster as the flat zone mask consumed by
    # read_reconfort_alert_mask() / create_validation_sampling_plan()
    # (source = "RECONFORT") — the RECONFORT mirror of FORDEAD's
    # dieback_mask. Best-effort.
    tryCatch({
      zdir <- file.path(reconfort_racine(), sprintf("zone_%s", zone_id))
      if (!dir.exists(zdir)) dir.create(zdir, recursive = TRUE, showWarnings = FALSE)
      if (!is.na(classif_for_alerts) && file.exists(classif_for_alerts)) {
        file.copy(classif_for_alerts,
                  file.path(zdir, sprintf("reconfort_mask_%s.tif", run_id)),
                  overwrite = TRUE)
      }
      # Cache the display rasters (continuous score + probability),
      # run-scoped, so they reappear after a project reload via
      # reconfort_cache_manifest() — the workdir holding the originals is
      # transient (removed when keep_workdir = FALSE).
      proba_src <- if (!is.na(rasters$probability_masked))
        rasters$probability_masked else rasters$probability
      for (cp in list(
        list(src = rasters$continuous_score,
             dst = sprintf("reconfort_score_%s.tif", run_id)),
        list(src = proba_src,
             dst = sprintf("reconfort_proba_%s.tif", run_id)))) {
        if (!is.na(cp$src) && file.exists(cp$src)) {
          file.copy(cp$src, file.path(zdir, cp$dst), overwrite = TRUE)
        }
      }
    }, error = function(e)
      cli::cli_warn("RECONFORT persist (cache layers) failed: {conditionMessage(e)}"))

    # Racine des scenes du diagnostic : la vue `S2_data` de la voie IOTA2, ou, en
    # natif (aucun staging), les scenes ingerees ; meme enumeration, meme bundle.
    racine_scenes <- if (voie_natif) file.path(s2_dl_root, "extracted") else
      file.path(workdir, "S2_data")
    features_bundle <- if (voie_sen2cor) NA_character_ else tryCatch({
      # Natif : bornee aux tuiles du run (l'arbre `extracted/` peut en porter d'autres).
      scenes <- if (voie_natif) {
        do.call(c, lapply(file.path(racine_scenes, tiles), .enumerate_reconfort_s2_scenes))
      } else .enumerate_reconfort_s2_scenes(racine_scenes)
      if (!length(scenes)) {
        cli::cli_warn("RECONFORT persist: no S2 scene enumerable under {.path {racine_scenes}} \u2014 pixel diagnostic skipped.")
        NA_character_
      } else {
        stacks <- .build_reconfort_feature_stacks(scenes)
        bdir <- file.path(reconfort_racine(), sprintf("zone_%s", zone_id),
                          sprintf("run_%s", run_id))
        .write_reconfort_features_bundle(bdir, stacks, run_meta = list(
          zone_id = zone_id, run_id = run_id, species = info$species,
          v_model = v_model, n_classes = info$n_classes,
          date_from = date_from, date_to = date_to))
        # The bundle is on disk now. Drop the per-date intermediates and the
        # stacks here rather than at the end of the enclosing tryCatch (which
        # runs on through meta assembly) — they are the run's largest R-side
        # footprint and nothing downstream needs them.
        if (!is.null(stacks$tmpdir) && dir.exists(stacks$tmpdir)) {
          unlink(stacks$tmpdir, recursive = TRUE, force = TRUE)
        }
        rm(stacks, scenes)
        gc(verbose = FALSE)
        bdir
      }
    }, error = function(e) {
      cli::cli_warn("RECONFORT persist (features bundle) failed: {conditionMessage(e)}")
      NA_character_
    })

    elapsed <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    meta <- list(
      tool = "reconfort", status = "completed",
      zone_id = zone_id, run_id = run_id, tiles = tiles, s2_year = s2_year,
      date_from = date_from, date_to = date_to,
      v_model = v_model, species = info$species, n_classes = info$n_classes,
      masked = do_mask, mask = if (do_mask) mask_path else NA_character_,
      env = env, scheduler_type = scheduler_type,
      rasters = rasters, n_alerts = n_alerts,
      features_bundle = features_bundle, elapsed_sec = elapsed,
      generated_at = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z")
    )
    meta$acquisition <- voie_retenue
    if (voie_natif) meta$moteur <- "natif"
    if (length(causes_voies)) meta$causes_repli <- causes_voies
    # Source effective (mission 096), seulement quand l'appelant a ecrit
    # `source_s2` : sen2cor si la voie finale l'est (choisie ou par repli),
    # theia sinon (fenetre ou archive : meme MAJA).
    if (!is.null(source_s2)) {
      meta <- c(meta, .s2_meta_source(
        "reconfort", if (voie_sen2cor) "sen2cor" else "theia",
        demandee = source_s2,
        repli = voie_sen2cor && !identical(acquisition, "sen2cor"),
        cause = if (length(causes_voies)) paste(unlist(causes_voies), collapse = "; ") else NA_character_))
    }
    if (voie_sen2cor) {
      meta$source_reflectances <- "sen2cor"
      meta$mention <- .RECONFORT_SEN2COR_MENTION
      meta$correction_sen2cor <- correction_sen2cor
    }
    meta_path <- .reconfort_write_run_meta(
      file.path(rasters$final_dir, "run_meta.json"), meta)
    # Interrupteur allume : temoin du run (mission 108), a cote des copies
    # `zone_<id>/` : survit a la suppression du dossier de travail et dit a
    # `reconfort_resultat_existant()` l'annee, la source et la date du run. Apres
    # un repli de voie, le `final/` est aussi COPIE (jamais deplace) dans le
    # dossier de la source effective : celui du dossier de travail de la source
    # prevue, dont `run_meta.json` dit une autre source, est ecarte par les
    # lecteurs. Best-effort.
    if (dossiers_source) {
      tryCatch({
        zt <- file.path(reconfort_racine(), sprintf("zone_%d", zone_id))
        dir.create(zt, recursive = TRUE, showWarnings = FALSE)
        writeLines(jsonlite::toJSON(list(
          run_id = run_id, zone_id = zone_id, s2_year = s2_year,
          acquisition = voie_retenue, generated_at = meta$generated_at,
          source_s2 = if (voie_sen2cor) "sen2cor" else "theia"),
          auto_unbox = TRUE), file.path(zt, sprintf("reconfort_run_%s.json", run_id)))
      }, error = function(e) NULL)
      source_effective <- if (voie_sen2cor) "sen2cor" else "theia"
      if (!identical(source_effective, source_prevue)) {
        tryCatch({
          dest <- file.path(.reconfort_racine(cache_dir, source_effective), "reconfort",
                            basename(workdir), "results",
                            basename(dirname(rasters$final_dir)))
          if (!dir.exists(file.path(dest, "final"))) {
            dir.create(dest, recursive = TRUE, showWarnings = FALSE)
            file.copy(rasters$final_dir, dest, recursive = TRUE)
          }
        }, error = function(e) {
          cli::cli_warn("RECONFORT: the {.path final/} folder could not be copied to the {.val {source_effective}} folder: {conditionMessage(e)}")
        })
      }
    }

    if (!quiet) cli::cli_alert_success(
      "RECONFORT: zone {.val {zone_id}} done ({length(tiles)} tile{?s}, model {.val {v_model}}).")
    emit(list(current = "reconfort:complete", zone_id = zone_id,
              completed = length(phases), total = length(phases)))

    list(status = "completed", zone_id = zone_id, run_id = run_id,
         tiles = tiles, s2_year = s2_year, v_model = v_model,
         species = info$species, workdir = workdir, rasters = rasters,
         n_alerts = n_alerts, alerts_sf = alerts_sf,
         features_bundle = features_bundle,
         meta = meta_path, elapsed_sec = elapsed)
  },
  nemeton_cancelled = function(cnd) {
    # Cooperative cancellation observed at a phase boundary. The phase
    # that was running finished; we decline the next one. Nothing is
    # rolled back: the ingested scenes and whatever IOTA2 already wrote
    # stay under `workdir` (kept below, `keep_workdir` notwithstanding)
    # so the run can be resumed instead of restarted from scratch.
    elapsed <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    if (!quiet) cli::cli_alert_info(
      "RECONFORT: zone {.val {zone_id}} cancelled after phase {.val {cnd$phase}}.")
    emit(list(current = "reconfort:cancelled", zone_id = zone_id,
              phase_name = cnd$phase,
              # `idx` was not incremented for the declined phase, so it
              # is exactly the number of phases that ran to completion.
              completed = as.integer(idx), total = length(phases),
              elapsed_sec = elapsed))
    list(status = "cancelled", phase = cnd$phase,
         message = conditionMessage(cnd),
         zone_id = zone_id, run_id = run_id,
         tiles = tiles, s2_year = s2_year, v_model = v_model,
         species = info$species, workdir = workdir, rasters = NULL,
         n_alerts = NA_integer_, alerts_sf = NULL,
         features_bundle = NA_character_,
         meta = NA_character_, elapsed_sec = elapsed)
  },
  error = function(e) {
    emit(list(current = "reconfort:error", zone_id = zone_id,
              error_message = conditionMessage(e)))
    if (!keep_workdir && .reconfort_workdir_removable(workdir, cache_dir)) {
      unlink(workdir, recursive = TRUE)
    }
    cli::cli_abort(c("RECONFORT dieback run failed.", x = "{conditionMessage(e)}"),
                   parent = e)
  })

  # A cancelled run keeps its working directory whatever `keep_workdir`
  # says: the point of a cooperative cancel is that what was already
  # produced stays usable, otherwise cancelling costs as much as failing.
  if (!keep_workdir && !identical(result$status, "cancelled") &&
      .reconfort_workdir_removable(workdir, cache_dir)) {
    unlink(workdir, recursive = TRUE)
  }
  invisible(result)
}
