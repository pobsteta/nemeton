# Fiche indicateur P4 - Rendement net du risque

> **Document de référence** — Néméton (package cœur), 2026-12-20. Spec
> 072. **Toutes les valeurs économiques de P4 (taux exigés, probabilités
> d’aléas, parts perdues, plafond du score) sont provisoires**
> (`provisoire: true` dans `inst/extdata/p4_parametres.yml`) : elles ne
> sont ni calibrées ni sourcées. Seuls les prix de
> `inst/extdata/p4_prix_reference.csv` ont une source.

------------------------------------------------------------------------

## 1. Carte d’identité

| Élément | Valeur |
|----|----|
| Code | `P4` |
| Nom long / colonne | `indicateur_p4_rendement_net` (colonne `P4`, score radar `P4_norm`) |
| Nom affiché | « Rendement net du risque » (FR), « Net yield after hazards » (EN) |
| Famille | **P — Production & Économie** |
| Statut | **Conditionnel** : calculé seulement avec une vocation et des prix (ou capital et gain fournis), comme B4, R5 ou T3 |
| Grandeur mesurée | Rendement annuel du capital sur pied, net des pertes attendues dues aux aléas |
| Unité brute | **proportion par an** (0,03 = 3 %/an), peut être négative |
| Sens | Haut = favorable |
| Normalisation | **règle dédiée** : `arrondi(100 × P4 / plafond_score)` borné à \[0, 100\] ; plafond 0,06 par défaut (6 %/an, provisoire) |
| Fonction | [`indicateur_p4_rendement_net()`](https://pobsteta.github.io/nemeton/reference/indicateur_p4_rendement_net.md) — `R/indicateur_p4_rendement_net.R` |

## 2. Ce que P4 mesure

Pour chaque unité de gestion (UGF), P4 répond à : *« que rapporte le
capital sur pied par an, une fois retirées les pertes que les aléas lui
font subir en moyenne ? »* Puis il compare ce rendement au **taux exigé
par la vocation** de l’UGF (production, mixte, protection, accueil,
naturalité).

Deux cas à ne pas confondre :

- **colonne `vocation` absente** (ou ni capital et gain, ni `P1` et
  `P2`) : P4 n’est pas calculé, `P4 = NA` et
  `p4_status = "skipped_no_p4_source"`. Les projets existants gardent
  ainsi leur score de famille P à l’identique ;
- **vocation manquante sur une ligne** : P4 est calculé (rendement net)
  pour cette ligne, mais `p4_taux_exige`, `p4_ecart` et `p4_decision`
  valent `NA`.

## 3. Méthode et formules

    rendement_brut   = gain_valeur / capital
    perte_i          = p_max_i x (1 - Ri_norm / 100) x part_perdue_i
    pertes_attendues = perte_saisie, ou somme des perte_i
    rendement_net    = rendement_brut - pertes_attendues          (= P4)
    ecart            = rendement_net - taux_exige[vocation]

- `capital` (EUR/ha) et `gain_valeur` (EUR/ha/an) sont fournis, ou
  **calculés** quand les colonnes manquent mais que `P1` et `P2` sont
  présents : `capital = P1 × prix`, `gain = P2 × prix` (prix en EUR/m³
  par essence).
- Sans prix pour l’essence : capital et gain `NA` (avertissement
  `nemeton_p4_prix_absent`), jamais une valeur par défaut.
- Si `P2` est un indice de station en mètres
  (`p2_status = "indice_station_m"`) et non un accroissement annuel, le
  gain est `NA` (avertissement).
- Un capital manquant, nul ou négatif donne `P4 = NA`.
- `perte_saisie` (colonne optionnelle, proportion/an) **remplace** les
  pertes calculées pour les lignes où elle est renseignée.

### Aléas pris en compte

| Aléa | Score lu | `p_max` | `part_perdue` | Portée |
|----|----|----|----|----|
| Incendie | `R1_norm` | 0,01 | 0,80 | localisée |
| Tempête | `R2_norm` | 0,02 | 0,50 | systémique |
| Sécheresse et sanitaire | `min(R3_norm, R5_norm)` si `R5_norm` existe, sinon `R3_norm` | 0,03 | 0,40 | systémique |
| Abroutissement | `R4_norm` | 0,02 | 0,10 | localisée |

(valeurs **provisoires**). Les scores R sont lus sous leur forme
**normalisée** (0–100, haut = bon, spec 048). Une colonne brute `Ri`
sans `Ri_norm` est refusée (`nemeton_p4_colonne_brute`) ; si les deux
existent, `Ri_norm` doit être celle de
[`normalize_indicator()`](https://pobsteta.github.io/nemeton/reference/normalize_indicator.md)
(`nemeton_p4_norm_incoherent`), car
[`normalize_indicators()`](https://pobsteta.github.io/nemeton/reference/normalize_indicators.md)
par lot n’inverse pas les scores de risque.

### Taux exigés par vocation (provisoires)

| Vocation   | Taux exigé | Si l’écart est négatif |
|------------|------------|------------------------|
| production | 3 %        | recolter               |
| mixte      | 2 %        | recolter               |
| protection | 1 %        | surveiller             |
| accueil    | 1 %        | surveiller             |
| naturalité | 0 %        | surveiller             |

Les valeurs de code sont écrites **sans accent** : `production`,
`mixte`, `protection`, `accueil`, `naturalite` ; `recolter`,
`surveiller`. Une vocation hors de cette liste, y compris `naturalité`
accentué, arrête le calcul (`nemeton_p4_vocation_inconnue`).

### Décision

Avec un seuil de 0,5 point (`seuil_decision`, provisoire) :
`ecart > seuil` → `capitaliser` ; `|ecart| ≤ seuil` → `equilibre` ;
`ecart < -seuil` → la lecture de la vocation (`recolter` ou
`surveiller`).

## 4. Données et paramètres

| Entrée | Rôle |
|----|----|
| `vocation` | obligatoire (sinon P4 non calculé) |
| `capital`, `gain_valeur` | fournis, ou calculés depuis `P1`, `P2` et les prix |
| `species` | essence, clé de recherche des prix |
| `R1_norm` à `R4_norm` (+ `R5_norm`) | scores d’aléas, haut = bon |
| `perte_saisie` | optionnelle, remplace les pertes calculées |
| `ndp` | optionnelle : sans NDP connu, ou NDP \< 3, `p4_signal_seulement = TRUE` |

**Prix**
([`p4_prix_reference()`](https://pobsteta.github.io/nemeton/reference/p4_prix_reference.md),
[`p4_prix_par_essence()`](https://pobsteta.github.io/nemeton/reference/p4_prix_par_essence.md))
: prix de vente des bois sur pied, en EUR/m³.

- **Forêt privée** : France Bois Forêt, Observatoire économique,
  indicateur 2026 (prix 2025), catégorie « moyenne ». Réutilisation
  autorisée par France Bois Forêt.
- **Forêt publique** : ONF, ventes d’automne 2024 ; Généré B. (2025),
  *Les ventes de bois des forêts publiques en 2024*, Revue forestière
  française 76(4), annexe 1, p. 388, licence CC BY 4.0. Par catégorie de
  diamètre (par exemple `30_45`, `50_et_plus` pour le chêne), avec une
  ligne `total`.
- La correspondance entre les essences de la source et les codes à 4
  lettres reçus par P4 est dans `p4_prix_essences.csv`. Elle est «
  exacte » ou « approchée » (le prix du pin laricio va à `PINI`,
  décision de Pascal du 2026-11-29). Les agrégats, le mélèze et l’épicéa
  de Sitka restent sans prix : ils ne sont jamais complétés.
- **Le fichier de paramètres livré ne contient aucun prix**
  (`par_essence: {}`) : un projet les fournit en surcharge, par exemple
  `p4_parametres(surcharge = list(prix = list(par_essence = as.list(p4_prix_par_essence("privee")))))`.

## 5. Colonnes rendues

`P4`, `P4_norm`, `p4_rendement_brut`, `p4_capital`, `p4_gain_valeur`,
`p4_perte_<aléa>`, `p4_pertes_attendues`, `p4_rendement_geometrique`,
`p4_taux_exige`, `p4_ecart`, `p4_decision`, `p4_alea_dominant`,
`p4_signal_seulement`, `p4_ndp`, `p4_status` (`calculated`, `na_input`
ou `skipped_no_p4_source`).

## 5 bis. Le calcul par niveau NDP

Capital et gain selon la précision des données (spec 072 § 4). P4 hérite
du NDP **le plus faible** de ses entrées ; en dessous du NDP 3, ou NDP
inconnu, `p4_signal_seulement = TRUE`.

| NDP | Capital K | Gain ΔK | Usage de P4 |
|----|----|----|----|
| 0 | `P1` (m³/ha) × prix moyen par essence | `P2` (m³/ha/an) × prix moyen | signal, repérage |
| 1 | `P1` avec hauteur du CHM × prix moyen | `P2` par indice de station | classement relatif |
| 2 | tiges détectées par drone, hauteur par arbre | idem | zones exposées dans l’UGF |
| 3 | inventaire : volume par essence, catégorie de diamètre et qualité × prix par qualité | accroissement mesuré par comparaison d’inventaires | **décision** |
| 4 | jumeau numérique | croissance simulée arbre par arbre | décision par arbre |

Dans le cœur,
[`indicateur_p4_rendement_net()`](https://pobsteta.github.io/nemeton/reference/indicateur_p4_rendement_net.md)
calcule capital et gain depuis `P1`, `P2` et les prix, ou lit les
colonnes `capital` et `gain_valeur` fournies (c’est ainsi qu’un niveau
plus fin les alimente).

## 5 ter. Pièges

1.  **`P2` en mode sylvoécorégion** : c’est une production régionale,
    pas l’accroissement de l’UGF. À NDP 0, le rendement brut est un
    **ordre de grandeur** : sur Marsannay, `P2` est identique sur toutes
    les UGF, donc les écarts de rendement entre UGF viennent du prix et
    des aléas, pas de la croissance.
2.  **Valeur accentuée** : `naturalité` au lieu de `naturalite` arrête
    le calcul (`nemeton_p4_vocation_inconnue`).
3.  **Colonne R brute sans `_norm`** : refusée (voir § 3), pour ne pas
    lire un score « haut = risque » comme « haut = bon ».
4.  **Score élevé ≠ objectif atteint** : voir § 6.

## 6. Lecture

- **100** : le rendement net atteint au moins 6 %/an (plafond 0,06,
  provisoire) ; entre 0 et 100, le score est proportionnel. Le score ne
  dit **pas** si l’UGF atteint son taux exigé : c’est le rôle de
  `p4_ecart` et de `p4_decision`.
- **0** : rendement net nul ou négatif (les pertes attendues dépassent
  le gain). Seul 0 a ce sens ; un score bas mais positif est un faible
  rendement.
- `p4_alea_dominant` désigne l’aléa qui pèse le plus dans les pertes.
- **Échelle de la forêt** (hors score P4) :
  [`p4_synthese_foret()`](https://pobsteta.github.io/nemeton/reference/p4_synthese_foret.md)
  (rendement net pondéré par le capital, part du capital en écart
  négatif, pertes attendues en EUR/an),
  [`p4_ruine_foret()`](https://pobsteta.github.io/nemeton/reference/p4_ruine_foret.md)
  (perte en cas de sinistre majeur, concentration, rendement
  géométrique) et
  [`p4_pareto()`](https://pobsteta.github.io/nemeton/reference/p4_pareto.md)
  (front de Pareto).

## 7. Limites

1.  **Valeurs provisoires** : taux exigés, `p_max`, `part_perdue`, seuil
    et plafond ne sont pas calibrés. Le classement entre UGF est plus
    fiable que le niveau absolu.
2.  **Pas de prix, pas de P4** : sans prix par essence (ou capital et
    gain fournis), l’indicateur reste `NA`. Les prix sont des moyennes
    nationales annuelles, pas des prix de lot.
3.  **Dépend des scores R** : P4 hérite des limites de R1 à R5. Les
    pertes sont une espérance annuelle, pas un scénario de crise ; le
    risque de ruine est traité à part
    ([`p4_ruine_foret()`](https://pobsteta.github.io/nemeton/reference/p4_ruine_foret.md))
    et n’entre pas dans `P4`.
4.  **Précision d’entrée** : en dessous du NDP 3 (ou NDP inconnu), la
    valeur est un **signal** (`p4_signal_seulement = TRUE`), pas une
    base de décision.
5.  **P2 en mètres** : un indice de station n’est pas un accroissement ;
    le gain est alors `NA`.

## 8. Dans l’application

Dans nemetonshiny, l’indicateur apparaît sous le nom **« Rendement net
du risque »** dans la famille Production ; son infobulle rappelle qu’il
est conditionnel et provisoire, et l’icône de fiche à droite du « i »
ouvre cette page. L’application affiche le **score 0–100** (`P4_norm`),
pas le rendement en %/an. Pour la forêt publique, elle prend le **prix
ONF de la classe de diamètre de chaque UGF**
(`p4_prix_par_essence("publique", categorie = ...)` appelé par
catégorie) ; les essences au prix saisi à la main ou hors ONF gardent
leur prix.

## 9. Références internes

| Sujet | Fichier |
|----|----|
| Fonction P4 | `R/indicateur_p4_rendement_net.R` |
| Paramètres | `inst/extdata/p4_parametres.yml`, `R/p4_parametres.R` |
| Prix | `inst/extdata/p4_prix_reference.csv`, `p4_prix_essences.csv`, `R/p4_prix_reference.R` |
| Forêt, ruine, Pareto | `R/p4_foret.R` |
| Normalisation | `R/normalization.R` (règle dédiée P4) |
| Spec (dont § 4, niveaux NDP) | `specs/072-p4-rendement-net-risque/spec.md` |
