# Read a flux package (contract 1.0 or 1.1)

Reads and validates a Frictionless Data Package of financial flows
(`datapackage.json`, `flux.csv`, `prelevements.csv`,
`correspondance_ugf.csv`) following the exchange contract 1.0 of spec
076. Resources, paths and `required` fields come from the descriptor,
never from file names. The reader validates everything itself (the
`frictionless` package is optional, in Suggests) and never corrects a
value. Types and ranges are checked by the contract rules (section 7 of
the contract), not by the Table Schema.

## Usage

``` r
lire_paquet_flux(chemin)
```

## Arguments

- chemin:

  Path of the package directory, or of a flat `.zip`.

## Value

A list with `contrat` (descriptor metadata), `ugf_sans_lien` (character
vector, empty when the key is absent), `flux`, `prelevements`,
`correspondance_ugf`, `correspondance_essences` (data frames or `NULL`),
`ecartes` (ids of replaced entries) and `postes_declares` (character
vector of the postes the producer declares it can write, i.e. the `enum`
of the `poste` field of the descriptor; `NULL` when the descriptor has
no enumeration, in which case the reader keeps the cautious behaviour
and warns on any fallback poste); from contract 1.1: `sinistres` (data
frame, `NULL` when absent), `exhaustif` (`TRUE`, `FALSE` or `NA`),
`annees_observees` (number of observed years, integer, or `NULL`) and
`annees_liste` (the years themselves when the producer gave a list, else
`NULL`).

## Details

Errors carry classes `nemeton_vr_contrat_*`. Cases without a class of
their own in the contract: package not found, not a directory or `.zip`,
invalid resource path (`..`, absolute, URL), declared resource whose
file is missing, empty CSV, invalid descriptor field (`exporte_le`,
`regime_tva`, `statut_foret`) and empty `required` field give
`nemeton_vr_contrat_colonne`; a missing or unreadable descriptor, or one
without a `contrat` object, gives `nemeton_vr_contrat_version`; a lot
whose `id_flux` is absent from `flux` gives
`nemeton_vr_contrat_lot_orphelin` (foreign key violated).

An entry replaced by a correction (`corrige_id`) is dropped (listed in
`ecartes`); a lot attached to a replaced entry follows the current
entry, silently (normal case of a correction). A lot may be attached to
any timber outflow (`bois_sur_pied`, `bois_faconnes`, `bois_delivres`);
any other poste gives the warning `nemeton_vr_contrat_lot_hors_vente`.

The optional key `contrat$ugf_sans_lien` (sommieR 2026.12.3) is a list
of `ug_uuid`: the units of the sommier not linked to the project. When
present and not empty it gives the warning
`nemeton_vr_contrat_ugf_sans_lien`, which names the `ug_uuid` and, when
`correspondance_ugf` knows them, the matching `id_ugf` (the display
number, not the `ug_id`; its meaning does not change).

From contract 1.1 the `sinistres` resource (claims, spec 076 lot 3) is
read too. The producer (sommieR) writes `exhaustif` (boolean) and
`annees_observees` (number of years, integer \>= 1) on the `sinistres`
resource of the descriptor; the reader also accepts them in the
`contrat` block (the resource wins), and a list of years for
`annees_observees` (counted). An invalid value gives
`nemeton_vr_contrat_colonne`. A 1.0 package stays valid; its `sinistres`
resource is ignored with a warning.
