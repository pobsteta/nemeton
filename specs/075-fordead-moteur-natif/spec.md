# Spec 075 — FORDEAD sans Python : moteur natif (R + Rust)

- **Date :** 2026-12-04
- **Statut :** **brouillon, à valider par Pascal (porte n° 1)** avant toute mission de code.
  Rien n'est tranché ici : les décisions sont listées au § 13 « À trancher par Pascal ».
- **Demandée par :** Pascal, le 2026-12-02 (portage natif de FORDEAD en R + Rust, « en commençant
  par spec + ADR »), relancée le 2026-12-04 (« Continue avec le portage natif de FORDEAD »).
- **Décision liée :** ADR à rédiger par l'orchestrateur dans `nemetonplateforme/docs/adr/` à partir
  de cette spec (hors de ce dépôt). ADR 0003 (noyau Rust dans nemeton, repli R pur obligatoire) ;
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
écritures. **Pascal a demandé le portage le 2026-12-02** : cette spec le dit en clair et ne
re-plaide pas l'étude. Elle en reprend les **coûts et risques** (§ 12) et met à jour les points
suivants.

| Point de l'étude | État au 2026-12-04 | Source |
|---|---|---|
| « nemeton n'a aujourd'hui **aucun code compilé** (pas de `src/`) » | **Périmé.** `src/rust/` existe : crate `nemeton`, `extendr-api = '0.9'`, `rust-version = '1.65'`, licence `GPL-3.0-only` ; fonctions `rust_cr_swir`, `rust_cr_re`, `rust_gapfill_lineaire`, `rust_sharkrf_votes`, `rust_version` ; repli R pur par `src/Makevars.norust` | `src/rust/Cargo.toml`, `src/rust/src/lib.rs:28,56,79,88,106` (lignes des `fn`), `src/Makevars.norust` |
| « il faudrait `cargo` et `rustc` en CI » ; rustc 1.75 du poste « à confronter à extendr » | **Résolu pour la CI** : les 3 jobs compilent `src/rust/` si `cargo` existe, sinon le paquet s'installe sans Rust. Le poste a toujours `rustc 1.75.0` (déc. 2023) ; la crate déclare `rust-version = '1.65'` et compile donc sur ce poste | `.github/workflows/r.yml:95-101,249-255,375-381`, `DESCRIPTION:22`, `rustc --version` |
| Lecture des COG et rééchantillonnage : « crate `gdal`, donc libgdal liée » | **Écarté par le précédent 074** : le rééchantillonnage reste à `terra`/GDAL côté R, Rust ne reçoit que des vecteurs (aucune crate `gdal`) | `R/reconfort_natif_bandes.R:22-33` ; `src/rust/Cargo.toml` (seule dépendance : `extendr-api`) |
| Oracle de Couchey zone 63 « déjà sur disque » (`cache/layers/fordead/output_zone_63/`) | **Faux aujourd'hui** : le dossier `cache/layers/fordead/` n'existe plus dans le projet `20261008_212542_uywc` (vérifié le 2026-12-04 : `cache/layers/` liste `aef`, `bdforet.gpkg`, `dem.tif`, `fast_alert*`… sans `fordead`). **Il faut refaire une référence** (§ 9) | `ls ~/.local/share/nemeton/projects/20261008_212542_uywc/cache/layers/` |
| Lecture fenêtrée des bandes S2 (« mission 044 » dans l'étude) | **Livrée** : `.s2_vsi_path()` ouvre une URL http(s) en `/vsicurl/` (lecture par plages d'octets, donc par fenêtre ; commentaire « ~150 s contre ~3 s pour 86 x 86 px »), fusionnée par la PR nemeton #692 (`972a9059c`), publiée dans la release 2026.11.45. Le numéro « 044 » vient d'une copie locale non versionnée de nemetonplateforme : la référence est la PR #692. `/vsicurl/` apparaît aussi en `R/climat_cercle.R:296`, `R/lai_prosail.R:134`, `R/datasources.R:28`. Le levier le plus rentable de l'étude (le téléchargement) est donc déjà acquis | `R/monitoring.R:1182-1194` (`/vsicurl/` en `:1190`) |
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
  B11, B12` (`R/fordead_pipeline.R:24`). L'ingestion corrige le décalage BOA `-1000`
  (`R/sentinel2.R:552`, `R/pixel-map.R:75` `read_s2_band_raster(harmonize = TRUE)`). La collection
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
| 3 | **Relecture en float32** des couches écrites | **Confirmé, avec une nuance que l'étude ne disait pas.** La relecture n'a lieu **que si la couche est écrite** (`if write[n_layer]: … n = self.ds[n_layer].sel(time=t)`, `fordead/workflow.py:1042-1051` ; idem `ci`, `:1060-1069`) ; sinon la valeur reste en mémoire (`else: … .loc[…] = n`). Types d'écriture (`fordead/config.py:335-338`) : `n` (compteur) est relu en **uint8**, seul `ci` (`ANOMALY_INDEX`) l'est en **float32**. Avec `write = ["ALL"]` (défaut, `:424`) la récursion de `ci` tourne donc en float32 : **le comportement de référence dépend de `write`** | Série de 157 dates, référence en `write = ["ALL"]` : le portage arrondit en float32 à chaque pas ⇒ écart ≤ 1e-5 ; le même portage **sans** arrondi est mesuré et son écart publié (décide la question 7, § 13) |
| 4 | **Rééchantillonnage** 20 m → 10 m et accrochage de grille | **Confirmé.** `stackstac.stack`, `snap_bounds=True`, `xy_coords="center"`, `resampling=nearest` (`simplestac/utils.py:153-207`). **Nuance :** nemeton donne à fordead des COG **locaux** déjà dans le cache S2 ; l'écart éventuel vient de la lecture stackstac/rasterio de ces COG, pas de THEIA. À mesurer, non établi | Étape 1 du § 8 : bandes lues par le portage contre `to_xarray` de fordead sur la référence, pixel à pixel, par bande ; test synthétique sur un COG 20 m décalé d'un demi-pixel |
| 5 | **Seuils en réflectance brute** (B02 > 700, B05 > 700) | **Confirmé.** `fordead/config.py:17-24` ; ils supposent le `-1000` BOA retiré à l'ingestion (`R/sentinel2.R:552`, `R/pixel-map.R:75`). Un portage qui lirait le cache sans harmonisation ferait basculer les masques | Scène synthétique avec décalage (+1000) lue avec et sans harmonisation : masque identique à fordead seulement avec harmonisation |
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

`moteur = "python"` reste le **seul** moteur par défaut tant que le critère du § 7 n'est pas
atteint. Le nom affiché du moteur natif est « **portage de FORDEAD 2.1.1** », jamais « FORDEAD »
seul (étude § 3 ; question 3, § 13).

**Périmètre** : à trancher (§ 13, question 1). Les options a et b de l'étude sont comparées au
§ 10 ; la chaîne ci-dessous est celle de l'option **(b) cœur par pixel** (proposée), l'option (a)
y ajoute la lecture et l'écriture en Rust.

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
voie `moteur = "python"` (gardée tant que le critère n'est pas atteint).

## 6. Mesures attendues (à vérifier, non établies)

| | FORDEAD Python (Couchey, 187 dates) | Cible natif |
|---|---|---|
| fit + predict | 234 s (étude § 2.2, un seul run) | **à mesurer** ; l'étude estime 10-20 s (option a) sans le démontrer |
| Pic mémoire | « plusieurs Go » ; commentaire amont « plus de 40 Go sans blocs, 4-6 Go avec » (`fordead/workflow.py:579-584`) | quelques centaines de Mo, indépendant du nombre de dates à bloc fixé (cible à fixer par Pascal) |
| Fichiers écrits | 2 507 GeoTIFF + `collection.json` 44 Mo | les seules couches lues |
| Dépendances | Python, reticulate, 117 paquets figés (`inst/python/requirements.txt`, lignes utiles) | aucune hors nemeton (Rust optionnel) |

Le temps de calcul **n'est pas l'objectif** (l'étude : le téléchargement domine, 17,6 h) ; l'objectif
est de retirer Python et de borner la mémoire.

## 7. Critère d'équivalence (seuils à trancher ; proposition de l'étude)

**Référence** : fordead 2.1.1 (commit `03bb51fe`), **même** cache de bandes, `write = ["ALL"]`.
Comparaison couche par couche et date par date :

| Mesure | Seuil proposé (étude, § « Validation commune ») |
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
| 0 | **Refaire la référence** (§ 9) | couches fordead `write = ["ALL"]` figées en lecture seule | 0,5 j + durée du run |
| 1 | Lecture et rééchantillonnage contre `to_xarray` (pièges 4, 5) | écart par bande | 1 j |
| 2 | CRSWIR + masques (pièges 5, 6) | égalité exacte des masques | 0,5 j |
| 3 | Noyau par pixel, **repli R d'abord**, puis Rust (pièges 1, 2, 3, 6, 7, 8, 9) | seuils du § 7 sur la référence ; Rust = repli R | 2 à 3 j |
| 4 | `.compute_first_dieback_date` natif + sorties minimales | classes 0-4 identiques | 0,5 à 1 j |
| 5 | `moteur = "natif"` dans `run_fordead_dieback()`, lecture par blocs, mesure durée / mémoire | rapport du § 6 | 1 à 2 j |
| 6 | Seconde zone (dans la zone de validité) et rapport d'équivalence | `specs/075-…/equivalence.md` | 1 j |

Total indicatif : **6 à 9 jours** pour (b). L'étude chiffrait 1 500-2 500 lignes de Rust pour (a)
contre 400-600 pour (b). Estimation **sans** code lu pour la partie lecture. Si l'étape 1 ou 3 ne
passe pas les seuils, on s'arrête et on en rend compte, comme en 074.

**Écart avec l'étude.** L'étude (§ 5, ligne « Coût ») jugeait ce travail « environ 4 min gagnées par
zone, contre des **semaines** de travail et de validation » ; la présente estimation est de 6 à 9
jours de code. L'écart tient à ce que 074 a déjà fourni la chaîne Rust, la CI et le gabarit
d'équivalence, et à ce que l'estimation ne compte pas la **validation** (référence à refaire, zone
de validité, rapport, éventuelle reprise après un seuil manqué) ni la maintenance : c'est dans ces
postes que les « semaines » de l'étude se retrouveraient. Aucune des deux estimations n'est mesurée.

## 9. Refaire une référence (l'oracle de Couchey a disparu)

Proposition (à valider, question 5) :

1. **Zone** : Couchey zone 63 si le **cache de bandes S2** y est encore (le dossier `fordead/` a
   disparu ; vérifier `cache/layers/sentinel2/`), sinon une zone de la zone de validité.
2. **Run** : `run_fordead_dieback()` avec fordead 2.1.1, `write = ["ALL"]`, **sur la base de
   test**, dans un cgroup plafonné (`run_memory_capped()`, `R/isolate.R`), à charge basse (l'étude
   avait dû renoncer à son run : contrôle de charge en ARRÊT).
3. **Figer** les couches dans un dossier **hors cache** (par analogie avec `reference-reconfort/`,
   spec 074 § 6), en lecture seule, avec `fordead.json`, `run_meta.json` et les versions (fordead
   2.1.1, commit `03bb51fe`, simplestac 1.2.5).
4. **Consigner** le pic de mémoire et la durée : ce sont les mesures « avant » du § 6.

**Coût et risque** : avec le cache S2 plein il ne reste que ~4 min de calcul (étude § 2.2) ; si le
cache a disparu aussi, la référence coûte un téléchargement (17,6 h en octobre) : à dire à Pascal
avant de lancer.

## 10. Options de périmètre (reprises de l'étude, chiffres non rafraîchis)

| | (a) tout FORDEAD en Rust | (b) cœur par pixel en Rust |
|---|---|---|
| Rust | 1 500-2 500 lignes + crate `gdal` (libgdal liée) | 400-600 lignes, sans GDAL côté Rust |
| R | ~300 lignes de colle | ~300 lignes (lecture, masques, colle) |
| Précédent dans le dépôt | aucun (074 n'utilise pas `gdal`) | oui : même découpage que 074 |
| Risque principal | piège 4 (lecture) + CRAN (crates à vendre) | piège 4 déplacé vers `terra::resample` |
| Maintenance | un fork complet | un noyau d'environ 150 lignes de mathématiques |

**Proposition : (b)**, parce que le précédent 074 et l'ADR 0003 vont dans ce sens, que la crate
`gdal` n'est pas une dépendance du dépôt, et que le noyau est la seule partie sans équivalent R/terra
fidèle. Ce n'est pas tranché (question 1).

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

**Cette spec s'écarte de cette recommandation sur décision de Pascal (2026-12-02)** : aucune des
conditions de réouverture n'est établie dans cette spec, et les critères « Frugale » et « Coût »
restent défavorables à (a) et (b) ; la demande est donc une décision de valeur (retirer Python,
maîtriser la mémoire), pas un résultat de mesure. Le levier (c) reste valable en parallèle (§ 14).

## 10 bis. Bascule (si le critère du § 7 est atteint)

Même enchaînement que la spec 074 § 9 ; **le moteur par défaut n'est pas tranché ici** (question 4).

1. **Phase A** : `moteur = "natif"` disponible, `"python"` reste le défaut ; l'application propose
   le choix (brief à écrire dans `specs/075-…/brief-nemetonshiny.md`, jamais d'édition de
   `nemetonshiny`).
2. **Phase B** : bascule du défaut vers `"natif"` après une release sans régression et sur décision
   de Pascal ; `"python"` reste disponible et déprécié (avertissement une fois par session, spec 057
   § 8).
3. **Phase C** : retrait de la voie Python (`R/fordead_python.R`, `inst/python/requirements.txt`,
   virtualenv), au premier terme atteint entre 3 mois de dépréciation et l'absence d'appelant dans
   `nemetonshiny` et `nemetonclaude` ; rupture annoncée en tête de NEWS. Tant que la validation
   ONF/DSF (G5) n'est pas rattachée au natif (question 3), la phase C n'est pas engagée.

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
- **Nom** : « portage de FORDEAD 2.1.1 », pas « FORDEAD » (question 3).

## 12. Risques (repris de l'étude, mis à jour)

- **Divergence silencieuse** avec l'amont quand fordead évolue (2.1.1 aujourd'hui) : épingler la
  version de référence et rejouer le § 7 à chaque montée.
- **Perte du rattachement à la validation ONF/DSF 2024** (ADR-013 G5) : question 3.
- **Piège 4** (lecture) : source d'écart la plus probable ; mesuré à l'étape 1.
- **Piège 3** : la référence dépend de `write` ; le portage doit dire laquelle il reproduit.
- **Fork à maintenir, une seule personne pour du Rust dans un paquet R** ; rustc 1.75 sur le poste.
- **Référence à refaire** (§ 9) : coût d'un run et d'un éventuel téléchargement.
- C'est l'option D qu'ADR-013 avait **rejetée** (« Fork de FORDEAD avec ré-implémentation R
  native », `ADR-013_Suivi_sanitaire_FORDEAD.md:162-166`) pour : « maintenance lourde, divergence
  inévitable du upstream, redéveloppement de xarray/dask en R » ; verdict : « rejeté (rapport
  coût/bénéfice catastrophique) ». Ces trois motifs restent valables pour (a) ; pour (b) le
  troisième tombe (xarray/dask ne sont pas refaits, seul le noyau l'est), les deux premiers
  subsistent. L'ADR à venir devra l'amender explicitement, comme l'ADR 0004 l'a fait pour
  RECONFORT.

## 13. À trancher par Pascal

Chaque question liste les options et une proposition, sans trancher.

1. **Périmètre.** (a) tout le moteur en Rust (lecture + écriture) ; (b) le cœur par pixel
   seulement, lecture par `terra` ; (c) garder Python allégé (étude § 4 c) ; (d) rien.
   *Proposition : (b)* (§ 10). *Contre :* (b) laisse le piège 4 à `terra`.
2. **Seuils d'équivalence.** Reprendre ceux de l'étude (§ 7) ? Options : tels quels ; réels à
   1e-4 ; durcis en float64. *Proposition : tels quels.* *Contre :* 1e-5 est serré si le piège 3
   impose le float32.
3. **Nom affiché et validation ONF/DSF.** Libellé « portage de FORDEAD 2.1.1 » ; la validation
   ONF/DSF (ADR-013 G5) reste rattachée à `moteur = "python"` ; le natif n'en hérite qu'après le
   § 7 sur au moins une zone de validité ; l'option D rejetée de l'ADR-013 est amendée.
   *Proposition : oui.*
4. **Moteur par défaut.** `python` jusqu'au critère, puis phases A/B/C comme la spec 074 § 9
   et le § 10 bis (A : natif disponible ; B : natif par défaut après une release sans régression ; C : retrait de
   Python et de `inst/python/requirements.txt`). *Proposition : identique à 074.*
5. **Zones de référence.** (i) Couchey zone 63 (hors zone de validité, 155 916 px, 187 dates) si le
   cache S2 est là ; (ii) une zone **dans** `inst/extdata/fordead_validity_zones.geojson`
   (départements 88, 39, 01, 73… : pessière ou sapinière à scolytes connus, pour peupler les
   classes 1 à 4) ; (iii) une zone synthétique. *Proposition : (iii) en test unitaire, (i) puis (ii)
   en équivalence ; le choix de la zone (ii) revient à Pascal.*
6. **Float32 ou float64** (piège 3) : reproduire `write = ["ALL"]` (float32 relu) ou le calcul en
   mémoire ? *Proposition : float32, c'est ce que la validation ONF/DSF a exercé* ; à confirmer par
   la mesure de l'écart.

## 14. Hors périmètre

- Tout code R, Rust ou test (cette spec est du texte) ; tout lancement de FORDEAD.
- L'ADR (rédigé par l'orchestrateur dans `nemetonplateforme`).
- Le levier (c) de l'étude (restriction de `write`, répertoire de travail conservé ; la lecture
  fenêtrée est déjà livrée, PR #692) : il reste valable **en parallèle**
  et n'est pas exclu par cette spec.
- Garde-fous G1-G5, indicateur R5, fusion FAST/FORDEAD/RECONFORT (spec 008, spec 021).

## 15. Test du successeur

Un successeur sans Python installe nemeton, lance `run_fordead_dieback(moteur = "natif")` sur la
zone de référence et retrouve le rapport d'équivalence du § 7 ; il lit ici pourquoi la conclusion
« pas de Rust » de l'étude a été dépassée (demande de Pascal du 2026-12-02), quels pièges de
fidélité ont été tenus et ce qui reste rattaché à la validation ONF/DSF.
