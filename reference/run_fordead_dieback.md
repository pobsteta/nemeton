# Run the FORDEAD dieback detection pipeline on a monitoring zone

Orchestrates fordead 2.x via reticulate. The pipeline derives its AOI
from \`monitoring_zone.zone_wkt\`, ensures the Sentinel-2 COG cache
contains every required band (\`FORDEAD_BANDS\`), assembles a STAC
\`ItemCollection\` over local hrefs, and runs FORDEAD \`fit()\` +
\`predict()\` on top. Six phases :

## Usage

``` r
run_fordead_dieback(
  con,
  zone_id,
  cache_dir,
  dates_training = c("2018-01-01", "2020-12-31"),
  dates_monitoring = c(as.character(seq(Sys.Date(), by = "-18 months", length.out =
    2)[2]), as.character(Sys.Date())),
  vegetation_index = "CRSWIR",
  threshold_anomaly = 0.16,
  max_cloud = 20,
  output_dir = tempfile("fordead_"),
  mask_cache_dir = NULL,
  keep_output = FALSE,
  replace = TRUE,
  python_env = NULL,
  min_pixels = 5L,
  connectivity = 8L,
  verbose = TRUE,
  progress_callback = NULL,
  cancel_path = NULL,
  source_s2 = NULL,
  moteur = c("natif", "python")
)
```

## Arguments

- con:

  A \`DBIConnection\`. Used to resolve the AOI (from
  \`monitoring_zone.zone_wkt\`) and, in the \`persist\` phase, to insert
  FORDEAD centroids into the \`alert\` table.

- zone_id:

  Integer or character. Identifier of an existing row in
  \`monitoring_zone\`.

- cache_dir:

  Character(1). Root of the COG cache, typically
  \`\<project\>/cache/layers/sentinel2\`. Created if absent. Shared with
  \[ingest_sentinel2_timeseries()\] (FAST pipeline) so already-cached
  bands are reused on repeat runs.

- dates_training:

  Length-2 character vector defining the training window. Default
  \`c("2018-01-01", "2020-12-31")\` — a 2-year calibrated baseline
  (ADR-013) anchored on the start of Sentinel-2 dense coverage,
  sufficient to fit the harmonic model without polluting the baseline
  with recent disturbances.

- dates_monitoring:

  Length-2 character vector defining the monitoring window. The end may
  be \`NA_character\_\` to mean "open / latest". Default is a rolling
  18-month window ending today, i.e. \`c(as.character(seq(Sys.Date(), by
  = "-18 months", length.out = 2)\[2\]), as.character(Sys.Date()))\`.
  The 18-month span is long enough to capture a full vegetation cycle
  plus the early stages of a slow dieback, and short enough to keep the
  diagnostic actionable.

- vegetation_index:

  Only \`"CRSWIR"\` (calibrated ONF/DSF 2024). FORDEAD is mono-index;
  any other value is rejected. Default \`"CRSWIR"\`.

- threshold_anomaly:

  Numeric in \`\[0.05, 0.50\]\`. Default \`0.16\` (calibrated).

- max_cloud:

  Numeric. Maximum scene cloud cover ( the phase-0 STAC search. Default
  20.

- output_dir:

  Character. Where FORDEAD writes its full raster working set (≈1000+
  GeoTIFFs: \`ANOMALY\_\*\`, \`CRSWIR\`, \`PREDICTION\`, masks, …).
  Defaults to a fresh \`tempfile("fordead\_")\`, which is wiped when the
  session ends. See \`keep_output\` to retain the working set in the
  project cache instead.

- mask_cache_dir:

  Character or \`NULL\`. Root of the FORDEAD persistent cache where the
  categorical 0-4 dieback mask is written (one small GeoTIFF per run).
  When \`NULL\` (default), it is derived as the sibling of
  \`cache_dir\`: \`file.path(dirname(cache_dir), "fordead")\` — i.e.
  \`\<project\>/cache/layers/fordead\` for the conventional layout. The
  mask is saved as
  \`\<mask_cache_dir\>/zone\_\<zone_id\>/dieback_mask\_\<YYYYMMDDTHHMMSS\>.tif\`,
  the exact path \[read_fordead_dieback_mask()\] looks up.

- keep_output:

  Logical. When \`TRUE\` and \`output_dir\` is left at its default,
  FORDEAD runs directly inside the project cache
  (\`\<mask_cache_dir\>/zone\_\<zone_id\>/run\_\<YYYYMMDDTHHMMSS\>/\`)
  so the full raster working set survives the session — useful to re-run
  \`postprocess\` with different \`min_pixels\` / \`connectivity\`
  without re-\`fit\`/\`predict\`. Default \`FALSE\` (working set in a
  temporary directory). Ignored when \`output_dir\` is supplied
  explicitly. The categorical dieback mask is persisted regardless of
  this flag.

- replace:

  Logical. When \`TRUE\` (default) the run is \*\*idempotent\*\*: the
  zone's prior \`fordead_dieback\` alerts are deleted before the new
  ones are inserted (same DB transaction), and stale on-disk outputs of
  the zone (older \`dieback_mask\_\*.tif\` and \`model\_\*/\` bundles)
  are pruned after the new ones are written. When \`FALSE\`, results
  accumulate (and a re-run can hit the alert UNIQUE constraint).

- python_env:

  Character. Virtualenv name. Defaults to
  \`Sys.getenv("NEMETON_FORDEAD_ENV", "nemeton-fordead")\`.

- min_pixels:

  Integer. Minimum FORDEAD patch size (in pixels) to be considered an
  alert. Default 5.

- connectivity:

  Integer 4 or 8. Default 8.

- verbose:

  Logical. Print progress via \`cli\`. Default \`TRUE\`.

- progress_callback:

  Optional function called at each phase of the pipeline. Receives a
  single named list with \`current\` (event key) and, when meaningful,
  \`completed\`, \`total\`, \`phase_name\`. Phases emitted, in order:
  \`"ingest"\`, \`"stac_assembly"\`, \`"fit"\`, \`"predict"\`,
  \`"postprocess"\`, \`"persist"\`. During \`"ingest"\` the \`s2:\*\`
  events from \`ingest_s2_raw_bands_to_cache()\` also pass through
  verbatim (search / scene / band_cached / band_fetched / complete).
  Exceptions raised inside the callback are swallowed so a buggy UI
  never aborts the pipeline. Default \`NULL\` (silent).

- cancel_path:

  Optional character path to a cooperative cancellation flag file. When
  \`NULL\` (default) no polling happens. When a path is given, the
  worker checks \`file.exists(cancel_path)\` at each phase boundary
  (after ingest, fit, predict); if the file appears the current phase is
  allowed to finish, then the pipeline exits with \`status =
  "cancelled"\` and a \`phase\` field naming the phase reached. The
  Python subprocess is \*\*not\*\* force-killed (reticulate has no
  reliable interrupt). A flag already present at entry is ignored as a
  stale leftover — the caller must delete it before each call. A
  \`fordead:cancelled\` progress event is emitted.

- moteur:

  \`"natif"\` (default since mission 156, spec 075 section 10 bis:
  native R/Rust port of FORDEAD 2.1.1, no Python and no reticulate call;
  blocks of rows, same scenes, dates and threshold; output layers in the
  fordead format; \`run_meta.json\` carries \`moteur = "natif"\` and
  \`mention_moteur = "portage de FORDEAD 2.1.1"\`) or \`"python"\`
  (FORDEAD itself through reticulate; still available, no deprecation
  warning). The default changed from \`"python"\` to \`"natif"\`: pass
  \`moteur = "python"\` to get the previous behaviour. Real-run trial on
  the Jura (470,596 pixels): classes, first-dieback dates and alerts
  identical between both engines. \*\*Grid CRS\*\* (mission 162): if all
  the retained scenes (training and monitoring) share one CRS, the grid
  takes that CRS (no reprojection: same behaviour as before mission 160
  and as the python engine, e.g. the Jura, all in T31TGM, even though
  its centre is at 6.08 deg E). If the CRSs are mixed (area straddling
  the 6 deg E border), the grid takes the northern UTM zone of the
  centre of the area's bounding box (EPSG 326NN, zone =
  \`floor((lon + 180) / 6) + 1\`), so it no longer depends on which
  scene comes first, and bands of other CRSs are reprojected onto it,
  nearest neighbour, on the cell centres (exact PROJ transform;
  \`stackstac.stack(epsg = ...)\` uses GDAL's approximate transformer,
  tolerance 0.125 px, so a pixel close to a source-cell edge may
  differ). Limit: an area that is almost always in one zone changes grid
  if one period contains a scene of the other zone. Southern hemisphere
  and UTM exceptions (32V, 31X-37X) are not handled (outside France).
  The python engine does not handle mixed CRSs (stackstac refuses them
  without \`epsg=\`).

- source_s2:

  Sentinel-2 reflectance source (mission 096): \`NULL\` (default:
  nothing changes, same search, same cache, same outputs as before),
  \`"theia"\` (MAJA, THEIA STAC catalogue, cache
  \`\<cache_dir\>\_theia\`) or \`"sen2cor"\` (CDSE then Planetary
  Computer, without the MUSCATE fallback). This method is calibrated on
  Sen2Cor: \`"theia"\` warns (class \`nemeton_s2_source_non_calee\`) and
  records \`calee_sur\` and \`mention_source\`. THEIA unavailable
  switches the WHOLE series to Sen2Cor (class
  \`nemeton_s2_repli_sen2cor\`); a 401/403 or missing keys is an error.
  The effective source is written in the outputs as \`source_s2\` only
  when this argument is given. FORDEAD results of a THEIA run go to
  \`\<mask_cache_dir\>\_theia\`. When the option
  \`nemeton.dossiers_par_source\` is on (\[s2_dossiers_par_source()\]),
  caches and results go to \`\_sen2cor\` / \`\_theia\` folders
  (\[s2_dossier_source()\]) and \`source_s2\` must be given in every
  call. See \[s2_source_resoudre()\].

## Value

A list with the following fields:

- status:

  \`"success"\`, \`"cancelled"\`, or \`"error"\`. A run whose
  post-processing or alert insertion failed is \`"error"\` (with a
  \`message\`), while keeping the rasters it did persist.

- message:

  Optional human-readable message.

- phase:

  Present only on a \`"cancelled"\` result — the phase (\`"ingest"\`,
  \`"fit"\`, \`"predict"\`) after which the run stopped.

- output_dir:

  Path where FORDEAD wrote its rasters.

- zone_id:

  The zone id that was processed.

- n_scenes:

  Number of scenes considered.

- rasters:

  Named list of GeoTIFF paths (\`state\`, \`first_dieback_date\`,
  \`stress_index\`, \`dieback_mask\`, \`model_dir\`). \`dieback_mask\`
  is the persisted categorical 0-4 raster under \`mask_cache_dir\` (or
  \`NA_character\_\` when the mask could not be written). \`model_dir\`
  is the diagnostic bundle directory \`model\_\<run_id\>/\` (spec 008
  §14.3), or \`NA_character\_\` when the bundle could not be written.

- alerts_sf:

  An sf POINT layer of FORDEAD cluster centroids (in EPSG:2154), or
  \`NULL\` when no anomaly was detected.

- n_alerts_inserted:

  Integer.

- duration_sec:

  Wall-clock duration in seconds.

- python_env:

  The virtualenv that was used.

- fordead_version:

  The Python \`fordead\` package version.

## Details

1.  \*\*ingest\*\* (\`ingest_s2_raw_bands_to_cache()\`) — partial-
    coverage-aware download of missing raw bands into \`cache_dir\`.
    Re-uses bands already cached by \[ingest_sentinel2_timeseries()\]
    (FAST pipeline) so a zone with FAST already run skips the three
    shared bands (B04, B12) and only fetches the four FORDEAD- specific
    ones (B02, B05, B8A, B11). Propagates \`s2:\*\` events verbatim to
    the user's \`progress_callback\`.

2.  \*\*STAC assembly\*\* (\[.build_stac_collection_for_aoi()\]) — walk
    \`cache_dir\`, build a \`pystac.Item\` per scene with band assets
    pointing at local COGs. Hrefs are local paths, so PC SAS expiry
    during long runs is a non-issue.

3.  \*\*fit\*\* — \`FordeadProcess.fit()\` trains the per-pixel harmonic
    model on the training window.

4.  \*\*predict\*\* — \`FordeadProcess.predict()\` produces
    \`ANOMALY_CONFIRMED\` / \`ANOMALY_INDEX\` /
    \`CONSECUTIVE_DETECTIONS\` /\`STOP_CONFIRMED\` rasters under
    \`\<output_dir\>/\<LAYER\>/\`.

5.  \*\*postprocess\*\* (\[.postprocess_fordead_rasters()\] reused) —
    derive a 0-4 confidence-class raster from the 2.x layers, run
    \`terra::patches()\` 8-neighbour, build cluster centroids with
    \`confidence_class\`, \`stress_index\`, \`trigger_date\`,
    \`n_pixels\`.

6.  \*\*persist\*\* — write the categorical 0-4 dieback mask and the
    diagnostic bundle (\`model\_\<run_id\>/\`: harmonic coefficients,
    masked CRSWIR stack, first-anomaly date, \`run_meta.json\` — spec
    008 §14.3) to the project cache, then insert the cluster centroids
    as pixel/zone alert entities via \[.insert_fordead_alerts()\] —
    idempotent when \`replace = TRUE\` (the zone's prior
    \`fordead_dieback\` alerts are replaced).

Calibration is frozen on the ONF/DSF reference values (Bernard &
Doridant 2024) and not exposed to the end user — see ADR-013 for the
rationale. The fordead 2.x defaults match these values out of the box
(cf. spec 008 §12.6).

## Breaking changes since v0.23.0

The signature is now \`(con, zone_id, cache_dir, ...)\`. Arguments
\`aoi\`, \`scenes_df\` and \`forest_mask\` were removed (see spec 008
§13.2). Migrate callers by switching from supplying an explicit AOI +
scenes_df to passing the \`DBIConnection\` + zone id that the pipeline
uses to derive both internally.

## Lifecycle

Experimental: may change in any release, without deprecation (spec 057).

## Examples

``` r
if (FALSE) { # \dontrun{
res <- run_fordead_dieback(
  con              = con,
  zone_id          = 1L,
  cache_dir        = file.path(project_dir, "cache/layers/sentinel2"),
  dates_training   = c("2018-01-01", "2020-12-31"),
  dates_monitoring = c(
    as.character(seq(Sys.Date(), by = "-18 months", length.out = 2)[2]),
    as.character(Sys.Date())
  )
)
res$status
res$rasters
} # }
```
