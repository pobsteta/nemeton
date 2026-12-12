# Interface proposée — tests d'acceptation de la spec 076 (mission 166)

La spec 076 ne nomme que `bilan_valeur_risque()` (choix C1, « non figé »). Les
missions 168 à 176 **suivent cette interface** ; si elles la changent, elles
changent d'abord ce fichier et `outils.R`, dans la même PR. Tout ce qui suit est
une proposition de testeur, pas une décision de sens.

## Fonctions exportées

```r
lire_paquet_flux(chemin)                       # répertoire du paquet (contrat 1.0)
bilan_valeur_risque(inventaire_t1, inventaire_t0 = NULL, flux = NULL, date_calcul = NULL,
                    prix = NULL, prix_t0 = NULL, deflateur = NULL,
                    taux_proprietaire = NULL, statut_foret = NULL)
```

* `date_calcul` : date de `t1` quand il n'y a **pas** de second inventaire (sans effet sinon,
  `t1` = date du second inventaire). Dans ce cas le seul inventaire (passé en `inventaire_t1`,
  `Vc_t1` rendu) donne le début de fenêtre, et `solde_tresorerie_eur` compte les flux de
  `date_inventaire` (exclue) à `date_calcul` (incluse). Décision de l'orchestrateur.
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
| `comptes_actifs` | liste : `ouverture`, `croissance`, `prelevements`, `pertes` (NA au lot 1), `reevaluation` (NA sans `prix_t0` ; pour mémoire, hors identité), `cloture` (euros de `t1`) |
| `fourchette` | liste : `vc_t0`, `vc_t1`, `variation_capital`, `bilan_sans_aide` (chacun `c(bas, haut)` à 95 %) ; `NULL` si en plein ou plan inconnu |
| `prix` | data.frame `essence`, `classe_diametre_cm`, `prix_eur_m3`, `source` (`saisie`, `ventes_foret`, `reference_ffb`, `reference_onf`), `annee_prix`, `provisoire`, `estime` (TRUE = « prix réel estimé ») |
| `taux` | liste `valeur`, `source` (`vocation`/`proprietaire`) |
| `deflateur` | liste `serie_id`, `source`, `annee_euros` (année de `t1`, année des euros du bilan), `annee_base_indice` (année où l'indice vaut 100) ; deux champs distincts |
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

1. **Repli de poste (T38, décision de l'orchestrateur)** : un flux `autres_frais` reste en
   **gestion** (ligne `autres`) et donne `nemeton_vr_poste_de_repli` ; il n'est **jamais**
   reclassé en investissement. Un flux `equipement` va en **investissements durables**,
   **avec** `nemeton_vr_poste_de_repli` tant que les postes dédiés (`desserte_equipements`…)
   n'existent pas (spec § 4.1, « en attendant, repli sur `equipement` / `autres_frais` avec
   avertissement »). Un flux `assurances` (poste dédié présent) va à sa ligne sans repli.
2. **Fourchette** : moyenne pondérée par `poids` (ha représentés), variance entre
   placettes **sans correction de population finie**. Échantillon simple : Student à `n − 1`
   ddl. **Stratifié : variance Σ W_h² s_h² / n_h (avec deux strates de W_h = 0,5, s_h² = 200,
   n_h = 2 : 50) et Student à `n − L` ddl** (L = nombre de strates). Raison : règle simple,
   exacte quand les n_h et les s_h² sont égaux (Satterthwaite donne alors n − L), prudente
   sinon (Cochran 1977, chap. 5). Bilan : variances de `t0` et `t1` sommées, ddl de
   l'inventaire échantillonné.
3. **Fixtures** : flux écrits en vrai paquet (CSV + `datapackage.json`) dans un
   répertoire temporaire ; `jsonlite` requis (tests sautés sinon).
4. Déflateur de test plat (indice 100) sauf mention ; un test de déflation utilise
   `indice = 100 × 1,1^(année − 2018)`.
5. Jeu d'essai : 2 UGF (`U1` 10 ha, `U2` 20 ha), essence fictive `CHSE`, prix saisi
   80 €/m³, inventaires du 2020-01-01 (`t0`) et du 2025-01-01 (`t1`), durée
   1827 j / 365,25.
6. **Vocation (T10, décision de l'orchestrateur)** : colonne `vocation` du **tableau
   d'inventaire** (une valeur par UGF ; `production`, `mixte`, `protection`, `accueil`,
   `naturalite`), pas de `correspondance_ugf`. `taux$valeur` par défaut = `taux_exige` de la
   vocation (`p4_parametres()`).
7. **`foret_id`** (contrat § 7) : colonne facultative de `flux.csv` ; si elle est présente,
   toutes ses valeurs doivent égaler `contrat.foret_id` du descripteur, sinon
   `nemeton_vr_contrat_foret`.
8. **`datapackage.json`** : déclare les trois ressources `flux`, `prelevements`,
   `correspondance_ugf`, chacune avec un Table Schema minimal (champs, types, `required`,
   `minimum`, `enum`, `primaryKey`). Le lecteur s'appuie sur le descripteur, pas sur les noms
   de fichier. Les fixtures écrivent toujours `prelevements.csv` (en-tête seul s'il n'y a pas
   de lot).
9. **`prix`** ne garde que les classes de diamètre présentes à l'inventaire ; les tests lisent
   `unique(source)` par essence.
10. **Classes d'avertissement ajoutées** : `nemeton_vr_contrat_colonne_inconnue`,
    `nemeton_vr_contrat_correction_orpheline`.
11. **Fenêtres** : deux ans (T35) et trois ans (T36) sont ouvertes à gauche, fermées à droite
    (`t1 − k ans < date ≤ t1`), **en années civiles** : borne = `seq(t1, by = "-2 years", length.out = 2)[2]`
    (resp. `"-3 years"`), pas 730 ou 1 095 jours. Un lot dont `date_exploitation > t1` est non exploité.

## Amendements de la mission 168 (lecteur `lire_paquet_flux()`, décisions de l'orchestrateur)

12. **Lot orphelin** : un lot dont `id_flux` est absent de `flux` est une **erreur** `nemeton_vr_contrat_lot_orphelin` (clé étrangère du descripteur), plus un avertissement.
13. **Lot rattaché à une entrée corrigée** : il suit l'entrée courante (`corrige_id`), sans avertissement ; le retour `ecartes` liste les entrées remplacées.
14. **`sinistres`** : reconnu seulement s'il est déclaré dans `datapackage.json` (`vr_paquet(sinistres = TRUE)` le déclare), jamais par un nom de fichier.
15. **Classes ajoutées** : `nemeton_vr_contrat_exercice_incoherent` (avertissement), `nemeton_vr_contrat_lot_hors_vente` (avertissement : lot rattaché à un poste autre que `bois_sur_pied`, `bois_faconnes`, `bois_delivres`), `nemeton_vr_contrat_doublon` aussi pour `ug_uuid` dupliqué dans `correspondance_ugf`.
16. **Descripteur** : `exporte_le` ISO 8601, `regime_tva` ∈ {`ht`, `ttc`, `inconnu`} et `statut_foret` ∈ {`privee`, `publique`} sont contrôlés (`nemeton_vr_contrat_colonne`) ; `regime_tva` absent ou `inconnu` : `nemeton_vr_tva_inconnue`.

## Amendements de la mission 170 (grille de prix, decisions de l'orchestrateur)

17. **Classes ONF centrees** : les categories ONF (`25_et_moins`, `30_45`, `50_et_plus`, `30_35`, `40_et_plus`, `20_et_moins`, `25_et_plus`) sont des classes de 5 cm centrees (la classe 25 va de 22,5 a 27,5 cm). La classe ONF d'un arbre vaut `5 * round(d / 5)` (demi vers le haut) ; pour un inventaire par classe C6 `[l ; l + 5[`, on prend la classe ONF `l`. Une categorie contient une classe ONF quand celle-ci est dans ses bornes, **bornes incluses** : plus de trou (chene 25 et 45, hetre 35, resineux 20). Le prix `total` de l'essence, avec `nemeton_vr_prix_moyen_toutes_classes`, ne sert que si aucune categorie ne contient la classe (classe inconnue ou non multiple de 5).
18. **Ventes reelles par classe** : une vente porte une classe quand tous les lots de son essence donnent la meme `classe_diametre_cm` ; le prix de classe (au moins 2 ventes) l'emporte sur le prix de l'essence. Sans classe dans les lots, la grille reste par essence.
19. **Classes ajoutees** : `nemeton_vr_essence_sans_correspondance` (avertissement : libelle de producteur absent de `correspondance_essences`, prix `NA`) ; `nemeton_vr_statut_invalide` (erreur : `statut_foret` hors `privee`/`publique`) ; `nemeton_vr_prix_absent` n'est emis que si un statut est connu (sans statut, `nemeton_vr_statut_absent` le dit deja). Annee d'un prix de vente reelle = annee de `t1` (euros constants). La deflation passe par `.vr_deflater()` (mission 169) et ses classes `nemeton_vr_deflateur_{invalide,manquant}`.
20. **Arrondi du demi** (decision de l'orchestrateur) : vers le haut (22,5 donne la classe 25, 27,5 donne 30), conforme a « 22,5 a 27,5 = classe 25 ».
21. **`classe_diametre_cm` des lots** (`prelevements.csv`) : classe ONF centree de 5 cm (usage du cubage), comparee telle quelle a la classe ONF de l'inventaire.
22. **Lots sans correspondance** : un libelle de lot (comme de vente) absent de `correspondance_essences` donne `NA` et `nemeton_vr_essence_sans_correspondance`.

## Amendements de la mission 171 (capital Vc, decisions de l orchestrateur)

23. **Estimateur en echantillon** (spec 4.8) : `Vc = S x moyenne, ponderee par poids, du volume valorise a l hectare des placettes` (S = surface de l UGF ; placettes comptees une fois). Il depend du rapport des poids, pas de leur somme. Interne : `.vr_capital_estimer()` et `.vr_capital_placettes()`, reprises par la fourchette (mission 175).
24. **Plan inconnu** : placettes avec surface mais sans `poids` -> poids egaux (plan autoPondere), `Vc` calcule, retour `indicatif = TRUE`, avertissement `nemeton_vr_plan_inconnu` ; surface de placette inconnue -> volume et `Vc = NA`, meme avertissement (on ne peut pas ramener le volume a l hectare). Le statut `indicatif` du bilan est pose par `bilan_valeur_risque()`.
25. **Classes d erreur ajoutees** : `nemeton_vr_plan_inconnu` (avertissement), `nemeton_vr_inventaire_colonne` (erreur : colonne obligatoire d inventaire absente ou `mode_inventaire` invalide). La classe de prix d une ligne vient de `.vr_prix_classes_inventaire()` ; la classe d affichage est `[l ; l+5[` (C6).

## Amendements de la mission 173 (affouage, decisions de l'orchestrateur)

26. **Prix d'une essence sans classe** (ecriture `bois_delivres` qui porte une essence, ou lot sans `classe_diametre_cm`) : la vraie grille rend toujours une classe des qu'il y a des diametres. Regle : 1) classe exacte du lot si elle est dans la grille ; 2) sinon, si toutes les classes de l'essence ont le meme prix (prix saisi), ce prix, sans avertissement ; 3) sinon moyenne des classes ponderee par le `volume_m3` de l'inventaire de cette essence (moyenne simple des classes si l'inventaire n'a pas de volume, toujours avec l'avertissement), avec `nemeton_vr_prix_moyen_toutes_classes` ; 4) sinon `NA`.
27. **Repli « prix unique »** : une ecriture `bois_delivres` sans essence ni lot est valorisee seulement si la grille n'a qu'un seul prix distinct (T34) ; sinon `avantage_habitants_eur = NA` et `nemeton_vr_affouage_prix_absent`. Aucun prix n'est invente. Sans volume d'inventaire, on garde la moyenne simple des classes, avec l'avertissement (decision de l'orchestrateur, sous delegation). `bilan_valeur_risque()` (mission 176) doit passer l'inventaire a `.vr_affouage(flux, lots, grille, inventaire)` : sans lui, la ponderation retombe sur la moyenne simple.
28. **`nemeton_vr_affouage_prix_absent`** : essence de l'affouage sans prix dans la grille, ou ecriture sans essence ni lot et sans prix unique. Distincte de `nemeton_vr_prix_absent` (grille de prix, T8).

## Amendements de la mission 174 (variation du capital, decisions de l'orchestrateur)

29. **`.vr_variation_capital()`** (`R/vr_variation.R`, interne). Classe ajoutee : `nemeton_vr_prelevement_prix_absent` (avertissement : lot de prelevements ou affouage non valorise ; les prelevements valent `NA`, jamais zero, et la croissance residuelle aussi). Regles : (a) un lot rattache a une ecriture `bois_delivres` de la periode n'est pas recompte : l'affouage entre par `affouage$valeur_sur_pied_eur` ; (b) un lot non exploite rattache a une vente hors periode, ou sans vente, reste sur pied : ni retrait ni prelevement ; (c) une vente `bois_sur_pied` sans lot ne cree pas de prelevement (volume inconnu, absorbe par la croissance residuelle), aucun retrait, `indicatif_ventes_sans_lot` si elle tombe dans la fenetre glissante de deux ans avant `t1` ; (d) un lot vendu avant `t0` et exploite dans ]`t0`, `t1`] **compte** en prelevement : le prelevement est une sortie physique datee par `date_exploitation`, la date de vente ne sert qu'a rattacher le lot ; exploite jusqu'a `t0` inclus, il ne compte pas. Contrat d'appel avec la mission 175 : passer `affouage` (resultat de `.vr_affouage()`), sinon les lots rattaches a `bois_delivres` ne sont comptes nulle part ; passer `capital_t0` et `capital_t1` (resultats de `.vr_capital()`) pour garder le drapeau `indicatif` du plan d'echantillonnage et eviter un second calcul ; flux deja deflates en euros de `t1` ; `grille_t0` en euros de `t1`. **Rectification** : aux amendements 23 et 27, « mission 176 » se lit « mission 175 » (`bilan_valeur_risque()` ; la 176 est la fourchette).

## Amendement de la mission 175 (id_placette, statuts, decisions de l'orchestrateur)

30. **`id_placette` absent en echantillon** : rectifie la regle de la mission 191 (« `id_placette` manquant = erreur `nemeton_vr_inventaire_echantillon` »). La spec 4.8, validee par Pascal, l'emporte : colonnes absentes = plan inconnu. `valider_inventaire_vr()` avertit `nemeton_vr_plan_inconnu` (plus d'erreur) ; `Vc` vaut `NA` (les placettes ne peuvent pas etre comptees) ; le bilan est `indicatif`. **Statuts** : un bilan `NA` n'est jamais `complet` ; `indicatif` avec la raison dans `indicatif_raisons` (`id_placette_absent`, `surface_placette_absente`, `poids_absent`, `moins_de_deux_placettes`, `ventes_sans_lot_recentes`, `bilan_non_calculable`). L'avertissement `nemeton_vr_plan_inconnu` sort une fois par appel de `bilan_valeur_risque()` et nomme l'inventaire (t0, t1 ou les deux).

## Amendement de la mission 176 (fourchette, decisions de l'orchestrateur)

31. **`.vr_fourchette()`** (`R/vr_fourchette.R`, interne), appelee par `bilan_valeur_risque()`. Variance de la moyenne ponderee `sum(w^2 (y-m)^2) / (sum w)^2 * n/(n-1)` (egale a `s^2/n` a poids egaux) ; `y` = valeur a l'hectare de la placette au prix de la grille. Strate : `sum W_h^2 v_h`, `W_h` = part des poids, ddl `n - L` ; une strate a moins de deux placettes : `fourchette` `NULL` ; `strate` partiellement vide : ignoree. UGF independantes et `t0`/`t1` independants : variances sommees, ddl de Welch-Satterthwaite (egal au ddl de l'inventaire echantillonne quand l'autre est en plein). Un centre `NA` donne l'intervalle `c(NA, NA)`. Sans second inventaire : `vc_t1` seul, les autres `c(NA, NA)`.

Choix de methode proposes par l'agent de la 176 et repris par l'orchestrateur le 2026-12-07 (delegation), reversibles.

Reprise (decision de l'orchestrateur, delegation, spec 4.8 / Q5) : un inventaire echantillonne sans fourchette n'est jamais `complet`. Plan declare connu mais fourchette `NULL` (strate a une seule placette, par exemple) : statut `indicatif`, raison `fourchette_non_calculable` dans `indicatif_raisons`.

## Amendement de la mission 200 (campagnes t0 et t1, decisions de l orchestrateur)

32. **`inventaire_depuis_projet(..., campagne_t0 = NULL, campagne_t1 = NULL)`** : deux arguments facultatifs, sans effet par defaut (t1 = derniere campagne, t0 = precedente). Valeur : numero de campagne ou `date_inventaire` (`Date` ou chaine ISO), tels que rendus dans `campagnes`. Choix de l agent, prudents et reversibles : `t1` seul donne `t0` = la campagne juste avant ce `t1` (`NULL` s il n y en a pas) ; `t0` seul garde `t1` = la derniere ; campagne inconnue (ou projet sans inventaire) : erreur `nemeton_vr_campagne_inconnue` dont le message liste « numero (date) » des campagnes disponibles ; `t0` non anterieur a `t1` : erreur `nemeton_vr_campagne_ordre`. Les deux classes portent aussi `nemeton_vr_inventaire`.

## Amendement de la mission 202 (suites de l'essai terrain, decisions de l'agent, delegation du 2026-11-18)

33. **`id_ugf` du paquet inconnu de l'inventaire** : un flux dont l'`id_ugf` (via `correspondance_ugf`) n'est dans aucun des deux inventaires est compte parmi les flux non repartis (`flux_non_repartis_eur`), avec l'avertissement `nemeton_vr_ugf_flux_inconnue` qui nomme les identifiants. Le statut reste `complet` si les totaux sont justes : l'UGF inconnue ne change ni le capital ni le solde de gestion. Distincte de `nemeton_vr_surface_changee` (UGF presente dans un seul inventaire).
34. **`par_ugf`** : `flux_eur` garde son sens (net de tous les flux de l'UGF) et gagne trois colonnes, `flux_gestion_sans_aide_eur` (perimetre de `solde_gestion_sans_aide_eur`), `flux_subventions_eur`, `flux_investissements_eur` (`flux_eur` = leur somme). Nouveau champ `flux_non_repartis_sans_aide_eur` : somme des `flux_gestion_sans_aide_eur` + ce champ = `bilan$solde_gestion_sans_aide_eur`. Choix reversible : ajout de colonnes plutot que changement de sens de `flux_eur`.
35. **Flux hors periode** : avertissement `nemeton_vr_flux_hors_periode_partiel` (nombre et montant net, non deflate) quand des flux sont hors de ]`t0`, `t1`] alors que d'autres sont dans la periode ; `nemeton_vr_flux_hors_periode` reste reserve au cas ou aucun flux n'est dans la periode.
36. **`nemeton_vr_prix_moyen_toutes_classes`** ne sort plus pour un prix saisi sans classe (choix de l'appelant) ni pour une essence a une seule classe ; il reste pour un prix issu des ventes ou des references qui remplace des prix par classe.
37. **`inventaire_depuis_projet()`** : motif `ugf_inconnue` (et non `hors_ugf`) sans couche `ugf` ni `ug_id` ; colonne `vocation` reprise de la couche `ugf`, de `ugs.json` a cote du GeoPackage, ou de `projet$ugs`. `CHSE` n'est pas un code IFN : c'est le code fictif des fixtures, valide dans un tableau d'inventaire, mais a declarer via `essences = c(CHSE = "QUPE")` depuis un projet de placettes. Pas un manque de la table ; l'exemple d'aide, qui l'employait, utilise `QUPE`. Les classes de condition du lot 1 sont listees dans l'aide des deux fonctions.

## Amendement de la mission 202, reprise apres relecture (ajout seul ; les n. 33 a 37 ci-dessus restent)

38. **Prix moyen, precision du n. 36** : `nemeton_vr_prix_moyen_toutes_classes` ne sort plus quand l'essence n'a qu'un prix saisi (prix sans classe, essence presente dans une seule classe de l'inventaire). Il sort toujours pour un prix saisi sans classe applique a plusieurs classes, et pour un prix issu des ventes ou des references. Le n. 36, plus large, est a lire ainsi.
39. **Placettes geographiques sans `ug_id` ni couche `ugf`, avec une seule UGF** (decision de l'orchestrateur, delegation, reversible) : rattachement a l'UGF unique conserve, comme pour un data.frame, avec l'avertissement `nemeton_vr_placettes_ugf_unique` qui donne le nombre de placettes rattachees. Avec plusieurs UGF, motif `ugf_inconnue` (n. 37).
40. **`ugs.json`** : `inventaire_depuis_projet()` lit la forme plate (sans vocation) et l'enveloppe `{"schema_ug": 2, "ugs": ...}` de nemetonshiny, ecrite des qu'une vocation est declaree.
41. **Classes de condition** : la liste de l'aide de `bilan_valeur_risque()` couvre toutes les classes levables (dont `contrat_*`, `poste_de_repli`, `affouage_prix_absent`, `volume_affouage_absent`, `prelevement_prix_absent`, `vente_non_exploitee_excedent`, `statut_invalide`, `inventaire_colonne`, `deflateur_*`). Les messages ne sont pas un contrat (certains sont en francais) ; rien n'est traduit dans le coeur. Le libelle de `nemeton_vr_flux_non_reparti` couvre aussi l'UGF inconnue.

## Amendement de la mission 205 (deflateur, fourchette appariee, ugf_sans_lien ; decisions de Pascal du 2026-12-07 et de l'agent, delegation)

42. **Deflateur : annee non publiee** (decision « a » de Pascal). Une annee APRES la fin de la serie (date `t1`, flux, `annee_prix`) est ramenee a la derniere annee publiee : indice de cette annee, aucune deflation entre elles, aucune extrapolation. Rien ne bloque. Classe ajoutee : avertissement `nemeton_vr_deflateur_annee_non_publiee` (nomme les annees) ; `deflateur$annees_ramenees` (entiers, vide sinon) ; `deflateur$annee_max` reste la derniere annee publiee ; raison `deflateur_annee_non_publiee` dans `indicatif_raisons`, donc statut `indicatif` (chaine inchangee : `sans_second_inventaire`, `sans_flux` et `sans_flux_en_periode` gardent la priorite, la raison est listee quand meme). Une annee ANTERIEURE a la serie reste l'erreur `nemeton_vr_deflateur_manquant`. Cas normal inchange.
43. **Fourchette appariee** (decision « a » de Pascal, amendement a la methode du n. 31). Quand les deux inventaires sont echantillonnes et qu'une UGF a au moins `.vr_fourchette_seuil_placettes_communes` placettes communes (meme `id_placette`), la variance de `variation_capital` et de `bilan_sans_aide` se calcule sur les ecarts `y1 - y0` des placettes communes (poids et strate de t1, memes formules que n. 31), a l'echelle de la surface ; `vc_t0` et `vc_t1` gardent leur calcul propre. Le centre ne change pas. **Valeur provisoire : seuil = 5 placettes communes par UGF** (choix de l'agent, pas une valeur issue d'une source ; elle gele au prochain essai sur une vraie foret a deux campagnes). Au-dessous (ou t0 en plein, strate sans deux placettes communes, UGF differentes) : calcul independant du n. 31. `fourchette$methode` : `independante`, `appariee` (memes placettes aux deux dates), `appariee_partielle` (une partie seulement ; le calcul garde alors les seules placettes communes pour la variance, choix prudent et reversible). Colonne ajoutee, aucun sens existant ne change.
44. **`contrat$ugf_sans_lien`** (sommieR 2026.12.3, mission 204). `lire_paquet_flux()` lit la cle facultative (liste de textes, d'objets portant `id_ugf`, ou vecteur) et rend `ugf_sans_lien` (vecteur de textes, vide si absente) ; liste non vide : avertissement `nemeton_vr_contrat_ugf_sans_lien` (famille `nemeton_vr_contrat_*`). Le sens de `id_ugf` ne change pas : c'est le numero d'affichage, pas le `ug_id`. Forme exacte de la cle : le test de la mission 204 de sommieR la lit en `unlist(contrat$ugf_sans_lien)` (liste de textes, apparemment les `ug_uuid` des unites sans lien) ; le lecteur rend les entrees telles que le producteur les liste (lecture tolerante, jamais une erreur) et ne les rapproche pas de `id_ugf`. Contrat de flux revise (revision 6, documentaire).

## Amendement de la mission 205, reprise apres relecture (ajout seul ; les n. 42 a 44 ci-dessus restent)

45. **Fourchette appariee : plus de cas partiel** (decision de l'orchestrateur, au plus pres de la decision de Pascal : « quand les placettes sont les memes aux deux dates, sinon le calcul actuel »). Precise et remplace, pour le cas partiel, le n. 43 : l'appariement ne s'applique que si **toutes** les placettes sont communes aux deux dates, dans **chaque** UGF ; sinon calcul independant du n. 31. La methode `appariee_partielle` et le seuil de 5 placettes communes sont supprimes (`fourchette$methode` : `independante` ou `appariee`). Hypotheses documentees : `id_placette` stable d'une campagne a l'autre ; poids et strates de t1 retenus. **Deplacement** : si les colonnes facultatives `x_placette` et `y_placette` (metres, CRS projete) existent aux deux dates et qu'une placette commune s'est deplacee de plus de **30 m** (valeur provisoire, `.vr_fourchette_deplacement_max_m`, gele au prochain essai sur une vraie foret a deux campagnes), avertissement classe `nemeton_vr_placette_deplacee` (nomme les placettes) et retour au calcul independant.
46. **Deflateur : seules les annees reellement deflatees comptent** (precise le n. 42). Annees retenues : `t1`, les flux de la periode (]`t0`, `t1`], donc jamais apres `t1`) et les `annee_prix` des prix saisis des essences presentes dans les inventaires. Un flux hors periode posterieur a la serie ne change ni le statut ni les avertissements (un bilan `complet` le reste). Le texte du n. 42 « date `t1`, flux, `annee_prix` » se lit ainsi.
47. **`contrat$ugf_sans_lien` porte des `ug_uuid`** (rectifie le n. 44, verifie dans sommieR `R/export_valeur_risque.R` sur origin/main). `ugf_sans_lien` rend les `ug_uuid` ; le message de `nemeton_vr_contrat_ugf_sans_lien` dit que ce sont des unites du sommier non liees au projet et, quand `correspondance_ugf` les connait, nomme les `id_ugf` correspondants. Contrat de flux revision 7 (documentaire). La phrase du n. 44 sur la forme « tolerante, `ug_uuid` apparemment » est remplacee par ce qui precede.
