# Moteur natif RECONFORT : assemblage des cartes de plusieurs tuiles MGRS (spec 074 5).

# Noms des cinq sorties de la carte (voie IOTA2).
.RECONFORT_NATIF_SORTIES <- c("classif", "classif_masked", "probability",
                              "probability_masked", "continuous_score")

#' Assemble per-tile native maps into the zone map
#'
#' Internal. Reproduces the way IOTA2 mosaics the tiles of a zone (behaviour read in
#' `iota2/validation/classification_shaping.py` and `iota2/common/file_utils.py`,
#' `assemble_tile_merge()`, read-only, nothing copied): one `gdalwarp` per output file,
#' with the tile rasters in tile-name order, `-srcnodata 0` (a 0 never overwrites),
#' `-tr` the output resolution (10 m), no `-t_srs` (output CRS = that of the first
#' input), no `-te` (extent = union of the inputs, origin at its top-left corner),
#' nearest-neighbour resampling and the same data type. So on the overlap **the last
#' tile (in name order) wins where its value is not 0**; a 0 (NoData) of a later tile
#' leaves the earlier value, band by band for the probability map. Output files keep
#' the names, types and `NoData = 0` of a single-tile map.
#' @param rasters List (tile-name order) of per-tile result lists
#'   (`.reconfort_carte_natif()`).
#' @param final_dir Output directory.
#' @param resolution Output resolution in metres (IOTA2 `spatial_resolution`).
#' @return The list of output rasters, as `.reconfort_carte_natif()`.
#' @keywords internal
#' @noRd
.reconfort_natif_assembler <- function(rasters, final_dir, resolution = 10) {
  dir.create(final_dir, recursive = TRUE, showWarnings = FALSE)
  types <- c(classif = "INT1U", classif_masked = "INT1U", probability = "INT2S",
             probability_masked = "INT2S", continuous_score = "INT2S")
  premier <- terra::rast(rasters[[1L]]$classif)
  ex <- lapply(rasters, function(r) as.vector(terra::ext(terra::rast(r$classif))))
  for (r in rasters) {
    if (!terra::same.crs(terra::rast(r$classif), premier)) {
      cli::cli_abort("Native tiles must share one CRS to be mosaicked.")
    }
  }
  xmin <- min(vapply(ex, function(e) e[[1L]], 0)); xmax <- max(vapply(ex, function(e) e[[2L]], 0))
  ymin <- min(vapply(ex, function(e) e[[3L]], 0)); ymax <- max(vapply(ex, function(e) e[[4L]], 0))
  nc <- round((xmax - xmin) / resolution)
  nr <- round((ymax - ymin) / resolution)
  modele <- terra::rast(xmin = xmin, xmax = xmin + nc * resolution,
                        ymin = ymax - nr * resolution, ymax = ymax,
                        nrows = nr, ncols = nc, crs = terra::crs(premier))
  sortie <- list(final_dir = final_dir)
  for (k in .RECONFORT_NATIF_SORTIES) {
    couches <- lapply(rasters, function(r) {
      terra::project(terra::rast(r[[k]]), modele, method = "near")
    })
    dest <- file.path(final_dir, basename(rasters[[1L]][[k]]))
    # terra::merge : le premier a la priorite et NA est comble par les suivants ;
    # NoData = 0 se lit NA, donc l'ordre inverse donne « dernier non nul gagne ».
    terra::merge(terra::sprc(rev(couches)), filename = dest, overwrite = TRUE,
                 datatype = types[[k]], NAflag = 0, gdal = c("COMPRESS=LZW"))
    sortie[[k]] <- normalizePath(dest)
  }
  sortie
}
