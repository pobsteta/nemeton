# Lu par etude.R (`rapport`) : tableaux, décision du protocole et CSV.
# Rien de localisé ne sort : ni coordonnées ni identifiants de parcelle.
SECHES <- c(2018, 2019, 2020, 2022); CALMES <- setdiff(MESURE, SECHES)
fo <- lapply(list.files(file.path(CACHE, "forets"), full.names = TRUE), readRDS)
# les fenêtres qui en recouvrent une autre sont retirées (protocole, ajout daté)
fen <- forets()
garde <- sans_recouvrement(vapply(fen, `[[`, 0, "x"), vapply(fen, `[[`, 0, "y"))
cat("forêts retirées pour recouvrement :", vapply(fen[!garde], `[[`, 0, "id"), "\n")
fo <- Filter(function(f) f$id %in% vapply(fen[garde], `[[`, 0, "id"), fo)
par_foret <- list(); tab <- list()
for (e in .ICD_ESSENCES) {
  ms <- .ICD_MOIS[[e]]
  x <- Filter(function(f) !is.null(f$res[[e]]), fo)
  # une forêt compte si elle garde au moins un pixel sain évaluable les années calmes
  x <- Filter(function(f) compter(list(f$res[[e]]), ms, -2, CALMES)[1, "n"] > 0, x)
  moitie <- vapply(x, `[[`, "", "moitie"); d <- lapply(x, function(f) f$res[[e]])
  R <- d[moitie == "reglage"]; C <- d[moitie == "controle"]
  if (!length(R) || !length(C)) next
  s <- seuil_cible(R, ms, CALMES)
  icR <- intervalles(R, ms, CALMES, s); icC <- intervalles(C, ms, CALMES, s)
  icC2 <- intervalles(C, ms, CALMES, -2, B = 1000)
  p <- function(d, s, an) part(compter(d, ms, s, an))
  n <- function(d) sum(compter(d, ms, -2, CALMES)[, "n"])
  ok <- proposer(length(R), length(C), p(C, s, CALMES), p(C, -2, CALMES))
  tab[[e]] <- data.frame(essence = e, forets_reglage = length(R), forets_controle = length(C),
    pixels_annees_reglage = n(R), pixels_annees_controle = n(C),
    reglage_a_2 = p(R, -2, CALMES), controle_a_2 = p(C, -2, CALMES),
    controle_a_2_bas = icC2$part[[1]], controle_a_2_haut = icC2$part[[2]],
    seuil = s, seuil_bas = icR$seuil[[1]], seuil_haut = icR$seuil[[2]],
    reglage_au_seuil = p(R, s, CALMES), controle_au_seuil = p(C, s, CALMES),
    controle_au_seuil_bas = icC$part[[1]], controle_au_seuil_haut = icC$part[[2]],
    seches_a_2 = p(c(R, C), -2, SECHES), seches_au_seuil = p(c(R, C), s, SECHES), proposer = ok)
  for (i in seq_along(x)) {
    k <- compter(d[i], ms, -2, CALMES); ks <- compter(d[i], ms, s, CALMES)
    par_foret[[length(par_foret) + 1]] <- data.frame(essence = e, foret = x[[i]]$id, moitie = moitie[i],
      pixels_annees = k[1, "n"], alertes_a_2 = k[1, "k"], alertes_au_seuil = ks[1, "k"])
  }
}
tab <- do.call(rbind, tab)
# par année, les deux moitiés ensemble, à −2
annees <- do.call(rbind, lapply(tab$essence, function(e) {
  d <- lapply(Filter(function(f) !is.null(f$res[[e]]), fo), function(f) f$res[[e]])
  s <- tab$seuil[tab$essence == e]
  data.frame(essence = e, annee = MESURE, t(sapply(MESURE, function(a) {
    k <- compter(d, .ICD_MOIS[[e]], -2, a)
    c(pixels = sum(k[, "n"]), part_a_2 = part(k), part_au_seuil = part(compter(d, .ICD_MOIS[[e]], s, a)))
  })))
}))
ecrire <- function(x, f) utils::write.csv(x, file.path("data-raw/etude_seuils_icd", f), row.names = FALSE)
ecrire(tab, "resultats.csv"); ecrire(do.call(rbind, par_foret), "par_foret.csv"); ecrire(annees, "par_annee.csv")
print(t(tab), quote = FALSE); print(annees, row.names = FALSE)
cat("scènes lues", sum(sapply(fo, `[[`, "scenes")), "illisibles", sum(sapply(fo, `[[`, "ratees")),
    "; durée cumulée (h)", round(sum(sapply(fo, `[[`, "duree")) / 3600, 2), "\n")
# chêne : le seuil tient-il si l'on retire une forêt de réglage, ou avec une seule année ?
ch <- lapply(Filter(function(f) !is.null(f$res$chene) && f$moitie == "reglage", fo), function(f) f$res$chene)
cat("chêne, une forêt retirée :", range(sapply(seq_along(ch), function(i)
  seuil_cible(ch[-i], .ICD_MOIS$chene, CALMES))), "\n")
cat("chêne, une seule année", CALMES, ":", sapply(CALMES, function(a) seuil_cible(ch, .ICD_MOIS$chene, a)), "\n")
