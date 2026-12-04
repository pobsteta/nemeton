# Spec 075 — Rapport d'équivalence du moteur FORDEAD natif

Rapport tenu étape par étape (spec 075, § 8). Les données de référence ne sont pas versionnées ;
les mesures le sont (`mesures/`). Référence décrite dans `reference.md`.

## Étape 1 — Lecture des bandes (mission 151, 2026-12-04)

**Résultat : égalité exacte.** La lecture native (`.fordead_natif_lire_bande()`,
`R/fordead_natif_lecture.R`) reproduit la pile de fordead 2.1.1 sur **110 dates × 6 bandes
(660 couples), 310 593 360 pixels : 0 pixel différent, 0 différence de NA, écart maximal 0**.

- **Pile de fordead** : écrite par `mesures/etape1_pile_fordead.py` (`~/.virtualenvs/nemeton-fordead/bin/python -I`),
  qui reprend la construction des items de `run_fordead.py` et appelle
  `ItemCollection.to_xarray(bbox, geometry)` comme `FordeadProcess` (`workflow.py:450-459`) ; sortie
  Float64 par date et bande dans `/tmp/m151_pile` (hors dossier de référence). Grille obtenue :
  686 × 686, 10 m, origine (732 680 ; 5 163 200), identique à celle de `fd_686_all/CRSWIR`.
- **Lecture native** : plus proche voisin par indices (centre de cellule cible → `floor((x − x0)/res)`),
  par blocs de 256 lignes, une date ouverte à la fois, décalage BOA `-1000` si baseline `>= "04.00"`.
- **Mesure** : `mesures/etape1_lecture.R` (≈ 50 s), sortie brute `mesures/etape1_lecture.tsv`.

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

**Limites.** (1) Une seule grille (CRS identique à la source, UTM 31N) : un CRS différent fait
échouer la lecture (erreur explicite), la reprojection n'est pas mesurée. (2) Une seule scène en
baseline ≥ 04.00 (2019-03-16) : le décalage est mesuré sur elle seule ; le reste est couvert par les
tests synthétiques. (3) Les deux règles BOA concordent sur ces 110 scènes (voir `reference.md`) ; leur
divergence possible sur une scène retraitée n'est pas observable ici. (4) Pile lue sur la
copie locale 1 372 px, pas sur le flux `/vsicurl/`.
