# Lecture native des bandes Sentinel-2 pour le moteur FORDEAD natif (spec 075, etape 1).
#
# Reproduit la pile que fordead 2.1.1 lit par `ItemCollection.to_xarray` (simplestac,
# utils.py:153-207) -> `stackstac.stack` : plus proche voisin, `snap_bounds = TRUE`,
# `xy_coords = "center"`, nodata du FICHIER (balise GDAL, pas le nodata=0 du STAC) -> NA puis `valeur * echelle + decalage` en double
# precision. Fonctions internes : rien n'est exporte, `run_fordead_dieback()` n'est pas touche.

# Decalage BOA de fordead (run_fordead.py de la reference) : -1000 des la baseline "04.00",
# comparaison de chaines comme en Python. Baseline absente ou NA -> 0 (non corrige).
# NB : differe de `.s2_boa_offset()` (R/sentinel2.R), qui decide sur l'horodatage de
# traitement >= 20220125 ; les deux regles sont comparees dans specs/075-*/reference.md.
.fordead_natif_decalage_boa <- function(baseline) {
  baseline <- as.character(baseline)
  ifelse(!is.na(baseline) & baseline >= "04.00", -1000, 0)
}

# Grille cible : origine = coin haut-gauche, `res` en unites du CRS, `nx` x `ny` cellules.
.fordead_natif_grille <- function(x0, y0, res, nx, ny, crs = NULL) {
  list(x0 = x0, y0 = y0, res = res, nx = as.integer(nx), ny = as.integer(ny), crs = crs)
}

# Lit une bande sur la grille cible, plus proche voisin, par blocs de lignes.
# Centre de cellule cible -> cellule source `floor((xc - x0_src) / res_src)` : un 20 m est
# donc repete 2 x 2 sur le 10 m (comme stackstac). Hors emprise source -> NA.
# Retourne une matrice numeric (ny x nx), double precision.
.fordead_natif_lire_bande <- function(chemin, grille, decalage = 0, echelle = 1,
                                      nodata = NULL, lignes_par_bloc = 256L) {
  r <- terra::rast(chemin)
  if (!is.null(grille$crs) && !isTRUE(terra::same.crs(r, grille$crs))) {
    cli::cli_abort("CRS de la bande different de la grille cible : reprojection non geree par la lecture native.")
  }
  terra::readStart(r)
  on.exit(terra::readStop(r), add = TRUE)
  e <- terra::ext(r)
  sx0 <- e$xmin; sy0 <- e$ymax
  sres_x <- terra::xres(r); sres_y <- terra::yres(r)
  ncol_s <- terra::ncol(r); nrow_s <- terra::nrow(r)
  xc <- grille$x0 + (seq_len(grille$nx) - 0.5) * grille$res
  col_s <- floor((xc - sx0) / sres_x) + 1L          # 1-based
  out <- matrix(NA_real_, nrow = grille$ny, ncol = grille$nx)
  col_ok <- col_s >= 1L & col_s <= ncol_s
  for (i0 in seq(1L, grille$ny, by = lignes_par_bloc)) {
    i1 <- min(i0 + lignes_par_bloc - 1L, grille$ny)
    yc <- grille$y0 - (i0:i1 - 0.5) * grille$res
    row_s <- floor((sy0 - yc) / sres_y) + 1L
    row_ok <- row_s >= 1L & row_s <= nrow_s
    if (!any(row_ok) || !any(col_ok)) next
    rmin <- min(row_s[row_ok]); rmax <- max(row_s[row_ok])
    cmin <- min(col_s[col_ok]); cmax <- max(col_s[col_ok])
    v <- terra::readValues(r, row = rmin, nrows = rmax - rmin + 1L,
                           col = cmin, ncols = cmax - cmin + 1L, mat = FALSE)
    v <- matrix(v, nrow = rmax - rmin + 1L, byrow = TRUE)
    bloc <- matrix(NA_real_, nrow = length(row_s), ncol = grille$nx)
    ri <- which(row_ok); ci <- which(col_ok)
    bloc[ri, ci] <- v[row_s[ri] - rmin + 1L, col_s[ci] - cmin + 1L, drop = FALSE]
    out[i0:i1, ] <- bloc
  }
  if (!is.null(nodata)) out[!is.na(out) & out == nodata] <- NA_real_
  out * echelle + decalage
}

# Lit les bandes d'UNE date (un dossier de scene contenant <bande>.tif) sur la grille :
# liste nommee de matrices. Une date a la fois : l'appelant libere avant la suivante.
.fordead_natif_lire_date <- function(dossier_scene, grille, baseline = NA,
                                     bandes = c("B02", "B04", "B05", "B8A", "B11", "B12"),
                                     decalage = .fordead_natif_decalage_boa(baseline)) {
  stats::setNames(lapply(bandes, function(b) {
    .fordead_natif_lire_bande(file.path(dossier_scene, paste0(b, ".tif")), grille,
                              decalage = decalage)
  }), bandes)
}

# Parcourt les scenes une a une : `f(scene, bandes_list)` est appele pour chaque date,
# dans l'ordre chronologique ; retourne la liste des resultats de `f`.
# `scenes` : data.frame (id, date, baseline) ; `dossier` : parent des dossiers de scene.
.fordead_natif_lire_pile <- function(dossier, scenes, grille, f, ...) {
  scenes <- scenes[order(scenes$date), , drop = FALSE]
  lapply(seq_len(nrow(scenes)), function(i) {
    s <- scenes[i, , drop = FALSE]
    f(s, .fordead_natif_lire_date(file.path(dossier, s$id), grille, s$baseline, ...))
  })
}
