# Spec 075 — Référence FORDEAD du Jura (étape 0)

Inventaire de la référence figée, **lue en lecture seule** (rien n'y est écrit ; aucun `.aux.xml`
créé). Les données ne sont pas versionnées ; leurs empreintes le sont
(`mesures/reference.sha256`, 1 805 fichiers : tout le dossier sauf `scripts/__pycache__/`, au format
`sha256sum`). Vérification (silencieuse si tout concorde, code 0) :

```bash
cd ~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser
sha256sum -c --quiet <depot>/specs/075-fordead-moteur-natif/mesures/reference.sha256
```

Dossier : `~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser/` (fordead 2.1.1,
`~/.virtualenvs/nemeton-fordead/`).

## Inventaire

| Élément | Contenu |
|---|---|
| `data_31TGM_1372/` | 110 scènes Sentinel-2 L2A (Planetary Computer), tuile 31TGM, **2017-01-03 à 2019-12-19**, 6 bandes par scène (`B02 B04 B05 B8A B11 B12`, UInt16), 878 Mo, `scenes.json` (id, date, baseline, nébulosité) |
| bandes 10 m (B02, B04) | 1 372 × 1 372 px, origine (729 240 ; 5 166 640), EPSG:32631, balise nodata = 0 sauf scènes entièrement vides (voir écarts) |
| bandes 20 m (B05, B8A, B11, B12) | 686 × 686 px, **même emprise**, pas de 20 m |
| `fd_686_all/` | sortie fordead `write = all` : `CRSWIR`, `CLOUD_SHADOW_MASK`, `INVALID_INDEX_MASK`, `INVALID_PIXEL_MASK`, `STOP_MASK` (110 dates chacun) ; `PREDICTION`, `DEVIATION`, `ANOMALY_*`, `CONSECUTIVE_DETECTIONS`, `STOP_*` (43 dates de suivi), `fit/`, `fordead.json`, `collection.json` ; 686 × 686 px à 10 m, origine **(732 680 ; 5 163 200)**, 180 Mo |
| `fd_686_utile/` | même run, couches utiles seulement (`ANOMALY_CONFIRMED`, `ANOMALY_INDEX`, `CONSECUTIVE_DETECTIONS`, `STOP_CONFIRMED`, `fit/`, `fordead.json`, `collection.json`), 13 Mo |
| `scripts/` | `run_fordead.py`, `fetch_window.py`, `common.py`, `core_numpy.py`, `read_bench.py`, `attendre.sh` (+ `__pycache__/`, exclu des empreintes) |
| `fd_686_all.log`, `fd_686_utile.log` | journaux des deux runs fordead (barres de progression) |
| `fd_686_all.time`, `fd_686_utile.time`, `fetch_1372.time`, `core_686.time` | `/usr/bin/time -v` : fordead `all` 4 min 03 s, 1,57 Go ; `utile` 4 min 24 s, 2,78 Go ; téléchargement des 1 372 px 7 min 36 s ; `core_686.time` vide (0 octet) |
| `read_bench_31TGM.jsonl` | 12 mesures de lecture S2 plein cadre contre fenêtre (`mode` `full` / `w16`) sur une scène de 2024 |
| `bdforet_e20.gpkg`, `bdforet_e20bbox.gpkg` (+ `.aux.xml`), `e20.gpkg` | BD Forêt et emprise de l'étude (100 Mo, 353 Mo, 328 Ko), non utilisées par l'étape 1 |
| `caps.xml` | capacités WFS 2.0.0 (5,4 Mo) |
| `dl/` | `ser_l93.zip` et `ser/` (grandes régions écologiques, shapefile Lambert 93) |
| `tiles_fr.geojson` | grille des tuiles Sentinel-2 couvrant la France (63 Ko) |

## Paramètres effectifs

- **Fenêtre** : `fetch_window.py 31TGM 6.08 46.55 1372 …` télécharge 1 372 px ; `run_fordead.py
  … 6.08 46.55 686 2017-01-01 2018-12-31 2019-01-01 2019-12-31 all` rogne à 686 px par
  `geometry` : boîte centrée sur (6,08 ; 46,55), ± 3 430 m, **reprojetée dans le CRS de la pile**
  (`FordeadProcess.geometry`, `workflow.py:221-231`), puis `rio.clip` (`simplestac/utils.py:215-243`).
  Décalage de la fenêtre dans la source : 344 px en colonne et en ligne.
- **Scènes** : STAC Planetary Computer, `s2:mgrs_tile = 31TGM`, `eo:cloud_cover < 20` (strict ;
  maximum observé 19,96 %), une scène par jour (processing baseline la plus récente).
- **Pile** : `ItemCollection.to_xarray` → `stackstac.stack` : plus proche voisin, `snap_bounds=True`,
  `xy_coords="center"`, `float64`, `rescale=True` (`valeur × scale + offset`), nodata **lu dans le
  fichier** par rasterio.
- **Décalage BOA** : `offset = -1000` posé sur l'asset si `s2:processing_baseline >= "04.00"`
  (comparaison de chaînes), `scale = 1`.
- **fordead.json** : CRSWIR ; apprentissage 2017-01-01 → 2018-12-31, `Nmin = 10` ; suivi 2019 ;
  seuil 0,16 ; `nmax_anomaly = 3`, `nmax_stop = 3` ; masques `B02 > 700`, `B02 <= 0`, `B12 <= 0`,
  `CRSWIR` hors [0,25 ; 2], `B05 > 700` (sol nu).

## Écarts avec la chaîne de nemeton

| Point | Référence (fordead) | nemeton | Effet mesuré |
|---|---|---|---|
| Choix des scènes | une par jour, baseline la plus récente | `stac_search_s2()` (une par jour), cache `R/sentinel2_cache.R` | non mesuré (hors étape 1) |
| Nébulosité | `< 20` strict | `max_cloud = 20` (`R/fordead_pipeline.R:395`) | scène à exactement 20 % : à trancher en étape 2 |
| Décalage BOA | baseline `>= "04.00"` (STAC) | horodatage de traitement `>= 20220125` (`R/sentinel2.R:557-566`) | **0 désaccord sur les 110 scènes** (1 seule scène ≥ 04.00 : 2019-03-16, baseline 05.00, traitée après le 2022-01-25) ; les règles divergeraient pour une scène retraitée après 2022-01-25 en baseline < 04.00, absente ici |
| Fenêtre | 1 372 px rognés à 686 px par `geometry` | emprise du projet | grille d'arrivée **calculée en R** par `.fordead_natif_grille_zone()` (snapped_bounds, clip_box, clip) : (732 680 ; 5 163 200), 686 × 686, identique à fordead |
| Nodata | balise **du fichier** ; le `nodata=0` du STAC n'est pas utilisé par stackstac | cache : comptes bruts | **piège** : la scène 2018-08-11 (entièrement hors orbite, 0 partout, sans balise) reste à **0** dans la pile fordead, pas NA ; elle est ensuite masquée (`B02 <= 0`) |
| Rééchantillonnage 20 m → 10 m | plus proche voisin, cellule répétée 2 × 2 | — | reproduit à l'identique |
