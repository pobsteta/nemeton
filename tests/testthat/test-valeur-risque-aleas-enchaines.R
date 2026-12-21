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
  expect_false("scenario" %in% names(a$controle))
  expect_identical(names(a$controle), names(sim_e(rk, scenario = "aleas_enchaines", mult_p = 1)$controle)[
    names(sim_e(rk, scenario = "aleas_enchaines", mult_p = 1)$controle) != "scenario"])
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

# Sonde de fenetre : un sinistre force en annee `t0`, puis, pour chaque annee `k`, une histoire dont seule l'uniforme de
# l'annee k vaut 0,10 (entre P = 0,03 et 5 x P = 0,15) et toutes les autres 0,99 : la cible frappe en k si et seulement si
# k est majoree. Aucune chaine possible : aucun autre sinistre. Rend le vecteur des annees majorees (k - t0).
enc_def <- function(duree_s = 4L, dec_s = 1L, duree_t = 3L) {
  list(cible = "secheresse_sanitaire",
       sources = list(tempete = list(mult_p = 5, duree_ans = duree_t, decalage_ans = 1L),
                      secheresse_sanitaire = list(mult_p = 5, duree_ans = duree_s, decalage_ans = dec_s)))
}
fenetre <- function(source, enc, t0 = 3L, H = 12L, pa = 0.03) {
  ks <- seq_len(H)
  U <- matrix(0.99, length(ks), H)
  for (r in ks) U[r, r] <- 0.10
  h_t <- matrix(FALSE, length(ks), H)
  if (source == "tempete") {
    h_t[, t0] <- TRUE
  } else {
    U[, t0] <- 0                                          # secheresse forcee en t0 : U = 0 < P ; (la ligne k = t0 reste 0)
  }
  h <- .vr_sim_cible_enchainee(U, pa, list(tempete = h_t), enc)
  # annee k majoree <=> hit en k pour la ligne k (hors t0 pour la secheresse, forcee a la main)
  maj <- vapply(ks, function(k) h[k, k], logical(1))
  setdiff(ks[maj], if (source == "secheresse_sanitaire") t0 else integer(0)) - t0
}

test_that("fenetre apres secheresse en t : majoree exactement t+1..t+4, ni t ni t+5", {
  expect_equal(fenetre("secheresse_sanitaire", enc_def()), 1:4)
  # l'annee t n'est pas majoree : un sinistre en t avec U = 0,10 (> P) n'a pas lieu
  U <- matrix(0.99, 1, 8); U[1, 3] <- 0.10
  expect_false(.vr_sim_cible_enchainee(U, 0.03, list(tempete = matrix(FALSE, 1, 8)), enc_def())[1, 3])
  # contre-epreuve chiffree : fenetre ramenee a t+1..t+3 -> t+4 n'est plus majoree, l'attente 1:4 echoue
  court <- fenetre("secheresse_sanitaire", enc_def(duree_s = 3L))
  expect_equal(court, 1:3)
  expect_false(identical(court, 1:4))
  # le yml dit la meme chose que le code
  p <- .vr_scenarios_parametres()$aleas_enchaines$secheresse_sanitaire
  expect_equal(c(p$decalage_ans$valeur, p$duree_ans$valeur), c(1, 4))
})

test_that("fenetre apres tempete en t : majoree exactement t+1..t+3", {
  expect_equal(fenetre("tempete", enc_def()), 1:3)
  p <- .vr_scenarios_parametres()$aleas_enchaines$tempete
  expect_equal(c(p$decalage_ans$valeur, p$duree_ans$valeur), c(1, 3))
})

test_that("une cible ne s'auto-declenche pas dans sa propre annee, et le decalage 0 du yml est force a 1", {
  H <- 6L; pa <- 0.5
  for (dec in c(0L, 1L)) {
    enc <- enc_def(dec_s = dec)
    # U = 0,6 partout (> P = 0,5, < 1 = min(1, 5 P)) : aucun premier sinistre, donc aucune fenetre : rien ne frappe
    h0 <- .vr_sim_cible_enchainee(matrix(0.6, 3, H), pa, list(tempete = matrix(FALSE, 3, H)), enc)
    expect_false(any(h0))
    # premier sinistre reel (U = 0,4 < P) en annee 1, puis U = 0,6 : frappe en 2 (majoree), jamais en 1 par majoration
    U <- matrix(0.6, 2, H); U[1, 1] <- 0.4
    h1 <- .vr_sim_cible_enchainee(U, pa, list(tempete = matrix(FALSE, 2, H)), enc)
    expect_true(h1[1, 1]); expect_true(h1[1, 2]); expect_true(any(h1))     # de vrais sinistres
    expect_false(any(h1[2, ]))                                             # l'autre ligne : aucun
  }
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

test_that("limites : lignes du scenario par msg(), FR et EN, avec la limite de duree voulue ; defaut inchange", {
  rk <- rk_enc()
  ancien <- .nemeton_env$language
  on.exit(.nemeton_env$language <- ancien, add = TRUE)
  .nemeton_env$language <- "fr"
  d <- sim_e(rk, n = 200L)$hypotheses
  e <- sim_e(rk, n = 200L, scenario = "aleas_enchaines")$hypotheses
  expect_length(e, length(d))
  expect_identical(e[3:length(e)], d[3:length(d)])
  expect_match(e[1], "enchaînement provisoire, calé sur trois événements, épicéa")
  expect_identical(e[2], "Durée de 4 ans calée sur l'épicéa après la canicule 2003 (DSF Nord-Est) ; plus courte pour le sapin et le pin (1 à 2 ans) ; le scénario s'applique à tout le peuplement.")
  .nemeton_env$language <- "en"
  en <- sim_e(rk, n = 200L, scenario = "aleas_enchaines")$hypotheses
  expect_match(en[1], "three events, spruce")
  expect_identical(en[2], "Four-year duration calibrated on spruce after the 2003 heat wave (DSF Nord-Est); shorter for fir and pine (1 to 2 years); the scenario applies to the whole stand.")
})

test_that("mult_p sans scenario : avertissement classe, resultat inchange", {
  rk <- rk_enc()
  expect_warning(a <- sim_e(rk, mult_p = 3), class = "nemeton_warning_vr_mult_p_sans_scenario")
  expect_identical(a$valeurs$T, sim_e(rk)$valeurs$T)
})

test_that("parametres du yml : tous provisoires, plage [2 ; 10]", {
  p <- .vr_scenarios_parametres()$aleas_enchaines
  for (a in c("tempete", "secheresse_sanitaire")) {
    for (k in c("mult_p", "duree_ans", "decalage_ans")) expect_equal(p[[a]][[k]]$statut, "provisoire")
    expect_equal(unlist(p[[a]]$mult_p$plage), c(2, 10))
  }
  expect_null(p$essence); expect_null(p$cible)            # cles retirees : rien ne les lit
  expect_equal(c(p$tempete$mult_p$valeur, p$tempete$duree_ans$valeur, p$tempete$decalage_ans$valeur), c(5, 3, 1))
  expect_equal(c(p$secheresse_sanitaire$mult_p$valeur, p$secheresse_sanitaire$duree_ans$valeur,
                 p$secheresse_sanitaire$decalage_ans$valeur), c(5, 4, 1))
})
