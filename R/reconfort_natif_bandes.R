# Moteur natif RECONFORT, etape 2 (spec 074, sections 4 et 8) : bandes FRE
# reechantillonnees sur la grille de reference en bicubique. Comportement decrit
# par la spec (OTB `Superimpose` sans interpolateur explicite, donc `bco`,
# rayon 2), sans copie de code : on s'appuie sur le bicubique de GDAL via terra.

.RECONFORT_NATIF_BANDES <- c("B4", "B5", "B6", "B8A", "B11", "B12")

# Chemin d'une bande FRE d'une scene MAJA L2A (dossier de la scene).
.reconfort_natif_fichier_bande <- function(scene_dir, bande) {
  f <- list.files(scene_dir, pattern = paste0("_FRE_", bande, "\\.tif$"),
                  recursive = TRUE, full.names = TRUE)
  if (length(f) != 1L) {
    cli::cli_abort(
      "Expected exactly one {.val {bande}} FRE band in {.path {scene_dir}}, found {length(f)}.")
  }
  f
}

# Valeurs d'une bande sur une fenetre `bloc`, bicubique. Meme CRS : on lit une
# fenetre elargie de 3 pixels source (le noyau a un rayon de 2) puis on
# reechantillonne ; CRS different : reprojection directe. Hors emprise : NA.
.reconfort_natif_lire_cubique <- function(src, bloc) {
  v <- if (terra::same.crs(src, bloc)) {
    marge <- 3 * max(terra::res(src))
    e <- terra::ext(bloc)
    e <- terra::ext(e[1L] - marge, e[2L] + marge, e[3L] - marge, e[4L] + marge)
    fen <- tryCatch(terra::crop(src, e, snap = "out"), error = function(x) NULL)
    if (is.null(fen)) NULL else terra::resample(fen, bloc, method = "cubic")
  } else {
    terra::project(src, bloc, method = "cubic")
  }
  if (is.null(v)) return(rep(NA_real_, terra::ncell(bloc)))
  terra::values(v, mat = FALSE)
}

#' Resampled FRE bands of the native RECONFORT engine
#'
#' Internal. Brings the FRE bands of a MAJA L2A scene (default B4, B5, B6, B8A,
#' B11, B12) to the reference grid with bicubic resampling
#' (`terra`, GDAL `cubic`), the interpolator IOTA2 gets from OTB `Superimpose`
#' when none is given (spec 074 section 4). Rows are read by windows, never the
#' whole tile at once. Reflectances are truncated toward zero (as OTB does when it converts to int16) and written as int16 (the
#' MAJA scale, 1/10000). Cells outside the extent of a band are `NA`. A band in
#' another CRS is reprojected to the grid.
#'
#' @param scene_dir Directory of a THEIA/MAJA L2A scene.
#' @param grille Reference grid (`SpatRaster` or path), or `NULL` to use the
#'   grid of the scene's B2 band (IOTA2 reference when it is the first date).
#' @param bandes Band names, without the `FRE_` prefix.
#' @param masque Optional mask on the same grid (see
#'   `.reconfort_natif_masque_scene()`); masked cells become `NA`.
#' @param fichier Output GeoTIFF path, or `NULL` for a temporary file.
#' @param lignes Number of grid rows read per window.
#' @return A multi-layer int16 `SpatRaster` on the reference grid, one layer
#'   per band.
#' @keywords internal
#' @noRd
.reconfort_natif_bandes_scene <- function(scene_dir, grille = NULL,
                                          bandes = .RECONFORT_NATIF_BANDES,
                                          masque = NULL, fichier = NULL,
                                          lignes = 256L) {
  fich <- vapply(bandes, .reconfort_natif_fichier_bande, character(1),
                 scene_dir = scene_dir)
  gab <- .reconfort_natif_grille(
    grille, .reconfort_natif_fichier_bande(scene_dir, "B2"))
  srcs <- lapply(fich, terra::rast)
  nr <- terra::nrow(gab)
  nc <- terra::ncol(gab)
  ry <- terra::res(gab)[2L]
  ex <- as.vector(terra::ext(gab))
  if (!is.null(masque) && !terra::compareGeom(gab, masque[[1L]],
                                              stopOnError = FALSE)) {
    cli::cli_abort("{.arg masque} must be on the reference grid.")
  }

  out <- terra::rast(gab, nlyrs = length(bandes))
  names(out) <- bandes
  if (is.null(fichier)) fichier <- tempfile(fileext = ".tif")
  terra::writeStart(out, fichier, overwrite = TRUE, datatype = "INT2S",
                    gdal = c("COMPRESS=DEFLATE"))
  ouvert <- TRUE
  on.exit(if (ouvert) try(terra::writeStop(out), silent = TRUE), add = TRUE)

  for (r0 in seq.int(1L, nr, by = as.integer(lignes))) {
    n <- min(as.integer(lignes), nr - r0 + 1L)
    ymax_b <- ex[4L] - (r0 - 1L) * ry
    bloc <- terra::rast(xmin = ex[1L], xmax = ex[2L], ymin = ymax_b - n * ry,
                        ymax = ymax_b, nrows = n, ncols = nc,
                        crs = terra::crs(gab))
    m <- if (is.null(masque)) NULL else {
      w <- terra::values(masque[[1L]], mat = FALSE, row = r0, nrows = n)
      !is.na(w) & w != 0
    }
    vals <- vapply(srcs, function(s) {
      z <- trunc(.reconfort_natif_lire_cubique(s, bloc))
      z <- pmin(pmax(z, -32767), 32767)  # reste dans int16, -32768 = NA
      if (!is.null(m)) z[m] <- NA
      z
    }, numeric(n * nc))
    terra::writeValues(out, vals, r0, n)
  }
  terra::writeStop(out)
  ouvert <- FALSE
  terra::rast(fichier)
}
