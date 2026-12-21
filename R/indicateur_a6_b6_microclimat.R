#' A6: Thermal buffering power from the microclimate slope raster
#'
#' Reads the raster of [microclimat_pente()] (model of Gril et al. 2023, no
#' weather data) over each unit. The value of the indicator is the mean
#' `log(slope)` over the unit (cell values weighted by the fraction of the
#' cell inside the unit): below 0 the canopy buffers (cooler than outside in
#' hot weather), above 0 the site amplifies. **Lower is better**: the
#' normalisation is decreasing (see [normalize_indicator()]). A4 is not
#' changed: A6 is a separate indicator of the same family.
#' Source-conditional: without the raster, A6 is `NA` with its status.
#'
#' @param units sf polygon layer (spatial units / UGF), any CRS (transformed
#'   to the CRS of the raster).
#' @param layers Optional `nemeton_layers`; a raster named
#'   `microclimat_pente` is read there when `pente` is `NULL`
#'   ([nemeton_compute()] does this).
#' @param pente The raster, one of: the `SpatRaster` returned by
#'   [microclimat_pente()] (layer `log_pente`, and `classe`); a raster of
#'   structure metrics (layers `Hmax`, `PAI`, `VCI`), from which
#'   [microclimat_pente()] is called with `coefs`; or a file path to either.
#'   `NULL`: A6 is `NA`, status `skipped_no_pente`.
#' @param coefs Coefficient set (default [microclimat_coefs()], `"blois_2023"`).
#'   Its name is written in each result (traceability, brief 4.3). When `pente`
#'   is already a slope raster, pass the set that was used to compute it:
#'   the package cannot read it back from the raster. The class bounds
#'   (`coefs$seuil_classe`) are used if the raster has no `classe` layer.
#'
#' @return `units` with
#'   \describe{
#'     \item{A6}{mean log(slope) over the unit (rounded to 4 decimals).}
#'     \item{a6_status}{`calculated`, `skipped_no_pente` or
#'       `skipped_no_coverage` (no valid cell in the unit).}
#'     \item{a6_part_plus_frais, a6_part_couple, a6_part_plus_chaud}{shares of
#'       the valid surface of the unit in the three classes (sum to 1).}
#'     \item{a6_jeu}{name of the coefficient set; also the attribute
#'       `microclimat_jeu` of the result.}
#'   }
#'
#' @section Lifecycle:
#' Experimental. The coefficients of `"blois_2023"` are specific to the Blois
#' forest: two forests computed with different sets must not be compared
#' without reading `a6_jeu`.
#'
#' @seealso [microclimat_pente()], [indicateur_b6_refuge_microclimatique()],
#'   [indicateur_a4_tamponnement()]
#' @export
#' @examples
#' r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0,
#'                  ymax = 20, crs = "EPSG:2154")
#' m <- c(r, r, r)
#' names(m) <- c("Hmax", "PAI", "VCI")
#' terra::values(m) <- cbind(c(30, 30, 2.6, 2.6), c(5, 5, 0.04, 0.04),
#'                           c(0.85, 0.85, 0, 0))
#' units <- sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_polygon(list(
#'   rbind(c(0, 0), c(20, 0), c(20, 20), c(0, 20), c(0, 0)))), crs = 2154))
#' indicateur_a6_pouvoir_tampon(units, pente = m)$A6
indicateur_a6_pouvoir_tampon <- function(units, layers = NULL, pente = NULL,
                                         coefs = microclimat_coefs()) {
  if (!inherits(units, "sf")) cli::cli_abort("units must be an sf object")
  n <- nrow(units)
  sortie <- function(valeur, statut, parts = matrix(NA_real_, n, 3)) {
    units$A6 <- as.numeric(valeur)
    units$a6_status <- rep_len(as.character(statut), n)
    units$a6_part_plus_frais <- parts[, 1]
    units$a6_part_couple <- parts[, 2]
    units$a6_part_plus_chaud <- parts[, 3]
    units$a6_jeu <- rep_len(coefs$jeu, n)
    attr(units, "microclimat_jeu") <- coefs$jeu
    units
  }
  if (is.null(pente)) pente <- resolve_raster_layer(layers, "microclimat_pente")
  if (is.null(pente)) {
    cli::cli_alert_info("A6: no microclimate slope raster, returning NA (no measurement made)")
    return(sortie(NA_real_, "skipped_no_pente"))
  }
  if (n == 0L) return(sortie(numeric(0), character(0)))

  rs <- .mc_pente_couches(pente, coefs)
  u <- .mc_unites(units, rs$log_pente)
  stk <- c(rs$log_pente, rs$classe == 1, rs$classe == 2, rs$classe == 3)
  names(stk) <- c("lp", "c1", "c2", "c3")
  res <- exactextractr::exact_extract(
    stk, u, progress = FALSE, summarize_df = TRUE,
    fun = function(df, ...) {
      ok <- !is.na(df$lp) & df$coverage_fraction > 0
      w <- df$coverage_fraction[ok]
      if (!length(w) || sum(w) == 0) {
        return(data.frame(lp = NA_real_, c1 = NA_real_, c2 = NA_real_, c3 = NA_real_))
      }
      data.frame(lp = sum(df$lp[ok] * w) / sum(w),
                 c1 = sum(df$c1[ok] * w) / sum(w),
                 c2 = sum(df$c2[ok] * w) / sum(w),
                 c3 = sum(df$c3[ok] * w) / sum(w))
    })
  res <- as.data.frame(res)
  ok <- !is.na(res$lp)
  sortie(ifelse(ok, round(res$lp, 4), NA_real_),
         ifelse(ok, "calculated", "skipped_no_coverage"),
         parts = cbind(res$c1, res$c2, res$c3))
}

#' B6: Microclimatic refuge, area of cool patches of a minimal size
#'
#' Share (0-1) of the valid surface of each unit lying in continuous patches
#' of the class \emph{plus frais} of [microclimat_pente()] whose total area
#' reaches a minimum. The area in ha is kept in `b6_surface_ha`. **Larger is better** (see [normalize_indicator()]). Patches are
#' found on the whole raster supplied, so a patch crossing the limit between
#' two units is one patch; each unit counts the part of it inside the unit.
#' Source-conditional: without the raster, B6 is `NA` with its status.
#'
#' @inheritParams indicateur_a6_pouvoir_tampon
#' @param surface_min_ha Numeric. Minimum area (ha) of a patch to count as a
#'   refuge. Default 0.5. **Provisional**: no published convention for the
#'   minimum size of a microclimatic refuge was found; 0.5 ha is the minimum
#'   area of the FAO definition of a forest (FAO, Global Forest Resources
#'   Assessment), used here by analogy only. To be set with a forester.
#' @param directions `8` (default, cells touching by a corner are in the same
#'   patch) or `4` (edges only). Provisional, same remark.
#'
#' @return `units` with
#'   \describe{
#'     \item{B6}{share (0-1) of the valid surface of the unit inside refuge
#'       patches (rounded to 4 decimals); 0 when the unit has valid cells but
#'       no refuge. Normalised as share x 100.}
#'     \item{b6_surface_ha}{area (ha) of the unit inside refuge patches.}
#'     \item{b6_status}{`calculated`, `skipped_no_pente` or
#'       `skipped_no_coverage`.}
#'     \item{b6_surface_min_ha, b6_directions}{the parameters used.}
#'     \item{b6_jeu}{name of the coefficient set (traceability); also the
#'       attribute `microclimat_jeu`.}
#'   }
#'
#' @section Lifecycle:
#' Experimental. B6 is a share, so units of different sizes are comparable;
#' `b6_surface_ha` gives the absolute area.
#'
#' @seealso [microclimat_pente()], [indicateur_a6_pouvoir_tampon()]
#' @export
#' @examples
#' r <- terra::rast(nrows = 4, ncols = 4, xmin = 0, xmax = 400, ymin = 0,
#'                  ymax = 400, crs = "EPSG:2154")
#' m <- c(r, r, r)
#' names(m) <- c("Hmax", "PAI", "VCI")
#' terra::values(m) <- cbind(rep(30, 16), rep(5, 16), rep(0.85, 16))
#' units <- sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_polygon(list(
#'   rbind(c(0, 0), c(400, 0), c(400, 400), c(0, 400), c(0, 0)))), crs = 2154))
#' indicateur_b6_refuge_microclimatique(units, pente = m, surface_min_ha = 1)$B6
indicateur_b6_refuge_microclimatique <- function(units, layers = NULL,
                                                 pente = NULL,
                                                 coefs = microclimat_coefs(),
                                                 surface_min_ha = 0.5,
                                                 directions = 8) {
  if (!inherits(units, "sf")) cli::cli_abort("units must be an sf object")
  if (!is.numeric(surface_min_ha) || length(surface_min_ha) != 1L ||
      is.na(surface_min_ha) || surface_min_ha < 0) {
    cli::cli_abort("{.arg surface_min_ha} must be one non-negative number.")
  }
  if (!directions %in% c(4, 8)) cli::cli_abort("{.arg directions} must be 4 or 8.")
  n <- nrow(units)
  sortie <- function(valeur, statut, ha = rep(NA_real_, n)) {
    units$B6 <- as.numeric(valeur)
    units$b6_status <- rep_len(as.character(statut), n)
    units$b6_surface_ha <- as.numeric(ha)
    units$b6_surface_min_ha <- rep_len(surface_min_ha, n)
    units$b6_directions <- rep_len(as.integer(directions), n)
    units$b6_jeu <- rep_len(coefs$jeu, n)
    attr(units, "microclimat_jeu") <- coefs$jeu
    units
  }
  if (is.null(pente)) pente <- resolve_raster_layer(layers, "microclimat_pente")
  if (is.null(pente)) {
    cli::cli_alert_info("B6: no microclimate slope raster, returning NA (no measurement made)")
    return(sortie(NA_real_, "skipped_no_pente"))
  }
  if (n == 0L) return(sortie(numeric(0), character(0)))

  rs <- .mc_pente_couches(pente, coefs)
  u <- .mc_unites(units, rs$log_pente)
  valide <- !is.na(rs$log_pente)
  frais <- terra::ifel(rs$classe == 1, 1, NA)
  pat <- terra::patches(frais, directions = directions, zeroAsNA = TRUE)
  ha <- terra::cellSize(rs$log_pente, unit = "ha", transform = FALSE)
  surf <- terra::zonal(ha, pat, fun = "sum", na.rm = TRUE)
  ids <- surf[[1]][surf[[2]] >= surface_min_ha - 1e-9]
  refuge <- if (length(ids)) {
    terra::classify(pat, cbind(ids, 1), others = 0)
  } else {
    terra::ifel(valide, 0, NA)
  }
  refuge <- terra::ifel(valide, terra::as.int(refuge), NA)
  stk <- c(refuge, valide)
  names(stk) <- c("refuge", "valide")
  res <- exactextractr::exact_extract(
    stk, u, progress = FALSE, summarize_df = TRUE, coverage_area = TRUE,
    fun = function(df, ...) {
      ok <- !is.na(df$valide) & df$valide == 1 & df$coverage_area > 0
      if (!any(ok)) return(data.frame(ha = NA_real_, part = NA_real_))
      a <- df$coverage_area[ok]
      data.frame(ha = sum(df$refuge[ok] * a) / 1e4,
                 part = sum(df$refuge[ok] * a) / sum(a))
    })
  res <- as.data.frame(res)
  ok <- !is.na(res$ha)
  sortie(ifelse(ok, round(res$part, 4), NA_real_),
         ifelse(ok, "calculated", "skipped_no_coverage"),
         ha = ifelse(ok, round(res$ha, 4), NA_real_))
}

# Couches log_pente et classe (codes 1, 2, 3) depuis l'entree `pente` :
# raster de microclimat_pente(), raster de metriques (Hmax/PAI/VCI) ou chemin.
.mc_pente_couches <- function(pente, coefs) {
  if (is.character(pente)) pente <- terra::rast(pente)
  if (!inherits(pente, "SpatRaster")) {
    cli::cli_abort("{.arg pente} must be a {.cls SpatRaster} or a file path.")
  }
  nm <- tolower(names(pente))
  if (!"log_pente" %in% nm) {
    if (!"hmax" %in% nm && !terra::nlyr(pente) %in% c(1L, 3L)) {
      cli::cli_abort(c(
        "{.arg pente} needs a {.field log_pente} layer (from {.fn microclimat_pente}) or the metrics Hmax, PAI, VCI.",
        i = "Got layers {.val {names(pente)}}."))
    }
    pente <- microclimat_pente(pente, coefs)
    nm <- tolower(names(pente))
  }
  lp <- pente[[match("log_pente", nm)]]
  names(lp) <- "log_pente"
  if ("classe" %in% nm) {
    cl <- terra::as.int(pente[[match("classe", nm)]])
  } else {
    s <- coefs$seuil_classe
    cl <- terra::ifel(lp < -s, 1L, terra::ifel(lp > s, 3L, 2L))
  }
  names(cl) <- "classe"
  list(log_pente = lp, classe = cl)
}

# Unites dans le CRS du raster (ordre x, y conserve par sf).
.mc_unites <- function(units, r) {
  crs_r <- terra::crs(r)
  if (!nzchar(crs_r)) return(units)
  sf::st_transform(sf::st_geometry(units), sf::st_crs(crs_r))
}
