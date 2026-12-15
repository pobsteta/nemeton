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

test_that("D104 : mode p4 + mortalite -> ell non cales pour val$net, calage gardé pour m_fond et le volume", {
  u <- vr_ugf_l3a(mode_delta = "p4", gain = 300, capital = 10000, R = c(80, 50, 60, 50), volume_m3_ha = 200, essence = "09")
  prod <- list(central = 6, bas = 5, haut = 7)
  m <- mortalite_reelle()
  sans <- rotc(u, production = prod)
  avec <- rotc(u, production = prod, mortalite = m)
  # temps net en valeur : ell non cales, identique a sans mortalite
  expect_equal(avec$val$net, sans$val$net)
  expect_true("mortalite_ignoree_mode_p4" %in% avec$indicatif_raisons)
  expect_false("mortalite_ignoree_mode_p4" %in% sans$indicatif_raisons)
  # volume : m_fond et niveau du calage, retires une fois (valeur chiffree)
  expect_false(is.na(avec$m_fond))
  expect_false(is.na(avec$niveau))
  expect_false("ifn_mortalite_absente" %in% avec$indicatif_raisons)
  # D121 : mode p4 = croissance non issue d une reference, m_fond n est plus retire du volume
  expect_equal(avec$vol$net_fond$central, 200 / 6, tolerance = 1e-9)
  expect_true("mortalite_fond_non_retiree_croissance_mesuree" %in% avec$indicatif_raisons)
  expect_equal(sans$vol$net_fond$central, sans$vol$brut$central)
  # hors mode p4 la garde n'est pas posee
  ur <- vr_ugf_l3a(mode_delta = "reference", R = c(80, 50, 60, 50))
  expect_false("mortalite_ignoree_mode_p4" %in% rotc(ur, mortalite = m)$indicatif_raisons)
})

test_that("D103 : pas de raison quand T_val_ref est deja NA (mode non reference)", {
  u <- vr_ugf_l3a(mode_delta = "p4", gain = 300, capital = 10000)
  r <- rotc(u, accroissement_diametre = g_ok(), mercuriale = merc_deux_qualites())
  expect_true(is.na(r$val$reference$central))
  expect_false("prix_classe_non_applique" %in% r$indicatif_raisons)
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

# --- Mission 264 : reliquats du lot 3 (relecture de 255) ---------------------------------------------------
test_that("volume en mode reference (D121) : valeur chiffree avec m_fond fixe (0,001), sans recopier la formule de la fonction", {
  u <- vr_ugf_l3a(mode_delta = "reference", gain = 300, capital = 10000, volume_m3_ha = 200)   # D121 : reference seul
  r <- rotc(u, production = list(central = 6, bas = 5, haut = 7), mortalite = vr_mortalite(m_fond = 0.0010, m_cata = 0.0016))
  expect_equal(r$m_fond, 0.001)
  expect_equal(r$vol$brut$central, 200 / 6, tolerance = 1e-9)          # 33,3333 ans
  expect_equal(r$vol$net_fond$central, 200 / 5.8, tolerance = 1e-9)    # 6 - 0,001 x 200 = 5,8 : 34,4828 ans
  expect_equal(round(r$vol$net_fond$central, 4), 34.4828)
})

test_that("D103 : la garde ne se pose qu'en mode reference, avec delta et capital, sans production_args", {
  m2 <- merc_deux_qualites()
  # reference, mais delta absent : T_val_ref est NA, pas de raison
  u <- vr_ugf_l3a(mode_delta = "reference"); u$gain_valeur <- NA_real_
  r <- rotc(u, accroissement_diametre = g_ok(), mercuriale = m2)
  expect_false("prix_classe_non_applique" %in% r$indicatif_raisons)
  # mode mesure : pas de raison non plus
  um <- vr_ugf_l3a(mode_delta = "mesure_avec_sinistres", capital_moyen = 3110)
  expect_false("prix_classe_non_applique" %in% rotc(um, accroissement_diametre = g_ok(), mercuriale = m2)$indicatif_raisons)
  # reference complete : la raison est posee (temoin)
  ur <- vr_ugf_l3a(mode_delta = "reference")
  expect_true("prix_classe_non_applique" %in% rotc(ur, accroissement_diametre = g_ok(), mercuriale = m2)$indicatif_raisons)
})
