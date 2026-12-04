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
les cas de centre exactement sur le bord ne sont pas testés.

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
| `CRSWIR` (\|Δ\| > 1e-5) | 51 765 560 | 0 (NA différents : 0 ; **écart maximal 2,53e-7**) |

- **Écart de CRSWIR** : la couche de fordead est écrite en float32 (Float32 dans le GeoTIFF) alors que le calcul
  (et les masques de fordead, évalués en mémoire) est en float64 ; 2,53e-7 est l'arrondi float32 (≈ 6e-8 relatif
  sur des valeurs ≤ 2 + marge), très en deçà de 1e-5.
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
  différente** (fenêtre et masque). Limite : un centre de cellule exactement sur le bord du polygone n'est pas
  cherché (cas où les deux règles pourraient différer).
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
