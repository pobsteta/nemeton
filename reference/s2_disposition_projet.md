# Tell which folder layout a project uses

Single rule for "is this project already in the per-source layout?",
shared by the application and \`nemetonmcp\`. A project is in the
per-source layout when the marker file \`.migration_source_s2.json\`,
written by \[s2_migrer_dossiers_source()\] once the migration is
complete, exists in its \`cache/layers\` folder. Nothing else is looked
at (no suffixed folder, no option).

## Usage

``` r
s2_disposition_projet(cache_layers_dir)
```

## Arguments

- cache_layers_dir:

  The project \`cache/layers\` folder.

## Value

\`"par_source"\` when the marker exists, \`"ancienne"\` otherwise.

## See also

\[s2_migrer_dossiers_source()\], \[s2_dossiers_par_source()\]

## Examples

``` r
d <- file.path(tempdir(), "cache", "layers")
dir.create(d, recursive = TRUE, showWarnings = FALSE)
s2_disposition_projet(d)
#> [1] "ancienne"
```
