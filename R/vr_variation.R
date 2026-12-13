# Variation du capital en comptes d'actifs SEEA (spec 076 par. 4.4 et 4.7, mission 174,
# T13, T21, T33, T35). Fonction interne : bilan_valeur_risque() (mission 175) l'appellera.
# Compte, en euros de t1 :
#   ouverture + croissance - prelevements - pertes = cloture   (reevaluation : pour memoire, hors identite)
# Aucun prix n'est invente : un volume sans prix rend NA, jamais zero.
# Fenetre des ventes sans lot : fenetre glissante de deux ans avant t1 (valeur provisoire
# de Pascal, spec 4.7), ouverte a gauche, fermee a droite.

.vr_variation_fenetre_ventes_ans <- 2L

# Valeur des lots (une ligne par lot) au prix d'une grille : essence + classe du lot, regle de
# .vr_affouage_prix() (classe exacte, prix unique, moyenne ponderee des classes). Rend
# list(valeur = vecteur (NA si pas de prix), moyen = essences au prix moyen toutes classes).
.vr_variation_valeur_lots <- function(lots, prix, inventaire) {
  n <- nrow(lots)
  valeur <- rep(NA_real_, n)
  moyen <- character()
  for (i in seq_len(n)) {
    p <- .vr_affouage_prix(prix, lots$code[i], lots$classe_diametre_cm[i], inventaire)
    if (!is.na(p$prix)) valeur[i] <- lots$volume_m3[i] * p$prix
    if (isTRUE(p$moyen)) moyen <- c(moyen, lots$code[i])
  }
  list(valeur = valeur, moyen = unique(moyen))
}

# Part de chaque lot non exploite effectivement retiree du capital a t1 : le retrait d'une
# essence est plafonne au volume de l'essence present a t1 (spec 4.7). Rend un vecteur de
# facteurs dans [0 ; 1] (1 = le lot est retire en entier) ; NA si l'essence du lot est inconnue.
.vr_variation_facteurs <- function(non_exploites, cap1) {
  f <- rep(NA_real_, nrow(non_exploites))
  if (!nrow(non_exploites)) return(f)
  pc <- cap1$par_classe
  for (e in unique(stats::na.omit(non_exploites$code))) {
    k <- which(non_exploites$code == e)
    demande <- sum(non_exploites$volume_m3[k])
    present <- sum(pc$volume_m3[pc$essence == e], na.rm = TRUE)
    f[k] <- if (demande > 0) min(1, present / demande) else 1
  }
  f
}

# Calcule la variation du capital et les termes du compte d'actifs.
# inventaire_t0, inventaire_t1 : tableaux du par. 7, deja restreints aux UGF communes ;
# grille : `.vr_grille_prix()` de t1 (ou son `prix`), en euros de t1, pour t0 et t1 ;
# grille_t0 : grille datee de t0 (euros de t1) ou NULL (reevaluation NA, « non mesuree ») ; elle ne
#   change ni la croissance ni la cloture, seulement la reevaluation pour memoire ;
# flux : flux deja deflates en euros de t1 (id_flux, poste, sens, date_evenement,
#   montant_eur, quantite, unite) ou NULL ; filtres ici a t0 < date <= t1 (idempotent) ;
# lots : `prelevements` de lire_paquet_flux() ou NULL ; correspondance_essences : table du
#   producteur ou NULL ; affouage : resultat de .vr_affouage() (sa valeur sur pied entre dans
#   les prelevements) ou NULL ; capital_t0, capital_t1 : resultats de .vr_capital() deja
#   calcules (sinon calcules ici, a la grille de t1).
# Rend list(ouverture, croissance, prelevements, pertes (NA), reevaluation, cloture,
# variation_capital, cloture_brute, retrait_non_exploite, lots_non_exploites,
# lots_sans_prix, affouage_non_valorise, ventes_sans_lot_recentes,
# indicatif_ventes_sans_lot, comptes (liste des six termes, pour comptes_actifs)).
.vr_variation_capital <- function(inventaire_t0, inventaire_t1, grille, grille_t0 = NULL,
                                  flux = NULL, lots = NULL, t0, t1, correspondance_essences = NULL,
                                  affouage = NULL, capital_t0 = NULL, capital_t1 = NULL) {
  t0 <- as.Date(t0)
  t1 <- as.Date(t1)
  prix <- if (is.data.frame(grille)) grille else grille$prix
  cap0 <- if (is.null(capital_t0)) .vr_capital(inventaire_t0, prix, "t0") else capital_t0
  cap1 <- if (is.null(capital_t1)) .vr_capital(inventaire_t1, prix, "t1") else capital_t1

  # flux de la periode
  if (!is.null(flux) && nrow(flux)) {
    d <- as.Date(flux$date_evenement)
    flux <- flux[!is.na(d) & d > t0 & d <= t1, , drop = FALSE]
    flux$date_evenement <- as.Date(flux$date_evenement)
  } else {
    flux <- NULL
  }

  # lots : un lot rattache a une vente hors periode est ecarte ; un lot rattache a une ecriture
  # d'affouage est compte par .vr_affouage() (pas deux fois) ; un lot sans vente compte s'il a
  # ete exploite dans la periode.
  tous_lots <- lots
  vide <- data.frame(id_prelevement = character(), id_flux = character(), code = character(),
                     classe_diametre_cm = numeric(), volume_m3 = numeric(),
                     date_exploitation = as.Date(character()), ug_uuid = character(), stringsAsFactors = FALSE)
  l <- vide
  if (!is.null(lots) && nrow(lots)) {
    l <- data.frame(id_prelevement = as.character(lots$id_prelevement),
                    id_flux = as.character(lots$id_flux),
                    code = .vr_prix_code_essence(lots$essence, correspondance_essences, avertir = TRUE),
                    classe_diametre_cm = as.numeric(lots$classe_diametre_cm),
                    volume_m3 = as.numeric(lots$volume_m3),
                    date_exploitation = as.Date(lots$date_exploitation),
                    ug_uuid = if ("ug_uuid" %in% names(lots)) as.character(lots$ug_uuid) else NA_character_,
                    stringsAsFactors = FALSE)
    liee <- !is.na(l$id_flux)
    poste <- if (!is.null(flux)) flux$poste[match(l$id_flux, flux$id_flux)] else rep(NA_character_, nrow(l))
    en_periode <- liee & !is.na(poste)
    affouage_lot <- en_periode & poste == "bois_delivres"
    exploite <- !is.na(l$date_exploitation) & l$date_exploitation <= t1
    # un prelevement est une sortie physique, datee par date_exploitation : un lot exploite dans
    # ]t0, t1] compte meme si sa vente est anterieure a t0 (le bois etait sur pied a t0) ; exploite
    # avant t0, il a quitte le capital avant la periode. Un lot non exploite ne compte que s'il est
    # rattache a une vente de la periode (retrait du capital, par. 4.7).
    exploite_periode <- exploite & l$date_exploitation > t0
    garde <- !affouage_lot & (exploite_periode | (!exploite & en_periode))
    l <- l[garde, , drop = FALSE]
    l$exploite <- !is.na(l$date_exploitation) & l$date_exploitation <= t1
    # un lot non exploite sans vente en periode reste sur pied : il n'est pas un prelevement
    l <- l[l$exploite | !is.na(l$id_flux), , drop = FALSE]
  } else {
    l$exploite <- logical()
  }

  exploites <- l[l$exploite, , drop = FALSE]
  non_exploites <- l[!l$exploite, , drop = FALSE]

  val <- .vr_variation_valeur_lots(exploites, prix, inventaire_t1)
  val_ne <- .vr_variation_valeur_lots(non_exploites, prix, inventaire_t1)
  fac <- .vr_variation_facteurs(non_exploites, cap1)
  if (length(fac) && any(!is.na(fac) & fac < 1)) {
    rlang::warn(sprintf(paste("Vente sur pied non exploitee : volume superieur a celui present a t1 pour %s,",
                              "retrait plafonne au volume present."),
                        paste(unique(non_exploites$code[!is.na(fac) & fac < 1]), collapse = ", ")),
                class = "nemeton_vr_vente_non_exploitee_excedent")
  }
  retrait_lot <- val_ne$valeur * fac
  retrait <- if (anyNA(retrait_lot)) NA_real_ else sum(retrait_lot)

  moyen <- unique(c(val$moyen, val_ne$moyen))
  if (length(moyen)) {
    rlang::warn(sprintf("Lots de prelevements : prix moyen des classes applique pour %s.",
                        paste(moyen, collapse = ", ")),
                class = "nemeton_vr_prix_moyen_toutes_classes")
  }
  sans_prix <- unique(c(exploites$code[is.na(val$valeur)], non_exploites$code[is.na(val_ne$valeur)]))
  if (anyNA(c(val$valeur, val_ne$valeur))) {
    rlang::warn(sprintf("Prelevements : pas de prix pour %s, prelevements non valorises (NA, jamais zero).",
                        paste(ifelse(is.na(sans_prix), "(essence inconnue)", sans_prix), collapse = ", ")),
                class = "nemeton_vr_prelevement_prix_absent")
  }

  # affouage : volume delivre sorti du capital (spec 4.5) ; volume ou prix inconnu = non valorise
  aff <- 0
  aff_non_valorise <- FALSE
  if (!is.null(affouage)) {
    if (is.na(affouage$valeur_sur_pied_eur)) {
      aff_non_valorise <- TRUE
      rlang::warn(paste("Affouage : volume delivre ou prix absent, prelevements non valorises",
                        "(NA, jamais zero)."), class = "nemeton_vr_prelevement_prix_absent")
    } else {
      aff <- affouage$valeur_sur_pied_eur
    }
  }

  prelevements <- if (anyNA(c(val$valeur, retrait)) || aff_non_valorise) NA_real_ else sum(val$valeur) + retrait + aff
  ouverture <- cap0$vc_eur
  cloture_brute <- cap1$vc_eur
  cloture <- cloture_brute - retrait   # NA si essence sans prix ou lot sans prix

  # reevaluation POUR MEMOIRE (hors identite) : meme cloture, grille de t1 contre grille de t0 (spec 4.4)
  reevaluation <- NA_real_
  if (!is.null(grille_t0)) {
    p0 <- if (is.data.frame(grille_t0)) grille_t0 else grille_t0$prix
    c1_g0 <- suppressWarnings(.vr_capital(inventaire_t1, p0, "t1"))
    v0 <- .vr_variation_valeur_lots(non_exploites, p0, inventaire_t1)$valeur * fac
    cloture_g0 <- c1_g0$vc_eur - if (anyNA(v0)) NA_real_ else sum(v0)
    reevaluation <- cloture - cloture_g0
  }

  # croissance residuelle : contient les pertes (non observees au lot 1)
  # Ouverture et cloture sont a la meme grille (t1) : la reevaluation n'entre pas dans l'identite
  # (SEEA : elle n'y figure que si l'ouverture est aux prix d'ouverture). Elle reste « pour memoire ».
  croissance <- cloture - ouverture + prelevements
  pertes <- NA_real_

  # volumes (m3) du meme compte (lot 2, mission 236) : prelevements = lots exploites + retrait des
  # ventes non exploitees (plafonne au volume present) + volume d'affouage ; croissance = V_t1 (apres
  # retrait) - V_t0 + prelevements. NA des qu'un volume est inconnu, jamais zero.
  retrait_m3 <- if (nrow(non_exploites)) non_exploites$volume_m3 * fac else numeric()
  aff_m3 <- if (is.null(affouage)) 0 else as.numeric(affouage$volume_delivre_m3)
  prelevements_m3 <- sum(exploites$volume_m3) + sum(retrait_m3) + aff_m3
  v_somme <- function(cap) if (anyNA(cap$par_ugf$volume_m3)) NA_real_ else sum(cap$par_ugf$volume_m3)
  croissance_m3 <- (v_somme(cap1) - sum(retrait_m3)) - v_somme(cap0) + prelevements_m3

  # ventes sans lot : supposees exploitees avant t1 (aucun retrait) ; recentes = indicatif
  sans_lot <- data.frame(id_flux = character(), date_evenement = as.Date(character()),
                         montant_eur = numeric(), quantite = numeric(), stringsAsFactors = FALSE)
  if (!is.null(flux)) {
    ids_lots <- if (!is.null(tous_lots) && nrow(tous_lots)) as.character(tous_lots$id_flux) else character()
    v <- flux[flux$poste == "bois_sur_pied" & flux$sens == "recette" & !flux$id_flux %in% ids_lots, ,
              drop = FALSE]
    borne <- seq(t1, by = paste0("-", .vr_variation_fenetre_ventes_ans, " years"), length.out = 2)[2]
    v <- v[v$date_evenement > borne & v$date_evenement <= t1, , drop = FALSE]
    if (nrow(v)) {
      sans_lot <- data.frame(id_flux = as.character(v$id_flux), date_evenement = v$date_evenement,
                             montant_eur = v$montant_eur,
                             quantite = if ("quantite" %in% names(v)) as.numeric(v$quantite) else NA_real_,
                             stringsAsFactors = FALSE)
    }
  }

  list(ouverture = ouverture, croissance = croissance, prelevements = prelevements, pertes = pertes,
       reevaluation = reevaluation, cloture = cloture,
       variation_capital = cloture - ouverture,
       # lots exploites par essence (lot 2, mission 241) : alimente la decomposition LMDI par essence
       # (avec l'UGF et la classe du lot : le lot 2 en tire le decoupage par UGF et par classe)
       exploites_par_essence = data.frame(code = exploites$code, volume_m3 = exploites$volume_m3,
                                          valeur_eur = val$valeur, ug_uuid = exploites$ug_uuid,
                                          classe_diametre_cm = exploites$classe_diametre_cm,
                                          stringsAsFactors = FALSE),
       cloture_brute = cloture_brute, retrait_non_exploite = retrait,
       lots_non_exploites = cbind(non_exploites[, c("id_prelevement", "id_flux", "code", "volume_m3", "ug_uuid")],
                                  retrait_eur = retrait_lot, retrait_m3 = retrait_m3, stringsAsFactors = FALSE),
       lots_sans_prix = sans_prix, affouage_non_valorise = aff_non_valorise,
       ventes_sans_lot_recentes = sans_lot, indicatif_ventes_sans_lot = nrow(sans_lot) > 0L,
       comptes = list(ouverture = ouverture, croissance = croissance, prelevements = prelevements,
                      pertes = pertes, reevaluation = reevaluation, cloture = cloture,
                      prelevements_m3 = prelevements_m3, croissance_m3 = croissance_m3))
}
