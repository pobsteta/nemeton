# Jeux d'essai du lot 4 « Scénarios » (spec 076, spec-lot4.md § 11), mission 243.
# Écrits à partir de la spec seule, sans lire d'implémentation. Charge outils-lot3.R (donc lots 1 et 2).
# Forêt L4-A : 2 UGF de 10 ha, Vc = 3 000 €/ha (K_u = 30 000, K = 60 000), δ = 90 €/ha/an (G = 1 800 €/an),
# R1..R4 = 0 (d = part_perdue). Les aléas de P4 sont surchargés par `parametres$p4$aleas` (INTERFACE-lot4.md § 2).

source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)

# --- Forêt L4-A --------------------------------------------------------------
vr_ugf_l4a <- function(capital = 3000, gain = 90, mode_delta = "p4", R = c(0, 0, 0, 0), essence = "CHSE") {
  u <- rbind(vr_ugf_l3a(capital = capital, gain = gain, R = R, mode_delta = mode_delta, essence = essence),
             vr_ugf_l3a(capital = capital, gain = gain, R = R, mode_delta = mode_delta, essence = essence))
  u$id_ugf <- c("U1", "U2")
  u
}

# Un aléa P4 : tous les aléas absents de `...` ont p_max = 0 (aucun sinistre).
vr_aleas_l4 <- function(...) {
  def <- list(
    incendie             = list(score = "R1", p_max = 0, part_perdue = 0.80, portee = "localisee"),
    tempete              = list(score = "R2", p_max = 0, part_perdue = 0.50, portee = "systemique"),
    secheresse_sanitaire = list(score = c("R3", "R5"), p_max = 0, part_perdue = 0.40, portee = "systemique"),
    abroutissement       = list(score = "R4", p_max = 0, part_perdue = 0.10, portee = "localisee"))
  x <- list(...)
  for (a in names(x)) for (champ in names(x[[a]])) def[[a]][[champ]] <- x[[a]][[champ]]
  def
}

# risque_valeur() sur L4-A, aléas injectés. Les avertissements du lot 3 (valeurs provisoires) ne sont pas
# supprimés ici : l'appelant enveloppe, s'il n'en vérifie aucun.
vr_risque_l4a <- function(aleas = vr_aleas_l4(), mode_delta = "p4", gain = 90, mortalite = NULL) {
  risque_valeur(vr_ugf_l4a(gain = gain, mode_delta = mode_delta), mortalite = mortalite,
                parametres = list(p4 = list(aleas = aleas)))
}

# Mortalité de fond seule, aléas non calés (m_cata = NA : INTERFACE-lot4.md § 2).
vr_mortalite_fond <- function(m_fond = 0.001) {
  data.frame(essence = "CHSE", m_fond = m_fond, m_cata = NA_real_, m_cata_ic_bas = NA_real_,
             m_cata_ic_haut = NA_real_, niveau = "ser", stringsAsFactors = FALSE)
}

# --- Test de crise -----------------------------------------------------------
# Une UGF, un groupe d'essences par ligne (`essence`), capital en €/ha.
vr_ugf_crise <- function(capital = 3000, gain = 90, essence = "CHSE", surface = 10) {
  u <- vr_ugf_l3a(capital = capital, gain = gain, R = c(0, 0, 0, 0), essence = essence, surface = surface)
  u$id_ugf <- paste0("U", seq_len(nrow(u)))
  u
}

# --- Regret : classes de diamètre (L4-T18, T19) --------------------------------
# Une ligne par classe : capital Vc_c (€/ha), gain_valeur δ_c (€/ha/an), pertes_retirees Π_c (€/ha/an).
vr_classes_regret <- function() {
  data.frame(classe = c("PB", "GB"), capital = c(1000, 2000), gain_valeur = c(60, 30),
             pertes_retirees = c(4, 8), stringsAsFactors = FALSE)
}
vr_scenarios_regret <- function(avec_crise = TRUE) {
  s <- list(central = list(k_climat = 1), degrade = list(k_climat = 0.8))
  if (avec_crise) s$crise <- list(k_climat = 1, crise = TRUE)
  s
}
VR_REGRET_PARAM <- function(crise_avant_vente = TRUE) {
  list(r = 0.02, d = 0.5, pi = 0.3, duree_pi = 3, annee_crise = 1, crise_avant_vente = crise_avant_vente)
}

# --- Bilan élargi (L4-T20 à T22) -----------------------------------------------
# Volumes du compte d'actifs du lot 1 : une essence, V_t0 = 200, V_t1 = 210 m³/ha, S = 10 ha, D = 3 ans.
vr_volumes_l4 <- function(v0 = 200, v1 = 210, essence = "FASY", surface = 10, duree = 3, annee = 2025L,
                          infradensite = 0.45, bef = 1.30) {
  list(t0 = data.frame(essence = essence, volume_m3_ha = v0, stringsAsFactors = FALSE),
       t1 = if (is.null(v1)) NULL else data.frame(essence = essence, volume_m3_ha = v1, stringsAsFactors = FALSE),
       surface_ha = surface, duree_ans = duree, annee = annee,
       infradensite = stats::setNames(infradensite, essence), bef = bef)
}
vr_bilan_l4 <- function() suppressWarnings(vr_calcul())   # bilan réel du lot 1 (jeu par défaut)

# Biodiversité : une ligne par indicateur, valeur à t0 et t1, méthode à chaque date.
vr_biodiv_l4 <- function(methode_t1_b2 = "lidar") {
  data.frame(indicateur = c("B1", "N1", "N2", "B2", "B3", "N3", "B5", "B4", "N5"),
             t0 = c(0.5, 0.4, 0.6, 0.30, 0.50, 0.55, 0.40, 0.45, 0.35),
             t1 = c(0.5, 0.4, 0.6, 0.35, 0.45, 0.60, 0.50, 0.40, 0.30),
             methode_t0 = c(rep("ref", 3), "lidar", "ref", "ref", "lidar", "s2", "emb"),
             methode_t1 = c(rep("ref", 3), methode_t1_b2, "ref", "ref", "lidar", "s2", "emb"),
             stringsAsFactors = FALSE)
}

# Racine du dépôt (sources) ou du paquet installé.
vr_racine_pkg <- function() {
  src <- testthat::test_path("..", "..")
  if (file.exists(file.path(src, "DESCRIPTION"))) src else system.file(package = "nemeton")
}
