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


#' Can a RECONFORT run resume without re-ingesting Sentinel-2?
#'
#' Tells whether [run_reconfort_dieback()] can be called again on a working
#' directory with `skip_ingest = TRUE`, i.e. reuse the scenes already extracted
#' there and redo only the classification. The caller no longer has to know the
#' layout of the working directory.
#'
#' The rule is the one [run_reconfort_dieback()] applies itself (a shared
#' internal helper): every tile must have a non-empty
#' `<output_dir>/s2_download/extracted/<tile>/` folder. With `tiles = NULL`
#' the tiles are those of the latest run (`tiles` of its `run_meta.json`), or,
#' when it records none, those found under `extracted/` (at least one is
#' required).
#' On top of it, because the extracted scenes carry no year, the function
#' refuses a working directory whose latest completed run is not of `s2_year`:
#' a `results/*/final/run_meta.json` carrying a `run_id` must exist, and the one
#' with the greatest `run_id` must record `s2_year` (and, when `source_s2` is
#' given, that source; a run without a recorded source counts as `"theia"`).
#' The Sen2Cor route reads no extracted scene (it uses its durable band cache),
#' so with `source_s2 = "sen2cor"` the scene check is skipped and only the run
#' check applies.
#'
#' On the Sen2Cor route the pipeline ignores `skip_ingest`: there, `TRUE` saves
#' no ingestion (the run only tells that a completed run of that year exists).
#'
#' Known limit: `extracted/` is never purged, so scenes of two years can mix
#' there when a run fails before writing its `run_meta.json`; the year check
#' only sees the latest completed run.
#'
#' The year rule is shared with the `skip_ingest` guard of
#' [run_reconfort_dieback()], which refuses a working directory whose latest
#' run is of another year. That error's class,
#' `nemeton_reconfort_reprise_autre_annee`, is carried by the parent error:
#' the general handler of the run re-raises it as "RECONFORT dieback run
#' failed" with `parent = e`, so test it with `rlang::cnd_inherits()` (a plain
#' `tryCatch(nemeton_reconfort_reprise_autre_annee = )` does not catch it). The
#' guard lets a directory with no `run_meta.json` pass (an interrupted run can
#' be resumed); this function is stricter and returns `FALSE` (`"no_run_meta"`).
#'
#' `output_dir` is the working directory itself (the `output_dir` given to
#' [run_reconfort_dieback()], or `workdir` in its result), whatever the
#' `reconfort_<source>` layout of the cache.
#'
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @param output_dir The RECONFORT working directory.
#' @param s2_year Integer, the Sentinel-2 year of the run to resume.
#' @param source_s2 `NULL` (source not checked) or `"theia"` / `"sen2cor"`.
#' @param tiles `NULL`, or the MGRS tile codes the run will use (as given to
#'   [run_reconfort_dieback()]), checked one by one like the pipeline does.
#' @return `TRUE` or `FALSE`. When `FALSE`, `attr(, "reason")` is one of
#'   `"no_workdir"`, `"bad_year"`, `"no_scene"`, `"empty_tile"`, `"no_run_meta"`,
#'   `"other_year"`, `"other_source"`; for `"empty_tile"` the tiles concerned
#'   are in `attr(, "tiles")`.
#' @seealso [run_reconfort_dieback()], [reconfort_resultat_existant()]
#' @export
#' @examples
#' reconfort_reprise_possible(tempfile(), s2_year = 2025)
reconfort_reprise_possible <- function(output_dir, s2_year, source_s2 = NULL,
                                       tiles = NULL) {
  non <- function(reason, ...) structure(FALSE, reason = reason, ...)
  source_s2 <- .s2_source_valider(source_s2)
  if (!is.character(output_dir) || length(output_dir) != 1L ||
      is.na(output_dir) || !nzchar(output_dir) || !dir.exists(output_dir)) {
    return(non("no_workdir"))
  }
  s2_year <- suppressWarnings(as.integer(s2_year))
  if (length(s2_year) != 1L || is.na(s2_year)) return(non("bad_year"))
  dernier <- .reconfort_dernier_run(output_dir)
  if (!identical(source_s2, "sen2cor")) {
    ext <- file.path(output_dir, "s2_download", "extracted")
    if (is.null(tiles)) {
      # Les tuiles du dernier run (ecrites par le pipeline), comme la garde
      # du pipeline qui verifie celles de l'AOI ; a defaut, les dossiers presents.
      tiles <- as.character(unlist(dernier$tiles))
      if (!length(tiles) || anyNA(tiles) || !all(grepl("^T?[0-9]{2}[A-Z]{3}$", tiles))) {
        tiles <- if (dir.exists(ext)) basename(list.dirs(ext, recursive = FALSE)) else character()
      }
      if (!length(tiles)) return(non("no_scene"))
    } else {
      .reconfort_check_tiles(tiles)
    }
    vides <- .reconfort_tuiles_sans_scene(ext, tiles)
    if (length(vides)) return(non("empty_tile", tiles = vides))
  }
  if (is.null(dernier)) return(non("no_run_meta"))
  if (.reconfort_autre_annee(dernier, s2_year)) return(non("other_year"))
  if (!is.null(source_s2)) {
    src <- .migration_source_meta(dernier)
    if (is.na(src)) src <- "theia"
    if (!identical(src, source_s2)) return(non("other_source"))
  }
  TRUE
}
