# Capital rotation time by block of UGF (spec 076, lot 3)

Groups UGF into **blocks** (UGF sharing the same hazards) and returns
the capital rotation time of each block, from the per-UGF results of
[`temps_rotation_capital()`](https://pobsteta.github.io/nemeton/reference/temps_rotation_capital.md).
Nothing is recomputed: neither
[`temps_rotation_capital()`](https://pobsteta.github.io/nemeton/reference/temps_rotation_capital.md)
nor
[`simulation_rotation()`](https://pobsteta.github.io/nemeton/reference/simulation_rotation.md)
change.

## Usage

``` r
temps_rotation_blocs(ugf, rotations)
```

## Arguments

- ugf:

  Data frame, one row per UGF. Expected columns: `id_ugf` (optional, row
  number otherwise), `essence` (main species), `type_peuplement` (stand
  type), `carhab` (CarHab class, optional), `surface_ha` (area,
  weights).

- rotations:

  List of
  [`temps_rotation_capital()`](https://pobsteta.github.io/nemeton/reference/temps_rotation_capital.md)
  results, one per row of `ugf` and in the same order; or named by
  `id_ugf`. An element that is not a result (for example a `try-error`
  or `NULL`) counts as a failed UGF.

## Value

A list: `blocs` (one row per block: `cle_bloc` (neutral unique key,
language-free, links `rotation` to `blocs`), `bloc` (readable unique
label, CarHab origin shown), `essence`, `type`, `type_source` ("type",
"carhab" or "inconnu"), `remarque`, `n_ugf`, `surface_ha`, `ugf`) and
`rotation` (one row per block and time: `cle_bloc`, `bloc`, `temps`,
`bas`, `central`, `haut`, `n_comptees`, `n_ugf`, `surface_couverte_ha`,
`surface_ha`, `statut`, `raison`).

## Details

**Block** = same main species **and** same stand type (a cross, not one
or the other). When the stand type is missing (`NA` or empty), the UGF
takes its **CarHab class** instead, and the output says so
(`type_source = "carhab"`). Without type nor CarHab the block is
"species, unknown type" (`type_source = "inconnu"`). A missing species
gives separate "unknown species" blocks, crossed by type like the
others. This function does not read CarHab: the class comes as a column
of `ugf`.

**Aggregation: area-weighted mean of the times** (as the regret in
EUR/ha, D113), for each of the six times (`vol_brut`, `vol_net_fond`,
`vol_net_risque`, `val_reference`, `val_mesure`, `val_net`) and each
bound. **Limit**: a block mixing a 20-year and an 80-year time gives 50,
not the time of its summed capital. The ratio of sums (capital / flow)
needs data the per-UGF results do not hold. A UGF whose time is `NA`,
failed or without positive surface does not enter the mean; the block
gives the number of UGF counted over the total and the covered surface.
The `raison` lists `ugf_exclues` and the union of the
`indicatif_raisons` of the counted UGF. The status is `indicatif` when
any UGF is, or when one was left out. A named `rotations` must match
`id_ugf` exactly (error `nemeton_vr_rotation_blocs`); unnamed, it is
paired by position.
