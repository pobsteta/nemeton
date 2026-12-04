# Spec 074 — RECONFORT sans IOTA² : moteur natif (R + Rust)

- **Date :** 2026-11-29
- **Statut :** validée par Pascal le 2026-12-02 (option B de l'ADR 0004 : moteur natif, IOTA²
  gardé jusqu'à l'équivalence) ; seuils d'équivalence (§ 6) tranchés le même jour ; ADR 0004
  à déposer côté nemetonplateforme (projet déposé le 2026-12-02 dans
  `briefs/vers-nemetonplateforme/2026-12-02-adr-0004-reconfort-moteur-natif.md`)
- **Demandée par :** Pascal, le 2026-11-29 (« On ne peut pas redévelopper en Rust pour se
  passer de iota2 et conda ? »)
- **Décision liée :** ADR 0004 de nemetonplateforme, à rédiger par Pascal côté
  `nemetonplateforme/docs/adr/` (cette spec y renverra une fois l'ADR déposé) ; ADR 0003
  (noyau Rust dans nemeton, repli R pur).
- **Étend :** spec 021 (RECONFORT, § 3.2 « Frontière R / Python », § 4.5 « Dépendance
  IOTA²/conda ») ; reprend les études 091 et 093 de nemetonplateforme.
- **Code autorisé depuis le 2026-12-02** (validation de Pascal), en commençant par l'étape 1 (§ 8).

## 1. Le problème en une phrase

La voie validée de RECONFORT passe par un environnement conda (`nemeton-reconfort` : IOTA²,
OTB 10, Shark, dask) qui est la source des pannes du suivi feuillus, alors que le calcul
lui-même est simple et presque entièrement réécrit dans nemeton.

## 2. Contexte : ce qui casse

Le seul 2026-11-29, sur le projet `20261008_212542_uywc` (zone 76, tuile T31TFN, 269 dates) :

| Heure | Panne | Cause | Correctif |
|---|---|---|---|
| 13:08 | 0 chunk sur 7, `Too many open files` | OTB ouvre toutes les dates ; limite douce 1024 héritée par le scope | 2026.11.50 (`prlimit`) |
| 18:43 | 6 chunks sur 7, puis OOM du cgroup (python à 12,2 Go sous 12G) | pic d'IOTA² surtout fixe (~8,4 Gio), qui grandit avec le nombre de dates | aucun ; plafond à remonter à la main |
| 18:43 | message « verdict unavailable » au lieu de « ran out of memory » | systemd statue 2 s après le noyau | 2026.11.54 (en cours) |

S'y ajoutent les réparations d'environnement déjà payées (`repair_iota2_env.sh`, défauts
iota2 n° 11 et 12 dans la mémoire du projet), les runs de 20 h perdus (Couchey, 2026-09-03), et
le coût d'installation de conda pour tout utilisateur de nemeton.

## 3. Ce qui existe déjà sans IOTA² ni conda

| Étape de la voie IOTA² | Équivalent dans nemeton | Où |
|---|---|---|
| Lecture du modèle v3 (1000 arbres, archive Boost de Shark) | `reconfort_sharkrf_lire()`, testé sur le vrai v3 | `R/reconfort_sharkrf.R` |
| Prédiction (votes sur 1000) | `reconfort_sharkrf_predire()`, R par blocs | `R/reconfort_sharkrf.R:240` |
| Grille de 67 dates (pas 10 j depuis le 1er janv. N-1) | `.reconfort_dates_grille()` | `R/reconfort_sen2cor.R:70` |
| Interpolation linéaire des bandes puis CRswir / CRre (134 variables) | `reconfort_caracteristiques_v3()` | `R/reconfort_sen2cor.R:114` |
| Indices CRswir, CRre | crate Rust + repli R | `src/rust/src/indices.rs`, `R/reconfort_indices.R` |
| Écriture des sorties (classes, votes, score continu, masque OSO) | mêmes fichiers que la voie IOTA² | `R/reconfort_sen2cor.R:322` |
| Téléchargement des fenêtres THEIA (FRE + MASKS) | voie `acquisition = "fenetre"` | `R/reconfort_pipeline.R` |

Cette machinerie tourne aujourd'hui sur **Sen2Cor** seulement (`acquisition = "sen2cor"`,
mission 095), d'où son statut « indicatif » : le v3 a été entraîné sur MAJA.

## 4. Le vrai verrou : reproduire le gap-filling d'IOTA²

L'étude 093 (1000 pixels de Couchey, zone 63, 2025) mesure que le prototype hors IOTA²,
**nourri des mêmes réflectances MAJA**, change la classe de **19,6 %** des pixels par rapport à
IOTA² (IC 95 % : 17,3 à 22,2 %), de façon **systématique** (350 pixels en classe 1 contre 501
pour IOTA²). L'étude 091 (§ 7.4) laissait trois points ouverts, faute du code d'IOTA² :
l'interpolation aux bords, le rééchantillonnage 20 m → 10 m, la définition du masque.

**Ce code est installé** dans `~/miniforge3/envs/nemeton-reconfort/`. Lu le 2026-11-29 :

| Point | Ce que fait IOTA² | Source | Ce que faisait le prototype 091/093 |
|---|---|---|---|
| Grille de référence | B2 de la première date reprojetée en EPSG:2154 à 10 m (`gdal.Warp`) | `iota2/sensors/sentinel2.py`, `preprocess_date()` | grille du run lue telle quelle |
| Rééchantillonnage des bandes | OTB `Superimpose` **sans interpolateur explicite**, donc le défaut **`bco`** (bicubique, rayon 2), pour toutes les bandes, 10 m comprises | `sentinel2.py:377` ; défaut : `share/otb/description/Superimpose.txt` | plus proche voisin ou bilinéaire (jamais bicubique) |
| Masque | `(CLM_R1 + SAT_R1 + EDG_R1) == 0 ? 0 : 1` (valeur brute, toute valeur non nulle masque), puis `Superimpose` en **`nn`** | `sentinel2.py:145-149, 508, 519` | CLM R1 et R2, EDG R1, SAT R1 et R2 |
| Gap-filling | OTB `ImageTimeSeriesGapFilling`, `it = linear`, dates d'entrée `id`, dates de sortie `od` | `sentinel2.py:901` | interpolation linéaire, prolongation constante |
| Bords de fenêtre | pas de valeur valide avant : valeur suivante ; pas de valeur valide après : valeur précédente | `include/OTB-10.0/otbTemporalGapFilling.h:329-334` | prolongation constante (même règle) |
| Pixel sans aucune date valide | **0** sur toutes les dates de sortie (`invalid_pixel_return_value`) | `otbTemporalGapFilling.h:242, 295` | NA |
| Date d'entrée égale à une date de sortie | l'entrée est rangée avant la sortie ; la sortie prend la valeur de l'entrée ou l'interpolation si l'entrée est masquée | `otbTemporalGapFilling.h:153` | non traité spécialement |
| Type du résultat interpolé | l'interpolation est en **flottant (float32) en mémoire** : les indices sont calculés sur les valeurs non arrondies ; `int16` n'est que le type d'écriture (`write_outputs` à False, `sentinel2.py:895-907`, `common/raster_utils.py:1544`, `ExportImage` en float32). La reprojection des bandes (étape 2) est, elle, tronquée vers 0 en `int16` (FRE_STACK) | `sentinel2.py:895-907` | double précision |

Trois écarts au moins expliquent un désaccord systématique : le **bicubique** au lieu du plus
proche voisin, la **conversion entière** de la série interpolée (IOTA² interpole en flottant ; décision de Pascal du 2026-12-03, § 4), et le **masque** (R1 seul, en
somme brute). Ce sont des hypothèses : cette spec les fait mesurer, elle ne les tient pas pour
établies.

## 5. Ce que la spec propose

Un **moteur natif** de la voie THEIA, choisi par un nouvel argument de
`run_reconfort_dieback()` :

```r
run_reconfort_dieback(..., moteur = c("iota2", "natif"))
```

`acquisition` (comment on obtient les scènes : `fenetre`, `archive`, `sen2cor`) ne change pas
de sens ; `moteur` dit qui classe. `moteur = "natif"` avec `acquisition = "sen2cor"` reste la
voie indicative actuelle.

### 5.1 Chaîne du moteur natif

1. **Grille** : grille de référence comme IOTA² (B2 de la première date, EPSG:2154, 10 m),
   ou celle de `Sentinel2_<tuile>_reference.tif` quand elle existe (contrôle).
2. **Préparation par date** : bandes B4, B5, B6, B8A, B11, B12 (FRE) reprojetées sur la grille
   en **bicubique** ; masque `CLM_R1 + SAT_R1 + EDG_R1 != 0` en plus proche voisin. Lecture
   **par fenêtre de lignes** (jamais toute la tuile en mémoire).
3. **Gap-filling** : règle OTB exacte (§ 4), interpolation en flottant (pas de conversion entière avant les indices), pixel sans date
   valide à 0.
4. **Caractéristiques** : CRswir_1..67 puis CRre_1..67, sur les bandes interpolées.
5. **Prédiction** : 1000 arbres, votes sur 1000, classe = argmax.
6. **Sorties** : mêmes fichiers, mêmes noms, mêmes tags que la voie IOTA² ; `run_meta.json`
   porte `moteur = "natif"` et la liste des tuiles.
7. **Plusieurs tuiles** (décision de Pascal du 2026-12-03) : chaque tuile MGRS se calcule sur
   sa propre grille (B2 de sa première date), avec ses propres scènes et le même modèle, puis la
   carte de la zone est assemblée **comme IOTA²** : un `gdalwarp` par fichier de sortie
   (`assemble_tile_merge()` de `iota2/common/file_utils.py`, appelé par
   `iota2/validation/classification_shaping.py`, lecture seule, rien n'est copié), les rasters
   des tuiles dans l'ordre du système de fichiers (non spécifié : `file_utils.py:132-146`,
   `498-513` ; le natif trie par nom de tuile et ne dépend donc pas de l'ordre de l'appelant),
   `-srcnodata 0`, `-tr` à la résolution de sortie
   (10 m), projection de la première entrée (les tuiles d'une autre projection sont reprojetées
   dessus), pas de `-te` (emprise = union, origine au coin haut-gauche de l'union), plus proche
   voisin, même type de donnée. Règle sur la zone commune : **le dernier pixel valide l'emporte,
   pixel entier** (un pixel d'une tuile suivante remplace toutes ses bandes dès qu'une est non
   nulle, comme le `gdalwarp` 3.9 d'IOTA² ; un pixel n'est vide que si toutes ses bandes valent 0) ; un pixel
   vide d'une tuile suivante laisse la valeur précédente. Implémentation : `.reconfort_natif_assembler()`
   (`R/reconfort_natif_assembler.R`), testée sur deux tuiles synthétiques qui se chevauchent.
8. **Diagnostic pixel** (décision de Pascal du 2026-12-03) : le bundle `crswir_stack.tif`,
   `crre_stack.tif`, `run_meta.json` que lit `read_reconfort_pixel_series()` (donc l'application,
   sans changement) est écrit comme sur la voie IOTA², au même emplacement
   (`zone_<id>/run_<run_id>/`), à partir des scènes ingérées ; `features_bundle` n'est plus NA.

9. **Empreinte érodée (pixels non classés)** : IOTA² ne classe pas toute la grille. Le masque
   de classification (`classif/MASK/MASK_region_<région>_<tuile>.tif`, rasterisation de la région
   découpée par l'empreinte de la tuile : `iota2/sampling/vector_formatting.py:589-608` ; lu par
   `iota2/steps/classification_otb.py:211-215` ; appliqué à la carte par
   `iota2/classification/image_classifier.py:248-290`) est l'empreinte du raster **érodée de
   `erode_unit = 4` pixels** (`iota2/sampling/tile_envelope.py:179-195`,
   `create_raster_footprint()`, tampon négatif de `(erode_unit + padding_size) × résolution`).
   Les cellules hors de ce masque valent 0 (NoData) dans les cinq sorties. Sur la zone 76, le
   masque garde 1 004 885 cellules sur 1 018 900 : un cœur à 4 pixels de chaque côté, aux bords
   flous (rasterisation OTB de l'enveloppe). La règle retenue, lignes et colonnes `e` à `n - e`
   (base 1), est le meilleur ajustement rectangulaire : 326 désaccords sur le masque OSO, contre
   913 pour `e + 1` à `n - e`. L'emprise d'IOTA² est l'**union** des empreintes des dates
   (`iota2/sensors/sentinel2.py:618`), puis `keep_biggest_area` et l'érosion de 4 pixels
   (`tile_envelope.py:179-195`).
   Le natif applique la même règle (`.reconfort_natif_dans_empreinte()`, `erosion_px = 4`). Il
   n'écrit **pas** de `PixelsValidity.tif` (hors des cinq fichiers de la fiche). Ce n'est pas une
   règle de validité : `PixelsValidity.tif` est `nbView`, le nombre de dates valides
   (`iota2/sensors/process_launcher.py:185-192`), gardé là où la classe est non nulle
   (`iota2/validation/classification_shaping.py:1230`) ; il est donc vide sur ces pixels *parce qu'*ils
   ne sont pas classés. `cloud_threshold` ne joue que sur les polygones d'apprentissage
   (`iota2/steps/pixel_validity.py:45-58`), pas sur la carte. **Écart résiduel connu** :
   sur la zone 76 l'empreinte est un rectangle exact (`envelope/T31TFN.shp` = la grille rentrée de
   40 m) ; les 326 cellules (0,06 %) viennent de la rasterisation OTB de l'enveloppe, qui laisse
   des bords flous (ligne 4 : 842 cellules sur 1 143 ; colonne 4 : 863 sur 878 ; ligne 883 : 497 ;
   colonne 1147 : 7). On ne reproduit pas cette rasterisation. **Limite connue, hors mission** :
   le natif prend le rectangle de la grille comme empreinte ; c'est équivalent ici, pas pour une
   AOI au bord d'une orbite (l'union des empreintes des dates n'y est pas un rectangle). En multi-tuiles,
   l'érosion s'applique sur tous les côtés de chaque tuile (IOTA² n'érode que vers les voisines,
   `tile_envelope.py:240-330`, non reproduit : mission séparée).

10. **Carte brute puis masque OSO** (décision de Pascal du 2026-12-04, « comme IOTA2 ») : le
    natif classe toute l'image dans l'empreinte (masque commun des dates, érosion de 4 pixels),
    sans masque OSO, comme IOTA². `classif` et `probability` sont bruts ; le masque OSO s'applique
    ensuite (`.reconfort_natif_appliquer_masque()`, même règle que
    `mask_and_compress_rasters.py` de la phase 7 : `data_map[:, mask == 0] = 0`, masque lu sur la
    grille de la carte, hors emprise du masque = 0) sur `classif_masked`, `probability_masked` et
    `continuous_score`. La voie IOTA² le fait en Python (conda), le natif, sans conda, par l'étape
    équivalente en R ; un test compare les deux sur un jeu synthétique.

### 5.2 Ce qui va en Rust (ADR 0003 : repli R pur obligatoire)

- **Prédiction** (étape 5) : 1000 arbres de 5763 nœuds en moyenne par pixel, ~1 million de
  pixels par tuile utile. C'est le seul calcul lourd ; l'étude 091 juge le Python de test
  inutilisable à cette échelle.
- **Gap-filling** (étape 3) : boucle par pixel sur ~200 dates d'entrée et 67 de sortie.
- Le rééchantillonnage bicubique reste à GDAL (`terra::project(method = "cubic")`) si la
  mesure (§ 6) montre qu'il égale `Superimpose bco` ; sinon, portage du noyau OTB en Rust.

Le repli R donne des votes identiques (test sur un échantillon), seulement plus lent.

### 5.3 Ce qui ne bouge pas

- Le modèle v3 de l'amont, son téléchargement et son contrôle MD5 (`R/reconfort_model.R`).
- Les sorties, le score continu, le masque OSO, R5, la fusion G2 (spec 021).
- La voie Sen2Cor indicative et le spike de ré-entraînement (spec 070).
- La voie `moteur = "iota2"`, gardée tant que le critère du § 6 n'est pas atteint.

## 6. Critère d'équivalence (tranché par Pascal le 2026-12-02)

**Amendement du 2026-12-02 (décision de Pascal, mission 140).** La sortie IOTA² de la zone 63
(Couchey, 2025) n'est plus sur la machine. La **zone 76** (tuile T31TFN, v3, 2026) devient la
**première référence** : run IOTA² terminé, copie figée en lecture seule
(`reference-reconfort/zone76-2026-run20261202T184943/` : 263 masques `*_BINARY_MASK.tif`,
`final/Classif_Seed_0.tif`, `final/Final_Proba_map_masked2026.tif`, scènes d'entrée). La zone 63
passe en **seconde tuile-année**, si elle est retrouvée ou relancée. Le texte d'origine reste
ci-dessous, la zone 63 y étant lue comme seconde référence.

Référence (d'origine) : la sortie IOTA² déjà sur disque de la **zone 63** (Couchey, v3, 2025) :
`cache/layers/reconfort/output_zone_63/results/.../final/ProbabilityMap_seed_0.tif` et
`Classif_Seed_0.tif`, avec ses 203 scènes d'entrée et `Sentinel2_T31TFN_reference.tif`.
Comparaison sur **tous** les pixels du masque OSO (520 591 pour la zone 63), pas un échantillon.
Puis la seconde tuile-année (zone 63, ou zone 76 si la première référence est la 63).

Seuils retenus tels que proposés (Pascal, 2026-12-02 : « je retiens les quatre seuils tels
quels ») :

| Mesure | Prototype 093 | Seuil retenu |
|---|---|---|
| Classe identique à IOTA² | 80,4 % | **≥ 99 %** |
| Écart absolu moyen des votes (sur 1000) | 64,9 | **≤ 5** |
| Répartition des classes 1 / 2 / 3 | 350 / 182 / 468 contre 501 / … (biaisée) | écart **≤ 0,5 point** par classe |
| Masque binaire par date | non mesuré | identique à `MASKS/*_BINARY_MASK.tif` d'IOTA² sur ≥ 99,9 % des pixels |

Le contrôle se fait **étape par étape** : masque par date contre `*_BINARY_MASK.tif`, puis bandes
reprojetées, puis votes. Un écart se localise donc à l'étape qui le crée.

Ces seuils mesurent une **fidélité à IOTA²**, pas une justesse terrain (aucune n'est
disponible, spec 070). Ils ne disent rien de la qualité du v3 lui-même.

## 7. Mesures de performance attendues (à vérifier, non établies)

| | IOTA² (zone 76, 269 dates) | Cible natif |
|---|---|---|
| Pic mémoire | > 12 Go (OOM) | ≤ 5 Go, indépendant du nombre de dates à bloc fixé (cible relevée de 4 à 5 Go par Pascal le 2026-12-04 : depuis la mission 148 le natif classe toute l'image comme IOTA², soit environ deux fois les pixels du masque OSO sur la zone 76) |
| Descripteurs ouverts | > 1024 | quelques dizaines (une date ouverte à la fois par bloc) |
| Dépendances | conda, IOTA², OTB, dask, pygeodes | aucune hors nemeton (Rust optionnel) |

Le temps de calcul n'est pas un objectif : l'étude FORDEAD-Rust (2026-11-24) a montré que le
téléchargement domine. Il sera mesuré, pas promis.

## 8. Étapes et estimation

| # | Étape | Sortie vérifiable | Estimation (sans source) |
|---|---|---|---|
| 1 | Masque par date à la règle IOTA² | égalité avec `*_BINARY_MASK.tif` de la zone 63 | 0,5 j |
| 2 | Rééchantillonnage : `terra` cubic contre `Superimpose bco` | écart de réflectance par bande sur la zone 63 | 1 j |
| 3 | Gap-filling OTB (R puis Rust), int16 | votes sur l'échantillon de 1000 pixels de la 093 | 1 j |
| 4 | Prédicteur Rust + repli R | votes identiques R / Rust ; temps sur 1 M de pixels | 1 j |
| 5 | Moteur `natif` dans `run_reconfort_dieback()`, lecture par blocs | carte complète zone 63, critère du § 6 | 1 à 2 j |
| 6 | Seconde référence (zone 76) et rapport d'équivalence | rapport dans `specs/074-…/` | 0,5 j |

Total : **5 à 6 jours**, cohérent avec les 3 à 5 jours de l'étude 091 plus le contrôle par
étape. Si l'étape 3 ne descend pas sous le seuil malgré les trois corrections du § 4, on
s'arrête et on en rend compte avant d'aller plus loin.

## 9. Bascule (si le critère est atteint)

> **Décision de Pascal du 2026-12-04 (mission 157)** : « natif par défaut (b) ». La phase A ci-dessous
> est sautée (comme pour FORDEAD, ADR 0005) : `moteur = "natif"` est le défaut de
> `run_reconfort_dieback()`, sur la foi de deux tuiles-années (zone 76 2026 : 99,94 % ; zone 67 2025 :
> 99,24 %). `"iota2"` reste disponible, sans avertissement de dépréciation tant que Pascal ne l'a pas
> décidé. La phase C (retrait d'IOTA², conda) reste une décision de Pascal.

1. **Phase A** : `moteur = "natif"` disponible, `"iota2"` reste le défaut ; l'app propose le
   choix (brief à écrire).
2. **Phase B** : `"natif"` devient le défaut après une release sans régression ; `"iota2"`
   reste disponible et déprécié (avertissement une fois par session, spec 057 § 8).
3. **Phase C** : retrait de la voie IOTA², du dossier `inst/python/reconfort/`, de conda et de
   `repair_iota2_env.sh`, au premier terme atteint entre 3 mois de dépréciation et l'absence
   d'appelant dans `nemetonshiny` et `nemetonclaude`. Rupture annoncée en tête de NEWS.

## 10. Hors périmètre

- Les modèles `v3_early_may`, `v3_chestnut`, `v3_pine` : même machinerie, validés ensuite.
- La voie Sen2Cor (reste indicative) et le ré-entraînement (spec 070).
- Le téléchargement THEIA (inchangé).

## 11. Risques

- **Le bicubique de GDAL n'égale pas celui d'OTB** (noyaux et bords différents) : prévu à
  l'étape 2, portage en Rust sinon.
- **Un détail d'IOTA² non lu** (ordre exact des variables, conversion en simple précision par
  OTB avant le classifieur) : l'ordre CRswir puis CRre est appuyé par la 091 (écart 71 contre 193
  inversé), à confirmer dans `iota2/common/` ; la simple précision se teste en une ligne.
- **Une seule tuile-année de référence** tant que la zone 76 n'aboutit pas sous IOTA².
- **Licence** : on reproduit un comportement sans copier de code. IOTA² est sous **AGPL-3.0**
  (`iota2-0-py3.12.egg-info/PKG-INFO`, vérifié le 2026-11-29) ; le module de gap-filling d'OTB
  (« Copyright (c) Jordi Inglada », en-tête de `otbTemporalGapFilling.h`) renvoie à un fichier
  LICENSE **absent** de l'environnement : sa licence n'est pas établie ici. Les règles du § 4 sont
  décrites à partir de la lecture des sources, citées ; une réécriture indépendante d'un
  algorithme (interpolation linéaire avec prolongation aux bords) n'en reprend pas le code.
  À faire confirmer avant le portage du noyau bicubique s'il devient nécessaire.

## 12. Test du successeur

Un successeur sans conda installe nemeton, lance `run_reconfort_dieback(moteur = "natif")` sur
la zone 63 et retrouve le rapport d'équivalence du § 6 ; il lit ici pourquoi IOTA² a été
quitté et à quelle fidélité.
