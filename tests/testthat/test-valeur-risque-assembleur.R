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
