#!/usr/bin/env Rscript
# Spec 074, etape 1 : masque natif contre `*_BINARY_MASK.tif` d'IOTA2, date par date,
# sur tous les pixels de la grille.
#
# Usage :
#   Rscript etape1_masque.R <dossier_scenes> [sortie.tsv] [reference.tif]
#
# <dossier_scenes> : dossier des scenes MAJA L2A d'une tuile (un sous-dossier par
#   date, avec MASKS/*_BINARY_MASK.tif et FRE_B2). Lecture seule.
# [reference.tif]  : grille de reference (Sentinel2_<tuile>_reference.tif) ; a
#   defaut B2 de la premiere date, comme IOTA2 (EPSG:2154, 10 m).
# Les donnees de reference ne sont pas versionnees : seul ce script l'est.
# Convention lue sur la reference : 1 = masque, 0 = utilisable ; le fichier
# declare NoData=0, donc GDAL lit les 0 comme NA : NA est remis a 0 ici.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1L) stop("usage: etape1_masque.R <dossier_scenes> [sortie.tsv] [reference.tif]")
dossier <- args[1L]
sortie <- if (length(args) >= 2L) args[2L] else "etape1_masque.tsv"
ref_grille <- if (length(args) >= 3L) args[3L] else NULL

# Fonction du paquet, sourcee sans installer nemeton (racine = 3 niveaux au-dessus).
racine <- normalizePath(file.path(dirname(sub("^--file=", "",
  grep("^--file=", commandArgs(FALSE), value = TRUE)[1L])), "..", "..", ".."))
source(file.path(racine, "R", "reconfort_natif_masque.R"))

scenes <- sort(list.dirs(dossier, recursive = FALSE))
date_de <- function(x) sub("^SENTINEL2[ABC]_([0-9]{8}).*$", "\\1", basename(x))
scenes <- scenes[order(date_de(scenes))]
if (is.null(ref_grille)) {
  ref_grille <- list.files(scenes[1L], pattern = "_FRE_B2\\.tif$",
                           recursive = TRUE, full.names = TRUE)
}
grille <- terra::rast(ref_grille)[[1L]]
cat("Grille :", ref_grille, dim(grille)[1:2], terra::res(grille), "\n")

res <- lapply(scenes, function(sc) {
  f_ref <- list.files(sc, pattern = "_BINARY_MASK\\.tif$", recursive = TRUE,
                      full.names = TRUE)
  nat <- .reconfort_natif_masque_scene(sc, grille = grille)
  ref <- terra::rast(f_ref)
  vn <- terra::values(nat, mat = FALSE)
  vr <- terra::values(ref, mat = FALSE)
  vr[is.na(vr)] <- 0
  stopifnot(length(vn) == length(vr))
  data.frame(date = date_de(sc), scene = basename(sc), n = length(vn),
             identiques = sum(vn == vr), differents = sum(vn != vr),
             part = mean(vn == vr),
             natif_masques = sum(vn == 1), ref_masques = sum(vr == 1),
             part_inverse = mean(vn == 1 - vr))
})
res <- do.call(rbind, res)
utils::write.table(res, sortie, sep = "\t", quote = FALSE, row.names = FALSE)
cat(sprintf("Dates : %d | minimum %.5f %% | mediane %.5f %% | dates < 99.9 %% : %d\n",
            nrow(res), 100 * min(res$part), 100 * stats::median(res$part),
            sum(res$part < 0.999)))
