# Mission 325 : scenario « aleas enchaines » de simulation_rotation() (spec 076 lot 4). Parametres provisoires (etude 320).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

# tempete et secheresse_sanitaire systemiques, gain et capital tels que T ne soit pas censure
rk_enc <- function(pt = 0.02, ps = 0.03) {
  vr_risque_l4a(aleas = vr_aleas_l4(tempete = list(p_max = pt, part_perdue = 0.25),
                                    secheresse_sanitaire = list(p_max = ps, part_perdue = 0.25)), gain = 150)
}
sim_e <- function(rk, ..., n = 4000L) simulation_rotation(rk, n_tirages = n, graine = 11L, ...)

test_that("sans scenario, resultat identique au bit pres (defaut inchange)", {
  rk <- rk_enc()
  a <- sim_e(rk)
  b <- sim_e(rk, scenario = NULL)
  expect_identical(a, b)
  expect_null(a$controle$scenario)
  expect_false("scenario_aleas_enchaines" %in% a$indicatif_raisons)
})

test_that("mult_p = 1 redonne exactement le flux actuel (T, N, volume)", {
  rk <- rk_enc()
  a <- sim_e(rk)
  b <- sim_e(rk, scenario = "aleas_enchaines", mult_p = 1)
  expect_identical(a$valeurs$T, b$valeurs$T)
  expect_identical(a$valeurs$N_systemique, b$valeurs$N_systemique)
  expect_identical(a$valeurs$volume$quantiles, b$valeurs$volume$quantiles)
  expect_identical(a$controle$N_systemique_horizon, b$controle$N_systemique_horizon)
})

test_that("avec le scenario, plus de sinistres systemiques ; la perte par sinistre ne change pas", {
  rk <- rk_enc()
  a <- sim_e(rk)
  b <- sim_e(rk, scenario = "aleas_enchaines")
  expect_gt(mean(b$controle$N_systemique_horizon), mean(a$controle$N_systemique_horizon))
  expect_gt(mean(b$valeurs$T[is.finite(b$valeurs$T)]), mean(a$valeurs$T[is.finite(a$valeurs$T)]))
  expect_equal(b$controle$scenario$nom, "aleas_enchaines")
  expect_equal(b$controle$scenario$parametres$tempete$mult_p, 5)
  expect_equal(b$controle$scenario$parametres$secheresse_sanitaire$duree_ans, 4L)
  expect_true("scenario_aleas_enchaines" %in% b$indicatif_raisons)
})

test_that("fenetre : P x mult_p apres une tempete forcee (decalage 1, duree 3), retour a P apres ; min(1, ...)", {
  set.seed(1)
  B <- 20000L; H <- 8L
  U <- matrix(stats::runif(B * H), B, H)
  h_t <- matrix(FALSE, B, H); h_t[, 2] <- TRUE            # tempete forcee en annee 2 pour toutes les histoires
  enc <- list(cible = "secheresse_sanitaire",
              sources = list(tempete = list(mult_p = 5, duree_ans = 3L, decalage_ans = 1L),
                             secheresse_sanitaire = list(mult_p = 5, duree_ans = 4L, decalage_ans = 0L)))
  pa <- 0.03
  # contre-epreuve : sans tempete, meme U, la cible reste a P (la fenetre ne s'ouvre que par un sinistre)
  h0 <- .vr_sim_cible_enchainee(U, pa, list(tempete = matrix(FALSE, B, H)), enc)
  expect_equal(mean(h0[, 1]), mean(U[, 1] < pa))          # annee 1 : pas encore de sinistre, donc P
  prem <- rowSums(h0[, 1:2]) == 0                          # sans sinistre de cible avant l'annee 3
  expect_equal(mean(h0[prem, 3]), mean(U[prem, 3] < pa))
  # tempete en annee 2 : annees 3 a 5 a 5 x P (a l'effet de la cible elle-meme pres, annee 3 seule exacte)
  h1 <- .vr_sim_cible_enchainee(U, pa, list(tempete = h_t), enc)
  s2 <- rowSums(h1[, 1:2]) == 0                            # sans cible avant : fenetre de la seule tempete, 5 x 0,03 = 0,15
  expect_equal(mean(h1[s2, 3]), mean(U[s2, 3] < 0.15))
  expect_equal(mean(h1[, 1]), mean(U[, 1] < pa))          # avant la fenetre
  s1 <- !h1[, 1]
  expect_equal(mean(h1[s1, 2]), mean(U[s1, 2] < pa))      # l'annee de la tempete (decalage 1), sans cible en annee 1 : P
  expect_equal(mean(h1[, 1]), mean(U[, 1] < pa))
  expect_gt(mean(h1[, 4]), mean(h0[, 4]) * 3)             # encore en fenetre
  # retour a P apres la fenetre pour les histoires sans sinistre de cible dans l'intervalle
  sans <- rowSums(h1[, 3:5]) == 0 & rowSums(h1[, 1:2]) == 0
  expect_equal(mean(h1[sans, 6]), mean(U[sans, 6] < pa))
  # min(1, ...) : P x mult_p plafonnee a 1
  h2 <- .vr_sim_cible_enchainee(U, 0.5, list(tempete = h_t), list(cible = enc$cible,
          sources = list(tempete = list(mult_p = 10, duree_ans = 3L, decalage_ans = 1L),
                         secheresse_sanitaire = list(mult_p = 10, duree_ans = 4L, decalage_ans = 0L))))
  expect_true(all(h2[, 3]))
  # une cible ne s'auto-declenche pas dans sa propre annee (decalage 0 force a 1)
  hz <- matrix(FALSE, B, H)
  hz1 <- .vr_sim_cible_enchainee(matrix(0.1, B, H), 0.05, list(tempete = hz), enc)
  expect_false(any(hz1))                                  # 0,1 > 0,05 : jamais de sinistre, donc jamais de fenetre
})

test_that("contre-epreuve chiffree : frequence de la secheresse ~ 1 - (1 - P) sur 100 ans, plus elevee avec le scenario", {
  rk <- rk_enc(pt = 0.02, ps = 0.03)
  a <- sim_e(rk, n = 3000L); b <- sim_e(rk, n = 3000L, scenario = "aleas_enchaines")
  # N systemique sur l'horizon = tempetes + secheresses : ~ 100 x (0,02 + 0,03) = 5 par histoire sans scenario
  expect_equal(mean(a$controle$N_systemique_horizon), 5, tolerance = 0.05)
  expect_gt(mean(b$controle$N_systemique_horizon), 6)
})

test_that("mult_p invalide : erreur de classe dediee ; sans secheresse tiree, le scenario ne change rien et le dit", {
  rk <- rk_enc()
  expect_error(sim_e(rk, scenario = "aleas_enchaines", mult_p = 0.5), class = "nemeton_vr_simulation_mult_p")
  expect_error(sim_e(rk, scenario = "inconnu"))
  rk0 <- rk_enc(ps = 0)
  a <- sim_e(rk0); b <- sim_e(rk0, scenario = "aleas_enchaines")
  expect_identical(a$valeurs$T, b$valeurs$T)
  expect_true("scenario_sans_cible" %in% b$indicatif_raisons)
})

test_that("limites : lignes ajustees dans le scenario, FR et EN ; defaut inchange", {
  rk <- rk_enc()
  ancien <- .nemeton_env$language
  on.exit(.nemeton_env$language <- ancien, add = TRUE)
  .nemeton_env$language <- "fr"
  d <- sim_e(rk, n = 200L)$hypotheses
  e <- sim_e(rk, n = 200L, scenario = "aleas_enchaines")$hypotheses
  expect_length(e, length(d))
  expect_match(e[1], "cal\u00e9 sur trois \u00e9v\u00e9nements, \u00e9pic\u00e9a")
  expect_match(e[1], "provisoire")
  .nemeton_env$language <- "en"
  en <- sim_e(rk, n = 200L, scenario = "aleas_enchaines")$hypotheses
  expect_match(en[1], "three events, spruce")
})

test_that("parametres du yml : tous provisoires, plage [2 ; 10]", {
  p <- .vr_scenarios_parametres()$aleas_enchaines
  for (a in c("tempete", "secheresse_sanitaire")) {
    for (k in c("mult_p", "duree_ans", "decalage_ans")) expect_equal(p[[a]][[k]]$statut, "provisoire")
    expect_equal(unlist(p[[a]]$mult_p$plage), c(2, 10))
  }
  expect_equal(c(p$tempete$mult_p$valeur, p$tempete$duree_ans$valeur, p$tempete$decalage_ans$valeur), c(5, 3, 1))
  expect_equal(c(p$secheresse_sanitaire$mult_p$valeur, p$secheresse_sanitaire$duree_ans$valeur,
                 p$secheresse_sanitaire$decalage_ans$valeur), c(5, 4, 0))
})
