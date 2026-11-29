# ============================================================
# isolate.R — run a heavy pipeline in a memory-capped child R process
# ------------------------------------------------------------
# RECONFORT drives Python as a SUBPROCESS (`conda run python …`), so capping it
# is easy: `.reconfort_run_py()` wraps that subprocess in a transient cgroup.
#
# FORDEAD and the reGénération engines do not have that luxury. FORDEAD runs
# Python through reticulate's EMBEDDED interpreter (`fp$fit()`, `fp$predict()`);
# the engines are plain R. Their memory *is* the R process's memory, so it lives
# in the caller's systemd scope — the app's, typically. When it overshoots,
# systemd-oomd does not kill the job: it kills the whole scope. On 2026-07-14
# that took down RStudio and the terminals with it, mid-FORDEAD — exactly as it
# had on 2026-07-13, before RECONFORT was isolated.
#
# There is nothing to cap in-process. The work has to move into a CHILD R
# process, and the cap goes on that. This is what `run_memory_capped()` does.
#
# Note the sibling: `run_reticulate_isolated()` (reticulate_isolated.R) also
# spawns a child, but for a different reason — pinning a Python interpreter, so
# several environments can coexist in one session. It caps nothing. The two are
# complementary, not alternatives.
# ============================================================


# Mirror of the app's progress writer, so an isolated child leaves behind
# exactly the files the reader already polls: `<path>.json` holds the LAST event
# (atomic .tmp + rename), `<path>.ndjson` appends one line per event. Losing a
# progress tick must never abort the job, hence the blanket tryCatch.
.progress_file_writer <- function(progress_path) {
  if (is.null(progress_path) || !nzchar(progress_path)) return(NULL)
  if (!requireNamespace("jsonlite", quietly = TRUE)) return(NULL)
  ndjson_path <- .progress_ndjson_path(progress_path)
  function(event) {
    tryCatch(
      suppressWarnings({
        line <- jsonlite::toJSON(event, auto_unbox = TRUE, null = "null",
                                 na = "null", POSIXt = "ISO8601")
        tmp <- paste0(progress_path, ".tmp")
        writeLines(line, con = tmp, useBytes = TRUE)
        ok <- file.rename(tmp, progress_path)
        if (!isTRUE(ok)) {
          file.copy(tmp, progress_path, overwrite = TRUE)
          unlink(tmp)
        }
        cat(line, "\n", sep = "", file = ndjson_path, append = TRUE)
      }),
      error = function(e) invisible(NULL)
    )
  }
}

.progress_ndjson_path <- function(progress_path) {
  if (grepl("\\.json$", progress_path)) {
    sub("\\.json$", ".ndjson", progress_path)
  } else {
    paste0(progress_path, ".ndjson")
  }
}


# Replay the child's new NDJSON lines into the parent's callback. A callback
# cannot cross a process boundary, but its EFFECTS matter — the app's callback
# also fires the ntfy phase pushes. So the child writes events to disk and the
# parent tails the file: the caller keeps receiving events, unchanged.
# `from` is the number of lines already replayed; returns the new count.
.progress_replay <- function(path, from, callback) {
  if (is.null(callback) || !file.exists(path)) return(from)
  lines <- tryCatch(readLines(path, warn = FALSE), error = function(e) character())
  if (length(lines) <= from) return(from)
  for (line in lines[seq.int(from + 1L, length(lines))]) {
    if (!nzchar(line)) next
    ev <- tryCatch(jsonlite::fromJSON(line, simplifyVector = TRUE),
                   error = function(e) NULL)
    if (!is.null(ev)) tryCatch(callback(ev), error = function(e) invisible(NULL))
  }
  length(lines)
}


# Le script execute par l'enfant plafonne. Extrait pour etre testable :
# c'est du code ecrit sous forme de chaines, qu'aucun `R CMD check` ni
# aucune analyse statique ne relit (v0.193.1).
.capped_child_script <- function() {
  c(
    'a <- readRDS(commandArgs(trailingOnly = TRUE)[1L])',
    '.libPaths(a$libs)',
    'suppressMessages(loadNamespace(a$package))',
    '# `get(envir = asNamespace())` (not getExportedValue) so an INTERNAL',
    '# function of `package` is reachable too \u2014 the reG\u00e9n\u00e9ration engine worker',
    '# is not exported from nemetonshiny (spec 035, brief-nemetonshiny-regen-capped).',
    'f <- get(a$fun, envir = asNamespace(a$package))',
    '# Options pos\u00e9es avant l\'appel : le worker peut lire des options de session',
    '# (p.ex. nemeton.app_options via get_app_options()), qui ne franchissent pas',
    '# la frontiere de process.',
    'if (length(a$options)) do.call(base::options, a$options)',
    '# Only inject what `f` actually takes: passing `con` or `progress_callback`',
    '# to a function without them is an "unused argument" error mid-run.',
    'takes <- function(arg) arg %in% names(formals(f))',
    'extra <- list()',
    '# URL de base (mot de passe compris) transmise par l\'environnement, pas',
    '# par call.rds ; retiree aussitot pour que les sous-processus (conda,',
    '# IOTA2) n\'en heritent pas. `a$db_url` reste lu (appel d\'un ancien parent).',
    'db_url <- Sys.getenv("NEMETON_CAPPED_DB_URL", "")',
    'Sys.unsetenv("NEMETON_CAPPED_DB_URL")',
    'if (!nzchar(db_url) && !is.null(a$db_url) && !is.na(a$db_url)) db_url <- a$db_url',
    'if (takes("con") && nzchar(db_url)) {',
    '  con <- nemeton::db_connect(db_url)',
    '  extra$con <- con',
    '}',
    'if (takes("progress_callback")) {',
    '  cb <- nemeton:::.progress_file_writer(a$progress_path)',
    '  if (!is.null(cb)) extra$progress_callback <- cb',
    '}',
    '# Fermeture de la connexion de l\'enfant. Ce fut un `on.exit()`, qui',
    '# ne se tirait JAMAIS : au niveau top-level d\'un Rscript, un handler',
    '# on.exit n\'est pas execute (mesure du 2026-09-01). La ligne annoncait',
    '# un nettoyage qui n\'avait pas lieu. `finally` s\'execute, lui, y',
    '# compris quand le corps leve \u2014 et l\'erreur remonte au parent comme',
    '# avant, ce qui est tout l\'interet du process plafonne.',
    'res <- tryCatch(',
    '  do.call(f, c(extra, a$args)),',
    '  finally = if (exists("con", inherits = FALSE))',
    '    try(nemeton::db_disconnect(con), silent = TRUE))',
    'saveRDS(res, commandArgs(trailingOnly = TRUE)[2L])'
  )
}


#' Run a heavy pipeline in a memory-capped child process
#'
#' @description
#' Runs a function of `package` (an export **or** an internal, resolved via
#' [asNamespace()]) in a **child R process** placed in a transient,
#' memory-capped cgroup. A run that overshoots then dies **alone**,
#' with an ordinary error the caller can report — instead of having
#' `systemd-oomd` kill the entire application scope (the R session, the Shiny
#' app, the terminals) for being the biggest thing under memory pressure.
#'
#' Use it for the pipelines whose memory lives *inside* the R process and so
#' cannot be capped in place: [run_fordead_dieback()] (Python through
#' reticulate's embedded interpreter) and the reGénération engines (plain R).
#' The latter live in `nemetonshiny` — hence `package` and `options` (to reach an
#' internal worker and to seed session options such as `nemeton.app_options`
#' across the boundary). [run_reconfort_dieback()] does **not** need it — it
#' already caps the Python subprocess it spawns.
#'
#' @details
#' Two arguments cannot be serialised across a process boundary, and are
#' therefore rebuilt in the child rather than passed:
#'
#' * **`con`** — a `DBIConnection` is not serialisable. Pass `db_url` and the
#'   child opens (and closes) its own via [db_connect()].
#' * **`progress_callback`** — a closure is not serialisable either. Pass
#'   `progress_path`: the child writes each event to `<path>.json` (last event,
#'   written atomically) and appends it to `<path>.ndjson`, and the parent tails
#'   that file and replays every event into the `progress_callback` you gave
#'   here. Callers therefore keep receiving events as before — including any
#'   side effects of their callback, such as push notifications.
#'
#' Without `systemd-run` (non-Linux, container with no user bus, CI) the work
#' still runs in a child process — whose memory at least returns to the OS on
#' exit — but **uncapped**, with a warning. Without a cgroup, an overshoot is
#' once again the whole scope's problem.
#'
#' The child is always started **supervised** (`processx` `supervise = TRUE`):
#' should the calling process die without cleaning up (worker killed, app
#' restarted), the child is terminated with it instead of running on, orphaned,
#' for hours (four engines on one project, 2026-11-22).
#'
#' @param fun Name of the function to run, in `package` (character). May be
#'   internal (not exported).
#' @param args Named list of arguments. Must be serialisable: no connections,
#'   no closures, no `SpatRaster` — pass file paths.
#' @param package Package the child loads and resolves `fun` from. Default
#'   `"nemeton"`. Use e.g. `"nemetonshiny"` to cap an app-side worker.
#' @param db_url Database URL. When given, the child opens a connection and
#'   passes it to `fun` as `con` (only if `fun` takes a `con` argument). It reaches the
#'   child through an environment variable (removed by the child as soon as it
#'   is read), never through the call file on disk.
#' @param options Named list of session options set in the child (via
#'   [options()]) before calling `fun`. Use for options the worker reads but that
#'   do not cross the process boundary, e.g. `list(nemeton.app_options = ...)`.
#' @param progress_path Path of the progress `.json` file. When given, the child
#'   passes `fun` a callback writing there.
#' @param progress_callback Parent-side callback, fed by replaying the child's
#'   events (requires `progress_path`).
#' @param memory_max Ceiling as a systemd size string (e.g. `"12G"`), or
#'   `FALSE` to disable it. Default (`NULL`): **40% of `MemTotal`**, unless
#'   `options(nemeton.memory_max)` or the `NEMETON_MEMORY_MAX` environment
#'   variable says otherwise — one policy, shared with the RECONFORT subprocess
#'   cap. The fraction is not a guess: on the reference workstation
#'   `systemd-oomd` was observed killing the session at 17.1 GB of 31.2 GB, then
#'   at 14.5 GB three months later — a trip point that MOVES with what else the
#'   desktop is doing. A ceiling that can only trip after the OOM killer has
#'   acted is not a ceiling, so the fraction sits under both figures and above
#'   the heaviest run measured here (11.3 GB). See `R/memory-ceiling.R` for the
#'   full argument and the escape hatches.
#' @param poll_ms How often to poll the child for progress, in milliseconds.
#' @param quiet Suppress the child's console output.
#' @param log_path Path of a file capturing the child's stdout **and** stderr
#'   (merged). Default (`NULL`): the child's output follows the parent's, which
#'   is right on a console and **wrong under a `future` worker** — `parallelly`
#'   starts those with `OUT=/dev/null`, so the child's traceback goes to the bit
#'   bucket and a 20-hour failure leaves no message at all (incident Couchey,
#'   2026-09-03). Give a path and the output is kept whatever becomes of the
#'   child; the failure message then cites the file and quotes its last lines.
#'   Takes precedence over `quiet`.
#' @param marker_path Path of a JSON *run marker*. When given, it is written
#'   (atomically) as soon as the child starts — `unit` (the systemd scope, or
#'   `NA`), `pid`, `parent_pid`, `fun`, `package`, `started` — and removed when
#'   this call returns. Another process can then ask whether that run is still
#'   alive ([capped_run_alive()]) or stop it ([stop_memory_capped()]), e.g. an
#'   app that must not start a second engine on a project whose first one still
#'   runs. Default (`NULL`): no marker.
#'
#' @return Whatever `fun` returned.
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @examples
#' \dontrun{
#' res <- run_memory_capped(
#'   "run_fordead_dieback",
#'   args       = list(zone_id = 9L, cache_dir = "~/cache"),
#'   db_url     = Sys.getenv("NEMETON_DB_URL"),
#'   memory_max = "12G"
#' )
#' }
#'
#' @seealso [run_fordead_dieback()], `run_reticulate_isolated()` (which pins a
#'   Python env rather than capping memory), `scratch_dir()`
#' @export
run_memory_capped <- function(fun, args = list(), package = "nemeton",
                              db_url = NULL, options = NULL,
                              progress_path = NULL, progress_callback = NULL,
                              memory_max = NULL, poll_ms = 500L,
                              quiet = FALSE, log_path = NULL,
                              marker_path = NULL) {
  if (!is.character(fun) || length(fun) != 1L || !nzchar(fun)) {
    cli::cli_abort("{.arg fun} must be the name of a function in {.arg package}.")
  }
  if (!is.character(package) || length(package) != 1L || !nzchar(package)) {
    cli::cli_abort("{.arg package} must be a single package name.")
  }
  if (!is.list(args) || (length(args) && is.null(names(args)))) {
    cli::cli_abort("{.arg args} must be a named list.")
  }
  if (!is.null(options) && (!is.list(options) || is.null(names(options)))) {
    cli::cli_abort("{.arg options} must be a named list or NULL.")
  }
  if (!is.null(log_path) &&
      (!is.character(log_path) || length(log_path) != 1L || !nzchar(log_path))) {
    cli::cli_abort("{.arg log_path} must be a single non-empty path, or NULL.")
  }
  if (!is.null(marker_path) &&
      (!is.character(marker_path) || length(marker_path) != 1L || !nzchar(marker_path))) {
    cli::cli_abort("{.arg marker_path} must be a single non-empty path, or NULL.")
  }
  if (!requireNamespace("processx", quietly = TRUE)) {
    cli::cli_abort(c(
      "{.pkg processx} is required to run {.val {fun}} in a capped child process.",
      i = "Install it, or call {.fun {fun}} directly (uncapped, at the scope's risk)."
    ))
  }

  # Dossier d'échange au nom imprévisible (tempfile) et privé (0700) : il
  # porte le script exécuté par l'enfant et ses arguments. L'ancien chemin
  # `capped_<fun>_<pid>` était devinable et lisible par tous (0644).
  dir <- tempfile(sprintf("capped_%s_", gsub("[^A-Za-z0-9_.]", "_", fun)),
                  tmpdir = scratch_dir())
  # umask 077 le temps d'écrire les fichiers d'échange seulement : l'enfant
  # (IOTA², rasters) doit garder le umask de la session.
  old_umask <- Sys.umask("077")
  umask_restored <- FALSE
  restore_umask <- function() {
    if (!umask_restored) Sys.umask(old_umask)
    umask_restored <<- TRUE
  }
  on.exit(restore_umask(), add = TRUE)
  ok_dir <- dir.create(dir, mode = "0700", showWarnings = FALSE)
  on.exit(unlink(dir, recursive = TRUE, force = TRUE), add = TRUE)
  if (!isTRUE(ok_dir)) {
    cli::cli_abort("Cannot create the private exchange directory {.path {dir}}.")
  }
  Sys.chmod(dir, "0700", use_umask = FALSE)
  f_in     <- file.path(dir, "call.rds")
  f_out    <- file.path(dir, "result.rds")
  f_script <- file.path(dir, "run.R")

  # `db_url` (mot de passe compris) ne va PAS dans call.rds : il passe à
  # l'enfant par variable d'environnement, que le script retire aussitôt lue
  # (les sous-processus de l'enfant — conda, IOTA² — n'en héritent pas).
  saveRDS(list(fun = fun, args = args, package = package, db_url = NULL,
               options = options, progress_path = progress_path,
               libs = .libPaths()), f_in)
  writeLines(.capped_child_script(), f_script)
  restore_umask()
  db_env <- if (is.null(db_url) || !length(db_url) || is.na(db_url[[1L]])) {
    ""
  } else {
    as.character(db_url[[1L]])
  }
  child_env <- c("current", NEMETON_CAPPED_DB_URL = db_env)

  mm <- if (is.null(memory_max)) {
    .memory_ceiling()
  } else if (isFALSE(memory_max)) {
    NULL
  } else {
    .memory_ceiling_parse(memory_max)
  }
  systemd <- .reconfort_systemd_run()
  if (is.null(systemd) || is.null(mm)) {
    # Deux situations que le meme message decrivait, alors qu'elles n'appellent
    # pas la meme action :
    #   * Linux sans cgroup utilisable — anormal et REPARABLE, l'utilisateur
    #     peut agir (bus utilisateur absent, systemd-run indisponible) ;
    #   * plateforme sans cgroups du tout (Windows, macOS) — normal et
    #     IRREPARABLE. Lui parler d'OOM killer et de scope, c'est lui expliquer
    #     son probleme dans un vocabulaire qui n'existe pas chez lui : il n'y a
    #     ni systemd a installer, ni cgroup a activer. Signale le 2026-08-24
    #     sur un run Windows reel.
    if (identical(.Platform$OS.type, "unix")) {
      cli::cli_warn(c(
        "Running {.val {fun}} in a child process, but WITHOUT a memory ceiling.",
        i = "With no cgroup, an overshoot is the whole session's problem again: the OOM killer takes the scope, not the job."
      ))
    } else {
      cli::cli_alert_info(
        "Running {.val {fun}} in a child process; memory ceilings are not \
         available on this platform. The job's memory still returns to the OS \
         when it ends."
      )
    }
  }
  # Name the scope so systemd can be *asked* what became of it, instead of
  # guessing from an exit status that means several things at once (see
  # `.capped_failure_message()`).
  unit <- .capped_scope_unit(fun)
  cmd <- .reconfort_cap_memory(
    file.path(R.home("bin"), "Rscript"),
    c(f_script, f_in, f_out),
    memory_max = mm, systemd_run = systemd, unit = unit
  )
  # Limite douce de descripteurs montée à la dure : le scope hérite sinon des
  # 1024 de l'app, trop peu pour OTB/IOTA2 (incident 2026-11-29).
  cmd <- .raise_nofile(cmd)
  # Naming the unit costs `--collect`, so we do its cleanup ourselves — on every
  # exit path, including the caller's interrupt.
  if (!is.null(cmd$unit)) on.exit(.capped_scope_reset(cmd$unit), add = TRUE)

  # `""` = inherit the parent's streams, `NULL` = discard, a path = capture.
  # Inheriting is right on a console and useless under a `future` worker, whose
  # own streams are `/dev/null` — hence `log_path`, which neither `quiet` nor a
  # `sink()` in the worker could stand in for (a sink does not follow a
  # SUBPROCESS). stderr is merged into stdout so the traceback and the output it
  # comments on stay in reading order, in one file.
  # Journal de progression tronqué AVANT le lancement : un `.ndjson` laissé par
  # un run précédent serait sinon rejoué (seen = 0) dans le callback.
  ndjson <- if (is.null(progress_path)) NULL else .progress_ndjson_path(progress_path)
  if (!is.null(ndjson) && file.exists(ndjson)) {
    tryCatch(close(file(ndjson, open = "w")), error = function(e) invisible(NULL))
  }

  # `supervise = TRUE` demarre, au premier appel de la session R, le superviseur
  # global de processx, qui garde deux fifos (`supervisor_stdin`,
  # `supervisor_stdout`) ouverts pour toute la vie du processus. Dans un worker
  # `future`, le paquet signale ces connexions "ajoutees" a chaque run
  # (mission 089). Si c'est nous qui le demarrons, nous le rendons en sortant.
  .capped_supervisor_entrer()

  if (!is.null(log_path)) {
    dir.create(dirname(log_path), recursive = TRUE, showWarnings = FALSE)
    px <- processx::process$new(cmd$command, cmd$args,
                                stdout = log_path, stderr = "2>&1",
                                env = child_env, supervise = TRUE)
  } else {
    std <- if (quiet) NULL else ""
    px <- processx::process$new(cmd$command, cmd$args, stdout = std, stderr = std,
                                env = child_env, supervise = TRUE)
  }
  on.exit(if (px$is_alive()) px$kill(), add = TRUE)
  # Apres l'arret du fils (ordre des on.exit) : la garde mort du parent
  # ne vaut que tant que le fils tourne, elle n'a plus d'objet ensuite.
  on.exit(.capped_supervisor_sortir(), add = TRUE)
  if (!is.null(marker_path)) {
    .capped_marker_write(marker_path, unit = cmd$unit, pid = px$get_pid(),
                         fun = fun, package = package)
    on.exit(.capped_marker_release(marker_path, px$get_pid()), add = TRUE)
  }

  seen <- 0L
  repeat {
    px$wait(timeout = as.integer(poll_ms))
    if (!is.null(ndjson)) seen <- .progress_replay(ndjson, seen, progress_callback)
    if (!px$is_alive()) break
  }
  st <- px$get_exit_status()
  if (!is.null(ndjson)) .progress_replay(ndjson, seen, progress_callback)

  if (!identical(as.integer(st), 0L) || !file.exists(f_out)) {
    # Do not read the tea leaves of the exit status: a ceiling overshoot reaches
    # us as -9 OR as -15 depending on which process of the scope the OOM killer
    # picked, and both also mean "someone stopped the scope". Ask systemd, which
    # kept a verdict, and fall back to a hedged wording only when it cannot
    # answer (no cgroup, no systemctl, unit already gone).
    ceiling <- if (is.null(mm)) "none" else mm
    result  <- .capped_scope_result(cmd$unit)
    cli::cli_abort(.capped_failure_message(fun, st, ceiling, result,
                                           log_path = log_path))
  }
  readRDS(f_out)
}

# Fifos du superviseur global de processx ouverts dans CETTE session R
# (descriptions `supervisor_stdin*` / `supervisor_stdout*`). Isole pour les tests.
.capped_supervisor_fifos <- function() {
  cx <- tryCatch(showConnections(all = TRUE), error = function(e) NULL)
  if (is.null(cx) || !NROW(cx)) return(character())
  d <- as.character(cx[, "description"])
  d[grepl("supervisor_std(in|out)", d)]
}

# Appels de `run_memory_capped()` en cours dans cette session R (imbriques ou
# concurrents) et propriete du superviseur : `processx::supervisor_kill()` tue
# TOUS les enfants supervises de la session, on ne le rend donc qu'a la sortie du
# dernier appel, et seulement si c'est le premier appel qui l'a demarre.
.capped_supervisor_etat <- new.env(parent = emptyenv())
.capped_supervisor_etat$actifs <- 0L
.capped_supervisor_etat$possede <- FALSE

# A appeler AVANT de creer le processus supervise.
.capped_supervisor_entrer <- function() {
  e <- .capped_supervisor_etat
  if (e$actifs == 0L) e$possede <- length(.capped_supervisor_fifos()) == 0L
  e$actifs <- e$actifs + 1L
  invisible(NULL)
}

# A appeler apres l'arret du fils.
.capped_supervisor_sortir <- function() {
  e <- .capped_supervisor_etat
  e$actifs <- max(0L, e$actifs - 1L)
  if (e$actifs == 0L && isTRUE(e$possede)) {
    e$possede <- FALSE
    .capped_supervisor_liberer()
  }
  invisible(NULL)
}

# Rend le superviseur de processx (exporte : `processx::supervisor_kill()`), ce
# qui ferme ses deux fifos. Sans effet si une erreur survient : au pire les
# fifos restent ouverts, comme avant la mission 089.
.capped_supervisor_liberer <- function() {
  tryCatch(processx::supervisor_kill(), error = function(e) invisible(NULL))
  invisible(NULL)
}
