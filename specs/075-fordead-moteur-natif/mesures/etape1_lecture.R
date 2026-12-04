# Spec 075, etape 1 : ecart, par date et par bande, entre la lecture native et la pile de fordead.
# La GRILLE est calculee en R (snapped_bounds + clip_box + clip, .fordead_natif_grille_zone()) a partir des
# bandes sources et de la zone (lon, lat, taille) ; pile.json (sortie Python) ne sert qu'a la VERIFIER.
# Prealable : etape1_pile_fordead.py a ecrit la pile dans /tmp/m151_pile (hors reference).
# usage (depuis la racine du depot) :
#   Rscript specs/075-fordead-moteur-natif/mesures/etape1_lecture.R [REFERENCE] [PILE] [SORTIE.tsv] [LON] [LAT] [TAILLE_PX]
# Zone de la reference : lon 6.08, lat 46.55, 686 px (fd_686_all.time : run_fordead.py ... 6.08 46.55 686).
args <- commandArgs(TRUE)
arg <- function(i, def) if (length(args) >= i) args[i] else def
ref    <- arg(1, path.expand("~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser"))
pile   <- arg(2, "/tmp/m151_pile")
sortie <- arg(3, "specs/075-fordead-moteur-natif/mesures/etape1_lecture.tsv")
lon <- as.numeric(arg(4, "6.08")); lat <- as.numeric(arg(5, "46.55")); taille <- as.numeric(arg(6, "686"))
suppressMessages(pkgload::load_all(".", quiet = TRUE))
t0 <- Sys.time()
dossier <- file.path(ref, "data_31TGM_1372")
scenes <- jsonlite::read_json(file.path(dossier, "scenes.json"), simplifyVector = TRUE)
scenes <- scenes[scenes$date >= "2017-01-01" & scenes$date <= "2019-12-31", ]
bandes_noms <- c("B02", "B04", "B05", "B8A", "B11", "B12")
fichiers <- as.vector(outer(file.path(dossier, scenes$id), paste0(bandes_noms, ".tif"), file.path))

# --- grille calculee en R -------------------------------------------------------------------
crs <- terra::crs(terra::rast(fichiers[1]))
bornes <- .fordead_natif_bornes_sources(fichiers)
pt <- sf::st_transform(sf::st_sfc(sf::st_point(c(lon, lat)), crs = 4326), crs)
xy <- sf::st_coordinates(pt)[1, ]; h <- taille * 10 / 2
boite <- sf::st_as_sfc(sf::st_bbox(c(xmin = xy[[1]] - h, ymin = xy[[2]] - h, xmax = xy[[1]] + h,
                                     ymax = xy[[2]] + h), crs = sf::st_crs(crs)))
geo <- sf::st_transform(sf::st_transform(boite, 4326), sf::st_crs(crs))  # aller-retour 4326 comme run_fordead.py
grille <- .fordead_natif_grille_zone(bornes, res = 10, geometrie = geo, crs = crs)
cat(sprintf("grille R : origine (%s ; %s), %d x %d px\n", grille$x0, grille$y0, grille$nx, grille$ny))

# --- verification contre la sortie Python et contre la reference ----------------------------
meta <- jsonlite::read_json(file.path(pile, "pile.json"), simplifyVector = TRUE)
stopifnot(identical(c(grille$x0, grille$y0), as.numeric(meta$origin)),
          identical(c(grille$ny, grille$nx), as.integer(meta$n[3:4])))
crswir <- list.files(file.path(ref, "fd_686_all", "CRSWIR"), full.names = TRUE)[1]
e <- terra::ext(terra::rast(crswir))
stopifnot(identical(c(grille$x0, grille$y0), unname(c(e$xmin, e$ymax))))
cat("grille R == pile Python == fd_686_all/CRSWIR\n")

# --- ecart par date et par bande ------------------------------------------------------------
sc <- meta$scenes
res <- list()
invisible(.fordead_natif_lire_pile(dossier, sc, grille, function(s, bandes) {
  for (b in names(bandes)) {
    py <- terra::as.matrix(terra::rast(file.path(pile, paste0(s$date, "_", b, ".tif"))), wide = TRUE)
    nat <- bandes[[b]]
    both <- !is.na(py) & !is.na(nat)
    res[[length(res) + 1L]] <<- data.frame(
      date = s$date, bande = b, decalage = .fordead_natif_decalage_boa(s$baseline),
      px = length(py), na_py = sum(is.na(py)), na_diff = sum(is.na(py) != is.na(nat)),
      valeurs_diff = sum(py[both] != nat[both]),
      ecart_max = if (any(both)) max(abs(py[both] - nat[both])) else 0)
  }
  NULL
}))
tab <- do.call(rbind, res)
utils::write.table(tab, sortie, sep = "\t", quote = FALSE, row.names = FALSE)
cat("dates:", length(unique(tab$date)), " bandes x dates:", nrow(tab), "\n")
cat("pixels compares:", sum(tab$px), " NA differents:", sum(tab$na_diff),
    " valeurs differentes:", sum(tab$valeurs_diff), " ecart max:", max(tab$ecart_max), "\n")
cat("duree_s:", round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1), "\n")
