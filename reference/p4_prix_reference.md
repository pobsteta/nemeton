# Reference prices of standing timber, by species (P4)

Returns the table shipped in `inst/extdata/p4_prix_reference.csv`:
standing timber prices in EUR per cubic metre, figure by figure, each
with its source, page, licence and year. Two sources, never mixed:

## Usage

``` r
p4_prix_reference(foret = c("privee", "publique"), categorie = NULL)
```

## Arguments

- foret:

  `"privee"`, `"publique"`, or both (default).

- categorie:

  Optional character vector of categories to keep (for example
  `"moyenne"`, `"total"`, `"50_et_plus"`). `NULL` keeps all.

## Value

A data frame with `essence`, `libelle_fr`, `foret`, `categorie`,
`prix_eur_m3` (numeric), `annee_prix` (integer), `volume_unitaire_m3`
(numeric, private forest only), `source`, `page`, `licence` and `url`.

## Details

- `foret = "privee"`: France Bois Foret, Observatoire economique,
  *Indicateur 2026 du prix de vente des bois sur pied en foret privee*
  (prices of 2025). One price per species, for the reference unit volume
  `volume_unitaire_m3` (category `"moyenne"`). Reuse authorised by
  France Bois Foret.

- `foret = "publique"`: ONF, autumn sales of 2024, annex 1 of Genere B.
  (2025), *Revue forestiere francaise* 76(4), p. 388, licence CC BY 4.0.
  Per species and diameter class (`"50_et_plus"`, `"30_45"`, ...) and a
  `"total"` per species.

The table holds only the published figures. Larch ("meleze"), the
"other" species and roadside prices are absent: no price is invented,
and a missing price stays missing. The figures are yearly and
provisional; the default P4 computation does not use them
(`prix$par_essence` of
[`p4_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_parametres.md)
stays empty). A project picks them, then may edit them.

The `essence` column is the key of the source, in snake case without
accent. P4 looks prices up by the value of the `species` column of the
units (four-letter codes such as `"QUPE"`);
[`p4_prix_par_essence()`](https://pobsteta.github.io/nemeton/reference/p4_prix_par_essence.md)
does the translation.

## Lifecycle

Experimental: the figures are provisional and renewed every year.

## See also

[`p4_prix_par_essence()`](https://pobsteta.github.io/nemeton/reference/p4_prix_par_essence.md),
[`p4_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_parametres.md)

## Examples

``` r
p4_prix_reference("privee")
#>              essence        libelle_fr  foret categorie prix_eur_m3 annee_prix
#> 1              chene             Chêne privee   moyenne         190       2025
#> 2              hetre             Hêtre privee   moyenne          49       2025
#> 3              frene             Frêne privee   moyenne         155       2025
#> 4        chataignier       Châtaignier privee   moyenne          97       2025
#> 5            douglas           Douglas privee   moyenne          93       2025
#> 6      epicea_commun     Épicéa commun privee   moyenne          69       2025
#> 7       epicea_sitka   Épicéa de Sitka privee   moyenne          65       2025
#> 8      sapin_pectine     Sapin pectiné privee   moyenne          53       2025
#> 9       pin_maritime      Pin maritime privee   moyenne          53       2025
#> 10       pin_laricio       Pin laricio privee   moyenne          45       2025
#> 11     pin_sylvestre     Pin sylvestre privee   moyenne          44       2025
#> 12          peuplier          Peuplier privee   moyenne          62       2025
#> 13   toutes_essences   Toutes essences privee   moyenne          86       2025
#> 14 toutes_resineuses Toutes résineuses privee   moyenne          69       2025
#>    volume_unitaire_m3
#> 1                1.70
#> 2                1.70
#> 3                1.50
#> 4                1.00
#> 5                1.20
#> 6                0.90
#> 7                1.10
#> 8                1.75
#> 9                1.25
#> 10               0.40
#> 11               0.80
#> 12               1.35
#> 13                 NA
#> 14                 NA
#>                                                                                                                        source
#> 1  France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 2  France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 3  France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 4  France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 5  France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 6  France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 7  France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 8  France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 9  France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 10 France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 11 France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 12 France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 13 France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#> 14 France Bois Forêt, Observatoire économique, Indicateur 2026 du prix de vente des bois sur pied en forêt privée (prix 2025)
#>     page
#> 1  12-13
#> 2  14-15
#> 3     16
#> 4     18
#> 5  20-21
#> 6  22-23
#> 7  24-25
#> 8  26-27
#> 9  28-29
#> 10 30-31
#> 11 32-33
#> 12 34-35
#> 13    10
#> 14    10
#>                                                                                          licence
#> 1  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 2  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 3  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 4  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 5  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 6  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 7  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 8  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 9  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 10 Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 11 Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 12 Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 13 Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#> 14 Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29)
#>                                                                                    url
#> 1  https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 2  https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 3  https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 4  https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 5  https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 6  https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 7  https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 8  https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 9  https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 10 https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 11 https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 12 https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 13 https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
#> 14 https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf
p4_prix_reference("publique", categorie = "total")
#>            essence                    libelle_fr    foret categorie prix_eur_m3
#> 1            chene                         Chêne publique     total       282.0
#> 2            hetre                         Hêtre publique     total        53.2
#> 3    sapin_pectine                         Sapin publique     total        43.8
#> 4    epicea_commun                        Épicéa publique     total        46.9
#> 5    pin_sylvestre                 Pin sylvestre publique     total        30.2
#> 6     pin_maritime                  Pin maritime publique     total        47.7
#> 7 taillis_feuillus              Taillis feuillus publique     total        15.7
#> 8  toutes_essences Toutes essences et catégories publique     total        78.0
#>   annee_prix volume_unitaire_m3
#> 1       2024                 NA
#> 2       2024                 NA
#> 3       2024                 NA
#> 4       2024                 NA
#> 5       2024                 NA
#> 6       2024                 NA
#> 7       2024                 NA
#> 8       2024                 NA
#>                                                                                                                                                                      source
#> 1 Généré B., Les ventes de bois des forêts publiques en 2024, Revue forestière française 76(4), 2025, annexe 1 (prix moyens des bois sur pied en bloc aux ventes d'automne)
#> 2 Généré B., Les ventes de bois des forêts publiques en 2024, Revue forestière française 76(4), 2025, annexe 1 (prix moyens des bois sur pied en bloc aux ventes d'automne)
#> 3 Généré B., Les ventes de bois des forêts publiques en 2024, Revue forestière française 76(4), 2025, annexe 1 (prix moyens des bois sur pied en bloc aux ventes d'automne)
#> 4 Généré B., Les ventes de bois des forêts publiques en 2024, Revue forestière française 76(4), 2025, annexe 1 (prix moyens des bois sur pied en bloc aux ventes d'automne)
#> 5 Généré B., Les ventes de bois des forêts publiques en 2024, Revue forestière française 76(4), 2025, annexe 1 (prix moyens des bois sur pied en bloc aux ventes d'automne)
#> 6 Généré B., Les ventes de bois des forêts publiques en 2024, Revue forestière française 76(4), 2025, annexe 1 (prix moyens des bois sur pied en bloc aux ventes d'automne)
#> 7 Généré B., Les ventes de bois des forêts publiques en 2024, Revue forestière française 76(4), 2025, annexe 1 (prix moyens des bois sur pied en bloc aux ventes d'automne)
#> 8 Généré B., Les ventes de bois des forêts publiques en 2024, Revue forestière française 76(4), 2025, annexe 1 (prix moyens des bois sur pied en bloc aux ventes d'automne)
#>   page   licence
#> 1  388 CC BY 4.0
#> 2  388 CC BY 4.0
#> 3  388 CC BY 4.0
#> 4  388 CC BY 4.0
#> 5  388 CC BY 4.0
#> 6  388 CC BY 4.0
#> 7  388 CC BY 4.0
#> 8  388 CC BY 4.0
#>                                                                             url
#> 1 https://revueforestierefrancaise.agroparistech.fr/article/download/9868/51332
#> 2 https://revueforestierefrancaise.agroparistech.fr/article/download/9868/51332
#> 3 https://revueforestierefrancaise.agroparistech.fr/article/download/9868/51332
#> 4 https://revueforestierefrancaise.agroparistech.fr/article/download/9868/51332
#> 5 https://revueforestierefrancaise.agroparistech.fr/article/download/9868/51332
#> 6 https://revueforestierefrancaise.agroparistech.fr/article/download/9868/51332
#> 7 https://revueforestierefrancaise.agroparistech.fr/article/download/9868/51332
#> 8 https://revueforestierefrancaise.agroparistech.fr/article/download/9868/51332
```
