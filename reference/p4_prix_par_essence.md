# Named price vector for the P4 parameters

Turns
[`p4_prix_reference()`](https://pobsteta.github.io/nemeton/reference/p4_prix_reference.md)
into a named numeric vector that can feed `prix$par_essence` of
[`p4_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_parametres.md),
keyed by the species codes that P4 receives in its `species_field` (the
four-letter codes of
[`indicateur_p1_volume()`](https://pobsteta.github.io/nemeton/reference/indicateur_p1_volume.md),
such as `"QUPE"` or `"FASY"`, which
[`enrich_parcels_bdforet()`](https://pobsteta.github.io/nemeton/reference/enrich_parcels_bdforet.md)
fills from BD Foret).

## Usage

``` r
p4_prix_par_essence(
  foret = c("privee", "publique"),
  categorie = NULL,
  approchee = TRUE
)
```

## Arguments

- foret:

  `"privee"` or `"publique"`.

- categorie:

  Category to keep; `NULL` for the default of `foret`.

- approchee:

  If `TRUE` (default), keep the approximate correspondences (Laricio
  pine to `"PINI"`).

## Value

A named numeric vector (EUR per cubic metre), names being species codes.

## Details

The correspondence between the keys of the source and these codes is the
file `inst/extdata/p4_prix_essences.csv`, with the ESPAR code of the IFN
as pivot. A source species may stand for several codes (oak gives
`"QURO"` and `"QUPE"`). It is `"exacte"` when the two nomenclatures name
the same taxon, `"approchee"` otherwise: the Laricio pine price goes to
`"PINI"`, which is the Austrian black pine (decision of Pascal,
2026-11-29: the price applies to pines). Approximate correspondences are
kept by default; `approchee = FALSE` drops them. Species with no code
(Sitka spruce), aggregates ("toutes_essences", "taillis_feuillus") and
species absent from the source (larch) give no entry: they stay
unpriced, never filled.

The caller chooses the category: by default `"moyenne"` for private
forest and `"total"` for public forest.

## Lifecycle

Experimental: the figures are provisional and renewed every year.

## See also

[`p4_prix_reference()`](https://pobsteta.github.io/nemeton/reference/p4_prix_reference.md),
[`p4_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_parametres.md)

## Examples

``` r
prix <- p4_prix_par_essence("privee")
p <- p4_parametres(surcharge = list(prix = list(provisoire = TRUE,
                                                par_essence = as.list(prix))))
length(p$prix$par_essence)
#> [1] 12
```
