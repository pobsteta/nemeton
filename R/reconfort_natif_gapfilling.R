# Moteur natif RECONFORT, etape 3 (spec 074, sections 4 et 8) : gap-filling
# lineaire a la regle d'OTB `ImageTimeSeriesGapFilling` (`it = linear`).
# Comportement decrit par la spec, sans copie de code (ADR 0003 : repli R pur
# obligatoire, noyau Rust optionnel aux resultats identiques).

# Gap-filling lineaire d'une bande (matrice pixels x dates d'entree) sur les
# dates de sortie. Regles de la spec 074, section 4 :
# - interpolation lineaire entre la derniere date valide <= date de sortie et la
#   premiere date valide suivante ;
# - pas de valeur valide avant : la suivante ; pas apres : la precedente ;
# - aucune date valide : 0 sur toutes les dates de sortie ;
# - date d'entree egale a une date de sortie : l'entree est rangee avant (elle
#   sert de precedente si elle est valide, sinon on interpole autour) ;
# - conversion en entier : par defaut "aucune" (IOTA2 calcule les indices en float32
#   en memoire ; l int16 n est que le type d ecriture, sensors/sentinel2.py:895-907) ;
#   "trunc" (vers 0, comme la conversion flottant -> int16 d OTB) et "round"
#   (floor(x + 0.5)) restent disponibles.
.reconfort_natif_gapfill_r <- function(valeurs, valide, dates_obs, dates_sortie,
                                       conversion = c("aucune", "trunc", "round")) {
  conversion <- match.arg(conversion)
  valeurs <- as.matrix(valeurs)
  n <- nrow(valeurs)
  J <- ncol(valeurs)
  G <- length(dates_sortie)
  o <- order(as.numeric(dates_obs))  # stable : a date egale, ordre d'origine
  d <- as.numeric(dates_obs)[o]
  dg <- as.numeric(dates_sortie)
  valeurs <- valeurs[, o, drop = FALSE]
  valide <- as.matrix(valide)[, o, drop = FALSE] & !is.na(valeurs)
  # prec[, j] : indice de la derniere date valide <= j (0 = aucune) ;
  # suiv[, j] : indice de la premiere date valide >= j (0 = aucune).
  prec <- matrix(0L, n, J)
  cur <- integer(n)
  for (j in seq_len(J)) {
    cur[valide[, j]] <- j
    prec[, j] <- cur
  }
  suiv <- matrix(0L, n, J)
  cur <- integer(n)
  for (j in rev(seq_len(J))) {
    cur[valide[, j]] <- j
    suiv[, j] <- cur
  }
  ligne <- seq_len(n)
  out <- matrix(0, n, G)
  for (g in seq_len(G)) {
    k <- sum(d <= dg[g])  # entrees rangees avant la sortie
    p <- if (k >= 1L) prec[, k] else integer(n)
    s <- if (k < J) suiv[, k + 1L] else integer(n)
    vp <- valeurs[cbind(ligne, pmax(p, 1L))]
    vs <- valeurs[cbind(ligne, pmax(s, 1L))]
    dp <- d[pmax(p, 1L)]
    ds <- d[pmax(s, 1L)]
    v <- numeric(n)
    deux <- p > 0L & s > 0L
    v[deux] <- vp[deux] + (vs[deux] - vp[deux]) * (dg[g] - dp[deux]) / (ds[deux] - dp[deux])
    seul_p <- p > 0L & s == 0L
    v[seul_p] <- vp[seul_p]
    seul_s <- p == 0L & s > 0L
    v[seul_s] <- vs[seul_s]
    out[, g] <- v
  }
  .reconfort_natif_gapfill_convertir(out, conversion)
}

.reconfort_natif_gapfill_convertir <- function(x, conversion) {
  switch(conversion,
    trunc = trunc(x),
    round = floor(x + 0.5),
    aucune = x)
}

#' Gap-filled band of the native RECONFORT engine
#'
#' Internal. Linear temporal gap-filling following the rule of OTB
#' `ImageTimeSeriesGapFilling` (spec 074 section 4). Uses the Rust core when it
#' is compiled (see [nemeton_rust_disponible()]), pure R otherwise, with
#' identical results.
#'
#' @param valeurs Numeric matrix, pixels x input dates (one band).
#' @param valide Logical matrix of the same shape: `TRUE` when usable (mask 0).
#' @param dates_obs,dates_sortie `Date` vectors of the input and output dates.
#' @param conversion `"aucune"` (default: IOTA2 interpolates in float32 in memory), `"trunc"` (toward zero, OTB int16 conversion), `"round"`
#'   (floor(x + 0.5)).
#' @return Numeric matrix, pixels x output dates; a pixel without any valid date
#'   is 0 everywhere.
#' @keywords internal
#' @noRd
.reconfort_natif_gapfill <- function(valeurs, valide, dates_obs, dates_sortie,
                                     conversion = c("aucune", "trunc", "round")) {
  conversion <- match.arg(conversion)
  if (!nemeton_rust_disponible() ||
      is.null(.rust_routine("rust_gapfill_lineaire"))) {
    return(.reconfort_natif_gapfill_r(valeurs, valide, dates_obs, dates_sortie,
                                      conversion))
  }
  valeurs <- as.matrix(valeurs)
  o <- order(as.numeric(dates_obs))
  v <- valeurs[, o, drop = FALSE]
  ok <- as.matrix(valide)[, o, drop = FALSE] & !is.na(v)
  v[!ok] <- 0
  mode <- match(conversion, c("trunc", "round", "aucune")) - 1L
  r <- .Call(.rust_routine("rust_gapfill_lineaire"), as.vector(v),
             as.integer(as.vector(ok)), as.numeric(dates_obs)[o],
             as.numeric(dates_sortie), nrow(v), mode)
  matrix(r, nrow(v), length(dates_sortie))
}

#' Native engine features, from raw bands to the 134 v3 variables
#'
#' Internal. Gap-fills the six bands (shared validity mask), converts to
#' integers, then computes CRswir and CRre on the converted values
#' ([reconfort_caracteristiques_v3()] on an already regular grid, so no second
#' interpolation).
#'
#' @param obs Named list of six pixels x dates matrices (B4, B5, B6, B8A, B11,
#'   B12, scale 1/10000).
#' @inheritParams .reconfort_natif_gapfill
#' @return Matrix pixels x `2 * length(dates_sortie)`.
#' @keywords internal
#' @noRd
.reconfort_natif_caracteristiques <- function(obs, valide, dates_obs, dates_sortie,
                                              conversion = "aucune") {
  g <- lapply(obs[c("B4", "B5", "B6", "B8A", "B11", "B12")], function(m) {
    .reconfort_natif_gapfill(m, valide, dates_obs, dates_sortie, conversion)
  })
  # Grille deja reguliere : toutes les dates de sortie sont valides (un pixel sans
  # donnee vaut 0), donc min_obs ne retire jamais un pixel ; explicite ici.
  reconfort_caracteristiques_v3(g, dates_sortie, dates_sortie, min_obs = 2L)
}
