# Interface proposée — tests d'acceptation de la spec 076 (mission 166)

La spec 076 ne nomme que `bilan_valeur_risque()` (choix C1, « non figé »). Les
missions 168 à 176 **suivent cette interface** ; si elles la changent, elles
changent d'abord ce fichier et `outils.R`, dans la même PR. Tout ce qui suit est
une proposition de testeur, pas une décision de sens.

## Fonctions exportées

```r
lire_paquet_flux(chemin)                       # répertoire du paquet (contrat 1.0)
bilan_valeur_risque(inventaire_t1, inventaire_t0 = NULL, flux = NULL,
                    prix = NULL, prix_t0 = NULL, deflateur = NULL,
                    taux_proprietaire = NULL, statut_foret = NULL)
```

* `flux` : chemin d'un paquet (répertoire) ou `NULL` (vue Capital seule).
* `inventaire_*` : tableau du spec § 7 (une ligne par tige en plein, par placette
  et classe en échantillon).
* `prix` / `prix_t0` : `data.frame(essence, prix_eur_m3, annee_prix)` (saisie libre ;
  `annee_prix` facultative, défaut année de `t1`). `prix_t0` = grille datée de `t0`.
* `deflateur` : `data.frame(annee, indice, serie_id, source)` ; défaut = IPC INSEE
  de `inst/extdata/deflateur_ipc.csv`.
* `taux_proprietaire` : proportion/an dans [0 ; 0,20]. `statut_foret` : `"privee"`/`"publique"`.

## Valeur de retour de `bilan_valeur_risque()` (liste)

| Élément | Contenu |
|---|---|
| `statut` | `complet`, `indicatif`, `sans_second_inventaire`, `sans_flux`, `sans_flux_en_periode` |
| `periode` | liste `t0`, `t1` (Date), `duree_ans` |
| `bilan` | liste : `recettes_gestion_eur`, `depenses_gestion_eur`, `subventions_eur`, `solde_gestion_sans_aide_eur`, `solde_gestion_avec_aide_eur`, `variation_capital_eur`, `bilan_sans_aide_eur`, `bilan_avec_aide_eur`, `bilan_sans_aide_eur_ha_an`, `bilan_avec_aide_eur_ha_an`, `investissements_durables_eur`, `avantage_habitants_eur`, `depenses_par_ligne` (liste nommée `travaux`, `gestion`, `impots`, `assurances`, `autres`) |
| `solde_tresorerie_eur` | solde de flux sans second inventaire (jamais appelé bilan) |
| `capital` | liste : `vc_t0_eur`, `vc_t1_eur`, `vc_partiel_eur`, `essences_sans_prix`, `surface_ha`, `par_classe` (data.frame `id_ugf`, `inventaire` = `t0`/`t1`, `essence`, `classe_diametre_cm`, `niveau` = `arbre`/`classe`, `volume_m3`, `valeur_eur`) |
| `comptes_actifs` | liste : `ouverture`, `croissance`, `prelevements`, `pertes` (NA au lot 1), `reevaluation` (NA sans `prix_t0`), `cloture` (euros de `t1`) |
| `fourchette` | liste : `vc_t0`, `vc_t1`, `variation_capital`, `bilan_sans_aide` (chacun `c(bas, haut)` à 95 %) ; `NULL` si en plein ou plan inconnu |
| `prix` | data.frame `essence`, `classe_diametre_cm`, `prix_eur_m3`, `source` (`saisie`, `ventes_foret`, `reference_ffb`, `reference_onf`), `annee_prix`, `provisoire`, `estime` (TRUE = « prix réel estimé ») |
| `taux` | liste `valeur`, `source` (`vocation`/`proprietaire`) |
| `deflateur` | liste `serie_id`, `source`, `annee_base` |
| `ugf_exclues` | `id_ugf` présentes d'un seul côté |
| `flux_non_repartis_eur` | somme des flux à l'échelle forêt gardés non répartis |
| `ventes_sans_lot_recentes` | data.frame des `id_flux` de ventes `bois_sur_pied` sans lot dans les deux ans avant `t1` |
| `par_ugf` | data.frame du bilan par UGF (`id_ugf`, `variation_capital_eur`, `flux_eur`) |

## Classes de condition

Données par la spec ou le contrat : `nemeton_vr_periode_invalide`,
`nemeton_vr_taux_invalide`, `nemeton_vr_deflateur_manquant`,
`nemeton_vr_surface_changee`, `nemeton_vr_poste_de_repli`,
`nemeton_vr_vente_non_exploitee_excedent`, `nemeton_vr_prix_moyen_toutes_classes`,
`nemeton_vr_tva_inconnue`, `nemeton_vr_contrat_{version,colonne,sens,montant,monnaie,unite,doublon,date,foret,correction,ugf,poste_inconnu,volume_incoherent}`.

**Proposées par le testeur** (la spec dit « avertissement » sans classe) :
`nemeton_vr_flux_hors_periode` (T23), `nemeton_vr_flux_non_reparti` (T26),
`nemeton_vr_statut_absent` (T32, T39), `nemeton_vr_prix_absent` (T8),
`nemeton_vr_volume_affouage_absent` (T34), `nemeton_vr_contrat_tiers_ignore` et
`nemeton_vr_contrat_sinistres_ignore` (T29).

## Choix du testeur (à ratifier)

1. **Repli de poste (T38)** : un flux de poste `autres_frais` est compté en dépenses
   de gestion (ligne `autres`) avec `nemeton_vr_poste_de_repli` ; un flux de poste
   `assurances` (poste dédié, présent dans le paquet) va à la ligne `assurances`
   sans avertissement de repli.
2. **Fourchette** : moyenne pondérée par `poids` (ha représentés), variance entre
   placettes **sans correction de population finie**, Student à `n − 1` ddl ; pour le
   bilan, variances sommées, ddl de l'inventaire échantillonné.
3. **Fixtures** : flux écrits en vrai paquet (CSV + `datapackage.json`) dans un
   répertoire temporaire ; `jsonlite` requis (tests sautés sinon).
4. Déflateur de test plat (indice 100) sauf mention ; un test de déflation utilise
   `indice = 100 × 1,1^(année − 2018)`.
5. Jeu d'essai : 2 UGF (`U1` 10 ha, `U2` 20 ha), essence fictive `CHSE`, prix saisi
   80 €/m³, inventaires du 2020-01-01 (`t0`) et du 2025-01-01 (`t1`), durée
   1827 j / 365,25.
