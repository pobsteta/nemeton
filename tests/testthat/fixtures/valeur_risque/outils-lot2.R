# Jeux d'essai du lot 2 « Production de valeur » (spec 076, spec-lot2.md § 10), mission 234.
# Écrits à partir de la spec seule, sans lire d'implémentation. Charge outils.R (lot 1).
# Forêt L2-A : U1 (10 ha), plein, CHSE, tarif SCHR. Volumes par tige de l'inventaire : 1 ; 4/3 ; 12/7 m3.
# Le tarif ne donne que les RAPPORTS v(c+5)/v(c) = 4/3, 9/7, 5/4 (D51) ; avec numero = 10 SCHR rend
# en absolu 1,35 ; 1,8 ; 2,3143 m3, qui ne servent pas (volume de la classe c+5 = volume observe x rapport).

source(testthat::test_path("fixtures", "valeur_risque", "outils.R"), local = TRUE)

# Une tige = une ligne ; diamètre = borne de classe (tarif SCHR : f(D) = (D-5)(D-10)).
VR_VOL_TIGE <- c(`40` = 1, `45` = 4 / 3, `50` = 12 / 7)
vr_inv_arbres <- function(date, n = c(`40` = 300, `45` = 120), id_ugf = "U1", surf = 10,
                          essence = "CHSE", ...) {
  d <- do.call(rbind, lapply(names(n), function(cl) {
    if (n[[cl]] == 0) return(NULL)
    x <- data.frame(id_ugf = id_ugf, vocation = "production", surface_ugf_ha = surf,
                    date_inventaire = as.character(date), mode_inventaire = "plein",
                    essence = essence, diametre_cm = as.numeric(cl),
                    volume_m3 = VR_VOL_TIGE[[cl]], nb_tiges = 1L, stringsAsFactors = FALSE)
    x[rep(1L, n[[cl]]), , drop = FALSE]
  }))
  extra <- list(...)
  for (nm in names(extra)) d[[nm]] <- extra[[nm]]
  d
}
vr_t1_l2a <- function() vr_inv_arbres(VR_T1, c(`40` = 300, `45` = 120))
vr_t0_l2a <- function() vr_inv_arbres(VR_T0, c(`40` = 280, `45` = 60))

# Prix saisis par classe (euros de 2025 = année de t1 : aucune déflation).
vr_prix_l2a <- function(p40 = 70, p45 = 90, p50 = 100, annee = 2025L, p55 = NULL) {
  cl <- c(40, 45, 50, if (!is.null(p55)) 55)
  data.frame(essence = "CHSE", classe_diametre_cm = cl, prix_eur_m3 = c(p40, p45, p50, p55),
             annee_prix = annee, stringsAsFactors = FALSE)
}

# Table d'accroissement en diamètre (colonnes obligatoires de la spec § 5.1).
vr_g <- function(g = c(`40` = 0.4, `45` = 0.3), essence = "CHSE") {
  data.frame(essence = essence, classe_diametre_cm = as.numeric(names(g)),
             accroissement_cm_an = unname(g), convention_classe = "borne_inf",
             grandeur = "diametre", ecorce = "sur_ecorce", source = "jeu d'essai",
             stringsAsFactors = FALSE)
}
vr_tarif <- function(essence = "CHSE") {
  data.frame(essence = essence, type = "SCHR", numero = 10, stringsAsFactors = FALSE)
}

vr_id <- function(i) sprintf("20000000-0000-4000-8000-%012d", i)

# Paquet de L2-T5 : un lot de `volume` m3 de la classe 40 exploité le 2022-06-01, vendu `montant`.
vr_paquet_t5 <- function(extra = NULL, volume = 30, montant = 2100, env = parent.frame()) {
  fl <- list(vr_recette("bois_sur_pied", "2022-06-01", montant, quantite = volume, unite = "m3",
                        essence = "CHSE", ug = "U1", id = vr_id(1)))
  vr_paquet(c(fl, extra),
            prelevements = vr_lot("L1", volume = volume, id_flux = vr_id(1), classe = 40, ug = "U1",
                                  date_exploitation = "2022-06-01"),
            env = env)
}
# Paquet de L2-T4 / T32 : lot de 25 m3 exploité en 2027, après l'inventaire de référence.
vr_paquet_2027 <- function(env = parent.frame()) {
  vr_paquet(list(vr_recette("bois_sur_pied", "2027-06-01", 1750, quantite = 25, unite = "m3",
                            essence = "CHSE", ug = "U1", id = vr_id(2))),
            prelevements = vr_lot("L2", volume = 25, id_flux = vr_id(2), classe = 40, ug = "U1",
                                  date_exploitation = "2027-06-01"),
            env = env)
}

# Appel de production_valeur() avec les défauts du jeu d'essai. Les avertissements ne fuient pas dans
# la sortie de test : ils sont captés (classes conservées) dans `VR_AVERT` et lus par vr_avertissements().
# (L'argument `avertir` est conservé pour compatibilité ; il n'a plus d'effet : on capte toujours.)
VR_AVERT <- new.env()
VR_AVERT$classes <- character()
vr_prod <- function(t1 = vr_t1_l2a(), t0 = NULL, g = NULL, tarif = vr_tarif(), prix = vr_prix_l2a(),
                    flux = NULL, deflateur = vr_deflateur_plat(), ..., avertir = FALSE) {
  withCallingHandlers(
    production_valeur(inventaire_t1 = t1, inventaire_t0 = t0, flux = flux,
                      accroissement_diametre = g, tarif_volume = tarif,
                      prix = prix, deflateur = deflateur, ...),
    warning = function(w) {
      VR_AVERT$classes <- c(VR_AVERT$classes, class(w))
      invokeRestart("muffleWarning")
    })
}
# Classes de tous les avertissements levés par `expr`, y compris ceux captés par vr_prod() dedans.
vr_avertissements <- function(expr) {
  VR_AVERT$classes <- character()
  cl <- character()
  withCallingHandlers(force(expr), warning = function(w) {
    cl <<- c(cl, class(w))
    invokeRestart("muffleWarning")
  })
  unique(c(cl, VR_AVERT$classes))
}

# Déflateur plat prolongé jusqu'à `fin` (2027 : lots exploités en 2027, L2-T4 / T32).
vr_deflateur_plat <- function(fin = 2026L) {
  data.frame(annee = 2015:fin, indice = 100, serie_id = "TEST-PLAT", source = "jeu d'essai",
             stringsAsFactors = FALSE)
}

# L2-A en echantillonnage « fidele » : 2 placettes de 5 000 m2, par placette 15 tiges de la classe 40
# (15 m3) et 6 tiges de la classe 45 (8 m3) -> N = 300 et 120 sur 10 ha.
vr_t1_echantillon_l2a <- function() {
  d <- data.frame(id_ugf = "U1", vocation = "production", surface_ugf_ha = 10,
                  date_inventaire = as.character(VR_T1), mode_inventaire = "echantillon",
                  essence = "CHSE", stringsAsFactors = FALSE)
  d <- rbind(cbind(d, classe_diametre_cm = 40, nb_tiges = 15, volume_m3 = 15),
             cbind(d, classe_diametre_cm = 45, nb_tiges = 6, volume_m3 = 8))
  d <- d[rep(1:2, each = 2), ]
  d$id_placette <- rep(c("P1", "P2"), 2)
  d$surface_placette_m2 <- 5000
  d$poids <- 5
  d
}
