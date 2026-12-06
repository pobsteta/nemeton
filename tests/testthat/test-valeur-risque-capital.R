# Spec 076 (mission 171) : capital Vc a l'arbre ou a la classe — T9, T12, T16.
# Teste .vr_capital() directement (bilan_valeur_risque() vient d'une autre mission).
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

grille80 <- function(inv) {
  g <- .vr_prix_classes_inventaire(inv)
  data.frame(essence = g$essence, classe_diametre_cm = g$classe_diametre_cm, prix_eur_m3 = 80)
}

test_that("plein : valeur = volume x prix, a l'arbre", {
  inv <- vr_inv_plein(VR_T1, c(U1 = 400, U2 = 600))
  r <- .vr_capital(inv, grille80(inv))
  expect_equal(r$vc_eur, 1000 * 80, tolerance = 1e-9)
  expect_equal(r$surface_ha, 30)
  expect_true(all(r$par_classe$niveau == "arbre"))
  expect_equal(r$par_ugf$vc_eur, c(400, 600) * 80)
})

test_that("T9 : Vc / surface = p4_capital (spec 072), memes unites", {
  skip_if_not(exists("indicateur_p4_rendement_net", mode = "function"))
  inv <- vr_inv_plein(VR_T1, c(U1 = 400), c(U1 = 10))
  r <- .vr_capital(inv, grille80(inv))
  u <- data.frame(vocation = "production", species = "CHSE", P1 = r$par_ugf$p1_m3_ha, P2 = 5,
                  surface_ha = 10, R1_norm = 70, R2_norm = 40, R3_norm = 45, R4_norm = 80)
  p <- p4_parametres(surcharge = list(prix = list(par_essence = list(CHSE = 80))))
  p4 <- suppressMessages(indicateur_p4_rendement_net(u, parametres = p))
  expect_equal(r$vc_eur, p4$p4_capital * 10, tolerance = 1e-6)
  expect_equal(r$par_ugf$vc_eur_ha, p4$p4_capital, tolerance = 1e-6)
})

test_that("T12 : arbre (plein) et classe (echantillon), memes classes a l'affichage", {
  plein <- vr_inv_plein(VR_T0, c(U2 = 3), c(U2 = 20), diametre = 40)
  plein <- rbind(plein, transform(plein[1, ], diametre_cm = 44.9), transform(plein[1, ], diametre_cm = 45))
  ech <- vr_inv_echantillon(VR_T1)
  rp <- .vr_capital(plein, grille80(plein), "t0")
  re <- .vr_capital(ech, grille80(ech), "t1")
  expect_true(all(rp$par_classe$niveau == "arbre"))
  expect_true(all(re$par_classe$niveau == "classe"))
  expect_true(all(rp$par_classe$inventaire == "t0") && all(re$par_classe$inventaire == "t1"))
  # classes de 5 cm, borne inferieure incluse : 40 et 44,9 -> 40 ; 45 -> 45
  expect_setequal(rp$par_classe$classe_diametre_cm, c(40, 45))
  expect_equal(rp$par_classe$volume_m3[rp$par_classe$classe_diametre_cm == 40], 4)
  expect_equal(rp$par_classe$volume_m3[rp$par_classe$classe_diametre_cm == 45], 1)
  expect_equal(re$par_classe$classe_diametre_cm, 40)
  # echantillon : 110 m3/ha x 20 ha x 80 EUR
  expect_equal(re$vc_eur, 110 * 20 * 80, tolerance = 1e-9)
  expect_equal(re$par_classe$volume_m3, 110 * 20, tolerance = 1e-9)
})

test_that("echantillon stratifie : la somme ponderee suit les poids", {
  ech <- vr_inv_echantillon(VR_T1, strate = c("A", "A", "B", "B"))
  expect_equal(.vr_capital(ech, grille80(ech))$vc_eur, 110 * 20 * 80, tolerance = 1e-9)
})

test_that("essence sans prix : Vc NA, partiel et liste rendus, jamais zero", {
  inv <- rbind(vr_inv_plein(VR_T1, c(U1 = 100), c(U1 = 10)),
               vr_inv_plein(VR_T1, c(U1 = 50), c(U1 = 10), essence = "ZZZZ"))
  g <- grille80(inv)
  g$prix_eur_m3[g$essence == "ZZZZ"] <- NA
  r <- .vr_capital(inv, list(prix = g))
  expect_true(is.na(r$vc_eur))
  expect_equal(r$vc_partiel_eur, 8000)
  expect_identical(r$essences_sans_prix, "ZZZZ")
})

test_that("estimateur : S x moyenne ponderee, independant de la somme des poids (poids = 2, 4 placettes, 20 ha)", {
  ech <- vr_inv_echantillon(VR_T1)
  ech$poids <- 2   # somme des poids 8 ha != 20 ha de l'UGF
  r <- .vr_capital(ech, grille80(ech))
  expect_equal(r$vc_eur, 20 * 110 * 80, tolerance = 1e-9)
  expect_equal(r$par_ugf$volume_m3, 20 * 110, tolerance = 1e-9)
  expect_false(r$indicatif)
  # poids inegaux : moyenne ponderee des volumes a l'hectare (80, 100, 120, 140)
  ech$poids <- c(1, 1, 1, 5)
  attendu <- 20 * sum(c(1, 1, 1, 5) * c(80, 100, 120, 140)) / 8 * 80
  expect_equal(.vr_capital(ech, grille80(ech))$vc_eur, attendu, tolerance = 1e-9)
  # la fonction interne reutilisable (fourchette, mission 175)
  pl <- .vr_capital_placettes(ech)
  expect_equal(pl$vol_ha, c(80, 100, 120, 140))
  expect_equal(sum(.vr_capital_estimer(pl$vol_ha, pl$poids, pl$id_placette, 20)) * 80, attendu, tolerance = 1e-9)
})

test_that("plan sans poids mais avec surface de placette : poids egaux, Vc calcule, indicatif", {
  ech <- vr_inv_echantillon(VR_T1)
  ech$poids <- NULL
  expect_warning(r <- .vr_capital(ech, grille80(ech)), class = "nemeton_vr_plan_inconnu")
  expect_equal(r$vc_eur, 110 * 20 * 80, tolerance = 1e-9)
  expect_true(r$indicatif)
  expect_false(r$plan_connu)
})

test_that("surface de placette inconnue : Vc NA et avertissement", {
  ech <- vr_inv_echantillon(VR_T1)
  ech$surface_placette_m2 <- NULL
  expect_warning(r <- .vr_capital(ech, grille80(ech)), class = "nemeton_vr_plan_inconnu")
  expect_true(is.na(r$vc_eur))
  expect_false(r$plan_connu)
  expect_false(r$indicatif)
  ech2 <- vr_inv_echantillon(VR_T1, plan_connu = FALSE)   # aucune colonne de plan
  expect_warning(r2 <- .vr_capital(ech2, grille80(ech2)), class = "nemeton_vr_plan_inconnu")
  expect_true(is.na(r2$vc_eur))
})

test_that("la classe de prix vient de .vr_prix_classes_inventaire()", {
  inv <- vr_inv_plein(VR_T1, c(U1 = 3), c(U1 = 10), diametre = 40)
  inv$diametre_cm <- c(22.4, 22.5, 27.5)
  expect_equal(.vr_capital_classe_prix(inv), c(20, 25, 30))
})

test_that("colonnes manquantes : erreur typee", {
  expect_error(.vr_capital(data.frame(essence = "CHSE"), data.frame()), class = "nemeton_vr_inventaire_colonne")
})
