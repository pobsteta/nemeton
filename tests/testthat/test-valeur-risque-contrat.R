# Spec 076 (mission 166) : contrat d'echange des flux 1.0 — T14, T15, T25, T29, T30.
# Interface : tests/testthat/fixtures/valeur_risque/INTERFACE.md
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

flux_valide <- function() {
  rbind(vr_recette("bois_sur_pied", "2023-05-01", 1000, quantite = 10, unite = "m3", ug = "U1"),
        vr_depense("impots_fonciers", "2023-10-01", 200))
}

test_that("T14 : un paquet valide est lu sans erreur", {
  skip_si_absent("lire_paquet_flux")
  p <- lire_paquet_flux(vr_paquet(flux_valide()))
  expect_identical(nrow(p$flux), 2L)
  expect_identical(p$contrat$monnaie, "EUR")
})

test_that("T14 : erreurs nemeton_vr_contrat_* (contrat 1.0, § 7)", {
  skip_si_absent("lire_paquet_flux")
  erreur <- function(classe, flux = flux_valide(), ...) {
    expect_error(lire_paquet_flux(vr_paquet(flux, ...)), class = classe)
  }
  erreur("nemeton_vr_contrat_version", contrat = list(contrat_version = NULL))
  erreur("nemeton_vr_contrat_version", contrat = list(contrat_version = "2.0"))
  erreur("nemeton_vr_contrat_version", contrat = list(contrat_version = "un"))
  erreur("nemeton_vr_contrat_monnaie", contrat = list(monnaie = "USD"))
  f <- flux_valide(); f$poste <- NULL; erreur("nemeton_vr_contrat_colonne", f)
  f <- flux_valide(); f$sens[2] <- "recette"; erreur("nemeton_vr_contrat_sens", f)
  f <- flux_valide(); f$montant_eur[1] <- -5; erreur("nemeton_vr_contrat_montant", f)
  f <- flux_valide(); f$montant_eur[1] <- NA; erreur("nemeton_vr_contrat_montant", f)
  f <- flux_valide(); f$unite[1] <- NA; erreur("nemeton_vr_contrat_unite", f)
  f <- flux_valide(); f$id_flux <- "30000000-0000-4000-8000-000000000001"; erreur("nemeton_vr_contrat_doublon", f)
  f <- flux_valide(); f$date_evenement[1] <- "01/05/2023"; erreur("nemeton_vr_contrat_date", f)
  f <- flux_valide(); f$exercice[1] <- 1400L; erreur("nemeton_vr_contrat_date", f)
  f <- flux_valide(); f$ug_uuid[1] <- "99999999-0000-4000-8000-000000000000"; erreur("nemeton_vr_contrat_ugf", f)
  erreur("nemeton_vr_contrat_foret", colonnes_en_plus = list(foret_id = "aaaaaaaa-0000-4000-8000-000000000000"))
  # lot en double
  lots <- rbind(vr_lot("L1"), vr_lot("L1"))
  expect_error(lire_paquet_flux(vr_paquet(flux_valide(), prelevements = lots)),
               class = "nemeton_vr_contrat_doublon")
})

test_that("T14 : regime de TVA inconnu -> avertissement", {
  skip_si_absent("lire_paquet_flux")
  expect_warning(lire_paquet_flux(vr_paquet(flux_valide(), contrat = list(regime_tva = "inconnu"))),
                 class = "nemeton_vr_tva_inconnue")
})

test_that("T14 : un mineur plus recent est lu, colonnes inconnues ignorees avec avertissement", {
  skip_si_absent("lire_paquet_flux")
  expect_warning(p <- lire_paquet_flux(vr_paquet(flux_valide(), contrat = list(contrat_version = "1.7"),
                                                 colonnes_en_plus = list(colonne_future = "x"))),
                 class = "nemeton_vr_contrat_colonne_inconnue")
  expect_false("colonne_future" %in% names(p$flux))
})

test_that("T15 : nemeton ne depend pas de sommieR, aucun appel dans les tests", {
  desc <- testthat::test_path("..", "..", "DESCRIPTION")
  skip_if_not(file.exists(desc), "DESCRIPTION introuvable (paquet installe)")
  d <- read.dcf(desc, fields = c("Imports", "Depends", "Suggests", "LinkingTo"))
  expect_false(any(grepl(paste0("sommie", "R"), unlist(d), ignore.case = TRUE)))
  tests <- Sys.glob(file.path(testthat::test_path(), "test-valeur-risque-*.R"))
  for (f in tests) {
    texte <- paste(readLines(f, warn = FALSE), collapse = "\n")
    expect_false(grepl(paste0("sommie", "R::|library\\(sommie", "R\\)|requireNamespace\\(\"sommie", "R\""), texte),
                 info = basename(f))
  }
})

test_that("T25 : une entree corrigee deux fois -> erreur ; une correction simple remplace", {
  skip_si_absent("bilan_valeur_risque", "lire_paquet_flux")
  a <- "40000000-0000-4000-8000-00000000000a"
  b <- "40000000-0000-4000-8000-00000000000b"
  c_ <- "40000000-0000-4000-8000-00000000000c"
  orig <- vr_recette("autres_produits", "2023-01-01", 1000, id = a)
  corr_b <- vr_recette("autres_produits", "2023-01-02", 1500, id = b, corrige_id = a)
  corr_c <- vr_recette("autres_produits", "2023-01-03", 1700, id = c_, corrige_id = a)
  expect_error(lire_paquet_flux(vr_paquet(rbind(orig, corr_b, corr_c))), class = "nemeton_vr_contrat_correction")
  # cycle a <-> b
  x <- vr_recette("autres_produits", "2023-01-01", 1, id = a, corrige_id = b)
  y <- vr_recette("autres_produits", "2023-01-02", 2, id = b, corrige_id = a)
  expect_error(lire_paquet_flux(vr_paquet(rbind(x, y))), class = "nemeton_vr_contrat_correction")
  # correction simple : seule l'entree courante compte
  r <- vr_calcul(vr_paquet(rbind(orig, corr_b)))
  expect_equal(r$bilan$recettes_gestion_eur, 1500, tolerance = 1e-9)
  # correction orpheline : avertissement
  orph <- vr_recette("autres_produits", "2023-01-02", 10, id = b, corrige_id = "40000000-0000-4000-8000-0000000000ff")
  expect_warning(lire_paquet_flux(vr_paquet(orph)), class = "nemeton_vr_contrat_correction_orpheline")
})

test_that("T29 : tiers et sinistres.csv ignores avec avertissement, jamais conserves", {
  skip_si_absent("lire_paquet_flux")
  expect_warning(
    p <- lire_paquet_flux(vr_paquet(flux_valide(), colonnes_en_plus = list(tiers = c("M. Dupont", "SARL X")),
                                    sinistres = TRUE)),
    class = "nemeton_vr_contrat_tiers_ignore")
  expect_false("tiers" %in% names(p$flux))
  expect_false(grepl("Dupont", paste(unlist(p), collapse = " ")))
  expect_warning(lire_paquet_flux(vr_paquet(flux_valide(), sinistres = TRUE)),
                 class = "nemeton_vr_contrat_sinistres_ignore")
})

test_that("T30 : volume des lots different de la quantite de la vente (> 1 %) -> avertissement", {
  skip_si_absent("lire_paquet_flux")
  id <- "20000000-0000-4000-8000-000000000001"
  vente <- vr_recette("bois_sur_pied", "2023-05-01", 6000, quantite = 100, unite = "m3", essence = "CHSE", id = id)
  expect_warning(lire_paquet_flux(vr_paquet(vente, prelevements = vr_lot("L1", volume = 90, id_flux = id))),
                 class = "nemeton_vr_contrat_volume_incoherent")
  expect_no_warning(lire_paquet_flux(vr_paquet(vente, prelevements = vr_lot("L1", volume = 99.5, id_flux = id))))
  # rien n'est corrige
  p <- suppressWarnings(lire_paquet_flux(vr_paquet(vente, prelevements = vr_lot("L1", volume = 90, id_flux = id))))
  expect_equal(p$prelevements$volume_m3, 90)
})
