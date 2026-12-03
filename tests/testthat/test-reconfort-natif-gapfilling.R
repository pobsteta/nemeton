# Etape 3 du moteur natif RECONFORT (spec 074) : gap-filling lineaire a la regle
# d'OTB. Series construites a la main ; pas de donnees de reference.

d0 <- as.Date("2026-01-01")
gf <- function(v, ok, dobs, dsortie, conversion = "trunc", f = .reconfort_natif_gapfill_r) {
  f(matrix(v, nrow = 1L), matrix(ok, nrow = 1L), d0 + dobs, d0 + dsortie, conversion)
}

test_that("interpolation lineaire entre deux dates valides, date masquee ignoree", {
  r <- gf(c(100, 999, 300), c(TRUE, FALSE, TRUE), c(10, 20, 40), c(10, 20, 30, 40))
  expect_equal(as.vector(r), c(100, 166, 233, 300))
})

test_that("bord avant la premiere valeur : la valeur suivante", {
  r <- gf(c(100, 300), c(TRUE, TRUE), c(10, 20), c(0, 5))
  expect_equal(as.vector(r), c(100, 100))
})

test_that("bord apres la derniere valeur : la valeur precedente", {
  r <- gf(c(100, 300), c(TRUE, TRUE), c(10, 20), c(25, 90))
  expect_equal(as.vector(r), c(300, 300))
})

test_that("une seule date valide prolongee des deux cotes", {
  r <- gf(c(7, 8, 9), c(FALSE, TRUE, FALSE), c(10, 20, 30), c(0, 20, 99))
  expect_equal(as.vector(r), c(8, 8, 8))
})

test_that("pixel sans aucune date valide : 0 sur toutes les dates de sortie", {
  r <- gf(c(100, 300), c(FALSE, FALSE), c(10, 20), c(0, 15, 30))
  expect_equal(as.vector(r), c(0, 0, 0))
  # et une valeur NA compte comme invalide
  r2 <- gf(c(NA, 300), c(TRUE, TRUE), c(10, 20), c(0, 15))
  expect_equal(as.vector(r2), c(300, 300))
})

test_that("date d'entree egale a une date de sortie : l'entree est rangee avant", {
  # entree valide : la sortie reprend la valeur de l'entree
  r <- gf(c(100, 250, 300), c(TRUE, TRUE, TRUE), c(10, 20, 40), 20)
  expect_equal(as.vector(r), 250)
  # entree masquee : interpolation autour (100 au jour 10, 300 au jour 40)
  r2 <- gf(c(100, 250, 300), c(TRUE, FALSE, TRUE), c(10, 20, 40), 20)
  expect_equal(as.vector(r2), 166)
})

test_that("conversion int16 : troncature vers 0, arrondi, ou aucune", {
  v <- c(100, 101)  # sortie au jour 15 : 100.5 ... ici 1/3 de l'ecart
  args <- list(c(100, 101), c(TRUE, TRUE), c(0, 3), 2)  # 100 + 1 * 2/3 = 100.666...
  expect_equal(as.vector(do.call(gf, c(args, conversion = "trunc"))), 100)
  expect_equal(as.vector(do.call(gf, c(args, conversion = "round"))), 101)
  expect_equal(as.vector(do.call(gf, c(args, conversion = "aucune"))), 100 + 2 / 3)
  # vers 0 pour un negatif
  neg <- gf(c(-100, -101), c(TRUE, TRUE), c(0, 3), 2)
  expect_equal(as.vector(neg), -100)
})

test_that("entrees dans le desordre et deux scenes le meme jour (une vide)", {
  # jour 20 en double : une scene vide (masquee) et une valide
  r <- gf(c(300, 0, 100, 200), c(TRUE, FALSE, TRUE, TRUE), c(40, 20, 10, 20), c(10, 20, 40))
  expect_equal(as.vector(r), c(100, 200, 300))
})

test_that("plusieurs pixels : chacun a sa propre validite", {
  v <- matrix(c(100, 10, 300, 30), 2L, 2L)  # pixel 1 : 100 puis 300 ; pixel 2 : 10 puis 30
  ok <- matrix(c(TRUE, TRUE, TRUE, FALSE), 2L, 2L)
  r <- .reconfort_natif_gapfill_r(v, ok, d0 + c(0, 10), d0 + c(0, 5, 10))
  expect_equal(r[1, ], c(100, 200, 300))
  expect_equal(r[2, ], c(10, 10, 10))
})

test_that("Rust et R rendent exactement les memes valeurs (echantillon synthetique)", {
  skip_if(is.null(.rust_routine("rust_gapfill_lineaire")), "noyau Rust non compile")
  set.seed(93)
  n <- 300L
  J <- 40L
  dobs <- d0 + sort(sample(0:400, J))
  v <- matrix(sample(0:6000, n * J, replace = TRUE), n, J) + 0.0
  ok <- matrix(runif(n * J) > 0.6, n, J)
  ok[1, ] <- FALSE  # un pixel sans date valide
  dout <- d0 + seq(-20, 420, by = 10)
  for (conv in c("trunc", "round", "aucune")) {
    r <- withr::with_options(list(nemeton.rust = FALSE),
                             .reconfort_natif_gapfill(v, ok, dobs, dout, conv))
    rs <- withr::with_options(list(nemeton.rust = TRUE),
                              .reconfort_natif_gapfill(v, ok, dobs, dout, conv))
    expect_identical(rs, r)
  }
})

test_that("caracteristiques natives : 134 colonnes, CRswir puis CRre", {
  dg <- .reconfort_dates_grille(2026L)
  expect_length(dg, 67L)
  dobs <- dg[1] + c(3, 50, 200)
  obs <- lapply(c(B4 = 500, B5 = 800, B6 = 2000, B8A = 4000, B11 = 2500, B12 = 1500),
                function(x) matrix(x, 2L, 3L))
  ok <- matrix(TRUE, 2L, 3L)
  x <- .reconfort_natif_caracteristiques(obs, ok, dobs, dg)
  expect_equal(dim(x), c(2L, 134L))
  expect_equal(colnames(x)[c(1L, 67L, 68L, 134L)], c("CRswir_1", "CRswir_67", "CRre_1", "CRre_67"))
  # pixel entierement masque : bandes a 0, indices 0 / 1 = 0
  x0 <- .reconfort_natif_caracteristiques(obs, matrix(FALSE, 2L, 3L), dobs, dg)
  expect_true(all(x0 == 0))
})

test_that("gap-filling natif : la conversion par defaut est 'aucune' (flottant, comme IOTA2)", {
  d0 <- as.Date("2026-01-01")
  v <- matrix(c(100, 101), 1L)
  ok <- matrix(TRUE, 1L, 2L)
  r <- .reconfort_natif_gapfill(v, ok, d0 + c(0, 3), d0 + 2)
  expect_equal(as.vector(r), 100 + 2 / 3)
  expect_equal(as.vector(.reconfort_natif_gapfill(v, ok, d0 + c(0, 3), d0 + 2, "trunc")), 100)
})
