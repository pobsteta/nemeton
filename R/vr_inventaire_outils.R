# Spec 076 (mission 191, reprise 1) : codes d'essence, tarif Schaeffer de l'IFN et validateur
# du tableau d'inventaire (par. 7). Une seule regle de validation, appelee aussi par
# inventaire_depuis_projet().

# Code a quatre lettres (code_p1) depuis un code d'essence quelconque ; surcharge `essences`.
.vr_inv_code_essence <- function(codes, essences = NULL) {
  u <- unique(codes[!is.na(codes)])
  tab <- ifn_espar_correspondance()
  res <- stats::setNames(rep(NA_character_, length(u)), u)
  for (cc in u) {
    if (!is.null(essences) && cc %in% names(essences)) {
      res[[cc]] <- unname(essences[[cc]])
    } else {
      e <- resoudre_espar(cc)
      if (!is.na(e)) res[[cc]] <- tab$code_p1[match(e, tab$espar)]
    }
  }
  sans <- names(res)[is.na(res)]
  if (length(sans)) {
    .vr_avertir("nemeton_vr_essence_sans_correspondance", paste0(
      "No four-letter code for species: ", paste(sans, collapse = ", "), "."))
  }
  out <- unname(res[codes])
  out[is.na(codes)] <- NA_character_
  out
}

#' Schaeffer tariff of the IFN as a volume function (spec 076, spec 062)
#'
#' Builds the function \code{(essence, diametre_cm, h_m)} expected by the
#' \code{tarif} argument of \code{\link{inventaire_depuis_projet}}. The
#' volume of a tree is the one-entry Schaeffer tariff
#' (\code{\link{volume_tarif_schaeffer}}) with the \strong{reference tariff
#' number of the IFN} of its species and ecoregion
#' (\code{\link{ifn_tarif_schaeffer_reference}}: cascade SER, GRECO,
#' France), the same table as Marculus. Source: IGN, Inventaire forestier
#' national, raw data, Licence Ouverte Etalab 2.0; method of
#' \code{PPtools::TarifFindSch()} (spec 062). The volume is the IFN merchantable
#' stem volume; height is not used.
#'
#' A species with no reference tariff (or unresolvable) gives \code{NA} and
#' the warning \code{nemeton_vr_tarif_sans_essence}: no tariff is invented.
#'
#' @param ser SER code of the project (a single value; see
#'   \code{\link{communes_ser}}), or \code{NULL} for the France level.
#' @param type Tariff type (\code{"SCHR"}, \code{"SCHI"}, \code{"SCHL"},
#'   \code{"SCHTL"}), or \code{NULL} (default) for the type advised by the IFN
#'   for each species.
#'
#' @return A function \code{(essence, diametre_cm, h_m)} returning volumes in m3.
#'
#' @section Lifecycle:
#' Experimental (spec 076, lot 1).
#'
#' @examples
#' f <- tarif_schaeffer_ifn(ser = "C20")
#' f("QUPE", 40, NA)
#'
#' @export
tarif_schaeffer_ifn <- function(ser = NULL, type = NULL) {
  force(ser)
  force(type)
  function(essence, diametre_cm, h_m = NULL) {
    essence <- as.character(essence)
    n <- max(length(essence), length(diametre_cm))
    essence <- rep_len(essence, n)
    d <- rep_len(as.numeric(diametre_cm), n)
    out <- rep(NA_real_, n)
    sans <- character(0)
    for (e in unique(essence[!is.na(essence)])) {
      ref <- ifn_tarif_schaeffer_reference(e, ser = ser, type = type)
      if (is.null(type)) ref <- ref[ref$type %in% ref$type_conseille[1], , drop = FALSE]
      ref <- ref[1, , drop = FALSE]
      i <- which(essence == e)
      if (is.na(ref$numero)) {
        sans <- c(sans, e)
      } else {
        out[i] <- volume_tarif_schaeffer(ref$numero, d[i], ref$type)
      }
    }
    if (length(sans) || anyNA(essence)) {
      .vr_avertir("nemeton_vr_tarif_sans_essence", paste0(
        "No reference Schaeffer tariff for: ",
        paste(c(sans, if (anyNA(essence)) "<NA>"), collapse = ", "), "; volume set to NA."))
    }
    out
  }
}

.vr_inv_err <- function(classe, message) .vr_inv_erreur(paste0("inventaire_", classe), message)

#' Validate an inventory table (spec 076, section 7)
#'
#' Checks the inventory table given to the "Value & risk" computation, whether
#' it comes from \code{\link{inventaire_depuis_projet}} or from an imported
#' CSV, and returns it normalised (columns in the order of section 7, optional
#' ones added as \code{NA}, \code{date_inventaire} as \code{Date},
#' \code{nb_tiges} integer). An empty table (no row) is valid.
#'
#' Errors (all of class \code{nemeton_vr_inventaire}): \code{..._colonne}
#' (required column missing), \code{..._type} (not numeric, diameter missing),
#' \code{..._mode} (not \code{plein}/\code{echantillon}, or two modes for one
#' UGF), \code{..._surface} (UGF surface, plot surface or weight not > 0),
#' \code{..._date} (more than one \code{date_inventaire}, or missing or not
#' ISO), \code{..._volume} (negative volume), \code{..._tiges}
#' (\code{nb_tiges} not an integer >= 1, or not 1 in \code{plein}),
#' \code{..._echantillon} (reserved, no longer raised). In \code{echantillon} mode a missing
#' \code{id_placette} (no plot can be counted, \code{Vc} will be \code{NA}), \code{poids} or \code{surface_placette_m2} is not an error but the warning
#' \code{nemeton_vr_plan_inconnu}: without \code{poids} the result is
#' indicative with equal weights; without \code{surface_placette_m2}, \code{Vc}
#' will be \code{NA}. A volume \code{NA} (unknown) and an \code{essence} \code{NA} are
#' accepted: the caller reports them.
#'
#' @param inventaire Data frame, one inventory (one date).
#'
#' @return The normalised data frame.
#'
#' @section Lifecycle:
#' Experimental (spec 076, lot 1).
#'
#' @examples
#' inv <- data.frame(id_ugf = "U1", surface_ugf_ha = 5, date_inventaire = "2024-05-10",
#'                   mode_inventaire = "plein", essence = "QUPE", diametre_cm = 32,
#'                   volume_m3 = 0.9, nb_tiges = 1)
#' valider_inventaire_vr(inv)
#'
#' @export
valider_inventaire_vr <- function(inventaire) {
  if (!is.data.frame(inventaire)) {
    .vr_inv_err("type", "The inventory must be a data frame.")
  }
  inv <- as.data.frame(inventaire, stringsAsFactors = FALSE)
  obligatoires <- c("id_ugf", "surface_ugf_ha", "date_inventaire", "mode_inventaire",
                    "essence", "volume_m3", "nb_tiges")
  manque <- setdiff(obligatoires, names(inv))
  if (length(manque)) {
    .vr_inv_err("colonne", paste0("Missing column(s): ", paste(manque, collapse = ", "), "."))
  }
  if (!any(c("diametre_cm", "classe_diametre_cm") %in% names(inv))) {
    .vr_inv_err("colonne", "Missing column `diametre_cm` (plein) or `classe_diametre_cm` (echantillon).")
  }
  for (cc in setdiff(.vr_inv_colonnes, names(inv))) inv[[cc]] <- rep(NA, nrow(inv))
  num <- function(nom) {
    x <- inv[[nom]]
    if (is.numeric(x)) return(as.numeric(x))
    y <- suppressWarnings(as.numeric(as.character(x)))
    if (any(is.na(y) & !is.na(x) & nzchar(as.character(x)))) {
      .vr_inv_err("type", paste0("Column `", nom, "` must be numeric."))
    }
    y
  }
  for (cc in c("surface_ugf_ha", "diametre_cm", "classe_diametre_cm", "volume_m3", "nb_tiges",
               "surface_placette_m2", "poids")) {
    inv[[cc]] <- num(cc)
  }
  for (cc in c("id_ugf", "mode_inventaire", "essence", "id_placette", "strate", "qualite")) {
    inv[[cc]] <- as.character(inv[[cc]])
  }
  if (inherits(inv$date_inventaire, "Date")) {
    d <- inv$date_inventaire
  } else {
    chr <- as.character(inv$date_inventaire)
    d <- suppressWarnings(as.Date(chr, format = "%Y-%m-%d"))
    d[!grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", chr)] <- as.Date(NA)
  }
  inv$date_inventaire <- d
  if (!nrow(inv)) return(inv[, .vr_inv_colonnes, drop = FALSE])

  if (anyNA(inv$date_inventaire)) {
    .vr_inv_err("date", "`date_inventaire` is required and must be an ISO date (YYYY-MM-DD).")
  }
  if (length(unique(inv$date_inventaire)) > 1L) {
    .vr_inv_err("date", "A table holds one inventory: `date_inventaire` must be unique.")
  }
  if (anyNA(inv$id_ugf) || any(!nzchar(inv$id_ugf))) {
    .vr_inv_err("colonne", "`id_ugf` is required.")
  }
  if (anyNA(inv$mode_inventaire) || !all(inv$mode_inventaire %in% c("plein", "echantillon"))) {
    .vr_inv_err("mode", "`mode_inventaire` must be `plein` or `echantillon`.")
  }
  if (any(tapply(inv$mode_inventaire, inv$id_ugf, function(x) length(unique(x))) > 1L)) {
    .vr_inv_err("mode", "One UGF cannot have two inventory modes.")
  }
  if (anyNA(inv$surface_ugf_ha) || any(inv$surface_ugf_ha <= 0)) {
    .vr_inv_err("surface", "`surface_ugf_ha` must be > 0.")
  }
  if (any(inv$volume_m3 < 0, na.rm = TRUE)) {
    .vr_inv_err("volume", "`volume_m3` must be >= 0.")
  }
  if (anyNA(inv$nb_tiges) || any(inv$nb_tiges < 1) || any(inv$nb_tiges != round(inv$nb_tiges))) {
    .vr_inv_err("tiges", "`nb_tiges` must be an integer >= 1.")
  }
  plein <- inv$mode_inventaire == "plein"
  if (any(inv$nb_tiges[plein] != 1)) {
    .vr_inv_err("tiges", "`nb_tiges` must be 1 in `plein` mode.")
  }
  if (any(plein & (is.na(inv$diametre_cm) | inv$diametre_cm <= 0))) {
    .vr_inv_err("type", "`diametre_cm` is required (> 0) in `plein` mode.")
  }
  ech <- !plein
  if (any(ech)) {
    if (any(is.na(inv$classe_diametre_cm[ech]) | inv$classe_diametre_cm[ech] < 0)) {
      .vr_inv_err("type", "`classe_diametre_cm` is required (>= 0) in `echantillon` mode.")
    }
    if (any(inv$surface_placette_m2[ech] <= 0, na.rm = TRUE) || any(inv$poids[ech] <= 0, na.rm = TRUE)) {
      .vr_inv_err("surface", "`surface_placette_m2` and `poids` must be > 0.")
    }
    # Plan incomplet : avertissement, jamais d'erreur (alignee sur la mission 171).
    # id_placette absent : plan inconnu aussi (spec 4.8 ; amendement 30), les placettes ne se comptent pas
    sans_id <- anyNA(inv$id_placette[ech]) || any(!nzchar(inv$id_placette[ech]))
    if (anyNA(inv$poids[ech]) || anyNA(inv$surface_placette_m2[ech]) || sans_id) {
      # le message cite tout ce qui manque (surface et poids ensemble si les deux manquent)
      manques <- c(
        if (sans_id) "`id_placette` missing: plots cannot be counted, Vc will be NA",
        if (anyNA(inv$surface_placette_m2[ech])) "`surface_placette_m2` missing: Vc will be NA",
        if (anyNA(inv$poids[ech])) "`poids` missing: equal weights, indicative result")
      .vr_avertir("nemeton_vr_plan_inconnu",
                  paste0("Incomplete sampling plan (", paste(manques, collapse = "; "), ")."))
    }
  }
  inv$nb_tiges <- as.integer(inv$nb_tiges)
  inv[, .vr_inv_colonnes, drop = FALSE]
}
