# What-if scenario on the microclimate metrics (cut, thinning)

Replaces the structure metrics inside a zone (state after a cut, say),
recomputes
[`microclimat_pente`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)
and gives a before / after table over the zone. Pixels are in the zone
when their centre is. Nothing changes outside the zone. A metric left
`NULL` keeps its value.

## Usage

``` r
microclimat_scenario(
  metrics,
  zone,
  hmax = NULL,
  pai = NULL,
  vci = NULL,
  coefs = microclimat_coefs()
)
```

## Arguments

- metrics:

  `SpatRaster` with layers Hmax, PAI, VCI (see
  [`microclimat_pente`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)).

- zone:

  sf or `SpatVector` polygon(s), any CRS.

- hmax, pai, vci:

  Numeric (one value), new metric inside the zone, or `NULL`. `pai` and
  `vci` need a three-layer raster.

- coefs:

  Coefficient set (default `"blois_2023"`).

## Value

A list: `raster` (the two layers of
[`microclimat_pente()`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)
after the scenario), `metrics` (the modified metrics) and `tableau`, a
data.frame with columns `grandeur`, `avant`, `apres` over the zone: mean
`log_pente` and the shares of pixels in the three classes.

## Lifecycle

Experimental.

## See also

[`microclimat_coefs`](https://pobsteta.github.io/nemeton/reference/microclimat_coefs.md),
[`microclimat_pente`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)

## Examples

``` r
r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0,
                 ymax = 20, crs = "EPSG:2154")
m <- c(r, r, r)
names(m) <- c("Hmax", "PAI", "VCI")
terra::values(m) <- cbind(rep(30, 4), rep(5, 4), rep(0.85, 4))
zone <- sf::st_sf(geometry = sf::st_sfc(sf::st_polygon(list(rbind(
  c(0, 0), c(10, 0), c(10, 20), c(0, 20), c(0, 0)))), crs = 2154))
microclimat_scenario(m, zone, hmax = 3, pai = 0.5, vci = 0.1)$tableau
#>          grandeur      avant     apres
#> 1 log_pente_moyen -0.2466927 0.2698188
#> 2 part_plus_frais  1.0000000 0.0000000
#> 3     part_couple  0.0000000 0.0000000
#> 4 part_plus_chaud  0.0000000 1.0000000
```
