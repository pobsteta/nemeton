# Spec 076 (mission 166) : tests d'acceptation du bilan — T1 à T6, T13, T16 à T21,
# T23, T24 (bilan), T26, T33 à T35, T38. Écrits sans lire l'implémentation.
# Interface : tests/testthat/fixtures/valeur_risque/INTERFACE.md
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

# Jeu de référence : Vc_t0 = 1000 m3 x 80 = 80 000 ; Vc_t1 = 1200 m3 x 80 = 96 000.
flux_ref <- function(env = parent.frame()) {
  vr_paquet(list(
    vr_recette("bois_sur_pied", "2022-06-01", 30000, quantite = 0, unite = "m3"),
    vr_recette("subventions", "2023-03-01", 5000),
    vr_depense("entretien_peuplements", "2023-09-01", 8000),
    vr_depense("impots_fonciers", "2024-10-15", 2000)
  ), env = env)
}

test_that("T1 : bilan = recettes - depenses de gestion + variation du capital", {
  skip_si_absent("bilan_valeur_risque")
  r <- vr_calcul(flux_ref())
  b <- r$bilan
  expect_equal(b$recettes_gestion_eur, 30000, tolerance = 1e-9)
  expect_equal(b$depenses_gestion_eur, 10000, tolerance = 1e-9)
  expect_equal(b$subventions_eur, 5000, tolerance = 1e-9)
  expect_equal(b$variation_capital_eur, 16000, tolerance = 1e-9)
  expect_equal(b$bilan_sans_aide_eur, 30000 - 10000 + 16000, tolerance = 1e-9)
  expect_equal(b$bilan_avec_aide_eur, 30000 - 10000 + 5000 + 16000, tolerance = 1e-9)
  expect_equal(r$periode$duree_ans, VR_DUREE, tolerance = 1e-9)
  expect_equal(b$bilan_sans_aide_eur_ha_an, 36000 / 30 / VR_DUREE, tolerance = 1e-9)
})

test_that("T2 : vente de 100 m3 a 60 EUR/m3 et capital -6 000 EUR, pas de double compte", {
  skip_si_absent("bilan_valeur_risque")
  t0 <- vr_inv_plein(VR_T0, c(U1 = 500), c(U1 = 10))
  t1 <- vr_inv_plein(VR_T1, c(U1 = 400), c(U1 = 10))
  pk <- vr_paquet(vr_recette("bois_sur_pied", "2023-05-01", 6000, quantite = 100, unite = "m3",
                             essence = "CHSE", id = "20000000-0000-4000-8000-000000000001"),
                  prelevements = vr_lot("L1", volume = 100, id_flux = "20000000-0000-4000-8000-000000000001"))
  r <- vr_calcul(pk, t0, t1, prix = vr_prix(60))
  expect_equal(r$bilan$variation_capital_eur, -6000, tolerance = 1e-9)
  expect_equal(r$bilan$recettes_gestion_eur, 6000, tolerance = 1e-9)
  expect_equal(r$bilan$bilan_sans_aide_eur, 0, tolerance = 1e-9)
  expect_equal(r$comptes_actifs$prelevements, 6000, tolerance = 1e-9)
})

test_that("T3 : un seul inventaire -> bilan NA, capital et solde de tresorerie rendus", {
  skip_si_absent("bilan_valeur_risque")
  # flux comptes de la date du seul inventaire (2020-01-01, exclue) a date_calcul (2025-01-01, incluse)
  pk <- vr_paquet(list(vr_recette("autres_produits", "2023-01-01", 1000),
                       vr_depense("honoraires", "2023-02-01", 400),
                       vr_recette("autres_produits", "2019-12-31", 5000),     # avant l'inventaire : exclu
                       vr_recette("autres_produits", "2025-01-02", 7000)))    # apres date_calcul : exclu
  r <- suppressWarnings(bilan_valeur_risque(inventaire_t1 = vr_inv_plein(VR_T0), flux = pk,
                                            date_calcul = VR_T1, prix = vr_prix(),
                                            deflateur = vr_deflateur_plat()))
  expect_identical(r$statut, "sans_second_inventaire")
  expect_true(is.na(r$bilan$bilan_sans_aide_eur))
  expect_true(is.na(r$bilan$bilan_avec_aide_eur))
  expect_equal(r$capital$vc_t1_eur, 80000, tolerance = 1e-9)
  expect_equal(r$solde_tresorerie_eur, 600, tolerance = 1e-9)
})

test_that("T4 : sans flux (flux = NULL) -> pas d'erreur, vue Capital seule", {
  skip_si_absent("bilan_valeur_risque")
  expect_no_error(r <- vr_calcul(NULL))
  expect_identical(r$statut, "sans_flux")
  expect_equal(r$capital$vc_t1_eur, 96000, tolerance = 1e-9)
  expect_true(is.na(r$bilan$bilan_sans_aide_eur))
})

test_that("T5 : date_evenement aux bornes, t0 exclu et t1 inclus", {
  skip_si_absent("bilan_valeur_risque")
  pk <- vr_paquet(list(
    vr_recette("autres_produits", "2019-12-31", 800),
    vr_recette("autres_produits", "2020-01-01", 100),  # = t0 : exclu
    vr_recette("autres_produits", "2025-01-01", 200),  # = t1 : inclus
    vr_recette("autres_produits", "2025-01-02", 400)   # apres t1 : exclu
  ))
  expect_equal(vr_calcul(pk)$bilan$recettes_gestion_eur, 200, tolerance = 1e-9)
})

test_that("T6 : chaque poste a sa ligne, reboisement hors du bilan de gestion", {
  skip_si_absent("bilan_valeur_risque")
  pk <- vr_paquet(list(
    vr_recette("bois_sur_pied", "2022-06-01", 1000), vr_recette("bois_faconnes", "2022-06-01", 2000),
    vr_recette("chasse_peche", "2022-06-01", 4000), vr_recette("concessions", "2022-06-01", 8000),
    vr_recette("autres_produits", "2022-06-01", 16000),
    vr_recette("bois_delivres", "2022-06-01", 32000, quantite = 10, unite = "m3"),
    vr_recette("subventions", "2022-06-01", 64000),
    vr_depense("entretien_peuplements", "2022-06-01", 10), vr_depense("entretien_infrastructure", "2022-06-01", 20),
    vr_depense("entretien_tourisme", "2022-06-01", 40), vr_depense("entretien_chasse_peche", "2022-06-01", 80),
    vr_depense("exploitation_regie", "2022-06-01", 160),
    vr_depense("honoraires", "2022-06-01", 320), vr_depense("frais_garderie", "2022-06-01", 640),
    vr_depense("impots_fonciers", "2022-06-01", 1280), vr_depense("assurances", "2022-06-01", 2560),
    vr_depense("equipement", "2022-06-01", 5120), vr_depense("tourisme_neuf", "2022-06-01", 10240),
    vr_depense("reboisement", "2022-06-01", 20480)
  ))
  b <- vr_calcul(pk)$bilan
  expect_equal(b$recettes_gestion_eur, 63000, tolerance = 1e-9)   # dont la taxe d'affouage
  expect_equal(b$subventions_eur, 64000, tolerance = 1e-9)
  expect_equal(b$depenses_par_ligne$travaux, 310, tolerance = 1e-9)
  expect_equal(b$depenses_par_ligne$gestion, 960, tolerance = 1e-9)
  expect_equal(b$depenses_par_ligne$impots, 1280, tolerance = 1e-9)
  expect_equal(b$depenses_par_ligne$assurances, 2560, tolerance = 1e-9)
  expect_equal(b$depenses_gestion_eur, 5110, tolerance = 1e-9)
  expect_equal(b$investissements_durables_eur, 35840, tolerance = 1e-9)  # reboisement compris
  expect_equal(b$bilan_avec_aide_eur - b$bilan_sans_aide_eur, 64000, tolerance = 1e-9)
})

test_that("T13 : grille de t0 fournie -> reevaluation calculee ; absente -> NA", {
  skip_si_absent("bilan_valeur_risque")
  avec <- vr_calcul(NULL, prix_t0 = vr_prix(70))
  sans <- vr_calcul(NULL)
  expect_equal(avec$comptes_actifs$reevaluation, 1200 * 80 - 1200 * 70, tolerance = 1e-9)
  expect_true(is.na(sans$comptes_actifs$reevaluation))
  expect_equal(avec$bilan$variation_capital_eur, 16000, tolerance = 1e-9)  # hors reevaluation
  expect_equal(avec$comptes_actifs$croissance, sans$comptes_actifs$croissance, tolerance = 1e-9)
})

test_that("T16 : non-regression, les tests P4 existants restent verts", {
  skip_on_cran()
  fichiers <- Sys.glob(file.path(testthat::test_path(), "test-indicator-p4-*.R"))
  skip_if(length(fichiers) == 0, "tests P4 introuvables")
  for (f in fichiers) {
    res <- as.data.frame(testthat::test_file(f, reporter = "silent", stop_on_failure = FALSE,
                                             package = "nemeton", load_package = "none"))
    expect_equal(sum(res$failed) + sum(res$error), 0, info = basename(f))
  }
})

test_that("T17 : reconciliation avec le solde du sommier (formule 4.2)", {
  skip_si_absent("bilan_valeur_risque")
  pk <- vr_paquet(list(
    vr_recette("bois_sur_pied", "2022-06-01", 30000), vr_recette("bois_delivres", "2022-07-01", 500, quantite = 10, unite = "m3"),
    vr_recette("subventions", "2023-03-01", 5000),
    vr_depense("entretien_peuplements", "2023-09-01", 8000), vr_depense("impots_fonciers", "2024-01-15", 2000),
    vr_depense("reboisement", "2023-04-01", 3000), vr_depense("equipement", "2023-05-01", 1000)
  ))
  b <- vr_calcul(pk)$bilan
  solde_sommier <- (30000 + 500 + 5000) - (8000 + 2000 + 3000 + 1000)   # recettes - depenses, avant deflation
  expect_equal(b$solde_gestion_sans_aide_eur + b$subventions_eur - b$investissements_durables_eur,
               solde_sommier, tolerance = 1e-9)
})

test_that("T18 : deflation en euros de t1 ; indice manquant -> erreur", {
  skip_si_absent("bilan_valeur_risque")
  pk <- vr_paquet(vr_recette("autres_produits", "2021-06-01", 1000))
  r <- vr_calcul(pk, deflateur = vr_deflateur_croissant())
  expect_equal(r$bilan$recettes_gestion_eur, 1000 * 1.1^(2025 - 2021), tolerance = 1e-9)
  expect_equal(r$deflateur$annee_euros, 2025L)         # euros de t1
  expect_equal(r$deflateur$annee_base_indice, 2018L)   # annee ou l'indice vaut 100
  sans_2025 <- vr_deflateur_croissant()
  sans_2025 <- sans_2025[sans_2025$annee != 2025, ]
  expect_error(vr_calcul(pk, deflateur = sans_2025), class = "nemeton_vr_deflateur_manquant")
})

test_that("T19 : t1 = t0 et t1 < t0 -> nemeton_vr_periode_invalide", {
  skip_si_absent("bilan_valeur_risque")
  expect_error(vr_calcul(NULL, t0 = vr_inv_plein(VR_T1)), class = "nemeton_vr_periode_invalide")
  expect_error(vr_calcul(NULL, t0 = vr_inv_plein(as.Date("2026-01-01"))), class = "nemeton_vr_periode_invalide")
})

test_that("T20 : surface changee -> UGF communes seules, flux de l'UGF exclue ecartes", {
  skip_si_absent("bilan_valeur_risque")
  t1 <- vr_inv_plein(VR_T1, c(U1 = 500))                 # U2 absente a t1
  pk <- vr_paquet(list(vr_recette("autres_produits", "2022-06-01", 100, ug = "U1"),
                       vr_recette("autres_produits", "2022-06-01", 900, ug = "U2"),
                       vr_recette("autres_produits", "2022-06-01", 50)))
  expect_warning(r <- vr_calcul(pk, t1 = t1, avertir = TRUE), class = "nemeton_vr_surface_changee")
  expect_equal(r$capital$surface_ha, 10)
  expect_true("U2" %in% r$ugf_exclues)
  expect_equal(r$bilan$recettes_gestion_eur, 150, tolerance = 1e-9)   # U1 + flux de foret garde
})

test_that("T21 : vente sur pied non exploitee a t1 -> lot retire du capital", {
  skip_si_absent("bilan_valeur_risque")
  id <- "20000000-0000-4000-8000-000000000001"
  vente <- vr_recette("bois_sur_pied", "2024-11-01", 8000, quantite = 100, unite = "m3", essence = "CHSE", id = id)
  non_exploite <- vr_paquet(vente, prelevements = vr_lot("L1", volume = 100, id_flux = id, exploite = FALSE))
  r <- vr_calcul(non_exploite)
  expect_equal(r$capital$vc_t1_eur, 96000 - 100 * 80, tolerance = 1e-9)
  expect_equal(r$comptes_actifs$prelevements, 100 * 80, tolerance = 1e-9)
  exploite <- vr_paquet(vente, prelevements = vr_lot("L1", volume = 100, id_flux = id, exploite = TRUE,
                                                     date_exploitation = "2024-12-01"))
  expect_equal(vr_calcul(exploite)$capital$vc_t1_eur, 96000, tolerance = 1e-9)
  # date_exploitation posterieure a t1 : lot encore sur pied a t1, donc non exploite (contrat § 4)
  apres <- vr_paquet(vente, prelevements = vr_lot("L1", volume = 100, id_flux = id, exploite = TRUE,
                                                  date_exploitation = "2025-03-01"))
  expect_equal(vr_calcul(apres)$capital$vc_t1_eur, 96000 - 100 * 80, tolerance = 1e-9)
  trop <- vr_paquet(vr_recette("bois_sur_pied", "2024-11-01", 8000, quantite = 2000, unite = "m3",
                               essence = "CHSE", id = id),
                    prelevements = vr_lot("L1", volume = 2000, id_flux = id, exploite = FALSE))
  expect_warning(r2 <- vr_calcul(trop, avertir = TRUE), class = "nemeton_vr_vente_non_exploitee_excedent")
  expect_equal(r2$capital$vc_t1_eur, 0, tolerance = 1e-9)   # retrait plafonne au volume present
})

test_that("T23 : tous les flux hors periode -> sans_flux_en_periode, bilan sur zero", {
  skip_si_absent("bilan_valeur_risque")
  pk <- vr_paquet(vr_recette("autres_produits", "2018-06-01", 1000))
  expect_warning(r <- vr_calcul(pk, avertir = TRUE), class = "nemeton_vr_flux_hors_periode")
  expect_identical(r$statut, "sans_flux_en_periode")
  expect_equal(r$bilan$recettes_gestion_eur, 0)
  expect_equal(r$bilan$bilan_sans_aide_eur, 16000, tolerance = 1e-9)
})

test_that("T24 : poste inconnu de sens valide compte par son sens ; nouveau sens = erreur", {
  skip_si_absent("bilan_valeur_risque", "lire_paquet_flux")
  pk <- vr_paquet(vr_depense("poste_futur", "2023-01-01", 700))
  expect_warning(r <- vr_calcul(pk, avertir = TRUE), class = "nemeton_vr_contrat_poste_inconnu")
  expect_equal(r$bilan$depenses_gestion_eur, 700, tolerance = 1e-9)
  mauvais <- vr_depense("impots_fonciers", "2023-01-01", 700)
  mauvais$sens <- "virement"
  expect_error(lire_paquet_flux(vr_paquet(mauvais)), class = "nemeton_vr_contrat_sens")
})

test_that("T26 : flux de foret gardes non repartis, bilan par UGF sans eux", {
  skip_si_absent("bilan_valeur_risque")
  pk <- vr_paquet(list(vr_recette("autres_produits", "2022-06-01", 100, ug = "U1"),
                       vr_recette("autres_produits", "2022-06-01", 300)))
  expect_warning(r <- vr_calcul(pk, avertir = TRUE), class = "nemeton_vr_flux_non_reparti")
  expect_equal(r$bilan$recettes_gestion_eur, 400, tolerance = 1e-9)
  expect_equal(r$flux_non_repartis_eur, 300, tolerance = 1e-9)
  expect_equal(sum(r$par_ugf$flux_eur), 100, tolerance = 1e-9)
})

test_that("T33 : decomposition SEEA ouverture + croissance - prelevements - pertes = cloture (reevaluation hors identite)", {
  skip_si_absent("bilan_valeur_risque")
  id <- "20000000-0000-4000-8000-000000000001"
  pk <- vr_paquet(vr_recette("bois_sur_pied", "2022-06-01", 8000, quantite = 100, unite = "m3",
                             essence = "CHSE", id = id),
                  prelevements = vr_lot("L1", volume = 100, id_flux = id))
  for (pt0 in list(NULL, vr_prix(70))) {
    ca <- vr_calcul(pk, prix_t0 = pt0)$comptes_actifs
    pertes <- if (is.na(ca$pertes)) 0 else ca$pertes
    expect_equal(ca$ouverture + ca$croissance - ca$prelevements - pertes, ca$cloture,
                 tolerance = 1e-9)
    expect_equal(ca$ouverture, 80000, tolerance = 1e-9)
    expect_equal(ca$cloture, 96000, tolerance = 1e-9)
  }
})

test_that("T34 : affouage, taxe en recette, volume sorti du capital, avantage aux habitants a part", {
  skip_si_absent("bilan_valeur_risque")
  pk <- vr_paquet(vr_recette("bois_delivres", "2023-02-01", 1000, quantite = 50, unite = "m3"))
  r <- vr_calcul(pk, prix = vr_prix(40))
  expect_equal(r$bilan$recettes_gestion_eur, 1000, tolerance = 1e-9)
  expect_equal(r$comptes_actifs$prelevements, 50 * 40, tolerance = 1e-9)
  expect_equal(r$bilan$avantage_habitants_eur, 50 * 40 - 1000, tolerance = 1e-9)
  expect_equal(r$bilan$bilan_sans_aide_eur, 1000 + (1200 - 1000) * 40, tolerance = 1e-9)  # avantage hors bilan
  sans_volume <- vr_paquet(vr_recette("bois_delivres", "2023-02-01", 1000))
  expect_warning(r2 <- vr_calcul(sans_volume, prix = vr_prix(40), avertir = TRUE),
                 class = "nemeton_vr_volume_affouage_absent")
  expect_true(is.na(r2$bilan$avantage_habitants_eur))
})

test_that("T35 : vente sans lot, a plus ou a moins de deux ans de t1", {
  skip_si_absent("bilan_valeur_risque")
  ancienne <- vr_paquet(vr_recette("bois_sur_pied", "2022-06-01", 8000, quantite = 100, unite = "m3"))
  recente <- vr_paquet(vr_recette("bois_sur_pied", "2024-06-01", 8000, quantite = 100, unite = "m3",
                                  id = "20000000-0000-4000-8000-000000000009"))
  r1 <- vr_calcul(ancienne)
  expect_identical(r1$statut, "complet")
  expect_equal(r1$capital$vc_t1_eur, 96000, tolerance = 1e-9)   # aucun retrait
  r2 <- vr_calcul(recente)
  expect_identical(r2$statut, "indicatif")
  expect_equal(r2$capital$vc_t1_eur, 96000, tolerance = 1e-9)
  expect_true("20000000-0000-4000-8000-000000000009" %in% r2$ventes_sans_lot_recentes$id_flux)
})

test_that("T35 : bornes exactes de la fenetre de deux ans (t1 - 2 ans < date <= t1)", {
  skip_si_absent("bilan_valeur_risque")
  # le repertoire temporaire vit avec le test, pas avec la fonction d'aide (sinon supprime a sa sortie)
  env_test <- environment()
  vente_le <- function(d) vr_paquet(vr_recette("bois_sur_pied", d, 8000, quantite = 100, unite = "m3"),
                                    env = env_test)
  expect_identical(vr_calcul(vente_le("2023-01-01"))$statut, "complet")     # = t1 - 2 ans : hors fenetre
  expect_identical(vr_calcul(vente_le("2023-01-02"))$statut, "indicatif")   # juste dans la fenetre
  expect_identical(vr_calcul(vente_le("2025-01-01"))$statut, "indicatif")   # = t1 : inclus
})

test_that("T38 : poste dedie absent -> repli sur le poste existant, avertissement", {
  skip_si_absent("bilan_valeur_risque")
  pk <- vr_paquet(vr_depense("autres_frais", "2023-01-01", 700))
  expect_warning(r <- vr_calcul(pk, avertir = TRUE), class = "nemeton_vr_poste_de_repli")
  expect_equal(r$bilan$depenses_gestion_eur, 700, tolerance = 1e-9)
  expect_equal(r$bilan$depenses_par_ligne$autres, 700, tolerance = 1e-9)
  expect_equal(r$bilan$investissements_durables_eur, 0)       # autres_frais n'est jamais reclasse en investissement
  # equipement : investissement durable, pas une depense de gestion, AVEC l'avertissement de repli
  # tant que les postes dedies (desserte_equipements...) n'existent pas (spec § 4.1)
  eq <- vr_paquet(vr_depense("equipement", "2023-01-01", 900))
  expect_warning(r2 <- vr_calcul(eq, avertir = TRUE), class = "nemeton_vr_poste_de_repli")
  expect_equal(r2$bilan$investissements_durables_eur, 900, tolerance = 1e-9)
  expect_equal(r2$bilan$depenses_gestion_eur, 0)
})

# mission 230 : le paquet du producteur declare ses postes dans l'enumeration du descripteur
vr_declarer_postes <- function(dir, postes) {
  f <- file.path(dir, "datapackage.json")
  d <- jsonlite::read_json(f)
  for (i in seq_along(d$resources)) {
    if (d$resources[[i]]$name != "flux") next
    for (j in seq_along(d$resources[[i]]$schema$fields)) {
      if (d$resources[[i]]$schema$fields[[j]]$name == "poste") {
        d$resources[[i]]$schema$fields[[j]]$constraints$enum <- as.list(postes)
      }
    }
  }
  jsonlite::write_json(d, f, auto_unbox = TRUE, null = "null")
  dir
}

test_that("T38 (mission 230) : paquet a postes dedies -> pas d'avertissement de repli, chiffres identiques", {
  skip_si_absent("bilan_valeur_risque")
  env_test <- environment()
  flux <- list(vr_depense("autres_frais", "2023-01-01", 700), vr_depense("equipement", "2023-01-01", 900))
  ded <- vr_declarer_postes(vr_paquet(flux, env = env_test),
                            c("autres_frais", "equipement", "assurances", "desserte_equipements", "foncier"))
  ancien <- vr_declarer_postes(vr_paquet(flux, env = env_test), c("autres_frais", "equipement"))
  w <- NULL
  r <- withCallingHandlers(vr_calcul(ded, avertir = TRUE), warning = function(c) {
    w <<- c(w, class(c)[1]); invokeRestart("muffleWarning")
  })
  expect_false("nemeton_vr_poste_de_repli" %in% w)
  expect_warning(r0 <- vr_calcul(ancien, avertir = TRUE), class = "nemeton_vr_poste_de_repli")
  expect_equal(r$bilan$depenses_gestion_eur, r0$bilan$depenses_gestion_eur)
  expect_equal(r$bilan$investissements_durables_eur, r0$bilan$investissements_durables_eur)
  expect_equal(r$bilan$depenses_gestion_eur, 700, tolerance = 1e-9)
  expect_equal(r$bilan$investissements_durables_eur, 900, tolerance = 1e-9)
})
