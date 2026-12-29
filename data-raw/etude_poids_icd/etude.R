# Étude « poids de l'ICD » sur l'épicéa (mission 375). Reprend où elle s'est
# arrêtée : chaque étape écrit son résultat dans le cache et ne le refait pas.
# Usage (depuis la racine) : nice -n 15 Rscript data-raw/etude_poids_icd/etude.R <étape> [carré]
#   carres                liste les carrés tirés (graine 375)
#   coupes   <n>          coupes radar (nemetonsar) du carré n
#   images   <n>          composites mensuels Sentinel-2 du carré n
#   extraire <n>          pixels coupés, témoins, écarts à la normale
#   analyser              calage, mesure, essais à vide, CSV
# Les coordonnées restent dans le cache : rien de localisé ne sort.
suppressPackageStartupMessages({library(sf); library(terra); pkgload::load_all(".", quiet = TRUE)})
source("data-raw/etude_poids_icd/calculs.R")
# sans délai limite, une lecture réseau peut rester pendue sans fin
Sys.setenv(GDAL_HTTP_TIMEOUT = "60", GDAL_HTTP_CONNECTTIMEOUT = "20", GDAL_HTTP_MAX_RETRY = "3",
           GDAL_HTTP_RETRY_DELAY = "5", GDAL_DISABLE_READDIR_ON_OPEN = "EMPTY_DIR")
CACHE <- path.expand("~/.cache/nemetonplateforme/m375")
SER <- c("C11", "C41", "B10", "C12", "B51")
ANNEES <- 2017:2025; MOIS <- 6:10
dir.create(CACHE, showWarnings = FALSE, recursive = TRUE)
dossier <- function(n) { d <- file.path(CACHE, sprintf("carre%02d", n)); dir.create(d, showWarnings = FALSE); d }
chrono <- function(etape, n, t0) cat(sprintf("%s,%d,%.0f\n", etape, n, as.numeric(difftime(Sys.time(), t0, units = "secs"))),
                                     file = file.path(CACHE, "temps.csv"), append = TRUE)

epicea <- function() {
  f <- file.path(CACHE, "epicea.gpkg")
  if (file.exists(f)) return(st_read(f, quiet = TRUE))
  pages <- list(); i <- 0
  repeat {
    u <- paste0("https://data.geopf.fr/wfs/ows?service=WFS&version=2.0.0&request=GetFeature",
      "&typenames=LANDCOVER.FORESTINVENTORY.V2:formation_vegetale&outputFormat=application/json",
      "&srsName=EPSG:2154&sortBy=id&count=5000&startIndex=", i,
      "&cql_filter=", utils::URLencode("code_tfv='FF2G61-61'", reserved = TRUE))
    p <- st_read(u, quiet = TRUE)
    pages[[length(pages) + 1]] <- p; i <- i + nrow(p)
    if (nrow(p) < 5000) break
  }
  x <- do.call(rbind, pages); st_crs(x) <- 2154
  x <- st_make_valid(x[, "code_tfv"])
  st_write(x, f, quiet = TRUE); x
}

carres <- function() {
  f <- file.path(CACHE, "carres.gpkg")
  if (file.exists(f)) return(st_read(f, quiet = TRUE))
  x <- epicea()
  ser <- st_read("~/.cache/nemeton/ser/ser_l93.gpkg.json", quiet = TRUE)
  st_crs(ser) <- 2154
  ser <- st_make_valid(ser[ser$codeser %in% SER, ])
  g <- st_sf(geometry = st_make_grid(ser, cellsize = 5000, offset = floor(st_bbox(ser)[1:2] / 5000) * 5000))
  centres <- st_centroid(st_geometry(g))
  j <- st_join(st_sf(geometry = centres), ser["codeser"], left = TRUE)
  g$codeser <- j$codeser[!duplicated(st_coordinates(centres))]
  g <- g[!is.na(g$codeser), ]
  inter <- st_intersection(x, g)
  a <- tapply(as.numeric(st_area(inter)), paste(st_coordinates(st_centroid(st_buffer(inter, 0)))[, 1] %/% 5000,
                                              st_coordinates(st_centroid(st_buffer(inter, 0)))[, 2] %/% 5000), sum)
  cle <- st_coordinates(st_centroid(st_geometry(g))) %/% 5000
  g$epicea_ha <- as.numeric(a[paste(cle[, 1], cle[, 2])]) / 1e4
  g <- g[!is.na(g$epicea_ha), ]
  g <- head(g[order(-g$epicea_ha), ], 40)       # « parmi ceux qui en portent le plus »
  set.seed(375)
  g <- g[sample.int(nrow(g), 8), ]
  st_write(g, f, quiet = TRUE); g
}

# carrés 1 à 8 : apprentissage ; 9 à 12 : contrôle (controle.R)
carre <- function(n) if (n <= 8) carres()[n, ] else
  st_read(file.path(CACHE, "carres_controle.gpkg"), quiet = TRUE)[n - 8, ]
grille_carre <- function(n) .icd_grille(carre(n))
masque_epicea <- function(n) {
  a <- carre(n)
  e <- if (n <= 8) epicea() else st_read(file.path(CACHE, "epicea_v3.gpkg"), quiet = TRUE)
  x <- st_intersection(e, st_geometry(a))
  x <- st_buffer(st_union(x), -10)             # lisière retirée
  rasterize(vect(st_sf(geometry = x)), grille_carre(n), 1)
}

coupes <- function(n) {
  d <- dossier(n); f <- file.path(d, "coupes.rds")
  if (file.exists(f)) return(invisible())
  t0 <- Sys.time()
  src <- file.path(CACHE, "nemetonsar-src")   # copie : le dépôt frère n'est pas touché
  if (!dir.exists(src)) { dir.create(src); file.copy(file.path("~/dev/nemetonsar", c("R", "DESCRIPTION", "NAMESPACE")), src, recursive = TRUE) }
  pkgload::load_all(src, quiet = TRUE, export_all = FALSE)
  res <- nemetonsar::nemetonsar_run(vect(st_geometry(carre(n))), "2019-01-01", "2025-12-31",
                                    file.path(d, "sar"), bdforet = "wfs")
  saveRDS(list(fichiers = res$fichiers, objets = res$objets), f)
  chrono("coupes", n, t0)
}

# lecture d'une scène, dans un processus de la grappe
lire_scene <- function(t, brut, zone) {
  zone <- terra::unwrap(zone)
  s <- file.path(brut, t$id); dir.create(s, showWarnings = FALSE)
  for (essai in 1:3) {
    ok <- tryCatch({
      for (b in names(t$url)) {
        sortie <- file.path(s, paste0(b, ".tif"))
        if (file.exists(sortie)) next
        r <- terra::rast(paste0("/vsicurl/", t$url[[b]]))
        e <- terra::ext(terra::project(zone, terra::crs(r))) + 40
        terra::writeRaster(terra::crop(r, e, snap = "out"), paste0(sortie, ".tmp.tif"),
                           overwrite = TRUE, datatype = "INT2U")
        file.rename(paste0(sortie, ".tmp.tif"), sortie)
      }
      TRUE
    }, error = function(e) FALSE)
    if (ok) return(TRUE)
    Sys.sleep(5 * essai)
  }
  FALSE
}
.gr <- new.env()
grappe <- function() {
  if (is.null(.gr$cl)) .gr$cl <- parallel::makePSOCKcluster(4)   # héritent de l'environnement
  .gr$cl
}

images <- function(n) {
  d <- dossier(n); comp <- file.path(d, "composites"); brut <- file.path(d, "brut")
  dir.create(comp, showWarnings = FALSE); dir.create(brut, showWarnings = FALSE)
  t0 <- Sys.time(); g <- grille_carre(n)
  zone <- st_as_sfc(st_bbox(c(xmin = xmin(g), ymin = ymin(g), xmax = xmax(g), ymax = ymax(g)), crs = st_crs(2154)))
  bb <- as.numeric(st_bbox(st_transform(zone, 4326)))
  for (an in ANNEES) for (m in MOIS) {
    cle <- sprintf("%d-%02d", an, m); f <- file.path(comp, paste0(cle, ".tif"))
    if (file.exists(f)) next
    fin <- seq(as.Date(paste0(cle, "-01")), by = "month", length.out = 2)[2] - 1
    q <- rstac::stac("https://planetarycomputer.microsoft.com/api/stac/v1") |>
      rstac::stac_search(collections = "sentinel-2-l2a", bbox = bb, limit = 200,
                         datetime = paste0(cle, "-01T00:00:00Z/", fin, "T23:59:59Z")) |>
      rstac::ext_query("eo:cloud_cover" <= 70) |> rstac::post_request()
    it <- q$features
    if (!length(it)) next
    ids <- vapply(it, function(x) x$id, "")
    # une tuile MGRS et un traitement par date : le plus couvrant, le plus récent
    dates <- substr(vapply(it, function(x) x$properties$datetime, ""), 1, 10)
    tuile <- vapply(it, function(x) x$properties$`s2:mgrs_tile`, "")
    ref <- names(which.max(table(tuile)))
    o <- order(dates, tuile != ref, -as.numeric(sub(".*_(\\d{8}T\\d{6})$", "\\1", ids) |> gsub(pattern = "T", replacement = "")))
    it <- it[o][!duplicated(dates[o])]
    jeton <- .pc_collection_token("sentinel-2-l2a")
    # processus neufs (pas de fork : un fork après un calcul terra reste pendu)
    taches <- lapply(it, function(x) list(id = x$id, url = sapply(.ICD_BANDES, simplify = FALSE, USE.NAMES = TRUE, FUN = function(b)
      .pc_apply_token(x$assets[[b]]$href, jeton))))
    lus <- parallel::parLapplyLB(grappe(), taches, lire_scene, brut = brut,
                                 zone = vect(zone) |> wrap())
    sc <- data.frame(scene_id = vapply(it, function(x) x$id, "")[vapply(lus, isTRUE, TRUE)])
    if (!nrow(sc)) next
    ind <- .icd_composite_mois(sc, brut, g)
    # NBR : ne sert qu'à confirmer les coupes radar
    nbr <- rast(lapply(sc$scene_id, function(sid) {
      lire <- function(b, ...) .icd_lire_bande(file.path(brut, sid, paste0(b, ".tif")),
                                               rast(file.path(brut, sid, "B11.tif")), ...)
      a <- .s2_harmonize_band(lire("B8A"), sid); b <- .s2_harmonize_band(lire("B12"), sid)
      v <- ifel(a + b == 0, NA, (a - b) / (a + b))
      project(mask(v, lire("SCL", methode = "near"), maskvalues = c(.ICD_SCL_MASQUE, NA)), g)
    }))
    ind$NBR <- app(nbr, "median", na.rm = TRUE)
    writeRaster(ind, f, overwrite = TRUE)
    unlink(file.path(brut, sc$scene_id), recursive = TRUE)
    cat(cle, nrow(sc), "scènes\n")
  }
  chrono("images", n, t0)
}

extraire <- function(n) {
  d <- dossier(n); f <- file.path(d, "pixels.rds")
  if (file.exists(f)) return(invisible())
  set.seed(375 + n)
  g <- grille_carre(n); ess <- values(masque_epicea(n), mat = FALSE)
  cp <- readRDS(file.path(d, "coupes.rds"))
  dt <- rast(cp$fichiers[[grep("date", names(cp$fichiers))[1]]])
  dt <- values(project(dt[[1]], g, method = "near"), mat = FALSE)
  dt[!is.na(dt) & dt <= 0] <- NA
  date <- as.Date(rep(NA, length(dt)))
  date[!is.na(dt)] <- .icd_yyddd_vers_date(dt[!is.na(dt)])
  an <- as.integer(format(date, "%Y"))
  comp <- lapply(list.files(file.path(d, "composites"), "tif$", full.names = TRUE), rast)
  noms <- sub(".tif$", "", list.files(file.path(d, "composites"), "tif$"))
  pile <- function(ix, m) sapply(ANNEES, function(a) {
    i <- match(sprintf("%d-%02d", a, m), noms)
    if (is.na(i)) rep(NA_real_, ncell(g)) else values(comp[[i]][[ix]], mat = FALSE)
  })
  # confirmation optique : chute du NBR de l'été d'avant à l'été d'après (ou mois suivants)
  nbr <- lapply(MOIS, function(m) pile("NBR", m))
  ym <- outer(MOIS, ANNEES, function(m, a) a * 12 + m)
  M <- array(unlist(nbr), c(ncell(g), length(ANNEES), length(MOIS)))
  # une coupe = des pixels radar contigus datés de la même année (les objets
  # radar mêlent des années), confirmée en bloc sur la chute médiane du NBR
  id <- rep(NA_real_, ncell(g))
  for (a in 2020:2025) {
    r <- rast(g); values(r) <- ifelse(!is.na(an) & an == a, 1, NA)
    v <- values(patches(r, directions = 8), mat = FALSE)
    id[!is.na(v)] <- a * 1e5 + v[!is.na(v)]
  }
  ligne <- which(!is.na(date) & an >= 2020 & an <= 2025 & !is.na(id))
  chute <- vapply(ligne, function(p) {
    v <- t(M[p, , ]); dm <- an[p] * 12 + as.integer(format(date[p], "%m"))
    stats::median(v[ym >= dm - 15 & ym < dm - 2], na.rm = TRUE) -
      stats::median(v[ym > dm & ym <= dm + 15], na.rm = TRUE)
  }, numeric(1))
  med <- tapply(chute, id[ligne], stats::median, na.rm = TRUE)
  taille <- table(id[ligne])
  garde <- intersect(names(med)[which(med >= 0.2)], names(taille)[taille >= 13])
  dans <- id %in% as.numeric(garde) & !is.na(date)
  r <- rast(g); values(r) <- ifelse(dans, 1, NA)
  # à plus de 20 m du bord : distance de centre à centre > 30 m (20 m + demi-pixel)
  dedans <- values(distance(ifel(is.na(r), 1, NA)), mat = FALSE)
  cas <- which(dans & dedans > 30 & !is.na(ess))
  cat("groupes radar", length(taille), "coupes confirmées", length(garde),
      "pixels d'épicéa à plus de 20 m du bord", length(cas), "\n")
  # témoins : épicéa jamais signalé coupé, à plus de 60 m de toute coupe radar
  toute <- rast(g); values(toute) <- ifelse(is.na(date), NA, 1)
  loin <- values(distance(toute), mat = FALSE)
  tem <- which(!is.na(ess) & is.na(date) & loin > 70)
  xy <- vect(xyFromCell(g, seq_len(ncell(g))), crs = "EPSG:2154")
  hauteur <- function(cell, annee) {
    a <- min(max(annee, 2019), 2024)
    h <- rast(sprintf("~/.cache/nemeton/forms_t/Height_%d.tif", a))
    extract(h, project(xy[cell], crs(h)), ID = FALSE)[, 1]
  }
  if (length(cas) > 600) cas <- sort(sample(cas, 600))   # au plus 600 pixels par carré
  if (!length(cas)) { saveRDS(NULL, f); return(invisible()) }
  paires <- do.call(rbind, lapply(split(cas, an[cas]), function(cc) {
    a <- an[cc[1]]
    apparier_temoins(data.frame(id = cc, carre = n, h = hauteur(cc, a - 1)),
                     data.frame(id = tem, carre = n, h = hauteur(tem, a - 1)))
  }))
  if (is.null(paires)) { saveRDS(NULL, f); return(invisible()) }
  paires$annee <- an[paires$cas]
  paires$coupe <- paste(n, id[paires$cas])
  # écarts à la normale : fonctions de nemeton, années après coupe retirées
  px <- unique(c(paires$cas, paires$temoin))
  z <- list()
  for (ix in .ICD_INDICES) {
    parmois <- lapply(MOIS, function(m) {
      X <- pile(ix, m)[px, , drop = FALSE]
      X <- .icd_retirer_coupes(X, ANNEES, rep(m, length(ANNEES)), date[px])
      .icd_z(X, ANNEES, .ICD_PLANCHERS[[ix]])
    })
    Z <- simplify2array(parmois)                                 # pixels x années x mois
    z[[ix]] <- apply(Z, c(1, 2), stats::median, na.rm = TRUE) * .ICD_SIGNES[[ix]]
  }
  irec <- NULL   # IRECI : non extrait (voir le rapport)
  lire <- function(p, a) {
    k <- cbind(match(p, px), match(a, ANNEES))
    sapply(.ICD_INDICES, function(ix) z[[ix]][k])
  }
  res <- lapply(1:3, function(lag) list(
    Xc = lire(paires$cas, paires$annee - lag), Xt = lire(paires$temoin, paires$annee - lag)))
  saveRDS(list(paires = paires, ecarts = res,
               n_coupes = length(unique(paires$coupe))), f)
}

# Appariement apprentissage : un groupe = un pixel coupé et ses 4 témoins.
en_groupes <- function(p, e) {
  prem <- !duplicated(p$cas)
  list(X = rbind(e$Xc[prem, ], e$Xt), g = c(p$cas[prem], p$cas), cas = c(rep(TRUE, sum(prem)), rep(FALSE, nrow(p))),
       coupe = c(p$coupe[prem], p$coupe))
}

assembler <- function(nums) {
  f <- file.path(CACHE, sprintf("carre%02d", nums), "pixels.rds")
  l <- Filter(Negate(is.null), lapply(f[file.exists(f)], readRDS))
  if (!length(l)) return(NULL)
  p <- do.call(rbind, lapply(l, `[[`, "paires"))
  p$cas <- paste(p$coupe, p$cas)
  list(p = p, e = lapply(1:3, function(k) list(
    Xc = do.call(rbind, lapply(l, function(x) x$ecarts[[k]]$Xc)),
    Xt = do.call(rbind, lapply(l, function(x) x$ecarts[[k]]$Xt)))))
}

analyser <- function() {
  app <- assembler(1:8); ctl <- assembler(9:12)
  if (is.null(app)) stop("aucun pixel d'apprentissage")
  note <- icd_poids_defaut(); note <- unlist(note[note$essence == "sapin_epicea", .ICD_INDICES])
  egaux <- setNames(rep(0.2, 5), .ICD_INDICES)
  G <- en_groupes(app$p, app$e[[1]])
  cale <- caler_poids(G$X, G$g, G$cas, G$coupe)
  jeux <- list(note = note, egaux = egaux, cales = cale)
  res <- list(); gains <- list()
  for (nom in c("apprentissage", "controle")) {
    s <- if (nom == "controle") ctl else app
    if (is.null(s)) next
    for (k in 1:3) {
      ok <- complete.cases(s$e[[k]]$Xc) & complete.cases(s$e[[k]]$Xt)
      if (!any(ok)) next
      Xc <- s$e[[k]]$Xc[ok, , drop = FALSE]; Xt <- s$e[[k]]$Xt[ok, , drop = FALSE]; cp <- s$p$coupe[ok]
      part <- function(w) function(i, g) part_bien_classee(Xc[i, , drop = FALSE], Xt[i, , drop = FALSE], g, w)
      for (w in names(jeux)) {
        if (anyNA(jeux[[w]])) next
        set.seed(375); ic <- ic_par_coupes(cp, part(jeux[[w]]))
        res[[length(res) + 1]] <- data.frame(jeu = nom, ans_avant = k, poids = w,
          part = part_bien_classee(Xc, Xt, cp, jeux[[w]]), ic_bas = ic[1], ic_haut = ic[2],
          coupes = length(unique(cp)), pixels = length(unique(s$p$cas[ok])))
      }
      if (nom == "controle" && !anyNA(cale)) for (ref in c("note", "egaux")) {
        set.seed(375)
        ic <- ic_par_coupes(cp, function(i, g) part(cale)(i, g) - part(jeux[[ref]])(i, g))
        gains[[length(gains) + 1]] <- data.frame(ans_avant = k, contre = ref,
          gain = part_bien_classee(Xc, Xt, cp, cale) - part_bien_classee(Xc, Xt, cp, jeux[[ref]]),
          ic_bas = ic[1], ic_haut = ic[2], coupes = length(unique(cp)))
      }
    }
  }
  res <- do.call(rbind, res); gains <- do.call(rbind, gains)
  sortie <- function(x, f) write.csv(x, file.path("data-raw/etude_poids_icd", f), row.names = FALSE)
  print(res, row.names = FALSE); print(gains, row.names = FALSE); print(round(cale, 3))
  sortie(res, "resultats.csv")
  if (!is.null(gains)) sortie(gains, "gains_controle.csv")
  sortie(data.frame(indice = .ICD_INDICES, note = note, egaux = egaux, cales = cale), "poids.csv")
  g1 <- gains[gains$ans_avant == 1, ]
  cat("verdict :", if (is.null(gains)) "on ne peut pas conclure" else
    verdict(min(g1$coupes), g1$ic_bas[g1$contre == "note"], g1$ic_bas[g1$contre == "egaux"]), "\n")
  # fausses alertes (part des témoins sous les seuils) et essai à vide
  tous <- if (is.null(ctl)) app else ctl
  t1 <- tous$e[[1]]$Xt; t1 <- t1[complete.cases(t1), , drop = FALSE]
  fa <- sapply(list(note = note, cales = cale), function(w) sapply(c(-1.5, -2, -3), function(s) mean(drop(t1 %*% w) < s)))
  sortie(data.frame(seuil = c(-1.5, -2, -3), fa), "fausses_alertes.csv")
  # un témoin de chaque groupe joue le coupé, face aux autres témoins du groupe
  p <- rbind(app$p, ctl$p); X <- rbind(app$e[[1]]$Xt, ctl$e[[1]]$Xt)
  # le témoin qui joue le coupé est tiré au hasard (le premier est le plus proche en hauteur)
  set.seed(375)
  joueur <- unlist(lapply(split(seq_len(nrow(p)), p$cas), function(i) i[sample.int(length(i), 1)]))
  reste <- setdiff(seq_len(nrow(p)), joueur)
  Xf <- X[joueur[match(p$cas[reste], p$cas[joueur])], , drop = FALSE]; Xr <- X[reste, , drop = FALSE]
  ok <- complete.cases(Xf) & complete.cases(Xr)
  Xf <- Xf[ok, , drop = FALSE]; Xr <- Xr[ok, , drop = FALSE]; cp <- p$coupe[reste][ok]
  vide <- do.call(rbind, lapply(names(jeux), function(w) {
    if (anyNA(jeux[[w]])) return(NULL)
    set.seed(375)
    ic <- ic_par_coupes(cp, function(i, g) part_bien_classee(Xf[i, , drop = FALSE], Xr[i, , drop = FALSE], g, jeux[[w]]))
    data.frame(essai = "temoins_contre_temoins", poids = w,
               part = part_bien_classee(Xf, Xr, cp, jeux[[w]]), ic_bas = ic[1], ic_haut = ic[2])
  }))
  print(vide, row.names = FALSE)
  sortie(vide, "essai_a_vide.csv")
}

a <- commandArgs(TRUE)
if (length(a)) switch(a[1], carres = print(st_drop_geometry(carres())), coupes = coupes(as.integer(a[2])),
                      images = images(as.integer(a[2])), extraire = extraire(as.integer(a[2])), analyser = analyser())
