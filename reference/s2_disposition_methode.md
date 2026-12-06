# Tell whether a project uses the per-method folder layout

Extends \[s2_disposition_projet()\]: \`"par_methode"\` when the marker
\`.migration_methode.json\` written by \[s2_migrer_dossiers_methode()\]
exists in \`cache/layers\`, otherwise the value of
\[s2_disposition_projet()\] (\`"par_source"\` or \`"ancienne"\`).
\[s2_disposition_projet()\] itself is unchanged.

## Usage

``` r
s2_disposition_methode(cache_layers_dir)
```

## Arguments

- cache_layers_dir:

  The project \`cache/layers\` folder.

## Value

\`"par_methode"\`, \`"par_source"\` or \`"ancienne"\`.

## See also

\[s2_migrer_dossiers_methode()\], \[s2_disposition_projet()\]

## Examples

``` r
d <- file.path(tempdir(), "cache", "layers")
dir.create(d, recursive = TRUE, showWarnings = FALSE)
s2_disposition_methode(d)
#> [1] "ancienne"
```
