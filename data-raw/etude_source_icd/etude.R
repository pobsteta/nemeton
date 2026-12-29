# Theia 2A contre Sen2Cor sur les forêts saines de la 377 (mission 379, PROTOCOLE.md).
# Depuis la racine : Rscript data-raw/etude_source_icd/etude.R foret <id>
# Reprise : une forêt finie est sautée, une forêt commencée reprend à l'année suivante.
# Aucun message d'erreur n'est recopié tel quel : les adresses signées en sont retirées.
CACHE_377 <- path.expand("~/.cache/nemetonplateforme/m377")
ICI <- path.expand("~/.cache/nemetonplateforme/m379")

# Fonctions de lecture de la 377, sans lancer ses commandes (les deux dernières expressions).
for (x in head(parse("data-raw/etude_seuils_icd/etude.R"), -2L)) eval(x)
CACHE <- ICI

sans_adresse <- function(m) gsub("(https?://|/vsi)[^ '\"]+", "<adresse>", m)
dir.create(file.path(ICI, "forets"), showWarnings = FALSE, recursive = TRUE)
dir.create(file.path(ICI, "partiel"), showWarnings = FALSE)

# A : scènes Sen2Cor d'un mois écrites dans `brut`.
cache_a <- function(it, dates, m, zv, brut) {
  itm <- it[as.integer(substr(dates, 6, 7)) == m]
  if (!length(itm)) return(list(id = character(0), ratees = 0L))
  ok <- lire_mois(itm, zv, brut)
  list(id = vapply(itm, function(x) x$id, "")[ok], ratees = sum(!ok))
}

# B : le code du paquet pour un projet THEIA, un an d'un coup.
cache_b <- function(an, zone, dossier) {
  assignInNamespace(".get_zone_aoi", function(con, zone_id) zone, ns = "nemeton")
  for (essai in 1:3) {
    r <- tryCatch(nemeton::ingest_s2_raw_bands_to_cache(NULL, 1L, bands = .ICD_BANDES,
      start = sprintf("%d-04-01", an), end = sprintf("%d-10-31", an), cache_dir = dossier,
      max_cloud = .ICD_NUAGES_MAX, source_effective = "theia"),
      error = function(e) simpleError(sans_adresse(conditionMessage(e))))
    if (!inherits(r, "error")) return(r)
    Sys.sleep(20 * essai)
  }
  stop("THEIA ", an, " : ", conditionMessage(r))
}

# Composite des indices (paquet) et NBR du tri, pour les scènes `ids` de `brut`.
mesurer <- function(ids, brut, g, px) {
  comp <- .icd_composite_mois(data.frame(scene_id = ids), brut, g)
  nbr <- do.call(cbind, lapply(ids, function(sid) {
    ref <- rast(file.path(brut, sid, "B11.tif"))
    lire <- function(b, ...) .icd_lire_bande(file.path(brut, sid, paste0(b, ".tif")), ref, ...)
    a <- .s2_harmonize_band(lire("B8A"), sid); b <- .s2_harmonize_band(lire("B12"), sid)
    v <- ifel(a + b == 0, NA, (a - b) / (a + b))
    project(mask(v, lire("SCL", methode = "near"), maskvalues = c(.ICD_SCL_MASQUE, NA)), g)[px][, 1]
  }))
  list(comp = comp, nbr = apply(nbr, 1, stats::median, na.rm = TRUE))
}

foret_379 <- function(id) {
  f <- file.path(ICI, "forets", sprintf("%03d.rds", id))
  if (file.exists(f)) return(invisible())
  fo <- readRDS(file.path(CACHE_377, "forets.rds"))[[id]]; g <- grille_foret(fo$x, fo$y)
  brut <- file.path(ICI, "brut", id); unlink(brut, recursive = TRUE)
  zone <- st_as_sfc(st_bbox(c(xmin = fo$x, ymin = fo$y, xmax = fo$x + 1000, ymax = fo$y + 1000),
                            crs = st_crs(2154)))
  bb <- as.numeric(st_bbox(st_transform(zone, 4326))); zv <- vect(zone)
  set.seed(377 + id) # mêmes pixels qu'à la 377
  px <- unlist(lapply(fo$essences, function(e) {
    c_ <- which(fo$ess == match(e, .ICD_ESSENCES)); if (length(c_) > 500) sample(c_, 500) else c_
  }))
  vide <- matrix(NA_real_, length(px), length(ANNEES) * length(MOIS))
  V <- lapply(c(A = "A", B = "B"), function(s)
    setNames(lapply(c(.ICD_INDICES, "NBR"), function(i) vide), c(.ICD_INDICES, "NBR")))
  bilan <- data.frame(source = c("A", "B"), scenes = 0, ratees = 0, secondes = 0, octets = 0)
  faites <- integer(0)
  partiel <- file.path(ICI, "partiel", sprintf("%03d.rds", id))
  if (file.exists(partiel)) list2env(readRDS(partiel), environment())
  for (an in setdiff(ANNEES, faites)) {
    for (s in c("A", "B")) {
      t0 <- Sys.time(); dossier <- file.path(brut, s)
      dir.create(dossier, recursive = TRUE, showWarnings = FALSE)
      i <- match(s, bilan$source)
      if (s == "B") cache_b(an, zone, dossier) else {
        it <- scenes_an(bb, an)
        if (length(it)) {
          ids <- vapply(it, function(x) x$id, "")
          dates <- substr(vapply(it, function(x) x$properties$datetime, ""), 1, 10)
          tuile <- vapply(it, function(x) x$properties$`s2:mgrs_tile`, "")
          o <- order(dates, tuile != names(which.max(table(tuile))), -rank(sub(".*_", "", ids)))
          it <- it[o][!duplicated(dates[o])]
          dates <- substr(vapply(it, function(x) x$properties$datetime, ""), 1, 10)
        }
      }
      for (m in MOIS) {
        if (s == "A") {
          if (!length(it)) next
          r <- cache_a(it, dates, m, zv, dossier); ids <- r$id
          bilan$ratees[i] <- bilan$ratees[i] + r$ratees
        } else {
          sc <- .icd_scenes_cache(dossier, sprintf("%d-%02d-01", an, m),
                                  as.Date(sprintf("%d-%02d-01", an, m + 1)) - 1)
          ids <- sc$scene_id
        }
        if (!length(ids)) next
        bilan$scenes[i] <- bilan$scenes[i] + length(ids)
        r <- mesurer(ids, dossier, g, px)
        j <- (match(an, ANNEES) - 1) * length(MOIS) + match(m, MOIS)
        if (!is.null(r$comp)) for (ix in .ICD_INDICES) V[[s]][[ix]][, j] <- r$comp[[ix]][px][, 1]
        V[[s]]$NBR[, j] <- r$nbr
      }
      bilan$octets[i] <- bilan$octets[i] + sum(file.size(list.files(dossier, recursive = TRUE, full.names = TRUE)))
      bilan$secondes[i] <- bilan$secondes[i] + as.numeric(difftime(Sys.time(), t0, units = "secs"))
      unlink(dossier, recursive = TRUE)
    }
    faites <- c(faites, an)
    saveRDS(list(V = V, bilan = bilan, faites = faites), partiel)
    cat(an, "scènes", bilan$scenes, "secondes", round(bilan$secondes), "\n")
  }
  unlink(brut, recursive = TRUE)
  if (any(bilan$scenes == 0) || any(bilan$ratees > 0.2 * (bilan$scenes + bilan$ratees)))
    stop("trop de scènes illisibles")
  saveRDS(list(id = id, moitie = fo$moitie, essences = fo$essences, px = px,
               ess = .ICD_ESSENCES[fo$ess[px]], rc = rowColFromCell(g, px), V = V, bilan = bilan), f)
  unlink(partiel)
}

a <- commandArgs(TRUE)
if (length(a) == 2 && a[1] == "foret") {
  r <- tryCatch(withCallingHandlers(foret_379(as.integer(a[2])),
    warning = function(w) invokeRestart("muffleWarning"),
    message = function(m) invokeRestart("muffleMessage")),
    error = function(e) { cat("ERREUR", sans_adresse(conditionMessage(e)), "\n"); quit(status = 1) })
}
