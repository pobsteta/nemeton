# Switch of the per-source folder layout

Since mission 108 the caches and results of the Sentinel-2
health-monitoring methods can live in \`\<folder\>\_sen2cor\` or
\`\<folder\>\_theia\` (see \[s2_dossier_source()\]). That layout is
\*\*off by default\*\*: with the option \`nemeton.dossiers_par_source\`
unset or \`FALSE\`, every function behaves exactly as in release
2026.11.49 (Sen2Cor in the folder as is, THEIA in \`\<folder\>\_theia\`,
RECONFORT and the FAST result folders unchanged, whether or not
\`source_s2\` is given). The application turns the layout on once it has
migrated the project folders with \[s2_migrer_dossiers_source()\].

## Usage

``` r
s2_dossiers_par_source(actif)
```

## Arguments

- actif:

  Missing (default): only read the state. \`TRUE\` or \`FALSE\`: set the
  option \`nemeton.dossiers_par_source\`.

## Value

The current state (a logical) when \`actif\` is missing; otherwise the
previous state, invisibly.

## Details

With the layout on, pass \`source_s2\` in \*\*every\*\* call: without it
the writers keep the folder they are given (no source, no suffix) and
the readers look in the folder of the method default source
(\`s2_source_resoudre()\`), then in the unsuffixed folder.

## See also

\[s2_dossier_source()\], \[s2_migrer_dossiers_source()\]

## Examples

``` r
s2_dossiers_par_source()
#> [1] FALSE
old <- s2_dossiers_par_source(TRUE)
s2_dossiers_par_source(old)
```
