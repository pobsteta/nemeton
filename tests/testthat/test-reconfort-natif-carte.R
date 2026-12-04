# Etape 5 du moteur natif (spec 074) : carte par blocs et argument `moteur`.
# Donnees synthetiques construites dans le test, sans reseau, sans conda.

nc_raster <- function(vals, nr = 6, nc = 8, res = 10, x0 = 840000, y0 = 6690000) {
  r <- terra::rast(nrows = nr, ncols = nc, xmin = x0, xmax = x0 + nc * res,
                   ymin = y0 - nr * res, ymax = y0, crs = "EPSG:2154")
  terra::values(r) <- vals
  r
}

# Scene MAJA minimale : six bandes FRE + B2 + trois masques R1. `bandes` : valeur
# constante ou vecteur de n valeurs par bande ; `res_bandes` : resolution des six
# bandes (B2 et masques restent a 10 m, comme une vraie scene).
nc_scene <- function(racine, jour, bandes, clm = NULL, nr = 6, nc = 8, res_bandes = 10,
                     sat = "A", tuile = "T31TFN", x0 = 840000) {
  n <- nr * nc
  pre <- sprintf("SENTINEL2%s_%s-104753-241_L2A_%s_C_V4-0", sat, jour, tuile)
  sc <- file.path(racine, pre)
  dir.create(file.path(sc, "MASKS"), recursive = TRUE)
  for (b in c("B2", names(bandes))) {
    if (b == "B2") {
      r <- nc_raster(rep(500, n), nr, nc, x0 = x0)
    } else {
      f <- res_bandes / 10
      r <- nc_raster(rep_len(bandes[[b]], (nr / f) * (nc / f)), nr / f, nc / f, res = res_bandes, x0 = x0)
    }
    terra::writeRaster(r, file.path(sc, sprintf("%s_FRE_%s.tif", pre, b)), datatype = "INT2S")
  }
  for (m in c("CLM_R1", "SAT_R1", "EDG_R1")) {
    v <- rep(0, n)
    if (m == "CLM_R1" && !is.null(clm)) v[clm] <- 1
    terra::writeRaster(nc_raster(v, nr, nc, x0 = x0), file.path(sc, "MASKS", sprintf("%s_%s.tif", pre, m)),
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
  expect_identical(eval(formals(run_reconfort_dieback)$moteur)[1L], "natif")
  expect_true("iota2" %in% eval(formals(run_reconfort_dieback)$moteur))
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
                               sortie1, px_bloc = 8L, erosion_px = 0L, quiet = TRUE)  # 1 ligne par bloc
  sortie2 <- withr::local_tempdir()
  r2 <- .reconfort_carte_natif(scenes, m4, grille, mpath, 2025L, "v3",
                               sortie2, px_bloc = 100000L, erosion_px = 0L, quiet = TRUE)  # un seul bloc
  # memes fichiers que la voie IOTA2
  expect_setequal(basename(unlist(r1[-1L])),
                  c("Classif_Seed_0.tif", "Final_Classif_masked_2025.tif",
                    "ProbabilityMap_seed_0.tif", "Final_Proba_map_masked2025.tif",
                    "Final_continuous_score_masked2025.tif"))
  # le decoupage en blocs ne change rien
  for (k in names(r1)[-1L]) {
    expect_equal(terra::values(terra::rast(r1[[k]])), terra::values(terra::rast(r2[[k]])))
  }
  # NoData = 0 comme IOTA2 : un 0 se lit NA
  cl <- terra::values(terra::rast(r1$classif), mat = FALSE); cl[is.na(cl)] <- 0
  expect_true(all(cl[11:48] == 0))      # hors masque
  expect_true(all(cl[1:10] %in% 1:3))   # dans le masque, y compris sous le nuage
  expect_equal(length(unique(cl[1:10])), 1L)  # series identiques une fois comblees
  p <- terra::values(terra::rast(r1$probability)); p[is.na(p)] <- 0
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
    .reconfort_natif_appliquer_masque = function(rasters, ...) rasters,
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
    tiles = "T31UDP", quiet = TRUE))   # moteur par defaut = natif (mission 157)
  expect_true(calls$natif)
  expect_null(calls$script)   # le script IOTA2 n'a pas tourne
  meta <- jsonlite::fromJSON(res$meta)
  expect_identical(meta$moteur, "natif")
})

test_that("scenes : une scene vue par deux chemins ne compte qu'une fois, sans borne de dates", {
  r1 <- withr::local_tempdir(); r2 <- withr::local_tempdir()
  bd <- list(B4 = 800, B5 = 800, B6 = 800, B8A = 800, B11 = 800, B12 = 800)
  for (r in c(r1, r2)) nc_scene(r, "20250115", bd)   # meme scene, deux dossiers
  nc_scene(r1, "20261117", bd)                       # apres la derniere date de grille
  s <- .reconfort_natif_scenes(c(r1, r2))
  expect_equal(s$date, as.Date(c("2025-01-15", "2026-11-17")))
})

test_that("une scene apres la derniere date de grille change la valeur interpolee (comme IOTA2)", {
  d0 <- as.Date("2026-01-01")
  v <- function(dobs, val) {
    .reconfort_natif_gapfill_r(matrix(val, 1), matrix(TRUE, 1, length(val)), d0 + dobs, d0 + 10,
                               "aucune")
  }
  expect_equal(as.vector(v(0, 100)), 100)
  expect_equal(as.vector(v(c(0, 20), c(100, 300))), 200)
})

test_that("marge du bicubique : un bloc d'une ligne = le bloc entier, bandes aleatoires, 10 m et 20 m", {
  set.seed(7)
  for (res in c(10, 20)) {
    racine <- withr::local_tempdir()
    nr <- 12; nc <- 16
    bd <- lapply(1:6, function(i) round(stats::runif(nr * nc, 300, 4000)))
    names(bd) <- c("B4", "B5", "B6", "B8A", "B11", "B12")
    sc <- nc_scene(racine, "20250101", bd, nr = nr, nc = nc, res_bandes = res)
    src <- terra::rast(.reconfort_natif_fichier_bande(sc, "B4"))
    gab <- nc_raster(rep(0, nr * nc), nr, nc)
    ex <- as.vector(terra::ext(gab))
    entier <- .reconfort_natif_lire_cubique(src, gab)
    lignes <- unlist(lapply(seq_len(nr), function(i) {
      bl <- terra::rast(xmin = ex[1], xmax = ex[2], ymin = ex[4] - i * 10, ymax = ex[4] - (i - 1) * 10,
                        nrows = 1, ncols = nc, crs = terra::crs(gab))
      .reconfort_natif_lire_cubique(src, bl)
    }))
    expect_equal(lignes, entier)
  }
})

test_that("carte native : blocs d'une ligne = un seul bloc avec bandes aleatoires a 20 m", {
  set.seed(11)
  racine <- withr::local_tempdir()
  nr <- 6; nc <- 8
  for (j in c("20250101", "20250201", "20250301")) {
    bd <- lapply(1:6, function(i) round(stats::runif((nr / 2) * (nc / 2), 300, 4000)))
    names(bd) <- c("B4", "B5", "B6", "B8A", "B11", "B12")
    nc_scene(racine, j, bd, res_bandes = 20)
  }
  scenes <- .reconfort_natif_scenes(racine)
  testthat::local_mocked_bindings(
    .reconfort_dates_grille = function(...) as.Date(c("2025-01-15", "2025-02-15")))
  grille <- .reconfort_natif_fichier_bande(scenes$dossier[1L], "B2")
  m4 <- nc_modele(); m4$n_vars <- 4L
  r1 <- .reconfort_carte_natif(scenes, m4, grille, NULL, 2025L, "v3", withr::local_tempdir(),
                               px_bloc = 8L, erosion_px = 0L, quiet = TRUE)
  r2 <- .reconfort_carte_natif(scenes, m4, grille, NULL, 2025L, "v3", withr::local_tempdir(),
                               erosion_px = 0L, quiet = TRUE)
  for (k in names(r1)[-1L]) {
    expect_equal(terra::values(terra::rast(r1[[k]])), terra::values(terra::rast(r2[[k]])))
  }
  expect_gt(length(unique(as.vector(terra::values(terra::rast(r1$probability))))), 2L)
})

test_that("sorties : types et NoData d'IOTA2 (Byte, Byte, Int16 x3 ; NoData 0)", {
  racine <- withr::local_tempdir()
  bd <- list(B4 = 800, B5 = 900, B6 = 1000, B8A = 3000, B11 = 1500, B12 = 700)
  nc_scene(racine, "20250101", bd); nc_scene(racine, "20250201", bd)
  scenes <- .reconfort_natif_scenes(racine)
  testthat::local_mocked_bindings(
    .reconfort_dates_grille = function(...) as.Date(c("2025-01-15", "2025-02-15")))
  m4 <- nc_modele(); m4$n_vars <- 4L
  r <- .reconfort_carte_natif(scenes, m4, .reconfort_natif_fichier_bande(scenes$dossier[1L], "B2"),
                              NULL, 2025L, "v3", withr::local_tempdir(), erosion_px = 0L,
                              quiet = TRUE)
  types <- c(classif = "INT1U", classif_masked = "INT1U", probability = "INT2S",
             probability_masked = "INT2S", continuous_score = "INT2S")
  for (k in names(types)) {
    x <- terra::rast(r[[k]])
    expect_identical(unname(terra::datatype(x))[1L], unname(types[[k]]))
    expect_true(any(grepl("NoData Value=0", terra::describe(r[[k]]), fixed = TRUE)))
  }
})

test_that("taille de bloc : suit le nombre de dates et tient le budget memoire", {
  px_263 <- .reconfort_natif_px_bloc(263L, 67L, 1500)
  px_30 <- .reconfort_natif_px_bloc(30L, 67L, 1500)
  expect_lt(px_263, px_30)
  expect_lt(px_263 * (263 * 52), 1500e6)
  expect_gt(px_263, 1000L)
})

# Mocks communs des tests de bout en bout du pipeline natif : ingestion qui fabrique de
# vraies scenes synthetiques, modele a 4 variables, grille de 2 dates.
nc_mocks_pipeline <- function(env, tuiles, x0 = c(840000, 840040)) {
  m4 <- nc_modele(); m4$n_vars <- 4L   # avant le mock : nc_modele() appelle le lecteur
  withr::local_options(nemeton.reconfort_natif_erosion_px = 0L, .local_envir = env)
  testthat::local_mocked_bindings(
    .ensure_reconfort_python = function(...) stop("conda ne doit pas servir"),
    .reconfort_run_py = function(...) stop("IOTA2 ne doit pas tourner"),
    ensure_reconfort_model = function(...) { p <- tempfile(); writeLines("model", p); p },
    ensure_reconfort_oso_mask = function(...) {
      p <- tempfile(fileext = ".tif")
      terra::writeRaster(nc_raster(rep(1, 6 * 20), nr = 6, nc = 20), p, datatype = "INT1U")
      p
    },
    reconfort_ingest_s2 = function(tiles = NULL, s2_root, ...) {
      bd <- list(B4 = 800, B5 = 900, B6 = 1000, B8A = 3000, B11 = 1500, B12 = 700)
      ex <- file.path(s2_root, "extracted", tiles)
      for (i in seq_along(tiles)) {
        dir.create(ex[i], recursive = TRUE, showWarnings = FALSE)
        for (j in c("20250101", "20250201")) {
          nc_scene(ex[i], j, bd, tuile = tiles[i], x0 = x0[i])
        }
      }
      list(tiles = tiles, s2_root = s2_root, extracted = ex)
    },
    reconfort_sharkrf_lire = function(...) m4,
    .reconfort_dates_grille = function(...) as.Date(c("2025-01-15", "2025-02-15")),
    .reconfort_stac_sonde_une = function(...) list(statut = 200L, cause = NA_character_),
    .reconfort_fenetre_cles_presentes = function() TRUE,
    .reconfort_fenetre_verifier_acces = function(...) invisible(TRUE),
    .env = env)
}

test_that("natif : deux tuiles qui se chevauchent, carte assemblee, tuiles listees dans run_meta.json", {
  skip_if_terra_write_broken()
  skip_if_not_installed("RSQLite")
  con <- DBI::dbConnect(RSQLite::SQLite(), ":memory:")
  withr::defer(DBI::dbDisconnect(con))
  nc_mocks_pipeline(environment(), c("T31TFN", "T31TGN"))
  res <- suppressWarnings(run_reconfort_dieback(
    con = con, zone_id = 7L, cache_dir = withr::local_tempdir(), s2_year = 2025L,
    tiles = c("T31TFN", "T31TGN"), quiet = TRUE, moteur = "natif"))
  meta <- jsonlite::fromJSON(res$meta)
  expect_equal(meta$tiles, c("T31TFN", "T31TGN"))
  expect_identical(meta$moteur, "natif")
  r <- terra::rast(res$rasters$classif)
  # deux tuiles de 8 colonnes decalees de 4 : 12 colonnes, 6 lignes, 10 m
  expect_equal(c(terra::ncol(r), terra::nrow(r)), c(12L, 6L))
  expect_equal(terra::res(r), c(10, 10))
  expect_setequal(basename(unlist(res$rasters[c("classif", "classif_masked", "probability",
                                                 "probability_masked", "continuous_score")])),
                  c("Classif_Seed_0.tif", "Final_Classif_masked_2025.tif",
                    "ProbabilityMap_seed_0.tif", "Final_Proba_map_masked2025.tif",
                    "Final_continuous_score_masked2025.tif"))
})

test_that("assemblage : le dernier non nul gagne sur le recouvrement, un 0 n'ecrase pas", {
  mk <- function(v, x0, f) {
    r <- terra::rast(nrows = 2, ncols = 4, xmin = x0, xmax = x0 + 40, ymin = 0, ymax = 20,
                     crs = "EPSG:2154")
    terra::values(r) <- v
    terra::writeRaster(r, f, datatype = "INT1U", NAflag = 0)
    f
  }
  d <- withr::local_tempdir()
  a <- list(); b <- list()
  for (k in .RECONFORT_NATIF_SORTIES) {
    dir.create(file.path(d, "a"), showWarnings = FALSE); dir.create(file.path(d, "b"), showWarnings = FALSE)
    a[[k]] <- mk(c(1, 1, 1, 1, 2, 2, 2, 2), 0, file.path(d, "a", paste0(k, ".tif")))
    b[[k]] <- mk(c(3, 3, 0, 3, 3, 0, 3, 3), 20, file.path(d, "b", paste0(k, ".tif")))
  }
  out <- .reconfort_natif_assembler(list(a, b), file.path(d, "out"))
  m <- terra::rast(out$classif)
  expect_equal(c(terra::ncol(m), terra::nrow(m)), c(6L, 2L))
  v <- matrix(terra::values(m, mat = FALSE), 2, 6, byrow = TRUE)
  # tuile A colonnes 1-4, tuile B colonnes 3-6 ; recouvrement = colonnes 3 et 4
  expect_equal(v[1, ], c(1, 1, 3, 3, NA, 3))
  expect_equal(v[2, ], c(2, 2, 3, 2, 3, 3))   # le 0 de B (col. 4) laisse le 2 de A
})

test_that("diagnostic pixel natif : bundle ecrit, relu par le lecteur existant, memes champs qu'IOTA2", {
  skip_if_terra_write_broken()
  skip_if_not_installed("RSQLite")
  con <- DBI::dbConnect(RSQLite::SQLite(), ":memory:")
  withr::defer(DBI::dbDisconnect(con))
  cache <- withr::local_tempdir()
  nc_mocks_pipeline(environment(), "T31TFN")
  res <- suppressWarnings(run_reconfort_dieback(
    con = con, zone_id = 7L, cache_dir = cache, s2_year = 2025L,
    tiles = "T31TFN", quiet = TRUE, moteur = "natif"))
  meta <- jsonlite::fromJSON(res$meta)
  expect_false(is.na(meta$features_bundle))
  expect_true(all(file.exists(file.path(meta$features_bundle,
                                        c("crswir_stack.tif", "crre_stack.tif", "run_meta.json")))))
  # meme bundle que la voie IOTA2 (meme enumeration et meme ecriture) sur les memes scenes
  ref <- withr::local_tempdir()
  sc <- .enumerate_reconfort_s2_scenes(file.path(res$workdir, "s2_download", "extracted"))
  .write_reconfort_features_bundle(ref, .build_reconfort_feature_stacks(sc),
                                   run_meta = list(zone_id = 7L))
  mn <- jsonlite::read_json(file.path(meta$features_bundle, "run_meta.json"))
  mi <- jsonlite::read_json(file.path(ref, "run_meta.json"))
  expect_true(all(names(mi) %in% names(mn)))
  expect_equal(mn$n_dates, mi$n_dates)
  for (f in c("crswir_stack.tif", "crre_stack.tif")) {
    expect_equal(terra::nlyr(terra::rast(file.path(meta$features_bundle, f))),
                 terra::nlyr(terra::rast(file.path(ref, f))))
  }
  # lecteur de l'application : meme appel que nemetonshiny
  df <- read_reconfort_pixel_series(con, 7L, xy = c(840035, 6689975), crs = 2154,
                                    cache_dir = cache)
  expect_s3_class(df, "data.frame")
  expect_equal(nrow(df), 2L)
  expect_named(df, c("obs_date", "crswir_obs", "crre_obs"))
  expect_identical(attr(df, "v_model"), "v3")
})

test_that("empreinte erodee de 4 pixels comme IOTA2 : cadre a 0 (haut/gauche 3, bas/droite 4), fenetre coherente", {
  racine <- withr::local_tempdir()
  bd <- list(B4 = 800, B5 = 900, B6 = 1000, B8A = 3000, B11 = 1500, B12 = 700)
  nr <- 14; nc <- 20
  nc_scene(racine, "20250101", bd, nr = nr, nc = nc)
  nc_scene(racine, "20250201", bd, nr = nr, nc = nc)
  scenes <- .reconfort_natif_scenes(racine)
  testthat::local_mocked_bindings(
    .reconfort_dates_grille = function(...) as.Date(c("2025-01-15", "2025-02-15")))
  m4 <- nc_modele(); m4$n_vars <- 4L
  grille <- .reconfort_natif_fichier_bande(scenes$dossier[1L], "B2")
  r <- .reconfort_carte_natif(scenes, m4, grille, NULL, 2025L, "v3", withr::local_tempdir(),
                              quiet = TRUE)
  v <- matrix(terra::values(terra::rast(r$classif), mat = FALSE), nr, nc, byrow = TRUE)
  v[is.na(v)] <- 0
  garde <- v != 0
  # lignes et colonnes e..n-e (1-base) gardees : 4..10 et 4..16
  expect_equal(which(rowSums(garde) > 0), 4:10)
  expect_equal(which(colSums(garde) > 0), 4:16)
  expect_equal(sum(garde), 7 * 13)
  # fenetre (lignes 1-8, colonnes 1-10) avec l'empreinte de la grille entiere : memes valeurs
  g <- terra::rast(grille)
  fen <- terra::crop(g, terra::ext(terra::xmin(g), terra::xmin(g) + 100,
                                   terra::ymax(g) - 80, terra::ymax(g)))
  rw <- .reconfort_carte_natif(scenes, m4, fen, NULL, 2025L, "v3", withr::local_tempdir(),
                               empreinte = g, quiet = TRUE)
  w <- matrix(terra::values(terra::rast(rw$classif), mat = FALSE), 8, 10, byrow = TRUE)
  w[is.na(w)] <- 0
  expect_equal(w, v[1:8, 1:10])
})

# --- mission 148 : assemblage fidele, carte brute, masque OSO --------------------------

# Tuile synthetique a `nb` bandes (6 lignes x 4 colonnes), NoData 0.
nc_tuile_bandes <- function(dossier, nom, v, x0, nb = 1L, crs = "EPSG:2154", y0 = 6690000) {
  dir.create(dossier, showWarnings = FALSE, recursive = TRUE)
  out <- list(final_dir = dossier)
  for (k in .RECONFORT_NATIF_SORTIES) {
    r <- terra::rast(nrows = 6, ncols = 4, nlyrs = nb, xmin = x0, xmax = x0 + 40,
                     ymin = y0 - 60, ymax = y0, crs = crs)
    for (b in seq_len(nb)) terra::values(r[[b]]) <- v[[b]]
    f <- file.path(dossier, paste0(nom, "_", k, ".tif"))
    terra::writeRaster(r, f, datatype = if (k %in% c("classif", "classif_masked")) "INT1U" else "INT2S",
                       NAflag = 0, overwrite = TRUE)
    out[[k]] <- f
  }
  out
}

test_that("assemblage : pixel entier (une bande non nulle remplace tout le pixel), comme gdalwarp", {
  skip_if_terra_write_broken()
  d <- withr::local_tempdir()
  # A : 3 bandes a 1. B recouvre les colonnes 3-4 de A (decalage de 2 colonnes) ;
  # pixel (ligne 1, col 1) de B = (0,5,0) ; pixel (ligne 2, col 1) de B = (0,0,0) ; reste 7.
  b1 <- rep(7, 24); b2 <- rep(7, 24); b3 <- rep(7, 24)
  b1[1] <- 0; b2[1] <- 5; b3[1] <- 0
  b1[5] <- 0; b2[5] <- 0; b3[5] <- 0
  A <- nc_tuile_bandes(file.path(d, "A"), "t", list(rep(1, 24), rep(1, 24), rep(1, 24)), 840000, nb = 3L)
  B <- nc_tuile_bandes(file.path(d, "B"), "t", list(b1, b2, b3), 840020, nb = 3L)
  out <- .reconfort_natif_assembler(list(A = A, B = B), file.path(d, "out"))
  v <- terra::values(terra::rast(out$probability))
  v[is.na(v)] <- 0
  # sortie de 6 colonnes : colonne 3 = colonne 1 de B
  expect_equal(as.numeric(v[3, ]), c(0, 5, 0))          # pas (1,5,1) : pixel entier
  expect_equal(as.numeric(v[3 + 6, ]), c(1, 1, 1))      # pixel vide de B : A reste
  # gdalwarp d'IOTA2 (3.9.3) s'il existe : comparaison exacte ; sinon celui du systeme,
  # (3.11 remplace le zero d'un pixel valide par -1, pas le 3.9.3 d'IOTA2) : on
  # compare alors la structure (pixel entier, vide) en ramenant -1 a 0 des deux cotes.
  gw_iota2 <- path.expand("~/miniforge3/envs/nemeton-reconfort/bin/gdalwarp")
  exact <- file.exists(gw_iota2)
  gw <- if (exact) gw_iota2 else Sys.which("gdalwarp")
  skip_if(!nzchar(gw), "gdalwarp absent")
  ref <- file.path(d, "ref.tif")
  st <- system2(gw, c("-q", "-srcnodata", "0", "-tr", "10", "10", "-r", "near",
                              shQuote(A$probability), shQuote(B$probability), shQuote(ref)),
                stdout = FALSE, stderr = FALSE)
  skip_if(st != 0L, "gdalwarp en echec")
  g <- terra::values(terra::rast(ref)); g[is.na(g)] <- 0
  if (!exact) { g[g == -1] <- 0; v[v == -1] <- 0 }
  expect_equal(unname(as.matrix(g)), unname(as.matrix(v)))
})

test_that("assemblage : independant de l'ordre de l'appelant (tri par nom de tuile)", {
  skip_if_terra_write_broken()
  d <- withr::local_tempdir()
  A <- nc_tuile_bandes(file.path(d, "A"), "t", list(rep(1, 24)), 840000)
  B <- nc_tuile_bandes(file.path(d, "B"), "t", list(rep(3, 24)), 840020)
  o1 <- .reconfort_natif_assembler(list(T31TFN = A, T31TGN = B), file.path(d, "o1"))
  o2 <- .reconfort_natif_assembler(list(T31TGN = B, T31TFN = A), file.path(d, "o2"))
  expect_equal(terra::values(terra::rast(o1$classif)), terra::values(terra::rast(o2$classif)))
  # la derniere par nom (T31TGN = B) gagne sur le recouvrement
  expect_equal(unname(terra::values(terra::rast(o1$classif))[3, 1]), 3)
})

test_that("assemblage : tuiles de projections differentes reprojetees sur la premiere", {
  skip_if_terra_write_broken()
  d <- withr::local_tempdir()
  A <- nc_tuile_bandes(file.path(d, "A"), "t", list(rep(1, 24)), 840000)
  eb <- terra::project(terra::as.polygons(terra::ext(terra::rast(A$classif)), crs = "EPSG:2154"),
                       "EPSG:32631")
  e <- as.vector(terra::ext(eb))
  B <- list(final_dir = file.path(d, "B")); dir.create(B$final_dir)
  for (k in .RECONFORT_NATIF_SORTIES) {
    r <- terra::rast(xmin = e[[1]] + 20, xmax = e[[1]] + 60, ymin = e[[3]], ymax = e[[3]] + 60,
                     resolution = 10, crs = "EPSG:32631")
    terra::values(r) <- 3
    B[[k]] <- file.path(B$final_dir, paste0("t_", k, ".tif"))
    terra::writeRaster(r, B[[k]], datatype = "INT2S", NAflag = 0)
  }
  out <- .reconfort_natif_assembler(list(A = A, B = B), file.path(d, "out"))
  r <- terra::rast(out$classif)
  expect_true(terra::same.crs(r, terra::rast(A$classif)))
  expect_true(any(terra::values(r) == 3, na.rm = TRUE))
  expect_true(any(terra::values(r) == 1, na.rm = TRUE))
})

test_that("masque OSO : brut non nul hors masque, masques a 0, identique a l'etape Python d'IOTA2", {
  skip_if_terra_write_broken()
  d <- withr::local_tempdir()
  T1 <- nc_tuile_bandes(file.path(d, "T"), "t", list(rep(2, 24), rep(3, 24), rep(4, 24)),
                        840000, nb = 3L)
  msk <- file.path(d, "oso.tif")
  terra::writeRaster(nc_raster(rep(c(1, 1, 0, 0), 6), nr = 6, nc = 4), msk, datatype = "INT1U")
  # Reference : l'etape Python d'IOTA2 sur la carte de probabilites brute (si l'env. existe)
  attendu <- NULL
  py <- path.expand("~/miniforge3/envs/nemeton-reconfort/bin/python")
  script <- file.path(getwd(), "..", "..", "inst", "python", "reconfort")
  if (file.exists(py) && file.exists(file.path(script, "mask_and_compress_rasters.py"))) {
    out_py <- file.path(d, "py_proba.tif")
    cmd <- sprintf("import sys; sys.path.insert(0, '%s'); import mask_and_compress_rasters as m; m.mask_rasters('%s', '%s', '%s', 'int16')",
                   normalizePath(script), T1$probability_masked, msk, out_py)
    st <- suppressWarnings(system2(py, c("-I", "-c", shQuote(cmd)), stdout = FALSE, stderr = FALSE))
    if (identical(st, 0L) && file.exists(out_py)) {
      attendu <- terra::values(terra::rast(out_py)); attendu[is.na(attendu)] <- 0
    }
  }
  r <- .reconfort_natif_appliquer_masque(T1, msk)
  cl <- terra::values(terra::rast(r$classif_masked))[, 1]
  col <- rep(1:4, 6)
  expect_true(all(cl[col > 2] %in% c(0, NA)))      # hors masque : 0
  expect_true(all(cl[col <= 2] == 2))              # dans le masque : garde
  # la carte brute n'est pas touchee : non nulle hors masque
  expect_true(all(terra::values(terra::rast(r$classif))[, 1] == 2))
  expect_true(all(terra::values(terra::rast(r$probability))[, 3] == 4))
  if (!is.null(attendu)) {
    obtenu <- terra::values(terra::rast(r$probability_masked)); obtenu[is.na(obtenu)] <- 0
    expect_equal(unname(as.matrix(obtenu)), unname(as.matrix(attendu)))
  }
})

test_that("natif de bout en bout : carte brute classee hors masque OSO, sorties masquees a 0", {
  skip_if_terra_write_broken()
  skip_if_not_installed("RSQLite")
  con <- DBI::dbConnect(RSQLite::SQLite(), ":memory:")
  withr::defer(DBI::dbDisconnect(con))
  nc_mocks_pipeline(environment(), "T31TFN")
  testthat::local_mocked_bindings(
    ensure_reconfort_oso_mask = function(...) {
      p <- tempfile(fileext = ".tif")
      v <- rep(c(rep(1, 4), rep(0, 16)), 6)       # seules les 4 premieres colonnes dans le masque
      terra::writeRaster(nc_raster(v, nr = 6, nc = 20), p, datatype = "INT1U")
      p
    })
  res <- suppressWarnings(run_reconfort_dieback(
    con = con, zone_id = 7L, cache_dir = withr::local_tempdir(), s2_year = 2025L,
    tiles = "T31TFN", quiet = TRUE, moteur = "natif"))
  brut <- terra::values(terra::rast(res$rasters$classif))[, 1]
  mk <- terra::values(terra::rast(res$rasters$classif_masked))[, 1]
  brut[is.na(brut)] <- 0; mk[is.na(mk)] <- 0
  col <- rep(1:8, 6)
  expect_true(all(brut > 0))                          # toute l'image classee
  expect_true(all(mk[col <= 4] == brut[col <= 4]))    # dans le masque : identique
  expect_true(all(mk[col > 4] == 0))                  # hors masque : 0
})

test_that("natif multi-tuiles : natif_tuiles/ nettoye apres assemblage", {
  skip_if_terra_write_broken()
  skip_if_not_installed("RSQLite")
  con <- DBI::dbConnect(RSQLite::SQLite(), ":memory:")
  withr::defer(DBI::dbDisconnect(con))
  nc_mocks_pipeline(environment(), c("T31TFN", "T31TGN"))
  res <- suppressWarnings(run_reconfort_dieback(
    con = con, zone_id = 7L, cache_dir = withr::local_tempdir(), s2_year = 2025L,
    tiles = c("T31TFN", "T31TGN"), quiet = TRUE, moteur = "natif"))
  expect_false(dir.exists(file.path(res$workdir, "natif_tuiles")))
})
