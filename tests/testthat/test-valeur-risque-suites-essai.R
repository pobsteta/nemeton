# Mission 202 : suites de l'essai terrain (defauts 3, 4, 5, 8, 9). Couches et flux fictifs.
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

un_ugf <- function(date) vr_inv_plein(date, vol = c(U1 = 400), surf = c(U1 = 10))
t0_u1 <- function() un_ugf(VR_T0)
t1_u1 <- function() vr_inv_plein(VR_T1, vol = c(U1 = 500), surf = c(U1 = 10))

test_that("defaut 3 : sans couche ugf ni ug_id, motif ugf_inconnue (pas hors_ugf)", {
  skip_if_not_installed("sf")
  pl <- sf::st_as_sf(data.frame(plot_id = c("P1", "P2"), date_visite = "2024-05-10",
                                surface_placette_m2 = 500, x = c(1, 2), y = c(1, 2)),
                     coords = c("x", "y"), crs = 2154)
  ar <- data.frame(plot_id = "P1", tree_id = "1", espece = "QUPE", dbh_cm = 30, volume_m3 = 0.9)
  ugf <- data.frame(id_ugf = c("U1", "U2"), surface_ugf_ha = 5)
  r <- suppressWarnings(inventaire_depuis_projet(list(placettes = pl, arbres = ar), ugf))
  expect_true(all(r$ecartes$motif[r$ecartes$type == "placette"] == "ugf_inconnue"))
  # avec une couche ugf qui ne contient pas la placette : hors_ugf
  zone <- sf::st_sf(ug_id = "U1", surface_m2 = 50000,
                    geometry = sf::st_sfc(sf::st_polygon(list(rbind(c(100, 100), c(200, 100), c(200, 200),
                                                                     c(100, 200), c(100, 100)))), crs = 2154))
  r2 <- suppressWarnings(inventaire_depuis_projet(list(placettes = pl, arbres = ar, ugf = zone), ugf))
  expect_true(all(r2$ecartes$motif[r2$ecartes$type == "placette"] == "hors_ugf"))
})

test_that("defaut 9 : vocation reprise de ugs.json (liste ou fichier) ; absente sinon", {
  pr <- list(placettes = data.frame(plot_id = "P1", id_ugf = "U1", date_visite = "2024-05-10",
                                    surface_placette_m2 = 500),
             arbres = data.frame(plot_id = "P1", tree_id = "1", espece = "QUPE", dbh_cm = 30,
                                 volume_m3 = 0.9),
             ugs = data.frame(ug_id = "U1", vocation = "production"))
  r <- inventaire_depuis_projet(pr, data.frame(id_ugf = "U1", surface_ugf_ha = 5))
  expect_identical(unique(r$t1$vocation), "production")
  pr$ugs <- NULL
  r0 <- inventaire_depuis_projet(pr, data.frame(id_ugf = "U1", surface_ugf_ha = 5))
  expect_false("vocation" %in% names(r0$t1))
  # fichier : ugs.json a cote du GeoPackage
  skip_if_not_installed("sf")
  dir <- withr::local_tempdir()
  gpkg <- file.path(dir, "field_data.gpkg")
  pl <- sf::st_sf(pr$placettes, geometry = sf::st_sfc(sf::st_point(c(1, 1)), crs = 2154))
  sf::st_write(pl, gpkg, layer = "placettes", quiet = TRUE)
  sf::st_write(sf::st_sf(pr$arbres, geometry = sf::st_sfc(sf::st_point(c(1, 1)), crs = 2154)),
               gpkg, layer = "arbres", quiet = TRUE)
  # enveloppe reelle de nemetonshiny (R/domain_ug.R, .ug_schema_ecrire) : schema_ug 2, colonnes
  writeLines('{"schema_ug": 2, "ugs": {"ug_id": ["U1"], "label": ["A"], "vocation": ["production"]}}',
             file.path(dir, "ugs.json"))
  rf <- inventaire_depuis_projet(gpkg, data.frame(id_ugf = "U1", surface_ugf_ha = 5))
  expect_identical(unique(rf$t1$vocation), "production")
  # enveloppe a liste de lignes, et forme plate (sans vocation : colonne absente)
  writeLines('{"schema_ug": 2, "ugs": [{"ug_id": "U1", "vocation": "production"}]}', file.path(dir, "ugs.json"))
  expect_identical(unique(inventaire_depuis_projet(gpkg, data.frame(id_ugf = "U1", surface_ugf_ha = 5))$t1$vocation),
                   "production")
  writeLines('{"ug_id": ["U1"], "label": ["A"]}', file.path(dir, "ugs.json"))
  expect_false("vocation" %in% names(inventaire_depuis_projet(gpkg, data.frame(id_ugf = "U1", surface_ugf_ha = 5))$t1))
  writeLines('{"schema_ug": 2, "ugs": {"ug_id": ["U1"], "vocation": ["production"]}}', file.path(dir, "ugs.json"))
  rf <- inventaire_depuis_projet(gpkg, data.frame(id_ugf = "U1", surface_ugf_ha = 5))
  # le taux du bilan n'est plus NA
  b <- suppressWarnings(bilan_valeur_risque(inventaire_t1 = rf$t1, prix = vr_prix(),
                                            deflateur = vr_deflateur_plat(),
                                            date_calcul = as.Date("2025-06-01")))
  expect_false(anyNA(b$taux$valeur))
})

test_that("defaut 4 : id_ugf du paquet inconnu de l'inventaire -> non reparti, avertissement, statut complet", {
  pk <- vr_paquet(list(vr_recette("autres_produits", "2022-06-01", 100, ug = "U1"),
                       vr_recette("autres_produits", "2022-06-01", 250, ug = "U2")))
  w <- list()
  r <- withCallingHandlers(vr_calcul(pk, t0 = t0_u1(), t1 = t1_u1(), avertir = TRUE),
                           warning = function(x) { w[[length(w) + 1L]] <<- x; invokeRestart("muffleWarning") })
  cl <- vapply(w, function(x) class(x)[1], "")
  expect_true("nemeton_vr_ugf_flux_inconnue" %in% cl)
  msg <- conditionMessage(w[[which(cl == "nemeton_vr_ugf_flux_inconnue")]])
  expect_match(msg, "U2", fixed = TRUE)
  expect_equal(r$flux_non_repartis_eur, 250, tolerance = 1e-9)
  expect_equal(sum(r$par_ugf$flux_eur), 100, tolerance = 1e-9)
  expect_equal(r$bilan$recettes_gestion_eur, 350, tolerance = 1e-9)
  expect_equal(r$statut, "complet")
})

test_that("defaut 5 : par_ugf + non repartis = bilan sans aide, subventions et investissements a part", {
  pk <- vr_paquet(list(vr_recette("bois_sur_pied", "2022-06-01", 1000, ug = "U1"),
                       vr_depense("impots_fonciers", "2022-06-01", 100, ug = "U1"),
                       vr_recette("subventions", "2022-06-01", 400, ug = "U1"),
                       vr_depense("reboisement", "2022-06-01", 300, ug = "U1"),
                       vr_recette("autres_produits", "2022-06-01", 50)))
  r <- vr_calcul(pk)
  pu <- r$par_ugf
  expect_equal(pu$flux_gestion_sans_aide_eur[pu$id_ugf == "U1"], 900, tolerance = 1e-9)
  expect_equal(pu$flux_subventions_eur[pu$id_ugf == "U1"], 400, tolerance = 1e-9)
  expect_equal(pu$flux_investissements_eur[pu$id_ugf == "U1"], -300, tolerance = 1e-9)
  expect_equal(pu$flux_eur, pu$flux_gestion_sans_aide_eur + pu$flux_subventions_eur +
                 pu$flux_investissements_eur, tolerance = 1e-9)
  expect_equal(sum(pu$flux_gestion_sans_aide_eur) + r$flux_non_repartis_sans_aide_eur,
               r$bilan$solde_gestion_sans_aide_eur, tolerance = 1e-9)
})

test_that("defaut 9 : un flux hors periode avertit (nombre et montant) meme si d'autres sont dans la periode", {
  pk <- vr_paquet(list(vr_recette("bois_sur_pied", "2022-06-01", 1000, ug = "U1"),
                       vr_recette("autres_produits", "2018-03-01", 70, ug = "U1"),
                       vr_depense("impots_fonciers", "2019-03-01", 20, ug = "U1")))
  w <- list()
  withCallingHandlers(vr_calcul(pk, avertir = TRUE),
                      warning = function(x) { w[[length(w) + 1L]] <<- x; invokeRestart("muffleWarning") })
  cl <- vapply(w, function(x) class(x)[1], "")
  expect_true("nemeton_vr_flux_hors_periode_partiel" %in% cl)
  msg <- conditionMessage(w[[which(cl == "nemeton_vr_flux_hors_periode_partiel")]])
  expect_match(msg, "^2 flux")
  expect_match(msg, "50.00", fixed = TRUE)
  expect_false("nemeton_vr_flux_hors_periode" %in% cl)
})

test_that("defaut 8 : essence a un seul prix (saisi sans classe), pas d'avertissement de prix moyen", {
  inv <- vr_inv_plein(VR_T1, vol = c(U1 = 100), surf = c(U1 = 10), diametre = 32)
  expect_no_warning(
    bilan_valeur_risque(inventaire_t1 = inv, prix = vr_prix(80), deflateur = vr_deflateur_plat(),
                        date_calcul = as.Date("2025-06-01")),
    class = "nemeton_vr_prix_moyen_toutes_classes")
})

test_that("exemple de l'aide : essence QUPE resolue, aucun arbre ecarte", {
  projet <- list(
    placettes = data.frame(plot_id = c("P1", "P2"), id_ugf = "U1",
                           date_visite = "2024-05-10", surface_placette_m2 = 706.9),
    arbres = data.frame(plot_id = "P1", tree_id = "1", espece = "QUPE", dbh_cm = 32, volume_m3 = 0.9))
  expect_no_warning(inventaire_depuis_projet(projet, ugf = data.frame(id_ugf = "U1", surface_ugf_ha = 5)),
                    class = "nemeton_vr_essence_sans_correspondance")
})

test_that("placettes sf sans ug_id ni couche ugf, une seule UGF : rattachees, avec avertissement classe et nombre", {
  skip_if_not_installed("sf")
  pl <- sf::st_as_sf(data.frame(plot_id = c("P1", "P2"), date_visite = "2024-05-10",
                                surface_placette_m2 = 500, x = c(1, 2), y = c(1, 2)),
                     coords = c("x", "y"), crs = 2154)
  ar <- data.frame(plot_id = c("P1", "P2"), tree_id = c("1", "2"), espece = "QUPE", dbh_cm = 30, volume_m3 = 0.9)
  w <- list()
  r <- withCallingHandlers(
    inventaire_depuis_projet(list(placettes = pl, arbres = ar), data.frame(id_ugf = "U1", surface_ugf_ha = 5)),
    warning = function(x) { w[[length(w) + 1L]] <<- x; invokeRestart("muffleWarning") })
  cl <- vapply(w, function(x) class(x)[1], "")
  expect_true("nemeton_vr_placettes_ugf_unique" %in% cl)
  expect_match(conditionMessage(w[[which(cl == "nemeton_vr_placettes_ugf_unique")]]), "^2 plot")
  expect_equal(nrow(r$ecartes), 0L)
  expect_identical(unique(r$t1$id_ugf), "U1")
})
