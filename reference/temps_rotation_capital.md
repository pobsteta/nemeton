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
  (`inventaire_t1`, `tarif_volume`, `deflateur`, ...). With it, and a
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
and high bounds of `production` and of `ell`. `m_fond` is withdrawn
once. No loss share in volume exists (`part_perdue_volume_absente`).

**Value** (`val`): `reference = Vc / delta_ref` only with an increment
table AND a price list by class and quality (several qualities of one
class need `volume_m3` to be averaged, else `qualite_non_ventilee`);
`mesure = Vc_moyen / delta_mes`, only with two inventories (else
`second_inventaire_absent`); `net = Vc / (delta - losses withdrawn)`
following the mode of `delta` as in
[`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md);
`delta <= losses` gives `NA` and `rotation_infinie`.

**Hazards.** `aleas_rotation` lists the hazards withdrawn (default:
`incendie`, `tempete`, `secheresse_sanitaire`); `abroutissement` is
excluded unless listed.

**Mortality** (`mortalite`): the output of
[`ifn_mortalite()`](https://pobsteta.github.io/nemeton/reference/ifn_mortalite.md)
as is, read by
[`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md).
`NULL`: no `m_fond` withdrawn, status `indicatif`
(`ifn_mortalite_absente`). `niveau` and `niveau_fond` are returned.
