# Spec 076 lot 3 : temps de rotation par bloc d'UGF (mission 327). Fonction pure : elle regroupe les UGF
# et agrege les resultats de temps_rotation_capital() ; elle ne recalcule rien et ne lit pas CarHab.

# Les six temps d'un resultat de temps_rotation_capital(), dans l'ordre de sortie.
.vr_blocs_temps <- c("vol_brut", "vol_net_fond", "vol_net_risque", "val_reference", "val_mesure", "val_net")

# Une borne (bas / central / haut) d'un temps nomme, depuis un resultat de temps_rotation_capital().
.vr_blocs_lire <- function(res, temps) {
  parts <- strsplit(temps, "_", fixed = TRUE)[[1L]]
  grp <- if (parts[[1L]] == "vol") "vol" else "val"
  nom <- paste(parts[-1L], collapse = "_")
  b <- tryCatch(res[[grp]][[nom]], error = function(e) NULL)
  if (is.null(b) || !is.list(b)) return(c(bas = NA_real_, central = NA_real_, haut = NA_real_))
  v <- vapply(c("bas", "central", "haut"), function(k) {
    x <- suppressWarnings(as.numeric(b[[k]])); if (length(x) != 1L || !is.finite(x) || x <= 0) NA_real_ else x
  }, numeric(1))
  # une borne manquante invalide le temps entier (jamais de fourchette a trous)
  if (anyNA(v)) v[] <- NA_real_
  v
}

#' Capital rotation time by block of UGF (spec 076, lot 3)
#'
#' Groups UGF into **blocks** (UGF sharing the same hazards) and returns the
#' capital rotation time of each block, from the per-UGF results of
#' [temps_rotation_capital()]. Nothing is recomputed: neither
#' [temps_rotation_capital()] nor [simulation_rotation()] change.
#'
#' **Block** = same main species **and** same stand type (a cross, not one or the
#' other). When the stand type is missing (`NA` or empty), the UGF takes its
#' **CarHab class** instead, and the output says so (`type_source = "carhab"`,
#' with a French or English remark by [msg()]); without type nor CarHab the block is
#' "species, unknown type" (`type_source = "inconnu"`). A missing species gives separate "unknown species" blocks, crossed by type like the others (never attached silently to another species). A CarHab
#' class that spells like a real stand type stays in its own block (different
#' `type_source`). This function does not read CarHab: the class comes as a column of
#' `ugf`.
#'
#' **Aggregation: area-weighted mean of the times** (as the regret in EUR/ha,
#' D113), for each of the six times (`vol_brut`, `vol_net_fond`, `vol_net_risque`,
#' `val_reference`, `val_mesure`, `val_net`) and each bound (`bas`, `central`,
#' `haut`). The ratio of sums (capital / flow) is the other possible reading, but
#' it needs the capital and the flow of each UGF, which `temps_rotation_capital()`
#' does not return (only the time and its bounds); the weighted mean uses what the
#' results hold, and is exact for a one-UGF block. It is a choice of meaning, not
#' a neutral one: a block mixing a very short and a very long time is not the
#' time of its summed capital. **Limit**: a block mixing a 20-year and an 80-year time gives 50, not the time of its summed capital. A UGF whose time is `NA` (or failed, or has no
#' positive surface) does not enter the mean; the block gives the number of UGF
#' counted over the total and the covered surface; `raison` lists `ugf_exclues` and the union of the `indicatif_raisons` of the counted UGF. The status is `indicatif` when
#' any UGF of the block is, or when a UGF was left out. `rotations` named: the names must match `id_ugf` exactly (error `nemeton_vr_rotation_blocs` otherwise); unnamed: paired by position.
#'
#' @param ugf Data frame, one row per UGF. Expected columns: `id_ugf` (optional,
#'   row number otherwise), `essence` (main species), `type_peuplement` (stand
#'   type), `carhab` (CarHab class, optional), `surface_ha` (area, weights).
#' @param rotations List of [temps_rotation_capital()] results, one per row of
#'   `ugf` and in the same order; or named by `id_ugf`. An element that is not a
#'   result (for example a `try-error` or `NULL`) counts as a failed UGF.
#' @return A list: `blocs` (one row per block: `cle_bloc` (neutral unique key, language-free, links `rotation` to `blocs`), `bloc` (readable unique label, CarHab origin shown), `essence`, `type`,
#'   `type_source` ("type", "carhab" or "inconnu"), `remarque`, `n_ugf`, `surface_ha`,
#'   `ugf`) and `rotation` (one row per block and time: `cle_bloc`, `bloc`, `temps`, `bas`,
#'   `central`, `haut`, `n_comptees`, `n_ugf`, `surface_couverte_ha`,
#'   `surface_ha`, `statut`, `raison`).
#' @export
temps_rotation_blocs <- function(ugf, rotations) {
  if (!is.data.frame(ugf)) {
    cli::cli_abort("{.arg ugf} must be a data frame.", class = "nemeton_vr_rotation_blocs")
  }
  n <- nrow(ugf)
  if (!is.list(rotations) || length(rotations) != n) {
    cli::cli_abort("{.arg rotations} must be a list with one result per row of {.arg ugf}.",
                   class = "nemeton_vr_rotation_blocs")
  }
  ids <- if ("id_ugf" %in% names(ugf)) as.character(ugf$id_ugf) else as.character(seq_len(n))
  if (!is.null(names(rotations))) {
    nm <- names(rotations)
    if (anyNA(nm) || any(!nzchar(nm)) || anyDuplicated(nm) || !setequal(nm, ids) || anyDuplicated(ids)) {
      cli::cli_abort("Names of {.arg rotations} must match {.field id_ugf} exactly (no partial or positional pairing).",
                     class = "nemeton_vr_rotation_blocs")
    }
    rotations <- rotations[ids]
  }
  vide <- function(x) is.na(x) | !nzchar(trimws(as.character(x)))
  col <- function(nom) if (nom %in% names(ugf)) as.character(ugf[[nom]]) else rep(NA_character_, n)
  ess <- trimws(col("essence")); typ <- trimws(col("type_peuplement")); car <- trimws(col("carhab"))
  surf <- if ("surface_ha" %in% names(ugf)) suppressWarnings(as.numeric(ugf$surface_ha)) else rep(NA_real_, n)

  ess_u <- ifelse(vide(ess), NA_character_, ess)
  src <- ifelse(!vide(typ), "type", ifelse(!vide(car), "carhab", "inconnu"))
  typ_u <- ifelse(src == "type", typ, ifelse(src == "carhab", car, NA_character_))
  # cle neutre et unique (independante de la langue) : separe les blocs et relie `rotation` a `blocs`
  cle <- paste(ifelse(is.na(ess_u), "<essence_inconnue>", ess_u), src, ifelse(is.na(typ_u), "<type_inconnu>", typ_u), sep = "|")
  lib_e <- ifelse(is.na(ess_u), msg("vr_blocs_essence_inconnue"), ess_u)
  lib_t <- ifelse(is.na(typ_u), msg("vr_blocs_type_inconnu"),
                  ifelse(src == "carhab", paste(typ_u, msg("vr_blocs_suffixe_carhab")), typ_u))
  bloc <- paste(lib_e, lib_t, sep = " | ")
  ordre <- unique(cle)
  lib_unique <- make.unique(bloc[match(ordre, cle)], sep = " #")   # jamais deux blocs au meme libelle
  names(lib_unique) <- ordre

  blocs <- list(); rot <- list()
  for (k in ordre) {
    i <- which(cle == k)
    i1 <- i[[1L]]
    s <- src[i1]
    remarque <- switch(s, type = NA_character_, carhab = msg("vr_blocs_type_carhab"), inconnu = msg("vr_blocs_type_sans_carhab"))
    if (is.na(ess_u[i1])) remarque <- paste(stats::na.omit(c(msg("vr_blocs_essence_remarque"), remarque)), collapse = " ")
    stot <- sum(surf[i], na.rm = TRUE)
    blocs[[length(blocs) + 1L]] <- data.frame(
      cle_bloc = k, bloc = lib_unique[[k]], essence = ess_u[i1], type = typ_u[i1], type_source = s, remarque = remarque,
      n_ugf = length(i), surface_ha = stot, stringsAsFactors = FALSE)
    blocs[[length(blocs)]]$ugf <- list(ids[i])
    for (tn in .vr_blocs_temps) {
      v <- t(vapply(i, function(j) {
        r <- rotations[[j]]
        if (!is.list(r)) c(bas = NA_real_, central = NA_real_, haut = NA_real_) else .vr_blocs_lire(r, tn)
      }, numeric(3)))
      ok <- !is.na(v[, "central"]) & !is.na(surf[i]) & surf[i] > 0
      w <- surf[i][ok]
      moy <- function(b) if (any(ok)) sum(w * v[ok, b]) / sum(w) else NA_real_
      indic <- any(vapply(i[ok], function(j) !identical(rotations[[j]]$statut, "complet"), logical(1)))
      raisons <- unique(unlist(lapply(i[ok], function(j) as.character(rotations[[j]]$indicatif_raisons))))
      excl <- if (!any(ok)) "aucune_ugf_comptee" else if (sum(ok) < length(i)) "ugf_exclues" else NULL
      raison <- c(excl, raisons)
      rot[[length(rot) + 1L]] <- data.frame(
        cle_bloc = k, bloc = lib_unique[[k]], temps = tn, bas = moy("bas"), central = moy("central"), haut = moy("haut"),
        n_comptees = sum(ok), n_ugf = length(i), surface_couverte_ha = sum(w), surface_ha = stot,
        statut = if (any(ok) && !indic && sum(ok) == length(i)) "complet" else "indicatif",
        raison = if (length(raison)) paste(raison, collapse = "; ") else NA_character_, stringsAsFactors = FALSE)
    }
  }
  list(blocs = do.call(rbind, blocs), rotation = do.call(rbind, rot))
}
