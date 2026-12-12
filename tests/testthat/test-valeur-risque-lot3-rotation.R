# Spec 076 lot 3 (mission 239, rôle testeur) : temps de rotation du capital. L3-T16 à T20, T29.
# Rouge attendu : sautés tant que temps_rotation_capital() n'existe pas. Interface : INTERFACE-lot3.md § 6.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)   # expect_warning(class =) / expect_error(class =) exigent : la classe doit etre levee

rot <- function(ugf = vr_ugf_l3a(), ...) suppressWarnings(temps_rotation_capital(ugf, ...))
central <- function(x) x$central

test_that("L3-T16 : T_vol brut, net de la mortalite de fond, fourchette (V = 46, P = 0,8)", {
  skip_si_absent("temps_rotation_capital")
  u <- vr_ugf_l3a(volume_m3_ha = 46)
  r <- rot(u, production = list(central = 0.8, bas = 0.6, haut = 1.0, nature = "mesuree"),
           mortalite = vr_mortalite(m_fond = 0.0010, m_cata = 0.0016))
  expect_equal(central(r$vol$brut), 57.5, tolerance = 1e-9)
  expect_equal(central(r$vol$net_fond), 46 / 0.754, tolerance = 1e-9)             # 61,0080
  expect_equal(r$vol$net_fond$bas, 46 / (1.0 - 0.046), tolerance = 1e-9)           # 48,2180
  expect_equal(r$vol$net_fond$haut, 46 / (0.6 - 0.046), tolerance = 1e-9)          # 83,0325
  expect_equal(r$vol$brut$bas, 46 / 1.0, tolerance = 1e-9)
  expect_equal(r$vol$brut$haut, 46 / 0.6, tolerance = 1e-9)
})

test_that("L3-T16 : T_net_vol net du risque (sum ell_a,u = 0,00302545) ; synthetique -> indicatif", {
  skip_si_absent("temps_rotation_capital")
  u <- vr_ugf_l3a(volume_m3_ha = 46)
  r <- rot(u, production = list(central = 0.8, bas = 0.6, haut = 1.0, nature = "synthetique"),
           mortalite = vr_mortalite(m_fond = 0.0010, m_cata = 0.0016))
  expect_equal(central(r$vol$net_risque), 46 / (0.8 - 0.046 - 0.00302545 * 46), tolerance = 1e-6)   # 74,8175
  expect_identical(r$statut, "indicatif")
  expect_true("production_synthetique" %in% r$indicatif_raisons)
})

# --- L3-T17 : T_val de reference (mercuriale injectee) ----------------------
ref_l2a <- function() vr_prod(g = vr_g(c(`40` = 0.4, `45` = 0.3)))
merc_unique <- function() { p <- vr_prix_l2a(); p$qualite <- "B"; p }

test_that("L3-T17 : une seule qualite -> delta de reference 121,36813 et T = 29,1675 ans", {
  skip_si_absent("temps_rotation_capital", "production_valeur")
  r <- rot(ref_l2a(), accroissement_diametre = vr_g(c(`40` = 0.4, `45` = 0.3)), mercuriale = merc_unique())
  expect_equal(central(r$val$reference), 3540 / 121.36813, tolerance = 1e-6)
  expect_equal(central(r$val$reference), 29.1675, tolerance = 1e-4)
})

test_that("L3-T17 : deux qualites sans volumes par qualite -> NA, qualite_non_ventilee", {
  skip_si_absent("temps_rotation_capital", "production_valeur")
  m <- rbind(merc_unique(), transform(merc_unique(), qualite = "A", prix_eur_m3 = prix_eur_m3 + 20))
  r <- rot(ref_l2a(), accroissement_diametre = vr_g(c(`40` = 0.4, `45` = 0.3)), mercuriale = m)
  expect_true(is.na(central(r$val$reference)))
  expect_identical(r$val$reference$raison, "qualite_non_ventilee")
})

test_that("L3-T17 : deux qualites avec volumes -> prix de classe = moyenne ponderee par les volumes", {
  skip_si_absent("temps_rotation_capital", "production_valeur")
  a <- transform(merc_unique(), qualite = "A", prix_eur_m3 = prix_eur_m3 + 10, volume_m3 = 50)
  b <- transform(merc_unique(), qualite = "B", prix_eur_m3 = prix_eur_m3 - 10, volume_m3 = 50)
  r <- rot(ref_l2a(), accroissement_diametre = vr_g(c(`40` = 0.4, `45` = 0.3)), mercuriale = rbind(a, b))
  expect_equal(central(r$val$reference), 29.1675, tolerance = 1e-4)    # moyenne 50/50 = prix de la qualite unique
})

test_that("L3-T17 : grille FFB seule (sans qualite) -> NA", {
  skip_si_absent("temps_rotation_capital", "production_valeur")
  ffb <- transform(vr_prix_l2a(), source = "reference_ffb")      # grille de reference FFB : par classe, sans qualite
  r <- rot(ref_l2a(), accroissement_diametre = vr_g(c(`40` = 0.4, `45` = 0.3)), mercuriale = ffb)
  expect_true(is.na(central(r$val$reference)))
  expect_identical(r$val$reference$raison, "mercuriale_classe_qualite_absente")   # meme raison que « classe sans qualite »
})

test_that("L3-T17 : sans mercuriale classe x qualite, ou sans table -> NA et raison nommee", {
  skip_si_absent("temps_rotation_capital", "production_valeur")
  g <- vr_g(c(`40` = 0.4, `45` = 0.3))
  r1 <- rot(ref_l2a(), accroissement_diametre = g, mercuriale = vr_prix_l2a())     # classes sans qualite
  expect_true(is.na(central(r1$val$reference)))
  expect_identical(r1$val$reference$raison, "mercuriale_classe_qualite_absente")
  r2 <- rot(vr_prod(), accroissement_diametre = NULL, mercuriale = merc_unique())
  expect_true(is.na(central(r2$val$reference)))
  expect_identical(r2$val$reference$raison, "table_accroissement_absente")
})

# --- L3-T18 : T_net par mode de delta ---------------------------------------
test_that("L3-T18 (a) : reference, m_fond + calés (R de l'UGF) + incendie : T = 33,0477 ans", {
  skip_si_absent("temps_rotation_capital")
  r <- rot(vr_ugf_l3a(mode_delta = "reference"), mortalite = vr_mortalite(m_fond = 0.0010, m_cata = 0.0016))
  expect_equal(central(r$val$net), 3540 / (121.36813 - 14.25011), tolerance = 1e-6)
  expect_equal(central(r$val$net), 33.0477, tolerance = 1e-4)
})

ugf_mesure <- function(mode, gain) vr_ugf_l3a(mode_delta = mode, gain = gain, capital_moyen = 3110)
test_that("L3-T18 (b) : mesure avec sinistres, calé (pas de m_fond retire) : T_net = 11,0508 ; brut 10,6933", {
  skip_si_absent("temps_rotation_capital")
  r <- rot(ugf_mesure("mesure_avec_sinistres", 290.8371), mortalite = vr_mortalite(m_fond = 0.0010, m_cata = 0.0016))
  expect_equal(central(r$val$mesure), 3110 / 290.8371, tolerance = 1e-6)           # 10,6933
  expect_equal(central(r$val$net), 3110 / (290.8371 - 9.40916), tolerance = 1e-5)   # 11,0508
})

test_that("L3-T18 (b') : mesure avec sinistres, non calé (sum ell = 0,0114) : 12,1778", {
  skip_si_absent("temps_rotation_capital")
  r <- rot(ugf_mesure("mesure_avec_sinistres", 290.8371))
  expect_equal(central(r$val$net), 3110 / (290.8371 - 0.0114 * 3110), tolerance = 1e-6)
})

test_that("L3-T18 (c) : mesure sans sinistres : central prudent 15,2076, borne favorable 14,5387", {
  skip_si_absent("temps_rotation_capital")
  r <- rot(ugf_mesure("mesure_sans_sinistres", 213.9122), mortalite = vr_mortalite(m_fond = 0.0010, m_cata = 0.0016))
  expect_equal(central(r$val$net), 3110 / (213.9122 - 9.40916), tolerance = 1e-5)   # 15,2076
  expect_equal(min(r$val$net$bas, r$val$net$haut, na.rm = TRUE), 3110 / 213.9122, tolerance = 1e-6)   # 14,5387
  expect_true("pertes_catastrophiques_dans_delta" %in% r$indicatif_raisons)
})

test_that("L3-T18 (d) : reference sans m (IFN absent) : tous les ell de P4, T = 43,6972, indicatif", {
  skip_si_absent("temps_rotation_capital")
  r <- rot(vr_ugf_l3a(mode_delta = "reference"), mortalite = NULL)
  expect_equal(central(r$val$net), 3540 / (121.36813 - 40.356), tolerance = 1e-6)
  expect_identical(r$statut, "indicatif")
  expect_true("ifn_mortalite_absente" %in% r$indicatif_raisons)
})

test_that("L3-T18 (e) / T19 : mode p4 : T = 1 / (p4_rendement_brut - p4_pertes_attendues)", {
  skip_si_absent("temps_rotation_capital", "indicateur_p4_rendement_net")
  u <- vr_ugf_l3a(mode_delta = "p4", gain = 300, capital = 10000)
  p4 <- suppressWarnings(indicateur_p4_rendement_net(u))
  r <- rot(u)
  expect_equal(central(r$val$net), 1 / (p4$p4_rendement_brut - p4$p4_pertes_attendues), tolerance = 1e-9)
})

test_that("L3-T19 : abroutissement (R4 = 50 : d = 0,05, ell = 0,001) exclu par defaut, inclus sur demande", {
  skip_si_absent("temps_rotation_capital", "risque_valeur")
  u <- vr_ugf_l3a(R = c(80, 50, 60, 50), mode_delta = "reference")
  m <- vr_mortalite(m_fond = 0.0010, m_cata = 0.0016)
  expect_equal(suppressWarnings(risque_valeur(u, taux_proprietaire = 0.02))$ell$central[["abroutissement"]],
               0.001, tolerance = 1e-12)
  defaut <- rot(u, mortalite = m)
  expect_equal(central(defaut$val$net), 33.0477, tolerance = 1e-4)
  avec <- rot(u, mortalite = m, aleas_rotation = c("incendie", "tempete", "secheresse_sanitaire", "abroutissement"))
  expect_equal(central(avec$val$net), 3540 / (121.36813 - 17.79011), tolerance = 1e-6)   # 34,1771
})

test_that("L3-T20 : delta <= pertes retirees -> NA, rotation_infinie (jamais negatif ni infini)", {
  skip_si_absent("temps_rotation_capital")
  r <- rot(vr_ugf_l3a(mode_delta = "reference", gain = 10), mortalite = vr_mortalite())
  expect_true(is.na(central(r$val$net)))
  expect_identical(r$val$net$raison, "rotation_infinie")
  expect_false(is.infinite(central(r$val$net)))
})

test_that("L3-T29 : T_val mesure = Vc_moyen / delta = 14,5387 ans = 1 / taux de fonctionnement", {
  skip_si_absent("temps_rotation_capital", "production_valeur")
  mes <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5())
  r <- rot(mes)
  expect_equal(central(r$val$mesure), 3110 / 213.9122, tolerance = 1e-6)
  expect_equal(central(r$val$mesure), 14.5387, tolerance = 1e-4)
})

test_that("L3-T29 : un seul inventaire (meme avec table) -> NA, second_inventaire_absent", {
  skip_si_absent("temps_rotation_capital", "production_valeur")
  r <- rot(ref_l2a(), accroissement_diametre = vr_g(c(`40` = 0.4, `45` = 0.3)))
  expect_true(is.na(central(r$val$mesure)))
  expect_identical(r$val$mesure$raison, "second_inventaire_absent")
})
