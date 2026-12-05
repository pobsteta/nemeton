# Spec 076 — Onglet « Valeur & risque », lot 1 : sommier et capital

* **Statut** : brouillon, révision 2 (mission 161, 2026-12-05) après critique du contradicteur et cinq décisions de Pascal du même jour (Q1 à Q5 de la critique, § 12). À valider par Pascal (porte n° 1). Aucun code.
* **Source** : brief `nemetonplateforme/pilotage/briefs/brief-nemetonplateforme-onglet-economique.md`, section 0 (existant P4) et section **11 bis** (neuf décisions du 2026-12-05, citées « décision N »).
* **Compagnon** : `contrat-flux.md` (contrat d'échange des flux `sommieR` → `nemeton`).
* **Portée** : lot 1 seulement. Lots 2 à 4 : § 11.

## 1. Besoin

Donner à la plateforme un **bilan de gestion complet** : ce que la forêt a rapporté et coûté (recettes − dépenses de gestion) **plus** ce que son capital sur pied a gagné ou perdu entre deux inventaires, en euros constants. Aujourd'hui les deux moitiés existent séparément : le sommier dit la trésorerie, P4 dit le capital. Un propriétaire qui a vendu pour 20 000 € de bois et vu son capital baisser de 25 000 € a décapitalisé ; la trésorerie seule ne le montre pas.

Décision 1 : onglet distinct « Valeur & risque » (affichage dans `nemetonshiny`, hors de cette spec).

**Place du bilan dans les lots (écart à signaler).** Le brief § 11 range le *bilan périodique* au lot 2 et laisse au lot 1 la saisie, la grille de prix, `Vc` et la vue Capital ; la fiche de mission 161 et Pascal placent le bilan complet au lot 1. Cette spec suit la fiche : le **lot 1 porte le bilan comptable** (flux + variation du capital). Le lot 2 garde δ, la décomposition prix/volume et le taux de prélèvement. Voir Q7.

## 2. Ce qui existe

Lecture du 2026-12-05 (`nemeton` 2026.12.3.9000 ; `sommieR` `origin/main`, lecture seule).

| Élément | Où | Rôle pour le lot 1 |
|---|---|---|
| `indicateur_p4_rendement_net()` | `R/indicateur_p4_rendement_net.R:134` | Rendement net par UGF ; sort `p4_capital` (€/ha), `p4_gain_valeur`, `p4_taux_exige`, `p4_decision` |
| `.p4_capital_gain()` | `R/indicateur_p4_rendement_net.R:264` | `capital = P1 × prix` ; prix absent → `NA` + avertissement `nemeton_p4_prix_absent` |
| `.p4_prix()` | `R/indicateur_p4_rendement_net.R:67` | Prix lu seulement dans `prix$par_essence`, clé = code d'essence de `species` |
| `p4_synthese_foret()` | `R/p4_foret.R:24` | Capital total (€), pertes attendues (€/an) à l'échelle forêt |
| `p4_ruine_foret()`, `p4_pareto()` | `R/p4_foret.R:82`, `:145` | Lots suivants |
| `p4_parametres()` | `R/p4_parametres.R:27` | Lecture/surcharge de `inst/extdata/p4_parametres.yml` |
| `taux_exige` par vocation | `inst/extdata/p4_parametres.yml:16-20` | production 0,03 ; mixte 0,02 ; protection 0,01 ; accueil 0,01 ; naturalité 0,00 (provisoires) |
| `prix: par_essence: {}` | `inst/extdata/p4_parametres.yml:23-25` | Aucun prix par défaut dans le fichier de paramètres |
| `p4_prix_reference()` | `R/p4_prix_reference.R:58` | France Bois Forêt (privé, un prix par essence, catégorie `moyenne`) ; ONF (public, par classe de diamètre et `total`) |
| `p4_prix_par_essence()` | `R/p4_prix_reference.R:111` | Traduit la clé de source vers les codes à quatre lettres de `species` |
| Spec 072 | `specs/072-p4-rendement-net-risque/spec.md` § 4, § 6, § 7 | Fait foi pour le capital |
| `sommier_bilan_financier()` | `sommieR/R/comptabilite.R:63` | `recettes_eur`, `depenses_eur`, trois rubriques, `bois_delivres_eur`, `solde_eur` ; `bois_delivres_eur` isolé pour l'affouage (`comptabilite.R:52-54`) |
| Vue `v_bilan_financier` | `sommieR/inst/sql/002_vues.sql:603,623-625` | `recettes − depenses` ; `bois_delivres_eur` = somme du poste `bois_delivres`, **non retranchée** du solde |
| `SOMMIER_POSTES_COMPTABLES` | `sommieR/R/registre7.R:30-60` | 19 postes ; sens et rubrique par poste |
| `registre7_ecriture()` | `sommieR/R/registre7.R:114-123` | `poste`, `exercice`, `montant_eur` ≥ 0, `quantite`+`unite`, `tiers`, `reference`, … **sans essence, sans parcelle** |
| `entree_sommier` | `sommieR/inst/sql/001_schema.sql:112-137` | `date_evenement` (`:118`), `ug_uuid` (`:115`, NULL = échelle forêt), `ndp` (`:121`), `corrige_id`, registre haché en ajout seul |

Périmètre de lecture : **registre 7 seulement** (pas `travaux_reprise.R`).

## 3. Ce qui manque

1. Aucun lien entre bilan financier du sommier et capital de P4.
2. Pas de période : P4 est un instantané ; rien ne compare deux inventaires.
3. Pas de taux propriétaire (décision 2).
4. `.p4_prix()` ne lit que `par_essence` ; ni ventes réelles ni référence publique par défaut (décision 4).
5. Pas de format d'entrée des flux ; le registre 7 n'a **pas d'essence** (`registre7.R:114-123`), donc le niveau « ventes réelles » du prix par essence ne s'active qu'avec le contrat (§ 6).
6. Pas de déflateur, pas de comptes d'actifs : P4 raisonne à prix du jour.
7. Capital à une maille plus fine que l'UGF et incertitude d'échantillonnage : P4 prend un capital €/ha par UGF sans intervalle.

## 4. Calcul du bilan

### 4.1 Classement des postes

Table de référence : nomenclature de `sommieR/R/registre7.R:30-60`. Le classement est **côté `nemeton`** (la nomenclature reste celle du producteur ; un poste inconnu de sens valide est géré § 4.6).

| Poste du registre 7 | Sens | Ligne du bilan |
|---|---|---|
| `bois_sur_pied`, `bois_faconnes`, `chasse_peche`, `concessions`, `autres_produits` | recette | **Recettes de gestion** (bois, chasse, concessions, autres produits) |
| `subventions` | recette | **Subventions**, ligne à part : bilan *avec* et *sans* aide |
| `bois_delivres` (affouage) | recette | **Bois délivrés**, montrés à part, **hors du bilan de gestion** (§ 4.5) |
| `entretien_peuplements`, `entretien_infrastructure`, `entretien_tourisme`, `entretien_chasse_peche`, `exploitation_regie` | dépense | **Travaux** (dépenses de gestion) |
| `honoraires`, `frais_garderie` | dépense | **Gestion** (dépenses de gestion) |
| `impots_fonciers` | dépense | **Impôts** (dépenses de gestion) |
| `autres_frais` | dépense | **Assurances et autres frais** (dépenses de gestion) ; le registre 7 n'a **pas de poste « assurances »** : elles s'y rangent (Q8) |
| `equipement`, `tourisme_neuf` | dépense | **Investissements durables**, affichés à part, **hors du bilan de gestion** |
| `reboisement` | dépense | provisoirement **Travaux** (dépense de gestion) ; Pascal n'a pas classé le reboisement parmi les investissements (Q9) |
| *(desserte neuve, achats fonciers)* | dépense | **Investissements durables** ; **aucun poste dédié** dans le registre 7, donc rien à lire aujourd'hui (Q8) |

### 4.2 Formule

Pour une période [`t0`, `t1`] (dates des deux inventaires), `t1 > t0` :

```
recettes_gestion   = Σ recettes de gestion, en euros de t1
depenses_gestion   = Σ dépenses de gestion, en euros de t1
subventions        = Σ subventions, en euros de t1
solde_gestion_sans_aide = recettes_gestion − depenses_gestion
solde_gestion_avec_aide = solde_gestion_sans_aide + subventions
bilan_sans_aide    = solde_gestion_sans_aide + variation_capital
bilan_avec_aide    = solde_gestion_avec_aide + variation_capital
duree_ans          = (t1 − t0) en jours / 365,25
bilan_eur_ha_an    = bilan / S / duree_ans
```

Rendus à part, hors du bilan : `bois_delivres_eur`, `investissements_durables_eur`.
Aucune somme « tout compris » n'est faite : la réconciliation avec `solde_eur` du sommier est testée (T17) : `solde_sommier = solde_gestion_sans_aide + subventions + bois_delivres − investissements_durables` (sur les mêmes flux, avant déflation).

**Pas de double compte.** Une vente sort du bois du capital et entre en recette : les deux se compensent, il est donc juste de les additionner.

### 4.3 Euros constants (décision Q1)

* Tous les flux sont **déflatés en euros de l'année de `t1`** : `montant_t1 = montant × indice(année de t1) / indice(année de date_evenement)`. Indice annuel moyen, par année civile (choix C8).
* **Déflateur par défaut** : l'indice des prix à la consommation (IPC) de l'INSEE, ensemble des ménages, France. La **série exacte (identifiant de série BDM) n'a pas pu être lue hors ligne pendant la rédaction** : elle n'est pas citée de mémoire. Elle est donc portée par un **fichier de paramètres** `inst/extdata/deflateur_ipc.csv` (`annee`, `indice`, `serie_id`, `source`, `url`, `date_extraction`), rempli et daté lors de la mission de code à partir de la page INSEE de la série ; le lecteur refuse un fichier sans `serie_id` et `source`. L'appelant peut fournir **sa propre série** (même format) ; l'indice utilisé, sa source et son année de base sont **toujours affichés** à côté du bilan.
* Années sans indice (futur proche, dernière année partielle) : erreur `nemeton_vr_deflateur_manquant`, jamais d'extrapolation silencieuse.
* Le capital est évalué avec **une seule grille de prix pour `t0` et `t1`** (celle de `t1`), exprimée en euros de `t1` (une grille d'année `a ≠ année(t1)` est déflatée par le même indice). Les deux `Vc` sont donc déjà en euros constants.

### 4.4 Variation du capital : comptes d'actifs (SEEA)

La variation du capital suit la **structure des comptes d'actifs du SEEA** : Nations unies et al., *System of Environmental-Economic Accounting 2012 — Central Framework*, chapitre 5 (comptes d'actifs, ressources en bois). Les termes du compte, en valeur à prix constants :

```
ouverture (Vc_t0)
 + croissance
 − prélèvements
 − pertes (catastrophiques)
 + réévaluation (effet prix)
 = clôture (Vc_t1)
```

| Terme | Contenu au lot 1 |
|---|---|
| ouverture | `Vc_t0`, grille de `t1`, euros de `t1` |
| prélèvements | volumes sortis (`prelevements.csv`) × prix de la grille, **dont les lots vendus sur pied et non exploités à `t1`** (§ 4.7) |
| pertes | sinistres constatés : **non observés au lot 1** (`sinistres.csv` réservé, lot 3) ; terme `NA`, inclus dans la croissance résiduelle |
| réévaluation | `Vc_t1(prix t1) − Vc_t1(prix t0)` ; calculée seulement si une grille datée de `t0` est fournie, sinon `NA` et étiquette « non mesurée » |
| clôture | `Vc_t1` à la grille de `t1`, corrigée des ventes non exploitées (§ 4.7) |
| croissance | **terme résiduel** : `clôture − ouverture + prélèvements + pertes − réévaluation` ; sans mesure des pertes elle les contient (dit à l'affichage) |

Les reclassements et ajustements du SEEA n'ont pas de contrepartie au lot 1. La croissance résiduelle n'est **pas** δ (lot 2). `variation_capital = clôture − ouverture` à prix constants (hors réévaluation) ; l'effet des cours est affiché à part.

### 4.5 Bois délivrés (affouage)

Montrés à part, hors du bilan de gestion : c'est la lecture que fait déjà `sommieR` (`bois_delivres_eur` isolé, `comptabilite.R:52-54`, `002_vues.sql:603`). Le volume délivré, s'il est prélevé (`prelevements.csv`), diminue quand même le capital (c'est un prélèvement) : la variation du capital l'inclut, la recette de gestion non. Q10 : faut-il le valoriser en « recette en nature » ?

### 4.6 Période, surfaces, cas dégradés

* **Période** : `t1 > t0` obligatoire, sinon erreur `nemeton_vr_periode_invalide` (`t1 = t0` aussi). Un flux est compté si `t0 < date_evenement ≤ t1`.
* **Surface `S`** : somme de `surface_ugf_ha` des UGF **présentes aux deux inventaires**. UGF d'un seul côté : listées, exclues du bilan, avertissement `nemeton_vr_surface_changee`. Les flux rattachés (`ug_uuid`) à une UGF exclue sont exclus ; les flux à l'échelle forêt (`ug_uuid` vide) sont gardés **non répartis**, avertissement.
* **Flux** : poste inconnu de sens valide → compté par son sens dans le bilan de gestion, avertissement ; tous les flux hors période → bilan sur flux nuls, statut `sans_flux_en_periode`, avertissement.
* **Sans second inventaire** : `bilan = NA`, statut `sans_second_inventaire` ; rendus le capital `Vc_t1` et le solde de flux « de trésorerie », jamais appelé bilan.
* **Sans sommier** (`flux = NULL`) : vue Capital seule, statut `sans_flux`.
* **Essence sans prix** : à **un seul inventaire**, `Vc` total = `NA` et `vc_partiel_eur` (essences valorisées) rendu avec la liste `essences_sans_prix` ; au bilan, une essence sans prix à `t0` ou `t1` rend `variation_capital = NA` (jamais zéro).
* **Statuts** : `complet`, `indicatif` (§ 4.8), `sans_second_inventaire`, `sans_flux`, `sans_flux_en_periode`.

### 4.7 Vente sur pied non exploitée à `t1`

Un lot **vendu sur pied dont l'exploitation n'a pas eu lieu à `t1`** est encore dans l'inventaire à `t1` alors que la recette est déjà perçue : le compter deux fois (recette + capital) surévaluerait le bilan. Règle (décision Q4) : les lots vendus et non exploités sont **retirés du capital à `t1`** (valorisés à la grille, par essence) et comptés comme prélèvement. Le contrat porte, par lot, le lien vente ↔ lot (`id_flux`) et la date d'exploitation (vide = non exploité, `prelevements.csv`). Un lot non exploité dont le volume dépasse le volume de son essence à `t1` : avertissement `nemeton_vr_vente_non_exploitee_excedent`, retrait plafonné au volume présent.

### 4.8 Échantillonnage : fourchette (décision Q5)

* Inventaire **en plein** : volume exact, variance nulle.
* Inventaire **par échantillonnage** avec plan connu (colonnes `id_placette`, `surface_placette_m2`, `poids`, `strate` facultative, § 7) : `Vc` est un estimateur de moyenne pondérée des volumes à l'hectare des placettes, de variance estimée entre placettes ; intervalle de confiance à 95 % par la loi de Student à `n − 1` degrés de liberté, avec variance stratifiée si `strate` est donnée. Méthode : Cochran W. G. (1977), *Sampling Techniques*, 3ᵉ éd., Wiley (chap. 2 pour l'échantillon simple, chap. 5 pour le stratifié).
* Bilan en fourchette : `Vc_t0` et `Vc_t1` sont traités comme **indépendants** (variances sommées) ; hypothèse prudente (surestime l'amplitude si les placettes sont permanentes) (choix C9).
* Plan **inconnu** (colonnes absentes) ou `n < 2` placettes : pas d'intervalle, statut `indicatif`, affiché tel quel.
* `t0` en plein et `t1` échantillonné : variance de `t0` nulle, celle de `t1` seule.

## 5. Taux (décision 2)

* Défaut : `taux_exige` de la vocation de l'UGF (`p4_parametres.yml:16-20`).
* Surcharge : `taux_proprietaire` (proportion/an, un seul pour toute la forêt) **remplace** le taux de vocation de toutes les UGF.
* Taux utilisé et sa source (`vocation`, `proprietaire`) **toujours** rendus à côté du résultat.
* Validation : `0 ≤ taux_proprietaire ≤ 0,20`, sinon erreur `nemeton_vr_taux_invalide`.
* Le bilan du lot 1 ne dépend pas du taux ; il est porté dès le lot 1 pour la vue Capital et les lots 2 et 3 (décision 5).
* Paramètre d'appel ou de projet, pas une clé de `p4_parametres.yml` (choix C3).

## 6. Prix (décision 4)

Pour chaque essence (et classe de diamètre si la source l'a), ordre de priorité :

1. **Saisie libre**, qui l'emporte toujours ;
2. **Ventes réelles de la forêt** : lignes `bois_sur_pied` avec volume `m3` **et essence connue** ; essence connue seulement par `prelevements.csv` (lien `id_flux`) : `flux.csv` n'a pas de colonne essence. Prix = Σ montant / Σ volume (montants déflatés en euros de `t1`) ; fenêtre : Q2. Sans essence (le registre 7 n'en porte pas), ce niveau **ne s'active pas** ;
3. **Référence publique** `p4_prix_reference()` via `p4_prix_par_essence()` (France Bois Forêt en forêt privée, ONF en forêt publique), **repli par défaut**, marquée **provisoire** (décision 4 du brief ; correction de C4, voir § 12).

Granularité : **par classe de diamètre quand la source l'a** (ONF) ; sinon prix **par essence**, avec avertissement `nemeton_vr_prix_moyen_toutes_classes` (« prix moyen appliqué à toutes les classes »). La grille de ventes réelles n'a de classe que si `prelevements.csv` donne `classe_diametre_cm`.

Essence sans prix à aucun niveau : `NA`, jamais zéro ni prix moyen inventé (§ 4.6).

**Statut privé / public** : paramètre explicite `statut_foret` (`privee`/`publique`) de l'appel ; `sommieR` ne le porte pas dans le registre 7. Le champ facultatif du `datapackage.json` ne sert que de valeur proposée (Q11). Sans statut, pas de référence publique (avertissement, prix `NA`).

**Codes d'essence** : le registre 7 n'a pas d'essence ; le contrat utilise les codes à quatre lettres de `species`. Une **table de correspondance nommée** `correspondance_essences.csv` (`essence_producteur`, `code_essence`) accompagne l'export si le producteur utilise d'autres libellés ; une essence sans correspondance → `NA` + avertissement.

La source (`saisie`, `ventes_foret`, `reference_ffb`, `reference_onf`), l'année du prix et le drapeau `provisoire` sont affichés par essence. Seul `bois_sur_pied` donne un prix sur pied.

## 7. Niveau de calcul et inventaire (décision 8)

* **En plein** : calcul **à l'arbre**, regroupé par classe de diamètre à l'affichage ; **échantillonnage** : calcul **à la classe**.
* Classes de 5 cm, bornes inférieures incluses (choix C6).
* Mode par UGF et par inventaire ; `t0` en plein et `t1` échantillonné admis : comparaison à la classe, tableau comparable seulement s'il couvre la même surface.

Tableau d'inventaire (interne à `nemeton`, hors contrat des flux) :

| Colonne | Type | Unité | Règle |
|---|---|---|---|
| `id_ugf` | texte | | clé de l'UGF ; reliée à `ug_uuid` du contrat par `correspondance_ugf.csv` |
| `surface_ugf_ha` | numérique > 0 | ha | surface de l'UGF à cette date |
| `date_inventaire` | date ISO | | obligatoire |
| `mode_inventaire` | `plein` / `echantillon` | | obligatoire |
| `essence` | texte | | code à quatre lettres |
| `diametre_cm` (plein) / `classe_diametre_cm` (échantillon) | numérique | cm | |
| `volume_m3` | ≥ 0 | m³ (par tige en plein ; par placette en échantillon) | |
| `nb_tiges` | entier ≥ 1 | | 1 en plein |
| `id_placette`, `surface_placette_m2`, `poids`, `strate` | | m², ha représentés | **échantillon** : requis pour la fourchette (§ 4.8) |
| `qualite` | texte, facultatif | | réservé lot 2 |

## 8. Cas sans sommier

Sans flux : pas d'erreur. L'onglet affiche la vue Capital (valeur, répartition, source des prix, taux) et masque le bilan (`sans_flux`). `nemeton` ne dépend jamais de `sommieR`.

## 9. Frontière avec P4, le radar et le bilan élargi

* Le capital réutilise la logique de P4 (spec 072 § 4) ; la spec ne redéfinit pas `p4_capital`. T9 vérifie l'égalité.
* Euros hors radar (brief § 10) ; `INDICATOR_FAMILIES` inchangé ; fonctions seulement **ajoutées**.
* **Bilan élargi (décision 9)** : le brief § 11 le place au **lot 4**. La décision 9 en fixe le contenu (carbone en euros avec prix modifiable et affiché ; biodiversité par indicateurs `nemeton`, sans monétisation) sans le remonter : il reste au lot 4. Le lot 1 ne fait **aucune** monétisation du carbone ni de la biodiversité.

## 10. Tests d'acceptation proposés

Fixtures synthétiques en `data.frame`, sans réseau ni base (modèle : `tests/testthat/test-indicator-p4-*.R`).

| N° | Cas | Attendu |
|---|---|---|
| T1 | Deux inventaires, flux en période, déflateur à 1 | `bilan = recettes − dépenses de gestion + Δcapital`, calculé à la main, 1e-9 |
| T2 | Vente de 100 m³ à 60 €/m³, capital −6 000 € | pas de double compte |
| T3 | Un seul inventaire | `bilan = NA`, `sans_second_inventaire`, `Vc_t1` rendu, solde « de trésorerie » |
| T4 | `flux = NULL` | pas d'erreur, `sans_flux`, capital rendu |
| T5 | `date_evenement` aux bornes | `t0` exclu, `t1` inclus |
| T6 | Postes : un flux par poste | recettes de gestion, subventions, bois délivrés, travaux/gestion/impôts/autres frais, investissements durables chacun à sa ligne ; bilan avec ≠ sans aide |
| T7 | Priorité des prix : saisie, ventes (essence connue), référence | bonne source par essence |
| T8 | Essence sans prix, **un seul inventaire** | `Vc = NA`, `vc_partiel_eur` et `essences_sans_prix` rendus |
| T9 | Capital contre `p4_capital` | `p4_capital × surface_ha` = `Vc` à 1e-6 relatif, mêmes unités (€) |
| T10 | `taux_proprietaire = 0,025` | remplace la vocation ; `source = "proprietaire"` |
| T11 | `taux_proprietaire = 3` | erreur `nemeton_vr_taux_invalide` |
| T12 | Plein contre échantillon | niveau `arbre` regroupé / `classe` ; mêmes classes à l'affichage |
| T13 | Grille `t0` fournie / absente | réévaluation calculée / `NA` |
| T14 | Validation du contrat | erreurs `nemeton_vr_contrat_*` (`contrat-flux.md` § 7) |
| T15 | Indépendance | `DESCRIPTION` de `nemeton` sans `sommieR` ; aucun appel dans les tests |
| T16 | Non-régression P4 | tests P4 existants verts |
| T17 | Réconciliation avec `sommier_bilan_financier()` | égalité de la formule § 4.2 sur un jeu de flux |
| T18 | Déflation | flux d'une année antérieure × indice(t1)/indice(année) ; indice manquant → `nemeton_vr_deflateur_manquant` |
| T19 | `t1 = t0` et `t1 < t0` | erreur `nemeton_vr_periode_invalide` |
| T20 | Surface changée entre `t0` et `t1` | UGF communes seules, avertissement, flux d'UGF exclue écartés |
| T21 | Vente non exploitée à `t1` | lot retiré du capital ; avec date d'exploitation, lot non retiré ; excédent plafonné + avertissement |
| T22 | Prix réel ≠ grille | prix réel retenu et affiché ; la grille sert au capital seulement si pas de vente de l'essence |
| T23 | Tous les flux hors période | `sans_flux_en_periode`, bilan sur zéro, avertissement |
| T24 | Poste inconnu de sens valide | compté par son sens, avertissement ; nouveau `sens` = erreur |
| T25 | Correction en double (deux entrées corrigent la même) | erreur `nemeton_vr_contrat_correction` |
| T26 | Flux forêt + flux par UGF | flux non répartis gardés avec avertissement ; bilan par UGF sans eux |
| T27 | `t0` en plein, `t1` échantillonné | variance de `t0` nulle, fourchette de `t1` seule |
| T28 | Fourchette : plan connu / inconnu / `n < 2` | intervalle de Student / `indicatif` |
| T29 | `tiers` et `sinistres.csv` présents | ignorés avec avertissement, jamais conservés |
| T30 | Volume incohérent flux ↔ prélèvements | avertissement `nemeton_vr_contrat_volume_incoherent` |
| T31 | Prix par essence sans classe | avertissement « prix moyen appliqué à toutes les classes » ; ONF : prix par classe |
| T32 | Statut privé/public absent | pas de référence publique, avertissement |
| T33 | Décomposition SEEA | `ouverture + croissance − prélèvements − pertes + réévaluation = clôture` à 1e-9 |

Un `testeur` écrit les tests d'acceptation à partir de cette spec, sans lire l'implémentation.

## 11. Perspective : lots 2 à 4

* **Lot 2 — Production de valeur** : δ, décomposition prix / volume, taux de fonctionnement, taux de prélèvement.
* **Lot 3 — Risque** : capital exposé, règle `δ/Vc > r + λ(1 − s)` en fourchette, calage IFN puis sinistres constatés (décisions 6, 7) ; alimente le terme « pertes ».
* **Lot 4 — Scénarios** : coefficient climatique, test de crise, simulation, tableau de regret, bilan élargi (décision 9).

## 12. Choix tranchés par la mission (réversibles)

Pascal a délégué les détails le 2026-11-18 ; valeur prudente et réversible.

* **C1** nom `bilan_valeur_risque()` proposé, non figé.
* **C2 (remplacé)** : `date_evenement` obligatoire dans le contrat (elle existe dans le sommier, `001_schema.sql:118`) ; plus de règle « exercice entier ».
* **C3** taux propriétaire : paramètre d'appel, pas une clé de `p4_parametres.yml`.
* **C4 (corrigé)** : la **référence publique, marquée provisoire, est le repli par défaut** du prix (décision 4 du brief) ; elle n'est plus « sur demande ». Elle reste hors de `p4_parametres.yml` (`par_essence: {}` inchangé) et exige un `statut_foret` explicite.
* **C5** seul `bois_sur_pied` donne un prix sur pied.
* **C6** classes de 5 cm.
* **C7 (remplacé)** : Frictionless Data Package (`contrat-flux.md`).
* **C8** déflateur annuel moyen par année civile.
* **C9** `Vc_t0` et `Vc_t1` indépendants dans l'intervalle (prudent).
* **C10** une essence sans prix rend `NA`, jamais zéro.
* **C11** le reboisement reste, en attendant Pascal, une dépense de gestion (Q9).

## 13. Questions ouvertes (non tranchées)

* **Q1 — Essence des ventes** : ajouter un champ essence à `registre7_ecriture()` (API stable de `sommieR`) ou la déduire des prélèvements liés ? Sans réponse, le niveau « ventes réelles » du prix ne s'active que par `prelevements.csv`.
* **Q2 — Fenêtre des ventes** pour le prix (dernière campagne, trois ans glissants) ?
* **Q3 — Sémantique de `date_evenement`** pour le registre 7 : date de la pièce, du paiement, de la saisie ? Elle décide de la période d'un flux.
* **Q4 — Parcelle** : le registre 7 n'a pas de parcelle ; le bilan reste à l'UGF et à la forêt.
* **Q5 — Origine du tableau d'inventaire** (§ 7) : export de l'application, de `sommieR`, import de fichier ?
* **Q6 — Monnaie** : euro seulement (`EUR`) ; hors zone euro non prévu.
* **Q7 — Bilan au lot 1 ou 2** : la fiche et Pascal le placent au lot 1, le brief § 11 au lot 2 ; à confirmer pour que NEWS et PLAN suivent la même numérotation.
* **Q8 — Assurances, desserte neuve, foncier** : aucun poste dans le registre 7 (assurances rangées en `autres_frais`). Faut-il en créer dans `sommieR` ?
* **Q9 — Reboisement** : dépense de gestion (C11) ou investissement durable ?
* **Q10 — Affouage en nature** : valoriser le volume délivré en recette en nature, ou le laisser hors bilan ?
* **Q11 — Statut privé/public** : valeur du manifeste proposée ou paramètre seul ; qui le saisit ?
* **Q12 — Régime TVA** (`ht`/`ttc`/`inconnu`, contrat § 2) : qui le déclare dans `sommieR` ?
* **Q13 — Transport des fichiers `sommieR` → `nemetonshiny`** : dossier partagé, import manuel, API ? Hors contrat ; à trancher avant la mission de relecture de l'export dans `nemetonshiny`.
* **Q14 — Identifiant de la série IPC** de l'INSEE : à lire et dater (§ 4.3).

## Annexe — Découpage proposé du lot 1 en missions d'une phrase

Ordre de release (décision 3) : `nemeton`, puis `sommieR`, puis `nemetonshiny`.

**`nemeton`**
1. Lire et valider le paquet de données du contrat (`datapackage.json`, tables, corrections, versions) avec les erreurs `nemeton_vr_contrat_*` (T14, T15, T24, T25, T29, T30).
2. Fournir le déflateur (fichier de paramètres IPC daté, série citée, série de l'appelant) et la mise en euros de `t1` (T18).
3. Calculer la grille de prix à trois niveaux, par classe quand la source l'a, avec source affichée (T7, T8, T22, T31, T32).
4. Calculer le capital `Vc` à l'arbre ou à la classe et sa cohérence avec P4 (T9, T12, T16).
5. Classer les postes et calculer le solde de gestion avec et sans aide, bois délivrés et investissements à part (T6, T17).
6. Calculer la variation du capital en comptes d'actifs SEEA, ventes non exploitées comprises (T13, T21, T33).
7. Assembler le bilan, ses statuts, la période, les surfaces et le taux propriétaire (T1–T5, T10, T11, T19, T20, T23, T26).
8. Calculer la fourchette d'échantillonnage (T27, T28).
9. Documenter, NEWS/PLAN, puis écrire les briefs `sommieR` et `nemetonshiny`.

**`sommieR`** (après `nemeton` ; la mission **lit d'abord le `CLAUDE.md` et les règles de `sommieR`** — le dépôt n'en porte pas à la racine au moment de la lecture, le registre haché en ajout seul étant décrit dans `inst/sql/001_schema.sql:112-137` — et ne réécrit jamais une entrée existante)
10. Exporter les écritures du registre 7 au format du contrat (`flux.csv`, `datapackage.json`), `corrige_id` et drapeau de reprise compris, sans dépendre de `nemeton`.
11. Exporter les prélèvements avec lien vente ↔ lot et date d'exploitation, et la table `correspondance_ugf.csv` ; décider de l'essence (Q1) en ajout seul.

**`nemetonshiny`**
12. Créer l'onglet « Valeur & risque » (Capital, taux saisissable et affiché, prix avec source, bilan avec et sans aide), textes par i18n.
13. Relire l'export de `sommieR` (transport : Q13), appeler `nemeton`, masquer le bilan sans sommier.
