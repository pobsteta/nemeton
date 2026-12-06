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

# --- Liens, verrous ------------------------------------------------------------

# Vrai pour un lien symbolique (le lien lui-meme, qu'il soit casse ou non).
.migration_est_lien <- function(chemin) {
  l <- suppressWarnings(Sys.readlink(chemin))
  !is.na(l) && nzchar(l)
}

# Dossier ou fichier en cours d'ecriture : un `.lock` dont le PID est vivant
# (RECONFORT, `<dossier de travail>/.lock`) ou un fichier temporaire (`.tmp_*` de
# l'ICD, `.fast_*_tmp_*` de FAST, `.lock-*`, `*.tmp` du cache de bandes). Un lien
# n'est jamais parcouru pour etre deplace, mais sa cible est INSPECTEE : un
# verrou vivant ou un `.tmp` dans la cible rend le lien occupe.
.MIGRATION_RE_TMP <- "^\\.(tmp_|fast_.*tmp_|lock-)|\\.tmp$"

.migration_occupe <- function(de) {
  cible <- de
  if (.migration_est_lien(de)) {
    cible <- normalizePath(de, mustWork = FALSE)
    if (!file.exists(cible)) return(FALSE)
  }
  if (!dir.exists(cible)) return(grepl(.MIGRATION_RE_TMP, basename(cible)))
  f <- list.files(cible, pattern = paste0(.MIGRATION_RE_TMP, "|^\\.lock$"),
                  all.files = TRUE, recursive = TRUE, full.names = TRUE)
  if (!length(f)) return(FALSE)
  for (x in f) {
    if (!identical(basename(x), ".lock")) return(TRUE)
    pid <- tryCatch(suppressWarnings(as.integer(readLines(x, n = 1L, warn = FALSE))),
                    error = function(e) NA_integer_)
    if (length(pid) == 1L && !is.na(pid) && .reconfort_pid_alive(pid)) return(TRUE)
  }
  FALSE
}

# --- Planification -----------------------------------------------------------

# Element de plan. `refus` (NULL ou une action : "lien", "inconnu") dit que
# l'element n'est pas deplace.
.migration_element <- function(de, vers, source, entier, label, refus = NULL,
                               detail = NA_character_, bandes = FALSE) {
  list(de = de, vers = vers, source = source, entier = entier, label = label,
       refus = refus, detail = detail, bandes = bandes)
}

# Empreinte d'un fichier ou d'un dossier : un vecteur nomme (chemin relatif) de
# "taille:md5" ; NULL si un fichier est illisible.
.migration_empreinte <- function(chemin) {
  if (dir.exists(chemin)) {
    f <- list.files(chemin, all.files = TRUE, recursive = TRUE, no.. = TRUE)
    base <- chemin
  } else {
    f <- basename(chemin); base <- dirname(chemin)
  }
  f <- sort(f)
  if (!length(f)) return(character(0))
  p <- file.path(base, f)
  md5 <- unname(tools::md5sum(p))
  if (anyNA(md5)) return(NULL)
  stats::setNames(paste0(file.size(p), ":", md5), f)
}

# Deux copies d'une scene de bandes sont-elles identiques (memes noms, tailles et
# empreintes md5) ?
.migration_memes_fichiers <- function(a, b) {
  ea <- .migration_empreinte(a); eb <- .migration_empreinte(b)
  !is.null(ea) && !is.null(eb) && identical(ea, eb)
}

# Plan de migration d'un dossier `chemin` : liste d'elements. `defaut` est la
# source des dossiers sans source lisible ; `lire_zone(zone_dir, zone_id)` rend la
# source lue d'une zone ou NA. `base_vers(source)` rend le dossier cible d'une
# source. Un dossier qui est un lien symbolique n'est jamais ouvert pour deplacer
# ses zones : renomme en entier si ses zones s'accordent, sinon refuse (`lien`).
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
    return(list(.migration_element(chemin, base_vers(src), src, TRUE, label)))
  }
  if (.migration_est_lien(chemin)) {
    return(list(.migration_element(
      chemin, NA_character_, defaut, TRUE, label, refus = "lien",
      detail = "symbolic link whose zones have different sources, not split")))
  }
  # Zones de sources differentes : chaque zone part dans le dossier de sa source ;
  # le reste du dossier suit la source par defaut.
  plan <- lapply(zones, function(z) {
    .migration_element(file.path(chemin, z), file.path(base_vers(src_zone[[z]]), z),
                       src_zone[[z]], FALSE, label)
  })
  reste <- setdiff(enfants, zones)
  c(plan, lapply(reste, function(e) {
    .migration_element(file.path(chemin, e), file.path(base_vers(defaut), e),
                       defaut, FALSE, label)
  }))
}

# Source d'un dossier de travail RECONFORT `run_z<id>_S2<annee>` : `run_meta.json`
# de son `final/` (une source absente de ce fichier veut dire THEIA, la voie par
# defaut d'avant), a defaut les sous-dossiers propres a chaque voie (`sen2cor/`,
# ou `s2_download/` / `S2_data/`), sinon NA (on ne sait pas).
.migration_source_run <- function(run_dir) {
  f <- .migration_plus_recent(Sys.glob(file.path(
    run_dir, "results", "iota2_results_classif_labels-*", "final", "run_meta.json")))
  if (!is.na(f)) {
    m <- .migration_lire_json(f)
    if (!is.null(m)) {
      s <- .migration_source_meta(m)
      return(if (is.na(s)) "theia" else s)
    }
  }
  if (dir.exists(file.path(run_dir, "sen2cor"))) return("sen2cor")
  if (any(dir.exists(file.path(run_dir, c("s2_download", "S2_data"))))) return("theia")
  NA_character_
}

# Plan du dossier `reconfort/` (cache du pipeline RECONFORT) : son contenu commun
# est reparti selon la source lue dans chaque run. Zones `zone_<id>` : source du
# dernier run de la zone ; dossiers de travail `run_z...` (au premier niveau ou
# sous `reconfort/`) : source de leur `run_meta.json` ; `sharkrf/` et `s2_bands*`
# (voie Sen2Cor seulement) : `reconfort_sen2cor` ; les bandes `s2_bands*` sont
# FUSIONNEES, scene par scene et sans ecraser, dans le cache commun
# `<L>/sentinel2_sen2cor` ; tout le reste, et un run dont on ne sait pas la
# source, reste en place (`action = "inconnu"`). Les runs d'un dossier `reconfort/`
# du cache du projet (`cache_dir = <projet>/cache`) vont dans
# `reconfort_<s>/reconfort/`, comme les nouveaux runs.
.migration_plan_reconfort <- function(rec, L, label = "reconfort") {
  enfants <- list.files(rec, all.files = TRUE, no.. = TRUE)
  rac <- c(rec, file.path(rec, "reconfort"))
  rel <- function(source, ...) file.path(s2_dossier_source(rec, source), ...)
  el <- list()
  ajouter <- function(de, source, ...) {
    el[[length(el) + 1L]] <<- if (is.na(source)) {
      .migration_element(de, NA_character_, NA_character_, FALSE, label,
                         refus = "inconnu", detail = "source unknown, left in place")
    } else {
      .migration_element(de, rel(source, ...), source, FALSE, label)
    }
  }
  est_dir <- function(e) dir.exists(file.path(rec, e))
  bandes <- FALSE   # contenu a ranger ailleurs que dans le dossier : pas de renommage entier
  for (e in enfants) {
    if (grepl("^zone_[0-9]+$", e) && est_dir(e)) {
      s <- .migration_source_reconfort(file.path(rec, e), sub("^zone_", "", e), rac)
      ajouter(file.path(rec, e), if (is.na(s)) "theia" else s, e)
    } else if (grepl("^run_z[0-9]+_S2[0-9]+$", e) && est_dir(e)) {
      bandes <- TRUE
      ajouter(file.path(rec, e), .migration_source_run(file.path(rec, e)),
              "reconfort", e)
    } else if (identical(e, "sharkrf")) {
      bandes <- TRUE
      ajouter(file.path(rec, e), "sen2cor", "reconfort", e)
    } else if (e %in% c("s2_bands", "s2_bands_sen2cor") && est_dir(e) &&
               !.migration_est_lien(file.path(rec, e))) {
      # Fusion dans le cache commun : une scene deja presente garde la version en
      # place, l'ancienne reste ici (action `conflit`).
      bandes <- TRUE
      for (n in list.files(file.path(rec, e), all.files = TRUE, no.. = TRUE)) {
        el[[length(el) + 1L]] <- .migration_element(
          file.path(rec, e, n), file.path(L, "sentinel2_sen2cor", n),
          "sen2cor", FALSE, label, bandes = TRUE)
      }
    } else if (identical(e, "reconfort") && est_dir(e) && !.migration_est_lien(file.path(rec, e))) {
      for (n in list.files(file.path(rec, e), all.files = TRUE, no.. = TRUE)) {
        d <- file.path(rec, e, n)
        if (grepl("^run_z[0-9]+_S2[0-9]+$", n) && dir.exists(d)) {
          ajouter(d, .migration_source_run(d), "reconfort", n)
        } else if (identical(n, "sharkrf")) {
          ajouter(d, "sen2cor", "reconfort", n)
        } else {
          ajouter(d, NA_character_)
        }
      }
    } else {
      ajouter(file.path(rec, e), NA_character_)
    }
  }
  sources <- unique(vapply(el, function(x) x$source, character(1)))
  # Une seule source pour tout le dossier, rien de special : on le renomme en entier.
  if (!length(el)) {
    return(list(.migration_element(rec, rel("theia"), "theia", TRUE, label)))
  }
  if (length(sources) == 1L && !is.na(sources) && !bandes &&
      !any(vapply(el, function(x) !is.null(x$refus), logical(1)))) {
    return(list(.migration_element(rec, s2_dossier_source(rec, sources), sources, TRUE, label)))
  }
  if (.migration_est_lien(rec)) {
    return(list(.migration_element(
      rec, NA_character_, NA_character_, TRUE, label, refus = "lien",
      detail = "symbolic link whose content is not uniform, not split")))
  }
  el
}

# --- Execution ---------------------------------------------------------------

# Renomme `de` en `vers` (cree le dossier parent). Un lien symbolique est renomme
# lui-meme, jamais sa cible. Aucune copie : un renommage qui echoue (autre systeme
# de fichiers) laisse tout en place.
.migration_deplacer <- function(de, vers) {
  dir.create(dirname(vers), recursive = TRUE, showWarnings = FALSE)
  isTRUE(suppressWarnings(file.rename(de, vers)))
}

# `vers` existe-t-il (lien casse compris) ?
.migration_existe <- function(vers) file.exists(vers) || .migration_est_lien(vers)

# Applique un element du plan. Jamais d'ecrasement, jamais de suppression, jamais
# de deplacement du contenu d'une cible de lien.
.migration_appliquer <- function(el) {
  de <- el$de; vers <- el$vers
  ligne <- function(action, detail = NA_character_, de_ = de, vers_ = vers) {
    .migration_ligne(el$label, de_, vers_, el$source, action, detail)
  }
  if (identical(el$refus, "lien") && .migration_occupe(de)) {
    return(ligne("occupe", "a live .lock or a .tmp file is present in the link target, left in place"))
  }
  if (!is.null(el$refus)) return(ligne(el$refus, el$detail))
  if (identical(normalizePath(de, mustWork = FALSE),
                normalizePath(vers, mustWork = FALSE))) {
    return(ligne("conforme"))
  }
  if (.migration_occupe(de)) {
    return(ligne("occupe", "a live .lock or a .tmp file is present, left in place"))
  }
  if (!.migration_existe(vers)) {
    ok <- .migration_deplacer(de, vers)
    return(if (ok) ligne("renomme") else ligne("echec", "rename failed"))
  }
  if (.migration_est_lien(de) || .migration_est_lien(vers)) {
    return(ligne("lien", "symbolic link and target exists, never merged"))
  }
  if (isTRUE(el$entier) && dir.exists(de) && dir.exists(vers)) {
    # Fusion enfant par enfant, sans collision seulement.
    out <- list()
    for (e in list.files(de, all.files = TRUE, no.. = TRUE)) {
      d1 <- file.path(de, e); v1 <- file.path(vers, e)
      out[[length(out) + 1L]] <- if (.migration_existe(v1)) {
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
  if (isTRUE(el$bandes) && .migration_memes_fichiers(de, vers)) {
    return(ligne("doublon",
                 "same files already in the common band cache, old copy kept in place"))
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
    ajouter(list(.migration_element(dossier("sentinel2"),
                                    s2_dossier_source(dossier("sentinel2"), "sen2cor"),
                                    "sen2cor", TRUE, "sentinel2")))
  }
  # FORDEAD, ICD, FAST, FAST continu, masque FAST de l'app : dossier nu (defaut Sen2Cor, ou `source_fast`
  # pour FAST) ou `_theia`.
  familles <- list(
    fordead = list(lire = function(d, z) .migration_source_fordead(d)),
    icd = list(lire = function(d, z) .migration_source_icd(d)),
    fast_raster = list(lire = function(d, z) {
      s <- .migration_source_fast_raster(d)
      if (is.na(s) && !is.null(source_fast)) source_fast else s
    }),
    fast = list(lire = function(d, z) source_fast %||% NA_character_),
    fast_alert_mask = list(lire = function(d, z) source_fast %||% NA_character_))
  for (nom in names(familles)) {
    for (suf in c("", "_theia")) {
      chemin <- dossier(paste0(nom, suf))
      if (!existe(chemin)) next
      defaut <- if (nzchar(suf)) "theia" else "sen2cor"
      if (!nzchar(suf) && nom %in% c("fast", "fast_raster", "fast_alert_mask")) {
        defaut <- source_fast %||% "sen2cor"
      }
      base_vers <- local({
        n <- nom
        function(s) s2_dossier_source(file.path(L, n), s)
      })
      ajouter(.migration_planifier(chemin, paste0(nom, suf), defaut,
                                   familles[[nom]]$lire, base_vers))
    }
  }
  # RECONFORT : `reconfort/` du dossier des couches et de la racine du cache.
  for (rec in unique(c(dossier("reconfort"), file.path(cache, "reconfort")))) {
    if (existe(rec)) ajouter(.migration_plan_reconfort(rec, L))
  }
  # `<cache>/zone_<id>` : copies RECONFORT d'avant `reconfort/` ; chaque zone part
  # sous `<cache>/reconfort_<source>/zone_<id>`.
  zc <- list.files(cache, pattern = "^zone_[0-9]+$")
  for (z in zc[dir.exists(file.path(cache, zc))]) {
    s <- .migration_source_reconfort(file.path(cache, z), sub("^zone_", "", z), cache)
    if (is.na(s)) s <- "theia"
    ajouter(list(.migration_element(file.path(cache, z),
                                    file.path(.reconfort_racine(cache, s), z),
                                    s, TRUE, "cache/zone")))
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
#' The per-source layout is **off by default** ([s2_dossiers_par_source()]): with
#' the option `nemeton.dossiers_par_source` off, the function refuses to act
#' (error of class `nemeton_s2_dossiers_desactives`) unless `force = TRUE`,
#' because the methods would not find the renamed folders.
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
#'   \item `fast_raster`, `fast`, `fast_alert_mask` (the FAST mask cache written
#'     by the application): the source is the `source_s2` tag of the COG
#'     when readable, else `source_fast`, else `sen2cor` (`theia` for a `_theia`
#'     folder).
#'   \item `reconfort` (in `<L>` and in the project `cache` folder): each
#'     `zone_<id>` takes the source of its latest run (`reconfort_run_<id>.json`
#'     witness or `run_meta.json`: `source_s2`, or `sen2cor` when `acquisition`
#'     is `"sen2cor"`); without a readable source it takes `theia` (the default
#'     route was THEIA). The shared content follows the run it belongs to: a
#'     working directory `run_z<id>_S2<year>` takes the source of its own
#'     `run_meta.json` (or of its `sen2cor/` / `s2_download/` sub-folder) and
#'     goes to `reconfort_<source>/reconfort/run_z...`, like the new runs;
#'     `sharkrf/` (Sen2Cor route only) goes to `reconfort_sen2cor/reconfort/`.
#'     The old RECONFORT band caches `s2_bands` and `s2_bands_sen2cor` are
#'     **merged**, scene by scene and without overwriting, into the common
#'     Sen2Cor band cache `<L>/sentinel2_sen2cor`: a scene already present
#'     there keeps its version, the old copy stays where it is and is reported
#'     (`action = "conflit"`, one line per scene), so nothing is lost. What
#'     cannot be placed is left in place and reported (`action = "inconnu"`).
#'   \item `<L>/../zone_<id>` (RECONFORT copies kept at the project cache root)
#'     move to `<L>/../reconfort_<source>/zone_<id>`.
#' }
#' When all the zones of a folder agree the whole folder is renamed. When they
#' differ, each zone goes to the folder of its own source. When the target
#' folder already exists the content is merged child by child if there is no
#' collision; a collision leaves the old entry in place and is reported
#' (`action = "conflit"`).
#'
#' Safety: a symbolic link is renamed itself, never its target and never merged
#' (`action = "lien"` when the target exists, or when a link would have to be
#' split by source); a folder holding a live `.lock` (PID alive), `.tmp_*` files
#' or `*.tmp` files (band cache being written) is skipped
#' (`action = "occupe"`); for a symbolic link the TARGET is inspected the same
#' way (and never moved); a rename that fails (another file system) leaves
#' everything in place (`action = "echec"`).
#'
#' The journal is also written to `<L>/.migration_source_s2.json`, **only when
#' no line is `"echec"`, `"conflit"`, `"occupe"` or `"lien"`**; otherwise the
#' next call resumes what is left. The `"inconnu"` lines (source that cannot be
#' read) and the `"doublon"` lines (old band copy identical to the common cache,
#' left in place) do NOT hold the marker back and are not resumed: they stay in place
#' until the caller moves them. Once the marker exists, a second call does
#' nothing and returns an empty journal (attribute `deja_fait` is `TRUE`), unless
#' `refaire = TRUE`.
#'
#' @param cache_layers_dir The project `cache/layers` folder.
#' @param source_fast `NULL`, `"sen2cor"` or `"theia"`: source of the FAST
#'   caches when it cannot be read from the files (the application knows which
#'   source it last used). Default `NULL` (`sen2cor`, the source FAST is
#'   calibrated on).
#' @param refaire Redo the migration even when the marker file exists.
#' @param force Run even when the per-source layout is off
#'   ([s2_dossiers_par_source()]). Default `FALSE`.
#' @return A `data.frame` journal with columns `dossier`, `de`, `vers`,
#'   `source`, `action` (`"renomme"`, `"fusionne"`, `"doublon"`, `"conflit"`, `"conforme"`,
#'   `"echec"`, `"lien"`, `"occupe"`, `"inconnu"`) and `detail`.
#' @seealso [s2_dossier_source()], [s2_dossiers_par_source()],
#'   [s2_disposition_projet()]
#' @export
#' @examples
#' d <- file.path(tempdir(), "cache", "layers")
#' dir.create(file.path(d, "sentinel2"), recursive = TRUE)
#' s2_migrer_dossiers_source(d, force = TRUE)[, c("dossier", "vers", "action")]
s2_migrer_dossiers_source <- function(cache_layers_dir, source_fast = NULL,
                                      refaire = FALSE, force = FALSE) {
  if (!.s2_dossiers_actifs() && !isTRUE(force)) {
    cli::cli_abort(
      c("The per-source folder layout is off.",
        i = "Switch it on with {.code s2_dossiers_par_source(TRUE)} (option {.code nemeton.dossiers_par_source}), or pass {.code force = TRUE}."),
      class = "nemeton_s2_dossiers_desactives")
  }
  if (!is.character(cache_layers_dir) || length(cache_layers_dir) != 1L ||
      is.na(cache_layers_dir) || !dir.exists(cache_layers_dir)) {
    cli::cli_abort("{.arg cache_layers_dir} must be an existing folder.")
  }
  source_fast <- .s2_source_valider(source_fast)
  L <- .s2_sans_barre(cache_layers_dir)
  marqueur <- file.path(L, .MIGRATION_MARQUEUR)
  # Projet deja migre par methode (mission 188) : jamais retravaille, meme avec
  # `refaire = TRUE` (il classerait `reconfort/<s>` en `inconnu`).
  if (file.exists(file.path(L, .MIGRATION_MARQUEUR_METHODE)) ||
      (file.exists(marqueur) && !isTRUE(refaire))) {
    out <- .migration_journal_vide()
    attr(out, "deja_fait") <- TRUE
    return(out)
  }
  plan <- .migration_plan_complet(L, source_fast)
  lignes <- lapply(plan, .migration_appliquer)
  journal <- if (length(lignes)) do.call(rbind, lignes) else .migration_journal_vide()
  rownames(journal) <- NULL
  if (!any(journal$action %in% c("echec", "conflit", "occupe", "lien"))) {
    entree <- list(
      fait_le = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
      journal = lapply(seq_len(nrow(journal)), function(i) as.list(journal[i, ])))
    writeLines(jsonlite::toJSON(entree, auto_unbox = TRUE, null = "null",
                                na = "null", pretty = TRUE), marqueur)
  }
  attr(journal, "deja_fait") <- FALSE
  journal
}

#' Tell which folder layout a project uses
#'
#' Single rule for "is this project already in the per-source layout?", shared by
#' the application and `nemetonmcp`. A project is in the per-source layout when
#' the marker file `.migration_source_s2.json`, written by
#' [s2_migrer_dossiers_source()] once the migration is complete, exists in its
#' `cache/layers` folder. Nothing else is looked at (no suffixed folder, no
#' option).
#'
#' @param cache_layers_dir The project `cache/layers` folder.
#' @return `"par_source"` when the marker exists, `"ancienne"` otherwise.
#' @seealso [s2_migrer_dossiers_source()], [s2_dossiers_par_source()]
#' @export
#' @examples
#' d <- file.path(tempdir(), "cache", "layers")
#' dir.create(d, recursive = TRUE, showWarnings = FALSE)
#' s2_disposition_projet(d)
s2_disposition_projet <- function(cache_layers_dir) {
  if (!is.character(cache_layers_dir) || length(cache_layers_dir) != 1L ||
      is.na(cache_layers_dir)) {
    cli::cli_abort("{.arg cache_layers_dir} must be a single path.")
  }
  L <- .s2_sans_barre(cache_layers_dir)
  if (file.exists(file.path(L, .MIGRATION_MARQUEUR))) "par_source" else "ancienne"
}

# --- Disposition par methode (mission 188) -------------------------------------

.MIGRATION_JOURNAL_METHODE <- ".migration_methode_journal.json"

# Plan : chaque dossier a plat `<methode>_<source>` de `<L>` (et le
# `reconfort_<source>` du dossier `cache` du projet) vers `<methode>/<source>`.
# Les noms sont comparés exactement ; bandes `sentinel2_*`, `fast_sampling` et
# marqueurs ne sont jamais touchés.
.migration_plan_methode <- function(L) {
  plan <- list()
  rx <- "^(fast_alert_mask|fast_alert|fast_raster|fast|fordead|icd|reconfort)_(sen2cor|theia)$"
  ajouter <- function(racine, nom, seulement = NULL) {
    m <- regmatches(nom, regexec(rx, nom))[[1]]
    if (length(m) != 3L || (!is.null(seulement) && !identical(m[[2]], seulement))) return()
    info <- .S2_METHODE_NOMS[[m[[2]]]]
    vers <- file.path(racine, info[[1]],
                      if (is.na(info[[2]])) m[[3]] else paste0(info[[2]], "_", m[[3]]))
    plan[[length(plan) + 1L]] <<- .migration_element(
      file.path(racine, nom), vers, m[[3]], TRUE, nom)
  }
  for (nom in list.files(L, all.files = TRUE, no.. = TRUE)) {
    de <- file.path(L, nom)
    if (dir.exists(de) || .migration_est_lien(de)) ajouter(L, nom)
  }
  cache <- dirname(L)
  for (nom in list.files(cache, pattern = "^reconfort_(sen2cor|theia)$")) {
    if (dir.exists(file.path(cache, nom))) ajouter(cache, nom, "reconfort")
  }
  c(plan, .migration_plan_anciens(L))
}

# Anciens dossiers SANS suffixe (d'avant la mission 108, source inconnue : on n'en
# devine aucune) : `fast_alert`, `fast_alert_mask`, `fast_raster` vont dans
# `fast/alert`, `fast/alert_mask`, `fast/raster` ; le contenu ancien de `fast`
# (`zone_<id>`...) va dans `fast/mask`, celui de `fordead` et `icd` dans
# `<methode>/ancien`. `fast`, `fordead`, `icd` sont aussi les racines du nouveau
# rangement : seuls leurs enfants qui n'appartiennent pas au nouveau rangement
# sont deplaces, un a un (une collision donne `conflit`). `reconfort/` reste la
# racine commune, hors sujet.
.migration_plan_anciens <- function(L) {
  plan <- list()
  for (nom in c("fast_alert_mask", "fast_alert", "fast_raster")) {
    d <- file.path(L, nom)
    if (dir.exists(d) || .migration_est_lien(d)) {
      plan[[length(plan) + 1L]] <- .migration_element(
        d, file.path(L, "fast", sub("^fast_", "", nom)), NA_character_, TRUE, nom)
    }
  }
  racines <- list(
    fast = list(sous = "mask",
                nouveau = "^(alert|alert_mask|mask|raster)(_(sen2cor|theia))?$"),
    fordead = list(sous = "ancien", nouveau = "^(sen2cor|theia|ancien)$"),
    icd = list(sous = "ancien", nouveau = "^(sen2cor|theia|ancien)$"))
  for (m in names(racines)) {
    x <- file.path(L, m)
    if (!dir.exists(x)) next
    vieux <- list.files(x, all.files = TRUE, no.. = TRUE)
    vieux <- vieux[!grepl(racines[[m]]$nouveau, vieux)]
    if (!length(vieux)) next
    if (.migration_est_lien(x)) {
      plan[[length(plan) + 1L]] <- .migration_element(
        x, NA_character_, NA_character_, TRUE, m, refus = "lien",
        detail = "symbolic link holding old content, not split")
      next
    }
    for (e in vieux) {
      plan[[length(plan) + 1L]] <- .migration_element(
        file.path(x, e), file.path(x, racines[[m]]$sous, e), NA_character_, FALSE,
        paste0(m, " (ancien)"))
    }
  }
  plan
}


# Lien symbolique d'un dossier a deplacer d'un niveau : un lien RELATIF serait
# casse par la descente (`fordead_theia -> ailleurs` deviendrait
# `fordead/theia -> ailleurs`). Sa cible est resolue depuis l'ancien emplacement et
# verifiee existante ; le nouveau lien est cree en ABSOLU, puis l'ancien retire
# (le lien seulement, jamais la cible). Cible introuvable : action `lien`, rien
# n'est retire (le marqueur n'est donc pas pose). Succes : action `renomme` (une
# action `lien` bloquerait le marqueur a jamais), detail `link recreated ...`
# avec la cible absolue. Un verrou vivant dans la cible : `occupe`.
.migration_lien_methode <- function(el) {
  de <- el$de; vers <- el$vers
  ligne <- function(action, detail = NA_character_) {
    .migration_ligne(el$label, de, vers, el$source, action, detail)
  }
  cible <- Sys.readlink(de)
  est_abs <- startsWith(cible, "/") || grepl("^[A-Za-z]:", cible)
  absolue <- if (est_abs) cible else file.path(dirname(de), cible)
  if (!file.exists(absolue)) {
    return(ligne("lien", sprintf("link target not found: %s, left in place", absolue)))
  }
  absolue <- normalizePath(absolue, mustWork = TRUE)
  if (.migration_occupe(de)) {
    return(ligne("occupe", "a live .lock or a .tmp file is present in the link target, left in place"))
  }
  if (.migration_existe(vers)) {
    return(ligne("lien", "symbolic link and target exists, never merged"))
  }
  dir.create(dirname(vers), recursive = TRUE, showWarnings = FALSE)
  if (!isTRUE(suppressWarnings(file.symlink(absolue, vers)))) {
    return(ligne("echec", "link creation failed, left in place"))
  }
  if (!file.remove(de)) {
    unlink(vers)
    return(ligne("echec", "old link could not be removed, left in place"))
  }
  ligne("renomme", sprintf("link recreated as absolute, target %s", absolue))
}

# Ajoute une ligne au journal reprenable (JSON Lines).
.migration_journal_ecrire <- function(f, ...) {
  cat(jsonlite::toJSON(list(...), auto_unbox = TRUE, null = "null", na = "null"),
      "\n", file = f, sep = "", append = TRUE)
}

# Lignes « debut » sans « fin » : un deplacement interrompu. Rend celles dont
# `de` a disparu et `vers` est present (le renommage a eu lieu avant la coupure).
.migration_journal_repris <- function(f) {
  if (!file.exists(f)) return(.migration_journal_vide())
  l <- readLines(f, warn = FALSE)
  l <- l[nzchar(l)]
  e <- lapply(l, function(x) tryCatch(jsonlite::fromJSON(x), error = function(err) NULL))
  e <- e[!vapply(e, is.null, logical(1))]
  fin <- vapply(e, function(x) if (identical(x$etape, "fin")) x$de else NA_character_,
                character(1))
  out <- .migration_journal_vide()
  for (x in e) {
    if (!identical(x$etape, "debut") || x$de %in% fin) next
    if (!.migration_existe(x$de) && .migration_existe(x$vers)) {
      out <- rbind(out, .migration_ligne(x$dossier, x$de, x$vers, x$source,
                                         "renomme", "resumed after an interruption"))
      # Rapproche : ligne « fin » pour qu'elle ne soit pas signalee une seconde fois.
      .migration_journal_ecrire(f, etape = "fin", dossier = x$dossier, de = x$de,
                                vers = x$vers, action = "renomme,repris")
    }
  }
  out
}

#' Migrate the health-monitoring folders to the per-method layout
#'
#' Moves, **without copying and without recomputing anything**, the flat folders
#' of `cache/layers` into one folder per method (mission 188, see
#' [s2_dossier_methode()]): `fast_alert_<s>` and `fast_alert_mask_<s>` go to
#' `fast/alert_<s>` and `fast/alert_mask_<s>`, the core defaults `fast_<s>` and
#' `fast_raster_<s>` to `fast/mask_<s>` and `fast/raster_<s>`, `fordead_<s>` to
#' `fordead/<s>`, `icd_<s>` to `icd/<s>` and `reconfort_<s>` (also the one of the
#' project `cache` folder) to `reconfort/<s>`. `<L>/reconfort` stays the home of
#' the files shared by both sources. The raw band caches `sentinel2_<s>`,
#' `fast_sampling` and the markers are never touched.
#'
#' Old folders **without a suffix** (from before mission 108, source unknown) are
#' moved too, without guessing any source: `fast_alert` to `fast/alert`,
#' `fast_alert_mask` to `fast/alert_mask`, `fast_raster` to `fast/raster`, the old
#' content of `fast` to `fast/mask`, and the old content of `fordead` and `icd` to
#' `fordead/ancien` and `icd/ancien` (`fast`, `fordead`, `icd` are also the method
#' roots, so only the children outside the new layout move, one by one; a
#' collision is a `"conflit"`). The readers find them at the new place, and at the
#' old one as long as it exists. `reconfort/` is not concerned.
#'
#' Rules: a move is a `file.rename`; a failure (another file system) leaves
#' everything in place (`action = "echec"`). When the target exists the content
#' is merged child by child; a collision keeps the old entry in place
#' (`"conflit"`), nothing is overwritten. A folder emptied by a merge is removed
#' (only when empty). A symbolic link is never moved as is, because a relative
#' target would break one level deeper: its target is resolved from the old
#' location and checked, the new link is created with the ABSOLUTE target (logged
#' `"renomme"`, the detail gives the target), then the old link is removed (never
#' the target). A missing target, or an existing target folder, gives
#' `"lien"`: nothing is removed and the marker is not written. A live `.lock` or a
#' `.tmp` file leaves the folder in place (`"occupe"`).
#'
#' The journal `<L>/.migration_methode_journal.json` (JSON Lines) gets a line
#' before and after each move, so an interrupted run resumes: the plan is
#' recomputed from the disk and a move already done is reported as resumed. The
#' marker `<L>/.migration_methode.json` is written **only when no line is
#' `"echec"`, `"conflit"`, `"occupe"` or `"lien"`**. Until it exists the core
#' keeps its previous layout (readers find the old folders as long as they
#' exist). Once it exists the migration of mission 108
#' ([s2_migrer_dossiers_source()]) never reworks the project.
#'
#' @param cache_layers_dir The project `cache/layers` folder.
#' @param refaire Redo even when the marker exists.
#' @param force Run even when the per-source layout is off
#'   ([s2_dossiers_par_source()]).
#' @return A `data.frame` with the columns of [s2_migrer_dossiers_source()]
#'   and the attribute `deja_fait`.
#' @seealso [s2_dossier_methode()], [s2_disposition_methode()]
#' @export
#' @examples
#' d <- file.path(tempdir(), "cache", "layers")
#' dir.create(d, recursive = TRUE, showWarnings = FALSE)
#' file.create(file.path(d, ".migration_source_s2.json"))
#' s2_migrer_dossiers_methode(d, force = TRUE)
s2_migrer_dossiers_methode <- function(cache_layers_dir, refaire = FALSE,
                                       force = FALSE) {
  if (!.s2_dossiers_actifs() && !isTRUE(force)) {
    cli::cli_abort(
      c("The per-source folder layout is off.",
        i = "Switch it on with {.code s2_dossiers_par_source(TRUE)}, or pass {.code force = TRUE}."),
      class = "nemeton_s2_dossiers_desactives")
  }
  if (!is.character(cache_layers_dir) || length(cache_layers_dir) != 1L ||
      is.na(cache_layers_dir) || !dir.exists(cache_layers_dir)) {
    cli::cli_abort("{.arg cache_layers_dir} must be an existing folder.")
  }
  L <- .s2_sans_barre(cache_layers_dir)
  if (!file.exists(file.path(L, .MIGRATION_MARQUEUR))) {
    cli::cli_abort(
      c("The per-source migration of mission 108 has not been done.",
        i = "Run {.fn s2_migrer_dossiers_source} first."),
      class = "nemeton_s2_migration_source_requise")
  }
  marqueur <- file.path(L, .MIGRATION_MARQUEUR_METHODE)
  if (file.exists(marqueur) && !isTRUE(refaire)) {
    out <- .migration_journal_vide()
    attr(out, "deja_fait") <- TRUE
    return(out)
  }
  fj <- file.path(L, .MIGRATION_JOURNAL_METHODE)
  repris <- .migration_journal_repris(fj)
  lignes <- list(repris)
  for (el in .migration_plan_methode(L)) {
    .migration_journal_ecrire(fj, etape = "debut", dossier = el$label, de = el$de,
                              vers = el$vers, source = el$source)
    r <- if (.migration_est_lien(el$de)) .migration_lien_methode(el) else .migration_appliquer(el)
    # Ancien dossier vide apres une fusion : retire (jamais un dossier non vide).
    if (dir.exists(el$de) && !.migration_est_lien(el$de) &&
        !length(list.files(el$de, all.files = TRUE, no.. = TRUE)) &&
        any(r$action %in% c("fusionne", "conforme"))) {
      file.remove(el$de)   # `file.remove` ne retire qu'un dossier VIDE
    }
    .migration_journal_ecrire(fj, etape = "fin", dossier = el$label, de = el$de,
                              vers = el$vers, action = paste(r$action, collapse = ","))
    lignes[[length(lignes) + 1L]] <- r
  }
  journal <- do.call(rbind, lignes)
  rownames(journal) <- NULL
  if (!any(journal$action %in% c("echec", "conflit", "occupe", "lien"))) {
    entree <- list(fait_le = format(Sys.time(), "%Y-%m-%dT%H:%M:%S%z"),
                   journal = .MIGRATION_JOURNAL_METHODE)
    writeLines(jsonlite::toJSON(entree, auto_unbox = TRUE, pretty = TRUE), marqueur)
  }
  attr(journal, "deja_fait") <- FALSE
  journal
}

#' Tell whether a project uses the per-method folder layout
#'
#' Extends [s2_disposition_projet()]: `"par_methode"` when the marker
#' `.migration_methode.json` written by [s2_migrer_dossiers_methode()] exists in
#' `cache/layers`, otherwise the value of [s2_disposition_projet()]
#' (`"par_source"` or `"ancienne"`). [s2_disposition_projet()] itself is
#' unchanged.
#'
#' @param cache_layers_dir The project `cache/layers` folder.
#' @return `"par_methode"`, `"par_source"` or `"ancienne"`.
#' @seealso [s2_migrer_dossiers_methode()], [s2_disposition_projet()]
#' @export
#' @examples
#' d <- file.path(tempdir(), "cache", "layers")
#' dir.create(d, recursive = TRUE, showWarnings = FALSE)
#' s2_disposition_methode(d)
s2_disposition_methode <- function(cache_layers_dir) {
  if (!is.character(cache_layers_dir) || length(cache_layers_dir) != 1L ||
      is.na(cache_layers_dir)) {
    cli::cli_abort("{.arg cache_layers_dir} must be a single path.")
  }
  L <- .s2_sans_barre(cache_layers_dir)
  if (file.exists(file.path(L, .MIGRATION_MARQUEUR_METHODE))) return("par_methode")
  s2_disposition_projet(L)
}
