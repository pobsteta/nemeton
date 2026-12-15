# Spec 076 lot 4 : tableau de regret entre options de gestion (spec-lot4.md par. 7, D60).
# Parametres : inst/extdata/vr_scenarios_parametres.yml via .vr_scenarios_parametres() (lecteur de vr_scenarios.R).
# Le regret est une information, jamais une recommandation : aucun champ « recommandation ».

#' Regret table between management options (spec 076, lot 4)
#'
#' For each option (a keep / harvest choice for every diameter class) and each
#' scenario, computes the wealth `W` at the horizon `h`, **both branches
#' compounded** (EUR/ha), then the regret `max over options of W - W` (never
#' negative), the maximal regret of each option and the option of minimal maximal
#' regret (`option_regret_minimal`, Savage's minimax). Per class `c`, with
#' capital `Vc`, growth in value `delta`, losses removed `Pi` and
#' `g = (k_climat * delta - Pi) / Vc`: keeping gives `Vc (1 + g)^h`, harvesting
#' gives `Vc (1 + r)^h` (sale at today's price, the proceeds placed at the rate
#' `r`, opportunity cost). A dated crisis (`annee_crise`, default 1) removes the
#' share `d` everywhere; keeping gives `Vc (1 - d) (1 + g)^h`, times `(1 - pi)`
#' only when the horizon falls inside `[annee_crise, annee_crise + duree_pi_ans[`;
#' with `crise_avant_vente = TRUE` (default, prudent) the sale takes place after
#' the crisis: `Vc (1 + g)^a (1 - d) (1 - pi) (1 + r)^(h - a)`.
#'
#' The regret is **information, not a recommendation**: the result has no
#' `recommandation` field. The minimax of Savage **depends on the options
#' offered** (Chernoff 1954; Milnor 1954: adding an option can change the ranking
#' of the others; cited, not re-read). Selling costs, taxes, replanting, amenities
#' and biodiversity are ignored.
#'
#' @param ugf Data frame, one row per diameter class: `classe`, `capital` (Vc,
#'   EUR/ha), `gain_valeur` (delta, EUR/ha/yr), `pertes_retirees` (Pi, EUR/ha/yr).
#' @param options Character vector: `capitaliser` (keep everything),
#'   `recolter_<classe>`, `recolter_tout`, `mixte_<f>` (`f` in `[0, 1]`:
#'   `f * W(recolter_tout) + (1 - f) * W(capitaliser)`). `NULL` = `capitaliser`,
#'   one `recolter_<classe>` per class, `recolter_tout` and `mixte_<f>` with `f` =
#'   `part_recoltee_mixte`. An unknown option is an error of class
#'   `nemeton_vr_regret_option`.
#' @param scenarios Named list of `list(k_climat = , crise = TRUE/FALSE)`; `NULL` =
#'   the four of the spec: `central`, `tendance_observee`, `climat_degrade`
#'   (`k_climat` from the parameter file) and `crise` (`k_climat` central, crisis).
#' @param horizon_ans Horizon in years (positive whole number), 20 by default.
#' @param parametres `NULL` or a list: `r` (rate of the proceeds, required to
#'   harvest; absent = `NA` and reason `r_absent`), `d` (share lost in a crisis,
#'   required by a crisis scenario; absent = `NA` and reason `d_absent`), `pi`
#'   (price drop in `[0, 1]`, default `pi_crise` of the file), and the keys of
#'   `vr_scenarios_parametres.yml` (`duree_pi_ans`, `annee_crise`,
#'   `crise_avant_vente`, `part_recoltee_mixte`, `k_climat_tendance`,
#'   `k_climat_degrade`) which override the file.
#' @return A list: `valeurs` (`W` and `regret`, matrices options x scenarios;
#'   `regret_maximal`, named; `option_regret_minimal`; `ex_aequo`), `statut`,
#'   `indicatif_raisons`, `hypotheses`, `controle` (`g`, the parameters used, the
#'   smallest regret of each scenario). A missing input gives `NA`, never 0, with
#'   its reason; **an entry missing for one class (D110: `capital`, `gain_valeur`,
#'   `pertes_retirees`) leaves the whole matrix `NA`** (dropping the class would change
#'   the ranking without saying so), with the reason
#'   `entree_manquante:<classe>:<entree>`. A scenario without `k_climat` takes the
#'   `k_climat` of the parameters. `parametres` that is neither `NULL` nor a list is an
#'   error `nemeton_vr_regret_parametre`; `pi_provisoire` is raised only when a crisis
#'   scenario uses `pi`.
#' @export
tableau_regret <- function(ugf, options = NULL, scenarios = NULL, horizon_ans = 20, parametres = NULL) {
  cols <- c("classe", "capital", "gain_valeur", "pertes_retirees")
  if (!is.data.frame(ugf) || !nrow(ugf) || !all(cols %in% names(ugf))) {
    cli::cli_abort("{.arg ugf} must be a data frame with one row per class and columns {.field {cols}}.",
                   class = "nemeton_vr_regret_ugf")
  }
  if (!is.numeric(horizon_ans) || length(horizon_ans) != 1L || !is.finite(horizon_ans) || horizon_ans < 1 ||
      horizon_ans != round(horizon_ans)) {
    cli::cli_abort("{.arg horizon_ans} must be a positive whole number of years.", class = "nemeton_vr_regret_horizon")
  }
  h <- as.numeric(horizon_ans)
  if (!is.null(parametres) && !is.list(parametres)) {
    cli::cli_abort("{.arg parametres} must be {.code NULL} or a list.", class = "nemeton_vr_regret_parametre")
  }
  vp <- .vr_scenarios_parametres(surcharge = if (is.list(parametres)) parametres else NULL)
  raisons <- character()
  if (isTRUE(vp$provisoire)) raisons <- c(raisons, "parametres_provisoires")

  classes <- as.character(ugf$classe)
  if (anyDuplicated(classes) || anyNA(classes)) {
    cli::cli_abort("The classes of {.arg ugf} must be named and distinct.", class = "nemeton_vr_regret_ugf")
  }
  vc <- as.numeric(ugf$capital); dl <- as.numeric(ugf$gain_valeur); pr <- as.numeric(ugf$pertes_retirees)
  if (any(!is.na(vc) & vc < 0)) cli::cli_abort("{.field capital} must be >= 0.", class = "nemeton_vr_regret_ugf")

  # --- parametres du regret --------------------------------------------------------------------------------
  nombre <- function(x, nom, bas = -Inf, haut = Inf, classe = "nemeton_vr_regret_parametre") {
    if (!is.numeric(x) || length(x) != 1L || is.na(x) || !is.finite(x) || x < bas || x > haut) {
      cli::cli_abort("{.arg {nom}} is out of range.", class = classe)
    }
    as.numeric(x)
  }
  pa <- if (is.list(parametres)) parametres else list()
  r <- if (is.null(pa[["r"]])) NA_real_ else nombre(pa[["r"]], "r", bas = -0.999)
  d <- if (is.null(pa[["d"]])) NA_real_ else nombre(pa[["d"]], "d", 0, 1, "nemeton_vr_crise_d")
  pi_ <- nombre(if (is.null(pa[["pi"]])) .vr_sv(vp$pi_crise) else pa[["pi"]], "pi", 0, 1, "nemeton_vr_crise_pi")
  duree <- nombre(.vr_sv(vp$duree_pi_ans), "duree_pi_ans", 0)
  a <- nombre(vp$annee_crise, "annee_crise", 0)
  cav <- vp$crise_avant_vente
  if (!is.logical(cav) || length(cav) != 1L || is.na(cav)) {
    cli::cli_abort("{.arg crise_avant_vente} must be TRUE or FALSE.", class = "nemeton_vr_regret_parametre")
  }
  f_mixte <- nombre(.vr_sv(vp$part_recoltee_mixte), "part_recoltee_mixte", 0, 1)
  if (is.na(r)) raisons <- c(raisons, "r_absent")

  # --- scenarios -------------------------------------------------------------------------------------------
  if (is.null(scenarios)) {
    scenarios <- list(central = list(k_climat = .vr_sv(vp$k_climat)),
                      tendance_observee = list(k_climat = .vr_sv(vp$k_climat_tendance)),
                      climat_degrade = list(k_climat = .vr_sv(vp$k_climat_degrade)),
                      crise = list(k_climat = .vr_sv(vp$k_climat), crise = TRUE))
  }
  if (!is.list(scenarios) || !length(scenarios) || is.null(names(scenarios)) || any(!nzchar(names(scenarios))) ||
      anyDuplicated(names(scenarios))) {
    cli::cli_abort("{.arg scenarios} must be a named list of distinct names.", class = "nemeton_vr_regret_scenario")
  }
  k_sc <- vapply(scenarios, function(s) {
    k <- if (is.null(s$k_climat)) .vr_sv(vp$k_climat) else s$k_climat   # D110 : defaut lu du yml, pas 1 en dur
    nombre(k, "k_climat", 0, classe = "nemeton_vr_k_invalide")
  }, numeric(1))
  crise_sc <- vapply(scenarios, function(s) isTRUE(s$crise), logical(1))
  # pi_provisoire seulement si un scenario de crise utilise pi (D110)
  if (any(crise_sc) && is.null(pa[["pi"]]) && !identical(.vr_sv_statut(vp$pi_crise), "source")) {
    raisons <- c(raisons, "pi_provisoire")
  }
  if (any(k_sc > 1)) raisons <- c(raisons, "k_superieur_a_1")
  crise_apres <- any(crise_sc) && a > h                       # crise apres l'horizon : sans effet, dite
  if (crise_apres) raisons <- c(raisons, "crise_apres_horizon")
  if (any(crise_sc) && is.na(d) && !crise_apres) raisons <- c(raisons, "d_absent")

  # --- options : un vecteur garder (TRUE) / recolter (FALSE) par classe, ou un melange -----------------------
  if (is.null(options)) {
    options <- c("capitaliser", paste0("recolter_", classes), "recolter_tout",
                 paste0("mixte_", format(f_mixte, trim = TRUE)))
  }
  if (!is.character(options) || !length(options) || anyNA(options)) {
    cli::cli_abort("{.arg options} must be a character vector.", class = "nemeton_vr_regret_option")
  }
  options <- unique(options)
  analyser <- function(o) {
    if (o == "capitaliser") return(list(garder = stats::setNames(rep(TRUE, length(classes)), classes)))
    if (o == "recolter_tout") return(list(garder = stats::setNames(rep(FALSE, length(classes)), classes)))
    if (grepl("^mixte_", o)) {
      f <- suppressWarnings(as.numeric(sub("^mixte_", "", o)))
      if (is.na(f) || f < 0 || f > 1) {
        cli::cli_abort("Option {.val {o}}: the share of a mixed option must lie in [0, 1].",
                       class = "nemeton_vr_regret_option")
      }
      return(list(mixte = f))
    }
    cl <- sub("^recolter_", "", o)
    if (grepl("^recolter_", o) && cl %in% classes) return(list(garder = stats::setNames(classes != cl, classes)))
    cli::cli_abort("Unknown option {.val {o}}.", class = "nemeton_vr_regret_option")
  }
  opt <- lapply(stats::setNames(options, options), analyser)

  # --- richesse W d'une classe ------------------------------------------------------------------------------
  vente_pi <- if (duree > 0) pi_ else 0                       # sans duree de baisse, pas de baisse
  dans_fenetre <- h >= a && h < a + duree
  g_de <- function(i, k) if (is.na(vc[i])) NA_real_ else if (vc[i] == 0) 0 else (k * dl[i] - pr[i]) / vc[i]
  base_g <- function(g) if (!is.na(g) && 1 + g < 0) 0 else 1 + g   # capital negatif impossible : borne a 0
  w_classe <- function(i, k, crise, garder) {
    if (is.na(vc[i])) return(NA_real_)
    g <- g_de(i, k); u <- base_g(g)
    crise <- crise && !crise_apres
    if (garder) {
      if (is.na(g)) return(NA_real_)
      if (!crise) return(vc[i] * u^h)
      if (is.na(d)) return(NA_real_)
      return(vc[i] * (1 - d) * u^h * (if (dans_fenetre) 1 - pi_ else 1))
    }
    if (is.na(r)) return(NA_real_)
    if (crise && cav) {
      if (is.na(d) || is.na(g)) return(NA_real_)
      return(vc[i] * u^a * (1 - d) * (1 - vente_pi) * (1 + r)^(h - a))
    }
    vc[i] * (1 + r)^h
  }
  w_simple <- function(garder, k, crise) {
    sum(vapply(seq_along(classes), function(i) w_classe(i, k, crise, garder[[i]]), numeric(1)))
  }
  W <- matrix(NA_real_, length(opt), length(scenarios), dimnames = list(names(opt), names(scenarios)))
  for (j in seq_along(scenarios)) {
    for (o in names(opt)) if (!is.null(opt[[o]]$garder)) W[o, j] <- w_simple(opt[[o]]$garder, k_sc[[j]], crise_sc[[j]])
    for (o in names(opt)) if (!is.null(opt[[o]]$mixte)) {
      f <- opt[[o]]$mixte
      W[o, j] <- f * w_simple(rep(FALSE, length(classes)), k_sc[[j]], crise_sc[[j]]) +
        (1 - f) * w_simple(rep(TRUE, length(classes)), k_sc[[j]], crise_sc[[j]])
    }
  }

  # D110 : une entree manquante d'une classe laisse TOUTE la matrice a NA (ecarter la classe changerait le
  # classement sans le dire), avec une raison qui nomme la classe et l'entree
  manque <- list(capital = is.na(vc), gain_valeur = is.na(dl), pertes_retirees = is.na(pr))
  for (e in names(manque)) for (cl_ in classes[manque[[e]]]) raisons <- c(raisons, paste0("entree_manquante:", cl_, ":", e))
  if (any(unlist(manque))) W[] <- NA_real_

  # --- regret ----------------------------------------------------------------------------------------------
  meilleur <- apply(W, 2, max)                                # NA si une richesse manque dans la colonne
  regret <- sweep(-W, 2, meilleur, "+")
  regret_max <- apply(regret, 1, max)
  option_min <- NA_character_; ex_aequo <- character()
  if (!anyNA(regret_max)) {
    m <- min(regret_max)
    ex_aequo <- names(regret_max)[regret_max <= m + 1e-9 * max(1, abs(m))]
    option_min <- ex_aequo[[1L]]
    if (length(ex_aequo) > 1L) raisons <- c(raisons, "regret_minimal_ex_aequo")
  } else {
    raisons <- c(raisons, "regret_non_calculable")
  }
  if (length(opt) == 1L) raisons <- c(raisons, "une_seule_option")
  raisons <- unique(raisons)

  g_tab <- data.frame(classe = classes, vapply(k_sc, function(k) vapply(seq_along(classes), function(i) g_de(i, k),
                                                                           numeric(1)), numeric(length(classes))),
                      row.names = NULL, check.names = FALSE)
  list(
    valeurs = list(W = W, regret = regret, regret_maximal = regret_max, option_regret_minimal = option_min,
                   ex_aequo = ex_aequo),
    statut = if (length(raisons)) "indicatif" else "complet",
    indicatif_raisons = raisons,
    hypotheses = c(
      "le regret est une information, jamais une recommandation",
      "le minimax de Savage d\u00e9pend des options propos\u00e9es : ajouter une option peut changer le classement des autres (Chernoff 1954, Milnor 1954 ; cit\u00e9s, non relus)",
      "deux branches en compos\u00e9 : garder = Vc (1 + g)^h, r\u00e9colter = Vc (1 + r)^h, le produit \u00e9tant plac\u00e9 au taux r (co\u00fbt d'opportunit\u00e9)",
      "frais de vente, imp\u00f4ts, reboisement, am\u00e9nit\u00e9s et biodiversit\u00e9 ignor\u00e9s",
      "crise dat\u00e9e : d partout, pi temporaire sur le bois sain ; vente apr\u00e8s la crise si crise_avant_vente"),
    controle = list(g = g_tab, horizon_ans = h,
                    parametres = list(r = r, d = d, pi = pi_, duree_pi_ans = duree, annee_crise = a,
                                      crise_avant_vente = cav, part_recoltee_mixte = f_mixte),
                    regret_minimal_par_scenario = apply(regret, 2, min)))
}
