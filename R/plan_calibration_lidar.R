# Plan de placettes de calibration du LiDAR (mission 140).
# Tirage stratifie sur "type de peuplement x classe de hauteur", chaque
# strate etant tiree par create_sampling_plan() sur sa propre region.

#' Draw the plan of a LiDAR calibration campaign
#'
#' Draws plots of \code{rayon_m} metres (15 m by default) in every stratum
#' "stand type x height class" built from two rasters supplied by the
#' caller: a categorical raster of stand types (for instance the
#' \code{typopeuplement} map, when it exists) and a height raster (canopy
#' height model or dominant height). The result goes as is to
#' \code{\link{creer_projet_inventaire_video}} with
#' \code{objet = "calibration_lidar"}.
#'
#' \code{\link{create_sampling_plan}} is reused for the draw itself, once
#' per stratum: its own strata (height quartiles, BD Foret \code{tfv}) cannot
#' express fixed height classes crossed with an arbitrary type raster, so
#' each stratum is handed to it as a zone (the cells of the stratum inside
#' \code{zone}) with \code{n_base = n_par_strate}. Each stratum is thus an
#' independent draw: \code{ip} and \code{wgt} are those of the stratum and
#' are valid for a stratified estimate. Plot centres lie in the pixels of
#' their stratum; the candidate grid step is \code{2 * rayon_m}, so that
#' plots of one stratum do not overlap. The balanced draw needs the
#' \pkg{BalancedSampling} package; without it \code{create_sampling_plan()}
#' falls back to a plain spatial random draw.
#'
#' A stratum whose candidate points do not allow \code{n_par_strate} plots
#' is reported by a warning naming the stratum, the plots asked and the
#' plots drawn; it is never filled silently.
#'
#' \strong{Provisional defaults.} \code{bornes_hauteur_m = 15} comes from the
#' GSM Alpes du Nord key (potential height under 15 m gives type CH,
#' \code{typopeuplement} ADR 0008); it is a threshold on potential height
#' applied here to a canopy height, and the GSM gives no other height class.
#' \code{n_par_strate = 10} has no published source (ADR 0010 gives no
#' effort). Both are provisional and meant to be settled by the user.
#' The result carries them in the \code{"defauts_provisoires"} attribute.
#'
#' @param zone sf polygon of the study area (any CRS; the result is in the
#'   CRS of \code{zone}).
#' @param raster_type \code{SpatRaster}, categorical (factor or integer
#'   codes): the stand type. Must have a projected CRS.
#' @param raster_hauteur \code{SpatRaster} of heights in metres (canopy
#'   height model or dominant height). Resampled (bilinear) on
#'   \code{raster_type} when the grids differ.
#' @param bornes_hauteur_m Numeric vector of increasing class bounds in
#'   metres. \code{c(15)} gives the classes \code{"<15"} and \code{">=15"}.
#'   Default \code{15}, provisional.
#' @param n_par_strate Integer, plots drawn in each stratum. Default
#'   \code{10}, provisional.
#' @param rayon_m Numeric, plot radius in metres. Default 15.
#' @param raster_h_pot Optional \code{SpatRaster} of potential height (m),
#'   read at each plot centre to fill \code{h_pot_m}.
#' @param seed Integer random seed, applied locally (the global random state
#'   of the session is restored on exit). \code{NULL} draws unseeded.
#'   Default 42.
#'
#' @return An sf POINT, in the CRS of \code{zone}, with columns
#'   \code{plot_id}, \code{type_peuplement}, \code{classe_hauteur},
#'   \code{strate}, \code{objet} (always \code{"calibration_lidar"}),
#'   \code{h_pot_m} (\code{NA} when \code{raster_h_pot} is not given),
#'   \code{type} (Base), \code{visit_order}, \code{ip} and \code{wgt}.
#'   Attributes: \code{"method"} (draw method of
#'   \code{create_sampling_plan()}), \code{"strates"} (data.frame of strata
#'   with candidates, asked and drawn) and \code{"defauts_provisoires"}.
#'   To build the project:
#'   \code{creer_projet_inventaire_video(plan, objet = "calibration_lidar",
#'   h_pot_m = stats::setNames(plan$h_pot_m, plan$plot_id))}.
#'
#' @section Lifecycle:
#' Experimental.
#'
#' @seealso \code{\link{create_sampling_plan}},
#'   \code{\link{creer_projet_inventaire_video}}
#'
#' @examples
#' \dontrun{
#' plan <- plan_calibration_lidar(zone, raster_type = types, raster_hauteur = mnh,
#'                                bornes_hauteur_m = c(15, 25), n_par_strate = 8)
#' }
#'
#' @export
plan_calibration_lidar <- function(zone,
                                   raster_type,
                                   raster_hauteur,
                                   bornes_hauteur_m = 15,
                                   n_par_strate = 10L,
                                   rayon_m = 15,
                                   raster_h_pot = NULL,
                                   seed = 42L) {
  if (!inherits(zone, "sf") && !inherits(zone, "sfc")) {
    cli::cli_abort("{.arg zone} must be an sf / sfc object.")
  }
  if (inherits(zone, "sfc")) zone <- sf::st_sf(geometry = zone)
  for (nm in c("raster_type", "raster_hauteur")) {
    if (!inherits(get(nm), "SpatRaster")) {
      cli::cli_abort("{.arg {nm}} must be a terra SpatRaster.")
    }
  }
  defauts <- c(if (missing(bornes_hauteur_m)) "bornes_hauteur_m",
               if (missing(n_par_strate)) "n_par_strate")
  if (!is.null(raster_h_pot) && !inherits(raster_h_pot, "SpatRaster")) {
    cli::cli_abort("{.arg raster_h_pot} must be a terra SpatRaster or {.code NULL}.")
  }
  if (!is.numeric(bornes_hauteur_m) || !length(bornes_hauteur_m) ||
      anyNA(bornes_hauteur_m) || is.unsorted(bornes_hauteur_m, strictly = TRUE)) {
    cli::cli_abort("{.arg bornes_hauteur_m} must be a strictly increasing numeric vector.")
  }
  if (length(n_par_strate) != 1L || !is.numeric(n_par_strate) ||
      is.na(n_par_strate) || n_par_strate < 1) {
    cli::cli_abort("{.arg n_par_strate} must be a single integer >= 1.")
  }
  n_par_strate <- as.integer(n_par_strate)
  if (length(rayon_m) != 1L || !is.numeric(rayon_m) || is.na(rayon_m) || rayon_m <= 0) {
    cli::cli_abort("{.arg rayon_m} must be a single positive number (metres).")
  }
  crs_r <- terra::crs(raster_type)
  if (!nzchar(crs_r) || isTRUE(terra::is.lonlat(raster_type))) {
    cli::cli_abort("{.arg raster_type} must have a projected CRS (metres).")
  }
  if (!nzchar(terra::crs(raster_hauteur))) {
    cli::cli_abort("{.arg raster_hauteur} has no CRS.")
  }
  if (is.na(sf::st_crs(zone))) {
    cli::cli_abort("{.arg zone} has no CRS.")
  }

  if (!is.null(seed)) withr::local_seed(seed)

  zone_crs <- sf::st_crs(zone)
  zone_w <- sf::st_transform(zone, sf::st_crs(crs_r))

  # --- Rasters alignes sur celui des types, recadres sur la zone -------
  emprise <- terra::vect(sf::st_union(sf::st_geometry(zone_w)))
  rt <- terra::crop(raster_type[[1]], emprise)
  rh <- raster_hauteur[[1]]
  if (!isTRUE(terra::same.crs(rh, rt)) ||
      !isTRUE(terra::compareGeom(rh, rt, stopOnError = FALSE))) {
    rh <- terra::project(rh, rt, method = "bilinear")
  }
  rh <- terra::crop(rh, rt)

  # Etiquettes de type : libelle de la categorie s'il y en a, sinon le code.
  vt <- terra::values(rt, dataframe = TRUE)[[1]]
  type_lab <- as.character(vt)
  vh <- terra::values(rh, dataframe = TRUE)[[1]]
  b <- bornes_hauteur_m
  cl_lab <- c(paste0("<", b[1]),
              if (length(b) > 1L) paste0(b[-length(b)], "-", b[-1]),
              paste0(">=", b[length(b)]))
  cl <- cl_lab[findInterval(vh, b) + 1L]
  strate_v <- ifelse(is.na(type_lab) | is.na(cl), NA_character_,
                     paste(type_lab, cl, sep = "_"))
  niveaux <- sort(unique(strate_v[!is.na(strate_v)]))
  if (!length(niveaux)) {
    cli::cli_abort("No pixel of {.arg zone} has both a stand type and a height.")
  }
  code <- terra::rast(rt)
  terra::values(code) <- match(strate_v, niveaux)

  # --- Un tirage par strate ---------------------------------------------
  zone_u <- sf::st_union(sf::st_geometry(zone_w))
  pas <- 2 * rayon_m
  tirages <- list()
  bilan <- data.frame(strate = niveaux, candidats = NA_integer_,
                      demandees = n_par_strate, tirees = 0L,
                      stringsAsFactors = FALSE)
  methode <- NA_character_
  for (k in seq_along(niveaux)) {
    rk <- terra::ifel(code == k, 1, NA)
    reg <- sf::st_as_sf(terra::as.polygons(rk))
    reg <- sf::st_sf(geometry = sf::st_intersection(sf::st_union(sf::st_geometry(reg)), zone_u))
    cand <- .plc_candidats(reg, pas)
    bilan$candidats[k] <- cand
    if (cand == 0L) next
    res <- withCallingHandlers(
      suppressMessages(create_sampling_plan(
        reg, n_base = n_par_strate, n_over = 0L, grid_step = pas,
        plot_radius = rayon_m, min_forest_cover = 0, seed = NULL
      )),
      warning = function(w) {
        # L'ecretage de l'effectif est signale plus bas, avec le nom de la strate.
        if (grepl("Candidate frame has", conditionMessage(w), fixed = TRUE)) {
          invokeRestart("muffleWarning")
        }
      }
    )
    methode <- attr(res, "method")
    res$strate <- niveaux[k]
    bilan$tirees[k] <- nrow(res)
    tirages[[k]] <- res
  }

  court <- which(bilan$tirees < bilan$demandees)
  for (k in court) {
    cli::cli_warn(c(
      "Stratum {.val {bilan$strate[k]}} is too small for the requested effort: {bilan$tirees[k]} plot{?s} drawn out of {bilan$demandees[k]} asked ({bilan$candidats[k]} candidate point{?s}).",
      i = "The stratum is not filled up: lower {.arg n_par_strate} or widen {.arg zone}."
    ))
  }

  tirages <- tirages[lengths(tirages) > 0L]
  if (!length(tirages)) {
    cli::cli_abort("No plot could be drawn: no stratum holds a candidate point.")
  }
  plan <- do.call(rbind, lapply(tirages, function(x) {
    x[, c("type", "stratum", "wgt", "ip", "strate")]
  }))
  plan$stratum <- NULL
  plan$plot_id <- sprintf("P%03d", seq_len(nrow(plan)))
  plan$visit_order <- seq_len(nrow(plan))

  # Type et classe de hauteur : lus au centre, dans les rasters alignes.
  ctr <- terra::vect(plan)
  plan$type_peuplement <- as.character(terra::extract(rt, ctr, ID = FALSE)[[1]])
  plan$classe_hauteur <- sub("^.*_", "", plan$strate)
  plan$objet <- "calibration_lidar"
  plan$h_pot_m <- NA_real_
  if (!is.null(raster_h_pot)) {
    ctr_h <- terra::vect(sf::st_transform(plan, sf::st_crs(terra::crs(raster_h_pot))))
    plan$h_pot_m <- as.numeric(terra::extract(raster_h_pot[[1]], ctr_h, ID = FALSE)[[1]])
  }

  cols <- c("plot_id", "type_peuplement", "classe_hauteur", "strate", "objet",
            "h_pot_m", "type", "visit_order", "ip", "wgt")
  plan <- plan[, cols]
  plan <- sf::st_transform(plan, zone_crs)

  attr(plan, "method") <- methode
  attr(plan, "strates") <- bilan
  attr(plan, "defauts_provisoires") <- defauts
  plan
}

# Nombre de points de la grille candidate de create_sampling_plan() dans une
# region (meme maille : st_make_grid centres + intersection).
.plc_candidats <- function(reg, pas) {
  if (!nrow(reg) || all(sf::st_is_empty(reg))) return(0L)
  g <- sf::st_sf(geometry = sf::st_make_grid(reg, cellsize = pas, what = "centers"))
  g <- suppressWarnings(sf::st_intersection(g, reg))
  sum(sf::st_geometry_type(g) == "POINT")
}
