# Deflateur IPC et mise en euros de t1 (spec 076 4.3, T18 ; mission 169).
source(test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

test_that("T18 : le fichier livre est lisible, date et source", {
  d <- lire_deflateur_ipc()
  expect_equal(nrow(d), 36L)
  expect_equal(range(d$annee), c(1990L, 2025L))
  expect_true(all(d$serie_id == "001764363"))
  expect_true(all(nzchar(d$source)))
  expect_equal(d$indice[d$annee == 2015L], 100)
  expect_equal(d$indice[d$annee == 2025L], 120.95)
  expect_equal(nemeton:::.vr_deflateur_base(d), 2015L)
})

test_that("T18 : deflation = indice(t1) / indice(annee du fait), a la main", {
  d <- lire_deflateur_ipc()
  expect_equal(nemeton:::.vr_deflater(1000, 2015L, d, 2025L), 1000 * 120.95 / 100, tolerance = 1e-12)
  expect_equal(nemeton:::.vr_deflater(c(500, 800), c(2025L, 2020L), d, 2025L),
               c(500, 800 * 120.95 / d$indice[d$annee == 2020L]), tolerance = 1e-12)
  dc <- vr_deflateur_croissant()
  expect_equal(nemeton:::.vr_deflater(1000, 2021L, dc, 2025L), 1000 * 1.1^4, tolerance = 1e-9)
  expect_equal(nemeton:::.vr_deflater(1000, 2021L, vr_deflateur_plat(), 2025L), 1000)
})

test_that("T18 : indice manquant -> nemeton_vr_deflateur_manquant, pas d'extrapolation", {
  d <- lire_deflateur_ipc()
  expect_error(nemeton:::.vr_deflater(1000, 2020L, d, 2026L), class = "nemeton_vr_deflateur_manquant")
  expect_error(nemeton:::.vr_deflater(1000, 1980L, d, 2025L), class = "nemeton_vr_deflateur_manquant")
  sans_2025 <- vr_deflateur_croissant()
  sans_2025 <- sans_2025[sans_2025$annee != 2025, ]
  expect_error(nemeton:::.vr_deflater(1000, 2021L, sans_2025, 2025L),
               class = "nemeton_vr_deflateur_manquant")
})

test_that("infos affichees : annee des euros, base, serie, source", {
  i <- nemeton:::.vr_deflateur_infos(vr_deflateur_croissant(), 2025L)
  expect_equal(i$annee_euros, 2025L)
  expect_equal(i$annee_base_indice, 2018L)
  expect_equal(i$serie_id, "TEST-1,1")
  i2 <- nemeton:::.vr_deflateur_infos(lire_deflateur_ipc(), 2025L)
  expect_equal(i2$annee_base_indice, 2015L)
  expect_equal(i2$serie_id, "001764363")
  expect_error(nemeton:::.vr_deflateur_infos(lire_deflateur_ipc(), 2026L),
               class = "nemeton_vr_deflateur_manquant")
})

test_that("serie de l'appelant : refusee sans serie_id ou source, ou invalide", {
  ecrire <- function(d) {
    f <- withr::local_tempfile(fileext = ".csv", .local_envir = parent.frame())
    utils::write.csv(d, f, row.names = FALSE)
    f
  }
  ok <- data.frame(annee = 2024:2025, indice = c(100, 102), serie_id = "X", source = "moi")
  expect_equal(lire_deflateur_ipc(ecrire(ok))$indice, c(100, 102))
  expect_error(lire_deflateur_ipc(ecrire(ok[, c("annee", "indice", "source")])),
               class = "nemeton_vr_deflateur_invalide")
  expect_error(lire_deflateur_ipc(ecrire(ok[, c("annee", "indice", "serie_id")])),
               class = "nemeton_vr_deflateur_invalide")
  vide <- ok
  vide$source <- ""
  expect_error(lire_deflateur_ipc(ecrire(vide)), class = "nemeton_vr_deflateur_invalide")
  neg <- ok
  neg$indice[1] <- -1
  expect_error(lire_deflateur_ipc(ecrire(neg)), class = "nemeton_vr_deflateur_invalide")
  expect_error(lire_deflateur_ipc(ecrire(rbind(ok, ok))), class = "nemeton_vr_deflateur_invalide")
  expect_error(lire_deflateur_ipc("/inexistant/x.csv"), class = "nemeton_vr_deflateur_invalide")
})
