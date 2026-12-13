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
   facultatifs `essence`, `ser`, `greco` (D93 : lettre de la SER si absente ; majuscules), `capital_moyen` (mode mesuré), `volume_m3_ha`, `composition` (list-colonne
   `essence`, `part_capital`) et **`mode_delta`** ∈ `p4` (défaut), `reference`, `mesure_avec_sinistres`,
   `mesure_sans_sinistres` (§ 4.4). Une sortie de `production_valeur()` est aussi acceptée (T17, T29).
2. **`risque_valeur()` retourne** : `lambda`, `d` (vecteurs nommés par aléa : `incendie`, `tempete`,
   `secheresse_sanitaire`, `abroutissement`) ; `ell` = liste `bas` / `central` / `haut` de vecteurs nommés ;
   `perte_si_sinistre` (€/ha) et `perte_si_sinistre_foret` (× surface) ; `perte_attendue_annuelle` = liste
   `bas` / `central` / `haut` (€/ha/an) ; `decision` = liste `bas`, `central`, `haut`, `affichee`,
   `decision_incertaine`, `mode_delta`, `ecart` (liste bas/central/haut) ; `calage` = liste `k` (nommé par
   essence, et `k` pour l'UGF), `niveau` (par essence ; `ser`, `greco`, `national`, `greco_agrege`, `national_agrege`
   ou `NA` sans calage, jamais `""`), `niveau_fond` (même domaine), `source` ; `portee` (par aléa : `systemique` ou
   `localisee`, de `p4_parametres()`) ; `indicatif_raisons` y ajoute `ser_inconnue` (SER absente de la sortie de
   `ifn_mortalite()` : ligne GRECO, nationale, ou agrégat pondéré par `n_placettes`, D91) et
   `essence_sans_correspondance` (code d'essence non traduit en ESPAR : pas de calage, D90) ; `calage_sommier` = liste `d_obs`, `Z_d`, `d_cal`, `lambda_obs`,
   `Z_lambda`, `lambda_cal`, `ic_lambda` (`bas`, `haut`), `s_obs`, `s_obs_assure`, `ecart_part_perdue`, `n_evenements` (nombre d'événements après regroupement par
   `id_evenement`, lu par T15), `statut` ; `parametres_provisoires` (booléen, vrai tant que
   `vr_risque_parametres.yml` porte `provisoire: true`, lu par T28) ;
   **`sinistres`** : data.frame par sinistre (`id_sinistre`, `valeur_saine_eur`, `s`, `s_assure`, `perte_totale_eur`,
   `perte_stock_eur`, `decote_eur`), **lu par T10 dans le retour de `bilan_valeur_risque()`** (`$sinistres`) ;
   `risque_valeur()` en rend la même table (`$sinistres`, reprise du bilan), mais les tests ne la lisent que sur le
   bilan ; `statut`, `indicatif_raisons`.
3. **`mortalite`** (argument de `risque_valeur` et, depuis **D73**, de `temps_rotation_capital` ; `NULL` = sans
   mortalité, raison `ifn_mortalite_absente`) : data.frame `essence`, `m_fond`,
   `m_cata`, `m_cata_ic_bas`, `m_cata_ic_haut`, `niveau`, facultatif `r_ref` (absent → 50 et `r_ref_provisoire`).
4. **`sinistres`** : chemin d'un paquet de flux 1.1 ; `bilan_valeur_risque(flux = <paquet>)` et
   `lire_paquet_flux()` lisent `sinistres.csv` (`$sinistres`), `comptes_actifs$pertes_catastrophiques`,
   `$pertes_naturelles`. Le descripteur porte `exhaustif` et `annees_observees` **dans le bloc `contrat`**
   (liste d'années pour `annees_observees`).
   **Marqueur de la mission 5** : la fonction interne **`.vr_lire_sinistres()`** (lecture et validation de la
   ressource `sinistres` du contrat 1.1) ; seule la mission 5 la crée. Les tests L3-T10 à T15 (`test-valeur-risque-lot3-sinistres.R`)
   sautent tant qu'elle est absente (`skip_si_absent(..., ".vr_lire_sinistres")`). Le nom est libre à la mission 5 si
   elle le change ici et dans ce garde.
5. **`ifn_mortalite()` / `ifn_accroissement_diametre()`** : argument d'injection `arbres` (data.frame de la
   table `ARBRE` avec `SER`, `GRECO`, `CAMPAGNE`, `A`), ajouté après les arguments de la spec, comme au
   lot IFN existant ; `essence` (code ESPAR) en filtre facultatif de `ifn_mortalite`. La sortie de la mortalité porte aussi
   **`n_non_retrouves`** (arbres `N` et `T`, comptés à part, jamais en mortalité ; T7 le vérifie sans condition). Sortie de la mortalité : **une ligne par essence x SER**, colonnes `essence`, `ser`, `m_pied`, `m_chablis`, `m_total`,
   `m_fond`, `m_cata`, `m_cata_ic_bas`, `m_cata_ic_haut`, `se`, `ic_bas`, `ic_haut`, `n_placettes`, `niveau`
   (`ser`, `greco`, `national`, `groupe`, ou `NA`), `niveau_fond`, `n_placettes_fond`, `n_non_retrouves`, `campagne`,
   `campagne_ref`, `fenetre_ans`, `source`. `m_fond` = mortalité sur pied (`M`) des revisites `campagne_ref`
   (défaut 2015:2017), avec sa propre cascade ; `m_cata = max(m_pied - m_fond, 0) + m_chablis` ; `NA` (jamais zéro)
   sans placette de référence. Les filtres `ser` / `greco` ne portent que sur les lignes de sortie ; `essence` à plusieurs
   codes se croise avec les SER. Avertissement `nemeton_ifn_periode_recouvrement` quand `campagne` recouvre `campagne_ref`.
   L'accroissement ajoute
   `n_arbres` et `n_placettes` aux colonnes D9 du lot 2.
6. **`temps_rotation_capital()` retourne** : `vol` (`brut`, `net_fond`, `net_risque`) et `val` (`reference`,
   `mesure`, `net`) ; chacun est une liste `bas`, `central`, `haut`, `raison` (NA si calculé) ; `statut`,
   `indicatif_raisons`. Entrées : `production` = liste `central`, `bas`, `haut` (m³/ha/an), `nature`.
   `mercuriale` : prix par classe avec `qualite` et, pour la pondération, `volume_m3`.
7. Pas testé faute de champ dans la spec : `part_perdue_volume` mesurée (§ 4.8), équivalent R de l'IC Garwood
   au-delà du cas `k = 1`. « FFB seule → NA » (T17) est testé : une grille FFB est la grille de prix par classe de
   `source = "reference_ffb"`, sans `qualite` ; raison attendue `mercuriale_classe_qualite_absente` (la spec ne
   nomme que `NA`).
8. **L3-T25** : lecture réelle ; saute sans cache ni réseau. Le test calcule lui-même l'écart sains / tous arbres
   (`sains = FALSE`) puisque la spec ne nomme pas de champ « écart ».
8 bis. **Écarts acceptés** : T25 compare des moyennes sains / tous arbres sans seuil (borne haute de croissance, écart
   à rendre) ; T22 n'a pas d'exemple chiffré de la spec 054 (elle ne donne que le piège, § 8.9, et le total
   2,25 → 4,61 m³/ha/an, pas un arbre) : jeu propre de T22.
9. **L3-T26 à T28** (missions 3, 4 et 7) : écrits ici dès maintenant comme tests de contrôle (DESCRIPTION,
   fichier de paramètres, interface gelée) ; ils sautent tant que le code manque.
   **T28** : le scan des sources `R/` (constantes littérales) saute avec « sources R/ absentes du paquet installé »
   sous `R CMD check` ; c'est la seule exception admise au « sans saut propre à un test ». **Tous les fichiers de
   test du lot 3** posent `local_edition(3)` (les `expect_warning(class =)` doivent lever la classe nommée).
   **D74** : `corrige_id` de `sinistres.csv` est un texte du type d'`id_sinistre`.

---

## Mission 251 (dev) : précisions de l'interface, ne modifient pas les tests du testeur

* **D94** : sommieR écrit `exhaustif` (booléen) et `annees_observees` (nombre d'années, entier ≥ 1) **sur la
  ressource `sinistres`** du descripteur. `lire_paquet_flux()` lit la ressource d'abord, le bloc `contrat` ensuite
  (forme des fixtures du testeur, § 4 ci-dessus, inchangée). Sortie : `annees_observees` = **nombre** d'années
  (entier, ou `NULL`) ; `annees_liste` = les années quand une liste a été donnée (sinon `NULL`). Valeur invalide :
  `nemeton_vr_contrat_colonne`.
* **D98** : `bilan_valeur_risque()` garde sa signature (gelée par L2-T24 et L3-T27). La mortalité servant à estimer
  `pertes_naturelles` (`m_fond × V_moyen × D × S`, quand rien n'est observé dans un fichier exhaustif) se pose sur la
  liste `flux` : `p <- lire_paquet_flux(chemin); p$mortalite <- ifn_mortalite(...); bilan_valeur_risque(..., flux = p)`.
  `comptes_actifs$pertes_naturelles_source` vaut `observe`, `estime_ifn` ou `NA`.
* `calage_sommier` : le `d` de P4 comparé à `d_obs` est celui de l'UGF touchée (aléa localisé) ou la moyenne des UGF
  pondérée par le capital (aléa systémique) ; `s_obs` exclut les ventes `faconne` (non comparables, § 4.6) ; les champs
  scalaires de `calage_sommier` sont ceux de l'aléa qui compte le plus d'événements (à égalité, l'ordre de P4), le
  détail est dans `par_alea`.
