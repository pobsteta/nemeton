# Mission 261 (dev) : branches de bilan_elargi() non couvertes par le testeur.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

test_that("bilan_elargi : mutation stock valorise ou biodiversite additionnee detectee", {
  r <- bilan_elargi(vr_bilan_l4(), volumes = vr_volumes_l4(), biodiversite = vr_biodiv_l4(), prix_carbone = 50)
  # le flux seul est valorise : jamais le stock (58,5 tC/ha x 10 ha x 44/12 x 50)
  expect_false(isTRUE(all.equal(r$carbone$valeur_carbone_eur, r$carbone$C_t0_tC_ha * 10 * 44 / 12 * 50)))
  expect_equal(r$carbone$valeur_carbone_eur, r$carbone$dC_tC * 44 / 12 * 50)
  expect_false(any(c("total", "euros") %in% names(r$biodiversite)))
  expect_null(r$carbone$stock_valeur)
})

test_that("bilan_elargi : prix invalide, edition inconnue, volumes et annee absents", {
  b <- vr_bilan_l4()
  expect_error(bilan_elargi(b, vr_volumes_l4(), prix_carbone = "a"), class = "nemeton_vr_prix_invalide")
  expect_error(bilan_elargi(b, vr_volumes_l4(), prix_carbone = list(edition = "x")), class = "nemeton_vr_prix_invalide")
  r <- bilan_elargi(b, volumes = NULL)
  expect_true(is.na(r$carbone$dC_tC))
  expect_true("volumes_absents" %in% r$indicatif_raisons)
  v <- vr_volumes_l4(); v$annee <- NULL
  expect_true("annee_absente" %in% bilan_elargi(b, v)$indicatif_raisons)
})

test_that("bilan_elargi : essence inconnue de wood_density.csv, infradensite par defaut, IBP et biodiversite absente", {
  b <- vr_bilan_l4()
  v <- vr_volumes_l4(essence = "ZZZZ"); v$infradensite <- NULL
  r <- suppressWarnings(bilan_elargi(b, v, prix_carbone = 50))
  expect_true("fraction_par_defaut" %in% r$indicatif_raisons)
  expect_true(is.finite(r$carbone$dC_tC))
  bd <- rbind(vr_biodiv_l4(), data.frame(indicateur = "IBP", t0 = 20, t1 = 25, methode_t0 = "ibp", methode_t1 = "ibp"))
  expect_true("IBP" %in% bilan_elargi(b, vr_volumes_l4(), bd, 50)$biodiversite$sensibles$indicateur)
  sans <- bilan_elargi(b, vr_volumes_l4(), NULL, 50)$biodiversite
  expect_true(all(sans$sensibles$raison == "indicateur_absent"))
  expect_match(sans$message, "monetisee|monétisée")
})

test_that("bilan_elargi : annee du bilan hors trajectoire rend NA, jamais 0", {
  v <- vr_volumes_l4(annee = 2024L)
  r <- bilan_elargi(vr_bilan_l4(), v)
  expect_true(is.na(r$carbone$valeur_carbone_eur))
  expect_true("annee_hors_trajectoire" %in% r$indicatif_raisons)
})

test_that("D109 : le motif de L4-T22 attrape les colonnes en euros et laisse passer indicateur", {
  motif <- "total|euro|(^|_)eur(_|$)"
  expect_true(all(grepl(motif, c("valeur_eur", "eur", "total_x", "prix_euro"), ignore.case = TRUE)))
  expect_false(any(grepl(motif, c("indicateur", "valeur", "raison"), ignore.case = TRUE)))
})
