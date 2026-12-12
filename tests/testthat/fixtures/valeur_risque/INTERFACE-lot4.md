# Interface proposée — tests d'acceptation du lot 4 « Scénarios » (mission 243)

Les tests `test-valeur-risque-lot4-*.R` (cinq fichiers de la 243 plus `-parametres.R`) suivent `spec-lot4.md` (révision 4) §§ 4 à 11, écrits **sans lire
l'implémentation**. Quand la spec est muette, le testeur **propose** ce qui suit ; l'implémentation (missions 4 à 7
de l'annexe A) le ratifie ou le change, en changeant d'abord ce fichier et les tests, dans la même PR. Tests
**sautés** par `skip_si_absent()` tant que les fonctions du lot 4 (et `risque_valeur()` / `temps_rotation_capital()`
du lot 3, dont la simulation dépend) manquent ; aucun saut propre à un test. **Aucun `suppressWarnings()`**, ni dans un helper ni dans un test : les
avertissements du lot 3 (valeurs provisoires) restent visibles dans le rapport de testthat sans faire échouer un test.
**Tolérances** : toute tolérance pensée en unités (euros, probabilité, écarts-types de Monte-Carlo) est **absolue**
(`expect_proche(x, y, abs_tol)`, défini dans `outils-lot4.R`) ; `expect_equal(tolerance = )` est relatif dès que
`|y| > tolerance` et n'est gardé que pour des tolérances de rondeur flottante (1e-9).

## Lu tel que la spec le dit
Signatures du § 9 ; codes d'erreur `nemeton_vr_k_invalide`, `nemeton_vr_n_tirages_trop_petit` ; raisons
`k_superieur_a_1`, `rotation_infinie`, `capital_nul`, `delta_absent`, `p4_absent`, `gain_nul`,
`mesure_sans_sinistres_non_simule`, `valeur_non_disponible`, `une_seule_option`, `second_inventaire_absent`,
`annee_hors_trajectoire`, `methode_differente`, `indicateur_absent`, `lidar_sous_echantillonne`,
`proxy_teledetection` ; retours en listes nommées (`valeurs`, `statut`, `indicatif_raisons`, `hypotheses`,
`controle`, `graine`) ; fichier `inst/extdata/vr_scenarios_parametres.yml`.

## Propositions du testeur (la spec ne nomme pas)

### 1. `coefficient_climatique(x, k_climat, mode_delta)`
`x` : data.frame d'une ligne : `capital` (Vc), `gain_valeur` (δ), `pertes_retirees` (Π), `r`, `seuil_decision`,
`mode_delta`. `valeurs` : `k_climat`, `delta_k`, `ecart`, `decision` (`capitaliser` / `equilibre` / `recolter`),
`T_net`, `k_capitaliser`, `k_recolter`. Les noms de décision sont ceux du lot 3 (§ 4.4).

### 2. Entrée de `simulation_rotation()` : la sortie de `risque_valeur()`
Les tests fabriquent `risque` par le vrai `risque_valeur(ugf, mortalite =, parametres = list(p4 = list(aleas = …)))`
(`vr_risque_l4a()`), `aleas` surchargeant `p_max`, `part_perdue`, `portee` de `p4_parametres.yml` (R = 0, donc
`d = part_perdue`). Hypothèses à ratifier : (i) `risque_valeur()` conserve dans son retour l'UGF (`id_ugf`,
`capital`, `surface_ha`, `gain_valeur`, `mode_delta`) et `portee` par aléa, de quoi simuler ; (ii) `mortalite` avec
`m_cata = NA` = aléas **non calés** (seul `m_fond` est retiré en mode `reference`) ; (iii) `p_max = 0` pour tous
les aléas = aucun sinistre, calage sans objet ; (iv) `risque$d_volume` (vecteur nommé par aléa, `part_perdue_volume`)
est lu quand il existe, `risque$valeur` absent = volume seul (L4-T15).

### 3. `test_de_crise(ugf, …)`
`ugf` : une ligne par groupe d'essences (colonne `essence` = `epicea`, `hetre`, …, clés de `pi_par_groupe` du yml),
`capital` en €/ha. `parametres$d` et `parametres$part_perdue_volume` injectent `d` et la part de volume ;
`parametres$duree_pi_ans` (et tout autre clé du yml, § 7) surcharge le yml. Un `essence` absent de `pi_par_groupe`
(ex. `"inconnue"`) prend le π scalaire `pi_crise`. `pi` : scalaire ou vecteur nommé par essence. `valeurs` : `alea`,
`perte_physique`, `effet_des_cours`, `manque_a_gagner_cours`, `T_reconstitution`,
`annees_de_gain_perdues_physique`, `annees_de_gain_perdues_cours`, `delta_choc` (`pendant`, `apres`), `carbone`
(`dC_tC_ha`, `dC_tCO2_ha`) ; `controle$perte_instantanee` ; `indicatif_raisons`. Sans `part_perdue_volume`, la
raison `part_perdue_borne_haute` est rendue (le test cherche « part_perdue »).

### 4. `simulation_rotation()` : sorties lues par les tests
`valeurs` : `T` (vecteur de `n_tirages`, `Inf` si censuré), `moyenne$erreur` = `sd(T_finis) / sqrt(n_finis)` **sur les seuls `T` finis** (L4-T11), `N_systemique` (sinistres systémiques avant `T_i`),
`T_sans_sinistre`, `mediane`, `moyenne` (`valeur`, `erreur`), `quantiles` (data.frame `q`, `valeur`, `ic_bas`,
`ic_haut`, `libelle` = « > H » quand l'IC touche la censure ; format exact : le texte ASCII `"> 100"` (chevron, une espace, `H` en
années sans unité) pour `horizon_ans = 100`, `""` sinon), `T_prudence` (liste `valeur`, `ic_bas`, `ic_haut`),
`part_sans_sinistre_systemique` (`valeur`, `ic_bas`, `ic_haut`, Wilson), `par_nombre_sinistres` (`n_sinistres` 0, 1,
2, 3+, `part`, `mediane`), `part_censuree`, `histogramme` (`borne_inf`, `borne_sup` = `Inf` pour la dernière,
`libelle`, `n`), `fourchette` (`bas` / `central` / `haut`, chacun avec `T_prudence`), `volume` et `valeur`
(`perte_annuelle_moyenne`), `borne_favorable` (mode (d)). Mode (d) : `T` absent (`NULL`). Au niveau de la liste :
`ugf_ecartees`, `indicatif_raisons`. `controle` : `perte_annuelle_moyenne` et `perte_annuelle_ecart_type` (sur toutes
les paires histoire × année jusqu'à `H`, sans arrêt à `T_i`), `perte_annuelle_max`, `gain_net_moyen` (`G_net` moins
la perte annuelle moyenne), `ecart_p4`, `mode`, `graine` (entier), `rng` (`RNGkind`), `P_annuelle` (liste `bas`,
`central`, `haut` de vecteurs nommés par aléa). Fonction interne `.vr_wilson(x, n)` rend `c(bas, haut)` (L4-T12).

Calage (L4-T10 (e), T17) : **`R_ref = 50`** faute de moyenne de SER dans le jeu (lot 3 § 4.3, [C-13]) : `k = m_cata /
(p_max × part_perdue × (1 − R_ref/100)) = m_cata / (0,02 × 0,5 × 0,5) = m_cata / 0,005`. Les R des UGF du jeu sont nuls.

### 5. `tableau_regret(ugf, options, scenarios, horizon_ans, parametres)`
`ugf` : une ligne par **classe** : `classe`, `capital` (Vc_c), `gain_valeur` (δ_c), `pertes_retirees` (Π_c).
`options` : `capitaliser`, `recolter_<classe>`, `recolter_tout`, `mixte_<f>` (ex. `mixte_0.5`). `scenarios` :
liste nommée de `list(k_climat =, crise = TRUE/FALSE)` ; **`scenarios = NULL` : les quatre de la spec § 7**, colonnes
nommées `central` (`k_climat`), `tendance_observee` (`k_climat_tendance`), `climat_degrade` (`k_climat_degrade`) et
`crise`. `parametres` : `r`, `d`, `pi`, injectés ; `duree_pi_ans`, `annee_crise`, `crise_avant_vente` et les autres clés
du yml (§ 7) surchargent le yml. `valeurs` : `W` et `regret` (matrices options × scénarios), `regret_maximal` (nommé),
`option_regret_minimal`. Aucun champ `recommandation`.

### 6. `bilan_elargi(bilan, volumes, biodiversite, prix_carbone)`
`volumes` : `t0` / `t1` (data.frame `essence`, `volume_m3_ha` ; `t1 = NULL` = un seul inventaire), `surface_ha`,
`duree_ans`, `annee` (année du bilan), `infradensite` (vecteur nommé, injecte `infradensite_espar()`), `bef`,
`sinistres` facultatif. `prix_carbone` : `NULL` (défaut du yml) | nombre (€/tCO₂) | `list(edition = "fs_2025" |
"fs_2019", annee =)`. Retour : `carbone` (`C_t0_tC_ha`, `dC_tC_ha`, `dC_tC`, `dC_tCO2`, `valeur_carbone_eur`,
`valeur_par_an_eur`, `fraction`, `controle_fraction` (`dC_tCO2`, `ecart`), `controle_ign` (`rapport`),
`reservoirs_exclus`, `prix` (`valeur_edition` avant déflateur, `edition`, `euros_annee`, `source`, `conversion`),
`references` (`lbc` : `valeur`, `plage_forestiere` ; `eu_ets` : `valeur`, `date`), `comparaison_editions` (liste nommée
par année en texte, `"2030"` : sous-champs `fs_2019_euros_2018` (250), `fs_2019_euros_2023` (279, conversion de France
Stratégie) et `fs_2025` (300 : la valeur de la formule à 2030 est 299,6667 ; **le test de la comparaison ne vérifie que
`fs_2019_euros_2023 = 279` et `fs_2025 = 300` à 0,15 % près, point publié**), `raisons`), `biodiversite` (`sensibles`, `contexte`,
data.frames `indicateur`, `t0`, `t1`, `difference`, `sens`, `raison` ; `message`), `bilan_bois` (le bilan du lot 1
rendu tel quel). `biodiversite` en entrée : `indicateur`, `t0`, `t1`, `methode_t0`, `methode_t1`. Prix négatif :
`nemeton_vr_prix_invalide`.

### 7. Paramètres : `vr_scenarios_parametres.yml` (D79, L4-T23)
Schéma unique, noms du § 9 de la spec (annexe C alignée) : `provisoire`, `k_climat`, `k_climat_tendance`,
`k_climat_degrade`, `pi_crise`, `pi_par_groupe` (`epicea`, `sapin`, `hetre`, `chene`, `resineux_autres`), `plage_pi_observee`,
`plage_pi_1999_prix_moyen`, `duree_pi_ans`, `annee_crise`, `n_tirages`, `graine`, `horizon_rotation_ans`, `seuil_prudence`,
`quantiles`, `tranche_ans`, `borne_queue`, `part_recoltee_mixte`, `crise_avant_vente`, `prix_carbone` (`vac` :
`edition_2025` : `point_depart` (`annee`, `valeur`), `taux_croissance` ; `edition_2019` : `points` ; `lbc`, `eu_ets`), `carbone`
(`fraction_giec`, `bef`, `controle_ign_tc_ha`). Une valeur est un scalaire ou `{valeur:, statut:}` (le test lit les deux).
**Surcharge** : l'argument `parametres` de `test_de_crise()`, `simulation_rotation()` et `tableau_regret()` accepte, par
leur nom du yml, `pi_crise`, `pi_par_groupe`, `duree_pi_ans`, `k_climat_tendance`, `k_climat_degrade`, `n_tirages`,
`seuil_prudence`, `annee_crise`, `crise_avant_vente`. `bilan_elargi()` n'a pas de `parametres` (spec § 9) : prix, BEF,
fraction GIEC et contrôle IGN y sont lus du yml et comparés à lui (un prix par défaut, un `volumes$bef` absent).

## Écarts à la spec signalés
Aucun chiffre de la spec n'est faux : L4-T1, T3, T4, T6, T8, T9, T10 (a à e), T11, T12, T17, T18, T19, T20, T21 ont
été recalculés par script (`Rscript`, 2026-12-12) et se retrouvent. Notes : T10 `sd = 5 347,206` et tolérance
`67,64` (la spec arrondit à 67,6) ; T10 (e) `sd = 4 486,722`, `±56,75` ; T18 : les regrets de `crise_avant_vente =
FALSE` donnent `recolter_GB` 4 458,68 en crise (maximum de la colonne). T21 : 2030 à 0,1111 % du point publié, dans
la tolérance de 0,15 %. L4-T5 : la spec donne les pertes (1 500 ; 1 200 ; 800 ; 150), pas les R : le jeu les déduit
(R1 = 66,67, R4 = 50). L4-T8 : « `P = 0,02`, perte `15 000` » se traduit par `part_perdue = 0,25` sur `K`.

Reprise 1 (2026-12-12) : tolérances de convergence en absolu (4 sd/racine(n) calculés sur la loi exacte, `vr_loi_perte_l4()`) ;
**l'effet de `m_fond` (60) est inférieur à la tolérance de la moyenne (67,6)** : seule l'identité exacte `gain_net_moyen +
perte_annuelle_moyenne = G_net` (1 740 en mode référence, 1 800 sinon) le vérifie, sans bruit ; la valeur de
`R_ref = 50`, les sous-champs de `comparaison_editions` et le format `"> 100"` sont ceux dits plus haut.
