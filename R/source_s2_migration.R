# source_s2_migration.R - migration des dossiers existants vers les dossiers par
# source (mission 108). Les caches et resultats du suivi sanitaire ecrits avant la
# mission 108 n'ont pas de suffixe de source (ou le suffixe `_theia` de la
# mission 096) : on les renomme `<dossier>_sen2cor` / `<dossier>_theia` selon la
# source lue dans leurs resultats. Rien n'est recalcule, rien n'est supprime,
# aucun dossier cible existant n'est ecrase.

#' @noRd
NULL

.MIGRATION_MARQUEUR <- ".migration_source_s2.json"

.MIGRATION_COLONNES <- c("dossier", "de", "vers", "source", "action", "detail")

# Journal vide (memes colonnes que le journal rendu).
.migration_journal_vide <- function() {
  data.frame(dossier = character(0), de = character(0), vers = character(0),
             source = character(0), action = character(0),
             detail = character(0), stringsAsFactors = FALSE)
}

.migration_ligne <- function(dossier, de, vers, source, action, detail = NA_character_) {
  data.frame(dossier = dossier, de = de, vers = vers,
             source = source %||% NA_character_, action = action,
             detail = detail, stringsAsFactors = FALSE)
}

# Lit un JSON ; NULL si absent ou illisible.
.migration_lire_json <- function(f) {
  if (!file.exists(f)) return(NULL)
  tryCatch(jsonlite::read_json(f, simplifyVector = FALSE), error = function(e) NULL)
}

# Source ecrite dans un bloc de metadonnees : `source_s2` si valide, sinon
# `sen2cor` quand `acquisition` le dit (voie Sen2Cor de RECONFORT), sinon NA.
.migration_source_meta <- function(meta) {
  if (is.null(meta)) return(NA_character_)
  s <- meta$source_s2
  if (is.character(s) && length(s) == 1L && s %in% .S2_SOURCES) return(s)
  if (identical(meta$acquisition, "sen2cor")) return("sen2cor")
  NA_character_
}

# Le plus recent (par date de modification) des fichiers, ou NA.
.migration_plus_recent <- function(fichiers) {
  fichiers <- fichiers[file.exists(fichiers)]
  if (!length(fichiers)) return(NA_character_)
  fichiers[order(as.numeric(file.mtime(fichiers)), fichiers)][length(fichiers)]
}

# --- Lecture de la source par famille de dossier -----------------------------

# FORDEAD : `zone_<id>/model_<run>/run_meta.json`.
.migration_source_fordead <- function(zone_dir) {
  f <- .migration_plus_recent(Sys.glob(file.path(zone_dir, "model_*", "run_meta.json")))
  .migration_source_meta(.migration_lire_json(f))
}

# ICD : `zone_<id>/meta.json`.
.migration_source_icd <- function(zone_dir) {
  .migration_source_meta(.migration_lire_json(file.path(zone_dir, "meta.json")))
}

# FAST continu : tag `source_s2` du COG le plus recent, sinon NA.
.migration_source_fast_raster <- function(zone_dir) {
  f <- .migration_plus_recent(list.files(zone_dir, pattern = "\\.tif$", full.names = TRUE))
  if (is.na(f) || !requireNamespace("terra", quietly = TRUE)) return(NA_character_)
  tags <- tryCatch(suppressWarnings(terra::metags(terra::rast(f))),
                   error = function(e) NULL)
  if (is.null(tags) || !length(tags)) return(NA_character_)
  v <- if (is.matrix(tags) || is.data.frame(tags)) {
    tags[tags[, "name"] == "source_s2", "value"]
  } else unname(tags[names(tags) == "source_s2"])
  if (length(v) == 1L && v %in% .S2_SOURCES) v else NA_character_
}

# RECONFORT : temoin `reconfort_run_<id>.json` de la zone, sinon `run_meta.json` du
# run le plus recent de cette zone (`racines` : dossiers ou chercher les `final/`).
.migration_source_reconfort <- function(zone_dir, zone_id, racines) {
  w <- .migration_plus_recent(Sys.glob(file.path(zone_dir, "reconfort_run_*.json")))
  s <- .migration_source_meta(.migration_lire_json(w))
  if (!is.na(s)) return(s)
  lab <- sprintf("iota2_results_classif_labels-z%s-S2_*", zone_id)
  globs <- unlist(lapply(racines, function(r) c(
    file.path(r, "*", sprintf("run_z%s_S2*", zone_id), "results", lab, "final", "run_meta.json"),
    file.path(r, sprintf("run_z%s_S2*", zone_id), "results", lab, "final", "run_meta.json"),
    file.path(r, sprintf("output_zone_%s", zone_id), "results", lab, "final", "run_meta.json"))))
  f <- .migration_plus_recent(Sys.glob(globs))
  .migration_source_meta(.migration_lire_json(f))
}

# --- Planification -----------------------------------------------------------

# Plan de migration d'un dossier `chemin` : liste d'elements
# `list(de, vers, source, entier, label)`. `defaut` est la source des dossiers sans
# source lisible ; `lire_zone(zone_dir, zone_id)` rend la source lue d'une zone ou NA.
# `base_vers(source)` rend le dossier cible d'une source.
.migration_planifier <- function(chemin, label, defaut, lire_zone, base_vers) {
  enfants <- list.files(chemin, all.files = TRUE, no.. = TRUE)
  zones <- enfants[grepl("^zone_[0-9]+$", enfants) &
                     dir.exists(file.path(chemin, enfants))]
  src_zone <- vapply(zones, function(z) {
    s <- lire_zone(file.path(chemin, z), sub("^zone_", "", z))
    if (is.na(s)) defaut else s
  }, character(1))
  distinctes <- unique(src_zone)
  if (length(distinctes) <= 1L) {
    src <- if (length(distinctes)) distinctes else defaut
    return(list(list(de = chemin, vers = base_vers(src), source = src,
                     entier = TRUE, label = label)))
  }
  # Zones de sources differentes : chaque zone part dans le dossier de sa source ;
  # le reste du dossier suit la source par defaut.
  plan <- lapply(zones, function(z) {
    list(de = file.path(chemin, z), vers = file.path(base_vers(src_zone[[z]]), z),
         source = src_zone[[z]], entier = FALSE, label = label)
  })
  reste <- setdiff(enfants, zones)
  c(plan, lapply(reste, function(e) {
    list(de = file.path(chemin, e), vers = file.path(base_vers(defaut), e),
         source = defaut, entier = FALSE, label = label)
  }))
}

# --- Execution ---------------------------------------------------------------

.migration_deplacer <- function(de, vers) {
  dir.create(dirname(vers), recursive = TRUE, showWarnings = FALSE)
  isTRUE(suppressWarnings(file.rename(de, vers)))
}

# Applique un element du plan. Jamais d'ecrasement, jamais de suppression.
.migration_appliquer <- function(el) {
  de <- el$de; vers <- el$vers
  ligne <- function(action, detail = NA_character_, de_ = de, vers_ = vers) {
    .migration_ligne(el$label, de_, vers_, el$source, action, detail)
  }
  if (identical(normalizePath(de, mustWork = FALSE),
                normalizePath(vers, mustWork = FALSE))) {
    return(ligne("conforme"))
  }
  if (!file.exists(vers)) {
    ok <- .migration_deplacer(de, vers)
    return(if (ok) ligne("renomme") else ligne("echec", "rename failed"))
  }
  if (isTRUE(el$entier) && dir.exists(de) && dir.exists(vers)) {
    # Fusion enfant par enfant, sans collision seulement.
    out <- list()
    for (e in list.files(de, all.files = TRUE, no.. = TRUE)) {
      d1 <- file.path(de, e); v1 <- file.path(vers, e)
      out[[length(out) + 1L]] <- if (file.exists(v1)) {
        ligne("conflit", "target exists, old kept in place", d1, v1)
      } else if (.migration_deplacer(d1, v1)) {
        ligne("fusionne", NA_character_, d1, v1)
      } else {
        ligne("echec", "rename failed", d1, v1)
      }
    }
    if (!length(out)) out <- list(ligne("conforme", "old folder is empty"))
    return(do.call(rbind, out))
  }
  ligne("conflit", "target exists, old kept in place")
}

# Plan pour les dossiers de `cache_layers_dir` (voir `s2_migrer_dossiers_source()`).
.migration_plan_complet <- function(L, source_fast = NULL) {
  cache <- dirname(L)
  plan <- list()
  ajouter <- function(p) plan <<- c(plan, p)
  dossier <- function(nom) file.path(L, nom)
  existe <- function(p) dir.exists(p)

  # Bandes Sentinel-2 : le dossier sans suffixe etait Sen2Cor (avant 096).
  if (existe(dossier("sentinel2"))) {
    ajouter(list(list(de = dossier("sentinel2"),
                      vers = s2_dossier_source(dossier("sentinel2"), "sen2cor"),
                      source = "sen2cor", entier = TRUE, label = "sentinel2")))
  }
  # FORDEAD, ICD, FAST, FAST continu : dossier nu (defaut Sen2Cor) ou `_theia`.
  familles <- list(
    fordead = list(lire = function(d, z) .migration_source_fordead(d)),
    icd = list(lire = function(d, z) .migration_source_icd(d)),
    fast_raster = list(lire = function(d, z) {
      s <- .migration_source_fast_raster(d)
      if (is.na(s) && !is.null(source_fast)) source_fast else s
    }),
    fast = list(lire = function(d, z) source_fast %||% NA_character_))
  for (nom in names(familles)) {
    for (suf in c("", "_theia")) {
      chemin <- dossier(paste0(nom, suf))
      if (!existe(chemin)) next
      defaut <- if (nzchar(suf)) "theia" else (source_fast %||% "sen2cor")
      if (!(nom %in% c("fast", "fast_raster"))) defaut <- if (nzchar(suf)) "theia" else "sen2cor"
      base_vers <- local({
        n <- nom
        function(s) s2_dossier_source(file.path(L, n), s)
      })
      ajouter(.migration_planifier(chemin, paste0(nom, suf), defaut,
                                   familles[[nom]]$lire, base_vers))
    }
  }
  # RECONFORT : `reconfort/` (cache du pipeline) dont les runs sans source sont THEIA.
  rec <- dossier("reconfort")
  if (existe(rec)) {
    ajouter(.migration_planifier(
      rec, "reconfort", "theia",
      function(d, z) .migration_source_reconfort(d, z, c(rec, file.path(rec, "reconfort"))),
      function(s) s2_dossier_source(rec, s)))
  }
  # `<cache>/zone_<id>` : copies RECONFORT d'avant `reconfort/` ; chaque zone part
  # sous `<cache>/reconfort_<source>/zone_<id>`.
  zc <- list.files(cache, pattern = "^zone_[0-9]+$")
  for (z in zc[dir.exists(file.path(cache, zc))]) {
    s <- .migration_source_reconfort(file.path(cache, z), sub("^zone_", "", z), cache)
    if (is.na(s)) s <- "theia"
    ajouter(list(list(de = file.path(cache, z),
                      vers = file.path(.reconfort_racine(cache, s), z),
                      source = s, entier = TRUE, label = "cache/zone")))
  }
  plan
}

#' Migrate existing health-monitoring folders to the per-source layout
#'
#' Before mission 108 the Sentinel-2 caches and results of the health-monitoring
#' methods carried no source in their name (or the `_theia` suffix of mission 096
#' for THEIA runs). This function renames them to `<folder>_sen2cor` or
#' `<folder>_theia` (see [s2_dossier_source()]), according to the source recorded
#' in their own results. It recomputes nothing, deletes nothing and never
#' overwrites an existing target folder.
#'
#' Rules, folder by folder (`<L>` is `cache_layers_dir`):
#' \itemize{
#'   \item `sentinel2` (bands): was Sen2Cor, becomes `sentinel2_sen2cor`;
#'     `sentinel2_theia` stays.
#'   \item `fordead`, `icd`: each `zone_<id>` takes the source read in its
#'     `model_*/run_meta.json` (FORDEAD) or `meta.json` (ICD) (`source_s2`); a
#'     zone without a readable source takes `sen2cor` when the folder carries no
#'     suffix, `theia` when it is `_theia`. A `_theia` folder whose results say
#'     `sen2cor` (THEIA to Sen2Cor fallback) becomes `_sen2cor`.
#'   \item `fast_raster`, `fast`: the source is the `source_s2` tag of the COG
#'     when readable, else `source_fast`, else `sen2cor` (`theia` for a `_theia`
#'     folder).
#'   \item `reconfort`: each `zone_<id>` takes the source of its latest run
#'     (`reconfort_run_<id>.json` witness or `run_meta.json`: `source_s2`, or
#'     `sen2cor` when `acquisition` is `"sen2cor"`); without a readable source
#'     it becomes `reconfort_theia` (the default route was THEIA).
#'   \item `<L>/../zone_<id>` (RECONFORT copies kept at the project cache root)
#'     move to `<L>/../reconfort_<source>/zone_<id>`.
#' }
#' When all the zones of a folder agree the whole folder is renamed. When they
#' differ, each zone goes to the folder of its own source. When the target
#' folder already exists the content is merged child by child if there is no
#' collision; a collision leaves the old entry in place and is reported
#' (`action = "conflit"`).
#'
#' The journal is also written to `<L>/.migration_source_s2.json`. A second call
#' does nothing and returns an empty journal (attribute `deja_fait` is `TRUE`),
#' unless `refaire = TRUE` (to retry after solving a conflict by hand).
#'
#' @param cache_layers_dir The project `cache/layers` folder.
#' @param source_fast `NULL`, `"sen2cor"` or `"theia"`: source of the FAST
#'   caches when it cannot be read from the files (the application knows which
#'   source it last used). Default `NULL` (`sen2cor`, the source FAST is
#'   calibrated on).
#' @param refaire Redo the migration even when the marker file exists.
#' @return A `data.frame` journal with columns `dossier`, `de`, `vers`,
#'   `source`, `action` (`"renomme"`, `"fusionne"`, `"conflit"`, `"conforme"`,
#'   `"echec"`) and `detail`.
#' @seealso [s2_dossier_source()]
#' @export
#' @examples
#' d <- file.path(tempdir(), "cache", "layers")
#' dir.create(file.path(d, "sentinel2"), recursive = TRUE)
#' s2_migrer_dossiers_source(d)[, c("dossier", "vers", "action")]
s2_migrer_dossiers_source <- function(cache_layers_dir, source_fast = NULL,
                                      refaire = FALSE) {
  if (!is.character(cache_layers_dir) || length(cache_layers_dir) != 1L ||
      is.na(cache_layers_dir) || !dir.exists(cache_layers_dir)) {
    cli::cli_abort("{.arg cache_layers_dir} must be an existing folder.")
  }
  source_fast <- .s2_source_valider(source_fast)
  L <- sub("/+$", "", cache_layers_dir)
  marqueur <- file.path(L, .MIGRATION_MARQUEUR)
  if (file.exists(marqueur) && !isTRUE(refaire)) {
    out <- .migration_journal_vide()
    attr(out, "deja_fait") <- TRUE
    return(out)
  }
  plan <- .migration_plan_complet(L, source_fast)
  lignes <- lapply(plan, .migration_appliquer)
  journal <- if (length(lignes)) do.call(rbind, lignes) else .migration_journal_vide()
  rownames(journal) <- NULL
  entree <- list(
    fait_le = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
    journal = lapply(seq_len(nrow(journal)), function(i) as.list(journal[i, ])))
  writeLines(jsonlite::toJSON(entree, auto_unbox = TRUE, null = "null",
                              na = "null", pretty = TRUE), marqueur)
  attr(journal, "deja_fait") <- FALSE
  journal
}
