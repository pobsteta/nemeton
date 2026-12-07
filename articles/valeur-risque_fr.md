# Bilan Valeur & risque (spec 076, lot 1)

## En une minute

[`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md)
dit ce qu’une forêt a rapporté et coûté sur une période (recettes moins
dépenses de gestion, tirées du sommier) **plus** ce que son capital sur
pied a gagné ou perdu entre deux inventaires, en **euros constants** de
l’année du second inventaire (`t1`). Un propriétaire qui a vendu pour 20
000 € de bois et vu son capital baisser de 25 000 € a décapitalisé : la
trésorerie seule ne le montre pas.

    bilan_sans_aide = recettes_gestion - depenses_gestion + variation_capital
    bilan_avec_aide = bilan_sans_aide + subventions

Investissements durables (dont tout reboisement) et avantage aux
habitants (affouage) sont rendus **à part**, hors du bilan. `nemeton` ne
lit ni `sommieR` ni la base de l’application : le sommier arrive par un
**paquet de flux** (contrat 1.0), l’inventaire par un tableau fourni par
l’appelant.

## Les pièces

| Pièce | Fonction | Rôle |
|----|----|----|
| Paquet de flux | [`lire_paquet_flux()`](https://pobsteta.github.io/nemeton/reference/lire_paquet_flux.md) | lit et valide `datapackage.json`, `flux.csv`, `prelevements.csv`, `correspondance_ugf.csv` ; erreurs `nemeton_vr_contrat_*` |
| Inventaire | [`inventaire_depuis_projet()`](https://pobsteta.github.io/nemeton/reference/inventaire_depuis_projet.md), [`valider_inventaire_vr()`](https://pobsteta.github.io/nemeton/reference/valider_inventaire_vr.md), [`tarif_schaeffer_ifn()`](https://pobsteta.github.io/nemeton/reference/tarif_schaeffer_ifn.md) | tableau `t0`/`t1` (plein ou échantillon) tiré des placettes du projet |
| Déflateur | [`lire_deflateur_ipc()`](https://pobsteta.github.io/nemeton/reference/lire_deflateur_ipc.md) | IPC annuel de l’Insee (idBank 001764363, base 2015 = 100, 1990-2025), série de l’appelant possible |
| Bilan | [`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md) | assemble le tout ; statuts, fourchette, taux |

## Exemple

Exemple rejouable (celui de l’aide de
[`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md)
: deux inventaires en plein, sans sommier, donc vue Capital et variation
du capital seulement) :

``` r

library(nemeton)
inv <- function(date, n) {
  data.frame(id_ugf = "U1", surface_ugf_ha = 10, date_inventaire = date,
             mode_inventaire = "plein", essence = "CHSE", diametre_cm = 40,
             volume_m3 = 1, nb_tiges = 1L)[rep(1, n), ]
}
prix <- data.frame(essence = "CHSE", prix_eur_m3 = 80, annee_prix = 2025L)
defl <- data.frame(annee = 2015:2026, indice = 100, serie_id = "demo", source = "demo")
r <- bilan_valeur_risque(inv("2025-01-01", 500), inv("2020-01-01", 400),
                         prix = prix, deflateur = defl)
#> Warning: Prix moyen applique a toutes les classes de diametre : CHSE.
r$statut
#> [1] "sans_flux"
r$capital$vc_t1_eur
#> [1] 40000
```

Avec un sommier, on passe le chemin du paquet de flux
(`flux = "<dossier ou .zip>"`) et, au besoin, `taux_proprietaire = 0.03`
: le bilan de gestion apparaît alors.

## Ce qu’il faut savoir pour lire un résultat

- **Statut.** `complet`, `indicatif`, `sans_second_inventaire`,
  `sans_flux`, `sans_flux_en_periode`. Un bilan `NA` n’est **jamais**
  `complet`. Un échantillon dont la fourchette ne peut pas être calculée
  (une strate à une seule placette) non plus. Les raisons sont dans
  `indicatif_raisons`.
- **Période** `t0 < date <= t1`. Seules les UGF présentes aux deux
  inventaires comptent (`nemeton_vr_surface_changee`).
- **Capital en échantillon** :
  `Vc = S × moyenne pondérée du volume à l'hectare des placettes`. Sans
  `poids`, poids égaux et résultat indicatif ; sans
  `surface_placette_m2` ou sans `id_placette`, plan inconnu et
  `Vc = NA`.
- **Fourchette** à 95 % (variance entre placettes, Student ; strate
  complète : variance stratifiée, Cochran 1977). Absente seulement si
  **les deux** inventaires sont en plein.
- **Prix** à trois niveaux : saisie libre, ventes réelles des trois
  dernières années (au moins deux), référence publique provisoire. Un
  prix absent donne `NA`, jamais zéro.
- **Prélèvements** datés par `date_exploitation` ; une vente sur pied
  non exploitée à `t1` est retirée du capital ; une vente sans lot est
  supposée exploitée avant `t1` ; si elle tombe dans les **deux ans
  avant `t1`**, le bilan est **indicatif**.
- **Affouage** : la taxe encaissée est la recette, datée par la **date
  de délivrance** ; la valeur du bois délivré est lue dans la grille de
  prix (essence sans classe : prix unique, sinon moyenne des classes
  **pondérée par le volume de l’inventaire**) ; `avantage_habitants_eur`
  = valeur - taxe, hors bilan.
- **Reboisement** : un seul poste, `reboisement`, toujours compté en
  investissement durable (amendement du 2026-12-07 ; trois postes dédiés
  à créer dans `sommieR` : `assurances`, `desserte_equipements`,
  `foncier`).
- **Limite du déflateur** : la série Insee s’arrête en décembre 2025 ;
  pour `t1` en 2026 ou après, l’erreur `nemeton_vr_deflateur_manquant`
  persiste jusqu’à la moyenne 2026 (janvier 2027). Rien n’est extrapolé.

## Pour aller plus loin

Spec : `specs/076-valeur-et-risque/spec.md` (annexe C : amendements) ;
contrat d’échange : `specs/076-valeur-et-risque/contrat-flux.md` ;
sources du déflateur : `inst/extdata/deflateur_ipc_SOURCES.md`. Lots 2 à
4 (production de valeur, risque, scénarios) : pas encore livrés.
