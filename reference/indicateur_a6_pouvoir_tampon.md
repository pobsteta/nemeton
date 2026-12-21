# A6: Thermal buffering power from the microclimate slope raster

Reads the raster of
[`microclimat_pente()`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)
(model of Gril et al. 2023, no weather data) over each unit. The value
of the indicator is the mean `log(slope)` over the unit (cell values
weighted by the fraction of the cell inside the unit): below 0 the
canopy buffers (cooler than outside in hot weather), above 0 the site
amplifies. **Lower is better**: the normalisation is decreasing (see
[`normalize_indicator()`](https://pobsteta.github.io/nemeton/reference/normalize_indicator.md)).
A4 is not changed: A6 is a separate indicator of the same family.
Source-conditional: without the raster, A6 is `NA` with its status.

## Usage

``` r
indicateur_a6_pouvoir_tampon(
  units,
  layers = NULL,
  pente = NULL,
  coefs = microclimat_coefs()
)
```

## Arguments

- units:

  sf polygon layer (spatial units / UGF), any CRS (transformed to the
  CRS of the raster).

- layers:

  Optional `nemeton_layers`; a raster named `microclimat_pente` is read
  there when `pente` is `NULL`
  ([`nemeton_compute()`](https://pobsteta.github.io/nemeton/reference/nemeton_compute.md)
  does this).

- pente:

  The raster, one of: the `SpatRaster` returned by
  [`microclimat_pente()`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)
  (layer `log_pente`, and `classe`); a raster of structure metrics
  (layers `Hmax`, `PAI`, `VCI`), from which
  [`microclimat_pente()`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)
  is called with `coefs`; or a file path to either. `NULL`: A6 is `NA`,
  status `skipped_no_pente`.

- coefs:

  Coefficient set (default
  [`microclimat_coefs()`](https://pobsteta.github.io/nemeton/reference/microclimat_coefs.md),
  `"blois_2023"`). Its name is written in each result (traceability,
  brief 4.3). When `pente` is already a slope raster, pass the set that
  was used to compute it: the package cannot read it back from the
  raster. The class bounds (`coefs$seuil_classe`) are used if the raster
  has no `classe` layer.

## Value

`units` with

- A6:

  mean log(slope) over the unit (rounded to 4 decimals).

- a6_status:

  `calculated`, `skipped_no_pente` or `skipped_no_coverage` (no valid
  cell in the unit).

- a6_part_plus_frais, a6_part_couple, a6_part_plus_chaud:

  shares of the valid surface of the unit in the three classes (sum to
  1).

- a6_jeu:

  name of the coefficient set; also the attribute `microclimat_jeu` of
  the result.

## Lifecycle

Experimental. The coefficients of `"blois_2023"` are specific to the
Blois forest: two forests computed with different sets must not be
compared without reading `a6_jeu`.

## See also

[`microclimat_pente()`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md),
[`indicateur_b6_refuge_microclimatique()`](https://pobsteta.github.io/nemeton/reference/indicateur_b6_refuge_microclimatique.md),
[`indicateur_a4_tamponnement()`](https://pobsteta.github.io/nemeton/reference/indicateur_a4_tamponnement.md)

## Examples

``` r
r <- terra::rast(nrows = 2, ncols = 2, xmin = 0, xmax = 20, ymin = 0,
                 ymax = 20, crs = "EPSG:2154")
m <- c(r, r, r)
names(m) <- c("Hmax", "PAI", "VCI")
terra::values(m) <- cbind(c(30, 30, 2.6, 2.6), c(5, 5, 0.04, 0.04),
                          c(0.85, 0.85, 0, 0))
units <- sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_polygon(list(
  rbind(c(0, 0), c(20, 0), c(20, 20), c(0, 20), c(0, 0)))), crs = 2154))
indicateur_a6_pouvoir_tampon(units, pente = m)$A6
#> [1] 0.0368
```
