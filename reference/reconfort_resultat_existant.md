# Latest existing RECONFORT result of a zone and year

Tells whether a RECONFORT run already exists for a zone and a Sentinel-2
year, so that the caller can ask before launching a new (long) run. It
reads the run witnesses \`reconfort_run\_\<run_id\>.json\` written next
to the \`zone\_\<id\>/\` copies by \[run_reconfort_dieback()\], and the
\`run_meta.json\` of the IOTA2 \`final/\` folders, in the source folders
\`reconfort_sen2cor\` / \`reconfort_theia\` (when the option
\`nemeton.dossiers_par_source\` is on, see \[s2_dossiers_par_source()\])
and in the legacy layout. The witnesses are only written when that
option is on and \`source_s2\` was given to the run; without them a run
is found while its working directory (\`final/run_meta.json\`) exists.

## Usage

``` r
reconfort_resultat_existant(cache_dir, zone_id, s2_year, source_s2 = NULL)
```

## Arguments

- cache_dir:

  The \`cache_dir\` given to \[run_reconfort_dieback()\].

- zone_id:

  Scalar monitoring-zone id.

- s2_year:

  Integer, the Sentinel-2 year of the run.

- source_s2:

  \`NULL\` (any source) or \`"theia"\` / \`"sen2cor"\`.

## Value

A one-row \`data.frame\` (\`run_id\`, \`date\` as \`POSIXct\` read from
the run id, \`source\`, \`s2_year\`, \`zone_id\`, \`dossier\`), or
\`NULL\` when no matching run exists. A run without a recorded source is
\`"theia"\`, the historical default route, unless its \`acquisition\` is
\`"sen2cor"\`.

## Details

To redo only the classification, call \[run_reconfort_dieback()\] again
with \`skip_ingest = TRUE\` (the ingested scenes of the working
directory are reused; the Sen2Cor route reads its durable band cache).

## See also

\[run_reconfort_dieback()\], \[reconfort_cache_manifest()\]

## Examples

``` r
reconfort_resultat_existant(tempfile(), zone_id = 1, s2_year = 2025)
#> NULL
```
