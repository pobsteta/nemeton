# ============================================================
# houppiers.R — crown segmentation on a Canopy Height Model
# ------------------------------------------------------------
# Produces the `houppier` layer of the Marculus GeoPackage: one polygon per
# tree crown, carrying the apex height, so that a stem marked in the field
# gets its height pre-filled by a point-in-polygon on the GNSS position.
#
# The contract is set downstream (`marculus/docs/specs/couche-houppier-mnh.md`)
# and three of its rules shape the code rather than the documentation:
#
#   * heights outside 1-70 m are REJECTED by the phone, so they are not
#     produced here — an empty crown scoring 0 m would silently write nothing
#     into a marking log;
#   * overlapping crowns are FINE — the phone keeps the tallest, the one whose
#     apex physically dominates the operator. The segmentation therefore does
#     not have to partition space, and no gap-filling is attempted: a position
#     inside no crown (gap, stand edge, suppressed stem) writes nothing rather
#     than guessing the neighbouring tree;
#   * the layer must be named `houppier` by the caller — that name is a
#     contract, not a convention.
# ============================================================


# Square aggregation factor bounding a raster under `max_cells`. Same idiom as
# `.eobs_ds_agg_factor()`; kept separate because THIS one aggregates by max.
.houppier_agg_factor <- function(r, resolution, max_cells) {
  res_in <- mean(terra::res(r))
  fac <- if (is.finite(resolution) && resolution > res_in) {
    max(1L, as.integer(round(resolution / res_in)))
  } else {
    1L
  }
  nc <- terra::ncell(r) / fac^2
  if (is.finite(max_cells) && max_cells > 0 && nc > max_cells) {
    fac <- max(fac, as.integer(ceiling(sqrt(terra::ncell(r) / max_cells))))
  }
  fac
}


# Garde-fou « CHM degenere », porte ici depuis `synthetic_inventory.R` (v0.109.0).
#
# Pourquoi il manquait, et pourquoi ca compte. Un CHM mort ne fait pas echouer la
# segmentation : il rend simplement zero houppier. Une clairiere legitime et une
# prediction Open-Canopy en panne produisaient donc LE MEME OBJET VIDE, sans un
# mot. Mesure sur le projet Fordead : `chm_predicted_0_2m.tif` plafonne a
# 0,1879 m sur ses 292 millions de cellules, et `segment_houppiers()` rendait
# `0 houppiers` sans rien signaler.
#
# C'est la confusion « 0 n'est pas NA » soldee ailleurs en v0.186/v0.187.
#
# La regle est celle de `synthetic_inventory.R` transposee au raster, mais
# RESSERREE sur un point : la version d'origine exige un maximum « sous le
# plancher », ce qui signale aussi un gaulis uniforme a 4 m sous un plancher de
# 5 m -- un peuplement parfaitement legitime, pas un CHM mort. Le CHM mesure sur
# Fordead plafonne a 0,19 m, soit TROIS ORDRES DE GRANDEUR sous le plancher.
#
# On exige donc un maximum quasi nul : `max_frac` fois le plancher (0,5 m pour
# un plancher de 5 m). Une coupe rase reelle la declenche encore -- c'est voulu,
# le message invite a verifier et « zero houppier » reste alors la bonne reponse.
.houppier_chm_degenere <- function(chm, hmin, suspect_frac = 0.95,
                                   max_frac = 0.1) {
  vide <- list(suspect = FALSE, frac_low = NA_real_, chm_max = NA_real_)
  if (is.null(chm)) return(vide)
  chm_max <- suppressWarnings(
    as.numeric(terra::global(chm, "max", na.rm = TRUE)[1L, 1L]))
  if (!is.finite(chm_max)) return(vide)
  n_ok <- suppressWarnings(
    as.numeric(terra::global(!is.na(chm), "sum", na.rm = TRUE)[1L, 1L]))
  if (!is.finite(n_ok) || n_ok <= 0) return(vide)
  n_low <- suppressWarnings(
    as.numeric(terra::global(chm < hmin, "sum", na.rm = TRUE)[1L, 1L]))
  frac_low <- if (is.finite(n_low)) n_low / n_ok else NA_real_

  suspect <- isTRUE(frac_low >= suspect_frac) && chm_max < hmin * max_frac
  if (suspect) {
    cli::cli_warn(c(
      "!" = "CHM appears degenerate: {round(100 * frac_low)}% of valid cells are \\
             below {hmin} m and the CHM maximum is only {round(chm_max, 3)} m \\
             \u2014 {round(100 * max_frac)}% of that floor or less.",
      "i" = "An all-zero or failed height prediction returns the SAME empty crown \\
             layer as a genuine clearing \u2014 hence this warning.",
      "i" = "Check the height model before reading {.val 0 crowns} as {.val no trees}."
    ))
  }
  list(suspect = suspect, frac_low = frac_low, chm_max = chm_max)
}


# Estampille le verdict sur la sortie, quelle qu'elle soit (vide comprise) :
# c'est le cas VIDE qui a le plus besoin de porter le diagnostic.
.houppier_flag <- function(x, degenere) {
  attr(x, "chm_suspect") <- isTRUE(degenere$suspect)
  if (isTRUE(degenere$suspect)) {
    attr(x, "chm_max") <- degenere$chm_max
    attr(x, "chm_frac_low") <- degenere$frac_low
  }
  x
}


#' Segment tree crowns on a Canopy Height Model
#'
#' @description
#' Delineates individual tree crowns from a CHM and returns one polygon per
#' crown with its apex height. This is the `houppier` layer consumed by the
#' Marculus marking application, where a stem's height is pre-filled by a
#' point-in-polygon on the GNSS position.
#'
#' @details
#' **Working resolution is decided here, not by the caller.** A crown is 3 to
#' 10 m across; segmenting a 0.20 m CHM neither adds silvicultural information
#' nor fits in memory — the Couchey CHM is 418 million cells. The CHM is
#' therefore aggregated to `resolution` (default 0.5 m) before anything else,
#' which divides the cost by 6 to 25, and further if the result would still
#' exceed `max_cells`.
#'
#' The aggregation uses **`max`, not `mean`**: the apexes are precisely what
#' local-maximum detection looks for, and a smoothing statistic would flatten
#' them away. This costs a slight upward bias on `h_max` (the tallest cell of
#' each aggregate wins) — deliberate, and preferable to losing a tree.
#'
#' Heights are read back with a zonal statistic on the raster
#' ([terra::zonal()]), never with a global `values()` or `extract()`: the same
#' innocent-looking call cost a 3 h 20 pipeline run on 2026-08-22.
#'
#' Crowns may overlap, and that is not a defect — see the file header.
#'
#' @param chm Canopy Height Model: a `SpatRaster` or a path readable by
#'   [terra::rast()]. Heights in **metres**, in a projected CRS.
#' @param aoi Optional `sf`/`sfc` clipping extent (typically the stand being
#'   marked). Reprojected to the CHM's CRS, then used to crop **and** mask.
#'   Cropping first is what bounds the memory of everything below.
#' @param ws Local-maximum search window, in metres. Roughly the crown radius
#'   of the dominant trees: too small splits a crown into several, too large
#'   merges neighbours.
#' @param hmin Minimum apex height, in metres. Below it, no tree is located.
#' @param algorithme `"dalponte"` (default), `"silva"`, `"watershed"` or
#'   `"lsms"`. The first two grow regions from located apexes; `"watershed"`
#'   ignores them and floods the inverted surface; `"lsms"` segments the
#'   orthophoto `image` by Large-Scale Mean-Shift, with no LiDAR and no
#'   external tool needed (see `moteur_lsms` and the LSMS section).
#' @param emprise How `aoi` is honoured. `"intersecte"` (default) segments on
#'   the AOI grown by `marge_m`, then keeps **whole** every crown that meets the
#'   AOI: a tree on the boundary is a tree, not a fraction of one. `"decoupe"`
#'   lets the AOI cut the raster, so boundary crowns are truncated — measured on
#'   Couchey, 4.7% of them, losing 29% of their area and 1.6 m of height.
#'   Use it only when a strict geometric clip is what you want.
#' @param marge_m Metres by which the AOI is grown before segmentation, so a
#'   crown standing on the boundary is complete. `NULL` (default) means
#'   `3 * ws`. Ignored when `emprise = "decoupe"`.
#' @param resolution Working resolution in metres (default `0.5`). Ignored when
#'   the CHM is already coarser.
#' @param max_cells Backstop cell cap for the working raster (default `2e7`).
#'   A CHM that is still too large after `resolution` is aggregated further.
#'   Not used by `algorithme = "lsms"`.
#' @param h_range Admissible apex heights, in metres (default `c(1, 70)`).
#'   Crowns outside are dropped rather than shipped — the phone rejects them.
#' @param image Orthophoto (IRC or RGB) as a `SpatRaster` or a path.
#'   **Required** by `algorithme = "lsms"`, which segments an image and not
#'   the CHM. Ignored by the other algorithms.
#' @param usage LSMS only. `"martelage"` (default) **requires** a CHM and
#'   fills `h_max` by a zonal max, as the CHM route does; without a CHM it
#'   refuses, because Marculus ignores any feature lacking a readable height
#'   -- silently. `"couvert"` owns up to producing no height at all: crown
#'   area, stem density, canopy closure, and **no `h_max` column** (absent,
#'   not `NA`, so no consumer reads it as a missing measurement).
#' @param lsms LSMS only. Named list overriding `spatialr`, `ranger`,
#'   `minsize` and `tuile`, the tile side in pixels of the native engines
#'   (default 2000; it bounds memory and never changes the result). All are
#'   counted in **pixels**: rescale them with `resolution_image`. The defaults (`15 / 20 / 700`) are calibrated against the CHM
#'   route on the same window -- 7.88 m median equivalent diameter against
#'   8.04 m, a 2 percent gap (spec 051 section 3.3). They are *not* the OTB
#'   CookBook values, which over-segment by a factor of 15: at 2.4 m median
#'   diameter one segments crown facets, not trees. Calibration covers one
#'   stand type; a dense coppice will not want the same `spatialr`.
#' @param resolution_image LSMS only. Working resolution, in metres, for the
#'   image before segmentation. The single lever with an order-of-magnitude
#'   effect on cost: coarsening 0.20 m to 0.50 m multiplies the affordable
#'   area by about 6, at the cost of the spectral detail that justifies LSMS.
#' @param budget_s LSMS only. Compute budget in seconds (default 600). The job
#'   is estimated **before** segmenting and refused above the budget, with
#'   the pixel count that would fit. The estimate depends on the engine: the
#'   Rust core is far faster than OTB, the pure-R fallback far slower.
#' @param moteur_lsms LSMS only. `"rust"` is the native core, `"r"` its pure-R
#'   fallback (same labels, slow), `"otb"` an external Orfeo ToolBox found
#'   through `OTB_DIR`. `"auto"` (default) takes Rust when it is compiled (see
#'   [nemeton_rust_disponible()]), else OTB when installed, else R. The native
#'   engines take 1 to 8 bands, work by tiles, and skip the pixels outside the
#'   (grown) `aoi`. The number of Rust threads is the option `nemeton.lsms_fils` (default: all cores).
#'
#' @return An `sf` of POLYGON, one row per crown, with:
#'   \describe{
#'     \item{`houppier_id`}{integer, 1..n, ordered by decreasing `h_max`.}
#'     \item{`h_max`}{apex height in metres — the canonical Marculus name.}
#'     \item{`surface_m2`}{crown area in square metres.}
#'     \item{`x_sommet`, `y_sommet`}{apex position, in the CRS of the CHM
#'       (metres): the centre of the CHM cell holding `h_max`, inside the
#'       crown polygon. On equal heights, the first cell in raster order
#'       (northernmost, then westernmost) wins. With `usage = "couvert"`,
#'       present only when a `chm` is given (still no `h_max`); absent
#'       without a CHM, as there is no height to locate.}
#'   }
#'   Zero crowns yields a zero-row `sf` with those columns, not `NULL`: the
#'   caller writes an empty layer rather than a missing one.
#'
#' @section Crowns without LiDAR (LSMS):
#' `algorithme = "lsms", usage = "couvert"` needs only an orthophoto, typically
#' the 0.20 m IGN IRC. The native engines port `LargeScaleMeanShift` of Orfeo
#' ToolBox 9.1.1 (CNES, Apache-2.0; Michel et al. 2015,
#' \doi{10.1109/TGRS.2014.2330857}): smoothing, segmentation at half the radii,
#' merging of regions under `minsize`.
#'
#' **Mean-shift returns regions of homogeneous colour, not trees.** Shadows
#' come out as regions of their own and a crown may be split. Over a whole
#' forest (517 ha, 50 stands), with default settings, 3.2 percent of the crowns
#' drawn from the LiDAR HD CHM were matched (IoU above 0.5), against 2.0 percent
#' for the same regions shifted at random. The number of regions per hectare is
#' set by `minsize`, not by the stand: do **not** read it as a stem density, nor
#' the total area as a canopy cover (open ground is segmented too). See spec 051
#' section 11. An orthophoto and a LiDAR CHM can also be metres apart, which
#' `usage = "martelage"` does not correct.
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @examples
#' \dontrun{
#' # Without LiDAR: outlines from the IRC orthophoto alone, no height
#' regions <- segment_houppiers(
#'   image = "irc_0_2m.tif", aoi = ugf, algorithme = "lsms", usage = "couvert"
#' )
#'
#' crowns <- segment_houppiers(
#'   "cache/layers/opencanopy/chm_predicted_0_2m.tif",
#'   aoi = ugf, ws = 5, hmin = 5
#' )
#' sf::st_write(crowns, "marculus.gpkg", layer = "houppier", append = FALSE)
#' }
#'
#' @seealso [extract_h_dom()] for the stand-level dominant height, which
#'   answers a different question on the same raster.
#' @export
segment_houppiers <- function(chm        = NULL,
                              aoi        = NULL,
                              ws         = 5,
                              hmin       = 5,
                              algorithme = c("dalponte", "silva", "watershed",
                                             "lsms"),
                              emprise    = c("intersecte", "decoupe"),
                              marge_m    = NULL,
                              resolution = 0.5,
                              max_cells  = 2e7,
                              h_range    = c(1, 70),
                              image      = NULL,
                              usage      = c("martelage", "couvert"),
                              lsms       = list(),
                              resolution_image = NULL,
                              budget_s   = 600,
                              moteur_lsms = c("auto", "rust", "r", "otb")) {
  algorithme <- match.arg(algorithme)
  moteur_lsms <- match.arg(moteur_lsms)
  emprise    <- match.arg(emprise)
  usage      <- match.arg(usage)

  # `usage` ne concerne que LSMS : la voie CHM produit toujours une hauteur,
  # c'est son objet. Le dire plutot que de l'ignorer en silence.
  if (!identical(algorithme, "lsms") && !identical(usage, "martelage")) {
    cli::cli_abort(c(
      "{.arg usage} only applies to {.code algorithme = \"lsms\"}.",
      i = "The CHM route always measures a height \u2014 that is what it is for."
    ))
  }
  if (identical(algorithme, "lsms")) {
    lsms <- utils::modifyList(.LSMS_DEFAUTS, if (is.null(lsms)) list() else lsms)
    if (is.null(image)) {
      cli::cli_abort(c(
        "{.code algorithme = \"lsms\"} segments an IMAGE, not the CHM.",
        i = "Pass {.arg image}: an orthophoto (IRC or RGB) covering the {.arg aoi}."
      ))
    }
    # D2 \u2014 deux usages separes, aucun entre-deux silencieux. Sans CHM il n'y a
    # pas de hauteur, et une couche sans hauteur est ignoree SANS UN MOT par
    # Marculus : la refuser vaut mieux que la livrer.
    if (identical(usage, "martelage") && is.null(chm)) {
      cli::cli_abort(c(
        "{.code usage = \"martelage\"} requires a CHM: LSMS delineates, it does not measure height.",
        i = "Marculus ignores any feature without a readable height, silently.",
        i = "Pass {.arg chm}, or use {.code usage = \"couvert\"} \u2014 which owns up to producing none."
      ))
    }
  } else if (is.null(chm)) {
    cli::cli_abort("{.arg chm} is required for {.code algorithme = \"{algorithme}\"}.")
  }
  if (is.null(marge_m)) marge_m <- 3 * ws
  if (!is.numeric(marge_m) || length(marge_m) != 1L || !is.finite(marge_m) ||
      marge_m < 0) {
    cli::cli_abort("{.arg marge_m} must be a single non-negative number of metres.")
  }

  if (!identical(algorithme, "lsms") && !requireNamespace("lidR", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.pkg lidR} is required to segment crowns on a CHM.",
      i = "Install it: {.code install.packages('lidR')}."
    ))
  }
  if (!is.numeric(ws) || length(ws) != 1L || !is.finite(ws) || ws <= 0) {
    cli::cli_abort("{.arg ws} must be a single positive number of metres.")
  }
  if (!is.numeric(hmin) || length(hmin) != 1L || !is.finite(hmin)) {
    cli::cli_abort("{.arg hmin} must be a single number of metres.")
  }
  if (!is.numeric(h_range) || length(h_range) != 2L || h_range[1] >= h_range[2]) {
    cli::cli_abort("{.arg h_range} must be two increasing numbers, in metres.")
  }

  if (!is.null(chm)) {
    if (is.character(chm)) {
      if (!file.exists(chm)) cli::cli_abort("CHM not found: {.path {chm}}.")
      chm <- terra::rast(chm)
    }
    if (!inherits(chm, "SpatRaster")) {
      cli::cli_abort("{.arg chm} must be a {.cls SpatRaster} or a path to one.")
    }
    if (terra::nlyr(chm) > 1L) chm <- chm[[1L]]
  }

  # Re-stamp a degenerate WKT with its authority code. The Couchey CHM carries
  # the NAME "EPSG:2154" but no authority, so `sf::st_crs(x)$epsg` reads NA and
  # the GeoPackage would ship a CRS the phone cannot match to a known system.
  # Same class of defect as the cached WMS/LiDAR rasters — recoverable, and
  # cheaper to fix here than to explain downstream.
  if (!is.null(chm)) {
    chm <- .normalize_crs(chm)

    # `ws` and `hmin` are metres; a geographic CRS would silently read them as
    # degrees and locate one tree per stand.
    if (isTRUE(terra::is.lonlat(chm))) {
      cli::cli_abort(c(
        "The CHM is in a geographic CRS (degrees).",
        i = "{.arg ws} and {.arg hmin} are metres \u2014 reproject to a metric CRS first."
      ))
    }
  }

  # LSMS a sa propre geometrie de travail : il segmente l'IMAGE, pas le CHM.
  # L'AOI est donc interpretee ici (meme semantique `intersecte`/`decoupe`) puis
  # passee telle quelle, sans toucher au CHM qui ne sert plus qu'a la hauteur.
  if (identical(algorithme, "lsms")) {
    aoi_sel <- NULL
    aoi_v   <- NULL
    if (!is.null(aoi)) {
      # Sans CHM, le CRS de reference est celui de l'image : l'AOI y est
      # reprojetee AVANT le tampon `marge_m` (metres) et le test d'intersection.
      ref <- if (!is.null(chm)) {
        terra::crs(chm)
      } else if (inherits(image, "SpatRaster")) {
        terra::crs(.normalize_crs(image))
      } else if (is.character(image) && length(image) == 1L && file.exists(image)) {
        terra::crs(.normalize_crs(terra::rast(image)))
      } else {
        NULL
      }
      if (!is.null(ref) && !nzchar(ref)) ref <- NULL
      aoi_sf <- sf::st_as_sf(aoi)
      if (!is.null(ref)) aoi_sf <- sf::st_transform(aoi_sf, ref)
      if (identical(emprise, "intersecte")) {
        aoi_sel <- aoi_sf
        aoi_v   <- terra::vect(sf::st_buffer(aoi_sf, marge_m))
      } else {
        aoi_v <- terra::vect(aoi_sf)
      }
    }
    return(.houppier_lsms(chm, image, aoi_sel, aoi_v, usage, lsms,
                          resolution_image, budget_s, h_range,
                          .lsms_moteur(moteur_lsms)))
  }

  # 1. Clip FIRST. Everything below is sized by what survives here.
  #
  # Two ways to honour an `aoi`, and they are NOT interchangeable:
  #   * "decoupe"    — the AOI cuts the raster, so a crown straddling the edge
  #                    is cut with it. Measured on Couchey: 1 047 crowns (4.7 %)
  #                    touch the boundary, with a median area of 75 m² against
  #                    106 m² inside and a median `h_max` of 16.1 m against
  #                    17.7 m. A cut crown is a *smaller* crown AND a *shorter*
  #                    one — its apex may well be on the other side.
  #   * "intersecte" — segment on the AOI GROWN by `marge_m`, then KEEP WHOLE
  #                    every crown that meets the AOI. A tree on the boundary is
  #                    a tree, not a fraction of one, and the stem marked under
  #                    it deserves its real height.
  aoi_sel <- NULL
  if (!is.null(aoi)) {
    aoi_sf <- sf::st_transform(sf::st_as_sf(aoi), terra::crs(chm))
    aoi_v  <- terra::vect(aoi_sf)
    # Check the overlap BEFORE cropping: `terra::crop()` aborts on disjoint
    # extents with "[crop] extents do not overlap", which names neither the
    # argument at fault nor what the caller should do about it.
    if (!terra::relate(terra::ext(chm), terra::ext(aoi_v), "intersects")) {
      cli::cli_abort(c(
        "The {.arg aoi} does not intersect the CHM.",
        i = "Check they describe the same site: the CHM covers {.val {as.character(terra::ext(chm))}}."
      ))
    }
    if (identical(emprise, "intersecte")) {
      aoi_sel <- aoi_sf                      # kept for the final selection
      aoi_v   <- terra::vect(sf::st_buffer(aoi_sf, marge_m))
    }
    chm <- terra::crop(chm, aoi_v, mask = TRUE)
    if (terra::ncell(chm) == 0L) {
      cli::cli_abort("The {.arg aoi} does not intersect the CHM.")
    }
  }

  # 2. Working resolution — by max, to keep the apexes (see @details).
  fac <- .houppier_agg_factor(chm, resolution, max_cells)
  if (fac > 1L) {
    chm <- terra::aggregate(chm, fact = fac, fun = "max", na.rm = TRUE)
  }

  # 2ter. Le CHM est-il exploitable ? Verdict AVANT la segmentation, sur le CHM
  # effectivement utilise (rogne puis agrege), et estampille sur la sortie.
  degenere <- .houppier_chm_degenere(chm, hmin)

  # 2bis. lidR ne segmente QUE depuis la memoire.
  #
  #   dalponte2016() : if (raster_is_proxy(chm) & missing(bbox))
  #                      stop("Cannot segment the trees from a raster stored on disk...")
  #
  # C'est la cause reelle des echecs poursuivis par deux rapports (2026-08-23
  # et 2026-08-26), et elle explique pourquoi ils paraissaient capricieux :
  # `terra::aggregate()` rend son resultat EN MEMOIRE, si bien que tout raster
  # assez fin pour etre agrege passait, et qu'un raster deja a la bonne
  # resolution — facteur 1, donc pas d'agregation — restait sur disque et
  # echouait. Une dalle LiDAR HD de 4 M cellules echouait la ou un MNH de
  # 11,9 M reussissait : ce n'etait pas une question de taille.
  #
  # Le cout est deja borne par `max_cells` : a 2e7, ~160 Mo, du meme ordre que
  # ce que `locate_trees()` alloue ensuite.
  if (!terra::inMemory(chm)) {
    terra::set.values(chm)
  }

  # 3. Apexes, then crowns around them.
  #
  # v0.200.0 — lidR ne recoit PAS le SpatRaster, mais sa copie `stars`.
  # `dalponte2016()`, `silva2016()` et `watershed()` passent le CHM par
  # `convert_ondisk_spatraster_into_serializable_raster_if_necessary()`, qui le
  # convertit en `raster::raster()` des qu'un plan `future` a >= 2 workers est
  # actif — ce que l'app pose pour ses calculs. Le CRS du CHM devient alors une
  # chaine PROJ4 (`+proj=lcc ... +towgs84=0,...`) que `sf` ne juge pas
  # equivalente au WKT EPSG:2154 des sommets, et `crop_special_its()` meurt sur
  # « st_crs(x) == st_crs(y) is not TRUE » (brief app 2026-09-23 : aucun
  # houppier depuis fin aout). D'ou un echec qui dependait de l'etat du
  # processus : plan sequentiel, succes ; plan multisession, echec. Cette
  # conversion ne vise que les SpatRaster : un `stars` la traverse intact, et
  # les sommets recoivent le MEME objet CRS que lui, sans rien laisser a
  # l'appreciation de `CPL_crs_equivalent()`. Le plan `future` de l'appelant
  # n'est pas touche (le changer arreterait ses workers en cours).
  st_chm  <- stars::st_as_stars(chm)
  crs_chm <- sf::st_crs(st_chm)
  seg <- if (identical(algorithme, "watershed")) {
    lidR::watershed(st_chm, th_tree = hmin)()
  } else {
    tops <- lidR::locate_trees(chm, lidR::lmf(ws = ws, hmin = hmin))
    if (is.null(tops) || nrow(tops) == 0L)
      return(.houppier_flag(.houppier_empty(chm), degenere))
    tops <- .houppier_aligner_crs(tops, crs_chm)
    if (identical(algorithme, "dalponte")) {
      lidR::dalponte2016(st_chm, tops, th_tree = hmin)()
    } else {
      lidR::silva2016(st_chm, tops, ID = "treeID")()
    }
  }
  seg <- .houppier_seg_terra(seg, chm)
  if (is.null(seg) || all(is.na(terra::minmax(seg)))) {
    return(.houppier_flag(.houppier_empty(chm), degenere))
  }

  # 4. Apex height per crown — zonal, never a global read.
  h <- terra::zonal(chm, seg, fun = "max", na.rm = TRUE)
  names(h) <- c("zone", "h_max")

  polys <- sf::st_as_sf(terra::as.polygons(seg, dissolve = TRUE))
  names(polys)[1L] <- "zone"
  polys <- merge(polys, h, by = "zone", all.x = TRUE)

  # 5. The downstream contract: nothing outside 1-70 m leaves this function.
  keep <- !is.na(polys$h_max) &
    polys$h_max >= h_range[1] & polys$h_max <= h_range[2]
  polys <- polys[keep, , drop = FALSE]
  if (nrow(polys) == 0L) return(.houppier_flag(.houppier_empty(chm), degenere))

  # 5b. Keep the crowns that MEET the AOI, whole. Selection, never clipping:
  # `st_filter()` returns the geometry untouched, `st_intersection()` would cut
  # it — which is the very thing this mode exists to avoid.
  if (!is.null(aoi_sel)) {
    polys <- sf::st_filter(polys, sf::st_union(sf::st_geometry(aoi_sel)),
                           .predicate = sf::st_intersects)
    if (nrow(polys) == 0L) return(.houppier_flag(.houppier_empty(chm), degenere))
  }

  polys <- polys[order(-polys$h_max), , drop = FALSE]
  sommets <- .houppier_sommets(polys, chm)
  out <- sf::st_sf(
    houppier_id = seq_len(nrow(polys)),
    h_max       = as.numeric(polys$h_max),
    surface_m2  = as.numeric(sf::st_area(polys)),
    x_sommet    = sommets$x,
    y_sommet    = sommets$y,
    geometry    = sf::st_geometry(polys)
  )
  sf::st_agr(out) <- "constant"
  .houppier_flag(out, degenere)
}


# v0.200.0 — donne aux sommets EXACTEMENT l'objet CRS du CHM transmis a lidR.
#
# Deux CRS « equivalents mais pas identiques » ne passent le `==` de `sf` que
# si `CPL_crs_equivalent()` (GDAL) le confirme, dans un `try()` qui rend FALSE
# a la moindre erreur : un succes qui depend de l'etat du processus. On retire
# la question en rendant les deux objets identiques. Un CRS absent est repare ;
# un CRS dont le code EPSG CONTREDIT celui du CHM est une vraie anomalie, qu'on
# nomme au lieu de la masquer par une reaffectation.
.houppier_aligner_crs <- function(tops, crs_chm) {
  cur <- sf::st_crs(tops)
  if (!is.na(cur)) {
    e_tops <- suppressWarnings(cur$epsg)
    e_chm  <- suppressWarnings(crs_chm$epsg)
    if (!is.null(e_tops) && !is.null(e_chm) && !is.na(e_tops) &&
        !is.na(e_chm) && e_tops != e_chm) {
      cli::cli_abort(c(
        "Crown apexes came back in a different CRS than the CHM.",
        i = "CHM: EPSG:{e_chm}; apexes: EPSG:{e_tops}.",
        i = "This is a {.pkg lidR} anomaly, not a CHM defect \u2014 report it with the raster size."
      ))
    }
  }
  # Passer par NA evite l'avertissement « replacing crs does not reproject ».
  sf::st_crs(tops) <- NA
  sf::st_crs(tops) <- crs_chm
  tops
}

# v0.200.0 — ramene la segmentation lidR (un `stars`, puisqu'on lui a donne un
# `stars`) sur la grille exacte
# du CHM terra : les etapes suivantes (`terra::zonal()`, `as.polygons()`)
# exigent la meme geometrie. Les valeurs sont recopiees dans un clone du CHM
# plutot que de faire confiance a une conversion de classe : l'ordre des
# cellules de `stars` (x puis y, y descendant) est celui de terra.
.houppier_seg_terra <- function(seg, chm) {
  if (is.null(seg) || inherits(seg, "SpatRaster")) return(seg)
  if (!inherits(seg, "stars")) {
    cli::cli_abort("Unexpected segmentation class {.cls {class(seg)}} from {.pkg lidR}.")
  }
  vals <- as.vector(seg[[1L]])
  if (length(vals) != terra::ncell(chm)) {
    cli::cli_abort("lidR returned {length(vals)} cells for a CHM of {terra::ncell(chm)}.")
  }
  out <- terra::rast(chm)
  terra::values(out) <- vals
  names(out) <- "treeID"
  out
}


# Zero crowns is a legitimate answer (a clearing, a stand under `hmin`): give
# the caller the same columns so it writes an EMPTY layer, not a missing one.
.houppier_empty <- function(chm) {
  sf::st_sf(
    houppier_id = integer(0),
    h_max       = numeric(0),
    surface_m2  = numeric(0),
    x_sommet    = numeric(0),
    y_sommet    = numeric(0),
    geometry    = sf::st_sfc(crs = sf::st_crs(terra::crs(chm)))
  )
}


# Sommet de chaque houppier : centre de la cellule du CHM qui porte `h_max`
# (le maximum zonal), donc a l'interieur du polygone (terra::extract retient
# les cellules dont le centre est dans le polygone). Egalite de hauteur : la
# premiere cellule dans l'ordre du raster (la plus au nord, puis la plus a
# l'ouest). Un segment trop petit pour contenir un centre de cellule retombe
# sur un point garanti a l'interieur du polygone.
.houppier_sommets <- function(polys, chm) {
  n <- nrow(polys)
  x <- y <- rep(NA_real_, n)
  if (n) {
    ex <- terra::extract(chm, terra::vect(sf::st_transform(sf::st_geometry(polys),
                                                           terra::crs(chm))),
                         cells = TRUE, ID = TRUE)
    ex <- ex[!is.na(ex[[2L]]), , drop = FALSE]
    ex <- ex[order(ex$ID, -ex[[2L]], ex$cell), , drop = FALSE]
    ex <- ex[!duplicated(ex$ID), , drop = FALSE]
    xy <- terra::xyFromCell(chm, ex$cell)
    x[ex$ID] <- xy[, 1L]
    y[ex$ID] <- xy[, 2L]
    manque <- which(is.na(x))
    if (length(manque)) {
      pt <- sf::st_coordinates(suppressWarnings(
        sf::st_point_on_surface(sf::st_geometry(polys)[manque])))
      x[manque] <- pt[, 1L]
      y[manque] <- pt[, 2L]
    }
  }
  list(x = x, y = y)
}
