# 073 - Dossiers par source Sentinel-2 : inventaire (mission 108)

Etat relu sur `origin/main` 87bf35dda (DESCRIPTION 2026.11.49.9000). `<L>` = `<projet>/cache/layers`.
Regle cible (mission 108) : tout dossier qui depend de la source Sentinel-2 s'ecrit `<dossier>_sen2cor`
ou `<dossier>_theia`, selon la source EFFECTIVE du run (repli THEIA vers Sen2Cor compris), par
`s2_dossier_source()` (`R/source_s2.R`).

## 1. Dossiers qui dependent de la source

| Dossier (chemin actuel) | Contenu | Ecrit par | Lu par | Etat avant 108 |
|---|---|---|---|---|
| `<L>/sentinel2` (= le `cache_dir` passe par l'appelant) | bandes COG par scene (`<scene>/B04.tif`...) | `ingest_sentinel2_timeseries()` (`R/monitoring.R`, `.ingest_sentinel2_timeseries_src`), `ingest_s2_raw_bands_to_cache()` (FORDEAD, ICD) | `read_fast_alert_raster()`, `build_index_stack()`, `.enumerate_cache_scenes()`, FORDEAD, ICD, `build_spectral_diversity` (app) | Sen2Cor : tel quel. THEIA : `sentinel2_theia` (096). |
| `<L>/fast_raster` (`dirname(cache_dir)/fast_raster`) | COG de resultat du FAST continu | `read_fast_alert_raster()` (`R/fast_alert_raster.R:337`) | idem | **Non suffixe** : derive de `dirname(cache_dir)`, donc partage entre sources (bug latent). |
| `<L>/fast` (`dirname(cache_dir)/fast`) | masque d'alerte FAST `zone_<id>/fast_alert_*.tif` | `compute_fast_alert_mask()` (`R/fast_alert_mask.R:134`) | `read_fast_alert_mask()` | **Non suffixe**, partage entre sources. |
| `<L>/index_stack` | cache de pile d'indices | `build_index_stack(cache_result = TRUE)` (`R/pixel-map.R:274`) | idem | Non suffixe ; la cle de contenu inclut `cache_dir`, donc deja disjoint par source. A confirmer, laisser tel quel. |
| `<L>/fast_alert`, `fast_alert_mask`, `fast_sampling` | noms listes par `prune_orphan_zone_caches()` ; ecrits par l'app (prewarm via `prewarm_mask_cache_dir`) | app, `.prewarm_fast_alerts()` | app | `prewarm_mask_cache_dir` est fourni par l'app (`.fast_alert_cache_dir`) : non suffixe. Mission 117 : `fast_alert_mask` est migre par `s2_migrer_dossiers_source()` vers `fast_alert_mask_<source>` (source du temoin FAST, `sen2cor` par defaut). |
| `<L>/fordead` (`dirname(cache_dir)/fordead` ou `mask_cache_dir`) | `zone_<id>/dieback_mask_*.tif`, `run_<ts>/`, `run_meta.json` | `run_fordead_dieback()` (`R/fordead_pipeline.R:449-460`) | `read_fordead_dieback_mask()`, app | Sen2Cor : tel quel. THEIA : `fordead_theia` (096). |
| `<L>/icd` (`result_dir`, defaut `dirname(cache_dir)/icd`) | `zone_<id>/` : `composites/`, `z/`, `icd/`, `essence.tif`, `meta.json` | `run_icd_decoloration()` (`R/icd_pipeline.R:11-17`, `:419`) | `read_icd_raster()` (`R/icd_lecture.R`), app | Sen2Cor : tel quel. THEIA : `icd_theia` (096). |
| `<L>/reconfort` (`<cache_dir>/reconfort`, `cache_dir` = dossier `cache` du projet pour le pipeline) | dossier de travail `run_z<id>_S2<an>/`, `sharkrf/`, resultats IOTA2 `output_zone_<id>/results/.../final/` | `run_reconfort_dieback()` (`R/reconfort_pipeline.R:898`, `:1230`) | `reconfort_cache_manifest()` (`R/reconfort_manifest.R:296`, `:422`), app | **Pas de dossier par source** ; la source (`acquisition`) n'est qu'une cle de `run_meta.json`. |
| `<cache_dir>/zone_<id>/` (RECONFORT) | copies par run `reconfort_mask_/score_/proba_<run_id>.tif`, `run_<run_id>/` (bundle de caracteristiques) | `run_reconfort_dieback()` (`R/reconfort_pipeline.R:1305-1337`) | `reconfort_cache_manifest()`, `read_reconfort_pixel_series()` | Hors de `reconfort/`, non suffixe. A rattacher au dossier de source. |
| Cache de bandes Sen2Cor de RECONFORT (`s2_cache_dir`) | bandes de la voie Sen2Cor | `.reconfort_s2_cache_defaut()` (`R/reconfort_sen2cor.R:421`) : `<cache_dir>/layers/sentinel2` ou `<cache_dir>/s2_bands` | meme | Partage le dossier `sentinel2` de FAST/FORDEAD : suit la regle des bandes. |
| Scenes THEIA de RECONFORT (`<workdir>/s2_download/{archives,extracted/<tuile>}`, `<workdir>/S2_data`) | archives de tuiles entieres (supprimees au fil de l'eau) et scenes extraites/decoupees (`aoi_crop = TRUE`, `R/reconfort_crop.R`, `R/reconfort_ingest.R:489`) | `.reconfort_ingest_tile_streaming()` | `skip_ingest` | Dans le dossier de travail, supprime en fin de run : rien ne survit. |
| `run_meta.json` / `meta.json` | porte la source effective (`source_s2`, `repli_sen2cor`) | FORDEAD (`.s2_meta_source`), ICD (`meta.json`), RECONFORT (`final/run_meta.json`) | app | Source lisible seulement si `source_s2` avait ete donne. |

## 2. Dossiers qui ne dependent PAS de la source (restent tels quels)

- Modele RECONFORT et masque OSO (`model_cache_dir`, `mask_cache_dir`, `oso_broadleaf_zone_<id>.tif`).
- `<L>/` des autres couches : MNT, BD Foret, SUFOSAT, LST, CHM (`cache/layers/*` hors Sentinel-2).
- Climat (E-OBS, SAFRAN), `index_stack` (cle de contenu, voir ci-dessus).
- Echantillonnage de validation (`fast_sampling`), validation terrain, tuiles OSO.

## 3. Appelants de `nemetonshiny` touches (lecture seule, pour la mission 109)

- `R/service_source_s2.R:345` `.source_s2_dossier_methode()` : construit `sentinel2`, `fordead`, `reconfort`, `icd` ; sa logique (`.source_s2_dossier_lecture`) devine deja `_theia`. A remplacer par `nemeton::s2_dossier_source()`.
- `R/mod_monitoring.R:2497`, `:2822` (temoin FAST), `:3797` (`<proj>/cache/layers/reconfort`), `:4534` `.fast_alert_cache_dir()`, `R/mod_monitoring_icd.R:102,326`, `R/mod_monitoring_fordead_map.R:266,356,664`, `R/service_monitoring.R:1465`.
- `R/service_compute.R:591` (`build_spectral_diversity`, `<L>/sentinel2`) et `:4120` (`build_s2_ndvi_layer`, `<cache_dir>/sentinel2`) : lisent les bandes, a pointer sur la source du projet.
- Lancements qui passent `source_s2` : `R/service_monitoring.R:189-217,460,879,1078`, `R/mod_monitoring.R:2525,3189,3987,4282`.

- `nemetonmcp` (lecture seule, mission 111) : `r/R/rasters.R` et `r/R/sante.R` lisent `cache/layers/fordead` en dur (et les
  autres dossiers sans suffixe). Ils ne bougent pas tant que l'interrupteur `nemeton.dossiers_par_source` est eteint.

## 4. Etat de la mission 108

(Amendement n. 3 : les lecteurs RECONFORT, FORDEAD et ICD lisent aussi `<dossier>_<source>` quand le dossier d'origine n'existe
plus ; les anciennes bandes `reconfort/s2_bands*` sont fusionnees dans le cache commun `sentinel2_sen2cor`.)

Faits : point 1 (cet inventaire), point 2 (`s2_dossier_source()`, remplacement de `.S2_SUFFIXE_CACHE_THEIA`), point 3 (RECONFORT
par source, `fast_raster` et `fast` d'apres `cache_dir`), point 5 (`s2_migrer_dossiers_source()`), point 6
(`reconfort_resultat_existant()`), point 7 (NEWS) et point 8 (tests). Hors perimetre : les bandes RECONFORT gardees (point 4, mission 110).

**Activation explicite (amendement n. 2).** Tout ce qui precede n'agit que lorsque l'option `nemeton.dossiers_par_source` est
`TRUE` (`s2_dossiers_par_source()`). Eteinte (defaut), les chemins sont ceux de 2026.11.49. Allumee, un appel qui donne
`source_s2` ecrit dans le dossier de la source effective ; un appel sans `source_s2` ecrit dans le dossier donne et lit le
dossier de la source par defaut de la methode, avec l'ancien emplacement en repli.

**Mission 117.** `s2_disposition_projet()` : `par_source` si le marqueur `.migration_source_s2.json` existe, sinon `ancienne` (regle unique, app 109 et nemetonmcp 111). Les bandes `reconfort/s2_bands*` deja presentes a l'identique dans `sentinel2_sen2cor` sont un `doublon` (ne bloque pas le marqueur) ; differentes, un `conflit`.

## 5. Amendement n. 4 : repli sur l'autre source (mission 124)

Decision de Pascal du 2026-11-30 (relecture n. 2 de la mission 111, constat M2) : quand un projet range par source n'a une
methode que dans l'autre source, on **sert l'autre source, etiquetee**. Cas type : projet declare THEIA dont FORDEAD s'est
replie sur Sen2Cor (resultat dans `fordead_sen2cor`) ; avant cet amendement, les lecteurs rendaient une carte vide.

**Quand.** Projet range par source = interrupteur `nemeton.dossiers_par_source` allume **et** marqueur de migration present
(`s2_disposition_projet()` = `"par_source"`, cherche dans le dossier des couches : parent du dossier lu, ou `<cache_dir>/layers`
pour RECONFORT lance sur `<projet>/cache`). Regle : `.s2_projet_par_source()` (`R/source_s2.R`).

**Ordre de lecture** (`.s2_dossiers_candidats()`, `.reconfort_racines_par_source()`) :

1. la source declaree : `source_s2`, sinon le suffixe du dossier donne, sinon la source par defaut de la methode ;
2. l'autre source ;
3. l'ancien emplacement (dossier sans suffixe), **garde en dernier** parce que la regle d'avant (`.s2_dossier_lecture()`,
   `.reconfort_racines_lecture()`) le lisait deja : avec une source, et sans source quand le dossier donne n'a pas de suffixe
   (un dossier donne deja suffixe, sans source, n'avait pas d'ancien emplacement : il n'en a toujours pas). Dans un projet migre,
   il ne contient que des restes (`inconnu`).

Le repli se decide **au niveau du resultat** : un dossier de la source declaree qui existe mais n'a pas la zone, ou pas le run
demande, ne bloque pas la lecture de l'autre source. Pour RECONFORT, chaque racine est lue entierement (`final/`, puis copies
`zone_<id>/`) avant de passer a la suivante : une source declaree presente n'est jamais doublee par l'autre.

**Etiquette.** Le resultat porte `attr(, "source_s2")` (la source reellement lue ; pour l'ancien emplacement, voir plus
bas ; pour FAST, le tag `source_s2` du fichier prime) et `attr(, "source_s2_repli")` (`TRUE` si la source lue
est connue et differe de la source declaree).

**Lecteurs touches** : `read_fordead_dieback_mask()`, `read_fordead_layer()`, `read_fordead_pixel_series()`,
`reconfort_cache_manifest()`, `read_reconfort_alert_mask()`, `read_reconfort_pixel_series()`, `read_fast_alert_mask()` (qui gagne
`source_s2 = NULL`, en dernier argument). Series par pixel : decision de Pascal du 2026-11-30 (relecture n. 1 de la mission
124, M1) ; `.locate_fordead_model_bundle()` et `.locate_reconfort_features_bundle()` restent inchanges (ancienne regle).

**Source a l'ancien emplacement** : RECONFORT la lit dans le `run_meta.json` du `final/` ou dans le temoin
`reconfort_run_<id>.json` (serie : a defaut le `run_meta.json` du bundle), sinon `NA` ; FORDEAD : `NA` ; FAST : le tag du
fichier, sinon `NA`.

**FAST, tag contre dossier** : le tag prime pour l'etiquette, et le repli compare l'etiquette a la source declaree. Un fichier
tague `theia` dans `fast_alert_mask_sen2cor` (projet declare Sen2Cor) donne `source_s2_repli = TRUE` : anomalie du fichier ;
regle retenue comme la plus prudente, parce qu'elle previent des que la donnee servie n'est pas de la source declaree.

**Deux sources pour un meme run** : chaque lecteur cherche son propre fichier ; si une source n'a qu'une partie d'un run, le
masque et `first_anomaly` (ou la carte et la serie) peuvent venir de deux sources, chacun etiquete. Avec un run complet, carte
et serie d'un appelant sans source viennent de la meme source (teste pour FORDEAD et RECONFORT).

**Ancienne disposition** (pas de marqueur) **ou interrupteur eteint** : regles de 2026.11.49 et de la mission 108 inchangees,
aucun attribut nouveau (seuls restent les attributs d'avant : tag FAST, `source_s2` du manifeste RECONFORT interrupteur allume).

Hors perimetre : lecteurs ICD, et `reconfort_resultat_existant()`, qui decide d'un recalcul : y servir l'autre source ferait
passer un resultat de l'autre source pour celui demande, donc empecherait le calcul demande.

**Non-regression** : le script de relecture compare 4 320 appels (trois lecteurs de cartes et RECONFORT, toutes combinaisons de
dossiers, d'interrupteur et de marqueur) entre `ef1e40fc2` et la mission : aucun ecart hors projet migre. Suite : release du coeur (accord de Pascal), puis l'app
(mission 109 : bandeau « repli : Sen2Cor ») et nemetonmcp (meme ordre dans la fonction unique des chemins).
