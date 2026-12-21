# B6: Microclimatic refuge, area of cool patches of a minimal size

Share (0-1) of the valid surface of each unit lying in continuous
patches of the class *plus frais* of
[`microclimat_pente()`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)
whose total area reaches a minimum. The area in ha is kept in
`b6_surface_ha`. **Larger is better** (see
[`normalize_indicator()`](https://pobsteta.github.io/nemeton/reference/normalize_indicator.md)).
Patches are found on the whole raster supplied, so a patch crossing the
limit between two units is one patch; each unit counts the part of it
inside the unit. Source-conditional: without the raster, B6 is `NA` with
its status.

## Usage

``` r
indicateur_b6_refuge_microclimatique(
  units,
  layers = NULL,
  pente = NULL,
  coefs = microclimat_coefs(),
  surface_min_ha = 0.5,
  directions = 8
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

- surface_min_ha:

  Numeric. Minimum area (ha) of a patch to count as a refuge. Default
  0.5. **Provisional**: no published convention for the minimum size of
  a microclimatic refuge was found; 0.5 ha is the minimum area of the
  FAO definition of a forest (FAO, Global Forest Resources Assessment),
  used here by analogy only. To be set with a forester.

- directions:

  `8` (default, cells touching by a corner are in the same patch) or `4`
  (edges only). Provisional, same remark.

## Value

`units` with

- B6:

  share (0-1) of the valid surface of the unit inside refuge patches
  (rounded to 4 decimals); 0 when the unit has valid cells but no
  refuge. Normalised as share x 100.

- b6_surface_ha:

  area (ha) of the unit inside refuge patches.

- b6_status:

  `calculated`, `skipped_no_pente` or `skipped_no_coverage`.

- b6_surface_min_ha, b6_directions:

  the parameters used.

- b6_jeu:

  name of the coefficient set (traceability); also the attribute
  `microclimat_jeu`.

## Lifecycle

Experimental. B6 is a share, so units of different sizes are comparable;
`b6_surface_ha` gives the absolute area.

## See also

[`microclimat_pente()`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md),
[`indicateur_a6_pouvoir_tampon()`](https://pobsteta.github.io/nemeton/reference/indicateur_a6_pouvoir_tampon.md)

## Examples

``` r
r <- terra::rast(nrows = 4, ncols = 4, xmin = 0, xmax = 400, ymin = 0,
                 ymax = 400, crs = "EPSG:2154")
m <- c(r, r, r)
names(m) <- c("Hmax", "PAI", "VCI")
terra::values(m) <- cbind(rep(30, 16), rep(5, 16), rep(0.85, 16))
units <- sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_polygon(list(
  rbind(c(0, 0), c(400, 0), c(400, 400), c(0, 400), c(0, 0)))), crs = 2154))
indicateur_b6_refuge_microclimatique(units, pente = m, surface_min_ha = 1)$B6
#> [1] 1
```
