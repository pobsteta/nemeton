# Tests for reconfort_reprise_possible() (mission 132). The rule is shared with
# the skip_ingest guard of run_reconfort_dieback() (.reconfort_tuiles_sans_scene).

# Working dir with scenes for `tiles` and, optionally, a finished run.
fabrique_workdir <- function(tiles = "T31UDP", scenes = TRUE, run = NULL,
                             env = parent.frame()) {
  wd <- withr::local_tempdir(.local_envir = env)
  for (t in tiles) {
    d <- file.path(wd, "s2_download", "extracted", t)
    dir.create(d, recursive = TRUE)
    if (scenes) file.create(file.path(d, "scene.tif"))
  }
  if (!is.null(run)) {
    f <- file.path(wd, "results", sprintf("iota2_results_classif_labels-z1-S2_%s",
                                          run$s2_year), "final")
    dir.create(f, recursive = TRUE)
    jsonlite::write_json(run, file.path(f, "run_meta.json"), auto_unbox = TRUE)
  }
  wd
}
raison <- function(x) attr(x, "reason")

test_that("dossier absent, invalide ou annee invalide : FALSE avec raison", {
  r <- reconfort_reprise_possible(file.path(tempdir(), "n-existe-pas"), 2025)
  expect_false(as.logical(r)); expect_identical(raison(r), "no_workdir")
  expect_identical(raison(reconfort_reprise_possible(NULL, 2025)), "no_workdir")
  expect_identical(raison(reconfort_reprise_possible("", 2025)), "no_workdir")
  wd <- fabrique_workdir(run = list(run_id = "20251001T000000", s2_year = 2025L))
  expect_identical(raison(reconfort_reprise_possible(wd, NA)), "bad_year")
})

test_that("dossier de travail vide : pas de scene", {
  wd <- withr::local_tempdir()
  r <- reconfort_reprise_possible(wd, 2025)
  expect_false(as.logical(r)); expect_identical(raison(r), "no_scene")
})

test_that("tuile vide : FALSE, la tuile est nommee", {
  wd <- fabrique_workdir(c("T31UDP", "T31TGM"), scenes = TRUE,
                         run = list(run_id = "20251001T000000", s2_year = 2025L))
  unlink(list.files(file.path(wd, "s2_download", "extracted", "T31TGM"),
                    full.names = TRUE))
  r <- reconfort_reprise_possible(wd, 2025)
  expect_false(as.logical(r))
  expect_identical(raison(r), "empty_tile")
  expect_identical(attr(r, "tiles"), "T31TGM")
})

test_that("sans run_meta.json (ou sans run_id) : FALSE", {
  wd <- fabrique_workdir()
  expect_identical(raison(reconfort_reprise_possible(wd, 2025)), "no_run_meta")
  wd2 <- fabrique_workdir(run = list(s2_year = 2025L))   # pas de run_id
  expect_identical(raison(reconfort_reprise_possible(wd2, 2025)), "no_run_meta")
})

test_that("le dernier run d'une autre annee : FALSE ; seul le plus grand run_id compte", {
  wd <- fabrique_workdir(run = list(run_id = "20240101T000000", s2_year = 2024L))
  expect_identical(raison(reconfort_reprise_possible(wd, 2025)), "other_year")
  # Un run plus recent de 2025 a cote d'un ancien de 2024 : reprise possible.
  f <- file.path(wd, "results", "iota2_results_classif_labels-z1-S2_2025", "final")
  dir.create(f, recursive = TRUE)
  jsonlite::write_json(list(run_id = "20250601T000000", s2_year = 2025L),
                       file.path(f, "run_meta.json"), auto_unbox = TRUE)
  expect_true(reconfort_reprise_possible(wd, 2025))
  expect_identical(raison(reconfort_reprise_possible(wd, 2024)), "other_year")
})

test_that("cas favorable : TRUE, sans attribut raison", {
  wd <- fabrique_workdir(c("T31UDP", "T31TGM"),
                         run = list(run_id = "20251001T000000", s2_year = 2025L))
  r <- reconfort_reprise_possible(wd, 2025)
  expect_true(r)
  expect_null(raison(r))
  expect_true(reconfort_reprise_possible(wd, "2025"))
  expect_true(reconfort_reprise_possible(wd, 2025, tiles = "T31UDP"))
  # Une tuile attendue qui manque : refus meme si les autres sont la.
  r2 <- reconfort_reprise_possible(wd, 2025, tiles = c("T31UDP", "T30TXQ"))
  expect_false(as.logical(r2)); expect_identical(attr(r2, "tiles"), "T30TXQ")
})

test_that("source_s2 : la source du dernier run est comparee, THEIA par defaut", {
  wd <- fabrique_workdir(run = list(run_id = "20251001T000000", s2_year = 2025L))
  expect_true(reconfort_reprise_possible(wd, 2025, source_s2 = "theia"))
  expect_identical(raison(reconfort_reprise_possible(wd, 2025, source_s2 = "sen2cor")),
                   "other_source")
  wd2 <- fabrique_workdir(scenes = FALSE, tiles = character(),
                          run = list(run_id = "20251001T000000", s2_year = 2025L,
                                     acquisition = "sen2cor"))
  # Voie Sen2Cor : aucune scene extraite exigee.
  expect_true(reconfort_reprise_possible(wd2, 2025, source_s2 = "sen2cor"))
  expect_identical(raison(reconfort_reprise_possible(wd2, 2025, source_s2 = "theia")),
                   "no_scene")
  expect_error(reconfort_reprise_possible(wd, 2025, source_s2 = "autre"))
})

test_that("tiles = NULL : les tuiles du dernier run comptent, pas seulement les dossiers presents", {
  wd <- fabrique_workdir("T31UDP", run = list(run_id = "20251001T000000", s2_year = 2025L,
                                              tiles = list("T31UDP", "T31TGM")))
  r <- reconfort_reprise_possible(wd, 2025)
  expect_false(as.logical(r))
  expect_identical(raison(r), "empty_tile")
  expect_identical(attr(r, "tiles"), "T31TGM")
  # Toutes les tuiles du run presentes : TRUE.
  d <- file.path(wd, "s2_download", "extracted", "T31TGM")
  dir.create(d); file.create(file.path(d, "s.tif"))
  expect_true(reconfort_reprise_possible(wd, 2025))
  # Un run_meta sans tuiles retombe sur les dossiers presents.
  wd2 <- fabrique_workdir("T31UDP", run = list(run_id = "20251001T000000", s2_year = 2025L))
  expect_true(reconfort_reprise_possible(wd2, 2025))
})
