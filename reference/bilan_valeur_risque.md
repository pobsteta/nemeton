# Value-and-risk balance sheet of a forest over a period

Assembles the management balance of a forest between two inventories
(spec 076, lot 1): recettes minus management expenses (flux package of
contract 1.0, in euros of the year of `t1`) plus the change of the
standing capital `Vc` between the two inventories, with and without
subsidies. The capital change follows the SEEA asset-account structure
(opening + growth - withdrawals - losses + revaluation = closing).
Investments and the inhabitants' advantage of the firewood allocation
(affouage) are returned apart, outside the balance.

## Usage

``` r
bilan_valeur_risque(
  inventaire_t1,
  inventaire_t0 = NULL,
  flux = NULL,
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

A list: `statut`, `periode` (`t0`, `t1`, `duree_ans`), `bilan`,
`solde_tresorerie_eur`, `capital`, `comptes_actifs`, `fourchette` (95 %
sampling interval `c(low, high)` of `vc_t0`, `vc_t1`,
`variation_capital` and `bilan_sans_aide`; `NULL` when both inventories
are full or the sampling plan is unknown; element `methode`:
`independante`, `appariee` or `appariee`), `prix`, `taux`, `deflateur`,
`ugf_exclues`, `flux_non_repartis_eur`, `ventes_sans_lot_recentes`,
`par_ugf`, `indicatif_raisons` (reasons of an `indicatif` status:
`id_placette_absent`, `surface_placette_absente`, `poids_absent`,
`moins_de_deux_placettes`, `fourchette_non_calculable`,
`ventes_sans_lot_recentes`, `deflateur_annee_non_publiee`,
`bilan_non_calculable`; a `NA` balance is never `complet`) and
`lots_non_exploites` (one row per lot sold and not harvested at `t1`:
`id_prelevement`, `id_flux`, `code`, `volume_m3`, `ug_uuid`,
`retrait_eur` and `retrait_m3`, the value and the volume withdrawn from
the closing stock). Contents:

- `bilan`: `recettes_gestion_eur`, `depenses_gestion_eur`,
  `subventions_eur`, `solde_gestion_sans_aide_eur`,
  `solde_gestion_avec_aide_eur`, `variation_capital_eur`,
  `bilan_sans_aide_eur`, `bilan_avec_aide_eur`, their `_ha_an` versions
  (per hectare and year), `investissements_durables_eur` and
  `avantage_habitants_eur` (both outside the balance) and
  `depenses_par_ligne` (`travaux`, `gestion`, `impots`, `assurances`,
  `autres`). All in euros of the year of `t1`; `NA` when not computable.

- `capital`: `vc_t0_eur`, `vc_t1_eur` (closing value, corrected for
  stand sales not yet harvested at `t1`), `vc_partiel_eur`,
  `essences_sans_prix`, `surface_ha` (UGF present in both inventories)
  and `par_classe`.

- `comptes_actifs`: `ouverture`, `croissance`, `prelevements`, `pertes`,
  `reevaluation` (`NA` without `prix_t0`; memo item, outside the
  identity) and `cloture`, with opening + growth - withdrawals - losses
  = closing (opening and closing share the `t1` price grid, so
  revaluation does not enter the account). The same account in volume:
  `prelevements_m3` (harvested lots, unharvested stand sales capped at
  the volume present, fuelwood delivered) and `croissance_m3`
  (`V_t1 - V_t0 + prelevements_m3`), `NA` when a volume is unknown.
  Losses (spec 076 lot 3, section 4.5), from the `sinistres` resource of
  a flux package 1.1: `pertes_catastrophiques` and `pertes_naturelles`
  (EUR) with `pertes_catastrophiques_m3` and `pertes_naturelles_m3`, and
  `pertes_naturelles_source` (`"observe"`, `"estime_ifn"` or `NA`).
  `pertes` is `pertes_catastrophiques`;
  `croissance = closing - opening + withdrawals + pertes_catastrophiques`.
  Without a `sinistres` file, or when it is not declared `exhaustif`,
  the losses are `NA`, never 0. `pertes_naturelles` is the observed
  non-exceptional claims; when none is observed in an exhaustive file it
  is the estimate `m_fond x V_moyen x D x S` if `flux$mortalite` is
  given, else `NA`, minus the claims observed in the period (D100:
  `max(0, estimate_m3 - volume_sinistre_m3)` and
  `max(0, estimate_eur - perte_stock_eur)`, computed separately).

- `sinistres`: `NULL` without the resource, else one row per claim
  (`id_sinistre`, `id_evenement`, `id_ugf`, `alea`, `exceptionnel`,
  `date_evenement`, `essence`, `volume_sinistre_m3`,
  `volume_recupere_m3`, `valeur_saine_eur`, `valeur_recuperee_eur`,
  `indemnite_assurance_eur`, `s`, `s_assure`, `perte_totale_eur`,
  `perte_stock_eur`, `decote_eur`, `perte_stock_m3`, `en_periode`,
  `statut`); a claim outside `]t0 ; t1]` is listed but kept out of the
  account. `sinistres_meta`: `exhaustif` and `annees_observees` read
  from the package.

- `par_ugf`: `id_ugf`, `variation_capital_eur` (gross value, before the
  withdrawal of unharvested sales), `flux_eur` (net of ALL the flux
  attached to the UGF, subsidies and investments included) and its
  components `flux_gestion_sans_aide_eur` (recettes minus management
  expenses: the perimeter of `solde_gestion_sans_aide_eur`),
  `flux_subventions_eur` and `flux_investissements_eur` (`flux_eur` =
  sum of the three). The sum of `flux_gestion_sans_aide_eur` over the
  UGF plus `flux_non_repartis_sans_aide_eur` equals
  `solde_gestion_sans_aide_eur`. `flux_non_repartis_eur` is the net of
  all not-distributed flux.

## Details

Period: a flux counts when `t0 < date_evenement <= t1`; `t1 <= t0` is
the error `nemeton_vr_periode_invalide`. Surface `S` is the surface of
the UGF present in **both** inventories; a UGF on one side only is
listed in `ugf_exclues`, excluded together with its flux (warning
`nemeton_vr_surface_changee`); forest-level flux (no UGF) are kept, not
distributed (warning `nemeton_vr_flux_non_reparti`;
`flux_non_repartis_eur` is their net amount, recettes minus expenses).

`statut` is, in this order: `sans_second_inventaire` (balance `NA`; the
capital `Vc_t1` and `solde_tresorerie_eur`, the net of the flux between
the inventory date, excluded, and `date_calcul`, included, are returned,
never called a balance), `sans_flux` (`flux = NULL`: capital view only),
`sans_flux_en_periode` (warning `nemeton_vr_flux_hors_periode`; balance
on zero flux), `indicatif` (sampling plan unknown, or a stand sale
without lot in the two years before `t1`; reasons in
`indicatif_raisons`) or `complet`.

Owner rate: `taux_proprietaire` (a proportion per year in `[0, 0.20]`,
else `nemeton_vr_taux_invalide`) replaces the `taux_exige` of every
UGF's vocation; the rate used and its source (`vocation`,
`proprietaire`) are returned. The balance does not depend on it. The
vocation is read from the optional `vocation` column of the inventory;
without it the rate is `NA`.

A flux of the package whose `id_ugf` is unknown to both inventories is
counted among the not-distributed flux (warning
`nemeton_vr_ugf_flux_inconnue` naming the identifiers), never dropped
from `par_ugf` silently; the status stays `complet` when the totals are
right. A flux dated outside the period while others fall inside gives
the warning `nemeton_vr_flux_hors_periode_partiel` (count and net
amount, not deflated).

Condition classes of the balance (stable; the caller translates, the
message text is not a contract). Errors: `nemeton_vr_periode_invalide`,
`nemeton_vr_surface_changee` (no common UGF),
`nemeton_vr_taux_invalide`, `nemeton_vr_statut_invalide`,
`nemeton_vr_inventaire_colonne`, `nemeton_vr_deflateur_invalide`,
`nemeton_vr_deflateur_manquant`, and the family `nemeton_vr_contrat_*`
(all also of class `nemeton_vr_contrat`) of
[`lire_paquet_flux()`](https://pobsteta.github.io/nemeton/reference/lire_paquet_flux.md).
Warnings: `nemeton_vr_surface_changee`, `nemeton_vr_flux_hors_periode`,
`nemeton_vr_flux_hors_periode_partiel`, `nemeton_vr_flux_non_reparti`
(flux with no UGF, or UGF unknown to the inventory),
`nemeton_vr_ugf_flux_inconnue`, `nemeton_vr_plan_inconnu`,
`nemeton_vr_prix_absent`, `nemeton_vr_statut_absent`,
`nemeton_vr_poste_de_repli`, `nemeton_vr_affouage_prix_absent`,
`nemeton_vr_volume_affouage_absent`,
`nemeton_vr_prelevement_prix_absent`,
`nemeton_vr_vente_non_exploitee_excedent`, the family
`nemeton_vr_contrat_*` (warnings of the package reader), and
`nemeton_vr_prix_moyen_toutes_classes` (a mean price replaces possible
per-class prices; no longer raised when the essence has only one price
entered, a single class), and `nemeton_vr_deflateur_annee_non_publiee`
(a year after the end of the deflator series; see below),
`nemeton_vr_placette_deplacee`, `nemeton_vr_contrat_ugf_sans_lien`
(family of the package reader).

Years the CPI does not cover yet (a date `t1` or a price dated after the
last published year, e.g. 2026 with a series ending in 2025) are brought
back to the **last published year**: no deflation between that year and
the next. Nothing blocks: the warning
`nemeton_vr_deflateur_annee_non_publiee` names the years,
`deflateur$annees_ramenees` lists them and the balance is `indicatif`
with the reason `deflateur_annee_non_publiee` (for a single inventory
the status stays `sans_second_inventaire`, the reason is still listed).
A year **before** the series stays an error
(`nemeton_vr_deflateur_manquant`).

When both inventories are sampled and **all** the plots are the same at
both dates in every UGF (same `id_placette`), the interval of the
capital change is computed on the plot-by-plot differences, which
narrows it; in every other case (partial overlap included) the
independent computation is kept. `fourchette$methode` says which method
was used (`independante`, `appariee`). The pairing assumes a stable
`id_placette` from one campaign to the next; weights and strata of `t1`
are used. If the optional columns `x_placette` and `y_placette` (metres)
exist at both dates and a shared plot moved by more than 30 m
(provisional value), the warning `nemeton_vr_placette_deplacee` is
raised and the independent computation is kept.

Statuses, in this order: `sans_second_inventaire`, `sans_flux`,
`sans_flux_en_periode`, `indicatif`, `complet`. Reasons of `indicatif`
(`indicatif_raisons`): `id_placette_absent`, `surface_placette_absente`,
`poids_absent`, `moins_de_deux_placettes`, `fourchette_non_calculable`,
`ventes_sans_lot_recentes`, `deflateur_annee_non_publiee`,
`bilan_non_calculable`. Only years actually deflated count for the
deflator: `t1`, the flux of the period and the entered prices of the
inventory essences; a flux outside the period dated after the CPI series
changes nothing.

The deflator defaults to the INSEE CPI series of
[`lire_deflateur_ipc()`](https://pobsteta.github.io/nemeton/reference/lire_deflateur_ipc.md);
`deflateur$annee_base_indice` is `NA` for a caller's series with no year
at 100 (the label `base_libelle` says so). The inventory tables are
checked by
[`valider_inventaire_vr()`](https://pobsteta.github.io/nemeton/reference/valider_inventaire_vr.md).
The warning `nemeton_vr_plan_inconnu` is raised once per call.

## Lifecycle

Experimental (spec 076, lot 1).

## Examples

``` r
inv <- function(date, n) {
  data.frame(id_ugf = "U1", surface_ugf_ha = 10, date_inventaire = date,
             mode_inventaire = "plein", essence = "CHSE", diametre_cm = 40,
             volume_m3 = 1, nb_tiges = 1L)[rep(1, n), ]
}
prix <- data.frame(essence = "CHSE", prix_eur_m3 = 80, annee_prix = 2025L)
defl <- data.frame(annee = 2015:2026, indice = 100, serie_id = "demo", source = "demo")
r <- bilan_valeur_risque(inv("2025-01-01", 500), inv("2020-01-01", 400),
                         prix = prix, deflateur = defl)
r$statut
#> [1] "sans_flux"
r$capital$vc_t1_eur
#> [1] 40000
```
