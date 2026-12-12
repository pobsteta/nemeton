# Spec 076 — Onglet « Valeur & risque », lot 4 : scénarios

* **Statut** : révision 3 (mission 237, reprise 2, 2026-12-12), après la contre-critique du `contradicteur` (0 bloquant, 4 majeurs, 6 mineurs, tous retenus) sur la révision 2 (3 bloquants, 6 majeurs, 8 mineurs) ; l'orchestrateur a tranché sous la délégation de Pascal : **décisions D59 à D72** (§ 12). **Aucun code.** Les choix de la première rédaction restent marqués **[C-n]** ; les questions ouvertes sont au § 13, avec une recommandation chacune. Délégation de Pascal du 2026-11-18 : valeur la plus prudente et la plus réversible.
* **Sources** : brief `nemetonplateforme/pilotage/briefs/brief-nemetonplateforme-onglet-economique.md` (§ 4 « limites en contexte de changement climatique », § 5 : λ, s, **k** ; § 11 bis, **décision 9** du 2026-12-05) ; brief `brief-nemeton-rotation-capital-simulation.md` (**parties C et D**, § 7.1 à 7.5, § 8, **§ 9 bis** du 2026-12-12 : aléas indépendants, forêt entière, seuil 10 %, volume et valeur) ; lot 1 `spec.md`, lot 2 `spec-lot2.md`, lot 3 `spec-lot3.md` (révision 4, fusionné, nemeton #804) ; spec 072 (P4).
* **Portée** : coefficient climatique `k_climat` sur la croissance ; test de crise (sinistre + baisse des prix, ensemble) ; simulation reproductible des aléas **branchée sur la sortie du lot 3**, forêt entière, distribution du temps de rotation (graphique de la traîne rendu en données) ; tableau de regret entre options de gestion ; bilan élargi (carbone en euros, biodiversité à côté).
* **Hors portée** : tout code ; l'affichage (brief `nemetonshiny`, partie D) ; la **valeur potentielle** (en attente de Max Bruciamacchie, mail du 2026-12-06) ; l'enchaînement des aléas (aucune source ne le chiffre, décision 5 de Pascal) ; le niveau « bloc d'UGF » (décision 6).

## 1. Besoin

Les lots 1 à 3 donnent le capital, ce qu'il produit, ce qu'il risque **en moyenne**. Trois choses manquent au propriétaire : (1) **et si la croissance baisse** (l'IGN mesure déjà une production en recul) (climat) ? ; (2) **et si une catastrophe tombe en même temps que les prix s'effondrent** (tempête de 1999, scolytes) ? ; (3) la moyenne cache une **traîne** de mauvaises histoires : il faut la montrer, et dire ce que l'on perd et ce que l'on gagne à chaque option de gestion quand le futur se trompe d'avis (regret). Enfin, le bilan ne compte que le bois : la décision 9 demande le carbone en euros et la biodiversité **à côté**, jamais additionnée.

## 2. Ce qui existe

Lecture du 2026-12-12 sur `origin/main` (`9783b264d`).

| Élément | Où | Rôle pour le lot 4 |
|---|---|---|
| Lot 3 : λ, d, ℓ, `perte_si_sinistre`, `portee`, fourchette ×0,5 / ×2 | `spec-lot3.md:37-50` (§ 4.1), `:294-297` (§ 11) | Loi des aléas de la simulation et du test de crise |
| Lot 3 : perte d'un sinistre (stock, décote) | `spec-lot3.md:112-131` (§ 4.6) | `perte_stock` du test de crise |
| Lot 3 : temps de rotation, hypothèses | `spec-lot3.md:150-178` (§ 5), L3-T16 à T20 | Référence que la simulation disperse |
| Lot 2 : δ de référence, **linéaire en `g = dD/dt`** | `spec-lot2.md:53` (`δ(e,c) = N × Vc_tige × g/5 × […]`) | `k × δ` exact |
| Lot 1 : `taux_proprietaire`, `r`, bilan, pas de monétisation carbone | `spec.md:212` | Bilan élargi ajouté à côté |
| `p4_ruine_foret()` | `R/p4_foret.R:82-108` : perte de sinistre `w × dom[[a]]` (`:97`), `systemique` somme / `localisee` **max** (`:100`), `probabilite_horizon` | Même perte par aléa ; la simulation en est la version **tirée au hasard** |
| `.p4_dommages()`, P4 | `R/indicateur_p4_rendement_net.R:41-45`, `:224` (`pmax_a`), `:246-251` | `d_a`, `p_max`, `p4_rendement_brut`, `p4_gain_valeur` |
| Paramètres P4 | `inst/extdata/p4_parametres.yml:4-13` : `p_max`, `part_perdue`, `portee`, `horizon_ans: 20`, **`provisoire: true`** | Aucune valeur dupliquée |
| Carbone | `infradensite_espar()` (`R/infradensite.R:43`) ; `inst/extdata/wood_density.csv` (colonne **`carbon_content_fraction`**, 0,50 pour les 22 lignes) ; `simuler_itineraire(bef = 1.30, fraction_carbone = 0.50)` (`R/simuler_itineraire.R:195-198, 427`) : `tC/ha = V × infradensité × BEF × fraction` ; C1 : `fraction_carbone <- 0.47` en littéral (`R/indicators-families.R:651`), **incohérent avec la colonne** (0,47 contre 0,50) | **C1 n'est pas utilisé** pour ΔC (D61) ; E2 (`R/indicator-config.R:458`) = émissions **évitées**, autre grandeur |
| Biodiversité | B1 à B3, N1 à N3 (base) ; B4, B5, N5 (conditionnels) | Indicateurs `nemeton` existants |
| Aléatoire, prix du carbone, simulation, regret | **aucun** (`grep` de `prix_carbone`, `tCO2` : seulement `R/parametres_filiere_bois.R` = substitution, `R/indicator-config.R` = E2) | Tout est à créer |

## 3. Ce qui manque

1. Un `k_climat` sur la croissance, rendu avec ses effets sur δ, la décision, le temps de rotation. 2. Un test de crise qui compose sinistre et chute des prix **sans les additionner**. 3. Une simulation des aléas (forêt entière, indépendants) avec distribution, quantiles, erreur de Monte-Carlo. 4. Un tableau de regret. 5. Un bilan élargi : carbone (stock, euros) et biodiversité (indicateurs, évolution).

## 4. Coefficient climatique `k_climat` (D63)

```
dD/dt_eff = k_climat × dD/dt     k_climat ≥ 0 ; 1 par défaut ; choisi par l'utilisateur (brief économique § 5)
δ_k       = k_climat × δ         exact en mode référence (δ(e,c) est proportionnel à g, spec-lot2.md:53) ;
                                  appliqué aussi au δ mesuré (deux inventaires), comme projection de la croissance à venir
P_k       = k_climat × P         production en volume (lot 3 § 5.1) : APPROXIMATION (le recrutement, qui ne dépend pas de g, n'est pas mis à l'échelle), dite avec le résultat
écart(k)  = (k δ − pertes_retirées) / Vc − r          (lot 3 § 4.2, tableau § 4.4)
T_net(k)  = Vc / (k δ − pertes_retirées)
```

* **`k_climat` ne touche que la croissance** : ni les prix, ni λ, ni d. Un climat qui change aussi les aléas est **hors lot** : la décision 5 de Pascal (aléas indépendants, probabilités constantes) vaut aussi pour la corrélation climat / λ ; limite affichée.
* **Deux scénarios affichés** (renommage : `k` devient `k_climat`, dans la spec et dans `vr_scenarios_parametres.yml`) :
  * **« tendance observée »** : `k_climat = 0,96`, appuyé sur l'IGN : production biologique 91,5 → 87,8 Mm³/an entre 2005-2013 et 2013-2021 (communiqué du 12/10/2023, `87,8/91,5 = 0,9596`) ; **provisoire** (source à confirmer par l'`acquereur`, un seul communiqué, toutes essences) ;
  * **« dégradé »** : `k_climat = 0,8`, **provisoire, sans source**, réglable.
* **Deux `k_climat` de bascule** (formules fermées) : `k_capitaliser = (r Vc + pertes_retirées + seuil_decision × Vc)/δ`, `k_recolter = (r Vc + pertes_retirées − seuil_decision × Vc)/δ` : « la décision change quand la croissance tombe à tant de pour cent de ce qu'elle est ».
* `k_climat > 1` : accepté, `indicatif`, raison `k_superieur_a_1` ; `k_climat < 0`, `NA`, non fini : erreur `nemeton_vr_k_invalide`.

## 5. Test de crise (D62)

Un sinistre d'aléa `a` **et** une baisse des prix `π` en même temps. Entrées : `Vc` (€/ha, **à prix constants**), `δ` (€/ha/an), `d = d_a` (lot 3 § 4.1 ; **en volume `part_perdue_volume`** quand elle existe, § 4.8), `π`, `durée_pi` (années).

* **`π` ne porte que sur le bois sain restant** : le prix des bois chablis ou scolytés est déjà dans `d` (lot 3 § 4.6, décote). **`π` est temporaire** : il vaut pendant `durée_pi` ans (défaut **3 ans, provisoire**, réglable), puis les prix reviennent. Le sinistre est **daté** dans l'horizon (`annee_crise`, défaut 1).

```
perte_physique        = d × Vc                       volume emporté, à prix constants
effet_des_cours       = (1 − d) π Vc                 valeur latente du bois sain restant ; temporaire, non réalisée si l'on ne vend pas
perte_instantanee     = perte_physique + effet_des_cours = Vc (d + π − dπ)     jamais Vc (d + π) : le terme −dπ évite le double compte ; rangée dans `controle` (D72, m2), pas dans le résultat
δ_choc                = (1 − d)(1 − π) δ             pendant durée_pi ; ensuite (1 − d) δ
manque_a_gagner_cours = (1 − d) δ π × durée_pi       croissance valorisée au prix bas (€/ha)
T_reconstitution      = d Vc / ((1 − d) δ)           années pour retrouver le capital physique, EN VOLUME (à prix constants), sans nouveau sinistre
années_de_gain_perdues_physique = d Vc / δ ;  années_de_gain_perdues_cours = effet_des_cours / δ        rendues séparément
```

* **Perte physique (d) et effet des cours (π) sont rendus séparément**, jamais en un seul nombre : `perte_instantanee` (leur somme, sans double compte) n'est qu'une **vérification**, dans la sous-liste `controle`, distincte du résultat (D72, m2).
* **π par groupe d'essences** (vecteur nommé) : la crise des scolytes ne touche que l'épicéa et le sapin ; `effet_des_cours` est la somme sur les essences de `(1 − d) π_e Vc_e`. Un π scalaire s'applique à toutes.
* **Défaut `π = 0,30`, provisoire**, appuyé sur 1999 (Lothar, Martin : −25 à −40 % sur le bois sain, **sources citées par le `contradicteur`, non relues par le `dev`**). La mission `acquereur` cherche **un indice de prix du bois SAIN sur pied** (France Bois Forêt, Agreste, ONF) avant et après 1999, 2009 et 2018-2020, par essence ; tant qu'elle n'a pas rendu, `provisoire` (`pi_provisoire`).
* Choix de l'aléa : défaut = celui de plus grande `perte_si_sinistre` (égalité : ordre de P4) ; `portee` lue.
* Cas limites : `π = 1` ou `d = 1` ⇒ `Vc_choc = 0` : `effet_des_cours = 0` si `d = 1`, `T_reconstitution = NA` (`capital_nul`) si `d = 1` ; `π ∉ [0,1]` : erreur ; `δ = NA` : `NA` (`delta_absent`).
* **Carbone (D71)** : c'est **ici, et seulement ici**, que le carbone d'un sinistre est rendu (le ΔC observé du § 8.1 contient déjà les sinistres de la période et n'en retire rien). Entrées facultatives `stock_carbone` (`C_{t_s}`, tC/ha, **à la date du sinistre**, pas `C_t1`) et `prix_carbone` ; le sinistre retire `part_perdue_volume` (lot 3 § 4.8 ; à défaut `part_perdue`, borne haute, raison dite) : `ΔC_sinistre = − part_perdue_volume × C_{t_s}` (tC/ha), converti en tCO₂ par 44/12. **Hypothèse dite (m6)** : pour le carbone, **tout le volume sinistré quitte le peuplement, récupéré ou non** ; le devenir du bois récupéré (produits bois, stockage) est hors périmètre (`reservoirs_exclus`) ; le prix ne touche pas le stock physique.

## 6. Simulation des aléas (D59, D65)

### 6.1 Modèle — entrée : la sortie du lot 3

La simulation **prend `risque_valeur()` et `temps_rotation_capital()` du lot 3** (pas P4 seul). Elle sépare :

* la **part déterministe** du gain annuel : `G_net = G − m_fond × Vc × S` en **mode référence** (lot 3 § 4.4 : la mortalité de fond n'est pas tirée) ; **rien à retirer en mode mesuré** (déjà dans δ) ;
* la **part tirée au hasard** : les aléas de `aleas_rotation` (fichier du lot 3), de ℓ **calés** quand ils existent (`λ_cal`, `d_cal`), sinon `p_max` et `d` de P4 (`provisoire`). **Le multiplicateur de calage `k` du lot 3 (§ 4.3) porte sur le taux de Poisson `lambda_poisson`** (D70, défini en 3 ci-dessous) : `lambda_poisson' = k × lambda_poisson`, donc `P' = 1 − (1 − p_max)^k`, d inchangé ; non calés : `k = 1`. **Une seule règle partout dans ce lot : les multiplicateurs (`k`, ×0,5, ×2) portent sur le taux, jamais sur la probabilité.** Le symbole **λ = `p_max`** reste celui du lot 3 ; le lot 3, additif, applique `k` au produit (`ℓ' = k ℓ`) : l'écart est dit en 3 et rendu dans `ecart_p4`.
* **Modes** : (a) `reference` : gain `δ × S`, déterministe `m_fond`, aléas calés + non calés ; (b) `mesure_avec_sinistres` : gain `δ_mes × S`, aléas = pertes catastrophiques attendues (calés + non calés), pas de `m_fond` ; (c) **`mesure_sans_sinistres` : non simulé** (`mesure_sans_sinistres_non_simule`, les pertes catastrophiques sont déjà dans δ ; on rend seulement la **borne favorable** `T = K/G`, dite favorable) ; (d) `p4` : gain `p4_gain_valeur`, aléas de P4.
* **Cumul** : `C_t` est un **cumul de production nette** (gains moins pertes), **pas un capital** (il peut être négatif) ; `T_i` = premier `t` où `C_t ≥ K` (capital de départ).

Pour chaque histoire `i`, année `t = 1…H` :

1. gain net déterministe `G_net` ;
2. aléa **systémique** : **un** tirage pour toute la forêt ; aléa **localisé** : un tirage **par UGF**, indépendants ;
3. **probabilité de tirage d'un aléa par an** `P_a = 1 − e^{−lambda_poisson_a}` où **`lambda_poisson_a = −ln(1 − p_max_a)`** est le taux de Poisson équivalent à la probabilité annuelle `p_max_a` du lot 3 (D70 : nom distinct du λ du lot 3, qui vaut `p_max`) : **`P_a = p_max_a`** avant calage ; calé ou multiplié par `m` : `P_a' = 1 − e^{−m × lambda_poisson_a} = 1 − (1 − p_max_a)^m`, **toujours < 1, sans écrêtage** (le lot 3, linéaire en `ℓ`, écrête `ℓ_haut` à `d`) ; au plus un sinistre par aléa et par an ; **tous les tirages indépendants** (entre aléas, entre années, **et vis-à-vis du climat**, décision 5 de Pascal), limite à afficher ;
4. perte de l'UGF `u` : `K_u × (1 − Π_{a touchant u}(1 − d_{a,u}))` (jamais plus que `K_u`) [C-3] ; perte de la forêt = somme ;
5. `C_t = C_{t−1} + G_net − perte_t` ; **`T_i` interpolé** : `(t−1) + (K − C_{t−1})/(C_t − C_{t−1})` ; sans aléa, `T = K/G_net` exactement ; `T_i = +∞` (censuré) si non atteint à `H` ; **la part censurée est rendue, la simulation ne meurt pas**.

**Fourchette** : avant calage, `lambda_poisson` ×0,5 / ×2 (D70 : `P_bas = 1 − (1 − p)^0,5`, `P_haut = 1 − (1 − p)^2`, jamais > 1, **sans écrêtage** ; le lot 3 prend `ℓ_haut = 2ℓ` écrêté à `d` : écart dit) [C-4] ; **après calage, la fourchette est l'intervalle de confiance de `m_cata`** transporté par `k` (lot 3 § 4.3, `k_bas`, `k_haut`), pas ×0,5 / ×2. `fourchette = TRUE` : trois jeux, graine commune. **Volume et valeur** (décision 4) : le volume toujours (`part_perdue_volume` mesurée sinon `part_perdue` en borne haute, lot 3 § 4.8) ; la valeur seulement si le lot 3 la rend, sinon `valeur_non_disponible` avec la raison.

### 6.2 Reproductibilité, nombre de tirages, erreur de Monte-Carlo

* **Graine fixée et rendue** avec `RNGkind` (Mersenne-Twister, Inversion, Rejection) ; l'état aléatoire de l'appelant est **restauré**. Même appel ⇒ mêmes nombres. Tirages par **blocs de 1 000 histoires**, taille non réglable. **Les tests fixent la graine et prennent une tolérance en écarts-types.**
* **`n_tirages`** : défaut **10 000** [C-5] ; minimum 100 (`nemeton_vr_n_tirages_trop_petit`) ; `stats` suffit.
* **Quantile** : **statistique d'ordre**, type 1 de Hyndman & Fan (1996) : `x_(⌈n q⌉)` (cité de mémoire, non relu). **Intervalle d'un quantile** : rangs **exacts** `j = qbinom(0,025 ; n ; q)` et `k = qbinom(0,975 ; n ; q) + 1` (loi binomiale du nombre d'observations sous le quantile). **Proportion** : intervalle de **Wilson** (comme le lot 3, annexe C.2 ; Wilson 1927). **Moyenne** : `s/√n`. Un quantile dont l'intervalle touche la censure est rendu « `> H` ».

### 6.3 Sorties

* `T_sans_sinistre` = `K/G_net` ; `mediane` ; **quantiles** (0,5 ; 0,75 ; 0,9 ; 0,95 ; 0,99) avec intervalle ;
* **`T_prudence`** = quantile `1 − seuil_prudence` : **le seul seuil du lot** (décision 3 de Pascal, **10 %**, « durée tenue neuf fois sur dix », convention, réglable comme le taux) (D64) ;
* **`part_sans_sinistre_systemique`** (sans sinistre systémique **avant `T_i`**) ; **médiane par nombre de sinistres systémiques** (0, 1, 2, 3 et plus) avec la part de chaque groupe ; `part_censuree` à `H` (défaut 100 ans [C-6]) ;
* **`histogramme`** : tranches de `tranche_ans = 5`, dernière « 70 ans et plus » (`borne_queue = 70`), censurés compris, jamais d'axe tronqué, somme = `n_tirages` ;
* **`hypotheses`** : les six limites du brief § 7.4 ; `statut` : `indicatif` tant que P4 ou le lot 3 est `provisoire` ; **`NA` avec statut** (`p4_absent`) sans erreur ;
* **`controle`** (sous-liste **distincte du résultat**) : `ecart_p4` (perte annuelle moyenne simulée moins somme additive de P4), `perte_annuelle_moyenne`, `perte_annuelle_ecart_type`, `mode`, `graine`, `rng`.

*La probabilité de pertes cumulées au-delà de 10 % du capital est **retirée** (D64) : aucune décision ni source ne la fonde.*

## 7. Tableau de regret (D60)

Le regret est une **information, jamais une recommandation** : le résultat ne contient aucun champ « recommandation » ; l'écran dit que le minimax de Savage **dépend des options proposées** (Chernoff 1954 ; Milnor 1954 : l'ajout d'une option peut changer le classement des autres ; **cités, non relus**).

**Convention unique : les deux branches en composé**, richesse à l'horizon `h` (défaut 20 ans), €/ha. Par classe de diamètre `c` (brief économique § 6) : `Vc_c`, `δ_c`, `Π_c` (pertes annuelles retirées, lot 3), `g_c = (k_climat δ_c − Π_c)/Vc_c`.

```
garder la classe c     :  W = Vc_c × (1 + g_c)^h
récolter la classe c   :  W = Vc_c × (1 + r)^h              vente au prix du jour, produit placé au taux r (coût d'opportunité)
option                 =  un choix garder / récolter pour CHAQUE classe : capitaliser (tout garder), recolter_<c>, recolter_tout, mixte(f)
mixte(f)               =  f × W(recolter_tout) + (1 − f) × W(capitaliser)      f défaut 0,5
regret(o, s)           =  max_{o'} W(o', s) − W(o, s) ≥ 0 ;   regret maximal d'une option = max_s regret(o, s)
```

* **Crise datée** dans le scénario (`annee_crise`, défaut 1) avec `π` temporaire (`durée_pi`) : le sinistre emporte `d` partout ; la branche « garder » vaut `Vc_c (1−d)(1+g_c)^h` (le taux `g_c` est inchangé par la mise à l'échelle) ; ×`(1 − π)` seulement si l'horizon tombe **dans** `[annee_crise ; annee_crise + durée_pi[`. **`crise_avant_vente = TRUE` par défaut (prudent)** : on vend **après** la crise, datée de l'année `a = annee_crise` (défaut 1) : le bois croît au taux `g_c` jusqu'à `a`, le sinistre emporte `d`, la vente se fait au prix bas, le produit est placé au taux `r` pendant `h − a` ans : **`W(récolter) = Vc_c (1+g_c)^a (1−d)(1−π)(1+r)^(h−a)`** (m1) ; `FALSE` : vente avant la crise, `Vc_c (1+r)^h`.
* **Scénarios par défaut** : `central` (`k_climat = 1`) ; `tendance_observee` (`k_climat = 0,96`) ; `climat_degrade` (`0,8`) ; `crise` (§ 5). Scénarios et options **réglables**. Frais de vente, impôts, reboisement, aménités, biodiversité **ignorés**, dits avec le résultat.
* Rendu : matrice des `W`, matrice des regrets, regret maximal par option, option de regret maximal minimal (`option_regret_minimal`, **pas** « recommandée »). Un regret n'est jamais négatif.

## 8. Bilan élargi (D61, D66, D67)

Le bilan bois du lot 1 **ne change pas** (L4-T22). Deux blocs **à côté**, **qui ne s'additionnent à rien**.

### 8.1 Carbone en euros

**ΔC est calculé à partir des MÊMES volumes que le compte d'actifs du lot 1**, pas de C1 :

```
C_tC/ha         = Σ_e V_e × infradensité_e × BEF × fraction_e     V_e en m³/ha, par essence e ; infradensité_e en t/m³
ΔC_tC           = (C_t1 − C_t0) × S                       tC ; NA avec un seul inventaire (ci-dessous)
ΔC_tCO2         = ΔC_tC × 44/12                           44/12 = 3,6667, rapport des masses molaires CO2/C
valeur_carbone  = ΔC_tCO2 × prix_carbone                  € ; SEUL LE FLUX ΔC est valorisé
```

* **Unité de l'infradensité (D71)** : `infradensite_espar()` rend `infradensite_g_cm3`, en **g/cm³ = t/m³** (masse anhydre sur volume frais) : aucune conversion, `m³ × t/m³ = t` de matière sèche.
* **Un seul inventaire (D71)** : `ΔC = NA`, raison **`second_inventaire_absent`** ; le **stock aérien `C_t0` reste rendu, sans valeur en euros** (un stock n'est pas valorisé, voir plus bas).
* **Le ΔC observé contient déjà les sinistres de la période** (D71) : on n'en retire **rien** ; la liste des sinistres ne modifie pas ΔC. Le carbone d'un sinistre est rendu par `test_de_crise()` seulement (§ 5), comme scénario.
* **Une seule source de fraction** : la colonne `carbon_content_fraction` de `inst/extdata/wood_density.csv` (0,50 ; c'est aussi le défaut de `simuler_itineraire()`) ; **`infradensite_espar()`** pour la densité ; `BEF = 1,30` (défaut de `simuler_itineraire()`, `R/simuler_itineraire.R:195`). **La valeur 0,47 du GIEC (2006, vol. 4, ch. 4) est citée en contrôle** (de mémoire, à relire) : l'écart 0,50 / 0,47 (6 %) est rendu. **C1 n'est pas touché** ; son littéral 0,47 (`R/indicators-families.R:651`) est signalé comme incohérent, hors lot.
* **Contrôle d'ordre de grandeur** : l'IGN donne **81 tC/ha, branches et racines comprises** (communiqué du 12/10/2023, **non relu**) ; le stock aérien calculé est rendu avec son rapport à 81, **jamais bloquant** (l'aérien seul est plus bas).
* **Périmètre dit** : biomasse **aérienne** (tige × BEF) ; sol, litière, racines, produits bois exclus (`reservoirs_exclus`). Ce n'est **pas un revenu** : un flux n'est pas un crédit vendu (additionnalité, permanence) ; libellé « valeur de référence ».
* **`stock_valeur` est retiré** : un stock valorisé à un prix de flux n'a pas de sens.
* **Prix du carbone : trois références, affichées avec leur sens** : (1) **valeur de l'action pour le climat** (France Stratégie, voir les deux éditions ci-dessous) ; (2) **prix du Label bas carbone** (prix constatés des projets) ; (3) **quota EU ETS** (les forêts sont **hors marché**, donné pour mémoire). **Défaut = (1), provisoire** (D67), affiché et modifiable. Le prix choisi, **son édition**, sa référence, son année, son unité d'euros et sa source sont **dans le résultat** ; prix `< 0` : erreur. Même règle que π et `k_climat` : défauts provisoires sourcés partout.
* **Deux éditions de la valeur de l'action pour le climat, avec leur trajectoire publiée (D72 ; citées, non relues)** :
  * **rapport Quinet 2019** (guide VAC de France Stratégie) : **54 €₂₀₁₈/tCO₂ en 2018 → 250 € en 2030** (croissance **linéaire** entre les deux points), **500 € en 2040**, **775 € en 2050** ; entre 2030 et 2040, 2040 et 2050 : linéaire (hypothèse de lecture, dite) ;
  * **mise à jour de mars 2025 de France Stratégie** : **256 €₂₀₂₃/tCO₂ en 2025**, **croissant au taux d'actualisation de 3,2 % par an jusqu'en 2060** ; la valeur 2030 (`256 × 1,032⁵ ≈ 299,7 €₂₀₂₃`, **calculée, à confirmer**) n'est **pas** une valeur publiée relue.
  * **L'édition en vigueur (2025 a priori) est à établir par la mission `acquereur`** du lot 4 (annexe A, point 2). **Tant qu'elle ne l'a pas rendu, le défaut du yml est l'édition 2019** (plus basse en 2030 : 250 contre ≈ 300, donc la plus prudente), `edition_a_confirmer`, `provisoire`.
  * **Conversion à l'année du bilan selon la règle de l'édition retenue** : 2019 = interpolation linéaire entre les points ci-dessus (ex. 2025 : `54 + 196 × 7/12 = 168,33 €₂₀₁₈`) ; 2025 = `256 × 1,032^(année − 2025)` ; puis **euros constants du bilan** (déflateur du lot 1). Hors de la plage publiée d'une édition (avant 2018 ou après 2050 pour 2019 ; après 2060 pour 2025) : pas d'extrapolation, raison `annee_hors_trajectoire`. **Le yml porte l'édition et l'unité d'euros** (`edition`, `euros_annee`).
* Valeur **linéaire** du prix ; ΔC négatif ⇒ valeur négative.

### 8.2 Biodiversité, sans monétisation (D66)

Deux groupes, **jamais fondus** :

* **« sensibles à la gestion »** : B2, B3, N3, **B5** (et les indicateurs de structure), qui répondent à ce que fait le propriétaire. **B5 (m5)** : d'après `R/indicator-config.R`, B5 mesure la répartition des retours LiDAR entre cinq strates de hauteur lue **dans le nuage de points**, c'est-à-dire la **structure verticale du peuplement**, que la gestion modifie (éclaircie, ouverture, étagement), comme B2 ; ce n'est **pas** un proxy spectral à valider comme B4 ni une mesure de voisinage comme B1, N1, N2. Réserve rendue : B5 **sous-estime la stratification des peuplements fermés** (sous-étage sous-échantillonné par le LiDAR HD), raison `lidar_sous_echantillonne` ;
* **« contexte »** : **B1, N1, N2** (protection, distance aux infrastructures, continuité : ils changent avec le voisinage, pas avec la gestion), et les **proxys de télédétection B4, N5**, **signalés** comme tels (`proxy_teledetection`).
* Différence `t1 − t0` et sens **rendus seulement si la méthode et la source sont les mêmes à `t0` et `t1`**, sinon `NA`, raison **`methode_differente`** ; absent d'un inventaire : `indicateur_absent`. Aucun euro, aucune somme, aucune colonne `total`.
* **IBP** (Indice de Biodiversité Potentielle, CNPF ; Larrieu & Gonin 2008, **à vérifier par l'`acquereur`**) : **en option** quand les données d'inventaire le permettent, rendu à part dans le groupe « sensibles à la gestion ».
* Message : « la biodiversité n'est pas monétisée ; elle ne s'ajoute ni au bilan bois ni au carbone ».

## 9. Fonctions proposées

Noms NMT (snake_case français, ≤ 30 caractères). `roxygen` en anglais, **`NAMESPACE` et `man/*.Rd` à la main**.

```r
coefficient_climatique(x, k_climat = 1, mode_delta = NULL)    # § 4
test_de_crise(ugf, alea = NULL, pi = NULL, duree_pi = NULL, annee_crise = NULL,
              stock_carbone = NULL, prix_carbone = NULL, parametres = NULL)  # § 5 (carbone du sinistre : ici seulement)
simulation_rotation(risque, rotation = NULL, n_tirages = NULL, graine = NULL, borne = "central",
                    fourchette = FALSE, horizon_ans = NULL, parametres = NULL)   # § 6 : risque = risque_valeur()
tableau_regret(ugf, options = NULL, scenarios = NULL, horizon_ans = 20, parametres = NULL)  # § 7
bilan_elargi(bilan, volumes = NULL, biodiversite = NULL, prix_carbone = NULL)    # § 8
```

* Paramètres : `inst/extdata/vr_scenarios_parametres.yml` (nouveau, **`provisoire: true`**) : `k_climat: 1`, `k_climat_tendance: 0.96`, `k_climat_degrade: 0.8`, `pi_crise: 0.30`, `duree_pi_ans: 3`, `annee_crise: 1`, `n_tirages: 10000`, `graine`, `horizon_rotation_ans: 100`, `seuil_prudence: 0.10`, `quantiles`, `tranche_ans: 5`, `borne_queue: 70`, `part_recoltee_mixte: 0.5`, `crise_avant_vente: true`, `prix_carbone: {reference: action_climat, edition: quinet_2019, edition_a_confirmer: true, euros_annee: 2018, trajectoire: {2018: 54, 2030: 250, 2040: 500, 2050: 775}, provisoire: true}` (l'édition de mars 2025 : `{edition: fs_2025, euros_annee: 2023, annee: 2025, valeur: 256, taux_croissance: 0.032, jusqu_a: 2060}`). **Rien de `p4_parametres.yml` ni de `vr_risque_parametres.yml` n'est dupliqué.**
* Retours : listes nommées (`valeurs`, `statut`, `indicatif_raisons`, `hypotheses`, `controle`, `graine`).

## 10. Cas limites

| Cas | Comportement |
|---|---|
| `λ = 0` partout | `T = K/G_net` pour toutes les histoires, dispersion nulle, censure 0 |
| `d = 1` | pas d'erreur ; reconstitution plus tard ou censure ; `d = 1` et `P = 1` : censure 1, quantiles « `> H` » |
| `G_net ≤ 0` | `T = ∞` (`gain_nul`) |
| P4 `NA` ou capital `NA` | UGF écartée (`R/p4_foret.R:93`), `ugf_ecartees` rendu ; toutes `NA` : `NA` + statut |
| Plusieurs aléas, même UGF, même année | `1 − Π(1 − d)`, jamais > `K_u` |
| Mode mesuré sans `sinistres.csv` | non simulé, borne favorable `K/G` dite |
| `n_tirages < 100`, `k_climat` invalide, `π ∉ [0,1]`, `prix < 0` | erreurs `nemeton_vr_*` |
| Volume sans valeur | `valeur_non_disponible` + raison |
| Option unique | regret 0, `une_seule_option` |
| Un seul inventaire (carbone) | `ΔC = NA`, `second_inventaire_absent` ; stock aérien rendu sans valeur |
| Année du bilan hors trajectoire de l'édition du prix du carbone | pas d'extrapolation, `annee_hors_trajectoire` |

## 11. Tests d'acceptation chiffrés

Notations : **L4-A** = 2 UGF de 10 ha ; `Vc = 3 000 €/ha` ⇒ `K_u = 30 000`, `K = 60 000 €` ; mode `p4`, `δ = 90 €/ha/an` (3 %), `G = 1 800 €/an` (`90 × 20 ha`). Les tests de simulation **fixent la graine** et prennent une tolérance en écarts-types (sauf L4-T7). `P` = probabilité annuelle de tirage (`P = p_max`, § 6.1) ; recalculés par script le 2026-12-12.

| Test | Cas | Attendu |
|---|---|---|
| **L4-T1** | **k_climat** : `δ = 90`, `Vc = 3 000`, `Π = 12`, `r = 0,02`, `seuil_decision = 0,005` (mixte, `recolter`) | `k = 1` : écart `0,006` ⇒ `capitaliser`, `T_net = 3 000/78 = 38,4615` ; `k = 0,8` : `δ_k = 72`, écart `0` ⇒ `equilibre`, `T_net = 50` ; `k = 0,6` : écart `−0,006` ⇒ `recolter` ; **`k_capitaliser = 0,96667`**, **`k_recolter = 0,63333`** ; scénario « tendance observée » `0,96` ⇒ `δ_k = 86,4`, écart `(86,4−12)/3 000 − 0,02 = 0,0048` ⇒ `equilibre` (`≤ 0,005`) |
| **L4-T2** | **domaine** | `−0,1`, `NA`, `Inf` : `nemeton_vr_k_invalide` ; `1,2` : `k_superieur_a_1` ; `0` : `T_net = NA`, `rotation_infinie` ; **δ mesuré : `k_climat` s'applique aussi** (`δ_mes = 80`, `k = 0,9` ⇒ `72`) ; `k = 1` redonne exactement le lot 3 |
| **L4-T3** | **Crise**, `Vc = 3 000`, `δ = 90`, `d = 0,5`, `π = 0,30`, `durée_pi = 3` | `perte_physique = 1 500` ; `effet_des_cours = 0,5×0,3×3 000 = 450` ; `perte_instantanee = 1 950` (≠ 2 400) ; `manque_a_gagner_cours = 0,5×90×0,3×3 = 40,5` ; **`T_reconstitution = 1 500/45 = 33,3333` (en volume)** ; années de gain perdues : physique `16,6667`, cours `5` (séparées) ; `δ_choc = 31,5` pendant 3 ans puis `45` ; `perte_instantanee = 1 950` n'est que dans `controle` ; **carbone du sinistre (D71, déplacé de L4-T20)** : `stock_carbone C_{t_s} = 80 tC/ha`, `part_perdue_volume = 0,4` ⇒ `−32 tC/ha`, **`−117,33 tCO₂/ha`** (pas `d`, pas `C_t1`) ; volume sinistré **récupéré ou non** : même retrait (hypothèse dite) |
| **L4-T4** | **Dégénérés et groupes d'essences** | `π = 0` : `effet_des_cours = 0`, `T_rec = 33,3333` ; `d = 0` : `perte_physique = 0`, `effet = 900`, `T_rec = 0` ; `d = 1` : `T_rec = NA`, `capital_nul` ; `π = 1,2` : erreur ; **deux essences** : épicéa `Vc = 2 000`, `π = 0,30` ; hêtre `Vc = 1 000`, `π = 0` ; `d = 0,5` ⇒ `effet_des_cours = 0,5×0,30×2 000 = 300` ; `δ = NA` : `NA`, `delta_absent` |
| **L4-T5** | **Choix de l'aléa** : pertes 1 500 (tempête), 1 200, 800, 150 | défaut `tempete` ; égalité : ordre de P4 ; `alea = "incendie"` imposé : son `d` |
| **L4-T6** | **Sans aléa**, L4-A, mode `p4` | **`T = 60 000/1 800 = 33,3333`** partout ; écart-type 0 ; censure 0 ; tous quantiles `33,3333` ; **mode `reference` avec `m_fond = 0,001`** : déterministe `0,001×3 000×20 = 60`, `G_net = 1 740`, **`T = 60 000/1 740 = 34,4828`** |
| **L4-T7** | **Reproductibilité** | même graine : `identical()` ; graines différentes : résultats différents ; graine et `RNGkind` rendues ; `.Random.seed` de l'appelant identique avant / après |
| **L4-T8** | **Loi connue** — entrées en clair : **forêt L4-A (K = 60 000 €, 2 UGF) à rendement 5 %** (`δ = 150`, **`G = 3 000 €/an`**, `K/G = 20`) ; un seul aléa systémique, `P = 0,02`, perte `L = 5 G = 15 000 €` (`d = 0,25`) ; `n = 10 000` | **`T_i = 20 + 5 N_i`** pour toute histoire (`N_i` : sinistres avant `T_i`) ; `P(T = 20) = 0,98^20 = 0,667608` à 4 se (`0,00471` ⇒ ±0,0188) ; `part_sans_sinistre_systemique` idem ; médiane sachant `N = 1` : **25** ; `N = 2` : **30** |
| **L4-T9** | **Systémique contre localisé** : `P = 0,1` ; (a) aléa systémique de perte 600 € ; (b) 2 UGF, aléa localisé de perte 300 € chacune ; `n = 100 000`, 1 an | moyennes **60** (±2,3) ; **variances `0,09×600² = 32 400` et `2×0,09×300² = 16 200`** : rapport `0,5 ± 0,03` |
| **L4-T10** | **Convergence, un test par mode** (D59). L4-A, tempête systémique `P = 0,02`, `d = 0,5` ; incendie localisé `P = 0,01`, `d = 0,8` ; `n = 100 000`. **Chaque ligne donne la valeur simulée (multiplicative) et celle du lot 3 (additif)** | perte annuelle moyenne **exacte** `2×30 000×(1−0,99×0,992) = 1 075,2` (P4 additif `1 080`, `ecart_p4 = −4,8`), **`sd = 5 347,2`, tolérance `4 sd/√n = ±67,6`** ; **(a) mode `p4`** : gain net moyen simulé **`1 800 − 1 075,2 = 724,8`** (lot 3 additif : `720`) ; **(b) mode `reference`** (`m_fond = 0,001`) : simulé **`1 800 − 60 − 1 075,2 = 664,8`** (lot 3 additif : **`660`**, `= δ − pertes_retirées`, § 4.4) ; **(c) mode `mesure_avec_sinistres`** (`δ_mes = 90 €/ha/an`, soit **`G = 1 800 €/an`** ; pas de `m_fond`) : simulé **`724,8`** (lot 3 additif : **`720`**) ; **(d) mode `mesure_sans_sinistres`** : non simulé, `T = K/G` et raison ; **(e) calé, `k = 0,5` sur la tempête seule (D69)** : l'incendie, non calé, reste à `P = 0,01` ; `P'_tempête = 1 − 0,98^0,5 = 0,0100505` ⇒ perte annuelle moyenne **`779,103`**, **`sd = 4 486,7`** (tolérance **`±56,8`**), gain net (mode référence) simulé **`1 800 − 60 − 779,103 = 960,90`** (lot 3 additif, `ℓ' = kℓ` : perte `60 000 × (0,5×0,02×0,5 + 0,8×0,01) = 780`, gain **`960`**) |
| **L4-T11** | **Erreurs de Monte-Carlo** | `n = 10 000`, `q = 0,9` : quantile type 1 `x_(9 000)` ; rangs exacts **`qbinom(0,025) = 8 941`** et **`qbinom(0,975)+1 = 9 059`** ; quantile `0,5` : rangs `4 902`/`5 099` ; moyenne : `s/√n` |
| **L4-T12** | **Wilson** | `p̂ = 0,5`, `n = 10 000` : **[0,49020 ; 0,50980]** ; `p̂ = 0` : **[0 ; 0,000384]** (`z²/(n+z²)`) |
| **L4-T13** | **Dégénérés** : `d = 1`, `P = 1` | censure 1, quantiles « `> H` », pas d'erreur ; `d = 1`, `P = 0,02` : jamais de `T` négatif ; perte d'UGF jamais > `K_u` |
| **L4-T14** | **Histogramme** | tranches de 5, dernière « 70 et plus » ; `33,33` ⇒ `[30 ; 35)` ; `70` et `∞` ⇒ dernière ; somme = `n_tirages` |
| **L4-T15** | **Volume et valeur** | volume seul : `valeur_non_disponible` + raison ; volume et valeur : **même graine**, mêmes sinistres, pertes proportionnelles à `part_perdue_volume` / `d` |
| **L4-T16** | **P4 `NA`** | `NA`, `p4_absent`, aucune erreur ; une UGF `NA` sur deux : écartée et rendue |
| **L4-T17** | **Fourchette** (D70 : multiplicateurs sur le taux) | avant calage, `p_max = 0,02` : `P_bas = 1 − 0,98^0,5 = 0,0100505`, **`P_haut = 1 − 0,98^2 = 0,0396`** (pas `0,04`, pas d'écrêtage) ; un `p_max` de `0,6` ×2 : `1 − 0,4^2 = 0,84 < 1` ; après calage : bornes = IC de `m_cata` ; `T_prudence` bas ≤ central ≤ haut |
| **L4-T18** | **Regret, minimax ≠ capitaliser.** Classes PB (`Vc = 1 000`, `δ = 60`, `Π = 4`, `g = 0,056`) et GB (`2 000`, `30`, `8`, `g = 0,011`) ; `r = 0,02`, `h = 20`, `d = 0,5`, `π = 0,3`, **`annee_crise a = 1`** (m1) ; `crise_avant_vente = TRUE` | `W` (central / dégradé `k=0,8` / crise) : **capitaliser 5 462,73 / 4 711,50 / 2 731,37** ; recolter_PB 3 975,11 / 3 831,48 / **1 783,02** ; **recolter_GB 5 945,47 / 5 337,87 / 2 517,77** ; recolter_tout **4 457,84 / 4 457,84 / 1 569,42** (en crise : `Vc_c (1+g_c)^1 (1−d)(1−π)(1+r)^19`) ; regrets maximaux **626,37 ; 1 970,36 ; 213,60 ; 1 487,62** (capitaliser ; PB ; GB ; tout) ⇒ **option de regret minimal : `recolter_GB`** ; avec `crise_avant_vente = FALSE` : `recolter_GB` regret max 0 |
| **L4-T19** | **Regret : minimax = capitaliser** : options `{capitaliser, recolter_tout}`, scénarios central et dégradé seuls | `W_cap` 5 462,73 / 4 711,50 > `W_rec` 4 457,84 ; regrets de `capitaliser` 0 / 0, de `recolter_tout` **1 004,89 / 253,66** ⇒ option de regret minimal : **`capitaliser`** ; **mixte** : `mixte(0) = capitaliser`, `mixte(1) = recolter_tout`, `mixte(0,5)` : **4 960,29 / 4 584,67** ; regret ≥ 0 ; au moins un regret nul par scénario ; option unique : `une_seule_option` ; aucun champ « recommandation » |
| **L4-T20** | **Carbone** — volumes du lot 1 : `V_t0 = 200`, `V_t1 = 210 m³/ha` (une essence), `S = 10`, `D = 3`, infradensité injectée `0,45 t/m³` (= g/cm³), `BEF = 1,30`, fraction `0,50`, prix injecté `50 €/tCO₂` | `ΔC = 10×0,45×1,3×0,5 = 2,925 tC/ha` ⇒ `29,25 tC` ⇒ **`107,25 tCO₂`** ⇒ **`valeur_carbone = 5 362,50 €`**, par an `1 787,50` ; fraction 0,47 en contrôle : `107,25×0,47/0,50 = 100,82 tCO₂` (écart rendu) ; **avec une liste de sinistres de la période, ΔC est identique au bit près** (rien n'est retiré, D71 ; le carbone du sinistre est testé en L4-T3) ; **un seul inventaire** (`V_t0` seul) : `ΔC = NA`, `second_inventaire_absent`, stock `C_t0 = 200×0,45×1,3×0,5 = 58,5 tC/ha` rendu **sans valeur en euros** ; ni `stock_valeur` ni C1 dans le résultat |
| **L4-T21** | **Prix** (D72) | prix injecté 100 : valeur **10 725** (linéaire) ; défaut = valeur de l'action pour le climat, `provisoire`, `edition_a_confirmer`, avec `edition`, `euros_annee`, source et deux autres références affichées ; **édition 2019, année 2025 : `54 + 196×7/12 = 168,33 €₂₀₁₈`** (puis euros du bilan) ; 2030 : `250` ; 2040 : `500` ; 2060 : `annee_hors_trajectoire` ; **édition 2025 : 2025 `256 €₂₀₂₃`, 2030 `256×1,032⁵ = 299,67`** (calculée) ; prix `< 0` : erreur |
| **L4-T22** | **Biodiversité à côté** | B1, N1, N2 dans « contexte » ; B2, B3, N3, **B5** dans « sensibles » (B5 : `lidar_sous_echantillonne` rendue) ; B4, N5 : `proxy_teledetection` ; méthode différente à `t0` / `t1` : `NA`, `methode_differente` ; **aucune colonne `total`**, aucun euro ; bilan bois du lot 1 **identique au bit près** avec et sans `bilan_elargi()` |
| **L4-T23** | **Aucun chiffre en dur** | `π`, `durée_pi`, `k_climat`, `n_tirages`, seuil de prudence, prix du carbone lus de `vr_scenarios_parametres.yml` ; fraction lue de `wood_density.csv` ; C1 inchangé (non-régression) |

## 12. Décisions et choix

| N° | Décision |
|---|---|
| **D59** (B1) | La simulation prend la sortie du lot 3 : part déterministe (`m_fond × Vc` en mode référence, rien en mesuré) séparée de la part tirée ; `k` de calage sur λ ; mode mesuré sans sinistres non simulé (borne favorable dite) ; un test par mode (L4-T10) |
| **D60** (B2) | Regret : deux branches en composé ; options par classe de diamètre ; crise datée, π temporaire ; `crise_avant_vente = TRUE` ; information, pas recommandation ; un test où le minimax est `capitaliser` (L4-T19) ; dépendance du minimax aux options dite (Chernoff, Milnor) |
| **D61** (B3) | Carbone depuis les volumes du compte d'actifs × infradensité × BEF × fraction (colonne de `wood_density.csv`, 0,47 du GIEC en contrôle) ; C1 non utilisé ; le sinistre retire `part_perdue_volume` ; contrôle IGN 81 tC/ha |
| **D62** (M1) | π sur le bois sain restant, temporaire (3 ans), 0,30 provisoire, par groupe d'essences ; perte physique et effet des cours séparés ; reconstitution en volume |
| **D63** (M2) | `k_climat` (renommé), deux modes de δ, scénarios « tendance observée » 0,96 et « dégradé » 0,8 |
| **D64** (M3) | Un seul seuil : le seuil de prudence ; probabilité de pertes cumulées retirée ; Q-L4-2 tranchée |
| **D65** (M4) | Wilson ; quantile type 1 ; rangs exacts `qbinom` ; tirage `P = 1 − e^{−λ}` ; L4-T10 `sd = 5 347,2`, ±67,6 |
| **D66** (M5) | Biodiversité en deux groupes, `methode_differente`, IBP en option |
| **D67** (M6) | Trois références de prix du carbone ; défaut = valeur de l'action pour le climat, provisoire ; `stock_valeur` retiré ; seul le flux est valorisé |
| **D68** (mineurs) | L4-T8 en clair ; date du `C_t` du sinistre ; `mixte` testé ; [C-4] : après calage, fourchette = IC de `m_cata` ; `C_t` = cumul de production ; `P_k` approximation dite ; sous-liste `controle` ; Q-L4-6 à 8 tenues, décision 5 aussi pour climat / λ |
| **D69** (M1) | L4-T10 (e) : le calage `k = 0,5` ne porte que sur la tempête ; l'incendie non calé reste à `P = 0,01` ; `P' = 0,0100505`, perte 779,103, `sd = 4 486,7` (±56,8), gain 960,90 simulé / 960 en additif (lot 3) |
| **D70** (M2) | Le taux de Poisson s'appelle `lambda_poisson` (`= −ln(1 − p_max)`) ; « λ = `p_max` » reste le symbole du lot 3 ; les multiplicateurs (`k`, ×0,5, ×2) portent sur le taux : `P' = 1 − (1 − p)^m` ; L4-T17 : 0,0100505 / 0,0396, sans écrêtage ; écart avec le lot 3 (`ℓ_haut = 2ℓ` écrêté à `d`) dit |
| **D71** (M3) | Carbone : un seul inventaire ⇒ `ΔC = NA` (`second_inventaire_absent`), stock aérien rendu sans valeur ; le ΔC observé contient déjà les sinistres, on n'en retire rien ; le carbone d'un sinistre n'est rendu que par `test_de_crise()` ; `C = Σ_e V_e × infradensité_e × BEF × fraction_e`, infradensité en g/cm³ = t/m³ ; tout le volume sinistré quitte le peuplement, récupéré ou non (hypothèse dite) |
| **D72** (M4) | Prix du carbone : défaut = valeur de l'action pour le climat (D67) ; deux éditions écrites avec leur trajectoire (Quinet 2019 : 54 → 250 → 500 → 775 ; mars 2025 : 256 €₂₀₂₃ en 2025 à +3,2 %/an) ; édition en vigueur à établir par l'`acquereur` ; conversion à l'année du bilan selon l'édition ; le yml porte l'édition et l'unité d'euros |
| **m1 à m5** | m1 vente après la crise datée `a` : `W = Vc_c (1+g_c)^a (1−d)(1−π)(1+r)^(h−a)` (L4-T18 recalculé) ; m2 `perte_instantanee` dans `controle` ; m3 L4-T10 (b), (c) : valeur simulée et valeur du lot 3 écrites ; m4 L4-T10 (c) : 90 €/ha/an, `G = 1 800 €/an` ; m5 B5 dans « sensibles à la gestion » (structure verticale mesurée, comme B2) |
| **[C-3]** | Pertes d'UGF multiplicatives (jamais > capital) |
| **[C-4]** | Avant calage λ ×0,5 / ×2 (écrêté) ; après calage IC de `m_cata` |
| **[C-5]** | 10 000 tirages |
| **[C-6]** | Horizon 100 ans, censure rendue |

*Retirés de la révision 1 : [C-1] (illustration 0,9 k), [C-7] (probabilité de perte > 10 %), [C-8] (remplacé par D63), [C-9] (remplacé par D60), [C-10] (remplacé par D67).*

## 13. Questions ouvertes (recommandation)

* **Q-L4-1.** Ampleur et durée de `π`, par groupe d'essences. *(Mission `acquereur` : indice de prix du bois sain ; 0,30 sur 3 ans provisoire.)*
* **Q-L4-2.** *Tranchée (D64) : un seul seuil, celui de prudence.*
* **Q-L4-3.** Édition en vigueur de la valeur de l'action pour le climat (2019 ou mars 2025) et sa valeur 2030. *(Tranchée en partie par D72 : les deux trajectoires sont écrites ; l'`acquereur` établit l'édition en vigueur ; en attendant, défaut 2019, `edition_a_confirmer`.)*
* **Q-L4-4.** Carbone : sol, litière, racines. *(Aérien seul au lot 4 ; contrôle IGN 81 tC/ha affiché.)*
* **Q-L4-5.** *Tranchée (D60) : `crise_avant_vente = TRUE`.*
* **Q-L4-6.** `k_climat` aussi sur λ et d. *(Non : la décision 5 de Pascal vaut aussi pour la corrélation climat / λ.)*
* **Q-L4-7.** Aléas corrélés. *(Hors lot ; piste : série annuelle DSF.)*
* **Q-L4-8.** Prix qui varient dans la simulation. *(Hors lot : le test de crise le couvre en un coup.)*
* **Q-L4-9.** Incohérence C1 (0,47) / `wood_density.csv` (0,50) / `simuler_itineraire` (0,50). *(Signalée ; harmoniser C1 dans une mission à part, non bloquante.)*

## Annexe A — Découpage en missions par dépôt

Ordre : `nemeton` (`acquereur`, `testeur`, `dev`), puis `nemetonshiny` **en dernier**. Préalable : lot 3 livré (`risque_valeur()`, `temps_rotation_capital()`).

**`nemeton`** (ordre écrit = ordre d'exécution)
1. **`acquereur` — prix du bois sain** : indice de prix du bois **sain sur pied** (France Bois Forêt, Agreste, ONF) avant/après 1999, 2009, 2018-2020, par groupe d'essences ; durée du creux ; relire les « −25 à −40 % » du contradicteur ; au moins deux sources.
2. **`acquereur` — carbone** : **établir l'édition en vigueur de la valeur de l'action pour le climat** (Quinet 2019 ou mise à jour de mars 2025 de France Stratégie, 2025 a priori), relire les deux trajectoires (54 → 250 → 500 → 775 €₂₀₁₈ ; 256 €₂₀₂₃ en 2025 à +3,2 %/an jusqu'en 2060), confirmer la valeur 2030 de l'édition 2025 et la règle de conversion à l'année du bilan ; prix du Label bas carbone, quota EU ETS ; **relire** la fraction 0,47 du GIEC (2006) ; vérifier BEF 1,30 ; **relire le communiqué IGN du 12/10/2023** (81 tC/ha ; 91,5 → 87,8 Mm³/an) ; vérifier Larrieu & Gonin (2008) pour l'IBP.
3. **`testeur`** : L4-T1 à L4-T23 **sans lire l'implémentation** ; recalculer à la main T1, T3, T8, T9, T10, T18, T19, T20.
4. **`dev`** : `vr_scenarios_parametres.yml`, `coefficient_climatique()`, `test_de_crise()` ; L4-T1 à T5.
5. **`dev`** : `simulation_rotation()` (dépend du lot 3) ; L4-T6 à T17.
6. **`dev`** : `tableau_regret()` (par classe, composé) ; L4-T18, T19.
7. **`dev`** : `bilan_elargi()` (volumes du lot 1, infradensité, fraction de `wood_density.csv`) ; L4-T20 à T23.
8. **`dev`** : documentation à la main, NEWS, PLAN, version, **brief `nemetonshiny`**.

**`nemetonshiny`** (en dernier) — 9. Onglet : `k_climat` (deux scénarios), test de crise (perte physique et effet des cours séparés), **graphique de la traîne** (histogramme par 5 ans, repères sans sinistre / médiane / seuil de prudence, dernière tranche « 70 ans et plus », explication en trois phrases, tableau « nombre de sinistres, part des histoires, rotation médiane »), tableau de regret (information, hypothèses dont la dépendance aux options), bilan élargi (trois prix du carbone affichés, biodiversité en deux groupes) ; `i18n$t()`.

**`sommieR`** : aucune mission au lot 4.

## Annexe B — Références

* Brief économique § 5 ; Reed (1984), *J. Environ. Econ. Manage.* 11 (**non relue**).
* Wilson (1927), *JASA* 22:209 ; Hyndman & Fan (1996), *Am. Stat.* 50:361 (quantiles, **de mémoire**) ; David & Nagaraja (2003), *Order Statistics*.
* Savage (1951), *JASA* 46 ; Chernoff (1954), *Econometrica* 22:422 ; Milnor (1954) : regret minimax et dépendance aux options (**non relus**).
* IPCC (2006), *Guidelines*, vol. 4, ch. 4 (0,47) ; IGN, communiqué du 12/10/2023 (**non relu**) ; Quinet (2019), *La valeur de l'action pour le climat* (**non relu**) ; France Stratégie, guide VAC et mise à jour de mars 2025 (**non relus**).
* Larrieu & Gonin (2008), IBP, CNPF (**à vérifier**) ; Patacca et al. (2023) ; Seidl et al. (2016) ; specs 054, 072 (P4), 076 lots 1 à 3.
