# Structure metrics (Hmax, PAI, VCI) for the forest microclimate model

Computes, from a classified LiDAR point cloud, the three canopy
structure metrics that
[`microclimat_pente`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)
reads: `Hmax`, `PAI` and `VCI`, on a grid of `res` metres (10 m by
default, the pixel of the authors of the model). It is a heavy
computation: run it outside an interactive session, write the result
with `sortie`, and recompute slope, classes and scenarios from the
raster.

## Usage

``` r
metrics_microclimat(
  las_dir,
  emprise,
  res = 10,
  k = 0.5,
  coefs = microclimat_coefs(),
  normaliser = TRUE,
  classes = 2:5,
  epsg = 2154,
  sortie = NULL,
  buffer = 30
)
```

## Arguments

- las_dir:

  Directory of `.las`/`.laz` tiles, a `LAScatalog` or a `LAS` object
  (classified).

- emprise:

  Area of work: sf or `SpatVector` (any CRS), a `SpatRaster`, a
  `SpatExtent`, or numeric `c(xmin, ymin, xmax, ymax)` in the CRS
  `EPSG:epsg`. It is snapped outward to multiples of `res`.

- res:

  Pixel size in metres (default 10).

- k:

  Extinction coefficient of
  [`lidR::LAD()`](https://rdrr.io/pkg/lidR/man/nstdmetrics.html).
  Default 0.5, the lidR default; **provisional**.

- coefs:

  Coefficient set (see
  [`microclimat_coefs`](https://pobsteta.github.io/nemeton/reference/microclimat_coefs.md));
  only `hmax_plancher` is used here.

- normaliser:

  Logical. `TRUE` (default): turn altitudes into heights above a TIN of
  the ground returns. `FALSE`: `Z` is already a height above ground.

- classes:

  Integer classification codes kept (default `2:5`: ground and
  vegetation of the LiDAR HD).

- epsg:

  EPSG code of the output (default 2154).

- sortie:

  Optional path of a GeoTIFF to write. Written as a cloud optimised
  GeoTIFF (COG) when the GDAL driver exists, else as a tiled, compressed
  GeoTIFF (with a warning of class `nemeton_microclimat_sans_cog`).

- buffer:

  Tile buffer in metres for the normalisation of a directory or a
  catalog (default 30).

## Value

A `SpatRaster` with three layers named `Hmax`, `PAI` and `VCI`, readable
as is by
[`microclimat_pente`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md),
with the attribute `n_pixels_lad_inf`. When `sortie` is given, the path
and the format written are in the attributes `sortie` and
`format_sortie`.

## Details

Per pixel, on heights above ground (points of negative height dropped):

- `Hmax`: maximum height of the pixel (m);

- `PAI`: sum of the vertical profile of leaf area density,
  [`lidR::LAD()`](https://rdrr.io/pkg/lidR/man/nstdmetrics.html) in 1 m
  slices from 1.5 m (`z0`) to 40.5 m above ground, with the extinction
  coefficient `k`;

- `VCI`: [`lidR::VCI()`](https://rdrr.io/pkg/lidR/man/nstdmetrics.html)
  on the same slices as the PAI (1 m, from 1.5 m to 40.5 m): returns
  below 1.5 m (ground included) are left out of the VCI profile and
  heights are counted from 1.5 m;

- a pixel with returns but none at 1.5 m or above has `PAI = 0`,
  `VCI = 0` and `Hmax` set to `coefs$hmax_plancher` (the floor of the
  coefficient set, provisional there too); a pixel with no return at all
  is `NA`.

Points above 40.5 m are left out of the profile and of the VCI, not of
`Hmax`. Slices where
[`lidR::LAD()`](https://rdrr.io/pkg/lidR/man/nstdmetrics.html) is not
finite (Inf or NaN) are left out of the PAI sum, with a warning of class
`nemeton_microclimat_lad_inf`; the number of pixels concerned is in the
attribute `n_pixels_lad_inf`. The slices are the reading of the brief
(decided by the project owner on 2026-12-02); the authors published the
metrics, not their lidR code.

**Provisional:** `k` is the lidR default (0.5). The authors did not
publish the value they used and the PAI depends on it directly; to be
confirmed with them. The LiDAR HD of IGN is much less dense than the
flight used to calibrate the model: PAI and VCI may differ, and Hmax may
be underestimated under a thick understorey.

The cloud is read by tiles through a `LAScatalog` with a buffer, so the
normalisation (TIN of the ground returns, class 2) is right at tile
edges and nothing is loaded whole in memory. Parallelism follows the
future plan set by the caller (lidR catalog processing). The package
lidR (Suggests) is required.

## Lifecycle

Experimental.

## References

Gril E. et al. (2023) Using airborne LiDAR to map forest microclimate
temperature buffering or amplification. Remote Sensing of Environment
298, 113820.
[doi:10.1016/j.rse.2023.113820](https://doi.org/10.1016/j.rse.2023.113820)

## See also

[`microclimat_pente`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md),
[`microclimat_coefs`](https://pobsteta.github.io/nemeton/reference/microclimat_coefs.md)

## Examples

``` r
if (FALSE) { # \dontrun{
m <- metrics_microclimat("lidar_hd/", c(900000, 6500000, 901000, 6501000),
                         sortie = "metriques.tif")
microclimat_pente(m)
} # }
```
