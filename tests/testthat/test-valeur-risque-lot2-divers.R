# Spec 076 lot 2 (mission 234, rôle testeur) : precomptage, qualite, independance,
# non-regression, tarifs differents. L2-T21, T22, T23, T24, T33.
# Rouge attendu : sautes tant que production_valeur() n'existe pas. Interface : INTERFACE-lot2.md
# (colonne `precomptage_cm`, colonne `tarif_volume$inventaire` : propositions du testeur).
testthat::local_edition(3)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

test_that("L2-T21 : precomptage different entre t0 et t1, indicatif", {
  skip_si_absent("production_valeur")
  t0 <- vr_inv_arbres(VR_T0, c(`40` = 280, `45` = 60), precomptage_cm = 17.5)
  t1 <- vr_inv_arbres(VR_T1, c(`40` = 300, `45` = 120), precomptage_cm = 20)
  r <- NULL
  cl <- vr_avertissements(r <- vr_prod(t1 = t1, t0 = t0))
  expect_true("nemeton_vr_prod_precomptage" %in% cl)
  expect_identical(r$statut, "indicatif")
  expect_true("precomptage_different" %in% r$indicatif_raisons)
})

test_that("L2-T22 : qualite renseignee, ignoree avec avertissement", {
  skip_si_absent("production_valeur")
  g <- vr_g(c(`40` = 0.4, `45` = 0.3))
  ref <- vr_prod(g = g)
  prix <- vr_prix_l2a(); prix$qualite <- c("A", "B", "C")
  r <- NULL
  cl <- vr_avertissements(r <- vr_prod(g = g, prix = prix))
  expect_true("nemeton_vr_qualite_ignoree" %in% cl)
  expect_equal(r$production$delta_eur_ha_an, ref$production$delta_eur_ha_an, tolerance = 1e-12)
  t1 <- vr_t1_l2a(); t1$qualite <- "B"
  cl2 <- vr_avertissements(vr_prod(t1 = t1, g = g))
  expect_true("nemeton_vr_qualite_ignoree" %in% cl2)
})

test_that("L2-T23 : independance (pas de sommieR, aucun reseau)", {
  skip_si_absent("production_valeur")
  desc <- system.file("DESCRIPTION", package = "nemeton")
  if (!nzchar(desc)) desc <- testthat::test_path("..", "..", "DESCRIPTION")
  expect_true(file.exists(desc))
  d <- read.dcf(desc, fields = c("Imports", "Depends", "Suggests", "LinkingTo"))
  expect_false(any(grepl(paste0("sommie", "R"), unlist(d), ignore.case = TRUE)))
  # aucun reseau : tout acces echoue pendant l'appel, le calcul aboutit quand meme
  # Seul download.file est bouchonne (le reseau sort par lui) ; url() vient de base et n'est pas touche.
  testthat::local_mocked_bindings(download.file = function(...) stop("reseau interdit"), .package = "utils")
  r <- vr_prod(g = vr_g(c(`40` = 0.4, `45` = 0.3)))
  expect_false(is.na(r$production$delta_eur_ha_an))
  # interface de la spec § 5.1 : aucun argument de chemin reseau ni d'URL
  expect_identical(names(formals(production_valeur)),
                   c("inventaire_t1", "inventaire_t0", "flux", "accroissement_diametre", "tarif_volume",
                     "date_calcul", "prix", "prix_t0", "deflateur", "taux_proprietaire", "statut_foret"))
})

test_that("L2-T24 : non-regression, le lot 1 et P4 gardent leur interface", {
  skip_si_absent("production_valeur", "bilan_valeur_risque", "indicateur_p4_rendement_net")
  expect_identical(names(formals(bilan_valeur_risque)),
                   c("inventaire_t1", "inventaire_t0", "flux", "date_calcul", "prix", "prix_t0",
                     "deflateur", "taux_proprietaire", "statut_foret"))
  r <- suppressWarnings(bilan_valeur_risque(vr_t1_l2a(), vr_t0_l2a(), prix = vr_prix_l2a(),
                                            deflateur = vr_deflateur_plat()))
  expect_true(all(c("statut", "periode", "bilan", "capital", "comptes_actifs", "fourchette", "prix",
                    "taux", "deflateur") %in% names(r)))
  expect_equal(r$bilan$variation_capital_eur, 8600, tolerance = 1e-9)
  # les suites test-p4* et test-valeur-risque-* du lot 1 sont rejouees par la CI (.claude/test-command)
})

test_that("L2-T33 : tarifs differents entre t0 et t1, indicatif", {
  skip_si_absent("production_valeur")
  tarif <- data.frame(essence = "CHSE", type = c("SCHR", "SCHL"), numero = 10,
                      inventaire = c("t0", "t1"), stringsAsFactors = FALSE)
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), tarif = tarif,
               g = vr_g(c(`40` = 0.4, `45` = 0.3)))
  expect_identical(r$statut, "indicatif")
  expect_true("tarif_different" %in% r$indicatif_raisons)
})
