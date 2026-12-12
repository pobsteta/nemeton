# Spec 076 lot 3 (mission 239, rôle testeur) : indépendance, non-régression, constantes. L3-T26, T27, T28.
# Rouge attendu : sautés tant que le lot 3 manque. Les scans lisent le dépôt (pas de réseau).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)   # expect_warning(class =) / expect_error(class =) exigent : la classe doit etre levee

racine_pkg <- function(...) {
  d <- system.file(package = "nemeton")
  src <- testthat::test_path("..", "..")
  if (file.exists(file.path(src, "DESCRIPTION"))) src else d
}

test_that("L3-T26 : independance : DESCRIPTION sans sommieR, aucun reseau", {
  skip_si_absent("risque_valeur", "temps_rotation_capital")
  d <- read.dcf(file.path(racine_pkg(), "DESCRIPTION"), fields = c("Imports", "Depends", "Suggests", "LinkingTo"))
  expect_false(any(grepl(paste0("sommie", "R"), unlist(d), ignore.case = TRUE)))
  # Seul download.file est bouchonne (le reseau sort par lui) ; url() n'est pas touche (il sert aussi aux fichiers).
  testthat::local_mocked_bindings(download.file = function(...) stop("reseau interdit"), .package = "utils")
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), taux_proprietaire = 0.02))
  expect_false(is.na(r$perte_attendue_annuelle$central))
  # Inclusion seulement : la spec (§ 8, D73) fixe ces arguments ; l'implementation peut en ajouter, pas en retirer.
  expect_true(all(c("ugf", "production", "bilan", "sinistres", "mortalite", "parametres", "taux_proprietaire",
                    "statut_foret", "date_calcul") %in% names(formals(risque_valeur))))
  expect_true(all(c("ugf", "production", "accroissement_diametre", "prod_ifn", "mortalite", "mercuriale",
                    "aleas_rotation", "parametres") %in% names(formals(temps_rotation_capital))))
})

test_that("L3-T27 : non-regression : lots 1 et 2, P4 gardent interface et sorties sans sinistres", {
  skip_si_absent("risque_valeur", "bilan_valeur_risque", "indicateur_p4_rendement_net")
  expect_identical(names(formals(bilan_valeur_risque)),
                   c("inventaire_t1", "inventaire_t0", "flux", "date_calcul", "prix", "prix_t0",
                     "deflateur", "taux_proprietaire", "statut_foret"))
  r <- vr_calcul()
  # Valeurs figees du lot 1 (jeu par defaut de vr_calcul() : 80 000 -> 96 000, croissance 16 000), pas un
  # second appel de vr_calcul() qui se comparerait a lui-meme.
  expect_equal(r$bilan$variation_capital_eur, 16000, tolerance = 1e-9)
  expect_equal(r$comptes_actifs$ouverture, 80000, tolerance = 1e-9)
  expect_equal(r$comptes_actifs$cloture, 96000, tolerance = 1e-9)
  expect_true(is.na(r$comptes_actifs$pertes_catastrophiques) || is.na(r$comptes_actifs$pertes))   # sans fichier : NA
  # p4_parametres.yml inchange : ses valeurs de depart (aucun lambda recopie par le lot 3)
  p <- p4_parametres()
  expect_equal(p$aleas$tempete$p_max, 0.02)
  expect_equal(p$aleas$secheresse_sanitaire$part_perdue, 0.40)
  expect_true(isTRUE(p$provisoire))
})

test_that("L3-T28 : constantes dans vr_risque_parametres.yml, provisoire, plus de k_cred", {
  skip_si_absent("risque_valeur")
  f <- system.file("extdata", "vr_risque_parametres.yml", package = "nemeton")
  if (!nzchar(f)) f <- file.path(racine_pkg(), "inst", "extdata", "vr_risque_parametres.yml")
  expect_true(file.exists(f))
  y <- yaml::read_yaml(f)
  expect_true(isTRUE(y$provisoire))
  for (n in c("k_freq", "k_sev", "R_ref", "facteur_ell_bas", "facteur_ell_haut", "branches_mortes_max",
              "min_plac", "fenetre_ans", "aleas_rotation")) expect_true(n %in% names(y), info = n)
  expect_equal(y$k_freq, 50); expect_equal(y$k_sev, 5); expect_equal(y$R_ref, 50)
  expect_false("k_cred" %in% names(y))
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), taux_proprietaire = 0.02))
  expect_true(isTRUE(r$parametres_provisoires))
  expect_true("lambda_provisoire" %in% r$indicatif_raisons)
  # aucune constante hors du fichier : scan des sources du lot 3 (litteraux 50 et 5 de la credibilite).
  # Seule exception admise : sous R CMD check le paquet est installe et R/ n'a plus de sources.
  src <- list.files(file.path(racine_pkg(), "R"), pattern = "risque|rotation|mortalite|accroissement",
                    full.names = TRUE)
  skip_if(!length(src), "sources R/ absentes du paquet installe (scan impossible sous R CMD check)")
  txt <- unlist(lapply(src, readLines, warn = FALSE))
  expect_false(any(grepl("k_freq\\s*(<-|=)\\s*50|k_sev\\s*(<-|=)\\s*5\\b|k_cred", txt)))
})

test_that("jeux L3 : le paquet 1.1 et les tableaux d'essai se construisent sans le code du lot 3", {
  expect_equal(nrow(vr_arbres_t7()), 5)
  expect_equal(nrow(vr_arbres_t21()), 5)
  d <- vr_paquet_t11()
  dp <- jsonlite::read_json(file.path(d, "datapackage.json"))
  expect_identical(dp$contrat$contrat_version, "1.1")
  expect_true("sinistres" %in% vapply(dp$resources, function(x) x$name, ""))
  expect_true(file.exists(file.path(d, "sinistres.csv")))
  expect_equal(nrow(vr_ugf_l3a()), 1)
  expect_equal(sum(c(0.01 * 0.8 * 0.2, 0.02 * 0.5 * 0.5, 0.03 * 0.4 * 0.4)), 0.0114, tolerance = 1e-12)
})
