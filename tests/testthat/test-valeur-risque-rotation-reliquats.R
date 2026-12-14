# Mission 255 : reliquats de la mission 252 (D103, D104) et gardes de .vr_rot_delta_reference().
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)

# Les fixtures de test-valeur-risque-rotation-mortalite.R sont reprises (meme grille, memes prix).
mortalite_reelle <- function() {
  ar <- rbind(
    vr_placettes_vivantes(4, "A11", "A", prefixe = "R"),
    vr_arbres_t7(),
    vr_placettes_vivantes(4, "B22", "B", prefixe = "S"))
  ar$CAMPAGNE <- "2020"
  suppressWarnings(ifn_mortalite(arbres = ar, min_plac = 1, campagne = 2020, campagne_ref = 2020))
}
g_ok <- function() vr_g(c(`40` = 0.4, `45` = 0.3))
rotc <- function(...) suppressWarnings(temps_rotation_capital(...))
merc_deux_qualites <- function(vol = c(90, 10)) {
  mk <- function(q, p, v) data.frame(essence = "CHSE", classe_diametre_cm = c(40, 45, 50), prix_eur_m3 = p,
                                     annee_prix = 2025L, qualite = q, volume_m3 = v, stringsAsFactors = FALSE)
  rbind(mk("A", c(1000, 1200, 1300), vol[1]), mk("B", c(10, 20, 30), vol[2]))
}
pa_l2a <- function() list(inventaire_t1 = vr_t1_l2a(), tarif_volume = vr_tarif(), deflateur = vr_deflateur_plat())

test_that("D103 : UGF au format P4 + mercuriale par qualite sans production_args -> T_val_ref rendu, raison nommee", {
  u <- vr_ugf_l3a(mode_delta = "reference")
  r <- rotc(u, accroissement_diametre = g_ok(), mercuriale = merc_deux_qualites())
  expect_false(is.na(r$val$reference$central))
  expect_equal(r$val$reference$central, u$capital / u$gain_valeur, tolerance = 1e-9)
  expect_true("prix_classe_non_applique" %in% r$indicatif_raisons)
  expect_false(is.null(r$prix_classe))
})

test_that("D103 : avec production_args, ou une seule qualite par classe, la raison n'est pas posee", {
  u <- vr_ugf_l3a(mode_delta = "reference")
  r <- rotc(u, accroissement_diametre = g_ok(), mercuriale = merc_deux_qualites(), production_args = pa_l2a())
  expect_false("prix_classe_non_applique" %in% r$indicatif_raisons)
  m <- merc_deux_qualites(); m <- m[m$qualite == "A", ]
  r1 <- rotc(u, accroissement_diametre = g_ok(), mercuriale = m)
  expect_false("prix_classe_non_applique" %in% r1$indicatif_raisons)
})

test_that("D104 : mode p4 + mortalite -> l ne sont pas calees (identique a sans mortalite)", {
  u <- vr_ugf_l3a(mode_delta = "p4", gain = 300, capital = 10000, R = c(80, 50, 60, 50))
  sans <- rotc(u)
  avec <- rotc(u, mortalite = mortalite_reelle())
  expect_equal(avec$val$net, sans$val$net)
  expect_true(is.na(avec$m_fond))
  expect_true(is.na(avec$niveau))
  expect_true("mortalite_ignoree_mode_p4" %in% avec$indicatif_raisons)
  expect_false("mortalite_ignoree_mode_p4" %in% sans$indicatif_raisons)
  # le meme UGF hors mode p4 utilise bien la mortalite : la garde ne desactive pas le calage ailleurs
  ur <- vr_ugf_l3a(mode_delta = "reference", R = c(80, 50, 60, 50))
  expect_false("mortalite_ignoree_mode_p4" %in% rotc(ur, mortalite = mortalite_reelle())$indicatif_raisons)
})

test_that("production_args contenant prix ou accroissement_diametre -> erreur nommee", {
  u <- vr_ugf_l3a(mode_delta = "reference")
  for (nom in c("prix", "accroissement_diametre")) {
    pa <- c(pa_l2a(), setNames(list(NULL), nom))
    expect_error(rotc(u, accroissement_diametre = g_ok(), mercuriale = merc_deux_qualites(), production_args = pa),
                 class = "nemeton_vr_rotation_args")
  }
})

test_that("volumes par qualite tous nuls -> qualite_non_ventilee, aucun prix NA passe a production_valeur()", {
  u <- vr_ugf_l3a(mode_delta = "reference")
  r <- rotc(u, accroissement_diametre = g_ok(), mercuriale = merc_deux_qualites(vol = c(0, 0)),
            production_args = pa_l2a())
  expect_true(is.na(r$val$reference$central))
  expect_identical(r$val$reference$raison, "qualite_non_ventilee")
  expect_null(r$prix_classe)
  g <- g_ok()
  r2 <- rotc(vr_prod(g = g), accroissement_diametre = g, mercuriale = merc_deux_qualites(vol = c(0, 0)))
  expect_identical(r2$val$reference$raison, "qualite_non_ventilee")
})
