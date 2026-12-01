# Ingest a Sentinel-2 time series for the plots of a monitoring zone

Searches Sentinel-2 L2A scenes (CDSE then PC fallback) and downloads the
COG bands required for the requested indices (B04 / B08 for NDVI, B08 /
B12 for NBR) into the on-disk band cache. Since spec 017 the FAST
diagnostic is computed per-pixel straight from this COG cache by
\[read_fast_alert_raster()\], so this pipeline no longer derives any
per-plot observation nor writes to the database — the \`obs_pixel\`
table was dropped in v0.58.0. It is purely a cache-priming step,
independent of the validation sampling plan (placettes).

## Usage

``` r
ingest_sentinel2_timeseries(
  con,
  zone_id,
  start,
  end,
  bands = c("NDVI", "NBR"),
  max_cloud = 20,
  skip_cached = TRUE,
  cache_dir = NULL,
  progress_callback = NULL,
  cancel_path = NULL,
  prewarm_alerts = FALSE,
  prewarm_mask_cache_dir = NULL,
  source_s2 = NULL
)
```

## Arguments

- con:

  A \`DBIConnection\`.

- zone_id:

  Integer. Existing zone in \`monitoring_zone\`.

- start, end:

  Date or character \`"YYYY-MM-DD"\`.

- bands:

  Character vector. Subset of \`c("NDVI", "NBR", "NDMI", "NDRE")\`
  naming the indices the caller explicitly wants (their required bands
  are always fetched). On top of those, the bands of the other FAST
  indices are cached \*\*best-effort on every ingest\*\* so that all
  four FAST indices are renderable on future scenes without
  re-ingesting: B11 for NDMI (spec 019 D3) and B05 + B8A for NDRE (spec
  022 red-edge, spec 023). B05 / B8A / B11 are standard 20 m S2 L2A
  assets present on every scene, so this systematically primes NDMI and
  NDRE — including the FAST \`trend\` maps — at the cost of three extra
  cropped band COGs per scene.

- max_cloud:

  Numeric. Maximum scene cloud cover (percent). Default 20.

- skip_cached:

  Logical. When \`TRUE\` (default), skip every scene whose required band
  COGs are all already present under \`cache_dir\`, so re-runs avoid
  redundant HTTP traffic. Has no effect when \`cache_dir\` is \`NULL\`
  (there is no on-disk cache to consult). With \`FALSE\` no scene is
  skipped up front, but each band is still read from the cache first: a
  band already cached with an extent covering the zone is reused without
  any network access, and only absent or too-small cached bands are
  downloaded. \`skip_cached\` therefore never forces a re-download; to
  force one, delete the cached files under \`cache_dir\`.

- cache_dir:

  Optional path to a directory under which cropped band rasters are
  persisted as tiled GeoTIFF (COG-compatible layout) at
  \`\<cache_dir\>/\<scene_id\>/\<band\>.tif\`. On a cache hit the band
  is read locally (no HTTP); on a miss it is fetched via VSI, cropped,
  and written to the cache atomically. Cache write failures only warn —
  the pipeline continues with the in-memory raster. Cache reuse is
  \*extent-aware\*: a cached file whose bounding box no longer covers
  the requested plots is silently overwritten. Default \`NULL\` (no
  on-disk cache, v0.21.3 behaviour). With \`skip_cached = FALSE\`,
  scenes whose bands are all cached are still walked band by band, but
  each band is served from its cached COG (extent permitting) without
  touching the network.

  Recommended layout for callers (e.g. \`nemetonshiny\`):
  \`\<project\>/cache/layers/sentinel2/\`, matching the
  \`\<project\>/cache/layers/\<layer\>\` convention (with \`\<layer\>\`
  one of \`lidar_mnh\`, \`lidar_mnt\`, \`lidar_nuage\`, etc.) already
  used by \`detect_ndp_from_cache()\`. The \`cache/\` subtree is for
  derived, regeneratable artefacts and should be in \`.gitignore\`; do
  not use \`\<project\>/data/\` which is reserved for user-owned project
  data.

  **Priming the cache.** Since v0.58.0 the COG band cache is the single
  cache layer: \`skip_cached\` and \`cache_dir\` act on the same on-disk
  store. A scene is skipped when all its required band COGs already
  exist under \`cache_dir\`; \`skip_cached = FALSE\` only disables that
  whole-scene shortcut. It does not force a re-fetch: every band is
  still read from the cache first, and downloaded only when absent or
  when its cached extent no longer covers the zone. To repair a
  truncated download, delete the cached file(s) under \`cache_dir\`.

- progress_callback:

  Optional function called at each step of the ingestion to allow
  callers (e.g. \`nemetonshiny\`) to report download progress to the
  user. Receives a single named list argument with at least \`current\`
  (a short phase key, see below) and, when meaningful, \`completed\` and
  \`total\` (numeric units). Phases emitted, in order:

  \`s2:search\`

  :   Before the STAC query — payload includes \`start\`, \`end\`,
      \`n_plots\`, \`bands\`.

  \`s2:search_done\`

  :   After STAC — payload includes \`total\` (number of scenes found)
      and \`bands\`.

  \`s2:cache_lookup\`

  :   After the COG cache scan (only when \`skip_cached = TRUE\`) —
      payload includes \`n_cached\` (scenes whose required band COGs are
      already on disk and will be skipped) and \`n_to_process\` (scenes
      that will hit the network).

  \`s2:scene_cached\`

  :   For each scene skipped thanks to the cache — payload includes
      \`completed = i - 1L\`, \`total\`, \`scene_id\`, \`obs_date\`,
      \`cloud_pct\`, \`source\`.

  \`s2:scene\`

  :   Before processing each non-cached scene — payload includes
      \`completed = i - 1L\`, \`total\`, plus \`scene_id\`,
      \`obs_date\`, \`cloud_pct\`, \`source\`.

  \`s2:scene_skipped\`

  :   When a scene fails extraction — payload adds \`error_message\` to
      the \`s2:scene\` shape.

  \`s2:band_cached\`

  :   Per-band hit on the local COG cache (only when \`cache_dir\` is
      set) — payload: \`scene_id\`, \`band\`, \`path\`.

  \`s2:band_fetched\`

  :   Per-band miss → VSI fetch + write to the cache (only when
      \`cache_dir\` is set) — payload: \`scene_id\`, \`band\`, \`path\`.

  \`s2:pc_token_refreshed\`

  :   The Planetary Computer SAS token expired between STAC search and
      band read; the band open was retried with a fresh token — payload:
      \`scene_id\`, \`band\`, \`collection\`.

  \`s2:band_fetch_retry\`

  :   Transient network error (DNS, timeout, connection refused, 5xx) on
      a band fetch; sleeping and retrying — payload: \`scene_id\`,
      \`band\`, \`attempt\`, \`max_tries\`, \`retry_in_sec\`,
      \`error_message\`. Override the max-attempts budget with the
      \`NEMETON_S2_MAX_TRIES\` env var (default 3).

  \`s2:band_fetch_failed\`

  :   \`terra::rast(href)\` raised an unrecoverable error (after the PC
      token refresh path and transient-network retries if applicable) —
      payload: \`scene_id\`, \`band\`, \`href\`, \`error_message\`. The
      scene is then skipped at scene level (\`s2:scene_skipped\`).

  \`s2:cancelled\`

  :   Cooperative cancellation was requested (see \`cancel_path\`) —
      payload includes \`tile_index\` (the 1-based index of the scene
      that would have been processed next) and \`n_total\`. Emitted just
      before the loop breaks.

  \`s2:complete\`

  :   After the loop — payload includes \`completed = total\`,
      \`total\`, \`n_scenes_cached\`.

  \`fast_prewarm:\<index\>\_\<mode\>\`

  :   (spec 018, only when \`prewarm_alerts = TRUE\`) emitted at the
      start / end of each of the eight pre-computed FAST maps: NDVI, NBR
      and NDMI in \`count\` and \`rolling\` modes (spec 019) plus NDMI
      and NDRE in \`trend\` mode (spec 023). The bare key signals
      "started", a \`\_done\` suffix "map ready", a \`\_failed\` suffix
      "skipped" (with \`error_message\`). Every event carries \`index\`
      and \`mode\` so the caller can localise the toast (e.g.
      \`fast_prewarm:NDMI_trend_done\`,
      \`fast_prewarm:NDRE_trend_failed\`).

  The callback is invoked synchronously inside the calling thread.
  Default \`NULL\` (silent — no callback emitted).

- cancel_path:

  Optional character path to a cooperative cancellation flag file. When
  \`NULL\` (default) no polling happens and behaviour is identical to
  before. When a path is given, the worker checks
  \`file.exists(cancel_path)\` between tiles; if the file appears
  mid-run the loop exits cleanly after the current tile, leaving every
  already-inserted tile committed (each tile owns its own transaction),
  and the returned summary carries \`status = "cancelled"\`. A flag
  already present at entry is ignored as a stale leftover — the caller
  must delete it before each call.

- prewarm_alerts:

  Logical (spec 018). When \`TRUE\`, after a successful ingestion the
  worker chains on eight \[read_fast_alert_raster()\] calls so the usual
  FAST alert maps land in the D6 result cache and the app's FAST tab is
  instant on first visit:

  - \`NDVI\`/\`NBR\`/\`NDMI\` × \`count\`/\`rolling\` (spec 019),
    default threshold (0.40 NDVI / 0.30 NBR / 0.30 NDMI) and
    \`window_days = 30\`;

  - \`NDMI\`/\`NDRE\` × \`trend\` (spec 023) — chronic broadleaf
    decline, warmed with the core trend defaults \`months = 6:9\`,
    \`min_obs_per_year = 2\`, \`min_years = 4\`, \`alpha = 0.05\`
    (\`threshold\`/\`window_days\` are not used in trend mode).

  Each combination is independent: a failure on one (e.g. no B12 scene
  for \`NBR\`, no B11 for \`NDMI\`, no B05/B8A red-edge for \`NDRE\`
  trend) warns and is skipped, never aborting the others. The pre-warm
  polls \`cancel_path\` between combinations. Default \`FALSE\` (no
  extra work, identical to the historical behaviour). A cancelled
  ingestion never starts the pre-warm.

- prewarm_mask_cache_dir:

  Character path, \*\*required when \`prewarm_alerts = TRUE\`\*\*. Root
  of the FAST alert result (D6) cache, forwarded to
  \[read_fast_alert_raster()\] as \`result_cache_dir\`; COGs land under
  \`\<dir\>/zone\_\<id\>/fast\_\<INDEX\>\_\<MODE\>\_thr\<threshold\>\_
  \<from\>\_\<to\>\_w\<window\>\_\<hash8\>.tif\`. Point it at
  \`\<project\>/cache/layers/fast_alert\`. When \`source_s2\` is given
  and the per-source layout is on (\[s2_dossiers_par_source()\]), the
  folder is resolved on the effective source like \`cache_dir\` (e.g.
  \`fast_alert_sen2cor\` after a THEIA fallback); the old layout and a
  \`NULL\` \`source_s2\` leave it unchanged. Ignored when
  \`prewarm_alerts = FALSE\`.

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
  when this argument is given. When the option
  \`nemeton.dossiers_par_source\` is on (\[s2_dossiers_par_source()\]),
  caches and results go to \`\_sen2cor\` / \`\_theia\` folders
  (\[s2_dossier_source()\]) and \`source_s2\` must be given in every
  call. See \[s2_source_resoudre()\].

## Value

A one-row \`data.frame\` summarising the ingestion: number of scenes
considered (\`n_scenes\`), scenes skipped thanks to the COG cache
(\`n_scenes_cached\`), plots used for the zone AOI fallback
(\`n_plots\`), bands (\`bands\`), and \`status\` (\`"success"\` or
\`"cancelled"\`).

## Lifecycle

Stable: covered by the 1.0 API contract (spec 057).

## Examples

``` r
if (FALSE) { # \dontrun{
# Typical wiring from nemetonshiny's monitoring worker.
cache <- file.path(project_path, "cache", "layers", "sentinel2")

# First run to prime the COG cache (no DB write since v0.58.0).
ingest_sentinel2_timeseries(
  con, zone_id, "2020-01-01", "2025-12-31",
  bands       = c("NDVI", "NBR"),
  skip_cached = FALSE,                 # no whole-scene skip; cached bands still reused
  cache_dir   = cache
)

# Subsequent runs: skip_cached (default TRUE) skips every scene whose
# band COGs are already under cache_dir; only new scenes are fetched.
ingest_sentinel2_timeseries(
  con, zone_id, "2026-01-01", "2026-06-30",
  bands     = c("NDVI", "NBR"),
  cache_dir = cache                    # skip_cached defaults to TRUE
)
} # }
```
