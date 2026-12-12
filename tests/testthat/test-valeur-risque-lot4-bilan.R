# Spec 076 lot 4 (mission 243, rôle testeur) : bilan élargi (carbone, prix, biodiversité) et absence de chiffre en dur.
# L4-T20 à T23. Rouge attendu : sautés tant que bilan_elargi() n'existe pas. Interface : INTERFACE-lot4.md § 6.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

elargi <- function(volumes = vr_volumes_l4(), prix = 50, biodiversite = NULL, bilan = vr_bilan_l4()) {
  suppressWarnings(bilan_elargi(bilan, volumes = volumes, biodiversite = biodiversite, prix_carbone = prix))
}

test_that("L4-T20 : delta C = 2,925 tC/ha => 29,25 tC => 107,25 tCO2 => 5 362,50 EUR (1 787,50 par an)", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  c <- elargi()$carbone
  expect_equal(c$dC_tC_ha, 10 * 0.45 * 1.3 * 0.5, tolerance = 1e-9)               # 2,925
  expect_equal(c$dC_tC, 29.25, tolerance = 1e-9)
  expect_equal(c$dC_tCO2, 107.25, tolerance = 1e-9)
  expect_equal(c$valeur_carbone_eur, 5362.50, tolerance = 1e-9)
  expect_equal(c$valeur_par_an_eur, 1787.50, tolerance = 1e-9)
  # fraction du GIEC 0,47 en controle : 100,82 tCO2, ecart rendu
  expect_equal(c$controle_fraction$dC_tCO2, 107.25 * 0.47 / 0.50, tolerance = 1e-9)
  expect_equal(c$controle_fraction$dC_tCO2, 100.82, tolerance = 1e-2)
  expect_false(is.null(c$controle_fraction$ecart))
})

test_that("L4-T20 : la liste des sinistres de la periode ne change pas delta C (au bit pres)", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  a <- elargi()$carbone
  v <- vr_volumes_l4(); v$sinistres <- vr_sinistre(volume = 50)
  b <- elargi(volumes = v)$carbone
  expect_identical(b$dC_tC, a$dC_tC)
  expect_identical(b$dC_tCO2, a$dC_tCO2)
  expect_identical(b$valeur_carbone_eur, a$valeur_carbone_eur)
})

test_that("L4-T20 : un seul inventaire : delta C NA, stock 58,5 tC/ha sans euros, controle IGN 0,7222", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  r <- elargi(volumes = vr_volumes_l4(v1 = NULL))
  c <- r$carbone
  expect_true(is.na(c$dC_tC))
  expect_true("second_inventaire_absent" %in% c(r$indicatif_raisons, c$raisons))
  expect_equal(c$C_t0_tC_ha, 200 * 0.45 * 1.3 * 0.5, tolerance = 1e-9)             # 58,5
  expect_true(is.na(c$valeur_carbone_eur))
  expect_false("stock_valeur" %in% names(c))
  expect_false(any(grepl("C1", names(c))))
  expect_equal(c$controle_ign$rapport, 58.5 / 81, tolerance = 1e-9)                 # 0,7222, jamais bloquant
  expect_equal(c$controle_ign$rapport, 0.7222, tolerance = 1e-4)
  expect_false(is.null(c$reservoirs_exclus))                                         # 55 % de l'ecosysteme (D77)
})

test_that("L4-T20 : valeur au prix par defaut (edition 2025, annee 2025, 256 EUR2023) avant deflateur", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  c <- elargi(prix = NULL)$carbone
  expect_equal(c$prix$valeur_edition, 256, tolerance = 1e-9)
  expect_equal(c$dC_tCO2 * c$prix$valeur_edition, 27456, tolerance = 1e-6)          # 107,25 x 256, euros 2023
  expect_identical(c$prix$edition, "fs_2025")
  expect_equal(c$prix$euros_annee, 2023)
})

test_that("L4-T21 : prix injecte 100 : valeur 10 725 (lineaire) ; prix < 0 : erreur", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  expect_equal(elargi(prix = 100)$carbone$valeur_carbone_eur, 10725, tolerance = 1e-9)
  expect_error(elargi(prix = -1), class = "nemeton_vr_prix_invalide")
  # delta C negatif => valeur negative
  expect_lt(elargi(volumes = vr_volumes_l4(v0 = 210, v1 = 200), prix = 50)$carbone$valeur_carbone_eur, 0)
})

prix_de <- function(edition, annee) {
  r <- elargi(prix = list(edition = edition, annee = annee))
  list(valeur = r$carbone$prix$valeur_edition, raisons = c(r$indicatif_raisons, r$carbone$raisons))
}

test_that("L4-T21 : edition de mars 2025 : formule 256 x 1,032^(annee - 2025), constante apres 2060", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  expect_equal(prix_de("fs_2025", 2025)$valeur, 256, tolerance = 1e-9)
  expect_equal(prix_de("fs_2025", 2030)$valeur, 256 * 1.032^5, tolerance = 1e-9)    # 299,6667, pas 300
  expect_equal(prix_de("fs_2025", 2050)$valeur, 562.6423, tolerance = 1e-4)
  expect_equal(prix_de("fs_2025", 2060)$valeur, 770.9556, tolerance = 1e-4)
  expect_equal(prix_de("fs_2025", 2070)$valeur, 770.9556, tolerance = 1e-4)
  expect_true("annee_hors_trajectoire" %in% prix_de("fs_2025", 2024)$raisons)
  expect_true(is.na(prix_de("fs_2025", 2024)$valeur))
  # points publies, tolerance 0,15 % (et non 0,1 % : l'ecart de 2030 est de 0,111 %)
  pub <- c(`2030` = 300, `2050` = 563, `2060` = 771.3)
  for (a in names(pub))
    expect_lt(abs(prix_de("fs_2025", as.integer(a))$valeur - pub[[a]]) / pub[[a]], 0.0015)
  expect_equal(abs(prix_de("fs_2025", 2030)$valeur - 300) / 300, 0.001111, tolerance = 1e-3)
})

test_that("L4-T21 : edition de fevrier 2019 (alternative) : 54, 168,3333, 250, 375, 500, 622,495, 775", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  v <- function(a) prix_de("fs_2019", a)$valeur
  expect_equal(c(v(2018), v(2030), v(2040), v(2050)), c(54, 250, 500, 775), tolerance = 1e-9)
  expect_equal(v(2025), 54 + 196 * 7 / 12, tolerance = 1e-9)                         # 168,3333 (rattrapage lineaire)
  expect_equal(v(2035), 375, tolerance = 1e-9)                                       # hypothese lineaire, dite
  expect_equal(v(2045), 500 * (775 / 500)^(5 / 10), tolerance = 1e-9)               # geometrique : 622,495
  expect_equal(v(2045), 622.4950, tolerance = 1e-4)
  expect_false(isTRUE(all.equal(v(2045), 637.5, tolerance = 1e-3)))                 # pas la lecture lineaire
  expect_true("annee_hors_trajectoire" %in% prix_de("fs_2019", 2060)$raisons)
  expect_true("annee_hors_trajectoire" %in% prix_de("fs_2019", 2017)$raisons)
})

test_that("L4-T21 : trois references affichees, defaut = valeur de l'action pour le climat, conversion dite", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  r <- elargi(prix = NULL)$carbone
  expect_equal(r$references$lbc$valeur, 35)
  expect_equal(r$references$lbc$plage_forestiere, c(20, 70))
  expect_equal(r$references$eu_ets$valeur, 82.65)
  expect_identical(as.character(r$references$eu_ets$date), "2026-12-11")
  expect_true(nzchar(r$prix$source))
  expect_true(nzchar(r$prix$conversion))                                             # « choix de modelisation »
  # comparaison en euros comparables : 250 EURO2018 = 279 EURO2023 contre 300 (-7 %)
  expect_equal(r$comparaison_editions[["2030"]]$fs_2019_euros_2023, 279)
  expect_equal(r$comparaison_editions[["2030"]]$fs_2025, 300)
})

test_that("L4-T22 : biodiversite en deux groupes, jamais fondus, aucun euro, aucune colonne total", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  b <- elargi(biodiversite = vr_biodiv_l4())$biodiversite
  expect_true(all(c("B1", "N1", "N2") %in% b$contexte$indicateur))
  expect_true(all(c("B2", "B3", "N3", "B5") %in% b$sensibles$indicateur))
  expect_false(any(c("B1", "N1", "N2") %in% b$sensibles$indicateur))
  expect_false(any(c("B2", "B3", "N3", "B5") %in% b$contexte$indicateur))
  expect_true("lidar_sous_echantillonne" %in% b$sensibles$raison[b$sensibles$indicateur == "B5"])
  for (i in c("B4", "N5"))
    expect_true("proxy_teledetection" %in% b$contexte$raison[b$contexte$indicateur == i])
  for (g in list(b$sensibles, b$contexte)) {
    expect_false(any(grepl("total|eur|euro", names(g), ignore.case = TRUE)))
  }
  expect_false(any(grepl("total", names(b), ignore.case = TRUE)))
  expect_match(b$message, "pas monétisée|pas monetisee")
})

test_that("L4-T22 : methode differente a t0 et t1 : difference NA, methode_differente ; absent : indicateur_absent", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  b <- elargi(biodiversite = vr_biodiv_l4(methode_t1_b2 = "s2"))$biodiversite
  l <- b$sensibles[b$sensibles$indicateur == "B2", ]
  expect_true(is.na(l$difference))
  expect_true("methode_differente" %in% l$raison)
  m <- b$sensibles[b$sensibles$indicateur == "B3", ]                                 # meme methode : difference rendue
  expect_equal(m$difference, -0.05, tolerance = 1e-9)
  bd <- vr_biodiv_l4(); bd <- bd[bd$indicateur != "N3", ]
  expect_true("indicateur_absent" %in% elargi(biodiversite = bd)$biodiversite$sensibles$raison)
})

test_that("L4-T22 : le bilan bois du lot 1 est identique au bit pres avec et sans bilan_elargi()", {
  skip_si_absent("bilan_elargi", "bilan_valeur_risque")
  b0 <- vr_bilan_l4()
  b1 <- b0
  r <- elargi(bilan = b1, biodiversite = vr_biodiv_l4())
  expect_identical(b1, b0)                                                           # entree non modifiee
  expect_identical(r$bilan_bois, b0)                                                 # et rendue telle quelle
  expect_identical(vr_bilan_l4()$comptes_actifs, b0$comptes_actifs)
})

test_that("L4-T23 : aucun chiffre en dur : yml de scenarios, valeurs surchargeables, fraction lue du csv", {
  skip_si_absent("test_de_crise", "coefficient_climatique", "simulation_rotation", "bilan_elargi")
  f <- system.file("extdata", "vr_scenarios_parametres.yml", package = "nemeton")
  expect_true(nzchar(f))
  p <- yaml::read_yaml(f)
  expect_true(isTRUE(p$provisoire))
  expect_true(all(c("pi_defaut", "duree_pi_annees", "k_climat", "prix_carbone", "carbone") %in% names(p)) ||
              all(c("pi_crise", "duree_pi_ans", "n_tirages", "seuil_prudence") %in% names(p)))
  # duree_pi : surchargee par parametres => manque a gagner proportionnel (3 ans -> 6 ans)
  u <- vr_ugf_crise()
  a <- suppressWarnings(test_de_crise(u, alea = "tempete", pi = 0.3, parametres = list(d = 0.5, duree_pi = 3)))$valeurs
  b <- suppressWarnings(test_de_crise(u, alea = "tempete", pi = 0.3, parametres = list(d = 0.5, duree_pi = 6)))$valeurs
  expect_equal(b$manque_a_gagner_cours, 2 * a$manque_a_gagner_cours, tolerance = 1e-9)
  # le defaut (sans argument ni parametres) est la valeur du yml
  dflt <- suppressWarnings(test_de_crise(u, alea = "tempete", pi = 0.3, parametres = list(d = 0.5)))$valeurs
  expect_equal(dflt$manque_a_gagner_cours, 0.5 * 90 * 0.3 * 3, tolerance = 1e-9)
  # fraction de carbone : celle de wood_density.csv (colonne carbon_content_fraction)
  w <- utils::read.csv(system.file("extdata", "wood_density.csv", package = "nemeton"))
  fr <- w$carbon_content_fraction[w$species_code == "FASY"]
  expect_equal(elargi()$carbone$fraction, fr)
  # C1 non touche (non-regression : son litteral 0,47 reste signale, hors lot)
  src <- file.path(vr_racine_pkg(), "R", "indicators-families.R")
  skip_if_not(file.exists(src), "sources R/ absentes du paquet installe")
  expect_true(any(grepl("fraction_carbone <- 0.47", readLines(src), fixed = TRUE)))
})
