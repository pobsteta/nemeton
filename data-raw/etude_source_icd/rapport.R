# Tableaux de l'étude (appelé par lancer.sh ; relançable seul, depuis la racine).
suppressPackageStartupMessages(pkgload::load_all(".", quiet = TRUE))
source("data-raw/etude_seuils_icd/calculs.R"); sain_377 <- sain
source("data-raw/etude_source_icd/calculs.R")
ICI <- path.expand("~/.cache/nemetonplateforme/m379"); D <- "data-raw/etude_source_icd"
ANNEES <- 2017:2026; MESURE <- 2018:2024; SECHES <- c(2018, 2019, 2020, 2022)
forets <- lapply(list.files(file.path(ICI, "forets"), full.names = TRUE), readRDS)
col <- function(m) (seq_along(ANNEES) - 1) * 7 + m - 3
poids <- icd_poids_defaut()

# Une ligne par forêt x essence : matrices (pixels-années x mois) de chaque source et masques sains.
lots <- unlist(lapply(forets, function(f) {
  S <- lapply(f$V, function(v) {
    x <- apply(simplify2array(lapply(6:9, function(m) v$NBR[, col(m), drop = FALSE])), c(1, 2),
               stats::median, na.rm = TRUE)
    colnames(x) <- ANNEES; x
  })
  lapply(f$essences, function(e) {
    sel <- which(f$ess == e); w <- unlist(poids[poids$essence == e, .ICD_INDICES])
    I <- lapply(f$V, function(v) lapply(4:10, function(m) {
      Xl <- lapply(setNames(.ICD_INDICES, .ICD_INDICES), function(ix) v[[ix]][sel, col(m), drop = FALSE])
      z <- .icd_z_repli(Xl, ANNEES, .ICD_PLANCHERS, f$rc[sel, , drop = FALSE])$z
      matrix(.icd_icd(lapply(z, as.vector), w), length(sel))
    }))
    M <- lapply(I, function(s) do.call(rbind, lapply(MESURE, function(a)
      sapply(s, function(v) v[, match(a, ANNEES)]))))
    sain <- lapply(S, function(s) unlist(lapply(MESURE, function(a) sain_377(s[sel, , drop = FALSE], a))))
    list(id = f$id, moitie = f$moitie, essence = e, M = M, sain = sain,
         annee = rep(MESURE, each = length(sel)))
  })
}), recursive = FALSE)

saison <- function(l) match(.ICD_MOIS[[l$essence]], 4:10)
compte <- function(l, tri, annees) {
  i <- l$sain[[tri]] & l$annee %in% annees
  compter_apparie(l$M$A[i, saison(l), drop = FALSE], l$M$B[i, saison(l), drop = FALSE], .ICD_MOIS[[l$essence]])
}
principal <- do.call(rbind, lapply(c("A", "B"), function(tri)
  do.call(rbind, lapply(list(toutes = MESURE, seches = SECHES, autres = setdiff(MESURE, SECHES)), function(an)
    do.call(rbind, lapply(c(.ICD_ESSENCES, "ensemble"), function(e) {
      L <- Filter(function(l) e == "ensemble" || l$essence == e, lots)
      cpt <- rowsum(t(vapply(L, compte, c(kA = 0, kB = 0, n = 0), tri, an)), vapply(L, `[[`, 0, "id"))
      r <- ecart_apparie(cpt)
      cbind(tri = tri, annees = paste(an, collapse = " "), nb_annees = length(an), essence = e, r,
            mot = verdict(r$ecart, r$bas, r$haut))
    }))))))

secondaires <- do.call(rbind, lapply(.ICD_ESSENCES, function(e) do.call(rbind, lapply(c("A", "B"), function(s) {
  L <- Filter(function(l) l$essence == e, lots)
  joindre <- function(moitie, an) do.call(rbind, lapply(Filter(function(l) l$moitie == moitie, L), function(l) {
    i <- l$sain$A & l$annee %in% an
    a <- l$M$A[i, saison(l), drop = FALSE]; b <- l$M$B[i, saison(l), drop = FALSE]
    manque <- is.na(a) | is.na(b); x <- if (s == "A") a else b; x[manque] <- NA; x
  }))
  seuil <- seuil_a_egalite(joindre("reglage", c(2021, 2023, 2024)), .ICD_MOIS[[e]])
  tout <- do.call(rbind, lapply(L, function(l) l$M[[s]][l$sain$A, , drop = FALSE]))
  data.frame(essence = e, source = s, seuil_5 = seuil,
    part_controle = mean(en_alerte(joindre("controle", c(2021, 2023, 2024)), .ICD_MOIS[[e]], seuil), na.rm = TRUE),
    chutes_pour_100 = 100 * chutes_un_mois(tout, -2) / nrow(tout),
    mois_perdus = mean(is.na(tout)))
}))))

bilan <- aggregate(cbind(scenes, ratees, secondes, octets) ~ source, do.call(rbind, lapply(forets, `[[`, "bilan")), sum)
write.csv(principal, file.path(D, "resultats.csv"), row.names = FALSE)
write.csv(secondaires, file.path(D, "secondaires.csv"), row.names = FALSE)
write.csv(cbind(forets = length(forets), bilan), file.path(D, "lecture.csv"), row.names = FALSE)
print(principal, digits = 3); print(secondaires, digits = 3); print(bilan)

# Compléments demandés en relecture, FAITS APRÈS AVOIR VU LES RÉSULTATS (les mots ne changent pas).
# Tri Sen2Cor, 2018-2024, seuil -2.
groupes <- c("ensemble", .ICD_ESSENCES)
du_groupe <- function(e, sans = integer(0)) Filter(function(l) (e == "ensemble" || l$essence == e) && !l$id %in% sans, lots)
mat <- function(l, s) l$M[[s]][l$sain$A, saison(l), drop = FALSE]
par_foret <- function(L, f, gabarit) rowsum(t(vapply(L, f, gabarit)), vapply(L, `[[`, 0, "id"))
ligne <- function(cas, e, sans = integer(0), apparier = TRUE) {
  r <- ecart_apparie(par_foret(du_groupe(e, sans), function(l)
    compter_apparie(mat(l, "A"), mat(l, "B"), .ICD_MOIS[[l$essence]], apparier = apparier), c(kA = 0, kB = 0, n = 0)))
  cbind(cas = cas, essence = e, r, mot = verdict(r$ecart, r$bas, r$haut))
}
complements <- do.call(rbind, c(lapply(groupes, function(e) ligne("sans_retrait", e, apparier = FALSE)),
  lapply(groupes, function(e) ligne("sans_foret_17", e, sans = 17)),
  lapply(groupes, function(e) ligne("sans_retrait_sans_foret_17", e, sans = 17, apparier = FALSE))))
communes <- do.call(rbind, lapply(groupes, function(e) {
  x <- par_foret(du_groupe(e), function(l) compter_communes(mat(l, "A"), mat(l, "B"), .ICD_MOIS[[l$essence]]),
                 c(kA = 0, kB = 0, communes = 0))
  data.frame(essence = e, t(colSums(x)))
}))
chutes <- do.call(rbind, lapply(.ICD_ESSENCES, function(e) {
  L <- du_groupe(e)
  empile <- function(s) do.call(rbind, lapply(L, function(l) {
    i <- l$sain$A; x <- l$M[[s]][i, , drop = FALSE]
    x[is.na(l$M$A[i, , drop = FALSE]) | is.na(l$M$B[i, , drop = FALSE])] <- NA; x
  }))
  a <- empile("A"); b <- empile("B")
  data.frame(essence = e, A = 100 * chutes_un_mois(a, -2) / nrow(a), B = 100 * chutes_un_mois(b, -2) / nrow(b))
}))
ecarts <- par_foret(du_groupe("ensemble"), function(l)
  compter_apparie(mat(l, "A"), mat(l, "B"), .ICD_MOIS[[l$essence]]), c(kA = 0, kB = 0, n = 0))
ecarts <- data.frame(foret = as.integer(rownames(ecarts)), part_A = ecarts[, "kA"] / ecarts[, "n"],
                     part_B = ecarts[, "kB"] / ecarts[, "n"])
f17 <- forets[[which(vapply(forets, `[[`, 0, "id") == 17)]]
perdus_17 <- vapply(f17$V, function(v) mean(is.na(v$NDVI)), 0)
write.csv(complements, file.path(D, "complements.csv"), row.names = FALSE)
write.csv(communes, file.path(D, "communes.csv"), row.names = FALSE)
write.csv(chutes, file.path(D, "chutes_communes.csv"), row.names = FALSE)
print(complements, digits = 3); print(communes); print(chutes, digits = 3); print(perdus_17)
d <- 100 * (ecarts$part_B - ecarts$part_A)
cat("ecarts par foret (points) :", nrow(ecarts), "forets ; quantiles", round(quantile(d), 2),
    "; |ecart|>=2 :", sum(abs(d) >= 2), "; B>A de 2 :", sum(d >= 2), "; A>B de 2 :", sum(d <= -2), "\n")
print(round(cbind(ecarts$foret, 100 * ecarts$part_A, 100 * ecarts$part_B)[order(-abs(d))[1:5], ], 1))
