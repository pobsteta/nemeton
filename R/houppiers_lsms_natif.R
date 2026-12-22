# ============================================================
# houppiers_lsms_natif.R — LSMS sans Orfeo ToolBox (spec 051 section 9)
# ------------------------------------------------------------
# Portage des etapes 1 a 3 de `LargeScaleMeanShift` (OTB 9.1.1, CNES,
# Apache-2.0) : noyau Rust `src/rust/src/meanshift.rs`, et ici le repli en R pur
# qui doit rendre les memes etiquettes (ADR 0003 de nemetonplateforme). C'est ce
# repli qui sert sous Windows, ou le noyau n'est pas compile. L'etape 4
# (vectorisation) est faite par terra pour les deux.
#
# Reference : Michel, Youssefi & Grizonnet (2015), IEEE TGRS 53(2), 952-964,
# doi:10.1109/TGRS.2014.2330857.
# ============================================================

.LSMS_SEUIL <- 0.1
.LSMS_MAX_ITER <- 100L

.lsms_rust_disponible <- function() {
  nemeton_rust_disponible() && !is.null(.rust_routine("rust_lsms"))
}

# Nombre de fils du noyau Rust : option `nemeton.lsms_fils`, sinon tous les coeurs.
.lsms_fils <- function() {
  f <- getOption("nemeton.lsms_fils", NULL)
  if (is.null(f)) f <- parallel::detectCores()
  if (length(f) != 1L || is.na(f) || f < 1) 1L else as.integer(f)
}


# Etiquettes LSMS d'une matrice `v` (pixels ligne par ligne x bandes) : 1..n
# dans l'ordre de lecture, 0 pour un pixel manquant.
.lsms_etiquettes <- function(v, larg, haut, spatialr, ranger, minsize,
                             moteur = c("rust", "r")) {
  moteur <- match.arg(moteur)
  storage.mode(v) <- "double"
  if (identical(moteur, "r")) {
    return(.lsms_etiquettes_r(v, larg, haut, spatialr, ranger, minsize))
  }
  r <- .Call(.rust_routine("rust_lsms"), as.vector(v), as.integer(larg),
             as.integer(haut), as.double(spatialr), as.double(ranger),
             as.integer(minsize), .lsms_fils())
  if (inherits(r, "extendr_error")) {
    cli::cli_abort("The Rust LSMS engine failed: {conditionMessage(r)}")
  }
  r
}


# Arrondi en simple precision : OTB echange ses images intermediaires en float.
.lsms_float <- function(x) {
  readBin(writeBin(as.double(x), raw(), size = 4L), "double", length(x), size = 4L)
}


.lsms_etiquettes_r <- function(v, larg, haut, spatialr, ranger, minsize) {
  n <- larg * haut
  nb <- ncol(v)
  ok <- rowSums(!is.finite(v)) == 0
  if (!any(ok)) return(integer(n))
  v[!ok, ] <- 1e30                       # trop loin de tout pour peser

  # 1. Lissage : boule jointe espace + spectre, sur les pixels encore actifs.
  # Memes expressions que le noyau Rust, pour les memes arrondis au bord. Les
  # bandes sont des vecteurs separes : bien plus rapide que des lignes de matrice.
  x0 <- (seq_len(n) - 1L) %% larg
  y0 <- (seq_len(n) - 1L) %/% larg
  px <- as.double(x0)
  py <- as.double(y0)
  bandes <- lapply(seq_len(nb), function(b) v[, b])
  p <- bandes
  is <- 1 / (spatialr * spatialr)
  ir <- 1 / (ranger * ranger)
  actifs <- which(ok)
  r <- ceiling(spatialr) + 1L
  fen <- expand.grid(dx = -r:r, dy = -r:r)
  # Un decalage plus loin que cela sort de la boule pour tous les pixels.
  fen <- fen[fen$dx^2 + fen$dy^2 <= (spatialr + 1)^2, ]
  for (it in seq_len(.LSMS_MAX_ITER)) {
    ax <- px[actifs]
    ay <- py[actifs]
    ab <- lapply(p, `[`, actifs)
    cx <- floor(ax + 0.5)
    cy <- floor(ay + 0.5)
    poids <- sx <- sy <- numeric(length(actifs))
    sb <- rep(list(poids), nb)
    for (f in seq_len(nrow(fen))) {
      x <- cx + fen$dx[f]
      y <- cy + fen$dy[f]
      ex <- x - ax
      ey <- y - ay
      cellule <- y * larg + x + 1
      dehors <- x < 0 | x >= larg | y < 0 | y >= haut
      cellule[dehors] <- 1
      e <- vector("list", nb)
      q <- 0
      for (b in seq_len(nb)) {
        e[[b]] <- bandes[[b]][cellule] - ab[[b]]
        q <- q + e[[b]] * e[[b]]
      }
      w <- (q * ir + ex * ex * is <= 1 - ey * ey * is) & !dehors
      poids <- poids + w
      sx <- sx + w * ex
      sy <- sy + w * ey
      for (b in seq_len(nb)) sb[[b]] <- sb[[b]] + w * e[[b]]
    }
    poids <- pmax(poids, 1)
    sx <- sx / poids
    sy <- sy / poids
    px[actifs] <- ax + sx
    py[actifs] <- ay + sy
    norme <- sx * sx + sy * sy
    for (b in seq_len(nb)) {
      m <- sb[[b]] / poids
      p[[b]][actifs] <- ab[[b]] + m
      norme <- norme + m * m
    }
    actifs <- actifs[norme >= .LSMS_SEUIL]
    if (!length(actifs)) break
  }
  dep <- cbind(.lsms_float(px - x0), .lsms_float(py - y0))
  p <- vapply(p, .lsms_float, numeric(n))
  dim(p) <- c(n, nb)

  # 2. Composantes 4-connexes, avec la MOITIE des deux rayons (choix d'OTB).
  i <- seq_len(n)
  g <- rbind(cbind(i[x0 < larg - 1], i[x0 < larg - 1] + 1L),
             cbind(i[y0 < haut - 1], i[y0 < haut - 1] + larg))
  g <- g[ok[g[, 1L]] & ok[g[, 2L]], , drop = FALSE]
  ecart <- function(m) {
    sqrt(rowSums((m[g[, 1L], , drop = FALSE] - m[g[, 2L], , drop = FALSE])^2))
  }
  lie <- ecart(p) < ranger / 2 & ecart(dep) < spatialr / 2
  rac <- .lsms_composantes(n, g[lie, , drop = FALSE])
  lab <- integer(n)
  lab[ok] <- match(rac[ok], unique(rac[ok]))

  # 3. Petites regions.
  bord <- cbind(lab[g[, 1L]], lab[g[, 2L]])
  lut <- .lsms_fusion_r(v[ok, , drop = FALSE], lab[ok], bord, minsize)
  lab[ok] <- lut[lab[ok]]
  lab[ok] <- match(lab[ok], unique(lab[ok]))
  lab
}


# Plus petit indice de chaque composante connexe : accrochage au plus petit
# voisin puis raccourci des chemins, jusqu'a stabilite.
.lsms_composantes <- function(n, g) {
  p <- seq_len(n)
  while (nrow(g)) {
    a <- p[g[, 1L]]
    b <- p[g[, 2L]]
    diff <- a != b
    if (!any(diff)) break
    g <- g[diff, , drop = FALSE]
    bas <- pmin(a, b)[diff]
    haut <- pmax(a, b)[diff]
    o <- order(haut, bas)
    prem <- !duplicated(haut[o])
    p[haut[o][prem]] <- bas[o][prem]
    repeat {
      q <- p[p]
      if (identical(q, p)) break
      p <- q
    }
  }
  p
}


# Une passe par taille croissante. Tous les voisins sont choisis sur les
# moyennes du DEBUT de passe ; fusions et moyennes sont mises a jour ensuite.
.lsms_fusion_r <- function(v, lab, bord, minsize) {
  nr <- max(lab)
  pop <- tabulate(lab, nr)
  som <- unname(rowsum(v, lab, reorder = TRUE))
  lut <- seq_len(nr)
  bord <- unique(bord[bord[, 1L] != bord[, 2L], , drop = FALSE])
  bord <- rbind(bord, bord[, 2:1, drop = FALSE])
  taille <- 0L
  repeat {
    reste <- pop[pop > taille & pop < minsize]
    if (!length(reste) || !nrow(bord)) break
    taille <- min(reste)
    e <- bord[pop[bord[, 1L]] == taille, , drop = FALSE]
    if (!nrow(e)) next
    dist <- rowSums((som[e[, 1L], , drop = FALSE] / pop[e[, 1L]] -
                       som[e[, 2L], , drop = FALSE] / pop[e[, 2L]])^2)
    o <- order(e[, 1L], dist, e[, 2L])
    choix <- e[o, , drop = FALSE][!duplicated(e[o, 1L]), , drop = FALSE]
    rac <- .lsms_composantes(nr, choix)
    bouge <- which(rac != seq_len(nr))
    s <- rowsum(cbind(pop[bouge], som[bouge, , drop = FALSE]), rac[bouge])
    k <- as.integer(rownames(s))
    pop[k] <- pop[k] + s[, 1L]
    som[k, ] <- som[k, , drop = FALSE] + s[, -1L, drop = FALSE]
    pop[bouge] <- 0L
    lut <- rac[lut]
    bord[] <- rac[bord]
    bord <- unique(bord[bord[, 1L] != bord[, 2L], , drop = FALSE])
  }
  lut
}


# Segments LSMS d'une image, en polygones : meme geometrie que la sortie d'OTB
# (contours des pixels), un polygone par region.
.lsms_natif_polygones <- function(image, lsms, moteur) {
  nb <- terra::nlyr(image)
  if (nb > 8L) {
    cli::cli_abort("The native LSMS engines take 1 to 8 bands, not {nb}.")
  }
  lab <- .lsms_etiquettes(terra::values(image), terra::ncol(image),
                          terra::nrow(image), lsms$spatialr, lsms$ranger,
                          lsms$minsize, moteur)
  lab[lab == 0L] <- NA_integer_
  seg <- terra::rast(image, nlyrs = 1L)
  terra::values(seg) <- lab
  names(seg) <- "label"
  if (all(is.na(lab))) {
    return(sf::st_sf(label = integer(0),
                     geometry = sf::st_sfc(crs = sf::st_crs(terra::crs(image)))))
  }
  sf::st_as_sf(terra::as.polygons(seg, dissolve = TRUE))
}
