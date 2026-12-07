# Spec 076 (mission 166) : niveau de calcul et fourchette d'echantillonnage — T12, T27, T28.
# Interface : fixtures/valeur_risque/INTERFACE.md (variance entre placettes, Student n-1,
# sans correction de population finie, choix du testeur n° 2).
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

# Placettes de 1 000 m2 (0,1 ha) a 8, 10, 12, 14 m3 -> 80, 100, 120, 140 m3/ha ;
# U2 = 20 ha, prix 80 EUR/m3.
mu <- 110; s2 <- var(c(80, 100, 120, 140)); n <- 4
vc_echantillon <- mu * 20 * 80
demi_largeur_vc <- qt(0.975, n - 1) * sqrt(s2 / n) * 20 * 80

un_flux <- function(env = parent.frame()) vr_paquet(vr_depense("impots_fonciers", "2023-06-01", 100), env = env)
t0_plein_u2 <- function() vr_inv_plein(VR_T0, c(U2 = 600), c(U2 = 20))

test_that("T12 : plein a l'arbre, echantillon a la classe, memes classes a l'affichage", {
  skip_si_absent("bilan_valeur_risque")
  plein <- vr_inv_plein(VR_T0, c(U2 = 3), c(U2 = 20), diametre = 40)
  plein <- rbind(plein, transform(plein[1, ], diametre_cm = 44.9), transform(plein[1, ], diametre_cm = 45))
  ech <- vr_inv_echantillon(VR_T1)
  r <- vr_calcul(NULL, t0 = plein, t1 = ech)
  pc <- r$capital$par_classe
  expect_true(all(pc$niveau[pc$inventaire == "t0"] == "arbre"))
  expect_true(all(pc$niveau[pc$inventaire == "t1"] == "classe"))
  # classes de 5 cm, borne inferieure incluse : 40 et 44,9 -> 40 ; 45 -> 45
  t0 <- pc[pc$inventaire == "t0", ]
  expect_setequal(t0$classe_diametre_cm, c(40, 45))
  expect_equal(sum(t0$volume_m3[t0$classe_diametre_cm == 40]), 4)
  expect_equal(sum(t0$volume_m3[t0$classe_diametre_cm == 45]), 1)
  expect_true(all(pc$classe_diametre_cm[pc$inventaire == "t1"] == 40))
})

test_that("T27 : t0 en plein, t1 echantillonne -> variance de t0 nulle, fourchette de t1 seule", {
  skip_si_absent("bilan_valeur_risque")
  r <- vr_calcul(un_flux(), t0_plein_u2(), vr_inv_echantillon(VR_T1))
  expect_equal(r$capital$vc_t1_eur, vc_echantillon, tolerance = 1e-9)
  f <- r$fourchette
  expect_equal(f$vc_t0, rep(600 * 80, 2), tolerance = 1e-9)                 # exact : intervalle degenere
  expect_equal(diff(f$vc_t1) / 2, demi_largeur_vc, tolerance = 1e-9)
  expect_equal(diff(f$variation_capital) / 2, demi_largeur_vc, tolerance = 1e-9)
  expect_equal(mean(f$variation_capital), vc_echantillon - 600 * 80, tolerance = 1e-9)
})

test_that("T28 : plan connu -> intervalle de Student ; plan inconnu ou n < 2 -> indicatif sans intervalle", {
  skip_si_absent("bilan_valeur_risque")
  connu <- vr_calcul(un_flux(), t0_plein_u2(), vr_inv_echantillon(VR_T1))
  expect_identical(connu$statut, "complet")
  expect_equal(connu$fourchette$vc_t1, vc_echantillon + c(-1, 1) * demi_largeur_vc, tolerance = 1e-9)
  inconnu <- vr_calcul(un_flux(), t0_plein_u2(), vr_inv_echantillon(VR_T1, plan_connu = FALSE))
  expect_identical(inconnu$statut, "indicatif")
  expect_null(inconnu$fourchette)
  une_placette <- vr_calcul(un_flux(), t0_plein_u2(), vr_inv_echantillon(VR_T1, vol_placette = 10))
  expect_identical(une_placette$statut, "indicatif")
  expect_null(une_placette$fourchette)
  # inventaires en plein : variance nulle, pas de fourchette
  plein <- vr_calcul(un_flux())
  expect_identical(plein$statut, "complet")
})

test_that("T28 : strate donnee -> variance stratifiee (Cochran 1977, chap. 5)", {
  skip_si_absent("bilan_valeur_risque")
  # deux strates de 2 placettes, poids = 5 ha chacune : 8,10 m3 (A) et 12,14 m3 (B)
  strat <- vr_inv_echantillon(VR_T1, strate = c("A", "A", "B", "B"))
  r <- vr_calcul(un_flux(), t0_plein_u2(), strat)
  # moyennes de strate 90 et 130 m3/ha, variances 200 chacune, W_h = 0,5, n_h = 2
  var_moy <- sum(c(0.5, 0.5)^2 * c(200, 200) / c(2, 2))   # = 50 (deux strates)
  expect_equal(var_moy, 50)
  attendu <- qt(0.975, 4 - 2) * sqrt(var_moy) * 20 * 80    # ddl = n - L = 2
  expect_equal(r$capital$vc_t1_eur, 110 * 20 * 80, tolerance = 1e-9)
  expect_equal(diff(r$fourchette$vc_t1) / 2, attendu, tolerance = 1e-6)
})

test_that("T28 (mission 176) : strate a une seule placette -> pas de fourchette ; poids inegaux ; un seul inventaire", {
  skip_si_absent("bilan_valeur_risque")
  # strate B reduite a une placette : variance de strate inestimable
  strat <- vr_inv_echantillon(VR_T1, strate = c("A", "A", "A", "B"))
  r_strat <- vr_calcul(un_flux(), t0_plein_u2(), strat)
  expect_null(r_strat$fourchette)
  # un echantillon sans fourchette n'est jamais complet (spec 4.8, Q5)
  expect_identical(r_strat$statut, "indicatif")
  expect_true("fourchette_non_calculable" %in% r_strat$indicatif_raisons)
  expect_false(is.na(r_strat$capital$vc_t1_eur))
  # poids inegaux : la demi-largeur reste finie, positive, et centree sur Vc
  ine <- vr_inv_echantillon(VR_T1)
  ine$poids <- c(2, 4, 6, 8)
  f <- vr_calcul(un_flux(), t0_plein_u2(), ine)$fourchette
  expect_true(diff(f$vc_t1) > 0)
  expect_equal(mean(f$vc_t1), vr_calcul(un_flux(), t0_plein_u2(), ine)$capital$vc_t1_eur, tolerance = 1e-9)
  # sans second inventaire : vc_t1 seul
  seul <- vr_calcul(NULL, t0 = NULL, t1 = vr_inv_echantillon(VR_T1))$fourchette
  expect_equal(diff(seul$vc_t1) / 2, demi_largeur_vc, tolerance = 1e-9)
  expect_true(all(is.na(seul$vc_t0)))
  # t0 et t1 echantillonnes : variances sommees (independance, choix C9)
  # placettes differentes aux deux dates (mission 205 : memes placettes = appariement, voir
  # test-valeur-risque-mission205.R) ; l'assertion reste celle du testeur
  t0_autres <- vr_inv_echantillon(VR_T0)
  t0_autres$id_placette <- paste0("A", seq_len(nrow(t0_autres)))
  deux <- vr_calcul(un_flux(), t0_autres, vr_inv_echantillon(VR_T1))$fourchette
  expect_equal(diff(deux$variation_capital) / 2, qt(0.975, 6) * sqrt(2 * (s2 / n)) * 20 * 80, tolerance = 1e-9)
})
