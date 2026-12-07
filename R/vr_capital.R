# Capital sur pied Vc de la spec 076 (par. 4.3, 4.4, 7, 9), mission 171 :
# valeur de l'inventaire a la grille de prix, a l'arbre (inventaire en plein) ou a la
# classe de diametre (echantillonnage), et coherence avec le capital de P4 (spec 072).
# Fonction interne : bilan_valeur_risque() l'appellera. Aucun prix n'est invente :
# une essence sans prix donne une valeur NA, jamais zero.

# Classe de prix de chaque ligne d'inventaire : on appelle .vr_prix_classes_inventaire()
# (mission 170) sur chaque combinaison distincte essence / classe / diametre, au lieu de
# recopier sa regle (classes de 5 cm centrees, INTERFACE 17 et 20).
.vr_capital_classe_prix <- function(inv) {
  cols <- intersect(c("essence", "classe_diametre_cm", "diametre_cm"), names(inv))
  k <- do.call(paste, c(lapply(inv[cols], as.character), sep = "|"))
  u <- which(!duplicated(k))
  cl <- vapply(u, function(i) {
    .vr_prix_classes_inventaire(inv[i, cols, drop = FALSE])$classe_diametre_cm[1]
  }, numeric(1))
  cl[match(k, k[u])]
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

# Plan d'echantillonnage des lignes `echantillon` (spec par. 4.8, INTERFACE 23 a 25).
# Rend un data.frame, une ligne par ligne d'inventaire echantillon : `ligne` (indice dans
# `inv`), id_ugf, id_placette, poids (ha representes ; poids egaux si `poids` absent),
# vol_ha (volume de la ligne ramene a l'hectare, NA si surface de placette inconnue),
# poids_estime (TRUE si poids egaux). Reutilisable par la fourchette (mission 175).
.vr_capital_placettes <- function(inv) {
  i <- which(inv$mode_inventaire == "echantillon")
  n <- length(i)
  sp <- if ("surface_placette_m2" %in% names(inv)) as.numeric(inv$surface_placette_m2[i]) else rep(NA_real_, n)
  po <- if ("poids" %in% names(inv)) as.numeric(inv$poids[i]) else rep(NA_real_, n)
  pl <- if ("id_placette" %in% names(inv)) as.character(inv$id_placette[i]) else rep(NA_character_, n)
  # id_placette absent : les placettes ne se comptent pas, volume a l'hectare NA (amendement 30)
  sans_id <- is.na(pl) | !nzchar(pl)
  pl[sans_id] <- as.character(i[sans_id])
  sp[sans_id] <- NA_real_
  poids_estime <- is.na(po) & !is.na(sp)   # plan autoponderes : poids egaux
  po[poids_estime] <- 1
  data.frame(ligne = i, id_ugf = as.character(inv$id_ugf[i]), id_placette = pl, poids = po,
             vol_ha = as.numeric(inv$volume_m3[i]) * 10000 / sp, poids_estime = poids_estime,
             stringsAsFactors = FALSE)
}

# Estimateur unique en echantillon (spec par. 4.8) :
#   Vc = S x moyenne, ponderee par `poids`, du volume a l'hectare des placettes.
# Rend, pour chaque ligne, sa part du volume de l'UGF : S x poids x vol_ha / somme des
# poids des placettes DISTINCTES. Depend du rapport des poids, pas de leur somme.
# `vol_ha`, `poids`, `placette` : une valeur par ligne ; `surface_ha` : surface de l'UGF.
.vr_capital_estimer <- function(vol_ha, poids, placette, surface_ha) {
  u <- !duplicated(placette)
  surface_ha * poids * vol_ha / sum(poids[u])
}

# Calcule le capital d'un inventaire.
# inventaire : tableau du par. 7 (une date) ; grille : resultat de .vr_grille_prix() ou son
# data.frame `prix` ; etiquette : "t0" ou "t1" (colonne `inventaire` de par_classe).
# Rend list(vc_eur, vc_partiel_eur, essences_sans_prix, surface_ha, plan_connu, indicatif,
# par_classe, par_ugf). `indicatif` = TRUE quand les poids ont ete supposes egaux.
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
  nb <- if ("nb_tiges" %in% names(inv)) as.numeric(inv$nb_tiges) else rep(1, nrow(inv))
  nb[is.na(nb)] <- 1
  inv$vol <- as.numeric(inv$volume_m3) * nb   # plein : volume par tige x nombre de tiges

  # echantillon : Vc = S x moyenne ponderee du volume a l'hectare des placettes
  plan <- .vr_capital_placettes(inv)
  for (u in unique(plan$id_ugf)) {
    k <- plan$id_ugf == u
    l <- plan$ligne[k]
    inv$vol[l] <- if (anyNA(plan$vol_ha[k])) {
      NA_real_
    } else {
      .vr_capital_estimer(plan$vol_ha[k], plan$poids[k], plan$id_placette[k],
                          as.numeric(inv$surface_ugf_ha[l][1]))
    }
  }
  indicatif <- any(plan$poids_estime)
  plan_connu <- !anyNA(plan$vol_ha) && !indicatif
  if (!plan_connu) {
    rlang::warn(paste("Plan d'echantillonnage incomplet : poids absents (poids egaux, indicatif)",
                      "ou surface de placette absente (volume et valeur NA)."),
                class = "nemeton_vr_plan_inconnu")
  }

  inv$cl_prix <- .vr_capital_classe_prix(inv)
  inv$cl_aff <- .vr_capital_classe_affichage(inv)
  inv$niveau <- ifelse(inv$mode_inventaire == "plein", "arbre", "classe")

  cle <- function(e, c) paste(e, ifelse(is.na(c), "NA", format(c, trim = TRUE, digits = 15)), sep = "|")
  pcle <- cle(prix$essence, prix$classe_diametre_cm)
  p <- prix$prix_eur_m3[match(cle(inv$essence, inv$cl_prix), pcle)]
  inv$valeur <- inv$vol * p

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
       surface_ha = sum(surf), plan_connu = plan_connu, indicatif = indicatif,
       par_classe = par_classe, par_ugf = par_ugf)
}
