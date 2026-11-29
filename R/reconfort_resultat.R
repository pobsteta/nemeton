# reconfort_resultat_existant() - un resultat RECONFORT existe-t-il deja ? (mission 108)

#' Latest existing RECONFORT result of a zone and year
#'
#' Tells whether a RECONFORT run already exists for a zone and a Sentinel-2
#' year, so that the caller can ask before launching a new (long) run. It reads
#' the run witnesses `reconfort_run_<run_id>.json` written next to the
#' `zone_<id>/` copies by [run_reconfort_dieback()], and the `run_meta.json` of
#' the IOTA2 `final/` folders, in the source folders `reconfort_sen2cor` /
#' `reconfort_theia` (when the option `nemeton.dossiers_par_source` is on, see
#' [s2_dossiers_par_source()]) and in the legacy layout. The witnesses are only
#' written when that option is on and `source_s2` was given to the run; without
#' them a run is found while its working directory (`final/run_meta.json`) exists.
#'
#' To redo only the classification, call [run_reconfort_dieback()] again with
#' `skip_ingest = TRUE` (the ingested scenes of the working directory are
#' reused; the Sen2Cor route reads its durable band cache).
#'
#' @param cache_dir The `cache_dir` given to [run_reconfort_dieback()].
#' @param zone_id Scalar monitoring-zone id.
#' @param s2_year Integer, the Sentinel-2 year of the run.
#' @param source_s2 `NULL` (any source) or `"theia"` / `"sen2cor"`.
#' @return A one-row `data.frame` (`run_id`, `date` as `POSIXct` read from the
#'   run id, `source`, `s2_year`, `zone_id`, `dossier`), or `NULL` when no
#'   matching run exists. A run without a recorded source is `"theia"`, the
#'   historical default route, unless its `acquisition` is `"sen2cor"`.
#' @seealso [run_reconfort_dieback()], [reconfort_cache_manifest()]
#' @export
#' @examples
#' reconfort_resultat_existant(tempfile(), zone_id = 1, s2_year = 2025)
reconfort_resultat_existant <- function(cache_dir, zone_id, s2_year,
                                        source_s2 = NULL) {
  source_s2 <- .s2_source_valider(source_s2)
  if (!is.character(cache_dir) || length(cache_dir) != 1L || is.na(cache_dir) ||
      !.reconfort_cache_present(cache_dir, source_s2)) return(NULL)
  if (length(zone_id) != 1L || is.na(zone_id)) return(NULL)
  s2_year <- suppressWarnings(as.integer(s2_year))
  if (length(s2_year) != 1L || is.na(s2_year)) return(NULL)
  rows <- list()
  add <- function(meta, dossier, src_dossier) {
    if (is.null(meta)) return()
    if (!identical(as.integer(meta$s2_year %||% NA), s2_year)) return()
    rid <- as.character(meta$run_id %||% NA_character_)
    if (is.na(rid) || !nzchar(rid)) return()
    src <- .migration_source_meta(meta)
    if (is.na(src)) src <- src_dossier
    if (is.na(src)) src <- "theia"
    rows[[length(rows) + 1L]] <<- data.frame(
      run_id = rid, source = src, dossier = dossier,
      coherent = is.na(src_dossier) || identical(src_dossier, src),
      stringsAsFactors = FALSE)
  }
  src_de <- .reconfort_source_du_chemin
  zid <- as.integer(zone_id)
  # Temoins de run
  for (zd in .reconfort_zone_dirs(cache_dir, zid, NULL)) {
    for (f in Sys.glob(file.path(zd, "reconfort_run_*.json"))) {
      add(.migration_lire_json(f), zd, src_de(f))
    }
  }
  # run_meta.json des dossiers final/ (dossier de travail encore present)
  lab <- sprintf("iota2_results_classif_labels-z%d-S2_%d", zid, s2_year)
  racines <- c(.reconfort_roots_source(cache_dir), cache_dir,
               file.path(cache_dir, "reconfort"))
  globs <- unlist(lapply(racines, function(r) c(
    file.path(r, sprintf("output_zone_%d", zid), "results", lab, "final", "run_meta.json"),
    file.path(r, "*", "results", lab, "final", "run_meta.json"))))
  for (f in unique(Sys.glob(globs))) {
    add(.migration_lire_json(f), dirname(f), src_de(f))
  }
  if (!length(rows)) return(NULL)
  d <- do.call(rbind, rows)
  if (!is.null(source_s2)) d <- d[d$source == source_s2, , drop = FALSE]
  if (!nrow(d)) return(NULL)
  # Un meme run peut etre vu deux fois (temoin, `final/`, copie du `final/` dans
  # le dossier de la source effective) : on prefere la ligne dont le dossier est
  # celui de la source du run.
  d <- d[d$run_id == max(d$run_id), , drop = FALSE]
  d <- d[order(!d$coherent), , drop = FALSE][1L, , drop = FALSE]
  data.frame(
    run_id = d$run_id,
    date = as.POSIXct(strptime(d$run_id, "%Y%m%dT%H%M%S", tz = "")),
    source = d$source, s2_year = s2_year, zone_id = as.integer(zone_id),
    dossier = d$dossier, stringsAsFactors = FALSE)
}
