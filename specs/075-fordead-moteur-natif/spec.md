# Spec 075 — FORDEAD sans Python : moteur natif (R + Rust)

- **Date :** 2026-12-04
- **Statut :** **validée par Pascal le 2026-12-04** (« Oui je valide », avec l'ADR 0005) ; décisions
  du § 13. Les six questions du brouillon
  sont tranchées. **Point ouvert** : l'objectif chiffré du pic mémoire du natif (§ 6) ; la règle sur
  `nmax_anomaly` / `nmax_stop` (piège 9) reste à documenter par le portage.
- **Demandée par :** Pascal, le 2026-12-02 (portage natif de FORDEAD en R + Rust, « en commençant
  par spec + ADR »), relancée le 2026-12-04 (« Continue avec le portage natif de FORDEAD »).
- **Décision liée :** ADR 0005 de nemetonplateforme (`docs/adr/`, hors de ce dépôt), **acceptée le
  2026-12-04**. ADR 0003 (noyau Rust dans nemeton, repli R pur obligatoire) ;
  ADR 0004 (moteur natif RECONFORT) ; ADR-013 (suivi sanitaire FORDEAD).
- **Modèle :** spec 074 (`specs/074-reconfort-moteur-natif/spec.md`), même plan.
- **Point de départ :** étude `nemetonplateforme/docs/etudes/2026-11-24-fordead-rust.md` (citée
  « l'étude » ci-dessous ; ses numéros de ligne portent sur fordead 2.1.1 et `origin/main` du
  2026-11-24).
- **Étend :** spec 008 (suivi sanitaire), ADR-013.

Dans les citations, `fordead/…` et `simplestac/…` désignent les fichiers de
`~/.virtualenvs/nemeton-fordead/lib/python3.12/site-packages/` (fordead 2.1.1, simplestac 1.2.5) ;
`R/…` et `src/…` désignent ce dépôt à `origin/main` (commit de base `dd6fd1587`, 2026-12-04). Le dossier `fordead-2.1.1.dist-info/licenses/`
contient le fichier `LICENSE` (texte de la GPL v3).

## 1. Le problème en une phrase

Le diagnostic FORDEAD de nemeton exige un interpréteur Python embarqué (reticulate, un virtualenv
de 117 paquets) qui a causé deux OOM et dont le calcul utile pèse 1,3 % du temps ; Pascal
demande de le porter en R + Rust, comme RECONFORT (spec 074), **sans perdre la référence INRAE**.

## 2. Ce que l'étude concluait, et ce qui change

L'étude concluait **« pas de Rust aujourd'hui »** : calcul pur ≈ 3 s sur un run de 17,6 h
(téléchargement), le gain visible venant de la lecture fenêtrée (PR nemeton #692, déjà livrée) et de la réduction des
écritures. **Pascal a demandé le portage le 2026-12-02**, puis retenu l'option (b) le 2026-12-04 (décision Q1 : « ce qu'il y a de plus efficace » sur grandes surfaces) : cette spec le dit en clair et ne
re-plaide pas l'étude. Elle en reprend les **coûts et risques** (§ 12) et met à jour les points
suivants.

| Point de l'étude | État au 2026-12-04 | Source |
|---|---|---|
| « nemeton n'a aujourd'hui **aucun code compilé** (pas de `src/`) » | **Périmé.** `src/rust/` existe : crate `nemeton`, `extendr-api = '0.9'`, `rust-version = '1.65'`, licence `GPL-3.0-only` ; fonctions `rust_cr_swir`, `rust_cr_re`, `rust_gapfill_lineaire`, `rust_sharkrf_votes`, `rust_version` ; repli R pur par `src/Makevars.norust` | `src/rust/Cargo.toml`, `src/rust/src/lib.rs:28,56,79,88,106` (lignes des `fn`), `src/Makevars.norust` |
| « il faudrait `cargo` et `rustc` en CI » ; rustc 1.75 du poste « à confronter à extendr » | **Résolu pour la CI** : les 3 jobs compilent `src/rust/` si `cargo` existe, sinon le paquet s'installe sans Rust. Le poste a toujours `rustc 1.75.0` (déc. 2023) ; la crate déclare `rust-version = '1.65'` et compile donc sur ce poste | `.github/workflows/r.yml:95-101,249-255,375-381`, `DESCRIPTION:22`, `rustc --version` |
| Lecture des COG et rééchantillonnage : « crate `gdal`, donc libgdal liée » | **Écarté par le précédent 074** : le rééchantillonnage reste à `terra`/GDAL côté R, Rust ne reçoit que des vecteurs (aucune crate `gdal`) | `R/reconfort_natif_bandes.R:22-33` ; `src/rust/Cargo.toml` (seule dépendance : `extendr-api`) |
| Oracle de Couchey zone 63 « déjà sur disque » (`cache/layers/fordead/output_zone_63/`) | **Faux aujourd'hui** : le dossier `cache/layers/fordead/` n'existe plus dans le projet `20261008_212542_uywc` (vérifié le 2026-12-04 : `cache/layers/` liste `aef`, `bdforet.gpkg`, `dem.tif`, `fast_alert*`… sans `fordead`). **Couchey n'est pas refait** : la référence est celle du **Jura**, déjà produite et figée (§ 9, décision Q5) | `ls ~/.local/share/nemeton/projects/20261008_212542_uywc/cache/layers/` |
| Lecture fenêtrée des bandes S2 (« mission 044 » dans l'étude) | **Livrée** : `.s2_vsi_path()` ouvre une URL http(s) en `/vsicurl/` (lecture par plages d'octets, donc par fenêtre ; commentaire « ~150 s contre ~3 s pour 86 x 86 px »), fusionnée par la PR nemeton #692 (`972a9059c`), publiée dans la release 2026.11.45. Le numéro « 044 » vient d'une copie locale non versionnée de nemetonplateforme : la référence est la PR #692. `/vsicurl/` apparaît aussi en `R/climat_cercle.R:296`, `R/lai_prosail.R:134`, `R/datasources.R:28`. Le levier le plus rentable de l'étude (le téléchargement) est donc livré ; son gain sur FORDEAD n'a pas été mesuré | `R/monitoring.R:1182-1194` (`/vsicurl/` en `:1190`) |
| Organisation des caches (spec 073) | `s2_dossier_source()` (`R/source_s2.R:185`) répartit les caches par source ; la sortie FORDEAD d'une voie THEIA va dans `<mask_cache_dir>_theia` quand l'option `nemeton.dossiers_par_source` est active | `R/fordead_pipeline.R:383` |

**Ce que 074 apporte de réutilisable** (vérifié dans le code) : la structure « lecture par bloc de
lignes → vecteurs → Rust → repli R identique » (`.reconfort_natif_gapfill()`,
`R/reconfort_natif_gapfilling.R:89` ; `rust_gapfill_lineaire`, `src/rust/src/lib.rs:88`), le test
« Rust = repli R » et le rapport d'équivalence étape par étape
(`specs/074-reconfort-moteur-natif/equivalence.md`). Ne sont **pas** réutilisables tels quels : la
lecture bicubique (`.reconfort_natif_lire_cubique`, `R/reconfort_natif_bandes.R:22` ; FORDEAD lit au
plus proche voisin), le gap-filling (FORDEAD n'interpole pas) et la grille IOTA² (FORDEAD a la
sienne, piège 4).

## 3. Ce que fait FORDEAD 2.1.1 aujourd'hui (existant)

Reprise de l'étude § 1, **recoupée dans le code le 2026-12-04** :

- **Côté nemeton** (R, inchangé par ce chantier sauf mention) : `run_fordead_dieback()`
  (`R/fordead_pipeline.R:385`) enchaîne `ingest`, `stac_assembly`, `fit`, `predict`, `postprocess`,
  `persist` (`phase_plan`, `R/fordead_pipeline.R:483`). Bandes `FORDEAD_BANDS = B02, B04, B05, B8A,
  B11, B12` (`R/fordead_pipeline.R:24`). Le cache garde les **comptes bruts** ; le décalage BOA `-1000` (`R/sentinel2.R:552`, règle par
  identifiant de scène) est **déclaré dans l'asset STAC** (`raster:bands.offset`,
  `R/fordead_stac.R:336-345`) et **appliqué par stackstac** (`rescale = True`) à la lecture. Le FAST
  l'applique autrement, à la lecture du cache (`R/pixel-map.R:75`, `read_s2_band_raster(harmonize =
  TRUE)`). La collection
  STAC est construite par `.build_stac_collection_for_aoi()` (`R/fordead_stac.R:226`) et la
  configuration par `.build_fordead_config()` (`R/fordead_stac.R:155`). Post-traitement R :
  `R/fordead_outputs.R`, `R/fordead_postprocess.R`.
- **Côté Python** (`fit` puis `predict`, dans le processus R via reticulate, `R/fordead_python.R`) :
  1. lecture `simplestac.ItemCollection.to_xarray` → `stackstac.stack`, `snap_bounds=True`,
     `xy_coords="center"`, `resampling=nearest` par défaut (`simplestac/utils.py:153-207`), blocs
     dask de 512 px (`fordead/config.py:271`) ;
  2. CRSWIR `B11/(B8A+((B12-B8A)/(2185.7-864))*(1610.4-864))` (`fordead/preprocess.py:12`, relu) ;
  3. masques (`fordead/config.py:17-24`) : nuage/ombre `(B02 > 700) | (B02 <= 0) | (B12 <= 0)` ;
     indice invalide `(CRSWIR < 0.25) | (CRSWIR > 2) | CRSWIR.isnull()` ; pixel invalide = union ;
     `STOP_MASK = B05 > 700` ;
  4. apprentissage : moindres carrés à 5 termes (1, sin/cos annuels, sin/cos semestriels, t en jours
     depuis `REF_DAY = 2015-01-01`, `fordead/modeling.py:132`), pixel modélisé si au moins
     `max(Nmin, 5)` dates valides, `Nmin = 10` (`fordead/config.py:88`, `fordead/modeling.py:359`) ;
  5. prédiction, `DEVIATION = CRSWIR - PREDICTION`, drapeau `DEVIATION > 0.16` **unilatéral**
     (`fordead/config.py:154-156`) ;
  6. compteur d'anomalies borné à [0, 3], statut confirmé à 3, retour à 0 quand le compteur retombe
     (`definitive_anomaly = False`) ; sol nu même mécanique mais **définitif**
     (`definitive_stop = True`, `fordead/config.py:158-160`) ; `CONSECUTIVE_DETECTIONS` ;
     `ANOMALY_INDEX` (`fordead/workflow.py:874-1075`, `:1231-1451`) ;
  7. sorties : `write = ["ALL"]` par défaut (`fordead/config.py:424`), un GeoTIFF par couche et par
     date (2 507 fichiers sur Couchey, étude § 2.2).
- **Mesure de référence** (étude § 2.2-2.3, Couchey zone 63, 155 916 px, 187 dates) : fit + predict
  234 s dont 3,1 s de calcul nu ; 70 % dans trois boucles date par date ; téléchargement ≈ 17,6 h.
  **Non re-mesurée ici** (aucun run lancé, hors mission).

## 4. Le vrai verrou : la fidélité à FORDEAD 2.1.1

Une réécriture est une **œuvre dérivée** (§ 11) ; la valeur du portage tient à ce qu'il reste
**équivalent au Python validé par l'ONF/DSF** (ADR-013 G5). Les six pièges de l'étude (§ 4) sont
**re-vérifiés** (le 1 est corrigé, trois autres sont ajoutés : 7 à 9) ci-dessous dans fordead 2.1.1 et dans `R/fordead_*.R`. Chacun a un cas de test (§ 8,
« T-piège-n »), à écrire **par le testeur sans lire le portage**.

| # | Piège | Vérification (2026-12-04) | Cas de test |
|---|---|---|---|
| 1 | **Premier pas du compteur** : `flag.fillna(0)` non affecté | **Corrigé : l'étude se trompait sur l'effet.** `fordead/workflow.py:1294-1296` : `else: flag.fillna(0); count = flag` ; l'expression est bien jetée (`fillna` de xarray ne modifie pas en place), le NaN subsiste. Mais il est ensuite **annulé par le bornage** `count = count.where(count >= 0, 0)` (`:1300`, sous `if Nmax is not None`, `:1298`) : `NaN >= 0` est faux, donc 0. `Nmax` vaut 3 par défaut (`:1236`) et l'appel `:934-941` ne le met pas à None. Sortie de fordead à la première date : compteur **0** et statut 0 (`status = count == Nmax`, `:1343-1344`). Le piège est **sans effet** tant que `Nmax` n'est pas None ; il ne devient réel que si le portage rend `Nmax` optionnel | Série synthétique de 4 pixels dont un masqué à la 1ʳᵉ date suivie : compteur **0** et statut 0 à cette date (pas NaN), puis comportement normal ; comparaison à fordead sur les 4 pixels |
| 2 | **Formule de l'indice de stress** : le code diffère de la docstring | **Confirmé.** Code : `(ci_prev * (n - 1) + diff * 2) / (n + 1)` (`fordead/workflow.py:1439`) ; docstring : `(ci_prev x n + diff x 2) / (n + 1)` (`:1406-1408`) ; plancher à 0. **Porter le code**, pas la docstring | 6 anomalies consécutives à écarts connus : `ANOMALY_INDEX` égal à fordead à 1e-5 près et **différent** de la formule de la docstring (le test échoue si le portage suit la docstring) |
| 3 | **Relecture en float32** des couches écrites | **Confirmé, avec une nuance que l'étude ne disait pas.** La relecture n'a lieu **que si la couche est écrite** (`if write[n_layer]: … n = self.ds[n_layer].sel(time=t)`, `fordead/workflow.py:1042-1051` ; idem `ci`, `:1060-1069`) ; sinon la valeur reste en mémoire (`else: … .loc[…] = n`). Types d'écriture (`fordead/config.py:338-340`) : `n` (compteur) est relu en **uint8**, seul `ci` (`ANOMALY_INDEX`) l'est en **float32**. Avec `write = ["ALL"]` (défaut, `:424`) la récursion de `ci` tourne donc en float32 : **le comportement de référence dépend de `write`** | Série de 157 dates, référence en `write = ["ALL"]` : le portage arrondit en float32 à chaque pas ⇒ écart ≤ 1e-5 ; le même portage **sans** arrondi est mesuré et son écart publié (décision Q6, § 13 : float32 reproduit) |
| 4 | **Rééchantillonnage** 20 m → 10 m et accrochage de grille | **Confirmé.** `stackstac.stack`, `snap_bounds=True`, `xy_coords="center"`, `resampling=nearest` (`simplestac/utils.py:153-207`). **Nuance :** nemeton donne à fordead des COG **locaux** déjà dans le cache S2 ; l'écart éventuel vient de la lecture stackstac/rasterio de ces COG, pas de THEIA. À mesurer, non établi | Étape 1 du § 8 : bandes lues par le portage contre `to_xarray` de fordead sur la référence, pixel à pixel, par bande ; test synthétique sur un COG 20 m décalé d'un demi-pixel |
| 5 | **Seuils en réflectance brute** (B02 > 700, B05 > 700) | **Confirmé.** `fordead/config.py:17-24` ; ils supposent le `-1000` BOA retiré **à la lecture** : offset déclaré dans l'asset STAC (`R/fordead_stac.R:336-345`) et appliqué par stackstac ; le cache garde les comptes bruts. **Le natif devra appliquer l'offset à sa propre lecture** ; sans lui les masques basculent | Scène synthétique avec décalage (+1000) lue avec et sans offset appliqué : masque identique à fordead seulement avec l'offset |
| 6 | **Seuil de pixels modélisés** et égalités strictes | **Confirmé.** `Nmin = 10`, contrainte `gt=5` (`fordead/config.py:88`) ; `Nmin = max(Nmin, 5)` puis `M.sum(axis=0) >= Nmin` (`fordead/modeling.py:359-361`) ; `DEVIATION > threshold` strict (`fordead/config.py:154-156`) ; `B02 > 700`, `B02 <= 0` | Pixels à 9, 10, 11 dates valides ; `DEVIATION` = 0.16 exactement (non signalé) et 0.1600001 (signalé) ; B02 = 700 (non masqué) et 701 |

**Pièges supplémentaires relevés en relisant le code** (à confier aussi au testeur) :

- **7.** Compteur : bornage à [0, `Nmax`] (`fordead/workflow.py:1298-1301`) ; le statut du sol nu
  est **définitif**, celui des anomalies ne l'est pas : un test par régime.
- **8.** Date masquée : `CONSECUTIVE_DETECTIONS` garde la valeur précédente
  (`fordead/workflow.py:1383-1386`, `n = n.where(~mask, n_prev)`) et `ANOMALY_INDEX` aussi
  (`:1445-1451`) : test d'un pixel masqué au milieu d'une série de confirmations.
- **9.** **`nmax_anomaly` et `nmax_stop` ne sont jamais lus** : déclarés à 3
  (`fordead/config.py:157,159`), ils ne figurent nulle part ailleurs dans le paquet (recherche de
  `Nmax` : seul `compute_count` / `compute_status` en ont un, défaut 3, `workflow.py:1236,1308`). Le
  site d'appel `workflow.py:715` passe `*kwargs` (un seul astérisque) au lieu de `**kwargs`, et
  l'appel `:934-941` transmet `**kwargs` qui ne contient pas `Nmax`. `Nmax` reste donc à 3 **quoi que
  dise la configuration**. Le portage doit reproduire ce comportement (3 fixe) **ou le signaler** à
  l'utilisateur qui changerait ces paramètres (choix à documenter, non tranché ici). Test : une
  configuration à `nmax_anomaly = 5` donne les mêmes couches que la valeur 3. À noter que nemeton ne
  rend configurable que `threshold_anomaly` (`R/fordead_stac.R:158`), pas les `nmax_*`.

## 5. Ce que la spec propose

Un **moteur natif** de FORDEAD, choisi par un argument de `run_fordead_dieback()` :

```r
run_fordead_dieback(..., moteur = c("python", "natif"))
```

`moteur = "python"` reste le moteur par défaut tant que le critère du § 7 n'est pas tenu ; dès qu'il
l'est, le natif devient le défaut (décision Q4, § 10 bis). Le nom affiché du moteur natif est « **portage de FORDEAD 2.1.1** », jamais « FORDEAD »
seul (étude § 3 ; décision Q3, § 13).

**Périmètre** : **option (b), le cœur par pixel en Rust** (décision Q1, § 13), repli R pur
(ADR 0003), lecture et rééchantillonnage en R par blocs. Les options de l'étude sont comparées au
§ 10 ; l'option (a), qui ajoutait la lecture et l'écriture en Rust, est écartée.

### 5.1 Chaîne du moteur natif (option b)

1. **Ingestion et cache S2 : inchangés** (`R/sentinel2_cache.R:67`, correction BOA incluse).
2. **Lecture** : bandes B02, B04, B05, B8A, B11, B12 de chaque date lues du cache par `terra`,
   **par bloc de lignes** (jamais toute la pile en mémoire), sur la grille de la zone ; règle de
   rééchantillonnage et d'accrochage de stackstac à reproduire (piège 4) : point de risque principal.
3. **CRSWIR et masques** : formules du § 3, en R vectorisé ou en Rust. `rust_cr_swir`
   (`src/rust/src/lib.rs:28`) **n'est pas réutilisable** : constantes 865 / 1610 / 2190 et
   dénominateur nul remplacé par 1 (`lib.rs:19-21`), contre 864 / 1610,4 / 2185,7
   (`fordead/preprocess.py:12`, relu) ; une **fonction distincte** est à
   écrire.
4. **Noyau par pixel en Rust** (repli R pur identique, ADR 0003) : apprentissage à 5 termes,
   prédiction, écart, drapeau, compteurs et statuts (anomalie, sol nu), détections consécutives,
   indice de stress. Entrée : séries par pixel ; sortie : les couches que lit nemeton.
5. **Sorties** : seulement les couches que lit `R/fordead_outputs.R` (`ANOMALY_CONFIRMED`,
   `CONSECUTIVE_DETECTIONS`, `STOP_CONFIRMED`, `ANOMALY_INDEX`, modèle, `CRSWIR` + masque pour le
   bundle ; étude § 4 option c), au **même format** que fordead, pour que le post-traitement R
   (`.fordead_2x_status_to_classes`, `terra::patches`) et le bundle de diagnostic restent
   inchangés. `.compute_first_dieback_date` appelle `fordead.utils.backward_start` en Python
   (`R/fordead_outputs.R:93`, d'après l'étude) : **à porter aussi**, sinon Python reste nécessaire.
6. **`run_meta.json`** porte `moteur = "natif"` et la mention « portage de FORDEAD 2.1.1 ».

### 5.2 Ce qui va en Rust (ADR 0003 : repli R pur obligatoire)

- Boucles date par date (compteur, statut, détections consécutives, indice de stress) : 70 % du
  temps de fit + predict d'après l'étude, mais ce temps vient de dask et des écritures, pas du
  calcul : le gain vient de la structure « un pixel, toute sa série en mémoire », qu'un R vectorisé
  atteindrait aussi. Rust apporte la maîtrise de la mémoire et la répétabilité numérique
  (piège 3). Le gain est mesuré à l'étape 5 du § 8, pas promis.
- Résolution des équations normales 5×5 par pixel.
- Le repli R donne des résultats **identiques** (test sur échantillon), seulement plus lent.

### 5.3 Ce qui ne bouge pas

Ingestion S2 et cache, correction BOA, `.fordead_2x_status_to_classes`, grappes (`min_pixels = 5`),
centroïdes, `.insert_health_alerts` (`R/fordead_postprocess.R:328`), bundle de diagnostic, garde-fous
G1-G5, zone de validité (`R/fordead_validity.R`, `inst/extdata/fordead_validity_zones.geojson`),
voie `moteur = "python"` (qui reste disponible, y compris après la bascule du défaut, § 10 bis).

## 6. Mesures attendues (à vérifier, non établies pour le natif)

| | FORDEAD Python | Cible natif |
|---|---|---|
| fit + predict, Couchey (155 916 px, 187 dates) | 234 s (étude § 2.2, un seul run) | **à mesurer** ; l'étude estime 10-20 s (option a) sans le démontrer |
| fit + predict, Jura 31TGM (470 596 px, 110 dates : 67 apprentissage, 43 suivi), `write = ALL` | fit + predict **234 s** (fit 85 s, predict 149 s ; durée totale 243 s, `4:03,29`), pic **1,5 Go** (`1 566 732 ko`), 939 GeoTIFF, 185 Mo | **à mesurer** |
| même zone, seules les couches utiles (`ANOMALY_CONFIRMED`, `CONSECUTIVE_DETECTIONS`, `STOP_CONFIRMED`, `ANOMALY_INDEX`) | fit + predict **252 s** (fit 83 s, predict 169 s ; durée totale 264 s, `4:23,85`), pic **2,8 Go** (`2 780 892 ko`), 174 GeoTIFF, 11 Mo | **à mesurer** |
| Pic mémoire (amont) | commentaire « plus de 40 Go sans blocs, 4-6 Go avec » (`fordead/workflow.py:579-584`) | quelques centaines de Mo, indépendant du nombre de dates à bloc fixé (objectif chiffré : à fixer, point ouvert) |
| Dépendances | Python, reticulate, 117 paquets figés (`inst/python/requirements.txt`, lignes utiles) | aucune hors nemeton (Rust optionnel) |

**Mesure à l'échelle** (non versionnée, de l'orchestrateur :
`~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser/`, fichiers `fd_686_all.log`,
`fd_686_utile.log`, `*.time`) : sur 470 596 px, fordead 2.1.1 prend 234 s (fit + predict ; 243 s au total) avec
`write = ALL`, et **252 s (264 s au total) avec les seules couches utiles** : restreindre l'écriture
(option (c) de l'étude) **n'accélère pas** et fait monter le pic de 1,5 à 2,8 Go. L'explication
(graphe dask accumulé, que l'étude redoutait au § 4 c) est une **hypothèse, non mesurée**. **Extrapolations linéaires, marquées comme telles et non mesurées** : 234 s pour 470 596 px
donnent ≈ 0,5 ms par pixel (110 dates) ; à titre d'ordre de grandeur, 10 000 ha (1 000 000 px à
10 m) seraient de l'ordre de **500 s** et 100 000 ha de l'ordre de **1,4 h**, si le temps croît
linéairement avec les pixels (et avec les dates : ×1,7 à 187 dates). Le pic mémoire suivrait aussi
le nombre de pixels. C'est le motif de Pascal pour (b) : le plus efficace sur grandes surfaces.

Le temps de calcul **n'est pas l'objectif** en soi (l'étude : le téléchargement domine, 17,6 h à
Couchey) ; les objectifs sont de retirer Python et de borner la mémoire.

## 7. Critère d'équivalence (seuils tranchés par Pascal le 2026-12-04, décision Q2)

**Référence** : fordead 2.1.1 (commit `03bb51fe`), **même** cache de bandes, `write = ["ALL"]`.
Comparaison couche par couche et date par date :

| Mesure | Seuil retenu (étude, § « Validation commune », repris tel quel) |
|---|---|
| Couches entières (masques, compteurs, statuts, `CONSECUTIVE_DETECTIONS`, classes 0-4) | **égalité exacte sur 100 % des pixels** |
| Couches réelles (coefficients, `PREDICTION`, `DEVIATION`, `ANOMALY_INDEX`) | `\|Δ\| ≤ 1e-5` en float32 |
| Drapeaux | écart toléré **seulement** si `\|DEVIATION − 0.16\| < 1e-5`, compté et publié |
| Alertes de bout en bout | même nombre de grappes, centroïdes à moins d'un demi-pixel, même `trigger_date` |

Contrôle **étape par étape** (comme 074) : bandes lues, puis CRSWIR et masques, puis modèle, puis
couches de suivi, puis classes, puis alertes ; un écart se localise à l'étape qui le crée. Ces
seuils mesurent une **fidélité à fordead**, pas une justesse terrain. Les tests sont écrits par un
testeur qui ne lit pas le portage, sur la base de test (`NEMETON_DB_URL_TEST`), **jamais** la
production.

## 8. Étapes et estimation

| # | Étape | Sortie vérifiable | Estimation (sans source) |
|---|---|---|---|
| 0 | **Décrire et figer la référence du Jura** (§ 9) : inventaire, empreinte des fichiers, écart de configuration avec la chaîne de nemeton | note dans `specs/075-…/` ; dossier inchangé, en lecture seule | 0,5 j |
| 1 | Lecture et rééchantillonnage contre `to_xarray` (pièges 4, 5) | écart par bande | 1 j |
| 2 | CRSWIR + masques (pièges 5, 6) | égalité exacte des masques | 0,5 j |
| 3 | Noyau par pixel, **repli R d'abord**, puis Rust (pièges 1, 2, 3, 6, 7, 8, 9) | seuils du § 7 sur la référence ; Rust = repli R | 2 à 3 j |
| 4 | `.compute_first_dieback_date` natif + sorties minimales | classes 0-4 identiques | 0,5 à 1 j |
| 5 | `moteur = "natif"` dans `run_fordead_dieback()`, lecture par blocs, mesure durée / mémoire | rapport du § 6 | 1 à 2 j |
| 6 | Run nemeton, moteur `python` puis `natif`, sur la zone du Jura (niveau (iv), § 9), et rapport d'équivalence | `specs/075-…/equivalence.md` | 1 j |

Total indicatif : **6 à 9 jours** pour (b). L'étude chiffrait 1 500-2 500 lignes de Rust pour (a)
contre 400-600 pour (b). Estimation **sans** code lu pour la partie lecture. Si l'étape 1 ou 3 ne
passe pas les seuils, on s'arrête et on en rend compte, comme en 074.

**Écart avec l'étude.** L'étude (§ 5, ligne « Coût ») jugeait ce travail « environ 4 min gagnées par
zone, contre des **semaines** de travail et de validation » ; la présente estimation est de 6 à 9
jours de code. L'écart tient à ce que 074 a déjà fourni la chaîne Rust, la CI et le gabarit
d'équivalence, et à ce que l'estimation ne compte pas la **validation** (run nemeton sur le Jura, rapport, éventuelle reprise après un seuil manqué) ni la maintenance : c'est dans ces
postes que les « semaines » de l'étude se retrouveraient. Aucune des deux estimations n'est mesurée.

## 9. Références (l'oracle de Couchey a disparu ; décision Q5)

Couchey **n'est pas refait**. Quatre niveaux de référence :

1. **(iii) Zone synthétique** en test unitaire, **un cas par piège** (§ 4, pièges 1 à 9).
2. **(ii) Référence du Jura** : figée en lecture seule dans
   `~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser/` (tuile 31TGM, autour
   de 46,55 N 6,08 E, département 39, présent dans `inst/extdata/fordead_validity_zones.geojson`) :
   bandes d'entrée `data_31TGM_1372/`, 14 couches de sortie `fd_686_all/` (`ANOMALY_CONFIRMED`,
   `ANOMALY_COUNT`, `ANOMALY_FLAG`, `ANOMALY_INDEX`, `CLOUD_SHADOW_MASK`, `CONSECUTIVE_DETECTIONS`,
   `CRSWIR`, `DEVIATION`, `INVALID_INDEX_MASK`, `INVALID_PIXEL_MASK`, `PREDICTION`, `STOP_CONFIRMED`,
   `STOP_COUNT`, `STOP_MASK`), scripts dans `scripts/`. Elle a été produite **par les scripts de
   l'étude et non par la chaîne de nemeton** : elle prouve le **calcul** couche par couche, pas la
   lecture de nemeton. Aucune écriture dans ce dossier.
3. **(iv) Un run nemeton sur la même zone**, moteur `python` puis `natif`, pour comparer la lecture
   et les alertes de bout en bout (sur la base de test, dans un cgroup plafonné
   `run_memory_capped()`, `R/isolate.R`).
4. Les seuils du § 7 s'appliquent à (ii) et (iv).

**Comment la référence du Jura a été faite** (lecture de `scripts/run_fordead.py`,
`scripts/fetch_window.py` et `scripts/common.py`, le 2026-12-04) :

| Point | Référence du Jura | Chaîne de nemeton | Différence |
|---|---|---|---|
| Source des scènes | Planetary Computer, `sentinel-2-l2a`, tuile `s2:mgrs_tile = 31TGM`, `eo:cloud_cover` < 20 % (argument de `fetch_window.py`, `fetch_1372.time`), une scène par date (baseline la plus récente) (`common.py`) | cache S2 de nemeton, ingestion par `ingest_s2_raw_bands_to_cache()` (`R/sentinel2_cache.R:67`) | **oui** (source) |
| Lecture | `fetch_window.py` : fenêtre carrée de 1 372 px de 10 m, lue en `/vsicurl/` par bande et par scène via rasterio, **alignée sur la grille 20 m** ; un GeoTIFF par bande, bandes 20 m gardées à 20 m | `.s2_vsi_path()` (`R/monitoring.R:1182`), cache par scène | à comparer (alignement des fenêtres, étape 1) |
| Décalage BOA | `-1000` posé en `raster:bands.offset` des assets STAC **si la baseline est ≥ 04.00** ; `scale = 1`, `nodata = 0` imposés (`run_fordead.py`) | `boa_offset` par scène (`.s2_boa_offset()`), posé sur l'asset par `set_boa_offset` (`R/fordead_stac.R:318-345`) | même mécanisme ; règle de décision de la baseline **à comparer** |
| Configuration fordead | `CRSWIR`, apprentissage 2017-01-01 → 2018-12-31, suivi 2019-01-01 → 2019-12-31, `threshold = 0.16`, le reste par défaut | `.build_fordead_config()` (`R/fordead_stac.R:155`) : dates et seuil seulement | à vérifier champ par champ |
| Emprise | la fenêtre de 1 372 px est **rognée aux 686 px du centre** (boîte centrée sur 46,55 N 6,08 E, passée comme `geometry` à fordead, `run_fordead.py`) | AOI de la zone | oui |
| Écriture | `write = ALL` (14 couches) ou 4 couches utiles | défaut fordead (`ALL`) | — |

Ces différences sont à mesurer au niveau (iv) ; aucune n'est tranchée ici.

## 10. Options de périmètre (reprises de l'étude, chiffres non rafraîchis ; (b) retenue)

| | (a) tout FORDEAD en Rust | (b) cœur par pixel en Rust |
|---|---|---|
| Rust | 1 500-2 500 lignes + crate `gdal` (libgdal liée) | 400-600 lignes, sans GDAL côté Rust |
| R | ~300 lignes de colle | ~300 lignes (lecture, masques, colle) |
| Précédent dans le dépôt | aucun (074 n'utilise pas `gdal`) | oui : même découpage que 074 |
| Risque principal | piège 4 (lecture) + CRAN (crates à vendre) | piège 4 déplacé vers `terra::resample` |
| Maintenance | un fork complet | un noyau d'environ 150 lignes de mathématiques |

**Décision (Q1) : (b)**, le cœur par pixel en Rust. Motif de Pascal : le plus efficace sur grandes
surfaces (§ 6). S'y ajoutent le précédent 074 et l'ADR 0003, l'absence de la crate `gdal` dans le
dépôt et le fait que le noyau est la seule partie sans équivalent R/terra fidèle. Options écartées :
(a) tout en Rust (plus de 2 000 lignes, crate `gdal`) ; (c) garder Python allégé (sans gain
mesuré, § 6) ; (d) ne rien faire.

### 10.1 Ce que concluait l'étude, en entier

Crible FRANCE de l'étude (§ 5, « proposé ; prêts à payer ? est pour Pascal ») :

| Lettre | (a) tout Rust | (b) cœur Rust | (c) alléger Python | (d) rien |
|---|---|---|---|---|
| **F**rugale | **non** : 2 000 lignes et une chaîne nouvelle | **non** : 500 lignes et une chaîne nouvelle | oui : une config et la lecture fenêtrée | oui |
| **R**esponsable | nemeton porte seul un fork de l'INRAE | idem, à moindre échelle | l'INRAE garde l'algorithme | inchangé |
| **A**nticiper | divergence silencieuse avec l'amont ; validation ONF/DSF perdue | idem | une montée de version reste un changement de pin | OOM contenus, pas supprimés |
| **N**ovateur | oui | oui | oui | — |
| **C**oût | **dépense inutile : oui** — « environ 4 min gagnées par zone, contre des semaines de travail et de validation » | **oui**, en plus petit | non | — |
| **É**cologique | rien de l'amont réutilisé | l'algorithme seulement | tout l'amont, ~2 000 fichiers en moins par run | tout |

**Recommandation de l'étude (§ 6)** : « Ne pas recoder FORDEAD en Rust aujourd'hui, ni en entier (a)
ni en partie (b). » Retenir **(c)** : 1. finir la lecture fenêtrée (livrée depuis, PR #692) ;
2. une mission « couches écrites » mesurée avant et après ; 3. garder le répertoire de travail
FORDEAD entre deux runs. **Conditions de réouverture de (b)** : un run mesuré sur au moins 10 000 ha,
cache plein, où le calcul dépasse 30 min **après** (c), ou des OOM qui reviennent malgré
`run_memory_capped`.

**Cette spec s'écarte de cette recommandation sur décision de Pascal (portage demandé le 2026-12-02 ; option (b) retenue le 2026-12-04, Q1 : « ce qu'il y a de plus efficace »)** : aucune des
conditions de réouverture n'est établie dans cette spec, et les critères « Frugale » et « Coût »
restent défavorables à (a) et (b) ; la demande est donc une décision de valeur (retirer Python,
maîtriser la mémoire), pas un résultat de mesure. La mesure à l'échelle du Jura (§ 6) a depuis montré que (c) n'accélère pas (§ 14).

## 10 bis. Bascule (décision Q4 : B directement)

**Décision de Pascal :**

1. Dès que le critère du § 7 est tenu, le natif devient le moteur **par défaut**, sans période en
   option et sans nouvelle décision.
2. `moteur = "python"` reste disponible.
3. Le **retrait de Python** (phase C) est une **décision de Pascal**, prise séparément.

L'application reçoit un brief (`specs/075-…/brief-nemetonshiny.md`, jamais d'édition de
`nemetonshiny`). Si la mesure montre que le seuil 1e-5 ne tient pas, on revient à Pascal avec les
chiffres avant de toucher au seuil (décision Q2).

**Fait (mission 156, 2026-12-05).** Essai nemeton sur le Jura, deux fois : classes, dates et 91 alertes identiques
(`equivalence.md`, rapport (iv)). Le défaut est désormais `moteur = c("natif", "python")` ; `moteur = "python"` reste disponible,
sans avertissement de dépréciation ; nom affiché « portage de FORDEAD 2.1.1 ». Le natif est plus lent de bout en bout à
cache plein sur cette zone (182 s contre 148 s), plus bas en mémoire ; la cause n'est pas mesurée.

*Proposition à soumettre à Pascal au moment du retrait, **hors décision** :* retirer
`R/fordead_python.R`, `inst/python/requirements.txt` et le virtualenv au premier terme atteint entre
3 mois de dépréciation (spec 057 § 8) et l'absence d'appelant dans `nemetonshiny` et
`nemetonclaude` ; rupture annoncée en tête de NEWS ; ne pas retirer tant que la validation ONF/DSF
(G5) n'est pas rattachée au natif.

## 11. Licence (étude § 3, re-vérifiée)

- `fordead` 2.1.1 : **GPLv3+** (`fordead-2.1.1.dist-info/METADATA:6,16`, selon l'étude). `nemeton` :
  GPL-3 (`DESCRIPTION` ; crate `GPL-3.0-only`, `src/rust/Cargo.toml`). **Compatible sans changement
  de licence.** À noter : l'étiquette `only` de la crate est plus restrictive que « GPLv3 ou
  ultérieure » de l'amont ; permis, mais à garder en tête.
- **`simplestac` 1.2.5 : GPLv3** d'après `METADATA:6` et le badge `:31` ; **aucun fichier LICENSE**
  dans `simplestac-1.2.5.dist-info/` (vérifié le 2026-12-04 : `INSTALLER METADATA RECORD WHEEL
  direct_url.json top_level.txt`). **À confirmer** sur la forge INRAE avant tout portage de code de
  `simplestac` ; l'option (b) n'en porte pas, seul le comportement de lecture est reproduit.
- **Obligations** (GPL-3, §§ 4-5) : garder les mentions de copyright INRAE (Florian de Boissieu,
  Elodie Fernandez, Raphaël Dutrieux, Kenji Ose, Jean-Baptiste Féret, `METADATA:5` d'après l'étude) ;
  **marquer les fichiers modifiés avec une date** ; citer la **version et le commit d'origine**
  (v2.1.1, `03bb51fe`) dans chaque fichier porté et dans `inst/COPYRIGHTS` ou `Authors@R` (rôle
  `cph`) ; citer la publication de la méthode (Dutrieux et al. 2021, **à vérifier**).
- **Nom** : « portage de FORDEAD 2.1.1 », pas « FORDEAD » (décision Q3).

## 12. Risques (repris de l'étude, mis à jour)

- **Divergence silencieuse** avec l'amont quand fordead évolue (2.1.1 aujourd'hui) : épingler la
  version de référence et rejouer le § 7 à chaque montée.
- **Perte du rattachement à la validation ONF/DSF 2024** (ADR-013 G5) : décision Q3.
- **Piège 4** (lecture) : source d'écart la plus probable ; mesuré à l'étape 1.
- **Piège 3** : la référence dépend de `write` ; le portage doit dire laquelle il reproduit.
- **Fork à maintenir, une seule personne pour du Rust dans un paquet R** ; rustc 1.75 sur le poste.
- **Référence produite hors chaîne de nemeton** (§ 9) : elle prouve le calcul, pas la lecture ; les écarts de lecture ne se voient qu'au niveau (iv).
- C'est l'option D qu'ADR-013 avait **rejetée** (« Fork de FORDEAD avec ré-implémentation R
  native », `ADR-013_Suivi_sanitaire_FORDEAD.md:162-166`) pour : « maintenance lourde, divergence
  inévitable du upstream, redéveloppement de xarray/dask en R » ; verdict : « rejeté (rapport
  coût/bénéfice catastrophique) ». Ces trois motifs restent valables pour (a) ; pour (b) le
  troisième tombe (xarray/dask ne sont pas refaits, seul le noyau l'est), les deux premiers
  subsistent. L'ADR 0005 de nemetonplateforme (`docs/adr/0005-fordead-moteur-natif.md`, acceptée par
  Pascal le 2026-12-04) amende cette option D, comme l'ADR 0004 l'a fait pour RECONFORT.

## 13. Décisions de Pascal (2026-12-04)

Les six questions de la version précédente de cette spec sont tranchées. Options écartées, pour
l'histoire.

1. **Q1, périmètre : (b), le cœur par pixel en Rust** (repli R pur, ADR 0003), lecture et
   rééchantillonnage en R par blocs. Motif : le plus efficace sur grandes surfaces (§ 6). *Écartées :*
   (a) tout le moteur en Rust ; (c) Python allégé ; (d) rien.
2. **Q2, seuils : tels quels** (§ 7) : entiers 100 %, réels `|Δ| ≤ 1e-5`, drapeaux à ±1e-5 du seuil
   comptés et publiés, mêmes alertes. Si la mesure montre que 1e-5 ne tient pas, retour à Pascal,
   chiffres à l'appui, **avant** de toucher au seuil. *Écartées :* réels à 1e-4 ; durcir en float64.
3. **Q3, nom et validation : oui.** Libellé « portage de FORDEAD 2.1.1 » ; la validation ONF/DSF
   (ADR-013 G5) reste rattachée à `moteur = "python"` ; le natif n'en hérite qu'après le critère
   tenu sur une zone de la zone de validité ; l'option D de l'ADR-013 est amendée par l'ADR 0005 de
   nemetonplateforme (`docs/adr/0005-fordead-moteur-natif.md`, acceptée par Pascal le 2026-12-04).
4. **Q4, bascule : B directement** (§ 10 bis) : natif par défaut dès le critère tenu ; `python`
   disponible ; retrait de Python = décision de Pascal. *Écartée :* période en option (phases A puis
   B de la spec 074).
5. **Q5, références** (§ 9) : (iii) zone synthétique, un cas par piège ; (ii) référence du Jura
   figée ; (iv) run nemeton sur la même zone, `python` puis `natif`. Couchey n'est pas refait.
   *Écartées :* refaire Couchey ; une autre zone de la zone de validité.
6. **Q6, précision : (a)**, reproduire la relecture float32 de `ANOMALY_INDEX` (et uint8 des
   compteurs) comme fordead avec `write = ["ALL"]` (piège 3). *Écartée :* calcul en mémoire en
   float64.

## 14. Hors périmètre

- Tout code R, Rust ou test (cette spec est du texte) ; tout lancement de FORDEAD.
- L'ADR (rédigé par l'orchestrateur dans `nemetonplateforme`).
- Le levier (c) de l'étude (restriction de `write`, répertoire de travail conservé ; la lecture
  fenêtrée est déjà livrée, PR #692) : écarté comme voie
  d'accélération (252 s contre 234 s en fit + predict sur le Jura, § 6) ; la conservation du répertoire de travail
  pour les mises à jour n'est pas exclue.
- Garde-fous G1-G5, indicateur R5, fusion FAST/FORDEAD/RECONFORT (spec 008, spec 021).

## 15. Test du successeur

Un successeur sans Python installe nemeton, lance `run_fordead_dieback(moteur = "natif")` sur la
zone de référence et retrouve le rapport d'équivalence du § 7 ; il lit ici pourquoi la conclusion
« pas de Rust » de l'étude a été dépassée (demande de Pascal du 2026-12-02, option (b) retenue le 2026-12-04), quels pièges de
fidélité ont été tenus et ce qui reste rattaché à la validation ONF/DSF.
