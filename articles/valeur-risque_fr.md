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

## Lot 2 : la production de valeur

[`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md)
répond à une autre question : **combien le bois sur pied gagne-t-il en
valeur chaque année**, avant toute coupe ? C’est δ, en €/ha/an. Il a
deux modes, rendus dans `mode` et `libelle` :

- **accroissement net** (`mesure`) : deux inventaires ; δ est la
  croissance du compte d’actifs du lot 1 rapportée à la surface et à la
  durée, net de la mortalité naturelle et des pertes (lot 3) ;
- **accroissement de référence** (`reference`) : un inventaire et une
  table `accroissement_diametre` (colonnes `essence`,
  `classe_diametre_cm`, `accroissement_cm_an`, `convention_classe`,
  `grandeur`, `ecorce`, `source`), avec un `tarif_volume` (type
  Schaeffer et numéro par essence). Rien n’a de valeur par défaut. Avec
  deux inventaires **et** la table, le net est le résultat principal et
  la référence est rendue à côté, avec l’écart et ses trois causes
  (vigueur, recrutement, mortalité).

``` r

p <- production_valeur(inventaire_t1 = inv_t1, inventaire_t0 = inv_t0,
                       flux = "<dossier ou .zip>", tarif_volume = tarifs,
                       prix = prix, deflateur = deflateur)
p$statut; p$production$delta_eur_ha_an
p$taux_fonctionnement$valeur   # δ / capital moyen, avant prise en compte du risque
p$prelevement$taux_volume      # repère à 100 %
```

Ce qu’il faut savoir pour le lire :

- **Deux effets, jamais le mot « prix ».** `part_volume_eur_ha_an` (plus
  de bois) et `part_composition_eur_ha_an` (bois mieux payés, par le
  gradient du prix avec le diamètre à grille constante). Une grille sans
  classes de diamètre ne mesure pas la composition : la part est `NA`,
  pas 0 %. En mode mesuré la composition est `indicatif` (le recrutement
  n’est pas séparé).
- **Taux de fonctionnement** = δ / capital moyen (`denominateur`,
  `vc_eur_ha`), avec le taux r utilisé et sa source. **Taux de
  prélèvement** = prélèvement / croissance, en volume et en valeur ; en
  référence il est « brut, arbres sains », non comparable à l’IFN.
- **Effet des cours** : `reevaluation_pour_memoire_eur`, hors de
  l’identité, `NA` sans `prix_t0`.
- **`par_ugf` et `par_classe`** (mode mesuré) : δ, δ en volume, taux.
  `NA`, jamais zéro, quand un prélèvement n’a ni UGF ni classe. Les
  parts de volume et de composition ne sont pas découpées (la
  décomposition est définie par essence).
  `par_ugf$variation_capital_eur_ha_an` est **net** du retrait des
  ventes non exploitées ; celle du lot 1
  ([`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md))
  est brute.
- **Statuts** : `complet`, `indicatif` (avec ses raisons),
  `sans_second_inventaire`, `sans_accroissement`,
  `croissance_nulle_ou_negative`. Un résultat `NA` n’est jamais
  `complet`.
- δ ne remplace pas `p4_gain_valeur` (P4).

## Lot 3 : le risque

[`ifn_mortalite()`](https://pobsteta.github.io/nemeton/reference/ifn_mortalite.md)
et
[`ifn_accroissement_diametre()`](https://pobsteta.github.io/nemeton/reference/ifn_accroissement_diametre.md)
lisent l’export de l’IFN (mortalité par essence et SER, accroissement en
diamètre par classe). Leur sortie se passe **telle quelle** à
[`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)
(calage des ℓ, en fourchette, avec `niveau` : SER, GRECO ou national) et
à
[`temps_rotation_capital()`](https://pobsteta.github.io/nemeton/reference/temps_rotation_capital.md)
(temps de rotation en volume et en valeur, brut et net du risque). La
colonne `source` de la table d’accroissement dit la campagne, le filtre
d’arbres et l’imputation d’IR5 ; une source « arbres sains » donne la
raison `accroissement_sains_borne_haute` (borne haute).

``` r

m <- ifn_mortalite(arbres = arbres_ifn)
g <- ifn_accroissement_diametre(arbres = arbres_ifn)
r <- risque_valeur(ugf, mortalite = m)
t <- temps_rotation_capital(ugf, production = list(central = 6, bas = 5, haut = 7),
                            accroissement_diametre = g, mortalite = m,
                            mercuriale = mercuriale)
t$vol$net_risque; t$val$reference; t$indicatif_raisons
```

À répéter à chaque lecture :

- **Les aléas et les années sont supposés indépendants** (décision n° 5
  de Pascal, 2026-12-12 ; spec § 11). Les pertes s’additionnent, sans
  corrélation entre aléas ni d’une année à l’autre : le risque d’une
  année très mauvaise est sous-estimé, d’où la fourchette et le statut
  `indicatif`.
- **`NA` n’est jamais 0** : chaque temps non calculable porte sa raison
  (`production_absente`, `second_inventaire_absent`,
  `qualite_non_ventilee`, `prix_classe_non_applique`,
  `rotation_infinie`…).
- **Mode `p4`** : tous les aléas ; seuls les ℓ du temps net **en
  valeur** sont non calés, même avec `mortalite`
  (`mortalite_ignoree_mode_p4`) ; `m_fond`, `niveau` gardent le calage
  de la mortalité IFN fournie. **Mortalité de fond (D121)** :
  `m_fond × V` n’est retiré du temps en volume que si la croissance
  vient d’une référence (mode `reference`) ; avec une croissance mesurée
  ou en `p4`, elle est déjà nette, rien n’est retiré (raison
  `mortalite_fond_non_retiree_hors_reference`). Les autres modes
  retirent `aleas_rotation` (l’abroutissement est exclu par défaut).
- **Prix de classe par qualité** (D43) : moyenne pondérée par les
  volumes par qualité ; avec `production_args`, `delta_ref` et `Vc_t1`
  sont recalculés à ce prix ; sans lui, un UGF au format P4 garde son
  delta et sa raison.
- **Limite des pertes par UGF** (D99) : un sinistre sans UGF rend `NA`
  la croissance de chaque UGF de `par_ugf`.
- **Mortalité de fond en volume** (D120) : le gain en volume
  (`risque_valeur()$volume$gain_m3_ha_an`, repris par
  [`simulation_rotation()`](https://pobsteta.github.io/nemeton/reference/simulation_rotation.md))
  retire `m_fond × V` seulement en mode `reference`, comme la valeur ;
  en modes `p4` et `mesure_*` la croissance n’est pas diminuée (elle est
  déjà nette).
- `ell`, `m_fond` et `statut` : tant que les paramètres de
  `vr_risque_parametres.yml` sont provisoires, le statut reste
  `indicatif`.

## Lot 4 : les scénarios

Cinq fonctions, qui ne calculent rien de nouveau sur le bilan : elles le
**testent**.

- `coefficient_climatique(x, k_climat)` met à l’échelle la croissance en
  valeur (`delta_k = k_climat × delta`) : `k_climat = 1` (central),
  `0,96` (tendance observée) ou `0,8` (climat dégradé). Il ne touche ni
  les prix, ni λ, ni d.
- `test_de_crise(ugf, ...)` sépare la **perte physique** (le bois
  emporté, en valeur avec `d`) de l’**effet des cours** (la baisse π sur
  le bois sain restant, temporaire) ; les deux ne s’additionnent pas. Il
  rend aussi le temps de reconstitution.
- `simulation_rotation(risque)` tire les aléas de
  [`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)
  (au plus un sinistre par aléa et par an), année après année, et rend
  le **temps de rotation du capital** par histoire : médiane, quantiles,
  **seuil de prudence** (durée tenue neuf fois sur dix), part sans
  sinistre systémique, et l’**histogramme de la traîne** par tranches de
  5 ans, la dernière étant « 70 ans et plus » (censurés compris, somme =
  nombre de tirages). La sortie principale est **en valeur** (euros) et
  le **volume** est rendu à côté, toujours (m³/ha et durées en années,
  mêmes tirages) : avec `part_perdue_volume` mesurée, sinon avec
  `part_perdue` en borne haute (raison `part_perdue_volume_absente`).
  `volume_non_disponible` ne reste que si une entrée de volume manque
  vraiment (`volume_capital_absent`, `production_volume_absente`). Pour
  cela
  [`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)
  rend un bloc `volume` (ajout seul), lu depuis `volume_m3_ha` et
  `production_m3_ha_an` de l’UGF (ou `production`). `vr_groupe_pi(code)`
  donne le groupe de baisse des cours d’un code essence (`NA` : π
  provisoire).
- `tableau_regret(ugf)` compare des **options** (tout garder, récolter
  une classe de diamètre, tout récolter, un mélange) dans plusieurs
  scénarios : richesse à l’horizon, regret, regret maximal par option.
- `bilan_elargi(bilan, volumes, biodiversite, prix_carbone)` ajoute au
  bilan le **flux de carbone aérien** valorisé (trois références de prix
  : valeur de l’action pour le climat, Label bas-carbone, quota
  européen) et la biodiversité en deux groupes d’indicateurs.

``` r

r <- risque_valeur(ugf, mortalite = m)
s <- simulation_rotation(r, n_tirages = 10000, fourchette = TRUE)
s$valeurs$T_prudence; s$valeurs$histogramme; s$valeurs$valeur
tableau_regret(classes, parametres = list(r = 0.02, d = 0.25))$valeurs$regret
bilan_elargi(bilan, volumes = volumes, biodiversite = indicateurs_b)
```

À répéter à chaque lecture :

- **Aléas et années indépendants, y compris vis-à-vis du climat** : le
  coefficient `k_climat` ne change pas la fréquence des sinistres. Les
  sécheresses s’enchaînent et un été chaud favorise l’incendie ; la
  simulation sous-estime donc les mauvaises séries et sa traîne est une
  borne indicative.
- **Le regret est une information, jamais une recommandation.** Le
  minimax de Savage **dépend des options proposées** : ajouter une
  option peut changer le classement des autres. `option_regret_minimal`
  n’est pas « l’option conseillée ». Une entrée manquante d’une classe
  laisse toute la matrice à `NA` (raison
  `entree_manquante:<classe>:<entree>`).
- **La biodiversité n’est jamais monétisée ni additionnée** : deux
  groupes d’indicateurs (sensibles à la gestion / contexte), une ligne
  par indicateur.
- **Carbone aérien seul** : sol, litière et racines sont hors bilan
  (`reservoirs_exclus`). Un seul inventaire donne `NA`
  (`second_inventaire_absent`) ; la valeur du carbone est déflatée en
  euros de l’année du bilan (`valeur_avant_deflateur_eur`,
  `euros_annee_resultat`, `deflateur_manquant`).
- **Paramètres provisoires** : tant que `vr_scenarios_parametres.yml`
  l’est, le statut reste `indicatif`. Les décisions D108 (remplacée le
  2026-12-15 : volume toujours) à D111 sont au § 12 du lot 4.
- **Valeurs décidées le 2026-12-15** (D75 remplacée, D116, D118 ;
  sources en lien dans `vr_scenarios_parametres.yml` et au § 12) : le
  **prix du carbone par défaut est le Label bas carbone** (33 €/tCO₂, ce
  que le propriétaire peut espérer toucher) ; la valeur de l’action pour
  le climat (256 €₂₀₂₃) est rendue à côté, comme valeur pour la
  collectivité, l’EU ETS pour mémoire. Baisse des cours π : épicéa 0,22,
  hêtre 0,28, chêne 0,32 ; durée du creux 4 ans (sensibilité 2 à 6).

## Pour aller plus loin

Spec : `specs/076-valeur-et-risque/spec.md` (annexe C : amendements) ;
contrat d’échange : `specs/076-valeur-et-risque/contrat-flux.md` ;
sources du déflateur : `inst/extdata/deflateur_ipc_SOURCES.md`. Lot 2 :
`specs/076-valeur-et-risque/spec-lot2.md`. Lot 3 : `spec-lot3.md` ; lot
4 : `spec-lot4.md`.
