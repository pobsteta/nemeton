# Read the RECONFORT broadleaf-classification raster for a zone

Returns the **categorical** class raster produced by
\[run_reconfort_dieback()\] for the given monitoring zone. Values: \`1 =
sain\`, \`2 = dépérissant\`, \`3 = très dépérissant\`, \`0\`/\`NA\`
outside the broadleaf mask. The RECONFORT mirror of
\[read_fordead_dieback_mask()\] — it feeds
\[create_validation_sampling_plan()\] (\`source = "RECONFORT"\`,
\`classes = c(2, 3)\`, \`control_classes = c(1)\`) so the broadleaf
validation plan reuses the same raster sampling machinery as FORDEAD.

## Usage

``` r
read_reconfort_alert_mask(
  con,
  zone_id,
  run_id = NULL,
  cache_dir = NULL,
  apply_zone_mask = TRUE,
  mask_polygon = NULL,
  source_s2 = NULL
)
```

## Arguments

- con:

  A \`DBI\` connection or \`NULL\`. Used (when not \`NULL\`) to re-mask
  the raster to the zone AOI, like \[read_fordead_dieback_mask()\].

- zone_id:

  Integer. \`monitoring_zone.id\`.

- run_id:

  Optional character/integer. Explicit run selector.

- cache_dir:

  Character(1). Root of the RECONFORT cache, typically
  \`\<project\>/cache/layers/reconfort\`. Required.

- apply_zone_mask:

  Logical. Re-mask to the UGF zone AOI. Default \`TRUE\`.

- mask_polygon:

  Optional \`sf\`/\`sfc\` polygon overriding the AOI.

- source_s2:

  Used only when the option \`nemeton.dossiers_par_source\` is on.
  \`NULL\`: the RECONFORT default source folder, the legacy layout, then
  the other source folder; \`"theia"\` / \`"sen2cor"\`: that source
  folder, then the legacy layout. In a project in the per-source layout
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

A single-band \`terra::SpatRaster\`, or \`NULL\` when no mask is
available.

## Details

Looks up
\`\<cache_dir\>/zone\_\<zone_id\>/reconfort_mask\_\<run_id\>.tif\`
(written by the \`persist\` phase of \[run_reconfort_dieback()\]) or,
when the option \`nemeton.dossiers_par_source\` is on, in
\`reconfort\_\<source\>/zone\_\<zone_id\>/\` first (see
\[run_reconfort_dieback()\]); when \`run_id\` is \`NULL\` the most
recent file (lexicographic, hence chronological on the
\`YYYYMMDDTHHMMSS\` suffix) is returned.

## Lifecycle

Experimental: may change in any release, without deprecation (spec 057).

## See also

\[read_fordead_dieback_mask()\], \[run_reconfort_dieback()\].
