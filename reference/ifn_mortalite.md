# IFN mortality by species and SER, from the revisit state of the trees

Annual mortality (share of the live volume per year) from the IFN
`ARBRE` table, **per revisit**: trees alive at the first visit
(`VEGET = 0`) and their state five years later (`VEGET5`), with the
volume `V` and weight `W` of the **first-visit row**, key `(IDP, A)`
(spec 076, lot 3, sections 4.3 and 6.2). Revisits from 2015 only. One
row per **species x SER**.

- `m_pied`: dead standing (`M`); `m_chablis`: windthrow (`1`, `2`, and
  `A` before 2019), **kept apart** (the IGN excludes it from the
  mortality flux since the 2020 results); `m_total` is their sum.

- **Baseline (D54, a nemeton convention, provisional, not an IGN
  definition).** `m_fond` is the standing mortality (`M`) of the
  reference window `campagne_ref` (default 2015-2017, before the
  bark-beetle crisis), by species x SER, with its own cascade
  (`niveau_fond`). `m_cata = max(m_pied - m_fond, 0) + m_chablis` of the
  current period. `NA`, never zero, when the reference window has no
  plot. Storm and drought are not separated. The interval of `m_cata`
  (`m_cata_ic_bas`, `m_cata_ic_haut`) is that of `m_total` shifted by
  the part of the baseline it contains (`min(m_pied, m_fond)`), floored
  at 0; the variance of `m_fond` is ignored. The current period is
  `campagne`; by default (D86) the revisits **after** `campagne_ref`
  (with 2015-2017: 2018 and later), so that the baseline is not diluted.
  A `campagne` that overlaps `campagne_ref` gives a warning of class
  `nemeton_ifn_periode_recouvrement` (not an error).

- Felled trees (`6`, `7`) are never mortality. `N` and `T` (not found,
  broken or lost) are neither dead nor alive: they are left out of
  numerator and denominator and counted in `n_non_retrouves`.

- Volume is **not** updated for growth; the mean is smoothed over
  `fenetre_ans` (the date of death inside the interval is unknown).
  `BOIS_MORT` is not mortality. There is no cause of death in the
  export. Only trees dead and still standing are counted: `m` is
  under-estimated, mostly for spruce.

- Ratio estimator over plots,
  `Var(R) = sum (y - R x)^2 / (n (n - 1) mean(x)^2)`,
  `R +/- t(n - 1) SE` floored at 0; it assumes simple random sampling.
  The weights `W` are recomputed by nemeton (the IGN warns that the
  export does not provide them for inventory results).

Cascade per species and SER: SER, then GRECO, then national, according
to `min_plac` (national is always accepted). A species absent everywhere
falls back to its group (`niveau = "groupe"`, a new rule), then to `NA`,
never to zero. The output can be passed as is to the `mortalite`
argument of the risk functions.

## Usage

``` r
ifn_mortalite(
  ser = NULL,
  greco = NULL,
  campagne = NULL,
  min_plac = .vr_param_ifn("min_plac"),
  fenetre_ans = .vr_param_ifn("fenetre_ans"),
  arbres = NULL,
  essence = NULL,
  campagne_ref = 2015:2017
)
```

## Arguments

- ser, greco:

  Optional SER / GRECO codes. They filter the output rows only: the
  cascades (current period and baseline) are computed on all the data.
  With `ser = NULL`, one row per species present in each SER.

- campagne:

  Optional revisit campaign year(s) of the current period. Default: the
  revisits after `campagne_ref`.

- min_plac:

  Minimum number of plots for a level to be used. Default: `min_plac` of
  `vr_risque_parametres.yml` (`30`).

- fenetre_ans:

  Length of the revisit interval, years. Default: `fenetre_ans` of
  `vr_risque_parametres.yml` (`5`).

- arbres:

  Optional data.frame of the `ARBRE` table (with `SER`, `GRECO`,
  `CAMPAGNE`, `A`) to use instead of reading the IFN export (tests).

- essence:

  Optional ESPAR code(s) to restrict to: one row per species x SER
  (cross product).

- campagne_ref:

  Revisit campaign years of the baseline window. Default `2015:2017`.

## Value

A data.frame: `essence`, `ser`, `m_pied`, `m_chablis`, `m_total` (per
year, volume), `m_fond`, `m_cata`, `m_cata_ic_bas`, `m_cata_ic_haut`,
`se`, `ic_bas`, `ic_haut`, `n_placettes`, `niveau` (`"ser"`, `"greco"`,
`"national"`, `"groupe"`, or `NA`), `niveau_fond`, `n_placettes_fond`,
`n_non_retrouves`, `campagne`, `campagne_ref`, `fenetre_ans`, `source`.
A missing column of `ARBRE` is an error of class
`nemeton_ifn_mortalite_colonne`. When the trees are read from the IFN
export (`arbres = NULL`), the result carries the attributes
`ifn_campagne`, `ifn_millesime` (e.g. `"2005-2024"`) and `ifn_date`
(modification time of the archive read, `POSIXct`).

## Lifecycle

Experimental (spec 076, lot 3).

## See also

[`ifn_accroissement_diametre()`](https://pobsteta.github.io/nemeton/reference/ifn_accroissement_diametre.md).

## Examples

``` r
if (FALSE) { # \dontrun{
ifn_mortalite(ser = "C30")
} # }
```
