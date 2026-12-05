# Spec 076 — Onglet « Valeur & risque », lot 1 : sommier et capital

* **Statut** : brouillon rédigé par la mission 161 (2026-12-05), à critiquer puis à valider par Pascal (porte n° 1). Aucun code.
* **Source** : brief `nemetonplateforme/pilotage/briefs/brief-nemetonplateforme-onglet-economique.md`, en particulier la section 0 (existant P4) et la section **11 bis** (neuf décisions de Pascal du 2026-12-05, qui font foi ; citées ici « décision N »).
* **Compagnon** : `contrat-flux.md` (contrat d'échange des flux entre `sommieR` et `nemeton`).
* **Portée** : lot 1 seulement. Les lots 2 à 4 sont nommés en § 11.

## 1. Besoin

Donner à la plateforme un **bilan complet de gestion** : ce que la forêt a rapporté et coûté (recettes − dépenses) **plus** ce que son capital sur pied a gagné ou perdu entre deux inventaires. Aujourd'hui les deux moitiés existent séparément et ne se rejoignent nulle part : le sommier dit la trésorerie, P4 dit le capital. Un propriétaire qui a vendu pour 20 000 € de bois et vu son capital baisser de 25 000 € a décapitalisé ; la trésorerie seule ne le montre pas.

Décision 1 : l'onglet est distinct, nommé « Valeur & risque » (son affichage relève de `nemetonshiny`, hors de cette spec).

## 2. Ce qui existe

Lecture du 2026-12-05 (`nemeton` 2026.12.3.9000, `sommieR` `origin/main`).

| Élément | Où | Rôle pour le lot 1 |
|---|---|---|
| `indicateur_p4_rendement_net()` | `R/indicateur_p4_rendement_net.R:134` | Rendement net par UGF ; sort `p4_capital` (€/ha) et `p4_gain_valeur` (€/ha/an), `p4_taux_exige`, `p4_decision`. Capital lu en colonne ou calculé `P1 × prix` |
| `.p4_capital_gain()` | `R/indicateur_p4_rendement_net.R:264` | `capital = P1 × prix`, `gain = P2 × prix` ; un prix absent donne `NA` et un avertissement `nemeton_p4_prix_absent` |
| `.p4_prix()` | `R/indicateur_p4_rendement_net.R:67` | Prix lu uniquement dans `prix$par_essence` des paramètres, clé = code d'essence de la colonne `species` |
| `p4_synthese_foret()` | `R/p4_foret.R:24` | Capital total (€), pertes attendues (€/an), part du capital à écart négatif, à l'échelle forêt |
| `p4_ruine_foret()`, `p4_pareto()` | `R/p4_foret.R:82`, `:145` | Risque de ruine et front de Pareto (lots suivants) |
| `p4_parametres()` | `R/p4_parametres.R:27` | Lecture/surcharge de `inst/extdata/p4_parametres.yml` |
| `taux_exige` par vocation | `inst/extdata/p4_parametres.yml:16-20` | production 0,03 ; mixte 0,02 ; protection 0,01 ; accueil 0,01 ; naturalité 0,00 (tous provisoires) |
| Aléas (`p_max`, `part_perdue`) | `inst/extdata/p4_parametres.yml:11-14` | Risque, lot 3 |
| `prix: par_essence: {}` | `inst/extdata/p4_parametres.yml:23-25` | Aucun prix par défaut, volontairement (spec 072 § 0.3) |
| `p4_prix_reference()` | `R/p4_prix_reference.R:58` | France Bois Forêt (privé, un prix par essence, catégorie `moyenne`) ; ONF (public, par classe de diamètre, `total`) ; jamais appliquée par défaut |
| `p4_prix_par_essence()` | `R/p4_prix_reference.R:111` | Traduit la clé de la source vers les codes à quatre lettres de `species` |
| Spec 072 | `specs/072-p4-rendement-net-risque/spec.md` § 4 (capital et gain selon le NDP), § 6 (sorties), § 7 (synthèse) | Fait foi pour le capital |
| `sommier_bilan_financier()` | `sommieR/R/comptabilite.R:63` | `exercice`, `recettes_eur`, `depenses_eur`, trois rubriques de dépense, `bois_delivres_eur`, `solde_eur`, `solde_cumule_eur`, par forêt ; vue SQL `v_bilan_financier` |
| `SOMMIER_POSTES_COMPTABLES` | `sommieR/R/registre7.R:30` | 19 postes : 7 recettes (`bois_sur_pied`, `bois_faconnes`, `bois_delivres`, `chasse_peche`, `concessions`, `subventions`, `autres_produits`), 12 dépenses |
| `registre7_ecriture()` | `sommieR/R/registre7.R:114` | Une écriture : `poste`, `exercice`, `montant_eur` **positif** (le sens vient du poste), `quantite` + `unite`, `tiers`, `reference`, `libelle`, `dispositif_fiscal`, `observations`. **Ni date d'opération, ni essence, ni parcelle** |

## 3. Ce qui manque

1. **Aucun lien** entre le bilan financier du sommier et le capital de P4 : pas de fonction de bilan complet.
2. **Pas de période** : P4 est un instantané ; rien ne compare deux inventaires.
3. **Pas de taux propriétaire** : seul `taux_exige` par vocation existe (décision 2).
4. **Pas de prix issus des ventes réelles** : `.p4_prix()` ne lit que `par_essence` ; `p4_prix_reference()` n'est branchée à rien par défaut (décision 4).
5. **Pas de format d'entrée des flux** : le sommier n'exporte rien que `nemeton` sache lire, et son registre 7 n'a ni essence ni date d'opération (voir `contrat-flux.md`).
6. **Capital à une maille plus fine que l'UGF** : P4 prend un capital par UGF (€/ha) ; le bilan par essence et classe de diamètre demande l'inventaire (décision 8).

## 4. Calcul du bilan

### 4.1 Formule

Pour une période [`t0`, `t1`] délimitée par deux inventaires et une forêt de surface `S` (ha) :

```
bilan_eur         = recettes_eur − depenses_eur + (Vc_t1 − Vc_t0)
duree_ans         = (t1 − t0) en jours / 365,25
bilan_eur_ha_an   = bilan_eur / S / duree_ans
```

* `Vc` = valeur de consommation (€) = Σ prix unitaire × volume, sur tout l'inventaire (brief § 3).
* **Prix constants** (brief § 10) : `Vc_t0` et `Vc_t1` sont évalués avec **la même grille de prix** (celle de `t1`, la plus récente). L'effet des cours s'affiche à part : `effet_prix_eur = Vc_t1(prix t1) − Vc_t1(prix t0)`, calculé seulement si une grille de `t0` est fournie, sinon `NA`.
* Pas de double compte : une vente sort du bois du capital (`Vc` baisse) et entre en recette ; les deux se compensent, il est donc juste de les additionner. Le taux de prélèvement (volume prélevé / accroissement, lot 2) n'est pas calculé ici.
* `recettes_eur` et `depenses_eur` : sommes des flux du contrat dont la date tombe dans la période (§ 4.2). Le montant du contrat est toujours positif, le sens vient de `sens`.

### 4.2 Période et alignement sur les exercices

Le registre 7 de `sommieR` ne porte qu'un **exercice** (année entière), pas de date d'opération. Règle retenue (valeur la plus prudente, voir § 12 · choix C2) :

* le flux porte `date_operation` si elle est connue (contrat § 3) : il est compté si `t0 < date_operation ≤ t1` ;
* sinon il porte seulement son `exercice`, supposé couvrir du 1ᵉʳ janvier au 31 décembre : il est compté **seulement si l'exercice tient entièrement dans la période** ;
* un exercice qui chevauche une borne sans la dépasser est **exclu** et signalé (`bilan_statut = "periode_partielle"`, liste des exercices écartés) ; jamais de prorata silencieux.

### 4.3 Sorties

Une fonction de bilan (nom proposé `bilan_valeur_risque()`, snake_case NMT ; nom à confirmer à la relecture) rend une liste :

| Champ | Type, unité |
|---|---|
| `recettes_eur`, `depenses_eur`, `solde_flux_eur` | numérique, € sur la période |
| `variation_capital_eur` | numérique, € à prix constants ; `NA` sans second inventaire |
| `bilan_eur`, `bilan_eur_ha_an` | numérique ; `NA` si `variation_capital_eur` est `NA` |
| `effet_prix_eur` | numérique ou `NA` |
| `periode` | `t0`, `t1`, `duree_ans` |
| `taux` | `valeur`, `source` (§ 5) |
| `prix_source` | par essence : `source` (§ 6) et `provisoire` (logique) |
| `bilan_statut` | `complet`, `sans_second_inventaire`, `sans_flux`, `periode_partielle` |
| `niveau_calcul` | `arbre` ou `classe` (§ 7) |
| `capital_par_classe` | tableau essence × classe de diamètre : `volume_m3`, `prix_eur_m3`, `vc_eur`, `prix_source` |
| `avertissements` | texte, jamais silencieux |

### 4.4 Cas sans second inventaire

Un seul inventaire : `Vc_t1` existe, `Vc_t0` non. Le bilan complet **n'est pas calculé** (`bilan_eur = NA`, `bilan_statut = "sans_second_inventaire"`). La fonction rend quand même le capital (`Vc_t1`) et, si des flux sont fournis, le solde de flux sur les exercices complets disponibles, **étiqueté « solde de trésorerie », jamais « bilan »**. Raison : brief § 9, seul le niveau « deux inventaires comparables et sommier renseigné » donne un bilan réel.

## 5. Taux (décision 2)

* Défaut : `taux_exige` de la vocation de l'UGF (`p4_parametres.yml:16-20`).
* Surcharge : un `taux_proprietaire` (proportion/an, un seul pour toute la forêt) **remplace** le taux de vocation de toutes les UGF.
* Le taux effectivement utilisé et sa source (`vocation` ou `proprietaire`) sont **toujours** rendus à côté du résultat (`taux$valeur`, `taux$source`).
* Validation : `0 ≤ taux_proprietaire ≤ 0,20`, au-delà erreur (classe `nemeton_vr_taux_invalide`). Un taux de 3 saisi pour 3 % est refusé, jamais corrigé.
* Le bilan du lot 1 ne dépend pas du taux ; le taux est porté dès le lot 1 parce que la vue Capital l'affiche et que les lots 2 et 3 le consomment (décision 5 : pas de taux par défaut distinct).
* Aucune écriture dans `p4_parametres.yml` : le taux propriétaire est un paramètre d'appel ou de projet (§ 12 · choix C3).

## 6. Prix (décision 4)

Pour chaque essence, ordre de priorité, du plus fort au plus faible :

1. **Saisie libre** (prix fourni explicitement par le propriétaire) ; elle l'emporte toujours ;
2. **Ventes réelles de la forêt** : flux de poste `bois_sur_pied` avec `essence`, `quantite` en m³ et `montant_eur > 0` ; prix = Σ montant / Σ volume des ventes de l'essence. Fenêtre : voir § 12 · Q2 ;
3. **Référence publique** : `p4_prix_reference()` via `p4_prix_par_essence()` (France Bois Forêt pour une forêt privée, ONF pour une forêt publique), **marquée provisoire**.

Une essence sans prix à aucun des trois niveaux : `prix = NA`, `Vc` de l'essence `NA`, avertissement `nemeton_vr_prix_absent` ; elle n'est jamais valorisée à zéro ni à un prix moyen inventé (même règle que spec 072 § 0.3).

**La source est affichée** par essence (`saisie`, `ventes_foret`, `reference_ffb`, `reference_onf`) avec son année et son drapeau `provisoire`.

Seul le poste `bois_sur_pied` donne un prix sur pied. `bois_faconnes` et `bois_delivres` sont des prix de bord de route ou d'affouage : exclus du calcul de prix (valeur prudente).

## 7. Niveau de calcul (décision 8)

* **Inventaire en plein** (`mode_inventaire = "plein"`) : calcul **à l'arbre**, puis regroupement par classe de diamètre (largeur 5 cm, bornes inférieures incluses : 20–24,9 ; 25–29,9 …) **à l'affichage**.
* **Inventaire par échantillonnage** : calcul **à la classe** (essence × classe de diamètre) avec les effectifs ou volumes à l'hectare de la placette ramenés à la surface.
* La fonction reçoit le tableau d'inventaire avec `mode_inventaire` ; mélange plein/échantillonnage dans une même forêt : calcul par UGF selon son mode.
* Tableau d'inventaire attendu par le lot 1 (interne à `nemeton`, hors contrat des flux) :

| Colonne | Type | Unité | Règle |
|---|---|---|---|
| `id_ugf` | texte | | clé de l'UGF ; **identique** à celle du contrat des flux |
| `date_inventaire` | date ISO | | obligatoire |
| `mode_inventaire` | `plein` / `echantillon` | | obligatoire |
| `essence` | texte | | code à quatre lettres de `species` |
| `diametre_cm` (plein) ou `classe_diametre_cm` (échantillon) | numérique | cm | borne inférieure de classe |
| `volume_m3` | numérique ≥ 0 | m³ (par tige en plein ; par hectare en échantillon) | |
| `nb_tiges` | entier ≥ 1 | | 1 en plein |
| `qualite` | texte, facultatif | | réservé lot 2 |

Les inventaires t0 et t1 sont **comparables** si leurs `mode_inventaire`, essences et classes se rapportent à la même surface ; sinon avertissement `nemeton_vr_inventaires_non_comparables` et bilan non calculé.

## 8. Cas sans sommier

Sans flux fournis (`flux = NULL`) : pas d'erreur. L'onglet affiche la **vue Capital** (`Vc`, répartition par essence et classe, source des prix, taux) et **masque le bilan** (`bilan_statut = "sans_flux"`, champs de bilan `NA`). C'est la décision 3 (« se passe du bilan sans sommier ») et la phrase du brief § 9. `nemeton` ne dépend jamais de la présence de `sommieR`.

## 9. Frontière avec P4 et le radar

* Le capital de la vue Capital réutilise la logique de P4 (spec 072 § 4) ; la spec 076 ne **redéfinit pas** `p4_capital`. Si les deux divergent pour une même UGF (prix ou volume différents), c'est un défaut à signaler, voir test T9.
* Les valeurs en euros **restent hors du radar** (brief § 10) : aucun nouvel indicateur de famille, `INDICATOR_FAMILIES` inchangé, aucune des 45 clés ne bouge.
* Aucune rupture de contrat public : toutes les fonctions sont **ajoutées** ; `indicateur_p4_rendement_net()` et `p4_synthese_foret()` gardent leur signature.

## 10. Tests d'acceptation proposés

Fixtures synthétiques construites en test (`data.frame` en dur), sans réseau ni base ; modèle : `tests/testthat/test-indicator-p4-*.R`.

| N° | Cas | Attendu |
|---|---|---|
| T1 | Deux inventaires, flux dans la période, prix constants | `bilan_eur = recettes − dépenses + (Vc_t1 − Vc_t0)` à 1e-9 près, sur un jeu calculé à la main |
| T2 | Vente de 100 m³ à 60 €/m³ et capital qui baisse de 6 000 € | `bilan_eur` = dépenses retranchées seulement (pas de double compte) |
| T3 | Un seul inventaire, flux fournis | `bilan_eur = NA`, `bilan_statut = "sans_second_inventaire"`, `Vc_t1` rendu, solde étiqueté trésorerie |
| T4 | `flux = NULL` | pas d'erreur, `bilan_statut = "sans_flux"`, capital rendu |
| T5 | Flux d'exercice seul qui chevauche `t0` | exercice exclu, `periode_partielle`, exercice listé en avertissement |
| T6 | Flux avec `date_operation` à la borne `t0` et à la borne `t1` | `t0` exclu, `t1` inclus |
| T7 | Priorité des prix : saisie + ventes + référence pour trois essences | chaque essence reçoit la bonne source ; la source est rendue |
| T8 | Essence sans prix nulle part | `Vc` `NA`, avertissement `nemeton_vr_prix_absent`, jamais 0 |
| T9 | Capital de la vue Capital contre `p4_capital` pour un jeu P4 existant | égaux à 1e-6 |
| T10 | `taux_proprietaire = 0,025` | remplace le taux de vocation pour toutes les UGF ; `taux$source = "proprietaire"` |
| T11 | `taux_proprietaire = 3` | erreur `nemeton_vr_taux_invalide` |
| T12 | Inventaire en plein contre échantillonnage | niveau `arbre` regroupé en classes contre niveau `classe` ; mêmes classes à l'affichage |
| T13 | Prix constants : grille t0 fournie | `effet_prix_eur` calculé ; absente, `NA` |
| T14 | Validation du contrat (colonne manquante, sens inconnu, montant négatif, version majeure inconnue) | erreurs de classe `nemeton_vr_contrat_*` (liste dans `contrat-flux.md` § 6) |
| T15 | Aucune dépendance : `DESCRIPTION` de `nemeton` sans `sommieR` ; fixtures sans appel à `sommieR` | vérifié par test sur `DESCRIPTION` |
| T16 | Régression : `indicateur_p4_rendement_net()` et `p4_synthese_foret()` inchangés | tests P4 existants verts |

Un `testeur` écrit les tests d'acceptation à partir de cette spec, sans lire l'implémentation.

## 11. Perspective : lots 2 à 4 (une ligne chacun)

* **Lot 2 — Production de valeur** : accroissement en valeur δ, décomposition prix / volume, taux de fonctionnement δ/Vc, taux de prélèvement.
* **Lot 3 — Risque** : capital exposé, règle `δ/Vc > r + λ(1 − s)` en fourchette, calage sur IFN par SER et essence puis sur les sinistres constatés (décisions 6 et 7).
* **Lot 4 — Scénarios** : coefficient climatique, test de crise prix + sinistre, simulation, tableau de regret, bilan élargi carbone en € et biodiversité sans monétisation (décision 9).

## 12. Choix tranchés par la mission (réversibles)

Pascal a délégué les questions de détail le 2026-11-18 ; chaque choix suit la valeur la plus prudente et la plus réversible. À confirmer à la validation.

* **C1 — Nom et signature** : `bilan_valeur_risque()` est proposé, non figé ; renommable avant code sans conséquence.
* **C2 — Exercice sans date** : compté seulement s'il tient entièrement dans la période, sinon exclu et signalé (pas de prorata).
* **C3 — Taux propriétaire** : paramètre d'appel, pas une clé de `p4_parametres.yml` (aucune migration de fichier de paramètres).
* **C4 — Prix de référence** : jamais appliqués sans que l'appelant le demande explicitement (cohérent avec `p4_parametres.yml:21-22`) ; l'app les propose, marqués provisoires.
* **C5 — Postes de prix** : seul `bois_sur_pied` donne un prix sur pied.
* **C6 — Classes de diamètre** : 5 cm.
* **C7 — Contrat** : CSV + manifeste JSON, version `1.0` (voir `contrat-flux.md`).

## 13. Questions ouvertes (non tranchées)

À arrêter par Pascal ; aucune n'est décidée par cette spec.

* **Q1 — Essence des ventes** : le registre 7 n'a pas de champ essence. `sommieR` doit-il en ajouter un à `registre7_ecriture()` (changement d'une API stable de `sommieR`, hors périmètre de cette mission), ou la déduire des écritures de coupe / prélèvement qui y sont rattachées par `reference` ? Sans réponse, la priorité de prix « ventes réelles » (§ 6, niveau 2) ne peut s'activer que pour les ventes d'une seule essence.
* **Q2 — Fenêtre des ventes** : combien d'années de ventes alimentent le prix de la forêt (la dernière campagne, trois ans glissants) ? Un prix de ventes anciennes peut être pire que la référence de l'année.
* **Q3 — Date d'opération** : `sommieR` peut-il exporter une `date_operation` ? Sinon le bilan ne se calcule qu'entre inventaires alignés sur des exercices entiers (§ 4.2).
* **Q4 — Rattachement à l'UGF** : les écritures de registre 7 sont-elles rattachées à une parcelle ou à une UGF dans `sommieR`, ou seulement à la forêt ? Le contrat prévoit les trois niveaux (forêt, UGF, parcelle) ; si `sommieR` n'a que la forêt, le bilan reste à l'échelle forêt.
* **Q5 — Origine de l'inventaire** : qui fournit à `nemeton` le tableau d'inventaire du § 7 (export de l'application, de `sommieR`, import de fichier) ? Hors contrat des flux, à trancher avant le brief `nemetonshiny`.
* **Q6 — Monnaie** : le contrat fixe l'euro (`EUR`) et refuse tout autre code ; un propriétaire hors zone euro est-il à prévoir ? (Valeur retenue : non, aujourd'hui.)

## Annexe — Découpage proposé du lot 1 en missions d'une phrase

Ordre de release imposé par la décision 3 : `nemeton`, puis `sommieR`, puis `nemetonshiny`.

**`nemeton`** (release en premier)
1. Écrire le lecteur et le validateur du contrat des flux (`contrat-flux.md`), avec les classes d'erreur `nemeton_vr_contrat_*` et leurs tests (T14, T15).
2. Calculer la vue Capital (valeur de consommation par essence et classe, à l'arbre ou à la classe) avec la hiérarchie des prix et l'affichage de la source (T7, T8, T9, T12).
3. Calculer le bilan complet `recettes − dépenses + Δ capital` à prix constants, ses statuts (sans flux, sans second inventaire, période partielle) et le taux propriétaire (T1–T6, T10, T11, T13).
4. Documenter, ajouter NEWS/PLAN, et livrer le brief pour `sommieR` et celui pour `nemetonshiny` (`brief-nemetonshiny.md` à côté de cette spec).

**`sommieR`** (après `nemeton`)
5. Exporter les flux du registre 7 au format du contrat `1.0` (CSV + manifeste), avec la correspondance poste → sens et rubrique, sans dépendre de `nemeton` à l'exécution (Suggests déjà présent seulement).
6. Rattacher l'essence, le volume et, si Q3/Q4 le permettent, la date d'opération et l'UGF aux écritures de vente de bois pour qu'elles alimentent le prix réel.

**`nemetonshiny`** (en dernier)
7. Créer l'onglet « Valeur & risque » (vue Capital, taux affiché et saisissable, prix avec source, bilan) en appelant les fonctions de `nemeton`, textes par i18n.
8. Relire l'export de `sommieR`, le passer à `nemeton`, et masquer le bilan quand il n'y a pas de sommier.
