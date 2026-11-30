#' Compute and persist a FAST alert mask on the 0-4 categorical scale
#'
#' Builds a discretised **0-4 categorical** SpatRaster of FAST alerts
#' from the continuous output of [read_fast_alert_raster()] (spec 013)
#' and **persists it to disk** so that downstream consumers
#' (validation sampling, app reactives) can read it back via
#' [read_fast_alert_mask()] without recomputing.
#'
#' The 0-4 scale is **aligned with the FORDEAD `dieback_mask`** so that
#' [fordead_alert_mask()] and [create_validation_sampling_plan()]
#' consume FAST and FORDEAD rasters uniformly.
#'
#' Default discretisation (in `mode = "count"`):
#'
#' | Pixel value (alert days) | Class |
#' |---|---|
#' | 0           | 0 — pas d'alerte |
#' | 1-2         | 1 — trace |
#' | 3-5         | 2 — moyenne |
#' | 6-10        | 3 — forte |
#' | > 10        | 4 — très forte |
#'
#' Pass a custom `breaks` to override (e.g. percentile-based for
#' `mode = "rolling"` where the value is a continuous deficit
#' magnitude with no natural bin sizes).
#'
#' @param con A `DBIConnection`. Passed to [read_fast_alert_raster()].
#' @param zone_id Integer scalar.
#' @param index Character scalar `"NDVI"`, `"NBR"`, `"NDMI"` or `"NDRE"`
#'   — the single index the alert map is built from (spec 017 / 019 /
#'   022). Default is mode-dependent when omitted: `"NDVI"` for count /
#'   rolling, `"NDMI"` for trend (mirror of [read_fast_alert_raster()]).
#' @param threshold Numeric in `(0, 1)` or `NULL`. Passed through to
#'   [read_fast_alert_raster()]; `NULL` resolves per `index`
#'   (NDVI 0.40, NBR/NDMI/NDRE 0.30). Ignored when `mode = "trend"`.
#' @param date_from,date_to Date (or character `"YYYY-MM-DD"`) bounding
#'   the analysis window.
#' @param mode One of `"count"`, `"rolling"` or `"trend"` (spec 023).
#'   Default `"count"`.
#' @param window_days Integer. Trailing window length, used in
#'   `"rolling"` mode. Default `30L`.
#' @param months,min_years,min_obs_per_year,alpha Trend-mode parameters
#'   (spec 023), passed through to [read_fast_alert_raster()]. Seasonal
#'   month window (default `6:9`), minimum valid composite years
#'   (`4L`), minimum clear observations per year (`2L`), and Mann-Kendall
#'   significance level (`0.05`; two-sided, but the negative-slope gate
#'   makes the effective decline risk `alpha / 2` — see
#'   [read_fast_alert_raster()]). Ignored in count / rolling mode.
#' @param cache_dir Path to the S2 COG cache.
#' @param mask_cache_dir Path to the FAST mask cache root. The mask is
#'   written under
#'   `<mask_cache_dir>/zone_<id>/fast_alert_<INDEX>_<mode>_<hash16>.tif`.
#'   Defaults to a `fast/` sibling of `cache_dir` (i.e.
#'   `<project>/cache/layers/fast/`), or, only when the option
#'   `nemeton.dossiers_par_source` is on ([s2_dossiers_par_source()]),
#'   `fast_sen2cor/` / `fast_theia/` when `cache_dir` carries a source suffix
#'   (`sentinel2_sen2cor`, `sentinel2_theia`, see [s2_dossier_source()]).
#'   Since v0.198.0 the name is
#'   **content addressed** (hash of the grid and of the 0-4 values, plus
#'   index and mode): two identical calls return the same file without
#'   rewriting it, two different calls can never overwrite each other.
#'   At most `getOption("nemeton.fast_mask_keep", 20)` masks are kept per
#'   zone (LRU by mtime), so the directory does not grow unbounded.
#' @param breaks Numeric vector of break points to discretise the
#'   continuous alert raster into the 0-4 scale. **5 cut points** are
#'   expected (defines bins `(-Inf, b1], (b1, b2], ..., (b4, Inf]`).
#'   When `NULL` (default, spec 017) the breaks are computed as
#'   **quartiles of the strictly-positive pixels**: class 0 = no alert
#'   (value 0), classes 1-4 = the quartile bins
#'   `c(0, q25, q50, q75, Inf)` of pixels with at least one alert. This
#'   adaptive scheme applies to **all** modes (`"count"`, `"rolling"`,
#'   `"trend"`) — for trend the strictly-positive pixels are the
#'   significant-decline magnitudes.
#'   Degenerate distributions (tied quantiles) collapse to fewer
#'   occupied classes rather than erroring; an all-zero raster maps
#'   entirely to class 0.
#' @param cache_result,result_cache_dir Passed through to
#'   [read_fast_alert_raster()] (spec 017 D6): whether to persist the
#'   underlying continuous raster as a content-addressed COG, and where.
#' @param parallel Passed through to [read_fast_alert_raster()] (spec 017
#'   D4): optional multi-core per-scene raster compute via \pkg{furrr}.
#'
#' @param apply_zone_mask Logical. When `TRUE` (default), pixels outside the
#'   monitoring zone polygon (the managed UGF perimeter) are set to `NA`.
#' @param mask_polygon Optional `sf`/`sfc` polygon used as the zone mask
#'   instead of the polygon stored for the zone in the database.
#' @param source_s2 Sentinel-2 reflectance source, `NULL` (default),
#'   `"sen2cor"` or `"theia"`. Passed through to [read_fast_alert_raster()]
#'   (folder of that source, calibration warning, `source_s2` GeoTIFF tag on the
#'   continuous COG). The persisted 0-4 mask carries the same `source_s2` tag,
#'   and the source enters its content-addressed name, so a Sen2Cor and a THEIA
#'   mask never share a file. `NULL`: behaviour, names and files unchanged.
#' @return Invisibly, the absolute path to the persisted TIF, or
#'   `NULL` if [read_fast_alert_raster()] returned `NULL` (no scene
#'   in the window or empty cache).
#'
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @seealso [read_fast_alert_mask()] (the strict reader, mirror of
#'   [read_fordead_dieback_mask()]), [read_fast_alert_raster()] (the
#'   continuous live compute), [fordead_alert_mask()] (the cell
#'   selector that consumes the persisted 0-4 mask).
#'
#' @export
compute_fast_alert_mask <- function(con, zone_id,
                                    index          = c("NDVI", "NBR", "NDMI", "NDRE"),
                                    threshold      = NULL,
                                    date_from, date_to,
                                    mode           = c("count", "rolling", "trend"),
                                    window_days    = 30L,
                                    months           = 6:9,
                                    min_years        = 4L,
                                    min_obs_per_year = 2L,
                                    alpha            = 0.05,
                                    cache_dir,
                                    mask_cache_dir  = NULL,
                                    breaks          = NULL,
                                    apply_zone_mask = TRUE,
                                    mask_polygon    = NULL,
                                    cache_result     = TRUE,
                                    result_cache_dir = NULL,
                                    parallel         = FALSE,
                                    source_s2        = NULL) {
  mode  <- match.arg(mode)
  source_s2 <- .s2_source_valider(source_s2)
  # Mode-dependent default index (mirror of read_fast_alert_raster):
  # NDVI for count/rolling, NDMI for trend. Explicit `index` wins.
  if (missing(index)) {
    index <- if (mode == "trend") "NDMI" else "NDVI"
  } else {
    index <- match.arg(index, c("NDVI", "NBR", "NDMI", "NDRE"))
  }
  if (!requireNamespace("terra", quietly = TRUE)) {
    cli::cli_abort("Package {.pkg terra} required.")
  }
  if (length(zone_id) != 1L || is.na(zone_id) ||
      !is.finite(suppressWarnings(as.numeric(zone_id)))) {
    cli::cli_abort("{.arg zone_id} must be a single non-NA integer.")
  }
  zid <- as.integer(zone_id)

  # Derive mask_cache_dir from cache_dir when not provided. Mirrors the
  # convention used by `run_fordead_dieback()` for `<...>/fordead/`.
  if (is.null(mask_cache_dir)) {
    cache_dir <- if (is.null(source_s2)) {
      .s2_dossier_lecture(cache_dir, NULL, "fast")
    } else {
      .s2_dossier_si_source(cache_dir, source_s2)
    }
    mask_cache_dir <- .s2_dossier_frere(cache_dir, "fast")
  }
  if (!dir.exists(mask_cache_dir)) {
    dir.create(mask_cache_dir, recursive = TRUE, showWarnings = FALSE)
  }
  zone_dir <- file.path(mask_cache_dir, sprintf("zone_%d", zid))
  if (!dir.exists(zone_dir)) {
    dir.create(zone_dir, recursive = TRUE, showWarnings = FALSE)
  }

  # An explicitly-supplied `breaks` is validated up front; the default
  # (quartiles) is computed below, once the continuous raster exists.
  if (!is.null(breaks) && (!is.numeric(breaks) || length(breaks) != 5L)) {
    cli::cli_abort("{.arg breaks} must be a numeric vector of length 5 (5 cut points).")
  }

  # spec 016 — propagate the UGF mask to the underlying continuous
  # raster *before* discretisation. The persisted 0-4 mask thus
  # already has NA outside the UGFs (compact on disk via DEFLATE,
  # and the reader doesn't need to re-mask).
  cont <- read_fast_alert_raster(
    con             = con,
    zone_id         = zid,
    index           = index,
    threshold       = threshold,
    date_from       = date_from,
    date_to         = date_to,
    mode            = mode,
    window_days      = window_days,
    months           = months,
    min_years        = min_years,
    min_obs_per_year = min_obs_per_year,
    alpha            = alpha,
    cache_dir        = cache_dir,
    apply_zone_mask  = apply_zone_mask,
    mask_polygon     = mask_polygon,
    cache_result     = cache_result,
    result_cache_dir = result_cache_dir,
    parallel         = parallel,
    source_s2        = source_s2
  )
  if (is.null(cont)) {
    cli::cli_alert_info("No FAST alert raster to persist for zone {.val {zid}}.")
    return(invisible(NULL))
  }

  # spec 017 (D2) — adaptive quartile breaks on the strictly-positive
  # pixels. Class 0 = no alert (value 0); classes 1-4 = the quartile
  # bins of pixels that have at least one alert. Same scheme for count
  # and rolling.
  if (is.null(breaks)) {
    breaks <- .fast_alert_quartile_breaks(cont)
  }

  # Discretise: 0 for value <= breaks[1] (= 0 by default), then 1..4
  # for the upper bins. `terra::classify` matrix: from, to, becomes.
  rcl <- matrix(c(
    -Inf,      breaks[1L], 0,
    breaks[1L], breaks[2L], 1,
    breaks[2L], breaks[3L], 2,
    breaks[3L], breaks[4L], 3,
    breaks[4L], breaks[5L], 4
  ), ncol = 3, byrow = TRUE)
  mask <- terra::classify(cont, rcl, include.lowest = TRUE, right = TRUE)
  mask <- terra::as.int(mask)
  names(mask) <- "fast_alert_class"
  # La source voyage avec le masque (tag GeoTIFF `source_s2`, comme le COG
  # continu) : sans elle, un masque Sen2Cor et un masque THEIA du meme dossier
  # `fast*/zone_<id>/` sont indiscernables (constate le 2026-11-29).
  if (!is.null(source_s2)) {
    try(terra::metags(mask) <- c(source_s2 = source_s2), silent = TRUE)
  }

  # v0.198.0 — nom adressé par le contenu (brief nemetonshiny 2026-09-23).
  # L'ancien horodatage à la seconde faisait tomber deux masques distincts
  # calculés dans la même seconde (cache chaud : ~0,1 s par appel) sur le
  # même fichier, le second écrasant le premier sous un SpatRaster déjà
  # adossé au disque. Le hash porte sur la grille, les valeurs discrétisées
  # et (index, mode) : deux appels identiques rendent le même fichier sans
  # le réécrire, deux appels différents ne peuvent plus se télescoper.
  out_path <- file.path(zone_dir, .fast_alert_mask_filename(mask, index, mode,
                                                            source_s2 = source_s2))
  if (file.exists(out_path)) {
    # Même contenu déjà persisté : on ne réécrit pas (un SpatRaster ouvert
    # dessus reste valide) ; on rafraîchit seulement le mtime pour le LRU
    # et pour que read_fast_alert_mask() le désigne comme le plus récent.
    Sys.setFileTime(out_path, Sys.time())
  } else {
    # Écriture dans un fichier temporaire du même répertoire puis
    # renommage : un lecteur concurrent ne voit jamais un TIF à moitié écrit.
    # Le point initial le cache à list.files(), donc au GC et au lecteur.
    tmp_path <- tempfile(".fast_alert_tmp_", tmpdir = zone_dir, fileext = ".tif")
    tryCatch({
      terra::writeRaster(mask, tmp_path,
                         filetype  = "GTiff",
                         datatype  = "INT1U",
                         gdal      = c("COMPRESS=DEFLATE", "PREDICTOR=2",
                                       "TILED=YES"))
      if (!file.rename(tmp_path, out_path)) {
        stop("rename failed")
      }
    }, error = function(e) {
      unlink(tmp_path)
      cli::cli_warn("Failed to persist FAST alert mask at {.path {out_path}}: {conditionMessage(e)}")
      out_path <<- NA_character_
    })
  }
  # Trim to the most recent `keep` masks (LRU by mtime), mirroring
  # `.fast_raster_gc()` for the continuous COGs.
  if (!is.na(out_path)) .fast_alert_mask_gc(zone_dir)
  invisible(out_path)
}

# v0.198.0 — nom de fichier adressé par le contenu d'un masque 0-4 :
#   fast_alert_<INDEX>_<mode>_<hash16>.tif
# Le hash couvre la grille (CRS, étendue, résolution) et les valeurs
# discrétisées : il résume donc tout ce qui a produit le masque (scènes,
# seuil, fenêtre, paramètres de tendance, bornes, polygone de masque)
# sans avoir à en tenir la liste. `index` et `mode` sont repris en clair
# pour la lisibilité et entrent aussi dans le hash.
# `source_s2` n'entre dans le hash que s'il est donne : sans source, les noms
# restent ceux d'avant (aucun masque existant ne change de nom).
.fast_alert_mask_filename <- function(mask, index, mode, source_s2 = NULL) {
  cle <- list(
    index  = index,
    mode   = mode,
    crs    = terra::crs(mask),
    ext    = as.vector(terra::ext(mask)),
    res    = terra::res(mask),
    values = terra::values(mask, mat = FALSE)
  )
  if (!is.null(source_s2)) cle$source_s2 <- source_s2
  h <- rlang::hash(cle)
  sprintf("fast_alert_%s_%s_%s.tif", toupper(index), tolower(mode),
          substr(h, 1L, 16L))
}

# Keep at most `keep` discretised 0-4 masks per zone directory (LRU by
# mtime). Targets ONLY `fast_alert_<ts>.tif` files, so it never touches the
# continuous COGs (`fast_<INDEX>_*`) that share the directory when
# `mask_cache_dir == result_cache_dir` (the validation-sampling case).
.fast_alert_mask_gc <- function(zone_dir,
                                keep = getOption("nemeton.fast_mask_keep", 20L)) {
  files <- list.files(zone_dir, pattern = "^fast_alert_.*\\.tif$",
                      full.names = TRUE)
  if (length(files) <= keep) return(invisible(NULL))
  mt  <- file.info(files)$mtime
  old <- files[order(mt, decreasing = TRUE)][-seq_len(keep)]
  unlink(old)
  invisible(NULL)
}


# spec 017 (D2) — 0-4 discretisation breaks from quartiles of the
# strictly-positive pixels of `cont`. Returns 5 cut points
# `c(0, q25, q50, q75, Inf)`: the bin `(-Inf, 0]` is class 0 (no alert),
# then the four quartile bins are classes 1-4. An all-zero / all-NA
# raster yields `c(0, 1, 2, 3, Inf)` (every pixel falls in class 0).
# Tied quantiles are kept as-is — they make the corresponding upper
# bins empty (fewer occupied classes), never an error.
.fast_alert_quartile_breaks <- function(cont) {
  vals <- terra::values(cont, mat = FALSE)
  pos  <- vals[!is.na(vals) & vals > 0]
  if (!length(pos)) return(c(0, 1, 2, 3, Inf))
  qs <- as.numeric(stats::quantile(pos, probs = c(.25, .5, .75),
                                   names = FALSE, type = 7))
  c(0, qs, Inf)
}


#' Read the most recent FAST alert mask for a monitoring zone
#'
#' Strict mirror of [read_fordead_dieback_mask()]: looks under
#' `<cache_dir>/zone_<zone_id>/` for files matching
#' `^fast_alert_[A-Za-z0-9._-]+\\.tif$` and returns the most recently
#' written or reused one (by mtime, ties broken by filename). Pass
#' `run_id` to read a specific persisted mask by its filename suffix.
#'
#' "Most recent" means the mask of the **last call** to
#' [compute_fast_alert_mask()] in that directory, whatever its index,
#' mode or threshold. A caller that needs a given mask should keep the
#' path returned by [compute_fast_alert_mask()] rather than rely on it.
#'
#' Returns `NULL` when the directory or any matching file is absent —
#' the same dégradation pattern as [read_fordead_dieback_mask()] so
#' the app can `is.null(mask)` and show an empty state.
#'
#' @param con A `DBIConnection`. Currently unused (the function reads
#'   from disk only) but kept in the signature for symmetry with
#'   [read_fordead_dieback_mask()] and future SQL-side filtering.
#' @param zone_id Integer scalar.
#' @param run_id Optional character. Filename suffix after
#'   `fast_alert_`: `"<INDEX>_<mode>_<hash16>"` since v0.198.0 (content
#'   addressed), or a `"%Y%m%dT%H%M%S"` timestamp for masks written by
#'   earlier versions. When `NULL`, the most recent persisted mask is
#'   returned.
#' @param cache_dir Path to the FAST mask cache root (typically
#'   `<project>/cache/layers/fast`).
#'
#' @param apply_zone_mask Logical. When `TRUE` (default), pixels outside the
#'   monitoring zone polygon (the managed UGF perimeter) are set to `NA`.
#' @param mask_polygon Optional `sf`/`sfc` polygon used as the zone mask
#'   instead of the polygon stored for the zone in the database.
#' @param source_s2 `NULL` (default), `"sen2cor"` or `"theia"`. Used only for
#'   a project in the per-source layout (option `nemeton.dossiers_par_source`
#'   on, see [s2_dossiers_par_source()], and [s2_disposition_projet()] is
#'   `"par_source"`); otherwise `cache_dir` is read as given, as before. In
#'   that layout the declared source (`source_s2`, else the suffix of
#'   `cache_dir`, else Sen2Cor, the FAST default) is read first, then the
#'   OTHER source, then the unsuffixed folder; the result carries the
#'   attributes `source_s2` (the `source_s2` tag of the file when present,
#'   else the source of the folder read, `NA` for the unsuffixed folder) and
#'   `source_s2_repli` (`TRUE` when the other source was served). Mission 124.
#'   The tag wins over the folder, and `source_s2_repli` compares the label
#'   (tag, else folder) with the declared source: a file tagged `"theia"`
#'   found in the `_sen2cor` folder of a Sen2Cor-declared project is labelled
#'   `"theia"` with `source_s2_repli = TRUE`. A tag that contradicts its folder
#'   is an anomaly of the file; the prudent reading is to trust the data and
#'   warn whenever it is not of the declared source.
#' @return A `terra::SpatRaster` (single layer, categorical 0-4) or
#'   `NULL`. When the file carries a `source_s2` GeoTIFF tag (written by
#'   [compute_fast_alert_mask()] called with `source_s2`), the raster has a
#'   `source_s2` attribute (`"sen2cor"` or `"theia"`).
#'
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @seealso [compute_fast_alert_mask()] (the writer),
#'   [read_fordead_dieback_mask()] (the FORDEAD mirror),
#'   [fordead_alert_mask()] (the consumer that selects alert cells).
#'
#' @export
read_fast_alert_mask <- function(con,
                                 zone_id,
                                 run_id    = NULL,
                                 cache_dir = NULL,
                                 apply_zone_mask = TRUE,
                                 mask_polygon    = NULL,
                                 source_s2       = NULL) {
  if (length(zone_id) != 1L || is.na(zone_id) ||
      !is.finite(suppressWarnings(as.numeric(zone_id)))) {
    cli::cli_abort("{.arg zone_id} must be a single non-NA integer.")
  }
  zid <- as.integer(zone_id)
  source_s2 <- .s2_source_valider(source_s2)

  # Mission 124 : projet range par source -> source declaree, puis l'autre.
  # Ancienne disposition : le dossier donne, tel quel (source_s2 sans effet).
  trouve <- NULL
  if (.s2_projet_par_source(cache_dir)) {
    trouve <- .s2_lire_par_source(cache_dir, source_s2, "fast", function(d) {
      .fast_fichier_masque(d, zid, run_id)
    })
    if (is.null(trouve)) return(NULL)
    fp <- trouve$valeur
  } else {
    if (is.null(cache_dir) || !nzchar(cache_dir) || !dir.exists(cache_dir)) {
      return(NULL)
    }
    fp <- .fast_fichier_masque(cache_dir, zid, run_id)
    if (is.null(fp)) return(NULL)
  }
  if (!requireNamespace("terra", quietly = TRUE)) {
    cli::cli_abort("Package {.pkg terra} required.")
  }
  out <- terra::rast(fp)

  # spec 016 (v0.49.0) — re-mask at read time for back-compat with
  # TIFs written by compute_fast_alert_mask() before v0.49.0 (which
  # were not masked at write). A re-mask on an already-masked raster
  # is a no-op (NAs stay NAs).
  src <- .fast_tag_source(out)
  if (isTRUE(apply_zone_mask)) {
    poly <- mask_polygon %||%
      (if (!is.null(con)) tryCatch(.get_zone_aoi(con, zid),
                                   error = function(e) NULL) else NULL)
    out <- .apply_zone_mask(out, poly)
  }
  if (!is.null(trouve)) {
    # La source du fichier (tag) prime sur celle du dossier quand elle est lue.
    lue <- src %||% trouve$source
    return(.s2_etiqueter(out, lue, .s2_est_repli(lue, trouve$declaree)))
  }
  if (!is.null(src)) attr(out, "source_s2") <- src
  out
}

# Masque `fast_alert_<run>.tif` d'une zone dans `cache_dir` tel quel : celui de
# `run_id`, sinon le plus recent par mtime (les noms adresses par contenu ne sont
# plus chronologiques, v0.198.0), departage par nom ; NULL si absent.
.fast_fichier_masque <- function(cache_dir, zid, run_id = NULL) {
  zone_dir <- file.path(cache_dir, sprintf("zone_%d", zid))
  if (!dir.exists(zone_dir)) return(NULL)
  if (!is.null(run_id)) {
    fp <- file.path(zone_dir, sprintf("fast_alert_%s.tif", as.character(run_id)))
    return(if (file.exists(fp)) fp else NULL)
  }
  files <- list.files(zone_dir,
                      pattern    = "^fast_alert_[A-Za-z0-9._-]+\\.tif$",
                      full.names = TRUE)
  if (!length(files)) return(NULL)
  mt    <- file.info(files)$mtime
  files <- files[order(mt, basename(files))]
  files[length(files)]
}

# Source Sentinel-2 lue dans le tag GeoTIFF `source_s2` d'un raster FAST
# (COG continu ou masque 0-4) : "sen2cor", "theia", ou NULL (tag absent :
# fichier ecrit sans source, ou avant 2026.11.53).
.fast_tag_source <- function(r) {
  m <- tryCatch(terra::metags(r), error = function(e) NULL)
  if (is.null(m) || !NROW(m)) return(NULL)
  v <- if (is.data.frame(m)) m$value[m$name == "source_s2"] else m[["source_s2"]]
  v <- as.character(v)
  if (length(v) == 1L && v %in% c("sen2cor", "theia")) v else NULL
}
