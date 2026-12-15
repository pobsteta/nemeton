# Spec 076 — Onglet « Valeur & risque », lot 3 : risque

* **Statut** : révision 5 (mission 238, 2026-12-12 : sources IFN de la mortalité, ligne de base, IR5, DFDE, assurance, Mémentos versés ; **décisions D53 à D58**, § 12) ; révision 4 (mission 235, reprise 3, 2026-12-12), après la critique (3 bloquants, 6 majeurs, 9 mineurs) puis la contre-critique du `contradicteur` (2 bloquants, 5 majeurs, 12 mineurs) ; l'orchestrateur a tranché sous la délégation de Pascal : **décisions D22 à D50** (§ 12). **Aucun code.** Les choix de la première rédaction restent marqués **[C-n]** ; les questions encore ouvertes sont au § 13.
* **Sources** : brief `nemetonplateforme/pilotage/briefs/brief-nemetonplateforme-onglet-economique.md` § 5, § 7 et § 11 bis (**décisions 6 et 7**, citées « décision N ») ; brief `brief-nemeton-rotation-capital-simulation.md`, **parties A et B** et **§ 9 bis** (source : `nemetonplateforme`, `pilotage/briefs/` ; une copie préexiste dans `briefs/brief-entrant-rotation-capital-simulation.md`, **non modifiée par cette PR**) ; lot 1 `spec.md` ; lot 2 `spec-lot2.md` (révision 3) ; `contrat-flux.md` (1.0, révision 7).
* **Portée** : perte si sinistre, λ et d par aléa (calage IFN puis sinistres du sommier), règle `δ/Vc > r + Σ λ d` en fourchette, poste « pertes » du compte d'actifs, temps de rotation de référence, mesuré et net du risque, tables IFN (accroissement sur le diamètre, arbres sains ; mortalité de fond), `sinistres.csv`.
* **Hors portée** : tout code ; le **lot 4** (simulation, graphique de la traîne) ; scénarios de crise ; valeur potentielle.

## 1. Besoin

Les lots 1 et 2 disent combien le capital a varié et ce qu'il produit. Ils ne disent pas **ce que la forêt risque de perdre** ni **si ce risque change la décision**. Le propriétaire veut savoir : (1) ce qu'un sinistre de chaque aléa lui coûterait (**perte si sinistre**) ; (2) quelle perte annuelle attendue en découle, **en fourchette** (le passage score R → probabilité est le point le plus fragile, brief économique § 5) ; (3) si capitaliser ou récolter reste vrai d'un bout à l'autre de la fourchette ; (4) en combien d'années sa forêt produit son propre capital, **brut** puis **net du risque**.

## 2. Ce qui existe

Lecture du 2026-12-12 sur `origin/main` (`9d4c2358f`).

| Élément | Où | Rôle pour le lot 3 |
|---|---|---|
| `indicateur_p4_rendement_net()` | `R/indicateur_p4_rendement_net.R:134` | Sort `p4_capital`, `p4_gain_valeur`, `p4_perte_<alea>`, `p4_pertes_attendues`, `p4_taux_exige`, `p4_ecart`, `p4_decision` (`:246-251`) |
| `.p4_dommages()` | `R/indicateur_p4_rendement_net.R:41-45` | **`d_a = part_perdue_a × (1 − R_a/100)`** par aléa ; `R_a` : `min` des colonnes `_norm` (`.p4_score_alea`, `:7-39`) |
| `p4_ruine_foret()` | `R/p4_foret.R:82-108` | Perte de sinistre par aléa, `w × dom[[a]]` (`:97`), portée `systemique` somme / `localisee` max ; **λ = `p_max`** (`probabilite_horizon`, `:108` ; `pmax_a` de P4, `R/indicateur_p4_rendement_net.R:224`) |
| `p4_parametres.yml` | `inst/extdata/p4_parametres.yml:4-13` | `p_max`, `part_perdue`, `portee` par aléa ; **`provisoire: true`** ; `seuil_decision` ; `taux_exige` par vocation |
| `p4_synthese_foret()` | `R/p4_foret.R:24` | Capital total, pertes attendues à l'échelle forêt |
| IFN : production | `R/ifn_production.R:5-26` (**`IR5` en mètres**, `C13` sur écorce, `rg = 1 − (C_passé/C13)²` imputé en cascade, piège `C_passé` `:21-26`, prélèvement par revisite `VEGET5` `:14-17`), `ifn_production_ser()` `:252`, `ifn_production_reference()` `:315` | Production par SER ; **pas** d'accroissement par essence et classe |
| IFN : tables | `ifn_volume_essence_ser()` `R/ifn_tables.R:164`, `ifn_taux_prelevement()` `:333`, **`.ifn_cascade()`** `:54` | Modèle de la cascade |
| IFN : chargement | `ifn_charger()` `R/ifn_source.R:212` | **Aucune fonction ne lit la mortalité** |
| Lot 1 | `bilan_valeur_risque()` `R/vr_bilan.R:256` ; `.vr_variation_capital()` `R/vr_variation.R:56` ; `pertes` **`NA`** (`spec.md:117`) ; `sinistres.csv` réservé (`contrat-flux.md:18`, `spec.md:247`) | Le compte d'actifs reçoit ses pertes |
| Lot 2 (spec) | `spec-lot2.md` § 4.2 (accroissement net ; `pertes_naturelles` annoncé, D6), § 5.1 (format `accroissement_diametre`, colonnes D9), § 9 | Le lot 3 produit la table dans ce format |

## 3. Ce qui manque

1. λ et d calés : P4 a des `p_max` et `part_perdue` provisoires. 2. Mortalité de fond de l'IFN par essence et SER. 3. Accroissement sur le diamètre par essence et classe, arbres sains. 4. Sinistres constatés : ni contrat, ni lecture, ni calage. 5. Poste « pertes » : `NA` au lot 1. 6. Règle de décision en fourchette. 7. Temps de rotation, sous aucune lecture.

## 4. Définitions

Notations : `Vc` capital (€/ha) ; `δ` du lot 2 (€/ha/an) ; `r` taux du lot 1 ; `a` aléa ; `R_a` score normalisé (0-100, haut = bon) ; `D` durée (ans) ; `S` surface ; `V_moyen = (V_t0 + V_t1)/2` (m³/ha) et `Vc_moyen = (Vc_t0 + Vc_t1)/2` (€/ha) ; en mode référence (un inventaire), `V_moyen = V_t1`, `Vc_moyen = Vc_t1`.

### 4.1 Probabilité λ, dommage d, perte si sinistre (D22)

```
λ_a   = p_max_a                                  probabilité annuelle de sinistre de l'aléa a (comme p4_ruine_foret(), R/p4_foret.R:108)
d_a   = part_perdue_a × (1 − R_a/100)            part du capital emportée par un sinistre (.p4_dommages(), R/indicateur_p4_rendement_net.R:41-45)
ℓ_a   = λ_a × d_a                                perte annuelle attendue, en part du capital
perte_si_sinistre_a       = Vc × d_a             €/ha : ce qu'un sinistre de l'aléa a emporte
perte_attendue_annuelle   = Σ_a ℓ_a × Vc         €/ha/an
```

* **Le score R module l'ampleur d (vulnérabilité), pas la probabilité λ.** C'est la lecture de P4 ; la première rédaction de cette spec mettait `(1 − R/100)` dans λ et `part_perdue` seule dans la perte : erreur corrigée (B1). **Les fonctions existantes sont réutilisées** (`.p4_dommages()`, `.p4_score_alea()`, `p4_ruine_foret()`), **pas recodées** ; un test de non-régression garde l'égalité avec `p4_pertes_attendues`.
* Le mot « capital exposé » n'est **plus employé**. `perte_si_sinistre` est rendue par UGF, par aléa et pour la forêt (`× S`) ; `portee` (`systemique` / `localisee`) est rendue pour le lot 4.
* **Fourchette** : elle porte sur le **produit ℓ** (D25), pas sur λ seul. Avant calage : `ℓ_bas = 0,5 × ℓ_central`, `ℓ_haut = 2 × ℓ_central` (**provisoire, réglable**, sans source, dit dans le statut) [C-1]. `ℓ_haut` écrêté à `1 × d`. Après calage : § 4.3, **un seul endroit** pour dire quelle fourchette s'applique.
* Statut : `indicatif` tant que `provisoire: true` (raison `lambda_provisoire`).

### 4.2 Règle de décision en fourchette

```
écart(ℓ) = (δ − pertes_retirées(ℓ)) / Vc − r          pertes_retirées : tableau § 4.4, selon le mode de δ
```

* Pour chacune des trois bornes de ℓ : `capitaliser` si `écart > seuil_decision`, `equilibre` si `|écart| ≤ seuil_decision`, sinon l'action `si_ecart_negatif` de la vocation (mêmes règles que `p4_decision`, `R/indicateur_p4_rendement_net.R:218-220` et `:251`).
* `decision_incertaine = TRUE` si les trois décisions ne sont pas identiques ; décision affichée = celle du **central** avec la mention « change dans la fourchette », jamais la plus favorable.
* **`δ` selon son mode** (D41) : `pertes_retirées` est lu au tableau du § 4.4 (mode `p4` : `Σ ℓ_a Vc`, donc `écart = δ/Vc − Σ ℓ_a − r`) ; le **mode de δ est rendu** avec la décision. `δ` `NA` → décision `NA` (`delta_absent`).
* Sans `taux_proprietaire`, `r = taux_exige` de la vocation et la décision redonne `p4_decision` (test L3-T6).

### 4.3 Calage de ℓ sur l'IFN (D25, D26, D27)

L'IFN donne un **taux annuel de perte en volume** `m`, produit `λ × d` ; on compare des produits. **D39 : `m = m_fond + m_cata`.**

```
m(e,SER) = Σ W · V_mort(fenêtre) / fenêtre / Σ W · V_vivant        /an, volume ; m_fond + m_cata
m_cata   = part de m due aux événements (tempête, sécheresse aiguë, scolytes) ; m_fond = le reste (ligne de base)
```

* **`m_fond` va aux `pertes_naturelles` et n'est jamais compté dans les aléas** ; les aléas ne sont calés que sur **`m_cata`** (tempête : chablis IFN, D56 ; sécheresse : mortalité au-dessus de la **ligne de base de D54**). Tant que la séparation `m_fond` / `m_cata` n'est pas calculable (fenêtre de référence sans placette), pas de calage (`ifn_mortalite_absente` ou `ligne_de_base_absente`).
* **Source de `m` (D53, mission 238).** Table `ARBRE`, **par revisite** : arbre vivant à la première visite (`VEGET = 0`), état cinq ans plus tard dans `VEGET5`. Volume `V` et poids `W` **de la ligne de première visite**, clé `(IDP, A)` (comme les prélèvements, spec 040 ; `V` et `ESPAR` sont vides sur les lignes de revisite). Modalités de `VEGET5` lues dans `metadonnees.csv` de l'archive `export_dataifn_2005_2025.zip` (export du 2026-10-07) : **campagnes 2019 et suivantes** `0` vivant, `6` coupé vidangé, `7` coupé non vidangé, `1` chablis vivant, `2` chablis mort, `M` mort sur pied, `N` non retrouvé, `T` cassé sous C13 ou non retrouvé à cause d'un incident ; 2017-2018 : `0, 6, 7, A, M, N, T` ; 2015-2016 : `0, M, A, 6, N` (**`6` y est « coupé », sans distinction vidangé ou non**). **Mort sur pied = `M`** ; **chablis = `1`, `2` (`A` avant 2019)**, **à part** (l'IGN les exclut du flux de mortalité depuis les résultats 2020, méthodologie 2017-2021, p. 23) ; coupes `6`, `7` hors mortalité ; `N` et `T` : ni mort ni vivant, **comptés à part (`n_non_retrouves`), jamais en mortalité** (choix prudent). Mortalité annuelle = `Σ W·V / fenêtre`, **moyenne lissée sur cinq ans** (la date de mort n'est pas connue dans l'intervalle) ; l'IGN ne dit pas si le volume est actualisé de la croissance : **non actualisé**, dit dans le statut. **Revisites 2015 et suivantes seulement** (avant, la deuxième visite n'est pas exhaustive : documentation `IGN_DB_doc_arbre.pdf` v2.4, p. 4). **`BOIS_MORT` n'est pas la mortalité** (stock de bois mort au sol). **Pas de colonne de cause de mort** dans `ARBRE` : aucune distinction scolyte, sécheresse ou tempête. L'IGN met en garde (page dataIFN) que **les poids ne sont pas fournis dans l'export et qu'il ne faut pas en tirer des résultats d'inventaire** : `W` est recalculé par nemeton (comme pour la production), **dit dans le statut**.
* **Ligne de base (D54, convention de nemeton, provisoire et réglable ; aucune définition publiée par l'IGN).** `m_fond` = mortalité sur pied (`M`) hors coupes et hors chablis, par essence × SER, **sur la fenêtre de référence 2015-2017 de la spec 069** (avant la crise des scolytes) ; `m_cata` = (mortalité de la période courante − `m_fond`, bornée à 0) **+ flux de chablis** de la période. Fenêtre et seuil sont des paramètres ; la coupure est une **convention de nemeton**, pas une définition IGN, et le dit. Limite reprise de la spec 069 § 9 : tempête et sécheresse ne se séparent pas ici. Les scolytes sont de la mortalité sur pied (donc dans `m_cata` par l'excès), pas du chablis. Plancher de vraisemblance : 0,26 %/an (7,4 Mm³/an sur 2,8 Gm³, **calcul non publié**, période antérieure au changement de méthode de 2020).
* **Calage par multiplicateur (D25, D38).** Un multiplicateur `k` de `p_max` des aléas calés (`tempete`, `secheresse_sanitaire`) **par SER et essence**, calé sur une **vulnérabilité de référence de la SER**, pas sur la forêt :
  `k = m_cata / Σ_{a calés} p_max_a × part_perdue_a × (1 − R_ref/100)`, avec `R_ref` = moyenne des scores R de la SER si la donnée existe, **sinon `R_ref = 50`, provisoire** [C-13]. Le **R propre de chaque UGF module ensuite le niveau** : `ℓ_a,u = k × p_max_a × part_perdue_a × (1 − R_a,u/100)` (décision 6 de Pascal : la formule de P4 pèse sur le niveau). `k` peut être inférieur ou supérieur à 1 ; **pas de plancher** (Q1 retirée).
* **Fourchette après calage** : l'intervalle de confiance de `m_cata` (rapport, § 6.2) transporté par `k` (`k_bas = ic_bas/m_cata × k`, etc.). **C'est l'unique fourchette après calage.**
* **Volume contre valeur** : `m` est en volume, ℓ en part du capital (valeur) ; `part_perdue_volume` n'existe pas (§ 4.8), l'égalité est donc **approchée** ; dit dans le statut [C-2].
* **Tempête (D27)** : **D56 : repli de D27 activé.** La base DFDE (Patacca et al. 2023, *Glob Change Biol* 29:1359 ; accès gratuit, **aucune licence explicite**, pas de téléchargement) **n'est pas embarquée** ; elle sert de **contrôle d'ordre de grandeur seulement** : impact moyen sur le stock sur pied en Europe **0,23 %/an (1950-2000) puis 0,27 %/an (2001-2019)**, toutes perturbations (vent 46 %, feu 24 %, scolytes 17 % des dégâts), sans spécificité française ni par essence, sous-déclaration probable. La tempête est **calée sur les chablis IFN par essence × SER**, avec la **fenêtre affichée** ; limite : les chablis de la tempête Klaus (2009) sont exclus de la production et des prélèvements, les Landes et la Gironde sont **mal couvertes pour le vent** (`m_cata` sous-estimé). **Assurance (D57)** : 3 à 4 ‰ du capital assuré par an (Sylvassur, 2013, tempête et incendie, seuil d'indemnisation de 75 %, capital de 500 à 25 000 €/ha, garantie au-delà de 20 % de la parcelle sinistrée, sauvetage forfaitaire de 20 %, reconstitution non couverte ; *Floréal* n° 94, septembre 2013) : **contrôle de vraisemblance de la borne haute de `ℓ_tempete + ℓ_incendie`, jamais λ ni entrée de calcul** (prime TTC avec frais et marge, garanties partielles). **Gardiner et al. (2010)** : classement qualitatif des essences (épicéa et peuplier les plus vulnérables, sapin pectiné et chêne parmi les moins vulnérables, écarts confondus avec la gestion, la station et la hauteur), **aucun coefficient par essence** ; lu par son résumé seulement, texte non ouvert.
* **Contrôle national (D58)** : toujours le **couple valeur et période** : 13,1 Mm³/an, 0,5 %/an, 2013-2021 (communiqué IGN du 12/10/2023) ; 15,2 Mm³/an, 0,5 %/an, 2014-2022 (communiqué IGN du 10/10/2024) ; jamais « 0,5 % » seul (13,1/2,8 Gm³ = 0,47 % et 15,2/2,8 = 0,54 %, tous deux arrondis à 0,5 %). Le contrôle porte sur **`m_fond + m_cata` hors chablis**. Mémentos eux-mêmes non lus (communiqués lus). Un chiffre de 18,1 Mm³/an (2016-2024, 0,6 %) circule pour 2025 : **non vérifié, non cité**.
* **Biais dits dans le statut** : seuls les arbres morts encore sur pied sont comptés (un dépérissant récolté avant le passage n'y est pas) → `m` sous-estimé, surtout pour l'épicéa (`mortalite_sous_estimee_pied`) ; la fenêtre peut s'arrêter avant la crise des scolytes ; tous les arbres, pas une gestion suivie.
* **Cascade** (comme `.ifn_cascade()`, `R/ifn_tables.R:54`) : SER → GRECO → national si moins de `min_plac` placettes (30) ; niveau rendu. **Repli feuillus / résineux** (essence absente) : règle **nouvelle**, dite comme telle, niveau `groupe` rendu ; sinon `NA` (`calage_absent`), jamais zéro (D34).
* **UGF mélangée (D34)** : un `k` par essence ; la valeur de l'UGF est la moyenne des `k` **pondérée par la part de capital de chaque essence** dans l'UGF.

### 4.4 Quelle perte retirer de δ selon son mode (D24, D41, D47)

Les pertes de fond ne sont pas toutes dans δ de la même façon : **un tableau par mode**, aucune double pénalisation.

| Mode de δ | Pertes déjà dans δ | À retirer pour le net du risque | Raison rendue |
|---|---|---|---|
| **référence** (un inventaire + table sur arbres sains) | aucune (arbres sains, hors mortalité et sinistres) | `m_fond × Vc` **+** `Σ ℓ_a,u × Vc` des aléas **calés** (tempête, sécheresse ; `ℓ_a,u = k × p_max × part_perdue × (1 − R_a,u/100)`, avec le **R de l'UGF** et `k` calé sur `R_ref`, D38 : **jamais `m_cata × Vc` tel quel**) **+** `Σ ℓ_a × Vc` des aléas **non calés** (`incendie`, et `abroutissement` si inclus). **Sans `m` (IFN absent)** : tous les `ℓ` de P4 non calés, statut `indicatif`, raison `ifn_mortalite_absente` | `delta_reference_brut` |
| **mesuré, avec `sinistres.csv`** | mortalité de fond (accroissement net) ; sinistres constatés **réintégrés** (§ 4.5) | seulement les **pertes catastrophiques attendues** `Σ ℓ_a,u × Vc` des aléas calés (R de l'UGF, `k` sur `R_ref`) plus les non calés ; `m_fond` n'est pas retiré (déjà dans δ) | — |
| **mesuré, sans `sinistres.csv`** | mortalité de fond **et** pertes catastrophiques (dans la croissance résiduelle) | **central prudent (D47, § 4.2)** : retirer les pertes catastrophiques attendues `Σ ℓ_a,u × Vc` (calés avec le R de l'UGF, plus les non calés) ; **borne favorable** : rien retiré | `pertes_catastrophiques_dans_delta` ; la fourchette le dit |
| **`p4`** (`δ = p4_gain_valeur`, sans IFN ni sinistres) | aucune | `Σ ℓ_a × Vc` de tous les aléas de P4, non calés | `lambda_provisoire` |

* En **volume** (§ 5.1, § 5.3), pas de double compte : `P − m_fond × V` retire la mortalité de fond (en mode `reference` seulement, règle D121, § 5.1) ; les pertes attendues des aléas (calés avec le R de l'UGF, et non calés) se retirent à part, comme en valeur ; l'IGN rend production, mortalité et prélèvements comme trois flux.
* Chaque cas a un test chiffré (L3-T18).

### 4.5 Poste « pertes » du compte d'actifs (D31)

`spec.md` § 4.4 : `ouverture + croissance − prélèvements − pertes = clôture`, `pertes = NA` au lot 1. Le lot 3 le renseigne, **selon la nature de la perte (SEEA), pas selon la source** :

| Poste | Définition | Source |
|---|---|---|
| `pertes_catastrophiques` | sinistres au drapeau **`exceptionnel = oui`** | `sinistres.csv` (observé) |
| `pertes_naturelles` | mortalité de fond : sinistres `exceptionnel = non` observés, sinon **estimation** `m_fond × V_moyen × D × S` (m³) et `m_fond × Vc_moyen × D × S` (€) | IFN (estimé, **pour mémoire**, `indicatif`) |

* **Identité** : `croissance = clôture − ouverture + prélèvements + pertes_catastrophiques` ; `croissance_brute = croissance + pertes_naturelles` (affichage « avant mortalité de fond »). **Unités** : les montants par hectare (€/ha, m³/ha) se multiplient par `S` pour passer au compte de l'UGF (€, m³) ; les postes du compte sont en € et m³ **totaux**, rendus aussi par hectare.
* **Écart avec le SEEA (D46)** : le SEEA tient la croissance brute et les pertes naturelles en **lignes distinctes** du compte ; l'identité retenue ici garde la croissance **nette** de la mortalité de fond (comme le lot 2, D6) et ne rend la mortalité de fond qu'en ligne « pour mémoire » ; l'écart est voulu (le sommier n'observe pas la mortalité de fond).
* **`exceptionnel` (D46)** : déclaré par le gestionnaire dans le sommier ; **par défaut `oui`** pour `tempete`, `incendie` et crise de scolytes, **`non`** pour les autres.
* **Effet sur le lot 2** : δ mesuré = δ du lot 2 + `pertes_catastrophiques / (S × D)`. **Amendement du lot 2** : `production_valeur()` lit `pertes_catastrophiques` quand elles existent ; sinon inchangé.
* **Pas de double compte** [C-4, corrigé] : en **volume**, `pertes_naturelles_vol = max(0, estimées_m³ − volume_sinistré_m³ des sinistres de même cause)` ; en **valeur**, `max(0, estimées_€ − perte_stock_€ des mêmes sinistres)`. Deux calculs séparés, jamais de m³ soustraits à des euros.
* Fichier absent, ou non `exhaustif` : `pertes_catastrophiques = NA`, jamais `0`.

### 4.6 Calcul de la perte d'un sinistre

Un sinistre `i` : volume sinistré `V_i` (m³), essence `e`, volume récupéré `V_rec,i` (m³ ≤ `V_i`, défaut 0), valeur récupérée `W_i` (€, ventes), **indemnité d'assurance** `A_i` (€, défaut 0, D29), prix de la grille de `t1` `Pu_e` (lot 1).

```
valeur_saine_i   = V_i × Pu_e
s_i              = W_i / valeur_saine_i                 sans indemnité
s_i^assure       = (W_i + A_i) / valeur_saine_i         avec indemnité
perte_totale_i   = valeur_saine_i − W_i                 (hors indemnité)
perte_stock_i    = (V_i − V_rec,i) × Pu_e               sort du capital sans retour : « pertes » du compte
decote_i         = V_rec,i × Pu_e − W_i                 hors compte d'actifs
perte_totale_i   = perte_stock_i + decote_i
```

* `V_rec,i` passe par les **prélèvements** du lot 1 (lots exploités), valorisé à la grille ; la décote est donc hors compte (pas de double compte).
* **`s_i` ne sert qu'à passer du volume touché à la perte** (D23) ; la sévérité observée est `d_obs` (§ 4.7).
* **Mode de vente (D35)** : `mode_vente` ∈ `sur_pied`, `faconne`. `s_i` n'est calculé que si `W_i` et `Pu_e` sont au **même niveau** (bois sur pied) ; en `faconne`, `s_i = NA` (`prix_non_comparable`) tant qu'aucune grille façonnée n'existe : **évite `s > 1`**. `s_i > 1` malgré tout : gardé, avertissement `nemeton_vr_sinistre_s_superieur_a_1`.
* **Assurance (D29)** : `indemnite_assurance_eur` facultative (HT, déflatée) ; statut `foret_assuree` quand renseignée ; les deux `s` sont rendus.
* `V_rec,i` absent : 0, `volume_recupere_absent` ; `Pu_e` absent : `NA` + `nemeton_vr_sinistre_prix_absent` ; **`V_i` > stock de l'UGF** : `nemeton_vr_sinistre_volume_superieur_stock` (D35).

### 4.7 Calage sur les sinistres (décisions 6 et 7 ; D23, D42, D48)

* **Événement** : les sinistres d'un même `id_evenement` (une crise sur plusieurs exercices) sont regroupés.
* **Sévérité observée** par événement : `d_obs = perte_totale / (Vc_avant × S)`, **`Vc_avant` = capital avant l'événement** ; **échelle de la forêt pour un aléa `systemique`**, de l'UGF pour un aléa `localisee`.
* **Fréquence** : pour un aléa **`systemique`, pas de calage de λ sur la forêt** (un seul réalisé par événement, série trop courte) : **λ vient de la source régionale** (DFDE ou IFN, § 4.3) ; **seul `d` est calé** sur le sommier. Pour un aléa `localisee` : `λ_obs` par **UGF-année** (UGF-années touchées / UGF-années observées).
* **Période d'observation** : tirée **du descripteur seulement** (`annees_observees`, **obligatoire pour caler**, sinon `periode_observation_absente`).
* **Crédibilité de Bühlmann, deux constantes (D42)** : `Z_λ = n/(n + k_freq)` (`n` en **années**, ou UGF-années) et `Z_d = n_ev/(n_ev + k_sev)` (`n_ev` en **événements**) ; `λ_cal = Z_λ λ_obs + (1 − Z_λ) λ_P4` ; `d_cal = Z_d d_obs + (1 − Z_d) d_P4`. **`k_freq = 50` ans et `k_sev = 5` événements : provisoires, réglables, sans valeur sourcée** (choix de l'orchestrateur, à revoir) ; Bühlmann (1967) cité, non relu.
* **Décision 7** : `part_perdue` reste par aléa (provisoire) ; affinée par essence seulement sur source écrite (aucune ; Gardiner et al. 2010 à lire) ; l'écart avec P4 est rendu.
* **Intervalle de la fréquence** (taux de Poisson, `k` événements pour une exposition `n`) : **Garwood (1936), exact** : `[χ²(2,5 % ; 2k)/2 ; χ²(97,5 % ; 2(k+1))/2] / n`. **Wilson (1927)** reste pour une **proportion** (Brown, Cai et DasGupta 2001, *Stat Sci* 16:101) ; Routledge (1980) non vérifié. **Hypothèse dite dans le statut** : tirage aléatoire simple des placettes (variance § 6.2) et années indépendantes.

### 4.8 Volume et valeur séparés

`p4_parametres.yml` ne porte qu'une `part_perdue` (valeur). Aucune `part_perdue_volume` n'est inventée : le volume net l'utilise comme **borne haute des pertes en volume**, raison `part_perdue_volume_absente` [C-6]. Remplacée par `(V_i − V_rec,i)/V_i` mesuré dès que les sinistres existent.

### 4.9 L'abroutissement

Il touche les semis, pas le capital sur pied. Il reste dans P4 ; **exclu par défaut de la rotation nette** (`aleas_rotation = incendie, tempete, secheresse_sanitaire`), réglable [C-7, Q4].

## 5. Temps de rotation

Tous les temps rendent `bas` / `central` / `haut`, leur `source` et leur statut. Dénominateur (D37, Q6) : **`Vc_t1` en mode référence, `Vc_moyen` en mode mesuré** ; **`T = 1/taux_de_fonctionnement` dans les deux modes** (lot 2, L2-T12).

### 5.1 En volume (partie A)

```
T_vol_brut = V / P
T_vol_net  = V / (P − m_fond × V)     mortalité de fond seule retirée (D24) ; P : production, m_fond : § 4.3
```

* **Règle D121 (décision de Pascal du 2026-12-15, comme D120 du lot 4)** : `m_fond × V` n'est retiré (`T_vol_net`, net du fond, net du risque) que si la croissance vient d'une **référence** (`mode_delta = reference`). Avec une croissance mesurée entre deux inventaires (`mesure_*`) ou en mode `p4` (même règle que D120), elle est déjà nette de la mortalité : rien n'est retiré, `net_fond = brut`, raison `mortalite_fond_non_retiree_hors_reference` ; `m_fond` et `niveau` restent rendus. En valeur, la règle était déjà celle-ci (§ 5.3).
* `P` : `ifn_production_domaines()` pour l'UGF, à défaut `ifn_production_reference()` ; incertitude propagée : `T_bas = V/P_haut`, `T_haut = V/P_bas`. Champ `nature` lu : synthétique → `indicatif` (`production_synthetique`).
* Libellé « de référence » ; remplacé par « mesuré » avec deux inventaires, l'**écart** rendu.

### 5.2 En valeur (partie A, D30, D43)

* **De référence** (décision 4 de Pascal du 2026-12-12 **respectée à la lettre**) : `T_val_ref = Vc_t1 / δ_ref`, calculé **seulement** avec une table d'accroissement sur arbres sains **ET** une mercuriale **par classe ET qualité**. **Amendement du lot 2 (D43)** : le prix par classe est la **moyenne des prix par qualité pondérée par les volumes par qualité** quand ils sont connus (inventaire ou lots du sommier) ; sinon raison **`qualite_non_ventilee`** et `NA` pour `T_val_ref`. Sans table : `table_accroissement_absente` ; sans mercuriale : `mercuriale_classe_qualite_absente`. Une grille FFB seule ou une grille par classe sans qualité ne suffit pas. La colonne `qualite` reste ignorée du lot 2 tant que la licence de `PUafi` est bloquante : `T_val_ref` est donc `NA` en production tant qu'aucune mercuriale par qualité n'est embarquée (testé avec une mercuriale injectée).
* **Mesuré** : `T_val_mes = Vc_moyen / δ_mes`, **seulement avec un δ mesuré (deux inventaires)** ; avec un seul inventaire : `NA`, raison `second_inventaire_absent`. Statut du lot 2 repris.

### 5.3 Net du risque (partie B)

```
T_net = Vc / (δ − pertes_retirées)          pertes_retirées : tableau § 4.4, selon le mode de δ
```

* Sans calage ni IFN (mode `p4`, δ = `p4_gain_valeur`, tous aléas) : `T_net = 1/(p4_rendement_brut − p4_pertes_attendues)` (L3-T19).
* Trois temps (ℓ bas / central / haut). Si `δ ≤ pertes_retirées` : `NA`, `rotation_infinie`, jamais négatif ni infini.
* Volume net du risque : `T_net_vol = V / (P − m_fond × V − Σ ℓ_a,u × V)` ; `Σ ℓ_a,u` = aléas calés (R de l'UGF) et non calés, avec la part perdue de § 4.8 ; **la mortalité de fond n'est retirée qu'une fois**, et seulement en mode `reference` (§ 5.1, D121).
* Statut `indicatif` : `lambda_provisoire`, `part_perdue_volume_absente`, `accroissement_sains_borne_haute` (croissance de bons arbres : temps le plus court possible), `production_synthetique`.

## 6. Tables de référence IFN

### 6.1 Accroissement sur le diamètre par essence et classe — arbres sains

* **Fonction** : `ifn_accroissement_diametre(ser = NULL, greco = NULL, campagne = NULL, sains = TRUE, min_plac = 30)`.
* **Source** : `ARBRE` : `IR5`, `C13`, `ESPAR`, `W`, `IDP` (`R/ifn_production.R:84`). **Imputation reprise de `R/ifn_production.R:93-106`**, pas réécrite : `C_passé = C13 × sqrt(1 − rg)` recalculé ; `IR5` équivalent `(C13 − C_passé)/(2π)`.
* **Calcul** : par arbre, `D = C13/π`, `Δd = 2 × IR5 / 5` (m/an ; `× 100` cm/an, soit `40 × IR5` avec `IR5` en m). **Classe (D32) : au début de l'intervalle**, `D_passé = C_passé/π = D − 200 × IR5` (cm), borne inférieure `5 × floor(D_passé/5)` : l'accroissement sert à projeter la tige vers la classe suivante. Moyenne pondérée par `W` par essence × classe × SER, avec `n_arbres` et `n_placettes`, cascade SER → GRECO → national.
* **Conventions (D9 du lot 2)** : `convention_classe = borne_inf` ; `grandeur = diametre` ; **`ecorce = sur_ecorce` (D33, Q5 tranchée)** : **c'est la convention du code** (`R/ifn_production.R:94`, `C_passé = C13 − 2π IR5`, `C13` sur écorce) ; **D55 (lu dans `IGN_DB_doc_arbre.pdf` v2.4 du 14/10/2025, p. 9, rubrique IR5)** : IR5 est « l'épaisseur cumulée des 5 derniers cernes annuels entièrement formés », mesurée « sur une carotte de bois prélevée à la tarière de Pressler », en mètres dans la table ; **le mot « écorce » n'y figure pas**. Un cerne est du bois : IR5 est donc **sous écorce par nature (déduction, non écrite par l'IGN)**, alors que `C13` est une circonférence au ruban sur écorce. `C13 − 2π·IR5` **sous-estime donc légèrement la production** (l'épaississement de l'écorce n'est pas retranché ; `C_passé` trop grand), ampleur non quantifiée (épaisseur d'écorce par essence, pas de source) : **biais connu, signalé, non corrigé** ; statut inchangé (D33) ; **pas de statut `indicatif` pour cette seule raison** ; `source` = « IFN, campagne <année>, arbres sains, IR5 imputé ». Sortie **exactement** au format `accroissement_diametre` du lot 2.
* **Filtre « arbres sains »** (Pascal, 2026-12-12) : vivants, sans accident, moins de 25 % de branches mortes, en pleine lumière — définition de PPtools `IFNacctD()` **citée, aucun code repris** (PPtools GPL-2, `nemeton` GPL-3). Seuil réglable. **Colonnes lues (mission 238, `ARBRE.csv` et `metadonnees.csv` de l'export 2005-2025)** : accident = `ACCI` (nature de l'accident de l'arbre vivant ; « sans accident » = `ACCI = 0`, p. 7 et 10 de la doc) ; **branches mortes = `MORTB`**, classes sur la moitié supérieure du houppier (p. 10) : jusqu'en 2018 `0` moins de 5 %, `1` 5 à 25 %, `2` 25 à 50 %, `3` 50 à 95 %, `4` plus de 95 % ; 2019-2020 six classes (`0` <5 %, `1` 5-25 %, `2` 25-50 %, `3` 50-75 %, `4` 75-95 %, `5` >95 %) ; depuis 2021 mêmes classes plus `X` non observable. **Seuil « moins de 25 % de branches mortes » = `MORTB` ∈ {0, 1}** (les trois jeux de codes concordent sur ces deux classes) ; `X` exclu. **Éclairement = `LIB`** (taux de couvert libre, p. 6) : `0` nul, `1` inférieur à 2/3, `2` supérieur à 2/3 ; **« pleine lumière » = `LIB = 2`**, et la doc précise que `LIB` ne donne **pas** d'information directe sur la position sociale. **Il n'existe pas de colonne `DEPERIS`** dans `ARBRE` (le protocole de dépérissement, intégré depuis les résultats 2024 d'après le communiqué IGN du 10/10/2024, n'a pas de colonne dans cet export) : `MORTB` est la seule mesure de dépérissement du houppier. Colonne absente : **erreur `nemeton_ifn_filtre_sain_indisponible`** [C-9].
* **Conséquences dites** : borne **haute** de croissance ; non comparable à `ifn_production_ser()` (tous arbres), l'écart se mesure (L3-T25) ; recrutement (< 7,5 cm) absent.

### 6.2 Mortalité de fond par essence (D26)

* **Fonction** : `ifn_mortalite(ser = NULL, greco = NULL, campagne = NULL, min_plac = 30, fenetre_ans = 5)`.
* **Source : tranchée (D53, mission 238)** : table `ARBRE`, revisites 2015 et suivantes, `VEGET` / `VEGET5` (§ 4.3 pour les codes, le volume de première visite et la clé `(IDP, A)`), comme les prélèvements (`R/ifn_production.R:14-17`) ; **pas `BOIS_MORT`**. Colonne absente : `nemeton_ifn_mortalite_colonne`. `m_pied` = `M` ; `m_chablis` = `1`, `2` (`A` avant 2019) ; `m_total = m_pied + m_chablis` ; **`m_fond` et `m_cata` : § 4.3 (D54)**.
* **Sortie** : par essence × SER (cascade) : `m_pied`, `m_chablis`, `m_total` (`/an`, volume), `se`, `ic_bas`, `ic_haut`, `n_placettes`, `niveau`, `campagne`, `fenetre_ans`, `source`. **La période est un paramètre affiché.**
* **Variance** : estimateur de rapport sur les placettes, `Var(R̂) = Σ (y_i − R̂ x_i)² / (n (n − 1) x̄²)` ; `R̂ ± t(n−1) SE`, borné à 0 ; suppose un **tirage aléatoire simple** (dit dans le statut).
* **Contrôle national (écrit dans L3-T25, pas dans le code ; D58)** : le couple valeur et période, **13,1 Mm³/an, 0,5 %/an, 2013-2021** (communiqué du 12/10/2023) ou **15,2 Mm³/an, 0,5 %/an, 2014-2022** (communiqué du 10/10/2024), **à comparer à la période des campagnes utilisées** (D49), hors chablis. L'ordre de grandeur du brief (0,31 %/an, 2008-2019, copie DataForet) ne sert à rien d'autre qu'à situer l'échelle.

## 7. `sinistres.csv` et amendement du contrat des flux (D29, D31, D35)

Le contrat passe de **1.0 à 1.1** (additif ; un paquet 1.0 sans sinistres reste valide). Règle (4) : la ressource n'est reconnue que si le descripteur la déclare (`name: sinistres`).

| Colonne | Type | Obl. | Règle |
|---|---|---|---|
| `id_sinistre` | texte | oui | unique ; doublon → **`nemeton_vr_contrat_doublon`** (réutilisé, D44) |
| `id_evenement` | texte | non | regroupe une crise sur plusieurs exercices (§ 4.7) |
| `date_evenement` | date | oui | `exercice` = année, comme les flux |
| `alea` | texte | oui | `incendie`, `tempete`, `secheresse_sanitaire`, `autre` ; inconnu : avertissement `nemeton_vr_contrat_alea_inconnu`, non calé |
| `exceptionnel` | booléen | oui | `oui` → perte catastrophique ; `non` → perte naturelle (§ 4.5) |
| `ug_uuid` | UUID | non | **rattachement comme `contrat-flux.md:59,135`** : `ug_uuid` vide = forêt ; `correspondance_ugf.csv` fait le lien avec les `id_ugf` de l'inventaire ; **`ug_uuid` absent de `correspondance_ugf.csv` → erreur `nemeton_vr_contrat_ugf`** (`contrat-flux.md:87,115`, D44) |
| `essence` | texte | non | code à quatre lettres |
| `surface_ha` | nombre | non | ≥ 0 |
| `volume_sinistre_m3` | nombre | oui | ≥ 0 ; ≤ stock de l'UGF (`nemeton_vr_sinistre_volume_superieur_stock`) ; `NA` : ne compte pas (`nemeton_vr_sinistre_sans_volume`) |
| `volume_recupere_m3` | nombre | non | 0 ≤ … ≤ sinistré ; sinon `nemeton_vr_contrat_sinistre_volume` |
| `mode_vente` | texte | non | `sur_pied`, `faconne` (§ 4.6) |
| `valeur_recuperee_eur` | nombre | non | ≥ 0, HT, déflatée ; vide + `id_flux` : montant HT du flux |
| `indemnite_assurance_eur` | nombre | non | ≥ 0, HT, déflatée |
| `id_flux` | texte | non | absent de `flux` : **refus** (règle 1) |
| `corrige_id` | texte | non | **même type que `id_sinistre` (D74)** : `id_sinistre` de l'entrée remplacée ; la correction **suit** l'entrée courante (règle 3) ; orphelin : avertissement |
| `commentaire` | texte | non | libre |

* **Descripteur** : `exhaustif` (booléen) ; `annees_observees` (**obligatoire pour caler**, § 4.7).
* **`sommieR`** : aucune table de sinistres au registre 7 (`contrat-flux.md:8-9`) : mission à définir (annexe A). `contrat-flux.md` : § 1 (« lu depuis 1.1 »), nouveau § des colonnes, avertissements ajoutés, journal des versions.

## 8. Fonctions proposées

```r
risque_valeur(ugf, production = NULL, bilan = NULL, sinistres = NULL, mortalite = NULL,
              parametres = NULL, taux_proprietaire = NULL, statut_foret = NULL, date_calcul = NULL)
temps_rotation_capital(ugf, production = NULL, accroissement_diametre = NULL, prod_ifn = NULL,
                       mortalite = NULL, mercuriale = NULL, aleas_rotation = NULL, parametres = NULL)
ifn_accroissement_diametre(...)   # § 6.1
ifn_mortalite(...)                # § 6.2
```

* `ugf` : sortie de P4 ou résultat de `bilan_valeur_risque()` / `production_valeur()`. **Pas de dépendance à `sommieR`** (L3-T26).
* Paramètres : `inst/extdata/vr_risque_parametres.yml` (nouveau, **`provisoire: true`**) : `facteur_ell_bas`, `facteur_ell_haut`, `k_freq` (50 ans), `k_sev` (5 événements), `R_ref` (50), `branches_mortes_max`, `min_plac`, `fenetre_ans`, `aleas_rotation`. Aucune valeur de `p4_parametres.yml` dupliquée ; lecture par `p4_parametres()`.
* Retour de `risque_valeur()` : `ell` (bas / central / haut par aléa), `perte_si_sinistre`, `perte_attendue_annuelle` (trois bornes), `decision` (trois bornes, `decision_incertaine`), `pertes`, `calage` (IFN, sommier, niveau, `k`), `statut`, `indicatif_raisons`. Retour de `temps_rotation_capital()` : § 5. **D73** : `mortalite` (sortie de `ifn_mortalite()` : `m_fond`, `m_cata` par essence) est un argument de `temps_rotation_capital()` comme de `risque_valeur()` ; `NULL` = mode sans mortalité (pas de `m_fond` retiré, tous les `ℓ` de P4 non calés), statut `indicatif`, raison `ifn_mortalite_absente` (§ 4.4, L3-T18 d).
* Documentation à la main (`NAMESPACE`, `man/*.Rd`, sans `devtools::document()`).

## 9. Cas limites

| Cas | Comportement |
|---|---|
| `*_norm` d'un aléa absent | ℓ de l'aléa `NA`, somme `NA`, décision `NA` ; jamais zéro |
| Colonne brute `Ri` sans `Ri_norm` | erreur de P4 conservée |
| δ `NA` ; `Vc` nul ou `NA` | décision / rotation `NA` |
| `δ ≤ pertes_retirées` | `rotation_infinie` |
| Sans sinistres | `pertes_catastrophiques = NA` (≠ 0) ; pas de calage sommier |
| Sinistres vide, `exhaustif = true` | `0` |
| Sinistre sans prix ; hors période ; `mode_vente = faconne` | `NA` + avertissement ; ignoré et listé ; `s_i = NA` |
| Calage sommier sans `annees_observees` | pas de calage, `periode_observation_absente` |
| IFN : essence absente | cascade, puis repli groupe (règle nouvelle), puis `NA` |
| Colonne `accident` absente | erreur `nemeton_ifn_filtre_sain_indisponible` |
| T_val de référence sans mercuriale classe × qualité | `NA`, `mercuriale_classe_qualite_absente` |
| Production `synthetique` | `indicatif` |

## 10. Tests d'acceptation chiffrés

Jeu **L3-A** (reprend L2-A, `spec-lot2.md` § 10) : `U1`, 10 ha, `CHSE`, `V_t1 = 460 m³` (**46 m³/ha**), `Vc_t1 = 35 400 €` (**3 540 €/ha**), `Vc_t0 = 26 800 €`, grille L2-A (prix moyen pondéré par le volume `35 400/460 = 76,9565 €/m³`), δ de référence **121,36813 €/ha/an** (L2-T1), `r = 0,02`, `D = 5,002053`. Scores : **R1 = 80, R2 = 50, R3 = 60, R4 = 100** (`_norm`). Paramètres P4 par défaut. Chiffres **recalculés par script** (reprise 1) ; le `testeur` les recalcule avant de les figer.

| N° | Cas | Attendu |
|---|---|---|
| L3-T1 | **λ, d, ℓ par aléa** (L3-A) | λ = `p_max` : 0,02 / 0,03 / 0,01 / 0,02 ; `d = part_perdue × (1 − R/100)` : tempête `0,5 × 0,5 = 0,25`, sécheresse `0,4 × 0,4 = 0,16`, incendie `0,8 × 0,2 = 0,16`, abroutissement `0,1 × 0 = 0` ; `ℓ = λ d` : **0,0050 ; 0,0048 ; 0,0016 ; 0** |
| L3-T2 | **Perte attendue annuelle** | `Σ ℓ = 0,0114` ; `× 3 540 = 40,356 €/ha/an` ; **égal à `p4_pertes_attendues × Vc`** à 1e-9 (réutilisation de `.p4_dommages()`) |
| L3-T3 | **Perte si sinistre** `Vc × d` | tempête **885 €/ha**, sécheresse **566,4**, incendie **566,4**, abroutissement **0** ; × 10 ha pour la forêt (8 850 ; 5 664 ; 5 664 ; 0) |
| L3-T4 | **Décision en fourchette**, **δ de mode `p4`** : `δ = 300` (`p4_gain_valeur`), `Vc = 10 000` (`δ/Vc = 0,03`), `r = 0,02`, vocation `production` (`recolter`, seuil 0,005) | `écart = (δ − Σℓ Vc)/Vc − r` : central `0,03 − 0,0114 − 0,02 = −0,0014` → `equilibre` ; bas (`Σℓ = 0,0057`) : `+0,0043` → `equilibre` ; haut (`0,0228`) : `−0,0128` → **`recolter`** ; `decision_incertaine = TRUE`, affichée `equilibre` avec la mention ; mode de δ rendu |
| L3-T5 | Décision stable | `δ = 500` : `capitaliser` aux trois bornes, `decision_incertaine = FALSE` |
| L3-T6 | **Sans `taux_proprietaire`** (mode de δ `p4`) | `r = taux_exige` ; décision = `p4_decision` sur le même jeu ; mode de δ rendu |
| L3-T7 | **Mortalité IFN** (deux placettes de poids égaux ; A : `V_vivant = 200`, mort sur pied ≤ 5 ans `2`, chablis 0 ; B : `300`, `1,5`, chablis `3`) ; `min_plac = 2` | `m_pied = 3,5/5/500 = 0,0014` ; `m_chablis = 3/5/500 = 0,0012` ; **`m_total = 0,0026`** ; **l'erreur type porte sur `m_total`** : `y` annualisés `0,4` et `0,9`, `Σ(y − R̂x)² = 0,0288`, `SE² = 0,0288/(2 × 1 × 250²) = 2,304e-7`, **`SE = 4,8e-4`** ; `t(1) = 12,7062` ; **intervalle `[0 ; 0,008699]`** (borne basse écrêtée à 0) ; niveau `ser` |
| L3-T8 | **Cascade et UGF mélangée** | `min_plac = 30` avec 2 placettes → `greco` puis `national`, niveau rendu ; essence absente → groupe (règle nouvelle, niveau `groupe`) puis `NA` ; UGF 60 % / 40 % de capital, `k` 1,5 et 1,0 → `k_UGF = 0,6 × 1,5 + 0,4 × 1,0 = 1,3` |
| L3-T9 | **Calage par multiplicateur sur la SER** (D38, D39) : `R_ref = 50` (provisoire, pas de moyenne de SER) ; aléas calés tempête + sécheresse ; `Σ p_max × part_perdue × (1 − R_ref/100) = 0,02 × 0,5 × 0,5 + 0,03 × 0,4 × 0,5 = 0,005 + 0,006 = 0,011` ; `m_fond = 0,0010` à part | `m_cata = 0,0165` → **`k = 1,5`** ; **R propre de L3-A** (R2 = 50, R3 = 60) : `ℓ_tempete = 1,5 × 0,005 = 0,0075`, `ℓ_secheresse = 1,5 × 0,0048 = 0,0072` ; incendie inchangé `0,0016` ; `Σℓ = 0,0163` ; une UGF de R plus bas a un ℓ plus haut (le niveau suit son R) ; `m_cata = 0,011` → `k = 1` ; `m_cata = 0,0055` → `k = 0,5` (pas de plancher) ; **`m_fond` n'apparaît dans aucun ℓ** (il va aux `pertes_naturelles`) ; sans `R_ref` de SER : `R_ref = 50`, raison `r_ref_provisoire` |
| L3-T10 | **Sinistre** (`Pu = 80 €/m³` prix unique, `CHSE`) : `V = 50 m³`, `V_rec = 30`, `W = 1 600 €`, `mode_vente = sur_pied` | `valeur_saine = 4 000` ; `s = 0,4` ; `perte_totale = 2 400` ; `perte_stock = 1 600` ; `decote = 30 × 80 − 1 600 = 800` ; `1 600 + 800 = 2 400` ; avec `indemnite_assurance_eur = 1 000` : `s^assure = 0,65` |
| L3-T11 | **Poste « pertes » et δ** (L2-T5 + sinistre `V = 50`, `V_rec = 30`, `W = 1 600`, grille L2-A : `Pu = 76,9565`) ; **jeu d'essai : le second lot de 30 m³ récupéré est sans classe, au prix moyen, rattaché par l'`id_flux` de la vente de 1 600 €** | `valeur_saine = 3 847,83` ; `s = 0,4158` ; `perte_stock = 20 × 76,9565 = 1 539,13` ; `decote = 2 308,70 − 1 600 = 708,70` ; les 30 m³ récupérés passent par les prélèvements : `2 100 + 2 308,70 = 4 408,70` ; `croissance = 35 400 − 26 800 + 4 408,70 + 1 539,13 = 14 547,83` ; **δ = 14 547,83/(10 × 5,002053) = 290,8371 €/ha/an (confirmé, D40)** ; identité `26 800 + 14 547,83 − 4 408,70 − 1 539,13 = 35 400` ; **sans fichier** (le lot de 30 m³ reste un prélèvement, `pertes = NA`) : `croissance = 8 600 + 4 408,70 = 13 008,70`, **δ = 260,0671 €/ha/an**. La valeur 245,8990 de D28 est **retirée** (erreur de l'orchestrateur : `12 300/(10 × 5,002053)`, perte à 80 €/m³ sans les 30 m³ en prélèvements) |
| L3-T12 | **Fichier vide** | `exhaustif = true` → `pertes = 0` ; sans `exhaustif` → `NA` |
| L3-T13 | **Calage sommier** (D42, D48 ; `k_freq = 50`, `k_sev = 5`) : (i) 1 tempête (`perte_totale = 2 247,83`), `Vc_avant = 3 540 €/ha`, `S = 10`, `annees_observees = 12` ; (ii) 1 incendie `localisee` sur 5 UGF × 12 ans | (i) **systémique : λ non calé** (source régionale, `λ = 0,02`) ; `d_obs = 2 247,83/(3 540 × 10) = 0,063498` ; `Z_d = 1/6` ; `d_cal = 0,063498/6 + (5/6) × 0,25 = 0,218916` ; (ii) `n = 60` UGF-années, `λ_obs = 1/60 = 0,016667` ; `Z_λ = 60/110 = 0,545455` ; `λ_cal = 0,545455 × 0,016667 + 0,454545 × 0,01 = 0,013636` ; **intervalle de Garwood** de `k = 1`, `n = 60` : `[0,000422 ; 0,092861]` ; sans `annees_observees` : pas de calage, `periode_observation_absente` |
| L3-T14 | **`s_obs`** (3 sinistres : `ΣW = 6 000`, `Σ valeur_saine = 15 000`, indemnités 1 500) | `s_obs = 0,4` ; avec indemnité `0,5` ; `foret_assuree` ; écart avec `part_perdue_tempete` rendu |
| L3-T15 | **Contrat 1.1** | `volume_recupere > volume_sinistre` → `nemeton_vr_contrat_sinistre_volume` ; `id_flux` absent → refus ; aléa inconnu → avertissement, non calé ; `ug_uuid` absent de `correspondance_ugf.csv` → erreur **`nemeton_vr_contrat_ugf`** ; `ug_uuid` de type UUID, `corrige_id` du type de `id_sinistre` (texte, D74) ; doublon d'`id_sinistre` → `nemeton_vr_contrat_doublon` (réutilisé) ; volume > stock → `nemeton_vr_sinistre_volume_superieur_stock` ; `corrige_id` suit l'entrée courante ; `id_evenement` regroupe 2 exercices en 1 événement ; paquet 1.0 valide |
| L3-T16 | **T_vol** (`V = 46`, `P = 0,8`, `P_bas = 0,6`, `P_haut = 1,0`, `m_fond = 0,0010`) | brut `46/0,8 = 57,5` ; **net de la mortalité de fond `46/(0,8 − 0,0010 × 46) = 46/0,754 = 61,0080 ans`** ; fourchette `[46/(1,0 − 0,046) = 48,2180 ; 46/(0,6 − 0,046) = 83,0325]` ; **net du risque** (L3-A, `Σℓ_a,u = 0,00142545 + 0,0016 = 0,00302545`, `× 46 = 0,139171`) : `T_net_vol = 46/(0,8 − 0,046 − 0,139171) = 74,8175 ans` ; synthétique → `indicatif` |
| L3-T17 | **T_val de référence** (D30, D43) : **mercuriale injectée, une seule qualité aux prix 70, 90, 100 (classes 40, 45, 50)** | prix par classe = prix de l'unique qualité (moyenne pondérée triviale) → δ de référence **121,36813** ; `T = 3 540/121,36813 = 29,1675 ans` ; deux qualités sans volumes par qualité : `NA`, **`qualite_non_ventilee`** ; avec volumes par qualité : moyenne pondérée ; grille par classe sans qualité : `NA`, `mercuriale_classe_qualite_absente` ; FFB : `NA` ; sans table : `table_accroissement_absente` |
| L3-T18 | **T_net par mode de δ** (D24, D38, D39, D47) ; L3-A, `m_fond = 0,0010`, `m_cata = 0,0016`, `k = 0,0016/0,011 = 0,145455`, `ℓ` calés avec le R de L3-A : `0,145455 × (0,005 + 0,0048) = 0,00142545` | **(a) référence** : retire `m_fond × Vc = 3,54` + calés `0,00142545 × 3 540 = 5,04609` + incendie `0,0016 × 3 540 = 5,664` = **14,25011** ; `δ_net = 107,11802` ; **`T = 3 540/107,11802 = 33,0477 ans`**. **(b) mesuré avec sinistres, calé** (L3-T11, `δ = 290,8371`, `Vc_moyen = 3 110`) : retire `(0,00142545 + 0,0016) × 3 110 = 9,40916` (pas de `m_fond`) ; `T_brut = 10,6933` ; `δ_net = 281,42794` ; **`T_net = 11,0508 ans`** ; (b') non calé (`Σℓ = 0,0114`) : `3 110/255,3831 = 12,1778`. **(c) mesuré sans sinistres** (L2-T5, `δ = 213,9122`) : central prudent, retire `9,40916` : `δ_net = 204,50304`, **`T = 15,2076 ans`** ; borne favorable (rien retiré) `14,5387` (= `1/taux`) ; raison `pertes_catastrophiques_dans_delta`. **(d) référence sans `m`** (IFN absent) : retire `Σℓ = 40,356` ; `δ_net = 81,01213` ; **`T = 43,6972 ans`**, `indicatif`, `ifn_mortalite_absente`. **(e) mode `p4`** : `T = 1/(p4_rendement_brut − p4_pertes_attendues)` |
| L3-T19 | **Abroutissement et lien P4** | `R4 = 50` : `d = 0,05`, `ℓ = 0,001` ; mode référence (cas (a) de L3-T18) avec abroutissement inclus : retire `14,25011 + 3,54 = 17,79011`, `δ_net = 103,57802`, **`T = 34,1771 ans`** ; par défaut exclu : `33,0477` ; **mode `p4`** (tous aléas, sans calage, `δ = p4_gain_valeur`) : `T_net = 1/(p4_rendement_brut − p4_pertes_attendues)` |
| L3-T20 | **`δ ≤ pertes_retirées`** | `NA`, `rotation_infinie` |
| L3-T21 | **Table d'accroissement, arbres sains** (5 arbres `W = 10`, `CHSE`, une SER ; A : `D = 42`, `IR5 = 0,004` ; B : `D = 42`, `0,006` ; C : `D = 47`, `0,005` ; E : `D = 41`, `0,001`, dépérissant ; **F : `D = 45,5`, `IR5 = 0,005`, sain**) | `Δd = 40 × IR5` : `0,16 ; 0,24 ; 0,20 ; 0,04 ; 0,20` (A, B, C, E, F) ; classes **au début d'intervalle** `D − 200 IR5` : A 41,2, B 40,8, C 46,0, E 40,8, **F 44,5 → classe 40 (et non 45 comme avec le diamètre actuel, D32)** ; classe 40 **sains** `(0,16 + 0,24 + 0,20)/3 = 0,20` (`n_arbres = 3`) ; classe 45 : `0,20` (`n_arbres = 1`, C seul) ; avec la classe du diamètre actuel (non retenue) : `n = 2` et `2` ; **sans filtre** classe 40 (A, B, E, F) : `(0,16 + 0,24 + 0,04 + 0,20)/4 = 0,16` (`n_arbres = 4`) ; colonnes D9 présentes ; `convention_classe = borne_inf`, `grandeur = diametre`, **`ecorce = sur_ecorce`** |
| L3-T22 | **Arbre imputé** (sans `IR5`, `rg` donné) | `C_passé = C13 × sqrt(1 − rg)` ; l'arbre n'est pas perdu ; exemple chiffré du jeu de la spec 054 |
| L3-T23 | **Colonnes manquantes** | `accident` / `branches mortes` / `éclairement` → `nemeton_ifn_filtre_sain_indisponible` ; mortalité → `nemeton_ifn_mortalite_colonne` ; jamais de repli silencieux |
| L3-T24 | **Cohérence lot 2** | la table de L3-T21 passée à `production_valeur()` est acceptée sans transformation ; **`ecorce = sur_ecorce` : pas `indicatif` pour cette raison** |
| L3-T25 | **Vraie lecture, une fois avant fusion** | table sains ≥ production de `ifn_production_ser()` sur une SER, **écart rendu** ; mortalité toutes essences comparée au **contrôle national 0,5 %/an (2013-2021, IGN, 12/10/2023)**, signe et échelle, **sans seuil codé** ; aucun nombre du brief en dur |
| L3-T26 | **Indépendance** (mission 3, `dev`) | `DESCRIPTION` sans `sommieR` ; tests sans réseau ; lectures IFN réelles `skip` hors cache |
| L3-T27 | **Non-régression** (mission 7, `dev`) | tests P4, lots 1 et 2 verts ; `p4_parametres.yml` inchangé ; sorties inchangées sans `sinistres` |
| L3-T28 | **Constantes** | aucune constante hors `vr_risque_parametres.yml` (test de scan) ; le fichier liste `k_freq = 50`, `k_sev = 5`, `R_ref = 50`, `facteur_ell_bas`, `facteur_ell_haut`, `branches_mortes_max`, `min_plac`, `fenetre_ans`, `aleas_rotation` et **plus de `k_cred`** ; `provisoire: true` rendu |
| L3-T29 | **T_val mesuré** (D43) | **seulement avec un δ mesuré** : `Vc_moyen/δ = 3 110/213,9122 = 14,5387 ans` = `1/taux_fonctionnement` ; un seul inventaire (même avec table) : `NA`, `second_inventaire_absent` |

## 11. Ce que le lot 3 fournit au lot 4

* `λ`, `d`, `ℓ` par aléa (trois bornes), `portee`, `perte_si_sinistre` par UGF, `perte_stock` / `decote` par sinistre, `λ_cal` et `d_cal`, `part_perdue_volume` mesurée quand elle existe.
* `temps_rotation_capital()` et ses hypothèses (§ 5.3). Aléas et années **indépendants** (décision de Pascal n° 5 du 2026-12-12) : à répéter à l'affichage.

## 12. Décisions et choix

**Choix de la première rédaction** : C-1 (×0,5/×2 provisoire, désormais sur ℓ) ; C-2 (IFN comparé en volume, approximation dite) ; C-3 (**remplacé par D25**) ; C-4 (corrigé par D31) ; C-5 (seuils **remplacés** par Bühlmann, D23) ; C-6 ; C-7 ; C-8 (dénominateur : **remplacé par D37**) ; C-9 ; C-10 (**remplacé par D33**) ; C-11 ; C-12 (fichier absent ou non exhaustif = `NA`) ; **C-13** (`R_ref = 50`, provisoire, D38).

**Décisions de l'orchestrateur (délégation de Pascal du 2026-12-12), reprise 1** :

| Décision | Contenu |
|---|---|
| **D22** (B1) | λ = `p_max`, `d = part_perdue × (1 − R/100)` ; fonctions P4 réutilisées ; `capital_expose` → `perte_si_sinistre` ; `perte_attendue_annuelle` ; plus de « capital exposé » ; L3-T3 recalculé (885 ; 566,4 ; 566,4 ; 0) |
| **D23** (B2) | Calage sommier : `d_obs` par événement, `λ_obs` par aléa et UGF-année, période du descripteur seulement, `id_evenement`, crédibilité de Bühlmann (`k_freq`, `k_sev` depuis D42) provisoire |
| **D24** (B3) | Tableau de δ par mode (§ 4.4) ; `T_vol` retire la mortalité ; un test par cas (L3-T18) |
| **D25** (M1) | Calage par multiplicateur de `p_max`, sans plancher ; fourchette = intervalle IFN ; Q1 retirée |
| **D26** (M2) | Table de mortalité non affirmée, `acquereur` en tête ; contrôle 0,5 %/an ; période en paramètre |
| **D27** (M3) | Tempête sur DFDE (Patacca 2023), repli chablis IFN ; ×0,5/×2 gardé ; primes d'assurance en contrôle ; Q2, Q3 réécrites |
| **D28** (M4) | L3-T11, L3-T7 corrigés ; renvois revérifiés |
| **D29** (M5) | `indemnite_assurance_eur`, `foret_assuree` |
| **D30** (M6) | T_val de référence seulement avec table + mercuriale classe × qualité ; T_val mesuré dès que δ existe |
| **D31** (m1) | `exceptionnel` ; naturelles / catastrophiques selon la nature ; `V_moyen` défini ; C-4 corrigé |
| **D32** (m2) | Classe au début d'intervalle |
| **D33** (m3) | `ecorce = sur_ecorce` (même convention que `C13`), Q5 tranchée |
| **D34** (m4) | UGF mélangée pondérée par la part de capital ; repli groupe = règle nouvelle |
| **D35** (m5) | `ug_uuid` / `correspondance_ugf`, `corrige_id`, volume ≤ stock, `mode_vente` |
| **D36** (m6) | La copie du brief de rotation préexiste dans le dépôt : **non touchée** ; la spec cite sa source |
| **D37** (m7-m9, Q10) | Wilson 1927, Brown-Cai-DasGupta 2001, Routledge 1980 (non vérifié) ; dénominateur `Vc_t1` (référence) / `Vc_moyen` (mesuré), `T = 1/taux` ; hypothèse de tirage aléatoire simple ; Q10 : rester par aléa |

**Décisions de l'orchestrateur, reprise 2 (D38 à D50)** :

| Décision | Contenu |
|---|---|
| **D38** (B1) | `k` calé sur une vulnérabilité de référence de la SER (`R_ref`, 50 provisoire) ; le R de l'UGF module le niveau ; L3-T9 recalculé |
| **D39** (B2) | `m = m_fond + m_cata` ; aléas calés sur `m_cata` seul ; `m_fond` aux pertes naturelles ; cas calé ajouté à L3-T18 |
| **D40** | L3-T11 : 290,8371 confirmé ; sans fichier 260,0671 ; 245,8990 retiré |
| **D41** | Règle `(δ − pertes_retirées)/Vc − r` ; ligne du mode `p4` ; mode de δ dit en L3-T4 et T6 |
| **D42** | `k_freq = 50` ans, `k_sev = 5` événements, provisoires ; pas de calage de λ systémique sur la forêt ; Garwood pour un taux de Poisson |
| **D43** | T_val mesuré seulement avec un δ mesuré ; référence : mercuriale classe × qualité, prix de classe pondéré par les volumes par qualité (amende le lot 2), `qualite_non_ventilee` |
| **D44** | `nemeton_vr_contrat_ugf`, UUID, `nemeton_vr_contrat_doublon` réutilisés |
| **D45** | Rectificatifs (C.5, `spec.md:264`), renvois, lignes de code, unités |
| **D46** | Écart avec le SEEA dit ; `exceptionnel` déclaré par le gestionnaire, défaut oui pour tempête, incendie, scolytes |
| **D47** | Mesuré sans sinistres : central prudent, borne favorable ; référence sans `m` : `ifn_mortalite_absente` |
| **D48** | L3-T21 avec l'arbre F ; `d_obs` sur `Vc_avant`, échelle forêt si systémique |
| **D49** | Contrôle national : Mémento IGN de la même période que les campagnes (2023 : 0,5 %/an sur 2013-2021 ; 2024 : 15,2 Mm³/an sur 2014-2022) ; DFDE rapporté au stock IGN de l'année ; licence DFDE non trouvée → `acquereur`, sinon chablis IFN ; D33 décrit la convention du code, **le fait (IR5 sur ou sous écorce) reste à vérifier par l'`acquereur`** |
| **D50** | Ordre du découpage = ordre de la liste ; T26 et T27 attribués ; Q9 tranchée ; mission 4 dépend de la mission 3 |

**Reprise 3 (vérification du contradicteur sur 45ea6c1, 0 bloquant, 5 majeurs ; décisions de l'orchestrateur)** : D38 appliquée jusqu'au bout (§ 4.4, L3-T18, L3-T19 : `m_fond × Vc` + `Σ ℓ_a,u` calés avec le R de l'UGF + non calés, jamais `m_cata × Vc` tel quel) ; volume sans double compte (§ 5.1, § 5.3, L3-T16) ; L3-T21 « sans filtre » à 4 arbres ; § 7 aligné sur D44 ; § 8 et L3-T28 : `k_freq`, `k_sev`, plus de `k_cred` ; annexe A sans « testeur d'abord » ; borne basse de Garwood corrigée ; `:224` gardé pour `λ = p_max`.

**Mission 238 (2026-12-12, orchestrateur sous la délégation de Pascal ; lectures de l'archive IFN par le `dev`)** :

| Décision | Contenu |
|---|---|
| **D53** | Mortalité : `ARBRE`, par revisite (`VEGET`, `VEGET5`), volumes de la ligne de première visite, clé `(IDP, A)` ; `BOIS_MORT` n'est pas la mortalité ; chablis à part (exclus du flux depuis 2020) ; codes lus dans `metadonnees.csv` (§ 4.3) |
| **D54** | `m_fond` = mortalité sur pied hors coupes et hors chablis, fenêtre 2015-2017 (spec 069) ; `m_cata` = excès de la période courante + chablis ; **convention nemeton, provisoire, réglable** |
| **D55** | IR5 : carotte de bois, « cernes », mot « écorce » absent de la doc (p. 9) ; sous écorce par déduction ; `C13` sur écorce ; production légèrement sous-estimée ; statut inchangé (D33) |
| **D56** | DFDE : pas de licence explicite, rien d'embarqué, contrôle seulement (0,23 à 0,27 %/an) ; tempête sur chablis IFN par essence × SER (repli de D27 activé) |
| **D57** | Assurance : 3 à 4 ‰ (Sylvassur 2013) en contrôle de vraisemblance, jamais λ ; Gardiner 2010 qualitatif, pas de coefficient |
| **D58** | Contrôle national : couple valeur et période (13,1 Mm³/an, 0,5 %/an, 2013-2021 ; 15,2 Mm³/an, 0,5 %/an, 2014-2022) |

**Mission 239, reprise 1 (2026-12-12, orchestrateur sous la délégation de Pascal)** :

| Décision | Contenu |
|---|---|
| **D73** | `temps_rotation_capital()` reçoit `m_fond` par l'argument `mortalite = NULL` (sortie de `ifn_mortalite()`), comme `risque_valeur()` ; `NULL` : mode sans mortalité, `ifn_mortalite_absente` (§ 8) |
| **D74** | `sinistres.csv` : `corrige_id` est du même type que `id_sinistre` (texte), non un UUID (§ 7, L3-T15) |

**Mission 247, reprises 1 à 3 (2026-12-13, orchestrateur sous la délégation de Pascal)** :

| Décision | Contenu |
|---|---|
| **D85** | `ifn_mortalite()` rend une ligne par essence × SER ; `m_fond` = M des revisites `campagne_ref` (2015:2017 par défaut) ; `m_cata = max(m_pied − m_fond, 0) + m_chablis` ; IC de `m_cata` décalé de `min(m_pied, m_fond)`, sans la variance de `m_fond` |
| **D86** | Période courante par défaut = revisites postérieures à `campagne_ref` (2018 et suivantes) ; une `campagne` qui recouvre `campagne_ref` lève `nemeton_ifn_periode_recouvrement` |
| **D88** | `m_pied` et `m_fond` suivent chacun leur cascade ; leurs niveaux peuvent différer (la ligne de base, sur trois campagnes, remonte plus souvent) ; `niveau` et `niveau_fond` sont toujours rendus et la vue doit les montrer. Les filtres `ser` / `greco` ne portent que sur les lignes de sortie (la cascade voit toutes les données) |

**Mission 250, reprise 1 et 2 (2026-12-13, orchestrateur sous la délégation de Pascal)** :

| Décision | Contenu |
|---|---|
| **D90** | Le code d'essence de l'UGF est traduit en ESPAR par les référentiels du paquet (code ESPAR tel quel, `code_p4`, `code_p1`, puis la table d'alias `vr_essence_espar.csv` pour les codes des jeux de la spec, `CHSE` → 03). Sans correspondance : pas de calage, ℓ de P4 gardés, statut `indicatif`, raison `essence_sans_correspondance`, jamais de décision `NA` |
| **D91** | SER inconnue ou absente de la sortie de `ifn_mortalite()` : ligne GRECO, puis nationale, puis moyenne pondérée par `n_placettes` des lignes SER de la région voulue ; le niveau est dit dans `calage$niveau` (`greco_agrege`, `national_agrege`) ; jamais la SER d'une autre région ; raison `ser_inconnue` |
| **D92** | L'abroutissement reste dans ℓ et dans la décision (non calé) ; exclu par défaut de la rotation seulement (§ 4.9) ; `portee` (`systemique` / `localisee`) rendue par aléa. Il n'est pas « retiré » de la décision |
| **D93** | La GRECO se déduit de la lettre de la SER (convention IFN, `A11` → `A`) quand la colonne `greco` manque ; SER et GRECO sont mises en majuscules avant la déduction |
| **D94** | Le producteur (sommieR) écrit `exhaustif` (booléen) et `annees_observees` (**nombre** d'années, entier ≥ 1) **sur la ressource `sinistres`** du `datapackage.json`, pas dans le bloc `contrat`. nemeton lit la ressource d'abord, puis le bloc `contrat` (forme des fixtures du testeur) ; une liste d'années est acceptée et comptée (années distinctes, gardées dans `annees_liste`, ce qui permet d'écarter les sinistres hors période) ; une valeur invalide est l'erreur `nemeton_vr_contrat_colonne`. Avec un simple nombre, la période n'est pas connue : aucun sinistre n'est écarté pour « hors années observées » |
| **D95** | Le prix de classe par qualité (D43, mercuriale classe × qualité) n'est **pas** dans la mission 251 : reporté à la mission 252 (`temps_rotation_capital()`) |
| **D96** | Le calage sur le sommier est **rendu** (`calage_sommier`), **non injecté** dans ℓ ni dans la décision : deux calages (IFN et sommier) sont à articuler par Pascal ; `statut` le dit (`calage_non_injecte_dans_ell`) |
| **D97** | `Vc_avant` du calage = capital de l'UGF à `t1` (`capital` × `surface_ha` de P4), faute de capital reconstitué avant l'événement |
| **D98** | `pertes_naturelles` : les sinistres `exceptionnel = non` observés dans la période ; **rien d'observé dans un fichier exhaustif** : estimation `m_fond × V_moyen × D × S` (m³ et €, § 4.5) si la mortalité (sortie de `ifn_mortalite()`, ligne nationale ou GRECO de l'essence) est posée sur la liste `flux$mortalite` passée au bilan (la signature de `bilan_valeur_risque()` est gelée par L2-T24 / L3-T27), source `estime_ifn` ; sans mortalité : `NA`, jamais `0`. Du naturel observé est gardé tel quel ; `pertes_naturelles_source` dit `observe` ou `estime_ifn`. **Complétée par D100** |
| **D100** | C-4 appliqué à l'estimation de D98 : quand `pertes_naturelles` est estimée (`estime_ifn`), on retire les sinistres observés dans la période, `max(0, estimées_m³ − volume_sinistré_m³)` en volume et `max(0, estimées_€ − perte_stock_€)` en valeur, deux calculs séparés, jamais de m³ soustraits à des euros ; un sinistre à valeur `NA` rend `NA`. Le naturel observé reste gardé tel quel. Choix prudent (jamais deux fois les mêmes arbres morts), réversible, à dire au bilan |
| **D101** | **Mission 252, reprise 3 (orchestrateur sous la délégation de Pascal, 2026-12-13)** : le prix de classe pondéré par les volumes par qualité (D43) **change le temps** : `temps_rotation_capital()` ramène une mercuriale à colonne `qualite` à un prix de classe (sans colonne `qualite`) et recalcule `delta_ref` et `Vc_t1` par `production_valeur()` (argument `production_args`), d'où `T_val_ref = Vc_t1 / delta_ref` (§ 5.2). Sans `production_args`, un résultat de `production_valeur()` n'est utilisé que si ses prix sont ceux de la mercuriale pondérée (sinon `NA`, `prix_mercuriale_differents`). `production_valeur()` ne change pas (L2-T22 intact) ; mercuriale sans `essence` ou `classe_diametre_cm` : `mercuriale_colonnes_absentes` |
| **D102** | **Mission 252, reprise 3 (2026-12-13)** : mode `p4` de la rotation nette : « tous aléas » (§ 5.3) à la lettre, `T = 1/(p4_rendement_brut - p4_pertes_attendues)`, `aleas_rotation` ne s'y applique pas ; il s'applique aux autres modes (D92) |
| **D103** | **Mission 252, décision de l'orchestrateur (2026-12-13), livrée en mission 255** : UGF au format P4 + mercuriale à plusieurs qualités par classe **sans** `production_args` : le prix de classe pondéré ne peut pas être appliqué (le delta et le capital de l'UGF sont déjà calculés) ; `T_val_ref = Vc / delta_ref` reste rendu avec le delta et le capital de l'UGF, et la raison `prix_classe_non_applique` est posée dans `indicatif_raisons`. Choix prudent et réversible : un temps rendu et signalé plutôt que `NA` |
| **D104** | **Mission 252, décision de l'orchestrateur (2026-12-13), précisée en mission 255 (reprise 1, 2026-12-14)** : en mode `p4`, seuls les ℓ servant au temps net **en valeur** (`val$net`) sont **non calés**, même si `mortalite` est fournie (§ 5.3, « sans calage ni IFN ») ; la raison `mortalite_ignoree_mode_p4` est posée. Le **calage** de `m_fond` et de `niveau` ne dépend pas du mode de δ (calés sur la mortalité fournie) ; **précisée par D121** : le **retrait** de `m_fond × V` dans `vol$net_fond` et `vol$net_risque` suit le mode (`reference` seulement, `p4` compris). `risque_valeur()` cale toujours en mode `p4` : deux jeux de ℓ existent pour les mêmes entrées. **Mission 255, reliquats** : `production_args` contenant `prix` ou `accroissement_diametre` : erreur `nemeton_vr_rotation_args` ; volumes par qualité absents ou tous nuls pour une classe à plusieurs qualités : `qualite_non_ventilee` (aucun prix `NA` n'est passé à `production_valeur()`) ; avec `production_args`, `ugf` n'est pas lu pour `delta_ref` ni `Vc_t1` (documenté). `prix_classe_non_applique` (D103) n'est posée qu'en mode `reference`, quand `T_val_ref` est effectivement rendu |
| **D99** | **Mission 251, reporté en mission 255** : un sinistre sans UGF ne se rattache à aucune UGF : la croissance de chaque UGF de `par_ugf` est `NA` (jamais 0). Limite documentée dans `production_valeur()`, non corrigée (il faudrait ventiler le sinistre) |

Aucun test chiffré de la spec n'est touché (L3-T1 à T21 ne dépendent ni de `m_fond` ni de la source de `m`) ; L3-T23 et L3-T25 renvoient aux colonnes et au contrôle ci-dessus.

## 13. Questions encore ouvertes (recommandation)

* **Q2.** Quelle part des chablis IFN sont des tempêtes majeures ? *(Ouverte : l'export ne porte pas la cause (D53) ; chablis IFN en calage, DFDE en contrôle d'ordre de grandeur (D56), fenêtre affichée.)*
* **Q3.** Source des facteurs ×0,5 / ×2 avant calage. *(Aucune ; provisoire, contrôle de vraisemblance par les primes d'assurance.)*
* **Q4.** Abroutissement hors rotation nette par défaut. *(Oui.)*
* **Q7.** Colonnes du filtre « sains » dans l'export actuel. *(Close, mission 238 : `ACCI`, `MORTB`, `LIB` ; pas de `DEPERIS`, § 6.1.)*
* **Q11.** Une définition IGN de `m_fond` ? *(Aucune ; convention D54, à valider sur le terrain : épicéa en C20, pin maritime des Landes, frêne et hêtre.)*
* Closes : Q1 (D25), Q5 (D33), Q6 (D37), Q8 (D37), **Q9 (D50 : une table dédiée aux sinistres dans `sommieR`, exportée en `sinistres.csv` avec les champs de D29, D31 et D35)**, Q10 (D37).

## Annexe A — Découpage en missions par dépôt

Ordre : `nemeton` (`acquereur`, `testeur`, `dev`), `sommieR`, `nemetonshiny` en dernier. Préalable : mission 232 (lot 1 corrigé) et lot 2 livré.

**`nemeton`** (ordre écrit = ordre d'exécution : `acquereur`, puis `testeur`, puis `dev`)
1. **FAITE (mission 238, 2026-12-12 ; D53 à D58) — `acquereur` (en tête, D26, D27, D49)** : lire **une fois** l'export IFN actuel (`metadonnees`) et **trancher la table de la mortalité** (revisite `VEGET` / `VEGET5` ou autre), les colonnes de mortalité, de chablis, d'accident, de branches mortes, d'éclairement ; **définir et sourcer la ligne de base** séparant `m_fond` de `m_cata` ; **vérifier si IR5 est sur ou sous écorce** ; vérifier la **licence de la base DFDE** (sans licence ouverte, repli sur les chablis IFN) ; primes d'assurance forêt ; Gardiner et al. 2010 ; Mémento IGN (0,5 %/an 2013-2021 ; 15,2 Mm³/an 2014-2022). Aucun code.
2. **`testeur`** : écrire L3-T1 à L3-T29 et les jeux (L3-A, L3-M, L3-G, paquet 1.1 avec sinistres) **sans lire l'implémentation** ; recalculer L3-T9, T11, T13, T18.
3. **`dev`** : `ifn_mortalite()`, `ifn_accroissement_diametre()` ; **L3-T7, T8, T21 à T26**.
4. **`dev` — dépend de la mission 3 (`ifn_mortalite()`)** : `vr_risque_parametres.yml`, λ / d / ℓ, perte si sinistre, règle en fourchette, calage IFN ; L3-T1 à T6, T9, T28.
5. **`dev`** : contrat 1.1, lecture de `sinistres.csv`, pertes du compte d'actifs, calage sommier, amendements du lot 2 (pertes, prix de classe par qualité) ; L3-T10 à T15.
6. **`dev`** : `temps_rotation_capital()` ; L3-T16 à T20, T29.
7. **`dev`** : documentation à la main, NEWS, PLAN, version, brief `nemetonshiny` ; L3-T27.

**`sommieR`** — 8. **Une table dédiée aux sinistres** (Q9 tranchée), exportée en `sinistres.csv` du contrat 1.1 avec les champs de D29, D31 et D35 ( descripteur, `exhaustif`, `annees_observees`).

**`nemetonshiny`** (en dernier) — 9. Onglet : perte si sinistre, ℓ en fourchette, décision et son incertitude, pertes, temps de rotation volume et valeur ; textes par `i18n$t()`. Le graphique de la traîne relève du lot 4.

## Annexe B — Références

* Reed (1984), *J. Environ. Econ. Manage.* 11 : principe `r + λ` (citée par le brief économique § 5, **non relue**).
* Cochran (1977), estimateur de rapport (lot 1, annexe C.2).
* Bühlmann (1967), crédibilité (citée, **non relue**).
* Garwood (1936), intervalle exact d'un taux de Poisson ; Wilson (1927), *JASA* 22:209 ; Brown, Cai et DasGupta (2001), *Stat Sci* 16:101 (intervalle d'une proportion) ; Routledge (1980) : **non vérifié**.
* Patacca et al. (2023), *Glob Change Biol* 29:1359 (DFDE) ; Gardiner et al. (2010), tempêtes en forêt européenne (à lire).
* Specs 054 (production IFN, piège `C_passé`) et 072 (P4). PPtools `IFNacctD()` : définition du filtre seulement. IGN, communiqués du 12/10/2023 (13,1 Mm³/an, 0,5 %/an, 2013-2021) et du 10/10/2024 (15,2 Mm³/an, 0,5 %/an, 2014-2022), lus ; mémentos non lus.
* **Mission 238** : IGN, `IGN_DB_doc_arbre.pdf` v2.4 (14/10/2025, p. 3, 4, 6, 9, 10) et `metadonnees.csv` (export du 2026-10-07), archive `export_dataifn_2005_2025.zip` ; IGN, *Méthodologie 2017-2021* (octobre 2022), p. 22-23, 37-38 ; Patacca et al. (2023), DOI 10.1111/gcb.16531 ; *Floréal* n° 94 (septembre 2013, Sylvassur) ; Gardiner et al. (2010), HAL hal-02824530 (résumé seulement).
* Max Bruciamacchie, Montpellier, Pro Silva France 2023 (propos oraux) : repère de lecture, pas un seuil.
