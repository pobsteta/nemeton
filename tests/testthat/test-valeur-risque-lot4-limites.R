# Spec 076 lot 4 (mission 258, reprise 1) : cas limites, defauts, surcharges et erreurs typees de
# coefficient_climatique() et test_de_crise(). Tests propres au dev (ceux du testeur ne changent pas).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

x_k <- function(...) {
  b <- data.frame(capital = 3000, gain_valeur = 90, pertes_retirees = 12, r = 0.02, seuil_decision = 0.005)
  a <- list(...)
  for (n in names(a)) b[[n]] <- a[[n]]
  b
}
crise <- function(..., ugf = vr_ugf_crise(), parametres = list(d = 0.5)) {
  test_de_crise(ugf, alea = "tempete", pi = 0.3, duree_pi = 3, parametres = parametres, ...)
}

test_that("lecteur du yml : defaut, surcharge en scalaire, fichier absent", {
  p <- nemeton:::.vr_scenarios_parametres()
  expect_true(isTRUE(p$provisoire))
  expect_equal(nemeton:::.vr_sv(p$duree_pi_ans), 4)      # 3 -> 4 (decision de Pascal du 2026-12-15)
  q <- nemeton:::.vr_scenarios_parametres(surcharge = list(duree_pi_ans = 6, p4 = list(x = 1)))
  expect_equal(nemeton:::.vr_sv(q$duree_pi_ans), 6)
  expect_null(q$p4)
  expect_error(nemeton:::.vr_scenarios_parametres(fichier = "/nulle/part.yml"),
               class = "nemeton_vr_scenarios_parametres_invalides")
})

test_that("coefficient_climatique : delta, pertes et capital absents donnent NA avec leur raison", {
  r <- coefficient_climatique(x_k(gain_valeur = NA_real_))
  expect_true("delta_absent" %in% r$indicatif_raisons)
  expect_true(is.na(r$valeurs$ecart))
  r <- coefficient_climatique(x_k(pertes_retirees = NA_real_))
  expect_true("pertes_retirees_absentes" %in% r$indicatif_raisons)
  expect_true(is.na(r$valeurs$T_net))
  for (v in list(0, NA_real_, -5)) {
    r <- coefficient_climatique(x_k(capital = v))
    expect_true("capital_nul" %in% r$indicatif_raisons)
    expect_true(is.na(r$valeurs$ecart))
    expect_true(is.na(r$valeurs$T_net))
  }
})

test_that("coefficient_climatique : colonnes absentes, seuil de P4 par defaut, gain nul, P_k", {
  r <- coefficient_climatique(x_k()[, c("capital", "gain_valeur", "pertes_retirees", "r")])
  expect_true("seuil_decision_defaut" %in% r$indicatif_raisons)
  expect_equal(r$valeurs$ecart, 0.006, tolerance = 1e-9)
  expect_identical(r$valeurs$decision, "capitaliser")               # seuil 0,005 de P4
  r <- coefficient_climatique(x_k()[, c("capital", "gain_valeur", "pertes_retirees", "seuil_decision")])
  expect_true("r_absent" %in% r$indicatif_raisons)
  expect_true(is.na(r$valeurs$ecart))
  expect_true(is.na(r$valeurs$decision))
  r <- coefficient_climatique(x_k(gain_valeur = 0))
  expect_true("gain_nul" %in% r$indicatif_raisons)
  expect_true(is.na(r$valeurs$k_capitaliser) && is.na(r$valeurs$k_recolter))
  expect_true("rotation_infinie" %in% r$indicatif_raisons)
  expect_true(is.na(coefficient_climatique(x_k())$valeurs$P_k))
  expect_equal(coefficient_climatique(x_k(production = 8), k_climat = 0.5)$valeurs$P_k, 4)
})

test_that("coefficient_climatique : le controle k = 1 compare a risque_valeur() et peut rendre FALSE", {
  u <- vr_ugf_l3a(mode_delta = "p4")
  rk <- suppressWarnings(risque_valeur(u))
  pertes <- sum(rk$ell$central) * u$capital
  x <- data.frame(capital = u$capital, gain_valeur = u$gain_valeur, pertes_retirees = pertes, r = 0.03,
                  seuil_decision = 0.005, decision_lot3 = rk$decision$central,
                  ecart_lot3 = rk$decision$ecart$central)
  expect_true(coefficient_climatique(x, k_climat = 1)$controle$k_egal_1_redonne_lot3)
  # entree incoherente : le lot 3 aurait rendu une autre decision / un autre ecart
  expect_false(coefficient_climatique(transform(x, decision_lot3 = "recolter_tout"), k_climat = 1)$controle$k_egal_1_redonne_lot3)
  expect_false(coefficient_climatique(transform(x, ecart_lot3 = ecart_lot3 + 0.01), k_climat = 1)$controle$k_egal_1_redonne_lot3)
  # k different de 1, ou rien a comparer : non verifiable, NA
  expect_true(is.na(coefficient_climatique(x, k_climat = 0.9)$controle$k_egal_1_redonne_lot3))
  expect_true(is.na(coefficient_climatique(x_k(), k_climat = 1)$controle$k_egal_1_redonne_lot3))
  expect_error(coefficient_climatique(list(capital = 1)), class = "nemeton_vr_k_invalide")
})

test_that("test_de_crise : defauts du yml, sensibilite, surcharge en scalaire (statut surcharge)", {
  u <- vr_ugf_crise(essence = "inconnue")
  r <- test_de_crise(u, alea = "tempete", parametres = list(d = 0.5))
  expect_equal(r$valeurs$duree_pi, 4)      # 3 -> 4 : decision de Pascal du 2026-12-15
  expect_equal(r$valeurs$annee_crise, 1)
  expect_equal(r$valeurs$sensibilite_duree_pi$duree_pi, c(2, 6))
  expect_true(all(c("pi_provisoire", "duree_pi_provisoire") %in% r$indicatif_raisons))
  s <- test_de_crise(u, alea = "tempete", annee_crise = 4,
                     parametres = list(d = 0.5, pi_crise = 0.2, duree_pi_ans = 6))
  expect_false(any(c("pi_provisoire", "duree_pi_provisoire") %in% s$indicatif_raisons))   # N4
  expect_equal(s$valeurs$duree_pi, 6)
  expect_equal(s$valeurs$annee_crise, 4)
  expect_equal(s$valeurs$sensibilite_duree_pi$duree_pi, c(2, 6))     # du yml faute de surcharge
  s2 <- test_de_crise(u, alea = "tempete", parametres = list(d = 0.5, duree_pi_ans = list(valeur = 4, sensibilite = 5)))
  expect_equal(s2$valeurs$sensibilite_duree_pi$duree_pi, 5)           # N3 : la surcharge d'abord
  # pi par groupe surcharge : statut surcharge
  g <- test_de_crise(vr_ugf_crise(essence = "hetre"), alea = "tempete", duree_pi = 3,
                     parametres = list(d = 0.5, pi_par_groupe = list(hetre = 0.1)))
  expect_false("pi_provisoire" %in% g$indicatif_raisons)
  # une valeur sourcee (epicea) n'est pas provisoire non plus
  e <- test_de_crise(vr_ugf_crise(essence = "epicea"), alea = "tempete", duree_pi = 3, parametres = list(d = 0.5))
  expect_false("pi_provisoire" %in% e$indicatif_raisons)
  expect_equal(e$valeurs$portee, "systemique")
})

test_that("test_de_crise : capital NA, gain nul, d = 1, memes noms de valeurs", {
  ref <- names(crise()$valeurs)
  na <- crise(ugf = vr_ugf_crise(capital = NA_real_))
  expect_true("capital_absent" %in% na$indicatif_raisons)
  expect_setequal(names(na$valeurs), ref)                              # N6
  expect_true(is.na(na$valeurs$perte_physique))
  nul <- crise(ugf = vr_ugf_crise(gain = 0))
  expect_true("gain_nul" %in% nul$indicatif_raisons)
  expect_true(is.na(nul$valeurs$T_reconstitution))
  expect_equal(nul$valeurs$perte_physique, 1500, tolerance = 1e-9)
})

test_that("test_de_crise : erreurs typees", {
  u <- vr_ugf_crise()
  expect_error(test_de_crise(list()), class = "nemeton_vr_crise_ugf")
  expect_error(test_de_crise(u[0, ], alea = "tempete"), class = "nemeton_vr_crise_ugf")
  expect_error(test_de_crise(u, alea = "volcan", pi = 0.3), class = "nemeton_vr_crise_alea")
  u0 <- u[, setdiff(names(u), paste0("R", 1:4, "_norm"))]
  expect_error(test_de_crise(u0, pi = 0.3), class = "nemeton_vr_crise_alea")             # aucun score R*_norm
  u2 <- u; u2$R2_norm <- NULL
  expect_error(test_de_crise(u2, alea = "tempete", pi = 0.3), class = "nemeton_vr_crise_alea")
  expect_error(crise(parametres = list(d = 1.5)), class = "nemeton_vr_crise_d")
  expect_error(crise(parametres = list(d = NA_real_)), class = "nemeton_vr_crise_d")
  expect_error(test_de_crise(u, alea = "tempete", pi = -0.1, parametres = list(d = 0.5)), class = "nemeton_vr_crise_pi")
  expect_error(test_de_crise(u, alea = "tempete", pi = c(0.1, 0.2), parametres = list(d = 0.5)),
               class = "nemeton_vr_crise_pi")                                          # N8
  expect_error(test_de_crise(u, alea = "tempete", pi = 0.3, duree_pi = -1, parametres = list(d = 0.5)),
               class = "nemeton_vr_crise_pi")
  expect_error(crise(prix_carbone = -5, stock_carbone = 80), class = "nemeton_vr_prix_invalide")   # N5
  expect_error(crise(prix_carbone = "x"), class = "nemeton_vr_prix_invalide")
})

test_that("test_de_crise : carbone, valeur en euros, stock NA, d sans alea", {
  r <- crise(stock_carbone = 80, prix_carbone = 50, parametres = list(d = 0.5, part_perdue_volume = 0.4))$valeurs$carbone
  expect_equal(r$valeur_eur_ha, -32 * 44 / 12 * 50, tolerance = 1e-9)
  sa <- crise(stock_carbone = NA_real_)
  expect_true("stock_carbone_absent" %in% sa$indicatif_raisons)
  expect_null(sa$valeurs$carbone)
  # d injecte sans alea : raison distincte, d en valeur utilise (N2)
  sd <- test_de_crise(vr_ugf_crise(), pi = 0.3, duree_pi = 3, stock_carbone = 80, parametres = list(d = 0.25))
  expect_true(is.na(sd$valeurs$alea))
  expect_true("part_perdue_volume_absente_d_utilise" %in% sd$indicatif_raisons)
  expect_false("part_perdue_borne_haute" %in% sd$indicatif_raisons)
  expect_equal(sd$valeurs$carbone$dC_tC_ha, -20, tolerance = 1e-9)
})

test_that("test_de_crise : perte physique et effet des cours ne s'additionnent pas (mutation)", {
  r <- crise()$valeurs
  expect_equal(r$perte_physique, 1500, tolerance = 1e-9)        # pas 1 950
  expect_equal(r$effet_des_cours, 450, tolerance = 1e-9)
})
