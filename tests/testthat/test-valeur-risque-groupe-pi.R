# Mission 264 (D112) : correspondance code essence -> groupe de la baisse des cours pi, dans le coeur.
testthat::local_edition(3)

test_that("vr_groupe_pi() : correspondance code par code (comme la table de l'application)", {
  attendu <- c(PIAB = "epicea", ABAL = "sapin", FASY = "hetre", QURO = "chene", QUPE = "chene", QUPU = "chene",
               PSME = "resineux_autres", PIPI = "resineux_autres", PISY = "resineux_autres", PINI = "resineux_autres",
               LADE = "resineux_autres", PIHA = "resineux_autres", PIUN = "resineux_autres",
               CONIFER_GENUS = "resineux_autres", BROADLEAF_GENUS = NA, CASA = NA, POSP = NA)
  expect_identical(vr_groupe_pi(names(attendu)), unname(attendu))
  expect_identical(vr_groupe_pi(c("piab", NA, "XXXX")), c("epicea", NA, NA))     # minuscules acceptees, inconnu : NA
  expect_identical(vr_groupe_pi(character()), character())
})

test_that("vr_groupe_pi() : chaque code des regles BD Foret est dans la table (echoue sinon)", {
  codes <- unique(vapply(nemeton:::.BDFORET_ESSENCE_RULES, function(r) r[[2]], character(1)))
  codes <- setdiff(codes, "-")                                                    # « - » = NA voulu, pas un code
  tab <- utils::read.csv(system.file("extdata", "vr_groupes_pi.csv", package = "nemeton"), stringsAsFactors = FALSE)
  expect_true(length(codes) > 0)
  expect_identical(setdiff(codes, tab$code), character())
  # les groupes rendus existent dans pi_par_groupe du coeur
  pi_groupes <- names(nemeton:::.vr_scenarios_parametres()$pi_par_groupe)
  expect_true(all(stats::na.omit(unique(vr_groupe_pi(codes))) %in% pi_groupes))
})
