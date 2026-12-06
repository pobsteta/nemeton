# Mission 188 : un dossier par methode dans `cache/layers`. Sans reseau, sans IOTA2.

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
actif <- function(env = parent.frame()) {
  withr::local_options(nemeton.dossiers_par_source = TRUE, .local_envir = env)
}
# Projet aux noms d'avant, tel que constate chez Pascal, marqueur 108 pose.
faux_projet <- function(env = parent.frame()) {
  L <- nouveau_projet(env)
  for (d in c("fast_alert_sen2cor", "fast_alert_theia", "fast_alert_mask_sen2cor",
              "fordead_theia", "icd_sen2cor", "icd_theia", "reconfort_theia",
              "reconfort_sen2cor", "sentinel2_theia", "fast_sampling")) {
    touch(L, d, "zone_1", "a.tif")
  }
  touch(L, "reconfort", "oso_broadleaf_zone_1.tif")
  touch(L, "reconfort", "output_zone_1", "r.json")
  writeLines("{}", file.path(L, ".migration_source_s2.json"))
  L
}
empreinte <- function(d) {
  f <- list.files(d, recursive = TRUE, all.files = TRUE, full.names = TRUE)
  f <- f[!basename(f) %in% c(".migration_source_s2.json", ".migration_methode.json",
                             ".migration_methode_journal.json")]
  f <- f[file.exists(f) & !dir.exists(f)]
  sort(unname(tools::md5sum(f)))
}

# --- 1. s2_dossier_methode ---------------------------------------------------

test_that("s2_dossier_methode : chemins par methode et par source", {
  expect_equal(s2_dossier_methode("/p/L", "fordead", "theia"), "/p/L/fordead/theia")
  expect_equal(s2_dossier_methode("/p/L/", "icd", "sen2cor"), "/p/L/icd/sen2cor")
  expect_equal(s2_dossier_methode("/p/L", "reconfort"), "/p/L/reconfort")
  expect_equal(s2_dossier_methode("/p/L", "reconfort", "theia"), "/p/L/reconfort/theia")
  expect_equal(s2_dossier_methode("/p/L", "fast", "theia", sous = "alert"),
               "/p/L/fast/alert_theia")
  expect_equal(s2_dossier_methode("/p/L", "fast", "sen2cor", sous = "alert_mask"),
               "/p/L/fast/alert_mask_sen2cor")
  expect_equal(s2_dossier_methode("/p/L", "fast"), "/p/L/fast")
})

test_that("s2_dossier_methode : erreurs typees", {
  expect_error(s2_dossier_methode("/p/L", "autre", "theia"),
               class = "nemeton_s2_methode_invalide")
  expect_error(s2_dossier_methode("/p/L", "fast", "theia"),
               class = "nemeton_s2_methode_invalide")
  expect_error(s2_dossier_methode("/p/L", "fast", "theia", sous = "x"),
               class = "nemeton_s2_methode_invalide")
  expect_error(s2_dossier_methode("/p/L", "fordead", "lune"),
               class = "nemeton_s2_source_invalide")
})

# --- 2. Traducteur -----------------------------------------------------------

test_that("traducteur : interrupteur eteint ou sans marqueur, rien ne change", {
  L <- nouveau_projet()
  withr::local_options(nemeton.dossiers_par_source = NULL)
  expect_equal(.s2_chemin_methode(file.path(L, "fordead_theia")), file.path(L, "fordead_theia"))
  actif()
  expect_equal(.s2_chemin_methode(file.path(L, "fordead_theia")), file.path(L, "fordead_theia"))
  expect_equal(.s2_dossier_si_source(file.path(L, "fordead"), "theia"),
               file.path(L, "fordead_theia"))
})

test_that("traducteur : avec le marqueur 188, noms a plat -> par methode", {
  actif()
  L <- nouveau_projet()
  writeLines("{}", file.path(L, ".migration_methode.json"))
  t <- function(n) .s2_chemin_methode(file.path(L, n))
  expect_equal(t("fordead_sen2cor"), file.path(L, "fordead", "sen2cor"))
  expect_equal(t("fast_alert_mask_theia"), file.path(L, "fast", "alert_mask_theia"))
  expect_equal(t("fast_alert_theia"), file.path(L, "fast", "alert_theia"))
  expect_equal(t("fast_theia"), file.path(L, "fast", "mask_theia"))
  expect_equal(t("fast_raster_theia"), file.path(L, "fast", "raster_theia"))
  expect_equal(t("reconfort_theia"), file.path(L, "reconfort", "theia"))
  expect_equal(t("sentinel2_theia"), file.path(L, "sentinel2_theia"))
  expect_equal(t("fast_sampling"), file.path(L, "fast_sampling"))
  # idempotent
  expect_equal(.s2_chemin_methode(file.path(L, "fordead", "theia")),
               file.path(L, "fordead", "theia"))
  # ecriture : la source est appliquee puis traduite
  expect_equal(.s2_dossier_si_source(file.path(L, "fast_alert_mask"), "sen2cor"),
               file.path(L, "fast", "alert_mask_sen2cor"))
  expect_equal(.s2_dossier_si_source(file.path(L, "fordead_theia"), "sen2cor"),
               file.path(L, "fordead", "sen2cor"))
  expect_equal(.s2_dossier_frere(file.path(L, "sentinel2_theia"), "fordead"),
               file.path(L, "fordead", "theia"))
  expect_equal(.s2_dossier_frere(file.path(L, "sentinel2_theia"), "fast_raster"),
               file.path(L, "fast", "raster_theia"))
})

test_that("traducteur : demi-migre, le nouveau dossier existant est ecrit sans marqueur", {
  actif()
  L <- nouveau_projet()
  dir.create(file.path(L, "fordead", "theia"), recursive = TRUE)
  expect_equal(.s2_dossier_si_source(file.path(L, "fordead"), "theia"),
               file.path(L, "fordead", "theia"))
  expect_equal(.s2_dossier_si_source(file.path(L, "fordead"), "sen2cor"),
               file.path(L, "fordead_sen2cor"))
})

# --- 3. Detection de la source par le chemin ---------------------------------

test_that("source du dossier, sans suffixe, projet par source : deux dispositions", {
  actif()
  L <- nouveau_projet()
  expect_equal(.s2_source_du_dossier(file.path(L, "fordead", "theia")), "theia")
  expect_equal(.s2_source_du_dossier(file.path(L, "fast", "alert_sen2cor")), "sen2cor")
  expect_equal(.s2_source_du_dossier(file.path(L, "fordead_theia")), "theia")
  expect_null(.s2_source_du_dossier("/p/theia"))          # parent non methode
  expect_null(.s2_source_du_dossier(file.path(L, "fordead")))
  expect_equal(.s2_sans_suffixe(file.path(L, "icd", "theia")), file.path(L, "icd"))
  expect_equal(.s2_sans_suffixe("/p/theia"), "/p/theia")
  writeLines("{}", file.path(L, ".migration_source_s2.json"))
  expect_true(.s2_projet_par_source(file.path(L, "fast", "alert_theia")))
  expect_true(.s2_projet_par_source(file.path(L, "fordead", "theia")))
})

test_that(".reconfort_source_du_chemin : deux dispositions, premiere occurrence", {
  expect_equal(.reconfort_source_du_chemin("/L/reconfort_theia/zone_1"), "theia")
  expect_equal(.reconfort_source_du_chemin("/L/reconfort/sen2cor/zone_1"), "sen2cor")
  expect_equal(.reconfort_source_du_chemin("/L/reconfort/theia/x/reconfort_sen2cor"), "theia")
  expect_equal(.reconfort_source_du_chemin("C:\\L\\reconfort\\theia\\z"), "theia")
  expect_true(is.na(.reconfort_source_du_chemin("/L/reconfort/run_z1_S22024/sen2cor/x")))
  expect_true(is.na(.reconfort_source_du_chemin("/L/reconfort/oso.tif")))
})

test_that("RECONFORT : racine et cache de bandes dans la nouvelle disposition", {
  actif()
  L <- nouveau_projet()
  writeLines("{}", file.path(L, ".migration_methode.json"))
  expect_equal(.reconfort_racine(file.path(L, "reconfort"), "theia"),
               file.path(L, "reconfort", "theia"))
  expect_equal(.reconfort_racine(file.path(L, "reconfort", "theia"), "sen2cor"),
               file.path(L, "reconfort", "sen2cor"))
  expect_equal(.reconfort_racine(file.path(L, "reconfort_theia"), "theia"),
               file.path(L, "reconfort", "theia"))
  expect_equal(.reconfort_s2_cache_source(file.path(L, "reconfort", "sen2cor")),
               file.path(L, "sentinel2_sen2cor"))
  expect_equal(.reconfort_s2_cache_source(file.path(L, "reconfort_theia")),
               file.path(L, "sentinel2_sen2cor"))
})

# --- Lecture : nouveau, a plat, ancien ---------------------------------------

test_that("lecture : le nouvel emplacement, puis le nom a plat, puis l'ancien", {
  actif()
  L <- nouveau_projet()
  writeLines("{}", file.path(L, ".migration_methode.json"))
  d <- file.path(L, "fordead")
  dir.create(file.path(L, "fordead_theia"))
  expect_equal(.s2_dossier_lecture(d, "theia", "fordead"), file.path(L, "fordead_theia"))
  dir.create(file.path(L, "fordead", "theia"), recursive = TRUE)
  expect_equal(.s2_dossier_lecture(d, "theia", "fordead"), file.path(L, "fordead", "theia"))
  expect_equal(.s2_dossier_lecture(file.path(L, "fordead_theia"), NULL, "fordead"),
               file.path(L, "fordead", "theia"))
  c <- .s2_dossiers_candidats(d, "theia", "fordead")
  expect_equal(c[[1]]$dossier, file.path(L, "fordead", "theia"))
  expect_equal(c[[2]]$dossier, file.path(L, "fordead_theia"))
  expect_equal(c[[1]]$source, "theia")
  expect_true(.s2_est_repli("sen2cor", "theia"))
})

test_that("RECONFORT : racines de lecture, nouvelle puis nom a plat restant", {
  actif()
  L <- nouveau_projet()
  writeLines("{}", file.path(L, ".migration_methode.json"))
  cd <- file.path(L, "reconfort")
  expect_equal(unname(.reconfort_racines_lecture(cd, "theia")),
               c(file.path(L, "reconfort", "theia"), cd))
  dir.create(file.path(L, "reconfort_theia"))
  r <- .reconfort_racines_lecture(cd, "theia")
  expect_equal(unname(r), c(file.path(L, "reconfort", "theia"),
                            file.path(L, "reconfort_theia"), cd))
  expect_equal(names(r), c("theia", "theia", ""))
})

# --- 6. Migration -------------------------------------------------------------

test_that("migration : tout est deplace, sans copie, communs de reconfort/ restes", {
  actif()
  L <- faux_projet()
  avant <- empreinte(L)
  inode <- file.info(file.path(L, "reconfort_theia", "zone_1", "a.tif"))$inode
  j <- s2_migrer_dossiers_methode(L)
  expect_false(attr(j, "deja_fait"))
  expect_true(all(j$action == "renomme"))
  expect_equal(empreinte(L), avant)                       # rien perdu ni cree
  for (n in c("fast_alert_sen2cor", "fast_alert_theia", "fast_alert_mask_sen2cor",
              "fordead_theia", "icd_sen2cor", "icd_theia", "reconfort_theia",
              "reconfort_sen2cor")) {
    expect_false(dir.exists(file.path(L, n)), info = n)
  }
  expect_true(dir.exists(file.path(L, "fast", "alert_theia", "zone_1")))
  expect_true(dir.exists(file.path(L, "fast", "alert_mask_sen2cor", "zone_1")))
  expect_true(dir.exists(file.path(L, "fordead", "theia", "zone_1")))
  expect_true(dir.exists(file.path(L, "icd", "sen2cor", "zone_1")))
  expect_true(file.exists(file.path(L, "reconfort", "theia", "zone_1", "a.tif")))
  expect_equal(file.info(file.path(L, "reconfort", "theia", "zone_1", "a.tif"))$inode, inode)
  # fichiers communs et bandes brutes ne bougent pas
  expect_true(file.exists(file.path(L, "reconfort", "oso_broadleaf_zone_1.tif")))
  expect_true(file.exists(file.path(L, "reconfort", "output_zone_1", "r.json")))
  expect_true(dir.exists(file.path(L, "sentinel2_theia")))
  expect_true(dir.exists(file.path(L, "fast_sampling")))
  expect_true(file.exists(file.path(L, ".migration_methode.json")))
  expect_true(file.exists(file.path(L, ".migration_methode_journal.json")))
  expect_equal(s2_disposition_methode(L), "par_methode")
  expect_equal(s2_disposition_projet(L), "par_source")
})

test_that("migration : idempotente, et la 108 ne retravaille pas le projet", {
  actif()
  L <- faux_projet()
  s2_migrer_dossiers_methode(L)
  j <- s2_migrer_dossiers_methode(L)
  expect_true(attr(j, "deja_fait"))
  expect_equal(nrow(j), 0L)
  avant <- empreinte(L)
  j108 <- s2_migrer_dossiers_source(L, refaire = TRUE)
  expect_true(attr(j108, "deja_fait"))
  expect_equal(empreinte(L), avant)
  expect_true(dir.exists(file.path(L, "reconfort", "theia")))
})

test_that("migration : prerequis (marqueur 108, interrupteur)", {
  L <- nouveau_projet()
  withr::local_options(nemeton.dossiers_par_source = NULL)
  expect_error(s2_migrer_dossiers_methode(L), class = "nemeton_s2_dossiers_desactives")
  expect_error(s2_migrer_dossiers_methode(L, force = TRUE),
               class = "nemeton_s2_migration_source_requise")
  writeLines("{}", file.path(L, ".migration_source_s2.json"))
  j <- s2_migrer_dossiers_methode(L, force = TRUE)    # projet neuf : plan vide
  expect_equal(nrow(j), 0L)
  expect_equal(s2_disposition_methode(L), "par_methode")
})

test_that("migration : reprise apres interruption simulee", {
  actif()
  L <- faux_projet()
  # coupure apres le renommage : debut sans fin, `de` absent, `vers` present
  vers <- file.path(L, "fordead", "theia")
  dir.create(dirname(vers), recursive = TRUE)
  file.rename(file.path(L, "fordead_theia"), vers)
  writeLines(jsonlite::toJSON(list(etape = "debut", dossier = "fordead_theia",
                                   de = file.path(L, "fordead_theia"), vers = vers,
                                   source = "theia"), auto_unbox = TRUE),
             file.path(L, ".migration_methode_journal.json"))
  j <- s2_migrer_dossiers_methode(L)
  expect_true(any(j$action == "renomme" & grepl("resumed", j$detail)))
  expect_true(file.exists(file.path(L, ".migration_methode.json")))
  expect_true(dir.exists(file.path(L, "icd", "theia")))
})

test_that("migration : fusion sans collision, conflit, dossier vide retire", {
  actif()
  L <- faux_projet()
  touch(L, "fordead", "theia", "zone_2", "b.tif")        # cible deja la, autre enfant
  j <- s2_migrer_dossiers_methode(L)
  expect_true("fusionne" %in% j$action)
  expect_false(dir.exists(file.path(L, "fordead_theia")))  # vide : retire
  expect_true(file.exists(file.path(L, "fordead", "theia", "zone_1", "a.tif")))
  expect_true(file.exists(file.path(L, "fordead", "theia", "zone_2", "b.tif")))

  L2 <- faux_projet()
  touch(L2, "icd", "theia", "zone_1", "autre.tif")        # collision sur zone_1
  j2 <- s2_migrer_dossiers_methode(L2)
  expect_true("conflit" %in% j2$action)
  expect_true(dir.exists(file.path(L2, "icd_theia", "zone_1")))   # ancien garde, non vide
  expect_true(file.exists(file.path(L2, "icd", "theia", "zone_1", "autre.tif")))
  expect_false(file.exists(file.path(L2, ".migration_methode.json")))
})

test_that("migration : occupe (verrou, tmp), lien, echec", {
  actif()
  L <- faux_projet()
  writeLines(as.character(Sys.getpid()), file.path(L, "reconfort_theia", ".lock"))
  touch(L, "icd_theia", "zone_1", "x.tmp")
  j <- s2_migrer_dossiers_methode(L)
  expect_equal(sum(j$action == "occupe"), 2L)
  expect_true(dir.exists(file.path(L, "reconfort_theia")))
  expect_false(file.exists(file.path(L, ".migration_methode.json")))
  expect_true(dir.exists(file.path(L, "fordead", "theia")))   # le reste est passe

  L2 <- faux_projet()
  testthat::local_mocked_bindings(.migration_deplacer = function(de, vers) FALSE)
  j2 <- s2_migrer_dossiers_methode(L2)
  expect_true(all(j2$action == "echec"))
  expect_true(dir.exists(file.path(L2, "fordead_theia")))
  expect_false(file.exists(file.path(L2, ".migration_methode.json")))
})

test_that("migration : un lien est renomme lui-meme, jamais fusionne", {
  skip_on_os("windows")
  actif()
  L <- nouveau_projet()
  writeLines("{}", file.path(L, ".migration_source_s2.json"))
  cible <- withr::local_tempdir()
  touch(cible, "zone_1", "a.tif")
  file.symlink(cible, file.path(L, "fordead_theia"))
  j <- s2_migrer_dossiers_methode(L)
  expect_equal(j$action, "renomme")
  expect_true(nzchar(Sys.readlink(file.path(L, "fordead", "theia"))))
  expect_true(file.exists(file.path(cible, "zone_1", "a.tif")))
  # un lien dont la cible existe deja : lien, rien de fusionne
  L2 <- nouveau_projet()
  writeLines("{}", file.path(L2, ".migration_source_s2.json"))
  file.symlink(cible, file.path(L2, "icd_theia"))
  dir.create(file.path(L2, "icd", "theia"), recursive = TRUE)
  j2 <- s2_migrer_dossiers_methode(L2)
  expect_equal(j2$action, "lien")
})

test_that("migration : reconfort_<s> du dossier cache du projet", {
  actif()
  L <- nouveau_projet()
  writeLines("{}", file.path(L, ".migration_source_s2.json"))
  touch(dirname(L), "reconfort_sen2cor", "zone_3", "z.tif")
  j <- s2_migrer_dossiers_methode(L)
  expect_equal(j$action, "renomme")
  expect_true(file.exists(file.path(dirname(L), "reconfort", "sen2cor", "zone_3", "z.tif")))
})

# --- 12. Ecriture et lecture de bout en bout apres migration -------------------

test_that("apres migration, les lecteurs trouvent le nouvel emplacement", {
  actif()
  L <- faux_projet()
  s2_migrer_dossiers_methode(L)
  # un appelant (app actuelle) passe encore le nom a plat : il est traduit
  expect_equal(.s2_dossier_lecture(file.path(L, "fordead_theia"), NULL, "fordead"),
               file.path(L, "fordead", "theia"))
  expect_equal(.s2_dossier_si_source(file.path(L, "fast_alert_mask"), "sen2cor"),
               file.path(L, "fast", "alert_mask_sen2cor"))
  expect_true(dir.exists(.s2_dossier_si_source(file.path(L, "icd"), "theia")))
  expect_true(.s2_projet_par_source(file.path(L, "icd", "theia")))
})

# --- 13. prune_orphan_zone_caches ----------------------------------------------

test_that("prune_orphan_zone_caches : voit les dossiers de zones imbriques", {
  skip_if_not_installed("DBI")
  actif()
  L <- faux_projet()
  s2_migrer_dossiers_methode(L)
  testthat::local_mocked_bindings(
    .assert_db_pkgs = function() invisible(TRUE),
    .db_get_query = function(con, sql, ...) data.frame(id = 99L))
  res <- prune_orphan_zone_caches(NULL, L, dry_run = TRUE)
  chemins <- sub(paste0(L, "/"), "", res$path, fixed = TRUE)
  expect_true("fordead/theia/zone_1" %in% chemins)
  expect_true("fast/alert_theia/zone_1" %in% chemins)
  expect_false(any(grepl("^reconfort", chemins)))
})

# --- B1 : liens symboliques recrees en absolu ----------------------------------

test_that("migration : lien relatif recree en absolu, cible absente en echec", {
  skip_on_os("windows")
  actif()
  L <- nouveau_projet()
  writeLines("{}", file.path(L, ".migration_source_s2.json"))
  touch(L, "ailleurs", "zone_1", "a.tif")
  # relatif : resolu depuis l'ancien emplacement
  file.symlink("ailleurs", file.path(L, "fordead_theia"))
  # absolu
  cible <- withr::local_tempdir()
  touch(cible, "zone_1", "b.tif")
  file.symlink(cible, file.path(L, "icd_theia"))
  j <- s2_migrer_dossiers_methode(L)
  expect_true(all(j$action == "renomme"))
  expect_true(all(grepl("absolute", j$detail)))
  expect_true(file.exists(file.path(L, "fordead", "theia", "zone_1", "a.tif")))
  expect_equal(Sys.readlink(file.path(L, "fordead", "theia")),
               normalizePath(file.path(L, "ailleurs")))
  expect_true(startsWith(Sys.readlink(file.path(L, "icd", "theia")), "/"))
  expect_true(file.exists(file.path(L, "icd", "theia", "zone_1", "b.tif")))
  expect_true(is.na(Sys.readlink(file.path(L, "fordead_theia"))) ||
                !nzchar(Sys.readlink(file.path(L, "fordead_theia"))))
  expect_false(file.exists(file.path(L, "fordead_theia")))
  expect_true(file.exists(file.path(cible, "zone_1", "b.tif")))   # cible intacte
  expect_true(file.exists(file.path(L, ".migration_methode.json")))
})

test_that("migration : lien a cible absente, rien retire, pas de marqueur", {
  skip_on_os("windows")
  actif()
  L <- nouveau_projet()
  writeLines("{}", file.path(L, ".migration_source_s2.json"))
  file.symlink("introuvable", file.path(L, "fordead_theia"))
  j <- s2_migrer_dossiers_methode(L)
  expect_equal(j$action, "lien")
  expect_match(j$detail, "not found")
  expect_equal(Sys.readlink(file.path(L, "fordead_theia")), "introuvable")
  expect_false(file.exists(file.path(L, "fordead", "theia")))
  expect_false(file.exists(file.path(L, ".migration_methode.json")))
})

# --- Reprise, refaire, journal -------------------------------------------------

test_that("reprise : `de` encore present, le deplacement est rejoue", {
  actif()
  L <- faux_projet()
  writeLines(jsonlite::toJSON(list(etape = "debut", dossier = "fordead_theia",
                                   de = file.path(L, "fordead_theia"),
                                   vers = file.path(L, "fordead", "theia"),
                                   source = "theia"), auto_unbox = TRUE),
             file.path(L, ".migration_methode_journal.json"))
  j <- s2_migrer_dossiers_methode(L)
  expect_false(any(grepl("resumed", j$detail)))
  expect_true(file.exists(file.path(L, "fordead", "theia", "zone_1", "a.tif")))
  expect_false(dir.exists(file.path(L, "fordead_theia")))
  expect_true(file.exists(file.path(L, ".migration_methode.json")))
})

test_that("reprise : une ligne orpheline rapprochee n'est signalee qu'une fois", {
  actif()
  L <- faux_projet()
  vers <- file.path(L, "fordead", "theia")
  dir.create(dirname(vers), recursive = TRUE)
  file.rename(file.path(L, "fordead_theia"), vers)
  fj <- file.path(L, ".migration_methode_journal.json")
  writeLines(jsonlite::toJSON(list(etape = "debut", dossier = "fordead_theia",
                                   de = file.path(L, "fordead_theia"), vers = vers,
                                   source = "theia"), auto_unbox = TRUE), fj)
  expect_equal(nrow(.migration_journal_repris(fj)), 1L)
  expect_equal(nrow(.migration_journal_repris(fj)), 0L)
  s2_migrer_dossiers_methode(L)
  j <- s2_migrer_dossiers_methode(L, refaire = TRUE)
  expect_false(any(grepl("resumed", j$detail)))
})

test_that("`refaire = TRUE` sur la 188 : sans effet sur un projet deja migre", {
  actif()
  L <- faux_projet()
  s2_migrer_dossiers_methode(L)
  avant <- empreinte(L)
  j <- s2_migrer_dossiers_methode(L, refaire = TRUE)
  expect_equal(nrow(j), 0L)
  expect_equal(empreinte(L), avant)
  expect_true(dir.exists(file.path(L, "fordead", "theia", "zone_1")))
  expect_true(file.exists(file.path(L, ".migration_methode.json")))
})

# --- .s2_dossier_frere depuis un chemin imbrique ------------------------------

test_that(".s2_dossier_frere : frere a la racine <L> meme depuis un chemin imbrique", {
  actif()
  L <- nouveau_projet()
  writeLines("{}", file.path(L, ".migration_methode.json"))
  expect_equal(.s2_dossier_frere(file.path(L, "fordead", "theia"), "icd"),
               file.path(L, "icd", "theia"))
  expect_equal(.s2_dossier_frere(file.path(L, "fast", "alert_sen2cor"), "fast_raster"),
               file.path(L, "fast", "raster_sen2cor"))
  expect_equal(.s2_dossier_frere(file.path(L, "icd", "sen2cor"), "sentinel2"),
               file.path(L, "sentinel2_sen2cor"))
  expect_equal(.s2_dossier_frere(file.path(L, "sentinel2_theia"), "fordead"),
               file.path(L, "fordead", "theia"))
})

# --- 12 : vrais lecteurs, avant et apres migration -----------------------------

# Faux resultats lisibles par les vrais lecteurs, aux anciens noms.
faux_resultats <- function(L) {
  r <- terra::rast(nrows = 2, ncols = 2, vals = 1:4, crs = "EPSG:2154",
                   xmin = 0, xmax = 20, ymin = 0, ymax = 20)
  ecrire <- function(f, x = r) {
    dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
    terra::writeRaster(x, f, overwrite = TRUE)
  }
  ri <- r; names(ri) <- "niveau"
  ecrire(file.path(L, "icd_sen2cor", "zone_1", "annuel", "2024.tif"), ri)
  ecrire(file.path(L, "fordead_theia", "zone_1", "model_r1", "first_anomaly.tif"))
  ecrire(file.path(L, "fast_alert_mask_theia", "zone_1", "fast_alert_r1.tif"))
  f <- file.path(L, "reconfort_theia", "zone_1", "reconfort_run_r1.json")
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  writeLines(jsonlite::toJSON(list(run_id = "r1", s2_year = 2024, source_s2 = "theia"),
                              auto_unbox = TRUE), f)
}
lire_tout <- function(L) {
  list(
    icd = read_icd_raster(1, 2024, file.path(L, "icd"), source_s2 = "sen2cor"),
    fordead = read_fordead_layer(NULL, 1, "first_anomaly", cache_dir = file.path(L, "fordead"),
                                 apply_zone_mask = FALSE, source_s2 = "theia"),
    fast = read_fast_alert_mask(NULL, 1, cache_dir = file.path(L, "fast_alert_mask"),
                                apply_zone_mask = FALSE, source_s2 = "theia"),
    reconfort = reconfort_resultat_existant(file.path(L, "reconfort"), 1, 2024, "theia"))
}

test_that("lecteurs reels : anciens emplacements sans migration, nouveaux apres", {
  skip_if_not_installed("terra")
  actif()
  L <- faux_projet()
  faux_resultats(L)
  avant <- lire_tout(L)
  v_avant <- lapply(avant[c("fordead", "fast", "icd")], function(x) terra::values(x))
  for (n in names(avant)) expect_false(is.null(avant[[n]]), info = paste("avant", n))
  expect_equal(avant$reconfort$run_id, "r1")

  s2_migrer_dossiers_methode(L)
  expect_true(file.exists(file.path(L, "fast", "alert_mask_theia", "zone_1", "fast_alert_r1.tif")))
  expect_false(dir.exists(file.path(L, "fast_alert_mask_theia")))
  apres <- lire_tout(L)
  for (n in names(apres)) expect_false(is.null(apres[[n]]), info = paste("apres", n))
  expect_equal(terra::values(apres$fordead), v_avant$fordead)
  expect_equal(terra::values(apres$fast), v_avant$fast)
  expect_equal(terra::values(apres$icd), v_avant$icd)
  expect_equal(apres$reconfort$run_id, "r1")
  expect_equal(apres$reconfort$source, "theia")
  expect_match(apres$reconfort$dossier, "reconfort/theia/zone_1")
  # un appelant qui passe encore le nom a plat est traduit
  expect_false(is.null(read_fast_alert_mask(
    NULL, 1, cache_dir = file.path(L, "fast_alert_mask_theia"), apply_zone_mask = FALSE)))
})

# --- Anciens dossiers sans suffixe (d'avant la mission 108) -----------------------

faux_anciens <- function(env = parent.frame()) {
  L <- faux_projet(env)
  touch(L, "fast_alert", "zone_76", "fast_NDVI_count_2024.tif")
  touch(L, "fast_alert_mask", "zone_76", "fast_alert_r1.tif")
  touch(L, "fast_raster", "zone_76", "r.tif")
  touch(L, "fast", "zone_76", "m.tif")
  touch(L, "fordead", "zone_76", "model_r1", "first_anomaly.tif")
  touch(L, "icd", "zone_76", "annuel", "2024.tif")
  L
}

test_that("migration : les anciens dossiers sans suffixe vont dans la methode, sans source devinee", {
  actif()
  L <- faux_anciens()
  avant <- empreinte(L)
  j <- s2_migrer_dossiers_methode(L)
  expect_true(all(j$action == "renomme"))
  expect_equal(empreinte(L), avant)
  for (n in c("fast_alert", "fast_alert_mask", "fast_raster")) {
    expect_false(dir.exists(file.path(L, n)), info = n)
  }
  expect_true(file.exists(file.path(L, "fast", "alert", "zone_76", "fast_NDVI_count_2024.tif")))
  expect_true(file.exists(file.path(L, "fast", "alert_mask", "zone_76", "fast_alert_r1.tif")))
  expect_true(file.exists(file.path(L, "fast", "raster", "zone_76", "r.tif")))
  expect_true(file.exists(file.path(L, "fast", "mask", "zone_76", "m.tif")))
  expect_true(file.exists(file.path(L, "fordead", "ancien", "zone_76", "model_r1", "first_anomaly.tif")))
  expect_true(file.exists(file.path(L, "icd", "ancien", "zone_76", "annuel", "2024.tif")))
  # les dossiers par source, eux, sont a leur place ; reconfort/ reste la racine commune
  expect_true(dir.exists(file.path(L, "fordead", "theia", "zone_1")))
  expect_true(dir.exists(file.path(L, "fast", "alert_theia", "zone_1")))
  expect_true(file.exists(file.path(L, "reconfort", "oso_broadleaf_zone_1.tif")))
  expect_false(dir.exists(file.path(L, "reconfort", "ancien")))
  expect_true(file.exists(file.path(L, ".migration_methode.json")))
  # idempotent : un second appel ne fait rien, rien n'est remis en cause
  expect_true(attr(s2_migrer_dossiers_methode(L), "deja_fait"))
  expect_equal(nrow(s2_migrer_dossiers_methode(L, refaire = TRUE)), 0L)
  expect_equal(empreinte(L), avant)
})

test_that("migration : un projet deja migre (fast/, fordead/ racines) ne bouge pas d'ancien", {
  actif()
  L <- faux_projet()
  s2_migrer_dossiers_methode(L)
  expect_false(dir.exists(file.path(L, "fordead", "ancien")))
  expect_false(dir.exists(file.path(L, "fast", "mask")))
})

test_that("migration : collision dans un ancien dossier, conflit et pas de marqueur", {
  actif()
  L <- faux_anciens()
  touch(L, "fordead", "ancien", "zone_76", "deja.tif")
  j <- s2_migrer_dossiers_methode(L)
  expect_true("conflit" %in% j$action)
  expect_true(dir.exists(file.path(L, "fordead", "zone_76")))   # ancien garde
  expect_false(file.exists(file.path(L, ".migration_methode.json")))
})

test_that("lecteurs : anciens dossiers trouves a l'ancien puis au nouvel emplacement", {
  skip_if_not_installed("terra")
  actif()
  L <- faux_projet()
  r <- terra::rast(nrows = 2, ncols = 2, vals = 1:4, crs = "EPSG:2154",
                   xmin = 0, xmax = 20, ymin = 0, ymax = 20)
  ecrire <- function(f) {
    dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
    terra::writeRaster(r, f, overwrite = TRUE)
  }
  ecrire(file.path(L, "fast_alert_mask", "zone_76", "fast_alert_r1.tif"))
  ecrire(file.path(L, "fordead", "zone_76", "model_r1", "first_anomaly.tif"))
  lire <- function() list(
    fast = read_fast_alert_mask(NULL, 76, cache_dir = file.path(L, "fast_alert_mask"),
                                apply_zone_mask = FALSE, source_s2 = "theia"),
    fordead = read_fordead_layer(NULL, 76, "first_anomaly", cache_dir = file.path(L, "fordead"),
                                 apply_zone_mask = FALSE, source_s2 = "theia"))
  av <- lire()
  expect_false(is.null(av$fast)); expect_false(is.null(av$fordead))
  v <- lapply(av, terra::values)
  s2_migrer_dossiers_methode(L)
  expect_false(dir.exists(file.path(L, "fast_alert_mask")))
  ap <- lire()
  expect_false(is.null(ap$fast)); expect_false(is.null(ap$fordead))
  expect_equal(terra::values(ap$fast), v$fast)
  expect_equal(terra::values(ap$fordead), v$fordead)
})
