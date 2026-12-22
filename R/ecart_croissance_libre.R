# ecart_croissance_libre.R -- une parcelle comparee a la meme parcelle en
# croissance libre (mission 330, etude 322 de nemetonplateforme, option B)
# -----------------------------------------------------------------------------
# Reference = production biologique en volume de la SER (ifn_production_reference,
# attribut "pv", groupe "tous"). Elle est BRUTE (mortalite non retiree) : le
# coeur n'embarque aucune mortalite par SER en m3/ha/an (ifn_mortalite() donne
# des taux par essence, calcules depuis l'IFN brut). Aucun nouveau calcul IFN.
# Comparaison, pas preuve : jamais de libelle causal.

# Vecteur de longueur 1 ou n, recycle a n ; toute autre longueur est une erreur.
.ecl_recycler <- function(x, n, nom) {
  if (length(x) == n) return(x)
  if (length(x) == 1L) return(rep(x, n))
  cli::cli_abort("{.arg {nom}} must have length 1 or {n}, not {length(x)}.",
                 class = "nemeton_ecart_croissance_libre_entree")
}

.ecl_nombre <- function(x, n, nom) {
  if (!is.numeric(x) && !all(is.na(x))) {
    cli::cli_abort("{.arg {nom}} must be numeric.",
                   class = "nemeton_ecart_croissance_libre_entree")
  }
  x <- as.numeric(.ecl_recycler(x, n, nom))
  if (any(x < 0 | is.infinite(x), na.rm = TRUE)) {
    cli::cli_abort("{.arg {nom}} must be finite and not negative.",
                   class = "nemeton_ecart_croissance_libre_entree")
  }
  x
}

#' Compare a stand with the same stand left to grow freely
#'
#' @description
#' Sets what a stand gained in standing volume between two inventories against
#' what it would have gained **in free growth** (no felling at all), taken as
#' the IFN biological volume production of its sylvoecoregion
#' ([ifn_production_reference()], `attribut = "pv"`, `groupe = "tous"`, mean of
#' the 5 most recent campaigns, same SER / GRECO / national cascade and same
#' `min_plac`). One row per stand (UGF).
#'
#' **This is a comparison, not a proof.** The gap (`observed change - free
#' growth`, negative when the stand stored less than the reference) mixes
#' fellings, mortality, hazards, differences of site and of measurement; it
#' does not separate them.
#'
#' **The reference is gross**, hence an **upper bound** of free growth: natural
#' mortality is not removed from the IFN production, and the package bundles no
#' mortality per sylvoecoregion in m3/ha/yr.
#'
#' Only the whole stand (`"tous"`) is compared: the broadleaf and conifer rows
#' of [ifn_production_ser()] are contributions per hectare of the whole forest,
#' not stand figures. The IFN reference is not a group of control plots, so no
#' minimum of 10 plots applies here. Its campaigns are not aligned on
#' `date_t0` / `date_t1`: read `campagnes`.
#'
#' @param volume_t0,volume_t1 Standing volume at the two inventories, m3/ha, or
#'   m3 when `surface_ha` is given. Numeric, one value per stand. Both
#'   inventories must be comparable (same method, same volume equations).
#' @param date_t0,date_t1 Inventory dates (`Date` or `"YYYY-MM-DD"`).
#' @param ser SER code of each stand (e.g. `"C20"`); `NA` when unknown.
#' @param prelevements Volume harvested between the two dates (total over the
#'   period, not per year), same unit as the volumes. `NA` (default) means
#'   **unknown**, which is not `0` (nothing harvested).
#' @param surface_ha `NULL` (default) when volumes are in m3/ha, else the area
#'   of each stand, which divides the volumes and the harvest.
#' @param id_ugf Stand identifiers. Default: `seq_along`.
#'
#' Arguments of length 1 are recycled to the number of stands.
#'
#' @return A data.frame, one row per stand: `id_ugf`, `ser`, `date_t0`,
#'   `date_t1`, `duree_ans` (days / 365.25), `variation_m3_ha_an` (observed
#'   change), `prelevements_m3_ha_an`, `croissance_observee_m3_ha_an` (change +
#'   harvest, `NA` when the harvest is unknown), `croissance_libre_m3_ha_an`
#'   with `croissance_libre_bas` / `_haut` (+/- 1.96 sqrt(mse)),
#'   `reference_type` (always `"brute"`), `niveau_utilise`, `nature`,
#'   `campagnes`, `ecart_m3_ha_an` (observed change - free growth) with
#'   `ecart_bas` / `ecart_haut` (uncertainty of the **reference only**, not of
#'   the stand inventories), `statut` and `message` (French or English, see
#'   [nemeton_set_language()]).
#'
#'   `statut`, first that applies:
#'   * `"donnees_manquantes"`: a volume, a date or a needed area is missing
#'     (or the area is 0);
#'   * `"periode_trop_courte"`: `date_t1` is before the first anniversary of
#'     `date_t0` (less than one growing season can be read); observed rates and
#'     gap are `NA`;
#'   * `"ser_inconnue"`: `ser` is `NA` or not a code of the IFN production
#'     table; the reference falls back to the GRECO or the national figure;
#'   * `"indicatif"`: synthetic reference, or GRECO / national fallback;
#'   * `"ok"`.
#'
#' @section Lifecycle:
#' Experimental.
#'
#' @seealso [ifn_production_reference()], [bilan_valeur_risque()].
#' @md
#' @export
#' @examples
#' ecart_croissance_libre(volume_t0 = 180, volume_t1 = 200,
#'                        date_t0 = "2019-03-01", date_t1 = "2024-03-01",
#'                        ser = "C20", prelevements = 30)
ecart_croissance_libre <- function(volume_t0, volume_t1, date_t0, date_t1, ser,
                                   prelevements = NA_real_, surface_ha = NULL,
                                   id_ugf = NULL) {
  n <- max(length(volume_t0), length(volume_t1), length(date_t0),
           length(date_t1), length(ser), length(prelevements),
           length(surface_ha), length(id_ugf))
  v0 <- .ecl_nombre(volume_t0, n, "volume_t0")
  v1 <- .ecl_nombre(volume_t1, n, "volume_t1")
  prel <- .ecl_nombre(prelevements, n, "prelevements")
  t0 <- .ecl_recycler(as.Date(date_t0), n, "date_t0")
  t1 <- .ecl_recycler(as.Date(date_t1), n, "date_t1")
  ser <- trimws(as.character(.ecl_recycler(ser, n, "ser")))
  ser[!nzchar(ser)] <- NA_character_
  id_ugf <- if (is.null(id_ugf)) seq_len(n) else .ecl_recycler(id_ugf, n, "id_ugf")
  surf <- if (is.null(surface_ha)) rep(1, n) else
    .ecl_nombre(surface_ha, n, "surface_ha")
  surf[surf %in% 0] <- NA_real_

  manque <- is.na(v0) | is.na(v1) | is.na(t0) | is.na(t1) | is.na(surf)
  # Anniversaire calendaire : 365 jours d'une annee commune font bien un an.
  courte <- vapply(seq_len(n), function(i) {
    !is.na(t0[i]) && !is.na(t1[i]) &&
      t1[i] < seq(t0[i], by = "1 year", length.out = 2L)[2L]
  }, logical(1))
  duree <- as.numeric(t1 - t0) / 365.25
  d <- ifelse(courte, NA_real_, duree)

  codes <- .ifn_prod_table()$ser
  ser_connue <- !is.na(ser) & ser %in% codes[!is.na(codes)]
  refs <- lapply(seq_len(n), function(i) {
    ifn_production_reference(if (is.na(ser[i])) NULL else ser[i],
                             attribut = "pv", groupe = "tous")
  })
  champ <- function(nom, type) vapply(refs, function(r) r[[nom]], type)
  libre <- champ("valeur", numeric(1))
  demi <- 1.96 * sqrt(champ("mse", numeric(1)))
  niveau <- champ("niveau_utilise", character(1))
  nature <- champ("nature", character(1))

  variation <- (v1 - v0) / surf / d
  prel_an <- prel / surf / d
  ecart <- variation - libre

  statut <- ifelse(manque | is.na(libre), "donnees_manquantes",
            ifelse(courte, "periode_trop_courte",
            ifelse(!ser_connue, "ser_inconnue",
            ifelse(niveau != "ser" | grepl("synthetique", nature, fixed = TRUE),
                   "indicatif", "ok"))))

  message <- vapply(seq_len(n), function(i) {
    paste(c(msg(paste0("ecl_", statut[i])),
            if (!is.na(niveau[i]) && niveau[i] != "ser") {
              msg(paste0("ecl_repli_", niveau[i]))
            },
            msg("ecl_brute"), msg("ecl_comparaison")),
          collapse = " ")
  }, character(1))

  data.frame(
    id_ugf = id_ugf, ser = ser, date_t0 = t0, date_t1 = t1, duree_ans = duree,
    variation_m3_ha_an = variation, prelevements_m3_ha_an = prel_an,
    croissance_observee_m3_ha_an = variation + prel_an,
    croissance_libre_m3_ha_an = libre, croissance_libre_bas = libre - demi,
    croissance_libre_haut = libre + demi, reference_type = rep("brute", n),
    niveau_utilise = niveau, nature = nature,
    campagnes = champ("campagnes", character(1)),
    ecart_m3_ha_an = ecart, ecart_bas = ecart - demi, ecart_haut = ecart + demi,
    statut = statut, message = message, stringsAsFactors = FALSE
  )
}
