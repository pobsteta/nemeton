# Compare a stand with the same stand left to grow freely

Sets what a stand gained in standing volume between two inventories
against what it would have gained **in free growth** (no felling at
all), taken as the IFN biological volume production of its
sylvoecoregion
([`ifn_production_reference()`](https://pobsteta.github.io/nemeton/reference/ifn_production_reference.md),
`attribut = "pv"`, `groupe = "tous"`, mean of the 5 most recent
campaigns, same SER / GRECO / national cascade and same `min_plac`). One
row per stand (UGF).

**This is a comparison, not a proof.** The gap
(`observed change - free growth`, negative when the stand stored less
than the reference) mixes fellings, mortality, hazards, differences of
site and of measurement; it does not separate them.

**The reference is gross**, hence an **upper bound** of free growth:
natural mortality is not removed from the IFN production, and the
package bundles no mortality per sylvoecoregion in m3/ha/yr.

Only the whole stand (`"tous"`) is compared: the broadleaf and conifer
rows of
[`ifn_production_ser()`](https://pobsteta.github.io/nemeton/reference/ifn_production_ser.md)
are contributions per hectare of the whole forest, not stand figures.
The IFN reference is not a group of control plots, so no minimum of 10
plots applies here. Its campaigns are not aligned on `date_t0` /
`date_t1`: read `campagnes`.

## Usage

``` r
ecart_croissance_libre(
  volume_t0,
  volume_t1,
  date_t0,
  date_t1,
  ser,
  prelevements = NA_real_,
  surface_ha = NULL,
  id_ugf = NULL
)
```

## Arguments

- volume_t0, volume_t1:

  Standing volume at the two inventories, m3/ha, or m3 when `surface_ha`
  is given. Numeric, one value per stand. Both inventories must be
  comparable (same method, same volume equations).

- date_t0, date_t1:

  Inventory dates (`Date` or `"YYYY-MM-DD"`).

- ser:

  SER code of each stand (e.g. `"C20"`); `NA` when unknown.

- prelevements:

  Volume harvested between the two dates (total over the period, not per
  year), same unit as the volumes. `NA` (default) means **unknown**,
  which is not `0` (nothing harvested).

- surface_ha:

  `NULL` (default) when volumes are in m3/ha, else the area of each
  stand, which divides the volumes and the harvest.

- id_ugf:

  Stand identifiers. Default: `seq_along`.

  Arguments of length 1 are recycled to the number of stands.

## Value

A data.frame, one row per stand: `id_ugf`, `ser`, `date_t0`, `date_t1`,
`duree_ans` (days / 365.25), `variation_m3_ha_an` (observed change),
`prelevements_m3_ha_an`, `croissance_observee_m3_ha_an` (change +
harvest, `NA` when the harvest is unknown), `croissance_libre_m3_ha_an`
with `croissance_libre_bas` / `_haut` (+/- 1.96 sqrt(mse)),
`reference_type` (always `"brute"`), `niveau_utilise`, `nature`,
`campagnes`, `ecart_m3_ha_an` (observed change - free growth) with
`ecart_bas` / `ecart_haut` (uncertainty of the **reference only**, not
of the stand inventories), `statut` and `message` (French or English,
see
[`nemeton_set_language()`](https://pobsteta.github.io/nemeton/reference/nemeton_set_language.md)).

`statut`, first that applies:

- `"donnees_manquantes"`: a volume, a date or a needed area is missing
  (or the area is 0);

- `"periode_trop_courte"`: `date_t1` is before the first anniversary of
  `date_t0` (less than one growing season can be read); observed rates
  and gap are `NA`;

- `"ser_inconnue"`: `ser` is `NA` or not a code of the IFN production
  table; the reference falls back to the GRECO or the national figure;

- `"indicatif"`: synthetic reference, or GRECO / national fallback;

- `"ok"`.

## Lifecycle

Experimental.

## See also

[`ifn_production_reference()`](https://pobsteta.github.io/nemeton/reference/ifn_production_reference.md),
[`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md).

## Examples

``` r
ecart_croissance_libre(volume_t0 = 180, volume_t1 = 200,
                       date_t0 = "2019-03-01", date_t1 = "2024-03-01",
                       ser = "C20", prelevements = 30)
#>   id_ugf ser    date_t0    date_t1 duree_ans variation_m3_ha_an
#> 1      1 C20 2019-03-01 2024-03-01  5.002053           3.998358
#>   prelevements_m3_ha_an croissance_observee_m3_ha_an croissance_libre_m3_ha_an
#> 1              5.997537                     9.995895                   4.31938
#>   croissance_libre_bas croissance_libre_haut reference_type niveau_utilise
#> 1             4.195411              4.443349          brute            ser
#>        nature                campagnes ecart_m3_ha_an  ecart_bas ecart_haut
#> 1 fay_herriot 2020,2021,2022,2023,2024      -0.321022 -0.4449914 -0.1970527
#>   statut
#> 1     ok
#>                                                                                                                                                  message
#> 1 Stand compared with free growth in its sylvoecoregion. Gross reference (mortality not removed): upper bound of free growth. A comparison, not a proof.
```
