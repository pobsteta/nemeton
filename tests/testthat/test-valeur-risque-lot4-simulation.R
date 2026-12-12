# Spec 076 lot 4 (mission 243, rôle testeur) : simulation des aléas, lois connues et convergence. L4-T6 à T10.
# Rouge attendu : sautés tant que simulation_rotation() (et risque_valeur() du lot 3) manquent.
# Graine fixée partout ; tolérances en écarts-types (sauf T7). Interface : INTERFACE-lot4.md §§ 2 et 4.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

SIM <- c("simulation_rotation", "risque_valeur", "temps_rotation_capital")
# Les avertissements du lot 3 (valeurs provisoires) sont hors sujet ici : aucun de ces tests n'en verifie un.
sim <- function(risque, ..., graine = 20261212L) suppressWarnings(simulation_rotation(risque, graine = graine, ...))
rot_l4a <- function(risque) suppressWarnings(temps_rotation_capital(vr_ugf_l4a(), mortalite = NULL))

test_that("L4-T6 : sans alea, T = K/G exactement, dispersion nulle, censure 0", {
  skip_si_absent(SIM)
  r <- sim(suppressWarnings(vr_risque_l4a()), n_tirages = 1000)
  v <- r$valeurs
  expect_equal(v$T_sans_sinistre, 60000 / 1800, tolerance = 1e-9)                    # 33,3333
  expect_equal(v$T, rep(60000 / 1800, 1000), tolerance = 1e-9)
  expect_equal(v$mediane, 60000 / 1800, tolerance = 1e-9)
  expect_equal(stats::sd(v$T), 0, tolerance = 1e-9)
  expect_equal(v$part_censuree, 0)
  expect_true(all(abs(v$quantiles$valeur - 60000 / 1800) < 1e-9))
})

test_that("L4-T6 : mode reference avec m_fond = 0,001 : G_net = 1 740, T = 34,4828", {
  skip_si_absent(SIM)
  rk <- suppressWarnings(vr_risque_l4a(mode_delta = "reference", mortalite = vr_mortalite_fond(0.001)))
  v <- sim(rk, n_tirages = 1000)$valeurs
  expect_equal(v$T_sans_sinistre, 60000 / 1740, tolerance = 1e-9)                    # 34,4828
  expect_equal(v$T, rep(60000 / 1740, 1000), tolerance = 1e-9)
})

test_that("L4-T7 : reproductibilite, graine et RNGkind rendues, .Random.seed de l'appelant intact", {
  skip_si_absent(SIM)
  rk <- suppressWarnings(vr_risque_l4a(aleas = vr_aleas_l4(tempete = list(p_max = 0.02))))
  a <- sim(rk, n_tirages = 2000, graine = 1L)
  b <- sim(rk, n_tirages = 2000, graine = 1L)
  c <- sim(rk, n_tirages = 2000, graine = 2L)
  expect_identical(a$valeurs$T, b$valeurs$T)
  expect_identical(a$valeurs, b$valeurs)
  expect_false(identical(a$valeurs$T, c$valeurs$T))
  expect_identical(a$controle$graine, 1L)
  expect_identical(unname(unlist(a$controle$rng)), c("Mersenne-Twister", "Inversion", "Rejection"))
  set.seed(777); s0 <- .Random.seed
  invisible(sim(rk, n_tirages = 500, graine = 5L))
  expect_identical(.Random.seed, s0)
})

# --- L4-T8 : loi connue, rendement 5 %, un aleas systemique ------------------------------
test_that("L4-T8 : T_i = 20 + 5 N_i pour toute histoire ; P(T = 20) = 0,98^20 ; mediane par N", {
  skip_si_absent(SIM)
  # K = 60 000, delta = 150 => G = 3 000/an, K/G = 20 ; perte L = 15 000 = 5 G  => d = 0,25 (sur K) ; P = 0,02
  al <- vr_aleas_l4(tempete = list(p_max = 0.02, part_perdue = 0.25))
  rk <- suppressWarnings(vr_risque_l4a(aleas = al, gain = 150))
  r <- sim(rk, n_tirages = 10000, graine = 8L)
  v <- r$valeurs
  expect_equal(v$T_sans_sinistre, 20, tolerance = 1e-9)
  ok <- is.finite(v$T)
  expect_equal(v$T[ok], 20 + 5 * v$N_systemique[ok], tolerance = 1e-9)
  p <- 0.98^20                                                                      # 0,667608
  se <- sqrt(p * (1 - p) / 10000)                                                   # 0,00471
  expect_equal(mean(v$T == 20), p, tolerance = 4 * se)                              # +-0,0188
  expect_equal(v$part_sans_sinistre_systemique$valeur, p, tolerance = 4 * se)
  expect_equal(stats::median(v$T[v$N_systemique == 1]), 25, tolerance = 1e-9)
  expect_equal(stats::median(v$T[v$N_systemique == 2]), 30, tolerance = 1e-9)
  g <- v$par_nombre_sinistres
  expect_equal(g$mediane[g$n_sinistres == 1], 25, tolerance = 1e-9)
  expect_equal(g$mediane[g$n_sinistres == 2], 30, tolerance = 1e-9)
})

# --- L4-T9 : systemique contre localise -------------------------------------------------
test_that("L4-T9 : moyennes 60 ; variances 32 400 contre 16 200, rapport 0,5", {
  skip_si_absent(SIM)
  # (a) systemique : perte 600 = 0,01 x K ; (b) localise : 300 par UGF = 0,01 x K_u ; P = 0,1 ; 1 an
  a <- sim(suppressWarnings(vr_risque_l4a(aleas = vr_aleas_l4(
    tempete = list(p_max = 0.1, part_perdue = 0.01, portee = "systemique")))), n_tirages = 100000, horizon_ans = 1)
  b <- sim(suppressWarnings(vr_risque_l4a(aleas = vr_aleas_l4(
    tempete = list(p_max = 0.1, part_perdue = 0.01, portee = "localisee")))), n_tirages = 100000, horizon_ans = 1)
  expect_equal(a$controle$perte_annuelle_moyenne, 60, tolerance = 2.3)
  expect_equal(b$controle$perte_annuelle_moyenne, 60, tolerance = 2.3)
  va <- a$controle$perte_annuelle_ecart_type^2
  vb <- b$controle$perte_annuelle_ecart_type^2
  expect_equal(va, 0.09 * 600^2, tolerance = 0.09 * 600^2 * 0.06)                   # 32 400
  expect_equal(vb, 2 * 0.09 * 300^2, tolerance = 2 * 0.09 * 300^2 * 0.06)           # 16 200
  expect_equal(vb / va, 0.5, tolerance = 0.03)
})

# --- L4-T10 : convergence, un test par mode (D59) -----------------------------------------
al_t10 <- function(p_tempete = 0.02) vr_aleas_l4(tempete = list(p_max = p_tempete, part_perdue = 0.5),
                                                incendie = list(p_max = 0.01, part_perdue = 0.8))

test_that("L4-T10 (a) mode p4 : perte moyenne 1 075,2 (additif 1 080), gain net 724,8", {
  skip_si_absent(SIM)
  r <- sim(suppressWarnings(vr_risque_l4a(aleas = al_t10())), n_tirages = 100000)
  m <- 2 * 30000 * (1 - 0.99 * 0.992)                                               # 1 075,2 exact
  expect_equal(m, 1075.2, tolerance = 1e-9)
  expect_equal(r$controle$perte_annuelle_moyenne, m, tolerance = 4 * 5347.2 / sqrt(1e5))        # +-67,6
  expect_equal(r$controle$perte_annuelle_ecart_type, 5347.2, tolerance = 100)
  expect_equal(r$controle$ecart_p4, m - 1080, tolerance = 4 * 5347.2 / sqrt(1e5))               # -4,8
  expect_equal(r$controle$gain_net_moyen, 1800 - m, tolerance = 4 * 5347.2 / sqrt(1e5))         # 724,8
  expect_equal(r$controle$mode, "p4")
})

test_that("L4-T10 (b) mode reference (m_fond = 0,001) : gain net 664,8 (additif 660)", {
  skip_si_absent(SIM)
  rk <- suppressWarnings(vr_risque_l4a(aleas = al_t10(), mode_delta = "reference",
                                       mortalite = vr_mortalite_fond(0.001)))
  r <- sim(rk, n_tirages = 100000)
  expect_equal(r$controle$gain_net_moyen, 1800 - 60 - 1075.2, tolerance = 4 * 5347.2 / sqrt(1e5))
  expect_equal(r$controle$mode, "reference")
})

test_that("L4-T10 (c) mode mesure avec sinistres : delta mesure 90, G = 1 800, gain net 724,8, pas de m_fond", {
  skip_si_absent(SIM)
  rk <- suppressWarnings(vr_risque_l4a(aleas = al_t10(), mode_delta = "mesure_avec_sinistres"))
  r <- sim(rk, n_tirages = 100000)
  expect_equal(r$controle$gain_net_moyen, 1800 - 1075.2, tolerance = 4 * 5347.2 / sqrt(1e5))
  expect_equal(r$controle$mode, "mesure_avec_sinistres")
})

test_that("L4-T10 (d) mode mesure sans sinistres : non simule, borne favorable K/G dite", {
  skip_si_absent(SIM)
  rk <- suppressWarnings(vr_risque_l4a(aleas = al_t10(), mode_delta = "mesure_sans_sinistres"))
  r <- sim(rk, n_tirages = 1000)
  expect_true("mesure_sans_sinistres_non_simule" %in% r$indicatif_raisons)
  expect_equal(r$valeurs$T_sans_sinistre, 60000 / 1800, tolerance = 1e-9)
  expect_null(r$valeurs$T)                                                          # rien n'est tire
  expect_true(isTRUE(r$valeurs$borne_favorable))
})

test_that("L4-T10 (e) cale, k = 0,5 sur la tempete seule : P' = 0,0100505, perte 779,103, gain 960,90", {
  skip_si_absent(SIM)
  # k = m_cata / (0,02 x 0,5 x 0,5) = 0,5 => m_cata = 0,0025 ; l'incendie (non cale) reste a P = 0,01
  mort <- data.frame(essence = "CHSE", m_fond = 0.001, m_cata = 0.0025, m_cata_ic_bas = 0.001,
                     m_cata_ic_haut = 0.004, niveau = "ser", stringsAsFactors = FALSE)
  rk <- suppressWarnings(vr_risque_l4a(aleas = al_t10(), mode_delta = "reference", mortalite = mort))
  r <- sim(rk, n_tirages = 100000)
  expect_equal(1 - 0.98^0.5, 0.0100505, tolerance = 1e-6)
  expect_equal(r$controle$P_annuelle$central[["tempete"]], 1 - 0.98^0.5, tolerance = 1e-9)
  expect_equal(r$controle$P_annuelle$central[["incendie"]], 0.01, tolerance = 1e-12)
  expect_equal(r$controle$perte_annuelle_moyenne, 779.103, tolerance = 4 * 4486.7 / sqrt(1e5))   # +-56,8
  expect_equal(r$controle$perte_annuelle_ecart_type, 4486.7, tolerance = 100)
  expect_equal(r$controle$gain_net_moyen, 1800 - 60 - 779.103, tolerance = 4 * 4486.7 / sqrt(1e5))  # 960,90
})
