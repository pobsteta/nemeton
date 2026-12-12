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

# risque_valeur() sur L4-A, aléas injectés. Aucun avertissement n'est étouffé : ceux du lot 3 (valeurs
# provisoires) restent visibles dans le rapport de testthat, sans faire échouer un test.
vr_risque_l4a <- function(aleas = vr_aleas_l4(), mode_delta = "p4", gain = 90, mortalite = NULL, capital = 3000) {
  risque_valeur(vr_ugf_l4a(capital = capital, gain = gain, mode_delta = mode_delta), mortalite = mortalite,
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
  list(r = 0.02, d = 0.5, pi = 0.3, duree_pi_ans = 3, annee_crise = 1, crise_avant_vente = crise_avant_vente)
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
vr_bilan_l4 <- function() vr_calcul()   # bilan réel du lot 1 (jeu par défaut)

# Biodiversité : une ligne par indicateur, valeur à t0 et t1, méthode à chaque date.
vr_biodiv_l4 <- function(methode_t1_b2 = "lidar") {
  data.frame(indicateur = c("B1", "N1", "N2", "B2", "B3", "N3", "B5", "B4", "N5"),
             t0 = c(0.5, 0.4, 0.6, 0.30, 0.50, 0.55, 0.40, 0.45, 0.35),
             t1 = c(0.5, 0.4, 0.6, 0.35, 0.45, 0.60, 0.50, 0.40, 0.30),
             methode_t0 = c(rep("ref", 3), "lidar", "ref", "ref", "lidar", "s2", "emb"),
             methode_t1 = c(rep("ref", 3), methode_t1_b2, "ref", "ref", "lidar", "s2", "emb"),
             stringsAsFactors = FALSE)
}

# --- Tolérances ---------------------------------------------------------------------------------
# `expect_equal(x, y, tolerance = t)` est RELATIVE dès que |y| > t : une tolérance pensée en unités (euros,
# probabilité, écarts-types de Monte-Carlo) s'écrit donc en ABSOLU, avec ce helper. Échoue si x et y n'ont pas
# la même longueur, si x est vide ou contient NA. N'étouffe aucun avertissement.
expect_proche <- function(x, y, abs_tol, info = "") {
  if (length(x) == 0L || length(x) != length(y) || anyNA(x) || anyNA(y)) {
    return(testthat::fail(sprintf("expect_proche : longueurs %d et %d, ou NA", length(x), length(y)), info = info))
  }
  ecart <- max(abs(unname(x) - unname(y)))
  testthat::expect_lt(ecart, abs_tol, label = paste("ecart absolu maximal", info))
}

# Valeur d'un paramètre du yml : scalaire, ou liste portant `valeur` (D79).
vr_val <- function(x) if (is.list(x) && !is.null(x$valeur)) x$valeur else x

# Loi exacte de la perte annuelle de L4-A (L4-T10) : tempête systémique d = 0,5 (K = 60 000), incendie
# localisé d = 0,8 sur chaque UGF (K_u = 30 000), P_incendie = 0,01 ; 8 combinaisons. Rend la moyenne, l'écart-type,
# et les tolérances absolues à 4 écarts-types de Monte-Carlo pour n tirages (spec § 11 : 4 sd / racine n pour la
# moyenne ; 4 écarts-types de l'estimateur pour l'écart-type, par le moment centré d'ordre 4).
vr_loi_perte_l4 <- function(p_tempete, n = 1e5, p_incendie = 0.01) {
  v <- numeric(); pr <- numeric()
  for (t in 0:1) for (i1 in 0:1) for (i2 in 0:1) {
    pr <- c(pr, (if (t) p_tempete else 1 - p_tempete) * (if (i1) p_incendie else 1 - p_incendie) *
                (if (i2) p_incendie else 1 - p_incendie))
    v <- c(v, sum(30000 * (1 - (1 - 0.5 * t) * (1 - 0.8 * c(i1, i2)))))
  }
  vr_moments(v, pr, n)
}
# Moments d'une loi discrète (valeurs v, probabilités pr) et tolérances absolues à 4 écarts-types pour n tirages.
vr_moments <- function(v, pr, n) {
  m <- sum(pr * v); s2 <- sum(pr * (v - m)^2); mu4 <- sum(pr * (v - m)^4)
  list(moyenne = m, sd = sqrt(s2), variance = s2,
       tol_moyenne = 4 * sqrt(s2 / n),
       tol_variance = 4 * sqrt((mu4 - s2^2) / n),
       tol_sd = 4 * sqrt((mu4 - s2^2) / n) / (2 * sqrt(s2)))
}

# --- Regret : richesse W par formule (spec § 7), jamais recopiée d'un tableau --------------------------
# opt : vecteur logique nommé (PB, GB) : TRUE = garder la classe ; k : k_climat ; crise : le sinistre a lieu ;
# crise_avant_vente : vente après la crise (m1). Classes de vr_classes_regret(), r = 0,02, d = 0,5, pi = 0,3,
# h = 20, a = 1.
vr_w_formule <- function(garder, k = 1, crise = FALSE, crise_avant_vente = TRUE,
                         r = 0.02, d = 0.5, pi = 0.3, h = 20, a = 1) {
  cl <- vr_classes_regret()
  W <- 0
  for (i in seq_len(nrow(cl))) {
    Vc <- cl$capital[i]; g <- (k * cl$gain_valeur[i] - cl$pertes_retirees[i]) / Vc
    W <- W + if (garder[[cl$classe[i]]]) {
      Vc * (1 + g)^h * (if (crise) (1 - d) else 1)
    } else if (crise && crise_avant_vente) {
      Vc * (1 + g)^a * (1 - d) * (1 - pi) * (1 + r)^(h - a)
    } else {
      Vc * (1 + r)^h
    }
  }
  W
}
VR_OPTIONS_REGRET <- list(capitaliser = c(PB = TRUE, GB = TRUE), recolter_PB = c(PB = FALSE, GB = TRUE),
                          recolter_GB = c(PB = TRUE, GB = FALSE), recolter_tout = c(PB = FALSE, GB = FALSE))
# Matrice W (options x scénarios) par formule ; scénarios : central (k = 1), degrade (k = 0,8), crise (k = 1).
vr_matrice_w_formule <- function(options = names(VR_OPTIONS_REGRET), avec_crise = TRUE, crise_avant_vente = TRUE) {
  sc <- list(central = list(k = 1, crise = FALSE), degrade = list(k = 0.8, crise = FALSE))
  if (avec_crise) sc$crise <- list(k = 1, crise = TRUE)
  W <- t(vapply(options, function(o) vapply(sc, function(s)
    vr_w_formule(VR_OPTIONS_REGRET[[o]], s$k, s$crise, crise_avant_vente), numeric(1)), numeric(length(sc))))
  colnames(W) <- names(sc); rownames(W) <- options
  W
}
