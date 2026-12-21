# Spec 076 lot 4 (mission 259) : simulation_rotation() -- simulation reproductible des aleas sur la sortie de
# risque_valeur() (lot 3). Foret entiere, aleas independants, T_i interpole, censure rendue.
# Les parametres viennent de vr_scenarios_parametres.yml (lecteur .vr_scenarios_parametres()), rien n'est duplique.

#' Wilson score interval of a proportion (internal)
#'
#' @param x Number of successes.
#' @param n Number of trials.
#' @param conf Confidence level.
#' @return `c(bas, haut)`.
#' @keywords internal
#' @noRd
.vr_wilson <- function(x, n, conf = 0.95) {
  z <- stats::qnorm(1 - (1 - conf) / 2)
  p <- x / n
  den <- 1 + z^2 / n
  centre <- (p + z^2 / (2 * n)) / den
  demi <- z * sqrt(p * (1 - p) / n + z^2 / (4 * n^2)) / den
  c(bas = max(0, centre - demi), haut = min(1, centre + demi))
}

# Quantile type 1 (statistique d'ordre x_(ceil(n q))) d'un vecteur TRIE, intervalle par rangs exacts qbinom.
# Un quantile dont l'intervalle touche la censure (Inf) est libelle « > H ».
.vr_quantile_t1 <- function(Ts, q, H) {
  n <- length(Ts)
  r <- min(n, max(1L, ceiling(n * q - 1e-9)))
  j <- max(1L, stats::qbinom(0.025, n, q))
  k <- min(n, stats::qbinom(0.975, n, q) + 1L)
  v <- Ts[r]; hi <- Ts[k]
  list(q = q, valeur = v, ic_bas = Ts[j], ic_haut = hi,
       libelle = if (is.infinite(hi) || is.infinite(v)) paste0("> ", format(H)) else "")
}

# Matrice n x aleas depuis la sortie du lot 3 (vecteur nomme pour une UGF, matrice sinon).
.vr_sim_mat <- function(x, n, aleas) {
  m <- if (is.matrix(x)) x else matrix(as.numeric(x), nrow = 1L, dimnames = list(NULL, names(x)))
  m[, aleas, drop = FALSE]
}

# Resume statistique d'un jeu de T (vecteur, Inf = censure) et de N (sinistres systemiques avant T_i).
.vr_sim_resume <- function(Tv, Ns, H, seuil, quantiles, tranche, queue) {
  n <- length(Tv)
  Ts <- sort(Tv)
  qs <- do.call(rbind, lapply(quantiles, function(q) as.data.frame(.vr_quantile_t1(Ts, q, H), stringsAsFactors = FALSE)))
  tp <- .vr_quantile_t1(Ts, 1 - seuil, H)
  fin <- is.finite(Tv)
  moyenne <- list(valeur = if (any(fin)) mean(Tv[fin]) else NA_real_,
                  erreur = if (sum(fin) > 1L) stats::sd(Tv[fin]) / sqrt(sum(fin)) else NA_real_,
                  n_finis = sum(fin))
  sans <- sum(Ns == 0L)
  w <- .vr_wilson(sans, n)
  g <- pmin(Ns, 3L)
  par_n <- data.frame(n_sinistres = 0:3, libelle = c("0", "1", "2", "3 et plus"),
                      part = vapply(0:3, function(i) mean(g == i), numeric(1)),
                      mediane = vapply(0:3, function(i) {
                        x <- sort(Tv[g == i]); if (length(x)) x[max(1L, ceiling(length(x) / 2 - 1e-9))] else NA_real_
                      }, numeric(1)), stringsAsFactors = FALSE)
  bi <- seq(0, queue, by = tranche)
  bs <- c(bi[-1L], Inf)
  cnt <- tabulate(findInterval(Tv, bi), nbins = length(bi))
  histo <- data.frame(borne_inf = bi, borne_sup = bs,
                      libelle = c(sprintf("[%g ; %g)", bi[-length(bi)], bs[-length(bs)]),
                                  sprintf("%g ans et plus", queue)),
                      n = cnt, stringsAsFactors = FALSE)
  list(T = Tv, N_systemique = Ns, mediane = .vr_quantile_t1(Ts, 0.5, H)$valeur, moyenne = moyenne,
       quantiles = qs, T_prudence = tp[c("valeur", "ic_bas", "ic_haut", "libelle")],
       part_sans_sinistre_systemique = list(valeur = sans / n, ic_bas = w[["bas"]], ic_haut = w[["haut"]]),
       par_nombre_sinistres = par_n, part_censuree = mean(!fin), histogramme = histo)
}

# Aleas enchaines (mission 325) : tirage de la cible annee par annee. P(cible, t) = min(1, P x mult_p) quand, dans la
# fenetre d'une source (annees e + decalage a e + decalage + duree - 1 apres un sinistre en e), la source a frappe ;
# sinon P. Une source qui est la cible elle-meme ne peut agir qu'apres l'annee du sinistre (decalage au moins 1).
# `U` : uniformes deja tirees (B x H) ; `h` : sinistres des autres aleas systemiques ; `enc$sources` : liste nommee
# de (mult_p, duree_ans, decalage_ans). Avec mult_p = 1 partout, le resultat est celui de `U < pa`.
.vr_sim_cible_enchainee <- function(U, pa, h, enc) {
  B <- nrow(U); H <- ncol(U)
  hit <- matrix(FALSE, B, H)
  for (t in seq_len(H)) {
    m <- rep(1, B)
    for (s in names(enc$sources)) {
      cs <- enc$sources[[s]]
      dec <- if (identical(s, enc$cible)) max(1L, cs$decalage_ans) else cs$decalage_ans
      lo <- max(1L, t - dec - cs$duree_ans + 1L); hi <- t - dec
      if (hi < lo) next
      src <- if (identical(s, enc$cible)) hit else h[[s]]
      if (is.null(src)) next
      act <- rowSums(src[, lo:hi, drop = FALSE]) > 0
      m[act] <- pmax(m[act], cs$mult_p)
    }
    hit[, t] <- U[, t] < pmin(1, pa * m)
  }
  hit
}

# Une simulation : graine fixee, blocs de 1 000 histoires, tous les tirages par runif() compares a P (donc le
# flux est le meme quelles que soient P et d : fourchette a graine commune, volume et valeur memes sinistres).
# ent : Ku, Gnet, d, port, draw (aleas tires), wP (poids de la P systemique, par defaut Ku : pour la passe en volume,
# le capital en VALEUR, afin que les sinistres systemiques tires soient les memes qu'en valeur) ; P : matrice UGF x aleas.
.vr_sim_run <- function(ent, P, n, H, graine, bloc = 1000L) {
  set.seed(graine, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
  Ku <- ent$Ku; K <- sum(Ku); nu <- length(Ku)
  Tv <- numeric(n); Ns <- integer(n); Nh <- integer(n)     # Nh : sinistres systemiques sur tout l'horizon (controle)
  s1 <- s2 <- 0; mx <- 0
  wP <- if (is.null(ent$wP)) Ku else ent$wP
  syst <- ent$draw[ent$port[ent$draw] == "systemique"]
  for (debut in seq.int(1L, n, by = bloc)) {
    B <- min(bloc, n - debut + 1L)
    hs <- if (is.null(ent$enchainement) || !(ent$enchainement$cible %in% syst)) {
      lapply(stats::setNames(syst, syst), function(a) {
        pa <- sum(P[, a] * wP) / sum(wP)                         # une seule P : systemique (ponderee par le capital en valeur)
        matrix(stats::runif(B * H) < pa, B, H)
      })
    } else {
      # scenario « aleas enchaines » : memes runif, dans le meme ordre ; seul le seuil de la cible varie avec l'annee
      Us <- lapply(stats::setNames(syst, syst), function(a) matrix(stats::runif(B * H), B, H))
      pas <- vapply(syst, function(a) sum(P[, a] * wP) / sum(wP), numeric(1))
      names(pas) <- syst
      h <- lapply(stats::setNames(setdiff(syst, ent$enchainement$cible), setdiff(syst, ent$enchainement$cible)),
                  function(a) Us[[a]] < pas[[a]])
      h[[ent$enchainement$cible]] <- .vr_sim_cible_enchainee(Us[[ent$enchainement$cible]], pas[[ent$enchainement$cible]], h,
                                                              ent$enchainement)
      h[syst]
    }
    nsys <- if (length(hs)) Reduce(`+`, hs) else matrix(0L, B, H)
    L <- matrix(0, B, H)
    for (u in seq_len(nu)) {
      S <- matrix(1, B, H)
      for (a in ent$draw) {
        hit <- if (a %in% syst) hs[[a]] else matrix(stats::runif(B * H) < P[u, a], B, H)
        if (ent$d[u, a] > 0) S <- S * (1 - ent$d[u, a] * hit)
      }
      L <- L + Ku[u] * (1 - S)
    }
    C <- L; inc <- ent$Gnet - L
    C[, 1L] <- inc[, 1L]
    if (H > 1L) for (t in 2:H) C[, t] <- C[, t - 1L] + inc[, t]
    Cp <- cbind(0, C[, -H, drop = FALSE])
    cross <- C >= K
    a_t <- rowSums(cross) > 0
    tc <- max.col(cross, ties.method = "first")
    Tb <- rep(Inf, B)
    i <- which(a_t)
    if (length(i)) {
      m <- cbind(i, tc[i])
      Tb[i] <- (tc[i] - 1) + (K - Cp[m]) / (C[m] - Cp[m])
    }
    tcc <- ifelse(a_t, tc, H)
    idx <- debut:(debut + B - 1L)
    Tv[idx] <- Tb
    Nh[idx] <- as.integer(rowSums(nsys))
    Ns[idx] <- as.integer(rowSums(nsys * (matrix(seq_len(H), B, H, byrow = TRUE) <= tcc)))
    s1 <- s1 + sum(L); s2 <- s2 + sum(L^2); mx <- max(mx, L)
  }
  np <- as.numeric(n) * H
  m1 <- s1 / np
  list(T = Tv, N = Ns, Nh = Nh, perte_moyenne = m1, perte_sd = sqrt(max(0, (s2 - np * m1^2) / (np - 1))),
       perte_max = mx)
}

# Lignes de limites du scenario « aleas enchaines » (remplacent les deux premieres du defaut), FR ou EN.
.vr_hyp_enchaines <- function() {
  if (identical(get_language(), "en")) {
    c("Years are independent, except for a provisional chaining: a storm or a sanitary drought multiplies the frequency of the sanitary drought for a few years (calibrated on three events, spruce, applied to the whole stand).",
      "Hazards are independent of each other, except for that chaining; a drought also favours fire and bark beetles, which is not modelled.")
  } else {
    c("Les ann\u00e9es sont ind\u00e9pendantes, sauf un encha\u00eenement provisoire : une temp\u00eate ou une s\u00e9cheresse sanitaire multiplie la fr\u00e9quence de la s\u00e9cheresse sanitaire pendant quelques ann\u00e9es (enchainement provisoire, cal\u00e9 sur trois \u00e9v\u00e9nements, \u00e9pic\u00e9a, appliqu\u00e9 \u00e0 tout le peuplement).",
      "Les al\u00e9as sont ind\u00e9pendants entre eux, hors cet encha\u00eenement ; une s\u00e9cheresse favorise aussi l'incendie et les scolytes, ce qui n'est pas mod\u00e9lis\u00e9.")
  }
}

#' Simulation of the rotation time of the capital under hazards (spec 076, lot 4)
#'
#' Draws, for each of `n_tirages` histories and each year up to the horizon, the
#' hazards of [risque_valeur()] and accumulates the net production
#' `C_t = C_(t-1) + G_net - loss_t` (a cumulative production, not a capital: it can
#' be negative). The rotation time `T_i` is the first (interpolated) `t` where
#' `C_t >= K` (starting capital); `Inf` when not reached at the horizon (censored):
#' the simulation never fails on censoring.
#'
#' **Model.** *Deterministic part*: `G_net = G - m_fond * Vc * S` in the `reference`
#' mode, nothing to withdraw in the measured modes (the volume follows the same rule, D120: `m_fond * V` in
#' the `reference` mode only). *Random part*: each hazard is
#' drawn once a year, at most once, with probability `P = 1 - (1 - p_max)^m`, where
#' the multiplier `m` (`k` of the calibration, 0.5 or 2 before it) applies to the
#' **Poisson rate** `lambda_poisson = -log(1 - p_max)`, never to the probability
#' (no clipping, `P < 1`). A systemic hazard is one draw for the whole forest, a
#' localised hazard one draw per UGF; all draws are independent (hazards, years and
#' climate). The loss of a UGF is `K_u * (1 - prod(1 - d))`, never more than `K_u`.
#' *Modes*: `reference`, `mesure_avec_sinistres`, `p4`; `mesure_sans_sinistres`
#' is not simulated (the catastrophic losses are already in `delta`), only the
#' favourable bound `K / G` is returned. Outside the `p4` mode only the hazards of
#' `aleas_rotation` (lot 3) are drawn.
#'
#' **Range.** With `fourchette = TRUE`, three runs with a common seed: before the
#' calibration `m` = 0.5 / 1 / 2 on the rate; after it, the interval of `m_cata`
#' carried by `k` (read from `risque$ell`).
#'
#' **Reproducibility.** The seed is returned with `RNGkind()` (Mersenne-Twister,
#' Inversion, Rejection) and the random state of the caller is restored. Draws are
#' made by blocks of 1 000 histories. Quantiles are order statistics (type 1 of
#' Hyndman and Fan, 1996) with exact rank intervals (`qbinom`); proportions use
#' the Wilson interval; the mean uses `s / sqrt(n)` over the finite `T`.
#'
#' **Volume and value (decision of 2026-12-15, replaces D108).** The simulation always returns
#' the volume next to the value. `valeurs$valeur` is in euros (`perte_annuelle_moyenne` is a share of the
#' capital, `perte_annuelle_moyenne_eur` the amount). `valeurs$volume` is in m3/ha and years: same seed,
#' same draws, the losses are proportional to the share lost in volume (`part_perdue_volume` of
#' `risque$volume` or `risque$d_volume` when measured, else `d` as an **upper bound**, reason
#' `part_perdue_volume_absente`, lot 3 section 4.8); it carries the rotation time in years (`mediane`,
#' `T_prudence`, `quantiles`, `T_sans_sinistre`), `capital_m3_ha`, `perte_annuelle_moyenne` (share) and
#' `perte_annuelle_moyenne_m3_ha`. It is simulated at the chosen bound (`borne`) only, without the low/central/high
#' range (`fourchette` concerns the value). A volume gain that is not positive gives `T = Inf` with the reason
#' `gain_volume_nul`. It is `volume_non_disponible = TRUE` only when an input of volume really
#' misses (`volume_capital_absent`: no `volume_m3_ha` in the UGF; `production_volume_absente`: no production),
#' with that reason; never for the mere absence of `d_volume`.
#'
#' **Systemic hazards.** A systemic hazard is one draw for the whole forest, with a
#' single probability: the mean of the per-UGF `P` **weighted by the capital `K_u`**
#' (it is the plain `P` when the calibration is the same everywhere).
#'
#' **Calibration.** The calibrated hazards are those with a non-`NA` multiplier in
#' `risque$calage$k`; `controle$ecart_p4` compares the simulated mean annual loss
#' with the additive sum of the lot 3 at the **bound used** (`borne`).
#'
#' @param risque Output of [risque_valeur()] (it keeps the UGF table in `ugf`).
#' @param rotation Output of [temps_rotation_capital()] (optional, recorded only).
#' @param n_tirages Number of histories (default from `vr_scenarios_parametres.yml`,
#'   minimum 100, else error `nemeton_vr_n_tirages_trop_petit`).
#' @param graine Integer seed (default from the yml); returned.
#' @param borne `"bas"`, `"central"` or `"haut"`: the bound of the hazards used.
#' @param fourchette Also run the three bounds with the common seed.
#' @param horizon_ans Horizon `H` in years, a positive whole number (default
#'   `horizon_rotation_ans`); otherwise error `nemeton_vr_simulation_horizon`.
#' @param parametres Named list merged over `vr_scenarios_parametres.yml`
#'   (`n_tirages`, `graine`, `horizon_rotation_ans`, `seuil_prudence`, ...).
#' @param scenario `NULL` (default: independent years, results identical to
#'   earlier versions) or `"aleas_enchaines"` (chained hazards, provisional): after a
#'   drawn `tempete` or `secheresse_sanitaire`, the yearly probability of
#'   `secheresse_sanitaire` becomes `min(1, P * mult_p)` during a window
#'   (`duree_ans` years starting `decalage_ans` years after the event; a
#'   `secheresse_sanitaire` cannot act on its own year). `mult_p` is a relative
#'   risk of **frequency**: the loss (`part_perdue`) is unchanged. The parameters
#'   (all `statut: provisoire`, DSF Nord-Est 1991-2008, three events, spruce) are read from
#'   `aleas_enchaines` in `vr_scenarios_parametres.yml`: `tempete` `mult_p` 5,
#'   3 years, offset 1; `secheresse_sanitaire` `mult_p` 5, 4 years, offset 0.
#'   The scenario is applied to the **whole stand** (both hazards are systemic, one
#'   draw per forest; the species is not known at the simulator level), which the
#'   limits state. With `mult_p = 1` the flow is exactly the default one.
#' @param mult_p Optional, with `scenario`: one multiplier replacing both `mult_p`
#'   of the yml, for a sensitivity (the documented range is 2 to 10; a number
#'   `>= 1`, else error `nemeton_vr_simulation_mult_p`).
#' @return A list: `valeurs` (`T`, `T_sans_sinistre`, `mediane`, `moyenne`,
#'   `quantiles`, `T_prudence`, `part_sans_sinistre_systemique`,
#'   `par_nombre_sinistres`, `part_censuree`, `histogramme`, `volume`, `valeur`,
#'   `fourchette`, `borne_favorable`, `N_systemique`), `statut`, `indicatif_raisons`,
#'   `hypotheses`, `ugf_ecartees`, `graine`, and `controle` (kept apart from the
#'   result: `ecart_p4`, `perte_annuelle_moyenne`, `perte_annuelle_ecart_type`,
#'   `perte_annuelle_max`, `gain_net_moyen`, `mode`, `graine`, `rng`, `P_annuelle`,
#'   `scenario`).
#' @export
simulation_rotation <- function(risque, rotation = NULL, n_tirages = NULL, graine = NULL, borne = "central",
                                fourchette = FALSE, horizon_ans = NULL, parametres = NULL,
                                scenario = NULL, mult_p = NULL) {
  if (!is.list(risque) || !is.data.frame(risque$ugf) || is.null(risque$lambda)) {
    cli::cli_abort("{.arg risque} must be the output of {.fn risque_valeur}.", class = "nemeton_vr_simulation_entree")
  }
  borne <- match.arg(borne, c("bas", "central", "haut"))
  if (!is.null(scenario)) scenario <- match.arg(scenario, "aleas_enchaines")
  if (!is.null(mult_p) && (!is.numeric(mult_p) || length(mult_p) != 1L || is.na(mult_p) || mult_p < 1)) {
    cli::cli_abort("{.arg mult_p} must be a number >= 1.", class = "nemeton_vr_simulation_mult_p")
  }
  pm <- .vr_scenarios_parametres(surcharge = if (is.list(parametres)) parametres else NULL)
  n <- if (is.null(n_tirages)) .vr_sv(pm$n_tirages) else n_tirages
  if (!is.numeric(n) || length(n) != 1L || is.na(n) || n < 100) {
    cli::cli_abort("{.arg n_tirages} must be a number >= 100.", class = "nemeton_vr_n_tirages_trop_petit")
  }
  n <- as.integer(n)
  graine <- as.integer(if (is.null(graine)) .vr_sv(pm$graine) else graine)
  H <- if (is.null(horizon_ans)) .vr_sv(pm$horizon_rotation_ans) else horizon_ans
  if (!is.numeric(H) || length(H) != 1L || !is.finite(H) || H < 1 || H != round(H)) {
    cli::cli_abort("{.arg horizon_ans} must be a positive whole number of years.", class = "nemeton_vr_simulation_horizon")
  }
  H <- as.integer(H)
  seuil <- .vr_sv(pm$seuil_prudence)
  quant <- as.numeric(unlist(pm$quantiles)); tranche <- .vr_sv(pm$tranche_ans); queue <- .vr_sv(pm$borne_queue)
  vp <- .vr_risque_parametres()

  # etat aleatoire de l'appelant restaure a la sortie
  existe <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  ancien <- if (existe) get(".Random.seed", envir = globalenv(), inherits = FALSE) else NULL
  on.exit(if (existe) assign(".Random.seed", ancien, envir = globalenv()) else
    if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) rm(".Random.seed", envir = globalenv()), add = TRUE)

  ug <- risque$ugf; nu <- nrow(ug)
  aleas <- names(risque$lambda); lam <- unname(risque$lambda); names(lam) <- aleas
  d <- .vr_sim_mat(risque$d, nu, aleas)
  port <- as.character(risque$portee[aleas]); names(port) <- aleas
  ids <- as.character(ug$id_ugf)
  Ku <- ug$capital * ug$surface_ha; Gu <- ug$gain_valeur * ug$surface_ha
  mode <- as.character(ug$mode_delta)
  sans <- mode == "mesure_sans_sinistres"
  tire <- lam > 0
  ok <- !is.na(Ku) & !is.na(Gu) & Ku > 0 &
    vapply(seq_len(nu), function(u) sans[u] || !anyNA(d[u, tire]), logical(1))
  raisons <- as.character(risque$indicatif_raisons)
  # accents ecrits en \u : le fichier reste portable
  hyp <- c("Les ann\u00e9es sont ind\u00e9pendantes, alors que les s\u00e9cheresses s'encha\u00eenent.",
           "Les al\u00e9as sont ind\u00e9pendants entre eux, alors qu'une s\u00e9cheresse favorise l'incendie et les scolytes.",
           "La croissance reste la m\u00eame apr\u00e8s un sinistre, alors qu'un peuplement ab\u00eem\u00e9 pousse moins.",
           "Les prix ne bougent pas, alors qu'ils chutent apr\u00e8s une temp\u00eate.",
           "Les probabilit\u00e9s sont constantes, alors que le climat les fait \u00e9voluer ; les tirages sont aussi ind\u00e9pendants du climat.",
           "Les param\u00e8tres de P4 sont provisoires (provisoire: true).")
  sortie <- function(valeurs, statut, raisons, controle = list()) {
    list(valeurs = valeurs, statut = statut, indicatif_raisons = unique(raisons), hypotheses = hyp,
         ugf_ecartees = ids[!ok], graine = graine, controle = controle)
  }
  if (!any(ok)) {
    return(sortie(list(T_sans_sinistre = NA_real_), "p4_absent", c(raisons, "p4_absent")))
  }
  mf <- rep(0, nu)
  mfr <- risque$calage$m_fond
  if (!is.null(mfr) && length(mfr) == nu) mf <- ifelse(is.na(mfr), 0, as.numeric(mfr))
  Gnet_u <- Gu - ifelse(mode == "reference", mf * Ku, 0)
  actif <- matrix(FALSE, nu, length(aleas), dimnames = list(NULL, aleas))
  for (u in seq_len(nu)) actif[u, ] <- if (mode[u] == "p4") TRUE else if (sans[u]) FALSE else aleas %in% unlist(vp$aleas_rotation)
  actif[!ok, ] <- FALSE
  mode_f <- if (length(unique(mode[ok])) == 1L) mode[ok][1L] else "mixte"
  K <- sum(Ku[ok]); Gnet <- sum(Gnet_u[ok & !sans]) + sum(Gu[ok & sans])
  Tsans <- if (Gnet > 0) K / Gnet else Inf
  if (Gnet <= 0) raisons <- c(raisons, "gain_nul")
  if (all(mode[ok] == "mesure_sans_sinistres")) {
    v <- list(T_sans_sinistre = K / sum(Gu[ok]), T_prudence = list(valeur = NA_real_, ic_bas = NA_real_, ic_haut = NA_real_),
              borne_favorable = TRUE)
    return(sortie(v, "indicatif", c(raisons, "mesure_sans_sinistres_non_simule"),
                  list(mode = mode_f, graine = graine, rng = RNGkind())))
  }
  if (any(sans[ok])) raisons <- c(raisons, "mesure_sans_sinistres_non_simule")
  if (any(!ok)) raisons <- c(raisons, "ugf_ecartees")

  # multiplicateurs sur le taux de Poisson : k du calage (lu dans ell) ou 0,5 / 1 / 2 avant calage
  lamd <- sweep(d, 2L, lam, `*`)
  ecc <- .vr_sim_mat(risque$ell$central, nu, aleas)
  # calage lu dans risque$calage$k (une valeur par UGF, NA = non cale), pas devine sur l'ecart ell / p_max x d
  kl <- risque$calage$k                                     # une UGF : vecteur nomme (essences, UGF) ; sinon liste par UGF
  kl <- if (is.list(kl)) kl else list(kl)
  kc <- vapply(seq_len(nu), function(u) {
    x <- if (length(kl) == nu) kl[[u]] else NULL
    v <- if (is.null(x)) NA_real_ else if (!is.null(names(x)) && "UGF" %in% names(x)) x[["UGF"]] else x[[length(x)]]
    suppressWarnings(as.numeric(v))
  }, numeric(1))
  cal <- matrix(aleas %in% unlist(vp$aleas_calables), nu, length(aleas), byrow = TRUE) & lamd > 0 &
    !is.na(ecc) & matrix(!is.na(kc), nu, length(aleas))
  mult <- function(b) {
    m0 <- c(bas = vp$facteur_ell_bas, central = 1, haut = vp$facteur_ell_haut)[[b]]
    e <- .vr_sim_mat(risque$ell[[b]], nu, aleas)
    k <- ifelse(cal & !is.na(e), e / lamd, m0)
    k[is.na(k)] <- m0
    k
  }
  Pmat <- function(b) 1 - (1 - matrix(lam, nu, length(aleas), byrow = TRUE))^mult(b)
  dd <- d; dd[is.na(dd)] <- 0; dd[!actif] <- 0
  draw <- aleas[tire & colSums(actif) > 0]
  enc <- NULL
  if (identical(scenario, "aleas_enchaines")) {
    pe <- pm$aleas_enchaines
    enc <- list(cible = "secheresse_sanitaire",
                sources = lapply(stats::setNames(c("tempete", "secheresse_sanitaire"), c("tempete", "secheresse_sanitaire")), function(a) {
                  x <- pe[[a]]
                  list(mult_p = if (is.null(mult_p)) as.numeric(.vr_sv(x$mult_p)) else as.numeric(mult_p),
                       duree_ans = as.integer(.vr_sv(x$duree_ans)), decalage_ans = as.integer(.vr_sv(x$decalage_ans)))
                }))
    if (!(enc$cible %in% draw[port[draw] == "systemique"])) {
      raisons <- c(raisons, "scenario_sans_cible")         # pas de secheresse_sanitaire tiree : le scenario ne change rien
      enc <- NULL
    } else {
      raisons <- c(raisons, "scenario_aleas_enchaines")
      hyp[1:2] <- .vr_hyp_enchaines()
    }
  }
  # volume (decision de Pascal du 2026-12-15, remplace D108) : toujours rendu avec la valeur. Part perdue en volume =
  # celle mesuree (risque$volume$part_perdue_volume ou risque$d_volume) ; NA : d en borne haute (lot 3 section 4.8)
  vol <- risque$volume
  dvn <- rep(NA_real_, length(aleas)); names(dvn) <- aleas
  for (src in list(vol$part_perdue_volume, risque$d_volume)) {
    if (!is.null(src)) { x <- suppressWarnings(as.numeric(src[aleas])); dvn[!is.na(x)] <- x[!is.na(x)] }
  }
  dv <- matrix(dvn, nu, length(aleas), byrow = TRUE, dimnames = list(NULL, aleas))
  dv <- ifelse(is.na(dv), dd, dv * actif)
  dv[!actif] <- 0
  ent <- list(Ku = Ku[ok], Gnet = Gnet, d = dd[ok, , drop = FALSE], port = port, draw = draw, enchainement = enc)
  Pb <- lapply(stats::setNames(c("bas", "central", "haut"), c("bas", "central", "haut")), function(b) Pmat(b)[ok, , drop = FALSE])
  runs <- list()
  need <- if (fourchette) c("bas", "central", "haut") else borne
  for (b in unique(c(need, borne))) runs[[b]] <- .vr_sim_run(ent, Pb[[b]], n, H, graine)
  r <- runs[[borne]]
  # P rendue = celle des tirages (moyenne ponderee par K_u : la P unique d'un aleas systemique)
  Pann <- function(b) colSums(Pb[[b]] * (Ku[ok] / K))
  valeurs <- c(.vr_sim_resume(r$T, r$N, H, seuil, quant, tranche, queue), list(T_sans_sinistre = Tsans))
  if (fourchette) {
    valeurs$fourchette <- lapply(stats::setNames(c("bas", "central", "haut"), c("bas", "central", "haut")), function(b) {
      s <- .vr_sim_resume(runs[[b]]$T, runs[[b]]$N, H, seuil, quant, tranche, queue)
      s[c("mediane", "T_prudence", "part_censuree")]
    })
  }
  # Valeur : K, G et pertes du lot 3 (euros). `valeur` est rendu par risque_valeur() ; une entree construite sans lui
  # garde la raison valeur_non_disponible.
  if (!is.null(risque$valeur)) {
    valeurs$valeur <- list(perte_annuelle_moyenne = r$perte_moyenne / K, perte_annuelle_moyenne_eur = r$perte_moyenne,
                           unite = "part_du_capital", devise = "EUR")
  } else {
    raisons <- c(raisons, "valeur_non_disponible")
  }
  # Volume (m3/ha, annees) : toujours, avec les memes tirages (meme graine, memes P) ; absent seulement si une
  # entree de volume manque vraiment, avec sa raison (jamais par simple absence de d_volume).
  Vu <- as.numeric(vol$capital_m3_ha)[seq_len(nu)]; Pu <- as.numeric(vol$gain_m3_ha_an)[seq_len(nu)]
  nh_vol <- NULL
  manque <- if (is.null(vol)) "volume_capital_absent" else c(
    if (anyNA(Vu[ok])) "volume_capital_absent", if (anyNA(Pu[ok])) "production_volume_absente")
  if (length(manque)) {
    raisons <- c(raisons, "volume_non_disponible", manque)
    valeurs$volume <- list(volume_non_disponible = TRUE, raison = manque[[1L]], raisons = manque)
  } else {
    Sh <- ug$surface_ha
    Kv <- Vu * Sh; Gv <- sum((Pu * Sh)[ok])
    entv <- list(Ku = Kv[ok], Gnet = Gv, d = dv[ok, , drop = FALSE], port = port, draw = draw, wP = Ku[ok], enchainement = enc)
    rv <- .vr_sim_run(entv, Pb[[borne]], n, H, graine)
    nh_vol <- rv$Nh
    sv <- .vr_sim_resume(rv$T, rv$N, H, seuil, quant, tranche, queue)
    mesuree <- all(!is.na(dvn[draw]))
    if (Gv <= 0) raisons <- c(raisons, "gain_volume_nul")        # comme gain_nul en valeur : jamais atteint, T = Inf
    valeurs$volume <- c(sv[c("mediane", "moyenne", "quantiles", "T_prudence", "part_censuree")],
      list(T_sans_sinistre = if (Gv > 0) sum(Kv[ok]) / Gv else Inf, unite = "m3_ha", unite_duree = "annees",
           capital_m3_ha = sum(Kv[ok]) / sum(Sh[ok]), perte_annuelle_moyenne = rv$perte_moyenne / sum(Kv[ok]),
           perte_annuelle_moyenne_m3_ha = rv$perte_moyenne / sum(Sh[ok]),
           borne = if (mesuree) "mesuree" else "part_perdue_borne_haute"))
    if (!mesuree) raisons <- c(raisons, "part_perdue_volume_absente")
  }
  # P4 additif (lot 3) a la borne utilisee (bas, central ou haut), pas toujours au central
  eb <- .vr_sim_mat(risque$ell[[borne]], nu, aleas)
  p4_add <- sum((eb * actif)[ok, , drop = FALSE] * Ku[ok], na.rm = TRUE)
  ctl <- list(perte_annuelle_moyenne = r$perte_moyenne, perte_annuelle_ecart_type = r$perte_sd,
              perte_annuelle_max = r$perte_max, gain_net_moyen = Gnet - r$perte_moyenne,
              ecart_p4 = r$perte_moyenne - p4_add, mode = mode_f, graine = graine, rng = RNGkind(),
              P_annuelle = lapply(stats::setNames(need, need), Pann), n_tirages = n, horizon_ans = H,
              rotation_fournie = !is.null(rotation), scenario = if (is.null(enc)) NULL else list(nom = scenario, parametres = enc$sources),
              N_systemique_horizon = r$Nh, N_systemique_horizon_volume = nh_vol)
  statut <- if (!identical(risque$statut, "complet") || length(raisons)) "indicatif" else "complet"
  sortie(valeurs, statut, raisons, ctl)
}
