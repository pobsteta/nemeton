# Spec 076 lot 3, mission 250 (role dev) : modes de delta (spec-lot3.md 4.4), choix de la ligne de mortalite par SER.
# Complete les tests d'acceptation du testeur (non modifies).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)

risque_m <- function(...) suppressWarnings(risque_valeur(taux_proprietaire = 0.02, ...))

test_that("mode reference : m_fond x Vc s'ajoute aux pertes retirees ; pas en mode mesure avec sinistres", {
  m <- vr_mortalite(m_fond = 0.0010, m_cata = 0.0165)
  ref <- risque_m(vr_ugf_l3a(capital = 10000, gain = 400, mode_delta = "reference"), mortalite = m)
  mes <- risque_m(vr_ugf_l3a(capital = 10000, gain = 400, mode_delta = "mesure_avec_sinistres"), mortalite = m)
  expect_equal(mes$decision$ecart$central - ref$decision$ecart$central, 0.0010, tolerance = 1e-12)
  expect_equal(mes$decision$ecart$central, 0.04 - 0.0163 - 0.02, tolerance = 1e-12)
  expect_true("delta_reference_brut" %in% ref$indicatif_raisons)
})

test_that("mode mesure sans sinistres : la borne favorable ne retire rien, le central retire les pertes", {
  r <- risque_m(vr_ugf_l3a(capital = 10000, gain = 400, mode_delta = "mesure_sans_sinistres"))
  expect_equal(r$decision$ecart$bas, 0.04 - 0.02, tolerance = 1e-12)
  expect_equal(r$decision$ecart$central, 0.04 - 0.0114 - 0.02, tolerance = 1e-12)
  expect_true("pertes_catastrophiques_dans_delta" %in% r$indicatif_raisons)
})

test_that("la SER de l'UGF choisit la ligne de mortalite ; essence absente = pas de calage, jamais zero", {
  m <- rbind(cbind(vr_mortalite(m_cata = 0.0165), ser = "A11"), cbind(vr_mortalite(m_cata = 0.011), ser = "B22"))
  expect_equal(risque_m(vr_ugf_l3a(ser = "B22"), mortalite = m)$calage$k[["CHSE"]], 1)
  expect_equal(risque_m(vr_ugf_l3a(ser = "A11"), mortalite = m)$calage$k[["CHSE"]], 1.5)
  r <- risque_m(vr_ugf_l3a(essence = "XXXX"), mortalite = m)
  expect_true("calage_absent" %in% r$indicatif_raisons)
  expect_equal(r$ell$central[["tempete"]], 0.005, tolerance = 1e-12)
})

test_that("sinistres fournis : un chemin de paquet introuvable est refuse (le calage est fait, mission 251)", {
  expect_error(risque_m(vr_ugf_l3a(), sinistres = "chemin"), class = "nemeton_vr_contrat_colonne")
  expect_identical(risque_m(vr_ugf_l3a())$calage_sommier$statut, "absent")
})

# --- Reprise 1 : traduction de l'essence en ESPAR (D90), SER inconnue (D91), mutations du relecteur ------------

# Chaine reelle : arbres ARBRE -> ifn_mortalite() -> risque_valeur(). Essence ESPAR 03 = chene sessile.
vr_chaine_mortalite <- function() {
  mk <- function(ser, greco, camp, veget5, n, pre) do.call(rbind, lapply(seq_len(n), function(i)
    vr_arbre_mort(paste0(pre, ser, camp, i), c(100, 10), c("0", veget5), ser = ser, greco = greco,
                  essence = "03", campagne = camp)))
  arb <- rbind(mk("A11", "A", "2016", "M", 3, "a"), mk("A11", "A", "2020", "M", 3, "b"),
               mk("A11", "A", "2021", "2", 3, "c"), mk("B22", "B", "2016", "0", 3, "d"),
               mk("B22", "B", "2020", "M", 3, "e"))
  suppressWarnings(ifn_mortalite(arbres = arb, min_plac = 2))
}
vr_k_attendu <- function(m_cata) m_cata / 0.011   # R_ref = 50 : sum(p_max * part_perdue) * 0.5 = 0.022 * 0.5

test_that("D90 : le code d'essence de l'UGF est traduit en ESPAR par les referentiels du paquet", {
  expect_identical(.vr_essence_espar("03"), "03")        # deja ESPAR : tel quel
  expect_identical(.vr_essence_espar("QUPE"), "03")      # code_p4
  expect_identical(.vr_essence_espar("FASY"), "09")
  expect_identical(.vr_essence_espar("CHSE"), "03")      # alias vr_essence_espar.csv
  expect_identical(.vr_essence_espar("POSP"), "19")      # code_p4 (p4_prix_essences.csv)
  expect_true(is.na(.vr_essence_espar("XXXX")))
  expect_true(is.na(.vr_essence_espar(NA_character_)))
})

test_that("chaine reelle : CHSE et QUPE se calent sur la ligne ESPAR 03 de ifn_mortalite()", {
  m <- vr_chaine_mortalite()
  expect_true(all(m$essence == "03"))
  la <- m[m$ser == "A11", ]
  for (code in c("CHSE", "QUPE", "03")) {
    r <- risque_m(vr_ugf_l3a(essence = code, ser = "A11"), mortalite = m)
    expect_equal(r$calage$k[[code]], vr_k_attendu(la$m_cata), tolerance = 1e-9, info = code)
    expect_false("calage_absent" %in% r$indicatif_raisons, info = code)
    expect_false("ser_inconnue" %in% r$indicatif_raisons, info = code)
    expect_false(is.na(r$decision$central), info = code)
  }
  lb <- m[m$ser == "B22", ]
  expect_equal(risque_m(vr_ugf_l3a(ser = "B22"), mortalite = m)$calage$k[["CHSE"]], vr_k_attendu(lb$m_cata), tolerance = 1e-9)
})

test_that("D91 : SER inconnue = ligne GRECO si la GRECO est connue, sinon nationale ; jamais la SER d'une autre region", {
  m <- vr_chaine_mortalite()
  la <- m[m$ser == "A11", ]; lb <- m[m$ser == "B22", ]
  # GRECO connue (colonne greco) : les seules lignes de la GRECO B, pas celles de A
  rb <- risque_m(vr_ugf_l3a(ser = "Z99", greco = "B"), mortalite = m)
  expect_equal(rb$calage$k[["CHSE"]], vr_k_attendu(lb$m_cata), tolerance = 1e-9)
  expect_identical(unname(rb$calage$niveau[["CHSE"]]), "greco_agrege")
  expect_true("ser_inconnue" %in% rb$indicatif_raisons)
  # GRECO deduite de la lettre de la SER (SER du referentiel absente de la sortie)
  ra <- risque_m(vr_ugf_l3a(ser = "A12"), mortalite = m)
  expect_equal(ra$calage$k[["CHSE"]], vr_k_attendu(la$m_cata), tolerance = 1e-9)
  # ni SER ni GRECO : national = moyenne ponderee par n_placettes des lignes SER de la sortie, dite
  moy <- (la$n_placettes * la$m_cata + lb$n_placettes * lb$m_cata) / (la$n_placettes + lb$n_placettes)
  for (u in list(vr_ugf_l3a(), vr_ugf_l3a(ser = "Z99"), vr_ugf_l3a(ser = "C30"))) {
    rn <- risque_m(u, mortalite = m)
    expect_equal(rn$calage$k[["CHSE"]], vr_k_attendu(moy), tolerance = 1e-9)
    expect_identical(unname(rn$calage$niveau[["CHSE"]]), "national_agrege")
    expect_true("ser_inconnue" %in% rn$indicatif_raisons)
    expect_false(isTRUE(all.equal(rn$calage$k[["CHSE"]], vr_k_attendu(la$m_cata))))   # pas la SER A11
  }
})

test_that("D91 : une ligne nationale ou GRECO de la sortie est prise telle quelle, sans moyenne", {
  m <- rbind(cbind(vr_mortalite(m_cata = 0.0165, essence = "03"), ser = "A11", n_placettes = 40L),
             cbind(vr_mortalite(m_cata = 0.0055, essence = "03"), ser = "B22", n_placettes = 40L))
  m$niveau <- c("ser", "national")
  m$n_placettes <- c(40L, 120L)
  rn <- risque_m(vr_ugf_l3a(ser = "Z99"), mortalite = m)
  expect_equal(rn$calage$k[["CHSE"]], 0.0055 / 0.011, tolerance = 1e-9)
  expect_identical(unname(rn$calage$niveau[["CHSE"]]), "national")
  m$niveau <- c("ser", "greco")
  rg <- risque_m(vr_ugf_l3a(ser = "Z99", greco = "B"), mortalite = m)
  expect_equal(rg$calage$k[["CHSE"]], 0.0055 / 0.011, tolerance = 1e-9)
  expect_identical(unname(rg$calage$niveau[["CHSE"]]), "greco")
})

test_that("code d'essence sans correspondance : pas de calage, l de P4 gardes, indicatif, decision jamais NA", {
  m <- vr_chaine_mortalite()
  r <- risque_m(vr_ugf_l3a(essence = "XXXX", ser = "A11", mode_delta = "reference"), mortalite = m)
  expect_true(all(c("essence_sans_correspondance", "calage_absent") %in% r$indicatif_raisons))
  expect_identical(r$statut, "indicatif")
  expect_equal(r$ell$central[["tempete"]], 0.005, tolerance = 1e-12)
  expect_equal(r$ell$central[["secheresse_sanitaire"]], 0.0048, tolerance = 1e-12)
  expect_false(is.na(r$decision$central))
  expect_false(anyNA(r$decision$ecart$central))
  # m_fond manquant en mode reference : rien n'est retire de delta, la decision n'est pas NA
  mm <- vr_mortalite(m_fond = NA_real_, m_cata = NA_real_, essence = "03")
  r2 <- risque_m(vr_ugf_l3a(mode_delta = "reference"), mortalite = mm)
  expect_false(is.na(r2$decision$central))
  expect_equal(r2$decision$ecart$central, 121.36813 / 3540 - 0.0114 - 0.02, tolerance = 1e-9)
  mm$m_cata <- 0.0165                                       # m_fond seul manquant : le calage reste, rien n'est retire
  r3 <- risque_m(vr_ugf_l3a(mode_delta = "reference"), mortalite = mm)
  expect_false(is.na(r3$decision$central))
})

test_that("portee rendue par alea (systemique / localisee), abroutissement dans la somme (4.9, documente)", {
  r <- risque_m(vr_ugf_l3a())
  expect_identical(r$portee, c(incendie = "localisee", tempete = "systemique",
                               secheresse_sanitaire = "systemique", abroutissement = "localisee"))
  expect_true("abroutissement" %in% names(r$ell$central))
})

test_that("les fonctions ifn_*() prennent min_plac, fenetre_ans et branches_mortes depuis le yml (une seule source)", {
  vp <- .vr_risque_parametres()
  expect_identical(eval(formals(ifn_mortalite)$min_plac), vp$min_plac)
  expect_identical(eval(formals(ifn_mortalite)$fenetre_ans), vp$fenetre_ans)
  expect_identical(eval(formals(ifn_accroissement_diametre)$min_plac), vp$min_plac)
  expect_identical(eval(formals(ifn_accroissement_diametre)$branches_mortes_codes), c("0", "1"))
  expect_equal(c(vp$min_plac, vp$fenetre_ans, vp$branches_mortes_max), c(30, 5, 1))   # valeurs inchangees
})

# Mutation du relecteur : l_haut ecrete a d
test_that("l_haut est ecrete a d (pas de perte annuelle attendue au-dela de la perte si sinistre)", {
  r <- risque_m(vr_ugf_l3a(), parametres = list(facteur_ell_haut = 100))
  expect_equal(r$ell$haut[["tempete"]], r$d[["tempete"]], tolerance = 1e-12)
  expect_equal(r$ell$haut[["incendie"]], r$d[["incendie"]], tolerance = 1e-12)
  m <- vr_mortalite(m_cata = 0.0165); m$m_cata_ic_haut <- 0.9           # k_haut = 81,8 : 81,8 x 0,005 > d = 0,25
  rc <- risque_m(vr_ugf_l3a(), mortalite = m)
  expect_equal(rc$ell$haut[["tempete"]], rc$d[["tempete"]], tolerance = 1e-12)
  expect_true(all(rc$ell$haut <= rc$d + 1e-15))
})

# Mutation du relecteur : frontiere de equilibre (|ecart| <= seuil, bornes incluses)
test_that("|ecart| = seuil exactement : equilibre, aux deux bornes", {
  base <- risque_m(vr_ugf_l3a(gain = 0, mode_delta = "p4"))
  e <- base$decision$ecart$central                                       # negatif
  expect_lt(e, 0)
  bas <- risque_m(vr_ugf_l3a(gain = 0, mode_delta = "p4"), parametres = list(p4 = list(seuil_decision = -e)))
  expect_identical(bas$decision$central, "equilibre")
  haut <- risque_m(vr_ugf_l3a(gain = 400, mode_delta = "p4"))
  e2 <- haut$decision$ecart$central                                      # positif
  expect_gt(e2, 0)
  eq <- risque_m(vr_ugf_l3a(gain = 400, mode_delta = "p4"), parametres = list(p4 = list(seuil_decision = e2)))
  expect_identical(eq$decision$central, "equilibre")
  expect_identical(haut$decision$central, "capitaliser")
})

# Mutation du relecteur : k non pondere dans le l applique
test_that("UGF melangee : le l applique porte le k pondere par la part de capital (1,3), pas la moyenne simple (1,25)", {
  m <- rbind(vr_mortalite(m_cata = 0.0165, essence = "CHSE"), vr_mortalite(m_cata = 0.011, essence = "HETR"))
  u <- vr_ugf_l3a()
  u$composition <- list(data.frame(essence = c("CHSE", "HETR"), part_capital = c(0.6, 0.4)))
  r <- risque_m(u, mortalite = m)
  for (a in c("tempete", "secheresse_sanitaire")) {
    base <- r$d[[a]] * r$lambda[[a]]
    expect_equal(r$ell$central[[a]], 1.3 * base, tolerance = 1e-9, info = a)
    expect_equal(r$ell$bas[[a]], 1.3 * 0.5 * base, tolerance = 1e-9, info = a)
    expect_equal(r$ell$haut[[a]], 1.3 * 1.5 * base, tolerance = 1e-9, info = a)
  }
  expect_equal(r$ell$central[["incendie"]], 0.0016, tolerance = 1e-12)   # non cale
})

test_that("calage$niveau vaut NA (jamais \"\") quand il n'y a pas de calage", {
  m <- vr_chaine_mortalite()
  r <- risque_m(vr_ugf_l3a(essence = "XXXX"), mortalite = m)
  expect_true(all(is.na(r$calage$niveau)))
  expect_false(any(r$calage$niveau %in% "", na.rm = TRUE))
  expect_true(all(is.na(r$calage$niveau_fond)))
})

test_that("D93 : une SER en minuscules est acceptee (mise en majuscules avant la deduction de la GRECO)", {
  m <- vr_chaine_mortalite()
  la <- m[m$ser == "A11", ]
  expect_equal(risque_m(vr_ugf_l3a(ser = "a11"), mortalite = m)$calage$k[["CHSE"]], vr_k_attendu(la$m_cata), tolerance = 1e-9)
  # SER absente de la sortie, GRECO deduite de la lettre minuscule : jamais la region B
  r <- risque_m(vr_ugf_l3a(ser = "a12"), mortalite = m)
  expect_equal(r$calage$k[["CHSE"]], vr_k_attendu(la$m_cata), tolerance = 1e-9)
  expect_true("ser_inconnue" %in% r$indicatif_raisons)
})

# --- Mission 266 (D120) : mortalite de fond en volume = meme regle qu'en valeur ----------------------------
test_that("volume : m_fond x V retire exactement la ou la valeur le retire (reference seul), par mode", {
  m <- vr_mortalite(m_fond = 0.0010, m_cata = 0.0165)
  V <- 200; P <- 6
  gain <- function(mode) {
    r <- risque_m(vr_ugf_l3a(capital = 10000, gain = 400, mode_delta = mode, volume_m3_ha = V,
                             production_m3_ha_an = P), mortalite = m)
    list(vol = r$volume$gain_m3_ha_an[["U1"]], val = r$decision$ecart$central)
  }
  ref <- gain("reference")
  expect_equal(ref$vol, P - 0.0010 * V, tolerance = 1e-12)
  for (mo in c("mesure_avec_sinistres", "mesure_sans_sinistres", "p4")) {
    g <- gain(mo)
    expect_equal(g$vol, P, tolerance = 1e-12)
  }
  # la valeur retire m_fond en reference seulement : l'ecart (valeur) mesure - reference = m_fond
  mes <- gain("mesure_avec_sinistres")
  expect_equal(mes$val - ref$val, 0.0010, tolerance = 1e-12)
  # m_fond manquant : rien de retire, meme en reference
  r0 <- risque_m(vr_ugf_l3a(mode_delta = "reference", volume_m3_ha = V, production_m3_ha_an = P))
  expect_equal(r0$volume$gain_m3_ha_an[["U1"]], P)
})
