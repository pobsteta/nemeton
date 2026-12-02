# Moteur natif RECONFORT, etape 1 (spec 074, sections 4 et 8) : masque par date
# a la regle d'IOTA2. Comportement decrit par la spec (lecture de
# `iota2/sensors/sentinel2.py`), sans copie de code : somme brute
# CLM_R1 + SAT_R1 + EDG_R1, toute valeur non nulle masque, puis plus proche
# voisin sur la grille de reference.
# Valeurs du masque rendu : meme convention que les `*_BINARY_MASK.tif` d'IOTA2
# (relue sur la zone 76 : 1 = pixel masque, 0 = pixel utilisable).

.RECONFORT_NATIF_MASQUES_R1 <- c("CLM_R1", "SAT_R1", "EDG_R1")

# Chemins des trois masques R1 d'une scene MAJA L2A (dossier de la scene).
.reconfort_natif_masques_scene <- function(scene_dir) {
  vapply(.RECONFORT_NATIF_MASQUES_R1, function(m) {
    f <- list.files(scene_dir, pattern = paste0("_", m, "\\.tif$"),
                    recursive = TRUE, full.names = TRUE)
    if (length(f) != 1L) {
      cli::cli_abort(
        "Expected exactly one {.val {m}} mask in {.path {scene_dir}}, found {length(f)}.")
    }
    f
  }, character(1))
}

# Grille de reference : `grille` (SpatRaster ou chemin, par ex.
# `Sentinel2_<tuile>_reference.tif`, ou B2 de la premiere date comme IOTA2).
# ATTENTION : a defaut, c'est la grille du CLM_R1 de la scene, PAS la B2 de la
# premiere date ; elle ne lui est egale que pour une tuile deja en 2154 a 10 m.
.reconfort_natif_grille <- function(grille, fichier_defaut) {
  if (is.null(grille)) grille <- fichier_defaut
  if (is.character(grille)) grille <- terra::rast(grille)
  terra::rast(grille[[1L]])
}

#' Per-date cloud/saturation/edge mask of the native RECONFORT engine
#'
#' Internal. Reproduces the IOTA2 rule described in spec 074 section 4: the raw
#' sum `CLM_R1 + SAT_R1 + EDG_R1` of a MAJA L2A scene is computed, any non-zero
#' value masks the pixel, and each mask is brought to the reference grid with
#' nearest-neighbour resampling. Rows are read by windows, never the whole
#' tile at once. A mask in another CRS is reprojected to the grid (nearest
#' neighbour). Cells of the grid outside the extent of a mask get 0 (usable):
#' IOTA2 calls OTB `Superimpose` with `interpolator = nn` and no `fv`, whose
#' default fill value is 0 (`iota2/sensors/sentinel2.py`, binary-mask step;
#' `share/otb/description/Superimpose.txt`, parameter `fv`).
#'
#' @param scene_dir Directory of a THEIA/MAJA L2A scene (searched recursively
#'   for `*_CLM_R1.tif`, `*_SAT_R1.tif`, `*_EDG_R1.tif`).
#' @param grille Reference grid: a `SpatRaster`, a file path, or `NULL` to use
#'   the grid of the scene's `CLM_R1`. This default is NOT the B2 of the first
#'   date (IOTA2 reference): pass the real grid whenever the scene is not
#'   already EPSG:2154 at 10 m.
#' @param fichier Output GeoTIFF path, or `NULL` for a temporary file.
#' @param lignes Number of grid rows read per window.
#' @return A single-layer `SpatRaster` on the reference grid: 1 = masked,
#'   0 = usable (same convention as IOTA2 `*_BINARY_MASK.tif`).
#' @keywords internal
#' @noRd
.reconfort_natif_masque_scene <- function(scene_dir, grille = NULL,
                                          fichier = NULL, lignes = 256L) {
  chemins <- .reconfort_natif_masques_scene(scene_dir)
  gab <- .reconfort_natif_grille(grille, chemins[["CLM_R1"]])
  srcs <- lapply(chemins, terra::rast)
  nr <- terra::nrow(gab)
  nc <- terra::ncol(gab)
  ry <- terra::res(gab)[2L]
  ex <- as.vector(terra::ext(gab))  # xmin xmax ymin ymax

  out <- terra::rast(gab)
  names(out) <- "masque"
  if (is.null(fichier)) fichier <- tempfile(fileext = ".tif")
  terra::writeStart(out, fichier, overwrite = TRUE, datatype = "INT1U",
                    gdal = c("COMPRESS=DEFLATE"))
  ouvert <- TRUE
  on.exit(if (ouvert) try(terra::writeStop(out), silent = TRUE), add = TRUE)

  for (r0 in seq.int(1L, nr, by = as.integer(lignes))) {
    n <- min(as.integer(lignes), nr - r0 + 1L)
    ymax_b <- ex[4L] - (r0 - 1L) * ry
    bloc <- terra::rast(xmin = ex[1L], xmax = ex[2L], ymin = ymax_b - n * ry,
                        ymax = ymax_b, nrows = n, ncols = nc,
                        crs = terra::crs(gab))
    somme <- numeric(n * nc)
    for (s in srcs) somme <- somme + .reconfort_natif_lire_nn(s, bloc)
    terra::writeValues(out, as.integer(somme != 0), r0, n)
  }
  terra::writeStop(out)
  ouvert <- FALSE
  terra::rast(fichier)
}

# Valeurs brutes d'un masque sur une fenetre `bloc`, plus proche voisin.
# Comme Superimpose d'IOTA2 (`interpolator = nn`, `fv` non donne donc 0 par
# defaut) : un CRS different est reprojete sur la grille, et toute cellule hors
# emprise du masque (ou NA) vaut 0.
.reconfort_natif_lire_nn <- function(src, bloc) {
  v <- if (terra::same.crs(src, bloc)) {
    fen <- tryCatch(terra::crop(src, terra::ext(bloc), snap = "out"),
                    error = function(e) NULL)
    if (is.null(fen)) NULL else terra::resample(fen, bloc, method = "near")
  } else {
    terra::project(src, bloc, method = "near")
  }
  if (is.null(v)) return(numeric(terra::ncell(bloc)))
  w <- terra::values(v, mat = FALSE)
  w[is.na(w)] <- 0
  w
}
