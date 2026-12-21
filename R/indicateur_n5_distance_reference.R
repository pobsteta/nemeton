#' N5: Distance to a low-disturbance reference (foundation-model embedding)
#'
#' Functional naturalness of each unit, read in a foundation-model embedding
#' space: how close the unit's mean embedding is to that of a reference set of
#' low-disturbance forests. N1-N3 measure an administrative naturalness
#' (remoteness, cartographic continuity); N5 looks at the forest itself, as
#' seen by the model (spec 064). Source-conditional: without an embedding,
#' N5 is `NA` with its status and the N family is unchanged.
#'
#' @param units sf polygon layer (spatial units / UGF).
#' @param embedding SpatRaster, one band per embedding dimension (e.g. the 64
#'   bands of AlphaEarth Foundations from `alphaearthnemeton::aef_fetch()`),
#'   or a list of such rasters named by year. `NULL`: taken from
#'   `layers$aef_embedding`.
#' @param reference Optional sf polygons of the user's own reference
#'   (strict reserves, senescence islands, reference plots). `NULL`: default
#'   reference, see Details.
#' @param layers nemeton_layers object, used to resolve `embedding`
#'   (`aef_embedding`) and `foret_ancienne` when not given.
#' @param foret_ancienne Optional ancient-forest layer
#'   ([build_foret_ancienne_mask()]), used by the default reference.
#' @param annee Year to use when `embedding` is a list named by year.
#'   `NULL`: the most recent.
#' @param min_reference Integer. Minimum number of reference units (or
#'   polygons) with an embedding; below it, N5 is `NA` with status
#'   `skipped_reference_too_small`. Default 15.
#' @param n1_min Numeric. N1 threshold of the default reference. Default 80.
#' @param couverture_min Numeric in `[0, 1]`. Share of a unit's area that the
#'   top ancient-forest tier must cover for the unit to enter the default
#'   reference. Default 0.5.
#' @param score `"reference"` (default) or `"projet"`, see Details.
#' @param min_pixels Passed to [embedding_summary()].
#' @param source Label stored in `n5_source` (`"aef"`; `"forpt"` and
#'   `"fused"` are reserved for spec 064 chantier C). Default: the
#'   `embedding_source` attribute of the raster, else `"aef"`.
#' @param repli Logical. If `TRUE` (default) and the default reference has
#'   fewer than `min_reference` units, N5 falls back on a reference relative
#'   to the project (see Details) instead of being `NA`. `FALSE`: no fallback.
#'
#' @return `units` with
#'   \describe{
#'     \item{N5}{score 0-100, 100 = indistinguishable from the reference.}
#'     \item{n5_status}{`calculated`, `skipped_no_embedding`,
#'       `skipped_no_reference`, `skipped_reference_too_small`,
#'       `skipped_reference_unusable` (the ancient-forest layer cannot be
#'       processed) or
#'       `skipped_no_coverage` (fewer than `min_pixels` valid pixels in the
#'       unit).}
#'     \item{n5_source}{embedding source.}
#'     \item{n5_reference}{reference used: `"utilisateur"`, `"defaut"`,
#'       `"relative_foret_ancienne"` or `"relative_massif"` (see Details).}
#'     \item{n5_annee}{year of the embedding used (`NA` if unknown).}
#'     \item{n5_distance}{raw distance (Mahalanobis, Ledoit-Wolf).}
#'   }
#'
#' @details
#' **Default reference**: units covered (share >= `couverture_min`) by the
#' top tier of `foret_ancienne` (its `anciennete` column when present, else
#' every polygon) **and** with `N1 >= n1_min`. It therefore needs the `N1`
#' column, which is why N5 is computed after N1 by [nemeton_compute()].
#'
#' **Reference cascade** (the first step with at least `min_reference` covered
#' units wins): (a) `reference` given by the user; (b) the absolute default
#' above; (c) `repli = TRUE`, relative to ancient forest: among the units
#' covered by the top tier (share >= `couverture_min`), the `min_reference`
#' with the highest N1; (d) `repli = TRUE`, relative to the project: among
#' all units with an embedding, the `min_reference` with the highest N1. Ties
#' at the threshold are all kept. A relative score reads "close to what the
#' project has of the least disturbed", **not** "close to a low-disturbance
#' forest": it is not comparable between projects. N5 stays `NA` when there is
#' no embedding, when fewer than `min_reference` units are covered at all
#' (`skipped_reference_too_small`), or when N1 is missing (no ranking
#' possible, nothing is fabricated). The floor stays at 15 (see below).
#'
#' **Distance**: [distance_reference()] on the mean embeddings of
#' [embedding_summary()].
#'
#' **Score** (spec 064, D-4):
#' \itemize{
#'   \item `"reference"` (default): `N5 = 100 * (1 - F(d))`, where `F` is the
#'     empirical distribution of the reference's own leave-one-out distances.
#'     A unit as close as a typical reference unit scores about 50; a unit
#'     farther than every reference unit scores 0. The score depends on the
#'     reference only, not on the other units being scored. With the default
#'     reference, a unit that belongs to it is scored on its leave-one-out
#'     distance.
#'   \item `"projet"`: percentile rank of the distance among the project's
#'     units (100 = closest). Spreads every project over 0-100 whatever its
#'     content: values are not comparable between projects.
#' }
#'
#' **Pitfalls** (fiche N5): the reference is not a random sample (slope,
#' access, poor soils); the default reference is chosen by N1 and N2, so N5
#' correlates with them by construction; a distance is not a cause; with 15
#' reference units in 64 dimensions the shrinkage dominates and the distance
#' is close to Euclidean; AlphaEarth is annual.
#'
#' @section Lifecycle:
#' Experimental (spec 064): may change in any release.
#'
#' @seealso [embedding_summary()], [distance_reference()],
#'   [indicateur_n1_distance()], [build_foret_ancienne_mask()]
#' @export
indicateur_n5_distance_reference <- function(units,
                                             embedding = NULL,
                                             reference = NULL,
                                             layers = NULL,
                                             foret_ancienne = NULL,
                                             annee = NULL,
                                             min_reference = 15L,
                                             n1_min = 80,
                                             couverture_min = 0.5,
                                             score = c("reference", "projet"),
                                             min_pixels = 10,
                                             source = NULL,
                                             repli = TRUE) {
  if (!inherits(units, "sf")) cli::cli_abort("units must be an sf object")
  score <- match.arg(score)
  n <- nrow(units)

  sortie <- function(valeur, statut, distance = rep(NA_real_, n),
                     source_lbl = NA_character_, ref_lbl = NA_character_,
                     an = NA_integer_) {
    units$N5 <- as.numeric(valeur)
    units$n5_status <- rep_len(as.character(statut), n)
    units$n5_source <- rep_len(source_lbl, n)
    units$n5_reference <- rep_len(ref_lbl, n)
    units$n5_annee <- rep_len(as.integer(an), n)
    units$n5_distance <- as.numeric(distance)
    units
  }

  # 1. L'embedding : argument, liste par annee, ou couche du projet
  if (is.null(embedding) && inherits(layers, "nemeton_layers")) {
    embedding <- resolve_raster_layer(layers, "aef_embedding")
  }
  an <- NA_integer_
  if (is.list(embedding) && !inherits(embedding, "SpatRaster")) {
    if (!length(embedding)) {
      embedding <- NULL
    } else {
      annees <- names(embedding)
      if (is.null(annees) || any(!nzchar(annees))) {
        cli::cli_abort("A list {.arg embedding} must be named by year.")
      }
      choix <- if (is.null(annee)) annees[which.max(as.integer(annees))]
               else as.character(annee)
      if (!choix %in% annees) {
        cli::cli_abort("Year {.val {choix}} not in {.arg embedding} ({.val {annees}}).")
      }
      embedding <- embedding[[choix]]
      an <- as.integer(choix)
    }
  }
  if (is.null(embedding)) {
    cli::cli_alert_info("N5: no embedding, returning NA (no measurement made)")
    return(sortie(NA_real_, "skipped_no_embedding"))
  }
  if (!inherits(embedding, "SpatRaster")) {
    cli::cli_abort("{.arg embedding} must be a SpatRaster or a list of SpatRaster.")
  }
  if (is.na(an) && !is.null(attr(embedding, "annee"))) {
    an <- as.integer(attr(embedding, "annee"))
  }
  source_lbl <- source %||% attr(embedding, "embedding_source") %||% "aef"

  resume <- embedding_summary(units, embedding, stats = "mean",
                              min_pixels = min_pixels)
  x <- resume$mean
  couvert <- apply(is.finite(x), 1L, all)

  # 2. La reference
  dans_ref <- rep(FALSE, n)
  if (!is.null(reference)) {
    if (!inherits(reference, c("sf", "sfc"))) {
      cli::cli_abort("{.arg reference} must be an sf/sfc polygon layer.")
    }
    if (inherits(reference, "sfc")) reference <- sf::st_sf(geometry = reference)
    ref_lbl <- "utilisateur"
    ref_x <- embedding_summary(reference, embedding, stats = "mean",
                               min_pixels = min_pixels)$mean
  } else {
    ref_lbl <- "defaut"
    if (is.null(foret_ancienne) && inherits(layers, "nemeton_layers")) {
      foret_ancienne <- resolve_vector_layer(layers, "foret_ancienne")
    }
    a_fa <- !is.null(foret_ancienne) && inherits(foret_ancienne, "sf") &&
      nrow(foret_ancienne) > 0
    a_n1 <- "N1" %in% names(units)
    statut_vide <- "skipped_no_reference"
    part <- NULL
    if (a_fa && a_n1) {
      part <- tryCatch(
        .n5_part_ancienne(units, foret_ancienne),
        error = function(e) {
          # seules les erreurs geometriques (s2 / GEOS / sf) sont rattrapees ;
          # toute autre erreur (bug, argument) remonte
          if (!.n5_erreur_geometrique(e)) stop(e)
          cli::cli_alert_warning(
            "N5: the {.field foret_ancienne} layer is unusable ({conditionMessage(e)})"
          )
          NULL
        }
      )
      statut_vide <- if (is.null(part)) "skipped_reference_unusable"
                     else "skipped_reference_too_small"
    }
    # sans couche forêt ancienne mais avec N1 et repli : le seul obstacle
    # possible est le manque d'UGF couvertes
    if (a_n1 && isTRUE(repli) && statut_vide == "skipped_no_reference") {
      statut_vide <- "skipped_reference_too_small"
    }
    # a. (reference utilisateur traitee plus haut) b. defaut absolu
    if (!is.null(part)) {
      dans_ref <- couvert & part >= couverture_min & !is.na(units$N1) &
        units$N1 >= n1_min
    }
    suffisant <- function(m) sum(m & couvert) >= max(3L, min_reference)
    if (!suffisant(dans_ref)) {
      dans_ref <- rep(FALSE, n)
      # c-d. repli relatif : les unites au plus fort N1 du projet
      # mission 324 : garde de protection, redondante aujourd'hui (.n5_top_n1()
      # renvoie déjà NULL sous k >= 3 unités couvertes) ; jamais de repli sous 3 UGF couvertes
      if (isTRUE(repli) && a_n1 && sum(couvert) >= 3L) {
        choix <- .n5_reference_relative(units$N1, couvert, part,
                                        couverture_min, max(3L, min_reference))
        if (!is.null(choix)) {
          dans_ref <- choix$dans
          ref_lbl <- choix$etiquette
          cli::cli_alert_info(
            "N5: absolute reference too small, falling back on a project-relative reference ({ref_lbl})"
          )
        }
      }
      if (!any(dans_ref)) {
        if (statut_vide == "skipped_no_reference") {
          cli::cli_alert_info(
            "N5: no reference (needs {.arg reference}, or {.field foret_ancienne} and {.field N1}), returning NA"
          )
        } else {
          cli::cli_alert_info(
            "N5: reference too small (< {min_reference} covered units), returning NA"
          )
        }
        return(sortie(NA_real_, statut_vide, source_lbl = source_lbl,
                      ref_lbl = ref_lbl, an = an))
      }
    }
    ref_x <- x[dans_ref, , drop = FALSE]
  }
  ref_ok <- apply(is.finite(ref_x), 1L, all)
  if (sum(ref_ok) < max(3L, min_reference)) {
    cli::cli_alert_info(
      "N5: reference too small ({sum(ref_ok)} < {min_reference}), returning NA"
    )
    return(sortie(NA_real_, "skipped_reference_too_small", source_lbl = source_lbl,
                  ref_lbl = ref_lbl, an = an))
  }

  # 3. Distances ; une unite de la reference est notee sur sa distance
  # leave-one-out (sinon elle se compare a un centroide qui la contient).
  dr <- distance_reference(x, ref_x)
  d <- dr$distance
  if (any(dans_ref)) {
    idx_ref <- which(dans_ref)[ref_ok]
    d[idx_ref] <- dr$distance_loo
  }

  # 4. Score
  valeur <- rep(NA_real_, n)
  if (score == "projet" && sum(couvert) < 3L) {
    cli::cli_alert_warning(
      "N5: {.code score = \"projet\"} needs at least 3 covered units ({sum(couvert)} found), returning NA"
    )
    return(sortie(NA_real_, "skipped_reference_too_small", source_lbl = source_lbl,
                  ref_lbl = ref_lbl, an = an))
  }
  if (score == "reference") {
    f <- stats::ecdf(dr$distance_loo)
    valeur[couvert] <- 100 * (1 - f(d[couvert]))
  } else {
    k <- sum(couvert)
    # k >= 3 ici : la garde plus haut a déjà écarté k < 3
    rg <- rank(d[couvert], ties.method = "average")
    valeur[couvert] <- 100 * (k - rg) / (k - 1)
  }
  statut <- ifelse(couvert, "calculated", "skipped_no_coverage")

  if (any(!is.na(valeur))) {
    cli::cli_alert_success(
      "Calculated N5: distance to reference ({ref_lbl}, {sum(ref_ok)} units)"
    )
  }
  sortie(valeur, statut, distance = d, source_lbl = source_lbl,
         ref_lbl = ref_lbl, an = an)
}

# TRUE si l'erreur vient de la geometrie (s2, GEOS, validite sf).
.n5_erreur_geometrique <- function(e) {
  grepl("not valid|degenerate|duplicate vertex|Loop [0-9]+|Edge [0-9]+|TopologyException|GEOS|s2_|st_make_valid|self-intersection|Ring Self",
        conditionMessage(e), ignore.case = TRUE)
}

# Part de chaque unite couverte par le palier maximal de `foret_ancienne`.
.n5_part_ancienne <- function(units, foret_ancienne) {
  # Surfaces en SCR metrique : en geographique (4326), sf passe par s2, qui
  # refuse les anneaux a sommet duplique que st_make_valid ne repare pas.
  units <- .en_metres(units)
  fa <- sf::st_make_valid(sf::st_transform(foret_ancienne, sf::st_crs(units)))
  if ("anciennete" %in% names(fa) && any(is.finite(fa$anciennete))) {
    fa <- fa[!is.na(fa$anciennete) &
               fa$anciennete == max(fa$anciennete, na.rm = TRUE), ]
  }
  palier <- sf::st_union(sf::st_geometry(fa))
  aire <- as.numeric(sf::st_area(units))
  geom <- sf::st_make_valid(sf::st_geometry(units))
  touche <- lengths(sf::st_intersects(geom, palier)) > 0
  part <- rep(0, nrow(units))
  for (i in which(touche)) {
    inter <- suppressWarnings(sf::st_intersection(geom[i], palier))
    part[i] <- sum(as.numeric(sf::st_area(inter)))
  }
  ifelse(aire > 0, part / aire, 0)
}

# Reference par defaut : part de l'unite couverte par le palier maximal de
# `foret_ancienne` >= couverture_min, et N1 >= n1_min.
.n5_reference_defaut <- function(units, foret_ancienne, n1_min, couverture_min) {
  part <- .n5_part_ancienne(units, foret_ancienne)
  n1 <- units$N1
  part >= couverture_min & !is.na(n1) & n1 >= n1_min
}

# Les `k` unites de plus fort N1 parmi `candidat` ; ex aequo au seuil inclus.
.n5_top_n1 <- function(n1, candidat, k) {
  ok <- candidat & is.finite(n1)
  if (sum(ok) < k) return(NULL)
  seuil <- sort(n1[ok], decreasing = TRUE)[k]
  ok & n1 >= seuil
}

# Repli relatif : (c) forêt ancienne puis (d) massif ; NULL si impossible.
.n5_reference_relative <- function(n1, couvert, part, couverture_min, k) {
  if (!is.null(part)) {
    dans <- .n5_top_n1(n1, couvert & part >= couverture_min, k)
    if (!is.null(dans)) {
      return(list(dans = dans, etiquette = "relative_foret_ancienne"))
    }
  }
  dans <- .n5_top_n1(n1, couvert, k)
  if (!is.null(dans)) {
    return(list(dans = dans, etiquette = "relative_massif"))
  }
  NULL
}
