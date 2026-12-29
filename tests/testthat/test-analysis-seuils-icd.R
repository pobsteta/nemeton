# Étude des seuils ICD (data-raw, absente du paquet construit : skip sous R CMD check).
f <- test_path("..", "..", "data-raw", "etude_seuils_icd", "calculs.R")

# 100 pixels, 3 mois : le pixel i a deux mois de suite à -i/20 ; les 50 premiers ont en
# plus un mois isolé très bas, qui ne doit jamais suffire.
fabrique <- function() {
  M <- matrix(0, 100, 3)
  M[, 1] <- M[, 2] <- -(1:100) / 20
  seul <- matrix(0, 100, 3)
  seul[, 2] <- -10
  list(a = list("2021" = M), b = list("2021" = seul))
}

test_that("la part en alerte et le seuil suivent la règle à deux mois du paquet", {
  skip_if_not(file.exists(f))
  e <- new.env(parent = asNamespace("nemeton"))
  sys.source(f, e)
  d <- fabrique()
  # forêt a : alerte si i/20 > 2, soit i = 41..100 ; forêt b : jamais
  expect_equal(unname(e$compter(d, 6:8, -2, 2021)[, "k"]), c(60, 0))
  expect_equal(e$part(e$compter(d, 6:8, -2, 2021)), 0.30)
  # 5 % de 200 = 10 pixels : i = 91..100, seuil s avec 90/20 <= -s < 91/20
  expect_equal(e$seuil_cible(d, 6:8, 2021), -4.5)
  expect_equal(e$part(e$compter(d, 6:8, -4.5, 2021)), 0.05)
})

test_that("un pixel est sain si son NBR d'été tient les deux années suivantes", {
  skip_if_not(file.exists(f))
  e <- new.env(parent = asNamespace("nemeton"))
  sys.source(f, e)
  S <- rbind(c(0.6, 0.6, 0.55, 0.55), c(0.6, 0.6, 0.6, 0.3), c(0.3, 0.3, 0.3, 0.3),
             c(0.6, 0.6, NA, 0.6))
  colnames(S) <- 2017:2020
  expect_equal(e$sain(S, 2018), c(TRUE, FALSE, FALSE, FALSE))
  expect_true(e$proposer(10, 10, 0.05, 0.12))
  expect_false(e$proposer(9, 10, 0.05, 0.12))
  expect_false(e$proposer(10, 10, 0.05, 0.06))
})

test_that("une fenêtre qui en recouvre une déjà retenue est écartée", {
  skip_if_not(file.exists(f))
  e <- new.env(parent = asNamespace("nemeton"))
  sys.source(f, e)
  # la 2e recouvre la 1re ; la 3e touche la 1re par un bord
  expect_equal(e$sans_recouvrement(c(0, 80, 1000), c(0, 0, 0)), c(TRUE, FALSE, TRUE))
  # la 3e ne recouvre que la 2e, déjà écartée : retenue
  expect_equal(e$sans_recouvrement(c(0, 80, 1040), c(0, 0, 0)), c(TRUE, FALSE, TRUE))
  expect_equal(e$sans_recouvrement(c(0, 0), c(0, 999)), c(TRUE, FALSE))
})
