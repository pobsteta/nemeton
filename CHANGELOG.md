# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a
Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses
calendar versioning `YYYY.M.N` since 2026.10.1 (semantic versioning up
to 2.1.1).

For a narrative, per-feature description of each release, see
[NEWS.md](https://pobsteta.github.io/nemeton/NEWS.md). This file is the
concise, categorised trail.

## [Unreleased](https://github.com/pobsteta/nemeton/compare/v0.19.7...HEAD)

## \[2026.12.28\] - 2026-12-30

### Added

- [`indicateur_t3_coupes_rases()`](https://pobsteta.github.io/nemeton/reference/indicateur_t3_coupes_rases.md)
  et
  [`run_icd_decoloration()`](https://pobsteta.github.io/nemeton/reference/run_icd_decoloration.md)
  gagnent `nemetonsar_dates = NULL` (dernier argument) : coupes de
  nemetonsar à la place de SUFOSAT, sans filtre de probabilité. La
  source est rendue (`t3_source`, `source_coupes`).

### Fixed

- Licence de SUFOSAT dans `FR.json` : CC BY-NC 4.0
  (<https://doi.org/10.71961/M18T-KB92>, lu le 2026-12-29).
- `meta.json` de l’ICD ne garde plus la source des coupes d’un calcul
  précédent après un échec ou un arrêt.
- [`detect_ndp()`](https://pobsteta.github.io/nemeton/reference/detect_ndp.md)
  lève `height_ml` pour `chm_source` `spot` et `theia_formspot`, comme
  `opencanopy`.

## \[2026.12.27\] - 2026-12-24

### Added

- [`segment_houppiers()`](https://pobsteta.github.io/nemeton/reference/segment_houppiers.md)
  gains `moteur_lsms = c("auto", "rust", "r", "otb")` (trailing): the
  LSMS route segments an orthophoto with no LiDAR and no Orfeo ToolBox,
  by a Rust core or its pure-R fallback (spec 051 section 9). The image
  is processed by tiles, with the labels of the whole image
  (`lsms = list(tuile = )`). Option `nemeton.lsms_fils` sets the number
  of Rust threads.
- Script `inst/scripts/points_sous_houppiers.R`: draws crowns segmented
  on a predicted CHM, pairs each with the LiDAR HD crown it overlaps
  most, and extracts the LiDAR points under both outlines (CSV, LAZ, 3D
  HTML view, figure).
- [`run_icd_decoloration()`](https://pobsteta.github.io/nemeton/reference/run_icd_decoloration.md)
  gains `repli_voisins` (default `FALSE`: unchanged results), a fallback
  normal drawn from same-species neighbours for pixels with fewer than 4
  reference years, and `coupes`, known clear-cuts as an sf.
  `read_icd_raster(layer = "origine")` gives the origin of the normal.

### Changed

- `algorithme = "lsms"` uses the Rust core by default when it is
  compiled, even where OTB is installed; `moteur_lsms = "otb"` keeps the
  former route.

### Fixed

- ICD monthly composites: a month with more than 20% of its scenes
  missing or unreadable stays provisional and is rebuilt at the next
  run; without the zone mask, composites of another extent are no longer
  reused.
- `FR.json`: the four LiDAR HD entries declare the IGN layer in service,
  `IGNF_LIDAR-HD_METADONNEE:metadata`, with the URL column of each
  product (`url_field`); the withdrawn per-product layers
  (`happign_layer`) are gone, and the grid size of the three models is
  0.5 m.
- Orfeo ToolBox (Apache-2.0, CNES): licence text, NOTICE and statement
  of changes shipped with the ported mean-shift code (`inst/licenses/`,
  `inst/NOTICE`).

## \[2026.12.3\] - 2026-12-02

### Added

- `plan_calibration_lidar(zone, raster_type, raster_hauteur, bornes_hauteur_m = 15, n_par_strate = 10L, rayon_m = 15, raster_h_pot = NULL, seed = 42L)`
  (experimental): draws LiDAR calibration plots per stratum (stand type
  x height class) from two supplied rasters; defaults are provisional
  (attribute `defauts_provisoires`).
- Video inventory schema 1.8.0 (Groma):
  [`importer_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/importer_inventaire_video.md)
  reads `origine`, `cepee_id`, `sous_placette` and the twelve new plot
  columns, returns `$perches` and `$calibration_exclues`;
  [`creer_projet_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/creer_projet_inventaire_video.md)
  gains `objet` and `h_pot_m` (trailing, `NULL` by default). A 1.7.0
  GeoPackage still reads.

### Changed

- Shared `deperis-v1` cases re-copied from Ramulus: empty counter-rating
  delay, 30 m threshold retained; two schema descriptions only.

## \[2026.12.2\] - 2026-12-01

### Added

- `reconfort_reprise_possible(output_dir, s2_year, source_s2 = NULL, tiles = NULL)`
  (experimental): tells whether
  `run_reconfort_dieback(skip_ingest = TRUE)` can resume a RECONFORT
  working directory; `FALSE` carries `attr(, "reason")`.

### Changed

- `run_reconfort_dieback(skip_ingest = TRUE)` now refuses a working
  directory whose last run is from another year (parent condition class
  `nemeton_reconfort_reprise_autre_annee`); a directory with no
  `run_meta.json` still passes.

### Fixed

- In a project stored by source,
  [`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md)
  writes the prewarmed FAST raster under the effective source
  (`fast_alert_<source>`) after a fallback; the legacy layout is
  unchanged.

## \[2026.12.1\] - 2026-12-01

### Added

- In a project stored by source,
  [`read_fordead_dieback_mask()`](https://pobsteta.github.io/nemeton/reference/read_fordead_dieback_mask.md),
  [`read_fordead_layer()`](https://pobsteta.github.io/nemeton/reference/read_fordead_layer.md),
  [`read_fordead_pixel_series()`](https://pobsteta.github.io/nemeton/reference/read_fordead_pixel_series.md),
  [`reconfort_cache_manifest()`](https://pobsteta.github.io/nemeton/reference/reconfort_cache_manifest.md),
  [`read_reconfort_alert_mask()`](https://pobsteta.github.io/nemeton/reference/read_reconfort_alert_mask.md),
  [`read_reconfort_pixel_series()`](https://pobsteta.github.io/nemeton/reference/read_reconfort_pixel_series.md)
  and
  [`read_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_mask.md)
  fall back on the other Sentinel-2 source when the declared one is
  missing, and label the result with the `source_s2` and
  `source_s2_repli` attributes.
- [`read_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_mask.md)
  gains a final `source_s2 = NULL` argument.

## \[2026.11.56\] - 2026-11-30

### Added

- [`indicateur_p4_rendement_net()`](https://pobsteta.github.io/nemeton/reference/indicateur_p4_rendement_net.md)
  outputs `p4_capital` (EUR/ha) and `p4_gain_valeur` (EUR/ha/yr), the
  capital and gain actually used.

### Fixed

- [`p4_synthese_foret()`](https://pobsteta.github.io/nemeton/reference/p4_synthese_foret.md),
  [`p4_ruine_foret()`](https://pobsteta.github.io/nemeton/reference/p4_ruine_foret.md)
  and
  [`p4_prioriser()`](https://pobsteta.github.io/nemeton/reference/p4_prioriser.md)
  fall back on `p4_capital` when `capital_field` is absent;
  [`p4_ruine_foret()`](https://pobsteta.github.io/nemeton/reference/p4_ruine_foret.md)
  no longer fails with “differing number of rows”.

## \[2026.11.55\] - 2026-11-29

### Added

- [`create_validation_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_validation_sampling_plan.md)
  accepts `source = "ICD"` (sampling on the `niveau` layer of
  [`read_icd_raster()`](https://pobsteta.github.io/nemeton/reference/read_icd_raster.md));
  other sources unchanged.
- [`s2_disposition_projet()`](https://pobsteta.github.io/nemeton/reference/s2_disposition_projet.md)
  (exported): `"par_source"` when the `.migration_source_s2.json` marker
  exists, `"ancienne"` otherwise.
- [`p4_prix_reference()`](https://pobsteta.github.io/nemeton/reference/p4_prix_reference.md)
  and
  [`p4_prix_par_essence()`](https://pobsteta.github.io/nemeton/reference/p4_prix_par_essence.md):
  reference table of standing-timber prices (France Bois Foret for
  private forest, ONF for public forest); the default P4 computation is
  unchanged.

### Changed

- [`s2_migrer_dossiers_source()`](https://pobsteta.github.io/nemeton/reference/s2_migrer_dossiers_source.md)
  writes the marker when `reconfort/s2_bands*` already exist identically
  in `sentinel2_sen2cor`, and also migrates `fast_alert_mask`.

## \[2026.11.54\] - 2026-11-29

### Fixed

- The systemd verdict of a failed capped scope is awaited up to 10 s
  instead of 2 s: an OOM-killed RECONFORT run was reported as “systemd’s
  verdict unavailable” because systemd settled the scope 2 s after the
  kernel kill.

## \[2026.11.53\] - 2026-11-29

### Added

- [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  gains `source_s2`: passed to
  [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md),
  the 0-4 mask carries the `source_s2` GeoTIFF tag and the source enters
  its content-addressed name;
  [`read_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_mask.md)
  returns `attr(, "source_s2")` for a tagged file; an untagged cached
  continuous COG is re-tagged when the source is given. Without
  `source_s2`, nothing changes.

## \[2026.11.52\] - 2026-11-29

### Added

- Source-specific Sentinel-2 folders (mission 108):
  [`s2_dossier_source()`](https://pobsteta.github.io/nemeton/reference/s2_dossier_source.md),
  [`s2_dossiers_par_source()`](https://pobsteta.github.io/nemeton/reference/s2_dossiers_par_source.md),
  [`s2_migrer_dossiers_source()`](https://pobsteta.github.io/nemeton/reference/s2_migrer_dossiers_source.md),
  [`reconfort_resultat_existant()`](https://pobsteta.github.io/nemeton/reference/reconfort_resultat_existant.md);
  optional `source_s2 = NULL` argument on the FORDEAD and ICD readers.
  The layout is **off by default** (option
  `nemeton.dossiers_par_source`), so behaviour is unchanged until it is
  switched on.

### Fixed

- RECONFORT readers
  ([`reconfort_cache_manifest()`](https://pobsteta.github.io/nemeton/reference/reconfort_cache_manifest.md),
  [`read_reconfort_alert_mask()`](https://pobsteta.github.io/nemeton/reference/read_reconfort_alert_mask.md),
  [`read_reconfort_pixel_series()`](https://pobsteta.github.io/nemeton/reference/read_reconfort_pixel_series.md))
  now find zone ids \>= 100000 (`zone_100000`, not `zone_1e+05`).

## \[2026.11.51\] - 2026-11-29

### Fixed

- FAST and ICD found no scene in a THEIA cache: the acquisition date was
  read from the 3rd `_` field of the scene id, which is `L2A` in THEIA
  ids (`SENTINEL2A_20170403-104749-373_L2A_T31TFN_C`). The date is now
  the 3rd field when it parses, otherwise the first field starting with
  `YYYYMMDD`; sen2cor and ESA ids are unchanged.

## \[2026.11.50\] - 2026-11-29

### Fixed

- Memory-capped children
  ([`run_memory_capped()`](https://pobsteta.github.io/nemeton/reference/run_memory_capped.md),
  RECONFORT python scripts) are started under
  `prlimit --nofile=<hard>:`, so they no longer inherit the caller’s
  1024 soft file-descriptor limit; an IOTA2 classification over 269
  Sentinel-2 dates died of `Too many open files`.

## \[2026.11.45\] - 2026-11-24

### Changed

- Remote Sentinel-2 bands (Planetary Computer) are read by window
  through `/vsicurl/` instead of being downloaded whole: 3.2 s instead
  of 87 s per band on a ~35 ha zone, identical result. Used by FAST,
  FORDEAD and RECONFORT band reads.

### Fixed

- Transient-error retry recognises the `/vsicurl/` GDAL messages
  (`HTTP response code: 5xx`, `CURL error`) and no longer re-reads the
  failure cached by GDAL on later attempts; a lasting outage still fails
  fast (~6.5 s per band).

## \[2026.11.44\] - 2026-11-24

### Fixed

- ERA5 cache check accepts the NetCDF files actually served by the CDS
  `timeseries` dataset (scalar `latitude`/`longitude`); they were
  discarded and requested again in a loop, so the default ERA5 path of
  2026.11.42 and 2026.11.43 failed on real data.

## \[2026.11.43\] - 2026-11-23

### Changed

- ERA5 `timeseries` path: a year not yet fully covered by ERA5 (current
  year, future year, or closed less than 5 days ago) is refused with
  `rsen_era5ts_echec` before any CDS request or cache removal; a missing
  (`NA`) year too. Classic path unchanged.

## \[2026.11.42\] - 2026-11-23

### Changed

- ERA5 hourly forcing (microclimf and BILJOU) now comes by default from
  the CDS dataset `reanalysis-era5-single-levels-timeseries` (one point,
  one year per request, minutes instead of hours in the CDS queue); same
  data.frame as before. The classic monthly path stays available with
  `options(nemeton.era5_source = "classique")`.
- Diffuse radiation on the `timeseries` path is `(ssrd - fdir)/3600`
  (ERA5 `fdir` is horizontal), about half of mcera5’s value under clear
  sky; no `rad_calc` half-hour shift.

### Added

- Error class `rsen_era5ts_echec` when the `timeseries` path fails (no
  automatic fallback to the classic path).
- Separate cache `era5ts_<lon>_<lat>_<year>.nc`; a classic cached
  forcing is never read with the `timeseries` source.

## \[2026.11.41\] - 2026-11-23

### Added

- [`eobs_last_complete_year()`](https://pobsteta.github.io/nemeton/reference/eobs_last_complete_year.md):
  last year whose summer months an E-OBS version covers (cached netCDF
  dates, else a table of measured versions 33.0e / 34.0e).

## \[2026.11.40\] - 2026-11-23

### Added

- Progress event `regen_expo:era5_attente` / `biljou:era5_attente`
  (every 5 min while ERA5 requests wait at the CDS): `mois_i`, `mois_n`,
  `attente_file_s`, `etat_cds`.

### Fixed

- ERA5 monthly requests send `data_format = "netcdf"` and
  `download_format = "zip"` instead of the legacy `format` key.
- The ERA5 batch no longer resubmits a job still queued at the CDS
  (`accepted`) after `delai_max`; a running job is cut `delai_max` after
  it started.

## \[2026.11.39\] - 2026-11-22

### Added

- [`eobs_cached_file()`](https://pobsteta.github.io/nemeton/reference/eobs_cached_file.md):
  path of the cached E-OBS series (global cache by default), or `NULL`.

### Fixed

- E-OBS CDS requests: no `period` field any more (the CDS rejects it),
  `licence_type` sent (`open_data_licence` from 34.0e), default version
  34.0e; one cached whole-series file per variable × version ×
  resolution.
- `.eobs_summer_by_year()` subsets the requested summers before cropping
  to the AOI.

### Deprecated

- `load_eobs_source(period =)`: ignored, warns once per session.

## \[2026.11.38\] - 2026-11-22

### Added

- `run_memory_capped(marker_path = NULL)`: JSON run marker (scope, pid,
  parent pid, function, start time), removed on return by the run that
  wrote it.
- [`capped_run_alive()`](https://pobsteta.github.io/nemeton/reference/capped_run_alive.md)
  and
  [`stop_memory_capped()`](https://pobsteta.github.io/nemeton/reference/stop_memory_capped.md):
  ask whether a marked capped run is still alive, and stop it.
- ERA5 batch: per-process journal of queued CDS jobs
  (`<cache>/era5_jobs/<pid>.txt`); jobs left by dead engines are deleted
  from the CDS queue at the next batch.

### Changed

- [`run_memory_capped()`](https://pobsteta.github.io/nemeton/reference/run_memory_capped.md)
  starts the child supervised (`processx` `supervise = TRUE`): it dies
  with its caller instead of running on orphaned.

### Fixed

- [`load_eobs_source()`](https://pobsteta.github.io/nemeton/reference/load_eobs_source.md)
  and four other warnings/errors: an upstream message containing braces
  is reported verbatim instead of being parsed by cli.

## \[2026.11.37\] - 2026-11-22

### Added

- `creer_projet_inventaire_video(cvat_path = NULL)`: the nemetonshiny
  CVAT (Byte 0-255 or float \[0, 1\]) is clipped to the forest extent
  and written as `rasters/cvat.tif` (Byte, 2 m, EPSG:2154, nodata 0).
- Inventory video project over the whole forest: 1 km DTM tiles
  `rasters/mnt_{x}_{y}.tif`, crowns segmented over the whole extent,
  B-tree index on the crown apex.
- [`segment_houppiers()`](https://pobsteta.github.io/nemeton/reference/segment_houppiers.md)
  returns `x_sommet` / `y_sommet` (centre of the `h_max` pixel, inside
  the polygon).

### Changed

- `inventaire_video.schema.json` 1.7.0 (additive, 1.6.0 projects stay
  readable); `houppier_id` now identifies the crown across the forest
  (same id on both rows of a crown shared by two plots).

## \[2026.11.36\] - 2026-11-16

### Added

- Knowledge corpus manifest: 7 documents on species choice under climate
  change (MFR BFC 2026 order, ClimEssences, IKS/BioClimSol, Aleppo pine
  sheet, Vaud 2024 guide, Baugeois-Maine 2025 stations guide as
  reference only); 81 → 88 rows.

## \[2026.11.35\] - 2026-11-16

### Added

- [`resoudre_espar_bdforet()`](https://pobsteta.github.io/nemeton/reference/resoudre_espar_bdforet.md):
  ESPAR code of a BD Forêt v2 essence label; group labels take the IFN
  majority species (volume per hectare) of the SER, then GRECO, then
  France; generic labels give NA. Group table
  `inst/extdata/bdforet_essence_espar.csv`.

## \[2026.11.34\] - 2026-11-16

### Added

- `indicateur_w1_reseau(spring_layer = "water_points")`: springs (BD
  TOPO `detail_hydrographique`, natures Source / Source captée /
  Résurgence, in service) count in the proximity bonus; a spring inside
  the unit gives the full bonus. `water_points` declared in
  `inst/datasources/FR.json`.

## \[2026.11.33\] - 2026-11-16

### Added

- `regen_sensibilite(type_foret =)`: forest foliage parameters for
  microclimf (`"melange"`, `"feuillus"`, `"resineux"`, from
  [`microclimf::vegpfromhab()`](https://rdrr.io/pkg/microclimf/man/vegpfromhab.html),
  `clump = 0`).

### Fixed

- [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md):
  understorey overheating — canopy height aggregated by maximum instead
  of mean, forest foliage instead of the `microclimf::vegp` heathland
  example, monthly day chosen on free-air Tmax; microclimate cache key
  now includes vegetation and day choice.

## \[2026.11.32\] - 2026-11-16

### Added

- [`regen_tmin_decennale()`](https://pobsteta.github.io/nemeton/reference/regen_tmin_decennale.md):
  ten-year minimum temperature (10th percentile of the annual absolute
  minima, E-OBS TN 1991-2020, `prob`) per unit, KNMI full-period file by
  default.
- [`regen_rank_species()`](https://pobsteta.github.io/nemeton/reference/regen_rank_species.md):
  eliminatory winter-cold filter
  (`tmin_decennale < frost_winter_min_c`), `attr(, "exclus_froid")`,
  `limiting_factor = "froid_hiver"` when every species is excluded.
- [`load_eobs_source()`](https://pobsteta.github.io/nemeton/reference/load_eobs_source.md):
  `var = "tn"`, `reducer = "min"`.

### Fixed

- [`indicateur_s1_routes()`](https://pobsteta.github.io/nemeton/reference/indicateur_s1_routes.md),
  [`indicateur_s2_bati()`](https://pobsteta.github.io/nemeton/reference/indicateur_s2_bati.md):
  an empty layer (0 rows) gives `max_dist` instead of `NA`, DEM not
  required; `NULL` still gives `NA`.
- [`indicateur_n1_distance()`](https://pobsteta.github.io/nemeton/reference/indicateur_n1_distance.md):
  an empty roads or buildings layer scores 100 for its term instead of
  making N1 `NA`.

## \[2026.11.31\] - 2026-11-15

### Fixed

- `get_or_compute_twi()`: an empty or mostly-NA TWI is neither cached
  nor reused (file deleted and recomputed); the cache key includes a DEM
  content fingerprint.
- [`indicateur_w1_reseau()`](https://pobsteta.github.io/nemeton/reference/indicateur_w1_reseau.md):
  an empty watercourse layer gives 0 without `min(numeric(0))` warnings.

### Changed

- [`calculer_tarifs_schaeffer()`](https://pobsteta.github.io/nemeton/reference/calculer_tarifs_schaeffer.md)
  (hence
  [`tarif_schaeffer_local()`](https://pobsteta.github.io/nemeton/reference/tarif_schaeffer_local.md)
  and the embedded table): mean tariff number \<= 0 published as NA,
  with its `cv`; 1,590 rows of `ifn_tarif_schaeffer_ser.csv` blanked,
  format unchanged.
- Species `29AF` and `68CE` labelled in the embedded tariff table.

## \[2026.11.30\] - 2026-11-15

### Added

- `groma_telecharger_resultats(etat =)`: `terrain.zip` downloaded only
  when `terrain_envoye_le` changed (spec 061); `detail` gains
  `telecharge`.
- [`valider_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/valider_inventaire_video.md)
  returns `dbh_ruban`, the share of tape-measured trees per plot.

## \[2026.11.29\] - 2026-11-15

### Added

- Groma video-inventory schema 1.6.0 (spec 061): `dbh_source` (tape
  diameter kept by
  [`rapprocher_arbres()`](https://pobsteta.github.io/nemeton/reference/rapprocher_arbres.md)),
  `terrain.zip` download in
  [`groma_telecharger_resultats()`](https://pobsteta.github.io/nemeton/reference/groma_etat_placettes.md)
  and `importer_inventaire_video(terrain =, dossier_photos =)` (server
  field data win over the QField copy, sanitised extraction, photos
  copied), `qualite_gnss = "telephone"` (alert colour, validation
  warning, `centre_telephone` alert), read-only `cibles` with
  `source_azimut`, `methode = "terrain"`.
- [`valider_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/valider_inventaire_video.md)
  checks the `dbh_source`, `qualite_gnss` and `source_azimut` domains.

### Changed

- Default plot radius 15 m (was 20 m) in
  [`creer_projet_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/creer_projet_inventaire_video.md),
  [`numeroter_arbres()`](https://pobsteta.github.io/nemeton/reference/numeroter_arbres.md),
  [`rapprocher_arbres()`](https://pobsteta.github.io/nemeton/reference/rapprocher_arbres.md).
- `centres_mesures` and `cibles` written without spatial index.
- `importer_inventaire_video()$alertes` has a `detail` column; `gpkg`
  may be `NULL` with `terrain`.

## \[2026.11.28\] - 2026-11-15

### Added

- [`indicateur_t4_vitalite()`](https://pobsteta.github.io/nemeton/reference/indicateur_t4_vitalite.md):
  T4, dynamic vitality — FORMS-T dominant-height growth ranked against
  FINN-expected growth of IFN analogue plots plus FORMS-T observation
  noise (spec 068). Conditional; 44 indicators, 13 conditional.
- [`accroissement_hdom_finn()`](https://pobsteta.github.io/nemeton/reference/accroissement_hdom_finn.md):
  dominant-height increment over one FINN step, heights from IFN
  height-diameter curves.
- `inst/extdata/allometrie_hauteur_ifn.csv`, `t4_analogues_bfc.csv.gz`,
  `t4_residus_forms_bfc.csv` and their `data-raw/` scripts.
- Indicator sheet `fiche-t4-vitalite_fr`.

### Changed

- `massif_demo_units` regenerated: `T4`, `t4_status`, `T4_norm`; current
  N5 status.

## \[2026.11.27\] - 2026-11-14

### Added

- [`surmortalite_finn()`](https://pobsteta.github.io/nemeton/reference/surmortalite_finn.md):
  excess mortality (observed minus FINN-expected basal area of dead
  trees) per plot or unit, with a one-sided conformal threshold (spec
  069).
- `conformer_finn(mortalite = TRUE)`: also keeps the mortality residuals
  of its plots for that threshold.

## \[2026.11.26\] - 2026-11-14

### Added

- [`corriger_finn()`](https://pobsteta.github.io/nemeton/reference/corriger_finn.md):
  growth (survivors’ diameter increment) and recruitment factors as
  smooth functions of the initial basal area, for broadleaves and
  conifers (spec 068).
- `calibrer_finn(poids_perte =)`: weights of the six terms of FINN’s
  loss.
- `simuler_itineraire(correction =)`, `predire_finn(correction =)`:
  apply the correction of the calibration (default `TRUE`).

## \[2026.11.25\] - 2026-11-14

### Changed

- [`simuler_itineraire()`](https://pobsteta.github.io/nemeton/reference/simuler_itineraire.md)
  runs each FINN step by packets of at most 250 plots (the cost of one
  FINN call grows faster than the number of plots).

## \[2026.11.24\] - 2026-11-13

### Added

- `simuler_itineraire(biodiversite = TRUE)`: variables `volume_mort`,
  `bois_mort` (first-order decay, `decomposition`) and `tiges_tgb`
  (`seuil_tgb`), spec 068.

### Changed

- `comparer_itineraires(trajectoires =)` reads family B from `bois_mort`
  at the horizon.

### Fixed

- [`simuler_itineraire()`](https://pobsteta.github.io/nemeton/reference/simuler_itineraire.md):
  a plot emptied by a cut no longer makes FINN fail (sites renumbered).

## \[2026.11.20\] - 2026-11-10

### Added

- [`simuler_itineraire()`](https://pobsteta.github.io/nemeton/reference/simuler_itineraire.md):
  rule `aucune_coupe`, an itinerary without any cut (spec 065).
- Itinerary catalogue: sourced entries `bfc_libre_evolution` and
  `bfc_ilot_senescence` (ONF 2011, RTG 2021), admissible on every unit.

## \[2026.11.19\] - 2026-11-10

### Added

- Itinerary catalogue: sourced entry `bfc_hetre_futaie_reguliere` from
  the ONF 2018 southern Massif Central beech memento (fertility 2
  production table), a substitute for the unavailable continental beech
  guide (spec 065).

## \[2026.11.18\] - 2026-11-10

### Added

- Itinerary catalogue: sourced even-aged conifer entries
  `bfc_epicea_futaie_reguliere`, `bfc_sapin_futaie_reguliere` and
  `bfc_douglas_futaie_reguliere` (SFFC 2012), thinning norms by
  quadratic mean diameter (spec 065).

## \[2026.11.17\] - 2026-11-10

### Added

- Itinerary catalogue: sourced entries `bfc_chene_futaie_irreguliere`
  (new) and `bfc_conversion_tsf_futaie` (Sardin 2008), basal-area driven
  (spec 065).

## \[2026.11.16\] - 2026-11-10

### Added

- Itinerary catalogue: first sourced entries
  `bfc_hetre_futaie_irreguliere` (ONF 2013 uneven-aged beech guide) and
  `bfc_chene_sessile_futaie_reguliere` (Sardin 2008, dynamic
  silviculture, fertility class 2), rules adapted to the 5-year FINN
  step; optional `notes` field (spec 065).
- [`simuler_itineraire()`](https://pobsteta.github.io/nemeton/reference/simuler_itineraire.md):
  rule `norme_g_selon_dg`, basal area left after thinning as a function
  of the quadratic mean diameter (spec 065, D-10).

### Changed

- Catalogue code `bfc_futaie_irreguliere_pro_silva` renamed
  `bfc_hetre_futaie_irreguliere`.

## \[2026.11.15\] - 2026-11-10

### Added

- `comparer_itineraires(trajectoires =)`: compares itineraries on FINN
  trajectories from
  [`simuler_itineraire()`](https://pobsteta.github.io/nemeton/reference/simuler_itineraire.md)
  (P: harvested volume summed to the horizon; C: standing carbon at the
  horizon), `methode = "finn"`, numeric `incertitude`, simulated values
  in `attr(, "valeurs")`; new arguments `horizon` and `tolerance` (spec
  068).

## \[2026.11.14\] - 2026-11-09

### Added

- [`infradensite_espar()`](https://pobsteta.github.io/nemeton/reference/infradensite_espar.md):
  basic wood density of the 193 IFN species from the Global Wood Density
  Database (CC0), with the level reached (spec 068).
- `simuler_itineraire(carbone = TRUE)`: stem-wood carbon and harvested
  carbon along the trajectories (spec 068).

### Changed

- [`indicateur_c1_biomasse()`](https://pobsteta.github.io/nemeton/reference/indicateur_c1_biomasse.md)
  in CHM mode uses the basic wood density instead of the air-dry density
  of `wood_density.csv`: C1 drops by 15 to 25 % in that mode.

## \[2026.11.13\] - 2026-11-09

### Added

- `simuler_itineraire(volume = TRUE)`: merchantable volume and harvested
  volume along the trajectories, from the cohort diameters with the IFN
  one-entry Schaeffer tariffs (spec 068).

## \[2026.11.12\] - 2026-11-09

### Added

- `simuler_itineraire(unites =)`: trajectories per management unit (mean
  of its plots) with the conformal half-width of a unit of k plots,
  measured on groups of k neighbouring held-out plots (spec 068).
- `conformer_finn(coordonnees =)`: keeps the signed residuals and plot
  coordinates used to form those groups.

## \[2026.11.11\] - 2026-11-09

### Added

- [`simuler_itineraire()`](https://pobsteta.github.io/nemeton/reference/simuler_itineraire.md):
  FINN stand trajectories, step by step, with the rules of a sourced
  itinerary applied between steps by binomial removal of stems; long
  output with conformal interval on basal area (spec 068, step 3).
- [`conformer_finn()`](https://pobsteta.github.io/nemeton/reference/conformer_finn.md):
  split conformal residuals of a FINN calibration on held-out revisited
  plots.

### Changed

- [`calibrer_finn()`](https://pobsteta.github.io/nemeton/reference/calibrer_finn.md)
  returns the identifiers of the calibration plots (`placettes`).

## \[2026.11.10\] - 2026-11-09

### Changed

- [`calibrer_finn()`](https://pobsteta.github.io/nemeton/reference/calibrer_finn.md)
  gains `min_arbres_essence = 300L`: species with fewer trees in the
  initial state are pooled into `"other"` instead of getting their own
  parameters; it removes the bootstrap explosions seen on rare species
  (spec 068).

## \[2026.11.9\] - 2026-11-09

### Added

- [`calibrer_finn()`](https://pobsteta.github.io/nemeton/reference/calibrer_finn.md),
  [`predire_finn()`](https://pobsteta.github.io/nemeton/reference/predire_finn.md):
  calibration of FINN mechanistic processes on revisited plots and
  basal-area prediction averaged over draws; FINN patch of 0.7 ha by
  default, cut trees removed from the initial state, neural processes
  refused (spec 068, step 3).

### Changed

- FINN and torch added to Suggests (spec 068, D-1).

## \[2026.11.8\] - 2026-11-06

### Added

- [`effet_gestion()`](https://pobsteta.github.io/nemeton/reference/effet_gestion.md):
  effect of the declared management type on each family, estimated on
  the project’s units with site covariates; propensity-score common
  support with explicit refusal, doubly robust (AIPW) mean effect, X- or
  T-learner individual effects (spec 068, step 1). Fiche
  `fiche-effet-gestion_fr`.

## \[2026.11.7\] - 2026-11-06

### Added

- `indicateur_t1_anciennete(age_structurel =)`: structural age (vector,
  column or raster) ranked after measured ages and before BD Forêt /
  NDVI; default unchanged, normalisation bound unchanged (spec 067,
  D-5).
- T1 returns a `t1_source` column naming the source that dated each
  unit.

## \[2026.11.6\] - 2026-11-06

### Added

- [`simulate_density_sensitivity()`](https://pobsteta.github.io/nemeton/reference/simulate_density_sensitivity.md):
  B5 stability under thinning of the LiDAR cloud (by pulse with
  `gpstime`, else by return), per-density summary and a
  `densite_suffisante` / `densite_limite` / `non_simule` conclusion
  (spec 067, dimensioning).

### Changed

- B5 counting factored (per-return codes, tabulation, scoring) and LAZ
  tile reading isolated in an internal helper; behaviour unchanged.

## \[2026.11.5\] - 2026-11-06

### Added

- B5, vertical stratification from the LiDAR point cloud (spec 067,
  without ForPT):
  [`indicateur_b5_stratification()`](https://pobsteta.github.io/nemeton/reference/indicateur_b5_stratification.md),
  Shannon evenness of returns over five height strata (0-100),
  `"points"` (default) or `"densite_foliaire"` (MacArthur-Horn gap
  fraction) profile; point table, `LAS` object or LAZ tiles (lidR);
  statuses `calculated`, `skipped_no_lidar`, `skipped_no_coverage`,
  `skipped_low_density`. Fiche `fiche-b5-stratification_fr`.

### Changed

- 43 indicators (12 source-conditional); `massif_demo_units` carries
  `B5`, `b5_status`, `B5_norm` (NA without LiDAR, families unchanged).

## \[2026.11.4\] - 2026-11-06

### Added

- Silvicultural itineraries engine (spec 065):
  [`itineraires_catalogue()`](https://pobsteta.github.io/nemeton/reference/itineraires_catalogue.md),
  [`valider_catalogue_itineraires()`](https://pobsteta.github.io/nemeton/reference/valider_catalogue_itineraires.md)
  (sourcing rule),
  [`itineraires_admissibles()`](https://pobsteta.github.io/nemeton/reference/itineraires_admissibles.md)
  (closed set of exclusion reasons, `donnee_manquante` never silent),
  [`comparer_itineraires()`](https://pobsteta.github.io/nemeton/reference/comparer_itineraires.md)
  (qualitative weighted rank, Pareto, winners/losers, citations;
  `trajectoires =` reserved for FINN),
  [`profils_poids()`](https://pobsteta.github.io/nemeton/reference/profils_poids.md)
  (provisional family weights of 15 profiles).
- Catalogue skeleton of 11 BFC itineraries, all `a_sourcer` (no invented
  values); fiche `fiche-itineraires_fr`.

## \[2026.11.3\] - 2026-11-06

### Added

- [`probe_indicator()`](https://pobsteta.github.io/nemeton/reference/probe_indicator.md):
  per-indicator ridge probe of a foundation-model embedding with spatial
  block cross-validation (R2, RMSE, reading `voit` / `partiel` /
  `angle_mort`, `source_commune` flag); diagnostic only (spec 066).

### Changed

- Spatial block cross-validation of
  [`embedding_regress()`](https://pobsteta.github.io/nemeton/reference/embedding_regress.md)
  factored into a shared helper; behaviour unchanged.

## \[2026.11.2\] - 2026-11-05

### Added

- [`embedding_regress()`](https://pobsteta.github.io/nemeton/reference/embedding_regress.md):
  stand variable (default `H0`) predicted from foundation-model
  embeddings around field plots, spatial block cross-validation (RMSE,
  R2, bias), ranger or base-R ridge (GCV), prediction raster usable as
  `chm =` for P1/P2/C1; `train_too_small` below 30 plots.
- `ranger` in Suggests.

## \[2026.11.1\] - 2026-11-05

### Added

- N5 distance to a low-disturbance reference in a foundation-model
  embedding space
  ([`indicateur_n5_distance_reference()`](https://pobsteta.github.io/nemeton/reference/indicateur_n5_distance_reference.md),
  spec 064): conditional N indicator, Ledoit-Wolf Mahalanobis distance,
  score on the reference’s leave-one-out distribution; fiche N5.
- [`embedding_summary()`](https://pobsteta.github.io/nemeton/reference/embedding_summary.md)
  and
  [`distance_reference()`](https://pobsteta.github.io/nemeton/reference/distance_reference.md),
  model-agnostic embedding helpers (experimental).
- [`detect_ndp()`](https://pobsteta.github.io/nemeton/reference/detect_ndp.md)
  flag `embedding_ml`; `aef_embedding` source in `FR.json` and NDP 0.
- B4/L3 embedding mode (`embedding =`, `layers =`): fixed 32-cluster
  dictionary
  [`aef_clusters()`](https://pobsteta.github.io/nemeton/reference/aef_clusters.md)
  (`inst/extdata/aef_clusters_v1.*`), soft assignment (tau = 0.1) and
  Jensen-Shannon window diversity for B4, 100 m windows on a fixed grid,
  status `calculated_embedding` with its own normalisation bounds;
  `b4_methode` / `l3_methode` columns.

### Changed

- 42 indicators (11 conditional); `massif_demo_units` carries `N5`,
  `n5_status`, `N5_norm` (NA).

## \[2026.10.19\] - 2026-10-19

### Fixed

- RECONFORT ingest can no longer hang forever on a silent GEODES
  connection: default (30 s, 120 s) timeout on requests calls without
  one (`utils/http_timeout.py`), whole process tree killed after 30 min
  per archive (`nemeton.reconfort_download_timeout`, status 124), one
  retry before skipping.

## \[2026.10.18\] - 2026-10-18

### Removed

- `eobs_downscale()`, `eobs_downscale_bivariate()`,
  `tendances_estivales_eobs()` (deprecated in 2026.10.16, no caller
  left; replaced by
  [`climat_ete_series()`](https://pobsteta.github.io/nemeton/reference/climat_ete_series.md) +
  [`climat_tendance_bivariee()`](https://pobsteta.github.io/nemeton/reference/climat_tendance_bivariee.md),
  spec 063), with their internal helpers and `eobs_bivariate_n()`.
- `gstat` and `automap` from Suggests.

### Changed

- [`meteoland_daily_grid()`](https://pobsteta.github.io/nemeton/reference/meteoland_daily_grid.md)
  and
  [`build_safran_stations()`](https://pobsteta.github.io/nemeton/reference/build_safran_stations.md)
  moved unchanged to `R/meteoland_grid.R`.

### Fixed

- RECONFORT tile resolution no longer aborts on an AOI valid for GEOS
  but invalid for s2 (Couchey zone 63): `.geom_valide_s2()` snaps to 1
  cm before `st_make_valid()` in `reconfort_aoi_tiles()` (plus a planar
  last resort),
  [`.get_zone_aoi()`](https://pobsteta.github.io/nemeton/reference/dot-get_zone_aoi.md)
  and zone writers.

## \[2026.10.17\] - 2026-10-18

### Removed

- `eobs_downscale(engine = "meteoland")` (no caller): now warns and runs
  KED (`meta$engine_fallback = TRUE`); `calibrate` / `cv` arguments
  dropped.
  [`meteoland_daily_grid()`](https://pobsteta.github.io/nemeton/reference/meteoland_daily_grid.md)
  (frost R7) unchanged.

## \[2026.10.16\] - 2026-10-18

### Deprecated

- `eobs_downscale()`, `eobs_downscale_bivariate()`,
  `tendances_estivales_eobs()`: superseded by
  [`climat_ete_series()`](https://pobsteta.github.io/nemeton/reference/climat_ete_series.md) +
  [`climat_tendance_bivariee()`](https://pobsteta.github.io/nemeton/reference/climat_tendance_bivariee.md);
  warning once per session; removal planned once no caller remains (by
  2027-01-18 at the latest).

## \[2026.10.15\] - 2026-10-18

### Added

- [`climat_ete_series()`](https://pobsteta.github.io/nemeton/reference/climat_ete_series.md),
  [`climat_tendance_bivariee()`](https://pobsteta.github.io/nemeton/reference/climat_tendance_bivariee.md),
  [`climat_nuages_annuels()`](https://pobsteta.github.io/nemeton/reference/climat_nuages_annuels.md)
  (spec 063, experimental): summer Tmax × precipitation context on a
  circle around the project — E-OBS (KNMI, machine cache), CHELSA v2.1,
  SAFRAN (GéoSAS EDR) at native resolution; total change over the
  period, L’IF n° 49 10 × 10 palette; yearly point clouds.

## \[2026.10.14\] - 2026-10-17

### Added

- [`create_qgis_project()`](https://pobsteta.github.io/nemeton/reference/create_qgis_project.md)
  also writes a ready-to-open `<project_name>/` folder next to the
  `.qgz`.
- A same-name folder is only replaced when empty or holding
  `<project_name>.qgs` (never a user folder).

## \[2026.10.13\] - 2026-10-17

### Fixed

- QGIS projects: layer ids are unique for each generated project (QField
  marked layers with recurring fixed ids invalid); layer names
  unchanged.

## \[2026.10.12\] - 2026-10-17

### Fixed

- QGIS projects (`.build_qgs_xml()`):
  `SpatialRefSys/ProjectionsEnabled = 1` so QGIS reads the project CRS
  (XYZ base maps and scale bar were broken); GRS 1980 ellipsoid; default
  view extent.

### Added

- Video-inventory QField project: legend in three groups (inventory,
  plot rasters, base maps) and a ready-to-open `<project_name>/` folder
  next to the `.qgz`.

## \[2026.10.11\] - 2026-10-17

### Fixed

- [`groma_envoyer_projet()`](https://pobsteta.github.io/nemeton/reference/groma_envoyer_projet.md):
  SHA-256 sent as plain hex strings (the openssl `hash` class broke the
  JSON body, so `POST publier` never left); only connection failures are
  reported as “server unreachable”.

## \[2026.10.10\] - 2026-10-17

### Added

- [`groma_envoyer_projet()`](https://pobsteta.github.io/nemeton/reference/groma_envoyer_projet.md):
  publish the video-inventory QField project on the Groma server.
- [`tarif_schaeffer_local()`](https://pobsteta.github.io/nemeton/reference/tarif_schaeffer_local.md)
  returns the fallback SER as attribute `ser`.

## \[2026.10.9\] - 2026-10-16

### Added

- `part_houppier` (crown share, %, EMERGE model) as last column of
  `ifn_tarif_schaeffer_ser.csv`; `inst/extdata/emerge_coefficients.csv`.
- Marculus-like symbology and IGN/OSM XYZ base maps in the
  video-inventory QField project.

### Changed

- QField layer order as on Groma’s map; `houppiers` hidden by default.

## \[2026.10.8\] - 2026-10-16

### Added

- Schaeffer tariff numbers by species × SER/GRECO/France (spec 062):
  tables `ifn_tarif_schaeffer_ser.csv`, `communes_ser.csv`, `ser.csv`
  (Marculus format),
  [`numero_tarif_schaeffer()`](https://pobsteta.github.io/nemeton/reference/numero_tarif_schaeffer.md),
  [`volume_tarif_schaeffer()`](https://pobsteta.github.io/nemeton/reference/numero_tarif_schaeffer.md),
  [`calculer_tarifs_schaeffer()`](https://pobsteta.github.io/nemeton/reference/calculer_tarifs_schaeffer.md),
  [`ifn_tarif_schaeffer_ser()`](https://pobsteta.github.io/nemeton/reference/ifn_tarif_schaeffer_ser.md),
  [`ifn_tarif_schaeffer_reference()`](https://pobsteta.github.io/nemeton/reference/ifn_tarif_schaeffer_reference.md),
  [`communes_ser()`](https://pobsteta.github.io/nemeton/reference/communes_ser.md),
  [`tarif_schaeffer_local()`](https://pobsteta.github.io/nemeton/reference/tarif_schaeffer_local.md),
  [`exporter_tarifs_marculus()`](https://pobsteta.github.io/nemeton/reference/exporter_tarifs_marculus.md);
  vignette.

## \[2026.10.7\] - 2026-10-16

### Added

- Video inventory GeoPackage schema 1.2.0:
  [`creer_projet_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/creer_projet_inventaire_video.md)
  writes the read-only `projet`, `parcelles` and `ugf` tables from the
  nemetonshiny project (`project_path`), empty without it.
- `rapprocher_arbres(centre =)` accepts the plot’s `centres_mesures`
  rows (most recent wins).
- Groma QField project plugin written next to the `.qgz` as
  `<project_name>.qml`.
- [`resoudre_espar()`](https://pobsteta.github.io/nemeton/reference/resoudre_espar.md)
  resolves French labels (`lib_espar`, accents ignored; ambiguous →
  `NA`).

### Changed

- QField layers named after their table; `projet`, `detections`,
  `centres_mesures`, `arbres` no longer locked at project level; project
  title « Inventaire vidéo — ».
- [`importer_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/importer_inventaire_video.md)
  uses the most recent measured centre;
  [`valider_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/valider_inventaire_video.md)
  reports several centres per plot as an information.

## \[2026.10.6\] - 2026-10-14

### Added

- `era5_cache_dir` argument to
  [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md)
  and
  [`load_biljou_forcing()`](https://pobsteta.github.io/nemeton/reference/load_biljou_forcing.md)
  (defaults to `cache_dir`): ERA5 files shareable across projects.

### Changed

- ERA5 monthly requests of all missing years (and points) are submitted
  to the CDS together and tracked as a batch (at most 6 at once,
  `nemeton.era5_max_simultanees`), instead of one after the other. A CDS
  queue-limit rejection lowers the cap instead of burning a try.
- `regen_expo:era5_mois` is emitted per completed month; `mois_n` is the
  batch size.

### Fixed

- A `rejected`/`dismissed` CDS job no longer waits forever (ecmwfr 2.0.3
  kept it pending).

## \[2026.10.5\] - 2026-10-13

### Added

- [`renvoyer_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/renvoyer_inventaire_video.md)
  (spec 061, experimental): field-return QField project for the trees
  still `a_completer` / `a_verifier`, with a display filter on `arbres`
  (QGIS `subset`) and all reconciled trees kept.

### Removed

- [`indicateur_t2_changement()`](https://pobsteta.github.io/nemeton/reference/indicateur_t2_changement.md):
  the N2 / T1 stability proxy. Without FORMS-T, T2 is `NA`; a unit
  outside the series gets `t2_status = "no_source"` (the `"proxy"`
  status is gone). `t1_values` is kept but deprecated and ignored.

### Changed

- [`nemeton_compute()`](https://pobsteta.github.io/nemeton/reference/nemeton_compute.md):
  T2 is no longer a composite computed last.
- `massif_demo_units` regenerated (T2, T2_norm, famille_temporel only).

## \[2026.10.4\] - 2026-10-12

### Added

- Groma video inventory (spec 061, experimental):
  [`schema_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/schema_inventaire_video.md),
  [`creer_projet_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/creer_projet_inventaire_video.md),
  [`numeroter_arbres()`](https://pobsteta.github.io/nemeton/reference/numeroter_arbres.md),
  [`affecter_hauteur_houppier()`](https://pobsteta.github.io/nemeton/reference/affecter_hauteur_houppier.md),
  [`rapprocher_arbres()`](https://pobsteta.github.io/nemeton/reference/rapprocher_arbres.md),
  [`valider_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/valider_inventaire_video.md),
  [`importer_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/importer_inventaire_video.md),
  [`groma_etat_placettes()`](https://pobsteta.github.io/nemeton/reference/groma_etat_placettes.md),
  [`groma_telecharger_resultats()`](https://pobsteta.github.io/nemeton/reference/groma_etat_placettes.md).
- `inst/inventaire_video/`: shared GeoPackage schema, SQLite triggers,
  tree species reference (BD Forêt V2).

### Changed

- [`validate_field_data()`](https://pobsteta.github.io/nemeton/reference/validate_field_data.md):
  arguments `dbh_max_cm` (300) and `dbh_alerte_cm` (`NULL`); defaults
  unchanged.
- [`get_arbre_schema()`](https://pobsteta.github.io/nemeton/reference/get_arbre_schema.md):
  argument `dbh_max_cm` (300).
- [`tag_field_data_sources()`](https://pobsteta.github.io/nemeton/reference/tag_field_data_sources.md):
  argument `source`;
  [`detect_ndp()`](https://pobsteta.github.io/nemeton/reference/detect_ndp.md)
  reports `"inventaire_video"` among the sources and gives a video
  inventory with trees NDP 3 (complete inventory, no 10-trees-per-plot
  threshold).
- `inst/species/BFC.json`: seven BD Forêt V2 labels mapped instead of
  `essence_mixte`.

## \[2026.10.3\] - 2026-10-11

### Added

- [`indicateur_t2_changement()`](https://pobsteta.github.io/nemeton/reference/indicateur_t2_changement.md):
  arguments `forms_t`, `seuil_perte`, `unite_hauteur`. With a FORMS-T
  canopy-height series, T2 measures canopy stability (share of canopy
  without a lasting loss of 5 m or more) and adds `t2_status`,
  `t2_perte_pct`, `t2_croissance_m_an`, `t2_annees` (spec 060).
- [`charger_forms_t_hauteurs()`](https://pobsteta.github.io/nemeton/reference/charger_forms_t_hauteurs.md)
  (experimental): FORMS-T yearly height series over an area, from a
  local copy or Theia.

### Changed

- T2 indicator sheet, tooltip and diagram describe the measured path.
- `Remotes`: lidaRtRee is no longer cloned from forge.inrae.fr (401
  errors and timeouts broke CI); it comes from CRAN again (4.0.9).
- GitHub Actions pinned to commit SHAs (same commits as before); weekly
  grouped Dependabot updates (`.github/dependabot.yml`).

## \[2026.10.2\] - 2026-10-10

### Removed

- `create_qfield_project()`, deprecated alias of
  [`create_qgis_project()`](https://pobsteta.github.io/nemeton/reference/create_qgis_project.md).
- `theia_configure_s3()`, deprecated since 0.136.0 and without effect
  (THEIA assets are read through pre-signed URLs).

### Changed

- Sampling tutorial and THEIA notes in `inst/datasources/FR.json`
  updated.

## \[2026.10.1\] - 2026-10-09

### Changed

- Versionnage calendaire `AAAA.M.N` à la place du versionnage sémantique
  (spec 057 § 8) ; rupture d’une fonction stable seulement après
  dépréciation (3 mois ou plus aucun appelant) et section « Changements
  cassants » dans NEWS.
- CI `version-consistency` : forme `AAAA.M.N` et cohérence année/mois
  avec la date de l’entrée NEWS.

## \[2.1.1\] - 2026-10-09

### Fixed

- [`compute_dtm_chm_from_laz()`](https://pobsteta.github.io/nemeton/reference/compute_dtm_chm_from_laz.md)
  : le MNH exclut les classes IGN 65 (artefacts) et 66 (points virtuels
  sous les ponts) en plus de 7 et 18, absentes des dalles IGN ; caches
  recalculés (version du traitement dans la clé).
- [`traiter_nuage_points()`](https://pobsteta.github.io/nemeton/reference/traiter_nuage_points.md)
  : points 65 et 66 supprimés avant la reclassification, exclus du MNS
  et du MNH.

## \[2.1.0\] - 2026-10-09

### Added

- [`traiter_nuage_points()`](https://pobsteta.github.io/nemeton/reference/traiter_nuage_points.md)
  (experimental, spec 059) : MNT, MNS et MNH depuis un nuage IGN, LiDAR
  drone ou photogrammétrie drone ; reclassification bruit + sol
  (CSF/PTD) par défaut ; MNT externe et recalage vertical sur le sol nu
  pour la photogrammétrie.

### Changed

- [`resolve_project_dem()`](https://pobsteta.github.io/nemeton/reference/resolve_project_layers.md)
  /
  [`resolve_project_chm()`](https://pobsteta.github.io/nemeton/reference/resolve_project_layers.md)
  : produits drone en premier, puis LiDAR HD publié, puis `ign_mnt/` /
  `ign_mnh/` recalculés.
- `detect_ndp_from_cache()` : produits drone → NDP 2 ; `ign_*` comptés
  comme LiDAR HD.

## \[2.0.0\] - 2026-10-08

### Removed

- `croiser_parcelles_onf()` (dépréciée en 1.2.0) et ses helpers internes
  ; remplacement : `construire_ugf_onf(selection = "toutes")`.
- `import_qfield_gpkg()` (alias déprécié) ; remplacement :
  [`import_qgis_gpkg()`](https://pobsteta.github.io/nemeton/reference/import_qgis_gpkg.md).
- Argument `by_family` de
  [`normalize_indicators()`](https://pobsteta.github.io/nemeton/reference/normalize_indicators.md)
  (ignoré depuis 0.208.0).
- Helper interne `.nemeton_deprecier()` et option
  `nemeton.deprecation_verbosity`, sans usage.

## \[1.2.0\] - 2026-10-08

### Deprecated

- `croiser_parcelles_onf()` : remplacée par
  `construire_ugf_onf(selection = "toutes")` ; reste jusqu’en 2.0,
  avertit une fois par session (`deprecatedWarning`, option
  `nemeton.deprecation_verbosity`).

### Added

- [`construire_ugf_onf()`](https://pobsteta.github.io/nemeton/reference/construire_ugf_onf.md)
  : `insee` vectoriel (plusieurs communes, plusieurs départements,
  traitées ensemble) ; facultatif quand `cadastre` est fourni.
- [`construire_ugf_onf()`](https://pobsteta.github.io/nemeton/reference/construire_ugf_onf.md)
  : les parcelles hors ONF figurent dans `attr(x, "parcelles")`
  (`raison = "hors ONF"`).
- [`load_parcelles_personnes_morales()`](https://pobsteta.github.io/nemeton/reference/load_parcelles_personnes_morales.md)
  : plusieurs communes.

### Changed

- [`construire_ugf_onf()`](https://pobsteta.github.io/nemeton/reference/construire_ugf_onf.md)
  : un `cadastre` fourni n’est plus filtré sur `insee`.

## \[1.1.1\] - 2026-10-08

### Fixed

- `croiser_parcelles_onf()` : reprojection avant `st_make_valid()` ; sur
  une entrée en 4326, s2 déplaçait les sommets du cadastre de quelques
  mm (jusqu’à 14 m² d’écart de pavage par parcelle).

## \[1.1.0\] - 2026-10-08

### Added

- [`construire_ugf_onf()`](https://pobsteta.github.io/nemeton/reference/construire_ugf_onf.md)
  : UGF d’une forêt publique construites depuis le cadastre (candidates
  PCI, calage ONF, sélection DGFiP × couverture ≥ 50 %, découpage par
  accrochage, rattachements, re-pavage exact) ; `selection = "toutes"`
  pour garder la sélection de l’appelant — spec 058, experimental.
- [`caler_onf_sur_cadastre()`](https://pobsteta.github.io/nemeton/reference/caler_onf_sur_cadastre.md)
  : calage élastique de l’ONF sur les limites cadastrales —
  experimental.
- [`load_parcelles_personnes_morales()`](https://pobsteta.github.io/nemeton/reference/load_parcelles_personnes_morales.md)
  : propriétaires DGFiP par parcelle, cache national + extrait
  départemental — experimental.
- `croiser_parcelles_onf(calage_elastique = FALSE)` : calage élastique
  en option, défaut inchangé.
- `FNN` en Suggests.

## \[1.0.1\] - 2026-10-07

### Fixed

- Documentation : nombre d’indicateurs aligné sur
  [`list_indicators()`](https://pobsteta.github.io/nemeton/reference/list_indicators.md)
  (41 = 31 de base + 10 conditionnels) dans `_pkgdown.yml`, la vignette
  des familles, le README du tutoriel 01 et les commentaires de test.

## \[1.0.0\] - 2026-10-06

### Changed (BREAKING)

- Contrat d’API (spec 057) : indicateurs rendant tous `units` + colonne
  au nom du code ; `lang` et `column_name` retirés ; alias L1/L2
  supprimés ; 34 exports internes et `microclimate_run()` dé-exportés ;
  [`list_indicators()`](https://pobsteta.github.io/nemeton/reference/list_indicators.md)
  à 41 ; statut stable/experimental.
- Méthode (spec 056) : TWI en mètres et ramené à 2 m, fenêtre \[2,5 ;
  9\] (W3, F2, R3), seuil W2 9,5 ; R2 sans TRI ; N1 sans +25 ; P3 au
  diamètre seul ; site index NA hors courbe ;
  [`enrich_parcels_bdforet()`](https://pobsteta.github.io/nemeton/reference/enrich_parcels_bdforet.md)
  sans âge ni densité inventés.
- Base de suivi : schéma 1.0.0 en une migration ; bases antérieures
  refusées. FORDEAD : Python ≥ 3.11, versions figées.

### Fixed

- TWI calculé en degrés sur MNT lon/lat ; essences BD Forêt non
  reconnues.

### Removed

- Guide de l’application (vignette), repris par nemetonshiny.

## \[0.216.0\] - 2026-10-05

### Added

- [`build_ndvi_season_composite()`](https://pobsteta.github.io/nemeton/reference/build_ndvi_season_composite.md),
  [`climate_ombrothermic_indices()`](https://pobsteta.github.io/nemeton/reference/climate_ombrothermic_indices.md),
  [`aggregate_family_scores()`](https://pobsteta.github.io/nemeton/reference/aggregate_family_scores.md)
  (calculs rapatriés de l’app, audit 1.0 n° 64-66).

## \[0.215.0\] - 2026-10-05

### Added

- `read_s2_band_raster(harmonize = TRUE)`.

### Fixed

- Offset radiométrique Sentinel-2 L2A (baseline \>= 04.00) retiré à la
  lecture du cache ; clé du cache des piles versionnée ; offset déclaré
  dans le STAC local de FORDEAD (spec 055).

## \[0.214.0\] - 2026-10-05

### Changed

- `withr` en Imports (graines locales) ;
  [`list_alerts()`](https://pobsteta.github.io/nemeton/reference/list_alerts.md)
  typé sous SQLite ;
  [`db_migrate()`](https://pobsteta.github.io/nemeton/reference/db_migrate.md)
  sérialisé,
  [`db_connect()`](https://pobsteta.github.io/nemeton/reference/db_connect.md)
  décode l’URL ; CI pkgdown en lecture seule.

### Fixed

- Audit 1.0, vague 7 : ~90 constats mineurs (R5 pin, S3, familles
  pondérées, normalisation NA, taux de variation, CV, IFN domaines, CHM
  lasR, échantillonnage, SAFRAN, santé/base, RECONFORT, RAG, QGIS, docs,
  tests).

## \[0.213.0\] - 2026-10-05

### Changed

- Erreurs de validation des indicateurs via
  [`cli::cli_abort()`](https://cli.r-lib.org/reference/cli_abort.html)
  partout ; `lang` documenté inutilisé.
- [`run_fordead_dieback()`](https://pobsteta.github.io/nemeton/reference/run_fordead_dieback.md)
  : `status = "error"` quand le post-traitement ou l’insertion échoue.

### Fixed

- Moyenne géométrique pondérée avec NA ; FORDEAD sur deux tuiles MGRS ;
  garde-fou de saison RECONFORT ; `conda run --no-capture-output` ; LSMS
  sans CHM ;
  [`sanitize_chm()`](https://pobsteta.github.io/nemeton/reference/sanitize_chm.md)
  par blocs ; `local_path` RAG signalé ; tests sans Python.

## \[0.212.2\] - 2026-10-05

### Fixed

- [`map_oso_class()`](https://pobsteta.github.io/nemeton/reference/map_oso_class.md)
  / `BFC.json` : nomenclature OSO 2018+ (16 feuillus, 17 conifères),
  aucune essence hors forêt.
- Tutoriels 02 et 07 : classes OSO et masque forêt alignés.

## \[0.212.1\] - 2026-10-05

### Fixed

- T2 : repli N2 → T1 unité par unité (une unité à N2 = NA prend son T1).

## \[0.212.0\] - 2026-10-03

### Fixed

- B3 (coût, distance locale, composantes absentes, CRS), B1 (borne
  fixe).
- Nomenclature OSO commune : L1, L2, A1, RECONFORT, FR.json.
- W1 (NA sans couche), W2 (union des masques), F1 (échelle absolue), A2
  (borne absolue), A5.
- R1 (repli), R4 (appétence pondérée), R5 (surface répartie), R7 (une
  unité).
- R1 `fireexposuR` : MNT lon/lat reprojeté (allocation de ~59 600 Go),
  grille contrôlée avant `fire_exp()`, hazard élargi de `t_dist` ;
  colonnes `r1_status` et `r1_fallback_reason`.
- E1 (densité sèche), E2 (matériau annualisé), S1/S2 (emprise), T1
  (priorité à l’âge), T2 (NA).
- Douglas `PSME`, définition unique des résineux, contrôle d’unité de
  `density`, bornage Dg/N_max signalé.
- Radar, taux de variation, carte de différence, tradeoff, `class_map`.
- Plans de validation et d’échantillonnage (zone, pondération, poids
  d’inclusion, extraction).
- Réserve utile, reprojection catégorielle, E-OBS meteoland.
- RECONFORT : score, masque nuages MUSCATE, tranches sans masque.

## \[0.211.0\] - 2026-10-03

### Changed

- Release déclenchée par la réussite de R-CMD-check ; CI en échec sur
  warning.
- `ggrepel`, `signal` en Suggests ; dépendances de base déclarées.
- [`get_global_cache_dir()`](https://pobsteta.github.io/nemeton/reference/get_global_cache_dir.md)
  : variable `NEMETON_CACHE_DIR`.
- `inst/scripts/` déplacé dans `tools/`.

### Fixed

- `.Rbuildignore` : archive de 5,4 Go, `__pycache__`, `.Renviron`.
- Roxygen détachés, pages d’aide fausses, arguments non documentés.
- Non-ASCII du code, chemin Python trop long.
- DESCRIPTION et README à jour ; `docs/` et sorties de vignettes
  détrackés.

## \[0.210.0\] - 2026-10-03

### Security

- RECONFORT : plus d’[`eval()`](https://rdrr.io/r/base/eval.html) du
  `.cfg` côté Python (JSON) ; TLS vérifié pour pygeodes ;
  `zone_id`/`tiles` validés, suppression bornée au workdir créé, verrou.
- Extraction d’archives contrôlée (chemins absolus et `..` refusés).
- [`run_memory_capped()`](https://pobsteta.github.io/nemeton/reference/run_memory_capped.md)
  : URL de base hors de `call.rds`, dossier d’échange privé.
- `theia_sign_urls()` : https obligatoire, timeout, reprises.
- Corpus RAG : `local_path` sous la racine du corpus, pas de `file://`,
  `doc_id` revalidé.
- `format_citations(html)` échappé ; `project_name` validé à l’export
  QGIS.

### Fixed

- [`aggregate_plot_metrics()`](https://pobsteta.github.io/nemeton/reference/aggregate_plot_metrics.md)
  sur les arbres vivants seulement.
- [`validate_field_data()`](https://pobsteta.github.io/nemeton/reference/validate_field_data.md)
  : `tree_id` obligatoire, vraies lignes signalées.
- [`retrieve_knowledge()`](https://pobsteta.github.io/nemeton/reference/retrieve_knowledge.md)
  : modèle d’embedding vérifié, argument `api_key`.
- Export QGIS : CRS sans EPSG, remplacement atomique du `.qgz`.

## \[0.209.0\] - 2026-10-03

### Fixed

- Caches indexés sur leurs vraies entrées : ERA5 (lon/lat), microclimat
  (emprise, paramètres, PAI), vent NASA POWER, scènes S2 (emprise),
  RECONFORT `.done` (fenêtre AOI), diversité spectrale, MNT/MNH LiDAR.
- Écritures atomiques et caches illisibles supprimés : IFN, INSEE, ERA5,
  COG FAST, PDF du corpus.
- E-OBS : étés incomplets écartés, blocs CDS multiples, erreurs
  explicites ; tendances par décennie partout ; ombrothermique sur mois
  complets.
- BILJOU : `lai_max` NA remplacé, unités SAFRAN manquantes signalées,
  `years` validé.
- Transactions : zones, placettes, validations terrain ; migration 0007
  gardée ;
  [`prune_orphan_zone_caches()`](https://pobsteta.github.io/nemeton/reference/prune_orphan_zone_caches.md)
  protégé ; stade de validation inconnu refusé ; purge des alertes
  `pending` sur un run sans alerte.

### Security

- URL signées et mots de passe de base retirés des messages et journaux.

## \[0.208.0\] - 2026-10-02

### Fixed

- B2 ne fabrique plus de score depuis la diversité du lot et le numéro
  de ligne ; mesure sur CHM / MNH / NDVI, NA sinon.
- R3 sans `climate_data` : plus de série simulée ni de `set.seed(42)`
  global ; topographie seule.
- [`indice_priorite_regen()`](https://pobsteta.github.io/nemeton/reference/indice_priorite_regen.md)
  : exposition depuis `sensibilite_score`, plus le z-score.
- [`volume_mobilisable()`](https://pobsteta.github.io/nemeton/reference/volume_mobilisable.md)
  : `taux x horizon` plafonné par P1 (plus P1 x flux).
- Données de chasse : codes département normalisés (« 03 »).
- [`nemeton_compute()`](https://pobsteta.github.io/nemeton/reference/nemeton_compute.md)
  : composites (T2, E2, N3) calculés en dernier sur les codes courts ;
  B1/B3 alimentés depuis `layers`.
- [`create_family_index()`](https://pobsteta.github.io/nemeton/reference/create_family_index.md)
  : colonne brute prioritaire, `_norm` seul = score final ;
  `normalize_indicators(by_family)` ignoré (double normalisation).
- Tuile MGRS lue par motif (orbite en CDSE).
- [`cluster_parcels()`](https://pobsteta.github.io/nemeton/reference/cluster_parcels.md)
  : famille sans variance écartée au lieu de planter.
- Re-run FORDEAD/RECONFORT : alertes validées sur le terrain conservées.
- `%||%` importé depuis rlang (R \< 4.4).

## \[0.207.1\] - 2026-10-02

### Fixed

- RECONFORT : un nouveau run sur une zone déjà calculée recalcule la
  classification IOTA² au lieu de resservir l’ancienne mosaïque
  (`-restart` sautait toutes les tâches d’un run terminé).

## \[0.207.0\] - 2026-10-02

### Fixed

- P2 en mode CHM (indice de station en mètres) normalisé contre 40 m au
  lieu de 15 : colonne `p2_status`, argument `statut` de
  [`normalize_indicator()`](https://pobsteta.github.io/nemeton/reference/normalize_indicator.md),
  lu par
  [`create_family_index()`](https://pobsteta.github.io/nemeton/reference/create_family_index.md).

## \[0.206.0\] - 2026-10-01

### Changed

- [`ifn_production_domaines()`](https://pobsteta.github.io/nemeton/reference/ifn_production_domaines.md)
  : variance du domaine calée selon sa surface (au lieu du σᵥ² national)
  ; `nature = "prediction"` pour un domaine sans placette ; colonnes
  `predicteur`, `variance_domaine` et `hors_calibrage`.

### Added

- [`ifn_covariables_domaines()`](https://pobsteta.github.io/nemeton/reference/ifn_covariables_domaines.md)
  ; prédicteur hybride pour PV (`covariables = …`) ; attribut
  `vcov_beta`
  d’[`estimer_fay_herriot()`](https://pobsteta.github.io/nemeton/reference/estimer_fay_herriot.md).
- Tables de coefficients, de calibrage par échelle et de covariables par
  SER.

## \[0.205.0\] - 2026-10-01

### Added

- [`ifn_production_domaines()`](https://pobsteta.github.io/nemeton/reference/ifn_production_domaines.md)
  : production IFN de domaines quelconques (estimateur composite à σᵥ²
  national, GVF, part des placettes en bordure).
- Tables `ifn_production_placettes.csv.gz` et
  `ifn_production_modele.csv`.

## \[0.204.0\] - 2026-10-01

### Added

- [`indicateur_e1_bois_energie()`](https://pobsteta.github.io/nemeton/reference/indicateur_e1_bois_energie.md)
  : mode flux (`production_field`, `taux_mobilisation` sans défaut,
  `"ifn_ser"`), colonne `E1_mode`, détection du cas dégénéré (récolte
  observée).
- [`localiser_ser()`](https://pobsteta.github.io/nemeton/reference/localiser_ser.md)
  : code SER par plus grande intersection (WFS INRAE).

## \[0.203.0\] - 2026-10-01

### Added

- [`ifn_volume_reference()`](https://pobsteta.github.io/nemeton/reference/ifn_volume_reference.md)
  /
  [`completer_volume_ifn()`](https://pobsteta.github.io/nemeton/reference/completer_volume_ifn.md)
  : `methode = "fay_herriot"` (FH poolé essence × SER, échelle log,
  GVF), provenance `"ifn_fh_ser"`. Table
  `inst/extdata/ifn_volume_fh_ser.csv`.

### Changed

- [`estimer_fay_herriot()`](https://pobsteta.github.io/nemeton/reference/estimer_fay_herriot.md)
  : REML sans matrice n × n ; erreurs explicites sur divergence et
  valeurs non finies.

## \[0.202.0\] - 2026-10-01

### Added

- `indicateur_p2_station(source = "ifn_fh")` : production IFN de la SER
  (Fay-Herriot), colonnes `P2_rse` / `P2_provenance` / `P2_nature`
  (opt-in).
- [`ifn_taux_prelevement_production()`](https://pobsteta.github.io/nemeton/reference/ifn_taux_prelevement_production.md)
  : ratio prélèvement/production par SER, définitions IGN et vidange.
- [`ifn_production_reference()`](https://pobsteta.github.io/nemeton/reference/ifn_production_reference.md)
  : arguments `niveaux` et `min_plac`, attributs `prel` /
  `prel_vidange`.

## \[0.201.0\] - 2026-10-01

### Changed

- Production IFN
  ([`ifn_production_ser()`](https://pobsteta.github.io/nemeton/reference/ifn_production_ser.md))
  : PV avec croissance en hauteur (allométrie H ~ D^beta estimée dans
  l’IFN) et production des arbres coupés entre deux passages. Contrôle
  national 97 % de l’IGN (78 % en v0.200.0).

### Added

- Attributs `"prel"` (codes de coupe 6 et 7) et `"prel_vidange"`
  (code 6) dans `ifn_production_ser.csv`, par SER/GRECO/national ×
  campagne × groupe.

## \[0.200.0\] - 2026-10-01

### Added

- [`estimer_fay_herriot()`](https://pobsteta.github.io/nemeton/reference/estimer_fay_herriot.md)
  : estimateur Fay-Herriot (EBLUP + MSE REML), implémentation maison,
  égal à [`sae::mseFH()`](https://rdrr.io/pkg/sae/man/mseFH.html) à
  1e-14 (spec 054, ADR-016).
- [`ifn_production_ser()`](https://pobsteta.github.io/nemeton/reference/ifn_production_ser.md)
  /
  [`ifn_production_reference()`](https://pobsteta.github.io/nemeton/reference/ifn_production_reference.md)
  : production biologique IFN (PG, PV) par SER × campagne, recalculée
  depuis IR5, estimée par Fay-Herriot (covariables FORMS-T + altitude +
  GRECO). Table `inst/extdata/ifn_production_ser.csv`, construite par
  `data-raw/build_ifn_production.R`.
- `sae` en `Suggests` (test d’égalité uniquement).

## \[0.199.2\] - 2026-09-23

### Fixed

- [`segment_houppiers()`](https://pobsteta.github.io/nemeton/reference/segment_houppiers.md)
  : échec « st_crs(x) == st_crs(y) » sous un plan `future` à \>= 2
  workers (lidR convertissait le CHM en
  [`raster::raster`](https://rdrr.io/pkg/raster/man/raster.html), CRS
  PROJ4). lidR reçoit une copie `stars`, les sommets son CRS exact.

## \[0.199.1\] - 2026-09-23

### Fixed

- [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md)
  : trois messages
  [`cli::format_inline()`](https://cli.r-lib.org/reference/format_inline.html)
  affichaient un `\` de continuation parasite (assemblage par
  [`paste0()`](https://rdrr.io/r/base/paste.html)).

## \[0.199.0\] - 2026-09-23

### Changed

- Couche `probability` des manifestes RECONFORT = P(atteinte) (somme des
  bandes 2..n, 0–1000), dérivée dans `p_atteinte_<source>.tif`.

### Fixed

- [`reconfort_cache_manifest()`](https://pobsteta.github.io/nemeton/reference/reconfort_cache_manifest.md)
  /
  [`reconfort_layer_manifest()`](https://pobsteta.github.io/nemeton/reference/reconfort_layer_manifest.md)
  : `include_range = TRUE` calcule la plage (`minmax(compute = TRUE)`)
  des rasters iota2 sans statistiques, sans avis `terra`.
- `repair_iota2_env.sh` \#12 : `probamap` d’iota2 en `uint16` (les
  probabilités 0–1000 étaient écrêtées à 255, score compressé 24–58).
  Garde-fou au lancement de
  [`run_reconfort_dieback()`](https://pobsteta.github.io/nemeton/reference/run_reconfort_dieback.md),
  signalement des cartes écrêtées dans les manifestes.

## \[0.198.0\] - 2026-09-23

### Added

- `build_index_stack(cache_result = FALSE, result_cache_dir = NULL)` :
  cache disque adressé par contenu (indice, scènes, taille + mtime des
  bandes, polygone de masque), relecture identique au calcul, LRU
  `nemeton.index_stack_keep` (8). Mesuré sur 327 scènes : 15 s (calcul +
  écriture, 233 Mo) → 0,05 s.

### Fixed

- [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  : nom du masque adressé par contenu
  (`fast_alert_<INDEX>_<mode>_<hash16>.tif`) au lieu d’un horodatage à
  la seconde — deux masques distincts calculés dans la même seconde
  s’écrasaient. Pas de réécriture d’un masque identique ; écriture
  atomique.
- [`read_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_mask.md)
  : « le plus récent » par mtime ; `run_id` accepte le suffixe adressé
  par contenu ; `%` échappé dans l’aide de `run_id`.

## \[0.196.0\] - 2026-09-14

### Added

- `run_reconfort_dieback(cancel_path=)` : annulation coopérative par
  fichier flag, alignée sur FAST
  ([`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md))
  et FORDEAD
  ([`run_fordead_dieback()`](https://pobsteta.github.io/nemeton/reference/run_fordead_dieback.md)).
  Scrutation aux **frontières de phase** seulement (IOTA2 chunke côté
  Python, R n’a pas de boucle à scruter) ; événement de progression
  `reconfort:cancelled` ; résultat `status = "cancelled"` portant la
  dernière phase terminée dans `phase`.
- `.signal_cancel_reconfort()` (interne, `R/cancel.R`).

### Changed

- Un run RECONFORT annulé conserve son répertoire de travail même avec
  `keep_workdir = FALSE` : ce qui a été produit reste exploitable par un
  re-run `skip_ingest = TRUE`.

## \[0.192.1\] - 2026-08-27

### Fixed

- **Diagramme de la fiche C1 invisible sur gh-pages** : les lignes vides
  à l’intérieur du bloc `<svg>` terminaient le bloc HTML brut de pandoc,
  qui rendait la suite en markdown (balises jetées, textes du SVG en
  paragraphes).

### Added

- **Un diagramme « entrées → calcul → aval » dans chacune des 41 fiches
  indicateurs** (40 n’en avaient aucun), avec les pièges du § 4 portés
  en bas de figure.
- `data-raw/fiche_diagrams.R` + `data-raw/fiche_diagrams_data.R` :
  générateur et données des diagrammes, injection idempotente entre
  marqueurs, garde-fou contre toute ligne vide dans le SVG produit.

## \[0.192.0\] - 2026-08-27

### Added

- **Fiche indicateur C1 « Biomasse carbone »**
  (`vignettes/fiche-c1-biomasse_fr.Rmd`, article pkgdown) : les cinq
  chemins de
  [`indicateur_c1_biomasse()`](https://pobsteta.github.io/nemeton/reference/indicateur_c1_biomasse.md)
  dans leur ordre de priorité réel, le calcul par niveau NDP, un exemple
  chiffré par chemin, un schéma entrées → cascade → livrables, et les
  pièges connus.
- **Colonnes `doc_url` / `doc_lang` / `doc_url_fr` / `doc_url_en` dans
  [`indicator_labels()`](https://pobsteta.github.io/nemeton/reference/indicator_labels.md)**
  : URL absolue de la fiche d’un indicateur dans la langue demandée,
  `NA` quand il n’en a pas. La base d’URL vient du champ `URL` du
  `DESCRIPTION` — l’aval n’a ni URL, ni liste d’indicateurs documentés,
  ni langue à coder en dur ; il teste
  [`is.na()`](https://rdrr.io/r/base/NA.html).
- **Repli de langue explicite** : une fiche absente dans la langue
  demandée est servie dans l’autre plutôt que masquée, et `doc_lang` dit
  laquelle — une interface peut le signaler au lieu d’ouvrir du français
  sans prévenir.
- **`INDICATOR_FAMILIES$<famille>$indicator_docs`** : point de
  déclaration d’une fiche, `list(<CODE> = list(fr = ..., en = ...))`.
  Ajouter ou traduire une fiche est une opération purement cœur.
- Brief app `specs/052-fiche-indicateur-c1/brief-nemetonshiny.md` (icône
  « fiche » à côté du « i », onglet Familles d’indicateurs).
- **Fiches des 40 autres indicateurs** (`vignettes/fiche-*_fr.Rmd`) :
  les 41 indicateurs des 12 familles sont documentés, chacun avec ses
  chemins de calcul réels, son comportement par NDP, des exemples
  chiffrés et ses pièges.
- Composant **Fiches indicateurs** dans le menu pkgdown, groupé par
  famille.

### Documented

- **Le sens de `L1` est lu à l’envers par la normalisation** — le
  calcul, l’infobulle et
  [`indicateur_n3_naturalite()`](https://pobsteta.github.io/nemeton/reference/indicateur_n3_naturalite.md)
  disent « haut = défavorable », la normalisation dit « haut = bon ».
  Non corrigé, écart n° 8 du `PLAN.md`.
- **Le motif « constante silencieuse »** dans huit indicateurs (B3, R3,
  L1, R1, T1, T2, W1) : une composante manquante remplacée par 50 — ou
  par 0 — sans avertissement.

### Changed

- Entrée « Fiche C1 » dans le menu Articles de `_pkgdown.yml`. \##
  \[0.191.1\] - 2026-08-27

### Fixed

- **Un CHM dégénéré rendait une couche vide sans diagnostic.**
  [`segment_houppiers()`](https://pobsteta.github.io/nemeton/reference/segment_houppiers.md)
  ne distinguait pas « aucun arbre ici » de « modèle de hauteur en panne
  ». Le garde-fou `chm_suspect` (v0.109.0) vivait dans
  `R/synthetic_inventory.R` ; porté ici pour les quatre algorithmes,
  avec `attr(x, "chm_suspect")` estampillé sur la sortie, couche vide
  comprise. Règle resserrée : le maximum doit tomber sous 10 % du
  plancher (et non simplement sous le plancher), pour ne pas signaler un
  gaulis légitime.

## \[0.191.0\] - 2026-08-27

### Added

- **`segment_houppiers(algorithme = "lsms")`** (spec 051) : délimitation
  de houppiers par Large-Scale Mean-Shift (OTB) sur orthophoto, **bornée
  par un budget de calcul**. LSMS coûte ~70× la voie CHM à surface égale
  (160,5 s contre 2,3 s sur 4 ha) : le garde-fou porte sur les
  **pixels** et refuse avant d’appeler OTB, en disant combien tient dans
  le budget. Défaut 10 min = 3,4 Mpx, soit 13,6 ha à 0,20 m mais 84,9 ha
  à 0,50 m.
- **`usage = "martelage"` / `"couvert"`** : le premier exige le CHM et
  remplit `h_max` par zonale ; le second assume l’absence de hauteur et
  n’expose pas la colonne (absente, pas `NA`).
- **`lsms_duree_estimee()` / `lsms_budget_pixels()`** (exportées),
  exactement inverses l’une de l’autre.
- Défaut LSMS calibré `15/20/700` contre la voie CHM (écart −0,15 m sur
  le diamètre équivalent médian), et non les `5/15/50` du CookBook OTB
  qui sur-segmentent d’un facteur 15.

## \[0.190.0\] - 2026-08-27

### Fixed

- **ERA5 : une année interrompue était irrécupérable.** `request_era5()`
  s’arrête quand le `.zip` cible existe (`overwrite = FALSE` par défaut)
  et les `.zip` ne sont pas purgés après extraction : un run tué au mois
  7 faisait échouer les runs suivants sur le mois 1. Le cœur découpe la
  boucle, saute les mois dont le `.nc` est là, et fusionne lui-même sous
  le nom exact de mcera5 (`era5_<annee>_<annee>.nc`).
- **`min_surface_ha` ne voyait pas les échardes qu’il visait.** Le seuil
  était comparé à la surface de la **ligne**, or `ten` est fondu à une
  ligne par (UGF × parcelle cadastrale) et `reste` à une ligne par
  parcelle : un multipolygone de 10 ha n’est jamais une écharde, et se
  disloquait en morceaux de moins de 100 m² dès que le consommateur
  normalisait en parties simples. Le seuil s’applique désormais aux
  **parties**. Défaut symétrique sur les tènements, que le brief n’avait
  pas vu. Couchey (21 parcelles) : 44 morceaux sous 100 m² → **0**,
  pavage inchangé au m² (529,729626 ha).
- **L’écharde rejoint la plus longue frontière partagée**, pas le plus
  gros fragment : l’union de deux polygones qui se touchent est *un*
  polygone, qui survit à une normalisation en parties simples. Repli
  historique conservé quand rien ne touche l’écharde.
- **B4 lisait `shannon_sd.tiff` au lieu de `shannon_mean.tiff`.**
  `.find_diversity_raster()` départageait les candidats par longueur de
  nom et le fichier d’écart-type est plus court de deux caractères ;
  l’indicateur rapportait la dispersion intra-fenêtre du Shannon. Sur le
  run de référence (spec 028 §10) les 30 UGF tenaient entre 3,5 et 5,4
  / 100. La sélection écarte désormais les cartes de dispersion (`_sd`,
  `_var`, `_cv`, `_se`…) avant tout départage et préfère une carte
  `_mean` explicite.
- **L3 moyennait des coordonnées d’ordination.** `beta.tiff` porte les
  trois premiers axes d’une PCoA de la dissimilarité Bray-Curtis — des
  coordonnées signées centrées sur zéro. La moyenne des bandes mesurait
  une *position*, sans signification de diversité, et le clamp
  `[0, 100]` posait 16 UGF sur 30 à exactement 0. L3 est désormais la
  dispersion multivariée de l’unité autour de son propre centroïde
  (*betadisper* d’Anderson).
- **Bornes de normalisation B4/L3 recalibrées** (spec 028 D3) : B4 sur
  `[0, log(10)]` (dix spectral species effectives par hectare) au lieu
  de `[0, log(50)]` ; L3 sur `[0, 0.5]` de la dispersion PCoA au lieu de
  `[0, 1]`. Les deux clampent. Calibrations **mono-scène** — D3 reste
  ouverte.
- Tooltips B4 et L3 : la grandeur et son échelle sont nommées.

### Changed

- **ERA5 : un événement de progression par MOIS**
  (`regen_expo:era5_mois`, avec `category` / `year` / `mois_i` /
  `mois_n`). `emit` n’était appelé qu’une fois par année — « 1/1 » puis
  1 h 36 de silence, sur ~3 h 15 de téléchargement CDS par run.
  `category` descend désormais jusqu’au téléchargement ; l’événement
  annuel `regen_expo:era5` est conservé ; `emit = NULL` reste un no-op.

### Added

- `indicateur_l3_het_spectrale(min_windows = 3L)` : sous trois fenêtres
  couvertes la dispersion est dégénérée et l’unité vaut `NA` plutôt
  qu’un zéro qui se lirait « unité homogène ». Toute valeur inférieure à
  3 est relevée à 3.
- Spec 028 §10 : le run de référence (tuile T31UFQ, scène
  `S2A_MSIL2A_20170814`, 649 fenêtres, 30 UGF) et ses mesures, consignés
  pour rendre possible la comparaison avec un second massif.

> **Note de dette** : ce fichier n’avait plus été tenu depuis la
> `[0.175.0]`. Les versions 0.176.0 à 0.189.1 ne sont documentées que
> dans `NEWS.md`.

## \[0.175.0\] - 2026-08-17

### Added

- **`r5_applicabilite(units, bdforet, ...)`** (exportée) : dit avant
  tout calcul si R5 s’applique et par quelle méthode, depuis les seules
  parcelles cadastrales (essence dérivée de la BD Forêt V2 au besoin).
  `status` ∈
  `{"eligible_fordead", "eligible_fordead_out_of_calibration", "eligible_reconfort", "no_species", "not_applicable"}`,
  routage **par unité** (`per_unit`). Sépare le critère espèce du
  critère géographique : hors des cinq départements de calibration
  ONF/DSF 2024 (88, 39, 01, 73, 74), un sapin pectiné reste calculable,
  avec ses classes de confiance extrapolées. Couvre la route RECONFORT
  (chêne / châtaignier / pin sylvestre), que
  [`check_fordead_validity()`](https://pobsteta.github.io/nemeton/reference/check_fordead_validity.md)
  ignore — d’où son « non calculable » erroné sur un projet feuillus.
- **`a5_applicabilite(units, lst = NULL, ...)`** (exportée) : pendant du
  précédent pour A5. Verdict à deux niveaux — emprise (une requête
  catalogue, zéro téléchargement) ou par unité quand le raster LST est
  déjà en cache. `status` ∈
  `{"eligible", "eligible_partial", "no_coverage", "no_reference", "no_credentials", "error"}`
  ; `eligible_partial` nomme le cas d’un axe A5 à moitié vide,
  `no_reference` sépare le défaut de géométrie du défaut de couverture.

## \[0.174.0\] - 2026-08-16

### Fixed

- **C1 biomasse LiDAR** : `zmean` est extrait des seules cellules de
  canopée (\> 2 m). `pzabove2` portant déjà la fraction de couvert, un
  `zmean` calculé sur toute l’unité comptait les trouées deux fois.
  Facteur 10 à 14 sur des peuplements ouverts (Fordead : 0,138 → 1,913
  tC/ha sur la parcelle 1). Une unité sans canopée donne 0, pas `NA`.
- **Codes courts non normalisés** : `normalize_indicator("P1", 400)`
  rendait 100 au lieu de 50 — les règles sont indexées sur les noms
  longs, alors que la convention des codes courts est celle de la valeur
  brute (`massif_demo_units` : C1 en tC/ha, S3 en habitants). Les deux
  écritures suivent désormais la même règle.
- Motif de sélection des codes courts ancré (`^S[0-9]+(_norm)?$`) : la
  famille S agrégeait S3 **et** ses colonnes de diagnostic `S3_5km` /
  `S3_10km` / `S3_20km`, soit quatre fois la même population.
- [`create_family_index()`](https://pobsteta.github.io/nemeton/reference/create_family_index.md)
  : la préférence pour les colonnes `_norm` s’applique enfin (elle
  cherchait dans les colonnes sélectionnées, où un `_norm` n’entre
  jamais). Une colonne `_norm` retenue est écrêtée, pas re-normalisée.

### Added

- [`create_family_index()`](https://pobsteta.github.io/nemeton/reference/create_family_index.md)
  avertit quand une colonne hors `[0, 100]` est agrégée sans règle de
  normalisation (repli naïf = écrêtage silencieux). Le message nomme la
  colonne et la famille.
- `specs/brief-nemetonshiny-c2-ndvi-sentinel2.md` : brief app pour
  calculer C2 depuis Sentinel-2 L2A au lieu de l’ortho IRC WMS.

## \[0.173.1\] - 2026-08-16

### Fixed

- **SUFOSAT était inatteignable** : l’entrée `sufosat` de `FR.json`
  déclarait `stac_collection` / `stac_collection_status` /
  `stac_api_service` à la racine de l’entrée, alors que le résolveur lit
  `access$stac_collection`. Conséquence : cache `layers/sufosat/` vide
  et T3 (coupes rases) `NA` en silence. Les deux produits nationaux
  (`..._dates_v3_set25.tif`, `..._prob_v3_set25.tif`) se résolvent à
  nouveau.

### Added

- Garde-fou de schéma (`test-datasources-stac-schema.R`) : aucune source
  ne peut déclarer ses champs STAC hors de `access`, dans aucun fichier
  pays.
- `inst/REFERENCES.md` : référence de méthode SUFOSAT (rapport final
  SuFoSat, Planells / CNES / ADEME 2024 — TropiSCO adapté, ombres radar
  Sentinel-1).
- **`theia_source_status(source_key, aoi)`** (exportée) : dit si une
  source Theia est lisible sur une emprise et, sinon, pourquoi —
  `reason` ∈
  `{"ok", "unknown_source", "no_stac_collection", "no_asset_over_aoi", "no_credentials", "error"}`,
  clé stable destinée à être traduite en aval. Aucun téléchargement.
  Deux tests contre le catalogue réel.
- Colonne **`a5_status`** sur
  [`indicateur_a5_rafraichissement()`](https://pobsteta.github.io/nemeton/reference/indicateur_a5_rafraichissement.md)
  (`calculated` / `skipped_no_lst` / `skipped_no_reference`), par unité,
  sur le modèle de `r5_status` : distinguer « pas de données ici » de «
  source cassée ».
- Brief de câblage app :
  `specs/032-regulation-thermique-albedo-lst/brief-nemetonshiny-a5-diagnostic.md`.

## \[0.173.0\] - 2026-08-16

### Added

- `indicateur_r1_feu(fire_exp_weights = c(exposure = 0.5, slope = 0.25, climate = 0.25))`
  : le chemin `fireexposuR` module l’exposition par la pente et la
  sécheresse climatique. Une composante indisponible sort du calcul et
  son poids est redistribué au prorata ; les poids retenus sont
  journalisés. `c(exposure = 1)` restitue l’exposition brute.

### Changed

- La pente du chemin `fireexposuR` est dérivée de la grille du `hazard`
  (30 m) et non du MNT plein format — résolution des modèles de
  propagation, et le chemin reste rapide.
- Composantes pente et climat factorisées (`.r1_slope_factor`,
  `.r1_climate_factor`), partagées par les deux chemins de R1.

### Fixed

- La composante climatique passe de
  [`terra::extract()`](https://rspatial.github.io/terra/reference/extract.html)
  à `safe_extract()` : un raster WorldClim en EPSG:4326 face à des
  unités en Lambert-93 passait jusqu’ici sans bruit (même famille de
  piège que la BD Forêt en v0.172.1).

## \[0.172.1\] - 2026-08-16

### Fixed

- **R1 feu valait 0 sur toutes les unités** quand la BD Forêt et le MNT
  n’étaient pas dans le même CRS (projet Fordead : BD Forêt en EPSG:4326
  du WFS IGN, MNT LiDAR HD en EPSG:2154).
  [`terra::rasterize()`](https://rspatial.github.io/terra/reference/rasterize.html)
  ne reprojette pas et n’échoue pas non plus : il rend un raster
  tout-à-`background`. Nouveau helper interne `safe_rasterize()`
  (pendant de `safe_extract()`) qui aligne le CRS.
- Un `hazard` sans aucune cellule de combustible bascule désormais sur
  le repli `slope + species + climate` avec un avertissement, au lieu de
  rendre 0 : une emprise disjointe est une absence de donnée, pas un
  risque nul.

## \[0.172.0\] - 2026-08-16

### Added

- `indicateur_r1_feu(fire_exp_res = 30)` : borne (m) de la résolution de
  travail du seul chemin `fireexposuR`. `NULL` retombe sur
  `dem_target_res`, soit le comportement d’avant le correctif.

### Fixed

- **R1 feu ne prend plus des heures sur un MNT LiDAR.** La fenêtre
  annulaire de `fire_exp()` est matérialisée en cellules : à 2 m et
  `t_dist = 500 m` elle pèse 501 × 501 poids, soit ~52 000× le coût du
  30 m pour lequel `fireexposuR` est calibré. Sur le projet Fordead
  (mosaïque `lidar_mnt` 8000 × 10000 à 0,5 m) l’indicateur tournait
  depuis \> 75 min ; il rend la main en **3,2 s**. La borne ne
  sur-échantillonne jamais (BD ALTI 25 m, MNT 100 m laissés tels quels)
  et n’affecte pas le repli `slope + species + climate`.
- L’agrégation du MNT au `.topo_target_res()` (2 m) n’est plus payée
  quand le chemin `fireexposuR` aboutit : le `hazard` est agrégé une
  seule fois, du natif vers 30 m. Le log porte le contexte
  `R1/fire_exp`.

## \[0.171.0\] - 2026-08-14

### Added

- [`indicator_families()`](https://pobsteta.github.io/nemeton/reference/indicator_families.md)
  /
  [`indicator_labels()`](https://pobsteta.github.io/nemeton/reference/indicator_labels.md)
  renvoient désormais **les deux langues en permanence**
  (`labels_fr`/`labels_en`, `tooltips_fr`/`tooltips_en`,
  `label_fr`/`label_en`, `tooltip_fr`/`tooltip_en`) ; `lang` ne pilote
  plus que les colonnes de confort. Plus besoin de deux appels pour un
  consommateur bilingue.
- Champ `description` par famille (+ `description_fr` /
  `description_en`), à jour du contenu réel des 12 familles.
- Colonne `family_column` dans les deux accesseurs : le nom de la
  colonne de score de famille produite par
  [`create_family_index()`](https://pobsteta.github.io/nemeton/reference/create_family_index.md).
- [`get_famille_col()`](https://pobsteta.github.io/nemeton/reference/get_famille_col.md)
  et
  [`get_famille_code()`](https://pobsteta.github.io/nemeton/reference/get_famille_code.md)
  exportées et vectorisées (validation explicite des codes ; `NA` pour
  une colonne non-famille).

### Changed

- `_pkgdown.yml` : les deux accesseurs de famille rejoignent la section
  « Table des familles d’indicateurs ».

## \[0.170.0\] - 2026-08-14

### Added

- `indicator_families(codes = NULL, lang = c("fr", "en"))` : accesseur
  public de la table des 12 familles (`code`, `name`, `name_fr`,
  `name_en`, `icon`, `color`, colonnes-listes `indicators`,
  `column_names`, `labels`, `tooltips`). Ordre canonique garanti
  `C B W A F L T R S P E N`, fonction pure.
- `indicator_labels(codes = NULL, lang = c("fr", "en"))` : la même table
  à plat, une ligne par indicateur (`family`, `code`, `column_name`,
  `label`, `tooltip`), pour bâtir un lookup colonne → libellé en aval.
- Tests verrouillant l’API : ordre et effectif des familles, noms non
  vides en FR et EN, appariement positionnel `indicators` ↔︎
  `column_names`, convention `<code><n>`, croisement historique F/L, et
  surtout le lien table ↔︎ moteur (chaque colonne déclarée est produite
  par une fonction exportée et normalisée par une règle explicite).

### Changed

- `_pkgdown.yml` : nouvelle section « Table des familles d’indicateurs
  ».

## \[0.169.0\] - 2026-08-07

### Fixed

- Résolution de travail du MNT bornée avant tout calcul dérivé du
  terrain : un MNT LiDAR HD à 0,5 m (120 M cellules sur Dabo) faisait
  empiler ~10 Go de rasters intermédiaires et `systemd-oomd` tuait la
  session R pendant R2. Nouvel interne `.dem_working_res()` ;
  `.twi_aggregate_dem()` en devient un alias.
- R3 : `dem_target_res` est propagé à
  `get_or_compute_twi(twi_target_res =)` (idem W2/W3/F2, et
  `calculate_twi_terra()` sur le chemin `method = "d8"` de W3). Les
  grilles terrain et TWI coïncident, la branche `resample` qui remontait
  un TWI grossier vers la grille fine n’est plus empruntée (1,36 pt
  d’écart de score contre 0,50 pt grilles alignées, mesuré à 5 m).
- Clé du cache TWI indexée sur la résolution **effective** et non la
  cible demandée : deux réglages qui aboutissent à la même grille
  partagent l’entrée.
- `aspect_risk` de R3 calculé en une passe par
  [`terra::app()`](https://rspatial.github.io/terra/reference/app.html)
  au lieu de quatre `SpatRaster` temporaires pleine taille (résultat
  identique, NA compris).
- `.eobs_point_vect()` ne reprojette plus le point du clic quand le CRS
  du raster est déjà celui du clic : l’opération PROJ 4326 → 4326 était
  sans effet et échouait sur un runtime à PROJ dégradé.

### Changed

- Nouvel argument `dem_target_res` sur
  [`indicateur_r1_feu()`](https://pobsteta.github.io/nemeton/reference/indicateur_r1_feu.md),
  [`indicateur_r2_tempete()`](https://pobsteta.github.io/nemeton/reference/indicateur_r2_tempete.md),
  [`indicateur_r3_secheresse()`](https://pobsteta.github.io/nemeton/reference/indicateur_r3_secheresse.md),
  [`indicateur_w2_zones_humides()`](https://pobsteta.github.io/nemeton/reference/indicateur_w2_zones_humides.md),
  [`indicateur_w3_humidite()`](https://pobsteta.github.io/nemeton/reference/indicateur_w3_humidite.md),
  [`indicateur_f2_erosion()`](https://pobsteta.github.io/nemeton/reference/indicateur_f2_erosion.md),
  [`indicateur_s1_routes()`](https://pobsteta.github.io/nemeton/reference/indicateur_s1_routes.md),
  [`indicateur_s2_bati()`](https://pobsteta.github.io/nemeton/reference/indicateur_s2_bati.md).
  `NULL` conserve la résolution native. À garder identique sur
  W2/W3/F2/R3 (clé du cache TWI).
- Résolution de travail topographique portée de 10 m à **2 m** et
  exposée comme réglage paquet : `options(nemeton.topo_target_res = )` /
  `NEMETON_TOPO_TARGET_RES`, défaut `.topo_target_res()` sur les huit
  indicateurs. Les scores des projets à MNT LiDAR bougent de l’ordre du
  point /100 et les caches TWI existants sont recalculés une fois.
- `.onLoad` pose un plafond mémoire terra **absolu** `memmax = 3` (Go)
  en plus de `memfrac` : identique sur toutes les machines, adaptatif
  (spill seulement au-delà du plafond), donc gratuit au point de
  fonctionnement normal. Réglable via `options(nemeton.terra_memmax = )`
  / `NEMETON_TERRA_MEMMAX`, `-1` pour revenir au comportement terra.

## \[0.162.0\] - 2026-07-16

### Added

- [`regen_rank_species()`](https://pobsteta.github.io/nemeton/reference/regen_rank_species.md)
  and `regen_rank_to_wide()` — deterministic per-UGF top-N regeneration
  species ranking (spec 039). Suitability aggregates heat/dryness
  (reusing
  [`indice_priorite_regen()`](https://pobsteta.github.io/nemeton/reference/indice_priorite_regen.md)),
  late frost (station pressure × per-species `frost_late`, which
  differentiates species), and an optional shade axis (per-UGF canopy
  density via `cover_col` or a Beer-Lambert–converted `lai_col`, vs
  `shade_tol`). Propagates `confidence`, excludes invasives by default,
  NA-safe.

## \[0.161.0\] - 2026-07-16

### Changed

- Normalisation 0-100 de tous les indicateurs (spec 038).
  [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md)
  persiste `sensibilite_score` (R6 borné 0-100, high = favorable)
  réutilisant les échelles de
  [`indicateur_r6_sensibilite()`](https://pobsteta.github.io/nemeton/reference/indicateur_r6_sensibilite.md),
  en parallèle du z-score `sensibilite` gardé pour le rang.
  [`normalize_indicator()`](https://pobsteta.github.io/nemeton/reference/normalize_indicator.md)
  gagne des cases explicites R6/R7 (passthrough clamp, pas d’inversion)
  et un garde-fou (`.NORMALIZE_NATIVE_0_100`) qui avertit si un
  indicateur connu retombe sur le repli naïf. Rétro-compatible.

## \[0.160.0\] - 2026-07-15

### Added

- `eobs_summer_series(stack, point)`,
  `eobs_monthly_climatology(daily, point, var, years)` and
  `eobs_trend_fit(series)` — point accessors behind the E-OBS regional
  context map, for the click-to-inspect chart panel (spec 036). Summer
  per-year series, monthly climatology for the ombrothermic
  (Gaussen-Bagnouls) diagram, and the per-decade trend fit (matching the
  mapped slope). Pure terra extraction, no acquisition; app wiring left
  as a brief (spec 036 §6-7).

## \[0.159.0\] - 2026-07-15

### Added

- `eobs_bivariate_n()` exports the per-axis class count of the E-OBS
  bivariate map (currently 5 → 5×5 = 25 classes). Lets a consumer detect
  a cached bivariate raster written under an older scheme (3×3) and
  recompute it instead of serving it stale — the cache meta already
  carries the writing N in `palette$ncol`. App wiring:
  `specs/034-eobs-source/brief-nemetonshiny-bivariate-cache.md`.

## \[0.158.0\] - 2026-07-15

### Added

- [`run_memory_capped()`](https://pobsteta.github.io/nemeton/reference/run_memory_capped.md)
  gains `package = "nemeton"` and `options = NULL`. The child now
  resolves `fun` with `get(fun, asNamespace(package))` (reaching
  internal functions of any package, not just `nemeton` exports) and
  sets the given session `options` before the call. This lets the
  memory-capped runner wrap an app-side worker such as
  `nemetonshiny:::run_regeneration_engine`, whose overshoot previously
  took down the whole RStudio/app scope via systemd-oomd. Backward
  compatible; FORDEAD’s call is unchanged.

## \[0.157.1\] - 2026-07-15

### Changed

- `.regen_attach_precomputed()` now emits an informational
  (`cli_inform`) message instead of a warning when the app passes the
  full result `sf` (all indicators + geom + ids) to
  [`regen_bilan_hydrique()`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md)
  /
  [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md)
  — the normal path. The message is concise (columns kept + count
  ignored) instead of dumping the whole ~20-name list, which read as a
  problem on every run when the behaviour is correct.

## \[0.138.1\] - 2026-07-05

### Fixed

- R1/R2/R3/W3 returned NA on projects whose cached IGN LiDAR HD rasters
  carry a degenerate, authority-less Lambert-93 CRS
  (`PROJCRS["EPSG:2154", ...]` with an unnamed datum and no EPSG
  authority, so `terra::crs(describe=TRUE)$code` is NA). Added internal
  `.normalize_crs()` which recovers the EPSG code declared in the WKT
  name and re-stamps a proper CRS; applied at the `dem` entry of the DEM
  indicators and in `get_dem_raster()` / `get_or_compute_twi()` (DEM +
  cached TWI). Verified on RECONFORT (R3 recovered, 0 NA). App-side
  source fix (stamp EPSG:2154 on the LiDAR cache) tracked in a
  nemetonshiny brief.

## \[0.138.0\] - 2026-07-05

### Fixed

- [`regen_bilan_hydrique()`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md):
  NULL/NA `lai_max` no longer aborts the engine — it warns and falls
  back to a stand-type default (broadleaved 5 / coniferous 4.5). On a
  LiDAR project without a CDS key (microclimf skipped, satellite LAI
  fallback not triggered because a grid is present) this was leaving the
  priority index all-NA and the map blank. Verified end-to-end on the
  RECONFORT project.
- [`build_biljou_soil()`](https://pobsteta.github.io/nemeton/reference/build_biljou_soil.md):
  NULL/NA `ewm` (cleared UI field, passed as NULL by the app) now falls
  back to the default (150) instead of propagating NULL to
  [`biljouR::biljou_soil()`](https://pobsteta.github.io/biljouR/reference/biljou_soil.html)
  (which errored “between 1 and 3 soil layers”).

## \[0.137.0\] - 2026-07-05

### Added

- `canopy_provenance(augmented)` (exported): maps
  [`detect_ndp()`](https://pobsteta.github.io/nemeton/reference/detect_ndp.md)
  ML flags to a canonical canopy-structure provenance key
  (`"prosail_s2"` / `"opencanopy"` / `"lidar_hd"`) so the app can render
  the regeneration canopy-provenance badge without re-implementing the
  flag-to-meaning rule. Spec 033 D5 brief finalised.

## \[0.136.0\] - 2026-07-05

### Changed

- All THEIA asset consumers now go through the signing gateway for full
  coherence: `resolve_theia_assets()` /
  [`load_theia_source()`](https://pobsteta.github.io/nemeton/reference/load_theia_source.md)
  (FORMS) return pre-signed `/vsicurl/` URLs instead of unreadable
  `/vsis3/` (validated reading the real FORMS-T height map);
  `.get_s2_band_raster()` signs `/vsis3/` THEIA hrefs in the FAST
  MUSCATE fallback.
- `theia_signed_href()` rewritten in pure R on top of
  `theia_sign_urls()` — drops the reticulate / Python `teledetection`
  dependency for this function.

### Deprecated

- `theia_configure_s3()` — the <MESO@UM> store rejects portal keys for
  direct S3 access; assets are read via pre-signed URLs. Kept for
  back-compat (now warns).

## \[0.135.0\] - 2026-07-05

### Added

- `theia_sign_urls()` (exported): signs <THEIA/MESO@UM> object URLs via
  the teledetection signing gateway (`signing.stac.teledetection.fr`,
  `access-key`/ `secret-key` headers) into short-lived pre-signed
  `/vsicurl/`-readable URLs. MUSCATE COGs are NOT readable with
  `/vsis3/` + the portal key directly.
- LAI Sentinel-2/PROSAIL MUSCATE fallback validated end-to-end on real
  data (Vercors, LAI median 2.33 / max 7.2);
  `.lai_s2_reflectance_muscate()` now signs via the gateway and degrades
  to `NULL` without TLD credentials.

### Fixed

- `.lai_s2_reflectance_muscate()` passed a `SpatVector` where
  `.get_s2_band_raster()` expects an `sf` object.
- `.lai_prosail_apply()`: `band_names` must match the raster’s actual
  bands (3, not the 10 SRF bands) or the LAI output is corrupt; recover
  the on-disk `<base>_lai.tif[f]` (the pattern missed `.tiff`) and
  tolerate a post-write error from `apply_prosail_inversion`.

## \[0.134.2\] - 2026-07-05

### Fixed

- `load_eobs_source(source = "cds")` built an invalid CDS request (400
  “invalid combination”): the CDS expects underscore enum values
  (`30_0e`, `0_1deg`) not dotted ones, and the default version `28.0e`
  doesn’t cover the `2011_2024` period. Now normalises dots→underscores
  for `version`/`resolution` and defaults to `30.0e`. Validated against
  a real CDS key (combination accepted; download then needs the E-OBS
  dataset licence accepted).

## \[0.134.1\] - 2026-07-05

### Fixed

- LAI/PROSAIL MUSCATE reflectance assembly
  (`.lai_s2_reflectance_muscate`, spec 033 D4) was broken and always
  returned `NULL`: it read `g$path` on the SpatRaster returned by
  `.get_s2_band_raster()`, never configured GDAL S3 for the `/vsis3/`
  THEIA COGs, and didn’t resample the mixed-resolution bands (B05 20 m
  vs B04/B08 10 m). Now uses the returned raster directly, calls
  `theia_configure_s3()` (degrading to `NULL` + warning when TLD creds
  are absent), and resamples to a common grid. MUSCATE STAC search
  validated on real data (22 Vercors scenes). CI tests added (mocked
  search/S3/band).

## \[0.134.0\] - 2026-07-05

### Added

- [`load_biljou_forcing()`](https://pobsteta.github.io/nemeton/reference/load_biljou_forcing.md)
  gains a `progress_callback` emitting per-step
  `list(current = <key>, …)` payloads (`biljou:safran_unit`,
  `biljou:era5_download`, `biljou:complete`, `biljou:unavailable`) so
  the app can show bottom-right notifications during the SAFRAN/ERA5
  forcing download. No-op when `NULL`. ERA5 forcing validated end-to-end
  on real CDS data.

## \[0.133.1\] - 2026-07-05

### Fixed

- ERA5 forcing (`.rsen_forcage_era5`, used by microclimf
  `regen_sensibilite` and the ERA5 fallback of `load_biljou_forcing`)
  migrated to the mcera5 0.4 API (`build_era5_request()` +
  `request_era5()`; old monolithic `request_era5(bbox=)` broke with
  “unused arguments”). Extraction via
  `extract_clim(format = "microclimf")` returns the ready columns
  (precip included, pressure in kPa). Validated against a real CDS key
  (request submitted; download needs the ERA5 licence accepted on the
  CDS site).

## \[0.133.0\] - 2026-07-05

### Changed

- `load_biljou_forcing(source = "safran")` now fetches SAFRAN from the
  GéoSAS OGC API-EDR (`safran-isba`, Météo-France SIM daily, no
  authentication) via a per-centroid EDR position query (EPSG:2154),
  instead of the biljouR default DOI which was only a pointer to an
  external catalog (yielded `NULL`). Validated end-to-end on real data;
  no CDS key needed for SAFRAN. Pure EDR URL builder
  `.biljou_safran_edr_url()` is CI-tested.

## \[0.132.0\] - 2026-07-05

### Added

- `load_biljou_forcing(aoi, years, source, cache_dir, raw, …)` and
  `build_biljou_soil(units, ewm, …)` (spec 027 L2, option B): core
  acquisition of the `meteo` (biljouR daily format, per-unit named list;
  SAFRAN default DOI or ERA5-Land via `mcera5`) and `sol` (`biljou_soil`
  object) inputs of
  [`regen_bilan_hydrique()`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md),
  unblocking the real soil-water-balance engine from the app without
  data logic app-side. Tested `raw`-injection path; SAFRAN/ERA5
  downloads degrade to `NULL`.

### Changed

- [`regen_bilan_hydrique()`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md)
  now derives its grid points via `.biljou_points()` (shared with
  [`load_biljou_forcing()`](https://pobsteta.github.io/nemeton/reference/load_biljou_forcing.md)
  so per-unit `meteo` ids align).

## \[0.131.0\] - 2026-07-05

### Added

- [`load_eobs_source()`](https://pobsteta.github.io/nemeton/reference/load_eobs_source.md)
  gains a `progress_callback` argument emitting per-step
  `list(current = <key>, …)` payloads (`eobs:cds_request`,
  `eobs:cds_download_done`, `eobs:unzip`, `eobs:read`, `eobs:reduce`,
  `eobs:complete`, `eobs:unavailable`) so the app can surface
  bottom-right notifications during the E-OBS download. No-op when
  `NULL`; back-compatible.

## \[0.130.0\] - 2026-07-04

### Added

- `load_eobs_source(aoi, var, years, months, source, reducer, nc, …)`
  (spec 034): builds the per-year summer `SpatRaster` (one layer/year)
  consumed by
  [`microclimate_detect_years()`](https://pobsteta.github.io/nemeton/reference/microclimate_detect_years.md)
  and `tendances_estivales_eobs()` from E-OBS. Tested pure/injection
  path (`nc` netCDF or dated `SpatRaster` → summer-per-year reduction);
  best-effort CDS auto-download via `ecmwfr` (dataset
  `insitu-gridded-observations-europe`, same CDS key as ERA5), degrading
  to `NULL`. Fills the gap that left the app’s “Auto (E-OBS)” button
  unavailable.

## \[0.129.2\] - 2026-07-04

### Fixed

- [`regen_bilan_hydrique()`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md)
  guard message no longer uses cli `{.fn}` (emits an OSC 8 terminal
  hyperlink escape that leaks as garbage when the Shiny app renders the
  captured message as HTML); replaced by `{.code}`. Regression test
  asserts both engine guard messages stay plain text even with cli
  hyperlinks on.

## \[0.129.1\] - 2026-07-04

### Fixed

- [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md)
  microclimf engine path aligned with the installed microclimf API,
  validated on real LiDAR data (bundled Vercors tiles). Three defects
  that broke a real run: `.rsen_vers_grille()` now unwraps
  `PackedSpatRaster` `vegp`/`soilc` components (dim mismatch →
  `checkinputs` failure) and collapses multi-layer components to a
  scalar (was `'list' object cannot be coerced`); new `.rsen_as_rast()`
  re-georeferences `runmicro` outputs (`Tz`/`relhum`) now returned as
  bare arrays instead of `SpatRaster`.

## \[0.129.0\] - 2026-07-04

### Added

- [`lai_sentinel2()`](https://pobsteta.github.io/nemeton/reference/lai_sentinel2.md)
  increment 2 (spec 033): automatic MUSCATE reflectance assembly (D4)
  when `refl` is `NULL` — MUSCATE STAC search + stateless per-scene band
  fetch (`.get_s2_band_raster`), reusing the S2 pipeline; and a shipped
  pre-trained PROSAIL model
  `inst/extdata/prosail_lai_Sentinel_2A_B4-B5-B8.rds` (D3) loaded
  without retraining (serialization verified, prediction CI-tested;
  regenerate via `data-raw/prosail_lai_model.R`).

### Changed

- [`lai_sentinel2()`](https://pobsteta.github.io/nemeton/reference/lai_sentinel2.md)
  default `selected_bands` is now `c("B4","B5","B8")` (red, red-edge,
  NIR — the S2 pipeline does not expose B03/green).

## \[0.128.0\] - 2026-07-04

### Added

- [`lai_sentinel2()`](https://pobsteta.github.io/nemeton/reference/lai_sentinel2.md)
  (spec 033, increment 1): NDP-0 canopy fallback retrieving a LAI raster
  from Sentinel-2 L2A via PROSAIL hybrid inversion (`prosail`), for
  `lai_max` (biljouR, direct) and `pai` (microclimf, degraded proxy)
  when LiDAR HD is absent. `precomputed` + temporal reducer (p90
  default) CI-tested; PROSAIL training verified, application validated
  on real data. `prosail` in Suggests + Remotes, guarded.
- `regen_sensibilite(pai = ...)`: inject a canopy raster (S2/PROSAIL LAI
  fallback) to bypass the LiDAR PAI; `las` no longer required in that
  case.
- [`detect_ndp()`](https://pobsteta.github.io/nemeton/reference/detect_ndp.md):
  `augmented = "lai_ml"` when `attr(data, "lai_source") == "prosail_s2"`
  (base NDP unchanged, ADR-011).

## \[0.127.1\] - 2026-07-03

### Fixed

- [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md)
  engine path now aggregates rasters per unit via `exactextractr` (the
  `.micro_extract()` helper) instead of
  [`terra::extract`](https://rspatial.github.io/terra/reference/extract.html):
  coverage-weighted means and an exact non-NA `couverture_pct` at parcel
  boundaries, consistent with the A3/A4/W4 microclimate indicators.
  `precomputed` path unchanged.

## \[0.127.0\] - 2026-07-03

### Added

- Multi-epoch consolidation of ancient forest for N2 (spec 031).
  `build_foret_ ancienne_mask()` now accepts a named list of historical
  sources (e.g. Cassini + état-major) and returns a non-overlapping
  tiered layer with an integer `anciennete` column (number of epochs
  covering each polygon) and an `epoques` label, via
  [`sf::st_intersection`](https://r-spatial.github.io/sf/reference/geos_binary_ops.html)
  self-overlay. Single-source forms unchanged.

### Changed

- [`indicateur_n2_continuite()`](https://pobsteta.github.io/nemeton/reference/indicateur_n2_continuite.md)
  gains `weight_anciennete = TRUE`: when the `foret_ancienne` layer
  carries an `anciennete` tier column, the ancient-forest coverage is
  weighted by tier depth (forest present at more epochs counts more).
  Backward compatible — single-epoch layers keep the binary behaviour;
  `weight_anciennete = FALSE` forces it. Ready to fold in a vectorised
  Cassini (~1750) layer once available (Cassini ships raster-only from
  IGN).

## \[0.126.0\] - 2026-07-03

### Added

- Real
  [`regen_bilan_hydrique()`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md)
  BILJOU engine (spec 027 L2, increment C/3): the engine path is now
  wired via the `biljouR` API — unit centroids → `biljou_run_grid()`
  (per-point BILJOU forced by `meteo`) → per-unit mean over years,
  mapping `NJstress`/`Istress`/`DEBstress`/`min_rew` to the §7 columns
  `njstress`/`istress`/`deb_stress`/`rew_min`. `forest_type`
  feuillu/resineux mapped to broadleaved/coniferous; phenology forwarded
  via `...`; new `years` arg; failed points degrade to NA. `biljouR` in
  Suggests + Remotes, guarded by `requireNamespace`; `precomputed`
  pass-through preserved. Unlike PAI/microclimf, this engine path is
  CI-tested (biljouR ships the `meteo_hesse` example, so the full
  orchestration runs offline). Completes the reGénération engine
  porting: all three engines (lasR / microclimf / biljouR) are now real.

## \[0.125.0\] - 2026-07-03

### Added

- Real
  [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md)
  microclimf engine (spec 027 L1, increment B/3): the engine path is now
  wired — static LiDAR-HD grid (DTM, canopy height, PAI via
  [`pai_depuis_nuage()`](https://pobsteta.github.io/nemeton/reference/pai_depuis_nuage.md)),
  per-year microclimf runs forced by ERA5-Land (`mcera5`) with disk
  caching (`cache_dir`), average-vs-heatwave summer means (fixed
  canopy), ΔT°max/ΔVPD, signal/noise robustness, and per-unit
  aggregation into the §7 exposure columns (+
  `parcelle_sensible`/`priorite`). Ported faithfully from the
  reGénération prototype `microclimat_parcelles_robuste.R`. New args
  `res`, `tampon`, `reqhgt`, `k`, `cache_dir`; heavy deps (`microclimf`,
  `mcera5`, `lasR`) in Suggests, guarded by `requireNamespace`;
  `precomputed` pass-through preserved. Engine path validated on real
  data (not runnable in CI).

## \[0.124.0\] - 2026-07-03

### Changed

- [`microclimate_detect_years()`](https://pobsteta.github.io/nemeton/reference/microclimate_detect_years.md)
  (spec 027 L2, core item 2) now accepts a per-year summer `SpatRaster`
  E-OBS input (one layer per year, JJA-aggregated) in addition to the
  precomputed named-numeric series: each layer is cropped + masked to
  the AOI (units’ union) and averaged
  ([`terra::global`](https://rspatial.github.io/terra/reference/global.html))
  into the yearly summer-heat index feeding the average/heatwave year
  selection for
  [`indicateur_r6_sensibilite()`](https://pobsteta.github.io/nemeton/reference/indicateur_r6_sensibilite.md).
  Years come from layer names or a new `years` argument. This wires the
  previously deferred E-OBS raster path. Backward compatible; testable
  offline (20 tests, incl. AOI crop/mask).

## \[0.123.0\] - 2026-07-03

### Added

- `load_foret_ancienne_source(aoi, crs = 2154)` (spec 031, core item 1):
  acquires the ~1850 historical forest cover from the IGN *carte de
  l’état-major* WFS layer
  (`BDCARTO_ETAT-MAJOR.NIVEAU3:c_1_1_ocs_ancien`, Etalab 2.0) via
  `happign`, clipped to the AOI, standardised through
  [`build_foret_ancienne_mask()`](https://pobsteta.github.io/nemeton/reference/build_foret_ancienne_mask.md)
  as the `foret_ancienne` layer for
  [`indicateur_n2_continuite()`](https://pobsteta.github.io/nemeton/reference/indicateur_n2_continuite.md)
  (no N2 signature change). The official *BD Forêts anciennes* product
  (Nature classification) is download-only (departmental GeoPackage, no
  WFS) — the état-major ingredient is used instead, and N2’s
  intersection with current units recovers continuity. Degrades to
  `NULL` (no network, `happign` absent, WFS error, outside metropolitan
  France); 0-row `sf` when no ~1850 forest. `happign` in Suggests,
  guarded by `requireNamespace`. Real WFS path validated on real data
  (not runnable in CI).

## \[0.122.0\] - 2026-07-03

### Added

- Real
  [`pai_depuis_nuage()`](https://pobsteta.github.io/nemeton/reference/pai_depuis_nuage.md)
  engine (spec 027 L1, increment A/3): the LiDAR-HD point-cloud path is
  now wired to the `lasR` pipeline (single read, two class-filtered
  `count` rasterizations → gap fraction → Beer-Lambert PAI, resampled
  onto the working grid, optional parcel mask). Ported faithfully from
  the reGénération prototype `pai_lidarhd_lasR.R`. Heavy dep `lasR` in
  Suggests, guarded by `requireNamespace`; `precomputed` pass-through
  and clean input validation preserved. New args: `parcelle`, `fenetre`,
  `cl_sol`, `cl_veg`, `epsg`, `pai_max`. Engine path is validated on
  real LiDAR data by the user (not runnable in CI).

## \[0.121.1\] - 2026-07-03

### Changed

- Declared `biljouR` in `Suggests` + `Remotes` (`pobsteta/biljouR`): the
  BILJOU water-balance engine used by
  [`regen_bilan_hydrique()`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md)
  is now an official optional dependency (still loaded via
  [`requireNamespace()`](https://rdrr.io/r/base/ns-load.html) with clean
  degradation). The engine-path error message points to the repository.

## \[0.121.0\] - 2026-07-03

### Added

- [`map_tfv_to_species_class()`](https://pobsteta.github.io/nemeton/reference/map_tfv_to_species_class.md)
  (spec 027): BD Forêt v2 TFV code -\> NMT species class, via a new
  `species_class` column of
  [`bdforet_v2_mapping()`](https://pobsteta.github.io/nemeton/reference/bdforet_v2_mapping.md).
  Closes the core PLAN item “TFV -\> regeneration species mapping” (app
  pre-fills the target species from the essences present on the
  coverage).
- [`regen_species_choices()`](https://pobsteta.github.io/nemeton/reference/regen_species_choices.md)
  gains a `level` argument: `"species"` (default) now lists the FRM
  European species (`european_species_tolerances(statut="frm")`, Atlas
  foldable via `include_atlas`), `"class"` keeps the 11 broad classes.
  UGF presence flagged from a TFV column (`tfv_col`) or a species-class
  column.
- [`european_species_tolerances()`](https://pobsteta.github.io/nemeton/reference/european_species_tolerances.md)
  gains a `species_class` column (genus-rule link to the 11 classes).

### Changed

- `indice_priorite_regen(species=)` resolves both tolerance tables: a
  class code (`essence_hetraie`) or a European species code
  (`fagus_sylvatica`).

## \[0.120.0\] - 2026-07-03

### Added

- [`european_species_tolerances()`](https://pobsteta.github.io/nemeton/reference/european_species_tolerances.md)
  (spec 027): per-species restocking-tolerance reference table for ~193
  European tree species (file provided by Pascal). Complements the
  11-class
  [`regeneration_tolerances()`](https://pobsteta.github.io/nemeton/reference/regeneration_tolerances.md)
  with the same `tmax_tol_c`/`vpd_tol_kpa` axes (now sourced) plus
  Niinemets & Valladares
  2006. drought/shade/waterlogging tolerances, frost, air humidity and
        thermophily. `statut` scopes (frm_1999 / frm_2025 / atlas_jrc),
        `confidence` grading and an `invasif` flag; `statut = "frm"`
        convenience filter. Sources added in `inst/REFERENCES.md`; data
        in `inst/extdata/european_species_tolerances.csv` (built by
        `data-raw/european_species_tolerances.R`). Increment 1/3.

## \[0.119.0\] - 2026-07-03

### Added

- [`regen_species_choices()`](https://pobsteta.github.io/nemeton/reference/regen_species_choices.md)
  (spec 027 §10.1): ready-to-use option list for the reGénération
  “target species” dropdown, built core-side. Options are exactly the
  scorable classes (intersection of
  [`regeneration_tolerances()`](https://pobsteta.github.io/nemeton/reference/regeneration_tolerances.md)
  and
  [`list_species_classes()`](https://pobsteta.github.io/nemeton/reference/list_species_classes.md)),
  so the selector never offers a species the index ignores. Returns
  `code`/`label`/`tmax_tol_c`/`vpd_tol_kpa`/`present`/`groupe`,
  UGF-present classes first (`groupe = "present"`) then adaptation
  alternatives sorted by increasing heat tolerance. Onglet brief §4.1
  updated.

## \[0.118.0\] - 2026-07-03

### Added

- `tendances_estivales_eobs()` (spec 027 §6, branch A): summer E-OBS
  climate trend map (warming × drying) cropped to the union of the units
  plus a buffer (default 25 km, decision §10.4; metric buffer via
  EPSG:3035), not national. Per E-OBS cell: least-squares trend of
  summer tmax and precipitation, plus a bivariate classification
  (`classe_tmax`/`classe_precip` 1-3, `classe_bivariee` 1-9). Engine
  path from per-year `tx`/`rr` rasters (testable terra logic),
  `precomputed` fast-path, clean degradation. Returns an sf of
  cell-centre points for the app to render.

## \[0.117.0\] - 2026-07-02

### Added

- reGénération engine scaffolds L1/L2 (spec 027 v2.1):
  [`regen_bilan_hydrique()`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md)
  (biljouR — soil water balance),
  [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md)
  (microclimf — summer under-canopy exposure) and
  [`pai_depuis_nuage()`](https://pobsteta.github.io/nemeton/reference/pai_depuis_nuage.md)
  (lasR/lidR — PAI). Heavy GPL deps stay in `Suggests` (guarded via
  `requireNamespace`, clean degradation). Each offers a pure, testable
  `precomputed` fast-path that attaches a pre-computed engine output to
  `units` as the §7 columns without the engine — so the `regen_* -> r3`
  / `indice_priorite_regen` pipeline already runs on pre-computed model
  outputs.
  [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md)
  derives `d_tmax`/`d_vpd` and `rang_sensibilite`. `biljouR` is not yet
  declared in Suggests/Remotes (repo to confirm); guarded via
  `requireNamespace` only.

## \[0.116.0\] - 2026-07-02

### Added

- [`indicateur_r3_secheresse()`](https://pobsteta.github.io/nemeton/reference/indicateur_r3_secheresse.md)
  enriched with the BILJOU soil water-balance metrics (spec 027 §5.1):
  new `biljou` (data.frame/list with `njstress`, `istress`,
  `deb_stress`) and `biljou_weight` arguments. Exposes the raw metrics
  (`r3_njstress`, `r3_istress`, `r3_deb_stress`) alongside the score,
  blends the mechanistic water-balance stress into the SPEI/topographic
  risk, computes R3 from BILJOU alone when no DEM is available, and
  auto-reads the metrics from `units` columns. Strictly backward
  compatible (no `biljou` → v0.115.x behaviour, including NA without a
  DEM).

## \[0.115.0\] - 2026-07-02

### Added

- **[`indice_priorite_regen()`](https://pobsteta.github.io/nemeton/reference/indice_priorite_regen.md)** +
  **[`regeneration_tolerances()`](https://pobsteta.github.io/nemeton/reference/regeneration_tolerances.md)**
  (spec 027 v2.1 L3): regeneration priority index crossing microclimate
  exposure (`sensibilite` / `d_tmax` / `d_vpd`) and soil water stress
  (`njstress` / `istress` / `rew_min`) into a 0-100 priority. Generic by
  default; optional per-species tuning (off by default, arbitration
  §10.1). Output columns follow the §7 contract
  (`indice_priorite_regen`, `regen_exposition`, `regen_hydrique`,
  `parcelle_sensible`, `priorite`, `regen_essence`). Pure R logic, no
  GPL dependency; consumes the engine output columns. Reworks the parked
  `regeneration_index` into the brief’s exposure × water-stress cross.

## \[0.114.1\] - 2026-07-02

### Fixed

- [`indicateur_l3_het_spectrale()`](https://pobsteta.github.io/nemeton/reference/indicateur_l3_het_spectrale.md)
  crashed (“list cannot be coerced to double”) on the real biodivMapR
  beta-diversity output, a multi-band raster (3 PCoA Bray-Curtis axes):
  `exact_extract(..., "mean")` returns a data.frame that
  [`as.numeric()`](https://rdrr.io/r/base/numeric.html) cannot coerce.
  `.aggregate_diversity()` now collapses a multi-band extraction to one
  scalar per unit (mean across bands), leaving single-band alpha (B4)
  unchanged; off-coverage units yield `NA`. Added a multi-band
  regression test.

## \[0.114.0\] - 2026-07-02

### Added

- Indicator **A5 “Rafraîchissement urbain”**
  ([`indicateur_a5_rafraichissement()`](https://pobsteta.github.io/nemeton/reference/indicateur_a5_rafraichissement.md),
  spec 032 reoriented): relative surface-temperature freshness of a tree
  unit vs its local surroundings, from an LST raster (Theia Thermocity).
  High = cooler than surroundings. Source-conditional (NULL LST -\> NA);
  joins the A family (A1-A5) but not
  [`list_indicators()`](https://pobsteta.github.io/nemeton/reference/list_indicators.md).
  `theia_lst` (`thermocity-lst`) wired as `consumed_by: A5`.

### Changed

- Spec 032 reoriented from “A3 régulation thermique (albedo + LST)” to
  “A5 urban cooling (LST only)”. Albedo is dropped — it is not a valid
  cooling proxy for a tree (shade + evapotranspiration dominate; canopy
  albedo is low and radiatively warming). LST covers only metropolises,
  matching the urban-tree scope. `cesbio-s2albedo` is not wired. The A3
  slot is already taken by spec 027’s under-canopy microclimate
  indicator.

## \[0.113.0\] - 2026-07-02

### Added

- [`build_foret_ancienne_mask()`](https://pobsteta.github.io/nemeton/reference/build_foret_ancienne_mask.md)
  (spec 031): source-agnostic helper that builds the `foret_ancienne`
  polygon layer consumed by
  [`indicateur_n2_continuite()`](https://pobsteta.github.io/nemeton/reference/indicateur_n2_continuite.md),
  from a user-supplied historical forest source — an sf/sfc of
  ancient-forest polygons, or a terra SpatRaster classified/threshold
  map (polygonised, patch-split, area-filtered).

### Changed

- Spec 031 reoriented: the planned N4 “Forêt ancienne” indicator fed by
  Corona 4B is dropped — the Theia `corona-4b` collection has zero
  France coverage (3 Middle-East items only) and N2 already handles
  ancient-forest continuity via its `foret_ancienne` argument (N4 would
  be redundant). `corona-4b` is not declared as a datasource.

## \[0.112.1\] - 2026-07-02

### Fixed

- [`enrich_parcels_bdforet()`](https://pobsteta.github.io/nemeton/reference/enrich_parcels_bdforet.md):
  recover from invalid BD Forêt V2 geometries (“Edge N is degenerate
  (duplicate vertex)”) that aborted the whole `st_intersection` and
  zeroed species/age enrichment (silently degrading the
  species-dependent P/C/B indicators to their synthetic-inventory
  fallback). Now repairs both layers with
  [`sf::st_make_valid()`](https://r-spatial.github.io/sf/reference/valid.html)
  and retries once before giving up; the repair cost is paid only on
  failure.

## \[0.112.0\] - 2026-07-02

### Added

- Indicator **T3 “Clear-cuts”**
  ([`indicateur_t3_coupes_rases()`](https://pobsteta.github.io/nemeton/reference/indicateur_t3_coupes_rases.md),
  spec 030): recency-weighted clear-cut pressure per forest unit from
  the SUFOSAT national product (CNES/CESBIO, Sentinel-1 radar change
  detection). `dates` encoded YYDDD, `proba` in percent;
  `window_years`/`min_proba` parameters. Oriented “high = bad” like R5 —
  inverted in
  [`normalize_indicator()`](https://pobsteta.github.io/nemeton/reference/normalize_indicator.md).
  Source-conditional (NULL raster -\> NA); joins the T family config and
  normalization but not
  [`list_indicators()`](https://pobsteta.github.io/nemeton/reference/list_indicators.md)
  (the 31 base indicators).
- `inst/datasources/FR.json`: `sufosat` source (collection confirmed on
  the live Theia MTD STAC 2026-07-02, assets `dates`/`proba`).

## \[0.111.0\] - 2026-07-02

### Added

- MUSCATE Sentinel-2 L2A as a third, French-sovereign STAC backend of
  [`stac_search_s2()`](https://pobsteta.github.io/nemeton/reference/stac_search_s2.md)
  (spec 029). New exported `stac_search_s2_theia_muscate()` queries the
  Theia MTD STAC collection `sentinel2-l2a-theia`, remaps the MUSCATE
  band dialect to the nemeton `B02/B04/…` keys, reduces S3 hrefs to
  `/vsis3/` paths and returns the shared normalised scene tibble. Added
  to the default `source` vector as a last-resort fallback: only queried
  when both `cdse` and `pc` fail — nominal behaviour is unchanged.
- `inst/datasources/FR.json`: `s2_l2a_muscate.access` confirmed
  collection id + FRE reflectance product (spec 029 K4 real-data smoke,
  2026-07-02).

## \[0.103.0\] - 2026-06-30

### Added

- `run_reticulate_isolated(fun, args, python|virtualenv|condaenv, show)`
  : exécute une tâche Python/reticulate dans un sous-processus `callr` à
  env épinglé (`RETICULATE_PYTHON` + `R_ENVIRON_USER=""`), pour faire
  cohabiter plusieurs envs reticulate (Open-Canopy, FORDEAD, Theia) dans
  une même session R sans le conflit de binding unique. Repli
  in-process. `callr` en `Suggests`. 8 tests
  (`test-reticulate-isolated.R`).

## \[0.102.0\] - 2026-06-30

### Added

- reGénération L2 (spec 027 / ADR-014) : `indicateur_r6_sensibilite`
  (R6, famille R) — sensibilité du microsite à une année chaude (Δ
  stress canicule − moyenne, ΔT°max + ΔVPD standardisés, décroissant =
  résilient). Sens haut=bon (pas d’inversion).
  [`microclimate_detect_years()`](https://pobsteta.github.io/nemeton/reference/microclimate_detect_years.md) +
  `R/microclimate_years.R` : détection auto des années moyenne/canicule
  depuis E-OBS, override utilisateur (§6bis). Famille R → R1…R6. 33
  tests.

## \[0.101.0\] - 2026-06-30

### Added

- reGénération L1 (spec 027 / ADR-014) : indicateurs microclimatiques
  sous couvert `indicateur_a3_microclimat` (A3),
  `indicateur_a4_tamponnement` (A4), `indicateur_w4_vpd` (W4) — insérés
  dans les familles A/W existantes (radar 12 axes préservé). Flag NDP
  `microclimate_model` (`detect_ndp`, amende ADR-011). Scaffold
  `microclimate_run()` + contrat `micro`. Sources `FR.json` (era5_land,
  eobs, lidarhd_mnt/mnh/nuage). Dépendances lourdes en `Suggests`
  (microclimf, mcera5, ecmwfr, lidR). 16 tests
  (`test-indicators-microclimate.R`).

## \[0.100.1\] - 2026-06-30

### Fixed

- [`reconfort_cache_manifest()`](https://pobsteta.github.io/nemeton/reference/reconfort_cache_manifest.md)
  découvre désormais les couches d’affichage depuis le dossier IOTA²
  `final/` (`output_zone_<id>/results/.../final/Final_*.tif`), où elles
  persistent — la v0.100.0 ne regardait que les copies run-scopées
  `zone_<id>/` (absentes pour les runs existants → seule la
  classification remontait). Repli `zone_<id>/` conservé. Validé sur le
  cache réel zone 5. 9 tests ajoutés.

## \[0.100.0\] - 2026-06-30

### Added

- `reconfort_cache_manifest(cache_dir, zone_id, run_id = NULL, include_range)`
  : découverte cache des couches d’affichage RECONFORT (parité
  `read_fordead_layer`), pour réafficher les rasters après un
  rechargement de projet sans le `result` en mémoire. Schéma
  byte-identique à
  [`reconfort_layer_manifest()`](https://pobsteta.github.io/nemeton/reference/reconfort_layer_manifest.md).
  18 tests (`test-reconfort-cache-manifest.R`).

### Changed

- [`run_reconfort_dieback()`](https://pobsteta.github.io/nemeton/reference/run_reconfort_dieback.md)
  (phase `persist`) cache aussi le score continu et la probabilité
  run-scopés (`reconfort_score_<run_id>.tif`,
  `reconfort_proba_<run_id>.tif`) à côté du masque, pour que ces couches
  réapparaissent après rechargement.

## \[0.99.1\] - 2026-06-29

### Fixed

- Sens de **R5 dépérissement** :
  [`normalize_indicator()`](https://pobsteta.github.io/nemeton/reference/normalize_indicator.md)
  inverse désormais R5 (`100 - score`, colonnes
  `indicateur_r5_deperissement` / `R5`) pour que sa contribution au
  radar / `famille_risque` reste « haut = bon » comme R1-R4 (R5 brut est
  « haut = mauvais »). Sans ça, une UGF très dépérie remontait le score
  de la famille R.
  [`indicateur_r5_deperissement()`](https://pobsteta.github.io/nemeton/reference/indicateur_r5_deperissement.md)
  inchangé (API brute). Tooltip R5 reformulé (+ mention RECONFORT). Bug
  latent (R5 pas encore agrégé côté app). 3 tests
  (`test-normalization.R`).

## \[0.99.0\] - 2026-06-29

### Added

- `filter_alerts_to_zone(alerts, con, zone_id, apply_zone_mask = TRUE, mask_polygon = NULL)`
  : ne garde que les centroïdes d’alertes dans le polygone UGF, au
  read-time (contrepartie vectorielle de `read_reconfort_layer` / spec
  016). Helper **unique partagé** par les 3 pipelines
  (RECONFORT/FORDEAD/FAST) ; interne `.filter_alerts_to_zone()`.
  Révision de L7 §D3 (les centroïdes RECONFORT débordaient des UGFs car
  extraits du raster masqué OSO-feuillus, pas UGF). 8 tests
  (`test-filter-alerts-to-zone.R`).

## \[0.98.0\] - 2026-06-28

### Added

- `read_reconfort_layer(layer, con, zone_id, apply_zone_mask = TRUE, mask_polygon = NULL)`
  : lit une couche raster RECONFORT et la masque au polygone des UGFs
  par défaut, au read-time (parité `read_fast_alert_raster` /
  `read_fordead_dieback_mask`, spec 016). Accepte un chemin ou une ligne
  raster du manifeste ; rejette la ligne vecteur (alertes). Réutilise
  [`.apply_zone_mask()`](https://pobsteta.github.io/nemeton/reference/dot-apply_zone_mask.md)
  /
  [`.get_zone_aoi()`](https://pobsteta.github.io/nemeton/reference/dot-get_zone_aoi.md).
  Spec 021 L7, ADR-013 A6. 11 tests (`test-reconfort-reader.R`).

## \[0.97.0\] - 2026-06-28

### Added

- `reconfort_layer_manifest(result, include_range = FALSE)` : décrit les
  couches affichables d’un run RECONFORT (score, classification,
  probabilité, alertes) en un `data.frame` plat avec indications de
  rendu (`palette`, `reverse`, `vmin`/`vmax`, `categorical`,
  `default_visible`, `default_opacity`, `n_features`). Sémantique des
  couches gardée dans le cœur (ADR-009) ; consommé tel quel par
  `nemetonshiny` pour les toggles de calques et le curseur d’opacité. 29
  tests (`test-reconfort-manifest.R`).

## \[0.94.1\] - 2026-06-23

### Fixed

- FORDEAD first-use install now surfaces pip’s real diagnostic instead
  of reticulate’s empty `Error installing package(s):`. New internal
  helper
  [`.fordead_pip_install()`](https://pobsteta.github.io/nemeton/reference/dot-fordead_pip_install.md)
  runs pip in the venv interpreter, captures the combined stdout+stderr,
  and on failure aborts with the tail of pip’s own output plus the
  common offline/Windows causes (missing `git` for the `git+https` pins,
  no network to gitlab.com / forge.inrae.fr, a wheel that fails to
  build, or — observed on Windows — `Filename too long` when git checks
  out the transitive `stac_static` clone, pointing at
  `git config --system core.longpaths true`).
  [`.ensure_fordead_python()`](https://pobsteta.github.io/nemeton/reference/dot-ensure_fordead_python.md)
  calls it in place of
  [`reticulate::virtualenv_install()`](https://rstudio.github.io/reticulate/reference/virtualenv-tools.html).

## \[0.91.2\] - 2026-06-17

### Changed

- `ingest_s2_raw_bands_to_cache()` (FORDEAD ingest) no longer reads the
  `plot` table at all: it dropped the `.fetch_plots_sf()` call and the
  legacy per-plot bbox fallback (a pre-spec-012/017 leftover). FORDEAD
  is a per-pixel diagnostic whose AOI is the zone geometry (`zone_wkt`);
  a zone without a usable `zone_wkt` now warns + returns empty (pointing
  to
  [`register_monitoring_zone()`](https://pobsteta.github.io/nemeton/reference/register_monitoring_zone.md))
  instead of reconstructing an AOI from the placettes. The `s2:search`
  progress payload reports `n_plots = 0`.

## \[0.91.1\] - 2026-06-17

### Fixed

- [`run_fordead_dieback()`](https://pobsteta.github.io/nemeton/reference/run_fordead_dieback.md)
  no longer aborts with
  `Not compatible with requested type: [type=NULL; target=double]` on a
  geometry-only monitoring zone (no placettes, the default since spec
  017). `ingest_s2_raw_bands_to_cache()` computed a dead per-plot buffer
  `sf::st_buffer(plots_proj, dist = plots_proj$radius_m)`; on a
  placette-less zone `radius_m` is `NULL`, so the buffer crashed. The
  buffer was never used downstream (the zone AOI is the crop since spec
  012/017) — removed.

## \[0.91.0\] - 2026-06-17

### Added

- `smooth_pixel_series(method = "harmonic")` — a 3rd smoother for the
  per-pixel series: robust harmonic regression (`n_harmonics` annual
  Fourier pairs + linear trend, IRLS / Tukey biweight) that models the
  seasonal cycle and so stays **continuous across the winter/summer data
  gaps** the local `rolling_median` / `loess` cannot bridge. Base R
  only. New `n_harmonics` parameter. The fit is a model (winter
  interpolated from the seasonal shape), not raw data. Since the helper
  predicts at every row, the app gets a fully continuous curve by
  appending a regular `value = NA` date grid. Spec 026.

## \[0.90.0\] - 2026-06-17

### Added

- [`smooth_pixel_series()`](https://pobsteta.github.io/nemeton/reference/smooth_pixel_series.md)
  — robustly denoises the per-pixel spectral series from
  [`extract_pixel_timeseries()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_timeseries.md),
  adding a `smoothed` column per index so the app can draw faded raw
  points + a clean line instead of a sawtooth. Default `rolling_median`
  over a temporal window (`window_days = 45`, robust to cloud spikes),
  optional `loess` (`family = "symmetric"`). NA-aware, no new
  dependency. Spec 026.

## \[0.89.0\] - 2026-06-17

### Added

- `min_slope` parameter on the whole `trend` pipeline
  (`read_fast_alert_raster`, `read_fast_alert_rasters`,
  `extract_pixel_trend`, `extract_trend_series`,
  `create_trend_sanitary_plan`): minimum decline magnitude (index
  units/yr) for a pixel to be flagged, on top of the negative-slope +
  Mann-Kendall test. Fixes the over-sensitivity where a
  tiny-but-monotonic drift (e.g. 0.0001 NDRE/yr) was “significant” yet
  ecologically negligible. Default `0.005` (provisional, to be
  calibrated against ONF/DSF ground truth); `0` restores the pure
  significance test. Folded into the D6 cache hash. Count/rolling
  unaffected.

## \[0.88.1\] - 2026-06-16

### Fixed

- [`create_trend_sanitary_plan()`](https://pobsteta.github.io/nemeton/reference/create_trend_sanitary_plan.md)
  no longer scatters plots across the whole S2 tile when the UGF mask
  can’t be resolved.
  [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  returns an unmasked full-tile raster on a NULL zone polygon (a no-op
  mask), so the GRTS draw ran tile-wide instead of inside the zone. The
  function now resolves the polygon up front (from `mask_polygon`, else
  `con`/`zone_id`) and aborts with a typed
  `nemeton_zone_mask_unresolved` error if it cannot — never a silent
  tile-wide draw. Pass `mask_polygon` explicitly to skip the DB lookup
  and guarantee containment.

## \[0.88.0\] - 2026-06-16

### Added

- [`create_trend_sanitary_plan()`](https://pobsteta.github.io/nemeton/reference/create_trend_sanitary_plan.md)
  — a standalone **sanitary** plot plan drawn on the FAST `trend` raster
  (default NDRE) with a continuous-probability GRTS weighted by the
  decline magnitude (`|slope|`, via `spsurvey aux_var`). Optional
  control plots on stable cells. Distinct from the terrain/inventory
  plots: it never reads the `plot` table and computes **no TSP tour** —
  plots are ordered by descending severity (`S01` = steepest). Returns
  an `sf` POINT (`plot_id`, `type` Sanitaire/Temoin, `alert_value`,
  `index`, `source = "FAST_TREND"`, `seed`; no `visit_order`). Typed
  `nemeton_empty_alert_mask` error when no significant decline. New
  internal `.draw_grts_continuous()`. Spec 025.

## \[0.87.0\] - 2026-06-16

### Added

- [`extract_pixel_trend()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_trend.md)
  — the per-pixel counterpart of the FAST trend raster. For a point `xy`
  it returns the yearly seasonal composite series plus the Theil-Sen /
  Mann-Kendall result, strictly consistent with
  `read_fast_alert_raster(mode = "trend")` at the same pixel
  (cross-checked in tests). Reads the raw per-scene series via
  [`extract_pixel_timeseries()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_timeseries.md)
  (scene-by-scene, no zone-wide mosaic — immune to the multi-tile
  resolution bug). Returns `composites`, `n_years`,
  `theil_sen_slope/intercept`, `mann_kendall_p/tau`,
  `significant_decline`, `alert_value` (`abs(slope)` if significant, `0`
  if not, `NA` below `min_years`) and `enough_years`. Drives the “why
  this pixel has this colour” graph in `nemetonshiny`.

### Changed

- Factored the scalar Theil-Sen / Mann-Kendall fit into the shared
  internal `.trend_fit_one()`, now used by
  [`extract_pixel_trend()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_trend.md)
  and
  [`extract_trend_series()`](https://pobsteta.github.io/nemeton/reference/extract_trend_series.md)
  (consistent with the vectorised `.trend_fit_cells()` the raster uses)
  so pixel, zone and raster never diverge.

## \[0.86.0\] - 2026-06-16

### Added

- [`extract_trend_series()`](https://pobsteta.github.io/nemeton/reference/extract_trend_series.md)
  — zone-level yearly seasonal composite series plus the Theil-Sen /
  Mann-Kendall fit for an index in `trend` mode (default NDRE). The
  trend map reduces each pixel to a single slope and carries no onset
  information; this returns the intermediate `(year, value)` trajectory
  (with `n_scenes`, the Theil-Sen `fitted` line and a `fit` summary:
  `slope`, `intercept`, `p_value`, `tau`, `significant`, `alert`) so
  callers can plot *when* a decline sets in. Reuses the same per-year
  composite as the map via the new internal `.trend_yearly_composite()`;
  multi-tile AOIs are combined as a valid-pixel-count-weighted mean per
  year.

## \[0.85.1\] - 2026-06-16

### Fixed

- [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  /
  [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  no longer abort with `[mosaic] resolution does not match` for 20 m
  indices (NDRE) when the zone straddles several MGRS tiles (T31TFM +
  T31TGM). Per-tile alert rasters were projected to EPSG:2154
  independently, so terra picked a per-tile output resolution and two 20
  m tiles drifted apart; the new internal helper `.mosaic_per_tile()`
  resamples every tile onto one common EPSG:2154 grid (first tile’s
  resolution, snapped union extent) before mosaicking. Single- tile
  zones and 10 m indices are unaffected.
- Hardened the opportunistic villards smoke test in
  `test-fast-alert-raster.R` to skip (instead of error) when a reachable
  DB lacks the nemeton schema.

## \[0.85.0\] - 2026-06-15

### Added

- `read_fast_alert_rasters()` now covers the `trend` mode (spec 023).
  The wrapper’s defaults become `c("NDVI","NBR","NDMI","NDRE")` ×
  `c("count","rolling","trend")` and it builds only the meaningful
  combinations (8 by default): `trend` on `NDMI`/`NDRE`,
  `count`/`rolling` on `NDVI`/`NBR`/`NDMI` — a nonsensical pair such as
  `NDVI_trend` or `NDRE_count` is silently skipped. Trend parameters
  (`months`, `min_years`, `min_obs_per_year`, `alpha`) are exposed and
  forwarded. (The end-of-ingest pre-warm gained the same trend combos in
  0.84.0.)
- [`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md)
  now caches the red-edge bands B05 + B8A best-effort on every ingest
  (like B11 for NDMI), even with the default `bands = c("NDVI", "NBR")`,
  so all four FAST indices — NDVI/NBR/NDMI/NDRE, including the trend
  maps — are always renderable without re-ingesting or passing
  `bands = "NDRE"`. This removes the `NDRE_trend` pre-warm soft-skip on
  fresh ingests at the source.

### Changed

- New shared internal predicate `.fast_alert_combo_ok()` /
  `.fast_alert_combos()` enumerates the valid `(index, mode)` pairs once
  for the wrapper. Count / rolling cache hashes are byte-identical (no
  recompute of existing COGs).

## \[0.84.0\] - 2026-06-15

### Added

- `ingest_sentinel2_timeseries(prewarm_alerts = TRUE)` now pre-warms
  **8** FAST alert maps instead of 6: the historical
  `{NDVI, NBR, NDMI} × {count, rolling}` (spec 019) plus two **trend**
  combos `{NDMI, NDRE} × {trend}` (spec 023). Trend targets chronic
  broadleaf decline, whose relevant signals are moisture (NDMI, B11) and
  red-edge (NDRE, B05/B8A); NDVI/NBR stay count/rolling only. The trend
  warm uses the core defaults `months = 6:9`, `min_obs_per_year = 2`,
  `min_years = 4`, `alpha = 0.05` (`threshold`/`window_days` unused in
  trend). It is best-effort: a zone whose cache lacks the red-edge
  (B05/B8A) or B11 bands is skipped without failing the ingestion. New
  progress events `fast_prewarm:{NDMI,NDRE}_trend{,_done,_failed}`
  mirror the existing format; `fast_prewarm:complete` / `:cancelled`
  unchanged. Unblocks the 3-mode selector wiring in `nemetonshiny`.

## \[0.83.3\] - 2026-06-14

### Fixed

- [`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md)
  and `ingest_s2_raw_bands_to_cache()` no longer require registered
  plots (spec 017). The S2 ingest is a placette-independent
  cache-priming step driven by the zone’s `zone_wkt` AOI, yet both paths
  still aborted with “No plots registered” — which broke cache priming
  for every zone created by
  [`create_monitoring_zone()`](https://pobsteta.github.io/nemeton/reference/create_monitoring_zone.md)
  /
  [`build_project_monitoring_zones()`](https://pobsteta.github.io/nemeton/reference/build_project_monitoring_zones.md)
  (geometry-only, no placettes, the app’s default since spec 017). They
  now resolve the zone AOI first and only fall back to the per-plot bbox
  when `zone_wkt` is absent; a zone with neither is still rejected.
  Regression covered by `test-aoi-alignment.R`.

## \[0.83.2\] - 2026-06-14

### Fixed

- `.assert_cache_has_bands()` (NDRE guard, spec 022): pinned the cli
  pluralisation quantity with `{cli::qty(missing)}` so the abort no
  longer fails with “Multiple quantities for pluralization” when both
  red-edge bands (B05 + B8A) are missing. Covered by `test-ndre.R`.

### Documentation

- FAST `trend` (spec 023): documented the `mosaic(fun = "max")`
  tile-overlap behaviour — per-tile slopes combined by max keep the
  larger decline magnitude on MGRS seams (a bounded, conservative high
  bias; single-tile AOIs unaffected).

## \[0.83.1\] - 2026-06-14

### Changed

- FAST `trend` mode (spec 023): `.fast_raster_trend()` now fits
  Theil-Sen / Mann-Kendall with a vectorised pre-filter + matrix-wide
  computation instead of a per-pixel
  [`terra::app`](https://rspatial.github.io/terra/reference/app.html)
  callback (~9× faster, byte-identical output). Rare tied-value pixels
  fall back to the exact tie-corrected `.mann_kendall()`.
  `terra::app(cores=)` and a furrr/PSOCK split were both measured slower
  than serial here, so the lever is vectorisation, not parallelism. A
  [`cli::cli_alert_info`](https://cli.r-lib.org/reference/cli_alert.html)
  reports the candidate-pixel count.

### Documentation

- Clarified the `alpha` parameter for trend mode: the Mann-Kendall
  p-value is two-sided, but the negative-slope gate makes the effective
  false-positive rate for a declared decline `alpha / 2` (default `0.05`
  = 2.5% one-sided).

## \[0.83.0\] - 2026-06-14

### Added

- `read_reconfort_alert_mask(con, zone_id, run_id, cache_dir, ...)`: the
  RECONFORT mirror of
  [`read_fordead_dieback_mask()`](https://pobsteta.github.io/nemeton/reference/read_fordead_dieback_mask.md),
  returning the categorical class raster (1 sain / 2 dépérissant / 3
  très-dépérissant) of the latest run.
  [`run_reconfort_dieback()`](https://pobsteta.github.io/nemeton/reference/run_reconfort_dieback.md)’s
  `persist` phase now writes that flat mask
  (`<cache_dir>/zone_<id>/reconfort_mask_<run_id>.tif`, best-effort).
  Lets nemetonshiny reuse its raster validation-sampling module 1:1 with
  `create_validation_sampling_plan(source = "RECONFORT")` (full FORDEAD
  parity, control plots included). Closes the core side of G4 (Option
  A).

## \[0.82.0\] - 2026-06-14

### Changed

- Broadleaf terrain-validation vocabulary
  `HEALTH_VALIDATION_STADES_FEUILLUS` finalised against the real DSF
  DEPERIS protocol (MB + MR criteria, A–F notation, \> 50 % crown-damage
  threshold): sain / deperissement_faible / deperissement_marque /
  deperissement_grave / mort / coupe_rase. “PROVISIONAL” note removed.

### Added

- `create_validation_sampling_plan(source = ...)` accepts `"RECONFORT"`
  (the function samples any single-layer categorical raster; the caller
  passes the RECONFORT class raster with `classes = c(2, 3)`,
  `control_classes = c(1)`). Unblocks the nemetonshiny “RECONFORT
  validation plan” sub-tab (L6 / G4).

## \[0.81.0\] - 2026-06-13

### Added

- Broadleaf QField terrain-validation schema (spec 021 G4, support for
  L6):
  `get_health_validation_schema(method = c("fordead", "reconfort"))`
  serves a broadleaf dieback vocabulary in `reconfort` mode
  (`HEALTH_VALIDATION_STADES_FEUILLUS` /
  `HEALTH_VALIDATION_CAUSES_FEUILLUS`). The stage→status mapping routes
  by method (a clearcut on a `reconfort_dieback` alert is a
  `false_positive`);
  [`ingest_health_validation()`](https://pobsteta.github.io/nemeton/reference/ingest_health_validation.md)
  detects the method from `alert.alert_type`. `fordead` mode unchanged.
  DEPERIS stage vocabulary provisional.

## \[0.80.0\] - 2026-06-13

### Added

- RECONFORT pixel diagnostic (spec 021, lot L5): `R/reconfort_outputs.R`
  recomputes CRswir/CRre per date from the ingested S2 (option B) and
  persists dated stacks;
  [`read_reconfort_pixel_series()`](https://pobsteta.github.io/nemeton/reference/read_reconfort_pixel_series.md)
  returns the observed CRswir/CRre series at a clicked pixel (no
  reticulate — no harmonic model). A best-effort `persist` phase + a
  `run_id` are wired into
  [`run_reconfort_dieback()`](https://pobsteta.github.io/nemeton/reference/run_reconfort_dieback.md).
  The S2 scene enumeration (THEIA/MUSCATE naming) is best-effort,
  pending validation against a real IOTA² run.

## \[0.79.0\] - 2026-06-13

### Added

- `reset_knowledge_manifest(confirm = TRUE)`: overwrites the writable
  project manifest copy with the packaged seed. The writable copy is
  created once and never auto-refreshed, so a stale copy kept listing
  documents the package no longer ships (e.g. the tutorials removed in
  0.75.0). Meant to back a “reset to packaged corpus” action in the
  nemetonshiny RAG admin tab.

## \[0.78.0\] - 2026-06-13

### Added

- Unified R5 dieback indicator with per-species routing (spec 021, lot
  L4):
  [`indicateur_r5_deperissement()`](https://pobsteta.github.io/nemeton/reference/indicateur_r5_deperissement.md)
  gains `reconfort_results` (+ `weights_reconfort`, `min_feuillus`,
  `feuillus_col`) and routes each unit to the method calibrated for its
  dominant species — RECONFORT (oak/chestnut/Scots pine) vs FORDEAD
  (spruce/fir), else `skipped_no_method`. New statuses
  `calculated_reconfort`, `skipped_no_reconfort`, `skipped_no_method`
  (replacing `skipped_no_resineux`). R5 stays a 0-100 column. Default
  RECONFORT weights are provisional.

## \[0.77.0\] - 2026-06-13

### Added

- RECONFORT post-process (spec 021, lot L3): `R/reconfort_postprocess.R`
  turns
  [`run_reconfort_dieback()`](https://pobsteta.github.io/nemeton/reference/run_reconfort_dieback.md)
  rasters into `reconfort_dieback` alerts (reclassify → 8-connectivity
  patches → centroids, continuous score as `stress_index`).
  [`classify_disturbance()`](https://pobsteta.github.io/nemeton/reference/classify_disturbance.md)
  extended to 3 methods (FAST + FORDEAD + RECONFORT) with a
  `method_overlap` flag. Migration `0006` (index on `alert(alert_type)`,
  PG + SQLite). A best-effort `postprocess` phase is wired into
  [`run_reconfort_dieback()`](https://pobsteta.github.io/nemeton/reference/run_reconfort_dieback.md).
  New exports `RECONFORT_CLASSES`, `RECONFORT_CONFIDENCE_WEIGHTS`,
  `RECONFORT_ALERT_CLASSES` (confidence weights are provisional, pending
  the upstream confusion matrix).

## \[0.76.2\] - 2026-06-13

### Changed

- RAG corpus: the 4 scanned BILJOU papers (Bréda 1993/2002/2008, Granier
  1996), demoted to `link_only` in 0.76.1, are now OCR’d (`tesseract`
  fra+eng, 300 dpi) and re-ingested as full-text. Prod corpus: 60
  full-text / 81 (6120 chunks). OCR text
  (`data-raw/references/biljou/ocr/*.md`) is gitignored (copyright).

### Added

- `data-raw/ocr_biljou_scans.sh`: reproduces the OCR of the scanned
  PDFs.

## \[0.76.1\] - 2026-06-13

### Fixed

- RAG corpus: 4 BILJOU PDFs are scanned images with no text layer
  (`pdf_text` → 0 chars) and failed full-text ingestion. Set to
  `link_only` (citable references) → prod corpus 81/81, 0 errors (56
  full-text + 25 references, 6033 chunks). OCR would be required for
  full-text.

### Added

- `data-raw/fill_corpus_prod.sh`: incremental (non-FRESH) prod corpus
  build to complete a partial run without re-ingesting everything.

## \[0.76.0\] - 2026-06-13

### Added

- `db_connect(url, read_only, connect_timeout = 10L)`: bounds the
  connection attempt. Passed to libpq (`connect_timeout`, seconds) on
  the PostgreSQL backend to cap the hang on an unreachable host; ignored
  for SQLite.

### Internal

- Tooling parity with `nemetonshiny`: dynamic version badge
  (`github/v/release`), `version-consistency` CI guard (DESCRIPTION =
  NEWS = CITATION), and a `release.yml` workflow (auto tag + GitHub
  release from `DESCRIPTION` on push to `main`).

## \[0.75.4\] - 2026-06-13

### Changed

- RAG corpus: 44 BILJOU reference papers (+ user-deposited Monnet &
  Peiffer) wired to full-text from the PDFs hosted by INRAE on the
  BILJOU portal (`appgeodb.nancy.inrae.fr/biljou/pdf/`). Ex-`copyright`
  rows retagged `license=HAL` (open archive, non-commercial), consistent
  with Bontemps/Charru. Also fills 2 institutional gaps (Bréthes 1997
  soils, Badeau RENECOFOR feasibility “Livre Jaune”). Manifest: 60
  full-text + 21 references (81/81, 0 skipped). Remaining references: 4
  non-BILJOU copyright papers, unhosted books (Quae/Biotope/AFORCE), EFI
  (dead links), portal-only docs.

### Added

- `data-raw/wire_biljou_pdfs.R` (filename → doc_id mapping).
  `.gitignore` extended to `data-raw/references/**/*.pdf` for the
  `biljou/` subfolder.

## \[0.75.3\] - 2026-06-13

### Changed

- RAG corpus: retrieved open-access PDFs (non-Cloudflare hosts) for 3
  docs, flipped from `link_only` to full-text `full`: Duplat & Tran-Ha
  1997 (EDP afs-journal), Larrieu IBP guide (CNPF v3.2), EU Forest
  Strategy COM(2021) 572 (EUR-Lex). Manifest: 14 full-text + 67
  references (81/81). Non-retrievable PDFs (Monnet via MDPI/HAL
  Cloudflare, OFB/ONF/CNPF portals, paywalls) stay `link_only`; direct
  links recorded in the references README.

## \[0.75.2\] - 2026-06-13

### Changed

- RAG corpus: the 21 `cleared`/`full` rows without an attached PDF
  (previously skipped at build) now all ingest. IPCC 2019 (Vol.4 Ch.4
  Forest Land) PDF retrieved → `full`; the other 20 → `link_only`
  citable references. Manifest: 81/81 ingestible, 0 skipped (11
  full-text + 70 references).
- Fixed `monnet_mermin_2014` metadata (it is *Forests* 5(9):2307-2326,
  DOI 10.3390/f5092307, open on HAL — was wrongly *Remote Sensing
  6(8)*); added open HAL `source_url` for `duplat_tranha_1997` and
  `larrieu_2018_ibp`.

### Added

- `data-raw/link_only_skipped.R` (reproducible) and a manual-download
  section in `data-raw/references/README.md` for the OA PDFs behind
  anti-bot walls.

## \[0.75.1\] - 2026-06-13

### Changed

- RAG corpus: lifted the D5 license gate across the whole manifest — the
  50 `to_confirm` rows (BILJOU + 4 copyright papers) are now `cleared`
  (explicit override). All being `abstract_only`, they ingest as citable
  references (`link_only`), not full text. Manifest: 81 cleared / 0
  to_confirm. Prod pgvector re-synced (FRESH): 60 docs (10 full-text +
  50 references), 2354 chunks, 0 missing embeddings; 21 skipped (cleared
  `full` without an attached PDF — kept `full` for later full-text
  ingestion).

### Added

- `data-raw/clear_all_to_confirm.R` (reproducible status flip) and
  `data-raw/build_corpus_prod.sh` (FRESH prod-corpus rebuild wrapper).

## \[0.75.0\] - 2026-06-13

### Changed

- RAG knowledge corpus (E7) curation of
  `inst/extdata/knowledge_corpus_v1.csv` (spec 009/009.1): removed the
  12 internal MIT seed docs (tutorials + specs 005/008); added 54
  references cited by the BILJOU tool (INRAE Nancy, forest water-balance
  model) under the conservative D5 license gate (`to_confirm` /
  `abstract_only` / `copyright`); promoted 8 institutional reports to
  `cleared` (ONF/RENECOFOR `LO-Etalab`, FAO paper 56 `CC-BY-NC`, EFI
  WSCTU n°1 `CC-BY`) with public source URLs. Manifest 39 → 81 docs (31
  cleared / 50 to_confirm); full-text build plan 7 → 10 PDFs.

### Added

- `data-raw/{add_biljou_refs,clear_biljou_institutional,url_biljou_institutional}.R`
  — reproducible provenance scripts for the corpus curation above.

## \[0.74.1\] - 2026-06-12

### Fixed

- `build_project_monitoring_zones(..., replace = TRUE)` no longer fails
  with `FOREIGN KEY constraint failed` when re-building a project whose
  zones already own child rows (validation plots, FORDEAD alerts) on the
  **SQLite** backend. Root cause: the SQLite schema (`0001_init.sql`)
  had dropped the `ON DELETE CASCADE` clauses that the PostgreSQL schema
  carries on `plot.zone_id → monitoring_zone(id)` and
  `alert.plot_id → plot(id)`, so the upsert’s
  `DELETE FROM monitoring_zone` was blocked under
  `PRAGMA foreign_keys = ON`. `.delete_project_zones()` now deletes the
  chain explicitly, child-first (`alert` → `plot` → `monitoring_zone`),
  in a single transaction — portable across both backends. No schema
  migration: adding the cascade on SQLite would require a table rebuild,
  incompatible with
  [`db_migrate()`](https://pobsteta.github.io/nemeton/reference/db_migrate.md)’s
  single wrapping transaction (`PRAGMA foreign_keys` is a no-op inside a
  transaction, and `defer_foreign_keys` does not clear the deferred
  violation left by the parent `DROP TABLE`).

## \[0.74.0\] - 2026-06-12

### Added

- RECONFORT end-to-end orchestration (spec 021, lot L2b.3):
  `run_reconfort_dieback(con, zone_id, cache_dir, …)` chains env → model
  → mask → tile → S2 ingest → vendored IOTA² map-production (sampling +
  classification ×2 + OSO masking + continuous score), producing the
  classification / probability / continuous-score rasters (EPSG:2154)
  and a `run_meta.json`. Each run stages a writable copy of the vendored
  glue (scripts + `iota2/` subtree + model + mask + year-partitioned S2
  symlinks) under `cache_dir`, keeping the installed package read-only.
  8 phases with a `progress_callback`. A post-condition guard aborts
  when the IOTA² subprocess (whose return code the upstream driver
  ignores) produces no continuous-score raster.
- `ensure_reconfort_oso_mask()` + `RECONFORT_OSO_MASK`: the OSO 2021
  deciduous mask (~54 MB) is fetched on demand, MD5-verified and cached,
  with a `local_path` fallback (custom mask) — mirroring the RF model
  fetch (L2a). `binary_mask` control: `NULL` → OSO, a path → custom,
  `FALSE` → unmasked.
- Vendored map-production glue (Apache-2.0):
  `run_map_production_reconfort.py`, `mask_and_compress_rasters.py`, the
  two IOTA² cfg generators, and the static `iota2/` inputs (config,
  nomenclature, `external_features/custom_index.py` moved to its
  canonical path, `vector_db/random_points.*`).

### Notes

- A real run needs the `nemeton-reconfort` conda env + a GEODES
  account + tens of GB of S2 + OTB/Shark batch execution — opt-in, never
  in CI; unit tests mock every external step. The post-process → `alert`
  table stays in lot L3.

## \[0.73.0\] - 2026-06-11

### Added

- RECONFORT IOTA²-native S2 ingestion (spec 021, lot L2b.2):
  `reconfort_aoi_tiles()` resolves the Sentinel-2 MGRS tile(s) covering
  an AOI from a bundled France grid
  (`inst/extdata/s2_mgrs_tiles_fr.geojson`, 188 tiles, no network);
  `reconfort_ingest_s2()` downloads MUSCATE L2A from GEODES (`pygeodes`)
  and unzips into the IOTA² layout, driving the vendored upstream
  scripts via a conda subprocess. GEODES config via
  `options(nemeton.geodes_config)`. Default collection
  `THEIA_REFLECTANCE_SENTINEL2_L2A` (the upstream `MUSCATE_*` example id
  400s on GEODES; confirmed by a real smoke). `reconfort_ingest_s2()`
  writes a per-run pygeodes config whose `download_dir` matches the
  per-tile `zip_path` (in the caller-supplied project cache, like
  FORDEAD’s `cache_dir`), so download and unzip agree on the path; that
  copy carries the api_key so it lives in a private mode-600 tempfile,
  never in the cache, wiped after each tile. Post-condition guards abort
  when the (error-swallowing, exit-0) upstream downloader leaves
  `zip_path` empty or the unzip produces no scene folder. Heavy/opt-in,
  never in CI; end-to-end plumbing validated by a real smoke
  (`data-raw/smoke_reconfort_ingest.R`).

## \[0.72.0\] - 2026-06-11

### Added

- RECONFORT Python/IOTA² foundations (spec 021, lot L2b.1):
  `.ensure_reconfort_python()` locates and validates the conda IOTA²
  environment (`nemeton-reconfort`, never bootstrapped — cadrage D2);
  `RECONFORT_BANDS` (B04/B05/B06/B8A/B11/B12); vendored
  `inst/python/reconfort/custom_index.py` (CRswir/CRre indices,
  Apache-2.0, attributed in `inst/NOTICE`). No real run yet (pipeline in
  L2b.2/L2b.3).

## \[0.71.0\] - 2026-06-11

### Added

- RECONFORT model fetch (spec 021, lot L2a): `ensure_reconfort_model()`
  downloads the calibrated Random-Forest model on demand (5.7–197 MB,
  Apache-2.0), verifies size + MD5, and caches it; `local_path`
  short-circuits to a copy already on disk. `RECONFORT_MODELS` registry
  (4 versions) + `reconfort_model_info()`. No IOTA²/Python in this lot;
  upstream training code is out of scope. Base URL overridable via
  `options(nemeton.reconfort_model_base_url)`.

## \[0.70.0\] - 2026-06-11

### Added

- RECONFORT validity domain (spec 021, lot L1):
  [`check_reconfort_validity()`](https://pobsteta.github.io/nemeton/reference/check_reconfort_validity.md),
  [`load_reconfort_validity_zones()`](https://pobsteta.github.io/nemeton/reference/load_reconfort_validity_zones.md),
  `RECONFORT_VALIDITY_DEPARTMENTS` (6 Centre-Val de Loire departments)
  and `RECONFORT_VALIDITY_SPECIES` (oak CHE / chestnut CHT / Scots pine
  PS). Ships `inst/extdata/reconfort_validity_zones.geojson` + the
  `data-raw/` build script. G3 guard-rail is **advisory, not blocking**
  (`advisory = TRUE`): RECONFORT has no upstream geographic lock. No
  Python in this lot.

### Deferred

- The `health_reconfort` NDP flag and `reconfort_anomalies` datasource
  (spec 021 §5) are postponed: they assumed a FORDEAD parity
  (`health_fordead` / `fordead_anomalies`) that never existed and does
  not fit the current `augmented` semantics of
  [`detect_ndp()`](https://pobsteta.github.io/nemeton/reference/detect_ndp.md).

## \[0.69.2\] - 2026-06-11

### Fixed

- `.fast_raster_trend()` (FAST `mode = "trend"`, spec 023): a year with
  a single in-season scene yields a one-layer SpatRaster, on which
  `terra::app(sub, fun)` errors (“number of values returned by ‘fun’ is
  not appropriate”). Replaced by layer-count-robust cell-wise primitives
  (`nlyr - countNA`,
  [`terra::median`](https://rspatial.github.io/terra/reference/summarize-generics.html)).
  Covered by `test-fast-trend.R`.

### Added

- spec 021 (RECONFORT, 3rd health-monitoring method for broadleaves):
  design docs only — `plan.md` (6 open questions resolved against the
  verified upstream repo) + `spec.md`. ADR-013 amendment A4
  (multi-method health monitoring) lives in `nemetonplateform`.

### Changed

- CI back to green (R-CMD-check, tests, coverage, pkgdown). The `tests`
  job now runs the real suite via
  [`devtools::test()`](https://devtools.r-lib.org/reference/test.html);
  `R-CMD-check` uses `--no-tests`/`--no-build-vignettes`; `pkgdown`
  gains `rsconnect` and a complete reference index (111 missing topics
  added). A capability guard (`skip_if_terra_write_broken()`) skips
  raster tests on a GitHub runner exhibiting a terra “no valid
  constructor” anomaly (not reproducible locally; the whole suite passes
  locally), running them fully everywhere else.

## \[0.67.0\] - 2026-06-04

### Added

- [`prune_orphan_zone_caches()`](https://pobsteta.github.io/nemeton/reference/prune_orphan_zone_caches.md):
  removes `zone_<id>/` cache directories whose zone no longer exists in
  `monitoring_zone` (orphaned by the spec-020 zone upsert, which assigns
  new ids). Covers the FAST / FORDEAD / sampling per-zone caches;
  `dry_run = TRUE` previews; shared caches (`sentinel2/`, `lidar_*`) are
  never touched.

## \[0.66.0\] - 2026-06-04

### Added

- Monitoring zones from UGF × BD Forêt v2 strata (spec 020): a project
  can own up to 4 zones `<project>_tot/_feu/_res/_mix` (UGF union, and
  its intersection with broadleaf / conifer / mixed strata classified
  via `tfv_g11`). New exports
  [`build_project_monitoring_zones()`](https://pobsteta.github.io/nemeton/reference/build_project_monitoring_zones.md),
  [`create_monitoring_zone()`](https://pobsteta.github.io/nemeton/reference/create_monitoring_zone.md)
  (zone-only, no placettes — spec 017),
  [`find_zones_by_project()`](https://pobsteta.github.io/nemeton/reference/find_zones_by_project.md).
  Empty strata are skipped with a warning; `replace = TRUE` performs an
  idempotent upsert.
- Migration 0005 (pg + sqlite): `monitoring_zone` uniqueness relaxed
  from `project_uuid` to `(project_uuid, name)` — N zones per project.

### Fixed

- `register_monitoring_zone(project_uuid = …)` fetched the inserted zone
  id by `project_uuid` alone, which could return the wrong id under the
  spec-020 multi-zone model. Now keyed by `(project_uuid, name)`.

## \[0.65.3\] - 2026-06-03

### Added

- LRU GC for the FAST 0-4 mask cache:
  [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  writes a timestamped `fast_alert_<ts>.tif` per call, so the mask
  directory grew unbounded. `.fast_alert_mask_gc()` now keeps at most
  `getOption("nemeton.fast_mask_keep", 20)` masks per zone (LRU by
  mtime), mirroring `.fast_raster_gc()` for the continuous COGs.

### Fixed

- The continuous-cache GC no longer deletes 0-4 masks.
  `.fast_raster_gc()` matched `^fast_.*\.tif$`, which caught
  `fast_alert_*` masks when `result_cache_dir == mask_cache_dir`
  (validation sampling on `fast_sampling/`). Tightened to
  `^fast_[A-Z].*\.tif$` (continuous
  `fast_NDVI_`/`fast_NBR_`/`fast_NDMI_` only), so the two caches are
  GC’d independently.

## \[0.65.2\] - 2026-06-03

### Changed

- FAST D6 cache COGs now use a verbose, deterministic filename
  `fast_<INDEX>_<MODE>_thr<threshold>_<from>_<to>_w<window>_<hash8>.tif`
  (was `fast_<index>_<mode>_<hash>.tif`). Key parameters are legible
  straight from the name; an 8-char slice of the unchanged D6 hash still
  discriminates the scene-id list and mask polygon. Same parameters
  yield the same name, so cache idempotence is preserved. Pre-0.65.2
  files are no longer matched as hits — they recompute on first demand
  and are reclaimed by the LRU GC; remove them manually to free disk at
  once (see NEWS).

## \[0.65.1\] - 2026-06-03

### Fixed

- `.prewarm_fast_alerts()` now pre-warms the 6 FAST combinations
  (NDVI/NBR/NDMI × count/rolling) instead of 4, matching the public
  `read_fast_alert_rasters()` orchestrator. NDMI was added in 0.65.0 but
  the prewarm loop still skipped it, so the first NDMI selection in the
  app paid a cold compute instead of a D6 cache hit. A scene without B11
  (NDMI) takes the existing best-effort skip path (warn + `_failed`
  event), like NBR without B12. No API change.

## \[0.65.0\] - 2026-06-03

### Added

- `read_fast_alert_rasters()`: convenience orchestrator that builds the
  full FAST diagnostic in one call — the three indices (NDVI, NBR, NDMI)
  in both modes (count, rolling), i.e. up to six rasters. Returns a
  named list keyed `"<index>_<mode>"`; each map shares the COG cache,
  the content-addressed result cache (spec 017 D6) and the zone mask.
  Missing index → `NULL` slot (stable shape). `indices`/`modes` restrict
  the set.

### Fixed

- NDMI FAST alert maps were never produced: `.enumerate_cache_scenes()`
  had no `NDMI` branch in its `index` switch, so an NDMI request matched
  zero cached scenes and `read_fast_alert_raster(index = "NDMI")` /
  [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  always returned `NULL` despite B08 + B11 being cached. The switch now
  maps `NDMI -> B08 + B11` and aborts on an unknown index instead of
  failing silently (spec 019 regression).

## \[0.64.0\] - 2026-06-03

### Added

- NDMI index in the FAST health-monitoring subsystem (spec 019):
  `NDMI = (B08 - B11) / (B08 + B11)` (NIR − SWIR1), a
  vegetation-moisture proxy.
  [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md),
  [`extract_pixel_timeseries()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_timeseries.md),
  [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  and
  [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  accept `index/indices = "NDMI"`;
  [`read_s2_band_raster()`](https://pobsteta.github.io/nemeton/reference/read_s2_band_raster.md)
  /
  [`read_s2_band_stack()`](https://pobsteta.github.io/nemeton/reference/read_s2_band_stack.md)
  accept band `"B11"`. The FAST default stays NDVI (back-compatible);
  the D6 cache key includes the index, so NDMI COGs (`fast_NDMI_*`)
  never collide with existing NDVI/NBR caches.

### Changed

- [`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md)
  accepts `bands = "NDMI"` and now caches B11 systematically
  (best-effort, spec 019 D3): a scene lacking the B11 asset is skipped
  without failing NDVI/NBR ingestion. `.s2_required_bands()` maps
  `NDMI -> B08, B11`; `.cache_scene_bands()` gains an `optional_bands`
  argument.

## \[0.63.0\] - 2026-06-03

### Added

- `R/knowledge-corpus.R` — public API for RAG corpus administration
  (spec 009.2), so a `nemetonshiny` admin tab can edit the manifest and
  import the corpus without re-implementing business logic:
  [`knowledge_manifest_vocab()`](https://pobsteta.github.io/nemeton/reference/knowledge_manifest_vocab.md)
  (single source of truth for the controlled vocabularies),
  `knowledge_manifest_path(writable)` (packaged seed vs writable project
  copy, D1),
  [`read_knowledge_manifest()`](https://pobsteta.github.io/nemeton/reference/read_knowledge_manifest.md),
  [`validate_knowledge_manifest()`](https://pobsteta.github.io/nemeton/reference/validate_knowledge_manifest.md)
  (structured issues incl. license-gate D5 invariants),
  [`write_knowledge_manifest()`](https://pobsteta.github.io/nemeton/reference/write_knowledge_manifest.md)
  (deterministic minimal quoting), and
  `build_knowledge_corpus(con, …, dry_run, progress)` (ingestion
  orchestrator returning a structured per-document report).

### Changed

- `data-raw/build_knowledge_corpus.R` reduced to a thin CLI wrapper over
  [`build_knowledge_corpus()`](https://pobsteta.github.io/nemeton/reference/build_knowledge_corpus.md);
  environment-variable semantics (including the “no fallback to
  `NEMETON_DB_URL`” safety rule) preserved.
- `tests/testthat/test-knowledge-corpus-manifest.R` now consumes
  [`knowledge_manifest_vocab()`](https://pobsteta.github.io/nemeton/reference/knowledge_manifest_vocab.md)
  instead of duplicating the controlled vocabularies.

## \[0.62.0\] - 2026-06-02

### Added

- [`ingest_knowledge_reference()`](https://pobsteta.github.io/nemeton/reference/ingest_knowledge_reference.md)
  — exported reference-only ingestion for the RAG corpus (spec 009.1
  §5). Stores a single citation chunk (title, author, year, URL +
  optional abstract) without the protected full text; records
  `link_only` / `abstract_only` under the JSON `metadata.ingestion_mode`
  (no schema change). Delegates chunk/embed/ insert to
  [`ingest_knowledge_document()`](https://pobsteta.github.io/nemeton/reference/ingest_knowledge_document.md)
  (DRY).
- `data-raw/build_knowledge_corpus.R` now routes `abstract_only` /
  `link_only` manifest rows (previously skipped) through
  [`ingest_knowledge_reference()`](https://pobsteta.github.io/nemeton/reference/ingest_knowledge_reference.md),
  under the same D5 license gate.

## \[0.61.2\] - 2026-06-02

### Changed

- RAG corpus manifest: license arbitration (spec 009.1 D5, decided by
  Pascal). `bernard_doridant_2024_fordead` (ONF/DSF, basis of the R5
  guardrails) cleared as Licence Ouverte;
  `set_revue_foret_croissance_climat` cleared as open/CC-BY (the only
  `to_confirm` row with a local PDF, now ingestible). The four copyright
  papers (Mouret 2022, Fassnacht 2016, McCool 1987, Beven & Kirkby 1979)
  stay `to_confirm`. Manifest is now 35 cleared / 4 to_confirm.

## \[0.61.1\] - 2026-06-02

### Fixed

- RAG corpus manifest (`inst/extdata/knowledge_corpus_v1.csv`): the
  `set_revue_foret_croissance_climat` row was `status = cleared` while
  its `license` was the literal `to-confirm` placeholder, which would
  have let `build_knowledge_corpus.R` ingest it despite an unconfirmed
  license (contrary to spec 009.1 D5). Status reset to `to_confirm`.

### Added

- `tests/testthat/test-knowledge-corpus-manifest.R` — integrity guards
  for the packaged corpus manifest: column set, unique slug `doc_id`,
  controlled enums (`license` / `status` / `ingest_strategy` / `lang` /
  `doc_type` / `license_commercial_ok`), valid family/profile codes, and
  the D5/§5 safety invariants (a `cleared` row needs a confirmed
  license; a `copyright` document is never `full`-ingested).
- `inst/NOTICE`: a “RAG knowledge corpus” section attributing the corpus
  sources by license class.

## \[0.61.0\] - 2026-06-02

### Added

- [`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md)
  gains opt-in `prewarm_alerts = FALSE` +
  `prewarm_mask_cache_dir = NULL` (spec 018). When
  `prewarm_alerts = TRUE`, a successful ingestion chains on four
  [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  calls (`NDVI`/`NBR` × `count`/`rolling`, default threshold,
  `window_days = 30`) so the four usual FAST alert maps land in the D6
  result cache and the app’s FAST tab is instant on first visit.
  Per-combination failures warn and are skipped (the others still
  complete); the pre-warm polls `cancel_path` between combinations and
  never starts on a cancelled ingestion. New internal helper
  `.prewarm_fast_alerts()`. Progress heartbeat events
  `fast_prewarm:<index>_<mode>` / `_done` / `_failed`.

## \[0.60.0\] - 2026-06-02

### Removed

- `read_obs_pixel()`, `list_fast_alerts_for_zone()` and
  `detect_alerts()` (deprecated in v0.58.0) are removed. Use
  [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md)
  /
  [`extract_pixel_timeseries()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_timeseries.md)
  and
  [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  /
  [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  instead. Files `R/read_obs_pixel.R`, `R/fast_alerts.R`, `R/alerts.R`
  and their `man/` pages deleted; exports removed from `NAMESPACE`.
- `CREATE TABLE obs_pixel` (and the PG `create_hypertable` call) removed
  from `0001_init.sql` (PG + SQLite): fresh databases never create the
  table. Migration `0004_drop_obs_pixel.sql` is kept for existing
  databases (idempotent DROP, no-op on a fresh DB).

## \[0.58.0\] - 2026-06-02

### Removed

- [`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md)
  no longer extracts per-plot means nor inserts into `obs_pixel`; it
  only primes the COG band cache (B04/B08/B12). STAC resolution, the
  on-disk band cache and the `s2:*` heartbeats are unchanged. The
  `n_obs_inserted` summary field is gone; `skip_cached` now operates on
  the COG cache (a scene is skipped when all its required band COGs
  already exist on disk).
- Internal helpers `.insert_obs_pixel()` and `.find_cached_obs_dates()`
  removed; `.extract_scene_obs()` replaced by `.cache_scene_bands()`.

### Changed

- Migration `0004_drop_obs_pixel.sql` (PG + SQLite) drops the
  `obs_pixel` table (idempotent). The pure per-pixel FAST diagnostic
  ([`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md),
  spec 017) has been its only path since v0.55.0.

### Deprecated

- `read_obs_pixel()`, `list_fast_alerts_for_zone()` and
  `detect_alerts()` (all legacy `obs_pixel` consumers) are deprecated
  and emit a
  [`cli::cli_warn`](https://cli.r-lib.org/reference/cli_abort.html);
  scheduled for removal in v0.60.0. Use the per-pixel COG cache
  ([`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md)
  /
  [`extract_pixel_timeseries()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_timeseries.md))
  and
  [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  /
  [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  instead.

## \[0.57.0\] - 2026-06-02

### Added

- Opt-in multi-core scene processing (spec 017 D4).
  [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md)
  and
  [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  /
  [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  gain a `parallel = FALSE` argument; when `TRUE` and `furrr` is
  installed the per-scene index compute runs in
  [`furrr::future_map()`](https://furrr.futureverse.org/reference/future_map.html)
  (caller sets the
  [`future::plan()`](https://future.futureverse.org/reference/plan.html)).
  Workers return
  [`terra::wrap()`](https://rspatial.github.io/terra/reference/wrap.html)-ed
  rasters that the main process unwraps; results are identical to
  sequential. Falls back to sequential when `furrr` is absent. Closes
  spec 017.

## \[0.56.0\] - 2026-06-01

### Added

- Content-addressed persistence of the FAST alert raster (spec 017 D6).
  [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  gains `cache_result = TRUE` and `result_cache_dir = NULL`: the
  continuous raster is written as a COG keyed by a hash of its inputs
  (scenes + index + threshold + mode + window_days + dates + mask WKT),
  so a same-input revisit is served instantly from disk and the cache
  self-invalidates on any change. At most
  `getOption("nemeton.fast_raster_keep", 20)` COGs kept per zone.
- [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  passes `cache_result` / `result_cache_dir` through; quartiles are
  recomputed from the persisted COG without a raster recompute. Hash via
  [`rlang::hash`](https://rlang.r-lib.org/reference/hash.html) (no
  `digest` dependency).

## \[0.55.2\] - 2026-06-01

### Fixed

- [`db_migrate()`](https://pobsteta.github.io/nemeton/reference/db_migrate.md)
  : `INSERT INTO schema_migration … ON CONFLICT DO NOTHING` (sans
  colonne cible) n’est valide que sur SQLite ≥ 3.35.0 ; routage par
  backend vers `INSERT OR IGNORE` sur SQLite (no-op sous PostgreSQL).
- [`.insert_fordead_alerts()`](https://pobsteta.github.io/nemeton/reference/dot-insert_fordead_alerts.md)
  et `detect_alerts()` : ajout de `WHERE 1=1` sur le `SELECT` des
  `INSERT … SELECT … ON CONFLICT` pour lever l’ambiguïté d’analyse
  UPSERT/jointure de SQLite (`near "DO": syntax error`). Complète le
  correctif `.insert_obs_pixel()` de la v0.55.1.
- Tests de non-régression SQLite ajoutés
  (`test-fordead-alert-insert-sqlite.R`, `helper-sqlite.R`).

## \[0.55.1\] - 2026-06-01

### Fixed

- `.insert_obs_pixel()` : correction d’une erreur fatale
  `near "DO": syntax error` sur le backend SQLite local.
  L’`INSERT … SELECT … ON CONFLICT … DO NOTHING` souffrait de
  l’ambiguïté d’analyse UPSERT/jointure de SQLite ; ajout d’une clause
  `WHERE 1=1` sur le `SELECT` pour lever l’ambiguïté (no-op sous
  PostgreSQL). Test de non-régression SQLite ajouté. \## \[0.55.0\] -
  2026-05-31

### Changed

- FAST alert map (`read_fast_alert_raster`) is now **mono-index**: new
  `index = c("NDVI","NBR")` (default NDVI) and a single `threshold`
  replace `threshold_ndvi`/`threshold_nbr`; the NDVI-OR-NBR combination
  is dropped (spec 017 D1).
- `compute_fast_alert_mask` discretises into **quartiles of the
  strictly-positive pixels** (class 0 = no alert; classes 1-4 =
  `c(0, q25, q50, q75, Inf)`) for both `count` and `rolling`, replacing
  the fixed breaks (spec 017 D2). `breaks` stays overridable.
- `read_fast_alert_raster` enumerates scenes **from the COG cache**, not
  from `obs_pixel` — the raster diagnostic is now independent of
  placettes (spec 017 D3). `con`/`zone_id` are used only for the UGF
  mask.

### Added

- Internal helpers `.enumerate_cache_scenes()`, `.s2_scene_date()`,
  `.fast_alert_quartile_breaks()`.
- `specs/017-fast-alert-raster-perf/spec.md` (D1-D6; perf phases D6/D4
  follow in v0.56.0 / v0.57.0).

## \[0.54.0\] - 2026-05-31

### Changed

- Test-DB isolation guard. Integration DB access now goes through
  `.guard_test_db()` + `.test_db_connect()` in `helper-monitoring.R`,
  which require `NEMETON_DB_URL_TEST` to be set, distinct from
  `NEMETON_DB_URL`, and free of application tables
  (`projects`/`users`/`parcels`). This prevents the destructive
  `DROP TABLE … CASCADE` integration helper from wiping a production DB
  (villards incidents 2026-05-25 & 2026-05-31). Without
  `NEMETON_DB_URL_TEST`, integration tests skip (suite stays green).
  Override with `NEMETON_DB_URL_TEST_ALLOW_DESTRUCTIVE=TRUE`.

### Added

- `tests/testthat/test-helper-guards.R` — offline tests for the guard.
- `.Renviron.example` documenting `NEMETON_DB_URL` /
  `NEMETON_DB_URL_TEST`.

## \[0.53.0\] - 2026-05-31

### Added

- `ingest_sentinel2_timeseries(..., cancel_path = NULL)` — cooperative
  file-based cancellation. The worker polls `file.exists(cancel_path)`
  between tiles; when the flag appears it exits cleanly after the
  current tile, keeping already-committed tiles. The summary gains a
  `status` column (`"success"` / `"cancelled"`) and an `s2:cancelled`
  progress event.
- `run_fordead_dieback(..., cancel_path = NULL)` — same, polled at phase
  boundaries (after ingest / fit / predict). Returns
  `status = "cancelled"` with a `phase` field; emits
  `fordead:cancelled`. The Python subprocess is not force-killed.
- A cancel flag already present at entry is ignored as a stale leftover
  (with a warning); `cancel_path = NULL` performs zero filesystem polls.

### Changed

- The
  [`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md)
  summary `data.frame` now carries a trailing `status` column (additive;
  by-name access unaffected).

## \[0.52.1\] - 2026-05-30

### Fixed

- [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md)
  now aligns per-scene layers onto the **union** of their extents
  (NA-padding via
  [`terra::extend()`](https://rspatial.github.io/terra/reference/extend.html))
  instead of cropping to the intersection. Fixes multi-tile MGRS AOIs
  (e.g. villards on T31TFM ⊂ T31TGM) where the pixel NDVI/NBR map was
  silently trimmed to the narrowest tile’s strip.
- Multi-CRS guard in
  [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md):
  layers in a different CRS are reprojected onto the first layer’s CRS
  before the union; non-coinciding grids fall back to a single
  [`terra::resample()`](https://rspatial.github.io/terra/reference/resample.html)
  onto the widest layer.
- The FAST alert path
  ([`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  /
  [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md))
  is unchanged — its per-MGRS-tile grouping
  - `mosaic(fun = "max")` already covers multi-tile AOIs and avoids
    double-counting the S2 overlap strip; rationale comment updated.

### Changed

- [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md)
  “Skipped N/total scenes (incomplete cache)” message downgraded from a
  per-call `cli_warn` to `rlang::inform(.frequency = "once")` (was
  spamming ~12 identical lines per Shiny load).

## \[0.52.0\] - 2026-05-29

### Added

- RAG knowledge base for AI perspectives (E7, spec 009) — seven exported
  functions in `R/rag.R`:
  [`enable_rag()`](https://pobsteta.github.io/nemeton/reference/enable_rag.md),
  [`ingest_knowledge_document()`](https://pobsteta.github.io/nemeton/reference/ingest_knowledge_document.md),
  [`embed_query()`](https://pobsteta.github.io/nemeton/reference/embed_query.md),
  [`retrieve_knowledge()`](https://pobsteta.github.io/nemeton/reference/retrieve_knowledge.md),
  [`list_knowledge_documents()`](https://pobsteta.github.io/nemeton/reference/list_knowledge_documents.md),
  [`delete_knowledge_document()`](https://pobsteta.github.io/nemeton/reference/delete_knowledge_document.md),
  [`format_citations()`](https://pobsteta.github.io/nemeton/reference/format_citations.md).
- Opt-in RAG migration `inst/db/migrations/{pg,sqlite}/rag/0004_rag.sql`
  (`knowledge_document` + `knowledge_chunk`), applied by
  [`enable_rag()`](https://pobsteta.github.io/nemeton/reference/enable_rag.md)
  rather than the default
  [`db_migrate()`](https://pobsteta.github.io/nemeton/reference/db_migrate.md)
  sequence (PostgreSQL needs pgvector; ADR-012).
- Dual-backend retrieval: pgvector `<=>` on PostgreSQL, R-side cosine on
  SQLite (JSON-encoded embeddings). Embedding providers: Mistral
  (default), OpenAI, Voyage AI.
- `pdftools` added to Suggests (offline PDF ingestion).

### Changed

- `vector(3072)` embedding column carries **no** ivfflat index (pgvector
  caps ivfflat/hnsw at 2000 dims); PostgreSQL retrieval is exact KNN.
  halfvec(3072)+hnsw deferred to ADR-012 when the corpus grows.

## \[0.49.1\] - 2026-05-27

### Added

- `create_validation_sampling_plan(..., control_classes = c(0L))` — new
  argument to relax the strict “class 0 = healthy” filter for control
  plots. Useful on heavily disturbed zones where no class-0 cell exists
  (villards FAST: all 8471 UGF pixels were class 4).
- Enriched warning when no control candidates : the message now reports
  the alert raster’s class distribution to help the user pick a relaxed
  `control_classes` value.
- `alert_class` column of control plots now reflects the actual cell
  value (was hard-coded to `0L`).

## \[0.49.0\] - 2026-05-27

### Changed

- All raster readers in the FAST / FORDEAD pipeline mask their outputs
  to the UGF polygon by default (`apply_zone_mask = TRUE`). Pixels
  outside the UGFs become `NA`. The on-disk COG cache is unchanged
  (still a rectangle aligned to the pixel grid) ; the mask is applied
  after read, before return. Spec 016.
- [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md),
  [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md),
  [`read_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_mask.md),
  [`read_fordead_dieback_mask()`](https://pobsteta.github.io/nemeton/reference/read_fordead_dieback_mask.md)
  gain `apply_zone_mask = TRUE` / `mask_polygon = NULL` arguments. Pass
  `apply_zone_mask = FALSE` for the pre-v0.49.0 rectangle output.
- [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md)
  gains `mask_polygon = NULL`. Lower-level helper without `con` /
  `zone_id`, the polygon must be passed explicitly.
- [`extract_pixel_timeseries()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_timeseries.md)
  gains `zone_polygon = NULL` / `warn_outside_zone = TRUE`. No raster
  mask (single-point query), only a warning when the click sits outside
  the UGFs.

### Added

- Internal helper `.apply_zone_mask(raster, zone_polygon)` in
  `R/zone_aoi.R`. Wraps
  [`terra::mask()`](https://rspatial.github.io/terra/reference/mask.html)
  with CRS reprojection and a defensive `tryCatch` (failure → unmask
  with `cli_warn`).

### Notes

- `read_obs_pixel()` is unchanged. The existing
  `plot.zone_id = $zone_id` filter IS the UGF membership filter de facto
  (plots are registered inside the UGFs by
  [`register_monitoring_zone()`](https://pobsteta.github.io/nemeton/reference/register_monitoring_zone.md)).
  No spatial `ST_Within` post-filter added.

## \[0.48.3\] - 2026-05-27

### Fixed

- Cache S2 : memoize the COG tile native extent per MGRS code in a
  session-scoped environment. The tile-aware second chance introduced in
  v0.48.2 was paying ~10-25 s per band per scene for the GET range that
  reads the COG header, even though all bands of all dates of the same
  MGRS tile share the same native extent. Villards full re-validation
  drops from ~1 h to ~50 s.

### Added

- Internal helpers `.s2_tile_ext_cache` (environment),
  `.s2_tile_ext_memoize(tile_code, href)`, and
  `.s2_tile_ext_cache_clear()` (test helper).

## \[0.48.2\] - 2026-05-27

### Fixed

- Cache S2 predicate gains a tile-aware second chance : when the
  snap-to-grid check (v0.48.1) says STALE, the COG header is read lazily
  (`terra::rast(href)`, ~1 s, no pixel decode) to obtain the tile’s
  native extent, `needed_ext` is clipped to that extent, and the
  predicate is retried. Fires CACHE-HIT when the cached file is the
  legitimate clip of the AOI to the MGRS tile boundary (the common case
  on multi-tile AOIs like villards spanning T31TFM + T31TGM). Eliminates
  the residual “fake STALE” after v0.48.1’s snap-to-grid.

## \[0.48.1\] - 2026-05-27

### Fixed

- Cache S2 validation predicate switches from raw-float
  `.ext_contains(tol = 40m)` to pixel-grid-aware
  `.ext_contains_at_grid(res, tol_pixels = 1)`. Snaps both extents to
  the COG’s pixel grid before comparison → sub-pixel jitter from
  `sf::st_transform(zone_polygon, raster_crs)` is eliminated at the
  source. Resolves villards CACHE-STALE storm (~6 h ingest → ~30 s on a
  warm cache).
- New ENV bypass `NEMETON_S2_CACHE_SKIP_VALIDATION` (`"TRUE"` or `"1"`)
  — emergency escape hatch to trust every cached file blindly.
- Diagnostic log on CACHE-STALE now shows snapped extents + signed
  per-side margin (`delta_m`) for quick triage.

### Added

- Internal helpers `.snap_ext_to_grid(ext, res)` and
  `.ext_contains_at_grid(outer, inner, res, tol_pixels)`.
- Internal helper `.cache_skip_validation()` (env var check).

## \[0.48.0\] - 2026-05-26

### Added

- `lasR` fallback to derive MNT/MNH from cached `.laz` tiles when IGN
  pre-rasterized downloads fail. See
  [`compute_dtm_chm_from_laz()`](https://pobsteta.github.io/nemeton/reference/compute_dtm_chm_from_laz.md),
  `resolve_project_dem/chm(try_compute_from_laz = TRUE)`. Diagnostic
  helpers `probe_ign_lidar_tile()` /
  [`probe_ign_lidar_tiles()`](https://pobsteta.github.io/nemeton/reference/probe_ign_lidar_tiles.md)
  classify IGN failures. `lasR (>= 0.10.0)` in Suggests.

## \[0.47.5\] - 2026-05-26

### Fixed

- [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md)
  (spec 010) now computes the intersection of per-scene extents and
  crops each layer to that common extent before `terra::rast(layers)`.
  Fixes `[rast] extents do not match` triggered by mixed-vintage cache
  files (different AOI snapping across app sessions). Returns `NULL`
  with a warn if no overlap. Unblocks Carte FAST, Alertes FAST, FAST
  validation sampling.

## \[0.47.4\] - 2026-05-25

### Fixed

- Bump cache-hit tolerance from `1 * max(res)` (10/20 m) to
  `4 * max(res)` (40/80 m). 1-pixel tolerance still triggered
  CACHE-STALE on villards because previous-session cache files were
  written for a slightly different `sf::st_union(parcels)` polygon.

## \[0.47.3\] - 2026-05-25

### Fixed

- `.ext_contains(outer, inner, tolerance = 0)` gains a `tolerance`
  argument (CRS units). The cache-hit lookup in `.get_s2_band_raster()`
  now passes `tolerance = max(terra::res(r_cached))` so a sub-pixel
  mismatch between the cached extent and the AOI doesn’t trigger a
  CACHE-STALE. Closes the villards CACHE-STALE storm — projected refetch
  from ~4 h to ~10-30 min. Strict (`tolerance = 0`) default for
  back-compat.
- `[s2_cache]` verbose log now reports the tolerance value when
  CACHE-STALE fires anyway: `… (tol=10m), refetching`.

## \[0.47.2\] - 2026-05-25

### Fixed

- `tests/testthat/helper-monitoring.R::with_clean_db()` now refuses to
  run when `NEMETON_DB_URL_TEST` is unset or equal to `NEMETON_DB_URL`
  (the helper’s `reset_schema()` would otherwise wipe the user’s
  production monitoring data). Override via
  `NEMETON_DB_URL_TEST_ALLOW_DESTRUCTIVE=TRUE` for CI on an empty DB.
  Closes the gap that destroyed villards on 2026-05-25.

## \[0.47.1\] - 2026-05-25

### Fixed

- [`.fordead_is_installed()`](https://pobsteta.github.io/nemeton/reference/dot-fordead_is_installed.md)
  and
  [`.ensure_fordead_python()`](https://pobsteta.github.io/nemeton/reference/dot-ensure_fordead_python.md)
  swap
  [`cli::cli_alert_warning()`](https://cli.r-lib.org/reference/cli_alert.html)
  /
  [`cli::cli_alert_info()`](https://cli.r-lib.org/reference/cli_alert.html)
  for
  [`cli::cli_warn()`](https://cli.r-lib.org/reference/cli_abort.html) /
  [`cli::cli_inform()`](https://cli.r-lib.org/reference/cli_abort.html)
  so the emitted warning / message condition is catchable by
  `expect_warning()` / `expect_message()` (the `_alert_*` family is
  cosmetic only). No user-visible change.
- `test-fordead-python.R` — `.assert_fordead_system` test captures
  [`base::requireNamespace`](https://rdrr.io/r/base/ns-load.html) before
  mocking so the mock’s else-branch doesn’t recurse into itself.

Suite `test-fordead-python.R` 57 ✓ (was 3 fails). Closes the « ~9 échecs
préexistants » documented in v0.43.2.

## \[0.47.0\] - 2026-05-25

### Added

- `fordead_alert_mask(alert_raster, classes, buffer_m)` — exported.
  Extracts alert cells from a categorical 0-4 SpatRaster (FORDEAD
  `dieback_mask` or FAST mask), preserves their class value (NA
  elsewhere), with optional metric buffer dilation. Output is suitable
  both as mask AND as priority raster.
- `compute_fast_alert_mask(con, zone_id, ..., cache_dir, mask_cache_dir, breaks)`
  — exported. Discretises \[read_fast_alert_raster()\] (v0.46.0) to the
  0-4 scale aligned with FORDEAD, persists under
  `<mask_cache_dir>/zone_<id>/fast_alert_<ts>.tif`.
- `read_fast_alert_mask(con, zone_id, run_id, cache_dir)` — exported.
  Strict mirror of \[read_fordead_dieback_mask()\] reading the persisted
  0-4 mask, NULL when no file matches.
- `create_validation_sampling_plan(zone, alert_raster, n_validation, n_control, classes, buffer_m, source, seed)`
  — exported. Single entry point returning an `sf` POINT (EPSG:2154)
  combining validation plots (unequal-probability GRTS on the alert
  mask) + control plots (equiprobable GRTS on healthy class 0), with TSP
  visit order. Spec 014 phase A.

### Internal

- Helpers `.draw_grts_weighted()`, `.draw_grts_equiprobable()`,
  `.compute_visit_order()` in `R/validation_sampling.R`.

## \[0.46.0\] - 2026-05-24

### Added

- `read_fast_alert_raster(con, zone_id, threshold_ndvi, threshold_nbr, date_from, date_to, mode, window_days, cache_dir)`
  — exported. Produces a single-band `SpatRaster` (EPSG:2154) of FAST
  alerts at native S2 pixel resolution. Two modes: `"count"` (integer
  per-pixel alert-day count) and `"rolling"` (continuous deficit
  magnitude on the trailing window). Multi-tile MGRS AOIs handled via
  per-tile compute + mosaic. Spec 013.
- Internal helpers `.compute_alert_count()`, `.compute_alert_rolling()`,
  `.s2_mgrs_tile()` in `R/fast_alert_raster.R`.

## \[0.45.0\] - 2026-05-23

### Changed

- FAST
  ([`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md))
  and FORDEAD-ingest (`ingest_s2_raw_bands_to_cache()`) now resolve
  their Sentinel-2 AOI through `monitoring_zone.zone_wkt` via the new
  shared helper
  [`.get_zone_aoi()`](https://pobsteta.github.io/nemeton/reference/dot-get_zone_aoi.md)
  (moved to `R/zone_aoi.R`). Both pipelines crop the COG to the same
  extent → the on-disk cache is reusable across them. Spec 012.
- `.extract_scene_obs()` gains an optional `crop_aoi` argument.
- Defensive fallback to per-plot bbox + warn when `zone_wkt` is empty or
  unparseable.

### Added

- `R/zone_aoi.R` — shared resolver `.get_zone_aoi(con, zone_id)`.

## \[0.44.0\] - 2026-05-23

### Added

- Migration `0003_project_uuid` (PG + DuckDB) adding
  `monitoring_zone.project_uuid TEXT` and a partial UNIQUE index on
  non-NULL values. Spec 011.
- `register_monitoring_zone(..., project_uuid = NULL)` — optional new
  argument, persisted on the zone row when non-NULL.
- `find_zone_by_project(con, project_uuid)` — new exported function
  returning the bound zone id or `integer(0)`. Does **not** fall back to
  a `name`-based lookup.

## \[0.43.2\] - 2026-05-23

### Fixed

- [`.same_path()`](https://pobsteta.github.io/nemeton/reference/dot-same_path.md)
  (`R/fordead_python.R`) collapses `/./`, duplicate slashes and a
  trailing slash before comparing — `normalizePath(mustWork = FALSE)`
  leaves non-existent paths untouched, so the identity test produced
  false negatives whenever one input had a redundant segment.
- `.validate_date_range()` (`R/fordead_stac.R`) wraps
  [`as.Date()`](https://rdrr.io/r/base/as.Date.html) in `tryCatch`:
  recent R errors on an unparseable string instead of returning `NA`
  with a warning, which was swallowing the actionable “must parse as a
  date (ISO yyyy-mm-dd)” message.
- `diagnose_s2_cache()` (`R/monitoring.R`) orphan cleanup uses
  `unlink( recursive = TRUE)` — `recursive = FALSE` never removes a
  directory, even an empty one, so the cleanup branch was a silent
  no-op.
- `test-monitoring.R` progress-callback assertion expects the
  `s2:cache_lookup` event introduced earlier and indexes events by
  `current` key rather than by position.

## \[0.41.2\] - 2026-05-20

### Fixed

- Sentinel-2 STAC searches returned ESA reprocessing duplicates (the
  same acquisition republished under a new processing baseline) as
  distinct scenes — doubling the cache footprint (~14 % of scenes on a
  real zone) and feeding FORDEAD two items with the same `datetime`.
  [`stac_search_s2()`](https://pobsteta.github.io/nemeton/reference/stac_search_s2.md)
  and
  [`.build_stac_collection_for_aoi()`](https://pobsteta.github.io/nemeton/reference/dot-build_stac_collection_for_aoi.md)
  now collapse such duplicates by acquisition identity (mission +
  sensing time + orbit + MGRS tile), keeping the latest baseline.

### Added

- Internal helpers `.s2_split_product_id()` and
  `.dedup_s2_reprocessed()` — Sentinel-2 reprocessing-duplicate
  detection and removal.

## \[0.41.1\] - 2026-05-20

### Fixed

- FORDEAD version probe read the `fordead.version` *attribute* (a
  function, not a string), so the installed version never matched the
  pin and `pip install --upgrade` ran on every
  [`run_fordead_dieback()`](https://pobsteta.github.io/nemeton/reference/run_fordead_dieback.md)
  call.
  [`.fordead_python_version()`](https://pobsteta.github.io/nemeton/reference/dot-fordead_python_version.md)
  now reads `importlib.metadata.version("fordead")`; the pipeline start
  banner reuses the same probe, so `fordead_version` is reported
  correctly instead of `NA`.

### Added

- Internal helper
  [`.python_capture_stdout()`](https://pobsteta.github.io/nemeton/reference/dot-python_capture_stdout.md)
  — mockable [`system2()`](https://rdrr.io/r/base/system2.html) wrapper
  used by the FORDEAD version probe.

## \[0.40.0\] - 2026-05-20

### Added

- `theia_signed_href()` — resolves a `/vsicurl/`-prefixed signed THEIA
  asset URL via the `teledetection` Python SDK (reticulate).
- [`load_theia_source()`](https://pobsteta.github.io/nemeton/reference/load_theia_source.md)
  year mode now signs the asset URL through the SDK and reads it via
  `/vsicurl/` — the validated authenticated path for THEIA assets.

## \[0.39.1\] - 2026-05-20

### Fixed

- `theia_configure_s3()` reads `TLD_ACCESS_KEY` / `TLD_SECRET_KEY` (the
  THEIA API-key pair) instead of `THEIA_S3_*`, and the S3 region is
  `sm1` (not `us-east-1`). GDAL `/vsis3/` reads the THEIA assets
  directly — no Python SDK needed.

## \[0.39.0\] - 2026-05-20

### Added

- `stac_get_item()` — fetch a single STAC item by id.
- `resolve_theia_assets()` /
  [`load_theia_source()`](https://pobsteta.github.io/nemeton/reference/load_theia_source.md)
  gain a `year` argument to target one year of an annual THEIA
  collection (FORMSpoT). `formspot` in `FR.json` gains
  `item_id_template`, `asset_template` and `years`.

## \[0.38.0\] - 2026-05-20

### Added

- `theia_configure_s3()` — configures GDAL `/vsis3/` for authenticated
  reads of the THEIA S3 object store; credentials from
  `THEIA_S3_ACCESS_KEY` / `THEIA_S3_SECRET_KEY` env vars.
- `services.theia_s3` entry in `FR.json` (endpoint, bucket).

### Changed

- `resolve_theia_assets()` returns `/vsis3/` paths (gateway / `s3://` /
  `https://` hrefs are normalised).
- [`load_raster_source()`](https://pobsteta.github.io/nemeton/reference/load_raster_source.md)
  `path` argument accepts remote (`s3://`, `http(s)://`, `/vsi*`) paths,
  not only local files.

## \[0.37.0\] - 2026-05-20

### Changed

- THEIA STAC API endpoint corrected to
  `https://api.stac.teledetection.fr` (verified against the FORMSpoT
  data-access notebook). `services.theia_stac` documents the required
  teledetection API-key authentication.
- FORMSpoT metadata verified: collection `FORMSpoT`, yearly items
  `FORMSpoT-{year}` (2014-2024), `height_{year}` assets, height in
  decimetres.

### Added

- New datasource `formspot_delta` — FORMSpoT-∆ forest-disturbance
  polygons (`consumed_by`: R5, T2).

## \[0.36.1\] - 2026-05-20

### Fixed

- `services.theia_stac.url` set to the verified THEIA MTD STAC API root;
  `forms_t` gains `stac_collection: "forms-t"`.
- Theia STAC resolver `"to confirm"` guard now uses a substring match,
  correctly rejecting the `"to confirm at the Theia catalogue"`
  placeholders.

## \[0.36.0\] - 2026-05-20

### Added

- THEIA STAC resolver (`R/theia_stac.R`): `stac_search_items()`,
  `resolve_theia_assets()` and
  [`load_theia_source()`](https://pobsteta.github.io/nemeton/reference/load_theia_source.md)
  materialise the Theia datasources from the THEIA STAC API. New
  `services.theia_stac` entry in `FR.json` (STAC API URL still to
  confirm). Closes the deferred Phase 2 STAC-resolution item.

## \[0.35.2\] - 2026-05-20

### Changed

- `formspot` datasource entry: FORMSpoT is wired into the C1/P1/P2/B2
  indicators through the existing `chm` argument (the shared CHM
  interface used by FORMS-T and chm_opencanopy). The `consumed_by` block
  now names the precise indicator functions, `products` splits into
  `height` / `biomass`, and an `integration_note` documents the
  integration path.

## \[0.35.1\] - 2026-05-20

### Fixed

- `formspot` datasource entry: FORMSpoT is confirmed published as the
  THEIA STAC collection `FORMSpoT`; the entry now carries the verified
  `stac_catalog` / `stac_collection` fields instead of the provisional
  preprint-stage note.

## \[0.35.0\] - 2026-05-20

### Added

- Theia data sources, phase 3d:
  [`indicateur_w2_zones_humides()`](https://pobsteta.github.io/nemeton/reference/indicateur_w2_zones_humides.md)
  gains a `water_occurrence` argument (Theia `theia_water`);
  [`indicateur_r3_secheresse()`](https://pobsteta.github.io/nemeton/reference/indicateur_r3_secheresse.md)
  gains `soil_moisture` / `sm_relief_strength` arguments (Theia
  `theia_soil_moisture`); new exported helper
  [`units_add_species_from_raster()`](https://pobsteta.github.io/nemeton/reference/units_add_species_from_raster.md)
  fills a species column from the Theia `theia_species` product. Closes
  Phase 3 of the Theia chantier. Backward-compatible.

## \[0.34.0\] - 2026-05-20

### Added

- Theia data sources, phase 3c:
  [`indicateur_r3_secheresse()`](https://pobsteta.github.io/nemeton/reference/indicateur_r3_secheresse.md)
  gains `snow` and `snow_relief_strength` arguments — a Theia
  `theia_snow` snow-cover-duration raster attenuates the drought stress
  (snowpack as a seasonal water reserve). Backward-compatible.

## \[0.33.0\] - 2026-05-20

### Added

- Theia data sources, phase 3b: exported helpers
  [`texture_to_fertility_score()`](https://pobsteta.github.io/nemeton/reference/texture_to_fertility_score.md)
  and
  [`texture_to_erosion_resistance()`](https://pobsteta.github.io/nemeton/reference/texture_to_erosion_resistance.md);
  [`indicateur_f1_fertilite()`](https://pobsteta.github.io/nemeton/reference/indicateur_f1_fertilite.md)
  gains a `"theia_soil"` source + `texture` argument;
  [`indicateur_f2_erosion()`](https://pobsteta.github.io/nemeton/reference/indicateur_f2_erosion.md)
  gains a `texture` argument. Wires the Theia `theia_soil` product into
  the F1/F2 indicators.

## \[0.32.0\] - 2026-05-20

### Added

- Theia data sources, phase 3a:
  [`indicateur_c2_ndvi()`](https://pobsteta.github.io/nemeton/reference/indicateur_c2_ndvi.md)
  gains a `fapar` argument (FAPAR-based vitality) and
  [`indicateur_a1_couverture()`](https://pobsteta.github.io/nemeton/reference/indicateur_a1_couverture.md)
  gains an `fvc` argument (FVC-based tree coverage), wiring the Theia
  `s2_biophysical` product into the C2 and A1 indicators. Both arguments
  are optional and backward-compatible.

### Changed

- [`indicateur_a1_couverture()`](https://pobsteta.github.io/nemeton/reference/indicateur_a1_couverture.md):
  `land_cover` now defaults to `NULL` (required only in legacy mode,
  ignored in FVC mode).

## \[0.31.0\] - 2026-05-20

### Added

- [`load_raster_source()`](https://pobsteta.github.io/nemeton/reference/load_raster_source.md)
  gains a `path` argument so path-less `raster_local` datasources (the
  Theia products) can be loaded from a locally downloaded file.
- New exported helper
  [`get_datasource_product()`](https://pobsteta.github.io/nemeton/reference/get_datasource_product.md)
  returning the metadata of one sub-product of a multi-product
  datasource (e.g. `forms_t` height/volume/biomass).

## \[0.30.0\] - 2026-05-20

### Added

- Theia data sources, phase 1b: `theia_water`, `theia_soil_moisture`,
  `s2_l2a_muscate`, `theia_species`, `theia_lst` and `formspot` declared
  in `inst/datasources/FR.json`, completing Phase 1 (catalogue) of the
  Theia chantier. Declarative only — no core indicator code changed.

## \[0.29.0\] - 2026-05-20

### Added

- Theia data sources, phase 1a: `s2_biophysical` (LAI/FAPAR/FVC),
  `theia_soil` (texture fractions) and `theia_snow` (Let-it-snow
  collection) declared in `inst/datasources/FR.json`, with `consumed_by`
  wiring to the C2/A1/B2, F1/F2 and R3/W indicators respectively.
  Declarative only — no core indicator code changed.

## \[0.28.0\] - 2026-05-20

### Added

- `forms_t` dataset declared in `inst/datasources/FR.json`: the FORMS-T
  Theia time-series of canopy height (10 m), growing stock volume (30 m)
  and aboveground biomass (30 m) maps over metropolitan France (Schwartz
  et al. 2023, ESSD). Documents the `consumed_by` wiring of the height
  product into the CHM path of the C1, P1, P2 and B2 indicators.

## \[0.21.1\] - 2026-05-12

### Fixed

- DuckDB migration `0001_init.sql` rejected by the parser on
  `GENERATED ALWAYS AS IDENTITY` and `ON DELETE CASCADE`. Replaced with
  explicit `CREATE SEQUENCE` + `DEFAULT nextval(...)` and dropped the
  cascade actions from FK clauses. Fixes the “Base de suivi non
  configurée” error on first launch of `nemetonshiny` with a local
  DuckDB backend.

## \[0.19.11\] - 2026-04-24

### Changed

- [`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
  now clamps `n_base + n_over` to the candidate-frame capacity upfront,
  preserving the Base/Over ratio and emitting a `cli_warn()`. Prevents
  the silent LPM2 fallback that could drop all Over plots on small AOIs
  with strict forest-cover / slope filters.

### Added

- Two new unit tests covering the clamp logic: ratio preservation,
  minimum-1-Over guarantee, and warning signature.

## \[0.19.10\] - 2026-04-24

### Changed

- [`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
  now auto-simplifies the stratification (drops TPI, then type) when the
  full 3D combination would contain thin strata, instead of skipping
  GRTS entirely. A `cli_inform()` reports which dimensions were dropped.
  Extends GRTS coverage to small AOIs where the 3D stratification
  produces too many singletons.

### Added

- Internal helper `.fit_stratum()` plus four unit tests covering
  degradation, fully-thin edge cases, and constant-dimension handling.

## \[0.19.9\] - 2026-04-24

### Changed

- [`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
  now prints an informative
  [`cli::cli_inform()`](https://cli.r-lib.org/reference/cli_abort.html)
  message on the two previously silent GRTS-skip paths (no usable
  stratification, `spsurvey` not installed), listing the concrete
  reasons. Users no longer have to guess why the draw fell back to LPM2
  or random.

## [0.19.7](https://github.com/pobsteta/nemeton/compare/v0.19.6...v0.19.7) - 2026-04-24

### Fixed

- `.compute_forest_cover()` now aligns its vectorised output using a
  carried `.fc_id` column instead of
  [`row.names()`](https://rdrr.io/r/base/row.names.html), which some sf
  versions rewrite on intersection. Fixes silent “all-zero” forest cover
  leading to empty candidate sets in
  [`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md).

## [0.19.6](https://github.com/pobsteta/nemeton/compare/v0.19.5...v0.19.6) - 2026-04-24

### Performance

- `.compute_forest_cover()` vectorised: ~40-80× faster on typical GRTS
  loads (3000 candidates × 50 mask polygons now in ~0.7 s instead of
  30-60 s), removing the UI freeze on create_sampling_plan() calls.

## [0.19.5](https://github.com/pobsteta/nemeton/compare/v0.19.4...v0.19.5) - 2026-04-24

### Changed

- [`detect_ndp()`](https://pobsteta.github.io/nemeton/reference/detect_ndp.md)
  emits `"height_lidar"` in the augmented vector when
  `chm_source == "lidar_hd"`, distinct from the existing `"height_ml"`
  flag used for Open-Canopy.

## [0.19.4](https://github.com/pobsteta/nemeton/compare/v0.19.3...v0.19.4) - 2026-04-24

### Fixed

- [`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
  no longer floods the console with sf’s “attribute variables are
  assumed to be spatially constant” warning (one per candidate ×
  polygon). `.compute_forest_cover()` now sets
  [`sf::st_agr()`](https://r-spatial.github.io/sf/reference/st_agr.html)
  to `"constant"` and wraps `st_intersection()` in
  [`suppressWarnings()`](https://rdrr.io/r/base/warning.html).

## [0.19.3](https://github.com/pobsteta/nemeton/compare/v0.19.2...v0.19.3) - 2026-04-24

### Changed

- Flip every BD Forêt v2 TFV row in
  `inst/extdata/bdforet_v2_mapping.csv` from `confidence = "ambiguous"`
  to `"clear"` (9 rows touched). The secondary candidate stays in
  `alt_context_key` for reference.

### Fixed

- [`cv_from_bdforet()`](https://pobsteta.github.io/nemeton/reference/cv_from_bdforet.md)
  no longer reports non-forest codes (FF0, FO0, LA4, LA6) as `$unmapped`
  — these are explicitly mapped to `NA` and are silently excluded from
  the CV. Only codes truly absent from the mapping are surfaced as
  unmapped.

## [0.19.2](https://github.com/pobsteta/nemeton/compare/v0.19.1...v0.19.2) - 2026-04-24

### Changed

- Tour optimisation now uses
  [`TSP::solve_TSP()`](https://michael.hahsler.net/TSP/reference/solve_TSP.html)
  (nearest_insertion + 2-opt) — same recipe as tutorial 09-sampling.
  Hand-rolled fallback kept when the `TSP` package is not installed.
  `TSP (>= 1.2.0)` added to `Suggests`.

## [0.19.1](https://github.com/pobsteta/nemeton/compare/v0.19.0...v0.19.1) - 2026-04-24

### Fixed

- [`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
  now assigns `visit_order` from a real nearest-neighbor + 2-opt walking
  tour (start = south-easternmost Base plot) instead of from the draw
  order. The polyline drawn by the Shiny map is no longer a zig-zag
  across the AOI.

## [0.19.0](https://github.com/pobsteta/nemeton/compare/v0.18.0...v0.19.0) - 2026-04-24

### Added

- `compute_sample_size(cv, target_error, alpha, N)` — Cochran formula
  with iterative Student-t refinement and optional finite-population
  correction. (`R/sample_size.R`)
- [`cv_typology()`](https://pobsteta.github.io/nemeton/reference/cv_typology.md)
  / `cv_lookup(context_key, position)` — lookup over the 8 generic
  forest contexts with low / mid / high CV bounds on basal area G/ha.
  Reference CSV at `inst/extdata/cv_typology.csv` (editable by the
  caller via the `file =` argument).
- [`bdforet_v2_mapping()`](https://pobsteta.github.io/nemeton/reference/bdforet_v2_mapping.md)
  — 32 BD Forêt v2 TFV codes mapped to the generic contexts, with a
  confidence flag (`clear` / `ambiguous`) and a secondary candidate for
  the ambiguous ones. Reference CSV at
  `inst/extdata/bdforet_v2_mapping.csv`.
- `cv_from_bdforet(bdforet_sf, position, aoi, tfv_col)` — area- weighted
  CV for an AOI, plus a diagnostic summary (per-TFV share, ambiguous
  codes, unmapped codes).
- [`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
  now accepts `target_error`, `cv`, `alpha` and `over_ratio`: `n_base`
  is computed via
  [`compute_sample_size()`](https://pobsteta.github.io/nemeton/reference/compute_sample_size.md)
  when these are provided, with the result attached to the plan as
  `attr(plan, "sample_size")`.
- Library-level sampling pipeline
  [`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
  — GRTS stratified when CHM/DEM/BD Forêt layers are available, with
  LPM2 (spatially-balanced) and random fallbacks.
- QField re-ingestion layer (`R/qgis_import.R`): `import_qfield_gpkg()`,
  [`validate_field_data()`](https://pobsteta.github.io/nemeton/reference/validate_field_data.md),
  [`aggregate_plot_metrics()`](https://pobsteta.github.io/nemeton/reference/aggregate_plot_metrics.md),
  [`attach_field_data_to_units()`](https://pobsteta.github.io/nemeton/reference/attach_field_data_to_units.md),
  [`tag_field_data_sources()`](https://pobsteta.github.io/nemeton/reference/tag_field_data_sources.md).
- QField project export `create_qfield_project()` producing a
  ready-to-use `.qgz` (ZIP of `.qgs` XML + GPKG) with zero new hard
  dependency.
- Placette / arbre schema module (`R/field_schema.R`) used on both
  export and re-ingestion sides.
- [`detect_ndp()`](https://pobsteta.github.io/nemeton/reference/detect_ndp.md)
  alternative path: placettes → NDP 2, full tree inventory (≥ 10
  trees/plot on average) → NDP 3.
- New data source `field_qfield` in `inst/datasources/FR.json`.
- `inst/extdata/cv_typology.csv` and
  `inst/extdata/bdforet_v2_mapping.csv` — editable reference tables.

### Changed

- `bdforet_v2_mapping.csv` now carries a `label_key` column (the
  normalized French libellé per TFV code).
  [`cv_from_bdforet()`](https://pobsteta.github.io/nemeton/reference/cv_from_bdforet.md)
  does a two-pass join — TFV code first, label fallback — so projects
  where the IGN WFS delivers libellés (instead of codes) in the `tfv`
  field no longer return NA / 0 % coverage.
- File renames: `R/qfield_export.R` → `R/qgis_export.R`,
  `R/qfield_import.R` → `R/qgis_import.R`, tests renamed accordingly.
  The exported function names (`create_qfield_project`,
  `import_qfield_gpkg`) are unchanged.

### Fixed

- [`cv_from_bdforet()`](https://pobsteta.github.io/nemeton/reference/cv_from_bdforet.md)
  normalizes incoming TFV values (trim, dashify separators, uppercase)
  before the lookup, so inputs like `FF2_64_64` or `" ff2-64-64 "`
  resolve to `FF2-64-64` as expected.

## Prior versions

See [NEWS.md](https://pobsteta.github.io/nemeton/NEWS.md) for the
complete narrative history (0.1.0 onwards).
