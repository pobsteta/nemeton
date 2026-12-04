# Noyau FORDEAD natif : le coeur Rust rend exactement les memes couches que le repli R
# (spec 075, etape 3 ; ADR 0003). Forcer un moteur : `moteur = "r"` ou `moteur = "rust"` ;
# `options(nemeton.rust = FALSE)` force aussi le repli R.
# Fichier distinct du fichier d'acceptation (ecrit par le testeur, jamais modifie).

serie_aleatoire <- function(np = 400L, ns = 70L, graine = 42L) {
  set.seed(graine)
  dates <- as.Date("2017-01-02") + 6 * (0:(52L + ns - 1L))
  nt <- length(dates)
  t_j <- as.numeric(dates - as.Date("2015-01-01"))
  w <- 2 * pi * t_j / 365.25
  base <- 0.55 + 0.08 * sin(w) + 0.03 * cos(w)
  crswir <- matrix(rep(base, each = np), np, nt) + matrix(rnorm(np * nt, sd = 0.03), np, nt)
  # des pics (anomalies), des NA, des masques et du sol nu aleatoires
  crswir[matrix(runif(np * nt) < 0.12, np, nt)] <- NA_real_
  pics <- matrix(runif(np * nt) < 0.15, np, nt)
  crswir[pics & !is.na(crswir)] <- crswir[pics & !is.na(crswir)] + 0.25
  invalide <- matrix(runif(np * nt) < 0.3, np, nt)
  invalide[is.na(crswir)] <- runif(sum(is.na(crswir))) < 0.5
  stop_mask <- matrix(runif(np * nt) < 0.05, np, nt)
  list(crswir = crswir, invalide = invalide, stop_mask = stop_mask, dates = dates,
       fin = dates[52])
}

lance_moteur <- function(s, moteur, ...) {
  nemeton:::.fordead_natif_noyau(s$crswir, s$invalide, s$stop_mask, s$dates, s$fin,
                                 moteur = moteur, ...)
}

test_that("Rust et repli R rendent les memes couches (serie aleatoire, 12 % de NA)", {
  skip_if_not(nemeton:::.fordead_natif_rust_disponible(), "noyau Rust non compile")
  s <- serie_aleatoire()
  r_r <- lance_moteur(s, "r")
  r_rs <- lance_moteur(s, "rust")
  expect_setequal(names(r_rs), names(r_r))
  for (k in names(r_r)) {
    expect_identical(r_rs[[k]], r_r[[k]], info = k)
  }
  # la serie a de quoi exercer les branches : anomalies confirmees, sol nu, masques
  expect_gt(sum(r_r$anomaly_confirmed), 0)
  expect_gt(sum(r_r$stop_confirmed), 0)
  expect_gt(max(r_r$consecutive_detections), 2L)
})

test_that("Rust et repli R : relecture float32 et seuil plus haut", {
  skip_if_not(nemeton:::.fordead_natif_rust_disponible(), "noyau Rust non compile")
  s <- serie_aleatoire(np = 150L, graine = 7L)
  a <- lance_moteur(s, "r", relecture_f32 = TRUE, seuil_anomalie = 0.2)
  b <- lance_moteur(s, "rust", relecture_f32 = TRUE, seuil_anomalie = 0.2)
  expect_identical(b, a)
})

test_that("moteur = 'rust' sans crate : erreur claire ; options(nemeton.rust = FALSE) force le repli R", {
  s <- serie_aleatoire(np = 20L, ns = 10L)
  withr::with_options(list(nemeton.rust = FALSE), {
    expect_false(nemeton:::.fordead_natif_rust_disponible())
    expect_error(lance_moteur(s, "rust"), "Rust")
    r_auto <- lance_moteur(s, "auto")
    expect_identical(r_auto, lance_moteur(s, "r"))
  })
})

test_that("detections consecutives : uint8, repasse a 0 apres 255 (comme numpy)", {
  skip_if_not(nemeton:::.fordead_natif_rust_disponible(), "noyau Rust non compile")
  # un pixel en anomalie continue pendant 260 dates suivies
  ns <- 260L
  dates <- as.Date("2017-01-02") + 3 * (0:(52L + ns - 1L))
  nt <- length(dates)
  t_j <- as.numeric(dates - as.Date("2015-01-01"))
  base <- 0.55 + 0.08 * sin(2 * pi * t_j / 365.25)
  crswir <- matrix(base, 1L, nt)
  crswir[1, 53:nt] <- crswir[1, 53:nt] + 0.4
  s <- list(crswir = crswir, invalide = matrix(FALSE, 1L, nt), stop_mask = matrix(FALSE, 1L, nt),
            dates = dates, fin = dates[52])
  r_r <- lance_moteur(s, "r")
  r_rs <- lance_moteur(s, "rust")
  expect_identical(r_rs$consecutive_detections, r_r$consecutive_detections)
  expect_equal(max(r_r$consecutive_detections), 255L)
  expect_equal(as.integer(r_r$consecutive_detections[1, 256:259]), c(254L, 255L, 0L, 1L))
})
