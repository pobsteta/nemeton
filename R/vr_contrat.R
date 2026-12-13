# Lecteur du paquet de flux au contrat 1.0 (spec 076, contrat-flux.md).
# nemeton lit, ne depend jamais de sommieR. Valide tout, ne corrige aucune valeur.

# Postes du registre 7 (sommieR/R/registre7.R:42-79, 22 postes dont les 3 postes
# dedies assurances, desserte_equipements, foncier ; contrat par. 3) : poste -> sens.
.vr_postes <- function() {
  recettes <- c("bois_sur_pied", "bois_faconnes", "chasse_peche", "concessions",
                "autres_produits", "bois_delivres", "subventions")
  depenses <- c("entretien_peuplements", "entretien_infrastructure",
                "entretien_tourisme", "entretien_chasse_peche", "exploitation_regie",
                "honoraires", "frais_garderie", "impots_fonciers", "equipement",
                "tourisme_neuf", "reboisement", "autres_frais",
                "assurances", "desserte_equipements", "foncier")
  c(stats::setNames(rep("recette", length(recettes)), recettes),
    stats::setNames(rep("depense", length(depenses)), depenses))
}

.vr_colonnes_flux <- c("id_flux", "corrige_id", "reprise", "ndp", "poste", "sens", "rubrique",
                       "date_evenement", "exercice", "montant_eur", "quantite", "unite",
                       "essence", "ug_uuid", "reference", "libelle", "dispositif_fiscal",
                       "foret_id")
.vr_obligatoires_flux <- c("id_flux", "poste", "sens", "date_evenement", "exercice", "montant_eur")
.vr_colonnes_lots <- c("id_prelevement", "id_flux", "essence", "classe_diametre_cm",
                       "volume_m3", "date_exploitation", "ug_uuid")
.vr_obligatoires_lots <- c("id_prelevement", "essence", "volume_m3")

.vr_erreur <- function(classe, message) {
  rlang::abort(message, class = c(paste0("nemeton_vr_contrat_", classe), "nemeton_vr_contrat"),
               call = NULL)
}
.vr_avertir <- function(classe, message) {
  rlang::warn(message, class = classe)
}

.vr_date_iso <- function(x) {
  ok <- !is.na(x) & grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", x)
  d <- rep(as.Date(NA), length(x))
  d[ok] <- as.Date(x[ok], format = "%Y-%m-%d")
  list(date = d, ok = ok & !is.na(d))
}

.vr_nombre <- function(x, nom, table) {
  v <- suppressWarnings(as.numeric(x))
  if (any(!is.na(x) & is.na(v))) {
    .vr_erreur("colonne", sprintf("%s : la colonne '%s' contient une valeur non numerique.", table, nom))
  }
  v
}

.vr_lire_csv <- function(chemin) {
  d <- tryCatch(
    utils::read.csv(chemin, colClasses = "character", na.strings = "", check.names = FALSE,
                    fileEncoding = "UTF-8", stringsAsFactors = FALSE),
    error = function(e) .vr_erreur("colonne", sprintf("Fichier CSV vide ou illisible : %s.", basename(chemin))))
  names(d) <- sub("^\ufeff", "", names(d))
  d
}

#' Read a flux package (contract 1.0 or 1.1)
#'
#' Reads and validates a Frictionless Data Package of financial flows
#' (`datapackage.json`, `flux.csv`, `prelevements.csv`, `correspondance_ugf.csv`)
#' following the exchange contract 1.0 of spec 076. Resources, paths and
#' `required` fields come from the descriptor, never from file names. The
#' reader validates everything itself (the `frictionless` package is optional,
#' in Suggests) and never corrects a value. Types and ranges are checked by the
#' contract rules (section 7 of the contract), not by the Table Schema.
#'
#' Errors carry classes `nemeton_vr_contrat_*`. Cases without a class of their
#' own in the contract: package not found, not a directory or `.zip`, invalid
#' resource path (`..`, absolute, URL), declared resource whose file is
#' missing, empty CSV, invalid descriptor field (`exporte_le`, `regime_tva`,
#' `statut_foret`) and empty `required` field give
#' `nemeton_vr_contrat_colonne`; a missing or unreadable descriptor, or one
#' without a `contrat` object, gives `nemeton_vr_contrat_version`; a lot whose
#' `id_flux` is absent from `flux` gives `nemeton_vr_contrat_lot_orphelin`
#' (foreign key violated).
#'
#' An entry replaced by a correction (`corrige_id`) is dropped (listed in
#' `ecartes`); a lot attached to a replaced entry follows the current entry,
#' silently (normal case of a correction). A lot may be attached to any timber
#' outflow (`bois_sur_pied`, `bois_faconnes`, `bois_delivres`); any other
#' poste gives the warning `nemeton_vr_contrat_lot_hors_vente`.
#'
#' The optional key `contrat$ugf_sans_lien` (sommieR 2026.12.3) is a list of `ug_uuid`: the
#' units of the sommier not linked to the project. When present and not empty it gives the
#' warning `nemeton_vr_contrat_ugf_sans_lien`, which names the `ug_uuid` and, when
#' `correspondance_ugf` knows them, the matching `id_ugf` (the display number, not the
#' `ug_id`; its meaning does not change).
#'
#' From contract 1.1 the `sinistres` resource (claims, spec 076 lot 3) is read too. The producer
#' (sommieR) writes `exhaustif` (boolean) and `annees_observees` (number of years, integer >= 1) on
#' the `sinistres` resource of the descriptor; the reader also accepts them in the `contrat` block
#' (the resource wins), and a list of years for `annees_observees` (counted). An invalid value gives
#' `nemeton_vr_contrat_colonne`. A 1.0 package stays valid; its `sinistres` resource is ignored
#' with a warning.
#'
#' @param chemin Path of the package directory, or of a flat `.zip`.
#'
#' @return A list with `contrat` (descriptor metadata), `ugf_sans_lien` (character vector, empty
#'   when the key is absent), `flux`, `prelevements`,
#'   `correspondance_ugf`, `correspondance_essences` (data frames or `NULL`),
#'   `ecartes` (ids of replaced entries) and `postes_declares` (character vector of
#'   the postes the producer declares it can write, i.e. the `enum` of the `poste`
#'   field of the descriptor; `NULL` when the descriptor has no enumeration, in which
#'   case the reader keeps the cautious behaviour and warns on any fallback poste);
#'   from contract 1.1: `sinistres` (data frame, `NULL` when absent), `exhaustif` (`TRUE`,
#'   `FALSE` or `NA`), `annees_observees` (number of observed years, integer, or `NULL`) and
#'   `annees_liste` (the years themselves when the producer gave a list, else `NULL`).
#' @md
#' @export
lire_paquet_flux <- function(chemin) {
  if (!is.character(chemin) || length(chemin) != 1L || is.na(chemin) || !file.exists(chemin)) {
    .vr_erreur("colonne", "Le paquet de flux est introuvable.")
  }
  if (!dir.exists(chemin)) {
    if (!grepl("\\.zip$", chemin, ignore.case = TRUE)) {
      .vr_erreur("colonne", "Le paquet doit etre un repertoire ou un fichier .zip.")
    }
    dossier <- tempfile("vr_paquet_")
    dir.create(dossier)
    on.exit(unlink(dossier, recursive = TRUE), add = TRUE)
    utils::unzip(chemin, exdir = dossier)
    chemin <- dossier
  }
  desc_fichier <- file.path(chemin, "datapackage.json")
  if (!file.exists(desc_fichier)) {
    .vr_erreur("version", "datapackage.json absent : version du contrat inconnue.")
  }
  desc <- tryCatch(jsonlite::read_json(desc_fichier, simplifyVector = FALSE),
                   error = function(e) .vr_erreur("version", "datapackage.json illisible."))

  contrat <- .vr_valider_contrat(desc$contrat)
  res <- .vr_ressources(desc, chemin)

  flux <- .vr_lire_flux(res$flux, contrat)
  ugf <- .vr_lire_table(res$correspondance_ugf, c("ug_uuid", "id_ugf"), "correspondance_ugf")
  lots <- if (!is.null(res$prelevements)) .vr_lire_lots(res$prelevements) else NULL
  essences <- if (!is.null(res$correspondance_essences)) {
    .vr_lire_table(res$correspondance_essences, c("essence_producteur", "code_essence"),
                   "correspondance_essences")
  }

  if (!is.null(ugf) && anyDuplicated(ugf$ug_uuid)) {
    .vr_erreur("doublon", "correspondance_ugf : ug_uuid duplique.")
  }
  .vr_verifier_ugf(flux, lots, ugf)
  corr <- .vr_corrections(flux)
  flux <- corr$flux
  if (!is.null(lots)) {
    lots <- .vr_rattacher_lots(lots, flux, corr$remplace_par)
    .vr_verifier_volumes(flux, lots)
  }

  # sinistres (contrat 1.1, spec 076 lot 3 par. 7) : lus depuis 1.1 ; ignores avec avertissement en 1.0
  sinistres <- NULL
  mineur <- as.integer(strsplit(contrat$contrat_version, ".", fixed = TRUE)[[1]][2])
  if (isTRUE(res$sinistres_present)) {
    if (mineur < 1L) {
      .vr_avertir("nemeton_vr_contrat_sinistres_ignore",
                  "La ressource sinistres date du contrat 1.1 : ignoree en contrat 1.0.")
    } else if (!file.exists(res$sinistres$fichier)) {
      .vr_erreur("colonne", "Ressource 'sinistres' declaree mais fichier absent.")
    } else {
      sinistres <- .vr_lire_sinistres(res$sinistres, flux, corr$remplace_par, ugf)
    }
  }
  meta_sin <- if (mineur >= 1L) .vr_contrat_sinistres(contrat, res[["sinistres"]]$meta) else
    list(exhaustif = NA, annees_observees = NULL, annees_liste = NULL)
  rownames(flux) <- NULL
  # cle facultative `contrat$ugf_sans_lien` (sommieR 2026.12.3, mission 205) : unites non reliees au
  # projet, liste de ug_uuid du sommier. Liste non vide : avertissement qui nomme aussi les id_ugf
  # (numeros d'affichage) que correspondance_ugf leur donne.
  sans_lien <- .vr_ugf_sans_lien(contrat$ugf_sans_lien)
  if (length(sans_lien)) {
    ids <- if (!is.null(ugf)) unique(ugf$id_ugf[ugf$ug_uuid %in% sans_lien])
    .vr_avertir("nemeton_vr_contrat_ugf_sans_lien",
                sprintf("Sommier units not linked to the project (ug_uuid): %s%s.",
                        paste(sans_lien, collapse = ", "),
                        if (length(ids)) sprintf("; matching id_ugf (display number) in correspondance_ugf: %s",
                                                 paste(ids, collapse = ", ")) else ""))
  }
  list(contrat = contrat, ugf_sans_lien = sans_lien, flux = flux, prelevements = lots, correspondance_ugf = ugf,
       correspondance_essences = essences, ecartes = corr$ecartes,
       postes_declares = res$postes_declares, sinistres = sinistres,
       exhaustif = meta_sin$exhaustif, annees_observees = meta_sin$annees_observees,
       annees_liste = meta_sin$annees_liste)
}

# ug_uuid de `contrat$ugf_sans_lien` : liste de textes (forme de sommieR), d'objets portant `ug_uuid`, ou vecteur.
# Absent ou vide : character(0). Tolerant sur la forme, jamais une erreur (cle facultative).
.vr_ugf_sans_lien <- function(x) {
  if (is.null(x)) return(character())
  un <- function(e) {
    if (is.list(e)) e <- if (!is.null(e$ug_uuid)) e$ug_uuid else unlist(e)
    as.character(unlist(e))
  }
  v <- if (is.list(x)) unlist(lapply(x, un)) else as.character(x)
  v <- v[!is.na(v) & nzchar(trimws(v))]
  unique(as.character(v))
}

.vr_valider_contrat <- function(c_) {
  if (is.null(c_) || !is.list(c_)) {
    .vr_erreur("version", "Objet 'contrat' absent du descripteur : version du contrat inconnue.")
  }
  v <- c_$contrat_version
  if (!is.character(v) || length(v) != 1L || !grepl("^[0-9]+\\.[0-9]+$", v)) {
    .vr_erreur("version", "contrat_version absente ou mal formee (attendu MAJEUR.MINEUR).")
  }
  if (as.integer(strsplit(v, ".", fixed = TRUE)[[1]][1]) != 1L) {
    .vr_erreur("version", sprintf("Contrat %s non pris en charge : ce lecteur lit les 1.x.", v))
  }
  if (!identical(c_$monnaie, "EUR")) {
    .vr_erreur("monnaie", "monnaie doit valoir 'EUR' (seule valeur acceptee en 1.0).")
  }
  exp <- c_$exporte_le
  if (!is.character(exp) || length(exp) != 1L ||
      !grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2}(\\.[0-9]+)?)?(Z|[+-][0-9]{2}:?[0-9]{2})?$", exp) ||
      is.na(as.Date(substr(exp, 1, 10), format = "%Y-%m-%d"))) {
    .vr_erreur("colonne", "exporte_le est obligatoire et doit etre une date-heure ISO 8601.")
  }
  tva <- c_$regime_tva
  if (!is.null(tva) && !(is.character(tva) && length(tva) == 1L && tva %in% c("ht", "ttc", "inconnu"))) {
    .vr_erreur("colonne", "regime_tva doit valoir 'ht', 'ttc' ou 'inconnu'.")
  }
  sf <- c_$statut_foret
  if (!is.null(sf) && !(is.character(sf) && length(sf) == 1L && sf %in% c("privee", "publique"))) {
    .vr_erreur("colonne", "statut_foret doit valoir 'privee' ou 'publique'.")
  }
  if (is.null(tva) || identical(tva, "inconnu")) {
    .vr_avertir("nemeton_vr_tva_inconnue",
                "regime_tva inconnu : les montants d'un assujetti et d'un non-assujetti ne sont pas comparables.")
  }
  c_
}

# Ressources par nom, chemins pris dans le descripteur (jamais devines).
.vr_ressources <- function(desc, chemin) {
  sortie <- list(sinistres_present = FALSE)
  if (!is.list(desc$resources)) .vr_erreur("colonne", "Descripteur sans ressources.")
  for (r in desc$resources) {
    p <- r$path
    if (!is.character(p) || length(p) != 1L || grepl("(^/|\\.\\.|^[A-Za-z]+://)", p)) {
      .vr_erreur("colonne", sprintf("Chemin de ressource invalide pour '%s'.", r$name))
    }
    fichier <- file.path(chemin, p)
    if (!file.exists(fichier) && !identical(r$name, "sinistres")) {
      .vr_erreur("colonne", sprintf("Ressource '%s' declaree mais fichier absent.", r$name))
    }
    if (identical(r$name, "sinistres")) {
      # ressource du contrat 1.1 : reconnue par le descripteur seulement (regle 4) ; son fichier
      # n'est exige que si le contrat est >= 1.1 (lu en 1.0 : ignoree avec avertissement)
      sortie$sinistres_present <- TRUE
    }
    champs <- vapply(r$schema$fields, function(f) f$name, character(1))
    requis <- vapply(r$schema$fields, function(f) isTRUE(f$constraints$required), logical(1))
    sortie[[r$name]] <- list(fichier = fichier, requis = champs[requis],
                             meta = r[intersect(c("exhaustif", "annees_observees"), names(r))])
    if (identical(r$name, "flux")) {
      # postes que le producteur declare savoir produire (enumeration du champ `poste`)
      pf <- Filter(function(f) identical(f$name, "poste"), r$schema$fields)
      en <- if (length(pf)) pf[[1]]$constraints$`enum`
      sortie$postes_declares <- if (length(en)) as.character(unlist(en))
    }
  }
  if (is.null(sortie$flux)) .vr_erreur("colonne", "Ressource 'flux' absente du descripteur.")
  sortie
}

.vr_lire_table <- function(res, obligatoires, nom, hors_vide = character()) {
  if (is.null(res)) return(NULL)
  d <- .vr_lire_csv(res$fichier)
  manque <- setdiff(union(obligatoires, res$requis), names(d))
  if (length(manque)) {
    .vr_erreur("colonne", sprintf("%s : colonne(s) obligatoire(s) absente(s) : %s.", nom,
                                  paste(manque, collapse = ", ")))
  }
  # toute valeur vide d'un champ required du descripteur est refusee (sauf les champs
  # dont le contrat donne une classe propre : montant_eur, sens, date_evenement)
  for (n in setdiff(intersect(union(obligatoires, res$requis), names(d)), hors_vide)) {
    if (anyNA(d[[n]])) {
      .vr_erreur("colonne", sprintf("%s : valeur vide dans le champ obligatoire '%s'.", nom, n))
    }
  }
  d
}

.vr_colonnes_inconnues <- function(d, connues, table) {
  inconnues <- setdiff(names(d), connues)
  if ("tiers" %in% inconnues) {
    .vr_avertir("nemeton_vr_contrat_tiers_ignore",
                sprintf("%s : colonne 'tiers' ignoree (donnee personnelle, jamais conservee).", table))
  }
  autres <- setdiff(inconnues, "tiers")
  if (length(autres)) {
    .vr_avertir("nemeton_vr_contrat_colonne_inconnue",
                sprintf("%s : colonne(s) inconnue(s) ignoree(s) : %s.", table, paste(autres, collapse = ", ")))
  }
  d[, intersect(names(d), connues), drop = FALSE]
}

.vr_lire_flux <- function(res, contrat) {
  d <- .vr_lire_table(res, .vr_obligatoires_flux, "flux",
                      hors_vide = c("montant_eur", "sens", "date_evenement"))
  d <- .vr_colonnes_inconnues(d, .vr_colonnes_flux, "flux")
  if (anyDuplicated(d$id_flux)) .vr_erreur("doublon", "flux : id_flux duplique.")

  if (any(is.na(d$sens) | !d$sens %in% c("recette", "depense"))) {
    .vr_erreur("sens", "flux : 'sens' doit valoir 'recette' ou 'depense'.")
  }
  postes <- .vr_postes()
  connu <- d$poste %in% names(postes)
  if (any(connu & postes[d$poste[connu]] != d$sens[connu])) {
    .vr_erreur("sens", "flux : 'sens' contredit celui du poste connu.")
  }
  if (any(!connu)) {
    .vr_avertir("nemeton_vr_contrat_poste_inconnu",
                sprintf("flux : poste(s) inconnu(s) compte(s) par leur sens : %s.",
                        paste(unique(d$poste[!connu]), collapse = ", ")))
  }

  m <- .vr_nombre(d$montant_eur, "montant_eur", "flux")
  if (any(is.na(m) | !is.finite(m) | m < 0)) {
    .vr_erreur("montant", "flux : montant_eur negatif, non fini ou manquant.")
  }
  d$montant_eur <- m

  for (n in setdiff(.vr_colonnes_flux, names(d))) d[[n]] <- NA_character_
  q <- .vr_nombre(d$quantite, "quantite", "flux")
  if (any(!is.na(q) & (!is.finite(q) | q < 0))) {
    .vr_erreur("colonne", "flux : quantite negative ou non finie.")
  }
  if (any(!is.na(q) & is.na(d$unite))) .vr_erreur("unite", "flux : quantite sans unite.")
  d$quantite <- q

  dt <- .vr_date_iso(d$date_evenement)
  if (!all(dt$ok)) .vr_erreur("date", "flux : date_evenement absente ou non ISO (AAAA-MM-JJ).")
  d$date_evenement <- dt$date
  ex <- .vr_nombre(d$exercice, "exercice", "flux")
  if (any(is.na(ex) | ex != round(ex))) .vr_erreur("colonne", "flux : exercice non entier ou manquant.")
  if (any(ex < 1500 | ex > 2999)) .vr_erreur("date", "flux : exercice hors 1500-2999.")
  d$exercice <- as.integer(ex)
  if (any(d$exercice != as.integer(format(d$date_evenement, "%Y")))) {
    .vr_avertir("nemeton_vr_contrat_exercice_incoherent",
                "flux : exercice different de l'annee de date_evenement (la date fait foi).")
  }

  d$reprise <- .vr_booleen(d$reprise)
  ndp <- .vr_nombre(d$ndp, "ndp", "flux")
  if (any(!is.na(ndp) & (!is.finite(ndp) | ndp < 0 | ndp != round(ndp)))) {
    .vr_erreur("colonne", "flux : ndp doit etre un entier >= 0.")
  }
  d$ndp <- as.integer(ndp)

  # foret_id (choix 7 d'INTERFACE.md) : toutes les valeurs egales a celle du descripteur
  if (any(!is.na(d$foret_id)) &&
      (is.null(contrat$foret_id) || any(!is.na(d$foret_id) & d$foret_id != contrat$foret_id))) {
    .vr_erreur("foret", "flux : foret_id different de celui du descripteur.")
  }
  d[, setdiff(.vr_colonnes_flux, "foret_id"), drop = FALSE]
}

.vr_booleen <- function(x) {
  v <- tolower(x)
  if (any(!is.na(v) & !v %in% c("true", "false"))) {
    .vr_erreur("colonne", "flux : 'reprise' doit valoir true ou false.")
  }
  !is.na(v) & v == "true"
}

.vr_lire_lots <- function(res) {
  d <- .vr_lire_table(res, .vr_obligatoires_lots, "prelevements")
  d <- .vr_colonnes_inconnues(d, .vr_colonnes_lots, "prelevements")
  for (n in setdiff(.vr_colonnes_lots, names(d))) d[[n]] <- NA_character_
  if (anyDuplicated(d$id_prelevement)) .vr_erreur("doublon", "prelevements : id_prelevement duplique.")
  v <- .vr_nombre(d$volume_m3, "volume_m3", "prelevements")
  if (any(is.na(v) | !is.finite(v) | v <= 0)) {
    .vr_erreur("colonne", "prelevements : volume_m3 doit etre un nombre > 0.")
  }
  d$volume_m3 <- v
  d$classe_diametre_cm <- .vr_nombre(d$classe_diametre_cm, "classe_diametre_cm", "prelevements")
  de <- .vr_date_iso(d$date_exploitation)
  if (any(!is.na(d$date_exploitation) & !de$ok)) {
    .vr_erreur("date", "prelevements : date_exploitation non ISO (AAAA-MM-JJ).")
  }
  d$date_exploitation <- de$date
  d[, .vr_colonnes_lots, drop = FALSE]
}

.vr_verifier_ugf <- function(flux, lots, ugf) {
  utilises <- c(flux$ug_uuid, if (!is.null(lots)) lots$ug_uuid)
  utilises <- unique(utilises[!is.na(utilises)])
  if (!length(utilises)) return(invisible())
  connus <- if (is.null(ugf)) character() else ugf$ug_uuid
  if (!all(utilises %in% connus)) {
    .vr_erreur("ugf", "ug_uuid sans correspondance dans correspondance_ugf.")
  }
  invisible()
}

# Corrections (par. 6) : une entree citee par une autre est ecartee ; double
# correction et cycle = erreur ; orpheline = avertissement.
.vr_corrections <- function(flux) {
  cible <- flux$corrige_id
  cite <- cible[!is.na(cible)]
  if (anyDuplicated(cite)) {
    .vr_erreur("correction", "flux : une meme entree est corrigee par deux entrees differentes.")
  }
  suivant <- stats::setNames(cible, flux$id_flux)
  for (id in flux$id_flux) {
    vu <- id
    cur <- suivant[[id]]
    while (!is.na(cur) && cur %in% flux$id_flux) {
      if (cur %in% vu) .vr_erreur("correction", "flux : correction cyclique.")
      vu <- c(vu, cur)
      cur <- suivant[[cur]]
    }
  }
  if (any(!is.na(cible) & !cible %in% flux$id_flux)) {
    .vr_avertir("nemeton_vr_contrat_correction_orpheline",
                "flux : corrige_id pointe vers une entree absente du fichier.")
  }
  ecartes <- unique(cite[cite %in% flux$id_flux])
  sel <- !is.na(cible) & cible %in% ecartes
  list(flux = flux[!flux$id_flux %in% ecartes, , drop = FALSE], ecartes = ecartes,
       remplace_par = stats::setNames(flux$id_flux[sel], cible[sel]))
}

# Un lot lie a une entree remplacee suit l'entree courante.
.vr_rattacher_lots <- function(lots, flux, remplace_par) {
  for (i in which(!is.na(lots$id_flux))) {
    id <- lots$id_flux[i]
    while (id %in% names(remplace_par)) id <- remplace_par[[id]]
    lots$id_flux[i] <- id
  }
  if (any(!is.na(lots$id_flux) & !lots$id_flux %in% flux$id_flux)) {
    .vr_erreur("lot_orphelin", "prelevements : id_flux absent de flux (cle etrangere violee).")
  }
  poste <- flux$poste[match(lots$id_flux, flux$id_flux)]
  if (any(!is.na(poste) & !poste %in% c("bois_sur_pied", "bois_faconnes", "bois_delivres"))) {
    .vr_avertir("nemeton_vr_contrat_lot_hors_vente",
                "prelevements : lot rattache a un flux qui n'est pas une sortie de bois (bois_sur_pied, bois_faconnes, bois_delivres).")
  }
  lots
}

# Somme volume des lots d'une vente bois_sur_pied = quantite (m3) a 1 % pres, sinon avertissement.
.vr_verifier_volumes <- function(flux, lots) {
  ventes <- flux[flux$poste == "bois_sur_pied" & !is.na(flux$quantite) & flux$unite %in% "m3", ,
                 drop = FALSE]
  lies <- !is.na(lots$id_flux)
  if (!nrow(ventes) || !any(lies)) return(invisible())
  somme <- tapply(lots$volume_m3[lies], lots$id_flux[lies], sum)
  for (i in seq_len(nrow(ventes))) {
    s <- somme[ventes$id_flux[i]]
    if (!is.na(s) && abs(s - ventes$quantite[i]) > 0.01 * ventes$quantite[i]) {
      .vr_avertir("nemeton_vr_contrat_volume_incoherent",
                  sprintf("Vente %s : somme des lots (%s m3) differente de la quantite (%s m3) a plus de 1 %%.",
                          ventes$id_flux[i], format(s), format(ventes$quantite[i])))
    }
  }
  invisible()
}
