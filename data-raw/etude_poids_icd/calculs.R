# Calculs de l'étude « poids de l'ICD » : appariement, mesure, calage, verdict.
# Convention : x = contribution signée d'un indice (signe de l'ICD x écart z),
# plus x est bas, plus le pixel paraît malade. Score = somme des poids x x.

#' Quatre témoins par pixel coupé : même carré, hauteur la plus proche.
apparier_temoins <- function(cas, temoins, n = 4L, ecart_max = 3) {
  out <- vector("list", nrow(cas))
  for (i in seq_len(nrow(cas))) {
    d <- abs(temoins$h[temoins$carre == cas$carre[i]] - cas$h[i])
    ids <- temoins$id[temoins$carre == cas$carre[i]]
    ok <- which(!is.na(d) & d <= ecart_max)
    if (length(ok) < n) next
    # à hauteur égale, le tirage départage (ordre aléatoire avant le tri)
    ok <- ok[sample.int(length(ok))]
    out[[i]] <- data.frame(cas = cas$id[i], temoin = ids[ok[order(d[ok])][seq_len(n)]])
  }
  do.call(rbind, out)
}

# Matrice des différences (cas - témoin) par paire ; les paires incomplètes sont NA.
.differences <- function(Xc, Xt) Xc - Xt

#' Part des paires bien classées (cas sous le témoin), une coupe = une voix.
part_bien_classee <- function(Xc, Xt, coupe, w) {
  s <- drop(.differences(Xc, Xt) %*% w[colnames(Xc)])
  ok <- !is.na(s)
  if (!any(ok)) return(NA_real_)
  v <- (s[ok] < 0) + 0.5 * (s[ok] == 0)
  mean(tapply(v, coupe[ok], mean))
}

#' Régression logistique conditionnelle par groupe apparié, poids >= 0, somme 1.
#' `X` : une ligne par pixel ; `groupe` : groupe apparié ; `cas` : logique ;
#' `coupe` : identifiant de la coupe du groupe (chaque coupe pèse 1).
caler_poids <- function(X, groupe, cas, coupe) {
  ok <- stats::complete.cases(X)
  complet <- groupe %in% groupe[ok & cas] & groupe %in% groupe[ok & !cas]
  X <- X[ok & complet, , drop = FALSE]
  g <- match(groupe[ok & complet], unique(groupe[ok & complet]))
  cas <- cas[ok & complet]; coupe <- coupe[ok & complet]
  cg <- coupe[cas][order(g[cas])]
  pg <- as.numeric(1 / table(cg)[as.character(cg)])   # poids de chaque groupe
  # « malade » = score bas : la vraisemblance porte sur -x
  moins <- function(b) {
    eta <- -drop(X %*% b)
    lse <- log(drop(rowsum(exp(eta), g)))
    -sum(pg * (eta[cas][order(g[cas])] - lse))
  }
  grad <- function(b) {
    e <- exp(-drop(X %*% b))
    attendu <- rowsum(X * e, g) / drop(rowsum(e, g))
    colSums(pg * (X[cas, , drop = FALSE][order(g[cas]), , drop = FALSE] - attendu))
  }
  o <- stats::optim(rep(0.1, ncol(X)), moins, grad, method = "L-BFGS-B", lower = 0,
                    upper = 30)
  b <- stats::setNames(o$par, colnames(X))
  if (sum(b) <= 0) return(b * NA_real_)
  b / sum(b)
}

#' Intervalle à 95 % de f(indices de lignes), en tirant les coupes (pas les pixels).
ic_par_coupes <- function(coupe, f, n = 1000L) {
  par_coupe <- split(seq_along(coupe), coupe)
  k <- length(par_coupe)
  v <- vapply(seq_len(n), function(i) {
    tir <- par_coupe[sample.int(k, k, replace = TRUE)]
    lignes <- unlist(tir, use.names = FALSE)
    # une coupe tirée deux fois compte deux fois
    f(lignes, rep(seq_along(tir), lengths(tir)))
  }, numeric(1))
  stats::quantile(v, c(0.025, 0.975), na.rm = TRUE, names = FALSE)
}

#' Règle fixée d'avance. `gain_note`, `gain_egaux` : bornes basses du gain.
verdict <- function(n_coupes, ic_gain_note, ic_gain_egaux, minimum = 30L) {
  if (n_coupes < minimum) return("on ne peut pas conclure")
  if (isTRUE(ic_gain_note[1] > 0) && isTRUE(ic_gain_egaux[1] > 0)) "réussi" else
    "on garde la note"
}

#' L'été d'avant la coupe a-t-il déjà perdu du NBR ? `nbr` : pixels x années
#' (médiane de l'été). Référence : médiane des étés au moins deux ans avant la
#' coupe (deux au minimum). NA si l'on ne peut pas le savoir.
nbr_deja_chute <- function(nbr, annees, an_coupe, seuil = 0.1) {
  vapply(seq_len(nrow(nbr)), function(i) {
    ref <- nbr[i, annees <= an_coupe[i] - 2]
    avant <- nbr[i, annees == an_coupe[i] - 1]
    if (sum(!is.na(ref)) < 2 || !length(avant) || is.na(avant)) return(NA)
    stats::median(ref, na.rm = TRUE) - avant >= seuil
  }, logical(1))
}

#' Mois des douze mois finissant deux mois avant la coupe. Rend une matrice
#' logique pixels x (années en ligne, mois en colonnes, à plat).
fenetre_avant <- function(annees, mois, date_coupe) {
  t <- as.vector(outer(annees, mois, function(a, m) a * 12L + m))
  d <- as.integer(format(date_coupe, "%Y")) * 12L + as.integer(format(date_coupe, "%m"))
  outer(d, t, function(d, t) t <= d - 2L & t > d - 14L)
}

#' Écarts à la normale de paires coupé/témoin. Le témoin perd les mêmes mois que
#' SON pixel coupé (à partir de `date_cas`) : sinon sa normale, plus longue,
#' biaise la comparaison. `pile(indice, mois)` : pixels x années ; `cas`, `tem` :
#' lignes de la pile. Rend, par indice, un tableau (cas puis témoins) x années x
#' mois, signé comme dans l'ICD.
ecarts_paires <- function(pile, cas, tem, date_cas, annees, mois) {
  lignes <- c(cas, tem); d <- c(date_cas, date_cas)
  lapply(stats::setNames(.ICD_INDICES, .ICD_INDICES), function(ix) {
    simplify2array(lapply(mois, function(m) {
      X <- .icd_retirer_coupes(pile(ix, m)[lignes, , drop = FALSE], annees, rep(m, length(annees)), d)
      .icd_z(X, annees, .ICD_PLANCHERS[[ix]])
    }), higher = TRUE) * .ICD_SIGNES[[ix]]
  })
}

#' Médiane des mois retenus : `garde` = paires x (années x mois, à plat).
#' Rend list(Xc, Xt), paires x indices.
resumer_paires <- function(Z, garde) {
  n <- nrow(garde)
  une <- function(decale) sapply(Z, function(z) vapply(seq_len(n), function(i)
    stats::median(as.vector(z[i + decale, , ])[garde[i, ]], na.rm = TRUE), numeric(1)))
  forme <- function(x) matrix(x, n, dimnames = list(NULL, names(Z)))
  list(Xc = forme(une(0L)), Xt = forme(une(n)))
}

#' Les mois de la saison `lag` ans avant l'année de coupe `an_coupe`.
saison_avant <- function(annees, mois, an_coupe, lag) {
  outer(an_coupe - lag, rep(annees, times = length(mois)), "==")
}
