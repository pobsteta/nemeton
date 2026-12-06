#' RECONFORT layer manifest: describe a run's displayable outputs (L6)
#'
#' @description
#' Translates the result of [run_reconfort_dieback()] into a flat
#' `data.frame` describing the map layers a RECONFORT run exposes — the
#' continuous dieback **score**, the per-pixel **classification**, the
#' **probability** map, and the **alert** centroids — together with the
#' rendering hints a viewer needs (palette, direction, value domain,
#' default visibility and opacity).
#'
#' The semantics of a RECONFORT output (what a layer *is*, how its values
#' are scaled, which way the palette runs) are business knowledge and
#' therefore live in the `nemeton` core. A presentation layer
#' (e.g. `nemetonshiny`) consumes this manifest verbatim to build its
#' layer toggles and opacity control, without hard-coding any RECONFORT
#' semantics of its own (ADR-009, CLAUDE.md strict rules §1-3).
#'
#' Only **available** layers are returned: a raster whose path is `NA`
#' (the masked variants only exist once masking ran) is skipped, and the
#' alert row appears only when the run produced at least one alert. For
#' the classification and probability layers the masked variant is
#' preferred and the raw one is used as a fallback.
#'
#' Value domains are *nominal* by default (score `1..100`, probability
#' `0..1000`). Pass `include_range = TRUE` to replace them with the actual
#' min/max of the displayed band, computed by \pkg{terra} even when the
#' GeoTIFF stores no statistics (the IOTA² case; best-effort: a read
#' failure or an all-NA raster keeps the nominal domain).
#'
#' The IOTA² probability map has **one band per class** in the order of
#' [`RECONFORT_CLASSES`] (healthy, dieback[, severe]), on a `0..1000`
#' scale. Since v0.199.0 the `probability` row describes **P(atteinte)**,
#' the probability that the pixel is affected: the sum of bands `2..n`
#' (dieback + severe; dieback alone for pine), `0..1000`, high = bad. It
#' is derived once into a single-band `p_atteinte_<source>.tif` next to
#' the source (rebuilt when the source is newer) and `path` points to it.
#' A probability map clamped at 255 (runs made before the iota2 #12
#' repair, see `inst/python/reconfort/repair_iota2_env.sh`) is reported
#' once per session: its continuous score is compressed too, the run must
#' be re-run.
#'
#' @param result The list returned by [run_reconfort_dieback()]. Only
#'   `result$rasters` (a named list of output paths, see
#'   [run_reconfort_dieback()]) and, optionally, `result$alerts_sf` /
#'   `result$n_alerts` are read.
#' @param include_range If `TRUE`, override the nominal `vmin`/`vmax` of
#'   the continuous rasters with the actual min/max of their displayed
#'   band (`terra::minmax(compute = TRUE)`). Default `FALSE` (nominal
#'   domains).
#'
#' @return A `data.frame` with one row per available layer and the
#'   columns:
#'   \describe{
#'     \item{id}{Stable layer key (`"score"`, `"classification"`,
#'       `"probability"`, `"alerts"`).}
#'     \item{label_key}{i18n key (NMT convention) for the display label,
#'       resolved by the viewer.}
#'     \item{type}{`"raster"` or `"vector"`.}
#'     \item{role}{Semantic role, equal to `id` here but kept distinct so
#'       future variants (e.g. masked vs raw) can share a role.}
#'     \item{path}{Raster file path, or `NA` for the vector layer.}
#'     \item{categorical}{`TRUE` for the classification raster, `FALSE`
#'       for the continuous rasters, `NA` for the vector.}
#'     \item{palette}{Suggested palette name for continuous rasters
#'       (`"RdYlGn"`, `"viridis"`), `NA` where the viewer should use the
#'       discrete [`RECONFORT_CLASSES`] colours or its own marker style.}
#'     \item{reverse}{Whether the palette runs high-to-low (the score is
#'       reversed so high = severe = red).}
#'     \item{vmin, vmax}{Value domain for the colour scale (`NA` for the
#'       categorical and vector layers).}
#'     \item{default_visible}{Whether the viewer should show the layer on
#'       first render (score and alerts on; the rest off).}
#'     \item{default_opacity}{Suggested initial opacity in `0..1`.}
#'     \item{n_features}{Alert feature count for the vector layer,
#'       `NA` for rasters.}
#'   }
#'   When the run produced no displayable output the data.frame has zero
#'   rows (the columns and their types are still present).
#'
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @seealso [run_reconfort_dieback()], [RECONFORT_CLASSES]
#' @export
reconfort_layer_manifest <- function(result, include_range = FALSE) {
  if (!is.list(result) || is.null(result$rasters) ||
      !is.list(result$rasters)) {
    cli::cli_abort(c(
      "{.arg result} must be the list returned by {.fn run_reconfort_dieback}.",
      i = "Expected a {.cls list} with a {.field rasters} element."
    ))
  }
  rasters <- result$rasters

  # Prefer the masked variant, fall back to the raw one, else NA.
  pick <- function(masked, raw) {
    if (!is.null(masked) && length(masked) && !is.na(masked)) return(masked)
    if (!is.null(raw) && length(raw) && !is.na(raw)) return(raw)
    NA_character_
  }

  .reconfort_build_manifest(
    paths = list(
      score          = pick(rasters$continuous_score, NULL),
      classification = pick(rasters$classif_masked, rasters$classif),
      probability    = pick(rasters$probability_masked, rasters$probability)),
    n_alerts      = .reconfort_alert_count(result),
    include_range = include_range)
}


# Static per-layer display descriptors (palette, sens, domain, default
# visibility/opacity). Shared by reconfort_layer_manifest() (in-memory)
# and reconfort_cache_manifest() (from cache) so the two emit the *exact*
# same schema and rendering hints.
.RECONFORT_LAYER_DESCRIPTORS <- list(
  list(id = "score", label_key = "reconfort_couche_score", role = "score",
       categorical = FALSE, palette = "RdYlGn", reverse = TRUE,
       vmin = 1, vmax = 100, default_visible = TRUE, default_opacity = 0.8),
  list(id = "classification", label_key = "reconfort_couche_classes",
       role = "classification", categorical = TRUE, palette = NA_character_,
       reverse = FALSE, vmin = NA_real_, vmax = NA_real_,
       default_visible = FALSE, default_opacity = 0.8),
  # v0.199.0 — P(atteinte) = P(dépérissant) + P(très dépérissant), 0..1000,
  # dérivée par .reconfort_proba_atteinte() : « haut = mauvais ».
  list(id = "probability", label_key = "reconfort_couche_proba",
       role = "probability", categorical = FALSE, palette = "viridis",
       reverse = FALSE, vmin = 0, vmax = 1000, default_visible = FALSE,
       default_opacity = 0.8)
)


# Empty manifest with the canonical columns + types.
.reconfort_empty_manifest <- function() {
  data.frame(
    id = character(), label_key = character(), type = character(),
    role = character(), path = character(), categorical = logical(),
    palette = character(), reverse = logical(), vmin = numeric(),
    vmax = numeric(), default_visible = logical(),
    default_opacity = numeric(), n_features = integer(),
    stringsAsFactors = FALSE)
}


# Build the manifest data.frame from resolved raster `paths` (named list
# with `score` / `classification` / `probability`, NA when absent) plus an
# optional alert count. The single source of truth for the manifest shape.
.reconfort_build_manifest <- function(paths, n_alerts = 0L,
                                      include_range = FALSE) {
  rows <- list()
  for (d in .RECONFORT_LAYER_DESCRIPTORS) {
    p <- paths[[d$id]]
    if (is.null(p) || is.na(p) || !nzchar(p)) next
    vmin <- d$vmin; vmax <- d$vmax
    # v0.199.0 — la couche `probability` affiche P(atteinte) = somme des
    # bandes 2..n (dépérissant + très dépérissant), dérivée une fois de la
    # carte multibande iota2 (une bande par classe, échelle 0..1000).
    if (identical(d$id, "probability")) p <- .reconfort_proba_atteinte(p)
    if (include_range && !d$categorical) {
      rng <- .reconfort_raster_range(p)
      if (!is.null(rng)) { vmin <- rng[1L]; vmax <- rng[2L] }
    }
    rows[[length(rows) + 1L]] <- data.frame(
      id = d$id, label_key = d$label_key, type = "raster", role = d$role,
      path = p, categorical = d$categorical, palette = d$palette,
      reverse = d$reverse, vmin = vmin, vmax = vmax,
      default_visible = d$default_visible,
      default_opacity = d$default_opacity, n_features = NA_integer_,
      stringsAsFactors = FALSE)
  }

  # Alert vector layer — present only when there are alerts. Its geometry
  # lives in the `alert` table / `result$alerts_sf`, not on a raster path.
  if (is.numeric(n_alerts) && length(n_alerts) == 1L && !is.na(n_alerts) &&
      n_alerts > 0L) {
    rows[[length(rows) + 1L]] <- data.frame(
      id = "alerts", label_key = "reconfort_couche_alertes",
      type = "vector", role = "alerts", path = NA_character_,
      categorical = NA, palette = NA_character_, reverse = FALSE,
      vmin = NA_real_, vmax = NA_real_, default_visible = TRUE,
      default_opacity = 0.9, n_features = as.integer(n_alerts),
      stringsAsFactors = FALSE)
  }

  if (!length(rows)) return(.reconfort_empty_manifest())
  do.call(rbind, rows)
}


# v0.199.0 — plage réelle [min, max] de la PREMIÈRE bande d'un raster, NULL
# si indisponible. Les GeoTIFF iota2 ne stockent pas de statistiques : sans
# `compute = TRUE`, terra::minmax() émet un avis et rend NaN, et la plage
# nominale du descripteur n'était jamais remplacée (brief app 2026-09-23).
# Une seule bande : c'est celle que l'app affiche (`r[[1L]]`).
.reconfort_raster_range <- function(path) {
  tryCatch({
    r  <- terra::rast(path)[[1L]]
    mm <- terra::minmax(r, compute = TRUE)
    if (all(is.finite(mm))) c(mm[1L], mm[2L]) else NULL
  }, error = function(e) NULL)
}


# v0.199.0 — carte P(atteinte) dérivée de la carte de probabilité iota2.
#
# `Final_Proba_map_masked*.tif` / `ProbabilityMap_seed_0.tif` porte une bande
# par classe RECONFORT dans l'ordre de `RECONFORT_CLASSES` (1-sain,
# 2-deperissant[, 3-tres-deperissant]), échelle 0..1000 (OTB/Shark), 0 =
# no-data. La couche d'affichage `probability` est la probabilité que le
# pixel soit atteint : somme des bandes 2..n (P2 + P3 ; P2 seule pour le pin),
# 0..1000, « haut = mauvais » comme le score. Écrite une fois à côté de la
# source (`p_atteinte_<nom>.tif`, recalculée si la source est plus récente),
# ou sous tempdir() si le répertoire n'est pas inscriptible. Un raster à une
# seule bande est rendu tel quel. En cas d'échec : la source, inchangée.
.reconfort_proba_atteinte <- function(path) {
  tryCatch({
    r <- terra::rast(path)
    if (terra::nlyr(r) < 2L) return(path)
    .reconfort_warn_if_saturated(r, path)
    # Préfixe (pas suffixe) : `Final_Proba_map_masked*.tif` et
    # `reconfort_*_<run>.tif` ne doivent pas re-sélectionner le dérivé.
    out <- file.path(dirname(path), paste0("p_atteinte_", basename(path)))
    if (file.exists(out) &&
        file.info(out)$mtime >= file.info(path)$mtime) {
      return(out)
    }
    if (file.access(dirname(out), 2L) != 0L) {
      out <- file.path(tempdir(), basename(out))
      if (file.exists(out) &&
          file.info(out)$mtime >= file.info(path)$mtime) return(out)
    }
    # NoData = 0 sur chaque bande : une probabilité nulle est lue NA. Le
    # pixel est valide dès qu'une bande l'est ; ses NA valent alors 0.
    valid <- !is.na(max(r, na.rm = TRUE))
    att <- sum(terra::subst(r[[2:terra::nlyr(r)]], NA, 0))
    att <- terra::mask(att, valid, maskvalues = FALSE)
    names(att) <- "p_atteinte"
    tmp <- tempfile(".reconfort_atteinte_", tmpdir = dirname(out),
                    fileext = ".tif")
    terra::writeRaster(att, tmp, datatype = "INT2S", NAflag = -1,
                       gdal = c("COMPRESS=DEFLATE", "TILED=YES"))
    if (!file.rename(tmp, out)) { unlink(tmp); return(path) }
    out
  }, error = function(e) path)
}


# v0.199.0 — détecte une carte de probabilité écrêtée à 255 (défaut #12
# d'iota2 : `probamap` écrit en uint8, cf. repair_iota2_env.sh). Sur une
# carte saine (0..1000, somme des classes ~1000 par pixel), la classe
# dominante dépasse largement 255 ; écrêtée, AUCUNE bande ne dépasse 255 et
# plusieurs l'atteignent. Signale une fois par fichier et par session : le
# score continu du même run est faux (compressé vers ~24..58) et le run est
# à relancer après réparation de l'environnement.
.reconfort_warn_if_saturated <- function(r, path) {
  mx <- tryCatch(terra::minmax(r, compute = TRUE)[2L, ],
                 error = function(e) NULL)
  if (is.null(mx) || !all(is.finite(mx))) return(invisible(FALSE))
  sat <- all(mx <= 255) && any(mx == 255)
  if (sat) {
    rlang::inform(
      cli::format_inline(paste0(
        "RECONFORT probability map clamped at 255 ({.path {basename(path)}}): ",
        "the run predates the iota2 #12 repair, its continuous score is ",
        "compressed. Run {.file repair_iota2_env.sh} then re-run RECONFORT.")),
      .frequency = "once",
      .frequency_id = paste0("reconfort_proba_saturated:", path))
  }
  invisible(sat)
}


# Resolve a RECONFORT run id from the cache zone dir: the supplied
# `run_id`, else the most recent inferred from the `reconfort_mask_<id>.tif`
# files and `run_<id>/` bundle dirs (timestamp ids sort chronologically).
.reconfort_resolve_cache_run <- function(zdir, run_id = NULL) {
  if (!is.null(run_id) && length(run_id) == 1L && !is.na(run_id) &&
      nzchar(run_id)) {
    return(as.character(run_id))
  }
  masks <- list.files(zdir, pattern = "^reconfort_mask_.+\\.tif$")
  ids <- sub("^reconfort_mask_(.+)\\.tif$", "\\1", masks)
  subdirs <- list.dirs(zdir, recursive = FALSE, full.names = FALSE)
  ids <- c(ids, sub("^run_", "", subdirs[grepl("^run_", subdirs)]))
  ids <- unique(ids[nzchar(ids)])
  if (!length(ids)) return(NULL)
  sort(ids)[length(ids)]
}


# Racine des sorties RECONFORT d'une source (mission 108) : `reconfort_<source>`,
# frere de `cache_dir` quand celui-ci s'appelle deja `reconfort` (cas de l'app :
# `<projet>/cache/layers/reconfort`), sinon `<cache_dir>/reconfort_<source>`.
# Idempotente : un `cache_dir` deja nomme `reconfort_<source>` rend la racine de
# la source demandee, sans imbriquer un deuxieme `reconfort`.
.reconfort_racine <- function(cache_dir, source) {
  base <- .s2_sans_barre(cache_dir)
  sans <- .s2_sans_suffixe(base)
  # Le suffixe n'est retire que si le nom sans suffixe est `reconfort` : un
  # dossier `projet_theia` n'est pas une racine RECONFORT.
  if (identical(.s2_nom(sans), "reconfort")) {
    base <- sans
  } else {
    base <- file.path(base, "reconfort")
  }
  .s2_chemin_methode(s2_dossier_source(base, source))
}

# Le cache RECONFORT existe-t-il ? Interrupteur eteint : `cache_dir` lui-meme.
# Allume : `cache_dir`, ou l'un des dossiers `reconfort_<source>` (apres une
# migration uniforme, ou pour un run lance interrupteur allume, `cache_dir`
# d'origine n'existe plus).
.reconfort_cache_present <- function(cache_dir, source_s2 = NULL) {
  if (is.null(cache_dir) || length(cache_dir) != 1L || is.na(cache_dir) ||
      !nzchar(cache_dir)) return(FALSE)
  if (dir.exists(cache_dir)) return(TRUE)
  .s2_dossiers_actifs() &&
    any(dir.exists(.reconfort_dossiers_source(cache_dir, source_s2)))
}

# Source lue dans le chemin d'un fichier ou dossier range sous `reconfort_<source>`
# (barres obliques inverses comprises), ou NA.
.reconfort_source_du_chemin <- function(path) {
  p <- gsub("\\\\", "/", path)
  # Premiere occurrence a gauche, dans les deux dispositions : `reconfort_<s>` et
  # `reconfort/<s>` (mission 188 ; `run_z.../sen2cor/` n'est pas une source).
  pos <- vapply(.S2_SOURCES, function(s) {
    r <- regexpr(sprintf("/reconfort(_|/)%s(/|$)", s), p)
    if (r > 0L) as.integer(r) else NA_integer_
  }, integer(1))
  if (all(is.na(pos))) return(NA_character_)
  .S2_SOURCES[[which.min(pos)]]
}

# Racines de lecture, dans l'ordre de recherche, nommees par leur source (nom
# vide : l'ancien emplacement `cache_dir`).
#   * interrupteur eteint : l'ancien emplacement seul ;
#   * avec `source_s2` : `reconfort_<source>` puis l'ancien emplacement ;
#   * sans `source_s2` : la source par defaut de RECONFORT, l'ancien emplacement,
#     puis l'autre source (en dernier recours ; `attr(, "source_s2")` dit laquelle).
.reconfort_racines_lecture <- function(cache_dir, source_s2 = NULL) {
  ancien <- stats::setNames(cache_dir, "")
  if (!.s2_dossiers_actifs()) return(ancien)
  # Nouvelle racine par methode, puis le nom a plat `reconfort_<s>` tant qu'il
  # existe (projet a moitie migre, mission 188).
  rac <- function(s) {
    n <- .reconfort_racine(cache_dir, s)
    base <- .s2_sans_barre(cache_dir)
    sans <- .s2_sans_suffixe(base)
    plat <- s2_dossier_source(if (identical(.s2_nom(sans), "reconfort")) sans
                              else file.path(base, "reconfort"), s)
    stats::setNames(c(n, if (!identical(plat, n) && dir.exists(plat)) plat), rep(s, 1L + (!identical(plat, n) && dir.exists(plat))))
  }
  if (!is.null(source_s2)) return(c(rac(source_s2), ancien))
  defaut <- .S2_CALEE_SUR[["reconfort"]]
  c(rac(defaut), ancien, rac(setdiff(.S2_SOURCES, defaut)))
}

# Racines de lecture d'un projet range par source (mission 124), nommees comme
# celles de `.reconfort_racines_lecture()` : la source declaree (`source_s2`,
# sinon le suffixe de `cache_dir`, sinon THEIA, defaut de RECONFORT), l'autre
# source, puis l'ancien emplacement `cache_dir` (nom vide), que la regle d'avant
# lisait deja avec ou sans source.
.reconfort_racines_par_source <- function(cache_dir, source_s2 = NULL) {
  declaree <- .s2_source_declaree(cache_dir, source_s2, "reconfort")
  autre <- setdiff(.S2_SOURCES, declaree)
  rac <- c(stats::setNames(.reconfort_racine(cache_dir, declaree), declaree),
           stats::setNames(.reconfort_racine(cache_dir, autre), autre))
  if (.s2_sans_barre(cache_dir) %in% rac) return(rac)
  c(rac, stats::setNames(cache_dir, ""))
}

# Racines `reconfort_<source>` de `cache_dir` : celle de la source demandee, ou
# des deux (`source_s2 = NULL`). Les dossiers absents sont gardes. Vide quand
# l'interrupteur est eteint.
.reconfort_dossiers_source <- function(cache_dir, source_s2 = NULL) {
  if (!.s2_dossiers_actifs()) return(character(0))
  vapply(source_s2 %||% .S2_SOURCES, function(s) .reconfort_racine(cache_dir, s),
         character(1), USE.NAMES = FALSE)
}

# Dossiers `zone_<id>` existants ou le run persiste ses copies, dans l'ordre de
# `.reconfort_racines_lecture()`. L'ancien emplacement est `<cache_dir>/zone_<id>`
# et, si `ancien_reconfort`, `<cache_dir>/reconfort/zone_<id>`.
.reconfort_zone_dirs <- function(cache_dir, zone_id, source_s2 = NULL,
                                 ancien_reconfort = TRUE) {
  zname <- sprintf("zone_%d", as.integer(zone_id))
  rac <- .reconfort_racines_lecture(cache_dir, source_s2)
  out <- character(0)
  for (i in seq_along(rac)) {
    cand <- if (nzchar(names(rac)[i])) {
      file.path(rac[[i]], zname)
    } else {
      c(file.path(cache_dir, zname),
        if (ancien_reconfort) file.path(cache_dir, "reconfort", zname))
    }
    out <- c(out, cand[dir.exists(cand)])
  }
  unique(out)
}

# Un dossier `final/` dont `run_meta.json` porte une source qui contredit `src`
# n'est pas lisible pour cette source (apres un repli de voie, le dossier de
# travail de la source prevue contient un `final/` de la source effective).
.reconfort_final_compatible <- function(final, src) {
  if (is.null(src) || is.na(src)) return(TRUE)
  s <- .migration_source_meta(.migration_lire_json(file.path(final, "run_meta.json")))
  is.na(s) || identical(s, src)
}

# Locate the persisting IOTA2 final/ output dir for a zone, where the display
# rasters (Final_continuous_score_masked / Final_Classif_masked /
# Final_Proba_map_masked) actually live and survive a project reload.
# Interrupteur allume : les racines sont parcourues dans l'ordre de
# `.reconfort_racines_lecture()`, les `final/` qui contredisent la source du
# dossier ou la source demandee sont ecartes, et, avec `run_id`, le premier
# `final/` qui sert ce run est rendu (le plus recent sinon).
.reconfort_locate_final_dir <- function(cache_dir, zone_id, source_s2 = NULL,
                                        run_id = NULL) {
  actif <- .s2_dossiers_actifs()
  rac <- .reconfort_racines_lecture(cache_dir, source_s2)
  for (i in seq_along(rac)) {
    roots <- c(rac[[i]], file.path(rac[[i]], "reconfort"))
    finals <- .reconfort_finals_candidats(roots, zone_id)
    if (!actif) return(if (length(finals)) finals[[1L]] else NULL)
    src <- if (nzchar(names(rac)[i])) names(rac)[i] else source_s2
    for (f in finals) {
      if (!.reconfort_final_compatible(f, src)) next
      if (.reconfort_final_serves_run(f, run_id)) return(f)
    }
  }
  NULL
}

# Racines de recherche des dossiers `final/` d'une source : la racine et son
# sous-dossier `reconfort/` (dossier de travail des runs).
.reconfort_roots_source <- function(cache_dir, source_s2 = NULL) {
  r <- .reconfort_dossiers_source(cache_dir, source_s2)
  c(r, file.path(r, "reconfort"))
}

# Dossiers `final/` des racines, le plus recent d'abord.
.reconfort_finals_candidats <- function(roots, zone_id) {
  lab   <- sprintf("iota2_results_classif_labels-z%s-S2_*", as.integer(zone_id))
  oz    <- sprintf("output_zone_%d", as.integer(zone_id))
  globs <- character(0)
  for (r in roots) {
    globs <- c(globs,
      file.path(r, oz, "results", lab, "final"),
      file.path(r, "*", "results", lab, "final"))
  }
  finals <- unique(Sys.glob(globs))
  finals <- finals[dir.exists(finals)]
  if (!length(finals)) return(character(0))
  # Le run le plus recent, et non le dernier par ordre alphabetique (qui
  # privilegiait l'annee la plus haute ou la disposition `reconfort/`) :
  # d'abord les runs termines (run_meta.json), puis la date de ce marqueur
  # (a defaut celle du dossier), le nom ne departageant que les ex aequo.
  meta  <- file.path(finals, "run_meta.json")
  done  <- file.exists(meta)
  when  <- as.numeric(file.mtime(ifelse(done, meta, finals)))
  when[is.na(when)] <- -Inf
  rev(finals[order(done, when, finals)])
}

# Newest file matching `pattern` in `dir` (lexicographic), or NA.
.reconfort_pick_glob <- function(dir, pattern) {
  f <- Sys.glob(file.path(dir, pattern))
  f <- f[file.exists(f)]
  if (length(f)) sort(f)[length(f)] else NA_character_
}

# Whether the IOTA2 final/ dir can serve the requested run: yes when no
# run_id is requested (it holds the latest), or when its run_meta.json
# run_id matches the requested one.
.reconfort_final_serves_run <- function(final, run_id) {
  if (is.null(final)) return(FALSE)
  if (is.null(run_id) || is.na(run_id) || !nzchar(run_id)) return(TRUE)
  mp <- file.path(final, "run_meta.json")
  if (!file.exists(mp)) return(FALSE)
  meta <- tryCatch(jsonlite::read_json(mp), error = function(e) NULL)
  !is.null(meta) && identical(as.character(meta$run_id), as.character(run_id))
}


#' Discover the persisted RECONFORT display layers from the cache (L6)
#'
#' @description
#' Cache-side counterpart of [reconfort_layer_manifest()]: rebuilds the
#' layer manifest of a RECONFORT run from the rasters persisted under the
#' project cache, **without** the in-memory `result`. This lets a viewer
#' redraw the RECONFORT rasters after a project reload (parity with
#' [read_fordead_layer()] / [read_fordead_dieback_mask()], which read
#' their layers from the cache).
#'
#' Primary source is the IOTA² `final/` output dir
#' (`output_zone_<id>/results/iota2_results_classif_labels-z<id>-S2_*/final/`),
#' where the display rasters persist across reloads:
#' `Final_continuous_score_masked*.tif` (score),
#' `Final_Classif_masked_*.tif` (classification, fallback `Classif_Seed_0.tif`)
#' and `Final_Proba_map_masked*.tif` (probability, fallback
#' `ProbabilityMap_seed_0.tif`). When that dir is absent (workdir cleaned) or
#' an older run is requested, it falls back to the run-scoped copies under
#' `zone_<id>/` (`reconfort_mask_<run_id>.tif` / `reconfort_score_<run_id>.tif`
#' / `reconfort_proba_<run_id>.tif`). The CRswir / CRre multi-band stacks (a
#' time series consumed by [read_reconfort_pixel_series()]) are **not**
#' display layers and are excluded.
#'
#' The output is byte-for-byte interchangeable with
#' [reconfort_layer_manifest()] (same columns, types and rendering hints),
#' so the caller reuses the same machinery ([read_reconfort_layer()],
#' raster cache, toggles, opacity). Alerts are not included (they are read
#' from the `alert` table independently).
#'
#' @param cache_dir Project RECONFORT cache directory. The zone layers are
#'   resolved at `reconfort_<source>/zone_<zone_id>/` when the option
#'   `nemeton.dossiers_par_source` is on ([s2_dossiers_par_source()]), or, as
#'   a fallback (and always when it is off), at `<cache_dir>/zone_<zone_id>/`
#'   then `<cache_dir>/reconfort/zone_<zone_id>/`.
#' @param zone_id Scalar monitoring-zone id.
#' @param run_id Run timestamp, or `NULL` (default) to pick the most
#'   recent run in the zone cache.
#' @param include_range If `TRUE`, fill `vmin`/`vmax` of the continuous
#'   rasters with the actual min/max of their displayed band
#'   (`terra::minmax(compute = TRUE)`), see [reconfort_layer_manifest()].
#'   Default `FALSE`.
#' @param source_s2 Only used when the option `nemeton.dossiers_par_source` is on
#'   ([s2_dossiers_par_source()]); ignored otherwise. `NULL` (default): the
#'   folder of the RECONFORT default source (THEIA), then the legacy layout,
#'   then the other source folder; `attr(, "source_s2")` of the result tells which
#'   source the retained run belongs to. `"theia"` / `"sen2cor"`: that source
#'   folder first, then the legacy layout. A `final/` folder whose
#'   `run_meta.json` records another source is ignored. With `run_id`, every
#'   candidate folder is searched for that run.
#'   In a project in the per-source layout (option on and
#'   [s2_disposition_projet()] is `"par_source"`), the declared source
#'   (`source_s2`, else the suffix of `cache_dir`, else the method default) is
#'   read first, then the OTHER source, then the unsuffixed folder (legacy
#'   location, read before as well); the result then carries the attributes
#'   `source_s2` (source actually read; at the legacy location, the source
#'   recorded in the run's `run_meta.json` or `reconfort_run_<id>.json`
#'   witness, else `NA`) and
#'   `source_s2_repli` (`TRUE` when the other source was served). Mission 124.
#'
#' @return A `data.frame` with the same columns as
#'   [reconfort_layer_manifest()] (one row per available display raster).
#'   Best-effort: a missing cache / zone / run yields a zero-row frame.
#'
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @seealso [reconfort_layer_manifest()], [read_reconfort_layer()],
#'   [run_reconfort_dieback()]
#' @export
reconfort_cache_manifest <- function(cache_dir, zone_id, run_id = NULL,
                                     include_range = FALSE, source_s2 = NULL) {
  if (missing(cache_dir) || !is.character(cache_dir) ||
      length(cache_dir) != 1L || is.na(cache_dir) || !nzchar(cache_dir)) {
    return(.reconfort_empty_manifest())
  }
  if (length(zone_id) != 1L || is.na(zone_id)) {
    return(.reconfort_empty_manifest())
  }
  rid0 <- if (is.null(run_id)) NULL else as.character(run_id)
  source_s2 <- .s2_source_valider(source_s2)

  # 1. Primary source: the IOTA2 final/ output dir, where the display
  #    rasters persist across reloads (all three layers of the latest run).
  # Mission 124 : projet range par source -> source declaree, l'autre source,
  # puis l'ancien emplacement ; resultat etiquete (source_s2, source_s2_repli).
  if (.s2_projet_par_source(cache_dir)) {
    return(.reconfort_manifest_par_source(cache_dir, zone_id, rid0,
                                          include_range, source_s2))
  }

  final <- .reconfort_locate_final_dir(cache_dir, zone_id, source_s2, rid0)
  if (.reconfort_final_serves_run(final, rid0)) {
    m <- .reconfort_manifest_final(final, include_range)
    if (nrow(m)) return(.reconfort_marquer_source(m, .reconfort_source_final(final)))
  }

  # 2. Fallback: run-scoped copies under zone_<id>/ (reconfort_mask /
  #    reconfort_score / reconfort_proba), e.g. when the workdir was cleaned
  #    or for an older run not held by final/. Resolve the run (newest
  #    unless run_id given), in every candidate folder when the layout is on.
  zdirs <- .reconfort_zone_dirs(cache_dir, zone_id, source_s2)
  if (!.s2_dossiers_actifs()) zdirs <- zdirs[seq_len(min(1L, length(zdirs)))]
  if (!length(zdirs)) return(.reconfort_empty_manifest())
  zdir <- zdirs[[1L]]
  rid  <- NULL
  for (zd in zdirs) {
    rid <- .reconfort_resolve_cache_run(zd, rid0)
    if (!is.null(rid)) { zdir <- zd; break }
  }
  if (is.null(rid)) return(.reconfort_empty_manifest())

  m <- .reconfort_manifest_zone(zdir, rid, include_range)
  .reconfort_marquer_source(m, .reconfort_source_du_chemin(zdir))
}

# Manifeste des rasters d'affichage d'un dossier IOTA2 `final/`.
.reconfort_manifest_final <- function(final, include_range = FALSE) {
  classif <- .reconfort_pick_glob(final, "Final_Classif_masked_*.tif")
  if (is.na(classif)) classif <- .reconfort_pick_glob(final, "Classif_Seed_0.tif")
  proba <- .reconfort_pick_glob(final, "Final_Proba_map_masked*.tif")
  if (is.na(proba)) proba <- .reconfort_pick_glob(final, "ProbabilityMap_seed_0.tif")
  .reconfort_build_manifest(
    paths = list(
      score          = .reconfort_pick_glob(final, "Final_continuous_score_masked*.tif"),
      classification = classif,
      probability    = proba),
    n_alerts      = 0L,
    include_range = include_range)
}

# Manifeste des copies par run `zone_<id>/reconfort_{score,mask,proba}_<rid>.tif`.
.reconfort_manifest_zone <- function(zdir, rid, include_range = FALSE) {
  pick_file <- function(name) {
    fp <- file.path(zdir, sprintf(name, rid))
    if (file.exists(fp)) fp else NA_character_
  }
  .reconfort_build_manifest(
    paths = list(
      score          = pick_file("reconfort_score_%s.tif"),
      classification = pick_file("reconfort_mask_%s.tif"),
      probability    = pick_file("reconfort_proba_%s.tif")),
    n_alerts      = 0L,
    include_range = include_range)
}

# Source d'un `final/` : `run_meta.json`, sinon le chemin (`reconfort_<source>`),
# sinon NA.
.reconfort_source_final <- function(final) {
  src <- .migration_source_meta(.migration_lire_json(file.path(final, "run_meta.json")))
  if (is.na(src)) src <- .reconfort_source_du_chemin(final)
  src
}

# Dossiers `zone_<id>` d'une racine de `.reconfort_racines_par_source()` : sous la
# racine d'une source ; pour l'ancien emplacement (nom vide), `<cache_dir>/zone_<id>`
# puis `<cache_dir>/reconfort/zone_<id>`. Seuls les dossiers existants.
.reconfort_zones_racine <- function(racine, nom, cache_dir, zone_id) {
  zname <- sprintf("zone_%d", as.integer(zone_id))
  z <- if (nzchar(nom)) file.path(racine, zname) else
    c(file.path(cache_dir, zname), file.path(cache_dir, "reconfort", zname))
  z[dir.exists(z)]
}

# Source d'un run a l'ancien emplacement (mission 124) : `source_s2` (ou
# `acquisition = "sen2cor"`) du temoin `zone_<id>/reconfort_run_<rid>.json`,
# sinon NA (source inconnue).
.reconfort_source_zone <- function(zd, rid) {
  .migration_source_meta(.migration_lire_json(
    file.path(zd, sprintf("reconfort_run_%s.json", rid))))
}

# Manifeste d'un projet range par source (mission 124). Les racines sont lues
# une a une, dans l'ordre de `.reconfort_racines_par_source()` ; dans chacune, le
# `final/` (compatible avec la source de la racine, et qui sert `rid0`), puis les
# copies par run de `zone_<id>/`. La premiere racine qui donne un manifeste non
# vide l'emporte : une source declaree presente n'est jamais doublee par l'autre.
.reconfort_manifest_par_source <- function(cache_dir, zone_id, rid0,
                                           include_range, source_s2) {
  declaree <- .s2_source_declaree(cache_dir, source_s2, "reconfort")
  rac <- .reconfort_racines_par_source(cache_dir, source_s2)
  for (i in seq_along(rac)) {
    nom <- names(rac)[i]
    src_rac <- if (nzchar(nom)) nom else NA_character_
    roots <- c(rac[[i]], file.path(rac[[i]], "reconfort"))
    for (f in .reconfort_finals_candidats(roots, zone_id)) {
      if (!.reconfort_final_compatible(f, if (nzchar(nom)) nom else NULL)) next
      if (!.reconfort_final_serves_run(f, rid0)) next
      m <- .reconfort_manifest_final(f, include_range)
      if (nrow(m)) {
        src <- .reconfort_source_final(f)
        return(.s2_etiqueter(m, src, .s2_est_repli(src, declaree)))
      }
    }
    for (zd in .reconfort_zones_racine(rac[[i]], nom, cache_dir, zone_id)) {
      rid <- .reconfort_resolve_cache_run(zd, rid0)
      if (is.null(rid)) next
      m <- .reconfort_manifest_zone(zd, rid, include_range)
      if (nrow(m)) {
        src <- if (nzchar(nom)) nom else .reconfort_source_zone(zd, rid)
        return(.s2_etiqueter(m, src, .s2_est_repli(src, declaree)))
      }
    }
  }
  .reconfort_empty_manifest()
}

# Pose `attr(m, "source_s2")` (source du run retenu) quand l'interrupteur est
# allume et que la source est connue ; sinon le manifeste est rendu tel quel.
.reconfort_marquer_source <- function(m, src) {
  if (.s2_dossiers_actifs() && nrow(m) && !is.na(src)) attr(m, "source_s2") <- src
  m
}


# Count the alerts a run produced, from `alerts_sf` (preferred) or the
# `n_alerts` scalar. Robust to NULL / non-sf inputs.
.reconfort_alert_count <- function(result) {
  a <- result$alerts_sf
  if (inherits(a, "sf") || is.data.frame(a)) return(nrow(a))
  n <- result$n_alerts
  if (is.numeric(n) && length(n) == 1L && !is.na(n)) return(as.integer(n))
  0L
}


# Resolve a raster file path from a `read_reconfort_layer()` `layer`
# argument: either a length-1 character path, or a single row of a
# `reconfort_layer_manifest()` data.frame (whose `type` must be
# "raster"). Aborts with an actionable message otherwise.
.reconfort_resolve_layer_path <- function(layer) {
  if (is.data.frame(layer)) {
    if (nrow(layer) != 1L) {
      cli::cli_abort(c(
        "{.arg layer} must be a single manifest row.",
        x = "Got {nrow(layer)} rows.",
        i = "Subset one row, e.g. {.code manifest[manifest$id == \"score\", ]}."
      ))
    }
    if (!is.null(layer$type) && !identical(layer$type[[1L]], "raster")) {
      cli::cli_abort(c(
        "{.arg layer} is not a raster layer ({.val {layer$type[[1L]]}}).",
        i = "The alert vector is not a maskable raster; render it directly."
      ))
    }
    path <- layer$path[[1L]]
  } else if (is.character(layer) && length(layer) == 1L) {
    path <- layer
  } else {
    cli::cli_abort(
      "{.arg layer} must be a raster path or a single manifest row.")
  }
  if (is.null(path) || is.na(path) || !nzchar(path)) {
    cli::cli_abort("{.arg layer} has no usable raster path.")
  }
  if (!file.exists(path)) {
    cli::cli_abort(c("RECONFORT raster not found.",
                     x = "{.path {path}}"))
  }
  path
}


#' Read a RECONFORT output raster, masked to the UGF zone by default (L7)
#'
#' @description
#' Reader for the raster layers of a RECONFORT run, the analogue of
#' [read_fast_alert_raster()] and [read_fordead_dieback_mask()]
#' (spec 016). By default it restricts the raster to the **UGF zone
#' polygon** (pixels outside the user's managed perimeter become `NA`),
#' so RECONFORT reaches parity with the two other health pipelines and
#' the spatial mask lives in the `nemeton` core rather than in the
#' presentation layer (spec 021 L7, ADR-013 amendment A6).
#'
#' The on-disk IOTA² rasters are not modified: the mask is applied at
#' **read time** (spec 016 principle "mask at read, not write"). Reuses
#' the spec 016 helpers `.apply_zone_mask()` / `.get_zone_aoi()`.
#'
#' @param layer Either a length-1 raster path, or a single row of a
#'   [reconfort_layer_manifest()] data.frame (its `type` must be
#'   `"raster"`; a `"vector"` row — the alert centroids — is rejected,
#'   the vector is not masked here, see spec 021 L7 §D3).
#' @param con A `DBIConnection`, used only to resolve the zone polygon
#'   via [`.get_zone_aoi`()] when `mask_polygon` is `NULL`. `NULL`
#'   skips DB resolution.
#' @param zone_id Integer scalar identifying the row in `monitoring_zone`
#'   (used with `con`).
#' @param apply_zone_mask If `TRUE` (default), mask the raster to the UGF
#'   polygon. `FALSE` returns the raw raster (bbox + OSO broadleaf
#'   extent), the pre-L7 behaviour.
#' @param mask_polygon An explicit `sf`/`sfc` polygon overriding the DB
#'   lookup. When `NULL`, the polygon is resolved from `con` + `zone_id`.
#'
#' @return A `terra::SpatRaster` (masked to the UGF zone unless
#'   `apply_zone_mask = FALSE` or no polygon could be resolved).
#'
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @seealso [reconfort_layer_manifest()], [run_reconfort_dieback()],
#'   [read_fast_alert_raster()], [read_fordead_dieback_mask()]
#' @export
read_reconfort_layer <- function(layer, con = NULL, zone_id = NULL,
                                 apply_zone_mask = TRUE,
                                 mask_polygon = NULL) {
  path <- .reconfort_resolve_layer_path(layer)
  if (!requireNamespace("terra", quietly = TRUE)) {
    cli::cli_abort("Package {.pkg terra} is required to read RECONFORT rasters.")
  }
  out <- terra::rast(path)

  if (isTRUE(apply_zone_mask)) {
    # spec 016 (v0.49.0) parity: restrict to the UGF polygon at read
    # time. Resolve the polygon from an explicit override, else the DB.
    poly <- mask_polygon %||%
      (if (!is.null(con) && !is.null(zone_id))
         tryCatch(.get_zone_aoi(con, as.integer(zone_id)),
                  error = function(e) NULL)
       else NULL)
    if (is.null(poly)) {
      cli::cli_warn(c(
        "{.arg apply_zone_mask} is TRUE but no UGF polygon could be resolved.",
        i = "Provide {.arg mask_polygon}, or both {.arg con} and {.arg zone_id}.",
        i = "Returning the unmasked raster (bbox + OSO broadleaf extent)."
      ))
    }
    out <- .apply_zone_mask(out, poly)
  }
  out
}
