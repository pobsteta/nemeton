# Calculs de data-raw/etude_poids_icd, sur données simulées aux poids connus.
chemin <- testthat::test_path("..", "..", "data-raw", "etude_poids_icd", "calculs.R")

simuler <- function(beta, n = 1500, k = 5) {
  X <- matrix(rnorm(n * k * length(beta)), n * k,
              dimnames = list(NULL, names(beta)))
  g <- rep(seq_len(n), each = k)
  p <- exp(-drop(X %*% beta))
  cas <- unlist(lapply(split(p, g), function(q) seq_len(k) == sample.int(k, 1, prob = q)),
                use.names = FALSE)
  list(X = X, g = g, cas = cas, coupe = (g - 1) %/% 10)
}

test_that("le calage retrouve des poids connus, jamais negatifs", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  withr::local_seed(375)
  d <- simuler(c(a = 1.2, b = 0.6, c = 0.2, d = 0))
  w <- caler_poids(d$X, d$g, d$cas, d$coupe)
  expect_equal(unname(w), c(0.6, 0.3, 0.1, 0), tolerance = 0.05)
  expect_true(all(w >= 0))
  expect_equal(sum(w), 1)
  # un indice orienté à l'envers reçoit 0, pas un poids négatif
  d$X[, "d"] <- ifelse(d$cas, d$X[, "d"] + 1, d$X[, "d"])
  expect_equal(unname(caler_poids(d$X, d$g, d$cas, d$coupe)["d"]), 0)
})

test_that("la part bien classee vaut 0,5 au hasard, et pese chaque coupe pareil", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  Xc <- matrix(c(-1, -1, -1, 1), dimnames = list(NULL, "a"))
  Xt <- matrix(0, 4, 1, dimnames = list(NULL, "a"))
  expect_equal(part_bien_classee(Xc, Xt, c(1, 1, 1, 2), c(a = 1)), 0.5)
  expect_equal(part_bien_classee(Xt, Xt, c(1, 1, 1, 2), c(a = 1)), 0.5)
})

test_that("appariement : meme carre, hauteur proche, quatre temoins", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  cas <- data.frame(id = c("c1", "c2"), carre = c("A", "B"), h = c(20, 20))
  tem <- data.frame(id = paste0("t", 1:12), carre = rep(c("A", "B"), c(8, 4)),
                    h = c(19, 21, 20, 22, 30, 31, 18, 5, 40, 40, 40, 40))
  p <- apparier_temoins(cas, tem)
  expect_equal(unique(p$cas), "c1")
  expect_length(p$temoin, 4)
  expect_true(all(p$temoin %in% paste0("t", c(1:4, 7))))
})

test_that("intervalle par coupes et regle de decision", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  withr::local_seed(1)
  v <- c(rep(1, 100), 0)
  coupe <- c(rep(1, 100), 2)
  ic <- ic_par_coupes(coupe, function(i, g) mean(tapply(v[i], g, mean)), n = 200)
  expect_equal(ic, c(0, 1))
  expect_equal(verdict(29, c(.1, .2), c(.1, .2)), "on ne peut pas conclure")
  expect_equal(verdict(30, c(.01, .2), c(.01, .2)), "réussi")
  expect_equal(verdict(30, c(-.01, .2), c(.01, .2)), "on garde la note")
})

test_that("contamination : ete d'avant deja chute, fenetre arretee deux mois avant", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  an <- 2017:2022
  nbr <- rbind(sain = c(.6, .61, .6, .59, .6, .1), deja = c(.6, .6, .6, .6, .3, .1),
               vide = c(NA, NA, NA, .6, .6, .1))
  expect_equal(nbr_deja_chute(nbr, an, c(2022, 2022, 2022)), c(FALSE, TRUE, NA))
  f <- fenetre_avant(2021:2022, 6:10, as.Date(c("2022-08-15", "2022-03-01")))
  dates <- as.vector(outer(2021:2022, 6:10, function(a, m) sprintf("%d-%02d", a, m)))
  expect_setequal(dates[f[1, ]], c("2021-07", "2021-08", "2021-09", "2021-10", "2022-06"))
  expect_setequal(dates[f[2, ]], c("2021-06", "2021-07", "2021-08", "2021-09", "2021-10"))
})

test_that("fausse coupe : temoin et pixel coupe ont la meme normale", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  withr::local_seed(375)
  an <- 2017:2025; n <- 400
  # tous les pixels sont sains, avec une dérive d'année en année
  X <- lapply(1:2, function(m) matrix(rnorm(2 * n * length(an), sd = 0.02), 2 * n) +
                rep(seq(0, 0.2, length.out = length(an)), each = 2 * n))
  pile <- function(ix, m) X[[m - 5]]
  d <- rep(as.Date("2022-03-01"), n)
  garde <- saison_avant(an, 6:7, rep(2022, n), 1)
  r <- resumer_paires(ecarts_paires(pile, 1:n, n + 1:n, d, an, 6:7), garde)
  w <- setNames(rep(0.2, 5), colnames(r$Xc))
  expect_equal(part_bien_classee(r$Xc, r$Xt, 1:n, w), 0.5, tolerance = 0.15)
  meme <- resumer_paires(ecarts_paires(pile, 1:n, 1:n, d, an, 6:7), garde)
  expect_identical(meme$Xc, meme$Xt)
})
