# Draw the plan of a LiDAR calibration campaign

Draws plots of `rayon_m` metres (15 m by default) in every stratum
"stand type x height class" built from two rasters supplied by the
caller: a categorical raster of stand types (for instance the
`typopeuplement` map, when it exists) and a height raster (canopy height
model or dominant height). The result goes as is to
[`creer_projet_inventaire_video`](https://pobsteta.github.io/nemeton/reference/creer_projet_inventaire_video.md)
with `objet = "calibration_lidar"`.

## Usage

``` r
plan_calibration_lidar(
  zone,
  raster_type,
  raster_hauteur,
  bornes_hauteur_m = 15,
  n_par_strate = 10L,
  rayon_m = 15,
  raster_h_pot = NULL,
  seed = 42L
)
```

## Arguments

- zone:

  sf polygon of the study area (any CRS; the result is in the CRS of
  `zone`).

- raster_type:

  `SpatRaster`, categorical (factor or integer codes): the stand type.
  Must have a projected CRS.

- raster_hauteur:

  `SpatRaster` of heights in metres (canopy height model or dominant
  height). Resampled (bilinear) on `raster_type` when the grids differ.

- bornes_hauteur_m:

  Numeric vector of increasing class bounds in metres. `c(15)` gives the
  classes `"<15"` and `">=15"`. Default `15`, provisional.

- n_par_strate:

  Integer, plots drawn in each stratum. Default `10`, provisional.

- rayon_m:

  Numeric, plot radius in metres. Default 15.

- raster_h_pot:

  Optional `SpatRaster` of potential height (m), read at each plot
  centre to fill `h_pot_m`.

- seed:

  Integer random seed, applied locally (the global random state of the
  session is restored on exit). `NULL` draws unseeded. Default 42.

## Value

An sf POINT, in the CRS of `zone`, with columns `plot_id`,
`type_peuplement`, `classe_hauteur`, `strate`, `objet` (always
`"calibration_lidar"`), `h_pot_m` (`NA` when `raster_h_pot` is not
given), `type` (Base), `visit_order`, `ip` and `wgt`. Attributes:
`"method"` (draw method of
[`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)),
`"strates"` (data.frame of strata with candidates, asked and drawn) and
`"defauts_provisoires"`. To build the project:
`creer_projet_inventaire_video(plan, objet = "calibration_lidar", h_pot_m = stats::setNames(plan$h_pot_m, plan$plot_id))`.

## Details

[`create_sampling_plan`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
is reused for the draw itself, once per stratum: its own strata (height
quartiles, BD Foret `tfv`) cannot express fixed height classes crossed
with an arbitrary type raster, so each stratum is handed to it as a zone
(the cells of the stratum inside `zone`) with `n_base = n_par_strate`.
Each stratum is thus an independent draw: `ip` and `wgt` are those of
the stratum and are valid for a stratified estimate. Plot centres lie in
the pixels of their stratum; the candidate grid step is `2 * rayon_m`,
so that plots of one stratum do not overlap. The balanced draw needs the
BalancedSampling package; without it
[`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
falls back to a plain spatial random draw.

A stratum whose candidate points do not allow `n_par_strate` plots is
reported by a warning naming the stratum, the plots asked and the plots
drawn; it is never filled silently.

**Provisional defaults.** `bornes_hauteur_m = 15` comes from the GSM
Alpes du Nord key (potential height under 15 m gives type CH,
`typopeuplement` ADR 0008); it is a threshold on potential height
applied here to a canopy height, and the GSM gives no other height
class. `n_par_strate = 10` has no published source (ADR 0010 gives no
effort). Both are provisional and meant to be settled by the user. The
result carries them in the `"defauts_provisoires"` attribute.

## Lifecycle

Experimental.

## See also

[`create_sampling_plan`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md),
[`creer_projet_inventaire_video`](https://pobsteta.github.io/nemeton/reference/creer_projet_inventaire_video.md)

## Examples

``` r
if (FALSE) { # \dontrun{
plan <- plan_calibration_lidar(zone, raster_type = types, raster_hauteur = mnh,
                               bornes_hauteur_m = c(15, 25), n_par_strate = 8)
} # }
```
