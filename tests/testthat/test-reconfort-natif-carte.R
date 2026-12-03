# Etape 5 du moteur natif (spec 074) : carte par blocs et argument `moteur`.
# Donnees synthetiques construites dans le test, sans reseau, sans conda.

nc_raster <- function(vals, nr = 6, nc = 8, res = 10, x0 = 840000, y0 = 6690000) {
  r <- terra::rast(nrows = nr, ncols = nc, xmin = x0, xmax = x0 + nc * res,
                   ymin = y0 - nr * res, ymax = y0, crs = "EPSG:2154")
  terra::values(r) <- vals
  r
}

# Scene MAJA minimale : six bandes FRE + B2 + trois masques R1.
nc_scene <- function(racine, jour, bandes, clm = NULL, nr = 6, nc = 8) {
  n <- nr * nc
  pre <- sprintf("SENTINEL2A_%s-104753-241_L2A_T31TFN_C_V4-0", jour)
  sc <- file.path(racine, pre)
  dir.create(file.path(sc, "MASKS"), recursive = TRUE)
  for (b in c("B2", names(bandes))) {
    v <- if (b == "B2") rep(500, n) else rep(bandes[[b]], n)
    terra::writeRaster(nc_raster(v, nr, nc), file.path(sc, sprintf("%s_FRE_%s.tif", pre, b)),
                       datatype = "INT2S")
  }
  for (m in c("CLM_R1", "SAT_R1", "EDG_R1")) {
    v <- rep(0, n)
    if (m == "CLM_R1" && !is.null(clm)) v[clm] <- 1
    terra::writeRaster(nc_raster(v, nr, nc), file.path(sc, "MASKS", sprintf("%s_%s.tif", pre, m)),
                       datatype = "INT1U")
  }
  sc
}

# Modele a 3 arbres, testant les 2 premieres des 4 variables (2 dates de grille).
nc_modele <- function() {
  arbre <- function(k, attr, seuil, classes) {
    c(sprintf("%d 3 0 0 0 %d %s 1 2 0 0 0 0 0 0 0 1", k, attr, seuil),
      sprintf("%d 2 0 %d %d 2", k, classes[1], classes[2]),
      sprintf("%d 1 0 3 3", k))
  }
  f <- tempfile(fileext = ".txt")
  writeLines(c("#RFClassifier with_dictionary", "3 1 2 3 ",
               "22 serialization::archive 18 0 0 3 0 0 1 0",
               arbre(0, 0, "5.0e-01", c(0, 2)),
               arbre(1, 1, "5.0e-01", c(1, 2)),
               arbre(2, 0, "3.0e-01", c(0, 1))), f)
  reconfort_sharkrf_lire(f)
}

test_that("moteur : validation de l'argument", {
  con <- NULL
  expect_error(
    run_reconfort_dieback(con = con, zone_id = 1L, cache_dir = tempdir(),
                          tiles = "T31UDP", moteur = "gdal"),
    "should be one of")
  expect_identical(eval(formals(run_reconfort_dieback)$moteur)[1L], "iota2")
})

test_that("scenes : dates lues dans les noms, triees, bornees", {
  racine <- withr::local_tempdir()
  for (j in c("20250301", "20240115", "20241210")) {
    nc_scene(racine, j, list(B4 = 800, B5 = 800, B6 = 800, B8A = 800, B11 = 800, B12 = 800))
  }
  s <- .reconfort_natif_scenes(racine)
  expect_equal(s$date, as.Date(c("2024-01-15", "2024-12-10", "2025-03-01")))
  s2 <- .reconfort_natif_scenes(racine, debut = as.Date("2024-06-01"))
  expect_equal(nrow(s2), 2L)
  expect_error(.reconfort_natif_scenes(racine, debut = as.Date("2030-01-01")))
})

test_that("float32 : aller-retour 4 octets", {
  x <- matrix(c(0.1, 1 / 3, NA, 2), 2)
  y <- .reconfort_natif_float32(x)
  expect_equal(dim(y), c(2L, 2L))
  expect_equal(y[1, 1], as.numeric(0.1), tolerance = 1e-7)
  expect_false(identical(y[1, 1], 0.1))  # bien arrondi en simple precision
  expect_true(is.na(y[1, 2]))
})

test_that("carte native de bout en bout sur un petit bloc, blocs de lignes = un seul passage", {
  racine <- withr::local_tempdir()
  bd <- list(B4 = 800, B5 = 900, B6 = 1000, B8A = 3000, B11 = 1500, B12 = 700)
  # deux dates ; la 2e a un nuage sur les pixels 1 et 2 : leur serie se comble
  nc_scene(racine, "20250101", bd)
  nc_scene(racine, "20250201", bd, clm = c(1, 2))
  nc_scene(racine, "20250301", bd)
  scenes <- .reconfort_natif_scenes(racine)
  # masque OSO : les 10 premiers pixels classes, le reste hors masque
  osov <- rep(0, 48); osov[1:10] <- 1
  mpath <- tempfile(fileext = ".tif")
  terra::writeRaster(nc_raster(osov), mpath, datatype = "INT1U")
  testthat::local_mocked_bindings(
    .reconfort_dates_grille = function(...) as.Date(c("2025-01-15", "2025-02-15")))
  grille <- .reconfort_natif_fichier_bande(scenes$dossier[1L], "B2")
  sortie1 <- withr::local_tempdir()
  m4 <- nc_modele(); m4$n_vars <- 4L
  r1 <- .reconfort_carte_natif(scenes, m4, grille, mpath, 2025L, "v3",
                               sortie1, px_bloc = 8L, quiet = TRUE)  # 1 ligne par bloc
  sortie2 <- withr::local_tempdir()
  r2 <- .reconfort_carte_natif(scenes, m4, grille, mpath, 2025L, "v3",
                               sortie2, px_bloc = 100000L, quiet = TRUE)  # un seul bloc
  # memes fichiers que la voie IOTA2
  expect_setequal(basename(unlist(r1[-1L])),
                  c("Classif_Seed_0.tif", "Final_Classif_masked_2025.tif",
                    "ProbabilityMap_seed_0.tif", "Final_Proba_map_masked2025.tif",
                    "Final_continuous_score_masked2025.tif"))
  # le decoupage en blocs ne change rien
  for (k in names(r1)[-1L]) {
    expect_equal(terra::values(terra::rast(r1[[k]])), terra::values(terra::rast(r2[[k]])))
  }
  cl <- terra::values(terra::rast(r1$classif), mat = FALSE)
  expect_true(all(cl[11:48] == 0))      # hors masque
  expect_true(all(cl[1:10] %in% 1:3))   # dans le masque, y compris sous le nuage
  expect_equal(length(unique(cl[1:10])), 1L)  # series identiques une fois comblees
  p <- terra::values(terra::rast(r1$probability))
  expect_true(all(rowSums(p[1:10, ]) == 1000))
  expect_equal(terra::nlyr(terra::rast(r1$probability)), 3L)
})

test_that("run_reconfort_dieback(moteur = 'natif') : pas d'IOTA2, run_meta.json porte moteur", {
  skip_if_terra_write_broken()
  skip_if_not_installed("RSQLite")
  con <- DBI::dbConnect(RSQLite::SQLite(), ":memory:")
  withr::defer(DBI::dbDisconnect(con))
  cache <- withr::local_tempdir()
  calls <- new.env()
  testthat::local_mocked_bindings(
    .ensure_reconfort_python = function(...) stop("conda ne doit pas servir"),
    .reconfort_run_py = function(...) { calls$script <- "iota2"; 0L },
    ensure_reconfort_model = function(...) {
      p <- file.path(withr::local_tempdir(.local_envir = parent.frame(2)), "m.txt")
      writeLines("model", p); p
    },
    ensure_reconfort_oso_mask = function(...) {
      p <- file.path(withr::local_tempdir(.local_envir = parent.frame(2)), "oso.tif")
      writeLines("mask", p); p
    },
    reconfort_ingest_s2 = function(tiles = NULL, s2_root, ...) {
      ex <- file.path(s2_root, "extracted", tiles)
      for (e in ex) dir.create(e, recursive = TRUE, showWarnings = FALSE)
      list(tiles = tiles, s2_root = s2_root, extracted = ex)
    },
    .reconfort_stac_sonde_une = function(...) list(statut = 200L, cause = NA_character_),
    .reconfort_fenetre_cles_presentes = function() TRUE,
    .reconfort_fenetre_verifier_acces = function(...) invisible(TRUE))
  testthat::local_mocked_bindings(
    reconfort_sharkrf_lire = function(...) structure(list(n_vars = 2L), class = "reconfort_sharkrf"),
    .reconfort_natif_scenes = function(...) data.frame(date = as.Date("2024-03-01"), dossier = "x"),
    .reconfort_natif_fichier_bande = function(...) "b2.tif",
    .reconfort_carte_natif = function(scenes, modele, grille, masque_path, s2_year,
                                      v_model, final_dir, ...) {
      calls$natif <- TRUE
      dir.create(final_dir, recursive = TRUE, showWarnings = FALSE)
      for (f in c("Classif_Seed_0.tif", "ProbabilityMap_seed_0.tif",
                  "Final_continuous_score_masked2024.tif")) {
        writeLines("x", file.path(final_dir, f))
      }
      list(final_dir = final_dir,
           classif = file.path(final_dir, "Classif_Seed_0.tif"),
           classif_masked = NA_character_,
           probability = file.path(final_dir, "ProbabilityMap_seed_0.tif"),
           probability_masked = NA_character_,
           continuous_score = file.path(final_dir, "Final_continuous_score_masked2024.tif"))
    })
  res <- suppressWarnings(run_reconfort_dieback(
    con = con, zone_id = 7L, cache_dir = cache, s2_year = 2024L,
    tiles = "T31UDP", quiet = TRUE, moteur = "natif"))
  expect_true(calls$natif)
  expect_null(calls$script)   # le script IOTA2 n'a pas tourne
  meta <- jsonlite::fromJSON(res$meta)
  expect_identical(meta$moteur, "natif")
  # plusieurs tuiles : refuse
  expect_error(run_reconfort_dieback(
    con = con, zone_id = 7L, cache_dir = cache, s2_year = 2024L,
    tiles = c("T31UDP", "T31TFN"), quiet = TRUE, moteur = "natif"), "one MGRS tile")
})
