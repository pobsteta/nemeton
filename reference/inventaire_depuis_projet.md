# Inventory table of the "Value & risk" tab, from a project's plots

Converts the plot inventory of a project (layers `placettes` and
`arbres`, or `placette` and `arbre`, video inventory merged included)
into the inventory table of spec 076 section 7, one row per tree
(`mode = "plein"`) or per plot, species and 5 cm class
(`mode = "echantillon"`). Nothing is invented: a plot without surface, a
tree without species or diameter, a stand without surface are reported,
never guessed. The function reads the layers only; it never reads the
application database or `sommieR`, and writes nothing.

## Usage

``` r
inventaire_depuis_projet(
  projet,
  ugf = NULL,
  mode = c("echantillon", "plein"),
  tarif = NULL,
  surface_placette_m2 = NULL,
  essences = NULL,
  ecart_max_jours = 180,
  campagne_t0 = NULL,
  campagne_t1 = NULL
)
```

## Arguments

- projet:

  Path of a GeoPackage, or a list with data frames `placettes` and
  `arbres` (singular names accepted).

- ugf:

  `NULL` (default) or a data frame with `id_ugf` and `surface_ugf_ha`
  (\> 0); missing UGF are read from layer `ugf` of the project
  (`surface_m2 / 10000`).

- mode:

  `"echantillon"` (default, the plots are a sample) or `"plein"` (every
  tree of the UGF is in the layer).

- tarif:

  Function `(essence, diametre_cm, h_m)` returning the volume in m3 per
  tree (e.g.
  [`tarif_schaeffer_ifn`](https://pobsteta.github.io/nemeton/reference/tarif_schaeffer_ifn.md));
  used only when the tree layer has no `volume_m3`, which always wins.
  `NA` volumes from the tariff are kept as `NA`.

- surface_placette_m2:

  Surface (m2) for plots that have none; `NULL` (default) sets them
  aside.

- essences:

  Named character vector `c(code_projet = "CODE")` overriding the
  default correspondence (section Species codes).

- ecart_max_jours:

  Gap (days) between two inventories. Default 180.

- campagne_t0, campagne_t1:

  `NULL` (default) or the campaign to use as `t0` / `t1`: its number or
  its `date_inventaire` (`Date` or ISO string), as listed in `campagnes`
  of the result. Default: `t1` is the latest campaign and `t0` the one
  just before the chosen `t1`. An unknown campaign stops with
  `nemeton_vr_campagne_inconnue` (the message lists the available ones);
  a `t0` not earlier than `t1` stops with `nemeton_vr_campagne_ordre`.
  Both are of class `nemeton_vr_inventaire`.

## Value

A list: `t0` and `t1` (data frames with the columns of section 7 plus
`dg_mesure_cm`, `t0` `NULL` without an earlier inventory), `dates`
(`t0`, `t1`), `campagnes` (all inventories found) and `ecartes` (data
frame `type`, `id`, `motif` of what was set aside) and `a_verifier` (for
`t0` and `t1`: `n_arbres`, `volume_m3`, `part_volume` of the trees with
`etat_detection = "a_verifier"`, which are counted). A project without
inventory gives an empty `t1` and the warning
`nemeton_vr_inventaire_vide`.

## Video inventory and project layers (real schema)

- Trees with `etat_detection = "faux_positif"` are set aside (reason
  `faux_positif`); `a_verifier` trees are kept.

- Trees of the `perches` sub-plot (`sous_placette`) are related to the
  surface of that sub-plot, `pi * rayon_perches_m^2`, never to the main
  plot's; without `rayon_perches_m` they are set aside
  (`perches_sans_surface`). They keep the plot's `id_placette`.

- Plots with `objet = "calibration_lidar"` are not part of the sampling
  plan: set aside (`calibration_lidar`).

- GRTS design: `stratum` gives `strate`; `wgt` is **ignored** (its unit
  is not sourced), the weights stay equal (self-weighting) unless a
  `poids` column exists.

- UGF of a plot: column `id_ugf` / `ug_id` if present, else spatial join
  of the plot centre on layer `ugf` of the GeoPackage; the UGF surface
  is `ugf$surface_ugf_ha` or else `surface_m2 / 10000` of that layer. A
  plot outside every UGF is set aside (`hors_ugf`).

- `date_visite` as a `POSIXct` is converted in the visit's own time zone
  (attribute `tzone`, else `Europe/Paris`).

`t0`: a second inventory of the same GeoPackage (another campaign by
`date_visite`) if there is one, otherwise `NULL` (the caller then
imports one). The error `nemeton_vr_inventaire_ambigu` is raised only
when dates cannot separate two campaigns for a plot that has trees
without their own `date_visite`. Layers `*_alternatives` are ignored.

## Species codes

The tree layer's real species `essence_arbre` (`chene_sessile`,
`hetre`...) is read first, else `espece`, which is a stand class. The
code is resolved by
[`resoudre_espar`](https://pobsteta.github.io/nemeton/reference/resoudre_espar.md)
(IFN code, four-letter code, Latin name or French label), then
translated to the four-letter code (`code_p1`) of
[`ifn_espar_correspondance`](https://pobsteta.github.io/nemeton/reference/ifn_espar_correspondance.md);
a known four-letter code passes unchanged. The stand classes of
[`list_species_classes`](https://pobsteta.github.io/nemeton/reference/list_species_classes.md)
(`essence_chenaie`...) are not species and have no correspondence. A
code without correspondence gives `NA` and the warning
`nemeton_vr_essence_sans_correspondance`; the row is kept with
`essence = NA`. `essences` overrides.

## Choice of `t0` and `t1` (by `date_visite`)

The visit dates of the plots are sorted; a gap larger than
`ecart_max_jours` days starts a new inventory (campaign). The date of an
inventory is the **last** visit date of its campaign. `t1` is the latest
campaign and `t0` the campaign just before it (`NULL` when there is only
one). A plot with no `date_visite` is set aside (reason `sans_date`).
When a `plot_id` is visited in two campaigns, its trees are attributed
by their own `date_visite` column; without it the call stops
(`nemeton_vr_inventaire_ambigu`).

## Column by column

See also the sections *Species codes* and *Video inventory and project
layers* for the real-schema rules (`essence_arbre`, `etat_detection`,
perches, `stratum`, UGF join).

- `id_ugf`: column `id_ugf` (or `ug_id`) of the plot layer, else the
  only `id_ugf` of `ugf` when it has one row.

- `surface_ugf_ha`: `ugf$surface_ugf_ha` (required, \> 0).

- `date_inventaire`: see above; `mode_inventaire`: the `mode` argument.

- `essence`: `espece` of the tree layer, translated by `essences` (named
  vector) when given. Trees without species are set aside
  (`sans_essence`).

- `diametre_cm` / `classe_diametre_cm`: `dbh_cm`; class = lower bound of
  the 5 cm class, bounds included. A tree without diameter (or \<= 0) is
  set aside (`sans_diametre`).

- `volume_m3`: column `volume_m3` of the tree layer if present, else
  `tarif(essence, diametre_cm, h_m)` (m3 per tree); with neither the
  call stops (`nemeton_vr_tarif_manquant`). No tariff is built in; see
  [`tarif_schaeffer_ifn`](https://pobsteta.github.io/nemeton/reference/tarif_schaeffer_ifn.md).
  In `"echantillon"` mode the volume is summed per plot, species and
  class.

- `surface_placette_m2`: column of the plot layer, else `pi * rayon_m^2`
  when the plot has a radius, else the `surface_placette_m2` argument;
  none: plot set aside (`sans_surface`, warning
  `nemeton_vr_placette_sans_surface`).

- `poids` (ha represented): column of the plot layer, else the UGF
  surface shared equally between its plots (self-weighting plan).

- `strate`: kept when present; `qualite`: in `"plein"` mode only.

Only living trees are kept (`statut` `"vivant"` or missing). Only the
main layers are read, never `*_alternatives`.

## Measured quadratic mean diameter

Column `dg_mesure_cm` of `t0`/`t1`: the quadratic mean diameter
`sqrt(mean(d^2))` (cm) of the measured stems of the row's group (plot x
species x 5 cm class x sub-plot kind), `NA` when no stem of the group
has a measured diameter. In `"plein"` mode it equals `diametre_cm`.
`diametre_cm` itself stays `NA` in `"echantillon"` mode and no existing
computation reads the new column.

## Vocation

When the `ugf` layer has a `vocation` column, or when a `ugs.json`
(columns `ug_id`, `vocation`; flat, or the
`{"schema_ug": 2, "ugs": ...}` envelope of nemetonshiny) sits next to
the GeoPackage (or `projet$ugs` for a list), the result gets a
`vocation` column, read by the balance for the required rate. Without
any vocation the column is absent and the rate is `NA`.

## Condition classes

Warnings: `nemeton_vr_placette_sans_ugf` (plots set aside; motive
`hors_ugf` with a `ugf` layer to join, `ugf_inconnue` otherwise),
`nemeton_vr_placettes_ugf_unique` (geographic plots with neither `ug_id`
nor `ugf` layer, attached to the only UGF given; the message gives their
number), `nemeton_vr_placette_sans_surface`, `nemeton_vr_arbre_ecarte`,
`nemeton_vr_essence_sans_correspondance`, `nemeton_vr_inventaire_vide`.
Errors (all also of class `nemeton_vr_inventaire`):
`nemeton_vr_surface_ugf_manquante`, `nemeton_vr_inventaire_projet_type`,
`nemeton_vr_inventaire_projet_introuvable`,
`nemeton_vr_inventaire_ambigu`, `nemeton_vr_tarif_manquant`,
`nemeton_vr_volume_invalide`, `nemeton_vr_campagne_inconnue`,
`nemeton_vr_campagne_ordre`. The classes are stable; messages are in
English and translated by the caller.

## Lifecycle

Experimental (spec 076, lot 1).

## Examples

``` r
projet <- list(
  placettes = data.frame(plot_id = c("P1", "P2"), id_ugf = "U1",
                         date_visite = "2024-05-10", surface_placette_m2 = 706.9),
  arbres = data.frame(plot_id = "P1", tree_id = "1", espece = "QUPE",
                      dbh_cm = 32, volume_m3 = 0.9))
inv <- inventaire_depuis_projet(projet, ugf = data.frame(id_ugf = "U1", surface_ugf_ha = 5))
inv$t1
#>   id_ugf surface_ugf_ha date_inventaire mode_inventaire essence diametre_cm
#> 1     U1              5      2024-05-10     echantillon    QUPE          NA
#>   classe_diametre_cm volume_m3 nb_tiges id_placette surface_placette_m2 poids
#> 1                 30       0.9        1          P1               706.9   2.5
#>   strate qualite dg_mesure_cm
#> 1   <NA>    <NA>           32
```
