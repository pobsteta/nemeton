# Mission 191 (spec 076 par. 7) : inventaire de placettes d'un projet -> tableau d'inventaire.
# Couches fictives, jamais un projet reel.

ugf1 <- data.frame(id_ugf = "U1", surface_ugf_ha = 10)

placettes <- function(n = 2, date = "2024-05-10", ...) {
  data.frame(plot_id = paste0("P", seq_len(n)), id_ugf = "U1", date_visite = date,
             surface_placette_m2 = 500, ..., stringsAsFactors = FALSE)
}
arbres <- function(plot = "P1", d = c(22, 23, 31), esp = c("CHSE", "CHSE", "HETR"), ...) {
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
                               "strate", "qualite"))
  chse <- t1[t1$essence == "CHSE", ]
  expect_equal(chse$classe_diametre_cm, 20)             # 22 et 23 -> classe 20
  expect_equal(chse$nb_tiges, 2L)
  expect_equal(chse$volume_m3, 0.45)
  expect_equal(t1$classe_diametre_cm[t1$essence == "HETR"], 30)
  expect_equal(unique(t1$mode_inventaire), "echantillon")
  expect_equal(unique(t1$poids), 5)                     # 10 ha / 2 placettes
  expect_equal(unique(t1$surface_placette_m2), 500)
  expect_equal(r$dates$t1, as.Date("2024-05-10"))
})

test_that("classe : borne inferieure incluse", {
  r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = arbres(d = c(25, 29.9), esp = c("CHSE", "CHSE"))), ugf1)
  expect_equal(r$t1$classe_diametre_cm, 25)
  expect_equal(r$t1$nb_tiges, 2L)
})

test_that("plein : une ligne par tige, nb_tiges = 1", {
  r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = arbres()), ugf1, mode = "plein")
  expect_equal(nrow(r$t1), 3L)
  expect_equal(unique(r$t1$nb_tiges), 1L)
  expect_equal(r$t1$diametre_cm, c(22, 23, 31))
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
  a <- arbres(d = c(22, NA, 31), esp = c("CHSE", "CHSE", NA))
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
  expect_equal(r$t1$volume_m3, c(2.2, 2.3, 3.1))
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
  a <- rbind(arbres("P1", c(30, 30), c("CHSE", "CHSE"), date_visite = "2020-06-01"),
             arbres("P1", c(40, 40), c("CHSE", "CHSE"), date_visite = "2024-05-10"))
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

test_that("essences : correspondance des codes", {
  r <- inventaire_depuis_projet(list(placettes = placettes(1), arbres = arbres()), ugf1,
                                essences = c(CHSE = "QUPE"))
  expect_setequal(r$t1$essence, c("QUPE", "HETR"))
})
