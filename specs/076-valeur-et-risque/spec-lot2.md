# Spec 076 — Onglet « Valeur & risque », lot 2 : production de valeur

* **Statut** : brouillon, révision 1 (mission 229, 2026-12-12). Aucun code. À critiquer par le `contradicteur`, puis les questions du § 11 sont tranchées par l'orchestrateur sous délégation de Pascal (elles ne le sont **pas** ici).
* **Source** : brief `nemetonplateforme/pilotage/briefs/brief-nemetonplateforme-onglet-economique.md`, § 3 (formules de Max Bruciamacchie), § 8 (vue « Production »), § 10 et **§ 11 bis** (décisions du 2026-12-05, citées « décision N ») ; spec du lot 1 `spec.md` (§ 11 « Lots suivants »).
* **Compagnons** : `spec.md` (lot 1, dont l'annexe C l'emporte sur son corps), `contrat-flux.md` (contrat 1.0), `briefs/brief-entrant-rotation-capital-simulation.md` (lots 3 et 4, **non intégré** ici ; § 9 dit ce que le lot 2 lui fournit).
* **Portée** : δ (production de valeur par an), décomposition part prix / part volume, taux de fonctionnement, taux de prélèvement. Hors portée : risque λ et règle `δ/Vc > r + λ(1 − s)` (lot 3), scénarios, simulation, bilan élargi (lot 4), temps de rotation.

## 1. Besoin

Le lot 1 dit **combien le capital a varié** (comptes d'actifs, SEEA) et **ce que la gestion a rapporté**. Il ne dit pas **ce que la forêt produit** : la variation du capital mélange la croissance, les prélèvements et les pertes ; la croissance « résiduelle » du lot 1 (`spec.md` § 4.4) contient les pertes non mesurées et n'est pas δ. Le propriétaire veut savoir :

1. combien de valeur ses arbres gagnent par an (δ, €/ha/an) ;
2. d'où vient ce gain : de la **matière** qui s'ajoute (volume) ou du **passage à des bois plus chers** (prix du mètre cube qui monte avec le diamètre) ;
3. à quel **taux** son capital fonctionne (δ / Vc), à comparer au taux r du lot 1 ;
4. s'il **capitalise ou décapitalise** (volume prélevé / accroissement).

## 2. Ce qui existe

Lecture du 2026-12-12 sur `origin/main` (64915e5 + fusion du brief entrant, 7f05732).

| Élément | Où | Rôle pour le lot 2 |
|---|---|---|
| `bilan_valeur_risque()` | `R/vr_bilan.R:256` | Lot 1 livré. Rend `capital` (`vc_t0_eur`, `vc_t1_eur`, `par_classe`), `comptes_actifs` (`ouverture`, `croissance` résiduelle, `prelevements`, `pertes`, `reevaluation`, `cloture`), `fourchette`, `prix`, `taux`, `deflateur`, `statut`, `par_ugf` |
| `.vr_capital()` | `R/vr_capital.R:68` | Capital à l'arbre (plein) ou à la classe (échantillon), classes de 5 cm (`.vr_capital_classe_prix`, `:10`) |
| `.vr_grille_prix()` | `R/vr_prix.R:168` | Prix à trois niveaux (saisie, ventes réelles, référence publique) ; **la saisie accepte déjà `classe_diametre_cm`** (`:182-183`) ; l'ONF est par classe, FFB par essence |
| `.vr_variation_capital()` | `R/vr_variation.R:56` | Compte d'actifs ; la croissance est le terme résiduel (`spec.md` § 4.4) ; les prélèvements n'y sont portés qu'**en valeur** |
| `.vr_fourchette_appariee()` | `R/vr_fourchette.R:115` | Intervalle à 95 % de `variation_capital` (Cochran 1977), `t0` et `t1` indépendants |
| `.vr_taux()` | `R/vr_bilan.R:18` | Taux r utilisé et sa source |
| Colonne `qualite` du tableau d'inventaire | `spec.md` § 7, dernière ligne | « réservé lot 2 » : voir § 6 |
| `indicateur_p4_rendement_net()` | `R/indicateur_p4_rendement_net.R:134` | `p4_gain_valeur` et `p4_rendement_brut` |
| `.p4_capital_gain()` | `R/indicateur_p4_rendement_net.R:264` | Gain de P4 = `P2 × prix` (accroissement en volume × un prix par essence) ; **pas de passage de classe** hors NDP 3 (spec 072 § 4) |
| `ifn_production_ser()`, `ifn_production_reference()` | `R/ifn_production.R` (spec 054) | Production en m³ par SER et groupe, **pas** d'accroissement en diamètre par essence et classe (brief entrant § 3, manque n° 1) |

Constat : le lot 1 ne porte **ni le volume prélevé** (seulement sa valeur), **ni l'accroissement en diamètre**, **ni le gradient prix/volume** entre classes.

## 3. Trois grandeurs à ne pas confondre

Pour que la règle du lot 1 (« variation du capital à prix constants, effet des cours à part », `spec.md` § 4.4, brief § 10) reste vraie, le lot 2 distingue :

| Grandeur | Définition | Où elle est |
|---|---|---|
| **Part volume** de δ | gain de valeur dû à la matière ajoutée, prix de la grille **constants** | dans δ |
| **Part prix** de δ | gain de valeur dû au passage à une classe de diamètre mieux payée (le prix du m³ monte avec le diamètre), grille **constante** : c'est un effet de **qualité / structure**, pas un effet des cours | dans δ |
| **Effet des cours** | variation de la valeur due au changement de la grille entre `t0` et `t1` | **hors δ** : `reevaluation` du lot 1, rendue à côté (§ 5.4) |

« Prix » dans « part prix » ne veut donc **jamais** dire « le marché a monté ». Les libellés de l'onglet le disent (§ 8).

## 4. Définitions et formules

Notations : `S` surface des UGF présentes aux deux inventaires (ha) ; `D` durée en années (`duree_ans`, `spec.md` § 4.2) ; classes de 5 cm, `h = 5` cm, borne inférieure incluse (C6) ; `e` essence ; `c` classe ; `N` nombre de tiges ; `v(e,c)` volume moyen d'une tige de la classe (m³) = Σ `volume_m3` / Σ `nb_tiges` de l'inventaire ; `Pu(e,c)` prix de la grille (€/m³, euros de `t1`, une seule grille, `spec.md` § 4.3) ; `Vc_tige = Pu × v`. Toutes les valeurs sont en **euros de l'année de `t1`**.

### 4.1 δ « de référence » (un inventaire + accroissement en diamètre)

Formule du brief § 3, en différences finies et **en logarithmes**, pour que la décomposition soit exacte :

```
g(e,c)   accroissement en diamètre, cm/an, fourni par l'appelant (§ 5.1)
δ(e,c)   = N × Vc_tige(e,c) × g(e,c) / h × [ ln Pu(e,c') / Pu(e,c)  +  ln v(e,c') / v(e,c) ]
part_prix(e,c)   = N × Vc_tige × g / h × ln( Pu(c') / Pu(c) )
part_volume(e,c) = N × Vc_tige × g / h × ln( v(c')  / v(c)  )
δ = Σ_e Σ_c δ(e,c) / S                         (€/ha/an)
```

* `c'` = classe suivante de la même essence **présente dans l'inventaire** ; à défaut (dernière classe), **différence arrière** : `c'` et `c` prennent les valeurs `(c−1, c)`. Une essence à classe unique n'a pas de gradient : ses valeurs sont `NA` (jamais zéro), la classe est listée dans `classes_sans_gradient`.
* `δ = part_prix + part_volume` **exactement** (somme de logarithmes) : pas de terme croisé.
* Accroissement **en volume** associé : `δv(e,c) = N × v × g / h × ln( v(c') / v(c) )` (m³/an), `m³/ha/an` après division par `S`. Il sert au taux de prélèvement (§ 4.4).
* **Limite documentée** : pas de recrutement (arbres qui franchissent le seuil de précomptage) ; le δ de référence est donc une borne basse de ce que fait une forêt jeune ou claire. Il contient la croissance des seuls arbres **vivants et sains** si la table d'accroissement le dit (brief entrant § 5.1) : borne haute côté vigueur. Les deux limites sont dites dans le statut.

### 4.2 δ « mesuré » (deux inventaires)

Pas de suivi d'arbre dans le tableau d'inventaire (il n'y a pas d'identifiant de tige) ; on ne peut donc pas lire `g` par arbre. δ mesuré vient des **comptes d'actifs du lot 1** :

```
croissance_valeur  = Vc_t1 − Vc_t0 + prélèvements_valeur          (euros de t1, prix constants)
croissance_volume  = V_t1  − V_t0  + prélèvements_volume          (m³)
δ_mesuré           = croissance_valeur / S / D                    (€/ha/an)
```

* `croissance_valeur` **est** le terme `croissance` du lot 1 quand `pertes = NA` (c'est le cas tant que le lot 3 n'a pas de sinistres constatés) : δ mesuré est donc un accroissement **net des pertes non observées**, dit à l'affichage. Quand le lot 3 renseignera `pertes`, `croissance` les ajoutera (`croissance = clôture − ouverture + prélèvements + pertes − réévaluation`, § 4.4 du lot 1) et δ mesuré montera d'autant : le sens de δ mesuré ne change pas, sa précision augmente.
* **Décomposition** (par essence, puis somme) : `p̄0 = Vc_t0 / V_t0` (prix moyen du m³ à l'ouverture, grille de `t1`) ;
  `part_volume = p̄0 × croissance_volume / S / D` ; `part_prix = δ_mesuré − part_volume`.
  Lecture : la part volume valorise la matière ajoutée **au prix moyen de départ** ; la part prix est le surplus dû à la montée de la valeur unitaire du stock (passage à des classes plus chères). Aucun cours n'y entre (grille unique).
* `V_t0 = 0` pour une essence (apparition) : `p̄0` indéfini → la part prix de cette essence est `NA`, sa croissance est mise en part volume au prix moyen de `t1`, avertissement `nemeton_vr_prod_essence_nouvelle`.
* Les prélèvements en valeur sont ceux du lot 1 (lots × prix de la grille, affouage et lots non exploités compris, `spec.md` § 4.4, 4.5, 4.7, annexe C.2). **Le lot 2 ajoute leur volume** (m³) aux comptes d'actifs (§ 5.3).

### 4.3 Taux de fonctionnement

```
taux_fonctionnement = δ / Vc            (par an, sans unité)
```

* Dénominateur : `Vc_t0` (capital d'ouverture) en mode mesuré ; `Vc_t1` (le seul inventaire) en mode référence (question Q3).
* Rendu **à côté du taux r** (lot 1, `taux$valeur`, `taux$source`) avec l'écart `taux_fonctionnement − r`. Cet écart est **brut du risque** ; la règle `δ/Vc > r + λ(1 − s)` est celle du lot 3 et n'est pas appliquée ici.
* Vocabulaire : « taux de fonctionnement du capital », pas « rendement » (réservé à P4 `p4_rendement_brut`).

### 4.4 Taux de prélèvement

```
taux_prelevement_volume = prélèvements_volume / croissance_volume
taux_prelevement_valeur = prélèvements_valeur / croissance_valeur
```

* `< 1` : le stock augmente (capitalisation) ; `= 1` : stable ; `> 1` : décapitalisation. Lecture au sens du brief § 8 ; aucun seuil d'alerte n'est codé.
* `croissance ≤ 0` ou `NA` : taux `NA`, statut `croissance_nulle_ou_negative`, jamais `Inf` ni zéro (Q9).
* Mode référence : `croissance_volume = δv × S × D'` avec `D'` = durée entre la date de l'inventaire et `date_calcul` ; prélèvements = ceux de la fenêtre `]date_inventaire, date_calcul]` (comme `solde_tresorerie_eur` au lot 1). Sans `date_calcul` : `NA`.
* Les volumes prélevés sont ceux du lot 1 : lots dont `date_exploitation` ∈ `]t0, t1]` (annexe C.2), volume délivré en affouage, lots vendus non exploités retirés à `t1`. Les ventes sans lot n'ont pas de volume exploité connu : elles ne comptent **pas** dans le volume (avertissement `nemeton_vr_prod_vente_sans_volume`), `taux_prelevement_volume` est alors `indicatif`.

## 5. Entrées, sorties, fonctions

### 5.1 Fonction proposée : `production_valeur()` (nom non figé, Q6)

```r
production_valeur(inventaire_t1, inventaire_t0 = NULL, flux = NULL,
                  accroissement_diametre = NULL, date_calcul = NULL,
                  prix = NULL, prix_t0 = NULL, deflateur = NULL,
                  taux_proprietaire = NULL, statut_foret = NULL)
```

* Mêmes arguments et mêmes validations que `bilan_valeur_risque()` (le lot 2 **réutilise** `.vr_bilan` et ses internes, il ne les duplique pas) ; **un seul argument nouveau** :
* `accroissement_diametre` : `data.frame(essence, classe_diametre_cm, accroissement_cm_an)` (+ colonnes facultatives `source`, `n_arbres`). **Aucune valeur par défaut** : sans table, pas de mode référence. Une essence ou une classe absente de la table → `NA` pour cette classe, avertissement `nemeton_vr_prod_accroissement_absent`. Valeur négative ou non finie : erreur `nemeton_vr_prod_accroissement_invalide`. La table produite à partir de l'IFN (brief entrant § 5.1) arrive au lot 3 ; elle se branche ici sans changer la fonction (Q4).
* `bilan_valeur_risque()` **ne change pas** (T16 : tests du lot 1 verts). La fonction du lot 2 est **ajoutée** (règle du dépôt : fonctions seulement ajoutées).
* Choix du mode : deux inventaires → `mesure` ; un inventaire + table → `reference` ; deux inventaires **et** table → `mesure` en principal et `reference` rendu à côté avec l'écart (la forêt pousse-t-elle mieux ou moins bien que sa région ? brief entrant § 4.3) ; un inventaire sans table → `statut = "sans_accroissement"`, δ `NA`, capital rendu.

### 5.2 Valeur de retour (liste)

| Élément | Contenu |
|---|---|
| `statut` | `complet`, `indicatif`, `sans_second_inventaire`, `sans_accroissement`, `croissance_nulle_ou_negative` ; `indicatif_raisons` comme au lot 1 (+ `part_prix_non_mesurable`, `vente_sans_volume`, `deflateur_annee_non_publiee`) ; un résultat `NA` n'est jamais `complet` |
| `mode` | `mesure` ou `reference` |
| `periode` | `t0`, `t1`, `duree_ans` (comme le lot 1) |
| `production` | `delta_eur_ha_an`, `part_prix_eur_ha_an`, `part_volume_eur_ha_an`, `part_prix_pct`, `delta_volume_m3_ha_an`, `croissance_valeur_eur`, `croissance_volume_m3`, `delta_partiel_eur_ha_an` + `essences_sans_prix` (essence sans prix : `delta = NA` comme `Vc` au lot 1, § 4.6) |
| `taux_fonctionnement` | `valeur`, `denominateur` (`vc_t0` / `vc_t1`), `vc_eur_ha`, `taux_r` (lot 1), `source_taux_r`, `ecart` |
| `prelevement` | `volume_m3`, `valeur_eur`, `taux_volume`, `taux_valeur`, `lecture` (`capitalisation` / `stable` / `decapitalisation` / `NA`) |
| `effet_des_cours` | `reevaluation_eur`, `reevaluation_eur_ha_an` (`NA` sans `prix_t0`, étiquette « non mesurée »), **jamais dans δ** |
| `fourchette` | `delta_eur_ha_an` = `c(bas, haut)` à 95 % (mode mesuré, échantillonnage seul) ; `NULL` sinon (§ 5.5) |
| `par_ugf` | `id_ugf`, `surface_ugf_ha`, `delta_eur_ha_an`, `taux_fonctionnement`, `taux_prelevement_volume` |
| `par_classe` | `id_ugf`, `essence`, `classe_diametre_cm`, `niveau` (`arbre`/`classe`), `vc_eur`, `delta_eur`, `part_prix_eur`, `part_volume_eur`, `delta_volume_m3`, `gradient` (`avant`/`arriere`/`NA`) |
| `reference` | (si les deux modes) mêmes éléments en mode référence + `ecart_reference_mesure_eur_ha_an` |
| `capital`, `taux`, `prix`, `deflateur`, `ugf_exclues` | repris du lot 1, pour l'affichage sans second appel |

### 5.3 Changement additif au lot 1 : volumes dans les comptes d'actifs

`comptes_actifs` gagne **`prelevements_m3`** et **`croissance_m3`** (les volumes dont le lot 1 ne porte aujourd'hui que la valeur). Ajout d'éléments seulement ; aucun champ existant ne change de valeur (T16, T33 inchangés). Mission `nemeton` distincte (annexe A).

### 5.4 Effet des cours

`reevaluation` (lot 1) est rendue dans `effet_des_cours` pour que la réconciliation soit lisible : `Vc_t0 + δ×S×D − prélèvements − pertes + réévaluation = Vc_t1` (T33 du lot 1, repris par L2-T9).

### 5.5 Échantillonnage et fourchette

* Mode mesuré : l'intervalle de `δ` est celui de `variation_capital` (lot 1, annexe C.2) **décalé des prélèvements** (exacts, issus du sommier) puis divisé par `S × D` : `[ (VC_bas + P) / (S·D) ; (VC_haut + P) / (S·D) ]`. Même hypothèse d'indépendance `t0`/`t1` (C9).
* Les parts prix et volume n'ont **pas** d'intervalle au lot 2 (`NULL`, dit à l'affichage) ; ni le mode référence (l'incertitude de `g` viendra avec la table IFN, Fay-Herriot, lot 3).
* Plan inconnu ou `n < 2` placettes : `indicatif`, pas d'intervalle (comme le lot 1).
* En **inventaire par échantillonnage**, le calcul est **à la classe** (décision 8) : `v(e,c)` vient des placettes, `N` est estimé par l'estimateur du lot 1 (`S × moyenne pondérée`). En **plein**, il est **à l'arbre** regroupé à la classe (`niveau = "arbre"` / `"classe"` rendu comme au lot 1).

## 6. Contrat des flux et colonne `qualite`

* **Contrat des flux : aucun changement nécessaire.** δ utilise l'inventaire (fourni par l'appelant), la grille de prix (lot 1), les lots `prelevements.csv` (déjà au contrat) et le volume délivré en affouage. `contrat_version` reste `1.0`.
* **Recommandation facultative** pour `sommieR` (mission 12 existante, § 13 du lot 1) : renseigner `classe_diametre_cm` sur les lots. Sans elle, un lot sans classe est valorisé selon la règle de l'annexe C.2 (prix unique si toutes les classes de l'essence ont le même prix, sinon moyenne pondérée par le volume d'inventaire, `nemeton_vr_prix_moyen_toutes_classes`) : la part prix des prélèvements est alors approchée. Ce n'est pas bloquant.
* **`qualite` (colonne d'inventaire « réservé lot 2 ») : elle ne sert pas au lot 2.** Raison : aucune grille de prix par qualité n'existe (brief § 7 : « le détail par classe de diamètre et qualité reste à trouver » ; `p4_prix_reference()` n'a ni qualité ni classe pour FFB). Y brancher une qualité reviendrait à inventer des écarts de prix. La colonne reste **facultative et ignorée** (avertissement `nemeton_vr_qualite_ignoree` si présente et non vide) ; elle est **re-réservée** au jour où une grille par qualité sera sourcée par écrit (niveau « bonne » du brief § 9). Question Q5.
* **`sinistres.csv`** reste réservé au lot 3 ; il n'est pas lu ici (avertissement du lot 1 inchangé).

## 7. Cas limites

| Cas | Comportement |
|---|---|
| Un seul inventaire, sans table `accroissement_diametre` | `statut = sans_accroissement`, δ `NA`, capital rendu (jamais d'accroissement inventé) |
| Un seul inventaire, avec table | mode `reference` ; prélèvements sur `]date_inventaire, date_calcul]`, `NA` sans `date_calcul` |
| Deux inventaires de **seuils de précomptage différents** (diamètre minimum de la table `t0` ≠ `t1`) | δ mesuré calculé mais `indicatif`, raison `precomptage_different`, avertissement `nemeton_vr_prod_precomptage` (le recrutement serait faux) |
| Inventaire en plein à `t0`, par échantillonnage à `t1` (ou l'inverse) | calcul à la classe ; fourchette de l'inventaire échantillonné seule (lot 1, T27) |
| Prix manquant pour une essence | `delta = NA` (jamais zéro), `delta_partiel_eur_ha_an` + `essences_sans_prix` ; au bilan comme au lot 1, `NA` de la variation du capital entraîne `NA` de δ mesuré |
| Grille de prix **uniforme entre classes** (FFB : un prix par essence) | `Pu(c') = Pu(c)` : `part_prix` est `NA` (la grille ne distingue pas les classes, ce n'est **pas** « zéro »), `δ = part_volume` (borne basse), statut `indicatif`, raison `part_prix_non_mesurable`, avertissement `nemeton_vr_prix_moyen_toutes_classes` du lot 1 |
| Années non couvertes par l'IPC | comme le lot 1 : année ramenée à la dernière publiée, `indicatif`, raison `deflateur_annee_non_publiee`, `nemeton_vr_deflateur_annee_non_publiee` ; année antérieure à la série = erreur `nemeton_vr_deflateur_manquant` |
| `t1 ≤ t0`, taux propriétaire hors [0 ; 0,20], UGF d'un seul côté | erreurs et avertissements du lot 1, inchangés (`nemeton_vr_periode_invalide`, `nemeton_vr_taux_invalide`, `nemeton_vr_surface_changee`) |
| `croissance_volume ≤ 0` | taux de prélèvement `NA`, `croissance_nulle_ou_negative` |
| `Vc` d'ouverture nul | taux de fonctionnement `NA`, pas de division par zéro |
| Classe sans voisine | `gradient = NA`, classe exclue de δ de référence, listée (`classes_sans_gradient`) |
| Vente `bois_sur_pied` récente sans lot | volume inconnu : `indicatif` (§ 4.4) |
| `tiers`, `sinistres.csv`, `qualite` | ignorés avec avertissement, jamais conservés (T29 du lot 1) |

## 8. Affichage attendu dans l'onglet (pour le brief vers `nemetonshiny`)

Vue « Production de valeur » de l'onglet « Valeur & risque » (brief § 8 ; tout texte par `i18n$t()`, aucune logique métier dans les modules `mod_*.R`) :

1. **δ** en €/ha/an, étiqueté **« mesuré »** (deux inventaires) ou **« de référence »** (un inventaire + table, avec sa source), accompagné du statut (`indicatif` visible), de la fourchette quand elle existe, et de la phrase « net des pertes non observées » tant que `pertes = NA`.
2. **Part prix / part volume** : une barre empilée ; libellés « part de la matière ajoutée » et « part du passage à des bois mieux payés (hors évolution des cours) » ; quand `part_prix_non_mesurable`, afficher « non mesurable avec une grille de prix sans classe de diamètre », pas 0 %.
3. **Taux de fonctionnement** à côté du **taux r utilisé et de sa source** (`vocation` / `proprietaire`), avec l'écart ; mention « avant prise en compte du risque (lot suivant) ».
4. **Taux de prélèvement** : volume et valeur, jauge avec repère à 100 % ; lecture en mots (« le stock augmente / est stable / diminue »). Aucun seuil de couleur codé en dur côté app.
5. **Effet des cours** affiché à part, étiqueté « non mesuré » sans `prix_t0`.
6. Tableau par essence × classe (`par_classe`) et par UGF ; niveau `arbre`/`classe` rappelé.
7. Sans second inventaire **et** sans table : la vue n'affiche que le capital du lot 1 et le message « production non calculable » ; **jamais de δ inventé**. Sans sommier : δ et parts restent affichés (ils ne dépendent pas des flux) ; seuls le taux de prélèvement mesuré et l'effet des cours dépendent du sommier / des prix de `t0`.
8. Référence au P4 : δ de ce lot ne remplace pas `p4_gain_valeur` ; l'écart de définition est expliqué dans une infobulle (Q7).

## 9. Ce que le lot 2 fournit déjà aux lots 3 et 4 (brief entrant « rotation du capital »)

Le brief entrant (temps de rotation de référence, net du risque, simulé) a besoin, **au lot 2** :

* d'un **accroissement en valeur** (`delta_eur_ha_an`) et en volume (`delta_volume_m3_ha_an`) par UGF et par classe : fournis (`par_ugf`, `par_classe`) ;
* du **capital par UGF** (`vc_eur_ha`) : fourni, repris du lot 1 ;
* du **taux de fonctionnement** : `1 / taux_fonctionnement` **est** le temps de rotation brut en valeur (brief entrant § 4.2) ; le lot 2 **ne le nomme ni ne l'expose** (pas de nouvel indicateur), il garantit seulement l'égalité par un test (L2-T12) ;
* de la **table d'accroissement par essence et classe** (brief entrant § 5.1) : le lot 2 en fixe le **format d'entrée** (§ 5.1) ; sa production depuis l'IFN reste au lot 3 (Q4).

Le **taux de prélèvement de référence IFN** (`ifn_taux_prelevement()`) n'est pas utilisé au lot 2 ; il servira de repère de comparaison au lot 3.

## 10. Tests d'acceptation chiffrés

Fixtures synthétiques (modèle : `tests/testthat/fixtures/valeur_risque/outils.R`, mission 166). Elles **étendent** la forêt fictive de la mission 166 : mêmes `VR_T0 = 2020-01-01`, `VR_T1 = 2025-01-01`, `D = 1827 / 365,25 = 5,002053…` an, essence `CHSE`, UGF `U1` (10 ha) et `U2` (20 ha), déflateur plat, `statut_foret = "privee"` non utilisé (prix saisis) ; **ajout** de deux classes de diamètre (40 et 45 cm) avec un volume par tige propre à chaque classe et un prix saisi par classe (`prix` avec colonne `classe_diametre_cm`, déjà admise par `.vr_grille_prix()`). Valeurs arrondies à 1e-6 relatif sauf mention ; chiffres recalculés à la main puis vérifiés (script Python de contrôle).

**Forêt L2-A** (UGF `U1`, 10 ha, plein) : prix saisis `CHSE` 40 cm = 70 €/m³, 45 cm = 90 €/m³.

| | classe 40 cm | classe 45 cm |
|---|---|---|
| volume par tige `v` | 1,0 m³ | 1,4 m³ |
| `Pu` | 70 | 90 |
| `Vc_tige = Pu × v` | 70 € | 126 € |
| inventaire `t1` | 300 tiges | 100 tiges |
| inventaire `t0` | 280 tiges | 60 tiges |

Capital : `Vc_t1 = 300×70 + 100×126 = 33 600 €` (3 360 €/ha) ; `Vc_t0 = 280×70 + 60×126 = 27 160 €` (2 716 €/ha) ; volumes `V_t1 = 440 m³`, `V_t0 = 364 m³`.

| N° | Cas | Attendu |
|---|---|---|
| L2-T1 | **δ de référence**, un inventaire `t1`, `g(40) = 0,4`, `g(45) = 0,3` cm/an (table fournie) | `ln(90/70) = 0,2513144…`, `ln(1,4) = 0,3364722…`. Classe 40 : coefficient `300×70×0,4/5 = 1 680` → part prix **422,2082 €/an**, part volume **565,2734 €/an**. Classe 45 (différence arrière) : `100×126×0,3/5 = 756` → part prix **189,9937**, part volume **254,3730**. Totaux : part prix **612,2019 €/an**, part volume **819,6464**, **δ = 1 431,8483 €/an = 143,18483 €/ha/an** ; `δ = part_prix + part_volume` à 1e-9 ; `part_prix_pct = 42,756 %` |
| L2-T2 | Taux de fonctionnement de L2-T1 | `δ / Vc_t1 = 1 431,8483 / 33 600 = 0,0426145` (4,26 %/an) ; dénominateur `vc_t1` ; `ecart` = 0,0426145 − taux r rendu (`taux_proprietaire = 0,025` → écart **0,0176145**, source `proprietaire`) |
| L2-T3 | Accroissement en volume de référence | `300×1,0×0,08×0,3364722 + 100×1,4×0,06×0,3364722 = 8,0753 + 2,8264 = 10,9017 m³/an` = **1,09017 m³/ha/an** |
| L2-T4 | Taux de prélèvement de référence : `date_calcul = 2030-01-01` (`D' = 5,002053`), un lot de 25 m³ exploité en 2027 | `croissance_volume = 10,9017 × 5,002053 = 54,5309 m³` ; `taux = 25 / 54,5309 = 0,458456` ; lecture `capitalisation` ; sans `date_calcul` : `NA` |
| L2-T5 | **δ mesuré** (L2-A, deux inventaires), un lot de 30 m³ de la classe 40 exploité le 2022-06-01 (vente `bois_sur_pied` de 2 100 € rattachée, prix 70 €/m³) | `prélèvements_valeur = 2 100 €`, `prélèvements_volume = 30 m³` ; `croissance_valeur = 33 600 − 27 160 + 2 100 = 8 540 €` ; `croissance_volume = 440 − 364 + 30 = 106 m³` ; **δ mesuré = 8 540 / 10 / 5,002053 = 170,7299 €/ha/an** |
| L2-T6 | Décomposition mesurée de L2-T5 | `p̄0 = 27 160 / 364 = 74,61538 €/m³` ; part volume `74,61538 × 106 / 10 / 5,002053 = 158,1197 €/ha/an` ; part prix = `170,7299 − 158,1197 = 12,6102 €/ha/an` (7,39 %) ; somme exacte à 1e-9 |
| L2-T7 | Taux de fonctionnement et de prélèvement mesurés | `δ/Vc_t0 = 8 540 / 27 160 / 5,002053 = 0,0628608` (dénominateur `vc_t0`) ; `taux_volume = 30/106 = 0,283019` ; `taux_valeur = 2 100/8 540 = 0,245902` ; lecture `capitalisation` |
| L2-T8 | **Décapitalisation** : `t0` de L2-A ; `t1` = 250 tiges (40 cm) et 60 tiges (45 cm) ; un lot de 60 m³ de la classe 40 exploité en période | `V_t1 = 334 m³`, `Vc_t1 = 25 060 €` ; `croissance_volume = 334 − 364 + 60 = 30 m³` ; `taux_volume = 60/30 = 2` ; `croissance_valeur = 25 060 − 27 160 + 4 200 = 2 100 €` ; `taux_valeur = 4 200/2 100 = 2` ; lecture `decapitalisation`. Variante : lot de 30 m³ → `croissance = 0` : taux `NA`, statut `croissance_nulle_ou_negative` |
| L2-T9 | Réconciliation avec le lot 1 | `ouverture + δ×S×D − prélèvements − pertes(NA→0) + réévaluation = clôture` à 1e-9 ; `croissance` du lot 1 = `croissance_valeur` du lot 2 ; `prelevements_m3` et `croissance_m3` présents dans `comptes_actifs` (§ 5.3) ; `bilan_valeur_risque()` rend les mêmes valeurs qu'avant (T16) |
| L2-T10 | **Grille uniforme** (prix saisi 80 €/m³ sans classe, forêt L2-A, `g` de L2-T1) | `Pu(c')/Pu(c) = 1` : `part_prix = NA` (pas 0), `δ = part_volume` ; classe 40 : `300×80×1,0×0,08×0,3364722 = 646,0267` ; classe 45 : `100×112×0,06×0,3364722 = 226,1093` ; **δ = 872,1360 €/an = 87,21360 €/ha/an** ; statut `indicatif`, raison `part_prix_non_mesurable`, avertissement `nemeton_vr_prix_moyen_toutes_classes` |
| L2-T11 | **Cohérence avec P4** : prix uniforme 80 €/m³ (L2-T10), `P2` = `δv` de L2-T3 (1,09017 m³/ha/an) | `δ = δv × 80 = 87,2136 €/ha/an` ; `p4_gain_valeur = P2 × prix` donne le même nombre à 1e-9 (le lot 2 ne remplace pas P4) |
| L2-T12 | Temps de rotation brut (lot 3) | `1 / taux_fonctionnement` = `Vc / δ` à 1e-9 sur L2-T2 : `33 600 / 1 431,8483 = 23,4658 ans` (garantie d'interface, pas un indicateur du lot 2) |
| L2-T13 | **Échantillonnage** (UGF `U2`, 20 ha ; `t0` en plein 1 500 tiges de 1 m³ ; `t1` en échantillon, 4 placettes de 1 000 m² de 8, 10, 12, 14 m³, `poids` 5 ha chacune, `CHSE` 80 €/m³, une classe de 40 cm) | `Vc_t1 = 20 × 110 × 80 = 176 000 €` ; `Vc_t0 = 1 500×80 = 120 000 €` ; `croissance = 56 000 €` (aucun prélèvement) ; **δ = 56 000 / 20 / 5,002053 = 559,7701 €/ha/an** ; niveau `classe` ; fourchette à 95 % : demi-largeur `3,182446 × 12,909944 × 20 × 80 = 65 736,33 €` soit `±657,0934 €/ha/an` → `[-97,3232 ; 1 216,8635]` ; `t0` en plein : variance de `t0` nulle |
| L2-T14 | Plan d'échantillonnage inconnu (sans `poids`) | `indicatif`, pas de fourchette (`nemeton_vr_plan_inconnu` du lot 1) |
| L2-T15 | Essence sans prix | `delta = NA`, `delta_partiel_eur_ha_an` rendu avec `essences_sans_prix` ; jamais zéro |
| L2-T16 | Un seul inventaire sans table | `statut = sans_accroissement`, `δ = NA`, `Vc_t1` rendu |
| L2-T17 | Accroissement négatif dans la table | erreur `nemeton_vr_prod_accroissement_invalide` ; classe absente de la table : `NA` + avertissement `nemeton_vr_prod_accroissement_absent` |
| L2-T18 | Classe unique (essence à une seule classe) | `gradient = NA`, `δ de référence = NA` pour cette essence, classe listée dans `classes_sans_gradient` |
| L2-T19 | Euros constants : `deflateur` croissant, prix saisi daté d'avant `t1` | δ en euros de `t1` : prix déflaté par `indice(t1)/indice(année du prix)` ; année non publiée → `indicatif` (comme lot 1, T18) |
| L2-T20 | Effet des cours : `prix_t0` fourni (70 € → 60 € pour la classe 40 à `t0`) / absent | `effet_des_cours$reevaluation_eur` calculée (même valeur que `comptes_actifs$reevaluation`) / `NA` « non mesurée » ; **δ identique dans les deux cas** (les cours n'entrent pas dans δ) |
| L2-T21 | Seuils de précomptage différents entre `t0` et `t1` | `indicatif`, raison `precomptage_different`, avertissement `nemeton_vr_prod_precomptage` |
| L2-T22 | Colonne `qualite` renseignée | ignorée, δ inchangé, avertissement `nemeton_vr_qualite_ignoree` |
| L2-T23 | Indépendance | `DESCRIPTION` sans `sommieR` ; aucun appel réseau ni base dans les tests (comme T15) |
| L2-T24 | Non-régression | tests P4 et tests du lot 1 (`test-valeur-risque-*.R`) verts ; `INDICATOR_FAMILIES` inchangé |
| L2-T25 | Les deux modes à la fois (deux inventaires + table) | `mode = mesure` ; `reference` rendu ; `ecart_reference_mesure = δ_mesuré − δ_référence` à 1e-9 |

*Note* : les valeurs de L2-T13 supposent l'estimateur du lot 1 (annexe C.2, `S × moyenne pondérée`) ; le `testeur` les recalcule contre la fixture avant de les figer.

## 11. Questions ouvertes (non tranchées : l'orchestrateur tranche sous délégation)

| N° | Question | Recommandation |
|---|---|---|
| Q1 | « Part prix » = gradient du prix du m³ avec le diamètre à grille constante (§ 3), ou aussi l'évolution des cours ? | Gradient seul ; les cours restent à part (`reevaluation`), cohérent avec le lot 1 et le brief § 10. |
| Q2 | Mode mesuré sans identifiant de tige : décomposer par prix moyen d'ouverture (§ 4.2) ou par méthode de passage à la futaie ? | Prix moyen d'ouverture : calculable avec les données actuelles. La méthode de passage exigerait un nombre de tiges par lot (`prelevements.csv` n'a que des volumes) : un changement de contrat (version mineure) à n'ouvrir que si Pascal veut la finesse par classe. |
| Q3 | Dénominateur du taux de fonctionnement : `Vc_t0`, `Vc_t1` ou la moyenne ? | `Vc_t0` en mesuré, `Vc_t1` en référence ; la moyenne ne change l'ordre de grandeur qu'à la marge et complique l'explication. À afficher : le dénominateur utilisé. |
| Q4 | Qui produit la table d'accroissement en diamètre par essence et classe (brief entrant § 5.1) ? | Le lot 2 fixe le format d'entrée ; la production depuis l'IFN (arbres sains, cascade SER, imputation spec 054) est une mission du lot 3. Entre-temps, le mode référence n'est utilisable que si l'appelant fournit une table sourcée. |
| Q5 | Faut-il une grille de prix par qualité pour exploiter `qualite` (niveau « bonne » du brief § 9) ? | Non au lot 2 : aucune source écrite ; colonne ignorée avec avertissement, re-réservée. À rouvrir quand une mercuriale par qualité est sourcée. |
| Q6 | Fonction séparée `production_valeur()` ou champ ajouté à `bilan_valeur_risque()` ? | Fonction séparée : ne touche pas le lot 1 livré, l'app l'appelle en plus ; coût de recalcul négligeable (internes partagés). |
| Q7 | Que faire de l'écart avec `p4_gain_valeur` (P2 × prix, sans passage de classe hors NDP 3) ? | Ne pas modifier P4 (fonction stable, spec 072) ; δ du lot 2 est une grandeur distincte, expliquée dans l'onglet ; L2-T11 prouve l'égalité quand le prix est uniforme. |
| Q8 | Lots sans classe : valorisation de la part prix des prélèvements ? | Appliquer la règle de l'annexe C.2 ; recommander (non exiger) `classe_diametre_cm` à `sommieR`. |
| Q9 | Taux de prélèvement quand la croissance est nulle ou négative ? | `NA` + statut `croissance_nulle_ou_negative`, jamais `Inf`. |
| Q10 | Recrutement en mode référence ? | Ignoré (borne basse) et dit dans le statut ; pas de valeur de recrutement inventée. Le mode mesuré le contient. |
| Q11 | Dernière classe : différence arrière (§ 4.1) ou exclusion ? | Différence arrière, marquée `gradient = arriere` ; l'exclusion sous-estimerait δ des plus gros bois, qui portent l'essentiel de la valeur (brief § 4). |
| Q12 | δ mesuré net des pertes non observées : l'afficher tel quel jusqu'au lot 3 ? | Oui, avec la phrase de mise en garde (§ 8 point 1) ; δ ne sera pas « corrigé » par une valeur de perte inventée. |

## 12. Constantes et sources

Aucune constante nouvelle. Reprises : classes de 5 cm (C6, choix du lot 1), `t` de Student (Cochran 1977, comme le lot 1), IPC (lot 1, fichier daté). Formule de δ : Max Bruciamacchie, cadre présenté pour la futaie irrégulière (diapositive transmise par Pascal le 2026-12-04, brief § 3), formule confirmée le 2026-12-06 (brief entrant § 4.2). **Provisoire et réglable** : le choix des logarithmes et de la différence avant/arrière (discrétisation de la dérivée, § 4.1) est un choix de la mission, réversible ; il se substitue à la formule continue sans changer les unités.

## Annexe A — Découpage proposé du lot 2

Ordre de release (décision 3) : `nemeton`, puis `sommieR` (rien d'obligatoire), puis `nemetonshiny`. Le **testeur écrit d'abord** les tests d'acceptation (L2-T1 à L2-T25), **sans lire le code** qui les implémente, comme au lot 1.

**`nemeton`**
1. *(testeur)* Écrire les tests d'acceptation L2-T1 à L2-T25 et leurs jeux d'essai dans `tests/testthat/fixtures/valeur_risque/`, sans lire l'implémentation, et recalculer à la main la ligne L2-T13.
2. Ajouter `prelevements_m3` et `croissance_m3` aux `comptes_actifs` du lot 1, sans changer un champ existant (L2-T9, L2-T24).
3. Calculer les gradients prix et volume par classe et δ de référence avec sa décomposition exacte (L2-T1, T3, T10, T17, T18).
4. Calculer δ mesuré et sa décomposition par prix moyen d'ouverture, essences nouvelles, essences sans prix (L2-T5, T6, T15, T21).
5. Calculer taux de fonctionnement, taux de prélèvement, effet des cours, statuts, fourchette et mode double, assembler `production_valeur()` (L2-T2, T4, T7, T8, T11 à T14, T16, T19, T20, T22, T25).
6. Documenter à la main (`NAMESPACE`, `man/*.Rd` sans `devtools::document()`), NEWS, PLAN, version, et écrire le brief `nemetonshiny` (§ 8) dans `specs/076-valeur-et-risque/briefs/`.

**`sommieR`**
7. Aucune mission obligatoire. Facultatif : ajouter `classe_diametre_cm` aux lots exportés dans la mission 12 déjà prévue (annexe B du lot 1), sans nouveau poste ni nouveau champ de registre.

**`nemetonshiny`** (en dernier)
8. Ajouter la vue « Production de valeur » à l'onglet « Valeur & risque » : δ avec son étiquette de mode, parts prix et volume, taux de fonctionnement contre taux r, taux de prélèvement, effet des cours à part, tableaux par classe et par UGF, textes par i18n ; passer la table d'accroissement quand elle existera ; ne rien afficher d'inventé sans second inventaire ni table.
