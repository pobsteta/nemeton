# Spec 076 — Onglet « Valeur & risque », lot 3 : risque

* **Statut** : révision 1 (mission 235, 2026-12-12). **Aucun code.** Brouillon à critiquer par le `contradicteur`, puis l'orchestrateur tranche (délégation de Pascal du 2026-12-12). Les choix de la mission sont marqués **[C-n]** (prudents, réversibles, § 12) ; les questions ouvertes sont au § 13, chacune avec une recommandation.
* **Sources** : brief `nemetonplateforme/pilotage/briefs/brief-nemetonplateforme-onglet-economique.md` § 5, § 7 et § 11 bis (**décisions 6 et 7**, citées « décision N ») ; brief `brief-nemeton-rotation-capital-simulation.md` (copie : `briefs/brief-entrant-rotation-capital-simulation.md`), **parties A et B** et **§ 9 bis** (décisions de Pascal du 2026-12-12) ; lot 1 `spec.md` ; lot 2 `spec-lot2.md` (révision 3) ; `contrat-flux.md` (1.0, révision 7).
* **Portée** : capital exposé, probabilité annuelle λ (calage IFN puis sinistres du sommier), règle de décision `δ/Vc > r + λ(1 − s)` en fourchette, poste « pertes » du compte d'actifs (naturelles / catastrophiques), temps de rotation de référence et net du risque, tables IFN à tirer (accroissement sur le diamètre par essence et classe sur arbres sains ; mortalité de fond), `sinistres.csv`.
* **Hors portée** : tout code ; le **lot 4** (simulation, graphique de la traîne, parties C et D du brief) ; scénarios de crise ; temps de rotation *mesuré* entre deux inventaires (découle du lot 1) ; valeur potentielle.

## 1. Besoin

Les lots 1 et 2 disent combien le capital a varié et ce qu'il produit. Ils ne disent pas **ce que la forêt risque de perdre** ni **si ce risque change la décision**. Le propriétaire veut savoir : (1) quelle part de son capital est exposée à chaque aléa ; (2) quelle perte annuelle attendue en découle, **en fourchette** puisque le passage score R → probabilité est le point le plus fragile (brief économique § 5) ; (3) si capitaliser ou récolter reste vrai d'un bout à l'autre de la fourchette ; (4) combien d'années sa forêt met à produire son propre capital, **brut** puis **net du risque**.

## 2. Ce qui existe

Lecture du 2026-12-12 sur `origin/main` (`9d4c2358f`).

| Élément | Où | Rôle pour le lot 3 |
|---|---|---|
| `indicateur_p4_rendement_net()` | `R/indicateur_p4_rendement_net.R:134` | Sort `p4_capital`, `p4_gain_valeur`, `p4_perte_<alea>`, `p4_pertes_attendues`, `p4_taux_exige`, `p4_ecart`, `p4_decision` (`:246-251`) |
| `.p4_dommages()` | `R/indicateur_p4_rendement_net.R:41` | `part_perdue × (1 − R_norm/100)` par aléa : **la formule `p_max × (1 − R/100) × part_perdue` du brief est donc `p_max × dommage`** ; `R_norm` : `min` des colonnes `_norm` d'un aléa (`:7-39`, R3 et R5 pour la sécheresse) |
| `p4_parametres.yml` | `inst/extdata/p4_parametres.yml:9-13` | `p_max`, `part_perdue`, `portee` par aléa ; **`provisoire: true`** (`:4`) ; `seuil_decision: 0.005` (`:7`) ; `taux_exige` par vocation (`:15-19`) |
| `p4_ruine_foret()` | `R/p4_foret.R:82` | Perte de sinistre par aléa et portée (`systemique` somme, `localisee` max) : alimente le lot 4 |
| `p4_synthese_foret()` | `R/p4_foret.R:24` | Capital total, pertes attendues à l'échelle forêt |
| IFN : production | `R/ifn_production.R:5-26` (méthode ; **`IR5` en mètres**, `rg = 1 − (C_passé/C13)²` imputé en cascade, piège C_passé des arbres imputés `:21-26`), `ifn_production_ser()` `:252`, `ifn_production_reference()` `:315` | Production par SER, **pas** d'accroissement par essence et classe |
| IFN : tables | `ifn_volume_essence_ser()` `R/ifn_tables.R:164`, `ifn_taux_prelevement()` `:333`, **`.ifn_cascade()`** `:54` (SER → GRECO → national, `min_plac`) | Modèle de la cascade à réutiliser |
| IFN : chargement | `ifn_charger()` `R/ifn_source.R:212` ; table **`BOIS_MORT`** citée `:185` | Source de la mortalité ; **aucune fonction ne la lit** |
| Lot 1 | `bilan_valeur_risque()` `R/vr_bilan.R:256` ; `.vr_variation_capital()` `R/vr_variation.R:56` ; terme `pertes` **`NA`** (`spec.md:117`) ; `sinistres.csv` **réservé** (`contrat-flux.md:18`, `spec.md:247` T29) | Le compte d'actifs reçoit ses pertes au lot 3 |
| Lot 2 (spec) | `spec-lot2.md` § 4.2 (accroissement net ; poste `pertes_naturelles` **annoncé au lot 3**, D6), § 5.1 (format de `accroissement_diametre`, colonnes de D9), § 9 | Le lot 3 produit la table dans ce format, et `1/taux_fonctionnement` |

## 3. Ce qui manque

1. **Capital exposé** et **λ** : P4 a des `p_max` provisoires, non calés.
2. **Mortalité de fond** et **chablis** de l'IFN par essence et SER : aucune fonction (brief rotation § 3, point 2).
3. **Accroissement sur le diamètre par essence et classe, arbres sains** (brief § 5.1) : n'existe pas.
4. **Sinistres constatés** : ni contrat, ni lecture, ni calage de `p_max` et `part_perdue` (spec 072, question 1).
5. **Poste « pertes »** du compte d'actifs : `NA` au lot 1.
6. **Règle de décision en fourchette** avec signalement d'une décision qui change.
7. **Temps de rotation**, sous aucune de ses lectures.

## 4. Définitions

Notations : `Vc` capital (€/ha) du lot 1 ; `δ` du lot 2 (€/ha/an) ; `r` taux du lot 1 ; `a` aléa de `p4_parametres.yml` (`incendie`, `tempete`, `secheresse_sanitaire`, `abroutissement`) ; `R_a` score normalisé `_norm` (0-100, haut = bon, spec 048) ; `D` durée ; `S` surface.

### 4.1 Capital exposé et probabilité annuelle λ

```
λ_a        = p_max_a × (1 − R_a/100)                 probabilité annuelle de sinistre de l'aléa a
(1 − s_a)  = part_perdue_a                           part de la valeur perdue si le sinistre survient
perte_attendue_a   = λ_a × (1 − s_a) × Vc            €/ha/an
pertes_attendues   = Σ_a perte_attendue_a            = p4_pertes_attendues × Vc   (égalité à 1e-9, test L3-T2)
capital_expose_a   = Vc × (1 − s_a)                  €/ha : ce qu'un sinistre de l'aléa a emporte
```

* **La formule de P4 est gardée** (décision 6) : la mission **ne la modifie pas** et **n'appelle pas P4** pour la calculer (même formule, tests de non-régression). `s_a = 1 − part_perdue_a` : « part de la valeur récupérée après sinistre » du brief économique § 5.
* **`capital_expose_a`** est rendu par UGF, par aléa et pour la forêt (`× S`). Pour un aléa `systemique`, toute la forêt est exposée en même temps ; pour un aléa `localisee`, UGF par UGF (portée du fichier de paramètres) : le lot 3 le **rend** (`portee`), le lot 4 l'exploite.
* **Fourchette de λ (décision 6, « affichage en fourchette d'ici là »)** : `λ_bas`, `λ_central`, `λ_haut`. Tant que λ n'est pas calé : `λ_central` = formule P4 ; `λ_bas = facteur_bas × λ_central`, `λ_haut = facteur_haut × λ_central`, **`facteur_bas = 0,5`, `facteur_haut = 2`, provisoires et réglables** [C-1] (aucune source ne chiffre l'incertitude de λ ; le choix est un ordre de grandeur, dit dans le statut). Dès que le calage IFN existe pour l'essence et la SER (§ 4.3), la fourchette devient celle de l'IFN, avec son incertitude (§ 4.3). `λ_haut` est écrêté à 1.
* Statut : `indicatif` tant que `provisoire: true` dans le fichier de paramètres (raison `lambda_provisoire`).

### 4.2 Règle de décision `δ/Vc > r + λ(1 − s)` en fourchette

```
taux_net(λ) = δ/Vc − r − Σ_a λ_a (1 − s_a)           « écart » de P4 si r = taux_exige
```

* Pour chacune des trois bornes de λ : `capitaliser` si `écart > seuil_decision`, `equilibre` si `|écart| ≤ seuil_decision`, sinon l'action de `si_ecart_negatif` de la vocation (`recolter` ou `surveiller`) — **mêmes règles que `p4_decision`** (`R/indicateur_p4_rendement_net.R:250`).
* `decision_incertaine = TRUE` si les trois décisions ne sont pas identiques ; la décision affichée est alors celle du central **avec** la mention « change dans la fourchette », jamais la plus favorable.
* `r` : taux du propriétaire ou de la vocation (lot 1) ; `δ` : lot 2 (mesuré si disponible, sinon de référence, avec le mode rendu). **δ `NA` → décision `NA`**, statut `delta_absent`, jamais une décision par défaut.
* Convention de distinction avec P4 : P4 compare à `taux_exige` de la vocation, le lot 3 à `r` du propriétaire quand il est fourni ; **sans `taux_proprietaire`, `r = taux_exige` de la vocation** et la décision redonne `p4_decision` (test L3-T3).

### 4.3 Calage de λ sur l'IFN (décision 6, premier temps)

L'IFN donne un **taux annuel de perte en volume**, c'est-à-dire déjà le produit `λ × (1 − s)` (volume). On ne calibre donc **pas** `p_max` à part de `part_perdue` : on compare des produits.

```
m_pied(e,SER)    = Σ W·V_mort_pied(≤5 ans) / 5 / Σ W·V_vivant        mort sur pied, par an
m_chablis(e,SER) = Σ W·V_chablis(≤5 ans)   / 5 / Σ W·V_vivant        chablis, par an
m(e,SER)         = m_pied + m_chablis
```

* **Rapprochement** : `chablis → tempete` ; `mort sur pied → secheresse_sanitaire` ; l'incendie et l'abroutissement ne sont **pas** calés par l'IFN (restent P4). Le produit de P4 (`p_max × dommage`, calculé sur un aléa) est comparé à `m_cause` **en volume** ; `part_perdue_volume` n'existe pas (§ 4.7), P4 sert donc de **borne haute** de la comparaison [C-2].
* **Règle de non-double-compte (brief rotation § 6, règle 1)** : la mortalité IFN **ne s'ajoute pas** à l'aléa `secheresse_sanitaire` de P4. Elle **calibre** : si le produit P4 de l'aléa est **inférieur** à `m_cause`, il est relevé à `m_cause` (drapeau `calage_ifn_releve`) ; sinon il est gardé (drapeau `calage_ifn_confirme`). `λ_bas` de la fourchette = `m_cause` calé sur l'IFN ; `λ_central` = le produit relevé ; `λ_haut` = `facteur_haut × central` (provisoire). [C-3, voir question Q1]
* **Biais dits dans le statut** (brief rotation § 5.2) : seuls les arbres morts encore sur pied sont comptés (un dépérissant récolté avant le passage n'y est pas) → le taux est **sous-estimé**, surtout pour l'épicéa ; la série s'arrête avant la crise des scolytes selon la campagne lue ; le taux porte sur **tous les arbres**, pas sur ceux d'une gestion suivie. Raison `mortalite_sous_estimee_pied`.
* **Incertitude** : estimateur de rapport sur les placettes ; `Var(R̂) = Σ (y_i − R̂ x_i)² / (n (n − 1) x̄²)` avec `y_i` volume mort annualisé et `x_i` volume vivant de la placette `i`. Fourchette `R̂ ± t(n−1) × SE`, bornée à 0.
* **Cascade** (comme `.ifn_cascade()`, `R/ifn_tables.R:54`) : SER → GRECO → national tant que le nombre de placettes est inférieur à `min_plac` (30 par défaut) ; le **niveau** utilisé est rendu. Essence absente de la table : repli sur le groupe feuillus / résineux, puis `NA` (raison `calage_absent`), **jamais zéro**.
* **Sommier (second temps)** : voir § 4.6.

### 4.4 Poste « pertes » du compte d'actifs : naturelles et catastrophiques

`spec.md` § 4.4 : `ouverture + croissance − prélèvements − pertes = clôture`, `pertes = NA` au lot 1 (`spec.md:117`). Le lot 3 le **scinde** (D6 du lot 2, SEEA : croissance naturelle brute et pertes naturelles sont deux postes) :

| Poste | Sens | Source | Statut |
|---|---|---|---|
| `pertes_catastrophiques` | volume et valeur emportés par des événements (tempête, incendie, sécheresse aiguë, attaque) | **observées** : `sinistres.csv` (§ 4.6) | observé ; `NA` sans sinistres déclarés |
| `pertes_naturelles` | mortalité de fond | **estimées** : `m(e,SER) × V_moyen × D` (§ 4.3) | `indicatif` toujours (estimation de référence, pas une mesure) |

* **Identité du compte** (l'identité du lot 1 est conservée, `pertes = pertes_catastrophiques` seul, le poste estimé étant « pour mémoire », comme la réévaluation, D1 du lot 2) :
  `croissance = clôture − ouverture + prélèvements + pertes_catastrophiques` ; `croissance_brute = croissance + pertes_naturelles_estimees` (affichage : « avant mortalité de fond estimée »).
* **Effet sur le lot 2** : `pertes_catastrophiques` non `NA` **réintègre** à la croissance les pertes constatées : **δ mesuré = δ du lot 2 + pertes_catastrophiques / (S × D)** (test L3-T9). La phrase du lot 2 (« net des pertes non observées ») devient « net de la mortalité de fond, avant les sinistres constatés ». **Amendement au lot 2** : `production_valeur()` lit `pertes_catastrophiques` des comptes d'actifs quand ils existent ; sans, comportement inchangé.
* **Pas de double compte entre les deux postes** : `pertes_naturelles_nettes = max(0, estimées − pertes_stock des sinistres constatés d'aléa mort sur pied ou tempête)` [C-4] ; l'aléa `incendie` n'est pas soustrait (non calé par l'IFN).
* **Un fichier absent n'est pas « zéro sinistre »** : `NA` ; fichier présent, vide et `exhaustif = true` → `0` (§ 4.6).

### 4.5 Sinistres constatés : calcul de la perte

Un sinistre `i` : volume sinistré `V_i` (m³), essence `e`, aléa `a`, volume récupéré `V_rec,i` (m³, ≤ `V_i`, défaut 0), valeur récupérée `W_i` (€, ventes des bois sinistrés), prix de la grille de `t1` `Pu_e` (lot 1, une seule grille).

```
valeur_saine_i     = V_i × Pu_e
s_i                = W_i / valeur_saine_i                      part de valeur récupérée (observée)
perte_totale_i     = valeur_saine_i − W_i = V_i·Pu_e·(1 − s_i)
perte_stock_i      = (V_i − V_rec,i) × Pu_e                    sort du capital sans retour : « pertes » du compte
decote_i           = V_rec,i × Pu_e − W_i                      bois récupéré mais moins bien payé : « décote de récupération »
perte_totale_i     = perte_stock_i + decote_i
```

* Le volume récupéré passe par les **prélèvements** du lot 1 (lots exploités), valorisé à la grille ; la décote est donc **hors compte d'actifs**, rendue à part (poste `decote_recuperation`). Aucun double compte.
* `V_rec,i` absent : 0 et statut `indicatif`, raison `volume_recupere_absent` ; `Pu_e` absent : `NA` + `nemeton_vr_sinistre_prix_absent` (jamais zéro) ; `W_i` absent : `s_i = NA`, la perte totale est `NA`, la perte de stock reste calculable.
* `s_i > 1` (récupération supérieure à la valeur saine, prix de crise inversé) : gardé tel quel, avertissement `nemeton_vr_sinistre_s_superieur_a_1` ; jamais écrêté.

### 4.6 Calage de λ et de s sur les sinistres constatés (décisions 6 et 7, second temps)

Par aléa `a` et, si assez de sinistres, par essence :

```
λ_obs,a   = (nombre d'années civiles avec ≥ 1 sinistre de l'aléa a) / (années observées)
s_obs,a   = Σ W_i / Σ valeur_saine_i
(1 − s_a)_obs = 1 − s_obs,a
```

* **Seuils provisoires et réglables** [C-5] : `annees_min_calage = 10` années observées (sous ce seuil, la fréquence n'est **pas** utilisée comme central, seulement rendue à côté, raison `serie_trop_courte`) ; `n_sinistres_min = 3` sinistres (sous ce seuil, `s_obs` rendu, non utilisé). Valeurs d'ordre de grandeur, sans source : marquées provisoires.
* **Années observées** : de la première `date_evenement` du sommier à `date_calcul` (ou, si le paquet les fournit, `annees_observees` du descripteur) ; un sommier créé après l'événement ne couvre pas la période : à afficher.
* **Décision 7** : `part_perdue` reste **par aléa** (provisoire) ; affinée **par essence** seulement sur source écrite ; calée sur les ventes de bois sinistrés du sommier : `s_obs` remplace `1 − part_perdue` quand le seuil est atteint. L'écart avec P4 est rendu (`ecart_part_perdue`).
* Une fois calés, la fourchette de λ est la fourchette de la fréquence observée (Wilson à 95 % sur `k / années`, référence statistique classique, **non relue**, marquée « citée d'après la mission »).

### 4.7 Volume et valeur séparés

Un bois sinistré perd plus en valeur qu'en volume (brief rotation § 6, règle 2). `p4_parametres.yml` ne porte qu'une `part_perdue` (valeur). **Aucune `part_perdue_volume` n'est inventée** : le volume net utilise `part_perdue` (valeur) comme **borne haute des pertes en volume** (donc borne haute du temps de rotation net en volume), raison `part_perdue_volume_absente` [C-6]. Elle se remplace par `part_perdue_volume` mesurée dès que les sinistres donnent `(V_i − V_rec,i)/V_i`.

### 4.8 L'abroutissement

Il touche les semis, pas le capital sur pied (brief rotation § 6, règle 3). Il **reste dans P4 tel qu'il est**. Pour la rotation nette, il est **exclu par défaut** (`aleas_rotation = incendie, tempete, secheresse_sanitaire`) et la documentation dit qu'il compromet le renouvellement plutôt qu'il n'allonge la rotation [C-7]. Le paramètre est réglable ; **question Q4**.

## 5. Temps de rotation

### 5.1 De référence en volume (partie A, dès maintenant)

```
T_vol = V / P       V : volume sur pied (m³/ha), P : production annuelle (m³/ha/an)
```

* `V` : celui de l'UGF au niveau de précision disponible. `P` : `ifn_production_domaines()` pour l'UGF, à défaut `ifn_production_reference()` pour la SER.
* **Incertitude propagée** : `T_bas = V / P_haut`, `T_haut = V / P_bas` (l'incertitude de `P` vient de Fay-Herriot, `R/ifn_production.R`). Si `P_bas ≤ 0` : `T_haut = NA`, raison `production_incertaine`.
* Le champ **`nature`** de la production est lu : valeur synthétique = prédiction de modèle, pas une mesure → `indicatif`, raison `production_synthetique`.
* Libellé **« temps de rotation de référence »**, source affichée. Il est remplacé par « mesuré » quand deux inventaires existent ; l'**écart** référence − mesuré est rendu.

### 5.2 De référence en valeur (partie A, quand la table 5.1 et une mercuriale existent)

```
T_val = Vc / δ      Vc : capital à la clôture ou à l'inventaire (€/ha), δ : lot 2 (référence ou mesuré)
```

* **Choix du dénominateur** [C-8] : `Vc` de l'inventaire (mode référence : `Vc_t1`), **pas** le capital moyen du lot 2 (D10 : `Vc_moyen / δ = 1/taux_fonctionnement`). Les deux sont rendus : `temps_rotation_valeur_eur` (sur `Vc`) et `1/taux_fonctionnement` (lot 2). **Question Q6.**
* Calculable seulement si `accroissement_diametre` (§ 6.1) **et** une grille de prix **par classe de diamètre** existent. Sinon : `NA`, raison `table_accroissement_absente` ou `grille_sans_classe` (un prix par essence ne donne pas le passage de classe, lot 2 § 7). L'écran **dit pourquoi** (décision de Pascal n° 4, § 9 bis du brief).
* **Qualité** : « une mercuriale par classe et qualité » (brief § 4.4) : la colonne `qualite` reste **ignorée** tant que la licence de `PUafi` est bloquante (lot 2 § 6). La valeur n'a donc **pas besoin** d'une mercuriale par qualité pour être calculée : elle est calculée par classe, la qualité est notée « non prise en compte ».

### 5.3 Net du risque (partie B)

```
T_net = Vc / (δ − Σ_{a ∈ aleas_rotation} λ_a (1 − s_a) × Vc)
```

* Aucun calcul nouveau pour P4 : avec **tous** les aléas, `T_net = 1/(p4_rendement_brut − p4_pertes_attendues)` (test L3-T12). Avec `aleas_rotation` par défaut (sans abroutissement, § 4.8), il est plus court.
* **Fourchette** : trois temps (λ bas, central, haut). Si `δ ≤ pertes` : `T_net = NA`, statut `rotation_infinie` (« la forêt ne reconstitue pas son capital au rythme des pertes attendues »), jamais une valeur négative ou infinie.
* **Volume net** : `T_net_vol = V / (P − pertes_vol)`, `pertes_vol = Σ λ_a (1 − s_a) × V` avec la part perdue de § 4.7. Les deux nets (volume, valeur) sont séparés.
* Statut `indicatif` : `lambda_provisoire`, `part_perdue_volume_absente`, `accroissement_sains_borne_haute` (la croissance d'arbres sains donne le temps le **plus court** possible, surtout en peuplement serré où beaucoup de tiges sont dominées : à écrire dans le statut et la doc), `production_synthetique`.

## 6. Tables de référence IFN à tirer

### 6.1 Accroissement sur le diamètre par essence et classe — arbres sains

* **Fonction proposée** : `ifn_accroissement_diametre(ser = NULL, greco = NULL, campagne = NULL, sains = TRUE, min_plac = 30)`.
* **Source** : table `ARBRE` (`R/ifn_production.R:84`) : colonnes `IR5`, `C13`, `ESPAR`, poids `W`, `IDP`. **Imputation reprise de `R/ifn_production.R:93-106`, pas réécrite** : pour un arbre sans `IR5` (environ 47 % de la surface terrière depuis 2014, spec 054 § 3.a), `rg` imputé en cascade et `C_passé = C13 × sqrt(1 − rg)` recalculé ; `IR5` équivalent `= (C13 − C_passé)/(2π)`.
* **Calcul** (méthode) : par arbre, `D = C13/π` (m → cm : `× 100`), `Δd = 2 × IR5 / 5` (m/an, `× 100` = cm/an) ; **la classe est celle du diamètre actuel**, borne inférieure `5 × floor(D/5)` (comme les classes du lot 1, C6) ; table = **moyenne pondérée par `W`** de `Δd` par essence × classe × SER, avec `n_arbres` et `n_placettes`, repli en cascade SER → GRECO → national.
* **Conventions fixées** (D9 du lot 2) : **`convention_classe = borne_inf`** ; **`grandeur = diametre`** (et non rayon) ; **`ecorce = sous_ecorce`** — `IR5` est lu sur carotte, la documentation d'accompagnement de l'export (`metadonnees`) est à confirmer avant fusion ; **par défaut `sous_ecorce`**, ce qui rend le résultat du lot 2 `indicatif` (raison `ecorce_sous_ecorce`, D19) ; **`source`** = « IFN, campagne <année>, arbres sains, IR5 imputé » ; `n_arbres` renseigné. La table sort **exactement** au format de `accroissement_diametre` du lot 2 (§ 5.1) : aucune conversion côté appelant.
* **Filtre « arbres sains »** (décision de Pascal du 2026-12-12) : arbres **vivants, sans accident, avec moins de 25 % de branches mortes, en pleine lumière** ; c'est la définition du paquet PPtools (`IFNacctD()`), **citée comme définition, aucun code repris** (PPtools GPL-2, `nemeton` GPL-3). Seuil `branches_mortes_max = 0,25` réglable. **Les colonnes de l'export IGN qui portent l'accident, les branches mortes et l'éclairement ne sont pas lues dans ce dépôt** (aucune occurrence dans `R/`) : **mission `acquereur` obligatoire avant le code**, qui lit l'export actuel (`metadonnees`) et nomme les colonnes et leurs modalités. **Si une colonne manque, erreur `nemeton_ifn_filtre_sain_indisponible`** — pas de repli silencieux sur tous les arbres [C-9].
* **Conséquences à écrire** (statut et documentation) : borne **haute** de la croissance (§ 5.3) ; **non comparable** à `ifn_production_ser()` (tous arbres) ; l'écart se mesure : critère d'acceptation L3-T20 (**une vraie lecture une fois avant fusion**).
* **Recrutement** : arbres de `C_passé` sous 7,5 cm de diamètre (`R/ifn_production.R:19-20`) **absents** de la table (pas de classe 5 → 10 pour la croissance) ; dit dans le statut.

### 6.2 Mortalité de fond par essence

* **Fonction proposée** : `ifn_mortalite(ser = NULL, greco = NULL, campagne = NULL, min_plac = 30)` ; `ifn_charger(tables = c("ARBRE", "PLACETTE", "BOIS_MORT"))` (`R/ifn_source.R:212`).
* **Sortie** : par essence × SER (cascade) : `m_pied`, `m_chablis`, `m_total` (`/an`, **en volume**), `se`, `ic_bas`, `ic_haut`, `n_placettes`, `niveau`, `campagne`, `source`.
* **Méthode** : § 4.3. La fenêtre « mort depuis cinq ans ou moins » est lue par le code de l'IFN (brief rotation § 5.2) ; **le nom exact de la table, des colonnes et du code est à vérifier dans l'export actuel** (la copie lue par le brief date de 2019) : **même mission `acquereur`**. Colonne absente : erreur `nemeton_ifn_mortalite_colonne`.
* **Ordre de grandeur du brief (0,31 %/an toutes essences ; 0,10 % hêtre ; 0,46 % épicéa ; 1,11 % châtaignier) : à ne pas coder**, ne sert qu'à vérifier le signe et l'échelle d'une lecture réelle (L3-T21), sans tolérance imposée.
* Contrôle national : le taux toutes essences est comparé à une **valeur publiée par l'IGN** que la mission `acquereur` doit trouver (publication de référence non identifiée ici) ; à défaut, rendu sans contrôle, raison `non_confronte_aux_publications`.

## 7. `sinistres.csv` et amendement du contrat des flux

Le contrat passe de **1.0 à 1.1** (additif : un paquet 1.0 sans sinistres reste valide). Règle (4) du contrat : la ressource n'est reconnue que si le descripteur la déclare (`name: sinistres`).

| Colonne | Type | Obligatoire | Règle |
|---|---|---|---|
| `id_sinistre` | texte | oui | unique ; doublon → erreur `nemeton_vr_contrat_sinistre_doublon` |
| `date_evenement` | date ISO | oui | `exercice` = année, comme les flux |
| `alea` | texte | oui | `incendie`, `tempete`, `secheresse_sanitaire`, `autre` ; inconnu : accepté, avertissement `nemeton_vr_contrat_alea_inconnu`, **non calé** |
| `id_ugf` | texte | non | `NA` = échelle forêt ; sinon doit exister (comme les lots) |
| `essence` | texte | non | code à quatre lettres ; absent : sinistre multi-essence, prix non lu |
| `surface_ha` | nombre | non | ≥ 0 |
| `volume_sinistre_m3` | nombre | oui | ≥ 0 ; `NA` : sinistre sans volume, **ne compte pas** dans les pertes (avertissement `nemeton_vr_sinistre_sans_volume`) |
| `volume_recupere_m3` | nombre | non | 0 ≤ … ≤ `volume_sinistre_m3` ; sinon erreur `nemeton_vr_contrat_sinistre_volume` |
| `valeur_recuperee_eur` | nombre | non | ≥ 0, HT ; vide : `s_i = NA` |
| `id_flux` | texte | non | rattachement à la vente des bois sinistrés ; absent du fichier `flux` : **refus** (règle 1 du contrat) ; si `valeur_recuperee_eur` est vide, le montant HT du flux sert de valeur récupérée |
| `commentaire` | texte | non | libre, jamais interprété |

* **Descripteur** : propriété `exhaustif` (booléen) : « tous les sinistres de la période sont inscrits ». Sans `exhaustif = true`, un fichier vide donne `pertes_catastrophiques = NA`, pas `0` (§ 4.4). Propriété facultative `annees_observees`.
* **Deflation** : `valeur_recuperee_eur` est déflatée comme les flux (euros de `t1`, lot 1 § 4.3) ; le volume ne l'est pas.
* **Côté `sommieR`** : une table ou un export « sinistres constatés (date, cause, volume, valeur récupérée) » est prévue par le brief économique § 7 mais **n'existe pas** dans le registre 7 (lecture `contrat-flux.md:8-9`) : mission `sommieR` à définir (annexe A).
* Mise à jour de `contrat-flux.md` : § 1 (ligne `sinistres.csv` : « lu depuis 1.1 »), un nouveau § pour les colonnes, avertissements ci-dessus ajoutés à la liste.

## 8. Fonctions proposées

```r
risque_valeur(ugf, production = NULL, bilan = NULL, sinistres = NULL,
              mortalite = NULL, parametres = NULL, taux_proprietaire = NULL,
              statut_foret = NULL, date_calcul = NULL)
temps_rotation_capital(ugf, production = NULL, accroissement_diametre = NULL,
                       prod_ifn = NULL, aleas_rotation = NULL, parametres = NULL)
ifn_accroissement_diametre(...)   # § 6.1
ifn_mortalite(...)                 # § 6.2
```

* `ugf` : `data.frame` au format de sortie de P4 (colonnes `*_norm`, `capital`, `gain_valeur`, `species`, `surface_ha`, `vocation`) ou résultat de `bilan_valeur_risque()` / `production_valeur()`. **Pas de dépendance à `sommieR`** (`DESCRIPTION` inchangé, L3-T23).
* Paramètres : `inst/extdata/vr_risque_parametres.yml` (nouveau, **`provisoire: true`**) : `facteur_lambda_bas`, `facteur_lambda_haut`, `annees_min_calage`, `n_sinistres_min`, `branches_mortes_max`, `min_plac`, `fenetre_mortalite_ans: 5` (code IFN), `aleas_rotation`. **Aucune valeur de `p4_parametres.yml` n'est dupliquée** ; lecture par `p4_parametres()`.
* Retour de `risque_valeur()` : `lambda` (bas / central / haut par aléa), `capital_expose`, `pertes_attendues` (€/ha/an, trois bornes), `decision` (trois bornes, `decision_incertaine`), `pertes` (`pertes_catastrophiques`, `pertes_naturelles`, `decote_recuperation`), `calage` (`ifn`, `sommier`, niveau de cascade), `statut`, `indicatif_raisons`.
* Retour de `temps_rotation_capital()` : `volume` (`reference`, `net`), `valeur` (`reference`, `net`), chacun avec `bas` / `central` / `haut`, `source`, `statut`, `ecart_reference_mesure` si deux inventaires.
* **Documentation à la main** (`NAMESPACE`, `man/*.Rd`, sans `devtools::document()`, règle du dépôt).

## 9. Cas limites

| Cas | Comportement |
|---|---|
| P4 sans `*_norm` d'un aléa | λ de l'aléa `NA`, somme `NA`, décision `NA` ; jamais zéro (comme `.p4_score_alea`) |
| Colonne brute `Ri` sans `Ri_norm` | erreur de P4 (`nemeton_p4_colonne_brute`) conservée |
| δ `NA` | décision `NA`, `delta_absent` ; capital exposé et λ restent rendus |
| `Vc` nul ou `NA` | pertes `NA` ; rotation `NA` |
| `δ ≤ pertes` | `rotation_infinie`, `NA` |
| `λ_haut > 1` | écrêté à 1, raison `lambda_ecrete` |
| Sans sinistres | `pertes_catastrophiques = NA` (≠ 0), calage sommier absent |
| Sinistres, fichier vide, `exhaustif = true` | `pertes_catastrophiques = 0` |
| Sinistre sans prix de grille | `NA` + `nemeton_vr_sinistre_prix_absent` |
| Sinistre antérieur à `t0` ou postérieur à `t1` | hors période, ignoré, listé |
| IFN : essence absente, SER sans effectif | cascade ; sinon `NA` + `calage_absent` |
| Table IFN sans colonne `accident` | erreur `nemeton_ifn_filtre_sain_indisponible` |
| Production `synthetique` | `indicatif`, `production_synthetique` |
| Grille sans classes | rotation valeur `NA`, `grille_sans_classe` |
| `qualite` renseignée | ignorée (avertissement du lot 2) |

## 10. Tests d'acceptation chiffrés

Jeu dédié **L3-A**, qui reprend les nombres de L2-A (`spec-lot2.md` § 10, mission 166) : UGF `U1`, 10 ha, `CHSE`, `V_t1 = 460 m³` soit **46 m³/ha**, `Vc_t1 = 35 400 €` soit **3 540 €/ha**, δ de référence **121,36813 €/ha/an** (L2-T1), taux `r = 0,02`. Scores : **R1_norm = 80, R2_norm = 50, R3_norm = 60 (R5 absent), R4_norm = 100**. Paramètres P4 par défaut du fichier. Chiffres recalculés par script ; **le `testeur` les recalcule contre la fixture avant de les figer**.

| N° | Cas | Attendu |
|---|---|---|
| L3-T1 | **λ par aléa** (L3-A) | tempête `0,02 × (1 − 0,5) = 0,010` ; sécheresse `0,03 × (1 − 0,6) = 0,012` ; incendie `0,01 × (1 − 0,8) = 0,002` ; abroutissement `0,02 × (1 − 1) = 0` |
| L3-T2 | **Pertes attendues** | tempête `0,010 × 0,5 = 0,0050` ; sécheresse `0,012 × 0,4 = 0,0048` ; incendie `0,002 × 0,8 = 0,0016` ; abroutissement `0` ; **somme 0,0114** ; `× 3 540 = 40,356 €/ha/an` ; **égal à `p4_pertes_attendues × Vc`** à 1e-9 |
| L3-T3 | **Capital exposé** | `Vc × part_perdue` : tempête **1 770 €/ha**, sécheresse **1 416**, incendie **2 832**, abroutissement **354** ; ×10 ha pour la forêt (17 700 ; 14 160 ; 28 320 ; 3 540) |
| L3-T4 | **Décision en fourchette** : `δ = 300 €/ha/an`, `Vc = 10 000 €/ha` (`δ/Vc = 0,03`), `r = 0,02`, mêmes scores, vocation `production` (`si_ecart_negatif = recolter`, seuil 0,005) | central : `0,03 − 0,02 − 0,0114 = −0,0014` → `equilibre` ; bas (×0,5, somme 0,0057) : `+0,0043` → `equilibre` ; haut (×2, somme 0,0228) : `−0,0128` → **`recolter`** ; **`decision_incertaine = TRUE`**, décision affichée `equilibre` avec la mention |
| L3-T5 | Décision stable | mêmes données avec `δ = 500` (`0,05`) : `capitaliser` aux trois bornes, `decision_incertaine = FALSE` |
| L3-T6 | **Sans `taux_proprietaire`** | `r = taux_exige` de la vocation ; décision égale `p4_decision` de P4 sur le même jeu |
| L3-T7 | **Mortalité IFN** (L3-M : deux placettes de poids égaux ; A : `V_vivant = 200`, `V_mort_pied(≤5 ans) = 2`, chablis 0 ; B : `300`, `1,5`, chablis `3`) | `m_pied = 3,5/5/500 = 0,0014`/an ; `m_chablis = 3/5/500 = 0,0012` ; `m_total = 0,0026` ; `min_plac = 2` ; `SE = 4,8e-4` (`Σ(y − R̂x)² = 0,0288`, `n = 2`, `x̄ = 250` : `0,0288/(2 × 62 500) = 2,304e-7`) ; niveau `ser` |
| L3-T8 | **Cascade** | `min_plac = 30` avec 2 placettes → niveau `greco` puis `national` ; niveau rendu ; essence absente → `NA` + `calage_absent` |
| L3-T9 | **Calage IFN de λ** (L3-A, sécheresse : produit P4 `0,0048` ; `m_pied` injecté `0,0060`) | `0,0048 < 0,0060` → relevé à `0,0060`, drapeau `calage_ifn_releve` ; avec `m_pied = 0,0030` : gardé, `calage_ifn_confirme` ; `λ_bas = m_cause` ; **aucun terme IFN ajouté** à `0,0114` (non-double-compte) |
| L3-T10 | **Sinistre** : `V = 50 m³`, `V_rec = 30 m³`, `W = 1 600 €`, `Pu = 80 €/m³` (`CHSE`, prix unique) | `valeur_saine = 4 000` ; `s = 0,4` ; `perte_totale = 2 400` ; `perte_stock = (50 − 30) × 80 = 1 600` ; `decote = 30 × 80 − 1 600 = 800` ; `1 600 + 800 = 2 400` à 1e-9 |
| L3-T11 | **Poste « pertes » et δ** (L2-T5 + le sinistre de L3-T10 en 2023, `S = 10 ha`, `D = 5,002053`) | `pertes_catastrophiques = 1 600 €` (stock) ; `croissance = 10 700 + 1 600 = 12 300 €` ; **δ = 12 300/10/5,002053 = 245,9 €/ha/an** (valeur exacte à fixer par le testeur : `12 300 / 50,02053 = 245,8940`) ; identité `ouverture + croissance − prélèvements − pertes = clôture` : `26 800 + 12 300 − 2 100 − 1 600 = 35 400` ; **sans fichier** : `pertes = NA`, δ du lot 2 inchangé (213,9122) |
| L3-T12 | **Sinistres : fichier vide** | `exhaustif = true` → `pertes = 0` ; sans `exhaustif` → `NA` |
| L3-T13 | **Calage sommier** : 3 sinistres `tempete` sur 12 années observées en 2013, 2017, 2022 | `λ_obs = 3/12 = 0,25` ; utilisé (`≥ annees_min_calage = 10` et `≥ n_sinistres_min = 3`) ; avec 8 années observées : rendu à côté, non utilisé, `serie_trop_courte` |
| L3-T14 | **`s_obs`** (3 sinistres : `Σ W = 6 000`, `Σ valeur_saine = 15 000`) | `s_obs = 0,4`, `(1 − s) = 0,6` ; écart avec `part_perdue_tempete = 0,5` rendu : `0,1` |
| L3-T15 | **Contrat 1.1** : `volume_recupere_m3 > volume_sinistre_m3` / doublon d'`id_sinistre` / `id_flux` absent des flux / aléa inconnu / paquet 1.0 sans sinistres | `nemeton_vr_contrat_sinistre_volume` / `_sinistre_doublon` / refus / avertissement `nemeton_vr_contrat_alea_inconnu` + non calé / valide, `pertes = NA` |
| L3-T16 | **Rotation de référence en volume** (`V = 46 m³/ha`, `P = 0,8 m³/ha/an`, `P_bas = 0,6`, `P_haut = 1,0`) | `T = 46/0,8 = 57,5 ans` ; fourchette `[46/1,0 ; 46/0,6] = [46 ; 76,6667]` ; production `synthetique` → `indicatif` |
| L3-T17 | **Rotation de référence en valeur** (L3-A) | `Vc/δ = 3 540/121,36813 = 29,1675 ans` ; `1/taux_fonctionnement` du lot 2 (capital moyen) différent, rendu à côté ; grille sans classe → `NA`, `grille_sans_classe` |
| L3-T18 | **Rotation nette en valeur** (L3-A ; aléas incendie, tempête, sécheresse) | pertes `0,0114 × 3 540 = 40,356 €/ha/an` ; `T_net = 3 540/(121,36813 − 40,356) = 3 540/81,01213 = 43,6972 ans` ; **plus long** que `T_ref = 29,1675` |
| L3-T19 | **Abroutissement** (même jeu avec `R4_norm = 50`) | `λ = 0,02 × 0,5 = 0,01`, perte `0,01 × 0,1 = 0,001` ; **par défaut exclu** : `T_net = 43,6972` ; avec `aleas_rotation` incluant l'abroutissement : somme `0,0124`, pertes `43,896`, `T_net = 3 540/77,47213 = 45,6939 ans` ; avec tous les aléas, `T_net = 1/(p4_rendement_brut − p4_pertes_attendues)` |
| L3-T20 | **`δ ≤ pertes`** | `T_net = NA`, `rotation_infinie` |
| L3-T21 | **Table d'accroissement, arbres sains** (jeu L3-G : 4 arbres de poids égaux `W = 10`, essence `CHSE`, SER unique ; A : `D = 42`, `IR5 = 0,004`, sain ; B : `D = 42`, `IR5 = 0,006`, sain ; C : `D = 47`, `IR5 = 0,005`, sain ; E : `D = 41`, `IR5 = 0,001`, **dépérissant**) | `Δd = 40 × IR5` : A `0,16`, B `0,24`, C `0,20`, E `0,04` cm/an ; classe 40 **sains** : `(0,16 + 0,24)/2 = 0,20` (`n_arbres = 2`) ; classe 45 : `0,20` ; **sans filtre** (classe 40 : A, B, E) : `(0,16 + 0,24 + 0,04)/3 = 0,14667` ; sortie au format `accroissement_diametre` du lot 2 (colonnes D9 toutes présentes) ; `convention_classe = borne_inf`, `grandeur = diametre`, `ecorce = sous_ecorce` |
| L3-T22 | **Arbre imputé** (sans `IR5`, `rg` donné) | `C_passé = C13 × sqrt(1 − rg)` recalculé (piège de la spec 054) ; l'arbre n'est pas perdu ; test sur un exemple chiffré du jeu de spec 054 |
| L3-T23 | **Colonnes manquantes** | `accident` / `branches mortes` / `éclairement` absent → `nemeton_ifn_filtre_sain_indisponible` ; colonne de mortalité absente → `nemeton_ifn_mortalite_colonne` ; **jamais** de repli silencieux |
| L3-T24 | **Cohérence lot 2** | la table de L3-T21, passée à `production_valeur()` (lot 2), est acceptée sans transformation (colonnes D9) ; `ecorce_sous_ecorce` → `indicatif` |
| L3-T25 | **Vraie lecture, une fois avant fusion** (`docs/spec.md` § 5 de nemetonplateforme ; spec 054 § 8) | la table des arbres sains donne une production **supérieure ou égale** à `ifn_production_ser()` sur une SER ; **l'écart est rendu** ; mortalité toutes essences : signe et échelle comparés à l'ordre de grandeur du brief (0,3 %/an), sans seuil codé ; aucun nombre du brief en dur |
| L3-T26 | **Indépendance** | `DESCRIPTION` sans `sommieR` ; tests sans réseau ; tests IFN réels marqués `skip_on_cran` / `skip` hors cache |
| L3-T27 | **Non-régression** | tests P4, lot 1 et lot 2 verts ; `p4_parametres.yml` inchangé ; mêmes sorties qu'avant sans `sinistres` |
| L3-T28 | **Constantes** | aucune constante du lot 3 hors `vr_risque_parametres.yml` (test de scan) ; `provisoire: true` rendu dans le statut |

## 11. Ce que le lot 3 fournit au lot 4

* `λ` par aléa en trois bornes, `portee`, `capital_expose` par UGF et pour la forêt, `perte_stock`/`decote` par sinistre, `s_obs`, `part_perdue_volume` mesurée quand elle existe.
* `temps_rotation_capital()` avec ses hypothèses (§ 5.3) : la simulation (partie C du brief) les réutilise et en ajoute la dispersion.
* **Hypothèses de dépendance** : années indépendantes, aléas indépendants (décision de Pascal n° 5 du 2026-12-12, aucune source ne chiffre l'enchaînement, `brief-entrant` § 9 bis) ; à répéter à l'affichage.

## 12. Choix de la mission (prudents, réversibles)

| N° | Choix | Réversibilité |
|---|---|---|
| C-1 | Fourchette de λ avant calage : `×0,5` / `×2` autour de P4, provisoire, réglable | un champ du fichier de paramètres |
| C-2 | IFN comparé à P4 **en volume** ; P4 borne haute (pas de `part_perdue_volume`) | remplacé par la mesure des sinistres |
| C-3 | IFN **relève** P4 s'il est plus bas, ne s'ajoute jamais ; IFN = `λ_bas` | une règle dans `risque_valeur()` |
| C-4 | `pertes_naturelles_nettes = max(0, estimées − pertes de stock des sinistres de même cause)` | un terme |
| C-5 | `annees_min_calage = 10`, `n_sinistres_min = 3`, provisoires | paramètres |
| C-6 | `part_perdue_volume` absente → `part_perdue` (valeur) comme borne haute des pertes en volume | paramètre |
| C-7 | Abroutissement exclu de la rotation nette par défaut | paramètre `aleas_rotation` |
| C-8 | Rotation en valeur sur `Vc` de l'inventaire, `1/taux_fonctionnement` rendu à côté | affichage seul |
| C-9 | Filtre « sains » : pas de repli sur tous les arbres, erreur | un argument |
| C-10 | `ecorce = sous_ecorce` par défaut (résultat du lot 2 `indicatif`) | colonne de la table |
| C-11 | `pertes` du compte = `pertes_catastrophiques` seul ; `pertes_naturelles` « pour mémoire » comme la réévaluation | un rendu |
| C-12 | Un fichier sinistres absent ou non `exhaustif` donne `NA`, jamais `0` | descripteur |

## 13. Questions ouvertes (recommandation entre parenthèses)

* **Q1.** L'IFN doit-il **relever** P4 (calage plancher) ou **remplacer** son central ? *(Relever : l'IFN sous-estime — arbres encore sur pied seulement — et ne voit pas les crises ; remplacer reviendrait à baisser le risque sur une base biaisée.)*
* **Q2.** Les chablis IFN contiennent-ils déjà des tempêtes majeures (Lothar 1999 hors fenêtre, selon la campagne) ? *(À vérifier par l'`acquereur` ; si oui, ne caler `tempete` qu'en plancher et afficher la fenêtre.)*
* **Q3.** Source des facteurs `×0,5` / `×2` de la fourchette de λ avant calage. *(Aucune ; garder, provisoire, afficher « ordre de grandeur sans source ».)*
* **Q4.** Abroutissement exclu de la rotation nette par défaut ? *(Oui : touche les semis ; l'option inverse reste réglable.)*
* **Q5.** `ecorce` de `IR5` : sous écorce (carotte) ? Conversion sur écorce ? *(Défaut `sous_ecorce`, résultat `indicatif`, aucune conversion inventée ; l'`acquereur` lit `metadonnees`.)*
* **Q6.** Rotation en valeur : `Vc` de l'inventaire ou capital moyen ? *(`Vc` de l'inventaire, `1/taux_fonctionnement` à côté.)*
* **Q7.** Filtre « sains » : colonnes présentes dans l'export actuel ? *(Inconnu ; mission `acquereur` bloquante pour le code, pas pour les tests sur jeu injecté.)*
* **Q8.** Intervalle de la fréquence observée (Wilson) : acceptable sans source relue ? *(Oui, marqué « cité, non relu » ; remplaçable par Poisson exact.)*
* **Q9.** `sommieR` : où inscrire un sinistre (table dédiée, écriture du registre 7 avec poste `sinistre`, ou hors registre) ? *(Table dédiée en ajout seul, rattachée à l'UGF, distincte du registre haché.)*
* **Q10.** `part_perdue` par essence : à quelle source écrite ? *(Aucune trouvée ; rester par aléa, affiner par les ventes du sommier.)*

## Annexe A — Découpage en missions par dépôt

Ordre : `nemeton` (testeur d'abord), `sommieR`, `nemetonshiny` en dernier. Préalable : lot 1 corrigé (mission 232) et lot 2 livré (production de la table au format D9).

**`nemeton`**
1. **`acquereur`** : lire **une fois** l'export IFN actuel (`metadonnees`, `BOIS_MORT`, `ARBRE`) et nommer les colonnes et modalités : accident, branches mortes, éclairement, mort ≤ 5 ans, chablis, volume des morts, écorce de `IR5` ; chercher un taux de mortalité publié par l'IGN pour contrôle national. Aucun code. (Q2, Q5, Q7.)
2. **`testeur`** : écrire L3-T1 à L3-T28 et les jeux d'essai (`tests/testthat/fixtures/valeur_risque/`, jeux L3-A, L3-M, L3-G, paquet 1.1 avec sinistres) **sans lire l'implémentation** ; recalculer L3-T11, L3-T13, L3-T19.
3. **`dev`** : `ifn_mortalite()` et `ifn_accroissement_diametre()` (L3-T7, T8, T21 à T25).
4. **`dev`** : `vr_risque_parametres.yml`, λ, capital exposé, règle en fourchette, calage IFN (L3-T1 à T6, T9, T28).
5. **`dev`** : contrat 1.1 et lecture de `sinistres.csv`, calcul des pertes, poste `pertes` du compte d'actifs, amendement du lot 2 (L3-T10 à T15, T11).
6. **`dev`** : `temps_rotation_capital()` (L3-T16 à T20).
7. **`dev`** : documentation à la main (`NAMESPACE`, `man/*.Rd`), NEWS, PLAN, version, brief `nemetonshiny`.

**`sommieR`** — 8. Export `sinistres.csv` du contrat 1.1 (table dédiée, descripteur, `exhaustif`) ; après le contrat et la lecture côté `nemeton`.

**`nemetonshiny`** (en dernier) — 9. Onglet : capital exposé, λ en fourchette, décision et son incertitude, poste pertes, temps de rotation volume et valeur, brut et net ; textes par `i18n$t()`, aucune logique métier. Le graphique de la traîne relève du lot 4.

## Annexe B — Références

* Reed, W. J. (1984), *The effects of the risk of fire on the optimal rotation of a forest*, J. Environ. Econ. Manage. 11 : principe `r + λ` (cité par le brief économique § 5, **non relu**).
* Cochran (1977), estimateur de rapport (lot 1, annexe C.2).
* Spec 054 (production IFN, piège `C_passé`), spec 072 (P4).
* PPtools `IFNacctD()` : définition du filtre « arbres sains » seulement ; aucun code repris.
* Max Bruciamacchie, exposé de Montpellier, Pro Silva France 2023 (propos oraux non publiés) : repère de lecture, pas seuil à coder.
