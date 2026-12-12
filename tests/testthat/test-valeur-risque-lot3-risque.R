# Spec 076 lot 3 (mission 239, rôle testeur) : lambda, d, ell, pertes si sinistre, décision en fourchette,
# calage par multiplicateur. L3-T1 à T6, T9. Chiffres recalculés par script (m239 : tous confirmés).
# Rouge attendu : sautés tant que risque_valeur() n'existe pas. Interface : INTERFACE-lot3.md.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)   # expect_warning(class =) / expect_error(class =) exigent : la classe doit etre levee

risque <- function(ugf = vr_ugf_l3a(), ..., r = 0.02) {
  suppressWarnings(risque_valeur(ugf, taux_proprietaire = r, ...))
}

test_that("L3-T1 : lambda, d, ell par alea (L3-A)", {
  skip_si_absent("risque_valeur")
  r <- risque()
  expect_equal(r$lambda[VR_ALEAS], c(incendie = 0.01, tempete = 0.02, secheresse_sanitaire = 0.03, abroutissement = 0.02),
               tolerance = 1e-12)
  expect_equal(r$d[VR_ALEAS], c(incendie = 0.16, tempete = 0.25, secheresse_sanitaire = 0.16, abroutissement = 0),
               tolerance = 1e-12)
  expect_equal(r$ell$central[VR_ALEAS], c(incendie = 0.0016, tempete = 0.0050, secheresse_sanitaire = 0.0048,
                                          abroutissement = 0), tolerance = 1e-12)
  expect_true("lambda_provisoire" %in% r$indicatif_raisons)
  expect_identical(r$statut, "indicatif")
})

test_that("L3-T1 : la fourchette porte sur ell (x0,5 / x2), ecretee a d", {
  skip_si_absent("risque_valeur")
  r <- risque()
  expect_equal(r$ell$bas[VR_ALEAS], 0.5 * r$ell$central[VR_ALEAS], tolerance = 1e-12)
  expect_equal(r$ell$haut[VR_ALEAS], 2 * r$ell$central[VR_ALEAS], tolerance = 1e-12)
  expect_true(all(r$ell$haut <= r$d + 1e-12))
})

test_that("L3-T2 : perte attendue annuelle, egale a p4_pertes_attendues x Vc", {
  skip_si_absent("risque_valeur", "indicateur_p4_rendement_net")
  r <- risque()
  expect_equal(sum(r$ell$central), 0.0114, tolerance = 1e-12)
  expect_equal(r$perte_attendue_annuelle$central, 40.356, tolerance = 1e-9)
  p4 <- suppressWarnings(indicateur_p4_rendement_net(vr_ugf_l3a()))
  expect_equal(r$perte_attendue_annuelle$central, p4$p4_pertes_attendues * 3540, tolerance = 1e-9)
})

test_that("L3-T3 : perte si sinistre = Vc x d, puis x surface", {
  skip_si_absent("risque_valeur")
  r <- risque()
  expect_equal(r$perte_si_sinistre[VR_ALEAS], c(incendie = 566.4, tempete = 885, secheresse_sanitaire = 566.4,
                                                abroutissement = 0), tolerance = 1e-9)
  expect_equal(r$perte_si_sinistre_foret[VR_ALEAS], c(incendie = 5664, tempete = 8850, secheresse_sanitaire = 5664,
                                                      abroutissement = 0), tolerance = 1e-9)
  expect_false(any(grepl("capital_expose", names(r))))
})

# Jeu de T4 / T5 : mode p4, Vc = 10 000, r = 0,02, vocation production (recolter, seuil 0,005).
test_that("L3-T4 : decision en fourchette, delta = 300 (mode p4)", {
  skip_si_absent("risque_valeur")
  r <- risque(vr_ugf_l3a(capital = 10000, gain = 300, mode_delta = "p4"))
  expect_equal(r$decision$ecart$central, -0.0014, tolerance = 1e-9)
  expect_equal(r$decision$ecart$bas, 0.0043, tolerance = 1e-9)
  expect_equal(r$decision$ecart$haut, -0.0128, tolerance = 1e-9)
  expect_identical(c(r$decision$bas, r$decision$central, r$decision$haut), c("equilibre", "equilibre", "recolter"))
  expect_true(r$decision$decision_incertaine)
  expect_identical(r$decision$affichee, "equilibre")   # le central, jamais la plus favorable
  expect_identical(r$decision$mode_delta, "p4")
})

test_that("L3-T5 : decision stable, delta = 500", {
  skip_si_absent("risque_valeur")
  r <- risque(vr_ugf_l3a(capital = 10000, gain = 500, mode_delta = "p4"))
  expect_identical(c(r$decision$bas, r$decision$central, r$decision$haut), rep("capitaliser", 3))
  expect_false(r$decision$decision_incertaine)
})

test_that("L3-T6 : sans taux_proprietaire, r = taux_exige et decision = p4_decision", {
  skip_si_absent("risque_valeur", "indicateur_p4_rendement_net")
  u <- vr_ugf_l3a(capital = 10000, gain = 300, mode_delta = "p4")
  r <- suppressWarnings(risque_valeur(u))
  p4 <- suppressWarnings(indicateur_p4_rendement_net(u))
  expect_identical(r$decision$central, p4$p4_decision)
  expect_equal(r$decision$ecart$central, p4$p4_ecart, tolerance = 1e-9)
  expect_identical(r$decision$mode_delta, "p4")
})

test_that("L3-T4 : cas limites (delta NA, score absent, Vc nul)", {
  skip_si_absent("risque_valeur")
  r <- risque(vr_ugf_l3a(gain = NA_real_))
  expect_true(is.na(r$decision$central))
  u <- vr_ugf_l3a(); u$R2_norm <- NA_real_
  r2 <- risque(u)
  expect_true(is.na(r2$ell$central[["tempete"]]))
  expect_true(is.na(sum(r2$ell$central)))
  expect_true(is.na(r2$decision$central))
  expect_true(is.na(risque(vr_ugf_l3a(capital = 0))$decision$central))
})

# Calage par multiplicateur : R_ref = 50 (pas de moyenne de SER), aleas calés tempête + sécheresse.
test_that("L3-T9 : k = m_cata / sum(p_max part_perdue (1 - R_ref/100)), le R de l'UGF module le niveau", {
  skip_si_absent("risque_valeur")
  r <- risque(mortalite = vr_mortalite(m_fond = 0.0010, m_cata = 0.0165))
  expect_equal(r$calage$k[["CHSE"]], 1.5, tolerance = 1e-9)
  expect_equal(r$ell$central[["tempete"]], 0.0075, tolerance = 1e-9)
  expect_equal(r$ell$central[["secheresse_sanitaire"]], 0.0072, tolerance = 1e-9)
  expect_equal(r$ell$central[["incendie"]], 0.0016, tolerance = 1e-9)         # non calé : inchangé
  expect_equal(sum(r$ell$central), 0.0163, tolerance = 1e-9)
  expect_true("r_ref_provisoire" %in% r$indicatif_raisons)
  k1 <- risque(mortalite = vr_mortalite(m_cata = 0.011))
  k05 <- risque(mortalite = vr_mortalite(m_cata = 0.0055))
  expect_equal(k1$calage$k[["CHSE"]], 1, tolerance = 1e-9)
  expect_equal(k05$calage$k[["CHSE"]], 0.5, tolerance = 1e-9)                  # pas de plancher
})

test_that("L3-T9 : une UGF de R plus bas a un ell plus haut ; m_fond n'entre dans aucun ell", {
  skip_si_absent("risque_valeur")
  m <- vr_mortalite(m_cata = 0.0165)
  bas <- risque(vr_ugf_l3a(R = c(80, 20, 60, 100)), mortalite = m)
  ref <- risque(mortalite = m)
  expect_gt(bas$ell$central[["tempete"]], ref$ell$central[["tempete"]])
  expect_equal(bas$ell$central[["tempete"]], 1.5 * 0.02 * 0.5 * 0.8, tolerance = 1e-9)
  f1 <- risque(mortalite = vr_mortalite(m_fond = 0.001, m_cata = 0.0165))
  f2 <- risque(mortalite = vr_mortalite(m_fond = 0.010, m_cata = 0.0165))
  expect_equal(f1$ell$central, f2$ell$central, tolerance = 1e-12)
})

test_that("L3-T9 : fourchette apres calage = intervalle de confiance de m_cata transporte par k", {
  skip_si_absent("risque_valeur")
  m <- vr_mortalite(m_cata = 0.0165); m$m_cata_ic_bas <- 0.0110; m$m_cata_ic_haut <- 0.0220
  r <- risque(mortalite = m)
  expect_equal(r$ell$bas[["tempete"]], r$ell$central[["tempete"]] * 0.0110 / 0.0165, tolerance = 1e-9)
  expect_equal(r$ell$haut[["tempete"]], r$ell$central[["tempete"]] * 0.0220 / 0.0165, tolerance = 1e-9)
})

test_that("L3-T8 : UGF melangee, k ponderé par la part de capital (0,6 x 1,5 + 0,4 x 1,0 = 1,3)", {
  skip_si_absent("risque_valeur")
  m <- rbind(vr_mortalite(m_cata = 0.0165, essence = "CHSE"), vr_mortalite(m_cata = 0.011, essence = "HETR"))
  u <- vr_ugf_l3a()
  u$composition <- list(data.frame(essence = c("CHSE", "HETR"), part_capital = c(0.6, 0.4)))
  r <- risque(u, mortalite = m)
  expect_equal(r$calage$k[["CHSE"]], 1.5, tolerance = 1e-9)
  expect_equal(r$calage$k[["HETR"]], 1.0, tolerance = 1e-9)
  expect_equal(r$calage$k[["UGF"]], 1.3, tolerance = 1e-9)
})
