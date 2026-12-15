# Extended balance sheet: carbon in euros and biodiversity without monetisation

Spec 076, lot 4 (par. 8). Two blocks beside the timber balance of lot 1,
which add up to nothing. **Carbon**: the stock of above-ground carbon is
computed from the same volumes as the asset account of lot 1 (per
species: volume x basic density x BEF x carbon fraction; C1 is not
used); only the flux \\\Delta C\\ is valued, at one of three reference
prices shown with their meaning (Label bas carbone, **the default**
since the decision of 2026-12-15: what the owner can hope to receive;
value of climate action, France Strategie, edition of March 2025 or
February 2019, asked with `edition` and always returned beside as
`valeur_action_climat`, a value for the community; EU ETS quota). With a
single inventory \\\Delta C\\ is `NA` (reason
`second_inventaire_absent`) and the stock is returned without euros. The
disasters of the period are not removed. **Biodiversity**: two groups
never merged (sensitive to management; context), no euro, no sum; the
difference is returned only when method and source are identical at `t0`
and `t1`. The timber balance is returned untouched.

## Usage

``` r
bilan_elargi(bilan, volumes = NULL, biodiversite = NULL, prix_carbone = NULL)
```

## Arguments

- bilan:

  Result of
  [`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md),
  returned as is in `bilan_bois`.

- volumes:

  List: `t0` / `t1` (data.frames `essence`, `volume_m3_ha`; `t1 = NULL`
  for a single inventory), `surface_ha`, `duree_ans`, `annee` (year of
  the balance), optional `infradensite` (named vector, t/m3), `bef`,
  `sinistres` (ignored).

- biodiversite:

  Data.frame `indicateur`, `t0`, `t1`, `methode_t0`, `methode_t1`.

- prix_carbone:

  `NULL` (default: Label bas carbone, taken as is), a number (EUR/tCO2)
  or `list(edition = "fs_2025" | "fs_2019", annee = )`.

## Value

A named list: `carbone`, `biodiversite`, `bilan_bois`,
`indicatif_raisons`. `carbone` holds the stocks (`C_t0_tC_ha`,
`C_t1_tC_ha`), `dC_*`, `valeur_carbone_eur` (after deflator),
`valeur_avant_deflateur_eur`, `euros_annee_resultat`, `fraction` (carbon
fraction averaged over the dry mass of the `t0` inventory),
`fraction_source` (where it is read), the controls, `reservoirs_exclus`
(and `perimetre`), `prix`, `references` and `comparaison_editions`.
`biodiversite$sensibles` and `$contexte` have one row per indicator;
`raison` is a list column (a character vector per row, `character(0)`
when none).

## Details

The value of the chosen edition is taken at the year of the balance in
the euros of the edition, then deflated to euros of the year of the
balance with the CPI series of lot 1
([`lire_deflateur_ipc()`](https://pobsteta.github.io/nemeton/reference/lire_deflateur_ipc.md));
a missing index gives `NA` with the reason `deflateur_manquant`. An
injected price is taken as is.

Errors: `nemeton_vr_prix_invalide` for a negative or non-numeric price.
