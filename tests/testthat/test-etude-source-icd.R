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
