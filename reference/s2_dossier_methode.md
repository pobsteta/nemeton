# Folder of a health-monitoring method in the per-method layout

Since mission 188 the caches and results of FAST, FORDEAD, RECONFORT and
ICD live in one folder per method, then per source, under the project
\`cache/layers\`: \`fast/alert\_\<source\>\`, \`fordead/\<source\>\`,
\`icd/\<source\>\`, \`reconfort/\<source\>\`. This is the single rule
that builds those paths (the flat names of \[s2_dossier_source()\] are
unchanged). The raw band caches \`sentinel2\_\<source\>\` stay at the
root of \`cache/layers\` and do not go through this function. See
\[s2_migrer_dossiers_methode()\].

## Usage

``` r
s2_dossier_methode(couches, methode, source = NULL, sous = NULL)
```

## Arguments

- couches:

  The project \`cache/layers\` folder.

- methode:

  \`"fast"\`, \`"fordead"\`, \`"reconfort"\` or \`"icd"\`.

- source:

  \`NULL\` (the root of the method, which for RECONFORT also holds the
  files shared by both sources) or \`"sen2cor"\` / \`"theia"\`.

- sous:

  Only for FAST (required when \`source\` is given): \`"alert"\`,
  \`"alert_mask"\`, \`"mask"\` or \`"raster"\`.

## Value

A folder path.

## See also

\[s2_migrer_dossiers_methode()\], \[s2_disposition_methode()\]

## Examples

``` r
s2_dossier_methode("/p/cache/layers", "fordead", "theia")
#> [1] "/p/cache/layers/fordead/theia"
s2_dossier_methode("/p/cache/layers", "fast", "sen2cor", sous = "alert_mask")
#> [1] "/p/cache/layers/fast/alert_mask_sen2cor"
```
