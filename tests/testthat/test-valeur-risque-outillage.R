# Spec 076 (mission 166) : outillage des jeux d'essai — le paquet ecrit respecte son propre schema.
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

test_that("outillage : l'en-tete de chaque CSV egale la liste des champs de son schema, dans l'ordre", {
  skip_if_not_installed("jsonlite")
  dir <- vr_paquet(list(vr_recette("autres_produits", "2023-01-01", 100, ug = "U1",
                                   id = "20000000-0000-4000-8000-000000000001"),
                        vr_depense("honoraires", "2023-02-01", 40)),
                   prelevements = vr_lot("L1", id_flux = "20000000-0000-4000-8000-000000000001"))
  d <- jsonlite::read_json(file.path(dir, "datapackage.json"))
  expect_length(d$resources, 3L)
  for (r in d$resources) {
    attendu <- vapply(r$schema$fields, function(f) f$name, character(1))
    entete <- names(utils::read.csv(file.path(dir, r$path), nrows = 1, check.names = FALSE))
    expect_identical(entete, attendu, info = r$name)
  }
  expect_length(vr_noms_champs("flux"), 17L)
  # cles etrangeres declarees (contrat § 1)
  fk <- function(res) unlist(lapply(res$schema$foreignKeys, function(k) paste(k$fields, k$reference$resource)))
  expect_true(all(c("id_flux flux", "ug_uuid correspondance_ugf") %in% fk(d$resources[[2]])))
  expect_true("ug_uuid correspondance_ugf" %in% fk(d$resources[[1]]))
})

test_that("outillage : les colonnes ajoutees expres vont a la fin de flux.csv", {
  skip_if_not_installed("jsonlite")
  dir <- vr_paquet(vr_depense("honoraires", "2023-02-01", 40), colonnes_en_plus = list(tiers = "M. X"))
  entete <- names(utils::read.csv(file.path(dir, "flux.csv"), nrows = 1, check.names = FALSE))
  expect_identical(entete, c(vr_noms_champs("flux"), "tiers"))
})
