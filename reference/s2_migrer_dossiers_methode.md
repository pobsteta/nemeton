# Migrate the health-monitoring folders to the per-method layout

Moves, \*\*without copying and without recomputing anything\*\*, the
flat folders of \`cache/layers\` into one folder per method (mission
188, see \[s2_dossier_methode()\]): \`fast_alert\_\<s\>\` and
\`fast_alert_mask\_\<s\>\` go to \`fast/alert\_\<s\>\` and
\`fast/alert_mask\_\<s\>\`, the core defaults \`fast\_\<s\>\` and
\`fast_raster\_\<s\>\` to \`fast/mask\_\<s\>\` and
\`fast/raster\_\<s\>\`, \`fordead\_\<s\>\` to \`fordead/\<s\>\`,
\`icd\_\<s\>\` to \`icd/\<s\>\` and \`reconfort\_\<s\>\` (also the one
of the project \`cache\` folder) to \`reconfort/\<s\>\`.
\`\<L\>/reconfort\` stays the home of the files shared by both sources.
The raw band caches \`sentinel2\_\<s\>\`, \`fast_sampling\` and the
markers are never touched.

## Usage

``` r
s2_migrer_dossiers_methode(cache_layers_dir, refaire = FALSE, force = FALSE)
```

## Arguments

- cache_layers_dir:

  The project \`cache/layers\` folder.

- refaire:

  Redo even when the marker exists.

- force:

  Run even when the per-source layout is off
  (\[s2_dossiers_par_source()\]).

## Value

A \`data.frame\` with the columns of \[s2_migrer_dossiers_source()\] and
the attribute \`deja_fait\`.

## Details

Old folders \*\*without a suffix\*\* (from before mission 108, source
unknown) are moved too, without guessing any source: \`fast_alert\` to
\`fast/alert\`, \`fast_alert_mask\` to \`fast/alert_mask\`,
\`fast_raster\` to \`fast/raster\`, the old content of \`fast\` to
\`fast/mask\`, and the old content of \`fordead\` and \`icd\` to
\`fordead/ancien\` and \`icd/ancien\` (\`fast\`, \`fordead\`, \`icd\`
are also the method roots, so only the children outside the new layout
move, one by one; a collision is a \`"conflit"\`). The readers find them
at the new place, and at the old one as long as it exists.
\`reconfort/\` is not concerned.

Rules: a move is a \`file.rename\`; a failure (another file system)
leaves everything in place (\`action = "echec"\`). When the target
exists the content is merged child by child; a collision keeps the old
entry in place (\`"conflit"\`), nothing is overwritten. A folder emptied
by a merge is removed (only when empty). A symbolic link is never moved
as is, because a relative target would break one level deeper: its
target is resolved from the old location and checked, the new link is
created with the ABSOLUTE target (logged \`"renomme"\`, the detail gives
the target), then the old link is removed (never the target). A missing
target, or an existing target folder, gives \`"lien"\`: nothing is
removed and the marker is not written. A live \`.lock\` or a \`.tmp\`
file leaves the folder in place (\`"occupe"\`).

The journal \`\<L\>/.migration_methode_journal.json\` (JSON Lines) gets
a line before and after each move, so an interrupted run resumes: the
plan is recomputed from the disk and a move already done is reported as
resumed. The marker \`\<L\>/.migration_methode.json\` is written
\*\*only when no line is \`"echec"\`, \`"conflit"\`, \`"occupe"\` or
\`"lien"\`\*\*. Until it exists the core keeps its previous layout
(readers find the old folders as long as they exist). Once it exists the
migration of mission 108 (\[s2_migrer_dossiers_source()\]) never reworks
the project.

## See also

\[s2_dossier_methode()\], \[s2_disposition_methode()\]

## Examples

``` r
d <- file.path(tempdir(), "cache", "layers")
dir.create(d, recursive = TRUE, showWarnings = FALSE)
file.create(file.path(d, ".migration_source_s2.json"))
#> [1] TRUE
s2_migrer_dossiers_methode(d, force = TRUE)
#> [1] dossier de      vers    source  action  detail 
#> <0 rows> (or 0-length row.names)
```
