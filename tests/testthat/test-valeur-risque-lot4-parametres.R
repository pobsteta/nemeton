# Spec 076 lot 4 (mission 243, rôle testeur) : L4-T23, aucun chiffre en dur.
# Les paramètres sont lus de inst/extdata/vr_scenarios_parametres.yml (schéma unique : noms du § 9 de la spec,
# décision D79) ; chacun est surchargeable par `parametres` (clé = nom du yml). Un test par paramètre :
# la valeur par défaut est celle du yml, la surcharge change le résultat comme la valeur surchargée le dit.
# Rouge attendu : sautés tant que les fonctions du lot 4 manquent (C1, qui existe, est testé sans saut).
# Aucun avertissement étouffé. Interface : INTERFACE-lot4.md § 7.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

FONCTIONS_L4 <- c("test_de_crise", "coefficient_climatique", "simulation_rotation", "tableau_regret", "bilan_elargi",
                  "risque_valeur", "temps_rotation_capital", "bilan_valeur_risque")
yml_l4 <- function() yaml::read_yaml(system.file("extdata", "vr_scenarios_parametres.yml", package = "nemeton"))

test_that("L4-T23 : le yml existe, est provisoire et porte les clés du § 9 (un seul schéma, D79)", {
  skip_si_absent("test_de_crise")
  f <- system.file("extdata", "vr_scenarios_parametres.yml", package = "nemeton")
  expect_true(nzchar(f))
  p <- yaml::read_yaml(f)
  expect_true(isTRUE(p$provisoire))
  cles <- c("k_climat", "k_climat_tendance", "k_climat_degrade", "pi_crise", "pi_par_groupe", "plage_pi_observee",
            "plage_pi_1999_prix_moyen", "duree_pi_ans", "annee_crise", "n_tirages", "graine", "horizon_rotation_ans",
            "seuil_prudence", "quantiles", "tranche_ans", "borne_queue", "part_recoltee_mixte",
            "crise_avant_vente", "prix_carbone", "carbone")
  expect_setequal(setdiff(cles, names(p)), character(0))
  # l'ancien schema de l'annexe C (avant D79) n'est plus accepte
  expect_false(any(c("pi_defaut", "duree_pi_annees", "pi_par_groupe_essences") %in% names(p)))
  expect_equal(c(vr_val(p$k_climat), vr_val(p$k_climat_tendance), vr_val(p$k_climat_degrade)), c(1, 0.96, 0.8))
  expect_equal(c(vr_val(p$pi_crise), vr_val(p$duree_pi_ans), vr_val(p$n_tirages), vr_val(p$seuil_prudence)),
               c(0.30, 4, 10000, 0.10))      # duree 3 -> 4 : decision de Pascal du 2026-12-15
  expect_setequal(names(p$pi_par_groupe), c("epicea", "sapin", "hetre", "chene", "resineux_autres"))
})

test_that("L4-T23 : pi scalaire (pi_crise) et duree_pi_ans lus du yml, surchargeables", {
  skip_si_absent("test_de_crise")
  p <- yml_l4()
  u <- vr_ugf_crise(essence = "inconnue")                        # hors de pi_par_groupe : pi scalaire
  crise <- function(...) test_de_crise(u, alea = "tempete", parametres = list(d = 0.5, ...))$valeurs
  d0 <- crise()
  expect_equal(d0$effet_des_cours, 0.5 * vr_val(p$pi_crise) * 3000, tolerance = 1e-9)
  expect_equal(d0$manque_a_gagner_cours, 0.5 * 90 * vr_val(p$pi_crise) * vr_val(p$duree_pi_ans), tolerance = 1e-9)
  d1 <- crise(pi_crise = 0.10, duree_pi_ans = 6)
  expect_equal(d1$effet_des_cours, 0.5 * 0.10 * 3000, tolerance = 1e-9)
  expect_equal(d1$manque_a_gagner_cours, 0.5 * 90 * 0.10 * 6, tolerance = 1e-9)
  # duree_pi surcharge : manque a gagner proportionnel (3 ans -> 6 ans), pi inchange
  a <- crise(pi_crise = 0.3, duree_pi_ans = 3); b <- crise(pi_crise = 0.3, duree_pi_ans = 6)
  expect_equal(b$manque_a_gagner_cours, 2 * a$manque_a_gagner_cours, tolerance = 1e-9)
})

test_that("L4-T23 : pi par groupe d'essences (pi_par_groupe) lu du yml, surchargeable", {
  skip_si_absent("test_de_crise")
  u <- vr_ugf_crise(capital = c(2000, 1000), essence = c("epicea", "hetre"))
  p <- yml_l4()
  r0 <- test_de_crise(u, alea = "tempete", parametres = list(d = 0.5))$valeurs
  expect_equal(r0$effet_des_cours,
               0.5 * vr_val(p$pi_par_groupe$epicea) * 2000 + 0.5 * vr_val(p$pi_par_groupe$hetre) * 1000, tolerance = 1e-9)
  r1 <- test_de_crise(u, alea = "tempete",
                      parametres = list(d = 0.5, pi_par_groupe = list(epicea = 0.40, hetre = 0.05)))$valeurs
  expect_equal(r1$effet_des_cours, 0.5 * 0.40 * 2000 + 0.5 * 0.05 * 1000, tolerance = 1e-9)
})

test_that("L4-T23 : k_climat tendance et degrade lus du yml (scenarios par defaut), surchargeables", {
  skip_si_absent(FONCTIONS_L4)
  p <- yml_l4()
  opt <- c("capitaliser", "recolter_tout")
  base <- VR_REGRET_PARAM()
  par_defaut <- function(surcharge = list())
    tableau_regret(vr_classes_regret(), options = opt, scenarios = NULL, horizon_ans = 20,
                   parametres = utils::modifyList(base, surcharge))$valeurs$W
  explicite <- function(k)
    tableau_regret(vr_classes_regret(), options = opt, scenarios = list(x = list(k_climat = k)), horizon_ans = 20,
                   parametres = base)$valeurs$W[, "x"]
  W <- par_defaut()
  expect_true(all(c("central", "tendance_observee", "climat_degrade", "crise") %in% colnames(W)))
  expect_equal(W[, "tendance_observee"], explicite(vr_val(p$k_climat_tendance)), tolerance = 1e-9)   # 0,96
  expect_equal(W[, "climat_degrade"], explicite(vr_val(p$k_climat_degrade)), tolerance = 1e-9)       # 0,8
  expect_equal(W[, "central"], explicite(vr_val(p$k_climat)), tolerance = 1e-9)                      # 1
  W2 <- par_defaut(list(k_climat_tendance = 0.5, k_climat_degrade = 0.3))
  expect_equal(W2[, "tendance_observee"], explicite(0.5), tolerance = 1e-9)
  expect_equal(W2[, "climat_degrade"], explicite(0.3), tolerance = 1e-9)
  expect_false(isTRUE(all.equal(W2[, "climat_degrade"], W[, "climat_degrade"])))
})

test_that("L4-T23 : n_tirages et seuil_prudence lus du yml, surchargeables", {
  skip_si_absent(FONCTIONS_L4)
  p <- yml_l4()
  rk <- vr_risque_l4a(aleas = vr_aleas_l4(tempete = list(p_max = 0.02, part_perdue = 0.25)), gain = 150)
  r <- simulation_rotation(rk, graine = 23L)
  expect_length(r$valeurs$T, vr_val(p$n_tirages))                                         # 10 000
  n <- 2000
  r1 <- simulation_rotation(rk, graine = 23L, parametres = list(n_tirages = n))
  expect_length(r1$valeurs$T, n)
  Ts <- sort(r1$valeurs$T)
  expect_equal(r1$valeurs$T_prudence$valeur, Ts[ceiling(n * (1 - vr_val(p$seuil_prudence)))])   # quantile 0,9
  r2 <- simulation_rotation(rk, graine = 23L, parametres = list(n_tirages = n, seuil_prudence = 0.5))
  expect_equal(r2$valeurs$T_prudence$valeur, Ts[ceiling(n * 0.5)])                          # la mediane
  expect_error(simulation_rotation(rk, n_tirages = 99, graine = 1L), class = "nemeton_vr_n_tirages_trop_petit")
})

test_that("L4-T23 : prix du carbone, references, fraction, BEF et controle IGN lus du yml et de wood_density.csv", {
  skip_si_absent(FONCTIONS_L4)
  p <- yml_l4()
  elargi <- function(volumes = vr_volumes_l4(), prix = NULL)
    bilan_elargi(vr_bilan_l4(), volumes = volumes, biodiversite = NULL, prix_carbone = prix)
  v25 <- p$prix_carbone$vac$edition_2025
  c0 <- elargi()$carbone
  expect_equal(c0$prix$valeur_edition, vr_val(p$prix_carbone$lbc), tolerance = 1e-9)        # defaut : LBC
  cv <- elargi(prix = list(edition = "fs_2025", annee = 2025))$carbone
  expect_equal(cv$prix$valeur_edition, vr_val(v25$point_depart), tolerance = 1e-9)          # annee 2025 : 256
  expect_equal(cv$prix$euros_annee, v25$euros_annee)
  expect_equal(elargi(prix = list(edition = "fs_2025", annee = 2040))$carbone$prix$valeur_edition,
               v25$point_depart$valeur * (1 + v25$taux_croissance)^(2040 - v25$point_depart$annee), tolerance = 1e-9)
  pts <- p$prix_carbone$vac$edition_2019$points
  expect_equal(elargi(prix = list(edition = "fs_2019", annee = 2040))$carbone$prix$valeur_edition, pts[["2040"]])
  expect_equal(c0$references$lbc$valeur, vr_val(p$prix_carbone$lbc))
  expect_equal(c0$references$eu_ets$valeur, vr_val(p$prix_carbone$eu_ets))
  # fraction de carbone : celle de wood_density.csv (colonne carbon_content_fraction), pas 0,47 ni 0,50 en dur
  w <- utils::read.csv(system.file("extdata", "wood_density.csv", package = "nemeton"))
  fr <- w$carbon_content_fraction[w$species_code == "FASY"]
  expect_equal(c0$fraction, fr)
  # BEF par defaut (volumes sans `bef`) : celui du yml ; fraction GIEC du controle : celle du yml ; IGN : celui du yml
  v <- vr_volumes_l4(); v$bef <- NULL
  c1 <- elargi(volumes = v)$carbone
  bef <- vr_val(p$carbone$bef)
  expect_equal(c1$dC_tC_ha, 10 * 0.45 * bef * fr, tolerance = 1e-9)
  expect_equal(c1$controle_fraction$dC_tCO2, c1$dC_tCO2 * vr_val(p$carbone$fraction_giec) / fr, tolerance = 1e-9)
  expect_equal(c1$controle_ign$rapport, (200 * 0.45 * bef * fr) / vr_val(p$carbone$controle_ign_tc_ha), tolerance = 1e-9)
})

test_that("L4-T23 : C1 inchange (non-regression) : sortie figee sur un MNH uniforme de 10 m, litteral 0,47 conserve", {
  # Valeur figee le 2026-12-12 sur main (23accda8) : 2,5 x 1 x 10^1,5 x 0,47. Un lot 4 qui « corrigerait »
  # la fraction de C1 (0,47) en la remplacant par celle de wood_density.csv (0,50) changerait cette sortie.
  r <- terra::rast(nrows = 10, ncols = 10, xmin = 0, xmax = 100, ymin = 0, ymax = 100, crs = "EPSG:2154")
  terra::values(r) <- 10
  u <- sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_polygon(list(rbind(c(1, 1), c(99, 1), c(99, 99), c(1, 99),
                                                                      c(1, 1)))), crs = 2154))
  couches <- structure(list(rasters = list(lidar_mnh = r), vectors = list()), class = "nemeton_layers")
  c1 <- suppressMessages(nemeton:::.c1_biomasse_valeur(u, layers = couches))
  expect_proche(c1, 37.1567625069785, 1e-9)
  expect_proche(c1, 2.5 * 10^1.5 * 0.47, 1e-9)
})
