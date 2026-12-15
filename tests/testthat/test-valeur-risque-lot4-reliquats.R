# Mission 262 (dev) : reliquat de la 259 -- risque_valeur() en mode reference avec m_fond seul (m_cata = NA).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)

risque_m <- function(...) suppressWarnings(risque_valeur(taux_proprietaire = 0.02, ...))

test_that("mode reference, m_fond et m_cata = NA : m_fond retire de delta, aleas non cales (changement du lot 3 accepte)", {
  sans <- risque_m(vr_ugf_l3a(capital = 10000, gain = 400, mode_delta = "reference"),
                   mortalite = vr_mortalite(m_fond = NA_real_, m_cata = NA_real_))
  avec <- risque_m(vr_ugf_l3a(capital = 10000, gain = 400, mode_delta = "reference"),
                   mortalite = vr_mortalite(m_fond = 0.001, m_cata = NA_real_))
  expect_equal(unname(avec$calage$m_fond), 0.001)
  expect_true(is.na(unname(sans$calage$m_fond)))
  # le fond est retire du delta : l'ecart baisse de m_fond, rien d'autre ne change
  expect_equal(sans$decision$ecart$central - avec$decision$ecart$central, 0.001, tolerance = 1e-12)
  expect_false(is.na(avec$decision$central))
  expect_equal(avec$ell$central, sans$ell$central)                  # aleas non cales
})
