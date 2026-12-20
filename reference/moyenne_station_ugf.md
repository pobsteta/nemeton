# Mean of a station raster per management unit (UGF), with coverage

Generic door for any station map with named bands (sylvostation
gradients, typopeuplement, external source). For each UGF and each band,
returns the mean over the covered cells, the coverage (share of the UGF
area that holds a value) and the number of cells.

## Usage

``` r
moyenne_station_ugf(ugf, raster, contrat = NULL, couverture_min = 0.5, id = NULL)
```

## Arguments

- ugf:

  An `sf` object (any CRS).

- raster:

  A `SpatRaster` with named bands, or a path to a GeoTIFF.

- contrat:

  Optional contract read by
  [`valider_station_gradients()`](https://pobsteta.github.io/nemeton/reference/valider_station_gradients.md).

- couverture_min:

  Minimal coverage, between 0 and 1 (default 0.5, provisional: decision
  6 bis of ADR 0007).

- id:

  Optional name of the column of `ugf` that identifies a UGF. Default:
  the row number.

## Value

A long `data.frame`, one row per UGF and band: `ugf`, `bande`,
`moyenne`, `couverture`, `n_cellules` (cells with a value),
`avant_traitement`, `utilisable_covariable`.

## Details

The UGF are reprojected to the CRS of the raster, never the other way
round (via the internal `safe_extract()`). Below `couverture_min` the
mean is `NA`: a value is never filled in. A UGF outside the raster
extent gets `NA` and a coverage of 0. A part of a UGF that falls outside
the raster extent counts as not covered. The mean is weighted by the
fraction of each cell inside the UGF.

Bands whose `avant_traitement` is `"non"` in the contract are returned
(for display) but flagged `utilisable_covariable = FALSE`, so that the
application refuses them as covariates. Without `contrat`,
`avant_traitement` is `NA` and `utilisable_covariable` is `NA`. With a
contract, a band of the raster that the contract does not declare is
flagged `FALSE`.
[`effet_gestion()`](https://pobsteta.github.io/nemeton/reference/effet_gestion.md)
is not changed.
