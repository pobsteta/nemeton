# Spec 076 lot 3 (mission 247) : cas limites de ifn_mortalite() / ifn_accroissement_diametre(),
# en plus des tests d'acceptation L3-T7, T8, T21 a T25. Aucun reseau : `arbres` injecte.
testthat::local_edition(3)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)

test_that("mortalite : une seule placette -> SE et intervalle NA, jamais zero", {
  m <- ifn_mortalite(arbres = vr_arbre_mort("PA", c(198, 2), c("0", "M")), min_plac = 1)
  expect_equal(m$m_pied, 2 / 5 / 200, tolerance = 1e-12)
  expect_true(is.na(m$se) && is.na(m$ic_bas) && is.na(m$ic_haut))
  expect_equal(m$n_placettes, 1)
})

test_that("mortalite : les chablis A (avant 2019) sont du chablis, jamais du pied", {
  a <- vr_arbre_mort("PA", c(190, 10), c("0", "A"))
  m <- ifn_mortalite(arbres = a, min_plac = 1)
  expect_equal(m$m_chablis, 10 / 5 / 200, tolerance = 1e-12)
  expect_equal(m$m_pied, 0)
})

test_that("mortalite : revisites avant 2015 ignorees, campagne filtrable, ligne NA sans donnee", {
  vieux <- vr_arbre_mort("PA", c(190, 10), c("0", "M"), campagne = "2012")
  m <- ifn_mortalite(arbres = vieux, min_plac = 1)
  expect_true(is.na(m$m_total))
  expect_false(identical(m$m_total, 0))
  a <- rbind(vr_arbres_t7(), vr_arbre_mort("PC", c(90, 10), c("0", "M"), campagne = "2021"))
  expect_equal(ifn_mortalite(arbres = a, campagne = 2021, min_plac = 1)$n_placettes, 1)
})

test_that("mortalite : volume et poids lus sur la ligne de premiere visite (cle IDP, A)", {
  prem <- vr_arbre_mort("PA", c(198, 2), c(NA, NA), campagne = "2015")
  rev <- data.frame(CAMPAGNE = "2020", IDP = "PA", A = 1:2, ESPAR = NA, SER = "A11", GRECO = "A",
                    VEGET = NA, VEGET5 = c("0", "M"), V = NA_real_, W = NA_real_, stringsAsFactors = FALSE)
  m <- ifn_mortalite(arbres = rbind(prem, rev), min_plac = 1)
  expect_equal(m$m_pied, 2 / 5 / 200, tolerance = 1e-12)
  expect_identical(m$campagne, "2020")
})

test_that("accroissement : sans filtre sain, les colonnes du filtre ne sont pas exigees", {
  a <- vr_arbres_t21(); a$ACCI <- NULL; a$MORTB <- NULL; a$LIB <- NULL
  t <- ifn_accroissement_diametre(arbres = a, sains = FALSE, min_plac = 1)
  expect_equal(sum(t$n_arbres), 5)
})

test_that("accroissement : MORTB = X (non observable) exclut l'arbre des sains", {
  a <- vr_arbres_t21(); a$MORTB <- as.character(a$MORTB); a$MORTB[a$IDP == "A"] <- "X"
  t <- ifn_accroissement_diametre(arbres = a, min_plac = 1)
  expect_equal(vr_ligne_classe(t, 40)$n_arbres, 2)
})

test_that("accroissement : repli GRECO puis national quand la SER n'a pas assez de placettes", {
  a <- rbind(vr_arbre_g("A", 42, 0.004, ser = "A11"), vr_arbre_g("B", 42, 0.006, ser = "A12"))
  expect_identical(ifn_accroissement_diametre(arbres = a, min_plac = 1)$niveau, c("ser", "ser"))
  t <- ifn_accroissement_diametre(arbres = a, min_plac = 2)
  expect_identical(t$niveau, c("greco", "greco"))
  expect_equal(t$accroissement_cm_an, rep(0.20, 2), tolerance = 1e-9)
})

test_that("accroissement : un arbre de poids W = 0 est exclu (pas de NaN 0/0), n_arbres inchange", {
  z <- vr_arbre_g("Z", 42, 0.004); z$W <- 0
  ref <- ifn_accroissement_diametre(arbres = vr_arbres_t21(), min_plac = 1)
  t <- ifn_accroissement_diametre(arbres = rbind(vr_arbres_t21(), z), min_plac = 1)
  expect_identical(t, ref)
  # seul arbre de la cellule, poids nul : la cellule disparait au lieu de rendre NaN
  seul <- ifn_accroissement_diametre(arbres = z, min_plac = 1)
  expect_equal(nrow(seul), 0)
  # NA de poids : exclu aussi
  n <- vr_arbre_g("N", 42, 0.004); n$W <- NA_real_
  expect_false(anyNA(ifn_accroissement_diametre(arbres = rbind(vr_arbres_t21(), n), min_plac = 1)$accroissement_cm_an))
})

# Chiffres a la main. Reference (revisite 2016, ESPAR 09, SER A11) : placette R1, V = (195, 5), M sur le 2e :
#   x = 200, y_pied = 5 -> m_fond = 5 / 5 / 200 = 0,005.
# Periode courante (campagne 2021) : C1, V = (190, 6, 4), M puis 1 (chablis) : x = 200,
#   m_pied = 6/5/200 = 0,006 ; m_chablis = 4/5/200 = 0,004 ;
#   m_cata = max(0,006 - 0,005; 0) + 0,004 = 0,005.
test_that("m_fond / m_cata : ligne de base 2015-2017 et exces de la periode courante + chablis", {
  a <- rbind(vr_arbre_mort("R1", c(195, 5), c("0", "M"), campagne = "2016"),
             vr_arbre_mort("C1", c(190, 6, 4), c("0", "M", "1"), campagne = "2021"))
  m <- ifn_mortalite(arbres = a, campagne = 2021, min_plac = 1)
  expect_equal(nrow(m), 1)
  expect_equal(m$m_fond, 0.005, tolerance = 1e-12)
  expect_equal(m$m_pied, 0.006, tolerance = 1e-12)
  expect_equal(m$m_chablis, 0.004, tolerance = 1e-12)
  expect_equal(m$m_cata, 0.005, tolerance = 1e-12)
  expect_identical(m$niveau_fond, "ser")
  expect_equal(m$n_placettes_fond, 1)
  expect_identical(m$campagne_ref, "2015,2016,2017")
  expect_true(is.na(m$m_cata_ic_bas) && is.na(m$m_cata_ic_haut))   # une placette : pas d'intervalle
})

# Deux placettes courantes : C1 (x = 200, y_pied = 6, y_chablis = 4) et C2, V = (297, 3), M (x = 300, y_pied = 3).
#   m_pied = 9/5/500 = 0,0036 ; m_chablis = 4/5/500 = 0,0016 ; m_total = 0,0052 ;
#   y = (2 ; 0,6) ; y - R x = (0,96 ; -0,96) ; SE = sqrt(1,8432 / (2 * 250^2)) = 0,00384.
#   m_pied < m_fond (0,005) : m_cata = 0 + 0,0016 ; part de la base dans m_total = min(0,0036 ; 0,005) = 0,0036 ;
#   m_cata_ic = (ic_total - 0,0036), borne a 0.
test_that("m_fond / m_cata : excedent borne a 0, intervalle de m_cata decale de la ligne de base", {
  a <- rbind(vr_arbre_mort("R1", c(195, 5), c("0", "M"), campagne = "2016"),
             vr_arbre_mort("C1", c(190, 6, 4), c("0", "M", "1"), campagne = "2021"),
             vr_arbre_mort("C2", c(297, 3), c("0", "M"), campagne = "2021"))
  m <- ifn_mortalite(arbres = a, campagne = 2021, min_plac = 1)
  expect_equal(m$m_pied, 0.0036, tolerance = 1e-12)
  expect_equal(m$m_chablis, 0.0016, tolerance = 1e-12)
  expect_equal(m$se, 0.00384, tolerance = 1e-9)
  expect_equal(m$m_fond, 0.005, tolerance = 1e-12)
  expect_equal(m$m_cata, 0.0016, tolerance = 1e-12)           # excedent (0,0036 - 0,005) borne a 0, plus les chablis
  expect_equal(m$m_cata_ic_bas, 0, tolerance = 1e-12)
  expect_equal(m$m_cata_ic_haut, 0.0052 + qt(0.975, 1) * 0.00384 - 0.0036, tolerance = 1e-9)
})

test_that("m_fond / m_cata : fenetre de reference sans placette -> NA, jamais zero", {
  a <- rbind(vr_arbre_mort("P09", c(190, 6, 4), c("0", "M", "1"), campagne = "2021"),
             vr_arbre_mort("P51", c(180, 20), c("0", "M"), essence = "51", campagne = "2021"))
  m <- ifn_mortalite(arbres = a, min_plac = 1)
  expect_identical(m$essence, c("09", "51"))                  # une ligne par essence x SER
  expect_equal(m$m_pied, c(6 / 5 / 200, 20 / 5 / 200), tolerance = 1e-12)
  expect_true(all(is.na(m$m_fond)) && all(is.na(m$m_cata)))
  expect_true(all(is.na(m$niveau_fond)))
  expect_equal(m$n_placettes_fond, c(0, 0))
})

test_that("m_fond : essence absente de la reference -> repli sur le groupe (niveau_fond = groupe)", {
  a <- rbind(vr_arbre_mort("R1", c(195, 5), c("0", "M"), essence = "09", campagne = "2016"),
             vr_arbre_mort("C1", c(190, 10), c("0", "M"), essence = "02", campagne = "2021"))
  m <- ifn_mortalite(arbres = a, campagne = 2021, min_plac = 1)
  expect_identical(m$essence, "02")
  expect_identical(m$niveau_fond, "groupe")                   # feuillu absent de la reference : groupe des feuillus
  expect_equal(m$m_fond, 0.005, tolerance = 1e-12)
  expect_equal(m$m_cata, (10 / 5 / 200 - 0.005) + 0, tolerance = 1e-12)
})

test_that("mortalite : une ligne par essence x SER, cascade propre a chaque essence", {
  a <- rbind(vr_arbre_mort("P1", c(190, 10), c("0", "M"), ser = "A11", essence = "09"),
             vr_arbre_mort("P2", c(180, 20), c("0", "M"), ser = "A12", essence = "09"),
             vr_arbre_mort("P3", c(100), c("0"), ser = "A11", essence = "51"))
  m <- ifn_mortalite(arbres = a, min_plac = 2)
  expect_identical(paste(m$essence, m$ser), c("09 A11", "09 A12", "51 A11"))
  # 09 : une placette par SER < 2 -> niveau GRECO (les deux placettes) ; 51 : une placette, national
  expect_identical(m$niveau, c("greco", "greco", "national"))
  expect_equal(m$m_pied[1:2], rep(30 / 5 / 400, 2), tolerance = 1e-12)
  expect_equal(m$m_pied[3], 0)
  # colonnes consommees par risque_valeur() / temps_rotation_capital() (INTERFACE-lot3.md, point 3)
  expect_true(all(c("essence", "m_fond", "m_cata", "m_cata_ic_bas", "m_cata_ic_haut", "niveau") %in% names(m)))
})

# D86 : periode courante par defaut = revisites posterieures a campagne_ref (2018 et suivantes), sinon l'exces est dilue.
# Reference : R17 (campagne 2017), V = (195, 5), M : x = 200, m_fond = 5 / 5 / 200 = 0,005.
# Courante : K18 (campagne 2018), V = (190, 10), M : x = 200, m_pied = 10 / 5 / 200 = 0,01 ; m_cata = 0,01 - 0,005 = 0,005.
# Si la reference etait comptee (ancien defaut) : x = 400, m_pied = 15 / 5 / 400 = 0,0075, m_cata = 0,0025.
test_that("periode courante par defaut : revisites apres campagne_ref, 2017 exclue, 2018 incluse (D86)", {
  a <- rbind(vr_arbre_mort("R17", c(195, 5), c("0", "M"), campagne = "2017"),
             vr_arbre_mort("K18", c(190, 10), c("0", "M"), campagne = "2018"))
  expect_no_warning(m <- ifn_mortalite(arbres = a, min_plac = 1))
  expect_equal(m$n_placettes, 1)
  expect_identical(m$campagne, "2018")
  expect_equal(m$m_pied, 0.01, tolerance = 1e-12)
  expect_equal(m$m_fond, 0.005, tolerance = 1e-12)
  expect_equal(m$m_cata, 0.005, tolerance = 1e-12)
  expect_equal(m$n_placettes_fond, 1)
})

test_that("periode courante par defaut : sans revisite posterieure, ligne NA (pas de repli sur la reference)", {
  a <- vr_arbre_mort("R16", c(195, 5), c("0", "M"), campagne = "2016")
  m <- ifn_mortalite(arbres = a, min_plac = 1)
  expect_true(is.na(m$m_pied) && is.na(m$m_cata))
})

test_that("campagne qui recouvre campagne_ref : avertissement nemeton_ifn_periode_recouvrement, pas d'erreur", {
  a <- rbind(vr_arbre_mort("R1", c(195, 5), c("0", "M"), campagne = "2016"),
             vr_arbre_mort("C1", c(190, 6, 4), c("0", "M", "1"), campagne = "2021"))
  expect_warning(m <- ifn_mortalite(arbres = a, campagne = 2016:2021, min_plac = 1),
                 class = "nemeton_ifn_periode_recouvrement")
  # periode 2016 + 2021 : x = 400, m_pied = 11 / 5 / 400 = 0,0055 (reference diluee), m_cata = 0,0005 + 0,004 / 2 = 0,0025
  expect_equal(m$m_pied, 0.0055, tolerance = 1e-12)
  expect_equal(m$m_cata, 0.0005 + 4 / 5 / 400, tolerance = 1e-12)
  expect_no_warning(ifn_mortalite(arbres = a, campagne = 2021, min_plac = 1))
})

# Filtres ser / greco : ils ne portent que sur les lignes de sortie, la cascade garde GRECO et national.
# Accroissement (classe 40 pour les trois placettes ; W = 10 egal) : A (SER A11, GRECO A, IR5 0,004 -> 0,16),
#   B (A12, GRECO A, 0,006 -> 0,24), C (B11, GRECO B, 0,010 -> 0,40).
#   min_plac = 2 : SER 1 placette < 2 -> GRECO A = (0,16 + 0,24) / 2 = 0,20 (2 placettes).
#   min_plac = 3 : GRECO A 2 < 3 -> national = (0,16 + 0,24 + 0,40) / 3 = 0,26667 (3 placettes).
vr_acc_filtres <- function() {
  c3 <- vr_arbre_g("C", 42, 0.010, ser = "B11"); c3$GRECO <- "B"
  rbind(vr_arbre_g("A", 42, 0.004, ser = "A11"), vr_arbre_g("B", 42, 0.006, ser = "A12"), c3)
}
test_that("filtre ser / greco : la cascade garde GRECO et national (accroissement)", {
  a <- vr_acc_filtres()
  s <- ifn_accroissement_diametre(arbres = a, ser = "A11", min_plac = 2)
  expect_equal(nrow(s), 1)
  expect_identical(s$ser, "A11")
  expect_identical(s$niveau, "greco")                         # et non "national" (0,16, base reduite a la SER)
  expect_equal(s$accroissement_cm_an, 0.20, tolerance = 1e-9)
  expect_equal(s$n_placettes, 2)
  g <- ifn_accroissement_diametre(arbres = a, greco = "A", min_plac = 3)
  expect_identical(g$ser, c("A11", "A12"))
  expect_identical(g$niveau, c("national", "national"))
  expect_equal(g$accroissement_cm_an, rep(0.8 / 3, 2), tolerance = 1e-9)
  expect_equal(g$n_placettes, c(3, 3))
  # le filtre ne change que les lignes : memes valeurs que la table complete
  tout <- ifn_accroissement_diametre(arbres = a, min_plac = 3)
  garde <- tout[tout$ser %in% c("A11", "A12"), ]
  rownames(garde) <- NULL
  expect_identical(g, garde)
})

# Mortalite (essence 09). Periode courante (2021) : P1 A11 V = (190, 10) M, P2 A12 V = (180, 20) M, P3 B11 V = (150, 50) M ;
#   x = 200 chacune. Reference (2016) : R1 A11 V = (195, 5) M, R2 A12 V = (190, 10) M, R3 B11 V = (180, 20) M.
#   min_plac = 2, ser = A11 : GRECO A : m_pied = 30 / 5 / 400 = 0,015 ; m_fond = 15 / 5 / 400 = 0,0075.
#   min_plac = 3, greco = A : national (3 placettes) : m_pied = 80 / 5 / 600 = 0,026667 ; m_fond = 35 / 5 / 600 = 0,011667.
vr_mort_filtres <- function() {
  b11 <- function(id, v, camp) vr_arbre_mort(id, v, c("0", "M"), ser = "B11", greco = "B", campagne = camp)
  rbind(vr_arbre_mort("P1", c(190, 10), c("0", "M"), ser = "A11", campagne = "2021"),
        vr_arbre_mort("P2", c(180, 20), c("0", "M"), ser = "A12", campagne = "2021"),
        b11("P3", c(150, 50), "2021"),
        vr_arbre_mort("R1", c(195, 5), c("0", "M"), ser = "A11", campagne = "2016"),
        vr_arbre_mort("R2", c(190, 10), c("0", "M"), ser = "A12", campagne = "2016"),
        b11("R3", c(180, 20), "2016"))
}
test_that("filtre ser / greco : la cascade garde GRECO et national (mortalite, m_pied et m_fond sur la meme base)", {
  a <- vr_mort_filtres()
  s <- ifn_mortalite(arbres = a, ser = "A11", min_plac = 2)
  expect_equal(nrow(s), 1)
  expect_identical(c(s$niveau, s$niveau_fond), c("greco", "greco"))
  expect_equal(s$m_pied, 0.015, tolerance = 1e-12)
  expect_equal(s$m_fond, 0.0075, tolerance = 1e-12)
  expect_equal(s$m_cata, 0.0075, tolerance = 1e-12)
  g <- ifn_mortalite(arbres = a, greco = "A", min_plac = 3)
  expect_identical(g$ser, c("A11", "A12"))
  expect_identical(c(g$niveau, g$niveau_fond), rep("national", 4))
  expect_equal(g$m_pied, rep(80 / 5 / 600, 2), tolerance = 1e-12)
  expect_equal(g$m_fond, rep(35 / 5 / 600, 2), tolerance = 1e-12)
  expect_equal(g$m_cata, rep(45 / 5 / 600, 2), tolerance = 1e-12)
  expect_equal(g$n_placettes, c(3, 3))
  expect_equal(g$n_placettes_fond, c(3, 3))
})

test_that("essence a plusieurs codes avec plusieurs SER : produit croise, sans recyclage", {
  a <- rbind(vr_arbre_mort("P1", c(190, 10), c("0", "M"), ser = "A11", essence = "09"),
             vr_arbre_mort("P2", c(180, 20), c("0", "M"), ser = "A12", essence = "09"),
             vr_arbre_mort("P3", c(90, 10), c("0", "M"), ser = "A11", essence = "51"))
  m <- ifn_mortalite(arbres = a, ser = c("A11", "A12"), essence = c("09", "51"), min_plac = 1)
  expect_identical(paste(m$essence, m$ser), c("09 A11", "09 A12", "51 A11", "51 A12"))
  expect_identical(m$niveau, c("ser", "ser", "ser", "greco"))   # 51 absent de A12 : repli GRECO (une placette suffit)
  expect_equal(m$m_pied[4], 10 / 5 / 100, tolerance = 1e-12)
})
