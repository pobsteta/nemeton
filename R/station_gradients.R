# Contrat `station-gradients-v1` et moyenne par UGF d'une carte de station
# (mission 310, ADR 0007 de nemetonplateforme).
#
# Porte generique : toute carte raster de station (sylvostation, typopeuplement,
# source externe) entre par le meme contrat JSON et la meme fonction de moyenne.
# Regime des versions identique a `deperis-v1` : `version_schema` entier, ajout
# facultatif sans changement de version, rupture -> v2, version inconnue refusee.
# La validation reutilise l'interpreteur JSON Schema interne de R/deperis.R.

.sg_versions_connues <- 1L

.sg_fichier_schema <- function() {
  chemin <- system.file("schemas", "station-gradients-v1.schema.json", package = "nemeton")
  if (!nzchar(chemin)) {
    cli::cli_abort("File {.file schemas/station-gradients-v1.schema.json} not found in the nemeton installation.")
  }
  chemin
}

.sg_cache <- new.env(parent = emptyenv())
.sg_schema <- function() {
  if (is.null(.sg_cache$schema)) {
    .sg_cache$schema <- jsonlite::parse_json(
      paste(readLines(.sg_fichier_schema(), encoding = "UTF-8", warn = FALSE), collapse = "\n"),
      simplifyVector = FALSE
    )
  }
  .sg_cache$schema
}

.sg_abort <- function(lignes, classe) {
  rlang::abort(paste(lignes, collapse = "\n"), class = c(classe, "nemeton_station_contrat"))
}

# Valide une liste (JSON lu sans simplification) ; rend la liste d'ecarts (texte).
.sg_ecarts <- function(contrat) {
  sch <- .sg_schema()
  err <- .dp_val(contrat, sch, sch)
  txt <- vapply(err, function(e) e[[2L]], character(1))
  txt <- sub("^ : ", "(racine) : ", txt)
  txt <- gsub("cle(s) absente(s)", "cl\u00e9(s) absente(s)", txt, fixed = TRUE)
  gsub("schema faux", "sch\u00e9ma faux", txt, fixed = TRUE)
}

#' Read and validate a `station-gradients-v1` contract
#'
#' Reads the JSON contract written next to a station map (GeoTIFF with named
#' bands, for example the `hydric` and `bioclim` gradients of sylvostation),
#' validates it against `inst/schemas/station-gradients-v1.schema.json` and
#' checks that every declared band exists in the GeoTIFF next to it. Errors are
#' written in French: missing field, unknown schema version, missing band,
#' `bioclim` without axis parameters.
#'
#' The versioning regime is the one of `deperis-v1`: `version_schema` is an
#' integer, an optional field may be added without changing the version, a
#' breaking change creates v2, and an unknown version is refused.
#'
#' `validation.accord_cle` is required but may be `null`, for a layer that has
#' no type key. `validation.accord_cle_raison` (non-empty text) is then
#' required. An absent field is refused: `null` must be written. When you
#' rewrite a contract with jsonlite, use `null = "null"`, otherwise `null` is
#' written as an empty object and refused.
#'
#' With a type key:
#' \preformatted{"accord_cle": {"valeur": 0.432, "critere": 0.7}}
#' Without a type key:
#' \preformatted{"accord_cle": null,
#' "accord_cle_raison": "La hauteur potentielle n'a pas de cle de types."}
#'
#' @param chemin Path to `station-gradients.json`.
#' @param tif Path to the GeoTIFF. `NULL` (default): the file named by the
#'   `fichier` field of the contract, or `gradients.tif`, in the same folder.
#'   `NA` skips the check of the bands.
#' The check of the grid (origin `xmin`/`ymax`, resolution, dimensions against
#' the GeoTIFF) tolerates half a cell.
#'
#' Unlike `deperis-v1`, whose reader accepts higher versions and ignores what
#' it does not know, an unknown `version_schema` is refused here: a v2 is a
#' breaking change, and a v1 reader must not read it.
#'
#' @return The contract, as a list of class `station_gradients`. With a `null`
#'   key agreement, `validation$accord_cle` is `NULL` (the element is kept in
#'   the list) and `validation$accord_cle_raison` holds the reason.
#'   Its `bandes` are kept as lists; use [moyenne_station_ugf()] with
#'   `contrat =` to carry `avant_traitement` into the result.
#' @export
valider_station_gradients <- function(chemin, tif = NULL) {
  if (!is.character(chemin) || length(chemin) != 1L || !file.exists(chemin)) {
    .sg_abort(paste0("Contrat introuvable : ", paste(chemin, collapse = ", ")), "nemeton_station_introuvable")
  }
  contrat <- tryCatch(
    jsonlite::read_json(chemin, simplifyVector = FALSE),
    error = function(e) .sg_abort(paste0("Contrat illisible (JSON invalide) : ", conditionMessage(e)), "nemeton_station_json")
  )
  if (!.dp_est_objet(contrat) || length(contrat) == 0L) {
    .sg_abort("Contrat illisible : un objet JSON est attendu.", "nemeton_station_json")
  }
  v <- contrat[["version_schema"]]
  if (is.null(v)) {
    .sg_abort("Champ manquant : version_schema.", "nemeton_station_champ")
  }
  if (!(is.numeric(v) && length(v) == 1L && v %in% .sg_versions_connues)) {
    .sg_abort(c(
      paste0("Version de contrat inconnue : version_schema = ", paste(unlist(v), collapse = ", "), "."),
      paste0("Versions connues : ", paste(.sg_versions_connues, collapse = ", "),
             ". Mettre nemeton \u00e0 jour, ou demander au producteur un contrat compatible.")
    ), "nemeton_station_version")
  }
  ecarts <- .sg_ecarts(contrat)
  if (length(ecarts)) {
    manque <- grepl("absente(s)", ecarts, fixed = TRUE)
    .sg_abort(c(
      paste0("Contrat station-gradients-v1 invalide (", length(ecarts), " \u00e9cart", if (length(ecarts) > 1L) "s", ") :"),
      paste0("- ", ecarts),
      if (any(grepl("accord_cle_raison", ecarts, fixed = TRUE))) {
        "Quand accord_cle est null, accord_cle_raison (texte non vide) doit dire pourquoi l'accord de cl\u00e9 manque."
      }
    ), if (any(manque)) "nemeton_station_champ" else "nemeton_station_invalide")
  }
  if (!isTRUE(is.na(tif))) {
    if (is.null(tif)) {
      tif <- file.path(dirname(chemin), .dp_ou(contrat[["fichier"]], "gradients.tif"))
    }
    if (!file.exists(tif)) {
      .sg_abort(paste0("GeoTIFF introuvable \u00e0 c\u00f4t\u00e9 du contrat : ", tif), "nemeton_station_tif")
    }
    r <- tryCatch(terra::rast(tif), error = function(e) {
      .sg_abort(paste0("GeoTIFF illisible : ", conditionMessage(e)), "nemeton_station_tif")
    })
    g <- contrat[["grille"]]
    ecart_grille <- c(
      if (!isTRUE(abs(terra::xmin(r) - g[["xmin"]]) <= g[["resolution_m"]] / 2)) paste0("xmin : contrat ", g[["xmin"]], ", GeoTIFF ", terra::xmin(r)),
      if (!isTRUE(abs(terra::ymax(r) - g[["ymax"]]) <= g[["resolution_m"]] / 2)) paste0("ymax : contrat ", g[["ymax"]], ", GeoTIFF ", terra::ymax(r)),
      if (!isTRUE(abs(terra::xres(r) - g[["resolution_m"]]) <= g[["resolution_m"]] / 2)) paste0("r\u00e9solution : contrat ", g[["resolution_m"]], ", GeoTIFF ", terra::xres(r)),
      if (!isTRUE(as.numeric(g[["nb_colonnes"]]) == terra::ncol(r))) paste0("nb_colonnes : contrat ", g[["nb_colonnes"]], ", GeoTIFF ", terra::ncol(r)),
      if (!isTRUE(as.numeric(g[["nb_lignes"]]) == terra::nrow(r))) paste0("nb_lignes : contrat ", g[["nb_lignes"]], ", GeoTIFF ", terra::nrow(r))
    )
    if (length(ecart_grille)) {
      .sg_abort(c("La grille du contrat ne concorde pas avec le GeoTIFF (tol\u00e9rance : une demi-cellule) :", paste0("- ", ecart_grille)),
                "nemeton_station_grille")
    }
    declarees <- vapply(contrat[["bandes"]], function(b) b[["nom"]], character(1))
    absentes <- setdiff(declarees, names(r))
    if (length(absentes)) {
      .sg_abort(c(
        paste0("Bande(s) d\u00e9clar\u00e9e(s) absente(s) du GeoTIFF : ", paste(absentes, collapse = ", "), "."),
        paste0("Bandes du GeoTIFF : ", paste(names(r), collapse = ", "), ".")
      ), "nemeton_station_bande")
    }
  }
  structure(contrat, class = c("station_gradients", "list"))
}

# avant_traitement par bande, depuis le contrat (vecteur nomme).
.sg_avant_traitement <- function(contrat) {
  b <- contrat[["bandes"]]
  stats::setNames(
    vapply(b, function(x) as.character(x[["avant_traitement"]]), character(1)),
    vapply(b, function(x) x[["nom"]], character(1))
  )
}

#' Mean of a station raster per management unit (UGF), with coverage
#'
#' Generic door for any station map with named bands (sylvostation gradients,
#' typopeuplement, external source). For each UGF and each band, returns the
#' mean over the covered cells, the coverage (share of the UGF area that
#' holds a value) and the number of cells.
#'
#' The UGF are reprojected to the CRS of the raster, never the other way round
#' (via the internal `safe_extract()`). Below `couverture_min` the mean is `NA`:
#' a value is never filled in. A UGF outside the raster extent gets `NA` and a
#' coverage of 0. A part of a UGF that falls outside the raster extent counts
#' as not covered. The mean is weighted by the fraction of each cell inside the
#' UGF.
#'
#' Bands whose `avant_traitement` is `"non"` in the contract are returned (for
#' display) but flagged `utilisable_covariable = FALSE`, so that the application
#' refuses them as covariates. Without `contrat`, `avant_traitement` is `NA`
#' and `utilisable_covariable` is `NA`. With a contract, a band of the raster
#' that the contract does not declare is flagged `FALSE`. `effet_gestion()` is not changed.
#'
#' @param ugf An `sf` object (any CRS).
#' @param raster A `SpatRaster` with named bands, or a path to a GeoTIFF.
#' @param contrat Optional contract read by [valider_station_gradients()].
#' @param couverture_min Minimal coverage, between 0 and 1 (default 0.5,
#'   provisional: decision 6 bis of ADR 0007).
#' @param id Optional name of the column of `ugf` that identifies a UGF.
#'   Default: the row number.
#' @return A long `data.frame`, one row per UGF and band: `ugf`, `bande`,
#'   `moyenne`, `couverture`, `n_cellules` (cells with a value),
#'   `avant_traitement`, `utilisable_covariable`.
#' @export
moyenne_station_ugf <- function(ugf, raster, contrat = NULL, couverture_min = 0.5, id = NULL) {
  if (!inherits(ugf, "sf")) cli::cli_abort("{.arg ugf} must be an {.cls sf} object.")
  if (!is.numeric(couverture_min) || length(couverture_min) != 1L || is.na(couverture_min) ||
        couverture_min < 0 || couverture_min > 1) {
    cli::cli_abort("{.arg couverture_min} must be a number between 0 and 1.")
  }
  if (is.na(sf::st_crs(ugf))) {
    .sg_abort("Les UGF n'ont pas de syst\u00e8me de coordonn\u00e9es (CRS) : impossible de les reprojeter vers celui du raster.", "nemeton_station_crs")
  }
  if (is.character(raster)) raster <- terra::rast(raster)
  if (!inherits(raster, "SpatRaster")) cli::cli_abort("{.arg raster} must be a {.cls SpatRaster} or a file path.")
  bandes <- names(raster)
  ids <- if (is.null(id)) seq_len(nrow(ugf)) else ugf[[id]]
  avant <- if (is.null(contrat)) NULL else .sg_avant_traitement(contrat)

  # part de chaque UGF qui tombe dans l'emprise du raster (UGF reprojetee, jamais l'inverse)
  crs_r <- sf::st_crs(terra::crs(raster))
  u <- as_pure_sf(ugf)
  if (!is.na(crs_r) && sf::st_crs(u) != crs_r) u <- sf::st_transform(u, crs_r)
  e <- as.vector(terra::ext(raster))
  boite <- sf::st_as_sfc(sf::st_bbox(c(xmin = e[["xmin"]], ymin = e[["ymin"]], xmax = e[["xmax"]], ymax = e[["ymax"]]), crs = crs_r))
  dans <- vapply(seq_len(nrow(u)), function(i) {
    g <- sf::st_geometry(u)[i]
    a <- as.numeric(sf::st_area(g))
    if (!is.finite(a) || a <= 0) return(0)
    inter <- suppressWarnings(sf::st_intersection(g, boite))
    if (length(inter) == 0L) return(0)
    min(1, sum(as.numeric(sf::st_area(inter))) / a)
  }, numeric(1))

  ext <- safe_extract(raster, u, progress = FALSE)
  lignes <- vector("list", length(ext) * length(bandes))
  k <- 0L
  for (i in seq_along(ext)) {
    d <- ext[[i]]
    if (length(bandes) == 1L && "value" %in% names(d)) names(d)[names(d) == "value"] <- bandes
    cf <- if (nrow(d)) d$coverage_fraction else numeric(0)
    for (b in bandes) {
      k <- k + 1L
      v <- if (nrow(d)) d[[b]] else numeric(0)
      ok <- !is.na(v) & cf > 0
      w_tot <- sum(cf)
      w_ok <- sum(cf[ok])
      couv <- if (w_tot > 0) dans[i] * w_ok / w_tot else 0
      moy <- if (w_ok > 0 && couv >= couverture_min - 1e-9 && couv > 0) sum(v[ok] * cf[ok]) / w_ok else NA_real_
      lignes[[k]] <- data.frame(ugf = ids[i], bande = b, moyenne = moy, couverture = couv,
                                n_cellules = sum(ok), stringsAsFactors = FALSE)
    }
  }
  res <- do.call(rbind, lignes)
  if (is.null(res)) {
    res <- data.frame(ugf = ids[0], bande = character(0), moyenne = numeric(0), couverture = numeric(0),
                      n_cellules = integer(0), stringsAsFactors = FALSE)
  }
  res$avant_traitement <- if (is.null(avant)) rep(NA_character_, nrow(res)) else unname(avant[res$bande])
  # bande du raster absente du contrat : refusee en covariable (FALSE, pas NA)
  res$utilisable_covariable <- if (is.null(avant)) rep(NA, nrow(res)) else !is.na(res$avant_traitement) & res$avant_traitement == "oui"
  rownames(res) <- NULL
  res
}
