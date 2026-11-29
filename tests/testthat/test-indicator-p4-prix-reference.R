# Mission 118 : table de reference des prix du bois sur pied pour P4.
# Les chiffres sont ceux du rapport de l'acquereur (docs/references/prix-bois-sur-pied-2026-11.md
# du depot nemetonplateforme), recopies a l'identique.

test_that("every row carries its source, page, licence, year and url", {
  d <- p4_prix_reference()
  expect_s3_class(d, "data.frame")
  for (col in c("essence", "libelle_fr", "foret", "categorie", "prix_eur_m3",
                "annee_prix", "source", "page", "licence", "url")) {
    expect_true(col %in% names(d), info = col)
    expect_false(anyNA(d[[col]]), info = col)
    if (is.character(d[[col]])) expect_true(all(nzchar(d[[col]])), info = col)
  }
  expect_true(all(grepl("^https://", d$url)))
  expect_setequal(d$foret, c("privee", "publique"))
  expect_equal(unique(d$annee_prix[d$foret == "privee"]), 2025L)
  expect_equal(unique(d$annee_prix[d$foret == "publique"]), 2024L)
  expect_equal(unique(d$licence[d$foret == "publique"]), "CC BY 4.0")
  expect_true(all(d$page[d$foret == "publique"] == "388"))
})

test_that("prices are present and positive; unit volume only for private forest", {
  d <- p4_prix_reference()
  expect_type(d$prix_eur_m3, "double")
  expect_false(anyNA(d$prix_eur_m3))
  expect_true(all(d$prix_eur_m3 > 0))
  expect_true(all(is.na(d$volume_unitaire_m3[d$foret == "publique"])))
  priv <- d[d$foret == "privee" & !grepl("^toutes", d$essence), ]
  expect_false(anyNA(priv$volume_unitaire_m3))
})

test_that("the table holds exactly the published figures, none more", {
  priv <- p4_prix_reference("privee")
  pub <- p4_prix_reference("publique")
  expect_equal(nrow(priv), 14L)
  expect_equal(nrow(pub), 22L)
  expect_true(all(priv$categorie == "moyenne"))
  # chiffres de France Bois Foret, prix 2025
  px <- stats::setNames(priv$prix_eur_m3, priv$essence)
  expect_equal(px[["chene"]], 190)
  expect_equal(px[["epicea_commun"]], 69)
  expect_equal(px[["epicea_sitka"]], 65)
  expect_equal(px[["sapin_pectine"]], 53)
  expect_equal(px[["toutes_resineuses"]], 69)
  # chiffres ONF, ventes d'automne 2024
  v <- function(e, c) pub$prix_eur_m3[pub$essence == e & pub$categorie == c]
  expect_equal(v("chene", "50_et_plus"), 343.8)
  expect_equal(v("chene", "total"), 282.0)
  expect_equal(v("hetre", "40_et_plus"), 59.1)
  expect_equal(v("pin_sylvestre", "20_et_moins"), 20.5)
  expect_equal(v("taillis_feuillus", "total"), 15.7)
  expect_equal(v("toutes_essences", "total"), 78.0)
  # absents : melèze, autres, prix bord de route, sources tierces
  expect_false(any(grepl("meleze|autre", c(priv$essence, pub$essence))))
  expect_false(any(grepl("sylvie|boursabois", tolower(c(priv$source, pub$source, priv$url, pub$url)))))
})

test_that("the filters keep the right rows", {
  expect_setequal(p4_prix_reference("privee")$foret, "privee")
  d <- p4_prix_reference("publique", categorie = "total")
  expect_true(all(d$categorie == "total" & d$foret == "publique"))
  expect_equal(nrow(p4_prix_reference(categorie = "zzz")), 0L)
  expect_error(p4_prix_reference("autre"))
})

test_that("the named vector is keyed by the species codes P4 receives", {
  priv <- p4_prix_par_essence("privee")
  expect_type(priv, "double")
  expect_false(is.null(names(priv)))
  expect_false(anyDuplicated(names(priv)) > 0)
  # chene : un prix, deux codes (pedoncule et sessile)
  expect_equal(priv[["QURO"]], priv[["QUPE"]])
  expect_equal(priv[["QUPE"]], 190)
  expect_equal(priv[["FASY"]], 49)
  expect_equal(priv[["PSME"]], 93)
  expect_equal(priv[["PIAB"]], 69)   # epicea commun, pas Sitka
  expect_equal(priv[["ABAL"]], 53)
  expect_equal(priv[["POSP"]], 62)
  # ni agregat, ni Sitka, ni laricio approche
  expect_false(any(c("toutes_essences", "toutes_resineuses") %in% names(priv)))
  expect_false("PINI" %in% names(priv))
  expect_true("PINI" %in% names(p4_prix_par_essence("privee", approchee = TRUE)))
  expect_equal(p4_prix_par_essence("privee", approchee = TRUE)[["PINI"]], 45)

  pub <- p4_prix_par_essence("publique")
  expect_equal(pub[["QUPE"]], 282.0)
  expect_equal(pub[["FASY"]], 53.2)
  expect_false("PSME" %in% names(pub))  # douglas absent de l'annexe ONF
  pub50 <- p4_prix_par_essence("publique", categorie = "50_et_plus")
  expect_equal(unname(pub50[["QURO"]]), 343.8)
  expect_setequal(names(pub50), c("QURO", "QUPE"))
  expect_error(p4_prix_par_essence("publique", categorie = "zzz"),
               class = "nemeton_p4_prix_categorie_inconnue")
})

test_that("the keys are those P4 receives: BD Foret codes and P1 codes", {
  cor <- .p4_lire_csv("p4_prix_essences.csv")
  ref <- p4_prix_reference()
  expect_true(all(cor$essence %in% ref$essence))
  expect_true(all(cor$correspondance %in% c("exacte", "approchee")))
  # ce que l'application passe : enrich_parcels_bdforet() -> map_essence_to_species()
  bd <- map_essence_to_species(c("Hêtre", "Douglas", "Chênes décidus", "Peuplier",
                                 "Sapin, épicéa", "Pin sylvestre", "Pin maritime",
                                 "Châtaignier", "Pin laricio, pin noir"))
  expect_true(all(bd %in% cor$code_p4))
  # codes lus par P1 : le fichier des tarifs IFN
  eq <- utils::read.csv(system.file("extdata", "ifn_volume_equations.csv", package = "nemeton"),
                        stringsAsFactors = FALSE)
  expect_true(all(cor$code_p4 %in% eq$species_code))
  # pivot ESPAR : le code P4 resolu par le pont IFN rend l'ESPAR de la table
  pont <- ifn_espar_correspondance()
  avec_p1 <- cor[cor$code_p4 %in% pont$code_p1, ]
  expect_equal(unname(resoudre_espar(avec_p1$code_p4)), avec_p1$espar)
  # POSP : pas de code P1 dans le pont, l'ESPAR 19 (peuplier cultive) le porte
  expect_equal(cor$espar[cor$code_p4 == "POSP"], "19")
  expect_true("19" %in% pont$espar)
})

test_that("the named vector makes P4 compute on a small made-up set", {
  prix <- p4_prix_par_essence("privee")
  p <- p4_parametres(surcharge = list(prix = list(provisoire = TRUE,
                                                  par_essence = as.list(prix))))
  u <- data.frame(vocation = "production", species = c("QUPE", "FASY"),
                  P1 = 300, P2 = 5,
                  R1_norm = 70, R2_norm = 40, R3_norm = 45, R4_norm = 80)
  r <- suppressMessages(indicateur_p4_rendement_net(u, parametres = p))
  expect_equal(r$p4_status, rep(unique(r$p4_status), 2))
  expect_false(anyNA(r$P4))
  expect_equal(r$p4_rendement_brut, c(5 * 190, 5 * 49) / c(300 * 190, 300 * 49))
  # un code sans prix reste sans prix : jamais rempli
  u$species[2] <- "LADE"
  expect_warning(r2 <- suppressMessages(indicateur_p4_rendement_net(u, parametres = p)),
                 class = "nemeton_p4_prix_absent")
  expect_true(is.na(r2$P4[2]))
})

test_that("the default P4 calculation is unchanged: no price is applied", {
  p <- p4_parametres()
  expect_length(p$prix$par_essence, 0L)
  expect_true(p$prix$provisoire)
  u <- data.frame(vocation = "production", species = "QUPE", P1 = 400, P2 = 12,
                  R1_norm = 70, R2_norm = 40, R3_norm = 45, R4_norm = 80)
  expect_warning(r <- suppressMessages(indicateur_p4_rendement_net(u)),
                 class = "nemeton_p4_prix_absent")
  expect_true(is.na(r$P4))
})
