# ============================================================
# fordead_layer.R — read an auxiliary FORDEAD diagnostic raster
# ------------------------------------------------------------
# The persist phase of run_fordead_dieback() writes, besides the
# categorical 0-4 dieback mask, a per-run model bundle under
# zone_<id>/model_<run_id>/ (.write_fordead_model_bundle). This reader
# exposes the bundle's map-relevant single-band rasters so the app
# (Carte FORDEAD) can offer them as selectable display layers, on the
# same footing as read_fordead_dieback_mask().
# ============================================================


#' Read an auxiliary FORDEAD diagnostic raster (model bundle)
#'
#' Loads one of the map-relevant single-band rasters written to the
#' per-run model bundle (`zone_<id>/model_<run_id>/`) by the persist
#' phase of [run_fordead_dieback()], and applies the UGF zone mask the
#' same way [read_fordead_dieback_mask()] does.
#'
#' Recognised layers:
#' \describe{
#'   \item{`"first_anomaly"`}{First confirmed-anomaly date per pixel
#'     (days since 1970-01-01) — feeds the "date de première détection"
#'     display layer.}
#'   \item{`"anomaly_index"`}{Latest continuous anomaly index — feeds the
#'     "indice d'anomalie / sévérité continue" display layer.}
#'   \item{`"modelled_pixels"`}{Binary mask of pixels the harmonic model
#'     could be fitted on — feeds the "confiance / zone modélisée"
#'     display layer.}
#' }
#'
#' Returns `NULL` (never errors) when the cache, the zone, the bundle or
#' the layer file is missing — older runs predating a layer simply yield
#' `NULL`, so the caller degrades gracefully.
#'
#' @param con A `DBIConnection` or `NULL`. Used only to resolve the UGF
#'   AOI for the zone mask (skipped when `NULL`).
#' @param zone_id Integer. `monitoring_zone.id`.
#' @param layer Character. One of `"first_anomaly"`, `"anomaly_index"`,
#'   `"modelled_pixels"`.
#' @param run_id Character or `NULL`. Run timestamp; `NULL` picks the
#'   most recent bundle.
#' @param cache_dir Character. Project FORDEAD cache root
#'   (`<project>/cache/layers/fordead`), same as
#'   [read_fordead_dieback_mask()].
#' @param apply_zone_mask Logical. Restrict to the UGF perimeter
#'   (default `TRUE`).
#' @param mask_polygon Optional `sf`/`sfc` overriding the DB-resolved
#'   AOI.
#' @param source_s2 Used only when the option `nemeton.dossiers_par_source` is
#'   on ([s2_dossiers_par_source()]); ignored otherwise. `NULL` (default): the
#'   folder of the FORDEAD default source (`<cache_dir>_sen2cor`) when it
#'   exists, else `cache_dir` as given; `"theia"` / `"sen2cor"`: that source
#'   folder, else `cache_dir` without suffix (the layout before the migration).
#'   With the option on, pass the source of the run.
#'   In a project in the per-source layout (option on and
#'   [s2_disposition_projet()] is `"par_source"`), the declared source
#'   (`source_s2`, else the suffix of `cache_dir`, else the method default) is
#'   read first, then the OTHER source, then the unsuffixed folder (legacy
#'   location, read before as well); the result then carries the attributes
#'   `source_s2` (source actually read, `NA` for the legacy location) and
#'   `source_s2_repli` (`TRUE` when the other source was served). Mission 124.
#'
#' @return A `terra::SpatRaster` (single band) or `NULL`.
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @export
read_fordead_layer <- function(con,
                               zone_id,
                               layer,
                               run_id    = NULL,
                               cache_dir = NULL,
                               apply_zone_mask = TRUE,
                               mask_polygon    = NULL,
                               source_s2       = NULL) {
  layers <- c("first_anomaly", "anomaly_index", "modelled_pixels")
  if (length(layer) != 1L || !layer %in% layers) {
    stop(sprintf("`layer` must be one of %s.",
                 paste(sprintf('"%s"', layers), collapse = ", ")),
         call. = FALSE)
  }
  if (length(zone_id) != 1L || is.na(zone_id) ||
      !is.finite(suppressWarnings(as.numeric(zone_id)))) {
    stop("`zone_id` must be a single non-NA integer.", call. = FALSE)
  }
  source_s2 <- .s2_source_valider(source_s2)
  zid <- as.integer(zone_id)
  fichier <- function(d) {
    bundle <- .fordead_bundle_du_dossier(d, zid, run_id)
    if (is.null(bundle)) return(NULL)
    fp <- file.path(bundle, sprintf("%s.tif", layer))
    if (file.exists(fp)) fp else NULL
  }
  # Mission 124 : projet range par source -> source declaree, puis l'autre.
  trouve <- NULL
  if (.s2_projet_par_source(cache_dir)) {
    trouve <- .s2_lire_par_source(cache_dir, source_s2, "fordead", fichier,
                               recent = is.null(run_id))
    if (is.null(trouve)) return(NULL)
    fp <- trouve$valeur
  } else {
    # Regle d'avant, a l'identique : le dossier resolu, puis
    # `.locate_fordead_model_bundle()` qui le resout une seconde fois (sans
    # source : dossier Sen2Cor s'il existe). Ancienne disposition inchangee.
    cache_dir <- .s2_dossier_lecture(cache_dir, source_s2, "fordead")
    if (is.null(cache_dir) || !nzchar(cache_dir) || !dir.exists(cache_dir)) {
      return(NULL)
    }
    bundle <- .locate_fordead_model_bundle(cache_dir, zid, run_id = run_id)
    if (is.null(bundle)) return(NULL)
    fp <- file.path(bundle, sprintf("%s.tif", layer))
    if (!file.exists(fp)) return(NULL)
  }
  if (!requireNamespace("terra", quietly = TRUE)) {
    stop("Package `terra` required.", call. = FALSE)
  }

  out <- tryCatch(terra::rast(fp), error = function(e) NULL)
  if (is.null(out)) return(NULL)

  # Same UGF re-mask as read_fordead_dieback_mask(): FORDEAD's output is
  # filtered through the national BD Forêt v2 mask (superset of the
  # user's UGFs); restrict to the actual perimeter.
  if (isTRUE(apply_zone_mask)) {
    poly <- mask_polygon %||%
      (if (!is.null(con)) tryCatch(.get_zone_aoi(con, zid),
                                   error = function(e) NULL) else NULL)
    out <- .apply_zone_mask(out, poly)
  }
  if (!is.null(trouve)) out <- .s2_etiqueter(out, trouve$source, trouve$repli)
  out
}
