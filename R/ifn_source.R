# ifn_source.R — accès aux données brutes de l'inventaire forestier national
# ===========================================================================
# Téléchargement et chargement de l'export annuel de l'IGN
# (https://inventaire-forestier.ign.fr/dataIFN/), sous Licence Ouverte
# Etalab v2.0.
#
# Reprise intégrale — et non simple dépendance — de la capacité offerte par
# `FrenchNFIfindeR::get_NFI()` (Jérémy Borderieux, AgroParisTech, GPL-3).
# `nemeton` n'importe pas ce package : le code est réécrit ici, avec cinq
# différences délibérées, documentées dans la rubrique « Improvements » de
# `ifn_charger()`.

.IFN_BASE_URL <- "https://inventaire-forestier.ign.fr/dataifn/data"

.ifn_url <- function(campagne) {
  sprintf("%s/export_dataifn_2005_%d.zip", .IFN_BASE_URL, as.integer(campagne))
}

# Dossier de cache durable de l'archive : option `nemeton.ifn_cache`, sinon
# `tools::R_user_dir("nemeton", "cache")/ifn` (et non plus `tempdir()`).
.ifn_cache_dir <- function() {
  opt <- getOption("nemeton.ifn_cache")
  if (is.character(opt) && length(opt) == 1L && !is.na(opt) && nzchar(opt)) {
    return(path.expand(opt))
  }
  file.path(tools::R_user_dir("nemeton", "cache"), "ifn")
}

# Hors ligne : la plus récente archive saine déjà en cache, ou NULL.
.ifn_archive_en_cache <- function(dest_dir) {
  f <- list.files(dest_dir, pattern = "^export_dataifn_2005_[0-9]{4}\\.zip$",
                  full.names = TRUE)
  if (!length(f)) return(NULL)
  an <- as.integer(sub("^.*_([0-9]{4})\\.zip$", "\\1", f))
  for (i in order(an, decreasing = TRUE)) {
    if (.zip_lisible(f[i])) {
      return(list(campagne = an[i], millesime = paste0("2005-", an[i]),
                  url = .ifn_url(an[i])))
    }
  }
  NULL
}

# Point d'appel unique du téléchargement (substituable dans les tests).
.ifn_download <- function(url, dest) {
  utils::download.file(url, dest, mode = "wb", quiet = TRUE)
}

.ifn_url_existe <- function(url) {
  if (!requireNamespace("curl", quietly = TRUE)) {
    cli::cli_abort("Package {.pkg curl} is required to probe the IFN export.")
  }
  tryCatch({
    h <- curl::new_handle(nobody = TRUE, timeout = 30L)
    identical(curl::curl_fetch_memory(url, handle = h)$status_code, 200L)
  }, error = function(e) FALSE)
}

#' Latest available French NFI campaign
#'
#' @description
#' Probes the IGN download server for the most recent annual export, walking
#' back year by year from `depuis`.
#'
#' This is deliberately dynamic. `FrenchNFIfindeR` pins the URL to the
#' 2005-2023 export in its source, and is therefore one campaign behind as
#' soon as the IGN publishes a new one — which it does every autumn.
#'
#' @param depuis Year to start probing from. Defaults to the current year.
#' @param back How many years to walk back before giving up. Default `5`.
#'
#' @return A list with `campagne` (integer, the last campaign covered),
#'   `millesime` (e.g. `"2005-2024"`) and `url`.
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @export
#' @examples
#' \dontrun{
#' ifn_campagne_disponible()
#' }
ifn_campagne_disponible <- function(depuis = NULL, back = 5L) {
  depuis <- as.integer(depuis %||% format(Sys.Date(), "%Y"))
  for (y in seq(depuis, depuis - as.integer(back))) {
    u <- .ifn_url(y)
    if (.ifn_url_existe(u)) {
      return(list(campagne = y, millesime = paste0("2005-", y), url = u))
    }
  }
  cli::cli_abort(
    "No IFN export found within {back} year{?s} back from {depuis}."
  )
}

#' Download the raw French NFI export
#'
#' @description
#' Fetches the IGN annual export archive and caches it in `dest_dir`. An
#' archive already present is reused, never re-downloaded silently and never
#' by asking the user a question — see the note below.
#'
#' @section Non-interactive by design:
#' `FrenchNFIfindeR::get_NFI()` calls `readline()` when raw data is already on
#' disk, asking whether to reuse or re-download. That blocks in any
#' non-interactive context — a `future` worker, a CI job, a scheduled build —
#' which is exactly where a download step belongs. Here the choice is an
#' argument: `force = FALSE` reuses, `force = TRUE` re-downloads.
#'
#' @param dest_dir Directory holding the cached archive. Created if needed.
#'   See the cache section below for the default.
#' @param campagne Campaign year to fetch: a single year, 2005 or later.
#'   `NULL` (default) resolves the most recent one via
#'   [ifn_campagne_disponible()].
#' @param force Re-download even when the archive is already cached. A cached
#'   archive that cannot be read back (truncated download) is discarded and
#'   downloaded again; a download is written to a temporary file and moved
#'   into place only once its zip directory reads back.
#'
#' @section Durable cache:
#' The archive (about 65 MB) is kept across R sessions. By default it lives in
#' `file.path(tools::R_user_dir("nemeton", "cache"), "ifn")`; set
#' `options(nemeton.ifn_cache = "<dir>")` to use another folder. To free the
#' space, delete that folder (or the `.zip` inside it): the next call
#' downloads again. A given campaign is downloaded once; a newer published
#' campaign is a new file.
#'
#' When the IGN server cannot be reached (offline, server down) and a valid
#' archive is already cached, the most recent cached campaign is used, with a
#' message saying so; without any cached archive the error is unchanged.
#'
#' @return The path to the cached `.zip`, invisibly, with attributes
#'   `campagne`, `millesime`, `date` (modification time of the archive,
#'   `POSIXct`) and `hors_ligne` (`TRUE` when the server was unreachable and
#'   the cached archive was used).
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @export
#' @examples
#' \dontrun{
#' zip <- ifn_telecharger(file.path(tempdir(), "ifn"))
#' }
ifn_telecharger <- function(dest_dir = .ifn_cache_dir(), campagne = NULL, force = FALSE) {
  if (!is.character(dest_dir) || length(dest_dir) != 1L) {
    cli::cli_abort("{.arg dest_dir} must be a single directory path.")
  }
  if (!is.null(campagne)) {
    # Une campagne est une année unique : 2005 (première campagne annuelle)
    # au plus tôt, l'année en cours au plus tard.
    an_max <- as.integer(format(Sys.Date(), "%Y"))
    if (!is.numeric(campagne) || length(campagne) != 1L || is.na(campagne) ||
        campagne != round(campagne) || campagne < 2005 || campagne > an_max) {
      cli::cli_abort(
        "{.arg campagne} must be a single year between 2005 and {an_max}."
      )
    }
  }
  hors_ligne <- FALSE
  info <- if (is.null(campagne)) {
    tryCatch(ifn_campagne_disponible(), error = function(e) {
      repli <- if (isTRUE(force)) NULL else .ifn_archive_en_cache(dest_dir)
      if (is.null(repli)) stop(e)
      cli::cli_alert_warning(
        "IGN server unreachable: using the cached IFN export {repli$millesime}."
      )
      hors_ligne <<- TRUE
      repli
    })
  } else {
    list(campagne = as.integer(campagne),
         millesime = paste0("2005-", as.integer(campagne)),
         url = .ifn_url(campagne))
  }
  dir.create(dest_dir, showWarnings = FALSE, recursive = TRUE)
  path <- file.path(dest_dir, basename(info$url))

  # Une archive en cache n'est resservie que si son répertoire central se
  # lit : un zip tronqué (téléchargement interrompu) est supprimé puis
  # retéléchargé, au lieu de faire échouer `ifn_charger()` indéfiniment.
  if (!isTRUE(force) && .cache_valid_or_drop(path, .zip_lisible)) {
    cli::cli_alert_info("Using cached IFN export {.file {basename(path)}}.")
  } else {
    cli::cli_alert_info("Downloading IFN export {info$millesime} (~65 MB).")
    # Le délai par défaut de R (60 s) coupe un export de ~65 Mo sur une
    # connexion modeste : relevé localement, sans toucher l'option globale.
    old <- options(timeout = max(1800, getOption("timeout")))
    on.exit(options(old), add = TRUE)
    # Téléchargement vers un temporaire du même dossier, promu seulement
    # si l'archive se relit : jamais de zip partiel sous le nom définitif.
    .atomic_write(
      path,
      writer = function(tmp) .ifn_download(info$url, tmp),
      validate = .zip_lisible
    )
  }
  attr(path, "campagne")  <- info$campagne
  attr(path, "millesime") <- info$millesime
  attr(path, "date")      <- file.mtime(path)
  attr(path, "hors_ligne") <- hors_ligne
  invisible(path)
}

#' Load raw French NFI tables
#'
#' @description
#' Reads the requested CSV tables out of the IGN export archive and returns
#' them. Column names are kept **as published by the IGN** (upper case:
#' `IDP`, `ESPAR`, `VEGET5`…), so the IGN documentation shipped inside the
#' archive applies directly.
#'
#' @section Improvements over `FrenchNFIfindeR::get_NFI()`:
#' This is a reimplementation, not a wrapper — `nemeton` does not depend on
#' that package. Five deliberate differences:
#' \enumerate{
#'   \item **Dynamic campaign** — the download URL is discovered
#'     ([ifn_campagne_disponible()]) instead of being pinned in the source,
#'     which leaves the original one campaign behind each autumn.
#'   \item **Non-interactive** — no `readline()` prompt; see [ifn_telecharger()].
#'   \item **Selective tables** — only the tables asked for are read. The
#'     original always reads five, including `FLORE.csv` (~58 MB) and
#'     `ECOLOGIE.csv`, even when only trees are needed.
#'   \item **Returns a value** — the original defaults to
#'     `export_to_env = TRUE`, assigning six objects into the global
#'     environment. Here the tables are returned as a named list.
#'   \item **No silent derivation** — the original imputes missing heights and
#'     increments from plot/species/size-class means, and adds computed basal
#'     areas, as a side effect of loading. Loading here returns the published
#'     data unchanged; derivations belong to the caller, where they can be
#'     documented and tested.
#' }
#'
#' @param tables Character vector of table names, without extension, e.g.
#'   `c("ARBRE", "PLACETTE")`. Available: `ARBRE`, `PLACETTE`, `ECOLOGIE`,
#'   `COUVERT`, `FLORE`, `HABITAT`, `BOIS_MORT`, `metadonnees`,
#'   `espar-cdref13`.
#' @param campagne Campaign year, or `NULL` for the most recent.
#' @param dest_dir Directory holding (or receiving) the cached archive.
#'   Defaults to a durable per-user cache (see the cache section of
#'   [ifn_telecharger()]: `tools::R_user_dir("nemeton", "cache")/ifn`, or
#'   `options(nemeton.ifn_cache = )`), no longer a session temporary directory.
#' @param visite Optional visit filter applied to `PLACETTE` only: `1` (first
#'   measurement), `2` (the five-year revisit) or `c(1, 2)`. `NULL` keeps all.
#' @param force Passed to [ifn_telecharger()].
#'
#' @return A named list of data.frames, one per requested table, carrying
#'   the attributes `millesime`, `campagne`, `date` (modification time of the
#'   archive read) and `archive` (its path).
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @references
#' IGN — Inventaire forestier national français, Données brutes, Campagnes
#' annuelles 2005 et suivantes, <https://inventaire-forestier.ign.fr/dataIFN/>.
#' Licence Ouverte Etalab v2.0. Approach after `FrenchNFIfindeR::get_NFI()`
#' (J. Borderieux, GPL-3).
#'
#' @export
#' @examples
#' \dontrun{
#' d <- ifn_charger(c("ARBRE", "PLACETTE"), visite = 1)
#' nrow(d$ARBRE)
#' }
ifn_charger <- function(tables = c("ARBRE", "PLACETTE"), campagne = NULL,
                        dest_dir = .ifn_cache_dir(),
                        visite = NULL, force = FALSE) {
  if (!is.character(tables) || length(tables) == 0L) {
    cli::cli_abort("{.arg tables} must be a non-empty character vector.")
  }
  if (!is.null(visite) && !all(visite %in% c(1, 2))) {
    cli::cli_abort("{.arg visite} must be 1, 2 or c(1, 2).")
  }
  zip <- ifn_telecharger(dest_dir, campagne = campagne, force = force)
  millesime <- attr(zip, "millesime")

  dispo <- utils::unzip(zip, list = TRUE)$Name
  voulus <- paste0(tables, ".csv")
  manquants <- setdiff(voulus, dispo)
  if (length(manquants) > 0L) {
    cli::cli_abort(c(
      "Table{?s} not found in the IFN archive: {.val {manquants}}.",
      "i" = "Available: {.val {sub('\\\\.csv$', '', grep('\\\\.csv$', dispo, value = TRUE))}}."
    ))
  }

  # Extraction dans un dossier temporaire : `fread` ne lit pas une connexion
  # `unz()`, et `cmd = \"unzip -p\"` ne serait pas portable hors Unix.
  tmp <- file.path(tempdir(), paste0("ifn_", basename(tempfile())))
  dir.create(tmp, showWarnings = FALSE, recursive = TRUE)
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  .unzip_safe(zip, files = voulus, exdir = tmp)

  lire_une <- function(nom) {
    f <- file.path(tmp, paste0(nom, ".csv"))
    if (requireNamespace("data.table", quietly = TRUE)) {
      d <- data.table::fread(f, sep = ";", showProgress = FALSE,
                             colClasses = "character", data.table = FALSE)
    } else {
      d <- utils::read.csv2(f, stringsAsFactors = FALSE, colClasses = "character")
    }
    # Le premier en-tête porte un BOM UTF-8 dans l'export IGN.
    names(d) <- sub("^\ufeff", "", names(d))
    d
  }

  out <- stats::setNames(lapply(tables, lire_une), tables)

  if (!is.null(visite) && "PLACETTE" %in% tables) {
    p <- out$PLACETTE
    out$PLACETTE <- p[p$VISITE %in% as.character(visite), , drop = FALSE]
  }
  attr(out, "millesime") <- millesime
  attr(out, "campagne") <- attr(zip, "campagne")
  attr(out, "date") <- attr(zip, "date")
  attr(out, "archive") <- as.character(zip)
  out
}
