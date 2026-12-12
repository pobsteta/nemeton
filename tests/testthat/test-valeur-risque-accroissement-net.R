# Spec 076 lot 2, mission 241 : accroissement net, LMDI par essence, ventes sans lot, essences
# nouvelles (R/vr_accroissement_net.R, fonctions internes). Memes chiffres que L2-T5, T6, T26, T31
# du testeur, lus sur .vr_accroissement_net() : production_valeur() n'existe pas encore (mission 5),
# ces tests du testeur restent sautes. Attendus tires de la spec (spec-lot2.md par. 10).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

# Montage minimal du bilan : memes briques que .vr_bilan(), flux deja dans la periode (plat 100).
net_calcul <- function(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = NULL, prix = vr_prix_l2a(), env = parent.frame()) {
  i1 <- suppressWarnings(valider_inventaire_vr(t1))
  i0 <- suppressWarnings(valider_inventaire_vr(t0))
  d1 <- i1$date_inventaire[1]; d0 <- i0$date_inventaire[1]
  paquet <- if (!is.null(flux)) lire_paquet_flux(flux)
  fp <- paquet$flux
  if (!is.null(fp)) fp <- fp[fp$date_evenement > d0 & fp$date_evenement <= d1, , drop = FALSE]
  gr <- suppressWarnings(.vr_grille_prix(rbind(i0[, .vr_inv_colonnes], i1[, .vr_inv_colonnes]), d1,
                                         vr_deflateur_plat(), prix = prix))
  c1 <- suppressWarnings(.vr_capital(i1, gr, "t1"))
  c0 <- suppressWarnings(.vr_capital(i0, gr, "t0"))
  aff <- if (!is.null(fp)) .vr_affouage(fp, paquet$prelevements, gr, i1)
  var <- suppressWarnings(.vr_variation_capital(i0, i1, gr, NULL, flux = fp, lots = paquet$prelevements,
                                                t0 = d0, t1 = d1, affouage = aff,
                                                capital_t0 = c0, capital_t1 = c1))
  r <- .vr_accroissement_net(c0, c1, var, fp, paquet$prelevements, gr, i1, d0, d1, affouage = aff)
  r$var <- var
  r
}
t5 <- function(env = parent.frame()) net_calcul(flux = vr_paquet_t5(env = env))

test_that("accroissement net de L2-T5 : croissance, volume, delta (L2-T5)", {
  r <- t5()
  p <- r$production
  expect_equal(p$croissance_valeur_eur, 35400 - 26800 + 2100, tolerance = 1e-9)
  expect_equal(p$croissance_volume_m3, 460 - 360 + 30, tolerance = 1e-9)
  expect_equal(r$prelevements$volume_m3, 30, tolerance = 1e-9)
  expect_equal(r$prelevements$valeur_eur, 2100, tolerance = 1e-9)
  expect_equal(p$delta_eur_ha_an, 10700 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(p$delta_eur_ha_an, 213.9122, tolerance = 1e-6)
  expect_equal(p$delta_volume_m3_ha_an, 130 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_identical(r$libelle, "accroissement net")
  expect_equal(p$ecart_ventes_sans_lot_eur, 0)
})

test_that("LMDI de L2-T5 : parts exactes, composition indicative (L2-T6)", {
  r <- t5()
  p <- r$production
  # recalcul independant : Vc* = 37 500, V* = 490
  L <- 10700 / log(37500 / 26800)
  expect_equal(L, 31851.02, tolerance = 1e-6)
  expect_equal(L * log(490 / 360), 9819.71, tolerance = 1e-6)
  expect_equal(p$part_volume_eur_ha_an, 196.3136, tolerance = 1e-6)
  expect_equal(p$part_composition_eur_ha_an, 17.5985, tolerance = 1e-5)
  expect_equal(p$part_volume_eur_ha_an + p$part_composition_eur_ha_an, p$delta_eur_ha_an, tolerance = 1e-9)
  expect_equal(p$part_composition_pct, 8.23, tolerance = 1e-3)
  expect_true("recrutement_non_separe" %in% r$raisons)
  expect_equal(r$par_essence$effet_volume_eur + r$par_essence$effet_composition_eur, 10700, tolerance = 1e-9)
})

test_that("delta negatif rendu tel quel, decroissance nette (L2-T31)", {
  r <- net_calcul(t1 = vr_inv_arbres(VR_T1, c(`40` = 200, `45` = 60)))
  p <- r$production
  expect_equal(p$delta_eur_ha_an, -5600 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_true("accroissement_net_negatif" %in% r$raisons)
  expect_identical(r$libelle, "décroissance nette")
  expect_equal(p$part_volume_eur_ha_an + p$part_composition_eur_ha_an, p$delta_eur_ha_an, tolerance = 1e-9)
  expect_equal(r$prelevements$volume_m3, 0)
})

vsl_flux <- function(q, date = "2022-09-01") {
  vr_recette("bois_sur_pied", date, 1400, quantite = q, unite = "m3", essence = "CHSE", ug = "U1", id = vr_id(3))
}

test_that("vente sans lot avec quantite : regle C.2, prelevement et ecart (L2-T26)", {
  r <- NULL
  w <- vr_avertissements(r <- net_calcul(flux = vr_paquet_t5(list(vsl_flux(20)))))
  p <- r$production
  prix_moyen <- (300 * 70 + 160 * 90) / 460
  expect_equal(prix_moyen, 76.9565, tolerance = 1e-6)
  expect_equal(r$prelevements$volume_m3, 50, tolerance = 1e-9)
  expect_equal(p$ecart_ventes_sans_lot_eur, 1539.13, tolerance = 1e-6)
  expect_equal(p$croissance_valeur_eur, 10700 + 1539.13, tolerance = 1e-6)
  expect_equal(p$croissance_volume_m3, 150, tolerance = 1e-9)
  expect_equal(r$prelevements$valeur_eur, 2100 + 1539.13, tolerance = 1e-6)
  expect_true("nemeton_vr_prix_moyen_toutes_classes" %in% w)
  # l'ecart au lot 1 est exactement l'ecart rendu ; LMDI toujours exacte
  expect_equal(p$croissance_valeur_eur - r$var$croissance, p$ecart_ventes_sans_lot_eur, tolerance = 1e-9)
  expect_equal(sum(r$par_essence$effet_volume_eur + r$par_essence$effet_composition_eur),
               p$croissance_valeur_eur, tolerance = 1e-9)
  expect_false("ventes_sans_lot_recentes" %in% r$raisons)
  expect_false("vente_sans_volume" %in% r$raisons)
})

test_that("vente sans lot sans quantite : delta inchange, ordre de grandeur, vente_sans_volume (L2-T26)", {
  r <- net_calcul(flux = vr_paquet_t5(list(vsl_flux(NA))))
  p <- r$production
  expect_equal(p$delta_eur_ha_an, 213.9122, tolerance = 1e-6)
  expect_equal(p$ordre_grandeur_vente_sans_volume_eur_ha_an, 1400 / 10 / VR_DUREE, tolerance = 1e-9)
  expect_equal(p$ordre_grandeur_vente_sans_volume_eur_ha_an, 27.9885, tolerance = 1e-6)
  expect_true("vente_sans_volume" %in% r$raisons)
  expect_equal(p$ecart_ventes_sans_lot_eur, 0)
})

test_that("vente sans lot recente : indicatif meme avec quantite (D12)", {
  r <- suppressWarnings(net_calcul(flux = vr_paquet_t5(list(vsl_flux(20, "2024-06-01")))))
  expect_true("ventes_sans_lot_recentes" %in% r$raisons)
  expect_equal(r$production$ecart_ventes_sans_lot_eur, 1539.13, tolerance = 1e-6)
})

test_that("une vente sans lot hors de la periode n'entre pas", {
  r <- net_calcul(flux = vr_paquet_t5(list(vsl_flux(20, "2019-06-01"))))
  expect_equal(r$production$ecart_ventes_sans_lot_eur, 0)
  expect_equal(r$prelevements$volume_m3, 30)
})

test_that("essence nouvelle : croissance en effet de volume, composition NA (spec 4.2)", {
  # t1 : meme foret + 20 tiges de 40 cm d'une essence absente a t0 (prix 50 EUR/m3)
  t1 <- rbind(vr_t1_l2a(), vr_inv_arbres(VR_T1, c(`40` = 20), essence = "FASY"))
  prix <- rbind(vr_prix_l2a(), data.frame(essence = "FASY", classe_diametre_cm = 40, prix_eur_m3 = 50,
                                          annee_prix = 2025L))
  r <- NULL
  w <- vr_avertissements(r <- net_calcul(t1 = t1, prix = prix))
  expect_true("nemeton_vr_prod_essence_nouvelle" %in% w)
  expect_true("essence_nouvelle" %in% r$raisons)
  f <- r$par_essence[r$par_essence$essence == "FASY", ]
  expect_equal(f$effet_volume_eur, 20 * 50, tolerance = 1e-9)
  expect_true(is.na(f$effet_composition_eur))
  # le total reste exact : la croissance de l'essence nouvelle est entierement du volume
  p <- r$production
  expect_equal(p$croissance_valeur_eur, 35400 + 1000 - 26800, tolerance = 1e-9)
  expect_equal(p$part_volume_eur_ha_an + p$part_composition_eur_ha_an, p$delta_eur_ha_an, tolerance = 1e-9)
  chse <- r$par_essence[r$par_essence$essence == "CHSE", ]
  expect_equal(chse$effet_volume_eur + chse$effet_composition_eur, 35400 - 26800, tolerance = 1e-9)
})
