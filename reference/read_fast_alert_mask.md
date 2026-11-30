# Read the most recent FAST alert mask for a monitoring zone

Strict mirror of \[read_fordead_dieback_mask()\]: looks under
\`\<cache_dir\>/zone\_\<zone_id\>/\` for files matching
\`^fast_alert\_\[A-Za-z0-9.\_-\]+\\tif\$\` and returns the most recently
written or reused one (by mtime, ties broken by filename). Pass
\`run_id\` to read a specific persisted mask by its filename suffix.

## Usage

``` r
read_fast_alert_mask(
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

  A \`DBIConnection\`. Currently unused (the function reads from disk
  only) but kept in the signature for symmetry with
  \[read_fordead_dieback_mask()\] and future SQL-side filtering.

- zone_id:

  Integer scalar.

- run_id:

  Optional character. Filename suffix after \`fast_alert\_\`:
  \`"\<INDEX\>\_\<mode\>\_\<hash16\>"\` since v0.198.0 (content
  addressed), or a \`"%Y%m%dT%H%M%S"\` timestamp for masks written by
  earlier versions. When \`NULL\`, the most recent persisted mask is
  returned.

- cache_dir:

  Path to the FAST mask cache root (typically
  \`\<project\>/cache/layers/fast\`).

- apply_zone_mask:

  Logical. When `TRUE` (default), pixels outside the monitoring zone
  polygon (the managed UGF perimeter) are set to `NA`.

- mask_polygon:

  Optional `sf`/`sfc` polygon used as the zone mask instead of the
  polygon stored for the zone in the database.

- source_s2:

  `NULL` (default), `"sen2cor"` or `"theia"`. Used only for a project in
  the per-source layout (option `nemeton.dossiers_par_source` on, see
  [`s2_dossiers_par_source()`](https://pobsteta.github.io/nemeton/reference/s2_dossiers_par_source.md),
  and
  [`s2_disposition_projet()`](https://pobsteta.github.io/nemeton/reference/s2_disposition_projet.md)
  is `"par_source"`); otherwise `cache_dir` is read as given, as before.
  In that layout the declared source (`source_s2`, else the suffix of
  `cache_dir`, else Sen2Cor, the FAST default) is read first, then the
  OTHER source, then the unsuffixed folder; the result carries the
  attributes `source_s2` (the `source_s2` tag of the file when present,
  else the source of the folder read, `NA` for the unsuffixed folder)
  and `source_s2_repli` (`TRUE` when the other source was served).
  Mission 124. The tag wins over the folder, and `source_s2_repli`
  compares the label (tag, else folder) with the declared source: a file
  tagged `"theia"` found in the `_sen2cor` folder of a Sen2Cor-declared
  project is labelled `"theia"` with `source_s2_repli = TRUE`. A tag
  that contradicts its folder is an anomaly of the file; the prudent
  reading is to trust the data and warn whenever it is not of the
  declared source.

## Value

A \`terra::SpatRaster\` (single layer, categorical 0-4) or \`NULL\`.
When the file carries a \`source_s2\` GeoTIFF tag (written by
\[compute_fast_alert_mask()\] called with \`source_s2\`), the raster has
a \`source_s2\` attribute (\`"sen2cor"\` or \`"theia"\`).

## Details

"Most recent" means the mask of the \*\*last call\*\* to
\[compute_fast_alert_mask()\] in that directory, whatever its index,
mode or threshold. A caller that needs a given mask should keep the path
returned by \[compute_fast_alert_mask()\] rather than rely on it.

Returns \`NULL\` when the directory or any matching file is absent — the
same dégradation pattern as \[read_fordead_dieback_mask()\] so the app
can \`is.null(mask)\` and show an empty state.

## Lifecycle

Experimental: may change in any release, without deprecation (spec 057).

## See also

\[compute_fast_alert_mask()\] (the writer),
\[read_fordead_dieback_mask()\] (the FORDEAD mirror),
\[fordead_alert_mask()\] (the consumer that selects alert cells).
