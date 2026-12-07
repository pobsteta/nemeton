# Fourchette d'echantillonnage du bilan Valeur & risque (spec 076, par. 4.8, mission 176).
# Methode : Cochran W. G. (1977), Sampling Techniques, 3e ed., Wiley (chap. 2 echantillon
# simple, chap. 5 stratifie). Interne : aucun export.
#
# Choix (INTERFACE, amendement 31) :
# * variance ENTRE placettes, sans correction de population finie ;
# * moyenne ponderee par `poids` ; variance de la moyenne = sum(w^2 (y - m)^2) / (sum w)^2 * n / (n - 1)
#   (egale a s^2 / n quand les poids sont egaux) ;
# * stratifie (colonne `strate` complete) : sum W_h^2 v_h, W_h = part des poids de la strate,
#   Student a n - L ddl ; une strate a moins de deux placettes : pas de fourchette ;
#   `strate` partiellement vide : ignoree (echantillon simple, choix prudent et reversible) ;
# * UGF independantes : variances sommees, ddl de Welch-Satterthwaite ;
# * t0 et t1 independants (choix C9) : variances sommees, meme ddl combine.

# Cle essence | classe, comme dans .vr_capital().
.vr_fourchette_cle <- function(e, c) {
  paste(e, ifelse(is.na(c), "NA", format(c, trim = TRUE, digits = 15)), sep = "|")
}

# Variance de la moyenne ponderee de y (poids w) : un echantillon simple.
.vr_fourchette_var_moy <- function(y, w) {
  n <- length(y)
  m <- sum(w * y) / sum(w)
  sum(w^2 * (y - m)^2) / sum(w)^2 * n / (n - 1)
}

# Composantes de variance du capital d'un inventaire (en EUR^2) : liste de c(var, ddl).
# Rend list(possible, composantes, echantillon) ; possible = FALSE si la fourchette est
# impossible (plan inconnu, valeur NA, moins de deux placettes) ; echantillon = FALSE pour
# un inventaire en plein (variance nulle).
.vr_fourchette_inventaire <- function(inv, grille, cap) {
  inv <- as.data.frame(inv, stringsAsFactors = FALSE)
  if (!any(inv$mode_inventaire == "echantillon")) {
    return(list(possible = TRUE, composantes = list(), echantillon = FALSE))
  }
  non <- list(possible = FALSE, composantes = list(), echantillon = TRUE)
  if (!isTRUE(cap$plan_connu) || length(.vr_plan_raisons(inv))) return(non)

  prix <- if (is.data.frame(grille)) grille else grille$prix
  plan <- .vr_capital_placettes(inv)
  cl <- .vr_capital_classe_prix(inv)[plan$ligne]
  p <- prix$prix_eur_m3[match(.vr_fourchette_cle(inv$essence[plan$ligne], cl),
                              .vr_fourchette_cle(prix$essence, prix$classe_diametre_cm))]
  plan$val_ha <- plan$vol_ha * p
  plan$strate <- if ("strate" %in% names(inv)) as.character(inv$strate[plan$ligne]) else NA_character_
  comp <- list()
  for (u in unique(plan$id_ugf)) {
    k <- plan[plan$id_ugf == u, , drop = FALSE]
    if (anyNA(k$val_ha)) return(non)
    # une valeur par placette (somme des lignes essence x classe), poids et strate de la placette
    pl <- unique(k$id_placette)
    y <- vapply(pl, function(x) sum(k$val_ha[k$id_placette == x]), numeric(1))
    w <- vapply(pl, function(x) k$poids[k$id_placette == x][1], numeric(1))
    s <- vapply(pl, function(x) k$strate[k$id_placette == x][1], character(1))
    n <- length(pl)
    if (n < 2L) return(non)
    surf <- as.numeric(inv$surface_ugf_ha[plan$ligne[plan$id_ugf == u]][1])
    if (!anyNA(s) && length(unique(s)) > 1L) {
      h <- split(seq_len(n), s)
      if (any(lengths(h) < 2L)) return(non)
      W <- vapply(h, function(i) sum(w[i]), numeric(1)) / sum(w)
      v <- sum(W^2 * vapply(h, function(i) .vr_fourchette_var_moy(y[i], w[i]), numeric(1)))
      ddl <- n - length(h)
    } else {
      v <- .vr_fourchette_var_moy(y, w)
      ddl <- n - 1
    }
    comp[[length(comp) + 1L]] <- c(var = surf^2 * v, ddl = ddl)
  }
  list(possible = TRUE, composantes = comp, echantillon = TRUE)
}

# Demi-largeur a 95 % : Student, ddl de Welch-Satterthwaite sur les composantes retenues.
.vr_fourchette_demi <- function(composantes) {
  if (!length(composantes)) return(0)
  v <- vapply(composantes, function(x) x[["var"]], numeric(1))
  d <- vapply(composantes, function(x) x[["ddl"]], numeric(1))
  vt <- sum(v)
  if (vt <= 0) return(0)
  ddl <- vt^2 / sum(v^2 / d)
  stats::qt(0.975, ddl) * sqrt(vt)
}

# Fourchette du bilan. `centres` : liste nommee vc_t0, vc_t1, variation_capital, bilan_sans_aide
# (valeurs centrales du bilan). Rend NULL si aucun inventaire n'est echantillonne ou si le plan
# d'un inventaire echantillonne est inconnu (le statut `indicatif` est tenu par le bilan).
.vr_fourchette <- function(inv0, inv1, grille, cap0, cap1, centres) {
  f1 <- .vr_fourchette_inventaire(inv1, grille, cap1)
  f0 <- if (!is.null(inv0)) .vr_fourchette_inventaire(inv0, grille, cap0)
  if (!f1$possible || (!is.null(f0) && !f0$possible)) return(NULL)
  if (!f1$echantillon && !isTRUE(f0$echantillon)) return(NULL)
  intervalle <- function(centre, composantes) {
    if (is.null(centre) || is.na(centre)) return(c(NA_real_, NA_real_))
    centre + c(-1, 1) * .vr_fourchette_demi(composantes)
  }
  c0 <- if (!is.null(f0)) f0$composantes else list()
  list(vc_t0 = intervalle(centres$vc_t0, c0),
       vc_t1 = intervalle(centres$vc_t1, f1$composantes),
       variation_capital = intervalle(centres$variation_capital, c(c0, f1$composantes)),
       bilan_sans_aide = intervalle(centres$bilan_sans_aide, c(c0, f1$composantes)))
}
