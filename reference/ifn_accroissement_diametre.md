# IFN diameter increment by species and diameter class (healthy trees)

Mean annual diameter increment (cm/yr) of the live trees of the IFN
export, by species x diameter class (**class at the start of the
interval**, lower bound) x sylvoecoregion, with a SER -\> GRECO -\>
national cascade (spec 076, lot 3, section 6.1). The output has exactly
the format of the `accroissement_diametre` argument of
[`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md).

Per tree: `delta d = 40 * IR5` (cm/yr, `IR5` in metres); trees without
`IR5` take the relative rate of their plot x species x size category, as
in the production tables (`C_past = C13 * sqrt(1 - rg)`, spec 054). The
class is that of `D_past = D - 200 * IR5` (cm), lower bound
`5 * floor(D_past / 5)`. Means are weighted by `W`.

Trees without weight (`W` missing or `0`) are left out (a weight of zero
would give a `0/0` mean).

**Healthy trees** (`sains = TRUE`): live, no accident (`ACCI = 0`), dead
branches below 25 percent (`MORTB` in `branches_mortes_codes`, default
`0` and `1`) and in full light (`LIB = 2`). A missing column is an error
of class `nemeton_ifn_filtre_sain_indisponible`, never a silent
fallback.

**Known limits.** Upper bound of growth (healthy trees only), not
comparable to
[`ifn_production_ser()`](https://pobsteta.github.io/nemeton/reference/ifn_production_ser.md)
(all trees); recruitment (below 7.5 cm) is absent. `IR5` is a wood
increment while `C13` is measured over bark: the past circumference is
slightly over-estimated, so the increment is slightly under-estimated
(known bias, not corrected; the table is still labelled `sur_ecorce`, as
in the production code).

## Usage

``` r
ifn_accroissement_diametre(
  ser = NULL,
  greco = NULL,
  campagne = NULL,
  sains = TRUE,
  min_plac = .vr_param_ifn("min_plac"),
  arbres = NULL,
  branches_mortes_codes = .vr_param_ifn("branches_mortes_codes")
)
```

## Arguments

- ser, greco:

  Optional SER / GRECO codes. They filter the output rows only: the
  cascade is computed on all the data. With `ser = NULL`, one block of
  rows per SER present.

- campagne:

  Optional campaign year(s) of the first-visit rows.

- sains:

  `TRUE` (default) keeps healthy trees only.

- min_plac:

  Minimum number of plots for a level (SER, then GRECO) to be used; the
  national level is always accepted. Default: `min_plac` of
  `vr_risque_parametres.yml` (`30`).

- arbres:

  Optional data.frame of the `ARBRE` table (with `SER`, and `GRECO` /
  `CAMPAGNE`) to use instead of reading the IFN export (tests).

- branches_mortes_codes:

  `MORTB` codes counted as "below 25 percent of dead branches". Default:
  `0` to `branches_mortes_max` of `vr_risque_parametres.yml`
  (`c("0", "1")`).

## Value

A data.frame: `ser`, `essence` (ESPAR code), `classe_diametre_cm`,
`accroissement_cm_an`, `convention_classe` (`"borne_inf"`), `grandeur`
(`"diametre"`), `ecorce` (`"sur_ecorce"`), `source`, `n_arbres`,
`n_placettes`, `niveau` (`"ser"`, `"greco"` or `"national"`). `source`
says where the increment comes from:
`"IFN, campagne <years>, <arbres sains|tous arbres>, IR5 imput..."` (the
campaigns read, the tree filter, and the note that part of the IR5
increments are imputed); a source that says `sains` makes
[`temps_rotation_capital()`](https://pobsteta.github.io/nemeton/reference/temps_rotation_capital.md)
add the reason `accroissement_sains_borne_haute` (healthy trees only: an
upper bound). When the trees are read from the IFN export
(`arbres = NULL`), the result carries the attributes `ifn_campagne`,
`ifn_millesime` (e.g. `"2005-2024"`) and `ifn_date` (modification time
of the archive read, `POSIXct`).

## Lifecycle

Experimental (spec 076, lot 3).

## See also

[`ifn_mortalite()`](https://pobsteta.github.io/nemeton/reference/ifn_mortalite.md),
[`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md).

## Examples

``` r
if (FALSE) { # \dontrun{
ifn_accroissement_diametre(ser = "C30")
} # }
```
