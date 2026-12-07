# source_s2.R - source Sentinel-2 du suivi sanitaire (mission 096)
# ---------------------------------------------------------------------------
# Une seule notion de « source » pour FAST, FORDEAD, RECONFORT et l'ICD :
#   "theia"   reflectances MAJA (THEIA / MUSCATE), lues par le catalogue STAC
#             THEIA ; masque de validite MAJA (CLM) ;
#   "sen2cor" reflectances Sen2Cor L2A de Planetary Computer (CDSE avant lui),
#             offset BOA retire, masque SCL.
#
# Defaut PAR METHODE (decision de Pascal du 2026-11-27, apres les etudes 092 et
# 093) : chaque methode garde la source sur laquelle elle est calee. Un choix
# global (`source_s2 = "theia"` ou `"sen2cor"`) s'applique aux quatre.
#
# Regles tenues ici :
#   * jamais deux sources dans une meme serie : un dossier par source. Disposition
#     d'origine (096, par defaut) : le cache Sen2Cor est le dossier tel quel, le
#     cache THEIA son frere `<dossier>_theia`. Disposition de la mission 108,
#     a allumer par l'option `nemeton.dossiers_par_source` : `<dossier>_sen2cor`
#     ou `<dossier>_theia` (`s2_dossier_source()`) ;
#   * THEIA indisponible -> la serie ENTIERE passe sur Sen2Cor, avec un
#     avertissement de classe `nemeton_s2_repli_sen2cor` ;
#   * THEIA qui repond 401/403 ou cles absentes -> erreur claire, pas de repli ;
#   * une methode qui tourne sur une source ou elle n'est pas calee le dit
#     (`nemeton_s2_source_non_calee`, `calee_sur`, `mention_source`) ; l'appelant
#     en deduit « indicatif » en comparant `calee_sur` a la source effective ;
#   * SANS `source_s2`, rien ne change : memes appels, memes caches, memes cles
#     de sortie qu'avant la mission 096 (aucune sonde, aucun avertissement).

#' @noRd
NULL

# Sources reconnues et source sur laquelle chaque methode est calee.
.S2_SOURCES <- c("theia", "sen2cor")
.S2_CALEE_SUR <- c(reconfort = "theia", fast = "sen2cor",
                   fordead = "sen2cor", icd = "sen2cor")

# Suffixe de dossier de chaque source (mission 108) : cache et resultats d'une
# source vivent dans `<dossier>_sen2cor` ou `<dossier>_theia`.
.S2_SUFFIXES <- c(sen2cor = "_sen2cor", theia = "_theia")

# Methodes qui ont un dossier a elles dans `cache/layers` (mission 188), et
# sous-dossiers de FAST : `alert` (resultat), `alert_mask` (masque de l'app),
# `mask` (masque par defaut du coeur, ancien `fast_<s>`), `raster` (raster continu,
# ancien `fast_raster_<s>`).
.S2_METHODES <- c("fast", "fordead", "reconfort", "icd")
.S2_FAST_SOUS <- c("alert", "alert_mask", "mask", "raster")
# Nom a plat (sans suffixe) -> couple (methode, sous-dossier).
.S2_METHODE_NOMS <- list(
  fast_alert_mask = c("fast", "alert_mask"), fast_alert = c("fast", "alert"),
  fast_raster = c("fast", "raster"), fast = c("fast", "mask"),
  fordead = c("fordead", NA), icd = c("icd", NA), reconfort = c("reconfort", NA))
.MIGRATION_MARQUEUR_METHODE <- ".migration_methode.json"

# Valide `source_s2` : NULL (defaut par methode) ou `"theia"` / `"sen2cor"`.
.s2_source_valider <- function(source_s2) {
  if (is.null(source_s2)) return(NULL)
  if (!is.character(source_s2) || length(source_s2) != 1L ||
      is.na(source_s2) || !source_s2 %in% .S2_SOURCES) {
    cli::cli_abort(
      "{.arg source_s2} must be {.code NULL}, {.val theia} or {.val sen2cor}.",
      class = "nemeton_s2_source_invalide")
  }
  source_s2
}

#' Sentinel-2 source of a health-monitoring method
#'
#' Resolves which Sentinel-2 reflectance source a method uses, and whether
#' that source is the one the method was calibrated on. Each method keeps its
#' own default (`NULL`): RECONFORT is calibrated on MAJA reflectances
#' (`"theia"`), FAST, FORDEAD and the ICD on Sen2Cor (`"sen2cor"`) (studies
#' 092 and 093 of the platform). A project-wide choice (`"theia"` or
#' `"sen2cor"`) applies to the four methods.
#'
#' @param methode One of `"reconfort"`, `"fast"`, `"fordead"`, `"icd"`.
#' @param source_s2 `NULL` (the method's default), `"theia"` (MAJA, THEIA STAC
#'   catalogue) or `"sen2cor"` (Planetary Computer).
#' @return A list: `source_s2` (the source to use), `defaut` (the method's
#'   default source), `calee_sur` (the source the method is calibrated on),
#'   `mention` (a short note when the method runs off its calibration source,
#'   `NA` otherwise). Comparing `calee_sur` with `source_s2` tells whether the
#'   run is indicative.
#' @export
#' @examples
#' s2_source_resoudre("fast")
#' s2_source_resoudre("fast", "theia")$mention
s2_source_resoudre <- function(methode = c("reconfort", "fast", "fordead", "icd"),
                               source_s2 = NULL) {
  methode <- match.arg(methode)
  source_s2 <- .s2_source_valider(source_s2)
  calee <- unname(.S2_CALEE_SUR[[methode]])
  src <- source_s2 %||% calee
  list(source_s2 = src, defaut = calee, calee_sur = calee,
       mention = .s2_mention(methode, src))
}

# Phrase inscrite dans les metadonnees quand la methode tourne hors de sa
# source de calage ; NA sinon.
.s2_mention <- function(methode, source) {
  calee <- unname(.S2_CALEE_SUR[[methode]])
  if (identical(source, calee)) return(NA_character_)
  sprintf(paste0("%s is calibrated on %s but ran on %s: thresholds to be ",
                 "revisited (platform studies 092 and 093), indicative only"),
          toupper(methode), calee, source)
}

# Memoire des avertissements deja donnes (une fois par session et par `cle`).
.s2_avertis <- new.env(parent = emptyenv())

# Avertissement : methode lancee hors de sa source de calage. Avec `cle` (par
# exemple le dossier de cache lu), il n'est donne qu'une fois par session et par
# cle : une lecture repetee ne reprend pas le meme avertissement.
.s2_avertir_non_calee <- function(methode, source, cle = NULL) {
  calee <- unname(.S2_CALEE_SUR[[methode]])
  if (identical(source, calee)) return(invisible(FALSE))
  if (!is.null(cle)) {
    k <- paste(methode, source, cle, sep = "|")
    if (isTRUE(.s2_avertis[[k]])) return(invisible(FALSE))
    assign(k, TRUE, envir = .s2_avertis)
  }
  cli::cli_warn(c(
    "{toupper(methode)} is calibrated on {.val {calee}} reflectances but runs on {.val {source}}.",
    i = "Thresholds were not re-fitted for this source: results are indicative and NOT validated (platform studies 092 and 093)."),
    class = "nemeton_s2_source_non_calee")
  invisible(TRUE)
}

#' Switch of the per-source folder layout
#'
#' Since mission 108 the caches and results of the Sentinel-2 health-monitoring
#' methods can live in `<folder>_sen2cor` or `<folder>_theia` (see
#' [s2_dossier_source()]). That layout is **off by default**: with the option
#' `nemeton.dossiers_par_source` unset or `FALSE`, every function behaves
#' exactly as in release 2026.11.49 (Sen2Cor in the folder as is, THEIA in
#' `<folder>_theia`, RECONFORT and the FAST result folders unchanged, whether or
#' not `source_s2` is given). The application turns the layout on once it has
#' migrated the project folders with [s2_migrer_dossiers_source()].
#'
#' With the layout on, pass `source_s2` in **every** call: without it the
#' writers keep the folder they are given (no source, no suffix) and the readers
#' look in the folder of the method default source (`s2_source_resoudre()`),
#' then in the unsuffixed folder.
#'
#' @param actif Missing (default): only read the state. `TRUE` or `FALSE`: set
#'   the option `nemeton.dossiers_par_source`.
#' @return The current state (a logical) when `actif` is missing; otherwise the
#'   previous state, invisibly.
#' @seealso [s2_dossier_source()], [s2_migrer_dossiers_source()]
#' @export
#' @examples
#' s2_dossiers_par_source()
#' old <- s2_dossiers_par_source(TRUE)
#' s2_dossiers_par_source(old)
s2_dossiers_par_source <- function(actif) {
  avant <- .s2_dossiers_actifs()
  if (missing(actif)) return(avant)
  if (!is.logical(actif) || length(actif) != 1L || is.na(actif)) {
    cli::cli_abort("{.arg actif} must be {.code TRUE} or {.code FALSE}.")
  }
  options(nemeton.dossiers_par_source = actif)
  invisible(avant)
}

# Etat de l'interrupteur : seule la valeur logique TRUE l'allume.
.s2_dossiers_actifs <- function() {
  isTRUE(getOption("nemeton.dossiers_par_source", FALSE))
}

# Chemin sans barre finale, `/` ou `\` (chemins Windows compris).
.s2_sans_barre <- function(dossier) sub("[/\\\\]+$", "", dossier)

# Dernier element d'un chemin, `/` ou `\` (chemins Windows compris).
.s2_nom <- function(dossier) sub("^.*[/\\\\]", "", .s2_sans_barre(dossier))

#' Source-specific folder of a health-monitoring cache or result
#'
#' Every cache and result folder of the Sentinel-2 health-monitoring methods
#' (FAST, FORDEAD, ICD, RECONFORT) that depends on the Sentinel-2 source lives
#' in `<folder>_sen2cor` or `<folder>_theia`, so that two sources are never
#' mixed in one series. This is the single rule that builds the name. The
#' methods only use it when the layout is switched on, see
#' [s2_dossiers_par_source()].
#'
#' The function is idempotent: a folder already carrying the suffix of
#' `source` is returned as is (trailing slashes dropped). A folder carrying the
#' suffix of the OTHER source is an error (class `nemeton_s2_dossier_incoherent`).
#' `source` is the EFFECTIVE source of the run: after a THEIA to Sen2Cor
#' fallback it is `"sen2cor"`. Empty or `NULL` folders are returned unchanged.
#'
#' @param dossier Folder path (character scalar), for example
#'   `<project>/cache/layers/sentinel2`.
#' @param source `"sen2cor"` or `"theia"`.
#' @return The folder path with the source suffix.
#' @seealso [s2_source_resoudre()], [s2_dossiers_par_source()],
#'   [s2_dossier_methode()]
#' @export
#' @examples
#' s2_dossier_source("/p/cache/layers/sentinel2", "sen2cor")
#' s2_dossier_source("/p/cache/layers/fordead", "theia")
s2_dossier_source <- function(dossier, source) {
  if (!is.character(source) || length(source) != 1L || is.na(source) ||
      !source %in% .S2_SOURCES) {
    cli::cli_abort(
      "{.arg source} must be {.val theia} or {.val sen2cor}.",
      class = "nemeton_s2_source_invalide")
  }
  if (is.null(dossier) || length(dossier) != 1L || is.na(dossier) ||
      !nzchar(dossier)) {
    return(dossier)
  }
  base <- .s2_sans_barre(dossier)
  suf <- .S2_SUFFIXES[[source]]
  if (endsWith(base, suf)) return(base)
  autre <- .S2_SUFFIXES[[setdiff(.S2_SOURCES, source)]]
  if (endsWith(base, autre)) {
    cli::cli_abort(
      c("Folder {.path {base}} carries the suffix of the other source.",
        i = "The requested source is {.val {source}}: a series never mixes two sources."),
      class = "nemeton_s2_dossier_incoherent")
  }
  paste0(base, suf)
}

# Source lue dans le suffixe d'un dossier (`..._sen2cor` / `..._theia`), ou NULL.
.s2_source_du_dossier <- function(dossier) {
  if (is.null(dossier) || length(dossier) != 1L || is.na(dossier)) return(NULL)
  base <- .s2_sans_barre(dossier)
  for (s in .S2_SOURCES) if (endsWith(base, .S2_SUFFIXES[[s]])) return(s)
  # Disposition par methode (mission 188) : `<L>/<methode>/<source>`.
  if (.s2_est_source_imbriquee(base)) return(.s2_nom(base))
  NULL
}

# `<...>/<methode>/<source>` (nom nu `theia` / `sen2cor` DONT le parent est un
# dossier de methode) : `/p/theia` n'est pas une source (mission 188).
.s2_est_source_imbriquee <- function(base) {
  .s2_nom(base) %in% .S2_SOURCES && .s2_nom(dirname(base)) %in% .S2_METHODES
}

# Le dossier sans son suffixe de source, sans barre finale.
.s2_sans_suffixe <- function(dossier) {
  base <- .s2_sans_barre(dossier)
  if (.s2_est_source_imbriquee(base)) return(dirname(base))
  for (s in .S2_SOURCES) {
    suf <- .S2_SUFFIXES[[s]]
    if (endsWith(base, suf)) return(substr(base, 1L, nchar(base) - nchar(suf)))
  }
  base
}

# Dossier de la source EFFECTIVE d'un lancement.
#   * Interrupteur eteint : exactement l'ancienne regle (release 2026.11.49) :
#     Sen2Cor et absence de source laissent le dossier tel quel, THEIA le suffixe
#     `_theia` (idempotent).
#   * Allume : sans source le dossier reste tel quel (appel d'ecriture historique) ;
#     avec une source, on repart du dossier SANS suffixe avant d'appliquer la
#     source, de sorte qu'un repli THEIA vers Sen2Cor a partir de `..._theia`
#     donne `..._sen2cor` et non une erreur.
.s2_dossier_si_source <- function(dossier, source) {
  if (!.s2_dossiers_actifs()) {
    if (is.null(dossier) || !nzchar(dossier)) return(dossier)
    if (!identical(source, "theia")) return(dossier)
    base <- sub("/+$", "", dossier)
    if (endsWith(base, "_theia")) return(base)
    return(paste0(base, "_theia"))
  }
  if (is.null(source)) return(dossier)
  if (is.null(dossier) || length(dossier) != 1L || is.na(dossier) ||
      !nzchar(dossier)) {
    return(dossier)
  }
  .s2_chemin_methode(s2_dossier_source(.s2_sans_suffixe(dossier), source))
}

# Dossier a LIRE (interrupteur allume ; eteint, le dossier est rendu tel quel).
#   * avec `source` : le dossier de cette source s'il existe, sinon l'ancien
#     emplacement (dossier sans suffixe) ;
#   * sans `source` : le dossier de la source par defaut de la methode s'il existe,
#     sinon le dossier tel quel (ancien emplacement). Un dossier deja suffixe est
#     rendu tel quel.
.s2_dossier_lecture <- function(dossier, source, methode) {
  if (!.s2_dossiers_actifs() || is.null(dossier) || length(dossier) != 1L ||
      is.na(dossier) || !nzchar(dossier)) {
    return(dossier)
  }
  if (!is.null(source)) {
    # Avec une source : son dossier s'il existe (nouvel emplacement par methode,
    # puis nom a plat), sinon l'ancien emplacement (le dossier sans suffixe,
    # d'avant la migration), sinon le dossier de la source (qui n'existe pas : le
    # lecteur rend NULL).
    cand <- .s2_dossier_si_source(dossier, source)
    if (dir.exists(cand)) return(cand)
    plat <- s2_dossier_source(.s2_sans_suffixe(dossier), source)
    if (dir.exists(plat)) return(plat)
    ancien <- .s2_sans_suffixe(dossier)
    migre <- .s2_chemin_ancien(ancien)
    if (!identical(migre, ancien) && dir.exists(migre)) return(migre)
    return(if (dir.exists(ancien)) ancien else cand)
  }
  if (!is.null(.s2_source_du_dossier(dossier))) {
    nouveau <- .s2_chemin_methode(dossier)
    return(if (dir.exists(nouveau)) nouveau else dossier)
  }
  plat <- s2_dossier_source(dossier, .S2_CALEE_SUR[[methode]])
  cand <- .s2_chemin_methode(plat)
  if (dir.exists(cand)) return(cand)
  if (dir.exists(plat)) return(plat)
  migre <- .s2_chemin_ancien(dossier)
  if (!identical(migre, dossier) && dir.exists(migre)) migre else dossier
}

# --- Repli sur l'autre source (mission 124) ------------------------------------
#
# Decision de Pascal (2026-11-30, relecture 2 de la mission 111, constat M2) :
# dans un projet range par source, quand la source declaree n'a pas de resultat
# pour une methode, on sert l'autre source, etiquetee. Cas type : projet declare
# THEIA dont FORDEAD s'est replie sur Sen2Cor (resultat dans `fordead_sen2cor`).
#
# Ne vaut que pour les lecteurs de cartes (masque FORDEAD, couches FORDEAD,
# manifeste et masque RECONFORT, masque FAST) et seulement quand :
#   * l'interrupteur `nemeton.dossiers_par_source` est allume, ET
#   * le projet porte le marqueur de migration (`s2_disposition_projet()` vaut
#     "par_source").
# Sinon (ancienne disposition, interrupteur eteint) les lecteurs gardent leur
# regle d'avant, sans attribut nouveau.

# Le projet du dossier lu est-il range par source ? Le marqueur est cherche dans
# le dossier des couches : le parent du dossier sans suffixe (`<L>/fordead` ->
# `<L>`), ou `<dossier>/layers` (RECONFORT lance avec `cache_dir = <projet>/cache`).
.s2_projet_par_source <- function(dossier) {
  if (!.s2_dossiers_actifs() || is.null(dossier) || length(dossier) != 1L ||
      is.na(dossier) || !nzchar(dossier)) {
    return(FALSE)
  }
  base <- .s2_sans_suffixe(dossier)
  couches <- c(dirname(base), file.path(base, "layers"),
               dirname(dirname(base)))   # `<L>/fast/alert_<s>` (mission 188)
  any(vapply(couches, function(L) identical(s2_disposition_projet(L), "par_source"),
             logical(1)))
}

# Source declaree d'une lecture : `source` donnee, sinon le suffixe du dossier,
# sinon la source par defaut de la methode.
.s2_source_declaree <- function(dossier, source, methode) {
  source %||% .s2_source_du_dossier(dossier) %||% unname(.S2_CALEE_SUR[[methode]])
}

# Dossiers a lire, dans l'ordre, pour un projet range par source : la source
# declaree, puis l'autre source, puis l'ancien emplacement (dossier sans suffixe)
# la ou la regle d'avant le lisait deja (`.s2_dossier_lecture()` : avec une
# source, ou sans source quand le dossier donne n'a pas de suffixe). Chaque
# element : `list(dossier, source)` ; `source` vaut NA pour l'ancien emplacement
# (on ne sait pas quelle source il contient).
.s2_dossiers_candidats <- function(dossier, source, methode) {
  declaree <- .s2_source_declaree(dossier, source, methode)
  autre <- setdiff(.S2_SOURCES, declaree)
  base <- .s2_sans_suffixe(dossier)
  # Pour chaque source : le nouvel emplacement par methode (mission 188), puis le
  # nom a plat s'il en differe.
  par_source <- function(s) {
    plat <- s2_dossier_source(base, s)
    nouveau <- .s2_chemin_methode(plat)
    c(list(list(dossier = nouveau, source = s)),
      if (!identical(nouveau, plat)) list(list(dossier = plat, source = s)))
  }
  out <- c(par_source(declaree), par_source(autre))
  if (!is.null(source) || is.null(.s2_source_du_dossier(dossier))) {
    migre <- .s2_chemin_ancien(base)
    if (!identical(migre, base)) {
      out <- c(out, list(list(dossier = migre, source = NA_character_)))
    }
    out <- c(out, list(list(dossier = base, source = NA_character_)))
  }
  out
}

# Fraicheur d'un run (mission 199) : horodatage `YYYYMMDDTHHMMSS` du `run_id`
# lu dans le nom du chemin (ou de son dossier parent), sinon date de
# `run_meta.json` (dans le chemin s'il est un dossier, sinon son dossier). Rend un
# POSIXct (UTC), ou NA quand rien n'est lisible.
.s2_fraicheur <- function(chemin) {
  na <- as.POSIXct(NA, tz = "UTC")
  if (length(chemin) != 1L || is.na(chemin)) return(na)
  for (nom in c(basename(chemin), basename(dirname(chemin)))) {
    m <- regmatches(nom, regexpr("[0-9]{8}T[0-9]{6}", nom))
    if (length(m)) {
      t <- as.POSIXct(m, format = "%Y%m%dT%H%M%S", tz = "UTC")
      if (!is.na(t)) return(t)
    }
  }
  metas <- file.path(c(chemin, dirname(chemin)), "run_meta.json")
  for (f in metas[file.exists(metas)]) {
    j <- tryCatch(jsonlite::read_json(f, simplifyVector = TRUE),
                  error = function(e) NULL)
    for (champ in c("run_id", "run_ts", "created_at", "date", "timestamp")) {
      v <- j[[champ]]
      if (is.null(v) || length(v) != 1L || is.na(v)) next
      v <- as.character(v)
      t <- if (grepl("^[0-9]{8}T[0-9]{6}$", v)) {
        as.POSIXct(v, format = "%Y%m%dT%H%M%S", tz = "UTC")
      } else {
        suppressWarnings(as.POSIXct(sub("Z$", "", sub("T", " ", v)), tz = "UTC"))
      }
      if (!is.na(t)) return(t)
    }
  }
  na
}

# Vrai si `t` est strictement plus recent que `ref` (une date inconnue ne bat
# jamais une date connue ; deux inconnues : le premier garde la place).
.s2_plus_recent <- function(t, ref) !is.na(t) && (is.na(ref) || t > ref)

# Parcourt les dossiers candidats. Par defaut rend le premier resultat non NULL
# de `lire(dossier)`. Avec `recent = TRUE` (lecture sans `run_id`, mission 199),
# lit tous les candidats et rend celui dont le run est le plus recent
# (`.s2_fraicheur()` de `valeur`) ; a egalite, ou sans date lisible, le premier
# dans l'ordre (source declaree d'abord). Rend
# `list(valeur, dossier, source, declaree, repli)`, ou NULL.
.s2_lire_par_source <- function(dossier, source, methode, lire, recent = FALSE) {
  declaree <- .s2_source_declaree(dossier, source, methode)
  meilleur <- NULL
  t_meilleur <- as.POSIXct(NA, tz = "UTC")
  for (cand in .s2_dossiers_candidats(dossier, source, methode)) {
    if (!dir.exists(cand$dossier)) next
    v <- lire(cand$dossier)
    if (is.null(v)) next
    res <- list(valeur = v, dossier = cand$dossier, source = cand$source,
                declaree = declaree,
                repli = .s2_est_repli(cand$source, declaree))
    if (!isTRUE(recent)) return(res)
    t <- .s2_fraicheur(v)
    if (is.null(meilleur) || .s2_plus_recent(t, t_meilleur)) {
      meilleur <- res
      t_meilleur <- t
    }
  }
  meilleur
}

# Repli : la source lue est connue et differe de la source declaree.
.s2_est_repli <- function(source, declaree) {
  !is.null(source) && !is.na(source) && !identical(source, declaree)
}

# Pose les attributs `source_s2` (source reellement lue, NA si inconnue) et
# `source_s2_repli` (TRUE quand la lecture a bascule sur l'autre source).
.s2_etiqueter <- function(x, source, repli) {
  attr(x, "source_s2") <- if (is.null(source)) NA_character_ else source
  attr(x, "source_s2_repli") <- isTRUE(repli)
  x
}

# --- Disposition par methode (mission 188) -------------------------------------
#
# `<L>/fast/alert_<s>`, `<L>/fordead/<s>`, `<L>/icd/<s>`, `<L>/reconfort/<s>` au
# lieu de `<L>/fast_alert_<s>`, `<L>/fordead_<s>`, ... Le coeur ne l'applique que
# dans un projet portant le marqueur `<L>/.migration_methode.json` (ecrit par
# `s2_migrer_dossiers_methode()`) ou quand le nouveau dossier existe deja ; sans
# cela il fait exactement ce qu'il faisait avant.

# Le projet du chemin porte-t-il le marqueur 188 ? `<L>` est le parent du dossier
# a plat, ou `<parent>/layers` (RECONFORT lance avec `cache_dir = <projet>/cache`).
.s2_marqueur_methode <- function(base) {
  couches <- c(dirname(base), file.path(dirname(base), "layers"))
  any(file.exists(file.path(couches, .MIGRATION_MARQUEUR_METHODE)))
}

# Traducteur central : un nom a plat suffixe (`fordead_theia`,
# `fast_alert_mask_sen2cor`, `reconfort_theia`, ...) devient le chemin par
# methode. Tout autre chemin (bandes `sentinel2_*`, `fast_sampling`, deja
# imbrique, interrupteur eteint, projet non migre) est rendu tel quel.
.s2_chemin_methode <- function(d) {
  if (!.s2_dossiers_actifs() || is.null(d) || length(d) != 1L || is.na(d) ||
      !nzchar(d)) {
    return(d)
  }
  base <- .s2_sans_barre(d)
  nom <- .s2_nom(base)
  m <- regmatches(nom, regexec(
    "^(fast_alert_mask|fast_alert|fast_raster|fast|fordead|icd|reconfort)_(sen2cor|theia)$",
    nom))[[1]]
  if (length(m) != 3L) return(d)
  info <- .S2_METHODE_NOMS[[m[[2]]]]
  nouveau <- file.path(dirname(base), info[[1]],
                       if (is.na(info[[2]])) m[[3]] else paste0(info[[2]], "_", m[[3]]))
  if (.s2_marqueur_methode(base) || dir.exists(nouveau)) nouveau else d
}

# Emplacement, apres la migration 188, d'un ancien dossier SANS suffixe (d'avant
# la mission 108, source inconnue) : `fast_alert` -> `fast/alert`,
# `fast_alert_mask` -> `fast/alert_mask`, `fast` -> `fast/mask`, `fast_raster` ->
# `fast/raster`, `fordead` -> `fordead/ancien`, `icd` -> `icd/ancien`. Meme regle
# que le traducteur (marqueur 188 ou nouveau dossier present) ; sinon, ou pour tout
# autre nom, le chemin tel quel. Aucune source n'est devinee.
.s2_chemin_ancien <- function(d) {
  if (!.s2_dossiers_actifs() || is.null(d) || length(d) != 1L || is.na(d) ||
      !nzchar(d)) {
    return(d)
  }
  base <- .s2_sans_barre(d)
  info <- .S2_METHODE_NOMS[[.s2_nom(base)]]
  if (is.null(info)) return(d)
  nouveau <- file.path(dirname(base), info[[1]], if (is.na(info[[2]])) "ancien" else info[[2]])
  if (.s2_marqueur_methode(base) || dir.exists(nouveau)) nouveau else d
}

#' Folder of a health-monitoring method in the per-method layout
#'
#' Since mission 188 the caches and results of FAST, FORDEAD, RECONFORT and ICD
#' live in one folder per method, then per source, under the project
#' `cache/layers`: `fast/alert_<source>`, `fordead/<source>`, `icd/<source>`,
#' `reconfort/<source>`. This is the single rule that builds those paths (the
#' flat names of [s2_dossier_source()] are unchanged). The raw band caches
#' `sentinel2_<source>` stay at the root of `cache/layers` and do not go through
#' this function. See [s2_migrer_dossiers_methode()].
#'
#' @param couches The project `cache/layers` folder.
#' @param methode `"fast"`, `"fordead"`, `"reconfort"` or `"icd"`.
#' @param source `NULL` (the root of the method, which for RECONFORT also holds
#'   the files shared by both sources) or `"sen2cor"` / `"theia"`.
#' @param sous Only for FAST (required when `source` is given): `"alert"`,
#'   `"alert_mask"`, `"mask"` or `"raster"`.
#' @return A folder path.
#' @seealso [s2_migrer_dossiers_methode()], [s2_disposition_methode()]
#' @export
#' @examples
#' s2_dossier_methode("/p/cache/layers", "fordead", "theia")
#' s2_dossier_methode("/p/cache/layers", "fast", "sen2cor", sous = "alert_mask")
s2_dossier_methode <- function(couches, methode, source = NULL, sous = NULL) {
  if (!is.character(methode) || length(methode) != 1L || is.na(methode) ||
      !methode %in% .S2_METHODES) {
    cli::cli_abort(
      "{.arg methode} must be one of {.val {(.S2_METHODES)}}.",
      class = "nemeton_s2_methode_invalide")
  }
  if (!is.null(source) &&
      (!is.character(source) || length(source) != 1L || is.na(source) ||
       !source %in% .S2_SOURCES)) {
    cli::cli_abort("{.arg source} must be {.val theia} or {.val sen2cor}.",
                   class = "nemeton_s2_source_invalide")
  }
  if (!is.character(couches) || length(couches) != 1L || is.na(couches) ||
      !nzchar(couches)) {
    cli::cli_abort("{.arg couches} must be a single path.")
  }
  racine <- file.path(.s2_sans_barre(couches), methode)
  if (is.null(source)) return(racine)
  if (identical(methode, "fast")) {
    if (is.null(sous) || !is.character(sous) || length(sous) != 1L ||
        !sous %in% .S2_FAST_SOUS) {
      cli::cli_abort(
        "{.arg sous} must be one of {.val {(.S2_FAST_SOUS)}} for FAST.",
        class = "nemeton_s2_methode_invalide")
    }
    return(file.path(racine, paste0(sous, .S2_SUFFIXES[[source]])))
  }
  file.path(racine, source)
}

# Dossier frere de `cache_dir` (meme parent), de nom `nom`.
#   * Interrupteur eteint : `file.path(dirname(cache_dir), nom)`, comme en 2026.11.49.
#   * Allume : il porte le suffixe de source de `cache_dir` quand il en a un :
#     `sentinel2_theia` -> `<nom>_theia`. Sans suffixe, `<nom>` tel quel.
.s2_dossier_frere <- function(cache_dir, nom) {
  if (!.s2_dossiers_actifs()) return(file.path(dirname(cache_dir), nom))
  src <- .s2_source_du_dossier(cache_dir)
  base <- .s2_sans_barre(cache_dir)
  # Toujours un frere a la racine `<L>`, meme depuis un chemin imbrique
  # (`<L>/fordead/theia`, `<L>/fast/alert_theia`) (mission 188).
  parent <- dirname(base)
  if (!is.null(src) && .s2_nom(parent) %in% .S2_METHODES) parent <- dirname(parent)
  d <- file.path(parent, nom)
  if (is.null(src)) d else .s2_chemin_methode(s2_dossier_source(d, src))
}

# Choisit la source EFFECTIVE d'un lancement qui va chercher des scenes (reseau).
# `sonde` et `cles` sont injectables pour les tests. Rend
# `list(demandee, effective, repli, cause)` ; `repli` vaut TRUE quand THEIA,
# demandee ou par defaut, est indisponible : la serie entiere passe alors sur
# Sen2Cor, avec l'avertissement `nemeton_s2_repli_sen2cor`.
.s2_choisir_source <- function(methode, source_s2 = NULL,
                               sonde = .reconfort_stac_sonde,
                               cles = .reconfort_fenetre_cles_presentes) {
  info <- s2_source_resoudre(methode, source_s2)
  demandee <- info$source_s2
  out <- list(demandee = demandee, effective = demandee, repli = FALSE,
              cause = NA_character_)
  if (identical(demandee, "theia")) {
    if (!isTRUE(cles())) {
      cli::cli_abort(c(
        "{.code source_s2 = \"theia\"} needs THEIA credentials to sign the asset URLs.",
        i = "Set {.envvar TLD_ACCESS_KEY} and {.envvar TLD_SECRET_KEY} (API key at {.url https://gate.stac.teledetection.fr}), or use {.code source_s2 = \"sen2cor\"}."),
        class = "nemeton_s2_theia_sans_cles")
    }
    s <- sonde()
    if (identical(s$etat, "refuse")) {
      cli::cli_abort(c(
        "THEIA STAC catalogue ({.val {s$hote}}) refused the request: {s$cause}.",
        i = "Check {.envvar TLD_ACCESS_KEY} / {.envvar TLD_SECRET_KEY}; falling back to Sen2Cor would hide a key problem."),
        class = "nemeton_s2_theia_refuse")
    }
    if (identical(s$etat, "indisponible")) {
      out$effective <- "sen2cor"
      out$repli <- TRUE
      out$cause <- sprintf("%s: %s", s$hote, s$cause)
      .s2_avertir_repli_sen2cor(methode, out$cause)
    }
  }
  out
}

# Repli THEIA -> Sen2Cor : la serie ENTIERE bascule (jamais deux sources dans
# une meme serie). Classe `nemeton_s2_repli_sen2cor`.
.s2_avertir_repli_sen2cor <- function(methode, cause) {
  cli::cli_warn(c(
    "THEIA unavailable ({cause}): the whole {toupper(methode)} series switches to Sen2Cor (Planetary Computer).",
    i = "Sources are never mixed within a series; the effective source is recorded in the outputs."),
    class = "nemeton_s2_repli_sen2cor")
}

# Classe une erreur de lecture THEIA : "refuse" (401/403, cles a verifier),
# "panne" (reseau, delai, 5xx, 408, 429) ou "autre" (donnee, bug : pas de repli).
# Les erreurs GDAL ne portent pas de classe httr2 : on lit aussi le message, avec
# des motifs BORNES (un nombre de trois chiffres isole n'est pas un code HTTP, un
# mot « timeout » dans une phrase anodine n'est pas un delai).
.s2_classer_erreur_theia <- function(e) {
  cl <- .reconfort_stac_classer_erreur(e)
  if (identical(cl, "refuse")) return("refuse")
  if (identical(cl, "indisponible")) return("panne")
  msg <- conditionMessage(e)
  # Un code HTTP est lu apres « HTTP response code ... : » (forme GDAL, l'URL
  # peut contenir des « : ») ou apres HTTP / status / code / error.
  code <- function(re) {
    grepl(sprintf("HTTP response code.{0,400}?: *(%s)\\b", re), msg,
          ignore.case = TRUE, perl = TRUE) ||
      grepl(sprintf("\\b(http(/[0-9.]+)?|status|code|error)\\b[^0-9]{0,15}\\b(%s)\\b",
                    re), msg, ignore.case = TRUE, perl = TRUE)
  }
  if (code("40[13]") || grepl("\\b(unauthori[sz]ed|forbidden)\\b", msg,
                              ignore.case = TRUE, perl = TRUE)) return("refuse")
  panne <- code("5[0-9]{2}|408|429") ||
    grepl(paste0("bad gateway|gateway time-?out|service unavailable|",
                 "network is unreachable|failed to connect|could not resolve|",
                 "couldn't connect|connection (reset|refused)|",
                 "timed out|timeout was reached"),
          msg, ignore.case = TRUE, perl = TRUE) ||
    grepl("\\bSSL\\b", msg, perl = TRUE)
  if (isTRUE(panne)) "panne" else "autre"
}

# Une erreur de lecture THEIA est-elle une PANNE (reseau, delai, 5xx) ?
.s2_erreur_panne_theia <- function(e) {
  identical(.s2_classer_erreur_theia(e), "panne")
}

# Signale la panne THEIA en cours de serie : attrapee par `.s2_avec_repli()`.
.s2_signaler_panne_theia <- function(e) {
  cli::cli_abort(c(
    "THEIA read failed during the series: {sub('\\n.*$', '', conditionMessage(e))}",
    i = "The whole series is redone on Sen2Cor."),
    class = "nemeton_s2_theia_panne", parent = e)
}

# Refus (401/403) en cours de serie : erreur claire, jamais de repli.
.s2_signaler_refus_theia <- function(e) {
  cli::cli_abort(c(
    "THEIA refused the request during the series: {sub('\\n.*$', '', conditionMessage(e))}",
    i = "Check {.envvar TLD_ACCESS_KEY} / {.envvar TLD_SECRET_KEY}; falling back to Sen2Cor would hide a key problem."),
    class = "nemeton_s2_theia_refuse", parent = e)
}

# Traite une erreur survenue pendant une serie lue sur THEIA : refus -> erreur
# `nemeton_s2_theia_refuse`, panne -> `nemeton_s2_theia_panne` (repli de la
# serie) ; autre erreur : ne fait rien (l'appelant garde son comportement).
.s2_traiter_erreur_serie <- function(e, source_effective) {
  if (!identical(source_effective, "theia")) return(invisible(NULL))
  cl <- .s2_classer_erreur_theia(e)
  if (identical(cl, "refuse")) .s2_signaler_refus_theia(e)
  if (identical(cl, "panne")) .s2_signaler_panne_theia(e)
  invisible(NULL)
}

# Appelle `f(source, info)` ; `info` (repli, cause) n'est passe que si `f` a un
# second argument (les fonctions a un seul argument restent valides).
.s2_appeler <- function(f, source, info) {
  if (length(formals(f)) >= 2L) f(source, info) else f(source)
}

# Execute `f(source, info)` sur la source choisie ; si THEIA tombe en cours de
# serie, jette tout ce que la serie avait fait sur THEIA et la refait
# ENTIEREMENT sur Sen2Cor (avertissement `nemeton_s2_repli_sen2cor`). Rend
# `list(valeur, source, repli, cause)`. `info` dit a `f` si la passe courante est
# un repli (pour que ses metadonnees disent vrai).
.s2_avec_repli <- function(methode, source, f) {
  sans_repli <- list(repli = FALSE, cause = NA_character_)
  if (!identical(source, "theia")) {
    return(c(list(valeur = .s2_appeler(f, source, sans_repli), source = source),
             sans_repli))
  }
  essai <- tryCatch(list(valeur = .s2_appeler(f, "theia", sans_repli)),
                    nemeton_s2_theia_panne = function(e) e)
  if (!inherits(essai, "error")) {
    return(c(list(valeur = essai$valeur, source = "theia"), sans_repli))
  }
  cause <- sub("\n.*$", "", conditionMessage(essai$parent %||% essai))
  .s2_avertir_repli_sen2cor(methode, cause)
  list(valeur = .s2_appeler(f, "sen2cor", list(repli = TRUE, cause = cause)),
       source = "sen2cor", repli = TRUE, cause = cause)
}

# Bloc de metadonnees commun a toutes les sorties (run_meta, meta.json, tags).
# N'est ecrit que lorsque l'appelant a donne `source_s2`. Pas de champ
# « validee » : l'appelant compare `calee_sur` a la source effective.
.s2_meta_source <- function(methode, source, demandee = NULL, repli = FALSE,
                            cause = NA_character_) {
  info <- s2_source_resoudre(methode, source)
  out <- list(source_s2 = source,
              source_s2_demandee = demandee %||% source,
              calee_sur = info$calee_sur,
              repli_sen2cor = isTRUE(repli))
  if (isTRUE(repli) && !is.na(cause)) out$cause_repli <- cause
  if (!is.na(info$mention)) out$mention_source <- info$mention
  out
}

# --- Fournisseur de scenes -----------------------------------------------------

# Cherche les scenes d'une source sur une emprise et une periode, au format
# commun (`scene_id`, `obs_date`, `cloud_pct`, `href_<bande>`, `source`).
# NULL      : appel historique `stac_search_s2()` avec ses sources par defaut
#             (`c("cdse", "pc", "muscate")`) : SANS `source_s2`, rien ne change.
# "sen2cor" : CDSE puis Planetary Computer, JAMAIS le repli MUSCATE (il
#             melangerait les sources dans le cache Sen2Cor).
# "theia"   : catalogue THEIA seul (MAJA). Un echec de la recherche (que
#             `stac_search_s2()` avale en avertissement et en table vide) n'est
#             PAS « aucune scene » : refus -> `nemeton_s2_theia_refuse`, sinon
#             panne -> `nemeton_s2_theia_panne` (repli de la serie entiere).
.s2_chercher_scenes <- function(source, bbox, start, end, max_cloud = 20) {
  if (is.null(source)) {
    return(stac_search_s2(bbox, start, end, max_cloud = max_cloud))
  }
  if (!identical(source, "theia")) {
    return(stac_search_s2(bbox, start, end, max_cloud = max_cloud,
                          source = c("cdse", "pc")))
  }
  echecs <- character(0)
  op <- options(nemeton.s2_muscate_clm = TRUE)
  on.exit(options(op), add = TRUE)
  scenes <- withCallingHandlers(
    stac_search_s2(bbox, start, end, max_cloud = max_cloud, source = "muscate"),
    warning = function(w) {
      m <- conditionMessage(w)
      if (grepl("STAC backends? .*failed", m)) {
        echecs <<- c(echecs, m)
        invokeRestart("muffleWarning")
      }
    })
  if (length(echecs) && !NROW(scenes)) {
    m <- gsub("\033\\[[0-9;]*m", "", echecs[[1L]])
    m <- sub("^STAC backend[^:]*failed: *", "", sub("\n.*$", "", m))
    e <- simpleError(m)
    if (identical(.s2_classer_erreur_theia(e), "refuse")) .s2_signaler_refus_theia(e)
    .s2_signaler_panne_theia(e)
  }
  scenes
}

# Masque MAJA (CLM : 0 = clair, bits non nuls = nuage, ombre...) -> convention
# SCL lue par l'ICD : 9 (nuage) quand le masque est leve, 4 (vegetation) sinon,
# 0 (donnee absente) pour les valeurs manquantes. Les classes 0 et 9 font partie
# des classes masquees de l'ICD (`.ICD_SCL_MASQUE`).
.s2_clm_vers_scl <- function(r) {
  terra::ifel(is.na(r), 0, terra::ifel(r > 0, 9, 4))
}
