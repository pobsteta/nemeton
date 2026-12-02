# Test Suite for Package Datasets
# massif_demo_units with 12-family referential

test_that("massif_demo_units has correct structure", {
  skip_if_not_installed("sf")

  data("massif_demo_units", package = "nemeton")

  expect_s3_class(massif_demo_units, "sf")
  expect_equal(nrow(massif_demo_units), 20)
  expect_true("geometry" %in% names(massif_demo_units))
  expect_true("parcel_id" %in% names(massif_demo_units))
  expect_equal(sf::st_crs(massif_demo_units)$epsg, 2154)
})

test_that("massif_demo_units carries the 44 indicators and their _norm", {
  skip_if_not_installed("sf")

  data("massif_demo_units", package = "nemeton")
  codes <- indicator_labels()$code
  expect_length(codes, 47)
  # P4 (spec 072) est posterieur au jeu : le jeu reste STRICTEMENT inchange
  # (non-regression), il porte les 44 autres indicateurs. A6 et B6 (mission
  # 144) sont posterieurs au jeu eux aussi.
  codes <- setdiff(codes, c("P4", "A6", "B6"))
  expect_length(codes, 44)

  expect_length(setdiff(codes, names(massif_demo_units)), 0)
  expect_length(setdiff(paste0(codes, "_norm"), names(massif_demo_units)), 0)
  for (ind in codes) {
    expect_type(massif_demo_units[[ind]], "double")
    expect_type(massif_demo_units[[paste0(ind, "_norm")]], "double")
  }

  # Calcules par le paquet depuis les couches de demo (data-raw/massif_demo.R)
  calcules <- c("C1", "B3", "W1", "W2", "W3", "A1", "A2", "F2", "L1", "L2",
                "T1", "R1", "R2", "R3", "S1", "P1", "P2", "P3",
                "E1", "E2", "N2")
  for (ind in calcules) {
    expect_true(any(!is.na(massif_demo_units[[ind]])), info = ind)
  }
  # Sans source dans la demo : colonne presente, toute NA
  for (ind in setdiff(codes, calcules)) {
    expect_true(all(is.na(massif_demo_units[[ind]])), info = ind)
  }
  # Les conditionnels portent leur statut
  for (st in c("b4_status", "l3_status", "w4_status", "a3_status", "a4_status",
               "a5_status", "r5_status", "r6_status", "r7_status", "t3_status")) {
    expect_true(all(startsWith(massif_demo_units[[st]], "skipped_no_")), info = st)
  }
})

test_that("massif_demo_units _norm columns follow normalize_indicator()", {
  skip_if_not_installed("sf")

  data("massif_demo_units", package = "nemeton")
  # P4 (spec 072) et A6, B6 (mission 144, posterieurs au jeu) : le jeu reste
  # inchange, ils n'y figurent pas.
  for (ind in setdiff(indicator_labels()$code, c("P4", "A6", "B6"))) {
    st_col <- paste0(tolower(ind), "_status")
    st <- if (st_col %in% names(massif_demo_units)) massif_demo_units[[st_col]]
    expect_equal(
      massif_demo_units[[paste0(ind, "_norm")]],
      as.double(normalize_indicator(ind, massif_demo_units[[ind]], statut = st)),
      info = ind
    )
    v <- massif_demo_units[[paste0(ind, "_norm")]]
    expect_true(all(v >= 0 & v <= 100, na.rm = TRUE), info = ind)
  }
})

test_that("massif_demo_units has all 12 family composites in valid range", {
  skip_if_not_installed("sf")

  data("massif_demo_units", package = "nemeton")

  required_families <- unname(nemeton:::FAMILLE_NMT_MAP[c("C", "B", "W", "A", "F", "L", "T", "R", "S", "P", "E", "N")])

  missing_families <- setdiff(required_families, names(massif_demo_units))
  expect_length(missing_families, 0)

  for (fam in required_families) {
    expect_type(massif_demo_units[[fam]], "double")
    values <- massif_demo_units[[fam]]
    expect_true(all(values >= 0 & values <= 100, na.rm = TRUE))
    expect_true(any(!is.na(values)))
  }
})

test_that("massif_demo_units has base attributes", {
  skip_if_not_installed("sf")

  data("massif_demo_units", package = "nemeton")

  # Base attributes from original massif_demo_units
  expect_true("parcel_id" %in% names(massif_demo_units))
  expect_true("species" %in% names(massif_demo_units))
  expect_true("age" %in% names(massif_demo_units))
  expect_true("density" %in% names(massif_demo_units))
  expect_true("surface_ha" %in% names(massif_demo_units))

  expect_true(all(massif_demo_units$surface_ha > 0, na.rm = TRUE))
})

test_that("massif_demo_units family indices match create_family_index()", {
  skip_if_not_installed("sf")

  data("massif_demo_units", package = "nemeton")
  fams <- unname(nemeton:::FAMILLE_NMT_MAP[c("C", "B", "W", "A", "F", "L", "T", "R", "S", "P", "E", "N")])
  brut <- massif_demo_units[, setdiff(names(massif_demo_units), fams)]
  recalc <- suppressWarnings(create_family_index(brut))
  for (fam in fams) {
    expect_equal(massif_demo_units[[fam]], recalc[[fam]], info = fam)
  }
})

# ==============================================================================
# Tests for massif_demo_layers()
# ==============================================================================

test_that("massif_demo_layers returns valid nemeton_layers object", {
  skip_if_not_installed("terra")
  skip_if_not_installed("sf")

  layers <- massif_demo_layers()

  expect_s3_class(layers, "nemeton_layers")
  expect_true(is.list(layers))
  expect_true("rasters" %in% names(layers))
  expect_true("vectors" %in% names(layers))
})

test_that("massif_demo_layers contains required rasters", {
  skip_if_not_installed("terra")

  layers <- massif_demo_layers()

  # Required rasters
  required_rasters <- c("biomass", "dem", "landcover")

  for (raster_name in required_rasters) {
    expect_true(raster_name %in% names(layers$rasters),
      info = paste("Missing raster:", raster_name))
  }
})

test_that("massif_demo_layers contains required vectors", {
  skip_if_not_installed("sf")

  layers <- massif_demo_layers()

  # Required vectors
  required_vectors <- c("roads", "water")

  for (vector_name in required_vectors) {
    expect_true(vector_name %in% names(layers$vectors),
      info = paste("Missing vector:", vector_name))
  }
})

test_that("massif_demo_layers rasters are loadable from paths", {
  skip_if_not_installed("terra")

  layers <- massif_demo_layers()

  # Rasters are lazy-loaded, get the path
  expect_true(!is.null(layers$rasters$biomass$path))

  # Test that we can load biomass raster from path
  biomass <- terra::rast(layers$rasters$biomass$path)
  expect_s4_class(biomass, "SpatRaster")
  expect_true(terra::ncell(biomass) > 0)
})

test_that("massif_demo_layers vectors are loadable from paths", {
  skip_if_not_installed("sf")

  layers <- massif_demo_layers()

  # Vectors are lazy-loaded, get the path
  expect_true(!is.null(layers$vectors$roads$path))

  # Test that we can load roads vector from path
  roads <- sf::st_read(layers$vectors$roads$path, quiet = TRUE)
  expect_s3_class(roads, "sf")
  expect_true(nrow(roads) > 0)
})

test_that("massif_demo_layers has consistent CRS across layers", {
  skip_if_not_installed("terra")
  skip_if_not_installed("sf")

  layers <- massif_demo_layers()

  # Load a raster and vector from paths
  biomass <- terra::rast(layers$rasters$biomass$path)
  roads <- sf::st_read(layers$vectors$roads$path, quiet = TRUE)

  # Get CRS
  raster_crs <- terra::crs(biomass, describe = TRUE)$code
  vector_crs <- sf::st_crs(roads)$epsg

  # Both should be EPSG:2154 (Lambert 93)
  expect_equal(as.numeric(raster_crs), 2154)
  expect_equal(vector_crs, 2154)
})

test_that("massif_demo_layers works with nemeton_compute", {
  skip_if_not_installed("terra")
  skip_if_not_installed("sf")

  data("massif_demo_units", package = "nemeton")
  layers <- massif_demo_layers()

  # Test computing a simple indicator
  result <- nemeton_compute(
    massif_demo_units[1:3, ],
    layers,
    indicators = "indicateur_c1_biomasse",
    preprocess = TRUE
  )

  expect_s3_class(result, "sf")
  expect_true("C1" %in% names(result))
})

test_that("massif_demo_layers print method works", {
  skip_if_not_installed("terra")
  layers <- massif_demo_layers()

  expect_output(print(layers), "nemeton_layers")
})

test_that("massif_demo_layers summary method works", {
  skip_if_not_installed("terra")
  layers <- massif_demo_layers()

  # summary should return a summary
  summary_result <- summary(layers)
  expect_true(is.list(summary_result) || is.character(summary_result) || !is.null(summary_result))
})
