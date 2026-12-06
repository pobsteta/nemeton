# Spec 076 (mission 191) : inventaire de placettes d'un projet -> tableau d'inventaire du
# par. 7. Aucune valeur n'est inventee : surface de placette, tarif et surface d'UGF viennent
# du projet ou de l'appelant ; sinon la ligne est ecartee (avertissement) ou l'appel s'arrete.

.vr_inv_colonnes <- c("id_ugf", "surface_ugf_ha", "date_inventaire", "mode_inventaire",
                      "essence", "diametre_cm", "classe_diametre_cm", "volume_m3",
                      "nb_tiges", "id_placette", "surface_placette_m2", "poids",
                      "strate", "qualite")

.vr_inv_erreur <- function(classe, message) {
  rlang::abort(message, class = c(paste0("nemeton_vr_", classe), "nemeton_vr_inventaire"),
               call = NULL)
}

.vr_inv_vide <- function() {
  data.frame(id_ugf = character(0), surface_ugf_ha = numeric(0),
             date_inventaire = as.Date(character(0)), mode_inventaire = character(0),
             essence = character(0), diametre_cm = numeric(0),
             classe_diametre_cm = numeric(0), volume_m3 = numeric(0),
             nb_tiges = integer(0), id_placette = character(0),
             surface_placette_m2 = numeric(0), poids = numeric(0),
             strate = character(0), qualite = character(0), stringsAsFactors = FALSE)
}

# Lit les couches placette(s) et arbre(s) : chemin de GeoPackage ou liste de data.frame.
.vr_inv_lire_couches <- function(projet) {
  noms_p <- c("placettes", "placette")
  noms_a <- c("arbres", "arbre")
  if (is.character(projet) && length(projet) == 1L) {
    if (!file.exists(projet)) {
      .vr_inv_erreur("inventaire_projet_introuvable", paste0("Project file not found: ", projet))
    }
    couches <- sf::st_layers(projet)$name
    lire <- function(noms) {
      n <- intersect(noms, couches)
      if (!length(n)) return(NULL)
      d <- sf::st_read(projet, layer = n[1], quiet = TRUE)
      as.data.frame(sf::st_drop_geometry(d), stringsAsFactors = FALSE)
    }
    return(list(placettes = lire(noms_p), arbres = lire(noms_a)))
  }
  if (is.list(projet) && !is.data.frame(projet)) {
    prends <- function(noms) {
      n <- intersect(noms, names(projet))
      if (!length(n)) return(NULL)
      d <- projet[[n[1]]]
      if (inherits(d, "sf")) d <- sf::st_drop_geometry(d)
      as.data.frame(d, stringsAsFactors = FALSE)
    }
    return(list(placettes = prends(noms_p), arbres = prends(noms_a)))
  }
  .vr_inv_erreur("inventaire_projet_type",
                 "`projet` must be a GeoPackage path or a list with layers `placettes` and `arbres`.")
}

# Campagnes : dates triees, nouvelle campagne quand l'ecart depasse `ecart_max_jours`.
.vr_inv_campagnes <- function(dates, ecart_max_jours) {
  u <- sort(unique(dates[!is.na(dates)]))
  camp <- cumsum(c(TRUE, as.numeric(diff(u)) > ecart_max_jours))
  data.frame(date = u, campagne = camp)
}

#' Inventory table of the "Value & risk" tab, from a project's plots
#'
#' Converts the plot inventory of a project (layers \code{placettes} and
#' \code{arbres}, or \code{placette} and \code{arbre}, video inventory merged
#' included) into the inventory table of spec 076 section 7, one row per tree
#' (\code{mode = "plein"}) or per plot, species and 5 cm class
#' (\code{mode = "echantillon"}). Nothing is invented: a plot without surface,
#' a tree without species or diameter, a stand without surface are reported,
#' never guessed. The function reads the layers only; it never reads the
#' application database or \code{sommieR}, and writes nothing.
#'
#' @section Species codes:
#' The code of the tree layer (\code{espece}) is resolved by
#' \code{\link{resoudre_espar}} (IFN code, four-letter code, Latin name or
#' French label), then translated to the four-letter code (\code{code_p1}) of
#' \code{\link{ifn_espar_correspondance}}; a known four-letter code passes
#' unchanged. The stand classes of \code{\link{list_species_classes}}
#' (\code{essence_chenaie}...) are not species and have no correspondence. A
#' code without correspondence gives \code{NA} and the warning
#' \code{nemeton_vr_essence_sans_correspondance}; the row is kept with
#' \code{essence = NA}. \code{essences} overrides.
#'
#' @section Choice of \code{t0} and \code{t1} (by \code{date_visite}):
#' The visit dates of the plots are sorted; a gap larger than
#' \code{ecart_max_jours} days starts a new inventory (campaign). The date of
#' an inventory is the \strong{last} visit date of its campaign. \code{t1} is
#' the latest campaign and \code{t0} the campaign just before it (\code{NULL}
#' when there is only one). A plot with no \code{date_visite} is set aside
#' (reason \code{sans_date}). When a \code{plot_id} is visited in two
#' campaigns, its trees are attributed by their own \code{date_visite}
#' column; without it the call stops (\code{nemeton_vr_inventaire_ambigu}).
#'
#' @section Column by column:
#' \itemize{
#'   \item \code{id_ugf}: column \code{id_ugf} (or \code{ug_id}) of the plot
#'     layer, else the only \code{id_ugf} of \code{ugf} when it has one row.
#'   \item \code{surface_ugf_ha}: \code{ugf$surface_ugf_ha} (required, > 0).
#'   \item \code{date_inventaire}: see above; \code{mode_inventaire}: the
#'     \code{mode} argument.
#'   \item \code{essence}: \code{espece} of the tree layer, translated by
#'     \code{essences} (named vector) when given. Trees without species are
#'     set aside (\code{sans_essence}).
#'   \item \code{diametre_cm} / \code{classe_diametre_cm}: \code{dbh_cm}; class
#'     = lower bound of the 5 cm class, bounds included. A tree without
#'     diameter (or <= 0) is set aside (\code{sans_diametre}).
#'   \item \code{volume_m3}: column \code{volume_m3} of the tree layer if
#'     present, else \code{tarif(essence, diametre_cm, h_m)} (m3 per tree); with
#'     neither the call stops (\code{nemeton_vr_tarif_manquant}). No tariff
#'     is built in. In \code{"echantillon"} mode the volume is summed per plot,
#'     species and class.
#'   \item \code{surface_placette_m2}: column of the plot layer, else
#'     \code{pi * rayon_m^2} when the plot has a radius, else the
#'     \code{surface_placette_m2} argument; none: plot set aside
#'     (\code{sans_surface}, warning \code{nemeton_vr_placette_sans_surface}).
#'   \item \code{poids} (ha represented): column of the plot layer, else the
#'     UGF surface shared equally between its plots (self-weighting plan).
#'   \item \code{strate}: kept when present; \code{qualite}: in
#'     \code{"plein"} mode only.
#' }
#' Only living trees are kept (\code{statut} \code{"vivant"} or missing). Only
#' the main layers are read, never \code{*_alternatives}.
#'
#' @param projet Path of a GeoPackage, or a list with data frames
#'   \code{placettes} and \code{arbres} (singular names accepted).
#' @param ugf Data frame with \code{id_ugf} and \code{surface_ugf_ha} (> 0).
#' @param mode \code{"echantillon"} (default, the plots are a sample) or
#'   \code{"plein"} (every tree of the UGF is in the layer).
#' @param tarif Function \code{(essence, diametre_cm, h_m)} returning the
#'   volume in m3 per tree (e.g. \code{\link{tarif_schaeffer_ifn}}); used only
#'   when the tree layer has no \code{volume_m3}, which always wins. \code{NA}
#'   volumes from the tariff are kept as \code{NA}.
#' @param surface_placette_m2 Surface (m2) for plots that have none;
#'   \code{NULL} (default) sets them aside.
#' @param essences Named character vector \code{c(code_projet = "CODE")}
#'   overriding the default correspondence (section Species codes).
#' @param ecart_max_jours Gap (days) between two inventories. Default 180.
#'
#' @return A list: \code{t0} and \code{t1} (data frames with the columns of
#'   section 7, \code{t0} \code{NULL} without an earlier inventory),
#'   \code{dates} (\code{t0}, \code{t1}), \code{campagnes} (all inventories
#'   found) and \code{ecartes} (data frame \code{type}, \code{id},
#'   \code{motif} of what was set aside). A project without inventory gives
#'   an empty \code{t1} and the warning \code{nemeton_vr_inventaire_vide}.
#'
#' @section Lifecycle:
#' Experimental (spec 076, lot 1).
#'
#' @examples
#' projet <- list(
#'   placettes = data.frame(plot_id = c("P1", "P2"), id_ugf = "U1",
#'                          date_visite = "2024-05-10", surface_placette_m2 = 706.9),
#'   arbres = data.frame(plot_id = "P1", tree_id = "1", espece = "CHSE",
#'                       dbh_cm = 32, volume_m3 = 0.9))
#' inv <- inventaire_depuis_projet(projet, ugf = data.frame(id_ugf = "U1", surface_ugf_ha = 5))
#' inv$t1
#'
#' @export
inventaire_depuis_projet <- function(projet, ugf, mode = c("echantillon", "plein"),
                                     tarif = NULL, surface_placette_m2 = NULL,
                                     essences = NULL, ecart_max_jours = 180) {
  mode <- match.arg(mode)
  if (!is.data.frame(ugf) || !all(c("id_ugf", "surface_ugf_ha") %in% names(ugf))) {
    .vr_inv_erreur("surface_ugf_manquante",
                   "`ugf` must be a data frame with columns `id_ugf` and `surface_ugf_ha`.")
  }
  if (anyNA(ugf$surface_ugf_ha) || any(ugf$surface_ugf_ha <= 0)) {
    .vr_inv_erreur("surface_ugf_manquante", "`surface_ugf_ha` must be > 0 for every UGF.")
  }
  ugf$id_ugf <- as.character(ugf$id_ugf)
  couches <- .vr_inv_lire_couches(projet)
  pl <- couches$placettes
  ar <- couches$arbres
  ecartes <- data.frame(type = character(0), id = character(0), motif = character(0),
                        stringsAsFactors = FALSE)
  ecarter <- function(type, id, motif) {
    if (length(id)) {
      ecartes <<- rbind(ecartes, data.frame(type = type, id = as.character(id), motif = motif,
                                            stringsAsFactors = FALSE))
    }
  }
  vide <- function() {
    .vr_avertir("nemeton_vr_inventaire_vide", "The project has no plot inventory.")
    list(t0 = NULL, t1 = .vr_inv_vide(), dates = list(t0 = as.Date(NA), t1 = as.Date(NA)),
         campagnes = data.frame(campagne = integer(0), date_inventaire = as.Date(character(0))),
         ecartes = ecartes)
  }
  if (is.null(pl) || !nrow(pl) || is.null(ar) || !nrow(ar)) return(vide())
  if (!all(c("plot_id", "date_visite") %in% names(pl)) || !"plot_id" %in% names(ar)) {
    .vr_inv_erreur("inventaire_projet_type", "Layers need `plot_id` and plots need `date_visite`.")
  }

  pl$plot_id <- as.character(pl$plot_id)
  ar$plot_id <- as.character(ar$plot_id)
  pl$.date <- as.Date(pl$date_visite)
  # Placette sans date : ecartee.
  ecarter("placette", pl$plot_id[is.na(pl$.date)], "sans_date")
  pl <- pl[!is.na(pl$.date), , drop = FALSE]
  if (!nrow(pl)) return(vide())

  # Campagnes et choix de t0 / t1.
  camp <- .vr_inv_campagnes(pl$.date, ecart_max_jours)
  pl$.camp <- camp$campagne[match(pl$.date, camp$date)]
  fin <- as.Date(tapply(as.numeric(pl$.date), pl$.camp, max), origin = "1970-01-01")
  campagnes <- data.frame(campagne = as.integer(names(fin)), date_inventaire = unname(fin))
  c1 <- max(campagnes$campagne)
  c0 <- if (c1 > 1L) c1 - 1L else NA_integer_

  # Rattachement des arbres a une campagne.
  nb_camp <- tapply(pl$.camp, pl$plot_id, function(x) length(unique(x)))
  dup <- names(nb_camp)[nb_camp > 1L]
  if ("date_visite" %in% names(ar)) {
    ar$.camp <- camp$campagne[match(as.Date(ar$date_visite), camp$date)]
    # Arbre sans date propre : campagne de sa placette si elle n'en a qu'une.
    camp_unique <- tapply(pl$.camp, pl$plot_id, function(x) if (length(unique(x)) == 1L) x[1] else NA_integer_)
    manque <- is.na(ar$.camp)
    ar$.camp[manque] <- as.integer(camp_unique[ar$plot_id[manque]])
  } else {
    if (length(dup)) {
      .vr_inv_erreur("inventaire_ambigu", paste0(
        "Plot(s) visited in several inventories and trees without `date_visite`: ",
        paste(dup, collapse = ", "), "."))
    }
    ar$.camp <- pl$.camp[match(ar$plot_id, pl$plot_id)]
  }

  construire <- function(k) {
    p <- pl[pl$.camp == k, , drop = FALSE]
    # Une ligne par placette (derniere visite de la campagne).
    p <- p[order(p$.date), , drop = FALSE]
    p <- p[!duplicated(p$plot_id, fromLast = TRUE), , drop = FALSE]
    date_inv <- campagnes$date_inventaire[campagnes$campagne == k]
    ug_col <- intersect(c("id_ugf", "ug_id"), names(p))
    p$.ugf <- if (length(ug_col)) as.character(p[[ug_col[1]]]) else NA_character_
    if (all(is.na(p$.ugf)) && nrow(ugf) == 1L) p$.ugf <- ugf$id_ugf
    sans_ugf <- is.na(p$.ugf) | !p$.ugf %in% ugf$id_ugf
    if (any(sans_ugf)) {
      ecarter("placette", p$plot_id[sans_ugf], "ugf_inconnue")
      .vr_avertir("nemeton_vr_placette_sans_ugf",
                  paste0(sum(sans_ugf), " plot(s) without a known UGF set aside."))
    }
    # Surface de la placette : colonne, sinon rayon, sinon argument.
    s <- if ("surface_placette_m2" %in% names(p)) as.numeric(p$surface_placette_m2) else rep(NA_real_, nrow(p))
    if ("rayon_m" %in% names(p)) {
      r <- as.numeric(p$rayon_m)
      i <- is.na(s) & !is.na(r) & r > 0
      s[i] <- pi * r[i]^2
    }
    if (!is.null(surface_placette_m2)) s[is.na(s)] <- surface_placette_m2
    sans_s <- is.na(s) | s <= 0
    if (any(sans_s & !sans_ugf)) {
      ecarter("placette", p$plot_id[sans_s & !sans_ugf], "sans_surface")
      .vr_avertir("nemeton_vr_placette_sans_surface",
                  paste0(sum(sans_s & !sans_ugf), " plot(s) without surface set aside."))
    }
    p$.s <- s
    p <- p[!sans_ugf & !sans_s, , drop = FALSE]
    a <- ar[!is.na(ar$.camp) & ar$.camp == k & ar$plot_id %in% p$plot_id, , drop = FALSE]
    if (!nrow(p)) return(.vr_inv_vide())

    # Arbres : vivants, essence et diametre connus.
    if ("statut" %in% names(a)) a <- a[is.na(a$statut) | a$statut %in% "vivant", , drop = FALSE]
    tid <- if ("tree_id" %in% names(a)) as.character(a$tree_id) else as.character(seq_len(nrow(a)))
    ess <- if ("espece" %in% names(a)) as.character(a$espece) else rep(NA_character_, nrow(a))
    sans_e <- is.na(ess) | !nzchar(trimws(ess))
    ecarter("arbre", tid[sans_e], "sans_essence")
    d <- if ("dbh_cm" %in% names(a)) as.numeric(a$dbh_cm) else rep(NA_real_, nrow(a))
    sans_d <- is.na(d) | d <= 0
    ecarter("arbre", tid[sans_d & !sans_e], "sans_diametre")
    garde <- !sans_e & !sans_d
    if (any(!garde)) {
      .vr_avertir("nemeton_vr_arbre_ecarte",
                  paste0(sum(!garde), " tree(s) without species or diameter set aside."))
    }
    a <- a[garde, , drop = FALSE]
    ess <- ess[garde]
    d <- d[garde]
    ess_orig <- ess
    ess <- .vr_inv_code_essence(ess, essences)
    if (!nrow(a)) return(.vr_inv_vide())

    # Volume par tige : colonne du projet, sinon tarif de l'appelant, sinon arret.
    v <- if ("volume_m3" %in% names(a)) as.numeric(a$volume_m3) else NULL
    tarif_utilise <- FALSE
    if (is.null(v)) {
      if (is.null(tarif)) {
        .vr_inv_erreur("tarif_manquant",
                       "Trees have no `volume_m3` and no `tarif` was given: no volume is invented.")
      }
      h <- if ("h_m" %in% names(a)) as.numeric(a$h_m) else rep(NA_real_, nrow(a))
      # Le tarif recoit le code du par. 7 s'il existe, sinon le code d'origine.
      v <- as.numeric(tarif(ifelse(is.na(ess), ess_orig, ess), d, h))
      tarif_utilise <- TRUE
    }
    if (any(v < 0, na.rm = TRUE) || (anyNA(v) && !tarif_utilise)) {
      .vr_inv_erreur("volume_invalide", "Tree volumes must be >= 0 and not missing.")
    }
    classe <- floor(d / 5) * 5
    ip <- match(a$plot_id, p$plot_id)
    ug <- p$.ugf[ip]
    surf_ugf <- ugf$surface_ugf_ha[match(ug, ugf$id_ugf)]
    base <- data.frame(id_ugf = ug, surface_ugf_ha = surf_ugf, date_inventaire = date_inv,
                       mode_inventaire = mode, essence = ess, stringsAsFactors = FALSE)
    if (mode == "plein") {
      out <- cbind(base, diametre_cm = d, classe_diametre_cm = classe, volume_m3 = v,
                   nb_tiges = 1L, id_placette = a$plot_id)
      out$surface_placette_m2 <- NA_real_
      out$poids <- NA_real_
      out$strate <- NA_character_
      out$qualite <- if ("qualite" %in% names(a)) as.character(a$qualite) else NA_character_
    } else {
      # Poids : colonne de la placette, sinon surface d'UGF partagee entre ses placettes.
      n_ug <- table(p$.ugf)
      poids_p <- if ("poids" %in% names(p)) as.numeric(p$poids) else rep(NA_real_, nrow(p))
      auto <- ugf$surface_ugf_ha[match(p$.ugf, ugf$id_ugf)] / as.numeric(n_ug[p$.ugf])
      poids_p[is.na(poids_p)] <- auto[is.na(poids_p)]
      strate_p <- if ("strate" %in% names(p)) as.character(p$strate) else rep(NA_character_, nrow(p))
      cle <- paste(a$plot_id, ifelse(is.na(ess), ess_orig, ess), classe, sep = "|")
      g <- split(seq_along(cle), cle)
      out <- do.call(rbind, lapply(g, function(i) {
        j <- i[1]
        data.frame(base[j, , drop = FALSE], diametre_cm = NA_real_,
                   classe_diametre_cm = classe[j], volume_m3 = sum(v[i]),
                   nb_tiges = length(i), id_placette = a$plot_id[j],
                   surface_placette_m2 = p$.s[ip[j]], poids = poids_p[ip[j]],
                   strate = strate_p[ip[j]], qualite = NA_character_,
                   stringsAsFactors = FALSE)
      }))
    }
    out <- out[, .vr_inv_colonnes, drop = FALSE]
    out <- out[order(out$id_ugf, out$id_placette, out$essence, out$classe_diametre_cm), ,
               drop = FALSE]
    rownames(out) <- NULL
    valider_inventaire_vr(out)
  }

  t1 <- construire(c1)
  t0 <- if (is.na(c0)) NULL else construire(c0)
  if (!nrow(t1)) return(vide())
  list(t0 = t0, t1 = t1,
       dates = list(t0 = if (is.na(c0)) as.Date(NA) else campagnes$date_inventaire[campagnes$campagne == c0],
                    t1 = campagnes$date_inventaire[campagnes$campagne == c1]),
       campagnes = campagnes, ecartes = ecartes)
}
