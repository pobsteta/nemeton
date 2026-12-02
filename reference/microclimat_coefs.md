# Coefficient set of the forest microclimate slope model

Returns a named set of coefficients for the structure model of Gril et
al. (2023), which predicts the slope of the relation between the air
temperature under the canopy and the temperature outside the forest:
\$\$\log(slope) = b_0 + b_1 \log(H\_{max}) + b_2 PAI + b_3 VCI\$\$ A
slope below 1 means the canopy buffers (cooler than outside in hot
weather); above 1 the site amplifies (hotter). The model gives the
direction and the strength of the effect, not a temperature.

## Usage

``` r
microclimat_coefs(jeu = "blois_2023")
```

## Arguments

- jeu:

  Character, name of the set. Only `"blois_2023"` exists.

## Value

A named list: `jeu`; `modeles`, with `complet` (Hmax, PAI, VCI) and
`hmax_seul`, each holding named `coefficients` (`constante`, `log_hmax`,
and for the full model `pai`, `vci`), `r2` and `sigma` (residual
standard deviation on log(slope)); `seuil_classe` (0.069); `plage`
(calibration range of `hmax`, `pai`, `vci`, `pente` and `log_pente`, the
latter being the range observed by the authors, -0.38 to +0.36);
`hmax_plancher` (metres, lower bound of Hmax before the logarithm;
**provisional**, 1 m is a choice of this package, flagged by
`hmax_plancher_provisoire`); `classes`; `provenance`; `citation`;
`licence`.

## Details

The set `"blois_2023"` was recomputed from the data deposited by the
authors (53 plots of the Blois forest, metrics within 5 m, natural
logarithm); it reproduces the table of the authors' script (0.39, -0.07,
-0.04, -0.20, R2 = 0.911). **These coefficients are specific to the
Blois forest** (lowland oak stand, leaf-on season, very dense LiDAR,
sensors at 1 m). They are a default to be displayed as such until a
local calibration exists; the class threshold depends on them too.

No part of the authors' data is embedded in the package, only the
coefficients, which are cited here.

## Lifecycle

Experimental.

## References

Gril E., Laslier M., Gallet-Moron E., Durrieu S., Spicher F., Le Roux
V., Brasseur B., Haesen S., Van Meerbeek K., Decocq G., Marrec R.,
Lenoir J. (2023) Using airborne LiDAR to map forest microclimate
temperature buffering or amplification. Remote Sensing of Environment
298, 113820.
[doi:10.1016/j.rse.2023.113820](https://doi.org/10.1016/j.rse.2023.113820)

Gril E., Spicher F., Greiser C., Ashcroft M. B., Pincebourde S., Durrieu
S., Nicolas M., Richard B., Decocq G., Marrec R., Lenoir J. (2023) Slope
and equilibrium: a parsimonious and flexible approach to model
microclimate. Methods in Ecology and Evolution 14(3), 885-897.
[doi:10.1111/2041-210X.14048](https://doi.org/10.1111/2041-210X.14048)

## See also

[`microclimat_pente`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md),
[`microclimat_scenario`](https://pobsteta.github.io/nemeton/reference/microclimat_scenario.md)

## Examples

``` r
cf <- microclimat_coefs()
cf$seuil_classe
#> [1] 0.069
cf$modeles$complet$coefficients
#> constante  log_hmax       pai       vci 
#>   0.39287  -0.07405  -0.04435  -0.19524 
```
