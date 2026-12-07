# Spec 076 (mission 168) : tests du lecteur seul, lire_paquet_flux(). Ils tournent sans
# bilan_valeur_risque() (aucun skip). Interface : fixtures/valeur_risque/INTERFACE.md
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

ID_A <- "40000000-0000-4000-8000-00000000000a"
ID_B <- "40000000-0000-4000-8000-00000000000b"
ID_C <- "40000000-0000-4000-8000-00000000000c"

flux_ok <- function() {
  rbind(vr_recette("bois_sur_pied", "2023-05-01", 1000, quantite = 10, unite = "m3", ug = "U1"),
        vr_depense("impots_fonciers", "2023-10-01", 200))
}
vente <- function(id, date = "2023-05-01", corrige_id = NA) {
  vr_recette("bois_sur_pied", date, 1000, quantite = 100, unite = "m3", essence = "CHSE",
             id = id, corrige_id = corrige_id)
}
# Modifie le descripteur d'un paquet deja ecrit.
modifier_desc <- function(dir, f) {
  chemin <- file.path(dir, "datapackage.json")
  d <- jsonlite::read_json(chemin)
  d <- f(d)
  jsonlite::write_json(d, chemin, auto_unbox = TRUE, null = "null")
  invisible(dir)
}
classe <- function(expr, cl) expect_error(expr, class = cl)

test_that("corrections : double correction, cycle et auto-correction sont des erreurs", {
  classe(lire_paquet_flux(vr_paquet(rbind(vente(ID_A), vente(ID_B, corrige_id = ID_A),
                                          vente(ID_C, corrige_id = ID_A)))),
         "nemeton_vr_contrat_correction")
  classe(lire_paquet_flux(vr_paquet(rbind(vente(ID_A, corrige_id = ID_B), vente(ID_B, corrige_id = ID_A)))),
         "nemeton_vr_contrat_correction")
  classe(lire_paquet_flux(vr_paquet(vente(ID_A, corrige_id = ID_A))), "nemeton_vr_contrat_correction")
})

test_that("corrections : une correction orpheline est un avertissement, l'entree reste", {
  expect_warning(p <- lire_paquet_flux(vr_paquet(vente(ID_B, corrige_id = ID_A))),
                 class = "nemeton_vr_contrat_correction_orpheline")
  expect_identical(p$flux$id_flux, ID_B)
  expect_length(p$ecartes, 0L)
})

test_that("corrections : chaine a <- b <- c, lot rattache a a, ecartes = a et b", {
  flux <- rbind(vente(ID_A), vente(ID_B, corrige_id = ID_A), vente(ID_C, corrige_id = ID_B))
  p <- expect_no_warning(lire_paquet_flux(vr_paquet(flux, prelevements = vr_lot("L1", volume = 100, id_flux = ID_A))))
  expect_identical(p$flux$id_flux, ID_C)
  expect_setequal(p$ecartes, c(ID_A, ID_B))
  expect_identical(p$prelevements$id_flux, ID_C)  # le lot suit l'entree courante, sans avertissement
})

test_that("reboisement_investissement (retire, contrat rev. 5) = poste inconnu de sens valide", {
  expect_warning(p <- lire_paquet_flux(vr_paquet(vr_depense("reboisement_investissement", "2023-01-01", 700))),
                 class = "nemeton_vr_contrat_poste_inconnu")
  expect_identical(p$flux$poste, "reboisement_investissement")
  # classe par son sens (depense -> autres), jamais en investissement durable
  expect_equal(.vr_classer_postes(p$flux, avertir = FALSE)$ligne, "autres")
  # sens contredit : toujours refuse comme pour tout poste inconnu de sens invalide
  expect_false("reboisement_investissement" %in% names(.vr_postes()))
  expect_identical(unname(.vr_postes()["reboisement"]), "depense")
})

test_that("poste inconnu de sens valide : avertissement, ecriture gardee", {
  expect_warning(p <- lire_paquet_flux(vr_paquet(vr_depense("poste_futur", "2023-01-01", 700))),
                 class = "nemeton_vr_contrat_poste_inconnu")
  expect_identical(p$flux$poste, "poste_futur")
  # postes dedies et autres_frais : connus, aucun avertissement
  expect_no_warning(lire_paquet_flux(vr_paquet(rbind(vr_depense("assurances", "2023-01-01", 1),
                                                     vr_depense("autres_frais", "2023-01-02", 1)))))
})

test_that("B2 : une valeur vide d'un champ required donne nemeton_vr_contrat_colonne", {
  f <- flux_ok(); f$poste[1] <- NA
  classe(lire_paquet_flux(vr_paquet(f)), "nemeton_vr_contrat_colonne")
  f <- flux_ok(); f$exercice[2] <- NA
  classe(lire_paquet_flux(vr_paquet(f)), "nemeton_vr_contrat_colonne")
  # un champ required du descripteur hors liste du contrat compte aussi
  dir <- vr_paquet(flux_ok())
  modifier_desc(dir, function(d) {
    d$resources[[1]]$schema$fields[[16]]$constraints$required <- TRUE  # libelle
    d
  })
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_colonne")
})

test_that("B3 : ndp non entier ou negatif est une erreur, jamais tronque", {
  f <- flux_ok(); f$ndp <- c(2, 1.5)
  classe(lire_paquet_flux(vr_paquet(f)), "nemeton_vr_contrat_colonne")
  f <- flux_ok(); f$ndp <- c(2, -1)
  classe(lire_paquet_flux(vr_paquet(f)), "nemeton_vr_contrat_colonne")
  f <- flux_ok(); f$ndp <- c(2, 0)
  expect_identical(lire_paquet_flux(vr_paquet(f))$flux$ndp, c(2L, 0L))
})

test_that("lots : id_flux absent de flux = erreur ; lot d'un flux non bois_sur_pied = avertissement", {
  classe(lire_paquet_flux(vr_paquet(flux_ok(), prelevements = vr_lot("L1", id_flux = ID_A))),
         "nemeton_vr_contrat_lot_orphelin")
  id <- "50000000-0000-4000-8000-000000000001"
  f <- rbind(vr_depense("impots_fonciers", "2023-10-01", 200, id = id))
  expect_warning(lire_paquet_flux(vr_paquet(f, prelevements = vr_lot("L1", id_flux = id))),
                 class = "nemeton_vr_contrat_lot_hors_vente")
  # sorties de bois admises : bois_sur_pied, bois_faconnes, bois_delivres (affouage) : sans avertissement
  for (poste in c("bois_sur_pied", "bois_faconnes", "bois_delivres")) {
    g <- vr_recette(poste, "2023-10-01", 200, quantite = 10, unite = "m3", id = id)
    expect_no_warning(lire_paquet_flux(vr_paquet(g, prelevements = vr_lot("L1", volume = 10, id_flux = id))))
  }
})

test_that("lots : volume <= 0, date non ISO, identifiant ou essence vides", {
  ok <- function(..., env = parent.frame()) vr_paquet(flux_ok(), prelevements = vr_lot("L1", ...), env = env)
  classe(lire_paquet_flux(ok(volume = 0)), "nemeton_vr_contrat_colonne")
  classe(lire_paquet_flux(ok(volume = "beaucoup")), "nemeton_vr_contrat_colonne")
  classe(lire_paquet_flux(ok(date_exploitation = "01/06/2024")), "nemeton_vr_contrat_date")
  classe(lire_paquet_flux(ok(essence = NA)), "nemeton_vr_contrat_colonne")
  classe(lire_paquet_flux(vr_paquet(flux_ok(), prelevements = vr_lot(NA))), "nemeton_vr_contrat_colonne")
  classe(lire_paquet_flux(vr_paquet(flux_ok(), prelevements = vr_lot("L1", classe = "gros"))),
         "nemeton_vr_contrat_colonne")
  # lot non exploite : date vide acceptee
  p <- lire_paquet_flux(ok(exploite = FALSE))
  expect_true(is.na(p$prelevements$date_exploitation))
})

test_that("paquet : zip a plat, chemin introuvable, fichier qui n'est ni dossier ni zip", {
  dir <- vr_paquet(flux_ok())
  skip_if(Sys.which("zip") == "", "zip absent")
  zf <- withr::local_tempfile(fileext = ".zip")
  utils::zip(zf, list.files(dir, full.names = TRUE), flags = "-r9Xjq")
  expect_identical(nrow(lire_paquet_flux(zf)$flux), 2L)
  classe(lire_paquet_flux(file.path(dir, "absent")), "nemeton_vr_contrat_colonne")
  classe(lire_paquet_flux(NA_character_), "nemeton_vr_contrat_colonne")
  classe(lire_paquet_flux(file.path(dir, "flux.csv")), "nemeton_vr_contrat_colonne")
})

test_that("descripteur absent, illisible, sans contrat ou sans ressources", {
  dir <- vr_paquet(flux_ok())
  modifier_desc(dir, function(d) { d$contrat <- NULL; d })
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_version")
  modifier_desc(dir, function(d) { d$contrat <- list(contrat_version = "1.0", monnaie = "EUR", regime_tva = "ht",
                                                     exporte_le = "2026-12-06T10:00:00Z"); d$resources <- NULL; d })
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_colonne")
  writeLines("{ pas du json", file.path(dir, "datapackage.json"))
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_version")
  unlink(file.path(dir, "datapackage.json"))
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_version")
})

test_that("ressources : chemin invalide, fichier declare absent, flux non declare", {
  for (chemin in c("../flux.csv", "/etc/passwd", "http://exemple.org/flux.csv")) {
    dir <- vr_paquet(flux_ok())
    modifier_desc(dir, function(d) { d$resources[[1]]$path <- chemin; d })
    classe(lire_paquet_flux(dir), "nemeton_vr_contrat_colonne")
  }
  dir <- vr_paquet(flux_ok())
  modifier_desc(dir, function(d) { d$resources[[2]]$path <- "absent.csv"; d })
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_colonne")
  dir <- vr_paquet(flux_ok())
  modifier_desc(dir, function(d) { d$resources[[1]]$name <- "autre"; d })
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_colonne")
})

test_that("le lecteur suit le descripteur : un flux declare sous un autre nom de fichier est lu", {
  dir <- vr_paquet(flux_ok())
  file.rename(file.path(dir, "flux.csv"), file.path(dir, "ecritures.csv"))
  modifier_desc(dir, function(d) { d$resources[[1]]$path <- "ecritures.csv"; d })
  expect_identical(nrow(lire_paquet_flux(dir)$flux), 2L)
})

test_that("sinistres : jamais detecte par nom de fichier, seulement par le descripteur", {
  dir <- vr_paquet(flux_ok())
  utils::write.csv(data.frame(id = 1), file.path(dir, "sinistres.csv"), row.names = FALSE)
  expect_no_warning(lire_paquet_flux(dir))
  expect_warning(lire_paquet_flux(vr_paquet(flux_ok(), sinistres = TRUE)),
                 class = "nemeton_vr_contrat_sinistres_ignore")
})

test_that("flux : quantite negative, reprise invalide, exercice non entier ou incoherent", {
  f <- flux_ok(); f$quantite[1] <- -3
  classe(lire_paquet_flux(vr_paquet(f)), "nemeton_vr_contrat_colonne")
  f <- flux_ok(); f$reprise <- c("peut-etre", NA)
  classe(lire_paquet_flux(vr_paquet(f)), "nemeton_vr_contrat_colonne")
  f <- flux_ok(); f$reprise <- c("true", "false")
  expect_identical(lire_paquet_flux(vr_paquet(f))$flux$reprise, c(TRUE, FALSE))
  f <- flux_ok(); f$exercice <- c(2023.5, 2023)
  classe(lire_paquet_flux(vr_paquet(f)), "nemeton_vr_contrat_colonne")
  f <- flux_ok(); f$exercice[1] <- 2022L
  expect_warning(p <- lire_paquet_flux(vr_paquet(f)), class = "nemeton_vr_contrat_exercice_incoherent")
  expect_identical(p$flux$exercice[1], 2022L)  # rien n'est corrige
  f <- flux_ok(); f$montant_eur[1] <- "beaucoup"
  classe(lire_paquet_flux(vr_paquet(f)), "nemeton_vr_contrat_colonne")
})

test_that("m1 : un CSV vide est une erreur classee", {
  dir <- vr_paquet(flux_ok())
  file.create(file.path(dir, "flux.csv"))
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_colonne")
})

test_that("m2 : foret_id dans les donnees mais absent du descripteur est une erreur", {
  classe(lire_paquet_flux(vr_paquet(flux_ok(), contrat = list(foret_id = NULL),
                                    colonnes_en_plus = list(foret_id = c(VR_FORET, VR_FORET)))),
         "nemeton_vr_contrat_foret")
  p <- lire_paquet_flux(vr_paquet(flux_ok(), colonnes_en_plus = list(foret_id = c(VR_FORET, VR_FORET))))
  expect_false("foret_id" %in% names(p$flux))
})

test_that("m6 : exporte_le, regime_tva et statut_foret invalides sont des erreurs classees", {
  classe(lire_paquet_flux(vr_paquet(flux_ok(), contrat = list(regime_tva = "HT"))), "nemeton_vr_contrat_colonne")
  classe(lire_paquet_flux(vr_paquet(flux_ok(), contrat = list(statut_foret = "mixte"))), "nemeton_vr_contrat_colonne")
  classe(lire_paquet_flux(vr_paquet(flux_ok(), contrat = list(exporte_le = "hier"))), "nemeton_vr_contrat_colonne")
  classe(lire_paquet_flux(vr_paquet(flux_ok(), contrat = list(exporte_le = "2026-13-45T10:00:00Z"))),
         "nemeton_vr_contrat_colonne")
  expect_no_warning(p <- lire_paquet_flux(vr_paquet(flux_ok(), contrat = list(regime_tva = "ttc"))))
  expect_identical(p$contrat$regime_tva, "ttc")
  # absent : avertissement, mais jamais ecrit a la place d'une valeur fausse
  expect_warning(p <- lire_paquet_flux(vr_paquet(flux_ok(), contrat = list(regime_tva = NULL))),
                 class = "nemeton_vr_tva_inconnue")
  expect_null(p$contrat$regime_tva)
})

test_that("m7 : ug_uuid en double dans correspondance_ugf est une erreur", {
  dir <- vr_paquet(flux_ok())
  utils::write.csv(data.frame(ug_uuid = c(VR_UUID[["U1"]], VR_UUID[["U1"]]), id_ugf = c("U1", "U2")),
                   file.path(dir, "correspondance_ugf.csv"), row.names = FALSE)
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_doublon")
})

test_that("correspondance_essences declaree : lue ; colonne obligatoire absente = erreur", {
  dir <- vr_paquet(flux_ok())
  utils::write.csv(data.frame(essence_producteur = "Chene", code_essence = "CHSE"),
                   file.path(dir, "correspondance_essences.csv"), row.names = FALSE)
  modifier_desc(dir, function(d) {
    d$resources[[4]] <- vr_ressource("correspondance_essences", "correspondance_essences.csv",
                                     list(vr_champ("essence_producteur", "string", TRUE),
                                          vr_champ("code_essence", "string", TRUE)), "essence_producteur")
    d
  })
  expect_identical(lire_paquet_flux(dir)$correspondance_essences$code_essence, "CHSE")
  utils::write.csv(data.frame(essence_producteur = "Chene"),
                   file.path(dir, "correspondance_essences.csv"), row.names = FALSE)
  classe(lire_paquet_flux(dir), "nemeton_vr_contrat_colonne")
})

test_that("decision 2 : le paquet des fixtures est valide pour frictionless", {
  skip_if_not_installed("frictionless")
  dir <- vr_paquet(flux_ok())
  p <- frictionless::read_package(file.path(dir, "datapackage.json"))
  expect_no_error(frictionless::check_package(p))
  expect_identical(frictionless::resource_names(p), c("flux", "prelevements", "correspondance_ugf"))
  expect_s3_class(frictionless::read_resource(p, "flux"), "data.frame")
})
