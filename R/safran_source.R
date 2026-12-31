# safran_source.R — où lire SAFRAN : GéoSAS (INRAE) d'abord, Météo-France en
# relais (mission 429).
#
# Les deux servent la « SIM quotidienne » de Météo-France. GéoSAS répond point
# par point ; Météo-France ne sert que des fichiers France entière d'une année
# (~137 Mo), réduits ici aux champs utiles dans un cache commun à tous les
# projets : <get_global_cache_dir()>/safran_sim/sim_<année>.rds.
#
# Options : `nemeton.safran_source` ("auto", "geosas", "meteo_france") ;
# `nemeton.safran_delais` (secondes, pour les tests).

.GEOSAS_SONDE_URL <- "https://api.geosas.fr/edr/collections/safran-isba"
.SIM_BASE_URL <- "https://meteofrance.s3.sbg.io.cloud.ovh.net/data/REF_CC/SIM"
.SIM_VARS <- c("T", "TINF_H", "TSUP_H", "PRELIQ", "PRENEI", "HU", "FF", "SSI",
               "ETP")
.SIM_ATTRIBUTION <- paste0("M\u00e9t\u00e9o-France SAFRAN (8 km), SIM ",
                           "quotidienne, data.gouv.fr (Licence Ouverte 2.0)")

# État du serveur GéoSAS, commun à toute la session R.
.safran_etat <- new.env(parent = emptyenv())

.safran_option <- function() {
  match.arg(getOption("nemeton.safran_source", "auto"),
            c("auto", "geosas", "meteo_france"))
}

.safran_delais <- function() {
  # sonde : essai court ; silence : sans un octet reçu ; total : une requête ;
  # memoire : durée pendant laquelle l'état du serveur est retenu ;
  # telechargement : durée totale d'un fichier Météo-France.
  utils::modifyList(list(sonde = 10, silence = 25, total = 60, memoire = 300,
                         telechargement = 1200),
                    as.list(getOption("nemeton.safran_delais", list())))
}

# Raison courte, sans adresse complète.
.safran_raison <- function(msg) {
  msg <- paste(msg, collapse = " ")
  msg <- gsub("(https?|ftp)://[^[:space:]'\"]+", "<url>", msg)
  substr(gsub("[[:space:]]+", " ", msg), 1L, 160L)
}

# ---- GéoSAS ----------------------------------------------------------------------

.geosas_reinitialiser <- function() {
  rm(list = ls(.safran_etat), envir = .safran_etat)
}

.geosas_noter <- function(ok) {
  .safran_etat$ok <- ok
  .safran_etat$quand <- Sys.time()
  .safran_etat$echecs <- 0L
}

.geosas_memoire_valide <- function() {
  !is.null(.safran_etat$quand) &&
    difftime(Sys.time(), .safran_etat$quand, units = "secs") <
      .safran_delais()$memoire
}

# Panne connue (sans aucun appel réseau).
.geosas_en_panne <- function() {
  .geosas_memoire_valide() && isFALSE(.safran_etat$ok)
}

# GET vers `dest` : list(ok, panne, raison). `panne` = le serveur est en cause
# (muet, coupé, 5xx), pas la requête (4xx).
.geosas_http <- function(url, dest, sonde = FALSE) {
  d <- .safran_delais()
  statut <- tryCatch({
    if (requireNamespace("curl", quietly = TRUE)) {
      h <- curl::new_handle(connecttimeout = d$sonde,
                            timeout = if (sonde) d$sonde else d$total,
                            low_speed_limit = 1L, low_speed_time = d$silence)
      curl::curl_fetch_disk(url, dest, handle = h)$status_code
    } else {
      old <- options(timeout = if (sonde) d$sonde else d$total)
      on.exit(options(old), add = TRUE)
      suppressWarnings(utils::download.file(url, dest, quiet = TRUE, mode = "wb"))
      200L
    }
  }, error = function(e) .safran_raison(conditionMessage(e)))
  if (is.character(statut)) return(list(ok = FALSE, panne = TRUE, raison = statut))
  list(ok = statut < 400, panne = statut >= 500,
       raison = if (statut >= 400) paste("HTTP status", statut))
}

# GéoSAS répond-il ? Essai court, retenu quelques minutes pour toute la session.
.geosas_disponible <- function() {
  if (.geosas_memoire_valide()) return(isTRUE(.safran_etat$ok))
  tmp <- tempfile()
  on.exit(unlink(tmp), add = TRUE)
  r <- .geosas_http(.GEOSAS_SONDE_URL, tmp, sonde = TRUE)
  .geosas_noter(!r$panne)
  !r$panne
}

# Une requête CSV : list(df, raison). Deux pannes de suite = serveur déclaré
# muet pour la session (quelques minutes).
.geosas_lire <- function(url) {
  tmp <- tempfile(fileext = ".csv")
  on.exit(unlink(tmp), add = TRUE)
  r <- .geosas_http(url, tmp)
  df <- NULL
  if (r$ok) {
    # Le JSON d'erreur servi à la place du CSV est une panne.
    if (file.exists(tmp) && file.size(tmp) > 0 &&
        !grepl("^\\s*[{<]", readLines(tmp, n = 1L, warn = FALSE))) {
      df <- tryCatch(utils::read.csv(tmp, check.names = FALSE),
                     error = function(e) NULL)
    }
    # Des colonnes sans ligne (point hors grille) : le serveur va bien.
    if (!is.null(df) && !nrow(df) && ncol(df) > 1L) {
      .geosas_noter(TRUE)
      return(list(df = NULL, raison = "no data for this request"))
    }
    if (is.null(df) || !nrow(df)) {
      df <- NULL
      r <- list(panne = TRUE, raison = "empty or malformed EDR response")
    }
  }
  if (!is.null(df)) {
    .geosas_noter(TRUE)
  } else if (r$panne) {
    .safran_etat$echecs <- (.safran_etat$echecs %||% 0L) + 1L
    if (.safran_etat$echecs >= 2L) .geosas_noter(FALSE)
  }
  list(df = df, raison = r$raison)
}

# ---- Météo-France : cache des années ----------------------------------------------

.sim_dir <- function() file.path(get_global_cache_dir(), "safran_sim")

.sim_chemin <- function(annee) {
  file.path(.sim_dir(), sprintf("sim_%d.rds", as.integer(annee)))
}

.sim_min_mailles <- function() 9000L

.sim_aujourdhui <- function() Sys.Date()

# Téléchargement vers `dest` ; un fichier plus court qu'annoncé est refusé.
.sim_telecharger <- function(url, dest, emit, annee) {
  if (!requireNamespace("curl", quietly = TRUE)) {
    cli::cli_abort("The M\u00e9t\u00e9o-France relay needs the {.pkg curl} package.")
  }
  dernier <- Sys.time()
  h <- curl::new_handle(
    connecttimeout = .safran_delais()$sonde, low_speed_limit = 1L,
    timeout = .safran_delais()$telechargement,
    low_speed_time = 30L, noprogress = FALSE,
    progressfunction = function(down, up) {
      if (difftime(Sys.time(), dernier, units = "secs") >= 5) {
        dernier <<- Sys.time()
        emit(list(current = "safran:telechargement", source = "meteo_france",
                  annee = annee, mo_recus = round(down[2] / 1e6, 1),
                  mo_total = round(down[1] / 1e6, 1)))
      }
      TRUE
    })
  res <- curl::curl_fetch_disk(url, dest, handle = h)
  if (res$status_code == 404) {
    cli::cli_abort("M\u00e9t\u00e9o-France has not published this file (HTTP 404).",
                   class = "nemeton_sim_absente")
  }
  if (res$status_code >= 400) {
    cli::cli_abort("M\u00e9t\u00e9o-France answered HTTP status {res$status_code}.")
  }
  entetes <- curl::parse_headers_list(res$headers)
  attendu <- suppressWarnings(as.numeric(entetes[["content-length"]]))
  if (length(attendu) == 1L && is.finite(attendu) && file.size(dest) != attendu) {
    cli::cli_abort("Truncated M\u00e9t\u00e9o-France file.")
  }
  invisible(dest)
}

# Lit un CSV SIM (gzip) par blocs, en ne gardant que les champs utiles, en
# entiers (valeurs x 10, précision du fichier).
.sim_lire_csv <- function(fichier, bloc = 200000L) {
  con <- gzfile(fichier, "r")
  on.exit(close(con), add = TRUE)
  noms <- strsplit(readLines(con, n = 1L), ";", fixed = TRUE)[[1]]
  garder <- c("LAMBX", "LAMBY", "DATE", .SIM_VARS)
  if (!all(garder %in% noms)) {
    cli::cli_abort("Unexpected M\u00e9t\u00e9o-France file layout.")
  }
  what <- stats::setNames(vector("list", length(noms)), noms)
  what[garder] <- list(0)
  morceaux <- list()
  repeat {
    x <- scan(con, what = what, sep = ";", nmax = bloc, quiet = TRUE,
              multi.line = FALSE, fill = FALSE)
    if (!length(x$DATE)) break
    morceaux[[length(morceaux) + 1L]] <- c(
      lapply(x[c("LAMBX", "LAMBY", "DATE")], as.integer),
      lapply(x[.SIM_VARS], function(v) as.integer(round(v * 10))))
  }
  if (!length(morceaux)) cli::cli_abort("Empty M\u00e9t\u00e9o-France file.")
  stats::setNames(lapply(garder, function(n) {
    unlist(lapply(morceaux, `[[`, n), use.names = FALSE)
  }), garder)
}

# Colonnes longues -> une matrice jours x mailles par variable. Refuse un jeu
# incomplet (fichier tronqué : jour ou maille manquants).
.sim_reduire <- function(col, annee) {
  cle <- col$LAMBX * 100000 + col$LAMBY
  mailles <- unique(cle)
  jours <- sort(unique(col$DATE))
  dates <- as.Date(as.character(jours), "%Y%m%d")
  i <- cbind(match(col$DATE, jours), match(cle, mailles))
  complet <- length(cle) == length(mailles) * length(jours) &&
    !anyDuplicated(i[, 1] + (i[, 2] - 1) * length(jours)) &&
    length(mailles) >= .sim_min_mailles() &&
    dates[1] == as.Date(sprintf("%d-01-01", annee)) && all(diff(dates) == 1)
  if (!complet) cli::cli_abort("Truncated or incomplete M\u00e9t\u00e9o-France file.")
  vars <- lapply(col[.SIM_VARS], function(v) {
    m <- matrix(NA_integer_, length(jours), length(mailles))
    m[i] <- v
    m
  })
  # LAMBX / LAMBY en hectomètres Lambert II étendu -> mètres (EPSG:27572).
  list(annee = as.integer(annee), dates = dates,
       x = (mailles %/% 100000) * 100, y = (mailles %% 100000) * 100,
       vars = vars)
}

# Une année finie ne se périme pas ; une année incomplète, après un jour.
.sim_perime <- function(sim, chemin) {
  max(sim$dates) < as.Date(sprintf("%d-12-31", sim$annee)) &&
    difftime(Sys.time(), file.mtime(chemin), units = "hours") > 24
}

# L'année réduite, depuis le cache ou Météo-France. `telecharger = FALSE` : cache
# seul (NULL si absent).
.sim_annee <- function(annee, emit = function(p) NULL, telecharger = TRUE) {
  chemin <- .sim_chemin(annee)
  sim <- if (file.exists(chemin)) {
    tryCatch(suppressWarnings(readRDS(chemin)), error = function(e) NULL)
  }
  if (telecharger) .sim_menage()
  if (!telecharger || (!is.null(sim) && !.sim_perime(sim, chemin))) return(sim)
  neuf <- tryCatch(.sim_construire(annee, emit), error = function(e) e)
  if (inherits(neuf, "error")) {
    # Année en cours périmée et Météo-France muet : l'ancienne sert encore.
    if (!is.null(sim)) return(sim)
    stop(neuf)
  }
  neuf
}

# Un processus interrompu laisse son fichier de travail : effacé après un jour.
.sim_menage <- function() {
  f <- list.files(.sim_dir(), pattern = "^(dl|part)_", full.names = TRUE)
  unlink(f[difftime(Sys.time(), file.mtime(f), units = "hours") > 24])
}

.sim_construire <- function(annee, emit) {
  dir.create(.sim_dir(), recursive = TRUE, showWarnings = FALSE)
  tmp <- tempfile("dl_", tmpdir = .sim_dir(), fileext = ".csv.gz")
  part <- tempfile("part_", tmpdir = .sim_dir(), fileext = ".rds")
  on.exit(unlink(c(tmp, part)), add = TRUE)
  lire <- function(nom) {
    emit(list(current = "safran:telechargement", source = "meteo_france",
              annee = annee, mo_recus = 0))
    .sim_telecharger(sprintf("%s/%s", .SIM_BASE_URL, nom), tmp, emit, annee)
    .sim_lire_csv(tmp)
  }
  cli::cli_inform("Downloading M\u00e9t\u00e9o-France SIM {annee} (about 140 MB) into the machine cache.")
  col <- lire(sprintf("QUOT_SIM2_%d.csv.gz", as.integer(annee)))
  # Le fichier annuel s'arrête avant la fin : compléter avec `latest`, pour
  # l'année en cours et, en janvier, pour la précédente. Sans trou seulement.
  recente <- annee >= as.integer(format(.sim_aujourdhui(), "%Y")) - 1L
  if (recente && max(col$DATE) < annee * 10000L + 1231L) {
    plus <- lire("QUOT_SIM2_latest.csv.gz")
    ajout <- plus$DATE %/% 10000L == annee & plus$DATE > max(col$DATE)
    jour <- function(d) as.Date(as.character(d), "%Y%m%d")
    if (any(ajout) && jour(min(plus$DATE[ajout])) == jour(max(col$DATE)) + 1) {
      col <- Map(function(a, b) c(a, b[ajout]), col, plus[names(col)])
    }
  }
  sim <- .sim_reduire(col, annee)
  # Ne jamais remplacer un cache par un plus court (re-daté : revu demain).
  chemin <- .sim_chemin(annee)
  ancien <- if (file.exists(chemin)) {
    tryCatch(suppressWarnings(readRDS(chemin)), error = function(e) NULL)
  }
  if (!is.null(ancien) && max(ancien$dates) > max(sim$dates)) {
    Sys.setFileTime(chemin, Sys.time())
    return(ancien)
  }
  # Écrire à côté puis renommer : un autre processus ne voit qu'un fichier entier.
  saveRDS(sim, part)
  if (!file.rename(part, .sim_chemin(annee))) {
    cli::cli_abort("Could not write the SAFRAN cache.")
  }
  mo <- round(file.size(.sim_chemin(annee)) / 1e6, 1)
  cli::cli_inform("M\u00e9t\u00e9o-France SIM {annee} cached ({mo} MB).")
  emit(list(current = "safran:mise_en_cache", source = "meteo_france",
            annee = annee, taille_mo = mo))
  sim
}

# Forçage par point, aux colonnes et unités de l'EDR GéoSAS (`time`, `DATE`,
# `*_Q`) : .safran_to_meteoland() et biljouR::safran_to_meteo() sont inchangés.
.sim_forcage <- function(points, years, params, emit) {
  ids <- as.character(points$id)
  res <- stats::setNames(vector("list", length(ids)), ids)
  erreurs <- character(0)
  xy <- function(crs) {
    sf::st_coordinates(sf::st_transform(
      sf::st_as_sf(points, coords = c("lon", "lat"), crs = 4326), crs))
  }
  p93 <- xy(2154)
  b <- .SAFRAN_BBOX_FRANCE
  dedans <- p93[, 1] >= b[1] & p93[, 1] <= b[3] & p93[, 2] >= b[2] &
    p93[, 2] <= b[4]
  hors <- "outside the SAFRAN grid"
  erreurs[ids[!dedans]] <- hors
  fin <- function(res, erreurs) {
    attr(res, "erreurs") <- erreurs
    res
  }
  if (!any(dedans)) return(fin(res, erreurs))
  pl <- xy(27572)
  series <- vector("list", length(ids))
  absentes <- integer(0)
  for (an in sort(unique(as.integer(years)))) {
    sim <- tryCatch(.sim_annee(an, emit), error = function(e) e)
    # Année pas encore publiée (début janvier) : les autres restent rendues.
    if (inherits(sim, "nemeton_sim_absente")) {
      absentes <- c(absentes, an)
      next
    }
    if (inherits(sim, "error")) {
      erreurs[ids[dedans]] <- .safran_raison(conditionMessage(sim))
      return(fin(res, erreurs))
    }
    for (i in which(dedans)) {
      d2 <- (sim$x - pl[i, 1])^2 + (sim$y - pl[i, 2])^2
      k <- which.min(d2)
      if (d2[k] > 8000^2) {
        dedans[i] <- FALSE
        erreurs[[ids[i]]] <- hors
        next
      }
      df <- data.frame(time = paste0(format(sim$dates), "T00:00:00Z"),
                       DATE = sim$dates)
      for (p in params) df[[p]] <- sim$vars[[sub("_Q$", "", p)]][, k] / 10
      series[[i]] <- rbind(series[[i]], df)
    }
  }
  for (i in which(dedans)) res[[i]] <- series[[i]]
  if (length(absentes)) {
    manque <- sprintf("SAFRAN year(s) %s not published yet by M\u00e9t\u00e9o-France",
                      paste(absentes, collapse = ", "))
    if (all(vapply(res, is.null, logical(1)))) {
      erreurs[ids[dedans]] <- manque
    } else {
      cli::cli_warn("{manque}.", class = "nemeton_warning_safran_indisponible")
    }
  }
  fin(res, erreurs)
}
