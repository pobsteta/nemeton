# Mission 108 : dossiers par source (migration, RECONFORT, FAST, resultat existant).
# Sans reseau, sans IOTA2 : tout est fabrique dans des dossiers temporaires.

ecrire_json <- function(x, f) {
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(x, auto_unbox = TRUE), f)
}
touch <- function(...) {
  f <- file.path(...)
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  writeLines("x", f)
  f
}
nouveau_projet <- function(env = parent.frame()) {
  base <- withr::local_tempdir(.local_envir = env)
  L <- file.path(base, "cache", "layers")
  dir.create(L, recursive = TRUE)
  L
}
# Allume l'interrupteur pour la duree du test appelant.
actif <- function(env = parent.frame()) {
  withr::local_options(nemeton.dossiers_par_source = TRUE, .local_envir = env)
}
est_lien <- function(p) { l <- Sys.readlink(p); !is.na(l) && nzchar(l) }
# Empreinte d'un arbre : une ligne `nom relatif + md5` par fichier, hors marqueur.
empreinte <- function(d) {
  f <- list.files(d, recursive = TRUE, all.files = TRUE, full.names = TRUE)
  f <- f[!basename(f) %in% ".migration_source_s2.json"]
  f <- f[file.exists(f) & !dir.exists(f)]
  sort(unname(tools::md5sum(f)))
}
# Chemin d'un `final/` RECONFORT dans un dossier de travail.
chemin_final <- function(racine, zone, annee = 2024, run = sprintf("run_z%d_S2%d", zone, annee)) {
  file.path(racine, "reconfort", run, "results",
            sprintf("iota2_results_classif_labels-z%d-S2_%d", zone, annee), "final")
}
final_avec <- function(racine, zone, run_id, source = NULL, annee = 2024) {
  fin <- chemin_final(racine, zone, annee)
  touch(fin, sprintf("Final_Classif_masked_%d.tif", annee))
  touch(fin, sprintf("Final_continuous_score_masked%d.tif", annee))
  ecrire_json(c(list(run_id = run_id, zone_id = zone, s2_year = annee),
                if (!is.null(source)) list(source_s2 = source)),
              file.path(fin, "run_meta.json"))
  fin
}

# --- L'interrupteur ----------------------------------------------------------

test_that("s2_dossiers_par_source : eteint par defaut, lit et pose l'option", {
  withr::local_options(nemeton.dossiers_par_source = NULL)
  expect_false(s2_dossiers_par_source())
  avant <- s2_dossiers_par_source(TRUE)
  expect_false(avant)
  expect_true(s2_dossiers_par_source())
  expect_true(getOption("nemeton.dossiers_par_source"))
  expect_true(s2_dossiers_par_source(FALSE))     # rend l'etat d'avant
  expect_false(s2_dossiers_par_source())
  expect_error(s2_dossiers_par_source(NA))
  expect_error(s2_dossiers_par_source("oui"))
  # seule la valeur logique TRUE allume
  withr::local_options(nemeton.dossiers_par_source = "TRUE")
  expect_false(s2_dossiers_par_source())
})

# --- Non-regression : interrupteur eteint = 2026.11.49 -----------------------

ancien_cache_dir_source <- function(cache_dir, source) {   # `.s2_cache_dir_source()` de 2026.11.49
  if (is.null(cache_dir) || !nzchar(cache_dir)) return(cache_dir)
  if (!identical(source, "theia")) return(cache_dir)
  base <- sub("/+$", "", cache_dir)
  if (endsWith(base, "_theia")) return(base)
  paste0(base, "_theia")
}

test_that("interrupteur eteint : les chemins sont ceux de 2026.11.49, avec ou sans source", {
  withr::local_options(nemeton.dossiers_par_source = NULL)
  dossiers <- list("/p/layers/sentinel2", "/p/layers/sentinel2/", "/p/layers/sentinel2_theia",
                   "/p/layers/sentinel2_sen2cor", "", NULL)
  for (d in dossiers) for (s in list(NULL, "sen2cor", "theia")) {
    expect_identical(.s2_dossier_si_source(d, s), ancien_cache_dir_source(d, s))
  }
  # dossiers freres : `dirname(cache_dir)/<nom>`, jamais suffixes
  for (d in c("/p/layers/sentinel2", "/p/layers/sentinel2_theia", "/p/layers/sentinel2_sen2cor")) {
    expect_identical(.s2_dossier_frere(d, "fast_raster"), "/p/layers/fast_raster")
    expect_identical(.s2_dossier_frere(d, "fast"), "/p/layers/fast")
    expect_identical(.s2_dossier_lecture(d, NULL, "fast"), d)
  }
})

test_that("interrupteur eteint : RECONFORT lit l'ancien emplacement seul, source_s2 ignore", {
  withr::local_options(nemeton.dossiers_par_source = NULL)
  cache <- withr::local_tempdir()
  touch(cache, "reconfort_theia", "zone_5", "reconfort_mask_20261101T000000.tif")
  expect_equal(nrow(reconfort_cache_manifest(cache, 5)), 0L)
  expect_equal(nrow(reconfort_cache_manifest(cache, 5, source_s2 = "theia")), 0L)
  touch(cache, "zone_5", "reconfort_mask_20260101T000000.tif")
  m <- reconfort_cache_manifest(cache, 5, source_s2 = "theia")
  expect_equal(nrow(m), 1L)
  expect_match(m$path, "zone_5/reconfort_mask_20260101", fixed = TRUE)
  expect_null(attr(m, "source_s2"))
  expect_identical(.reconfort_zone_dirs(cache, 5, "theia"), file.path(cache, "zone_5"))
  expect_null(.locate_reconfort_features_bundle(cache, 5, source_s2 = "theia"))
})

test_that("interrupteur eteint : la migration refuse, sauf force = TRUE", {
  withr::local_options(nemeton.dossiers_par_source = NULL)
  L <- nouveau_projet()
  touch(L, "sentinel2", "S", "B04.tif")
  expect_error(s2_migrer_dossiers_source(L), class = "nemeton_s2_dossiers_desactives")
  expect_true(dir.exists(file.path(L, "sentinel2")))
  expect_false(file.exists(file.path(L, ".migration_source_s2.json")))
  j <- s2_migrer_dossiers_source(L, force = TRUE)
  expect_identical(j$action, "renomme")
  expect_true(dir.exists(file.path(L, "sentinel2_sen2cor")))
})

test_that("prune_orphan_zone_caches : les dossiers suffixes ne comptent que interrupteur allume", {
  root <- withr::local_tempdir()
  mk <- function(sub, id) { touch(root, sub, sprintf("zone_%d", id), "f.tif"); file.path(root, sub, sprintf("zone_%d", id)) }
  o1 <- mk("fast_sen2cor", 9L); o2 <- mk("fordead_theia", 9L); o3 <- mk("fast_raster_theia", 9L)
  keep <- mk("fast_sen2cor", 1L)
  testthat::local_mocked_bindings(
    .assert_db_pkgs = function(...) invisible(NULL),
    .db_get_query   = function(con, sql, ...) data.frame(id = 1L),
    .package = "nemeton")
  withr::local_options(nemeton.dossiers_par_source = NULL)
  res <- prune_orphan_zone_caches(NULL, root, dry_run = TRUE)
  expect_equal(nrow(res), 0L)
  withr::local_options(nemeton.dossiers_par_source = TRUE)
  res <- prune_orphan_zone_caches(NULL, root)
  expect_setequal(basename(dirname(res$path)), c("fast_sen2cor", "fordead_theia", "fast_raster_theia"))
  expect_false(dir.exists(o1)); expect_false(dir.exists(o2)); expect_false(dir.exists(o3))
  expect_true(dir.exists(keep))
})

# --- Regles de chemin (interrupteur allume) ----------------------------------

test_that(".s2_dossier_frere suit le suffixe de cache_dir", {
  actif()
  expect_identical(.s2_dossier_frere("/p/layers/sentinel2_theia", "fast_raster"),
                   "/p/layers/fast_raster_theia")
  expect_identical(.s2_dossier_frere("/p/layers/sentinel2_sen2cor/", "fast"),
                   "/p/layers/fast_sen2cor")
  expect_identical(.s2_dossier_frere("/p/layers/sentinel2", "fast"), "/p/layers/fast")
})

test_that("repli : on repart du dossier sans suffixe avant d'appliquer la source (M6)", {
  actif()
  expect_identical(.s2_dossier_si_source("/p/sentinel2_theia", "sen2cor"), "/p/sentinel2_sen2cor")
  expect_identical(.s2_dossier_si_source("/p/sentinel2_sen2cor/", "theia"), "/p/sentinel2_theia")
  expect_identical(.s2_dossier_si_source("/p/sentinel2", "theia"), "/p/sentinel2_theia")
  expect_identical(.s2_dossier_si_source("/p/sentinel2_theia", "theia"), "/p/sentinel2_theia")
  expect_identical(.s2_dossier_si_source("/p/sentinel2", NULL), "/p/sentinel2")   # appel historique
  expect_identical(.s2_dossier_si_source("", "theia"), "")
})

test_that("chemins Windows : barres obliques inverses finales (m1)", {
  expect_identical(s2_dossier_source("C:\\p\\layers\\sentinel2\\", "theia"),
                   "C:\\p\\layers\\sentinel2_theia")
  expect_identical(s2_dossier_source("C:\\p\\sentinel2_sen2cor\\\\", "sen2cor"),
                   "C:\\p\\sentinel2_sen2cor")
  expect_identical(.s2_source_du_dossier("C:\\p\\sentinel2_theia\\"), "theia")
  expect_identical(.reconfort_source_du_chemin("C:\\p\\reconfort_sen2cor\\zone_1\\f.tif"), "sen2cor")
  actif()
  expect_identical(.reconfort_racine("C:\\p\\layers\\reconfort_theia\\", "sen2cor"),
                   "C:\\p\\layers\\reconfort_sen2cor")
})

test_that("lecture sans source : le dossier du defaut de la methode s'il existe, sinon l'ancien", {
  actif()
  d <- withr::local_tempdir()
  s2 <- file.path(d, "sentinel2")
  expect_identical(.s2_dossier_lecture(s2, NULL, "fast"), s2)               # rien de suffixe
  dir.create(paste0(s2, "_sen2cor"))
  expect_identical(.s2_dossier_lecture(s2, NULL, "fast"), paste0(s2, "_sen2cor"))
  expect_identical(.s2_dossier_lecture(s2, NULL, "reconfort"), s2)         # defaut THEIA : absent
  expect_identical(.s2_dossier_lecture(paste0(s2, "_theia"), NULL, "fast"), paste0(s2, "_theia"))
  expect_identical(.s2_dossier_lecture(s2, "theia", "fast"), paste0(s2, "_theia"))
})

test_that(".reconfort_racine : frere de `reconfort`, sinon sous cache_dir, et idempotente (M5)", {
  expect_identical(.reconfort_racine("/p/layers/reconfort", "theia"), "/p/layers/reconfort_theia")
  expect_identical(.reconfort_racine("/p/cache", "sen2cor"), "/p/cache/reconfort_sen2cor")
  expect_identical(.reconfort_racine("/p/layers/reconfort_theia", "theia"), "/p/layers/reconfort_theia")
  expect_identical(.reconfort_racine("/p/layers/reconfort_theia/", "sen2cor"), "/p/layers/reconfort_sen2cor")
  expect_identical(.reconfort_racine(.reconfort_racine("/p/layers/reconfort", "theia"), "theia"),
                   "/p/layers/reconfort_theia")
})

test_that("cache de bandes Sen2Cor de RECONFORT : le cache commun `sentinel2_sen2cor` (M4)", {
  expect_identical(.reconfort_s2_cache_source("/p/cache/layers/reconfort"),
                   "/p/cache/layers/sentinel2_sen2cor")
  expect_identical(.reconfort_s2_cache_source("/p/cache/layers/reconfort_theia/"),
                   "/p/cache/layers/sentinel2_sen2cor")
  expect_identical(.reconfort_s2_cache_source("/p/cache"), "/p/cache/layers/sentinel2_sen2cor")
  d <- withr::local_tempdir()
  expect_identical(.reconfort_s2_cache_source(d), file.path(d, "s2_bands_sen2cor"))
  dir.create(file.path(d, "layers", "sentinel2"), recursive = TRUE)
  expect_identical(.reconfort_s2_cache_source(d), file.path(d, "layers", "sentinel2_sen2cor"))
})

# --- Migration ---------------------------------------------------------------

test_that("migration : sans suffixe -> _sen2cor, bandes comprises ; rien n'est supprime", {
  actif()
  L <- nouveau_projet()
  touch(L, "sentinel2", "S2A_x", "B04.tif")
  touch(L, "fordead", "zone_1", "dieback_mask_a.tif")
  j <- s2_migrer_dossiers_source(L)
  expect_true(all(j$action == "renomme"))
  expect_true(file.exists(file.path(L, "sentinel2_sen2cor", "S2A_x", "B04.tif")))
  expect_true(file.exists(file.path(L, "fordead_sen2cor", "zone_1", "dieback_mask_a.tif")))
  expect_false(dir.exists(file.path(L, "sentinel2")))
  expect_true(file.exists(file.path(L, ".migration_source_s2.json")))
})

test_that("migration : la source lue dans les resultats prime (FORDEAD _theia -> _sen2cor, ICD)", {
  actif()
  L <- nouveau_projet()
  touch(L, "fordead_theia", "zone_1", "dieback_mask_a.tif")
  ecrire_json(list(source_s2 = "sen2cor"),
              file.path(L, "fordead_theia", "zone_1", "model_1", "run_meta.json"))
  touch(L, "fordead_theia", "zone_2", "dieback_mask_b.tif")   # source illisible -> theia
  touch(L, "icd", "zone_3", "essence.tif")
  ecrire_json(list(source_s2 = "theia"), file.path(L, "icd", "zone_3", "meta.json"))
  j <- s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(L, "fordead_sen2cor", "zone_1", "dieback_mask_a.tif")))
  expect_true(file.exists(file.path(L, "fordead_theia", "zone_2", "dieback_mask_b.tif")))
  expect_true(file.exists(file.path(L, "icd_theia", "zone_3", "essence.tif")))
  expect_false(dir.exists(file.path(L, "icd")))
  expect_true(all(c("source", "action", "de", "vers", "dossier", "detail") %in% names(j)))
})

test_that("migration : `_theia` sans rien a lire reste `_theia`", {
  actif()
  L <- nouveau_projet()
  touch(L, "sentinel2_theia", "S", "B04.tif")
  touch(L, "icd_theia", "zone_1", "essence.tif")
  j <- s2_migrer_dossiers_source(L)
  expect_true(all(j$action == "conforme"))
  expect_true(dir.exists(file.path(L, "icd_theia")))
})

test_that("migration FAST : source_fast, sinon sen2cor", {
  actif()
  L <- nouveau_projet()
  touch(L, "fast_raster", "zone_1", "fast_NDVI.tif")
  touch(L, "fast", "zone_1", "fast_alert_a.tif")
  s2_migrer_dossiers_source(L, source_fast = "theia")
  expect_true(file.exists(file.path(L, "fast_raster_theia", "zone_1", "fast_NDVI.tif")))
  expect_true(file.exists(file.path(L, "fast_theia", "zone_1", "fast_alert_a.tif")))
  L2 <- nouveau_projet()
  touch(L2, "fast", "zone_1", "fast_alert_a.tif")
  s2_migrer_dossiers_source(L2)
  expect_true(dir.exists(file.path(L2, "fast_sen2cor", "zone_1")))
  expect_error(s2_migrer_dossiers_source(L2, source_fast = "x"),
               class = "nemeton_s2_source_invalide")
})

test_that("migration FAST : le tag source_s2 du COG prime sur source_fast", {
  actif()
  skip_if_not_installed("terra")
  L <- nouveau_projet()
  f <- file.path(L, "fast_raster", "zone_1", "fast_NDVI.tif")
  dir.create(dirname(f), recursive = TRUE)
  r <- terra::rast(nrows = 2, ncols = 2, vals = 1:4)
  terra::metags(r) <- c(source_s2 = "theia")
  terra::writeRaster(r, f)
  s2_migrer_dossiers_source(L, source_fast = "sen2cor")
  expect_true(file.exists(file.path(L, "fast_raster_theia", "zone_1", "fast_NDVI.tif")))
})

test_that("migration RECONFORT : sans source -> reconfort_theia ; acquisition sen2cor -> reconfort_sen2cor", {
  actif()
  L <- nouveau_projet()
  touch(L, "reconfort", "zone_4", "reconfort_mask_a.tif")
  s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(L, "reconfort_theia", "zone_4", "reconfort_mask_a.tif")))

  L2 <- nouveau_projet()
  touch(L2, "reconfort", "zone_4", "reconfort_mask_a.tif")
  ecrire_json(list(run_id = "a", s2_year = 2024, acquisition = "sen2cor"),
              file.path(chemin_final(file.path(L2, "reconfort"), 4), "run_meta.json"))
  s2_migrer_dossiers_source(L2)
  expect_true(file.exists(file.path(L2, "reconfort_sen2cor", "zone_4", "reconfort_mask_a.tif")))
})

test_that("migration RECONFORT : le contenu commun suit la source de chaque run (M3)", {
  actif()
  L <- nouveau_projet()
  rec <- file.path(L, "reconfort")
  touch(rec, "zone_4", "reconfort_mask_a.tif")
  touch(rec, "zone_5", "reconfort_mask_b.tif")
  # run THEIA (source absente de run_meta -> theia) et run Sen2Cor
  ecrire_json(list(run_id = "a", s2_year = 2024, acquisition = "fenetre"),
              file.path(chemin_final(rec, 4), "run_meta.json"))
  ecrire_json(list(run_id = "b", s2_year = 2024, source_s2 = "sen2cor"),
              file.path(chemin_final(rec, 5), "run_meta.json"))
  touch(rec, "reconfort", "sharkrf", "m.rds")
  touch(rec, "s2_bands", "S", "B04.tif")
  # run interrompu : le sous-dossier `sen2cor/` dit la voie ; un autre n'a rien
  touch(rec, "reconfort", "run_z6_S22024", "sen2cor", "scene.tif")
  touch(rec, "reconfort", "run_z7_S22024", "dossier_vide.txt")
  avant <- empreinte(L)
  j <- s2_migrer_dossiers_source(L)
  expect_identical(avant, empreinte(L))                       # rien de perdu
  ex <- function(...) file.exists(file.path(L, ...))
  expect_true(ex("reconfort_theia", "zone_4", "reconfort_mask_a.tif"))
  expect_true(ex("reconfort_theia", "reconfort", "run_z4_S22024", "results"))
  expect_true(ex("reconfort_sen2cor", "zone_5", "reconfort_mask_b.tif"))
  expect_true(ex("reconfort_sen2cor", "reconfort", "run_z5_S22024", "results"))
  expect_true(ex("reconfort_sen2cor", "reconfort", "sharkrf", "m.rds"))
  expect_true(ex("sentinel2_sen2cor", "S", "B04.tif"))                 # bandes : cache commun
  expect_true(ex("reconfort_sen2cor", "reconfort", "run_z6_S22024", "sen2cor", "scene.tif"))
  # source inconnue : rien n'est deplace, c'est signale
  expect_true(ex("reconfort", "reconfort", "run_z7_S22024", "dossier_vide.txt"))
  expect_true("inconnu" %in% j$action)
  expect_false(any(j$action %in% c("echec", "conflit", "occupe", "lien")))
  expect_true(ex(".migration_source_s2.json"))               # `inconnu` ne bloque pas le marqueur
})

test_that("migration : zones de sources differentes -> chacune dans son dossier", {
  actif()
  L <- nouveau_projet()
  touch(L, "icd", "zone_1", "essence.tif")
  touch(L, "icd", "zone_2", "essence.tif")
  ecrire_json(list(source_s2 = "theia"), file.path(L, "icd", "zone_2", "meta.json"))
  s2_migrer_dossiers_source(L)
  expect_true(dir.exists(file.path(L, "icd_sen2cor", "zone_1")))
  expect_true(dir.exists(file.path(L, "icd_theia", "zone_2")))
})

test_that("migration RECONFORT : copies de <cache>/zone_<id> sous reconfort_<source>", {
  actif()
  L <- nouveau_projet()
  touch(dirname(L), "zone_9", "reconfort_mask_a.tif")
  s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(dirname(L), "reconfort_theia", "zone_9", "reconfort_mask_a.tif")))
})

test_that("migration : conflit -> fusion sans collision, collision signalee, ancien laisse, pas de marqueur (M8)", {
  actif()
  L <- nouveau_projet()
  touch(L, "fordead", "zone_1", "ancien.tif")
  touch(L, "fordead", "zone_2", "ancien.tif")
  touch(L, "fordead_sen2cor", "zone_2", "nouveau.tif")
  avant <- empreinte(L)
  j <- s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(L, "fordead_sen2cor", "zone_1", "ancien.tif")))
  expect_true("conflit" %in% j$action)
  expect_true(file.exists(file.path(L, "fordead", "zone_2", "ancien.tif")))
  expect_true(file.exists(file.path(L, "fordead_sen2cor", "zone_2", "nouveau.tif")))
  expect_identical(avant, empreinte(L))
  expect_false(file.exists(file.path(L, ".migration_source_s2.json")))   # pas fait
  # l'appel suivant reprend : le conflit est toujours la, le reste est conforme
  j2 <- s2_migrer_dossiers_source(L)
  expect_true("conflit" %in% j2$action)
})

test_that("migration : second appel sans effet, refaire = TRUE la rejoue", {
  actif()
  L <- nouveau_projet()
  touch(L, "sentinel2", "S", "B04.tif")
  s2_migrer_dossiers_source(L)
  avant <- sort(list.files(L, recursive = TRUE, all.files = TRUE))
  j2 <- s2_migrer_dossiers_source(L)
  expect_equal(nrow(j2), 0L)
  expect_true(attr(j2, "deja_fait"))
  expect_identical(sort(list.files(L, recursive = TRUE, all.files = TRUE)), avant)
  touch(L, "icd", "zone_1", "essence.tif")
  expect_equal(nrow(s2_migrer_dossiers_source(L)), 0L)
  expect_gt(nrow(s2_migrer_dossiers_source(L, refaire = TRUE)), 0L)
  expect_error(s2_migrer_dossiers_source(file.path(L, "absent")))
})

test_that("migration sur un arbre mixte : le nombre de fichiers et leur contenu sont conserves", {
  actif()
  L <- nouveau_projet()
  touch(L, "sentinel2", "S2A_a", "B04.tif"); touch(L, "sentinel2", "S2A_a", "B08.tif")
  touch(L, "sentinel2_theia", "S2B_b", "B04.tif")
  touch(L, "fordead", "zone_1", "a.tif"); touch(L, "fordead_theia", "zone_2", "b.tif")
  touch(L, "icd", "zone_3", "essence.tif")
  touch(L, "fast", "zone_1", "m.tif"); touch(L, "fast_raster", "zone_1", "r.tif")
  touch(L, "reconfort", "zone_4", "r.tif"); touch(L, "reconfort", "reconfort", "sharkrf", "m.rds")
  touch(dirname(L), "zone_8", "c.tif")
  touch(L, "mnt", "dem.tif")                                 # hors source : ne bouge pas
  avant <- empreinte(dirname(L))
  n_avant <- length(list.files(dirname(L), recursive = TRUE, all.files = TRUE))
  s2_migrer_dossiers_source(L)
  expect_identical(empreinte(dirname(L)), avant)
  expect_equal(length(list.files(dirname(L), recursive = TRUE, all.files = TRUE)), n_avant + 1L)  # le marqueur
  expect_true(file.exists(file.path(L, "mnt", "dem.tif")))
})

test_that("migration : un lien symbolique est renomme lui-meme, sa cible n'est jamais videe (B1)", {
  actif()
  skip_on_os("windows")
  L <- nouveau_projet()
  partage <- withr::local_tempdir()
  touch(partage, "S2A_x", "B04.tif"); touch(partage, "S2A_y", "B04.tif")
  avant <- empreinte(partage)
  # (i) `sentinel2` -> cache partage, pas de cible : le lien est renomme
  file.symlink(partage, file.path(L, "sentinel2"))
  j <- s2_migrer_dossiers_source(L)
  expect_identical(j$action, "renomme")
  expect_true(est_lien(file.path(L, "sentinel2_sen2cor")))
  expect_false(file.exists(file.path(L, "sentinel2")) || est_lien(file.path(L, "sentinel2")))
  expect_identical(empreinte(partage), avant)
  # (ii) la cible existe : refus `lien`, aucun fichier ne bouge, pas de marqueur
  L2 <- nouveau_projet()
  file.symlink(partage, file.path(L2, "sentinel2"))
  dir.create(file.path(L2, "sentinel2_sen2cor"))
  j2 <- s2_migrer_dossiers_source(L2)
  expect_identical(j2$action, "lien")
  expect_identical(empreinte(partage), avant)
  expect_length(list.files(file.path(L2, "sentinel2_sen2cor")), 0L)
  expect_false(file.exists(file.path(L2, ".migration_source_s2.json")))
  # (iii) la cible `_sen2cor` est elle-meme un lien : on ne fusionne pas dedans
  L3 <- nouveau_projet()
  touch(L3, "fordead", "zone_1", "a.tif")
  vide <- withr::local_tempdir()
  file.symlink(vide, file.path(L3, "fordead_sen2cor"))
  j3 <- s2_migrer_dossiers_source(L3)
  expect_identical(j3$action, "lien")
  expect_length(list.files(vide), 0L)
  expect_true(file.exists(file.path(L3, "fordead", "zone_1", "a.tif")))
  # (iv) un dossier-lien dont les zones ont des sources differentes n'est pas eclate
  L4 <- nouveau_projet()
  cible <- withr::local_tempdir()
  touch(cible, "zone_1", "essence.tif"); touch(cible, "zone_2", "essence.tif")
  ecrire_json(list(source_s2 = "theia"), file.path(cible, "zone_2", "meta.json"))
  avant4 <- empreinte(cible)
  file.symlink(cible, file.path(L4, "icd"))
  j4 <- s2_migrer_dossiers_source(L4)
  expect_identical(j4$action, "lien")
  expect_identical(empreinte(cible), avant4)
  expect_true(dir.exists(file.path(cible, "zone_1")) && dir.exists(file.path(cible, "zone_2")))
})

test_that("migration : un renommage qui echoue laisse tout en place, sans marqueur (echec, M8)", {
  actif()
  L <- nouveau_projet()
  touch(L, "sentinel2", "S", "B04.tif")
  touch(L, "fordead", "zone_1", "a.tif")
  avant <- empreinte(L)
  testthat::local_mocked_bindings(.migration_deplacer = function(de, vers) FALSE,
                                  .package = "nemeton")
  j <- s2_migrer_dossiers_source(L)
  expect_true(all(j$action == "echec"))
  expect_identical(empreinte(L), avant)
  expect_true(dir.exists(file.path(L, "sentinel2")))
  expect_false(file.exists(file.path(L, ".migration_source_s2.json")))
  testthat::local_mocked_bindings(.migration_deplacer = function(de, vers) {
    dir.create(dirname(vers), recursive = TRUE, showWarnings = FALSE)
    isTRUE(file.rename(de, vers))
  }, .package = "nemeton")
  j2 <- s2_migrer_dossiers_source(L)                 # reprend ce qui reste
  expect_true(all(j2$action == "renomme"))
  expect_true(file.exists(file.path(L, ".migration_source_s2.json")))
  expect_identical(empreinte(L), avant)
})

test_that("migration : un verrou vivant ou un fichier temporaire fait sauter le dossier (occupe, M7)", {
  actif()
  skip_on_os("windows")
  L <- nouveau_projet()
  rec <- file.path(L, "reconfort")
  touch(rec, "zone_4", "r.tif")
  ecrire_json(list(run_id = "a", s2_year = 2024), file.path(chemin_final(rec, 4), "run_meta.json"))
  writeLines(as.character(Sys.getpid()), file.path(rec, "reconfort", "run_z4_S22024", ".lock"))
  touch(L, "sentinel2", "S", "B04.tif")
  touch(L, "icd", "zone_1", ".tmp_essence.tif")
  touch(L, "fordead", "zone_1", "a.tif")
  avant <- empreinte(L)
  j <- s2_migrer_dossiers_source(L)
  expect_identical(sort(j$action[j$action == "occupe"]), c("occupe", "occupe"))
  expect_true(dir.exists(file.path(L, "reconfort")))                 # verrou vivant
  expect_true(dir.exists(file.path(L, "icd")))                        # temporaire
  expect_true(dir.exists(file.path(L, "sentinel2_sen2cor")))          # le reste migre
  expect_true(dir.exists(file.path(L, "fordead_sen2cor")))
  expect_identical(empreinte(L), avant)
  expect_false(file.exists(file.path(L, ".migration_source_s2.json")))
  # le verrou tombe : l'appel suivant migre ce qui reste
  unlink(file.path(rec, "reconfort", "run_z4_S22024", ".lock"))
  unlink(file.path(L, "icd", "zone_1", ".tmp_essence.tif"))
  j2 <- s2_migrer_dossiers_source(L)
  expect_false("occupe" %in% j2$action)
  expect_true(dir.exists(file.path(L, "icd_sen2cor")))
  expect_true(file.exists(file.path(L, ".migration_source_s2.json")))
  # un verrou d'un processus mort ne retient rien
  L2 <- nouveau_projet()
  touch(L2, "reconfort", "zone_4", "r.tif")
  ecrire_json(list(run_id = "a", s2_year = 2024),
              file.path(chemin_final(file.path(L2, "reconfort"), 4), "run_meta.json"))
  writeLines("2147483646", file.path(L2, "reconfort", "reconfort", "run_z4_S22024", ".lock"))
  j3 <- s2_migrer_dossiers_source(L2)
  expect_false("occupe" %in% j3$action)
})

# --- Resultat RECONFORT existant ---------------------------------------------

test_that("reconfort_resultat_existant : dernier run, filtre annee et source, repli ancien", {
  actif()
  cache <- withr::local_tempdir()
  expect_null(reconfort_resultat_existant(cache, 7, 2024))
  expect_null(reconfort_resultat_existant(file.path(cache, "absent"), 7, 2024))
  ecrire_json(list(run_id = "20261101T100000", zone_id = 7, s2_year = 2024,
                   source_s2 = "theia"),
              file.path(cache, "reconfort_theia", "zone_7", "reconfort_run_20261101T100000.json"))
  ecrire_json(list(run_id = "20261120T100000", zone_id = 7, s2_year = 2024,
                   source_s2 = "sen2cor"),
              file.path(cache, "reconfort_sen2cor", "zone_7", "reconfort_run_20261120T100000.json"))
  ecrire_json(list(run_id = "20261125T100000", zone_id = 7, s2_year = 2023,
                   source_s2 = "theia"),
              file.path(cache, "reconfort_theia", "zone_7", "reconfort_run_20261125T100000.json"))
  r <- reconfort_resultat_existant(cache, 7, 2024)
  expect_identical(r$run_id, "20261120T100000")
  expect_identical(r$source, "sen2cor")
  expect_s3_class(r$date, "POSIXct")
  expect_identical(reconfort_resultat_existant(cache, 7, 2024, "theia")$run_id, "20261101T100000")
  expect_null(reconfort_resultat_existant(cache, 8, 2024))
  expect_null(reconfort_resultat_existant(cache, 7, 2022))
  expect_error(reconfort_resultat_existant(cache, 7, 2024, "x"),
               class = "nemeton_s2_source_invalide")
  # run_meta.json historique, sans source : theia
  ecrire_json(list(run_id = "20261001T100000", s2_year = 2025, zone_id = 7),
              file.path(chemin_final(cache, 7, 2025), "run_meta.json"))
  r2 <- reconfort_resultat_existant(cache, 7, 2025)
  expect_identical(r2$source, "theia")
  # identifiant de zone entier, sans notation scientifique (m11)
  ecrire_json(list(run_id = "20261120T100000", zone_id = 100000, s2_year = 2024, source_s2 = "theia"),
              file.path(cache, "reconfort_theia", "zone_100000", "reconfort_run_20261120T100000.json"))
  expect_identical(reconfort_resultat_existant(cache, 100000, 2024)$run_id, "20261120T100000")
})

# --- Lecteurs RECONFORT ------------------------------------------------------

test_that("reconfort_cache_manifest lit reconfort_<source>/zone_<id>, avec l'ancien emplacement en repli", {
  actif()
  cache <- withr::local_tempdir()
  touch(cache, "zone_5", "reconfort_mask_20260101T000000.tif")        # ancien
  m_old <- reconfort_cache_manifest(cache, 5)
  expect_equal(nrow(m_old), 1L)
  expect_null(attr(m_old, "source_s2"))
  touch(cache, "reconfort_sen2cor", "zone_5", "reconfort_mask_20261101T000000.tif")
  m_new <- reconfort_cache_manifest(cache, 5, source_s2 = "sen2cor")
  expect_match(m_new$path, "reconfort_sen2cor", fixed = TRUE)
  expect_identical(attr(m_new, "source_s2"), "sen2cor")
  # source sans dossier : repli sur l'ancien
  m_th <- reconfort_cache_manifest(cache, 5, source_s2 = "theia")
  expect_match(m_th$path, "zone_5/reconfort_mask_20260101", fixed = TRUE)
  expect_error(reconfort_cache_manifest(cache, 5, source_s2 = "x"),
               class = "nemeton_s2_source_invalide")
  # zone_id numerique grand : `zone_100000`, pas `zone_1e+05` (m11)
  touch(cache, "reconfort_theia", "zone_100000", "reconfort_mask_20261101T000000.tif")
  expect_equal(nrow(reconfort_cache_manifest(cache, 100000, source_s2 = "theia")), 1L)
})

test_that("reconfort_cache_manifest sans source : la source par defaut (THEIA), l'ancien, puis l'autre ; la source du run est rendue (M9)", {
  actif()
  cache <- withr::local_tempdir()
  touch(cache, "reconfort_sen2cor", "zone_5", "reconfort_mask_20261101T000000.tif")
  m <- reconfort_cache_manifest(cache, 5)
  expect_equal(nrow(m), 1L)
  expect_identical(attr(m, "source_s2"), "sen2cor")        # seule source presente : en dernier recours
  touch(cache, "zone_5", "reconfort_mask_20260101T000000.tif")
  m2 <- reconfort_cache_manifest(cache, 5)
  expect_match(m2$path, "/zone_5/reconfort_mask_20260101", fixed = TRUE)   # l'ancien avant l'autre source
  touch(cache, "reconfort_theia", "zone_5", "reconfort_mask_20260501T000000.tif")
  m3 <- reconfort_cache_manifest(cache, 5)
  expect_match(m3$path, "reconfort_theia", fixed = TRUE)                    # le defaut d'abord
  expect_identical(attr(m3, "source_s2"), "theia")
})

test_that("reconfort_cache_manifest(run_id = X) cherche X dans tous les dossiers de source (M1)", {
  actif()
  cache <- withr::local_tempdir()
  f_th <- final_avec(file.path(cache, "reconfort_theia"), 7, "20261101T100000", "theia")
  f_sc <- final_avec(file.path(cache, "reconfort_sen2cor"), 7, "20261120T100000", "sen2cor")
  Sys.setFileTime(file.path(f_th, "run_meta.json"), Sys.time())        # theia est le plus recent
  Sys.setFileTime(file.path(f_sc, "run_meta.json"), Sys.time() - 3600)
  m_x <- reconfort_cache_manifest(cache, 7, run_id = "20261120T100000")
  expect_gt(nrow(m_x), 0L)
  expect_true(all(startsWith(m_x$path, f_sc)))
  expect_identical(attr(m_x, "source_s2"), "sen2cor")
  m_y <- reconfort_cache_manifest(cache, 7, run_id = "20261101T100000")
  expect_true(all(startsWith(m_y$path, f_th)))
  expect_equal(nrow(reconfort_cache_manifest(cache, 7, run_id = "20200101T000000")), 0L)
  # sans run_id : le defaut (THEIA) d'abord
  m0 <- reconfort_cache_manifest(cache, 7)
  expect_true(all(startsWith(m0$path, f_th)))
})

test_that("apres un repli de voie, un final/ qui contredit la source demandee est ecarte (M2)", {
  actif()
  cache <- withr::local_tempdir()
  # le dossier de travail de la source prevue (THEIA) porte un final/ SEN2COR ;
  # sa copie est dans le dossier de la source effective
  f_prevu <- final_avec(file.path(cache, "reconfort_theia"), 7, "20261120T100000", "sen2cor")
  f_eff <- final_avec(file.path(cache, "reconfort_sen2cor"), 7, "20261120T100000", "sen2cor")
  expect_equal(nrow(reconfort_cache_manifest(cache, 7, source_s2 = "theia")), 0L)
  m_sc <- reconfort_cache_manifest(cache, 7, source_s2 = "sen2cor")
  expect_true(all(startsWith(m_sc$path, f_eff)))
  m_nul <- reconfort_cache_manifest(cache, 7)
  expect_true(all(startsWith(m_nul$path, f_eff)))
  expect_identical(attr(m_nul, "source_s2"), "sen2cor")
  # et le resultat existant n'est vu qu'une fois, avec la bonne source
  r <- reconfort_resultat_existant(cache, 7, 2024)
  expect_identical(r$source, "sen2cor")
  expect_match(r$dossier, "reconfort_sen2cor", fixed = TRUE)
  expect_null(reconfort_resultat_existant(cache, 7, 2024, "theia"))
})

test_that("read_reconfort_alert_mask lit le dossier de la source", {
  actif()
  skip_if_not_installed("terra")
  cache <- withr::local_tempdir()
  f <- file.path(cache, "reconfort_theia", "zone_3", "reconfort_mask_a.tif")
  dir.create(dirname(f), recursive = TRUE)
  terra::writeRaster(terra::rast(nrows = 2, ncols = 2, vals = 1:4), f)
  expect_s4_class(read_reconfort_alert_mask(NULL, 3, cache_dir = cache,
                                            apply_zone_mask = FALSE), "SpatRaster")
  expect_null(read_reconfort_alert_mask(NULL, 3, cache_dir = cache, source_s2 = "sen2cor",
                                        apply_zone_mask = FALSE))
})

# --- Amendement n 3 ----------------------------------------------------------

# Projet dont `layers/reconfort` a ete migre vers `reconfort_theia` : le
# `cache_dir` d'origine n'existe plus.
projet_reconfort_migre <- function(env = parent.frame()) {
  L <- nouveau_projet(env)
  rec <- file.path(L, "reconfort")
  skip_if_terra_write_broken()
  r <- terra::rast(nrows = 2, ncols = 2, vals = 1:4)
  dir.create(file.path(rec, "zone_1", "run_20250101T000000"), recursive = TRUE)
  terra::writeRaster(r, file.path(rec, "zone_1", "reconfort_mask_20250101T000000.tif"))
  ecrire_json(list(run_id = "20250101T000000", s2_year = 2025, source_s2 = "theia"),
              file.path(rec, "zone_1", "reconfort_run_20250101T000000.json"))
  list(L = L, rec = rec)
}

test_that("les lecteurs RECONFORT cherchent dans reconfort_<source> quand layers/reconfort a disparu (bloquant)", {
  actif()
  skip_if_not_installed("terra")
  p <- projet_reconfort_migre()
  j <- s2_migrer_dossiers_source(p$L)
  expect_identical(j$action, "renomme")
  expect_false(dir.exists(p$rec))
  expect_gt(nrow(reconfort_cache_manifest(p$rec, 1)), 0L)
  expect_s4_class(read_reconfort_alert_mask(NULL, 1, cache_dir = p$rec,
                                            apply_zone_mask = FALSE), "SpatRaster")
  expect_s4_class(read_reconfort_alert_mask(NULL, 1, cache_dir = p$rec, source_s2 = "theia",
                                            apply_zone_mask = FALSE), "SpatRaster")
  # projet migre (marqueur) : la source demandee manque, l'autre est servie,
  # etiquetee (mission 124)
  m_repli <- read_reconfort_alert_mask(NULL, 1, cache_dir = p$rec, source_s2 = "sen2cor",
                                       apply_zone_mask = FALSE)
  expect_identical(attr(m_repli, "source_s2"), "theia")
  expect_true(attr(m_repli, "source_s2_repli"))
  expect_match(.locate_reconfort_features_bundle(p$rec, 1), "reconfort_theia", fixed = TRUE)
  r <- reconfort_resultat_existant(p$rec, 1, 2025)
  expect_identical(r$run_id, "20250101T000000")
  expect_identical(r$source, "theia")
  # un run lance interrupteur allume : `cache_dir` n'a jamais existe
  cache <- file.path(withr::local_tempdir(), "layers", "reconfort")
  ecrire_json(list(run_id = "20260101T000000", s2_year = 2025, source_s2 = "sen2cor"),
              file.path(dirname(cache), "reconfort_sen2cor", "zone_2", "reconfort_run_20260101T000000.json"))
  expect_identical(reconfort_resultat_existant(cache, 2, 2025)$source, "sen2cor")
  expect_null(reconfort_resultat_existant(cache, 2, 2025, "theia"))
  # interrupteur eteint : rien ne change, un dossier absent donne NULL
  withr::local_options(nemeton.dossiers_par_source = FALSE)
  expect_null(reconfort_resultat_existant(cache, 2, 2025))
  expect_null(read_reconfort_alert_mask(NULL, 1, cache_dir = p$rec, apply_zone_mask = FALSE))
  expect_null(.locate_reconfort_features_bundle(p$rec, 1))
})

test_that(".reconfort_racine est idempotente et ne retire le suffixe que d'un dossier reconfort", {
  d <- file.path(tempdir(), "layers", "reconfort")
  expect_identical(.reconfort_racine(d, "theia"), paste0(d, "_theia"))
  expect_identical(.reconfort_racine(paste0(d, "_theia"), "theia"), paste0(d, "_theia"))
  expect_identical(.reconfort_racine(paste0(d, "_theia"), "sen2cor"), paste0(d, "_sen2cor"))
  expect_identical(.reconfort_racine(paste0(d, "/"), "theia"), paste0(d, "_theia"))
  # un dossier projet suffixe n'est pas une racine RECONFORT
  p <- file.path(tempdir(), "projet_theia")
  expect_identical(.reconfort_racine(p, "sen2cor"), file.path(p, "reconfort_sen2cor"))
})

test_that("lecteurs FORDEAD : source_s2, source par defaut, ancien en repli, dossier d'origine disparu (M9 bis)", {
  actif()
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  L <- nouveau_projet()
  cree <- function(dossier, zone = 1L, run = "20190101T120000") {
    md <- file.path(L, dossier, sprintf("zone_%d", zone), sprintf("model_%s", run))
    dir.create(md, recursive = TRUE)
    r <- terra::rast(nrows = 4, ncols = 5, xmin = 0, xmax = 50, ymin = 0, ymax = 40, crs = "EPSG:2154")
    terra::values(r) <- as.numeric(seq_len(20))
    terra::writeRaster(r, file.path(md, "first_anomaly.tif"))
    terra::writeRaster(r, file.path(dirname(md), sprintf("dieback_mask_%s.tif", run)))
    md
  }
  d <- file.path(L, "fordead")
  # ancien seul : lu, avec ou sans source
  cree("fordead")
  expect_s4_class(read_fordead_dieback_mask(NULL, 1L, cache_dir = d, apply_zone_mask = FALSE), "SpatRaster")
  expect_s4_class(read_fordead_layer(NULL, 1L, "first_anomaly", cache_dir = d, apply_zone_mask = FALSE,
                                     source_s2 = "theia"), "SpatRaster")
  # migration : `fordead` disparait, `fordead_sen2cor` existe
  s2_migrer_dossiers_source(L)
  expect_false(dir.exists(d))
  expect_s4_class(read_fordead_dieback_mask(NULL, 1L, cache_dir = d, apply_zone_mask = FALSE), "SpatRaster")
  expect_s4_class(read_fordead_dieback_mask(NULL, 1L, cache_dir = d, apply_zone_mask = FALSE,
                                            source_s2 = "sen2cor"), "SpatRaster")
  # projet migre (marqueur) : THEIA manque, Sen2Cor est servi, etiquete (mission 124)
  m_repli <- read_fordead_dieback_mask(NULL, 1L, cache_dir = d, apply_zone_mask = FALSE,
                                       source_s2 = "theia")
  expect_identical(attr(m_repli, "source_s2"), "sen2cor")
  expect_true(attr(m_repli, "source_s2_repli"))
  expect_match(.locate_fordead_model_bundle(d, 1L), "fordead_sen2cor", fixed = TRUE)
  expect_match(.locate_fordead_model_bundle(d, 1L, source_s2 = "sen2cor"), "fordead_sen2cor", fixed = TRUE)
  expect_null(.locate_fordead_model_bundle(d, 1L, source_s2 = "theia"))
  expect_s4_class(read_fordead_layer(NULL, 1L, "first_anomaly", cache_dir = d,
                                     apply_zone_mask = FALSE), "SpatRaster")
  expect_error(read_fordead_layer(NULL, 1L, "first_anomaly", cache_dir = d, source_s2 = "x"),
               class = "nemeton_s2_source_invalide")
  # interrupteur eteint : le dossier donne est lu tel quel, source_s2 est sans effet
  withr::local_options(nemeton.dossiers_par_source = FALSE)
  expect_null(read_fordead_dieback_mask(NULL, 1L, cache_dir = d, apply_zone_mask = FALSE,
                                        source_s2 = "sen2cor"))
  expect_s4_class(read_fordead_dieback_mask(NULL, 1L, cache_dir = file.path(L, "fordead_sen2cor"),
                                            apply_zone_mask = FALSE, source_s2 = "theia"), "SpatRaster")
})

test_that("lecteurs ICD : source_s2, source par defaut, dossier d'origine disparu (M9 bis)", {
  actif()
  skip_if_not_installed("terra")
  skip_if_terra_write_broken()
  L <- nouveau_projet()
  zd <- file.path(L, "icd", "zone_5")
  dir.create(file.path(zd, "annuel"), recursive = TRUE)
  r <- terra::rast(nrows = 2, ncols = 2, vals = 1:4)
  names(r) <- "niveau"
  terra::writeRaster(r, file.path(zd, "annuel", "2023.tif"))
  ecrire_json(list(source_s2 = "sen2cor", annees = 2023), file.path(zd, "meta.json"))
  d <- file.path(L, "icd")
  expect_s4_class(read_icd_raster(5L, 2023L, d, "niveau"), "SpatRaster")
  s2_migrer_dossiers_source(L)
  expect_false(dir.exists(d))
  expect_s4_class(read_icd_raster(5L, 2023L, d, "niveau"), "SpatRaster")
  expect_s4_class(read_icd_raster(5L, 2023L, d, "niveau", source_s2 = "sen2cor"), "SpatRaster")
  expect_null(read_icd_raster(5L, 2023L, d, "niveau", source_s2 = "theia"))
  expect_null(read_icd_pixel_series(5L, c(0, 0), 4326, d, source_s2 = "theia"))
  expect_error(read_icd_raster(5L, 2023L, d, source_s2 = "x"), class = "nemeton_s2_source_invalide")
  withr::local_options(nemeton.dossiers_par_source = FALSE)
  expect_null(read_icd_raster(5L, 2023L, d, "niveau", source_s2 = "sen2cor"))
})

test_that("migration : un fichier .tmp du cache de bandes rend le dossier occupe (M7 bis)", {
  actif()
  L <- nouveau_projet()
  touch(L, "sentinel2", "S", "B04.tif.tmp")
  touch(L, "fordead", "zone_1", "a.tif")
  avant <- empreinte(L)
  j <- s2_migrer_dossiers_source(L)
  expect_identical(j$action[j$dossier == "sentinel2"], "occupe")
  expect_true(dir.exists(file.path(L, "sentinel2")))
  expect_true(dir.exists(file.path(L, "fordead_sen2cor")))
  expect_identical(empreinte(L), avant)
  expect_false(file.exists(file.path(L, ".migration_source_s2.json")))
  unlink(file.path(L, "sentinel2", "S", "B04.tif.tmp"))
  j2 <- s2_migrer_dossiers_source(L)
  expect_true(dir.exists(file.path(L, "sentinel2_sen2cor")))
  expect_true(file.exists(file.path(L, ".migration_source_s2.json")))
})

test_that("migration : un lien est inspecte par sa cible (.lock vivant, .tmp), sans jamais deplacer la cible (M7 bis)", {
  actif()
  skip_on_os("windows")
  # `.tmp` dans la cible d'un lien `sentinel2`
  L <- nouveau_projet()
  ext <- withr::local_tempdir()
  touch(ext, "S", "B04.tif.tmp")
  file.symlink(ext, file.path(L, "sentinel2"))
  avant <- empreinte(ext)
  j <- s2_migrer_dossiers_source(L)
  expect_identical(j$action, "occupe")
  expect_true(est_lien(file.path(L, "sentinel2")))
  expect_identical(empreinte(ext), avant)
  # verrou vivant dans la cible d'un lien `reconfort`
  L2 <- nouveau_projet()
  ext2 <- withr::local_tempdir()
  w <- file.path(ext2, "reconfort", "run_z1_S22025")
  dir.create(w, recursive = TRUE)
  writeLines(as.character(Sys.getpid()), file.path(w, ".lock"))
  file.symlink(ext2, file.path(L2, "reconfort"))
  j2 <- s2_migrer_dossiers_source(L2)
  expect_true(all(j2$action == "occupe"))
  expect_true(est_lien(file.path(L2, "reconfort")))
  expect_true(file.exists(file.path(w, ".lock")))
  expect_false(file.exists(file.path(L2, ".migration_source_s2.json")))
})

test_that("migration : les bandes de RECONFORT sont fusionnees dans sentinel2_sen2cor sans ecraser (decision de Pascal)", {
  actif()
  L <- nouveau_projet()
  rec <- file.path(L, "reconfort")
  touch(rec, "zone_4", "r.tif")
  ecrire_json(list(run_id = "a", s2_year = 2024, source_s2 = "sen2cor"),
              file.path(chemin_final(rec, 4), "run_meta.json"))
  # `s2_bands` : une scene nouvelle, une scene deja dans le cache commun
  touch(rec, "s2_bands", "S_nouvelle", "B04.tif")
  f_old <- touch(rec, "s2_bands", "S_commune", "B04.tif")
  writeLines("ancienne", f_old)
  f_new <- touch(L, "sentinel2_sen2cor", "S_commune", "B04.tif")
  writeLines("en place", f_new)
  touch(rec, "s2_bands_sen2cor", "S_autre", "B08.tif")
  n_avant <- length(list.files(dirname(L), recursive = TRUE, all.files = TRUE))
  j <- s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(L, "sentinel2_sen2cor", "S_nouvelle", "B04.tif")))
  expect_true(file.exists(file.path(L, "sentinel2_sen2cor", "S_autre", "B08.tif")))
  expect_identical(readLines(f_new), "en place")                         # la version en place est gardee
  expect_identical(readLines(f_old), "ancienne")                         # l'ancienne reste, signalee
  cf <- j[j$action == "conflit", ]
  expect_equal(nrow(cf), 1L)
  expect_match(cf$de, "S_commune", fixed = TRUE)
  expect_false(file.exists(file.path(L, ".migration_source_s2.json")))   # un conflit : pas de marqueur
  expect_equal(length(list.files(dirname(L), recursive = TRUE, all.files = TRUE)), n_avant)
  expect_false(dir.exists(file.path(L, "reconfort_sen2cor", "s2_bands_sen2cor")))
})

test_that("migration : les run_z... du cache <projet>/cache vont dans reconfort_<s>/reconfort/ comme les nouveaux runs", {
  actif()
  L <- nouveau_projet()
  rec <- file.path(dirname(L), "reconfort")             # <cache>/reconfort : cache_dir = <cache>
  touch(rec, "run_z6_S22024", "sen2cor", "scene.tif")
  touch(rec, "sharkrf", "m.rds")
  j <- s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(dirname(L), "reconfort_sen2cor", "reconfort",
                                    "run_z6_S22024", "sen2cor", "scene.tif")))
  expect_true(file.exists(file.path(dirname(L), "reconfort_sen2cor", "reconfort", "sharkrf", "m.rds")))
  expect_false(any(j$action %in% c("echec", "conflit", "occupe", "lien")))
})

# --- Mission 117 : disposition du projet, doublons de bandes, fast_alert_mask ----

test_that("s2_disposition_projet : par_source si le marqueur existe, sinon ancienne", {
  actif()
  L <- nouveau_projet()
  touch(L, "fast", "zone_1", "fast_alert_a.tif")
  expect_identical(s2_disposition_projet(L), "ancienne")
  expect_identical(s2_disposition_projet(paste0(L, "/")), "ancienne")
  s2_migrer_dossiers_source(L)
  expect_true(file.exists(file.path(L, ".migration_source_s2.json")))
  expect_identical(s2_disposition_projet(L), "par_source")
  # le marqueur seul fait foi : un dossier suffixe sans marqueur reste ancienne
  L2 <- nouveau_projet()
  dir.create(file.path(L2, "fordead_sen2cor"))
  expect_identical(s2_disposition_projet(L2), "ancienne")
  expect_error(s2_disposition_projet(NA_character_))
})

# Projet avec une scene de bandes RECONFORT deja dans le cache commun.
projet_bandes <- function(identiques, env = parent.frame()) {
  L <- nouveau_projet(env)
  rec <- file.path(L, "reconfort")
  touch(rec, "zone_4", "r.tif")
  ecrire_json(list(run_id = "a", s2_year = 2024, source_s2 = "sen2cor"),
              file.path(chemin_final(rec, 4), "run_meta.json"))
  f_old <- touch(rec, "s2_bands", "S_commune", "B04.tif")
  f_new <- touch(L, "sentinel2_sen2cor", "S_commune", "B04.tif")
  writeLines("contenu", f_old)
  writeLines(if (identiques) "contenu" else "different", f_new)
  L
}

test_that("migration : des bandes deja presentes et identiques sont un doublon, le marqueur est pose", {
  actif()
  L <- projet_bandes(TRUE)
  j <- s2_migrer_dossiers_source(L)
  d <- j[j$action == "doublon", ]
  expect_equal(nrow(d), 1L)
  expect_match(d$de, "S_commune", fixed = TRUE)
  expect_false("conflit" %in% j$action)
  expect_true(file.exists(file.path(L, "reconfort", "s2_bands", "S_commune", "B04.tif")))  # rien de supprime
  expect_true(file.exists(file.path(L, "sentinel2_sen2cor", "S_commune", "B04.tif")))
  expect_identical(s2_disposition_projet(L), "par_source")
})

test_that("migration : des bandes differentes restent un conflit, sans marqueur", {
  actif()
  L <- projet_bandes(FALSE)
  j <- s2_migrer_dossiers_source(L)
  expect_true("conflit" %in% j$action)
  expect_false("doublon" %in% j$action)
  expect_identical(s2_disposition_projet(L), "ancienne")
})

test_that("migration : fast_alert_mask devient fast_alert_mask_<source>, source_fast lue, sen2cor par defaut", {
  actif()
  L <- nouveau_projet()
  touch(L, "fast_alert_mask", "zone_1", "fast_alert_a.tif")
  j <- s2_migrer_dossiers_source(L, source_fast = "theia")
  expect_true(file.exists(file.path(L, "fast_alert_mask_theia", "zone_1", "fast_alert_a.tif")))
  expect_false(dir.exists(file.path(L, "fast_alert_mask")))
  expect_true("renomme" %in% j$action)
  expect_identical(s2_disposition_projet(L), "par_source")
  L2 <- nouveau_projet()
  touch(L2, "fast_alert_mask", "zone_1", "fast_alert_a.tif")
  s2_migrer_dossiers_source(L2)
  expect_true(dir.exists(file.path(L2, "fast_alert_mask_sen2cor", "zone_1")))
  # memes protections : une cible existante avec le meme fichier est un conflit
  L3 <- nouveau_projet()
  touch(L3, "fast_alert_mask", "zone_1", "fast_alert_a.tif")
  touch(L3, "fast_alert_mask_sen2cor", "zone_1", "fast_alert_a.tif")
  j3 <- s2_migrer_dossiers_source(L3)
  expect_true("conflit" %in% j3$action)
  expect_identical(s2_disposition_projet(L3), "ancienne")
})

test_that("interrupteur eteint : la migration refuse sans force et ne change rien (117)", {
  withr::local_options(nemeton.dossiers_par_source = FALSE)
  L <- projet_bandes(TRUE)
  touch(L, "fast_alert_mask", "zone_1", "a.tif")
  avant <- list.files(L, recursive = TRUE, all.files = TRUE)
  expect_error(s2_migrer_dossiers_source(L), class = "nemeton_s2_dossiers_desactives")
  expect_identical(list.files(L, recursive = TRUE, all.files = TRUE), avant)
  expect_identical(s2_disposition_projet(L), "ancienne")
})
