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
                       "foncier", "reboisement_investissement")
  )
  data.frame(poste = unlist(l, use.names = FALSE),
             ligne = rep(names(l), lengths(l)), stringsAsFactors = FALSE)
}

# Postes qui tiennent lieu de poste dedie absent du producteur (contrat par. 3) :
# autres_frais pour assurances/foncier, equipement pour desserte_equipements.
.vr_postes_de_repli <- c("autres_frais", "equipement")

# Ajoute la colonne `ligne` a un data.frame de flux (poste, sens). Poste inconnu :
# classe par son sens (recette -> "recette", depense -> "autres"), sans avertir
# (le lecteur l'a deja signale, nemeton_vr_contrat_poste_inconnu).
.vr_classer_postes <- function(flux, avertir = TRUE) {
  tab <- .vr_table_postes()
  ligne <- tab$ligne[match(flux$poste, tab$poste)]
  inconnu <- is.na(ligne)
  ligne[inconnu] <- ifelse(flux$sens[inconnu] == "recette", "recette", "autres")
  if (avertir && any(flux$poste %in% .vr_postes_de_repli)) {
    rlang::warn(
      sprintf("poste dedie absent, repli sur le poste existant : %s.",
              paste(unique(flux$poste[flux$poste %in% .vr_postes_de_repli]), collapse = ", ")),
      class = "nemeton_vr_poste_de_repli")
  }
  flux$ligne <- ligne
  flux
}

# Solde de gestion (spec 4.2) sur des flux deja filtres et deflates (montant_eur).
# Rend les champs du bilan qui ne dependent pas du capital.
.vr_solde_postes <- function(flux, avertir = TRUE) {
  flux <- .vr_classer_postes(flux, avertir)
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
