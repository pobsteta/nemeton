# ============================================================
# reconfort_ingest.R — RECONFORT Sentinel-2 acquisition (L2b.2)
# ------------------------------------------------------------
# IOTA²-native ingestion (cadrage L2b D1): RECONFORT does not reuse
# the FAST COG cache — IOTA² wants raw MUSCATE L2A scenes in its own
# per-tile layout. This module:
#   1. resolves which Sentinel-2 MGRS tile(s) an AOI falls on, from a
#      bundled France tiling grid (no network);
#   2. drives the vendored upstream download (pygeodes/GEODES) and
#      unzip scripts via a subprocess in the conda env, populating the
#      `<s2_root>/extracted/<tile>/` layout the map-production step
#      (L2b.3) consumes.
#
# The actual download needs the conda env (L2b.1) + a GEODES account
# (`pygeodes-config.json`) + tens of GB of S2 — opt-in / out of CI.
# ============================================================


# Session cache for the (small) bundled tiling grid.
.reconfort_tiles_cache <- new.env(parent = emptyenv())


#' Load the bundled Sentinel-2 MGRS tiling grid (metropolitan France)
#'
#' Reads `inst/extdata/s2_mgrs_tiles_fr.geojson` (188 tiles, EPSG:4326)
#' and caches it for the session.
#' @keywords internal
.reconfort_load_s2_tiles <- function() {
  if (is.null(.reconfort_tiles_cache$grid)) {
    p <- system.file("extdata", "s2_mgrs_tiles_fr.geojson", package = "nemeton")
    if (!nzchar(p) || !file.exists(p)) {
      p <- file.path("inst", "extdata", "s2_mgrs_tiles_fr.geojson")  # dev mode
    }
    if (!file.exists(p)) {
      cli::cli_abort(c(
        "Cannot find {.file s2_mgrs_tiles_fr.geojson}.",
        i = "Run {.code Rscript data-raw/build_s2_mgrs_tiles_fr.R} to (re)build it."
      ))
    }
    .reconfort_tiles_cache$grid <- sf::st_read(p, quiet = TRUE)
  }
  .reconfort_tiles_cache$grid
}


#' Sentinel-2 MGRS tile(s) covering an AOI
#'
#' Intersects an area of interest with the bundled France Sentinel-2
#' tiling grid and returns the MGRS tile code(s) the RECONFORT/IOTA²
#' chain must fetch. Entirely local (no network).
#'
#' @param aoi An `sf`/`sfc` polygon (any CRS).
#' @param prefix Prefix codes with `"T"` (e.g. `"T31UDP"`), as IOTA²
#'   and `list_tiles` expect. Default `TRUE`. `FALSE` returns the bare
#'   MGRS code (`"31UDP"`).
#'
#' @return Character vector of tile codes (sorted, deduplicated). Empty
#'   (with a warning) when the AOI falls outside the bundled grid —
#'   RECONFORT is calibrated on Centre-Val de Loire, and the grid
#'   covers metropolitan France.
#' @keywords internal
#' @noRd
reconfort_aoi_tiles <- function(aoi, prefix = TRUE) {
  if (!inherits(aoi, "sf") && !inherits(aoi, "sfc")) {
    cli::cli_abort("{.arg aoi} must be an sf or sfc object.")
  }
  grid <- .reconfort_load_s2_tiles()
  geom <- sf::st_geometry(aoi)
  # The bundled grid is a GeoJSON (EPSG:4326), so st_union/st_intersects run
  # under s2. A project zone drawn/imported with a degenerate ring (e.g.
  # "Loop N is not valid: Edge M is degenerate (duplicate vertex)") makes s2
  # abort the whole tile resolution. Repair with st_make_valid() and retry
  # once, mirroring the BD Forêt intersection guard; only pay the repair
  # cost when the raw resolution actually fails.
  # La réparation arrondit à 1 cm dans le CRS projeté (.geom_valide_s2) : un
  # st_make_valid() seul rend une géométrie valide pour GEOS que s2 rejette
  # encore (Couchey, zone 63). En dernier recours, intersection plane en degrés
  # (sf_use_s2(FALSE)) : la grille de tuiles fait 110 km, la précision suffit.
  .aoi_hit <- function(g) {
    aoi_g <- sf::st_union(sf::st_transform(g, sf::st_crs(grid)))
    suppressWarnings(sf::st_intersects(grid, aoi_g, sparse = FALSE)[, 1])
  }
  hit <- tryCatch(
    .aoi_hit(geom),
    error = function(e) {
      cli::cli_alert_info(
        "AOI has an invalid geometry ({e$message}); repairing at 1 cm precision and retrying...")
      g <- .geom_valide_s2(geom)
      tryCatch(.aoi_hit(g), error = function(e2) {
        cli::cli_alert_info(
          "AOI still invalid for s2 ({e2$message}); intersecting in planar mode.")
        old <- suppressMessages(sf::sf_use_s2(FALSE))
        on.exit(suppressMessages(sf::sf_use_s2(old)), add = TRUE)
        .aoi_hit(sf::st_make_valid(g))
      })
    }
  )
  tiles <- sort(unique(as.character(grid$tile[hit])))
  if (length(tiles) == 0L) {
    cli::cli_warn(c(
      "The AOI intersects no Sentinel-2 tile in the bundled France grid.",
      i = "RECONFORT covers metropolitan France (Centre-Val de Loire calibration)."
    ))
    return(character(0))
  }
  if (prefix) paste0("T", tiles) else tiles
}


# Sérialise une valeur R en littéral JSON pour un `.cfg` RECONFORT.
# Le lecteur Python (`load_config_variable`, utils/utils.py) parse chaque
# valeur avec `json.loads` : plus d'`eval()`, donc une valeur contenant une
# quote, un saut de ligne ou du code Python reste une simple chaîne.
# Longueur 1 -> scalaire JSON ; longueur != 1 -> tableau JSON (liste Python).
.reconfort_cfg_value <- function(x) {
  if (is.factor(x)) x <- as.character(x)
  if (is.null(x) || !is.atomic(x)) {
    cli::cli_abort("RECONFORT cfg values must be atomic vectors.")
  }
  out <- if (length(x) == 1L) {
    jsonlite::toJSON(unname(x), auto_unbox = TRUE, digits = NA, na = "null")
  } else {
    jsonlite::toJSON(unname(x), auto_unbox = FALSE, digits = NA, na = "null")
  }
  as.character(out)
}


#' Write a RECONFORT `.cfg` file (`key=<json-literal>` per line)
#'
#' Keys must be Python identifiers; values are JSON-encoded so that the
#' Python reader (`load_config_variable`) never evaluates them as code.
#' @keywords internal
.reconfort_write_cfg <- function(path, kv) {
  keys <- names(kv)
  if (length(kv) && (is.null(keys) ||
                     any(!grepl("^[A-Za-z_][A-Za-z0-9_]*$", keys)))) {
    cli::cli_abort("Invalid RECONFORT cfg key(s): {.val {keys}}.")
  }
  lines <- vapply(keys,
                  function(k) paste0(k, "=", .reconfort_cfg_value(kv[[k]])),
                  character(1))
  writeLines(lines, path)
  invisible(path)
}


#' Resolve the GEODES account config path
#'
#' Default `options(nemeton.geodes_config)`, else
#' `<user_data_dir>/nemeton/pygeodes-config.json`. Aborts if missing.
#' @keywords internal
.reconfort_geodes_config <- function(path = NULL) {
  if (is.null(path)) {
    path <- getOption("nemeton.geodes_config")
  }
  if (is.null(path)) {
    base <- if (requireNamespace("rappdirs", quietly = TRUE)) {
      rappdirs::user_data_dir("nemeton", "nemeton")
    } else {
      file.path(Sys.getenv("HOME"), ".local", "share", "nemeton")
    }
    path <- file.path(base, "pygeodes-config.json")
  }
  if (!file.exists(path)) {
    cli::cli_abort(c(
      "GEODES account config not found: {.path {path}}.",
      i = "Create a GEODES account ({.url https://geodes-portal.cnes.fr/}), an API key, and a {.file pygeodes-config.json}.",
      i = "Then set {.code options(nemeton.geodes_config = \"<path>\")} or pass {.arg geodes_config}."
    ))
  }
  normalizePath(path)
}


# Materialise a per-run pygeodes account config whose `download_dir`
# points at `download_dir` (the per-tile zip dir, inside the project
# cache `s2_root` — same caller-supplied convention as FORDEAD's
# `cache_dir`). The upstream `run_geodes_download.py` calls
# `geodes.download_item_archive(item)`, which downloads to the pygeodes
# Config's `download_dir` — NOT to the cfg's `zip_path` that
# `run_process_downloaded_images.py` later globs. Without this override
# the two steps disagree on the path and the unzip finds nothing.
#
# The config carries the GEODES api_key, so — unlike the downloaded data
# — it must NOT live in the project cache. We copy the user's JSON
# (api_key et al. intact), swap only `download_dir`, and write it to a
# private tempfile (mode 600). Never logged. The caller unlinks it once
# the tile is done. Returns the tempfile path.
.reconfort_account_with_download_dir <- function(account, download_dir) {
  conf <- jsonlite::read_json(account, simplifyVector = TRUE)
  conf$download_dir <- paste0(normalizePath(download_dir, mustWork = FALSE), "/")
  # `jsonlite::read_json()` turns JSON `null` into a zero-length list, which
  # `write_json()` then re-serialises as `{}` — and pygeodes' S3 archive
  # download feeds `aws_access_key_id` et al. straight to botocore, which
  # raises `TypeError: expected str instance, dict found` when they are `{}`
  # instead of `null`. (Item *search* ignores these fields, so only the
  # download breaks — silently, via the upstream bare `except`.) Restore the
  # null-valued keys to JSON `null` so botocore sees `None`.
  empty <- lengths(conf) == 0L
  if (any(empty)) conf[empty] <- NA
  out <- tempfile("pygeodes-config-", fileext = ".json")
  jsonlite::write_json(conf, out, auto_unbox = TRUE, na = "null", pretty = TRUE)
  Sys.chmod(out, mode = "0600")
  out
}


# Free bytes available on the filesystem holding `path` (POSIX `df -Pk`,
# Available column). Returns `NA_real_` when it cannot be determined (no
# `df`, parse failure) so callers treat the disk guard as best-effort.
.reconfort_free_bytes <- function(path) {
  # Walk up to the nearest existing ancestor (the leaf may not exist yet).
  while (nzchar(path) && !file.exists(path)) {
    parent <- dirname(path)
    if (identical(parent, path)) break
    path <- parent
  }
  out <- tryCatch(
    system2("df", c("-Pk", shQuote(path)), stdout = TRUE, stderr = FALSE),
    error = function(e) character(0), warning = function(w) character(0))
  if (length(out) < 2L) return(NA_real_)
  fields <- strsplit(trimws(out[length(out)]), "\\s+")[[1]]
  avail_k <- suppressWarnings(as.numeric(fields[4]))  # df -P: col 4 = Available (1K)
  if (is.na(avail_k)) return(NA_real_)
  avail_k * 1024
}


# `PYTHONWARNINGS` filter silencing a flood of benign warnings from the
# downloader's deps that would otherwise drown real messages: pygeodes'
# per-item "file with same content already exists, skipping download"
# `UserWarning` (one per cached scene — up to 140/tile).
# urllib3's `InsecureRequestWarning` is deliberately NOT silenced any more:
# the GEODES scripts force TLS verification (utils/tls.py), so that warning
# can only show up if verification fell back to off — it must stay visible.
# Python errors, tracebacks and the scripts' own stdout are untouched.
.RECONFORT_PYWARN <- "ignore::UserWarning"


# Memory ceiling for the IOTA2 subprocess, as a systemd size string.
#
# IOTA2 classification is the heaviest step of the chain and it runs as a
# subprocess of this R session. Uncapped, a run that overshoots does not fail
# on its own: `systemd-oomd` kills the whole application scope by memory
# pressure — on 2026-07-13 it took down RStudio (22 processes), the Shiny app
# and the terminals with it. Capping the subprocess turns a session-wide
# catastrophe into an ordinary non-zero exit that the pipeline reports.
#
# The ceiling itself is NOT decided here: `.memory_ceiling()` (memory-ceiling.R)
# holds the single policy shared with `run_memory_capped()`, so the three heavy
# jobs of one session cannot run under three different ceilings. This alias is
# kept because the name reads well at its call sites.
.reconfort_memory_max <- function() .memory_ceiling()

# Probe (once) for a usable `systemd-run --user --scope`. Absent on non-Linux,
# in containers without a user bus, in CI — the cap is then simply skipped.
.reconfort_cache <- new.env(parent = emptyenv())
.reconfort_systemd_run <- function() {
  if (!is.null(.reconfort_cache$systemd_run)) {
    return(if (isFALSE(.reconfort_cache$systemd_run)) NULL else .reconfort_cache$systemd_run)
  }
  bin <- if (identical(.Platform$OS.type, "unix")) unname(Sys.which("systemd-run")) else ""
  ok <- nzchar(bin) && identical(as.integer(tryCatch(
    suppressWarnings(system2(bin, c("--user", "--scope", "--quiet", "true"),
                             stdout = FALSE, stderr = FALSE)),
    error = function(e) 1L)), 0L)
  .reconfort_cache$systemd_run <- if (ok) bin else FALSE
  if (ok) bin else NULL
}

# Wrap a command in a memory-capped transient scope when we can. Returns
# `list(command, args)` — unchanged when no cap applies — plus `unit` when the
# scope was named. Split out so the decision is testable without spawning
# anything.
#
# `unit`: name the transient scope so the caller can ask systemd what became of
# it (`.capped_scope_result()`). Naming it means giving up `--collect`, and that
# trade is the whole point — MEASURED 2026-08-23: with `--collect`, a scope that
# died of OOM answers `Result=success`, because the unit is gone by the time
# anyone asks. A destroyed unit does not say "I don't know", it says the
# opposite of the truth. The caller therefore takes over the cleanup
# `--collect` was doing, via `.capped_scope_reset()`.
.reconfort_cap_memory <- function(command, args, memory_max = .reconfort_memory_max(),
                                  systemd_run = .reconfort_systemd_run(),
                                  unit = NULL) {
  if (is.null(memory_max) || is.null(systemd_run)) {
    return(list(command = command, args = args))
  }
  named <- !is.null(unit) && nzchar(unit)
  list(
    command = systemd_run,
    unit    = if (named) unit else NULL,
    args = c("--user", "--scope", "--quiet",
             if (named) paste0("--unit=", unit) else "--collect",
             paste0("--property=MemoryMax=", memory_max),
             # MemoryMax alone does NOT kill an overshooting job on a machine
             # with swap (this one has 8 GB): the cgroup spills to swap and
             # crawls instead of dying. Worse, that thrashing is itself the
             # system-wide memory pressure systemd-oomd watches — so the cap
             # would end up *causing* the scope kill it exists to prevent.
             # Measured 2026-07-14: 2.4 GB written under a 64 MB ceiling never
             # settled in 60 s. With swap denied, it is SIGKILLed at once.
             "--property=MemorySwapMax=0",
             "--property=MemoryAccounting=yes",
             "--", command, args)
  )
}


# Limite de descripteurs de fichiers (RLIMIT_NOFILE) du processus R courant,
# lue dans /proc : `c(soft = , hard = )` en chaînes ("unlimited" possible), ou
# NULL hors Linux / si illisible.
.nofile_limits <- function(path = "/proc/self/limits") {
  lignes <- tryCatch(suppressWarnings(readLines(path, warn = FALSE)),
                     error = function(e) character())
  l <- grep("^Max open files", lignes, value = TRUE)
  if (length(l) != 1L) return(NULL)
  champs <- strsplit(trimws(sub("^Max open files", "", l)), "[[:space:]]+")[[1L]]
  if (length(champs) < 2L) return(NULL)
  c(soft = champs[[1L]], hard = champs[[2L]])
}

# Relève la limite douce de descripteurs de l'enfant au niveau de sa limite dure,
# en préfixant la commande par `prlimit --nofile=<dure>: --`.
#
# Incident 2026-11-29 (zone 76, T31TFN) : 269 dates S2 — 6 187 fichiers — et
# les 7 chunks de classification IOTA2 tombent sur `Too many open files
# [system:24]` : OTB ouvre les bandes de toutes les dates à la fois. L'app
# tournait avec la limite douce par défaut de systemd utilisateur (1024 ; dure
# 1 048 576), et un `systemd-run --scope` HÉRITE des limites de l'appelant —
# `--property=LimitNOFILE=` ne s'applique pas à un scope (propriété d'exécution
# d'un service). Monter la douce jusqu'à la dure ne demande aucun privilège.
#
# `prlimit` exécute la commande en place (execve), tout comme `systemd-run
# --scope` : le PID suivi par l'appelant reste celui du vrai travail. Sans
# `prlimit` (non-Linux), ou si la douce vaut déjà la dure : commande inchangée.
.raise_nofile <- function(cmd,
                          prlimit = if (identical(.Platform$OS.type, "unix"))
                            unname(Sys.which("prlimit")) else "",
                          limits = .nofile_limits()) {
  if (is.null(prlimit) || !nzchar(prlimit) || is.null(limits)) return(cmd)
  soft <- limits[["soft"]]
  hard <- limits[["hard"]]
  if (identical(soft, hard)) return(cmd)
  if (!identical(hard, "unlimited")) {
    s <- suppressWarnings(as.numeric(soft))
    h <- suppressWarnings(as.numeric(hard))
    if (is.na(s) || is.na(h) || s >= h) return(cmd)
  }
  cmd$args <- c(paste0("--nofile=", hard, ":"), "--", cmd$command, cmd$args)
  cmd$command <- prlimit
  cmd
}


# Variables d'environnement des sous-processus python RECONFORT.
# PYTHONDONTWRITEBYTECODE : les scripts tournent depuis le dossier installe du
# paquet (inst/python/reconfort) ; sans elle, python y ecrit ses __pycache__
# (dossier partage, parfois en lecture seule) (audit 1.0).
.reconfort_py_envvars <- function() {
  c(PYTHONWARNINGS = .RECONFORT_PYWARN, PYTHONDONTWRITEBYTECODE = "1")
}

# Chemin absolu, que le fichier existe ou non (normalizePath() rend tel quel
# un chemin relatif inexistant).
.reconfort_abs_path <- function(path) {
  file.path(normalizePath(dirname(path), mustWork = FALSE), basename(path))
}


# Run a vendored RECONFORT python script in the conda env, from the
# glue dir so its `from utils.utils import ...` resolves. Returns the
# exit status (0 = success). Separated out so tests can mock it.
#
# The scope is NAMED, exactly as `run_memory_capped()` names its own, and for
# the same reason: an exit status does not say whether the ceiling bit. This
# sibling was left out of that fix (2026-08-23) and it cost a 20-hour run its
# diagnosis — incident Couchey, 2026-09-03. IOTA2's own logs ended without an
# error, `conda run` returned 1 (a dask worker died, not the interpreter), and
# the R message said "exit 1". systemd, asked afterwards from the journal, had
# the answer all along:
#
#   run-r459be71b….scope: A process of this unit has been killed by the OOM killer
#   run-r459be71b….scope: Failed with result 'oom-kill'
#   run-r459be71b….scope: Consumed 32min 52s CPU time, 11.5G memory peak
#
# So the verdict rides along on the returned status, as the `systemd_result`
# attribute. `as.integer(st)` drops it, which is how every existing caller
# comparing to `0L` keeps working unchanged.
.reconfort_run_py <- function(conda_bin, env, script, cfg, workdir, quiet = FALSE) {
  unit <- .capped_scope_unit(paste0("py-", basename(script)))
  # Le sous-processus tourne sous with_dir(workdir) : un cfg relatif au
  # repertoire courant de R y designerait un autre fichier (audit 1.0).
  cfg <- .reconfort_abs_path(cfg)
  # --no-capture-output : la sortie de python est relayée au fil de l'eau.
  # Sans lui, `conda run` la retient jusqu'à la fin du processus et la perd
  # si le scope est tué (OOM) : plus aucun journal du run.
  cmd <- .reconfort_cap_memory(
    conda_bin,
    c("run", "--no-capture-output", "-n", env, "python", basename(script),
      "-config_file", shQuote(cfg)),
    unit = unit
  )
  cmd <- .raise_nofile(cmd)
  st <- withr::with_envvar(
    .reconfort_py_envvars(),
    withr::with_dir(workdir, {
      suppressWarnings(system2(
        cmd$command, args = cmd$args,
        stdout = if (quiet) FALSE else "", stderr = if (quiet) FALSE else ""
      ))
    })
  )
  if (!is.null(cmd$unit) && !identical(as.integer(st), 0L)) {
    attr(st, "systemd_result") <- .capped_scope_result(cmd$unit)
    .capped_scope_reset(cmd$unit)
  }
  st
}


# systemd's verdict on the scope of a python run, as carried by
# `.reconfort_run_py()`. NA when the question could not be asked (no cgroup, no
# systemctl) or when the status was mocked in a test.
.reconfort_py_verdict <- function(st) {
  v <- attr(st, "systemd_result", exact = TRUE)
  if (is.null(v) || !length(v)) NA_character_ else as.character(v)[1L]
}


# List the GEODES S2 items for a tile + date range (one search) via the
# nemeton-authored `list_s2_items.py`, returning the parsed manifest as a
# data.frame (idx, item_id, datetime, filesize, json). The script writes one
# STAC JSON per item under `manifest_dir` so the archives can be fetched one
# at a time (no re-search). Separated out so tests can mock it.
.reconfort_list_s2_items <- function(conda_bin, env, glue, cfg, manifest_dir,
                                     quiet = FALSE) {
  st <- .reconfort_run_py(conda_bin, env,
                          file.path(glue, "list_s2_items.py"),
                          cfg, glue, quiet = quiet)
  if (!identical(as.integer(st), 0L)) {
    cli::cli_abort("S2 item listing failed (exit {st}).")
  }
  mf <- file.path(manifest_dir, "manifest.json")
  if (!file.exists(mf)) cli::cli_abort("S2 item manifest not produced ({.path {mf}}).")
  jsonlite::read_json(mf, simplifyVector = TRUE)
}


# Download ONE S2 archive (reconstructed from its STAC JSON) to `outfile`,
# via the nemeton-authored `download_s2_item.py`. Same `PYTHONWARNINGS`
# filter as the bulk runner. Returns the exit status. Mockable in tests.
# Deux filets contre un téléchargement figé (Couchey, 2026-10-19 : connexion
# GEODES ESTABLISHED muette pendant des heures, verrou du dossier gardé) :
#  - côté python, `-socket_timeout` : une lecture sans données pendant
#    `socket_timeout` s lève, le script sort en erreur ;
#  - côté R, `timeout` s par archive (option `nemeton.reconfort_download_timeout`,
#    défaut 1800) : au-delà, TOUTE l'arborescence est tuée (sh -> conda -> python,
#    processx `cleanup_tree`), sinon le python orphelin garderait la connexion.
#    Le statut 124 (convention de timeout(1)) signale ce cas à l'appelant.
# Sans processx (Suggests), repli sur system2(timeout =), qui ne tue que le
# processus lancé : le filet python reste alors le seul sûr.
.RECONFORT_DOWNLOAD_TIMEOUT_S <- 1800
.RECONFORT_SOCKET_TIMEOUT_S   <- 120

.reconfort_download_s2_item <- function(conda_bin, env, glue, account, item_json,
                                        outfile, quiet = FALSE,
                                        timeout = getOption(
                                          "nemeton.reconfort_download_timeout",
                                          .RECONFORT_DOWNLOAD_TIMEOUT_S)) {
  # Chemins absolus : le script tourne depuis `glue` (cf. .reconfort_run_py()).
  account   <- .reconfort_abs_path(account)
  item_json <- .reconfort_abs_path(item_json)
  outfile   <- .reconfort_abs_path(outfile)
  # --no-capture-output : sortie relayée au fil de l'eau (cf.
  # .reconfort_run_py()).
  args <- c("run", "--no-capture-output", "-n", env, "python",
            "download_s2_item.py",
            "-account", account, "-item_json", item_json, "-outfile", outfile,
            "-socket_timeout", format(.RECONFORT_SOCKET_TIMEOUT_S))
  if (requireNamespace("processx", quietly = TRUE)) {
    # process$new + wait, pas processx::run() : run() lit les tubes de sortie
    # jusqu'à EOF, qu'un petit-fils vivant tient ouverts (blocage vérifié). Ici
    # la sortie est héritée ("") ou jetée (NULL), et kill_tree() tue tous les
    # descendants, marqués par processx dès le lancement.
    p <- tryCatch(
      processx::process$new(conda_bin, args, wd = glue,
                            env = c("current", .reconfort_py_envvars()),
                            stdout = if (quiet) NULL else "",
                            stderr = if (quiet) NULL else "",
                            cleanup_tree = TRUE),
      error = function(e) {
        if (!quiet) cli::cli_alert_warning(conditionMessage(e))
        NULL
      })
    if (is.null(p)) return(1L)
    p$wait(timeout = as.numeric(timeout) * 1000)
    if (p$is_alive()) {
      p$kill_tree()
      return(124L)
    }
    st <- p$get_exit_status()
    return(if (is.null(st) || is.na(st)) 1L else as.integer(st))
  }
  withr::with_envvar(
    .reconfort_py_envvars(),
    withr::with_dir(glue, {
      st <- suppressWarnings(system2(
        conda_bin, args = shQuote(args),
        stdout = if (quiet) FALSE else "", stderr = if (quiet) FALSE else "",
        timeout = timeout
      ))
      as.integer(st)
    })
  )
}


# Clé courte (hexadécimale) de la fenêtre AOI et du CRS cible, portée par le
# marqueur d'idempotence `<item>.<clé>.done`.
.reconfort_window_key <- function(win, target_crs) {
  substr(rlang::hash(list(
    unname(round(as.numeric(win[c("xmin", "ymin", "xmax", "ymax")]), 6)),
    as.character(target_crs))), 1L, 12L)
}


#' Acquire Sentinel-2 scenes for an AOI into the IOTA² layout
#'
# Stream one tile's S2 ingestion: one GEODES search -> per item
# download -> R unzip -> AOI crop -> delete (archive + full scene). Peak
# disk ~ a single archive. Idempotent: a per-item marker under
# <s2_root>/ingested/<tile>/ lets a re-run skip already-cropped scenes.
# Returns out_dir, the per-tile AOI-cropped extraction dir.
.reconfort_ingest_tile_streaming <- function(tile, bare, aoi, date_from, date_to,
                                             s2_root, zip_dir, out_dir, account,
                                             s2_collection, target_crs, buffer_m,
                                             conda_bin, env, glue, quiet = FALSE,
                                             progress_callback = NULL,
                                             scenes_cache = NULL) {
  emit <- function(payload) {
    if (is.null(progress_callback)) return(invisible(NULL))
    tryCatch(progress_callback(payload), error = function(e) invisible(NULL))
  }
  win          <- .reconfort_aoi_window(aoi, target_crs, buffer_m)
  # Le marqueur d'idempotence porte la fenêtre et le CRS cible : une scène
  # recadrée pour une autre fenêtre (autre AOI, autre tampon) ne compte pas
  # et est recadrée de nouveau.
  win_key      <- .reconfort_window_key(win, target_crs)
  # Cache durable des scenes decoupees (mission 110) ; NULL = pas de cache.
  cle_cache <- if (!is.null(scenes_cache))
    .reconfort_scenes_cle(aoi, win, target_crs)
  manifest_dir <- file.path(s2_root, "manifest", tile)
  marker_dir   <- file.path(s2_root, "ingested", tile)
  scratch_root <- file.path(s2_root, "scratch", tile)
  dir.create(manifest_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(marker_dir, recursive = TRUE, showWarnings = FALSE)

  # Sanitised per-run account (api_key tempfile, botocore null-fix). The
  # download_dir is irrelevant here — each download passes an explicit
  # `-outfile` — but the sanitiser still applies the null-fix.
  account_run <- .reconfort_account_with_download_dir(account, zip_dir)
  on.exit(unlink(account_run, force = TRUE), add = TRUE)

  cfg <- tempfile(fileext = ".cfg")
  .reconfort_write_cfg(cfg, list(
    tile                       = c(bare, tile),
    path_to_cfg_geodes_account = account_run,
    s2_collection              = s2_collection,
    start                      = date_from,
    end                        = date_to,
    manifest_dir               = manifest_dir
  ))

  if (!quiet) cli::cli_alert_info(
    "RECONFORT: listing S2 items for tile {.val {tile}} ...")
  manifest <- .reconfort_list_s2_items(conda_bin, env, glue, cfg, manifest_dir, quiet)
  n_items  <- if (is.data.frame(manifest)) nrow(manifest) else length(manifest)
  if (n_items == 0L) {
    cli::cli_abort(c(
      "No Sentinel-2 item found for tile {.val {tile}} ({date_from}..{date_to}).",
      i = "Check the GEODES collection id and the date range."
    ))
  }
  if (!quiet) cli::cli_alert_info(
    "RECONFORT: tile {.val {tile}} \u2014 {n_items} S2 scene{?s} to ingest.")
  emit(list(current = "reconfort:ingest_listed", tile = tile,
            total = as.integer(n_items)))

  item_dates <- if (!is.null(manifest$datetime)) {
    substr(as.character(manifest$datetime), 1L, 10L)
  } else rep(NA_character_, n_items)

  n_done <- 0L; n_skip <- 0L; n_fail <- 0L
  for (i in seq_len(n_items)) {
    item_id   <- as.character(manifest$item_id[i])
    item_json <- as.character(manifest$json[i])
    item_date <- item_dates[i]
    safe      <- gsub("[^A-Za-z0-9._-]", "_", item_id)
    marker    <- file.path(marker_dir, paste0(safe, ".", win_key, ".done"))
    if (file.exists(marker)) {                                   # idempotence
      n_skip <- n_skip + 1L
      emit(list(current = "reconfort:ingest_item", tile = tile, step = "cached",
                completed = as.integer(i), total = as.integer(n_items),
                item_date = item_date))
      next
    }
    entree <- if (!is.null(cle_cache))
      .reconfort_scenes_entree(scenes_cache, tile, cle_cache, safe)
    if (!is.null(entree) && dir.exists(entree)) {
      if (.reconfort_scenes_valide(entree) &&
          .reconfort_scenes_restituer(entree, out_dir)) {
        file.create(marker)
        n_skip <- n_skip + 1L
        emit(list(current = "reconfort:ingest_item", tile = tile, step = "cached",
                  completed = as.integer(i), total = as.integer(n_items),
                  item_date = item_date))
        next
      }
      unlink(entree, recursive = TRUE, force = TRUE)
    }

    tmp_zip <- file.path(zip_dir, paste0(safe, ".zip"))
    scratch <- file.path(scratch_root, safe)
    unlink(tmp_zip, force = TRUE)
    unlink(scratch, recursive = TRUE, force = TRUE)
    dir.create(scratch, recursive = TRUE, showWarnings = FALSE)

    if (!quiet) cli::cli_alert_info(
      "RECONFORT: {tile} {i}/{n_items} downloading{if (!is.na(item_date)) paste0(' ', item_date) else ''} ...")
    emit(list(current = "reconfort:ingest_item", tile = tile, step = "download",
              completed = as.integer(i), total = as.integer(n_items),
              item_date = item_date))

    dl <- .reconfort_download_s2_item(conda_bin, env, glue, account_run,
                                      item_json, tmp_zip, quiet)
    # Délai dépassé : les coupures GEODES sont souvent passagères, une
    # seconde tentative avant de sauter l'archive.
    if (identical(as.integer(dl), 124L)) {
      if (!quiet) cli::cli_alert_warning(
        "RECONFORT: download of item {.val {item_id}} timed out; retrying once ...")
      unlink(tmp_zip, force = TRUE)
      dl <- .reconfort_download_s2_item(conda_bin, env, glue, account_run,
                                        item_json, tmp_zip, quiet)
    }
    # A dropped connection / bad item must not kill the tile: log + skip.
    if (!identical(as.integer(dl), 0L) || !file.exists(tmp_zip) ||
        file.size(tmp_zip) == 0) {
      if (!quiet) cli::cli_alert_warning(
        "RECONFORT: download failed for item {.val {item_id}}; skipping.")
      n_fail <- n_fail + 1L
      emit(list(current = "reconfort:ingest_item", tile = tile, step = "failed",
                completed = as.integer(i), total = as.integer(n_items),
                item_date = item_date))
      unlink(tmp_zip, force = TRUE); unlink(scratch, recursive = TRUE, force = TRUE)
      next
    }

    if (!quiet) cli::cli_alert_info(
      "RECONFORT: {tile} {i}/{n_items} extracting + cropping to AOI ...")
    emit(list(current = "reconfort:ingest_item", tile = tile, step = "crop",
              completed = as.integer(i), total = as.integer(n_items),
              item_date = item_date))
    # Extraction contrôlée (pas de chemin absolu ni de `..`) ; une archive
    # refusée retombe dans la branche « archive vide/corrompue » ci-dessous.
    tryCatch(suppressWarnings(.unzip_safe(tmp_zip, exdir = scratch)),
             error = function(e) {
               if (!quiet) cli::cli_alert_warning(conditionMessage(e))
               unlink(scratch, recursive = TRUE, force = TRUE)
             })
    sub_scenes <- list.dirs(scratch, recursive = FALSE)
    if (length(sub_scenes) == 0L) {
      if (!quiet) cli::cli_alert_warning(
        "RECONFORT: empty/corrupt archive for item {.val {item_id}}; skipping.")
      n_fail <- n_fail + 1L
      emit(list(current = "reconfort:ingest_item", tile = tile, step = "failed",
                completed = as.integer(i), total = as.integer(n_items),
                item_date = item_date))
      unlink(tmp_zip, force = TRUE); unlink(scratch, recursive = TRUE, force = TRUE)
      next
    }
    # Recadrage dans un dossier de préparation (sous scratch/, hors de
    # extracted/), puis renommage des scènes complètes : une scène à moitié
    # recadrée n'apparaît jamais dans extracted/ où IOTA² la lirait.
    staging <- file.path(scratch_root, paste0(safe, ".crop"))
    unlink(staging, recursive = TRUE, force = TRUE)
    for (sc in sub_scenes) {
      .reconfort_crop_scene_to_aoi(sc, file.path(staging, basename(sc)),
                                   win, target_crs)
    }
    if (!is.null(entree)) {
      .reconfort_scenes_ranger(entree, file.path(staging, basename(sub_scenes)))
    }
    for (sc in sub_scenes) {
      .atomic_promote(file.path(staging, basename(sc)),
                      file.path(out_dir, basename(sc)))
    }
    unlink(tmp_zip, force = TRUE); unlink(scratch, recursive = TRUE, force = TRUE)
    unlink(staging, recursive = TRUE, force = TRUE)
    # Un seul marqueur valide par scène : ceux d'une autre fenêtre (et le
    # marqueur historique sans clé) sont retirés.
    unlink(list.files(marker_dir, full.names = TRUE,
                      pattern = paste0("^", gsub(".", "\\.", safe, fixed = TRUE),
                                       "(\\.[0-9a-f]+)?\\.done$")),
           force = TRUE)
    file.create(marker)
    n_done <- n_done + 1L
    if (!quiet) cli::cli_alert_info("RECONFORT: {tile} {i}/{n_items} cropped to AOI.")
    emit(list(current = "reconfort:ingest_item", tile = tile, step = "done",
              completed = as.integer(i), total = as.integer(n_items),
              item_date = item_date))
  }
  unlink(scratch_root, recursive = TRUE, force = TRUE)

  scenes <- list.dirs(out_dir, recursive = FALSE)
  if (length(scenes) == 0L) {
    cli::cli_abort(c(
      "RECONFORT: no scene cropped for tile {.val {tile}}.",
      i = "{n_fail} item{?s} failed to download/extract; check connectivity to {.url https://geodes-portal.cnes.fr/} and re-run."
    ))
  }
  if (!quiet) cli::cli_alert_success(
    "RECONFORT: tile {.val {tile}} \u2014 {length(scenes)} scene{?s} cropped to AOI ({n_skip} cached, {n_fail} failed).")
  out_dir
}


#' Acquire Sentinel-2 scenes for an AOI into the IOTA² layout
#'
#' IOTA²-native ingestion. Two modes:
#'
#' * **AOI streaming** (when `aoi` is supplied — the production path):
#'   one GEODES search per tile, then each archive is downloaded,
#'   extracted, **clipped + reprojected to the AOI window** and deleted
#'   one at a time. Peak disk stays near a single archive (~a few GB)
#'   instead of *whole-tile archives + whole-tile extracted* (~460 GB for
#'   one tile over two years). The output `<s2_root>/extracted/<tile>/` is
#'   already AOI-cropped in `target_crs`, so the separate post-extraction
#'   crop is no longer needed.
#' * **Full tile** (when `aoi` is `NULL`): downloads the MUSCATE L2A
#'   archives for each `tiles` entry and unzips the whole tile into
#'   `<s2_root>/extracted/<tile>/` (the v0.94.x behaviour).
#'
#' Requires the conda environment (L2b.1) and a GEODES account; heavy and
#' opt-in (not run in CI).
#'
#' @param aoi An `sf`/`sfc` AOI. When supplied, scenes are streamed and
#'   clipped to the AOI window (production path); also used to resolve
#'   `tiles` when those are `NULL`. When `NULL`, the full tile is ingested.
#' @param tiles Explicit MGRS tile code(s) (e.g. `"T31UDP"`); resolved
#'   from `aoi` when `NULL`.
#' @param date_from,date_to Date range (`"YYYY-MM-DD"`). RECONFORT needs
#'   two full years.
#' @param s2_root Root directory for the S2 data (zip + extracted).
#' @param geodes_config Path to `pygeodes-config.json` (see
#'   [.reconfort_geodes_config]). Default resolves the option / user dir.
#' @param s2_collection GEODES collection id. Default
#'   `"THEIA_REFLECTANCE_SENTINEL2_L2A"` — the THEIA/MUSCATE Sentinel-2
#'   surface-reflectance L2A products. (The bare `MUSCATE_*` name from the
#'   upstream RECONFORT example is not a valid GEODES id and 400s.)
#' @param target_crs Integer EPSG of the AOI-streaming output projection
#'   (default 2154). Ignored in full-tile mode.
#' @param buffer_m Numeric buffer (m) around the AOI bbox for the clip
#'   window (default 3000). Ignored in full-tile mode.
#' @param keep_zips Full-tile mode only: keep the downloaded `.zip`
#'   archives after extraction. Default `FALSE` (each archive is deleted as
#'   soon as it is extracted, capping peak disk). In AOI-streaming mode the
#'   archives are always streamed and removed.
#' @param quiet Suppress progress + subprocess output. Default `FALSE`.
#' @param acquisition `"archive"` (default here, historical behaviour) downloads
#'   each full MUSCATE archive from GEODES; `"fenetre"` reads only the AOI window
#'   of each band and mask from the THEIA STAC catalogue (needs `aoi`, and the
#'   `TLD_ACCESS_KEY` / `TLD_SECRET_KEY` credentials; no conda, no GEODES) and
#'   writes the same files. The pipeline [run_reconfort_dieback()] defaults to
#'   `"fenetre"`.
#' @param progress_callback Optional function called with a named list at
#'   each step of the AOI-streaming ingest, so a caller (e.g. the Shiny
#'   app) can surface per-scene progress. Events: `reconfort:ingest_listed`
#'   (`tile`, `total`) once the manifest is known, then
#'   `reconfort:ingest_item` per scene (`tile`, `completed`, `total`,
#'   `step` one of `"download"`/`"crop"`/`"done"`/`"cached"`/`"failed"`,
#'   `item_date`). Ignored in full-tile mode.
#'
#' @return Invisibly, a list: `tiles`, `s2_root`, and `extracted` (the
#'   per-tile extraction directories), for the L2b.3 map-production step.
#' @keywords internal
#' @noRd
reconfort_ingest_s2 <- function(aoi = NULL, tiles = NULL,
                                date_from, date_to,
                                s2_root,
                                geodes_config = NULL,
                                s2_collection = "THEIA_REFLECTANCE_SENTINEL2_L2A",
                                target_crs = 2154,
                                buffer_m = .RECONFORT_AOI_BUFFER_M,
                                keep_zips = FALSE,
                                quiet = FALSE,
                                progress_callback = NULL,
                                acquisition = c("archive", "fenetre"),
                                scenes_cache = NULL) {
  acquisition <- match.arg(acquisition)
  if (is.null(tiles)) {
    if (is.null(aoi)) cli::cli_abort("Provide either {.arg aoi} or {.arg tiles}.")
    tiles <- reconfort_aoi_tiles(aoi, prefix = TRUE)
    if (length(tiles) == 0L) cli::cli_abort("No Sentinel-2 tile resolved for the AOI.")
  }

  if (identical(acquisition, "fenetre")) {
    if (is.null(aoi)) {
      cli::cli_abort(c(
        "{.code acquisition = \"fenetre\"} needs an {.arg aoi}.",
        i = "A full tile has no window to read; use {.code acquisition = \"archive\"}."))
    }
    .reconfort_fenetre_verifier_acces()
    extracted <- character(0)
    for (tile in tiles) {
      out_dir <- file.path(s2_root, "extracted", tile)
      dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
      extracted <- c(extracted, .reconfort_ingest_tile_fenetre(
        tile = tile, bare = sub("^T", "", tile), aoi = aoi,
        date_from = date_from, date_to = date_to, s2_root = s2_root,
        out_dir = out_dir, target_crs = target_crs, buffer_m = buffer_m,
        quiet = quiet, progress_callback = progress_callback,
        scenes_cache = scenes_cache))
    }
    if (!quiet) cli::cli_alert_success(
      "RECONFORT: S2 ready for {length(tiles)} tile{?s} (windowed).")
    return(invisible(list(tiles = tiles, s2_root = s2_root,
                          extracted = extracted, acquisition = acquisition)))
  }

  env       <- .ensure_reconfort_python(require_pygeodes = TRUE, quiet = quiet)
  conda_bin <- .reconfort_conda_binary()
  account   <- .reconfort_geodes_config(geodes_config)
  glue      <- .reconfort_glue_dir()

  extracted <- character(0)
  for (tile in tiles) {
    bare    <- sub("^T", "", tile)
    zip_dir <- file.path(s2_root, "zip", tile)
    out_dir <- file.path(s2_root, "extracted", tile)
    dir.create(zip_dir, recursive = TRUE, showWarnings = FALSE)
    dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

    if (!is.null(aoi)) {
      # AOI streaming: list once, then download+extract+crop+delete each
      # archive in turn so peak disk stays near a single archive.
      extracted <- c(extracted, .reconfort_ingest_tile_streaming(
        tile = tile, bare = bare, aoi = aoi, date_from = date_from,
        date_to = date_to, s2_root = s2_root, zip_dir = zip_dir,
        out_dir = out_dir, account = account, s2_collection = s2_collection,
        target_crs = target_crs, buffer_m = buffer_m,
        conda_bin = conda_bin, env = env, glue = glue, quiet = quiet,
        progress_callback = progress_callback, scenes_cache = scenes_cache))
      next
    }

    # Force pygeodes to download into zip_dir so the unzip step finds
    # the archives there (see .reconfort_account_with_download_dir).
    # Holds the api_key -> private tempfile, wiped at end of iteration.
    account_run <- .reconfort_account_with_download_dir(account, zip_dir)
    on.exit(unlink(account_run, force = TRUE), add = TRUE)

    cfg <- tempfile(fileext = ".cfg")
    .reconfort_write_cfg(cfg, list(
      tile                       = c(bare, tile),  # query both forms
      path_to_cfg_geodes_account = account_run,
      s2_collection              = s2_collection,
      start                      = date_from,
      end                        = date_to,
      zip_path                   = zip_dir,
      out_dir                    = out_dir,
      # Drives extract-then-delete in run_process_downloaded_images.py.
      delete_zip_after_extract   = !keep_zips
    ))

    if (!quiet) cli::cli_alert_info("RECONFORT: downloading S2 for tile {.val {tile}} ...")
    st1 <- .reconfort_run_py(conda_bin, env,
                             file.path(glue, "run_geodes_download.py"),
                             cfg, glue, quiet = quiet)
    if (!identical(as.integer(st1), 0L)) {
      cli::cli_abort("S2 download failed for tile {.val {tile}} (exit {st1}).")
    }
    # The upstream downloader wraps each item in a bare `except` that
    # prints "Error downloading image" and still exits 0 — a dropped
    # connection on a multi-GB archive (ChunkedEncodingError) thus looks
    # like success. Verify an archive actually landed before trusting it.
    zips <- list.files(zip_dir, pattern = "(?i)SENTINEL.*\\.zip$", full.names = TRUE)
    if (length(zips) == 0L) {
      cli::cli_abort(c(
        "S2 download produced no archive for tile {.val {tile}}.",
        i = "The upstream downloader swallows network errors; a single THEIA L2A archive is ~2 GB and the GEODES connection may have dropped.",
        i = "Check connectivity to {.url https://geodes-portal.cnes.fr/} and re-run; partial files in {.path {zip_dir}} can be deleted first."
      ))
    }

    # Pre-flight disk guard. Extraction is the big consumer (a full tile
    # over two years is ~250 GB) and `zipfile.extractall` dies with an
    # opaque exit 1 (OSError [Errno 28]) when the disk fills mid-way.
    # Estimate the extracted footprint from the archives (~1.3x, SRE files
    # are dropped) and require the headroom *before* extracting. With
    # extract-then-delete on (default), each archive is freed as it is
    # extracted, so the net additional space is only the excess of
    # extracted over zips plus a couple of in-flight archives.
    zip_bytes <- sum(file.size(zips))
    max_zip   <- max(file.size(zips))
    extracted_est <- 1.3 * zip_bytes
    need <- if (keep_zips) extracted_est else max(extracted_est - zip_bytes, 3 * max_zip)
    free <- .reconfort_free_bytes(out_dir)
    if (!is.na(free) && free < need) {
      gb <- function(b) sprintf("%.1f GB", b / 1e9)
      cli::cli_abort(c(
        "Not enough free disk space to extract S2 archives for tile {.val {tile}}.",
        i = "Need ~{gb(need)} free in {.path {out_dir}}, but only {gb(free)} available ({length(zips)} archive{?s}, {gb(zip_bytes)} of zips).",
        i = if (keep_zips) "Re-run with {.code keep_zips = FALSE} (the default) to free each archive as it is extracted, or free disk space."
            else "Free disk space (older project caches, the system temp dir) and re-run; already-extracted scenes are kept."
      ))
    }

    st2 <- .reconfort_run_py(conda_bin, env,
                             file.path(glue, "run_process_downloaded_images.py"),
                             cfg, glue, quiet = quiet)
    if (!identical(as.integer(st2), 0L)) {
      cli::cli_abort("S2 unzip failed for tile {.val {tile}} (exit {st2}).")
    }
    scenes <- list.dirs(out_dir, recursive = FALSE)
    if (length(scenes) == 0L) {
      cli::cli_abort(c(
        "S2 unzip produced no scene folder for tile {.val {tile}} in {.path {out_dir}}.",
        i = "The {length(zips)} archive{?s} in {.path {zip_dir}} may be truncated (incomplete download)."
      ))
    }
    if (!quiet) cli::cli_alert_success(
      "RECONFORT: tile {.val {tile}} \u2014 {length(zips)} archive{?s}, {length(scenes)} scene{?s}.")
    extracted <- c(extracted, out_dir)
  }

  if (!quiet) cli::cli_alert_success("RECONFORT: S2 ready for {length(tiles)} tile{?s}.")
  invisible(list(tiles = tiles, s2_root = s2_root, extracted = extracted))
}
