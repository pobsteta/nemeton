# Spec 075, etape 3 : noyau par pixel natif contre les couches de fordead
# (fd_686_all/{ANOMALY_FLAG,ANOMALY_COUNT,ANOMALY_CONFIRMED,STOP_COUNT,STOP_CONFIRMED,
#  CONSECUTIVE_DETECTIONS,PREDICTION,DEVIATION,ANOMALY_INDEX} + fit/model.tif).
# La lecture et les masques sont ceux des etapes 1 et 2 (natifs ; masques calcules sur le CRSWIR relu en float32 si RELECTURE_F32, comme fordead).
# usage (depuis la racine du depot) :
#   Rscript specs/075-fordead-moteur-natif/mesures/etape3_noyau.R [REFERENCE] [SORTIE.tsv] [MOTEUR] [RELECTURE_F32 = TRUE] [LON] [LAT] [TAILLE_PX]
#   MOTEUR : auto (defaut) | r | rust
args <- commandArgs(TRUE)
arg <- function(i, def) if (length(args) >= i) args[i] else def
ref    <- arg(1, path.expand("~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser"))
sortie <- arg(2, "specs/075-fordead-moteur-natif/mesures/etape3_noyau.tsv")
moteur <- arg(3, "auto")
relecture_f32 <- as.logical(arg(4, "TRUE"))
lon <- as.numeric(arg(5, "6.08")); lat <- as.numeric(arg(6, "46.55")); taille <- as.numeric(arg(7, "686"))
suppressMessages(pkgload::load_all(".", quiet = TRUE))
t0 <- Sys.time()
dossier <- file.path(ref, "data_31TGM_1372")
scenes <- jsonlite::read_json(file.path(dossier, "scenes.json"), simplifyVector = TRUE)
scenes <- scenes[scenes$date >= "2017-01-01" & scenes$date <= "2019-12-31", ]
scenes <- scenes[order(scenes$date), ]
fichiers <- as.vector(outer(file.path(dossier, scenes$id), paste0(c("B02", "B04", "B05", "B8A", "B11", "B12"), ".tif"), file.path))
crs <- terra::crs(terra::rast(fichiers[1]))
bornes <- .fordead_natif_bornes_sources(fichiers)
pt <- sf::st_transform(sf::st_sfc(sf::st_point(c(lon, lat)), crs = 4326), crs)
xy <- sf::st_coordinates(pt)[1, ]; h <- taille * 10 / 2
boite <- sf::st_as_sfc(sf::st_bbox(c(xmin = xy[[1]] - h, ymin = xy[[2]] - h, xmax = xy[[1]] + h,
                                     ymax = xy[[2]] + h), crs = sf::st_crs(crs)))
geo <- sf::st_transform(sf::st_transform(boite, 4326), sf::st_crs(crs))
grille <- .fordead_natif_grille_zone(bornes, res = 10, geometrie = geo, crs = crs)

# --- lecture + masques -> matrices pixels x dates ----------------------------------------------
np <- grille$nx * grille$ny; nt <- nrow(scenes)
crswir <- matrix(NA_real_, np, nt); invalide <- matrix(FALSE, np, nt); stopm <- matrix(FALSE, np, nt)
k <- 0L
invisible(.fordead_natif_lire_pile(dossier, scenes, grille, function(s, bandes) {
  k <<- k + 1L
  m <- .fordead_natif_masques(bandes)
  crswir[, k] <<- as.vector(m$crswir); invalide[, k] <<- as.vector(m$pixel_invalide)
  stopm[, k] <<- as.vector(m$stop)
  if (relecture_f32) {
    # fordead relit CRSWIR en float32 avant compute_masks : INVALID_INDEX_MASK sur la valeur f32
    c32 <- .fordead_f32(as.vector(m$crswir))
    invalide[, k] <<- as.vector(m$nuage_ombre) | (!is.na(c32) & (c32 < 0.25 | c32 > 2)) | is.na(c32)
  }
  NULL
}))
cat(sprintf("lecture + masques : %.0f s\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
t1 <- Sys.time()
dates <- as.Date(scenes$date)
res <- .fordead_natif_noyau(crswir, invalide, stopm, dates, as.Date("2018-12-31"),
                            seuil_anomalie = 0.16, nmin = 10L, moteur = moteur,
                            relecture_f32 = relecture_f32)
duree_noyau <- as.numeric(difftime(Sys.time(), t1, units = "secs"))
cat(sprintf("noyau (%s) : %.1f s\n", moteur, duree_noyau))

# --- comparaison -----------------------------------------------------------------------------
fd <- file.path(ref, "fd_686_all")
suivies <- dates[dates > as.Date("2018-12-31")]
lire <- function(couche, date) {
  f <- file.path(fd, couche, sprintf("fordead_%s_%s.tif", gsub("-", "", date), couche))
  if (!file.exists(f)) return(NULL)
  as.vector(terra::as.matrix(terra::rast(f), wide = TRUE))
}
couches <- list(ANOMALY_FLAG = c("anomaly_flag", "int"), ANOMALY_COUNT = c("anomaly_count", "int"),
  ANOMALY_CONFIRMED = c("anomaly_confirmed", "int"), STOP_COUNT = c("stop_count", "int"),
  STOP_CONFIRMED = c("stop_confirmed", "int"), CONSECUTIVE_DETECTIONS = c("consecutive_detections", "int"),
  PREDICTION = c("prediction", "reel"), DEVIATION = c("deviation", "reel"), ANOMALY_INDEX = c("anomaly_index", "reel"))
tab <- list()
for (cn in names(couches)) {
  nom <- couches[[cn]][1]; type <- couches[[cn]][2]
  for (j in seq_along(suivies)) {
    r <- lire(cn, suivies[j]); if (is.null(r)) next
    n <- as.vector(res[[nom]][, j])
    na_r <- is.na(r); na_n <- is.na(n)
    both <- !na_r & !na_n
    ecart <- NA_real_; flagbord <- NA_integer_
    if (type == "int") {
      diff <- sum(r[both] != n[both])
      if (cn == "ANOMALY_FLAG") {
        d <- as.vector(res$deviation[, j]); bord <- !is.na(d) & abs(d - 0.16) < 1e-5
        flagbord <- sum(both & r != n & bord)
      }
    } else {
      ecart <- if (any(both)) max(abs(r[both] - n[both])) else 0
      diff <- sum(abs(r[both] - n[both]) > 1e-5)
    }
    tab[[length(tab) + 1L]] <- data.frame(couche = cn, date = as.character(suivies[j]), px = length(r),
      diff = diff, na_diff = sum(na_r != na_n), ecart_max = ecart, flag_au_bord = flagbord)
  }
}
tab <- do.call(rbind, tab)
# coefficients (fit/model.tif : 5 bandes)
mf <- file.path(fd, "fit", "model.tif")
if (file.exists(mf)) {
  mr <- sapply(seq_len(5), function(i) as.vector(terra::as.matrix(terra::rast(mf)[[i]], wide = TRUE)))
  both <- !is.na(mr[, 1]) & !is.na(res$coeff[, 1])
  tab <- rbind(tab, data.frame(couche = "COEFF", date = "fit", px = nrow(mr),
    diff = sum(apply(abs(mr[both, , drop = FALSE] - res$coeff[both, , drop = FALSE]), 1, max) > 1e-5),
    na_diff = sum(is.na(mr[, 1]) != is.na(res$coeff[, 1])),
    ecart_max = max(abs(mr[both, ] - res$coeff[both, ])), flag_au_bord = NA_integer_))
}
utils::write.table(tab, sortie, sep = "\t", quote = FALSE, row.names = FALSE)
for (n in unique(tab$couche)) {
  t <- tab[tab$couche == n, ]
  cat(sprintf("%-24s dates %2d  px %.0f  differents %.0f  NA differents %.0f  ecart max %s%s\n", n, nrow(t),
      sum(t$px), sum(t$diff), sum(t$na_diff), format(suppressWarnings(max(t$ecart_max, na.rm = TRUE)), digits = 3),
      if (n == "ANOMALY_FLAG") sprintf("  dont au bord du seuil %.0f", sum(t$flag_au_bord)) else ""))
}
cat("duree_s:", round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1), "\n")
