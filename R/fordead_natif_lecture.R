# Lecture native des bandes Sentinel-2 pour le moteur FORDEAD natif (spec 075, etape 1).
#
# Reproduit la pile que fordead 2.1.1 lit par `ItemCollection.to_xarray` (simplestac,
# utils.py:153-207) -> `stackstac.stack` : plus proche voisin, `snap_bounds = TRUE`,
# `xy_coords = "center"`, nodata du FICHIER (balise GDAL, pas le nodata=0 du STAC) -> NA puis `valeur * echelle + decalage` en double
# precision. Fonctions internes : rien n'est exporte, `run_fordead_dieback()` n'est pas touche.

# Decalage BOA de fordead (run_fordead.py de la reference) : -1000 des la baseline "04.00",
# comparaison numerique, independante de la locale (les baselines sont "NN.NN" : meme resultat que la
# comparaison de chaines de Python). Baseline absente, NA ou illisible -> 0 (non corrige).
# NB : differe de `.s2_boa_offset()` (R/sentinel2.R), qui decide sur l'horodatage de
# traitement >= 20220125 ; les deux regles sont comparees dans specs/075-*/reference.md.
.fordead_natif_decalage_boa <- function(baseline) {
  b <- suppressWarnings(as.numeric(as.character(baseline)))
  ifelse(!is.na(b) & b >= 4, -1000, 0)
}

# Grille cible : origine = coin haut-gauche, `res` en unites du CRS, `nx` x `ny` cellules.
# `masque` : matrice logique (ny x nx) des cellules gardees (centre dans la geometrie, `rio.clip`),
# ou NULL (tout garder) ; les cellules hors masque sont mises a NA par la lecture.
.fordead_natif_grille <- function(x0, y0, res, nx, ny, crs = NULL, masque = NULL) {
  list(x0 = x0, y0 = y0, res = res, nx = as.integer(nx), ny = as.integer(ny), crs = crs,
       masque = masque)
}

# Bornes (xmin, ymin, xmax, ymax) de l'union des emprises des fichiers : emprise de sortie de
# stackstac quand `bounds` n'est pas donne (stackstac/prepare.py:335-353).
# `crs` (optionnel) : CRS de sortie ; l'emprise d'un fichier d'un autre CRS est reprojetee par ses quatre
# coins (`geom_utils.reproject_bounds`, stackstac/geom_utils.py:42-53) puis unie aux autres.
.fordead_natif_bornes_sources <- function(chemins, crs = NULL) {
  e <- lapply(chemins, function(f) {
    r <- terra::rast(f)
    b <- as.vector(terra::ext(r))
    if (!is.null(crs) && !isTRUE(terra::same.crs(r, crs))) {
      p <- cbind(c(b[["xmin"]], b[["xmin"]], b[["xmax"]], b[["xmax"]]),
                 c(b[["ymax"]], b[["ymin"]], b[["ymin"]], b[["ymax"]]))
      q <- terra::project(p, from = terra::crs(r), to = crs)
      b <- c(xmin = min(q[, 1]), xmax = max(q[, 1]), ymin = min(q[, 2]), ymax = max(q[, 2]))
    }
    b
  })
  c(xmin = min(vapply(e, `[[`, 0, "xmin")), ymin = min(vapply(e, `[[`, 0, "ymin")),
    xmax = max(vapply(e, `[[`, 0, "xmax")), ymax = max(vapply(e, `[[`, 0, "ymax")))
}

# Grille d'arrivee de la zone, calculee comme fordead (spec 075 etape 1) :
#  1. `snapped_bounds` (stackstac/geom_utils.py:71-80) : emprise des sources arrondie vers l'exterieur
#     au multiple de `res` (floor/ceil des bornes / res) ;
#  2. `rio.clip_box(bbox)` (rioxarray `clip_box` puis `isel_window`) : fenetre en pixels
#     [floor(debut), ceil(fin)), bornee a la grille ;
#  3. `rio.clip(geometry)` (rioxarray/_spatial_utils.py:468-499) : masque des cellules dont le centre
#     est dans la geometrie (`all_touched = FALSE`), puis fenetre englobante des cellules retenues.
# `bornes` : c(xmin, ymin, xmax, ymax) des sources ; `bbox` : idem, defaut = emprise de la geometrie
# (`FordeadProcess.geometry`, workflow.py:221-231) ; `geometrie` : sf/sfc dans le CRS de la grille,
# ou NULL (pas de masque). Retourne une grille de `.fordead_natif_grille()` ; avec une geometrie, son
# `masque` (cellules dont le centre est dans la geometrie) est celui de `rio.clip` : les autres cellules
# valent NA a la lecture, comme dans fordead.
.fordead_natif_grille_zone <- function(bornes, res, bbox = NULL, geometrie = NULL, crs = NULL) {
  if (!is.null(geometrie) && is.null(bbox)) bbox <- unname(as.vector(sf::st_bbox(geometrie)))
  gx0 <- floor(bornes[["xmin"]] / res) * res
  gx1 <- ceiling(bornes[["xmax"]] / res) * res
  gy0 <- floor(bornes[["ymin"]] / res) * res
  gy1 <- ceiling(bornes[["ymax"]] / res) * res
  nx <- as.integer(round((gx1 - gx0) / res)); ny <- as.integer(round((gy1 - gy0) / res))
  col0 <- 0L; col1 <- nx; row0 <- 0L; row1 <- ny
  if (!is.null(bbox)) {
    col0 <- max(0L, as.integer(floor((bbox[[1]] - gx0) / res)))
    col1 <- min(nx, max(0L, as.integer(ceiling((bbox[[3]] - gx0) / res))))
    row0 <- max(0L, as.integer(floor((gy1 - bbox[[4]]) / res)))
    row1 <- min(ny, max(0L, as.integer(ceiling((gy1 - bbox[[2]]) / res))))
  }
  if (col1 <= col0 || row1 <= row0) cli::cli_abort("Aucune donnee dans l'emprise demandee.")
  x0 <- gx0 + col0 * res; y0 <- gy1 - row0 * res
  gnx <- col1 - col0; gny <- row1 - row0
  masque <- NULL
  if (!is.null(geometrie)) {
    r <- terra::rast(nrows = gny, ncols = gnx, xmin = x0, xmax = x0 + gnx * res,
                     ymin = y0 - gny * res, ymax = y0, crs = if (is.null(crs)) "" else crs)
    m <- terra::rasterize(terra::vect(sf::st_geometry(geometrie)), r, field = 1, touches = FALSE,
                          background = 0)
    m <- terra::as.matrix(m, wide = TRUE) > 0
    if (!any(m)) cli::cli_abort("Aucune donnee dans la geometrie.")
    ri <- range(which(rowSums(m) > 0)); ci <- range(which(colSums(m) > 0))
    x0 <- x0 + (ci[1] - 1L) * res; y0 <- y0 - (ri[1] - 1L) * res
    gnx <- ci[2] - ci[1] + 1L; gny <- ri[2] - ri[1] + 1L
    masque <- m[ri[1]:ri[2], ci[1]:ci[2], drop = FALSE]
  }
  .fordead_natif_grille(x0, y0, res, gnx, gny, crs = crs, masque = masque)
}

# Lit une bande sur la grille cible, plus proche voisin, par blocs de lignes.
# Centre de cellule cible -> cellule source `floor((xc - x0_src) / res_src)` : un 20 m est
# donc repete 2 x 2 sur le 10 m (comme stackstac). Hors emprise source -> NA.
# Retourne une matrice numeric (ny x nx), double precision.
.fordead_natif_lire_bande <- function(chemin, grille, decalage = 0, echelle = 1,
                                      nodata = NULL, lignes_par_bloc = 256L) {
  r <- terra::rast(chemin)
  # Bande dans un autre CRS que la grille (zone a cheval sur deux fuseaux UTM) : reprojection au plus
  # proche voisin sur la grille cible, comme stackstac (WarpedVRT, resampling nearest, centres de
  # cellules de la grille cible). Voir `.fordead_natif_lire_bande_reprojetee()`.
  if (!is.null(grille$crs) && !isTRUE(terra::same.crs(r, grille$crs))) {
    out <- .fordead_natif_lire_bande_reprojetee(r, grille, lignes_par_bloc)
    if (!is.null(nodata)) out[!is.na(out) & out == nodata] <- NA_real_
    if (!is.null(grille$masque)) out[!grille$masque] <- NA_real_
    return(out * echelle + decalage)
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
  # masque de la geometrie (rio.clip) : cellules dont le centre sort du polygone -> NA
  if (!is.null(grille$masque)) out[!grille$masque] <- NA_real_
  out * echelle + decalage
}

# Lecture d'une bande d'un autre CRS : par blocs de lignes, la grille du bloc est reprojetee depuis la
# source (GDAL warp, plus proche voisin, nodata du fichier -> NA). Retourne la matrice (ny x nx).
.fordead_natif_lire_bande_reprojetee <- function(r, grille, lignes_par_bloc = 256L) {
  out <- matrix(NA_real_, nrow = grille$ny, ncol = grille$nx)
  for (i0 in seq(1L, grille$ny, by = lignes_par_bloc)) {
    nr <- min(lignes_par_bloc, grille$ny - i0 + 1L)
    y1 <- grille$y0 - (i0 - 1L) * grille$res
    cible <- terra::rast(nrows = nr, ncols = grille$nx, xmin = grille$x0,
                         xmax = grille$x0 + grille$nx * grille$res, ymin = y1 - nr * grille$res,
                         ymax = y1, crs = grille$crs)
    # emprise du bloc dans le CRS source : on ne lit que la fenetre utile
    p <- terra::project(terra::as.polygons(cible, extent = TRUE), terra::crs(r))
    e <- terra::ext(p)
    marge <- 2 * max(terra::xres(r), terra::yres(r))
    fen <- terra::intersect(terra::ext(e$xmin - marge, e$xmax + marge, e$ymin - marge, e$ymax + marge),
                            terra::ext(r))
    if (is.null(fen)) next
    v <- terra::project(terra::crop(r, fen), cible, method = "near")
    out[i0:(i0 + nr - 1L), ] <- terra::as.matrix(v, wide = TRUE)
  }
  out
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
