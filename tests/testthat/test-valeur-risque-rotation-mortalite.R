# Mission 252 : temps_rotation_capital() consomme la sortie reelle de ifn_mortalite() (D73, D88, D90, D91).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)

# Arbres de plusieurs SER pour une meme essence (ESPAR 09) : la sortie de ifn_mortalite() a plusieurs lignes.
mortalite_reelle <- function() {
  ar <- rbind(
    vr_placettes_vivantes(4, "A11", "A", prefixe = "R"),
    vr_arbres_t7(),
    vr_placettes_vivantes(4, "B22", "B", prefixe = "S"))
  ar$CAMPAGNE <- "2020"
  suppressWarnings(ifn_mortalite(arbres = ar, min_plac = 1, campagne = 2020, campagne_ref = 2020))
}

test_that("rotation : la sortie reelle de ifn_mortalite() est consommee telle quelle, niveaux remontes", {
  m <- mortalite_reelle()
  skip_if(is.null(m) || !nrow(m), "ifn_mortalite() sans ligne sur ce jeu")
  u <- vr_ugf_l3a(volume_m3_ha = 46, essence = "09", ser = "A11", mode_delta = "reference")
  r <- suppressWarnings(temps_rotation_capital(u, mortalite = m,
        production = list(central = 0.8, bas = 0.6, haut = 1, nature = "mesuree")))
  expect_true(is.numeric(r$m_fond))
  expect_true(all(c("niveau", "niveau_fond") %in% names(r)))
  expect_false(identical(r$niveau, ""))
  ligne <- m[m$ser == "A11", ][1, ]
  expect_equal(r$m_fond, ligne$m_fond)
})

test_that("rotation : m_fond n'est retire qu'une fois (volume net du risque)", {
  u <- vr_ugf_l3a(volume_m3_ha = 46)
  mo <- vr_mortalite(m_fond = 0.0010, m_cata = 0.0016)
  r <- suppressWarnings(temps_rotation_capital(u, mortalite = mo,
        production = list(central = 0.8, bas = 0.6, haut = 1, nature = "mesuree")))
  expect_equal(r$m_fond, 0.0010)
  expect_equal(r$vol$net_fond$central, 46 / (0.8 - 0.001 * 46), tolerance = 1e-9)
})

test_that("rotation : plusieurs UGF refusees, sans production -> NA nomme, jamais d'erreur", {
  u2 <- rbind(vr_ugf_l3a(), vr_ugf_l3a())
  expect_error(temps_rotation_capital(u2), class = "nemeton_vr_rotation_ugf")
  r <- suppressWarnings(temps_rotation_capital(vr_ugf_l3a()))
  expect_true(is.na(r$vol$brut$central))
  expect_identical(r$vol$brut$raison, "production_absente")
  expect_identical(r$statut, "indicatif")
})

test_that("rotation D43 : prix de classe = moyenne par qualite ponderee par les volumes", {
  g <- vr_g(c(`40` = 0.4, `45` = 0.3))
  p <- vr_prix_l2a()
  a <- transform(p, qualite = "A", prix_eur_m3 = prix_eur_m3 + 10, volume_m3 = 30)
  b <- transform(p, qualite = "B", prix_eur_m3 = prix_eur_m3 - 10, volume_m3 = 10)
  r <- suppressWarnings(temps_rotation_capital(vr_prod(g = g), accroissement_diametre = g, mercuriale = rbind(a, b)))
  expect_equal(r$prix_classe$prix_eur_m3[r$prix_classe$classe_diametre_cm == 40], 70 + 10 * 0.75 - 10 * 0.25)
})
