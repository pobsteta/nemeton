# Read the CPI deflator (spec 076)

Reads the annual consumer price index used to express the flows of a
ledger in constant euros of the year of the second inventory. By default
it reads the INSEE series shipped with the package
(`inst/extdata/deflateur_ipc.csv`: idBank 001764363, annual mean, base
2015 = 100, all households, France, 1990-2025). A caller may give their
own series, in the same format.

## Usage

``` r
lire_deflateur_ipc(fichier = NULL)
```

## Arguments

- fichier:

  Path of a CSV file (UTF-8) in the same format, or `NULL` (default) for
  the series shipped with the package.

## Value

A data frame with `annee` (integer), `indice`, `serie_id`, `source` and
the optional columns present in the file.

## Details

Columns: `annee`, `indice`, `serie_id`, `source` (required, never
empty), and optionally `url`, `date_extraction`. A file without
`serie_id` or `source` is refused (class
`nemeton_vr_deflateur_invalide`). Years with no index are never
extrapolated: using one gives the error `nemeton_vr_deflateur_manquant`.
The INSEE series stops in December 2025: for a second inventory in 2026
or later, the 2026 mean and the base 2025 link published by INSEE are
needed (never computed here).

## Examples

``` r
d <- lire_deflateur_ipc()
d[d$annee %in% c(2015, 2025), c("annee", "indice")]
#>    annee indice
#> 26  2015 100.00
#> 36  2025 120.95
```
