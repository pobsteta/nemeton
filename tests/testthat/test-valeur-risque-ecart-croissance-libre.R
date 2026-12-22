# ecart_croissance_libre() (mission 330). La reference IFN est figee pour les
# calculs a la main : mse = 0,25 => demi-intervalle 1,96 x 0,5 = 0,98.

fige <- function(env = parent.frame()) {
  testthat::local_mocked_bindings(
    ifn_production_reference = function(ser = NULL, attribut = "pv",
                                        groupe = "tous", ...) {
      stopifnot(attribut == "pv", groupe == "tous")
      niveau <- if (is.null(ser) || ser == "Z99") "national" else
        if (ser == "C99") "greco" else "ser"
      data.frame(valeur = 8, mse = 0.25, niveau_utilise = niveau,
                 nature = "fay_herriot",
                 campagnes = "2019,2020", stringsAsFactors = FALSE)
    },
    .package = "nemeton", .env = env)
}

# 2019-01-01 -> 2024-01-01 : 1826 jours, soit 4,99931 ans.
D <- 1826 / 365.25

ecl <- function(v0 = 100, v1 = 150, t0 = "2019-01-01", t1 = "2024-01-01",
                ser = "C20", ...) {
  ecart_croissance_libre(v0, v1, t0, t1, ser, ...)
}

test_that("trois UGF calculees a la main", {
  fige()
  r <- ecl(v0 = c(100, 200, 50), v1 = c(150, 180, 90),
           prelevements = c(0, 60, NA), id_ugf = c("a", "b", "c"))
  expect_equal(r$id_ugf, c("a", "b", "c"))
  expect_equal(r$duree_ans, rep(D, 3))
  expect_equal(r$variation_m3_ha_an, c(50, -20, 40) / D)
  expect_equal(r$prelevements_m3_ha_an, c(0, 60 / D, NA))
  expect_equal(r$croissance_observee_m3_ha_an, c(50 / D, 40 / D, NA))
  expect_equal(r$croissance_libre_m3_ha_an, rep(8, 3))
  expect_equal(r$croissance_libre_bas, rep(7.02, 3))
  expect_equal(r$croissance_libre_haut, rep(8.98, 3))
  expect_equal(r$ecart_m3_ha_an, c(50, -20, 40) / D - 8)
  expect_equal(r$ecart_bas, r$ecart_m3_ha_an - 0.98)
  expect_equal(r$ecart_haut, r$ecart_m3_ha_an + 0.98)
  expect_equal(r$statut, rep("ok", 3))
  expect_equal(r$reference_type, rep("brute", 3))
})

test_that("des volumes en m3 avec la surface donnent les memes rythmes", {
  fige()
  a <- ecl(prelevements = 30)
  b <- ecl(v0 = 400, v1 = 600, prelevements = 120, surface_ha = 4)
  expect_equal(b, a)
  s <- ecl(surface_ha = c(0, NA))
  expect_equal(s$statut, rep("donnees_manquantes", 2))
  expect_true(all(is.na(s$variation_m3_ha_an)))
})

test_that("prelevements inconnus (NA, le defaut) ne valent pas 0", {
  fige()
  inconnu <- ecl()
  nul <- ecl(prelevements = 0)
  expect_true(is.na(inconnu$croissance_observee_m3_ha_an))
  expect_equal(nul$croissance_observee_m3_ha_an, 50 / D)
  expect_equal(inconnu$ecart_m3_ha_an, nul$ecart_m3_ha_an)
})

test_that("un an calendaire suffit, un jour de moins non", {
  fige()
  r <- ecl(t0 = "2021-01-01", t1 = c("2022-01-01", "2021-12-31", "2020-01-01"))
  expect_equal(r$statut, c("ok", "periode_trop_courte", "periode_trop_courte"))
  expect_equal(is.na(r$ecart_m3_ha_an), c(FALSE, TRUE, TRUE))
  expect_equal(is.na(r$variation_m3_ha_an), c(FALSE, TRUE, TRUE))
  expect_equal(r$croissance_libre_m3_ha_an, rep(8, 3))
})

test_that("une UGF identique a la reference a un ecart nul", {
  fige()
  r <- ecl(v0 = 100, v1 = 100 + 8 * D)
  expect_equal(r$ecart_m3_ha_an, 0)
})

test_that("SER inconnue, absente, repli et reference synthetique sont dits", {
  fige()
  r <- ecl(ser = c(NA, "Z99", "C99", "C20"))
  expect_equal(r$statut, c(rep("ser_inconnue", 3), "ok"))
  expect_equal(r$niveau_utilise, c("national", "national", "greco", "ser"))
  expect_match(r$message[3], "GRECO")
})

test_that("statut indicatif pour une SER connue en repli ou synthetique", {
  testthat::local_mocked_bindings(
    ifn_production_reference = function(ser = NULL, ...) {
      data.frame(valeur = 8, mse = 0.25,
                 niveau_utilise = if (ser == "C20") "greco" else "ser",
                 nature = if (ser == "C20") "direct" else "fay_herriot+synthetique",
                 campagnes = "2020", stringsAsFactors = FALSE)
    },
    .package = "nemeton")
  expect_equal(ecl(ser = c("C20", "C30"))$statut, c("indicatif", "indicatif"))
})

test_that("reference reelle : celle d'ifn_production_reference(), sans la modifier", {
  r <- ecl(ser = c("C20", NA))
  a <- ifn_production_reference("C20", attribut = "pv", groupe = "tous")
  b <- ifn_production_reference(NULL, attribut = "pv", groupe = "tous")
  expect_equal(r$croissance_libre_m3_ha_an, c(a$valeur, b$valeur))
  expect_equal(r$croissance_libre_bas,
               c(a$valeur - 1.96 * sqrt(a$mse), b$valeur - 1.96 * sqrt(b$mse)))
  expect_equal(r$niveau_utilise, c(a$niveau_utilise, "national"))
  expect_equal(r$campagnes, c(a$campagnes, b$campagnes))
  expect_equal(r$statut[2], "ser_inconnue")
})

test_that("messages FR et EN : comparaison, pas preuve ; jamais d'effet", {
  fige()
  avant <- nemeton:::get_language()
  on.exit(nemeton_set_language(avant), add = TRUE)
  attendus <- c(fr = "Comparaison, pas preuve", en = "A comparison, not a proof")
  for (lang in names(attendus)) {
    suppressMessages(nemeton_set_language(lang))
    r <- ecl(ser = c("C20", NA, "C20", "C20"),
             t1 = c("2024-01-01", "2024-01-01", "2019-06-01", NA))
    expect_true(all(grepl(attendus[[lang]], r$message, fixed = TRUE)))
    cles <- grep("^ecl_", names(nemeton:::.messages[[lang]]), value = TRUE)
    expect_length(cles, 9)
    textes <- unlist(nemeton:::.messages[[lang]][cles])
    expect_false(any(grepl("effet|effect", textes, ignore.case = TRUE)))
    expect_false(any(grepl("^ecl_", r$message)))
  }
  expect_false(any(grepl("effet|effect", names(r), ignore.case = TRUE)))
})

test_that("entrees invalides refusees", {
  cl <- "nemeton_ecart_croissance_libre_entree"
  expect_error(ecl(v0 = -1), class = cl)
  expect_error(ecl(prelevements = -5), class = cl)
  expect_error(ecl(v0 = c(1, 2, 3), v1 = c(1, 2)), class = cl)
})
