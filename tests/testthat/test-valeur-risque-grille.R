# Mission 170 (spec 076, par. 6) : grille de prix a trois niveaux, niveau fonction interne.
# Couvre le coeur de T7, T8, T22, T31, T32, T36, T37, T39 sans attendre bilan_valeur_risque().
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

inv <- function(essences, diametre = 42) {
  do.call(rbind, lapply(seq_along(essences), function(i) {
    d <- vr_inv_plein(VR_T1, c(U1 = 10), c(U1 = 10), essence = essences[i], diametre = diametre[[min(i, length(diametre))]])
    d
  }))
}
grille <- function(essences, ..., diametre = 42, deflateur = vr_deflateur_plat()) {
  suppressWarnings(.vr_grille_prix(inv(essences, diametre), VR_T1, deflateur, ...))$prix
}
vente <- function(essence, date, montant, m3, id = NULL) {
  vr_recette("bois_sur_pied", date, montant, quantite = m3, unite = "m3", essence = essence, id = id)
}
lire <- function(...) {
  skip_if_not_installed("jsonlite")
  lire_paquet_flux(vr_paquet(..., env = parent.frame()))
}

test_that("T7 : saisie > ventes de la foret > reference publique", {
  pk <- lire(list(vente("ESSB", "2023-03-01", 6000, 100), vente("ESSB", "2024-03-01", 4000, 50),
                  vente("ESSA", "2023-03-01", 1, 1), vente("ESSA", "2024-03-01", 1, 1)))
  g <- grille(c("ESSA", "ESSB", "QURO"), flux = pk$flux, lots = pk$prelevements, statut_foret = "privee",
              prix = data.frame(essence = "ESSA", prix_eur_m3 = 55, annee_prix = 2025L))
  a <- g[g$essence == "ESSA", ]; b <- g[g$essence == "ESSB", ]; q <- g[g$essence == "QURO", ]
  expect_identical(a$source, "saisie"); expect_equal(a$prix_eur_m3, 55)
  expect_identical(b$source, "ventes_foret"); expect_equal(b$prix_eur_m3, 10000 / 150)
  expect_identical(q$source, "reference_ffb"); expect_true(q$provisoire)
  expect_equal(q$prix_eur_m3, p4_prix_par_essence("privee")[["QURO"]])
  expect_false(a$provisoire); expect_false(b$provisoire)
})

test_that("T8 : essence sans prix -> NA, jamais zero, avertissement et liste", {
  expect_warning(r <- .vr_grille_prix(inv(c("ESSA", "ZZZZ")), VR_T1, vr_deflateur_plat(),
                                      prix = data.frame(essence = "ESSA", prix_eur_m3 = 55),
                                      statut_foret = "privee"), class = "nemeton_vr_prix_absent")
  expect_true(is.na(r$prix$prix_eur_m3[r$prix$essence == "ZZZZ"]))
  expect_identical(r$essences_sans_prix, "ZZZZ")
})

test_that("T22 : le prix reel remplace la grille, la grille sert sans vente", {
  ref <- p4_prix_par_essence("privee")[["QURO"]]
  avec <- lire(list(vente("QURO", "2023-03-01", 6000, 100), vente("QURO", "2024-03-01", 9000, 100)))
  g <- grille("QURO", flux = avec$flux, statut_foret = "privee")
  expect_identical(g$source, "ventes_foret"); expect_equal(g$prix_eur_m3, 75)
  sans <- lire(vr_recette("autres_produits", "2023-03-01", 1))
  g2 <- grille("QURO", flux = sans$flux, statut_foret = "privee")
  expect_identical(g2$source, "reference_ffb"); expect_equal(g2$prix_eur_m3, ref)
})

test_that("T31 : prix par essence -> avertissement ; ONF -> prix par classe de 5 cm", {
  # prix saisi sans classe pour une essence en plusieurs classes : avertissement ; une seule classe
  # (l'essence n'a qu'un prix) : aucun (mission 202, defaut 8)
  expect_warning(.vr_grille_prix(inv(c("ESSA", "ESSA"), c(32, 52)), VR_T1, vr_deflateur_plat(),
                                 prix = data.frame(essence = "ESSA", prix_eur_m3 = 55)),
                 class = "nemeton_vr_prix_moyen_toutes_classes")
  expect_no_warning(.vr_grille_prix(inv("ESSA"), VR_T1, vr_deflateur_plat(),
                                    prix = data.frame(essence = "ESSA", prix_eur_m3 = 55)),
                    class = "nemeton_vr_prix_moyen_toutes_classes")
  onf <- p4_prix_reference("publique")
  p <- function(cat) onf$prix_eur_m3[onf$essence == "chene" & onf$categorie == cat]
  # classes ONF centrees : 5 * round(d / 5) ; 42 -> 40 (30_45), 21 -> 20 (25_et_moins), 77 -> 75 (50_et_plus)
  expect_no_warning(g <- .vr_grille_prix(inv(rep("QURO", 3), c(42, 21, 77)), VR_T1, vr_deflateur_plat(),
                                         statut_foret = "publique")$prix)
  expect_equal(g$classe_diametre_cm, c(20, 40, 75))
  expect_equal(g$prix_eur_m3, c(p("25_et_moins"), p("30_45"), p("50_et_plus")))
  expect_true(all(g$source == "reference_onf"))
  # plus de trou : 22,5 a 27,5 cm = classe 25 ; 47 -> 45 ; 27,4 -> 25 ; 22,4 -> 20
  expect_no_warning(h <- .vr_grille_prix(inv(rep("QURO", 3), c(47, 27.4, 22.4)), VR_T1, vr_deflateur_plat(),
                                         statut_foret = "publique")$prix)
  expect_equal(h$classe_diametre_cm, c(20, 25, 45))
  expect_equal(h$prix_eur_m3, c(p("25_et_moins"), p("25_et_moins"), p("30_45")))
  expect_equal(.vr_prix_classes_inventaire(inv("QURO", 22.5))$classe_diametre_cm, 25)
  # hetre 35 (30_35), 40 ; resineux 20 (20_et_moins), 25 (25_et_plus)
  pr <- function(ess, cat) onf$prix_eur_m3[onf$essence == ess & onf$categorie == cat]
  gh <- .vr_grille_prix(inv(rep("FASY", 2), c(35, 40)), VR_T1, vr_deflateur_plat(), statut_foret = "publique")$prix
  expect_equal(gh$prix_eur_m3, c(pr("hetre", "30_35"), pr("hetre", "40_et_plus")))
  gs <- .vr_grille_prix(inv(rep("ABAL", 2), c(20, 25)), VR_T1, vr_deflateur_plat(), statut_foret = "publique")$prix
  expect_equal(gs$prix_eur_m3, c(pr("sapin_pectine", "20_et_moins"), pr("sapin_pectine", "25_et_plus")))
  # aucune categorie ne contient la classe (classe d'echantillon hors multiple de 5) : total + avertissement
  ech <- vr_inv_echantillon(VR_T1, essence = "QURO")
  ech$classe_diametre_cm <- 27
  expect_warning(ht <- .vr_grille_prix(ech, VR_T1, vr_deflateur_plat(), statut_foret = "publique")$prix,
                 class = "nemeton_vr_prix_moyen_toutes_classes")
  expect_equal(ht$prix_eur_m3, p("total"))
  # foret privee : jamais de classe, prix par essence et avertissement
  expect_warning(grille_privee <- .vr_grille_prix(inv("QURO"), VR_T1, vr_deflateur_plat(),
                                                  statut_foret = "privee"),
                 class = "nemeton_vr_prix_moyen_toutes_classes")
  expect_identical(grille_privee$prix$source, "reference_ffb")
})

test_that("essences absentes de la foret publique : NA, pas de repli invente", {
  expect_warning(r <- .vr_grille_prix(inv("PSME"), VR_T1, vr_deflateur_plat(), statut_foret = "publique"),
                 class = "nemeton_vr_prix_absent")
  expect_true(is.na(r$prix$prix_eur_m3)); expect_identical(r$essences_sans_prix, "PSME")
  expect_equal(.vr_grille_prix(inv("PSME"), VR_T1, vr_deflateur_plat(), statut_foret = "privee")$prix$prix_eur_m3,
               p4_prix_par_essence("privee")[["PSME"]]) |> suppressWarnings()
})

test_that("T32 : statut absent -> pas de reference, avertissement", {
  expect_warning(r <- .vr_grille_prix(inv("QURO"), VR_T1, vr_deflateur_plat()), class = "nemeton_vr_statut_absent")
  expect_true(is.na(r$prix$prix_eur_m3)); expect_true(is.na(r$prix$source))
})

test_that("T36 : prix reel = moyenne ponderee, fenetre de 3 ans, 2 ventes minimum, euros de t1", {
  defl <- vr_deflateur_croissant()
  calc <- function(ventes) {
    pk <- lire(ventes)
    grille("QURO", flux = pk$flux, statut_foret = "privee", deflateur = defl)
  }
  v <- list(vente("QURO", "2022-06-01", 6000, 100), vente("QURO", "2023-06-01", 4000, 50),
            vente("QURO", "2024-12-31", 5000, 50))
  g <- calc(v)
  expect_identical(g$source, "ventes_foret")
  expect_equal(g$prix_eur_m3, (6000 * 1.1^3 + 4000 * 1.1^2 + 5000 * 1.1) / 200)
  expect_false(g$estime)
  borne <- function(d) calc(list(vente("QURO", d, 6000, 100), vente("QURO", "2023-06-01", 4000, 50)))$source
  expect_identical(borne("2022-01-01"), "reference_ffb")   # t1 - 3 ans : exclue
  expect_identical(borne("2022-01-02"), "ventes_foret")    # incluse
  expect_identical(calc(list(v[[1]]))$source, "reference_ffb")  # une seule vente
  expect_identical(calc(list(vente("QURO", "2021-06-01", 6000, 100), vente("QURO", "2021-12-31", 4000, 50)))$source,
                   "reference_ffb")
  # vente apres t1 : hors fenetre
  expect_identical(calc(list(vente("QURO", "2025-01-02", 1, 1), vente("QURO", "2025-06-01", 1, 1)))$source,
                   "reference_ffb")
})

test_that("T36 : annee de deflateur manquante -> nemeton_vr_deflateur_manquant", {
  pk <- lire(list(vente("QURO", "2022-06-01", 6000, 100), vente("QURO", "2023-06-01", 4000, 50)))
  d <- vr_deflateur_plat(); d <- d[d$annee != 2022, ]
  expect_error(.vr_grille_prix(inv("QURO"), VR_T1, d, flux = pk$flux, statut_foret = "privee"),
               class = "nemeton_vr_deflateur_manquant")
  # t1 en 2027 sans indice 2027 : erreur, meme pour la reference (jamais de facteur 1 sans verifier t1)
  expect_error(.vr_grille_prix(inv("QURO"), as.Date("2027-01-01"), vr_deflateur_plat(), statut_foret = "privee"),
               class = "nemeton_vr_deflateur_manquant")
})

test_that("saisie et reference sont deflatees vers les euros de t1", {
  defl <- vr_deflateur_croissant()
  g <- grille("ESSA", prix = data.frame(essence = "ESSA", prix_eur_m3 = 100, annee_prix = 2023L),
              statut_foret = "privee", deflateur = defl)
  expect_equal(g$prix_eur_m3, 100 * 1.1^2)
  q <- grille("QURO", statut_foret = "publique", diametre = 42, deflateur = defl)
  onf <- p4_prix_reference("publique")
  expect_equal(q$prix_eur_m3, onf$prix_eur_m3[onf$essence == "chene" & onf$categorie == "30_45"] * 1.1)  # 2024 -> 2025
})

test_that("T37 : essence deduite des lots -> prix reel estime ; vente a lots multi-essences ignoree", {
  id1 <- "50000000-0000-4000-8000-000000000001"; id2 <- "50000000-0000-4000-8000-000000000002"
  pk <- lire(list(vente(NA, "2023-03-01", 6000, 100, id1), vente(NA, "2024-03-01", 4000, 50, id2)),
             prelevements = rbind(vr_lot("L1", "ESSB", 100, id1), vr_lot("L2", "ESSB", 50, id2)))
  g <- grille("ESSB", flux = pk$flux, lots = pk$prelevements, statut_foret = "privee")
  expect_identical(g$source, "ventes_foret"); expect_equal(g$prix_eur_m3, 10000 / 150); expect_true(g$estime)
  pk2 <- lire(list(vente(NA, "2023-03-01", 6000, 100, id1), vente(NA, "2024-03-01", 4000, 50, id2)),
              prelevements = rbind(vr_lot("L1", "ESSB", 60, id1), vr_lot("L3", "ESSC", 40, id1),
                                   vr_lot("L2", "ESSB", 50, id2)))
  g2 <- suppressWarnings(grille("ESSB", flux = pk2$flux, lots = pk2$prelevements, statut_foret = "privee"))
  expect_true(is.na(g2$prix_eur_m3))   # une seule vente exploitable, aucune reference pour ESSB
})

test_that("T39 : le parametre statut_foret l'emporte sur le descripteur", {
  expect_identical(.vr_statut_foret(NULL, list(statut_foret = "publique")), "publique")
  expect_identical(.vr_statut_foret("privee", list(statut_foret = "publique")), "privee")
  expect_identical(.vr_statut_foret("publique", NULL), "publique")
  expect_true(is.na(.vr_statut_foret(NULL, list())))
  expect_error(.vr_statut_foret("domanial"), class = "nemeton_vr_statut_invalide")
  g <- grille("QURO", statut_foret = .vr_statut_foret(NULL, list(statut_foret = "publique")))
  expect_identical(g$source, "reference_onf")
})

test_that("la correspondance d'essences du producteur est appliquee aux ventes", {
  pk <- lire(list(vente("chene_p", "2023-03-01", 6000, 100), vente("chene_p", "2024-03-01", 4000, 50)))
  g <- grille("QURO", flux = pk$flux, statut_foret = "privee",
              correspondance_essences = data.frame(essence_producteur = "chene_p", code_essence = "QURO"))
  expect_identical(g$source, "ventes_foret"); expect_equal(g$prix_eur_m3, 10000 / 150)
})

test_that("libelle du producteur absent de correspondance_essences : NA et avertissement", {
  pk <- lire(list(vente("chene_p", "2023-03-01", 6000, 100), vente("chene_p", "2024-03-01", 4000, 50),
                  vente("inconnu_p", "2023-03-01", 6000, 100), vente("inconnu_p", "2024-03-01", 4000, 50)))
  corr <- data.frame(essence_producteur = "chene_p", code_essence = "QURO")
  expect_warning(r <- .vr_grille_prix(inv(c("QURO", "ZZZZ")), VR_T1, vr_deflateur_plat(), flux = pk$flux,
                                      statut_foret = "privee", correspondance_essences = corr),
                 class = "nemeton_vr_essence_sans_correspondance")
  expect_identical(r$prix$source[r$prix$essence == "QURO"], "ventes_foret")
  expect_true(is.na(r$prix$prix_eur_m3[r$prix$essence == "ZZZZ"]))
})

test_that("ventes reelles par classe quand prelevements.csv donne la classe, sinon par essence", {
  id <- sprintf("50000000-0000-4000-8000-%012d", 1:4)
  ventes <- list(vente("QURO", "2023-03-01", 4000, 100, id[1]), vente("QURO", "2024-03-01", 6000, 100, id[2]),
                 vente("QURO", "2023-06-01", 1000, 100, id[3]), vente("QURO", "2024-06-01", 1000, 100, id[4]))
  lots <- rbind(vr_lot("L1", "QURO", 100, id[1], classe = 40), vr_lot("L2", "QURO", 100, id[2], classe = 40),
                vr_lot("L3", "QURO", 100, id[3], classe = 20), vr_lot("L4", "QURO", 100, id[4], classe = 20))
  pk <- lire(ventes, prelevements = lots)
  g <- suppressWarnings(.vr_grille_prix(inv(rep("QURO", 3), c(42, 21, 77)), VR_T1, vr_deflateur_plat(),
                                        flux = pk$flux, lots = pk$prelevements, statut_foret = "privee")$prix)
  expect_equal(g$classe_diametre_cm, c(20, 40, 75))
  expect_equal(g$prix_eur_m3, c(2000 / 200, 10000 / 200, 12000 / 400))   # 75 : prix de l'essence
  expect_true(all(g$source == "ventes_foret"))
  # classe 75 sans prix de classe : prix de l'essence, avec avertissement ; classe 40 : sans avertissement
  expect_warning(.vr_grille_prix(inv("QURO", 77), VR_T1, vr_deflateur_plat(), flux = pk$flux, lots = pk$prelevements,
                                 statut_foret = "privee"), class = "nemeton_vr_prix_moyen_toutes_classes")
  expect_no_warning(.vr_grille_prix(inv("QURO", 42), VR_T1, vr_deflateur_plat(), flux = pk$flux,
                                    lots = pk$prelevements, statut_foret = "privee"))
  # sans classe dans les lots : un seul prix par essence, pour toutes les classes
  pk2 <- lire(ventes, prelevements = rbind(vr_lot("L1", "QURO", 100, id[1]), vr_lot("L2", "QURO", 100, id[2])))
  g2 <- suppressWarnings(.vr_grille_prix(inv(rep("QURO", 2), c(42, 21)), VR_T1, vr_deflateur_plat(),
                                         flux = pk2$flux, lots = pk2$prelevements, statut_foret = "privee")$prix)
  expect_equal(g2$prix_eur_m3, c(12000 / 400, 12000 / 400))
})

test_that("libelle de lot absent de correspondance_essences : NA et avertissement", {
  id <- sprintf("50000000-0000-4000-8000-%012d", 1:2)
  pk <- lire(list(vente(NA, "2023-03-01", 6000, 100, id[1]), vente(NA, "2024-03-01", 4000, 50, id[2])),
             prelevements = rbind(vr_lot("L1", "lot_inconnu", 100, id[1]), vr_lot("L2", "lot_inconnu", 50, id[2])))
  corr <- data.frame(essence_producteur = "chene_p", code_essence = "QURO")
  expect_warning(r <- .vr_grille_prix(inv("ZZZZ"), VR_T1, vr_deflateur_plat(), flux = pk$flux,
                                      lots = pk$prelevements, statut_foret = "privee",
                                      correspondance_essences = corr),
                 class = "nemeton_vr_essence_sans_correspondance")
  expect_true(is.na(r$prix$prix_eur_m3))   # essence du lot sans correspondance : aucun prix de vente
})
