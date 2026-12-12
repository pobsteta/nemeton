# Spec 076 lot 4 (mission 243, rôle testeur) : tableau de regret. L4-T18 et L4-T19.
# Rouge attendu : sautés tant que tableau_regret() n'existe pas. Interface : INTERFACE-lot4.md § 5.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

regret <- function(options, scenarios = vr_scenarios_regret(), crise_avant_vente = TRUE, ...) {
  suppressWarnings(tableau_regret(vr_classes_regret(), options = options, scenarios = scenarios, horizon_ans = 20,
                                  parametres = VR_REGRET_PARAM(crise_avant_vente), ...))
}
OPT4 <- c("capitaliser", "recolter_PB", "recolter_GB", "recolter_tout")

test_that("L4-T18 : matrice des richesses W (central / degrade / crise), deux branches en compose", {
  skip_si_absent("tableau_regret")
  W <- regret(OPT4)$valeurs$W
  # g_PB = (60 - 4) / 1000 = 0,056 ; g_GB = (30 - 8) / 2000 = 0,011
  expect_equal(W["capitaliser", "central"], 1000 * 1.056^20 + 2000 * 1.011^20, tolerance = 1e-9)
  expect_equal(unname(W["capitaliser", ]), c(5462.73, 4711.50, 2731.37), tolerance = 5e-3)
  expect_equal(unname(W["recolter_PB", ]), c(3975.11, 3831.48, 1783.02), tolerance = 5e-3)
  expect_equal(unname(W["recolter_GB", ]), c(5945.47, 5337.87, 2517.77), tolerance = 5e-3)
  expect_equal(unname(W["recolter_tout", ]), c(4457.84, 4457.84, 1569.42), tolerance = 5e-3)
  # recolter tout, crise datee a = 1, vente apres la crise (m1) : Vc (1+g)^1 (1-d)(1-pi)(1+r)^19, par classe
  expect_equal(W["recolter_tout", "crise"],
               1000 * 1.056 * 0.5 * 0.7 * 1.02^19 + 2000 * 1.011 * 0.5 * 0.7 * 1.02^19, tolerance = 1e-9)
})

test_that("L4-T18 : regrets maximaux 626,37 ; 1 970,36 ; 213,60 ; 1 487,62 => recolter_GB (minimax != capitaliser)", {
  skip_si_absent("tableau_regret")
  r <- regret(OPT4)
  expect_equal(unname(r$valeurs$regret_maximal[OPT4]), c(626.37, 1970.36, 213.60, 1487.62), tolerance = 5e-3)
  expect_identical(r$valeurs$option_regret_minimal, "recolter_GB")
  expect_true(all(r$valeurs$regret >= 0))
  expect_false("recommandation" %in% names(r)); expect_false("recommandation" %in% names(r$valeurs))
  # tout le monde a la meme richesse maximale par scenario : regret = max colonne - W
  W <- r$valeurs$W
  expect_equal(r$valeurs$regret, sweep(W, 2, apply(W, 2, max), function(x, y) y - x), tolerance = 1e-9)
})

test_that("L4-T18 : crise_avant_vente = FALSE : recolter_GB a un regret maximal nul", {
  skip_si_absent("tableau_regret")
  r <- regret(OPT4, crise_avant_vente = FALSE)
  expect_equal(unname(r$valeurs$regret_maximal["recolter_GB"]), 0, tolerance = 1e-9)
  expect_equal(unname(r$valeurs$W["recolter_GB", "crise"]), 4458.68, tolerance = 5e-3)
})

test_that("L4-T19 : options {capitaliser, recolter_tout}, central et degrade : minimax = capitaliser", {
  skip_si_absent("tableau_regret")
  r <- regret(c("capitaliser", "recolter_tout"), scenarios = vr_scenarios_regret(avec_crise = FALSE))
  W <- r$valeurs$W
  expect_equal(unname(W["capitaliser", ]), c(5462.73, 4711.50), tolerance = 5e-3)
  expect_equal(unname(W["recolter_tout", ]), c(4457.84, 4457.84), tolerance = 5e-3)
  expect_equal(unname(r$valeurs$regret["capitaliser", ]), c(0, 0), tolerance = 1e-9)
  expect_equal(unname(r$valeurs$regret["recolter_tout", ]), c(1004.89, 253.66), tolerance = 5e-3)
  expect_identical(r$valeurs$option_regret_minimal, "capitaliser")
  expect_false("recommandation" %in% names(r$valeurs))
})

test_that("L4-T19 : mixte(f) : mixte_0 = capitaliser, mixte_1 = recolter_tout, mixte_0.5 = 4 960,29 / 4 584,67", {
  skip_si_absent("tableau_regret")
  r <- regret(c("capitaliser", "recolter_tout", "mixte_0", "mixte_0.5", "mixte_1"),
              scenarios = vr_scenarios_regret(avec_crise = FALSE))
  W <- r$valeurs$W
  expect_equal(W["mixte_0", ], W["capitaliser", ], tolerance = 1e-9)
  expect_equal(W["mixte_1", ], W["recolter_tout", ], tolerance = 1e-9)
  expect_equal(unname(W["mixte_0.5", ]), c(4960.29, 4584.67), tolerance = 5e-3)
  expect_equal(unname(W["mixte_0.5", ]), unname(0.5 * W["recolter_tout", ] + 0.5 * W["capitaliser", ]), tolerance = 1e-9)
  # au moins un regret nul par scenario ; aucun regret negatif
  expect_true(all(r$valeurs$regret >= 0))
  expect_true(all(apply(r$valeurs$regret, 2, min) == 0))
})

test_that("L4-T19 : option unique : regret 0 et une_seule_option", {
  skip_si_absent("tableau_regret")
  r <- regret("capitaliser", scenarios = vr_scenarios_regret(avec_crise = FALSE))
  expect_true(all(r$valeurs$regret == 0))
  expect_true("une_seule_option" %in% r$indicatif_raisons)
})
