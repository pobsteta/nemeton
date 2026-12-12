# Grille de prix a trois niveaux de la spec 076 (par. 6), mission 170 :
# 1. saisie de l'utilisateur ; 2. ventes reelles de la foret (3 ans glissants,
# au moins 2 ventes, moyenne ponderee par le volume, euros de t1) ;
# 3. reference publique provisoire (France Bois Foret en prive, ONF en public).
# Fonctions internes : le bilan (bilan_valeur_risque) les appelle.
# Aucun prix, taux ou code n'est invente : une essence sans prix reste NA.

# Fenetre du prix reel (en annees civiles) et nombre minimal de ventes
# (reponses deleguees, ratifiees par Pascal) ; classes de 5 cm (C6).
.vr_prix_fenetre_ans <- 3L
.vr_prix_ventes_min <- 2L
.vr_prix_pas_classe_cm <- 5

# Statut de la foret : le parametre explicite l'emporte sur le descripteur
# (spec 076 par. 6, T39). Rend NA si aucun des deux.
.vr_statut_foret <- function(parametre = NULL, contrat = NULL) {
  s <- if (!is.null(parametre) && length(parametre) == 1L && !is.na(parametre)) {
    parametre
  } else if (!is.null(contrat$statut_foret) && length(contrat$statut_foret) == 1L) {
    contrat$statut_foret
  } else {
    NA_character_
  }
  if (!is.na(s) && !s %in% c("privee", "publique")) {
    rlang::abort("statut_foret doit valoir 'privee' ou 'publique'.",
                 class = "nemeton_vr_statut_invalide", call = NULL)
  }
  s
}

# Couples (essence, classe de 5 cm) presents a l'inventaire. La classe vient de
# `classe_diametre_cm` (echantillon, classe l = [l ; l + 5[) sinon de `diametre_cm` (plein, 5 * round(d / 5)).
# `etendre = TRUE` (lot 2, mission 236) ajoute la classe suivante c + 5 de chaque classe presente
# (colonne `suivante` = TRUE) : la formule de passage de classe lit Pu(c + 5) dans la grille, meme si
# l'inventaire n'a pas cette classe (L2-T28). Par defaut (lot 1) : classes de l'inventaire seules.
.vr_prix_classes_inventaire <- function(inv, etendre = FALSE) {
  n <- nrow(inv)
  cl <- if ("classe_diametre_cm" %in% names(inv)) as.numeric(inv$classe_diametre_cm) else rep(NA_real_, n)
  if ("diametre_cm" %in% names(inv)) {
    # arbre : classe de 5 cm centree (usage forestier, 22,5 a 27,5 cm = classe 25)
    d <- .vr_prix_pas_classe_cm * floor(as.numeric(inv$diametre_cm) / .vr_prix_pas_classe_cm + 0.5)
    cl <- ifelse(is.na(cl), d, cl)
  }
  u <- unique(data.frame(essence = as.character(inv$essence), classe_diametre_cm = cl,
                         stringsAsFactors = FALSE))
  u <- u[order(u$essence, u$classe_diametre_cm), , drop = FALSE]
  if (isTRUE(etendre)) {
    u$suivante <- FALSE
    s <- u[!is.na(u$classe_diametre_cm), , drop = FALSE]
    if (nrow(s)) {
      s$classe_diametre_cm <- s$classe_diametre_cm + .vr_prix_pas_classe_cm
      s$suivante <- TRUE
      s <- s[!paste(s$essence, s$classe_diametre_cm) %in% paste(u$essence, u$classe_diametre_cm), ,
             drop = FALSE]
      u <- rbind(u, s)
      u <- u[order(u$essence, u$classe_diametre_cm), , drop = FALSE]
    }
  }
  rownames(u) <- NULL
  u
}

# Intervalle de diametres entiers d'une categorie ONF ("25_et_moins", "30_45",
# "50_et_plus") ; NULL pour "total" ou une categorie non reconnue.
.vr_onf_intervalle <- function(categorie) {
  m <- regmatches(categorie, regexec("^([0-9]+)_et_(moins|plus)$", categorie))[[1]]
  if (length(m)) {
    x <- as.numeric(m[2])
    return(if (m[3] == "moins") c(0, x) else c(x, Inf))
  }
  m <- regmatches(categorie, regexec("^([0-9]+)_([0-9]+)$", categorie))[[1]]
  if (length(m)) return(c(as.numeric(m[2]), as.numeric(m[3])))
  NULL
}

# Categorie ONF qui contient la classe ONF `classe` (bornes incluses) ; NA si aucune
# (le prix `total` s'applique alors, avec avertissement). Les categories ONF sont des
# classes de 5 cm centrees : la classe 25 va de 22,5 a 27,5 cm.
.vr_onf_categorie <- function(categories, classe) {
  for (cat in categories) {
    iv <- .vr_onf_intervalle(cat)
    if (!is.null(iv) && classe >= iv[1] && classe <= iv[2]) return(cat)
  }
  NA_character_
}

# Reference publique : prix par code d'essence du projet (code_p4) et categorie.
.vr_prix_reference_table <- function(statut) {
  foret <- if (statut == "privee") "privee" else "publique"
  d <- p4_prix_reference(foret)
  cor <- .p4_lire_csv("p4_prix_essences.csv")
  m <- merge(d[, c("essence", "categorie", "prix_eur_m3", "annee_prix")],
             cor[, c("essence", "code_p4")], by = "essence")
  m$code_p4 <- as.character(m$code_p4)
  m
}

# Essence du producteur -> code du projet, par `correspondance_essences` si fournie.
# Libelle absent de la correspondance : NA, et avertissement si `avertir` (spec 076 par. 6).
.vr_prix_code_essence <- function(x, correspondance, avertir = FALSE) {
  x <- as.character(x)
  x[!is.na(x) & !nzchar(x)] <- NA_character_
  if (is.data.frame(correspondance) && nrow(correspondance)) {
    i <- match(x, correspondance$essence_producteur)
    inconnu <- !is.na(x) & is.na(i)
    x[!is.na(i)] <- as.character(correspondance$code_essence[i[!is.na(i)]])
    if (any(inconnu)) {
      if (avertir) {
        rlang::warn(sprintf("Essence du producteur sans correspondance : %s (prix non calcule).",
                            paste(unique(x[inconnu]), collapse = ", ")),
                    class = "nemeton_vr_essence_sans_correspondance")
      }
      x[inconnu] <- NA_character_
    }
  }
  x
}

# Prix reel (niveau 2). Rend un data.frame essence, classe_diametre_cm, prix_eur_m3, estime :
# une ligne par essence (classe NA) et, quand les lots d'une vente portent une seule classe
# `classe_diametre_cm`, une ligne par (essence, classe). Sans classe dans les lots : par essence.
.vr_prix_ventes <- function(flux, lots, t1, deflateur, correspondance = NULL) {
  vide <- data.frame(essence = character(), classe_diametre_cm = numeric(),
                     prix_eur_m3 = numeric(), estime = logical(), stringsAsFactors = FALSE)
  if (is.null(flux) || !nrow(flux)) return(vide)
  borne <- seq(t1, by = paste0("-", .vr_prix_fenetre_ans, " years"), length.out = 2)[2]
  v <- flux[flux$poste == "bois_sur_pied" & flux$sens == "recette" &
              !is.na(flux$quantite) & flux$quantite > 0 & !is.na(flux$unite) & flux$unite == "m3" &
              flux$date_evenement > borne & flux$date_evenement <= t1, , drop = FALSE]
  if (!nrow(v)) return(vide)
  v$etiquette <- !is.na(v$essence) & nzchar(as.character(v$essence))
  v$code <- .vr_prix_code_essence(v$essence, correspondance, avertir = TRUE)
  v$estime <- FALSE
  v$classe <- NA_real_
  if (!is.null(lots) && nrow(lots)) {
    # seuls les lots des ventes de la fenetre comptent : un libelle sans correspondance
    # donne NA et l'avertissement, comme pour les ventes
    lots <- lots[!is.na(lots$id_flux) & lots$id_flux %in% v$id_flux, , drop = FALSE]
    lots$code <- .vr_prix_code_essence(lots$essence, correspondance, avertir = TRUE)
    for (i in seq_len(nrow(v))) {
      l <- lots[!is.na(lots$id_flux) & lots$id_flux == v$id_flux[i], , drop = FALSE]
      if (!nrow(l)) next
      # essence deduite en appoint des lots (historique) ; vente a plusieurs essences : ignoree
      if (is.na(v$code[i]) && !v$etiquette[i]) {
        e <- unique(stats::na.omit(l$code))
        if (length(e) == 1L) {
          v$code[i] <- e
          v$estime[i] <- TRUE
        }
      }
      # classe : seulement si tous les lots de l'essence portent la meme classe connue
      if (!is.na(v$code[i])) {
        cl <- l$classe_diametre_cm[!is.na(l$code) & l$code == v$code[i]]
        if (length(cl) && !anyNA(cl) && length(unique(cl)) == 1L) v$classe[i] <- cl[1]
      }
    }
  }
  v <- v[!is.na(v$code), , drop = FALSE]
  if (!nrow(v)) return(vide)
  an1 <- as.integer(format(t1, "%Y"))
  v$defle <- .vr_deflater(v$montant_eur, as.integer(format(v$date_evenement, "%Y")), deflateur, an1)
  agreger <- function(g, classe) {
    if (nrow(g) < .vr_prix_ventes_min) return(NULL)
    data.frame(essence = g$code[1], classe_diametre_cm = classe,
               prix_eur_m3 = sum(g$defle) / sum(g$quantite),
               estime = any(g$estime), stringsAsFactors = FALSE)
  }
  out <- lapply(split(v, v$code), agreger, classe = NA_real_)
  vc <- v[!is.na(v$classe), , drop = FALSE]
  if (nrow(vc)) {
    cle <- paste(vc$code, vc$classe)
    out <- c(out, lapply(split(vc, cle), function(g) agreger(g, g$classe[1])))
  }
  out <- do.call(rbind, out)
  if (is.null(out)) vide else `rownames<-`(out, NULL)
}

# Grille de prix pour les (essence, classe) de l'inventaire.
# inventaire : tableau du spec par. 7 (colonnes essence, diametre_cm ou classe_diametre_cm).
# t1 : date de t1 ; deflateur : data.frame(annee, indice) ; flux, lots : issus de
# lire_paquet_flux() ; prix : saisie data.frame(essence, prix_eur_m3, annee_prix[, classe_diametre_cm]) ;
# statut_foret : "privee"/"publique"/NA (deja resolu par .vr_statut_foret()).
# etendre : lot 2, ajoute les classes c + 5 (colonne `suivante`, `essences_sans_prix` inchange en
# nature : essence sans prix a aucune classe). Rend list(prix = data.frame(essence, classe_diametre_cm,
# prix_eur_m3, source, annee_prix, provisoire, estime[, suivante]), essences_sans_prix).
.vr_grille_prix <- function(inventaire, t1, deflateur, flux = NULL, lots = NULL, prix = NULL,
                            statut_foret = NA_character_, correspondance_essences = NULL,
                            etendre = FALSE) {
  t1 <- as.Date(t1)
  an1 <- as.integer(format(t1, "%Y"))
  g <- .vr_prix_classes_inventaire(inventaire, etendre = etendre)
  n <- nrow(g)
  res <- data.frame(essence = g$essence, classe_diametre_cm = g$classe_diametre_cm,
                    prix_eur_m3 = rep(NA_real_, n), source = rep(NA_character_, n),
                    annee_prix = rep(NA_integer_, n), provisoire = rep(FALSE, n),
                    estime = rep(FALSE, n), stringsAsFactors = FALSE)
  if (isTRUE(etendre)) res$suivante <- g$suivante
  par_classe <- rep(FALSE, n)
  # les classes ajoutees (c + 5) ne comptent pas dans le nombre de classes de l'inventaire
  en_inventaire <- if (isTRUE(etendre)) !g$suivante else rep(TRUE, n)

  # niveau 1 : saisie
  if (!is.null(prix) && nrow(prix)) {
    s_ess <- as.character(prix$essence)
    s_ann <- if ("annee_prix" %in% names(prix)) as.integer(prix$annee_prix) else rep(an1, nrow(prix))
    s_ann[is.na(s_ann)] <- an1
    s_cl <- if ("classe_diametre_cm" %in% names(prix)) as.numeric(prix$classe_diametre_cm) else rep(NA_real_, nrow(prix))
    for (i in seq_len(n)) {
      k <- which(s_ess == res$essence[i] & !is.na(s_cl) & !is.na(res$classe_diametre_cm[i]) &
                   s_cl == res$classe_diametre_cm[i])
      if (!length(k)) k <- which(s_ess == res$essence[i] & is.na(s_cl))
      if (length(k)) {
        k <- k[1]
        res$prix_eur_m3[i] <- .vr_deflater(prix$prix_eur_m3[k], s_ann[k], deflateur, an1)
        res$source[i] <- "saisie"
        res$annee_prix[i] <- s_ann[k]
        par_classe[i] <- !is.na(s_cl[k])
      }
    }
  }

  # niveau 2 : ventes reelles de la foret
  libres <- is.na(res$source)
  if (any(libres)) {
    ventes <- .vr_prix_ventes(flux, lots, t1, deflateur, correspondance_essences)
    for (i in which(libres)) {
      # d'abord la classe exacte (ventes dont les lots donnent la classe), puis l'essence
      k <- which(ventes$essence == res$essence[i] & !is.na(ventes$classe_diametre_cm) &
                   !is.na(res$classe_diametre_cm[i]) & ventes$classe_diametre_cm == res$classe_diametre_cm[i])
      avec_classe <- length(k) > 0L
      if (!avec_classe) k <- which(ventes$essence == res$essence[i] & is.na(ventes$classe_diametre_cm))
      if (length(k)) {
        k <- k[1]
        res$prix_eur_m3[i] <- ventes$prix_eur_m3[k]
        res$source[i] <- "ventes_foret"
        res$annee_prix[i] <- an1
        res$estime[i] <- ventes$estime[k]
        par_classe[i] <- avec_classe
      }
    }
  }

  # niveau 3 : reference publique provisoire, seulement avec un statut connu
  libres <- which(is.na(res$source))
  if (length(libres) && (is.na(statut_foret) || !nzchar(statut_foret))) {
    rlang::warn(sprintf("Statut prive/public absent : pas de reference publique pour %s.",
                        paste(unique(res$essence[libres]), collapse = ", ")),
                class = "nemeton_vr_statut_absent")
  } else if (length(libres)) {
    ref <- .vr_prix_reference_table(statut_foret)
    for (i in libres) {
      r <- ref[ref$code_p4 == res$essence[i], , drop = FALSE]
      if (statut_foret == "privee") {
        row <- r[r$categorie == "moyenne", , drop = FALSE]
      } else {
        cat <- if (is.na(res$classe_diametre_cm[i])) NA_character_ else
          .vr_onf_categorie(setdiff(r$categorie, "total"), res$classe_diametre_cm[i])
        row <- r[r$categorie == if (is.na(cat)) "total" else cat, , drop = FALSE]
        par_classe[i] <- !is.na(cat)
      }
      if (nrow(row)) {
        row <- row[1, , drop = FALSE]
        res$prix_eur_m3[i] <- .vr_deflater(row$prix_eur_m3, row$annee_prix, deflateur, an1)
        res$source[i] <- if (statut_foret == "privee") "reference_ffb" else "reference_onf"
        res$annee_prix[i] <- as.integer(row$annee_prix)
        res$provisoire[i] <- TRUE
      }
    }
    sans <- unique(res$essence[is.na(res$prix_eur_m3) & en_inventaire])
    if (length(sans)) {
      rlang::warn(sprintf("Essence(s) sans prix a aucun niveau : %s.", paste(sans, collapse = ", ")),
                  class = "nemeton_vr_prix_absent")
    }
  }

  # Pas d'avertissement quand l'essence n'a qu'un prix : prix saisi sans classe pour une essence
  # presente dans une seule classe (rien n'est moyenne entre classes, c'est le choix de l'appelant).
  n_classes <- stats::ave(as.numeric(en_inventaire), res$essence, FUN = sum)
  un_seul_prix <- (res$source %in% "saisie") & n_classes == 1L
  moyen <- !is.na(res$prix_eur_m3) & !par_classe & !un_seul_prix & en_inventaire
  if (any(moyen)) {
    rlang::warn(sprintf("Prix moyen applique a toutes les classes de diametre : %s.",
                        paste(unique(res$essence[moyen]), collapse = ", ")),
                class = "nemeton_vr_prix_moyen_toutes_classes")
  }
  # lot 2 : un prix sans classe (uniforme) ne mesure pas l'effet de composition (L2-T10)
  if (isTRUE(etendre)) res$prix_par_classe <- par_classe & !is.na(res$prix_eur_m3)
  list(prix = res, essences_sans_prix = sort(unique(res$essence[is.na(res$prix_eur_m3) & en_inventaire])))
}
