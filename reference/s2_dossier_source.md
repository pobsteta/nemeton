# Source-specific folder of a health-monitoring cache or result

Every cache and result folder of the Sentinel-2 health-monitoring
methods (FAST, FORDEAD, ICD, RECONFORT) that depends on the Sentinel-2
source lives in \`\<folder\>\_sen2cor\` or \`\<folder\>\_theia\`, so
that two sources are never mixed in one series. This is the single rule
that builds the name. The methods only use it when the layout is
switched on, see \[s2_dossiers_par_source()\].

## Usage

``` r
s2_dossier_source(dossier, source)
```

## Arguments

- dossier:

  Folder path (character scalar), for example
  \`\<project\>/cache/layers/sentinel2\`.

- source:

  \`"sen2cor"\` or \`"theia"\`.

## Value

The folder path with the source suffix.

## Details

The function is idempotent: a folder already carrying the suffix of
\`source\` is returned as is (trailing slashes dropped). A folder
carrying the suffix of the OTHER source is an error (class
\`nemeton_s2_dossier_incoherent\`). \`source\` is the EFFECTIVE source
of the run: after a THEIA to Sen2Cor fallback it is \`"sen2cor"\`. Empty
or \`NULL\` folders are returned unchanged.

## See also

\[s2_source_resoudre()\], \[s2_dossiers_par_source()\],
\[s2_dossier_methode()\]

## Examples

``` r
s2_dossier_source("/p/cache/layers/sentinel2", "sen2cor")
#> [1] "/p/cache/layers/sentinel2_sen2cor"
s2_dossier_source("/p/cache/layers/fordead", "theia")
#> [1] "/p/cache/layers/fordead_theia"
```
