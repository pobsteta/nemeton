# Classement des postes du flux et solde de gestion (spec 076 par. 4.1-4.2, mission 172).
# Fonctions internes : bilan_valeur_risque() (autre mission) les appellera.
# nemeton ne depend jamais de sommieR : le classement est ici.

# Table poste -> ligne du bilan. Lignes de gestion : travaux, gestion, impots,
# assurances, autres ; "recette" ; "subventions" ; "investissement".
.vr_table_postes <- function() {
  l <- list(
    recette = c("bois_sur_pied", "bois_faconnes", "chasse_peche", "concessions",
                "autres_produits", "bois_delivres"),
    subventions = "subventions",
    travaux = c("entretien_peuplements", "entretien_infrastructure", "entretien_tourisme",
                "entretien_chasse_peche", "exploitation_regie"),
    gestion = c("honoraires", "frais_garderie"),
    impots = "impots_fonciers",
    assurances = "assurances",
    autres = "autres_frais",
    investissement = c("equipement", "tourisme_neuf", "reboisement", "desserte_equipements",
                       "foncier")
  )
  data.frame(poste = unlist(l, use.names = FALSE),
             ligne = rep(names(l), lengths(l)), stringsAsFactors = FALSE)
}

# Postes qui tiennent lieu de poste dedie absent du producteur (contrat par. 3) :
# poste de repli -> postes dedies qu'il remplace (autres_frais pour assurances/foncier,
# equipement pour desserte_equipements).
.vr_postes_de_repli <- list(autres_frais = c("assurances", "foncier"),
                            equipement = "desserte_equipements")

# Replis reels : un poste de repli present dans le flux ET dont au moins un poste dedie
# n'est pas declare par le producteur (enumeration `poste` du descripteur). Rend un
# data.frame (poste, dedies_absents). `postes_declares` NULL (descripteur sans
# enumeration) : on ne sait pas, on garde la prudence d'avertir (tous les dedies absents).
.vr_replis_reels <- function(flux, postes_declares = NULL) {
  utilises <- intersect(names(.vr_postes_de_repli), unique(flux$poste))
  absents <- lapply(.vr_postes_de_repli[utilises], function(d) setdiff(d, postes_declares))
  absents <- absents[lengths(absents) > 0L]
  data.frame(poste = names(absents),
             dedies_absents = vapply(absents, paste, character(1), collapse = ", "),
             stringsAsFactors = FALSE, row.names = NULL)
}

# Ajoute la colonne `ligne` a un data.frame de flux (poste, sens). Poste inconnu :
# classe par son sens (recette -> "recette", depense -> "autres"), sans avertir
# (le lecteur l'a deja signale, nemeton_vr_contrat_poste_inconnu). L'avertissement
# de repli ne sort que pour un repli reel (voir .vr_replis_reels) et dit quel poste
# est rabattu sur quel poste dedie.
.vr_classer_postes <- function(flux, avertir = TRUE, postes_declares = NULL) {
  tab <- .vr_table_postes()
  ligne <- tab$ligne[match(flux$poste, tab$poste)]
  inconnu <- is.na(ligne)
  ligne[inconnu] <- ifelse(flux$sens[inconnu] == "recette", "recette", "autres")
  if (avertir) {
    rep <- .vr_replis_reels(flux, postes_declares)
    if (nrow(rep)) {
      rlang::warn(
        sprintf("poste dedie absent, repli sur le poste existant : %s.",
                paste(sprintf("%s tient lieu de %s", rep$poste, rep$dedies_absents), collapse = " ; ")),
        class = "nemeton_vr_poste_de_repli")
    }
  }
  flux$ligne <- ligne
  flux
}

# Solde de gestion (spec 4.2) sur des flux deja filtres et deflates (montant_eur).
# Rend les champs du bilan qui ne dependent pas du capital.
.vr_solde_postes <- function(flux, avertir = TRUE, postes_declares = NULL) {
  flux <- .vr_classer_postes(flux, avertir, postes_declares)
  somme <- function(l) sum(flux$montant_eur[flux$ligne == l])
  par_ligne <- list(travaux = somme("travaux"), gestion = somme("gestion"),
                    impots = somme("impots"), assurances = somme("assurances"),
                    autres = somme("autres"))
  recettes <- somme("recette")
  depenses <- sum(unlist(par_ligne))
  subv <- somme("subventions")
  list(recettes_gestion_eur = recettes,
       depenses_gestion_eur = depenses,
       subventions_eur = subv,
       solde_gestion_sans_aide_eur = recettes - depenses,
       solde_gestion_avec_aide_eur = recettes - depenses + subv,
       investissements_durables_eur = somme("investissement"),
       depenses_par_ligne = par_ligne)
}
