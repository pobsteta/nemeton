# Calculs de l'étude des seuils (testés par tests/testthat/test-analysis-seuils-icd.R).
# Ils appellent les fonctions du paquet : charger nemeton avant.

# TRUE si la règle annuelle du paquet met le pixel en alerte au seuil `s` (< 0).
en_alerte <- function(M, mois, s = .ICD_SEUIL_ALERTE, persistance = .ICD_PERSISTANCE) {
  .icd_classe_annuelle(M * (.ICD_SEUIL_ALERTE / s), mois, persistance)$classe == 2
}

# `d` : liste nommée par forêt ; chaque élément = liste par année de matrices pixels x mois
# (pixels sains seulement). Rend, par forêt, pixels-années en alerte (k) et évaluables (n).
compter <- function(d, mois, s, annees, persistance = .ICD_PERSISTANCE) {
  t(vapply(d, function(f) {
    M <- do.call(rbind, f[intersect(names(f), as.character(annees))])
    if (is.null(M) || !nrow(M)) return(c(k = 0, n = 0))
    a <- en_alerte(M, mois, s, persistance)
    c(k = sum(a, na.rm = TRUE), n = sum(!is.na(a)))
  }, c(k = 0, n = 0)))
}
part <- function(cpt) sum(cpt[, "k"]) / sum(cpt[, "n"])

# Seuil de la grille dont la part est la plus proche de la cible (à égalité : le plus sévère).
seuil_cible <- function(d, mois, annees, cible = 0.05, grille = seq(-0.5, -6, by = -0.05),
                        persistance = .ICD_PERSISTANCE) {
  p <- vapply(grille, function(s) part(compter(d, mois, s, annees, persistance)), numeric(1))
  ecart <- round(abs(p - cible), 10)
  grille[max(which(ecart == min(ecart)))]
}

# Tirage des forêts avec remise : intervalle à 95 % de la part au seuil s, et du seuil.
intervalles <- function(d, mois, annees, s, cible = 0.05, B = 1000,
                        grille = seq(-0.5, -6, by = -0.05)) {
  a <- compter(d, mois, s, annees)
  G <- lapply(grille, function(g) compter(d, mois, g, annees))
  set.seed(377)
  r <- replicate(B, {
    i <- sample.int(length(d), replace = TRUE)
    p <- vapply(G, function(x) part(x[i, , drop = FALSE]), numeric(1))
    e <- round(abs(p - cible), 10)
    c(part(a[i, , drop = FALSE]), grille[max(which(e == min(e)))])
  })
  q <- apply(r, 1, stats::quantile, c(0.025, 0.975), na.rm = TRUE)
  list(part = q[, 1], seuil = q[, 2])
}

# Sain l'année N : S est le NBR d'été (matrice pixels x années, colonnes nommées).
sain <- function(S, N, chute = 0.10, plancher = 0.40) {
  col <- function(a) if (as.character(a) %in% colnames(S)) S[, as.character(a)] else rep(NA_real_, nrow(S))
  avant <- col(N - 1)
  ok <- avant >= plancher & col(N + 1) >= avant - chute & col(N + 2) >= avant - chute
  ok & !is.na(ok)
}

# Règle de décision, fixée au protocole.
proposer <- function(n_reglage, n_controle, part_nouveau, part_commun) {
  dans <- function(p) p >= 0.03 & p <= 0.07
  n_reglage >= 10 && n_controle >= 10 && isTRUE(dans(part_nouveau)) && isTRUE(!dans(part_commun))
}

# Fenêtres carrées (coin bas gauche, côté en mètres), dans l'ordre du tirage : FALSE pour celle
# qui recouvre une fenêtre déjà retenue (se toucher par un bord n'est pas se recouvrir).
sans_recouvrement <- function(x, y, cote = 1000) {
  garde <- logical(length(x))
  for (i in seq_along(x)) {
    garde[i] <- !any(abs(x[garde] - x[i]) < cote & abs(y[garde] - y[i]) < cote)
  }
  garde
}
