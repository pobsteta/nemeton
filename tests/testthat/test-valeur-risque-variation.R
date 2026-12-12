# Spec 076 (mission 174) : variation du capital en comptes d'actifs — T13, T21, T33, T35
# au niveau de .vr_variation_capital() (bilan_valeur_risque() vient de la mission 176).
source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

ID1 <- "20000000-0000-4000-8000-000000000001"
ID2 <- "20000000-0000-4000-8000-000000000002"
inv0 <- vr_inv_plein(VR_T0)                                   # 1000 m3
inv1 <- vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700))            # 1200 m3

grille <- function(inv, p = 80) {
  suppressWarnings(.vr_grille_prix(inv, VR_T1, vr_deflateur_plat(), prix = vr_prix(p)))
}
# flux deja deflates : data.frame minimal, dates en Date
fl <- function(id, date, poste = "bois_sur_pied", montant = 8000, q = 100, essence = "CHSE") {
  data.frame(id_flux = id, poste = poste, sens = "recette", date_evenement = as.Date(date),
             montant_eur = montant, quantite = q, unite = "m3", essence = essence,
             stringsAsFactors = FALSE)
}
lot <- function(...) {
  l <- vr_lot(...)
  l$date_exploitation <- as.Date(l$date_exploitation)
  l
}
calcul <- function(flux = NULL, lots = NULL, t0 = inv0, t1 = inv1, g = grille(inv1), g0 = NULL, ...) {
  .vr_variation_capital(t0, t1, g, grille_t0 = g0, flux = flux, lots = lots,
                        t0 = VR_T0, t1 = VR_T1, ...)
}

test_that("sans flux ni lot : variation = cloture - ouverture, residu = croissance", {
  r <- calcul()
  expect_equal(r$ouverture, 80000, tolerance = 1e-9)
  expect_equal(r$cloture, 96000, tolerance = 1e-9)
  expect_equal(r$variation_capital, 16000, tolerance = 1e-9)
  expect_equal(r$prelevements, 0)
  expect_equal(r$croissance, 16000, tolerance = 1e-9)
  expect_true(is.na(r$pertes))
})

test_that("T13 : grille de t0 fournie -> reevaluation calculee ; absente -> NA, variation inchangee", {
  g0 <- grille(inv1, 70)
  avec <- calcul(g0 = g0)
  sans <- calcul()
  expect_equal(avec$reevaluation, 1200 * 80 - 1200 * 70, tolerance = 1e-9)
  expect_true(is.na(sans$reevaluation))
  expect_equal(avec$variation_capital, 16000, tolerance = 1e-9)   # hors reevaluation
  # la reevaluation est hors identite : la croissance ne depend pas de grille_t0 (mission 232)
  expect_equal(avec$croissance, 16000, tolerance = 1e-9)
  expect_equal(avec$croissance, sans$croissance, tolerance = 1e-9)
  expect_equal(avec$cloture, sans$cloture, tolerance = 1e-9)
})

test_that("mission 232 : croissance identique avec et sans grille_t0, reevaluation a la main", {
  f <- fl(ID1, "2022-06-01")
  l <- lot("L1", volume = 100, id_flux = ID1)
  g0 <- grille(inv1, 70)
  avec <- calcul(f, l, g0 = g0)
  sans <- calcul(f, l)
  expect_equal(avec$croissance, sans$croissance, tolerance = 1e-9)
  expect_equal(avec$prelevements, sans$prelevements, tolerance = 1e-9)
  # cloture 96000 a 80 EUR/m3 ; a 70 : 1200 * 70 = 84000 -> reevaluation (cloture a t1 moins cloture a t0)
  # = 12000 (lot exploite : aucun retrait)
  expect_equal(avec$reevaluation, 12000, tolerance = 1e-9)
  # identite sans le terme de reevaluation
  expect_equal(avec$ouverture + avec$croissance - avec$prelevements, avec$cloture, tolerance = 1e-9)
})

test_that("T33 : ouverture + croissance - prelevements - pertes = cloture (reevaluation hors identite)", {
  f <- fl(ID1, "2022-06-01")
  l <- lot("L1", volume = 100, id_flux = ID1)
  for (g0 in list(NULL, grille(inv1, 70))) {
    ca <- calcul(f, l, g0 = g0)
    pertes <- if (is.na(ca$pertes)) 0 else ca$pertes
    expect_equal(ca$ouverture + ca$croissance - ca$prelevements - pertes, ca$cloture,
                 tolerance = 1e-9)
    expect_equal(ca$prelevements, 100 * 80, tolerance = 1e-9)
    expect_equal(ca$cloture, 96000, tolerance = 1e-9)
  }
})

test_that("T21 : vente non exploitee -> lot retire du capital et compte en prelevement", {
  f <- fl(ID1, "2024-11-01")
  r <- calcul(f, lot("L1", volume = 100, id_flux = ID1, exploite = FALSE))
  expect_equal(r$cloture, 96000 - 100 * 80, tolerance = 1e-9)
  expect_equal(r$retrait_non_exploite, 8000, tolerance = 1e-9)
  expect_equal(r$prelevements, 8000, tolerance = 1e-9)
  expect_equal(r$variation_capital, 16000 - 8000, tolerance = 1e-9)
  expect_equal(r$lots_non_exploites$id_prelevement, "L1")
  # exploite avant t1 : pas de retrait, mais toujours un prelevement
  e <- calcul(f, lot("L1", volume = 100, id_flux = ID1, exploite = TRUE, date_exploitation = "2024-12-01"))
  expect_equal(e$cloture, 96000, tolerance = 1e-9)
  expect_equal(e$prelevements, 8000, tolerance = 1e-9)
  # date d'exploitation posterieure a t1 : encore sur pied a t1
  a <- calcul(f, lot("L1", volume = 100, id_flux = ID1, exploite = TRUE, date_exploitation = "2025-03-01"))
  expect_equal(a$cloture, 96000 - 8000, tolerance = 1e-9)
})

test_that("T21 : excedent plafonne au volume present, avec avertissement", {
  f <- fl(ID1, "2024-11-01", q = 2000)
  expect_warning(r <- calcul(f, lot("L1", volume = 2000, id_flux = ID1, exploite = FALSE)),
                 class = "nemeton_vr_vente_non_exploitee_excedent")
  expect_equal(r$cloture, 0, tolerance = 1e-9)
  expect_equal(r$retrait_non_exploite, 1200 * 80, tolerance = 1e-9)
})

test_that("T21 : le plafond est par essence, deux lots de la meme essence se partagent le volume", {
  f <- rbind(fl(ID1, "2024-11-01"), fl(ID2, "2024-11-02"))
  l <- rbind(lot("L1", volume = 700, id_flux = ID1, exploite = FALSE),
             lot("L2", volume = 700, id_flux = ID2, exploite = FALSE))
  expect_warning(r <- calcul(f, l), class = "nemeton_vr_vente_non_exploitee_excedent")
  expect_equal(r$retrait_non_exploite, 1200 * 80, tolerance = 1e-9)
  expect_equal(sum(r$lots_non_exploites$retrait_eur), 1200 * 80, tolerance = 1e-9)
})

test_that("lot non exploite d'une vente hors periode, ou sans vente : ignore", {
  r <- calcul(fl(ID1, "2018-06-01"), lot("L1", volume = 100, id_flux = ID1, exploite = FALSE))
  expect_equal(r$cloture, 96000, tolerance = 1e-9)
  expect_equal(r$prelevements, 0)
  r2 <- calcul(NULL, lot("L1", volume = 100, id_flux = NA, exploite = FALSE))
  expect_equal(r2$cloture, 96000, tolerance = 1e-9)
})

test_that("lot exploite avant t0 : pas un prelevement ; lot sans vente exploite en periode : prelevement", {
  f <- fl(ID1, "2022-06-01")
  r <- calcul(f, lot("L1", volume = 100, id_flux = ID1, exploite = TRUE, date_exploitation = "2019-06-01"))
  expect_equal(r$prelevements, 0)
  r2 <- calcul(NULL, lot("L2", volume = 50, id_flux = NA, exploite = TRUE, date_exploitation = "2023-06-01"))
  expect_equal(r2$prelevements, 50 * 80, tolerance = 1e-9)
})

test_that("lot vendu avant t0 et exploite dans ]t0, t1] : compte en prelevement (sortie physique datee)", {
  f <- fl(ID1, "2019-06-01")   # vente avant t0 : hors flux de la periode
  r <- calcul(f, lot("L1", volume = 100, id_flux = ID1, exploite = TRUE, date_exploitation = "2022-06-01"))
  expect_equal(r$prelevements, 100 * 80, tolerance = 1e-9)
  expect_equal(r$cloture, 96000, tolerance = 1e-9)
  # identite du compte
  expect_equal(r$ouverture + r$croissance - r$prelevements + 0, r$cloture, tolerance = 1e-9)
  # exploite le jour de t0 (exclu) : hors periode
  e <- calcul(f, lot("L1", volume = 100, id_flux = ID1, exploite = TRUE, date_exploitation = "2020-01-01"))
  expect_equal(e$prelevements, 0)
  # vendu avant t0 et non exploite a t1 : reste sur pied, pas de retrait
  n <- calcul(f, lot("L1", volume = 100, id_flux = ID1, exploite = FALSE))
  expect_equal(n$cloture, 96000, tolerance = 1e-9)
})

test_that("T35 : vente sans lot a plus de deux ans de t1 : aucun retrait, pas indicatif", {
  r <- calcul(fl(ID1, "2022-06-01"))
  expect_false(r$indicatif_ventes_sans_lot)
  expect_equal(r$cloture, 96000, tolerance = 1e-9)
  expect_equal(nrow(r$ventes_sans_lot_recentes), 0L)
})

test_that("T35 : vente sans lot a moins de deux ans de t1 : aucun retrait, indicatif, vente listee", {
  r <- calcul(fl(ID2, "2024-06-01"))
  expect_true(r$indicatif_ventes_sans_lot)
  expect_equal(r$cloture, 96000, tolerance = 1e-9)
  expect_equal(r$ventes_sans_lot_recentes$id_flux, ID2)
})

test_that("T35 : bornes de la fenetre de deux ans (t1 - 2 ans < date <= t1)", {
  statut <- function(d) calcul(fl(ID2, d))$indicatif_ventes_sans_lot
  expect_false(statut("2023-01-01"))   # = t1 - 2 ans : hors fenetre
  expect_true(statut("2023-01-02"))
  expect_true(statut("2025-01-01"))    # = t1 : inclus
})

test_that("T35 : une vente avec lot, ou d'un autre poste, n'est pas une vente sans lot", {
  f <- fl(ID1, "2024-06-01")
  expect_false(calcul(f, lot("L1", volume = 100, id_flux = ID1))$indicatif_ventes_sans_lot)
  expect_false(calcul(fl(ID1, "2024-06-01", poste = "bois_faconnes"))$indicatif_ventes_sans_lot)
})

test_that("affouage : la valeur sur pied delivree entre dans les prelevements, sans double compte", {
  aff <- list(valeur_sur_pied_eur = 50 * 80)
  r <- calcul(affouage = aff)
  expect_equal(r$prelevements, 4000, tolerance = 1e-9)
  expect_equal(r$variation_capital, 16000, tolerance = 1e-9)
  expect_warning(s <- calcul(affouage = list(valeur_sur_pied_eur = NA_real_)),
                 class = "nemeton_vr_prelevement_prix_absent")
  expect_true(s$affouage_non_valorise)
  expect_true(is.na(s$prelevements))   # jamais zero (C10)
  expect_true(is.na(s$croissance))
  expect_equal(s$variation_capital, 16000, tolerance = 1e-9)
  # un lot rattache a l'ecriture d'affouage n'est pas compte deux fois
  f <- fl(ID1, "2023-02-01", poste = "bois_delivres", montant = 1000, q = 50)
  d <- calcul(f, lot("L1", volume = 50, id_flux = ID1), affouage = aff)
  expect_equal(d$prelevements, 4000, tolerance = 1e-9)
})

test_that("essence sans prix : variation NA, jamais zero", {
  g <- grille(inv1)
  g$prix$prix_eur_m3 <- NA_real_
  r <- suppressWarnings(calcul(g = g))
  expect_true(is.na(r$variation_capital))
  expect_true(is.na(r$cloture))
  expect_true(is.na(r$croissance))
})

test_that("lot dont l'essence n'a pas de prix : prelevements NA et avertissement", {
  expect_warning(r <- calcul(fl(ID1, "2022-06-01"), lot("L1", essence = "ZZZZ", volume = 10, id_flux = ID1)),
                 class = "nemeton_vr_prelevement_prix_absent")
  expect_true(is.na(r$prelevements))
  expect_identical(r$lots_sans_prix, "ZZZZ")
  expect_equal(r$variation_capital, 16000, tolerance = 1e-9)
})

test_that("libelle de producteur : la correspondance traduit l'essence du lot", {
  cor <- data.frame(essence_producteur = "Chene sessile", code_essence = "CHSE", stringsAsFactors = FALSE)
  r <- calcul(fl(ID1, "2022-06-01"), lot("L1", essence = "Chene sessile", volume = 100, id_flux = ID1),
              correspondance_essences = cor)
  expect_equal(r$prelevements, 8000, tolerance = 1e-9)
})

test_that("comptes d'actifs en m3 : vente non exploitee plafonnee + affouage (mission 236)", {
  # 2000 m3 vendus non exploites sur 1200 m3 presents : retrait plafonne a 1200 m3 ; affouage 50 m3
  f <- fl(ID1, "2024-11-01", q = 2000)
  aff <- list(valeur_sur_pied_eur = 50 * 80, volume_delivre_m3 = 50)
  expect_warning(r <- calcul(f, lot("L1", volume = 2000, id_flux = ID1, exploite = FALSE), affouage = aff),
                 class = "nemeton_vr_vente_non_exploitee_excedent")
  ca <- r$comptes
  expect_equal(ca$prelevements_m3, 1200 + 50, tolerance = 1e-9)
  # croissance = (V_t1 - retrait) - V_t0 + prelevements = (1200 - 1200) - 1000 + 1250
  expect_equal(ca$croissance_m3, 1250 - 1000, tolerance = 1e-9)
  # identite en volume : V_t0 + croissance - prelevements = V_t1 apres retrait (0)
  expect_equal(1000 + ca$croissance_m3 - ca$prelevements_m3, 1200 - 1200, tolerance = 1e-9)
})
