#' Sentinel-2 bands required by FORDEAD 2.x
#'
#' Six raw bands consumed by FORDEAD's `FordeadProcess` class:
#'
#' - **B11, B8A, B12** — needed for the calibrated CRSWIR index
#'   `B11 / (B8A + (B12 - B8A) / (2185.7 - 864) * (1610.4 - 864))`.
#' - **B02, B04, B05** — used by the built-in cloud / shadow / soil
#'   masks (cf. fordead 2.x's `FordeadConfig` defaults).
#'
#' Differs from the FAST pipeline ([ingest_sentinel2_timeseries()]),
#' which only needs `c("B04", "B08", "B12")` for NDVI / NBR.
#'
#' Used as the canonical `bands` argument to
#' `ingest_s2_raw_bands_to_cache()` inside [run_fordead_dieback()]'s
#' phase-0 ingest. Exported so downstream callers (tests, custom
#' pipelines) reference one source of truth rather than hardcoding the
#' list.
#'
#' @format Character vector of length 6.
#' @keywords internal
#' @noRd
#' @examples
#' FORDEAD_BANDS
FORDEAD_BANDS <- c("B02", "B04", "B05", "B8A", "B11", "B12")


# `.get_zone_aoi()` moved to `R/zone_aoi.R` in spec 012 so both
# FORDEAD and FAST share a single AOI resolver.


#' FORDEAD Dieback Detection Pipeline (E6.c.1, spec 008)
#'
#' @description
#' R-side orchestrator that drives the five FORDEAD steps via
#' \pkg{reticulate}. The post-processing of output rasters into
#' POINT clusters and the persistence into the \code{alert} table
#' live in [`R/fordead_postprocess.R`] (chantier E6.c.2). When
#' invoked here without `con`, this function only produces the
#' rasters and returns their paths.
#'
#' Calibration is **frozen** on the values published by the
#' ONF/DSF FORDEAD validation report (Bernard & Doridant 2024,
#' cf. ADR-013 §G5):
#'
#' \itemize{
#'   \item `vegetation_index = "CRSWIR"`
#'   \item `threshold_anomaly = 0.16`
#'   \item Two years of training, three consecutive anomalies for
#'     a confirmed detection.
#' }
#'
#' These defaults are not exposed in the UI; advanced callers may
#' still override them programmatically.
#'
#' @name fordead_pipeline
NULL


# FORDEAD est mono-indice : seul CRSWIR (calibré ONF/DSF 2024) est
# reconnu. Les anciens NDVI / NDWI « tolérés pour la recherche » ont été
# retirés (ils n'étaient ni calibrés ni exposés dans l'app, qui est
# verrouillée sur CRSWIR). Toute autre valeur est rejetée.
.fordead_supported_vi <- c("CRSWIR")


#' Validate `run_fordead_dieback()` arguments
#'
#' Runs cheap, deterministic checks only — heavy validation (CRS
#' consistency, raster paths, etc.) is left to the FORDEAD steps
#' themselves so that we surface real Python errors instead of
#' double-checking.
#'
#' @keywords internal
.validate_fordead_args <- function(dates_training,
                                   dates_monitoring,
                                   vegetation_index,
                                   threshold_anomaly,
                                   output_dir) {
  # `allow_open_end` : une fin NA (saisie comme NA, pas une chaîne
  # illisible) signifie « ouverte / dernière scène » -- documenté pour
  # dates_monitoring mais refusé jusqu'ici (audit 1.0).
  .check_dates <- function(x, name, allow_open_end = FALSE) {
    if (length(x) != 2L) {
      cli::cli_abort("{.arg {name}} must be a length-2 vector.")
    }
    d <- tryCatch(suppressWarnings(as.Date(x)),
                  error = function(e) as.Date(c(NA, NA)))
    open_end <- isTRUE(allow_open_end) && is.na(x[2L])
    bad <- is.na(d)
    if (open_end) bad[2L] <- FALSE
    if (any(bad)) {
      cli::cli_abort("{.arg {name}} contains values that cannot be parsed as dates.")
    }
    if (!is.na(d[2]) && d[2] < d[1]) {
      cli::cli_abort("{.arg {name}}[2] must be on or after {.arg {name}}[1].")
    }
    d
  }
  d_train <- .check_dates(dates_training,   "dates_training")
  d_mon   <- .check_dates(dates_monitoring, "dates_monitoring",
                          allow_open_end = TRUE)
  if (d_mon[1] < d_train[1]) {
    cli::cli_abort("{.arg dates_monitoring}[1] must be on or after {.arg dates_training}[1].")
  }

  supported_vi <- .fordead_supported_vi
  if (!is.character(vegetation_index) || length(vegetation_index) != 1L ||
      !vegetation_index %in% supported_vi) {
    cli::cli_abort(c(
      "{.arg vegetation_index} must be one of {.val {supported_vi}}.",
      i = "Default {.val CRSWIR} is the calibrated value (Bernard & Doridant 2024)."
    ))
  }

  if (!is.numeric(threshold_anomaly) || length(threshold_anomaly) != 1L ||
      is.na(threshold_anomaly) ||
      threshold_anomaly < 0.05 || threshold_anomaly > 0.50) {
    cli::cli_abort("{.arg threshold_anomaly} must be a numeric scalar in [0.05, 0.50].")
  }

  if (!is.character(output_dir) || length(output_dir) != 1L ||
      !nzchar(output_dir)) {
    cli::cli_abort("{.arg output_dir} must be a non-empty string.")
  }
  # Forme canonique ISO texte, seule acceptée en aval par
  # .build_fordead_config() : des `Date` passaient ici puis étaient
  # refusées après l'ingestion, soit après des heures de téléchargement
  # (audit 1.0).
  invisible(list(
    dates_training_d     = d_train,
    dates_monitoring_d   = d_mon,
    dates_training_chr   = format(d_train, "%Y-%m-%d"),
    dates_monitoring_chr = format(d_mon, "%Y-%m-%d")
  ))
}


# Élagage des sorties FORDEAD d'une zone (idempotence disque, replace) :
# supprime les `dieback_mask_<id>.tif` et `model_<id>/` des runs
# ANTÉRIEURS au run courant `run_ts` (horodatage YYYYMMDDTHHMMSS, ordre
# lexicographique = ordre chronologique). Les sorties d'un run plus récent
# -- un run concurrent lancé après celui-ci sur la même zone -- ne sont
# jamais touchées : c'est lui qui élaguera à sa fin (audit 1.0).
.prune_fordead_outputs <- function(zone_dir, run_ts, prune_mask = TRUE,
                                   prune_bundle = TRUE) {
  run_of <- function(x, prefix, suffix = "") {
    sub(paste0("^", prefix, "(.*)", suffix, "$"), "\\1", basename(x))
  }
  if (isTRUE(prune_mask)) {
    old <- list.files(zone_dir, pattern = "^dieback_mask_.*\\.tif$",
                      full.names = TRUE)
    old <- old[run_of(old, "dieback_mask_", "\\.tif") < run_ts]
    if (length(old)) unlink(old)
  }
  if (isTRUE(prune_bundle)) {
    old <- list.dirs(zone_dir, recursive = FALSE)
    old <- old[grepl("^model_", basename(old))]
    old <- old[run_of(old, "model_") < run_ts]
    if (length(old)) unlink(old, recursive = TRUE)
  }
  invisible(TRUE)
}


#' Build the structured return value for [run_fordead_dieback()]
#' @keywords internal
.empty_fordead_result <- function(output_dir, python_env, status = "success",
                                  duration_sec = NA_real_,
                                  fordead_version = NA_character_,
                                  message = NA_character_,
                                  zone_id = NA,
                                  n_scenes = 0L) {
  list(
    status            = status,
    message           = message,
    output_dir        = output_dir,
    zone_id           = zone_id,
    n_scenes          = as.integer(n_scenes),
    rasters           = list(state = NA_character_,
                             first_dieback_date = NA_character_,
                             stress_index = NA_character_,
                             dieback_mask = NA_character_,
                             model_dir = NA_character_),
    alerts_sf         = NULL,
    n_alerts_inserted = 0L,
    duration_sec      = duration_sec,
    python_env        = python_env,
    fordead_version   = fordead_version
  )
}


#' Run the FORDEAD dieback detection pipeline on a monitoring zone
#'
#' Orchestrates fordead 2.x via \pkg{reticulate}. The pipeline derives
#' its AOI from `monitoring_zone.zone_wkt`, ensures the Sentinel-2 COG
#' cache contains every required band (`FORDEAD_BANDS`), assembles a
#' STAC `ItemCollection` over local hrefs, and runs FORDEAD `fit()` +
#' `predict()` on top. Six phases :
#'
#' \enumerate{
#'   \item **ingest** (`ingest_s2_raw_bands_to_cache()`) — partial-
#'     coverage-aware download of missing raw bands into `cache_dir`.
#'     Re-uses bands already cached by [ingest_sentinel2_timeseries()]
#'     (FAST pipeline) so a zone with FAST already run skips the
#'     three shared bands (B04, B12) and only fetches the four FORDEAD-
#'     specific ones (B02, B05, B8A, B11). Propagates `s2:*` events
#'     verbatim to the user's `progress_callback`.
#'   \item **STAC assembly** ([.build_stac_collection_for_aoi()]) —
#'     walk `cache_dir`, build a `pystac.Item` per scene with band
#'     assets pointing at local COGs. Hrefs are local paths, so PC
#'     SAS expiry during long runs is a non-issue.
#'   \item **fit** — `FordeadProcess.fit()` trains the per-pixel
#'     harmonic model on the training window.
#'   \item **predict** — `FordeadProcess.predict()` produces
#'     `ANOMALY_CONFIRMED` / `ANOMALY_INDEX` / `CONSECUTIVE_DETECTIONS`
#'     /`STOP_CONFIRMED` rasters under `<output_dir>/<LAYER>/`.
#'   \item **postprocess** ([.postprocess_fordead_rasters()] reused) —
#'     derive a 0-4 confidence-class raster from the 2.x layers, run
#'     `terra::patches()` 8-neighbour, build cluster centroids with
#'     `confidence_class`, `stress_index`, `trigger_date`, `n_pixels`.
#'   \item **persist** — write the categorical 0-4 dieback mask and
#'     the diagnostic bundle (`model_<run_id>/`: harmonic coefficients,
#'     masked CRSWIR stack, first-anomaly date, `run_meta.json` — spec
#'     008 §14.3) to the project cache, then insert the cluster
#'     centroids as pixel/zone alert entities via
#'     [.insert_fordead_alerts()] — idempotent when `replace = TRUE`
#'     (the zone's prior `fordead_dieback` alerts are replaced).
#' }
#'
#' Calibration is frozen on the ONF/DSF reference values
#' (Bernard & Doridant 2024) and not exposed to the end user — see
#' ADR-013 for the rationale. The fordead 2.x defaults match these
#' values out of the box (cf. spec 008 §12.6).
#'
#' @section Breaking changes since v0.23.0:
#' The signature is now `(con, zone_id, cache_dir, ...)`. Arguments
#' `aoi`, `scenes_df` and `forest_mask` were removed (see
#' spec 008 §13.2). Migrate callers by switching from supplying an
#' explicit AOI + scenes_df to passing the `DBIConnection` + zone id
#' that the pipeline uses to derive both internally.
#'
#' @param con A `DBIConnection`. Used to resolve the AOI (from
#'   `monitoring_zone.zone_wkt`) and, in the `persist` phase, to
#'   insert FORDEAD centroids into the `alert` table.
#' @param zone_id Integer or character. Identifier of an existing row
#'   in `monitoring_zone`.
#' @param cache_dir Character(1). Root of the COG cache, typically
#'   `<project>/cache/layers/sentinel2`. Created if absent. Shared with
#'   [ingest_sentinel2_timeseries()] (FAST pipeline) so already-cached
#'   bands are reused on repeat runs.
#' @param dates_training Length-2 character vector defining the
#'   training window. Default `c("2018-01-01", "2020-12-31")` — a
#'   2-year calibrated baseline (ADR-013) anchored on the start of
#'   Sentinel-2 dense coverage, sufficient to fit the harmonic model
#'   without polluting the baseline with recent disturbances.
#' @param dates_monitoring Length-2 character vector defining the
#'   monitoring window. The end may be `NA_character_` to mean
#'   "open / latest". Default is a rolling 18-month window ending
#'   today, i.e.
#'   `c(as.character(seq(Sys.Date(), by = "-18 months", length.out = 2)[2]), as.character(Sys.Date()))`.
#'   The 18-month span is long enough to capture a full vegetation
#'   cycle plus the early stages of a slow dieback, and short enough
#'   to keep the diagnostic actionable.
#' @param vegetation_index Only `"CRSWIR"` (calibrated ONF/DSF 2024).
#'   FORDEAD is mono-index; any other value is rejected. Default
#'   `"CRSWIR"`.
#' @param threshold_anomaly Numeric in `[0.05, 0.50]`. Default
#'   `0.16` (calibrated).
#' @param max_cloud Numeric. Maximum scene cloud cover (%) passed to
#'   the phase-0 STAC search. Default 20.
#' @param output_dir Character. Where FORDEAD writes its full raster
#'   working set (≈1000+ GeoTIFFs: `ANOMALY_*`, `CRSWIR`,
#'   `PREDICTION`, masks, …). Defaults to a fresh
#'   `tempfile("fordead_")`, which is wiped when the session ends.
#'   See `keep_output` to retain the working set in the project
#'   cache instead.
#' @param mask_cache_dir Character or `NULL`. Root of the FORDEAD
#'   persistent cache where the categorical 0-4 dieback mask is
#'   written (one small GeoTIFF per run). When `NULL` (default), it
#'   is derived as the sibling of `cache_dir`:
#'   `file.path(dirname(cache_dir), "fordead")` — i.e.
#'   `<project>/cache/layers/fordead` for the conventional layout.
#'   The mask is saved as
#'   `<mask_cache_dir>/zone_<zone_id>/dieback_mask_<YYYYMMDDTHHMMSS>.tif`,
#'   the exact path [read_fordead_dieback_mask()] looks up.
#' @param keep_output Logical. When `TRUE` and `output_dir` is left
#'   at its default, FORDEAD runs directly inside the project cache
#'   (`<mask_cache_dir>/zone_<zone_id>/run_<YYYYMMDDTHHMMSS>/`) so the
#'   full raster working set survives the session — useful to re-run
#'   `postprocess` with different `min_pixels` / `connectivity`
#'   without re-`fit`/`predict`. Default `FALSE` (working set in a
#'   temporary directory). Ignored when `output_dir` is supplied
#'   explicitly. The categorical dieback mask is persisted regardless
#'   of this flag.
#' @param replace Logical. When `TRUE` (default) the run is **idempotent**:
#'   the zone's prior `fordead_dieback` alerts are deleted before the new
#'   ones are inserted (same DB transaction), and stale on-disk outputs of
#'   the zone (older `dieback_mask_*.tif` and `model_*/` bundles) are
#'   pruned after the new ones are written. When `FALSE`, results
#'   accumulate (and a re-run can hit the alert UNIQUE constraint).
#' @param python_env Character. Virtualenv name. Defaults to
#'   `Sys.getenv("NEMETON_FORDEAD_ENV", "nemeton-fordead")`.
#' @param min_pixels Integer. Minimum FORDEAD patch size (in
#'   pixels) to be considered an alert. Default 5.
#' @param connectivity Integer 4 or 8. Default 8.
#' @param verbose Logical. Print progress via `cli`. Default `TRUE`.
#' @param progress_callback Optional function called at each phase of
#'   the pipeline. Receives a single named list with `current` (event
#'   key) and, when meaningful, `completed`, `total`, `phase_name`.
#'   Phases emitted, in order: `"ingest"`, `"stac_assembly"`, `"fit"`,
#'   `"predict"`, `"postprocess"`, `"persist"`. During `"ingest"` the
#'   `s2:*` events from `ingest_s2_raw_bands_to_cache()` also pass
#'   through verbatim (search / scene / band_cached / band_fetched /
#'   complete). Exceptions raised inside the callback are swallowed
#'   so a buggy UI never aborts the pipeline. Default `NULL` (silent).
#' @param cancel_path Optional character path to a cooperative
#'   cancellation flag file. When `NULL` (default) no polling happens.
#'   When a path is given, the worker checks `file.exists(cancel_path)`
#'   at each phase boundary (after ingest, fit, predict); if the file
#'   appears the current phase is allowed to finish, then the pipeline
#'   exits with `status = "cancelled"` and a `phase` field naming the
#'   phase reached. The Python subprocess is **not** force-killed
#'   (reticulate has no reliable interrupt). A flag already present at
#'   entry is ignored as a stale leftover — the caller must delete it
#'   before each call. A `fordead:cancelled` progress event is emitted.
#'
#' @return A list with the following fields:
#'   \describe{
#'     \item{status}{`"success"`, `"cancelled"`, or `"error"`. A run whose
#'       post-processing or alert insertion failed is `"error"` (with a
#'       `message`), while keeping the rasters it did persist.}
#'     \item{message}{Optional human-readable message.}
#'     \item{phase}{Present only on a `"cancelled"` result — the phase
#'       (`"ingest"`, `"fit"`, `"predict"`) after which the run stopped.}
#'     \item{output_dir}{Path where FORDEAD wrote its rasters.}
#'     \item{zone_id}{The zone id that was processed.}
#'     \item{n_scenes}{Number of scenes considered.}
#'     \item{rasters}{Named list of GeoTIFF paths (`state`,
#'       `first_dieback_date`, `stress_index`, `dieback_mask`,
#'       `model_dir`). `dieback_mask` is the persisted categorical
#'       0-4 raster under `mask_cache_dir` (or `NA_character_` when
#'       the mask could not be written). `model_dir` is the diagnostic
#'       bundle directory `model_<run_id>/` (spec 008 §14.3), or
#'       `NA_character_` when the bundle could not be written.}
#'     \item{alerts_sf}{An sf POINT layer of FORDEAD cluster
#'       centroids (in EPSG:2154), or `NULL` when no anomaly was
#'       detected.}
#'     \item{n_alerts_inserted}{Integer.}
#'     \item{duration_sec}{Wall-clock duration in seconds.}
#'     \item{python_env}{The virtualenv that was used.}
#'     \item{fordead_version}{The Python `fordead` package version.}
#'   }
#'
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @examples
#' \dontrun{
#' res <- run_fordead_dieback(
#'   con              = con,
#'   zone_id          = 1L,
#'   cache_dir        = file.path(project_dir, "cache/layers/sentinel2"),
#'   dates_training   = c("2018-01-01", "2020-12-31"),
#'   dates_monitoring = c(
#'     as.character(seq(Sys.Date(), by = "-18 months", length.out = 2)[2]),
#'     as.character(Sys.Date())
#'   )
#' )
#' res$status
#' res$rasters
#' }
#'
#' @param moteur `"natif"` (default since mission 156, spec 075 section 10 bis: native R/Rust port of
#'   FORDEAD 2.1.1, no Python and no reticulate call; blocks of rows, same scenes, dates and
#'   threshold; output layers in the fordead format; `run_meta.json` carries `moteur = "natif"` and
#'   `mention_moteur = "portage de FORDEAD 2.1.1"`) or `"python"` (FORDEAD itself through
#'   reticulate; still available, no deprecation warning). The default changed from `"python"` to
#'   `"natif"`: pass `moteur = "python"` to get the previous behaviour. Real-run trial on the Jura
#'   (470,596 pixels): classes, first-dieback dates and alerts identical between both engines.
#'   **Grid CRS** (mission 162): if all the retained scenes (training and monitoring) share one CRS,
#'   the grid takes that CRS (no reprojection: same behaviour as before mission 160 and as the python
#'   engine, e.g. the Jura, all in T31TGM, even though its centre is at 6.08 deg E). If the CRSs are
#'   mixed (area straddling the 6 deg E border), the grid takes the northern UTM zone of the centre of
#'   the area's bounding box (EPSG 326NN, zone = `floor((lon + 180) / 6) + 1`), so it no longer
#'   depends on which scene comes first, and bands of other CRSs are reprojected onto it, nearest
#'   neighbour, on the cell centres (exact PROJ transform; `stackstac.stack(epsg = ...)` uses GDAL's
#'   approximate transformer, tolerance 0.125 px, so a pixel close to a source-cell edge may differ).
#'   Limit: an area that is almost always in one zone changes grid if one period contains a scene of
#'   the other zone. Southern hemisphere and UTM exceptions (32V, 31X-37X) are not handled
#'   (outside France). The python engine does not handle mixed CRSs (stackstac refuses them without
#'   `epsg=`).
#' @param source_s2 Sentinel-2 reflectance source (mission 096): `NULL`
#'   (default: nothing changes, same search, same cache, same outputs as before),
#'   `"theia"` (MAJA, THEIA STAC catalogue, cache `<cache_dir>_theia`) or
#'   `"sen2cor"` (CDSE then Planetary Computer, without the MUSCATE fallback).
#'   This method is calibrated on Sen2Cor: `"theia"` warns (class
#'   `nemeton_s2_source_non_calee`) and records `calee_sur` and `mention_source`.
#'   THEIA unavailable switches the WHOLE series to Sen2Cor (class
#'   `nemeton_s2_repli_sen2cor`); a 401/403 or missing keys is an error. The
#'   effective source is written in the outputs as `source_s2` only when this
#'   argument is given. FORDEAD results of a THEIA run go to `<mask_cache_dir>_theia`. When the option `nemeton.dossiers_par_source` is on ([s2_dossiers_par_source()]), caches and results go to `_sen2cor` / `_theia` folders ([s2_dossier_source()]) and `source_s2` must be given in every call. See [s2_source_resoudre()].
#' @export
run_fordead_dieback <- function(con,
                                zone_id,
                                cache_dir,
                                dates_training   = c("2018-01-01", "2020-12-31"),
                                dates_monitoring = c(
                                  as.character(seq(Sys.Date(), by = "-18 months", length.out = 2)[2]),
                                  as.character(Sys.Date())
                                ),
                                vegetation_index = "CRSWIR",
                                threshold_anomaly = 0.16,
                                max_cloud = 20,
                                output_dir = tempfile("fordead_"),
                                mask_cache_dir = NULL,
                                keep_output = FALSE,
                                replace = TRUE,
                                python_env = NULL,
                                min_pixels = 5L,
                                connectivity = 8L,
                                verbose = TRUE,
                                progress_callback = NULL,
                                cancel_path = NULL,
                                source_s2 = NULL,
                                moteur = c("natif", "python")) {
  t0 <- Sys.time()
  moteur <- match.arg(moteur)
  natif <- identical(moteur, "natif")
  source_s2 <- .s2_source_valider(source_s2)

  dates_ok <- .validate_fordead_args(dates_training, dates_monitoring,
                                     vegetation_index, threshold_anomaly,
                                     output_dir)
  # Dates normalisées en ISO texte (fin de suivi NA conservée) pour tout
  # l'aval : fenêtres d'ingestion, config FORDEAD, run_meta.
  dates_training   <- dates_ok$dates_training_chr
  dates_monitoring <- dates_ok$dates_monitoring_chr

  if (!inherits(con, "DBIConnection")) {
    cli::cli_abort("{.arg con} must be a {.cls DBIConnection}.")
  }
  if (length(zone_id) != 1L || is.na(zone_id)) {
    cli::cli_abort("{.arg zone_id} must be a scalar non-NA identifier.")
  }
  if (missing(cache_dir) || !is.character(cache_dir) ||
      length(cache_dir) != 1L || !nzchar(cache_dir)) {
    cli::cli_abort(c(
      "{.arg cache_dir} is required.",
      i = "Typically {.path <project>/cache/layers/sentinel2}."
    ))
  }
  if (!dir.exists(cache_dir)) {
    dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
  }

  # Cooperative cancellation checker (no-op when cancel_path is NULL).
  # Polled at phase boundaries only — see .signal_cancel_fordead().
  cancelled <- .make_cancel_checker(cancel_path)

  env_name <- if (natif) NA_character_ else
    if (is.null(python_env)) .fordead_default_env() else python_env

  # Resolve the FORDEAD persistent cache root. By convention it is the
  # sibling of the Sentinel-2 cache: `cache_dir` is typically
  # `<project>/cache/layers/sentinel2`, so the FORDEAD cache is
  # `<project>/cache/layers/fordead`. This is where the categorical
  # 0-4 dieback mask is persisted so `read_fordead_dieback_mask()`
  # can pick it up. `run_ts` doubles as the run identifier in the
  # `dieback_mask_<YYYYMMDDTHHMMSS>.tif` filename.
  if (is.null(mask_cache_dir)) {
    mask_cache_dir <- .s2_dossier_frere(cache_dir, "fordead")
  }
  run_ts   <- format(t0, "%Y%m%dT%H%M%S")
  # Mission 096 : les resultats d'une source THEIA vont dans `<mask_cache_dir>_theia`
  # (comme l'ICD), pour qu'un run THEIA n'efface pas un resultat Sen2Cor. Mission
  # 108, interrupteur allume (`s2_dossiers_par_source()`) : `_sen2cor` ou `_theia`
  # selon la source effective. Sans `source_s2`, le chemin est celui d'avant.
  mask_cache_dir_base <- mask_cache_dir
  .fordead_zone_dir <- function(src) {
    file.path(.s2_dossier_si_source(mask_cache_dir_base, src),
              paste0("zone_", zone_id))
  }
  zone_dir <- .fordead_zone_dir(source_s2)

  # When `keep_output` is requested and the caller left `output_dir`
  # at its default tempfile, run FORDEAD directly inside the project
  # cache so the full working set (≈1000+ rasters) survives the
  # session instead of being wiped with `tempdir()`. An explicit
  # `output_dir` always wins — the caller owns its persistence.
  output_dir_auto <- isTRUE(keep_output) && missing(output_dir)
  if (output_dir_auto) {
    output_dir <- file.path(zone_dir, paste0("run_", run_ts))
  }

  if (!dir.exists(output_dir)) {
    dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
  }
  if (verbose) {
    cli::cli_alert_info("FORDEAD output_dir: {.path {output_dir}}")
  }

  # Phase plan — 6 phases (ingest, stac_assembly, fit, predict,
  # postprocess, persist). v0.24.0: ingest added as phase 0, persist
  # always runs (con/zone_id are now required).
  phase_plan <- c("ingest", "stac_assembly", "fit", "predict",
                  "postprocess", "persist")
  will_persist <- TRUE
  total_phases <- length(phase_plan)
  current_phase_idx <- 0L
  current_phase_name <- NA_character_

  # Meme emetteur protege que l'ingestion S2 (v0.193.0) : un callback qui
  # leve ne doit pas emporter un run de plusieurs heures, mais son premier
  # echec s'annonce au lieu de disparaitre.
  emit <- .make_progress_emitter(progress_callback)
  begin_phase <- function(name) {
    current_phase_idx <<- current_phase_idx + 1L
    current_phase_name <<- name
    emit(list(current    = "fordead:phase",
              phase_name = name,
              completed  = as.integer(current_phase_idx - 1L),
              total      = as.integer(total_phases)))
  }
  end_phase <- function(name) {
    emit(list(current    = "fordead:phase_done",
              phase_name = name,
              completed  = as.integer(current_phase_idx),
              total      = as.integer(total_phases)))
  }

  result <- tryCatch({
    fd <- if (natif) NULL else .ensure_fordead_python(env_name = env_name, verbose = verbose)

    # `fordead.version` is a *function* (not a string) and `__version__`
    # is unreliable across fordead releases; read the installed
    # distribution version through the same canonical probe the
    # installer uses (`importlib.metadata.version`).
    fordead_version <- if (natif) "2.1.1" else .fordead_python_version(env_name)
    if (is.null(fordead_version) || !is.character(fordead_version) ||
        length(fordead_version) != 1L) {
      fordead_version <- NA_character_
    }

    if (verbose) {
      if (natif) {
        cli::cli_alert_info("FORDEAD pipeline starting (native engine, port of FORDEAD {fordead_version}, no Python).")
      } else {
        cli::cli_alert_info(
          "FORDEAD pipeline starting (env={.val {env_name}}, fordead={.val {fordead_version}})."
        )
      }
    }

    emit(list(current         = "fordead:start",
              total           = as.integer(total_phases),
              python_env      = env_name,
              fordead_version = fordead_version))

    log_buf <- character(0)
    .capture <- function(label, expr) {
      if (verbose) cli::cli_alert_info("Step: {label}")
      out <- reticulate::py_capture_output(expr)
      if (nzchar(out)) {
        log_buf <<- c(log_buf, paste0("[", label, "] ", out))
      }
    }

    # 0. Ingest (NEW v0.24.0)
    # Resolve AOI from the zone and ensure the cache contains every
    # FORDEAD band for every scene in the [training, monitoring] window.
    # The downloader propagates s2:* events through the same callback
    # the user gave us — the app already renders those (FAST pipeline).
    aoi <- .get_zone_aoi(con, zone_id)

    begin_phase("ingest")
    .train_start  <- as.Date(dates_training[1L])
    .mon_end      <- if (is.na(dates_monitoring[2L]))
                       Sys.Date() else as.Date(dates_monitoring[2L])
    # Source Sentinel-2 (mission 096). Sans `source_s2` : l'appel d'avant, tel
    # quel (recherche `stac_search_s2()` par defaut, cache inchange, aucune sonde,
    # aucun avertissement).
    if (is.null(source_s2)) {
      sel_s2 <- NULL
      src_effective <- "sen2cor"
      repli_s2 <- FALSE
      cause_s2 <- NA_character_
      ingest_res <- ingest_s2_raw_bands_to_cache(
        con               = con,
        zone_id           = zone_id,
        bands             = FORDEAD_BANDS,
        start             = .train_start,
        end               = .mon_end,
        cache_dir         = cache_dir,
        max_cloud         = max_cloud,
        progress_callback = progress_callback
      )
    } else {
      sel_s2 <- .s2_choisir_source("fordead", source_s2)
      .s2_avertir_non_calee("fordead", sel_s2$effective)
      cache_dir_base <- cache_dir
      r_ing <- .s2_avec_repli("fordead", sel_s2$effective, function(src) {
        ingest_s2_raw_bands_to_cache(
          con               = con,
          zone_id           = zone_id,
          bands             = FORDEAD_BANDS,
          start             = .train_start,
          end               = .mon_end,
          cache_dir         = .s2_dossier_si_source(cache_dir_base, src),
          max_cloud         = max_cloud,
          progress_callback = progress_callback,
          source_effective  = src
        )
      })
      ingest_res <- r_ing$valeur
      src_effective <- r_ing$source
      repli_s2 <- isTRUE(sel_s2$repli) || isTRUE(r_ing$repli)
      cause_s2 <- if (isTRUE(r_ing$repli)) r_ing$cause else sel_s2$cause
      cache_dir <- .s2_dossier_si_source(cache_dir_base, src_effective)
      # Le dossier de resultats suit la source EFFECTIVE (repli compris).
      if (!identical(src_effective, source_s2)) {
        zone_dir <- .fordead_zone_dir(src_effective)
        if (output_dir_auto) {
          vieux <- output_dir
          output_dir <- file.path(zone_dir, paste0("run_", run_ts))
          dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
          if (dir.exists(vieux) && !length(list.files(vieux, all.files = TRUE,
                                                      no.. = TRUE))) {
            unlink(vieux, recursive = TRUE)
          }
        }
      }
    }
    scenes_df <- ingest_res$scenes_df
    if (!nrow(scenes_df)) {
      window_str <- paste(as.character(.train_start),
                          "->", as.character(.mon_end))
      cli::cli_abort(c(
        "No Sentinel-2 scene available for zone {.val {zone_id}}.",
        i = "Window: {.val {window_str}}.",
        i = "Check the STAC backends and {.arg max_cloud}."
      ))
    }

    # v0.25.7 — pre-fit window gating. fordead's `fit()` runs over
    # `[dates_training[1], dates_training[2]]` and `predict()` over
    # `[dates_monitoring[1], dates_monitoring[2]]`. If the actual
    # scenes_df has 0 dates inside either window, fordead silently
    # writes 0 layer files in the postprocess of `compute_spectral_index`,
    # and the subsequent `update_ds("CRSWIR")` call to_xarray(assets=
    # ["CRSWIR"]) sees no asset and crashes deep in stackstac with
    # `AssertionError: out_bounds=None`. Abort here with an actionable
    # message including the scene-date envelope so the caller knows
    # which window to use.
    scene_dates <- as.Date(scenes_df$obs_date)
    train_end   <- as.Date(dates_training[2L])
    mon_start   <- as.Date(dates_monitoring[1L])
    n_train <- sum(!is.na(scene_dates) &
                     scene_dates >= .train_start &
                     scene_dates <= train_end)
    n_mon   <- sum(!is.na(scene_dates) &
                     scene_dates >= mon_start &
                     scene_dates <= .mon_end)
    if (n_train == 0L || n_mon == 0L) {
      scene_min <- format(min(scene_dates, na.rm = TRUE), "%Y-%m-%d")
      scene_max <- format(max(scene_dates, na.rm = TRUE), "%Y-%m-%d")
      train_win <- paste(as.character(.train_start), "->",
                         as.character(train_end))
      mon_win   <- paste(as.character(mon_start), "->",
                         as.character(.mon_end))
      what <- if (n_train == 0L && n_mon == 0L) "training and monitoring"
              else if (n_train == 0L) "training"
              else "monitoring"
      cli::cli_abort(c(
        "No Sentinel-2 scene in the {what} window for zone {.val {zone_id}}.",
        x = "Scenes available: {.val {scene_min}} {cli::symbol$arrow_right} {.val {scene_max}} ({nrow(scenes_df)} scenes).",
        x = "Training window: {.val {train_win}} ({n_train} scenes).",
        x = "Monitoring window: {.val {mon_win}} ({n_mon} scenes).",
        i = "Adjust {.arg dates_training} / {.arg dates_monitoring} so both windows contain at least 1 scene from the available envelope."
      ))
    }
    end_phase("ingest")
    .signal_cancel_fordead(cancelled, "ingest", nrow(scenes_df))

    # 1. STAC assembly
    begin_phase("stac_assembly")
    if (natif) {
      # Moteur natif (spec 075) : mêmes scènes, mêmes fenêtres, aucun appel Python. Les dates
      # entre la fin de l'apprentissage et le début du suivi sont écartées comme fordead.
      items_natif <- .fordead_natif_scenes(scenes_df, cache_dir, FORDEAD_BANDS)
      dts <- as.Date(vapply(items_natif, function(s) format(s$dt), character(1)))
      dans_suivi <- dts >= mon_start & dts <= .mon_end
      dans_appr <- dts >= .train_start & dts <= train_end
      items_natif <- items_natif[dans_appr | dans_suivi]
    } else {
    collection <- .build_stac_collection_for_aoi(
      aoi            = aoi,
      scenes_df      = scenes_df,
      cache_dir      = cache_dir,
      bands_required = FORDEAD_BANDS
    )
    geom_py <- .aoi_geometry_reticulate(aoi)  # GeoSeries(crs=4326) since v0.25.3
    cfg     <- .build_fordead_config(
      dates_training    = dates_training,
      dates_monitoring  = dates_monitoring,
      vegetation_index  = vegetation_index,
      threshold_anomaly = threshold_anomaly
    )
    }
    end_phase("stac_assembly")

    # 2. fit
    begin_phase("fit")
    # v0.25.3 — pass `bbox = NULL` (Python None) so the FordeadProcess
    # geometry setter doesn't pre-clip via a wrong-CRS bbox when it
    # internally evaluates `self.crs = self.to_xarray().rio.crs`. The
    # setter detects to_crs/total_bounds on the GeoSeries we pass and
    # reprojects to the collection CRS (Sentinel-2 UTM EPSG:32631),
    # then overrides self.bbox from `geometry.total_bounds` in the
    # right CRS. Pre-v0.25.3 we passed bbox in degrees on a meter-CRS
    # collection → rioxarray.NoDataInBounds during fit().
    # fp lives only inside this tryCatch scope; reticulate handles
    # cleanup when R unbinds the reference.
    if (natif) {
      # Lecture, ajustement, prédiction et écriture par blocs de lignes (un seul passage) ;
      # la phase « predict » ci-dessous est vide pour ce moteur.
      if (verbose) cli::cli_alert_info("Step: native fit + predict")
      natif_res <- .fordead_natif_executer(
        items_natif, aoi, output_dir,
        date_fin_apprentissage = train_end,
        seuil_anomalie         = threshold_anomaly,
        lignes_par_bloc        = getOption("nemeton.fordead_natif_lignes_par_bloc", NULL))
    } else {
      fp <- fd$workflow$FordeadProcess(
        collection = collection,
        output_dir = output_dir,
        bbox       = NULL,
        geometry   = geom_py,
        config     = cfg
      )
      .capture("fit", { fp$fit() })
    }
    end_phase("fit")
    .signal_cancel_fordead(cancelled, "fit", nrow(scenes_df))

    # 3. predict
    begin_phase("predict")
    if (!natif) .capture("predict", { fp$predict() })
    end_phase("predict")
    .signal_cancel_fordead(cancelled, "predict", nrow(scenes_df))

    # Locate the most recent fordead-written layers and build the
    # `rasters` list the 1.x postprocess expects. The 0..4 class
    # raster is derived from ANOMALY_CONFIRMED + CONSECUTIVE_DETECTIONS
    # + STOP_CONFIRMED (see .fordead_2x_status_to_classes for the
    # mapping table — to be empirically recalibrated in AC.12.3).
    if (verbose) cli::cli_alert_info("Step: derive state raster")
    state_raster <- .fordead_2x_status_to_classes(output_dir)
    # v0.25.8 — Python's `import fordead` does NOT auto-import the
    # `fordead.utils` submodule, so `fd$utils` raises AttributeError.
    # Import the submodule explicitly. Failure here just warns
    # (first_dieback_date is best-effort metadata).
    if (verbose) cli::cli_alert_info("Step: first_dieback_date")
    # The `fordead.utils` import is *not* benign best-effort: without it
    # `first_dieback_date` is NULL, every cluster centroid gets
    # `trigger_date = NA`, and .insert_fordead_alerts() then silently
    # drops every staging row (NA trigger_date) — a real run with
    # confirmed dieback can report "0 alerts" for that reason alone.
    # So a failed import must WARN loudly, not pass in silence.
    fd_utils <- if (natif) NULL else tryCatch(
      reticulate::import("fordead.utils", convert = FALSE),
      error = function(e) {
        cli::cli_alert_warning(c(
          "Cannot import {.pkg fordead.utils}: {conditionMessage(e)}",
          x = "{.field trigger_date} cannot be derived for FORDEAD clusters.",
          x = "Every detected cluster will be dropped at insertion (NA trigger_date).",
          i = "Install the missing Python dependency in env {.val {env_name}} \\
               (e.g. {.code reticulate::virtualenv_install(\"{env_name}\", \"geocube\")})."
        ))
        NULL
      }
    )
    fdd_raster   <- tryCatch(
      if (natif) .compute_first_dieback_date_natif(output_dir)
      else if (is.null(fd_utils)) NULL else
        .compute_first_dieback_date(output_dir, fd_utils),
      error = function(e) {
        cli::cli_alert_warning(
          "first_dieback_date derivation failed: {conditionMessage(e)}"
        )
        NULL
      }
    )
    rasters <- list(
      state              = .latest_layer_file(output_dir, "ANOMALY_CONFIRMED"),
      first_dieback_date = NA_character_,  # in-memory, not persisted
      stress_index       = .latest_layer_file(output_dir, "ANOMALY_INDEX"),
      dieback_mask       = NA_character_,  # set in the persist phase
      model_dir          = NA_character_   # set in the persist phase
    )

    # Échecs du post-traitement ou de l'insertion : le run va jusqu'au bout
    # (masque et bundle persistés) mais ne se déclare pas « success », la
    # table `alert` n'ayant pas été mise à jour (audit 1.0).
    echecs <- character(0)

    # 4. postprocess (1.x helper reused — input shape unchanged)
    begin_phase("postprocess")
    if (verbose) cli::cli_alert_info("Step: postprocess")
    alerts_sf <- tryCatch(
      .postprocess_fordead_rasters(
        rasters = list(
          state              = state_raster,
          first_dieback_date = fdd_raster,
          stress_index       = if (!is.na(rasters$stress_index))
                                 terra::rast(rasters$stress_index) else NULL
        ),
        min_pixels   = as.integer(min_pixels),
        connectivity = as.integer(connectivity)
      ),
      error = function(e) {
        cli::cli_alert_warning("Post-processing failed: {conditionMessage(e)}")
        echecs <<- c(echecs, paste0("FORDEAD post-processing failed: ",
                                    conditionMessage(e)))
        NULL
      }
    )
    # `alerts_db` garde la distinction « échec » (NULL : la base n'est pas
    # touchée) / « run réussi sans alerte » (sf à 0 ligne : les alertes
    # pending du run précédent sont purgées — audit 1.0). Le résultat en
    # mémoire conserve, lui, la convention historique NULL si vide.
    alerts_db <- alerts_sf
    if (!is.null(alerts_sf) && !nrow(alerts_sf)) alerts_sf <- NULL
    end_phase("postprocess")

    n_inserted <- 0L
    begin_phase("persist")
    if (verbose) cli::cli_alert_info("Step: persist")

    # Persist the categorical 0-4 dieback mask to the project cache
    # under the convention read_fordead_dieback_mask() expects:
    # <mask_cache_dir>/zone_<id>/dieback_mask_<YYYYMMDDTHHMMSS>.tif.
    # Best-effort: a write failure warns but never aborts the run.
    if (!is.null(state_raster)) {
      dir.create(zone_dir, recursive = TRUE, showWarnings = FALSE)
      mask_path <- file.path(zone_dir,
                             paste0("dieback_mask_", run_ts, ".tif"))
      rasters$dieback_mask <- tryCatch({
        terra::writeRaster(state_raster, mask_path,
                           overwrite = TRUE, datatype = "INT1U")
        if (verbose) {
          cli::cli_alert_info("Dieback mask persisted: {.path {mask_path}}")
        }
        mask_path
      }, error = function(e) {
        cli::cli_alert_warning(
          "Dieback mask persist failed: {conditionMessage(e)}"
        )
        NA_character_
      })
    }

    # Persist the diagnostic bundle (spec 008 §14.3, L1): harmonic
    # coefficients + masked CRSWIR stack + first-anomaly date +
    # run_meta, under <zone_dir>/model_<run_id>/. Feeds the future
    # read_fordead_pixel_series() (L2). Best-effort — same contract as
    # the dieback mask above: a failure warns but never aborts.
    rasters$model_dir <- tryCatch({
      crs_epsg <- if (inherits(state_raster, "SpatRaster")) {
        suppressWarnings(as.integer(
          terra::crs(state_raster, describe = TRUE)$code))
      } else NA_integer_
      .write_fordead_model_bundle(
        output_dir    = output_dir,
        model_dir     = file.path(zone_dir, paste0("model_", run_ts)),
        first_anomaly = fdd_raster,
        run_meta      = c(list(
          run_id            = run_ts,
          zone_id           = zone_id,
          vegetation_index  = vegetation_index,
          threshold_anomaly = threshold_anomaly,
          dates_training    = as.character(dates_training),
          dates_monitoring  = as.character(dates_monitoring),
          fordead_version   = fordead_version,
          crs_epsg          = crs_epsg,
          n_scenes          = nrow(scenes_df)
        ), if (natif) {
          list(moteur = "natif", mention_moteur = "portage de FORDEAD 2.1.1")
        }, if (!is.null(sel_s2)) {
          .s2_meta_source("fordead", src_effective,
                          demandee = sel_s2$demandee, repli = repli_s2,
                          cause = cause_s2)
        }),
        verbose       = verbose
      )
    }, error = function(e) {
      cli::cli_alert_warning(
        "FORDEAD model bundle persist failed: {conditionMessage(e)}"
      )
      NA_character_
    })

    # Idempotence disque (replace) : une fois le masque et le bundle du run
    # courant écrits, on élague les sorties ANTÉRIEURES de la zone (anciens
    # `dieback_mask_*.tif` et `model_*/`) — sinon elles s'accumulent et la
    # lecture (read_fordead_dieback_mask / read_fordead_layer) doit deviner
    # le bon run. On ne supprime un type de sortie ancien que si le nouveau
    # a bien été écrit, pour ne jamais laisser la zone sans sortie.
    # Best-effort : un échec d'élagage avertit mais n'avorte pas le run.
    if (isTRUE(replace) && dir.exists(zone_dir)) {
      tryCatch({
        .prune_fordead_outputs(
          zone_dir, run_ts,
          prune_mask   = !is.null(rasters$dieback_mask) &&
                         !is.na(rasters$dieback_mask),
          prune_bundle = !is.null(rasters$model_dir) &&
                         !is.na(rasters$model_dir))
      }, error = function(e) {
        cli::cli_alert_warning(
          "Stale FORDEAD output pruning failed: {conditionMessage(e)}")
      })
    }

    # Phase B (spec 008 §15 / ADR-013 A5) — re-persistance pixel. L'alerte
    # est une entité raster/cluster géoréférencée (centroïde EPSG:4326),
    # rattachée à la zone, jamais à une placette. Idempotence (replace) :
    # un re-run efface toutes les alertes fordead_dieback antérieures de la
    # zone avant ré-insertion. `alerts_sf` reste aussi renvoyé en mémoire
    # (consommé par R5, inchangé).
    if (!is.null(alerts_db)) {
      n_inserted <- tryCatch(
        .insert_fordead_alerts(con, alerts_db, zone_id = zone_id,
                               replace = replace),
        error = function(e) {
          cli::cli_alert_warning(
            "FORDEAD alert insertion failed: {conditionMessage(e)}")
          echecs <<- c(echecs, paste0("FORDEAD alert insertion failed: ",
                                      conditionMessage(e)))
          NA_integer_
        })
    }
    end_phase("persist")

    duration_sec <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    run_ok <- !length(echecs)
    if (run_ok) {
      if (verbose) {
        cli::cli_alert_success(
          "FORDEAD diagnostic complete: {cli::qty(n_inserted)} {n_inserted} pixel alert{?s} persisted in {format_duration(duration_sec)}."
        )
      }
      emit(list(current           = "fordead:complete",
                completed         = as.integer(total_phases),
                total             = as.integer(total_phases),
                n_alerts_inserted = as.integer(n_inserted),
                duration_sec      = duration_sec))
    } else {
      if (verbose) {
        cli::cli_alert_danger(
          "FORDEAD pipeline failed: {paste(echecs, collapse = '; ')}")
      }
      emit(list(current       = "fordead:error",
                phase_name    = current_phase_name,
                error_message = paste(echecs, collapse = "; "),
                duration_sec  = duration_sec))
    }

    # Échec partiel : même forme de résultat (rasters persistés compris),
    # statut "error" et message explicite.
    out <- list(
      status            = if (run_ok) "success" else "error",
      message           = if (run_ok) NA_character_ else
                            paste(echecs, collapse = "; "),
      output_dir        = output_dir,
      zone_id           = zone_id,
      n_scenes          = nrow(scenes_df),
      rasters           = rasters,
      alerts_sf         = alerts_sf,
      n_alerts_inserted = n_inserted,
      duration_sec      = duration_sec,
      python_env        = env_name,
      fordead_version   = fordead_version
    )
    # Source inscrite seulement quand l'appelant l'a choisie (mission 096).
    if (!is.null(source_s2)) out$source_s2 <- src_effective
    if (natif) out$moteur <- "natif"
    out
  }, nemeton_cancelled = function(cnd) {
    # Cooperative cancellation requested at a phase boundary. The
    # current phase was allowed to finish; we exit before the next one.
    # Whatever was already persisted (e.g. cached bands) stays on disk;
    # no FORDEAD alerts are inserted on a mid-run cancel.
    duration_sec <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    if (verbose) {
      cli::cli_alert_info(
        "FORDEAD run cancelled after phase {.val {cnd$phase}}."
      )
    }
    emit(list(current      = "fordead:cancelled",
              phase_name   = cnd$phase,
              completed    = as.integer(current_phase_idx),
              total        = as.integer(total_phases),
              duration_sec = duration_sec))
    res <- .empty_fordead_result(output_dir   = output_dir,
                                 python_env   = env_name,
                                 status       = "cancelled",
                                 duration_sec = duration_sec,
                                 message      = conditionMessage(cnd),
                                 zone_id      = zone_id,
                                 n_scenes     = cnd$n_scenes)
    res$phase <- cnd$phase
    res
  }, error = function(e) {
    if (verbose) cli::cli_alert_danger("FORDEAD pipeline failed: {conditionMessage(e)}")
    duration_sec <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    emit(list(current       = "fordead:error",
              phase_name    = current_phase_name,
              error_message = conditionMessage(e),
              duration_sec  = duration_sec))
    .empty_fordead_result(output_dir = output_dir,
                          python_env = env_name,
                          status     = "error",
                          duration_sec = duration_sec,
                          message    = conditionMessage(e),
                          zone_id    = zone_id)
  })

  result
}
