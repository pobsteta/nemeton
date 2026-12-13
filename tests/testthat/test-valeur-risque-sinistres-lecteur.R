# Mission 251 : lecteur de la ressource `sinistres` (contrat 1.1) hors des tests du testeur (L3-T10 a T15).
# Formes de `exceptionnel` et `exhaustif`, contrat 1.0, periode, hors periode, pertes naturelles.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)

lire <- function(sin, ..., env = parent.frame()) lire_paquet_flux(vr_paquet_11(sinistres = sin, env = env, ...))

test_that("exceptionnel : true / false (type boolean du descripteur, D87) et oui / non sont lus", {
  s <- vr_sinistre("S1", 20); s$exceptionnel <- "true"
  s2 <- vr_sinistre("S2", 10); s2$exceptionnel <- "false"
  p <- lire(rbind(s, s2))
  expect_identical(p$sinistres$exceptionnel, c(TRUE, FALSE))
  s3 <- vr_sinistre("S3", 10); s3$exceptionnel <- "peut-etre"
  expect_error(lire(s3), class = "nemeton_vr_contrat_colonne")
})

test_that("exhaustif et annees_observees : lus du bloc contrat, NA / NULL quand absents", {
  p <- lire(vr_sinistre("S1", 20), exhaustif = TRUE, annees_observees = 2020:2024)
  expect_true(p$exhaustif)
  expect_identical(p$annees_observees, 2020:2024)
  q <- lire(vr_sinistre("S1", 20))
  expect_true(is.na(q$exhaustif))
  expect_null(q$annees_observees)
})

test_that("contrat 1.0 : la ressource sinistres est ignoree avec avertissement, rien n'est lu", {
  d <- vr_paquet(list(vr_recette("bois_sur_pied", "2021-06-01", 100, quantite = 1, unite = "m3",
                                 essence = "CHSE")), sinistres = TRUE)
  expect_warning(p <- lire_paquet_flux(d), class = "nemeton_vr_contrat_sinistres_ignore")
  expect_null(p$sinistres)
})

test_that("valeur recuperee vide + id_flux : montant du flux ; sinistre hors periode ecarte du compte", {
  r <- suppressWarnings(vr_calcul(vr_paquet_t11()))
  expect_equal(r$sinistres$valeur_recuperee_eur, 1600)
  hors <- vr_sinistre("S1", 50, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied", date = "1999-01-01")
  d <- vr_paquet_11(sinistres = hors, exhaustif = TRUE, annees_observees = 2020:2024)
  r2 <- bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0), flux = d,
                            prix = vr_prix(80), deflateur = vr_deflateur_plat()) |>
    suppressWarnings()
  expect_false(r2$sinistres$en_periode)
  expect_equal(r2$comptes_actifs$pertes_catastrophiques, 0)
  w <- vr_avertissements(bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)),
                                             vr_inv_plein(VR_T0), flux = d, prix = vr_prix(80),
                                             deflateur = vr_deflateur_plat()))
  expect_true("nemeton_vr_sinistre_hors_periode" %in% w)
})

test_that("pertes catastrophiques et naturelles : somme du stock perdu, exhaustif requis", {
  s <- rbind(vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1", mode_vente = "sur_pied"),
             vr_sinistre("S2", 10, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied", exceptionnel = FALSE))
  f <- function(ex) suppressWarnings(bilan_valeur_risque(
    vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0),
    flux = vr_paquet_11(sinistres = s, exhaustif = ex, annees_observees = 2020:2024),
    prix = vr_prix(80), deflateur = vr_deflateur_plat()))
  ca <- f(TRUE)$comptes_actifs
  expect_equal(ca$pertes_catastrophiques, 20 * 80)
  expect_equal(ca$pertes_naturelles, 10 * 80)
  expect_equal(ca$pertes_catastrophiques_m3, 20)
  expect_true(is.na(f(FALSE)$comptes_actifs$pertes_catastrophiques))
  expect_true(is.na(f(FALSE)$comptes_actifs$pertes_naturelles))
})

test_that("calage : sinistre hors annees observees ecarte ; aucun calage sans bilan (d_obs NA)", {
  d <- vr_paquet_11(sinistres = vr_sinistre("S1", 20, alea = "incendie", ug = "U1", recupere = 0, valeur = 0,
                                            mode_vente = "sur_pied", date = "2005-05-05"),
                    exhaustif = TRUE, annees_observees = 2013:2024)
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d, taux_proprietaire = 0.02))
  expect_identical(r$calage_sommier$ecartes, "S1")
  expect_true("sinistres_hors_periode_observation" %in% r$calage_sommier$statut)
  d2 <- vr_paquet_11(sinistres = vr_sinistre("S1", 20, alea = "tempete", ug = "U1"),
                     exhaustif = TRUE, annees_observees = 2013:2024)
  r2 <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d2, taux_proprietaire = 0.02))
  expect_true(is.na(r2$calage_sommier$d_obs))
  expect_true("bilan_absent" %in% r2$calage_sommier$statut)
})
