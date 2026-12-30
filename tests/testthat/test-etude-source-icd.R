# Étude data-raw/etude_source_icd (absente du paquet construit : test sauté dans R CMD check).
chemin <- test_path("..", "..", "data-raw", "etude_source_icd", "calculs.R")

test_that("chaque source est réglée à 5 % de fausses alertes par son propre seuil", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  set.seed(379)
  a <- matrix(rnorm(2000 * 5), 2000, 5)
  r <- comparer_sources(list(a = a, b = 2 * a), mois = 6:10)
  expect_equal(r$part_alerte, c(0.05, 0.05), tolerance = 0.1)
  expect_equal(r$seuil[2] / r$seuil[1], 2, tolerance = 0.1)
})

test_that("les chutes d'un seul mois sont comptées, et les mois illisibles retirés partout", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  M <- rbind(c(0, -3, 0, 0, 0),    # une chute
             c(0, -3, -3, 0, 0),   # deux mois de suite : aucune
             c(0, -3, NA, 0, 0),   # voisin illisible : aucune
             c(-3, 0, 0, 0, -3),   # bords de saison : non jugés
             c(0, -3, 0, -3, 0))   # deux chutes
  expect_equal(chutes_un_mois(M, -2), 3)
  b <- M; b[1, 3] <- NA
  r <- comparer_sources(list(a = M, b = b), mois = 6:10)
  expect_equal(r$chutes_un_mois[1], r$chutes_un_mois[2])
})

test_that("l'écart est apparié : un mois illisible d'un côté est retiré des deux", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  A <- rbind(c(-3, -3, 0), c(0, 0, 0), c(0, 0, 0))
  B <- rbind(c(-3, NA, 0), c(-3, -3, 0), c(NA, NA, NA))
  r <- compter_apparie(A, B, mois = 6:8)
  expect_equal(r, c(kA = 0, kB = 1, n = 2))
})

test_that("les mots du protocole", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  expect_equal(verdict(0.04, 0.01, 0.07), "plus")
  expect_equal(verdict(-0.04, -0.07, -0.01), "moins")
  expect_equal(verdict(0.005, -0.01, 0.015), "autant")
  expect_equal(verdict(0.01, 0.002, 0.018), "autant")
  expect_equal(verdict(0.03, -0.01, 0.07), "on ne peut pas dire")
  e <- ecart_apparie(cbind(kA = c(1, 1), kB = c(3, 3), n = c(10, 10)), tirages = 50)
  expect_equal(c(e$ecart, e$bas, e$haut), c(0.2, 0.2, 0.2))
})

test_that("sans retrait, chaque source garde ses mois ; les alertes communes sont comptées", {
  skip_if_not(file.exists(chemin))
  source(chemin, local = TRUE)
  A <- rbind(c(-3, -3, 0), c(-3, -3, 0), c(0, 0, 0))
  B <- rbind(c(-3, NA, 0), c(0, 0, 0), c(-3, -3, 0))
  expect_equal(compter_apparie(A, B, mois = 6:8, apparier = FALSE), c(kA = 2, kB = 1, n = 3))
  expect_equal(compter_communes(A, B, mois = 6:8), c(kA = 1, kB = 1, communes = 0))
})
