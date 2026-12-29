# Étude « seuils ICD par essence » (mission 377, voir PROTOCOLE.md). Reprend où elle s'est arrêtée.
# Depuis la racine : Rscript data-raw/etude_seuils_icd/etude.R forets | foret <id> | rapport
# Lancement détaché de tout : sh data-raw/etude_seuils_icd/lancer.sh
suppressPackageStartupMessages({library(sf); library(terra); pkgload::load_all(".", quiet = TRUE)})
terraOptions(progress = 0)
Sys.setenv(GDAL_HTTP_TIMEOUT = "60", GDAL_HTTP_CONNECTTIMEOUT = "20", GDAL_HTTP_MAX_RETRY = "3",
           GDAL_HTTP_RETRY_DELAY = "5", GDAL_DISABLE_READDIR_ON_OPEN = "EMPTY_DIR")
CACHE <- path.expand("~/.cache/nemetonplateforme/m377")
ANNEES <- 2017:2026; MOIS <- 4:10; MESURE <- 2018:2024
dir.create(file.path(CACHE, "forets"), showWarnings = FALSE, recursive = TRUE)

wfs_fenetre <- function(bb) {
  u <- paste0("https://data.geopf.fr/wfs/ows?service=WFS&version=2.0.0&request=GetFeature",
    "&typenames=LANDCOVER.FORESTINVENTORY.V2:formation_vegetale&outputFormat=application/json",
    "&srsName=EPSG:2154&count=2000&cql_filter=", utils::URLencode(sprintf(
      "code_tfv IN (%s) AND BBOX(geom,%.0f,%.0f,%.0f,%.0f,'EPSG:2154')",
      paste0("'", .ICD_TFV, "'", collapse = ","), bb[1], bb[2], bb[3], bb[4]), reserved = TRUE))
  for (essai in 1:3) {
    x <- tryCatch(st_read(u, quiet = TRUE), error = function(e) NULL)
    if (!is.null(x)) { if (nrow(x)) st_crs(x) <- 2154; return(x) }
    Sys.sleep(5)
  }
  NULL
}
grille_foret <- function(x, y) rast(xmin = x, xmax = x + 1000, ymin = y, ymax = y + 1000,
                                    resolution = 20, crs = "EPSG:2154")

forets <- function(quota = 11) {
  f <- file.path(CACHE, "forets.rds")
  if (file.exists(f)) return(readRDS(f))
  ser <- st_read("~/.cache/nemeton/ser/ser_l93.gpkg.json", quiet = TRUE); st_crs(ser) <- 2154
  set.seed(377)
  pts <- st_coordinates(st_sample(st_union(st_make_valid(ser)), 20000))
  bloc <- paste(pts[, 1] %/% 1e5, pts[, 2] %/% 1e5)
  u <- sort(unique(bloc)); reg <- sample(u, length(u) %/% 2)
  moitie <- ifelse(bloc %in% reg, "reglage", "controle")
  n <- matrix(0, 4, 2, dimnames = list(.ICD_ESSENCES, c("reglage", "controle")))
  out <- list(); i <- 0
  etat <- file.path(CACHE, "tirage.rds")
  if (file.exists(etat)) { z <- readRDS(etat); n <- z$n; out <- z$out; i <- z$i }
  # processus neufs (pas de fork) : seules les requêtes sont en parallèle, l'ordre du tirage reste
  cl <- parallel::makePSOCKcluster(4); on.exit(parallel::stopCluster(cl))
  parallel::clusterEvalQ(cl, suppressPackageStartupMessages(library(sf)))
  parallel::clusterExport(cl, c("wfs_fenetre", ".ICD_TFV"), envir = environment())
  coin <- function(k) floor((pts[k, ] - 500) / 20) * 20
  while (any(n < quota) && i < nrow(pts)) {
    lot <- i + seq_len(min(40, nrow(pts) - i))
    rep <- parallel::parLapplyLB(cl, lapply(lot, coin), function(c0) wfs_fenetre(c(c0, c0 + 1000)))
    for (j in seq_along(lot)) {
      p <- rep[[j]]; k <- lot[j]
      if (is.null(p) || !nrow(p) || !any(n < quota)) next
      c0 <- coin(k)
      # jamais deux fois le même terrain (protocole, ajout daté)
      if (!utils::tail(sans_recouvrement(c(vapply(out, `[[`, 0, "x"), c0[[1]]),
                                         c(vapply(out, `[[`, 0, "y"), c0[[2]])), 1)) next
      v <- values(.icd_raster_essence(p, grille_foret(c0[1], c0[2]), 20), mat = FALSE)
      e <- .ICD_ESSENCES[which(tabulate(v, 4) >= 125 & n[, moitie[k]] < quota)]
      if (!length(e)) next
      n[e, moitie[k]] <- n[e, moitie[k]] + 1
      id <- length(out) + 1
      out[[id]] <- list(id = id, x = c0[[1]], y = c0[[2]], moitie = moitie[k], essences = e, ess = v)
    }
    i <- max(lot)
    saveRDS(list(n = n, out = out, i = i), etat)
    if (i %% 400 == 0) cat(i, "points,", length(out), "forêts ;", paste(t(n), collapse = " "), "\n")
  }
  print(n); cat(length(out), "forêts,", i, "points tirés\n")
  saveRDS(out, f); out
}

scenes_an <- function(bb, an) {
  for (essai in 1:4) {
    q <- tryCatch(rstac::stac("https://planetarycomputer.microsoft.com/api/stac/v1") |>
      rstac::stac_search(collections = "sentinel-2-l2a", bbox = bb, limit = 500,
        datetime = sprintf("%d-04-01T00:00:00Z/%d-10-31T23:59:59Z", an, an)) |>
      rstac::ext_query("eo:cloud_cover" <= 70) |> rstac::post_request(), error = function(e) NULL)
    if (!is.null(q)) return(q$features)
    Sys.sleep(10 * essai)
  }
  stop("STAC sans réponse ", an)
}

# Découpe côté serveur (Planetary Computer, /item/crop) : la fenêtre seule, à la résolution native
# et au plus proche voisin, soit les mêmes pixels qu'une lecture du COG (écart 0 vérifié), pour
# 50 fois moins d'octets. Les requêtes d'un mois partent ensemble ; reprise des échecs.
lire_mois <- function(itm, zv, brut) {
  dem <- do.call(rbind, lapply(itm, function(x) {
    code <- x$properties$`proj:code`
    if (is.null(code)) code <- paste0("EPSG:", x$properties$`proj:epsg`)
    do.call(rbind, lapply(list(list(10, c("B03", "B04", "B08")),
                               list(20, c("B05", "B06", "B07", "B8A", "B11", "B12", "SCL"))), function(g) {
      e <- as.vector(ext(project(zv, code))) + c(-40, 40, -40, 40)
      r <- g[[1]]
      e <- c(floor(e[1] / r) * r, ceiling(e[2] / r) * r, floor(e[3] / r) * r, ceiling(e[4] / r) * r)
      d <- data.frame(id = x$id, sortie = tempfile(tmpdir = brut, fileext = ".tif"))
      d$bandes <- list(g[[2]])
      d$url <- sprintf(paste0("https://planetarycomputer.microsoft.com/api/data/v1/item/crop/",
        "%.0f,%.0f,%.0f,%.0f/%.0fx%.0f.tif?collection=sentinel-2-l2a&item=%s&%s&coord_crs=%s&dst_crs=%s",
        "&resampling=nearest&return_mask=false"), e[1], e[3], e[2], e[4], (e[2] - e[1]) / r,
        (e[4] - e[3]) / r, x$id, paste0("assets=", g[[2]], collapse = "&"), code, code)
      d
    }))
  }))
  fait <- rep(FALSE, nrow(dem))
  for (essai in 1:5) {
    k <- which(!fait)
    if (!length(k)) break
    if (essai > 1) Sys.sleep(5 * essai)
    r <- curl::multi_download(dem$url[k], dem$sortie[k], progress = FALSE, timeout = 120)
    fait[k] <- r$success %in% TRUE & r$status_code %in% 200
  }
  vapply(vapply(itm, function(x) x$id, ""), function(id) {
    j <- which(dem$id == id)
    if (!all(fait[j])) return(FALSE)
    s <- file.path(brut, id); dir.create(s, showWarnings = FALSE)
    tryCatch({
      for (i in j) {
        x <- rast(dem$sortie[i])
        b <- dem$bandes[[i]]
        for (n in seq_along(b)) writeRaster(x[[n]], file.path(s, paste0(b[n], ".tif")),
                                             datatype = "INT2U", overwrite = TRUE)
      }
      TRUE
    }, error = function(e) FALSE)
  }, logical(1))
}

foret <- function(id) {
  f <- file.path(CACHE, "forets", sprintf("%03d.rds", id))
  if (file.exists(f)) return(invisible())
  t0 <- Sys.time(); fo <- forets()[[id]]; g <- grille_foret(fo$x, fo$y)
  brut <- file.path(CACHE, "brut", id); dir.create(brut, showWarnings = FALSE, recursive = TRUE)
  zone <- st_as_sfc(st_bbox(c(xmin = fo$x, ymin = fo$y, xmax = fo$x + 1000, ymax = fo$y + 1000), crs = st_crs(2154)))
  bb <- as.numeric(st_bbox(st_transform(zone, 4326))); zv <- vect(zone)
  set.seed(377 + id)
  px <- unlist(lapply(fo$essences, function(e) {
    c_ <- which(fo$ess == match(e, .ICD_ESSENCES)); if (length(c_) > 500) sample(c_, 500) else c_
  }))
  vide <- matrix(NA_real_, length(px), length(ANNEES) * length(MOIS))
  V <- setNames(lapply(c(.ICD_INDICES, "NBR"), function(i) vide), c(.ICD_INDICES, "NBR"))
  ratees <- 0L; lues <- 0L; faites <- integer(0)
  partiel <- file.path(CACHE, "partiel", sprintf("%03d.rds", id))
  dir.create(dirname(partiel), showWarnings = FALSE)
  if (file.exists(partiel)) list2env(readRDS(partiel), environment())
  for (an in setdiff(ANNEES, faites)) {
    it <- scenes_an(bb, an)
    if (!length(it)) next
    ids <- vapply(it, function(x) x$id, "")
    dates <- substr(vapply(it, function(x) x$properties$datetime, ""), 1, 10)
    tuile <- vapply(it, function(x) x$properties$`s2:mgrs_tile`, "")
    # comme à la 375 : une tuile et un traitement par date
    o <- order(dates, tuile != names(which.max(table(tuile))), -rank(sub(".*_", "", ids)))
    it <- it[o][!duplicated(dates[o])]; dates <- substr(vapply(it, function(x) x$properties$datetime, ""), 1, 10)
    for (m in MOIS) {
      itm <- it[as.integer(substr(dates, 6, 7)) == m]
      if (!length(itm)) next
      ok <- lire_mois(itm, zv, brut)
      ratees <- ratees + sum(!ok); lues <- lues + sum(ok)
      sc <- data.frame(scene_id = vapply(itm, function(x) x$id, "")[ok])
      if (nrow(sc)) {
        j <- (match(an, ANNEES) - 1) * length(MOIS) + match(m, MOIS)
        comp <- .icd_composite_mois(sc, brut, g)
        if (!is.null(comp)) for (ix in .ICD_INDICES) V[[ix]][, j] <- comp[[ix]][px][, 1]
        # NBR du tri des sains : mêmes bandes lues, calcul à part de l'ICD
        nbr <- do.call(cbind, lapply(sc$scene_id, function(sid) {
          ref <- rast(file.path(brut, sid, "B11.tif"))
          lire <- function(b, ...) .icd_lire_bande(file.path(brut, sid, paste0(b, ".tif")), ref, ...)
          a <- .s2_harmonize_band(lire("B8A"), sid); b <- .s2_harmonize_band(lire("B12"), sid)
          v <- ifel(a + b == 0, NA, (a - b) / (a + b))
          v <- mask(v, lire("SCL", methode = "near"), maskvalues = c(.ICD_SCL_MASQUE, NA))
          project(v, g)[px][, 1]
        }))
        V$NBR[, j] <- apply(nbr, 1, stats::median, na.rm = TRUE)
      }
      unlink(list.files(brut, full.names = TRUE), recursive = TRUE)
    }
    faites <- c(faites, an)
    saveRDS(list(V = V, ratees = ratees, lues = lues, faites = faites), partiel)
    cat(an, lues, "scènes,", round(as.numeric(difftime(Sys.time(), t0, units = "secs"))), "s\n")
  }
  unlink(brut, recursive = TRUE)
  if (ratees > 0.2 * (lues + ratees)) stop("trop de scènes illisibles : ", ratees)
  # anomalies et ICD : fonctions du paquet, essence par essence
  col <- function(m) (seq_along(ANNEES) - 1) * length(MOIS) + match(m, MOIS)
  rc <- rowColFromCell(g, px)
  S <- simplify2array(lapply(6:9, function(m) V$NBR[, col(m), drop = FALSE]))
  S <- apply(S, c(1, 2), stats::median, na.rm = TRUE); colnames(S) <- ANNEES
  poids <- icd_poids_defaut()
  res <- lapply(setNames(fo$essences, fo$essences), function(e) {
    sel <- which(fo$ess[px] == match(e, .ICD_ESSENCES))
    w <- unlist(poids[poids$essence == e, .ICD_INDICES])
    I <- lapply(.ICD_MOIS[[e]], function(m) {
      Xl <- lapply(setNames(.ICD_INDICES, .ICD_INDICES), function(ix) V[[ix]][sel, col(m), drop = FALSE])
      z <- .icd_z_repli(Xl, ANNEES, .ICD_PLANCHERS, rc[sel, , drop = FALSE])$z
      .icd_icd(lapply(z, as.vector), w)
    })
    lapply(setNames(MESURE, MESURE), function(a) {
      M <- sapply(I, function(v) matrix(v, length(sel))[, match(a, ANNEES)])
      M <- matrix(M, length(sel))
      M[sain(S[sel, , drop = FALSE], a), , drop = FALSE]
    })
  })
  saveRDS(list(id = id, moitie = fo$moitie, res = res, n_px = table(.ICD_ESSENCES[fo$ess[px]]),
               scenes = lues, ratees = ratees,
               duree = as.numeric(difftime(Sys.time(), t0, units = "secs"))), f)
  unlink(partiel)
}

source("data-raw/etude_seuils_icd/calculs.R")
a <- commandArgs(TRUE)
if (length(a)) switch(a[1], forets = invisible(forets()), foret = foret(as.integer(a[2])),
                      rapport = source("data-raw/etude_seuils_icd/rapport.R"))
