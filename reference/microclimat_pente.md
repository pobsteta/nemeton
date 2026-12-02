# Slope of the forest microclimate model, and its class

Applies the structure model of Gril et al. (2023) (see
[`microclimat_coefs`](https://pobsteta.github.io/nemeton/reference/microclimat_coefs.md))
to a raster of structure metrics and returns `log(slope)` and its class:
*plus frais* (cooler than outside in hot weather) below `-seuil_classe`,
*plus chaud* above `+seuil_classe`, *couple* in between (bounds included
in *couple*). No weather data is used.

## Usage

``` r
microclimat_pente(metrics, coefs = microclimat_coefs())
```

## Arguments

- metrics:

  `SpatRaster` with layers Hmax (m), PAI, VCI.

- coefs:

  Coefficient set, as returned by
  [`microclimat_coefs`](https://pobsteta.github.io/nemeton/reference/microclimat_coefs.md)
  (default `"blois_2023"`).

## Value

A `SpatRaster` with two layers: `log_pente` and `classe` (categorical;
codes 1, 2, 3 for `"plus frais"`, `"couple"`, `"plus chaud"`).

## Details

The full model needs three layers; a raster with Hmax alone uses the
Hmax-only model. Layers are found by name (`Hmax`, `PAI`, `VCI`,
case-insensitive); without those names, one layer is Hmax and three
layers are Hmax, PAI, VCI in that order. Hmax is raised to
`coefs$hmax_plancher` before the logarithm so that it stays defined.
`NA` stays `NA`.

A warning of class `nemeton_microclimat_hors_plage` is raised when a
metric leaves the calibration range of the set (extrapolation). A second
warning, of class `nemeton_microclimat_extrapolation`, is raised when
predicted `log(slope)` falls outside the range observed by the authors
(`coefs$plage$log_pente`); it gives the number of pixels concerned. The
Hmax floor of the coefficient set is provisional.

## Lifecycle

Experimental.

## See also

[`microclimat_coefs`](https://pobsteta.github.io/nemeton/reference/microclimat_coefs.md),
[`microclimat_scenario`](https://pobsteta.github.io/nemeton/reference/microclimat_scenario.md)

## Examples

``` r
r <- terra::rast(nrows = 1, ncols = 2)
m <- c(r, r, r)
names(m) <- c("Hmax", "PAI", "VCI")
terra::values(m) <- cbind(c(30, 15), c(5, 3), c(0.85, 0.75))
microclimat_pente(m)
#> class       : SpatRaster
#> size        : 1, 2, 2  (nrow, ncol, nlyr)
#> resolution  : 180, 180  (x, y)
#> extent      : -180, 180, -90, 90  (xmin, xmax, ymin, ymax)
#> coord. ref. : lon/lat WGS 84 (CRS84) (OGC:CRS84)
#> source(s)   : memory
#> names       : log_pente,     classe
#> min values  : -0.246693, plus frais
#> max values  : -0.087141, plus frais
```
