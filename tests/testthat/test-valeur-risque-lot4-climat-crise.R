# Spec 076 lot 4 (mission 243, rôle testeur) : k_climat et test de crise. L4-T1 à T5.
# Rouge attendu : sautés tant que coefficient_climatique() et test_de_crise() n'existent pas.
# Interface : INTERFACE-lot4.md §§ 1 et 3. Tolérances en absolu (expect_proche) ; aucun avertissement étouffé.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

# Entrée de coefficient_climatique() : une ligne (INTERFACE-lot4.md § 1).
x_k <- function(delta = 90, vc = 3000, pertes = 12, r = 0.02, seuil = 0.005, mode_delta = "reference") {
  data.frame(capital = vc, gain_valeur = delta, pertes_retirees = pertes, r = r, seuil_decision = seuil,
             mode_delta = mode_delta, stringsAsFactors = FALSE)
}

test_that("L4-T1 : k_climat 1, 0,8, 0,6 : ecart, decision, T_net", {
  skip_si_absent("coefficient_climatique")
  r1 <- coefficient_climatique(x_k(), k_climat = 1)$valeurs
  expect_equal(r1$ecart, 0.006, tolerance = 1e-9)
  expect_identical(r1$decision, "capitaliser")
  expect_equal(r1$T_net, 3000 / 78, tolerance = 1e-9)                      # 38,4615
  r8 <- coefficient_climatique(x_k(), k_climat = 0.8)$valeurs
  expect_equal(r8$delta_k, 72, tolerance = 1e-9)
  expect_equal(r8$ecart, 0, tolerance = 1e-9)
  expect_identical(r8$decision, "equilibre")
  expect_equal(r8$T_net, 50, tolerance = 1e-9)
  r6 <- coefficient_climatique(x_k(), k_climat = 0.6)$valeurs
  expect_equal(r6$ecart, -0.006, tolerance = 1e-9)
  expect_identical(r6$decision, "recolter")
})

test_that("L4-T1 : k de bascule en formule fermee et scenario « tendance observee » 0,96", {
  skip_si_absent("coefficient_climatique")
  r <- coefficient_climatique(x_k(), k_climat = 1)$valeurs
  expect_equal(r$k_capitaliser, (0.02 * 3000 + 12 + 0.005 * 3000) / 90, tolerance = 1e-9)   # 0,96667
  expect_equal(r$k_recolter, (0.02 * 3000 + 12 - 0.005 * 3000) / 90, tolerance = 1e-9)      # 0,63333
  expect_proche(r$k_capitaliser, 0.96667, 1e-5)                          # arrondi de la spec a 5 decimales
  expect_proche(r$k_recolter, 0.63333, 1e-5)
  t <- coefficient_climatique(x_k(), k_climat = 0.96)$valeurs
  expect_equal(t$delta_k, 86.4, tolerance = 1e-9)
  expect_equal(t$ecart, (86.4 - 12) / 3000 - 0.02, tolerance = 1e-9)                         # 0,0048
  expect_equal(t$ecart, 0.0048, tolerance = 1e-9)
  expect_identical(t$decision, "equilibre")                                                   # 0,0048 <= 0,005
})

test_that("L4-T2 : domaine de k_climat", {
  skip_si_absent("coefficient_climatique")
  for (k in list(-0.1, NA_real_, Inf))
    expect_error(coefficient_climatique(x_k(), k_climat = k), class = "nemeton_vr_k_invalide")
  r12 <- coefficient_climatique(x_k(), k_climat = 1.2)
  expect_true("k_superieur_a_1" %in% r12$indicatif_raisons)
  expect_identical(r12$statut, "indicatif")
  r0 <- coefficient_climatique(x_k(), k_climat = 0)
  expect_true(is.na(r0$valeurs$T_net))
  expect_true("rotation_infinie" %in% r0$indicatif_raisons)
})

test_that("L4-T2 : k_climat s'applique aussi au delta mesure ; k = 1 redonne le lot 3", {
  skip_si_absent("coefficient_climatique")
  m <- coefficient_climatique(x_k(delta = 80, mode_delta = "mesure_avec_sinistres"), k_climat = 0.9)$valeurs
  expect_equal(m$delta_k, 72, tolerance = 1e-9)
  # k = 1 : la meme ecart que le lot 3 (delta - pertes retirees) / Vc - r
  r <- coefficient_climatique(x_k(), k_climat = 1)$valeurs
  expect_equal(r$ecart, (90 - 12) / 3000 - 0.02, tolerance = 1e-12)
  expect_equal(r$delta_k, 90, tolerance = 1e-12)
  expect_equal(r$T_net, 3000 / (90 - 12), tolerance = 1e-12)
})

# --- Test de crise -----------------------------------------------------------
crise <- function(..., d = 0.5, pi = 0.3, duree_pi = 3, ugf = vr_ugf_crise(), alea = "tempete", parametres = list()) {
  p <- utils::modifyList(list(d = d), parametres)
  test_de_crise(ugf, alea = alea, pi = pi, duree_pi = duree_pi, parametres = p, ...)
}

test_that("L4-T3 : crise d = 0,5, pi = 0,30, duree 3 ans : composantes separees", {
  skip_si_absent("test_de_crise")
  r <- crise()$valeurs
  expect_equal(r$perte_physique, 1500, tolerance = 1e-9)
  expect_equal(r$effet_des_cours, 0.5 * 0.3 * 3000, tolerance = 1e-9)                 # 450
  expect_equal(r$manque_a_gagner_cours, 0.5 * 90 * 0.3 * 3, tolerance = 1e-9)         # 40,5
  expect_equal(r$T_reconstitution, 1500 / 45, tolerance = 1e-9)                       # 33,3333 (en volume)
  expect_equal(r$annees_de_gain_perdues_physique, 1500 / 90, tolerance = 1e-9)        # 16,6667
  expect_equal(r$annees_de_gain_perdues_cours, 5, tolerance = 1e-9)
  expect_equal(r$delta_choc$pendant, 31.5, tolerance = 1e-9)
  expect_equal(r$delta_choc$apres, 45, tolerance = 1e-9)
})

test_that("L4-T3 : la perte instantanee (1 950, pas 2 400) n'est que dans `controle`", {
  skip_si_absent("test_de_crise")
  res <- crise()
  expect_equal(res$controle$perte_instantanee, 1950, tolerance = 1e-9)
  expect_false(isTRUE(all.equal(res$controle$perte_instantanee, 3000 * (0.5 + 0.3))))   # jamais Vc (d + pi)
  expect_false("perte_instantanee" %in% names(res$valeurs))
  expect_equal(res$controle$perte_instantanee, res$valeurs$perte_physique + res$valeurs$effet_des_cours,
               tolerance = 1e-9)
})

test_that("L4-T3 : carbone du sinistre (D71) : -32 tC/ha, -117,33 tCO2/ha, recupere ou non", {
  skip_si_absent("test_de_crise")
  r <- crise(stock_carbone = 80, prix_carbone = 50, parametres = list(part_perdue_volume = 0.4))$valeurs$carbone
  expect_equal(r$dC_tC_ha, -32, tolerance = 1e-9)                       # 0,4 x 80, pas d (0,5), pas C_t1
  expect_equal(r$dC_tCO2_ha, -32 * 44 / 12, tolerance = 1e-9)           # -117,3333
  expect_proche(r$dC_tCO2_ha, -117.33, 0.005)                           # arrondi de la spec a 2 decimales
  # le prix ne touche pas le stock physique
  r0 <- crise(stock_carbone = 80, parametres = list(part_perdue_volume = 0.4))$valeurs$carbone
  expect_equal(r0$dC_tC_ha, r$dC_tC_ha, tolerance = 0)
  # sans part_perdue_volume : part_perdue (borne haute) ; la raison est dite
  rb <- crise(stock_carbone = 80)
  expect_equal(rb$valeurs$carbone$dC_tC_ha, -0.5 * 80, tolerance = 1e-9)
  expect_true(any(grepl("part_perdue", rb$indicatif_raisons)))
})

test_that("L4-T4 : cas degeneres pi = 0, d = 0, d = 1, pi hors [0,1], delta NA", {
  skip_si_absent("test_de_crise")
  r <- crise(pi = 0)$valeurs
  expect_equal(r$effet_des_cours, 0, tolerance = 0)
  expect_equal(r$T_reconstitution, 1500 / 45, tolerance = 1e-9)
  r <- crise(d = 0)$valeurs
  expect_equal(r$perte_physique, 0, tolerance = 0)
  expect_equal(r$effet_des_cours, 900, tolerance = 1e-9)
  expect_equal(r$T_reconstitution, 0, tolerance = 0)
  one <- crise(d = 1)
  expect_equal(one$valeurs$effet_des_cours, 0, tolerance = 0)
  expect_true(is.na(one$valeurs$T_reconstitution))
  expect_true("capital_nul" %in% one$indicatif_raisons)
  expect_error(crise(pi = 1.2))
  nd <- crise(ugf = vr_ugf_crise(gain = NA_real_))
  expect_true("delta_absent" %in% nd$indicatif_raisons)
  expect_true(is.na(nd$valeurs$T_reconstitution))
})

test_that("L4-T4 : pi par groupe d'essences (vecteur nomme) puis defauts du yml (D76)", {
  skip_si_absent("test_de_crise")
  u <- vr_ugf_crise(capital = c(2000, 1000), essence = c("epicea", "hetre"))
  expect_equal(nrow(u), 2L)
  r <- test_de_crise(u, alea = "tempete", pi = c(epicea = 0.30, hetre = 0), duree_pi = 3,
                     parametres = list(d = 0.5))$valeurs
  expect_equal(r$effet_des_cours, 0.5 * 0.30 * 2000, tolerance = 1e-9)                # 300
  # defauts par groupe : lus du yml (D79 : `pi_par_groupe`, epicea 0,22 ; hetre 0,28), pas du code
  p <- yaml::read_yaml(system.file("extdata", "vr_scenarios_parametres.yml", package = "nemeton"))
  expect_equal(c(vr_val(p$pi_par_groupe$epicea), vr_val(p$pi_par_groupe$hetre)), c(0.22, 0.28))         # hetre 0,27 -> 0,28 (decision de Pascal du 2026-12-15)
  rd <- test_de_crise(u, alea = "tempete", duree_pi = 3, parametres = list(d = 0.5))$valeurs
  expect_equal(rd$effet_des_cours, 0.5 * 0.22 * 2000 + 0.5 * 0.28 * 1000, tolerance = 1e-9)   # 360
  expect_equal(rd$effet_des_cours, 360, tolerance = 1e-9)
})

test_that("L4-T5 : choix de l'alea (plus grande perte_si_sinistre), egalite, alea impose", {
  skip_si_absent("test_de_crise")
  # pertes : tempete 1 500 (d 0,5), secheresse 1 200 (0,4), incendie 800 (0,2667), abroutissement 150 (0,05)
  u <- vr_ugf_crise(); u$R1_norm <- 200 / 3; u$R2_norm <- 0; u$R3_norm <- 0; u$R4_norm <- 50; u$R5_norm <- 0
  r <- test_de_crise(u, pi = 0.3, duree_pi = 3)
  expect_identical(r$valeurs$alea, "tempete")
  expect_proche(r$valeurs$perte_physique, 1500, 1e-6)
  # egalite incendie / tempete a 1 500 : l'ordre de P4 (incendie d'abord) departage
  u2 <- u; u2$R1_norm <- 37.5                                    # 0,8 x 0,625 = 0,5
  r2 <- test_de_crise(u2, pi = 0.3, duree_pi = 3)
  expect_identical(r2$valeurs$alea, "incendie")
  # alea impose : son propre d
  r3 <- test_de_crise(u, alea = "incendie", pi = 0.3, duree_pi = 3)
  expect_proche(r3$valeurs$perte_physique, 800, 1e-6)
})
