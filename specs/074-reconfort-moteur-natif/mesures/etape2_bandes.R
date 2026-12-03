#!/usr/bin/env Rscript
# Spec 074, etape 2 : bandes FRE bicubiques (terra) contre une reference de
# remplacement. Les bandes reprojetees par IOTA2 (OTB Superimpose) ne sont PAS
# conservees dans la reference zone 76, et OTB n'est pas installe sur la machine :
# la mesure compare donc `terra` cubic a un noyau de Keys (a = -0.5, rayon 2,
# separable, bord replique) ecrit ici independamment. Elle ne prouve pas
# l'egalite avec OTB `bco` ; elle mesure l'ecart a ce noyau et aux bords.
#
# Usage :
#   Rscript etape2_bandes.R <dossier_scenes> [sortie.tsv] [n_dates] [reference.tif]
#
# Lecture seule sur <dossier_scenes>. Les donnees ne sont pas versionnees.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1L) stop("usage: etape2_bandes.R <dossier_scenes> [sortie.tsv] [n_dates] [reference.tif]")
dossier <- args[1L]
sortie <- if (length(args) >= 2L) args[2L] else "etape2_bandes.tsv"
n_dates <- if (length(args) >= 3L) as.integer(args[3L]) else 6L
ref_grille <- if (length(args) >= 4L) args[4L] else NULL

racine <- normalizePath(file.path(dirname(sub("^--file=", "",
  grep("^--file=", commandArgs(FALSE), value = TRUE)[1L])), "..", "..", ".."))
source(file.path(racine, "R", "reconfort_natif_masque.R"))
source(file.path(racine, "R", "reconfort_natif_bandes.R"))

# Poids de Keys (a = -0.5) aux distances d des 4 voisins.
keys <- function(d) {
  d <- abs(d)
  ifelse(d <= 1, 1.5 * d^3 - 2.5 * d^2 + 1,
         ifelse(d < 2, -0.5 * d^3 + 2.5 * d^2 - 4 * d + 2, 0))
}

# Bicubique separable d'une bande source (matrice) vers la grille `g`.
cubique_ref <- function(src, g) {
  m <- terra::as.matrix(src, wide = TRUE)
  nr_s <- nrow(m); nc_s <- ncol(m)
  idx <- function(cible_centres, orig, res, n) {
    u <- (cible_centres - orig) / res - 0.5
    k <- floor(u); t <- u - k
    list(k = k, t = t, n = n)
  }
  cx <- terra::xFromCol(g, 1:terra::ncol(g))
  cy <- terra::yFromRow(g, 1:terra::nrow(g))
  ix <- idx(cx, terra::xmin(src), terra::res(src)[1L], nc_s)
  iy <- idx(terra::ymax(src) - cy, 0, terra::res(src)[2L], nr_s)
  # colonnes puis lignes
  appl <- function(M, i, marge_dim) {
    out <- 0
    for (o in -1:2) {
      kk <- pmin(pmax(i$k + o, 0), i$n - 1) + 1
      w <- keys(i$t - o)
      out <- out + (if (marge_dim == 2) sweep(M[, kk, drop = FALSE], 2, w, `*`)
                    else sweep(M[kk, , drop = FALSE], 1, w, `*`))
    }
    out
  }
  appl(appl(m, ix, 2), iy, 1)
}

scenes <- sort(list.dirs(dossier, recursive = FALSE))
date_de <- function(x) sub("^SENTINEL2[ABC]_([0-9]{8}).*$", "\\1", basename(x))
scenes <- scenes[order(date_de(scenes))]
if (is.null(ref_grille)) {
  ref_grille <- .reconfort_natif_fichier_bande(scenes[1L], "B2")
}
grille <- terra::rast(ref_grille)[[1L]]
cat("Grille :", ref_grille, dim(grille)[1:2], terra::res(grille), "\n")
# Dates avec au moins un pixel valide (certaines sont entierement NoData = -10000,
# tuile hors passage) ; echantillon regulier parmi elles.
valides <- vapply(scenes, function(sc) {
  terra::global(terra::rast(.reconfort_natif_fichier_bande(sc, "B5")),
                "notNA")[[1L]] > 0
}, logical(1))
cat("Dates avec donnees :", sum(valides), "sur", length(scenes), "\n")
sv <- scenes[valides]
choix <- sv[unique(round(seq(1, length(sv), length.out = n_dates)))]

res <- list()
for (sc in choix) {
  t0 <- Sys.time()
  # fenetre de 256 lignes : cout de la branche de lecture par fenetre
  t_f <- system.time(.reconfort_natif_bandes_scene(sc, grille = grille,
                                                   bandes = "B11"))[["elapsed"]]
  nat <- .reconfort_natif_bandes_scene(sc, grille = grille)
  for (b in names(nat)) {
    src <- terra::rast(.reconfort_natif_fichier_bande(sc, b))
    # valeurs brutes : certains fichiers declarent un NoData
    vn <- terra::as.matrix(nat[[b]], wide = TRUE)
    vr <- round(cubique_ref(src, grille))
    ok <- !is.na(vn) & !is.na(vr)
    d <- abs(vn - vr)[ok]
    nr <- nrow(vn); nc <- ncol(vn)
    bord <- matrix(FALSE, nr, nc)
    bord[c(1:2, (nr - 1):nr), ] <- TRUE; bord[, c(1:2, (nc - 1):nc)] <- TRUE
    db <- abs(vn - vr)[ok & bord]
    di <- abs(vn - vr)[ok & !bord]
    res[[length(res) + 1L]] <- data.frame(
      date = date_de(sc), bande = b, n = sum(ok),
      ecart_moyen = mean(d), p99 = unname(stats::quantile(d, 0.99)),
      max = max(d), part_nulle = mean(d == 0),
      part_nulle_bord = mean(db == 0), ecart_moyen_bord = mean(db),
      part_nulle_interieur = mean(di == 0), p99_interieur = unname(stats::quantile(di, 0.99)),
      max_interieur = max(di),
      secondes_fenetre_b11_total = t_f)
  }
  cat(date_de(sc), format(round(difftime(Sys.time(), t0, units = "secs"), 1)), "\n")
}
res <- do.call(rbind, res)
utils::write.table(res, sortie, sep = "\t", quote = FALSE, row.names = FALSE)
print(aggregate(cbind(ecart_moyen, p99, part_nulle, part_nulle_interieur, max_interieur) ~ bande, res, mean))
