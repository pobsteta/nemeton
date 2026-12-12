# Spec 076 — Onglet « Valeur & risque », lot 1 : sommier et capital

* **Statut** : brouillon, révision 3 (mission 161, 2026-12-05) après critique du contradicteur et décisions du même jour. À valider par Pascal (porte n° 1). Aucun code.
* **Provenance des décisions** : « *Pascal* » = tranché par Pascal ; « *orchestrateur (délégation)* » = réponse donnée par l'orchestrateur sur la délégation de Pascal du 2026-12-05 (« je te laisse répondre aux questions restantes du mieux possible »), **soumise à Pascal avec cette spec à la porte n° 1**. Liste au § 12.
* **Source** : brief `nemetonplateforme/pilotage/briefs/brief-nemetonplateforme-onglet-economique.md`, section 0 (existant P4) et section **11 bis** (neuf décisions du 2026-12-05, citées « décision N »).
* **Compagnon** : `contrat-flux.md` (contrat d'échange des flux `sommieR` → `nemeton`).
* **Portée** : lot 1 seulement. Lots 2 à 4 : § 11.

## 1. Besoin

Donner à la plateforme un **bilan de gestion complet** : ce que la forêt a rapporté et coûté (recettes − dépenses de gestion) **plus** ce que son capital sur pied a gagné ou perdu entre deux inventaires, en euros constants. Aujourd'hui les deux moitiés existent séparément : le sommier dit la trésorerie, P4 dit le capital. Un propriétaire qui a vendu pour 20 000 € de bois et vu son capital baisser de 25 000 € a décapitalisé ; la trésorerie seule ne le montre pas.

Décision 1 : onglet distinct « Valeur & risque » (affichage dans `nemetonshiny`, hors de cette spec).

**Place du bilan dans les lots (écart à signaler).** Le brief § 11 range le *bilan périodique* au lot 2 et laisse au lot 1 la saisie, la grille de prix, `Vc` et la vue Capital ; la fiche de mission 161 et Pascal placent le bilan complet au lot 1. Cette spec suit la fiche : le **lot 1 porte le bilan comptable** (flux + variation du capital). Le lot 2 garde δ, la décomposition prix/volume et le taux de prélèvement. Ordre retenu : bilan complet au lot 1 (*orchestrateur (délégation)* ; le brief § 11 nomme les lots, la spec dit l'ordre retenu).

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
| `SOMMIER_POSTES_COMPTABLES` | `sommieR/R/registre7.R:42-79` | 22 postes (7 recettes, 15 dépenses) ; sens et rubrique par poste |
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

Table de référence : nomenclature de `sommieR/R/registre7.R:42-79`. Le classement est **côté `nemeton`** (décisions *Pascal* Q2, Q10, Q9). Un poste inconnu de sens valide est géré § 4.6.

| Poste du registre 7 | Sens | Ligne du bilan |
|---|---|---|
| `bois_sur_pied`, `bois_faconnes`, `chasse_peche`, `concessions`, `autres_produits` | recette | **Recettes de gestion** (bois, chasse, concessions, autres produits) |
| `bois_delivres` (taxe d'affouage encaissée) | recette | **Recettes de gestion** (§ 4.5) |
| `subventions` | recette | **Subventions**, ligne à part : bilan *avec* et *sans* aide |
| `entretien_peuplements`, `entretien_infrastructure`, `entretien_tourisme`, `entretien_chasse_peche`, `exploitation_regie` | dépense | **Travaux** (gestion) |
| `honoraires`, `frais_garderie` | dépense | **Gestion** |
| `impots_fonciers` | dépense | **Impôts** (gestion) |
| `assurances` *(poste à créer dans `sommieR`)* | dépense | **Assurances** (gestion) ; repli : `autres_frais` avec avertissement `nemeton_vr_poste_de_repli` |
| `equipement`, `tourisme_neuf`, `reboisement` | dépense | **Investissements durables**, à part, **hors du bilan de gestion** (le reboisement en est un : décision *Pascal* Q9) |
| `desserte_equipements`, `foncier`, `reboisement_investissement` *(postes à créer dans `sommieR`)* | dépense | **Investissements durables** ; en attendant, repli sur `equipement` / `autres_frais` avec avertissement |

Noms des postes à créer : propositions, arrêtés par la mission `sommieR` n° 11 (annexe B). Postes dédiés à créer : *orchestrateur (délégation)*.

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

Rendus à part, hors du bilan : `investissements_durables_eur` et `avantage_habitants_eur` (§ 4.5).
Aucune somme « tout compris » n'est faite : la réconciliation avec `solde_eur` du sommier est testée (T17) : `solde_sommier = solde_gestion_sans_aide + subventions − investissements_durables` (la taxe d'affouage est dans les recettes de gestion) (sur les mêmes flux, avant déflation).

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
 = clôture (Vc_t1)
```

Ouverture et clôture sont valorisées à la **même grille (celle de `t1`, § 4.3)** : la réévaluation n'entre donc pas dans l'identité (SEEA : elle n'y figure que si l'ouverture est aux prix d'ouverture). Elle est rendue **pour mémoire**, hors identité (mission 232).

| Terme | Contenu au lot 1 |
|---|---|
| ouverture | `Vc_t0`, grille de `t1`, euros de `t1` |
| prélèvements | volumes sortis (`prelevements.csv`) × prix de la grille, **dont les lots vendus sur pied et non exploités à `t1`** (§ 4.7) |
| pertes | sinistres constatés : **non observés au lot 1** (`sinistres.csv` réservé, lot 3) ; terme `NA`, inclus dans la croissance résiduelle |
| réévaluation (pour mémoire, hors identité) | `Vc_t1(prix t1) − Vc_t1(prix t0)` ; calculée seulement si une grille datée de `t0` est fournie, sinon `NA` et étiquette « non mesurée » |
| clôture | `Vc_t1` à la grille de `t1`, corrigée des ventes non exploitées (§ 4.7) |
| croissance | **terme résiduel** : `clôture − ouverture + prélèvements + pertes` (sans terme de réévaluation) ; sans mesure des pertes elle les contient (dit à l'affichage) |

Les reclassements et ajustements du SEEA n'ont pas de contrepartie au lot 1. La croissance résiduelle n'est **pas** δ (lot 2). `variation_capital = clôture − ouverture` à prix constants (hors réévaluation) ; l'effet des cours est affiché à part.

### 4.5 Affouage (décision *Pascal* Q10, qui remplace la décision Q3 antérieure)

* La **taxe d'affouage encaissée** (poste `bois_delivres`) est une **recette du bilan de gestion**.
* Le **volume délivré** est un **prélèvement qui sort du capital** : pas de neutralisation ; il entre dans le terme « prélèvements » du compte d'actifs (§ 4.4).
* L'écart **« valeur sur pied − taxe »** est affiché **à part** comme **« avantage aux habitants »** : `avantage_habitants_eur = Σ volume délivré × prix de la grille − taxe encaissée`. Il n'entre pas dans le bilan ; négatif, il est rendu tel quel.
* Le volume délivré vient de `quantite` (`m3`) de l'écriture `bois_delivres` ou, à défaut, de `prelevements.csv` ; sans volume, `avantage_habitants_eur = NA` et avertissement. Ce que `montant_eur` représente exactement (taxe encaissée ou valeur estimée) est à confirmer par la mission `sommieR` n° 12 ; la spec le lit comme la taxe encaissée.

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

**Ventes sans lot rattaché** (décision *Pascal*) : une vente `bois_sur_pied` sans lot dans `prelevements.csv` est **supposée exploitée avant `t1`** (aucun retrait du capital). Si une telle vente tombe dans les **deux ans précédant `t1`** (`t1 − 2 ans < date_evenement ≤ t1`), le bilan est marqué **`indicatif`** et ces ventes sont listées, car le bois a pu rester sur pied.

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
2. **Ventes réelles de la forêt** (*orchestrateur (délégation)*) : lignes `bois_sur_pied` avec volume `m3` **et essence**, sur les **trois ans glissants précédant `t1`** (`t1 − 3 ans < date_evenement ≤ t1`). Prix = Σ montants déflatés (euros de `t1`) / Σ volumes (moyenne pondérée par le volume) ; il faut **au moins deux ventes** de l'essence, sinon retour au niveau 3. L'essence vient de la colonne `essence` des ventes **futures** (que `sommieR` ajoutera au registre 7, annexe B) ; pour l'**historique**, elle est **déduite en appoint** des lots de `prelevements.csv` rattachés à la vente, et le prix est alors marqué **« prix réel estimé »**. Une vente sans essence connue ne contribue à aucun prix ;
3. **Référence publique** `p4_prix_reference()` via `p4_prix_par_essence()` (France Bois Forêt en forêt privée, ONF en forêt publique), **repli par défaut**, marquée **provisoire** (décision 4 du brief ; correction de C4, voir § 12).

Granularité : **par classe de diamètre quand la source l'a** (ONF) ; sinon prix **par essence**, avec avertissement `nemeton_vr_prix_moyen_toutes_classes` (« prix moyen appliqué à toutes les classes »). La grille de ventes réelles n'a de classe que si `prelevements.csv` donne `classe_diametre_cm`.

Essence sans prix à aucun niveau : `NA`, jamais zéro ni prix moyen inventé (§ 4.6).

**Statut privé / public** (*orchestrateur (délégation)*) : lu du descripteur (`statut_foret`) quand il y a un sommier, sinon **paramètre explicite** `statut_foret` de l'appel (`nemetonshiny` le tire du projet) ; le paramètre explicite l'emporte s'il est donné. Sans statut, pas de référence publique (avertissement, prix `NA`).

**Codes d'essence** : le registre 7 n'a pas d'essence ; le contrat utilise les codes à quatre lettres de `species`. Une **table de correspondance nommée** `correspondance_essences.csv` (`essence_producteur`, `code_essence`) accompagne l'export si le producteur utilise d'autres libellés ; une essence sans correspondance → `NA` + avertissement.

La source (`saisie`, `ventes_foret`, `reference_ffb`, `reference_onf`), l'année du prix et le drapeau `provisoire` sont affichés par essence. Seul `bois_sur_pied` donne un prix sur pied.

## 7. Niveau de calcul et inventaire (décision 8)

* **En plein** : calcul **à l'arbre**, regroupé par classe de diamètre à l'affichage ; **échantillonnage** : calcul **à la classe**.
* Classes de 5 cm, bornes inférieures incluses (choix C6).
* Mode par UGF et par inventaire ; `t0` en plein et `t1` échantillonné admis : comparaison à la classe, tableau comparable seulement s'il couvre la même surface.

Tableau d'inventaire : **fourni par l'appelant** (`nemetonshiny` le tire du projet) ; `nemeton` ne lit ni `sommieR` ni la base de l'application (*orchestrateur (délégation)*). Hors contrat des flux :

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
| T6 | Postes : un flux par poste | recettes de gestion (dont taxe d'affouage), subventions, travaux/gestion/impôts/assurances, investissements durables (dont reboisement) chacun à sa ligne ; bilan avec ≠ sans aide ; reboisement hors du bilan de gestion |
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
| T34 | Affouage : taxe 1 000 €, 50 m³ délivrés, prix 40 €/m³ | taxe dans les recettes de gestion ; 50 m³ sortis du capital ; `avantage_habitants_eur = 50 × 40 − 1 000 = 1 000`, hors bilan ; sans volume, `NA` + avertissement |
| T35 | Vente sans lot à plus de deux ans de `t1` / à moins de deux ans | aucun retrait, bilan `complet` / bilan `indicatif` et vente listée |
| T36 | Prix réel : trois ventes de l'essence dans les trois ans / une seule / hors fenêtre | moyenne pondérée par le volume en euros de `t1` / repli sur la référence / repli |
| T37 | Essence déduite des prélèvements (historique) | prix marqué « prix réel estimé » |
| T38 | Poste dédié absent (assurances, foncier…) | repli sur le poste existant, avertissement `nemeton_vr_poste_de_repli` |
| T39 | Statut : descripteur seul / paramètre seul / les deux | paramètre explicite prioritaire ; sans statut, avertissement |
| T33 | Décomposition SEEA | `ouverture + croissance − prélèvements − pertes = clôture` à 1e-9 ; croissance identique avec et sans grille `t0` (mission 232) |

Un `testeur` écrit les tests d'acceptation à partir de cette spec, sans lire l'implémentation.

## 11. Perspective : lots 2 à 4

* **Lot 2 — Production de valeur** : δ, décomposition prix / volume, taux de fonctionnement, taux de prélèvement.
* **Lot 3 — Risque** : perte si sinistre, règle `(δ − pertes)/Vc > r` avec `ℓ = λ × d` en fourchette, calage IFN puis sinistres constatés (décisions 6, 7) ; alimente le terme « pertes » (`spec-lot3.md`, révision 3).
* **Lot 4 — Scénarios** : coefficient climatique, test de crise, simulation, tableau de regret, bilan élargi (décision 9).

## 12. Décisions et choix

### Décisions de Pascal (2026-12-05)

* **Q1** bilan en euros constants, corrigés de l'inflation (§ 4.3).
* **Q2** postes et lignes du bilan (§ 4.1) ; subventions à part, bilan avec et sans aide ; investissements durables à part ; déflateur IPC de l'INSEE par défaut, affiché et modifiable.
* **Affouage (Q3 puis Q10)** affouage (§ 4.5) : taxe en recette de gestion, volume délivré sorti du capital, « avantage aux habitants » à part.
* **Q4** vente sur pied non exploitée à `t1` : lots retirés du capital (§ 4.7).
* **Q5** bilan en fourchette si plan d'échantillonnage connu, « indicatif » sinon (§ 4.8).
* **Q9** reboisement = investissement durable.
* **Ventes sans lot** : supposées exploitées avant `t1` ; `indicatif` si l'une tombe dans les deux ans avant `t1`.

### Réponses de l'orchestrateur, par délégation (à soumettre à Pascal à la porte n° 1)

* **Essence des ventes** : ajoutée, avec le volume, aux futures écritures de vente du registre 7 de `sommieR` ; historique déduit des prélèvements, « prix réel estimé ».
* **Fenêtre du prix réel** : trois ans glissants avant `t1`, moyenne pondérée par le volume, au moins deux ventes de l'essence, sinon référence publique provisoire.
* **Bilan complet au lot 1**.
* **Postes dédiés à créer dans `sommieR`** : assurances, desserte et équipements, foncier, reboisement (investissement) ; repli avec avertissement.
* **Inventaire** fourni par l'appelant ; `nemeton` ne lit ni `sommieR` ni la base de l'application.
* **TVA** : déclarée par forêt dans `sommieR`, portée par le descripteur ; `inconnu` par défaut avec avertissement.
* **Statut privé / public** : du descripteur s'il y a un sommier, sinon paramètre explicite.
* **Monnaie** : euro seulement, `EUR` ; hors zone euro non prévu.
* **Parcelle** : constat, pas une question : le registre 7 n'a pas de parcelle, le bilan reste à l'UGF et à la forêt.

### Choix de la mission (réversibles)

**C1** nom `bilan_valeur_risque()` proposé, non figé. **C3** taux propriétaire : paramètre d'appel, pas une clé de `p4_parametres.yml`. **C4** la référence publique, provisoire, est le repli par défaut du prix (décision 4 du brief) ; hors de `p4_parametres.yml` (`par_essence: {}` inchangé) ; exige un statut. **C5** seul `bois_sur_pied` donne un prix sur pied. **C6** classes de 5 cm. **C7** Frictionless Data Package. **C8** déflateur annuel moyen par année civile. **C9** `Vc_t0` et `Vc_t1` indépendants dans l'intervalle. **C10** essence sans prix : `NA`, jamais zéro. **C12** `date_evenement` obligatoire (`001_schema.sql:118`).

## 13. Questions ouvertes

**Aucune question ne revient à Pascal**, au-delà de la ratification, à la porte n° 1, des réponses déléguées du § 12. Restent des points **à régler en mission** :

| Point | Mission qui le règle |
|---|---|
| Sens de `date_evenement` pour le registre 7 (pièce, paiement ?) ; ce que représente `montant_eur` de `bois_delivres` | `sommieR` n° 12 |
| Transport des fichiers `sommieR` → `nemetonshiny` | `nemetonshiny` n° 16 |
| Série IPC de l'INSEE : identifiant à lire et dater (§ 4.3) | `nemeton` n° 2 |
| Régime de TVA par forêt dans `sommieR` ; référence BOFiP BOI-TVA-SECT-80 à relire | `sommieR` n° 13 |
| Noms définitifs des postes dédiés | `sommieR` n° 11 |

## Annexe A — Découpage proposé du lot 1 : `nemeton` et `nemetonshiny`

Ordre de release (décision 3) : `nemeton`, puis `sommieR` (annexe B), puis `nemetonshiny`.

**`nemeton`**
1. Lire et valider le paquet du contrat (`datapackage.json`, tables, corrections, versions), erreurs `nemeton_vr_contrat_*` (T14, T15, T24, T25, T29, T30).
2. Fournir le déflateur (fichier de paramètres IPC daté, série citée, série de l'appelant) et la mise en euros de `t1` (T18).
3. Calculer la grille de prix à trois niveaux (fenêtre de trois ans, deux ventes minimum, « prix réel estimé », par classe quand la source l'a) (T7, T8, T22, T31, T32, T36, T37, T39).
4. Calculer le capital `Vc` à l'arbre ou à la classe et sa cohérence avec P4 (T9, T12, T16).
5. Classer les postes, calculer le solde de gestion avec et sans aide, investissements à part, replis de postes (T6, T17, T38).
6. Calculer l'affouage et l'avantage aux habitants (T34).
7. Calculer la variation du capital en comptes d'actifs, ventes non exploitées et ventes sans lot comprises (T13, T21, T33, T35).
8. Assembler le bilan, ses statuts, la période, les surfaces et le taux propriétaire (T1–T5, T10, T11, T19, T20, T23, T26).
9. Calculer la fourchette d'échantillonnage (T27, T28).
10. Documenter, NEWS/PLAN, écrire les briefs `sommieR` et `nemetonshiny`.

**`nemetonshiny`** (en dernier ; les missions `sommieR` 11 à 14 sont en annexe B)
15. Créer l'onglet « Valeur & risque » (Capital, taux saisissable et affiché, prix avec source, bilan avec et sans aide, affouage et investissements à part), textes par i18n, inventaire tiré du projet.
16. Relire l'export de `sommieR` (transport à arrêter), appeler `nemeton`, masquer le bilan sans sommier.

## Annexe B — Missions de `sommieR` qui en découlent (après `nemeton`, avant `nemetonshiny`)

Chaque mission **lit d'abord le `CLAUDE.md` et les règles de `sommieR`** (le dépôt n'en porte pas à la racine à la date de lecture ; le registre haché en ajout seul est décrit dans `inst/sql/001_schema.sql:112-137`). Règle commune : **nouveaux champs et nouveaux postes seulement, jamais de réécriture ni de modification d'une entrée existante** ; les entrées passées gardent leur hachage ; toute correction passe par `corrige_id`. Aucune dépendance de `sommieR` envers `nemeton` à l'exécution.

11. **Postes dédiés** : créer `assurances`, `desserte_equipements`, `foncier`, `reboisement_investissement` dans `SOMMIER_POSTES_COMPTABLES` (lignes ajoutées, sens et rubrique), sans toucher aux entrées passées.
12. **Essence, volume, lien vente ↔ lot, date d'exploitation** : ajouter `essence` et volume aux futures écritures de vente du registre 7 (`registre7_ecriture()`), exporter les lots avec lien vente ↔ lot et date d'exploitation, fixer la sémantique de `date_evenement` et de `montant_eur` pour `bois_delivres`.
13. **Régime de TVA par forêt** : champ déclaré par forêt (`ht`/`ttc`/`inconnu`, défaut `inconnu`), porté dans le descripteur.
14. **Export du paquet** : `flux.csv`, `correspondance_ugf.csv`, `datapackage.json` (corrections, drapeau de reprise, `ndp`, statut de la forêt) au format du contrat 1.0.

## Annexe C — Amendements après la révision 3 (ajout seul, datés)

Ils complètent la spec sans en réécrire le corps ; en cas de divergence, **cette annexe l'emporte**. Les numéros 23 à 31 sont ceux de `tests/testthat/fixtures/valeur_risque/INTERFACE.md` de nemeton ; le n° 11 de l'annexe B est celui de Pascal.

### C.1 — 2026-12-07 : un seul poste de reboisement (annexe B n° 11, décision de Pascal du 2026-12-06, « a »)

* Le poste `reboisement_investissement` est **retiré**. Il reste `reboisement`, déjà dans le registre 7 de `sommieR`. nemeton compte tout reboisement en **investissement durable**, à part, hors du bilan de gestion (Q9).
* Les postes dédiés à créer dans `sommieR` passent de **quatre à trois** : `assurances`, `desserte_equipements`, `foncier`. La mission `sommieR` n° 11 ne crée donc pas `reboisement_investissement`.
* § 4.1 : la ligne « `desserte_equipements`, `foncier`, `reboisement_investissement` » se lit « `desserte_equipements`, `foncier` ». Les replis sont inchangés (`autres_frais` pour `assurances` et `foncier`, `equipement` pour `desserte_equipements`, avertissement `nemeton_vr_poste_de_repli`).
* Dans le code de nemeton (`R/vr_contrat.R`, `R/vr_postes.R`), `reboisement_investissement` est retiré des postes connus (reprise de la mission 177). Un paquet qui le porterait est traité comme tout poste inconnu (contrat § 5) : accepté si son `sens` est valide, avertissement `nemeton_vr_contrat_poste_inconnu`, compté par son sens (une dépense va en « autres », ligne de gestion).

### C.2 — 2026-12-06 au 2026-12-07 : décisions tenues par `tests/testthat/fixtures/valeur_risque/INTERFACE.md` (amendements 23 à 31)

| Sujet | Décision |
|---|---|
| Estimateur du capital en échantillon | `Vc = S × moyenne pondérée` : surface `S` multipliée par la moyenne, pondérée par `poids`, du volume à l'hectare des placettes. Un seul estimateur, partagé par le capital et la fourchette (§ 7). |
| Plan d'échantillonnage inconnu | Sans `poids` : poids égaux, résultat **indicatif** (`nemeton_vr_plan_inconnu`). Sans `surface_placette_m2` : `Vc = NA`, jamais zéro. **`id_placette` absent = plan inconnu** (avertissement, plus une erreur) ; `Vc = NA`. |
| Affouage (§ 4.5) | La **taxe encaissée** est la recette (`bois_delivres`, `montant_eur`). La **date de délivrance** est `date_evenement`. Le prix de la valeur sur pied est **lu dans la grille de prix**. Essence sans classe (écriture ou lot) : prix unique si toutes ses classes ont le même prix ; sinon moyenne des classes **pondérée par le volume de l'inventaire** ; la moyenne **simple** ne sert qu'à défaut de volume d'inventaire, avec l'avertissement `nemeton_vr_prix_moyen_toutes_classes`. Écriture sans essence ni lot : prix unique de la grille s'il n'y en a qu'un ; sinon `NA` avec `nemeton_vr_affouage_prix_absent`, **jamais une moyenne**. Aucun prix inventé : essence sans prix = `NA`. |
| Prélèvements datés | Un lot compte dans la période par sa **`date_exploitation`** (sortie physique), pas par la date de la vente : un lot vendu avant `t0` et exploité dans ]`t0`, `t1`] est un prélèvement de la période. |
| Statuts | Un bilan **`NA` n'est jamais `complet`** : statut `indicatif` avec `indicatif_raisons`. Un échantillon **sans fourchette** (une strate à une seule placette, plan déclaré connu) n'est pas `complet` non plus : `indicatif`, raison `fourchette_non_calculable`. |
| Fourchette (§ 4.8) | Intervalle à 95 %, centré sur la valeur du bilan, pour `vc_t0`, `vc_t1`, `variation_capital` et `bilan_sans_aide`. Variance **entre placettes**, sans correction de population finie, moyenne pondérée par `poids`, loi de Student à `n − 1` degrés de liberté ; strate complète : variance stratifiée `Σ W_h² v_h`, `n − L` ddl (Cochran 1977, chap. 2 et 5) ; `t0` et `t1` indépendants (variances sommées, ddl de Welch-Satterthwaite) ; inventaire en plein : variance nulle ; `NULL` si les deux inventaires sont en plein, si le plan est inconnu ou s'il y a moins de deux placettes. Une `strate` partiellement renseignée est ignorée (échantillon simple). |

Ces points sont livrés et testés par les missions 170 à 176 (voir `NEWS.md`) ; l'annexe les fixe comme décisions, pas comme options.

### C.3 — 2026-12-12 : lot 2 (mission 229)

Le lot 2 « Production de valeur » (δ, décomposition prix / volume, taux de fonctionnement, taux de prélèvement) est spécifié dans `spec-lot2.md` (brouillon, aucun code). Il n'amende pas le corps de cette spec ; il ajoute seulement `prelevements_m3` et `croissance_m3` aux `comptes_actifs` (additif, `spec-lot2.md` § 5.3) et ne change ni le contrat des flux ni la colonne `qualite` (ignorée, `spec-lot2.md` § 6).

### C.4 — 2026-12-12 : décisions de l'orchestrateur sur le lot 2 (délégation de Pascal du 2026-12-12, mission 229, reprise 1)

Elles complètent `spec-lot2.md` (§ 11) ; en cas de divergence entre le corps du lot 1 et cette annexe, l'annexe l'emporte.

* **D1 — une seule grille (B1).** Ouverture et clôture sont à la grille de `t1` (§ 4.3, § 4.4). La réévaluation devient un poste **« pour mémoire »**, hors de l'identité `ouverture + croissance − prélèvements − pertes = clôture` ; `croissance = clôture − ouverture + prélèvements + pertes`. Le lot 1 livré retire pourtant la réévaluation de la croissance (`R/vr_variation.R:165`) : elle est comptée deux fois. Correction par la mission `nemeton` **232**, avant le code du lot 2 ; elle porte aussi sur § 4.4 (ligne `croissance`) et sur T13 et T33.
* **D2 à D11** : formule de δ (`g/(c' − c)`, prix et tarif à `c + 5`, gradient négatif), logarithmes à l'arbre et passage à la classe, LMDI et vocabulaire « effet de composition », « accroissement net », ventes sans lot, fourchette appariée, colonnes de la table d'accroissement, capital moyen, mineurs : voir `spec-lot2.md` § 4, § 5 et § 11. **Aucune question ne reste ouverte** ; tout est « tranché par l'orchestrateur (délégation de Pascal du 2026-12-12) ».

* **D12 à D21 (reprise 2, 2026-12-12, contre-critique du contradicteur sans bloquant)**, détail dans `spec-lot2.md` § 4, § 5, § 10, § 11 : D12 L2-T9 « croissance du lot 1 = `croissance_valeur` hors ventes sans lot, sinon écart `ecart_ventes_sans_lot_eur` » et vente sans lot récente (moins de deux ans avant `t1`) `indicatif` même avec `quantite` ; D13 « ordre de grandeur (au prix de vente) » à la place de « borne » ; D14 gradient de prix négatif : composition négative gardée, drapeau `gradient_prix_negatif` ; D15 LMDI du saut de valeur à la classe ; D16 L2-T12 = 14,5387 ans ; D17 dernière année publiée de la fixture 2026, prix daté après `t1` ramené à `t1` ; D18 `convention_classe = centree` : moyenne des deux classes centrées qui encadrent ; D19 `ecorce = sous_ecorce` : `indicatif` ; D20 citations NAI (FAO) et SEEA (§ 5.355, § 5.359-5.360 du projet d'octobre 2011, numérotation de 2012 non vérifiée) ; D21 tarif calculé au diamètre de chaque arbre.
* **D51 — volume par le tarif (reprise 1 de la mission 234, 2026-12-12).** `v(c + 5) = volume observé par tige de la classe c × v_tarif(c + 5) / v_tarif(c)` : le tarif à une entrée ne donne que le **rapport**, aux deux modes, à la classe comme à l'arbre (rapport au diamètre de chaque arbre, D21). C'est la lecture qui reproduit les chiffres de la spec (L2-T30 = 1 570,2857). `spec-lot2.md` § 4.1 l'écrit désormais ; livré par la mission 236 (`R/vr_tarif.R`).
* **D52 — gradient de prix négatif (même date).** D14 (composition négative **gardée**, drapeau `gradient_prix_negatif`) l'emporte sur la ligne « gradient négatif → `NA` » de D2 ; L2-T29 suit déjà D14. `spec-lot2.md` § 11 corrigé.
* **Rectificatif de C.3** : C.3 dit encore « décomposition prix / volume » ; lire **« effet de composition / effet de volume »** (D5). Le lot 1 n'est pas modifié par cette ligne.

### C.5 — 2026-12-12 : lot 3 (mission 235)

Le lot 3 « Risque » (capital exposé, λ calé sur l'IFN puis sur les sinistres, règle `δ/Vc > r + λ(1 − s)` en fourchette, poste `pertes` scindé en pertes naturelles et catastrophiques, temps de rotation de référence et net du risque) est spécifié dans `spec-lot3.md` (révision 1, brouillon, aucun code). Il amende le contrat des flux (`sinistres.csv`, version 1.1, additif) et le lot 2 (`production_valeur()` réintègre les pertes catastrophiques constatées à la croissance). Il n'amende pas le corps de cette spec ; le terme `pertes` du § 4.4, `NA` au lot 1, est renseigné par le lot 3.

* **C.5, reprise 1 (mission 235, 2026-12-12)** : `spec-lot3.md` révision 2 après critique du contradicteur ; décisions **D22 à D37** de l'orchestrateur (délégation de Pascal du 2026-12-12), détail dans `spec-lot3.md` § 12 : D22 λ = `p_max`, `d = part_perdue × (1 − R/100)`, `perte_si_sinistre` (« capital exposé » abandonné) ; D23 calage sommier par événement, UGF-année, période du descripteur, crédibilité de Bühlmann ; D24 δ retiré de ses pertes selon son mode ; D25 calage IFN par multiplicateur, sans plancher ; D26 table de mortalité à trancher par l'`acquereur`, contrôle 0,5 %/an ; D27 tempête sur DFDE, repli chablis IFN ; D28 chiffres et renvois corrigés ; D29 indemnité d'assurance ; D30 temps de rotation de référence en valeur seulement avec table et mercuriale classe × qualité, mesuré dès que δ existe ; D31 `exceptionnel` ; D32 classe au début d'intervalle ; D33 `ecorce = sur_ecorce` ; D34 UGF mélangée ; D35 contrat `sinistres.csv` (`ug_uuid`, `corrige_id`, `mode_vente`) ; D36 copie du brief de rotation non touchée ; D37 références statistiques, dénominateurs, Q10.

* **C.5, reprise 2 (mission 235, 2026-12-12)** : `spec-lot3.md` révision 3 après contre-critique ; décisions **D38 à D50** (`spec-lot3.md` § 12). **Rectificatif de C.5** (modèle de C.3) : lire « perte si sinistre » (plus de « capital exposé »), `ℓ = λ × d` avec λ = `p_max` et `d = part_perdue × (1 − R/100)` (plus de « λ(1 − s) »), et la révision 3. **La valeur 245,8990 de D28 (L3-T11) est retirée** (erreur de l'orchestrateur) : 290,8371 avec sinistre, 260,0671 sans fichier. Le lot 3 **amende le lot 2** sur deux points : δ mesuré réintègre les pertes catastrophiques constatées ; le prix par classe est la moyenne des prix par qualité pondérée par les volumes par qualité (D43).

* **C.5, reprise 3 (mission 238, 2026-12-12)** : sources IFN du lot 3 versées dans `spec-lot3.md` (révision 5), décisions **D53 à D58**, sans code : mortalité = `ARBRE` par revisite (`VEGET` / `VEGET5`), pas `BOIS_MORT`, chablis à part ; `m_fond` / `m_cata` = convention de nemeton sur la fenêtre 2015-2017 de la spec 069 (aucune définition IGN) ; IR5 sous écorce par déduction (doc v2.4, p. 9), production légèrement sous-estimée ; DFDE sans licence explicite, contrôle seulement ; assurance 3 à 4 ‰ (2013) en contrôle ; contrôle national en couple valeur et période ; pas de colonne `DEPERIS`, filtre « sains » = `ACCI`, `MORTB`, `LIB`. Mission 1 de l'annexe A du lot 3 faite.
* **C.5, reprise 4 (mission 239, 2026-12-12)** : décisions **D73 et D74** (`spec-lot3.md` § 12), sous la délégation de Pascal, à la relecture des tests d'acceptation : **D73** `temps_rotation_capital()` reçoit `m_fond` par l'argument `mortalite = NULL` (sortie de `ifn_mortalite()`, comme `risque_valeur()` ; `NULL` = mode sans mortalité, `ifn_mortalite_absente`) ; **D74** `corrige_id` de `sinistres.csv` est du même type que `id_sinistre` (texte). `contrat-flux.md` ne décrit pas les colonnes de `sinistres.csv` (réservé au lot 3) : rien à y amender.

### C.6 — 2026-12-12 : lot 4 (mission 237)

Le lot 4 « Scénarios » (`spec-lot4.md`, sans code) ajoute : `k_climat` sur la croissance, test de crise (perte physique et effet des cours séparés), simulation des aléas branchée sur le lot 3 (forêt entière, aléas indépendants, graine rendue), tableau de regret par classe de diamètre (information, pas recommandation), bilan élargi (carbone en euros depuis les volumes du compte d'actifs, biodiversité à côté sans monétisation). **Le lot 1 ne change pas** : aucune monétisation du carbone ni de la biodiversité (§ 212). Décisions **D59 à D68** de l'orchestrateur (délégation de Pascal du 2026-12-12), détail dans `spec-lot4.md` § 12 : D59 simulation sur la sortie du lot 3 ; D60 regret composé par classe ; D61 carbone par les volumes, fraction de `wood_density.csv` ; D62 π sur le bois sain, temporaire ; D63 `k_climat` 0,96 et 0,8 ; D64 un seul seuil (prudence) ; D65 Wilson, quantile type 1, rangs `qbinom` ; D66 biodiversité en deux groupes ; D67 trois prix du carbone, flux seul ; D68 mineurs.

**Révision 3 (reprise 2, contre-critique : 0 bloquant, 4 majeurs, 6 mineurs)** : décisions **D69 à D72**. D69 : le calage `k = 0,5` ne porte que sur la tempête (L4-T10 (e) : perte 779,103, `sd = 4 486,7`, gain 960,90 simulé, 960 en additif du lot 3). D70 : le taux de Poisson devient `lambda_poisson` (`= −ln(1 − p_max)`), « λ = `p_max` » reste le symbole du lot 3 ; les multiplicateurs portent sur le taux, `P' = 1 − (1 − p)^m` (L4-T17 : 0,0100505 / 0,0396, sans écrêtage). D71 : carbone, `ΔC = NA` avec un seul inventaire (`second_inventaire_absent`), le ΔC observé ne retire aucun sinistre, le carbone d'un sinistre n'est rendu que par `test_de_crise()`, infradensité en g/cm³ = t/m³. D72 : prix du carbone, deux éditions écrites (Quinet 2019 : 54 → 250 → 500 → 775 €₂₀₁₈ ; mars 2025 : 256 €₂₀₂₃ en 2025, +3,2 %/an), édition en vigueur à établir par l'`acquereur`, le yml porte l'édition et l'unité d'euros. Mineurs : m1 vente après la crise datée `a` (L4-T18 recalculé : recolter_PB 1 783,02, recolter_GB 2 517,77, recolter_tout 1 569,42 ; regrets maximaux 626,37 / 1 970,36 / 213,60 / 1 487,62 ; minimax `recolter_GB`) ; m2 `perte_instantanee` dans `controle` ; m3 L4-T10 valeur simulée et valeur du lot 3 ; m4 `δ_mes = 90 €/ha/an` ; m5 B5 dans « sensibles à la gestion ».

**Révision 4 (mission 242, 2026-12-12, sans code)** : sources de l'`acquereur` (annexe A, points 1 et 2) versées dans `spec-lot4.md` ; décisions **D75 à D77**, sous la délégation de Pascal. **D75** : prix du carbone, défaut = édition de mars 2025 (en vigueur ; 256 €₂₀₂₃ en 2025, +3,2 %/an, points publiés 300 / 563 / 771,3, constante après 2060) ; édition 2019 en alternative ; argument de « prudence » retiré (279 contre 300 €₂₀₂₃, −7 %) ; **écart signalé** : la tolérance de 0,1 % ne tient pas à 2030 (299,67 contre 300 : 0,111 %), 0,15 % posé en attendant l'accord. **D76** : π par groupe (épicéa 0,22, sapin 0,10 sourcés ; hêtre 0,27, chêne 0,30, autres résineux 0,17 provisoires) ; π scalaire 0,30 provisoire (haut de 0,07 à 0,32 sur bois sain) ; « −25 à −40 % » de 1999 = prix moyens, pas bois sain ; `duree_pi` 3 ans, sensibilité 2 et 6. **D77** : deux communiqués IGN (même inventaire), 81 tC/ha « branches et racines comprises » relu, 45 % de l'écosystème dans `reservoirs_exclus`, fraction 0,47 `source_secondaire`, BEF 1,30 provisoire, annexes B et C. Tests recalculés par script : L4-T21 réécrit (2030 : 250 → 299,6667 ; 2025, édition 2019 : 168,3333 inchangé ; 2045, 2019 : 637,5 en lecture linéaire → 622,4950) ; L4-T3, L4-T18 inchangés (π injecté) ; L4-T4 et L4-T20 complétés (355 ; 0,7222 ; 27 456).

**Révision 5 (mission 243, reprise 1, 2026-12-12)** : décision **D79**, sous la délégation de Pascal : le schéma de `vr_scenarios_parametres.yml` suit les noms du § 9 de `spec-lot4.md` (`k_climat`, `k_climat_tendance`, `k_climat_degrade`, `pi_crise`, `pi_par_groupe`, `plage_pi_observee`, `plage_pi_1999_prix_moyen`, `duree_pi_ans`, `annee_crise`, `n_tirages`, `graine`, `horizon_rotation_ans`, `seuil_prudence`, `quantiles`, `tranche_ans`, `borne_queue`, `part_recoltee_mixte`, `crise_avant_vente`, `prix_carbone`) ; l'annexe C de `spec-lot4.md` est alignée (elle portait `pi_defaut`, `duree_pi_annees`, `k_climat.tendance_observee`) ; L4-T23 n'accepte plus qu'un schéma. Aucun chiffre ne change.
