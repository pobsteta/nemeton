# P4 -- table de reference des prix du bois sur pied (mission 118).
# Les prix ne sont JAMAIS appliques par defaut : p4_parametres.yml garde
# `par_essence: {}`. Cette table sert a pre-remplir la saisie d'un projet.

.p4_lire_csv <- function(fichier) {
  f <- system.file("extdata", fichier, package = "nemeton")
  if (!nzchar(f) || !file.exists(f)) {
    cli::cli_abort("{.file {fichier}} not found in the installed package.")
  }
  # Tout en texte : "02" (espar) ne doit pas devenir 2.
  utils::read.csv(f, stringsAsFactors = FALSE, encoding = "UTF-8",
                  colClasses = "character", na.strings = c("NA", ""))
}

#' Reference prices of standing timber, by species (P4)
#'
#' Returns the table shipped in `inst/extdata/p4_prix_reference.csv`: standing
#' timber prices in EUR per cubic metre, figure by figure, each with its
#' source, page, licence and year. Two sources, never mixed:
#'
#' * `foret = "privee"`: France Bois Foret, Observatoire economique, *Indicateur
#'   2026 du prix de vente des bois sur pied en foret privee* (prices of 2025).
#'   One price per species, for the reference unit volume `volume_unitaire_m3`
#'   (category `"moyenne"`). Reuse authorised by France Bois Foret.
#' * `foret = "publique"`: ONF, autumn sales of 2024, annex 1 of Genere B.
#'   (2025), *Revue forestiere francaise* 76(4), p. 388, licence CC BY 4.0.
#'   Per species and diameter class (`"50_et_plus"`, `"30_45"`, ...) and a
#'   `"total"` per species.
#'
#' The table holds only the published figures. Larch ("meleze"), the
#' "other" species and roadside prices are absent: no price is invented, and
#' a missing price stays missing. The figures are yearly and provisional; the
#' default P4 computation does not use them (`prix$par_essence` of
#' [p4_parametres()] stays empty). A project picks them, then may edit them.
#'
#' The `essence` column is the key of the source, in snake case without
#' accent. P4 looks prices up by the value of the `species` column of the units
#' (four-letter codes such as `"QUPE"`); [p4_prix_par_essence()] does the
#' translation.
#'
#' @param foret `"privee"`, `"publique"`, or both (default).
#' @param categorie Optional character vector of categories to keep (for
#'   example `"moyenne"`, `"total"`, `"50_et_plus"`). `NULL` keeps all.
#'
#' @return A data frame with `essence`, `libelle_fr`, `foret`, `categorie`,
#'   `prix_eur_m3` (numeric), `annee_prix` (integer), `volume_unitaire_m3`
#'   (numeric, private forest only), `source`, `page`, `licence` and `url`.
#'
#' @section Lifecycle:
#' Experimental: the figures are provisional and renewed every year.
#'
#' @seealso [p4_prix_par_essence()], [p4_parametres()]
#' @examples
#' p4_prix_reference("privee")
#' p4_prix_reference("publique", categorie = "total")
#' @md
#' @export
p4_prix_reference <- function(foret = c("privee", "publique"), categorie = NULL) {
  foret <- match.arg(foret, several.ok = TRUE)
  d <- .p4_lire_csv("p4_prix_reference.csv")
  d$prix_eur_m3 <- as.numeric(d$prix_eur_m3)
  d$annee_prix <- as.integer(d$annee_prix)
  d$volume_unitaire_m3 <- as.numeric(d$volume_unitaire_m3)
  d <- d[d$foret %in% foret, , drop = FALSE]
  if (!is.null(categorie)) d <- d[d$categorie %in% categorie, , drop = FALSE]
  rownames(d) <- NULL
  d
}

#' Named price vector for the P4 parameters
#'
#' Turns [p4_prix_reference()] into a named numeric vector that can feed
#' `prix$par_essence` of [p4_parametres()], keyed by the species codes that P4
#' receives in its `species_field` (the four-letter codes of
#' [indicateur_p1_volume()], such as `"QUPE"` or `"FASY"`, which
#' [enrich_parcels_bdforet()] fills from BD Foret).
#'
#' The correspondence between the keys of the source and these codes is the
#' file `inst/extdata/p4_prix_essences.csv`, with the ESPAR code of the IFN as
#' pivot. A source species may stand for several codes (oak gives `"QURO"` and
#' `"QUPE"`). It is `"exacte"` when the two nomenclatures name the same taxon,
#' `"approchee"` otherwise: the Laricio pine price goes to `"PINI"`, which is
#' the Austrian black pine (decision of Pascal, 2026-11-29: the price applies to
#' pines). Approximate correspondences are kept by default; `approchee = FALSE`
#' drops them. Species with no code (Sitka spruce), aggregates
#' ("toutes_essences", "taillis_feuillus") and species absent from the source
#' (larch) give no entry: they stay unpriced, never filled.
#'
#' The caller chooses the category: by default `"moyenne"` for private forest
#' and `"total"` for public forest.
#'
#' @param foret `"privee"` or `"publique"`.
#' @param categorie Category to keep; `NULL` for the default of `foret`.
#' @param approchee If `TRUE` (default), keep the approximate correspondences
#'   (Laricio pine to `"PINI"`).
#'
#' @return A named numeric vector (EUR per cubic metre), names being species
#'   codes.
#'
#' @section Lifecycle:
#' Experimental: the figures are provisional and renewed every year.
#'
#' @seealso [p4_prix_reference()], [p4_parametres()]
#' @examples
#' prix <- p4_prix_par_essence("privee")
#' p <- p4_parametres(surcharge = list(prix = list(provisoire = TRUE,
#'                                                 par_essence = as.list(prix))))
#' length(p$prix$par_essence)
#' @md
#' @export
p4_prix_par_essence <- function(foret = c("privee", "publique"),
                                categorie = NULL,
                                approchee = TRUE) {
  foret <- match.arg(foret)
  if (is.null(categorie)) categorie <- if (foret == "privee") "moyenne" else "total"
  if (!is.character(categorie) || length(categorie) != 1L || is.na(categorie)) {
    cli::cli_abort("{.arg categorie} must be a single string.")
  }
  d <- p4_prix_reference(foret, categorie)
  if (!nrow(d)) {
    dispo <- unique(p4_prix_reference(foret)$categorie)
    cli::cli_abort(c("No price of category {.val {categorie}} for {.val {foret}} forest.",
                     "i" = "Available: {.val {dispo}}."),
                   class = "nemeton_p4_prix_categorie_inconnue")
  }
  cor <- .p4_lire_csv("p4_prix_essences.csv")
  if (!isTRUE(approchee)) cor <- cor[cor$correspondance == "exacte", , drop = FALSE]
  m <- merge(d[, c("essence", "prix_eur_m3")], cor[, c("essence", "code_p4")],
             by = "essence")
  m <- m[order(m$essence, m$code_p4), , drop = FALSE]
  stats::setNames(m$prix_eur_m3, m$code_p4)
}
