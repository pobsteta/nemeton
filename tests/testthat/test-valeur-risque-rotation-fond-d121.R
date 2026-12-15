# Mission 267 (D121, decision de Pascal du 2026-12-15) : temps de rotation et repere de la simulation, meme regle
# que D120 : m_fond n'est retire que si la croissance vient d'une reference (mode `reference`).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

rotc <- function(...) suppressWarnings(temps_rotation_capital(...))
MF <- 0.001; V <- 200; P <- 6; K <- 3000; G <- 300
prod <- list(central = P, bas = P, haut = P, nature = "mesuree")
mort <- function() vr_mortalite_fond(MF)
ugf <- function(mode, ...) {
  u <- vr_ugf_l3a(capital = K, gain = G, R = c(0, 0, 0, 0), mode_delta = mode, volume_m3_ha = V, ...)
  u$capital_moyen <- K
  u$production_m3_ha_an <- P
  u
}
RAISON <- "mortalite_fond_non_retiree_hors_reference"

test_that("D121 volume : m_fond x V retire en reference seulement, raison nommee sinon, par mode", {
  ref <- rotc(ugf("reference"), production = prod, mortalite = mort())
  expect_equal(ref$vol$net_fond$central, V / (P - MF * V), tolerance = 1e-12)       # 200 / 5,8
  expect_false(RAISON %in% ref$indicatif_raisons)
  for (mo in c("mesure_avec_sinistres", "mesure_sans_sinistres", "p4")) {
    r <- rotc(ugf(mo), production = prod, mortalite = mort())
    expect_equal(r$vol$net_fond$central, V / P, tolerance = 1e-12)                  # rien de retire
    expect_equal(r$vol$net_fond$central, r$vol$brut$central)
    expect_true(RAISON %in% r$indicatif_raisons)
    expect_equal(r$m_fond, MF)                                                      # le calage reste rendu
  }
  # sans m_fond : rien a retirer, donc pas de raison de le sauter
  r0 <- rotc(ugf("mesure_avec_sinistres"), production = prod)
  expect_false(RAISON %in% r0$indicatif_raisons)
})

test_that("D121 valeur : le temps net retire m_fond en reference seulement (meme base que le volume)", {
  ref <- rotc(ugf("reference"), production = prod, mortalite = mort())
  mes <- rotc(ugf("mesure_avec_sinistres"), production = prod, mortalite = mort())
  sans <- rotc(ugf("mesure_sans_sinistres"), production = prod, mortalite = mort())
  # les aleas (ell) viennent de risque_valeur() ; la difference entre modes est exactement m_fond x Vc
  ell <- sum(risque_valeur(ugf("reference"), mortalite = mort())$ell$central[c("incendie", "tempete", "secheresse_sanitaire")])
  expect_equal(ref$val$net$central, K / (G - (MF + ell) * K), tolerance = 1e-9)
  expect_equal(mes$val$net$central, K / (G - ell * K), tolerance = 1e-9)
  expect_equal(sans$val$net$central, K / (G - ell * K), tolerance = 1e-9)   # central : aleas, pas de m_fond
  expect_equal(min(unlist(sans$val$net[c("bas", "haut")])), K / G, tolerance = 1e-9)   # borne favorable : rien de retire
})

test_that("D121 concordance : repere sans sinistre de la simulation = temps du lot 3, meme UGF et meme mode", {
  for (mo in c("reference", "mesure_avec_sinistres", "mesure_sans_sinistres", "p4")) {
    u <- ugf(mo)
    rk <- risque_valeur(u, mortalite = mort(), parametres = list(p4 = list(aleas = vr_aleas_l4())))
    sim <- suppressWarnings(simulation_rotation(rk, n_tirages = 200, graine = 1L))
    lot3 <- rotc(u, production = prod, mortalite = mort(), parametres = list(p4 = list(aleas = vr_aleas_l4())))
    # mesure_sans_sinistres n'est pas simulee (les pertes catastrophiques sont deja dans delta) : simulation_rotation()
    # ne rend que la borne favorable K / G en valeur, sans bloc `volume` ; le volume n'a donc rien a comparer
    if (mo != "mesure_sans_sinistres") {
      expect_equal(sim$valeurs$volume$T_sans_sinistre, lot3$vol$net_fond$central, tolerance = 1e-9, label = mo)
    } else {
      expect_equal(sim$valeurs$T_sans_sinistre, K / G, tolerance = 1e-9)
    }
    # valeur : T_sans_sinistre = K / (G - m_fond K) en reference, K / G sinon (net du fond seul, aleas exclus)
    attendu <- if (mo == "reference") K / (G - MF * K) else K / G
    expect_equal(sim$valeurs$T_sans_sinistre, attendu, tolerance = 1e-9, label = mo)
  }
})

test_that("D121 : la raison n'est posee que si un temps en volume est calcule", {
  sans_prod <- rotc(ugf("mesure_avec_sinistres"), mortalite = mort())      # pas de production : vol = NA
  expect_true(is.na(sans_prod$vol$net_fond$central))
  expect_false(RAISON %in% sans_prod$indicatif_raisons)
  avec <- rotc(ugf("mesure_avec_sinistres"), production = prod, mortalite = mort())
  expect_true(RAISON %in% avec$indicatif_raisons)
})
