# load_biljou.R — acquisition du forçage météo et du sol pour le bilan hydrique
# BILJOU (regen_bilan_hydrique, spec 027 L2 / §10.2). Patron load_theia_source :
# l'acquisition métier vit au cœur, l'app orchestre/cache.
# ------------------------------------------------------------------
# regen_bilan_hydrique(units, meteo=, sol=, lai_max=) exige :
#   - `meteo` : forçage journalier au format biljouR (date, doy, pet, rain),
#     partagé (data.frame) OU par unité (liste nommée par id) — biljou_run_grid
#     accepte les deux.
#   - `sol`   : un objet biljouR::biljou_soil() (réserve utile `ewm`, racines…).
# Ces deux loaders les produisent sans mettre de logique données dans l'app.

# Points d'extraction = centroïdes des unités, id séquentiel 1..n, lon/lat WGS84.
# MÊME construction que regen_bilan_hydrique() -> les clés de la liste `meteo`
# s'alignent sur les `points$id` du run.
.biljou_points <- function(units) {
  cent <- sf::st_centroid(sf::st_geometry(units))
  ll <- sf::st_coordinates(sf::st_transform(cent, 4326))
  data.frame(id = seq_len(nrow(units)), lon = ll[, 1], lat = ll[, 2])
}

# Service OGC API-EDR SAFRAN-ISBA (GéoSAS/INRAE, données Météo-France SIM
# quotidiennes, 1958->présent, sans authentification). Requête par point.
.BILJOU_SAFRAN_EDR <- "https://api.geosas.fr/edr/collections/safran-isba/position"

# Variables SAFRAN mappées par safran_to_meteo() (cols par défaut) : PET, pluie
# liquide/neige, + T/rayonnement/vent/humidité (utiles si compute_pet).
.BILJOU_SAFRAN_PARAMS <- c("ETP_Q", "PRELIQ_Q", "PRENEI_Q", "T_Q", "SSI_Q",
                           "FF_Q", "HU_Q")

# Variables SAFRAN pour le moteur meteoland (chantier microclimat P4). Ajoute les
# températures min/max journalières indispensables au gel tardif (R7) et au stress
# thermique. Noms EXACTS de la collection `safran-isba` (lus dans l'EDR, PAS
# présumés : `TINF_H_Q`/`TSUP_H_Q` = min/max des 24 T° horaires, pas `TINF_Q`).
.SAFRAN_METEOLAND_PARAMS <- c("T_Q", "TINF_H_Q", "TSUP_H_Q", "PRELIQ_Q",
                              "PRENEI_Q", "HU_Q", "FF_Q", "SSI_Q")

# URL de requête EDR position (chemin PUR, testable) : coords Lambert-93
# (EPSG:2154, CRS robuste de l'API — CRS84/4326 buggé en bêta), plage d'années,
# variables, sortie CSV.
.biljou_safran_edr_url <- function(x, y, years, params = .BILJOU_SAFRAN_PARAMS,
                                   base = .BILJOU_SAFRAN_EDR) {
  sprintf(paste0("%s?coords=POINT(%.1f%%20%.1f)&crs=EPSG:2154",
                 "&datetime=%d-01-01T00:00:00Z/%d-12-31T00:00:00Z",
                 "&parameter-name=%s&f=CSV"),
          base, x, y, min(years), max(years), paste(params, collapse = ","))
}

# Forçage SAFRAN par unité : EDR GéoSAS (une requête CSV par point), relais
# Météo-France quand GéoSAS est muet (voir safran_source.R). data.frame brut par
# point (colonne DATE ajoutée pour safran_to_meteo). Liste nommée par id,
# éléments NULL si vide ; `attr(, "erreurs")` garde la raison de chaque échec
# (audit 1.0), `attr(, "source")` et `attr(, "annees")` disent d'où et quoi.
.biljou_forcing_safran <- function(points, years, emit = NULL,
                                   params = .BILJOU_SAFRAN_PARAMS) {
  if (is.null(emit)) emit <- function(payload) NULL
  choix <- .safran_option()
  n <- nrow(points)
  res <- stats::setNames(vector("list", n), as.character(points$id))
  erreurs <- character(0)
  source <- "geosas"
  if (choix != "meteo_france") {
    xy <- sf::st_coordinates(sf::st_transform(
      sf::st_as_sf(points, coords = c("lon", "lat"), crs = 4326), 2154))
    repond <- .geosas_disponible()
    if (!repond) erreurs[names(res)] <- "G\u00e9oSAS does not answer"
    for (i in seq_len(n)) {
      if (!repond || .geosas_en_panne()) break
      emit(list(current = "biljou:safran_unit", i = i, n = n, id = points$id[i]))
      url <- .biljou_safran_edr_url(xy[i, 1], xy[i, 2], years, params = params)
      lu <- .geosas_lire(url)
      df <- lu$df
      if (is.null(df) || !"time" %in% names(df)) {
        erreurs[[names(res)[i]]] <- lu$raison %||% "empty or malformed EDR response"
        next
      }
      df$DATE <- as.Date(substr(df$time, 1, 10))
      # La requête couvre min..max : ne garder que les années demandées.
      df <- df[as.integer(format(df$DATE, "%Y")) %in% years, , drop = FALSE]
      if (nrow(df)) res[[i]] <- df
    }
  }
  # Relais : GéoSAS muet (au départ ou en route), ou aucun point obtenu. Tous les
  # points sont alors relus chez Météo-France : une seule source par série.
  relais <- choix == "meteo_france" ||
    (choix == "auto" &&
       (.geosas_en_panne() || all(vapply(res, is.null, logical(1)))))
  if (relais) {
    m <- .sim_forcage(points, years, params, emit)
    if (!all(vapply(m, is.null, logical(1)))) {
      erreurs <- attr(m, "erreurs")
      res <- m
      source <- "meteo_france"
    } else {
      erreurs[names(attr(m, "erreurs"))] <- attr(m, "erreurs")
    }
  }
  obtenus <- Filter(Negate(is.null), res)
  # Un point jamais demandé (bascule sans relais) a aussi sa raison.
  sans <- setdiff(names(res)[vapply(res, is.null, logical(1))], names(erreurs))
  erreurs[sans] <- "G\u00e9oSAS does not answer"
  attr(res, "erreurs") <- erreurs
  if (length(obtenus)) {
    attr(res, "source") <- source
    attr(res, "annees") <- sort(unique(unlist(lapply(obtenus, function(d) {
      as.integer(format(d$DATE, "%Y"))
    }))))
  }
  res
}

# Valide `years` (audit 1.0) : entiers finis, plage plausible (ERA5 démarre en
# 1940, SAFRAN en 1958). Obligatoire dès qu'on télécharge ; facultatif pour
# l'injection `raw` (le filtre devient alors un no-op).
.biljou_valider_years <- function(years, required = TRUE) {
  if (is.null(years)) {
    if (required) {
      cli::cli_abort("{.arg years} is required to download the BILJOU forcing.")
    }
    return(NULL)
  }
  annee_max <- as.integer(format(Sys.Date(), "%Y"))
  if (!is.numeric(years) || !length(years) || anyNA(years) ||
      any(!is.finite(years)) || any(years != round(years)) ||
      any(years < 1940 | years > annee_max)) {
    cli::cli_abort(c(
      "{.arg years} must be whole years between 1940 and {annee_max}.",
      x = "Got {.val {years}}."))
  }
  sort(unique(as.integer(years)))
}

# Restreint un meteo (ou une liste de meteo) aux années demandées.
.biljou_filter_years <- function(meteo, years) {
  if (is.null(years)) return(meteo)
  keep <- function(m) m[as.integer(format(as.Date(m$date), "%Y")) %in% years, , drop = FALSE]
  if (is.data.frame(meteo)) keep(meteo) else lapply(meteo, keep)
}

# Agrège un forçage ERA5 horaire (.rsen_forcage_era5) en journalier BILJOU +
# PET Penman. Best-effort ; unités : rad_glbl W/m² moyen -> MJ/m²/j (× 0.0864).
.biljou_era5_meteo <- function(hourly, lat, altitude) {
  day <- as.Date(hourly$obs_time)
  agg <- function(v, f) as.numeric(tapply(v, day, f))
  d <- data.frame(
    date  = as.Date(sort(unique(day))),
    tmean = agg(hourly$temp, mean),
    rg    = agg(hourly$swdown, mean) * 0.0864,
    wind  = agg(hourly$windspeed, mean),
    rh    = agg(hourly$relhum, mean),
    rain  = agg(hourly$precip, sum))
  d$doy <- as.integer(format(d$date, "%j"))
  pet <- biljouR::penman_pet(tmean = d$tmean, rg = d$rg, wind = d$wind,
                             rh = d$rh, doy = d$doy, latitude = lat,
                             altitude = altitude)
  data.frame(date = d$date, doy = d$doy, pet = pmax(as.numeric(pet), 0),
             rain = d$rain)
}

# Forçage ERA5-Land par unité (fallback). Réutilise .rsen_forcage_era5 (mcera5).
# Best-effort : NULL si mcera5/clé/réseau absent. Validé sur données réelles.
.biljou_forcing_era5 <- function(points, years, cache_dir, altitude = 0,
                                 emit = NULL) {
  if (is.null(emit)) emit <- function(payload) NULL
  if (!requireNamespace("mcera5", quietly = TRUE) || is.null(years)) return(NULL)
  n <- nrow(points)
  # Toutes les requêtes mensuelles (points x années) partent en un lot : leurs
  # attentes dans la file du CDS se chevauchent.
  # Progression du lot sous la clé BILJOU : `i`/`n` y comptent les mois terminés.
  # L'attente en file CDS passe sous `biljou:era5_attente`, mêmes champs que
  # `regen_expo:era5_attente`.
  .rsen_era5_assurer(points, years, cache_dir, emit = function(p) {
    if (identical(p$current, "regen_expo:era5_attente")) {
      emit(utils::modifyList(p, list(current = "biljou:era5_attente")))
    } else {
      emit(list(current = "biljou:era5_download", i = p$mois_i, n = p$mois_n,
                year = p$year))
    }
  })
  out <- lapply(seq_len(n), function(i) {
    p <- points[i, ]
    hourly <- do.call(rbind, lapply(years, function(y) {
      emit(list(current = "biljou:era5_download", i = i, n = n,
                id = p$id, year = y))
      .rsen_forcage_era5(p$lon, p$lat, y, cache_dir)
    }))
    .biljou_era5_meteo(hourly, lat = p$lat, altitude = altitude)
  })
  stats::setNames(out, as.character(points$id))
}

#' Acquire the BILJOU daily meteorological forcing for an AOI
#'
#' @description
#' Produce the `meteo` input of [regen_bilan_hydrique()] — a daily forcing at the
#' biljouR format (`date`, `doy`, `pet`, `rain`) — over `years` for `aoi`, from
#' SAFRAN (French primary) or ERA5-Land (fallback). SAFRAN is fetched from the
#' GéoSAS OGC API-EDR (`safran-isba`, Météo-France SIM daily, **no
#' authentication**) per unit centroid; ERA5-Land uses `mcera5` (needs a CDS key).
#' Acquisition lives in the core (rule #1); the app only orchestrates and caches
#' (pattern: [load_theia_source()], spec 027 §10.2).
#'
#' Returns a **named list of per-unit `meteo` data frames** (keyed by the same
#' sequential ids as `regen_bilan_hydrique()`'s grid points), directly consumable
#' by `biljou_run_grid()`; or a single `data.frame` when a shared `raw` series is
#' passed. Degrades to `NULL` when the source is unavailable (no `biljouR`, no CDS
#' key, network failure, AOI outside coverage) so the caller can fall back.
#'
#' @param aoi An `sf`/`sfc` of the management units (their centroids are sampled).
#' @param years Integer year(s) to fetch: whole years between 1940 and the
#'   current year. Required unless `raw` is given (then `NULL` keeps every year).
#' @param source `"safran"` (default, France, GéoSAS OGC API-EDR, no key) or
#'   `"era5"` (fallback, `mcera5`, needs a CDS key).
#' @param cache_dir Directory for the ERA5 downloads (default a tempdir).
#' @param era5_cache_dir Directory for the ERA5 `.nc` files; `NULL` (default)
#'   uses `cache_dir`. Same argument as in [regen_sensibilite()]: files are
#'   named by rounded position and year, so it can be shared across projects.
#' @param raw Optional raw SAFRAN `data.frame` to convert instead of downloading
#'   (via [biljouR::safran_to_meteo()]) — the tested injection path.
#' @param points Optional pre-built `data.frame(id, lon, lat)` (defaults to the
#'   `aoi` centroids).
#' @param latitude,altitude Site latitude/altitude for PET when `raw`/ERA5 need a
#'   Penman estimate (`latitude` defaults to the AOI centroid).
#' @param compute_pet Passed to [biljouR::safran_to_meteo()] (SAFRAN provides
#'   `ETP_Q`, so the default `FALSE` is used unless a Penman estimate is wanted).
#' @param progress_callback Optional function called at each step with a
#'   `list(current = <key>, …)` payload (monitoring pattern). Keys:
#'   `"biljou:safran_unit"` (`i`/`n`/`id`), `"biljou:era5_download"`
#'   (`i`/`n`/`id`/`year`; while the batched ERA5 requests run, `i`/`n` count
#'   the monthly files completed, without `id`), `"biljou:era5_attente"`
#'   (`mois_i`/`mois_n`/`attente_file_s`/`etat_cds`, every 5 min while ERA5
#'   requests wait at the CDS), `"biljou:complete"` (`n_units`, `missing_ids`),
#'   `"biljou:unavailable"` (`reason`, `missing_ids`). The app maps these to
#'   bottom-right notifications during the forcing download. A callback error is
#'   never fatal.
#' @param ... Ignored (forward-compat).
#'
#' @return A per-unit named list of `meteo` data frames (or a single
#'   `data.frame`), or `NULL` on graceful degradation. Units whose SAFRAN
#'   request failed are left out of the list, with a warning of class
#'   `nemeton_warning_safran_indisponible` naming their ids. With SAFRAN, the
#'   result carries the attributes `source` (`"geosas"` or `"meteo_france"`)
#'   and `annees` (years actually returned; a year Météo-France has not
#'   published yet is left out with a warning).
#' @section SAFRAN relay:
#' GeoSAS is read first. When it does not answer (a 10 s probe, or two failures
#' in a row; remembered a few minutes for the R session), the same SIM daily
#' data are read from the Meteo-France yearly files on data.gouv.fr (Licence
#' Ouverte 2.0, about 140 MB per year), reduced once into a machine-wide cache
#' (`safran_sim/` under the nemeton global cache directory). Set
#' `options(nemeton.safran_source = "geosas")` or `"meteo_france"` to force one.
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @export
load_biljou_forcing <- function(aoi, years, source = c("safran", "era5"),
                                cache_dir = NULL, era5_cache_dir = NULL,
                                raw = NULL, points = NULL,
                                latitude = NULL, altitude = 0,
                                compute_pet = FALSE, progress_callback = NULL,
                                ...) {
  # Progression par étapes (patron monitoring) : chaque unité/année publie un
  # payload list(current=…) que l'app affiche en notification. No-op si NULL.
  # Jamais fatal : un callback qui lève ne doit pas tuer l'acquisition.
  emit <- function(payload) {
    if (!is.null(progress_callback))
      tryCatch(progress_callback(payload), error = function(e) invisible(NULL))
  }
  source <- match.arg(source)
  years <- .biljou_valider_years(years, required = is.null(raw))
  if (!requireNamespace("biljouR", quietly = TRUE) ||
      !requireNamespace("sf", quietly = TRUE)) {
    emit(list(current = "biljou:unavailable", reason = "deps"))
    return(NULL)
  }
  if (is.null(cache_dir)) cache_dir <- file.path(tempdir(), "biljou_forcing")
  if (!is.null(era5_cache_dir)) cache_dir <- era5_cache_dir
  if (is.null(points) && !is.null(aoi)) points <- .biljou_points(aoi)
  if (is.null(latitude) && !is.null(points)) latitude <- stats::median(points$lat)

  # Injection `raw` : conversion directe (chemin testé, série partagée).
  if (!is.null(raw)) {
    meteo <- tryCatch(
      biljouR::safran_to_meteo(raw, compute_pet = compute_pet,
                               latitude = latitude, altitude = altitude),
      error = function(e) NULL)
    emit(list(current = if (is.null(meteo)) "biljou:unavailable" else "biljou:complete",
              source = "raw"))
    return(.biljou_filter_years(meteo, years))
  }

  manquants <- character(0)
  raison_echec <- NULL
  fournisseur <- NULL
  annees <- NULL
  meteo <- tryCatch({
    if (source == "safran") {
      # Acquisition SAFRAN via l'OGC API-EDR GéoSAS (sans auth) -> data.frame
      # brut par unité -> safran_to_meteo() (ETP_Q fourni : pas de Penman).
      raws <- .biljou_forcing_safran(points, years, emit = emit)
      erreurs <- attr(raws, "erreurs") %||% character(0)
      fournisseur <- attr(raws, "source")
      annees <- attr(raws, "annees")
      m <- lapply(names(raws), function(id) {
        df <- raws[[id]]
        if (is.null(df)) return(NULL)
        tryCatch(
          biljouR::safran_to_meteo(df, compute_pet = compute_pet,
                                   latitude = latitude, altitude = altitude),
          error = function(e) {
            erreurs[[id]] <<- conditionMessage(e)
            NULL
          })
      })
      names(m) <- names(raws)
      vides <- vapply(m, is.null, logical(1))
      manquants <- names(m)[vides]
      # Audit 1.0 : une unité sans forçage était retirée EN SILENCE ; on nomme
      # les unités perdues et la première raison.
      if (length(manquants)) {
        raison_echec <- unname(erreurs[manquants][1])
        raison_echec <- .safran_raison(raison_echec %||% "no data")
        cli::cli_warn(c(
          "SAFRAN forcing unavailable for {length(manquants)} unit{?s} out of {length(m)}; dropped from the BILJOU run.",
          i = "Unit id{?s}: {.val {manquants}}.",
          x = "First error: {raison_echec}"),
          class = "nemeton_warning_safran_indisponible")
      }
      m <- m[!vides]
      if (!length(m)) NULL else m
    } else {
      .biljou_forcing_era5(points, years, cache_dir, altitude = altitude,
                           emit = emit)
    }
  }, error = function(e) {
    raison_echec <<- .safran_raison(conditionMessage(e))
    cli::cli_warn(c("BILJOU {source} forcing acquisition failed.",
                    x = "{raison_echec}"),
                  class = if (source == "safran") "nemeton_warning_safran_indisponible")
    NULL
  })
  if (is.null(meteo)) {
    emit(list(current = "biljou:unavailable", source = source,
              reason = raison_echec, missing_ids = manquants))
    return(NULL)
  }
  emit(list(current = "biljou:complete", source = source,
            provider = fournisseur,
            n_units = length(meteo), missing_ids = manquants))
  meteo <- .biljou_filter_years(meteo, years)
  attr(meteo, "source") <- fournisseur
  attr(meteo, "annees") <- annees
  meteo
}

#' Build the BILJOU soil object(s) for management units
#'
#' @description
#' Produce the `sol` input of [regen_bilan_hydrique()] — one or several
#' [biljouR::biljou_soil()] objects (extractable water `ewm`, root fractions,
#' macro/micro porosity, initial fill).
#'
#' **Two modes.**
#' * `source = "uniform"` (default): a **single** shared soil, as in v0.146.x.
#'   `ewm` is then the reserve *per soil layer* (1 to 3 layers, per BILJOU) —
#'   **not** per unit.
#' * `source = "soilgrids"`: one **single-layer soil per unit**, its `ewm`
#'   derived from SoilGrids 250 m through the Saxton & Rawls pedotransfer
#'   function ([ewm_depuis_soilgrids()]). Returns a list named by unit id,
#'   which `biljou_run_grid()` indexes per point — this is what spatialises the
#'   water balance (spec 035).
#'
#' Falls back to the uniform soil, with a warning, when SoilGrids cannot be
#' reached. Units whose `ewm` is `NA` or non-positive get the `ewm` default,
#' since [biljouR::biljou_soil()] rejects non-positive reserves.
#'
#' @param units An `sf`/`sfc` of the management units. Required when
#'   `source = "soilgrids"`.
#' @param ewm Maximum extractable water (mm). Default `150`. Under
#'   `source = "uniform"` it is the reserve per soil layer (length 1-3); under
#'   `source = "soilgrids"` it is only the per-unit fallback value.
#' @param source `"uniform"` (default, shared soil) or `"soilgrids"` (per-unit
#'   soil from SoilGrids + pedotransfer).
#' @param rooting_depth_cm Rooting depth in cm passed to [ewm_depuis_soilgrids()]
#'   (default 100). Ignored under `source = "uniform"`.
#' @param country ISO country code for the datasource lookup. Default `"FR"`.
#' @param roots,macro,micro,init Passed to [biljouR::biljou_soil()] (root
#'   fractions, macro/micro porosity, initial fill fraction).
#' @param progress_callback Optional monitoring callback, forwarded to
#'   [ewm_depuis_soilgrids()].
#' @param ... Ignored (forward-compat).
#'
#' @return A `biljou_soil` object (uniform mode), a **named list** of
#'   `biljou_soil` objects keyed by unit id (SoilGrids mode), or `NULL` when
#'   `biljouR` is unavailable.
#' @section Lifecycle:
#' Experimental: may change in any release, without deprecation (spec 057).
#'
#' @seealso [ewm_depuis_soilgrids()], [regen_bilan_hydrique()]
#' @export
build_biljou_soil <- function(units = NULL, ewm = 150,
                              source = c("uniform", "soilgrids"),
                              rooting_depth_cm = 100, country = "FR",
                              roots = NULL, macro = NULL, micro = NULL,
                              init = 1, progress_callback = NULL, ...) {
  source <- match.arg(source)
  if (!requireNamespace("biljouR", quietly = TRUE)) return(NULL)
  # ewm NULL/NA (ex. champ UI vidé -> na_null) : retomber sur le défaut plutôt
  # que de propager NULL à biljou_soil (qui échoue « between 1 and 3 layers »).
  if (is.null(ewm) || (length(ewm) == 1 && is.na(ewm))) ewm <- 150

  make_soil <- function(e) {
    args <- list(ewm = e, init = init)
    if (!is.null(roots)) args$roots <- roots
    if (!is.null(macro)) args$macro <- macro
    if (!is.null(micro)) args$micro <- micro
    do.call(biljouR::biljou_soil, args)
  }

  if (identical(source, "uniform")) return(make_soil(ewm))

  # --- Mode SoilGrids : un sol mono-couche par UGF (spec 035 D2/D6). ---
  if (is.null(units)) {
    cli::cli_abort("{.arg units} is required when {.code source = \"soilgrids\"}.")
  }
  per_unit <- ewm_depuis_soilgrids(units, rooting_depth_cm = rooting_depth_cm,
                                   country = country,
                                   progress_callback = progress_callback)
  if (is.null(per_unit)) {
    cli::cli_warn(c(
      "SoilGrids is unreachable; falling back to a uniform soil ({.val {ewm[1]}} mm).",
      i = "Check network access to {.url https://files.isric.org}."))
    return(make_soil(ewm))
  }

  # biljou_soil() refuse ewm <= 0 : NA / roche affleurante -> valeur de repli.
  bad <- !is.finite(per_unit) | per_unit <= 0
  if (any(bad)) {
    cli::cli_warn("{sum(bad)} unit{?s} without usable soil data; using {.val {ewm[1]}} mm.")
    per_unit[bad] <- ewm[1]
  }
  ids <- as.character(seq_len(nrow(units)))
  stats::setNames(lapply(per_unit, make_soil), ids)
}
