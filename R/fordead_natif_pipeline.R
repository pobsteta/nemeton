# Chaine du moteur FORDEAD natif (spec 075, etape 5) : de la liste des scenes du cache aux couches
# au format fordead, SANS Python ni reticulate, par blocs de lignes.
#
# Le noyau est independant d'un pixel a l'autre : on lit, calcule et ecrit un bloc de lignes a la fois.
# Le pic memoire est donc fixe par `lignes_par_bloc x largeur x dates`, pas par la hauteur de la zone.
# Les couches a toutes les dates (ANOMALY_CONFIRMED, CRSWIR, INVALID_PIXEL_MASK) sont ecrites bloc par
# bloc dans un fichier multi-bandes temporaire, puis eclatees en un fichier par date (une couche a la
# fois). Les couches que nemeton ne lit qu'a la derniere date (CONSECUTIVE_DETECTIONS, STOP_CONFIRMED,
# ANOMALY_INDEX) sont ecrites directement, a cette date seulement (spec 075 § 5.1 point 5).

# Bandes lues : celles que le CRSWIR et les masques utilisent (B04 n'intervient pas dans fordead 2.1.1).
.FORDEAD_NATIF_BANDES <- c("B02", "B05", "B8A", "B11", "B12")

# Masques d'une date sur le CRSWIR relu en float32, comme fordead (compute_masks apres relecture) :
# nuage/ombre sur les bandes, indice invalide et pixel invalide sur le CRSWIR arrondi.
# Retourne list(crswir (double), invalide (logique), stop (logique)) a partir de `.fordead_natif_masques()`.
.fordead_natif_masques_f32 <- function(bandes) {
  m <- .fordead_natif_masques(bandes)
  c32 <- .fordead_f32(as.vector(m$crswir))
  inval <- as.vector(m$nuage_ombre) | (!is.na(c32) & (c32 < 0.25 | c32 > 2)) | is.na(c32)
  list(crswir = as.vector(m$crswir), invalide = inval, stop = as.vector(m$stop))
}

# Nombre de lignes par bloc, fixe par un budget en pixels x dates (le pic memoire est proportionnel a
# `lignes x largeur x dates`, ~125 octets par element). 5 millions : l'equivalent de 64 lignes pour 686 px
# et 110 dates (Jura). Une ligne unique depasse le budget au-dela de ~5e6 / nt pixels de large (25 000 px pour
# 200 dates) : on garde alors 1 ligne, sans decoupage en colonnes (limite documentee, equivalence.md).
.fordead_natif_lignes_budget <- function(nx, nt, budget = 5e6) {
  max(1L, as.integer(floor(budget / (nx * nt))))
}

# Scenes -> une entree par date, comme `.build_stac_collection_for_aoi()` : doublons et retraitements
# ESA retires, scenes incompletes ignorees (avertissement), scenes d'une meme date mosaiquees (VRT).
# Retourne une liste triee par date de list(sid, dt, band_paths (nommes), boa_offset) ; le decalage
# BOA est celui du nom de scene (`.s2_boa_offset()`, spec 055), comme la voie Python ; NA -> 0.
.fordead_natif_scenes <- function(scenes_df, cache_dir, bands = FORDEAD_BANDS) {
  scenes_df$obs_date <- as.Date(scenes_df$obs_date)
  scenes_df <- scenes_df[!is.na(scenes_df$obs_date) & !is.na(scenes_df$scene_id), , drop = FALSE]
  scenes_df <- scenes_df[!duplicated(scenes_df$scene_id), , drop = FALSE]
  scenes_df <- .dedup_s2_reprocessed(scenes_df)
  scenes_df <- scenes_df[order(scenes_df$obs_date), , drop = FALSE]
  complete <- list(); ignorees <- character(0)
  for (i in seq_len(nrow(scenes_df))) {
    sid <- as.character(scenes_df$scene_id[i])
    chemins <- file.path(cache_dir, .s2_safe_scene_id(sid), paste0(bands, ".tif"))
    manque <- !file.exists(chemins)
    if (any(manque)) {
      ignorees <- c(ignorees, sprintf("%s (missing: %s)", sid, paste(bands[manque], collapse = ",")))
      next
    }
    complete[[length(complete) + 1L]] <- list(sid = sid, dt = scenes_df$obs_date[i], band_paths = chemins)
  }
  if (length(ignorees)) {
    cli::cli_warn(c("Skipped {length(ignorees)}/{nrow(scenes_df)} scenes with missing bands:",
                    "*" = "{ignorees}"))
  }
  if (!length(complete)) {
    cli::cli_abort("No scene in {.arg scenes_df} had all required bands in {.path {cache_dir}}.")
  }
  dates_c <- vapply(complete, function(s) format(s$dt, "%Y%m%d"), character(1))
  items <- lapply(unique(dates_c), function(d) {
    grp <- complete[dates_c == d]
    if (length(grp) == 1L) grp[[1L]] else .fordead_mosaic_same_date(grp, bands)
  })
  lapply(items, function(s) {
    names(s$band_paths) <- bands
    off <- s$boa_offset %||% .s2_boa_offset(s$sid)
    s$boa_offset <- if (is.na(off)) 0 else off
    s
  })
}

# Ecrit un bloc de lignes dans un raster ouvert par `terra::writeStart()` : `m` est une matrice
# pixels x couches dans l'ordre colonne par colonne du bloc (convention du noyau) ; terra attend
# l'ordre des lignes.
.fordead_natif_ecrire_bloc <- function(r, m, ligne0, nr, nx) {
  ordre <- as.vector(t(matrix(seq_len(nr * nx), nr, nx)))
  terra::writeValues(r, m[ordre, , drop = FALSE], ligne0, nr)
}

.fordead_natif_raster_vide <- function(grille, nlyrs) {
  terra::rast(nrows = grille$ny, ncols = grille$nx, nlyrs = nlyrs, xmin = grille$x0,
              xmax = grille$x0 + grille$nx * grille$res, ymin = grille$y0 - grille$ny * grille$res,
              ymax = grille$y0, crs = if (is.null(grille$crs)) "" else grille$crs)
}

# Ouvre un fichier en ecriture par blocs ; `entier` : uint8 de remplissage 255 (comme fordead).
.fordead_natif_ouvrir <- function(grille, fichier, nlyrs, entier) {
  dir.create(dirname(fichier), recursive = TRUE, showWarnings = FALSE)
  r <- .fordead_natif_raster_vide(grille, nlyrs)
  terra::writeStart(r, fichier, overwrite = TRUE, datatype = if (entier) "INT1U" else "FLT4S",
                    NAflag = if (entier) 255 else NA, gdal = "COMPRESS=DEFLATE")
  r
}

#' Fuseau UTM nord du centre de la zone (CRS de repli de la grille native)
#'
#' Le centre est celui de l'emprise de la zone en EPSG:4326 (milieu de la boite, independant de la
#' forme du polygone). Fuseau = `floor((lon + 180) / 6) + 1` (1 a 60), hemisphere nord, EPSG
#' `32600 + fuseau`. Hors perimetre, non traite (zone hors France) : hemisphere sud (EPSG 327NN) et
#' exceptions UTM (32V en Norvege, 31X-37X au Svalbard).
#'
#' @param aoi `sf`/`sfc` (n'importe quel CRS ; sans CRS : EPSG:4326 suppose).
#' @return Chaine `"EPSG:326NN"`.
#' @noRd
.fordead_natif_crs_zone <- function(aoi) {
  g <- sf::st_geometry(aoi)
  if (is.na(sf::st_crs(g))) sf::st_crs(g) <- 4326
  bb <- sf::st_bbox(sf::st_transform(sf::st_union(g), 4326))
  lon <- (unname(bb["xmin"]) + unname(bb["xmax"])) / 2
  zone <- min(60L, max(1L, as.integer(floor((lon + 180) / 6)) + 1L))
  paste0("EPSG:", 32600L + zone)
}

#' CRS de la grille native (mission 162)
#'
#' Regle : si toutes les scenes retenues (apprentissage et suivi, toutes bandes) ont le meme CRS, la
#' grille prend ce CRS (aucune reprojection : comportement d'avant la mission 160 et de la voie python) ;
#' si les CRS sont melanges, la grille prend le fuseau UTM du centre de la zone
#' (`.fordead_natif_crs_zone()`), donc la meme grille quelle que soit la premiere scene. Limite : une
#' zone presque toujours d'un seul fuseau change de grille si une periode contient une scene de l'autre
#' fuseau.
#'
#' @param chemins Chemins de toutes les bandes de toutes les scenes retenues.
#' @param aoi Zone (voir `.fordead_natif_crs_zone()`).
#' @return Liste : `crs` (WKT de la scene si uniforme, sinon `"EPSG:326NN"`), `melange` (logique).
#' @noRd
.fordead_natif_crs_grille <- function(chemins, aoi) {
  crs0 <- NULL; melange <- FALSE
  for (f in chemins) {
    c1 <- terra::crs(terra::rast(f))
    if (is.null(crs0)) { crs0 <- c1; next }
    if (!isTRUE(terra::same.crs(crs0, c1))) { melange <- TRUE; break }
  }
  if (melange) list(crs = .fordead_natif_crs_zone(aoi), melange = TRUE)
  else list(crs = crs0, melange = FALSE)
}

#' Moteur natif : lit, calcule et ecrit les couches de fordead, par blocs de lignes
#'
#' @param items Resultat de `.fordead_natif_scenes()`, deja restreint aux fenetres d'apprentissage et
#'   de suivi (les dates apres `date_fin_apprentissage` sont suivies).
#' @param aoi `sf`/`sfc` de la zone (n'importe quel CRS) ; la grille est celle de fordead (emprise de
#'   la zone, masque `rio.clip`).
#' @param output_dir Dossier de sortie (couches nommees comme fordead).
#' @param date_fin_apprentissage Derniere date d'apprentissage.
#' @param seuil_anomalie Seuil d'anomalie (0,16 : calibration ADR-013).
#' @param lignes_par_bloc Nombre de lignes lues et calculees a la fois (parametre interne) ; `NULL` :
#'   deduit d'un budget en pixels x dates (`.fordead_natif_lignes_budget()`).
#' @return Liste : `grille`, `dates`, `n_dates`, `n_suivi`, `lignes_par_bloc`.
#' @noRd
.fordead_natif_executer <- function(items, aoi, output_dir, date_fin_apprentissage,
                                    seuil_anomalie = 0.16, lignes_par_bloc = NULL, nmin = 10L) {
  dates <- as.Date(vapply(items, function(s) format(s$dt), character(1)))
  if (is.unsorted(dates)) cli::cli_abort("`items` must be sorted by date.")
  fin <- as.Date(date_fin_apprentissage)
  suivi <- which(dates > fin)
  nt <- length(dates); ns <- length(suivi)
  if (!ns || ns == nt) {
    cli::cli_abort("The native engine needs at least one training date and one monitoring date.")
  }
  tous <- unlist(lapply(items, function(s) s$band_paths[.FORDEAD_NATIF_BANDES]), use.names = FALSE)
  # CRS uniforme des scenes si elles en ont toutes le meme ; sinon fuseau UTM du centre de la zone
  # (mission 162) : la grille ne depend plus de la premiere scene
  crs <- .fordead_natif_crs_grille(tous, aoi)$crs
  # meme aller-retour que la voie Python : zone -> EPSG:4326 (GeoSeries) -> CRS des scenes
  geo <- sf::st_transform(sf::st_transform(sf::st_union(sf::st_geometry(aoi)), 4326), sf::st_crs(crs))
  grille <- .fordead_natif_grille_zone(.fordead_natif_bornes_sources(tous, crs), res = 10, geometrie = geo,
                                       crs = crs)
  nx <- grille$nx; ny <- grille$ny
  lignes_par_bloc <- if (is.null(lignes_par_bloc)) .fordead_natif_lignes_budget(nx, nt) else
    max(1L, as.integer(lignes_par_bloc))
  tmp <- file.path(tempfile("fordead_natif_"))
  dir.create(tmp, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  f_conf <- file.path(tmp, "ANOMALY_CONFIRMED.tif")
  f_crs <- file.path(tmp, "CRSWIR.tif")
  f_inv <- file.path(tmp, "INVALID_PIXEL_MASK.tif")
  d_der <- dates[nt]
  r_conf <- .fordead_natif_ouvrir(grille, f_conf, ns, TRUE)
  r_crs <- .fordead_natif_ouvrir(grille, f_crs, nt, FALSE)
  r_inv <- .fordead_natif_ouvrir(grille, f_inv, nt, TRUE)
  r_cons <- .fordead_natif_ouvrir(grille, .fordead_natif_chemin_couche(output_dir, "CONSECUTIVE_DETECTIONS", d_der), 1L, TRUE)
  r_stop <- .fordead_natif_ouvrir(grille, .fordead_natif_chemin_couche(output_dir, "STOP_CONFIRMED", d_der), 1L, TRUE)
  r_idx <- .fordead_natif_ouvrir(grille, .fordead_natif_chemin_couche(output_dir, "ANOMALY_INDEX", d_der), 1L, FALSE)
  r_mod <- .fordead_natif_ouvrir(grille, file.path(output_dir, "fit", "model.tif"), 5L, FALSE)
  r_mp <- .fordead_natif_ouvrir(grille, file.path(output_dir, "fit", "modelled_pixels.tif"), 1L, TRUE)
  ouverts <- list(r_conf, r_crs, r_inv, r_cons, r_stop, r_idx, r_mod, r_mp)
  fermes <- FALSE
  fermer <- function() {
    if (!fermes) { fermes <<- TRUE; for (r in ouverts) try(terra::writeStop(r), silent = TRUE) }
  }
  on.exit(fermer(), add = TRUE, after = FALSE)

  for (i0 in seq(1L, ny, by = lignes_par_bloc)) {
    nr <- min(lignes_par_bloc, ny - i0 + 1L)
    sub <- .fordead_natif_grille(grille$x0, grille$y0 - (i0 - 1L) * grille$res, grille$res, nx, nr,
                                 crs = grille$crs,
                                 masque = if (is.null(grille$masque)) NULL else
                                   grille$masque[i0:(i0 + nr - 1L), , drop = FALSE])
    np <- nr * nx
    crswir <- matrix(NA_real_, np, nt); inval <- matrix(FALSE, np, nt); stp <- matrix(FALSE, np, nt)
    for (k in seq_len(nt)) {
      s <- items[[k]]
      bandes <- stats::setNames(lapply(.FORDEAD_NATIF_BANDES, function(b) {
        .fordead_natif_lire_bande(s$band_paths[[b]], sub, decalage = s$boa_offset)
      }), .FORDEAD_NATIF_BANDES)
      m <- .fordead_natif_masques_f32(bandes)
      crswir[, k] <- .fordead_f32(m$crswir); inval[, k] <- m$invalide; stp[, k] <- m$stop
    }
    res <- .fordead_natif_noyau(crswir, inval, stp, dates, fin, seuil_anomalie = seuil_anomalie,
                                nmin = nmin, relecture_f32 = TRUE, sorties_completes = FALSE)
    .fordead_natif_ecrire_bloc(r_conf, res$anomaly_confirmed, i0, nr, nx)
    .fordead_natif_ecrire_bloc(r_crs, crswir, i0, nr, nx)
    .fordead_natif_ecrire_bloc(r_inv, matrix(as.integer(inval), np, nt), i0, nr, nx)
    .fordead_natif_ecrire_bloc(r_cons, res$consecutive_detections[, ns, drop = FALSE], i0, nr, nx)
    .fordead_natif_ecrire_bloc(r_stop, res$stop_confirmed[, ns, drop = FALSE], i0, nr, nx)
    .fordead_natif_ecrire_bloc(r_idx, res$anomaly_index[, ns, drop = FALSE], i0, nr, nx)
    .fordead_natif_ecrire_bloc(r_mod, res$coeff, i0, nr, nx)
    .fordead_natif_ecrire_bloc(r_mp, matrix(as.integer(!res$modelise), np, 1L), i0, nr, nx)
    rm(crswir, inval, stp, res)
  }
  fermer()

  # eclatement des fichiers multi-bandes en un fichier par date (une couche a la fois)
  eclater <- function(fichier, couche, idx_dates, entier) {
    for (j in seq_along(idx_dates)) {
      r <- terra::rast(fichier, lyrs = j)
      chemin <- .fordead_natif_chemin_couche(output_dir, couche, dates[idx_dates[j]])
      dir.create(dirname(chemin), recursive = TRUE, showWarnings = FALSE)
      terra::writeRaster(r, chemin, overwrite = TRUE, datatype = if (entier) "INT1U" else "FLT4S",
                         NAflag = if (entier) 255 else NA, gdal = "COMPRESS=DEFLATE")
    }
  }
  eclater(f_conf, "ANOMALY_CONFIRMED", suivi, TRUE)
  eclater(f_crs, "CRSWIR", seq_len(nt), FALSE)
  eclater(f_inv, "INVALID_PIXEL_MASK", seq_len(nt), TRUE)
  list(grille = grille, dates = dates, n_dates = nt, n_suivi = ns, lignes_par_bloc = lignes_par_bloc)
}
