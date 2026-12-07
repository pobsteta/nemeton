# Mission 173 : affouage (T34), au niveau interne.
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

# Grille REELLE de la mission 170 (jamais fabriquee a la main pour les cas de prix par classe).
inv_qu <- function(diam, vol) data.frame(essence = "QURO", diametre_cm = diam, volume_m3 = vol,
                                         stringsAsFactors = FALSE)
grille_reelle <- function(inv, ..., statut = "publique") {
  suppressWarnings(.vr_grille_prix(inv, VR_T1, vr_deflateur_plat(), statut_foret = statut, ...))
}
fa <- function(id = "a1", m = 1000, q = 50, unite = "m3", essence = NA_character_) {
  data.frame(id_flux = id, poste = "bois_delivres", montant_eur = m, quantite = q,
             unite = unite, essence = essence, stringsAsFactors = FALSE)
}
grille40 <- data.frame(essence = "CHEN", classe_diametre_cm = NA_real_, prix_eur_m3 = 40,
                       stringsAsFactors = FALSE)

test_that("T34 : taxe 1000, 50 m3, prix 40 -> avantage 1000, taxe en recette de gestion", {
  r <- .vr_affouage(fa(), NULL, grille40)
  expect_equal(r$taxe_affouage_eur, 1000)
  expect_equal(r$volume_delivre_m3, 50)
  expect_equal(r$valeur_sur_pied_eur, 2000)
  expect_equal(r$avantage_habitants_eur, 50 * 40 - 1000)
  # la taxe reste dans les recettes de gestion du solde (par. 4.5)
  s <- .vr_solde_postes(data.frame(poste = "bois_delivres", sens = "recette", montant_eur = 1000,
                                   stringsAsFactors = FALSE))
  expect_equal(s$recettes_gestion_eur, 1000)
})

test_that("T34 : sans volume, NA et avertissement", {
  expect_warning(r <- .vr_affouage(fa(q = NA, unite = NA), NULL, grille40),
                 class = "nemeton_vr_volume_affouage_absent")
  expect_true(is.na(r$avantage_habitants_eur))
  expect_true(is.na(r$volume_delivre_m3))
  expect_equal(r$taxe_affouage_eur, 1000)
})

test_that("volume pris dans prelevements.csv a defaut de quantite, valorise par essence et classe", {
  lots <- data.frame(id_flux = "a1", essence = c("CHEN", "HETR"), classe_diametre_cm = c(30, NA),
                     volume_m3 = c(10, 10), stringsAsFactors = FALSE)
  g <- data.frame(essence = c("CHEN", "CHEN", "HETR"), classe_diametre_cm = c(30, NA, NA),
                  prix_eur_m3 = c(60, 40, 20), stringsAsFactors = FALSE)
  r <- .vr_affouage(fa(q = NA, unite = NA), lots, g)
  expect_equal(r$volume_delivre_m3, 20)
  expect_equal(r$valeur_sur_pied_eur, 10 * 60 + 10 * 20)
  expect_equal(r$avantage_habitants_eur, 800 - 1000)  # negatif rendu tel quel
})

test_that("essence sans prix : NA et avertissement, jamais zero", {
  expect_warning(r <- .vr_affouage(fa(essence = "SAPI"), NULL, grille40),
                 class = "nemeton_vr_affouage_prix_absent")
  expect_true(is.na(r$avantage_habitants_eur))
  expect_equal(r$sans_prix, "SAPI")
})

test_that("grille a plusieurs prix et ecriture sans essence : pas de prix invente", {
  g <- rbind(grille40, data.frame(essence = "HETR", classe_diametre_cm = NA_real_, prix_eur_m3 = 20))
  expect_warning(r <- .vr_affouage(fa(), NULL, g), class = "nemeton_vr_affouage_prix_absent")
  expect_true(is.na(r$avantage_habitants_eur))
})

test_that("aucune ecriture bois_delivres : zeros, sans avertissement", {
  f <- fa(); f$poste <- "bois_sur_pied"
  expect_no_warning(r <- .vr_affouage(f, NULL, grille40))
  expect_equal(r$taxe_affouage_eur, 0)
  expect_equal(r$avantage_habitants_eur, 0)
})

test_that("grille passee comme liste de .vr_grille_prix()", {
  r <- .vr_affouage(fa(), NULL, list(prix = grille40, essences_sans_prix = character()))
  expect_equal(r$avantage_habitants_eur, 1000)
})

test_that("essence avec prix saisi (grille reelle) : classes a prix unique, sans avertissement", {
  inv <- inv_qu(c(20, 40, 75), c(10, 10, 10))
  g <- grille_reelle(inv, prix = data.frame(essence = "QURO", prix_eur_m3 = 55))
  expect_true(all(g$prix$source == "saisie"))
  expect_false(anyNA(g$prix$classe_diametre_cm))   # la vraie grille rend toujours une classe
  expect_no_warning(r <- .vr_affouage(fa(essence = "QURO"), NULL, g, inv))
  expect_equal(r$valeur_sur_pied_eur, 50 * 55)
  expect_equal(r$avantage_habitants_eur, 50 * 55 - 1000)
})

test_that("essence a prix par classe : moyenne ponderee par le volume de l'inventaire + avertissement", {
  inv <- inv_qu(c(20, 40, 75), c(10, 30, 60))
  g <- grille_reelle(inv)
  p <- g$prix$prix_eur_m3
  expect_gt(length(unique(p)), 1L)
  attendu <- sum(p * c(10, 30, 60)) / 100
  expect_warning(r <- .vr_affouage(fa(essence = "QURO"), NULL, g, inv),
                 class = "nemeton_vr_prix_moyen_toutes_classes")
  expect_equal(r$valeur_sur_pied_eur, 50 * attendu)
  expect_equal(r$avantage_habitants_eur, 50 * attendu - 1000)
})

test_that("lot sans classe de diametre : meme regle, classe connue : prix de la classe", {
  inv <- inv_qu(c(20, 40, 75), c(10, 30, 60))
  g <- grille_reelle(inv)
  p <- g$prix$prix_eur_m3
  lot <- function(cl) data.frame(id_flux = "a1", essence = "QURO", classe_diametre_cm = cl,
                                 volume_m3 = 50, stringsAsFactors = FALSE)
  expect_warning(r <- .vr_affouage(fa(q = NA, unite = NA), lot(NA_real_), g, inv),
                 class = "nemeton_vr_prix_moyen_toutes_classes")
  expect_equal(r$valeur_sur_pied_eur, 50 * sum(p * c(10, 30, 60)) / 100)
  expect_no_warning(r2 <- .vr_affouage(fa(q = NA, unite = NA), lot(40), g, inv))
  expect_equal(r2$valeur_sur_pied_eur, 50 * p[g$prix$classe_diametre_cm == 40])
})

test_that("ecriture sans essence ni lot : prix unique de la grille reelle (decision de l'orchestrateur)", {
  inv <- inv_qu(c(20, 40), c(10, 10))
  g <- grille_reelle(inv, prix = data.frame(essence = "QURO", prix_eur_m3 = 55))
  expect_equal(.vr_affouage(fa(), NULL, g, inv)$valeur_sur_pied_eur, 50 * 55)
  expect_warning(.vr_affouage(fa(), NULL, grille_reelle(inv_qu(c(20, 40), c(10, 10))), inv),
                 class = "nemeton_vr_affouage_prix_absent")
})
