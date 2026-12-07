# Validate an inventory table (spec 076, section 7)

Checks the inventory table given to the "Value & risk" computation,
whether it comes from
[`inventaire_depuis_projet`](https://pobsteta.github.io/nemeton/reference/inventaire_depuis_projet.md)
or from an imported CSV, and returns it normalised (columns in the order
of section 7, optional ones added as `NA`, `date_inventaire` as `Date`,
`nb_tiges` integer). An empty table (no row) is valid.

## Usage

``` r
valider_inventaire_vr(inventaire)
```

## Arguments

- inventaire:

  Data frame, one inventory (one date).

## Value

The normalised data frame.

## Details

Errors (all of class `nemeton_vr_inventaire`): `..._colonne` (required
column missing), `..._type` (not numeric, diameter missing), `..._mode`
(not `plein`/`echantillon`, or two modes for one UGF), `..._surface`
(UGF surface, plot surface or weight not \> 0), `..._date` (more than
one `date_inventaire`, or missing or not ISO), `..._volume` (negative
volume), `..._tiges` (`nb_tiges` not an integer \>= 1, or not 1 in
`plein`), `..._echantillon` (reserved, no longer raised). In
`echantillon` mode a missing `id_placette` (no plot can be counted, `Vc`
will be `NA`), `poids` or `surface_placette_m2` is not an error but the
warning `nemeton_vr_plan_inconnu`: without `poids` the result is
indicative with equal weights; without `surface_placette_m2`, `Vc` will
be `NA`. A volume `NA` (unknown) and an `essence` `NA` are accepted: the
caller reports them.

## Lifecycle

Experimental (spec 076, lot 1).

## Examples

``` r
inv <- data.frame(id_ugf = "U1", surface_ugf_ha = 5, date_inventaire = "2024-05-10",
                  mode_inventaire = "plein", essence = "QUPE", diametre_cm = 32,
                  volume_m3 = 0.9, nb_tiges = 1)
valider_inventaire_vr(inv)
#>   id_ugf surface_ugf_ha date_inventaire mode_inventaire essence diametre_cm
#> 1     U1              5      2024-05-10           plein    QUPE          32
#>   classe_diametre_cm volume_m3 nb_tiges id_placette surface_placette_m2 poids
#> 1                 NA       0.9        1        <NA>                  NA    NA
#>   strate qualite
#> 1   <NA>    <NA>
```
