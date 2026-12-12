# Interface proposée — tests d'acceptation du lot 3 « Risque » (mission 239)

Les tests `test-valeur-risque-lot3-*.R` suivent `spec-lot3.md` (révision 5) §§ 4 à 10, écrits **sans lire
l'implémentation**. Quand la spec est muette, le testeur **propose** ce qui suit ; l'implémentation
(missions 3 à 6 de l'annexe A) le ratifie ou le change, en changeant d'abord ce fichier et les tests,
dans la même PR. Tests **sautés** par `skip_si_absent()` tant que les fonctions du lot 3 manquent.

## Lu tel que la spec le dit
Signatures `risque_valeur()`, `temps_rotation_capital()`, `ifn_accroissement_diametre()`, `ifn_mortalite()` (§ 8, § 6) ;
codes d'erreur et d'avertissement (`nemeton_vr_contrat_sinistre_volume`, `nemeton_vr_contrat_ugf`,
`nemeton_vr_contrat_doublon`, `nemeton_vr_sinistre_volume_superieur_stock`, `nemeton_ifn_filtre_sain_indisponible`,
`nemeton_ifn_mortalite_colonne`) ; raisons (`lambda_provisoire`, `periode_observation_absente`, `rotation_infinie`,
`qualite_non_ventilee`, `mercuriale_classe_qualite_absente`, `table_accroissement_absente`, `second_inventaire_absent`,
`pertes_catastrophiques_dans_delta`, `ifn_mortalite_absente`, `r_ref_provisoire`, `calage_absent`) ; colonnes
`MORTB`, `ACCI`, `LIB`, `VEGET`, `VEGET5`, `IR5`, `C13`, `W`, `ESPAR`, `IDP` (§ 4.3, § 6.1).

## Propositions du testeur (la spec ne nomme pas)
1. **`ugf`** (`risque_valeur`, `temps_rotation_capital`) : data.frame d'une ligne par UGF, style P4 :
   `id_ugf`, `vocation`, `capital` (€/ha, = Vc), `gain_valeur` (δ, €/ha/an), `surface_ha`, `R1_norm`..`R4_norm`,
   facultatifs `essence`, `capital_moyen` (mode mesuré), `volume_m3_ha`, `composition` (list-colonne
   `essence`, `part_capital`) et **`mode_delta`** ∈ `p4` (défaut), `reference`, `mesure_avec_sinistres`,
   `mesure_sans_sinistres` (§ 4.4). Une sortie de `production_valeur()` est aussi acceptée (T17, T29).
2. **`risque_valeur()` retourne** : `lambda`, `d` (vecteurs nommés par aléa : `incendie`, `tempete`,
   `secheresse_sanitaire`, `abroutissement`) ; `ell` = liste `bas` / `central` / `haut` de vecteurs nommés ;
   `perte_si_sinistre` (€/ha) et `perte_si_sinistre_foret` (× surface) ; `perte_attendue_annuelle` = liste
   `bas` / `central` / `haut` (€/ha/an) ; `decision` = liste `bas`, `central`, `haut`, `affichee`,
   `decision_incertaine`, `mode_delta`, `ecart` (liste bas/central/haut) ; `calage` = liste `k` (nommé par
   essence, et `k` pour l'UGF), `niveau`, `source` ; `calage_sommier` = liste `d_obs`, `Z_d`, `d_cal`, `lambda_obs`,
   `Z_lambda`, `lambda_cal`, `ic_lambda` (`bas`, `haut`), `s_obs`, `s_obs_assure`, `ecart_part_perdue`, `statut` ;
   `sinistres` (data.frame par sinistre : `id_sinistre`, `valeur_saine_eur`, `s`, `s_assure`, `perte_totale_eur`,
   `perte_stock_eur`, `decote_eur`) ; `statut`, `indicatif_raisons`.
3. **`mortalite`** (argument de `risque_valeur`, `temps_rotation_capital`) : data.frame `essence`, `m_fond`,
   `m_cata`, `m_cata_ic_bas`, `m_cata_ic_haut`, `niveau`, facultatif `r_ref` (absent → 50 et `r_ref_provisoire`).
4. **`sinistres`** : chemin d'un paquet de flux 1.1 ; `bilan_valeur_risque(flux = <paquet>)` et
   `lire_paquet_flux()` lisent `sinistres.csv` (`$sinistres`), `comptes_actifs$pertes_catastrophiques`,
   `$pertes_naturelles`. Le descripteur porte `exhaustif` et `annees_observees` **dans le bloc `contrat`**
   (liste d'années pour `annees_observees`).
5. **`ifn_mortalite()` / `ifn_accroissement_diametre()`** : argument d'injection `arbres` (data.frame de la
   table `ARBRE` avec `SER`, `GRECO`, `CAMPAGNE`, `A`), ajouté après les arguments de la spec, comme au
   lot IFN existant ; `essence` (code ESPAR) en filtre facultatif de `ifn_mortalite`. Sortie de la mortalité :
   colonnes `essence`, `m_pied`, `m_chablis`, `m_total`, `se`, `ic_bas`, `ic_haut`, `n_placettes`, `niveau`
   (`ser`, `greco`, `national`, `groupe`), `campagne`, `fenetre_ans`, `source`. L'accroissement ajoute
   `n_arbres` et `n_placettes` aux colonnes D9 du lot 2.
6. **`temps_rotation_capital()` retourne** : `vol` (`brut`, `net_fond`, `net_risque`) et `val` (`reference`,
   `mesure`, `net`) ; chacun est une liste `bas`, `central`, `haut`, `raison` (NA si calculé) ; `statut`,
   `indicatif_raisons`. Entrées : `production` = liste `central`, `bas`, `haut` (m³/ha/an), `nature`.
   `mercuriale` : prix par classe avec `qualite` et, pour la pondération, `volume_m3`.
7. Pas testé faute de champ dans la spec : « FFB seule → NA » (T17), `part_perdue_volume` mesurée (§ 4.8),
   équivalent R de l'IC Garwood au-delà du cas `k = 1`.
8. **L3-T25** : lecture réelle ; saute sans cache ni réseau. Le test calcule lui-même l'écart sains / tous arbres
   (`sains = FALSE`) puisque la spec ne nomme pas de champ « écart ».
9. **L3-T26 à T28** (missions 3, 4 et 7) : écrits ici dès maintenant comme tests de contrôle (DESCRIPTION,
   fichier de paramètres, interface gelée) ; ils sautent tant que le code manque.
