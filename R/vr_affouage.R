# Affouage : taxe en recette de gestion, volume delivre, avantage aux habitants
# (spec 076 par. 4.5, mission 173, T34). Fonction interne : bilan_valeur_risque()
# (autre mission) l'appellera. nemeton ne depend jamais de sommieR.

# Classe de 5 cm de chaque ligne d'inventaire.
.vr_affouage_classes <- function(inv) {
  # la regle de classe est celle de .vr_prix_classes_inventaire() (mission 170), appelee une fois
  # par couple (diametre, classe) distinct puis reportee sur les lignes.
  cle <- do.call(paste, c(inv[intersect(c("diametre_cm", "classe_diametre_cm"), names(inv))], sep = "|"))
  uniques <- !duplicated(cle)
  cl <- vapply(which(uniques), function(i) {
    r <- .vr_prix_classes_inventaire(inv[i, , drop = FALSE])$classe_diametre_cm
    if (length(r)) r[1] else NA_real_
  }, numeric(1))
  unname(cl[match(cle, cle[uniques])])
}

# Prix de la grille pour une essence et une classe. Ordre : classe exacte ; sinon ligne de
# l'essence sans classe ; sinon essence a classes : prix unique si toutes les classes ont le
# meme, sinon moyenne des classes ponderee par le volume de l'inventaire de l'essence (a defaut
# de volume, moyenne simple) avec `moyen = TRUE` ; sinon NA. Aucun prix invente.
.vr_affouage_prix <- function(prix, essence, classe = NA_real_, inventaire = NULL) {
  nul <- list(prix = NA_real_, moyen = FALSE)
  if (is.na(essence)) return(nul)
  p <- prix[prix$essence == essence & !is.na(prix$prix_eur_m3), , drop = FALSE]
  if (!nrow(p)) return(nul)
  if (!is.na(classe)) {
    k <- which(!is.na(p$classe_diametre_cm) & p$classe_diametre_cm == classe)
    if (length(k)) return(list(prix = p$prix_eur_m3[k[1]], moyen = FALSE))
  }
  k <- which(is.na(p$classe_diametre_cm))
  if (length(k)) return(list(prix = p$prix_eur_m3[k[1]], moyen = FALSE))
  if (length(unique(p$prix_eur_m3)) == 1L) return(list(prix = p$prix_eur_m3[1], moyen = FALSE))
  w <- rep(NA_real_, nrow(p))
  if (!is.null(inventaire) && nrow(inventaire) && "volume_m3" %in% names(inventaire)) {
    i <- inventaire[as.character(inventaire$essence) == essence, , drop = FALSE]
    if (nrow(i)) {
      cl <- .vr_affouage_classes(i)
      w <- vapply(p$classe_diametre_cm, function(c_) sum(i$volume_m3[!is.na(cl) & cl == c_], na.rm = TRUE),
                  numeric(1))
    }
  }
  if (all(is.na(w)) || sum(w) <= 0) w <- rep(1, nrow(p))
  list(prix = sum(p$prix_eur_m3 * w) / sum(w), moyen = TRUE)
}

# Affouage sur des flux deja filtres a la periode et deflates (montant_eur en euros de t1).
# flux : data.frame(id_flux, poste, montant_eur, quantite, unite, essence) ;
# lots : prelevements (id_flux, essence, classe_diametre_cm, volume_m3) ou NULL ;
# grille : `.vr_grille_prix()$prix` (ou la liste entiere) en euros de t1 ;
# inventaire : tableau du spec par. 7 (volume_m3 pondere le prix moyen d'une essence a classes).
# Rend list(taxe_affouage_eur, volume_delivre_m3, valeur_sur_pied_eur,
# avantage_habitants_eur, sans_volume, sans_prix). L'avantage reste hors du bilan.
.vr_affouage <- function(flux, lots = NULL, grille, inventaire = NULL) {
  prix <- if (is.data.frame(grille)) grille else grille$prix
  f <- flux[flux$poste == "bois_delivres", , drop = FALSE]
  if (!nrow(f)) {
    return(list(taxe_affouage_eur = 0, volume_delivre_m3 = 0, valeur_sur_pied_eur = 0,
                avantage_habitants_eur = 0, sans_volume = character(), sans_prix = character()))
  }
  for (n in c("quantite", "unite", "essence")) if (!n %in% names(f)) f[[n]] <- NA

  u <- unique(stats::na.omit(prix$prix_eur_m3))
  prix_unique <- if (length(u) == 1L) u else NA_real_
  volume <- rep(NA_real_, nrow(f))
  valeur <- rep(NA_real_, nrow(f))
  sans_prix <- character()
  moyen <- character()
  for (i in seq_len(nrow(f))) {
    l <- if (!is.null(lots) && nrow(lots)) lots[lots$id_flux %in% f$id_flux[i], , drop = FALSE] else NULL
    # volume : quantite en m3 de l'ecriture, a defaut les lots de prelevements.csv
    if (!is.na(f$quantite[i]) && identical(f$unite[i], "m3")) {
      volume[i] <- f$quantite[i]
    } else if (!is.null(l) && nrow(l)) {
      volume[i] <- sum(l$volume_m3)
    } else {
      next
    }
    # valeur sur pied : essence de l'ecriture, sinon essences des lots (au prorata),
    # sinon (decision de l'orchestrateur, T34) le prix unique de la grille ; rien d'autre.
    if (!is.na(f$essence[i])) {
      p <- .vr_affouage_prix(prix, f$essence[i], NA_real_, inventaire)
      if (is.na(p$prix)) sans_prix <- c(sans_prix, f$essence[i]) else valeur[i] <- volume[i] * p$prix
      if (p$moyen) moyen <- c(moyen, f$essence[i])
    } else if (!is.null(l) && nrow(l)) {
      r <- Map(function(e, c_) .vr_affouage_prix(prix, e, c_, inventaire), l$essence, l$classe_diametre_cm)
      pl <- vapply(r, function(x) x$prix, numeric(1))
      moyen <- c(moyen, l$essence[vapply(r, function(x) x$moyen, logical(1))])
      if (anyNA(pl)) {
        sans_prix <- c(sans_prix, l$essence[is.na(pl)])
      } else {
        valeur[i] <- volume[i] * sum(pl * l$volume_m3) / sum(l$volume_m3)
      }
    } else if (!is.na(prix_unique)) {
      valeur[i] <- volume[i] * prix_unique
    } else {
      sans_prix <- c(sans_prix, NA_character_)
    }
  }

  if (length(moyen)) {
    rlang::warn(sprintf("Affouage : prix moyen des classes de diametre applique pour %s.",
                        paste(unique(moyen), collapse = ", ")),
                class = "nemeton_vr_prix_moyen_toutes_classes")
  }
  taxe <- sum(f$montant_eur)
  sans_volume <- f$id_flux[is.na(volume)]
  if (length(sans_volume)) {
    rlang::warn(sprintf("Affouage : volume delivre absent pour %s, avantage aux habitants non calcule.",
                        paste(sans_volume, collapse = ", ")),
                class = "nemeton_vr_volume_affouage_absent")
  }
  sans_prix <- unique(sans_prix)
  if (length(sans_prix)) {
    rlang::warn(sprintf("Affouage : pas de prix pour %s, avantage aux habitants non calcule.",
                        paste(ifelse(is.na(sans_prix), "(essence inconnue)", sans_prix), collapse = ", ")),
                class = "nemeton_vr_affouage_prix_absent")
  }
  ok <- !anyNA(valeur) && !length(sans_volume)
  list(taxe_affouage_eur = taxe,
       volume_delivre_m3 = if (length(sans_volume)) NA_real_ else sum(volume),
       valeur_sur_pied_eur = if (ok) sum(valeur) else NA_real_,
       # signe rendu tel quel : negatif si la taxe depasse la valeur sur pied
       avantage_habitants_eur = if (ok) sum(valeur) - taxe else NA_real_,
       sans_volume = as.character(sans_volume), sans_prix = sans_prix)
}
