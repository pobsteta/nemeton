# delta de reference du lot 2 « Production de valeur » (spec 076, spec-lot2.md par. 4.1,
# mission 240 ; L2-T1, T3, T10, T30). Fonctions internes : production_valeur() (mission 5 de
# l'annexe A) les assemblera avec les taux, le statut, les flux et le mode mesure.
# Aucun prix, tarif ni accroissement n'est invente : un manque rend NA (jamais zero).
#
# A l'arbre (inventaire en plein), logarithmes (gf_Calculs() de M. Bruciamacchie) :
#   delta(e,c) = N x Vc_tige x g/5 x [ ln Pu(c+5)/Pu(c) + ln v(c+5)/v(c) ]
# A la classe (echantillonnage), probabilite de passage g/h (h = 5) x saut de valeur :
#   delta(e,c) = N x g/5 x [ Vc(c+5) - Vc(c) ]
# avec v(c+5) = volume observe par tige x rapport du tarif (D51, .vr_volume_classe_suivante()),
# Pu(c+5) lu dans la grille etendue (.vr_grille_prix(etendre = TRUE)). Parts a la classe par
# LMDI du saut de valeur (D15) : somme exacte.

# Valide la table d'accroissement en diametre (par. 5.1, D9). Rend une table normalisee.
# Colonne obligatoire absente : `nemeton_vr_prod_accroissement_colonne` ; valeur negative ou non
# finie : `nemeton_vr_prod_accroissement_invalide`. NULL rend NULL (inventaire sans table).
.vr_accroissement_lire <- function(accroissement_diametre) {
  if (is.null(accroissement_diametre)) return(NULL)
  g <- as.data.frame(accroissement_diametre, stringsAsFactors = FALSE)
  obligatoires <- c("essence", "classe_diametre_cm", "accroissement_cm_an", "convention_classe",
                    "grandeur", "ecorce", "source")
  manque <- setdiff(obligatoires, names(g))
  if (length(manque)) {
    rlang::abort(sprintf("accroissement_diametre : colonne(s) absente(s) : %s.",
                         paste(manque, collapse = ", ")),
                 class = "nemeton_vr_prod_accroissement_colonne", call = NULL)
  }
  acc <- suppressWarnings(as.numeric(g$accroissement_cm_an))
  if (any(!is.finite(acc)) || any(acc < 0)) {
    rlang::abort("accroissement_diametre : accroissement_cm_an doit etre fini et positif ou nul.",
                 class = "nemeton_vr_prod_accroissement_invalide", call = NULL)
  }
  # valeurs de D9 : jamais de repli silencieux sur une convention ou une grandeur inconnue
  inval <- function(col, ok) {
    x <- as.character(g[[col]])
    if (any(is.na(x) | !x %in% ok)) {
      rlang::abort(sprintf("accroissement_diametre : %s doit valoir %s.", col,
                           paste(sprintf("'%s'", ok), collapse = " ou ")),
                   class = "nemeton_vr_prod_accroissement_invalide", call = NULL)
    }
  }
  inval("convention_classe", c("centree", "borne_inf"))
  inval("grandeur", "diametre")
  inval("ecorce", c("sous_ecorce", "sur_ecorce"))
  g$essence <- as.character(g$essence)
  g$classe_diametre_cm <- as.numeric(g$classe_diametre_cm)
  g$accroissement_cm_an <- acc
  g$convention_classe <- as.character(g$convention_classe)
  g
}

# Accroissement (cm/an) de la classe de borne inferieure `c` de l'essence. `borne_inf` : lu tel
# quel ; `centree` (D18) : moyenne des deux classes centrees c et c + 5 qui encadrent [c ; c + 5[,
# NA si l'une manque. NA si l'essence ou la classe est absente.
.vr_accroissement_classe <- function(essence, classe, g) {
  out <- rep(NA_real_, length(classe))
  if (is.null(g) || !length(classe)) return(out)
  cle <- function(e, c) paste(e, format(c, trim = TRUE, digits = 15), sep = "|")
  gk <- cle(g$essence, g$classe_diametre_cm)
  lire <- function(c) g$accroissement_cm_an[match(cle(essence, c), gk)]
  conv <- g$convention_classe[match(essence, g$essence)]
  a <- lire(classe)
  centree <- !is.na(conv) & conv == "centree"
  if (any(centree)) a[centree] <- (a[centree] + lire(classe + .vr_tarif_pas_cm)[centree]) / 2
  a
}

# Prix de la grille pour (essence, classe) ; NA si absent. `grille` : data.frame de .vr_grille_prix().
.vr_grille_lire <- function(essence, classe, grille, colonne = "prix_eur_m3") {
  cle <- function(e, c) paste(e, ifelse(is.na(c), "NA", format(c, trim = TRUE, digits = 15)), sep = "|")
  grille[[colonne]][match(cle(essence, classe), cle(grille$essence, grille$classe_diametre_cm))]
}

# Lignes de calcul : une ligne par (UGF, essence, classe de prix) avec N tiges, le volume par tige
# observe `v` et le diametre `d` du rapport du tarif. Plein : une ligne d'inventaire = un arbre ;
# echantillon : totaux de l'UGF par l'estimateur unique (.vr_capital_estimer), v = V / N, d = classe.
.vr_delta_lignes <- function(inv) {
  inv <- as.data.frame(inv, stringsAsFactors = FALSE)
  inv$essence <- as.character(inv$essence)
  nb <- if ("nb_tiges" %in% names(inv)) as.numeric(inv$nb_tiges) else rep(1, nrow(inv))
  nb[is.na(nb)] <- 1
  cl <- .vr_capital_classe_prix(inv)
  d <- if ("diametre_cm" %in% names(inv)) as.numeric(inv$diametre_cm) else rep(NA_real_, nrow(inv))
  d[is.na(d)] <- cl[is.na(d)]
  tiges <- nb
  vol <- as.numeric(inv$volume_m3) * nb
  niveau <- ifelse(inv$mode_inventaire == "plein", "arbre", "classe")

  plan <- .vr_capital_placettes(inv)
  sp <- if ("surface_placette_m2" %in% names(inv)) as.numeric(inv$surface_placette_m2) else rep(NA_real_, nrow(inv))
  for (u in unique(plan$id_ugf)) {
    k <- plan$id_ugf == u
    l <- plan$ligne[k]
    s_ha <- as.numeric(inv$surface_ugf_ha[l][1])
    ok <- !is.na(plan$vol_ha[k])
    vol[l] <- if (all(ok)) {
      .vr_capital_estimer(plan$vol_ha[k], plan$poids[k], plan$id_placette[k], s_ha)
    } else NA_real_
    tiges[l] <- if (all(ok)) {
      .vr_capital_estimer(nb[l] * 10000 / sp[l], plan$poids[k], plan$id_placette[k], s_ha)
    } else NA_real_
  }
  # volume par tige observe : plein = la valeur de la ligne ; echantillon = V / N de la classe
  plein <- niveau == "arbre"
  v_tige <- ifelse(plein, as.numeric(inv$volume_m3), NA_real_)
  base <- data.frame(id_ugf = as.character(inv$id_ugf), surface_ugf_ha = as.numeric(inv$surface_ugf_ha),
                     essence = inv$essence, classe_diametre_cm = cl, niveau = niveau,
                     tiges = tiges, vol = vol, d = d, v_tige = v_tige, stringsAsFactors = FALSE)
  pl <- base[plein, , drop = FALSE]
  ec <- base[!plein, , drop = FALSE]
  if (nrow(ec)) {
    cle <- paste(ec$id_ugf, ec$essence, ec$classe_diametre_cm)
    f <- factor(cle, unique(cle))
    sn <- function(x) if (anyNA(x)) NA_real_ else sum(x)
    ag <- ec[!duplicated(cle), , drop = FALSE]
    ag$tiges <- as.numeric(tapply(ec$tiges, f, sn))
    ag$vol <- as.numeric(tapply(ec$vol, f, sn))
    ag$v_tige <- ag$vol / ag$tiges
    ag$d <- ag$classe_diametre_cm
    ec <- ag
  }
  out <- rbind(pl, ec)
  out[is.na(out$tiges) | out$tiges != 0, , drop = FALSE]
}

# Logarithme de la moyenne : L(a, b) = (b - a) / ln(b / a), L = a si a == b (LMDI, D15).
.vr_lmdi_poids <- function(a, b) ifelse(abs(b - a) < 1e-12 * pmax(abs(a), 1), a, (b - a) / log(b / a))

# Delta de reference (par. 4.1) d'un inventaire et d'une table d'accroissement.
# inventaire : sortie de valider_inventaire_vr() (un seul inventaire) ; grille : data.frame de
# .vr_grille_prix(..., etendre = TRUE)$prix ; accroissement : sortie de .vr_accroissement_lire() ;
# tarif_volume : table de .vr_tarif_lire() ; etiquette : "t1" (tarif lu a cette date).
# Rend list(production, par_classe, raisons) :
#   production : delta_eur_ha_an, part_composition_eur_ha_an, part_volume_eur_ha_an,
#     part_composition_pct, delta_volume_m3_ha_an, delta_partiel_eur_ha_an, essences_sans_prix,
#     classes_sans_prix, classes_sans_gradient (€/ha/an sur la surface S de l'inventaire) ;
#   par_classe : une ligne par (UGF, essence, classe), €/ha de l'UGF, `niveau` (arbre / classe),
#     `methode_passage` (log / passage), `gradient` (« avant ») ;
#   raisons : raisons d'un statut indicatif (`part_composition_non_mesurable`, `tarif_absent`,
#     `prix_classe_suivante_absent`, `gradient_prix_negatif`, `accroissement_absent`).
# Le delta est NA des qu'une ligne est NA (jamais complete par zero) ; `delta_partiel_eur_ha_an`
# somme les lignes valorisees. Un prix saisi sans classe (uniforme) ne mesure pas la composition :
# part NA, delta = part de volume (le logarithme du rapport de prix est nul).
.vr_delta_reference <- function(inventaire, grille, accroissement, tarif_volume, etiquette = "t1") {
  lg <- .vr_delta_lignes(inventaire)
  surf <- sum(vapply(unique(lg$id_ugf), function(u) lg$surface_ugf_ha[lg$id_ugf == u][1], numeric(1)))
  h <- .vr_tarif_pas_cm
  cp <- lg$classe_diametre_cm
  pu <- .vr_grille_lire(lg$essence, cp, grille)
  pu2 <- .vr_grille_lire(lg$essence, cp + h, grille)
  par_cl <- .vr_grille_lire(lg$essence, cp, grille, "prix_par_classe")
  par_cl2 <- .vr_grille_lire(lg$essence, cp + h, grille, "prix_par_classe")
  mesurable <- !is.na(par_cl) & !is.na(par_cl2) & par_cl & par_cl2
  rapport <- .vr_tarif_rapport(lg$essence, lg$d, tarif_volume, etiquette)
  g <- .vr_accroissement_classe(lg$essence, cp, accroissement)
  v1 <- .vr_volume_classe_suivante(lg$v_tige, rapport)
  facteur <- lg$tiges * g / h                    # N x g / (c' - c)
  arbre <- lg$niveau == "arbre"

  vc0 <- pu * lg$v_tige                          # Vc d'une tige de la classe c
  vc1 <- pu2 * v1                                # Vc d'une tige de la classe c + 5
  ln_p <- log(pu2 / pu)
  ln_v <- log(rapport)
  # a l'arbre : N x Vc_tige x g/h x ln ; a la classe : N x g/h x (Vc1 - Vc0), parts par LMDI
  poids <- ifelse(arbre, vc0, .vr_lmdi_poids(vc0, vc1))
  part_vol <- facteur * poids * ln_v
  part_comp <- facteur * poids * ln_p
  delta <- ifelse(arbre, part_vol + part_comp, facteur * (vc1 - vc0))
  dv <- facteur * lg$v_tige * ln_v              # m3/an

  # une ligne n'est valorisee que si prix, tarif et accroissement existent
  valide <- is.finite(delta)
  part_comp_ok <- ifelse(mesurable, part_comp, NA_real_)
  par_classe <- data.frame(id_ugf = lg$id_ugf, essence = lg$essence, classe_diametre_cm = cp,
                           niveau = lg$niveau,
                           methode_passage = ifelse(arbre, "log", "passage"),
                           gradient = rep("avant", nrow(lg)),
                           n_tiges = lg$tiges, g_cm_an = g,
                           delta_eur_ha_an = ifelse(valide, delta, NA_real_) / lg$surface_ugf_ha,
                           part_composition_eur_ha_an = part_comp_ok / lg$surface_ugf_ha,
                           part_volume_eur_ha_an = ifelse(valide, part_vol, NA_real_) / lg$surface_ugf_ha,
                           delta_volume_m3_ha_an = dv / lg$surface_ugf_ha,
                           stringsAsFactors = FALSE)
  if (nrow(par_classe)) {
    ord <- order(par_classe$id_ugf, par_classe$essence, par_classe$classe_diametre_cm)
    par_classe <- par_classe[ord, , drop = FALSE]
    rownames(par_classe) <- NULL
  }

  somme <- function(x) if (!length(x) || anyNA(x)) NA_real_ else sum(x)
  essences_sans_prix <- sort(unique(lg$essence[tapply(is.na(pu), lg$essence, all)[lg$essence]]))
  classes_sans_prix <- lg[is.na(pu) & !lg$essence %in% essences_sans_prix, , drop = FALSE]
  classes_sans_prix <- if (nrow(classes_sans_prix)) {
    sprintf("%s %s", classes_sans_prix$essence, format(classes_sans_prix$classe_diametre_cm, trim = TRUE))
  } else character()
  sans_suivante <- !is.na(pu) & is.na(pu2)
  sans_tarif <- is.na(rapport)
  sans_g <- is.na(g)
  negatif <- !is.na(pu) & !is.na(pu2) & pu2 < pu
  raisons <- c(if (any(!mesurable & !is.na(pu))) "part_composition_non_mesurable",
               if (any(sans_tarif)) "tarif_absent",
               if (any(sans_suivante)) "prix_classe_suivante_absent",
               if (any(negatif)) "gradient_prix_negatif",
               if (any(sans_g)) "accroissement_absent")
  if (any(sans_g)) {
    rlang::warn(sprintf("Accroissement absent pour : %s.",
                        paste(unique(sprintf("%s %s", lg$essence[sans_g], format(cp[sans_g], trim = TRUE))),
                              collapse = ", ")),
                class = "nemeton_vr_prod_accroissement_absent")
  }
  if (length(classes_sans_prix)) {
    rlang::warn(sprintf("Classe(s) sans prix (delta partiel) : %s.", paste(classes_sans_prix, collapse = ", ")),
                class = "nemeton_vr_prod_classe_sans_prix")
  }

  d_tot <- somme(ifelse(valide, delta, NA_real_))
  production <- list(
    delta_eur_ha_an = d_tot / surf,
    part_composition_eur_ha_an = somme(part_comp_ok) / surf,
    part_volume_eur_ha_an = somme(ifelse(valide, part_vol, NA_real_)) / surf,
    part_composition_pct = NA_real_,
    delta_volume_m3_ha_an = somme(dv) / surf,
    delta_partiel_eur_ha_an = sum(delta[valide]) / surf,
    essences_sans_prix = essences_sans_prix,
    classes_sans_prix = classes_sans_prix,
    classes_sans_gradient = unique(sprintf("%s %s", lg$essence[sans_suivante],
                                           format(cp[sans_suivante], trim = TRUE))))
  production$part_composition_pct <- 100 * production$part_composition_eur_ha_an / production$delta_eur_ha_an
  list(production = production, par_classe = par_classe, raisons = raisons)
}
