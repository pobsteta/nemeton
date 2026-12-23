# ============================================================
# houppiers_lsms_natif.R — LSMS sans Orfeo ToolBox (spec 051 section 9)
# ------------------------------------------------------------
# Portage des etapes 1 a 3 de `LargeScaleMeanShift` (OTB 9.1.1, CNES,
# Apache-2.0) : noyau Rust `src/rust/src/meanshift.rs`, et ici le repli en R pur
# qui doit rendre les memes etiquettes (ADR 0003 de nemetonplateforme). C'est ce
# repli qui sert sous Windows, ou le noyau n'est pas compile. L'etape 4
# (vectorisation) est faite par terra pour les deux. L'image est traitee par
# tuiles, au resultat identique a celui de l'image entiere (section 10).
#
# Reference : Michel, Youssefi & Grizonnet (2015), IEEE TGRS 53(2), 952-964,
# doi:10.1109/TGRS.2014.2330857.
#
# Code d'origine : Copyright (C) 2005-2024 Centre National d'Etudes Spatiales
# (CNES), licence Apache, version 2.0 (`inst/licenses/OTB-LICENSE`,
# `inst/licenses/OTB-NOTICE`). MODIFIE par nemeton : reecrit de C++ en R, tuilage
# et raccord propres a nemeton. Ces modifications sont sous GPL-3.
# ============================================================

.LSMS_SEUIL <- 0.1
.LSMS_MAX_ITER <- 100L

.lsms_rust_disponible <- function() {
  nemeton_rust_disponible() && !is.null(.rust_routine("rust_lsms_tuile"))
}

# Nombre de fils du noyau Rust : option `nemeton.lsms_fils`, sinon tous les coeurs.
.lsms_fils <- function() {
  f <- getOption("nemeton.lsms_fils", NULL)
  if (is.null(f)) f <- parallel::detectCores()
  if (length(f) != 1L || is.na(f) || f < 1) 1L else as.integer(f)
}


# Etapes 1 et 2 sur une tuile. `v` : la fenetre lue (pixels ligne par ligne x
# bandes) ; `geo` : fenetre (x0, y0, larg, haut), coeur avec debord (idem), coeur
# sans debord (larg, haut), image entiere (larg, haut), pixels comptes depuis 0.
# Rend `etiquettes` (0 = pixel manquant), la table des regions du coeur
# (`taille`, `somme`, `premier`), les `paires` voisines (a la suite) et `sortie`,
# vrai si un mode a eu besoin de pixels au-dela de la fenetre.
.lsms_tuile <- function(v, geo, spatialr, ranger, moteur = c("rust", "r")) {
  moteur <- match.arg(moteur)
  storage.mode(v) <- "double"
  if (identical(moteur, "r")) return(.lsms_tuile_r(v, geo, spatialr, ranger))
  .lsms_verifier(.Call(.rust_routine("rust_lsms_tuile"), as.vector(v),
                       as.integer(geo), as.double(spatialr), as.double(ranger),
                       .lsms_fils()))
}


# Etape 3 : raccord des tuiles et fusion des petites regions, sur la table des
# regions de toutes les tuiles (numerotees a la suite). Rend l'etiquette finale
# de chaque region, 1..m dans l'ordre de lecture de l'image.
.lsms_assembler <- function(taille, somme, premier, paires, raccords, minsize,
                            moteur = c("rust", "r")) {
  moteur <- match.arg(moteur)
  if (!length(taille)) return(integer(0))
  if (identical(moteur, "r")) {
    return(.lsms_assembler_r(taille, somme, premier, paires, raccords, minsize))
  }
  .lsms_verifier(.Call(.rust_routine("rust_lsms_assembler"), as.double(taille),
                       as.double(somme), as.double(premier), as.integer(paires),
                       as.integer(raccords), as.integer(minsize)))
}

.lsms_verifier <- function(r) {
  if (inherits(r, "extendr_error")) {
    cli::cli_abort("The Rust LSMS engine failed: {conditionMessage(r)}")
  }
  r
}


# Segmente une image par tuiles. Le resultat ne depend ni de `cote` ni de
# `marge` : c'est celui de l'image entiere. `lire(x0, y0, larg, haut)` rend une
# fenetre (pixels ligne par ligne x bandes) ; `ecrire(y0, haut, etiquettes)`
# recoit les etiquettes finales, bande de lignes par bande de lignes. En memoire :
# une fenetre, et la table des regions ; les etiquettes provisoires sont sur disque.
.lsms_par_tuiles <- function(lire, ecrire, larg, haut, nb, spatialr, ranger,
                             minsize, moteur, cote = 2000L, marge = NULL) {
  cote <- as.integer(cote)
  # Dix rayons : assez pour presque toutes les tuiles, sinon elles sont relues.
  if (is.null(marge)) marge <- ceiling(10 * spatialr)
  xs <- seq.int(0L, larg - 1L, by = cote)
  ys <- seq.int(0L, haut - 1L, by = cote)
  dossier <- tempfile("lsms_tuiles_")
  dir.create(dossier)
  on.exit(unlink(dossier, recursive = TRUE), add = TRUE)
  fichier <- function(i, j) file.path(dossier, sprintf("%d_%d.bin", i, j))

  taille <- somme <- premier <- paires <- raccords <- list()
  base <- 0L
  haut_prec <- vector("list", length(xs))     # debord bas de la rangee du dessus
  for (j in seq_along(ys)) {
    debord_droit <- NULL
    haut_cour <- vector("list", length(xs))
    for (i in seq_along(xs)) {
      pl <- min(cote, larg - xs[i])
      ph <- min(cote, haut - ys[j])
      cl <- min(pl + 1L, larg - xs[i])
      ch <- min(ph + 1L, haut - ys[j])
      m <- marge
      repeat {
        fx <- max(0L, xs[i] - m)
        fy <- max(0L, ys[j] - m)
        fl <- min(larg, xs[i] + cl + m) - fx
        fh <- min(haut, ys[j] + ch + m) - fy
        t <- .lsms_tuile(lire(fx, fy, fl, fh),
                         c(fx, fy, fl, fh, xs[i], ys[j], cl, ch, pl, ph, larg, haut),
                         spatialr, ranger, moteur)
        if (!t$sortie) break
        m <- 2 * m + 1                        # un mode est parti plus loin
      }
      lab <- matrix(t$etiquettes, nrow = cl)  # colonne de la matrice = ligne d'image
      lab[lab > 0L] <- lab[lab > 0L] + base
      # Raccords : le debord d'une tuile est le coeur de ses voisines.
      paire <- function(a, b) {
        k <- a > 0L & b > 0L
        unique(cbind(a[k], b[k]))
      }
      if (!is.null(debord_droit)) {
        raccords[[length(raccords) + 1L]] <- paire(debord_droit, lab[1L, ])
      }
      if (!is.null(haut_prec[[i]])) {
        raccords[[length(raccords) + 1L]] <- paire(haut_prec[[i]], lab[seq_len(pl), 1L])
      }
      # Toute la hauteur, coin compris : la voisine de droite a le meme debord bas.
      debord_droit <- if (cl > pl) lab[cl, ]
      if (ch > ph) haut_cour[[i]] <- lab[seq_len(pl), ch]
      con <- file(fichier(i, j), "wb")
      writeBin(as.vector(lab[seq_len(pl), seq_len(ph)]), con)
      close(con)
      k <- length(taille) + 1L
      taille[[k]] <- t$taille
      somme[[k]] <- t$somme
      premier[[k]] <- t$premier
      paires[[k]] <- t$paires + base
      if (base + length(t$taille) > .Machine$integer.max - 1) {
        cli::cli_abort("Too many LSMS regions: raise {.arg resolution_image}.")
      }
      base <- base + length(t$taille)
    }
    haut_prec <- haut_cour
  }
  raccords <- do.call(rbind, raccords)
  lut <- c(0L, .lsms_assembler(
    unlist(taille), unlist(somme), unlist(premier), as.integer(unlist(paires)),
    if (is.null(raccords)) integer(0) else as.vector(t(raccords)), minsize, moteur))

  for (j in seq_along(ys)) {
    ph <- min(cote, haut - ys[j])
    bande <- lapply(seq_along(xs), function(i) {
      pl <- min(cote, larg - xs[i])
      matrix(readBin(fichier(i, j), "integer", pl * ph), nrow = pl)
    })
    ecrire(ys[j], ph, lut[as.vector(do.call(rbind, bande)) + 1L])
  }
  invisible(max(lut))
}


# Etiquettes LSMS d'une matrice `v` (pixels ligne par ligne x bandes) : 1..n
# dans l'ordre de lecture, 0 pour un pixel manquant.
.lsms_etiquettes <- function(v, larg, haut, spatialr, ranger, minsize,
                             moteur = c("rust", "r"), cote = 2000L, marge = NULL) {
  moteur <- match.arg(moteur)
  out <- integer(larg * haut)
  .lsms_par_tuiles(
    lire = function(x0, y0, l, h) {
      v[rep(seq_len(h) - 1 + y0, each = l) * larg + rep(seq_len(l) + x0, h), ,
        drop = FALSE]
    },
    ecrire = function(y0, h, e) out[y0 * larg + seq_along(e)] <<- e,
    larg, haut, ncol(v), spatialr, ranger, minsize, moteur, cote, marge)
  out
}


# Arrondi en simple precision : OTB echange ses images intermediaires en float.
.lsms_float <- function(x) {
  readBin(writeBin(as.double(x), raw(), size = 4L), "double", length(x), size = 4L)
}


.lsms_tuile_r <- function(v, geo, spatialr, ranger) {
  fx <- geo[1]; fy <- geo[2]; fl <- geo[3]; fh <- geo[4]
  cx <- geo[5]; cy <- geo[6]; larg <- geo[7]; haut <- geo[8]
  n <- larg * haut                       # pixels du coeur, debord compris
  nb <- ncol(v)
  ok_v <- rowSums(!is.finite(v)) == 0
  x0 <- (seq_len(n) - 1L) %% larg
  y0 <- (seq_len(n) - 1L) %/% larg
  rang <- (y0 + cy - fy) * fl + x0 + cx - fx + 1   # pixel du coeur dans la fenetre
  ok <- ok_v[rang]
  if (!any(ok)) {
    return(list(etiquettes = integer(n), taille = numeric(0), somme = numeric(0),
                premier = numeric(0), paires = integer(0), sortie = FALSE))
  }
  ok <- unname(ok)
  v[!ok_v, ] <- 1e30                       # trop loin de tout pour peser

  # 1. Lissage : boule jointe espace + spectre, sur les pixels encore actifs.
  # Memes expressions que le noyau Rust, pour les memes arrondis au bord. Les
  # bandes sont des vecteurs separes : bien plus rapide que des lignes de matrice.
  # Positions en coordonnees de l'image entiere : memes arrondis dans chaque tuile.
  px <- as.double(x0 + cx)
  py <- as.double(y0 + cy)
  bandes <- lapply(seq_len(nb), function(b) v[, b])
  p <- lapply(bandes, `[`, rang)
  deborde <- function(q, o, l, total) {
    h <- spatialr + 1e-6
    (o > 0 && any(q - h < o)) || (o + l < total && any(q + h > o + l - 1))
  }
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
    if (deborde(ax, fx, fl, geo[11]) || deborde(ay, fy, fh, geo[12])) {
      return(list(sortie = TRUE))
    }
    ab <- lapply(p, `[`, actifs)
    ix <- floor(ax + 0.5)
    iy <- floor(ay + 0.5)
    poids <- sx <- sy <- numeric(length(actifs))
    sb <- rep(list(poids), nb)
    for (f in seq_len(nrow(fen))) {
      x <- ix + fen$dx[f]
      y <- iy + fen$dy[f]
      ex <- x - ax
      ey <- y - ay
      cellule <- (y - fy) * fl + x - fx + 1
      dehors <- x < fx | x >= fx + fl | y < fy | y >= fy + fh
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
  dep <- cbind(.lsms_float(px - (x0 + cx)), .lsms_float(py - (y0 + cy)))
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

  # Table des regions, sur le coeur sans le debord.
  nr <- max(lab)
  coeur <- which(ok & x0 < geo[9] & y0 < geo[10])
  taille <- as.double(tabulate(lab[coeur], nr))
  som <- matrix(0, nr, nb)
  s <- rowsum(v[rang[coeur], , drop = FALSE], lab[coeur])
  som[as.integer(rownames(s)), ] <- s
  premier <- rep(Inf, nr)
  prem <- coeur[!duplicated(lab[coeur])]
  premier[lab[prem]] <- (y0[prem] + cy) * geo[11] + x0[prem] + cx
  paires <- cbind(lab[g[, 1L]], lab[g[, 2L]])
  paires <- paires[paires[, 1L] != paires[, 2L], , drop = FALSE]
  paires <- unique(cbind(pmin(paires[, 1L], paires[, 2L]),
                         pmax(paires[, 1L], paires[, 2L])))
  list(etiquettes = lab, taille = taille, somme = as.vector(t(som)),
       premier = premier, paires = as.vector(t(paires)), sortie = FALSE)
}


.lsms_assembler_r <- function(taille, somme, premier, paires, raccords, minsize) {
  n <- length(taille)
  couples <- function(x) matrix(as.integer(x), ncol = 2L, byrow = TRUE)
  rac <- .lsms_composantes(n, couples(raccords))
  # Regions numerotees dans l'ordre de lecture de l'image.
  debut <- tapply(premier, rac, min)
  lab <- match(rac, as.integer(names(debut))[order(debut)])
  som <- unname(rowsum(matrix(somme, nrow = n, byrow = TRUE), lab, reorder = TRUE))
  pop <- as.vector(rowsum(taille, lab, reorder = TRUE))
  p <- couples(paires)
  lut <- .lsms_fusion_r(pop, som, cbind(lab[p[, 1L]], lab[p[, 2L]]), minsize)
  fin <- lut[lab]
  match(fin, sort(unique(fin)))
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
# `pop` et `som` : pixels et sommes par bande de chaque region ; `bord` : couples
# de regions voisines.
.lsms_fusion_r <- function(pop, som, bord, minsize) {
  nr <- length(pop)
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
# (contours des pixels), un polygone par region. Lecture et ecriture par blocs.
.lsms_natif_polygones <- function(image, lsms, moteur) {
  nb <- terra::nlyr(image)
  if (nb > 8L) {
    cli::cli_abort("The native LSMS engines take 1 to 8 bands, not {nb}.")
  }
  seg <- terra::rast(image, nlyrs = 1L)
  names(seg) <- "label"
  tif <- tempfile("lsms_", fileext = ".tif")
  on.exit(unlink(tif), add = TRUE)
  terra::readStart(image)
  on.exit(terra::readStop(image), add = TRUE)
  terra::writeStart(seg, tif, datatype = "INT4S", NAflag = 0, overwrite = TRUE)
  n <- .lsms_par_tuiles(
    lire = function(x0, y0, l, h) {
      terra::readValues(image, row = y0 + 1, nrows = h, col = x0 + 1, ncols = l,
                        mat = TRUE)
    },
    ecrire = function(y0, h, e) {
      e[e == 0L] <- NA_integer_
      terra::writeValues(seg, e, y0 + 1, h)
    },
    terra::ncol(image), terra::nrow(image), nb, lsms$spatialr, lsms$ranger,
    lsms$minsize, moteur, lsms$tuile)
  terra::writeStop(seg)
  if (n == 0L) {
    return(sf::st_sf(label = integer(0),
                     geometry = sf::st_sfc(crs = sf::st_crs(terra::crs(image)))))
  }
  sf::st_as_sf(terra::as.polygons(terra::rast(tif), dissolve = TRUE))
}
