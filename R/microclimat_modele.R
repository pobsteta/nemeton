# Microclimat sous couvert : modele de pente de Gril et al. (2023), mission 142.
# Trois fonctions : coefficients (jeu nomme), application a un raster de
# metriques de structure (Hmax, PAI, VCI), scenario de coupe. Aucune donnee
# meteo : la grandeur de travail est log(pente), pas une temperature.

# Libelles des trois classes, dans l'ordre des codes 1, 2, 3 (ASCII).
.MICROCLIMAT_CLASSES <- c("plus frais", "couple", "plus chaud")

#' Coefficient set of the forest microclimate slope model
#'
#' Returns a named set of coefficients for the structure model of Gril et
#' al. (2023), which predicts the slope of the relation between the air
#' temperature under the canopy and the temperature outside the forest:
#' \deqn{\log(slope) = b_0 + b_1 \log(H_{max}) + b_2 PAI + b_3 VCI}
#' A slope below 1 means the canopy buffers (cooler than outside in hot
#' weather); above 1 the site amplifies (hotter). The model gives the
#' direction and the strength of the effect, not a temperature.
#'
#' The set \code{"blois_2023"} was recomputed from the data deposited by the
#' authors (53 plots of the Blois forest, metrics within 5 m, natural
#' logarithm); it reproduces the table of the authors' script (0.39, -0.07,
#' -0.04, -0.20, R2 = 0.911). \strong{These coefficients are specific to the
#' Blois forest} (lowland oak stand, leaf-on season, very dense LiDAR, sensors
#' at 1 m). They are a default to be displayed as such until a local
#' calibration exists; the class threshold depends on them too.
#'
#' No part of the authors' data is embedded in the package, only the
#' coefficients, which are cited here.
#'
#' @param jeu Character, name of the set. Only \code{"blois_2023"} exists.
#'
#' @return A named list: \code{jeu}; \code{modeles}, with \code{complet}
#'   (Hmax, PAI, VCI) and \code{hmax_seul}, each holding named
#'   \code{coefficients} (\code{constante}, \code{log_hmax}, and for the full
#'   model \code{pai}, \code{vci}), \code{r2} and \code{sigma} (residual
#'   standard deviation on log(slope)); \code{seuil_classe} (0.069);
#'   \code{plage} (calibration range of \code{hmax}, \code{pai}, \code{vci},
#'   \code{pente} and \code{log_pente}, the latter being the range observed
#'   by the authors, -0.38 to +0.36); \code{hmax_plancher} (metres, lower
#'   bound of Hmax before the logarithm; \strong{provisional}, 1 m is a
#'   choice of this package, flagged by \code{hmax_plancher_provisoire});
#'   \code{classes}; \code{provenance};
#'   \code{citation}; \code{licence}.
#'
#' @section Lifecycle:
#' Experimental.
#'
#' @references
#' Gril E., Laslier M., Gallet-Moron E., Durrieu S., Spicher F., Le Roux V.,
#' Brasseur B., Haesen S., Van Meerbeek K., Decocq G., Marrec R., Lenoir J.
#' (2023) Using airborne LiDAR to map forest microclimate temperature
#' buffering or amplification. Remote Sensing of Environment 298, 113820.
#' \doi{10.1016/j.rse.2023.113820}
#'
#' Gril E., Spicher F., Greiser C., Ashcroft M. B., Pincebourde S., Durrieu
#' S., Nicolas M., Richard B., Decocq G., Marrec R., Lenoir J. (2023) Slope
#' and equilibrium: a parsimonious and flexible approach to model
#' microclimate. Methods in Ecology and Evolution 14(3), 885-897.
#' \doi{10.1111/2041-210X.14048}
#'
#' @seealso \code{\link{microclimat_pente}}, \code{\link{microclimat_scenario}}
#' @examples
#' cf <- microclimat_coefs()
#' cf$seuil_classe
#' cf$modeles$complet$coefficients
#' @export
microclimat_coefs <- function(jeu = "blois_2023") {
  if (!is.character(jeu) || length(jeu) != 1L || is.na(jeu) ||
      !identical(jeu, "blois_2023")) {
    cli::cli_abort(c(
      "Unknown coefficient set {.val {jeu}}.",
      "i" = "Available: {.val blois_2023}."
    ), class = "nemeton_microclimat_jeu_inconnu")
  }
  list(
    jeu = "blois_2023",
    modeles = list(
      complet = list(
        coefficients = c(constante = 0.39287, log_hmax = -0.07405,
                         pai = -0.04435, vci = -0.19524),
        r2 = 0.911, sigma = 0.055),
      hmax_seul = list(
        coefficients = c(constante = 0.43690, log_hmax = -0.19924),
        r2 = 0.788, sigma = 0.084)
    ),
    seuil_classe = 0.069,
    plage = list(hmax = c(2.6, 38), pai = c(0.04, 7.9), vci = c(0, 0.93),
                 pente = c(0.68, 1.44), log_pente = c(-0.38, 0.36)),
    hmax_plancher = 1,
    hmax_plancher_provisoire = TRUE,
    classes = .MICROCLIMAT_CLASSES,
    provenance = paste(
      "Blois forest (France), 53 plots, summer 2021, sensors at 1 m,",
      "metrics within 5 m, 10 m pixels; coefficients recomputed from the",
      "authors' Figshare deposit (doi 10.6084/m9.figshare.19868101)."),
    citation = paste(
      "Gril E. et al. (2023) Remote Sensing of Environment 298, 113820,",
      "doi 10.1016/j.rse.2023.113820"),
    licence = paste(
      "Coefficients only, cited; no data of the Figshare deposit is",
      "embedded (licence not checked, see NEWS).")
  )
}

# Retrouve les couches Hmax / PAI / VCI d'un SpatRaster (noms insensibles a la
# casse ; sans noms reconnus : 1 couche = Hmax, 3 couches = Hmax, PAI, VCI).
.microclimat_couches <- function(metrics) {
  if (!inherits(metrics, "SpatRaster")) {
    cli::cli_abort("{.arg metrics} must be a {.cls SpatRaster}.",
                   class = "nemeton_microclimat_entree")
  }
  nm <- tolower(names(metrics))
  idx <- function(x) { i <- match(x, nm); if (is.na(i)) NULL else i }
  h <- idx("hmax"); p <- idx("pai"); v <- idx("vci")
  if (is.null(h)) {
    if (terra::nlyr(metrics) %in% c(1L, 3L)) {
      h <- 1L
      if (terra::nlyr(metrics) == 3L) { p <- 2L; v <- 3L }
    } else {
      cli::cli_abort(
        "{.arg metrics} needs layers named Hmax, PAI, VCI (or Hmax alone).",
        class = "nemeton_microclimat_entree")
    }
  }
  if (xor(is.null(p), is.null(v))) {
    cli::cli_abort("PAI and VCI must come together.",
                   class = "nemeton_microclimat_entree")
  }
  list(hmax = metrics[[h]],
       pai = if (is.null(p)) NULL else metrics[[p]],
       vci = if (is.null(v)) NULL else metrics[[v]])
}

#' Slope of the forest microclimate model, and its class
#'
#' Applies the structure model of Gril et al. (2023) (see
#' \code{\link{microclimat_coefs}}) to a raster of structure metrics and
#' returns \code{log(slope)} and its class: \emph{plus frais} (cooler than
#' outside in hot weather) below \code{-seuil_classe}, \emph{plus chaud}
#' above \code{+seuil_classe}, \emph{couple} in between (bounds included in
#' \emph{couple}). No weather data is used.
#'
#' The full model needs three layers; a raster with Hmax alone uses the
#' Hmax-only model. Layers are found by name (\code{Hmax}, \code{PAI},
#' \code{VCI}, case-insensitive); without those names, one layer is Hmax and
#' three layers are Hmax, PAI, VCI in that order. Hmax is raised to
#' \code{coefs$hmax_plancher} before the logarithm so that it stays defined.
#' \code{NA} stays \code{NA}.
#'
#' A warning of class \code{nemeton_microclimat_hors_plage} is raised when a
#' metric leaves the calibration range of the set (extrapolation). A second
#' warning, of class \code{nemeton_microclimat_extrapolation}, is raised when
#' predicted \code{log(slope)} falls outside the range observed by the
#' authors (\code{coefs$plage$log_pente}); it gives the number of pixels
#' concerned. The Hmax floor of the coefficient set is provisional.
#'
#' @param metrics \code{SpatRaster} with layers Hmax (m), PAI, VCI.
#' @param coefs Coefficient set, as returned by
#'   \code{\link{microclimat_coefs}} (default \code{"blois_2023"}).
#'
#' @return A \code{SpatRaster} with two layers: \code{log_pente} and
#'   \code{classe} (categorical; codes 1, 2, 3 for \code{"plus frais"},
#'   \code{"couple"}, \code{"plus chaud"}).
#'
#' @section Lifecycle:
#' Experimental.
#'
#' @seealso \code{\link{microclimat_coefs}}, \code{\link{microclimat_scenario}}
#' @examples
#' r <- terra::rast(nrows = 1, ncols = 2)
#' m <- c(r, r, r)
#' names(m) <- c("Hmax", "PAI", "VCI")
#' terra::values(m) <- cbind(c(30, 15), c(5, 3), c(0.85, 0.75))
#' microclimat_pente(m)
#' @export
microclimat_pente <- function(metrics, coefs = microclimat_coefs()) {
  co <- .microclimat_couches(metrics)
  complet <- !is.null(co$pai)
  mod <- if (complet) coefs$modeles$complet else coefs$modeles$hmax_seul
  b <- mod$coefficients

  # Avertissement hors plage de calibration
  hors <- character(0)
  verif <- function(r, nom) {
    mm <- unlist(terra::global(r, c("min", "max"), na.rm = TRUE))
    rg <- coefs$plage[[nom]]
    if (all(is.finite(mm)) && (mm[1] < rg[1] || mm[2] > rg[2])) {
      hors <<- c(hors, sprintf("%s [%.3g, %.3g] vs [%.3g, %.3g]", toupper(nom),
                               mm[1], mm[2], rg[1], rg[2]))
    }
  }
  verif(co$hmax, "hmax")
  if (complet) { verif(co$pai, "pai"); verif(co$vci, "vci") }
  if (length(hors)) {
    cli::cli_warn(c(
      "Metrics outside the calibration range of {.val {coefs$jeu}}: extrapolation.",
      "i" = paste(hors, collapse = "; ")
    ), class = "nemeton_microclimat_hors_plage")
  }

  lh <- log(terra::clamp(co$hmax, lower = coefs$hmax_plancher, values = TRUE))
  lp <- b[["constante"]] + b[["log_hmax"]] * lh
  if (complet) lp <- lp + b[["pai"]] * co$pai + b[["vci"]] * co$vci
  names(lp) <- "log_pente"

  rl <- coefs$plage$log_pente
  if (!is.null(rl)) {
    n_ext <- terra::global(lp < rl[1] | lp > rl[2], "sum", na.rm = TRUE)[[1]]
    if (is.finite(n_ext) && n_ext > 0) {
      cli::cli_warn(c(
        "{n_ext} pixel{?s} with predicted log(slope) outside the observed range [{rl[1]}, {rl[2]}]: extrapolation."
      ), class = "nemeton_microclimat_extrapolation")
    }
  }

  s <- coefs$seuil_classe
  cl <- terra::ifel(lp < -s, 1L, terra::ifel(lp > s, 3L, 2L))
  levels(cl) <- data.frame(id = 1:3, classe = coefs$classes)
  names(cl) <- "classe"
  c(lp, cl)
}

#' What-if scenario on the microclimate metrics (cut, thinning)
#'
#' Replaces the structure metrics inside a zone (state after a cut, say),
#' recomputes \code{\link{microclimat_pente}} and gives a before / after
#' table over the zone. Pixels are in the zone when their centre is. Nothing
#' changes outside the zone. A metric left \code{NULL} keeps its value.
#'
#' @param metrics \code{SpatRaster} with layers Hmax, PAI, VCI (see
#'   \code{\link{microclimat_pente}}).
#' @param zone sf or \code{SpatVector} polygon(s), any CRS.
#' @param hmax,pai,vci Numeric (one value), new metric inside the zone, or
#'   \code{NULL}. \code{pai} and \code{vci} need a three-layer raster.
#' @param coefs Coefficient set (default \code{"blois_2023"}).
#'
#' @return A list: \code{raster} (the two layers of \code{microclimat_pente()}
#'   after the scenario), \code{metrics} (the modified metrics) and
#'   \code{tableau}, a data.frame with columns \code{grandeur}, \code{avant},
#'   \code{apres} over the zone: mean \code{log_pente} and the shares of
#'   pixels in the three classes.
#'
#' @section Lifecycle:
#' Experimental.
#'
#' @seealso \code{\link{microclimat_coefs}}, \code{\link{microclimat_pente}}
#' @examples
#' r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0,
#'                  ymax = 20, crs = "EPSG:2154")
#' m <- c(r, r, r)
#' names(m) <- c("Hmax", "PAI", "VCI")
#' terra::values(m) <- cbind(rep(30, 4), rep(5, 4), rep(0.85, 4))
#' zone <- sf::st_sf(geometry = sf::st_sfc(sf::st_polygon(list(rbind(
#'   c(0, 0), c(10, 0), c(10, 20), c(0, 20), c(0, 0)))), crs = 2154))
#' microclimat_scenario(m, zone, hmax = 3, pai = 0.5, vci = 0.1)$tableau
#' @export
microclimat_scenario <- function(metrics, zone, hmax = NULL, pai = NULL,
                                 vci = NULL, coefs = microclimat_coefs()) {
  co <- .microclimat_couches(metrics)
  if (is.null(co$pai) && (!is.null(pai) || !is.null(vci))) {
    cli::cli_abort("{.arg pai} and {.arg vci} need a PAI and VCI layer.",
                   class = "nemeton_microclimat_entree")
  }
  for (x in list(hmax, pai, vci)) {
    if (!is.null(x) && (!is.numeric(x) || length(x) != 1L || is.na(x))) {
      cli::cli_abort("{.arg hmax}, {.arg pai}, {.arg vci}: one number or NULL.",
                     class = "nemeton_microclimat_entree")
    }
  }
  zv <- if (inherits(zone, "sf")) terra::vect(zone) else zone
  if (!inherits(zv, "SpatVector")) {
    cli::cli_abort("{.arg zone} must be an sf or SpatVector polygon.",
                   class = "nemeton_microclimat_entree")
  }
  zv <- terra::project(zv, terra::crs(metrics))
  masque <- terra::rasterize(zv, co$hmax[[1]], field = 1, background = 0) == 1
  if (terra::global(masque, "sum", na.rm = TRUE)[[1]] < 1) {
    cli::cli_abort("{.arg zone} covers no pixel centre of {.arg metrics}.",
                   class = "nemeton_microclimat_zone")
  }

  remplace <- function(r, val) if (is.null(val)) r else terra::ifel(masque, val, r)
  apres <- list(Hmax = remplace(co$hmax, hmax))
  if (!is.null(co$pai)) {
    apres$PAI <- remplace(co$pai, pai)
    apres$VCI <- remplace(co$vci, vci)
  }
  m_apres <- do.call(c, unname(apres))
  names(m_apres) <- names(apres)
  m_avant <- do.call(c, unname(list(Hmax = co$hmax, PAI = co$pai, VCI = co$vci)[
    c(TRUE, !is.null(co$pai), !is.null(co$vci))]))
  names(m_avant) <- names(apres)

  r_avant <- suppressWarnings(microclimat_pente(m_avant, coefs))
  r_apres <- microclimat_pente(m_apres, coefs)

  resume <- function(r) {
    lp <- terra::mask(r[["log_pente"]], masque, maskvalues = FALSE)
    cl <- terra::mask(terra::as.int(r[["classe"]]), masque, maskvalues = FALSE)
    n <- terra::global(!is.na(lp), "sum")[[1]]
    part <- function(k) terra::global(cl == k, "sum", na.rm = TRUE)[[1]] / n
    c(log_pente_moyen = terra::global(lp, "mean", na.rm = TRUE)[[1]],
      part_plus_frais = part(1), part_couple = part(2), part_plus_chaud = part(3))
  }
  a <- resume(r_avant); d <- resume(r_apres)
  list(raster = r_apres, metrics = m_apres,
       tableau = data.frame(grandeur = names(a), avant = unname(a),
                            apres = unname(d), stringsAsFactors = FALSE))
}
