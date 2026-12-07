# Mission 124 : dans un projet range par source, quand la source declaree n'a pas
# de resultat pour une methode, les lecteurs servent l'autre source, etiquetee
# (attributs `source_s2` et `source_s2_repli`). Arbres de fichiers factices.

r124_touch <- function(...) {
  f <- file.path(...)
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  writeLines("x", f)
  f
}
r124_json <- function(x, f) {
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(x, auto_unbox = TRUE), f)
}
# `<base>/cache/layers`, interrupteur allume ; `migre = TRUE` pose le marqueur de
# migration (projet range par source).
r124_projet <- function(migre = TRUE, env = parent.frame()) {
  withr::local_options(nemeton.dossiers_par_source = TRUE, .local_envir = env)
  L <- file.path(withr::local_tempdir(.local_envir = env), "cache", "layers")
  dir.create(L, recursive = TRUE)
  if (migre) writeLines("{}", file.path(L, ".migration_source_s2.json"))
  L
}
r124_raster <- function(f) {
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0, ymax = 20,
                   crs = "EPSG:2154", vals = 1:4)
  terra::writeRaster(r, f, overwrite = TRUE)
  f
}
# Masque et bundle FORDEAD d'une zone dans `<L>/<dossier>`.
r124_fordead <- function(L, dossier, zone = 1L, run = "20260101T000000") {
  z <- file.path(L, dossier, sprintf("zone_%d", zone))
  r124_raster(file.path(z, sprintf("dieback_mask_%s.tif", run)))
  r124_raster(file.path(z, sprintf("model_%s", run), "first_anomaly.tif"))
  z
}
lire_masque <- function(L, ...) {
  read_fordead_dieback_mask(NULL, 1L, cache_dir = file.path(L, "fordead"),
                            apply_zone_mask = FALSE, ...)
}
lire_couche <- function(L, ...) {
  read_fordead_layer(NULL, 1L, "first_anomaly", cache_dir = file.path(L, "fordead"),
                     apply_zone_mask = FALSE, ...)
}

test_that("regle unique : par_source seulement interrupteur allume ET marqueur present", {
  L <- r124_projet()
  expect_true(.s2_projet_par_source(file.path(L, "fordead")))
  expect_true(.s2_projet_par_source(file.path(L, "fordead_theia")))
  expect_true(.s2_projet_par_source(file.path(L, "reconfort")))
  expect_true(.s2_projet_par_source(dirname(L)))       # RECONFORT : cache_dir = <projet>/cache
  withr::local_options(nemeton.dossiers_par_source = FALSE)
  expect_false(.s2_projet_par_source(file.path(L, "fordead")))
  L2 <- r124_projet(migre = FALSE)
  expect_false(.s2_projet_par_source(file.path(L2, "fordead")))
  expect_false(.s2_projet_par_source(NULL))
})

test_that("ordre des dossiers : source declaree, autre source, puis l'ancien emplacement", {
  d <- file.path(tempdir(), "layers", "fordead")
  c1 <- .s2_dossiers_candidats(d, "theia", "fordead")
  expect_identical(vapply(c1, `[[`, "", "dossier"),
                   c(paste0(d, "_theia"), paste0(d, "_sen2cor"), d))
  expect_identical(vapply(c1, `[[`, "", "source"), c("theia", "sen2cor", NA))
  # sans source : le defaut de la methode (FORDEAD : Sen2Cor) d'abord
  c2 <- .s2_dossiers_candidats(d, NULL, "fordead")
  expect_identical(vapply(c2, `[[`, "", "source"), c("sen2cor", "theia", NA))
  # dossier deja suffixe sans source : sa source, puis l'autre, pas d'ancien
  # emplacement (la regle d'avant rendait le dossier suffixe tel quel)
  c3 <- .s2_dossiers_candidats(paste0(d, "_theia"), NULL, "fordead")
  expect_identical(vapply(c3, `[[`, "", "source"), c("theia", "sen2cor"))
})

test_that("FORDEAD : source declaree presente -> lue, sans repli", {
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  L <- r124_projet()
  r124_fordead(L, "fordead_theia")
  r124_fordead(L, "fordead_sen2cor")
  m <- lire_masque(L, source_s2 = "theia")
  expect_s4_class(m, "SpatRaster")
  expect_identical(attr(m, "source_s2"), "theia")
  expect_false(attr(m, "source_s2_repli"))
  m2 <- lire_masque(L)                       # sans source : le defaut FORDEAD
  expect_identical(attr(m2, "source_s2"), "sen2cor")
  expect_false(attr(m2, "source_s2_repli"))
  l <- lire_couche(L, source_s2 = "theia")
  expect_identical(attr(l, "source_s2"), "theia")
  expect_false(attr(l, "source_s2_repli"))
})

test_that("FORDEAD : source declaree absente, autre source presente -> repli etiquete", {
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  L <- r124_projet()
  r124_fordead(L, "fordead_sen2cor")
  m <- lire_masque(L, source_s2 = "theia")
  expect_s4_class(m, "SpatRaster")
  expect_identical(attr(m, "source_s2"), "sen2cor")
  expect_true(attr(m, "source_s2_repli"))
  l <- lire_couche(L, source_s2 = "theia")
  expect_s4_class(l, "SpatRaster")
  expect_identical(attr(l, "source_s2"), "sen2cor")
  expect_true(attr(l, "source_s2_repli"))
  # le dossier de la source declaree existe mais n'a pas cette zone : repli aussi
  r124_fordead(L, "fordead_theia", zone = 2L)
  expect_true(attr(lire_masque(L, source_s2 = "theia"), "source_s2_repli"))
  # un run_id absent de la source declaree est cherche dans l'autre
  expect_identical(attr(lire_masque(L, source_s2 = "theia", run_id = "20260101T000000"),
                        "source_s2"), "sen2cor")
})

test_that("FORDEAD : aucune des deux sources -> NULL ; l'ancien emplacement reste lu en dernier", {
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  L <- r124_projet()
  expect_null(lire_masque(L, source_s2 = "theia"))
  expect_null(lire_couche(L))
  r124_fordead(L, "fordead_theia", zone = 2L)
  expect_null(lire_masque(L, source_s2 = "theia"))
  # restes non migres dans le dossier sans suffixe : lus en dernier, source inconnue
  r124_fordead(L, "fordead")
  m <- lire_masque(L, source_s2 = "theia")
  expect_s4_class(m, "SpatRaster")
  expect_identical(attr(m, "source_s2"), NA_character_)
  expect_false(attr(m, "source_s2_repli"))
})

test_that("FORDEAD, ancienne disposition : regle d'avant, sans attribut nouveau", {
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  L <- r124_projet(migre = FALSE)
  r124_fordead(L, "fordead_sen2cor")
  # la source declaree manque : pas de repli sur l'autre source
  expect_null(lire_masque(L, source_s2 = "theia"))
  expect_null(lire_couche(L, source_s2 = "theia"))
  m <- lire_masque(L, source_s2 = "sen2cor")
  expect_s4_class(m, "SpatRaster")
  expect_null(attr(m, "source_s2"))
  expect_null(attr(m, "source_s2_repli"))
  # interrupteur eteint, marqueur present : le dossier donne, tel quel
  L2 <- r124_projet()
  r124_fordead(L2, "fordead_sen2cor")
  withr::local_options(nemeton.dossiers_par_source = FALSE)
  expect_null(lire_masque(L2, source_s2 = "theia"))
})

test_that("FAST (masque 0-4) : declaree, repli, aucune, ancienne disposition", {
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  lire <- function(L, ...) read_fast_alert_mask(NULL, 1L, cache_dir = file.path(L, "fast"),
                                                apply_zone_mask = FALSE, ...)
  L <- r124_projet()
  expect_null(lire(L, source_s2 = "theia"))                      # aucune
  r124_raster(file.path(L, "fast_sen2cor", "zone_1", "fast_alert_NDVI_count_a.tif"))
  m <- lire(L, source_s2 = "theia")                              # repli
  expect_identical(attr(m, "source_s2"), "sen2cor")
  expect_true(attr(m, "source_s2_repli"))
  m0 <- lire(L)                                                  # defaut FAST : Sen2Cor
  expect_identical(attr(m0, "source_s2"), "sen2cor")
  expect_false(attr(m0, "source_s2_repli"))
  r124_raster(file.path(L, "fast_theia", "zone_1", "fast_alert_NDVI_count_b.tif"))
  m2 <- lire(L, source_s2 = "theia")                             # declaree presente
  expect_identical(attr(m2, "source_s2"), "theia")
  expect_false(attr(m2, "source_s2_repli"))
  expect_error(lire(L, source_s2 = "x"), class = "nemeton_s2_source_invalide")
  # ancienne disposition : le dossier donne, tel quel ; pas d'attribut de repli
  L2 <- r124_projet(migre = FALSE)
  r124_raster(file.path(L2, "fast_sen2cor", "zone_1", "fast_alert_NDVI_count_a.tif"))
  expect_null(lire(L2, source_s2 = "theia"))
  m3 <- read_fast_alert_mask(NULL, 1L, cache_dir = file.path(L2, "fast_sen2cor"),
                             apply_zone_mask = FALSE, source_s2 = "theia")
  expect_s4_class(m3, "SpatRaster")
  expect_null(attr(m3, "source_s2_repli"))
})

test_that("RECONFORT, manifeste : declaree, repli (copies et final/), aucune", {
  L <- r124_projet()
  rec <- file.path(L, "reconfort")
  expect_equal(nrow(reconfort_cache_manifest(rec, 5, source_s2 = "theia")), 0L)
  r124_touch(L, "reconfort_sen2cor", "zone_5", "reconfort_mask_20261101T000000.tif")
  m <- reconfort_cache_manifest(rec, 5, source_s2 = "theia")       # repli
  expect_equal(nrow(m), 1L)
  expect_match(m$path, "reconfort_sen2cor", fixed = TRUE)
  expect_identical(attr(m, "source_s2"), "sen2cor")
  expect_true(attr(m, "source_s2_repli"))
  m0 <- reconfort_cache_manifest(rec, 5)                            # sans source : THEIA declaree
  expect_true(attr(m0, "source_s2_repli"))
  # la source declaree presente (copies seulement) passe devant un final/ de l'autre
  fin <- file.path(L, "reconfort_sen2cor", "reconfort", "run_z5_S22024", "results",
                   "iota2_results_classif_labels-z5-S2_2024", "final")
  r124_touch(fin, "Final_Classif_masked_2024.tif")
  r124_json(list(run_id = "20261120T100000", source_s2 = "sen2cor"),
            file.path(fin, "run_meta.json"))
  r124_touch(L, "reconfort_theia", "zone_5", "reconfort_mask_20260101T000000.tif")
  m2 <- reconfort_cache_manifest(rec, 5, source_s2 = "theia")
  expect_match(m2$path, "reconfort_theia", fixed = TRUE)
  expect_identical(attr(m2, "source_s2"), "theia")
  expect_false(attr(m2, "source_s2_repli"))
  # final/ de l'autre source servi en repli quand la declaree n'a rien
  unlink(file.path(L, "reconfort_theia"), recursive = TRUE)
  m3 <- reconfort_cache_manifest(rec, 5, source_s2 = "theia")
  expect_true(all(startsWith(m3$path, fin)))
  expect_identical(attr(m3, "source_s2"), "sen2cor")
  expect_true(attr(m3, "source_s2_repli"))
})

test_that("RECONFORT, manifeste en ancienne disposition : regle d'avant (pas de repli)", {
  L <- r124_projet(migre = FALSE)
  rec <- file.path(L, "reconfort")
  r124_touch(L, "reconfort_sen2cor", "zone_5", "reconfort_mask_20261101T000000.tif")
  expect_equal(nrow(reconfort_cache_manifest(rec, 5, source_s2 = "theia")), 0L)
  m <- reconfort_cache_manifest(rec, 5, source_s2 = "sen2cor")
  expect_identical(attr(m, "source_s2"), "sen2cor")
  expect_null(attr(m, "source_s2_repli"))
})

test_that("RECONFORT, masque d'alerte : declaree, repli, aucune, ancienne disposition", {
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  lire <- function(L, ...) read_reconfort_alert_mask(NULL, 3, cache_dir = file.path(L, "reconfort"),
                                                     apply_zone_mask = FALSE, ...)
  L <- r124_projet()
  expect_null(lire(L, source_s2 = "theia"))
  r124_raster(file.path(L, "reconfort_sen2cor", "zone_3", "reconfort_mask_a.tif"))
  m <- lire(L, source_s2 = "theia")
  expect_identical(attr(m, "source_s2"), "sen2cor")
  expect_true(attr(m, "source_s2_repli"))
  r124_raster(file.path(L, "reconfort_theia", "zone_3", "reconfort_mask_b.tif"))
  m2 <- lire(L, source_s2 = "theia")
  expect_identical(attr(m2, "source_s2"), "theia")
  expect_false(attr(m2, "source_s2_repli"))
  L2 <- r124_projet(migre = FALSE)
  r124_raster(file.path(L2, "reconfort_sen2cor", "zone_3", "reconfort_mask_a.tif"))
  expect_null(lire(L2, source_s2 = "theia"))
  m3 <- lire(L2, source_s2 = "sen2cor")
  expect_s4_class(m3, "SpatRaster")
  expect_null(attr(m3, "source_s2_repli"))
})

# --- Relecture n. 1 : non-regression, series par pixel, etiquettes -----------

test_that("B1 : ancienne disposition, read_fordead_layer garde la double resolution d'avant", {
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  L <- r124_projet(migre = FALSE)
  r124_fordead(L, "fordead")
  z <- r124_fordead(L, "fordead_sen2cor")
  # `fordead_theia` absent, source THEIA : le dossier resolu est `fordead`, puis
  # le bundle est cherche dans `fordead_sen2cor` (seconde resolution, sans source)
  l <- lire_couche(L, source_s2 = "theia")
  expect_s4_class(l, "SpatRaster")
  expect_identical(normalizePath(terra::sources(l)),
                   normalizePath(file.path(z, "model_20260101T000000", "first_anomaly.tif")))
  expect_null(attr(l, "source_s2_repli"))
})

# Bundle FORDEAD complet (coeff_model, crswir_stack) d'une zone.
r124_bundle_fordead <- function(L, dossier, run = "20260101T000000") {
  md <- file.path(L, dossier, "zone_1", sprintf("model_%s", run))
  dir.create(md, recursive = TRUE, showWarnings = FALSE)
  base <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0, ymax = 20,
                      crs = "EPSG:2154")
  co <- terra::rast(base, nlyrs = 5); terra::values(co) <- 1
  cr <- terra::rast(base, nlyrs = 2); terra::values(cr) <- 0.5
  names(cr) <- c("2024-06-01", "2024-07-01")
  terra::writeRaster(co, file.path(md, "coeff_model.tif"))
  terra::writeRaster(cr, file.path(md, "crswir_stack.tif"))
  terra::writeRaster(terra::rast(base, vals = 1), file.path(dirname(md), sprintf("dieback_mask_%s.tif", run)))
  md
}
# Bundle RECONFORT complet (crswir_stack, crre_stack) et masque d'une zone.
r124_bundle_reconfort <- function(L, dossier, run = "20260101T000000", meta = NULL) {
  zd <- file.path(L, dossier, "zone_1")
  rd <- file.path(zd, sprintf("run_%s", run))
  dir.create(rd, recursive = TRUE, showWarnings = FALSE)
  base <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0, ymax = 20,
                      crs = "EPSG:2154", nlyrs = 2)
  terra::values(base) <- 0.5
  names(base) <- c("2024-06-01", "2024-07-01")
  terra::writeRaster(base, file.path(rd, "crswir_stack.tif"))
  terra::writeRaster(base, file.path(rd, "crre_stack.tif"))
  terra::writeRaster(base[[1]], file.path(zd, sprintf("reconfort_mask_%s.tif", run)))
  if (!is.null(meta)) r124_json(meta, file.path(zd, sprintf("reconfort_run_%s.json", run)))
  rd
}
serie_fordead <- function(L, ...) {
  testthat::local_mocked_bindings(.fordead_harmonic_predict = function(coeff, obs_date, ...)
    rep(0.4, length(obs_date)))
  read_fordead_pixel_series(NULL, 1L, xy = c(5, 5), crs = 2154,
                            cache_dir = file.path(L, "fordead"), ...)
}
serie_reconfort <- function(L, ...) {
  read_reconfort_pixel_series(NULL, 1L, xy = c(5, 5), crs = 2154,
                              cache_dir = file.path(L, "reconfort"), ...)
}

test_that("serie FORDEAD : declaree, repli, aucune, ancienne disposition", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  skip_if_terra_write_broken()
  L <- r124_projet()
  expect_null(serie_fordead(L, source_s2 = "theia"))
  r124_bundle_fordead(L, "fordead_sen2cor")
  s <- serie_fordead(L, source_s2 = "theia")
  expect_s3_class(s, "data.frame")
  expect_identical(attr(s, "source_s2"), "sen2cor")
  expect_true(attr(s, "source_s2_repli"))
  r124_bundle_fordead(L, "fordead_theia")
  s2 <- serie_fordead(L, source_s2 = "theia")
  expect_identical(attr(s2, "source_s2"), "theia")
  expect_false(attr(s2, "source_s2_repli"))
  L2 <- r124_projet(migre = FALSE)
  r124_bundle_fordead(L2, "fordead_sen2cor")
  expect_null(serie_fordead(L2, source_s2 = "theia"))
  s3 <- serie_fordead(L2)
  expect_s3_class(s3, "data.frame")
  expect_null(attr(s3, "source_s2_repli"))
})

test_that("FORDEAD : la carte et la serie d'un projet viennent de la meme source (appelant sans source)", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  skip_if_terra_write_broken()
  L <- r124_projet()
  r124_bundle_fordead(L, "fordead_theia")          # le defaut FORDEAD (Sen2Cor) manque
  carte <- lire_masque(L)
  serie <- serie_fordead(L)
  expect_identical(attr(carte, "source_s2"), "theia")
  expect_identical(attr(serie, "source_s2"), attr(carte, "source_s2"))
  expect_identical(attr(serie, "source_s2_repli"), attr(carte, "source_s2_repli"))
  r124_bundle_fordead(L, "fordead_sen2cor")
  expect_identical(attr(serie_fordead(L), "source_s2"), attr(lire_masque(L), "source_s2"))
  expect_identical(attr(lire_masque(L), "source_s2"), "sen2cor")
})

test_that("serie RECONFORT : declaree, repli, aucune, ancienne disposition", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  skip_if_terra_write_broken()
  L <- r124_projet()
  expect_null(serie_reconfort(L, source_s2 = "theia"))
  r124_bundle_reconfort(L, "reconfort_sen2cor")
  s <- serie_reconfort(L, source_s2 = "theia")
  expect_s3_class(s, "data.frame")
  expect_identical(attr(s, "source_s2"), "sen2cor")
  expect_true(attr(s, "source_s2_repli"))
  r124_bundle_reconfort(L, "reconfort_theia")
  s2 <- serie_reconfort(L, source_s2 = "theia")
  expect_identical(attr(s2, "source_s2"), "theia")
  expect_false(attr(s2, "source_s2_repli"))
  L2 <- r124_projet(migre = FALSE)
  r124_bundle_reconfort(L2, "reconfort_sen2cor")
  expect_null(serie_reconfort(L2, source_s2 = "theia"))
  s3 <- serie_reconfort(L2, source_s2 = "sen2cor")
  expect_s3_class(s3, "data.frame")
  expect_null(attr(s3, "source_s2_repli"))
})

test_that("RECONFORT : la carte et la serie d'un projet viennent de la meme source (appelant sans source)", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  skip_if_terra_write_broken()
  L <- r124_projet()
  r124_bundle_reconfort(L, "reconfort_sen2cor")    # le defaut RECONFORT (THEIA) manque
  rec <- file.path(L, "reconfort")
  carte <- reconfort_cache_manifest(rec, 1)
  masque <- read_reconfort_alert_mask(NULL, 1, cache_dir = rec, apply_zone_mask = FALSE)
  serie <- serie_reconfort(L)
  expect_identical(attr(carte, "source_s2"), "sen2cor")
  expect_identical(attr(masque, "source_s2"), "sen2cor")
  expect_identical(attr(serie, "source_s2"), "sen2cor")
  expect_true(all(c(attr(carte, "source_s2_repli"), attr(masque, "source_s2_repli"),
                    attr(serie, "source_s2_repli"))))
  r124_bundle_reconfort(L, "reconfort_theia")
  expect_identical(attr(serie_reconfort(L), "source_s2"),
                   attr(reconfort_cache_manifest(rec, 1), "source_s2"))
  expect_identical(attr(serie_reconfort(L), "source_s2"), "theia")
})

test_that("ancien emplacement RECONFORT : la source est celle du temoin du run, sinon NA (m2)", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  skip_if_terra_write_broken()
  L <- r124_projet()
  rec <- file.path(L, "reconfort")
  r124_bundle_reconfort(L, "reconfort", meta = list(run_id = "20260101T000000",
                                                    source_s2 = "sen2cor"))
  m <- reconfort_cache_manifest(rec, 1, source_s2 = "theia")
  expect_identical(attr(m, "source_s2"), "sen2cor")
  expect_true(attr(m, "source_s2_repli"))
  expect_identical(attr(read_reconfort_alert_mask(NULL, 1, cache_dir = rec, source_s2 = "theia",
                                                  apply_zone_mask = FALSE), "source_s2"), "sen2cor")
  expect_identical(attr(serie_reconfort(L, source_s2 = "theia"), "source_s2"), "sen2cor")
  # sans temoin : source inconnue, pas de repli
  L2 <- r124_projet()
  r124_bundle_reconfort(L2, "reconfort")
  m2 <- reconfort_cache_manifest(file.path(L2, "reconfort"), 1, source_s2 = "theia")
  expect_identical(attr(m2, "source_s2"), NA_character_)
  expect_false(attr(m2, "source_s2_repli"))
})

test_that("FAST : le tag prime sur le dossier, et le repli compare l'etiquette a la source declaree (m1)", {
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  L <- r124_projet()
  f <- file.path(L, "fast_alert_mask_sen2cor", "zone_1", "fast_alert_NDVI_count_a.tif")
  dir.create(dirname(f), recursive = TRUE)
  r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0, ymax = 20,
                   crs = "EPSG:2154", vals = 1:4)
  terra::metags(r) <- c(source_s2 = "theia")
  terra::writeRaster(r, f)
  skip_if(is.null(.fast_tag_source(terra::rast(f))), "GDAL de cet environnement : tag non relu")
  m <- read_fast_alert_mask(NULL, 1L, cache_dir = file.path(L, "fast_alert_mask"),
                            apply_zone_mask = FALSE, source_s2 = "sen2cor")
  expect_identical(attr(m, "source_s2"), "theia")
  expect_true(attr(m, "source_s2_repli"))
})

test_that("serie FORDEAD : un run recent incomplet ne masque pas un run complet plus ancien de la meme source", {
  skip_if_not_installed("terra"); skip_if_not_installed("sf")
  skip_if_terra_write_broken()
  L <- r124_projet()
  ancien <- r124_bundle_fordead(L, "fordead_theia", run = "20260101T000000")
  recent <- r124_bundle_fordead(L, "fordead_theia", run = "20260201T000000")
  unlink(file.path(recent, "crswir_stack.tif"))
  r124_bundle_fordead(L, "fordead_sen2cor", run = "20251201T000000")  # mission 199 : plus ancien, sinon il serait le plus recent
  s <- serie_fordead(L, source_s2 = "theia")
  expect_s3_class(s, "data.frame")
  expect_identical(attr(s, "source_s2"), "theia")          # pas de repli sur Sen2Cor
  expect_false(attr(s, "source_s2_repli"))
  # la carte vient de la meme source
  expect_identical(attr(lire_masque(L, source_s2 = "theia"), "source_s2"), "theia")
  # le run incomplet demande explicitement : aucune source ne l'a complet -> NULL
  expect_null(serie_fordead(L, source_s2 = "theia", run_id = "20260201T000000"))
})
