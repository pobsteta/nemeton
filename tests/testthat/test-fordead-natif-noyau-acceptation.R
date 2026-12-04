# Tests d'acceptation du noyau par pixel du moteur FORDEAD natif (mission 153 de
# nemetonplateforme ; spec 075 de nemeton, etape 3 du paragraphe 8).
#
# Auteur : testeur, SANS lecture de R/fordead_natif_*.R ni de src/rust/. Les valeurs
# attendues sont CALCULEES UNE FOIS avec les vraies fonctions de fordead 2.1.1
# (compute_count, compute_status, compute_n_anomaly, compute_confidence_index,
# censored_lstsq, compute_HarmonicTerms) sur les series synthetiques fabriquees plus bas,
# puis ECRITES EN DUR : ni Python, ni reseau, ni dossier de reference a l'execution.
# Chemin des sources amont : fordead/ = ~/.virtualenvs/nemeton-fordead/lib/python3.12/site-packages/fordead/
#
# CONTRAT SUPPOSE (le dev s'y conforme) :
#   nemeton:::.fordead_natif_noyau(crswir, invalide, stop_mask, dates,
#                                  date_fin_apprentissage, seuil_anomalie = 0.16, nmin = 10L)
#   - crswir : matrice pixels x dates (double, NA permis) ; invalide et stop_mask : matrices
#     logiques de meme forme ; dates : vecteur de Date croissant, une par colonne.
#   - Les dates <= date_fin_apprentissage (egalite comprise) servent a l'apprentissage ; les
#     dates > date_fin_apprentissage sont les dates SUIVIES (fordead : predict commence au
#     lendemain de fit.end).
#   - Retour : liste d'au moins
#       coeff (pixels x 5, NA si non modelise), modelise (logique, longueur pixels),
#       puis, pour chaque date suivie, des matrices pixels x dates_suivies :
#       prediction, deviation, anomaly_flag, anomaly_count, anomaly_confirmed, stop_count,
#       stop_confirmed, consecutive_detections, anomaly_index.
#   - Les drapeaux et statuts sont des entiers 0/1 ou des logiques ; les compteurs sont
#     entiers (valeurs 0..3, ou 0..255 pour consecutive_detections) ; ils sont compares avec
#     as.integer(), donc un NA ou un NaN rendu a la place d'un 0 fait echouer le test.
#   - Hypothese d'entree : des dimensions incoherentes entre matrices (ou avec dates) levent
#     une erreur (pas de recyclage silencieux).
#   - Pas de colonne ni de ligne nommee exigee.
#
# Seuils (spec 075 paragraphe 7, decision Q2) : couches entieres identiques a 100 % ; couches
# reelles |delta| <= 1e-5 ; ici on exige plus serre (1e-8 pour coeff/prediction/deviation,
# 1.5e-7 pour l'indice de stress, dont la recursion float32 est comparee a la chaine
# fordead). Decision Q6 : relecture float32 de ANOMALY_INDEX, uint8 des compteurs.
#
# Pieges de la spec (paragraphe 4) couverts ici : 1, 2, 3, 6 (noyau), 7, 8, 9.
# NON couverts (hors noyau, etapes 1-2) : 4 (reechantillonnage), 5 (seuils B02/B05 et offset
# BOA) et les egalites B02 = 700 : le noyau recoit deja les masques.

library(testthat)

# ---------------------------------------------------------------------------
# Fabriques de series synthetiques (deterministes, sans RNG)
# ---------------------------------------------------------------------------
## DEBUT-FABRIQUE
# Serie synthetique A : 14 pixels, 52 dates d'apprentissage (pas de 14 jours, la
# derniere date = date_fin_apprentissage), 24 dates suivies (pas de 10 jours).
# Signal de base harmonique + bruit deterministe (pas de RNG) ; des ecarts (delta)
# sont ajoutes aux dates suivies pour produire des anomalies connues.
fab_serie_a <- function() {
  d_app <- as.Date("2017-01-02") + 14 * (0:51)
  fin <- d_app[52]
  d_suivi <- fin + 10 * (1:24)
  dates <- c(d_app, d_suivi)
  nt <- 76L
  np <- 14L
  t_j <- as.numeric(dates - as.Date("2015-01-01"))
  w <- 2 * pi * t_j / 365.25
  base <- 0.55 + 0.08 * sin(w) + 0.03 * cos(w) + 0.01 * sin(2 * w)
  crswir <- matrix(0, np, nt)
  for (i in seq_len(np)) crswir[i, ] <- base + 0.004 * sin(1.7 * seq_len(nt) + 0.9 * i)
  invalide <- matrix(FALSE, np, nt)
  stopm <- matrix(FALSE, np, nt)
  js <- function(j) 52L + j   # colonne de la j-eme date suivie
  # 2 : deperissement, 6 anomalies consecutives d'ecarts connus, puis retour au normal
  crswir[2, js(3:8)] <- crswir[2, js(3:8)] + c(0.20, 0.25, 0.30, 0.22, 0.28, 0.35)
  # 3 : premiere date suivie masquee (nuage, valeur anormale), anomalies j2..j7
  invalide[3, js(1)] <- TRUE
  crswir[3, js(1:7)] <- crswir[3, js(1:7)] + 0.30
  # 4 : anomalie des la premiere date suivie (non masquee), j1..j5
  crswir[4, js(1:5)] <- crswir[4, js(1:5)] + 0.30
  # 5 : serie de confirmations avec deux dates masquees au milieu (j6 nuage, j7 NA)
  crswir[5, js(1:10)] <- crswir[5, js(1:10)] + 0.30
  invalide[5, js(6:7)] <- TRUE
  crswir[5, js(7)] <- NA_real_
  # 6 : sol nu, B05 > 700 de j2 a j6, puis plus rien
  stopm[6, js(2:6)] <- TRUE
  # 7 : non modelise (9 dates valides en apprentissage), sol nu j3..j8, ecart +0.30 j3..j8
  vrai7 <- c(2L, 8L, 15L, 22L, 30L, 37L, 44L, 48L, 51L)
  inv7 <- setdiff(1:52, vrai7)
  invalide[7, inv7] <- TRUE
  crswir[7, inv7] <- 3
  crswir[7, js(3:8)] <- crswir[7, js(3:8)] + 0.30
  stopm[7, js(3:8)] <- TRUE
  # 8 : alternance 1,1,0,1,1,1,0,0,0,0 (ecart +0.30 aux dates a 1)
  crswir[8, js(c(1, 2, 4, 5, 6))] <- crswir[8, js(c(1, 2, 4, 5, 6))] + 0.30
  # 9 et 10 : apprentissage constant 0.5, suivi 0.5 + 0.159999 / 0.5 + 0.1600001 (j1..j6)
  crswir[9, ] <- 0.5
  crswir[10, ] <- 0.5
  crswir[9, js(1:6)] <- 0.5 + 0.159999
  crswir[10, js(1:6)] <- 0.5 + 0.1600001
  # 11 : copie du pixel 1 mais B05 > 700 sur TOUTE la periode d'apprentissage
  crswir[11, ] <- crswir[1, ]
  stopm[11, 1:52] <- TRUE
  # 12 : entierement invalide (NA partout)
  invalide[12, ] <- TRUE
  crswir[12, ] <- NA_real_
  # 13 : copie du pixel 1 ; 14 : sol nu masque au milieu (j1..j8, masque j3 et j4)
  crswir[13, ] <- crswir[1, ]
  stopm[14, js(1:8)] <- TRUE
  invalide[14, js(3:4)] <- TRUE
  list(crswir = crswir, invalide = invalide, stop_mask = stopm,
       dates = dates, fin = fin)
}
## FIN-FABRIQUE

## DEBUT-FABRIQUE-B
# Serie synthetique B : 3 pixels, 52 dates d'apprentissage, 60 dates suivies (pas de 5 jours),
# anomalies continues d'ecarts variables pour exposer la recursion de l'indice de stress.
fab_serie_b <- function() {
  d_app <- as.Date("2017-01-02") + 14 * (0:51)
  fin <- d_app[52]
  d_suivi <- fin + 5 * (1:60)
  dates <- c(d_app, d_suivi)
  nt <- 112L
  t_j <- as.numeric(dates - as.Date("2015-01-01"))
  w <- 2 * pi * t_j / 365.25
  base <- 0.55 + 0.08 * sin(w) + 0.03 * cos(w) + 0.01 * sin(2 * w)
  crswir <- matrix(0, 3, nt)
  for (i in 1:3) crswir[i, ] <- base + 0.004 * sin(1.7 * seq_len(nt) + 0.9 * i)
  invalide <- matrix(FALSE, 3, nt)
  stopm <- matrix(FALSE, 3, nt)
  j <- 3:58
  ecart <- 0.17 + 0.2 * abs(sin(0.7 * j))
  crswir[1, 52L + j] <- crswir[1, 52L + j] + ecart
  crswir[2, 52L + j] <- crswir[2, 52L + j] + 0.2 + 0.1 * cos(0.3 * j)
  crswir[3, 52L + j] <- crswir[3, 52L + j] + ecart
  invalide[3, 52L + seq(7, 56, by = 7)] <- TRUE
  list(crswir = crswir, invalide = invalide, stop_mask = stopm, dates = dates, fin = fin)
}
## FIN-FABRIQUE-B

## DEBUT-FABRIQUE-C
# Serie synthetique C (seuil de pixels modelises) : 8 pixels, 52 dates d'apprentissage,
# 3 dates suivies. Le pixel i a nv[i] dates valides en apprentissage, reparties sur toute la
# periode ; les autres dates sont invalidees (valeur aberrante 3, masque TRUE).
# Pixel 7 : 11 dates valides au sens du masque dont UNE est NA (non masquee) -> 10 finies.
# Pixel 8 : 10 dates valides au sens du masque dont UNE est NA (non masquee) -> 9 finies.
fab_serie_c <- function() {
  d_app <- as.Date("2017-01-02") + 14 * (0:51)
  fin <- d_app[52]
  d_suivi <- fin + 10 * (1:3)
  dates <- c(d_app, d_suivi)
  nt <- 55L
  t_j <- as.numeric(dates - as.Date("2015-01-01"))
  w <- 2 * pi * t_j / 365.25
  base <- 0.55 + 0.08 * sin(w) + 0.03 * cos(w) + 0.01 * sin(2 * w)
  np <- 8L
  nv <- c(4L, 5L, 9L, 10L, 11L, 12L, 11L, 10L)
  crswir <- matrix(0, np, nt)
  for (i in seq_len(np)) crswir[i, ] <- base + 0.004 * sin(1.7 * seq_len(nt) + 0.9 * i)
  invalide <- matrix(FALSE, np, nt)
  stopm <- matrix(FALSE, np, nt)
  for (i in seq_len(np)) {
    valides <- unique(round(seq(1, 52, length.out = nv[i])))
    inv <- setdiff(1:52, valides)
    invalide[i, inv] <- TRUE
    crswir[i, inv] <- 3
  }
  v7 <- unique(round(seq(1, 52, length.out = 11)))
  crswir[7, v7[5]] <- NA_real_
  v8 <- unique(round(seq(1, 52, length.out = 10)))
  crswir[8, v8[5]] <- NA_real_
  list(crswir = crswir, invalide = invalide, stop_mask = stopm, dates = dates, fin = fin)
}
## FIN-FABRIQUE-C


# ---------------------------------------------------------------------------
# Valeurs attendues, calculees avec fordead 2.1.1 (voir l'en-tete)
#   Serie A, 14 pixels x 24 dates suivies (pixel : comportement) :
#    1 sain | 2 deperissement 6 anomalies (ecarts 0.20 0.25 0.30 0.22 0.28 0.35) j3..j8
#    3 premiere date masquee, anomalies j1..j7 | 4 anomalie des j1 (non masquee)
#    5 anomalies j1..j10 avec masque j6 (nuage) et j7 (NA) | 6 sol nu j2..j6
#    7 non modelise (9 dates valides), sol nu j3..j8 | 8 alternance 1,1,0,1,1,1,0...
#    9 ecart 0.159999 (non signale) | 10 ecart 0.1600001 (signale), j1..j6
#    11 copie du 1, B05 > 700 sur tout l'apprentissage | 12 entierement invalide
#    13 copie du 1 | 14 sol nu j1..j8 avec masque j3 et j4
# ---------------------------------------------------------------------------
att <- local({
  A_flag <- matrix(c(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  ), nrow = 14L, byrow = TRUE)
  A_count <- matrix(c(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 2, 3, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 1, 2, 3, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 2, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 2, 3, 3, 3, 3, 3, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 2, 1, 2, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 2, 3, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  ), nrow = 14L, byrow = TRUE)
  A_conf <- matrix(c(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  ), nrow = 14L, byrow = TRUE)
  A_scount <- matrix(c(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 1, 2, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 2, 3, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 2, 2, 2, 3, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  ), nrow = 14L, byrow = TRUE)
  A_sconf <- matrix(c(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  ), nrow = 14L, byrow = TRUE)
  A_consec <- matrix(c(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 1, 2, 3, 4, 5, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 2, 3, 4, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 2, 3, 3, 3, 4, 5, 6, 7, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 1, 2, 3, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 2, 3, 4, 5, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  ), nrow = 14L, byrow = TRUE)
  A_ci <- matrix(c(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0.296141714, 0.245041743, 0.264530212, 0.298522979, 0.197732165, 0.141671985, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0.298112839, 0.297270447, 0.300048739, 0.301038325, 0.199556187, 0.142080814, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0.301244408, 0.297839612, 0.298890412, 0.1809434, 0.120334789, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0.297761083, 0.297310263, 0.300193965, 0.300193965, 0.300193965, 0.299615234, 0.301046371, 0.30080387, 0.224599779, 0.174863651, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0.298293442, 0.297149032, 0.149837673, 0.0910038948, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0.160000101, 0.160000101, 0.160000101, 0.160000101, 0.106666736, 0.0761905238, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  ), nrow = 14L, byrow = TRUE)
  A_coeff <- matrix(c(
    0.5500207032841, 0.07999155774521, 0.0300418952355, 0.009981966266433, 4.348282312872e-05,
    0.5500060718033, 0.07998981678117, 0.03001138793437, 0.00997858487862, 8.938674540491e-06,
    0.5499868453029, 0.07999578227412, 0.02997226247154, 0.009991410027724, -3.23700847337e-05,
    0.5499775740149, 0.08000493965793, 0.02995412821726, 0.01001073589659, -4.918180922896e-05,
    0.5499852742654, 0.0800103588071, 0.02997070881363, 0.01002193705296, -2.87737210149e-05,
    0.5500041186583, 0.08000793861757, 0.03000945639588, 0.01001653668499, 1.340974561477e-05,
    NA, NA, NA, NA, NA,
    0.5500205544495, 0.07999145300098, 0.03004157475683, 0.009981749764469, 4.308836464303e-05,
    0.5, 0, 0, 0, 0,
    0.5, 0, 0, 0, 0,
    0.5500207032841, 0.07999155774521, 0.0300418952355, 0.009981966266433, 4.348282312872e-05,
    NA, NA, NA, NA, NA,
    0.5500207032841, 0.07999155774521, 0.0300418952355, 0.009981966266433, 4.348282312872e-05,
    0.550020019722, 0.07999933378006, 0.03004138646959, 0.009998248532429, 4.575708160942e-05
  ), nrow = 14L, byrow = TRUE)
  A_modelise <- c(TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, TRUE, TRUE, TRUE, FALSE, TRUE, TRUE)
  A_dev2 <- c(-0.002882892545, -0.002435352991, 0.2034624126, 0.2515166537, 0.2961417113, 0.2194917486, 0.2840186646, 0.349512079, -0.003849462587, 0.001521546708, 0.003492035636, -0.002397681834, -0.002863650944, 0.003132559194, 0.002041248252, -0.003682810486, -0.001121332355, 0.003942581113, 8.081033519e-05, -0.003979355532, 0.000940015984, 0.003744930154, -0.001885587928, -0.003230502482)
  A_pred2 <- c(0.5713356032, 0.5884950399, 0.6043677533, 0.6182032786, 0.6293619748, 0.6373610076, 0.6419065861, 0.6429093939, 0.640481967, 0.6349187123, 0.626661109, 0.6162521806, 0.6042853892, 0.591353573, 0.5780033652, 0.564699731, 0.5518039352, 0.539566564, 0.5281353756, 0.5175759595, 0.5079016635, 0.4991081691, 0.4912075974, 0.4842571543)
  A265_flag <- matrix(c(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    1, 1, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  ), nrow = 14L, byrow = TRUE)
  A265_conf <- matrix(c(
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  ), nrow = 14L, byrow = TRUE)
  B_ci <- matrix(c(
    0, 0, 0, 0, 0.238464519, 0.306685507, 0.337788761, 0.32226333, 0.271543086, 0.279496759, 0.302448183, 0.311216116, 0.294939756, 0.285550535, 0.29627645, 0.306820482, 0.304409653, 0.287652701, 0.290087104, 0.298940837, 0.303138107, 0.295870632, 0.29108572, 0.296095908, 0.302320302, 0.301682562, 0.291513592, 0.292393953, 0.298363984, 0.301510513, 0.296049267, 0.29263851, 0.296604037, 0.301110059, 0.300078541, 0.292937368, 0.294102937, 0.298385978, 0.300223351, 0.296159089, 0.294062585, 0.296862185, 0.300031424, 0.299455643, 0.294214278, 0.294850111, 0.298154026, 0.299897045, 0.296497375, 0.294589788, 0.296992093, 0.299833834, 0.299101263, 0.29468894, 0.295502454, 0.298409969, 0.299528837, 0.296471298, 0.286010832, 0.276021689,
    0, 0, 0, 0, 0.203191593, 0.185561016, 0.169534862, 0.152021095, 0, 0, 0, 0, 0, 0, 0, 0, 0.236710683, 0.25719896, 0.270388395, 0.279055476, 0.286348999, 0.289897859, 0.28734374, 0.280732572, 0.272066206, 0.260406047, 0.245713428, 0.230433822, 0.215935558, 0, 0, 0, 0, 0, 0, 0, 0, 0.236304969, 0.253810793, 0.270897478, 0.281633228, 0.286429018, 0.288661122, 0.287643015, 0.281217068, 0.270834476, 0.258952767, 0.245356128, 0.229769513, 0.214285582, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0.23702243, 0.310454398, 0.310454398, 0.301675767, 0.249732047, 0.26825273, 0.296839386, 0.306871146, 0.290737063, 0.290737063, 0.301499516, 0.312558264, 0.309791654, 0.289770931, 0.29135114, 0.301300943, 0.301300943, 0.292614371, 0.286713362, 0.293445647, 0.301408112, 0.30027774, 0.288469672, 0.288469672, 0.29604879, 0.299405873, 0.29318735, 0.289959729, 0.2946392, 0.299523115, 0.299523115, 0.291517347, 0.292695314, 0.297516763, 0.300047427, 0.295532078, 0.292797774, 0.292797774, 0.297134817, 0.296603173, 0.290305823, 0.291364253, 0.295669317, 0.297630131, 0.297630131, 0.295564115, 0.298499733, 0.301475227, 0.300447166, 0.295547843, 0.296470642, 0.296470642, 0.297914028, 0.294657648, 0.282418489, 0.270728111
  ), nrow = 3L, byrow = TRUE)
  B_consec <- matrix(c(
    0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56,
    0, 0, 0, 0, 1, 2, 3, 4, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 1, 2, 2, 3, 4, 5, 6, 7, 8, 8, 9, 10, 11, 12, 13, 14, 14, 15, 16, 17, 18, 19, 20, 20, 21, 22, 23, 24, 25, 26, 26, 27, 28, 29, 30, 31, 32, 32, 33, 34, 35, 36, 37, 38, 38, 39, 40, 41, 42, 43, 44, 44, 45, 46, 47, 48
  ), nrow = 3L, byrow = TRUE)
  B_conf <- matrix(c(
    0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
    0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  ), nrow = 3L, byrow = TRUE)
  C10_mod <- c(FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, FALSE)
  C3_mod <- c(FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE)
  C12_mod <- c(FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE)
  C3_coeff2 <- c(0.4810334770645, 0.06201637840631, 0.02896256697099, -0.005563458926786, 0.06996044271458)
  C10_coeff4 <- c(0.5495322112415, 0.07992736509845, 0.03115710755632, 0.0107188281887, -0.002330410436471)
  C10_coeff7 <- c(0.5497040999364, 0.07988787174459, 0.02924247195392, 0.01091065825824, 0.00380383884873)
  list(A_flag = A_flag, A_count = A_count, A_conf = A_conf, A_scount = A_scount, A_sconf = A_sconf, A_consec = A_consec, A_ci = A_ci, A_coeff = A_coeff, A_modelise = A_modelise, A_dev2 = A_dev2, A_pred2 = A_pred2, A265_flag = A265_flag, A265_conf = A265_conf, B_ci = B_ci, B_consec = B_consec, B_conf = B_conf, C10_mod = C10_mod, C3_mod = C3_mod, C12_mod = C12_mod, C3_coeff2 = C3_coeff2, C10_coeff4 = C10_coeff4, C10_coeff7 = C10_coeff7)
})

# ---------------------------------------------------------------------------
# Aides
# ---------------------------------------------------------------------------
noyau <- function(...) {
  f <- get(".fordead_natif_noyau", envir = asNamespace("nemeton"))
  f(...)
}

lance <- function(s, ...) {
  noyau(crswir = s$crswir, invalide = s$invalide, stop_mask = s$stop_mask,
        dates = s$dates, date_fin_apprentissage = s$fin, ...)
}

memo <- new.env()
res_a <- function() {
  if (is.null(memo$a)) memo$a <- lance(fab_serie_a())
  memo$a
}

# arrondi a la precision simple (float32) : octets d'un float32 puis relecture
f32 <- function(x) {
  x <- as.double(x)
  readBin(writeBin(x, raw(), size = 4L), what = "numeric", size = 4L, n = length(x))
}

ecart_max <- function(x, y) {
  x <- as.numeric(x)
  y <- as.numeric(y)
  if (length(x) != length(y)) return(Inf)
  if (any(is.na(x) != is.na(y))) return(Inf)   # motif de NA different
  if (all(is.na(x))) return(0)
  max(abs(x - y), na.rm = TRUE)
}

expect_entiers <- function(obj, attendu, quoi = "") {
  expect_equal(as.integer(dim(obj)), as.integer(dim(attendu)), info = paste("forme de", quoi))
  expect_identical(as.integer(obj), as.integer(attendu), info = paste("valeurs de", quoi))
}

expect_reels <- function(obj, attendu, tol, quoi = "") {
  expect_equal(as.integer(dim(obj)), as.integer(dim(attendu)), info = paste("forme de", quoi))
  e <- ecart_max(obj, attendu)
  expect_true(is.finite(e) && e <= tol,
              info = sprintf("%s : ecart max %s (seuil %s)", quoi, format(e), format(tol)))
}

termes_harmoniques <- function(dates) {
  t_j <- as.numeric(dates - as.Date("2015-01-01"))   # REF_DAY de fordead/modeling.py
  w <- 2 * pi * t_j / 365.25
  cbind(1, sin(w), cos(w), sin(2 * w), cos(2 * w))
}

# ---------------------------------------------------------------------------
# 0. Contrat : composantes, formes, types
# ---------------------------------------------------------------------------
test_that("contrat : composantes, formes et valeurs admissibles", {
  r <- res_a()
  couches <- c("prediction", "deviation", "anomaly_flag", "anomaly_count",
               "anomaly_confirmed", "stop_count", "stop_confirmed",
               "consecutive_detections", "anomaly_index")
  expect_true(all(c("coeff", "modelise", couches) %in% names(r)))
  expect_equal(as.integer(dim(r$coeff)), c(14L, 5L))
  expect_equal(length(r$modelise), 14L)
  # 24 dates suivies : la date d'apprentissage = date_fin_apprentissage n'en fait pas partie
  for (k in couches) expect_equal(as.integer(dim(r[[k]])), c(14L, 24L), info = k)
  for (k in c("anomaly_flag", "anomaly_count", "anomaly_confirmed", "stop_count",
              "stop_confirmed", "consecutive_detections", "anomaly_index")) {
    expect_false(anyNA(r[[k]]), info = paste("aucun NA/NaN dans", k))
  }
  for (k in c("anomaly_count", "stop_count")) {
    x <- as.numeric(r[[k]])
    expect_true(all(x == round(x) & x >= 0 & x <= 3), info = paste(k, "entier dans [0, 3]"))
  }
  for (k in c("anomaly_confirmed", "stop_confirmed", "anomaly_flag")) {
    expect_true(all(as.numeric(r[[k]]) %in% c(0, 1)), info = paste(k, "vaut 0 ou 1"))
  }
  x <- as.numeric(r$consecutive_detections)
  expect_true(all(x == round(x) & x >= 0 & x <= 255), info = "consecutive_detections : uint8")
  expect_true(all(as.numeric(r$anomaly_index) >= 0), info = "indice de stress plancher a 0")
})

# ---------------------------------------------------------------------------
# Cas nominal : toutes les couches entieres de la serie A egales a fordead
# ---------------------------------------------------------------------------
test_that("nominal : couches entieres de la serie A egales a fordead (100 % des pixels)", {
  r <- res_a()
  expect_identical(as.logical(r$modelise), att$A_modelise)
  expect_entiers(r$anomaly_flag, att$A_flag, "anomaly_flag")
  expect_entiers(r$anomaly_count, att$A_count, "anomaly_count")
  expect_entiers(r$anomaly_confirmed, att$A_conf, "anomaly_confirmed")
  expect_entiers(r$stop_count, att$A_scount, "stop_count")
  expect_entiers(r$stop_confirmed, att$A_sconf, "stop_confirmed")
  expect_entiers(r$consecutive_detections, att$A_consec, "consecutive_detections")
})

test_that("nominal : modele harmonique, prediction et ecart egaux a fordead", {
  r <- res_a()
  s <- fab_serie_a()
  # coefficients : moindres carres a 5 termes (fordead/modeling.py:211-233, censored_lstsq)
  expect_reels(r$coeff, att$A_coeff, 1e-8, "coeff")
  # prediction = coeff . termes harmoniques, recalculee ici a partir des coefficients en dur
  dates_suivi <- s$dates[53:76]
  pred_att <- att$A_coeff %*% t(termes_harmoniques(dates_suivi))
  expect_reels(r$prediction, pred_att, 1e-8, "prediction")
  expect_reels(r$prediction[2, ], att$A_pred2, 1e-8, "prediction du pixel 2 (valeurs fordead)")
  # deviation = CRSWIR - PREDICTION (fordead/config.py:154), NA si pixel non modelise ou CRSWIR NA
  dev_att <- s$crswir[, 53:76] - pred_att
  expect_reels(r$deviation, dev_att, 1e-8, "deviation")
  expect_reels(r$deviation[2, ], att$A_dev2, 1e-8, "deviation du pixel 2 (valeurs fordead)")
  expect_true(all(is.na(r$prediction[c(7, 12), ])), info = "pixels non modelises : prediction NA")
  expect_true(all(is.na(r$coeff[c(7, 12), ])), info = "pixels non modelises : coefficients NA")
})

# ---------------------------------------------------------------------------
# Piege 1 : premier pas du compteur (fordead/workflow.py:1294-1300)
#   flag.fillna(0) est jete (NaN subsiste), puis count.where(count >= 0, 0) -> 0.
#   Sortie fordead a la 1re date : compteur 0 et statut 0, jamais NaN.
# ---------------------------------------------------------------------------
test_that("piege 1 : pixel masque a la 1re date suivie -> compteur 0 (pas NaN), puis marche normale", {
  r <- res_a()
  # pixel 3 : masque a j1 (drapeau pourtant leve a j1), anomalies j2..j7
  expect_false(anyNA(r$anomaly_count[3, ]))
  expect_identical(as.integer(r$anomaly_count[3, 1:5]), c(0L, 1L, 2L, 3L, 3L))
  expect_identical(as.integer(r$anomaly_confirmed[3, 1:5]), c(0L, 0L, 0L, 1L, 1L))
  expect_identical(as.integer(r$consecutive_detections[3, 1:5]), c(0L, 0L, 0L, 1L, 2L))
  expect_equal(as.numeric(r$anomaly_index[3, 1]), 0)
  # tous les pixels : 1re date -> compteurs et statuts entiers non NA, statut 0
  expect_false(anyNA(r$anomaly_count[, 1]))
  expect_false(anyNA(r$stop_count[, 1]))
  expect_true(all(as.integer(r$anomaly_confirmed[, 1]) == 0L))
  expect_true(all(as.integer(r$stop_confirmed[, 1]) == 0L))
  # pixel 4 : drapeau leve a j1 non masque -> le compteur du 1er pas VAUT le drapeau (1)
  expect_identical(as.integer(r$anomaly_count[4, 1:4]), c(1L, 2L, 3L, 3L))
  # pixel 14 (sol nu) : 1er pas a 1 puis maintien sous masque
  expect_identical(as.integer(r$stop_count[14, 1:5]), c(1L, 2L, 2L, 2L, 3L))
})

# ---------------------------------------------------------------------------
# Piege 2 : formule de l'indice de stress du CODE et non de la docstring
#   code : (ci_prev * (n - 1) + diff * 2) / (n + 1)      fordead/workflow.py:1439
#   docstring : (ci_prev * n + diff * 2) / (n + 1)        fordead/workflow.py:1406-1408
# ---------------------------------------------------------------------------
test_that("piege 2 : indice de stress = formule du code, different de celle de la docstring", {
  r <- res_a()
  dev <- as.numeric(r$deviation[2, ])
  n <- as.integer(r$consecutive_detections[2, ])
  ai <- as.numeric(r$anomaly_index[2, ])
  ci_code <- numeric(24)
  ci_doc <- numeric(24)
  for (k in 2:24) {
    if (n[k] != 0L) {
      ci_code[k] <- max(0, (ci_code[k - 1] * (n[k] - 1) + dev[k] * 2) / (n[k] + 1))
      ci_doc[k] <- max(0, (ci_doc[k - 1] * n[k] + dev[k] * 2) / (n[k] + 1))
    }
  }
  expect_true(max(abs(ai - ci_code)) <= 1.5e-7, info = "egal a la formule du code")
  expect_true(max(abs(ai - ci_doc)) > 0.05, info = "different de la formule de la docstring")
  # valeurs de fordead pour les 6 anomalies consecutives (pixel 2, confirmees de j5 a j10)
  expect_reels(r$anomaly_index[2, ], att$A_ci[2, ], 1.5e-7, "anomaly_index pixel 2")
  # 1re date confirmee : l'indice vaut l'ecart du jour (n = 1)
  expect_true(abs(ai[5] - dev[5]) <= 1.5e-7)
})

# ---------------------------------------------------------------------------
# Piege 3 : relecture float32 de ANOMALY_INDEX, uint8 des compteurs (decision Q6)
#   fordead/workflow.py:1042-1069 (relecture si la couche est ecrite, write = ALL),
#   fordead/config.py:338-340 (uint8 pour les compteurs, float32 pour l'indice).
# ---------------------------------------------------------------------------
test_that("piege 3 : indice de stress arrondi en float32 a chaque pas, compteurs uint8", {
  s <- fab_serie_b()
  r <- lance(s)
  expect_equal(as.integer(dim(r$anomaly_index)), c(3L, 60L))
  # chaque valeur est exactement representable en float32 (un calcul tout en float64 ne l'est pas)
  ai <- as.numeric(r$anomaly_index)
  expect_true(sum(ai > 0) > 100, info = "serie assez longue pour que le test ait un sens")
  expect_identical(f32(ai), ai)
  # chaine fordead (arrondi float32 a chaque pas) : 3 pixels, 60 dates, anomalies longues
  expect_reels(r$anomaly_index, att$B_ci, 1.5e-7, "anomaly_index serie B")
  # compteurs : entiers exacts (uint8), jusqu'a 56 detections consecutives
  expect_entiers(r$consecutive_detections, att$B_consec, "consecutive_detections serie B")
  expect_entiers(r$anomaly_confirmed, att$B_conf, "anomaly_confirmed serie B")
  x <- as.numeric(r$consecutive_detections)
  expect_true(all(x == round(x) & x >= 0 & x <= 255))
  expect_equal(max(x), 56)   # pixel 1 : 56 detections consecutives
  # serie A : meme representabilite
  expect_identical(f32(as.numeric(res_a()$anomaly_index)), as.numeric(res_a()$anomaly_index))
  expect_reels(res_a()$anomaly_index, att$A_ci, 1.5e-7, "anomaly_index serie A")
})

# ---------------------------------------------------------------------------
# Piege 6 : seuil de pixels modelises max(Nmin, 5) et egalites strictes
#   fordead/modeling.py:359-361 (Nmin = max(Nmin, 5) ; M.sum(axis=0) >= Nmin),
#   fordead/config.py:88 (Nmin = 10 par defaut, contrainte gt=5), :154-156 (DEVIATION > threshold).
# ---------------------------------------------------------------------------
test_that("piege 6 : pixel modelise des Nmin dates valides (9 non, 10 oui, 11 oui)", {
  s <- fab_serie_c()
  r <- lance(s)   # nmin = 10 par defaut
  # dates valides par pixel : 4, 5, 9, 10, 11, 12, 11 (dont 1 NA non masque -> 10 finies), 10 (dont 1 NA -> 9 finies)
  expect_identical(as.logical(r$modelise), att$C10_mod)
  expect_identical(as.logical(r$modelise), c(FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, TRUE, FALSE))
  expect_true(all(is.na(r$coeff[!att$C10_mod, ])), info = "non modelise : coefficients NA")
  expect_reels(r$coeff[4, ], att$C10_coeff4, 1e-8, "coeff du pixel a exactement 10 dates valides")
  # un NA non masque est ignore a l'ajustement (fordead/modeling.py:~340 skip_nan)
  expect_reels(r$coeff[7, ], att$C10_coeff7, 1e-8, "coeff du pixel a 10 dates finies + 1 NA non masque")
})

test_that("piege 6 : plancher a 5 et seuil nmin explicite", {
  s <- fab_serie_c()
  # nmin = 3 -> max(3, 5) = 5 : 4 dates valides non modelise, 5 dates valides modelise
  r3 <- lance(s, nmin = 3L)
  expect_identical(as.logical(r3$modelise), att$C3_mod)
  expect_identical(as.logical(r3$modelise), c(FALSE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE, TRUE))
  expect_reels(r3$coeff[2, ], att$C3_coeff2, 1e-8, "coeff avec exactement 5 dates valides")
  # nmin = 12 : seul le pixel a 12 dates valides est modelise
  r12 <- lance(s, nmin = 12L)
  expect_identical(as.logical(r12$modelise), att$C12_mod)
  expect_identical(as.logical(r12$modelise), c(FALSE, FALSE, FALSE, FALSE, FALSE, TRUE, FALSE, FALSE))
})

test_that("piege 6 : DEVIATION > 0.16 strict (0.159999 non signale, 0.1600001 signale)", {
  r <- res_a()
  # pixel 9 : ecart 0.159999 ; pixel 10 : ecart 0.1600001 (j1..j6), apprentissage constant a 0.5
  expect_true(all(as.integer(r$anomaly_flag[9, 1:6]) == 0L))
  expect_true(all(as.integer(r$anomaly_flag[10, 1:6]) == 1L))
  expect_identical(as.integer(r$anomaly_confirmed[10, 1:8]), c(0L, 0L, 1L, 1L, 1L, 1L, 1L, 1L))
  expect_true(all(as.integer(r$anomaly_confirmed[9, ]) == 0L))
})

test_that("piege 6 : egalite stricte exacte (deviation == seuil non signale)", {
  s <- fab_serie_a()
  r <- res_a()
  d <- as.numeric(r$deviation[2, 5])            # un ecart signale a 0.16 (0.296)
  expect_true(d > 0.16)
  r_egal <- lance(s, seuil_anomalie = d)         # seuil EXACTEMENT egal a l'ecart
  expect_identical(as.numeric(r_egal$deviation[2, 5]), d)
  expect_identical(as.integer(r_egal$anomaly_flag[2, 5]), 0L)
  r_sous <- lance(s, seuil_anomalie = d - 1e-9)  # seuil juste en dessous -> signale
  expect_identical(as.integer(r_sous$anomaly_flag[2, 5]), 1L)
  # le seuil par defaut est 0.16
  expect_identical(as.integer(lance(s, seuil_anomalie = 0.16)$anomaly_flag), as.integer(r$anomaly_flag))
})

test_that("seuil_anomalie plus haut : 0.265 ne garde que les ecarts 0.296, 0.284, 0.350", {
  r <- lance(fab_serie_a(), seuil_anomalie = 0.265)
  expect_entiers(r$anomaly_flag, att$A265_flag, "anomaly_flag seuil 0.265")
  expect_entiers(r$anomaly_confirmed, att$A265_conf, "anomaly_confirmed seuil 0.265")
})

test_that("drapeau unilateral : un ecart tres negatif n'est jamais une anomalie", {
  s <- fab_serie_a()
  s$crswir[1, 52L + 3:8] <- s$crswir[1, 52L + 3:8] - 0.30
  r <- lance(s)
  expect_true(all(as.integer(r$anomaly_flag[1, ]) == 0L))
  expect_true(all(as.integer(r$anomaly_count[1, ]) == 0L))
  expect_true(all(as.numeric(r$deviation[1, 3:8]) < -0.2))
})

# ---------------------------------------------------------------------------
# Piege 7 : compteur borne [0, Nmax], statut d'anomalie NON definitif, sol nu DEFINITIF
#   fordead/workflow.py:1298-1301 ; compute_status (:1308-) ; config.py:157-160
# ---------------------------------------------------------------------------
test_that("piege 7 : anomalie confirmee a 3, retour a 0 quand le compteur retombe a 0", {
  r <- res_a()
  # pixel 2 : flags j3..j8 puis plus rien
  expect_identical(as.integer(r$anomaly_count[2, 1:12]),
                   c(0L, 0L, 1L, 2L, 3L, 3L, 3L, 3L, 2L, 1L, 0L, 0L))
  expect_identical(as.integer(r$anomaly_confirmed[2, 1:12]),
                   c(0L, 0L, 0L, 0L, 1L, 1L, 1L, 1L, 1L, 1L, 0L, 0L))   # retombe a 0 avec le compteur
  expect_identical(as.integer(r$consecutive_detections[2, 1:12]),
                   c(0L, 0L, 0L, 0L, 1L, 2L, 3L, 4L, 5L, 6L, 0L, 0L))
  expect_equal(as.numeric(r$anomaly_index[2, 11:24]), rep(0, 14))
  # le compteur ne depasse jamais Nmax = 3 (bornage haut), meme apres 10 anomalies
  expect_true(max(as.integer(r$anomaly_count)) == 3L)
  # pixel 8 : alternance, decrement de 1 par non-anomalie
  expect_identical(as.integer(r$anomaly_count[8, 1:9]), c(1L, 2L, 1L, 2L, 3L, 3L, 2L, 1L, 0L))
  expect_identical(as.integer(r$anomaly_confirmed[8, 1:9]), c(0L, 0L, 0L, 0L, 1L, 1L, 1L, 1L, 0L))
})

test_that("piege 7 : le statut du sol nu est definitif (stop_confirmed reste a 1)", {
  r <- res_a()
  # pixel 6 : sol nu j2..j6 -> compteur 1,2,3 -> confirme a j4 ; compteur redescend a 0, statut reste 1
  expect_identical(as.integer(r$stop_count[6, 1:10]), c(0L, 1L, 2L, 3L, 3L, 3L, 2L, 1L, 0L, 0L))
  expect_true(all(as.integer(r$stop_count[6, 9:24]) == 0L))
  expect_true(all(as.integer(r$stop_confirmed[6, 4:24]) == 1L))
  expect_true(all(as.integer(r$stop_confirmed[6, 1:3]) == 0L))
  # pixel 14 : meme regime
  expect_true(all(as.integer(r$stop_confirmed[14, 5:24]) == 1L))
  expect_true(all(as.integer(r$stop_count[14, 11:24]) == 0L))
  # pixel 7 NON modelise : l'anomalie est inerte mais le suivi du sol nu fonctionne (STOP_MASK
  # ne depend pas du modele : fordead/workflow.py stop_analysis)
  expect_true(all(as.integer(r$anomaly_confirmed[7, ]) == 0L))
  expect_true(all(as.integer(r$anomaly_flag[7, ]) == 0L))
  expect_true(all(as.integer(r$stop_confirmed[7, 5:24]) == 1L))
  expect_true(all(as.numeric(r$anomaly_index[7, ]) == 0))
})

# ---------------------------------------------------------------------------
# Piege 8 : date masquee -> compteurs, CONSECUTIVE_DETECTIONS et ANOMALY_INDEX maintenus
#   fordead/workflow.py:1383-1386 (n.where(~mask, n_prev)) ; :1445-1451 (ci.where(~mask, ci_prev))
# ---------------------------------------------------------------------------
test_that("piege 8 : pixel masque au milieu d'une serie de confirmations garde ses valeurs", {
  r <- res_a()
  # pixel 5 : anomalies j1..j10, masques j6 (nuage) et j7 (CRSWIR NA)
  expect_identical(as.integer(r$anomaly_count[5, 1:13]),
                   c(1L, 2L, 3L, 3L, 3L, 3L, 3L, 3L, 3L, 3L, 2L, 1L, 0L))
  expect_identical(as.integer(r$consecutive_detections[5, 1:12]),
                   c(0L, 0L, 1L, 2L, 3L, 3L, 3L, 4L, 5L, 6L, 7L, 8L))   # j6, j7 : valeur du jour precedent
  expect_identical(as.integer(r$anomaly_confirmed[5, 1:13]),
                   c(0L, 0L, 1L, 1L, 1L, 1L, 1L, 1L, 1L, 1L, 1L, 1L, 0L))
  ai <- as.numeric(r$anomaly_index[5, ])
  expect_identical(ai[6], ai[5])   # maintenu, pas recalcule
  expect_identical(ai[7], ai[5])
  expect_true(ai[5] > 0.2)
  expect_reels(r$anomaly_index[5, ], att$A_ci[5, ], 1.5e-7, "anomaly_index pixel 5")
  # le NA de CRSWIR a j7 ne propage pas de NA : deviation NA mais compteurs entiers
  expect_true(is.na(r$deviation[5, 7]))
  expect_false(anyNA(r$anomaly_count[5, ]))
  # sol nu : compteur maintenu sous masque (pixel 14 : 1, 2, [2, 2], 3)
  expect_identical(as.integer(r$stop_count[14, 1:6]), c(1L, 2L, 2L, 2L, 3L, 3L))
})

# ---------------------------------------------------------------------------
# Piege 9 : nmax_anomaly / nmax_stop ne sont jamais lus par fordead (Nmax = 3 quoi qu'il arrive)
#   fordead/config.py:157,159 ; fordead/workflow.py:715 (*kwargs), :1236 (Nmax = 3)
# ---------------------------------------------------------------------------
test_that("piege 9 : Nmax vaut 3, confirmation a la 3e detection, pas a la 5e", {
  r <- res_a()
  # 3e anomalie consecutive -> confirme (pixel 4 : j3 ; pixel 2 : j5)
  expect_equal(as.integer(r$anomaly_confirmed[4, 3]), 1L)
  expect_equal(as.integer(r$anomaly_confirmed[4, 2]), 0L)
  expect_equal(as.integer(r$anomaly_confirmed[2, 5]), 1L)
  expect_equal(as.integer(r$stop_confirmed[6, 4]), 1L)
  f <- get(".fordead_natif_noyau", envir = asNamespace("nemeton"))
  noms <- names(formals(f))
  presents <- intersect(c("nmax_anomaly", "nmax_stop"), noms)
  # si le noyau expose ces parametres, ils doivent rester sans effet (comportement fordead)
  for (p in presents) {
    args <- list(5L)
    names(args) <- p
    r5 <- do.call(lance, c(list(fab_serie_a()), args))
    expect_identical(as.integer(r5$anomaly_count), as.integer(r$anomaly_count), info = p)
    expect_identical(as.integer(r5$anomaly_confirmed), as.integer(r$anomaly_confirmed), info = p)
    expect_identical(as.integer(r5$stop_confirmed), as.integer(r$stop_confirmed), info = p)
  }
  expect_true(TRUE)
})

# ---------------------------------------------------------------------------
# Cas du terrain
# ---------------------------------------------------------------------------
test_that("terrain : pixel entierement invalide ou non modelise -> pas d'erreur, couches inertes", {
  r <- res_a()
  expect_false(r$modelise[12])
  expect_true(all(is.na(r$coeff[12, ])))
  for (k in c("anomaly_flag", "anomaly_count", "anomaly_confirmed", "stop_count",
              "stop_confirmed", "consecutive_detections")) {
    expect_true(all(as.integer(r[[k]][12, ]) == 0L), info = k)
  }
  expect_true(all(as.numeric(r$anomaly_index[12, ]) == 0))
})

test_that("terrain : B05 > 700 pendant l'apprentissage ne modifie pas le modele", {
  r <- res_a()
  # pixel 11 = pixel 1 (mot pour mot) mais stop_mask TRUE sur toute la periode d'apprentissage
  expect_true(max(abs(r$coeff[11, ] - r$coeff[1, ])) < 1e-12)
  expect_true(max(abs(r$coeff[13, ] - r$coeff[1, ])) < 1e-12)
  expect_true(all(as.integer(r$stop_count[11, ]) == 0L))
  expect_true(all(as.integer(r$stop_confirmed[11, ]) == 0L))
})

test_that("terrain : les pixels sont independants et l'ordre des lignes est respecte", {
  s <- fab_serie_a()
  r <- res_a()
  idx <- 14:1
  s2 <- s
  s2$crswir <- s$crswir[idx, ]
  s2$invalide <- s$invalide[idx, ]
  s2$stop_mask <- s$stop_mask[idx, ]
  r2 <- lance(s2)
  for (k in c("anomaly_flag", "anomaly_count", "anomaly_confirmed", "stop_count",
              "stop_confirmed", "consecutive_detections")) {
    expect_identical(as.integer(r2[[k]]), as.integer(r[[k]][idx, ]), info = k)
  }
  expect_true(ecart_max(r2$anomaly_index, r$anomaly_index[idx, ]) < 1e-12)
  expect_true(ecart_max(r2$coeff, r$coeff[idx, ]) < 1e-12)
})

test_that("date_fin_apprentissage : l'egalite appartient a l'apprentissage", {
  s <- fab_serie_a()
  # un jour de plus : meme partition (la date suivante est 10 jours plus tard)
  r_plus <- noyau(crswir = s$crswir, invalide = s$invalide, stop_mask = s$stop_mask,
                  dates = s$dates, date_fin_apprentissage = s$fin + 1)
  expect_equal(ncol(r_plus$anomaly_count), 24L)
  expect_identical(as.integer(r_plus$anomaly_count), as.integer(res_a()$anomaly_count))
  # un jour de moins : la derniere date d'apprentissage devient la 1re date suivie
  r_moins <- noyau(crswir = s$crswir, invalide = s$invalide, stop_mask = s$stop_mask,
                   dates = s$dates, date_fin_apprentissage = s$fin - 1)
  expect_equal(ncol(r_moins$anomaly_count), 25L)
  expect_equal(nrow(r_moins$coeff), 14L)
})

test_that("terrain : dimensions incoherentes -> erreur, pas de recyclage silencieux", {
  s <- fab_serie_a()
  expect_equal(nrow(res_a()$coeff), 14L)   # le cas valide marche d'abord (sinon l'erreur serait celle d'une fonction absente)
  expect_error(noyau(crswir = s$crswir, invalide = s$invalide[, -1], stop_mask = s$stop_mask,
                     dates = s$dates, date_fin_apprentissage = s$fin))
  expect_error(noyau(crswir = s$crswir, invalide = s$invalide, stop_mask = s$stop_mask,
                     dates = s$dates[-1], date_fin_apprentissage = s$fin))
})
