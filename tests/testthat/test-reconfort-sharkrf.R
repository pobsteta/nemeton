# Lecteur et predicteur SharkRF (mission 095), sur un modele fabrique de 3 arbres
# dont les votes sont ecrits a la main.

# Vrai modele v3 : variable NEMETON_TEST_V3_MODELE (setup-hermetique.R impose un
# cache temporaire, le cache global n'est donc jamais vu par les tests) ; les
# tests qui en ont besoin sautent quand elle est absente.
chemin_v3_test <- function() Sys.getenv("NEMETON_TEST_V3_MODELE", unset = "/inexistant")

# Trois arbres, deux variables, trois classes (1, 2, 3 ; feuilles 0-based) :
#   A : x0 <= 0.5 -> classe 0, sinon classe 2
#   B : x1 <= 0.5 -> classe 1, sinon classe 2
#   C : x0 <= 0.3 -> classe 0, sinon classe 1
ecrire_modele_synth <- function(path = tempfile(fileext = ".txt")) {
  arbre <- function(k, attr, seuil, classes) {
    c(sprintf("%d 3 0 0 0 %d %s 1 2 0 0 0 0 0 0 0 1", k, attr, seuil),
      sprintf("%d 2 0 %d %d 2", k, classes[1], classes[2]),
      sprintf("%d 1 0 3 3", k))
  }
  writeLines(c("#RFClassifier with_dictionary", "3 1 2 3 ",
               "22 serialization::archive 18 0 0 3 0 0 1 0",
               arbre(0, 0, "5.0e-01", c(0, 2)),
               arbre(1, 1, "5.0e-01", c(1, 2)),
               arbre(2, 0, "3.0e-01", c(0, 1))), path)
  path
}

test_that("lecteur SharkRF : structure du modele fabrique", {
  m <- reconfort_sharkrf_lire(ecrire_modele_synth())
  expect_s3_class(m, "reconfort_sharkrf")
  expect_equal(m$n_arbres, 3L)
  expect_equal(m$n_vars, 2L)
  expect_equal(m$classes, 1:3)
  expect_equal(length(m$attr), 9L)
  expect_equal(m$racines, c(1L, 4L, 7L))
})

test_that("predicteur SharkRF : votes ecrits a la main", {
  m <- reconfort_sharkrf_lire(ecrire_modele_synth())
  x <- rbind(c(0.2, 0.9), c(0.9, 0.1), c(0.4, 0.4), c(NA, 0.1))
  attendu <- rbind(c(2L, 0L, 1L), c(0L, 2L, 1L), c(1L, 2L, 0L), c(-1L, -1L, -1L))
  expect_identical(reconfort_sharkrf_predire(m, x), attendu)
  # blocs plus petits que le jeu de lignes : meme resultat
  expect_identical(reconfort_sharkrf_predire(m, x, bloc = 1L), attendu)
  # les votes de chaque ligne predictible somment au nombre d'arbres
  expect_true(all(rowSums(attendu[1:3, ]) == m$n_arbres))
})

test_that("predicteur SharkRF : colonnes manquantes refusees", {
  m <- reconfort_sharkrf_lire(ecrire_modele_synth())
  expect_error(reconfort_sharkrf_predire(m, matrix(0.1, 2, 1)))
})

test_that("lecteur SharkRF : un fichier qui n'est pas un modele donne une erreur de classe", {
  f <- tempfile(); writeLines(c("pas un modele", "x", "y"), f)
  expect_error(reconfort_sharkrf_lire(f), class = "nemeton_sharkrf_format")
  g <- tempfile(); writeLines(readLines(ecrire_modele_synth())[1:5], g)
  expect_error(reconfort_sharkrf_lire(g), class = "nemeton_sharkrf_format")
})

test_that("lecteur SharkRF : cache memoire et cache disque", {
  f <- ecrire_modele_synth()
  d <- withr::local_tempdir()
  m1 <- reconfort_sharkrf_lire(f, cache_dir = d)
  expect_length(list.files(d, pattern = "^sharkrf_v3_.*\\.rds$"), 1L)
  expect_identical(reconfort_sharkrf_lire(f), m1)
  # relecture depuis le disque apres vidage de la memoire
  rm(list = ls(.reconfort_sharkrf_cache), envir = .reconfort_sharkrf_cache)
  m2 <- reconfort_sharkrf_lire(f, cache_dir = d)
  expect_equal(m2$attr, m1$attr)
  expect_false(all(m2$attr == -1L))
})

test_that("le vrai modele v3, s'il est en cache, a 1000 arbres et 134 variables", {
  p <- chemin_v3_test()
  skip_if_not(file.exists(p), "NEMETON_TEST_V3_MODELE absent")
  skip_on_cran()
  m <- reconfort_sharkrf_lire(p, cache_dir = withr::local_tempdir())
  expect_equal(m$n_arbres, 1000L)
  expect_equal(m$n_vars, 134L)
  v <- reconfort_sharkrf_predire(m, matrix(0.8, 1, 134))
  expect_equal(sum(v), 1000L)
})

# Modeles fabriques alteres : toujours l'erreur de classe `nemeton_sharkrf_format`.
modele_altere <- function(ligne1 = "0 3 0 0 0 0 5.0e-01 1 2 0 0 0 0 0 0 0 1",
                          classes = "0 2 0 0 2 2", n_cl = "3 1 2 3 ", fin = TRUE) {
  f <- tempfile(fileext = ".txt")
  l <- c("#RFClassifier with_dictionary", n_cl,
         "22 serialization::archive 18 0 0 1 0 0 1 0",
         ligne1, classes, if (fin) "0 1 0 3 3")
  writeLines(l, f)
  f
}

test_that("lecteur SharkRF : un modele alteré est refuse, sans boucle infinie", {
  # sain : controle
  expect_s3_class(reconfort_sharkrf_lire(modele_altere()), "reconfort_sharkrf")
  # fils gauche = le noeud lui-meme (cycle)
  expect_error(reconfort_sharkrf_lire(modele_altere(
    "0 3 0 0 0 0 5.0e-01 0 2 0 0 0 0 0 0 0 1")), class = "nemeton_sharkrf_format")
  # fils droit avant son pere
  expect_error(reconfort_sharkrf_lire(modele_altere(
    "0 3 0 0 0 0 5.0e-01 1 0 0 0 0 0 0 0 0 1")), class = "nemeton_sharkrf_format")
  # fils hors de l'arbre
  expect_error(reconfort_sharkrf_lire(modele_altere(
    "0 3 0 0 0 0 5.0e-01 1 7 0 0 0 0 0 0 0 1")), class = "nemeton_sharkrf_format")
})

test_that("lecteur SharkRF : fichiers tronques ou mal formes", {
  # jeton non numerique
  expect_error(reconfort_sharkrf_lire(modele_altere(
    "0 3 0 0 0 0 5.0e-01 1 2 0 0 0 0 0 0 0 x")), class = "nemeton_sharkrf_format")
  # ligne de classes absente (fin de fichier apres la 1re ligne de l'arbre)
  f <- modele_altere(); writeLines(readLines(f)[1:4], f)
  expect_error(reconfort_sharkrf_lire(f), class = "nemeton_sharkrf_format")
  # ligne de classes trop courte
  expect_error(reconfort_sharkrf_lire(modele_altere(classes = "0 2 0 0")),
               class = "nemeton_sharkrf_format")
  # arbre plus court que son N annonce
  expect_error(reconfort_sharkrf_lire(modele_altere("0 9 0 0 0 0 5.0e-01 1 2")),
               class = "nemeton_sharkrf_format")
})

test_that("lecteur SharkRF : classe de feuille hors de 0..K-1", {
  expect_error(reconfort_sharkrf_lire(modele_altere(classes = "0 2 0 0 3 2")),
               class = "nemeton_sharkrf_format")
  expect_error(reconfort_sharkrf_lire(modele_altere(classes = "0 2 0 -1 2 2")),
               class = "nemeton_sharkrf_format")
})

test_that("le v3 reel verifie la regle fils > pere (modele en cache seulement)", {
  p <- chemin_v3_test()
  skip_if_not(file.exists(p), "NEMETON_TEST_V3_MODELE absent")
  m <- reconfort_sharkrf_lire(p, cache_dir = withr::local_tempdir())
  i <- which(m$attr >= 0)
  expect_true(all(m$gauche[i] > i & m$droite[i] > i))
})

test_that("lecteur SharkRF : les classes commencent au 4e jeton (pas de decalage)", {
  # ligne de classes : numero, L, 0, classes, nombre de variables. Avec l'ancien
  # code (3e jeton), la feuille 1 recevait le 0 de tete au lieu de sa classe.
  m <- reconfort_sharkrf_lire(modele_altere(classes = "0 2 0 1 2 134"))
  expect_equal(sort(m$gauche[m$attr == -1L]), c(1L, 2L))
})

test_that("le vrai v3 : les feuilles du 1er arbre portent les classes de la ligne du fichier", {
  p <- chemin_v3_test()
  skip_if_not(file.exists(p), "NEMETON_TEST_V3_MODELE absent")
  skip_on_cran()
  m <- reconfort_sharkrf_lire(p, cache_dir = withr::local_tempdir())
  # 1er arbre : ligne de classes = 5e ligne du fichier (3 lignes d'en-tete + noeuds)
  jet <- scan(text = readLines(p, n = 5L)[5L], what = integer(), quiet = TRUE)
  nl <- jet[[2L]]
  attendu <- jet[4:(3L + nl)]
  fin <- m$racines[[2L]] - 1L
  feuilles <- m$gauche[seq_len(fin)][m$attr[seq_len(fin)] == -1L]
  expect_equal(length(feuilles), nl)
  expect_true(all(feuilles %in% 0:2))
  # memes effectifs par classe que la ligne du fichier (decalage detecte)
  expect_equal(as.vector(table(factor(feuilles, 0:2))), as.vector(table(factor(attendu, 0:2))))
})

test_that("predicteur (Rust si compile, sinon R) = otbcli_ImageClassifier sur une petite pile (v3 et OTB requis)", {
  p <- chemin_v3_test()
  skip_if_not(file.exists(p), "NEMETON_TEST_V3_MODELE absent")
  skip_if(Sys.which("otbcli_ImageClassifier") == "", "OTB absent")
  skip_on_cran()
  set.seed(1)
  r <- terra::rast(nrows = 6, ncols = 6, nlyrs = 134, xmin = 0, xmax = 6, ymin = 0, ymax = 6,
                   crs = "EPSG:2154")
  terra::values(r) <- matrix(stats::runif(36 * 134, 0.2, 1.5), 36, 134)
  f_in <- withr::local_tempfile(fileext = ".tif")
  f_out <- withr::local_tempfile(fileext = ".tif")
  terra::writeRaster(r, f_in, datatype = "FLT4S")
  st <- system2("otbcli_ImageClassifier", c("-in", f_in, "-model", p, "-out", f_out),
                stdout = FALSE, stderr = FALSE)
  skip_if(st != 0L, "OTB n'a pas pu lire le modele")
  m <- reconfort_sharkrf_lire(p, cache_dir = withr::local_tempdir())
  v <- reconfort_sharkrf_predire(m, terra::values(r))
  expect_equal(as.vector(terra::values(terra::rast(f_out))[, 1L]),
               as.numeric(max.col(v, "first")))
})

test_that("lecteur SharkRF : un ancien cache sharkrf_v2_*.rds (mal lu) est ignore", {
  f <- ecrire_modele_synth()
  d <- withr::local_tempdir()
  m1 <- reconfort_sharkrf_lire(f, cache_dir = d)
  rds <- list.files(d, pattern = "^sharkrf_v3_.*\\.rds$", full.names = TRUE)
  expect_length(rds, 1L)
  # faux ancien cache : meme empreinte, prefixe v2, contenu absurde
  faux <- sub("sharkrf_v3_", "sharkrf_v2_", rds, fixed = TRUE)
  alteree <- m1
  alteree$attr[] <- -1L   # objet de la bonne classe, mais faux
  saveRDS(alteree, faux)
  rm(list = ls(.reconfort_sharkrf_cache), envir = .reconfort_sharkrf_cache)
  m2 <- reconfort_sharkrf_lire(f, cache_dir = d)
  expect_s3_class(m2, "reconfort_sharkrf")
  expect_equal(m2$attr, m1$attr)
})

# --- Etape 4 (mission 143) : predicteur Rust = repli R, votes identiques ------

# Petite foret aleatoire : arbres complets de profondeur `prof`, ecrits au
# format SharkRF (meme ecriture que ecrire_modele_synth).
foret_synth <- function(n_arbres = 25L, n_vars = 6L, prof = 5L, seed = 7L) {
  set.seed(seed)
  lignes <- character(0)
  ni <- 2^prof - 1
  nf <- 2^prof
  n <- ni + nf
  for (k in seq_len(n_arbres) - 1L) {
    q <- character(0)
    for (j in seq_len(n) - 1L) {
      if (j < ni) {
        q <- c(q, sprintf("%d %.6e %d %d", sample(0:(n_vars - 1L), 1L),
                          stats::runif(1L, 0.2, 0.8), 2L * j + 1L, 2L * j + 2L))
      } else {
        q <- c(q, sprintf("0 0.0e+00 0 %d", j - ni))
      }
    }
    cls <- sample(0:2, nf, replace = TRUE)
    lignes <- c(lignes,
      sprintf("%d %d 0 0 0 %s", k, n, paste(q, collapse = " ")),
      sprintf("%d %d 0 %s %d", k, nf, paste(cls, collapse = " "), n_vars),
      sprintf("%d 1 0 3 3", k))
  }
  f <- tempfile(fileext = ".txt")
  writeLines(c("#RFClassifier with_dictionary", "3 1 2 3 ",
               sprintf("22 serialization::archive 18 0 0 %d 0 0 1 0", n_arbres),
               lignes), f)
  f
}

test_that("predicteur Rust = repli R : votes identiques (foret fabriquee)", {
  skip_if_not(nemeton_rust_disponible(), "noyau Rust non compile")
  skip_if(is.null(.rust_routine("rust_sharkrf_votes")), "routine absente")
  m <- reconfort_sharkrf_lire(foret_synth())
  expect_equal(m$n_arbres, 25L)
  set.seed(3)
  x <- matrix(stats::runif(500 * 6, 0, 1), 500, 6)
  # valeurs exactement sur un seuil : la regle <= doit etre la meme
  s0 <- m$seuil[m$attr == 0L][1:5]
  x[1:5, 1] <- s0
  r <- reconfort_sharkrf_predire(m, x)
  withr::local_options(nemeton.rust = FALSE)
  v <- reconfort_sharkrf_predire(m, x)
  expect_identical(r, v)
  expect_true(all(rowSums(r) == 25L))
  expect_identical(max.col(r, "first"), max.col(v, "first"))
})

test_that("predicteur Rust : NA et entrees invalides", {
  skip_if_not(nemeton_rust_disponible(), "noyau Rust non compile")
  m <- reconfort_sharkrf_lire(foret_synth(n_arbres = 3L))
  x <- matrix(0.5, 3, 6)
  x[2, 3] <- NA
  r <- reconfort_sharkrf_predire(m, x)
  expect_identical(r[2, ], rep(-1L, 3L))
  expect_equal(sum(r[1, ]), 3L)
  # attribut hors de x : erreur propre, pas de panique
  m2 <- m
  m2$attr[which(m2$attr >= 0L)[1]] <- 50L
  expect_error(.Call(.rust_routine("rust_sharkrf_votes"), m2$attr, m2$seuil,
                     m2$gauche, m2$droite, m2$racines, as.vector(x), 3L, 3L))
})

test_that("simple precision : float32 en entree donne les memes classes (controle)", {
  m <- reconfort_sharkrf_lire(foret_synth(n_arbres = 25L))
  set.seed(5)
  x <- matrix(stats::runif(2000 * 6, 0, 1), 2000, 6)
  x32 <- matrix(readBin(writeBin(as.vector(x), raw(), size = 4L), "numeric",
                        n = length(x), size = 4L), nrow(x))
  v <- reconfort_sharkrf_predire(m, x)
  v32 <- reconfort_sharkrf_predire(m, x32)
  expect_gte(mean(max.col(v, "first") == max.col(v32, "first")), 0.99)
})

test_that("le vrai v3 : predicteur Rust = repli R (v3 requis)", {
  p <- chemin_v3_test()
  skip_if_not(file.exists(p), "NEMETON_TEST_V3_MODELE absent")
  skip_if_not(nemeton_rust_disponible(), "noyau Rust non compile")
  skip_on_cran()
  m <- reconfort_sharkrf_lire(p, cache_dir = withr::local_tempdir())
  set.seed(11)
  x <- matrix(stats::runif(3000 * 134, 0.2, 1.5), 3000, 134)
  r <- reconfort_sharkrf_predire(m, x)
  withr::local_options(nemeton.rust = FALSE)
  expect_identical(r, reconfort_sharkrf_predire(m, x))
  expect_true(all(rowSums(r) == 1000L))
})
