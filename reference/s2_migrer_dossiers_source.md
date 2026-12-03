# Migrate existing health-monitoring folders to the per-source layout

Before mission 108 the Sentinel-2 caches and results of the
health-monitoring methods carried no source in their name (or the
\`\_theia\` suffix of mission 096 for THEIA runs). This function renames
them to \`\<folder\>\_sen2cor\` or \`\<folder\>\_theia\` (see
\[s2_dossier_source()\]), according to the source recorded in their own
results. It recomputes nothing, deletes nothing and never overwrites an
existing target folder.

## Usage

``` r
s2_migrer_dossiers_source(
  cache_layers_dir,
  source_fast = NULL,
  refaire = FALSE,
  force = FALSE
)
```

## Arguments

- cache_layers_dir:

  The project \`cache/layers\` folder.

- source_fast:

  \`NULL\`, \`"sen2cor"\` or \`"theia"\`: source of the FAST caches when
  it cannot be read from the files (the application knows which source
  it last used). Default \`NULL\` (\`sen2cor\`, the source FAST is
  calibrated on).

- refaire:

  Redo the migration even when the marker file exists.

- force:

  Run even when the per-source layout is off
  (\[s2_dossiers_par_source()\]). Default \`FALSE\`.

## Value

A \`data.frame\` journal with columns \`dossier\`, \`de\`, \`vers\`,
\`source\`, \`action\` (\`"renomme"\`, \`"fusionne"\`, \`"doublon"\`,
\`"conflit"\`, \`"conforme"\`, \`"echec"\`, \`"lien"\`, \`"occupe"\`,
\`"inconnu"\`) and \`detail\`.

## Details

The per-source layout is \*\*off by default\*\*
(\[s2_dossiers_par_source()\]): with the option
\`nemeton.dossiers_par_source\` off, the function refuses to act (error
of class \`nemeton_s2_dossiers_desactives\`) unless \`force = TRUE\`,
because the methods would not find the renamed folders.

Rules, folder by folder (\`\<L\>\` is \`cache_layers_dir\`):

- \`sentinel2\` (bands): was Sen2Cor, becomes \`sentinel2_sen2cor\`;
  \`sentinel2_theia\` stays.

- \`fordead\`, \`icd\`: each \`zone\_\<id\>\` takes the source read in
  its \`model\_\*/run_meta.json\` (FORDEAD) or \`meta.json\` (ICD)
  (\`source_s2\`); a zone without a readable source takes \`sen2cor\`
  when the folder carries no suffix, \`theia\` when it is \`\_theia\`. A
  \`\_theia\` folder whose results say \`sen2cor\` (THEIA to Sen2Cor
  fallback) becomes \`\_sen2cor\`.

- \`fast_raster\`, \`fast\`, \`fast_alert_mask\` (the FAST mask cache
  written by the application): the source is the \`source_s2\` tag of
  the COG when readable, else \`source_fast\`, else \`sen2cor\`
  (\`theia\` for a \`\_theia\` folder).

- \`reconfort\` (in \`\<L\>\` and in the project \`cache\` folder): each
  \`zone\_\<id\>\` takes the source of its latest run
  (\`reconfort_run\_\<id\>.json\` witness or \`run_meta.json\`:
  \`source_s2\`, or \`sen2cor\` when \`acquisition\` is \`"sen2cor"\`);
  without a readable source it takes \`theia\` (the default route was
  THEIA). The shared content follows the run it belongs to: a working
  directory \`run_z\<id\>\_S2\<year\>\` takes the source of its own
  \`run_meta.json\` (or of its \`sen2cor/\` / \`s2_download/\`
  sub-folder) and goes to \`reconfort\_\<source\>/reconfort/run_z...\`,
  like the new runs; \`sharkrf/\` (Sen2Cor route only) goes to
  \`reconfort_sen2cor/reconfort/\`. The old RECONFORT band caches
  \`s2_bands\` and \`s2_bands_sen2cor\` are \*\*merged\*\*, scene by
  scene and without overwriting, into the common Sen2Cor band cache
  \`\<L\>/sentinel2_sen2cor\`: a scene already present there keeps its
  version and the old copy stays where it is, so nothing is lost. When
  both copies hold the same files (same names, sizes and md5 sums) the
  old one is a duplicate (\`action = "doublon"\`); when they differ it
  is a collision (\`action = "conflit"\`). One line per scene. What
  cannot be placed is left in place and reported (\`action =
  "inconnu"\`).

- \`\<L\>/../zone\_\<id\>\` (RECONFORT copies kept at the project cache
  root) move to \`\<L\>/../reconfort\_\<source\>/zone\_\<id\>\`.

When all the zones of a folder agree the whole folder is renamed. When
they differ, each zone goes to the folder of its own source. When the
target folder already exists the content is merged child by child if
there is no collision; a collision leaves the old entry in place and is
reported (\`action = "conflit"\`).

Safety: a symbolic link is renamed itself, never its target and never
merged (\`action = "lien"\` when the target exists, or when a link would
have to be split by source); a folder holding a live \`.lock\` (PID
alive), \`.tmp\_\*\` files or \`\*.tmp\` files (band cache being
written) is skipped (\`action = "occupe"\`); for a symbolic link the
TARGET is inspected the same way (and never moved); a rename that fails
(another file system) leaves everything in place (\`action = "echec"\`).

The journal is also written to \`\<L\>/.migration_source_s2.json\`,
\*\*only when no line is \`"echec"\`, \`"conflit"\`, \`"occupe"\` or
\`"lien"\`\*\*; otherwise the next call resumes what is left. The
\`"inconnu"\` lines (source that cannot be read) and the \`"doublon"\`
lines (old band copy identical to the common cache, left in place) do
NOT hold the marker back and are not resumed: they stay in place until
the caller moves them. Once the marker exists, a second call does
nothing and returns an empty journal (attribute \`deja_fait\` is
\`TRUE\`), unless \`refaire = TRUE\`.

## See also

\[s2_dossier_source()\], \[s2_dossiers_par_source()\],
\[s2_disposition_projet()\]

## Examples

``` r
d <- file.path(tempdir(), "cache", "layers")
dir.create(file.path(d, "sentinel2"), recursive = TRUE)
s2_migrer_dossiers_source(d, force = TRUE)[, c("dossier", "vers", "action")]
#>     dossier                                           vers  action
#> 1 sentinel2 /tmp/RtmpwLhpWH/cache/layers/sentinel2_sen2cor renomme
```
