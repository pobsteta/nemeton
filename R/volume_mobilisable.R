# volume_mobilisable.R — couplage P1 -> volume_champ desserte (spec 040)
# ----------------------------------------------------------------------
# Jointure entre l'indicateur P1 (volume sur pied, m3/ha) et la colonne de
# volume attendue par les moteurs de desserte de `foretaccess`. Aucun calcul
# de volume ici : indicateur_p1_volume() en reste le seul propriétaire.
#
# Deux consommateurs en aval, de sémantique OPPOSÉE (spec 040 §3) :
#   - calculer_flux()   répartit le volume sur les points sources -> total m3 ;
#   - reseau_desserte() le rasterise par cellule            -> densité m3/ha.
# D'où `unite` : servir la mauvaise unité donne un résultat faux sans erreur.
#
# Jalon « taux saisi » (2026-07-22) : seules les voies scalaire et vecteur sont
# livrées. Le mode table IFN x SER (D4) est différé — cf. spec 040 §5.a et §11.

#' Mobilisable timber volume for road-network sizing
#'
#' @description
#' Turns the P1 standing-volume indicator into the volume column expected by
#' the `foretaccess` road-network engines, applying a harvest rate over a
#' planning horizon and converting to the unit the downstream consumer needs.
#'
#' No volume is computed here: [indicateur_p1_volume()] remains the single
#' owner of the IFN tarif. This function only converts and weights.
#'
#' @section Choosing `unite`:
#' The two `foretaccess` consumers of `volume_champ` expect **opposite**
#' semantics, and neither raises an error on the wrong one:
#' \itemize{
#'   \item `calculer_flux()` splits the parcel volume across its source points
#'     and accumulates it down the network — it expects a **total in m3**
#'     (`unite = "m3_total"`);
#'   \item `reseau_desserte()` / `optimiser_reseau()` rasterise the column onto
#'     the grid, one value per cell — they expect a **density in m3/ha**
#'     (`unite = "m3_ha"`). A total there would be counted once per cell,
#'     mechanically over-weighting large parcels.
#' }
#'
#' @section Harvest rate:
#' `taux_prelevement` is a **yearly flux** in m3/ha/year, not a fraction, so
#' `horizon_ans` is required with it: `volume = taux x horizon_ans`, capped by
#' the standing volume P1 (which also carries the `NA` of an uninventoried
#' parcel). Before 0.208.0 the rate was multiplied by P1 as well, mixing a stock
#' and a flux.
#' A harvest rate describes what **has been** removed, not what **should** be;
#' sizing a road network on it assumes management carries on unchanged.
#'
#' `taux_prelevement = NULL` resolves the rate from the IFN species x
#' sylvoecoregion table ([ifn_taux_prelevement()]), which requires `espar_field`
#' on `units` — the IFN species code. The level actually used (SER, GRECO or
#' national) is reported through the `niveau_prelevement` attribute of the
#' returned object, never silently.
#'
#' @section Rate mode (`taux_mode`):
#' The species table rate is the removal of the species **per hectare of the
#' whole forest of the mesh, all species together** (see
#' [ifn_prelevement_essence_ser()]). It is therefore a *share* of the mean
#' removal. Two modes, chosen with `taux_mode`:
#' \itemize{
#'   \item `"essence"` (default, unchanged): one rate per species. Use it for
#'     units described **species by species, whose volumes add up** (the shares
#'     then sum to the domain removal).
#'   \item `"domaine"`: the mean removal of the domain,
#'     `ifn_production_reference(ser, "prel_vidange", "tous", n_campagnes = 10)`
#'     (about 3.3 m3/ha/year nationally), with the same SER -> GRECO -> national
#'     fallback. Use it for units carrying **a single species or a generic
#'     label** (BD Foret "Feuillus", "Coniferes", "Mixte", `BROADLEAF_GENUS`,
#'     `CONIFER_GENUS`): applying a species share to a whole single-species unit
#'     under-estimates it by about one order of magnitude (1 ha of beech over 10
#'     years: about 2.5 m3 in `"essence"` mode, about 33 m3 in `"domaine"` mode).
#'     No species column is needed; the species is not used. The mean is taken
#'     over the ten most recent campaigns (2015-2024, the mean of the campaigns
#'     2015 onwards, as in the brief that motivated the mode), not the five of
#'     [ifn_production_reference()]: the series jumps in 2015, so five campaigns
#'     give 3.47 against 3.30 m3/ha/year nationally. `min_plac` counts here the
#'     plots summed over the campaigns of the direct estimates of
#'     [ifn_production_reference()] (a SER or GRECO level below it is skipped).
#' }
#' Both modes report the level reached in the `niveau_prelevement` attribute.
#' `taux_mode` is ignored when `taux_prelevement` is supplied.
#'
#' @param units An `sf` object carrying the P1 column.
#' @param volume_col Name of the standing-volume column, in m3/ha, as produced
#'   by [indicateur_p1_volume()]. Default `"P1"`.
#' @param unite Output unit: `"m3_total"` (default, for `calculer_flux()`) or
#'   `"m3_ha"` (for `reseau_desserte()` / `optimiser_reseau()`).
#' @param taux_prelevement Harvest rate in m3/ha/year: a single number applied
#'   to every unit, or a numeric vector of `nrow(units)`. `NULL` (default)
#'   resolves it per unit from the IFN table via [ifn_taux_prelevement()],
#'   which then requires `espar_field`.
#' @param espar_field Name of the species column, used only when
#'   `taux_prelevement` is `NULL`. Any of the project's nomenclatures is
#'   accepted — IFN `espar`, four-letter P1 code, snake-case tolerance code or
#'   Latin name — and resolved by [resoudre_espar()].
#' @param ser SER code for the units, a single string, used only when
#'   `taux_prelevement` is `NULL`. `NULL` falls back to national rates.
#' @param min_plac Minimum plots for an IFN mesh level to qualify, passed to
#'   [ifn_taux_prelevement()]. With `taux_mode = "domaine"`, the plots summed
#'   over the campaigns of the direct estimates, passed to
#'   [ifn_production_reference()].
#' @param horizon_ans Planning horizon in years. Required whenever
#'   `taux_prelevement` is supplied.
#' @param na_policy What to do with units whose volume is `NA` — typically the
#'   NDP 0 case, where P1 has neither field inventory nor CHM. `"na"` (default)
#'   propagates `NA` and warns; `"zero"` maps them to 0 (**paints an
#'   uninventoried parcel as "nothing to haul"**); `"error"` aborts.
#' @param p1_max_plausible Numeric (m3/ha) or `NULL`. Standing-volume ceiling
#'   above which the input P1 is almost certainly not a per-hectare volume —
#'   a wrong unit upstream, or an over-estimated synthetic inventory. Units
#'   over it trigger a `cli_warn` (never an abort: a very capitalised stand can
#'   genuinely approach it), so the silent-wrong-unit failure surfaces before
#'   the road typing runs on bad flux. Default `800`, the P1 normalisation
#'   ceiling; `NULL` disables the check. Typical French standing volume is
#'   100-400 m3/ha (see [indicateur_p1_volume()]).
#' @param column_name Name of the added column. Default `"volume_mobilisable"`.
#' @param taux_mode `"essence"` (default) or `"domaine"`, see the section
#'   "Rate mode". Only used when `taux_prelevement` is `NULL`. Appended last so
#'   that the existing signature is unchanged.
#'
#' @return `units` with the `column_name` column added.
#'
#' @section Lifecycle:
#' Stable: covered by the 1.0 API contract (spec 057).
#'
#' @seealso [indicateur_p1_volume()] for the volume itself.
#' @export
#' @examples
#' \dontrun{
#' units <- indicateur_p1_volume(units)
#'
#' # For calculer_flux(): a total in m3 over a 10-year horizon.
#' units <- volume_mobilisable(units, taux_prelevement = 4, horizon_ans = 10)
#'
#' # For reseau_desserte(): the same rate as a density.
#' units <- volume_mobilisable(units, unite = "m3_ha",
#'                             taux_prelevement = 4, horizon_ans = 10)
#' }
volume_mobilisable <- function(units,
                               volume_col = "P1",
                               unite = c("m3_total", "m3_ha"),
                               taux_prelevement = NULL,
                               horizon_ans = NULL,
                               espar_field = "espar",
                               ser = NULL,
                               min_plac = 30,
                               na_policy = c("na", "zero", "error"),
                               p1_max_plausible = 800,
                               column_name = "volume_mobilisable",
                               taux_mode = c("essence", "domaine")) {
  if (!inherits(units, "sf")) {
    cli::cli_abort("{.arg units} must be an sf object.")
  }
  unite <- match.arg(unite)
  na_policy <- match.arg(na_policy)
  taux_mode <- match.arg(taux_mode)

  if (!volume_col %in% names(units)) {
    cli::cli_abort(c(
      "Column {.val {volume_col}} not found in {.arg units}.",
      "i" = "Run {.fn indicateur_p1_volume} first, or set {.arg volume_col}."
    ))
  }

  # --- Taux de prélèvement -------------------------------------------
  # Mode table : résolution par essence via l'IFN, avec la cascade
  # SER -> GRECO -> national. Le niveau atteint est remonté en attribut.
  niveau_prelev <- NULL
  if (is.null(taux_prelevement) && identical(taux_mode, "domaine")) {
    # Mode domaine : prelevement moyen du domaine (toutes essences), meme
    # cascade SER -> GRECO -> national. 10 campagnes (2015-2024 : 3,30 m3/ha/an
    # au national) pour lisser le saut de 2015.
    if (!is.null(ser) && (length(ser) != 1L || is.na(ser))) {
      cli::cli_abort("{.arg ser} must be a single SER code, or NULL.")
    }
    ref <- ifn_production_reference(ser, attribut = "prel_vidange",
                                    groupe = "tous", n_campagnes = 10L,
                                    min_plac = min_plac)
    if (is.na(ref$valeur)) {
      cli::cli_warn("No IFN domain harvest rate reachable: rate left NA.")
    }
    taux_prelevement <- rep(ref$valeur, nrow(units))
    niveau_prelev <- rep(ref$niveau_utilise, nrow(units))
    taux_na <- is.na(taux_prelevement)
    taux_prelevement[taux_na] <- 0
  } else if (is.null(taux_prelevement)) {
    if (!espar_field %in% names(units)) {
      cli::cli_abort(c(
        "{.arg taux_prelevement} is NULL, so the IFN table is used.",
        "x" = "Species column {.val {espar_field}} not found in {.arg units}.",
        "i" = "Supply a rate directly, or add the column, or set \\
               {.arg espar_field}."
      ))
    }
    # Toute nomenclature du projet est acceptée (espar, code P1 à quatre
    # lettres, code tolérances, nom latin) : c'est le pont D9 qui ramène au
    # code IFN. Exiger l'espar rendait la fonction pénible à appeler depuis
    # des données d'UGF, qui portent rarement les codes de l'inventaire.
    esp <- resoudre_espar(as.character(units[[espar_field]]))
    if (all(is.na(esp))) {
      cli::cli_abort(c(
        "No unit has a resolvable IFN species code, so the species table has \\
         no rate to give.",
        "i" = "Generic labels (\"Feuillus\", \"Coniferes\", \"Mixte\", \\
               {.val BROADLEAF_GENUS}, {.val CONIFER_GENUS}) have no species \\
               rate by construction.",
        "i" = "Use {.code taux_mode = \"domaine\"} (mean removal of the \\
               domain), or supply {.arg taux_prelevement}."
      ))
    }
    ref <- ifn_taux_prelevement(unique(esp[!is.na(esp)]), ser = ser,
                                min_plac = min_plac)
    idx <- match(esp, ref$espar)
    taux_prelevement <- ref$taux_m3_ha_an[idx]
    niveau_prelev <- ref$niveau_utilise[idx]
    n_sans <- sum(is.na(taux_prelevement))
    if (n_sans > 0L) {
      n_generique <- sum(is.na(esp))
      cli::cli_warn(c(
        "{n_sans} unit{?s} with no IFN harvest rate (unknown species, or no \\
         mesh level reaching min_plac = {min_plac}): rate left NA.",
        "i" = if (n_generique > 0L)
          "{n_generique} unit{?s} ha{?s/ve} no resolvable IFN species code \\
           (generic label such as \"Feuillus\" or \"Coniferes\", or unknown): \\
           the species table has no rate for them. Use \\
           {.code taux_mode = \"domaine\"} to apply the domain mean removal."
      ))
    }
    # Les NA de taux doivent suivre la politique NA, pas faire échouer la
    # validation numérique ci-dessous.
    taux_na <- is.na(taux_prelevement)
    taux_prelevement[taux_na] <- 0
  } else {
    taux_na <- rep(FALSE, nrow(units))
  }
  if (!is.numeric(taux_prelevement) || anyNA(taux_prelevement)) {
    cli::cli_abort("{.arg taux_prelevement} must be numeric and free of NA.")
  }
  if (any(taux_prelevement < 0)) {
    cli::cli_abort("{.arg taux_prelevement} must be non-negative.")
  }
  n <- nrow(units)
  if (length(taux_prelevement) != 1L && length(taux_prelevement) != n) {
    cli::cli_abort(
      "{.arg taux_prelevement} must be length 1 or {n} (nrow of {.arg units}), \\
       not {length(taux_prelevement)}."
    )
  }

  # Un taux IFN est un flux annuel : sans horizon, la conversion n'a pas de
  # sens dimensionnel (spec 040 §5.a-2).
  if (is.null(horizon_ans)) {
    cli::cli_abort(c(
      "{.arg horizon_ans} is required with {.arg taux_prelevement}.",
      "i" = "The rate is a yearly flux (m3/ha/year), not a fraction: \\
             volume = rate x horizon, capped by P1."
    ))
  }
  if (!is.numeric(horizon_ans) || length(horizon_ans) != 1L ||
      is.na(horizon_ans) || horizon_ans <= 0) {
    cli::cli_abort("{.arg horizon_ans} must be a single positive number.")
  }

  # --- Volume sur pied ------------------------------------------------
  p1 <- as.numeric(units[[volume_col]])
  n_na <- sum(is.na(p1))
  if (n_na > 0L) {
    if (identical(na_policy, "error")) {
      cli::cli_abort(
        "{n_na} unit{?s} ha{?s/ve} a missing {.val {volume_col}} \\
         (na_policy = \"error\")."
      )
    }
    if (identical(na_policy, "zero")) {
      p1[is.na(p1)] <- 0
      cli::cli_warn(
        "{n_na} unit{?s} with missing {.val {volume_col}} mapped to 0 \\
         (na_policy = \"zero\"): they will read as \"nothing to haul\"."
      )
    } else {
      cli::cli_warn(
        "{n_na} unit{?s} with missing {.val {volume_col}}: \\
         {.val {column_name}} stays NA there (na_policy = \"na\")."
      )
    }
  }

  # --- Garde-fou d'unité (spec 040, brief P1 2026-07-24) --------------
  # P1 est un volume sur pied en m3/ha (typique 100-400, plafond de
  # normalisation 800). Une valeur au-dessus trahit presque toujours une
  # mauvaise unité en amont ou un inventaire synthétique surestimé : servie
  # telle quelle à calculer_flux(), elle fausse le typage de desserte sans
  # aucune erreur. On alerte — jamais abort : un peuplement très capitalisé
  # peut frôler le plafond légitimement.
  if (!is.null(p1_max_plausible)) {
    if (!is.numeric(p1_max_plausible) || length(p1_max_plausible) != 1L ||
        is.na(p1_max_plausible) || p1_max_plausible <= 0) {
      cli::cli_abort("{.arg p1_max_plausible} must be a single positive number \\
                      or NULL.")
    }
    hors <- is.finite(p1) & p1 > p1_max_plausible
    n_hors <- sum(hors)
    if (n_hors > 0L) {
      cli::cli_warn(c(
        "!" = "{n_hors} unit{?s} with {.val {volume_col}} above \\
               {p1_max_plausible} m3/ha (max {round(max(p1[hors]), 1)}, \\
               median {round(stats::median(p1[hors]), 1)}).",
        "i" = "P1 is a standing volume in m3/ha (typical 100-400). Values this \\
               high usually mean a wrong unit or an over-estimated inventory \\
               upstream; the road typing would run on inflated flux."
      ))
    }
  }

  # Densité mobilisable, m3/ha sur l'horizon : un flux annuel (m3/ha/an)
  # cumulé sur l'horizon, plafonné par le volume sur pied P1. Avant 0.208.0 le
  # code multipliait P1 (un stock) par le taux (un flux) : avec P1 = 200 et
  # 2,84 m3/ha/an sur 10 ans, 5 680 « m3/ha » au lieu de 28,4 (audit 1.0).
  # P1 reste le garde-fou : NA (parcelle non inventoriée) ou 0 selon
  # na_policy, et plafond de ce qui peut sortir de la parcelle.
  vol_ha <- pmin(taux_prelevement * horizon_ans, p1)

  vol_ha[taux_na] <- NA_real_

  if (identical(unite, "m3_ha")) {
    units[[column_name]] <- vol_ha
    if (!is.null(niveau_prelev)) attr(units, "niveau_prelevement") <- niveau_prelev
    return(units)
  }

  # --- Passage au total : surface en hectares -------------------------
  # st_area exige une géométrie projetée ; en CRS géographique elle repose sur
  # une géodésique — refuser plutôt que rendre des hectares silencieusement
  # douteux.
  crs <- sf::st_crs(units)
  if (is.na(crs)) {
    cli::cli_abort(c(
      "{.arg units} has no CRS; cannot compute areas for {.val m3_total}.",
      "i" = "Set a projected CRS, or use unite = \"m3_ha\"."
    ))
  }
  if (isTRUE(sf::st_is_longlat(units))) {
    cli::cli_abort(c(
      "{.arg units} is in a geographic CRS; areas would not be in metres.",
      "i" = "Project to a metric CRS (e.g. EPSG:2154), or use \\
             unite = \"m3_ha\"."
    ))
  }
  aire_ha <- as.numeric(sf::st_area(units)) / 1e4

  units[[column_name]] <- vol_ha * aire_ha
  if (!is.null(niveau_prelev)) attr(units, "niveau_prelevement") <- niveau_prelev
  units
}
