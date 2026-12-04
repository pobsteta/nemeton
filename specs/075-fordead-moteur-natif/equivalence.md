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
  par blocs de 256 lignes, une date ouverte à la fois, décalage BOA `-1000` si baseline `>= "04.00"`.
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

## Question ouverte (pour Pascal) — règle du décalage BOA en production

Deux règles coexistent et **ne sont pas tranchées** : celle de fordead (baseline du STAC `>= 04.00`, appliquée par
la lecture native) et celle du cache de nemeton (horodatage de traitement du nom de scène `>= 20220125`,
`R/sentinel2.R:557-566`). Elles concordent sur les 110 scènes du Jura (0 désaccord), mais divergent pour une scène
retraitée après le 2022-01-25 en baseline < 04.00. Comportement actuel conservé : `.fordead_natif_decalage_boa()`
prend la baseline. **À trancher** avant que le natif lise le cache de nemeton (où la baseline n'est pas gardée).
