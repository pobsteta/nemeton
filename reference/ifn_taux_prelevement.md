# Reference harvest rate, with a SER -\> GRECO -\> national fallback

Returns one harvest rate per requested species, in **m3/ha/year**,
walking the mesh down until the cell rests on enough plots and reporting
the level actually used. This is the rate
[`volume_mobilisable`](https://pobsteta.github.io/nemeton/reference/volume_mobilisable.md)
consumes.

## Usage

``` r
ifn_taux_prelevement(espar, ser = NULL, min_plac = 30,
  mesure = c("maille", "present"))
```

## Arguments

- espar:

  IFN species code(s), character.

- ser:

  SER code, a single string. `NULL` starts at the national level.

- min_plac:

  Minimum plots carrying the species for a level to qualify. Default
  `30`.

- mesure:

  `"maille"` (default) returns the rate per hectare of forest in the
  mesh — the figure whose national sum matches published harvest.
  `"present"` returns the removal per hectare of the plots where the
  species was **felled** (not where it is present), which is much higher
  (10 to 24 m3/ha/year for the main species): do not apply it to a whole
  stand. For a unit carrying a single species, see
  `taux_mode = "domaine"` in
  [`volume_mobilisable`](https://pobsteta.github.io/nemeton/reference/volume_mobilisable.md).

## Value

A data.frame with one row per `espar`: `espar`, `libelle_essence`,
`taux_m3_ha_an`, `niveau_utilise`, `n_plac_presence`, `ser`, `greco`.

## Lifecycle

Stable: covered by the 1.0 API contract (spec 057).

## See also

[`ifn_prelevement_essence_ser`](https://pobsteta.github.io/nemeton/reference/ifn_prelevement_essence_ser.md),
[`volume_mobilisable`](https://pobsteta.github.io/nemeton/reference/volume_mobilisable.md).

## Examples

``` r
if (FALSE) { # \dontrun{
ifn_taux_prelevement(c("62", "09"), ser = "C20")
} # }
```
