test_that("normalize_indicators normalizes with min-max method", {
  # Create test data
  test_data <- data.frame(
    id = 1:5,
    indicateur_c1_biomasse = c(10, 20, 30, 40, 50),
    indicateur_w3_humidite = c(5, 10, 15, 20, 25)
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = c("indicateur_c1_biomasse", "indicateur_w3_humidite"),
    method = "minmax"
  )

  # Check that normalized columns were created
  expect_true("indicateur_c1_biomasse_norm" %in% names(normalized))
  expect_true("indicateur_w3_humidite_norm" %in% names(normalized))

  # Check min-max scaling (0-100)
  expect_equal(min(normalized$indicateur_c1_biomasse_norm), 0)
  expect_equal(max(normalized$indicateur_c1_biomasse_norm), 100)
  expect_equal(min(normalized$indicateur_w3_humidite_norm), 0)
  expect_equal(max(normalized$indicateur_w3_humidite_norm), 100)

  # Check linearity is preserved
  expect_equal(normalized$indicateur_c1_biomasse_norm[3], 50) # Middle value
})

test_that("normalize_indicators normalizes with z-score method", {
  test_data <- data.frame(
    id = 1:10,
    indicateur_c1_biomasse = rnorm(10, mean = 50, sd = 10)
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = "indicateur_c1_biomasse",
    method = "zscore"
  )

  # Z-score should have mean ~0 and sd ~1
  expect_true(abs(mean(normalized$indicateur_c1_biomasse_norm)) < 0.01)
  expect_true(abs(sd(normalized$indicateur_c1_biomasse_norm) - 1) < 0.01)
})

test_that("normalize_indicators normalizes with quantile method", {
  test_data <- data.frame(
    id = 1:100,
    indicateur_c1_biomasse = 1:100
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = "indicateur_c1_biomasse",
    method = "quantile"
  )

  # Quantile normalization should create uniform distribution
  expect_equal(min(normalized$indicateur_c1_biomasse_norm), 1) # Lowest percentile
  expect_equal(max(normalized$indicateur_c1_biomasse_norm), 100) # Highest percentile
  expect_equal(normalized$indicateur_c1_biomasse_norm[50], 50) # Median
})

test_that("normalize_indicators auto-detects indicator columns", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse = c(10, 20, 30),
    indicateur_b1_protection = c(5, 10, 15),
    other_col = c(1, 2, 3)
  )

  # Should auto-detect carbon and biodiversity, ignore other_col
  normalized <- normalize_indicators(test_data, method = "minmax")

  expect_true("indicateur_c1_biomasse_norm" %in% names(normalized))
  expect_true("indicateur_b1_protection_norm" %in% names(normalized))
  expect_false("other_col_norm" %in% names(normalized))
})

test_that("normalize_indicators can remove original columns", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse = c(10, 20, 30)
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = "indicateur_c1_biomasse",
    keep_original = FALSE
  )

  expect_false("indicateur_c1_biomasse" %in% names(normalized))
  expect_true("indicateur_c1_biomasse_norm" %in% names(normalized))
})

test_that("normalize_indicators accepts custom suffix", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse = c(10, 20, 30)
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = "indicateur_c1_biomasse",
    suffix = "_scaled"
  )

  expect_true("indicateur_c1_biomasse_scaled" %in% names(normalized))
})

test_that("normalize_indicators handles NA values", {
  test_data <- data.frame(
    id = 1:5,
    indicateur_c1_biomasse = c(10, 20, NA, 40, 50)
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = "indicateur_c1_biomasse",
    method = "minmax",
    na.rm = TRUE
  )

  # NA should be preserved
  expect_true(is.na(normalized$indicateur_c1_biomasse_norm[3]))

  # Other values should be normalized correctly
  expect_equal(min(normalized$indicateur_c1_biomasse_norm, na.rm = TRUE), 0)
  expect_equal(max(normalized$indicateur_c1_biomasse_norm, na.rm = TRUE), 100)
})

test_that("normalize_indicators works with reference data", {
  # Reference data with range 0-100
  reference <- data.frame(
    indicateur_c1_biomasse = c(0, 25, 50, 75, 100)
  )

  # New data with values outside reference range
  new_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse = c(10, 50, 120) # 120 is outside reference range
  )

  normalized <- normalize_indicators(
    new_data,
    indicators = "indicateur_c1_biomasse",
    reference_data = reference,
    method = "minmax"
  )

  # Value of 50 should normalize to 50 (middle of 0-100)
  expect_equal(normalized$indicateur_c1_biomasse_norm[2], 50)

  # Value of 10 should normalize to 10
  expect_equal(normalized$indicateur_c1_biomasse_norm[1], 10)

  # Value of 120 should be >100 (extrapolated)
  expect_true(normalized$indicateur_c1_biomasse_norm[3] > 100)
})

test_that("normalize_indicators preserves sf class", {
  units <- nemeton_units(create_test_units())
  units$indicateur_c1_biomasse <- c(10, 20, 30)

  normalized <- normalize_indicators(units, indicators = "indicateur_c1_biomasse")

  expect_s3_class(normalized, "sf")
  expect_s3_class(normalized, "nemeton_units")
})

test_that("normalize_indicators errors on missing indicators", {
  test_data <- data.frame(id = 1:3, indicateur_c1_biomasse = c(10, 20, 30))

  expect_error(
    normalize_indicators(test_data, indicators = "missing_column"),
    "not found"
  )
})

test_that("normalize_indicators handles constant values", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse = c(50, 50, 50) # All same value
  )

  expect_warning(
    normalized <- normalize_indicators(test_data, indicators = "indicateur_c1_biomasse", method = "minmax"),
    "identical"
  )

  # Should set to 50 (middle value)
  expect_true(all(normalized$indicateur_c1_biomasse_norm == 50))
})

test_that("create_composite_index creates weighted mean composite", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse_norm = c(0, 50, 100),
    indicateur_w3_humidite_norm = c(0, 50, 100)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm"),
    weights = c(0.6, 0.4)
  )

  expect_true("composite_index" %in% names(result))

  # With equal values, composite should equal the values
  expect_equal(result$composite_index[2], 50)
  expect_equal(result$composite_index[3], 100)
})

test_that("create_composite_index uses equal weights by default", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse_norm = c(0, 60, 100),
    indicateur_w3_humidite_norm = c(0, 40, 100)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm")
  )

  # With equal weights, composite should be average
  expect_equal(result$composite_index[2], 50) # (60 + 40) / 2
})

test_that("create_composite_index accepts custom name", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse_norm = c(0, 50, 100),
    indicateur_w3_humidite_norm = c(0, 50, 100)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm"),
    name = "ecosystem_health"
  )

  expect_true("ecosystem_health" %in% names(result))
  expect_false("composite_index" %in% names(result))
})

test_that("create_composite_index supports geometric mean", {
  test_data <- data.frame(
    id = 1:4,
    indicateur_c1_biomasse_norm = c(10, 25, 50, 100),
    indicateur_w3_humidite_norm = c(10, 25, 50, 100)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm"),
    aggregation = "geometric_mean"
  )

  # Geometric mean of equal values = the value
  expect_equal(result$composite_index[1], 10)
  expect_equal(result$composite_index[4], 100)

  # Geometric mean of 25 and 25 = 25
  expect_equal(result$composite_index[2], 25)
})

test_that("create_composite_index supports min aggregation", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse_norm = c(80, 60, 40),
    indicateur_w3_humidite_norm = c(20, 40, 60)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm"),
    aggregation = "min"
  )

  # Should take minimum value
  expect_equal(result$composite_index[1], 20)
  expect_equal(result$composite_index[2], 40)
  expect_equal(result$composite_index[3], 40)
})

test_that("create_composite_index supports max aggregation", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse_norm = c(80, 60, 40),
    indicateur_w3_humidite_norm = c(20, 40, 60)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm"),
    aggregation = "max"
  )

  # Should take maximum value
  expect_equal(result$composite_index[1], 80)
  expect_equal(result$composite_index[2], 60)
  expect_equal(result$composite_index[3], 60)
})

test_that("create_composite_index normalizes weights", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse_norm = c(0, 50, 100),
    indicateur_w3_humidite_norm = c(100, 50, 0)
  )

  # Weights that don't sum to 1 should be normalized
  result <- create_composite_index(
    test_data,
    indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm"),
    weights = c(2, 1) # Will be normalized to c(0.667, 0.333)
  )

  # With weights 2:1, index[1] = (0*2 + 100*1)/3 = 33.33
  expect_equal(result$composite_index[1], 100 / 3, tolerance = 0.01)
})

test_that("create_composite_index handles NA values", {
  test_data <- data.frame(
    id = 1:4,
    indicateur_c1_biomasse_norm = c(50, NA, 60, 70),
    indicateur_w3_humidite_norm = c(50, 40, NA, 70)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm"),
    na.rm = TRUE
  )

  # Row 1: both valid, should be 50
  expect_equal(result$composite_index[1], 50)

  # Row 2: one NA, should use only indicateur_w3_humidite_norm = 40
  expect_equal(result$composite_index[2], 40)

  # Row 3: one NA, should use only indicateur_c1_biomasse_norm = 60
  expect_equal(result$composite_index[3], 60)

  # Row 4: both valid, should be 70
  expect_equal(result$composite_index[4], 70)
})

test_that("create_composite_index errors on missing indicators", {
  test_data <- data.frame(id = 1:3, indicateur_c1_biomasse_norm = c(0, 50, 100))

  expect_error(
    create_composite_index(
      test_data,
      indicators = c("indicateur_c1_biomasse_norm", "missing_indicator")
    ),
    "Indicators missing"
  )
})

test_that("create_composite_index errors on mismatched weights", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse_norm = c(0, 50, 100),
    indicateur_w3_humidite_norm = c(0, 50, 100)
  )

  expect_error(
    create_composite_index(
      test_data,
      indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm"),
      weights = c(0.5) # Only 1 weight for 2 indicators
    ),
    "must match"
  )
})

test_that("create_composite_index errors on negative weights", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_c1_biomasse_norm = c(0, 50, 100),
    indicateur_w3_humidite_norm = c(0, 50, 100)
  )

  expect_error(
    create_composite_index(
      test_data,
      indicators = c("indicateur_c1_biomasse_norm", "indicateur_w3_humidite_norm"),
      weights = c(0.6, -0.4)
    ),
    "non-negative"
  )
})

test_that("invert_indicator inverts values correctly", {
  test_data <- data.frame(
    id = 1:5,
    indicateur_s2_bati_norm = c(0, 25, 50, 75, 100)
  )

  inverted <- invert_indicator(
    test_data,
    indicators = "indicateur_s2_bati_norm",
    scale = 100
  )

  expect_true("indicateur_s2_bati_norm_inv" %in% names(inverted))

  # Check inversion
  expect_equal(inverted$indicateur_s2_bati_norm_inv[1], 100) # 0 becomes 100
  expect_equal(inverted$indicateur_s2_bati_norm_inv[3], 50) # 50 stays 50
  expect_equal(inverted$indicateur_s2_bati_norm_inv[5], 0) # 100 becomes 0
})

test_that("invert_indicator can remove original", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_s2_bati_norm = c(0, 50, 100)
  )

  inverted <- invert_indicator(
    test_data,
    indicators = "indicateur_s2_bati_norm",
    keep_original = FALSE
  )

  expect_false("indicateur_s2_bati_norm" %in% names(inverted))
  expect_true("indicateur_s2_bati_norm_inv" %in% names(inverted))
})

test_that("invert_indicator accepts custom suffix", {
  test_data <- data.frame(
    id = 1:3,
    indicateur_s2_bati_norm = c(0, 50, 100)
  )

  inverted <- invert_indicator(
    test_data,
    indicators = "indicateur_s2_bati_norm",
    suffix = "_wilderness"
  )

  expect_true("indicateur_s2_bati_norm_wilderness" %in% names(inverted))
})

test_that("full normalization workflow works end-to-end", {
  # Create test data with indicators
  units <- nemeton_units(create_test_units(n_features = 5))
  units$indicateur_c1_biomasse <- c(100, 200, 300, 400, 500)
  units$indicateur_b1_protection <- c(10, 20, 30, 40, 50)
  units$indicateur_w3_humidite <- c(5, 15, 25, 35, 45)
  units$indicateur_s2_bati <- c(20, 40, 60, 80, 100)

  # Step 1: Normalize
  normalized <- normalize_indicators(
    units,
    indicators = c("indicateur_c1_biomasse", "indicateur_b1_protection", "indicateur_w3_humidite", "indicateur_s2_bati"),
    method = "minmax"
  )

  expect_s3_class(normalized, "nemeton_units")
  expect_true(all(c("indicateur_c1_biomasse_norm", "indicateur_b1_protection_norm", "indicateur_w3_humidite_norm", "indicateur_s2_bati_norm") %in% names(normalized)))

  # Step 2: Invert accessibility for wilderness index
  normalized <- invert_indicator(
    normalized,
    indicators = "indicateur_s2_bati_norm",
    suffix = "_wilderness",
    keep_original = TRUE
  )

  expect_true("indicateur_s2_bati_norm_wilderness" %in% names(normalized))

  # Step 3: Create ecosystem health composite
  result <- create_composite_index(
    normalized,
    indicators = c("indicateur_c1_biomasse_norm", "indicateur_b1_protection_norm", "indicateur_w3_humidite_norm"),
    weights = c(0.4, 0.4, 0.2),
    name = "ecosystem_health"
  )

  expect_true("ecosystem_health" %in% names(result))

  # Step 4: Create wilderness index
  result <- create_composite_index(
    result,
    indicators = c("indicateur_b1_protection_norm", "indicateur_s2_bati_norm_wilderness"),
    weights = c(0.5, 0.5),
    name = "wilderness_index"
  )

  expect_true("wilderness_index" %in% names(result))

  # Check metadata was preserved
  meta <- attr(result, "metadata")
  expect_true("normalized_at" %in% names(meta))
  expect_true("composite_index_created_at" %in% names(meta))
})
# ==============================================================================
# v0.3.0: Tests for new family indicators (B, R, T, A)
# ==============================================================================

test_that("normalize_indicators recognizes B* (Biodiversity) indicators", {
  test_data <- data.frame(
    id = 1:5,
    B1 = c(0, 25, 50, 75, 100), # Protection coverage
    B2 = c(0.2, 0.4, 0.6, 0.8, 1.0), # Structural diversity
    B3 = c(100, 200, 500, 1000, 2000) # Connectivity distance
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = c("B1", "B2", "B3"),
    method = "minmax"
  )

  expect_true(all(c("B1_norm", "B2_norm", "B3_norm") %in% names(normalized)))
  expect_true(all(normalized$B1_norm >= 0 & normalized$B1_norm <= 100))
  expect_true(all(normalized$B2_norm >= 0 & normalized$B2_norm <= 100))
  expect_true(all(normalized$B3_norm >= 0 & normalized$B3_norm <= 100))
})

test_that("normalize_indicators recognizes R* (Risk/Resilience) indicators", {
  test_data <- data.frame(
    id = 1:5,
    R1 = c(10, 30, 50, 70, 90), # Fire risk
    R2 = c(5, 25, 45, 65, 85), # Storm vulnerability
    R3 = c(15, 35, 55, 75, 95) # Drought stress
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = c("R1", "R2", "R3"),
    method = "minmax"
  )

  expect_true(all(c("R1_norm", "R2_norm", "R3_norm") %in% names(normalized)))
  expect_true(all(normalized$R1_norm >= 0 & normalized$R1_norm <= 100))
})

test_that("normalize_indicators recognizes T* (Temporal) indicators", {
  test_data <- data.frame(
    id = 1:5,
    T1 = c(20, 50, 100, 150, 250), # Stand age
    T2 = c(0, 0.5, 1.0, 2.0, 5.0) # Change rate
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = c("T1", "T2"),
    method = "minmax"
  )

  expect_true(all(c("T1_norm", "T2_norm") %in% names(normalized)))
  expect_true(all(normalized$T1_norm >= 0 & normalized$T1_norm <= 100))
})

test_that("normalize_indicators recognizes A* (Air quality) indicators", {
  test_data <- data.frame(
    id = 1:5,
    A1 = c(10, 30, 50, 70, 90), # Tree coverage
    A2 = c(20, 40, 60, 80, 100) # Air quality index
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = c("A1", "A2"),
    method = "minmax"
  )

  expect_true(all(c("A1_norm", "A2_norm") %in% names(normalized)))
  expect_true(all(normalized$A1_norm >= 0 & normalized$A1_norm <= 100))
})

test_that("normalize_indicators auto-detects all v0.3.0 family indicators", {
  test_data <- data.frame(
    id = 1:3,
    # v0.2.0 families
    C1 = c(100, 200, 300),
    W1 = c(10, 20, 30),
    F1 = c(5, 10, 15),
    L1 = c(0.3, 0.5, 0.7),
    # v0.3.0 families
    B1 = c(25, 50, 75),
    R1 = c(30, 50, 70),
    T1 = c(50, 100, 150),
    A1 = c(40, 60, 80),
    # Non-indicator column
    other = c(1, 2, 3)
  )

  # Should auto-detect all indicator families, ignore 'other'
  normalized <- normalize_indicators(test_data, method = "minmax")

  # Check all families detected
  expected_norms <- c(
    "C1_norm", "W1_norm", "F1_norm", "L1_norm",
    "B1_norm", "R1_norm", "T1_norm", "A1_norm"
  )
  expect_true(all(expected_norms %in% names(normalized)))
  expect_false("other_norm" %in% names(normalized))
})

test_that("normalize_indicators applies correct method for each family", {
  test_data <- data.frame(
    id = 1:10,
    B1 = runif(10, 0, 100), # Linear scale (0-100%)
    T1 = runif(10, 20, 300), # Log scale (age in years)
    R1 = runif(10, 0, 100) # Linear scale (0-100 risk)
  )

  # All should use minmax by default
  normalized <- normalize_indicators(test_data, method = "minmax")

  # Check all normalized
  expect_true(all(c("B1_norm", "T1_norm", "R1_norm") %in% names(normalized)))

  # All should be in 0-100 range after normalization
  expect_true(all(normalized$B1_norm >= 0 & normalized$B1_norm <= 100))
  expect_true(all(normalized$T1_norm >= 0 & normalized$T1_norm <= 100))
  expect_true(all(normalized$R1_norm >= 0 & normalized$R1_norm <= 100))
})

test_that("normalize_indicators handles mixed v0.2.0 and v0.3.0 families", {
  test_data <- data.frame(
    id = 1:5,
    C1 = c(100, 200, 300, 400, 500), # v0.2.0
    B1 = c(0, 25, 50, 75, 100), # v0.3.0
    R2 = c(10, 30, 50, 70, 90) # v0.3.0
  )

  normalized <- normalize_indicators(
    test_data,
    indicators = c("C1", "B1", "R2"),
    method = "minmax"
  )

  expect_true(all(c("C1_norm", "B1_norm", "R2_norm") %in% names(normalized)))
  expect_equal(normalized$C1_norm[1], 0)
  expect_equal(normalized$C1_norm[5], 100)
  expect_equal(normalized$B1_norm[1], 0)
  expect_equal(normalized$B1_norm[5], 100)
})

# ==============================================================================
# Coverage expansion: uncovered paths in normalization.R
# ==============================================================================

# --- normalize_vector (internal) ---

test_that("normalize_vector quantile method returns percentile ranks", {
  result <- nemeton:::normalize_vector(c(10, 20, 30, 40, 50), method = "quantile")
  # Each value's percentile rank
  expect_equal(result[1], 20)  # 1/5 = 0.2 * 100
  expect_equal(result[5], 100) # 5/5 = 1.0 * 100
  expect_length(result, 5)
})

test_that("normalize_vector quantile method handles NAs in input", {
  result <- nemeton:::normalize_vector(c(10, NA, 30, 40, 50), method = "quantile")
  expect_true(is.na(result[2]))
  expect_false(is.na(result[1]))
  expect_false(is.na(result[5]))
})

test_that("normalize_vector quantile method with separate reference", {
  # Reference has different range than input
  ref <- c(0, 25, 50, 75, 100)
  result <- nemeton:::normalize_vector(c(50, 100), method = "quantile", reference = ref)
  # 50 is <= by 3 of 5 ref values -> 60
  expect_equal(result[1], 60)
  # 100 is <= by all 5 ref values -> 100
  expect_equal(result[2], 100)
})

test_that("normalize_vector quantile method with all-NA reference returns NAs", {
  result <- nemeton:::normalize_vector(c(10, 20), method = "quantile", reference = c(NA, NA, NA))
  expect_true(all(is.na(result)))
})

test_that("normalize_vector minmax with all-NA reference returns NAs", {
  result <- nemeton:::normalize_vector(c(10, 20), method = "minmax", reference = c(NA_real_, NA_real_))
  expect_true(all(is.na(result)))
})

test_that("normalize_vector zscore with zero sd returns zeros", {
  expect_warning(
    result <- nemeton:::normalize_vector(c(50, 50, 50), method = "zscore"),
    "0|zero"
  )
  expect_true(all(result == 0))
})

# --- normalize_indicators: reference_data with missing indicator ---

test_that("normalize_indicators warns when reference_data missing an indicator", {
  reference <- data.frame(
    C1 = c(0, 25, 50, 75, 100)
  )

  new_data <- data.frame(
    id = 1:3,
    C1 = c(10, 50, 90),
    W1 = c(5, 15, 25)
  )

  # W1 is missing from reference_data, should produce a warning
  expect_warning(
    normalized <- normalize_indicators(
      new_data,
      indicators = c("C1", "W1"),
      reference_data = reference,
      method = "minmax"
    ),
    "missing|manquant"
  )

  # Should still produce normalized columns
  expect_true("C1_norm" %in% names(normalized))
  expect_true("W1_norm" %in% names(normalized))
})

# --- normalize_indicators: auto-detect with no indicators found ---

test_that("normalize_indicators errors when auto-detect finds no indicators", {
  test_data <- data.frame(
    id = 1:3,
    name = c("a", "b", "c"),
    score = c(10, 20, 30)  # Not matching any known indicator pattern
  )

  expect_error(
    normalize_indicators(test_data, method = "minmax"),
    "indicator|indicateur"
  )
})

# --- normalize_indicators: preserves nemeton_units metadata ---

test_that("normalize_indicators preserves and updates nemeton_units metadata", {
  units <- nemeton_units(create_test_units())
  units$C1 <- c(10, 20, 30)

  normalized <- normalize_indicators(units, indicators = "C1", method = "minmax")

  # Check metadata was updated
  meta <- attr(normalized, "metadata")
  expect_true("normalized_at" %in% names(meta))
  expect_equal(meta$normalization_method, "minmax")
  expect_equal(meta$normalized_indicators, "C1")
  expect_s3_class(normalized, "nemeton_units")
})

# --- create_composite_index: geometric_mean with different values ---

test_that("create_composite_index geometric_mean with different indicator values", {
  test_data <- data.frame(
    id = 1:3,
    ind1 = c(16, 25, 100),
    ind2 = c(4, 100, 100)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("ind1", "ind2"),
    aggregation = "geometric_mean"
  )

  # Geometric mean of (16, 4) with equal weights: exp(0.5*log(16) + 0.5*log(4)) = exp(0.5*2.77 + 0.5*1.39) = exp(2.08) = 8
  expect_equal(result$composite_index[1], sqrt(16 * 4), tolerance = 0.01)
  # Geometric mean of (25, 100): sqrt(25*100) = sqrt(2500) = 50
  expect_equal(result$composite_index[2], 50, tolerance = 0.01)
  # Geometric mean of (100, 100) = 100
  expect_equal(result$composite_index[3], 100, tolerance = 0.01)
})

test_that("create_composite_index geometric_mean with NA values", {
  test_data <- data.frame(
    id = 1:3,
    ind1 = c(25, NA, 50),
    ind2 = c(25, 50, NA)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("ind1", "ind2"),
    aggregation = "geometric_mean",
    na.rm = TRUE
  )

  # Row 2: NA removed, only ind2=50 -> result should be based on remaining
  expect_false(is.na(result$composite_index[1]))
})

test_that("create_composite_index geometric_mean realigns weights on NA (audit 1.0)", {
  # Poids inégaux et NA en tête : les poids des valeurs restantes doivent
  # être ceux de LEURS indicateurs, renormalisés à 1.
  test_data <- data.frame(
    id = 1:2,
    ind1 = c(NA, 20),
    ind2 = c(50, 50),
    ind3 = c(80, 80)
  )

  expect_no_warning(
    result <- create_composite_index(
      test_data,
      indicators = c("ind1", "ind2", "ind3"),
      weights = c(2, 1, 1),
      aggregation = "geometric_mean",
      na.rm = TRUE
    )
  )

  # Ligne 1 : ind2 et ind3 à poids égaux -> sqrt(50 * 80)
  expect_equal(result$composite_index[1], sqrt(50 * 80), tolerance = 1e-8)
  # Ligne 2 : complète -> 20^0.5 * 50^0.25 * 80^0.25
  expect_equal(result$composite_index[2], 20^0.5 * 50^0.25 * 80^0.25,
               tolerance = 1e-8)
  # Sans na.rm, un NA donne NA
  res_na <- create_composite_index(
    test_data,
    indicators = c("ind1", "ind2", "ind3"),
    aggregation = "geometric_mean",
    na.rm = FALSE
  )
  expect_true(is.na(res_na$composite_index[1]))
})

# --- create_composite_index: with sf data ---

test_that("create_composite_index works with sf data", {
  units <- create_test_units()
  units$ind1_norm <- c(40, 60, 80)
  units$ind2_norm <- c(60, 40, 20)

  result <- create_composite_index(
    units,
    indicators = c("ind1_norm", "ind2_norm")
  )

  expect_s3_class(result, "sf")
  expect_true("composite_index" %in% names(result))
  # Equal weights: (40+60)/2=50, (60+40)/2=50, (80+20)/2=50
  expect_equal(result$composite_index, c(50, 50, 50))
})

# --- create_composite_index: with nemeton_units preserving metadata ---

test_that("create_composite_index preserves nemeton_units metadata", {
  units <- nemeton_units(create_test_units())
  units$C1_norm <- c(40, 60, 80)
  units$W1_norm <- c(60, 40, 20)

  result <- create_composite_index(
    units,
    indicators = c("C1_norm", "W1_norm"),
    name = "forest_health"
  )

  expect_s3_class(result, "nemeton_units")
  meta <- attr(result, "metadata")
  expect_true("composite_index_created_at" %in% names(meta))
  expect_equal(meta$composite_index_name, "forest_health")
  expect_equal(meta$composite_index_method, "weighted_mean")
  expect_equal(meta$composite_index_indicators, c("C1_norm", "W1_norm"))
})

# --- create_composite_index: scale_to_100 with non-weighted_mean ---

test_that("create_composite_index scale_to_100 works with min aggregation", {
  test_data <- data.frame(
    id = 1:4,
    ind1 = c(20, 40, 60, 80),
    ind2 = c(30, 50, 70, 90)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("ind1", "ind2"),
    aggregation = "min",
    scale_to_100 = TRUE
  )

  # Min values: 20, 40, 60, 80
  # Scaled to 0-100: (20-20)/(80-20)*100=0, (40-20)/60*100=33.33, (60-20)/60*100=66.67, (80-20)/60*100=100
  expect_equal(result$composite_index[1], 0, tolerance = 0.01)
  expect_equal(result$composite_index[4], 100, tolerance = 0.01)
})

test_that("create_composite_index scale_to_100 works with max aggregation", {
  test_data <- data.frame(
    id = 1:4,
    ind1 = c(20, 40, 60, 80),
    ind2 = c(10, 30, 50, 90)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("ind1", "ind2"),
    aggregation = "max",
    scale_to_100 = TRUE
  )

  # Max values: 20, 40, 60, 90
  # Scaled to 0-100: min=20, max=90, range=70
  expect_equal(result$composite_index[1], 0, tolerance = 0.01)
  expect_equal(result$composite_index[4], 100, tolerance = 0.01)
})

test_that("create_composite_index scale_to_100 works with geometric_mean aggregation", {
  test_data <- data.frame(
    id = 1:3,
    ind1 = c(10, 50, 100),
    ind2 = c(10, 50, 100)
  )

  result <- create_composite_index(
    test_data,
    indicators = c("ind1", "ind2"),
    aggregation = "geometric_mean",
    scale_to_100 = TRUE
  )

  # Geometric means: 10, 50, 100 (same values)
  # Scaled to 0-100
  expect_equal(result$composite_index[1], 0, tolerance = 0.01)
  expect_equal(result$composite_index[3], 100, tolerance = 0.01)
})

test_that("create_composite_index default scale_to_100 is FALSE for non-weighted_mean", {
  test_data <- data.frame(
    id = 1:3,
    ind1 = c(20, 50, 80),
    ind2 = c(30, 60, 70)
  )

  # Default scale_to_100 for min should be FALSE
  result <- create_composite_index(
    test_data,
    indicators = c("ind1", "ind2"),
    aggregation = "min"
  )

  # Min values: 20, 50, 70 (not scaled to 0-100)
  expect_equal(result$composite_index[1], 20)
  expect_equal(result$composite_index[2], 50)
  expect_equal(result$composite_index[3], 70)
})

# --- invert_indicator: missing indicators error ---

test_that("invert_indicator errors on missing indicators", {
  test_data <- data.frame(
    id = 1:3,
    C1_norm = c(0, 50, 100)
  )

  expect_error(
    invert_indicator(test_data, indicators = "nonexistent_column"),
    "missing|manquant|Indicators"
  )
})

# --- invert_indicator: keep_original=TRUE preserves originals ---

test_that("invert_indicator keep_original=TRUE preserves original columns", {
  test_data <- data.frame(
    id = 1:3,
    social_norm = c(10, 50, 90)
  )

  inverted <- invert_indicator(
    test_data,
    indicators = "social_norm",
    scale = 100,
    keep_original = TRUE
  )

  # Both original and inverted should be present
  expect_true("social_norm" %in% names(inverted))
  expect_true("social_norm_inv" %in% names(inverted))
  # Inverted values
  expect_equal(inverted$social_norm_inv, c(90, 50, 10))
  # Original preserved
  expect_equal(inverted$social_norm, c(10, 50, 90))
})

# --- invert_indicator: multiple indicators at once ---

test_that("invert_indicator inverts multiple indicators", {
  test_data <- data.frame(
    id = 1:3,
    A1_norm = c(0, 50, 100),
    A2_norm = c(20, 60, 80)
  )

  inverted <- invert_indicator(
    test_data,
    indicators = c("A1_norm", "A2_norm"),
    scale = 100
  )

  expect_true("A1_norm_inv" %in% names(inverted))
  expect_true("A2_norm_inv" %in% names(inverted))
  expect_equal(inverted$A1_norm_inv, c(100, 50, 0))
  expect_equal(inverted$A2_norm_inv, c(80, 40, 20))
})

# ==============================================================================
# (migrated from test-cov80-batch13.R)
# ==============================================================================

# --- normalize_indicators() ---

test_that("normalize_indicators() minmax with explicit indicators scales to 0-100", {
  units <- create_test_units(n_features = 5)
  units$indicateur_c1_biomasse <- c(10, 20, 30, 40, 50)
  units$indicateur_w3_humidite <- c(100, 200, 300, 400, 500)

  result <- nemeton::normalize_indicators(
    units,
    indicators = c("indicateur_c1_biomasse", "indicateur_w3_humidite"),
    method = "minmax"
  )

  expect_true("indicateur_c1_biomasse_norm" %in% names(result))
  expect_true("indicateur_w3_humidite_norm" %in% names(result))
  expect_equal(min(result$indicateur_c1_biomasse_norm), 0)
  expect_equal(max(result$indicateur_c1_biomasse_norm), 100)
  expect_equal(result$indicateur_c1_biomasse_norm[3], 50)
  expect_equal(min(result$indicateur_w3_humidite_norm), 0)
  expect_equal(max(result$indicateur_w3_humidite_norm), 100)
})

test_that("normalize_indicators() zscore method centers around 0 with sd=1", {
  set.seed(42)
  units <- create_test_units(n_features = 20)
  units$indicateur_c1_biomasse <- rnorm(20, mean = 50, sd = 10)

  result <- nemeton::normalize_indicators(
    units,
    indicators = "indicateur_c1_biomasse",
    method = "zscore"
  )

  expect_true("indicateur_c1_biomasse_norm" %in% names(result))
  expect_true(abs(mean(result$indicateur_c1_biomasse_norm)) < 0.01)
  expect_true(abs(sd(result$indicateur_c1_biomasse_norm) - 1) < 0.01)
})

test_that("normalize_indicators() quantile method produces 0-100 ranks", {
  units <- create_test_units(n_features = 10)
  units$indicateur_c1_biomasse <- seq(10, 100, by = 10)

  result <- nemeton::normalize_indicators(
    units,
    indicators = "indicateur_c1_biomasse",
    method = "quantile"
  )

  expect_true("indicateur_c1_biomasse_norm" %in% names(result))
  # The lowest value should get the lowest rank
  expect_equal(result$indicateur_c1_biomasse_norm[1], 10) # 1/10 * 100 = 10
  # The highest value should get rank 100
  expect_equal(result$indicateur_c1_biomasse_norm[10], 100) # 10/10 * 100 = 100
  # All should be in [0, 100]
  expect_true(all(result$indicateur_c1_biomasse_norm >= 0 & result$indicateur_c1_biomasse_norm <= 100))
})

test_that("normalize_indicators() auto-detects known indicator columns", {
  units <- create_test_units(n_features = 5)
  units$indicateur_c1_biomasse <- c(10, 20, 30, 40, 50)
  units$indicateur_w3_humidite <- c(5, 10, 15, 20, 25)
  units$random_col <- c(1, 2, 3, 4, 5) # Should NOT be auto-detected

  result <- nemeton::normalize_indicators(units, method = "minmax")

  expect_true("indicateur_c1_biomasse_norm" %in% names(result))
  expect_true("indicateur_w3_humidite_norm" %in% names(result))
  expect_false("random_col_norm" %in% names(result))
})

test_that("normalize_indicators() auto-detects family indicators (C1, W1, etc.)", {
  units <- create_test_units(n_features = 5)
  units$C1 <- c(10, 20, 30, 40, 50)
  units$W1 <- c(5, 10, 15, 20, 25)
  units$B2 <- c(1, 2, 3, 4, 5)
  units$not_indicator <- c(100, 200, 300, 400, 500)


  result <- nemeton::normalize_indicators(units, method = "minmax")

  expect_true("C1_norm" %in% names(result))
  expect_true("W1_norm" %in% names(result))
  expect_true("B2_norm" %in% names(result))
  expect_false("not_indicator_norm" %in% names(result))
})

test_that("normalize_indicators() auto-detects famille_ columns", {
  units <- create_test_units(n_features = 5)
  units$famille_carbone <- c(10, 20, 30, 40, 50)
  units$famille_eau <- c(5, 10, 15, 20, 25)

  result <- nemeton::normalize_indicators(units, method = "minmax")

  expect_true("famille_carbone_norm" %in% names(result))
  expect_true("famille_eau_norm" %in% names(result))
})


test_that("normalize_indicators() with reference_data uses external parameters", {
  units <- create_test_units(n_features = 5)
  units$indicateur_c1_biomasse <- c(20, 30, 40, 50, 60)

  ref <- data.frame(indicateur_c1_biomasse = c(0, 100))

  result <- nemeton::normalize_indicators(
    units,
    indicators = "indicateur_c1_biomasse",
    method = "minmax",
    reference_data = ref
  )

  # With reference range 0-100, value 20 should become 20, 60 should become 60
  expect_equal(result$indicateur_c1_biomasse_norm[1], 20)
  expect_equal(result$indicateur_c1_biomasse_norm[5], 60)
})

test_that("normalize_indicators() warns when reference_data missing indicator", {
  units <- create_test_units(n_features = 5)
  units$indicateur_c1_biomasse <- c(10, 20, 30, 40, 50)

  ref <- data.frame(other_col = c(0, 100))

  # Should warn about missing indicator in reference, then fall back to using own values
  expect_warning(
    result <- nemeton::normalize_indicators(
      units,
      indicators = "indicateur_c1_biomasse",
      method = "minmax",
      reference_data = ref
    ),
    class = "rlang_warning"
  )
})

test_that("normalize_indicators() errors on missing indicator columns", {
  units <- create_test_units(n_features = 5)
  units$indicateur_c1_biomasse <- c(10, 20, 30, 40, 50)

  expect_error(
    nemeton::normalize_indicators(
      units,
      indicators = c("indicateur_c1_biomasse", "nonexistent_col"),
      method = "minmax"
    )
  )
})

test_that("normalize_indicators() errors when no indicators found", {
  units <- create_test_units(n_features = 5)
  units$random_x <- c(1, 2, 3, 4, 5)
  units$random_y <- c(10, 20, 30, 40, 50)

  expect_error(
    nemeton::normalize_indicators(units, method = "minmax")
  )
})

test_that("normalize_indicators() suffix parameter customizes column names", {
  units <- create_test_units(n_features = 5)
  units$indicateur_c1_biomasse <- c(10, 20, 30, 40, 50)

  result <- nemeton::normalize_indicators(
    units,
    indicators = "indicateur_c1_biomasse",
    method = "minmax",
    suffix = "_z"
  )

  expect_true("indicateur_c1_biomasse_z" %in% names(result))
  expect_false("indicateur_c1_biomasse_norm" %in% names(result))
})

test_that("normalize_indicators() keep_original=TRUE keeps originals", {
  units <- create_test_units(n_features = 5)
  units$indicateur_c1_biomasse <- c(10, 20, 30, 40, 50)

  result <- nemeton::normalize_indicators(
    units,
    indicators = "indicateur_c1_biomasse",
    method = "minmax",
    keep_original = TRUE
  )

  expect_true("indicateur_c1_biomasse" %in% names(result))
  expect_true("indicateur_c1_biomasse_norm" %in% names(result))
  expect_equal(result$indicateur_c1_biomasse, c(10, 20, 30, 40, 50))
})

test_that("normalize_indicators() keep_original=FALSE removes originals", {
  units <- create_test_units(n_features = 5)
  units$indicateur_c1_biomasse <- c(10, 20, 30, 40, 50)

  result <- nemeton::normalize_indicators(
    units,
    indicators = "indicateur_c1_biomasse",
    method = "minmax",
    keep_original = FALSE,
    suffix = "_norm"
  )

  # When keep_original=FALSE and suffix != "", original is removed
  expect_false("indicateur_c1_biomasse" %in% names(result))
  expect_true("indicateur_c1_biomasse_norm" %in% names(result))
})

test_that("normalize_indicators() preserves sf class", {
  units <- create_test_units(n_features = 5)
  units$indicateur_c1_biomasse <- c(10, 20, 30, 40, 50)

  result <- nemeton::normalize_indicators(
    units,
    indicators = "indicateur_c1_biomasse",
    method = "minmax"
  )

  expect_s3_class(result, "sf")
  expect_true(!is.null(sf::st_geometry(result)))
})

test_that("normalize_indicators() preserves nemeton_units class metadata", {
  units <- create_test_units(n_features = 5)
  nu <- nemeton::nemeton_units(
    units,
    metadata = list(site_name = "Test Forest", year = 2024)
  )
  nu$indicateur_c1_biomasse <- c(10, 20, 30, 40, 50)

  result <- nemeton::normalize_indicators(
    nu,
    indicators = "indicateur_c1_biomasse",
    method = "minmax"
  )

  expect_s3_class(result, "nemeton_units")
  meta <- attr(result, "metadata")
  expect_equal(meta$site_name, "Test Forest")
  expect_equal(meta$year, 2024)
  expect_equal(meta$normalization_method, "minmax")
  expect_true(!is.null(meta$normalized_at))
  expect_equal(meta$normalized_indicators, "indicateur_c1_biomasse")
})

# --- normalize_vector() (internal) ---

test_that("normalize_vector() minmax with normal range produces 0-100", {
  result <- nemeton:::normalize_vector(
    x = c(10, 20, 30, 40, 50),
    method = "minmax"
  )

  expect_equal(result[1], 0)
  expect_equal(result[5], 100)
  expect_equal(result[3], 50)
})

test_that("normalize_vector() minmax with all identical values returns 50", {
  result <- suppressWarnings(
    nemeton:::normalize_vector(
      x = c(5, 5, 5, 5),
      method = "minmax"
    )
  )

  expect_equal(result, rep(50, 4))
})

test_that("normalize_vector() minmax with all NA reference returns NA", {
  result <- nemeton:::normalize_vector(
    x = c(1, 2, 3),
    method = "minmax",
    reference = c(NA_real_, NA_real_, NA_real_)
  )

  expect_true(all(is.na(result)))
})

test_that("normalize_vector() zscore produces mean~0, sd~1", {
  set.seed(42)
  x <- rnorm(100, mean = 50, sd = 10)

  result <- nemeton:::normalize_vector(x, method = "zscore")

  expect_true(abs(mean(result)) < 0.01)
  expect_true(abs(sd(result) - 1) < 0.01)
})

test_that("normalize_vector() zscore with sd=0 returns 0", {
  result <- suppressWarnings(
    nemeton:::normalize_vector(
      x = c(5, 5, 5, 5),
      method = "zscore"
    )
  )

  expect_equal(result, rep(0, 4))
})

test_that("normalize_vector() quantile produces percentile ranks", {
  result <- nemeton:::normalize_vector(
    x = c(10, 20, 30, 40, 50),
    method = "quantile"
  )

  # 10 is <= 1/5 of values -> 20%
  expect_equal(result[1], 20)
  # 50 is <= 5/5 of values -> 100%
  expect_equal(result[5], 100)
  expect_true(all(result >= 0 & result <= 100))
})

test_that("normalize_vector() quantile with NAs returns NA for NA inputs", {
  result <- nemeton:::normalize_vector(
    x = c(10, NA, 30, NA, 50),
    method = "quantile"
  )

  expect_true(is.na(result[2]))
  expect_true(is.na(result[4]))
  expect_false(is.na(result[1]))
  expect_false(is.na(result[3]))
  expect_false(is.na(result[5]))
})

test_that("normalize_vector() quantile with empty reference returns NA", {
  # All NA in reference -> ref_clean is empty
  result <- nemeton:::normalize_vector(
    x = c(1, 2, 3),
    method = "quantile",
    reference = c(NA_real_, NA_real_)
  )

  expect_true(all(is.na(result)))
})

# --- Additional edge cases ---

test_that("normalize_indicators() on plain data.frame (not sf)", {
  df <- data.frame(
    indicateur_c1_biomasse = c(10, 20, 30, 40, 50),
    indicateur_w3_humidite = c(5, 10, 15, 20, 25)
  )

  result <- nemeton::normalize_indicators(
    df,
    indicators = c("indicateur_c1_biomasse", "indicateur_w3_humidite"),
    method = "minmax"
  )

  expect_true("indicateur_c1_biomasse_norm" %in% names(result))
  expect_true("indicateur_w3_humidite_norm" %in% names(result))
  expect_false(inherits(result, "sf"))
})

test_that("normalize_vector() minmax with separate reference range", {
  x <- c(20, 40, 60)
  ref <- c(0, 100)

  result <- nemeton:::normalize_vector(x, method = "minmax", reference = ref)

  expect_equal(result[1], 20)
  expect_equal(result[2], 40)
  expect_equal(result[3], 60)
})

test_that("normalize_vector() zscore with separate reference", {
  x <- c(50, 60, 70)
  ref <- c(0, 20, 40, 60, 80, 100)

  result <- nemeton:::normalize_vector(x, method = "zscore", reference = ref)

  ref_mean <- mean(ref)
  ref_sd <- sd(ref)
  expected <- (x - ref_mean) / ref_sd
  expect_equal(result, expected)
})

# ==============================================================================
# (migrated from test-coverage-boost2.R)
# ==============================================================================

# --- normalize_vector() ---

test_that("normalize_vector minmax works", {
  x <- c(10, 20, 30, 40, 50)
  result <- nemeton:::normalize_vector(x, method = "minmax")
  expect_equal(result[1], 0)
  expect_equal(result[5], 100)
  expect_equal(result[3], 50)
})

test_that("normalize_vector zscore works", {
  x <- c(10, 20, 30, 40, 50)
  result <- nemeton:::normalize_vector(x, method = "zscore")
  expect_equal(mean(result), 0, tolerance = 1e-10)
  expect_equal(sd(result), 1, tolerance = 1e-10)
})

test_that("normalize_vector quantile works", {
  x <- c(10, 20, 30, 40, 50)
  result <- nemeton:::normalize_vector(x, method = "quantile")
  expect_true(all(result >= 0 & result <= 100))
  # Lowest value should be at low percentile, highest at 100
  expect_equal(result[1], 20) # 1 out of 5 values <= 10
  expect_equal(result[5], 100) # all 5 values <= 50
})

test_that("normalize_vector handles all-NA reference", {
  x <- c(1, 2, 3)
  ref <- c(NA, NA, NA)
  result <- nemeton:::normalize_vector(x, method = "minmax", reference = ref)
  expect_true(all(is.na(result)))
})

test_that("normalize_vector handles identical values (minmax)", {
  x <- c(5, 5, 5)
  expect_warning(
    result <- nemeton:::normalize_vector(x, method = "minmax"),
    "All values are identical"
  )
  expect_equal(result, c(50, 50, 50))
})

test_that("normalize_vector handles identical values (zscore)", {
  x <- c(5, 5, 5)
  expect_warning(
    result <- nemeton:::normalize_vector(x, method = "zscore"),
    "Standard deviation is 0"
  )
  expect_equal(result, c(0, 0, 0))
})

test_that("normalize_vector quantile with empty clean ref", {
  x <- c(NA, NA, NA)
  result <- nemeton:::normalize_vector(x, method = "quantile")
  expect_true(all(is.na(result)))
})

test_that("normalize_vector with separate reference", {
  x <- c(25, 50, 75)
  ref <- c(0, 100)
  result <- nemeton:::normalize_vector(x, method = "minmax", reference = ref)
  expect_equal(result[1], 25)
  expect_equal(result[2], 50)
  expect_equal(result[3], 75)
})

test_that("normalize_vector quantile with NA values in x", {
  x <- c(10, NA, 30, 40, 50)
  result <- nemeton:::normalize_vector(x, method = "quantile")
  expect_true(is.na(result[2]))
  expect_false(is.na(result[1]))
})

# --- normalize_indicators() ---

test_that("normalize_indicators works on sf with explicit indicators", {
  units <- create_test_units(n_features = 5)
  units$C1 <- c(10, 20, 30, 40, 50)
  units$W1 <- c(50, 40, 30, 20, 10)
  result <- normalize_indicators(units, indicators = c("C1", "W1"), method = "minmax")
  expect_true("C1_norm" %in% names(result))
  expect_true("W1_norm" %in% names(result))
  expect_true("C1" %in% names(result)) # keep_original = TRUE
  expect_equal(result$C1_norm[1], 0)
  expect_equal(result$C1_norm[5], 100)
})

test_that("normalize_indicators with zscore method", {
  units <- create_test_units(n_features = 5)
  units$C1 <- c(10, 20, 30, 40, 50)
  result <- normalize_indicators(units, indicators = "C1", method = "zscore")
  expect_true("C1_norm" %in% names(result))
  expect_equal(mean(result$C1_norm), 0, tolerance = 1e-10)
})

test_that("normalize_indicators with quantile method", {
  units <- create_test_units(n_features = 5)
  units$C1 <- c(10, 20, 30, 40, 50)
  result <- normalize_indicators(units, indicators = "C1", method = "quantile")
  expect_true("C1_norm" %in% names(result))
  expect_true(all(result$C1_norm >= 0 & result$C1_norm <= 100))
})

test_that("normalize_indicators with reference_data", {
  units <- create_test_units(n_features = 3)
  units$C1 <- c(25, 50, 75)
  ref_data <- data.frame(C1 = c(0, 100))
  result <- normalize_indicators(units, indicators = "C1", method = "minmax",
                                 reference_data = ref_data)
  expect_equal(result$C1_norm[1], 25)
  expect_equal(result$C1_norm[2], 50)
})

test_that("normalize_indicators warns for missing ref column", {
  units <- create_test_units(n_features = 3)
  units$C1 <- c(25, 50, 75)
  ref_data <- data.frame(W1 = c(0, 100))
  # Should warn about missing reference column
  expect_warning(
    result <- normalize_indicators(units, indicators = "C1", method = "minmax",
                                   reference_data = ref_data),
    regexp = NULL # Any warning
  )
})

test_that("normalize_indicators errors on missing indicator", {
  units <- create_test_units(n_features = 3)
  units$C1 <- c(25, 50, 75)
  expect_error(
    normalize_indicators(units, indicators = c("C1", "NONEXISTENT")),
    regexp = NULL
  )
})

# --- create_composite_index() ---

test_that("create_composite_index weighted_mean with equal weights", {
  units <- create_test_units(n_features = 4)
  units$C1_norm <- c(80, 60, 40, 20)
  units$W1_norm <- c(20, 40, 60, 80)
  result <- create_composite_index(units,
                                   indicators = c("C1_norm", "W1_norm"),
                                   name = "test_index")
  expect_true("test_index" %in% names(result))
  expect_equal(result$test_index, c(50, 50, 50, 50))
})

test_that("create_composite_index with custom weights", {
  units <- create_test_units(n_features = 3)
  units$C1_norm <- c(100, 0, 50)
  units$W1_norm <- c(0, 100, 50)
  result <- create_composite_index(units,
                                   indicators = c("C1_norm", "W1_norm"),
                                   weights = c(3, 1),
                                   name = "weighted_idx")
  expect_true("weighted_idx" %in% names(result))
  expect_equal(result$weighted_idx[1], 75)  # 3/4*100 + 1/4*0
  expect_equal(result$weighted_idx[2], 25)  # 3/4*0 + 1/4*100
})

test_that("create_composite_index geometric_mean method", {
  units <- create_test_units(n_features = 3)
  units$C1_norm <- c(50, 100, 25)
  units$W1_norm <- c(50, 100, 25)
  result <- create_composite_index(units,
                                   indicators = c("C1_norm", "W1_norm"),
                                   aggregation = "geometric_mean",
                                   name = "geo_idx")
  expect_true("geo_idx" %in% names(result))
  expect_equal(result$geo_idx[1], 50, tolerance = 1) # sqrt(50*50) = 50
  expect_equal(result$geo_idx[2], 100, tolerance = 1) # sqrt(100*100) = 100
})

test_that("create_composite_index min method", {
  units <- create_test_units(n_features = 3)
  units$C1_norm <- c(80, 40, 60)
  units$W1_norm <- c(30, 70, 50)
  result <- create_composite_index(units,
                                   indicators = c("C1_norm", "W1_norm"),
                                   aggregation = "min",
                                   name = "min_idx")
  expect_true("min_idx" %in% names(result))
  # min takes the minimum of each row
  expect_equal(result$min_idx[1], 30)
  expect_equal(result$min_idx[2], 40)
})

test_that("create_composite_index max method", {
  units <- create_test_units(n_features = 3)
  units$C1_norm <- c(80, 40, 60)
  units$W1_norm <- c(30, 70, 50)
  result <- create_composite_index(units,
                                   indicators = c("C1_norm", "W1_norm"),
                                   aggregation = "max",
                                   name = "max_idx")
  expect_true("max_idx" %in% names(result))
  expect_equal(result$max_idx[1], 80)
  expect_equal(result$max_idx[2], 70)
})

test_that("create_composite_index handles NA values with na.rm", {
  units <- create_test_units(n_features = 3)
  units$C1_norm <- c(80, NA, 60)
  units$W1_norm <- c(30, 70, 50)
  result <- create_composite_index(units,
                                   indicators = c("C1_norm", "W1_norm"),
                                   na.rm = TRUE,
                                   name = "na_idx")
  expect_equal(result$na_idx[2], 70) # only W1_norm contributes
})

test_that("create_composite_index errors on wrong weights length", {
  units <- create_test_units(n_features = 3)
  units$C1_norm <- c(80, 40, 60)
  units$W1_norm <- c(30, 70, 50)
  expect_error(
    create_composite_index(units,
                           indicators = c("C1_norm", "W1_norm"),
                           weights = c(1, 2, 3)),
    regexp = NULL
  )
})

# --- invert_indicator() ---

test_that("invert_indicator works", {
  units <- create_test_units(n_features = 3)
  units$risk_norm <- c(80, 50, 20)
  result <- invert_indicator(units, indicators = "risk_norm", scale = 100)
  expect_true("risk_norm_inv" %in% names(result))
  expect_equal(result$risk_norm_inv, c(20, 50, 80))
  # Original should be removed (keep_original = FALSE by default)
  expect_false("risk_norm" %in% names(result))
})

test_that("invert_indicator with keep_original", {
  units <- create_test_units(n_features = 3)
  units$risk_norm <- c(80, 50, 20)
  result <- invert_indicator(units, indicators = "risk_norm",
                             keep_original = TRUE)
  expect_true("risk_norm" %in% names(result))
  expect_true("risk_norm_inv" %in% names(result))
})

test_that("invert_indicator errors on missing indicator", {
  units <- create_test_units(n_features = 3)
  expect_error(
    invert_indicator(units, indicators = "nonexistent"),
    regexp = NULL
  )
})


# --- R5 sens : normalize_indicator inverts the dieback indicator -----------
# (spec 008 / indicator-config) — R5 raw is "high = more dieback" (bad);
# its radar / famille_risque contribution must be flipped to "high = good"
# like R1-R4. Raw indicateur_r5_deperissement() is unchanged.

test_that("normalize_indicator inverts R5 (high dieback -> low score)", {
  expect_equal(
    normalize_indicator("indicateur_r5_deperissement", c(0, 20, 80, 100)),
    c(100, 80, 20, 0)
  )
  # short-code column form (create_family_index Strategy 1 detects "R5")
  expect_equal(normalize_indicator("R5", 80), 20)
  # clamps out-of-range before inverting
  expect_equal(normalize_indicator("R5", c(-10, 130)), c(100, 0))
})

test_that("normalize_indicator inverts R1: raw fire risk is high=bad", {
  # Ce test affirmait le contraire jusqu'en 0.180.0 — « a plain risk indicator
  # (already oriented high=good) is passed through » — et c'est cette fausse
  # prémisse, écrite noir sur blanc, qui a fait survivre le défaut. R1 brut est
  # « Higher = higher risk » (cf. son propre roxygen) : il s'inverse.
  expect_equal(normalize_indicator("indicateur_r1_feu", c(30, 70)), c(70, 30))
})

test_that("create_family_index: severe R5 dieback LOWERS famille_risque", {
  skip_if_not_installed("sf")
  mk <- function(r5) {
    sf::st_sf(
      R1 = 70, R2 = 70, R3 = 70, R4 = 70, R5 = r5,
      geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
    )
  }
  # R1-R4 = 70 BRUT, c'est-à-dire un risque assez élevé -> normalisés à 30
  # chacun. Raw R5 = 80 (dépérissement sévère) -> inversé à 20.
  sev  <- create_family_index(mk(80), method = "mean")
  good <- create_family_index(mk(5),  method = "mean")  # presque pas de dépérissement
  expect_equal(sev$famille_risque,  mean(c(30, 30, 30, 30, 20)))  # = 28
  expect_equal(good$famille_risque, mean(c(30, 30, 30, 30, 95)))  # = 43
  # severe dieback must pull the family score DOWN, not up
  expect_lt(sev$famille_risque, good$famille_risque)
})


# --- R6 / R7 : normalisation 0-100 explicite (spec 038) --------------------
# R6 (sensibilité microclimatique) et R7 (gel tardif) produisent déjà 0-100
# (haut = favorable). normalize_indicator les passe explicitement (clamp), sans
# retomber sur le repli naïf, et sans les inverser (≠ R5/T3).

test_that("normalize_indicator passes R6 through 0-100 (high = favorable)", {
  expect_equal(normalize_indicator("indicateur_r6_sensibilite", c(0, 55, 100)),
               c(0, 55, 100))
  expect_equal(normalize_indicator("R6", c(-10, 130)), c(0, 100))   # clamp
  expect_equal(normalize_indicator("sensibilite_score", c(32.5, 7.5)), c(32.5, 7.5))
})

test_that("normalize_indicator passes R7 through 0-100 (high = favorable)", {
  expect_equal(normalize_indicator("indicateur_r7_gel", c(0, 40, 100)),
               c(0, 40, 100))
  expect_equal(normalize_indicator("R7", c(-5, 105)), c(0, 100))    # clamp
})

test_that("normalize_indicator does NOT invert R6/R7 (unlike R5/T3)", {
  # une valeur haute reste haute (favorable), pas de 100 - values
  expect_equal(normalize_indicator("indicateur_r6_sensibilite", 80), 80)
  expect_equal(normalize_indicator("indicateur_r7_gel", 80), 80)
})


# --- Filet 2.c : couverture de normalisation (spec 038) --------------------
# Chaque indicateur de INDICATOR_FAMILIES doit avoir une règle 0-100 explicite
# (ref_max, case spécial) OU être déclaré 0-100 natif dans .NORMALIZE_NATIVE_0_100.
# Sinon, normalize_indicator retombe sur le repli naïf et AVERTIT.

test_that("no known indicator triggers the naive-fallback warning (spec 038)", {
  cols <- get_all_column_names()
  expect_true(length(cols) >= 31)
  for (col in cols) {
    # aucune colonne d'indicateur connue ne doit émettre l'avertissement de repli
    expect_no_warning(normalize_indicator(col, c(0, 50, 100)))
  }
})

test_that("normalize_indicator warns on a known indicator left unnormalized", {
  # simule un futur oubli : un indicateur "connu" (via get_all_column_names mocké)
  # qui n'a ni ref_max, ni case spécial, ni déclaration 0-100 native -> il tombe
  # au repli naïf et DOIT avertir. Mock d'une fonction (robuste).
  orig <- get_all_column_names()                     # capturé avant le mock (pas de récursion)
  testthat::local_mocked_bindings(
    get_all_column_names = function() c(orig, "indicateur_zz_oubli")
  )
  expect_warning(normalize_indicator("indicateur_zz_oubli", c(30, 70)),
                 "no explicit 0-100 rule")
})

test_that("normalize_indicator stays silent for a non-indicator column name", {
  # un nom qui n'est pas un indicateur connu ne déclenche pas le filet
  expect_no_warning(normalize_indicator("some_derived_column", c(0, 50, 100)))
})

# --- Convention du radar : 0-100, haut = bon (spec 048) --------------------
# Verrou de non-régression : R1-R5 sont orientés « haut = mauvais » à l'état
# brut et doivent tous être inversés. Jusqu'en 0.180.0 seul R5 l'était, si bien
# qu'une UGF très exposée obtenait un famille_risque flatteur.

test_that("les cinq indicateurs de risque sont inversés", {
  v <- c(0, 25, 50, 75, 100)
  for (ind in c("indicateur_r1_feu", "indicateur_r2_tempete",
                "indicateur_r3_secheresse", "indicateur_r4_abroutissement",
                "indicateur_r5_deperissement")) {
    expect_equal(normalize_indicator(ind, v), c(100, 75, 50, 25, 0),
                 info = ind)
    # Et par le code court, que create_family_index() accepte aussi.
    code <- toupper(sub("^indicateur_([a-z][0-9]+)_.*$", "\\1", ind))
    expect_equal(normalize_indicator(code, v), c(100, 75, 50, 25, 0),
                 info = code)
  }
})

test_that("R6 et R7 ne sont PAS inversés : ils sont déjà haut = bon", {
  v <- c(0, 25, 50, 75, 100)
  # « higher = less sensitive » et « high = low frost risk » : la source est
  # déjà dans le bon sens, les inverser les casserait.
  expect_equal(normalize_indicator("indicateur_r6_sensibilite", v), v)
  expect_equal(normalize_indicator("indicateur_r7_gel", v), v)
})

test_that("tout indicateur du radar est monotone croissant une fois normalisé", {
  # La convention ne tolère aucune exception : quel que soit l'indicateur,
  # une valeur normalisée plus haute doit valoir « mieux ».
  cols <- unlist(lapply(INDICATOR_FAMILIES, function(f) f$column_names),
                 use.names = FALSE)
  brut <- c(0, 1, 5, 20, 50, 100, 500, 2000)
  sens <- vapply(cols, function(ind) {
    n <- suppressWarnings(normalize_indicator(ind, brut))
    d <- diff(n[!is.na(n)]); d <- d[d != 0]
    if (!length(d)) "constant" else if (all(d > 0)) "croissant" else
      if (all(d < 0)) "decroissant" else "non_monotone"
  }, character(1))
  # Décroissant = l'indicateur brut est « haut = mauvais » et l'inversion a
  # bien eu lieu ; croissant = il était déjà « haut = bon ».
  expect_true(all(sens %in% c("croissant", "decroissant")),
              info = paste(names(sens)[!sens %in% c("croissant", "decroissant")],
                           collapse = ", "))
  # Les inversés, et eux seuls.
  attendu <- c("indicateur_r1_feu", "indicateur_r2_tempete",
               "indicateur_r3_secheresse", "indicateur_r4_abroutissement",
               "indicateur_r5_deperissement", "indicateur_t3_coupes_rases",
               "indicateur_s1_routes", "indicateur_s2_bati",
               # L1 rejoint la liste en 0.197.0 : le balayage de la spec 048 ne
               # l'avait pas attrapé parce qu'il comparait le sens NORMALISÉ au
               # sens DÉCLARÉ en roxygen, et le roxygen de L1 n'en déclare
               # aucun (réserve du §8 de cette spec).
               "indicateur_l1_effet_lisiere",
               # A6 (mission 144) : log(pente) moyen, brut « plus bas = mieux ».
               "indicateur_a6_pouvoir_tampon")
  expect_setequal(names(sens)[sens == "decroissant"], attendu)
})


# --- L1 sens : l'effet de lisière est « haut = mauvais » (spec 048.1) ------
# Le calcul (SI croissant, bâti à 90 dans le contraste, exposition au vent et
# au soleil), l'infobulle et `indicateur_n3_naturalite()` (anti_frag = 100 - L1)
# le lisent tous ainsi. Jusqu'en 0.196.0 la normalisation était la seule à le
# lire « haut = bon », et c'est elle qui décidait de l'affichage.

test_that("normalize_indicator inverse L1 (beaucoup de lisière -> score bas)", {
  v <- c(0, 25, 50, 75, 100)
  expect_equal(normalize_indicator("indicateur_l1_effet_lisiere", v),
               c(100, 75, 50, 25, 0))
  # Code court, forme que `create_family_index()` détecte en premier.
  expect_equal(normalize_indicator("L1", 80), 20)
  # Écrêtage avant inversion, comme pour R1-R5 et T3.
  expect_equal(normalize_indicator("L1", c(-10, 130)), c(100, 0))
})

test_that("les deux slugs retirés de la famille L sont CROISÉS (spec 045)", {
  v <- c(0, 25, 50, 75, 100)
  # `indicateur_l2_fragmentation` est l'ancien nom de L1 (effet de lisière) :
  # il porte des valeurs « haut = mauvais » et s'inverse.
  expect_equal(normalize_indicator("indicateur_l2_fragmentation", v),
               c(100, 75, 50, 25, 0))
  # `indicateur_l1_sylvosphere` est l'ancien nom de L2 (morcellement) : COHESION
  # + AI, « haut = bon ». L'inverser retournerait des données déjà écrites.
  expect_equal(normalize_indicator("indicateur_l1_sylvosphere", v), v)
  expect_equal(normalize_indicator("indicateur_l2_morcellement", v), v)
  expect_equal(normalize_indicator("L2", v), v)
})

test_that("create_family_index: beaucoup de lisière BAISSE famille_paysage", {
  skip_if_not_installed("sf")
  mk <- function(l1) {
    sf::st_sf(
      L1 = l1, L2 = 60, L3 = 0.25,
      geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
    )
  }
  # L3 brut 0,25 -> 0,25 / .L3_MAX_DISPERSION (0,5) * 100 = 50.
  expose <- create_family_index(mk(85), method = "mean")  # lanière bordée de bâti
  abrite <- create_family_index(mk(15), method = "mean")  # cœur de massif
  expect_equal(expose$famille_paysage, mean(c(15, 60, 50)))
  expect_equal(abrite$famille_paysage, mean(c(85, 60, 50)))
  expect_lt(expose$famille_paysage, abrite$famille_paysage)
})

# --- T1 : un ÂGE EN ANNÉES, borné à 200 ans (spec 048 §10) ----------------
# T1 était déclaré natif 0-100 alors qu'il rend un âge. L'écrêtage faisait
# sortir 150 ans et 250 ans au même 100, et notait un peuplement de 30 ans à
# 30/100 — une note d'ancienneté qui était en fait l'âge lui-même.

test_that("normalize_indicator borne T1 à 200 ans, sans l'inverser", {
  expect_equal(normalize_indicator("indicateur_t1_anciennete", c(0, 50, 100, 200)),
               c(0, 25, 50, 100))
  # Code court, forme que `create_family_index()` détecte en premier.
  expect_equal(normalize_indicator("T1", 50), 25)
  # Au-delà de la borne : saturation, pas de dépassement. 200 ans est le seuil
  # au-delà duquel l'ancienneté est tenue pour maximale — c'est délibéré.
  expect_equal(normalize_indicator("T1", c(400, -10)), c(100, 0))
})

test_that("T1 n'est plus écrêté : le domaine forestier courant s'étale", {
  # Le défaut exact, verrouillé : sous l'ancien passthrough, 150 et 250 ans
  # rendaient tous deux 100. C'est le test qui aurait échoué avant la 0.197.0.
  n <- normalize_indicator("indicateur_t1_anciennete", c(150, 250))
  expect_false(isTRUE(all.equal(n[1], n[2])))
  expect_lt(n[1], n[2])
  # Et à l'intérieur du domaine courant, les âges se distinguent vraiment —
  # c'est ce que la borne de 200 ans achète par rapport à une borne lointaine.
  expect_equal(normalize_indicator("T1", c(30, 80, 120, 150)), c(15, 40, 60, 75))
})

test_that("T1 a bien une règle : pas de repli naïf, pas d'avertissement", {
  expect_no_warning(normalize_indicator("indicateur_t1_anciennete", c(30, 900)))
  expect_true(nemeton:::.normalize_has_rule("indicateur_t1_anciennete"))
})

# --- E1 / E2 : le même nombre, donc la même borne (spec 048 §11) ----------
# E2 se calcule DEPUIS E1 (E1 × 4500 kWh × 0,222 kgCO2/kWh / 1000 = E1 × 0,999)
# et les deux dérivent linéairement du volume, donc de P1. Ils portaient
# pourtant trois bornes différentes : E1 saturait à 182 m³/ha, E2 à 455, P1 à
# 800. Bornes alignées sur P1 en 0.197.0.

# E1 = V × harvest_rate × residue_fraction × rho/1000, defaults + rho 550
# (densité déjà sèche : le facteur 0,5 a été retiré à l'audit 1.0).
.e1_depuis_volume <- function(V) V * 0.02 * 0.3 * 550 / 1000

test_that("E1 et E2 portent la même borne, puisqu'ils portent le même nombre", {
  # Le facteur de conversion E1 -> E2 vaut 0,999 : à 0,1 % près, c'est la même
  # grandeur. Deux bornes différentes étaient donc indéfendables.
  v <- c(0, 0.66, 1.32, 2.64)
  expect_equal(normalize_indicator("indicateur_e1_bois_energie", v),
               normalize_indicator("indicateur_e2_evitement", v))
  expect_equal(normalize_indicator("indicateur_e1_bois_energie", v),
               c(0, 25, 50, 100))
})

test_that("E1, E2 et P1 notent le même peuplement pareil", {
  # Les trois sont strictement proportionnels au volume sur pied. Le test qui
  # aurait échoué avant la 0.197.0 : à 182 m³/ha, E1 valait 100 et P1 22,8.
  for (V in c(50, 100, 182, 300, 400, 600, 800)) {
    e1 <- .e1_depuis_volume(V)
    expect_equal(normalize_indicator("indicateur_e1_bois_energie", e1),
                 normalize_indicator("indicateur_p1_volume", V),
                 tolerance = 1e-6, info = paste("V =", V))
    # E2 = E1 × 0,999 : il reste 0,1 % d'écart, soit au plus 0,1 point sur
    # l'échelle. On l'énonce, plutôt que de le cacher dans une tolérance.
    ecart <- abs(normalize_indicator("indicateur_e2_evitement", e1 * 0.999) -
                 normalize_indicator("indicateur_p1_volume", V))
    expect_lt(ecart, 0.11)
  }
})

test_that("E1 ne sature plus au milieu du domaine forestier courant", {
  # 100-400 m³/ha est la plage que l'infobulle de P1 annonce comme typique :
  # aucune de ses bornes ne doit rendre 100, sinon l'axe ne discrimine plus.
  n <- normalize_indicator("indicateur_e1_bois_energie",
                           vapply(c(100, 400), .e1_depuis_volume, numeric(1)))
  expect_true(all(n < 100))
  expect_lt(n[1], n[2])
})

# --- Les orientations qui sont fixées À LA SOURCE (spec 048 §12) ----------
# A3, A4 et W4 ne sont pas « natifs 0-100 par chance » : le module microclimat
# les oriente lui-même via `.micro_norm(decreasing =)`. C'est ce qui rend leur
# passthrough correct dans `normalize_indicator()` — et ce qui rendrait une
# seconde inversion fausse. Ces tests verrouillent la moitié SOURCE de
# l'affirmation ; le balayage des colonnes verrouille l'autre.

test_that("A3 et W4 sont retournés à la source, A4 ne l'est pas", {
  f <- nemeton:::.micro_norm
  b <- nemeton:::.MICRO_BOUNDS
  # A3 : T°max sous couvert — brut « haut = chaud = mauvais », donc retourné.
  expect_equal(f(15, b$a3[["lo"]], b$a3[["hi"]], TRUE), 100)
  expect_equal(f(40, b$a3[["lo"]], b$a3[["hi"]], TRUE), 0)
  # W4 : VPD — brut « haut = air sec = mauvais », donc retourné.
  expect_equal(f(0.5, b$w4[["lo"]], b$w4[["hi"]], TRUE), 100)
  expect_equal(f(4.0, b$w4[["lo"]], b$w4[["hi"]], TRUE), 0)
  # A4 : tamponnement — brut « haut = mieux protégé », déjà dans le bon sens.
  expect_equal(f(0,  b$a4[["lo"]], b$a4[["hi"]], FALSE), 0)
  expect_equal(f(10, b$a4[["lo"]], b$a4[["hi"]], FALSE), 100)
})

test_that("N2 a un PLANCHER de 15 : une unité sans bois ne vaut pas 0", {
  # Documenté dans son @return depuis la 0.198.0. N2 ne balaie donc jamais le
  # bas de son échelle, et un N2 faible n'est pas la même affirmation qu'un
  # zéro — ce que le seul « score 0-100 » laissait croire.
  skip_if_not_installed("sf")
  unit <- sf::st_sf(
    id = 1L,
    geometry = sf::st_sfc(sf::st_polygon(list(matrix(
      c(0, 0, 10, 0, 10, 10, 0, 10, 0, 0), ncol = 2, byrow = TRUE))), crs = 2154)
  )
  # Une couche « forêt ancienne » disjointe de l'unité : ni ancien, ni boisé.
  loin <- sf::st_sf(
    geometry = sf::st_sfc(sf::st_polygon(list(matrix(
      c(1e4, 1e4, 1e4 + 10, 1e4, 1e4 + 10, 1e4 + 10, 1e4, 1e4 + 10, 1e4, 1e4),
      ncol = 2, byrow = TRUE))), crs = 2154)
  )
  res <- suppressWarnings(indicateur_n2_continuite(unit, foret_ancienne = loin))
  expect_equal(res$N2[[1]], 15)
  # Et le plancher n'est pas écrasé par la normalisation.
  expect_equal(normalize_indicator("indicateur_n2_continuite", 15), 15)
})

test_that("indicateur_n3_naturalite lit le L1 BRUT, pas le normalisé", {
  # N3 applique sa PROPRE inversion (anti_frag = 100 - L1). Il lit la colonne
  # brute, que `create_family_index()` ne mute pas : sans ce verrou, quelqu'un
  # qui « harmoniserait » N3 sur la nouvelle convention l'inverserait deux fois.
  skip_if_not_installed("sf")
  units <- sf::st_sf(
    N1 = 80, N2 = 60, L1 = 90, B3 = 40,
    geometry = sf::st_sfc(sf::st_point(c(0, 0)), crs = 4326)
  )
  out <- indicateur_n3_naturalite(units)
  expect_equal(out$N3, 0.35 * 80 + 0.35 * 60 + 0.15 * (100 - 90) + 0.15 * 40)
  # Et la colonne source n'a pas bougé.
  expect_equal(out$L1, 90)
})

# --- Audit 1.0, constats mineurs du socle -----------------------------------

test_that("normalize_vector : avec na.rm = FALSE, un NA rend NA (pas 50 ni 0)", {
  # Avant : min(..., na.rm = FALSE) valait NA et la branche « valeurs
  # identiques » renvoyait 50 pour TOUT le vecteur (0 en z-score).
  x <- c(10, NA, 30, 50)
  expect_true(all(is.na(
    suppressWarnings(nemeton:::normalize_vector(x, "minmax", na.rm = FALSE))
  )))
  expect_true(all(is.na(
    suppressWarnings(nemeton:::normalize_vector(x, "zscore", na.rm = FALSE))
  )))
  expect_true(all(is.na(
    nemeton:::normalize_vector(x, "quantile", na.rm = FALSE)
  )))
  # na.rm = TRUE inchangé
  expect_equal(nemeton:::normalize_vector(x, "minmax"), c(0, NA, 50, 100))
})

test_that("normalize_indicators : l'auto-détection ignore les colonnes déjà normalisées", {
  units <- create_test_units(n_features = 3)
  units$C1 <- c(10, 20, 30)
  units$C1_norm <- c(0, 50, 100)
  units$famille_carbone <- c(10, 20, 30)
  units$famille_carbone_norm <- c(0, 50, 100)
  result <- suppressMessages(normalize_indicators(units, method = "minmax"))
  expect_false("C1_norm_norm" %in% names(result))
  expect_false("famille_carbone_norm_norm" %in% names(result))
  expect_true("C1_norm" %in% names(result))
})

test_that("normalize_indicators : erreur explicite quand rien n'est détecté", {
  test_data <- data.frame(id = 1:3, score = c(10, 20, 30))
  err <- expect_error(normalize_indicators(test_data))
  expect_match(conditionMessage(err), "indicators =", fixed = TRUE)
})

test_that("normalize_indicator valide `indicator` (une chaîne non NA)", {
  expect_error(normalize_indicator(3, 1:3), "indicator")
  expect_error(normalize_indicator(NA_character_, 1:3), "indicator")
  expect_error(normalize_indicator(c("a", "b"), 1:3), "indicator")
  expect_error(normalize_indicator(NULL, 1:3), "indicator")
})

# --- Mission 324 : jamais de score inventé sous 3 UGF ------------------------

test_that("normalize_vector : sous 3 valeurs, NA + avertissement classé (3 méthodes)", {
  for (m in c("minmax", "zscore", "quantile")) {
    for (x in list(5, c(5, 9), c(5, 5))) {
      expect_warning(
        r <- nemeton:::normalize_vector(x, method = m),
        class = "nemeton_warning_reference_trop_petite"
      )
      expect_true(all(is.na(r)), info = paste(m, length(x)))
      expect_length(r, length(x))
    }
  }
  # compte les valeurs non NA de la référence, pas sa longueur
  expect_warning(
    r <- nemeton:::normalize_vector(c(1, 2, 3), "minmax", reference = c(1, NA, NA)),
    class = "nemeton_warning_reference_trop_petite"
  )
  expect_true(all(is.na(r)))
})

test_that("normalize_vector : à 3 UGF, chiffres inchangés (contre-épreuve)", {
  expect_equal(nemeton:::normalize_vector(c(0, 50, 100), "minmax"), c(0, 50, 100))
  expect_equal(nemeton:::normalize_vector(c(1, 2, 3), "zscore"), c(-1, 0, 1))
  expect_equal(nemeton:::normalize_vector(c(1, 2, 3), "quantile"),
               c(100 / 3, 200 / 3, 100))
  # valeurs identiques à partir de 3 : comportement antérieur (50 / 0)
  expect_warning(r <- nemeton:::normalize_vector(c(4, 4, 4), "minmax"),
                 "All values are identical")
  expect_equal(r, c(50, 50, 50))
  expect_warning(r <- nemeton:::normalize_vector(c(4, 4, 4), "zscore"),
                 "Standard deviation is 0")
  expect_equal(r, c(0, 0, 0))
})

test_that("normalize_indicators : 1 et 2 UGF -> NA, 3 UGF -> échelle", {
  mk <- function(n) {
    u <- create_test_units(n_features = n)
    u$C1 <- seq(10, by = 10, length.out = n)
    u
  }
  for (n in 1:2) {
    expect_warning(
      r <- normalize_indicators(mk(n), indicators = "C1", method = "minmax"),
      class = "nemeton_warning_reference_trop_petite"
    )
    expect_true(all(is.na(r$C1_norm)))
  }
  r <- normalize_indicators(mk(3), indicators = "C1", method = "minmax")
  expect_equal(r$C1_norm, c(0, 50, 100))
})

test_that("chemin normal inchangé avec 1 UGF : normalize_indicator() même score qu'à 2 et 20 UGF", {
  # le score d'une valeur ne dépend pas du nombre d'UGF (bornes fixes de config)
  s <- vapply(c(1, 2, 20), function(n) {
    x <- c(60, rep(40, n - 1))
    suppressWarnings(suppressMessages(
      as.numeric(normalize_indicator("C1", x))[1]
    ))
  }, numeric(1))
  expect_equal(s[1], s[2])
  expect_equal(s[1], s[3])
  expect_false(is.na(s[1]))
})

test_that("create_composite_index : scale_to_100 sous 3 UGF avertit et ne renormalise pas", {
  mk <- function(n) {
    u <- create_test_units(n_features = n)
    u$a_norm <- seq(20, by = 10, length.out = n)
    u$b_norm <- seq(30, by = 10, length.out = n)
    u
  }
  for (n in 1:2) {
    expect_warning(
      r <- create_composite_index(mk(n), c("a_norm", "b_norm"),
                                  aggregation = "min", scale_to_100 = TRUE),
      class = "nemeton_warning_reference_trop_petite"
    )
    expect_equal(r$composite_index, seq(20, by = 10, length.out = n))
  }
  r <- create_composite_index(mk(3), c("a_norm", "b_norm"),
                              aggregation = "min", scale_to_100 = TRUE)
  expect_equal(r$composite_index, c(0, 50, 100))
  # moyenne pondérée : jamais renormalisée, pas d'avertissement
  expect_no_warning(
    create_composite_index(mk(1), c("a_norm", "b_norm"))
  )
})

test_that("reference_data explicite (c(0, 100)) : échelle choisie, acceptée avec 1 UGF", {
  u1 <- create_test_units(n_features = 1)
  u1$C1 <- 40
  r <- normalize_indicators(u1, indicators = "C1", method = "minmax",
                            reference_data = data.frame(C1 = c(0, 100)))
  expect_equal(r$C1_norm, 40)
  # sans reference_data : 1 et 2 UGF -> NA + avertissement nommant l'indicateur
  for (n in 1:2) {
    u <- create_test_units(n_features = n)
    u$C1 <- seq(10, by = 10, length.out = n)
    expect_warning(
      r <- normalize_indicators(u, indicators = "C1", method = "minmax"),
      "C1"
    )
    expect_true(all(is.na(r$C1_norm)))
  }
})
