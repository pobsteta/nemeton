#' Normalize indicator values
#'
#' Transforms indicator values to a common scale for comparison and aggregation.
#'
#' @param data An \code{sf} object or data.frame containing indicator values
#' @param indicators Character vector of indicator column names to normalize.
#'   If NULL, auto-detects indicator columns.
#' @param method Character. Normalization method. Options:
#'   \itemize{
#'     \item "minmax" - Min-max normalization to 0-100 scale (default)
#'     \item "zscore" - Z-score standardization (mean=0, sd=1)
#'     \item "quantile" - Quantile normalization (0-100 based on percentile rank)
#'   }
#' @param suffix Character. Suffix to add to normalized column names. Default "_norm".
#' @param keep_original Logical. Keep original indicator columns? Default TRUE.
#' @param na.rm Logical. Remove NA values before normalization? Default TRUE.
#'   With `FALSE`, a single NA in the reference makes the bounds unknown and
#'   the whole normalized column is NA.
#' @param reference_data Optional data.frame with reference values for normalization.
#'   Useful for normalizing new data using parameters from a reference dataset.
#'
#' @return The input data with added normalized columns
#'
#' @details
#' \strong{Normalization methods:}
#'
#' \itemize{
#'   \item \strong{Min-max (0-100)}: \code{norm = (value - min) / (max - min) * 100}
#'     - Preserves the original distribution shape
#'     - Sensitive to outliers
#'     - Interpretable scale (0 = worst, 100 = best)
#'
#'   \item \strong{Z-score}: \code{norm = (value - mean) / sd}
#'     - Centers data around 0
#'     - Units in standard deviations
#'     - Less sensitive to outliers
#'
#'   \item \strong{Quantile}: \code{norm = percentile_rank * 100}
#'     - Robust to outliers
#'     - Creates uniform distribution
#'     - 0 = lowest percentile, 100 = highest
#' }
#'
#' \strong{Fewer than 3 units.} When the scale is drawn from the units
#' themselves (no \code{reference_data}), fewer than 3 non-missing values give
#' no reference scale: the result is \code{NA} (not 50, 0 or a rank) with a
#' warning of class \code{nemeton_warning_reference_trop_petite} naming the
#' indicator. From 3 values on, identical values still give 50 (min-max) or 0
#' (z-score), with a warning. An explicit \code{reference_data} is a chosen
#' scale and stays accepted from 2 values (e.g. two bounds).
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @examples
#' \dontrun{
#' # Normalize all indicators with min-max
#' normalized <- normalize_indicators(
#'   results,
#'   indicators = c("carbon", "biodiversity", "water"),
#'   method = "minmax"
#' )
#'
#' # Z-score normalization
#' normalized_z <- normalize_indicators(
#'   results,
#'   method = "zscore",
#'   suffix = "_z"
#' )
#'
#' # Normalize using reference dataset
#' new_normalized <- normalize_indicators(
#'   new_data,
#'   indicators = c("carbon", "water"),
#'   reference_data = reference_results
#' )
#' }
#'
#' @seealso \code{\link{create_composite_index}}
#'
#' @export
normalize_indicators <- function(data,
                                 indicators = NULL,
                                 method = c("minmax", "zscore", "quantile"),
                                 suffix = "_norm",
                                 keep_original = TRUE,
                                 na.rm = TRUE,
                                 reference_data = NULL) {
  # Match method argument
  method <- match.arg(method)

  # Auto-detect indicators if not specified
  if (is.null(indicators)) {
    all_cols <- names(data)

    # v0.6.0+ indicator names (family_subname format)
    known_indicators <- list_indicators()
    v6_indicators <- intersect(all_cols, known_indicators)

    # v0.2.0+ family indicators (C1, C2, W1, etc.)
    family_pattern <- "^[A-Z][0-9]" # Matches C1, W1, F1, etc.
    family_indicators <- grep(family_pattern, all_cols, value = TRUE)

    # Family index columns (family_carbon, famille_carbone, etc.)
    family_index_pattern <- "^(family|famille)_"
    family_index_indicators <- grep(family_index_pattern, all_cols, value = TRUE)

    # Combine all
    indicators <- unique(c(
      v6_indicators,
      family_indicators,
      family_index_indicators
    ))

    # Une colonne déjà normalisée (`C1_norm`, `famille_carbone_norm`) matche
    # aussi les motifs ci-dessus : sans ce filtre, elle était renormalisée en
    # `C1_norm_norm` (audit 1.0).
    deja_norm <- endsWith(indicators, "_norm")
    if (nzchar(suffix)) deja_norm <- deja_norm | endsWith(indicators, suffix)
    indicators <- indicators[!deja_norm]

    if (length(indicators) == 0) {
      cli::cli_abort(c(
        msg("viz_no_indicators"),
        "i" = msg("viz_specify_indicators"),
        ">" = "Example: {.code indicators = c('carbon', 'water')} or {.code c('C1', 'W1')}"
      ))
    }

    n_ind <- length(indicators)
    ind_list <- paste(indicators, collapse = ", ")
    msg_info("normalize_auto_detected", n_ind, ind_list)
  }

  # Validate that indicators exist
  missing <- setdiff(indicators, names(data))
  if (length(missing) > 0) {
    missing_str <- paste(missing, collapse = ", ")
    msg_error("normalize_missing", missing_str)
  }

  # Create result data
  result <- data

  # Normalize each indicator
  for (ind in indicators) {
    values <- data[[ind]]

    explicite <- FALSE
    # Use reference data if provided
    if (!is.null(reference_data)) {
      if (!ind %in% names(reference_data)) {
        msg_warn("normalize_ref_missing", ind)
        ref_values <- values
      } else {
        ref_values <- reference_data[[ind]]
        explicite <- TRUE
      }
    } else {
      ref_values <- values
    }

    # Normalize
    normalized <- normalize_vector(
      values,
      method = method,
      reference = ref_values,
      na.rm = na.rm,
      echelle_explicite = explicite,
      nom = ind
    )

    # Add to result
    new_col <- paste0(ind, suffix)
    result[[new_col]] <- normalized

    # Optionally remove original (but not if we're replacing in-place)
    if (!keep_original && suffix != "") {
      result[[ind]] <- NULL
    }
  }

  # Preserve class (sf if input was sf)
  if (inherits(data, "sf") && !inherits(result, "sf")) {
    class(result) <- class(data)
  }

  # Add metadata if it's a nemeton object
  if (inherits(data, "nemeton_units")) {
    meta <- attr(data, "metadata")
    meta$normalized_at <- Sys.time()
    meta$normalization_method <- method
    meta$normalized_indicators <- indicators
    attr(result, "metadata") <- meta
  }

  n_ind <- length(indicators)
  msg_success("normalize_normalized", n_ind, method)

  result
}

# Nombre minimal de UGF avec une valeur pour tirer une échelle des UGF elles-mêmes.
NORMALIZE_MIN_REFERENCE <- 3L

#' Normalize a numeric vector
#'
#' Internal function to normalize a single vector of values.
#'
#' @param x Numeric vector to normalize
#' @param method Normalization method
#' @param reference Reference vector for normalization parameters
#' @param na.rm Remove NA values?
#' @param echelle_explicite TRUE quand `reference` est une échelle choisie
#'   (`reference_data` ; par défaut, dès que `reference` est passée) : la garde « moins de 3 valeurs » ne joue alors pas
#'   (2 valeurs suffisent, comme avant la mission 324).
#' @param nom Nom de l'indicateur, pour l'avertissement.
#'
#' @return Normalized numeric vector
#' @keywords internal
#' @noRd
normalize_vector <- function(x, method, reference = x, na.rm = TRUE,
                             echelle_explicite = !missing(reference), nom = NULL) {
  # Check if all values are NA
  if (all(is.na(reference))) {
    return(rep(NA_real_, length(x)))
  }
  # na.rm = FALSE : un NA dans la référence rend les bornes inconnues. On
  # renvoie NA plutôt que le 50 (min-max) ou le 0 (z-score) de la branche
  # « valeurs identiques », qui inventait un score (audit 1.0).
  if (!isTRUE(na.rm) && anyNA(reference)) {
    return(rep(NA_real_, length(x)))
  }

  # Mission 324 : quand l'échelle est tirée des UGF elles-mêmes, sous 3 valeurs
  # non NA il n'y a pas d'échelle de référence. Le 50 (min-max), le 0 (z-score)
  # ou le rang (quantile) seraient des scores inventés : NA, avec un
  # avertissement classé. Une `reference_data` explicite est une échelle
  # choisie : acceptée dès 2 valeurs.
  n_min <- if (isTRUE(echelle_explicite)) 2L else NORMALIZE_MIN_REFERENCE
  if (sum(!is.na(reference)) < n_min) {
    rlang::warn(msg("normalize_reference_too_small", nom %||% "?"),
                class = "nemeton_warning_reference_trop_petite")
    return(rep(NA_real_, length(x)))
  }

  if (method == "minmax") {
    # Min-max to 0-100 scale
    min_val <- min(reference, na.rm = na.rm)
    max_val <- max(reference, na.rm = na.rm)

    if (is.na(min_val) || is.na(max_val) || max_val == min_val) {
      msg_warn("normalize_all_identical")
      return(rep(50, length(x)))
    }

    normalized <- ((x - min_val) / (max_val - min_val)) * 100
  } else if (method == "zscore") {
    # Z-score standardization
    mean_val <- mean(reference, na.rm = na.rm)
    sd_val <- sd(reference, na.rm = na.rm)

    if (is.na(sd_val) || sd_val == 0) {
      msg_warn("normalize_sd_zero")
      return(rep(0, length(x)))
    }

    normalized <- (x - mean_val) / sd_val
  } else if (method == "quantile") {
    # Quantile-based (percentile rank)
    # Remove NAs from reference for ranking
    ref_clean <- reference[!is.na(reference)]

    if (length(ref_clean) == 0) {
      return(rep(NA_real_, length(x)))
    }

    # Calculate percentile rank for each value
    normalized <- sapply(x, function(val) {
      if (is.na(val)) {
        return(NA_real_)
      }
      # Percentile rank: proportion of reference values <= current value
      rank <- sum(ref_clean <= val, na.rm = TRUE) / length(ref_clean)
      rank * 100
    })
  }

  normalized
}

#' Create composite index from multiple indicators
#'
#' Aggregates normalized indicators into a single composite score.
#'
#' @param data An \code{sf} object or data.frame with normalized indicators
#' @param indicators Character vector of indicator column names to include
#' @param weights Numeric vector of weights for each indicator (same length as indicators).
#'   If NULL, equal weights are used. Weights are automatically normalized to sum to 1.
#' @param name Character. Name for the composite index column. Default "composite_index".
#' @param aggregation Character. Aggregation method. Options:
#'   \itemize{
#'     \item "weighted_mean" - Weighted arithmetic mean (default)
#'     \item "geometric_mean" - Weighted geometric mean (good for multiplicative effects)
#'     \item "min" - Minimum value (conservative, limiting factor approach)
#'     \item "max" - Maximum value (optimistic)
#'   }
#' @param na.rm Logical. Remove NA values in aggregation? Default TRUE.
#' @param scale_to_100 Logical. Scale result to 0-100? Default TRUE for weighted_mean, FALSE otherwise.
#'   With fewer than 3 units holding a value, the min-max rescaling is skipped
#'   with a warning (class \code{nemeton_warning_reference_trop_petite}).
#'
#' @return The input data with an added composite index column
#'
#' @details
#' The composite index combines multiple normalized indicators into a single score.
#'
#' \strong{Aggregation methods:}
#' \itemize{
#'   \item \strong{Weighted mean}: Standard linear combination, assumes indicators contribute additively
#'   \item \strong{Geometric mean}: Better for indicators with multiplicative relationships
#'   \item \strong{Min}: Conservative approach, final score limited by weakest indicator
#'   \item \strong{Max}: Optimistic approach, final score driven by strongest indicator
#' }
#'
#' \strong{Weights} are normalized internally to sum to 1. For example:
#' \code{weights = c(2, 1, 1)} becomes \code{c(0.5, 0.25, 0.25)}
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @examples
#' \dontrun{
#' # Equal weights
#' results <- create_composite_index(
#'   normalized_data,
#'   indicators = c("carbon_norm", "biodiversity_norm", "water_norm")
#' )
#'
#' # Custom weights (carbon 50\%, biodiversity 30\\%, water 20\\%)
#' results <- create_composite_index(
#'   normalized_data,
#'   indicators = c("carbon_norm", "biodiversity_norm", "water_norm"),
#'   weights = c(0.5, 0.3, 0.2),
#'   name = "ecosystem_health"
#' )
#'
#' # Geometric mean for multiplicative effects
#' results <- create_composite_index(
#'   normalized_data,
#'   indicators = c("carbon_norm", "water_norm"),
#'   aggregation = "geometric_mean"
#' )
#'
#' # Limiting factor approach
#' results <- create_composite_index(
#'   normalized_data,
#'   indicators = c("carbon_norm", "biodiversity_norm"),
#'   aggregation = "min",
#'   name = "conservation_potential"
#' )
#' }
#'
#' @seealso \code{\link{normalize_indicators}}
#'
#' @export
create_composite_index <- function(data,
                                   indicators,
                                   weights = NULL,
                                   name = "composite_index",
                                   aggregation = c("weighted_mean", "geometric_mean", "min", "max"),
                                   na.rm = TRUE,
                                   scale_to_100 = NULL) {
  # Match aggregation method
  aggregation <- match.arg(aggregation)

  # Default scale_to_100 based on method
  if (is.null(scale_to_100)) {
    scale_to_100 <- (aggregation == "weighted_mean")
  }

  # Validate indicators exist
  missing <- setdiff(indicators, names(data))
  if (length(missing) > 0) {
    missing_str <- paste(missing, collapse = ", ")
    msg_error("composite_missing", missing_str)
  }

  # Handle weights
  if (is.null(weights)) {
    # Equal weights
    weights <- rep(1 / length(indicators), length(indicators))
    n_ind <- length(indicators)
    msg_info("composite_equal_weights", n_ind)
  } else {
    # Validate weights
    if (length(weights) != length(indicators)) {
      msg_error("composite_weights_length")
    }

    if (any(weights < 0)) {
      msg_error("composite_weights_negative")
    }

    # Normalize weights to sum to 1
    weights <- weights / sum(weights)
  }

  # Extract indicator values as matrix
  # Drop geometry if sf object
  if (inherits(data, "sf")) {
    data_numeric <- sf::st_drop_geometry(data)
  } else {
    data_numeric <- data
  }

  indicator_matrix <- as.matrix(data_numeric[, indicators, drop = FALSE])

  # Calculate composite index
  if (aggregation == "weighted_mean") {
    # Weighted arithmetic mean
    composite <- apply(indicator_matrix, 1, function(row) {
      if (na.rm) {
        # Remove NAs and renormalize weights
        valid <- !is.na(row)
        if (sum(valid) == 0) {
          return(NA_real_)
        }
        sum(row[valid] * weights[valid]) / sum(weights[valid])
      } else {
        sum(row * weights)
      }
    })
  } else if (aggregation == "geometric_mean") {
    # Weighted geometric mean
    composite <- apply(indicator_matrix, 1, function(row) {
      # Poids alignés sur les indicateurs AVANT de retirer les NA : filtrer
      # `row` d'abord décalait les poids (et les recyclait)
      w <- weights
      if (na.rm) {
        valid <- !is.na(row)
        if (!any(valid)) {
          return(NA_real_)
        }
        row <- row[valid]
        w <- w[valid] / sum(w[valid])
      } else if (anyNA(row)) {
        return(NA_real_)
      }

      if (any(row < 0, na.rm = TRUE)) {
        msg_warn("composite_negative_geomean")
        row <- abs(row)
      }

      # Weighted geometric mean: exp(sum(w * log(x)))
      exp(sum(w * log(row)))
    })
  } else if (aggregation == "min") {
    # Minimum (limiting factor)
    composite <- apply(indicator_matrix, 1, min, na.rm = na.rm)
  } else if (aggregation == "max") {
    # Maximum (optimistic)
    composite <- apply(indicator_matrix, 1, max, na.rm = na.rm)
  }

  # Scale to 0-100 if requested
  if (scale_to_100 && aggregation != "weighted_mean") {
    # Sous 3 UGF avec une valeur, le min-max du composite est une échelle
    # inventée : on avertit et on ne renormalise pas (mission 324).
    if (sum(!is.na(composite) & is.finite(composite)) < NORMALIZE_MIN_REFERENCE) {
      rlang::warn(msg("composite_scale_too_small"),
                  class = "nemeton_warning_reference_trop_petite")
      scale_to_100 <- FALSE
    }
  }
  if (scale_to_100 && aggregation != "weighted_mean") {
    # For methods other than weighted_mean, scale the result
    min_val <- min(composite, na.rm = TRUE)
    max_val <- max(composite, na.rm = TRUE)

    if (max_val > min_val) {
      composite <- ((composite - min_val) / (max_val - min_val)) * 100
    }
  }

  # Add to data
  data[[name]] <- composite

  # Add metadata if nemeton object
  if (inherits(data, "nemeton_units")) {
    meta <- attr(data, "metadata")
    meta$composite_index_created_at <- Sys.time()
    meta$composite_index_name <- name
    meta$composite_index_method <- aggregation
    meta$composite_index_indicators <- indicators
    meta$composite_index_weights <- weights
    attr(data, "metadata") <- meta
  }

  n_ind <- length(indicators)
  msg_success("composite_created", name, n_ind)

  data
}

#' Invert indicator values
#'
#' Reverses the scale of an indicator (e.g., for indicators where low = good).
#'
#' @param data Data containing the indicator
#' @param indicators Character vector of indicator names to invert
#' @param scale Numeric. The scale maximum. Default 100 (assumes 0-100 scale).
#' @param suffix Character. Suffix for inverted columns. Default "_inv".
#' @param keep_original Logical. Keep original columns? Default FALSE.
#'
#' @return Data with inverted indicator columns
#'
#' @details
#' Some indicators have inverse relationships with "goodness":
#' \itemize{
#'   \item Accessibility: High = more human pressure (bad for wilderness)
#'   \item Fragmentation: High = more fragmented (bad for biodiversity)
#' }
#'
#' This function inverts the scale: \code{inverted = scale - original}
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @examples
#' \dontrun{
#' # Invert accessibility for wilderness index
#' data <- invert_indicator(
#'   data,
#'   indicators = "accessibility_norm",
#'   suffix = "_wilderness"
#' )
#' }
#'
#' @export
invert_indicator <- function(data,
                             indicators,
                             scale = 100,
                             suffix = "_inv",
                             keep_original = FALSE) {
  # Validate indicators exist
  missing <- setdiff(indicators, names(data))
  if (length(missing) > 0) {
    missing_str <- paste(missing, collapse = ", ")
    msg_error("composite_missing", missing_str)
  }

  # Invert each indicator
  for (ind in indicators) {
    inverted <- scale - data[[ind]]

    new_col <- paste0(ind, suffix)
    data[[new_col]] <- inverted

    if (!keep_original) {
      data[[ind]] <- NULL
    }
  }

  n_ind <- length(indicators)
  msg_success("invert_inverted", n_ind)

  data
}


# Indicateurs qui produisent NATIVEMENT une valeur 0-100 (haut = favorable) et
# pour lesquels le repli clamp(0,100) EST la normalisation correcte. Déclarés
# explicitement (spec 038) pour que le garde-fou de `normalize_indicator()`
# distingue un passthrough légitime d'un indicateur connu tombé au repli sans
# règle (le bug R6 z-score). Les indicateurs à `ref_max` ou à case spécial
# (c2/w3/s1/s2/r5/t3/b4/l3/r6/r7) n'atteignent JAMAIS le repli et ne figurent
# donc pas ici. TOUT nouvel indicateur 0-100 natif doit être ajouté à cette liste.
.NORMALIZE_NATIVE_0_100 <- c(
  "indicateur_b1_protection", "indicateur_b2_structure", "indicateur_b3_connectivite",
  "indicateur_w4_vpd",
  "indicateur_a1_couverture", "indicateur_a2_qualite_air", "indicateur_a3_microclimat",
  "indicateur_a4_tamponnement", "indicateur_a5_rafraichissement",
  "indicateur_f1_fertilite", "indicateur_f2_erosion",
  # L1 n'est PLUS ici : comme R1-R5 et T3, il est 0-100 natif mais oriente
  # « haut = mauvais » (beaucoup d'effet de lisiere), donc il a besoin d'une
  # regle - une inversion -, pas d'un passthrough. Cf. le bloc d'inversion.
  "indicateur_l2_morcellement",
  # Slug retire en 0.176.0 (spec 045), garde pour les jeux non migres. Celui
  # qui porte les valeurs de L1, `indicateur_l2_fragmentation`, s'inverse avec
  # lui (les deux slugs sont CROISES : cf. .L_LEGACY_COLUMNS).
  "indicateur_l1_sylvosphere",
  # T1 n'est PLUS ici : il ne rend pas un score 0-100 mais un AGE EN ANNEES
  # (cf. son @return). Declare natif, il n'etait qu'ecrete : 150 ans et 250 ans
  # sortaient tous deux a 100, et 30 ans valait 30. Il a desormais un ref_max
  # de 200 ans. Cf. le switch ref_max et spec 048 §10.
  "indicateur_t2_changement",
  # R1-R4 ne sont PLUS ici : ils sont 0-100 natifs mais orientés « haut =
  # mauvais », donc ils ont besoin d'une règle (inversion), pas d'un
  # passthrough. Cf. .NORMALIZE_RULED et le bloc d'inversion plus bas.
  "indicateur_p3_qualite_bois",
  "indicateur_n1_distance", "indicateur_n2_continuite", "indicateur_n3_naturalite",
  # N5 est un score 0-100 natif, haut = proche de la reference (spec 064).
  "indicateur_n5_distance_reference",
  # B5 est un score 0-100 natif, haut = profil vertical equilibre (spec 067).
  "indicateur_b5_stratification",
  # T4 est un rang 0-100 natif, 50 = croissance attendue, haut = vigoureux
  # (spec 068).
  "indicateur_t4_vitalite"
)

# Indicateurs pour lesquels `normalize_indicator()` applique une règle EXPLICITE
# (ref_max, échelle dédiée, inversion de sens). Hors de cette liste et hors de
# `.NORMALIZE_NATIVE_0_100`, la normalisation se réduit à un écrêtage naïf — ce
# que `create_family_index()` signale. Déduire la présence d'une règle en
# comparant les valeurs ne marche pas : quand la règle sature (C1 à 320 tC/ha,
# S3 à 271 900 habitants), son résultat est indistinguable de l'écrêtage.
.NORMALIZE_RULED <- c(
  "indicateur_c1_biomasse", "indicateur_c2_ndvi",
  "indicateur_w1_reseau", "indicateur_w2_zones_humides", "indicateur_w3_humidite",
  "indicateur_s1_routes", "indicateur_s2_bati", "indicateur_s3_population",
  "indicateur_p1_volume", "indicateur_p2_station", "indicateur_p4_rendement_net",
  "indicateur_e1_bois_energie", "indicateur_e2_evitement",
  "indicateur_r1_feu", "indicateur_r2_tempete", "indicateur_r3_secheresse",
  "indicateur_r4_abroutissement",
  "indicateur_r5_deperissement", "indicateur_t3_coupes_rases",
  "indicateur_r6_sensibilite", "indicateur_r7_gel",
  "indicateur_l1_effet_lisiere", "indicateur_l2_fragmentation",
  "indicateur_t1_anciennete",
  "indicateur_b4_div_spectrale", "indicateur_l3_het_spectrale",
  "indicateur_a6_pouvoir_tampon", "indicateur_b6_refuge_microclimatique",
  "sensibilite_score"
)

# TRUE quand la colonne est ramenée sur 0-100 par une règle explicite ou par
# déclaration (« native 0-100 »), les deux écritures étant acceptées.
.normalize_has_rule <- function(indicator) {
  ind <- .normalize_resolve_alias(indicator)
  ind %in% .NORMALIZE_RULED || ind %in% .NORMALIZE_NATIVE_0_100
}

# Code court -> nom long canonique (`P1` -> `indicateur_p1_volume`).
#
# `create_family_index()` accepte les deux écritures — le motif `^C[0-9]` est
# même sa PREMIÈRE stratégie de sélection — mais les règles ci-dessous sont
# indexées sur les noms longs. Un `P1` en m3/ha tombait donc sur l'écrêtage
# naïf : 400 m3/ha rendait 100 au lieu de 50 (ref_max 800), et 75 tC/ha en `C1`
# rendait 75 au lieu de 50. Le score de famille était faux sans un mot, pour la
# raison même que ce brief cherchait ailleurs.
.normalize_resolve_alias <- function(indicator) {
  if (length(indicator) != 1L || is.na(indicator)) return(indicator)
  if (grepl("^indicateur_", indicator)) return(indicator)
  if (!grepl("^[A-Za-z][0-9]+$", indicator)) return(indicator)
  longs <- get_all_column_names()
  shorts <- toupper(sub("^indicateur_([a-z][0-9]+)_.*$", "\\1", longs))
  hit <- longs[shorts == toupper(indicator)]
  if (length(hit) == 1L) hit else indicator
}

#' Normalize a single indicator to 0-100 scale
#'
#' Converts raw indicator values to a common 0-100 scale using
#' indicator-specific reference maxima and special handling rules.
#'
#' @param indicator Character string. Indicator name (NMT convention, long
#'   name or short code). Anything else than a single non-missing string is
#'   an error.
#' @param values Numeric vector. Raw indicator values.
#' @param statut Optional character vector (one value per element of
#'   `values`, or one for all) telling what a value measures when an
#'   indicator has several units. Used for P2: `"indice_station_m"` marks a
#'   site index in metres (CHM mode of [indicateur_p2_station()], status
#'   column `p2_status`), normalised against 40 m instead of the 15 m3/ha/yr
#'   of the production modes. `NULL` (default) keeps the production scale.
#'   Also used for B4 and L3: `"calculated_embedding"` (embedding mode,
#'   spec 064) selects that mode's own bound.
#'
#' @return Numeric vector. Normalized values (0-100).
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @export
normalize_indicator <- function(indicator, values, statut = NULL) {
  # Un nom numérique passait dans `switch()` comme un INDEX (3 -> 3e borne,
  # soit W1 = 50) : on exige une chaîne unique non NA (audit 1.0).
  if (!is.character(indicator) || length(indicator) != 1L ||
      is.na(indicator) || !nzchar(indicator)) {
    cli::cli_abort(
      "{.arg indicator} must be a single non-missing character string.")
  }
  # Les deux écritures (courte et longue) suivent la même règle.
  indicator <- .normalize_resolve_alias(indicator)

  ref_max <- switch(indicator,
    "indicateur_c1_biomasse" = 150,
    "indicateur_c2_ndvi" = NULL,
    "indicateur_w1_reseau" = 50,
    "indicateur_w2_zones_humides" = 5,
    "indicateur_w3_humidite" = NULL,
    "indicateur_s1_routes" = NULL,
    "indicateur_s2_bati" = NULL,
    # S3 n'a plus de `ref_max` : il porte une DENSITE (hab/km2), traitee par la
    # regle logarithmique ci-dessous. L'ancien 10 000 bornait un effectif brut
    # et saturait des qu'une vraie source etait branchee — mesure sur Couchey,
    # 46 110 habitants dans 5 km, soit 100/100 pour une bourgogne rurale.
    "indicateur_s3_population" = NULL,
    # T1 porte un AGE EN ANNEES, pas un score. Borne haute 200 ans (decision
    # Pascal, 2026-09-18) : c'est le seuil sylvicole au-dela duquel l'anciennete
    # est deja maximale — une futaie de 200 ans et une de 400 ans ne se
    # distinguent plus utilement pour un gestionnaire — et il etale le domaine
    # courant (30-150 ans -> 15-75) au lieu de l'ecraser. Sens conserve : plus
    # vieux = mieux, pas d'inversion.
    "indicateur_t1_anciennete" = 200,
    # B6 : part (0-1) de la surface de l'unite en refuges. Plus grand = mieux,
    # score = part x 100 (decision de Pascal, 2026-12-02).
    "indicateur_b6_refuge_microclimatique" = 1,
    "indicateur_p1_volume" = 800,
    # P2 en m3/ha/an (modes historique et IFN) : 15 est le maximum de
    # productivity_tables.csv (3,2 a 15). En mode CHM, P2 est un indice de
    # station H0 en METRES (9 a 37 m, courbes Duplat) : avec 15, la plupart des
    # peuplements saturaient a 100 (ecart n. 17, 2026-10-02). Plafond 40 m
    # applique ligne a ligne selon `statut` (colonne p2_status), plus bas.
    "indicateur_p2_station" = 15,
    # E1 et E2 sont, a 0,1 % pres, LE MEME NOMBRE : E2 se calcule depuis E1
    # (E1 x 4500 kWh x 0,222 kgCO2/kWh / 1000 = E1 x 0,999, scenario gaz par
    # defaut). Ils portaient pourtant des bornes 2,5x differentes (0,3 et 0,75),
    # si bien que les deux axes de la famille Energie etaient en desaccord sur
    # ce que vaut « plein score » a partir d'une donnee identique.
    #
    # Les deux derivent lineairement du volume : E1 = V x 0,02 x 0,3 x rho/1000,
    # soit 0,0033 x V pour rho = 550 (0,00165 x V avant l'audit 1.0, qui a
    # retire un « x 0,5 » applique a tort a une densite deja seche). Avec l'ancien 0,3, E1 saturait des
    # 182 m3/ha — un peuplement francais tres ordinaire (P1 annonce 100-400
    # m3/ha comme typique) — la ou P1, sur le MEME volume, lisait 22,8/100.
    # Trois colonnes proportionnelles qui saturaient a 182, 455 et 800 m3/ha.
    #
    # Borne alignee sur P1 (decision Pascal, 2026-09-18) : la borne est E1 au
    # plafond de P1 (800 m3/ha, rho = 550), soit 2,64 t MS/ha/an depuis la
    # correction de densite de l'audit 1.0 (1,32 avant). La decision porte sur
    # le peuplement de reference, pas sur le nombre : les scores normalises
    # sont inchanges, seules les valeurs brutes de E1/E2 doublent.
    #
    # Limite assumee : E1 depend de la densite de l'essence (1,92 pour rho=400,
    # 3,36 pour rho=700) et E2 du scenario de substitution (x1,458 en fioul au
    # lieu de x0,999 en gaz). Une borne fixe ne peut pas suivre ces parametres ;
    # elle est ancree sur les valeurs par defaut, qui sont celles servies.
    "indicateur_e1_bois_energie" = 2.64,
    "indicateur_e2_evitement" = 2.64,
    NULL
  )

  # S3 : densite de population dans la couronne d'accessibilite, sur une
  # echelle LOGARITHMIQUE. La grandeur couvre trois ordres de grandeur en
  # France — 5 hab/km2 dans un massif alpin isole, 40-80 en rural ordinaire,
  # 300-1000 en periurbain, au-dela en lisiere de metropole. Une echelle
  # lineaire ecraserait tout le domaine forestier dans les premiers points ;
  # l'echelle log etale le bas (10 -> 33, 50 -> 57, 100 -> 67) et comprime le
  # haut, ou l'ecart cesse d'etre informatif : au-dessus de 300 hab/km2 la
  # foret est periurbaine, que le chiffre exact soit 400 ou 900.
  # Reference : 1 000 hab/km2 = 100.
  if (indicator == "indicateur_s3_population") {
    d <- pmax(0, values)
    return(pmin(100, 100 * log10(1 + d) / log10(1 + 1000)))
  }

  # TWI (référence 2 m) : fenêtre commune [2,5 ; 9] -> [0, 100], partagée avec
  # F2 et R3 (.TWI_WINDOW, spec 056). L'ancienne fenêtre [2,5 ; 4,5] saturait
  # 75 à 100 % des UGF LiDAR et toutes les UGF à 25 m.
  if (indicator == "indicateur_w3_humidite") {
    return(.twi_norm(values) * 100)
  }

  # NDVI: scale 0-1 -> 0-100
  if (indicator == "indicateur_c2_ndvi") {
    return(pmin(100, pmax(0, values * 100)))
  }

  # Distance indicators: inverse (closer = higher score)
  if (indicator %in% c("indicateur_s1_routes", "indicateur_s2_bati")) {
    return(pmin(100, pmax(0, 100 * (1 - values / 2000))))
  }

  # Famille R — les cinq indicateurs de risque sont TOUS orientés
  # « haut = mauvais » à l'état brut : R1 plus de risque de feu, R2 plus
  # vulnérable à la tempête, R3 plus de stress hydrique, R4 plus de pression
  # d'abroutissement, R5 plus de dépérissement. Ils sont donc tous inversés
  # ici pour que la convention du radar tienne : 0-100, et plus c'est haut,
  # mieux c'est.
  #
  # Correction de 0.181.0 : jusque-là, seul R5 était inversé, et le
  # commentaire qui le justifiait affirmait que c'était « pour rester high =
  # good comme R1-R4 ». La prémisse était fausse — R1-R4 passaient tels
  # quels, donc R5 pointait à l'opposé des quatre autres dans sa propre
  # famille, et une UGF très exposée obtenait un `famille_risque` élevé,
  # c'est-à-dire flatteur. R6 (« higher = less sensitive ») et R7 (« high =
  # low frost risk ») sont, eux, déjà orientés « haut = bon » à la source :
  # ils ne s'inversent pas.
  #
  # Les fonctions d'indicateur et leurs appelants sont inchangés : seule la
  # valeur normalisée bascule (cf. spec 048).
  if (indicator %in% c("indicateur_r1_feu", "R1",
                       "indicateur_r2_tempete", "R2",
                       "indicateur_r3_secheresse", "R3",
                       "indicateur_r4_abroutissement", "R4",
                       "indicateur_r5_deperissement", "R5")) {
    return(pmin(100, pmax(0, 100 - values)))
  }

  # T3 coupes rases: like R5, oriented "high = bad" (more recent clear-cut
  # pressure). Raw value (indicateur_t3_coupes_rases(), 0-100, high = more
  # clear-cutting) is inverted so its radar / famille_temporelle
  # contribution stays "high = good" like T1/T2 (cf. spec 030).
  if (indicator %in% c("indicateur_t3_coupes_rases", "T3")) {
    return(pmin(100, pmax(0, 100 - values)))
  }

  # L1 effet de lisiere : comme R1-R5 et T3, la grandeur brute est orientee
  # « haut = mauvais ». Ses TROIS composantes le disent (cf. spec 048 §9) :
  # geometrie `(SI - 1) * 25` monte avec l'irregularite du contour, contraste
  # de matrice code le bati a 90 et la foret a 0, exposition monte avec le vent
  # et le soleil recus par la lisiere. `indicateur_n3_naturalite()` le lit dans
  # ce sens-la aussi (`anti_frag = 100 - L1`), et l'infobulle egalement.
  #
  # Jusqu'en 0.196.0, L1 etait declare natif 0-100 et passait donc tel quel :
  # une parcelle en laniere bordee de bati obtenait un `famille_paysage`
  # flatteur, pendant que le MEME chiffre la penalisait dans N3. Trois lectures
  # sur quatre disaient « haut = mauvais », la quatrieme decidait de
  # l'affichage. C'est le defaut corrige pour R5 par la spec 048, que son §8
  # laissait explicitement ouvert faute d'avoir relu les 28 fonctions.
  #
  # `indicateur_l2_fragmentation` est le slug RETIRE qui porte les valeurs de
  # L1 (les deux noms de 0.176.0 etaient croises, cf. .L_LEGACY_COLUMNS) : il
  # s'inverse avec lui. `indicateur_l1_sylvosphere`, lui, porte les valeurs de
  # L2 (« haut = bon ») et reste en passthrough.
  #
  # N3 et les fonctions d'indicateur sont inchanges : ils lisent la colonne
  # BRUTE, que `create_family_index()` ne mute pas.
  if (indicator %in% c("indicateur_l1_effet_lisiere", "L1",
                       "indicateur_l2_fragmentation")) {
    return(pmin(100, pmax(0, 100 - values)))
  }

  # P4 rendement net du risque (spec 072) : regle DEDIEE et bornee. Le brut est
  # une proportion/an (peut etre negative) ; le score radar est
  # arrondi(100 x P4 / plafond_score) borne a [0, 100] (plafond du fichier de
  # parametres, 6 % par defaut). Haut = bon, pas d'inversion.
  if (indicator %in% c("indicateur_p4_rendement_net", "P4")) {
    return(.p4_norme(values, .p4_plafond_score()))
  }

  # R6 microclimate sensitivity: indicateur_r6_sensibilite() and the reGénération
  # `sensibilite_score` already produce a bounded 0-100 (high = favorable = less
  # sensitive, cf. .MICRO_BOUNDS$r6). Explicit passthrough clamp so R6 never falls
  # back to the naive branch — the historical bug was the reGénération *z-score*
  # (`sensibilite`, unbounded ~[-4,4]) being injected here and mangled; the fix is
  # to feed the 0-100 `sensibilite_score` instead (spec 038).
  if (indicator %in% c("indicateur_r6_sensibilite", "R6", "sensibilite_score")) {
    return(pmin(100, pmax(0, values)))
  }

  # R7 late frost: indicateur_r7_gel() already 0-100 (high = favorable, little
  # late-frost exposure). Explicit passthrough clamp, no longer relying on the
  # naive fallback (spec 038).
  if (indicator %in% c("indicateur_r7_gel", "R7")) {
    return(pmin(100, pmax(0, values)))
  }

  # A6 pouvoir tampon thermique : la valeur brute est un log(pente) moyen,
  # PLUS BAS = MIEUX. Echelle affine decroissante sur la plage observee par
  # les auteurs (microclimat_coefs()$plage$log_pente : -0,38 -> 100, +0,36 -> 0),
  # ecretee a [0, 100]. Plage propre au jeu blois_2023 (provisoire).
  if (indicator %in% c("indicateur_a6_pouvoir_tampon", "A6")) {
    rg <- microclimat_coefs()$plage$log_pente
    return(pmin(100, pmax(0, (rg[2] - values) / (rg[2] - rg[1]) * 100)))
  }

  # B4 spectral alpha diversity (Shannon of spectral species): high = good.
  #
  # Upper bound = log(.B4_MAX_SPECTRAL_SPECIES): the Shannon index of a
  # window holding ten equally abundant spectral species. Read on the
  # EFFECTIVE NUMBER of spectral species, exp(H), which is the quantity a
  # forester can picture — ten distinguishable spectral communities inside
  # one hectare is a genuinely heterogeneous stand.
  #
  # It replaces the provisional log(nbclusters) = log(50) of spec 028 D3,
  # which was the theoretical ceiling of the k-means space and not a
  # reachable one: the reference run (spec 028 §10) tops out at H = 2.456
  # (11.7 effective species) over 649 windows, so log(50) = 3.912 left the
  # whole forest domain in the bottom 40 % of the scale — a typical unit
  # scored 20/100 whatever it held.
  if (indicator %in% c("indicateur_b4_div_spectrale", "B4")) {
    # Mode embedding (statut "calculated_embedding", spec 064) : affectation
    # souple, entropie jamais nulle ; echelle affine entre le 1er et le 99e
    # centile des fenetres du corpus (.B4_EMBEDDING_H_MIN / _MAX).
    out <- values / log(.B4_MAX_SPECTRAL_SPECIES) * 100
    if (!is.null(statut)) {
      st <- rep_len(as.character(statut), length(values))
      emb <- !is.na(st) & st == "calculated_embedding"
      out[emb] <- (values[emb] - .B4_EMBEDDING_H_MIN) /
        (.B4_EMBEDDING_H_MAX - .B4_EMBEDDING_H_MIN) * 100
    }
    return(pmin(100, pmax(0, out)))
  }

  # L3 spectral beta diversity: high = good (spec 028 D1). The input is the
  # unit's multivariate dispersion in the Bray-Curtis PCoA space, as
  # produced by indicateur_l3_het_spectrale().
  #
  # Bray-Curtis dissimilarity itself lives in [0, 1], but a 3-axis PCoA only
  # recovers part of that structure (goodness of fit 0.56/0.62 on the
  # reference run), so distances in the ordination are systematically
  # shrunk: measured per-unit dispersions span 0.064 to 0.440. The bound is
  # therefore .L3_MAX_DISPERSION = 0.5 — the amplitude a 3-axis ordination
  # actually reaches — not the nominal 1.0, which would have compressed
  # every unit into the bottom half of the scale for a second time.
  if (indicator %in% c("indicateur_l3_het_spectrale", "L3")) {
    borne <- rep(.L3_MAX_DISPERSION, length(values))
    if (!is.null(statut)) {
      st <- rep_len(as.character(statut), length(values))
      borne[!is.na(st) & st == "calculated_embedding"] <- .L3_MAX_DISPERSION_EMBEDDING
    }
    return(pmin(100, pmax(0, values / borne * 100)))
  }

  if (identical(indicator, "indicateur_p2_station") && !is.null(statut)) {
    statut <- rep_len(as.character(statut), length(values))
    ref_max <- ifelse(!is.na(statut) & statut == "indice_station_m", 40, ref_max)
  }

  if (!is.null(ref_max)) {
    values <- pmin(100, pmax(0, values / ref_max * 100))
  } else {
    # Repli clamp(0,100) : correct pour les indicateurs déjà 0-100 (déclarés dans
    # .NORMALIZE_NATIVE_0_100). Filet spec 038 : un indicateur CONNU (colonne de
    # INDICATOR_FAMILIES) qui tombe ici sans être déclaré 0-100 natif manque
    # probablement d'une règle de normalisation (le bug R6 z-score) — on avertit
    # au lieu de mutiler le score en silence.
    if (indicator %in% get_all_column_names() &&
        !indicator %in% .NORMALIZE_NATIVE_0_100) {
      cli::cli_warn(c(
        "normalize_indicator(): no explicit 0-100 rule for {.val {indicator}}; using naive clamp(0, 100).",
        i = "Add a case in {.fun normalize_indicator} or declare it in {.code .NORMALIZE_NATIVE_0_100} (spec 038)."))
    }
    values <- pmin(100, pmax(0, values))
  }

  values
}
