# Mission 172 : classement des postes et solde de gestion (T6, T17, T38), au niveau interne.
fl <- function(poste, sens, m) data.frame(poste = poste, sens = sens, montant_eur = m,
                                          stringsAsFactors = FALSE)
dep <- function(p, m) fl(p, "depense", m)
rec <- function(p, m) fl(p, "recette", m)

test_that("T6 : un flux par poste, reboisement hors du bilan de gestion", {
  f <- rbind(rec("bois_sur_pied", 1000), rec("bois_faconnes", 2000), rec("chasse_peche", 4000),
             rec("concessions", 8000), rec("autres_produits", 16000), rec("bois_delivres", 32000),
             rec("subventions", 64000),
             dep("entretien_peuplements", 10), dep("entretien_infrastructure", 20),
             dep("entretien_tourisme", 40), dep("entretien_chasse_peche", 80),
             dep("exploitation_regie", 160), dep("honoraires", 320), dep("frais_garderie", 640),
             dep("impots_fonciers", 1280), dep("assurances", 2560), dep("equipement", 5120),
             dep("tourisme_neuf", 10240), dep("reboisement", 20480))
  s <- suppressWarnings(.vr_solde_postes(f))
  expect_equal(s$recettes_gestion_eur, 63000)
  expect_equal(s$subventions_eur, 64000)
  expect_equal(s$depenses_par_ligne, list(travaux = 310, gestion = 960, impots = 1280,
                                          assurances = 2560, autres = 0))
  expect_equal(s$depenses_gestion_eur, 5110)
  expect_equal(s$investissements_durables_eur, 35840)
  expect_equal(s$solde_gestion_avec_aide_eur - s$solde_gestion_sans_aide_eur, 64000)
})

test_that("T17 : reconciliation avec le solde du sommier", {
  f <- rbind(rec("bois_sur_pied", 30000), rec("bois_delivres", 500), rec("subventions", 5000),
             dep("entretien_peuplements", 8000), dep("impots_fonciers", 2000),
             dep("reboisement", 3000), dep("equipement", 1000))
  s <- suppressWarnings(.vr_solde_postes(f))
  expect_equal(s$solde_gestion_sans_aide_eur + s$subventions_eur - s$investissements_durables_eur,
               (30000 + 500 + 5000) - (8000 + 2000 + 3000 + 1000))
})

test_that("T38 : repli de poste avertit, autres_frais reste en gestion", {
  expect_warning(s <- .vr_solde_postes(dep("autres_frais", 700)), class = "nemeton_vr_poste_de_repli")
  expect_equal(s$depenses_par_ligne$autres, 700)
  expect_equal(s$investissements_durables_eur, 0)
  expect_warning(s2 <- .vr_solde_postes(dep("equipement", 900)), class = "nemeton_vr_poste_de_repli")
  expect_equal(s2$investissements_durables_eur, 900)
  expect_equal(s2$depenses_gestion_eur, 0)
  expect_no_warning(.vr_solde_postes(dep("assurances", 10)))
  expect_no_warning(.vr_solde_postes(dep("autres_frais", 10), avertir = FALSE))
})

test_that("poste inconnu : classe par son sens ; flux vide : zeros", {
  s <- .vr_solde_postes(rbind(rec("poste_x", 100), dep("poste_y", 30)))
  expect_equal(s$recettes_gestion_eur, 100)
  expect_equal(s$depenses_par_ligne$autres, 30)
  expect_equal(.vr_solde_postes(rec("bois_sur_pied", 1)[0, ])$depenses_gestion_eur, 0)
})

# --- mission 230 : le repli n'avertit que s'il est reel ---------------------------------------
POSTES_DEDIES <- c("assurances", "desserte_equipements", "foncier")

test_that("repli reel : producteur sans postes dedies -> avertissement qui nomme poste et dedies", {
  declares <- c("autres_frais", "equipement", "reboisement")
  expect_warning(.vr_solde_postes(dep("autres_frais", 10), postes_declares = declares),
                 "autres_frais tient lieu de assurances, foncier", class = "nemeton_vr_poste_de_repli", fixed = TRUE)
  expect_warning(.vr_solde_postes(dep("equipement", 10), postes_declares = declares),
                 "equipement tient lieu de desserte_equipements", class = "nemeton_vr_poste_de_repli", fixed = TRUE)
  # un seul dedie manquant suffit, et il est le seul nomme
  expect_warning(.vr_solde_postes(dep("autres_frais", 10), postes_declares = c(declares, "assurances")),
                 "autres_frais tient lieu de foncier", class = "nemeton_vr_poste_de_repli", fixed = TRUE)
})

test_that("producteur a postes dedies : aucun avertissement, montants inchanges", {
  declares <- c("autres_frais", "equipement", POSTES_DEDIES)
  f <- rbind(dep("autres_frais", 700), dep("equipement", 900))
  expect_no_warning(s <- .vr_solde_postes(f, postes_declares = declares))
  expect_equal(s$depenses_par_ligne$autres, 700)
  expect_equal(s$investissements_durables_eur, 900)
})

test_that("postes declares inconnus (NULL) : prudence, l'ancien avertissement reste", {
  expect_warning(.vr_solde_postes(dep("autres_frais", 10)), class = "nemeton_vr_poste_de_repli")
})

test_that("mutation : la condition ancienne (tout flux autres_frais/equipement) serait detectee", {
  declares <- c("autres_frais", "equipement", POSTES_DEDIES)
  # avec l'ancienne condition cet appel avertissait ; le test echoue si elle revient
  expect_no_warning(.vr_classer_postes(dep("equipement", 1), postes_declares = declares))
  expect_identical(nrow(.vr_replis_reels(dep("autres_frais", 1), declares)), 0L)
  expect_identical(nrow(.vr_replis_reels(dep("autres_frais", 1), NULL)), 1L)
})
