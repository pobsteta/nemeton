# Mission 110 : cache durable des scenes decoupees sur l'AOI. Aucun reseau :
# la lecture fenetree est remplacee par des GeoTIFF locaux (cf. .fen_decor) et
# un espion compte les appels a la fonction qui lit/telecharge une scene.

.sc_lancer <- function(d, s2, cache, aoi = d$aoi) {
  out <- file.path(s2, "extracted", "T31TCN")
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  .reconfort_ingest_tile_fenetre(
    "T31TCN", "31TCN", aoi, "2023-01-01", "2023-12-31", s2, out, 2154, 0,
    quiet = TRUE, scenes_cache = cache)
  out
}

.sc_espion <- function(env = parent.frame()) {
  orig <- .reconfort_fenetre_ecrire_scene
  n <- new.env(); n$appels <- 0L
  testthat::local_mocked_bindings(
    .reconfort_fenetre_ecrire_scene = function(...) {
      n$appels <- n$appels + 1L
      orig(...)
    }, .env = env)
  n
}

test_that("second lancement, meme AOI : rien n'est lu, meme apres suppression du dossier de travail", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  d <- .fen_decor()
  testthat::local_mocked_bindings(.reconfort_fenetre_lister = function(...) list(d$feature))
  esp <- .sc_espion()
  cache <- file.path(d$root, "cache", "s2_scenes")
  out1 <- .sc_lancer(d, file.path(d$root, "run1"), cache)
  expect_equal(esp$appels, 1L)
  # Une entree par scene, decoupee sur l'AOI (pas la tuile entiere).
  expect_length(list.dirs(file.path(cache, "T31TCN"), recursive = FALSE), 1L)
  tif <- list.files(out1, "FRE_B2\\.tif$", recursive = TRUE, full.names = TRUE)
  expect_lt(terra::ncol(terra::rast(tif)), 200)
  # Le cache ne garde pas non plus une tuile entiere.
  tif_cache <- list.files(file.path(cache, "T31TCN"), "FRE_B2\\.tif$",
                          recursive = TRUE, full.names = TRUE)
  expect_length(tif_cache, 1L)
  expect_lt(terra::ncol(terra::rast(tif_cache)), 200)
  # Le dossier de travail disparait (keep_workdir = FALSE) : le cache reste.
  unlink(file.path(d$root, "run1"), recursive = TRUE)
  out2 <- .sc_lancer(d, file.path(d$root, "run2"), cache)
  expect_equal(esp$appels, 1L)  # aucune nouvelle lecture
  expect_true(dir.exists(file.path(out2, .fen_nom)))
  expect_false(dir.exists(file.path(d$root, "run2", "scratch", "T31TCN")))
})

test_that("une autre AOI ne relit pas le cache", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  d <- .fen_decor()
  testthat::local_mocked_bindings(.reconfort_fenetre_lister = function(...) list(d$feature))
  esp <- .sc_espion()
  cache <- file.path(d$root, "cache", "s2_scenes")
  .sc_lancer(d, file.path(d$root, "run1"), cache)
  autre <- sf::st_buffer(sf::st_centroid(d$aoi), 240)
  .sc_lancer(d, file.path(d$root, "run2"), cache, aoi = autre)
  expect_equal(esp$appels, 2L)
  expect_length(list.dirs(file.path(cache, "T31TCN"), recursive = FALSE), 2L)
})

test_that("scene partielle, tronquee ou corrompue : refaite", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  d <- .fen_decor()
  testthat::local_mocked_bindings(.reconfort_fenetre_lister = function(...) list(d$feature))
  esp <- .sc_espion()
  cache <- file.path(d$root, "cache", "s2_scenes")
  .sc_lancer(d, file.path(d$root, "run1"), cache)
  entree <- list.dirs(file.path(cache, "T31TCN"), recursive = FALSE)
  entree <- list.dirs(entree, recursive = FALSE)[1]
  expect_true(.reconfort_scenes_valide(entree))
  fichiers <- list.files(entree, "\\.tif$", recursive = TRUE, full.names = TRUE)
  # 1) fichier tronque
  writeBin(readBin(fichiers[1], "raw", 100L), fichiers[1])
  expect_false(.reconfort_scenes_valide(entree))
  .sc_lancer(d, file.path(d$root, "run2"), cache)
  expect_equal(esp$appels, 2L)
  expect_true(.reconfort_scenes_valide(entree))
  # 2) meme taille, contenu altere (md5)
  octets <- readBin(fichiers[2], "raw", file.size(fichiers[2]))
  n <- length(octets)
  octets[n] <- as.raw((as.integer(octets[n]) + 1L) %% 256L)
  writeBin(octets, fichiers[2])
  expect_false(.reconfort_scenes_valide(entree))
  .sc_lancer(d, file.path(d$root, "run3"), cache)
  expect_equal(esp$appels, 3L)
  # 3) sans manifeste (ecriture interrompue) : refaite
  unlink(file.path(entree, "MANIFEST.tsv"))
  .sc_lancer(d, file.path(d$root, "run4"), cache)
  expect_equal(esp$appels, 4L)
  expect_true(.reconfort_scenes_valide(entree))
  # 4) fichier manquant
  unlink(fichiers[3])
  expect_false(.reconfort_scenes_valide(entree))
})

test_that("sans cache (NULL) : comportement inchange, rien d'ecrit", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  d <- .fen_decor()
  testthat::local_mocked_bindings(.reconfort_fenetre_lister = function(...) list(d$feature))
  esp <- .sc_espion()
  .sc_lancer(d, file.path(d$root, "run1"), NULL)
  .sc_lancer(d, file.path(d$root, "run2"), NULL)
  expect_equal(esp$appels, 2L)
  expect_false(dir.exists(file.path(d$root, "cache")))
})

test_that("la cle de cache depend de la geometrie de l'AOI, de la fenetre et du CRS", {
  skip_if_not_installed("sf")
  pt <- sf::st_sfc(sf::st_point(c(500000, 6500000)), crs = 2154)
  a <- sf::st_buffer(pt, 100); b <- sf::st_buffer(pt, 101)
  w <- c(xmin = 0, ymin = 0, xmax = 100, ymax = 100)
  k <- .reconfort_scenes_cle(a, w, 2154)
  expect_identical(k, .reconfort_scenes_cle(a, w, 2154))
  expect_false(identical(k, .reconfort_scenes_cle(b, w, 2154)))
  expect_false(identical(k, .reconfort_scenes_cle(a, w + 20, 2154)))
  expect_false(identical(k, .reconfort_scenes_cle(a, w, 32631)))
})

test_that("la cle change avec la version du format du cache", {
  skip_if_not_installed("sf")
  pt <- sf::st_sfc(sf::st_point(c(500000, 6500000)), crs = 2154)
  a <- sf::st_buffer(pt, 100)
  w <- c(xmin = 0, ymin = 0, xmax = 100, ymax = 100)
  k1 <- .reconfort_scenes_cle(a, w, 2154)
  testthat::local_mocked_bindings(.RECONFORT_SCENES_FORMAT = 2L)
  expect_false(identical(k1, .reconfort_scenes_cle(a, w, 2154)))
})

test_that("ranger et restituer : echecs non fatals, rien de laisse a moitie", {
  d <- withr::local_tempdir()
  scene <- file.path(d, "src", "S1"); dir.create(scene, recursive = TRUE)
  writeLines("x", file.path(scene, "a.tif"))
  entree <- file.path(d, "cache", "T", "k", "item")
  expect_true(.reconfort_scenes_ranger(entree, scene))
  expect_true(.reconfort_scenes_valide(entree))
  # restituer : OK, puis entree sans scene = FALSE
  out <- file.path(d, "out"); dir.create(out)
  expect_true(.reconfort_scenes_restituer(entree, out))
  expect_true(file.exists(file.path(out, "S1", "a.tif")))
  vide <- file.path(d, "vide"); dir.create(vide)
  expect_false(.reconfort_scenes_restituer(vide, out))
  # ranger : source inexistante -> FALSE, pas de dossier temporaire restant
  e2 <- file.path(d, "cache", "T", "k", "item2")
  expect_false(suppressWarnings(.reconfort_scenes_ranger(e2, file.path(d, "absent"))))
  expect_false(dir.exists(paste0(e2, ".tmp")))
  expect_false(dir.exists(e2))
  # restituer : copie impossible -> FALSE, preparation nettoyee
  testthat::local_mocked_bindings(file.copy = function(...) FALSE, .package = "base")
  expect_false(.reconfort_scenes_restituer(entree, file.path(d, "out2")))
  expect_false(dir.exists(paste0(entree, ".out")))
  # entree invalide : manifeste illisible
  writeLines("pas un manifeste", file.path(entree, "MANIFEST.tsv"))
  expect_false(.reconfort_scenes_valide(entree))
})
