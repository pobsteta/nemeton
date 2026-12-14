# Climate growth coefficient `k_climat` (spec 076, lot 4)

Scales the growth in value `delta` by `k_climat`
(`delta_k = k_climat * delta`) and re-reads the decision rule of lot 3
(the same function as
[`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md))
and the net rotation time. `k_climat` touches growth only: neither
prices, nor `lambda`, nor `d`. In the `reference` mode the scaling is
exact (`delta` is proportional to growth); it is also applied to a
measured `delta`, as a projection of future growth. The production in
volume (`P_k = k_climat * P`, column `production` when present) is an
**approximation**: recruitment, which does not depend on growth, is not
scaled.

## Usage

``` r
coefficient_climatique(x, k_climat = 1, mode_delta = NULL)
```

## Arguments

- x:

  Data frame, one row per case: `capital` (Vc, EUR/ha), `gain_valeur`
  (delta, EUR/ha/yr), `pertes_retirees` (losses not already in delta,
  EUR/ha/yr), `r` (required rate), `seuil_decision`; optional
  `mode_delta`, `production` (m3/ha/yr), `lecture` (decision when the
  gap is below the threshold: `recolter` by default), `decision_lot3`
  and `ecart_lot3` (the decision and gap of
  [`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)
  on the same inputs, checked at `k_climat = 1`).

- k_climat:

  Non-negative number, 1 by default. Above 1 is accepted (`indicatif`,
  reason `k_superieur_a_1`); negative, `NA` or non finite is an error of
  class `nemeton_vr_k_invalide`.

- mode_delta:

  Mode of delta; `NULL` = column `mode_delta` of `x`.

## Value

A list: `valeurs` (`k_climat`, `delta_k`, `ecart`, `decision`, `T_net`,
`k_capitaliser`, `k_recolter`, `P_k`), `statut`, `indicatif_raisons`,
`hypotheses`, `controle`.
