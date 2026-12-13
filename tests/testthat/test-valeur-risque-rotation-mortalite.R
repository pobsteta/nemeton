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
  expect_gt(nrow(m), 0)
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

# --- D101 : le prix de classe pondere change le temps de reference ------------------------------------
# Deux qualites, volumes 90/10 : classe 40 : A 1000 / B 10 -> 0,9 x 1000 + 0,1 x 10 = 901 ;
# classe 45 : A 1200 / B 20 -> 1082 ; classe 50 : A 1300 / B 30 -> 1173 (calcul a la main).
# T_val_ref attendu = Vc_t1 / delta_ref de production_valeur() appele directement avec ces prix de classe.
merc_deux_qualites <- function() {
  mk <- function(q, p, v) data.frame(essence = "CHSE", classe_diametre_cm = c(40, 45, 50), prix_eur_m3 = p,
                                     annee_prix = 2025L, qualite = q, volume_m3 = v, stringsAsFactors = FALSE)
  rbind(mk("A", c(1000, 1200, 1300), 90), mk("B", c(10, 20, 30), 10))
}
pa_l2a <- function() list(inventaire_t1 = vr_t1_l2a(), tarif_volume = vr_tarif(), deflateur = vr_deflateur_plat())

test_that("D101 : le prix de classe pondere par les volumes change T_val_ref (valeur a la main)", {
  g <- g_ok()
  px <- data.frame(essence = "CHSE", classe_diametre_cm = c(40, 45, 50), prix_eur_m3 = c(901, 1082, 1173),
                   annee_prix = 2025L, stringsAsFactors = FALSE)
  direct <- vr_prod(g = g, prix = px)
  attendu <- direct$taux_fonctionnement$vc_eur_ha / direct$production$delta_eur_ha_an
  r <- rotc(vr_prod(g = g), accroissement_diametre = g, mercuriale = merc_deux_qualites(),
            production_args = pa_l2a())
  expect_equal(r$val$reference$central, attendu, tolerance = 1e-9)
  expect_equal(r$prix_classe$prix_eur_m3, c(901, 1082, 1173))
  recu <- 3540 / 121.36813                                   # T avec les prix recus (70, 90, 100)
  expect_gt(abs(r$val$reference$central - recu), 0.5)       # le temps a bien change
})

test_that("D101 : sans production_args, un resultat aux prix differents de la mercuriale -> NA nomme", {
  g <- g_ok()
  r <- rotc(vr_prod(g = g), accroissement_diametre = g, mercuriale = merc_deux_qualites())
  expect_true(is.na(r$val$reference$central))
  expect_identical(r$val$reference$raison, "prix_mercuriale_differents")
})

test_that("D101 : mercuriale avec qualite mais sans classe -> raison nommee", {
  m <- merc_deux_qualites(); m$classe_diametre_cm <- NULL
  r <- rotc(vr_prod(g = g_ok()), accroissement_diametre = g_ok(), mercuriale = m)
  expect_identical(r$val$reference$raison, "mercuriale_colonnes_absentes")
})

test_that("D101 : data frame + production_args recalcule delta et Vc_t1 au prix de classe", {
  g <- g_ok()
  u <- vr_ugf_l3a(mode_delta = "reference")
  r <- rotc(u, accroissement_diametre = g, mercuriale = merc_deux_qualites(), production_args = pa_l2a())
  px <- data.frame(essence = "CHSE", classe_diametre_cm = c(40, 45, 50), prix_eur_m3 = c(901, 1082, 1173), annee_prix = 2025L)
  d <- vr_prod(g = g, prix = px)
  expect_equal(r$val$reference$central, d$taux_fonctionnement$vc_eur_ha / d$production$delta_eur_ha_an, tolerance = 1e-9)
})

# --- D102 : mode p4 = tous les aleas ---------------------------------------------------------------
test_that("D102 : mode p4 retire tous les aleas (abroutissement compris), aleas_rotation ignore", {
  u <- vr_ugf_l3a(mode_delta = "p4", gain = 300, capital = 10000, R = c(80, 50, 60, 50))
  p4 <- suppressWarnings(indicateur_p4_rendement_net(u))
  attendu <- 1 / (p4$p4_rendement_brut - p4$p4_pertes_attendues)
  expect_equal(rotc(u)$val$net$central, attendu, tolerance = 1e-9)
  expect_equal(rotc(u, aleas_rotation = "incendie")$val$net$central, attendu, tolerance = 1e-9)
  # en mode reference, l'abroutissement reste exclu par defaut : T plus court qu'en p4 a pertes egales
  ur <- vr_ugf_l3a(mode_delta = "reference", R = c(80, 50, 60, 50))
  expect_equal(rotc(ur)$val$net$central, rotc(ur, aleas_rotation = c("incendie", "tempete", "secheresse_sanitaire"))$val$net$central)
})

test_that("D101 : production_args a deux inventaires -> delta de reference lu dans `reference`", {
  g <- g_ok()
  pa <- c(pa_l2a(), list(inventaire_t0 = vr_t0_l2a(), flux = vr_paquet_t5()))
  u <- vr_ugf_l3a(mode_delta = "reference")
  r <- rotc(u, accroissement_diametre = g, mercuriale = merc_deux_qualites(), production_args = pa)
  expect_true(is.finite(r$val$reference$central))
  expect_gt(r$val$reference$central, 0)
})

test_that("D101 : resultat sans prix lisibles -> prix_mercuriale_differents, jamais d'erreur", {
  faux <- list(mode = "reference", production = list(delta_eur_ha_an = 100), taux_fonctionnement = list(vc_eur_ha = 3000),
               prix = NULL, indicatif_raisons = character())
  r <- rotc(faux, accroissement_diametre = g_ok(), mercuriale = merc_b())
  expect_identical(r$val$reference$raison, "prix_mercuriale_differents")
})
