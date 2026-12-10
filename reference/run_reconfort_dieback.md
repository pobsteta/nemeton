# Run the RECONFORT broadleaf-dieback map production end-to-end

Orchestrates a full RECONFORT run for one monitoring zone: fetch the
Random-Forest model (\`ensure_reconfort_model()\`) and the broadleaf
mask (\`ensure_reconfort_oso_mask()\`), resolve the AOI to Sentinel-2
MGRS tile(s) (\`reconfort_aoi_tiles()\`), ingest the Sentinel-2 scenes
(\`reconfort_ingest_s2()\`), then produce the map (classification + OSO
masking + continuous score) with the engine chosen by \`moteur\`: the
native R/Rust chain (default, no conda, no IOTA2) or, with \`moteur =
"iota2"\`, the vendored IOTA2 map-production (which first validates the
conda/IOTA2 environment). Produces the classification, probability and
continuous-score rasters (EPSG:2154) plus a \`run_meta.json\`.

## Usage

``` r
run_reconfort_dieback(
  con,
  zone_id,
  cache_dir,
  s2_year = as.integer(format(Sys.Date(), "%Y")),
  date_from = NULL,
  date_to = NULL,
  v_model = "v3",
  binary_mask = NULL,
  aoi_crop = TRUE,
  oso_national = NULL,
  number_of_chunks = 200L,
  scheduler_type = "localCluster",
  nb_parallel_tasks = 1L,
  output_dir = NULL,
  geodes_config = NULL,
  model_cache_dir = NULL,
  mask_cache_dir = NULL,
  tiles = NULL,
  skip_ingest = FALSE,
  keep_workdir = TRUE,
  quiet = FALSE,
  progress_callback = NULL,
  cancel_path = NULL,
  acquisition = c("fenetre", "archive", "sen2cor"),
  correction_sen2cor = c("aucune", "biais"),
  s2_cache_dir = NULL,
  source_s2 = NULL,
  moteur = c("natif", "iota2")
)
```

## Arguments

- con:

  A \`DBIConnection\` to the monitoring database.

- zone_id:

  Scalar monitoring-zone id (see \[\`.get_zone_aoi\`\]\[nemeton\]
  resolution via \`monitoring_zone\`). Must be a strictly positive
  integer.

- cache_dir:

  Project cache root. The per-run working directory is created under
  \`\<cache_dir\>/reconfort/\` (same caller-supplied convention as
  FORDEAD's \`cache_dir\`). When the option
  \`nemeton.dossiers_par_source\` is on (\[s2_dossiers_par_source()\])
  and \`source_s2\` is given (mission 108), the run lives in the source
  folder \`reconfort_sen2cor\` or \`reconfort_theia\` (the sibling of
  \`cache_dir\` when it is itself named \`reconfort\`, else
  \`\<cache_dir\>/reconfort\_\<source\>\`; see \[s2_dossier_source()\]):
  working directory \`\<folder\>/reconfort/run_z\<id\>\_S2\<year\>\`,
  results \`\<folder\>/zone\_\<id\>/\`, the latter in the folder of the
  EFFECTIVE source. Otherwise nothing changes.

- s2_year:

  Integer, the \*\*last\*\* year of the two-year Sentinel-2 series — the
  single temporal control of a run (the app exposes only this, as a year
  picker). Default the current year. The download window, the analysis
  window and the output names all derive from it; see \*Temporal
  window\* below. A future year is refused; a year whose model analysis
  window has not yet elapsed (see \[reconfort_latest_complete_year()\])
  runs with a warning (truncated last season). The alert trigger date
  never lies after the day of the run.

- date_from, date_to:

  Sentinel-2 \*\*download\*\* window (\`"YYYY-MM-DD"\`). \`NULL\`
  (default) derives a two-calendar-year window from \`s2_year\`:
  \`date_from = (s2_year-1)-01-01\`, \`date_to = s2_year-12-31\`. This
  only bounds what is fetched from Theia; the engine (native or IOTA2)
  then re-clips to the model's seasonal \*analysis\* window
  (\`S2_start\`/\`S2_end\`), so a custom download window cannot widen
  the analysis beyond what the pre-trained model expects. See \*Temporal
  window\*.

- v_model:

  RF model version (see \`RECONFORT_MODELS\`). Default \`"v3"\` (oak,
  2-year series).

- binary_mask:

  Broadleaf mask control. \`NULL\` (default) fetches and uses the OSO
  2021 deciduous mask; a path uses a custom mask; \`FALSE\` disables
  masking (continuous score from the raw probability map only). When
  \`aoi_crop = TRUE\` and \`binary_mask = NULL\`, the mask is cut from
  the national OSO (\`oso_national\`) for the AOI instead.

- aoi_crop:

  Logical. When \`TRUE\` (default) the Sentinel-2 scenes are streamed
  and clipped + reprojected to the zone AOI (+ buffer) in the output
  projection during ingestion (spec 021) — each archive is downloaded,
  extracted, cropped and deleted in turn. This turns a multi-hour
  full-tile run into minutes, fixes IOTA2's reference-grid handling,
  makes the broadleaf mask + ground truth AOI-local, and caps peak disk
  near a single archive. All operations are per-pixel, so clipping does
  not change the result for the kept pixels.

- oso_national:

  Character or \`NULL\`. National OSO land-cover raster used to cut the
  AOI broadleaf mask (default \`\<global cache\>/oso/oso.tif\`,
  overridable via \`options(nemeton.reconfort_oso_national)\`).

- number_of_chunks:

  IOTA2 RAM-saving chunk count. Default \`200\`; when \`aoi_crop =
  TRUE\` it is derived from the cropped raster height (~240 rows per
  chunk, so 4 chunks for a 930x952 AOI). This is what caps peak memory:
  a single chunk materialises the whole multi-date feature stack at once
  and goes past 20 GB even on a small AOI (the R session was killed by
  systemd-oomd on 2026-07-13; 13.4 GB once chunked). Chunking requires
  an iota2 patched for defect \#11 (\`repair_iota2_env.sh\`) — without
  it, chunk 0 keeps an uncut region mask and OTB aborts; the run then
  falls back to a single chunk with a warning, with or without
  \`aoi_crop\`. An explicit value is respected (a warning announces the
  expected chunk-0 abort).

- scheduler_type:

  IOTA2 scheduler. Default \`"localCluster"\`. IOTA2's \`Iota2.py\` only
  accepts \`debug\`, \`cluster\`, \`PBS\`, \`Slurm\`, \`localCluster\`
  (note the lower-case \`l\`) — \`"LocalCluster"\` 400s. When \`aoi_crop
  = TRUE\` the default is overridden to \`"debug"\`. Note this does NOT
  make the run sequential: IOTA2 spawns Dask \`distributed.worker\`s
  regardless (observed in the OTB classification logs on 2026-07-13,
  with the cfg reading \`debug\`). Memory is capped by
  \`number_of_chunks\`, not by this. An explicit non-default value is
  respected. PENDING : à revoir après alignement de la version d'iota2.

- nb_parallel_tasks:

  IOTA2 parallel-task count. Default \`1\`.

- output_dir:

  Explicit per-run working directory. Default
  \`\<cache_dir\>/reconfort/run_z\<zone_id\>\_S2\<s2_year\>\` (under the
  \`reconfort\_\<source\>\` folder when \`source_s2\` is given). The
  directory is locked (\`.lock\`, holding the PID) for the duration of
  the run; a second run on a directory held by a live process aborts. A
  pre-existing \`output_dir\` is never deleted, whatever
  \`keep_workdir\` says.

- geodes_config:

  Path to \`pygeodes-config.json\` (see \`reconfort_ingest_s2()\`).
  Default resolves the option / user dir.

- model_cache_dir, mask_cache_dir:

  Override caches for the model / mask fetches. Default per-user nemeton
  caches.

- tiles:

  Explicit MGRS tile code(s); resolved from the zone AOI when \`NULL\`.

- skip_ingest:

  Reuse an already-ingested S2 layout under the working dir instead of
  downloading. Default \`FALSE\`. Aborts before staging when a tile has
  no extracted scene, or when the latest run of the working dir
  (\`final/run_meta.json\`, greatest \`run_id\`) is of another year than
  \`s2_year\` (error class \`nemeton_reconfort_reprise_autre_annee\`,
  carried by the parent error: test it with \`rlang::cnd_inherits()\`).
  A working dir with no \`run_meta.json\` passes. Ignored on the Sen2Cor
  route. See \[reconfort_reprise_possible()\].

- keep_workdir:

  Keep the staged working directory after the run. Default \`TRUE\` (the
  rasters live there). With \`FALSE\`, only a directory created (or, for
  the default path, owned) by nemeton is removed, never \`cache_dir\` or
  one of its ancestors. The Sentinel-2 scenes clipped to the AOI are
  also kept in a durable cache outside the working directory,
  \`\<reconfort\_\<source\>
  root\>/reconfort/s2_scenes/\<tile\>/\<key\>/\<item\>/\` (\`\<key\>\` =
  fingerprint of the AOI geometry, window and CRS; whole tiles are never
  kept), so a later run on the same AOI reads them without downloading.
  A different AOI never reuses them; an entry that is partial or whose
  files do not match its manifest (size, md5) is rebuilt.

- quiet:

  Suppress progress + subprocess output. Default \`FALSE\`.

- progress_callback:

  Optional function called with a named list at each phase (\`current =
  "reconfort:phase"\` / \`"reconfort:..."\`), for wiring into an app
  progress bar.

- cancel_path:

  Optional character path to a cooperative cancellation flag file. When
  \`NULL\` (default) no polling happens and behaviour is identical to
  before. When a path is given, the worker checks
  \`file.exists(cancel_path)\` \*\*at phase boundaries only\*\*: IOTA2
  chunks inside the Python subprocess, so R never sees the
  classification loop and there is nothing finer to poll. The cancel
  therefore takes effect at the next phase change, not immediately — a
  \`mapprod\` phase running for tens of minutes runs to its end. The
  pipeline then returns \`status = "cancelled"\` with a \`phase\` field
  naming the last completed phase, and the working directory is \*\*kept
  whatever \`keep_workdir\` says\*\* so the scenes and rasters already
  produced stay usable (a resumed run reads them back with \`skip_ingest
  = TRUE\`). A flag already present at entry is ignored as a stale
  leftover — the caller must delete it before each call. A
  \`reconfort:cancelled\` progress event is emitted.

- acquisition:

  How the Sentinel-2 scenes are acquired. \`"sen2cor"\` (see the Sen2Cor
  section) needs neither conda nor THEIA nor GEODES. \`"fenetre"\`
  (default) reads only the AOI window of each band and mask from the
  THEIA STAC catalogue (needs \`TLD_ACCESS_KEY\` / \`TLD_SECRET_KEY\`;
  no GEODES download) and writes the same files as \`"archive"\`, which
  downloads each full ~2 GB archive from GEODES. When left unset and the
  THEIA keys are missing, the run falls back to \`"archive"\` with a
  warning; an explicit \`"fenetre"\` without keys aborts. Without an AOI
  (\`aoi_crop = FALSE\`) the archive route is used. When left unset and
  the THEIA STAC catalogue does not answer (timeout, connection error,
  HTTP 5xx), the run also falls back to \`"archive"\`, with a warning of
  class \`nemeton_reconfort_repli_archive\`; an explicit \`"fenetre"\`
  then aborts with class \`nemeton_reconfort_stac_indisponible\`, and an
  HTTP 401/403 from the catalogue aborts with
  \`nemeton_reconfort_stac_refuse\` (never a silent fallback). The route
  taken is recorded as \`acquisition\` in \`run_meta.json\`, with the
  \`causes_repli\` of each fallback. The choice of engine (\`moteur\`)
  is independent of the route: both engines read the same ingested
  scenes.

- correction_sen2cor:

  Only for the Sen2Cor route. \`"aucune"\` (default) uses the Sen2Cor
  reflectances as they are; \`"biais"\` subtracts the mean Sen2Cor -
  MAJA biases of CRswir and CRre measured on a single site (Couchey,
  study 092): not validated elsewhere.

- s2_cache_dir:

  Sentinel-2 band cache of the Sen2Cor route (the one of FAST / FORDEAD,
  \`\<project\>/cache/layers/sentinel2\`). Default:
  \`\<cache_dir\>/layers/sentinel2\` when \`cache_dir\` is the project
  \`cache\` folder or already holds that folder, otherwise
  \`\<cache_dir\>/s2_bands\` (a separate cache, not shared with
  FAST/FORDEAD). With the option \`nemeton.dossiers_par_source\` on and
  \`source_s2\` given, the default is the common \`sentinel2_sen2cor\`
  cache of the project (the sibling of \`cache_dir\` when it is named
  \`reconfort\`, else \`\<cache_dir\>/layers/sentinel2_sen2cor\`, else
  \`\<cache_dir\>/s2_bands_sen2cor\`) and an explicit \`s2_cache_dir\`
  takes the \`\_sen2cor\` suffix.

- source_s2:

  Sentinel-2 reflectance source (mission 096): \`NULL\` (default:
  nothing changes, \`acquisition\` decides), \`"theia"\` (MAJA: the
  \`"fenetre"\` / \`"archive"\` routes) or \`"sen2cor"\` (Planetary
  Computer, same as \`acquisition = "sen2cor"\`). Contradicting
  \`acquisition\` is an error of class
  \`nemeton_s2_source_incoherente\`. When given, \`source_s2 =
  "sen2cor"\` warns (class \`nemeton_s2_source_non_calee\`: RECONFORT is
  calibrated on MAJA) and \`run_meta.json\` records \`source_s2\`,
  \`source_s2_demandee\`, \`calee_sur\`, \`repli_sen2cor\` and
  \`mention_source\`. Without \`source_s2\` none of these keys is
  written. With the option \`nemeton.dossiers_par_source\` on
  (\[s2_dossiers_par_source()\], mission 108), a given \`source_s2\`
  also selects the source folder: \`reconfort_sen2cor\` or
  \`reconfort_theia\` (working directory and \`zone\_\<id\>/\` results,
  the latter in the folder of the effective source after a route
  fallback, see \`cache_dir\`), a run witness
  \`zone\_\<id\>/reconfort_run\_\<run_id\>.json\` is written and, after
  a route fallback, the \`final/\` folder is also copied to the
  effective source folder. With the option off, or without
  \`source_s2\`, the legacy \`\<cache_dir\>/reconfort\` and
  \`\<cache_dir\>/zone\_\<id\>\` layout is kept. With the option on,
  pass \`source_s2\` in every call. See \[s2_source_resoudre()\],
  \[s2_dossier_source()\].

- moteur:

  Classification engine (spec 074). \`"natif"\` (default since
  2026-12-04, decision of the maintainer after two tile-years: zone 76
  2026 99.94 \`specs/074-reconfort-moteur-natif/equivalence.md\`): the
  native chain, without conda, IOTA2 or OTB – per-date mask, bicubic
  resampling, linear gap-filling, the SharkRF model in R (Rust when
  compiled), all by row blocks (one date open at a time, memory set by
  the block, not by the tile). The ingestion (\`acquisition\`) is
  unchanged: the default window route (\`acquisition = "fenetre"\`)
  needs neither the conda environment nor GEODES credentials (only the
  THEIA keys); only \`acquisition = "archive"\` still needs the
  environment (\`pygeodes\`) and a GEODES account to download the
  archives. \`"iota2"\`: the IOTA2 chain, unchanged and still available
  (no deprecation warning). Outputs have the file names of the IOTA2
  route and \`run_meta.json\` records \`moteur = "natif"\` (the key is
  absent for \`"iota2"\`). Several MGRS tiles are computed each on their
  own grid and mosaicked as IOTA2 does (last tile wins where its value
  is not 0). With \`acquisition = "sen2cor"\` (chosen or by fallback)
  the indicative Sen2Cor route is used as before and \`moteur\` has no
  effect.

## Value

Invisibly, a list: \`status\` (\`"completed"\` or \`"cancelled"\`),
\`zone_id\`, \`tiles\`, \`s2_year\`, \`v_model\`, \`species\`,
\`workdir\`, \`rasters\` (the collected output paths), \`meta\` (path to
\`run_meta.json\`) and \`elapsed_sec\`. A \`"cancelled"\` result carries
an extra \`phase\` field (the last completed phase) and \`NA\` /
\`NULL\` in place of the outputs the cancelled phases would have
produced. A genuine failure still aborts rather than returning a status.

## Details

The downstream conversion of these rasters into \`alert\` rows (patch
centroids, \`confidence_class\`, \`stress_index\`) is lot L3 and is
\*\*not\*\* performed here.

\*\*Heavy and opt-in.\*\* A real run reads tens of GB of Sentinel-2 and
is never exercised in CI; unit tests mock every external step. With the
default native engine and the default window route (\`acquisition =
"fenetre"\`), neither the conda environment nor a GEODES account is
needed (only the THEIA keys). The \`nemeton-reconfort\` conda
environment (with \`pygeodes\`) and a GEODES account are needed only for
\`acquisition = "archive"\` (explicit, or reached by fallback when the
THEIA keys are missing or the STAC catalogue is unavailable), and for
\`moteur = "iota2"\`, which also needs an OTB/Shark batch execution.

## Sen2Cor route (indicative, not validated)

\`acquisition = "sen2cor"\` skips conda, IOTA2, THEIA and GEODES: the
Sentinel-2 L2A (Sen2Cor) scenes of Planetary Computer are read through
the FAST/FORDEAD band cache, a 134-feature stack (CRswir then CRre over
67 dates) is built and the v3 forest is applied in R
(\[reconfort_sharkrf_lire()\], \[reconfort_caracteristiques_v3()\]).
Outputs have the names and formats of the IOTA2 route; \`run_meta.json\`
carries \`source_reflectances = "sen2cor"\` and the indicative
\`mention\`, and the GeoTIFFs carry the tags \`SOURCE_REFLECTANCES\` and
\`MENTION\`. The model was trained on MAJA reflectances: with Sen2Cor
about 24 site (study 093), mostly towards class 3. The route is also the
last resort, with a warning of class
\`nemeton_reconfort_repli_sen2cor\`, when \`acquisition\` is left at its
default and the IOTA2 routes are unavailable or fail.

## Temporal window (\`s2_year\` -\> analysis dates)

RECONFORT does not diff two dates: it classifies a pixel's ~2-year index
trajectory with a pre-trained model. One run is driven entirely by
\`s2_year\` (the last year of the series). The dates flow as:

1.  **Download window** (this function): from \`s2_year\`, \`date_from =
    (s2_year-1)-01-01\` and \`date_to = s2_year-12-31\` unless
    overridden – two calendar years fetched from Theia.

2.  **Analysis window** (IOTA2 cfg, and the same dates for the native
    engine; derived from \`s2_year\` + \`v_model\`, *not* from
    \`date_from\`/\`date_to\`): \`S2_start = (s2_year-1)\<sdate\>\`,
    \`S2_end = s2_year\<edate\>\` with \`sdate\`/\`edate\` fixed by the
    model – `v3`/`v3_chestnut`/`v3_pine`: \`0101\` -\> \`1029\` (Jan of
    \`s2_year-1\` to 29 Oct of \`s2_year\`, ~22 months, the "2y_nov"
    calibration); `v3_early_may`: \`0101\` -\> \`0531\` (~1.5 year).

3.  **Features**: the engine (native or IOTA2) gap-fills the
    cloud-masked S2 acquisitions of the analysis window onto a regular
    date grid, then computes CRswir + CRre per date. The per-pixel
    feature vector is the full two-year trajectory of both indices.

4.  **Classification**: the SharkRF \`v_model\` labels each pixel
    classes 1 healthy, 2 declining, 3 severely declining (2 classes for
    pine) plus a continuous score.

Because the analysis window is model-bound, a custom
\`date_from\`/\`date_to\` only changes *what is downloaded*, never the
window the model sees. To cover several years, call once per \`s2_year\`
(each run = a 2-year window ending end-October of its \`s2_year\`); the
app stacks the resulting yearly maps.

## Lifecycle

Experimental: may change in any release, without deprecation (spec 057).
