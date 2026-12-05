# Spec 075 — Rapport d'équivalence du moteur FORDEAD natif

Rapport tenu étape par étape (spec 075, § 8). Les données de référence ne sont pas versionnées ;
les mesures le sont (`mesures/`). Référence décrite dans `reference.md`.

## Étape 1 — Lecture des bandes (mission 151, 2026-12-04, reprise 1)

**Résultat : égalité exacte.** La lecture native (`.fordead_natif_lire_bande()`,
`R/fordead_natif_lecture.R`) reproduit la pile de fordead 2.1.1 sur **110 dates × 6 bandes
(660 couples), 310 593 360 pixels : 0 pixel différent, 0 différence de NA, écart maximal 0**.

- **Pile de fordead** : écrite par `mesures/etape1_pile_fordead.py` (`~/.virtualenvs/nemeton-fordead/bin/python -I`,
  ≈ 1 min 52 s), qui construit les items comme `run_fordead.py`, puis un **`FordeadProcess(...)`** (même
  configuration) et écrit **`fp.ds`**, la pile que fordead utilise ; sortie Float64 par date et bande dans
  `/tmp/m151_pile` (hors dossier de référence).
- **Grille d'arrivée calculée en R** (plus lue dans la sortie Python) : `.fordead_natif_grille_zone()` applique
  `snapped_bounds` (`stackstac/geom_utils.py:71-80`) à l'union des emprises des 660 bandes sources, puis
  `rio.clip_box(bbox)` (fenêtre `[floor, ceil)`), puis `rio.clip(geometry)` (cellules dont le centre est dans la
  géométrie, fenêtre englobante) ; `bbox` et géométrie viennent de la zone (lon 6,08 ; lat 46,55 ; 686 px)
  reprojetée comme `FordeadProcess.geometry`. Elle retrouve seule **(732 680 ; 5 163 200), 686 × 686**, et la
  mesure vérifie l'égalité avec `pile.json` (Python) et avec l'emprise de `fd_686_all/CRSWIR`.
- **Lecture native** : plus proche voisin par indices (centre de cellule cible → `floor((x − x0)/res)`),
  par blocs de 256 lignes, une date ouverte à la fois, décalage BOA `-1000` si la baseline du STAC est `>= 4.00` (comparaison numérique, voir plus bas).
- **Mesure** : `mesures/etape1_lecture.R` (grille, vérifications et comparaison : ≈ 82 s sur ce poste ; 73 s pour
  la seule comparaison ; le relecteur a relevé ≈ 115 s), sortie brute `mesures/etape1_lecture.tsv`.
- **Rejouer** : `etape1_pile_fordead.py DATA /tmp/m151_pile 6.08 46.55 686 2017-01-01 2019-12-31`, puis
  `Rscript specs/075-fordead-moteur-natif/mesures/etape1_lecture.R` depuis la racine du dépôt.
- **Tests** : `tests/testthat/test-fordead-natif-lecture.R` (27 attentes, grille synthétique, calculs faits à la
  main : accrochage, boîte au milieu d'un pixel, COG 20 m décalé d'un demi-pixel — piège 4). `.claude/test-command`
  **ne sélectionne pas** ce fichier (filtre sur une liste de noms) : le lancer par
  `Rscript -e 'devtools::test(filter = "fordead-natif-lecture")'` ; la CI le joue.

| Mesure | Valeur |
|---|---|
| Dates comparées | 110 (2017-01-03 → 2019-12-19) |
| Couples date × bande | 660 |
| Pixels comparés | 310 593 360 |
| Valeurs différentes | 0 |
| NA différents | 0 |
| Écart maximal | 0 |

**Un écart trouvé en route, corrigé.** Première mesure : 2 823 576 NA différents, tous sur la scène
2018-08-11 (entièrement nodata, fichier sans balise nodata). fordead garde 0 car stackstac lit le
nodata dans le **fichier**, pas dans le `raster:bands.nodata = 0` du STAC ; la lecture native forçait
0 → NA. Corrigé : le nodata vient de la balise du fichier (terra) ; test dédié.

**Limites.** (1) Une seule zone et un seul CRS (UTM 31N, identique à la source) : un CRS différent fait
échouer la lecture (erreur explicite), la reprojection n'est pas mesurée ; la grille a été comparée sur cette zone
seulement (les tests synthétiques couvrent l'accrochage). (2) Une seule scène en baseline ≥ 04.00 (2019-03-16) :
le décalage est mesuré sur elle seule ; le reste est couvert par les tests synthétiques. (3) Pile lue sur la copie
locale 1 372 px, pas sur le flux `/vsicurl/`. (4) La règle du masque géométrique suit GDAL (centre de cellule) ;
le centre de cellule exactement sur le bord n'est couvert que pour des rectangles : 60 cas sur 300 (un cas sur 5, `etape2_masque_geometrie.py:16`) ont leurs bords sur des multiples de 5 m ; les polygones tournés n'ont pas de cas centre-sur-le-bord.

## Étape 2 — CRSWIR et masques par date (mission 152, 2026-12-04)

**Résultat : masques identiques sur 100 % des pixels et des dates ; CRSWIR à 2,53e-7 près (seuil 1e-5).**
Calcul natif (`R/fordead_natif_masques.R`) à partir de la lecture de l'étape 1, comparé aux couches de
`fd_686_all` : **110 dates × 686 × 686 px = 51 765 560 pixels par couche**.

| Couche | Pixels comparés | Pixels différents |
|---|---|---|
| `CLOUD_SHADOW_MASK` | 51 765 560 | 0 |
| `INVALID_INDEX_MASK` | 51 765 560 | 0 |
| `INVALID_PIXEL_MASK` | 51 765 560 | 0 |
| `STOP_MASK` | 51 765 560 | 0 |
| `CRSWIR` (identique après arrondi float32 ; non-finis comparés) | 51 765 560 | 0 (NA différents : 0 ; écart maximal avant arrondi 2,53e-7) |

- **Écart de CRSWIR** : la couche de fordead est écrite en float32 (Float32 dans le GeoTIFF) alors que le calcul
  est en float64 (les masques de fordead, eux, sont évalués sur le CRSWIR float32 relu, `workflow.py:258-428`, `:492-541` : voir l'étape 3) ; 2,53e-7 est l'arrondi float32 (≈ 6e-8 relatif
  sur des valeurs jusqu'à 9,39 : le CRSWIR n'est pas borné à 2, seul le masque l'exclut), très en deçà de 1e-5.
- **Formule** : `.fordead_natif_crswir()` garde l'ordre d'opérations de la formule Python
  (`B11/(B8A+((B12-B8A)/(2185.7-864))*(1610.4-864))`), double précision ; division par zéro → ±Inf / NaN sans erreur
  (numpy), NA propagé. Distincte de `rust_cr_swir` de RECONFORT (constantes 864 / 1610,4 / 2185,7 contre les siennes,
  dénominateur nul remplacé par 1 chez RECONFORT).
- **Masques** (`fordead/config.py:17-23`) : égalités strictes (`> 700`, `<= 0`, `< 0.25`, `> 2`) ; une comparaison
  avec NaN vaut FALSE comme en numpy (en R elle vaut NA : `.fordead_natif_cmp()`), `isnull(CRSWIR)` = NaN seulement
  (un Inf n'est pas nul mais `> 2`). Une bande entièrement nodata (scène 2018-08-11, sans balise nodata : elle reste à 0
  dans fordead, voir étape 1) donne `B02 <= 0` et `B12 <= 0` vrais, donc nuage/ombre, comme fordead.
- **Masque de la géométrie (report de la 151, `rio.clip`)** : `.fordead_natif_grille_zone()` rend maintenant le masque
  (`grille$masque`, cellules dont le centre est dans la géométrie) et `.fordead_natif_lire_bande()` met les autres
  cellules à NA. Sans effet sur le Jura (rectangle : toute la grille est gardée), réel sur un polygone de projet ;
  test synthétique sur un triangle (calcul à la main) **et comparaison à rioxarray** : 300 cas aléatoires
  (rectangles et polygones tournés, bords sur multiples de 5 m), `mesures/etape2_masque_geometrie.py` (fordead
  2.1.1 : `clip_box` puis `rio.clip`) et `.R` : **300 cas, 0 différent, 94 540 cellules dont 22 370 à NaN, 0 cellule
  différente** (fenêtre et masque). Le centre de cellule exactement sur le bord n'est couvert que pour les rectangles (60 cas, bords sur multiples de 5 m, `etape2_masque_geometrie.py:16`) ; pas pour les polygones tournés : limite restante, non levée.
- **Mesure** : `mesures/etape2_masques.R` (≈ 53 s), sortie brute `mesures/etape2_masques.tsv`. Rejouer : depuis la
  racine du dépôt, `Rscript specs/075-fordead-moteur-natif/mesures/etape2_masques.R`.
- **Tests** : `tests/testthat/test-fordead-natif-masques.R` (synthétiques : formule à la main, division par zéro,
  chaque égalité stricte, NA, union, `STOP_MASK`, masque de géométrie sur un triangle). Non sélectionné par
  `.claude/test-command` : `devtools::test(filter = "fordead-natif")`.
- **Hors étape** : la nébulosité (`< 20` strict de la référence contre `max_cloud = 20` de nemeton) relève de la
  sélection des scènes (étape 6).

## Décalage BOA en production — décision de Pascal du 2026-12-04 (seconde, remplace la « a »)

Deux règles coexistaient : celle de fordead (baseline du STAC `>= 04.00`) et celle du cache de nemeton
(horodatage de traitement du nom de scène `>= 20220125`, `R/sentinel2.R:557-566`). Elles concordent sur les 110 scènes
du Jura (0 désaccord) mais divergent pour une scène retraitée après le 2022-01-25 en baseline < 04.00.

- **Première décision (« a », après-midi du 2026-12-04)** : le natif suivait la règle de fordead (baseline du STAC,
  `>= 4.00`). Implémentée aux étapes 1-4 par `.fordead_natif_decalage_boa()` (lecture de référence sur le Jura).
- **Décision définitive (seconde, soir du 2026-12-04) : « même règle nemeton pour tous les moteurs »**. Raison du changement :
  en production, nemeton déclare lui-même le décalage à fordead (`raster:bands.offset` posé par `.s2_boa_offset()`,
  `R/fordead_stac.R:318`) et le cache ne garde pas la baseline ; la règle de fordead n'est donc jamais appliquée à ses
  propres entrées. La chaîne du natif (`.fordead_natif_scenes()`, mission 155) utilise `.s2_boa_offset(sid)` / `boa_offset`
  de la scène (NA -> 0), comme la voie python. La scène retraitée après le 2022-01-25 en baseline < 04.00 reste un
  comportement **commun aux deux moteurs**. `.fordead_natif_decalage_boa()` ne sert plus qu'à la mesure sur la référence
  du Jura (où la baseline est connue), et aux étapes 1-4 ci-dessous.

Texte de la première décision, conservé pour la trace :

- La comparaison est **numérique** (`as.numeric(baseline) >= 4`), plus la chaîne `>= "04.00"` : pour les baselines
  « NN.NN » le résultat est celui de la comparaison de chaînes de Python (`"4.00"` et `"04.00"` sont tous deux
  corrigés, ce que la chaîne ne ferait pas pour `"4.00"`).
- **Baseline non numérique ou absente** (« N0400 », NA, vide) : décalage **0** (non corrigée). Python, lui, compare des
  chaînes : « N0400 » (> « 04.00 » lexicographiquement) serait corrigée par fordead. Écart assumé et documenté ; il ne
  se produit pas avec les baselines que le catalogue STAC publie (« NN.NN »), mais le natif qui lirait le cache de
  nemeton (où la baseline n'est pas gardée) devra la fournir (étape 6).

## Étape 3 — noyau par pixel (mission 153)

Mesure : `mesures/etape3_noyau.R` (≈ 55 s ; lecture et masques natifs des étapes 1-2, CRSWIR en float64, apprentissage
2017-01-01 → 2018-12-31, suivi 2019, 43 dates), sortie brute `mesures/etape3_noyau.tsv`. Rejouer : depuis la racine,
`Rscript specs/075-fordead-moteur-natif/mesures/etape3_noyau.R [REFERENCE] [SORTIE] [r|rust|auto] [RELECTURE_F32]`.
Pixels : 470 596 × 43 dates = 20 235 628 par couche. Résultat **avec `relecture_f32 = TRUE`** (seuils du § 7 tenus) :

| Couche | Pixels différents | Écart max |
|---|---|---|
| `ANOMALY_FLAG`, `ANOMALY_COUNT`, `ANOMALY_CONFIRMED` | 0 | — |
| `STOP_COUNT`, `STOP_CONFIRMED`, `CONSECUTIVE_DETECTIONS` | 0 | — |
| `PREDICTION` | 0 | 0 (identique bit à bit) |
| `DEVIATION` | 0 | 0 (identique bit à bit) |
| `ANOMALY_INDEX` | 0 | 0 (identique bit à bit) |
| coefficients (`fit/model.tif`, 5 bandes) | 0 (> 1e-5) | 8,21e-7 |
| drapeaux à ±1e-5 du seuil | 0 comptés | — |

NA différents : 0 partout. Repli R et Rust donnent **le même fichier de mesure** (`cmp` identique).

**Ce que la mesure a appris (à ne pas perdre) : fordead ajuste et prédit sur des valeurs float32.** Sans
`relecture_f32`, avec le CRSWIR float64 de la 152, le seuil tombe : 1 pixel de coefficients à 1,05e-5 (> 1e-5), 39 pixels
de `PREDICTION` et 44 de `DEVIATION` jusqu'à 2,5e-5, et **2 drapeaux** différents (donc 2 `ANOMALY_COUNT`), tous deux à
moins de 1e-5 du seuil (autorisés par le § 7, comptés). Cause : fordead écrit `CRSWIR` en float32 puis le relit pour
ajuster le modèle (`fordead/config.py:340`) et relit le modèle float32 pour prédire ; sur les pixels mal conditionnés
(coefficients jusqu'à ±25, annulations dans la somme harmonique) l'arrondi float32 de l'entrée change le résultat de
1e-5 à 2,5e-5. Arrondir le CRSWIR (et les coefficients pour la prédiction) en float32 **avant** l'ajustement supprime
tout écart. **Correction (relecture de la PR #760)** : la chaîne est float32 de bout en bout, **masques compris**. Dans fordead,
chaque couche écrite est relue aussitôt (`export_layer` → `append_assets(update=True)` → `update_ds`,
`workflow.py:258-428` ; liste `write` par défaut, `R/fordead_stac.R:155-190`) : CRSWIR relu en float32 **avant**
`compute_masks` (`:492-541`), PREDICTION relue en float32, DEVIATION = CRSWIR f32 − PREDICTION f32 relue en float32,
`ANOMALY_FLAG = DEVIATION > 0.16` sur cette DEVIATION. Le « masques calculés sur le float64 (acquis 152) » écrit
d'abord ici était faux : l'erreur venait de la relecture de la 152. Avec `relecture_f32 = TRUE` le noyau arrondit
CRSWIR, coefficients (pour prédire), PREDICTION et DEVIATION ; `etape3_noyau.R` calcule les masques sur le CRSWIR f32
(`INVALID_INDEX_MASK` sur la valeur arrondie). Résultat : PREDICTION, DEVIATION, ANOMALY_INDEX **identiques bit à bit**,
coefficients 8,21e-7 (float32 du modèle de référence), couches entières 0 différent. C'est le piège 3 étendu à toute la chaîne.
Choix : `.fordead_natif_noyau(relecture_f32 = FALSE)` par défaut (les tests d'acceptation passent du double et exigent
1e-8) ; **la chaîne de production (mission 155) doit appeler le noyau avec `relecture_f32 = TRUE` et des masques calculés sur le CRSWIR f32** pour équivaloir à fordead. Test de verrouillage : `test-fordead-natif-noyau-rust.R` (« relecture_f32 : chaîne float32 complète »), fichier d'acceptation inchangé.
**Mémoire** : pic de 4,5 Go (`/usr/bin/time -v`, 686² × 110 dates, matrices entières en mémoire) ; la 155 lira par blocs.

- **Ajustement** : équations normales 5 × 5 résolues par pixel (`np.linalg.solve` de `censored_lstsq`,
  `modeling.py:236-372`), pas un QR ; `Nmin = max(Nmin, 5)`, un NA de CRSWIR est écarté (`skip_nan`) ; B05 > 700 en
  apprentissage n'entre pas dans l'ajustement.
- **Drapeau** : `DEVIATION > seuil` strict, NaN → FALSE (numpy), évalué même sous masque, donc un pixel non modélisé
  (déviation NaN) décrémente son compteur (reste à 0) et un pixel masqué à drapeau levé garde un compteur inchangé.
- **Compteurs** : v2, bornés à [0, 3] ; `Nmax` = 3 fixe, `nmax_anomaly` / `nmax_stop` ne sont pas des paramètres
  (piège 9) ; statut d'anomalie non définitif, sol nu définitif (`definitive_stop = True`, `config.py:157-160`) ; le
  suivi du sol nu d'un pixel non modélisé fonctionne.
- **`CONSECUTIVE_DETECTIONS`** : uint8 comme fordead, mais **le bouclage à 0 de 255 + 1 « comme numpy » est inexact** : fordead écrit la couche en uint8 avec 255 pour valeur de remplissage (`workflow.py:1040-1050`) et la relit, d'où un NaN (pas un 0) ; le noyau natif boucle toujours à 0 (testé sur 260 détections). Sans effet mesuré sur le Jura (0 différent sur les 43 dates suivies) ; traité à l'étape 5 (255 écrit comme fordead, relu NA ; voir la section de l'étape 5).
- **Rust** : `src/rust/src/fordead.rs` (`rust_fordead_suivi`) porte le suivi récursif ; l'ajustement harmonique reste
  en R. Forcer un moteur : argument `moteur = "r" | "rust" | "auto"`, ou `options(nemeton.rust = FALSE)` pour le repli R.
  Test `tests/testthat/test-fordead-natif-noyau-rust.R` (identité stricte sur 400 pixels × 70 dates aléatoires avec
  NA, masques et sol nu ; float32 ; uint8). **Gain mesuré : faible** (noyau complet 22,9 s Rust contre 25,7 s R sur le
  Jura) : le temps est dans l'ajustement (résolution pixel par pixel) et les produits matriciels, restés en R. Reste
  éventuellement à porter en Rust (suite) : `.fordead_ajuster_r()` (équations normales par pixel).
- **Tests** : `tests/testthat/test-fordead-natif-noyau-acceptation.R` (testeur, 21 cas, copié tel quel) et
  `test-fordead-natif-noyau-rust.R`. Non sélectionnés par `.claude/test-command` :
  `devtools::test(filter = "fordead-natif")`.

## Étape 4 : sorties natives, classes 0-4 et première date de dépérissement (mission 154)

- **Sorties** : `R/fordead_natif_sorties.R`, `.fordead_natif_ecrire_sorties()` n'écrit que ce que lit `R/fordead_outputs.R` :
  `ANOMALY_CONFIRMED`, `CONSECUTIVE_DETECTIONS`, `STOP_CONFIRMED` (uint8, remplissage 255), `ANOMALY_INDEX` (float32) aux
  dates suivies ; `CRSWIR` (float32) et `INVALID_PIXEL_MASK` (uint8) à toutes les dates ; `fit/model.tif` (5 bandes float32)
  et `fit/modelled_pixels.tif` (uint8, 1 = non modélisé). Noms `<COUCHE>/fordead_<AAAAMMJJ>_<COUCHE>.tif`, DEFLATE, même
  grille que la lecture. Ni `fordead.json` ni `collection.json` : nemeton ne les lit pas. Les couches intermédiaires
  (`PREDICTION`, `DEVIATION`, `ANOMALY_FLAG`, compteurs, masques sauf `INVALID_PIXEL_MASK`) ne sont pas écrites.
- **`backward_start`** : portage R `.fordead_natif_backward_start()` de `fordead.utils.backward_start` (`utils.py:185-223`,
  voie `lowmem = False`) : `a = |arr − arr.shift(1)|.cumsum()` (cumul qui traite NaN comme 0, donc `a[0] = 0`), masque sur
  `arr[-1] > 0`, `idxmax` à la première occurrence du maximum. Conséquences vérifiées sur fordead 2.1.1 : anomalie dès la
  première date → première date ; dernière valeur nulle ou NaN → NaN ; NaN au milieu ignorés. Vérifié sur 15 cas courts
  contre Python (valeurs recopiées dans `tests/testthat/test-fordead-natif-sorties.R`).
- **Tests** : `tests/testthat/test-fordead-natif-sorties.R` (synthétiques, sans Python ni référence).
- **Mesure** : `mesures/etape4_classes.R` (≈ 3 min ; `RETICULATE_PYTHON=~/.virtualenvs/nemeton-fordead/bin/python` pour le
  contrôle Python), sortie brute `mesures/etape4_classes.tsv`. Lecture, masques (CRSWIR float32) et noyau natifs
  (`relecture_f32 = TRUE`) → sorties natives écrites hors de la référence → comparées à `fd_686_all/` de fordead (Jura 31TGM,
  686² = 470 596 px, 110 dates dont 43 suivies). **Résultat : 0 différent partout.**

  | Contrôle | Pixels comparés | Différents |
  |---|---|---|
  | noms de fichiers (6 couches par date, 43 ou 110 dates) | — | 0 |
  | `ANOMALY_CONFIRMED`, `CONSECUTIVE_DETECTIONS`, `STOP_CONFIRMED`, `ANOMALY_INDEX` (43 dates) | 20 235 628 chacune | 0 (NA différents 0, même type) |
  | `CRSWIR`, `INVALID_PIXEL_MASK` (110 dates) | 51 765 560 chacune | 0 (NA différents 0, même type) |
  | `fit/model.tif` (écart max, float32 de fordead) | 470 596 | 0 (1,46e-11) |
  | `fit/modelled_pixels.tif` | 470 596 | 0 |
  | **classes 0-4** (`.fordead_2x_status_to_classes()` inchangée, natif contre fordead) | 470 596 | **0** (0 : 462 119, 1 : 5, 2 : 5, 3 : 9, 4 : 8 458) |
  | **date de premier dépérissement** (R natif sur sorties natives contre `backward_start` Python sur fordead) | 470 596 | **0** (8 490 pixels datés) |
  | idem, R natif sur les couches de fordead | 470 596 | 0 |

  Critère du § 7 (égalité exacte des classes et des dates) **tenu** sur le Jura. Limites : une seule tuile et une seule année de
  suivi ; `CONSECUTIVE_DETECTIONS` au-delà de 255 et lecture par blocs : traités à l'étape 5 (mission 155).

## Étape 5 : chaîne complète, lecture par blocs, `run_fordead_dieback(moteur = "natif")` (mission 155)

- **Code** : `R/fordead_natif_pipeline.R` (`.fordead_natif_scenes()`, `.fordead_natif_executer()`) ; `moteur = c("python", "natif")`
  dans `run_fordead_dieback()`, défaut `"python"` **inchangé** (la bascule est décidée après l'essai réel, mission 156).
  Avec `"natif"` : aucun appel Python ni reticulate (test qui fait échouer tout appel), mêmes scènes (`scenes_df` de nemeton,
  doublons ESA retirés, scènes d'une même date mosaïquées), même décalage BOA que la voie Python (`.s2_boa_offset()`, spec 055),
  mêmes fenêtres (les dates entre fin d'apprentissage et début de suivi sont écartées), même post-traitement R ;
  `run_meta.json` porte `moteur = "natif"` et `mention_moteur = "portage de FORDEAD 2.1.1"` ; `python_env` vaut `NA`.
- **Blocs de lignes** : le noyau est indépendant d'un pixel à l'autre. Un bloc de `lignes_par_bloc` lignes (interne, déduit d'un budget en pixels × dates, option `nemeton.fordead_natif_lignes_par_bloc`) est lu, masqué (CRSWIR float32), ajusté, prédit, puis écrit dans
  des rasters ouverts en écriture par blocs (`terra::writeStart`) : le pic est fixé par `bloc x largeur x dates`, pas par la
  hauteur de la zone. `ANOMALY_CONFIRMED`, `CRSWIR` et `INVALID_PIXEL_MASK` passent par un fichier multi-bandes temporaire
  éclaté ensuite en un fichier par date, **une couche à la fois** (pic de cette étape : une couche). Test : sorties identiques
  octet pour octet (valeurs) à 1, 4 et 1000 lignes par bloc.
- **Sorties réduites** (spec § 5.1 point 5) : `CONSECUTIVE_DETECTIONS`, `STOP_CONFIRMED` et `ANOMALY_INDEX` à la dernière date
  seulement (les seules lues par nemeton) ; les 126 fichiers en trop de la 154 ne sont plus écrits. `ANOMALY_CONFIRMED`,
  `CRSWIR`, `INVALID_PIXEL_MASK` à toutes les dates, plus le modèle.
- **`CONSECUTIVE_DETECTIONS` à 255** : la couche est écrite en uint8 avec 255 pour remplissage, comme fordead ; une valeur 255 est
  donc **relue NA** (test), comme fordead la relit NaN. Le bouclage du compteur (255 + 1 → 0 à la date suivante) reste celui du
  noyau ; si fordead repart du NaN relu pour la date suivante, la valeur de cette date peut différer. Écart **connu, sans portée
  sur le Jura** (aucun pixel n'atteint 255 détections consécutives) et sans effet sur les classes 0-4 qui ne lisent que la
  dernière date.
- **Mesure** (`mesures/etape5_pipeline.R`) : **non lancée par l'agent** (charge machine élevée, `commun.sh controle_charge`
  introuvable). Commande exacte dans l'en-tête du script (deux tailles de bloc, `/usr/bin/time -v` pour le pic mémoire). À
  comparer à fordead : 234 s / 1,5 Go (`write = ALL`), 252 s / 2,8 Go (couches utiles). Règle d'arrêt : classes différentes
  avec les blocs, ou pic qui croît avec la taille de zone malgré les blocs.
- **Signalé, hors mission** : sélection des scènes, nébulosité `< 20` (STAC) contre `max_cloud = 20` de nemeton.

### Reprise 1 après relecture de la PR #763 (mission 155)

- **Mémoire** : `.compute_first_dieback_date_natif()` chargeait toute la pile `ANOMALY_CONFIRMED` (≈ 3 × pixels × dates
  suivies × 8 octets). Elle lit maintenant par blocs de lignes (`terra::readValues(row, nrows)`), résultat identique
  (test blocs 1 / 3 / 1000 lignes). Le bloc par défaut passe à 64 lignes.
- **Mesures de l'orchestrateur sur le Jura** (686 px de large, 110 dates ; classes 0-4 et dates de premier dépérissement,
  **0 différent** sur 470 596 pixels dans tous les cas ; TSV `mesures/etape5_pipeline_bloc64.tsv` et `_bloc256.tsv`, ceux du
  sha 94284a305) :

  | Bloc | Durée | Pic mémoire | Commentaire |
  |---|---|---|---|
  | 64 lignes, a1e73ce07 (avant correctif) | 252 s | 2,19 Go | pile `ANOMALY_CONFIRMED` entière en mémoire |
  | 256 lignes, a1e73ce07 (avant correctif) | 127,9 s | 3,54 Go | idem |
  | 64 lignes, 94284a305 (date par blocs) | 137,6 s | 1,53 Go (1 532 784 ko) | fordead : 234 s / 1,5 Go (`write = ALL`), 252 s / 2,8 Go (couches utiles) |
  | 256 lignes, 94284a305 | 120,1 s | 3,34 Go (3 341 484 ko) | le pic croît avec le bloc |

  Lecture : pic ≈ 0,9 Go (socle) + ≈ 9,4 Mo par ligne de bloc pour 686 px et 110 dates, soit ≈ 125 octets par pixel × date
  (une quinzaine de copies de la pile du bloc vivantes en même temps). Le pic est donc proportionnel à
  `lignes × largeur × dates` : à 64 lignes fixes, une tuile entière (10 980 px) monterait vers 10 Go.
- **Bloc dimensionné en pixels × dates** (reprise 2) : `.fordead_natif_lignes_budget()` = `max(1, floor(5e6 / (nx × nt)))`
  lignes (66 sur le Jura, l'équivalent de 64), budget interne en pixels × dates ; option
  `nemeton.fordead_natif_lignes_par_bloc` pour forcer un nombre de lignes. **Limite** : si une seule ligne dépasse le budget
  (plus de 5e6 / nt pixels de large, soit 25 000 px pour 200 dates), le bloc reste à 1 ligne, sans découpage en colonnes.
  Test : le nombre de lignes diminue quand `nx` ou `nt` augmente, résultat identique quel que soit le découpage.
- **Copies réduites** : le CRSWIR est arrondi en float32 une seule fois (à la lecture de la date) et réutilisé pour
  l'écriture ; `.fordead_natif_noyau(sorties_completes = FALSE)` ne rend plus ni `prediction`, ni `deviation`, ni
  `anomaly_flag` et les libère dès qu'elles ne servent plus (défaut `TRUE` : tests d'acceptation intacts, couches de suivi
  identiques, testé). Les copies internes de `.fordead_ajuster_r()` (`mm <- m * 1`) sont conservées (nécessaires au produit
  matriciel). **Nouvelle mesure à lancer par l'orchestrateur** (non relancée ici) : même commande qu'au-dessus ; ajouter un
  passage à bloc automatique (`nemeton.fordead_natif_lignes_par_bloc` non défini) en plus des tailles 64 et 256.
- **Limite : socle à l'échelle de la zone** : masque de géométrie (une matrice logique ny × nx), vecteur `jours` de la date de
  premier dépérissement, post-traitement terra (`.fordead_2x_status_to_classes()`, clusters) : quelques Go pour une tuile
  entière, non bornés par les blocs.
- **Limites connues du moteur natif** : (1) des dates sur des tuiles de **CRS différents** : arrêt en erreur
  (`.fordead_natif_lire_bande()`), alors que stackstac reprojette ; (2) l'**emprise est calculée sans B04** (le natif ne lit
  que les cinq bandes utiles ; fordead calcule l'emprise sur les six) : sans effet si les six bandes ont la même emprise,
  ce que le cache de nemeton garantit.
- **Zone** : le natif fait le même aller-retour EPSG:4326 que la voie python avant de passer au CRS des scènes.

### Mesures de l'orchestrateur sur 87f7681da (mission 155, reprise 2) — reportées par la mission 156

Référence du Jura (686 px, 110 dates, 470 596 pixels), bloc dimensionné en pixels × dates ; classes 0-4 et dates de premier
dépérissement : **0 différence** dans tous les cas. Les TSV versionnés `etape5_pipeline_bloc*.tsv` portent encore les chiffres
de 94284a305.

| Run | Durée | Pic mémoire |
|---|---|---|
| natif, budget (66 lignes), 87f7681da | 146,8 s | 1,50 Go |
| natif, 256 lignes, 87f7681da | 118,7 s | 2,65 Go |
| fordead, `write = ALL` | 243 s | 1,5 Go |
| fordead, couches utiles | 264 s | 2,8 Go |

### Étape 6 — essai nemeton, niveau (iv) : script prêt, essai à lancer

`mesures/etape6_run_nemeton.R` (base de **test** seulement : refus si `NEMETON_DB_URL_TEST` est absent ou égal à
`NEMETON_DB_URL`, ou si la base porte les tables applicatives). Deux zones (une par moteur, pour que `replace` d'un run
n'efface pas les alertes de l'autre), même cache S2, chaque run dans `run_memory_capped()` ; compare classes 0-4, dates de
premier dépérissement (`first_anomaly.tif`), alertes en base, clés communes de `run_meta.json`. Commande de l'essai complet :

```bash
Rscript specs/075-fordead-moteur-natif/mesures/etape6_run_nemeton.R ~/.cache/nemeton/etape6_jura
```

Rapport (iv) et bascule : passe 2, avec les chiffres de l'essai. Rien n'est basculé ici (défaut `moteur` inchangé).

## Rapport d'équivalence, niveau (iv) : `run_fordead_dieback()`, python contre natif (mission 156, passe 2)

Essai de l'orchestrateur sur 40a26b62c, `mesures/etape6_run_nemeton.R` aux défauts (zone de 686 px sur 46,55 N 6,08 E,
apprentissage 2017-2018, suivi 2019, base de test, plafond 12G). TSV : `mesures/etape6_comparaison_essai1.tsv` et `_essai2.tsv`.

| | Essai 1 (cache vide) | Essai 2 (cache plein) |
|---|---|---|
| Pixels | 470 596 | 470 596 |
| Classes 0-4 différentes | **0** | **0** |
| Dates de premier dépérissement différentes | **0** | **0** |
| Alertes en base (python / natif) | 91 / 91, identiques (voir ci-dessous) | 91 / 91, identiques (voir ci-dessous) |
| `run_meta.json`, clés communes différentes | aucune | aucune |
| Durée python | 438,9 s (paie le téléchargement) | 147,9 s |
| Durée natif | 169,9 s | 182,3 s |
| Pic échantillonné python / natif | 1,54 / 1,14 Go | 1,61 / 1,22 Go |

**Verdict du critère du § 7 : tenu de bout en bout** (couches entières identiques à 100 %, alertes identiques, deux
essais). Le pic mémoire échantillonné (minorant, échantillon à 1 s) du natif est plus bas que celui de python dans les deux essais.

**Durée, honnêtement.** À cache plein, sur cette zone, le natif est **plus lent de bout en bout** : 182,3 s contre 147,9 s
(essai 2), alors que l'étape 5 le donnait plus rapide sur le calcul seul (146,8 s contre 243-264 s pour fordead, sur la
référence). L'essai 1 n'est pas une comparaison de moteurs : le run python y paie le téléchargement du cache partagé. Les
journaux des enfants (`enfant.log`, 4 lignes chacun : un doublon de retraitement écarté, une barre de progression, l'échec du
backend STAC « cdse » HTTP 400) **ne portent aucun temps par phase** : où passe la différence (lecture des scènes, blocs,
écriture, post-traitement, persistance des alertes) **n'est pas mesuré** ici, et je n'en tire pas de cause. Pour le savoir : un
essai avec `progress_callback` ou un `Rprof` du run natif. Les durées d'un seul essai à cache plein ne donnent pas non plus
de dispersion. Le temps n'est pas l'objectif de la spec (§ 6 : retirer Python, borner la mémoire) ; la mémoire est bornée par
bloc et le pic natif est plus bas.

**« Alertes identiques », définition exacte** : même nombre (91), écart relatif moyen par colonne numérique ≤ 1e-5
(`all.equal(tolerance = 1e-5)`), géométries (centroïdes WKT) identiques.

**Comparaison avec la référence (ii).** La référence compte 110 dates ; le cache de l'essai contient 114 scènes, toutes de la
tuile T31TGM, et chaque run a écarté un doublon de retraitement. L'écart 110 / 114 pourrait venir de la sélection des scènes
(nébulosité `< 20` côté STAC de la référence contre `max_cloud = 20` de nemeton, source de téléchargement autre avec repli après
l'échec de « cdse ») : **hypothèse, non vérifiée** (aucune comparaison scène à scène n'a été faite). Les deux moteurs de l'essai
lisent le même cache : cet écart ne peut pas expliquer une différence entre eux. La comparaison niveau (ii) du natif contre
fordead sur la référence (110 dates, 0 différence) reste celle de l'étape 5.

**Limite levée (mission 160, 2026-12-05)** : le natif reprojette les bandes d'un autre fuseau UTM sur la grille cible
(`.fordead_natif_lire_bande_reprojetee()`, plus proche voisin, centres de cellules de la grille d'arrivée ; l'arrêt
`.fordead_natif_verifier_crs()` est retiré).
- **Règle de stackstac** : `stackstac.stack(items)` SANS `epsg=` lève `ValueError: Cannot pick a common CRS` dès que deux assets
  ont des EPSG différents (`stackstac/prepare.py:195-202` ; l'EPSG du premier asset devient `out_epsg` à `:195-196`). fordead ne
  passe pas `epsg` (`fordead/workflow.py:442-460` → `simplestac/utils.py:153-207`, `stackstac.stack(self, xy_coords=..., **kwargs)`).
  **La voie python ne sait donc pas non plus traiter des dates de fuseaux différents** (elle échouerait dans stackstac ; seule la
  mosaïque d'une même date garde la scène la plus étendue, `.fordead_mosaic_same_date()`). Il n'existe pas de comportement
  fordead à reproduire pour ce cas : le natif adopte la règle de stackstac quand `epsg=` est fourni et que l'on prend l'EPSG
  du premier asset, soit **le CRS de la première scène par date** (déterministe).
- **Grille** : emprise = union des emprises des sources, celles d'un autre CRS reprojetées par leurs quatre coins
  (`stackstac/geom_utils.py:42-53`, `reproject_bounds`), puis `snapped_bounds` (`:71-80`) et `xy_coords = "center"` comme avant.
  Rééchantillonnage : `Resampling.nearest` (défaut de `stackstac.stack`) via WarpedVRT (`rio_reader.py:158-174, :202-204`) ;
  côté natif : `terra::project(method = "near")` bloc par bloc.
- **Mesure** : bande synthétique 32632 (17 x 18 px) sur une grille 32631 de 12 x 12 px à 5,95° E ; référence stackstac
  (`epsg=32631, bounds=<grille>, snap_bounds=False, xy_coords="center", rescale=False`) : **0 pixel différent**, y compris une
  variante à source partielle (57 NA aux bords, identiques). Valeurs écrites en dur dans `test-fordead-natif-lecture.R`.
- **CRS de la grille (mission 162, décision de Pascal du 2026-12-05)** : règle exacte (`.fordead_natif_crs_grille()`) :
  si **toutes** les scènes retenues (apprentissage et suivi, toutes bandes) ont le même CRS, la grille prend ce CRS, sans
  reprojection (comportement d'avant la 160 et de python ; Jura : toutes en T31TGM, grille identique alors que le centre de
  la zone est à 6,08° E, vérifié par test) ; si les CRS sont **mélangés**, la grille prend le fuseau UTM nord du centre de
  la zone (`.fordead_natif_crs_zone()` : milieu de l'emprise en EPSG:4326, `floor((lon + 180) / 6) + 1`, EPSG 32600 + zone),
  donc la même grille quelle que soit la première scène. (Une première version de la 162, fuseau du centre en toutes
  circonstances, reprojetait tout le Jura : écartée à la relecture.) **Limite** : une zone presque toujours d'un seul
  fuseau change de grille si une période contient une scène de l'autre fuseau. **Non traité** (hors France, non codé) :
  hémisphère sud (EPSG 327NN) et exceptions UTM (32V en Norvège, 31X-37X au Svalbard).
- **Précision de la reprojection** : la reprojection native est exacte (PROJ, centre de cellule) ; stackstac emploie la
  transformation approchée de GDAL (tolérance 0,125 px), donc un pixel proche d'un bord de cellule source peut différer de
  `stackstac(epsg=)`. Les 0 pixel d'écart ci-dessous valent pour les deux cas synthétiques mesurés.
- **Pas d'essai python/natif possible sur une zone à deux fuseaux** : la voie python échoue sur ce cas ; le critère de
  comparaison « python contre natif » du § 7 ne peut s'appliquer qu'aux dates d'un seul fuseau (déjà fait : Jura, 91 alertes).

**Note sur les TSV `etape5_pipeline_bloc64.tsv` et `_bloc256.tsv`** : ils portent les chiffres de **94284a305** (avant le
budget en pixels × dates), non ceux de 87f7681da ; ceux-ci sont dans le tableau ci-dessus et non versionnés en TSV.

**Chiffres de la 155 (commentaire de l'orchestrateur sur #763, 87f7681da)** : budget (66 lignes) 146,8 s / 1,50 Go ;
256 lignes 118,7 s / 2,65 Go ; classes et dates à 0 différence.

**Bascule** : le critère étant tenu, le défaut passe à `moteur = "natif"` (décision Q4, § 10 bis de la spec).
