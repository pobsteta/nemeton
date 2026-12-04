# Moteur natif RECONFORT : assemblage des cartes de plusieurs tuiles MGRS (spec 074 5).

# Noms des cinq sorties de la carte (voie IOTA2).
.RECONFORT_NATIF_SORTIES <- c("classif", "classif_masked", "probability",
                              "probability_masked", "continuous_score")

#' Assemble per-tile native maps into the zone map
#'
#' Internal. Reproduces the way IOTA2 mosaics the tiles of a zone (behaviour read in
#' `iota2/validation/classification_shaping.py` and `iota2/common/file_utils.py`,
#' `assemble_tile_merge()`, read-only, nothing copied): one `gdalwarp` per output file,
#' `-srcnodata 0`, `-tr` the output resolution (10 m), no `-t_srs` (output CRS = that of
#' the first input), no `-te` (extent = union of the inputs, origin at its top-left
#' corner), nearest-neighbour resampling and the same data type.
#'
#' Rules reproduced:
#' * the later tile wins where it is valid, **whole pixel**: with the `gdalwarp` 3.9 of
#'   the IOTA2 environment a pixel of a later tile replaces the whole pixel (all bands)
#'   as soon as one of its bands is non-zero; a pixel is empty only if all its bands are 0;
#' * tiles of another projection are reprojected onto the first tile's CRS (spec 5.1
#'   point 7), the extent union being computed in that CRS;
#' * order: IOTA2 follows the file-system order of the tile directories, which is not
#'   specified. The native engine does not depend on the caller: when `rasters` is
#'   named (tile names) the tiles are sorted by name (`sort()`), so the result is the
#'   same whatever the order of the call.
#' @param rasters List of per-tile result lists (`.reconfort_carte_natif()`), named by
#'   tile name.
#' @param final_dir Output directory.
#' @param resolution Output resolution in metres (IOTA2 `spatial_resolution`).
#' @return The list of output rasters, as `.reconfort_carte_natif()`.
#' @keywords internal
#' @noRd
.reconfort_natif_assembler <- function(rasters, final_dir, resolution = 10) {
  dir.create(final_dir, recursive = TRUE, showWarnings = FALSE)
  if (!is.null(names(rasters)) && all(nzchar(names(rasters)))) {
    rasters <- rasters[order(names(rasters), method = "radix")]
  }
  types <- c(classif = "INT1U", classif_masked = "INT1U", probability = "INT2S",
             probability_masked = "INT2S", continuous_score = "INT2S")
  remplace <- c(classif = 1, classif_masked = 1, probability = -1,
                probability_masked = -1, continuous_score = -1)
  premier <- terra::rast(rasters[[1L]]$classif)
  crs_ref <- terra::crs(premier)
  # Emprise de chaque tuile dans la projection de la premiere.
  ex <- lapply(rasters, function(r) {
    x <- terra::rast(r$classif)
    e <- terra::as.polygons(terra::ext(x), crs = terra::crs(x))
    if (!terra::same.crs(x, premier)) e <- terra::project(e, crs_ref)
    as.vector(terra::ext(e))
  })
  xmin <- min(vapply(ex, function(e) e[[1L]], 0)); xmax <- max(vapply(ex, function(e) e[[2L]], 0))
  ymin <- min(vapply(ex, function(e) e[[3L]], 0)); ymax <- max(vapply(ex, function(e) e[[4L]], 0))
  nc <- round((xmax - xmin) / resolution)
  nr <- round((ymax - ymin) / resolution)
  modele <- terra::rast(xmin = xmin, xmax = xmin + nc * resolution,
                        ymin = ymax - nr * resolution, ymax = ymax,
                        nrows = nr, ncols = nc, crs = crs_ref)
  sortie <- list(final_dir = final_dir)
  for (k in .RECONFORT_NATIF_SORTIES) {
    acc <- NULL
    for (r in rasters) {
      v <- terra::project(terra::rast(r[[k]]), modele, method = "near")
      # Pixel entier : valide des qu'une bande est non nulle (NoData 0 lu NA) ; les
      # zeros d'un pixel valide sont gardes, un pixel invalide laisse l'acquis.
      valide <- terra::app(!is.na(v), "max")
      v0 <- terra::mask(terra::subst(v, NA, 0), valide, maskvalues = 0)
      # gdalwarp ne laisse pas un zero (= NoData de sortie) dans un pixel valide : il le
      # remplace par la valeur voisine de NoData (1 en non signe, -1 en signe).
      v0 <- terra::subst(v0, 0, remplace[[k]])
      acc <- if (is.null(acc)) v0 else terra::cover(v0, acc)
    }
    dest <- file.path(final_dir, basename(rasters[[1L]][[k]]))
    terra::writeRaster(acc, dest, overwrite = TRUE, datatype = types[[k]],
                       NAflag = 0, gdal = c("COMPRESS=LZW"))
    sortie[[k]] <- normalizePath(dest)
  }
  sortie
}

#' Apply the OSO mask to the raw native maps
#'
#' Internal. Same rule as the IOTA2 step `mask_and_compress_rasters.py` (phase 7,
#' "IOTA2 x2 + mask + score"): `data_map[:, mask == 0] = 0`, the mask being read on the
#' grid of the map (nearest neighbour). The continuous score is derived from the
#' probabilities, so it is zero wherever they are. The IOTA2 route does this in Python
#' (conda); the native route, which has no conda, applies the equivalent step in R after
#' assembly. `classif` and `probability` stay raw (whole classified image, as IOTA2).
#' @param rasters Output list (`.reconfort_carte_natif()` / assembler).
#' @param masque_path OSO mask raster (non-zero = keep).
#' @return `rasters`, with the three masked files rewritten in place.
#' @keywords internal
#' @noRd
.reconfort_natif_appliquer_masque <- function(rasters, masque_path) {
  types <- c(classif_masked = "INT1U", probability_masked = "INT2S",
             continuous_score = "INT2S")
  for (k in names(types)) {
    x <- terra::rast(rasters[[k]])
    m <- terra::project(terra::rast(masque_path), x, method = "near")
    # Hors de l'emprise du masque : 0 (lecture boundless d'IOTA2).
    m <- terra::subst(m, NA, 0)
    tmp <- paste0(tools::file_path_sans_ext(rasters[[k]]), "_tmp.tif")
    # NoData 0 lu NA : mask() met NA hors masque, ecrit 0 par NAflag.
    terra::writeRaster(terra::mask(x, m, maskvalues = 0), tmp, overwrite = TRUE,
                       datatype = types[[k]], NAflag = 0, gdal = c("COMPRESS=LZW"))
    rm(x, m)
    file.rename(tmp, rasters[[k]])
  }
  rasters
}
