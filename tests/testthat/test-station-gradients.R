# Mission 310 : contrat station-gradients-v1 et moyenne par UGF.

sg_contrat <- function() {
  list(
    version_schema = 1L, fichier = "gradients.tif", ser = "C20",
    emprise = list(xmin = 0, ymin = 0, xmax = 40, ymax = 40),
    masque = list(fichier = "forest_mask.gpkg", empreinte = strrep("a", 64)),
    grille = list(crs = "EPSG:2154", resolution_m = 20, nb_colonnes = 2L, nb_lignes = 2L, xmin = 0, ymax = 40),
    producteur = list(nom = "sylvostation", version = "0.1.0", commit = "65b632f"),
    date_calcul = "2026-12-07T10:00:00Z",
    validation = list(statut = "non_valide", accord_cle = list(valeur = 0.432, critere = 0.7), part_extrapolee = 0.296),
    bandes = list(
      list(nom = "hydric", sens = "plus haut = plus sec", unite = "indice", avant_traitement = "oui"),
      list(nom = "bioclim", sens = "plus haut = plus chaud", unite = NULL, avant_traitement = "oui",
           axe = list(vars = list("pe", "t"), center = list(1, 2), scale = list(1, 1),
                      loadings = list(0.7, 0.7), sens = "plus haut = plus chaud", statut = "provisoire"))
    )
  )
}
sg_ecrire <- function(x, dir, nom = "station-gradients.json") {
  f <- file.path(dir, nom)
  writeLines(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null", pretty = TRUE), f)
  f
}
sg_tif <- function(dir, noms = c("hydric", "bioclim")) {
  r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 40, ymin = 0, ymax = 40, crs = "EPSG:2154", nlyrs = length(noms))
  names(r) <- noms
  terra::values(r) <- seq_len(4 * length(noms))
  f <- file.path(dir, "gradients.tif")
  terra::writeRaster(r, f, overwrite = TRUE)
  f
}

test_that("un contrat valide est lu, bandes verifiees dans le GeoTIFF", {
  withr::with_tempdir({
    sg_tif(".")
    f <- sg_ecrire(sg_contrat(), ".")
    ct <- valider_station_gradients(f)
    expect_s3_class(ct, "station_gradients")
    expect_equal(ct$ser, "C20")
  })
})

test_that("un champ manquant est refuse en francais", {
  withr::with_tempdir({
    x <- sg_contrat(); x$ser <- NULL
    f <- sg_ecrire(x, ".")
    expect_error(valider_station_gradients(f, tif = NA), "absente.*ser|ser", class = "nemeton_station_champ")
    expect_error(valider_station_gradients(f, tif = NA), "invalide")
  })
})

test_that("une version inconnue est refusee avec un message clair", {
  withr::with_tempdir({
    x <- sg_contrat(); x$version_schema <- 2L
    f <- sg_ecrire(x, ".")
    expect_error(valider_station_gradients(f, tif = NA), "Version de contrat inconnue", class = "nemeton_station_version")
    x$version_schema <- NULL
    f <- sg_ecrire(x, ".")
    expect_error(valider_station_gradients(f, tif = NA), "version_schema", class = "nemeton_station_champ")
  })
})

test_that("bioclim sans parametres d'axe est refuse", {
  withr::with_tempdir({
    x <- sg_contrat(); x$bandes[[2]]$axe <- NULL
    f <- sg_ecrire(x, ".")
    expect_error(valider_station_gradients(f, tif = NA), "axe")
    x <- sg_contrat(); x$bandes[[2]]$axe$loadings <- NULL
    f <- sg_ecrire(x, ".")
    expect_error(valider_station_gradients(f, tif = NA), "loadings|absente")
  })
})

test_that("une bande declaree absente du GeoTIFF est signalee", {
  withr::with_tempdir({
    sg_tif(".", noms = c("hydric", "trophic"))
    f <- sg_ecrire(sg_contrat(), ".")
    expect_error(valider_station_gradients(f), "absente.*bioclim", class = "nemeton_station_bande")
  })
})

# Raster 4 x 4 de cellules de 10 m, valeurs 1..16 (ligne par ligne depuis le haut)
sg_raster <- function(crs = "EPSG:2154") {
  r <- terra::rast(nrows = 4, ncols = 4, xmin = 0, xmax = 40, ymin = 0, ymax = 40, crs = crs, nlyrs = 2)
  names(r) <- c("hydric", "bioclim")
  terra::values(r) <- cbind(1:16, 101:116)
  r
}
sg_ugf <- function(boites, crs = 2154) {
  sf::st_sf(id = seq_along(boites), geometry = sf::st_sfc(
    lapply(boites, function(b) sf::st_polygon(list(rbind(c(b[1], b[2]), c(b[3], b[2]), c(b[3], b[4]), c(b[1], b[4]), c(b[1], b[2]))))),
    crs = crs))
}

test_that("moyenne : UGF entiere, a cheval (0,6 et 0,4), hors emprise", {
  r <- sg_raster()
  # entiere : 4 cellules du coin haut-gauche (valeurs 1,2,5,6 ; bioclim 101,...)
  # 0,6 : x de 22 a 52 -> 18 m dans l'emprise sur 30 -> 0,6 ; cellules x 20-40, valeurs col 3,4
  # 0,4 : x de 28 a 68 -> 12 m sur 40 -> 0,3 ... on choisit 24 a 64 : 16 m sur 40 = 0,4
  u <- sg_ugf(list(c(0, 20, 20, 40), c(22, 20, 52, 30), c(24, 20, 64, 30), c(100, 100, 110, 110)))
  res <- moyenne_station_ugf(u, r)
  h <- res[res$bande == "hydric", ]
  expect_equal(h$moyenne[1], mean(c(1, 2, 5, 6)))
  expect_equal(h$couverture[1], 1)
  expect_equal(h$n_cellules[1], 4)
  # a cheval 0,6 : cellules x 22-40 -> col 3 (x 20-30, 8 m) et col 4 (10 m) ; ligne y 20-30 : valeurs 7, 8
  expect_equal(h$couverture[2], 0.6)
  expect_equal(h$moyenne[2], (7 * 8 + 8 * 10) / 18)
  # a cheval 0,4 : sous le seuil, NA, couverture dite
  expect_equal(h$couverture[3], 0.4)
  expect_true(is.na(h$moyenne[3]))
  # hors emprise
  expect_true(is.na(h$moyenne[4]))
  expect_equal(h$couverture[4], 0)
  expect_equal(h$n_cellules[4], 0)
  # le seuil est un argument
  res2 <- moyenne_station_ugf(u, r, couverture_min = 0.3)
  expect_false(is.na(res2$moyenne[res2$bande == "hydric"][3]))
})

test_that("trou de donnees : couverture = part de cellules avec valeur, jamais comblee", {
  r <- sg_raster()
  r[[1]][1, 1:3] <- NA # 3 cellules de la 1re ligne sans valeur dans hydric
  u <- sg_ugf(list(c(0, 30, 40, 40))) # toute la ligne du haut : 4 cellules
  res <- moyenne_station_ugf(u, r)
  h <- res[res$bande == "hydric", ]
  expect_equal(h$couverture, 0.25)
  expect_true(is.na(h$moyenne))
  expect_equal(res$couverture[res$bande == "bioclim"], 1)
})

test_that("CRS different : UGF reprojetees vers le raster, raster intact", {
  r <- sg_raster()
  crs0 <- terra::crs(r); e0 <- as.vector(terra::ext(r)); v0 <- terra::values(r)
  u <- sg_ugf(list(c(0, 20, 20, 40)))
  u4326 <- sf::st_transform(u, 4326)
  res <- moyenne_station_ugf(u4326, r)
  h <- res[res$bande == "hydric", ]
  expect_equal(h$moyenne, mean(c(1, 2, 5, 6)), tolerance = 1e-6)
  expect_equal(h$couverture, 1, tolerance = 1e-6)
  expect_identical(terra::crs(r), crs0)
  expect_equal(as.vector(terra::ext(r)), e0)
  expect_equal(terra::values(r), v0)
})

test_that("avant_traitement non : rendu mais marque, refuse en covariable", {
  r <- sg_raster()
  ct <- sg_contrat(); ct$bandes[[1]]$avant_traitement <- "non"
  ct <- structure(ct, class = c("station_gradients", "list"))
  res <- moyenne_station_ugf(sg_ugf(list(c(0, 20, 20, 40))), r, contrat = ct)
  expect_false(res$utilisable_covariable[res$bande == "hydric"])
  expect_true(res$utilisable_covariable[res$bande == "bioclim"])
  expect_false(is.na(res$moyenne[res$bande == "hydric"]))
  sans <- moyenne_station_ugf(sg_ugf(list(c(0, 20, 20, 40))), r)
  expect_true(all(is.na(sans$utilisable_covariable)))
})

test_that("arguments invalides", {
  expect_error(moyenne_station_ugf(data.frame(), sg_raster()), "sf")
  expect_error(moyenne_station_ugf(sg_ugf(list(c(0, 0, 1, 1))), sg_raster(), couverture_min = 2), "between 0 and 1")
})

test_that("erreurs de lecture : contrat introuvable, JSON invalide, GeoTIFF absent ou illisible", {
  withr::with_tempdir({
    expect_error(valider_station_gradients("absent.json"), "introuvable", class = "nemeton_station_introuvable")
    writeLines("{pas du json", "casse.json")
    expect_error(valider_station_gradients("casse.json", tif = NA), "invalide", class = "nemeton_station_json")
    writeLines("[]", "tableau.json")
    expect_error(valider_station_gradients("tableau.json", tif = NA), "objet JSON", class = "nemeton_station_json")
    f <- sg_ecrire(sg_contrat(), ".")
    expect_error(valider_station_gradients(f), "GeoTIFF introuvable", class = "nemeton_station_tif")
    writeLines("pas un tif", "gradients.tif")
    expect_error(valider_station_gradients(f), "GeoTIFF illisible", class = "nemeton_station_tif")
    x <- sg_contrat(); x$version_schema <- "un"
    f2 <- sg_ecrire(x, ".", "autre.json")
    expect_error(valider_station_gradients(f2, tif = NA), "Version de contrat inconnue")
  })
})

test_that("un champ du schema de valeur hors plage est signale (plusieurs ecarts)", {
  withr::with_tempdir({
    x <- sg_contrat(); x$validation$part_extrapolee <- 1.5; x$ser <- "xx"
    f <- sg_ecrire(x, ".")
    expect_error(valider_station_gradients(f, tif = NA), "2 \u00e9carts", class = "nemeton_station_invalide")
  })
})

test_that("moyenne : raster donne en chemin, raster a une bande, id, entrees vides", {
  withr::with_tempdir({
    r1 <- sg_raster()[[1]]
    terra::writeRaster(r1, "une.tif")
    u <- sg_ugf(list(c(0, 20, 20, 40), c(20, 20, 40, 40)))
    u$code <- c("a", "b")
    res <- moyenne_station_ugf(u, "une.tif", id = "code")
    expect_equal(res$ugf, c("a", "b"))
    expect_equal(res$moyenne, c(mean(c(1, 2, 5, 6)), mean(c(3, 4, 7, 8))))
    expect_error(moyenne_station_ugf(u, 1), "SpatRaster")
    vide <- moyenne_station_ugf(u[0, ], r1)
    expect_equal(nrow(vide), 0L)
    expect_named(vide, c("ugf", "bande", "moyenne", "couverture", "n_cellules", "avant_traitement", "utilisable_covariable"))
  })
})

test_that("origine de la grille : decalee d'une cellule, refusee ; resolution et dimensions aussi", {
  withr::with_tempdir({
    sg_tif(".")
    x <- sg_contrat(); x$grille$xmin <- 20
    f <- sg_ecrire(x, ".")
    expect_error(valider_station_gradients(f), "xmin", class = "nemeton_station_grille")
    x <- sg_contrat(); x$grille$ymax <- 60
    expect_error(valider_station_gradients(sg_ecrire(x, ".")), "ymax", class = "nemeton_station_grille")
    x <- sg_contrat(); x$grille$xmin <- 9 # moins d'une demi-cellule : accepte
    expect_s3_class(valider_station_gradients(sg_ecrire(x, ".")), "station_gradients")
    x <- sg_contrat(); x$grille$nb_colonnes <- 3L
    expect_error(valider_station_gradients(sg_ecrire(x, ".")), "nb_colonnes", class = "nemeton_station_grille")
    x <- sg_contrat(); x$grille$resolution_m <- 50
    expect_error(valider_station_gradients(sg_ecrire(x, ".")), "solution", class = "nemeton_station_grille")
    x <- sg_contrat(); x$grille$xmin <- NULL
    expect_error(valider_station_gradients(sg_ecrire(x, "."), tif = NA), "grille/xmin|xmin", class = "nemeton_station_champ")
  })
})

test_that("messages : chemin du champ et accents", {
  withr::with_tempdir({
    x <- sg_contrat(); x$ser <- NULL; x$grille$xmin <- NULL
    msg <- tryCatch(valider_station_gradients(sg_ecrire(x, "."), tif = NA), error = conditionMessage)
    expect_match(msg, "(racine) : cl\u00e9(s) absente(s) : ser", fixed = TRUE)
    expect_match(msg, "/grille : cl\u00e9(s) absente(s) : xmin", fixed = TRUE)
    expect_no_match(msg, "- : ")
  })
})

test_that("bande du raster absente du contrat : refusee en covariable (FALSE)", {
  r <- sg_raster()
  ct <- sg_contrat(); ct$bandes[[1]] <- NULL # seule bioclim declaree
  ct <- structure(ct, class = c("station_gradients", "list"))
  res <- moyenne_station_ugf(sg_ugf(list(c(0, 20, 20, 40))), r, contrat = ct)
  expect_identical(res$utilisable_covariable[res$bande == "hydric"], FALSE)
  expect_true(is.na(res$avant_traitement[res$bande == "hydric"]))
})

test_that("couverture exactement au seuil : la valeur est gardee", {
  r <- sg_raster()
  u <- sg_ugf(list(c(30, 20, 50, 30))) # 10 m sur 20 dans l'emprise : 0,5
  h <- moyenne_station_ugf(u, r)
  h <- h[h$bande == "hydric", ]
  expect_equal(h$couverture, 0.5)
  expect_equal(h$moyenne, 8)
})

test_that("UGF sans CRS : erreur claire", {
  u <- sg_ugf(list(c(0, 0, 10, 10)))
  sf::st_crs(u) <- NA
  expect_error(moyenne_station_ugf(u, sg_raster()), "syst\u00e8me de coordonn\u00e9es", class = "nemeton_station_crs")
})

# Mission 383 : couche sans cle de types
sg_sans_cle <- function(raison = "La hauteur potentielle n'a pas de cl\u00e9 de types.") {
  x <- sg_contrat()
  x$validation["accord_cle"] <- list(NULL)
  x$validation$accord_cle_raison <- raison
  x
}

test_that("accord de cle chiffre : lu comme avant, raison superflue ignoree", {
  withr::with_tempdir({
    ct <- valider_station_gradients(sg_ecrire(sg_contrat(), "."), tif = NA)
    expect_equal(ct$validation$accord_cle, list(valeur = 0.432, critere = 0.7))
    x <- sg_contrat(); x$validation$accord_cle_raison <- ""
    expect_s3_class(valider_station_gradients(sg_ecrire(x, "."), tif = NA), "station_gradients")
  })
})

test_that("accord_cle null avec raison : accepte, null garde dans la liste", {
  withr::with_tempdir({
    sg_tif(".")
    ct <- valider_station_gradients(sg_ecrire(sg_sans_cle(), "."))
    expect_true("accord_cle" %in% names(ct$validation))
    expect_null(ct$validation$accord_cle)
    expect_match(ct$validation$accord_cle_raison, "cl\u00e9 de types")
  })
})

test_that("accord_cle null sans raison, raison vide ou non textuelle : refuse", {
  withr::with_tempdir({
    f <- sg_ecrire(sg_sans_cle(NULL), ".")
    expect_error(valider_station_gradients(f, tif = NA), "absente.*accord_cle_raison", class = "nemeton_station_champ")
    expect_error(valider_station_gradients(f, tif = NA), "doit dire pourquoi")
    for (r in list("", "   ", 3)) {
      f <- sg_ecrire(sg_sans_cle(r), ".")
      expect_error(valider_station_gradients(f, tif = NA), "accord_cle_raison", class = "nemeton_station_invalide")
    }
  })
})

test_that("accord_cle absent, incomplet ou hors de 0 a 1 : refuse", {
  withr::with_tempdir({
    x <- sg_sans_cle(); x$validation$accord_cle <- NULL # champ retire, raison presente
    expect_error(valider_station_gradients(sg_ecrire(x, "."), tif = NA),
                 "absente.*accord_cle", class = "nemeton_station_champ")
    x <- sg_contrat(); x$validation$accord_cle$critere <- NULL
    expect_error(valider_station_gradients(sg_ecrire(x, "."), tif = NA), "critere", class = "nemeton_station_champ")
    x <- sg_contrat(); x$validation$accord_cle$valeur <- 1.2
    expect_error(valider_station_gradients(sg_ecrire(x, "."), tif = NA), "1.2 > 1", class = "nemeton_station_invalide")
  })
})

test_that("aller-retour ecriture puis lecture : null et raison conserves", {
  withr::with_tempdir({
    ct <- valider_station_gradients(sg_ecrire(sg_sans_cle(), "."), tif = NA)
    # meme ecriture que la copie du projet faite par nemetonshiny
    jsonlite::write_json(unclass(ct), "copie.json", auto_unbox = TRUE, null = "null",
                         digits = NA, pretty = TRUE)
    expect_identical(valider_station_gradients("copie.json", tif = NA), ct)
  })
})
