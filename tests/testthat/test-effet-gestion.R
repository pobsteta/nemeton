# Tests d'effet_gestion() (spec 068, etape 1)

.eg_sim <- function(n = 200, effet = 8, graine = 1, niveaux = c("irregulier", "regulier"),
                    pente_ps = 1.5) {
  set.seed(graine)
  d <- data.frame(P2 = runif(n, 2, 10), altitude = runif(n, 200, 900),
                  ser = sample(c("A", "B"), n, TRUE))
  d$type_sylviculture <- ifelse(runif(n) < plogis((d$P2 - 6) / pente_ps), niveaux[1], niveaux[2])
  d$famille_biodiversite <- 30 + 4 * d$P2 + effet * (d$type_sylviculture == niveaux[1]) +
    stats::rnorm(n, 0, 3)
  d$famille_production <- 50 + 2 * d$P2 + stats::rnorm(n, 0, 3)
  d
}

test_that("effet_gestion recovers a known effect and a null one", {
  skip_if_not_installed("ranger")
  d <- .eg_sim()
  naif <- diff(rev(tapply(d$famille_biodiversite, d$type_sylviculture, mean)))
  e <- effet_gestion(d, reference = "regulier", n_boot = 5)
  expect_s3_class(e, "effet_gestion")
  expect_equal(e$apprenant, "ranger")
  expect_equal(e$covariables, c("P2", "altitude", "ser"))
  r <- e$resume
  expect_equal(r$statut, c("calcule", "calcule"))
  bio <- r[r$resultat == "famille_biodiversite", ]
  prod <- r[r$resultat == "famille_production", ]
  expect_gt(naif, 12)                                 # confusion par P2
  expect_true(bio$ic_bas <= 8 + 1.5 && bio$ic_haut >= 8 - 1.5)
  expect_gt(bio$ic_bas, 0)
  expect_true(prod$ic_bas <= 0 && prod$ic_haut >= 0)
  expect_gte(bio$part_support, 0.7)
  # table par unite
  u <- e$unites
  expect_true(all(c("unite", "traitement", "resultat", "effet", "ic_bas", "ic_haut",
                    "support") %in% names(u)))
  expect_true(all(is.na(u$effet[!u$support])))
  expect_true(all(!is.na(u$effet[u$support])))
  expect_output(print(e), "not a proven causal effect")
})

test_that("effet_gestion refuses without overlap or with too few units", {
  d <- .eg_sim(pente_ps = 0.01)                       # traitement = P2 > 6
  e <- effet_gestion(d, reference = "regulier", n_boot = 2)
  expect_equal(unique(e$resume$statut), "recouvrement_insuffisant")
  expect_true(all(is.na(e$resume$effet_moyen)))
  expect_equal(nrow(e$unites), 0)

  petit <- .eg_sim(n = 30)
  e2 <- effet_gestion(petit, reference = "regulier", min_par_traitement = 20, n_boot = 2)
  expect_equal(unique(e2$resume$statut), "trop_peu_unites")
})

test_that("effet_gestion handles several levels, sf input and the lm fallback", {
  d <- .eg_sim(n = 240)
  d$type_sylviculture[seq(1, 240, by = 3)] <- "libre_evolution"
  pts <- sf::st_as_sf(cbind(d, x = seq_len(nrow(d)), y = 0), coords = c("x", "y"), crs = 2154)
  local_mocked_bindings(.eg_ranger_ok = function() FALSE, .package = "nemeton")
  e <- effet_gestion(pts, reference = "regulier", n_boot = 3, methode = "t_learner")
  expect_equal(e$apprenant, "lm")
  expect_equal(e$methode, "t_learner")
  expect_setequal(unique(e$resume$traitement), c("irregulier", "libre_evolution"))
  expect_equal(nrow(e$resume), 4)                     # 2 contrastes x 2 familles
  bio <- e$resume[e$resume$traitement == "irregulier" & e$resume$resultat == "famille_biodiversite", ]
  expect_equal(bio$statut, "calcule")
  expect_lt(abs(bio$effet_moyen - 8), 3)
  # reference par defaut : le niveau le plus frequent
  e_def <- effet_gestion(d, resultats = "famille_production", n_boot = 2)
  expect_equal(e_def$reference, names(sort(table(d$type_sylviculture), decreasing = TRUE))[1])
})

test_that("effet_gestion validates its arguments", {
  d <- .eg_sim(n = 60)
  expect_error(effet_gestion(d, traitement = "absent"), "not found")
  expect_error(effet_gestion(d, resultats = "absent"), "missing")
  expect_error(effet_gestion(d, reference = "taillis"), "not a level")
  d1 <- d; d1$type_sylviculture <- "regulier"
  expect_error(effet_gestion(d1), "two levels")
  expect_error(effet_gestion(d, support_min = 2), "\\[0, 1\\]")
  expect_error(effet_gestion(d, n_boot = 1), "at least 2")
})

test_that("effet_gestion without covariates gives an unadjusted Welch comparison", {
  # jeu a la main : traitement 12, 14, 16, 18, 20 (moy 16) ; reference 4, 6, 8, 10, 12 (moy 8)
  d <- data.frame(type_sylviculture = rep(c("irregulier", "regulier"), each = 5),
                  famille_biodiversite = c(12, 14, 16, 18, 20, 4, 6, 8, 10, 12))
  e <- effet_gestion(d, reference = "regulier", covariables = character(0),
                     min_par_traitement = 5L)
  expect_equal(e$ajustement, "aucun")
  r <- e$resume
  expect_equal(r$ajustement, "aucun")
  expect_equal(r$statut, "calcule")
  expect_equal(r$effet_moyen, 8)
  # var = 10 par groupe, se = sqrt(2 + 2) = 2, ddl = 8, IC 90 % = 8 -/+ qt(0.95, 8) * 2
  expect_equal(r$ic_bas, 8 - 1.859548 * 2, tolerance = 1e-6)
  expect_equal(r$ic_haut, 8 + 1.859548 * 2, tolerance = 1e-6)
  expect_true(is.na(r$part_support))
  expect_equal(nrow(e$unites), 0L)
  # accord avec t.test (Welch)
  tt <- stats::t.test(d$famille_biodiversite[1:5], d$famille_biodiversite[6:10], conf.level = 0.9)
  expect_equal(c(r$ic_bas, r$ic_haut), as.numeric(tt$conf.int), tolerance = 1e-8)
  expect_output(print(e), "UNADJUSTED")
})

test_that("effet_gestion falls back to the unadjusted comparison when no covariate is present", {
  d <- .eg_sim(n = 60)
  d <- d[, c("type_sylviculture", "famille_production")]
  e <- effet_gestion(d, reference = "regulier", min_par_traitement = 5L)
  expect_equal(e$ajustement, "aucun")
  expect_equal(e$covariables, character(0))
  expect_equal(e$resume$statut, "calcule")
})

test_that("unadjusted: both groups constant gives sans_variation, no interval", {
  d <- data.frame(type_sylviculture = rep(c("irregulier", "regulier"), each = 10),
                  famille_biodiversite = rep(c(60, 45), each = 10))
  e <- effet_gestion(d, reference = "regulier", covariables = character(0))
  r <- e$resume
  expect_equal(r$statut, "sans_variation")
  expect_equal(r$effet_moyen, 15)            # 60 - 45, exact
  expect_true(is.na(r$ic_bas) && is.na(r$ic_haut))
  expect_equal(r$ajustement, "aucun")
})

test_that("unadjusted: one constant group keeps a finite Welch interval", {
  y1 <- c(10, 12, 14, 16, 18, 20, 22, 24, 26, 28)   # moy 19, var 33.33
  d <- data.frame(type_sylviculture = rep(c("irregulier", "regulier"), each = 10),
                  famille_biodiversite = c(y1, rep(5, 10)))
  r <- effet_gestion(d, reference = "regulier", covariables = character(0))$resume
  expect_equal(r$statut, "calcule")
  expect_equal(r$effet_moyen, 14)
  tt <- stats::t.test(y1, rep(5, 10), conf.level = 0.9)
  expect_equal(c(r$ic_bas, r$ic_haut), as.numeric(tt$conf.int), tolerance = 1e-8)
  expect_true(is.finite(r$ic_bas) && r$ic_haut > r$ic_bas)
})

test_that("unadjusted: an ordinary two-group case is not sans_variation", {
  set.seed(2)
  d <- data.frame(type_sylviculture = rep(c("irregulier", "regulier"), each = 12),
                  famille_biodiversite = c(rnorm(12, 60), rnorm(12, 50)))
  r <- effet_gestion(d, reference = "regulier", covariables = character(0))$resume
  expect_equal(r$statut, "calcule")
  expect_false(anyNA(c(r$ic_bas, r$ic_haut)))
})

test_that("effet_gestion unadjusted still refuses too few units", {
  d <- data.frame(type_sylviculture = c("a", "a", "b", "b"), famille_x = c(1, 2, 3, 4))
  e <- effet_gestion(d, reference = "b", covariables = character(0))
  expect_equal(e$resume$statut, "trop_peu_unites")
})

test_that("effet_gestion with covariates is unchanged and tagged aipw", {
  d <- .eg_sim(n = 120, graine = 3)
  e <- effet_gestion(d, reference = "regulier", n_boot = 5)
  expect_equal(e$ajustement, "aipw")
  expect_true(all(e$resume$ajustement == "aipw"))
  expect_true(all(e$resume$statut == "calcule"))
  expect_gt(nrow(e$unites), 0L)
  expect_false(is.na(e$resume$part_support[1]))
})

# --- mission 303c : voie ajustee sans variation, valeurs infinies -----------

.eg_const <- function(n = 40, y1 = 60, y0 = 45, graine = 4) {
  set.seed(graine)
  d <- data.frame(P2 = runif(n, 2, 10), altitude = runif(n, 200, 900))
  d$type_sylviculture <- rep(c("irregulier", "regulier"), each = n / 2)
  d$P2 <- d$P2 + 0.3 * (d$type_sylviculture == "irregulier")  # recouvrement large
  d$famille_biodiversite <- ifelse(d$type_sylviculture == "irregulier", y1, y0)
  d
}

test_that("adjusted: both groups constant gives sans_variation, no interval", {
  for (app in c("lm", "ranger")) {
    if (app == "ranger") skip_if_not_installed("ranger")
    testthat::local_mocked_bindings(.eg_ranger_ok = function() app == "ranger")
    e <- effet_gestion(.eg_const(), reference = "regulier", n_boot = 5)
    r <- e$resume
    expect_equal(r$ajustement, "aipw")
    expect_equal(r$statut, "sans_variation")
    expect_equal(r$effet_moyen, 15)
    expect_true(is.na(r$ic_bas) && is.na(r$ic_haut))
    expect_false(is.na(r$part_support))
    expect_equal(nrow(e$unites), 0L)
  }
})

test_that("adjusted: one constant group stays calcule with a real interval", {
  d <- .eg_const()
  set.seed(5)
  irr <- d$type_sylviculture == "irregulier"
  d$famille_biodiversite[!irr] <- 45 + 2 * d$P2[!irr] + rnorm(sum(!irr), 0, 2)
  r <- effet_gestion(d, reference = "regulier", n_boot = 5)$resume
  expect_equal(r$statut, "calcule")
  expect_true(is.finite(r$ic_bas) && r$ic_haut > r$ic_bas)
})

test_that("adjusted: ordinary case unchanged (frozen values)", {
  d <- .eg_sim(n = 120, graine = 3)
  r <- effet_gestion(d, reference = "regulier", n_boot = 5)$resume
  expect_true(all(r$statut == "calcule"))
  # valeurs rendues par le code d'avant la mission 303c (identiques au bit pres)
  expect_equal(r$effet_moyen, c(7.8871374925083, 0.512047965577023), tolerance = 1e-6)
  expect_equal(r$ic_bas, c(4.55110868843024, -1.65320295457068), tolerance = 1e-6)
  expect_true(all(r$ic_haut > r$ic_bas))
})

test_that("non-finite score is treated as NA, both ways", {
  d <- .eg_const(n = 60)
  set.seed(6)
  d$famille_biodiversite <- d$famille_biodiversite + rnorm(60)
  dinf <- d; dna <- d
  dinf$famille_biodiversite[c(3, 40)] <- c(Inf, -Inf)
  dna$famille_biodiversite[c(3, 40)] <- NA
  for (cov in list(character(0), c("P2", "altitude"))) {
    a <- effet_gestion(dinf, reference = "regulier", covariables = cov, n_boot = 5)$resume
    b <- effet_gestion(dna, reference = "regulier", covariables = cov, n_boot = 5)$resume
    expect_equal(a, b)
    expect_equal(a$statut, "calcule")
    expect_true(is.finite(a$effet_moyen))
  }
  dnan <- d; dnan$famille_biodiversite[3] <- NaN
  dna1 <- d; dna1$famille_biodiversite[3] <- NA
  expect_equal(effet_gestion(dnan, reference = "regulier", covariables = character(0))$resume,
               effet_gestion(dna1, reference = "regulier", covariables = character(0))$resume)
})

test_that("non-finite scores count against min_par_traitement", {
  d <- data.frame(type_sylviculture = rep(c("irregulier", "regulier"), each = 10),
                  famille_biodiversite = c(1:10, 11:20) + 0.5)
  d$famille_biodiversite[1] <- Inf
  r <- effet_gestion(d, reference = "regulier", covariables = character(0))$resume
  expect_equal(r$statut, "trop_peu_unites")
})

test_that("both ways detect sans_variation with float noise (1e-12 on scores of ~50)", {
  d <- .eg_const()
  set.seed(7)
  d$famille_biodiversite <- d$famille_biodiversite + rnorm(nrow(d), 0, 1e-12)
  expect_equal(effet_gestion(d, reference = "regulier", covariables = character(0))$resume$statut,
               "sans_variation")
  expect_equal(effet_gestion(d, reference = "regulier", n_boot = 5)$resume$statut,
               "sans_variation")
})

test_that("adjusted: min_par_traitement counts units in the support", {
  # 15 par groupe, part du support 0,77, mais 8 unites traitees dans le support
  set.seed(32)
  n <- 30
  d <- data.frame(type_sylviculture = rep(c("irregulier", "regulier"), each = 15),
                  altitude = runif(n, 200, 900))
  d$P2 <- c(rnorm(15, 5, 1.3), rnorm(15, 4, 1.3))
  d$famille_biodiversite <- 30 + 2 * d$P2 + rnorm(n)
  r <- effet_gestion(d, reference = "regulier", n_boot = 5, min_par_traitement = 10L)$resume
  expect_gte(r$n_traite, 10L); expect_gte(r$n_reference, 10L)
  expect_gte(r$part_support, 0.7)
  expect_equal(r$statut, "trop_peu_unites")
  expect_true(is.na(r$effet_moyen))
  r0 <- effet_gestion(d, reference = "regulier", n_boot = 5, min_par_traitement = 5L)$resume
  expect_equal(r0$statut, "calcule")
})
