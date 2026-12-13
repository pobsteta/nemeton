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

# --- Cas limites et arguments (couverture par comportement) ---------------------------------------
merc_b <- function() { p <- vr_prix_l2a(); p$qualite <- "B"; p }
g_ok <- function() vr_g(c(`40` = 0.4, `45` = 0.3))
rotc <- function(...) suppressWarnings(temps_rotation_capital(...))

test_that("rotation : parametres en liste ou en chemin, aleas_rotation reglable", {
  u <- vr_ugf_l3a(mode_delta = "reference")
  fichier <- system.file("extdata", "vr_risque_parametres.yml", package = "nemeton")
  expect_equal(rotc(u, parametres = fichier)$val$net$central, rotc(u)$val$net$central)
  r <- rotc(u, parametres = list(aleas_rotation = list("incendie")))
  expect_identical(r$aleas_rotation, "incendie")
  expect_lt(r$val$net$central, rotc(u)$val$net$central)    # moins d'aleas retires : T plus court
})

test_that("rotation : ugf d'un type inconnu -> erreur nommee", {
  expect_error(temps_rotation_capital(list(a = 1)), class = "nemeton_vr_rotation_ugf")
  expect_error(temps_rotation_capital(42), class = "nemeton_vr_rotation_ugf")
})

test_that("rotation : entree production_valeur() en mode mesure, sans mercuriale -> reference NA nommee", {
  mes <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5())
  r <- rotc(mes, accroissement_diametre = g_ok(), mercuriale = merc_b())
  expect_identical(r$val$reference$raison, "delta_reference_absent")
  expect_identical(r$val$net$raison, "ugf_sans_risque")
  expect_true("ugf_sans_risque" %in% r$indicatif_raisons)
  expect_equal(r$prix_classe$prix_eur_m3[r$prix_classe$classe_diametre_cm == 40], 70)
})

test_that("rotation : production par prod_ifn sans bornes -> bornes egales au central", {
  u <- vr_ugf_l3a(volume_m3_ha = 46)
  r <- rotc(u, prod_ifn = list(production_m3_ha_an = 0.8))
  expect_equal(r$vol$brut$bas, r$vol$brut$haut)
  expect_equal(r$vol$brut$central, 57.5)
  r2 <- rotc(u, production = list(central = NA_real_))
  expect_identical(r2$vol$brut$raison, "production_absente")
})

test_that("rotation : volume absent ou nul -> volume_absent", {
  r <- rotc(vr_ugf_l3a(), production = list(central = 0.8))
  expect_identical(r$vol$brut$raison, "volume_absent")
})

test_that("rotation : production insuffisante pour la mortalite -> rotation_infinie en volume", {
  u <- vr_ugf_l3a(volume_m3_ha = 46)
  r <- rotc(u, production = list(central = 0.01), mortalite = vr_mortalite(m_fond = 0.0010))
  expect_identical(r$vol$net_fond$raison, "rotation_infinie")
  expect_true(is.na(r$vol$net_fond$central))
})

test_that("rotation : donnees de valeur manquantes -> NA nommes, jamais d'erreur", {
  u <- vr_ugf_l3a(mode_delta = "reference", gain = NA_real_)
  r <- rotc(u, accroissement_diametre = g_ok(), mercuriale = merc_b())
  expect_identical(r$val$reference$raison, "donnee_absente")
  expect_identical(r$val$net$raison, "donnee_absente")
  um <- vr_ugf_l3a(mode_delta = "mesure_avec_sinistres", capital_moyen = NA_real_)
  expect_identical(rotc(um)$val$mesure$raison, "donnee_absente")
  up <- vr_ugf_l3a(mode_delta = "p4", gain = NA_real_)
  expect_identical(rotc(up)$val$net$raison, "donnee_absente")
})

test_that("rotation : mode non reference avec table et mercuriale -> reference non calculable ; table saine -> raison", {
  u <- vr_ugf_l3a(mode_delta = "mesure_avec_sinistres", capital_moyen = 3110)
  g <- g_ok(); g$source <- "IFN, arbres sains"
  g$source <- "IFN, arbres sains"
  r <- rotc(u, accroissement_diametre = g, mercuriale = merc_b())
  expect_identical(r$val$reference$raison, "delta_reference_absent")
  ur <- vr_ugf_l3a(mode_delta = "reference")
  r2 <- rotc(ur, accroissement_diametre = g, mercuriale = merc_b())
  expect_true("accroissement_sains_borne_haute" %in% r2$indicatif_raisons)
  expect_equal(r2$val$reference$central, 3540 / 121.36813, tolerance = 1e-6)
})

test_that("rotation : mercuriale sans colonne de prix -> pas de prix de classe", {
  expect_null(.vr_prix_classe_qualite(data.frame(essence = "CHSE", qualite = "B")))
  expect_null(.vr_prix_classe_qualite(NULL))
})

test_that("rotation : score de risque absent -> volume net du risque NA donnee_absente (pas rotation_infinie)", {
  u <- vr_ugf_l3a(volume_m3_ha = 46, R = c(NA, 50, 60, 100))
  r <- rotc(u, production = list(central = 0.8, bas = 0.6, haut = 1))
  expect_identical(r$vol$net_risque$raison, "donnee_absente")
  expect_equal(r$vol$brut$central, 57.5)
})
