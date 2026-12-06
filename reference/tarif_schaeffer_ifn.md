# Schaeffer tariff of the IFN as a volume function (spec 076, spec 062)

Builds the function `(essence, diametre_cm, h_m)` expected by the
`tarif` argument of
[`inventaire_depuis_projet`](https://pobsteta.github.io/nemeton/reference/inventaire_depuis_projet.md).
The volume of a tree is the one-entry Schaeffer tariff
([`volume_tarif_schaeffer`](https://pobsteta.github.io/nemeton/reference/numero_tarif_schaeffer.md))
with the **reference tariff number of the IFN** of its species and
ecoregion
([`ifn_tarif_schaeffer_reference`](https://pobsteta.github.io/nemeton/reference/ifn_tarif_schaeffer_reference.md):
cascade SER, GRECO, France), the same table as Marculus. Source: IGN,
Inventaire forestier national, raw data, Licence Ouverte Etalab 2.0;
method of `PPtools::TarifFindSch()` (spec 062). The volume is the IFN
merchantable stem volume; height is not used.

## Usage

``` r
tarif_schaeffer_ifn(ser = NULL, type = NULL)
```

## Arguments

- ser:

  SER code of the project (a single value; see
  [`communes_ser`](https://pobsteta.github.io/nemeton/reference/communes_ser.md)),
  or `NULL` for the France level.

- type:

  Tariff type (`"SCHR"`, `"SCHI"`, `"SCHL"`, `"SCHTL"`), or `NULL`
  (default) for the type advised by the IFN for each species.

## Value

A function `(essence, diametre_cm, h_m)` returning volumes in m3.

## Details

A species with no reference tariff (or unresolvable) gives `NA` and the
warning `nemeton_vr_tarif_sans_essence`: no tariff is invented.

## Lifecycle

Experimental (spec 076, lot 1).

## Examples

``` r
f <- tarif_schaeffer_ifn(ser = "C20")
f("QUPE", 40, NA)
#> [1] 1.21875
```
