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
