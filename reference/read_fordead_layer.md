# Read an auxiliary FORDEAD diagnostic raster (model bundle)

Loads one of the map-relevant single-band rasters written to the per-run
model bundle (\`zone\_\<id\>/model\_\<run_id\>/\`) by the persist phase
of \[run_fordead_dieback()\], and applies the UGF zone mask the same way
\[read_fordead_dieback_mask()\] does.

## Usage

``` r
read_fordead_layer(
  con,
  zone_id,
  layer,
  run_id = NULL,
  cache_dir = NULL,
  apply_zone_mask = TRUE,
  mask_polygon = NULL,
  source_s2 = NULL
)
```

## Arguments

- con:

  A \`DBIConnection\` or \`NULL\`. Used only to resolve the UGF AOI for
  the zone mask (skipped when \`NULL\`).

- zone_id:

  Integer. \`monitoring_zone.id\`.

- layer:

  Character. One of \`"first_anomaly"\`, \`"anomaly_index"\`,
  \`"modelled_pixels"\`.

- run_id:

  Character or \`NULL\`. Run timestamp; \`NULL\` picks the most recent
  bundle.

- cache_dir:

  Character. Project FORDEAD cache root
  (\`\<project\>/cache/layers/fordead\`), same as
  \[read_fordead_dieback_mask()\].

- apply_zone_mask:

  Logical. Restrict to the UGF perimeter (default \`TRUE\`).

- mask_polygon:

  Optional \`sf\`/\`sfc\` overriding the DB-resolved AOI.

- source_s2:

  Used only when the option \`nemeton.dossiers_par_source\` is on
  (\[s2_dossiers_par_source()\]); ignored otherwise. \`NULL\` (default):
  the folder of the FORDEAD default source (\`\<cache_dir\>\_sen2cor\`)
  when it exists, else \`cache_dir\` as given; \`"theia"\` /
  \`"sen2cor"\`: that source folder, else \`cache_dir\` without suffix
  (the layout before the migration). With the option on, pass the source
  of the run. In a project in the per-source layout (option on and
  [`s2_disposition_projet()`](https://pobsteta.github.io/nemeton/reference/s2_disposition_projet.md)
  is `"par_source"`), the declared source (`source_s2`, else the suffix
  of `cache_dir`, else the method default) is read first, then the OTHER
  source, then the unsuffixed folder (legacy location, read before as
  well); the result then carries the attributes `source_s2` (source
  actually read, `NA` for the legacy location) and `source_s2_repli`
  (`TRUE` when the other source was served). Mission 124.

## Value

A \`terra::SpatRaster\` (single band) or \`NULL\`.

## Details

Recognised layers:

- \`"first_anomaly"\`:

  First confirmed-anomaly date per pixel (days since 1970-01-01) — feeds
  the "date de première détection" display layer.

- \`"anomaly_index"\`:

  Latest continuous anomaly index — feeds the "indice d'anomalie /
  sévérité continue" display layer.

- \`"modelled_pixels"\`:

  Binary mask of pixels the harmonic model could be fitted on — feeds
  the "confiance / zone modélisée" display layer.

Returns \`NULL\` (never errors) when the cache, the zone, the bundle or
the layer file is missing — older runs predating a layer simply yield
\`NULL\`, so the caller degrades gracefully.

## Lifecycle

Experimental: may change in any release, without deprecation (spec 057).

## See also

\[read_fordead_dieback_mask()\] for the categorical 0-4 mask,
\[read_fordead_pixel_series()\] for the per-pixel CRSWIR diagnostic.
