# Read the RECONFORT CRswir/CRre pixel diagnostic series

For a clicked pixel of a monitoring zone, returns the observed CRswir
and CRre time series persisted by \[run_reconfort_dieback()\] (L5).
Unlike the FORDEAD diagnostic there is no harmonic model to reconstruct,
so no Python / reticulate is involved.

## Usage

``` r
read_reconfort_pixel_series(
  con,
  zone_id,
  xy,
  crs = 4326,
  run_id = NULL,
  cache_dir,
  source_s2 = NULL
)
```

## Arguments

- con:

  A \`DBI\` connection or \`NULL\`. Reserved (see below).

- zone_id:

  Integer. \`monitoring_zone.id\`.

- xy:

  Numeric(2). Coordinates of the clicked pixel, in \`crs\`.

- crs:

  EPSG code of \`xy\`. Default \`4326\` (leaflet convention).

- run_id:

  Optional character/integer. When supplied, the bundle
  \`run\_\<run_id\>/\` is read directly; when \`NULL\` (default) the
  most recent bundle of the zone is used.

- cache_dir:

  Character(1). Root of the RECONFORT cache, typically
  \`\<project\>/cache/layers/reconfort\`. Required.

- source_s2:

  Used only when the option \`nemeton.dossiers_par_source\` is on
  (\[s2_dossiers_par_source()\]). \`NULL\` (default): the RECONFORT
  default source folder, the legacy layout, then the other source
  folder; \`"theia"\` / \`"sen2cor"\`: that source folder, then the
  legacy layout. In a project in the per-source layout (option on and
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

A \`data.frame\` ordered by \`obs_date\`, with columns \`obs_date\`
(Date), \`crswir_obs\` (numeric, NA on a masked date) and \`crre_obs\`
(numeric). Attributes: \`species\`, \`v_model\`, \`n_classes\`,
\`date_from\`, \`date_to\`, \`dans_zone_validite\` (advisory G3 via
\[check_reconfort_validity()\]).

Returns \`NULL\` (without error) when no bundle is found or the pixel is
outside the extent.

## \`con\` parameter

Reserved for a future \`reconfort_run\` tracking table — **not**
consulted in this release (discovery is filesystem-based). \`NULL\` is
accepted.

## Lifecycle

Experimental: may change in any release, without deprecation (spec 057).

## See also

\[run_reconfort_dieback()\], \[read_fordead_pixel_series()\].
