# Capital sur pied Vc de la spec 076 (par. 4.3, 4.4, 7, 9), mission 171 :
# valeur de l'inventaire a la grille de prix, a l'arbre (inventaire en plein) ou a la
# classe de diametre (echantillonnage), et coherence avec le capital de P4 (spec 072).
# Fonction interne : bilan_valeur_risque() l'appellera. Aucun prix n'est invente :
# une essence sans prix donne une valeur NA, jamais zero.

# Classe de diametre d'une ligne d'inventaire, au sens de la GRILLE de prix (classes de
# 5 cm centrees, INTERFACE 17 et 20) : `classe_diametre_cm` si renseignee, sinon
# 5 * round(diametre / 5), demi vers le haut. Meme regle que .vr_prix_classes_inventaire().
.vr_capital_classe_prix <- function(inv) {
  n <- nrow(inv)
  cl <- if ("classe_diametre_cm" %in% names(inv)) as.numeric(inv$classe_diametre_cm) else rep(NA_real_, n)
  if ("diametre_cm" %in% names(inv)) {
    d <- .vr_prix_pas_classe_cm * floor(as.numeric(inv$diametre_cm) / .vr_prix_pas_classe_cm + 0.5)
    cl <- ifelse(is.na(cl), d, cl)
  }
  cl
}

# Classe d'AFFICHAGE (par. 7, choix C6) : 5 cm, borne inferieure incluse ([40 ; 45[ -> 40).
.vr_capital_classe_affichage <- function(inv) {
  n <- nrow(inv)
  cl <- if ("classe_diametre_cm" %in% names(inv)) as.numeric(inv$classe_diametre_cm) else rep(NA_real_, n)
  if ("diametre_cm" %in% names(inv)) {
    d <- .vr_prix_pas_classe_cm * floor(as.numeric(inv$diametre_cm) / .vr_prix_pas_classe_cm)
    cl <- ifelse(is.na(cl), d, cl)
  }
  cl
}

# Volume (m3) que chaque ligne represente a l'echelle de l'UGF.
# Plein : volume par tige x nombre de tiges. Echantillon : volume de la placette ramene
# a l'hectare (10 000 / surface_placette_m2) puis multiplie par `poids` (ha representes).
# Plan inconnu (colonnes absentes ou NA) : NA, sans extrapolation inventee.
.vr_capital_volume <- function(inv) {
  n <- nrow(inv)
  v <- as.numeric(inv$volume_m3)
  nb <- if ("nb_tiges" %in% names(inv)) as.numeric(inv$nb_tiges) else rep(1, n)
  nb[is.na(nb)] <- 1
  vol <- v * nb
  ech <- inv$mode_inventaire == "echantillon"
  if (any(ech)) {
    sp <- if ("surface_placette_m2" %in% names(inv)) as.numeric(inv$surface_placette_m2) else rep(NA_real_, n)
    po <- if ("poids" %in% names(inv)) as.numeric(inv$poids) else rep(NA_real_, n)
    vol[ech] <- v[ech] * 10000 / sp[ech] * po[ech]
  }
  vol
}

# Calcule le capital d'un inventaire.
# inventaire : tableau du par. 7 (une date) ; grille : resultat de .vr_grille_prix() ou son
# data.frame `prix` ; etiquette : "t0" ou "t1" (colonne `inventaire` de par_classe).
# Rend list(vc_eur, vc_partiel_eur, essences_sans_prix, surface_ha, plan_connu,
# par_classe, par_ugf).
.vr_capital <- function(inventaire, grille, etiquette = "t1") {
  inv <- as.data.frame(inventaire, stringsAsFactors = FALSE)
  manque <- setdiff(c("id_ugf", "surface_ugf_ha", "mode_inventaire", "essence", "volume_m3"), names(inv))
  if (length(manque)) {
    rlang::abort(sprintf("Colonnes d'inventaire manquantes : %s.", paste(manque, collapse = ", ")),
                 class = "nemeton_vr_inventaire_colonne", call = NULL)
  }
  if (!all(inv$mode_inventaire %in% c("plein", "echantillon"))) {
    rlang::abort("mode_inventaire doit valoir 'plein' ou 'echantillon'.",
                 class = "nemeton_vr_inventaire_colonne", call = NULL)
  }
  prix <- if (is.data.frame(grille)) grille else grille$prix

  inv$essence <- as.character(inv$essence)
  inv$vol <- .vr_capital_volume(inv)
  inv$cl_prix <- .vr_capital_classe_prix(inv)
  inv$cl_aff <- .vr_capital_classe_affichage(inv)
  inv$niveau <- ifelse(inv$mode_inventaire == "plein", "arbre", "classe")

  cle <- function(e, c) paste(e, ifelse(is.na(c), "NA", format(c, trim = TRUE, digits = 15)), sep = "|")
  pcle <- cle(prix$essence, prix$classe_diametre_cm)
  p <- prix$prix_eur_m3[match(cle(inv$essence, inv$cl_prix), pcle)]
  inv$valeur <- inv$vol * p

  ech_inconnu <- inv$mode_inventaire == "echantillon" & is.na(inv$vol)
  plan_connu <- !any(ech_inconnu)
  if (!plan_connu) {
    rlang::warn("Plan d'echantillonnage inconnu (surface_placette_m2 ou poids absents) : volume et valeur non extrapoles (NA).",
                class = "nemeton_vr_plan_inconnu")
  }

  sans_prix <- sort(unique(inv$essence[is.na(p) & !is.na(inv$vol)]))
  # une essence sans prix rend le total NA ; le partiel ne compte que les lignes valorisees
  vc <- if (any(is.na(inv$valeur))) NA_real_ else sum(inv$valeur)
  partiel <- sum(inv$valeur, na.rm = TRUE)

  somme_na <- function(x) if (anyNA(x)) NA_real_ else sum(x)

  # par classe : memes classes a l'affichage quel que soit le niveau de calcul
  k <- cle(paste(inv$id_ugf, inv$essence), inv$cl_aff)
  u <- !duplicated(k)
  f <- factor(k, unique(k))
  par_classe <- data.frame(id_ugf = inv$id_ugf[u], inventaire = rep(etiquette, sum(u)),
                           essence = inv$essence[u], classe_diametre_cm = inv$cl_aff[u],
                           niveau = inv$niveau[u],
                           volume_m3 = as.numeric(tapply(inv$vol, f, somme_na)),
                           valeur_eur = as.numeric(tapply(inv$valeur, f, somme_na)),
                           stringsAsFactors = FALSE)

  # par UGF : surface, volume, valeur, et P1 (m3/ha) pour comparer a P4 (spec 072)
  ug <- unique(inv$id_ugf)
  surf <- vapply(ug, function(x) as.numeric(inv$surface_ugf_ha[inv$id_ugf == x][1]), numeric(1))
  vol_ug <- vapply(ug, function(x) somme_na(inv$vol[inv$id_ugf == x]), numeric(1))
  vc_ug <- vapply(ug, function(x) somme_na(inv$valeur[inv$id_ugf == x]), numeric(1))
  par_ugf <- data.frame(id_ugf = ug, surface_ugf_ha = surf, volume_m3 = vol_ug,
                        p1_m3_ha = vol_ug / surf, vc_eur = vc_ug, vc_eur_ha = vc_ug / surf,
                        stringsAsFactors = FALSE)

  list(vc_eur = vc, vc_partiel_eur = partiel, essences_sans_prix = sans_prix,
       surface_ha = sum(surf), plan_connu = plan_connu, par_classe = par_classe, par_ugf = par_ugf)
}
