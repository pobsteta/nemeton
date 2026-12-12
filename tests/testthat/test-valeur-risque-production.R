# Spec 076 lot 2, mission 245 : assemblage de production_valeur() (R/vr_production_valeur.R).
# Complete les tests d'acceptation du testeur (test-valeur-risque-lot2-*.R, non modifies) : valeurs de
# la table d'accroissement (D9), garde-fou d'essence hors inventaire, statuts, mode double.
testthat::local_edition(3)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

test_that("accroissement_diametre : valeurs de D9 verifiees, sans repli silencieux", {
  g <- vr_g(c(`40` = 0.4, `45` = 0.3))
  inconnue <- g; inconnue$convention_classe <- "milieu"
  expect_error(.vr_accroissement_lire(inconnue), class = "nemeton_vr_prod_accroissement_invalide")
  grandeur <- g; grandeur$grandeur <- "hauteur"
  expect_error(.vr_accroissement_lire(grandeur), class = "nemeton_vr_prod_accroissement_invalide")
  ecorce <- g; ecorce$ecorce <- "autre"
  expect_error(.vr_accroissement_lire(ecorce), class = "nemeton_vr_prod_accroissement_invalide")
  expect_error(production_valeur(vr_t1_l2a(), accroissement_diametre = inconnue, tarif_volume = vr_tarif(),
                                 prix = vr_prix_l2a(), deflateur = vr_deflateur_plat()),
               class = "nemeton_vr_prod_accroissement_invalide")
})

test_that("ecorce = sous_ecorce : indicatif, raison ecorce_sous_ecorce (D19)", {
  g <- vr_g(c(`40` = 0.4, `45` = 0.3)); g$ecorce <- "sous_ecorce"
  r <- vr_prod(g = g)
  expect_identical(r$statut, "indicatif")
  expect_true("ecorce_sous_ecorce" %in% r$indicatif_raisons)
  expect_equal(r$production$delta_eur_ha_an, 121.36813, tolerance = 1e-6)   # aucune conversion inventee
})

test_that("reference sans reserve : statut sans_second_inventaire ; un NA n'est jamais complet", {
  r <- vr_prod(g = vr_g(c(`40` = 0.4, `45` = 0.3)))
  expect_identical(r$statut, "sans_second_inventaire")
  expect_identical(r$libelle, "accroissement de référence")
  expect_identical(vr_prod(g = NULL)$libelle, "production non calculable")
})

test_that("garde-fou : un lot exploite d'une essence absente des deux inventaires est signale", {
  paquet <- vr_paquet(list(vr_recette("bois_sur_pied", "2022-06-01", 500, quantite = 10, unite = "m3",
                                      essence = "HETR", ug = "U1", id = vr_id(1))),
                      prelevements = vr_lot("L1", essence = "HETR", volume = 10, id_flux = vr_id(1),
                                            classe = 40, ug = "U1", date_exploitation = "2022-06-01"))
  cl <- vr_avertissements(vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = paquet,
                                  prix = rbind(vr_prix_l2a(), data.frame(essence = "HETR", classe_diametre_cm = 40,
                                                                          prix_eur_m3 = 50, annee_prix = 2025L))))
  expect_true("nemeton_vr_prod_essence_hors_inventaire" %in% cl)
  # sans lot hors inventaire : pas d'avertissement
  expect_false("nemeton_vr_prod_essence_hors_inventaire" %in%
                 vr_avertissements(vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t5())))
})

test_that("mesure avec grille sans classe : composition NA (jamais zero), delta inchange", {
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), prix = vr_prix(80))
  expect_true(is.na(r$production$part_composition_eur_ha_an))
  expect_true("part_composition_non_mesurable" %in% r$indicatif_raisons)
  expect_false(is.na(r$production$delta_eur_ha_an))
})

test_that("T23 sans bouchon d'url() : interface sans chemin reseau, pas de sommieR", {
  expect_identical(names(formals(production_valeur)),
                   c("inventaire_t1", "inventaire_t0", "flux", "accroissement_diametre", "tarif_volume",
                     "date_calcul", "prix", "prix_t0", "deflateur", "taux_proprietaire", "statut_foret"))
  testthat::local_mocked_bindings(download.file = function(...) stop("reseau interdit"), .package = "utils")
  expect_false(is.na(vr_prod(g = vr_g(c(`40` = 0.4, `45` = 0.3)))$production$delta_eur_ha_an))
})

test_that("croissance nulle avec un paquet de flux : statut dedie, taux NA ; sans paquet : indicatif", {
  t1 <- vr_inv_arbres(VR_T1, c(`40` = 250, `45` = 60))
  r <- vr_prod(t1 = t1, t0 = vr_t0_l2a(), flux = vr_paquet_t5(volume = 30, montant = 2100))
  expect_identical(r$statut, "croissance_nulle_ou_negative")
  expect_true(is.na(r$prelevement$taux_valeur))
  # le mode double garde la reference a cote, et l'ecart porte ses trois causes
  d <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), g = vr_g(c(`40` = 0.4, `45` = 0.3)))
  expect_length(d$ecart_reference_mesure_causes, 3)
  expect_identical(d$mode, "mesure")
})
