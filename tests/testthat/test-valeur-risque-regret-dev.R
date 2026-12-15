# Tests du dev : branches de tableau_regret() non couvertes par L4-T18 / T19 (mission 260).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

cl <- vr_classes_regret()
P <- function(...) utils::modifyList(VR_REGRET_PARAM(TRUE), list(...))

test_that("options par defaut et scenarios par defaut : quatre colonnes de la spec", {
  r <- tableau_regret(cl, parametres = P())
  expect_identical(colnames(r$valeurs$W), c("central", "tendance_observee", "climat_degrade", "crise"))
  expect_identical(rownames(r$valeurs$W), c("capitaliser", "recolter_PB", "recolter_GB", "recolter_tout", "mixte_0.5"))
  # tendance : k = 0,96 lu du yml
  g <- (0.96 * 60 - 4) / 1000
  expect_equal(r$valeurs$W["recolter_GB", "tendance_observee"], 1000 * (1 + g)^20 + 2000 * 1.02^20, tolerance = 1e-9)
  expect_true("parametres_provisoires" %in% r$indicatif_raisons)
  expect_identical(r$statut, "indicatif")
})

test_that("garder sous crise : pi seulement si l'horizon tombe dans la fenetre de baisse", {
  Wf <- vr_matrice_w_formule("capitaliser")["capitaliser", "crise"]
  r1 <- tableau_regret(cl, "capitaliser", vr_scenarios_regret(), 20, P())
  expect_equal(unname(r1$valeurs$W["capitaliser", "crise"]), unname(Wf), tolerance = 1e-9)
  r2 <- tableau_regret(cl, "capitaliser", vr_scenarios_regret(), 3, P())          # h = 3 dans [1 ; 4[
  g <- c((60 - 4) / 1000, (30 - 8) / 2000)
  expect_equal(unname(r2$valeurs$W["capitaliser", "crise"]),
               sum(c(1000, 2000) * (1 + g)^3) * 0.5 * 0.7, tolerance = 1e-9)
})

test_that("crise apres l'horizon : sans effet, dite", {
  r <- tableau_regret(cl, c("capitaliser", "recolter_tout"), vr_scenarios_regret(), 5, P(annee_crise = 9))
  expect_true("crise_apres_horizon" %in% r$indicatif_raisons)
  expect_equal(r$valeurs$W[, "crise"], r$valeurs$W[, "central"], tolerance = 1e-12)
})

test_that("r, d absents : NA avec raison, jamais 0", {
  p <- P(); p$r <- NULL
  r <- tableau_regret(cl, c("capitaliser", "recolter_tout"), vr_scenarios_regret(avec_crise = FALSE), 20, p)
  expect_true("r_absent" %in% r$indicatif_raisons)
  expect_false(is.na(r$valeurs$W["capitaliser", "central"]))
  expect_true(is.na(r$valeurs$W["recolter_tout", "central"]))
  expect_true(all(is.na(r$valeurs$regret_maximal)))
  expect_true(is.na(r$valeurs$option_regret_minimal))
  expect_true("regret_non_calculable" %in% r$indicatif_raisons)
  p <- P(); p$d <- NULL
  r2 <- tableau_regret(cl, "capitaliser", vr_scenarios_regret(), 20, p)
  expect_true("d_absent" %in% r2$indicatif_raisons)
  expect_true(is.na(r2$valeurs$W["capitaliser", "crise"]))
})

test_that("classe sans capital : NA ; capital nul : richesse nulle", {
  c2 <- cl; c2$capital[1] <- NA
  r <- tableau_regret(c2, c("capitaliser", "recolter_GB"), vr_scenarios_regret(FALSE), 20, P())
  expect_true(all(is.na(r$valeurs$W)))
  c3 <- cl; c3$capital[1] <- 0
  r3 <- tableau_regret(c3, "capitaliser", vr_scenarios_regret(FALSE), 20, P())
  expect_equal(unname(r3$valeurs$W["capitaliser", "central"]), 2000 * 1.011^20, tolerance = 1e-9)
})

test_that("croissance inferieure a -1 : richesse bornee a 0", {
  c4 <- cl; c4$pertes_retirees[1] <- 5000
  r <- tableau_regret(c4, "capitaliser", vr_scenarios_regret(FALSE), 20, P())
  expect_equal(unname(r$valeurs$W["capitaliser", "central"]), 2000 * 1.011^20, tolerance = 1e-9)
})

test_that("egalite du regret minimal : ex_aequo et raison", {
  r <- tableau_regret(cl, c("capitaliser", "mixte_0"), vr_scenarios_regret(FALSE), 20, P())
  expect_identical(r$valeurs$ex_aequo, c("capitaliser", "mixte_0"))
  expect_true("regret_minimal_ex_aequo" %in% r$indicatif_raisons)
  expect_identical(r$valeurs$option_regret_minimal, "capitaliser")
})

test_that("entrees invalides : erreurs typees", {
  expect_error(tableau_regret(cl, "vendre", parametres = P()), class = "nemeton_vr_regret_option")
  expect_error(tableau_regret(cl, "mixte_2", parametres = P()), class = "nemeton_vr_regret_option")
  expect_error(tableau_regret(cl, "recolter_XX", parametres = P()), class = "nemeton_vr_regret_option")
  expect_error(tableau_regret(cl, 1, parametres = P()), class = "nemeton_vr_regret_option")
  expect_error(tableau_regret(cl, horizon_ans = 0, parametres = P()), class = "nemeton_vr_regret_horizon")
  expect_error(tableau_regret(cl, horizon_ans = 2.5, parametres = P()), class = "nemeton_vr_regret_horizon")
  expect_error(tableau_regret(cl[0, ], parametres = P()), class = "nemeton_vr_regret_ugf")
  expect_error(tableau_regret(cl[, 1:3], parametres = P()), class = "nemeton_vr_regret_ugf")
  expect_error(tableau_regret(rbind(cl, cl), parametres = P()), class = "nemeton_vr_regret_ugf")
  c5 <- cl; c5$capital[1] <- -1
  expect_error(tableau_regret(c5, parametres = P()), class = "nemeton_vr_regret_ugf")
  expect_error(tableau_regret(cl, scenarios = list(1), parametres = P()), class = "nemeton_vr_regret_scenario")
  expect_error(tableau_regret(cl, scenarios = list(a = list(k_climat = -1)), parametres = P()),
               class = "nemeton_vr_k_invalide")
  expect_error(tableau_regret(cl, parametres = P(pi = 1.5)), class = "nemeton_vr_crise_pi")
  expect_error(tableau_regret(cl, parametres = P(d = 2)), class = "nemeton_vr_crise_d")
  expect_error(tableau_regret(cl, parametres = P(r = "a")), class = "nemeton_vr_regret_parametre")
  expect_error(tableau_regret(cl, parametres = P(crise_avant_vente = NA)), class = "nemeton_vr_regret_parametre")
})

test_that("k_climat > 1 : indicatif ; pi par defaut du yml, duree_pi nulle : pas de baisse a la vente", {
  r <- tableau_regret(cl, "recolter_tout", list(fort = list(k_climat = 1.2), crise = list(crise = TRUE)), 20,
                      list(r = 0.02, d = 0.5, duree_pi_ans = 0))
  expect_true("k_superieur_a_1" %in% r$indicatif_raisons)
  expect_true("pi_provisoire" %in% r$indicatif_raisons)
  expect_equal(unname(r$valeurs$W["recolter_tout", "crise"]),
               sum(c(1000, 2000) * (1 + c(0.056, 0.011)) * 0.5 * 1.02^19), tolerance = 1e-9)
})

test_that("mutations : recolter en simple, ou regret negatif, sont detectes par les valeurs attendues", {
  r <- tableau_regret(cl, c("capitaliser", "recolter_tout"), vr_scenarios_regret(FALSE), 20, P())
  # recolter en simple (Vc * (1 + r * h)) differerait de la formule composee
  expect_gt(abs(r$valeurs$W["recolter_tout", "central"] - 3000 * (1 + 0.02 * 20)), 1)
  # regret recalcule a la main : W(capitaliser) = sum Vc (1+g)^20, W(recolter_tout) = 3000 * 1.02^20
  wc <- sum(c(1000, 2000) * (1 + c(0.056, 0.011))^20); wr <- 3000 * 1.02^20
  expect_equal(unname(r$valeurs$regret["capitaliser", "central"]), max(0, wr - wc), tolerance = 1e-9)
  expect_equal(unname(r$valeurs$regret["recolter_tout", "central"]), max(0, wc - wr), tolerance = 1e-9)
  expect_true(all(r$valeurs$regret >= 0))
  expect_equal(unname(apply(r$valeurs$regret, 2, min)), c(0, 0))
})

test_that("D110 : une entree manquante d'une classe laisse toute la matrice a NA, avec la classe et l'entree", {
  for (e in c("capital", "gain_valeur", "pertes_retirees")) {
    u <- cl; u[[e]][2] <- NA
    r <- tableau_regret(u, c("capitaliser", "recolter_tout"), vr_scenarios_regret(FALSE), 20, P())
    expect_true(all(is.na(r$valeurs$W)))
    expect_true(all(is.na(r$valeurs$regret)))
    expect_true(paste0("entree_manquante:", u$classe[2], ":", e) %in% r$indicatif_raisons)
    expect_true(is.na(r$valeurs$option_regret_minimal))
  }
})

test_that("D110 : k_climat d'un scenario sans k lu du yml ; pi_provisoire seulement avec une crise ; parametres non-liste", {
  r <- tableau_regret(cl, c("capitaliser", "recolter_tout"), list(a = list(), b = list(k_climat = 0.9)), 20, P(k_climat = 0.97))
  expect_equal(unname(r$valeurs$W["capitaliser", "a"]),
               sum(c(1000, 2000) * (1 + (0.97 * c(60, 30) - c(4, 8)) / c(1000, 2000))^20), tolerance = 1e-9)
  expect_false("pi_provisoire" %in% r$indicatif_raisons)
  rc <- tableau_regret(cl, c("capitaliser", "recolter_tout"), vr_scenarios_regret(TRUE), 20, P(pi = NULL))
  expect_true("pi_provisoire" %in% rc$indicatif_raisons)
  expect_error(tableau_regret(cl, parametres = "x"), class = "nemeton_vr_regret_parametre")
})
