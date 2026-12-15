# Price-drop group of a species code (spec 076, lot 4, D112)

Maps the species codes of the BD Foret rules (`.BDFORET_ESSENCE_RULES`)
and of the P4 reference to the group of `pi_par_groupe` of
`vr_scenarios_parametres.yml` (`epicea`, `sapin`, `hetre`, `chene`,
`resineux_autres`). The table is data
(`inst/extdata/vr_groupes_pi.csv`). A code outside the table, or without
a group of its own (`BROADLEAF_GENUS`, `CASA`, `POSP`), gives `NA`: the
caller then applies the provisional `pi` with its reason; nothing is
invented.

## Usage

``` r
vr_groupe_pi(code)
```

## Arguments

- code:

  Character vector of species codes (upper-cased before use).

## Value

Character vector of the same length: the group, or `NA`.
