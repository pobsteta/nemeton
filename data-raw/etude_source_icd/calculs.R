# Calculs de la comparaison des sources Sentinel-2 pour l'ICD (mission 379).
# M : une ligne par pixel-année, une colonne par mois de saison (ICD mensuel, une seule source).
# Les fonctions `.icd_*` sont celles du paquet (charger avec devtools::load_all()).

# Alerte annuelle du paquet, au seuil s (comme l'étude des seuils de la 377).
en_alerte <- function(M, mois, s) {
  .icd_classe_annuelle(M * (.ICD_SEUIL_ALERTE / s), mois)$classe == 2
}

# Seuil propre à une source : celui dont la part de pixels-années sains en alerte est la plus
# proche de `cible` ; à égalité, le plus bas (le plus prudent).
seuil_a_egalite <- function(M, mois, cible = 0.05, grille = seq(-8, -0.5, by = 0.05)) {
  part <- vapply(grille, function(s) mean(en_alerte(M, mois, s), na.rm = TRUE), numeric(1))
  grille[which.min(abs(part - cible))]
}

# Chutes d'un seul mois : un mois sous le seuil, entre deux mois lus et au-dessus.
chutes_un_mois <- function(M, s) {
  M <- as.matrix(M)
  if (ncol(M) < 3L) return(0L)
  i <- 2:(ncol(M) - 1L)
  sum(M[, i] < s & M[, i - 1L] >= s & M[, i + 1L] >= s, na.rm = TRUE)
}

# Une ligne par source, chacune à son propre seuil. `sources` : liste nommée de matrices sur les
# mêmes pixels-années et les mêmes mois ; un mois illisible dans une source est retiré de toutes.
comparer_sources <- function(sources, mois, cible = 0.05) {
  manque <- Reduce(`|`, lapply(sources, is.na))
  do.call(rbind, lapply(names(sources), function(n) {
    M <- as.matrix(sources[[n]])
    perdu <- mean(is.na(M))
    M[manque] <- NA
    s <- seuil_a_egalite(M, mois, cible)
    data.frame(source = n, seuil = s, part_alerte = mean(en_alerte(M, mois, s), na.rm = TRUE),
               chutes_un_mois = chutes_un_mois(M, s), part_mois_perdus = perdu)
  }))
}

# Deux matrices des mêmes pixels-années : un mois illisible dans l'une est retiré des deux, puis seuls
# restent les pixels-années évaluables par les deux. Rend les alertes au seuil s.
# `apparier = FALSE` laisse à chaque source ses mois (complément fait après avoir vu les résultats).
compter_apparie <- function(Ma, Mb, mois, s = -2, apparier = TRUE) {
  Ma <- as.matrix(Ma); Mb <- as.matrix(Mb)
  manque <- is.na(Ma) | is.na(Mb)
  if (apparier) { Ma[manque] <- NA; Mb[manque] <- NA }
  a <- en_alerte(Ma, mois, s); b <- en_alerte(Mb, mois, s)
  ok <- !is.na(a) & !is.na(b)
  c(kA = sum(a[ok]), kB = sum(b[ok]), n = sum(ok))
}

# Alertes des deux sources sur les mois communs : combien sont les mêmes pixels-années.
compter_communes <- function(Ma, Mb, mois, s = -2) {
  Ma <- as.matrix(Ma); Mb <- as.matrix(Mb)
  manque <- is.na(Ma) | is.na(Mb)
  Ma[manque] <- NA; Mb[manque] <- NA
  a <- en_alerte(Ma, mois, s); b <- en_alerte(Mb, mois, s)
  ok <- !is.na(a) & !is.na(b)
  c(kA = sum(a[ok]), kB = sum(b[ok]), communes = sum(a[ok] & b[ok]))
}

# `cpt` : une ligne par forêt (kA, kB, n). Parts, écart B - A et intervalle à 95 % (tirage des forêts).
ecart_apparie <- function(cpt, tirages = 1000, graine = 379) {
  ecart <- function(x) (sum(x[, "kB"]) - sum(x[, "kA"])) / sum(x[, "n"])
  set.seed(graine)
  r <- replicate(tirages, ecart(cpt[sample.int(nrow(cpt), replace = TRUE), , drop = FALSE]))
  q <- stats::quantile(r, c(0.025, 0.975), na.rm = TRUE, names = FALSE)
  data.frame(forets = nrow(cpt), n = sum(cpt[, "n"]), part_A = sum(cpt[, "kA"]) / sum(cpt[, "n"]),
             part_B = sum(cpt[, "kB"]) / sum(cpt[, "n"]), ecart = ecart(cpt), bas = q[1], haut = q[2])
}

# Les mots du protocole.
verdict <- function(ecart, bas, haut, marge = 0.02) {
  if (bas > 0 && ecart >= marge) return("plus")
  if (haut < 0 && ecart <= -marge) return("moins")
  if (bas >= -marge && haut <= marge) return("autant")
  "on ne peut pas dire"
}
