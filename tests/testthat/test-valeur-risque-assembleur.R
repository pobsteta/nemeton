# Mission 175 : assembleur bilan_valeur_risque() — cas hors des tests d'acceptation de la 166.
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

ech_sans_plan <- function(date, ...) {
  d <- vr_inv_echantillon(date, plan_connu = FALSE, ...)
  d$id_placette <- paste0("P", seq_len(nrow(d)))   # id_placette reste obligatoire (validateur)
  d
}

test_that("plan incomplet : nemeton_vr_plan_inconnu une seule fois dans la chaine inventaire -> capital", {
  skip_si_absent("bilan_valeur_risque")
  n <- 0L
  withCallingHandlers(
    bilan_valeur_risque(inventaire_t1 = ech_sans_plan(VR_T1), inventaire_t0 = vr_inv_plein(VR_T0, c(U2 = 600), c(U2 = 20)),
                        prix = vr_prix(), deflateur = vr_deflateur_plat()),
    warning = function(w) {
      if (inherits(w, "nemeton_vr_plan_inconnu")) n <<- n + 1L
      invokeRestart("muffleWarning")
    })
  expect_identical(n, 1L)
})

test_that("plan incomplet : le message cite poids et surface quand les deux manquent", {
  d <- ech_sans_plan(VR_T1)
  w <- tryCatch(valider_inventaire_vr(d), warning = function(w) w)
  expect_s3_class(w, "nemeton_vr_plan_inconnu")
  expect_match(conditionMessage(w), "poids")
  expect_match(conditionMessage(w), "surface_placette_m2")
})

test_that("sans second inventaire : aucune erreur, bilan NA, statut et capital rendus", {
  skip_si_absent("bilan_valeur_risque")
  r <- suppressWarnings(bilan_valeur_risque(vr_inv_plein(VR_T0), prix = vr_prix(), deflateur = vr_deflateur_plat()))
  expect_identical(r$statut, "sans_second_inventaire")
  expect_true(is.na(r$bilan$variation_capital_eur))
  expect_equal(r$capital$vc_t1_eur, 80000)
  expect_error(bilan_valeur_risque(vr_inv_plein(VR_T1), date_calcul = VR_T0, prix = vr_prix(),
                                   deflateur = vr_deflateur_plat()), class = "nemeton_vr_periode_invalide")
})

test_that("base de l'indice : serie de l'appelant sans annee a 100 -> NA et libelle dedie", {
  skip_si_absent("bilan_valeur_risque")
  d <- vr_deflateur_plat()
  d$indice <- 120
  r <- vr_calcul(NULL, deflateur = d)
  expect_true(is.na(r$deflateur$annee_base_indice))
  expect_match(r$deflateur$base_libelle, "non à 100")
  expect_equal(r$deflateur$annee_euros, 2025L)
  expect_match(vr_calcul(NULL, deflateur = vr_deflateur_croissant())$deflateur$base_libelle, "2018")
})

test_that("taux par defaut : vocation de l'UGF, NA sans vocation, jamais un taux invente", {
  skip_si_absent("bilan_valeur_risque")
  sans <- vr_inv_plein(VR_T1)
  sans$vocation <- NULL
  r <- vr_calcul(NULL, t1 = sans)
  expect_true(is.na(r$taux$valeur))
  expect_identical(r$taux$source, "vocation")
})

test_that("un flux de l'UGF exclue ne retient pas les lots qui lui sont rattaches", {
  skip_si_absent("bilan_valeur_risque")
  id <- "20000000-0000-4000-8000-000000000002"
  pk <- vr_paquet(vr_recette("bois_sur_pied", "2024-03-01", 900, quantite = 100, unite = "m3",
                             essence = "CHSE", ug = "U2", id = id),
                  prelevements = vr_lot("L2", volume = 100, id_flux = id, ug = "U2"))
  r <- vr_calcul(pk, t1 = vr_inv_plein(VR_T1, c(U1 = 500)))
  expect_equal(r$comptes_actifs$prelevements, 0)
  expect_equal(r$bilan$recettes_gestion_eur, 0)
})

# Statuts indicatif (spec 4.6 et 4.8, reprise de la mission 175) : un bilan NA n'est jamais complet.
calcul_ech <- function(t1) {
  vr_calcul(vr_paquet(vr_depense("impots_fonciers", "2023-06-01", 100)),
            t0 = vr_inv_plein(VR_T0, c(U2 = 600), c(U2 = 20)), t1 = t1)
}

test_that("moins de deux placettes -> indicatif, raison nommee", {
  skip_si_absent("bilan_valeur_risque")
  r <- calcul_ech(vr_inv_echantillon(VR_T1, vol_placette = 10))
  expect_identical(r$statut, "indicatif")
  expect_true("moins_de_deux_placettes" %in% r$indicatif_raisons)
})

test_that("surface_placette_m2 absente -> Vc NA, bilan NA, indicatif", {
  skip_si_absent("bilan_valeur_risque")
  t1 <- vr_inv_echantillon(VR_T1)
  t1$surface_placette_m2 <- NA_real_
  r <- calcul_ech(t1)
  expect_true(is.na(r$capital$vc_t1_eur))
  expect_true(is.na(r$bilan$bilan_sans_aide_eur))
  expect_identical(r$statut, "indicatif")
  expect_true("surface_placette_absente" %in% r$indicatif_raisons)
})

test_that("poids absent -> indicatif (poids egaux)", {
  skip_si_absent("bilan_valeur_risque")
  t1 <- vr_inv_echantillon(VR_T1)
  t1$poids <- NA_real_
  r <- calcul_ech(t1)
  expect_identical(r$statut, "indicatif")
  expect_true("poids_absent" %in% r$indicatif_raisons)
  expect_false(is.na(r$capital$vc_t1_eur))
})

test_that("id_placette absent -> pas d'erreur, Vc NA, indicatif", {
  skip_si_absent("bilan_valeur_risque")
  t1 <- vr_inv_echantillon(VR_T1)
  t1$id_placette <- NA_character_
  r <- calcul_ech(t1)
  expect_true(is.na(r$capital$vc_t1_eur))
  expect_identical(r$statut, "indicatif")
  expect_true("id_placette_absent" %in% r$indicatif_raisons)
})

test_that("plan_inconnu : un seul avertissement qui nomme l'inventaire en cause", {
  skip_si_absent("bilan_valeur_risque")
  t1 <- vr_inv_echantillon(VR_T1)
  t1$poids <- NA_real_
  w <- NULL
  withCallingHandlers(
    bilan_valeur_risque(t1, vr_inv_plein(VR_T0, c(U2 = 600), c(U2 = 20)), prix = vr_prix(),
                        deflateur = vr_deflateur_plat()),
    warning = function(x) { w <<- c(w, list(x)); invokeRestart("muffleWarning") })
  p <- Filter(function(x) inherits(x, "nemeton_vr_plan_inconnu"), w)
  expect_length(p, 1L)
  expect_match(conditionMessage(p[[1]]), "inventory t1:")
})

test_that("flux hors periode sans second inventaire : le message dit qu'il n'y a pas de bilan", {
  skip_si_absent("bilan_valeur_risque")
  pk <- vr_paquet(vr_recette("autres_produits", "2018-06-01", 1000))
  w <- tryCatch(bilan_valeur_risque(vr_inv_plein(VR_T0), flux = pk, date_calcul = VR_T1, prix = vr_prix(),
                                    deflateur = vr_deflateur_plat()),
                nemeton_vr_flux_hors_periode = function(w) w)
  expect_s3_class(w, "nemeton_vr_flux_hors_periode")
  expect_match(conditionMessage(w), "without a second inventory")
  expect_no_match(conditionMessage(w), "zero flux")
})

test_that("grille de t0 : une essence sans prix a t0 est signalee, pas masquee", {
  skip_si_absent("bilan_valeur_risque")
  autre <- data.frame(essence = "AUTR", prix_eur_m3 = 50, annee_prix = 2020L)
  expect_warning(r <- vr_calcul(NULL, prix_t0 = autre, avertir = TRUE), class = "nemeton_vr_prix_absent")
  expect_true(is.na(r$comptes_actifs$reevaluation))
})
