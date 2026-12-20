# ifn_risque.R -- tables IFN du lot 3 de "Valeur & risque" (spec 076, par. 6.1 et 6.2)
# -----------------------------------------------------------------------------
# Deux tables lues dans l'export IFN (ARBRE), sans reseau quand `arbres` est injecte :
#   - ifn_accroissement_diametre() : accroissement radial des arbres sains par essence x classe ;
#   - ifn_mortalite()              : mortalite par revisite (VEGET / VEGET5), chablis a part.
# L'imputation de IR5 est celle de la production (R/ifn_production.R), pas reecrite.
# Source ASCII seule (R CMD check).

# Arbres de l'export IFN, colonnes numeriques converties, SER ajoutee depuis PLACETTE.
# Seule fonction de ce fichier qui touche au reseau / au cache ; les tests injectent `arbres`.
# L'archive n'est lue qu'une fois par session (memo, cle = chemin + date de modification + taille) :
# mortalite et accroissement partagent la meme lecture.
.ifn_memo <- new.env(parent = emptyenv())

.ifn_cle_archive <- function(chemin) {
  i <- file.info(chemin)
  paste(normalizePath(chemin, mustWork = FALSE), format(i$mtime, "%Y%m%d%H%M%OS3"), i$size, sep = "|")
}

.ifn_arbres_lire <- function() {
  m <- .ifn_memo$lecture
  # Memo encore valide : ni reseau ni relecture (l'archive n'a pas change sur le disque).
  if (!is.null(m) && file.exists(m$archive) && identical(.ifn_cle_archive(m$archive), m$cle)) {
    return(m$arbres)
  }
  d <- ifn_charger(c("ARBRE", "PLACETTE"))
  a <- as.data.frame(d$ARBRE, stringsAsFactors = FALSE)
  p <- as.data.frame(d$PLACETTE, stringsAsFactors = FALSE)
  p <- p[!is.na(p$SER) & p$SER != "", c("IDP", "SER"), drop = FALSE]
  p <- p[!duplicated(p$IDP), , drop = FALSE]
  a$SER <- p$SER[match(a$IDP, p$IDP)]
  arch <- attr(d, "archive")
  attr(a, "ifn_archive") <- list(campagne = attr(d, "campagne"), millesime = attr(d, "millesime"),
                                 date = attr(d, "date"), archive = arch)
  .ifn_memo$lecture <- list(archive = arch, cle = .ifn_cle_archive(arch), arbres = a)
  a
}

# Campagne / millesime / date de l'archive lue (NULL si `arbres` etait injecte).
.ifn_archive_lue <- function(arbres) {
  if (!is.null(arbres)) return(NULL)
  .ifn_memo$lecture$arbres |> attr("ifn_archive")
}

# Pose sur un resultat les attributs `ifn_campagne`, `ifn_millesime`, `ifn_date`.
.ifn_attacher_archive <- function(out, arbres) {
  i <- .ifn_archive_lue(arbres)
  if (is.null(i)) return(out)
  attr(out, "ifn_campagne") <- i$campagne
  attr(out, "ifn_millesime") <- i$millesime
  attr(out, "ifn_date") <- i$date
  out
}

# Prepare les arbres injectes ou lus : numeriques, GRECO deduit de la SER si absent.
.ifn_arbres_preparer <- function(arbres, numeriques) {
  a <- if (is.null(arbres)) .ifn_arbres_lire() else as.data.frame(arbres, stringsAsFactors = FALSE)
  for (j in intersect(numeriques, names(a))) a[[j]] <- suppressWarnings(as.numeric(a[[j]]))
  if (!"CAMPAGNE" %in% names(a)) a$CAMPAGNE <- NA_character_
  a$CAMPAGNE <- as.character(a$CAMPAGNE)
  a$IDP <- as.character(a$IDP)
  a$SER <- as.character(a$SER)
  if (!"GRECO" %in% names(a)) a$GRECO <- substr(a$SER, 1L, 1L)
  a$GRECO <- ifelse(is.na(a$GRECO) | a$GRECO == "", substr(a$SER, 1L, 1L), as.character(a$GRECO))
  a
}

# ---------------------------------------------------------------------------
# Accroissement sur le diametre des arbres sains (spec 076 par. 6.1)
# ---------------------------------------------------------------------------

#' IFN diameter increment by species and diameter class (healthy trees)
#'
#' @description
#' Mean annual diameter increment (cm/yr) of the live trees of the IFN export,
#' by species x diameter class (**class at the start of the interval**,
#' lower bound) x sylvoecoregion, with a SER -> GRECO -> national cascade
#' (spec 076, lot 3, section 6.1). The output has exactly the format of the
#' `accroissement_diametre` argument of [production_valeur()].
#'
#' Per tree: `delta d = 40 * IR5` (cm/yr, `IR5` in metres); trees without
#' `IR5` take the relative rate of their plot x species x size category, as in
#' the production tables (`C_past = C13 * sqrt(1 - rg)`, spec 054). The class
#' is that of `D_past = D - 200 * IR5` (cm), lower bound `5 * floor(D_past / 5)`.
#' Means are weighted by `W`.
#'
#' Trees without weight (`W` missing or `0`) are left out (a weight of zero would
#' give a `0/0` mean).
#'
#' **Healthy trees** (`sains = TRUE`): live, no accident (`ACCI = 0`), dead
#' branches below 25 percent (`MORTB` in `branches_mortes_codes`, default `0`
#' and `1`) and in full light (`LIB = 2`). A missing column is an error of
#' class `nemeton_ifn_filtre_sain_indisponible`, never a silent fallback.
#'
#' **Known limits.** Upper bound of growth (healthy trees only), not comparable
#' to [ifn_production_ser()] (all trees); recruitment (below 7.5 cm) is absent.
#' `IR5` is a wood increment while `C13` is measured over bark: the past
#' circumference is slightly over-estimated, so the increment is slightly
#' under-estimated (known bias, not corrected; the table is still labelled
#' `sur_ecorce`, as in the production code).
#'
#' @param ser,greco Optional SER / GRECO codes. They filter the output rows only:
#'   the cascade is computed on all the data. With `ser = NULL`, one block of
#'   rows per SER present.
#' @param campagne Optional campaign year(s) of the first-visit rows.
#' @param sains `TRUE` (default) keeps healthy trees only.
#' @param min_plac Minimum number of plots for a level (SER, then GRECO) to be
#'   used; the national level is always accepted. Default: `min_plac` of
#'   `vr_risque_parametres.yml` (`30`).
#' @param arbres Optional data.frame of the `ARBRE` table (with `SER`, and
#'   `GRECO` / `CAMPAGNE`) to use instead of reading the IFN export (tests).
#' @param branches_mortes_codes `MORTB` codes counted as "below 25 percent of
#'   dead branches". Default: `0` to `branches_mortes_max` of
#'   `vr_risque_parametres.yml` (`c("0", "1")`).
#'
#' @return A data.frame: `ser`, `essence` (ESPAR code), `classe_diametre_cm`,
#'   `accroissement_cm_an`, `convention_classe` (`"borne_inf"`), `grandeur`
#'   (`"diametre"`), `ecorce` (`"sur_ecorce"`), `source`, `n_arbres`,
#'   `n_placettes`, `niveau` (`"ser"`, `"greco"` or `"national"`). `source` says where the
#'   increment comes from: `"IFN, campagne <years>, <arbres sains|tous arbres>, IR5 imput..."`
#'   (the campaigns read, the tree filter, and the note that part of the IR5 increments are imputed);
#'   a source that says `sains` makes [temps_rotation_capital()] add the reason
#'   `accroissement_sains_borne_haute` (healthy trees only: an upper bound).
#'   When the trees are read from the IFN export (`arbres = NULL`), the result
#'   carries the attributes `ifn_campagne`, `ifn_millesime` (e.g. `"2005-2024"`)
#'   and `ifn_date` (modification time of the archive read, `POSIXct`).
#'
#' @section Lifecycle:
#' Experimental (spec 076, lot 3).
#' @seealso [ifn_mortalite()], [production_valeur()].
#' @export
#' @examples
#' \dontrun{
#' ifn_accroissement_diametre(ser = "C30")
#' }
ifn_accroissement_diametre <- function(ser = NULL, greco = NULL, campagne = NULL, sains = TRUE,
                                       min_plac = .vr_param_ifn("min_plac"), arbres = NULL,
                                       branches_mortes_codes = .vr_param_ifn("branches_mortes_codes")) {
  out <- .ifn_accroissement_calcul(ser, greco, campagne, sains, min_plac, arbres, branches_mortes_codes)
  .ifn_attacher_archive(out, arbres)
}

.ifn_accroissement_calcul <- function(ser, greco, campagne, sains, min_plac, arbres, branches_mortes_codes) {
  a <- .ifn_arbres_preparer(arbres, c("C13", "IR5", "W", "V"))
  requis <- c("IDP", "ESPAR", "SER", "VEGET", "C13", "IR5", "W")
  manque <- setdiff(requis, names(a))
  if (length(manque)) {
    cli::cli_abort(sprintf("IFN trees: missing column(s) %s.", paste(manque, collapse = ", ")))
  }
  if (isTRUE(sains)) {
    filtre <- c("ACCI", "MORTB", "LIB")
    absent <- setdiff(filtre, names(a))
    if (length(absent)) {
      rlang::abort(sprintf("Healthy-tree filter unavailable: missing column(s) %s.",
                           paste(absent, collapse = ", ")),
                   class = "nemeton_ifn_filtre_sain_indisponible", call = NULL)
    }
  }
  if (!"V" %in% names(a)) a$V <- NA_real_
  a$ESPAR <- as.character(a$ESPAR)
  a <- a[!is.na(a$VEGET) & as.character(a$VEGET) == "0" & !is.na(a$C13) & a$C13 > 0 &
           !is.na(a$W) & a$W > 0 & !is.na(a$SER) & a$SER != "", , drop = FALSE]   # W = 0 : poids nul, 0/0 en moyenne
  if (!is.null(campagne)) a <- a[a$CAMPAGNE %in% as.character(campagne), , drop = FALSE]
  vide <- data.frame(ser = character(), essence = character(), classe_diametre_cm = numeric(),
                     accroissement_cm_an = numeric(), convention_classe = character(),
                     grandeur = character(), ecorce = character(), source = character(),
                     n_arbres = integer(), n_placettes = integer(), niveau = character(),
                     stringsAsFactors = FALSE)
  if (!nrow(a)) return(vide)
  # Imputation de IR5 sur tous les vivants (cascade de la production), avant le filtre sain.
  p <- .ifn_production_arbres(a)
  p <- p[!p$recrute & !is.na(p$c_passe), , drop = FALSE]
  if (isTRUE(sains)) {
    ok <- !is.na(p$ACCI) & as.character(p$ACCI) == "0" &
      !is.na(p$MORTB) & as.character(p$MORTB) %in% as.character(branches_mortes_codes) &
      !is.na(p$LIB) & as.character(p$LIB) == "2"
    p <- p[ok, , drop = FALSE]
  }
  if (!nrow(p)) return(vide)
  # Accroissement : 40 * IR5 equivalent = 100 * (C13 - C_passe) / (2 pi) * 2 / 5 (cm/an)
  p$acc <- 40 * (p$C13 - p$c_passe) / (2 * pi)
  p$d_passe <- p$c_passe / pi * 100
  p$classe <- 5 * floor(p$d_passe / 5)
  camp <- sort(unique(stats::na.omit(p$CAMPAGNE)))
  src <- sprintf("IFN, campagne %s, %s, IR5 imput\u00e9",
                 if (length(camp)) paste(camp, collapse = "-") else "inconnue",
                 if (isTRUE(sains)) "arbres sains" else "tous arbres")
  # Trois niveaux agreges d'un coup (somme ponderee, effectifs, placettes distinctes) : la cascade
  # choisit ensuite par cellule ; pas de boucle sur les cellules (la table nationale en a des milliers).
  agreger <- function(cle) {
    s <- rowsum(cbind(p$W * p$acc, p$W, 1), cle)
    u <- unique(data.frame(cle = cle, idp = p$IDP, stringsAsFactors = FALSE))
    np <- table(u$cle)
    data.frame(cle = rownames(s), acc = s[, 1] / s[, 2], n_arbres = as.integer(s[, 3]),
               n_placettes = as.integer(np[rownames(s)]), stringsAsFactors = FALSE)
  }
  cel <- paste(p$ESPAR, format(p$classe, trim = TRUE), sep = "|")
  n_ser <- agreger(paste(p$SER, cel, sep = "|"))
  n_gre <- agreger(paste(p$GRECO, cel, sep = "|"))
  n_nat <- agreger(cel)
  parts <- strsplit(n_ser$cle, "|", fixed = TRUE)
  ser_l <- vapply(parts, `[`, "", 1L)
  esp_l <- vapply(parts, `[`, "", 2L)
  cla_c <- vapply(parts, `[`, "", 3L)
  greco_l <- p$GRECO[match(ser_l, p$SER)]
  g <- n_gre[match(paste(greco_l, esp_l, cla_c, sep = "|"), n_gre$cle), ]
  n <- n_nat[match(paste(esp_l, cla_c, sep = "|"), n_nat$cle), ]
  ok_ser <- n_ser$n_placettes >= min_plac
  ok_gre <- !ok_ser & !is.na(g$n_placettes) & g$n_placettes >= min_plac
  choix <- ifelse(ok_ser, "ser", ifelse(ok_gre, "greco", "national"))
  pick <- function(col) ifelse(choix == "ser", n_ser[[col]], ifelse(choix == "greco", g[[col]], n[[col]]))
  # Les filtres `ser` / `greco` ne portent que sur les lignes de sortie : la cascade a vu toutes les donnees.
  garde <- rep(TRUE, length(ser_l))
  if (!is.null(ser)) garde <- garde & ser_l %in% ser
  if (!is.null(greco)) garde <- garde & greco_l %in% greco
  out <- data.frame(ser = ser_l, essence = esp_l, classe_diametre_cm = as.numeric(cla_c),
                    accroissement_cm_an = pick("acc"), convention_classe = "borne_inf",
                    grandeur = "diametre", ecorce = "sur_ecorce", source = src,
                    n_arbres = pick("n_arbres"), n_placettes = pick("n_placettes"), niveau = choix,
                    stringsAsFactors = FALSE)
  out <- out[garde, , drop = FALSE]
  out <- out[order(out$ser, out$essence, out$classe_diametre_cm), , drop = FALSE]
  rownames(out) <- NULL
  out
}

# ---------------------------------------------------------------------------
# Mortalite par revisite (spec 076 par. 4.3 et 6.2)
# ---------------------------------------------------------------------------

# Codes VEGET5 (campagnes 2019 et suivantes ; "A" = chablis avant 2019).
.IFN_VEGET5_PIED <- "M"
.IFN_VEGET5_CHABLIS <- c("1", "2", "A")
.IFN_VEGET5_VIVANT <- "0"
.IFN_VEGET5_NON_RETROUVE <- c("N", "T")

# Arbres de premiere visite avec l'etat de revisite (cle (IDP, A)), classes :
# vivant / pied / chablis / non_retrouve ; les coupes (6, 7) et les codes inconnus sortent.
.ifn_mortalite_arbres <- function(arbres, campagne) {
  a <- .ifn_arbres_preparer(arbres, c("V", "W"))
  requis <- c("IDP", "A", "ESPAR", "SER", "VEGET", "VEGET5", "V", "W")
  manque <- setdiff(requis, names(a))
  if (length(manque)) {
    rlang::abort(sprintf("IFN mortality: missing column(s) %s.", paste(manque, collapse = ", ")),
                 class = "nemeton_ifn_mortalite_colonne", call = NULL)
  }
  a$ESPAR <- as.character(a$ESPAR)
  a$VEGET5 <- trimws(as.character(a$VEGET5))
  a$VEGET5[a$VEGET5 == ""] <- NA_character_
  cle <- paste(a$IDP, a$A)
  rev <- a[!is.na(a$VEGET5), , drop = FALSE]
  rev <- rev[!duplicated(paste(rev$IDP, rev$A)), , drop = FALSE]
  base <- a[!is.na(a$VEGET) & as.character(a$VEGET) == "0" & !is.na(a$V) & !is.na(a$W) &
              !is.na(a$SER) & a$SER != "", , drop = FALSE]
  base <- base[!duplicated(paste(base$IDP, base$A)), , drop = FALSE]
  i <- match(paste(base$IDP, base$A), paste(rev$IDP, rev$A))
  base$etat <- rev$VEGET5[i]
  base$camp_rev <- rev$CAMPAGNE[i]
  base <- base[!is.na(base$etat), , drop = FALSE]
  # Revisites 2015 et suivantes seulement (avant, la 2e visite n'est pas exhaustive).
  cr <- suppressWarnings(as.integer(base$camp_rev))
  base <- base[is.na(cr) | cr >= 2015L, , drop = FALSE]
  if (!is.null(campagne)) base <- base[base$camp_rev %in% as.character(campagne), , drop = FALSE]
  base$classe <- ifelse(base$etat %in% .IFN_VEGET5_VIVANT, "vivant",
                 ifelse(base$etat %in% .IFN_VEGET5_PIED, "pied",
                 ifelse(base$etat %in% .IFN_VEGET5_CHABLIS, "chablis",
                 ifelse(base$etat %in% .IFN_VEGET5_NON_RETROUVE, "non_retrouve", NA_character_))))
  base[!is.na(base$classe), , drop = FALSE]
}

# Estimateur de rapport sur les placettes d'un ensemble d'arbres (par. 6.2). NULL sans placette.
.ifn_mortalite_estimer <- function(d, fenetre_ans) {
  d$wv <- d$W * d$V
  v <- d[d$classe != "non_retrouve", , drop = FALSE]   # N, T hors du denominateur comme du numerateur
  if (!nrow(v)) return(NULL)
  v$idp <- paste(v$CAMPAGNE, v$IDP)
  x <- tapply(v$wv, v$idp, sum)
  yp <- tapply(ifelse(v$classe == "pied", v$wv, 0), v$idp, sum)
  yc <- tapply(ifelse(v$classe == "chablis", v$wv, 0), v$idp, sum)
  garde <- !is.na(x) & x > 0
  x <- as.numeric(x[garde]); yp <- as.numeric(yp[garde]); yc <- as.numeric(yc[garde])
  n <- length(x)
  if (!n) return(NULL)
  y <- (yp + yc) / fenetre_ans
  r <- sum(y) / sum(x)
  se <- if (n >= 2L) sqrt(sum((y - r * x)^2) / (n * (n - 1) * mean(x)^2)) else NA_real_
  tq <- if (n >= 2L) stats::qt(0.975, n - 1L) else NA_real_
  list(m_pied = sum(yp) / fenetre_ans / sum(x), m_chablis = sum(yc) / fenetre_ans / sum(x),
       m_total = r, se = se,
       ic_bas = if (is.na(se)) NA_real_ else max(0, r - tq * se),
       ic_haut = if (is.na(se)) NA_real_ else r + tq * se,
       n_placettes = n)
}


# Cascade SER -> GRECO -> national sur un jeu d'arbres `d` (une essence, ou un groupe) ; les
# estimations GRECO et nationale sont mises en cache (elles ne dependent pas de la SER).
# Rend une fonction (s, gr) -> list(r, niveau, d), ou NULL si aucun niveau n'a de placette.
.ifn_mortalite_cascade <- function(d, min_plac, fenetre_ans) {
  cache <- new.env(parent = emptyenv())
  estimer <- function(cle, sous) {
    if (is.null(cache[[cle]])) cache[[cle]] <- list(r = .ifn_mortalite_estimer(sous(), fenetre_ans))
    cache[[cle]]$r
  }
  function(s, gr) {
    for (nm in c("ser", "greco", "national")) {
      r <- switch(nm,
        ser = estimer(paste0("s|", s), function() d[!is.na(d$SER) & d$SER == s, , drop = FALSE]),
        greco = estimer(paste0("g|", gr), function() d[!is.na(d$GRECO) & d$GRECO %in% gr, , drop = FALSE]),
        national = estimer("n", function() d))
      if (is.null(r)) next
      if (nm == "national" || r$n_placettes >= min_plac) {
        dd <- switch(nm, ser = d[!is.na(d$SER) & d$SER == s, , drop = FALSE],
                     greco = d[!is.na(d$GRECO) & d$GRECO %in% gr, , drop = FALSE], national = d)
        return(list(r = r, niveau = nm, d = dd))
      }
    }
    NULL
  }
}

# Resolveur (essence, SER, GRECO) -> estimation, avec repli sur le groupe d'essences (niveau "groupe").
.ifn_mortalite_resolveur <- function(dat, min_plac, fenetre_ans) {
  fac <- new.env(parent = emptyenv())
  obtenir <- function(cle, sel) {
    if (is.null(fac[[cle]])) fac[[cle]] <- .ifn_mortalite_cascade(sel(), min_plac, fenetre_ans)
    fac[[cle]]
  }
  function(e, s, gr) {
    res <- obtenir(paste0("e|", e), function() dat[!is.na(dat$ESPAR) & dat$ESPAR == e, , drop = FALSE])(s, gr)
    if (is.null(res)) {
      g <- .ifn_groupe_espar(e)
      res <- obtenir(paste0("g|", g), function() dat[dat$grp == g, , drop = FALSE])(s, gr)
      if (!is.null(res)) res$niveau <- "groupe"
    }
    res
  }
}

#' IFN mortality by species and SER, from the revisit state of the trees
#'
#' @description
#' Annual mortality (share of the live volume per year) from the IFN `ARBRE`
#' table, **per revisit**: trees alive at the first visit (`VEGET = 0`) and
#' their state five years later (`VEGET5`), with the volume `V` and weight `W`
#' of the **first-visit row**, key `(IDP, A)` (spec 076, lot 3, sections 4.3 and
#' 6.2). Revisits from 2015 only. One row per **species x SER**.
#'
#' * `m_pied`: dead standing (`M`); `m_chablis`: windthrow (`1`, `2`, and `A`
#'   before 2019), **kept apart** (the IGN excludes it from the mortality flux
#'   since the 2020 results); `m_total` is their sum.
#' * **Baseline (D54, a nemeton convention, provisional, not an IGN
#'   definition).** `m_fond` is the standing mortality (`M`) of the reference
#'   window `campagne_ref` (default 2015-2017, before the bark-beetle crisis),
#'   by species x SER, with its own cascade (`niveau_fond`). `m_cata =
#'   max(m_pied - m_fond, 0) + m_chablis` of the current period. `NA`, never
#'   zero, when the reference window has no plot. Storm and drought are not
#'   separated. The interval of `m_cata` (`m_cata_ic_bas`, `m_cata_ic_haut`)
#'   is that of `m_total` shifted by the part of the baseline it contains
#'   (`min(m_pied, m_fond)`), floored at 0; the variance of `m_fond` is
#'   ignored. The current period is `campagne`; by default (D86) the revisits
#'   **after** `campagne_ref` (with 2015-2017: 2018 and later), so that the
#'   baseline is not diluted. A `campagne` that overlaps `campagne_ref` gives a
#'   warning of class `nemeton_ifn_periode_recouvrement` (not an error).
#' * Felled trees (`6`, `7`) are never mortality. `N` and `T` (not found, broken
#'   or lost) are neither dead nor alive: they are left out of numerator and
#'   denominator and counted in `n_non_retrouves`.
#' * Volume is **not** updated for growth; the mean is smoothed over
#'   `fenetre_ans` (the date of death inside the interval is unknown). `BOIS_MORT`
#'   is not mortality. There is no cause of death in the export. Only trees dead
#'   and still standing are counted: `m` is under-estimated, mostly for spruce.
#' * Ratio estimator over plots, `Var(R) = sum (y - R x)^2 / (n (n - 1) mean(x)^2)`,
#'   `R +/- t(n - 1) SE` floored at 0; it assumes simple random sampling. The
#'   weights `W` are recomputed by nemeton (the IGN warns that the export does
#'   not provide them for inventory results).
#'
#' Cascade per species and SER: SER, then GRECO, then national, according to
#' `min_plac` (national is always accepted). A species absent everywhere falls
#' back to its group (`niveau = "groupe"`, a new rule), then to `NA`, never to
#' zero. The output can be passed as is to the `mortalite` argument of the risk
#' functions.
#'
#' @param ser,greco Optional SER / GRECO codes. They filter the output rows only:
#'   the cascades (current period and baseline) are computed on all the data.
#'   With `ser = NULL`, one row per species present in each SER.
#' @param campagne Optional revisit campaign year(s) of the current period.
#'   Default: the revisits after `campagne_ref`.
#' @param min_plac Minimum number of plots for a level to be used. Default:
#'   `min_plac` of `vr_risque_parametres.yml` (`30`).
#' @param fenetre_ans Length of the revisit interval, years. Default:
#'   `fenetre_ans` of `vr_risque_parametres.yml` (`5`).
#' @param arbres Optional data.frame of the `ARBRE` table (with `SER`, `GRECO`,
#'   `CAMPAGNE`, `A`) to use instead of reading the IFN export (tests).
#' @param essence Optional ESPAR code(s) to restrict to: one row per species x
#'   SER (cross product).
#' @param campagne_ref Revisit campaign years of the baseline window. Default
#'   `2015:2017`.
#'
#' @return A data.frame: `essence`, `ser`, `m_pied`, `m_chablis`, `m_total`
#'   (per year, volume), `m_fond`, `m_cata`, `m_cata_ic_bas`, `m_cata_ic_haut`,
#'   `se`, `ic_bas`, `ic_haut`, `n_placettes`, `niveau` (`"ser"`, `"greco"`,
#'   `"national"`, `"groupe"`, or `NA`), `niveau_fond`, `n_placettes_fond`,
#'   `n_non_retrouves`, `campagne`, `campagne_ref`, `fenetre_ans`, `source`. A
#'   missing column of `ARBRE` is an error of class `nemeton_ifn_mortalite_colonne`.
#'   When the trees are read from the IFN export (`arbres = NULL`), the result
#'   carries the attributes `ifn_campagne`, `ifn_millesime` (e.g. `"2005-2024"`)
#'   and `ifn_date` (modification time of the archive read, `POSIXct`).
#'
#' @section Lifecycle:
#' Experimental (spec 076, lot 3).
#' @seealso [ifn_accroissement_diametre()].
#' @export
#' @examples
#' \dontrun{
#' ifn_mortalite(ser = "C30")
#' }
ifn_mortalite <- function(ser = NULL, greco = NULL, campagne = NULL,
                          min_plac = .vr_param_ifn("min_plac"),
                          fenetre_ans = .vr_param_ifn("fenetre_ans"), arbres = NULL, essence = NULL,
                          campagne_ref = 2015:2017) {
  out <- .ifn_mortalite_calcul(ser, greco, campagne, min_plac, fenetre_ans, arbres, essence, campagne_ref)
  .ifn_attacher_archive(out, arbres)
}

.ifn_mortalite_calcul <- function(ser, greco, campagne, min_plac, fenetre_ans, arbres, essence, campagne_ref) {
  tout <- .ifn_mortalite_arbres(arbres, NULL)
  tout$grp <- .ifn_groupe_espar(tout$ESPAR)
  ref <- tout[tout$camp_rev %in% as.character(campagne_ref), , drop = FALSE]
  if (is.null(campagne)) {
    # D86 : par defaut, les seules revisites posterieures a la fenetre de reference (sinon l'exces est dilue)
    cr <- suppressWarnings(as.integer(tout$camp_rev))
    b <- tout[!is.na(cr) & cr > max(as.integer(campagne_ref)), , drop = FALSE]
  } else {
    b <- tout[tout$camp_rev %in% as.character(campagne), , drop = FALSE]
    commun <- intersect(as.character(campagne), as.character(campagne_ref))
    if (length(commun)) {
      rlang::warn(sprintf(paste0("IFN mortality: the current period (campagne) overlaps the baseline window ",
                                 "(campagne_ref) on %s; m_cata is diluted."), paste(commun, collapse = ", ")),
                  class = "nemeton_ifn_periode_recouvrement")
    }
  }
  src <- paste0("IFN, ARBRE, revisites par VEGET / VEGET5, volume de 1re visite non actualise, ",
                "poids W recalcules (non fournis par l'export), tirage aleatoire simple, N et T a part ; ",
                "m_fond = mortalite sur pied de la fenetre de reference, m_cata = exces + chablis ",
                "(convention nemeton, provisoire, D54)")
  camp_ref <- paste(as.character(campagne_ref), collapse = ",")
  # paires (essence, SER) : celles des donnees, ou l'essence demandee dans chaque SER
  sers <- if (is.null(ser)) sort(unique(b$SER)) else as.character(ser)
  if (is.null(essence)) {
    paires <- unique(b[b$SER %in% sers, c("ESPAR", "SER"), drop = FALSE])
    paires <- paires[!is.na(paires$ESPAR), , drop = FALSE]
    paires <- paires[order(paires$ESPAR, paires$SER), , drop = FALSE]
    if (!nrow(paires)) paires <- data.frame(ESPAR = NA_character_, SER = sers[1L], stringsAsFactors = FALSE)
  } else {
    # produit croise essence x SER (pas de recyclage)
    paires <- expand.grid(ESPAR = as.character(essence), SER = sers, stringsAsFactors = FALSE)
    paires <- paires[order(paires$ESPAR, paires$SER), , drop = FALSE]
  }
  # `greco` ne filtre que les lignes de sortie : les cascades ont vu toutes les donnees
  if (!is.null(greco)) paires <- paires[tout$GRECO[match(paires$SER, tout$SER)] %in% greco, , drop = FALSE]
  if (!nrow(paires)) paires <- data.frame(ESPAR = NA_character_, SER = NA_character_, stringsAsFactors = FALSE)
  res_cour <- .ifn_mortalite_resolveur(b, min_plac, fenetre_ans)
  res_ref <- .ifn_mortalite_resolveur(ref, min_plac, fenetre_ans)
  gr_de <- function(s) tout$GRECO[match(s, tout$SER)]
  na_r <- list(m_pied = NA_real_, m_chablis = NA_real_, m_total = NA_real_, se = NA_real_,
               ic_bas = NA_real_, ic_haut = NA_real_, n_placettes = 0L)
  lignes <- lapply(seq_len(nrow(paires)), function(i) {
    e <- paires$ESPAR[i]; s <- paires$SER[i]; gr <- gr_de(s)
    rc <- if (is.na(e)) NULL else res_cour(e, s, gr)
    rf <- if (is.na(e)) NULL else res_ref(e, s, gr)
    r <- if (is.null(rc)) na_r else rc$r
    m_fond <- if (is.null(rf)) NA_real_ else rf$r$m_pied
    m_cata <- if (is.na(m_fond) || is.na(r$m_pied)) NA_real_ else max(r$m_pied - m_fond, 0) + r$m_chablis
    dec <- if (is.na(m_cata)) NA_real_ else min(r$m_pied, m_fond)   # part de la ligne de base dans m_total
    data.frame(essence = e, ser = s, m_pied = r$m_pied, m_chablis = r$m_chablis, m_total = r$m_total,
               m_fond = m_fond, m_cata = m_cata,
               m_cata_ic_bas = if (is.na(dec) || is.na(r$ic_bas)) NA_real_ else max(0, r$ic_bas - dec),
               m_cata_ic_haut = if (is.na(dec) || is.na(r$ic_haut)) NA_real_ else max(0, r$ic_haut - dec),
               se = r$se, ic_bas = r$ic_bas, ic_haut = r$ic_haut, n_placettes = r$n_placettes,
               niveau = if (is.null(rc)) NA_character_ else rc$niveau,
               niveau_fond = if (is.null(rf)) NA_character_ else rf$niveau,
               n_placettes_fond = if (is.null(rf)) 0L else rf$r$n_placettes,
               n_non_retrouves = if (is.null(rc)) 0L else sum(rc$d$classe == "non_retrouve"),
               campagne = if (is.null(rc)) "" else paste(sort(unique(stats::na.omit(rc$d$camp_rev))), collapse = ","),
               campagne_ref = camp_ref, fenetre_ans = fenetre_ans, source = src, stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, lignes)
  rownames(out) <- NULL
  out
}
