# Jeux d'essai du lot 3 « Risque » (spec 076, spec-lot3.md § 10), mission 239.
# Écrits à partir de la spec seule, sans lire d'implémentation. Charge outils.R (lot 1) et outils-lot2.R.
# Forêt L3-A : U1 (10 ha), CHSE, Vc = 3 540 €/ha, δ de référence 121,36813, r = 0,02, R1..R4 = 80, 50, 60, 100.
# L3-M : jeux de mortalité IFN (T7, T8) ; L3-G : arbres de l'accroissement (T21, T22) ; paquet 1.1 : sinistres.

source(testthat::test_path("fixtures", "valeur_risque", "outils-lot2.R"), local = TRUE)

VR_ALEAS <- c("incendie", "tempete", "secheresse_sanitaire", "abroutissement")

# --- L3-A : une UGF au format P4 -------------------------------------------
vr_ugf_l3a <- function(capital = 3540, gain = 121.36813, vocation = "production", R = c(80, 50, 60, 100),
                       mode_delta = "reference", essence = "CHSE", surface = 10, ...) {
  u <- data.frame(id_ugf = "U1", vocation = vocation, capital = capital, gain_valeur = gain,
                  surface_ha = surface, essence = essence, mode_delta = mode_delta,
                  R1_norm = R[1], R2_norm = R[2], R3_norm = R[3], R4_norm = R[4],
                  stringsAsFactors = FALSE)
  extra <- list(...)
  for (nm in names(extra)) u[[nm]] <- extra[[nm]]
  u
}
# Mortalité calée : m_fond, m_cata par essence (colonnes de INTERFACE-lot3.md § 3).
vr_mortalite <- function(m_fond = 0.0010, m_cata = 0.0016, essence = "CHSE", ...) {
  data.frame(essence = essence, m_fond = m_fond, m_cata = m_cata,
             m_cata_ic_bas = m_cata * 0.5, m_cata_ic_haut = m_cata * 1.5, niveau = "ser",
             stringsAsFactors = FALSE, ...)
}

# --- L3-M : table ARBRE minimale pour ifn_mortalite() ------------------------
# Une ligne par arbre vivant à la première visite (VEGET = 0) ; V, W de la 1re visite ; VEGET5 = état 5 ans après.
vr_arbre_mort <- function(idp, v, veget5, ser = "A11", greco = "A", essence = "09", w = 1, campagne = "2020") {
  data.frame(CAMPAGNE = campagne, IDP = idp, A = seq_along(v), ESPAR = essence, SER = ser, GRECO = greco,
             VEGET = "0", VEGET5 = veget5, V = v, W = w, stringsAsFactors = FALSE)
}
# L3-T7 : placette A (V vivant 200, mort sur pied 2, chablis 0) ; B (300, 1,5, chablis 3).
vr_arbres_t7 <- function() {
  rbind(vr_arbre_mort("PA", c(198, 2), c("0", "M")),
        vr_arbre_mort("PB", c(295.5, 1.5, 3), c("0", "M", "1")))
}
# n placettes sans mortalité dans `ser` / `greco` (volume vivant 100), pour fabriquer la cascade.
vr_placettes_vivantes <- function(n, ser, greco, essence = "09", prefixe = "Z") {
  do.call(rbind, lapply(seq_len(n), function(i)
    vr_arbre_mort(paste0(prefixe, ser, i), 100, "0", ser = ser, greco = greco, essence = essence)))
}

# --- L3-G : arbres de l'accroissement (L3-T21) --------------------------------
# IR5 en mètres ; C13 = pi * D / 100 (m) ; une placette par arbre ; W = 10.
vr_arbre_g <- function(id, d_cm, ir5, acci = 0L, mortb = 0L, lib = 2L, ser = "A11", essence = "02") {
  data.frame(CAMPAGNE = "2020", IDP = id, A = 1L, ESPAR = essence, SER = ser, GRECO = "A", VEGET = "0",
             C13 = pi * d_cm / 100, IR5 = ir5, W = 10, ACCI = acci, MORTB = mortb, LIB = lib,
             stringsAsFactors = FALSE)
}
vr_arbres_t21 <- function() {
  rbind(vr_arbre_g("A", 42, 0.004, mortb = 0L), vr_arbre_g("B", 42, 0.006, mortb = 1L),
        vr_arbre_g("C", 47, 0.005), vr_arbre_g("E", 41, 0.001, mortb = 3L),
        vr_arbre_g("F", 45.5, 0.005))
}
vr_ligne_classe <- function(tab, classe) tab[tab$classe_diametre_cm == classe, , drop = FALSE]

# --- Paquet de flux 1.1 avec sinistres.csv ---------------------------------
VR_CHAMPS_SINISTRES <- list(
  vr_champ("id_sinistre", "string", TRUE), vr_champ("id_evenement", "string"),
  vr_champ("date_evenement", "date", TRUE), vr_champ("alea", "string", TRUE),
  vr_champ("exceptionnel", "boolean", TRUE), vr_champ("ug_uuid", "string"), vr_champ("essence", "string"),
  vr_champ("surface_ha", "number", minimum = 0), vr_champ("volume_sinistre_m3", "number", TRUE, minimum = 0),
  vr_champ("volume_recupere_m3", "number", minimum = 0), vr_champ("mode_vente", "string"),
  vr_champ("valeur_recuperee_eur", "number", minimum = 0), vr_champ("indemnite_assurance_eur", "number", minimum = 0),
  vr_champ("id_flux", "string"), vr_champ("corrige_id", "string"), vr_champ("commentaire", "string"))

# Un sinistre (une ligne). Les champs absents restent vides.
vr_sinistre <- function(id = "S1", volume = 50, recupere = NA, valeur = NA, alea = "tempete",
                        date = "2022-02-02", exceptionnel = TRUE, essence = "CHSE", ug = NA, mode_vente = NA,
                        indemnite = NA, id_flux = NA, id_evenement = NA, corrige_id = NA, surface = NA) {
  data.frame(id_sinistre = id, id_evenement = id_evenement, date_evenement = date, alea = alea,
             exceptionnel = if (exceptionnel) "oui" else "non",
             ug_uuid = if (is.na(ug)) NA_character_ else VR_UUID[[ug]], essence = essence,
             surface_ha = surface, volume_sinistre_m3 = volume, volume_recupere_m3 = recupere,
             mode_vente = mode_vente, valeur_recuperee_eur = valeur, indemnite_assurance_eur = indemnite,
             id_flux = id_flux, corrige_id = corrige_id, commentaire = NA_character_,
             stringsAsFactors = FALSE)
}

# Paquet 1.1 : prend le paquet 1.0 de vr_paquet(), écrit sinistres.csv, déclare la ressource, passe
# contrat_version à "1.1" et pose exhaustif / annees_observees dans le bloc `contrat` (INTERFACE-lot3.md § 4).
vr_paquet_11 <- function(flux = list(), sinistres = NULL, prelevements = NULL, exhaustif = NULL,
                         annees_observees = NULL, contrat = list(), env = parent.frame()) {
  if (!length(flux)) flux <- list(vr_recette("bois_sur_pied", "2021-06-01", 100, quantite = 1, unite = "m3",
                                             essence = "CHSE", ug = "U1", id = vr_id(99)))
  dir <- vr_paquet(flux, prelevements = prelevements, contrat = contrat, env = env)
  if (!is.null(sinistres)) {
    utils::write.csv(sinistres, file.path(dir, "sinistres.csv"), row.names = FALSE, na = "",
                     fileEncoding = "UTF-8")
  }
  dp <- jsonlite::read_json(file.path(dir, "datapackage.json"))
  dp$contrat$contrat_version <- "1.1"
  if (!is.null(exhaustif)) dp$contrat$exhaustif <- exhaustif
  if (!is.null(annees_observees)) dp$contrat$annees_observees <- as.list(annees_observees)
  if (!is.null(sinistres)) {
    dp$resources <- c(dp$resources, list(vr_ressource(
      "sinistres", "sinistres.csv", VR_CHAMPS_SINISTRES, "id_sinistre",
      list(vr_cle_etrangere("ug_uuid", "correspondance_ugf"), vr_cle_etrangere("id_flux", "flux"),
           vr_cle_etrangere("corrige_id", "sinistres", "id_sinistre")))))
  }
  jsonlite::write_json(dp, file.path(dir, "datapackage.json"), auto_unbox = TRUE, null = "null")
  dir
}

# Paquet de L3-T11 : L2-T5 (lot de 30 m3, 2 100 EUR) + sinistre de 50 m3, 30 m3 récupérés, vendus 1 600 EUR.
# Le second lot de 30 m3 est sans classe, rattaché par l'id_flux de la vente de 1 600 EUR.
vr_paquet_t11 <- function(avec_fichier = TRUE, env = parent.frame()) {
  fl <- list(vr_recette("bois_sur_pied", "2022-06-01", 2100, quantite = 30, unite = "m3",
                        essence = "CHSE", ug = "U1", id = vr_id(1)),
             vr_recette("bois_sur_pied", "2022-02-20", 1600, quantite = 30, unite = "m3",
                        essence = "CHSE", ug = "U1", id = vr_id(3)))
  lots <- rbind(vr_lot("L1", volume = 30, id_flux = vr_id(1), classe = 40, ug = "U1",
                       date_exploitation = "2022-06-01"),
                vr_lot("L3", volume = 30, id_flux = vr_id(3), ug = "U1", date_exploitation = "2022-02-20"))
  s <- if (avec_fichier) vr_sinistre("S1", 50, recupere = 30, valeur = NA, ug = "U1", mode_vente = "sur_pied",
                                     id_flux = vr_id(3)) else NULL
  vr_paquet_11(fl, s, lots, exhaustif = if (avec_fichier) TRUE, annees_observees = if (avec_fichier) 2020:2024,
               env = env)
}
