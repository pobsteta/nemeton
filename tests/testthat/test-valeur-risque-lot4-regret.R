# Spec 076 lot 4 (mission 243, rôle testeur) : tableau de regret. L4-T18 et L4-T19.
# Rouge attendu : sautés tant que tableau_regret() n'existe pas. Interface : INTERFACE-lot4.md § 5.
# Chaque richesse W est écrite PAR FORMULE (vr_w_formule(), spec § 7), jamais recopiée ; les nombres de la spec
# ne servent qu'au contrôle d'arrondi : abs(formule - spec) < 0,005 (deux décimales). Aucun avertissement étouffé.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

regret <- function(options, scenarios = vr_scenarios_regret(), crise_avant_vente = TRUE, ...) {
  tableau_regret(vr_classes_regret(), options = options, scenarios = scenarios, horizon_ans = 20,
                 parametres = VR_REGRET_PARAM(crise_avant_vente), ...)
}
OPT4 <- c("capitaliser", "recolter_PB", "recolter_GB", "recolter_tout")

test_that("L4-T18 : les formules de W retrouvent les nombres de la spec a 0,005 pres (controle d'arrondi)", {
  Wf <- vr_matrice_w_formule(OPT4)
  spec <- rbind(capitaliser = c(5462.73, 4711.50, 2731.37), recolter_PB = c(3975.11, 3831.48, 1783.02),
                recolter_GB = c(5945.47, 5337.87, 2517.77), recolter_tout = c(4457.84, 4457.84, 1569.42))
  expect_true(all(abs(unname(Wf) - spec) < 0.005))
  Rf <- sweep(-Wf, 2, apply(Wf, 2, max), "+")
  expect_true(all(abs(unname(apply(Rf, 1, max)) - c(626.37, 1970.36, 213.60, 1487.62)) < 0.005))
  Wn <- vr_matrice_w_formule(c("capitaliser", "recolter_tout", "recolter_GB"), crise_avant_vente = FALSE)
  expect_lt(abs(Wn["recolter_GB", "crise"] - 4458.68), 0.005)
})

test_that("L4-T18 : matrice des richesses W (central / degrade / crise), deux branches en compose", {
  skip_si_absent("tableau_regret")
  W <- regret(OPT4)$valeurs$W
  Wf <- vr_matrice_w_formule(OPT4)
  expect_equal(unname(W[OPT4, c("central", "degrade", "crise")]), unname(Wf), tolerance = 1e-9)
  # g_PB = (60 - 4) / 1000 = 0,056 ; g_GB = (30 - 8) / 2000 = 0,011
  expect_equal(W["capitaliser", "central"], 1000 * 1.056^20 + 2000 * 1.011^20, tolerance = 1e-9)
  # recolter tout, crise datee a = 1, vente apres la crise (m1) : Vc (1+g)^1 (1-d)(1-pi)(1+r)^19, par classe
  expect_equal(W["recolter_tout", "crise"],
               1000 * 1.056 * 0.5 * 0.7 * 1.02^19 + 2000 * 1.011 * 0.5 * 0.7 * 1.02^19, tolerance = 1e-9)
  # recolter sans crise : Vc (1+r)^h, pour les deux classes
  expect_equal(W["recolter_tout", "central"], 3000 * 1.02^20, tolerance = 1e-9)
})

test_that("L4-T18 : regrets maximaux (626,37 ; 1 970,36 ; 213,60 ; 1 487,62) => recolter_GB (minimax != capitaliser)", {
  skip_si_absent("tableau_regret")
  r <- regret(OPT4)
  Wf <- vr_matrice_w_formule(OPT4)
  Rf <- sweep(-Wf, 2, apply(Wf, 2, max), "+")                                  # regret = max colonne - W
  expect_equal(unname(r$valeurs$regret_maximal[OPT4]), unname(apply(Rf, 1, max)), tolerance = 1e-9)
  expect_identical(r$valeurs$option_regret_minimal, "recolter_GB")
  expect_true(all(r$valeurs$regret >= 0))
  expect_false("recommandation" %in% names(r)); expect_false("recommandation" %in% names(r$valeurs))
  W <- r$valeurs$W
  expect_equal(r$valeurs$regret, sweep(W, 2, apply(W, 2, max), function(x, y) y - x), tolerance = 1e-9)
})

test_that("L4-T18 : crise_avant_vente = FALSE : recolter_GB a un regret maximal nul", {
  skip_si_absent("tableau_regret")
  r <- regret(OPT4, crise_avant_vente = FALSE)
  Wf <- vr_matrice_w_formule(OPT4, crise_avant_vente = FALSE)
  # vente avant la crise : Vc (1+r)^h pour la classe recoltee, la classe gardee perd d
  expect_equal(unname(r$valeurs$W["recolter_GB", "crise"]), 1000 * 1.056^20 * 0.5 + 2000 * 1.02^20, tolerance = 1e-9)
  expect_equal(unname(r$valeurs$W[OPT4, ]), unname(Wf), tolerance = 1e-9)
  expect_equal(unname(r$valeurs$regret_maximal["recolter_GB"]), 0, tolerance = 1e-9)
})

test_that("L4-T19 : les formules retrouvent 5 462,73 / 4 711,50 / 4 457,84 / 1 004,89 / 253,66 / 4 960,29 / 4 584,67", {
  W <- vr_matrice_w_formule(c("capitaliser", "recolter_tout"), avec_crise = FALSE)
  R <- sweep(-W, 2, apply(W, 2, max), "+")
  expect_true(all(abs(unname(W) - rbind(c(5462.73, 4711.50), c(4457.84, 4457.84))) < 0.005))
  expect_true(all(abs(unname(R["recolter_tout", ]) - c(1004.89, 253.66)) < 0.005))
  mixte <- 0.5 * W["recolter_tout", ] + 0.5 * W["capitaliser", ]
  expect_true(all(abs(unname(mixte) - c(4960.29, 4584.67)) < 0.005))
})

test_that("L4-T19 : options {capitaliser, recolter_tout}, central et degrade : minimax = capitaliser", {
  skip_si_absent("tableau_regret")
  r <- regret(c("capitaliser", "recolter_tout"), scenarios = vr_scenarios_regret(avec_crise = FALSE))
  W <- r$valeurs$W
  Wf <- vr_matrice_w_formule(c("capitaliser", "recolter_tout"), avec_crise = FALSE)
  expect_equal(unname(W[rownames(Wf), colnames(Wf)]), unname(Wf), tolerance = 1e-9)
  expect_equal(unname(r$valeurs$regret["capitaliser", ]), c(0, 0), tolerance = 1e-9)
  Rf <- sweep(-Wf, 2, apply(Wf, 2, max), "+")
  expect_equal(unname(r$valeurs$regret["recolter_tout", ]), unname(Rf["recolter_tout", ]), tolerance = 1e-9)
  expect_identical(r$valeurs$option_regret_minimal, "capitaliser")
  expect_false("recommandation" %in% names(r$valeurs))
})

test_that("L4-T19 : mixte(f) : mixte_0 = capitaliser, mixte_1 = recolter_tout, mixte_0.5 = moyenne des deux", {
  skip_si_absent("tableau_regret")
  r <- regret(c("capitaliser", "recolter_tout", "mixte_0", "mixte_0.5", "mixte_1"),
              scenarios = vr_scenarios_regret(avec_crise = FALSE))
  W <- r$valeurs$W
  expect_equal(W["mixte_0", ], W["capitaliser", ], tolerance = 1e-9)
  expect_equal(W["mixte_1", ], W["recolter_tout", ], tolerance = 1e-9)
  Wf <- vr_matrice_w_formule(c("capitaliser", "recolter_tout"), avec_crise = FALSE)
  expect_equal(unname(W["mixte_0.5", ]), unname(0.5 * Wf["recolter_tout", ] + 0.5 * Wf["capitaliser", ]),
               tolerance = 1e-9)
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
