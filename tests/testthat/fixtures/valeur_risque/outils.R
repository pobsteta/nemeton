# Jeux d'essai synthétiques de la spec 076 (mission 166). Voir INTERFACE.md.
# Chargé par chaque test-valeur-risque-*.R : source(..., local = TRUE).
# Aucune dépendance à sommieR, aucun réseau, aucune base.

VR_T0 <- as.Date("2020-01-01")
VR_T1 <- as.Date("2025-01-01")
VR_DUREE <- as.numeric(VR_T1 - VR_T0) / 365.25
VR_UUID <- c(U1 = "00000000-0000-4000-8000-000000000001",
             U2 = "00000000-0000-4000-8000-000000000002")
VR_FORET <- "00000000-0000-4000-8000-0000000000ff"

skip_si_absent <- function(...) {
  for (f in c(...)) {
    testthat::skip_if_not(exists(f, mode = "function"),
                          paste0("fonction absente (mission à venir) : ", f))
  }
  testthat::skip_if_not_installed("jsonlite")
}

# Déflateurs de test ---------------------------------------------------------
vr_deflateur_plat <- function() {
  data.frame(annee = 2015:2026, indice = 100, serie_id = "TEST-PLAT",
             source = "jeu d'essai", stringsAsFactors = FALSE)
}
vr_deflateur_croissant <- function() {
  a <- 2015:2026
  data.frame(annee = a, indice = 100 * 1.1^(a - 2018), serie_id = "TEST-1,1",
             source = "jeu d'essai", stringsAsFactors = FALSE)
}

# Prix saisis ----------------------------------------------------------------
vr_prix <- function(chse = 80) {
  data.frame(essence = "CHSE", prix_eur_m3 = chse, annee_prix = 2025L,
             stringsAsFactors = FALSE)
}

# Inventaires ----------------------------------------------------------------
# En plein : une ligne par tige de 1 m3 (volume total = nombre de lignes).
vr_inv_plein <- function(date, vol = c(U1 = 400, U2 = 600), surf = c(U1 = 10, U2 = 20),
                         essence = "CHSE", diametre = 42) {
  do.call(rbind, lapply(names(vol), function(u) {
    n <- as.integer(vol[[u]])
    if (n == 0L) return(NULL)
    d <- data.frame(id_ugf = u, vocation = "production", surface_ugf_ha = surf[[u]], date_inventaire = as.character(date),
                    mode_inventaire = "plein", essence = essence, diametre_cm = diametre,
                    volume_m3 = 1, nb_tiges = 1L, stringsAsFactors = FALSE)
    d[rep(1L, n), , drop = FALSE]   # une ligne par tige (mission 171 : une seule ligne etait rendue)
  }))
}

# Par échantillonnage : une ligne par placette (une seule classe de 40 cm).
# `vol_placette` en m3 par placette ; `surface_placette_m2` = 1000 ; `poids` = ha
# représentés (surface de l'UGF / nombre de placettes).
vr_inv_echantillon <- function(date, id_ugf = "U2", surf = 20,
                               vol_placette = c(8, 10, 12, 14), essence = "CHSE",
                               plan_connu = TRUE, strate = NULL) {
  d <- data.frame(id_ugf = id_ugf, vocation = "production", surface_ugf_ha = surf, date_inventaire = as.character(date),
                  mode_inventaire = "echantillon", essence = essence,
                  classe_diametre_cm = 40, volume_m3 = vol_placette, nb_tiges = 1L,
                  stringsAsFactors = FALSE)
  if (plan_connu) {
    d$id_placette <- paste0("P", seq_along(vol_placette))
    d$surface_placette_m2 <- 1000
    d$poids <- surf / length(vol_placette)
    if (!is.null(strate)) d$strate <- strate
  }
  d
}

# Paquet de flux (contrat 1.0) ------------------------------------------------
# Une ligne de flux : vr_flux(poste, sens, date, montant, ...) ; `ug` = "U1"/"U2"/NA.
vr_flux <- function(poste, sens, date, montant, quantite = NA, unite = NA, essence = NA,
                    ug = NA, id = NULL, corrige_id = NA) {
  data.frame(id_flux = if (is.null(id)) NA_character_ else id, corrige_id = corrige_id,
             poste = poste, sens = sens, exercice = as.integer(format(as.Date(date), "%Y")),
             date_evenement = as.character(date), montant_eur = montant,
             quantite = quantite, unite = unite, essence = essence,
             ug_uuid = if (is.na(ug)) NA_character_ else VR_UUID[[ug]],
             stringsAsFactors = FALSE)
}
vr_recette <- function(poste, date, montant, ...) vr_flux(poste, "recette", date, montant, ...)
vr_depense <- function(poste, date, montant, ...) vr_flux(poste, "depense", date, montant, ...)

# Table Schema minimal (Frictionless) : champs, types, required (contrat 1.0 § 1).
vr_champ <- function(nom, type, requis = FALSE, ...) {
  contraintes <- c(list(required = requis), list(...))
  list(name = nom, type = type, constraints = contraintes)
}
vr_ressource <- function(nom, chemin, champs, cle, cles_etrangeres = NULL) {
  sch <- list(fields = champs, primaryKey = cle, missingValues = list(""))
  if (!is.null(cles_etrangeres)) sch$foreignKeys <- cles_etrangeres
  list(name = nom, path = chemin, format = "csv", mediatype = "text/csv", encoding = "utf-8", schema = sch)
}
vr_cle_etrangere <- function(champ, ressource, vers = champ) {
  list(fields = champ, reference = list(resource = ressource, fields = vers))
}

# Les trois ressources du descripteur, avec Table Schema et cles etrangeres (contrat § 1).
vr_ressources <- function(avec_sinistres = FALSE) {
  res <- list(
    vr_ressource("flux", "flux.csv", list(
      vr_champ("id_flux", "string", TRUE), vr_champ("corrige_id", "string"),
      vr_champ("reprise", "boolean"), vr_champ("ndp", "integer"),
      vr_champ("poste", "string", TRUE), vr_champ("sens", "string", TRUE, enum = c("recette", "depense")),
      vr_champ("rubrique", "string"), vr_champ("date_evenement", "date", TRUE),
      vr_champ("exercice", "integer", TRUE, minimum = 1500, maximum = 2999),
      vr_champ("montant_eur", "number", TRUE, minimum = 0),
      vr_champ("quantite", "number", minimum = 0), vr_champ("unite", "string"),
      vr_champ("essence", "string"), vr_champ("ug_uuid", "string"),
      vr_champ("reference", "string"), vr_champ("libelle", "string"),
      vr_champ("dispositif_fiscal", "string")), "id_flux",
      list(vr_cle_etrangere("ug_uuid", "correspondance_ugf"), vr_cle_etrangere("corrige_id", "flux", "id_flux"))),
    vr_ressource("prelevements", "prelevements.csv", list(
      vr_champ("id_prelevement", "string", TRUE), vr_champ("id_flux", "string"),
      vr_champ("essence", "string", TRUE), vr_champ("classe_diametre_cm", "number"),
      vr_champ("volume_m3", "number", TRUE, minimum = 0),
      vr_champ("date_exploitation", "date"), vr_champ("ug_uuid", "string")), "id_prelevement",
      list(vr_cle_etrangere("id_flux", "flux"), vr_cle_etrangere("ug_uuid", "correspondance_ugf"))),
    vr_ressource("correspondance_ugf", "correspondance_ugf.csv", list(
      vr_champ("ug_uuid", "string", TRUE), vr_champ("id_ugf", "string", TRUE)), "ug_uuid")
  )
  # sinistres : ressource declaree seulement a la demande (T29) ; jamais devinee par nom de fichier
  if (avec_sinistres) {
    res <- c(res, list(vr_ressource("sinistres", "sinistres.csv",
                                    list(vr_champ("id", "string"), vr_champ("date", "string")), "id")))
  }
  res
}
vr_noms_champs <- function(ressource) {
  r <- Filter(function(x) x$name == ressource, vr_ressources())[[1]]
  vapply(r$schema$fields, function(f) f$name, character(1))
}

# Écrit un paquet dans un répertoire temporaire (supprimé en fin de test) et
# renvoie son chemin. `flux` : liste de data.frame de vr_flux() ou un data.frame.
vr_paquet <- function(flux, prelevements = NULL, contrat = list(), colonnes_en_plus = NULL,
                      sinistres = FALSE, env = parent.frame()) {
  if (!is.data.frame(flux)) flux <- do.call(rbind, flux)
  ids <- is.na(flux$id_flux)
  flux$id_flux[ids] <- sprintf("10000000-0000-4000-8000-%012d", which(ids))
  # flux.csv = exactement les champs du schema, dans l'ordre du schema ; un champ facultatif
  # absent est ecrit vide ; un champ obligatoire retire a dessein par un test reste absent.
  champs <- vr_noms_champs("flux")
  obligatoires <- c("id_flux", "poste", "sens", "date_evenement", "exercice", "montant_eur")
  for (n in setdiff(champs, c(names(flux), obligatoires))) flux[[n]] <- NA
  flux <- flux[, intersect(champs, names(flux)), drop = FALSE]
  # colonnes ajoutees expres (T14, T29) : a la fin
  if (!is.null(colonnes_en_plus)) for (n in names(colonnes_en_plus)) flux[[n]] <- colonnes_en_plus[[n]]
  dir <- withr::local_tempdir(.local_envir = env)
  utils::write.csv(flux, file.path(dir, "flux.csv"), row.names = FALSE, na = "", fileEncoding = "UTF-8")
  # prelevements.csv est toujours ecrit (en-tete seul si NULL) : les trois ressources
  # declarees dans datapackage.json existent, le lecteur ne devine rien par nom de fichier.
  if (is.null(prelevements)) prelevements <- vr_lot("x")[0, ]
  utils::write.csv(prelevements, file.path(dir, "prelevements.csv"), row.names = FALSE,
                   na = "", fileEncoding = "UTF-8")
  utils::write.csv(data.frame(ug_uuid = unname(VR_UUID), id_ugf = names(VR_UUID)),
                   file.path(dir, "correspondance_ugf.csv"), row.names = FALSE, fileEncoding = "UTF-8")
  if (sinistres) {
    utils::write.csv(data.frame(id = 1, date = "2022-02-02"), file.path(dir, "sinistres.csv"),
                     row.names = FALSE)
  }
  base <- list(contrat_version = "1.0", producteur = "jeu d'essai",
               exporte_le = "2026-12-06T10:00:00Z", foret_id = VR_FORET, monnaie = "EUR",
               regime_tva = "ht", statut_foret = "privee")
  c_ <- utils::modifyList(base, contrat)
  c_ <- c_[!vapply(c_, is.null, logical(1))]
  jsonlite::write_json(list(name = "foret-fictive", profile = "tabular-data-package", contrat = c_,
                            resources = vr_ressources(sinistres)),
                       file.path(dir, "datapackage.json"), auto_unbox = TRUE, null = "null")
  dir
}

# Lot de prélèvement : vr_lot(id, essence, volume, id_flux, exploite = TRUE)
vr_lot <- function(id, essence = "CHSE", volume = 100, id_flux = NA, exploite = TRUE,
                   date_exploitation = "2024-06-01", classe = NA, ug = NA) {
  data.frame(id_prelevement = id, id_flux = id_flux, essence = essence,
             classe_diametre_cm = classe, volume_m3 = volume,
             date_exploitation = if (exploite) date_exploitation else NA_character_,
             ug_uuid = if (is.na(ug)) NA_character_ else VR_UUID[[ug]],
             stringsAsFactors = FALSE)
}

# Calcul avec les valeurs par défaut du jeu d'essai (t0/t1 en plein, prix 80 €/m3,
# déflateur plat). Les avertissements sont masqués sauf mention.
vr_calcul <- function(flux = NULL, t0 = vr_inv_plein(VR_T0), t1 = vr_inv_plein(VR_T1, c(U1 = 500, U2 = 700)),
                      prix = vr_prix(), deflateur = vr_deflateur_plat(), ..., avertir = FALSE) {
  f <- function() bilan_valeur_risque(inventaire_t1 = t1, inventaire_t0 = t0, flux = flux, prix = prix,
                                        deflateur = deflateur, ...)
  if (avertir) f() else suppressWarnings(f())
}
