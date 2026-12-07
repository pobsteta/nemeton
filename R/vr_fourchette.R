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
# * t0 et t1 independants (choix C9) : variances sommees, meme ddl combine ;
#   SAUF si TOUTES les placettes sont les memes aux deux dates, dans chaque UGF : variation sur
#   les ecarts apparies (amendement 45, mission 205), voir .vr_fourchette_appariee().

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

# Placettes d'un inventaire echantillonne, par UGF : liste de data.frame(id, y, w, s, surf) ou NULL
# si la fourchette est impossible (plan inconnu, valeur NA). y = valeur a l'hectare de la placette
# au prix de la grille, w = poids, s = strate, surf = surface de l'UGF (ha).
.vr_fourchette_placettes <- function(inv, grille, cap) {
  if (!isTRUE(cap$plan_connu) || length(.vr_plan_raisons(inv))) return(NULL)
  prix <- if (is.data.frame(grille)) grille else grille$prix
  plan <- .vr_capital_placettes(inv)
  cl <- .vr_capital_classe_prix(inv)[plan$ligne]
  p <- prix$prix_eur_m3[match(.vr_fourchette_cle(inv$essence[plan$ligne], cl),
                              .vr_fourchette_cle(prix$essence, prix$classe_diametre_cm))]
  plan$val_ha <- plan$vol_ha * p
  plan$strate <- if ("strate" %in% names(inv)) as.character(inv$strate[plan$ligne]) else NA_character_
  # coordonnees facultatives des placettes (metres, CRS projete) : controle de deplacement
  plan$cx <- if ("x_placette" %in% names(inv)) as.numeric(inv$x_placette[plan$ligne]) else NA_real_
  plan$cy <- if ("y_placette" %in% names(inv)) as.numeric(inv$y_placette[plan$ligne]) else NA_real_
  res <- list()
  for (u in unique(plan$id_ugf)) {
    k <- plan[plan$id_ugf == u, , drop = FALSE]
    if (anyNA(k$val_ha)) return(NULL)
    # une valeur par placette (somme des lignes essence x classe), poids et strate de la placette
    pl <- unique(k$id_placette)
    res[[as.character(u)]] <- data.frame(
      id = pl,
      y = vapply(pl, function(x) sum(k$val_ha[k$id_placette == x]), numeric(1)),
      w = vapply(pl, function(x) k$poids[k$id_placette == x][1], numeric(1)),
      s = vapply(pl, function(x) k$strate[k$id_placette == x][1], character(1)),
      cx = vapply(pl, function(x) k$cx[k$id_placette == x][1], numeric(1)),
      cy = vapply(pl, function(x) k$cy[k$id_placette == x][1], numeric(1)),
      surf = as.numeric(inv$surface_ugf_ha[plan$ligne[plan$id_ugf == u]][1]),
      stringsAsFactors = FALSE)
  }
  res
}

# Composante de variance (EUR^2) c(var, ddl) d'une UGF depuis y, w, s ; NULL si impossible
# (moins de deux placettes, ou une strate a moins de deux placettes).
.vr_fourchette_composante <- function(y, w, s, surf) {
  n <- length(y)
  if (n < 2L) return(NULL)
  if (!anyNA(s) && length(unique(s)) > 1L) {
    h <- split(seq_len(n), s)
    if (any(lengths(h) < 2L)) return(NULL)
    W <- vapply(h, function(i) sum(w[i]), numeric(1)) / sum(w)
    v <- sum(W^2 * vapply(h, function(i) .vr_fourchette_var_moy(y[i], w[i]), numeric(1)))
    ddl <- n - length(h)
  } else {
    v <- .vr_fourchette_var_moy(y, w)
    ddl <- n - 1
  }
  c(var = surf^2 * v, ddl = ddl)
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
  pl <- .vr_fourchette_placettes(inv, grille, cap)
  if (is.null(pl)) return(non)
  comp <- list()
  for (k in pl) {
    cp <- .vr_fourchette_composante(k$y, k$w, k$s, k$surf[1L])
    if (is.null(cp)) return(non)
    comp[[length(comp) + 1L]] <- cp
  }
  list(possible = TRUE, composantes = comp, echantillon = TRUE)
}

# Deplacement maximal (m) d'une placette « commune » entre deux campagnes, au-dela duquel elle n'est
# plus tenue pour la meme. VALEUR PROVISOIRE (mission 205) : elle gele au prochain essai sur une
# vraie foret a deux campagnes.
.vr_fourchette_deplacement_max_m <- 30

# Fourchette appariee de la variation (mission 205, amendement a la methode de l'amendement 31).
# Seulement si TOUTES les placettes sont les memes aux deux dates (meme jeu d'`id_placette`), dans
# chaque UGF : la variance se calcule sur les ecarts y1 - y0 (poids et strate de t1), au lieu de
# sommer deux variances independantes. Sinon, calcul independant. L'appariement suppose un
# `id_placette` stable d'une campagne a l'autre. Si les colonnes facultatives `x_placette` et
# `y_placette` (metres) existent aux deux dates et qu'une placette commune s'est deplacee de plus de
# .vr_fourchette_deplacement_max_m, avertissement `nemeton_vr_placette_deplacee` et retour au calcul
# independant. Rend list(composantes, methode = "appariee") ou NULL.
.vr_fourchette_appariee <- function(inv0, inv1, grille, cap0, cap1) {
  if (is.null(inv0)) return(NULL)
  inv0 <- as.data.frame(inv0, stringsAsFactors = FALSE)
  inv1 <- as.data.frame(inv1, stringsAsFactors = FALSE)
  if (!any(inv0$mode_inventaire == "echantillon") || !any(inv1$mode_inventaire == "echantillon")) {
    return(NULL)
  }
  p0 <- .vr_fourchette_placettes(inv0, grille, cap0)
  p1 <- .vr_fourchette_placettes(inv1, grille, cap1)
  if (is.null(p0) || is.null(p1) || !setequal(names(p0), names(p1))) return(NULL)
  if (!all(vapply(names(p1), function(u) setequal(p0[[u]]$id, p1[[u]]$id), logical(1)))) return(NULL)
  comp <- list()
  deplacees <- character()
  for (u in names(p1)) {
    a <- p0[[u]]
    b <- p1[[u]]
    ia <- match(b$id, a$id)
    dist <- sqrt((b$cx - a$cx[ia])^2 + (b$cy - a$cy[ia])^2)
    deplacees <- c(deplacees, b$id[!is.na(dist) & dist > .vr_fourchette_deplacement_max_m])
    comp[[length(comp) + 1L]] <- .vr_fourchette_composante(b$y - a$y[ia], b$w, b$s, b$surf[1L])
  }
  if (length(deplacees)) {
    rlang::warn(sprintf("Plot(s) moved by more than %g m between the two inventories, independent interval kept: %s.",
                        .vr_fourchette_deplacement_max_m, paste(sort(unique(deplacees)), collapse = ", ")),
                class = "nemeton_vr_placette_deplacee")
    return(NULL)
  }
  if (any(vapply(comp, is.null, logical(1)))) return(NULL)
  list(composantes = comp, methode = "appariee")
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
# L'element `methode` dit comment la variation a ete calculee : "independante" (t0 et t1
# independants) ou "appariee" (memes placettes aux deux dates).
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
  app <- .vr_fourchette_appariee(inv0, inv1, grille, cap0, cap1)
  c_var <- if (is.null(app)) c(c0, f1$composantes) else app$composantes
  list(vc_t0 = intervalle(centres$vc_t0, c0),
       vc_t1 = intervalle(centres$vc_t1, f1$composantes),
       variation_capital = intervalle(centres$variation_capital, c_var),
       bilan_sans_aide = intervalle(centres$bilan_sans_aide, c_var),
       methode = if (is.null(app)) "independante" else app$methode)
}
