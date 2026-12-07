# Deflateur IPC et mise en euros de l'annee du second inventaire (spec 076, 4.3, mission 169).
# Fichier en ASCII pur (R CMD check).

.vr_colonnes_deflateur <- c("annee", "indice", "serie_id", "source")

# Valide une serie de deflateur (celle du paquet ou celle de l'appelant) ;
# ne corrige rien. Rend le data.frame avec annee entiere et indice numerique.
.vr_deflateur_valider <- function(deflateur) {
  err <- function(msg) {
    rlang::abort(msg, class = c("nemeton_vr_deflateur_invalide", "nemeton_vr_deflateur"),
                 call = NULL)
  }
  if (!is.data.frame(deflateur)) err("The deflator must be a data frame.")
  manquantes <- setdiff(.vr_colonnes_deflateur, names(deflateur))
  if (length(manquantes) > 0L) {
    err(paste0("Deflator column(s) missing: ", paste(manquantes, collapse = ", "), "."))
  }
  if (nrow(deflateur) == 0L) err("The deflator has no row.")
  vide <- function(x) is.na(x) | !nzchar(trimws(as.character(x)))
  # serie_id et source sont exigees (spec 4.3) : une serie sans origine est refusee
  if (any(vide(deflateur$serie_id))) err("The deflator has an empty `serie_id`.")
  if (any(vide(deflateur$source))) err("The deflator has an empty `source`.")
  annee <- suppressWarnings(as.numeric(deflateur$annee))
  indice <- suppressWarnings(as.numeric(deflateur$indice))
  if (anyNA(annee) || any(annee != round(annee))) err("The deflator has a non-integer `annee`.")
  if (anyNA(indice) || any(!is.finite(indice)) || any(indice <= 0)) {
    err("The deflator `indice` must be strictly positive numbers.")
  }
  if (anyDuplicated(annee) > 0L) err("The deflator has a duplicated `annee`.")
  deflateur$annee <- as.integer(annee)
  deflateur$indice <- indice
  deflateur
}

#' Read the CPI deflator (spec 076)
#'
#' Reads the annual consumer price index used to express the flows of a
#' ledger in constant euros of the year of the second inventory. By default
#' it reads the INSEE series shipped with the package
#' (`inst/extdata/deflateur_ipc.csv`: idBank 001764363, annual mean, base
#' 2015 = 100, all households, France, 1990-2025). A caller may give their own
#' series, in the same format.
#'
#' Columns: `annee`, `indice`, `serie_id`, `source` (required, never empty),
#' and optionally `url`, `date_extraction`. A file without `serie_id` or
#' `source` is refused (class `nemeton_vr_deflateur_invalide`). Years with no
#' index are never extrapolated: using one gives the error
#' `nemeton_vr_deflateur_manquant`. The INSEE series stops in December 2025:
#' for a second inventory in 2026 or later, the 2026 mean and the base 2025
#' link published by INSEE are needed (never computed here).
#'
#' @param fichier Path of a CSV file (UTF-8) in the same format, or `NULL`
#'   (default) for the series shipped with the package.
#' @return A data frame with `annee` (integer), `indice`, `serie_id`,
#'   `source` and the optional columns present in the file.
#' @export
#' @examples
#' d <- lire_deflateur_ipc()
#' d[d$annee %in% c(2015, 2025), c("annee", "indice")]
lire_deflateur_ipc <- function(fichier = NULL) {
  if (is.null(fichier)) {
    fichier <- system.file("extdata", "deflateur_ipc.csv", package = "nemeton")
  }
  if (!is.character(fichier) || length(fichier) != 1L || !nzchar(fichier) || !file.exists(fichier)) {
    rlang::abort("Deflator file not found.",
                 class = c("nemeton_vr_deflateur_invalide", "nemeton_vr_deflateur"), call = NULL)
  }
  d <- utils::read.csv(fichier, stringsAsFactors = FALSE, fileEncoding = "UTF-8")
  # serie_id reste du texte (zeros de tete d'un idBank), sans exiger la colonne ici
  if ("serie_id" %in% names(d)) {
    d <- utils::read.csv(fichier, stringsAsFactors = FALSE, fileEncoding = "UTF-8",
                         colClasses = c(serie_id = "character"))
  }
  .vr_deflateur_valider(d)
}

# Annee ou l'indice vaut 100 (NA s'il n'y en a pas) : la base de la serie.
.vr_deflateur_base <- function(deflateur) {
  a <- deflateur$annee[abs(deflateur$indice - 100) < 1e-9]
  if (length(a) == 0L) NA_integer_ else as.integer(min(a))
}

# Indice d'une annee ; erreur nemeton_vr_deflateur_manquant si absent.
.vr_indice_annee <- function(deflateur, annee) {
  annee <- as.integer(annee)
  i <- deflateur$indice[match(annee, deflateur$annee)]
  if (anyNA(i)) {
    manq <- sort(unique(annee[is.na(i)]))
    rlang::abort(paste0("No deflator index for year(s): ", paste(manq, collapse = ", "),
                        " (series ", deflateur$serie_id[1L], "). No extrapolation is made."),
                 class = c("nemeton_vr_deflateur_manquant", "nemeton_vr_deflateur"),
                 call = NULL, annees = manq)
  }
  i
}

# Met des montants en euros de l'annee `annee_euros` :
# montant * indice(annee_euros) / indice(annee du fait).
.vr_deflater <- function(montant, annee, deflateur, annee_euros) {
  deflateur <- .vr_deflateur_valider(deflateur)
  if (length(annee) != length(montant)) {
    rlang::abort("`montant` and `annee` must have the same length.", call = NULL)
  }
  i_ref <- .vr_indice_annee(deflateur, annee_euros[1L])
  montant * i_ref / .vr_indice_annee(deflateur, annee)
}

# Ce qui est affiche a cote du bilan (spec 4.3) : annee des euros, annee ou l'indice vaut 100
# (NA si aucune), identifiant de serie, source, premiere et derniere annee de la serie. Verifie
# que l'annee des euros a un indice (sinon nemeton_vr_deflateur_manquant) ; ne rend pas l'indice.
.vr_deflateur_infos <- function(deflateur, annee_euros) {
  deflateur <- .vr_deflateur_valider(deflateur)
  .vr_indice_annee(deflateur, annee_euros)
  list(annee_euros = as.integer(annee_euros),
       annee_base_indice = .vr_deflateur_base(deflateur),
       serie_id = unique(deflateur$serie_id),
       source = unique(deflateur$source),
       annee_min = min(deflateur$annee), annee_max = max(deflateur$annee))
}

# Annees non publiees (mission 205, decision de Pascal du 2026-12-07) : une annee APRES la fin de
# la serie est ramenee a la derniere annee publiee (indice de cette annee, pas de deflation entre
# elles). Une annee AVANT la serie reste une erreur (.vr_indice_annee). Rend la serie prolongee
# (lignes ajoutees, memes serie_id et source) et les annees ramenees ; aucune extrapolation.
.vr_deflateur_ramener <- function(deflateur, annees) {
  deflateur <- .vr_deflateur_valider(deflateur)
  annees <- unique(as.integer(annees[!is.na(annees)]))
  dernier <- max(deflateur$annee)
  ramenees <- sort(annees[annees > dernier])
  if (length(ramenees)) {
    ajout <- deflateur[deflateur$annee == dernier, , drop = FALSE][1L, , drop = FALSE]
    ajout <- ajout[rep(1L, max(ramenees) - dernier), , drop = FALSE]
    ajout$annee <- (dernier + 1L):max(ramenees)
    for (nm in intersect(c("url", "date_extraction"), names(ajout))) ajout[[nm]] <- NA
    deflateur <- rbind(deflateur, ajout)
  }
  list(deflateur = deflateur, ramenees = as.integer(ramenees), derniere_annee_publiee = dernier)
}
