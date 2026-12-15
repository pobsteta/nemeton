# Mission 261 (dev) : branches de bilan_elargi() non couvertes par le testeur.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot4.R"), local = TRUE)
testthat::local_edition(3)

test_that("bilan_elargi : mutation stock valorise ou biodiversite additionnee detectee", {
  r <- bilan_elargi(vr_bilan_l4(), volumes = vr_volumes_l4(), biodiversite = vr_biodiv_l4(), prix_carbone = 50)
  # le flux seul est valorise : jamais le stock (58,5 tC/ha x 10 ha x 44/12 x 50)
  expect_false(isTRUE(all.equal(r$carbone$valeur_carbone_eur, r$carbone$C_t0_tC_ha * 10 * 44 / 12 * 50)))
  expect_equal(r$carbone$valeur_carbone_eur, r$carbone$dC_tC * 44 / 12 * 50)
  expect_false(any(c("total", "euros") %in% names(r$biodiversite)))
  for (g in list(r$biodiversite$sensibles, r$biodiversite$contexte))
    expect_false(any(grepl("somme|total", g$indicateur, ignore.case = TRUE)))
  expect_null(r$carbone$stock_valeur)
})

test_that("bilan_elargi : prix invalide, edition inconnue, volumes et annee absents", {
  b <- vr_bilan_l4()
  expect_error(bilan_elargi(b, vr_volumes_l4(), prix_carbone = "a"), class = "nemeton_vr_prix_invalide")
  expect_error(bilan_elargi(b, vr_volumes_l4(), prix_carbone = list(edition = "x")), class = "nemeton_vr_prix_invalide")
  r <- bilan_elargi(b, volumes = NULL)
  expect_true(is.na(r$carbone$dC_tC))
  expect_true("volumes_absents" %in% r$indicatif_raisons)
  v <- vr_volumes_l4(); v$annee <- NULL
  expect_true("annee_absente" %in% bilan_elargi(b, v, prix_carbone = list(edition = "fs_2025"))$indicatif_raisons)
})

test_that("bilan_elargi : fraction resolue comme infradensite_espar(), IBP, biodiversite absente", {
  b <- vr_bilan_l4()
  r <- bilan_elargi(b, vr_volumes_l4(essence = "CHSE"), prix_carbone = 50)   # code du lot 1, repli par groupe
  expect_false("fraction_par_defaut" %in% r$indicatif_raisons)
  expect_true("fraction_par_groupe" %in% r$indicatif_raisons)
  expect_equal(r$carbone$fraction, 0.5)
  expect_true(is.numeric(r$carbone$fraction))
  rr <- bilan_elargi(b, vr_volumes_l4(essence = "Quercus petraea"), prix_carbone = 50)   # via ESPAR -> QUPE
  expect_false("fraction_par_defaut" %in% rr$indicatif_raisons)
  expect_true(.vr_fraction_carbone(NA_character_)$defaut)
  bd <- rbind(vr_biodiv_l4(), data.frame(indicateur = "IBP", t0 = 20, t1 = 25, methode_t0 = "ibp", methode_t1 = "ibp"))
  expect_true("IBP" %in% bilan_elargi(b, vr_volumes_l4(), bd, 50)$biodiversite$sensibles$indicateur)
  sans <- bilan_elargi(b, vr_volumes_l4(), NULL, 50)$biodiversite
  expect_true(all(vapply(sans$sensibles$raison, function(r) "indicateur_absent" %in% r, logical(1))))
  expect_match(sans$message, "mon\u00e9tis\u00e9e")
})

test_that("bilan_elargi : deflateur du lot 1 applique (27 456 x 120,95 / 117,47), NA + raison si indice manquant", {
  b <- vr_bilan_l4()
  r <- bilan_elargi(b, vr_volumes_l4(), prix_carbone = list(edition = "fs_2025"))$carbone       # prix de l'action pour le climat demande (le defaut est le LBC)
  d <- lire_deflateur_ipc()
  f <- d$indice[d$annee == 2025] / d$indice[d$annee == 2023]
  expect_equal(r$valeur_avant_deflateur_eur, 107.25 * 256, tolerance = 1e-9)
  expect_equal(r$valeur_carbone_eur, 107.25 * 256 * f, tolerance = 1e-9)
  expect_equal(r$euros_annee_resultat, 2025)
  expect_equal(r$prix$euros_annee, 2023)
  expect_false(grepl("non applique", r$prix$conversion))
  # annee du bilan sans indice (apres la serie) : NA, jamais une erreur
  m <- bilan_elargi(b, vr_volumes_l4(annee = 2040L), prix_carbone = list(edition = "fs_2025", annee = 2040))
  expect_true(is.na(m$carbone$valeur_carbone_eur))
  expect_true("deflateur_manquant" %in% m$indicatif_raisons)
  expect_false(m$carbone$prix$deflateur_lot1_applique)
  v <- vr_volumes_l4(); v$annee <- NULL
  sa <- bilan_elargi(b, v, prix_carbone = list(edition = "fs_2025", annee = 2030))
  expect_true("annee_absente" %in% sa$indicatif_raisons)
  expect_false("deflateur_manquant" %in% sa$indicatif_raisons)
  # prix injecte : aucune conversion
  expect_equal(bilan_elargi(b, vr_volumes_l4(), prix_carbone = 50)$carbone$valeur_carbone_eur, 5362.5)
})

test_that("bilan_elargi : surface, duree absentes ou nulles : NA avec raison, jamais Inf", {
  b <- vr_bilan_l4()
  v <- vr_volumes_l4(); v$surface_ha <- NULL
  r <- bilan_elargi(b, v, prix_carbone = 50)
  expect_true(is.na(r$carbone$dC_tC)); expect_true("surface_absente" %in% r$indicatif_raisons)
  for (d in list(0, NULL)) {
    v <- vr_volumes_l4(); v$duree_ans <- d
    r <- bilan_elargi(b, v, prix_carbone = 50)
    expect_true(is.na(r$carbone$valeur_par_an_eur))
    expect_true(any(c("duree_nulle", "duree_absente") %in% r$indicatif_raisons))
    expect_equal(r$carbone$valeur_carbone_eur, 5362.5)
  }
})

test_that("bilan_elargi : deux raisons coexistent (B4 methode differente + proxy), reservoirs et trajectoire lus du yml", {
  bd <- vr_biodiv_l4(); bd$methode_t1[bd$indicateur == "B4"] <- "autre"
  c <- bilan_elargi(vr_bilan_l4(), vr_volumes_l4(), bd, 50)$biodiversite$contexte
  expect_true(all(c("methode_differente", "proxy_teledetection") %in% unlist(c$raison[c$indicateur == "B4"])))
  expect_equal(anyDuplicated(c$indicateur), 0)
  expect_equal(anyDuplicated(bilan_elargi(vr_bilan_l4(), vr_volumes_l4(), bd, 50)$biodiversite$sensibles$indicateur), 0)
  expect_true(is.na(c$difference[c$indicateur == "B4"]))
  expect_identical(c$raison[[which(c$indicateur == "B1")]], character(0))
  r <- bilan_elargi(vr_bilan_l4(), vr_volumes_l4(), prix_carbone = 50)$carbone
  expect_equal(sum(r$reservoirs_exclus$part_ecosysteme), 1)
  expect_equal(r$reservoirs_exclus$perimetre[1], "part_aerienne_seule_incluse")
  expect_match(r$perimetre, "55 %")
})

test_that("bilan_elargi : annee du bilan hors trajectoire rend NA, jamais 0", {
  v <- vr_volumes_l4(annee = 2024L)
  r <- bilan_elargi(vr_bilan_l4(), v, prix_carbone = list(edition = "fs_2025"))
  expect_true(is.na(r$carbone$valeur_carbone_eur))
  expect_true("annee_hors_trajectoire" %in% r$indicatif_raisons)
})

test_that("D109 : le motif de L4-T22 attrape les colonnes en euros et laisse passer indicateur", {
  motif <- "total|euro|(^|_)eur(_|$)"
  expect_true(all(grepl(motif, c("valeur_eur", "eur", "total_x", "prix_euro"), ignore.case = TRUE)))
  expect_false(any(grepl(motif, c("indicateur", "valeur", "raison"), ignore.case = TRUE)))
})

test_that("bilan_elargi : defaut = Label bas carbone (33), valeur de l'action pour le climat rendue a cote (decision 2026-12-15)", {
  r <- bilan_elargi(vr_bilan_l4(), vr_volumes_l4())$carbone
  expect_identical(r$prix$edition, "lbc")
  expect_equal(r$prix$valeur_edition, 33)
  expect_equal(r$valeur_carbone_eur, 107.25 * 33, tolerance = 1e-9)          # prix pris tel quel, aucun deflateur
  expect_false(r$prix$deflateur_lot1_applique)
  expect_match(r$prix$sens, "toucher")
  # la valeur pour la collectivite (256 EUR2023, deflatee) est a cote, avec son sens
  d <- lire_deflateur_ipc(); f <- d$indice[d$annee == 2025] / d$indice[d$annee == 2023]
  expect_equal(r$valeur_action_climat$valeur_edition, 256)
  expect_equal(r$valeur_action_climat$valeur_carbone_eur, 107.25 * 256 * f, tolerance = 1e-9)
  expect_match(r$valeur_action_climat$sens, "collectivite")
  # references du LBC : par methode, part du porteur, seuils (InfoCC 2026)
  l <- r$references$lbc
  expect_equal(l$par_methode$reconstitution$moyenne, 23); expect_equal(l$part_porteur, 0.69)
  expect_equal(c(l$seuil_difficulte_vente, l$seuil_non_viable), c(40.42, 29.09))
  # le prix de l'action pour le climat reste calculable a la demande : 256 explicite
  expect_equal(bilan_elargi(vr_bilan_l4(), vr_volumes_l4(), prix_carbone = list(edition = "fs_2025"))$carbone$prix$valeur_edition, 256)
})

test_that("valeur_action_climat NA : la raison de .vr_prix_edition est rendue (hors trajectoire, annee absente)", {
  r <- bilan_elargi(vr_bilan_l4(), vr_volumes_l4(annee = 2024L))$carbone
  expect_true(is.na(r$valeur_action_climat$valeur_carbone_eur))
  expect_identical(r$valeur_action_climat$raison, "annee_hors_trajectoire")
  expect_equal(r$valeur_carbone_eur, 107.25 * 33, tolerance = 1e-9)          # le defaut LBC n'est pas touche
  v <- vr_volumes_l4(); v$annee <- NULL
  expect_identical(bilan_elargi(vr_bilan_l4(), v)$carbone$valeur_action_climat$raison, "annee_absente")
  expect_length(bilan_elargi(vr_bilan_l4(), vr_volumes_l4())$carbone$valeur_action_climat$raison, 0)
})

test_that("la cle `defaut` du yml est lue (vac -> 256), repli lbc si absente ou inconnue", {
  p0 <- nemeton:::.vr_scenarios_parametres()
  avec <- function(d) { p <- p0; p$prix_carbone$defaut <- d; p }
  rend <- function(p) {
    testthat::local_mocked_bindings(.vr_scenarios_parametres = function(...) p, .package = "nemeton")
    bilan_elargi(vr_bilan_l4(), vr_volumes_l4())$carbone$prix
  }
  expect_identical(rend(avec("vac"))$edition, "fs_2025")
  expect_equal(rend(avec("vac"))$valeur_edition, 256)
  expect_identical(rend(avec("lbc"))$edition, "lbc")
  expect_identical(rend(avec(NULL))$edition, "lbc")
  expect_identical(rend(avec("autre"))$defaut, "lbc")
})

test_that("valeur_action_climat : raison deflateur_manquant quand l'annee du bilan n'a pas d'indice", {
  r <- bilan_elargi(vr_bilan_l4(), vr_volumes_l4(annee = 2040L))$carbone      # defaut LBC : non touche
  expect_equal(r$valeur_carbone_eur, 107.25 * 33, tolerance = 1e-9)
  expect_false(is.na(r$valeur_action_climat$valeur_edition))
  expect_true(is.na(r$valeur_action_climat$valeur_carbone_eur))
  expect_identical(r$valeur_action_climat$raison, "deflateur_manquant")
})
