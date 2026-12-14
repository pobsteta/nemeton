# Value production of a forest (spec 076, lot 2)

Net annual increment of the value of the stock, in euros per hectare and
year, with its split into a volume effect and a composition effect
(better-paid wood), the operating rate of the capital, the withdrawal
rate and a sampling interval. Euros of the year of `t1`, one price grid
(the revaluation is a memo item, outside the result).

## Usage

``` r
production_valeur(
  inventaire_t1,
  inventaire_t0 = NULL,
  flux = NULL,
  accroissement_diametre = NULL,
  tarif_volume = NULL,
  date_calcul = NULL,
  prix = NULL,
  prix_t0 = NULL,
  deflateur = NULL,
  taux_proprietaire = NULL,
  statut_foret = NULL
)
```

## Arguments

- inventaire_t1:

  Data frame, inventory of `t1` (spec 076 section 7). With no
  `inventaire_t0` it is the only inventory.

- inventaire_t0:

  Data frame of the inventory of `t0`, or `NULL`.

- flux:

  Path of a flux package (directory or `.zip`, see
  [`lire_paquet_flux()`](https://pobsteta.github.io/nemeton/reference/lire_paquet_flux.md)),
  the list it returns, or `NULL` (capital view only). On that list, an
  optional element `mortalite` (output of
  [`ifn_mortalite()`](https://pobsteta.github.io/nemeton/reference/ifn_mortalite.md),
  columns `essence`, `m_fond`) lets the bilan estimate
  `pertes_naturelles` (spec 076 lot 3, section 4.5, see
  `comptes_actifs`).

- accroissement_diametre:

  Data frame `essence`, `classe_diametre_cm`, `accroissement_cm_an`,
  `convention_classe` (`centree` / `borne_inf`), `grandeur`
  (`diametre`), `ecorce` (`sous_ecorce` / `sur_ecorce`), `source`;
  optional `n_arbres`. A missing column is the error
  `nemeton_vr_prod_accroissement_colonne`, a negative, non-finite or
  unknown value `nemeton_vr_prod_accroissement_invalide`. `sous_ecorce`
  makes the result `indicatif` (`ecorce_sous_ecorce`).

- tarif_volume:

  Data frame `essence`, `type` (Schaeffer `SCHR`, `SCHI`, `SCHL`,
  `SCHTL`), `numero`: only the ratio `v(D + 5) / v(D)` is read.

- date_calcul:

  Date of `t1` when there is no second inventory (ignored otherwise).
  Defaults to the inventory date.

- prix:

  Data frame `essence`, `prix_eur_m3`, optional `annee_prix` and
  `classe_diametre_cm`: free price input, which always wins.

- prix_t0:

  Same, a price grid dated `t0` (default year: that of `t0`); without it
  the revaluation is `NA`.

- deflateur:

  Data frame `annee`, `indice`, `serie_id`, `source`; default the INSEE
  CPI.

- taux_proprietaire:

  Owner rate, a proportion per year in `[0, 0.20]`.

- statut_foret:

  `"privee"` or `"publique"`; wins over the descriptor.

## Value

A list: `statut`, `indicatif_raisons`, `mode`, `libelle`, `periode`,
`production` (`delta_eur_ha_an`, `part_composition_eur_ha_an`,
`part_volume_eur_ha_an`, `part_composition_pct`,
`delta_volume_m3_ha_an`, `croissance_valeur_eur`,
`croissance_volume_m3`, `delta_partiel_eur_ha_an`, `essences_sans_prix`,
`classes_sans_prix`, `classes_sans_gradient`,
`ecart_ventes_sans_lot_eur`,
`ordre_grandeur_vente_sans_volume_eur_ha_an`), `taux_fonctionnement`
(`valeur`, `denominateur`, `vc_eur_ha`, `taux_r`, `source_taux_r`,
`ecart`), `prelevement` (`volume_m3`, `valeur_eur`, `taux_volume`,
`taux_valeur`, `lecture`, `nature`), `effet_des_cours`
(`reevaluation_pour_memoire_eur`), `fourchette` (`delta_eur_ha_an`,
`methode`; `NULL` when not computable), `par_ugf` and `par_classe`
(measured mode: increment in euros and cubic metres per hectare and
year, rates per UGF, stock variation per class; `NA`, never zero, when a
withdrawal has no UGF or class; no split of the volume and composition
shares; `par_ugf$variation_capital_eur_ha_an` is NET of the withdrawal
of unharvested stand sales, unlike `variation_capital_eur` of
[`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md)
which is gross), `reference` and `ecart_reference_mesure_eur_ha_an`
(both modes), `ecart_reference_mesure_causes`, `notes`, and `capital`,
`taux`, `prix`, `deflateur`, `ugf_exclues` taken from the lot 1, plus
(spec 076 lot 3, mission 251) `comptes_actifs` (with
`pertes_catastrophiques`, `pertes_naturelles` and their `_m3` versions,
`NA` without an exhaustive `sinistres` file) and `sinistres` (one row
per claim, as in
[`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md)).
The catastrophic losses of a UGF enter its `par_ugf` growth. Limit
(D99): a claim with no UGF cannot be attached to one, so the growth of
every UGF of `par_ugf` (hence its delta and rates) is `NA` (never 0) as
soon as one claim of the period has no `id_ugf`; give each claim its UGF
to get them back.

## Details

Mode: two inventories give `mesure` (net increment, LMDI split); one
inventory and an increment table give `reference` (diameter growth,
logarithms for a full inventory, passage probability for a sample); both
give `mesure` with the `reference` beside it and the gap; one inventory
alone gives `sans_accroissement`.

Statuses: `sans_accroissement`, `croissance_nulle_ou_negative` (a flux
package is given and the growth is zero or negative: no withdrawal
rate), `sans_second_inventaire` (reference mode with no caveat),
`indicatif`, `complet`. A `NA` result is never `complet`. The reasons
are in `indicatif_raisons`; all make the status `indicatif` except
`recrutement_non_separe`, which qualifies the composition share only (a
net increment with no other reserve is `complet`). They are
`recrutement_non_separe`, `part_composition_non_mesurable`,
`vente_sans_volume`, `tarif_absent`, `tarif_different`,
`precomptage_different`, `coupes_apres_inventaire`,
`accroissement_net_negatif`, `gradient_prix_negatif`,
`ecorce_sous_ecorce`, `prix_date_apres_t1`,
`deflateur_annee_non_publiee`, `essence_nouvelle`, `essence_disparue`,
`accroissement_absent`, `prix_classe_suivante_absent`. Classed warnings:
`nemeton_vr_prod_accroissement_absent`,
`nemeton_vr_prod_classe_sans_prix`, `nemeton_vr_prod_precomptage`,
`nemeton_vr_prod_essence_nouvelle`,
`nemeton_vr_prod_essence_hors_inventaire`, `nemeton_vr_qualite_ignoree`,
and those of
[`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md).

The column `qualite` of the inventories and of `prix` is ignored. The
optional column `precomptage_cm` of an inventory (one value per
inventory) is compared between `t0` and `t1`; the optional column
`inventaire` (`t0` / `t1`) of `tarif_volume` lets the cubing tariff
differ between the two dates.

## Lifecycle

Experimental (spec 076, lot 2).

## Examples

``` r
inv <- function(date, n) {
  data.frame(id_ugf = "U1", surface_ugf_ha = 10, date_inventaire = date,
             mode_inventaire = "plein", essence = "CHSE", diametre_cm = 40,
             volume_m3 = 1, nb_tiges = 1L)[rep(1, n), ]
}
prix <- data.frame(essence = "CHSE", prix_eur_m3 = 80, annee_prix = 2025L)
defl <- data.frame(annee = 2015:2026, indice = 100, serie_id = "demo", source = "demo")
r <- production_valeur(inv("2025-01-01", 500), inv("2020-01-01", 400),
                       prix = prix, deflateur = defl)
r$libelle
#> [1] "accroissement net"
r$production$delta_eur_ha_an
#> [1] 159.9343
```
