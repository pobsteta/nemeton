#!/usr/bin/env Rscript
# points_sous_houppiers.R — que voit le LiDAR sous les houppiers ?
# ------------------------------------------------------------------
# Tire au hasard des houppiers découpés sur un MNH prédit (Open-Canopy),
# associe chacun au houppier du MNH LiDAR HD qui le recoupe le plus, puis
# extrait les points LiDAR à la verticale des deux emprises.
#
# Usage :
#   Rscript points_sous_houppiers.R --mnh-lidar mnh.tif \
#     --mnh-predit chm_predicted_1_5m.tif --ugf ugf.gpkg --sortie resultats
#
# Depuis R : system.file("scripts", "points_sous_houppiers.R", package = "nemeton")
#
# Obligatoires
#   --mnh-lidar F      MNH LiDAR HD (GeoTIFF, mètres, CRS projeté)
#   --mnh-predit F     MNH prédit, par exemple celui d'opencanopy
#   --ugf F            polygones des UGF (une entité = une UGF)
# Facultatifs
#   --champ-ugf C      colonne du nom des UGF (défaut : numéro d'ordre)
#   --sortie D         dossier des résultats (défaut : points_sous_houppiers)
#   --nuage D          dossier des dalles .laz ; les dalles IGN absentes y sont
#                      téléchargées, environ 250 Mo chacune
#                      (défaut : <sortie>/nuage)
#   --hors-ligne       ne télécharge rien, lit seulement les .las/.laz de --nuage
#   --houppiers-lidar F, --houppiers-predits F
#                      houppiers déjà découpés (sortie de segment_houppiers(),
#                      .rds ou .gpkg) : évite de refaire la segmentation
#   --n N              nombre de paires (défaut 30)
#   --graine N         graine du tirage (défaut 2026)
#   --dalles-max N     ne tire que dans N dalles de 1 km prises au hasard, pour
#                      limiter le téléchargement ; le tirage ne couvre alors
#                      plus toute la forêt
#   --couvert-min X    part de l'UGF à plus de 5 m au LiDAR sous laquelle elle
#                      est écartée comme non boisée (défaut 0.4)
#   --paires F         CSV d'une exécution précédente : reprend ses paires
#                      (colonnes houppier_id_lidar et houppier_id_opencanopy)
#                      au lieu de tirer ; demande les mêmes houppiers
#
# Résultats
#   houppiers.csv             une ligne par paire
#   points_lidar.laz          points sous les houppiers LiDAR
#   points_opencanopy.laz     points sous les houppiers prédits
#   houppiers_3d.html         vue 3D de toutes les paires
#   houppiers_3d.png          cinq paires, du plus faible au plus fort recouvrement
#
# Limites : les houppiers LiDAR viennent d'une segmentation, pas du terrain.
# Un nuage pris en hiver, sans feuilles, atteint plus facilement le sol.

RES_M <- 0.5          # maille de travail, celle du MNH LiDAR HD
DECALAGE_MAX_M <- 7   # recherche du recalage
MARGE_M <- 8          # points gardés autour des houppiers, pour le sol
POINTS_MAX_VUE <- 4000L
NATURES <- c("Sol", "Végétation sous 5 m", "Houppier LiDAR apparié",
             "Autres houppiers LiDAR", "Hors houppier LiDAR")
COULEURS <- c("#6B6B6B", "#C9A227", "#1F6FA8", "#C8553D", "#8E6BBF")
WFS_IGN <- "https://data.geopf.fr/wfs/ows"
COUCHE_IGN <- "IGNF_LIDAR-HD_METADONNEE:metadata"

`%||%` <- function(a, b) if (is.null(a)) b else a

# --- Arguments ------------------------------------------------------------

lire_arguments <- function(args) {
  connus <- c("mnh-lidar", "mnh-predit", "ugf", "champ-ugf", "sortie", "nuage",
              "houppiers-lidar", "houppiers-predits", "n", "graine",
              "dalles-max", "couvert-min", "paires", "hors-ligne")
  o <- list()
  i <- 1L
  while (i <= length(args)) {
    cle <- sub("^--", "", args[i])
    if (!startsWith(args[i], "--") || !cle %in% connus) {
      stop("Argument inconnu : ", args[i], call. = FALSE)
    }
    if (cle == "hors-ligne") {
      o[[cle]] <- TRUE
      i <- i + 1L
    } else {
      if (i == length(args)) stop("Valeur manquante pour --", cle, call. = FALSE)
      o[[cle]] <- args[i + 1L]
      i <- i + 2L
    }
  }
  for (cle in c("mnh-lidar", "mnh-predit", "ugf")) {
    if (is.null(o[[cle]])) stop("--", cle, " est obligatoire.", call. = FALSE)
  }
  for (cle in c("mnh-lidar", "mnh-predit", "ugf", "houppiers-lidar",
                "houppiers-predits", "paires")) {
    if (!is.null(o[[cle]]) && !file.exists(o[[cle]])) {
      stop("Fichier introuvable : ", o[[cle]], call. = FALSE)
    }
  }
  nombre <- function(cle, defaut) {
    v <- suppressWarnings(as.numeric(o[[cle]] %||% defaut))
    if (length(v) != 1L || !is.finite(v) || v < 0) {
      stop("--", cle, " doit être un nombre positif.", call. = FALSE)
    }
    v
  }
  sortie <- o$sortie %||% "points_sous_houppiers"
  list(mnh_lidar = o[["mnh-lidar"]], mnh_predit = o[["mnh-predit"]],
       ugf = o$ugf, champ = o[["champ-ugf"]], sortie = sortie,
       nuage = o$nuage %||% file.path(sortie, "nuage"),
       h_lidar = o[["houppiers-lidar"]], h_predits = o[["houppiers-predits"]],
       n = as.integer(nombre("n", 30)), graine = as.integer(nombre("graine", 2026)),
       dalles_max = if (is.null(o[["dalles-max"]])) NULL else
         as.integer(nombre("dalles-max", 1)),
       couvert_min = nombre("couvert-min", 0.4), paires = o$paires,
       hors_ligne = isTRUE(o[["hors-ligne"]]))
}

# --- Houppiers et recalage ------------------------------------------------

lire_houppiers <- function(chemin, mnh, ugf) {
  if (is.null(chemin)) return(nemeton::segment_houppiers(mnh, aoi = ugf))
  h <- if (grepl("\\.rds$", chemin, ignore.case = TRUE)) readRDS(chemin) else
    sf::st_read(chemin, quiet = TRUE)
  manque <- setdiff(c("houppier_id", "h_max"), names(h))
  if (length(manque)) {
    stop("Colonnes absentes de ", chemin, " : ", paste(manque, collapse = ", "),
         call. = FALSE)
  }
  sf::st_transform(h, sf::st_crs(ugf))
}

# Détail local : la hauteur moins sa moyenne à 20 m.
detail_local <- function(r) {
  fond <- terra::aggregate(r, round(20 / RES_M), "mean", na.rm = TRUE)
  r - terra::resample(fond, r, "bilinear")
}

# Déplacement (est, nord), en mètres, qui amène le MNH prédit sur le LiDAR :
# celui qui rend maximale la corrélation des détails, au pas de 1 m.
recaler <- function(lidar, predit, u) {
  e <- terra::align(terra::ext(terra::vect(sf::st_buffer(u, DECALAGE_MAX_M + 40))),
                    lidar)
  l <- detail_local(terra::extend(terra::crop(lidar, e), e, fill = 0))
  p <- detail_local(terra::extend(terra::crop(predit, e), e, fill = 0))
  dans <- which(!is.na(terra::values(
    terra::rasterize(terra::vect(u), l, field = 1))[, 1]))
  if (length(dans) < 100L) return(c(est = 0, nord = 0, r = NA))
  # 30 000 cellules suffisent à la corrélation, quelle que soit la surface
  dans <- dans[round(seq(1, length(dans), length.out = min(30000, length(dans))))]
  rc <- terra::rowColFromCell(l, dans)
  ml <- terra::as.matrix(l, wide = TRUE)
  vp <- terra::values(p)[dans, 1]
  pas <- seq(-DECALAGE_MAX_M, DECALAGE_MAX_M)
  g <- expand.grid(est = pas, nord = pas)
  g$r <- mapply(function(est, nord) {
    idx <- cbind(rc[, 1] - nord / RES_M, rc[, 2] + est / RES_M)
    ok <- idx[, 1] >= 1 & idx[, 1] <= nrow(ml) & idx[, 2] >= 1 & idx[, 2] <= ncol(ml)
    suppressWarnings(stats::cor(vp[ok], ml[idx[ok, , drop = FALSE]],
                                use = "complete.obs"))
  }, g$est, g$nord)
  if (all(is.na(g$r))) return(c(est = 0, nord = 0, r = NA))
  unlist(g[which.max(g$r), ])
}

dalle_de <- function(xy) {
  sprintf("%04d_%04d", floor(xy[, 1] / 1000), floor(xy[, 2] / 1000) + 1)
}

# Une ligne par paire, avec les deux contours dans le repère du LiDAR.
choisir_paires <- function(o, ugf, lidar, predit, hl, hp) {
  xy <- sf::st_coordinates(sf::st_centroid(sf::st_geometry(hp)))
  hp$ugf <- as.integer(sf::st_intersects(
    sf::st_as_sf(as.data.frame(xy), coords = 1:2, crs = sf::st_crs(ugf)), ugf) |>
      vapply(function(i) if (length(i)) i[1] else NA_integer_, integer(1)))
  couvert <- terra::extract(lidar > 5, terra::vect(ugf), mean, na.rm = TRUE)[, 2]
  boisee <- !is.na(couvert) & couvert >= o$couvert_min
  message(sum(boisee), " UGF boisées sur ", nrow(ugf), ".")

  cal <- list()
  calage <- function(u) {
    k <- as.character(u)
    if (is.null(cal[[k]])) cal[[k]] <<- recaler(lidar, predit, ugf[u, ])
    cal[[k]]
  }
  reprise <- if (is.null(o$paires)) NULL else utils::read.csv(o$paires)
  if (is.null(reprise)) {
    pool <- which(!is.na(hp$ugf) & boisee[hp$ugf])
    set.seed(o$graine)
    if (!is.null(o$dalles_max)) {
      d <- dalle_de(xy)
      gardees <- unique(d[pool])
      gardees <- gardees[sample.int(length(gardees))][
        seq_len(min(o$dalles_max, length(gardees)))]
      pool <- pool[d[pool] %in% gardees]
    }
    ordre <- pool[sample.int(length(pool))]
    message(length(pool), " houppiers prédits dans le tirage.")
  } else {
    ordre <- match(reprise$houppier_id_opencanopy, hp$houppier_id)
    if (anyNA(ordre) || !all(reprise$houppier_id_lidar %in% hl$houppier_id)) {
      stop("Les paires de ", o$paires, " n'existent pas dans ces houppiers.",
           call. = FALSE)
    }
  }

  res <- list()
  sans <- 0L
  for (j in seq_along(ordre)) {
    if (is.null(reprise) && length(res) == o$n) break
    i <- ordre[j]
    if (is.na(hp$ugf[i])) next
    k <- calage(hp$ugf[i])
    a <- sf::st_geometry(hp)[i] + k[c("est", "nord")]
    a <- sf::st_make_valid(sf::st_set_crs(a, sf::st_crs(hl)))
    c_l <- if (is.null(reprise)) unlist(sf::st_intersects(a, hl)) else
      match(reprise$houppier_id_lidar[j], hl$houppier_id)
    aire <- vapply(c_l, function(m) {
      s <- suppressWarnings(sf::st_intersection(a, sf::st_geometry(hl)[m]))
      if (length(s)) sum(as.numeric(sf::st_area(s))) else 0
    }, numeric(1))
    if (!length(aire) || (is.null(reprise) && max(aire) <= 0)) {
      sans <- sans + 1L
      next
    }
    m <- c_l[which.max(aire)]
    sl <- as.numeric(sf::st_area(sf::st_geometry(hl)[m]))
    sp <- as.numeric(sf::st_area(a))
    res[[length(res) + 1L]] <- list(
      paire = length(res) + 1L, u = hp$ugf[i], id_l = hl$houppier_id[m],
      id_p = hp$houppier_id[i], s_l = sl, s_p = sp, inter = max(aire),
      iou = max(aire) / (sl + sp - max(aire)), h_predite = hp$h_max[i],
      est = k[["est"]], nord = k[["nord"]],
      g_l = sf::st_geometry(hl)[m], g_p = a)
  }
  if (!length(res)) stop("Aucune paire de houppiers trouvée.", call. = FALSE)
  if (sans) message(sans, " houppiers prédits écartés : aucun houppier LiDAR dessous.")
  res
}

# --- Nuage de points ------------------------------------------------------

boite <- function(p) {
  b <- sf::st_bbox(c(p$g_l, p$g_p))
  c(b[["xmin"]] - MARGE_M, b[["ymin"]] - MARGE_M,
    b[["xmax"]] + MARGE_M, b[["ymax"]] + MARGE_M)
}

# Trois essais. Un transfert figé plus d'une minute est coupé quand le paquet
# curl est là ; un fichier interrompu ne passe jamais pour une dalle complète.
telecharger <- function(url, dest, essais = 3L) {
  tmp <- paste0(dest, ".partiel")
  vieux <- options(timeout = 1800)
  on.exit({
    options(vieux)
    unlink(tmp)
  })
  for (k in seq_len(essais)) {
    err <- tryCatch({
      if (requireNamespace("curl", quietly = TRUE)) {
        curl::curl_download(url, tmp, handle = curl::new_handle(
          connecttimeout = 30L, low_speed_limit = 1000L, low_speed_time = 60L,
          failonerror = TRUE))
      } else if (utils::download.file(url, tmp, mode = "wb", quiet = TRUE) != 0L) {
        stop("transfert interrompu")
      }
      NULL
    }, error = conditionMessage)
    if (is.null(err)) {
      file.rename(tmp, dest)
      return(invisible(dest))
    }
    message("    essai ", k, " échoué : ", err)
  }
  stop("Téléchargement échoué : ", url, call. = FALSE)
}

# Liste les dalles IGN qui couvrent les paires et télécharge les absentes.
dalles_ign <- function(boites, dossier) {
  e <- c(min(boites[, 1]), min(boites[, 2]), max(boites[, 3]), max(boites[, 4]))
  url <- paste0(WFS_IGN, "?SERVICE=WFS&VERSION=2.0.0&REQUEST=GetFeature&TYPENAMES=",
                COUCHE_IGN, "&OUTPUTFORMAT=application/json&SRSNAME=EPSG:2154&BBOX=",
                paste(sprintf("%.0f", e), collapse = ","), ",EPSG:2154")
  d <- sf::st_read(url, quiet = TRUE)
  if (!nrow(d)) {
    stop("L'IGN ne liste aucune dalle LiDAR HD sur cette zone.", call. = FALSE)
  }
  liens <- unique(stats::na.omit(d$url_npl))
  # Le nom d'une dalle porte son coin nord-ouest, en kilomètres
  nom <- basename(liens)
  km <- regmatches(nom, regexpr("[0-9]{4}_[0-9]{4}", nom))
  x0 <- as.numeric(substr(km, 1, 4)) * 1000
  y1 <- as.numeric(substr(km, 6, 9)) * 1000
  utile <- vapply(seq_along(km), function(i) {
    any(boites[, 3] >= x0[i] & boites[, 1] < x0[i] + 1000 &
          boites[, 4] > y1[i] - 1000 & boites[, 2] <= y1[i])
  }, logical(1))
  if (!any(utile)) stop("Aucune dalle IGN sous les houppiers.", call. = FALSE)
  liens <- liens[utile]
  dest <- file.path(dossier, basename(liens))
  a_prendre <- which(!file.exists(dest))
  message(length(liens), " dalles LiDAR HD utiles, ", length(a_prendre),
          " à télécharger (environ ", round(length(a_prendre) * 0.25, 1), " Go).")
  for (i in a_prendre) {
    message("  ", basename(liens[i]))
    telecharger(liens[i], dest[i])
  }
  dest
}

# Points autour de chaque paire. Chaque dalle n'est lue qu'une fois : lidR ne
# se sert pas de l'index COPC, une lecture par houppier serait bien plus longue.
extraire_nuage <- function(boites, fichiers) {
  morceaux <- vector("list", nrow(boites))
  for (f in fichiers) {
    h <- lidR::readLASheader(f)
    e <- c(h[["Min X"]], h[["Min Y"]], h[["Max X"]], h[["Max Y"]])
    ici <- which(boites[, 1] <= e[3] & boites[, 3] >= e[1] &
                   boites[, 2] <= e[4] & boites[, 4] >= e[2])
    if (!length(ici)) next
    message("Lecture de ", basename(f), " (", length(ici), " paires)")
    las <- lidR::readLAS(f, select = "xyzcirn", filter = sprintf(
      "-keep_xy %.2f %.2f %.2f %.2f", min(boites[ici, 1]), min(boites[ici, 2]),
      max(boites[ici, 3]), max(boites[ici, 4])))
    if (lidR::is.empty(las)) next
    d <- las@data
    for (i in ici) {
      k <- d$X >= boites[i, 1] & d$X <= boites[i, 3] &
        d$Y >= boites[i, 2] & d$Y <= boites[i, 4]
      morceaux[[i]] <- rbind(morceaux[[i]], as.data.frame(d[k, ]))
    }
    rm(las, d)
    gc()
  }
  morceaux
}

# Hauteur au-dessus du sol, triangulé entre les points classés sol.
hauteur_sol <- function(d, crs) {
  if (sum(d$Classification == 2L) < 3L) return(NULL)
  d$cle <- seq_len(nrow(d))
  # d[names(d)] : une copie, car lidR::LAS() transforme son entrée en data.table
  las <- suppressMessages(suppressWarnings(
    lidR::LAS(d[names(d)], crs = crs, check = FALSE)))
  las <- suppressWarnings(lidR::normalize_height(las, lidR::tin()))
  d$h <- NA_real_
  d$h[las@data$cle] <- las@data$Z
  d$cle <- NULL
  d
}

analyser_paire <- function(p, d, hl) {
  crs <- sf::st_crs(hl)
  d <- if (is.null(d)) NULL else hauteur_sol(d, crs)
  if (is.null(d)) {
    warning("Paire ", p$paire, " : pas assez de points sol, ignorée.", call. = FALSE)
    return(NULL)
  }
  d <- d[!is.na(d$h) & d$h > -1 & d$h < 60 & d$Classification %in% 1:5, ]
  pts <- sf::st_as_sf(d[c("X", "Y")], coords = 1:2, crs = crs)
  premier <- function(l) vapply(l, function(i) if (length(i)) i[1] else 0L, integer(1))
  voisins <- hl[unlist(sf::st_intersects(sf::st_union(c(p$g_l, p$g_p)), hl)), ]
  k <- premier(sf::st_intersects(pts, voisins))
  d$houppier_lidar <- 0L
  d$houppier_lidar[k > 0] <- as.integer(voisins$houppier_id[k])
  d$sous_l <- d$houppier_lidar == p$id_l
  d$sous_p <- lengths(sf::st_intersects(pts, p$g_p)) > 0
  if (!any(d$sous_l) || !any(d$sous_p)) {
    warning("Paire ", p$paire, " : aucun point sous un des houppiers, ignorée.",
            call. = FALSE)
    return(NULL)
  }
  d$nature <- ifelse(d$Classification == 2L, 1L, ifelse(d$h < 5, 2L,
    ifelse(d$sous_l, 3L, ifelse(d$houppier_lidar > 0L, 4L, 5L))))
  d$paire <- p$paire
  sommets <- sf::st_as_sf(sf::st_drop_geometry(voisins)[c("x_sommet", "y_sommet")],
                          coords = 1:2, crs = crs)
  list(d = d, sommets = sum(lengths(sf::st_intersects(sommets, p$g_p)) > 0))
}

# --- Sorties --------------------------------------------------------------

resumer <- function(p, a, nom_ugf) {
  un <- function(k, s) {
    x <- a$d[k, ]
    veg <- x$Classification != 2L
    c(points = nrow(x), points_par_m2 = nrow(x) / s, hauteur_max_points_m = max(x$h),
      pct_points_sol = 100 * mean(!veg),
      pct_points_0m5_a_5m = 100 * mean(veg & x$h >= 0.5 & x$h < 5),
      pct_points_5m_a_mi_hauteur = 100 * mean(veg & x$h >= 5 & x$h < max(x$h) / 2))
  }
  l <- un(a$d$sous_l, p$s_l)
  o <- un(a$d$sous_p, p$s_p)
  names(l) <- paste0(names(l), "_lidar")
  names(o) <- paste0(names(o), "_opencanopy")
  veg <- a$d[a$d$sous_p & a$d$Classification != 2L, ]
  part <- function(x) if (nrow(veg)) 100 * mean(x) else NA_real_
  data.frame(
    paire = p$paire, ugf = nom_ugf[p$u], houppier_id_lidar = p$id_l,
    houppier_id_opencanopy = p$id_p, surface_lidar_m2 = p$s_l,
    surface_opencanopy_m2 = p$s_p, intersection_m2 = p$inter,
    recouvrement_iou = p$iou, decalage_est_m = p$est, decalage_nord_m = p$nord,
    sommets_lidar_dans_houppier_opencanopy = a$sommets, as.list(l), as.list(o),
    hauteur_max_predite_opencanopy_m = p$h_predite,
    pct_vegetation_opencanopy_dans_autres_houppiers_lidar =
      part(veg$houppier_lidar > 0L & veg$houppier_lidar != p$id_l),
    pct_vegetation_opencanopy_hors_houppier_lidar = part(veg$houppier_lidar == 0L))
}

ecrire_laz <- function(d, chemin, crs) {
  x <- d[c("X", "Y", "Z", "Intensity", "ReturnNumber", "NumberOfReturns",
           "Classification")]
  # LAS 1.4, format 6 : le LiDAR HD compte plus de 7 retours par impulsion
  h <- lidR::LASheader(x)
  h@PHB[["Version Minor"]] <- 4L
  h@PHB[["Header Size"]] <- 375L
  h@PHB[["Offset to point data"]] <- 375L
  h@PHB[["Point Data Format ID"]] <- 6L
  h@PHB[["Point Data Record Length"]] <- 30L
  h@PHB[["Global Encoding"]][["WKT"]] <- TRUE
  las <- suppressMessages(suppressWarnings(lidR::LAS(x, h, check = FALSE)))
  lidR::st_crs(las) <- crs
  las <- lidR::add_lasattribute(las, as.integer(d$paire), "paire", "Paire")
  las <- lidR::add_lasattribute(las, round(d$h, 3), "hauteur_sol",
                                "Hauteur au-dessus du sol")
  las <- lidR::add_lasattribute(las, d$houppier_lidar, "houppier_lidar",
                                "Houppier LiDAR, 0 si aucun")
  suppressWarnings(lidR::writeLAS(las, chemin))
}

# Contour d'un houppier, centré, trous et parties séparés par des NA.
contour <- function(g, o) {
  xy <- as.data.frame(sf::st_coordinates(sf::st_cast(g, "MULTIPOLYGON")))
  do.call(rbind, lapply(
    split(xy, interaction(xy$L1, xy$L2, xy$L3, drop = TRUE)),
    function(x) rbind(cbind(x$X - o[1], x$Y - o[2]), NA)))
}

# Ce que montrent les deux vues d'une paire : au plus POINTS_MAX_VUE points.
preparer_vue <- function(p, a) {
  b <- boite(p)
  o <- c(b[1] + b[3], b[2] + b[4]) / 2
  vue <- function(k) {
    x <- a$d[k, ]
    if (nrow(x) > POINTS_MAX_VUE) x <- x[sort(sample.int(nrow(x), POINTS_MAX_VUE)), ]
    list(p = cbind(x$X - o[1], x$Y - o[2], pmax(x$h, 0)), k = x$nature)
  }
  list(a = vue(a$d$sous_l), b = vue(a$d$sous_p), cl = contour(p$g_l, o),
       co = contour(p$g_p, o))
}

ecrire_html <- function(vues, tab, chemin) {
  colonnes <- function(m) lapply(seq_len(ncol(m)), function(j) round(m[, j], 2))
  dat <- lapply(seq_along(vues), function(i) {
    v <- vues[[i]]
    t <- tab[i, ]
    list(info = lapply(list(
      paire = t$paire, ugf = as.character(t$ugf), sl = round(t$surface_lidar_m2, 1),
      so = round(t$surface_opencanopy_m2, 1), iou = round(t$recouvrement_iou, 2),
      na = t$sommets_lidar_dans_houppier_opencanopy, nl = t$points_lidar,
      no = t$points_opencanopy, ho = round(t$hauteur_max_points_m_opencanopy, 1),
      hp = round(t$hauteur_max_predite_opencanopy_m, 1)), jsonlite::unbox),
      cl = colonnes(v$cl), co = colonnes(v$co),
      a = list(p = colonnes(v$a$p), k = v$a$k - 1L),
      b = list(p = colonnes(v$b$p), k = v$b$k - 1L))
  })
  # Un nom d'UGF ne doit pas pouvoir fermer la balise <script>
  json <- function(x) gsub("</", "<\\/", as.character(
    jsonlite::toJSON(x, na = "null", digits = 2)), fixed = TRUE)
  # plotly.js : la copie du paquet R plotly si elle existe (page autonome),
  # sinon le CDN, et la page demande alors une connexion.
  js <- system.file("htmlwidgets", "lib", "plotlyjs", "plotly-latest.min.js",
                    package = "plotly")
  balise <- if (nzchar(js)) {
    c("<script>", readLines(js, warn = FALSE, encoding = "UTF-8"), "</script>")
  } else {
    message("Paquet R plotly absent : la vue 3D demandera une connexion Internet.")
    "<script src=\"https://cdn.jsdelivr.net/npm/plotly.js-gl3d-dist-min@2.35.2/plotly-gl3d.min.js\"></script>"
  }
  rayon <- ceiling(max(abs(unlist(lapply(vues, function(v) v[c("cl", "co")]))),
                       na.rm = TRUE)) + 1
  haut <- ceiling(max(vapply(vues, function(v) max(v$a$p[, 3], v$b$p[, 3]),
                             numeric(1)))) + 2
  page <- c(PAGE_DEBUT, balise, "<script>",
            paste0("const D=", json(dat), ",N=", json(NATURES), ",C=", json(COULEURS),
                   ",R=", rayon, ",H=", haut, ";"),
            PAGE_FIN)
  con <- file(chemin, "w", encoding = "UTF-8")
  on.exit(close(con))
  writeLines(page, con)
}

PAGE_DEBUT <- r"---(<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Points LiDAR sous les houppiers</title><style>
body{font:15px/1.45 system-ui,sans-serif;margin:0;padding:16px;background:#fff;color:#1c1c1c}
h1{font-size:20px;margin:0 0 8px}
.b{display:flex;gap:8px;align-items:center;flex-wrap:wrap;margin:8px 0}
button,select{font:inherit;padding:6px 12px;border:1px solid #888;border-radius:6px;background:#fff;color:inherit}
.v{display:grid;grid-template-columns:1fr 1fr;gap:12px}
@media(max-width:760px){.v{grid-template-columns:1fr}}
.v h2{font-size:15px;margin:4px 0;font-weight:600}
.g{height:62vh;min-height:380px;border:1px solid #ddd}
label{margin-right:12px;white-space:nowrap}
i{display:inline-block;width:11px;height:11px;border-radius:50%;margin:0 4px}
</style></head><body>
<h1>Points LiDAR sous les paires de houppiers</h1>
<div class="b"><button id="m" aria-label="Paire précédente">◀</button>
<select id="s" aria-label="Paire"></select>
<button id="n" aria-label="Paire suivante">▶</button><span id="t"></span></div>
<div class="b" id="l"></div>
<div class="v"><div><h2 id="ha"></h2><div class="g" id="a"></div></div>
<div><h2 id="hb"></h2><div class="g" id="b"></div></div></div>
<p>Trait bleu au sol : contour LiDAR HD. Trait noir : contour Open-Canopy.
Glisser pour tourner, molette pour zoomer ; les deux vues tournent ensemble.
Hauteurs au-dessus du sol. Au plus 4 000 points par vue.</p>)---"

PAGE_FIN <- r"---(const $=i=>document.getElementById(i),fr=x=>String(x).replace('.',','),on=N.map(()=>1);
let cam={eye:{x:.9,y:-1.5,z:.45}},lie=false;
D.forEach((d,i)=>$('s').add(new Option('Paire '+d.info.paire+' (UGF '+d.info.ugf+')',i)));
N.forEach((n,i)=>{const e=document.createElement('label');
e.innerHTML='<input type="checkbox" checked><i style="background:'+C[i]+'"></i>'+n;
e.firstChild.onchange=x=>{on[i]=x.target.checked;dessiner()};$('l').append(e)});
function dessiner(){const d=D[$('s').value],f=d.info;
for(const e of ['a','b']){const T=[];
N.forEach((n,i)=>{if(!on[i])return;const x=[],y=[],z=[];
d[e].k.forEach((k,j)=>{if(k==i){x.push(d[e].p[0][j]);y.push(d[e].p[1][j]);z.push(d[e].p[2][j])}});
T.push({type:'scatter3d',mode:'markers',x,y,z,name:n,marker:{size:2,color:C[i]},
hovertemplate:n+'<br>hauteur %{z:.1f} m<extra></extra>'})});
[['cl','#1F6FA8'],['co','#000']].forEach(c=>T.push({type:'scatter3d',mode:'lines',
x:d[c[0]][0],y:d[c[0]][1],z:d[c[0]][0].map(v=>v==null?null:0),line:{color:c[1],width:5},hoverinfo:'skip'}));
Plotly.react(e,T,{showlegend:false,margin:{l:0,r:0,t:0,b:0},uirevision:'u',
scene:{camera:cam,aspectmode:'data',xaxis:{title:{text:'Est (m)'},range:[-R,R]},
yaxis:{title:{text:'Nord (m)'},range:[-R,R]},zaxis:{title:{text:'Hauteur (m)'},range:[0,H]}}},
{displaylogo:false,responsive:true})}
$('ha').textContent='Emprise LiDAR HD : '+fr(f.sl)+' m², '+f.nl+' points';
$('hb').textContent='Emprise Open-Canopy : '+fr(f.so)+' m², '+f.no+' points';
$('t').textContent='Recouvrement '+fr(f.iou)+' · '+f.na+
' sommet(s) LiDAR dans le houppier Open-Canopy · hauteur maximale dans cette emprise : '+
fr(f.ho)+' m au LiDAR, '+fr(f.hp)+' m prédits'}
dessiner();
for(const [e,o] of [['a','b'],['b','a']])$(e).on('plotly_relayout',v=>{
const c=v['scene.camera'];if(!c||lie)return;cam=c;lie=true;
Plotly.relayout(o,{'scene.camera':c}).then(()=>lie=false)});
$('s').onchange=dessiner;
const aller=k=>{const s=$('s');s.selectedIndex=(s.selectedIndex+k+s.length)%s.length;dessiner()};
$('m').onclick=()=>aller(-1);$('n').onclick=()=>aller(1);
</script></body></html>)---"

# Vue en perspective cavalière : cinq paires au plus, LiDAR en haut.
ecrire_png <- function(vues, tab, chemin) {
  o <- order(tab$recouvrement_iou)
  q <- if (length(o) <= 5L) o else
    o[pmin(length(o), floor((seq_len(5) - 0.5) * length(o) / 5) + 1L)]
  r <- max(abs(unlist(lapply(vues[q], function(v) v[c("cl", "co")]))), na.rm = TRUE)
  haut <- max(20, vapply(vues[q], function(v) max(v$a$p[, 3], v$b$p[, 3]), numeric(1)))
  proj <- function(m, z) cbind(0.87 * m[, 1] + 0.5 * m[, 2],
                               z + 0.25 * (0.87 * m[, 2] - 0.5 * m[, 1]))
  grDevices::png(chemin, width = 480 * length(q), height = 1400, res = 200)
  on.exit(grDevices::dev.off())
  graphics::layout(rbind(matrix(seq_len(2 * length(q)), 2),
                         rep(2 * length(q) + 1L, length(q))), heights = c(1, 1, 0.28))
  graphics::par(mar = c(0.5, 2.6, 2.6, 0.2), mgp = c(1.6, 0.5, 0), las = 1)
  for (i in q) for (e in c("a", "b")) {
    v <- vues[[i]]
    graphics::plot(NA, xlim = c(-1.2, 1.2) * r, ylim = c(-0.3 * r, haut + 1), asp = 1,
                   axes = FALSE, xlab = "", ylab = "Hauteur (m)")
    graphics::axis(2, at = seq(0, haut, 5))
    graphics::title(if (e == "a") sprintf("Paire %d (%s)\nLiDAR HD", tab$paire[i],
      sub(".", ",", sprintf("%.2f", tab$recouvrement_iou[i]), fixed = TRUE)) else
        "Open-Canopy", cex.main = 0.9, font.main = 1)
    x <- v[[e]]
    ordre <- order(-x$p[, 2])
    graphics::points(proj(x$p, x$p[, 3])[ordre, , drop = FALSE], pch = 16, cex = 0.25,
                     col = COULEURS[x$k[ordre]])
    graphics::lines(proj(v$cl, 0), col = COULEURS[3], lwd = 1.5)
    graphics::lines(proj(v$co, 0), lwd = 1.5, lty = 2)
  }
  graphics::par(mar = c(0, 0, 0, 0))
  graphics::plot.new()
  graphics::legend("center", c(NATURES, "Contour LiDAR HD", "Contour Open-Canopy"),
                   col = c(COULEURS, COULEURS[3], "black"),
                   pch = c(rep(16, 5), NA, NA), lty = c(rep(NA, 5), 1, 2),
                   ncol = min(4, length(q) + 1), bty = "n", cex = 0.85)
}

# --- Enchaînement ---------------------------------------------------------

principal <- function(args = commandArgs(trailingOnly = TRUE)) {
  o <- lire_arguments(args)
  for (p in c("nemeton", "lidR", "sf", "terra", "jsonlite")) {
    if (!requireNamespace(p, quietly = TRUE)) {
      stop("Le paquet R ", p, " est nécessaire.", call. = FALSE)
    }
  }
  dir.create(o$nuage, recursive = TRUE, showWarnings = FALSE)
  dir.create(o$sortie, recursive = TRUE, showWarnings = FALSE)

  brut <- terra::rast(o$mnh_lidar)[[1]]
  ugf <- sf::st_transform(sf::st_read(o$ugf, quiet = TRUE), terra::crs(brut))
  ugf <- sf::st_make_valid(ugf)
  if (!is.null(o$champ) && !o$champ %in% names(ugf)) {
    stop("Colonne absente des UGF : ", o$champ, call. = FALSE)
  }
  nom_ugf <- if (is.null(o$champ)) seq_len(nrow(ugf)) else ugf[[o$champ]]

  message("Houppiers du MNH LiDAR...")
  hl <- lire_houppiers(o$h_lidar, o$mnh_lidar, ugf)
  # Le modèle prédit est ramené à la maille du LiDAR avant segmentation
  e <- terra::ext(terra::vect(sf::st_buffer(sf::st_as_sfc(sf::st_bbox(ugf)), 60)))
  if (isTRUE(all.equal(terra::res(brut), c(RES_M, RES_M)))) {
    # Déjà à la bonne maille : on garde sa grille, sans rééchantillonner
    lidar <- terra::extend(terra::crop(brut, e), e)
  } else {
    lidar <- terra::resample(brut, terra::rast(
      terra::align(e, RES_M), resolution = RES_M, crs = terra::crs(brut)), "bilinear")
  }
  gabarit <- terra::rast(lidar)
  lidar <- terra::ifel(is.na(lidar) | lidar < 0 | lidar > 70, 0, lidar)
  predit <- terra::rast(o$mnh_predit)[[1]]
  predit <- if (terra::same.crs(predit, gabarit)) {
    terra::resample(predit, gabarit, "bilinear")
  } else terra::project(predit, gabarit, "bilinear")
  f_predit <- tempfile(fileext = ".tif")
  terra::writeRaster(predit, f_predit)
  on.exit(unlink(f_predit), add = TRUE)
  message("Houppiers du MNH prédit...")
  hp <- lire_houppiers(o$h_predits, f_predit, ugf)
  if (!nrow(hl) || !nrow(hp)) stop("Aucun houppier découpé.", call. = FALSE)
  predit <- terra::ifel(is.na(predit), 0, predit)

  message("Tirage et recalage...")
  paires <- choisir_paires(o, ugf, lidar, predit, hl, hp)
  boites <- do.call(rbind, lapply(paires, boite))
  fichiers <- if (o$hors_ligne) {
    list.files(o$nuage, "\\.la[sz]$", full.names = TRUE, ignore.case = TRUE)
  } else dalles_ign(boites, o$nuage)
  if (!length(fichiers)) stop("Aucun nuage dans ", o$nuage, call. = FALSE)
  nuages <- extraire_nuage(boites, fichiers)

  ana <- lapply(seq_along(paires), function(i)
    analyser_paire(paires[[i]], nuages[[i]], hl))
  bon <- !vapply(ana, is.null, logical(1))
  if (!any(bon)) stop("Aucun point extrait sous les houppiers.", call. = FALSE)
  paires <- paires[bon]
  ana <- ana[bon]
  tab <- do.call(rbind, Map(function(p, a) resumer(p, a, nom_ugf), paires, ana))

  sortie <- function(f) file.path(o$sortie, f)
  arrondi <- tab
  num <- vapply(arrondi, is.double, logical(1))
  arrondi[num] <- lapply(arrondi[num], round, 2)
  utils::write.csv(arrondi, sortie("houppiers.csv"), row.names = FALSE)
  tout <- do.call(rbind, lapply(ana, `[[`, "d"))
  ecrire_laz(tout[tout$sous_l, ], sortie("points_lidar.laz"), sf::st_crs(hl))
  ecrire_laz(tout[tout$sous_p, ], sortie("points_opencanopy.laz"), sf::st_crs(hl))
  set.seed(o$graine)
  vues <- Map(preparer_vue, paires, ana)
  ecrire_html(vues, tab, sortie("houppiers_3d.html"))
  ecrire_png(vues, tab, sortie("houppiers_3d.png"))

  message(sprintf(paste0(
    "%d paires. Surface médiane : %.0f m² au LiDAR, %.0f m² prédits. ",
    "Recouvrement médian %.2f. %d houppiers prédits contiennent au moins deux ",
    "sommets LiDAR."), nrow(tab), stats::median(tab$surface_lidar_m2),
    stats::median(tab$surface_opencanopy_m2), stats::median(tab$recouvrement_iou),
    sum(tab$sommets_lidar_dans_houppier_opencanopy >= 2)))
  message("Résultats dans ", normalizePath(o$sortie))
  invisible(tab)
}

# Lancé par Rscript : on exécute. Lu par source() : on ne fait que définir.
if (sys.nframe() == 0L) principal()
