# Spec 075, etape 4 : sorties natives au format fordead -> classes 0-4 et date de premier
# deperissement, contre ceux calcules par le post-traitement actuel sur fd_686_all/ de fordead.
# Lecture, masques (CRSWIR float32) et noyau natifs ; sorties ecrites HORS de la reference.
# usage (depuis la racine du depot) :
#   (Python du premier controle de date : RETICULATE_PYTHON=~/.virtualenvs/nemeton-fordead/bin/python)
#   Rscript specs/075-fordead-moteur-natif/mesures/etape4_classes.R [REFERENCE] [SORTIE_NATIVE] [SORTIE.tsv]
args <- commandArgs(TRUE)
arg <- function(i, def) if (length(args) >= i) args[i] else def
ref    <- arg(1, path.expand("~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser"))
sortie_natif <- arg(2, file.path(tempdir(), "natif_686"))
tsv    <- arg(3, "specs/075-fordead-moteur-natif/mesures/etape4_classes.tsv")
stopifnot(!startsWith(normalizePath(sortie_natif, mustWork = FALSE), normalizePath(ref)))
suppressMessages(pkgload::load_all(".", quiet = TRUE))
t0 <- Sys.time()
dossier <- file.path(ref, "data_31TGM_1372")
scenes <- jsonlite::read_json(file.path(dossier, "scenes.json"), simplifyVector = TRUE)
scenes <- scenes[scenes$date >= "2017-01-01" & scenes$date <= "2019-12-31", ]
scenes <- scenes[order(scenes$date), ]
fichiers <- as.vector(outer(file.path(dossier, scenes$id), paste0(c("B02", "B04", "B05", "B8A", "B11", "B12"), ".tif"), file.path))
crs <- terra::crs(terra::rast(fichiers[1]))
bornes <- .fordead_natif_bornes_sources(fichiers)
pt <- sf::st_transform(sf::st_sfc(sf::st_point(c(6.08, 46.55)), crs = 4326), crs)
xy <- sf::st_coordinates(pt)[1, ]; h <- 686 * 10 / 2
boite <- sf::st_as_sfc(sf::st_bbox(c(xmin = xy[[1]] - h, ymin = xy[[2]] - h, xmax = xy[[1]] + h,
                                     ymax = xy[[2]] + h), crs = sf::st_crs(crs)))
geo <- sf::st_transform(sf::st_transform(boite, 4326), sf::st_crs(crs))
grille <- .fordead_natif_grille_zone(bornes, res = 10, geometrie = geo, crs = crs)

np <- grille$nx * grille$ny; nt <- nrow(scenes)
crswir <- matrix(NA_real_, np, nt); invalide <- matrix(FALSE, np, nt); stopm <- matrix(FALSE, np, nt)
k <- 0L
invisible(.fordead_natif_lire_pile(dossier, scenes, grille, function(s, bandes) {
  k <<- k + 1L
  m <- .fordead_natif_masques(bandes)
  crswir[, k] <<- as.vector(m$crswir); stopm[, k] <<- as.vector(m$stop)
  c32 <- .fordead_f32(as.vector(m$crswir))   # masques sur le CRSWIR relu en float32, comme fordead
  invalide[, k] <<- as.vector(m$nuage_ombre) | (!is.na(c32) & (c32 < 0.25 | c32 > 2)) | is.na(c32)
  NULL
}))
dates <- as.Date(scenes$date)
fin <- as.Date("2018-12-31")
res <- .fordead_natif_noyau(crswir, invalide, stopm, dates, fin, seuil_anomalie = 0.16, nmin = 10L,
                            relecture_f32 = TRUE)
unlink(sortie_natif, recursive = TRUE)
.fordead_natif_ecrire_sorties(res, crswir, invalide, dates, fin, grille, sortie_natif)
cat(sprintf("natif (lecture, masques, noyau, ecriture) : %.0f s\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))

fd <- file.path(ref, "fd_686_all")
lignes <- list()
ajouter <- function(nom, n, diff, note = "") lignes[[length(lignes) + 1L]] <<- data.frame(
  controle = nom, pixels = n, differents = diff, note = note)
mat <- function(f) as.vector(terra::as.matrix(terra::rast(f), wide = TRUE))

# 1. couches ecrites contre celles de fordead (meme nom, meme type, memes valeurs)
for (cn in c("ANOMALY_CONFIRMED", "CONSECUTIVE_DETECTIONS", "STOP_CONFIRMED", "ANOMALY_INDEX",
             "CRSWIR", "INVALID_PIXEL_MASK")) {
  fn <- basename(.list_layer_files(sortie_natif, cn)); ff <- basename(.list_layer_files(fd, cn))
  ajouter(paste0(cn, " : noms de fichiers"), length(ff), length(setdiff(ff, fn)) + length(setdiff(fn, ff)))
  n <- 0; dif <- 0; nadif <- 0; typ <- NA
  for (f in ff) {
    a <- mat(file.path(fd, cn, f)); b <- mat(file.path(sortie_natif, cn, f))
    n <- n + length(a); nadif <- nadif + sum(is.na(a) != is.na(b))
    ok <- !is.na(a) & !is.na(b)
    dif <- dif + sum(a[ok] != b[ok])
    typ <- c(typ, terra::datatype(terra::rast(file.path(fd, cn, f))) == terra::datatype(terra::rast(file.path(sortie_natif, cn, f))))
  }
  ajouter(paste0(cn, " : valeurs"), n, dif + nadif, sprintf("dont NA differents %d ; meme type : %s", nadif, all(typ, na.rm = TRUE)))
}
mf <- terra::as.matrix(terra::rast(file.path(fd, "fit", "model.tif")), wide = FALSE)
mn <- terra::as.matrix(terra::rast(file.path(sortie_natif, "fit", "model.tif")), wide = FALSE)
ok <- !is.na(mf[, 1]) & !is.na(mn[, 1])
ajouter("fit/model.tif", nrow(mf), sum(is.na(mf[, 1]) != is.na(mn[, 1])) + sum(apply(abs(mf[ok, ] - mn[ok, ]), 1, max) > 1e-5),
        sprintf("ecart max %.3g", max(abs(mf[ok, ] - mn[ok, ]))))
ajouter("fit/modelled_pixels.tif", nrow(mf), sum(mat(file.path(fd, "fit", "modelled_pixels.tif")) != mat(file.path(sortie_natif, "fit", "modelled_pixels.tif"))))

# 2. classes 0-4 : meme fonction, sur les sorties natives et sur celles de fordead
cl_n <- .fordead_2x_status_to_classes(sortie_natif); cl_f <- .fordead_2x_status_to_classes(fd)
vn <- as.vector(terra::values(cl_n)); vf <- as.vector(terra::values(cl_f))
ajouter("classes 0-4 (.fordead_2x_status_to_classes)", length(vf), sum(vn != vf | is.na(vn) != is.na(vf)),
        paste(utils::capture.output(print(table(vf, useNA = "ifany"))), collapse = " | "))

# 3. date de premier deperissement : natif sur sorties natives, natif sur fordead, Python sur fordead
fd_n <- .compute_first_dieback_date_natif(sortie_natif); fd_f <- .compute_first_dieback_date_natif(fd)
a <- as.vector(terra::values(fd_n)); b <- as.vector(terra::values(fd_f))
differe <- function(x, y) sum(xor(is.na(x), is.na(y)) | (!is.na(x) & !is.na(y) & x != y))   # NA = NA
ajouter("date premier deperissement : natif/natif vs natif/fordead", length(a), differe(a, b),
        sprintf("%d pixels dates", sum(!is.na(b))))
py <- tryCatch({
  fu <- reticulate::import("fordead.utils", convert = FALSE)
  as.vector(terra::values(.compute_first_dieback_date(fd, fu)))
}, error = function(e) { cat("Python indisponible :", conditionMessage(e), "\n"); NULL })
if (!is.null(py)) ajouter("date premier deperissement : natif/natif vs backward_start Python/fordead", length(py),
  differe(a, py), sprintf("%d pixels dates", sum(!is.na(py))))
tab <- do.call(rbind, lignes)
utils::write.table(tab, tsv, sep = "\t", quote = FALSE, row.names = FALSE)
print(tab, right = FALSE, row.names = FALSE)
cat("duree_s:", round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1), "\n")
