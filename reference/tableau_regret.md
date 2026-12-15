# Regret table between management options (spec 076, lot 4)

For each option (a keep / harvest choice for every diameter class) and
each scenario, computes the wealth `W` at the horizon `h`, **both
branches compounded** (EUR/ha), then the regret
`max over options of W - W` (never negative), the maximal regret of each
option and the option of minimal maximal regret
(`option_regret_minimal`, Savage's minimax). Per class `c`, with capital
`Vc`, growth in value `delta`, losses removed `Pi` and
`g = (k_climat * delta - Pi) / Vc`: keeping gives `Vc (1 + g)^h`,
harvesting gives `Vc (1 + r)^h` (sale at today's price, the proceeds
placed at the rate `r`, opportunity cost). A dated crisis
(`annee_crise`, default 1) removes the share `d` everywhere; keeping
gives `Vc (1 - d) (1 + g)^h`, times `(1 - pi)` only when the horizon
falls inside `[annee_crise, annee_crise + duree_pi_ans[`; with
`crise_avant_vente = TRUE` (default, prudent) the sale takes place after
the crisis: `Vc (1 + g)^a (1 - d) (1 - pi) (1 + r)^(h - a)`.

## Usage

``` r
tableau_regret(
  ugf,
  options = NULL,
  scenarios = NULL,
  horizon_ans = 20,
  parametres = NULL
)
```

## Arguments

- ugf:

  Data frame, one row per diameter class: `classe`, `capital` (Vc,
  EUR/ha), `gain_valeur` (delta, EUR/ha/yr), `pertes_retirees` (Pi,
  EUR/ha/yr).

- options:

  Character vector: `capitaliser` (keep everything),
  `recolter_<classe>`, `recolter_tout`, `mixte_<f>` (`f` in `[0, 1]`:
  `f * W(recolter_tout) + (1 - f) * W(capitaliser)`). `NULL` =
  `capitaliser`, one `recolter_<classe>` per class, `recolter_tout` and
  `mixte_<f>` with `f` = `part_recoltee_mixte`. An unknown option is an
  error of class `nemeton_vr_regret_option`.

- scenarios:

  Named list of `list(k_climat = , crise = TRUE/FALSE)`; `NULL` = the
  four of the spec: `central`, `tendance_observee`, `climat_degrade`
  (`k_climat` from the parameter file) and `crise` (`k_climat` central,
  crisis).

- horizon_ans:

  Horizon in years (positive whole number), 20 by default.

- parametres:

  `NULL` or a list: `r` (rate of the proceeds, required to harvest;
  absent = `NA` and reason `r_absent`), `d` (share lost in a crisis,
  required by a crisis scenario; absent = `NA` and reason `d_absent`),
  `pi` (price drop in `[0, 1]`, default `pi_crise` of the file), and the
  keys of `vr_scenarios_parametres.yml` (`duree_pi_ans`, `annee_crise`,
  `crise_avant_vente`, `part_recoltee_mixte`, `k_climat_tendance`,
  `k_climat_degrade`) which override the file.

## Value

A list: `valeurs` (`W` and `regret`, matrices options x scenarios;
`regret_maximal`, named; `option_regret_minimal`; `ex_aequo`), `statut`,
`indicatif_raisons`, `hypotheses`, `controle` (`g`, the parameters used,
the smallest regret of each scenario). A missing input gives `NA`, never
0, with its reason; **an entry missing for one class (D110: `capital`,
`gain_valeur`, `pertes_retirees`) leaves the whole matrix `NA`**
(dropping the class would change the ranking without saying so), with
the reason `entree_manquante:<classe>:<entree>`. A scenario without
`k_climat` takes the `k_climat` of the parameters. `parametres` that is
neither `NULL` nor a list is an error `nemeton_vr_regret_parametre`;
`pi_provisoire` is raised only when a crisis scenario uses `pi`.

## Details

The regret is **information, not a recommendation**: the result has no
`recommandation` field. The minimax of Savage **depends on the options
offered** (Chernoff 1954; Milnor 1954: adding an option can change the
ranking of the others; cited, not re-read). Selling costs, taxes,
replanting, amenities and biodiversity are ignored.
