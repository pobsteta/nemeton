# Simulation of the rotation time of the capital under hazards (spec 076, lot 4)

Draws, for each of `n_tirages` histories and each year up to the
horizon, the hazards of
[`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)
and accumulates the net production `C_t = C_(t-1) + G_net - loss_t` (a
cumulative production, not a capital: it can be negative). The rotation
time `T_i` is the first (interpolated) `t` where `C_t >= K` (starting
capital); `Inf` when not reached at the horizon (censored): the
simulation never fails on censoring.

## Usage

``` r
simulation_rotation(
  risque,
  rotation = NULL,
  n_tirages = NULL,
  graine = NULL,
  borne = "central",
  fourchette = FALSE,
  horizon_ans = NULL,
  parametres = NULL
)
```

## Arguments

- risque:

  Output of
  [`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)
  (it keeps the UGF table in `ugf`).

- rotation:

  Output of
  [`temps_rotation_capital()`](https://pobsteta.github.io/nemeton/reference/temps_rotation_capital.md)
  (optional, recorded only).

- n_tirages:

  Number of histories (default from `vr_scenarios_parametres.yml`,
  minimum 100, else error `nemeton_vr_n_tirages_trop_petit`).

- graine:

  Integer seed (default from the yml); returned.

- borne:

  `"bas"`, `"central"` or `"haut"`: the bound of the hazards used.

- fourchette:

  Also run the three bounds with the common seed.

- horizon_ans:

  Horizon `H` in years (default `horizon_rotation_ans`).

- parametres:

  Named list merged over `vr_scenarios_parametres.yml` (`n_tirages`,
  `graine`, `horizon_rotation_ans`, `seuil_prudence`, ...).

## Value

A list: `valeurs` (`T`, `T_sans_sinistre`, `mediane`, `moyenne`,
`quantiles`, `T_prudence`, `part_sans_sinistre_systemique`,
`par_nombre_sinistres`, `part_censuree`, `histogramme`, `volume`,
`valeur`, `fourchette`, `borne_favorable`, `N_systemique`), `statut`,
`indicatif_raisons`, `hypotheses`, `ugf_ecartees`, `graine`, and
`controle` (kept apart from the result: `ecart_p4`,
`perte_annuelle_moyenne`, `perte_annuelle_ecart_type`,
`perte_annuelle_max`, `gain_net_moyen`, `mode`, `graine`, `rng`,
`P_annuelle`).

## Details

**Model.** *Deterministic part*: `G_net = G - m_fond * Vc * S` in the
`reference` mode, nothing to withdraw in the measured modes. *Random
part*: each hazard is drawn once a year, at most once, with probability
`P = 1 - (1 - p_max)^m`, where the multiplier `m` (`k` of the
calibration, 0.5 or 2 before it) applies to the **Poisson rate**
`lambda_poisson = -log(1 - p_max)`, never to the probability (no
clipping, `P < 1`). A systemic hazard is one draw for the whole forest,
a localised hazard one draw per UGF; all draws are independent (hazards,
years and climate). The loss of a UGF is `K_u * (1 - prod(1 - d))`,
never more than `K_u`. *Modes*: `reference`, `mesure_avec_sinistres`,
`p4`; `mesure_sans_sinistres` is not simulated (the catastrophic losses
are already in `delta`), only the favourable bound `K / G` is returned.
Outside the `p4` mode only the hazards of `aleas_rotation` (lot 3) are
drawn.

**Range.** With `fourchette = TRUE`, three runs with a common seed:
before the calibration `m` = 0.5 / 1 / 2 on the rate; after it, the
interval of `m_cata` carried by `k` (read from `risque$ell`).

**Reproducibility.** The seed is returned with
[`RNGkind()`](https://rdrr.io/r/base/Random.html) (Mersenne-Twister,
Inversion, Rejection) and the random state of the caller is restored.
Draws are made by blocks of 1 000 histories. Quantiles are order
statistics (type 1 of Hyndman and Fan, 1996) with exact rank intervals
(`qbinom`); proportions use the Wilson interval; the mean uses
`s / sqrt(n)` over the finite `T`.

**Volume and value.** The volume is always returned (`risque$d_volume`,
the measured share lost in volume; else `d` as an upper bound, reason
`part_perdue_volume_absente`); the value only when the risk carries it
(`risque$valeur`, or a measured `risque$d_volume`), else reason
`valeur_non_disponible`.
