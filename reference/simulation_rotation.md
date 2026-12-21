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
  parametres = NULL,
  scenario = NULL,
  mult_p = NULL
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

  Horizon `H` in years, a positive whole number (default
  `horizon_rotation_ans`); otherwise error
  `nemeton_vr_simulation_horizon`.

- parametres:

  Named list merged over `vr_scenarios_parametres.yml` (`n_tirages`,
  `graine`, `horizon_rotation_ans`, `seuil_prudence`, ...).

- scenario:

  `NULL` (default: independent years, results identical to earlier
  versions) or `"aleas_enchaines"` (chained hazards, provisional): after
  a drawn `tempete` or `secheresse_sanitaire`, the yearly probability of
  `secheresse_sanitaire` becomes `min(1, P * mult_p)` during a window.
  After a `tempete` in year `t`, the years `t+1`, `t+2`, `t+3` are
  raised; after a `secheresse_sanitaire` in year `t`, the years `t+1` to
  `t+4` (the year `t` itself is never raised). `mult_p` is a relative
  risk of **frequency**: the loss (`part_perdue`) is unchanged. The
  parameters (all `statut: provisoire`, DSF Nord-Est 1991-2008, three
  events, spruce) are read from `aleas_enchaines` in
  `vr_scenarios_parametres.yml`: `tempete` `mult_p` 5, 3 years, offset
  1; `secheresse_sanitaire` `mult_p` 5, 4 years, offset 1. The scenario
  is applied to the **whole stand** (both hazards are systemic, one draw
  per forest; the species is not known at the simulator level), which
  the limits state. With `mult_p = 1` the flow is exactly the default
  one.

- mult_p:

  Optional, with `scenario`: one multiplier replacing both `mult_p` of
  the yml, for a sensitivity (the documented range is 2 to 10; a number
  `>= 1`, else error `nemeton_vr_simulation_mult_p`).

## Value

A list: `valeurs` (`T`, `T_sans_sinistre`, `mediane`, `moyenne`,
`quantiles`, `T_prudence`, `part_sans_sinistre_systemique`,
`par_nombre_sinistres`, `part_censuree`, `histogramme`, `volume`,
`valeur`, `fourchette`, `borne_favorable`, `N_systemique`), `statut`,
`indicatif_raisons`, `hypotheses`, `ugf_ecartees`, `graine`, and
`controle` (kept apart from the result: `ecart_p4`,
`perte_annuelle_moyenne`, `perte_annuelle_ecart_type`,
`perte_annuelle_max`, `gain_net_moyen`, `mode`, `graine`, `rng`,
`P_annuelle`, `scenario`).

## Details

**Model.** *Deterministic part*: `G_net = G - m_fond * Vc * S` in the
`reference` mode, nothing to withdraw in the measured modes (the volume
follows the same rule, D120: `m_fond * V` in the `reference` mode only).
*Random part*: each hazard is drawn once a year, at most once, with
probability `P = 1 - (1 - p_max)^m`, where the multiplier `m` (`k` of
the calibration, 0.5 or 2 before it) applies to the **Poisson rate**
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

**Volume and value (decision of 2026-12-15, replaces D108).** The
simulation always returns the volume next to the value. `valeurs$valeur`
is in euros (`perte_annuelle_moyenne` is a share of the capital,
`perte_annuelle_moyenne_eur` the amount). `valeurs$volume` is in m3/ha
and years: same seed, same draws, the losses are proportional to the
share lost in volume (`part_perdue_volume` of `risque$volume` or
`risque$d_volume` when measured, else `d` as an **upper bound**, reason
`part_perdue_volume_absente`, lot 3 section 4.8); it carries the
rotation time in years (`mediane`, `T_prudence`, `quantiles`,
`T_sans_sinistre`), `capital_m3_ha`, `perte_annuelle_moyenne` (share)
and `perte_annuelle_moyenne_m3_ha`. It is simulated at the chosen bound
(`borne`) only, without the low/central/high range (`fourchette`
concerns the value). A volume gain that is not positive gives `T = Inf`
with the reason `gain_volume_nul`. It is `volume_non_disponible = TRUE`
only when an input of volume really misses (`volume_capital_absent`: no
`volume_m3_ha` in the UGF; `production_volume_absente`: no production),
with that reason; never for the mere absence of `d_volume`.

**Systemic hazards.** A systemic hazard is one draw for the whole
forest, with a single probability: the mean of the per-UGF `P`
**weighted by the capital `K_u`** (it is the plain `P` when the
calibration is the same everywhere).

**Calibration.** The calibrated hazards are those with a non-`NA`
multiplier in `risque$calage$k`; `controle$ecart_p4` compares the
simulated mean annual loss with the additive sum of the lot 3 at the
**bound used** (`borne`).
