#!/usr/bin/env Rscript
# Spec 074, etape 2 : bandes FRE bicubiques natives (terra, troncature vers 0)
# contre les bandes reprojetees par IOTA2 (OTB Superimpose, bco), lues dans les
# `*_FRE_STACK.tif` de la reference zone 76.
#
# Usage :
#   Rscript etape2_bandes.R <reference_zone76> [sortie.tsv] [n_dates|all]
#
# <reference_zone76> : copie figee de la sortie IOTA2 (lecture seule), qui contient
#   s2_download/extracted/T31TFN/<scene>/<scene>_FRE_STACK.tif (Int16, EPSG:2154,
#   NoData -10000) et results/*/features/T31TFN/tmp/Sentinel2_T31TFN_reference.tif.
# Ordre des couches du stack (iota2/sensors/sentinel2.py) : B2, B3, B4 = 3, B5 = 4,
# B6 = 5, B7, B8, B8A = 8, B11 = 9, B12 = 10.
# Les donnees de reference ne sont pas versionnees : seul ce script l'est.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1L) stop("usage: etape2_bandes.R <reference_zone76> [sortie.tsv] [n_dates|all]")
ref <- args[1L]
sortie <- if (length(args) >= 2L) args[2L] else "etape2_bandes.tsv"
n_dates <- if (length(args) >= 3L && args[3L] != "all") as.integer(args[3L]) else Inf
BORD <- 3L  # largeur de la bande de bord (pixels), rayon du noyau + 1

racine <- normalizePath(file.path(dirname(sub("^--file=", "",
  grep("^--file=", commandArgs(FALSE), value = TRUE)[1L])), "..", "..", ".."))
source(file.path(racine, "R", "reconfort_natif_masque.R"))
source(file.path(racine, "R", "reconfort_natif_bandes.R"))

fg <- Sys.glob(file.path(ref, "results", "*", "features", "T31TFN", "tmp",
                         "Sentinel2_T31TFN_reference.tif"))
grille <- terra::rast(fg[1L])[[1L]]
dd <- file.path(ref, "s2_download", "extracted", "T31TFN")
scenes <- sort(list.dirs(dd, recursive = FALSE))
date_de <- function(x) sub("^SENTINEL2[ABC]_([0-9]{8}).*$", "\\1", basename(x))
scenes <- scenes[order(date_de(scenes))]
pos <- c(B4 = 3L, B5 = 4L, B6 = 5L, B8A = 8L, B11 = 9L, B12 = 10L)
cat("Grille :", fg[1L], dim(grille)[1:2], terra::res(grille), "\n")

# Dates avec au moins un pixel valide (les autres sont entierement NoData).
valides <- vapply(scenes, function(sc) {
  terra::global(terra::rast(.reconfort_natif_fichier_bande(sc, "B5")),
                "notNA")[[1L]] > 0
}, logical(1))
cat("Dates avec donnees :", sum(valides), "sur", length(scenes), "\n")
sv <- scenes[valides]
if (is.finite(n_dates)) sv <- sv[unique(round(seq(1, length(sv), length.out = n_dates)))]

res <- list()
hist_diff <- list()  # histogrammes des ecarts absolus, pour les centiles groupes
for (sc in sv) {
  stk <- list.files(sc, "_FRE_STACK\\.tif$", full.names = TRUE)
  t_date <- system.time(nat <- .reconfort_natif_bandes_scene(sc, grille = grille))[["elapsed"]]
  for (b in names(pos)) {
    s <- terra::rast(stk, lyrs = pos[[b]])
    terra::NAflag(s) <- NaN  # valeur brute : -10000 reste -10000
    vr <- terra::as.matrix(s, wide = TRUE)
    vn <- terra::as.matrix(nat[[b]], wide = TRUE)
    nr <- nrow(vn); nc <- ncol(vn)
    bord <- matrix(FALSE, nr, nc)
    bord[c(1:BORD, (nr - BORD + 1L):nr), ] <- TRUE
    bord[, c(1:BORD, (nc - BORD + 1L):nc)] <- TRUE
    ok <- !is.na(vn) & vr != -10000
    d <- abs(vn - vr)
    for (zone in c("interieur", "bord")) {
      sel <- ok & (if (zone == "bord") bord else !bord)
      dz <- d[sel]
      res[[length(res) + 1L]] <- data.frame(
        date = date_de(sc), bande = b, zone = zone, n = length(dz),
        somme_ecarts = sum(dz), nuls = sum(dz == 0), max = if (length(dz)) max(dz) else NA,
        n_nat_na_ref_valide = sum(is.na(vn) & vr != -10000 & (if (zone == "bord") bord else !bord)),
        n_nat_valide_ref_nodata = sum(!is.na(vn) & vr == -10000 & (if (zone == "bord") bord else !bord)))
      tb <- table(pmin(dz, 5000))
      hist_diff[[paste(b, zone)]] <- c(hist_diff[[paste(b, zone)]], list(tb))
    }
  }
  cat(date_de(sc), round(t_date, 1), "s\n")
}
res <- do.call(rbind, res)
utils::write.table(res, sortie, sep = "\t", quote = FALSE, row.names = FALSE)

# Synthese groupee sur toutes les dates mesurees
cumul <- function(l) {
  v <- unlist(lapply(l, function(t) setNames(as.numeric(t), names(t))))
  tapply(v, names(v), sum)
}
agr <- do.call(rbind, lapply(split(res, list(res$bande, res$zone)), function(x) {
  h <- cumul(hist_diff[[paste(x$bande[1L], x$zone[1L])]])
  k <- as.numeric(names(h)); o <- order(k); k <- k[o]; h <- h[o]
  p99 <- k[which(cumsum(h) / sum(h) >= 0.99)[1L]]
  data.frame(bande = x$bande[1L], zone = x$zone[1L], dates = nrow(x), n = sum(x$n),
             part_identique = sum(x$nuls) / sum(x$n), ecart_moyen = sum(x$somme_ecarts) / sum(x$n),
             p99 = p99, max = max(x$max), n_nat_na_ref_valide = sum(x$n_nat_na_ref_valide),
             n_nat_valide_ref_nodata = sum(x$n_nat_valide_ref_nodata))
}))
utils::write.table(agr, sub("\\.tsv$", "_synthese.tsv", sortie), sep = "\t",
                   quote = FALSE, row.names = FALSE)
print(agr, digits = 5)

# Cout de la branche reprojection : une fenetre de 256 lignes, bande B11 lue
# depuis une copie en UTM 31N (EPSG:32631), reprojetee en cubic sur la grille.
sc1 <- sv[1L]
b11 <- terra::rast(.reconfort_natif_fichier_bande(sc1, "B11"))
b11u <- terra::project(b11, "EPSG:32631", method = "near",
                       filename = tempfile(fileext = ".tif"))
ex <- as.vector(terra::ext(grille)); ry <- terra::res(grille)[2L]
bloc <- terra::rast(xmin = ex[1L], xmax = ex[2L], ymin = ex[4L] - 256 * ry,
                    ymax = ex[4L], nrows = 256L, ncols = terra::ncol(grille),
                    crs = terra::crs(grille))
t_proj <- system.time(.reconfort_natif_lire_cubique(b11u, bloc))[["elapsed"]]
t_meme <- system.time(.reconfort_natif_lire_cubique(b11, bloc))[["elapsed"]]
cat(sprintf("Fenetre de 256 lignes, B11 : meme CRS %.2f s ; CRS different (UTM 31N) %.2f s\n",
            t_meme, t_proj))
