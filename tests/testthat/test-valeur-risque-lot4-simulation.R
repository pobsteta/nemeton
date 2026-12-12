# Spec 076 lot 4 (mission 243, rôle testeur) : simulation des aléas, lois connues et convergence. L4-T6 à T10.
# Rouge attendu : sautés tant que simulation_rotation() (et risque_valeur() du lot 3) manquent.
# Graine fixée partout. Toute tolérance de convergence est ABSOLUE (expect_proche) : 4 sd/racine(n) de la spec,
# jamais `expect_equal(tolerance = )` qui est relatif dès que |y| > tolerance. Aucun avertissement étouffé.
# Interface : INTERFACE-lot4.md §§ 2 et 4.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

SIM <- c("simulation_rotation", "risque_valeur", "temps_rotation_capital")
sim <- function(risque, ..., graine = 20261212L) simulation_rotation(risque, graine = graine, ...)

test_that("L4-T6 : sans alea, T = K/G exactement, dispersion nulle, censure 0", {
  skip_si_absent(SIM)
  r <- sim(vr_risque_l4a(), n_tirages = 1000)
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
  rk <- vr_risque_l4a(mode_delta = "reference", mortalite = vr_mortalite_fond(0.001))
  v <- sim(rk, n_tirages = 1000)$valeurs
  expect_equal(v$T_sans_sinistre, 60000 / 1740, tolerance = 1e-9)                    # 34,4828
  expect_equal(v$T, rep(60000 / 1740, 1000), tolerance = 1e-9)
})

test_that("L4-T7 : reproductibilite, graine et RNGkind rendues, .Random.seed de l'appelant intact", {
  skip_si_absent(SIM)
  rk <- vr_risque_l4a(aleas = vr_aleas_l4(tempete = list(p_max = 0.02)))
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
  rk <- vr_risque_l4a(aleas = al, gain = 150)
  r <- sim(rk, n_tirages = 10000, graine = 8L)
  v <- r$valeurs
  expect_equal(v$T_sans_sinistre, 20, tolerance = 1e-9)
  ok <- is.finite(v$T)
  expect_equal(v$T[ok], 20 + 5 * v$N_systemique[ok], tolerance = 1e-9)
  p <- 0.98^20                                                                      # 0,667608
  se <- sqrt(p * (1 - p) / 10000)                                                   # 0,00471
  expect_proche(4 * se, 0.0188, 1e-4)                                          # la spec : +-0,0188
  expect_proche(mean(abs(v$T - 20) < 1e-9), p, 4 * se)                              # absolu, 4 se
  expect_proche(v$part_sans_sinistre_systemique$valeur, p, 4 * se)
  expect_equal(stats::median(v$T[v$N_systemique == 1]), 25, tolerance = 1e-9)
  expect_equal(stats::median(v$T[v$N_systemique == 2]), 30, tolerance = 1e-9)
  g <- v$par_nombre_sinistres
  expect_equal(g$mediane[g$n_sinistres == 1], 25, tolerance = 1e-9)
  expect_equal(g$mediane[g$n_sinistres == 2], 30, tolerance = 1e-9)
})

# --- L4-T9 : systemique contre localise -------------------------------------------------
test_that("L4-T9 : moyennes 60 (+-2,3) ; variances 32 400 contre 16 200, rapport 0,5 (+-0,03), en absolu", {
  skip_si_absent(SIM)
  # (a) systemique : perte 600 = 0,01 x K ; (b) localise : 300 par UGF = 0,01 x K_u ; P = 0,1 ; 1 an ; n = 100 000
  n <- 100000
  a <- sim(vr_risque_l4a(aleas = vr_aleas_l4(
    tempete = list(p_max = 0.1, part_perdue = 0.01, portee = "systemique"))), n_tirages = n, horizon_ans = 1)
  b <- sim(vr_risque_l4a(aleas = vr_aleas_l4(
    tempete = list(p_max = 0.1, part_perdue = 0.01, portee = "localisee"))), n_tirages = n, horizon_ans = 1)
  la <- vr_moments(c(0, 600), c(0.9, 0.1), n)                                       # moyenne 60, variance 32 400
  lb <- vr_moments(c(0, 300, 600), c(0.81, 0.18, 0.01), n)                         # moyenne 60, variance 16 200
  expect_equal(la$variance, 32400, tolerance = 1e-9); expect_equal(lb$variance, 16200, tolerance = 1e-9)
  expect_proche(4 * la$sd / sqrt(n), 2.3, 0.05)                                     # la spec : 60 +- 2,3
  expect_proche(a$controle$perte_annuelle_moyenne, 60, 2.3)
  expect_proche(b$controle$perte_annuelle_moyenne, 60, 2.3)
  va <- a$controle$perte_annuelle_ecart_type^2
  vb <- b$controle$perte_annuelle_ecart_type^2
  expect_proche(va, 32400, la$tol_variance)
  expect_proche(vb, 16200, lb$tol_variance)
  expect_proche(vb / va, 0.5, 0.03)
})

# --- L4-T10 : convergence, un test par mode (D59) -----------------------------------------
al_t10 <- function(p_tempete = 0.02) vr_aleas_l4(tempete = list(p_max = p_tempete, part_perdue = 0.5),
                                                incendie = list(p_max = 0.01, part_perdue = 0.8))
N10 <- 100000

test_that("L4-T10 : la loi exacte retrouve les chiffres de la spec (1 075,2 ; 5 347,2 ; 67,6 ; 779,103 ; 4 486,7 ; 56,8)", {
  l <- vr_loi_perte_l4(0.02, N10); e <- vr_loi_perte_l4(1 - 0.98^0.5, N10)
  expect_equal(l$moyenne, 2 * 30000 * (1 - 0.99 * 0.992), tolerance = 1e-12)          # 1 075,2
  expect_proche(c(l$moyenne, l$sd, l$tol_moyenne), c(1075.2, 5347.2, 67.6), 0.05)
  expect_proche(c(e$moyenne, e$sd, e$tol_moyenne), c(779.103, 4486.7, 56.8), 0.05)
})

test_that("L4-T10 (a) mode p4 : perte moyenne 1 075,2 (additif 1 080), gain net 724,8", {
  skip_si_absent(SIM)
  l <- vr_loi_perte_l4(0.02, N10)
  r <- sim(vr_risque_l4a(aleas = al_t10()), n_tirages = N10)
  expect_proche(r$controle$perte_annuelle_moyenne, 1075.2, l$tol_moyenne)             # +-67,6 : absolu
  expect_proche(r$controle$perte_annuelle_ecart_type, l$sd, l$tol_sd)
  expect_proche(r$controle$ecart_p4, 1075.2 - 1080, l$tol_moyenne)                    # -4,8 (additif 1 080)
  expect_proche(r$controle$gain_net_moyen, 1800 - 1075.2, l$tol_moyenne)              # 724,8
  # identite exacte, sans bruit : gain net + perte moyenne = G_net = 1 800 (aucune perte n'est oubliee)
  expect_proche(r$controle$gain_net_moyen + r$controle$perte_annuelle_moyenne, 1800, 1e-6)
  expect_equal(r$controle$mode, "p4")
})

test_that("L4-T10 (b) mode reference (m_fond = 0,001) : gain net 664,8 (additif 660), m_fond retire", {
  skip_si_absent(SIM)
  l <- vr_loi_perte_l4(0.02, N10)
  rk <- vr_risque_l4a(aleas = al_t10(), mode_delta = "reference", mortalite = vr_mortalite_fond(0.001))
  r <- sim(rk, n_tirages = N10)
  expect_proche(r$controle$perte_annuelle_moyenne, 1075.2, l$tol_moyenne)
  expect_proche(r$controle$gain_net_moyen, 1800 - 60 - 1075.2, l$tol_moyenne)         # 664,8
  # m_fond (60) est plus petit que la tolerance (67,6) : seule l'identite exacte le voit. Oublier m_fond => 1 800.
  expect_proche(r$controle$gain_net_moyen + r$controle$perte_annuelle_moyenne, 1740, 1e-6)
  expect_equal(r$valeurs$T_sans_sinistre, 60000 / 1740, tolerance = 1e-9)
  expect_equal(r$controle$mode, "reference")
})

test_that("L4-T10 (c) mode mesure avec sinistres : delta mesure 90, G = 1 800, gain net 724,8, pas de m_fond", {
  skip_si_absent(SIM)
  l <- vr_loi_perte_l4(0.02, N10)
  rk <- vr_risque_l4a(aleas = al_t10(), mode_delta = "mesure_avec_sinistres", mortalite = vr_mortalite_fond(0.001))
  r <- sim(rk, n_tirages = N10)
  expect_proche(r$controle$perte_annuelle_moyenne, 1075.2, l$tol_moyenne)
  expect_proche(r$controle$gain_net_moyen, 1800 - 1075.2, l$tol_moyenne)
  expect_proche(r$controle$gain_net_moyen + r$controle$perte_annuelle_moyenne, 1800, 1e-6)   # pas de m_fond (deja dans delta)
  expect_equal(r$controle$mode, "mesure_avec_sinistres")
})

test_that("L4-T10 (d) mode mesure sans sinistres : non simule, borne favorable K/G dite", {
  skip_si_absent(SIM)
  rk <- vr_risque_l4a(aleas = al_t10(), mode_delta = "mesure_sans_sinistres")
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
  e <- vr_loi_perte_l4(1 - 0.98^0.5, N10)
  rk <- vr_risque_l4a(aleas = al_t10(), mode_delta = "reference", mortalite = mort)
  r <- sim(rk, n_tirages = N10)
  expect_proche(1 - 0.98^0.5, 0.0100505, 1e-7)
  expect_equal(r$controle$P_annuelle$central[["tempete"]], 1 - 0.98^0.5, tolerance = 1e-9)
  expect_equal(r$controle$P_annuelle$central[["incendie"]], 0.01, tolerance = 1e-12)
  expect_proche(r$controle$perte_annuelle_moyenne, 779.103, e$tol_moyenne)            # +-56,8 ; le calage ignore donnerait 1 075,2
  expect_proche(r$controle$perte_annuelle_ecart_type, 4486.7, e$tol_sd)
  expect_proche(r$controle$gain_net_moyen, 1800 - 60 - 779.103, e$tol_moyenne)        # 960,90
  expect_proche(r$controle$gain_net_moyen + r$controle$perte_annuelle_moyenne, 1740, 1e-6)
})
