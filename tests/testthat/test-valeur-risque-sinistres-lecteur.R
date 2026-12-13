# Mission 251 : lecteur de la ressource `sinistres` (contrat 1.1) hors des tests du testeur (L3-T10 a T15).
# Formes de `exceptionnel` et `exhaustif`, contrat 1.0, periode, hors periode, pertes naturelles.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)

lire <- function(sin, ..., env = parent.frame()) lire_paquet_flux(vr_paquet_11(sinistres = sin, env = env, ...))

test_that("exceptionnel : true / false (type boolean du descripteur, D87) et oui / non sont lus", {
  s <- vr_sinistre("S1", 20); s$exceptionnel <- "true"
  s2 <- vr_sinistre("S2", 10); s2$exceptionnel <- "false"
  p <- lire(rbind(s, s2))
  expect_identical(p$sinistres$exceptionnel, c(TRUE, FALSE))
  s3 <- vr_sinistre("S3", 10); s3$exceptionnel <- "peut-etre"
  expect_error(lire(s3), class = "nemeton_vr_contrat_colonne")
})

test_that("exhaustif et annees_observees : lus du bloc contrat ; liste d'annees comptee ; NA / NULL quand absents", {
  p <- lire(vr_sinistre("S1", 20), exhaustif = TRUE, annees_observees = 2020:2024)
  expect_true(p$exhaustif)
  expect_identical(p$annees_observees, 5L)             # nombre d'annees (D94)
  expect_identical(p$annees_liste, 2020:2024)
  q <- lire(vr_sinistre("S1", 20))
  expect_true(is.na(q$exhaustif))
  expect_null(q$annees_observees)
  expect_null(q$annees_liste)
  n <- lire(vr_sinistre("S1", 20), exhaustif = TRUE, annees_observees = 12L)
  expect_identical(n$annees_observees, 12L)
  expect_null(n$annees_liste)
  doublons <- lire(vr_sinistre("S1", 20), annees_observees = c(2020, 2020, 2021))
  expect_identical(doublons$annees_observees, 2L)
})

test_that("annees_observees ou exhaustif invalides : erreur de classe nemeton_vr_contrat_colonne", {
  for (v in list(0, -3, 2.5, "douze", c(12, 2020), c(2020, 3000))) {
    expect_error(lire(vr_sinistre("S1", 20), exhaustif = TRUE, annees_observees = v),
                 class = "nemeton_vr_contrat_colonne")
  }
  expect_error(lire(vr_sinistre("S1", 20), exhaustif = "peut-etre"), class = "nemeton_vr_contrat_colonne")
})

# Paquet 1.1 ecrit comme export_valeur_risque.R de sommieR (D94) : `exhaustif` (booleen) et
# `annees_observees` (entier) sur la RESSOURCE `sinistres` du descripteur, rien dans le bloc `contrat`.
vr_paquet_sommier <- function(sinistres, exhaustif = TRUE, annees_observees = 12L, env = parent.frame()) {
  dir <- vr_paquet_11(sinistres = sinistres, env = env)
  f <- file.path(dir, "datapackage.json")
  dp <- jsonlite::read_json(f)
  expect_null(dp$contrat$exhaustif)
  expect_null(dp$contrat$annees_observees)
  dp$resources <- lapply(dp$resources, function(r) {
    if (identical(r$name, "sinistres")) {
      r$exhaustif <- exhaustif
      if (!is.null(annees_observees)) r$annees_observees <- annees_observees
    }
    r
  })
  jsonlite::write_json(dp, f, auto_unbox = TRUE, null = "null")
  dir
}

test_that("D94 : forme de sommieR (cles sur la ressource sinistres) : lecture, pertes et calage chiffres", {
  d <- vr_paquet_sommier(vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1", mode_vente = "sur_pied",
                                     id_evenement = "E1"))
  dp <- jsonlite::read_json(file.path(d, "datapackage.json"))
  expect_true(any(vapply(dp$resources, function(r) isTRUE(r$exhaustif) && identical(r$annees_observees, 12L),
                         logical(1))))
  p <- lire_paquet_flux(d)
  expect_true(p$exhaustif)
  expect_identical(p$annees_observees, 12L)
  b <- suppressWarnings(bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0),
                                            flux = d, prix = vr_prix(80), deflateur = vr_deflateur_plat()))
  expect_false(is.na(b$comptes_actifs$pertes_catastrophiques))
  expect_equal(b$comptes_actifs$pertes_catastrophiques, 20 * 80)
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d, taux_proprietaire = 0.02, bilan = b))
  c1 <- r$calage_sommier
  expect_false("periode_observation_absente" %in% c1$statut)
  expect_false("fichier_non_exhaustif" %in% c1$statut)
  expect_false(is.na(c1$d_obs))
  expect_equal(c1$d_obs, (50 * 80 - 1600) / (3540 * 10), tolerance = 1e-9)
  expect_equal(c1$Z_d, 1 / 6, tolerance = 1e-9)
  # la ressource l'emporte sur le bloc contrat
  d2 <- vr_paquet_11(sinistres = vr_sinistre("S1", 20), exhaustif = FALSE, annees_observees = 2020:2021)
  dp2 <- jsonlite::read_json(file.path(d2, "datapackage.json"))
  dp2$resources <- lapply(dp2$resources, function(x) {
    if (identical(x$name, "sinistres")) { x$exhaustif <- TRUE; x$annees_observees <- 12L }
    x
  })
  jsonlite::write_json(dp2, file.path(d2, "datapackage.json"), auto_unbox = TRUE, null = "null")
  p2 <- lire_paquet_flux(d2)
  expect_true(p2$exhaustif)
  expect_identical(p2$annees_observees, 12L)
})

test_that("D94 : sommieR sans annees_observees, non exhaustif : NA, pas de calage, pas de zero", {
  d <- vr_paquet_sommier(vr_sinistre("S1", 20, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied"),
                         exhaustif = FALSE, annees_observees = NULL)
  b <- suppressWarnings(bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0),
                                            flux = d, prix = vr_prix(80), deflateur = vr_deflateur_plat()))
  expect_true(is.na(b$comptes_actifs$pertes_catastrophiques))
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d, taux_proprietaire = 0.02, bilan = b))
  expect_true("periode_observation_absente" %in% r$indicatif_raisons)
})

test_that("contrat 1.0 : la ressource sinistres est ignoree avec avertissement, rien n'est lu", {
  d <- vr_paquet(list(vr_recette("bois_sur_pied", "2021-06-01", 100, quantite = 1, unite = "m3",
                                 essence = "CHSE")), sinistres = TRUE)
  expect_warning(p <- lire_paquet_flux(d), class = "nemeton_vr_contrat_sinistres_ignore")
  expect_null(p$sinistres)
})

test_that("valeur recuperee vide + id_flux : montant du flux ; sinistre hors periode ecarte du compte", {
  r <- suppressWarnings(vr_calcul(vr_paquet_t11()))
  expect_equal(r$sinistres$valeur_recuperee_eur, 1600)
  hors <- vr_sinistre("S1", 50, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied", date = "1999-01-01")
  d <- vr_paquet_11(sinistres = hors, exhaustif = TRUE, annees_observees = 2020:2024)
  r2 <- bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0), flux = d,
                            prix = vr_prix(80), deflateur = vr_deflateur_plat()) |>
    suppressWarnings()
  expect_false(r2$sinistres$en_periode)
  expect_equal(r2$comptes_actifs$pertes_catastrophiques, 0)
  w <- vr_avertissements(bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)),
                                             vr_inv_plein(VR_T0), flux = d, prix = vr_prix(80),
                                             deflateur = vr_deflateur_plat()))
  expect_true("nemeton_vr_sinistre_hors_periode" %in% w)
})

test_that("pertes catastrophiques et naturelles : somme du stock perdu, exhaustif requis", {
  s <- rbind(vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1", mode_vente = "sur_pied"),
             vr_sinistre("S2", 10, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied", exceptionnel = FALSE))
  f <- function(ex) suppressWarnings(bilan_valeur_risque(
    vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0),
    flux = vr_paquet_11(sinistres = s, exhaustif = ex, annees_observees = 2020:2024),
    prix = vr_prix(80), deflateur = vr_deflateur_plat()))
  ca <- f(TRUE)$comptes_actifs
  expect_equal(ca$pertes_catastrophiques, 20 * 80)
  expect_equal(ca$pertes_naturelles, 10 * 80)
  expect_equal(ca$pertes_catastrophiques_m3, 20)
  expect_true(is.na(f(FALSE)$comptes_actifs$pertes_catastrophiques))
  expect_true(is.na(f(FALSE)$comptes_actifs$pertes_naturelles))
})

test_that("calage : sinistre hors annees observees ecarte ; aucun calage sans bilan (d_obs NA)", {
  d <- vr_paquet_11(sinistres = vr_sinistre("S1", 20, alea = "incendie", ug = "U1", recupere = 0, valeur = 0,
                                            mode_vente = "sur_pied", date = "2005-05-05"),
                    exhaustif = TRUE, annees_observees = 2013:2024)
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d, taux_proprietaire = 0.02))
  expect_identical(r$calage_sommier$ecartes, "S1")
  expect_true("sinistres_hors_periode_observation" %in% r$calage_sommier$statut)
  d2 <- vr_paquet_11(sinistres = vr_sinistre("S1", 20, alea = "tempete", ug = "U1"),
                     exhaustif = TRUE, annees_observees = 2013:2024)
  r2 <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d2, taux_proprietaire = 0.02))
  expect_true(is.na(r2$calage_sommier$d_obs))
  expect_true("bilan_absent" %in% r2$calage_sommier$statut)
})

# --- Mutations survivantes de la relecture (D48, pertes par UGF, bornes de la periode) -------------
ugf_deux <- function(...) {
  u <- vr_ugf_l3a(...)[c(1, 1), ]
  u$id_ugf <- c("U1", "U2")
  u
}
bilan_deux <- function(d) suppressWarnings(bilan_valeur_risque(
  vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0), flux = d, prix = vr_prix(80),
  deflateur = vr_deflateur_plat()))

test_that("D48 : alea systemique touchant deux UGF : d_obs a l'echelle de la FORET, pas de l'UGF", {
  s <- rbind(vr_sinistre("S1", 50, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied", id_evenement = "E1"),
             vr_sinistre("S2", 30, recupere = 0, valeur = 0, ug = "U2", mode_vente = "sur_pied", id_evenement = "E1"))
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 12L)
  r <- suppressWarnings(risque_valeur(ugf_deux(), sinistres = d, taux_proprietaire = 0.02, bilan = bilan_deux(d)))
  c1 <- r$calage_sommier
  expect_identical(c1$n_evenements, 1L)
  # pertes 4 000 + 2 400 sur le capital de la foret : 2 x 3 540 x 10 EUR
  expect_equal(c1$d_obs, 6400 / (2 * 3540 * 10), tolerance = 1e-9)
  expect_equal(c1$Z_d, 1 / 6, tolerance = 1e-9)
  expect_equal(c1$d_cal, c1$d_obs / 6 + 5 / 6 * 0.25, tolerance = 1e-9)
})

test_that("D48 : alea localise sur deux UGF : une unite de severite par evenement x UGF", {
  s <- rbind(vr_sinistre("S1", 20, alea = "incendie", recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied"),
             vr_sinistre("S2", 40, alea = "incendie", recupere = 0, valeur = 0, ug = "U2", mode_vente = "sur_pied"))
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 12L)
  r <- suppressWarnings(risque_valeur(ugf_deux(), sinistres = d, taux_proprietaire = 0.02, bilan = bilan_deux(d)))
  c1 <- r$calage_sommier
  expect_equal(c1$d_obs, mean(c(1600, 3200) / 35400), tolerance = 1e-9)
  expect_equal(c1$Z_d, 2 / 7, tolerance = 1e-9)
  expect_equal(c1$lambda_obs, 2 / 24, tolerance = 1e-9)
})

test_that("calage : le d de P4 compare est celui de l'UGF touchee, pas celui de la premiere UGF", {
  u <- ugf_deux()
  u$R1_norm <- c(80, 10); u$R2_norm <- c(50, 10); u$R3_norm <- c(60, 10); u$R4_norm <- c(100, 10)
  dp4 <- as.matrix(.p4_dommages(u, p4_parametres()))
  expect_false(isTRUE(all.equal(unname(dp4[1, "incendie"]), unname(dp4[2, "incendie"]))))
  s <- vr_sinistre("S1", 40, recupere = 0, valeur = 0, ug = "U2", mode_vente = "sur_pied", alea = "incendie")
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 12L)
  c1 <- suppressWarnings(risque_valeur(u, sinistres = d, taux_proprietaire = 0.02,
                                       bilan = bilan_deux(d)))$calage_sommier
  expect_equal(c1$d_cal, c1$Z_d * c1$d_obs + (1 - c1$Z_d) * unname(dp4[2, "incendie"]), tolerance = 1e-9)
})

test_that("production_valeur : les pertes catastrophiques entrent dans la croissance de CHAQUE UGF touchee", {
  t0 <- rbind(vr_t0_l2a(), vr_inv_arbres(VR_T0, c(`40` = 1000), id_ugf = "U2", surf = 20))
  t1 <- rbind(vr_t1_l2a(), vr_inv_arbres(VR_T1, c(`40` = 1100), id_ugf = "U2", surf = 20))
  s <- vr_sinistre("S1", 20, recupere = 0, valeur = 0, ug = "U2", mode_vente = "sur_pied")
  avec <- vr_prod(t1 = t1, t0 = t0, flux = vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 12L))
  sans <- vr_prod(t1 = t1, t0 = t0, flux = vr_paquet_11())
  p <- avec$sinistres$perte_stock_eur
  expect_gt(p, 0)
  ua <- avec$par_ugf; us <- sans$par_ugf
  expect_equal(ua$croissance_volume_m3[ua$id_ugf == "U2"] - us$croissance_volume_m3[us$id_ugf == "U2"], 20,
               tolerance = 1e-9)
  expect_equal(ua$croissance_valeur_eur[ua$id_ugf == "U2"] - us$croissance_valeur_eur[us$id_ugf == "U2"], p,
               tolerance = 1e-9)
  # l'UGF non touchee ne bouge pas
  expect_equal(ua$croissance_valeur_eur[ua$id_ugf == "U1"], us$croissance_valeur_eur[us$id_ugf == "U1"],
               tolerance = 1e-9)
})

test_that("periode du bilan : ]t0 ; t1] (un sinistre date de t0 est hors periode, celui de t1 y est)", {
  f <- function(date) {
    d <- vr_paquet_11(sinistres = vr_sinistre("S1", 20, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied",
                                              date = date),
                      exhaustif = TRUE, annees_observees = 12L)
    bilan_deux(d)$sinistres$en_periode
  }
  expect_false(f(as.character(VR_T0)))
  expect_true(f(as.character(VR_T1)))
  expect_true(f(as.character(VR_T0 + 1)))
})

test_that("s_obs : les ventes faconnees ne sont pas comparables et sortent de s_obs", {
  s <- rbind(vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1", mode_vente = "sur_pied", id_evenement = "E1"),
             vr_sinistre("S2", 50, recupere = 30, valeur = 3500, ug = "U1", mode_vente = "faconne", id_evenement = "E1"))
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 12L)
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d, taux_proprietaire = 0.02, bilan = bilan_deux(d)))
  expect_equal(r$calage_sommier$s_obs, 1600 / 4000, tolerance = 1e-9)    # S2 (faconne) exclu
})

test_that("D98 : rien d'observe dans un fichier exhaustif : m_fond x V x D x S avec la mortalite, sinon NA", {
  s <- vr_sinistre("S1", 1, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied")
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 12L)
  # la mortalite se pose sur la liste de lire_paquet_flux() (la signature du bilan est gelee, L2-T24 / L3-T27)
  f <- function(mortalite = NULL, flux = d) {
    p <- lire_paquet_flux(flux)
    p$mortalite <- mortalite
    suppressWarnings(bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0),
                                         flux = p, prix = vr_prix(80), deflateur = vr_deflateur_plat()))
  }
  sans <- f()$comptes_actifs
  expect_true(is.na(sans$pertes_naturelles))
  expect_true(is.na(sans$pertes_naturelles_m3))
  expect_equal(sans$pertes_catastrophiques, 1 * 80)            # le poste catastrophique ne change pas
  avec <- f(vr_mortalite(m_fond = 0.002))$comptes_actifs
  duree <- as.numeric(VR_T1 - VR_T0) / 365.25
  # V moyen x S = (1 000 + 1 200) / 2 ; moins le sinistre observe de 1 m3 (80 EUR), D100
  expect_equal(avec$pertes_naturelles_m3, 0.002 * 1100 * duree - 1, tolerance = 1e-9)
  expect_equal(avec$pertes_naturelles, 0.002 * 1100 * 80 * duree - 80, tolerance = 1e-9)
  expect_identical(avec$pertes_naturelles_source, "estime_ifn")
  # essence sans ligne de mortalite : NA (jamais zero)
  autre <- f(vr_mortalite(essence = "ZZZZ"))$comptes_actifs
  expect_true(is.na(autre$pertes_naturelles))
  # fichier non exhaustif : NA, meme avec la mortalite
  d2 <- vr_paquet_11(sinistres = s, exhaustif = FALSE, annees_observees = 12L)
  ne <- f(vr_mortalite(), flux = d2)$comptes_actifs
  expect_true(is.na(ne$pertes_naturelles))
})

test_that("D100 (C-4) : l'estimation est diminuee des sinistres observes, m3 et EUR separement, plafonnee a 0", {
  # sinistre de 50 m3 dont 30 recuperes : volume sinistre 50 m3, perte de stock (50 - 30) x 80 = 1 600 EUR
  s <- vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1", mode_vente = "sur_pied")
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 12L)
  f <- function(m_fond) {
    p <- lire_paquet_flux(d)
    p$mortalite <- vr_mortalite(m_fond = m_fond)
    suppressWarnings(bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0),
                                         flux = p, prix = vr_prix(80),
                                         deflateur = vr_deflateur_plat()))$comptes_actifs
  }
  duree <- as.numeric(VR_T1 - VR_T0) / 365.25
  # la soustraction mord : estimees 0,02 x 1 100 x D = 110,06 m3 et 8 805 EUR environ
  mord <- f(0.02)
  expect_equal(mord$pertes_naturelles_m3, 0.02 * 1100 * duree - 50, tolerance = 1e-9)
  expect_equal(mord$pertes_naturelles, 0.02 * 1100 * 80 * duree - 1600, tolerance = 1e-9)
  expect_identical(mord$pertes_naturelles_source, "estime_ifn")
  # la soustraction plafonne : estimees 11,0 m3 et 880 EUR < 50 m3 et 1 600 EUR -> 0, jamais negatif
  plaf <- f(0.002)
  expect_identical(plaf$pertes_naturelles_m3, 0)
  expect_identical(plaf$pertes_naturelles, 0)
  # deux calculs separes : en EUR, le sinistre retire 1 600 EUR (perte de stock) et non 50 x 80 = 4 000 EUR
  expect_gt(mord$pertes_naturelles, 0.02 * 1100 * 80 * duree - 4000)
})

test_that("D98 : du naturel observe est garde tel quel, l'estimation n'est pas ajoutee (pas de double compte)", {
  s <- rbind(vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1", mode_vente = "sur_pied"),
             vr_sinistre("S2", 10, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied", exceptionnel = FALSE))
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 12L)
  p <- lire_paquet_flux(d)
  p$mortalite <- vr_mortalite(m_fond = 0.002)
  ca <- suppressWarnings(bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0),
                                             flux = p, prix = vr_prix(80),
                                             deflateur = vr_deflateur_plat()))$comptes_actifs
  expect_equal(ca$pertes_naturelles, 10 * 80)
  expect_identical(ca$pertes_naturelles_source, "observe")
})

test_that("D48 : alea systemique sur deux UGF de R et de capital differents : d de P4 = moyenne ponderee par le capital", {
  u <- ugf_deux()
  u$R1_norm <- c(80, 10); u$R2_norm <- c(50, 10); u$R3_norm <- c(60, 10); u$R4_norm <- c(100, 10)
  u$capital <- c(4000, 1000)                          # poids du capital : 4 000 x 10 et 1 000 x 10 EUR
  dp4 <- as.matrix(.p4_dommages(u, p4_parametres()))
  s <- rbind(vr_sinistre("S1", 50, recupere = 0, valeur = 0, ug = "U1", mode_vente = "sur_pied", id_evenement = "E1"),
             vr_sinistre("S2", 30, recupere = 0, valeur = 0, ug = "U2", mode_vente = "sur_pied", id_evenement = "E1"))
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 12L)
  c1 <- suppressWarnings(risque_valeur(u, sinistres = d, taux_proprietaire = 0.02, bilan = bilan_deux(d)))$calage_sommier
  a <- c1$par_alea[[1]]$alea
  expect_identical(c1$par_alea[[1]]$portee, "systemique")
  dd <- unname(dp4[, a])
  expect_false(isTRUE(all.equal(dd[1], dd[2])))
  d_foret <- (dd[1] * 40000 + dd[2] * 10000) / 50000
  expect_false(isTRUE(all.equal(d_foret, mean(dd))))   # la moyenne simple se distingue de la ponderee
  expect_equal(c1$d_cal, c1$Z_d * c1$d_obs + (1 - c1$Z_d) * d_foret, tolerance = 1e-9)
})
