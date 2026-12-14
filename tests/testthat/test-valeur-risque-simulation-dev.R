# Spec 076 lot 4 (mission 259, role dev) : branches de simulation_rotation() que les tests d'acceptation ne couvrent pas.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

al <- function(p = 0.05) vr_aleas_l4(tempete = list(p_max = p, part_perdue = 0.25))
rk <- function(...) vr_risque_l4a(aleas = al(), gain = 150, ...)

test_that("erreurs typees : n_tirages < 100 ou invalide, risque invalide, borne inconnue", {
  expect_error(simulation_rotation(rk(), n_tirages = 99), class = "nemeton_vr_n_tirages_trop_petit")
  expect_error(simulation_rotation(rk(), n_tirages = NA), class = "nemeton_vr_n_tirages_trop_petit")
  expect_error(simulation_rotation(list(a = 1)), class = "nemeton_vr_simulation_entree")
  expect_error(simulation_rotation(rk(), n_tirages = 200, borne = "x"))
})

test_that("l'etat aleatoire est restaure aussi quand l'appelant n'en avait pas", {
  if (exists(".Random.seed", envir = globalenv())) rm(".Random.seed", envir = globalenv())
  invisible(simulation_rotation(rk(), n_tirages = 200, graine = 1L))
  expect_false(exists(".Random.seed", envir = globalenv(), inherits = FALSE))
})

test_that("multiplicateur sur le TAUX et non sur la probabilite : P' = 1 - (1 - p)^m (mutation : p x m)", {
  r <- simulation_rotation(rk(), n_tirages = 200, fourchette = TRUE)
  P <- r$controle$P_annuelle
  expect_equal(P$haut[["tempete"]], 1 - 0.95^2, tolerance = 1e-12)     # 0,0975 et non 0,10
  expect_equal(P$bas[["tempete"]], 1 - 0.95^0.5, tolerance = 1e-12)
  expect_equal(names(r$valeurs$fourchette), c("bas", "central", "haut"))
})

test_that("borne = haut : les tirages utilisent P haut, la fourchette rend les trois", {
  h <- simulation_rotation(rk(), n_tirages = 500, graine = 4L, borne = "haut")
  c0 <- simulation_rotation(rk(), n_tirages = 500, graine = 4L)
  expect_gte(h$controle$perte_annuelle_moyenne, c0$controle$perte_annuelle_moyenne)
  expect_named(h$controle$P_annuelle, "haut")
})

test_that("gain nul : T infini, raison gain_nul, aucune erreur ; capital absent ecarte", {
  r <- simulation_rotation(vr_risque_l4a(gain = 0), n_tirages = 200)
  expect_true("gain_nul" %in% r$indicatif_raisons)
  expect_true(all(is.infinite(r$valeurs$T)))
  expect_equal(r$valeurs$part_censuree, 1)
})

test_that("mode mixte : UGF mesuree sans sinistres non simulee, l'autre simulee", {
  u <- vr_ugf_l4a(); u$mode_delta <- c("p4", "mesure_sans_sinistres")
  r <- risque_valeur(u, parametres = list(p4 = list(aleas = al())))
  s <- simulation_rotation(r, n_tirages = 300)
  expect_equal(s$controle$mode, "mixte")
  expect_true("mesure_sans_sinistres_non_simule" %in% s$indicatif_raisons)
  expect_lte(s$controle$perte_annuelle_max, 30000 * 0.25 + 1e-6)      # seule U1 perd (tempete systemique : d sur U1)
})

test_that("modes hors p4 : seuls les aleas de aleas_rotation sont tires (abroutissement exclu)", {
  a <- vr_aleas_l4(abroutissement = list(p_max = 1, part_perdue = 0.5))
  p4 <- simulation_rotation(vr_risque_l4a(aleas = a), n_tirages = 200, horizon_ans = 1)
  re <- simulation_rotation(vr_risque_l4a(aleas = a, mode_delta = "reference", mortalite = vr_mortalite_fond(0)),
                            n_tirages = 200, horizon_ans = 1)
  expect_gt(p4$controle$perte_annuelle_moyenne, 0)
  expect_equal(re$controle$perte_annuelle_moyenne, 0)
})

test_that("part_perdue_volume : les UGF a d NA sont ecartees ; volume sans d_volume = d en borne haute", {
  r <- rk(); s <- simulation_rotation(r, n_tirages = 200)
  expect_true("part_perdue_volume_absente" %in% s$indicatif_raisons)
  expect_equal(s$valeurs$volume$perte_annuelle_moyenne, s$controle$perte_annuelle_moyenne / 60000)
})

test_that("graine par defaut lue du yml et rendue ; surcharge par parametres", {
  s <- simulation_rotation(rk(), n_tirages = 200)
  expect_identical(s$controle$graine, 20261212L)
  s2 <- simulation_rotation(rk(), n_tirages = 200, parametres = list(graine = 7L, seuil_prudence = 0.2))
  expect_identical(s2$graine, 7L)
  expect_equal(s2$valeurs$T_prudence$valeur, sort(s2$valeurs$T)[160])      # quantile 0,8 de 200
})

test_that("performance : 10 000 tirages sur 30 UGF en quelques secondes", {
  u <- vr_ugf_l3a(capital = 3000, gain = 150)
  u <- u[rep(1, 30), ]; u$id_ugf <- paste0("U", 1:30)
  r <- risque_valeur(u, parametres = list(p4 = list(aleas = vr_aleas_l4(
    tempete = list(p_max = 0.02), incendie = list(p_max = 0.01)))))
  t <- system.time(s <- simulation_rotation(r, n_tirages = 10000))[["elapsed"]]
  expect_lt(t, 30)
  expect_equal(sum(s$valeurs$histogramme$n), 10000)
})
