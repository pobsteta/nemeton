# Spec 076 lot 3 (mission 239, rôle testeur) : tables IFN. L3-T7, T8 (cascade), T21 à T25.
# Rouge attendu : sautés tant que ifn_mortalite() / ifn_accroissement_diametre() n'existent pas.
# Interface : INTERFACE-lot3.md (argument d'injection `arbres`).
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)
testthat::local_edition(3)   # expect_warning(class =) / expect_error(class =) exigent : la classe doit etre levee

test_that("L3-T7 : mortalite IFN, deux placettes de poids egaux (m_total, SE, intervalle)", {
  skip_si_absent("ifn_mortalite")
  m <- ifn_mortalite(arbres = vr_arbres_t7(), min_plac = 2, fenetre_ans = 5)
  m <- m[1, ]
  expect_equal(m$m_pied, 3.5 / 5 / 500, tolerance = 1e-9)        # 0,0014
  expect_equal(m$m_chablis, 3 / 5 / 500, tolerance = 1e-9)       # 0,0012
  expect_equal(m$m_total, 0.0026, tolerance = 1e-9)
  expect_equal(m$se, 4.8e-4, tolerance = 1e-9)                   # SE de m_total : sum (y - R x)^2 = 0,0288
  expect_equal(m$ic_bas, 0, tolerance = 1e-12)                   # borne basse ecretee a 0
  expect_equal(m$ic_haut, 0.0026 + qt(0.975, 1) * 4.8e-4, tolerance = 1e-6)   # 0,008699
  expect_equal(m$n_placettes, 2)
  expect_identical(m$niveau, "ser")
})

test_that("L3-T7 : N, T et coupes (6) ne sont jamais comptés en mortalité", {
  skip_si_absent("ifn_mortalite")
  a <- vr_arbres_t7()
  extra <- vr_arbre_mort("PA", c(50, 50, 50), c("N", "T", "6"))
  extra$A <- 10:12
  m1 <- ifn_mortalite(arbres = a, min_plac = 2)[1, ]
  m2 <- ifn_mortalite(arbres = rbind(a, extra), min_plac = 2)[1, ]
  # le dénominateur (volume vivant) peut grandir selon la convention, le numérateur jamais
  expect_lte(m2$m_total, m1$m_total + 1e-12)
  expect_lte(m2$m_pied, m1$m_pied + 1e-12)
  expect_equal(m2$n_non_retrouves, 2)   # N et T comptes a part (colonne declaree dans INTERFACE-lot3.md ; coupes exclues)
})

test_that("L3-T8 : cascade SER -> GRECO -> national selon min_plac, niveau rendu", {
  skip_si_absent("ifn_mortalite")
  # 2 placettes dans la SER ; 28 autres dans le meme GRECO ; 30 ailleurs
  a <- rbind(vr_arbres_t7(), vr_placettes_vivantes(28, "A12", "A"), vr_placettes_vivantes(40, "B11", "B"))
  expect_identical(ifn_mortalite(arbres = a, ser = "A11", min_plac = 2)$niveau[1], "ser")
  expect_identical(ifn_mortalite(arbres = a, ser = "A11", min_plac = 30)$niveau[1], "greco")
  expect_identical(ifn_mortalite(arbres = vr_arbres_t7(), ser = "A11", min_plac = 30)$niveau[1], "national")
})

test_that("L3-T8 : essence absente -> repli sur le groupe (niveau groupe), puis NA, jamais zero", {
  skip_si_absent("ifn_mortalite")
  a <- vr_arbres_t7()                                  # feuillus (ESPAR 09) seulement
  g <- ifn_mortalite(arbres = a, essence = "02", min_plac = 2)   # feuillu absent des donnees
  expect_identical(g$niveau[1], "groupe")
  expect_false(is.na(g$m_total[1]))
  n <- ifn_mortalite(arbres = a, essence = "51", min_plac = 2)   # resineux : aucun
  expect_true(is.na(n$m_total[1]))
  expect_true(is.na(n$m_total[1]) && !identical(n$m_total[1], 0))
})

test_that("L3-T21 : accroissement des arbres sains, classe au debut d'intervalle", {
  skip_si_absent("ifn_accroissement_diametre")
  t <- ifn_accroissement_diametre(arbres = vr_arbres_t21(), min_plac = 1)
  c40 <- vr_ligne_classe(t, 40); c45 <- vr_ligne_classe(t, 45)
  expect_equal(c40$accroissement_cm_an, 0.20, tolerance = 1e-9)   # (0,16 + 0,24 + 0,20)/3, F en classe 40
  expect_equal(c40$n_arbres, 3)
  expect_equal(c45$accroissement_cm_an, 0.20, tolerance = 1e-9)   # C seul (47 - 1 = 46)
  expect_equal(c45$n_arbres, 1)
  expect_true(all(t$convention_classe == "borne_inf"))
  expect_true(all(t$grandeur == "diametre"))
  expect_true(all(t$ecorce == "sur_ecorce"))
  expect_true(all(c("essence", "classe_diametre_cm", "accroissement_cm_an", "source", "n_arbres",
                    "n_placettes") %in% names(t)))
})

test_that("L3-T21 : sans filtre, le deperissant (E) compte : classe 40 a 4 arbres, 0,16", {
  skip_si_absent("ifn_accroissement_diametre")
  t <- ifn_accroissement_diametre(arbres = vr_arbres_t21(), sains = FALSE, min_plac = 1)
  c40 <- vr_ligne_classe(t, 40)
  expect_equal(c40$accroissement_cm_an, 0.16, tolerance = 1e-9)   # (0,16 + 0,24 + 0,04 + 0,20)/4
  expect_equal(c40$n_arbres, 4)
})

test_that("L3-T21 : accident, branches mortes >= 25 % ou ombre excluent l'arbre", {
  skip_si_absent("ifn_accroissement_diametre")
  a <- vr_arbres_t21()
  a$ACCI[a$IDP == "A"] <- 1L          # A : accident
  a$LIB[a$IDP == "B"] <- 1L           # B : pas en pleine lumiere
  t <- ifn_accroissement_diametre(arbres = a, min_plac = 1)
  expect_equal(vr_ligne_classe(t, 40)$n_arbres, 1)                 # F seul
  expect_equal(vr_ligne_classe(t, 40)$accroissement_cm_an, 0.20, tolerance = 1e-9)
})

test_that("L3-T22 : arbre imputé (sans IR5) : C_passe = C13 sqrt(1 - rg), l'arbre n'est pas perdu", {
  skip_si_absent("ifn_accroissement_diametre")
  x <- vr_arbre_g("X", 31.83, 0.010); y <- vr_arbre_g("X", 31.83, NA_real_)
  y$A <- 2L; y$C13 <- x$C13
  t <- ifn_accroissement_diametre(arbres = rbind(x, y), min_plac = 1)
  # rg commun : meme placette x essence x categorie ; D_passe = D - 200 IR5 = 29,83 -> classe 25
  c25 <- vr_ligne_classe(t, 25)
  expect_equal(c25$n_arbres, 2)
  expect_equal(c25$accroissement_cm_an, 40 * 0.010, tolerance = 1e-6)
})

test_that("L3-T23 : colonnes manquantes -> erreurs nommees, jamais de repli silencieux", {
  skip_si_absent("ifn_accroissement_diametre", "ifn_mortalite")
  for (col in c("ACCI", "MORTB", "LIB")) {
    a <- vr_arbres_t21(); a[[col]] <- NULL
    expect_error(ifn_accroissement_diametre(arbres = a, min_plac = 1), class = "nemeton_ifn_filtre_sain_indisponible")
  }
  a <- vr_arbres_t7(); a$VEGET5 <- NULL
  expect_error(ifn_mortalite(arbres = a, min_plac = 2), class = "nemeton_ifn_mortalite_colonne")
})

test_that("L3-T24 : la table de T21 passe telle quelle a production_valeur(), sans indicatif pour l'ecorce", {
  skip_si_absent("ifn_accroissement_diametre", "production_valeur")
  t <- ifn_accroissement_diametre(arbres = vr_arbres_t21(), min_plac = 1)
  t$essence <- "CHSE"
  r <- vr_prod(t0 = vr_t0_l2a(), g = t[t$classe_diametre_cm %in% c(40, 45), ])
  expect_false(is.na(r$production$delta_eur_ha_an))
  expect_false(any(grepl("ecorce", r$indicatif_raisons)))
})

test_that("L3-T25 : vraie lecture (hors cache : saute) — sains >= tous arbres ; mortalite ~ controle national", {
  skip_si_absent("ifn_accroissement_diametre", "ifn_mortalite")
  skip_on_cran(); skip_on_ci()
  lire <- function(f) tryCatch(f(), error = function(e) testthat::skip(paste("IFN indisponible :", conditionMessage(e))))
  sains <- lire(function() ifn_accroissement_diametre(sains = TRUE))
  tous <- lire(function() ifn_accroissement_diametre(sains = FALSE))
  expect_gte(weighted.mean(sains$accroissement_cm_an, sains$n_arbres),
             weighted.mean(tous$accroissement_cm_an, tous$n_arbres) - 1e-9)   # borne haute de croissance ; ecart a rendre
  m <- lire(function() ifn_mortalite())
  # Controle national IGN : 0,5 %/an (13,1 Mm3/an, 2013-2021, communique du 12/10/2023), hors chablis.
  # Signe et echelle seulement ; aucun seuil code dans le package.
  mp <- sum(m$m_pied * m$n_placettes, na.rm = TRUE) / sum(m$n_placettes, na.rm = TRUE)
  expect_gt(mp, 0)
  expect_lt(mp, 0.05)
  expect_gt(mp, 0.0005)
})
