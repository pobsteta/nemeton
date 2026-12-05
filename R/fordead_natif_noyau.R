# Noyau par pixel du moteur FORDEAD natif (spec 075, etape 3), repli R.
#
# Reproduit fordead 2.1.1 : ajustement harmonique (`fordead/modeling.py:132`, `:211-233`,
# `:236-372`), prediction, ecart, drapeau, compteurs et statuts (`workflow.py:1231-1345`), sol nu
# definitif, detections consecutives et indice de stress (`workflow.py:978-1075`, `:1347-1451`).
# Pieges de la spec 075 § 4 : 1 (premier pas du compteur), 2 (formule de l'indice : le CODE),
# 3 (relecture float32 de l'indice, uint8 des compteurs ; decision Q6), 6 (egalites strictes,
# plancher de 5 dates), 7 (bornage [0, 3], sol nu definitif), 8 (date masquee : valeurs
# maintenues), 9 (`Nmax` vaut 3, jamais lu dans la configuration).

# Nmax de fordead : 3, quoi que disent nmax_anomaly / nmax_stop (piege 9 ; workflow.py:1236).
.FORDEAD_NMAX <- 3L

# Arrondi a la precision simple (float32), comme la relecture d'une couche ecrite (piege 3).
.fordead_f32 <- function(x) {
  x <- as.double(x)
  if (!length(x)) return(x)
  readBin(writeBin(x, raw(), size = 4L), what = "numeric", size = 4L, n = length(x))
}

# Termes harmoniques (fordead/modeling.py:132) : dates en jours depuis 2015-01-01.
.fordead_termes_harmoniques <- function(dates) {
  w <- 2 * pi * as.numeric(dates - as.Date("2015-01-01")) / 365.25
  cbind(1, sin(w), cos(w), sin(2 * w), cos(2 * w))
}

# Moindres carres censures (modeling.py:236-372) : equations normales T x = A' M B resolues par
# pixel, comme `np.linalg.solve` ; un NA de CRSWIR est ecarte (skip_nan) ; NA si moins de
# max(nmin, 5) dates utiles. Retourne list(coeff = pixels x 5, modelise).
.fordead_ajuster_r <- function(b, m, a, nmin) {
  np <- nrow(b)
  fin <- is.finite(b)
  m <- m & fin
  b[!fin] <- 0
  nmin <- max(as.integer(nmin), ncol(a))
  coeff <- matrix(NA_real_, np, ncol(a))
  modelise <- rowSums(m) >= nmin
  mm <- m * 1
  rhs <- (mm * b) %*% a
  # produits croises des colonnes (partie triangulaire de T)
  paires <- which(upper.tri(diag(ncol(a)), diag = TRUE), arr.ind = TRUE)
  tt <- vapply(seq_len(nrow(paires)), function(k) {
    as.numeric(mm %*% (a[, paires[k, 1]] * a[, paires[k, 2]]))
  }, numeric(np))
  tt <- matrix(tt, nrow = np)
  for (i in which(modelise)) {
    tm <- matrix(0, ncol(a), ncol(a))
    tm[paires] <- tt[i, ]
    tm[paires[, 2:1, drop = FALSE]] <- tt[i, ]
    coeff[i, ] <- solve(tm, rhs[i, ])
  }
  list(coeff = coeff, modelise = modelise)
}

# Compteur v2 + statut d'un pas (workflow.py:1231-1345), vectorise sur les pixels.
#  flag : 0/1 ; masque : logique ; cnt_prev / st_prev : NULL au premier pas.
.fordead_compter_pas <- function(flag, masque, cnt_prev, st_prev, definitif) {
  nmax <- .FORDEAD_NMAX
  if (is.null(cnt_prev)) {
    # piege 1 : un pixel masque au premier pas vaut NaN puis 0 apres bornage
    cnt <- ifelse(masque, 0L, as.integer(flag))
    st <- as.integer(cnt == nmax)
  } else {
    delta <- ifelse(masque, 0L, ifelse(flag == 1L, 1L, -1L))
    cnt <- pmin(pmax(cnt_prev + delta, 0L), nmax)
    st <- st_prev
    st[cnt == nmax & st_prev == 0L] <- 1L
    if (!definitif) st[cnt == 0L & st_prev == 1L] <- 0L
  }
  list(cnt = as.integer(cnt), st = as.integer(st))
}

#' Noyau par pixel du moteur FORDEAD natif (repli R)
#'
#' Ajuste le modele harmonique sur les dates d'apprentissage (<= `date_fin_apprentissage`), puis
#' suit les dates suivantes : prediction, ecart, drapeau, compteurs, statuts, sol nu, detections
#' consecutives et indice de stress, comme fordead 2.1.1.
#'
#' @param crswir Matrice pixels x dates (double, NA permis).
#' @param invalide,stop_mask Matrices logiques de meme forme.
#' @param dates Vecteur de `Date` croissant, une par colonne.
#' @param date_fin_apprentissage Derniere date d'apprentissage (egalite comprise).
#' @param seuil_anomalie Seuil de l'ecart (strict : `deviation > seuil`).
#' @param nmin Nombre minimal de dates valides (plancher 5).
#' @param moteur `"auto"`, `"r"` (repli) ou `"rust"`.
#' @param relecture_f32 Si `TRUE`, reproduit la relecture float32 de fordead : CRSWIR arrondi avant
#'   ajustement, prediction depuis les coefficients arrondis, PREDICTION et DEVIATION arrondies
#'   (`coeff` rendu reste en double). Les masques doivent venir du CRSWIR float32.
#'   `FALSE` par defaut (entree prise telle quelle). La chaine de production l'active.
#' @param sorties_completes Si `FALSE`, ne rend pas `prediction`, `deviation` ni `anomaly_flag` (la chaine par
#'   blocs ne les lit pas) et libere ces matrices des qu'elles ne servent plus : moins de memoire au pic.
#' @return Liste : `coeff` (pixels x 5), `modelise`, puis des matrices pixels x dates suivies :
#'   `prediction`, `deviation`, `anomaly_flag`, `anomaly_count`, `anomaly_confirmed`, `stop_count`,
#'   `stop_confirmed`, `consecutive_detections`, `anomaly_index`.
#' @noRd
.fordead_natif_noyau <- function(crswir, invalide, stop_mask, dates, date_fin_apprentissage,
                                 seuil_anomalie = 0.16, nmin = 10L,
                                 moteur = c("auto", "r", "rust"), relecture_f32 = FALSE,
                                 sorties_completes = TRUE) {
  moteur <- match.arg(moteur)
  crswir <- as.matrix(crswir)
  # fordead ecrit puis relit chaque couche en float32 (CRSWIR, modele, PREDICTION, DEVIATION ; piege 3) :
  # opt-in, car la fonction accepte du double. Les masques `invalide` doivent alors etre calcules par
  # l'appelant sur le CRSWIR deja arrondi en float32 (fordead : compute_masks apres relecture).
  if (relecture_f32) crswir[] <- .fordead_f32(crswir)
  nt <- ncol(crswir)
  if (!identical(dim(invalide), dim(crswir)) || !identical(dim(stop_mask), dim(crswir)) ||
      length(dates) != nt) {
    cli::cli_abort("`crswir`, `invalide`, `stop_mask` and `dates` must have consistent dimensions.")
  }
  dates <- as.Date(dates)
  np <- nrow(crswir)
  app <- which(dates <= as.Date(date_fin_apprentissage))
  suivi <- which(dates > as.Date(date_fin_apprentissage))
  ns <- length(suivi)

  rust_ok <- moteur != "r" && .fordead_natif_rust_disponible()
  if (moteur == "rust" && !rust_ok) {
    cli::cli_abort("The Rust engine is not available (see `nemeton_rust_disponible()`).")
  }

  a <- .fordead_termes_harmoniques(dates)
  aj <- .fordead_ajuster_r(crswir[, app, drop = FALSE], !invalide[, app, drop = FALSE],
                           a[app, , drop = FALSE], nmin)
  coeff <- aj$coeff
  coeff_pred <- if (relecture_f32) matrix(.fordead_f32(coeff), np, ncol(coeff)) else coeff
  pred <- coeff_pred %*% t(a[suivi, , drop = FALSE])
  # chaine complete de fordead (export_layer -> relecture, workflow.py:258-428, 627-683) : PREDICTION
  # relue en float32, DEVIATION = CRSWIR f32 - PREDICTION f32 relue en float32, drapeau sur celle-ci
  if (relecture_f32) pred[] <- .fordead_f32(pred)
  dev <- crswir[, suivi, drop = FALSE] - pred
  if (relecture_f32) dev[] <- .fordead_f32(dev)
  inv <- invalide[, suivi, drop = FALSE]
  stp <- stop_mask[, suivi, drop = FALSE]
  # drapeau : comparaison stricte, NaN -> FALSE comme numpy ; evalue meme sous masque
  flag <- matrix(as.integer(!is.na(dev) & dev > seuil_anomalie), np, ns)

  if (rust_ok) {
    suivi_res <- .fordead_natif_suivi_rust(flag, inv, stp, dev)
  } else {
    suivi_res <- .fordead_suivi_r(flag, inv, stp, dev)
  }
  if (!sorties_completes) {
    rm(pred, dev, flag, inv, stp)
    return(c(list(coeff = coeff, modelise = aj$modelise), suivi_res))
  }
  c(list(coeff = coeff, modelise = aj$modelise, prediction = pred, deviation = dev,
         anomaly_flag = flag), suivi_res)
}

# Suivi recursif date par date (repli R ; vectorise sur les pixels).
.fordead_suivi_r <- function(flag, inv, stp, dev) {
  np <- nrow(flag)
  ns <- ncol(flag)
  nom <- c("anomaly_count", "anomaly_confirmed", "stop_count", "stop_confirmed",
           "consecutive_detections")
  out <- lapply(nom, function(.) matrix(0L, np, ns))
  names(out) <- nom
  out$anomaly_index <- matrix(0, np, ns)
  ca <- sa <- cs <- ss <- n <- ci <- NULL
  for (k in seq_len(ns)) {
    ma <- inv[, k]
    pa <- .fordead_compter_pas(flag[, k], ma, ca, sa, definitif = FALSE)
    ps <- .fordead_compter_pas(as.integer(stp[, k]), ma, cs, ss, definitif = TRUE)
    # detections consecutives (uint8, repli sur la valeur precedente sous masque)
    if (is.null(n)) {
      nk <- pa$st
    } else {
      nk <- ifelse(pa$st == 1L, (n + 1L) %% 256L, 0L)
      nk[ma] <- n[ma]
    }
    # indice de stress : formule du CODE (piege 2), plancher a 0, float32 (piege 3)
    d <- .fordead_f32(dev[, k])
    if (is.null(ci)) {
      cik <- ifelse(nk != 0L, d, 0)
    } else {
      cik <- ifelse(nk != 0L, (ci * (nk - 1) + d * 2) / (nk + 1), 0)
      cik[ma] <- ci[ma]
    }
    cik[is.na(cik) | cik < 0] <- 0
    cik <- .fordead_f32(cik)
    out$anomaly_count[, k] <- pa$cnt
    out$anomaly_confirmed[, k] <- pa$st
    out$stop_count[, k] <- ps$cnt
    out$stop_confirmed[, k] <- ps$st
    out$consecutive_detections[, k] <- as.integer(nk)
    out$anomaly_index[, k] <- cik
    ca <- pa$cnt; sa <- pa$st; cs <- ps$cnt; ss <- ps$st; n <- as.integer(nk); ci <- cik
  }
  out
}

# Rust (src/rust/src/fordead.rs) : disponible si le crate est compile et l'option `nemeton.rust`
# n'est pas FALSE. Forcer le repli R : `moteur = "r"` ou `options(nemeton.rust = FALSE)` ;
# forcer Rust : `moteur = "rust"` (erreur s'il est absent).
.fordead_natif_rust_disponible <- function() {
  nemeton_rust_disponible() && !is.null(.rust_routine("rust_fordead_suivi"))
}

.fordead_natif_suivi_rust <- function(flag, inv, stp, dev) {
  np <- nrow(flag)
  ns <- ncol(flag)
  r <- .Call(.rust_routine("rust_fordead_suivi"), as.integer(flag), as.integer(inv),
             as.integer(stp), as.double(dev), np, ns)
  r[] <- lapply(r, function(x) matrix(x, np, ns))
  r
}
