# Contrat d'échange des flux — `sommieR` → `nemeton` (version 1.1, révision 8)

* **Spec** : 076 (`spec.md`), décision 3 de Pascal (2026-12-05). Brouillon, à valider avec la spec.
* **Principe** : `sommieR` **exporte**, `nemeton` **lit**. Le contrat est un paquet de fichiers, pas une API : `nemeton` ne dépend pas de `sommieR` (ni `Imports`, ni `Suggests`, ni appel) ; `sommieR` exporte sans `nemeton` ; tout autre producteur peut fournir le même paquet.
* **Périmètre de lecture** : le **registre 7** de `sommieR` seulement (pas `travaux_reprise.R`). Références : `R/registre7.R:42-79` (postes), `:114-123` (écriture), `R/comptabilite.R:52-63`, `inst/sql/001_schema.sql:112-137` (`entree_sommier`), `inst/sql/002_vues.sql:603-625`.

## 1. Format : Frictionless Data Package

Standard ouvert (Frictionless Data, *Data Package* et *Table Schema*), texte, sans outil propriétaire. Un répertoire (ou `.zip` à plat) contient :

| Fichier | Contenu | Obligatoire |
|---|---|---|
| `datapackage.json` | descripteur : ressources, schémas de tables, métadonnées du contrat (§ 2) | oui |
| `flux.csv` | écritures de recettes et de dépenses (§ 3) | oui pour un bilan (sinon spec § 8) |
| `prelevements.csv` | lots de bois prélevés ou vendus (§ 4) | non |
| `correspondance_ugf.csv` | `ug_uuid` ↔ clé d'UGF de l'inventaire (§ 5) | oui dès qu'un flux porte `ug_uuid` |
| `correspondance_essences.csv` | libellé du producteur ↔ code d'essence (§ 5) | non |
| `sinistres.csv` | **1.1** : un sinistre par ligne (§ 4 bis) ; en 1.0, ignoré avec avertissement `nemeton_vr_contrat_sinistres_ignore` | non |

Les schémas (types, `required`, `enum`, `minimum`, `unique`, clés étrangères) sont déclarés dans les **Table Schema** du descripteur. Le paquet R CRAN `frictionless` sert à lire et écrire le descripteur ; il est en **Suggests** de `nemeton` (jamais en Imports). **Les classes d'erreur `nemeton_vr_contrat_*` (§ 7) restent côté lecteur** : `nemeton` valide lui-même, que `frictionless` soit installé ou non, et ne s'en remet pas à lui pour décider de refuser un fichier (choix C7).

Règles des CSV : UTF-8 sans BOM ; séparateur `,` ; décimale `.` ; en-tête snake_case sans accent (convention NMT) ; valeur manquante = champ vide (jamais `NA`, `null`, `0`) ; dates `AAAA-MM-JJ`.

## 2. Métadonnées du contrat (`datapackage.json`, objet `contrat`)

| Clé | Type | Règle |
|---|---|---|
| `contrat_version` | `MAJEUR.MINEUR` | `"1.0"` ou `"1.1"` ; obligatoire. `sinistres` n'est lu qu'à partir de `"1.1"` |
| `exhaustif` | booléen (`true` / `false`) | **1.1**, facultatif, **écrit sur la ressource `sinistres`** du descripteur par sommieR (D94) ; lu aussi dans le bloc `contrat` : `true` si `sinistres.csv` liste **tous** les sinistres de la période (fichier vide = aucune perte). Absent ou `false` : `pertes_catastrophiques = NA`, jamais `0` |
| `annees_observees` | entier ≥ 1 (nombre d'années) | **1.1**, facultatif, **écrit sur la ressource `sinistres`** par sommieR (D94) ; lu aussi dans le bloc `contrat`, où une liste d'années est acceptée et comptée. **Obligatoire pour caler** (spec lot 3 § 4.7) : sans elle, `periode_observation_absente`, pas de calage. Valeur invalide : `nemeton_vr_contrat_colonne` |
| `producteur` | texte | ex. `"sommieR 2026.11.2"` ; informatif |
| `exporte_le` | date-heure ISO 8601 | obligatoire |
| `foret_id` | UUID | identifiant de la forêt chez le producteur |
| `monnaie` | `"EUR"` | obligatoire, seule valeur acceptée en 1.0 |
| `regime_tva` | `ht` / `ttc` / `inconnu` | **déclaré par forêt** dans `sommieR`, `inconnu` par défaut ; `inconnu` → avertissement `nemeton_vr_tva_inconnue` (les montants d'un propriétaire assujetti et d'un non-assujetti ne sont pas comparables). Référence : BOFiP, BOI-TVA-SECT-80 (régime des exploitations forestières) — **citée d'après la critique du contradicteur, non relue hors ligne**, à vérifier à la rédaction du code |
| `statut_foret` | `privee` / `publique` | lu quand il y a un sommier ; le paramètre explicite de l'appel l'emporte s'il est donné (spec § 6) |
| `ugf_sans_lien` | liste de `ug_uuid` (facultative) | unités du sommier non reliées au projet (sommieR 2026.12.3). Les éléments sont des **`ug_uuid`** (pas des `id_ugf`). Clé absente ou liste vide : rien. Liste non vide : avertissement `nemeton_vr_contrat_ugf_sans_lien`, qui nomme les `ug_uuid` et, quand `correspondance_ugf.csv` les connaît, les `id_ugf` correspondants (numéro d'affichage, pas le `ug_id` ; le sens de `id_ugf` ne change pas, § 5) ; le lecteur rend la liste dans `ugf_sans_lien` |

## 3. Table `flux.csv` (une ligne = une entrée du registre 7)

| Colonne | Type | Unité | Obligatoire | Règle |
|---|---|---|---|---|
| `id_flux` | UUID | | oui | `entree_sommier.id` de **l'entrée courante** ; unique ; stable d'un export à l'autre |
| `corrige_id` | UUID | | non | `entree_sommier.corrige_id` : entrée que celle-ci **remplace** (`001_schema.sql:120`) ; règles § 6 |
| `reprise` | booléen | | non | `true` si l'entrée vient d'une reprise (transcription) et non d'une saisie au fil de l'eau ; défaut `false` |
| `ndp` | entier ≥ 0 | | non | `entree_sommier.ndp` (`001_schema.sql:121`) : niveau de précision de l'entrée, informatif au lot 1 |
| `poste` | texte | | oui | l'un des **22** postes de `SOMMIER_POSTES_COMPTABLES` (`sommieR/R/registre7.R:42-79` : 7 recettes et 15 dépenses, dont `assurances`, `desserte_equipements` et `foncier`, ajoutés à la fin par la mission 179 de `sommieR`) ; `nemeton` les connaît par `.vr_postes()` ; un poste inconnu de sens valide est accepté avec avertissement (§ 5) |
| `sens` | `recette` / `depense` | | oui | doit correspondre au poste ; contradiction = erreur |
| `rubrique` | texte | | non | `produits`, `travaux_entretien`, `travaux_neufs`, `autres_frais` ; informatif |
| `date_evenement` | date ISO | | oui | `entree_sommier.date_evenement` (`001_schema.sql:118`, `NOT NULL`) : **date du fait enregistré**, distincte de `date_saisie` (moment de l'inscription au registre, non exportée) ; elle fixe la période (spec § 4.6) et l'année de déflation. Sa signification exacte pour le registre 7 (pièce ? paiement ?) est à fixer par la mission `sommieR` n° 12 (spec § 13) |
| `exercice` | entier | année | oui | 1500 ≤ exercice ≤ 2999 ; contrôle de cohérence avec `date_evenement`, sinon avertissement |
| `montant_eur` | numérique ≥ 0 | euro | oui | toujours positif ou nul ; le sens vient de `sens` (convention de `registre7_ecriture()`). Négatif = erreur, jamais lu comme un sens inverse. Hors taxe ou TTC selon `regime_tva` |
| `quantite` | numérique ≥ 0 | selon `unite` | non | |
| `unite` | texte | | si `quantite` | `m3` pour un volume de bois |
| `essence` | texte | | non | code d'essence à quatre lettres ; ventes futures seulement (ci-dessous) |
| `ug_uuid` | UUID | | non | `entree_sommier.ug_uuid` (`001_schema.sql:115`) ; **vide = échelle forêt** ; relié à l'UGF de l'inventaire par `correspondance_ugf.csv` |
| `reference`, `libelle`, `dispositif_fiscal` | texte | | non | comme `registre7_ecriture()` ; `dispositif_fiscal` ∈ `defi_travaux`, `defi_foret`, `defi_contrat`, `monichon`, `ifi`, `autre` |

**Essence.** Le registre 7 actuel n'en porte pas (`registre7.R:114-123`) ; `sommieR` l'ajoutera, avec le volume, aux **futures** écritures de vente (spec annexe B, mission 12). La colonne `essence` (code à quatre lettres, § 5) de `flux.csv` est donc **facultative** : vide pour l'historique. Pour une vente sans essence, l'essence est déduite en appoint de ses lots dans `prelevements.csv` et le prix est marqué « prix réel estimé » (spec § 6) ; sans l'une ni l'autre, la vente ne contribue à aucun prix.

**Pas de colonne parcelle** : le registre 7 n'en a pas (spec § 12). Rattachement possible : forêt (`ug_uuid` vide) ou UGF.

**Postes dédiés (déjà dans `sommieR`).** `assurances`, `desserte_equipements`, `foncier` *(trois, et non quatre : `reboisement_investissement` est retiré, amendement du 2026-12-07, spec 076 annexe C.1 ; `reboisement` reste le poste de tout reboisement)* sont définis dans `SOMMIER_POSTES_COMPTABLES` (`registre7.R:42-79`, vérifié sur `origin/main` de `sommieR` le 2026-12-12). Un export plus ancien, qui range encore ces dépenses dans `autres_frais` ou `equipement` (repli), reste lu : `nemeton` avertit alors par `nemeton_vr_poste_de_repli` (spec § 4.1, détection ci-dessous). Un poste ajouté ne change pas la version majeure (§ 5).

**Détection des postes dédiés par l'énumération.** Le producteur déclare les postes qu'il sait écrire dans l'`enum` du champ `poste` du schéma de `flux` du descripteur. `lire_paquet_flux()` garde cette énumération (`postes_declares`). L'avertissement `nemeton_vr_poste_de_repli` ne sort que si un poste de repli est **présent** dans les flux **et** qu'un de ses postes dédiés manque à l'énumération (`autres_frais` pour `assurances` et `foncier`, `equipement` pour `desserte_equipements`). Un descripteur sans énumération : on ne sait pas, le lecteur avertit comme avant (choix prudent, mission 230).

**Affouage.** `bois_delivres` : `montant_eur` = taxe encaissée (à confirmer, spec § 13), `quantite` en `m3` = volume délivré.

**Sens des montants.** Tous positifs ; la classification en recettes de gestion, subventions, bois délivrés, dépenses de gestion et investissements durables est faite par `nemeton` (spec § 4.1), pas par le producteur.

**Données personnelles.** `tiers` n'est **pas exporté**. Un fichier qui le contient est accepté, la colonne est ignorée et jamais conservée.

## 4. Table `prelevements.csv` (un lot de bois = une ligne)

| Colonne | Type | Unité | Obligatoire | Règle |
|---|---|---|---|---|
| `id_prelevement` | texte | | oui | unique |
| `id_flux` | UUID | | non | **lien vente ↔ lot** : entrée de vente de `flux.csv` |
| `essence` | texte | | oui | code à quatre lettres (§ 5) |
| `classe_diametre_cm` | numérique | cm | non | borne inférieure, pas de 5 cm |
| `volume_m3` | numérique > 0 | m³ | oui | bois fort tige |
| `date_exploitation` | date ISO | | non | date de l'exploitation effective ; **vide = lot non exploité** |
| `ug_uuid` | UUID | | non | comme § 3 |

Règles :
* un lot **vendu et non exploité** à la date du second inventaire (`id_flux` renseigné, `date_exploitation` vide ou postérieure) est **retiré du capital** à `t1` (spec § 4.7) ;
* pour une vente `bois_sur_pied`, Σ `volume_m3` des lots liés = `quantite` (`m3`) de l'écriture à 1 % près ; sinon avertissement `nemeton_vr_contrat_volume_incoherent`, rien n'est corrigé.

## 4 bis. Table `sinistres.csv` (contrat 1.1, un sinistre = une ligne)

Reconnue **seulement si le descripteur la déclare** (`name: sinistres`, règle 4). Spec 076 lot 3 § 7.

| Colonne | Type | Obligatoire | Règle |
|---|---|---|---|
| `id_sinistre` | texte | oui | unique ; doublon → `nemeton_vr_contrat_doublon` |
| `id_evenement` | texte | non | regroupe une crise sur plusieurs exercices |
| `date_evenement` | date ISO | oui | l'exercice en est l'année |
| `alea` | texte | oui | `incendie`, `tempete`, `secheresse_sanitaire`, `autre` ; inconnu : avertissement `nemeton_vr_contrat_alea_inconnu`, non calé |
| `exceptionnel` | booléen | oui | **`true` / `false`** (type `boolean` du descripteur, D87) ; `oui` / `non` aussi acceptés. Vrai → perte catastrophique ; faux → perte naturelle |
| `ug_uuid` | UUID | non | vide = forêt ; mal formé → `nemeton_vr_contrat_colonne` ; absent de `correspondance_ugf` → `nemeton_vr_contrat_ugf` |
| `essence` | texte | non | code à quatre lettres |
| `surface_ha` | nombre ≥ 0 | non | |
| `volume_sinistre_m3` | nombre ≥ 0 | oui | vide : le sinistre ne compte pas (`nemeton_vr_sinistre_sans_volume`) ; > stock de l'UGF : `nemeton_vr_sinistre_volume_superieur_stock` |
| `volume_recupere_m3` | nombre ≥ 0 | non | ≤ `volume_sinistre_m3`, sinon erreur `nemeton_vr_contrat_sinistre_volume` ; vide = 0 |
| `mode_vente` | texte | non | `sur_pied` ou `faconne` (façonné : `s = NA`) |
| `valeur_recuperee_eur` | nombre ≥ 0 | non | HT ; vide + `id_flux` : montant HT du flux |
| `indemnite_assurance_eur` | nombre ≥ 0 | non | HT |
| `id_flux` | texte | non | absent de `flux` → `nemeton_vr_contrat_lot_orphelin` ; suit l'entrée courante d'une correction |
| `corrige_id` | texte | non | `id_sinistre` de l'entrée remplacée (même type que `id_sinistre`, D74) ; mêmes règles que § 6 |
| `commentaire` | texte | non | libre |

## 5. Correspondances, valeurs inconnues et versions

* **`correspondance_ugf.csv`** : `ug_uuid`, `id_ugf` (clé de l'UGF dans le tableau d'inventaire, spec § 7). Un `ug_uuid` absent de la table → erreur `nemeton_vr_contrat_ugf`.
* **`correspondance_essences.csv`** : `essence_producteur`, `code_essence` (code à quatre lettres de `species`). Une essence sans correspondance donne un prix `NA` et un avertissement. Table **nommée et versionnée avec le paquet** ; non lue de `sommieR` (`R/especes.R` non examiné, à vérifier par la mission `sommieR`).
* **Versionnement** (`contrat_version`) : *mineur* = ajout d'une colonne ou d'une valeur autorisée facultative ; le lecteur 1.x lit tout 1.y et ignore les colonnes inconnues (avertissement). *Majeur* = changement de sens, de type ou d'unité d'une colonne, ajout d'une colonne obligatoire, **ou nouvelle valeur de `sens`** ; le lecteur 1.x **refuse** un 2.x (`nemeton_vr_contrat_version`).
* **Poste inconnu de `sens` valide** (poste ajouté par le producteur) : **avertissement** (`nemeton_vr_contrat_poste_inconnu`), l'écriture est comptée par son `sens` dans les dépenses ou recettes de gestion ; ce n'est pas un changement majeur.

## 6. Corrections et reprises

Le registre est haché et en ajout seul : on ne modifie pas une entrée, on en ajoute une qui la remplace (`corrige_id`).
* Une entrée dont l'`id_flux` est cité comme `corrige_id` par une autre est **écartée** (remplacée) ; seule l'entrée courante compte.
* `corrige_id` pointant vers une entrée absente du fichier : avertissement ; une même entrée corrigée par deux entrées différentes : erreur `nemeton_vr_contrat_correction` ; cycle : erreur.
* Le drapeau `reprise` ne change pas le calcul ; il est rendu à l'affichage avec le `ndp`.

## 7. Règles de validation (côté `nemeton`)

Le lecteur valide tout avant de calculer et ne corrige jamais une valeur.

| Classe d'erreur | Cas |
|---|---|
| `nemeton_vr_contrat_version` | version absente, mal formée ou de majeur inconnu |
| `nemeton_vr_contrat_colonne` | colonne obligatoire absente ou type non convertible |
| `nemeton_vr_contrat_sens` | `sens` ≠ celui du poste connu, ou hors `recette`/`depense` |
| `nemeton_vr_contrat_montant` | `montant_eur` négatif, non fini ou manquant |
| `nemeton_vr_contrat_monnaie` | `monnaie` ≠ `EUR` |
| `nemeton_vr_contrat_unite` | `quantite` sans `unite` |
| `nemeton_vr_contrat_doublon` | `id_flux` ou `id_prelevement` dupliqué ; `ug_uuid` dupliqué dans `correspondance_ugf` |
| `nemeton_vr_contrat_date` | date non ISO ; `exercice` hors 1500–2999 |
| `nemeton_vr_contrat_foret` | `foret_id` incohérent entre descripteur et données |
| `nemeton_vr_contrat_correction` | correction en double ou cyclique |
| `nemeton_vr_contrat_ugf` | `ug_uuid` sans correspondance |
| `nemeton_vr_contrat_lot_orphelin` | **(amendement 2026-12-06)** `id_flux` d'un lot absent de `flux` (clé étrangère du descripteur violée) |

**Cas rangés dans une classe existante** (amendement 2026-12-06) : paquet introuvable, ni répertoire ni `.zip`, chemin de ressource invalide (`..`, absolu, URL), ressource déclarée dont le fichier manque, CSV vide, valeur vide d'un champ `required` du descripteur (hors `montant_eur`, `sens`, `date_evenement`, qui ont leur classe), `exporte_le` non ISO 8601, `regime_tva` hors `ht`/`ttc`/`inconnu` (sensible à la casse), `statut_foret` hors `privee`/`publique`, `ndp` non entier ou négatif : `nemeton_vr_contrat_colonne` ; descripteur absent, illisible ou sans objet `contrat` : `nemeton_vr_contrat_version`. Aucune valeur fausse n'est remplacée par `inconnu`.

**Règles ajoutées** (amendement 2026-12-06) : (1) un lot dont l'`id_flux` est absent de `flux` est **refusé** (erreur ci-dessus), comme le ferait Frictionless ; (3) un lot rattaché à une entrée remplacée par correction **suit l'entrée courante**, sans avertissement (cas normal d'une correction) ; (4) une ressource (dont `sinistres`) n'est reconnue que si le descripteur la déclare, jamais par un nom de fichier.

Avertissements : colonne inconnue ignorée ; `tiers` ignoré ; `sinistres.csv` ignoré en 1.0 ; (1.1) `nemeton_vr_contrat_alea_inconnu`, `nemeton_vr_sinistre_sans_volume`, `nemeton_vr_sinistre_volume_superieur_stock`, `nemeton_vr_sinistre_prix_absent`, `nemeton_vr_sinistre_hors_periode`, `nemeton_vr_sinistre_s_superieur_a_1` ; poste inconnu de sens valide ; `regime_tva = inconnu` ; volume incohérent ; `exercice` ≠ année de `date_evenement` (`nemeton_vr_contrat_exercice_incoherent`) ; `corrige_id` orphelin ; lot rattaché à un flux qui n'est pas une sortie de bois (`bois_sur_pied`, `bois_faconnes` ou `bois_delivres`) (`nemeton_vr_contrat_lot_hors_vente`).

## 8. Exemple minimal (`flux.csv`)

```
id_flux,poste,sens,exercice,date_evenement,montant_eur,quantite,unite,ug_uuid,reference
6f1c…01,bois_sur_pied,recette,2026,2026-03-12,18400,320,m3,3a9e…10,TR-2026-014
6f1c…02,reboisement,depense,2026,2026-04-02,3200,,,3a9e…11,F-118
6f1c…03,impots_fonciers,depense,2026,2026-10-15,640,,,,
```

## Journal des versions

* **1.1, révision 8 (2026-12-13)** : mission 251 (spec 076 lot 3 § 7). Ajoute la ressource `sinistres` (§ 4 bis) et les clés `exhaustif` et `annees_observees` (§ 2 ; sur la ressource `sinistres` pour sommieR, D94, et lues aussi dans le bloc `contrat`) ; `exceptionnel` s'écrit `true` / `false` (D87), `oui` / `non` restent lus. Additif : un paquet 1.0 reste valide (sa ressource `sinistres` éventuelle est ignorée avec avertissement) ; le lecteur 1.x lit tout 1.y. Erreurs : `nemeton_vr_contrat_sinistre_volume` (nouvelle), `doublon`, `ugf`, `lot_orphelin`, `colonne`, `date` réutilisées.

* **1.0, révision 7 (2026-12-07)** : correction documentaire de la révision 6 (mission 205, reprise). Les éléments de `contrat.ugf_sans_lien` sont des `ug_uuid`, pas des `id_ugf` ; l'avertissement les nomme et ajoute les `id_ugf` de `correspondance_ugf`. Aucun champ de table, aucune erreur ni aucun sens existant ne change ; version mineure inchangée (1.0).

* **1.0, révision 6 (2026-12-07)** : révision documentaire (mission 205). Décrit la clé facultative `contrat.ugf_sans_lien` (§ 2) et l'avertissement `nemeton_vr_contrat_ugf_sans_lien`. Aucun champ de table, aucune erreur ni aucun sens existant ne change ; version mineure inchangée (1.0).

* **1.0, révision 5 (2026-12-07)** : amendement documentaire (mission 177). Trois postes dédiés au lieu de quatre : `reboisement_investissement` retiré, `reboisement` seul. Aucun champ ni code d'erreur ne change ; la version majeure reste 1.

* **1.0, révision 4 (2026-12-06)** : amendement du § 7 (mission 168). Ajoute l'erreur `nemeton_vr_contrat_lot_orphelin` (lot dont `id_flux` est absent de `flux`) ; range `ug_uuid` dupliqué dans `doublon` ; classe les cas sans classe propre (introuvable, chemin invalide, ressource absente, CSV vide, champ `required` vide, `exporte_le`/`regime_tva`/`statut_foret`/`ndp` invalides → `colonne` ; descripteur absent, illisible ou sans `contrat` → `version`) ; nomme les avertissements `exercice_incoherent` et `lot_hors_vente` (lot rattaché à un poste autre que `bois_sur_pied`, `bois_faconnes`, `bois_delivres`) ; règles : lot orphelin refusé, lot d'une entrée corrigée suit l'entrée courante, ressources reconnues par le descripteur seul. Aucune colonne ni valeur de `sens` ajoutée : version mineure inchangée (1.0).

* **1.0** (2026-12-05) : première version. Révision 3 : `essence` facultative sur `flux.csv`, postes dédiés, affouage, `regime_tva` et `statut_foret` précisés. Révision 2 : Frictionless Data Package, `date_evenement`, `ug_uuid`, `corrige_id`, `ndp`, `reprise`, `regime_tva`, lien vente ↔ lot et `date_exploitation` ; retrait de `essence` et `id_parcelle` de `flux.csv`.
