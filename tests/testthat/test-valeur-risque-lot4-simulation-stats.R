# Spec 076 lot 4 (mission 243, rôle testeur) : erreurs de Monte-Carlo, cas dégénérés, histogramme, volume et valeur,
# fourchette. L4-T11 à T17. Rouge attendu : sautés tant que simulation_rotation() manque. Aucun avertissement étouffé.
# Quantiles = statistique d'ordre type 1 (D65) : comparés au vecteur trié, jamais à stats::quantile() (type 7).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

SIM <- c("simulation_rotation", "risque_valeur", "temps_rotation_capital")
sim <- function(risque, ..., graine = 20261212L) simulation_rotation(risque, graine = graine, ...)
risque_t8 <- function(p = 0.02, d = 0.25, ...) vr_risque_l4a(
  aleas = vr_aleas_l4(tempete = list(p_max = p, part_perdue = d)), gain = 150, ...)

test_that("L4-T11 : quantile x_(ceil(n q)) et rangs exacts qbinom (8 941 / 9 059 ; 4 902 / 5 099)", {
  skip_si_absent(SIM)
  expect_equal(c(qbinom(0.025, 10000, 0.9), qbinom(0.975, 10000, 0.9) + 1), c(8941, 9059))
  expect_equal(c(qbinom(0.025, 10000, 0.5), qbinom(0.975, 10000, 0.5) + 1), c(4902, 5099))
  r <- sim(risque_t8(), n_tirages = 10000, graine = 11L)
  Ts <- sort(r$valeurs$T)
  qs <- r$valeurs$quantiles
  l <- qs[abs(qs$q - 0.9) < 1e-12, ]
  expect_equal(l$valeur, Ts[9000])                                   # x_(n q), type 1
  expect_equal(l$ic_bas, Ts[8941]); expect_equal(l$ic_haut, Ts[9059])
  m <- qs[abs(qs$q - 0.5) < 1e-12, ]
  expect_equal(m$valeur, Ts[5000])
  expect_equal(m$ic_bas, Ts[4902]); expect_equal(m$ic_haut, Ts[5099])
  expect_true(all(c(0.5, 0.75, 0.9, 0.95, 0.99) %in% round(qs$q, 10)))
  # T_prudence = quantile 1 - seuil (10 %) : 0,9
  expect_equal(r$valeurs$T_prudence$valeur, Ts[9000])
})

test_that("L4-T11 : erreur de Monte-Carlo de la moyenne = s / sqrt(n), sur les seuls T finis", {
  skip_si_absent(SIM)
  r <- sim(risque_t8(), n_tirages = 10000, graine = 11L)
  f <- r$valeurs$T[is.finite(r$valeurs$T)]
  expect_equal(r$valeurs$moyenne$erreur, stats::sd(f) / sqrt(length(f)), tolerance = 1e-9)
})

test_that("L4-T12 : intervalle de Wilson (proportion) : [0,49020 ; 0,50980] et [0 ; 0,000384]", {
  skip_si_absent(SIM, ".vr_wilson")
  w <- .vr_wilson(5000, 10000)
  expect_proche(w, c(0.49020, 0.50980), 1e-5)                         # arrondi de la spec a 5 decimales
  w0 <- .vr_wilson(0, 10000)
  expect_proche(w0[1], 0, 1e-12)
  z <- stats::qnorm(0.975)
  expect_equal(unname(w0[2]), z^2 / (10000 + z^2), tolerance = 1e-9)  # la formule
})

test_that("L4-T13 : d = 1, P = 1 : censure 1, quantiles « > H », pas d'erreur", {
  skip_si_absent(SIM)
  r <- sim(risque_t8(p = 1, d = 1), n_tirages = 200, horizon_ans = 100)
  expect_equal(r$valeurs$part_censuree, 1)
  expect_true(all(is.infinite(r$valeurs$T)))
  expect_true(all(r$valeurs$quantiles$libelle == "> 100"))
})

test_that("L4-T13 : d = 1, P = 0,02 : jamais de T negatif ; perte d'UGF jamais > K_u", {
  skip_si_absent(SIM)
  r <- sim(risque_t8(p = 0.02, d = 1), n_tirages = 2000)
  expect_true(all(r$valeurs$T >= 0))
  expect_lte(r$controle$perte_annuelle_max, 60000 + 1e-6)              # systemique : au plus K
  l <- sim(vr_risque_l4a(aleas = vr_aleas_l4(
    tempete = list(p_max = 0.5, part_perdue = 1), incendie = list(p_max = 0.5, part_perdue = 1))),
    n_tirages = 2000)
  expect_lte(l$controle$perte_annuelle_max, 60000 + 1e-6)              # 1 - prod(1 - d) : jamais > K_u
})

test_that("L4-T14 : histogramme par tranches de 5 ans, derniere « 70 et plus », somme = n_tirages", {
  skip_si_absent(SIM)
  n <- 500
  h <- sim(vr_risque_l4a(), n_tirages = n)$valeurs$histogramme                     # T = 33,33
  expect_equal(sum(h$n), n)
  expect_equal(h$n[h$borne_inf == 30], n)                                          # [30 ; 35)
  expect_equal(h$borne_inf[nrow(h)], 70)
  expect_true(is.infinite(h$borne_sup[nrow(h)]))
  expect_true(grepl("70", h$libelle[nrow(h)]))
  expect_true(all(diff(h$borne_inf[-nrow(h)]) == 5))
})

test_that("L4-T14 : T = 70 exactement et T = Inf tombent dans la derniere tranche", {
  skip_si_absent(SIM)
  n <- 500
  # K = 20 ha x 6 300 = 126 000, G = 90 x 20 = 1 800 : K / G = 70 sans arrondi (entiers exacts en double)
  g70 <- sim(vr_risque_l4a(capital = 6300, gain = 90), n_tirages = n, horizon_ans = 100)$valeurs
  expect_identical(g70$T_sans_sinistre, 70)
  expect_true(all(g70$T == 70))
  expect_equal(g70$histogramme$borne_inf[nrow(g70$histogramme)], 70)
  expect_equal(g70$histogramme$n[nrow(g70$histogramme)], n)
  expect_equal(sum(g70$histogramme$n[-nrow(g70$histogramme)]), 0)                  # rien dans [65 ; 70)
  # T = Inf (G = 0) : derniere tranche aussi, somme = n_tirages
  g0 <- sim(vr_risque_l4a(gain = 0), n_tirages = n)
  expect_true("gain_nul" %in% g0$indicatif_raisons)
  expect_equal(g0$valeurs$histogramme$n[nrow(g0$valeurs$histogramme)], n)
  expect_equal(sum(g0$valeurs$histogramme$n), n)
})

test_that("L4-T15 : volume toujours (decision 2026-12-15) : memes tirages, pertes proportionnelles a part_perdue_volume / d", {
  skip_si_absent(SIM)
  # vraie sortie de risque_valeur() : le volume vient de la sortie, pas d'une forme construite a la main
  u <- vr_ugf_l4a(); u$volume_m3_ha <- 200; u$production_m3_ha_an <- 6
  rk <- risque_valeur(u, parametres = list(p4 = list(aleas = vr_aleas_l4(tempete = list(p_max = 0.05, part_perdue = 0.25)))))
  # volume sans part_perdue_volume mesuree : d en borne haute, raison dite, et la valeur a cote
  seul <- sim(rk, n_tirages = 2000, graine = 3L)
  expect_false(isTRUE(seul$valeurs$volume$volume_non_disponible))
  expect_identical(seul$valeurs$volume$unite, "m3_ha")
  expect_identical(seul$valeurs$volume$borne, "part_perdue_borne_haute")
  expect_true("part_perdue_volume_absente" %in% seul$indicatif_raisons)
  expect_false("valeur_non_disponible" %in% seul$indicatif_raisons)
  expect_equal(seul$valeurs$volume$perte_annuelle_moyenne, seul$valeurs$valeur$perte_annuelle_moyenne, tolerance = 1e-9)
  expect_equal(seul$valeurs$volume$capital_m3_ha, 200)
  # part_perdue_volume = 0,2 contre d = 0,25, meme graine => memes sinistres
  rk$volume$part_perdue_volume["tempete"] <- 0.20
  rk$volume$part_perdue_volume[setdiff(names(rk$volume$part_perdue_volume), "tempete")] <- 0
  both <- sim(rk, n_tirages = 2000, graine = 3L)
  expect_identical(both$valeurs$volume$borne, "mesuree")
  expect_equal(both$valeurs$volume$perte_annuelle_moyenne / both$valeurs$valeur$perte_annuelle_moyenne,
               0.20 / 0.25, tolerance = 1e-9)
  expect_equal(both$valeurs$volume$perte_annuelle_moyenne_m3_ha, both$valeurs$volume$perte_annuelle_moyenne * 200, tolerance = 1e-9)
})

test_that("volume : absent seulement si une entree de volume manque, avec sa raison nommee", {
  skip_si_absent(SIM)
  rk <- risque_t8(p = 0.05, d = 0.25)                       # UGF sans volume_m3_ha ni production
  r <- sim(rk, n_tirages = 500, graine = 3L)
  expect_true(isTRUE(r$valeurs$volume$volume_non_disponible))
  expect_true(all(c("volume_capital_absent", "production_volume_absente") %in% r$valeurs$volume$raisons))
  expect_identical(r$valeurs$volume$raison, "volume_capital_absent")
  # d_volume present n'y change rien : la raison est l'entree manquante, pas d_volume
  rk$d_volume <- c(incendie = 0, tempete = 0.2, secheresse_sanitaire = 0, abroutissement = 0)
  expect_true(isTRUE(sim(rk, n_tirages = 500, graine = 3L)$valeurs$volume$volume_non_disponible))
  # production seule absente
  u <- vr_ugf_l4a(); u$volume_m3_ha <- 200
  r2 <- sim(risque_valeur(u, parametres = list(p4 = list(aleas = vr_aleas_l4(tempete = list(p_max = 0.05))))), n_tirages = 500, graine = 3L)
  expect_identical(r2$valeurs$volume$raisons, "production_volume_absente")
})

test_that("volume : la sortie de risque_valeur() porte le bloc volume en ajout seul", {
  skip_si_absent(SIM)
  u <- vr_ugf_l4a(); u$volume_m3_ha <- c(200, 300)
  rk <- risque_valeur(u, production = list(central = 5), parametres = list(p4 = list(aleas = vr_aleas_l4(tempete = list(p_max = 0.05, part_perdue = 0.25)))))
  expect_true(all(c("lambda", "d", "ell", "decision", "calage", "valeur", "ugf", "statut") %in% names(rk)))
  expect_identical(rk$volume$unite, "m3_ha")
  expect_equal(unname(rk$volume$capital_m3_ha), c(200, 300))
  expect_equal(unname(rk$volume$gain_m3_ha_an), c(5, 5))           # sans m_fond : rien de retire
  expect_equal(unname(rk$volume$perte_m3_ha_si_sinistre[, "tempete"]), c(0.25 * 200, 0.25 * 300))
  expect_true(all(is.na(rk$volume$part_perdue_volume)))
  expect_true("part_perdue_volume_absente" %in% rk$volume$raisons)
})

test_that("L4-T16 : P4 NA : NA + p4_absent sans erreur ; une UGF NA sur deux : ecartee et rendue", {
  skip_si_absent(SIM)
  u <- vr_ugf_l4a(); u$capital <- c(NA, NA)
  r <- risque_valeur(u, parametres = list(p4 = list(aleas = vr_aleas_l4())))
  s <- sim(r, n_tirages = 200)
  expect_true(is.na(s$valeurs$T_sans_sinistre))
  expect_true("p4_absent" %in% s$indicatif_raisons)
  u1 <- vr_ugf_l4a(); u1$capital[2] <- NA
  r1 <- risque_valeur(u1, parametres = list(p4 = list(aleas = vr_aleas_l4())))
  s1 <- sim(r1, n_tirages = 200)
  expect_identical(s1$ugf_ecartees, "U2")
  expect_false(is.na(s1$valeurs$T_sans_sinistre))
})

test_that("L4-T17 : fourchette avant calage : 0,0100505 / 0,02 / 0,0396 (jamais 0,04), 0,84 pour p = 0,6", {
  skip_si_absent(SIM)
  r <- sim(risque_t8(p = 0.02), n_tirages = 2000, fourchette = TRUE, graine = 17L)
  P <- r$controle$P_annuelle
  expect_equal(P$bas[["tempete"]], 1 - 0.98^0.5, tolerance = 1e-9)
  expect_equal(P$central[["tempete"]], 0.02, tolerance = 1e-12)
  expect_equal(P$haut[["tempete"]], 1 - 0.98^2, tolerance = 1e-9)
  expect_equal(P$haut[["tempete"]], 0.0396, tolerance = 1e-9)
  expect_false(isTRUE(all.equal(P$haut[["tempete"]], 0.04, tolerance = 1e-6)))
  g <- sim(risque_t8(p = 0.6), n_tirages = 200, fourchette = TRUE)
  expect_equal(g$controle$P_annuelle$haut[["tempete"]], 1 - 0.4^2, tolerance = 1e-9)          # 0,84 < 1
  expect_lt(g$controle$P_annuelle$haut[["tempete"]], 1)
  tb <- r$valeurs$fourchette$bas$T_prudence$valeur
  tc <- r$valeurs$fourchette$central$T_prudence$valeur
  th <- r$valeurs$fourchette$haut$T_prudence$valeur
  expect_lte(tb, tc); expect_lte(tc, th)
})

test_that("L4-T17 : apres calage, la fourchette est l'IC de m_cata transporte par k (pas x0,5 / x2)", {
  skip_si_absent(SIM)
  mort <- data.frame(essence = "CHSE", m_fond = 0.001, m_cata = 0.0025, m_cata_ic_bas = 0.0015,
                     m_cata_ic_haut = 0.0040, niveau = "ser", stringsAsFactors = FALSE)
  rk <- vr_risque_l4a(aleas = vr_aleas_l4(tempete = list(p_max = 0.02, part_perdue = 0.5)),
                      mode_delta = "reference", mortalite = mort)
  r <- sim(rk, n_tirages = 2000, fourchette = TRUE)
  k <- c(bas = 0.0015, central = 0.0025, haut = 0.0040) / 0.005                    # k = m_cata / (p x d x (1 - R_ref))
  for (b in names(k))
    expect_equal(r$controle$P_annuelle[[b]][["tempete"]], 1 - 0.98^k[[b]], tolerance = 1e-9)
})

test_that("B1 : volume, P systemique ponderee par le capital en valeur : memes sinistres systemiques qu'en valeur", {
  skip_si_absent(SIM)
  u <- vr_ugf_l4a(); u$capital <- c(1000, 5000); u$gain_valeur <- c(30, 150)
  u$volume_m3_ha <- c(400, 100); u$production_m3_ha_an <- c(8, 2)           # rapports V/Vc tres differents
  mort <- data.frame(essence = "CHSE", m_fond = 0.001, m_cata = c(0.004), m_cata_ic_bas = 0.002, m_cata_ic_haut = 0.008,
                     niveau = "ser", stringsAsFactors = FALSE)
  rk <- risque_valeur(u, parametres = list(p4 = list(aleas = vr_aleas_l4(tempete = list(p_max = 0.05, part_perdue = 0.4)))))
  # P par UGF differentes (k) : on les impose dans la sortie du lot 3 ; la P systemique unique doit rester celle de la valeur
  rk$ell$central[, "tempete"] <- c(0.01, 0.06); rk$calage$k <- list(c(UGF = 0.5), c(UGF = 3))
  r <- sim(rk, n_tirages = 3000, graine = 5L, fourchette = FALSE)
  expect_false(isTRUE(r$valeurs$volume$volume_non_disponible))
  # meme graine, meme P unique : la part de sans sinistre systemique est celle de la valeur, annee par annee identique
  # (la P de la passe en volume = P ponderee par le capital en valeur, pas par le capital en m3)
  Pv <- r$controle$P_annuelle$central[["tempete"]]
  # variante : memes entrees mais capital en volume inverse : la valeur ne bouge pas, N_systemique non plus
  u2 <- u; u2$volume_m3_ha <- c(100, 400); u2$production_m3_ha_an <- c(2, 8)
  rk2 <- rk; rk2$volume$capital_m3_ha[] <- c(100, 400); rk2$volume$gain_m3_ha_an[] <- c(2, 8)
  r2 <- sim(rk2, n_tirages = 3000, graine = 5L)
  expect_identical(r2$valeurs$N_systemique, r$valeurs$N_systemique)
  expect_identical(r2$valeurs$T, r$valeurs$T)
  # les sinistres systemiques tires (annee par annee, sur tout l'horizon) sont ceux de la valeur dans la passe en volume
  expect_false(is.null(r$controle$N_systemique_horizon_volume))
  expect_identical(r$controle$N_systemique_horizon_volume, r$controle$N_systemique_horizon)
  expect_identical(r2$controle$N_systemique_horizon_volume, r2$controle$N_systemique_horizon)
  expect_gt(sum(r$controle$N_systemique_horizon), 0)
  expect_true(is.numeric(Pv))
})

test_that("volume : gain non positif -> T = Inf et raison gain_volume_nul ; une UGF sans volume est posee avec sa raison", {
  skip_si_absent(SIM)
  u <- vr_ugf_l4a(); u$volume_m3_ha <- 200; u$production_m3_ha_an <- 0
  rk <- risque_valeur(u, parametres = list(p4 = list(aleas = vr_aleas_l4(tempete = list(p_max = 0.05, part_perdue = 0.25)))))
  r <- sim(rk, n_tirages = 300, graine = 3L)
  expect_true("gain_volume_nul" %in% r$indicatif_raisons)
  expect_identical(r$valeurs$volume$T_sans_sinistre, Inf)
  expect_equal(r$valeurs$volume$part_censuree, 1)
  # une seule UGF sur deux sans volume : la raison est posee par UGF
  u$volume_m3_ha <- c(200, NA); u$production_m3_ha_an <- 6
  rk2 <- risque_valeur(u, parametres = list(p4 = list(aleas = vr_aleas_l4(tempete = list(p_max = 0.05)))))
  expect_true("volume_capital_absent" %in% rk2$volume$raisons)
  expect_identical(unname(rk2$volume$raison_ugf), c(NA, "volume_capital_absent"))
  # une seule UGF : vecteur nomme, pas une matrice
  rk1 <- risque_valeur(u[1, ], parametres = list(p4 = list(aleas = vr_aleas_l4(tempete = list(p_max = 0.05, part_perdue = 0.25)))))
  expect_null(dim(rk1$volume$perte_m3_ha_si_sinistre))
  expect_equal(unname(rk1$volume$perte_m3_ha_si_sinistre["tempete"]), 0.25 * 200)
})
