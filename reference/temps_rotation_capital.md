# Capital rotation time, in volume and in value, gross and net of risk (spec 076, lot 3)

Years needed for the production to renew the capital:
`T = stock / flow`, the inverse of the operating rate. Every time is a
list `bas` / `central` / `haut` with a `raison` (`NA` when computed); a
time that cannot be computed is `NA` with its reason, never zero,
negative or infinite.

## Usage

``` r
temps_rotation_capital(
  ugf,
  production = NULL,
  accroissement_diametre = NULL,
  prod_ifn = NULL,
  mortalite = NULL,
  mercuriale = NULL,
  aleas_rotation = NULL,
  parametres = NULL,
  production_args = NULL
)
```

## Arguments

- ugf:

  One-row data frame in the style of P4 (`capital`, `gain_valeur`,
  `R1_norm` to `R4_norm`, optional `volume_m3_ha`, `capital_moyen`,
  `mode_delta`, `essence`, `ser`), or a
  [`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md)
  result.

- production:

  List `central`, `bas`, `haut` (m3/ha/yr) and `nature` (`mesuree` /
  `synthetique`; synthetic makes the status `indicatif`).

- accroissement_diametre:

  Increment table (see
  [`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md)).

- prod_ifn:

  Alternative to `production`: a one-row IFN production.

- mortalite:

  Output of
  [`ifn_mortalite()`](https://pobsteta.github.io/nemeton/reference/ifn_mortalite.md),
  or `NULL`.

- mercuriale:

  Prices by class and quality (`qualite`, optional `volume_m3`).

- aleas_rotation:

  Hazards withdrawn; `NULL` = the parameter file.

- parametres:

  As in
  [`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md).

- production_args:

  Optional list of arguments of
  [`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md)
  (`inventaire_t1`, `tarif_volume`, `deflateur`, ...); it must not
  contain `prix` or `accroissement_diametre` (error
  `nemeton_vr_rotation_args`: both are set here). When it is given, the
  reference delta and `Vc_t1` come from it and `ugf` is not read for
  them (only `ugf` fields for the risk are read). With it, and a
  `mercuriale` with a `qualite` column, the reference delta and `Vc_t1`
  are recomputed at the class price averaged by quality weighted by
  volume (D43, D101). Without it, a
  [`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md)
  result is used only if its prices equal that class price (else `NA`,
  `prix_mercuriale_differents`).

## Value

A list: `prix_classe` (class prices averaged by quality weighted by
volume, D43; `NULL` when no usable price list), `vol` (`brut`,
`net_fond`, `net_risque`), `val` (`reference`, `mesure`, `net`),
`m_fond`, `aleas_rotation`, `niveau`, `niveau_fond`, `statut`,
`indicatif_raisons`.

## Details

**Volume** (`vol`, needs `volume_m3_ha` in `ugf` and `production`):
`brut = V / P`; `net_fond = V / (P - m_fond V)`;
`net_risque = V / (P - m_fond V - sum(ell) V)`. The bounds use the low
and high bounds of `production` and of `ell` (`bas = V / P_haut`).
`m_fond` withdrawn once, and only when the growth comes from a reference
(`mode_delta` = `reference`, D121, as D120 does in
[`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)):
a growth measured between two inventories (`mesure_*`, `p4`) is already
net of mortality, nothing is withdrawn (`net_fond` = `brut`) and the
reason `mortalite_fond_non_retiree_hors_reference` is given (only when a
volume time is computed). Per mode: `reference` withdraws `m_fond V`;
`mesure_avec_sinistres` and `mesure_sans_sinistres` (growth measured
between two inventories) and `p4` (gross yield, not a reference growth,
same rule as D120) withdraw nothing. No loss share in volume exists
(`part_perdue_volume_absente`): the share in value stands in as an upper
bound.

**Value** (`val`): `reference = Vc / delta_ref` only with an increment
table (`accroissement_diametre`) AND a price list by class and quality
(`mercuriale`, several qualities of one class need `volume_m3` to be
averaged, else `qualite_non_ventilee`); `delta_ref` is read from `ugf`
(a
[`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md)
result, or a data frame whose `mode_delta` is `reference`), or, when
`production_args` is given, recomputed by
[`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md)
at the class price (D101). A P4-style `ugf` with a price list by quality
and no `production_args` keeps `reference` computed from its own delta
and capital, with the reason `prix_classe_non_applique` (D103).
`mesure = Vc_moyen / delta_mes`, only with two inventories (else
`second_inventaire_absent`). `net = Vc / (delta - losses withdrawn)`,
the losses following the mode of `delta` as in
[`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)
(`reference`: `m_fond` plus the hazards; `mesure_*`: the hazards only;
`mesure_sans_sinistres`: favourable bound withdraws nothing; `p4`:
`1 / (rendement_brut - pertes_attendues)`, all hazards, with the `ell`
uncalibrated even if `mortalite` is given: reason
`mortalite_ignoree_mode_p4`, D102 and D104). The calibration of `m_fond`
and `niveau` does not depend on the mode of `delta`: it keeps the
calibration on `mortalite`, also in mode `p4` (D104, precised by D121);
the volume withdrawal of `m_fond V` follows the mode (D121, see
**Volume**).

**Hazards.** `aleas_rotation` (default from `vr_risque_parametres.yml`:
`incendie`, `tempete`, `secheresse_sanitaire`) lists the hazards
withdrawn; `abroutissement` (seedlings, not the standing capital) is
excluded unless listed (spec 4.9, D92).

**Mortality** (`mortalite`, D73): the output of
[`ifn_mortalite()`](https://pobsteta.github.io/nemeton/reference/ifn_mortalite.md)
as is, read by
[`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)
(species translated to ESPAR, SER row, GRECO or national fallback).
`NULL`: no `m_fond` withdrawn, no hazard calibrated, status `indicatif`
(`ifn_mortalite_absente`). `niveau` and `niveau_fond` are returned.
