# Spec 076 lot 3 (mission 247) : cas limites de ifn_mortalite() / ifn_accroissement_diametre(),
# en plus des tests d'acceptation L3-T7, T8, T21 a T25. Aucun reseau : `arbres` injecte.
testthat::local_edition(3)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)

test_that("mortalite : une seule placette -> SE et intervalle NA, jamais zero", {
  m <- ifn_mortalite(arbres = vr_arbre_mort("PA", c(198, 2), c("0", "M")), min_plac = 1)
  expect_equal(m$m_pied, 2 / 5 / 200, tolerance = 1e-12)
  expect_true(is.na(m$se) && is.na(m$ic_bas) && is.na(m$ic_haut))
  expect_equal(m$n_placettes, 1)
})

test_that("mortalite : les chablis A (avant 2019) sont du chablis, jamais du pied", {
  a <- vr_arbre_mort("PA", c(190, 10), c("0", "A"))
  m <- ifn_mortalite(arbres = a, min_plac = 1)
  expect_equal(m$m_chablis, 10 / 5 / 200, tolerance = 1e-12)
  expect_equal(m$m_pied, 0)
})

test_that("mortalite : revisites avant 2015 ignorees, campagne filtrable, ligne NA sans donnee", {
  vieux <- vr_arbre_mort("PA", c(190, 10), c("0", "M"), campagne = "2012")
  m <- ifn_mortalite(arbres = vieux, min_plac = 1)
  expect_true(is.na(m$m_total))
  expect_false(identical(m$m_total, 0))
  a <- rbind(vr_arbres_t7(), vr_arbre_mort("PC", c(90, 10), c("0", "M"), campagne = "2021"))
  expect_equal(ifn_mortalite(arbres = a, campagne = 2021, min_plac = 1)$n_placettes, 1)
})

test_that("mortalite : volume et poids lus sur la ligne de premiere visite (cle IDP, A)", {
  prem <- vr_arbre_mort("PA", c(198, 2), c(NA, NA), campagne = "2015")
  rev <- data.frame(CAMPAGNE = "2020", IDP = "PA", A = 1:2, ESPAR = NA, SER = "A11", GRECO = "A",
                    VEGET = NA, VEGET5 = c("0", "M"), V = NA_real_, W = NA_real_, stringsAsFactors = FALSE)
  m <- ifn_mortalite(arbres = rbind(prem, rev), min_plac = 1)
  expect_equal(m$m_pied, 2 / 5 / 200, tolerance = 1e-12)
  expect_identical(m$campagne, "2020")
})

test_that("accroissement : sans filtre sain, les colonnes du filtre ne sont pas exigees", {
  a <- vr_arbres_t21(); a$ACCI <- NULL; a$MORTB <- NULL; a$LIB <- NULL
  t <- ifn_accroissement_diametre(arbres = a, sains = FALSE, min_plac = 1)
  expect_equal(sum(t$n_arbres), 5)
})

test_that("accroissement : MORTB = X (non observable) exclut l'arbre des sains", {
  a <- vr_arbres_t21(); a$MORTB <- as.character(a$MORTB); a$MORTB[a$IDP == "A"] <- "X"
  t <- ifn_accroissement_diametre(arbres = a, min_plac = 1)
  expect_equal(vr_ligne_classe(t, 40)$n_arbres, 2)
})

test_that("accroissement : repli GRECO puis national quand la SER n'a pas assez de placettes", {
  a <- rbind(vr_arbre_g("A", 42, 0.004, ser = "A11"), vr_arbre_g("B", 42, 0.006, ser = "A12"))
  expect_identical(ifn_accroissement_diametre(arbres = a, min_plac = 1)$niveau, c("ser", "ser"))
  t <- ifn_accroissement_diametre(arbres = a, min_plac = 2)
  expect_identical(t$niveau, c("greco", "greco"))
  expect_equal(t$accroissement_cm_an, rep(0.20, 2), tolerance = 1e-9)
})
