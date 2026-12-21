# Mission 327 : temps de rotation par bloc d'UGF (temps_rotation_blocs()).
testthat::local_edition(3)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)

# Langue fixee par test (restauree en sortie, pas de fuite vers les autres fichiers)
local_langue <- function(lang, env = parent.frame()) {
  lang0 <- get_language()
  withr::defer(.nemeton_env$language <- lang0, envir = env)
  .nemeton_env$language <- lang
}

# Resultat factice au format de temps_rotation_capital() : un seul temps utile (vol$brut), les autres NA.
res <- function(bas, central, haut, statut = "indicatif") {
  b <- function(x) list(bas = x[[1]], central = x[[2]], haut = x[[3]], raison = NA_character_)
  na <- list(bas = NA_real_, central = NA_real_, haut = NA_real_, raison = "donnee_absente")
  list(vol = list(brut = b(c(bas, central, haut)), net_fond = na, net_risque = na),
       val = list(reference = na, mesure = na, net = na), statut = statut)
}
temps <- function(x, nom = "vol_brut", bloc = NULL) {
  r <- x$rotation[x$rotation$temps == nom, ]
  if (!is.null(bloc)) r <- r[r$bloc == bloc, ]
  r
}
ugf3 <- function() data.frame(id_ugf = c("a", "b", "c"), essence = "chene", type_peuplement = "futaie",
                              surface_ha = c(2, 3, 5), stringsAsFactors = FALSE)

test_that("agregation ponderee par la surface, verifiee a la main sur 3 UGF", {
  rots <- list(res(10, 20, 40), res(20, 30, 50), res(30, 50, 70))
  r <- temps(temps_rotation_blocs(ugf3(), rots))
  expect_equal(nrow(r), 1L)
  expect_equal(r$central, (2 * 20 + 3 * 30 + 5 * 50) / 10)   # 38
  expect_equal(r$bas, (2 * 10 + 3 * 20 + 5 * 30) / 10)       # 23
  expect_equal(r$haut, (2 * 40 + 3 * 50 + 5 * 70) / 10)      # 58
  expect_equal(c(r$n_comptees, r$n_ugf, r$surface_couverte_ha, r$surface_ha), c(3, 3, 10, 10))
})

test_that("une UGF en NA est exclue de la moyenne et comptee", {
  rots <- list(res(10, 20, 40), res(NA, NA, NA), res(30, 50, 70))
  r <- temps(temps_rotation_blocs(ugf3(), rots))
  expect_equal(r$central, (2 * 20 + 5 * 50) / 7)
  expect_equal(c(r$n_comptees, r$n_ugf, r$surface_couverte_ha, r$surface_ha), c(2, 3, 7, 10))
  expect_identical(r$raison, "ugf_exclues")
  expect_identical(r$statut, "indicatif")
  # un echec (NULL, try-error) compte aussi comme exclu
  r2 <- temps(temps_rotation_blocs(ugf3(), list(res(10, 20, 40), NULL, structure("x", class = "try-error"))))
  expect_equal(r2$central, 20); expect_equal(r2$n_comptees, 1L)
})

test_that("un bloc d'une seule UGF redonne exactement sa rotation", {
  u <- ugf3()[1, ]
  x <- temps_rotation_blocs(u, list(res(10.5, 21.25, 43)))
  r <- temps(x)
  expect_identical(c(r$bas, r$central, r$haut), c(10.5, 21.25, 43))
  # avec la vraie fonction
  vrai <- suppressWarnings(temps_rotation_capital(vr_ugf_l3a(volume_m3_ha = 46),
            production = list(central = 0.8, bas = 0.6, haut = 1.0, nature = "mesuree"),
            mortalite = vr_mortalite(m_fond = 0.0010, m_cata = 0.0016)))
  rb <- temps(temps_rotation_blocs(data.frame(essence = "chene", type_peuplement = "futaie", surface_ha = 4), list(vrai)),
              "vol_net_risque")
  expect_identical(c(rb$bas, rb$central, rb$haut), c(vrai$vol$net_risque$bas, vrai$vol$net_risque$central, vrai$vol$net_risque$haut))
})

test_that("croisement essence x type : quatre blocs, pas deux", {
  u <- data.frame(essence = c("chene", "chene", "hetre", "hetre"),
                  type_peuplement = c("futaie", "taillis", "futaie", "taillis"), surface_ha = 1)
  x <- temps_rotation_blocs(u, rep(list(res(1, 2, 3)), 4))
  expect_equal(nrow(x$blocs), 4L)
  expect_equal(x$blocs$n_ugf, rep(1L, 4))
})

test_that("type manquant : la classe CarHab le remplace, et la sortie le dit", {
  local_langue("fr")
  u <- data.frame(essence = c("chene", "chene", "chene"), type_peuplement = c("futaie", NA, ""),
                  carhab = c("G1.A", "G1.A", "G1.A"), surface_ha = 1, stringsAsFactors = FALSE)
  x <- temps_rotation_blocs(u, rep(list(res(1, 2, 3)), 3))
  expect_equal(nrow(x$blocs), 2L)
  c1 <- x$blocs[x$blocs$type_source == "carhab", ]
  expect_equal(c1$n_ugf, 2L); expect_identical(c1$type, "G1.A")
  expect_match(c1$remarque, "CarHab")
  expect_true(is.na(x$blocs$remarque[x$blocs$type_source == "type"]))
  local_langue("en")
  expect_match(temps_rotation_blocs(u, rep(list(res(1, 2, 3)), 3))$blocs$remarque[2], "CarHab class stands in")
})

test_that("ni type ni CarHab : bloc « type inconnu », dit", {
  local_langue("fr")
  u <- data.frame(essence = "chene", type_peuplement = NA, surface_ha = 1)
  x <- temps_rotation_blocs(u, list(res(1, 2, 3)))
  expect_identical(x$blocs$type_source, "inconnu")
  expect_match(x$blocs$remarque, "type inconnu")
  expect_match(x$blocs$bloc, "type inconnu")
})

test_that("essence manquante : bloc a part, dit, jamais rattache", {
  local_langue("fr")
  u <- data.frame(essence = c("chene", NA, ""), type_peuplement = "futaie", surface_ha = 1)
  x <- temps_rotation_blocs(u, rep(list(res(1, 2, 3)), 3))
  expect_equal(nrow(x$blocs), 2L)
  inc <- x$blocs[is.na(x$blocs$essence), ]
  expect_equal(inc$n_ugf, 2L); expect_match(inc$remarque, "Essence principale absente")
  expect_equal(x$blocs$n_ugf[!is.na(x$blocs$essence)], 1L)
})

test_that("contre-epreuve : casser le croisement fait echouer les attentes", {
  u <- data.frame(essence = c("chene", "chene"), type_peuplement = c("futaie", "taillis"), surface_ha = 1)
  rots <- list(res(1, 10, 20), res(1, 30, 40))
  x <- temps_rotation_blocs(u, rots)
  expect_equal(sort(temps(x)$central), c(10, 30))
  # croisement casse (essence seule) : un seul bloc de moyenne 20 -> les deux attentes ci-dessus echouent
  casse <- temps_rotation_blocs(transform(u, type_peuplement = "futaie"), rots)
  expect_equal(nrow(casse$blocs), 1L)
  expect_failure(expect_equal(sort(temps(casse)$central), c(10, 30)))
})

test_that("entrees invalides : erreur de classe dediee", {
  expect_error(temps_rotation_blocs(list(), list()), class = "nemeton_vr_rotation_blocs")
  expect_error(temps_rotation_blocs(ugf3(), list(res(1, 2, 3))), class = "nemeton_vr_rotation_blocs")
})

test_that("CarHab futaie et type futaie : deux blocs, cles et libelles distincts, liaison par cle_bloc", {
  u <- data.frame(essence = "chene", type_peuplement = c("futaie", NA), carhab = c(NA, "futaie"), surface_ha = 1)
  x <- temps_rotation_blocs(u, list(res(1, 10, 20), res(1, 30, 40)))
  expect_equal(nrow(x$blocs), 2L)
  expect_false(anyDuplicated(x$blocs$cle_bloc) > 0)
  expect_false(anyDuplicated(x$blocs$bloc) > 0)
  expect_true(any(grepl("CarHab", x$blocs$bloc)))
  expect_setequal(x$rotation$cle_bloc, x$blocs$cle_bloc)
  vol <- x$rotation[x$rotation$temps == "vol_brut", ]
  expect_equal(vol$central[match(x$blocs$cle_bloc, vol$cle_bloc)], c(10, 30))
})

test_that("essence inconnue croisee par type : futaie et taillis = deux blocs, chacun son type", {
  local_langue("fr")
  u <- data.frame(essence = NA, type_peuplement = c("futaie", "taillis"), surface_ha = 1)
  x <- temps_rotation_blocs(u, rep(list(res(1, 2, 3)), 2))
  expect_equal(nrow(x$blocs), 2L)
  expect_setequal(x$blocs$type, c("futaie", "taillis"))
  expect_false(anyDuplicated(x$blocs$bloc) > 0)
  # sans type : CarHab, jamais le type de la premiere UGF
  u2 <- data.frame(essence = NA, type_peuplement = c("futaie", NA), carhab = c(NA, "G1"), surface_ha = 1)
  x2 <- temps_rotation_blocs(u2, rep(list(res(1, 2, 3)), 2))
  expect_setequal(paste(x2$blocs$type, x2$blocs$type_source), c("futaie type", "G1 carhab"))
})

test_that("rotations nommee : noms partiels -> erreur ; sans nom -> position ; noms complets -> par id", {
  u <- ugf3(); r <- list(res(10, 20, 40), res(20, 30, 50), res(30, 50, 70))
  expect_error(temps_rotation_blocs(u, setNames(r, c("a", "b", "zz"))), class = "nemeton_vr_rotation_blocs")
  expect_error(temps_rotation_blocs(u, setNames(r, c("a", "a", "b"))), class = "nemeton_vr_rotation_blocs")
  expect_no_error(temps_rotation_blocs(u, r))
  a <- temps(temps_rotation_blocs(u, setNames(rev(r), c("c", "b", "a"))))
  b <- temps(temps_rotation_blocs(u, r))
  expect_equal(a$central, b$central)
})

test_that("les indicatif_raisons des UGF comptees sont propagees (union)", {
  r1 <- res(10, 20, 40); r1$indicatif_raisons <- c("lambda_provisoire", "production_synthetique")
  r2 <- res(20, 30, 50); r2$indicatif_raisons <- "lambda_provisoire"
  x <- temps(temps_rotation_blocs(ugf3()[1:2, ], list(r1, r2)))
  expect_setequal(strsplit(x$raison, "; ")[[1]], c("lambda_provisoire", "production_synthetique"))
})
