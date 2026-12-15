# Mobilisable timber volume for road-network sizing

Turns the P1 standing-volume indicator into the volume column expected
by the `foretaccess` road-network engines, applying a harvest rate over
a planning horizon and converting to the unit the downstream consumer
needs.

No volume is computed here:
[`indicateur_p1_volume`](https://pobsteta.github.io/nemeton/reference/indicateur_p1_volume.md)
remains the single owner of the IFN tarif. This function only converts
and weights.

## Usage

``` r
volume_mobilisable(units, volume_col = "P1", unite = c("m3_total", "m3_ha"),
  taux_prelevement = NULL, horizon_ans = NULL, espar_field = "espar",
  ser = NULL, min_plac = 30, na_policy = c("na", "zero", "error"),
  p1_max_plausible = 800, column_name = "volume_mobilisable",
  taux_mode = c("essence", "domaine"))
```

## Arguments

- units:

  An `sf` object carrying the P1 column.

- volume_col:

  Name of the standing-volume column, in m3/ha, as produced by
  [`indicateur_p1_volume`](https://pobsteta.github.io/nemeton/reference/indicateur_p1_volume.md).
  Default `"P1"`.

- unite:

  Output unit: `"m3_total"` (default, for `calculer_flux()`) or
  `"m3_ha"` (for `reseau_desserte()` / `optimiser_reseau()`).

- taux_prelevement:

  Harvest rate in m3/ha/year: a single number applied to every unit, or
  a numeric vector of `nrow(units)`. `NULL` (default) resolves it per
  unit from the IFN table via
  [`ifn_taux_prelevement`](https://pobsteta.github.io/nemeton/reference/ifn_taux_prelevement.md),
  which then requires `espar_field`.

- espar_field:

  Name of the species column, used only when `taux_prelevement` is
  `NULL`. Any of the project's nomenclatures is accepted — IFN `espar`,
  four-letter P1 code, snake-case tolerance code or Latin name — and
  resolved by
  [`resoudre_espar`](https://pobsteta.github.io/nemeton/reference/resoudre_espar.md).

- ser:

  SER code for the units, a single string, used only when
  `taux_prelevement` is `NULL`. `NULL` falls back to national rates.

- min_plac:

  Minimum plots for an IFN mesh level to qualify, passed to
  [`ifn_taux_prelevement`](https://pobsteta.github.io/nemeton/reference/ifn_taux_prelevement.md).
  With `taux_mode = "domaine"`, the plots summed over the campaigns of
  the direct estimates, passed to
  [`ifn_production_reference`](https://pobsteta.github.io/nemeton/reference/ifn_production_reference.md).

- horizon_ans:

  Planning horizon in years. Required whenever `taux_prelevement` is
  supplied.

- na_policy:

  What to do with units whose volume is `NA` — typically the NDP 0 case,
  where P1 has neither field inventory nor CHM. `"na"` (default)
  propagates `NA` and warns; `"zero"` maps them to 0 (**paints an
  uninventoried parcel as "nothing to haul"**); `"error"` aborts.

- p1_max_plausible:

  Numeric (m3/ha) or `NULL`. Standing-volume ceiling above which the
  input P1 is almost certainly not a per-hectare volume — a wrong unit
  upstream, or an over-estimated synthetic inventory. Units over it
  trigger a `cli_warn` (never an abort: a very capitalised stand can
  genuinely approach it), so the silent-wrong-unit failure surfaces
  before the road typing runs on bad flux. Default `800`, the P1
  normalisation ceiling; `NULL` disables the check. Typical French
  standing volume is 100-400 m3/ha (see
  [`indicateur_p1_volume`](https://pobsteta.github.io/nemeton/reference/indicateur_p1_volume.md)).

- column_name:

  Name of the added column. Default `"volume_mobilisable"`.

- taux_mode:

  `"essence"` (default) or `"domaine"`, see the section "Rate mode".
  Only used when `taux_prelevement` is `NULL`. Appended last so that the
  existing signature is unchanged.

## Value

`units` with the `column_name` column added.

## Choosing `unite`

The two `foretaccess` consumers of `volume_champ` expect **opposite**
semantics, and neither raises an error on the wrong one:

- `calculer_flux()` splits the parcel volume across its source points
  and accumulates it down the network — it expects a **total in m3**
  (`unite = "m3_total"`);

- `reseau_desserte()` / `optimiser_reseau()` rasterise the column onto
  the grid, one value per cell — they expect a **density in m3/ha**
  (`unite = "m3_ha"`). A total there would be counted once per cell,
  mechanically over-weighting large parcels.

## Harvest rate

`taux_prelevement` is a **yearly flux** in m3/ha/year, not a fraction,
so `horizon_ans` is required with it: `volume = taux x horizon_ans`,
capped by the standing volume P1 (which also carries the `NA` of an
uninventoried parcel). Before 0.208.0 the rate was multiplied by P1 as
well, mixing a stock and a flux. A harvest rate describes what **has
been** removed, not what **should** be; sizing a road network on it
assumes management carries on unchanged.

`taux_prelevement = NULL` resolves the rate from the IFN species x
sylvoecoregion table
([`ifn_taux_prelevement`](https://pobsteta.github.io/nemeton/reference/ifn_taux_prelevement.md)),
which requires `espar_field` on `units` — the IFN species code. The
level actually used (SER, GRECO or national) is reported through the
`niveau_prelevement` attribute of the returned object, never silently.

## Rate mode (`taux_mode`)

The species table rate is the removal of the species **per hectare of
the whole forest of the mesh, all species together** (see
[`ifn_prelevement_essence_ser`](https://pobsteta.github.io/nemeton/reference/ifn_prelevement_essence_ser.md)).
It is therefore a *share* of the mean removal. Two modes, chosen with
`taux_mode`:

- `"essence"` (default, unchanged): one rate per species. Use it for
  units described **species by species, whose volumes add up** (the
  shares then sum to the domain removal).

- `"domaine"`: the mean removal of the domain,
  `ifn_production_reference(ser, "prel_vidange", "tous", n_campagnes = 10)`
  (about 3.3 m3/ha/year nationally), with the same SER -\> GRECO -\>
  national fallback. Use it for units carrying **a single species or a
  generic label** (BD Foret "Feuillus", "Coniferes", "Mixte",
  `BROADLEAF_GENUS`, `CONIFER_GENUS`): applying a species share to a
  whole single-species unit under-estimates it by about one order of
  magnitude (1 ha of beech over 10 years: about 2.5 m3 in `"essence"`
  mode, about 33 m3 in `"domaine"` mode). No species column is needed;
  the species is not used. The mean is taken over the ten most recent
  campaigns (2015-2024, the mean of the campaigns 2015 onwards, as in
  the brief that motivated the mode), not the five of
  [`ifn_production_reference`](https://pobsteta.github.io/nemeton/reference/ifn_production_reference.md):
  the series jumps in 2015, so five campaigns give 3.47 against 3.30
  m3/ha/year nationally. `min_plac` counts here the plots summed over
  the campaigns of the direct estimates of
  [`ifn_production_reference`](https://pobsteta.github.io/nemeton/reference/ifn_production_reference.md)
  (a SER or GRECO level below it is skipped).

Both modes report the level reached in the `niveau_prelevement`
attribute. `taux_mode` is ignored when `taux_prelevement` is supplied.

## Lifecycle

Stable: covered by the 1.0 API contract (spec 057).

## See also

[`indicateur_p1_volume`](https://pobsteta.github.io/nemeton/reference/indicateur_p1_volume.md)
for the volume itself.

## Examples

``` r
if (FALSE) { # \dontrun{
units <- indicateur_p1_volume(units)

# For calculer_flux(): a total in m3 over a 10-year horizon.
units <- volume_mobilisable(units, taux_prelevement = 4, horizon_ans = 10)

# For reseau_desserte(): the same rate as a density.
units <- volume_mobilisable(units, unite = "m3_ha",
                            taux_prelevement = 4, horizon_ans = 10)
} # }
```
