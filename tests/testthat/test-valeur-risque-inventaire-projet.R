# Mission 191 (spec 076 par. 7) : inventaire de placettes d'un projet -> tableau d'inventaire.
# Couches fictives, jamais un projet reel.

ugf1 <- data.frame(id_ugf = "U1", surface_ugf_ha = 10)

placettes <- function(n = 2, date = "2024-05-10", ...) {
  data.frame(plot_id = paste0("P", seq_len(n)), id_ugf = "U1", date_visite = date,
             surface_placette_m2 = 500, ..., stringsAsFactors = FALSE)
}
arbres <- function(plot = "P1", d = c(22, 23, 31), esp = c("QUPE", "QUPE", "FASY"), ...) {
  data.frame(plot_id = plot, tree_id = paste0(plot, "-", seq_along(d)), espece = esp,
             dbh_cm = d, volume_m3 = d / 100, statut = "vivant", ..., stringsAsFactors = FALSE)
}

test_that("echantillon : une ligne par placette, essence et classe de 5 cm", {
  r <- inventaire_depuis_projet(list(placettes = placettes(), arbres = arbres()), ugf1)
  expect_null(r$t0)
  t1 <- r$t1
  expect_equal(nrow(t1), 2L)
  expect_setequal(names(t1), c("id_ugf", "surface_ugf_ha", "date_inventaire", "mode_inventaire",
                               "essence", "diametre_cm", "classe_diametre_cm", "volume_m3",
                               "nb_tiges", "id_placette", "surface_placette_m2", "poids",
                               "strate", "qualite", "dg_mesure_cm"))
  chse <- t1[t1$essence == "QUPE", ]
  expect_equal(chse$classe_diametre_cm, 20)             # 22 et 23 -> classe 20
  expect_equal(chse$nb_tiges, 2L)
  expect_equal(chse$volume_m3, 0.45)
  expect_equal(t1$classe_diametre_cm[t1$essence == "FASY"], 30)
  expect_equal(unique(t1$mode_inventaire), "echantillon")
  expect_equal(unique(t1$poids), 5)                     # 10 ha / 2 placettes
  expect_equal(unique(t1$surface_placette_m2), 500)
  expect_equal(r$dates$t1, as.Date("2024-05-10"))
})

test_that("classe : borne inferieure incluse", {
  r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = arbres(d = c(25, 29.9), esp = c("QUPE", "QUPE"))), ugf1)
  expect_equal(r$t1$classe_diametre_cm, 25)
  expect_equal(r$t1$nb_tiges, 2L)
})

test_that("plein : une ligne par tige, nb_tiges = 1", {
  r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = arbres()), ugf1, mode = "plein")
  expect_equal(nrow(r$t1), 3L)
  expect_equal(unique(r$t1$nb_tiges), 1L)
  expect_equal(sort(r$t1$diametre_cm), c(22, 23, 31))
  expect_true(all(is.na(r$t1$poids)))
})

test_that("poids et strate de la placette l'emportent sur le poids par defaut", {
  p <- placettes(2, poids = c(7, 3), strate = c("A", "B"))
  r <- inventaire_depuis_projet(list(placettes = p, arbres = rbind(arbres("P1"), arbres("P2"))), ugf1)
  expect_equal(sort(unique(r$t1$poids)), c(3, 7))
  expect_setequal(r$t1$strate, c("A", "B"))
})

test_that("surface depuis le rayon (inventaire video), sans rien inventer sinon", {
  p <- data.frame(plot_id = "P1", ug_id = "U1", date_visite = "2024-05-10", rayon_m = 15)
  r <- inventaire_depuis_projet(list(placettes = p, arbres = arbres()), ugf1)
  expect_equal(unique(r$t1$surface_placette_m2), pi * 15^2)
})

test_that("placette sans surface : ecartee avec avertissement ; argument de repli", {
  p <- placettes(2)
  p$surface_placette_m2[2] <- NA
  a <- rbind(arbres("P1"), arbres("P2"))
  expect_warning(r <- inventaire_depuis_projet(list(placettes = p, arbres = a), ugf1),
                 class = "nemeton_vr_placette_sans_surface")
  expect_setequal(r$t1$id_placette, "P1")
  expect_equal(r$ecartes$motif, "sans_surface")
  r2 <- inventaire_depuis_projet(list(placettes = p, arbres = a), ugf1, surface_placette_m2 = 400)
  expect_setequal(r2$t1$id_placette, c("P1", "P2"))
  expect_equal(unique(r2$t1$surface_placette_m2[r2$t1$id_placette == "P2"]), 400)
})

test_that("arbre sans essence ou sans diametre : ecarte et liste", {
  a <- arbres(d = c(22, NA, 31), esp = c("QUPE", "QUPE", NA))
  expect_warning(r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1),
                 class = "nemeton_vr_arbre_ecarte")
  expect_equal(nrow(r$t1), 1L)
  expect_setequal(r$ecartes$motif, c("sans_diametre", "sans_essence"))
})

test_that("arbres morts ignores", {
  a <- arbres()
  a$statut[1] <- "mort"
  r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1)
  expect_equal(sum(r$t1$nb_tiges), 2L)
})

test_that("volume : colonne, sinon tarif de l'appelant, sinon erreur (aucun tarif inventé)", {
  a <- arbres()
  a$volume_m3 <- NULL
  expect_error(inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1),
               class = "nemeton_vr_tarif_manquant")
  r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1,
                                tarif = function(essence, diametre_cm, h_m) diametre_cm / 10,
                                mode = "plein")
  expect_equal(sort(r$t1$volume_m3), c(2.2, 2.3, 3.1))
})

test_that("surface d'UGF absente ou nulle : erreur ; UGF inconnue : placette ecartee", {
  proj <- list(placettes = placettes(1), arbres = arbres())
  expect_error(inventaire_depuis_projet(proj, data.frame(id_ugf = "U1", surface_ugf_ha = 0)),
               class = "nemeton_vr_surface_ugf_manquante")
  expect_error(inventaire_depuis_projet(proj, data.frame(id_ugf = "U1")),
               class = "nemeton_vr_surface_ugf_manquante")
  p <- placettes(1)
  p$id_ugf <- "U9"
  classes <- character(0)
  withCallingHandlers(
    inventaire_depuis_projet(list(placettes = p, arbres = arbres()),
                             rbind(ugf1, data.frame(id_ugf = "U2", surface_ugf_ha = 3))),
    warning = function(w) {
      classes <<- c(classes, class(w))
      invokeRestart("muffleWarning")
    })
  expect_true(all(c("nemeton_vr_placette_sans_ugf", "nemeton_vr_inventaire_vide") %in% classes))
})

test_that("projet sans inventaire : resultat vide et avertissement declare", {
  expect_warning(r <- inventaire_depuis_projet(list(placettes = placettes(0), arbres = arbres()), ugf1),
                 class = "nemeton_vr_inventaire_vide")
  expect_equal(nrow(r$t1), 0L)
  expect_true(all(c("id_ugf", "volume_m3") %in% names(r$t1)))
  expect_warning(inventaire_depuis_projet(list(), ugf1), class = "nemeton_vr_inventaire_vide")
})

test_that("deux dates : t0 et t1 par date_visite, arbres rattaches par leur date", {
  p <- rbind(placettes(2, "2020-06-01"), placettes(2, "2024-05-10"))
  a <- rbind(arbres("P1", c(30, 30), c("QUPE", "QUPE"), date_visite = "2020-06-01"),
             arbres("P1", c(40, 40), c("QUPE", "QUPE"), date_visite = "2024-05-10"))
  r <- inventaire_depuis_projet(list(placettes = p, arbres = a), ugf1)
  expect_equal(r$dates, list(t0 = as.Date("2020-06-01"), t1 = as.Date("2024-05-10")))
  expect_equal(r$t0$classe_diametre_cm, 30)
  expect_equal(r$t1$classe_diametre_cm, 40)
  expect_equal(nrow(r$campagnes), 2L)
})

test_that("deux dates sans date sur les arbres : erreur d'ambiguite", {
  p <- rbind(placettes(1, "2020-06-01"), placettes(1, "2024-05-10"))
  expect_error(inventaire_depuis_projet(list(placettes = p, arbres = arbres()), ugf1),
               class = "nemeton_vr_inventaire_ambigu")
})

test_that("une campagne etalee sur plusieurs jours est un seul inventaire, daté du dernier jour", {
  p <- placettes(2)
  p$date_visite <- c("2024-05-10", "2024-05-14")
  r <- inventaire_depuis_projet(list(placettes = p, arbres = rbind(arbres("P1"), arbres("P2"))), ugf1)
  expect_null(r$t0)
  expect_equal(unique(r$t1$date_inventaire), as.Date("2024-05-14"))
})

test_that("placette sans date : ecartee", {
  p <- placettes(2)
  p$date_visite[2] <- NA
  r <- inventaire_depuis_projet(list(placettes = p, arbres = rbind(arbres("P1"), arbres("P2"))), ugf1)
  expect_setequal(r$t1$id_placette, "P1")
  expect_equal(r$ecartes$motif, "sans_date")
})

test_that("GeoPackage d'inventaire video fusionne : couches principales seules, deux sources", {
  skip_if_not_installed("sf")
  withr::with_tempdir({
    pts <- function(df) sf::st_as_sf(df, coords = c("x", "y"), crs = 2154)
    p <- placettes(2)
    p$source <- c("inventaire_terrain", "inventaire_video")
    p$x <- 1:2; p$y <- 1:2
    a <- rbind(arbres("P1"), arbres("P2"))
    a$source <- rep(c("inventaire_terrain", "inventaire_video"), each = 3)
    a$x <- 1; a$y <- 1
    alt <- pts(transform(placettes(1), x = 0, y = 0))
    sf::st_write(pts(p), "projet.gpkg", layer = "placettes", quiet = TRUE)
    sf::st_write(pts(a), "projet.gpkg", layer = "arbres", quiet = TRUE)
    sf::st_write(alt, "projet.gpkg", layer = "placettes_alternatives", quiet = TRUE)
    r <- inventaire_depuis_projet("projet.gpkg", ugf1)
    expect_setequal(r$t1$id_placette, c("P1", "P2"))
    expect_equal(sum(r$t1$nb_tiges), 6L)
    expect_error(inventaire_depuis_projet("absent.gpkg", ugf1),
                 class = "nemeton_vr_inventaire_projet_introuvable")
  })
})

test_that("essences : code a quatre lettres, code espar, nom latin et surcharge", {
  a <- arbres(d = c(22, 23, 31, 40), esp = c("QUPE", "03", "Fagus sylvatica", "MON1"))
  expect_warning(
    r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1,
                                  mode = "plein"),
    class = "nemeton_vr_essence_sans_correspondance")
  expect_equal(sort(r$t1$essence, na.last = TRUE), c("FASY", "QUPE", "QUPE", NA))
  r2 <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1,
                                 mode = "plein", essences = c(MON1 = "ABAL"))
  expect_true("ABAL" %in% r2$t1$essence)
})

test_that("essence sans correspondance : NA et avertissement, la ligne reste", {
  a <- arbres(d = c(22, 31), esp = c("essence_chenaie", "essence_hetraie"))
  expect_warning(r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1),
                 class = "nemeton_vr_essence_sans_correspondance")
  expect_true(all(is.na(r$t1$essence)))
  expect_equal(nrow(r$t1), 2L)
})

test_that("tarif_schaeffer_ifn : volume Schaeffer de l'IFN, NA sans tarif de reference", {
  f <- tarif_schaeffer_ifn(ser = "C20")
  ref <- ifn_tarif_schaeffer_reference("QUPE", ser = "C20")
  ref <- ref[ref$type == ref$type_conseille, ][1, ]
  attendu <- volume_tarif_schaeffer(ref$numero, 40, ref$type)
  expect_equal(f("QUPE", 40, NA), attendu)
  expect_gt(attendu, 0)
  expect_equal(tarif_schaeffer_ifn(ser = "C20", type = "SCHL")("QUPE", 40, NA),
               volume_tarif_schaeffer(ifn_tarif_schaeffer_reference("QUPE", ser = "C20",
                                                                     type = "SCHL")$numero, 40, "SCHL"))
  expect_warning(v <- f(c("QUPE", "ZZZZ"), c(40, 40), NA),
                 class = "nemeton_vr_tarif_sans_essence")
  expect_true(is.na(v[2]) && !is.na(v[1]))
})

test_that("tarif Schaeffer branche sur l'inventaire ; la colonne volume_m3 l'emporte", {
  a <- arbres()
  a$volume_m3 <- NULL
  r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1, mode = "plein",
                                tarif = tarif_schaeffer_ifn(ser = "C20"))
  expect_false(anyNA(r$t1$volume_m3))
  expect_true(all(r$t1$volume_m3 > 0))
  # Avec la colonne, le tarif n'est pas appele.
  r2 <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = arbres()), ugf1,
                                 mode = "plein", tarif = function(...) stop("ne doit pas etre appele"))
  expect_equal(sort(r2$t1$volume_m3), c(0.22, 0.23, 0.31))
})

test_that("essence sans tarif : volume NA conserve avec avertissement", {
  a <- arbres(d = c(22, 31), esp = c("QUPE", "MON1"))
  a$volume_m3 <- NULL
  expect_warning(
    r <- suppressWarnings(inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1,
                                                   mode = "plein",
                                                   tarif = tarif_schaeffer_ifn(ser = "C20"))),
    NA)
  expect_true(is.na(r$t1$volume_m3[2]))
})

# ---- valider_inventaire_vr ------------------------------------------------

inv_plein <- function(...) {
  d <- data.frame(id_ugf = "U1", surface_ugf_ha = 5, date_inventaire = "2024-05-10",
                  mode_inventaire = "plein", essence = "QUPE", diametre_cm = 32,
                  volume_m3 = 0.9, nb_tiges = 1, stringsAsFactors = FALSE)
  modifyList(d, list(...))
}
inv_ech <- function(...) {
  d <- data.frame(id_ugf = "U1", surface_ugf_ha = 5, date_inventaire = "2024-05-10",
                  mode_inventaire = "echantillon", essence = "QUPE", classe_diametre_cm = 30,
                  volume_m3 = 0.9, nb_tiges = 2, id_placette = "P1", surface_placette_m2 = 500,
                  poids = 5, stringsAsFactors = FALSE)
  modifyList(d, list(...))
}

test_that("valider_inventaire_vr : tableaux valides, normalises", {
  v <- valider_inventaire_vr(inv_plein())
  expect_s3_class(v$date_inventaire, "Date")
  expect_identical(v$nb_tiges, 1L)
  expect_true(all(c("strate", "qualite", "poids") %in% names(v)))
  expect_equal(nrow(valider_inventaire_vr(inv_ech())), 1L)
  expect_equal(nrow(valider_inventaire_vr(inv_plein()[0, ])), 0L)
  # Passe aussi la sortie de inventaire_depuis_projet().
  r <- inventaire_depuis_projet(list(placettes = placettes(), arbres = arbres()), ugf1)
  expect_equal(valider_inventaire_vr(r$t1), r$t1[, setdiff(names(r$t1), "dg_mesure_cm")])  # mission 304 : Dg hors contrat du par. 7
})

test_that("valider_inventaire_vr : erreurs declarees", {
  err <- function(x, cl) expect_error(valider_inventaire_vr(x), class = cl)
  err(1, "nemeton_vr_inventaire_type")
  err(inv_plein()[, -1], "nemeton_vr_inventaire_colonne")
  err(inv_plein()[, setdiff(names(inv_plein()), "diametre_cm")], "nemeton_vr_inventaire_colonne")
  err(inv_plein(volume_m3 = "abc"), "nemeton_vr_inventaire_type")
  err(inv_plein(mode_inventaire = "autre"), "nemeton_vr_inventaire_mode")
  deux_modes <- rbind(inv_plein(), inv_plein())
  deux_modes$mode_inventaire[2] <- "echantillon"
  err(deux_modes, "nemeton_vr_inventaire_mode")
  err(inv_plein(surface_ugf_ha = 0), "nemeton_vr_inventaire_surface")
  err(inv_ech(surface_placette_m2 = 0), "nemeton_vr_inventaire_surface")
  err(inv_ech(poids = -1), "nemeton_vr_inventaire_surface")
  err(inv_plein(date_inventaire = "10/05/2024"), "nemeton_vr_inventaire_date")
  err(rbind(inv_plein(), inv_plein(date_inventaire = "2023-01-01", id_ugf = "U2")),
      "nemeton_vr_inventaire_date")
  err(inv_plein(volume_m3 = -1), "nemeton_vr_inventaire_volume")
  err(inv_plein(nb_tiges = 2), "nemeton_vr_inventaire_tiges")
  err(inv_ech(nb_tiges = 0), "nemeton_vr_inventaire_tiges")
  # id_placette absent : plus une erreur depuis l'amendement 30 (spec 4.8, colonnes absentes = plan inconnu)
  expect_warning(valider_inventaire_vr(inv_ech(id_placette = NA_character_)), "id_placette",
                 class = "nemeton_vr_plan_inconnu")
  # Plan incomplet : plus une erreur (avertissement, voir ci-dessous).
  expect_warning(v <- valider_inventaire_vr(inv_ech(poids = NA_real_)), class = "nemeton_vr_plan_inconnu")
  expect_true(is.na(v$poids))
})

test_that("valider_inventaire_vr : CSV importe (tout en texte)", {
  d <- inv_ech()
  d[] <- lapply(d, as.character)
  v <- valider_inventaire_vr(d)
  expect_equal(v$poids, 5)
  expect_identical(v$nb_tiges, 2L)
})

# ---- Vrai schema (inventaire_video.schema.json) : mission 191, reprise 2 ----------------

carre <- function(x0, y0, cote = 1000) {
  sf::st_polygon(list(rbind(c(x0, y0), c(x0 + cote, y0), c(x0 + cote, y0 + cote),
                            c(x0, y0 + cote), c(x0, y0))))
}
projet_video <- function(dir) {
  ugf_sf <- sf::st_sf(ug_id = c("U1", "U2"), libelle = c("a", "b"), surface_m2 = c(80000, 120000),
                      geometry = sf::st_sfc(carre(0, 0), carre(2000, 0), crs = 2154))
  dh <- as.POSIXct("2024-05-10 09:00:00", tz = "UTC")
  pl <- sf::st_sf(
    plot_id = c("P1", "P2", "P3", "P4", "P5"),
    date_visite = rep(dh, 5),
    objet = c("inventaire", "inventaire", "inventaire", "calibration_lidar", "inventaire"),
    rayon_m = 15, rayon_perches_m = c(5, 5, NA, 5, 5),
    stratum = c("S1", "S2", "S1", "S1", "S1"), wgt = c(11, 22, 33, 44, 55),
    geometry = sf::st_sfc(sf::st_point(c(500, 500)), sf::st_point(c(2500, 500)),
                          sf::st_point(c(2600, 600)), sf::st_point(c(500, 600)),
                          sf::st_point(c(9000, 9000)), crs = 2154))
  ar <- data.frame(
    plot_id = c("P1", "P1", "P1", "P1", "P2", "P3"),
    tree_id = as.character(1:6),
    espece = "essence_chenaie",
    essence_arbre = c("chene_sessile", "hetre", "chene_sessile", "chene_sessile", "douglas", "hetre"),
    dbh_cm = c(32, 41, 33, 9, 44, 30), volume_m3 = c(1, 1.5, 1.1, 0.05, 2, 1),
    statut = "vivant",
    etat_detection = c("definitif", "a_verifier", "faux_positif", "definitif", "definitif", "definitif"),
    sous_placette = c(NA, NA, NA, "perches", NA, NA), stringsAsFactors = FALSE)
  f <- file.path(dir, "p.gpkg")
  sf::st_write(ugf_sf, f, layer = "ugf", quiet = TRUE)
  sf::st_write(pl, f, layer = "placettes", quiet = TRUE)
  sf::st_write(sf::st_sf(ar, geometry = sf::st_sfc(rep(list(sf::st_point(c(0, 0))), nrow(ar)), crs = 2154)),
               f, layer = "arbres", quiet = TRUE)
  f
}

test_that("vrai schema : essence_arbre, faux positifs, perches, calibration, UGF spatiale, fuseau", {
  skip_if_not_installed("sf")
  withr::with_tempdir({
    f <- projet_video(getwd())
    # P5 est hors UGF, P4 est une calibration, P3 n'a pas de rayon de perches.
    r <- suppressWarnings(inventaire_depuis_projet(f))
    t1 <- r$t1
    expect_setequal(r$ecartes$motif[r$ecartes$type == "placette"], c("calibration_lidar", "hors_ugf"))
    expect_setequal(r$ecartes$id[r$ecartes$motif == "calibration_lidar"], "P4")
    # Essence reelle traduite, jamais la classe de peuplement.
    expect_setequal(t1$essence, c("QUPE", "FASY", "PSME"))
    expect_false(any(grepl("essence_", t1$essence)))
    # Faux positif ecarte, a_verifier garde.
    expect_equal(r$ecartes$id[r$ecartes$motif == "faux_positif"], "3")
    expect_true(any(t1$essence == "FASY" & t1$id_placette == "P1"))
    # Perches rapportees a leur sous-placette (rayon 5 m), pas a la placette (15 m).
    perches <- t1[t1$id_placette == "P1" & t1$classe_diametre_cm == 5, ]
    expect_equal(perches$surface_placette_m2, pi * 5^2)
    expect_equal(t1$surface_placette_m2[t1$id_placette == "P2"], pi * 15^2)
    # UGF par jointure spatiale et surface depuis surface_m2 / 10000.
    expect_equal(unique(t1$surface_ugf_ha[t1$id_ugf == "U1"]), 8)
    expect_equal(unique(t1$surface_ugf_ha[t1$id_ugf == "U2"]), 12)
    expect_equal(unique(t1$id_ugf[t1$id_placette == "P2"]), "U2")
    # wgt ignore : poids egaux dans l'UGF (autopondere) ; stratum -> strate.
    expect_equal(unique(t1$poids[t1$id_ugf == "U2"]), 12 / 2)
    expect_equal(unique(t1$strate[t1$id_placette == "P2"]), "S2")
    expect_equal(r$dates$t1, as.Date("2024-05-10"))
  })
})

test_that("perches sans rayon de sous-placette : ecartees, jamais rapportees a la placette", {
  skip_if_not_installed("sf")
  withr::with_tempdir({
    f <- projet_video(getwd())
    p <- sf::st_read(f, layer = "placettes", quiet = TRUE)
    p$rayon_perches_m <- NA_real_
    sf::st_write(p, f, layer = "placettes", delete_layer = TRUE, quiet = TRUE)
    r <- suppressWarnings(inventaire_depuis_projet(f))
    expect_true("perches_sans_surface" %in% r$ecartes$motif)
    expect_false(any(r$t1$classe_diametre_cm == 5 & r$t1$id_placette == "P1"))
  })
})

test_that("date : un POSIXct est lu dans son fuseau, Europe/Paris sans attribut", {
  tard <- as.POSIXct("2024-05-10 23:30:00", tz = "UTC")
  expect_equal(nemeton:::.vr_inv_date(tard), as.Date("2024-05-10"))
  paris <- as.POSIXct("2024-05-10 23:30:00", tz = "Europe/Paris")
  expect_equal(nemeton:::.vr_inv_date(paris), as.Date("2024-05-10"))
  sans <- tard
  attr(sans, "tzone") <- ""
  expect_equal(nemeton:::.vr_inv_date(sans), as.Date("2024-05-11"))  # 23h30 UTC = 1h30 a Paris
})

test_that("espece (classe de peuplement) sans correspondance : NA et avertissement", {
  a <- arbres(esp = c("essence_chenaie", "essence_hetraie", "essence_chenaie"))
  expect_warning(r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1),
                 class = "nemeton_vr_essence_sans_correspondance")
  expect_true(all(is.na(r$t1$essence)))
})

test_that("a_verifier : arbres comptes, nombre et part du volume rendus", {
  a <- arbres(d = c(22, 31, 40), esp = c("QUPE", "FASY", "QUPE"))
  a$volume_m3 <- c(1, 1, 2)
  a$etat_detection <- c("definitif", "a_verifier", "a_verifier")
  r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = a), ugf1)
  expect_equal(sum(r$t1$nb_tiges), 3L)
  expect_equal(r$a_verifier$t1, list(n_arbres = 2L, volume_m3 = 3, part_volume = 0.75))
  expect_null(r$a_verifier$t0)
  r0 <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = arbres()), ugf1)
  expect_equal(r0$a_verifier$t1$n_arbres, 0L)
})

test_that("plan incomplet : avertissement nemeton_vr_plan_inconnu, jamais une erreur", {
  expect_warning(v <- valider_inventaire_vr(inv_ech(surface_placette_m2 = NA_real_)),
                 "Vc will be NA", class = "nemeton_vr_plan_inconnu")
  expect_equal(nrow(v), 1L)
  sans_poids <- inv_ech()
  sans_poids$poids <- NULL
  expect_warning(valider_inventaire_vr(sans_poids), "equal weights", class = "nemeton_vr_plan_inconnu")
  expect_no_warning(valider_inventaire_vr(inv_ech()))
})

test_that("resultat vide : l'element a_verifier existe", {
  r <- suppressWarnings(inventaire_depuis_projet(list(), ugf1))
  expect_true("a_verifier" %in% names(r))
})

test_that("mission 304 : dg_mesure_cm = diametre quadratique moyen des tiges mesurees", {
  r <- inventaire_depuis_projet(list(placettes = placettes(1),
         arbres = arbres(d = c(26, 28, 29), esp = rep("QUPE", 3))), ugf1)
  t1 <- r$t1
  expect_equal(nrow(t1), 1L)
  expect_equal(t1$classe_diametre_cm, 25)
  expect_equal(t1$nb_tiges, 3L)
  expect_equal(t1$dg_mesure_cm, sqrt((26^2 + 28^2 + 29^2) / 3))
  expect_true(is.na(t1$diametre_cm))                   # inchange en echantillon
  # contre-epreuve chiffree : le Dg n'est pas la moyenne arithmetique ni la borne de classe
  expect_equal(t1$dg_mesure_cm, 27.7, tolerance = 0.01)
  expect_gt(t1$dg_mesure_cm, mean(c(26, 28, 29)))
})

test_that("mission 304 : un Dg par groupe, mode plein = diametre_cm, vide = colonne presente", {
  ar <- arbres(d = c(22, 23, 31), esp = c("QUPE", "QUPE", "FASY"))
  t1 <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = ar), ugf1)$t1
  expect_equal(t1$dg_mesure_cm[t1$essence == "QUPE"], sqrt((22^2 + 23^2) / 2))
  expect_equal(t1$dg_mesure_cm[t1$essence == "FASY"], 31)
  tp <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = ar), ugf1,
                                 mode = "plein")$t1
  expect_equal(tp$dg_mesure_cm, tp$diametre_cm)
  v <- suppressWarnings(inventaire_depuis_projet(list(placettes = placettes(1)), ugf1))$t1
  expect_true("dg_mesure_cm" %in% names(v))
  expect_equal(nrow(v), 0L)
})

test_that("mission 304 : non-regression, les colonnes existantes sont inchangees (valeurs figees)", {
  t1 <- inventaire_depuis_projet(list(placettes = placettes(), arbres = arbres()), ugf1)$t1
  t1 <- t1[order(t1$essence), ]
  expect_equal(t1$volume_m3, c(0.31, 0.45))
  expect_equal(t1$classe_diametre_cm, c(30, 20))
  expect_equal(t1$nb_tiges, c(1L, 2L))
  expect_equal(t1$poids, c(5, 5))
  expect_true(all(is.na(t1$diametre_cm)))
  # le contrat du par. 7 (valider_inventaire_vr) ne bouge pas
  expect_false("dg_mesure_cm" %in% names(valider_inventaire_vr(t1)))
})
