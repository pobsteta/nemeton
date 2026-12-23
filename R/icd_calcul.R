# ICD : calculs purs (matrices et vecteurs), sans disque ni reseau (spec 071).

# Mediane par ligne, NA ignores ; NA si la ligne est entierement NA.
# matrixStats (Suggests) si installe, sinon repli base ; memes valeurs.
.icd_med_lignes <- function(M) {
  if (!is.matrix(M)) M <- matrix(M, ncol = 1L)
  if (.icd_a_matrixstats()) {
    return(matrixStats::rowMedians(M, na.rm = TRUE))
  }
  .icd_med_lignes_base(M)
}

.icd_a_matrixstats <- function() requireNamespace("matrixStats", quietly = TRUE)

.icd_med_lignes_base <- function(M) {
  apply(M, 1L, function(v) if (all(is.na(v))) NA_real_ else stats::median(v, na.rm = TRUE))
}

# Composite mensuel (note, section 5) : mediane des valeurs valides des
# images du mois. `M` : cellules x images. Un mois sans image valide reste NA.
.icd_composite <- function(M) .icd_med_lignes(M)

# Codes SUFOSAT AAJJJ (annee sur deux chiffres, jour de l'annee) <-> Date :
# les fonctions de la spec 070, sans recopie. 0 et NA = jamais coupe ; un code
# invalide (jour hors 1..366) est une erreur.
.icd_yyddd_vers_date <- function(x) reconfort_coupe_decoder(as.numeric(x))$date

.icd_date_vers_yyddd <- function(d) reconfort_coupe_encoder(as.Date(d))

# Retire du calcul un pixel a partir du mois de sa coupe (note, section 6).
# `X` : cellules x annees pour UN mois `mois` ; `annees` : annee de chaque
# colonne ; `date_coupe` : Date par cellule (NA = jamais coupe).
.icd_retirer_coupes <- function(X, annees, mois, date_coupe) {
  if (is.null(date_coupe)) return(X)
  X[.icd_est_coupe(annees, mois, date_coupe)] <- NA_real_
  X
}

# Matrice cellules x annees : TRUE des le mois de la coupe.
.icd_est_coupe <- function(annees, mois, date_coupe) {
  dm <- as.integer(format(date_coupe, "%Y")) * 12L +
    as.integer(format(date_coupe, "%m"))
  outer(dm, as.integer(annees) * 12L + as.integer(mois),
        function(d, t) !is.na(d) & t >= d)
}

# Anomalie standardisee (note, section 6), un indice, un mois.
#   z = (x - mediane des autres annees) / max(MAD * 1,4826 ; plancher)
# `X` : cellules x annees. La reference d'une annee est l'ensemble des autres
# annees (ou des `annees_reference` privees de l'annee elle-meme). Moins de
# `min_ref` annees de reference valides : NA.
.icd_z <- function(X, annees, plancher, annees_reference = NULL,
                   min_ref = .ICD_MIN_REF) {
  if (!is.matrix(X)) X <- matrix(X, ncol = 1L)
  N <- .icd_normale(X, annees, annees_reference, min_ref)
  (X - N$med) / pmax(N$mad, plancher)
}

# Normale propre de chaque pixel et de chaque annee : mediane et MAD x 1,4826
# des autres annees ; NA sous `min_ref` annees de reference valides.
.icd_normale <- function(X, annees, annees_reference = NULL,
                         min_ref = .ICD_MIN_REF) {
  stopifnot(ncol(X) == length(annees))
  ref_ok <- if (is.null(annees_reference)) rep(TRUE, length(annees))
            else annees %in% annees_reference
  med <- mad <- matrix(NA_real_, nrow(X), ncol(X))
  for (j in seq_along(annees)) {
    cols <- which(ref_ok & seq_along(annees) != j)
    if (length(cols) < min_ref) next
    R <- X[, cols, drop = FALSE]
    m <- .icd_med_lignes(R)
    d <- .icd_med_lignes(abs(R - m)) * .ICD_MAD_ECHELLE
    peu <- rowSums(!is.na(R)) < min_ref
    m[peu] <- NA_real_
    d[peu] <- NA_real_
    med[, j] <- m
    mad[, j] <- d
  }
  list(med = med, mad = mad, ref_ok = ref_ok)
}

# Anomalies avec normale de repli par les voisins, pour les pixels d'UNE
# essence et un mois. Un pixel sans normale propre prend
#   normale = mediane des normales des voisins + son decalage propre
#   echelle = max(mediane des MAD des voisins ; plancher)
# ou le decalage est la mediane, sur ses autres annees, de son ecart a la
# mediane des voisins la meme annee. La reference reste temporelle : une
# secheresse qui touche aussi les voisins n'est pas effacee.
#   Xl    : liste nommee (un element par indice) de matrices pixels x annees,
#           coupes deja retirees ; `planchers` : un par indice.
#   rc    : matrice pixels x 2 (ligne, colonne) sur la grille.
#   coupe : matrice logique pixels x annees, ou NULL. Un voisin coupe a la date
#           evaluee ne sert pas.
# Rend `z` et `origine` (listes de matrices ; 1 propre, 2 voisins, 0 aucune
# normale, NA pas de valeur) et `decalage_nul` (pixels dont toutes les autres
# annees ont ete ecartees faute de voisins valides : decalage ramene a 0).
.icd_z_repli <- function(Xl, annees, planchers, rc, coupe = NULL,
                         annees_reference = NULL, min_ref = .ICD_MIN_REF,
                         rayon_px = .ICD_REPLI_RAYON / 20,
                         n_voisins_min = .ICD_REPLI_VOISINS,
                         cancelled = function() FALSE) {
  n <- nrow(rc)
  Nl <- lapply(Xl, .icd_normale, annees = annees,
               annees_reference = annees_reference, min_ref = min_ref)
  Z <- O <- Al <- list()
  for (ix in names(Xl)) {
    X <- Xl[[ix]]; N <- Nl[[ix]]
    Z[[ix]] <- (X - N$med) / pmax(N$mad, planchers[[ix]])
    avec <- !is.na(X)
    o <- matrix(NA_integer_, n, ncol(X))
    o[avec] <- ifelse(is.na(N$med[avec]), 0L, 1L)
    O[[ix]] <- o
    Al[[ix]] <- avec & is.na(N$med)
  }
  decalage_nul <- rep(FALSE, n)
  a_faire <- which(rowSums(Reduce(`|`, Al)) > 0)
  if (length(a_faire)) {
    nr <- max(rc[, 1L]); nc <- max(rc[, 2L])
    place <- matrix(NA_integer_, nr, nc)
    place[rc] <- seq_len(n)
    lim <- floor(rayon_px)
    disque <- as.matrix(expand.grid(dl = -lim:lim, dc = -lim:lim))
    d2 <- rowSums(disque^2)
    disque <- disque[d2 > 0 & d2 <= rayon_px^2, , drop = FALSE]
    n_min_annee <- max(1L, ceiling(n_voisins_min / 2))
    for (t in seq_along(a_faire)) {
      if (t %% 500L == 0L && cancelled()) .icd_signal_cancel("anomalies")
      p <- a_faire[t]
      l <- rc[p, 1L] + disque[, 1L]; k <- rc[p, 2L] + disque[, 2L]
      dans <- l >= 1L & l <= nr & k >= 1L & k <= nc
      q <- place[cbind(l[dans], k[dans])]
      q <- q[!is.na(q)]
      if (length(q) < n_voisins_min) next        # reste 0 : aucune normale
      for (ix in names(Xl)) {
        X <- Xl[[ix]]; N <- Nl[[ix]]
        for (i in which(Al[[ix]][p, ])) {
          pool <- q[!is.na(N$med[q, i]) & !(if (is.null(coupe)) FALSE else coupe[q, i])]
          if (length(pool) < n_voisins_min) next
          autres <- which(!is.na(X[p, ]) & N$ref_ok & seq_along(annees) != i)
          dec <- numeric(0)
          if (length(autres)) {
            V <- t(X[pool, autres, drop = FALSE])
            assez <- rowSums(!is.na(V)) >= n_min_annee
            dec <- (X[p, autres] - .icd_med_lignes(V))[assez]
            if (!length(dec)) decalage_nul[p] <- TRUE
          }
          normale <- stats::median(N$med[pool, i]) +
            (if (length(dec)) stats::median(dec) else 0)
          echelle <- max(stats::median(N$mad[pool, i]), planchers[[ix]])
          Z[[ix]][p, i] <- (X[p, i] - normale) / echelle
          O[[ix]][p, i] <- 2L
        }
      }
    }
  }
  list(z = Z, origine = O, decalage_nul = decalage_nul)
}

# Origine de la normale de l'ICD d'un mois : `ol` = liste nommee de vecteurs
# (un par indice), `w` = poids de l'essence ; un indice de poids nul ne compte
# pas. NA (pas de valeur) l'emporte, puis 0 (pas de normale), 2, 1.
.icd_origine_mois <- function(ol, w) {
  M <- do.call(cbind, ol[names(w)[w > 0]])
  ifelse(rowSums(is.na(M)) > 0, NA_integer_,
         ifelse(rowSums(M == 0L, na.rm = TRUE) > 0, 0L,
                ifelse(rowSums(M == 2L, na.rm = TRUE) > 0, 2L, 1L)))
}

# Origine annuelle : 2 si un mois valide a pris la normale des voisins, 1 si
# tous ont la leur, 0 si aucun mois n'a d'ICD faute de normale, NA sans donnee.
.icd_origine_annuelle <- function(O) {
  a <- function(v) rowSums(O == v, na.rm = TRUE) > 0
  ifelse(a(2L), 2L, ifelse(a(1L), 1L, ifelse(a(0L), 0L, NA_integer_)))
}

# ICD (note, section 7) : somme signee ponderee des z. `zlist` : liste nommee
# de vecteurs (un par indice) ; `w` : poids nommes d'une essence. Un indice
# de poids non nul dont le z manque donne NA (pas de somme partielle).
.icd_icd <- function(zlist, w) {
  n <- length(zlist[[1L]])
  out <- numeric(n)
  for (i in names(w)[w > 0]) {
    out <- out + .ICD_SIGNES[[i]] * w[[i]] * zlist[[i]]
  }
  out
}

# Classe annuelle (note, section 8) sur une matrice cellules x mois suivis
# (colonnes dans l'ordre chronologique, mois consecutifs). Alerte : ICD < -2
# pendant au moins 2 mois consecutifs valides (un mois NA rompt la suite) ;
# date d'alerte = premier mois de la premiere suite ; Surveillance : ICD < -1,5
# au moins un mois ; Normal sinon. 0 / 1 / 2 ; NA si aucun mois valide.
.icd_classe_annuelle <- function(M, mois, persistance = .ICD_PERSISTANCE) {
  M <- as.matrix(M)
  n <- nrow(M); k <- ncol(M)
  icd_min <- rep(NA_real_, n)
  valides <- if (k) rowSums(!is.na(M)) else rep(0L, n)
  if (k) {
    icd_min[valides > 0] <- suppressWarnings(
      apply(M[valides > 0, , drop = FALSE], 1L, min, na.rm = TRUE))
  }
  surv  <- if (k) rowSums(M < .ICD_SEUIL_SURVEILLANCE, na.rm = TRUE) > 0 else rep(FALSE, n)
  mois_alerte <- rep(NA_integer_, n)
  alerte <- rep(FALSE, n)
  if (k >= persistance) {
    bas <- M < .ICD_SEUIL_ALERTE
    bas[is.na(bas)] <- FALSE
    # suites de `persistance` mois consecutifs sous le seuil : une colonne par
    # mois de depart possible
    debuts <- seq_len(k - persistance + 1L)
    suite <- bas[, debuts, drop = FALSE]
    for (d in seq_len(persistance - 1L)) {
      suite <- suite & bas[, debuts + d, drop = FALSE]
    }
    alerte <- rowSums(suite) > 0
    prem <- max.col(suite, ties.method = "first")
    mois_alerte[alerte] <- as.integer(mois[prem[alerte]])
  }
  classe <- ifelse(valides == 0, NA_real_,
                   ifelse(alerte, 2, ifelse(surv, 1, 0)))
  list(classe = classe, icd_min = icd_min, mois_alerte = mois_alerte,
       n_mois_valides = as.integer(valides))
}

# Niveaux 0 a 4 (note, section 8), repris de niveaux_decoloration() de
# data-raw/etude_fast_decoloration/ : 3 = alerte et ICD minimal < -3 ;
# 4 = alerte cette annee et sur la saison complete de l'annee precedente.
.icd_niveaux <- function(classe, icd_min, classe_prec) {
  n <- classe
  n[!is.na(classe) & classe == 2 & !is.na(icd_min) & icd_min < .ICD_SEUIL_FORTE] <- 3
  n[!is.na(classe) & classe == 2 & !is.na(classe_prec) & classe_prec == 2] <- 4
  n
}

# Mois (parmi avril-octobre) que l'on peut lire a la date `today` pour
# l'annee en cours (indice "a date", note section 8) : les mois termines, et le
# mois en cours seulement s'il est entame depuis au moins 20 jours.
.icd_mois_utilisables <- function(today = Sys.Date()) {
  today <- as.Date(today)
  m <- as.integer(format(today, "%m"))
  j <- as.integer(format(today, "%d"))
  if (m > max(.ICD_MOIS_SAISON)) return(.ICD_MOIS_SAISON)
  fin <- if (j >= .ICD_JOURS_INDICE_DATE) m else m - 1L
  .ICD_MOIS_SAISON[.ICD_MOIS_SAISON <= fin]
}

# Un mois est "en cours" tant qu'il n'est pas termine depuis 5 jours.
.icd_mois_en_cours <- function(annee, mois, today = Sys.Date()) {
  debut_suivant <- as.Date(sprintf("%04d-%02d-01", annee + (mois == 12L),
                                   if (mois == 12L) 1L else mois + 1L))
  as.Date(today) < debut_suivant + .ICD_JOURS_MOIS_COURS
}

# Cohen's kappa entre deux vecteurs de meme longueur (NA ecartes).
.icd_kappa <- function(a, b) {
  ok <- !is.na(a) & !is.na(b)
  a <- a[ok]; b <- b[ok]
  n <- length(a)
  if (n == 0L) return(NA_real_)
  niv <- sort(unique(c(a, b)))
  ta <- table(factor(a, niv)); tb <- table(factor(b, niv))
  po <- mean(a == b)
  pe <- sum(as.numeric(ta) * as.numeric(tb)) / n^2
  if (isTRUE(all.equal(pe, 1))) return(NA_real_)
  (po - pe) / (1 - pe)
}

# Classes 0-4 de FAST comme l'app (repris de classes_fast() de l'etude) :
# 0 = pas d'alerte, 1-4 = quartiles des valeurs > 0.
.icd_classes_fast <- function(score) {
  cl <- rep(NA_real_, length(score)); ok <- !is.na(score)
  cl[ok] <- 0
  pos <- ok & score > 0
  if (any(pos)) {
    q <- unique(stats::quantile(score[pos], c(.25, .5, .75), names = FALSE))
    cl[pos] <- 1 + findInterval(score[pos], q, left.open = TRUE)
  }
  cl
}
