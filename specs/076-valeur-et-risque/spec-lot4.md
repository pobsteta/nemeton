# Spec 076 — Onglet « Valeur & risque », lot 4 : scénarios

* **Statut** : révision 1 (mission 237, 2026-12-12), **avant critique** du `contradicteur`. **Aucun code.** Les choix de la première rédaction sont marqués **[C-n]** et listés au § 12 ; les questions ouvertes sont au § 13, avec une recommandation chacune. Délégation de Pascal du 2026-11-18 : valeur la plus prudente et la plus réversible.
* **Sources** : brief `nemetonplateforme/pilotage/briefs/brief-nemetonplateforme-onglet-economique.md` (§ 4 « limites en contexte de changement climatique », § 5 : λ, s, **k** ; § 11 bis, **décision 9** du 2026-12-05) ; brief `brief-nemeton-rotation-capital-simulation.md` (**parties C et D**, § 7.1 à 7.5, § 8, **§ 9 bis** du 2026-12-12 : aléas indépendants, forêt entière, seuil 10 %, volume et valeur) ; lot 1 `spec.md`, lot 2 `spec-lot2.md`, lot 3 `spec-lot3.md` (révision 4, fusionné, nemeton #804) ; spec 072 (P4).
* **Portée** : coefficient climatique `k` sur la croissance ; test de crise (sinistre + baisse des prix, ensemble) ; simulation reproductible des aléas, forêt entière, distribution du temps de rotation (graphique de la traîne rendu en données) ; tableau de regret entre options de gestion ; bilan élargi (carbone en euros, biodiversité à côté).
* **Hors portée** : tout code ; l'affichage (brief `nemetonshiny`, partie D) ; la **valeur potentielle** (en attente de Max Bruciamacchie, mail du 2026-12-06) ; l'enchaînement des aléas (aucune source ne le chiffre, décision 5 de Pascal) ; le niveau « bloc d'UGF » (décision 6).

## 1. Besoin

Les lots 1 à 3 donnent le capital, ce qu'il produit, ce qu'il risque **en moyenne**. Trois choses manquent au propriétaire : (1) **et si la croissance baisse** (climat) ? ; (2) **et si une catastrophe tombe en même temps que les prix s'effondrent** (tempête de 1999, scolytes) ? ; (3) la moyenne cache une **traîne** de mauvaises histoires : il faut la montrer, et dire ce que l'on perd et ce que l'on gagne à chaque option de gestion quand le futur se trompe d'avis (regret). Enfin, le bilan ne compte que le bois : la décision 9 demande le carbone en euros et la biodiversité **à côté**, jamais additionnée.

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
| Carbone : C1 | `R/indicators-families.R:522` (`indicateur_c1_biomasse`), **`fraction_carbone <- 0.47` en littéral (`:651`)**, `AGB = 2,5 × (pzabove2/100) × zmean^1,5` (`:650`, chemin LiDAR) | Seul stock carbone du cœur : biomasse **aérienne** ; E2 (`R/indicator-config.R:458`) = émissions **évitées**, autre grandeur |
| Biodiversité | B1 à B3, N1 à N3 (base) ; B4, B5, N5 (conditionnels) | Indicateurs `nemeton` existants |
| Aléatoire, prix du carbone, simulation, regret | **aucun** (`grep` de `prix_carbone`, `tCO2` : seulement `R/parametres_filiere_bois.R` = substitution, `R/indicator-config.R` = E2) | Tout est à créer |

## 3. Ce qui manque

1. Un `k` sur la croissance, rendu avec ses effets sur δ, la décision, le temps de rotation. 2. Un test de crise qui compose sinistre et chute des prix **sans les additionner**. 3. Une simulation des aléas (forêt entière, indépendants) avec distribution, quantiles, erreur de Monte-Carlo. 4. Un tableau de regret. 5. Un bilan élargi : carbone (stock, euros) et biodiversité (indicateurs, évolution).

## 4. Coefficient climatique `k` (décision N1)

```
dD/dt_eff = k × dD/dt            k ≥ 0 ; 1 par défaut ; choisi par l'utilisateur (brief économique § 5)
δ_k       = k × δ_ref            exact : δ(e,c) est proportionnel à g (spec-lot2.md:53)
P_k       = k × P                production en volume (lot 3 § 5.1)
écart(k)  = (k δ − pertes_retirées) / Vc − r          (lot 3 § 4.2, tableau § 4.4)
T_net(k)  = Vc / (k δ − pertes_retirées)
```

* **`k` ne touche que la croissance** : ni les prix, ni λ, ni d (le climat qui change aussi λ est hors lot : probabilités constantes, § 7.4 du brief, limite affichée).
* **δ mesuré (deux inventaires)** : `k` **n'est pas appliqué** (la croissance est observée) ; raison `k_ignore_mode_mesure` ; le résultat rend δ inchangé.
* **Aucune table de valeurs de `k` n'est livrée** (aucune source écrite). Le résultat rend, en plus du `k` choisi, les **deux `k` de bascule** (formule fermée) : `k_capitaliser = (r Vc + pertes_retirées + seuil_decision × Vc)/δ` et `k_recolter = (r Vc + pertes_retirées − seuil_decision × Vc)/δ`. C'est la réponse sans inventer de scénario : « la décision change quand la croissance tombe à tant de pour cent de ce qu'elle est ».
* `k > 1` : accepté, statut `indicatif` raison `k_superieur_a_1` ; `k < 0`, `NA`, non fini : erreur de classe `nemeton_vr_k_invalide`.
* Un `k` donné est rendu avec le tableau des décisions pour `k` ∈ {`k`, `0,9 k`, `0,8 k`} **uniquement comme illustration** (pas de prédiction) [C-1].

## 5. Test de crise (décision N2)

Un sinistre d'aléa `a` **et** une baisse des prix de `π` (part, `0 ≤ π ≤ 1`) en même temps. Entrées : `Vc` (€/ha), `δ` (€/ha/an), `d = d_a` (lot 3 § 4.1), `π`.

```
perte_stock          = d × Vc                                    volume emporté, valorisé à l'ancien prix (lot 3 § 4.6)
Vc_choc              = (1 − d)(1 − π) × Vc                       stock restant, au nouveau prix
perte_totale_valeur  = Vc − Vc_choc = Vc (d + π − d π)           PAS Vc (d + π) : le terme −dπ évite le double compte
δ_choc               = (1 − d)(1 − π) × δ                        croissance du stock restant, prix baissé
années_de_gain_perdues = perte_totale_valeur / δ
T_reconstitution     = perte_totale_valeur / δ_choc              années pour retrouver Vc, sans nouveau sinistre
```

* **Choix de l'aléa** : défaut = celui de plus grande `perte_si_sinistre` (égalité : ordre de P4) ; réglable ; `portee` lue (systémique : toute la forêt).
* **`π`** : **provisoire, réglable, `0,30`** [C-2], **sans source**. Une mission `acquereur` (annexe A, 1) cherche l'ampleur observée après **1999** (Lothar, Martin), **2009** (Klaus) et la **crise des scolytes** (2018-2020), par essence, dans les mercuriales publiques (France Bois Forêt, Agreste, ONF, DSF) ; **tant qu'elle n'a pas rendu**, `π` est marqué `provisoire` et le statut est `indicatif` (`pi_provisoire`). Aucun chiffre de 1999, 2009 ou des scolytes n'est affirmé ici.
* Le prix vient du lot 1 (grille) : `π` s'applique à **toute la grille** ; un `π` par essence est possible (vecteur nommé), non exigé.
* Cas limites : `π = 1` ou `d = 1` ⇒ `Vc_choc = 0`, `δ_choc = 0` : `T_reconstitution = NA`, raison `capital_nul` (jamais `Inf`) ; `d = 0` ou `π = 0` : un seul des deux effets (formule inchangée) ; `δ = NA` : `NA`, `delta_absent`.
* **Carbone et crise** : la perte de stock emporte `d × stock_C` (§ 9) ; **le prix ne touche pas le stock physique de carbone**.

## 6. Simulation des aléas (décision N3)

### 6.1 Modèle

Forêt entière, UGF `u = 1…U`, surface `S_u`, capital `K_u = S_u × Vc_u` (ou en volume `S_u × V_u`), gain brut annuel `G_u = K_u × rendement_brut_u` (P4 : `p4_rendement_brut` ; volume : accroissement du lot 3 § 5.1), `K = Σ K_u`, `G = Σ G_u`. Pour chaque histoire `i`, année `t = 1, 2, …, H` :

1. gain `G` ;
2. aléa **systémique** `a` : un seul tirage de Bernoulli(`λ_a`) pour toute la forêt ; s'il tombe, chaque UGF subit `d_{a,u}` ;
3. aléa **localisé** `a` : un tirage de Bernoulli(`λ_a`) **par UGF**, indépendants ;
4. tous les tirages sont **indépendants** entre aléas et entre années (décision 5 de Pascal, limite à afficher) ;
5. perte de l'UGF `u` : `K_u × (1 − Π_{a touchant u}(1 − d_{a,u}))` (**jamais plus que `K_u`**, [C-3]) ; perte de la forêt = somme ;
6. `C_t = C_{t−1} + G − perte_t` ; **`C` n'est pas plafonné à 0** (il peut être négatif) ;
7. **`T_i`** = premier `t` où `C_t ≥ K`, **interpolé linéairement** dans l'année : `T = (t−1) + (K − C_{t−1})/(C_t − C_{t−1})`. Sans aléa, `T = K/G` exactement (critère du brief § 10). `T_i = +∞` (censuré) si non atteint à `H` ; **la part censurée est rendue, la simulation ne meurt pas** (brief § 7.5).

`λ_a`, `d_{a,u}`, `portee` : **tirés du lot 3** (`risque_valeur()`) — `λ_cal` et `d_cal` quand ils existent, sinon `p_max` et `d` de P4 (`provisoire`). **Fourchette** (lot 3 § 4.1 : elle porte sur ℓ = λ·d) : `borne` ∈ `bas`, `central` (défaut), `haut` multiplie **λ** (pas d) par le facteur de la borne, **écrêté à λ ≤ 1** [C-4] ; `fourchette = TRUE` lance les trois (graine commune). **Volume et valeur** (décision 4 de Pascal) : le volume toujours (accroissement et `part_perdue_volume`, lot 3 § 4.8) ; la valeur seulement si le lot 3 la rend (table sur arbres sains **et** mercuriale par classe et qualité) ; sinon `valeur_non_disponible` avec **la raison dite** (pas de valeur muette).

### 6.2 Reproductibilité, nombre de tirages, erreur de Monte-Carlo

* **Graine fixée** (`graine`, entier ; défaut du fichier de paramètres) **et rendue** avec le résultat, avec `RNGkind` (Mersenne-Twister, Inversion, Rejection) ; l'état aléatoire de l'appelant est **restauré** (`withr::with_seed` ou `set.seed` + `on.exit`). Même appel ⇒ mêmes nombres (au bit près). Tirages par **blocs de 1 000 histoires**, taille de bloc **non réglable** (la reproductibilité en dépend), mémoire bornée.
* **`n_tirages`** : défaut **10 000** [C-5] (provisoire, réglable) ; minimum 100 (en deçà : erreur `nemeton_vr_n_tirages_trop_petit`) ; aucune dépendance nouvelle : `stats` suffit.
* **Erreur de Monte-Carlo dite pour chaque sortie** : pour une **proportion** `p̂` : `se = √(p̂(1−p̂)/n)` (au pire `0,5/√n` : **0,005** à `n = 10 000`) ; pour un **quantile** `q` : intervalle à 95 % **sans loi**, par les rangs binomiaux `j = ⌊nq − 1,96 √(nq(1−q))⌋`, `k = ⌈nq + 1,96 √(nq(1−q))⌉` (David & Nagaraja, *Order Statistics*, 2003 ; **non relue**) ; pour une moyenne : `s/√n`. Un quantile dont l'intervalle touche la censure est rendu « `> H` ».

### 6.3 Sorties (brief § 7.2)

* `T_sans_sinistre` = `K/G` (borne basse) ; `mediane` ; **quantiles** (défaut 0,5 ; 0,75 ; 0,9 ; 0,95 ; 0,99), chacun avec son intervalle ;
* **`T_prudence`** = quantile `1 − seuil_prudence` (**seuil de prudence 10 %**, décision 3 : « durée tenue neuf fois sur dix », convention, réglable comme le taux) ;
* **`part_sans_sinistre_systemique`** : part des histoires sans aucun sinistre systémique **avant `T_i`** ; **médiane par nombre de sinistres systémiques** (0, 1, 2, 3 et plus) avec la part de chaque groupe ;
* **`part_censuree`** à l'horizon `H` (défaut 100 ans [C-6]) ;
* **`proba_perte_seuil`** : probabilité que les **pertes cumulées sur `horizon_perte` ans** (défaut `horizon_ans` de P4, 20) dépassent **`seuil_perte` = 10 % du capital** (strictement, tolérance relative 1e-9) [C-7]. Distincte du seuil de prudence (quantile du temps) : les deux « 10 % » du brief ne sont **pas** la même grandeur ; la question Q-L4-2 le fait confirmer ;
* **`histogramme`** (partie D rendue en données) : effectifs par tranches de `tranche_ans = 5` ans, **dernière tranche « 70 ans et plus »** (`borne_queue = 70`) qui contient aussi les censurés, **jamais d'axe tronqué** ; somme des effectifs = `n_tirages` ;
* `ecart_p4` : écart entre la perte annuelle moyenne simulée et la somme additive de P4 (§ 10, L4-T10) ; `diagnostic` : moyenne et écart-type de la perte d'une année ;
* `hypotheses` : les six limites du brief § 7.4, **rendues avec le résultat** (années indépendantes ; aléas indépendants ; croissance inchangée après sinistre ; prix constants ; probabilités constantes ; paramètres P4 provisoires) ;
* `statut` : `indicatif` tant que `provisoire: true` côté P4 ou lot 3 (`lambda_provisoire`) ; **`NA` avec statut** (`p4_absent`) quand P4 est `NA`, **sans erreur** (brief § 7.5).

## 7. Tableau de regret (décision N4)

Options de gestion `o` et scénarios `s` ; **résultat** `W(o, s)` = richesse à l'horizon `h` (défaut 20 ans) en €/ha, **pour la forêt avec `Vc`, `δ`, pertes annuelles retirées `Π`, taux `r`** :

```
capitaliser          W_cap(s)  = Vc_s + h × (k_s δ − Π_s)                 le stock continue de croître, net du risque
recolter_et_placer   W_rec(s)  = Vc × (1 + r)^h                          vente au prix du jour, produit placé au taux r (coût d'opportunité)
mixte(f)             W_mix(s)  = f × W_rec + (1 − f) × W_cap(s)           f = part récoltée, défaut 0,5
regret(o, s)         = max_{o'} W(o', s) − W(o, s)  ≥ 0
règle minimax        = l'option dont le regret maximal sur les scénarios est le plus petit
```

* **Scénarios par défaut** : `central` (`k = 1`, pas de crise) ; `climat_degrade` (`k` choisi par l'utilisateur, défaut `0,8` **provisoire** [C-8]) ; `crise` (test de crise § 5 en année 0 : `Vc_choc`, `δ_choc`, `Π_choc = Π × (1−d)(1−π)`). Scénarios et options **réglables** (liste nommée) ; aucun scénario n'est présenté comme prévision.
* **`W_rec` suppose la vente avant la crise** (favorable à la récolte) : `crise_avant_vente = FALSE` par défaut [C-9] ; `TRUE` applique `(1 − π)` à `W_rec` (la plus prudente pour la comparaison, à retenir si Pascal préfère). Frais de vente, impôts, reboisement, aménités et biodiversité **ignorés** : dits avec le résultat.
* Rendu : matrice des `W`, matrice des regrets, regret maximal par option, option minimax, **et** le meilleur scénario par option. Un regret n'est **jamais négatif**.
* Statut `indicatif` : `k` et `π` provisoires, `r` de la vocation, `Π` du lot 3.

## 8. Bilan élargi (décision N5, décision 9 de Pascal)

Le bilan bois du lot 1 **ne change pas** (test L4-T22 : identique au bit près, avec ou sans le bilan élargi). Le lot 4 ajoute, **à côté**, deux blocs qui **ne s'additionnent à rien**.

### 8.1 Carbone en euros

```
ΔC_tC           = (C_t1 − C_t0) × S                       tC ; C en tC/ha (aérien)
ΔC_tCO2         = ΔC_tC × 44/12                           44/12 = 3,6667 : rapport des masses molaires CO2 / C
valeur_carbone  = ΔC_tCO2 × prix_carbone                  € ; prix_carbone en €/tCO2
par an          = valeur_carbone / D                      D : durée entre inventaires (lot 1)
stock_valeur    = C_t1 × S × 44/12 × prix_carbone         valeur du stock, pour mémoire
```

* **Méthode du stock** : biomasse aérienne × **fraction de carbone 0,47** de C1 (`R/indicators-families.R:651`, littéral aujourd'hui ; le `dev` en fait une **constante partagée**, sans changer C1). La fraction par défaut du GIEC (*2006 IPCC Guidelines*, vol. 4, ch. 4 : 0,47) est **citée de mémoire, à relire** ; l'unité exacte de C1 (`tC/ha` ?) est **à vérifier** par le `dev` avant d'écrire (`nemeton_vr_unite_c1_incertaine` si elle ne l'est pas).
* **Périmètre dit avec le résultat** : biomasse **aérienne** seule ; sol, litière, bois mort, racines et produits bois **exclus** (raison `reservoirs_exclus`). Ce n'est **pas** un revenu : un stock n'est pas un crédit vendu (additionnalité, permanence) ; libellé « valeur de référence du carbone ».
* **Prix du carbone** : **affiché et modifiable** (décision 9). **Défaut : aucun chiffre inventé** : `prix_carbone` du fichier de paramètres vaut `null` ; sans prix saisi, `valeur_carbone = NA`, raison `prix_carbone_absent`, et le prix attendu est **affiché vide à remplir**. Une mission `acquereur` (annexe A, 2) propose une référence sourcée (prix constatés du **Label bas carbone**, marché européen) ; si elle aboutit, elle devient le défaut `provisoire`, la source affichée à côté [C-10]. Le prix est **par tCO2**, **en euros constants** (lot 1, annexe), jamais déflaté deux fois.
* Valeur **linéaire** du prix (doubler le prix double la valeur : L4-T21). Perte de carbone d'un sinistre : `d × C_t` (négative) ; ΔC négatif ⇒ valeur négative, signe rendu.
* Statut `indicatif` (`prix_carbone_provisoire` si le défaut est celui de la mission ; `reservoirs_exclus` toujours).

### 8.2 Biodiversité, sans monétisation

* Pour B1, B2, B3, N1, N2, N3 (et B4, B5, N5 quand calculés) : valeur à `t0`, valeur à `t1`, **différence** et **sens** (progrès / recul, selon le sens d'`indicator-config`, `R/indicator-config.R`), **sans euro, sans somme, sans moyenne** (aucune colonne `total`) ; indicateur absent d'un des deux inventaires : `NA`, `indicateur_absent`.
* Un message dit, en clair : « la biodiversité n'est pas monétisée ; elle ne s'ajoute pas au bilan bois ni au carbone ».

## 9. Fonctions proposées

Noms NMT (snake_case français, ≤ 30 caractères). Documentation `roxygen` en anglais, **`NAMESPACE` et `man/*.Rd` à la main** (pas de `devtools::document()`).

```r
coefficient_climatique(x, k = 1, mode_delta = NULL)          # § 4 : δ_k, décisions, T_net, k de bascule
test_de_crise(ugf, alea = NULL, pi = NULL, parametres = NULL) # § 5
simulation_rotation(ugf, risque = NULL, n_tirages = NULL, graine = NULL, borne = "central",
                    fourchette = FALSE, horizon_ans = NULL, parametres = NULL)   # § 6
tableau_regret(ugf, options = NULL, scenarios = NULL, horizon_ans = 20, parametres = NULL) # § 7
bilan_elargi(bilan, carbone = NULL, biodiversite = NULL, prix_carbone = NULL)   # § 8
```

* `ugf` : sortie de P4 ou de `risque_valeur()` / `production_valeur()` (lots 2 et 3). **Pas de dépendance à `sommieR`**, aucune dépendance nouvelle de paquet.
* Paramètres : `inst/extdata/vr_scenarios_parametres.yml` (nouveau, **`provisoire: true`**) : `k: 1`, `pi_crise: 0.30`, `n_tirages: 10000`, `graine`, `horizon_rotation_ans: 100`, `seuil_prudence: 0.10`, `seuil_perte: 0.10`, `horizon_perte_ans: 20`, `quantiles`, `tranche_ans: 5`, `borne_queue: 70`, `k_climat_degrade: 0.8`, `part_recoltee_mixte: 0.5`, `crise_avant_vente: false`, `prix_carbone: null`. **Aucune valeur de `p4_parametres.yml` ni de `vr_risque_parametres.yml` n'est dupliquée** (lues, jamais recopiées).
* Retours : listes nommées (`valeurs`, `statut`, `indicatif_raisons`, `hypotheses`, `graine`) comme `risque_valeur()`.

## 10. Cas limites

| Cas | Comportement |
|---|---|
| `λ = 0` partout | `T = K/G` pour toutes les histoires, dispersion nulle, part censurée 0 |
| `d = 1` (perte = tout le capital) | pas d'erreur ; l'histoire se reconstitue plus tard ou est censurée ; `d = 1` et `λ = 1` : part censurée 1, quantiles « `> H` » |
| `G ≤ 0` (UGF sans gain) | `T = ∞` pour tous (`gain_nul`) ; jamais de division par zéro |
| P4 `NA` ou capital `NA` pour une UGF | l'UGF est écartée (comme `p4_ruine_foret()`, `R/p4_foret.R:93`), `ugf_ecartees` rendu ; toutes `NA` : résultat `NA` + statut |
| Plusieurs aléas sur la même UGF et la même année | perte multiplicative `1 − Π(1 − d)`, jamais > `K_u` |
| `n_tirages < 100`, `k` invalide, `π ∉ [0,1]`, `prix_carbone < 0` | erreurs de classe `nemeton_vr_*` |
| `graine` absente | celle du fichier de paramètres, **rendue** |
| Volume sans valeur | simulation en volume rendue, `valeur_non_disponible` + raison |
| Option de gestion unique | tableau de regret : regret 0, avertissement `une_seule_option` |

## 11. Tests d'acceptation chiffrés

Notations : **L4-A** = forêt de 2 UGF de 10 ha ; `Vc = 3 000 €/ha` ⇒ `K_u = 30 000`, `K = 60 000 €` ; rendement brut 3 % ⇒ `δ = 90 €/ha/an`, `G = 1 800 €/an`. Tout test de simulation est **indépendant de la graine** (tolérance en écarts-types) sauf L4-T7.

| Test | Cas | Attendu |
|---|---|---|
| **L4-T1** | **k** : `δ = 90`, `Vc = 3 000`, `Π = 12 €/an`, `r = 0,02`, `seuil_decision = 0,005` (vocation mixte, `si_ecart_negatif = recolter`) | `k = 1` : `δ_k = 90`, écart `(90−12)/3 000 − 0,02 = 0,006` ⇒ `capitaliser`, `T_net = 3 000/78 = 38,4615` ; `k = 0,8` : `δ_k = 72`, écart `0` ⇒ `equilibre`, `T_net = 3 000/60 = 50` ; `k = 0,6` : écart `−0,006` ⇒ `recolter` ; **`k_capitaliser = (60+12+15)/90 = 0,96667`**, **`k_recolter = (60+12−15)/90 = 0,63333`** |
| **L4-T2** | **domaine de k** | `k = −0,1`, `NA`, `Inf` : erreur `nemeton_vr_k_invalide` ; `k = 1,2` : accepté, raison `k_superieur_a_1` ; `k = 0` : `T_net = NA`, `rotation_infinie` ; δ mesuré : `δ` inchangé, raison `k_ignore_mode_mesure` ; `k = 1` redonne **exactement** le lot 3 (non-régression) |
| **L4-T3** | **Test de crise**, `Vc = 3 000`, `δ = 90`, `d = 0,5`, `π = 0,30` | `perte_stock = 1 500` ; `Vc_choc = 3 000×0,5×0,7 = 1 050` ; `perte_totale_valeur = 3 000×(0,5+0,3−0,15) = 1 950` (et **≠ 2 400**, l'addition naïve) ; `δ_choc = 31,5` ; `années_de_gain_perdues = 1 950/90 = 21,6667` ; **`T_reconstitution = 1 950/31,5 = 61,9048`** |
| **L4-T4** | **Crise, cas dégénérés** (mêmes entrées) | `π = 0` : `perte = 1 500`, `T_rec = 1 500/45 = 33,3333` ; `d = 0` : `perte = 900`, `T_rec = 900/63 = 14,2857` ; `π = 1` ou `d = 1` : `Vc_choc = 0`, `T_rec = NA`, `capital_nul` ; `π = 1,2` : erreur ; `δ = NA` : `NA`, `delta_absent` |
| **L4-T5** | **Choix de l'aléa** : pertes si sinistre 1 500 (tempête), 1 200 (sécheresse), 800 (incendie), 150 (abroutissement) | aléa par défaut = `tempete` ; égalité 1 500 / 1 500 ⇒ le premier dans l'ordre de P4 ; `alea = "incendie"` imposé ⇒ `d` de l'incendie |
| **L4-T6** | **Sans aléa** (`λ = 0`), L4-A | **`T = 60 000/1 800 = 33,3333`** pour toutes les histoires ; écart-type 0 ; `part_censuree = 0` ; tous les quantiles = `33,3333` ; `T_prudence = 33,3333` |
| **L4-T7** | **Reproductibilité** | même `graine`, deux appels : `identical()` sur `T`, quantiles, histogramme ; graines différentes : `T` différents ; **la graine est dans le résultat** ; l'état `.Random.seed` de l'appelant est **le même avant et après** l'appel |
| **L4-T8** | **Loi connue** : un aléa systémique, `λ = 0,02`, perte `L = 5 G = 9 000` (soit `d = 0,25`), `K = 20 G` (capital réglé à `36 000`), `n = 10 000` | **`T_i = 20 + 5 N_i`** pour **toute** histoire (`N_i` : sinistres avant `T_i`) ; `P(T = 20) = 0,98^20 = 0,667608` à `4 se` près (`se = 0,00471`, soit ±0,0188) ; `part_sans_sinistre_systemique` = la même proportion ; médiane des `T` sachant `N = 1` : **25** ; sachant `N = 2` : **30** |
| **L4-T9** | **Systémique contre localisé, même moyenne, autre dispersion** : `λ = 0,1` ; (a) un aléa systémique de perte 600 € ; (b) deux UGF, chacune un aléa localisé de perte 300 € ; `n = 100 000`, horizon 1 an | moyennes de la perte annuelle **60** dans les deux cas (à `4 se` ≈ ±2,3) ; **variance (a) `0,09 × 600² = 32 400`, (b) `2 × 0,09 × 300² = 16 200`** : rapport (b)/(a) = `0,5` ± 0,03 |
| **L4-T10** | **Convergence vers P4** : L4-A, tempête systémique `λ = 0,02`, `d = 0,5` ; incendie localisé `λ = 0,01`, `d = 0,8` ; `n = 100 000` | perte annuelle moyenne **exacte** `2 × 30 000 × (1 − 0,99 × 0,992) = 1 075,2` (P4 additif : `1 080`) ; gain net annuel moyen **`724,8`** ; `ecart_p4 = −4,8` (second ordre, rendu) ; tolérance `4 se` avec `sd ≈ 5 390` ⇒ ±68 |
| **L4-T11** | **Erreur de Monte-Carlo** | `n = 10 000`, quantile `0,9` : rangs **`8 941`** et **`9 059`** ; proportion `p̂ = 0,5` : `se = 0,005` ; `p̂ = 0` : `se = 0` et l'intervalle n'est pas écrit comme exact (`proportion_extreme`) |
| **L4-T12** | **Probabilité de perte au-delà du seuil** : un aléa systémique `λ = 0,02`, horizon 20 ans, seuil 10 % de `K` | perte par sinistre `0,15 K` : `1 − 0,98^20 = 0,332392` ; perte `0,05 K` : `P(N ≥ 3)` = `pbinom(2, 20, 0,02, lower.tail = FALSE) ≈ 0,0071` ; **perte `0,05 K` et exactement 2 sinistres = 10 % : non compté** (strict, tolérance 1e-9) ; tolérance `4 se` |
| **L4-T13** | **Degenerescence `d = 1`, `λ = 1`** | `part_censuree = 1`, quantiles « `> H` », pas d'erreur ; `d = 1`, `λ = 0,02` : histoires reconstituées ou censurées, jamais de `T` négatif ; perte d'une UGF jamais > `K_u` |
| **L4-T14** | **Histogramme** (brief § 8) | tranches de 5 ans, dernière « 70 et plus » ; `T = 33,33` ⇒ tranche `[30 ; 35)` ; `T = 70` ⇒ dernière ; `T = ∞` ⇒ dernière ; somme des effectifs = `n_tirages` ; aucune tranche tronquée |
| **L4-T15** | **Volume et valeur** | volume seul : `valeur_non_disponible` avec **la raison** (`table_sains_absente` ou `mercuriale_absente`) ; volume et valeur : deux simulations, **même graine**, tirages **identiques** (mêmes sinistres, pertes en volume et en valeur proportionnelles à `part_perdue_volume` / `d`) |
| **L4-T16** | **P4 `NA`** | résultat `NA`, statut `p4_absent`, **aucune erreur** ; une UGF `NA` parmi deux : écartée, rendue |
| **L4-T17** | **Fourchette** | `borne = "haut"` : `λ` ×2 écrêté à 1 ; `bas` : ×0,5 ; `fourchette = TRUE` : trois jeux, `T_prudence` bas ≤ central ≤ haut |
| **L4-T18** | **Tableau de regret** : `Vc = 3 000`, `δ = 90`, `Π = 12`, `r = 0,02`, `h = 20`, `k_dégradé = 0,8`, crise L4-T3 (`Π_choc = 12×0,35 = 4,2`) | `W_cap` : central **4 560**, dégradé **4 200**, crise **`1 050 + 20×(31,5 − 4,2) = 1 596`** ; `W_rec = 3 000 × 1,02^20 = 4 457,84` dans les trois ; regrets de `capitaliser` : **0 ; 257,84 ; 2 861,84** ; de `recolter_et_placer` : **102,16 ; 0 ; 0** ; regret maximal : 2 861,84 contre 102,16 ⇒ **minimax = `recolter_et_placer`** |
| **L4-T19** | **Regret : propriétés** | tout regret ≥ 0 ; au moins un regret nul par scénario ; **option unique** : regrets 0 + `une_seule_option` ; `mixte(0)` = `capitaliser`, `mixte(1)` = `recolter_et_placer` ; `crise_avant_vente = TRUE` : `W_rec(crise) = 4 457,84 × 0,7 = 3 120,49` |
| **L4-T20** | **Carbone** : `C_t0 = 80`, `C_t1 = 83` tC/ha, `S = 10`, `D = 3`, `prix = 50 €/tCO2` | `ΔC = 30 tC` ; `ΔC_tCO2 = 30 × 44/12 = 110` ; **`valeur_carbone = 5 500 €`** ; par an **`1 833,33`** ; `stock_valeur = 83×10×(44/12)×50 = 152 166,67` ; sinistre `d = 0,5` : `ΔC = −40 tC/ha`, `−146,67 tCO2/ha` ; **prix absent** : `NA`, `prix_carbone_absent` (pas de zéro) ; `reservoirs_exclus` toujours présent |
| **L4-T21** | **Prix modifiable** | prix 100 au lieu de 50 : valeur **11 000** (linéaire) ; prix `< 0` : erreur ; le prix et sa source sont **dans le résultat** |
| **L4-T22** | **Biodiversité à côté** | B1, B2, N1 à `t0` / `t1` : différence et sens rendus ; **aucune colonne `total`**, aucun euro ; **le bilan bois du lot 1 est identique au bit près** avec et sans `bilan_elargi()` ; indicateur absent à `t1` : `NA`, `indicateur_absent` |
| **L4-T23** | **Aucun chiffre codé en dur** | `π`, `k`, `n_tirages`, seuils, `prix_carbone` viennent de `vr_scenarios_parametres.yml` ; changer une valeur du fichier change le résultat ; `0,47` lu de la constante partagée, C1 inchangé (non-régression de C1) |

## 12. Décisions et choix

| N° | Choix |
|---|---|
| **N1** | `k` multiplie la croissance seule ; `k` de bascule en formule fermée plutôt qu'une table de scénarios sans source |
| **N2** | Test de crise composé `d + π − dπ`, δ et capital mis à l'échelle `(1−d)(1−π)` ; `T_reconstitution` |
| **N3** | Simulation : forêt entière, aléas indépendants (décision 5 de Pascal), graine rendue, erreur de Monte-Carlo dite, temps interpolé, censure rendue, volume et valeur |
| **N4** | Regret : options `capitaliser` / `recolter_et_placer` / `mixte`, minimax |
| **N5** | Bilan élargi : carbone aérien en euros à prix saisi, biodiversité par indicateurs, **rien d'additionné** |
| **[C-1]** | Illustration à `k`, `0,9 k`, `0,8 k` (réglable, non prédictive) |
| **[C-2]** | `π = 0,30` provisoire jusqu'à la mission `acquereur` |
| **[C-3]** | Pertes d'une UGF combinées multiplicativement (jamais > capital) ; écart à P4 additif rendu |
| **[C-4]** | Fourchette portée par λ (d inchangé), écrêtée à 1 |
| **[C-5]** | 10 000 tirages |
| **[C-6]** | Horizon de rotation 100 ans, censure rendue |
| **[C-7]** | `proba_perte_seuil` = pertes cumulées sur 20 ans > 10 % du capital (strict) |
| **[C-8]** | Scénario `climat_degrade` à `k = 0,8` provisoire |
| **[C-9]** | `W_rec` sans choc de prix (vente avant la crise) par défaut |
| **[C-10]** | Prix du carbone : `null` tant qu'aucune source ; saisie obligatoire pour une valeur |

## 13. Questions ouvertes (recommandation)

* **Q-L4-1.** Ampleur `π` de la baisse des prix après crise. *(Mission `acquereur` : 1999, 2009, scolytes ; en attendant `0,30` provisoire.)*
* **Q-L4-2.** « Seuil de 10 % » du brief : seuil de prudence (quantile du temps) ou perte au-delà de 10 % du capital ? *(Les deux, deux champs distincts, § 6.3 ; Pascal confirme à la porte.)*
* **Q-L4-3.** Prix du carbone par défaut. *(`null` + saisie ; la mission `acquereur` propose une référence Label bas carbone.)*
* **Q-L4-4.** Carbone : seulement l'aérien de C1 ? *(Oui au lot 4, réservoirs exclus dits ; sol et litière si une source apparaît.)*
* **Q-L4-5.** `W_rec` : crise avant la vente ? *(Non par défaut ; `TRUE` est le choix prudent pour l'orchestrateur après critique.)*
* **Q-L4-6.** `k` aussi sur λ et d (le climat change les aléas) ? *(Non : hors source ; limite affichée.)*
* **Q-L4-7.** Aléas corrélés. *(Hors lot, décision 5 ; piste : série annuelle DSF croisée avec sécheresses et tempêtes.)*
* **Q-L4-8.** Prix de crise qui varie **dans** la simulation (limite 4 du brief § 7.4). *(Hors lot 4 : le test de crise le couvre en un coup, la simulation reste à prix constants.)*

## Annexe A — Découpage en missions par dépôt

Ordre : `nemeton` (`acquereur`, `testeur`, `dev`), puis `nemetonshiny` **en dernier**. Préalable : lot 3 livré (`risque_valeur()`, `temps_rotation_capital()`).

**`nemeton`** (ordre écrit = ordre d'exécution)
1. **`acquereur` — baisse des prix** : mercuriales publiques (France Bois Forêt, Agreste, ONF, DSF) avant/après 1999, 2009 et 2018-2020, par essence ; au moins deux sources comparées ; sinon `π` reste provisoire.
2. **`acquereur` — prix du carbone** : référence sourcée (Label bas carbone, marché européen) ; **relire** la fraction 0,47 (GIEC 2006) ; vérifier l'unité de C1.
3. **`testeur`** : écrire L4-T1 à L4-T23 **sans lire l'implémentation**, recalculer à la main L4-T1, T3, T8, T10, T11, T18, T20.
4. **`dev`** : `vr_scenarios_parametres.yml`, `coefficient_climatique()`, `test_de_crise()` ; L4-T1 à T5.
5. **`dev`** : `simulation_rotation()` ; L4-T6 à T17.
6. **`dev`** : `tableau_regret()` ; L4-T18, T19.
7. **`dev`** : `bilan_elargi()` (constante carbone partagée, C1 inchangé) ; L4-T20 à T23.
8. **`dev`** : documentation à la main (`NAMESPACE`, `man/*.Rd`), NEWS, PLAN, version, **brief `nemetonshiny`**.

**`nemetonshiny`** (en dernier, par un brief du cœur) — 9. Onglet : `k`, test de crise, **graphique de la traîne** (histogramme par tranches de cinq ans, repères sans sinistre / médiane / seuil de prudence, dernière tranche « 70 ans et plus », explication en trois phrases, tableau « nombre de sinistres, part des histoires, rotation médiane ») ; tableau de regret ; bilan élargi (prix du carbone saisi, biodiversité à côté) ; textes par `i18n$t()` ; vocabulaire aléa / vulnérabilité / enjeu / risque (brief § 8).

**`sommieR`** : aucune mission au lot 4.

## Annexe B — Références

* Brief économique § 5, Reed (1984), *J. Environ. Econ. Manage.* 11 (principe `r + λ`, **non relue**).
* David & Nagaraja (2003), *Order Statistics* (intervalle d'un quantile, **non relue**).
* IPCC (2006), *Guidelines for National Greenhouse Gas Inventories*, vol. 4, ch. 4 (fraction de carbone 0,47, **de mémoire, à relire**).
* Patacca et al. (2023), *Glob Change Biol* 29:1359 ; Seidl et al. (2016), *J Appl Ecol* 53:530 : sens de l'enchaînement des aléas, pas la valeur (brief § 9 bis, décision 5).
* Savage (1951), *J. Am. Stat. Assoc.* 46 (règle du regret minimax, **non relue**).
* Specs 054, 072 (P4), 076 lots 1 à 3.
