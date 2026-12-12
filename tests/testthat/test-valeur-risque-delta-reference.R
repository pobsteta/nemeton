# Spec 076 lot 2, mission 240 : delta de reference (R/vr_production.R), fonctions internes.
# Memes chiffres que L2-T1, T3, T10, T15, T17, T28, T29, T30 du testeur (test-valeur-risque-lot2-*.R),
# lus ici sur .vr_delta_reference() : production_valeur() n'existe pas encore (mission 5), ces tests
# du testeur restent sautes. Les jeux d'essai sont ceux du testeur (outils-lot2.R).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

# Forêt L2-A en echantillonnage « fidele » (comme test-valeur-risque-lot2-reference.R) : 2 placettes
# de 5 000 m2, par placette 15 tiges de la classe 40 (15 m3) et 6 tiges de la classe 45 (8 m3).
vr_t1_echantillon_l2a <- function() {
  d <- data.frame(id_ugf = "U1", vocation = "production", surface_ugf_ha = 10,
                  date_inventaire = as.character(VR_T1), mode_inventaire = "echantillon",
                  essence = "CHSE", stringsAsFactors = FALSE)
  d <- rbind(cbind(d, classe_diametre_cm = 40, nb_tiges = 15, volume_m3 = 15),
             cbind(d, classe_diametre_cm = 45, nb_tiges = 6, volume_m3 = 8))
  d <- d[rep(1:2, each = 2), ]
  d$id_placette <- rep(c("P1", "P2"), 2)
  d$surface_placette_m2 <- 5000
  d$poids <- 5
  d
}

# Calcul interne sur un inventaire t1 : grille etendue (c + 5) puis delta de reference.
delta_ref <- function(t1 = vr_t1_l2a(), g = vr_g(c(`40` = 0.4, `45` = 0.3)), prix = vr_prix_l2a(),
                      tarif = vr_tarif()) {
  inv <- suppressWarnings(valider_inventaire_vr(t1))
  gr <- suppressWarnings(.vr_grille_prix(inv, inv$date_inventaire[1], vr_deflateur_plat(),
                                         prix = prix, etendre = TRUE))
  .vr_delta_reference(inv, gr$prix, .vr_accroissement_lire(g), .vr_tarif_lire(tarif))
}

test_that("delta de reference a l'arbre (L2-T1, T3)", {
  r <- delta_ref()
  p <- r$production
  expect_equal(p$part_composition_eur_ha_an, (422.2082 + 91.03149) / 10, tolerance = 1e-6)
  expect_equal(p$part_volume_eur_ha_an, (483.3059 + 217.1357) / 10, tolerance = 1e-6)
  expect_equal(p$delta_eur_ha_an, 121.36813, tolerance = 1e-6)
  expect_equal(p$part_composition_eur_ha_an + p$part_volume_eur_ha_an, p$delta_eur_ha_an, tolerance = 1e-9)
  expect_equal(p$part_composition_pct, 42.288, tolerance = 1e-5)
  expect_equal(p$delta_volume_m3_ha_an, 9.316988 / 10, tolerance = 1e-6)
  expect_true(all(r$par_classe$niveau == "arbre"))
  expect_true(all(r$par_classe$methode_passage == "log"))
  expect_length(r$raisons, 0L)
})

test_that("prix sans classe : part de composition NA, delta = part de volume (L2-T10)", {
  r <- delta_ref(prix = vr_prix(80))
  p <- r$production
  expect_true(is.na(p$part_composition_eur_ha_an))
  expect_equal(p$part_volume_eur_ha_an, (552.3496 + 193.0095) / 10, tolerance = 1e-6)
  expect_equal(p$delta_eur_ha_an, 74.53591, tolerance = 1e-6)
  expect_true("part_composition_non_mesurable" %in% r$raisons)
})

test_that("classe manquante : c + 5 lu dans la grille et le tarif (L2-T28)", {
  t1 <- vr_inv_arbres(VR_T1, c(`40` = 300, `50` = 100))
  r <- delta_ref(t1 = t1, g = vr_g(c(`40` = 0.4, `50` = 0.2)), prix = vr_prix_l2a(p55 = 105))
  p <- r$production
  expect_equal(p$part_composition_eur_ha_an, (422.2082 + 33.4561) / 10, tolerance = 1e-5)
  expect_equal(p$part_volume_eur_ha_an, (483.3059 + 153.0127) / 10, tolerance = 1e-5)
  expect_equal(p$delta_eur_ha_an, 109.1983, tolerance = 1e-6)
  cl40 <- r$par_classe[r$par_classe$classe_diametre_cm == 40, ]
  expect_equal(sum(cl40$delta_eur_ha_an) * 10, 422.2082 + 483.3059, tolerance = 1e-6)
})

test_that("gradient de prix negatif garde (L2-T29)", {
  t1 <- vr_inv_arbres(VR_T1, c(`40` = 300))
  r <- delta_ref(t1 = t1, g = vr_g(c(`40` = 0.4)), prix = vr_prix_l2a(p40 = 70, p45 = 60))
  expect_equal(r$production$part_composition_eur_ha_an, -258.9731 / 10, tolerance = 1e-6)
  expect_equal(r$production$delta_eur_ha_an, 224.3327 / 10, tolerance = 1e-6)
  expect_true("gradient_prix_negatif" %in% r$raisons)
})

test_that("a la classe (passage) contre a l'arbre : +29,38 % (L2-T30)", {
  r <- delta_ref(t1 = vr_t1_echantillon_l2a())
  p <- r$production
  expect_equal(p$delta_eur_ha_an * 10, 1570.2857, tolerance = 1e-6)
  expect_equal(p$delta_eur_ha_an * 10 / 1213.6813 - 1, 0.2938, tolerance = 1e-3)
  expect_equal(p$part_volume_eur_ha_an * 10, 640.4837 + 260.9046, tolerance = 1e-5)
  expect_equal(p$part_composition_eur_ha_an * 10, 559.5163 + 109.3811, tolerance = 1e-5)
  expect_equal(p$part_volume_eur_ha_an + p$part_composition_eur_ha_an, p$delta_eur_ha_an, tolerance = 1e-9)
  expect_true(all(r$par_classe$niveau == "classe"))
  expect_true(all(r$par_classe$methode_passage == "passage"))
})

test_that("essence sans prix : delta NA, partiel et liste rendus (L2-T15) ; tarif absent (L2-T18)", {
  t1 <- rbind(vr_t1_l2a(), vr_inv_arbres(VR_T1, c(`40` = 50), essence = "HETR"))
  g <- rbind(vr_g(c(`40` = 0.4, `45` = 0.3)), vr_g(c(`40` = 0.4), essence = "HETR"))
  r <- delta_ref(t1 = t1, g = g, tarif = vr_tarif(c("CHSE", "HETR")))
  expect_true(is.na(r$production$delta_eur_ha_an))
  expect_equal(r$production$delta_partiel_eur_ha_an, 121.36813, tolerance = 1e-6)
  expect_true("HETR" %in% r$production$essences_sans_prix)
  r2 <- delta_ref(tarif = vr_tarif("HETR"))
  expect_true(is.na(r2$production$delta_eur_ha_an))
  expect_true("tarif_absent" %in% r2$raisons)
})

test_that("accroissement absent : NA et avertissement ; table invalide : erreur (L2-T17)", {
  cl <- character()
  r <- withCallingHandlers(delta_ref(g = vr_g(c(`40` = 0.4))), warning = function(w) {
    cl <<- c(cl, class(w))
    invokeRestart("muffleWarning")
  })
  expect_true("nemeton_vr_prod_accroissement_absent" %in% cl)
  expect_true(is.na(r$production$delta_eur_ha_an))
  for (col in c("convention_classe", "grandeur", "ecorce", "source")) {
    g <- vr_g(); g[[col]] <- NULL
    expect_error(.vr_accroissement_lire(g), class = "nemeton_vr_prod_accroissement_colonne")
  }
  neg <- vr_g(); neg$accroissement_cm_an[1] <- -0.1
  expect_error(.vr_accroissement_lire(neg), class = "nemeton_vr_prod_accroissement_invalide")
  inf <- vr_g(); inf$accroissement_cm_an[1] <- Inf
  expect_error(.vr_accroissement_lire(inf), class = "nemeton_vr_prod_accroissement_invalide")
  expect_null(.vr_accroissement_lire(NULL))
})

test_that("convention centree : moyenne des classes c et c + 5 (D18)", {
  g <- vr_g(c(`40` = 0.4, `45` = 0.2)); g$convention_classe <- "centree"
  a <- .vr_accroissement_classe(c("CHSE", "CHSE", "CHSE"), c(40, 45, 50), .vr_accroissement_lire(g))
  expect_equal(a, c(0.3, NA, NA))
})
