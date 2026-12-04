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
les cas de centre exactement sur le bord sont couverts par 60 cas (`etape2_masque_geometrie`).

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
  (et les masques de fordead, évalués en mémoire) est en float64 ; 2,53e-7 est l'arrondi float32 (≈ 6e-8 relatif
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
  différente** (fenêtre et masque). Le centre de cellule exactement sur le bord du polygone est couvert par 60 cas ; limite levée.
- **Mesure** : `mesures/etape2_masques.R` (≈ 53 s), sortie brute `mesures/etape2_masques.tsv`. Rejouer : depuis la
  racine du dépôt, `Rscript specs/075-fordead-moteur-natif/mesures/etape2_masques.R`.
- **Tests** : `tests/testthat/test-fordead-natif-masques.R` (synthétiques : formule à la main, division par zéro,
  chaque égalité stricte, NA, union, `STOP_MASK`, masque de géométrie sur un triangle). Non sélectionné par
  `.claude/test-command` : `devtools::test(filter = "fordead-natif")`.
- **Hors étape** : la nébulosité (`< 20` strict de la référence contre `max_cloud = 20` de nemeton) relève de la
  sélection des scènes (étape 6).

## Décalage BOA en production — décision de Pascal du 2026-12-04 (« a »)

Deux règles coexistaient : celle de fordead (baseline du STAC `>= 04.00`) et celle du cache de nemeton
(horodatage de traitement du nom de scène `>= 20220125`, `R/sentinel2.R:557-566`). Elles concordent sur les 110 scènes
du Jura (0 désaccord) mais divergent pour une scène retraitée après le 2022-01-25 en baseline < 04.00.
**Décision : le natif suit la règle de fordead** (baseline du STAC, `>= 4.00`), pas l'horodatage du cache.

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
- **`CONSECUTIVE_DETECTIONS`** : uint8 comme fordead (255 + 1 → 0, comme numpy) ; testé sur 260 détections.
- **Rust** : `src/rust/src/fordead.rs` (`rust_fordead_suivi`) porte le suivi récursif ; l'ajustement harmonique reste
  en R. Forcer un moteur : argument `moteur = "r" | "rust" | "auto"`, ou `options(nemeton.rust = FALSE)` pour le repli R.
  Test `tests/testthat/test-fordead-natif-noyau-rust.R` (identité stricte sur 400 pixels × 70 dates aléatoires avec
  NA, masques et sol nu ; float32 ; uint8). **Gain mesuré : faible** (noyau complet 22,9 s Rust contre 25,7 s R sur le
  Jura) : le temps est dans l'ajustement (résolution pixel par pixel) et les produits matriciels, restés en R. Reste
  éventuellement à porter en Rust (suite) : `.fordead_ajuster_r()` (équations normales par pixel).
- **Tests** : `tests/testthat/test-fordead-natif-noyau-acceptation.R` (testeur, 21 cas, copié tel quel) et
  `test-fordead-natif-noyau-rust.R`. Non sélectionnés par `.claude/test-command` :
  `devtools::test(filter = "fordead-natif")`.
