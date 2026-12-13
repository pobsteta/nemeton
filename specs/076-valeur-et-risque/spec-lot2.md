# Spec 076 — Onglet « Valeur & risque », lot 2 : production de valeur

* **Statut** : révision 3 (mission 229, reprise 2, 2026-12-12), après contre-critique du contradicteur (sans bloquant). Aucun code. **Toutes les questions sont tranchées par l'orchestrateur (délégation de Pascal du 2026-12-12)** : décisions D1 à D21, § 11 et `spec.md` annexe C.4. À valider par Pascal avec la porte n° 1 du lot 1.
* **Source** : brief `nemetonplateforme/pilotage/briefs/brief-nemetonplateforme-onglet-economique.md`, § 3, § 8, § 10 et **§ 11 bis** (décisions du 2026-12-05, citées « décision N ») ; spec du lot 1 `spec.md` (§ 11) ; brief `brief-nemeton-controle-afi-psdrf.md` de `nemetonplateforme` (lu le 2026-12-12 : § 4.4 a, § 4.5 e, § 4.7), qui cite `gf_Calculs()` de Max Bruciamacchie.
* **Compagnons** : `spec.md` (lot 1 ; annexes C.1 à C.4), `contrat-flux.md` (1.0), `briefs/brief-entrant-rotation-capital-simulation.md` (lots 3 et 4, **non intégré** ; § 9).
* **Portée** : δ, décomposition, taux de fonctionnement, taux de prélèvement. Hors portée : risque λ et règle `δ/Vc > r + λ(1 − s)` (lot 3), scénarios, simulation, bilan élargi (lot 4), temps de rotation.
* **Préalable bloquant : mission `nemeton` 232**, correction du lot 1 (D1, § 5.4), **avant tout code du lot 2**.

## 1. Besoin

Le lot 1 dit combien le capital a varié et ce que la gestion a rapporté. Il ne dit pas **ce que la forêt produit**. Le propriétaire veut savoir : (1) combien de valeur ses arbres gagnent par an (δ, €/ha/an) ; (2) d'où vient ce gain : de la **matière** qui s'ajoute ou du **passage à des bois mieux payés** ; (3) à quel **taux** son capital fonctionne, à comparer au taux r du lot 1 ; (4) s'il **capitalise ou décapitalise**.

## 2. Ce qui existe

Lecture du 2026-12-12 sur `origin/main` (7f05732).

| Élément | Où | Rôle |
|---|---|---|
| `bilan_valeur_risque()` | `R/vr_bilan.R:256` | Lot 1 livré : `capital`, `comptes_actifs`, `fourchette`, `prix`, `taux`, `deflateur`, `statut`, `par_ugf` |
| `.vr_capital()` | `R/vr_capital.R:68` | Capital à l'arbre (plein) ou à la classe (échantillon), classes de 5 cm (`:10`) |
| `.vr_grille_prix()` | `R/vr_prix.R:168` | Prix à trois niveaux ; la saisie accepte déjà `classe_diametre_cm` (`:182-183`) ; la grille ne couvre aujourd'hui que les classes **présentes dans l'inventaire** (`.vr_prix_classes_inventaire`, `:33`) |
| `.vr_variation_capital()` | `R/vr_variation.R:56` | Comptes d'actifs ; **`R/vr_variation.R:165` : `croissance <- cloture - ouverture + prelevements - reevaluation`** (voir D1 ci-dessous) ; prélèvements en **valeur** seulement |
| `.vr_fourchette_appariee()` | `R/vr_fourchette.R:115` | Intervalle apparié si toutes les placettes se retrouvent ; déplacement > 30 m (`:105`, valeur provisoire, colonnes `x_placette`, `y_placette`) → calcul indépendant |
| `.vr_taux()` | `R/vr_bilan.R:18` | Taux r et sa source |
| Tarif à une entrée | `R/ifn_tarifs.R:89` `volume_tarif_schaeffer(numero, diametre_cm, type)` ; `:329` `ifn_tarif_schaeffer_ser()` (numéro par essence × SER) ; P1 : `R/indicators-productive.R` (méthode `ifn_tarif`) | Volume d'une tige à `D + 5` |
| `indicateur_p4_rendement_net()` | `R/indicateur_p4_rendement_net.R:134` ; `.p4_capital_gain()` `:264` | `p4_gain_valeur = P2 × prix`, sans passage de classe hors NDP 3 |
| `ifn_production_ser()` | `R/ifn_production.R` | Production par SER, pas d'accroissement en diamètre par essence et classe |
| `ifn_taux_prelevement()` | `R/ifn_tables.R` | Prélèvement de référence IFN (tous arbres) |

**Le lot 1 livré est faux sur un point (D1).** Le capital d'ouverture et de clôture est évalué à **une seule grille** (celle de `t1`, `spec.md` § 4.3 et § 4.4) ; la réévaluation `Vc_t1(grille t1) − Vc_t1(grille t0)` n'est donc **pas** dans `clôture − ouverture`. Or `R/vr_variation.R:165` la **retire** quand même de la croissance : elle est comptée deux fois. Sa correction fait l'objet de la mission `nemeton` **232**, avant le code du lot 2 (§ 5.4).

## 3. Trois grandeurs à ne pas confondre

| Grandeur | Définition | Où |
|---|---|---|
| **Effet de volume** | gain de valeur dû à la matière ajoutée | dans δ |
| **Effet de composition (bois mieux payés)** | gain dû au passage à des classes de diamètre mieux payées, grille **constante** | dans δ |
| **Effet des cours** | variation de la valeur due au changement de grille entre `t0` et `t1` | **hors δ**, « pour mémoire » (§ 5.4) |

Le mot « prix » est **abandonné** pour la deuxième ligne (D5) : dans les comptes nationaux (SCN), un changement de qualité est du volume ; l'effet-prix est réservé à l'évolution des cours. Les champs sont `part_composition_*` et `part_volume_*`.

## 4. Définitions et formules

Notations : `S` surface des UGF présentes aux deux inventaires (ha) ; `D` durée en années (`spec.md` § 4.2) ; `h = 5` cm ; `e` essence ; `c` classe (borne inférieure incluse, C6) ; `N` tiges ; `v(e,c)` volume d'une tige de la classe, **donné par un tarif à une entrée** (D2) ; `Pu(e,c)` prix de la grille (euros de `t1`, une seule grille) ; `Vc_tige = Pu × v`. Tout en **euros de l'année de `t1`**.

### 4.1 δ « de référence » (un inventaire + accroissement en diamètre)

Source de la formule : `gf_Calculs()` de Max Bruciamacchie (brief AFI § 4.5 e, confirmée par son courriel du 2026-12-06, § 4.7) : `TauxV = ln(V(D+5)/V(D))/5`, `TauxPU = ln(PU(classe+5)/PU(classe))/5`, `Gain = (TauxV + TauxPU) × AccD × Vc`. **Lecture retenue** : `V` y est le volume d'une tige à `D` (le brief écrit « volume à l'hectare » ; le rapport `V(D+5)/V(D)` n'a de sens que par tige) ; point à confirmer auprès de l'auteur, sans effet sur les chiffres si le tarif est à une entrée.

**À l'arbre (inventaire en plein)** — logarithmes, source `gf_Calculs()` :

```
δ(e,c)           = N × Vc_tige × g/(c' − c) × [ ln Pu(e,c')/Pu(e,c) + ln v(e,c')/v(e,c) ]     c' = c + 5, donc c' − c = 5
part_composition = N × Vc_tige × g/(c' − c) × ln Pu(c')/Pu(c)
part_volume      = N × Vc_tige × g/(c' − c) × ln v(c')/v(c)
δ = Σ δ(e,c) / S      (€/ha/an)
```

* **`c' = c + 5` toujours**, même si l'inventaire n'a pas la classe `c + 5` : `Pu(c')` est lu **dans la grille** (la mission étend la grille aux classes `c + 5` des classes inventoriées), `v(c')` et `v(c)` viennent du **tarif à une entrée de l'essence, calculé au diamètre de chaque arbre** (`v(D+5)/v(D)` avec `D` le diamètre de la tige, **pas** aux bornes de classe ; D21)  (`volume_tarif_schaeffer()` ou le tarif de P1 : `numéro` par essence, fourni ou lu par `ifn_tarif_schaeffer_ser()`), **pas** de la moyenne de classe de l'inventaire. Plus de différence arrière : le test avec classe manquante (L2-T28, classes 40 et 50) le garde.
* Le volume observé par tige (`Vc_tige`, `N`) reste celui de l'inventaire ; le tarif ne sert qu'au **rapport** `v(c')/v(c)`. **Lecture D51** : `v(c + 5) = volume observé par tige de la classe c × v_tarif(c + 5) / v_tarif(c)`, aux deux modes (arbre et classe) ; le volume absolu du tarif n'est jamais lu (avec `numero = 10`, `SCHR` donne 1,35 m³ à 40 cm, pas le 1,0 m³ observé). C'est cette lecture qui donne les chiffres du § 10 (L2-T1, L2-T30 : 1 570,2857).
* **Gradient de prix négatif** (prix plus bas à `c + 5` qu'à `c`, possible avec les catégories ONF) : l'**effet de composition négatif est gardé** tel quel (il dit que la tige passe à une classe moins bien payée), drapeau `gradient_prix_negatif` ; ni `NA` ni écrêtage à zéro. Le gradient de volume du tarif n'est jamais négatif.
* Pas de tarif pour l'essence, ou pas de prix à `c + 5` : `NA`, raisons `tarif_absent` / `prix_classe_suivante_absent`.
* Classe sans prix **dans une essence par ailleurs valorisée** : δ **partiel**, `delta_partiel_eur_ha_an`, avertissement `nemeton_vr_prod_classe_sans_prix` (la classe est listée ; jamais zéro).
* `δ = part_composition + part_volume` **exactement** quand les deux parts existent ; si l'une est `NA`, l'égalité n'est pas affirmée (§ 7).
* Accroissement en volume : `δv(e,c) = N × v × g/(c' − c) × ln v(c')/v(c)` (m³/an).
* **Limites dites dans le statut** : pas de recrutement (borne basse) ; si la table d'accroissement est celle des arbres sains (brief entrant § 5.1), croissance de bons arbres (borne haute) ; coupes après l'inventaire (§ 7).

**À la classe (échantillonnage)** — probabilité de passage (modèles matriciels de projection de peuplement : Buongiorno et Michie 1980 ; méthode du contrôle : Biolley 1920 — *citées d'après le contradicteur, non relues*) :

```
δ(e,c) = N × g/h × [ Vc(e,c+5) − Vc(e,c) ]       Vc(e,c+5) = Pu(c+5) × v(c+5), `v(c+5)` = volume observé × rapport du tarif (D51, § 4.1)
```

`g/h` est la probabilité annuelle qu'une tige passe à la classe suivante. Parts par **LMDI appliquée au saut de valeur** (D15) : `L = (Vc(c+5) − Vc(c)) / ln(Vc(c+5)/Vc(c))` ; `part_volume = N × g/h × L × ln(v(c+5)/v(c))` ; `part_composition = N × g/h × L × ln(Pu(c+5)/Pu(c))` ; somme exacte `= N × g/h × [Vc(c+5) − Vc(c)]` (mêmes libellés que le mode mesuré). **Écart entre les deux méthodes, à écrire dans le statut et à l'affichage** : sur la forêt L2-A, la formule de passage donne **1 570,29 €/an** contre **1 213,68 €/an** pour les logarithmes, soit **+29 %** (la valeur « +17 % » citée par l'orchestrateur portait sur l'ancienne fixture, avant la prise en compte du tarif et de `c + 5` : non reproduite ici, chiffre à confirmer par le testeur). Un inventaire par échantillonnage donne donc un δ **non comparable en niveau** à celui d'un inventaire en plein ; l'onglet ne mélange pas les deux dans une même comparaison.

### 4.2 δ « mesuré » : l'accroissement net (deux inventaires)

Pas d'identifiant de tige : on ne lit pas `g` par arbre. L'accroissement vient des comptes d'actifs du lot 1, **après la correction 232** :

```
croissance_valeur = Vc_t1 − Vc_t0 + prélèvements_valeur      (euros de t1, grille unique de t1)
croissance_volume = V_t1  − V_t0  + prélèvements_volume      (m³)
accroissement net (δ mesuré) = croissance_valeur / S / D     (€/ha/an)
```

* **Nom : « accroissement net »** (NAI, *net annual increment* de la FAO, *citée d'après le contradicteur, non relue* ; SEEA : la croissance naturelle brute et les pertes naturelles sont deux postes distincts, § 5.355 et § 5.359-5.360 du projet d'octobre 2011, *numérotation de 2012 non vérifiée*) : accroissement brut moins mortalité naturelle, recrutement compris. Ce n'est **pas** l'accroissement brut. Tant que `pertes` est `NA`, il est aussi net des pertes catastrophiques non observées (phrase d'affichage). Le lot 3 annonce un poste **`pertes_naturelles`**, distinct des pertes catastrophiques, pour séparer la mortalité de fond.
* **Décomposition LMDI** (Ang 2004, *citée d'après le contradicteur, non relue*), par essence puis somme, symétrique et exacte. Stock reconstitué `Vc* = Vc_t1 + prélèvements_valeur`, `V* = V_t1 + prélèvements_volume`, `L = (Vc* − Vc_t0) / ln(Vc*/Vc_t0)` (moyenne logarithmique ; `L = Vc_t0` si égaux) :
  `effet_volume = L × ln(V*/V_t0)` ; `effet_composition = L × ln( (Vc*/V*) / (Vc_t0/V_t0) )` ; somme = `croissance_valeur` à 1e-9.
* Libellés : « effet de volume » et « effet de composition (bois mieux payés) ». En mode mesuré la composition est **`indicatif`** (indicateur au niveau de la part, pas du statut global) tant que le **recrutement** n'est pas séparé : l'arrivée de petits bois baisse la valeur moyenne, la sortie des gros la baisse aussi.
* Essence à `V_t0 = 0` : sa croissance est classée en effet de volume, composition `NA`, avertissement `nemeton_vr_prod_essence_nouvelle`.
* **Écart référence − mesuré** (si les deux modes) : rendu, affiché avec ses **trois causes** — vigueur des arbres sains (la référence est une borne haute), recrutement (absent de la référence, présent du mesuré), mortalité (absente de la référence, présente du mesuré) — non chiffrées séparément au lot 2.

### 4.3 Taux de fonctionnement

```
taux_fonctionnement = δ / Vc_moyen        Vc_moyen = (Vc_t0 + Vc_t1) / 2     (D10)
```

* Dénominateur **affiché** (`denominateur = "capital_moyen"`, valeur en €/ha). Mode référence : un seul inventaire, donc `Vc_t1` seul, dénominateur `vc_t1` affiché.
* La **convention de l'AFI pour ce taux n'a pas été lue** (le brief AFI § 4.5 f dit que le code lu ne calcule ni taux de prélèvement ni rotation) : le capital moyen est un choix de l'orchestrateur, non une reprise de l'AFI.
* Rendu **à côté du taux r** du lot 1 (valeur, source `vocation`/`proprietaire`) avec l'écart `taux_fonctionnement − r`, **brut du risque**.
* Vocabulaire : « taux de fonctionnement du capital » (P4 garde « rendement »).

### 4.4 Taux de prélèvement

```
taux_prelevement_volume = prélèvements_volume / croissance_volume
taux_prelevement_valeur = prélèvements_valeur / croissance_valeur
```

* `< 1` capitalisation ; `= 1` stable ; `> 1` décapitalisation ; aucun seuil d'alerte codé. `croissance ≤ 0` ou `NA` → `NA`, statut `croissance_nulle_ou_negative`.
* Mode référence : `croissance_volume = δv × S × D'`, `D'` = durée de `date_inventaire` à `date_calcul` ; prélèvements de la fenêtre `]date_inventaire, date_calcul]` ; sans `date_calcul` : `NA`. **Libellé imposé : « taux de prélèvement de référence, brut, arbres sains — non comparable à `ifn_taux_prelevement()` »** (celui de l'IFN porte sur tous les arbres et la production totale).
* **Prélèvements** : lots exploités dans la période (`date_exploitation`, annexe C.2), volume délivré en affouage, lots vendus non exploités retirés à `t1` ; **plus (D7) les ventes `bois_sur_pied` sans lot** : leur `quantite` (`m3`), quand elle existe, compte comme prélèvement de la période (si `date_evenement ∈ ]t0, t1]`), valorisée **par la règle de l'annexe C.2** (prix unique si toutes les classes ont le même, sinon moyenne pondérée par le volume d'inventaire, avertissement `nemeton_vr_prix_moyen_toutes_classes`). **Sans `quantite`** : volume inconnu, δ **`indicatif`**, raison `vente_sans_volume`, et l'écart est donné en **ordre de grandeur, au prix de vente** (pas une borne : le prix de vente n'est pas la valeur sur pied du bois) : montant déflaté de la vente / (S × D), rendu en `ordre_grandeur_vente_sans_volume_eur_ha_an` (D13).
* **Vente sans lot de moins de deux ans avant `t1`** (`spec.md` § 4.7) : elle garde la raison `indicatif` du lot 1 (`ventes_sans_lot_recentes`), **même avec `quantite`** — le bois peut être encore sur pied dans `Vc_t1`, donc compté deux fois (D12). Ces prélèvements sont un ajout du lot 2 à ses propres comptes (§ 5.3) ; ils ne modifient pas ceux du lot 1.

## 5. Entrées, sorties, fonctions

### 5.1 Fonction proposée : `production_valeur()`

```r
production_valeur(inventaire_t1, inventaire_t0 = NULL, flux = NULL,
                  accroissement_diametre = NULL, tarif_volume = NULL, date_calcul = NULL,
                  prix = NULL, prix_t0 = NULL, deflateur = NULL,
                  taux_proprietaire = NULL, statut_foret = NULL)
```

* Mêmes arguments et validations que `bilan_valeur_risque()` (internes réutilisés) ; **deux arguments nouveaux** :
* `accroissement_diametre` : `data.frame` aux colonnes **obligatoires** (D9) `essence`, `classe_diametre_cm`, `accroissement_cm_an`, **`convention_classe`** (`centree` / `borne_inf`), **`grandeur`** (`diametre`), **`ecorce`** (`sous_ecorce` / `sur_ecorce`), **`source`** (texte) ; facultative `n_arbres`. Colonne obligatoire absente : erreur `nemeton_vr_prod_accroissement_colonne`. Valeur négative ou non finie : `nemeton_vr_prod_accroissement_invalide`. Essence ou classe absente : `NA` + `nemeton_vr_prod_accroissement_absent`. **Règle `convention_classe = centree`** (D18) : l'accroissement d'une classe du lot 1 à borne inférieure `c` (étendue `[c ; c+5[`) est la **moyenne des deux classes centrées qui l'encadrent** (ex. : 40 et 45 pour la classe à borne inférieure 40), dit dans le statut. **`ecorce = sous_ecorce`** (D19) : le diamètre du lot 1 est sur écorce ; aucune conversion n'est inventée, le résultat est `indicatif` (raison `ecorce_sous_ecorce`). Aucune valeur par défaut.
* `tarif_volume` : `data.frame(essence, type, numero)` (type Schaeffer `SCHR`, `SCHI`, `SCHL`, `SCHTL`, `R/ifn_tarifs.R:29`) ; sans entrée pour une essence : `NA` raison `tarif_absent`.
* **Tarifs différents entre `t0` et `t1`** (D9) : le tarif doit être le même aux deux dates pour une essence ; sinon calcul fait, `indicatif`, raison `tarif_different`.
* `bilan_valeur_risque()` ne change pas dans le lot 2 (le correctif 232 est une mission antérieure).
* Mode : deux inventaires → `mesure` (accroissement net) ; un inventaire + table → `reference` ; deux inventaires **et** table → `mesure` principal, `reference` à côté, avec l'écart ; un inventaire sans table → `sans_accroissement`.

### 5.2 Valeur de retour (liste)

| Élément | Contenu |
|---|---|
| `statut` | `complet`, `indicatif`, `sans_second_inventaire`, `sans_accroissement`, `croissance_nulle_ou_negative` ; `indicatif_raisons` (+ `part_composition_non_mesurable`, `vente_sans_volume`, `tarif_different`, `precomptage_different`, `coupes_apres_inventaire`, `accroissement_net_negatif`, `recrutement_non_separe` au niveau de la part, `deflateur_annee_non_publiee`, `gradient_prix_negatif`, `ecorce_sous_ecorce`, `prix_date_apres_t1`, `essence_nouvelle` (D78 : croissance classée en effet de volume, composition `NA` ; l'affouage, sans essence, est réparti au prorata du volume de `t1`), `essence_disparue` (D78 : stock final nul, classée dans l'effet de volume)) ; un prélèvement dont l'essence n'est dans aucun des deux inventaires lève `nemeton_vr_prod_essence_hors_inventaire` ; un résultat `NA` n'est jamais `complet` |
| `mode`, `libelle` | `mesure` / « accroissement net » ; `reference` / « accroissement de référence » |
| `periode` | `t0`, `t1`, `duree_ans` |
| `production` | `delta_eur_ha_an`, `part_composition_eur_ha_an`, `part_volume_eur_ha_an`, `part_composition_pct`, `delta_volume_m3_ha_an`, `croissance_valeur_eur`, `croissance_volume_m3`, `delta_partiel_eur_ha_an`, `essences_sans_prix`, `classes_sans_prix`, `classes_sans_gradient`, `ecart_ventes_sans_lot_eur`, `ordre_grandeur_vente_sans_volume_eur_ha_an` |
| `taux_fonctionnement` | `valeur`, `denominateur`, `vc_eur_ha`, `taux_r`, `source_taux_r`, `ecart` |
| `prelevement` | `volume_m3`, `valeur_eur`, `taux_volume`, `taux_valeur`, `lecture`, `nature` (« de référence, brut, arbres sains » en mode référence) |
| `effet_des_cours` | `reevaluation_pour_memoire_eur` (hors de l'identité, `NA` sans `prix_t0`) |
| `fourchette` | `delta_eur_ha_an` = `c(bas, haut)` (mode mesuré, échantillonnage) ; `methode` = `appariee` / `independante` ; `NULL` sinon |
| `par_ugf`, `par_classe` | Mode mesuré. δ (€/ha/an), δ en volume, croissance et prélèvement (valeur et volume), taux de fonctionnement et de prélèvement ; `par_ugf$variation_capital_eur_ha_an` est **net** du retrait des ventes non exploitées (celle du lot 1 est brute) ; `par_classe` : `niveau` (`arbre` / `classe`), `gradient`, `methode_passage` (aujourd'hui `NA`). **Pas de parts** : les parts de volume et de composition (LMDI) ne sont rendues qu'à l'échelle de la forêt et de l'essence (D84). `NA`, jamais zéro, quand un prélèvement n'a ni UGF ni classe |
| `reference`, `ecart_reference_mesure_eur_ha_an` | si les deux modes |
| `capital`, `taux`, `prix`, `deflateur`, `ugf_exclues` | repris du lot 1 |

### 5.3 Ajouts aux comptes d'actifs

Après 232, `comptes_actifs` du lot 1 gagne **`prelevements_m3`** et **`croissance_m3`** (ajout). Les comptes propres au lot 2 ajoutent les ventes sans lot avec `quantite` (§ 4.4) : leur croissance est donc **≥** celle du lot 1 de la valeur de ces ventes ; l'écart est rendu (`ecart_ventes_sans_lot_eur`), pas masqué.

### 5.4 Effet des cours (D1, voie (a) : une seule grille)

Ouverture et clôture sont à la grille de `t1`. L'identité du compte d'actifs est donc :

```
ouverture + croissance − prélèvements − pertes = clôture
```

La **réévaluation** (`Vc_t1(grille t1) − Vc_t1(grille t0)`, calculée seulement si `prix_t0` est fourni) est un **poste « pour mémoire »**, rendu à côté et **hors de l'identité** ; elle ne retire rien de la croissance. Conséquences : δ est **identique avec ou sans `prix_t0`** (L2-T20) ; `croissance = clôture − ouverture + prélèvements + pertes`. Ce que la mission 232 corrige dans le lot 1 : `R/vr_variation.R:165` (retrait de la réévaluation), le texte de `spec.md` § 4.4 (ligne `croissance`) et les tests T13 et T33 du lot 1 ; le lot 1 y gagne la mention « pour mémoire ».

### 5.5 Échantillonnage et fourchette (D8)

* Mode mesuré : intervalle de δ = intervalle de `variation_capital` du lot 1, **décalé des prélèvements** (exacts) puis divisé par `S × D`.
* **Appariée** quand les `id_placette` se retrouvent **toutes** à `t0` et `t1` (même règle que `.vr_fourchette_appariee()`, mission 205 : variance des écarts `y1 − y0`) ; si une placette commune s'est déplacée de plus de 30 m (colonnes `x_placette`, `y_placette`, valeur provisoire du lot 1), avertissement `nemeton_vr_placette_deplacee` et retour au calcul **indépendant** (C9). `methode` est rendue.
* Pas d'intervalle sur les effets de volume et de composition, ni en mode référence (l'incertitude de `g` viendra avec la table IFN, lot 3). Plan inconnu ou `n < 2` : `indicatif`, pas d'intervalle.
* Plein : calcul **à l'arbre** (logarithmes) ; échantillonnage : **à la classe** (passage), décision 8.

## 6. Contrat des flux et colonne `qualite`

* **Contrat des flux : aucun changement**. Recommandation facultative pour `sommieR` : `classe_diametre_cm` sur les lots (mission 12 du lot 1). Sans elle, règle C.2.
* **`qualite` : ne sert pas au lot 2.** Une mercuriale qui croise essence, diamètre et qualité existe : `PUafi` du paquet `DataForet` (brief AFI § 4.4 a), mais sa **licence est un point bloquant** (brief AFI § 4.4 « Licence : point bloquant », § 9 : `DataForet` en `GPL-2`, `nemeton` en `GPL-3`, accord de l'auteur et de l'AFI à demander). Tant qu'il n'est pas levé, aucune grille par qualité n'est embarquée ; la colonne est **ignorée** (avertissement `nemeton_vr_qualite_ignoree`) et re-réservée. `p4_prix_reference()` n'a ni qualité ni classe pour FFB.
* `sinistres.csv` reste réservé au lot 3.

## 7. Cas limites

| Cas | Comportement |
|---|---|
| Un inventaire, sans table | `sans_accroissement`, δ `NA`, capital rendu |
| Un inventaire, avec table | `reference` ; prélèvements sur `]date_inventaire, date_calcul]`, `NA` sans `date_calcul` |
| **Coupes après l'inventaire (mode référence)** | des lots exploités entre `date_inventaire` et `date_calcul` : le stock n'est plus celui de l'inventaire ; δ de référence conservé (rapporté à l'inventaire), `indicatif`, raison `coupes_apres_inventaire` |
| Seuils de précomptage différents | `indicatif`, `precomptage_different`, `nemeton_vr_prod_precomptage` |
| Plein à `t0`, échantillon à `t1` | calcul à la classe ; fourchette de l'échantillon seule |
| Essence sans prix | `delta = NA`, `delta_partiel_eur_ha_an`, `essences_sans_prix` |
| Classe sans prix dans une essence valorisée | δ partiel, `nemeton_vr_prod_classe_sans_prix` |
| Grille de prix **sans classe** (FFB : un prix par essence) | `Pu(c') = Pu(c)` : `part_composition = NA`, **rattachée à la source de prix** (« la grille ne distingue pas les classes »), pas zéro ; `δ = part_volume` (borne basse), `indicatif`, raison `part_composition_non_mesurable`, `nemeton_vr_prix_moyen_toutes_classes` ; **l'égalité `δ = somme des parts` n'est pas tenue quand une part est `NA`** |
| **δ négatif** (mesuré) | rendu tel quel (jamais écrêté), `indicatif`, raison `accroissement_net_negatif` ; libellé « décroissance nette » ; taux de fonctionnement négatif rendu ; aucun seuil de couleur codé |
| Années non couvertes par l'IPC | comme le lot 1 (`indicatif`, `deflateur_annee_non_publiee`) ; antérieure à la série : `nemeton_vr_deflateur_manquant` |
| `t1 ≤ t0`, taux hors [0 ; 0,20], UGF d'un seul côté | erreurs du lot 1 inchangées |
| `croissance_volume ≤ 0` | taux de prélèvement `NA`, `croissance_nulle_ou_negative` |
| `Vc_moyen` nul | taux de fonctionnement `NA` |
| `tiers`, `sinistres.csv`, `qualite` | ignorés avec avertissement |

## 8. Affichage attendu dans l'onglet (brief vers `nemetonshiny`)

Vue « Production de valeur » ; textes par `i18n$t()` ; aucune logique métier dans `mod_*.R`.

1. **Accroissement net** (mesuré) ou **accroissement de référence** (un inventaire + table, source de la table affichée), avec statut, fourchette et méthode (appariée / indépendante), la phrase « net de la mortalité naturelle et, tant que le lot 3 n'est pas là, des pertes non observées », et « décroissance nette » si négatif.
2. **Effet de volume / effet de composition (bois mieux payés)** : barre empilée ; en mesuré, composition étiquetée « indicatif (recrutement non séparé) » ; quand non mesurable : « la grille de prix n'a pas de classes de diamètre », pas 0 %. Jamais le mot « prix » pour cet effet.
3. **Taux de fonctionnement** avec dénominateur affiché (capital moyen), taux r utilisé et source, écart, « avant prise en compte du risque ».
4. **Taux de prélèvement** (volume, valeur), repère à 100 % ; en référence, libellé « brut, arbres sains, non comparable à l'IFN ».
5. **Écart référence − mesuré** avec ses trois causes (vigueur, recrutement, mortalité).
6. **Effet des cours** : poste « pour mémoire », hors du calcul, « non mesuré » sans `prix_t0`.
7. Tableaux par classe et par UGF ; niveau et méthode (log / passage) rappelés ; un δ à la classe n'est pas comparé à un δ à l'arbre.
8. Sans second inventaire ni table : capital seul, « production non calculable ». Sans sommier : δ affiché ; taux de prélèvement mesuré et ventes sans lot dépendent du sommier.
9. Infobulle P4 : δ ne remplace pas `p4_gain_valeur`.

## 9. Ce que le lot 2 fournit aux lots 3 et 4

* `delta_eur_ha_an` et `delta_volume_m3_ha_an` par UGF et classe ; `taux_fonctionnement` par UGF et à l'échelle de la forêt ; `vc_eur_ha` (capital moyen) **à l'échelle de la forêt seulement**, dans `taux_fonctionnement` : par UGF il n'est pas rendu (il se déduit de `delta_eur_ha_an / taux_fonctionnement`) ; la colonne `vc_eur_ha` par UGF est retirée de la spec (D84), plus simple que de l'ajouter.
* `1 / taux_fonctionnement` (capital moyen) est un temps de rotation **moyen** ; le temps de rotation du brief entrant § 4.2 se calcule sur `Vc` à l'ouverture ou clôture : le lot 3 choisit ; le lot 2 n'expose pas de temps de rotation. L2-T12 garantit l'égalité `Vc_moyen / δ`.
* Format d'entrée de la table d'accroissement (§ 5.1), dont **la production depuis l'IFN reste au lot 3** ; poste `pertes_naturelles` annoncé pour le lot 3 (§ 4.2).

## 10. Tests d'acceptation chiffrés

Fixtures étendant celles de la mission 166 : `VR_T0 = 2020-01-01`, `VR_T1 = 2025-01-01`, `D = 1 827/365,25 = 5,002053`, essence `CHSE`, UGF `U1` (10 ha), déflateur plat sauf mention. Chiffres recalculés par script (Python), arrondis à 1e-6 relatif. **Tarif Schaeffer `SCHR`** (`f(D) = (D−5)(D−10)`, `R/ifn_tarifs.R`), dont le rapport `v(D+5)/v(D)` ne dépend pas du numéro : `v(45)/v(40) = 1 400/1 050 = 4/3`, `v(50)/v(45) = 1 800/1 400 = 9/7`, `v(55)/v(50) = 2 250/1 800 = 5/4`.

**Forêt L2-A** (`U1`, plein, prix saisis par classe : 40 cm = 70, 45 = 90, 50 = 100 €/m³) :

| | classe 40 | classe 45 |
|---|---|---|
| volume par tige (cohérent avec le tarif) | 1,0 m³ | 4/3 m³ |
| `Vc_tige` | 70 € | 120 € |
| inventaire `t1` | 300 tiges | 120 tiges |
| inventaire `t0` | 280 tiges | 60 tiges |

`V_t1 = 460 m³`, `Vc_t1 = 35 400 €` ; `V_t0 = 360 m³`, `Vc_t0 = 26 800 €`.

| N° | Cas | Attendu |
|---|---|---|
| L2-T1 | **δ de référence à l'arbre**, `g(40) = 0,4`, `g(45) = 0,3` cm/an, `tarif_volume` `SCHR` | `ln(90/70) = 0,2513144`, `ln(4/3) = 0,2876821`, `ln(100/90) = 0,1053605`, `ln(9/7) = 0,2513144`. Classe 40 : coefficient `300×70×0,4/5 = 1 680` → composition **422,2082**, volume **483,3059**. Classe 45 : `120×120×0,3/5 = 864` → composition **91,0315**, volume **217,1357**. Totaux : composition **513,2397**, volume **700,4416**, **δ = 1 213,6813 €/an = 121,36813 €/ha/an** ; somme exacte à 1e-9 ; `part_composition_pct = 42,288 %` |
| L2-T2 | Taux de fonctionnement de L2-T1 (référence : dénominateur `vc_t1`) | `1 213,6813 / 35 400 = 0,0342848` ; avec `taux_proprietaire = 0,025` : écart **0,0092848**, source `proprietaire` |
| L2-T3 | Accroissement en volume de référence | `300×1×0,08×0,2876821 + 120×(4/3)×0,06×0,2513144 = 6,9044 + 2,4126 = 9,3170 m³/an` = **0,931699 m³/ha/an** |
| L2-T4 | Taux de prélèvement de référence : `date_calcul = 2030-01-01`, `D' = 1 826/365,25 = 4,999316`, lot de 25 m³ exploité en 2027 | `croissance_volume = 9,316988 × 4,999316 = 46,5786 m³` ; `taux = 25/46,5786 = 0,536728` ; libellé « de référence, brut, arbres sains » ; sans `date_calcul` : `NA`. (Les valeurs 54,5010 m³ et 0,458707 de la correction D3 valent pour la **fixture précédente**, sans tarif ; la fixture L2-A révisée donne les nombres ci-dessus.) |
| L2-T5 | **Accroissement net** (L2-A, deux inventaires), un lot de 30 m³ de la classe 40 exploité le 2022-06-01 (vente `bois_sur_pied` de 2 100 € rattachée) | `prélèvements = 2 100 € / 30 m³` ; `croissance_valeur = 35 400 − 26 800 + 2 100 = 10 700 €` ; `croissance_volume = 460 − 360 + 30 = 130 m³` ; **δ mesuré = 10 700/10/5,002053 = 213,9122 €/ha/an** ; libellé « accroissement net » |
| L2-T6 | **LMDI** de L2-T5 | `Vc* = 37 500`, `V* = 490`, `L = 10 700 / ln(37 500/26 800) = 31 851,02` ; effet de volume `L ln(490/360) = 9 819,71 €` → **196,3136 €/ha/an** ; effet de composition `10 700 − 9 819,71 = 880,29 €` → **17,5985 €/ha/an** (8,23 %) ; composition `indicatif` (`recrutement_non_separe`) |
| L2-T7 | Taux mesurés | `Vc_moyen = (26 800 + 35 400)/2 = 31 100` ; `taux_fonctionnement = 213,9122 / 3 110 = 0,0687820` ; `taux_volume = 30/130 = 0,230769` ; `taux_valeur = 2 100/10 700 = 0,196262` ; `capitalisation` |
| L2-T8 | **Décapitalisation** : `t0` de L2-A ; `t1` = 250 tiges (40) et 60 (45) ; lot de 60 m³ de la classe 40 | `V_t1 = 330`, `Vc_t1 = 24 700` ; `croissance_volume = 30` ; `taux_volume = 2` ; `croissance_valeur = 24 700 − 26 800 + 4 200 = 2 100` ; `taux_valeur = 2` ; `decapitalisation`. Variante : lot de 30 m³ → `croissance = 0`, taux `NA`, `croissance_nulle_ou_negative` |
| L2-T9 | Réconciliation avec le lot 1 **corrigé (232)** | `ouverture + croissance − prélèvements − pertes(NA→0) = clôture` à 1e-9 (sur L2-T5 : `26 800 + 10 700 − 2 100 = 35 400`) ; `croissance` du lot 1 = `croissance_valeur` **hors ventes sans lot** ; avec une vente sans lot (D7), `croissance_valeur − croissance du lot 1 = ecart_ventes_sans_lot_eur` ; `prelevements_m3`, `croissance_m3` présents ; le reste de `bilan_valeur_risque()` inchangé |
| L2-T10 | **Grille sans classe** (prix saisi 80 €/m³ unique, `g` de L2-T1) | `part_composition = NA` (rattachée à la source de prix) ; classe 40 : `300×80×1×0,08×0,2876821 = 552,3496` ; classe 45 : `120×(80×4/3)×0,06×0,2513144 = 193,0095` ; **δ = part_volume = 745,3591 €/an = 74,53591 €/ha/an** ; `indicatif`, `part_composition_non_mesurable`, `nemeton_vr_prix_moyen_toutes_classes` ; égalité δ = somme des parts non affirmée |
| L2-T11 | **Garantie d'interface avec P4** (non une preuve d'équivalence) : prix uniforme 80 €/m³, `P2 = δv = 0,931699 m³/ha/an` | `δ = δv × 80 = 74,5359 €/ha/an` ; `p4_gain_valeur = P2 × prix` donne le même nombre à 1e-9. P4 reste distinct : il n'a pas de passage de classe hors NDP 3 |
| L2-T12 | Garantie pour le lot 3 | `Vc_moyen/δ` = `1/taux_fonctionnement` à 1e-9 ; sur L2-T7 : `1/0,0687820 = 14,5387 ans` |
| L2-T13 | **Échantillonnage** (UGF `U2`, 20 ha ; `t0` plein 1 500 tiges de 1 m³ ; `t1` 4 placettes de 1 000 m² de 8, 10, 12, 14 m³, `poids` 5 ha, `CHSE` 80 €/m³, une classe de 40 cm) | `Vc_t1 = 176 000`, `Vc_t0 = 120 000`, `croissance = 56 000` ; **δ = 559,7701 €/ha/an** ; `Vc_moyen = 148 000` (7 400 €/ha) → taux **0,0756446** ; fourchette indépendante (`t0` plein) : demi-largeur `3,182446 × 12,909944 × 20 × 80 = 65 736,33 €`, soit `[-97,3232 ; 1 216,8635]` ; niveau `classe` |
| L2-T14 | Plan inconnu (sans `poids`) | `indicatif`, pas de fourchette |
| L2-T15 | Essence sans prix | `delta = NA`, partiel et liste rendus |
| L2-T16 | Un inventaire sans table | `sans_accroissement`, `δ = NA`, `Vc_t1` rendu |
| L2-T17 | Table d'accroissement : colonne obligatoire absente / valeur négative / essence absente | `nemeton_vr_prod_accroissement_colonne` / `_invalide` / `NA` + `_absent` |
| L2-T18 | Tarif absent pour l'essence | `NA`, raison `tarif_absent` |
| L2-T19 | **Euros constants** : `deflateur_croissant` (`100×1,1^(a−2018)`), les trois prix saisis datés **2023** | prix × `1,1² = 1,21` (84,7 ; 108,9 ; 121) ; logarithmes inchangés ; **δ = 1 213,6813 × 1,21 = 1 468,5544 €/an** ; taux de fonctionnement **inchangé** (0,0342848). La fixture fixe la **dernière année publiée à 2026** ; un prix daté **2027** (après `t1` et après la série) est **ramené à `t1`** (aucune déflation), statut `indicatif`, raisons `prix_date_apres_t1` et `deflateur_annee_non_publiee` |
| L2-T20 | **Effet des cours pour mémoire** : L2-T5 avec `prix_t0` (classe 40 à 60 €/m³, autres inchangés) / sans | `reevaluation_pour_memoire_eur = 300 × (70 − 60) = 3 000 €` / `NA` ; **δ identique dans les deux cas (213,9122 €/ha/an)** ; identité de L2-T9 inchangée (`26 800 + 10 700 − 2 100 = 35 400`) |
| L2-T21 | Précomptage différent entre `t0` et `t1` | `indicatif`, `nemeton_vr_prod_precomptage` |
| L2-T22 | `qualite` renseignée | ignorée, `nemeton_vr_qualite_ignoree` |
| L2-T23 | Indépendance | `DESCRIPTION` sans `sommieR` ; aucun réseau |
| L2-T24 | Non-régression | tests P4 et lot 1 verts (hors tests corrigés par 232) |
| L2-T25 | Deux modes à la fois | `mode = mesure` ; `reference` à côté ; écart = différence à 1e-9 ; trois causes listées |
| L2-T26 | **Vente sans lot** (L2-A, vente `bois_sur_pied` de 1 400 €, `quantite` 20 m³, dans la période, sans lot) / sans `quantite` | volume 20 m³ ; valeur par règle C.2 : prix moyen pondéré par le volume d'inventaire `(300×70 + 160×90)/460 = 76,9565` → **1 539,13 €** ; `croissance_valeur` de L2-T5 augmentée d'autant ; `ecart_ventes_sans_lot_eur = 1 539,13` rendu ; la vente date de plus de deux ans avant `t1` (sinon `indicatif` du lot 1, même avec `quantite`, D12) / sans `quantite` : `indicatif`, `vente_sans_volume`, ordre de grandeur au prix de vente `1 400/10/5,002053 = 27,9885 €/ha/an` |
| L2-T27 | **Fourchette appariée** (U2, 20 ha, mêmes 4 `id_placette` à `t0` : 6, 8, 10, 12 m³ ; à `t1` : 8, 10, 12, 14 m³ ; 80 €/m³ ; aucun prélèvement) | écarts tous égaux à 20 m³/ha → `variation = 32 000 €`, **δ = 319,8686 €/ha/an**, variance des écarts nulle → intervalle réduit au point, `methode = appariee` ; même jeu avec une placette déplacée de 50 m : `nemeton_vr_placette_deplacee`, `independante`, demi-largeur `2,446912 × 18,257419 × 20 × 80 = 71 478,87 €` soit `±714,4953 €/ha/an` |
| L2-T28 | **Classe manquante** : inventaire à `t1` avec seulement les classes 40 et 50 (300 tiges de 1,0 m³ ; 100 tiges de 12/7 m³), prix saisis 40 = 70, 45 = 90, 50 = 100, 55 = 105, `g(40) = 0,4`, `g(50) = 0,2` | classe 40 **identique à L2-T1** (composition 422,2082, volume 483,3059) : `c' = 45` lu dans la grille et le tarif, **pas** `50` ; classe 50 : coefficient `100×171,4286×0,2/5 = 685,7143` → composition `685,7143×ln(105/100) = 33,4561`, volume `685,7143×ln(5/4) = 153,0127` ; **δ = 1 091,9830 €/an = 109,19830 €/ha/an** ; aucune différence arrière |
| L2-T29 | **Gradient de prix négatif** : prix 40 = 70, 45 = 60, `g(40) = 0,4`, tarif `SCHR` | classe 40 (coefficient 1 680) : composition `1 680 × ln(60/70) = −258,9731`, volume `1 680 × ln(4/3) = 483,3059`, δ(40) = **224,3327 €/an** ; drapeau `gradient_prix_negatif` ; ni `NA` ni écrêtage |
| L2-T30 | **À la classe contre à l'arbre** (L2-A, mêmes `g`, en échantillonnage fidèle) | passage : classe 40 `300×0,08×(120 − 70) = 1 200` ; classe 45 `120×0,06×(171,4286 − 120) = 370,2857` ; **δ = 1 570,2857 €/an**, soit **+29,38 %** sur les logarithmes ; `methode_passage = passage` ; parts par LMDI du saut (D15) : classe 40 `N g/h = 24`, `L = 50/ln(120/70) = 92,76498` → volume `24×L×ln(4/3) = 640,4837`, composition `24×L×ln(90/70) = 559,5163` (somme 1 200) ; classe 45 `7,2`, `L = 51,4286/ln(171,4286/120) = 144,18891` → volume `260,9046`, composition `109,3811` (somme 370,2857) ; totaux : volume **901,3883**, composition **668,8974** ; écart écrit dans le statut |
| L2-T31 | δ négatif (t1 plus pauvre que t0, aucun prélèvement) | δ négatif rendu, `accroissement_net_negatif`, libellé « décroissance nette » |
| L2-T32 | Coupes après l'inventaire (mode référence, lot exploité entre `date_inventaire` et `date_calcul`) | `indicatif`, `coupes_apres_inventaire` |
| L2-T33 | Tarifs différents entre `t0` et `t1` | `indicatif`, `tarif_different` |

Les lignes L2-T13 et L2-T27 supposent l'estimateur du lot 1 (annexe C.2) ; le `testeur` les recalcule contre la fixture avant de les figer.

## 11. Décisions (questions Q1 à Q12 tranchées)

Tranché par l'orchestrateur (délégation de Pascal du 2026-12-12), sur critique du contradicteur. Plus aucune question ouverte.

| Décision | Contenu | Questions closes |
|---|---|---|
| **D1** | Une seule grille (voie a) ; réévaluation « pour mémoire », hors identité ; correction du lot 1 par la mission 232, avant le code du lot 2 | — (bloquant B1) |
| **D2** | Facteur `g/(c' − c)`, `c' = c + 5` ; prix à `c + 5` lu dans la grille ; volume par tarif à une entrée par essence (lu comme un rapport, D51) ; ~~gradient négatif → `NA` avec raison~~ **remplacé par D14 (gardé, D52)** ; test classe manquante (40 et 50) ; source `gf_Calculs()` | Q11 |
| **D3** | L2-T4, L2-T19 et L2-T20 corrigés et chiffrés | — |
| **D4** | À l'arbre : logarithmes (`gf_Calculs()`, source) ; à la classe : probabilité de passage × saut de valeur ; écart écrit (+29 % sur L2-A révisée) | — |
| **D5** | LMDI par essence ; « effet de composition (bois mieux payés) » et « effet de volume », pas « prix » ; composition `indicatif` en mesuré | Q1, Q2 |
| **D6** | « Accroissement net » ; écart référence − mesuré avec trois causes ; taux de prélèvement de référence « brut, arbres sains, non comparable à l'IFN » ; `pertes_naturelles` annoncé au lot 3 | Q12 |
| **D7** | Vente sans lot : `quantite` valorisée par la règle C.2 ; sinon `indicatif` `vente_sans_volume`, écart borné | Q8 |
| **D8** | Fourchette appariée si les `id_placette` se retrouvent (règle mission 205, 30 m) ; sinon C9 | — |
| **D9** | Colonnes obligatoires de `accroissement_diametre` (`convention_classe`, `grandeur`, `ecorce`, `source`) ; tarifs différents → `indicatif` | Q4, Q5 |
| **D10** | Taux de fonctionnement sur le capital moyen, dénominateur affiché ; convention AFI non lue | Q3 |
| **D11** | Mineurs repris (part `NA` rattachée à la source de prix, `qualite` : `PUafi` existe, licence bloquante ; δ négatif ; coupes après inventaire ; classe sans prix → δ partiel ; L2-T11 garantie d'interface) | — |
| **D12 à D21** (reprise 2) | D12 : L2-T9 hors ventes sans lot, `ecart_ventes_sans_lot_eur`, vente récente `indicatif` même avec `quantite` ; D13 : « ordre de grandeur » ; D14 : gradient de prix négatif gardé ; D15 : LMDI du saut à la classe ; D16 : L2-T12 = 14,5387 ; D17 : dernière année publiée 2026, prix après `t1` ramené à `t1` ; D18 : `centree` = moyenne des deux classes centrées ; D19 : `sous_ecorce` indicatif ; D20 : citations NAI et SEEA ; D21 : tarif au diamètre de l'arbre | — |
| **D84** (mission 246) | Parts LMDI (volume, composition) à l'échelle de la forêt et de l'essence seulement, pas par UGF ni par classe ; `vc_eur_ha` par UGF retiré de la spec (§ 5.2, § 9) ; `par_ugf$variation_capital_eur_ha_an` net du retrait, documenté ; `lots_non_exploites` gagne `ug_uuid` et `retrait_m3` (NEWS et Rd de `bilan_valeur_risque()`) | reliquats de la relecture de la mission 245 |

Retenues telles que proposées : Q6 (fonction séparée `production_valeur()`), Q7 (P4 non modifié), Q9 (`NA` si croissance ≤ 0), Q10 (recrutement ignoré en référence).

## 12. Constantes et sources

Aucune constante nouvelle. Classes de 5 cm (C6), Student (Cochran 1977, lot 1), IPC (lot 1), 30 m (provisoire, mission 205). Formule : `gf_Calculs()` de Max Bruciamacchie (brief AFI § 4.5 e et § 4.7, lu). Citées d'après le contradicteur, **non relues** : Ang (2004), Buongiorno et Michie (1980), Biolley (1920), NAI de la FAO et du SEEA, SCN pour la qualité comme volume. **Provisoire et réglable** : le choix du capital moyen (D10) et les écarts annoncés entre méthodes.

## Annexe A — Découpage en missions

Ordre de release (décision 3) : `nemeton`, `sommieR` (rien d'obligatoire), `nemetonshiny`. Le **testeur écrit d'abord**, sans lire le code.

**`nemeton`**
0. **Mission 232 (en tête)** : corriger le lot 1 (D1) : ne plus retirer la réévaluation de la croissance (`R/vr_variation.R:165`), la rendre « pour mémoire », ajouter `prelevements_m3` et `croissance_m3`, mettre à jour `spec.md` § 4.4, T13 et T33.
1. *(testeur)* Écrire les tests L2-T1 à L2-T33 et leurs jeux d'essai dans `tests/testthat/fixtures/valeur_risque/`, sans lire l'implémentation ; recalculer L2-T10, L2-T13 et L2-T27.
2. Étendre la grille de prix aux classes `c + 5` et lire le tarif par essence (L2-T18, L2-T28, L2-T29) et calculer le tarif au diamètre de chaque arbre.
3. δ de référence à l'arbre (logarithmes) et à la classe (passage), décomposition (L2-T1, T3, T10, T30).
4. Accroissement net et LMDI, ventes sans lot, essences nouvelles (L2-T5, T6, T26, T31).
5. Taux, statuts, fourchette appariée ou indépendante, mode double, assemblage de `production_valeur()` (L2-T2, T4, T7, T8, T11 à T14, T16 à T25, T27, T32, T33).
6. Documenter à la main (`NAMESPACE`, `man/*.Rd`, sans `devtools::document()`), NEWS, PLAN, version, et écrire le brief `nemetonshiny` (§ 8).

**`sommieR`** — 7. Aucune mission obligatoire ; facultatif : `classe_diametre_cm` sur les lots exportés (mission 12 du lot 1).

**`nemetonshiny`** (en dernier) — 8. Vue « Production de valeur » (§ 8), textes par i18n.
