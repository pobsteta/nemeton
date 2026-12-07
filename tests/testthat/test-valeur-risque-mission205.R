# Mission 205 : annees de deflateur non publiees, fourchette appariee, ugf_sans_lien (INTERFACE 42 a 44).
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

# ---- 1. deflateur : annee non publiee ramenee a la derniere annee -----------------------------

serie_2025 <- function() {
  data.frame(annee = 2015:2025, indice = 100 + 2 * (0:10), serie_id = "TEST-2025",
             source = "jeu d'essai", stringsAsFactors = FALSE)
}
inv_2026 <- function() vr_inv_plein(as.Date("2026-06-01"), c(U1 = 500, U2 = 700))

test_that("deflateur : t1 en 2026, serie a 2025 -> indicatif, avertissement, annee ramenee", {
  skip_si_absent("bilan_valeur_risque")
  fl <- vr_paquet(vr_depense("impots_fonciers", "2023-06-01", 100))
  expect_warning(
    r <- bilan_valeur_risque(inv_2026(), vr_inv_plein(VR_T0), flux = fl, prix = vr_prix(),
                             deflateur = serie_2025()),
    class = "nemeton_vr_deflateur_annee_non_publiee")
  expect_identical(r$statut, "indicatif")
  expect_true("deflateur_annee_non_publiee" %in% r$indicatif_raisons)
  expect_identical(r$deflateur$annees_ramenees, 2026L)
  expect_identical(r$deflateur$annee_max, 2025L)
  # pas de deflation entre 2025 et 2026 : un flux de 2025 reste a son montant
  fl25 <- vr_paquet(vr_depense("impots_fonciers", "2025-06-01", 100))
  r25 <- suppressWarnings(bilan_valeur_risque(inv_2026(), vr_inv_plein(VR_T0), flux = fl25,
                                              prix = vr_prix(), deflateur = serie_2025()))
  expect_equal(r25$bilan$depenses_gestion_eur, 100)
})

test_that("deflateur : un flux en 2026 est ramene a 2025 (sans deflation)", {
  skip_si_absent("bilan_valeur_risque")
  fl <- vr_paquet(vr_depense("impots_fonciers", "2026-03-01", 100))
  expect_warning(
    r <- bilan_valeur_risque(inv_2026(), vr_inv_plein(VR_T0), flux = fl, prix = vr_prix(),
                             deflateur = serie_2025()),
    class = "nemeton_vr_deflateur_annee_non_publiee")
  expect_equal(r$bilan$depenses_gestion_eur, 100)
  expect_true("deflateur_annee_non_publiee" %in% r$indicatif_raisons)
})

test_that("deflateur : un seul inventaire avec date_calcul en 2026 ne bloque pas", {
  skip_si_absent("bilan_valeur_risque")
  expect_warning(
    r <- bilan_valeur_risque(vr_inv_plein(VR_T1), flux = vr_paquet(vr_depense("impots_fonciers", "2025-06-01", 100)),
                             date_calcul = "2026-02-01", prix = vr_prix(), deflateur = serie_2025()),
    class = "nemeton_vr_deflateur_annee_non_publiee")
  expect_identical(r$statut, "sans_second_inventaire")
  expect_true("deflateur_annee_non_publiee" %in% r$indicatif_raisons)
})

test_that("deflateur : annee anterieure a la serie reste une erreur ; cas normal inchange", {
  skip_si_absent("bilan_valeur_risque")
  expect_error(
    suppressWarnings(bilan_valeur_risque(vr_inv_plein(VR_T1), vr_inv_plein(as.Date("2010-01-01")),
                                         flux = vr_paquet(vr_depense("impots_fonciers", "2012-06-01", 100)),
                                         prix = vr_prix(), deflateur = serie_2025())),
    class = "nemeton_vr_deflateur_manquant")
  expect_no_warning(
    r <- bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0),
                             flux = vr_paquet(vr_depense("impots_fonciers", "2023-06-01", 100, ug = "U1")),
                             prix = vr_prix(), deflateur = serie_2025()),
    class = "nemeton_vr_deflateur_annee_non_publiee")
  expect_length(r$deflateur$annees_ramenees, 0L)
  expect_false("deflateur_annee_non_publiee" %in% r$indicatif_raisons)
})

test_that("deflateur : un flux de 2026 hors periode ne rend pas un bilan complet indicatif", {
  skip_si_absent("bilan_valeur_risque")
  fl <- vr_paquet(rbind(vr_depense("impots_fonciers", "2024-06-01", 100, ug = "U1"),
                        vr_depense("impots_fonciers", "2026-02-01", 50, ug = "U1")))
  t1 <- vr_inv_plein(as.Date("2025-03-01"), c(U1 = 500, U2 = 700))
  expect_no_warning(
    r <- suppressWarnings(bilan_valeur_risque(t1, vr_inv_plein(VR_T0), flux = fl, prix = vr_prix(),
                                              deflateur = serie_2025())),
    class = "nemeton_vr_deflateur_annee_non_publiee")
  expect_identical(r$statut, "complet")
  expect_length(r$deflateur$annees_ramenees, 0L)
})

# ---- 2. fourchette appariee --------------------------------------------------------------------

vol0 <- c(8, 10, 12, 14, 16, 18)
vol1 <- vol0 + c(2, 2.5, 1.5, 2, 2.2, 1.8)   # croissance quasi constante : ecarts tres peu dispersés
inv0_ech <- function(ids = paste0("P", 1:6)) {
  x <- vr_inv_echantillon(VR_T0, vol_placette = vol0)
  x$id_placette <- ids
  x
}
inv1_ech <- function(ids = paste0("P", 1:6)) {
  x <- vr_inv_echantillon(VR_T1, vol_placette = vol1)
  x$id_placette <- ids
  x
}
demi <- function(r) diff(r$fourchette$variation_capital) / 2

test_that("fourchette appariee : memes placettes -> fourchette resserree, centre inchange", {
  skip_si_absent("bilan_valeur_risque")
  app <- vr_calcul(NULL, inv0_ech(), inv1_ech())
  ind <- vr_calcul(NULL, inv0_ech(paste0("A", 1:6)), inv1_ech())
  expect_identical(app$fourchette$methode, "appariee")
  expect_identical(ind$fourchette$methode, "independante")
  expect_equal(mean(app$fourchette$variation_capital), mean(ind$fourchette$variation_capital))
  expect_lt(demi(app), demi(ind))
  # verite connue : ecarts d = 80 * (2, 2.5, 1.5, 2, 2.2, 1.8) / 0,1 ha ; demi-largeur = t(5) sd(d)/sqrt(n) * 20 ha
  d <- 80 * c(2, 2.5, 1.5, 2, 2.2, 1.8) / 0.1
  attendu <- qt(0.975, 5) * sd(d) / sqrt(6) * 20
  expect_equal(demi(app), attendu, tolerance = 1e-9)
  # vc_t0 et vc_t1 gardent leur calcul propre
  expect_equal(app$fourchette$vc_t1, ind$fourchette$vc_t1)
})

test_that("fourchette appariee : placettes toutes differentes -> resultat inchange (calcul independant)", {
  skip_si_absent("bilan_valeur_risque")
  ind <- vr_calcul(NULL, inv0_ech(paste0("A", 1:6)), inv1_ech())
  n0 <- vol0
  var_ind <- (qt(0.975, 10) * 0) # garde-fou de lecture : la formule independante est celle de l'amendement 31
  s0 <- sd(80 * vol0 / 0.1) / sqrt(6) * 20
  s1 <- sd(80 * vol1 / 0.1) / sqrt(6) * 20
  v <- s0^2 + s1^2
  ddl <- v^2 / (s0^4 / 5 + s1^4 / 5)
  expect_equal(demi(ind), qt(0.975, ddl) * sqrt(v), tolerance = 1e-9)
})

test_that("fourchette : appariement partiel = calcul independant (pas de methode partielle, pas de seuil)", {
  skip_si_absent("bilan_valeur_risque")
  expect_false(exists(".vr_fourchette_seuil_placettes_communes", envir = asNamespace("nemeton")))
  ind <- vr_calcul(NULL, inv0_ech(paste0("A", 1:6)), inv1_ech(c(paste0("P", 1:5), "Q6")))
  # 5 communes sur 6 : plus d'appariement partiel
  part <- vr_calcul(NULL, inv0_ech(c(paste0("P", 1:5), "A6")), inv1_ech(c(paste0("P", 1:5), "Q6")))
  expect_identical(part$fourchette$methode, "independante")
  expect_equal(part$fourchette$variation_capital, ind$fourchette$variation_capital)
})

test_that("fourchette appariee : placette commune deplacee de plus de 30 m -> avertissement et calcul independant", {
  skip_si_absent("bilan_valeur_risque")
  avec_xy <- function(x, dx = 0) {
    x$x_placette <- seq(100, by = 50, length.out = nrow(x)) + c(rep(0, nrow(x) - 1), dx)
    x$y_placette <- 5000
    x
  }
  ok <- vr_calcul(NULL, avec_xy(inv0_ech()), avec_xy(inv1_ech(), 10))
  expect_identical(ok$fourchette$methode, "appariee")
  expect_warning(
    r <- bilan_valeur_risque(avec_xy(inv1_ech(), 45), avec_xy(inv0_ech()), prix = vr_prix(),
                             deflateur = vr_deflateur_plat()),
    class = "nemeton_vr_placette_deplacee")
  expect_identical(r$fourchette$methode, "independante")
  ind <- vr_calcul(NULL, inv0_ech(paste0("A", 1:6)), inv1_ech())
  expect_equal(r$fourchette$variation_capital, ind$fourchette$variation_capital)
})

test_that("fourchette : t0 en plein -> methode independante", {
  skip_si_absent("bilan_valeur_risque")
  r <- vr_calcul(NULL, vr_inv_plein(VR_T0, c(U2 = 600), c(U2 = 20)), vr_inv_echantillon(VR_T1))
  expect_identical(r$fourchette$methode, "independante")
})

# ---- 3. ugf_sans_lien --------------------------------------------------------------------------

test_that("ugf_sans_lien : liste de ug_uuid -> avertissement classe qui nomme ug_uuid et id_ugf", {
  skip_si_absent("lire_paquet_flux")
  flux <- vr_depense("impots_fonciers", "2023-06-01", 100, ug = "U1")
  expect_warning(
    p <- lire_paquet_flux(vr_paquet(flux, contrat = list(ugf_sans_lien = list(VR_UUID[["U2"]], "autre-uuid")))),
    class = "nemeton_vr_contrat_ugf_sans_lien")
  expect_identical(p$ugf_sans_lien, c(VR_UUID[["U2"]], "autre-uuid"))
  w <- tryCatch(lire_paquet_flux(vr_paquet(flux, contrat = list(ugf_sans_lien = list(VR_UUID[["U2"]])))),
                nemeton_vr_contrat_ugf_sans_lien = function(w) w)
  expect_match(conditionMessage(w), VR_UUID[["U2"]], fixed = TRUE)
  expect_match(conditionMessage(w), "id_ugf")
  expect_match(conditionMessage(w), ": U2", fixed = TRUE)
})

test_that("ugf_sans_lien : cle absente ou vide -> pas d'avertissement", {
  skip_si_absent("lire_paquet_flux")
  flux <- vr_depense("impots_fonciers", "2023-06-01", 100)
  expect_no_warning(p <- lire_paquet_flux(vr_paquet(flux)), class = "nemeton_vr_contrat_ugf_sans_lien")
  expect_length(p$ugf_sans_lien, 0L)
  expect_no_warning(lire_paquet_flux(vr_paquet(flux, contrat = list(ugf_sans_lien = list()))),
                    class = "nemeton_vr_contrat_ugf_sans_lien")
})
