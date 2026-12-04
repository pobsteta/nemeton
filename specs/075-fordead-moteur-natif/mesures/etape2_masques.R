# Spec 075, etape 2 : CRSWIR et masques par date, calcul natif contre les couches de fordead
# (fd_686_all/{CRSWIR,CLOUD_SHADOW_MASK,INVALID_INDEX_MASK,INVALID_PIXEL_MASK,STOP_MASK}).
# La lecture est celle de l'etape 1 (grille calculee en R, avec masque de la geometrie).
# usage (depuis la racine du depot) :
#   Rscript specs/075-fordead-moteur-natif/mesures/etape2_masques.R [REFERENCE] [SORTIE.tsv] [LON] [LAT] [TAILLE_PX]
args <- commandArgs(TRUE)
arg <- function(i, def) if (length(args) >= i) args[i] else def
ref    <- arg(1, path.expand("~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser"))
sortie <- arg(2, "specs/075-fordead-moteur-natif/mesures/etape2_masques.tsv")
lon <- as.numeric(arg(3, "6.08")); lat <- as.numeric(arg(4, "46.55")); taille <- as.numeric(arg(5, "686"))
suppressMessages(pkgload::load_all(".", quiet = TRUE))
t0 <- Sys.time()
dossier <- file.path(ref, "data_31TGM_1372")
scenes <- jsonlite::read_json(file.path(dossier, "scenes.json"), simplifyVector = TRUE)
scenes <- scenes[scenes$date >= "2017-01-01" & scenes$date <= "2019-12-31", ]
bandes_noms <- c("B02", "B04", "B05", "B8A", "B11", "B12")
fichiers <- as.vector(outer(file.path(dossier, scenes$id), paste0(bandes_noms, ".tif"), file.path))

# --- grille (comme l'etape 1) ---------------------------------------------------------------
crs <- terra::crs(terra::rast(fichiers[1]))
bornes <- .fordead_natif_bornes_sources(fichiers)
pt <- sf::st_transform(sf::st_sfc(sf::st_point(c(lon, lat)), crs = 4326), crs)
xy <- sf::st_coordinates(pt)[1, ]; h <- taille * 10 / 2
boite <- sf::st_as_sfc(sf::st_bbox(c(xmin = xy[[1]] - h, ymin = xy[[2]] - h, xmax = xy[[1]] + h,
                                     ymax = xy[[2]] + h), crs = sf::st_crs(crs)))
geo <- sf::st_transform(sf::st_transform(boite, 4326), sf::st_crs(crs))
grille <- .fordead_natif_grille_zone(bornes, res = 10, geometrie = geo, crs = crs)
cat(sprintf("grille R : origine (%s ; %s), %d x %d px\n", grille$x0, grille$y0, grille$nx, grille$ny))

# --- comparaison par date -------------------------------------------------------------------
fd <- file.path(ref, "fd_686_all")
lire_ref <- function(couche, date) {
  f <- file.path(fd, couche, sprintf("fordead_%s_%s.tif", gsub("-", "", date), couche))
  terra::as.matrix(terra::rast(f), wide = TRUE)
}
res <- list()
invisible(.fordead_natif_lire_pile(dossier, scenes, grille, function(s, bandes) {
  m <- .fordead_natif_masques(bandes)
  nat <- list(INVALID_PIXEL_MASK = m$pixel_invalide, CLOUD_SHADOW_MASK = m$nuage_ombre,
              INVALID_INDEX_MASK = m$indice_invalide, STOP_MASK = m$stop)
  for (n in names(nat)) {
    r <- lire_ref(n, s$date)
    res[[length(res) + 1L]] <<- data.frame(
      date = s$date, couche = n, px = length(r), diff = sum(r != (nat[[n]] * 1L), na.rm = TRUE) + sum(is.na(r)),
      na_diff = NA_integer_, ecart_max = NA_real_)
  }
  r <- lire_ref("CRSWIR", s$date)
  # la couche de fordead est ecrite en float32 : critere = identique apres arrondi float32 du natif
  nf <- .fordead_f32(m$crswir)
  both <- !is.na(r) & !is.na(nf)   # les non-finis (Inf) restent compares
  fin <- both & is.finite(nf)
  res[[length(res) + 1L]] <<- data.frame(
    date = s$date, couche = "CRSWIR", px = length(r), diff = sum(r[both] != nf[both]),
    na_diff = sum(is.na(r) != is.na(m$crswir)),
    ecart_max = if (any(fin)) max(abs(r[fin] - m$crswir[fin])) else 0)
  NULL
}))
tab <- do.call(rbind, res)
utils::write.table(tab, sortie, sep = "\t", quote = FALSE, row.names = FALSE)
for (n in unique(tab$couche)) {
  t <- tab[tab$couche == n, ]
  cat(sprintf("%-20s dates %d  px %.0f  differents %.0f%s\n", n, nrow(t), sum(t$px), sum(t$diff),
              if (n == "CRSWIR") sprintf("  NA differents %.0f  ecart max %.3g", sum(t$na_diff), max(t$ecart_max)) else ""))
}
cat("duree_s:", round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1), "\n")
