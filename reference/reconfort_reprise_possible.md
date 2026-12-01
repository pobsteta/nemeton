# Can a RECONFORT run resume without re-ingesting Sentinel-2?

Tells whether \[run_reconfort_dieback()\] can be called again on a
working directory with \`skip_ingest = TRUE\`, i.e. reuse the scenes
already extracted there and redo only the classification. The caller no
longer has to know the layout of the working directory.

## Usage

``` r
reconfort_reprise_possible(output_dir, s2_year, source_s2 = NULL, tiles = NULL)
```

## Arguments

- output_dir:

  The RECONFORT working directory.

- s2_year:

  Integer, the Sentinel-2 year of the run to resume.

- source_s2:

  \`NULL\` (source not checked) or \`"theia"\` / \`"sen2cor"\`.

- tiles:

  \`NULL\`, or the MGRS tile codes the run will use (as given to
  \[run_reconfort_dieback()\]), checked one by one like the pipeline
  does.

## Value

\`TRUE\` or \`FALSE\`. When \`FALSE\`, \`attr(, "reason")\` is one of
\`"no_workdir"\`, \`"bad_year"\`, \`"no_scene"\`, \`"empty_tile"\`,
\`"no_run_meta"\`, \`"other_year"\`, \`"other_source"\`; for
\`"empty_tile"\` the tiles concerned are in \`attr(, "tiles")\`.

## Details

The rule is the one \[run_reconfort_dieback()\] applies itself (a shared
internal helper): every tile must have a non-empty
\`\<output_dir\>/s2_download/extracted/\<tile\>/\` folder. With \`tiles
= NULL\` the tiles are those of the latest run (\`tiles\` of its
\`run_meta.json\`), or, when it records none, those found under
\`extracted/\` (at least one is required). On top of it, because the
extracted scenes carry no year, the function refuses a working directory
whose latest completed run is not of \`s2_year\`: a
\`results/\*/final/run_meta.json\` carrying a \`run_id\` must exist, and
the one with the greatest \`run_id\` must record \`s2_year\` (and, when
\`source_s2\` is given, that source; a run without a recorded source
counts as \`"theia"\`). The Sen2Cor route reads no extracted scene (it
uses its durable band cache), so with \`source_s2 = "sen2cor"\` the
scene check is skipped and only the run check applies.

On the Sen2Cor route the pipeline ignores \`skip_ingest\`: there,
\`TRUE\` saves no ingestion (the run only tells that a completed run of
that year exists).

Known limit: \`extracted/\` is never purged, so scenes of two years can
mix there when a run fails before writing its \`run_meta.json\`; the
year check only sees the latest completed run.

The year rule is shared with the \`skip_ingest\` guard of
\[run_reconfort_dieback()\], which refuses a working directory whose
latest run is of another year. That error's class,
\`nemeton_reconfort_reprise_autre_annee\`, is carried by the parent
error: the general handler of the run re-raises it as "RECONFORT dieback
run failed" with \`parent = e\`, so test it with
\`rlang::cnd_inherits()\` (a plain
\`tryCatch(nemeton_reconfort_reprise_autre_annee = )\` does not catch
it). The guard lets a directory with no \`run_meta.json\` pass (an
interrupted run can be resumed); this function is stricter and returns
\`FALSE\` (\`"no_run_meta"\`).

\`output_dir\` is the working directory itself (the \`output_dir\` given
to \[run_reconfort_dieback()\], or \`workdir\` in its result), whatever
the \`reconfort\_\<source\>\` layout of the cache.

## Lifecycle

Experimental: may change in any release, without deprecation (spec 057).

## See also

\[run_reconfort_dieback()\], \[reconfort_resultat_existant()\]

## Examples

``` r
reconfort_reprise_possible(tempfile(), s2_year = 2025)
#> [1] FALSE
#> attr(,"reason")
#> [1] "no_workdir"
```
