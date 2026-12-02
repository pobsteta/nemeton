# Inventaire video, schema 1.8.0 (mission 139, brief Groma du 2026-12-01) :
# placettes de calibration du LiDAR, origine des tiges, perches.

iv18_fixture <- function(...) {
  normalizePath(testthat::test_path("fixtures", "inventaire_video", ...), mustWork = TRUE)
}

# Chemin resolu a la lecture du fichier (les tests changent de dossier).
IV18_EXEMPLE <- iv18_fixture("inventaire_video.gpkg")

# GeoPackage 1.8.0 construit a partir de l'exemple 1.7.0 : les couches
# placettes et arbres sont reecrites avec les colonnes du schema 1.8.0.
iv18_construire <- function(chemin, modif_placettes = identity, modif_arbres = identity) {
  file.copy(IV18_EXEMPLE, chemin, overwrite = TRUE)
  g <- import_qgis_gpkg(chemin)
  p <- modif_placettes(g$placettes)
  a <- modif_arbres(g$arbres)
  sf::st_write(p, chemin, layer = "placettes", quiet = TRUE, delete_layer = TRUE)
  sf::st_write(a, chemin, layer = "arbres", quiet = TRUE, delete_layer = TRUE)
  invisible(chemin)
}

iv18_placettes <- function(p) {
  p$objet <- "calibration_lidar"
  p$couvert_strate_1 <- 4L
  p$couvert_strate_2 <- NA_integer_
  p$cloturee_le <- NA_character_
  p$coupe_recente <- NA_character_
  p
}

test_that("le schema recopie est 1.8.0 et porte les trois colonnes de arbres et les douze de placettes", {
  s <- schema_inventaire_video()
  expect_equal(attr(s, "version"), "1.8.0")
  na <- vapply(s$arbres, `[[`, character(1), "name")
  expect_true(all(c("origine", "cepee_id", "sous_placette") %in% na))
  np <- vapply(s$placettes, `[[`, character(1), "name")
  nouveaux <- c("objet", paste0("couvert_strate_", 1:4), "h_pot_m", "strate_bornes_m",
                "perches_relevees", "rayon_perches_m", "seuil_perches_cm",
                "coupe_recente", "cloturee_le")
  expect_true(all(nouveaux %in% np))
  expect_equal(attr(s, "domaines")$objet_placette, c("inventaire", "calibration_lidar"))
})

test_that("un GeoPackage 1.7.0 se lit : origine inconnue, objet inventaire, rien d'exclu", {
  r <- suppressWarnings(importer_inventaire_video(IV18_EXEMPLE))
  expect_true(all(r$arbres$origine == "inconnue"))
  expect_true(all(r$placettes$objet == "inventaire"))
  expect_true(all(r$placettes$coupe_recente == "inconnu"))
  expect_equal(nrow(r$perches), 0L)
  expect_equal(nrow(r$calibration_exclues), 0L)
  expect_false(any(c("calibration_non_close", "calibration_coupe_recente") %in% r$alertes$motif))
})

test_that("placette de calibration non close ou coupee : exclue et signalee, close et intacte : gardee", {
  skip_if_not_installed("RSQLite")
  withr::with_tempdir({
    iv18_construire("g18.gpkg", modif_placettes = function(p) {
      p <- iv18_placettes(p)
      p$cloturee_le[p$plot_id == "P001"] <- "2026-12-02T09:00:00Z"
      p$coupe_recente[p$plot_id == "P001"] <- "oui"   # close mais coupee
      p                                                # P002 : non close
    })
    r <- suppressWarnings(importer_inventaire_video("g18.gpkg"))
    ex <- r$calibration_exclues
    expect_equal(ex$motif[ex$plot_id == "P001"], "calibration_coupe_recente")
    expect_equal(ex$motif[ex$plot_id == "P002"], "calibration_non_close")
    expect_setequal(r$alertes$plot_id[r$alertes$motif == "calibration_non_close"], "P002")
    expect_setequal(r$alertes$plot_id[r$alertes$motif == "calibration_coupe_recente"], "P001")
    # les colonnes 1.8.0 sont lues telles quelles
    expect_true(all(r$placettes$objet == "calibration_lidar"))
    expect_equal(r$placettes$couvert_strate_1[1], 4L)
  })
  withr::with_tempdir({
    iv18_construire("g18.gpkg", modif_placettes = function(p) {
      p <- iv18_placettes(p)
      p$cloturee_le <- "2026-12-02T09:00:00Z"
      p$coupe_recente <- c("non", NA)[seq_len(nrow(p))]
      p
    })
    r <- suppressWarnings(importer_inventaire_video("g18.gpkg"))
    expect_equal(nrow(r$calibration_exclues), 0L)
    expect_true(all(r$placettes$coupe_recente %in% c("non", "inconnu")))
  })
  # une placette d'inventaire non close n'est jamais exclue
  withr::with_tempdir({
    iv18_construire("g18.gpkg", modif_placettes = function(p) {
      p$objet <- "inventaire"; p$cloturee_le <- NA_character_; p$coupe_recente <- "oui"; p
    })
    r <- suppressWarnings(importer_inventaire_video("g18.gpkg"))
    expect_equal(nrow(r$calibration_exclues), 0L)
  })
})

test_that("origine vide = inconnue, perches separees des arbres et des agregats", {
  skip_if_not_installed("RSQLite")
  withr::with_tempdir({
    iv18_construire("g18.gpkg", modif_arbres = function(a) {
      i <- which(a$plot_id == "P001" & (is.na(a$etat_detection) | a$etat_detection != "faux_positif"))
      a$origine <- NA_character_
      a$cepee_id <- NA_character_
      a$sous_placette <- NA_character_
      a$origine[i[1]] <- "rejet"
      a$cepee_id[i[1]] <- "C1"
      a$sous_placette[i[2:3]] <- "perches"
      a$dbh_cm[i[2:3]] <- 4
      a
    })
    ref <- suppressWarnings(importer_inventaire_video(IV18_EXEMPLE))
    r <- suppressWarnings(importer_inventaire_video("g18.gpkg"))
    expect_equal(nrow(r$perches), 2L)
    expect_true(all(r$perches$sous_placette == "perches"))
    expect_false(any(r$arbres$sous_placette %in% "perches"))
    expect_equal(nrow(r$arbres), nrow(ref$arbres) - 2L)
    expect_equal(sum(r$arbres$origine == "rejet"), 1L)
    expect_equal(r$arbres$cepee_id[r$arbres$origine == "rejet"], "C1")
    expect_equal(sum(r$arbres$origine == "inconnue"), nrow(r$arbres) - 1L)
    # les agregats ne comptent pas les perches
    agg <- r$agregats
    expect_equal(agg$field_n_trees[agg$plot_id == "P001"],
                 sum(r$arbres$plot_id == "P001"))
  })
})

test_that("creer_projet_inventaire_video pose objet et h_pot_m quand on les donne, rien sinon", {
  skip_if_not_installed("RSQLite")
  skip_if_terra_write_broken()
  pl <- sf::st_sf(plot_id = c("P1", "P2"), wgt = c(10, 10), stratum = "s1",
                  geometry = sf::st_sfc(sf::st_point(c(925000, 6700000)),
                                        sf::st_point(c(925200, 6700000)), crs = 2154))
  lire <- function(qgz) {
    utils::unzip(qgz, exdir = "x")
    sf::st_read(file.path("x", "inventaire_video.gpkg"), layer = "placettes", quiet = TRUE)
  }
  withr::with_tempdir({
    # sans les arguments : comportement d'avant (colonnes vides, defaut du domaine)
    p0 <- lire(suppressWarnings(creer_projet_inventaire_video(
      pl, avec_lidar = FALSE, output_dir = "s0")))
    expect_true(all(is.na(p0$h_pot_m)))
    expect_true(all(p0$objet %in% c("inventaire", NA)))
  })
  withr::with_tempdir({
    p1 <- lire(suppressWarnings(creer_projet_inventaire_video(
      pl, avec_lidar = FALSE, output_dir = "s1", objet = "calibration_lidar",
      h_pot_m = c(P2 = 18.5))))
    expect_true(all(p1$objet == "calibration_lidar"))
    expect_true(is.na(p1$h_pot_m[p1$plot_id == "P1"]))
    expect_equal(p1$h_pot_m[p1$plot_id == "P2"], 18.5)
  })
  # domaine strict
  withr::with_tempdir({
    expect_error(creer_projet_inventaire_video(pl, avec_lidar = FALSE, output_dir = "s2",
                                               objet = "autre"), "objet")
    expect_error(creer_projet_inventaire_video(pl, avec_lidar = FALSE, output_dir = "s2",
                                               h_pot_m = 120), "h_pot_m")
    expect_false(dir.exists("s2"))
  })
})

test_that("l'index B-tree des sommets de houppiers est pose avec le schema 1.8.0", {
  skip_if_not_installed("RSQLite")
  withr::with_tempdir({
    gpkg <- "i.gpkg"
    sf::st_write(sf::st_sf(plot_id = "a", x_sommet = 1, y_sommet = 2,
                           geometry = sf::st_sfc(sf::st_polygon(list(rbind(
                             c(0, 0), c(1, 0), c(1, 1), c(0, 0)))), crs = 2154)),
                 gpkg, layer = "houppiers", quiet = TRUE)
    nemeton:::.iv_poser_index_btree(gpkg)
    con <- DBI::dbConnect(RSQLite::SQLite(), gpkg)
    on.exit(DBI::dbDisconnect(con))
    idx <- DBI::dbGetQuery(con, "PRAGMA index_info('idx_houppiers_x_sommet_y_sommet')")
    expect_equal(idx$name, c("x_sommet", "y_sommet"))
  })
})

test_that("renvoyer_inventaire_video rend aussi les perches des placettes renvoyees", {
  skip_if_not_installed("RSQLite")
  withr::with_tempdir({
    res <- suppressWarnings(importer_inventaire_video(
      IV18_EXEMPLE, resultats = file.path(dirname(IV18_EXEMPLE), "P001_definitif.gpkg")))
    etat <- res$arbres$etat_detection
    cible <- !is.na(etat) & etat %in% c("a_completer", "a_verifier")
    skip_if(!any(cible), "fixture sans arbre a reprendre")
    pid <- res$arbres$plot_id[which(cible)[1]]
    p <- res$arbres[which(res$arbres$plot_id == pid)[1:2], ]
    p$uuid <- c("perche-1", "perche-2")
    p$sous_placette <- "perches"
    res$perches <- p
    qgz <- suppressMessages(renvoyer_inventaire_video(res, output_dir = "retour"))
    utils::unzip(qgz, exdir = "x")
    a <- sf::st_read(file.path("x", "inventaire_video.gpkg"), layer = "arbres", quiet = TRUE)
    expect_true(all(c("perche-1", "perche-2") %in% a$uuid))
    expect_equal(sum(a$sous_placette %in% "perches"), 2L)
  })
})
