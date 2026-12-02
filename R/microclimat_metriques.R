# Metriques de structure pour le modele de pente microclimat (mission 143).
# Calcule Hmax, PAI et VCI a 10 m depuis un nuage LiDAR classe, au format
# attendu par microclimat_pente(). Voir R/microclimat_modele.R (mission 142).
#
# Reutilise (B5, R/indicateur_b5_stratification.R) : .b5_lidr_ok() (test de
# presence de lidR, simulable en test) et .b5_normaliser() (hauteurs au-dessus
# d'un TIN des retours sol). Non reutilise : la boucle par dalle de B5 (pas de
# tampon, donc des bords de dalle faux a la normalisation, et elle rend des
# comptes par unite, pas un raster) et pai_depuis_nuage() (lasR, PAI par
# rapport de comptages a 2 m, bilineaire : une autre definition du PAI que
# lidR::LAD() demande par le brief). Le traitement par dalles passe donc par
# un LAScatalog de lidR, avec tampon.

# Metriques d'un pixel, depuis les hauteurs normalisees de ses retours.
# Retourne list(Hmax, PAI, VCI). Aucun retour : NA. Retours mais aucun a
# z0 ou au-dessus : PAI = 0, VCI = 0, Hmax = plancher (pas de valeur en dur).
# LADinf : nombre de tranches ou LAD() n'est pas fini (ecartees de la somme).
.microclimat_pixel <- function(z, k, plancher, z0 = 1.5, zmax = 40.5, dz = 1) {
  z <- z[is.finite(z) & z >= 0]
  if (!length(z)) return(list(Hmax = NA_real_, PAI = NA_real_, VCI = NA_real_, LADinf = NA_integer_))
  if (!any(z >= z0)) return(list(Hmax = plancher, PAI = 0, VCI = 0, LADinf = 0L))
  zp <- z[z <= zmax]
  pai <- vci <- NA_real_
  n_inf <- 0L
  if (length(zp) > 1L) {
    pai <- tryCatch({
      lad <- lidR::LAD(zp, dz = dz, k = k, z0 = z0)
      ok <- is.finite(lad$lad)
      n_inf <- sum(!ok)
      sum(lad$lad[ok])
    }, error = function(e) NA_real_)
    if (!is.finite(pai)) pai <- NA_real_
    # VCI sur les memes tranches que le PAI : retours sous z0 exclus, hauteurs
    # comptees depuis z0 (tranches de dz de z0 a zmax).
    zv <- zp[zp >= z0] - z0
    vci <- if (length(zv) > 1L) {
      tryCatch(as.numeric(lidR::VCI(zv, zmax = zmax - z0, by = dz)),
               error = function(e) NA_real_)
    } else NA_real_
  }
  list(Hmax = max(z), PAI = pai, VCI = vci, LADinf = n_inf)
}

# Retours (data.frame X, Y, Z deja normalises et filtres) -> metriques par
# cellule de la grille `modele`, sans lidR::pixel_metrics() (qui depend de
# terra::init() et casse selon la version de terra). `garde` : cellules
# retenues (NULL = toutes). Rend list(cell, val) : numeros de cellule et
# matrice n x 4 (Hmax, PAI, VCI, LADinf).
.microclimat_cellules <- function(d, modele, k, plancher, garde = NULL) {
  vide <- list(cell = integer(0), val = matrix(NA_real_, 0L, 4L))
  if (is.null(d) || !nrow(d)) return(vide)
  cell <- terra::cellFromXY(modele, cbind(d$X, d$Y))
  ok <- !is.na(cell) & is.finite(d$Z)
  if (!is.null(garde)) ok <- ok & cell %in% garde
  if (!any(ok)) return(vide)
  par_cell <- split(d$Z[ok], cell[ok])
  val <- t(vapply(par_cell, function(z) {
    r <- .microclimat_pixel(z, k, plancher)
    c(r$Hmax, r$PAI, r$VCI, r$LADinf)
  }, numeric(4)))
  list(cell = as.integer(names(par_cell)), val = val)
}

# Emprise (sf, SpatVector, SpatRaster, SpatExtent ou bbox numerique) ->
# SpatRaster modele a la resolution voulue, calee sur des multiples de res.
.microclimat_modele_grille <- function(emprise, res, epsg) {
  crs <- sprintf("EPSG:%s", epsg)
  ext <- if (inherits(emprise, c("sf", "sfc"))) {
    terra::ext(terra::project(terra::vect(sf::st_as_sf(emprise)), crs))
  } else if (inherits(emprise, "SpatVector")) {
    terra::ext(terra::project(emprise, crs))
  } else if (inherits(emprise, "SpatRaster")) {
    terra::ext(terra::project(terra::as.polygons(terra::ext(emprise),
                                                 crs = terra::crs(emprise)), crs))
  } else if (inherits(emprise, "SpatExtent")) {
    emprise
  } else if (is.numeric(emprise) && length(emprise) == 4L &&
             all(is.finite(emprise))) {
    terra::ext(emprise[1], emprise[3], emprise[2], emprise[4])
  } else {
    cli::cli_abort(c(
      "{.arg emprise} must be an sf, SpatVector, SpatRaster, SpatExtent or c(xmin, ymin, xmax, ymax).",
      "i" = "Coordinates in the CRS EPSG:{epsg} (x, y in metres) when numeric."),
      class = "nemeton_microclimat_entree")
  }
  e <- c(floor(ext$xmin / res) * res, ceiling(ext$xmax / res) * res,
         floor(ext$ymin / res) * res, ceiling(ext$ymax / res) * res)
  terra::rast(xmin = e[1], xmax = e[2], ymin = e[3], ymax = e[4],
              resolution = res, crs = crs)
}

# Ecriture : GeoTIFF optimise pour le cloud (COG) si le pilote est la, sinon
# GeoTIFF tuile compresse. Rend le chemin et le format ecrit.
.microclimat_ecrire <- function(r, chemin) {
  cog <- "COG" %in% terra::gdal(drivers = TRUE)$name
  if (cog) {
    terra::writeRaster(r, chemin, filetype = "COG", overwrite = TRUE,
                       datatype = "FLT4S",
                       gdal = c("COMPRESS=DEFLATE"))
  } else {
    cli::cli_warn("GDAL COG driver not available: writing a tiled, compressed GeoTIFF instead.",
                  class = "nemeton_microclimat_sans_cog")
    terra::writeRaster(r, chemin, filetype = "GTiff", overwrite = TRUE,
                       datatype = "FLT4S",
                       gdal = c("TILED=YES", "COMPRESS=DEFLATE"))
  }
  invisible(list(chemin = chemin, format = if (cog) "COG" else "GTiff"))
}

#' Structure metrics (Hmax, PAI, VCI) for the forest microclimate model
#'
#' Computes, from a classified LiDAR point cloud, the three canopy structure
#' metrics that \code{\link{microclimat_pente}} reads: \code{Hmax}, \code{PAI}
#' and \code{VCI}, on a grid of \code{res} metres (10 m by default, the pixel
#' of the authors of the model). It is a heavy computation: run it outside an
#' interactive session, write the result with \code{sortie}, and recompute
#' slope, classes and scenarios from the raster.
#'
#' Per pixel, on heights above ground (points of negative height dropped):
#' \itemize{
#'   \item \code{Hmax}: maximum height of the pixel (m);
#'   \item \code{PAI}: sum of the vertical profile of leaf area density,
#'     \code{lidR::LAD()} in 1 m slices from 1.5 m (\code{z0}) to 40.5 m
#'     above ground, with the extinction coefficient \code{k};
#'   \item \code{VCI}: \code{lidR::VCI()} on the same slices as the PAI
#'     (1 m, from 1.5 m to 40.5 m): returns below 1.5 m (ground included) are
#'     left out of the VCI profile and heights are counted from 1.5 m;
#'   \item a pixel with returns but none at 1.5 m or above has \code{PAI = 0},
#'     \code{VCI = 0} and \code{Hmax} set to \code{coefs$hmax_plancher}
#'     (the floor of the coefficient set, provisional there too); a pixel with
#'     no return at all is \code{NA}.
#' }
#' Points above 40.5 m are left out of the profile and of the VCI, not of
#' \code{Hmax}. Slices where \code{lidR::LAD()} is not finite (Inf or NaN) are
#' left out of the PAI sum, with a warning of class
#' \code{nemeton_microclimat_lad_inf}; the number of pixels concerned is in the
#' attribute \code{n_pixels_lad_inf}. The slices are the reading of the brief
#' (decided by the project owner on 2026-12-02); the authors published the
#' metrics, not their \pkg{lidR} code.
#'
#' \strong{Provisional:} \code{k} is the \pkg{lidR} default (0.5). The authors
#' did not publish the value they used and the PAI depends on it directly;
#' to be confirmed with them. The LiDAR HD of IGN is much less dense than the
#' flight used to calibrate the model: PAI and VCI may differ, and Hmax may be
#' underestimated under a thick understorey.
#'
#' The cloud is read by tiles through a \code{LAScatalog} with a buffer, so the
#' normalisation (TIN of the ground returns, class 2) is right at tile edges
#' and nothing is loaded whole in memory. Parallelism follows the
#' \pkg{future} plan set by the caller (\pkg{lidR} catalog processing). The
#' package \pkg{lidR} (Suggests) is required.
#'
#' @param las_dir Directory of \code{.las}/\code{.laz} tiles, a
#'   \code{LAScatalog} or a \code{LAS} object (classified).
#' @param emprise Area of work: sf or \code{SpatVector} (any CRS), a
#'   \code{SpatRaster}, a \code{SpatExtent}, or numeric
#'   \code{c(xmin, ymin, xmax, ymax)} in the CRS \code{EPSG:epsg}. It is
#'   snapped outward to multiples of \code{res}.
#' @param res Pixel size in metres (default 10).
#' @param k Extinction coefficient of \code{lidR::LAD()}. Default 0.5, the
#'   \pkg{lidR} default; \strong{provisional}.
#' @param coefs Coefficient set (see \code{\link{microclimat_coefs}}); only
#'   \code{hmax_plancher} is used here.
#' @param normaliser Logical. \code{TRUE} (default): turn altitudes into heights
#'   above a TIN of the ground returns. \code{FALSE}: \code{Z} is already a
#'   height above ground.
#' @param classes Integer classification codes kept (default \code{2:5}:
#'   ground and vegetation of the LiDAR HD).
#' @param epsg EPSG code of the output (default 2154).
#' @param sortie Optional path of a GeoTIFF to write. Written as a cloud
#'   optimised GeoTIFF (COG) when the GDAL driver exists, else as a tiled,
#'   compressed GeoTIFF (with a warning of class
#'   \code{nemeton_microclimat_sans_cog}).
#' @param buffer Tile buffer in metres for the normalisation of a directory or
#'   a catalog (default 30).
#'
#' @return A \code{SpatRaster} with three layers named \code{Hmax}, \code{PAI}
#'   and \code{VCI}, readable as is by \code{\link{microclimat_pente}}, with
#'   the attribute \code{n_pixels_lad_inf}. When
#'   \code{sortie} is given, the path and the format written are in the
#'   attributes \code{sortie} and \code{format_sortie}.
#'
#' @section Lifecycle:
#' Experimental.
#'
#' @references
#' Gril E. et al. (2023) Using airborne LiDAR to map forest microclimate
#' temperature buffering or amplification. Remote Sensing of Environment 298,
#' 113820. \doi{10.1016/j.rse.2023.113820}
#'
#' @seealso \code{\link{microclimat_pente}}, \code{\link{microclimat_coefs}}
#' @examples
#' \dontrun{
#' m <- metrics_microclimat("lidar_hd/", c(900000, 6500000, 901000, 6501000),
#'                          sortie = "metriques.tif")
#' microclimat_pente(m)
#' }
#' @export
metrics_microclimat <- function(las_dir, emprise, res = 10, k = 0.5,
                                coefs = microclimat_coefs(), normaliser = TRUE,
                                classes = 2:5, epsg = 2154, sortie = NULL,
                                buffer = 30) {
  num1 <- function(x, nom, min = 0) {
    if (!is.numeric(x) || length(x) != 1L || !is.finite(x) || x <= min) {
      cli::cli_abort("{.arg {nom}} must be one number above {min}.",
                     class = "nemeton_microclimat_entree")
    }
  }
  num1(res, "res"); num1(k, "k")
  if (!is.numeric(buffer) || length(buffer) != 1L || !is.finite(buffer) ||
      buffer < 0) {
    cli::cli_abort("{.arg buffer} must be one number, 0 or more.",
                   class = "nemeton_microclimat_entree")
  }
  if (!is.logical(normaliser) || length(normaliser) != 1L || is.na(normaliser)) {
    cli::cli_abort("{.arg normaliser} must be TRUE or FALSE.",
                   class = "nemeton_microclimat_entree")
  }
  if (!is.numeric(classes) || !length(classes)) {
    cli::cli_abort("{.arg classes} must be integer classification codes.",
                   class = "nemeton_microclimat_entree")
  }
  plancher <- coefs$hmax_plancher
  if (!is.numeric(plancher) || length(plancher) != 1L || !is.finite(plancher)) {
    cli::cli_abort("{.arg coefs} has no {.field hmax_plancher}.",
                   class = "nemeton_microclimat_entree")
  }
  modele <- .microclimat_modele_grille(emprise, res, epsg)
  if (!.b5_lidr_ok()) {
    cli::cli_abort(c(
      "{.pkg lidR} is required for {.fn metrics_microclimat}.",
      "i" = "Install it: {.code install.packages('lidR')}."),
      class = "nemeton_microclimat_lidr")
  }

  mat <- matrix(NA_real_, terra::ncell(modele), 4L)
  ajouter <- function(res_c) {
    if (length(res_c$cell)) mat[res_c$cell, ] <<- res_c$val
  }
  # Une fois les retours normalises et filtres, un seul calcul par cellule.
  preparer <- function(las) {
    if (isTRUE(normaliser)) las <- .b5_normaliser(las)
    las <- lidR::filter_poi(las, Classification %in% classes, Z >= 0)
    if (lidR::is.empty(las)) return(NULL)
    as.data.frame(las@data[, c("X", "Y", "Z")])
  }

  if (inherits(las_dir, "LAS")) {
    ajouter(.microclimat_cellules(preparer(las_dir), modele, k, plancher))
  } else {
    ctg <- if (inherits(las_dir, "LAScatalog")) las_dir else {
      if (!is.character(las_dir) || length(las_dir) != 1L || !dir.exists(las_dir)) {
        cli::cli_abort("{.arg las_dir} must be an existing directory, a LAScatalog or a LAS.",
                       class = "nemeton_microclimat_entree")
      }
      if (!length(list.files(las_dir, pattern = "\\.la[sz]$", ignore.case = TRUE))) {
        cli::cli_abort("No {.file .laz} / {.file .las} file found in {.arg las_dir}.",
                       class = "nemeton_microclimat_entree")
      }
      lidR::readLAScatalog(las_dir, progress = FALSE)
    }
    lidR::opt_select(ctg) <- "xyzc"
    lidR::opt_progress(ctg) <- FALSE
    lidR::opt_filter(ctg) <- paste("-keep_class", paste(classes, collapse = " "))
    # Dalle par dalle : chaque cellule appartient a la dalle qui contient son
    # centre (intervalle semi-ouvert, pas de double compte). La lecture
    # deborde de `buffer` pour que la normalisation soit juste au bord.
    centres <- terra::xyFromCell(modele, seq_len(terra::ncell(modele)))
    td <- as.data.frame(ctg@data)
    touche <- 0L
    for (i in seq_len(nrow(td))) {
      b <- sf::st_bbox(td$geometry[[i]])
      propre <- which(centres[, 1] >= b[["xmin"]] & centres[, 1] < b[["xmax"]] &
                      centres[, 2] >= b[["ymin"]] & centres[, 2] < b[["ymax"]])
      if (!length(propre)) next
      touche <- touche + 1L
      xs <- range(centres[propre, 1]) + c(-1, 1) * res / 2
      ys <- range(centres[propre, 2]) + c(-1, 1) * res / 2
      las <- lidR::clip_rectangle(ctg, xs[1] - buffer, ys[1] - buffer,
                                  xs[2] + buffer, ys[2] + buffer)
      if (is.null(las) || lidR::is.empty(las)) next
      d <- preparer(las)
      if (is.null(d)) next
      d <- d[d$X >= xs[1] & d$X < xs[2] & d$Y >= ys[1] & d$Y < ys[2], , drop = FALSE]
      ajouter(.microclimat_cellules(d, modele, k, plancher, garde = propre))
    }
    if (!touche) {
      cli::cli_abort("No tile of {.arg las_dir} intersects {.arg emprise}.",
                     class = "nemeton_microclimat_entree")
    }
  }

  brut <- terra::rast(modele, nlyrs = 4L)
  terra::values(brut) <- mat
  names(brut) <- c("Hmax", "PAI", "VCI", "LADinf")
  r <- brut[[c("Hmax", "PAI", "VCI")]]
  n_inf_pix <- 0L
  if ("LADinf" %in% names(brut)) {
    n_inf_pix <- as.integer(terra::global(brut[["LADinf"]] > 0, "sum",
                                          na.rm = TRUE)[[1]])
  }
  if (n_inf_pix > 0L) {
    cli::cli_warn(c(
      "{n_inf_pix} pixel{?s} with slices where {.fn lidR::LAD} is not finite: those slices are left out of the PAI.",
      "i" = "Usually the top slices of a thin canopy; the PAI of these pixels is a lower bound."),
      class = "nemeton_microclimat_lad_inf")
  }

  if (!is.null(sortie)) {
    ec <- .microclimat_ecrire(r, sortie)
    r <- terra::rast(sortie)
    names(r) <- c("Hmax", "PAI", "VCI")
    attr(r, "sortie") <- ec$chemin
    attr(r, "format_sortie") <- ec$format
  }
  attr(r, "n_pixels_lad_inf") <- n_inf_pix
  r
}
