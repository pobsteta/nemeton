# Discover the persisted RECONFORT display layers from the cache (L6)

Cache-side counterpart of
[`reconfort_layer_manifest`](https://pobsteta.github.io/nemeton/reference/reconfort_layer_manifest.md):
rebuilds the layer manifest of a RECONFORT run from the rasters
persisted under the project cache, **without** the in-memory `result`.
This lets a viewer redraw the RECONFORT rasters after a project reload
(parity with
[`read_fordead_layer`](https://pobsteta.github.io/nemeton/reference/read_fordead_layer.md)
/
[`read_fordead_dieback_mask`](https://pobsteta.github.io/nemeton/reference/read_fordead_dieback_mask.md),
which read their layers from the cache).

Primary source is the IOTA² `final/` output dir
(`output_zone_<id>/results/iota2_results_classif_labels-z<id>-S2_*/final/`),
where the display rasters persist across reloads:
`Final_continuous_score_masked*.tif` (score),
`Final_Classif_masked_*.tif` (classification, fallback
`Classif_Seed_0.tif`) and `Final_Proba_map_masked*.tif` (probability,
fallback `ProbabilityMap_seed_0.tif`). When that dir is absent (workdir
cleaned) or an older run is requested, it falls back to the run-scoped
copies under `zone_<id>/` (`reconfort_mask_<run_id>.tif` /
`reconfort_score_<run_id>.tif` / `reconfort_proba_<run_id>.tif`). The
CRswir / CRre multi-band stacks (a time series consumed by
[`read_reconfort_pixel_series`](https://pobsteta.github.io/nemeton/reference/read_reconfort_pixel_series.md))
are **not** display layers and are excluded.

The output is byte-for-byte interchangeable with
[`reconfort_layer_manifest`](https://pobsteta.github.io/nemeton/reference/reconfort_layer_manifest.md)
(same columns, types and rendering hints), so the caller reuses the same
machinery
([`read_reconfort_layer`](https://pobsteta.github.io/nemeton/reference/read_reconfort_layer.md),
raster cache, toggles, opacity). Alerts are not included (they are read
from the `alert` table independently).

## Usage

``` r
reconfort_cache_manifest(
  cache_dir,
  zone_id,
  run_id = NULL,
  include_range = FALSE,
  source_s2 = NULL
)
```

## Arguments

- cache_dir:

  Project RECONFORT cache directory. The zone layers are resolved at
  `reconfort_<source>/zone_<zone_id>/` when the option
  `nemeton.dossiers_par_source` is on
  ([`s2_dossiers_par_source()`](https://pobsteta.github.io/nemeton/reference/s2_dossiers_par_source.md)),
  or, as a fallback (and always when it is off), at
  `<cache_dir>/zone_<zone_id>/` then
  `<cache_dir>/reconfort/zone_<zone_id>/`.

- zone_id:

  Scalar monitoring-zone id.

- run_id:

  Run timestamp, or `NULL` (default) to pick the most recent run in the
  zone cache.

- include_range:

  If `TRUE`, fill `vmin`/`vmax` of the continuous rasters with the
  actual min/max of their displayed band
  (`terra::minmax(compute = TRUE)`), see
  [`reconfort_layer_manifest()`](https://pobsteta.github.io/nemeton/reference/reconfort_layer_manifest.md).
  Default `FALSE`.

- source_s2:

  Only used when the option `nemeton.dossiers_par_source` is on
  ([`s2_dossiers_par_source()`](https://pobsteta.github.io/nemeton/reference/s2_dossiers_par_source.md));
  ignored otherwise. `NULL` (default): the folder of the RECONFORT
  default source (THEIA), then the legacy layout, then the other source
  folder; `attr(, "source_s2")` of the result tells which source the
  retained run belongs to. `"theia"` / `"sen2cor"`: that source folder
  first, then the legacy layout. A `final/` folder whose `run_meta.json`
  records another source is ignored. With `run_id`, every candidate
  folder is searched for that run. In a project in the per-source layout
  (option on and
  [`s2_disposition_projet()`](https://pobsteta.github.io/nemeton/reference/s2_disposition_projet.md)
  is `"par_source"`), the declared source (`source_s2`, else the suffix
  of `cache_dir`, else the method default) is read first, then the OTHER
  source, then the unsuffixed folder (legacy location, read before as
  well); the result then carries the attributes `source_s2` (source
  actually read; at the legacy location, the source recorded in the
  run's `run_meta.json` or `reconfort_run_<id>.json` witness, else `NA`)
  and `source_s2_repli` (`TRUE` when the other source was served).
  Mission 124.

## Value

A `data.frame` with the same columns as
[`reconfort_layer_manifest`](https://pobsteta.github.io/nemeton/reference/reconfort_layer_manifest.md)
(one row per available display raster). Best-effort: a missing cache /
zone / run yields a zero-row frame.

## Lifecycle

Experimental: may change in any release, without deprecation (spec 057).

## See also

[`reconfort_layer_manifest`](https://pobsteta.github.io/nemeton/reference/reconfort_layer_manifest.md),
[`read_reconfort_layer`](https://pobsteta.github.io/nemeton/reference/read_reconfort_layer.md),
[`run_reconfort_dieback`](https://pobsteta.github.io/nemeton/reference/run_reconfort_dieback.md)
