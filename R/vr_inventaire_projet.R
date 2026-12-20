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

.vr_inv_vide <- function(dg = FALSE) {
  v <- data.frame(id_ugf = character(0), surface_ugf_ha = numeric(0),
             date_inventaire = as.Date(character(0)), mode_inventaire = character(0),
             essence = character(0), diametre_cm = numeric(0),
             classe_diametre_cm = numeric(0), volume_m3 = numeric(0),
             nb_tiges = integer(0), id_placette = character(0),
             surface_placette_m2 = numeric(0), poids = numeric(0),
             strate = character(0), qualite = character(0), stringsAsFactors = FALSE)
  if (dg) v$dg_mesure_cm <- numeric(0)
  v
}

# Lit les couches placette(s), arbre(s) et ugf : chemin de GeoPackage ou liste. La couche des
# placettes garde sa geometrie (jointure spatiale a l'UGF) ; les autres sont des data.frame.
.vr_inv_lire_couches <- function(projet) {
  noms_p <- c("placettes", "placette")
  noms_a <- c("arbres", "arbre")
  sans_geom <- function(d) {
    if (inherits(d, "sf")) d <- sf::st_drop_geometry(d)
    as.data.frame(d, stringsAsFactors = FALSE)
  }
  if (is.character(projet) && length(projet) == 1L) {
    if (!file.exists(projet)) {
      .vr_inv_erreur("inventaire_projet_introuvable", paste0("Project file not found: ", projet))
    }
    couches <- sf::st_layers(projet)$name
    lire <- function(noms) {
      n <- intersect(noms, couches)
      if (!length(n)) return(NULL)
      sf::st_read(projet, layer = n[1], quiet = TRUE)
    }
    a <- lire(noms_a)
    return(list(placettes = lire(noms_p), arbres = if (is.null(a)) NULL else sans_geom(a),
                ugf = lire("ugf")))
  }
  if (is.list(projet) && !is.data.frame(projet)) {
    prends <- function(noms) {
      n <- intersect(noms, names(projet))
      if (!length(n)) return(NULL)
      projet[[n[1]]]
    }
    a <- prends(noms_a)
    return(list(placettes = prends(noms_p), arbres = if (is.null(a)) NULL else sans_geom(a),
                ugf = prends("ugf")))
  }
  .vr_inv_erreur("inventaire_projet_type",
                 "`projet` must be a GeoPackage path or a list with layers `placettes` and `arbres`.")
}

# Date de visite : un POSIXct est converti dans le fuseau de la visite (attribut tzone, sinon
# Europe/Paris), jamais en UTC par defaut ; un texte garde sa date ecrite.
.vr_inv_date <- function(x) {
  if (inherits(x, "POSIXct")) {
    tz <- attr(x, "tzone")
    if (is.null(tz) || !nzchar(tz[1])) tz <- "Europe/Paris"
    return(as.Date(x, tz = tz[1]))
  }
  if (inherits(x, "Date")) return(x)
  chr <- as.character(x)
  as.Date(ifelse(grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}", chr), substr(chr, 1, 10), NA_character_))
}

# UGF de chaque placette par son centre dans les polygones de la couche `ugf` (NA hors UGF).
.vr_inv_ugf_spatial <- function(pl_sf, ugf_sf) {
  if (!inherits(pl_sf, "sf") || !inherits(ugf_sf, "sf") || !"ug_id" %in% names(ugf_sf)) {
    return(rep(NA_character_, nrow(pl_sf)))
  }
  centres <- suppressWarnings(sf::st_centroid(sf::st_geometry(pl_sf)))
  if (!is.na(sf::st_crs(ugf_sf)) && !is.na(sf::st_crs(centres))) {
    centres <- sf::st_transform(centres, sf::st_crs(ugf_sf))
  }
  i <- sf::st_intersects(centres, sf::st_geometry(ugf_sf))
  vapply(i, function(k) if (length(k)) as.character(ugf_sf$ug_id[k[1]]) else NA_character_, "")
}

# Vocation par UGF : colonne `vocation` de la couche `ugf`, sinon `ugs.json` du projet (a cote du
# GeoPackage, ou element `ugs` de la liste : data.frame ou liste). NULL si aucune vocation connue.
.vr_inv_vocations <- function(projet, couche_ugf) {
  voc <- function(d) {
    d <- tryCatch(as.data.frame(d, stringsAsFactors = FALSE), error = function(e) NULL)
    if (is.null(d) || !all(c("ug_id", "vocation") %in% names(d))) return(NULL)
    v <- stats::setNames(as.character(d$vocation), as.character(d$ug_id))
    v <- v[!is.na(v) & nzchar(v) & !is.na(names(v))]
    if (length(v)) v[!duplicated(names(v))] else NULL
  }
  res <- NULL
  if (!is.null(couche_ugf)) {
    res <- voc(if (inherits(couche_ugf, "sf")) sf::st_drop_geometry(couche_ugf) else couche_ugf)
  }
  if (is.null(res)) {
    if (is.character(projet) && length(projet) == 1L) {
      f <- file.path(dirname(projet), "ugs.json")
      if (file.exists(f)) {
        # `ugs.json` de nemetonshiny : plat (version 1, sans vocation) ou enveloppe
        # {"schema_ug": 2, "ugs": ...} (colonnes ou liste de lignes) des qu'une vocation est declaree.
        res <- tryCatch({
          j <- jsonlite::fromJSON(f)
          if (is.list(j) && !is.data.frame(j) && "ugs" %in% names(j)) j <- j$ugs
          voc(j)
        }, error = function(e) NULL)
      }
    } else if (is.list(projet) && !is.data.frame(projet) && !is.null(projet$ugs)) {
      res <- voc(projet$ugs)
    }
  }
  res
}

# Campagnes : dates triees, nouvelle campagne quand l'ecart depasse `ecart_max_jours`.
.vr_inv_campagnes <- function(dates, ecart_max_jours) {
  u <- sort(unique(dates[!is.na(dates)]))
  camp <- cumsum(c(TRUE, as.numeric(diff(u)) > ecart_max_jours))
  data.frame(date = u, campagne = camp)
}

# Campagne demandee (numero ou date_inventaire) -> numero ; NA si NULL ; erreur classee sinon.
.vr_inv_choisir_campagne <- function(x, campagnes, arg) {
  if (is.null(x)) return(NA_integer_)
  liste <- if (nrow(campagnes)) {
    paste0(campagnes$campagne, " (", format(campagnes$date_inventaire), ")", collapse = ", ")
  } else "none"
  inconnue <- function() {
    .vr_inv_erreur("campagne_inconnue", paste0(
      "Unknown campaign for `", arg, "`: ", paste(format(x), collapse = ", "),
      ". Available campaigns (number and date): ", liste, "."))
  }
  if (length(x) != 1L || is.na(x)) inconnue()
  if (inherits(x, "Date") || (is.character(x) && grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", x))) {
    d <- suppressWarnings(as.Date(x))
    i <- if (is.na(d)) integer(0) else which(campagnes$date_inventaire == d)
  } else if (is.numeric(x) || (is.character(x) && grepl("^[0-9]+$", x))) {
    i <- which(campagnes$campagne == as.integer(x))
  } else {
    i <- integer(0)
  }
  if (!length(i)) inconnue()
  campagnes$campagne[i[1]]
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
#' @section Video inventory and project layers (real schema):
#' \itemize{
#'   \item Trees with \code{etat_detection = "faux_positif"} are set aside
#'     (reason \code{faux_positif}); \code{a_verifier} trees are kept.
#'   \item Trees of the \code{perches} sub-plot (\code{sous_placette}) are
#'     related to the surface of that sub-plot, \code{pi * rayon_perches_m^2},
#'     never to the main plot's; without \code{rayon_perches_m} they are set
#'     aside (\code{perches_sans_surface}). They keep the plot's
#'     \code{id_placette}.
#'   \item Plots with \code{objet = "calibration_lidar"} are not part of the
#'     sampling plan: set aside (\code{calibration_lidar}).
#'   \item GRTS design: \code{stratum} gives \code{strate}; \code{wgt} is
#'     \strong{ignored} (its unit is not sourced), the weights stay equal
#'     (self-weighting) unless a \code{poids} column exists.
#'   \item UGF of a plot: column \code{id_ugf} / \code{ug_id} if present, else
#'     spatial join of the plot centre on layer \code{ugf} of the GeoPackage;
#'     the UGF surface is \code{ugf$surface_ugf_ha} or else \code{surface_m2 /
#'     10000} of that layer. A plot outside every UGF is set aside
#'     (\code{hors_ugf}).
#'   \item \code{date_visite} as a \code{POSIXct} is converted in the visit's own
#'     time zone (attribute \code{tzone}, else \code{Europe/Paris}).
#' }
#' \code{t0}: a second inventory of the same GeoPackage (another campaign by
#' \code{date_visite}) if there is one, otherwise \code{NULL} (the caller then
#' imports one). The error \code{nemeton_vr_inventaire_ambigu} is raised only
#' when dates cannot separate two campaigns for a plot that has trees without
#' their own \code{date_visite}. Layers \code{*_alternatives} are ignored.
#'
#' @section Species codes:
#' The tree layer's real species \code{essence_arbre} (\code{chene_sessile},
#' \code{hetre}...) is read first, else \code{espece}, which is a stand class.
#' The code is resolved by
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
#' See also the sections \emph{Species codes} and \emph{Video inventory and
#' project layers} for the real-schema rules (\code{essence_arbre},
#' \code{etat_detection}, perches, \code{stratum}, UGF join).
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
#' @param ugf \code{NULL} (default) or a data frame with \code{id_ugf} and
#'   \code{surface_ugf_ha} (> 0); missing UGF are read from layer \code{ugf}
#'   of the project (\code{surface_m2 / 10000}).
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
#' @param campagne_t0,campagne_t1 \code{NULL} (default) or the campaign to use
#'   as \code{t0} / \code{t1}: its number or its \code{date_inventaire}
#'   (\code{Date} or ISO string), as listed in \code{campagnes} of the result.
#'   Default: \code{t1} is the latest campaign and \code{t0} the one just
#'   before the chosen \code{t1}. An unknown campaign stops with
#'   \code{nemeton_vr_campagne_inconnue} (the message lists the available
#'   ones); a \code{t0} not earlier than \code{t1} stops with
#'   \code{nemeton_vr_campagne_ordre}. Both are of class
#'   \code{nemeton_vr_inventaire}.
#'
#' @return A list: \code{t0} and \code{t1} (data frames with the columns of
#'   section 7 plus \code{dg_mesure_cm}, \code{t0} \code{NULL} without an earlier inventory),
#'   \code{dates} (\code{t0}, \code{t1}), \code{campagnes} (all inventories
#'   found) and \code{ecartes} (data frame \code{type}, \code{id},
#'   \code{motif} of what was set aside) and \code{a_verifier} (for \code{t0}
#'   and \code{t1}: \code{n_arbres}, \code{volume_m3}, \code{part_volume} of the
#'   trees with \code{etat_detection = "a_verifier"}, which are counted). A project without inventory gives
#'   an empty \code{t1} and the warning \code{nemeton_vr_inventaire_vide}.
#'
#' @section Measured quadratic mean diameter:
#' Column \code{dg_mesure_cm} of \code{t0}/\code{t1}: the quadratic mean
#' diameter \code{sqrt(mean(d^2))} (cm) of the measured stems of the row's group
#' (plot x species x 5 cm class x sub-plot kind), \code{NA} when no stem of the
#' group has a measured diameter. In \code{"plein"} mode it equals
#' \code{diametre_cm}. \code{diametre_cm} itself stays \code{NA} in
#' \code{"echantillon"} mode and no existing computation reads the new column.
#'
#' @section Vocation:
#' When the `ugf` layer has a `vocation` column, or when a `ugs.json` (columns
#' `ug_id`, `vocation`; flat, or the `{"schema_ug": 2, "ugs": ...}` envelope of
#' nemetonshiny) sits next to the GeoPackage (or `projet$ugs` for a
#' list), the result gets a `vocation` column, read by the balance for the
#' required rate. Without any vocation the column is absent and the rate is `NA`.
#'
#' @section Condition classes:
#' Warnings: `nemeton_vr_placette_sans_ugf` (plots set aside; motive
#' `hors_ugf` with a `ugf` layer to join, `ugf_inconnue` otherwise),
#' `nemeton_vr_placettes_ugf_unique` (geographic plots with neither `ug_id` nor
#' `ugf` layer, attached to the only UGF given; the message gives their number),
#' `nemeton_vr_placette_sans_surface`, `nemeton_vr_arbre_ecarte`,
#' `nemeton_vr_essence_sans_correspondance`, `nemeton_vr_inventaire_vide`.
#' Errors (all also of class `nemeton_vr_inventaire`):
#' `nemeton_vr_surface_ugf_manquante`, `nemeton_vr_inventaire_projet_type`,
#' `nemeton_vr_inventaire_projet_introuvable`, `nemeton_vr_inventaire_ambigu`,
#' `nemeton_vr_tarif_manquant`, `nemeton_vr_volume_invalide`,
#' `nemeton_vr_campagne_inconnue`, `nemeton_vr_campagne_ordre`. The classes are
#' stable; messages are in English and translated by the caller.
#'
#' @section Lifecycle:
#' Experimental (spec 076, lot 1).
#'
#' @examples
#' projet <- list(
#'   placettes = data.frame(plot_id = c("P1", "P2"), id_ugf = "U1",
#'                          date_visite = "2024-05-10", surface_placette_m2 = 706.9),
#'   arbres = data.frame(plot_id = "P1", tree_id = "1", espece = "QUPE",
#'                       dbh_cm = 32, volume_m3 = 0.9))
#' inv <- inventaire_depuis_projet(projet, ugf = data.frame(id_ugf = "U1", surface_ugf_ha = 5))
#' inv$t1
#'
#' @export
inventaire_depuis_projet <- function(projet, ugf = NULL, mode = c("echantillon", "plein"),
                                     tarif = NULL, surface_placette_m2 = NULL,
                                     essences = NULL, ecart_max_jours = 180,
                                     campagne_t0 = NULL, campagne_t1 = NULL) {
  mode <- match.arg(mode)
  if (!is.null(ugf) && (!is.data.frame(ugf) || !all(c("id_ugf", "surface_ugf_ha") %in% names(ugf)))) {
    .vr_inv_erreur("surface_ugf_manquante",
                   "`ugf` must be NULL or a data frame with columns `id_ugf` and `surface_ugf_ha`.")
  }
  couches <- .vr_inv_lire_couches(projet)
  # Surfaces d'UGF : argument, sinon couche `ugf` du projet (surface_m2 / 10000).
  if (is.null(ugf)) ugf <- data.frame(id_ugf = character(0), surface_ugf_ha = numeric(0))
  ugf <- ugf[, c("id_ugf", "surface_ugf_ha")]
  ugf$id_ugf <- as.character(ugf$id_ugf)
  cu <- couches$ugf
  if (!is.null(cu) && all(c("ug_id", "surface_m2") %in% names(cu))) {
    cu <- as.data.frame(sf::st_drop_geometry(cu), stringsAsFactors = FALSE)
    cu <- data.frame(id_ugf = as.character(cu$ug_id), surface_ugf_ha = as.numeric(cu$surface_m2) / 10000,
                     stringsAsFactors = FALSE)
    cu <- cu[!cu$id_ugf %in% ugf$id_ugf & !duplicated(cu$id_ugf), , drop = FALSE]
    ugf <- rbind(ugf, cu)
  }
  if (!nrow(ugf) || anyNA(ugf$surface_ugf_ha) || any(ugf$surface_ugf_ha <= 0)) {
    .vr_inv_erreur("surface_ugf_manquante",
                   "Every UGF needs a surface > 0 (argument `ugf` or layer `ugf` with `surface_m2`).")
  }
  vocations <- .vr_inv_vocations(projet, couches$ugf)
  pl <- couches$placettes
  # UGF par jointure spatiale (centre de la placette), avant de perdre la geometrie.
  ug_spatial <- if (inherits(pl, "sf")) .vr_inv_ugf_spatial(pl, couches$ugf) else NULL
  if (!is.null(pl)) {
    pl <- as.data.frame(if (inherits(pl, "sf")) sf::st_drop_geometry(pl) else pl,
                        stringsAsFactors = FALSE)
    if (!is.null(ug_spatial)) pl$.ug_spatial <- ug_spatial
  }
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
    # Une campagne demandee ne peut exister dans un projet sans inventaire.
    aucune <- data.frame(campagne = integer(0), date_inventaire = as.Date(character(0)))
    .vr_inv_choisir_campagne(campagne_t0, aucune, "campagne_t0")
    .vr_inv_choisir_campagne(campagne_t1, aucune, "campagne_t1")
    .vr_avertir("nemeton_vr_inventaire_vide", "The project has no plot inventory.")
    list(t0 = NULL, t1 = .vr_inv_vide(dg = TRUE), dates = list(t0 = as.Date(NA), t1 = as.Date(NA)),
         campagnes = data.frame(campagne = integer(0), date_inventaire = as.Date(character(0))),
         ecartes = ecartes, a_verifier = list(t0 = NULL, t1 = NULL))
  }
  if (is.null(pl) || !nrow(pl) || is.null(ar) || !nrow(ar)) return(vide())
  if (!all(c("plot_id", "date_visite") %in% names(pl)) || !"plot_id" %in% names(ar)) {
    .vr_inv_erreur("inventaire_projet_type", "Layers need `plot_id` and plots need `date_visite`.")
  }

  pl$plot_id <- as.character(pl$plot_id)
  ar$plot_id <- as.character(ar$plot_id)
  # Placettes de calibration LiDAR : hors du plan d'echantillon.
  if ("objet" %in% names(pl)) {
    calib <- !is.na(pl$objet) & pl$objet %in% "calibration_lidar"
    ecarter("placette", pl$plot_id[calib], "calibration_lidar")
    pl <- pl[!calib, , drop = FALSE]
  }
  pl$.date <- .vr_inv_date(pl$date_visite)
  # Placette sans date : ecartee.
  ecarter("placette", pl$plot_id[is.na(pl$.date)], "sans_date")
  pl <- pl[!is.na(pl$.date), , drop = FALSE]
  if (!nrow(pl)) return(vide())

  # Campagnes et choix de t0 / t1.
  camp <- .vr_inv_campagnes(pl$.date, ecart_max_jours)
  pl$.camp <- camp$campagne[match(pl$.date, camp$date)]
  fin <- as.Date(tapply(as.numeric(pl$.date), pl$.camp, max), origin = "1970-01-01")
  campagnes <- data.frame(campagne = as.integer(names(fin)), date_inventaire = unname(fin))
  # Choix des campagnes : par defaut la derniere (t1) et celle d'avant (t0).
  c1 <- .vr_inv_choisir_campagne(campagne_t1, campagnes, "campagne_t1")
  if (is.na(c1)) c1 <- max(campagnes$campagne)
  c0 <- .vr_inv_choisir_campagne(campagne_t0, campagnes, "campagne_t0")
  if (is.na(c0)) {
    c0 <- campagnes$campagne[campagnes$campagne < c1]
    c0 <- if (length(c0)) max(c0) else NA_integer_
  } else if (c0 >= c1) {
    .vr_inv_erreur("campagne_ordre", paste0(
      "`campagne_t0` (campaign ", c0, ") must be earlier than `campagne_t1` (campaign ", c1, ")."))
  }

  # Rattachement des arbres a une campagne.
  nb_camp <- tapply(pl$.camp, pl$plot_id, function(x) length(unique(x)))
  dup <- names(nb_camp)[nb_camp > 1L]
  if ("date_visite" %in% names(ar)) {
    ar$.camp <- camp$campagne[match(.vr_inv_date(ar$date_visite), camp$date)]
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

  av_stats <- list()
  construire <- function(k) {
    p <- pl[pl$.camp == k, , drop = FALSE]
    # Une ligne par placette (derniere visite de la campagne).
    p <- p[order(p$.date), , drop = FALSE]
    p <- p[!duplicated(p$plot_id, fromLast = TRUE), , drop = FALSE]
    date_inv <- campagnes$date_inventaire[campagnes$campagne == k]
    ug_col <- intersect(c("id_ugf", "ug_id"), names(p))
    p$.ugf <- if (length(ug_col)) as.character(p[[ug_col[1]]]) else NA_character_
    # Sans UGF donnee : jointure spatiale (centre dans le polygone), sinon l'UGF unique.
    # Le motif `hors_ugf` n'a de sens qu'avec une couche `ugf` a joindre ; sans elle (et sans
    # `ug_id`), l'UGF de la placette est inconnue : `ugf_inconnue`.
    spatial <- ".ug_spatial" %in% names(p) && !is.null(couches$ugf)
    if (".ug_spatial" %in% names(p)) p$.ugf[is.na(p$.ugf)] <- p$.ug_spatial[is.na(p$.ugf)]
    if (all(is.na(p$.ugf)) && nrow(ugf) == 1L && !spatial) {
      p$.ugf <- ugf$id_ugf
      # Placettes geographiques sans `ug_id` ni couche `ugf` : rattachement a l'UGF unique, dit.
      if (".ug_spatial" %in% names(p)) {
        .vr_avertir("nemeton_vr_placettes_ugf_unique",
                    paste0(nrow(p), " plot(s) without `ug_id` and without `ugf` layer attached to the only UGF ",
                           ugf$id_ugf, "."))
      }
    }
    sans_ugf <- is.na(p$.ugf) | !p$.ugf %in% ugf$id_ugf
    if (any(sans_ugf)) {
      ecarter("placette", p$plot_id[sans_ugf], if (spatial) "hors_ugf" else "ugf_inconnue")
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
    if (!nrow(p)) return(.vr_inv_vide(dg = TRUE))

    # Arbres : vivants, essence et diametre connus.
    if ("statut" %in% names(a)) a <- a[is.na(a$statut) | a$statut %in% "vivant", , drop = FALSE]
    tid <- if ("tree_id" %in% names(a)) as.character(a$tree_id) else as.character(seq_len(nrow(a)))
    # Faux positifs de la detection video : ecartes.
    if ("etat_detection" %in% names(a)) {
      fp <- !is.na(a$etat_detection) & a$etat_detection %in% "faux_positif"
      ecarter("arbre", tid[fp], "faux_positif")
      a <- a[!fp, , drop = FALSE]
      tid <- tid[!fp]
    }
    # Essence reelle (`essence_arbre`), sinon la classe de peuplement `espece`.
    brut <- function(col) {
      if (col %in% names(a)) trimws(as.character(a[[col]])) else rep(NA_character_, nrow(a))
    }
    ess <- brut("essence_arbre")
    vide_e <- is.na(ess) | !nzchar(ess)
    ess[vide_e] <- brut("espece")[vide_e]
    sans_e <- is.na(ess) | !nzchar(ess)
    ecarter("arbre", tid[sans_e], "sans_essence")
    d <- if ("dbh_cm" %in% names(a)) as.numeric(a$dbh_cm) else rep(NA_real_, nrow(a))
    sans_d <- is.na(d) | d <= 0
    ecarter("arbre", tid[sans_d & !sans_e], "sans_diametre")
    # Perches : rapportees a la surface de leur sous-placette, jamais a celle de la placette.
    perche <- if ("sous_placette" %in% names(a)) !is.na(a$sous_placette) & a$sous_placette %in% "perches" else rep(FALSE, nrow(a))
    rp <- if ("rayon_perches_m" %in% names(p)) as.numeric(p$rayon_perches_m)[match(a$plot_id, p$plot_id)] else rep(NA_real_, nrow(a))
    sans_p <- perche & (is.na(rp) | rp <= 0) & mode == "echantillon"
    ecarter("arbre", tid[sans_p & !sans_e & !sans_d], "perches_sans_surface")
    garde <- !sans_e & !sans_d & !sans_p
    if (any(!garde)) {
      .vr_avertir("nemeton_vr_arbre_ecarte",
                  paste0(sum(!garde), " tree(s) without species, diameter or sub-plot surface set aside."))
    }
    a <- a[garde, , drop = FALSE]
    ess <- ess[garde]
    d <- d[garde]
    perche <- perche[garde]
    rp <- rp[garde]
    ess_orig <- ess
    ess <- .vr_inv_code_essence(ess, essences)
    if (!nrow(a)) return(.vr_inv_vide(dg = TRUE))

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
    # Arbres a verifier : comptes, mais nombre et part du volume rendus a l'appelant.
    av <- if ("etat_detection" %in% names(a)) !is.na(a$etat_detection) & a$etat_detection %in% "a_verifier" else rep(FALSE, nrow(a))
    vol_tot <- sum(v, na.rm = TRUE)
    av_stats[[as.character(k)]] <<- list(
      n_arbres = sum(av), volume_m3 = sum(v[av], na.rm = TRUE),
      part_volume = if (vol_tot > 0) sum(v[av], na.rm = TRUE) / vol_tot else NA_real_)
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
      out$dg_mesure_cm <- d   # une tige par ligne : Dg = diametre mesure
    } else {
      # Poids : colonne de la placette, sinon surface d'UGF partagee entre ses placettes.
      n_ug <- table(p$.ugf)
      poids_p <- if ("poids" %in% names(p)) as.numeric(p$poids) else rep(NA_real_, nrow(p))
      auto <- ugf$surface_ugf_ha[match(p$.ugf, ugf$id_ugf)] / as.numeric(n_ug[p$.ugf])
      poids_p[is.na(poids_p)] <- auto[is.na(poids_p)]
      col_strate <- intersect(c("stratum", "strate"), names(p))
      strate_p <- if (length(col_strate)) as.character(p[[col_strate[1]]]) else rep(NA_character_, nrow(p))
      surf_tige <- ifelse(perche, pi * rp^2, p$.s[ip])
      cle <- paste(a$plot_id, ifelse(is.na(ess), ess_orig, ess), classe, perche, sep = "|")
      g <- split(seq_along(cle), cle)
      out <- do.call(rbind, lapply(g, function(i) {
        j <- i[1]
        data.frame(base[j, , drop = FALSE], diametre_cm = NA_real_,
                   classe_diametre_cm = classe[j], volume_m3 = sum(v[i]),
                   nb_tiges = length(i), id_placette = a$plot_id[j],
                   surface_placette_m2 = surf_tige[j], poids = poids_p[ip[j]],
                   strate = strate_p[ip[j]], qualite = NA_character_,
                   # Dg des tiges mesurees du groupe ; NA si aucune n'a de diametre
                   dg_mesure_cm = if (any(!is.na(d[i]))) sqrt(mean(d[i]^2, na.rm = TRUE)) else NA_real_,
                   stringsAsFactors = FALSE)
      }))
    }
    out <- out[, c(.vr_inv_colonnes, "dg_mesure_cm"), drop = FALSE]
    out <- out[order(out$id_ugf, out$id_placette, out$essence, out$classe_diametre_cm), ,
               drop = FALSE]
    rownames(out) <- NULL
    dg <- out$dg_mesure_cm
    # valider_inventaire_vr() garde ses colonnes du par. 7 (contrat inchange) : le Dg est
    # remis apres, dans le meme ordre de lignes.
    out <- valider_inventaire_vr(out[, .vr_inv_colonnes, drop = FALSE])
    out$dg_mesure_cm <- dg
    # Vocation de l'UGF (ugs.json, ou colonne de la couche `ugf`) : colonne optionnelle lue par
    # le bilan pour le taux exige ; absente, le taux reste NA.
    if (!is.null(vocations)) {
      out$vocation <- unname(vocations[as.character(out$id_ugf)])
    }
    out
  }

  t1 <- construire(c1)
  t0 <- if (is.na(c0)) NULL else construire(c0)
  if (!nrow(t1)) return(vide())
  list(t0 = t0, t1 = t1,
       dates = list(t0 = if (is.na(c0)) as.Date(NA) else campagnes$date_inventaire[campagnes$campagne == c0],
                    t1 = campagnes$date_inventaire[campagnes$campagne == c1]),
       campagnes = campagnes, ecartes = ecartes,
       a_verifier = list(t0 = if (is.na(c0)) NULL else av_stats[[as.character(c0)]],
                         t1 = av_stats[[as.character(c1)]]))
}
