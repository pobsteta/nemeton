# Spec 076 lot 3, mission 250 (role dev) : modes de delta (spec-lot3.md 4.4), choix de la ligne de mortalite par SER.
# Complete les tests d'acceptation du testeur (non modifies).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)

risque_m <- function(...) suppressWarnings(risque_valeur(taux_proprietaire = 0.02, ...))

test_that("mode reference : m_fond x Vc s'ajoute aux pertes retirees ; pas en mode mesure avec sinistres", {
  m <- vr_mortalite(m_fond = 0.0010, m_cata = 0.0165)
  ref <- risque_m(vr_ugf_l3a(capital = 10000, gain = 400, mode_delta = "reference"), mortalite = m)
  mes <- risque_m(vr_ugf_l3a(capital = 10000, gain = 400, mode_delta = "mesure_avec_sinistres"), mortalite = m)
  expect_equal(mes$decision$ecart$central - ref$decision$ecart$central, 0.0010, tolerance = 1e-12)
  expect_equal(mes$decision$ecart$central, 0.04 - 0.0163 - 0.02, tolerance = 1e-12)
  expect_true("delta_reference_brut" %in% ref$indicatif_raisons)
})

test_that("mode mesure sans sinistres : la borne favorable ne retire rien, le central retire les pertes", {
  r <- risque_m(vr_ugf_l3a(capital = 10000, gain = 400, mode_delta = "mesure_sans_sinistres"))
  expect_equal(r$decision$ecart$bas, 0.04 - 0.02, tolerance = 1e-12)
  expect_equal(r$decision$ecart$central, 0.04 - 0.0114 - 0.02, tolerance = 1e-12)
  expect_true("pertes_catastrophiques_dans_delta" %in% r$indicatif_raisons)
})

test_that("la SER de l'UGF choisit la ligne de mortalite ; essence absente = pas de calage, jamais zero", {
  m <- rbind(cbind(vr_mortalite(m_cata = 0.0165), ser = "A11"), cbind(vr_mortalite(m_cata = 0.011), ser = "B22"))
  expect_equal(risque_m(vr_ugf_l3a(ser = "B22"), mortalite = m)$calage$k[["CHSE"]], 1)
  expect_equal(risque_m(vr_ugf_l3a(ser = "A11"), mortalite = m)$calage$k[["CHSE"]], 1.5)
  r <- risque_m(vr_ugf_l3a(essence = "XXXX"), mortalite = m)
  expect_true("calage_absent" %in% r$indicatif_raisons)
  expect_equal(r$ell$central[["tempete"]], 0.005, tolerance = 1e-12)
})

test_that("sinistres fournis : le calage du sommier n'est pas encore fait et le dit", {
  r <- risque_m(vr_ugf_l3a(), sinistres = "chemin")
  expect_identical(r$calage_sommier$statut, "non_implemente")
})
