# Risk of a forest: lambda, d, loss given a disaster and the decision rule (spec 076, lot 3)

For each management unit (UGF) and each hazard, `lambda` is the yearly
probability of a disaster (`p_max` of
[`p4_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_parametres.md)),
`d` the share of the capital a disaster takes away
(`part_perdue * (1 - R/100)`, as in P4) and `ell = lambda * d` the
expected yearly loss as a share of the capital. The decision rule
compares `delta / Vc` with `r` plus the losses not already in `delta`
(spec 076 lot 3, section 4.4), for the low, central and high bounds of
`ell`.

## Usage

``` r
risque_valeur(
  ugf,
  production = NULL,
  bilan = NULL,
  sinistres = NULL,
  mortalite = NULL,
  parametres = NULL,
  taux_proprietaire = NULL,
  statut_foret = NULL,
  date_calcul = NULL
)
```

## Arguments

- ugf:

  Data frame, one row per UGF: `id_ugf`, `vocation`, `capital` (Vc,
  EUR/ha), `gain_valeur` (delta, EUR/ha/yr), `surface_ha`, `R1_norm` to
  `R4_norm`; optional `essence`, `ser` (upper-cased before use; lower
  case accepted), `greco` (else the letter of the SER), `composition`,
  `mode_delta`. (`p4_capital` and `p4_gain_valeur` are read when
  `capital` / `gain_valeur` are absent.)

- production:

  Production in volume (m3/ha/yr): a list with `central` (or
  `production_m3_ha_an`), optional `bas`/`haut`; read only for the
  `volume` element. The column `production_m3_ha_an` of `ugf` takes
  precedence. Anything else is ignored.

- bilan:

  Output of
  [`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md)
  on the same package: its `sinistres` table gives the loss of each
  claim (`perte_totale_eur`).

- sinistres:

  Path of a flux package 1.1, or the result of
  [`lire_paquet_flux()`](https://pobsteta.github.io/nemeton/reference/lire_paquet_flux.md),
  with its `sinistres` resource (claims). Gives `calage_sommier`
  (Buhlmann credibility, Garwood interval). The calibration is returned,
  not injected into `ell` nor the decision.

- mortalite:

  Output of
  [`ifn_mortalite()`](https://pobsteta.github.io/nemeton/reference/ifn_mortalite.md)
  (columns `essence`, `m_fond`, `m_cata`, `m_cata_ic_bas`,
  `m_cata_ic_haut`, `niveau`, optional `r_ref`), or `NULL`.

- parametres:

  `NULL`, a path, or a list merged over `vr_risque_parametres.yml` (a
  `p4` element is passed to
  [`p4_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_parametres.md)).

- taux_proprietaire:

  Owner rate `r`; `NULL` = the `taux_exige` of the vocation (the
  decision is then that of P4).

- statut_foret, date_calcul:

  Recorded in the output.

## Value

A list: `lambda`, `d`, `portee` (`systemique` or `localisee` per hazard,
from
[`p4_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_parametres.md)),
`ell` (`bas`, `central`, `haut`), `perte_si_sinistre`,
`perte_si_sinistre_foret`, `perte_attendue_annuelle` (`bas`, `central`,
`haut`), `decision` (`bas`, `central`, `haut`, `affichee`,
`decision_incertaine`, `mode_delta`, `ecart`), `calage` (`k`, `niveau`,
`niveau_fond`, `source`), `calage_sommier`, `parametres_provisoires`,
`statut`, `indicatif_raisons`, `valeur` (`unite = "EUR"`: capital, gain
and losses are in euros, so the simulation of
[`simulation_rotation()`](https://pobsteta.github.io/nemeton/reference/simulation_rotation.md)
is "in value"), `volume` (added 2026-12-15, nothing removed:
`unite = "m3_ha"`, `capital_m3_ha` and `gain_m3_ha_an` per UGF (the
production, net of `m_fond` x V in the `reference` mode only, as in
value: D120), `perte_m3_ha_si_sinistre` (`d * V` per UGF and hazard; a
named vector for one UGF), `raison_ugf` (per UGF, `NA` when complete),
`part_perdue_volume` per hazard (`NA` = not measured, `d` is then the
upper bound, reason `part_perdue_volume_absente`), `raisons`; the volume
of an UGF is `NA` with its reason when `volume_m3_ha` or the production
is missing), `ugf` (data frame `id_ugf`, `capital`, `surface_ha`,
`gain_valeur`, `mode_delta`, kept for
[`simulation_rotation()`](https://pobsteta.github.io/nemeton/reference/simulation_rotation.md)).
For one UGF the per-hazard results are named vectors, for several a
matrix (rows = UGF).

## Details

**Calibration on the IFN.** With `mortalite` (the output of
[`ifn_mortalite()`](https://pobsteta.github.io/nemeton/reference/ifn_mortalite.md),
used as is), the hazards `tempete` and `secheresse_sanitaire` are scaled
by a multiplier
`k = m_cata / sum(p_max * part_perdue * (1 - R_ref/100))`, then
`ell = k * p_max * part_perdue * (1 - R/100)` with the R of the UGF. The
interval of `m_cata` carried by `k` is the only range after calibration.

*Species.* The species code of the UGF is first translated to an ESPAR
code with the package tables (a code already ESPAR is kept; else
`code_p4` of `p4_prix_essences.csv`, `code_p1` of
`ifn_espar_correspondance.csv`, then the aliases of
`vr_essence_espar.csv`, where `CHSE` = ESPAR 03); a code that is not
translated is still looked up as it is in `mortalite`. A code with no
line at all is not calibrated (P4 `ell` kept, reasons `calage_absent`
and `essence_sans_correspondance`, status `indicatif`).

*Row of `mortalite`.* The `ser` of the UGF picks the row. A SER that is
unknown or absent from the output (reason `ser_inconnue`) takes the
GRECO row when the GRECO is known (column `greco` of `ugf`, else the
letter of a SER code such as `A11`), else the national row; never the
SER of another region. When the output holds only SER rows, they are
averaged weighted by `n_placettes` and `niveau` says it (`greco_agrege`,
`national_agrege`). Without a `ser` column in `mortalite`, the finest
level then the most plots. For a mixed UGF (list column `composition`,
`essence` and `part_capital`), `k` is the mean weighted by the share of
capital. `m_fond` is never counted in a hazard (it is withdrawn from
`delta` in the `reference` mode only; without `m_fond`, nothing is
withdrawn and the decision is not `NA`). Without `mortalite`, no hazard
is calibrated (reason `ifn_mortalite_absente`).

**Hazards.** The four hazards of P4 enter `ell` and the decision,
including `abroutissement` (not calibrated); it is excluded by default
only from the rotation (`aleas_rotation`, spec 4.9), a later mission.

**Mode of `delta`** (column `mode_delta` of `ugf`, default `p4`): `p4`,
`reference`, `mesure_avec_sinistres`, `mesure_sans_sinistres`; the
losses withdrawn follow the table of section 4.4.

**Calibration on the claims (mission 251).** `calage_sommier` gives the
observed severity `d_obs` (per event, `perte_totale / (Vc_avant x S)`,
forest scale for a systemic hazard), the observed frequency of a
localised hazard (UGF-years hit / observed, Garwood interval), the
Buhlmann credibility (`k_freq`, `k_sev`) and `s_obs`. It needs
`annees_observees` (else `periode_observation_absente`) and the losses
of `bilan`. It is **returned, not injected** into `ell` nor the decision
(`statut` says `calage_non_injecte_dans_ell`).
