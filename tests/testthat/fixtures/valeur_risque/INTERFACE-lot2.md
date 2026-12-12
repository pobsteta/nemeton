# Interface proposée — tests d'acceptation du lot 2 (mission 234)

Les tests `test-valeur-risque-lot2-*.R` suivent `spec-lot2.md` (révision 3) §§ 5 et 10. Quand la spec
est muette, le testeur **propose** ce qui suit ; l'implémentation (missions 2 à 5 de l'annexe A) le ratifie
ou le change, en changeant d'abord ce fichier et les tests, dans la même PR.

## Lu tel que la spec le dit
`production_valeur()` (arguments § 5.1), liste § 5.2 : `statut`, `indicatif_raisons`, `mode`, `libelle`,
`periode`, `production$*`, `taux_fonctionnement$*`, `prelevement$*`, `effet_des_cours$*`, `fourchette`,
`par_classe` (`niveau`, `methode_passage`, `gradient`), `reference`, `ecart_reference_mesure_eur_ha_an`,
`capital`. Les raisons de statut sont lues dans `indicatif_raisons` (y compris `tarif_absent`, `tarif_different`,
`gradient_prix_negatif`, `recrutement_non_separe`). Les unités sont celles de la spec (€/ha/an, m³/ha/an ;
`part_composition_pct` en pourcent, 42,288 pour 42,288 %).
`comptes_actifs$*` (T9) est lu sur `bilan_valeur_risque()` : scalaires (ou sommés).

## Propositions du testeur (la spec ne nomme pas)
1. **`reference`** (mode double, T25) : liste portant `delta_eur_ha_an`.
2. **`ecart_reference_mesure_causes`** : vecteur de 3 textes, un par cause (vigueur des arbres sains,
   recrutement, mortalité) ; la spec dit « trois causes listées » sans champ.
3. **`tarif_volume$inventaire`** (T33) : colonne facultative `t0` / `t1` ; deux lignes pour la même essence
   avec des numéros différents donnent `tarif_different` (la spec n'a qu'un argument `tarif_volume`).
4. **Précomptage** (T21) : colonne `precomptage_cm` de l'inventaire (une valeur par inventaire) ; la spec
   (§ 7) parle de « seuils de précomptage » sans nom de colonne.
5. **`qualite`** (T22) : colonne de `prix` (et, par prudence, de l'inventaire) ; ignorée avec
   `nemeton_vr_qualite_ignoree`.
6. **`prelevement$lecture`** : `capitalisation` / `stable` / `decapitalisation` (sans accent, comme T8).
7. Pas testé faute de champ : « écart écrit dans le statut » (T30) ; à nommer à l'implémentation.
8. Les tests sont **sautés** (`skip_si_absent("production_valeur")`) tant que la fonction n'existe pas :
   c'est le « rouge attendu » du dépôt (mission 166).

## Décisions de la reprise 1 (orchestrateur, délégation de Pascal)
9. **D51 — volume par le tarif** : `v(c+5) = volume observé par tige de la classe c × v_tarif(c+5) / v_tarif(c)`.
   Le tarif ne donne que le rapport, aux deux modes, à la classe comme à l'arbre ; c'est la lecture qui donne
   les chiffres de la spec (L2-T30 = 1 570,2857). La phrase du § 4.1 sera corrigée par la première mission de code.
10. **D52 — gradient de prix négatif** : D14 (gardé tel quel, drapeau `gradient_prix_negatif`) prime sur D2 (`NA`) ;
    L2-T29 suit déjà D14.
