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

# Indice du deflateur pour des annees ; erreur si une annee manque (jamais
# d'extrapolation, spec 076 par. 4.3).
.vr_prix_indice <- function(deflateur, annees) {
  if (!is.data.frame(deflateur) || !all(c("annee", "indice") %in% names(deflateur))) {
    rlang::abort("Le deflateur doit avoir les colonnes 'annee' et 'indice'.",
                 class = "nemeton_vr_deflateur_manquant", call = NULL)
  }
  v <- as.numeric(deflateur$indice)[match(as.integer(annees), as.integer(deflateur$annee))]
  if (anyNA(v)) {
    manq <- sort(unique(annees[is.na(v)]))
    rlang::abort(sprintf("Deflateur : annee(s) manquante(s) : %s.", paste(manq, collapse = ", ")),
                 class = "nemeton_vr_deflateur_manquant", call = NULL)
  }
  v
}

# Facteur pour exprimer en euros de l'annee `annee_t1` un montant de `annees`.
.vr_prix_facteur <- function(deflateur, annees, annee_t1) {
  annees <- as.integer(annees)
  if (all(annees == annee_t1)) return(rep(1, length(annees)))
  .vr_prix_indice(deflateur, annee_t1) / .vr_prix_indice(deflateur, annees)
}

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
# `classe_diametre_cm` (echantillon) sinon de `diametre_cm` (plein) : borne basse.
.vr_prix_classes_inventaire <- function(inv) {
  n <- nrow(inv)
  cl <- if ("classe_diametre_cm" %in% names(inv)) as.numeric(inv$classe_diametre_cm) else rep(NA_real_, n)
  if ("diametre_cm" %in% names(inv)) {
    d <- .vr_prix_pas_classe_cm * floor(as.numeric(inv$diametre_cm) / .vr_prix_pas_classe_cm)
    cl <- ifelse(is.na(cl), d, cl)
  }
  u <- unique(data.frame(essence = as.character(inv$essence), classe_diametre_cm = cl,
                         stringsAsFactors = FALSE))
  u[order(u$essence, u$classe_diametre_cm), , drop = FALSE]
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

# Categorie ONF dont l'intervalle contient toute la classe [c ; c + 4] (diametres
# entiers) ; NA si aucune (trou entre categories) : le prix `total` s'applique.
.vr_onf_categorie <- function(categories, classe) {
  for (cat in categories) {
    iv <- .vr_onf_intervalle(cat)
    if (!is.null(iv) && classe >= iv[1] && classe + .vr_prix_pas_classe_cm - 1 <= iv[2]) return(cat)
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
.vr_prix_code_essence <- function(x, correspondance) {
  x <- as.character(x)
  x[!is.na(x) & !nzchar(x)] <- NA_character_
  if (is.data.frame(correspondance) && nrow(correspondance)) {
    i <- match(x, correspondance$essence_producteur)
    x[!is.na(i)] <- as.character(correspondance$code_essence[i[!is.na(i)]])
  }
  x
}

# Prix reel par essence (niveau 2). Rend un data.frame essence, prix_eur_m3, estime.
.vr_prix_ventes <- function(flux, lots, t1, deflateur, correspondance = NULL) {
  vide <- data.frame(essence = character(), prix_eur_m3 = numeric(), estime = logical(),
                     stringsAsFactors = FALSE)
  if (is.null(flux) || !nrow(flux)) return(vide)
  borne <- seq(t1, by = paste0("-", .vr_prix_fenetre_ans, " years"), length.out = 2)[2]
  v <- flux[flux$poste == "bois_sur_pied" & flux$sens == "recette" &
              !is.na(flux$quantite) & flux$quantite > 0 & !is.na(flux$unite) & flux$unite == "m3" &
              flux$date_evenement > borne & flux$date_evenement <= t1, , drop = FALSE]
  if (!nrow(v)) return(vide)
  v$code <- .vr_prix_code_essence(v$essence, correspondance)
  v$estime <- FALSE
  # essence deduite en appoint des lots rattaches a la vente (historique) ; une vente
  # dont les lots portent plusieurs essences reste sans essence (aucun prix invente)
  if (!is.null(lots) && nrow(lots)) {
    lots$code <- .vr_prix_code_essence(lots$essence, correspondance)
    for (i in which(is.na(v$code))) {
      e <- unique(stats::na.omit(lots$code[!is.na(lots$id_flux) & lots$id_flux == v$id_flux[i]]))
      if (length(e) == 1L) {
        v$code[i] <- e
        v$estime[i] <- TRUE
      }
    }
  }
  v <- v[!is.na(v$code), , drop = FALSE]
  if (!nrow(v)) return(vide)
  an1 <- as.integer(format(t1, "%Y"))
  v$defle <- v$montant_eur * .vr_prix_facteur(deflateur, as.integer(format(v$date_evenement, "%Y")), an1)
  out <- lapply(split(v, v$code), function(g) {
    if (nrow(g) < .vr_prix_ventes_min) return(NULL)
    data.frame(essence = g$code[1], prix_eur_m3 = sum(g$defle) / sum(g$quantite),
               estime = any(g$estime), stringsAsFactors = FALSE)
  })
  out <- do.call(rbind, out)
  if (is.null(out)) vide else `rownames<-`(out, NULL)
}

# Grille de prix pour les (essence, classe) de l'inventaire.
# inventaire : tableau du spec par. 7 (colonnes essence, diametre_cm ou classe_diametre_cm).
# t1 : date de t1 ; deflateur : data.frame(annee, indice) ; flux, lots : issus de
# lire_paquet_flux() ; prix : saisie data.frame(essence, prix_eur_m3, annee_prix[, classe_diametre_cm]) ;
# statut_foret : "privee"/"publique"/NA (deja resolu par .vr_statut_foret()).
# Rend list(prix = data.frame(essence, classe_diametre_cm, prix_eur_m3, source,
# annee_prix, provisoire, estime), essences_sans_prix).
.vr_grille_prix <- function(inventaire, t1, deflateur, flux = NULL, lots = NULL, prix = NULL,
                            statut_foret = NA_character_, correspondance_essences = NULL) {
  t1 <- as.Date(t1)
  an1 <- as.integer(format(t1, "%Y"))
  g <- .vr_prix_classes_inventaire(inventaire)
  n <- nrow(g)
  res <- data.frame(essence = g$essence, classe_diametre_cm = g$classe_diametre_cm,
                    prix_eur_m3 = rep(NA_real_, n), source = rep(NA_character_, n),
                    annee_prix = rep(NA_integer_, n), provisoire = rep(FALSE, n),
                    estime = rep(FALSE, n), stringsAsFactors = FALSE)
  par_classe <- rep(FALSE, n)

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
        res$prix_eur_m3[i] <- prix$prix_eur_m3[k] * .vr_prix_facteur(deflateur, s_ann[k], an1)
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
      k <- match(res$essence[i], ventes$essence)
      if (!is.na(k)) {
        res$prix_eur_m3[i] <- ventes$prix_eur_m3[k]
        res$source[i] <- "ventes_foret"
        res$annee_prix[i] <- an1
        res$estime[i] <- ventes$estime[k]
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
        res$prix_eur_m3[i] <- row$prix_eur_m3 * .vr_prix_facteur(deflateur, row$annee_prix, an1)
        res$source[i] <- if (statut_foret == "privee") "reference_ffb" else "reference_onf"
        res$annee_prix[i] <- as.integer(row$annee_prix)
        res$provisoire[i] <- TRUE
      }
    }
    sans <- unique(res$essence[is.na(res$prix_eur_m3)])
    if (length(sans)) {
      rlang::warn(sprintf("Essence(s) sans prix a aucun niveau : %s.", paste(sans, collapse = ", ")),
                  class = "nemeton_vr_prix_absent")
    }
  }

  moyen <- !is.na(res$prix_eur_m3) & !par_classe
  if (any(moyen)) {
    rlang::warn(sprintf("Prix moyen applique a toutes les classes de diametre : %s.",
                        paste(unique(res$essence[moyen]), collapse = ", ")),
                class = "nemeton_vr_prix_moyen_toutes_classes")
  }
  list(prix = res, essences_sans_prix = sort(unique(res$essence[is.na(res$prix_eur_m3)])))
}
