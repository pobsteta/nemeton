# Spec 076 lot 3 (mission 239, rôle testeur) : sinistres.csv (contrat 1.1), perte d'un sinistre, poste « pertes »,
# calage sommier. L3-T10 à T15. Interface : INTERFACE-lot3.md. Rouge attendu : sautés tant que le lecteur 1.1 manque.
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)   # expect_warning(class =) / expect_error(class =) exigent : la classe doit etre levee

# Bilan du lot 1 sur un paquet 1.1 (U1 400 -> 500 m3, U2 600 -> 700 m3, prix unique 80 EUR/m3).
# `visible = TRUE` : les avertissements ne sont pas supprimes (pour les capter et verifier leur classe).
bilan_sin <- function(sin, ..., exhaustif = TRUE, annees = 2020:2024, env = parent.frame(), visible = FALSE) {
  d <- vr_paquet_11(sinistres = sin, exhaustif = exhaustif, annees_observees = annees, env = env, ...)
  f <- function() bilan_valeur_risque(vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)),
                                      vr_inv_plein(VR_T0), flux = d, prix = vr_prix(80),
                                      deflateur = vr_deflateur_plat())
  if (visible) f() else suppressWarnings(f())
}


# Bilan du lot 1 sur le paquet `d` avec la grille voulue (pour chiffrer les sinistres dans risque_valeur()).
bilan_pour <- function(d, prix = vr_prix_l2a(), t1 = vr_t1_l2a(), t0 = vr_t0_l2a()) {
  suppressWarnings(bilan_valeur_risque(t1, t0, flux = d, prix = prix, deflateur = vr_deflateur_plat()))
}

test_that("L3-T10 : perte d'un sinistre (50 m3, 30 recuperes, vendus 1 600 a 80 EUR/m3)", {
  skip_si_absent("risque_valeur", "bilan_valeur_risque", "lire_paquet_flux", ".vr_lire_sinistres")
  r <- bilan_sin(vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1", mode_vente = "sur_pied"))
  s <- r$sinistres[r$sinistres$id_sinistre == "S1", ]
  expect_equal(s$valeur_saine_eur, 4000, tolerance = 1e-9)
  expect_equal(s$s, 0.4, tolerance = 1e-9)
  expect_equal(s$perte_totale_eur, 2400, tolerance = 1e-9)
  expect_equal(s$perte_stock_eur, 1600, tolerance = 1e-9)
  expect_equal(s$decote_eur, 800, tolerance = 1e-9)
  expect_equal(s$perte_stock_eur + s$decote_eur, s$perte_totale_eur, tolerance = 1e-9)
})

test_that("L3-T10 : avec indemnite d'assurance de 1 000, s_assure = 0,65 ; s inchange", {
  skip_si_absent("risque_valeur", "bilan_valeur_risque", "lire_paquet_flux", ".vr_lire_sinistres")
  r <- bilan_sin(vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1", mode_vente = "sur_pied",
                             indemnite = 1000))
  s <- r$sinistres[1, ]
  expect_equal(s$s_assure, 0.65, tolerance = 1e-9)
  expect_equal(s$s, 0.4, tolerance = 1e-9)
})

test_that("L3-T10 : mode facone -> s = NA (prix non comparable), jamais s > 1", {
  skip_si_absent("risque_valeur", "bilan_valeur_risque", "lire_paquet_flux", ".vr_lire_sinistres")
  r <- bilan_sin(vr_sinistre("S1", 50, recupere = 30, valeur = 5000, ug = "U1", mode_vente = "faconne"))
  expect_true(is.na(r$sinistres$s[1]))
})

test_that("L3-T11 : poste pertes et delta mesure (L2-T5 + sinistre), identite du compte", {
  skip_si_absent("risque_valeur", "production_valeur", "bilan_valeur_risque", ".vr_lire_sinistres")
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t11())
  expect_equal(r$prelevement$valeur_eur, 2100 + 30 * 35400 / 460, tolerance = 1e-6)        # 4 408,70
  expect_equal(r$production$croissance_valeur_eur, 14547.83, tolerance = 1e-5)
  expect_equal(r$production$delta_eur_ha_an, 290.8371, tolerance = 1e-6)
  ca <- r$comptes_actifs
  expect_equal(ca$pertes_catastrophiques, 20 * 35400 / 460, tolerance = 1e-6)               # 1 539,13
  expect_equal(26800 + ca$croissance - ca$prelevements - ca$pertes_catastrophiques, 35400, tolerance = 1e-5)
})

test_that("L3-T11 : sans fichier, le lot de 30 m3 reste un prelevement, pertes = NA, delta = 260,0671", {
  skip_si_absent("risque_valeur", "production_valeur", ".vr_lire_sinistres")
  r <- vr_prod(t1 = vr_t1_l2a(), t0 = vr_t0_l2a(), flux = vr_paquet_t11(avec_fichier = FALSE))
  expect_equal(r$production$delta_eur_ha_an, 260.0671, tolerance = 1e-6)
  expect_true(is.na(r$comptes_actifs$pertes_catastrophiques))
})

test_that("L3-T12 : fichier vide : exhaustif -> pertes 0 ; non exhaustif ou absent -> NA", {
  skip_si_absent("risque_valeur", "bilan_valeur_risque", "lire_paquet_flux", ".vr_lire_sinistres")
  vide <- vr_sinistre()[0, ]
  expect_equal(bilan_sin(vide, exhaustif = TRUE)$comptes_actifs$pertes_catastrophiques, 0)
  expect_true(is.na(bilan_sin(vide, exhaustif = NULL)$comptes_actifs$pertes_catastrophiques))
  expect_true(is.na(bilan_sin(vide, exhaustif = FALSE)$comptes_actifs$pertes_catastrophiques))
  sans <- suppressWarnings(vr_calcul())
  expect_true(is.na(sans$comptes_actifs$pertes_catastrophiques))                 # jamais 0 par defaut
})

test_that("L3-T12 : exceptionnel = non -> pertes_naturelles, pas catastrophiques", {
  skip_si_absent("risque_valeur", "bilan_valeur_risque", "lire_paquet_flux", ".vr_lire_sinistres")
  r <- bilan_sin(vr_sinistre("S2", 10, exceptionnel = FALSE, ug = "U1", alea = "autre", valeur = 100,
                             recupere = 0, mode_vente = "sur_pied"))
  expect_equal(r$comptes_actifs$pertes_catastrophiques, 0)
  expect_gt(r$comptes_actifs$pertes_naturelles, 0)
})

# --- L3-T13 : calage sommier (k_freq = 50, k_sev = 5) -------------------------
test_that("L3-T13 (i) : tempete systemique, d_obs et d_cal ; lambda non calé", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  # perte_totale = 2 247,83 : V = 50 m3 a 76,9565 (prix moyen L2-A), W = 1 600
  d <- vr_paquet_11(sinistres = vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1",
                                            mode_vente = "sur_pied", id_evenement = "E1"),
                    exhaustif = TRUE, annees_observees = 2013:2024)
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d, taux_proprietaire = 0.02,
                                      bilan = bilan_pour(d)))
  c1 <- r$calage_sommier
  expect_equal(c1$d_obs, 2247.83 / (3540 * 10), tolerance = 1e-5)                # 0,063498
  expect_equal(c1$Z_d, 1 / 6, tolerance = 1e-9)
  expect_equal(c1$d_cal, 0.063498 / 6 + 5 / 6 * 0.25, tolerance = 1e-5)           # 0,218916
  expect_equal(r$lambda[["tempete"]], 0.02, tolerance = 1e-12)                    # systemique : lambda de la source
})

test_that("L3-T13 (ii) : incendie localise sur 5 UGF x 12 ans : Z_lambda, lambda_cal, Garwood", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  d <- vr_paquet_11(sinistres = vr_sinistre("S1", 20, alea = "incendie", ug = "U1", recupere = 0,
                                            valeur = 0, mode_vente = "sur_pied"),
                    exhaustif = TRUE, annees_observees = 2013:2024)
  u <- vr_ugf_l3a(); u <- u[rep(1, 5), ]; u$id_ugf <- paste0("U", 1:5)
  r <- suppressWarnings(risque_valeur(u, sinistres = d, taux_proprietaire = 0.02, bilan = bilan_pour(d)))
  c2 <- r$calage_sommier
  # Attendus ecrits par leurs formules (spec § 4.7 : k_freq = 50, lambda de la source = 0,01 ; Garwood k = 1, n = 60).
  expect_equal(c2$lambda_obs, 1 / 60, tolerance = 1e-12)
  expect_equal(c2$Z_lambda, 60 / 110, tolerance = 1e-12)
  expect_equal(c2$lambda_cal, 60 / 110 * 1 / 60 + 50 / 110 * 0.01, tolerance = 1e-12)   # 0,013636...
  expect_equal(c2$ic_lambda$bas, qchisq(.025, 2) / 2 / 60, tolerance = 1e-9)            # 0,000422...
  expect_equal(c2$ic_lambda$haut, qchisq(.975, 4) / 2 / 60, tolerance = 1e-9)           # 0,092861...
})

test_that("L3-T13 : sans annees_observees, pas de calage (periode_observation_absente)", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  d <- vr_paquet_11(sinistres = vr_sinistre("S1", 20, alea = "incendie", ug = "U1", valeur = 0, recupere = 0,
                                            mode_vente = "sur_pied"), exhaustif = TRUE)
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d, taux_proprietaire = 0.02))
  expect_true("periode_observation_absente" %in% r$indicatif_raisons)
  expect_equal(r$lambda[["incendie"]], 0.01, tolerance = 1e-12)
})

test_that("L3-T14 : s_obs sur 3 sinistres (sum W = 6 000, sum valeur saine = 15 000, indemnites 1 500)", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  s <- rbind(vr_sinistre("S1", 50, recupere = 30, valeur = 1600, ug = "U1", mode_vente = "sur_pied", indemnite = 500,
                         id_evenement = "E1"),
             vr_sinistre("S2", 75, recupere = 30, valeur = 2400, ug = "U1", mode_vente = "sur_pied", indemnite = 500,
                         id_evenement = "E1"),
             vr_sinistre("S3", 62.5, recupere = 30, valeur = 2000, ug = "U1", mode_vente = "sur_pied", indemnite = 500,
                         id_evenement = "E1"))
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 2013:2024)
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d, taux_proprietaire = 0.02,
                                      bilan = bilan_pour(d, vr_prix(80), vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)), vr_inv_plein(VR_T0))))
  c3 <- r$calage_sommier
  expect_equal(c3$s_obs, 0.4, tolerance = 1e-9)
  expect_equal(c3$s_obs_assure, 0.5, tolerance = 1e-9)
  expect_true("foret_assuree" %in% c3$statut)
  expect_false(is.null(c3$ecart_part_perdue))                                     # ecart avec part_perdue_tempete
})

# --- L3-T15 : contrat 1.1 --------------------------------------------------
lire_11 <- function(sin, ..., env = parent.frame()) {
  lire_paquet_flux(vr_paquet_11(sinistres = sin, env = env, ...))
}
test_that("L3-T15 : volume recupere > sinistre -> nemeton_vr_contrat_sinistre_volume", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  expect_error(lire_11(vr_sinistre("S1", 50, recupere = 60)), class = "nemeton_vr_contrat_sinistre_volume")
})
test_that("L3-T15 : id_flux absent de flux -> refus", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  expect_error(lire_11(vr_sinistre("S1", 50, id_flux = vr_id(77))))
})
test_that("L3-T15 : alea inconnu -> avertissement, non calé", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  expect_warning(lire_11(vr_sinistre("S1", 50, alea = "meteorite")), class = "nemeton_vr_contrat_alea_inconnu")
})
test_that("L3-T15 : ug_uuid absent de correspondance_ugf -> nemeton_vr_contrat_ugf", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  s <- vr_sinistre("S1", 50); s$ug_uuid <- "00000000-0000-4000-8000-0000000000aa"
  expect_error(lire_11(s), class = "nemeton_vr_contrat_ugf")
})
test_that("L3-T15 : ug_uuid mal forme (non UUID) -> erreur (corrige_id est un texte comme id_sinistre, D74)", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  s <- vr_sinistre("S1", 50); s$ug_uuid <- "pas-un-uuid"
  expect_error(lire_11(s))
})
test_that("L3-T15 : doublon d'id_sinistre -> nemeton_vr_contrat_doublon", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  expect_error(lire_11(rbind(vr_sinistre("S1", 50), vr_sinistre("S1", 20))), class = "nemeton_vr_contrat_doublon")
})
test_that("L3-T15 : volume > stock de l'UGF -> nemeton_vr_sinistre_volume_superieur_stock", {
  skip_si_absent("risque_valeur", "bilan_valeur_risque", "lire_paquet_flux", ".vr_lire_sinistres")
  # l'avertissement doit etre visible : on capte les classes levees (vr_avertissements, outils-lot2.R)
  cl <- vr_avertissements(bilan_sin(vr_sinistre("S1", 5000, ug = "U1", recupere = 0, valeur = 0,
                                                mode_vente = "sur_pied"), visible = TRUE))
  expect_true("nemeton_vr_sinistre_volume_superieur_stock" %in% cl)
})
test_that("L3-T15 : corrige_id suit l'entree courante ; id_evenement regroupe 2 exercices en 1 evenement", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  s <- rbind(vr_sinistre("S1", 20, id_evenement = "E1", date = "2021-03-01", recupere = 0, valeur = 0,
                         mode_vente = "sur_pied", ug = "U1"),
             vr_sinistre("S2", 20, id_evenement = "E1", date = "2022-03-01", recupere = 0, valeur = 0,
                         mode_vente = "sur_pied", ug = "U1"))
  p <- lire_11(s)
  expect_equal(nrow(p$sinistres), 2)
  d <- vr_paquet_11(sinistres = s, exhaustif = TRUE, annees_observees = 2013:2024)
  r <- suppressWarnings(risque_valeur(vr_ugf_l3a(), sinistres = d, taux_proprietaire = 0.02))
  expect_equal(r$calage_sommier$n_evenements, 1)
  # correction : S1' remplace S1 (corrige_id = id de S1) ; seule l'entree courante compte
  s2 <- rbind(vr_sinistre("S1", 20), vr_sinistre("S9", 35, corrige_id = "S1"))   # corrige_id = id_sinistre (D74)
  p2 <- lire_11(s2)
  expect_equal(sum(p2$sinistres$volume_sinistre_m3), 35)
})
test_that("L3-T15 : un paquet 1.0 sans sinistres reste valide", {
  skip_si_absent("risque_valeur", "lire_paquet_flux", ".vr_lire_sinistres")
  p <- expect_no_error(lire_paquet_flux(vr_paquet(list(vr_recette("bois_sur_pied", "2021-06-01", 100,
                                                                   quantite = 1, unite = "m3", essence = "CHSE")))))
  expect_true(is.null(p$sinistres) || nrow(p$sinistres) == 0)
})
