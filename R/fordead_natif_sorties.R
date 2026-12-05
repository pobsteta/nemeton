# Sorties du moteur FORDEAD natif (spec 075, etape 4) : couches ecrites au format de fordead 2.1.1,
# lues par R/fordead_outputs.R (`.fordead_2x_status_to_classes()`, `.build_crswir_masked_stack()`,
# `.write_fordead_model_bundle()`), et portage R de `fordead.utils.backward_start`.
# Convention des pixels : comme le noyau, un pixel = un element de `as.vector(matrice ny x nx)`
# (colonne par colonne), donc `matrix(v, ny, nx)` redonne la couche (ligne i du raster = ligne i).

# Chemin d'une couche par date, comme fordead : <dossier>/<COUCHE>/fordead_<AAAAMMJJ>_<COUCHE>.tif
.fordead_natif_chemin_couche <- function(dossier, couche, date) {
  file.path(dossier, couche, sprintf("fordead_%s_%s.tif", format(as.Date(date), "%Y%m%d"), couche))
}

# Ecrit une couche : entier non signe 8 bits (valeur de remplissage 255, comme fordead) ou float32.
# Les NA des couches entieres deviennent 255 ; ceux des float32 restent NaN.
.fordead_natif_ecrire_couche <- function(valeurs, grille, chemin, entier) {
  dir.create(dirname(chemin), recursive = TRUE, showWarnings = FALSE)
  r <- terra::rast(nrows = grille$ny, ncols = grille$nx, nlyrs = 1L,
                   xmin = grille$x0, xmax = grille$x0 + grille$nx * grille$res,
                   ymin = grille$y0 - grille$ny * grille$res, ymax = grille$y0,
                   crs = if (is.null(grille$crs)) "" else grille$crs)
  terra::values(r) <- as.vector(t(matrix(as.double(valeurs), grille$ny, grille$nx)))
  terra::writeRaster(r, chemin, overwrite = TRUE,
                     datatype = if (entier) "INT1U" else "FLT4S",
                     NAflag = if (entier) 255 else NA,
                     gdal = c("COMPRESS=DEFLATE"))
  invisible(chemin)
}

#' Ecrit les sorties du noyau natif au format de fordead
#'
#' N'ecrit que les couches lues par nemeton : `ANOMALY_CONFIRMED`, `CONSECUTIVE_DETECTIONS`,
#' `STOP_CONFIRMED` (uint8, remplissage 255) et `ANOMALY_INDEX` (float32) aux dates suivies ;
#' `CRSWIR` (float32) et `INVALID_PIXEL_MASK` (uint8, remplissage 255) a toutes les dates ;
#' `fit/model.tif` (5 bandes float32, NaN si non modelise) et `fit/modelled_pixels.tif`
#' (uint8, 1 = pixel non modelise, comme fordead). Aucun `fordead.json` / `collection.json` :
#' nemeton ne les lit pas.
#'
#' @param res Resultat de `.fordead_natif_noyau()` (idealement avec `relecture_f32 = TRUE`).
#' @param crswir,invalide Matrices pixels x dates (toutes les dates) d'entree du noyau.
#' @param dates Dates (une par colonne de `crswir`).
#' @param date_fin_apprentissage Derniere date d'apprentissage : les dates suivies sont les suivantes.
#' @param grille Grille (`.fordead_natif_grille()`) : `x0`, `y0`, `res`, `nx`, `ny`, `crs`.
#' @param dossier Dossier racine de sortie.
#' @return `dossier`, invisiblement.
#' @noRd
.fordead_natif_ecrire_sorties <- function(res, crswir, invalide, dates, date_fin_apprentissage,
                                          grille, dossier) {
  dates <- as.Date(dates)
  suivi <- which(dates > as.Date(date_fin_apprentissage))
  if (length(suivi) != ncol(res$anomaly_confirmed)) {
    cli::cli_abort("`res` does not match `dates` and `date_fin_apprentissage`.")
  }
  # NA -> 255 se fait via NAflag (les entiers du noyau ne contiennent pas de NA)
  for (j in seq_along(suivi)) {
    d <- dates[suivi[j]]
    .fordead_natif_ecrire_couche(res$anomaly_confirmed[, j], grille,
      .fordead_natif_chemin_couche(dossier, "ANOMALY_CONFIRMED", d), TRUE)
    .fordead_natif_ecrire_couche(res$consecutive_detections[, j], grille,
      .fordead_natif_chemin_couche(dossier, "CONSECUTIVE_DETECTIONS", d), TRUE)
    .fordead_natif_ecrire_couche(res$stop_confirmed[, j], grille,
      .fordead_natif_chemin_couche(dossier, "STOP_CONFIRMED", d), TRUE)
    .fordead_natif_ecrire_couche(res$anomaly_index[, j], grille,
      .fordead_natif_chemin_couche(dossier, "ANOMALY_INDEX", d), FALSE)
  }
  for (k in seq_along(dates)) {
    .fordead_natif_ecrire_couche(.fordead_f32(crswir[, k]), grille,
      .fordead_natif_chemin_couche(dossier, "CRSWIR", dates[k]), FALSE)
    .fordead_natif_ecrire_couche(as.integer(invalide[, k]), grille,
      .fordead_natif_chemin_couche(dossier, "INVALID_PIXEL_MASK", dates[k]), TRUE)
  }
  # modele : 5 bandes float32 (NaN si non modelise)
  dir.create(file.path(dossier, "fit"), recursive = TRUE, showWarnings = FALSE)
  bandes <- lapply(seq_len(ncol(res$coeff)), function(i) {
    r <- terra::rast(nrows = grille$ny, ncols = grille$nx, xmin = grille$x0,
                     xmax = grille$x0 + grille$nx * grille$res, ymin = grille$y0 - grille$ny * grille$res,
                     ymax = grille$y0, crs = if (is.null(grille$crs)) "" else grille$crs)
    terra::values(r) <- as.vector(t(matrix(res$coeff[, i], grille$ny, grille$nx)))
    r
  })
  terra::writeRaster(terra::rast(bandes), file.path(dossier, "fit", "model.tif"), overwrite = TRUE,
                     datatype = "FLT4S", gdal = c("COMPRESS=DEFLATE"))
  .fordead_natif_ecrire_couche(as.integer(!res$modelise), grille,
    file.path(dossier, "fit", "modelled_pixels.tif"), TRUE)
  invisible(dossier)
}

#' Premiere date de la derniere periode d'anomalie, portage R de `backward_start`
#'
#' Reproduit `fordead.utils.backward_start(arr)` (fordead 2.1.1, `fordead/utils.py:218-223`, voie
#' `lowmem = False`) : `a = abs(arr - arr.shift(time=1)).cumsum("time")` (cumul qui ignore les NaN,
#' d'ou `a[0] = 0`), `b = a.where(arr.isel(time=-1) > 0)`, `c = b.idxmax("time")`. Le cumul des
#' changements est croissant : son maximum (premiere occurrence) est atteint a la derniere
#' transition vers une valeur non nulle ; sans transition (anomalie des la premiere date), c'est la
#' premiere date. Un pixel dont la derniere valeur est nulle ou NA vaut NA.
#'
#' @param x Matrice pixels x dates (`ANOMALY_CONFIRMED`, NA permis).
#' @param dates Dates, une par colonne.
#' @return Vecteur numerique (jours depuis 1970-01-01, NA si aucune anomalie en fin de serie).
#' @noRd
.fordead_natif_backward_start <- function(x, dates) {
  x <- as.matrix(x)
  nt <- ncol(x)
  if (length(dates) != nt) cli::cli_abort("`dates` must have one value per column of `x`.")
  if (nt == 0L) return(rep(NA_real_, nrow(x)))
  d <- matrix(0, nrow(x), nt)
  if (nt > 1L) {
    d[, -1L] <- abs(x[, -1L, drop = FALSE] - x[, -nt, drop = FALSE])
    d[is.na(d)] <- 0
  }
  a <- d
  for (k in seq_len(nt)[-1L]) a[, k] <- a[, k - 1L] + d[, k]   # cumsum par date, sans copie par ligne
  idx <- max.col(a, ties.method = "first")
  der <- x[, nt]
  valide <- !is.na(der) & der > 0
  out <- as.numeric(as.Date(dates))[idx]
  out[!valide] <- NA_real_
  out
}

#' Date de premier deperissement depuis les couches natives (sans Python)
#'
#' Equivalent natif de `.compute_first_dieback_date()` : empile les `ANOMALY_CONFIRMED` par date et
#' applique `.fordead_natif_backward_start()`. Meme sortie (`SpatRaster` nomme
#' `first_dieback_date`, jours depuis 1970-01-01) ; la voie Python reste inchangee.
#'
#' @param output_dir Dossier racine (couches `ANOMALY_CONFIRMED/fordead_<AAAAMMJJ>_...tif`).
#' @param lignes_par_bloc Lignes lues a la fois (interne ; resultat independant de ce parametre).
#' @return Un `SpatRaster`, ou `NULL` (avec avertissement) sans couche `ANOMALY_CONFIRMED`.
#' @noRd
.compute_first_dieback_date_natif <- function(output_dir, lignes_par_bloc = 64L) {
  files <- .list_layer_files(output_dir, "ANOMALY_CONFIRMED")
  if (!length(files)) {
    cli::cli_warn("No {.val ANOMALY_CONFIRMED} layer found in {.path {output_dir}} for first-dieback-date computation.")
    return(NULL)
  }
  dates <- as.Date(regmatches(basename(files), regexpr("[0-9]{8}", basename(files))), format = "%Y%m%d")
  st <- terra::rast(files)
  # Lecture PAR BLOCS DE LIGNES : la pile (pixels x dates) n'est jamais entiere en memoire, le pic ne depend
  # donc pas de la taille de la zone. `backward_start` est independant d'un pixel a l'autre : meme resultat
  # qu'en un seul passage (test). terra::readValues : pixels en ordre de lignes, comme la sortie.
  lignes_par_bloc <- max(1L, as.integer(lignes_par_bloc))
  terra::readStart(st)
  on.exit(terra::readStop(st), add = TRUE)
  jours <- rep(NA_real_, terra::ncell(st))
  nc <- terra::ncol(st)
  for (i0 in seq(1L, terra::nrow(st), by = lignes_par_bloc)) {
    nr <- min(lignes_par_bloc, terra::nrow(st) - i0 + 1L)
    v <- terra::readValues(st, row = i0, nrows = nr, mat = TRUE)
    v[v == 255] <- NA   # valeur de remplissage uint8 si la lecture ne l'a pas deja traduite
    jours[((i0 - 1L) * nc + 1L):((i0 - 1L + nr) * nc)] <- .fordead_natif_backward_start(v, dates)
  }
  out <- terra::rast(st[[1]])
  terra::values(out) <- jours
  names(out) <- "first_dieback_date"
  out
}
