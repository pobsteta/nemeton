# Moteur natif RECONFORT, etape 5 (spec 074, sections 5, 7 et 8) : la carte
# complete, par blocs de lignes. Une date est ouverte a la fois par bloc ; la
# memoire ne depend donc que de la taille du bloc et du nombre de dates (matrice
# pixels du masque x dates, six bandes), pas de la taille de la tuile.
# Enchainement par bloc : masque OSO -> masque par date (etape 1) -> bandes
# bicubiques (etape 2) -> gap-filling lineaire et caracteristiques (etape 3) ->
# float32 -> votes du modele (etape 4) -> sorties au format IOTA2.

# Date d'une scene MAJA a partir du nom de ses fichiers (`..._20240115-103000-...`).
.reconfort_natif_date_scene <- function(chemin) {
  m <- regmatches(basename(chemin), regexpr("_(20[0-9]{6})-", basename(chemin)))
  if (!length(m)) {
    m <- regmatches(basename(chemin), regexpr("(20[0-9]{6})", basename(chemin)))
  }
  if (!length(m)) return(as.Date(NA))
  as.Date(sub(".*?(20[0-9]{6}).*", "\\1", m), format = "%Y%m%d")
}

# Scenes (dossiers) sous les dossiers extraits, avec leur date, triees. Une scene
# = le dossier d'un fichier `*_FRE_B4.tif`. `debut` / `fin` bornent les dates.
.reconfort_natif_scenes <- function(racines, debut = NULL, fin = NULL) {
  f <- unlist(lapply(racines, list.files, pattern = "_FRE_B4\\.tif$",
                     recursive = TRUE, full.names = TRUE), use.names = FALSE)
  if (!length(f)) cli::cli_abort("No MAJA scene (*_FRE_B4.tif) under {.path {racines}}.")
  d <- do.call(c, lapply(f, .reconfort_natif_date_scene))
  ok <- !is.na(d)
  if (!is.null(debut)) ok <- ok & d >= debut
  if (!is.null(fin)) ok <- ok & d <= fin
  if (!any(ok)) cli::cli_abort("No scene falls in the analysis window.")
  o <- order(d[ok])
  data.frame(date = d[ok][o], dossier = dirname(f[ok][o]), stringsAsFactors = FALSE)
}

# Aller-retour 4 octets : IOTA2 et OTB classent en float32 (mission 143).
.reconfort_natif_float32 <- function(x) {
  d <- dim(x)
  r <- writeBin(as.vector(x), raw(), size = 4L)
  y <- readBin(r, "numeric", n = length(x), size = 4L)
  if (!is.null(d)) dim(y) <- d
  y
}

# Votes -> classe, probabilite (pour mille), score continu : formules de la voie
# IOTA2 / Sen2Cor (`.reconfort_sen2cor_ecrire()`), appliquees bloc par bloc.
.reconfort_natif_sorties_votes <- function(votes, classes) {
  K <- ncol(votes)
  tot <- rowSums(votes)
  proba <- votes
  nz <- tot > 0L
  proba[nz, ] <- round(votes[nz, , drop = FALSE] * 1000 / tot[nz])
  cl <- ifelse(nz, classes[max.col(votes, ties.method = "first")], 0L)
  p3 <- if (K >= 3L) proba[, 3L] else 0
  score <- pmin(pmax(floor((1001 - proba[, 1L] + proba[, 2L] + 2 * p3) / 30), 1), 100)
  score[!nz] <- 0
  list(classif = cl, proba = proba, score = score)
}

#' Native RECONFORT map, by row blocks
#'
#' Internal. Produces the RECONFORT v3 map of one tile without IOTA2, conda or
#' OTB (spec 074 section 8, step 5). For each block of rows, only the pixels of
#' the broadleaf mask are processed: per date the three MAJA masks and the six
#' FRE bands are read on the block (one date open at a time), gap-filled onto
#' the 10-day grid, turned into the 134 features, cast to float32 and classified
#' by the SharkRF model. Peak memory is set by `px_bloc` and the number of dates,
#' not by the tile size. Outputs are written block by block, with the names and
#' formats of the IOTA2 route (see `.reconfort_sen2cor_ecrire()`).
#'
#' @param scenes `data.frame(date, dossier)`, see `.reconfort_natif_scenes()`.
#' @param modele A `reconfort_sharkrf` object.
#' @param grille Reference grid (`SpatRaster` or path).
#' @param masque_path Mask raster (non-zero = classify), any CRS; `NULL` = all.
#' @param s2_year,v_model Year and model (date grid).
#' @param final_dir Output directory.
#' @param px_bloc Target number of grid cells per block (rows = `px_bloc %/%
#'   ncol`, at least 1).
#' @param quiet Suppress progress messages.
#' @return The list of output rasters (same fields as the IOTA2 route).
#' @keywords internal
#' @noRd
.reconfort_carte_natif <- function(scenes, modele, grille, masque_path, s2_year,
                                   v_model = "v3", final_dir, px_bloc = 100000L,
                                   quiet = FALSE) {
  dates_grille <- .reconfort_dates_grille(s2_year, v_model)
  if (length(dates_grille) * 2L != modele$n_vars) {
    cli::cli_abort("The date grid gives {2L * length(dates_grille)} features, the model expects {modele$n_vars}.")
  }
  dir.create(final_dir, recursive = TRUE, showWarnings = FALSE)
  gab <- .reconfort_natif_grille(grille, NULL)
  nr <- terra::nrow(gab)
  nc <- terra::ncol(gab)
  ry <- terra::res(gab)[2L]
  ex <- as.vector(terra::ext(gab))
  K <- length(modele$classes)
  J <- nrow(scenes)
  msk <- if (is.null(masque_path)) NULL else terra::rast(masque_path)
  lignes <- max(1L, as.integer(px_bloc) %/% nc)
  y <- as.character(s2_year)

  # Sorties ouvertes ensemble, ecrites bloc par bloc.
  noms <- list(
    classif = list(f = "Classif_Seed_0.tif", t = "INT1U", n = 1L),
    classif_masked = list(f = sprintf("Final_Classif_masked_%s.tif", y), t = "INT1U", n = 1L),
    probability = list(f = "ProbabilityMap_seed_0.tif", t = "INT2U", n = K),
    probability_masked = list(f = sprintf("Final_Proba_map_masked%s.tif", y), t = "INT2S", n = K),
    continuous_score = list(f = sprintf("Final_continuous_score_masked%s.tif", y), t = "INT2S", n = 1L))
  sortie <- lapply(noms, function(s) {
    r <- terra::rast(gab, nlyrs = s$n)
    p <- file.path(final_dir, s$f)
    terra::writeStart(r, p, overwrite = TRUE, datatype = s$t, gdal = c("COMPRESS=LZW"))
    list(r = r, p = p)
  })
  ouvert <- TRUE
  on.exit(if (ouvert) for (s in sortie) try(terra::writeStop(s$r), silent = TRUE),
          add = TRUE)

  for (r0 in seq.int(1L, nr, by = lignes)) {
    n <- min(lignes, nr - r0 + 1L)
    ymax_b <- ex[4L] - (r0 - 1L) * ry
    bloc <- terra::rast(xmin = ex[1L], xmax = ex[2L], ymin = ymax_b - n * ry,
                        ymax = ymax_b, nrows = n, ncols = nc, crs = terra::crs(gab))
    sel <- if (is.null(msk)) rep(TRUE, n * nc) else .reconfort_natif_lire_nn(msk, bloc) != 0
    cl <- integer(n * nc)
    proba <- matrix(0, n * nc, K)
    score <- numeric(n * nc)
    ns <- sum(sel)
    if (ns > 0L) {
      obs <- lapply(1:6, function(i) matrix(NA_real_, ns, J))
      names(obs) <- .RECONFORT_NATIF_BANDES
      valide <- matrix(FALSE, ns, J)
      for (j in seq_len(J)) {
        # Une date ouverte a la fois : masque d'abord, bandes seulement si
        # au moins un pixel est utilisable.
        srcm <- .reconfort_natif_masques_scene(scenes$dossier[j])
        somme <- numeric(n * nc)
        for (f in srcm) somme <- somme + .reconfort_natif_lire_nn(terra::rast(f), bloc)
        ok <- somme[sel] == 0
        if (!any(ok)) next
        valide[, j] <- ok
        for (b in .RECONFORT_NATIF_BANDES) {
          src <- terra::rast(.reconfort_natif_fichier_bande(scenes$dossier[j], b))
          z <- trunc(.reconfort_natif_lire_cubique(src, bloc))[sel]
          obs[[b]][, j] <- z / 10000
        }
        valide[, j] <- valide[, j] & !is.na(obs$B4[, j])
      }
      X <- .reconfort_natif_caracteristiques(obs, valide, scenes$date, dates_grille)
      rm(obs)
      v <- reconfort_sharkrf_predire(modele, .reconfort_natif_float32(X))
      v[v < 0L] <- 0L
      o <- .reconfort_natif_sorties_votes(v, modele$classes)
      cl[sel] <- o$classif
      proba[sel, ] <- o$proba
      score[sel] <- o$score
    }
    terra::writeValues(sortie$classif$r, cl, r0, n)
    terra::writeValues(sortie$classif_masked$r, cl, r0, n)
    terra::writeValues(sortie$probability$r, proba, r0, n)
    terra::writeValues(sortie$probability_masked$r, proba, r0, n)
    terra::writeValues(sortie$continuous_score$r, score, r0, n)
    if (!quiet) cli::cli_alert_info("Native RECONFORT: rows {r0}-{r0 + n - 1L} of {nr} ({ns} pixel{?s}).")
  }
  for (s in sortie) terra::writeStop(s$r)
  ouvert <- FALSE
  c(list(final_dir = final_dir),
    lapply(sortie, function(s) normalizePath(s$p)))
}
