#!/usr/bin/env Rscript
# Spec 074, etape 3 : gap-filling natif (R ou Rust) puis caracteristiques v3 et
# votes SharkRF, sur un echantillon de pixels du masque OSO de la zone 76, contre
# les votes d'IOTA2 (`classif/PROBAMAP_*` = `final/ProbabilityMap_seed_0.tif`).
#
# Usage :
#   Rscript etape3_gapfilling.R <reference_zone76> <sortie_prefixe> [n_pixels] [lib_nemeton]
#
# Deux entrees, pour isoler l'etape :
#  - "iota2"  : bandes (FRE_STACK) et masques (BINARY_MASK) d'IOTA2 eux-memes ;
#  - "natif"  : masque (etape 1) et bandes bicubiques (etape 2) natifs.
# Variantes de conversion (trunc, round, aucune) et, en natif, effet de chaque
# correction retiree une a une (plus proche voisin, sans int16, masque 093).
# Les donnees de reference ne sont pas versionnees : seul ce script l'est.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2L) stop("usage: etape3_gapfilling.R <reference_zone76> <sortie_prefixe> [n_pixels] [lib]")
ref <- args[1L]
pref <- args[2L]
n_pix <- if (length(args) >= 3L) as.integer(args[3L]) else 1000L
if (length(args) >= 4L) .libPaths(c(args[4L], .libPaths()))
ns <- asNamespace("nemeton")
f <- function(x) get(x, envir = ns)
BORD <- 3L

# Zone et annee : defaut zone 76 / 2026 ; zone 67 / 2025 : ETAPE_ZONE=67 ETAPE_ANNEE=2025.
zone <- Sys.getenv("ETAPE_ZONE", "76"); annee <- as.integer(Sys.getenv("ETAPE_ANNEE", "2026"))
res <- file.path(ref, "results", sprintf("iota2_results_classif_labels-z%s-S2_%d", zone, annee))
grille <- terra::rast(Sys.glob(file.path(res, "features", "T31TFN", "tmp",
                                         "Sentinel2_T31TFN_reference.tif"))[1L])[[1L]]
oso <- terra::rast(file.path(ref, "masks", "mask_oso_deciduous_compress.tif"))
pm <- terra::rast(file.path(res, "final", "ProbabilityMap_seed_0.tif"))
v_ref_all <- terra::values(pm)
# NoData = 0 sur les votes : un vote nul se lit NA (mission 145, zone 67) ; on le remet a 0 et
# l'on garde les pixels ayant au moins un vote (meme eligibilite qu'avant sur la zone 76).
elig <- which(terra::values(oso)[, 1L] == 1 & rowSums(!is.na(v_ref_all)) > 0L)
v_ref_all[is.na(v_ref_all)] <- 0L
cat("Pixels eligibles (OSO et vote IOTA2) :", length(elig), "\n")
set.seed(93)
cells <- sort(sample(elig, n_pix))
v_ref <- v_ref_all[cells, , drop = FALSE]
cl_ref <- max.col(v_ref, ties.method = "first")
rc <- terra::rowColFromCell(grille, cells)
nr <- terra::nrow(grille); nc <- terra::ncol(grille)
hors_bord <- rc[, 1L] > BORD & rc[, 1L] <= nr - BORD & rc[, 2L] > BORD & rc[, 2L] <= nc - BORD
cat("Pixels a moins de", BORD, "pixels du bord :", sum(!hors_bord), "\n")

dd <- file.path(ref, "s2_download", "extracted", "T31TFN")
scenes <- sort(list.dirs(dd, recursive = FALSE))
date_de <- function(x) as.Date(sub("^SENTINEL2[ABC]_([0-9]{8}).*$", "\\1", basename(x)), "%Y%m%d")
scenes <- scenes[order(date_de(scenes))]
pos <- c(B4 = 3L, B5 = 4L, B6 = 5L, B8A = 8L, B11 = 9L, B12 = 10L)
bandes <- names(pos)

# --- Entrees IOTA2 aux pixels --------------------------------------------------
lire_iota2 <- function(sc) {
  stk <- list.files(sc, "_FRE_STACK\\.tif$", full.names = TRUE)
  mk <- list.files(sc, "_BINARY_MASK\\.tif$", full.names = TRUE, recursive = TRUE)
  b <- terra::extract(terra::rast(stk, lyrs = unname(pos)), cells)
  m <- terra::extract(terra::rast(mk), cells)[, 1L]
  m[is.na(m)] <- 0  # le fichier declare NoData = 0
  list(b = as.matrix(b), m = m)
}
t0 <- Sys.time()
io <- lapply(scenes, lire_iota2)
cat("Lecture IOTA2 :", round(difftime(Sys.time(), t0, units = "secs")), "s\n")
mask_io <- sapply(io, `[[`, "m")                       # pixels x dates, 1 = masque
band_io <- lapply(seq_along(bandes), function(k) sapply(io, function(x) x$b[, k]))
names(band_io) <- bandes
avec_donnees <- colSums(mask_io == 0) > 0
cat("Dates avec au moins un pixel utilisable parmi l'echantillon :", sum(avec_donnees),
    "sur", length(scenes), "\n")
nodata_valide <- sum(sapply(seq_along(bandes), function(k) sum(mask_io == 0 & band_io[[k]] == -10000)))
cat("Cellules a masque 0 mais NoData -10000 (toutes bandes) :", nodata_valide, "\n")
dobs <- date_de(scenes)
dsortie <- f(".reconfort_dates_grille")(annee)
cat("Dates de sortie :", length(dsortie), format(range(dsortie)), "\n")

modele <- f("reconfort_sharkrf_lire")(file.path(ref, "models", "v3", "model_1_seed_0.txt"))
votes <- function(obs, valide, dates, conv) {
  x <- f(".reconfort_natif_caracteristiques")(obs, valide, dates, dsortie, conv)
  f("reconfort_sharkrf_predire")(modele, x)
}
# Metriques contre IOTA2 : sur l'echantillon entier et hors bord de 3 pixels.
mesurer <- function(v, nom) {
  do.call(rbind, lapply(c("entier", "hors_bord"), function(z) {
    s <- if (z == "entier") rep(TRUE, length(cells)) else hors_bord
    cl <- max.col(v, ties.method = "first")
    p_ref <- tabulate(cl_ref[s], 3L) / sum(s) * 100
    p_nat <- tabulate(cl[s], 3L) / sum(s) * 100
    data.frame(variante = nom, zone = z, n = sum(s), n_votes_na = sum(is.na(v[s, 1L])),
      classe_identique_pct = 100 * mean(cl[s] == cl_ref[s]),
      ecart_votes_moyen = mean(abs(v[s, ] - v_ref[s, ])),
      ecart_votes_max = max(abs(v[s, ] - v_ref[s, ])),
      part_ref_1 = p_ref[1L], part_nat_1 = p_nat[1L],
      part_ref_2 = p_ref[2L], part_nat_2 = p_nat[2L],
      part_ref_3 = p_ref[3L], part_nat_3 = p_nat[3L],
      ecart_part_max_points = max(abs(p_nat - p_ref)))
  }))
}
out <- list()
conv_voulues <- c("trunc", "round", "aucune")
for (cv in conv_voulues) {
  t1 <- Sys.time()
  out[[length(out) + 1L]] <- mesurer(votes(band_io, mask_io == 0, dobs, cv), paste0("iota2_entrees_", cv))
  cat("iota2", cv, round(difftime(Sys.time(), t1, units = "secs")), "s\n")
}

# --- Entrees natives (etapes 1 et 2) ---------------------------------------------
sv <- scenes[avec_donnees]
cat("Chaine native sur", length(sv), "dates\n")
nat_b <- vector("list", length(sv)); nat_m <- vector("list", length(sv))
near_b <- vector("list", length(sv)); m093 <- vector("list", length(sv))
xy <- terra::xyFromCell(grille, cells)
t2 <- Sys.time()
for (i in seq_along(sv)) {
  sc <- sv[i]
  mk <- f(".reconfort_natif_masque_scene")(sc, grille = grille)
  nat_m[[i]] <- terra::extract(mk, cells)[, 1L]
  bd <- f(".reconfort_natif_bandes_scene")(sc, grille = grille)
  nat_b[[i]] <- as.matrix(terra::extract(bd, cells))
  # plus proche voisin (prototype 091/093) : valeur de la cellule source
  near_b[[i]] <- sapply(bandes, function(b) {
    terra::extract(terra::rast(f(".reconfort_natif_fichier_bande")(sc, b)), xy,
                   method = "simple")[, 1L]
  })
  # masque du prototype : CLM R1 et R2, EDG R1, SAT R1 et R2, en plus proche voisin
  fm <- list.files(sc, "_(CLM_R[12]|SAT_R[12]|EDG_R1)\\.tif$", recursive = TRUE, full.names = TRUE)
  m093[[i]] <- as.integer(rowSums(sapply(fm, function(p) {
    v <- terra::extract(terra::rast(p), xy, method = "simple")[, 1L]
    v[is.na(v)] <- 0
    v != 0
  })) > 0)
  if (i %% 10L == 0L) cat(i, "/", length(sv), round(difftime(Sys.time(), t2, units = "mins"), 1), "min\n")
}
cat("Chaine native :", round(difftime(Sys.time(), t2, units = "mins"), 1), "min\n")
dn <- date_de(sv)
mat <- function(l, k) sapply(l, function(x) x[, k])
b_nat <- setNames(lapply(seq_along(bandes), function(k) mat(nat_b, k)), bandes)
b_near <- setNames(lapply(seq_along(bandes), function(k) mat(near_b, k)), bandes)
m_nat <- sapply(nat_m, identity)
m_093 <- sapply(m093, identity)
# Cellule masquee de la grille : valeur NA cote natif (hors emprise) ; le masque
# natif reste la seule source de validite.
for (k in bandes) b_nat[[k]][is.na(b_nat[[k]])] <- 0
for (k in bandes) b_near[[k]][is.na(b_near[[k]])] <- 0
natif <- list(
  natif_complet            = list(b_nat,  m_nat, "trunc"),
  natif_sans_bicubique     = list(b_near, m_nat, "trunc"),
  natif_sans_int16         = list(b_nat,  m_nat, "aucune"),
  natif_arrondi_au_lieu_de_troncature = list(b_nat, m_nat, "round"),
  natif_masque_093         = list(b_nat,  m_093, "trunc"),
  natif_masque_iota2       = list(b_nat,  mask_io[, avec_donnees], "trunc"),
  natif_bandes_iota2       = list(lapply(band_io, function(m) m[, avec_donnees]), m_nat, "trunc"))
for (nm in names(natif)) {
  a <- natif[[nm]]
  out[[length(out) + 1L]] <- mesurer(votes(a[[1L]], a[[2L]] == 0, dn, a[[3L]]), nm)
}
tab <- do.call(rbind, out)
utils::write.table(tab, paste0(pref, "_zone76.tsv"), sep = "\t", quote = FALSE, row.names = FALSE)
print(tab, digits = 4)
saveRDS(list(cells = cells, v_ref = v_ref, hors_bord = hors_bord), paste0(pref, "_echantillon.rds"))
