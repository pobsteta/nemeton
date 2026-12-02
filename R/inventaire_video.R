#' Video Inventory (Groma)
#'
#' @description
#' Platform side of the Groma video inventory: a smartphone video replaces the
#' manual measurement of a circular plot (calliper, compass, tape). The Groma
#' Android application computes a **provisional** inventory in the field, the
#' Groma server a **definitive** one. nemeton carries every platform step:
#' \itemize{
#'   \item \code{\link{creer_projet_inventaire_video}}: the field GeoPackage
#'     (\code{inventaire_video.gpkg}), the per-plot DTM/CHM GeoTIFFs and the
#'     QField project;
#'   \item \code{\link{numeroter_arbres}}: the Groma numbering rule;
#'   \item \code{\link{affecter_hauteur_houppier}}: tree height from the
#'     segmented crowns;
#'   \item \code{\link{rapprocher_arbres}}: provisional to definitive
#'     reconciliation, without losing any field attribute;
#'   \item \code{\link{valider_inventaire_video}} and
#'     \code{\link{importer_inventaire_video}}: validation, aggregation, NDP
#'     tagging and merge into the project field data;
#'   \item \code{\link{renvoyer_inventaire_video}}: new QField project with
#'     the trees still to complete or to check;
#'   \item \code{\link{groma_etat_placettes}} and
#'     \code{\link{groma_telecharger_resultats}}: client of the Groma server.
#' }
#'
#' The GeoPackage schema has a single source, shared with the Groma Python and
#' Kotlin code: \code{inst/inventaire_video/inventaire_video.schema.json}
#' (see \code{\link{schema_inventaire_video}}). Spec 061.
#'
#' @name inventaire_video
NULL


# ---- Référentiels (inst/inventaire_video) -----------------------------

.iv_fichier <- function(nom) {
  chemin <- system.file("inventaire_video", nom, package = "nemeton")
  if (!nzchar(chemin)) {
    cli::cli_abort("File {.file inventaire_video/{nom}} not found in the nemeton installation.")
  }
  chemin
}

.iv_schema_brut <- function() {
  jsonlite::read_json(.iv_fichier("inventaire_video.schema.json"),
                      simplifyVector = FALSE)
}

# Référentiel des essences d'arbre (code, libellé, libellé BD Forêt V2).
.iv_essences <- function() {
  jsonlite::fromJSON(.iv_fichier("essences_bdforet_v2.json"))$essences
}

# Type de peuplement nemeton déduit d'un code d'essence d'arbre (décision 1).
.iv_espece_depuis_essence <- function(essence_arbre, region = "BFC") {
  ess <- .iv_essences()
  lib <- ess$bdforet[match(essence_arbre, ess$code)]
  vapply(lib, function(l) {
    if (is.na(l)) NA_character_ else map_bdforet_essence(l, region = region)
  }, character(1), USE.NAMES = FALSE)
}

# Colonne d'une table, NA si elle est absente.
.iv_col <- function(df, nom, defaut = NA) {
  if (nom %in% names(df)) df[[nom]] else rep(defaut, nrow(df))
}

.iv_vide <- function(x) is.na(x) | !nzchar(trimws(as.character(x)))


#' Video inventory GeoPackage schema
#'
#' Reads the schema of \code{inventaire_video.gpkg}, shared with the Groma
#' Python and Kotlin code, and returns it as field descriptors in the format of
#' \code{\link{get_placette_schema}} (\code{name}, \code{type}, \code{widget},
#' \code{qgis_widget}, \code{label}, \code{domain}, \code{required},
#' \code{min}, \code{max}, \code{default}), plus \code{readonly},
#' \code{hidden} and, for \code{essence_arbre}, \code{qualite_gnss},
#' \code{dbh_source} and \code{source_azimut}, \code{labels} (code to label).
#'
#' @param couche Character or \code{NULL}. A layer name (\code{"placettes"},
#'   \code{"centres_mesures"}, \code{"cibles"}, \code{"arbres"},
#'   \code{"detections"}, \code{"houppiers"}, and the read-only
#'   \code{"parcelles"}, \code{"ugf"} and \code{"projet"} of schema 1.2.0;
#'   \code{"projet"} has no geometry). \code{NULL} (default) returns every
#'   layer.
#'
#' @return For one layer, a list of field descriptors with the attributes
#'   \code{geometrie}, \code{index_spatial} and \code{lecture_seule}. Without
#'   \code{couche}, a named list of those, with the attributes
#'   \code{version}, \code{crs}, \code{domaines} and \code{rasters}.
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @examples
#' arbres <- schema_inventaire_video("arbres")
#' vapply(arbres, `[[`, character(1), "name")
#' attr(arbres, "index_spatial")  # FALSE
#'
#' @export
schema_inventaire_video <- function(couche = NULL) {
  brut <- .iv_schema_brut()
  noms <- vapply(brut$couches, `[[`, character(1), "nom")
  if (!is.null(couche)) {
    couche <- match.arg(couche, noms)
    return(.iv_couche_descripteurs(brut$couches[[match(couche, noms)]], brut$domaines))
  }
  out <- lapply(brut$couches, .iv_couche_descripteurs, domaines = brut$domaines)
  names(out) <- noms
  attr(out, "version") <- brut$version
  attr(out, "crs") <- as.integer(brut$crs)
  attr(out, "domaines") <- lapply(brut$domaines, unlist)
  attr(out, "rasters") <- brut$rasters
  out
}

# Libelles affiches dans QField pour les valeurs de quelques domaines (le
# code reste stocke). Les autres domaines affichent leur code.
.IV_LIBELLES_DOMAINES <- list(
  qualite_gnss = c(fix = "RTK fixe", float = "RTK flottant",
                   telephone = "t\u00e9l\u00e9phone"),
  dbh_source = c(estime = "estim\u00e9 (vid\u00e9o)", mesure = "mesur\u00e9 (ruban)"),
  source_azimut = c(boussole_visee = "boussole de vis\u00e9e",
                    boussole_telephone = "boussole du t\u00e9l\u00e9phone")
)

.iv_couche_descripteurs <- function(couche, domaines) {
  types <- c(TEXT = "character", REAL = "double", INTEGER = "integer",
             DATETIME = "datetime")
  champs <- lapply(couche$colonnes, function(col) {
    type <- unname(types[col$type]) %||% "character"
    domaine <- if (!is.null(col$domaine)) unlist(domaines[[col$domaine]]) else NULL
    etiquettes <- if (!is.null(col$domaine)) .IV_LIBELLES_DOMAINES[[col$domaine]]
    if (identical(col$domaine_externe, "essences_bdforet_v2")) {
      ess <- .iv_essences()
      domaine <- ess$code
      etiquettes <- stats::setNames(ess$libelle, ess$code)
    }
    widget <- if (isTRUE(col$cache)) {
      "hidden"
    } else if (!is.null(domaine)) {
      "value_map"
    } else if (identical(col$widget, "photo")) {
      "photo"
    } else if (identical(type, "datetime")) {
      "datetime"
    } else if (type %in% c("double", "integer") && (!is.null(col$min) || !is.null(col$max))) {
      "range"
    } else {
      "text"
    }
    f <- if (identical(widget, "hidden")) {
      list(name = col$nom, type = type, widget = "hidden", qgis_widget = "Hidden",
           label = col$nom, domain = domaine, required = isTRUE(col$requis),
           min = NA_real_, max = NA_real_, default = col$defaut)
    } else {
      .field(col$nom, type, widget, label = col$nom, domain = domaine,
             required = isTRUE(col$requis),
             min = col$min %||% NA_real_, max = col$max %||% NA_real_,
             default = col$defaut)
    }
    f$readonly <- isTRUE(col$lecture_seule) || isTRUE(couche$lecture_seule)
    f$hidden <- isTRUE(col$cache)
    f$labels <- etiquettes
    f
  })
  attr(champs, "geometrie") <- couche$geometrie
  attr(champs, "index_spatial") <- isTRUE(couche$index_spatial)
  attr(champs, "lecture_seule") <- isTRUE(couche$lecture_seule)
  champs
}


# ---- Numérotation -----------------------------------------------------

#' Number the trees of a circular plot (Groma rule)
#'
#' Applies the Groma numbering rule, shared with the Python and Kotlin
#' implementations (common cases: \code{tests/testthat/fixtures/numerotation}).
#' Trees are retained within \code{rayon_m} and from \code{seuil_diam_cm}
#' (bounds included). Number 1 is the closest of the visible trees whose
#' azimuth is within \code{tolerance_deg} of the smallest visible azimuth
#' (a trunk is hidden when a closer trunk crosses the line of sight). The
#' others follow clockwise; trees whose relative azimuth is within the
#' tolerance form a group, numbered from the closest.
#'
#' @param x,y Numeric. Horizontal offsets from the plot centre (m), \code{x}
#'   towards east, \code{y} towards **geographic** north (rotate Lambert-93
#'   offsets by the meridian convergence first).
#' @param dbh_cm Numeric. Diameter at 1.30 m (cm).
#' @param id Character. Stable tree identifiers (uuid), compared byte-wise.
#' @param rayon_m Plot radius (m). Default 15 (ONF LiDAR calibration plots).
#' @param seuil_diam_cm Minimal diameter (cm). Default 7.5.
#' @param unite_azimut \code{"deg"} or \code{"gr"}: unit of the returned
#'   azimuth.
#' @param tolerance_deg Azimuth tie tolerance, always in degrees. Default 1.
#'
#' @return A data.frame with \code{id}, \code{tree_id} (character, \code{NA}
#'   when excluded), \code{exclusion} (\code{NA}, \code{"hors_rayon"},
#'   \code{"sous_seuil"}), \code{visible}, \code{azimut} (plot unit) and
#'   \code{distance_m}, in the input order.
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @examples
#' numeroter_arbres(x = c(1, 0, -3), y = c(5, 8, 2), dbh_cm = c(30, 25, 40),
#'                  id = c("a", "b", "c"))
#'
#' @export
numeroter_arbres <- function(x, y, dbh_cm, id,
                             rayon_m = 15, seuil_diam_cm = 7.5,
                             unite_azimut = c("deg", "gr"),
                             tolerance_deg = 1) {
  unite_azimut <- match.arg(unite_azimut)
  n <- length(id)
  stopifnot(length(x) == n, length(y) == n, length(dbh_cm) == n)
  if (anyDuplicated(id)) cli::cli_abort("Duplicated tree identifiers.")
  eps <- 1e-9
  id <- as.character(id)
  d <- sqrt(x^2 + y^2)
  az <- (atan2(x, y) * 180 / pi) %% 360
  exclusion <- ifelse(d > rayon_m + eps, "hors_rayon",
                      ifelse(dbh_cm < seuil_diam_cm - eps, "sous_seuil", NA_character_))
  eligible <- is.na(exclusion)

  # Visibilité : un tronc plus proche, traversé par la ligne de vue, masque.
  masque <- function(i) {
    for (j in which(eligible)) {
      if (j == i) next
      r_j <- dbh_cm[j] / 200
      if (d[j] >= d[i] || d[j] <= r_j) next
      l2 <- x[i]^2 + y[i]^2
      t <- if (l2 == 0) 0 else max(0, min(1, (x[j] * x[i] + y[j] * y[i]) / l2))
      if (sqrt((x[j] - t * x[i])^2 + (y[j] - t * y[i])^2) < r_j) return(TRUE)
    }
    FALSE
  }
  visible <- rep(FALSE, n)
  for (i in which(eligible)) visible[i] <- !masque(i)

  tree_id <- rep(NA_character_, n)
  if (any(visible)) {
    # Comparaisons d'identifiants en octets (même ordre que Python et Kotlin).
    rang_id <- .rang_octets(id)
    vis <- which(visible)
    az_min <- min(az[vis])
    cand <- vis[az[vis] - az_min < tolerance_deg]
    premier <- cand[order(d[cand], az[cand], rang_id[cand])][1]
    rel <- (az - az[premier]) %% 360
    rel[cand] <- 0
    autres <- setdiff(which(eligible), premier)
    autres <- autres[order(rel[autres], d[autres], rang_id[autres])]
    ordre <- premier
    k <- 1
    while (k <= length(autres)) {
      ancre <- rel[autres[k]]
      j <- k
      while (j <= length(autres) && rel[autres[j]] - ancre < tolerance_deg) j <- j + 1
      groupe <- autres[k:(j - 1)]
      ordre <- c(ordre, groupe[order(d[groupe], rel[groupe], rang_id[groupe])])
      k <- j
    }
    tree_id[ordre] <- as.character(seq_along(ordre))
  }

  azimut <- if (unite_azimut == "gr") az / 0.9 else az
  data.frame(id = id, tree_id = tree_id, exclusion = exclusion,
             visible = visible, azimut = azimut, distance_m = d,
             stringsAsFactors = FALSE)
}

# Rang des chaînes dans l'ordre de leurs octets UTF-8 (indépendant de la
# locale, comme les comparaisons Python et Kotlin).
.rang_octets <- function(s) {
  cle <- vapply(s, function(v) {
    paste(sprintf("%03d", as.integer(charToRaw(enc2utf8(v)))), collapse = "")
  }, character(1), USE.NAMES = FALSE)
  rank(cle, ties.method = "first")
}

# Décalage Lambert-93 -> repère du nord géographique : un vecteur d'azimut
# quadrillage `a` a pour azimut géographique `a + convergence`.
.offsets_geographiques <- function(dx, dy, convergence_deg) {
  g <- convergence_deg * pi / 180
  list(x = dx * cos(g) + dy * sin(g), y = -dx * sin(g) + dy * cos(g))
}

# Convergence des méridiens Lambert-93, gamma = n (lon - 3°).
.convergence_lambert93 <- function(points) {
  lon <- sf::st_coordinates(sf::st_transform(sf::st_geometry(points), 4326))[, 1]
  0.7256077650532670 * (lon - 3)
}


# ---- Hauteurs par houppier --------------------------------------------

#' Assign tree heights from segmented crowns
#'
#' Point-in-polygon on the trunk position: a tree takes the apex height
#' (\code{h_max}) of the crown that contains it, the highest one when crowns
#' overlap. A trunk on a crown boundary is inside. Nothing is assigned outside
#' any crown (no fallback on the nearest crown), crowns whose height is outside
#' \code{[h_min, h_max]} are ignored, and a measured height
#' (\code{h_source = "mesuree"}) is never overwritten. A CHM-derived height
#' (\code{"mnh"}) is recomputed: a tree that no longer falls in a valid crown
#' gets \code{h_m = NA}, \code{h_source = "aucune"}.
#'
#' @param arbres sf POINT of trees, optionally with \code{h_m},
#'   \code{h_source} and \code{houppier_id}.
#' @param houppiers sf POLYGON of crowns with \code{houppier_id} and
#'   \code{h_max}, as returned by \code{\link{segment_houppiers}}.
#' @param h_min,h_max Admissible crown heights (m). Defaults 1 and 70.
#'
#' @return \code{arbres} with \code{h_m}, \code{h_source} and
#'   \code{houppier_id} filled in.
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @examples
#' library(sf)
#' crowns <- st_sf(houppier_id = 1:2, h_max = c(24.5, 31),
#'                 geometry = st_sfc(st_buffer(st_point(c(0, 0)), 3),
#'                                   st_buffer(st_point(c(4, 0)), 3)))
#' trees <- st_sf(tree_id = c("1", "2"),
#'                geometry = st_sfc(st_point(c(2, 0)), st_point(c(10, 0))))
#' affecter_hauteur_houppier(trees, crowns)
#'
#' @export
affecter_hauteur_houppier <- function(arbres, houppiers, h_min = 1, h_max = 70) {
  if (!inherits(arbres, "sf")) cli::cli_abort("{.arg arbres} must be an sf object.")
  if (!inherits(houppiers, "sf")) cli::cli_abort("{.arg houppiers} must be an sf object.")
  manquantes <- setdiff(c("houppier_id", "h_max"), names(houppiers))
  if (length(manquantes)) {
    cli::cli_abort("{.arg houppiers} is missing column{?s} {.val {manquantes}}.")
  }
  n <- nrow(arbres)
  h_m <- as.numeric(.iv_col(arbres, "h_m", NA_real_))
  h_source <- as.character(.iv_col(arbres, "h_source", NA_character_))
  houppier_id <- as.integer(.iv_col(arbres, "houppier_id", NA_integer_))

  valides <- houppiers[!is.na(houppiers$h_max) & houppiers$h_max >= h_min &
                         houppiers$h_max <= h_max, ]
  if (!is.na(sf::st_crs(arbres)) && !is.na(sf::st_crs(valides)) &&
      sf::st_crs(arbres) != sf::st_crs(valides)) {
    valides <- sf::st_transform(valides, sf::st_crs(arbres))
  }
  a_traiter <- which(is.na(h_source) | h_source != "mesuree")
  if (length(a_traiter)) {
    # st_intersects : un tronc sur le bord est dedans (st_within l'exclurait).
    contient <- if (nrow(valides)) {
      sf::st_intersects(sf::st_geometry(arbres)[a_traiter], sf::st_geometry(valides))
    } else {
      replicate(length(a_traiter), integer(0), simplify = FALSE)
    }
    for (k in seq_along(a_traiter)) {
      i <- a_traiter[k]
      cand <- contient[[k]]
      if (length(cand)) {
        meilleur <- cand[which.max(valides$h_max[cand])]
        h_m[i] <- valides$h_max[meilleur]
        h_source[i] <- "mnh"
        houppier_id[i] <- as.integer(valides$houppier_id[meilleur])
      } else {
        h_m[i] <- NA_real_
        h_source[i] <- "aucune"
        houppier_id[i] <- NA_integer_
      }
    }
  }
  arbres$h_m <- h_m
  arbres$h_source <- h_source
  arbres$houppier_id <- houppier_id
  arbres
}


# ---- Rapprochement provisoire -> définitif ----------------------------

# Affectation de coût minimal (méthode hongroise, potentiels), matrice
# rectangulaire complétée au carré par le coût `interdit`. Renvoie, pour
# chaque ligne, la colonne affectée (NA pour une colonne fictive).
.affectation_optimale <- function(cout, interdit) {
  n <- nrow(cout)
  m <- ncol(cout)
  k <- max(n, m)
  if (k == 0) return(integer(0))
  a <- matrix(interdit, k, k)
  a[seq_len(n), seq_len(m)] <- cout
  u <- numeric(k + 1)
  v <- numeric(k + 1)
  p <- integer(k + 1)   # p[j + 1] : ligne affectée à la colonne j (0 = libre)
  way <- integer(k + 1)
  for (i in seq_len(k)) {
    p[1] <- i
    j0 <- 0L
    minv <- rep(Inf, k + 1)
    used <- rep(FALSE, k + 1)
    repeat {
      used[j0 + 1] <- TRUE
      i0 <- p[j0 + 1]
      delta <- Inf
      j1 <- 0L
      for (j in seq_len(k)) {
        if (!used[j + 1]) {
          cur <- a[i0, j] - u[i0 + 1] - v[j + 1]
          if (cur < minv[j + 1]) {
            minv[j + 1] <- cur
            way[j + 1] <- j0
          }
          if (minv[j + 1] < delta) {
            delta <- minv[j + 1]
            j1 <- j
          }
        }
      }
      for (j in 0:k) {
        if (used[j + 1]) {
          u[p[j + 1] + 1] <- u[p[j + 1] + 1] + delta
          v[j + 1] <- v[j + 1] - delta
        } else {
          minv[j + 1] <- minv[j + 1] - delta
        }
      }
      j0 <- j1
      if (p[j0 + 1] == 0L) break
    }
    repeat {
      j1 <- way[j0 + 1]
      p[j0 + 1] <- p[j1 + 1]
      j0 <- j1
      if (j0 == 0L) break
    }
  }
  colonne <- rep(NA_integer_, k)
  for (j in seq_len(k)) if (p[j + 1] > 0) colonne[p[j + 1]] <- j
  colonne <- colonne[seq_len(n)]
  colonne[!is.na(colonne) & colonne > m] <- NA_integer_
  colonne
}

# uuid version 4 (RFC 4122), sans dépendance.
.uuid_v4 <- function() {
  b <- sample(0:255, 16, replace = TRUE)
  b[7] <- bitwOr(bitwAnd(b[7], 0x0f), 0x40)
  b[9] <- bitwOr(bitwAnd(b[9], 0x3f), 0x80)
  h <- sprintf("%02x", b)
  paste0(paste(h[1:4], collapse = ""), "-", paste(h[5:6], collapse = ""), "-",
         paste(h[7:8], collapse = ""), "-", paste(h[9:10], collapse = ""), "-",
         paste(h[11:16], collapse = ""))
}

# Arbres porteurs d'au moins un attribut saisi sur le terrain.
.iv_a_attributs_terrain <- function(df) {
  saisi <- Reduce(`|`, lapply(c("essence_arbre", "qualite", "notes", "photos"),
                              function(k) !.iv_vide(.iv_col(df, k, NA_character_))))
  statut <- as.character(.iv_col(df, "statut", NA_character_))
  # un diametre au ruban (schema 1.4.0) est une saisie de terrain
  ruban <- as.character(.iv_col(df, "dbh_source", NA_character_)) %in% "mesure"
  # origine et cepee_id (schema 1.8.0) sont donnes par l'operateur : jamais perdus
  origine <- as.character(.iv_col(df, "origine", NA_character_))
  cepee <- as.character(.iv_col(df, "cepee_id", NA_character_))
  saisi | (!.iv_vide(statut) & statut != "vivant") | ruban |
    (!.iv_vide(origine) & origine != "inconnue") | !.iv_vide(cepee)
}

# Schema 1.8.0 : valeurs par defaut a la lecture. Un GeoPackage 1.7.0 n'a pas
# les colonnes ; une tige a origine vide est `inconnue`, jamais rejetee.
.iv_normaliser_arbres <- function(arbres) {
  if (is.null(arbres)) return(arbres)
  o <- as.character(.iv_col(arbres, "origine", NA_character_))
  o[.iv_vide(o)] <- "inconnue"
  arbres$origine <- o
  arbres$cepee_id <- as.character(.iv_col(arbres, "cepee_id", NA_character_))
  sp <- as.character(.iv_col(arbres, "sous_placette", NA_character_))
  sp[.iv_vide(sp)] <- NA_character_
  arbres$sous_placette <- sp
  arbres
}

# Schema 1.8.0 : `objet` vide = inventaire, `coupe_recente` vide = inconnu.
.iv_normaliser_placettes <- function(placettes) {
  o <- as.character(.iv_col(placettes, "objet", NA_character_))
  o[.iv_vide(o)] <- "inventaire"
  placettes$objet <- o
  cr <- as.character(.iv_col(placettes, "coupe_recente", NA_character_))
  cr[.iv_vide(cr)] <- "inconnu"
  placettes$coupe_recente <- cr
  for (k in c("couvert_strate_1", "couvert_strate_2", "couvert_strate_3", "couvert_strate_4",
              "perches_relevees")) {
    if (!k %in% names(placettes)) placettes[[k]] <- NA_integer_
  }
  for (k in c("h_pot_m", "rayon_perches_m", "seuil_perches_cm")) {
    if (!k %in% names(placettes)) placettes[[k]] <- NA_real_
  }
  for (k in c("strate_bornes_m", "cloturee_le")) {
    if (!k %in% names(placettes)) placettes[[k]] <- NA_character_
  }
  placettes
}

# Placettes `calibration_lidar` a exclure de la calibration (schema 1.8.0) :
# non closes (`cloturee_le` vide), ou coupees depuis le vol LiDAR
# (`coupe_recente = "oui"`). Une placette peut cumuler les deux motifs.
.iv_calibration_exclues <- function(placettes) {
  vide <- data.frame(plot_id = character(0), motif = character(0), stringsAsFactors = FALSE)
  if (is.null(placettes) || !nrow(placettes)) return(vide)
  df <- sf::st_drop_geometry(placettes)
  cal <- as.character(.iv_col(df, "objet", NA_character_)) %in% "calibration_lidar"
  non_close <- cal & .iv_vide(.iv_col(df, "cloturee_le", NA))
  coupee <- cal & as.character(.iv_col(df, "coupe_recente", NA_character_)) %in% "oui"
  pid <- as.character(df$plot_id)
  out <- rbind(
    data.frame(plot_id = pid[non_close], motif = rep("calibration_non_close", sum(non_close)),
               stringsAsFactors = FALSE),
    data.frame(plot_id = pid[coupee], motif = rep("calibration_coupe_recente", sum(coupee)),
               stringsAsFactors = FALSE))
  out
}

# Table en x/y : un sf POINT perd sa géométrie au profit de colonnes x, y.
.iv_en_xy <- function(df, nom) {
  if (inherits(df, "sf")) {
    xy <- sf::st_coordinates(sf::st_geometry(df))
    df <- sf::st_drop_geometry(df)
    df$x <- xy[, 1]
    df$y <- xy[, 2]
  }
  df <- as.data.frame(df, stringsAsFactors = FALSE)
  if (!all(c("x", "y") %in% names(df))) {
    cli::cli_abort("{.arg {nom}} must be an sf POINT or carry {.val x} and {.val y} columns.")
  }
  df
}

#' Reconcile provisional and definitive trees of one plot
#'
#' Matches the provisional trees (phone, layer \code{arbres}) with the
#' definitive detections of the Groma server, for **one** plot, by an optimal
#' assignment (Hungarian method) on the horizontal position. Pairs farther
#' than \code{tolerance_m} are forbidden; the cost is the distance plus
#' \code{poids_dbh_m_par_cm} per cm of diameter difference, which breaks ties
#' between close candidates (a greedy match would lose trees).
#'
#' \itemize{
#'   \item Matched: field attributes kept (\code{essence_arbre}, \code{espece},
#'     \code{statut}, \code{qualite}, \code{notes}, \code{photos}, measured
#'     \code{h_m}, tape diameter: \code{dbh_cm} with
#'     \code{dbh_source = "mesure"}, schema 1.4.0); position, \code{dbh_cm}
#'     (unless taped), \code{methode} and CHM height updated; \code{definitif} if \code{essence_arbre} is filled in, else
#'     \code{a_completer}. A \code{faux_positif} stays so (alert
#'     \code{faux_positif_retrouve}). Alert \code{ecart_dbh} when the diameter
#'     gap exceeds \code{ecart_dbh_alerte_cm} \emph{and}
#'     \code{ecart_dbh_alerte_rel} of the smaller diameter.
#'   \item New (definitive without provisional): new \code{uuid},
#'     \code{statut = "vivant"}, \code{a_completer}.
#'   \item Provisional not found: \code{a_verifier}, attributes and position
#'     kept.
#'   \item Numbering recomputed with \code{\link{numeroter_arbres}} on the
#'     trees that are neither \code{a_verifier} nor \code{faux_positif}; the
#'     former number goes to \code{num_provisoire}. \code{a_verifier} trees
#'     get \code{V1, V2...}, \code{faux_positif} trees \code{F1, F2...} (by
#'     azimuth), so \code{tree_id} stays unique and non-empty.
#'   \item A tree that leaves the inventory once measured (outside the radius
#'     or under the threshold) is kept as \code{a_verifier} when it carries
#'     field attributes (a tape diameter counts) or was provisional, and
#'     dropped otherwise.
#' }
#' No field attribute is ever lost.
#'
#' @param provisoires sf POINT, or data.frame with \code{x}, \code{y}
#'   (Lambert-93): rows of the \code{arbres} layer of the plot (\code{uuid},
#'   \code{dbh_cm}, \code{tree_id} and field attributes).
#' @param definitifs sf POINT, or data.frame with \code{x}, \code{y}:
#'   definitive detections (\code{dbh_cm}, optional \code{h_m},
#'   \code{h_source}, \code{houppier_id}, \code{methode}).
#' @param centre Numeric \code{c(x, y)}: measured plot centre (Lambert-93).
#'   Or the \code{centres_mesures} rows of the plot (sf POINT, or data.frame
#'   with \code{x}, \code{y}): Groma adds a row at each measurement and never
#'   rewrites one, so the most recent (largest \code{fid}, else last row)
#'   is used.
#' @param convergence_deg Meridian convergence at the plot (degrees).
#' @param tolerance_m Maximal matching distance (m). Default 0.5.
#' @param rayon_m,seuil_diam_cm,unite_azimut,tolerance_deg Numbering
#'   parameters, see \code{\link{numeroter_arbres}}.
#' @param poids_dbh_m_par_cm Cost of 1 cm of diameter gap, in metres.
#'   Default 0.01.
#' @param ecart_dbh_alerte_cm,ecart_dbh_alerte_rel Diameter gap alert
#'   thresholds. Defaults 10 cm and 0.5.
#' @param generer_uuid Function returning a new uuid (for the new trees).
#'
#' @return A list with \code{arbres} (same class as \code{provisoires}),
#'   \code{apparies} (data.frame \code{uuid}, \code{definitif} = row of
#'   \code{definitifs}, \code{distance_m}), \code{nouveaux} and
#'   \code{non_retrouves} (uuids), \code{numeros_modifies} (data.frame
#'   \code{uuid}, \code{ancien}, \code{nouveau}) and \code{alertes}
#'   (data.frame \code{uuid}, \code{motif}, \code{dbh_provisoire},
#'   \code{dbh_definitif}).
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @examples
#' prov <- data.frame(uuid = c("u1", "u2"), plot_id = "P1", tree_id = c("1", "2"),
#'                    dbh_cm = c(30, 25), essence_arbre = c("hetre", NA),
#'                    etat_detection = "provisoire",
#'                    x = c(1000, 1003), y = c(2005, 2004))
#' def <- data.frame(x = c(1000.2, 1003.1), y = c(2005, 2004), dbh_cm = c(31, 24),
#'                   methode = "classique")
#' rapprocher_arbres(prov, def, centre = c(1000, 2000))$arbres
#'
#' @export
rapprocher_arbres <- function(provisoires, definitifs, centre,
                              convergence_deg = 0, tolerance_m = 0.5,
                              rayon_m = 15, seuil_diam_cm = 7.5,
                              unite_azimut = c("deg", "gr"), tolerance_deg = 1,
                              poids_dbh_m_par_cm = 0.01,
                              ecart_dbh_alerte_cm = 10, ecart_dbh_alerte_rel = 0.5,
                              generer_uuid = .uuid_v4) {
  unite_azimut <- match.arg(unite_azimut)
  if (is.data.frame(centre)) {
    if (!nrow(centre)) cli::cli_abort("{.arg centre} has no row.")
    if (inherits(centre, "sf") && inherits(provisoires, "sf")) {
      centre <- sf::st_transform(centre, sf::st_crs(provisoires))
    }
    rang <- if ("fid" %in% names(centre)) as.numeric(centre$fid) else seq_len(nrow(centre))
    rang[is.na(rang)] <- -Inf
    dernier <- .iv_en_xy(centre, "centre")[order(rang, seq_len(nrow(centre)))[nrow(centre)], ]
    centre <- c(dernier$x, dernier$y)
  }
  if (!is.numeric(centre) || length(centre) < 2L) {
    cli::cli_abort("{.arg centre} must be {.code c(x, y)} or the measured-centre rows of the plot.")
  }
  crs <- if (inherits(provisoires, "sf")) sf::st_crs(provisoires) else
    if (inherits(definitifs, "sf")) sf::st_crs(definitifs) else NULL
  rendre_sf <- inherits(provisoires, "sf")
  prov <- .iv_en_xy(provisoires, "provisoires")
  def <- .iv_en_xy(definitifs, "definitifs")
  if (nrow(prov) && (!"uuid" %in% names(prov) || any(.iv_vide(prov$uuid)) ||
                     anyDuplicated(prov$uuid))) {
    cli::cli_abort("{.arg provisoires} must carry a unique, non-empty {.val uuid}.")
  }
  interdit <- 1e9
  n_p <- nrow(prov)
  n_d <- nrow(def)
  dbh_p <- as.numeric(.iv_col(prov, "dbh_cm", NA_real_))
  dbh_d <- as.numeric(.iv_col(def, "dbh_cm", NA_real_))

  cout <- matrix(interdit, n_p, n_d)
  dist <- matrix(Inf, n_p, n_d)
  for (i in seq_len(n_p)) {
    dist[i, ] <- sqrt((prov$x[i] - def$x)^2 + (prov$y[i] - def$y)^2)
    ok <- dist[i, ] <= tolerance_m
    ddbh <- abs(ifelse(is.na(dbh_p[i]), 0, dbh_p[i]) - ifelse(is.na(dbh_d), 0, dbh_d))
    cout[i, ok] <- dist[i, ok] + poids_dbh_m_par_cm * ddbh[ok]
  }
  colonne <- if (n_p && n_d) .affectation_optimale(cout, interdit) else rep(NA_integer_, n_p)
  for (i in seq_len(n_p)) {
    if (!is.na(colonne[i]) && cout[i, colonne[i]] >= interdit) colonne[i] <- NA_integer_
  }

  alertes <- list()
  alerte <- function(uuid, motif, dp = NA_real_, dd = NA_real_) {
    alertes[[length(alertes) + 1L]] <<- data.frame(
      uuid = uuid, motif = motif, dbh_provisoire = dp, dbh_definitif = dd,
      stringsAsFactors = FALSE)
  }

  # Colonnes de sortie : celles des provisoires + celles produites ici.
  sortie <- prov
  for (col in c("num_provisoire", "methode", "h_m", "h_source", "houppier_id",
                "etat_detection", "statut", "plot_id", "tree_id")) {
    if (!col %in% names(sortie)) {
      sortie[[col]] <- if (col %in% c("h_m")) NA_real_ else
        if (col == "houppier_id") NA_integer_ else NA_character_
    }
  }
  tid <- as.character(sortie$tree_id)
  sortie$num_provisoire <- ifelse(!.iv_vide(tid), tid, as.character(sortie$num_provisoire))
  etat <- as.character(sortie$etat_detection)
  faux <- !is.na(etat) & etat == "faux_positif"
  a_essence <- !.iv_vide(.iv_col(sortie, "essence_arbre", NA_character_))
  mesuree <- !is.na(sortie$h_source) & sortie$h_source == "mesuree"
  # diametre au ruban (dbh_source = "mesure", schema 1.4.0) : jamais remplace
  ruban <- as.character(.iv_col(sortie, "dbh_source", NA_character_)) %in% "mesure"

  apparies <- data.frame(uuid = character(0), definitif = integer(0),
                         distance_m = numeric(0), stringsAsFactors = FALSE)
  for (i in which(!is.na(colonne))) {
    j <- colonne[i]
    sortie$x[i] <- def$x[j]
    sortie$y[i] <- def$y[j]
    if (!ruban[i]) sortie$dbh_cm[i] <- dbh_d[j]
    if ("methode" %in% names(def) && !is.na(def$methode[j])) sortie$methode[i] <- def$methode[j]
    if ("houppier_id" %in% names(def) && !is.na(def$houppier_id[j])) {
      sortie$houppier_id[i] <- as.integer(def$houppier_id[j])
    }
    # Hauteur MNH du serveur, jamais par-dessus une hauteur mesurée. Une
    # valeur absente (NA) laisse la hauteur provisoire en place.
    if (!mesuree[i] && "h_m" %in% names(def) && !is.na(def$h_m[j])) {
      sortie$h_m[i] <- def$h_m[j]
      hs <- if ("h_source" %in% names(def)) def$h_source[j] else NA_character_
      sortie$h_source[i] <- if (.iv_vide(hs)) "mnh" else hs
    }
    if (faux[i]) {
      alerte(prov$uuid[i], "faux_positif_retrouve")
    } else {
      sortie$etat_detection[i] <- if (a_essence[i]) "definitif" else "a_completer"
    }
    apparies <- rbind(apparies, data.frame(uuid = prov$uuid[i], definitif = j,
                                           distance_m = round(dist[i, j], 3),
                                           stringsAsFactors = FALSE))
    dp <- dbh_p[i]
    dd <- dbh_d[j]
    if (!is.na(dp) && !is.na(dd) && dp > 0 && dd > 0) {
      ecart <- abs(dp - dd)
      if (ecart > ecart_dbh_alerte_cm && ecart > ecart_dbh_alerte_rel * min(dp, dd)) {
        alerte(prov$uuid[i], "ecart_dbh", dp, dd)
      }
    }
  }
  non_retrouves <- prov$uuid[is.na(colonne)]
  sortie$etat_detection[is.na(colonne) & !faux] <- "a_verifier"

  # Nouveaux arbres : détections définitives sans provisoire.
  libres <- setdiff(seq_len(n_d), colonne)
  nouveaux <- character(0)
  if (length(libres)) {
    plot_def <- .iv_col(def, "plot_id", NA_character_)
    plot_defaut <- if (n_p) as.character(prov$plot_id[1] %||% NA) else NA_character_
    nv <- sortie[rep(NA_integer_, length(libres)), , drop = FALSE]
    rownames(nv) <- NULL
    nv$uuid <- vapply(seq_along(libres), function(k) as.character(generer_uuid()), "")
    nv$plot_id <- ifelse(is.na(plot_def[libres]), plot_defaut, plot_def[libres])
    nv$x <- def$x[libres]
    nv$y <- def$y[libres]
    nv$dbh_cm <- dbh_d[libres]
    h_def <- as.numeric(.iv_col(def, "h_m", NA_real_))[libres]
    nv$h_m <- h_def
    hs <- as.character(.iv_col(def, "h_source", NA_character_))[libres]
    nv$h_source <- ifelse(.iv_vide(hs), ifelse(is.na(h_def), "aucune", "mnh"), hs)
    nv$houppier_id <- as.integer(.iv_col(def, "houppier_id", NA_integer_))[libres]
    nv$statut <- "vivant"
    if ("dbh_source" %in% names(nv)) nv$dbh_source <- "estime"
    nv$methode <- as.character(.iv_col(def, "methode", NA_character_))[libres]
    nv$num_provisoire <- NA_character_
    nv$etat_detection <- "a_completer"
    nouveaux <- nv$uuid
    sortie <- rbind(sortie, nv)
  }

  # Renumérotation dans le repère du nord géographique.
  geo <- .offsets_geographiques(sortie$x - centre[1], sortie$y - centre[2], convergence_deg)
  sortie$distance_m <- round(sqrt(geo$x^2 + geo$y^2), 3)
  az <- (atan2(geo$x, geo$y) * 180 / pi) %% 360
  sortie$azimut <- round(if (unite_azimut == "gr") az / 0.9 else az, 4)

  cand <- which(!sortie$etat_detection %in% c("a_verifier", "faux_positif"))
  num <- numeroter_arbres(geo$x[cand], geo$y[cand], sortie$dbh_cm[cand], sortie$uuid[cand],
                          rayon_m = rayon_m, seuil_diam_cm = seuil_diam_cm,
                          unite_azimut = unite_azimut, tolerance_deg = tolerance_deg)
  retenu <- !is.na(num$tree_id)
  sortie$tree_id[cand[retenu]] <- num$tree_id[retenu]
  hors <- cand[!retenu]
  for (k in which(!retenu)) alerte(num$id[k], num$exclusion[k])
  sortie$etat_detection[hors] <- "a_verifier"
  # Un arbre qui sort de l'inventaire sans attribut terrain et sans passé
  # provisoire ne porte aucune information : il est abandonné.
  abandon <- hors[!.iv_a_attributs_terrain(sortie[hors, , drop = FALSE]) &
                    .iv_vide(sortie$num_provisoire[hors])]
  if (length(abandon)) {
    nouveaux <- setdiff(nouveaux, sortie$uuid[abandon])
    sortie <- sortie[-abandon, , drop = FALSE]
  }

  for (etat_suffixe in list(c("a_verifier", "V"), c("faux_positif", "F"))) {
    g <- which(sortie$etat_detection == etat_suffixe[1])
    g <- g[order(sortie$azimut[g], .rang_octets(sortie$uuid[g]))]
    sortie$tree_id[g] <- paste0(etat_suffixe[2], seq_along(g))
  }

  ancien <- sortie$num_provisoire
  modifie <- !.iv_vide(ancien) & ancien != sortie$tree_id
  numeros_modifies <- data.frame(uuid = sortie$uuid[modifie], ancien = ancien[modifie],
                                 nouveau = sortie$tree_id[modifie],
                                 stringsAsFactors = FALSE)
  rownames(sortie) <- NULL
  alertes <- if (length(alertes)) do.call(rbind, alertes) else
    data.frame(uuid = character(0), motif = character(0), dbh_provisoire = numeric(0),
               dbh_definitif = numeric(0), stringsAsFactors = FALSE)

  if (rendre_sf) {
    sortie <- sf::st_as_sf(sortie, coords = c("x", "y"), crs = crs, remove = FALSE)
  }
  list(arbres = sortie, apparies = apparies, nouveaux = nouveaux,
       non_retrouves = non_retrouves, numeros_modifies = numeros_modifies,
       alertes = alertes)
}


# ---- Validation -------------------------------------------------------

# Lecture d'un GeoPackage d'inventaire vidéo, ou passage d'une liste déjà lue.
.iv_lire <- function(gpkg) {
  if (is.list(gpkg) && !inherits(gpkg, "data.frame") && !is.null(gpkg$placettes)) {
    return(gpkg)
  }
  g <- import_qgis_gpkg(gpkg)
  couches <- sf::st_layers(gpkg)$name
  for (l in c("centres_mesures", "detections", "cibles")) {
    # fid lu : un centre n'est jamais réécrit, la plus grande valeur compte.
    g[[l]] <- if (l %in% couches) {
      sf::st_read(gpkg, layer = l, quiet = TRUE, fid_column_name = "fid")
    } else NULL
  }
  g
}

# Placettes dont le centre retenu (le plus recent) a ete mesure au GNSS du
# telephone (schema 1.6.0) : plot_id et precision_h_m.
.iv_centres_telephone <- function(centres) {
  vide <- data.frame(plot_id = character(0), precision_h_m = numeric(0))
  if (is.null(centres) || !nrow(centres) || !"qualite_gnss" %in% names(centres)) return(vide)
  d <- .iv_derniers_centres(centres)
  d <- d[as.character(d$qualite_gnss) %in% "telephone", , drop = FALSE]
  if (!nrow(d)) return(vide)
  data.frame(plot_id = as.character(d$plot_id),
             precision_h_m = as.numeric(.iv_col(d, "precision_h_m", NA_real_)),
             stringsAsFactors = FALSE)
}

# Centre mesuré le plus récent de chaque placette : Groma ajoute une ligne à
# chaque mesure (plus grand fid, sinon dernière ligne). Renvoie les lignes
# retenues, une par plot_id.
.iv_derniers_centres <- function(centres) {
  if (is.null(centres) || !nrow(centres) || !"plot_id" %in% names(centres)) return(centres)
  rang <- if ("fid" %in% names(centres)) as.numeric(centres$fid) else seq_len(nrow(centres))
  rang[is.na(rang)] <- -Inf
  ordre <- order(as.character(centres$plot_id), rang, seq_len(nrow(centres)))
  ordre <- ordre[!duplicated(as.character(centres$plot_id[ordre]), fromLast = TRUE)]
  centres[sort(ordre), ]
}

#' Validate a video inventory
#'
#' Runs \code{\link{validate_field_data}} with \code{dbh_max_cm = Inf} and
#' \code{dbh_alerte_cm = 200} (any diameter accepted, flagged above 2 m), on
#' the trees that are not \code{faux_positif}, then the video-specific checks:
#' \code{tree_id} unique and non-empty, \code{uuid} unique and non-empty,
#' domains of \code{etat_detection}, \code{h_source}, \code{methode},
#' \code{essence_arbre} and \code{dbh_source} (trees), \code{qualite_gnss}
#' (measured centres) and \code{source_azimut} (targets), and, when \code{plan} is given, sampling-design
#' columns and plot positions identical to the original plan.
#'
#' The read-only layers \code{parcelles}, \code{ugf} and \code{projet}
#' (schema 1.2.0) are not checked. A plot may have several rows in
#' \code{centres_mesures} (Groma never rewrites a centre): this is reported
#' as an information (\code{severity = "info"} in \code{warnings}), the most
#' recent centre being the one used. A plot whose centre was measured with
#' the phone GNSS (\code{qualite_gnss = "telephone"}, schema 1.6.0) gets a
#' warning with its \code{precision_h_m}: the whole plot may be shifted by a
#' few metres.
#'
#' @param gpkg Path to \code{inventaire_video.gpkg}, or a list with
#'   \code{placettes} and \code{arbres} (as returned by
#'   \code{\link{import_qgis_gpkg}}).
#' @param plan Optional sf of the original placettes (sampling plan).
#' @param region Character. Species region. Default \code{"BFC"}.
#'
#' @return A list with \code{ok}, \code{errors} and \code{warnings}, as
#'   \code{\link{validate_field_data}}, and \code{dbh_ruban}: a data.frame,
#'   one row per plot, \code{plot_id}, \code{n_arbres} (trees, false
#'   positives excluded), \code{n_ruban} (trees with \code{dbh_source =
#'   "mesure"}, diameter taped) and \code{part_ruban} (their share);
#'   \code{n_ruban} and \code{part_ruban} are \code{NA} when the project has
#'   no \code{dbh_source} column (before schema 1.4.0).
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @export
valider_inventaire_video <- function(gpkg, plan = NULL, region = "BFC") {
  g <- .iv_lire(gpkg)
  placettes <- g$placettes
  arbres <- g$arbres
  if (!is.null(arbres) && nrow(arbres) && "etat_detection" %in% names(arbres)) {
    arbres <- arbres[is.na(arbres$etat_detection) | arbres$etat_detection != "faux_positif", ]
  }
  v <- validate_field_data(placettes, arbres, region = region,
                           dbh_max_cm = Inf, dbh_alerte_cm = 200)
  issues <- list()
  dom <- attr(schema_inventaire_video(), "domaines")

  if (!is.null(arbres) && nrow(arbres)) {
    df <- sf::st_drop_geometry(arbres)
    pid <- as.character(.iv_col(df, "plot_id", NA_character_))
    tid <- as.character(.iv_col(df, "tree_id", NA_character_))
    uuid <- as.character(.iv_col(df, "uuid", NA_character_))
    sans_uuid <- which(.iv_vide(uuid))
    if (length(sans_uuid)) {
      issues <- c(issues, list(.mk_issue(plot_id = pid[sans_uuid], tree_id = tid[sans_uuid],
                                         field = "uuid", issue = "uuid is missing.")))
    }
    dup <- which(duplicated(uuid) & !.iv_vide(uuid))
    if (length(dup)) {
      issues <- c(issues, list(.mk_issue(plot_id = pid[dup], tree_id = tid[dup],
                                         field = "uuid", issue = "Duplicate uuid.")))
    }
    domaines <- list(etat_detection = dom$etat_detection, h_source = dom$h_source,
                     methode = dom$methode, essence_arbre = .iv_essences()$code,
                     dbh_source = dom$dbh_source, origine = dom$origine_tige,
                     sous_placette = dom$sous_placette)
    for (col in names(domaines)) {
      val <- as.character(.iv_col(df, col, NA_character_))
      bad <- which(!.iv_vide(val) & !val %in% domaines[[col]])
      if (length(bad)) {
        issues <- c(issues, list(.mk_issue(plot_id = pid[bad], tree_id = tid[bad], field = col,
                                           issue = sprintf("Value not in the %s domain.", col))))
      }
    }
  }

  if (!is.null(plan)) {
    plan <- sf::st_transform(plan, sf::st_crs(placettes))
    idx <- match(placettes$plot_id, plan$plot_id)
    absents <- which(is.na(idx))
    if (length(absents)) {
      issues <- c(issues, list(.mk_issue(plot_id = as.character(placettes$plot_id[absents]),
                                         field = "plot_id",
                                         issue = "Plot not in the sampling plan.")))
    }
    ok <- which(!is.na(idx))
    for (col in intersect(.placette_design_columns, names(plan))) {
      a <- .iv_col(placettes, col)[ok]
      b <- plan[[col]][idx[ok]]
      diff <- if (is.numeric(a) && is.numeric(b)) {
        !(is.na(a) & is.na(b)) & (is.na(a) | is.na(b) | abs(a - b) > 1e-9)
      } else {
        !(is.na(a) & is.na(b)) & (is.na(a) | is.na(b) | as.character(a) != as.character(b))
      }
      if (any(diff)) {
        issues <- c(issues, list(.mk_issue(plot_id = as.character(placettes$plot_id[ok][diff]),
                                           field = col,
                                           issue = "Sampling-design column modified.")))
      }
    }
    if (length(ok)) {
      ecart <- sqrt(rowSums((sf::st_coordinates(placettes)[ok, 1:2, drop = FALSE] -
                               sf::st_coordinates(plan)[idx[ok], 1:2, drop = FALSE])^2))
      bouge <- ecart > 0.01
      if (any(bouge)) {
        issues <- c(issues, list(.mk_issue(plot_id = as.character(placettes$plot_id[ok][bouge]),
                                           field = "geom",
                                           issue = "Planned plot position modified.")))
      }
    }
  }

  # Domaines des centres (qualite_gnss) et des cibles (source_azimut)
  for (cd in list(list(g$centres_mesures, "qualite_gnss"), list(g$cibles, "source_azimut"))) {
    t <- cd[[1]]
    if (is.null(t) || !nrow(t) || !cd[[2]] %in% names(t)) next
    val <- as.character(t[[cd[[2]]]])
    bad <- which(!.iv_vide(val) & !val %in% dom[[cd[[2]]]])
    if (length(bad)) {
      issues <- c(issues, list(.mk_issue(
        plot_id = as.character(.iv_col(t, "plot_id", NA_character_))[bad], field = cd[[2]],
        issue = sprintf("Value not in the %s domain.", cd[[2]]))))
    }
  }

  warnings <- v$warnings
  centres <- g$centres_mesures
  tel <- .iv_centres_telephone(centres)
  if (nrow(tel)) {
    warnings <- rbind(warnings, .mk_issue(
      plot_id = tel$plot_id, field = "qualite_gnss",
      issue = sprintf("Centre measured with the phone GNSS (precision %s m): the whole plot may be shifted by a few metres.",
                      ifelse(is.na(tel$precision_h_m), "unknown",
                             format(round(tel$precision_h_m, 1), nsmall = 1))),
      severity = "warning"))
  }
  if (!is.null(centres) && nrow(centres) && "plot_id" %in% names(centres)) {
    n <- table(as.character(centres$plot_id))
    multi <- names(n)[n > 1]
    if (length(multi)) {
      warnings <- rbind(warnings, .mk_issue(
        plot_id = multi, field = "centres_mesures",
        issue = sprintf("%d measured centres; the most recent is used.", as.integer(n[multi])),
        severity = "info"))
    }
  }

  errors <- if (length(issues)) rbind(v$errors, do.call(rbind, issues)) else v$errors
  list(ok = nrow(errors) == 0, errors = errors, warnings = warnings,
       dbh_ruban = .iv_part_ruban(arbres))
}

# Part des arbres mesures au ruban (dbh_source = "mesure", schema 1.4.0) par
# placette, faux positifs deja retires. Sans colonne dbh_source (projet
# anterieur), n_ruban et part_ruban sont NA : inconnu, pas zero.
.iv_part_ruban <- function(arbres) {
  vide <- data.frame(plot_id = character(), n_arbres = integer(), n_ruban = integer(),
                     part_ruban = numeric(), stringsAsFactors = FALSE)
  if (is.null(arbres) || !nrow(arbres) || !"plot_id" %in% names(arbres)) return(vide)
  df <- sf::st_drop_geometry(arbres)
  pid <- as.character(df$plot_id)
  connu <- "dbh_source" %in% names(df)
  ruban <- if (connu) as.character(df$dbh_source) %in% "mesure" else rep(NA, nrow(df))
  plots <- sort(unique(pid[!is.na(pid)]))
  n <- vapply(plots, function(p) sum(pid %in% p), integer(1))
  r <- vapply(plots, function(p) if (connu) sum(ruban[pid %in% p]) else NA_integer_, integer(1))
  data.frame(plot_id = plots, n_arbres = unname(n), n_ruban = unname(r),
             part_ruban = unname(r / n), stringsAsFactors = FALSE)
}


# ---- Création du projet de terrain ------------------------------------

# Pente (%) et exposition par plan ajusté sur le MNT dans le rayon ;
# recouvrement = part des cellules du MNH au-dessus de 2 m.
.iv_topographie <- function(mnt, mnh, centre, rayon_m) {
  res <- list(pente_pct = NA_real_, exposition = NA_character_, recouvrement_pct = NA_real_)
  dans_rayon <- function(r) {
    xyz <- terra::as.data.frame(r, xy = TRUE, na.rm = TRUE)
    names(xyz)[3] <- "z"
    xyz[sqrt((xyz$x - centre[1])^2 + (xyz$y - centre[2])^2) <= rayon_m, , drop = FALSE]
  }
  if (!is.null(mnt)) {
    xyz <- dans_rayon(mnt)
    if (nrow(xyz) >= 3) {
      cf <- stats::coef(stats::lm(z ~ x + y, data = xyz))
      a <- unname(cf["x"])
      b <- unname(cf["y"])
      res$pente_pct <- 100 * sqrt(a^2 + b^2)
      res$exposition <- if (res$pente_pct < 5) "flat" else {
        # Exposition = direction de la plus grande pente descendante.
        az <- (atan2(-a, -b) * 180 / pi) %% 360
        c("N", "NE", "E", "SE", "S", "SW", "W", "NW")[(floor((az + 22.5) / 45) %% 8) + 1]
      }
    }
  }
  if (!is.null(mnh)) {
    xyz <- dans_rayon(mnh)
    if (nrow(xyz)) res$recouvrement_pct <- 100 * mean(xyz$z > 2)
  }
  res
}

# Découpe d'un raster sur l'emprise de la placette, rééchantillonné à 0,5 m.
.iv_decouper <- function(r, zone, resolution = 0.5) {
  if (!inherits(r, "SpatRaster")) r <- terra::rast(r)
  if (!terra::same.crs(r, "EPSG:2154")) {
    r <- terra::project(r, "EPSG:2154")
  }
  e <- terra::ext(terra::vect(zone))
  gabarit <- terra::rast(e, resolution = resolution, crs = "EPSG:2154")
  terra::resample(terra::crop(r[[1]], e, snap = "out"), gabarit, method = "bilinear")
}

.iv_ecrire_tif <- function(r, chemin) {
  names(r) <- tools::file_path_sans_ext(basename(chemin))
  terra::writeRaster(r, chemin, overwrite = TRUE, datatype = "FLT4S", NAflag = -9999,
                     gdal = c("COMPRESS=DEFLATE", "PREDICTOR=1", "TILED=NO"))
}

# Couche sf (éventuellement vide) conforme aux descripteurs du schéma ;
# data.frame pour une table sans géométrie (`projet`), dont les dates restent
# en texte comme chez Groma.
.iv_conformer <- function(x, champs, geometrie, crs = 2154) {
  if (is.null(geometrie)) {
    noms <- vapply(champs, `[[`, character(1), "name")
    df <- if (is.null(x)) list() else as.list(x)
    n <- if (is.null(x)) 0L else nrow(as.data.frame(x))
    out <- lapply(champs, function(f) {
      v <- df[[f$name]] %||% rep(NA, n)
      switch(f$type, integer = as.integer(v), double = as.numeric(v), as.character(v))
    })
    names(out) <- noms
    return(as.data.frame(out, stringsAsFactors = FALSE))
  }
  if (is.null(x) || !nrow(x)) {
    return(empty_sf_from_schema(champs, crs = crs, geometry_type = geometrie))
  }
  if (identical(geometrie, "MULTIPOLYGON")) {
    x <- sf::st_cast(sf::st_transform(x, crs), "MULTIPOLYGON", warn = FALSE)
  }
  typer <- function(v, type) {
    switch(type,
      character = as.character(v),
      integer = as.integer(v),
      double = as.numeric(v),
      datetime = if (inherits(v, "POSIXct")) v else as.POSIXct(v, tz = "UTC"),
      v)
  }
  df <- sf::st_drop_geometry(x)
  out <- lapply(champs, function(f) {
    v <- if (f$name %in% names(df)) df[[f$name]] else rep(NA, nrow(df))
    if (all(is.na(v)) && !is.null(f$default)) v <- rep(f$default, nrow(df))
    typer(v, f$type)
  })
  names(out) <- vapply(champs, `[[`, character(1), "name")
  out <- as.data.frame(out, stringsAsFactors = FALSE)
  out$geometry <- sf::st_geometry(x)
  sf::st_sf(out, sf_column_name = "geometry", crs = crs)
}

.iv_ecrire_couche <- function(x, gpkg, couche, index_spatial) {
  if (!inherits(x, "sf")) {
    # Table GeoPackage « attributes » (non spatiale).
    sf::st_write(x, gpkg, layer = couche, layer_options = "FID=fid",
                 quiet = TRUE, append = FALSE, delete_layer = TRUE)
    return(invisible(gpkg))
  }
  opts <- c(paste0("SPATIAL_INDEX=", if (index_spatial) "YES" else "NO"),
            "GEOMETRY_NAME=geom", "FID=fid")
  sf::st_write(x, gpkg, layer = couche, layer_options = opts,
               quiet = TRUE, append = FALSE, delete_layer = TRUE)
}

# ---- Projet nemetonshiny -> tables projet, parcelles, ugf (schéma 1.2.0) --

# Lecture d'une source facultative : une erreur n'empêche jamais la création.
.iv_essayer <- function(quoi, expr) {
  tryCatch(expr, error = function(e) {
    cli::cli_warn("{quoi} not read from the project: {conditionMessage(e)}")
    NULL
  })
}

# Couche `parcelles` : copie de data/parcels.gpkg.
.iv_parcelles_projet <- function(data) {
  f <- file.path(data, "parcels.gpkg")
  if (!file.exists(f)) return(NULL)
  p <- sf::st_read(f, quiet = TRUE)
  if (!nrow(p) || is.na(sf::st_crs(p)) || !"id" %in% names(p)) return(NULL)
  p <- sf::st_transform(p, 2154)
  out <- data.frame(idu = as.character(p$id),
                    commune = as.character(.iv_col(p, "commune", NA_character_)),
                    section = as.character(.iv_col(p, "section", NA_character_)),
                    numero = as.character(.iv_col(p, "numero", NA_character_)),
                    contenance_m2 = as.numeric(.iv_col(p, "contenance", NA_real_)),
                    stringsAsFactors = FALSE)
  sf::st_sf(out, geometry = sf::st_geometry(p))
}

# Couche `ugf` : ténements fusionnés par ug_id, attributs de data/ugs.json.
.iv_ugf_projet <- function(data) {
  f <- file.path(data, "tenements.gpkg")
  if (!file.exists(f)) return(NULL)
  t <- sf::st_read(f, quiet = TRUE)
  if (!nrow(t) || is.na(sf::st_crs(t)) || !"ug_id" %in% names(t)) return(NULL)
  t <- t[!is.na(t$ug_id), ]
  # Reprojection puis make_valid (make_valid sur 4326 déplace les sommets).
  t <- sf::st_make_valid(sf::st_transform(t, 2154))
  ids <- unique(as.character(t$ug_id))
  surf <- as.numeric(.iv_col(t, "surface_m2", NA_real_))
  geom <- do.call(c, lapply(ids, function(id) {
    sf::st_union(sf::st_geometry(t)[as.character(t$ug_id) == id])
  }))
  ug <- data.frame(ug_id = ids, stringsAsFactors = FALSE)
  ug$surface_m2 <- vapply(ids, function(id) {
    v <- surf[as.character(t$ug_id) == id]
    if (all(is.na(v))) NA_real_ else sum(v, na.rm = TRUE)
  }, numeric(1), USE.NAMES = FALSE)
  fj <- file.path(data, "ugs.json")
  a <- if (file.exists(fj)) as.data.frame(jsonlite::fromJSON(fj), stringsAsFactors = FALSE) else NULL
  noms <- c(label = "libelle", groupe = "groupe", onf_foret_nom = "foret",
            onf_parcelle = "parcelle_onf")
  idx <- if (!is.null(a) && "ug_id" %in% names(a)) match(ug$ug_id, as.character(a$ug_id)) else NA
  for (k in names(noms)) {
    ug[[noms[[k]]]] <- if (!is.null(a) && k %in% names(a)) as.character(a[[k]])[idx] else NA_character_
  }
  # Ordre naturel des numéros ONF, sinon du suffixe numérique de ug_id.
  onf <- suppressWarnings(as.numeric(ug$parcelle_onf))
  rang <- suppressWarnings(as.numeric(sub(".*?(\\d+)$", "\\1",
                                          ifelse(grepl("\\d$", ug$ug_id), ug$ug_id, NA))))
  ordre <- order(onf, rang, ug$ug_id, na.last = TRUE)
  sf::st_sf(ug[ordre, , drop = FALSE], geometry = sf::st_sfc(geom[ordre], crs = 2154))
}

# Ligne de la table `projet`.
.iv_ligne_projet <- function(project_path, placettes, parcelles) {
  data <- file.path(project_path, "data")
  fm <- file.path(project_path, "metadata.json")
  m <- if (file.exists(fm)) jsonlite::fromJSON(fm, simplifyVector = TRUE) else list()
  texte <- function(v) if (is.null(v) || !length(v) || is.na(v[1]) || !nzchar(v[1])) NA_character_ else as.character(v[1])
  entier <- function(v) if (is.null(v) || !length(v)) NA_integer_ else as.integer(v[1])
  type <- as.character(.iv_col(placettes, "type", NA_character_))
  rempl <- sum(!is.na(type) & type == "Over")
  bb <- sf::st_bbox(sf::st_transform(placettes, 4326))
  nb <- function(v) as.character(round(unname(v), 6))
  coin <- function(x, y) paste(nb(x), nb(y))
  emprise <- sprintf("POLYGON ((%s, %s, %s, %s, %s))",
                     coin(bb["xmax"], bb["ymin"]), coin(bb["xmax"], bb["ymax"]),
                     coin(bb["xmin"], bb["ymax"]), coin(bb["xmin"], bb["ymin"]),
                     coin(bb["xmax"], bb["ymin"]))
  ligne <- list(
    projet_id = texte(m$id),
    projet_nom = texte(m$name),
    description = texte(m$description),
    proprietaire = texte(m$owner),
    communes = NA_character_,
    surface_zone_ha = NA_real_,
    surface_cadastre_ha = NA_real_,
    nb_parcelles = entier(m$parcels_count),
    nb_ug = entier(m$ug_count),
    nb_placettes_base = nrow(placettes) - rempl,
    nb_placettes_rempl = rempl,
    plan_genere_le = texte(m$samples_generated_at),
    prepare_le = format(Sys.time(), "%Y-%m-%d %H:%M:%S"),
    prepare_par = paste("nemeton", as.character(utils::packageVersion("nemeton"))),
    emprise = emprise
  )
  if (is.na(ligne$projet_id)) ligne$projet_id <- basename(normalizePath(project_path, mustWork = FALSE))
  if (is.na(ligne$projet_nom)) ligne$projet_nom <- ligne$projet_id
  if (!is.null(parcelles) && nrow(parcelles)) {
    ligne$surface_zone_ha <- round(sum(as.numeric(sf::st_area(parcelles))) / 1e4, 2)
    if (any(!is.na(parcelles$contenance_m2))) {
      ligne$surface_cadastre_ha <- round(sum(parcelles$contenance_m2, na.rm = TRUE) / 1e4, 2)
    }
    codes <- sort(unique(stats::na.omit(parcelles$commune)))
    if (length(codes)) {
      fc <- file.path(data, "commune.gpkg")
      noms <- if (file.exists(fc)) .iv_essayer("Commune names", {
        cm <- sf::st_drop_geometry(sf::st_read(fc, quiet = TRUE))
        if (all(c("code", "nom") %in% names(cm))) stats::setNames(as.character(cm$nom), as.character(cm$code))
      }) else NULL
      lib <- ifelse(codes %in% names(noms), sprintf("%s (%s)", noms[codes], codes), codes)
      ligne$communes <- paste(lib, collapse = ", ")
    }
  }
  as.data.frame(ligne, stringsAsFactors = FALSE)
}

# Les trois tables de la carte et de la liste des projets de Groma, depuis le
# dossier d'un projet nemetonshiny ; NULL (tables vides) sans dossier.
.iv_sources_projet <- function(project_path, placettes) {
  if (is.null(project_path) || !dir.exists(project_path)) {
    return(list(projet = NULL, parcelles = NULL, ugf = NULL))
  }
  data <- file.path(project_path, "data")
  parcelles <- .iv_essayer("Parcels (data/parcels.gpkg)", .iv_parcelles_projet(data))
  ugf <- .iv_essayer("Management units (data/tenements.gpkg)", .iv_ugf_projet(data))
  projet <- .iv_essayer("Project row (metadata.json)",
                        .iv_ligne_projet(project_path, placettes, parcelles))
  list(projet = projet, parcelles = parcelles, ugf = ugf)
}

# Instructions de declencheurs.sql, une à la fois (les corps BEGIN ... END
# contiennent eux-mêmes des points-virgules).
.iv_instructions_sql <- function(chemin = .iv_fichier("declencheurs.sql")) {
  lignes <- readLines(chemin, encoding = "UTF-8", warn = FALSE)
  lignes <- lignes[!grepl("^\\s*--", lignes)]
  sql <- paste(lignes, collapse = "\n")
  morceaux <- trimws(strsplit(sql, "(?<=END;)", perl = TRUE)[[1]])
  morceaux[nzchar(morceaux)]
}

.iv_poser_declencheurs <- function(gpkg) {
  con <- DBI::dbConnect(RSQLite::SQLite(), gpkg)
  on.exit(DBI::dbDisconnect(con), add = TRUE)
  for (instr in .iv_instructions_sql()) DBI::dbExecute(con, instr)
  invisible(gpkg)
}

# Projet QGIS / QField écrit dans `stage`, puis zippé en `.qgz` avec le
# GeoPackage et les rasters. `subset_arbres` filtre l'affichage de la couche
# `arbres` (expression QGIS), sans toucher aux données du GeoPackage.
.iv_empaqueter <- function(stage, gpkg_rel, rasters, schema, bbox, project_name,
                           qgz_path, subset_arbres = NULL, projet_nom = NA_character_) {
  geoms <- c(POINT = "Point", POLYGON = "Polygon", MULTIPOLYGON = "Polygon")
  # Le plugin Groma trouve les couches par leur nom : nom de couche QGIS =
  # nom de table. Il ajoute des entités à `detections` et `centres_mesures`
  # et lit `projet` : aucune n'est verrouillée au niveau du projet (les
  # champs de `detections` restent en lecture seule dans les formulaires).
  ajout_plugin <- c("projet", "detections", "centres_mesures", "arbres")
  # Symbologie Marculus (R/inventaire_video_symbologie.R) : une couleur par
  # forêt de `ugf`, lue dans le GeoPackage.
  forets <- tryCatch({
    u <- sf::st_read(file.path(stage, gpkg_rel), layer = "ugf", quiet = TRUE)
    sort(unique(stats::na.omit(as.character(u$foret))))
  }, error = function(e) character(0))
  # Ordre d'affichage, du haut vers le bas (celui de la carte de Groma).
  ordre <- c("detections", "arbres", "cibles", "centres_mesures", "placettes",
             "houppiers", "parcelles", "ugf", "projet")
  noms <- c(intersect(ordre, names(schema)), setdiff(names(schema), ordre))
  couches <- lapply(noms, function(couche) {
    champs <- schema[[couche]]
    g <- attr(champs, "geometrie")
    style <- .iv_style_couche(couche, forets)
    list(id = paste0(couche, "_01"), name = couche,
         gpkg_rel = gpkg_rel, layername = couche,
         geometry = if (is.null(g)) "No geometry" else unname(geoms[g]), schema = champs,
         bbox = bbox, renderer = style$renderer, labeling = style$labeling,
         readonly = attr(champs, "lecture_seule") && !couche %in% ajout_plugin,
         subset = if (couche == "arbres") subset_arbres else NULL,
         checked = !couche %in% .IV_MASQUEES, group = "Inventaire")
  })
  couches <- c(couches, lapply(rasters, function(f) {
    list(type = "raster", id = gsub("[^A-Za-z0-9_]", "_", tools::file_path_sans_ext(basename(f))),
         name = tools::file_path_sans_ext(basename(f)), source = f, bbox = bbox,
         group = "Rasters des placettes")
  }))
  # Fonds de carte sous toutes les couches : Plan IGN seul affiché.
  couches <- c(couches, lapply(.iv_fonds(), function(f) {
    list(type = "raster", provider = "wms", id = gsub("[^A-Za-z0-9]", "_", f$nom),
         name = f$nom, source = f$source, checked = f$visible, attribution = f$attribution,
         group = "Fonds de carte")
  }))
  # Légende en trois groupes (brief Groma 2026-10-17) : les centaines de
  # rasters MNT/MNH des placettes, repliés et décochés, ne noient plus la
  # légende. Un groupe décoché masque ses couches sans changer leur état.
  groupes <- list(
    list(name = "Inventaire", checked = TRUE, expanded = TRUE),
    list(name = "Rasters des placettes", checked = FALSE, expanded = FALSE),
    list(name = "Fonds de carte", checked = TRUE, expanded = FALSE))
  qgs_rel <- paste0(project_name, ".qgs")
  titre <- if (is.na(projet_nom) || !nzchar(projet_nom)) "Inventaire vid\u00e9o" else
    paste("Inventaire vid\u00e9o \u2014", projet_nom)
  writeLines(enc2utf8(.build_qgs_xml(couches, crs = 2154, project_name = project_name,
                                     title = titre, view_extent = bbox, groups = groupes)),
             file.path(stage, qgs_rel), useBytes = TRUE)

  fichiers <- c(qgs_rel, gpkg_rel, rasters)
  zip_rc <- NA_integer_
  tryCatch(
    .atomic_write(qgz_path, function(tmp) {
      withr::with_dir(stage, {
        zip_rc <<- utils::zip(zipfile = tmp, files = fichiers, flags = "-q -X -n .tif",
                              zip = Sys.getenv("R_ZIPCMD", "zip"))
      })
      if (!identical(as.integer(zip_rc), 0L)) unlink(tmp)
    }),
    error = function(e) {
      cli::cli_abort("Failed to build {.path {qgz_path}} (zip return code {zip_rc}).",
                     parent = e)
    }
  )
  # Plugin de projet Groma : à côté du .qgz, jamais dedans (QField le cherche
  # sur le disque sous le nom du projet). Copie conforme, propriété de groma.
  plugin <- sub("\\.qgz$", ".qml", qgz_path)
  if (!file.copy(.iv_fichier("inventaire_video.qml"), plugin, overwrite = TRUE)) {
    cli::cli_abort("Failed to write the QField plugin {.path {plugin}}.")
  }
  .iv_dossier_projet(stage, c(qgs_rel, gpkg_rel, rasters), .iv_dossier_de(qgz_path), plugin)
  invisible(qgz_path)
}

# Dossier `<project_name>/` à côté du `.qgz` : le même projet, ouvrable tel
# quel. QGIS résout `./inventaire_video.gpkg` depuis le dossier du `.qgz`, pas
# dans l'archive : un `.qgz` ouvert seul a toutes ses couches introuvables
# (brief Groma 2026-10-17). Les chemins `attachment:` rendraient le `.qgz`
# autonome, mais les saisies iraient dans sa copie décompressée ; le dossier
# porte le GeoPackage que QGIS et QField éditent. Le `.qgz` reste inchangé
# (le serveur Groma et l'application y lisent `inventaire_video.gpkg`).
# Sert aussi à create_qgis_project() (sans plugin).
.iv_dossier_de <- function(qgz_path) sub("\\.qgz$", "", qgz_path)

.iv_dossier_projet <- function(stage, fichiers, dossier, plugin = NULL) {
  .iv_dossier_remplacable(dossier)
  # Construit à côté puis substitué, pour ne pas laisser un dossier à moitié
  # copié si une copie échoue.
  tmp <- tempfile(paste0(basename(dossier), "_"), tmpdir = dirname(dossier))
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  for (f in c(fichiers, if (!is.null(plugin)) basename(plugin))) {
    src <- if (!is.null(plugin) && identical(f, basename(plugin))) plugin else file.path(stage, f)
    dir.create(file.path(tmp, dirname(f)), showWarnings = FALSE, recursive = TRUE)
    if (!file.copy(src, file.path(tmp, f))) {
      cli::cli_abort("Failed to write {.path {file.path(dossier, f)}}.")
    }
  }
  unlink(dossier, recursive = TRUE)
  if (!file.rename(tmp, dossier)) {
    cli::cli_abort("Failed to write the project folder {.path {dossier}}.")
  }
  invisible(dossier)
}

# Un dossier homonyme n'est remplacé que s'il est vide ou porte déjà
# `<nom>.qgs` (un projet écrit ici) : jamais un dossier de l'utilisateur qui
# aurait le nom du projet.
.iv_dossier_remplacable <- function(dossier) {
  if (!dir.exists(dossier)) return(invisible(TRUE))
  contenu <- list.files(dossier, all.files = TRUE, no.. = TRUE)
  if (length(contenu) && !file.exists(file.path(dossier, paste0(basename(dossier), ".qgs")))) {
    cli::cli_abort(c("{.path {dossier}} exists and is not a project folder written by nemeton.",
                     i = "Move it, or choose another {.arg output_dir} or {.arg project_name}."))
  }
  invisible(TRUE)
}

# Refus d'écraser le `.qgz` ou son dossier sans `overwrite`, ou un dossier
# homonyme qui n'est pas un projet (vérifié avant tout calcul).
.iv_verifier_sortie <- function(qgz_path, overwrite) {
  dossier <- .iv_dossier_de(qgz_path)
  if (!overwrite && (file.exists(qgz_path) || dir.exists(dossier))) {
    cli::cli_abort("{.path {qgz_path}} or {.path {dossier}} already exists (overwrite = FALSE).")
  }
  .iv_dossier_remplacable(dossier)
  invisible(TRUE)
}

#' Create the video inventory field project
#'
#' Builds \code{inventaire_video.gpkg} (layers \code{placettes},
#' \code{centres_mesures}, \code{cibles}, \code{arbres}, \code{detections},
#' \code{houppiers}, and the read-only \code{parcelles}, \code{ugf} and
#' \code{projet} of schema 1.2.0, see \code{\link{schema_inventaire_video}}),
#' the per-plot
#' DTM and CHM GeoTIFFs (\code{rasters/<plot_id>_mnt.tif},
#' \code{rasters/<plot_id>_mnh.tif}: Float32, 0.5 m, strips, DEFLATE without
#' predictor, nodata -9999) and the QField project, packaged as a \code{.qgz}
#' like \code{\link{create_qgis_project}}.
#'
#' \code{placettes}, \code{arbres} and \code{detections} are written
#' \strong{without spatial index}: the GDAL R*Tree triggers call
#' \code{ST_IsEmpty} on every \code{UPDATE}, a function the Android SQLite used
#' by Groma does not know. The triggers of \code{declencheurs.sql} then link
#' \code{detections} (written by Groma only) to \code{arbres} by \code{uuid},
#' without any spatial function.
#'
#' The planned position and the sampling-design columns of \code{placettes}
#' are never modified. \code{convergence_deg} (meridian convergence at the
#' planned point) is computed; \code{pente_pct}, \code{exposition} and
#' \code{recouvrement_pct} are filled from the DTM/CHM when empty. Crowns come
#' from \code{\link{segment_houppiers}} over the whole forest extent (see
#' section \dQuote{Forest-wide data}), not only around the plots.
#'
#' @param placettes sf POINT of the sampling plan (\code{plot_id} required).
#' @param plot_ids Optional character vector: plots to include.
#' @param rayon_m Plot radius (m). Default 15 (ONF LiDAR calibration plots).
#' @param seuil_diam_cm Minimal diameter (cm). Default 7.5.
#' @param unite_azimut \code{"deg"} or \code{"gr"}.
#' @param declinaison_deg Magnetic declination (degrees, positive towards
#'   east). \code{NULL} (default) leaves it empty (\code{NA}, never 0):
#'   Groma then computes it with WMM2025 at the plot; a value given here
#'   takes precedence.
#' @param avec_lidar Logical. Clip DTM/CHM and segment crowns. Default
#'   \code{TRUE}; without any DTM/CHM available, a warning is raised and the
#'   project is built without rasters.
#' @param dem,chm \code{SpatRaster} or path. When \code{NULL}, resolved from
#'   \code{project_path} with \code{\link{resolve_project_dem}} and
#'   \code{\link{resolve_project_chm}}.
#' @param project_path Optional nemetonshiny project directory, used to
#'   resolve \code{dem} and \code{chm}, and read (never written) to fill the
#'   tables shown by the Groma map and project list: \code{projet} (one row,
#'   from \code{metadata.json}, \code{data/parcels.gpkg},
#'   \code{data/commune.gpkg} and the written plots; \code{emprise} is the
#'   plots' envelope in EPSG:4326 WKT), \code{parcelles} (copy of
#'   \code{data/parcels.gpkg}) and \code{ugf} (\code{data/tenements.gpkg}
#'   merged by \code{ug_id}, attributes from \code{data/ugs.json}). Without
#'   it, or when a source cannot be read (warning), those tables are created
#'   empty.
#' @param marge_m Margin around the plot for the per-plot rasters (m), and
#'   around the plots in the forest extent when there is neither \code{ugf}
#'   nor \code{parcelles}. Default 10.
#' @param cvat_path Optional path of a CVAT relief raster (as computed by
#'   nemetonshiny with \code{foretaccess::vat_combined()}). When given, it is
#'   cropped to the forest extent and written as \code{rasters/cvat.tif}
#'   (Byte, 2 m, EPSG:2154, DEFLATE, \code{0} = nodata), in Groma's coding.
#'   Accepted codings, recognised by the declared nodata: Byte with nodata
#'   \code{255} (foretaccess, relief \code{0} to \code{254}) written as
#'   \code{value + 1}, \code{255} giving \code{0}; Byte with nodata \code{0}
#'   (already Groma, \code{1} to \code{255}) copied as is; a float relief
#'   \code{v} in \eqn{[0, 1]} (cache of \code{generate_rvt()}) written as
#'   \code{1 + round(v * 254)}, \code{NA} giving \code{0}. Whatever the
#'   resolution or CRS, the nodata is set to \code{NA} first, then the raster
#'   is reprojected (when not in EPSG:2154) and resampled to the 2 m grid
#'   (nearest neighbour for Byte, bilinear for float), then coded. This is a
#'   deliberate departure from section 2.3 of the Groma brief, which refused
#'   any resolution other than 2 m: the CVAT of nemetonshiny keeps the
#'   resolution of the DTM (often 0.5 m), and refusing it would break real use.
#'   Known limit: \code{foretaccess::vat_combined(as_byte = TRUE)} codes
#'   \code{0} to \code{255} with \code{NA} as \code{255}; a valid maximal
#'   relief pixel (\eqn{v \ge 0.996}) is therefore indistinguishable from
#'   nodata and becomes \code{0} (fix planned in foretaccess). \code{NULL}
#'   (default): no \code{cvat.tif}. A missing file only raises a warning; an
#'   unreadable or otherwise coded file (Byte without nodata \code{0} or
#'   \code{255} declared, Int16, float outside \eqn{[0, 1]}) is an error of
#'   class \code{nemeton_erreur_cvat_codage}, raised before anything is
#'   written.
#' @param objet \code{NULL} (default: nothing written, the plots stay
#'   \code{inventaire} for Groma) or one of \code{"inventaire"},
#'   \code{"calibration_lidar"} (schema 1.8.0, strict domain): the purpose
#'   of every plot of the project. A \code{calibration_lidar} plot is closed
#'   in Groma only once its checks pass.
#' @param h_pot_m \code{NULL} (default: left empty) or the potential height
#'   (m, 0 to 80) at the pixel of each plot centre (schema 1.8.0, from
#'   typopeuplement): one value, one per plot, or a vector named by
#'   \code{plot_id}. Groma then shows the strata bounds itself.
#' @param output_dir Destination directory.
#' @param project_name File name of the \code{.qgz} (\code{^[A-Za-z0-9_-]+$}).
#'   Default \code{"inventaire_video"}.
#' @param region,lang Unused for the species list (the tree species list is
#'   the BD Foret V2 reference); kept for symmetry with
#'   \code{\link{create_qgis_project}}.
#' @param overwrite Logical. Overwrite an existing \code{.qgz}. Default
#'   \code{TRUE}.
#' @param n_workers Integer (\eqn{\ge 1}). Number of worker processes used
#'   to cut the per-plot rasters, write the 1 km DTM tiles and segment the
#'   crowns tile by tile. Default
#'   \code{getOption("nemeton.iv_workers", min(4, parallel::detectCores() - 1))}
#'   (\code{1} when the number of cores cannot be detected).
#'   \code{1} works sequentially, in this process. Workers are PSOCK
#'   processes (never forks, which hang with \pkg{terra}), started once per
#'   call and shared by the three stages, then closed; each one reads the
#'   rasters from their files, so a stage runs in parallel only when its
#'   rasters (DTM and CHM for the plots, DTM for the tiles, CHM for the
#'   crowns) are files (a path, or a \code{SpatRaster} backed by one file
#'   already in EPSG:2154); an in-memory or reprojected raster is processed
#'   sequentially. The output is identical whatever \code{n_workers} (same
#'   files and values, same \code{topo} attributes, same crown rows, order
#'   and \code{houppier_id}). If the cluster cannot be started, or a stage
#'   fails midway, a warning is raised and that stage runs sequentially.
#' @param progress_callback Optional function called with a single list
#'   \code{list(etape, i, n, secondes)} at the start of each stage
#'   (\code{i = 0}) and after each of its units, never fatal (an error raised
#'   by the callback is ignored). \code{etape} is the stable stage name,
#'   \code{i} the units done out of \code{n}, \code{secondes} the time
#'   elapsed since the stage started (so the last call of a stage, with
#'   \code{i == n}, gives its duration). Stages, in order: \code{"sources"}
#'   (project tables and forest extent; \code{n = 1}), \code{"placettes"}
#'   (per-plot rasters and topography; \code{n} = plots), \code{"dalles_mnt"}
#'   (1 km DTM tiles; \code{n} = tiles), \code{"houppiers"} (crown
#'   segmentation; \code{n} = 1 km tiles). Each of these three stages counts
#'   per unit when sequential and per batch of \code{n_workers} units when
#'   parallel; if a parallel run fails midway and falls back to sequential,
#'   the stage restarts with a new \code{i = 0} call and \code{secondes}
#'   restarts from 0, \code{"cvat"}
#'   (\code{n = 1}), \code{"geopackage"} (layers, triggers, indexes;
#'   \code{n = 1}) and \code{"qgz"} (\code{.qgs}, archive and project
#'   folder; \code{n = 1}). \code{"placettes"}, \code{"dalles_mnt"} and
#'   \code{"houppiers"} occur only with \code{avec_lidar} (the last two also
#'   need a DTM, respectively a CHM); \code{"cvat"} only with \code{cvat_path}.
#'
#' @return Absolute path to the \code{.qgz} (invisibly). The Groma QField
#'   project plugin is written next to it as \code{<project_name>.qml}
#'   (copy of \code{inst/inventaire_video/inventaire_video.qml}, not inside the
#'   archive): ship both files to the phone. A folder \code{<project_name>/}
#'   is also written next to the \code{.qgz}, holding the same project ready
#'   to open (\code{<project_name>.qgs}, \code{inventaire_video.gpkg},
#'   \code{rasters/}, \code{<project_name>.qml}): QGIS resolves the
#'   \code{./} paths of the project from the folder of the \code{.qgz}, so a
#'   \code{.qgz} opened alone finds none of its layers. The folder is
#'   replaced like the \code{.qgz} (\code{overwrite}), edits made in it
#'   included.
#'
#' @section Forest-wide data (schema 1.7.0):
#' The forest extent is the union of the \code{ugf} plus 50 m (else of the
#' \code{parcelles} plus 50 m, else the plots plus \code{rayon_m +
#' marge_m}); it always also covers every plot plus \code{rayon_m +
#' marge_m}, so that a plot planned outside the \code{ugf} keeps its data.
#' On that extent the function writes 1 km DTM tiles
#' \code{rasters/mnt_<x>_<y>.tif} (south-west corner in km, 4 digits; 0.5 m,
#' same format as the per-plot rasters, nodata outside the extent or the
#' LiDAR; no CHM tile), segments the crowns (\code{\link{segment_houppiers}},
#' tile by tile, a crown kept by the tile that holds its apex) and writes
#' them to \code{houppiers} with \code{x_sommet} / \code{y_sommet}.
#' A crown touching the buffer (\code{rayon_m + marge_m}) of one or several
#' plots is written once per plot touched, with that \code{plot_id} (as before
#' schema 1.7.0); a crown touching none is written once with \code{plot_id}
#' \code{NULL}. \code{houppier_id} identifies the crown: the rows of a crown
#' shared by two plots carry the same \code{houppier_id}. Tiles and \code{cvat.tif} (legend group "Rasters des placettes") are in the
#' \code{.qgz} and in the project folder.
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @export
creer_projet_inventaire_video <- function(placettes, plot_ids = NULL,
                                          rayon_m = 15, seuil_diam_cm = 7.5,
                                          unite_azimut = c("deg", "gr"),
                                          declinaison_deg = NULL,
                                          avec_lidar = TRUE, dem = NULL, chm = NULL,
                                          project_path = NULL, marge_m = 10,
                                          cvat_path = NULL, output_dir, project_name = "inventaire_video",
                                          region = "BFC", lang = "fr", overwrite = TRUE,
                                          n_workers = .iv_workers_defaut(),
                                          progress_callback = NULL,
                                          objet = NULL, h_pot_m = NULL) {
  unite_azimut <- match.arg(unite_azimut)
  objet <- .iv_verifier_objet(objet)
  h_pot_m <- .iv_verifier_h_pot(h_pot_m)
  if (!is.numeric(n_workers) || length(n_workers) != 1L || is.na(n_workers) || n_workers < 1) {
    cli::cli_abort("{.arg n_workers} must be a single number >= 1.")
  }
  n_workers <- as.integer(n_workers)
  if (!is.null(progress_callback) && !is.function(progress_callback)) {
    cli::cli_abort("{.arg progress_callback} must be a function or {.code NULL}.")
  }
  emit <- .iv_emetteur(progress_callback)
  # Un seul cluster PSOCK pour toute la création (placettes, dalles MNT,
  # houppiers) : créé à la première étape qui en a besoin, fermé quoi qu'il arrive.
  pool <- .iv_pool(n_workers)
  on.exit(.iv_pool_fermer(pool), add = TRUE)
  if (!inherits(placettes, "sf")) cli::cli_abort("{.arg placettes} must be an sf object.")
  if (!"plot_id" %in% names(placettes)) {
    cli::cli_abort("{.arg placettes} must contain a {.val plot_id} column.")
  }
  if (!is.character(project_name) || length(project_name) != 1L ||
      is.na(project_name) || !grepl("^[A-Za-z0-9_-]+$", project_name)) {
    cli::cli_abort(c(
      "{.arg project_name} must be a single name made of letters, digits, {.val _} or {.val -}.",
      "x" = "Got {.val {project_name}}."
    ))
  }
  if (is.na(sf::st_crs(placettes))) {
    cli::cli_abort("{.arg placettes} has no CRS; set it with {.fn sf::st_set_crs} first.")
  }
  rlang::check_installed(c("DBI", "RSQLite"), reason = "to install the GeoPackage triggers.")
  placettes <- sf::st_transform(placettes, 2154)
  if (!is.null(plot_ids)) {
    inconnus <- setdiff(plot_ids, placettes$plot_id)
    if (length(inconnus)) cli::cli_abort("Unknown plot_id{?s}: {.val {inconnus}}.")
    placettes <- placettes[placettes$plot_id %in% plot_ids, ]
  }
  if (!nrow(placettes)) cli::cli_abort("No plot to include.")
  .iv_exiger_zip()

  # Le CVAT est lu et son codage vérifié AVANT toute écriture : un codage non
  # reconnu lève une erreur, il ne laisse aucun projet à moitié écrit.
  cvat <- if (!is.null(cvat_path)) .iv_cvat_lire(cvat_path)

  dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)
  output_dir <- normalizePath(output_dir, winslash = "/", mustWork = TRUE)
  qgz_path <- file.path(output_dir, paste0(project_name, ".qgz"))
  .iv_verifier_sortie(qgz_path, overwrite)
  stage <- tempfile("inventaire_video_")
  dir.create(file.path(stage, "rasters"), recursive = TRUE)
  on.exit(unlink(stage, recursive = TRUE), add = TRUE)
  gpkg_rel <- "inventaire_video.gpkg"
  gpkg <- file.path(stage, gpkg_rel)
  schema <- schema_inventaire_video()

  # Paramètres Groma de la placette (le point prévu et le plan restent intacts).
  placettes$rayon_m <- rayon_m
  placettes$seuil_diam_cm <- seuil_diam_cm
  placettes$unite_azimut <- unite_azimut
  placettes$declinaison_deg <- if (is.null(declinaison_deg)) NA_real_ else declinaison_deg
  placettes$convergence_deg <- .convergence_lambert93(placettes)
  placettes$etat_traitement <- "a_faire"
  # Schema 1.8.0 : objet et hauteur potentielle, ecrits seulement quand donnes.
  if (!is.null(objet)) placettes$objet <- objet
  if (!is.null(h_pot_m)) {
    if (!is.null(names(h_pot_m))) {
      h_pot_m <- unname(h_pot_m[match(as.character(placettes$plot_id), names(h_pot_m))])
    } else if (length(h_pot_m) > 1L && length(h_pot_m) != nrow(placettes)) {
      cli::cli_abort("{.arg h_pot_m} must be one value, a named vector by {.field plot_id}, or one value per plot.")
    }
    placettes$h_pot_m <- rep_len(h_pot_m, nrow(placettes))
  }

  # Tables de la carte et de la liste des projets de Groma (schéma 1.2.0) :
  # lues avant le LiDAR, car l'emprise de la forêt en dépend.
  t_etape <- Sys.time(); emit("sources", 0L, 1L, t_etape)
  sources <- .iv_sources_projet(project_path, placettes)
  emprise <- .iv_emprise(placettes, sources, rayon_m, marge_m)
  emit("sources", 1L, 1L, t_etape)

  # MNT / MNH : découpe par placette, topographie ; puis dalles MNT et
  # houppiers sur toute l'emprise (schéma 1.7.0).
  houppiers <- NULL
  rasters <- character(0)
  if (isTRUE(avec_lidar)) {
    if (is.null(dem) && !is.null(project_path)) dem <- resolve_project_dem(project_path)
    if (is.null(chm) && !is.null(project_path)) chm <- resolve_project_chm(project_path)
    if (is.null(dem) && is.null(chm)) {
      cli::cli_warn("No DTM nor CHM available: project built without rasters nor crowns.")
    }
    # MNT et MNH ouverts une seule fois (en EPSG:2154) avant la boucle : chaque
    # placette ne fait plus que la découpe (la reprojection d'un raster en
    # autre CRS n'est plus refaite à chaque placette).
    dem <- if (!is.null(dem)) .iv_raster_2154(dem)
    chm <- if (!is.null(chm)) .iv_raster_2154(chm)
    unites <- .iv_placettes(dem, chm, placettes, rayon_m, marge_m, stage,
                            pool = pool, emit = emit)
    for (k in seq_len(nrow(placettes))) {
      rasters <- c(rasters, unites[[k]]$rasters)
      topo <- unites[[k]]$topo
      for (col in names(topo)) {
        if (!col %in% names(placettes)) placettes[[col]] <- rep(NA, nrow(placettes))
        if (is.na(placettes[[col]][k])) placettes[[col]][k] <- topo[[col]]
      }
    }
    if (!is.null(dem)) {
      rasters <- c(rasters, .iv_ecrire_dalles_mnt(dem, emprise, stage, emit = emit, pool = pool))
    }
    if (!is.null(chm)) {
      houppiers <- .iv_houppiers_emprise(chm, emprise, placettes, rayon_m + marge_m,
                                         n_workers = n_workers, emit = emit, pool = pool)
    }
    .iv_pool_fermer(pool)  # les workers ne servent plus : libérés avant la suite
  }
  if (!is.null(cvat)) {
    t_etape <- Sys.time(); emit("cvat", 0L, 1L, t_etape)
    f <- .iv_ecrire_cvat(cvat, emprise, stage)
    if (!is.null(f)) rasters <- c(rasters, f)
    emit("cvat", 1L, 1L, t_etape)
  }


  # Écriture des couches (géométrie `geom`, fid `fid`, index selon schéma).
  t_etape <- Sys.time(); emit("geopackage", 0L, 1L, t_etape)
  for (couche in names(schema)) {
    champs <- schema[[couche]]
    x <- switch(couche,
      placettes = placettes,
      houppiers = if (!is.null(houppiers)) sf::st_transform(houppiers, 2154) else NULL,
      projet = sources$projet, parcelles = sources$parcelles, ugf = sources$ugf,
      NULL)
    x <- .iv_conformer(x, champs, attr(champs, "geometrie"))
    .iv_ecrire_couche(x, gpkg, couche, attr(champs, "index_spatial"))
  }
  .iv_poser_declencheurs(gpkg)
  .iv_poser_index_btree(gpkg)
  emit("geopackage", 1L, 1L, t_etape)

  bbox <- tryCatch(sf::st_bbox(sf::st_buffer(placettes, rayon_m + marge_m)),
                   error = function(e) NULL)
  t_etape <- Sys.time(); emit("qgz", 0L, 1L, t_etape)
  .iv_empaqueter(stage, gpkg_rel, rasters, schema, bbox, project_name, qgz_path,
                 projet_nom = sources$projet$projet_nom[1] %||% NA_character_)
  emit("qgz", 1L, 1L, t_etape)
  cli::cli_alert_success("Video inventory project created: {.path {qgz_path}}")
  invisible(qgz_path)
}


# Domaine strict de `objet` (schema 1.8.0) ; NULL = rien d'ecrit.
.iv_verifier_objet <- function(objet) {
  if (is.null(objet)) return(NULL)
  dom <- unlist(.iv_schema_brut()$domaines$objet_placette)
  if (!is.character(objet) || length(objet) != 1L || is.na(objet) || !objet %in% dom) {
    cli::cli_abort(c("{.arg objet} must be one of {.val {dom}}.",
                     "x" = "Got {.val {objet}}."))
  }
  objet
}

# h_pot_m : metres, de 0 a 80 (schema 1.8.0) ; NA = non connu. Un vecteur
# nomme est range par plot_id.
.iv_verifier_h_pot <- function(h_pot_m) {
  if (is.null(h_pot_m)) return(NULL)
  if (!is.numeric(h_pot_m) || !length(h_pot_m)) {
    cli::cli_abort("{.arg h_pot_m} must be a numeric vector (metres).")
  }
  if (any(h_pot_m < 0 | h_pot_m > 80, na.rm = TRUE)) {
    cli::cli_abort("{.arg h_pot_m} must be between 0 and 80 m.")
  }
  h_pot_m
}

# ---- Données de toute la forêt (schéma 1.7.0) -------------------------

# Emprise de la forêt (sfc, EPSG:2154) : union des `ugf` + 50 m, sinon des
# `parcelles` + 50 m, sinon placettes + marge_m. Toujours élargie aux zones des
# placettes (rayon + marge) : une placette prévue hors des `ugf` garde ses
# données (choix prudent, cas limite 4).
.iv_emprise <- function(placettes, sources, rayon_m, marge_m) {
  zones <- sf::st_union(sf::st_buffer(sf::st_geometry(placettes), rayon_m + marge_m))
  base <- NULL
  for (nom in c("ugf", "parcelles")) {
    x <- sources[[nom]]
    if (inherits(x, "sf") && nrow(x)) {
      g <- tryCatch(sf::st_union(sf::st_buffer(sf::st_make_valid(
        sf::st_transform(sf::st_geometry(x), 2154)), 50)), error = function(e) NULL)
      if (!is.null(g)) { base <- g; break }
    }
  }
  sf::st_union(c(sf::st_geometry(zones), base))
}

# Dalles de 1 km qui touchent l'emprise par l'intérieur (une emprise qui
# s'arrête pile sur une limite de kilomètre n'écrit pas la dalle voisine) :
# data.frame x, y (coin sud-ouest, km).
.iv_dalles_km <- function(emprise) {
  bb <- sf::st_bbox(emprise)
  xs <- seq(floor(bb[["xmin"]] / 1000), ceiling(bb[["xmax"]] / 1000) - 1)
  ys <- seq(floor(bb[["ymin"]] / 1000), ceiling(bb[["ymax"]] / 1000) - 1)
  g <- expand.grid(x = xs, y = ys)
  carres <- sf::st_sfc(lapply(seq_len(nrow(g)), function(i) {
    sf::st_polygon(list(rbind(c(g$x[i], g$y[i]), c(g$x[i] + 1, g$y[i]),
                              c(g$x[i] + 1, g$y[i] + 1), c(g$x[i], g$y[i] + 1),
                              c(g$x[i], g$y[i])) * 1000))
  }), crs = 2154)
  dedans <- lengths(sf::st_relate(carres, emprise, pattern = "2********")) > 0
  g[dedans, , drop = FALSE]
}

# Raster 2154 (une bande) depuis un SpatRaster ou un chemin.
.iv_raster_2154 <- function(r) {
  if (!inherits(r, "SpatRaster")) r <- terra::rast(r)
  r <- r[[1]]
  if (!terra::same.crs(r, "EPSG:2154")) r <- terra::project(r, "EPSG:2154")
  r
}

# `r` rééchantillonné sur la grille `gabarit` (bilinéaire par défaut) ; nodata
# là où `r` ne couvre pas (cas limite 7), sans erreur.
.iv_sur_gabarit <- function(r, gabarit, methode = "bilinear") {
  e <- terra::ext(gabarit)
  inter <- tryCatch(terra::intersect(terra::ext(r), e), error = function(err) NULL)
  if (is.null(inter)) {
    out <- terra::rast(gabarit)
    terra::values(out) <- NA_real_
    return(out)
  }
  terra::resample(terra::crop(r, e, snap = "out"), gabarit, method = methode)
}

# Une dalle MNT de 1 km (coin sud-ouest x, y en km) : `rasters/mnt_<x>_<y>.tif`
# sous `stage`. `dem` : SpatRaster ou chemin ; `emprise` : SpatVector ou sfc
# (un SpatVector ne se sérialise pas vers un worker). Rend le chemin relatif.
.iv_dalle_mnt <- function(dem, x, y, emprise, stage) {
  if (!inherits(dem, "SpatRaster")) dem <- .iv_raster_2154(dem)
  if (inherits(emprise, "sfc")) emprise <- terra::vect(sf::st_sf(geometry = emprise))
  gabarit <- terra::rast(terra::ext(x * 1000, (x + 1) * 1000, y * 1000, (y + 1) * 1000),
                         resolution = 0.5, crs = "EPSG:2154")
  r <- terra::mask(.iv_sur_gabarit(dem, gabarit), emprise)
  f <- file.path("rasters", sprintf("mnt_%04d_%04d.tif", x, y))
  .iv_ecrire_tif(r, file.path(stage, f))
  f
}

# Dalles MNT de 1 km (2 000 x 2 000 pixels), `rasters/mnt_<x>_<y>.tif`, à plat ;
# nodata hors de l'emprise et hors du LiDAR. Rend les chemins relatifs.
# `pool` (cluster partagé de la création ; sinon un pool local à `n_workers`) :
# dalles réparties sur des workers PSOCK quand le MNT est un fichier relisible
# à l'identique, par lots de `n_workers` dalles ; sinon séquentiel.
.iv_ecrire_dalles_mnt <- function(dem, emprise, stage, emit = function(...) invisible(NULL),
                                  n_workers = 1L, pool = NULL) {
  if (is.null(pool)) {
    pool <- .iv_pool(n_workers)
    on.exit(.iv_pool_fermer(pool), add = TRUE)
  }
  dem <- .iv_raster_2154(dem)
  dalles <- .iv_dalles_km(emprise)
  n <- nrow(dalles)
  t_etape <- Sys.time(); emit("dalles_mnt", 0L, n, t_etape)
  out <- NULL
  src <- if (pool$nw > 1L && n > 1L) .iv_chm_fichier(dem)
  if (!is.null(src)) {
    args <- lapply(seq_len(n), function(i)
      list(dem = src, x = dalles$x[i], y = dalles$y[i], emprise = emprise, stage = stage))
    res <- .iv_lots_pool(pool, args, ".iv_dalle_mnt", function(k) emit("dalles_mnt", k, n, t_etape),
                         "Parallel DTM tile writing failed, running sequentially.")
    if (!is.null(res)) out <- vapply(res, as.character, character(1))
    # Repli après un échec en cours de route : l'étape recommence (i = 0).
    if (is.null(out)) { t_etape <- Sys.time(); emit("dalles_mnt", 0L, n, t_etape) }
  }
  if (is.null(out)) {
    v_emprise <- terra::vect(sf::st_sf(geometry = emprise))
    out <- character(n)
    for (i in seq_len(n)) {
      out[i] <- .iv_dalle_mnt(dem, dalles$x[i], dalles$y[i], v_emprise, stage)
      emit("dalles_mnt", i, n, t_etape)
    }
  }
  out
}

# Découpe, écriture des tif et topographie d'UNE placette. `dem` / `chm` :
# SpatRaster, chemin ou NULL. Rend list(topo, rasters = chemins relatifs).
.iv_placette_unite <- function(dem, chm, zone, centre, pid, stage, rayon_m) {
  mnt_k <- mnh_k <- NULL
  rasters <- character(0)
  if (!is.null(dem)) {
    mnt_k <- .iv_decouper(dem, zone)
    f <- file.path("rasters", paste0(pid, "_mnt.tif"))
    .iv_ecrire_tif(mnt_k, file.path(stage, f))
    rasters <- c(rasters, f)
  }
  if (!is.null(chm)) {
    mnh_k <- .iv_decouper(chm, zone)
    f <- file.path("rasters", paste0(pid, "_mnh.tif"))
    .iv_ecrire_tif(mnh_k, file.path(stage, f))
    rasters <- c(rasters, f)
  }
  list(topo = .iv_topographie(mnt_k, mnh_k, centre, rayon_m), rasters = rasters)
}

# Placettes : une liste de `.iv_placette_unite()` dans l'ordre des placettes.
# Parallèle (pool partagé, lots de `n_workers` placettes, chaque worker relit
# MNT et MNH par leur chemin) seulement si chaque raster présent est un fichier
# relisible à l'identique ; sinon, ou en cas d'échec, séquentiel.
.iv_placettes <- function(dem, chm, placettes, rayon_m, marge_m, stage, pool,
                          emit = function(...) invisible(NULL)) {
  n <- nrow(placettes)
  t_etape <- Sys.time(); emit("placettes", 0L, n, t_etape)
  centres <- lapply(seq_len(n), function(k) sf::st_coordinates(placettes[k, ])[1, 1:2])
  zones <- lapply(seq_len(n), function(k)
    sf::st_buffer(sf::st_geometry(placettes[k, ]), rayon_m + marge_m))
  pids <- as.character(placettes$plot_id)
  res <- NULL
  src_dem <- if (!is.null(dem)) .iv_chm_fichier(dem)
  src_chm <- if (!is.null(chm)) .iv_chm_fichier(chm)
  fichiers <- (is.null(dem) || !is.null(src_dem)) && (is.null(chm) || !is.null(src_chm))
  if (pool$nw > 1L && n > 1L && fichiers) {
    args <- lapply(seq_len(n), function(k)
      list(dem = src_dem, chm = src_chm, zone = zones[[k]], centre = centres[[k]],
           pid = pids[k], stage = stage, rayon_m = rayon_m))
    res <- .iv_lots_pool(pool, args, ".iv_placette_unite", function(k) emit("placettes", k, n, t_etape),
                         "Parallel plot rasters failed, running sequentially.")
    if (is.null(res)) { t_etape <- Sys.time(); emit("placettes", 0L, n, t_etape) }
  }
  if (is.null(res)) {
    res <- vector("list", n)
    for (k in seq_len(n)) {
      res[[k]] <- .iv_placette_unite(dem, chm, zones[[k]], centres[[k]], pids[k], stage, rayon_m)
      emit("placettes", k, n, t_etape)
    }
  }
  res
}

# Houppiers de toute l'emprise : segmentation dalle par dalle (le MNH n'est
# jamais écrit ; la mémoire reste bornée par la dalle + une marge), un houppier
# appartenant à la dalle qui contient son sommet. `plot_id` : première
# placette dont la zone (rayon + marge) touche le houppier, sinon NA.
# `n_workers` > 1 : dalles réparties sur des processus PSOCK (jamais de fork),
# lorsque le MNH est un fichier ; le résultat est le même qu'en séquentiel
# (les dalles sont réassemblées dans l'ordre des dalles).
.iv_houppiers_emprise <- function(chm, emprise, placettes, zone_m,
                                  n_workers = 1L, emit = function(...) invisible(NULL),
                                  pool = NULL) {
  if (is.null(pool)) {
    pool <- .iv_pool(n_workers)
    on.exit(.iv_pool_fermer(pool), add = TRUE)
  }
  n_workers <- pool$nw
  chm <- .iv_raster_2154(chm)
  dalles <- .iv_dalles_km(emprise)
  n <- nrow(dalles)
  t_etape <- Sys.time(); emit("houppiers", 0L, n, t_etape)
  x0 <- dalles$x * 1000; y0 <- dalles$y * 1000
  zones <- lapply(seq_len(n), function(i) .iv_zone_dalle(x0[i], y0[i], emprise))
  res <- NULL
  src <- if (n_workers > 1L && n > 1L) .iv_chm_fichier(chm)
  nw <- min(as.integer(n_workers), n)
  if (!is.null(src) && nw > 1L) {
    res <- tryCatch(
      .iv_houppiers_paralleles(src, zones, x0, y0, nw, function(k) emit("houppiers", k, n, t_etape),
                               pool = pool),
      error = function(e) {
        cli::cli_warn(c("Parallel crown segmentation failed, running sequentially.",
                        "x" = conditionMessage(e)))
        NULL
      })
  }
  if (is.null(res) || is.null(src) || nw < 2L) {
    # Repli après un échec en cours de route : l'étape recommence (i = 0).
    if (!is.null(src) && nw > 1L) {
      t_etape <- Sys.time(); emit("houppiers", 0L, n, t_etape)
    }
    res <- vector("list", n)
    for (i in seq_len(n)) {
      res[i] <- list(if (length(zones[[i]])) .iv_houppiers_dalle(chm, zones[[i]], x0[i], y0[i]))
      emit("houppiers", i, n, t_etape)
    }
  }
  tous <- list()
  for (i in seq_len(n)) {
    r <- res[[i]]
    if (is.null(r)) next
    if (!is.null(r$aviso)) {
      cli::cli_warn("Crown segmentation failed for tile {x0[i] / 1000}_{y0[i] / 1000}: {r$aviso}")
    }
    if (!is.null(r$h)) tous[[length(tous) + 1L]] <- r$h
  }
  if (!length(tous)) return(NULL)
  h <- do.call(rbind, lapply(tous, function(t) {
    t[, c("h_max", "surface_m2", "x_sommet", "y_sommet")]
  }))
  h <- sf::st_transform(h, 2154)
  # Seuls les houppiers qui touchent l'emprise sont gardés (la marge de
  # segmentation ne doit pas en ajouter hors de la forêt).
  h <- sf::st_filter(h, emprise, .predicate = sf::st_intersects)
  if (!nrow(h)) return(NULL)
  h <- h[order(-h$h_max), , drop = FALSE]
  h$houppier_id <- seq_len(nrow(h))
  # Règle de `main` : une ligne par placette touchée (le houppier partagé garde
  # son houppier_id) ; une seule ligne, plot_id NA, hors de toute placette.
  zones <- sf::st_buffer(sf::st_geometry(placettes), zone_m)
  touche <- sf::st_intersects(sf::st_geometry(h), zones)
  idx <- unlist(lapply(seq_along(touche), function(i) rep(i, max(1L, length(touche[[i]])))))
  pid <- unlist(lapply(touche, function(j) {
    if (length(j)) as.character(placettes$plot_id[j]) else NA_character_
  }))
  h <- h[idx, , drop = FALSE]
  h$plot_id <- pid
  rownames(h) <- NULL
  h[, c("plot_id", "houppier_id", "h_max", "surface_m2", "x_sommet", "y_sommet")]
}

# Nombre de workers par défaut : l'option `nemeton.iv_workers`, sinon
# min(4, coeurs - 1) ; 1 (séquentiel) si le nombre de coeurs est inconnu (NA).
.iv_workers_defaut <- function() {
  opt <- getOption("nemeton.iv_workers")
  if (!is.null(opt)) return(opt)
  cc <- suppressWarnings(as.integer(parallel::detectCores()))
  if (length(cc) != 1L || is.na(cc)) return(1L)
  max(1L, min(4L, cc - 1L))
}

# Le binaire zip doit exister avant tout travail (sinon l'échec n'arrive qu'à la
# toute fin, après les minutes de calcul).
.iv_exiger_zip <- function() {
  zip <- Sys.getenv("R_ZIPCMD", "zip")
  if (!nzchar(Sys.which(zip))) {
    cli::cli_abort(c(
      "The {.file zip} program was not found: the {.file .qgz} cannot be built.",
      "x" = "Looked for {.val {zip}} (environment variable {.envvar R_ZIPCMD}, else {.code zip} on the PATH).",
      "i" = "Install it (Debian/Ubuntu: {.code apt install zip}; macOS: bundled; Windows: install Rtools and put it on the PATH), or set {.envvar R_ZIPCMD} to its full path."
    ))
  }
  invisible(zip)
}

# Zone de segmentation d'une dalle de 1 km : la dalle + 3 * ws (15 m, valeur
# par défaut de segment_houppiers()), limitée à l'emprise + 15 m. sfc vide si
# la dalle ne touche pas l'emprise élargie.
.iv_zone_dalle <- function(x0, y0, emprise, marge = 15) {
  zone <- sf::st_sfc(sf::st_polygon(list(rbind(
    c(x0 - marge, y0 - marge), c(x0 + 1000 + marge, y0 - marge),
    c(x0 + 1000 + marge, y0 + 1000 + marge), c(x0 - marge, y0 + 1000 + marge),
    c(x0 - marge, y0 - marge)))), crs = 2154)
  zone <- sf::st_intersection(zone, sf::st_buffer(emprise, marge))
  if (!length(zone) || all(sf::st_is_empty(zone))) return(zone[0])
  zone
}

# Segmente les houppiers d'une dalle ; garde ceux dont le sommet est dans la
# dalle. Rend list(h = sf (h_max, surface_m2, x_sommet, y_sommet) ou NULL,
# aviso = message d'échec de segmentation ou NULL). `chm` : SpatRaster ou chemin.
.iv_houppiers_dalle <- function(chm, zone, x0, y0) {
  chm <- .iv_raster_2154(chm)
  mnh <- tryCatch(.iv_decouper(chm, zone), error = function(e) NULL)
  if (is.null(mnh) || all(is.na(terra::values(mnh)))) return(list(h = NULL, aviso = NULL))
  aviso <- NULL
  h <- tryCatch(segment_houppiers(mnh, aoi = sf::st_sf(geometry = zone), emprise = "decoupe"),
                error = function(e) {
                  aviso <<- conditionMessage(e)
                  NULL
                })
  if (is.null(h) || !nrow(h)) return(list(h = NULL, aviso = aviso))
  garde <- h$x_sommet >= x0 & h$x_sommet < x0 + 1000 &
    h$y_sommet >= y0 & h$y_sommet < y0 + 1000
  h <- h[garde, , drop = FALSE]
  list(h = if (nrow(h)) h[, c("h_max", "surface_m2", "x_sommet", "y_sommet")], aviso = aviso)
}

# Chemin du fichier qui porte le MNH (déjà en EPSG:2154, une bande), ou NULL si
# les workers ne peuvent pas le relire à l'identique : raster en mémoire,
# plusieurs fichiers, fenêtre ou découpe en attente (géométrie différente de
# celle du fichier).
.iv_chm_fichier <- function(chm) {
  src <- tryCatch(terra::sources(chm), error = function(e) character(0))
  src <- src[nzchar(src)]
  if (length(src) != 1L || !file.exists(src)) return(NULL)
  rr <- tryCatch(terra::rast(src)[[1]], error = function(e) NULL)
  if (is.null(rr) || !terra::same.crs(rr, "EPSG:2154")) return(NULL)
  mm <- terra::compareGeom(chm, rr, stopOnError = FALSE, messages = FALSE)
  if (!isTRUE(mm)) return(NULL)
  normalizePath(src, winslash = "/", mustWork = TRUE)
}

# Initialise les workers d'un cluster : bibliothèques du parent (`.libPaths()`,
# posées en cours de session par renv ou par code, que PSOCK ne transmet pas)
# AVANT tout chargement, puis nemeton (le dépôt en mode dev, sinon l'installé).
# Fonction de worker sans l'environnement du paquet (sérialisé par nom, il
# chargerait le nemeton installé, pas celui qui tourne ici).
.iv_cluster_init <- function(cl) {
  chemin_dev <- if (requireNamespace("pkgload", quietly = TRUE) &&
                    pkgload::is_dev_package("nemeton")) {
    getNamespaceInfo("nemeton", "path")
  }
  init <- function(chemin_dev, libs) {
    .libPaths(libs)
    if (!is.null(chemin_dev)) {
      suppressMessages(pkgload::load_all(chemin_dev, quiet = TRUE, export_all = TRUE))
    } else {
      loadNamespace("nemeton")
    }
    invisible(TRUE)
  }
  environment(init) <- globalenv()
  parallel::clusterCall(cl, init, chemin_dev, .libPaths())
  invisible(cl)
}

# ---- Cluster PSOCK partagé par toute la création ------------------------

# Pool : `nw` workers, cluster créé à la demande (première étape qui en a
# besoin), une seule fois ; `echec` si le démarrage a échoué (alors tout reste
# séquentiel, sans nouvel avertissement). À fermer par `.iv_pool_fermer()`.
.iv_pool <- function(nw) {
  p <- new.env(parent = emptyenv())
  p$nw <- max(1L, as.integer(nw))
  p$cl <- NULL
  p$echec <- FALSE
  p
}

# Cluster du pool (créé et initialisé au premier appel), ou NULL s'il n'a pas
# pu démarrer (avertissement une seule fois).
.iv_pool_cl <- function(pool) {
  if (!is.null(pool$cl)) return(pool$cl)
  if (pool$echec) return(NULL)
  cl <- NULL
  tryCatch({
    cl <- parallel::makePSOCKcluster(pool$nw)
    .iv_cluster_init(cl)
    pool$cl <- cl
  }, error = function(e) {
    if (!is.null(cl)) try(parallel::stopCluster(cl), silent = TRUE)
    pool$echec <- TRUE
    cli::cli_warn(c("Parallel workers could not start, running sequentially.",
                    "x" = conditionMessage(e)))
  })
  pool$cl
}

# Ferme le cluster du pool (sans erreur, répétable).
.iv_pool_fermer <- function(pool) {
  cl <- pool$cl
  pool$cl <- NULL
  if (!is.null(cl)) try(parallel::stopCluster(cl), silent = TRUE)
  invisible(NULL)
}

# Fonction de worker appelant `nom` du paquet nemeton avec la liste d'arguments
# `a` ; sans l'environnement du paquet (sérialisé par nom, il chargerait le
# nemeton installé, pas celui qui tourne ici).
.iv_tache <- function(nom) {
  f <- eval(bquote(function(a) do.call(get(.(nom), envir = asNamespace("nemeton")), a)))
  environment(f) <- globalenv()
  f
}

# Unités servies par lots de `nw` sur le cluster du pool, rendues dans l'ordre
# des unités. `args` : liste d'arguments (une par unité) de `nom` ; `ordre` :
# unités à traiter, dans l'ordre de service (les autres restent NULL) ;
# `progres(k)` après chaque lot (k = unités faites, `fait` de départ compris).
# Rend NULL, avec un avertissement `avis`, si le cluster ne démarre pas ou si un
# lot échoue : l'appelant refait alors tout en séquentiel.
.iv_lots_pool <- function(pool, args, nom, progres, avis,
                          ordre = seq_along(args), fait = length(args) - length(ordre)) {
  tryCatch({
    cl <- .iv_pool_cl(pool)
    if (is.null(cl)) return(NULL)
    tache <- .iv_tache(nom)
    res <- vector("list", length(args))
    if (fait > 0L) progres(fait)
    for (lot in split(ordre, ceiling(seq_along(ordre) / pool$nw))) {
      r <- parallel::clusterApply(cl, args[lot], tache)
      for (j in seq_along(lot)) res[lot[j]] <- list(r[[j]])
      fait <- fait + length(lot)
      progres(fait)
    }
    res
  }, error = function(e) {
    cli::cli_warn(c(avis, "x" = conditionMessage(e)))
    NULL
  })
}

# Dalles segmentées sur le cluster du pool (jamais mclapply ni fork : terra
# bloque). Les dalles sont servies par lots de `nw`, les plus lourdes d'abord,
# puis rendues dans l'ordre des dalles ; `progres(k)` est appelé après chaque
# lot avec le nombre de dalles faites. Le pool est fermé par son propriétaire.
.iv_houppiers_paralleles <- function(src, zones, x0, y0, nw, progres, pool = NULL) {
  n <- length(zones)
  if (is.null(pool)) {
    pool <- .iv_pool(nw)
    on.exit(.iv_pool_fermer(pool), add = TRUE)
  }
  cl <- .iv_pool_cl(pool)
  if (is.null(cl)) return(NULL)
  a_faire <- which(lengths(zones) > 0L)
  poids <- vapply(a_faire, function(i) as.numeric(sf::st_area(zones[[i]])), numeric(1))
  a_faire <- a_faire[order(-poids)]
  args <- lapply(seq_len(n), function(i) list(chm = src, zone = zones[[i]], x0 = x0[i], y0 = y0[i]))
  tache <- .iv_tache(".iv_houppiers_dalle")
  res <- vector("list", n)
  fait <- n - length(a_faire)  # dalles sans zone : déjà « faites »
  if (fait > 0L) progres(fait)
  for (lot in split(a_faire, ceiling(seq_along(a_faire) / pool$nw))) {
    r <- parallel::clusterApply(cl, args[lot], tache)
    for (j in seq_along(lot)) res[lot[j]] <- list(r[[j]])
    fait <- fait + length(lot)
    progres(fait)
  }
  res
}

# Émetteur de progression (patron `emit` de regen_bilan_hydrique()) : no-op si
# `callback` est NULL, jamais fatal.
.iv_emetteur <- function(callback) {
  function(etape, i, n, depuis) {
    if (is.null(callback)) return(invisible(NULL))
    tryCatch(callback(list(etape = etape, i = as.integer(i), n = as.integer(n),
                           secondes = as.numeric(difftime(Sys.time(), depuis, units = "secs")))),
             error = function(e) invisible(NULL))
    invisible(NULL)
  }
}

# Lit un CVAT source et en reconnaît le codage. Rend NULL (avertissement) si le
# fichier est absent ; lève `nemeton_erreur_cvat_codage` s'il est illisible ou
# d'un codage non reconnu : jamais de conversion silencieuse (brief groma § 2.3).
# Codages : "foretaccess" (Byte, nodata 255, relief 0-254), "groma" (Byte, nodata
# 0, relief 1-255, recopié), "flottant" (relief [0, 1], cache de generate_rvt()).
.iv_cvat_lire <- function(cvat_path) {
  refus <- function(raison) {
    cli::cli_abort(c(
      "{.arg cvat_path} has an unsupported coding: no {.file cvat.tif} written.",
      "x" = raison,
      "i" = paste0("Accepted: Byte with nodata 255 (foretaccess, 0-254), Byte with ",
                   "nodata 0 (Groma, 1-255), at any resolution or CRS; or float in [0, 1].")
    ), class = "nemeton_erreur_cvat_codage")
  }
  if (!is.character(cvat_path) || length(cvat_path) != 1L || is.na(cvat_path) ||
      !file.exists(cvat_path)) {
    cli::cli_warn("{.arg cvat_path} not usable (file not found): no {.file cvat.tif} written.")
    return(NULL)
  }
  lu <- tryCatch({
    r <- suppressWarnings(terra::rast(cvat_path))[[1]]
    ligne <- grep("NoData Value=", terra::describe(cvat_path), value = TRUE)[1]
    nodata <- suppressWarnings(as.numeric(sub(".*NoData Value=", "", ligne)))
    list(r = r, nodata = nodata)
  }, error = function(e) e)
  if (inherits(lu, "error")) refus(paste0("File unreadable: ", conditionMessage(lu), "."))
  r <- lu$r
  type <- terra::datatype(r)
  if (identical(type, "INT1U")) {
    if (is.na(lu$nodata) || !lu$nodata %in% c(0, 255)) {
      refus(sprintf("Byte raster with nodata %s declared: 0 (Groma) or 255 (foretaccess) expected.",
                    if (is.na(lu$nodata)) "none" else format(lu$nodata)))
    }
    return(list(r = r, codage = if (lu$nodata == 255) "foretaccess" else "groma"))
  }
  if (type %in% c("FLT4S", "FLT8S")) {
    mm <- terra::global(r, range, na.rm = TRUE)
    # Tout NA : accepté (donne 0 partout) ; sinon les bornes doivent tenir dans [0, 1].
    if (!anyNA(mm) && (mm[[1]] < 0 || mm[[2]] > 1)) {
      refus(sprintf("Float raster with values in [%s, %s]: [0, 1] expected.",
                    format(mm[[1]]), format(mm[[2]])))
    }
    return(list(r = r, codage = "flottant"))
  }
  refus(sprintf("Data type %s: Byte or float expected.", type))
}

# `rasters/cvat.tif` : Byte, 2 m, EPSG:2154, DEFLATE, 0 = nodata. Rend le chemin
# relatif, ou NULL (avertissement) si le fichier est absent. `cvat` : chemin, ou
# résultat de `.iv_cvat_lire()`. Codage Groma : foretaccess + 1, 255 -> 0 ;
# format Groma recopié ; flottant [0, 1] : 1 + round(v * 254).
.iv_ecrire_cvat <- function(cvat, emprise, stage) {
  if (!is.list(cvat)) cvat <- .iv_cvat_lire(cvat)
  if (is.null(cvat)) return(NULL)
  r <- cvat$r
  octet <- cvat$codage %in% c("foretaccess", "groma")
  # Byte : le nodata déclaré est NA pour terra dès la lecture, donc avant tout
  # rééchantillonnage ; plus proche voisin (pas de mélange entre deux niveaux).
  methode <- if (octet) "near" else "bilinear"
  if (!terra::same.crs(r, "EPSG:2154")) r <- terra::project(r, "EPSG:2154", method = methode)
  v_emprise <- terra::vect(sf::st_sf(geometry = emprise))
  e <- terra::ext(v_emprise)
  gabarit <- terra::rast(terra::ext(floor(terra::xmin(e) / 2) * 2, ceiling(terra::xmax(e) / 2) * 2,
                                    floor(terra::ymin(e) / 2) * 2, ceiling(terra::ymax(e) / 2) * 2),
                         resolution = 2, crs = "EPSG:2154")
  v <- terra::mask(.iv_sur_gabarit(r, gabarit, methode), v_emprise)
  val <- terra::values(v, mat = FALSE)
  b <- switch(cvat$codage,
    foretaccess = val + 1,   # le nodata 255 déclaré est déjà NA pour terra
    groma = val,
    flottant = 1 + round(val * 254))
  b[is.na(b)] <- 0
  out <- terra::rast(v)
  terra::values(out) <- b
  names(out) <- "cvat"
  f <- file.path("rasters", "cvat.tif")
  terra::writeRaster(out, file.path(stage, f), overwrite = TRUE, datatype = "INT1U",
                     NAflag = 0, gdal = c("COMPRESS=DEFLATE"))
  f
}

# Index B-tree déclarés par le schéma (`index_btree`), p. ex. houppiers
# (x_sommet, y_sommet) : le téléphone n'a pas R*Tree et filtre par BETWEEN.
.iv_poser_index_btree <- function(gpkg) {
  brut <- .iv_schema_brut()
  con <- DBI::dbConnect(RSQLite::SQLite(), gpkg)
  on.exit(DBI::dbDisconnect(con), add = TRUE)
  for (couche in brut$couches) {
    # `index_btree` (listes de colonnes, schemas <= 1.7.0) ou `index`
    # (objets nom/colonnes, schema 1.8.0) ; le nom de l'index reste celui
    # derive des colonnes, comme avant.
    liste <- c(couche[["index_btree"]],
               lapply(couche[["index"]], function(i) i[["colonnes"]]))
    for (cols in liste) {
      cols <- unlist(cols)
      DBI::dbExecute(con, sprintf(
        'CREATE INDEX IF NOT EXISTS "idx_%s_%s" ON "%s" (%s)', couche$nom,
        paste(cols, collapse = "_"), couche$nom,
        paste0('"', cols, '"', collapse = ", ")))
    }
  }
  invisible(gpkg)
}

# ---- Intégration ------------------------------------------------------

# Détections définitives du serveur, rangées par plot_id.
.iv_lire_resultats <- function(resultats) {
  if (is.null(resultats)) return(list())
  fichiers <- unlist(lapply(resultats, function(r) {
    if (dir.exists(r)) list.files(r, pattern = "\\.gpkg$", full.names = TRUE, recursive = TRUE) else r
  }))
  det <- lapply(fichiers, function(f) {
    if (!"detections" %in% sf::st_layers(f)$name) {
      cli::cli_warn("{.path {f}} has no {.val detections} layer; ignored.")
      return(NULL)
    }
    sf::st_transform(sf::st_read(f, layer = "detections", quiet = TRUE), 2154)
  })
  det <- Filter(Negate(is.null), det)
  if (!length(det)) return(list())
  tout <- do.call(rbind, lapply(det, function(d) d[, intersect(
    c("plot_id", "dbh_cm", "h_m", "h_source", "houppier_id", "methode", "score"), names(d))]))
  split(tout, tout$plot_id)
}

# ---- Saisies de terrain envoyees par Groma (terrain.zip, schema 1.5.0) ----

# Entrees sures d'une archive terrain.zip : `terrain.gpkg` et `photos/<nom>`,
# sans chemin absolu, lecteur, barre oblique inverse ni composant `..`
# (l'archive est une entree externe).
.iv_terrain_entrees_sures <- function(noms) {
  ok_nom <- !grepl("\\\\", noms) & !grepl("^/", noms) & !grepl("^[A-Za-z]:", noms) &
    !vapply(strsplit(noms, "/", fixed = TRUE), function(p) any(p %in% c("..", ".")), logical(1))
  photo <- grepl("^photos/[^/]+$", noms) & !grepl("^photos/\\.+$", noms)
  noms[ok_nom & (noms == "terrain.gpkg" | photo)]
}

# Extrait une archive terrain.zip dans `dest` (dossier vide cree) ; rend le
# chemin du terrain.gpkg, NULL si l'archive n'en a pas.
.iv_terrain_extraire <- function(zip, dest) {
  entrees <- utils::unzip(zip, list = TRUE)$Name
  sures <- .iv_terrain_entrees_sures(entrees)
  ignorees <- setdiff(entrees[!grepl("/$", entrees)], sures)
  if (length(ignorees)) {
    cli::cli_warn("{.path {basename(zip)}}: {length(ignorees)} entr{?y/ies} ignored ({.val {utils::head(ignorees, 3)}}).")
  }
  if (!"terrain.gpkg" %in% sures) {
    cli::cli_warn("{.path {basename(zip)}} has no {.file terrain.gpkg}; ignored.")
    return(NULL)
  }
  dir.create(dest, recursive = TRUE, showWarnings = FALSE)
  utils::unzip(zip, files = sures, exdir = dest, junkpaths = FALSE)
  file.path(dest, "terrain.gpkg")
}

# Archives terrain.zip designees par `terrain` (fichiers, ou dossiers ou l'on
# cherche les *terrain.zip, comme ceux de groma_telecharger_resultats()).
.iv_terrain_archives <- function(terrain) {
  unlist(lapply(terrain, function(t) {
    if (dir.exists(t)) list.files(t, pattern = "terrain\\.zip$", full.names = TRUE, recursive = TRUE)
    else t
  }))
}

# Reecrit les chemins de photos d'une colonne (un ou plusieurs, separes par
# « ; ») : `photos/<nom>` emballes sont copies dans `dossier_photos/<plot_id>/`
# et pointes depuis `base` ; un chemin non emballe garde sa valeur.
.iv_terrain_photos <- function(valeurs, plot_id, racine, dossier_photos, base) {
  vapply(seq_along(valeurs), function(i) {
    v <- valeurs[i]
    if (.iv_vide(v)) return(v)
    parts <- trimws(strsplit(as.character(v), ";", fixed = TRUE)[[1]])
    parts <- vapply(parts, function(ch) {
      src <- file.path(racine, ch)
      if (!grepl("^photos/[^/]+$", ch) || !file.exists(src)) return(ch)
      cible_dir <- file.path(dossier_photos, plot_id[i])
      dir.create(cible_dir, recursive = TRUE, showWarnings = FALSE)
      cible <- file.path(cible_dir, basename(ch))
      file.copy(src, cible, overwrite = TRUE)
      .iv_chemin_relatif(cible, base)
    }, character(1))
    paste(parts, collapse = ";")
  }, character(1))
}

# Chemin de `f` relatif a `base` quand il est dedans, sinon absolu.
.iv_chemin_relatif <- function(f, base) {
  f <- normalizePath(f, winslash = "/", mustWork = FALSE)
  if (is.null(base)) return(f)
  b <- paste0(sub("/+$", "", normalizePath(base, winslash = "/", mustWork = FALSE)), "/")
  if (startsWith(f, b)) substring(f, nchar(b) + 1L) else f
}

# Lit les terrain.gpkg (une placette chacun) : liste par couche, photos
# copiees et chemins reecrits.
.iv_lire_terrain <- function(archives, dossier_photos, base) {
  couches <- c("placettes", "arbres", "centres_mesures", "cibles", "detections")
  out <- stats::setNames(vector("list", length(couches)), couches)
  for (z in archives) {
    dest <- tempfile("terrain_")
    gp <- .iv_terrain_extraire(z, dest)
    if (is.null(gp)) next
    presentes <- sf::st_layers(gp)$name
    for (l in intersect(couches, presentes)) {
      # fid des centres lu : le plus recent compte (.iv_derniers_centres)
      x <- if (l == "centres_mesures") {
        sf::st_read(gp, layer = l, quiet = TRUE, fid_column_name = "fid")
      } else {
        sf::st_read(gp, layer = l, quiet = TRUE)
      }
      if (!nrow(x)) next
      if (inherits(x, "sf")) x <- sf::st_transform(x, 2154)
      if ("photos" %in% names(x) && l %in% c("arbres", "placettes")) {
        x$photos <- .iv_terrain_photos(x$photos, as.character(x$plot_id), dest,
                                       dossier_photos, base)
      }
      out[[l]] <- .iv_empiler(out[[l]], x)
    }
  }
  out
}

# Attributs saisis dans la copie de QField d'une placette que le terrain du
# serveur remplace, et absents ou differents dans le terrain : signales.
.iv_saisies_qfield_perdues <- function(qf, terrain, pid) {
  champs <- c("essence_arbre", "statut", "qualite", "notes", "photos")
  vide <- data.frame(plot_id = character(0), uuid = character(0), motif = character(0),
                     detail = character(0), stringsAsFactors = FALSE)
  if (is.null(qf) || !nrow(qf)) return(vide)
  a <- sf::st_drop_geometry(qf)
  b <- if (is.null(terrain)) a[0, , drop = FALSE] else sf::st_drop_geometry(terrain)
  out <- list()
  for (i in seq_len(nrow(a))) {
    j <- match(a$uuid[i], b$uuid)
    for (k in intersect(champs, names(a))) {
      va <- a[[k]][i]
      if (.iv_vide(va) || (k == "statut" && identical(as.character(va), "vivant"))) next
      vb <- if (is.na(j) || !k %in% names(b)) NA else b[[k]][j]
      if (.iv_vide(vb) || as.character(va) != as.character(vb)) {
        out[[length(out) + 1L]] <- data.frame(plot_id = pid, uuid = a$uuid[i],
                                              motif = "saisie_qfield_ignoree",
                                              detail = sprintf("%s = %s", k, va),
                                              stringsAsFactors = FALSE)
      }
    }
  }
  if (length(out)) do.call(rbind, out) else vide
}

# Remplace dans `g` (couches lues de la copie de QField, ou NULL) les
# placettes du terrain du serveur ; rend list(g, alertes).
.iv_appliquer_terrain <- function(g, ter) {
  alertes <- list()
  pids <- unique(as.character(ter$placettes$plot_id))
  if (is.null(g)) g <- list()
  for (l in names(ter)) {
    t <- ter[[l]]
    if (is.null(t)) next
    x <- g[[l]]
    if (!is.null(x) && nrow(x) && "plot_id" %in% names(x)) {
      x <- sf::st_transform(x, 2154)
      if (l == "placettes") {
        doubles <- intersect(pids, unique(as.character(x$plot_id)))
        if (length(doubles)) {
          alertes[[length(alertes) + 1L]] <- data.frame(
            plot_id = doubles, uuid = NA_character_, motif = "terrain_serveur_prefere",
            detail = "QField copy replaced by the field data sent by Groma",
            stringsAsFactors = FALSE)
        }
      }
      if (l == "arbres") {
        for (pid in intersect(pids, unique(as.character(x$plot_id)))) {
          alertes[[length(alertes) + 1L]] <- .iv_saisies_qfield_perdues(
            x[x$plot_id == pid, ], t[t$plot_id == pid, ], pid)
        }
      }
      x <- x[!as.character(x$plot_id) %in% pids, ]
    }
    g[[l]] <- .iv_empiler(x, t)
  }
  list(g = g, alertes = do.call(rbind, alertes), pids = pids)
}

#' Import a video inventory into the project field data
#'
#' The \dQuote{Integrate} step: reads \code{inventaire_video.gpkg}
#' (\code{\link{import_qgis_gpkg}}), reconciles each plot for which the Groma
#' server returned a definitive result (\code{\link{rapprocher_arbres}}),
#' derives \code{espece} from \code{essence_arbre}
#' (\code{\link{map_bdforet_essence}}), drops the \code{faux_positif} trees,
#' validates (\code{\link{valider_inventaire_video}}), aggregates per plot
#' (\code{\link{aggregate_plot_metrics}}, one call per plot radius) and tags
#' the NDP source (\code{\link{tag_field_data_sources}},
#' \code{source = "inventaire_video"}).
#'
#' With \code{field_data_gpkg}, the video plots are merged into the project
#' field data by \code{plot_id}, without overwriting: absent plots are added to
#' the \code{placettes} / \code{arbres} layers; for a plot already inventoried,
#' the version chosen by \code{priorite} stays in the main layers (the ones
#' aggregated downstream) and the other goes to
#' \code{placettes_alternatives} / \code{arbres_alternatives}. Every row
#' carries a \code{source} column (\code{"inventaire_terrain"} or
#' \code{"inventaire_video"}).
#'
#' \strong{Field data sent by Groma} (\code{terrain}, schema 1.5.0). Groma
#' sends, per plot, a \code{terrain.zip} holding \code{terrain.gpkg} (the
#' same schema as the QField copy, one plot) and \code{photos/}. For its
#' plots, it replaces the QField copy: if both exist, the server wins, with
#' the alert \code{terrain_serveur_prefere}, and each attribute entered only
#' in QField gets the alert \code{saisie_qfield_ignoree}. Only
#' \code{terrain.gpkg} and \code{photos/<name>} are extracted, never outside
#' a temporary folder; packed photos are copied to
#' \code{dossier_photos/<plot_id>/} and their paths rewritten.
#'
#' A plot whose centre was measured with the phone GNSS
#' (\code{qualite_gnss = "telephone"}, schema 1.6.0) gets the alert
#' \code{centre_telephone}: the whole plot may be shifted by a few metres.
#' The matching tolerance is not widened: provisional and definitive trees
#' are both placed from that centre.
#'
#' @param gpkg Path to the \code{inventaire_video.gpkg} returned from the
#'   field (QField copy). May be \code{NULL} when \code{terrain} is given.
#' @param resultats Optional paths (files or directories) of the definitive
#'   GeoPackages of the Groma server (layer \code{detections}), e.g. from
#'   \code{\link{groma_telecharger_resultats}}.
#' @param field_data_gpkg Optional path of the project field data
#'   (\code{data/field_data.gpkg}), created when absent.
#' @param plan Optional sf of the original sampling plan (checked by
#'   \code{\link{valider_inventaire_video}}).
#' @param priorite \code{"classique"} (default) or \code{"video"}: which
#'   version of a plot inventoried both ways enters the main layers.
#' @param region Character. Species region. Default \code{"BFC"}.
#' @param terrain Optional paths of \code{terrain.zip} archives, or of
#'   directories searched for \code{*terrain.zip} (as written by
#'   \code{\link{groma_telecharger_resultats}}).
#' @param dossier_photos Directory receiving the photos of \code{terrain}.
#'   Default \code{photos/} next to \code{field_data_gpkg}, else next to
#'   \code{gpkg}; photo paths are written relative to that folder's parent
#'   when inside it.
#'
#' @return A list with \code{placettes}, \code{arbres} (video inventory after
#'   reconciliation, without \code{faux_positif}), \code{agregats} (tagged
#'   \code{\link{aggregate_plot_metrics}} output), \code{validation},
#'   \code{a_completer} and \code{a_verifier} (subsets of \code{arbres} by
#'   \code{etat_detection}), \code{classique_conserve} (plots whose classical
#'   inventory stayed in the main layers), \code{ndp} (integer, NDP level of
#'   \code{agregats}), \code{alertes} (\code{plot_id}, \code{uuid},
#'   \code{motif}, \code{dbh_provisoire}, \code{dbh_definitif},
#'   \code{detail}: reconciliation, field data and phone centres) and
#'   \code{numeros_modifies} (reconciliation), \code{field_data_gpkg}
#'   (path or \code{NULL}), \code{perches} (trees with
#'   \code{sous_placette = "perches"}, schema 1.8.0: kept out of
#'   \code{arbres}, of the reconciliation and of the aggregates) and
#'   \code{calibration_exclues} (\code{plot_id}, \code{motif}: the
#'   \code{calibration_lidar} plots not closed
#'   (\code{calibration_non_close}) or with \code{coupe_recente = "oui"}
#'   (\code{calibration_coupe_recente}); each also raises an alert of the
#'   same \code{motif}).
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @export
importer_inventaire_video <- function(gpkg = NULL, resultats = NULL, field_data_gpkg = NULL,
                                      plan = NULL, priorite = c("classique", "video"),
                                      region = "BFC", terrain = NULL, dossier_photos = NULL) {
  priorite <- match.arg(priorite)
  if (is.null(gpkg) && is.null(terrain)) {
    cli::cli_abort("Give the QField copy {.arg gpkg}, the Groma field data {.arg terrain}, or both.")
  }
  g <- if (!is.null(gpkg)) .iv_lire(gpkg)
  alertes_terrain <- NULL
  if (!is.null(terrain)) {
    # Saisies envoyees par Groma (terrain.zip) : elles remplacent la copie de
    # QField pour leurs placettes (schema 1.5.0).
    base <- if (!is.null(field_data_gpkg)) dirname(field_data_gpkg) else
      if (is.character(gpkg)) dirname(gpkg) else NULL
    if (is.null(dossier_photos)) dossier_photos <- file.path(base %||% tempdir(), "photos")
    ter <- .iv_lire_terrain(.iv_terrain_archives(terrain), dossier_photos, base)
    if (!is.null(ter$placettes)) {
      appl <- .iv_appliquer_terrain(g, ter)
      g <- appl$g
      alertes_terrain <- appl$alertes
    }
  }
  if (is.null(g$placettes) || !nrow(g$placettes)) {
    cli::cli_abort("No plot to import.")
  }
  placettes <- .iv_normaliser_placettes(sf::st_transform(g$placettes, 2154))
  arbres <- g$arbres
  if (is.null(arbres)) arbres <- .iv_conformer(NULL, schema_inventaire_video("arbres"), "POINT")
  arbres <- .iv_normaliser_arbres(sf::st_transform(arbres, 2154))
  # Perches (schema 1.8.0) : ni numerotees ni rapprochees ni comptees avec
  # l'inventaire (leur diametre est sous seuil_diam_cm) ; gardees a part.
  est_perche <- !is.na(arbres$sous_placette) & arbres$sous_placette == "perches"
  perches <- arbres[est_perche, ]
  arbres <- arbres[!est_perche, ]
  alertes <- list()
  modifies <- list()

  # Rapprochement provisoire -> définitif, placette par placette.
  par_plot <- .iv_lire_resultats(resultats)
  centres <- g$centres_mesures
  for (pid in intersect(names(par_plot), placettes$plot_id)) {
    p <- placettes[placettes$plot_id == pid, ][1, ]
    centre <- if (!is.null(centres) && pid %in% centres$plot_id) {
      centres[centres$plot_id == pid, ]   # le plus récent : rapprocher_arbres()
    } else {
      sf::st_coordinates(p)[1, 1:2]
    }
    num <- function(col, defaut) {
      v <- if (col %in% names(p)) p[[col]] else NA
      if (is.na(v)) defaut else v
    }
    prov <- arbres[arbres$plot_id == pid, ]
    r <- rapprocher_arbres(prov, par_plot[[pid]], centre = centre,
                           convergence_deg = num("convergence_deg", 0),
                           rayon_m = num("rayon_m", 15),
                           seuil_diam_cm = num("seuil_diam_cm", 7.5),
                           unite_azimut = num("unite_azimut", "deg"))
    r$arbres$plot_id <- pid
    garde <- intersect(names(arbres), names(r$arbres))
    reste <- arbres[arbres$plot_id != pid, ]
    nouveau <- r$arbres[, garde]
    sf::st_geometry(nouveau) <- "geom_tmp"
    names(nouveau)[names(nouveau) == "geom_tmp"] <- attr(arbres, "sf_column")
    sf::st_geometry(nouveau) <- attr(arbres, "sf_column")
    arbres <- rbind(reste, nouveau[, names(reste)])
    placettes$etat_traitement[placettes$plot_id == pid] <- "definitif"
    if (nrow(r$alertes)) alertes[[pid]] <- cbind(plot_id = pid, r$alertes)
    if (nrow(r$numeros_modifies)) modifies[[pid]] <- cbind(plot_id = pid, r$numeros_modifies)
  }

  # Essence d'arbre -> type de peuplement nemeton (décision 1).
  if ("essence_arbre" %in% names(arbres)) {
    a_essence <- !.iv_vide(arbres$essence_arbre)
    arbres$espece[a_essence] <- .iv_espece_depuis_essence(arbres$essence_arbre[a_essence], region)
  }
  if ("etat_detection" %in% names(arbres)) {
    arbres <- arbres[is.na(arbres$etat_detection) | arbres$etat_detection != "faux_positif", ]
  }

  validation <- valider_inventaire_video(list(placettes = placettes,
                                              arbres = arbres,
                                              centres_mesures = g$centres_mesures,
                                              cibles = g$cibles),
                                         plan = plan, region = region)
  if (!validation$ok) {
    cli::cli_warn("The video inventory has {nrow(validation$errors)} validation error{?s}.")
  }

  # Agrégats par groupe de rayon.
  rayon <- as.numeric(.iv_col(placettes, "rayon_m", NA_real_))
  rayon[is.na(rayon)] <- 15
  agregats <- do.call(rbind, lapply(sort(unique(rayon)), function(r) {
    aggregate_plot_metrics(placettes[rayon == r, ],
                           arbres[arbres$plot_id %in% placettes$plot_id[rayon == r], ],
                           plot_radius = r)
  }))
  agregats <- tag_field_data_sources(agregats, placettes, arbres, source = "inventaire_video")

  classique_conserve <- character(0)
  if (!is.null(field_data_gpkg)) {
    classique_conserve <- .iv_fusionner(field_data_gpkg, placettes, arbres, priorite)
  }
  etat <- as.character(.iv_col(arbres, "etat_detection", NA_character_))

  vide_alertes <- data.frame(plot_id = character(0), uuid = character(0), motif = character(0),
                             dbh_provisoire = numeric(0), dbh_definitif = numeric(0),
                             detail = character(0))
  # Centres au GNSS du telephone (schema 1.6.0) et saisies du terrain
  tel <- .iv_centres_telephone(g$centres_mesures)
  tel <- tel[tel$plot_id %in% placettes$plot_id, , drop = FALSE]
  # Placettes de calibration a exclure (schema 1.8.0)
  excl <- .iv_calibration_exclues(placettes)
  detail_excl <- c(calibration_non_close = "calibration_lidar plot not closed in Groma (cloturee_le empty): excluded from the calibration",
                   calibration_coupe_recente = "calibration_lidar plot with a recent cut (coupe_recente = oui): excluded from the calibration")
  autres <- list(alertes_terrain, if (nrow(tel)) data.frame(
    plot_id = tel$plot_id, uuid = NA_character_, motif = "centre_telephone",
    detail = sprintf("precision_h_m = %s", tel$precision_h_m), stringsAsFactors = FALSE),
    if (nrow(excl)) data.frame(
      plot_id = excl$plot_id, uuid = NA_character_, motif = excl$motif,
      detail = unname(detail_excl[excl$motif]), stringsAsFactors = FALSE))
  for (a in Filter(function(x) !is.null(x) && nrow(x), autres)) {
    a$dbh_provisoire <- NA_real_
    a$dbh_definitif <- NA_real_
    alertes[[length(alertes) + 1L]] <- a[, names(vide_alertes)]
  }
  alertes <- lapply(alertes, function(a) {
    if (!"detail" %in% names(a)) a$detail <- NA_character_
    a[, names(vide_alertes)]
  })
  vide_modifies <- data.frame(plot_id = character(0), uuid = character(0),
                              ancien = character(0), nouveau = character(0))
  list(placettes = placettes, arbres = arbres, agregats = agregats,
       validation = validation,
       perches = perches,
       calibration_exclues = excl,
       a_completer = arbres[!is.na(etat) & etat == "a_completer", ],
       a_verifier = arbres[!is.na(etat) & etat == "a_verifier", ],
       classique_conserve = classique_conserve,
       ndp = as.integer(detect_ndp(agregats)$level),
       alertes = if (length(alertes)) do.call(rbind, unname(alertes)) else vide_alertes,
       numeros_modifies = if (length(modifies)) do.call(rbind, unname(modifies)) else vide_modifies,
       field_data_gpkg = field_data_gpkg)
}

#' Send video-inventory trees back to the field
#'
#' Builds a new QField project (\code{.qgz}) for the plots that still hold
#' trees to complete or to check after \code{\link{importer_inventaire_video}}
#' (groma brief, section 4, option). The GeoPackage
#' \code{inventaire_video.gpkg} keeps \strong{all} the reconciled trees of
#' those plots, so that importing it again replaces the plots without losing
#' any tree; only the display of the \code{arbres} layer is filtered on
#' \code{etat_detection} (QGIS \code{subset}), and it can be turned off with
#' \code{filtrer = FALSE}.
#'
#' The other layers (\code{centres_mesures}, \code{cibles},
#' \code{detections}, \code{houppiers}) are copied for the same plots from
#' \code{gpkg} when given, and left empty otherwise. Layers are written as by
#' \code{\link{creer_projet_inventaire_video}} (no spatial index on
#' \code{placettes}, \code{arbres}, \code{detections}; SQLite triggers).
#'
#' @param import Result of \code{\link{importer_inventaire_video}} (list with
#'   \code{placettes} and \code{arbres}).
#' @param gpkg Optional path of the \code{inventaire_video.gpkg} returned from
#'   the field, for the other layers.
#' @param rasters Optional directory holding the per-plot GeoTIFFs
#'   (\code{<plot_id>_mnt.tif}, \code{<plot_id>_mnh.tif}), e.g. the
#'   \code{rasters/} folder of the original \code{.qgz}; the files of the
#'   selected plots are copied.
#' @param etats States of \code{etat_detection} to send back. Default
#'   \code{c("a_completer", "a_verifier")}.
#' @param filtrer Logical. Filter the display of \code{arbres} on
#'   \code{etats}. Default \code{TRUE}.
#' @param output_dir Destination directory.
#' @param project_name File name of the \code{.qgz} (\code{^[A-Za-z0-9_-]+$}).
#'   Default \code{"inventaire_video_retour"}.
#' @param overwrite Logical. Overwrite an existing \code{.qgz}. Default
#'   \code{TRUE}.
#'
#' @return Absolute path to the \code{.qgz} (invisibly), with attribute
#'   \code{plot_ids} (plots sent back) and \code{n_arbres} (trees in
#'   \code{etats}). As with \code{\link{creer_projet_inventaire_video}}, the
#'   \code{.qml} plugin and a ready-to-open \code{<project_name>/} folder are
#'   written next to it.
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @export
renvoyer_inventaire_video <- function(import, gpkg = NULL, rasters = NULL,
                                      etats = c("a_completer", "a_verifier"),
                                      filtrer = TRUE, output_dir,
                                      project_name = "inventaire_video_retour",
                                      overwrite = TRUE) {
  if (!is.list(import) || is.null(import$placettes) || is.null(import$arbres)) {
    cli::cli_abort("{.arg import} must be the result of {.fn importer_inventaire_video}.")
  }
  dom <- attr(schema_inventaire_video(), "domaines")$etat_detection
  inconnus <- setdiff(etats, dom)
  if (!length(etats) || length(inconnus)) {
    cli::cli_abort(c("{.arg etats} must be values of {.val etat_detection}.",
                     i = "Allowed: {.val {dom}}."))
  }
  if (!is.character(project_name) || length(project_name) != 1L ||
      is.na(project_name) || !grepl("^[A-Za-z0-9_-]+$", project_name)) {
    cli::cli_abort(c(
      "{.arg project_name} must be a single name made of letters, digits, {.val _} or {.val -}.",
      "x" = "Got {.val {project_name}}."
    ))
  }
  rlang::check_installed(c("DBI", "RSQLite"), reason = "to install the GeoPackage triggers.")

  arbres <- sf::st_transform(import$arbres, 2154)
  etat <- as.character(.iv_col(arbres, "etat_detection", NA_character_))
  cibles <- !is.na(etat) & etat %in% etats
  if (!any(cibles)) {
    cli::cli_abort("No tree in state {.val {etats}}: nothing to send back.")
  }
  plot_ids <- sort(unique(as.character(arbres$plot_id[cibles])))
  placettes <- sf::st_transform(import$placettes, 2154)
  placettes <- placettes[placettes$plot_id %in% plot_ids, ]
  # Les perches des memes placettes repartent avec elles (jamais perdues).
  arbres <- rbind_perches(arbres, import$perches)
  arbres <- arbres[arbres$plot_id %in% plot_ids, ]

  dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)
  output_dir <- normalizePath(output_dir, winslash = "/", mustWork = TRUE)
  qgz_path <- file.path(output_dir, paste0(project_name, ".qgz"))
  .iv_verifier_sortie(qgz_path, overwrite)
  stage <- tempfile("inventaire_video_retour_")
  dir.create(file.path(stage, "rasters"), recursive = TRUE)
  on.exit(unlink(stage, recursive = TRUE), add = TRUE)
  gpkg_rel <- "inventaire_video.gpkg"
  sortie <- file.path(stage, gpkg_rel)
  schema <- schema_inventaire_video()

  # Couches annexes des mêmes placettes, depuis le GeoPackage de terrain.
  annexe <- function(couche) {
    if (is.null(gpkg) || !couche %in% sf::st_layers(gpkg)$name) return(NULL)
    # Table `projet` sans géométrie : st_read prévient qu'il rend un data.frame.
    x <- suppressWarnings(sf::st_read(gpkg, layer = couche, quiet = TRUE))
    # projet, parcelles, ugf : copiées telles quelles (carte de Groma).
    if (couche %in% c("projet", "parcelles", "ugf")) return(if (nrow(x)) x)
    if (!nrow(x) || !"plot_id" %in% names(x)) return(NULL)
    sf::st_transform(x[x$plot_id %in% plot_ids, ], 2154)
  }
  projet_nom <- NA_character_
  for (couche in names(schema)) {
    champs <- schema[[couche]]
    x <- switch(couche, placettes = placettes, arbres = arbres, annexe(couche))
    if (couche == "projet" && !is.null(x) && nrow(x)) projet_nom <- as.character(x$projet_nom[1])
    x <- .iv_conformer(x, champs, attr(champs, "geometrie"))
    .iv_ecrire_couche(x, sortie, couche, attr(champs, "index_spatial"))
  }
  .iv_poser_declencheurs(sortie)

  fichiers_r <- character(0)
  if (!is.null(rasters)) {
    candidats <- file.path("rasters", c(paste0(plot_ids, "_mnt.tif"),
                                        paste0(plot_ids, "_mnh.tif")))
    for (f in candidats) {
      src <- file.path(rasters, basename(f))
      if (file.exists(src) && file.copy(src, file.path(stage, f))) {
        fichiers_r <- c(fichiers_r, f)
      }
    }
  }

  subset <- if (isTRUE(filtrer)) {
    sprintf('"etat_detection" IN (%s)', paste0("'", etats, "'", collapse = ", "))
  }
  rayon <- as.numeric(.iv_col(placettes, "rayon_m", NA_real_))
  rayon[is.na(rayon)] <- 15
  bbox <- tryCatch(sf::st_bbox(sf::st_buffer(placettes, rayon + 10)),
                   error = function(e) NULL)
  .iv_empaqueter(stage, gpkg_rel, fichiers_r, schema, bbox, project_name,
                 qgz_path, subset_arbres = subset, projet_nom = projet_nom)
  cli::cli_alert_success(
    "Field return project created: {.path {qgz_path}} ({sum(cibles)} tree{?s}, {length(plot_ids)} plot{?s})"
  )
  attr(qgz_path, "plot_ids") <- plot_ids
  attr(qgz_path, "n_arbres") <- sum(cibles)
  invisible(qgz_path)
}

# Arbres d'inventaire puis perches (colonnes communes ; NULL ou vide ignore).
rbind_perches <- function(arbres, perches) {
  if (is.null(perches) || !nrow(perches)) return(arbres)
  .iv_empiler(arbres, perches)
}

# Empile deux sf aux colonnes différentes (colonnes manquantes à NA).
.iv_empiler <- function(a, b) {
  if (is.null(a) || !nrow(a)) return(b)
  if (is.null(b) || !nrow(b)) return(a)
  b <- sf::st_transform(b, sf::st_crs(a))
  geo_a <- attr(a, "sf_column")
  sf::st_geometry(b) <- sf::st_geometry(b)
  names(b)[names(b) == attr(b, "sf_column")] <- geo_a
  sf::st_geometry(b) <- geo_a
  cols <- union(setdiff(names(a), geo_a), setdiff(names(b), geo_a))
  for (col in setdiff(cols, names(a))) a[[col]] <- NA
  for (col in setdiff(cols, names(b))) b[[col]] <- NA
  rbind(a[, c(cols, geo_a)], b[, c(cols, geo_a)])
}

# Fusion par plot_id dans data/field_data.gpkg, sans rien écraser.
.iv_fusionner <- function(chemin, placettes, arbres, priorite) {
  lire <- function(couche) {
    if (file.exists(chemin) && couche %in% sf::st_layers(chemin)$name) {
      sf::st_read(chemin, layer = couche, quiet = TRUE)
    } else NULL
  }
  marquer <- function(x, source) {
    if (is.null(x)) return(NULL)
    if (!"source" %in% names(x)) x$source <- source
    x$source[is.na(x$source)] <- source
    x
  }
  p_ex <- marquer(lire("placettes"), "inventaire_terrain")
  a_ex <- marquer(lire("arbres"), "inventaire_terrain")
  p_alt <- lire("placettes_alternatives")
  a_alt <- lire("arbres_alternatives")
  placettes$source <- "inventaire_video"
  arbres$source <- "inventaire_video"

  communs <- if (is.null(p_ex)) character(0) else intersect(placettes$plot_id, p_ex$plot_id)
  if (priorite == "video" && length(communs)) {
    # La version vidéo prend la place principale, l'ancienne va à côté.
    p_alt <- .iv_empiler(p_alt, p_ex[p_ex$plot_id %in% communs, ])
    if (!is.null(a_ex)) a_alt <- .iv_empiler(a_alt, a_ex[a_ex$plot_id %in% communs, ])
    p_ex <- p_ex[!p_ex$plot_id %in% communs, ]
    if (!is.null(a_ex)) a_ex <- a_ex[!a_ex$plot_id %in% communs, ]
    p_main <- .iv_empiler(p_ex, placettes)
    a_main <- .iv_empiler(a_ex, arbres)
  } else {
    p_alt <- .iv_empiler(p_alt, placettes[placettes$plot_id %in% communs, ])
    a_alt <- .iv_empiler(a_alt, arbres[arbres$plot_id %in% communs, ])
    p_main <- .iv_empiler(p_ex, placettes[!placettes$plot_id %in% communs, ])
    a_main <- .iv_empiler(a_ex, arbres[!arbres$plot_id %in% communs, ])
  }

  conserve <- if (priorite == "classique") communs else character(0)
  .atomic_write(chemin, function(tmp) {
    if (file.exists(chemin)) file.copy(chemin, tmp)
    for (couche in c("placettes", "arbres", "placettes_alternatives", "arbres_alternatives")) {
      x <- switch(couche, placettes = p_main, arbres = a_main,
                  placettes_alternatives = p_alt, arbres_alternatives = a_alt)
      if (!is.null(x)) {
        sf::st_write(x, tmp, layer = couche, quiet = TRUE, append = FALSE, delete_layer = TRUE)
      }
    }
  })
  # Placettes dont l'inventaire classique reste dans les couches principales.
  conserve
}


# ---- Client du serveur Groma ------------------------------------------

.groma_requete <- function(url, jeton, chemin) {
  rlang::check_installed("httr2", reason = "to talk to the Groma server.")
  req <- httr2::request(sub("/+$", "", url))
  req <- httr2::req_url_path_append(req, chemin)
  if (!is.null(jeton) && nzchar(jeton)) req <- httr2::req_auth_bearer_token(req, jeton)
  httr2::req_timeout(req, 60)
}

#' Groma server client
#'
#' \code{groma_etat_placettes()} lists the plots known to the Groma server
#' (\code{GET /placettes}) and their processing state.
#' \code{groma_telecharger_resultats()} downloads, for each plot, the
#' definitive result (\code{GET /placettes/{plot_id}/resultat.gpkg}), the
#' reports (\code{rapport.json}, \code{rapport.html}) and the field data
#' entered in Groma (\code{terrain.zip}, schema 1.5.0; HTTP 404 while
#' nothing was sent, without warning). Without \code{etat}, each call
#' downloads everything afresh. With \code{etat}, \code{terrain.zip} is
#' requested only for plots whose \code{terrain_envoye_le} is set, and only
#' when it differs from the date of the last download (kept next to the
#' archive in \code{<plot_id>_terrain.envoye_le}); otherwise the archive on
#' disk is kept. Requires \pkg{httr2}.
#'
#' @param url Base URL of the Groma server.
#' @param jeton Bearer token (\code{NULL} for none).
#' @param plot_ids Character vector of plots to download.
#' @param dossier Destination directory (created if needed).
#' @param fichiers Files to download per plot. Default all four.
#' @param etat Optional data.frame returned by \code{groma_etat_placettes()}:
#'   \code{terrain.zip} is then downloaded only when its
#'   \code{terrain_envoye_le} changed. Default \code{NULL} (download all).
#'
#' @return \code{groma_etat_placettes()}: a data.frame, one row per plot (with \code{terrain_envoye_le} since schema 1.5.0; a plot with field data only has \code{etat = "sans_paquet"}).
#'   \code{groma_telecharger_resultats()}: character vector of the downloaded
#'   (or kept up-to-date) files (\code{<plot_id>_<fichier>}), with the
#'   attribute \code{detail}, a data.frame \code{plot_id}, \code{fichier},
#'   \code{chemin} (\code{NA} when the download failed or nothing was sent),
#'   \code{statut} (HTTP status, \code{NA} when no request was made) and
#'   \code{telecharge} (\code{TRUE} when the file was downloaded by this call).
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @export
groma_etat_placettes <- function(url, jeton = NULL) {
  resp <- httr2::req_perform(.groma_requete(url, jeton, "placettes"))
  corps <- httr2::resp_body_json(resp, simplifyVector = TRUE)
  if (is.list(corps) && !is.data.frame(corps) && !is.null(corps$placettes)) {
    corps <- corps$placettes
  }
  as.data.frame(corps, stringsAsFactors = FALSE)
}

#' @rdname groma_etat_placettes
#' @export
groma_telecharger_resultats <- function(url, jeton = NULL, plot_ids, dossier,
                                        fichiers = c("resultat.gpkg", "rapport.json",
                                                     "rapport.html", "terrain.zip"),
                                        etat = NULL) {
  if (any(!grepl("^[A-Za-z0-9_.-]+$", plot_ids))) {
    cli::cli_abort("{.arg plot_ids} must be made of letters, digits, {.val _}, {.val .} or {.val -}.")
  }
  fichiers <- match.arg(fichiers, several.ok = TRUE)
  envois <- .groma_envois_terrain(etat, plot_ids)
  dir.create(dossier, showWarnings = FALSE, recursive = TRUE)
  lignes <- list()
  for (pid in plot_ids) {
    for (f in fichiers) {
      cible <- file.path(dossier, paste0(pid, "_", f))
      if (f == "terrain.zip" && !is.null(envois)) {
        # Date d'envoi connue : rien d'envoye -> pas de requete ; meme date
        # que le dernier telechargement (fichier temoin) -> archive gardee.
        envoi <- envois[[pid]]
        temoin <- file.path(dossier, paste0(pid, "_terrain.envoye_le"))
        if (is.na(envoi)) {
          lignes[[length(lignes) + 1L]] <- data.frame(
            plot_id = pid, fichier = f, chemin = NA_character_, statut = NA_integer_,
            telecharge = FALSE, stringsAsFactors = FALSE)
          next
        }
        if (file.exists(cible) && file.exists(temoin) &&
              identical(readLines(temoin, n = 1L, warn = FALSE), envoi)) {
          lignes[[length(lignes) + 1L]] <- data.frame(
            plot_id = pid, fichier = f, chemin = cible, statut = NA_integer_,
            telecharge = FALSE, stringsAsFactors = FALSE)
          next
        }
      }
      req <- httr2::req_error(.groma_requete(url, jeton, c("placettes", pid, f)),
                              is_error = function(resp) FALSE)
      resp <- httr2::req_perform(req)
      statut <- httr2::resp_status(resp)
      chemin <- NA_character_
      if (statut < 300) {
        writeBin(httr2::resp_body_raw(resp), cible)
        chemin <- cible
        if (f == "terrain.zip" && !is.null(envois)) {
          writeLines(envois[[pid]], file.path(dossier, paste0(pid, "_terrain.envoye_le")))
        }
      } else if (!(f == "terrain.zip" && statut == 404L)) {
        # terrain.zip absent (404) : rien n'a ete saisi dans Groma, normal
        cli::cli_warn("Groma: {.val {pid}}/{f} unavailable (HTTP {statut}).")
      }
      lignes[[length(lignes) + 1L]] <- data.frame(plot_id = pid, fichier = f, chemin = chemin,
                                                  statut = statut, telecharge = statut < 300,
                                                  stringsAsFactors = FALSE)
    }
  }
  detail <- do.call(rbind, lignes)
  chemins <- detail$chemin[!is.na(detail$chemin)]
  attr(chemins, "detail") <- detail
  chemins
}

# Dates d'envoi du terrain (`terrain_envoye_le` de groma_etat_placettes()),
# nommees par plot_id ; NA = rien d'envoye (ou placette inconnue). NULL sans
# `etat`, ou si `etat` n'a pas la colonne (serveur anterieur au schema 1.5.0).
.groma_envois_terrain <- function(etat, plot_ids) {
  if (is.null(etat)) return(NULL)
  if (!is.data.frame(etat) || !"plot_id" %in% names(etat)) {
    cli::cli_abort("{.arg etat} must be the data.frame returned by {.fn groma_etat_placettes}.")
  }
  if (!"terrain_envoye_le" %in% names(etat)) return(NULL)
  envoi <- as.character(etat$terrain_envoye_le)[match(plot_ids, as.character(etat$plot_id))]
  envoi[!is.na(envoi) & !nzchar(envoi)] <- NA_character_
  stats::setNames(as.list(envoi), plot_ids)
}

# Empreinte SHA-256 d'un fichier (openssl, installé avec httr2).
.groma_sha256 <- function(chemin) {
  con <- file(chemin, "rb")
  on.exit(close(con), add = TRUE)
  # unclass : la classe c("hash", "sha256") n'est pas sérialisable en JSON.
  unclass(as.character(openssl::sha256(con)))
}

# Envoi d'une requête : seule une erreur de connexion devient « serveur
# injoignable » ; toute autre erreur remonte telle quelle.
.groma_envoyer <- function(req, url) {
  tryCatch(httr2::req_perform(req), httr2_failure = function(e) {
    cli::cli_abort("Groma server unreachable at {.url {url}}.", parent = e)
  })
}

# Erreur HTTP du serveur Groma, message selon le statut.
.groma_verifier <- function(resp, quoi) {
  statut <- httr2::resp_status(resp)
  if (statut < 300) return(invisible(resp))
  msg <- switch(as.character(statut),
    "401" = "Groma server refused the token (HTTP 401).",
    "403" = "Groma server refused the token (HTTP 403).",
    "413" = "Project too large for the Groma server (HTTP 413).",
    "422" = "A file was altered during the upload: the server's checksum differs (HTTP 422).",
    sprintf("Groma server error on %s (HTTP %d).", quoi, statut))
  cli::cli_abort(msg)
}

#' Publish the video inventory QField project on the Groma server
#'
#' Sends the \code{.qgz} built by \code{\link{creer_projet_inventaire_video}}
#' (and its plugin \code{<same name>.qml} when present next to it) to the
#' Groma server, which offers it to the phone (\dQuote{Projets du
#' serveur}). The project is identified by \code{projet_id}, read from the
#' \code{projet} table of the GeoPackage inside the \code{.qgz}.
#'
#' Calls, with the bearer token: \code{PUT
#' {url}/projets/{projet_id}/qfield/fichiers/{nom}} (raw body) for the
#' \code{.qgz}, then the \code{.qml}; then \code{POST
#' {url}/projets/{projet_id}/qfield/publier} with \code{projet_nom},
#' \code{fichiers} (\code{nom}, \code{sha256}, \code{taille}),
#' \code{genere_le} and \code{nemeton_version}. Requires \pkg{httr2} and
#' \pkg{openssl}.
#'
#' @param qgz Path to the \code{.qgz}.
#' @param url Base URL of the Groma server.
#' @param jeton Bearer token (\code{NULL} for none).
#' @param projet_nom Optional display name; default \code{projet_nom} of the
#'   \code{projet} table.
#'
#' @return Invisibly, a list \code{projet_id}, \code{version} (as returned by
#'   the server, \code{NA} when absent) and \code{taille} (bytes sent).
#'
#' @section Lifecycle:
#' Experimental (spec 061).
#'
#' @export
groma_envoyer_projet <- function(qgz, url, jeton = NULL, projet_nom = NULL) {
  rlang::check_installed(c("httr2", "openssl"), reason = "to publish on the Groma server.")
  if (!is.character(qgz) || length(qgz) != 1L || !file.exists(qgz)) {
    cli::cli_abort("{.arg qgz} must be the path of an existing {.file .qgz}.")
  }
  # projet_id / projet_nom : table `projet` du GeoPackage du .qgz.
  tmp <- tempfile("groma_envoi_")
  dir.create(tmp)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  contenu <- utils::unzip(qgz, list = TRUE)$Name
  gpkg <- grep("\\.gpkg$", contenu, value = TRUE)[1]
  projet <- if (!is.na(gpkg)) tryCatch({
    utils::unzip(qgz, files = gpkg, exdir = tmp)
    suppressWarnings(sf::st_read(file.path(tmp, gpkg), layer = "projet", quiet = TRUE))
  }, error = function(e) NULL)
  pid <- if (!is.null(projet) && nrow(projet)) as.character(projet$projet_id[1]) else NA_character_
  if (is.na(pid) || !grepl("^[A-Za-z0-9_.-]{1,64}$", pid)) {
    cli::cli_abort(c(
      "No valid {.field projet_id} in the {.val projet} table of {.path {basename(qgz)}}.",
      i = "Build the project with {.fn creer_projet_inventaire_video} and {.arg project_path}."
    ))
  }
  if (is.null(projet_nom)) projet_nom <- as.character(projet$projet_nom[1])

  qml <- sub("\\.qgz$", ".qml", qgz)
  fichiers <- c(qgz, if (file.exists(qml)) qml)
  decrit <- lapply(fichiers, function(f) {
    list(nom = basename(f), sha256 = .groma_sha256(f), taille = unname(file.size(f)))
  })
  for (f in fichiers) {
    req <- .groma_requete(url, jeton, c("projets", pid, "qfield", "fichiers", basename(f)))
    req <- httr2::req_method(req, "PUT")
    req <- httr2::req_body_file(req, f, type = "application/octet-stream")
    req <- httr2::req_error(req, is_error = function(resp) FALSE)
    resp <- .groma_envoyer(req, url)
    .groma_verifier(resp, basename(f))
  }
  req <- .groma_requete(url, jeton, c("projets", pid, "qfield", "publier"))
  req <- httr2::req_method(req, "POST")
  req <- httr2::req_body_json(req, list(
    projet_nom = projet_nom, fichiers = decrit,
    genere_le = format(as.POSIXct(file.mtime(qgz)), "%Y-%m-%dT%H:%M:%S%z"),
    nemeton_version = as.character(utils::packageVersion("nemeton"))
  ), auto_unbox = TRUE)
  req <- httr2::req_error(req, is_error = function(resp) FALSE)
  resp <- .groma_envoyer(req, url)
  .groma_verifier(resp, "publier")
  corps <- tryCatch(httr2::resp_body_json(resp), error = function(e) list())
  cli::cli_alert_success("Project {.val {pid}} published on the Groma server.")
  invisible(list(projet_id = pid, version = corps$version %||% NA,
                 taille = sum(vapply(decrit, `[[`, numeric(1), "taille"))))
}
