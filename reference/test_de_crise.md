# Crisis test: a disaster and a price drop at the same time (spec 076, lot 4)

A disaster of hazard `a` (share `d` of the capital) and a drop `pi` of
the price of the remaining sound wood, lasting `duree_pi` years. The
physical loss (`d * Vc`) and the effect of prices (`(1 - d) * pi * Vc`,
latent, not realised if one does not sell) are returned **separately and
never added**; their sum without double counting, `Vc (d + pi - d pi)`,
is only a check, in `controle`. `pi` bears on the sound wood left only:
the price of storm-felled or bark-beetle wood is already in `d` (lot 3,
discount). The reconstitution time is in value with `d`, at constant
prices (D105). The carbon of the disaster is returned here and nowhere
else (spec 076, lot 4, D71): all the volume lost leaves the stand,
salvaged or not.

## Usage

``` r
test_de_crise(
  ugf,
  alea = NULL,
  pi = NULL,
  duree_pi = NULL,
  annee_crise = NULL,
  stock_carbone = NULL,
  prix_carbone = NULL,
  parametres = NULL
)
```

## Arguments

- ugf:

  Data frame, one row per species group (column `essence`: `epicea`,
  `sapin`, `hetre`, `chene`, `resineux_autres`, ...) of the same UGF:
  `capital` (EUR/ha, constant prices), `gain_valeur` (EUR/ha/yr),
  `R1_norm` to `R5_norm` as in P4. A species outside `pi_par_groupe`
  takes `pi_crise`.

- alea:

  Hazard name (`incendie`, `tempete`, `secheresse_sanitaire`,
  `abroutissement`); `NULL` = the one with the largest loss (a tie goes
  to the order of P4). Without `alea` and without `parametres$d`, the
  choice is made.

- pi:

  Price drop in `[0, 1]`: a number (all species) or a vector named by
  species; `NULL` = defaults of the parameter file.

- duree_pi:

  Years of the price drop; `NULL` = `duree_pi_ans`.

- annee_crise:

  Year of the disaster in the horizon; `NULL` = file.

- stock_carbone:

  Carbon stock (tC/ha) **at the date of the disaster**, optional.

- prix_carbone:

  EUR per tCO2, optional (it does not touch the physical stock).

- parametres:

  `NULL` or a list merged over `vr_scenarios_parametres.yml`; `d` and
  `part_perdue_volume` inject the share lost (in value, in volume; the
  volume share serves the carbon only), a `p4` element is passed to
  [`p4_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_parametres.md).

## Value

A list: `valeurs` (`alea`, `portee`, `d`, `pi`, `duree_pi`,
`annee_crise`, `perte_physique`, `effet_des_cours`,
`manque_a_gagner_cours`, `T_reconstitution`,
`annees_de_gain_perdues_physique`, `annees_de_gain_perdues_cours`,
`delta_choc` (`pendant`, `apres`), `sensibilite_duree_pi`, `carbone`),
`statut`, `indicatif_raisons`, `hypotheses`, `controle`
(`perte_instantanee`).
