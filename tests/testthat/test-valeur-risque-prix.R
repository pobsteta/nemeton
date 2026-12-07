# Spec 076 (mission 166) : prix, capital, taux, statut — T7, T8, T9, T10, T11, T22,
# T31, T32, T36, T37, T39. Interface : fixtures/valeur_risque/INTERFACE.md
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

# Essence de la reference publique, presente en forets privee ET publique (sinon saut).
code_reference <- function() {
  skip_if_not(exists("p4_prix_par_essence", mode = "function"))
  communs <- intersect(names(p4_prix_par_essence("privee")), names(p4_prix_par_essence("publique")))
  skip_if(length(communs) == 0, "aucune essence commune aux references privee et publique")
  communs[[1]]
}
inv_essences <- function(date, vols) {   # vols : vecteur nomme essence -> m3 (U1 seule, 10 ha)
  do.call(rbind, lapply(names(vols), function(e) vr_inv_plein(date, c(U1 = vols[[e]]), c(U1 = 10), essence = e)))
}
vente <- function(essence, date, montant, m3, id = NULL) {
  vr_recette("bois_sur_pied", date, montant, quantite = m3, unite = "m3", essence = essence, id = id)
}
ligne_prix <- function(r, essence) r$prix[r$prix$essence == essence, , drop = FALSE]

test_that("T7 : priorite saisie > ventes de la foret > reference publique", {
  skip_si_absent("bilan_valeur_risque")
  ref <- code_reference()
  pk <- vr_paquet(list(vente("ESSB", "2023-03-01", 6000, 100), vente("ESSB", "2024-03-01", 4000, 50),
                       vente("ESSA", "2023-03-01", 1, 1), vente("ESSA", "2024-03-01", 1, 1)),
                  contrat = list(statut_foret = "privee"))
  t1 <- inv_essences(VR_T1, setNames(c(100, 100, 100), c("ESSA", "ESSB", ref)))
  t0 <- inv_essences(VR_T0, setNames(c(100, 100, 100), c("ESSA", "ESSB", ref)))
  r <- vr_calcul(pk, t0, t1, prix = data.frame(essence = "ESSA", prix_eur_m3 = 55, annee_prix = 2025L))
  expect_identical(ligne_prix(r, "ESSA")$source, "saisie")          # la saisie l'emporte sur les ventes
  expect_equal(ligne_prix(r, "ESSA")$prix_eur_m3, 55)
  expect_identical(ligne_prix(r, "ESSB")$source, "ventes_foret")
  expect_equal(ligne_prix(r, "ESSB")$prix_eur_m3, 10000 / 150, tolerance = 1e-9)
  expect_identical(ligne_prix(r, ref)$source, "reference_ffb")
  expect_true(ligne_prix(r, ref)$provisoire)
})

test_that("T8 : essence sans prix a un seul inventaire -> Vc NA, partiel et liste rendus", {
  skip_si_absent("bilan_valeur_risque")
  t1 <- inv_essences(VR_T1, c(ESSA = 100, ZZZZ = 50))
  expect_warning(
    r <- bilan_valeur_risque(inventaire_t1 = t1, prix = data.frame(essence = "ESSA", prix_eur_m3 = 55, annee_prix = 2025L),
                             deflateur = vr_deflateur_plat(), statut_foret = "privee"),
    class = "nemeton_vr_prix_absent")
  expect_true(is.na(r$capital$vc_t1_eur))
  expect_equal(r$capital$vc_partiel_eur, 5500, tolerance = 1e-9)
  expect_identical(r$capital$essences_sans_prix, "ZZZZ")
  # au bilan : variation NA, jamais zero
  r2 <- vr_calcul(NULL, inv_essences(VR_T0, c(ESSA = 100, ZZZZ = 50)), t1,
                  prix = data.frame(essence = "ESSA", prix_eur_m3 = 55, annee_prix = 2025L), statut_foret = "privee")
  expect_true(is.na(r2$bilan$variation_capital_eur))
})

test_that("T9 : le capital egale p4_capital x surface (spec 072)", {
  skip_si_absent("bilan_valeur_risque", "indicateur_p4_rendement_net", "p4_parametres")
  t1 <- vr_inv_plein(VR_T1, c(U1 = 400), c(U1 = 10))
  r <- bilan_valeur_risque(inventaire_t1 = t1, prix = vr_prix(80), deflateur = vr_deflateur_plat())
  u <- data.frame(vocation = "production", species = "CHSE", P1 = 400 / 10, P2 = 5, surface_ha = 10,
                  R1_norm = 70, R2_norm = 40, R3_norm = 45, R4_norm = 80)
  p <- p4_parametres(surcharge = list(prix = list(par_essence = list(CHSE = 80))))
  p4 <- suppressMessages(indicateur_p4_rendement_net(u, parametres = p))
  expect_equal(r$capital$vc_t1_eur, p4$p4_capital * 10, tolerance = 1e-6)
})

test_that("T10 : taux_proprietaire remplace le taux de vocation", {
  skip_si_absent("bilan_valeur_risque")
  r <- vr_calcul(NULL, taux_proprietaire = 0.025)
  expect_equal(r$taux$valeur, 0.025)
  # vocation de l'UGF : colonne `vocation` de l'inventaire ; defaut = taux_exige de la vocation (P4)
  expect_equal(vr_calcul(NULL)$taux$valeur, p4_parametres()$vocations$production$taux_exige)
  expect_identical(r$taux$source, "proprietaire")
  expect_identical(vr_calcul(NULL)$taux$source, "vocation")
})

test_that("T11 : taux_proprietaire hors [0 ; 0,20] -> nemeton_vr_taux_invalide", {
  skip_si_absent("bilan_valeur_risque")
  expect_error(vr_calcul(NULL, taux_proprietaire = 3), class = "nemeton_vr_taux_invalide")
  expect_error(vr_calcul(NULL, taux_proprietaire = -0.01), class = "nemeton_vr_taux_invalide")
  expect_error(vr_calcul(NULL, taux_proprietaire = 0.2001), class = "nemeton_vr_taux_invalide")
  expect_no_error(vr_calcul(NULL, taux_proprietaire = 0.2))
  expect_no_error(vr_calcul(NULL, taux_proprietaire = 0))
})

test_that("T22 : le prix reel retenu et affiche, la grille ne sert que sans vente", {
  skip_si_absent("bilan_valeur_risque")
  ref <- code_reference()
  prix_ref <- p4_prix_par_essence("privee")[[ref]]
  skip_if(isTRUE(all.equal(prix_ref, 75)), "prix de reference = 75, test non discriminant")
  t0 <- inv_essences(VR_T0, setNames(100, ref)); t1 <- inv_essences(VR_T1, setNames(120, ref))
  avec <- vr_paquet(list(vente(ref, "2023-03-01", 6000, 100), vente(ref, "2024-03-01", 9000, 100)),
                    contrat = list(statut_foret = "privee"))
  r <- vr_calcul(avec, t0, t1, prix = NULL)
  expect_identical(ligne_prix(r, ref)$source, "ventes_foret")
  expect_equal(ligne_prix(r, ref)$prix_eur_m3, 75, tolerance = 1e-9)
  expect_equal(r$capital$vc_t1_eur, 120 * 75, tolerance = 1e-9)
  sans <- vr_paquet(vr_recette("autres_produits", "2023-03-01", 1), contrat = list(statut_foret = "privee"))
  r2 <- vr_calcul(sans, t0, t1, prix = NULL)
  expect_equal(r2$capital$vc_t1_eur, 120 * prix_ref, tolerance = 1e-9)
})

test_that("T31 : prix par essence sans classe -> avertissement ; ONF -> prix par classe", {
  skip_si_absent("bilan_valeur_risque")
  # une seule classe dans l'inventaire : l'essence n'a qu'un prix, pas d'avertissement (mission 202)
  expect_no_warning(vr_calcul(NULL, avertir = TRUE), class = "nemeton_vr_prix_moyen_toutes_classes")
  deux <- rbind(vr_inv_plein(VR_T1, c(U1 = 10), c(U1 = 10), diametre = 32),
                vr_inv_plein(VR_T1, c(U1 = 10), c(U1 = 10), diametre = 52))
  expect_warning(bilan_valeur_risque(inventaire_t1 = deux, prix = vr_prix(), deflateur = vr_deflateur_plat(),
                                     date_calcul = as.Date("2025-06-01")),
                 class = "nemeton_vr_prix_moyen_toutes_classes")
  skip_if_not(exists("p4_prix_reference", mode = "function"))
  skip_if(length(setdiff(unique(p4_prix_reference("publique")$categorie), "total")) == 0,
          "la reference ONF n'a pas de categorie par classe")
  ref <- code_reference()
  t1 <- inv_essences(VR_T1, setNames(100, ref))
  r <- bilan_valeur_risque(inventaire_t1 = t1, deflateur = vr_deflateur_plat(), statut_foret = "publique")
  onf <- r$prix[r$prix$source == "reference_onf", ]
  expect_gt(nrow(onf), 0)
  expect_true(any(!is.na(onf$classe_diametre_cm)))
})

test_that("T32 : statut prive/public absent -> pas de reference publique, avertissement", {
  skip_si_absent("bilan_valeur_risque")
  ref <- code_reference()
  t1 <- inv_essences(VR_T1, setNames(100, ref))
  expect_warning(r <- bilan_valeur_risque(inventaire_t1 = t1, deflateur = vr_deflateur_plat()),
                 class = "nemeton_vr_statut_absent")
  expect_true(is.na(r$capital$vc_t1_eur))
  expect_false(any(grepl("^reference_", r$prix$source[!is.na(r$prix$prix_eur_m3)])))
})

test_that("T36 : prix reel = moyenne ponderee par le volume, fenetre de trois ans, deux ventes minimum", {
  skip_si_absent("bilan_valeur_risque")
  ref <- code_reference()
  t0 <- inv_essences(VR_T0, setNames(100, ref)); t1 <- inv_essences(VR_T1, setNames(120, ref))
  ctr <- list(statut_foret = "privee")
  calc <- function(ventes) vr_calcul(vr_paquet(ventes, contrat = ctr), t0, t1, prix = NULL,
                                     deflateur = vr_deflateur_croissant())
  # trois ventes dans la fenetre (2022-01-01 < date <= 2025-01-01), euros de t1
  v <- list(vente(ref, "2022-06-01", 6000, 100), vente(ref, "2023-06-01", 4000, 50), vente(ref, "2024-12-31", 5000, 50))
  r <- calc(v)
  attendu <- (6000 * 1.1^3 + 4000 * 1.1^2 + 5000 * 1.1^1) / 200
  expect_identical(ligne_prix(r, ref)$source, "ventes_foret")
  expect_equal(ligne_prix(r, ref)$prix_eur_m3, attendu, tolerance = 1e-9)
  expect_false(ligne_prix(r, ref)$estime)
  # bornes de la fenetre : 2022-01-01 (= t1 - 3 ans) exclue, 2022-01-02 incluse
  borne <- function(d) calc(list(vente(ref, d, 6000, 100), vente(ref, "2023-06-01", 4000, 50)))
  expect_identical(unique(ligne_prix(borne("2022-01-01"), ref)$source), "reference_ffb")
  expect_identical(unique(ligne_prix(borne("2022-01-02"), ref)$source), "ventes_foret")
  # une seule vente : repli sur la reference
  expect_identical(ligne_prix(calc(list(v[[1]])), ref)$source, "reference_ffb")
  # deux ventes hors fenetre : repli
  hors <- list(vente(ref, "2021-06-01", 6000, 100), vente(ref, "2021-12-31", 4000, 50))
  expect_identical(ligne_prix(calc(hors), ref)$source, "reference_ffb")
})

test_that("T37 : essence deduite des lots (historique) -> prix reel estime", {
  skip_si_absent("bilan_valeur_risque")
  id1 <- "50000000-0000-4000-8000-000000000001"; id2 <- "50000000-0000-4000-8000-000000000002"
  pk <- vr_paquet(list(vente(NA, "2023-03-01", 6000, 100, id1), vente(NA, "2024-03-01", 4000, 50, id2)),
                  prelevements = rbind(vr_lot("L1", "ESSB", 100, id1), vr_lot("L2", "ESSB", 50, id2)))
  t0 <- inv_essences(VR_T0, c(ESSB = 400)); t1 <- inv_essences(VR_T1, c(ESSB = 450))
  r <- vr_calcul(pk, t0, t1, prix = NULL)
  expect_identical(ligne_prix(r, "ESSB")$source, "ventes_foret")
  expect_equal(ligne_prix(r, "ESSB")$prix_eur_m3, 10000 / 150, tolerance = 1e-9)
  expect_true(ligne_prix(r, "ESSB")$estime)
})

test_that("T39 : statut du descripteur seul / parametre seul / les deux", {
  skip_si_absent("bilan_valeur_risque")
  ref <- code_reference()
  t0 <- inv_essences(VR_T0, setNames(100, ref)); t1 <- inv_essences(VR_T1, setNames(120, ref))
  source_de <- function(flux, ...) {
    unique(ligne_prix(vr_calcul(flux, t0, t1, prix = NULL, ...), ref)$source)
  }
  pk_pub <- vr_paquet(vr_recette("autres_produits", "2023-03-01", 1), contrat = list(statut_foret = "publique"))
  expect_identical(source_de(pk_pub), "reference_onf")                                # descripteur seul
  expect_identical(source_de(NULL, statut_foret = "privee"), "reference_ffb")         # parametre seul
  expect_identical(source_de(pk_pub, statut_foret = "privee"), "reference_ffb")       # les deux : parametre
  pk_sans <- vr_paquet(vr_recette("autres_produits", "2023-03-01", 1), contrat = list(statut_foret = NULL))
  expect_warning(vr_calcul(pk_sans, t0, t1, prix = NULL, avertir = TRUE), class = "nemeton_vr_statut_absent")
})
