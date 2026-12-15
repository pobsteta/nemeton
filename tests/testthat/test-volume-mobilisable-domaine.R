# Tests volume_mobilisable(taux_mode = "domaine") — spec 040 D10, mission 268.

.vmd_unit <- function(espar = "09", p1 = 300) {
  sf::st_sf(P1 = p1, espar = espar, geometry = sf::st_sfc(sf::st_polygon(list(
    rbind(c(0, 0), c(100, 0), c(100, 100), c(0, 100), c(0, 0)))), crs = 2154))
}

test_that("cas d'école : 1 ha de hêtraie, 10 ans, ~33 m3 en mode domaine", {
  u <- .vmd_unit("09")
  dom <- volume_mobilisable(u, horizon_ans = 10, taux_mode = "domaine")
  ess <- volume_mobilisable(u, horizon_ans = 10)
  expect_equal(dom$volume_mobilisable, 33, tolerance = 0.05)
  expect_gt(dom$volume_mobilisable, 10 * ess$volume_mobilisable)
  expect_equal(attr(dom, "niveau_prelevement"), "national")
})

test_that("défaut inchangé : taux_mode = 'essence' égale l'appel sans argument", {
  u <- .vmd_unit("09")
  a <- volume_mobilisable(u, horizon_ans = 10)
  b <- volume_mobilisable(u, horizon_ans = 10, taux_mode = "essence")
  expect_identical(a$volume_mobilisable, b$volume_mobilisable)
  expect_equal(a$volume_mobilisable, 2.493, tolerance = 1e-3)
  expect_identical(names(formals(volume_mobilisable))[1:11],
                   c("units", "volume_col", "unite", "taux_prelevement",
                     "horizon_ans", "espar_field", "ser", "min_plac",
                     "na_policy", "p1_max_plausible", "column_name"))
})

test_that("cascade : un SER connu donne le taux du SER, sinon GRECO puis national", {
  u <- .vmd_unit("09", p1 = 700)
  ref_ser <- ifn_production_reference("C30", "prel_vidange", "tous",
                                      n_campagnes = 10L)
  expect_equal(ref_ser$niveau_utilise, "ser")
  out <- volume_mobilisable(u, horizon_ans = 1, ser = "C30",
                            taux_mode = "domaine")
  expect_equal(out$volume_mobilisable, ref_ser$valeur, tolerance = 1e-6)
  expect_equal(attr(out, "niveau_prelevement"), "ser")
  # SER inconnue, GRECO connue : repli GRECO
  g <- volume_mobilisable(u, horizon_ans = 1, ser = "C99",
                          taux_mode = "domaine")
  expect_equal(attr(g, "niveau_prelevement"), "greco")
  # min_plac énorme : tout échelon direct est refusé, national
  n <- volume_mobilisable(u, horizon_ans = 1, ser = "C30", min_plac = 1e9,
                          taux_mode = "domaine")
  expect_equal(attr(n, "niveau_prelevement"), "national")
})

test_that("essences génériques : taux en mode domaine, raison dite en mode essence", {
  u <- .vmd_unit("Feuillus")
  dom <- volume_mobilisable(u, horizon_ans = 10, taux_mode = "domaine")
  expect_equal(dom$volume_mobilisable, 33, tolerance = 0.05)
  # tout générique : erreur qui dit la raison (comportement d'abort inchangé)
  expect_error(volume_mobilisable(u, horizon_ans = 10), "Generic labels")
  # mélange : avertissement qui dit la raison, NA pour le générique
  mix <- rbind(.vmd_unit("09"), .vmd_unit("Feuillus"))
  expect_warning(
    ess <- volume_mobilisable(mix, horizon_ans = 10), "generic label"
  )
  expect_true(is.na(ess$volume_mobilisable[2]))
  expect_false(is.na(ess$volume_mobilisable[1]))
  # Les autres libellés génériques aussi
  for (lib in c("Conifères", "Mixte", "BROADLEAF_GENUS", "CONIFER_GENUS")) {
    d <- volume_mobilisable(.vmd_unit(lib), horizon_ans = 10,
                            taux_mode = "domaine")
    expect_false(is.na(d$volume_mobilisable), info = lib)
  }
})

test_that("mode domaine : pas de colonne essence requise, plafond par P1, m3_ha", {
  u <- .vmd_unit("09", p1 = 20)
  u$espar <- NULL
  out <- volume_mobilisable(u, unite = "m3_ha", horizon_ans = 10,
                            taux_mode = "domaine")
  expect_equal(out$volume_mobilisable, 20)  # 33 plafonné à P1 = 20
})

test_that("taux saisi : taux_mode est ignoré", {
  u <- .vmd_unit("09")
  a <- volume_mobilisable(u, taux_prelevement = 4, horizon_ans = 10)
  b <- volume_mobilisable(u, taux_prelevement = 4, horizon_ans = 10,
                          taux_mode = "domaine")
  expect_equal(a$volume_mobilisable, b$volume_mobilisable)
  expect_error(volume_mobilisable(u, horizon_ans = 10, taux_mode = "autre"))
})
