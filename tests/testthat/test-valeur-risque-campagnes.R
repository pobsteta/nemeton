# Mission 200 : choix des campagnes t0 / t1 dans inventaire_depuis_projet(). Couches fictives.

ugf1 <- data.frame(id_ugf = "U1", surface_ugf_ha = 10)

trois_campagnes <- function() {
  p <- data.frame(plot_id = c("A", "B", "C"), id_ugf = "U1",
                  date_visite = c("2020-05-10", "2022-05-10", "2024-05-10"),
                  surface_placette_m2 = 500, stringsAsFactors = FALSE)
  a <- data.frame(plot_id = rep(c("A", "B", "C"), each = 2), tree_id = as.character(1:6),
                  espece = "QUPE", dbh_cm = c(22, 31), volume_m3 = c(0.2, 0.4),
                  statut = "vivant", stringsAsFactors = FALSE)
  list(placettes = p, arbres = a)
}

test_that("campagnes par defaut : derniere et precedente (comportement inchange)", {
  r <- inventaire_depuis_projet(trois_campagnes(), ugf1)
  expect_equal(r$dates$t1, as.Date("2024-05-10"))
  expect_equal(r$dates$t0, as.Date("2022-05-10"))
  expect_equal(nrow(r$campagnes), 3L)
})

test_that("campagne_t0 / campagne_t1 par numero ou par date", {
  r <- inventaire_depuis_projet(trois_campagnes(), ugf1, campagne_t0 = 1, campagne_t1 = 3)
  expect_equal(r$dates$t0, as.Date("2020-05-10"))
  expect_equal(unique(r$t0$id_placette), "A")
  r2 <- inventaire_depuis_projet(trois_campagnes(), ugf1,
                                 campagne_t0 = "2020-05-10", campagne_t1 = as.Date("2022-05-10"))
  expect_equal(r2$dates$t0, as.Date("2020-05-10"))
  expect_equal(r2$dates$t1, as.Date("2022-05-10"))
  expect_equal(unique(r2$t1$id_placette), "B")
})

test_that("t1 seul : t0 = la campagne d'avant ; t0 seul : t1 = la derniere", {
  r <- inventaire_depuis_projet(trois_campagnes(), ugf1, campagne_t1 = 2)
  expect_equal(r$dates$t0, as.Date("2020-05-10"))
  r2 <- inventaire_depuis_projet(trois_campagnes(), ugf1, campagne_t0 = 1)
  expect_equal(r2$dates$t1, as.Date("2024-05-10"))
  r3 <- inventaire_depuis_projet(trois_campagnes(), ugf1, campagne_t1 = 1)
  expect_null(r3$t0)
})

test_that("campagne inconnue : erreur classee qui liste les campagnes", {
  expect_error(inventaire_depuis_projet(trois_campagnes(), ugf1, campagne_t1 = 9),
               class = "nemeton_vr_campagne_inconnue")
  e <- tryCatch(inventaire_depuis_projet(trois_campagnes(), ugf1, campagne_t0 = "2021-01-01"),
                error = function(e) e)
  expect_s3_class(e, "nemeton_vr_inventaire")
  expect_match(conditionMessage(e), "2022-05-10", fixed = TRUE)
  expect_match(conditionMessage(e), "1 (2020-05-10)", fixed = TRUE)
  expect_error(inventaire_depuis_projet(trois_campagnes(), ugf1, campagne_t0 = "abc"),
               class = "nemeton_vr_campagne_inconnue")
})

test_that("t0 pas anterieur a t1 : erreur classee", {
  expect_error(inventaire_depuis_projet(trois_campagnes(), ugf1, campagne_t0 = 3, campagne_t1 = 2),
               class = "nemeton_vr_campagne_ordre")
})

test_that("projet sans inventaire : campagne demandee = erreur classee", {
  vide <- list(placettes = trois_campagnes()$placettes[0, ], arbres = trois_campagnes()$arbres[0, ])
  expect_error(inventaire_depuis_projet(vide, ugf1, campagne_t1 = 1),
               class = "nemeton_vr_campagne_inconnue")
})
