# Contrat d'échange des flux — `sommieR` → `nemeton` (version 1.0)

* **Spec** : 076 (`spec.md`), décision 3 de Pascal (2026-12-05).
* **Statut** : brouillon, à valider avec la spec.
* **Principe** : `sommieR` **exporte**, `nemeton` **lit**. Le contrat est un fichier, pas une API : `nemeton` ne dépend pas de `sommieR` (ni `Imports`, ni `Suggests`, ni appel), et `sommieR` peut exporter sans `nemeton` installé. N'importe quel autre producteur (tableur, autre logiciel de gestion) peut fournir le même fichier.
* **Cible de l'existant** : `sommieR/R/comptabilite.R:63` (`sommier_bilan_financier()`), `sommieR/R/registre7.R:30` (postes) et `:114` (`registre7_ecriture()`). Les noms de postes et de sens sont repris tels quels.

## 1. Format de fichier

Ouvert, texte, sans outil propriétaire :

| Fichier | Contenu | Obligatoire |
|---|---|---|
| `flux.csv` | recettes et dépenses (§ 3) | oui (sinon pas de bilan, spec § 8) |
| `prelevements.csv` | volumes prélevés par essence (§ 4) | non au lot 1 ; requis par le prix réel par essence |
| `sinistres.csv` | sinistres constatés | **réservé**, lot 3 ; le lecteur v1.0 l'ignore avec un avertissement |
| `manifeste.json` | version, métadonnées (§ 2) | oui |

Un seul répertoire ou une archive `.zip` contenant ces fichiers à la racine.

Règles communes aux CSV : UTF-8 sans BOM ; séparateur `,` ; décimale `.` ; fin de ligne `\n` ou `\r\n` ; première ligne = en-tête (noms ci-dessous, snake_case sans accent, convention NMT) ; texte entre guillemets doubles si besoin ; valeur manquante = champ vide (jamais `NA`, `null`, `0` ou `-`) ; dates `AAAA-MM-JJ` (ISO 8601).

## 2. Manifeste (`manifeste.json`)

| Clé | Type | Règle |
|---|---|---|
| `contrat_version` | texte `MAJEUR.MINEUR` | `"1.0"` ; obligatoire |
| `producteur` | texte | par exemple `"sommieR 2026.11.2"` ; informatif |
| `exporte_le` | date-heure ISO 8601 | obligatoire |
| `foret_id` | UUID | identifiant de la forêt dans le producteur |
| `foret_nom` | texte | facultatif |
| `monnaie` | `"EUR"` | obligatoire, seule valeur acceptée en 1.0 |
| `statut_foret` | `"privee"` ou `"publique"` | facultatif ; choisit la référence de prix publique (spec § 6) |
| `fichiers` | liste de noms | fichiers présents |

## 3. Table `flux.csv` (une ligne = une écriture)

| Colonne | Type | Unité | Obligatoire | Règle |
|---|---|---|---|---|
| `id_flux` | texte | | oui | unique dans le fichier ; stable d'un export à l'autre (l'identifiant d'entrée du registre convient) |
| `poste` | texte | | oui | l'un des 19 postes de `SOMMIER_POSTES_COMPTABLES` : recettes `bois_sur_pied`, `bois_faconnes`, `bois_delivres`, `chasse_peche`, `concessions`, `subventions`, `autres_produits` ; dépenses `entretien_peuplements`, `entretien_infrastructure`, `entretien_tourisme`, `entretien_chasse_peche`, `exploitation_regie`, `reboisement`, `equipement`, `tourisme_neuf`, `impots_fonciers`, `frais_garderie`, `honoraires`, `autres_frais` |
| `sens` | `recette` / `depense` | | oui | doit **correspondre au poste** (table ci-dessus) ; une contradiction est une erreur, jamais corrigée |
| `rubrique` | texte | | non | `produits`, `travaux_entretien`, `travaux_neufs`, `autres_frais` ; informatif, déduit du poste si absent |
| `exercice` | entier | année | oui | 1500 ≤ exercice ≤ 2999 |
| `date_operation` | date ISO | | non | si présente, elle prime sur `exercice` pour le calcul de période ; son année doit être celle de `exercice` (± 1 pour une écriture de clôture), sinon avertissement |
| `montant_eur` | numérique ≥ 0 | euro | oui | **toujours positif ou nul** ; le sens vient de `sens` (convention de `registre7_ecriture()`). Un montant négatif est une erreur, jamais interprété comme un sens inverse |
| `quantite` | numérique ≥ 0 | selon `unite` | non | |
| `unite` | texte | | si `quantite` | `m3` pour un volume de bois ; obligatoire dès que `quantite` est renseignée |
| `essence` | texte | | non | code d'essence (quatre lettres de `species`, ex. `QUPE`) ; requis pour qu'une vente `bois_sur_pied` fournisse un prix par essence |
| `id_foret` | UUID | | oui | rattachement forêt ; égal à `foret_id` du manifeste |
| `id_ugf` | texte | | non | rattachement à l'UGF, même clé que le tableau d'inventaire de la spec § 7 |
| `id_parcelle` | texte | | non | rattachement cadastral ; si `id_ugf` est vide, le flux est compté à l'échelle forêt |
| `reference` | texte | | non | pièce (titre de recette, facture, mandat) |
| `libelle` | texte | | non | |
| `dispositif_fiscal` | texte | | non | `defi_travaux`, `defi_foret`, `defi_contrat`, `monichon`, `ifi`, `autre` |

**Sens des montants.** Tous les montants sont positifs ; `recettes_eur = Σ montant_eur (sens = recette)`, `depenses_eur = Σ montant_eur (sens = depense)`, `solde_eur = recettes_eur − depenses_eur`. Cette arithmétique est celle de `v_bilan_financier` : le lecteur doit retrouver, pour chaque exercice complet, les mêmes totaux que `sommier_bilan_financier()`.

**Données personnelles.** La colonne `tiers` du registre 7 (acheteur, affouagiste, entreprise) **n'est pas exportée** : `nemeton` n'en a pas besoin pour calculer, et le minimum de données suit le principe de `sommieR` (registre7, note sur les données personnelles). Un fichier qui la contient est accepté mais la colonne est ignorée et jamais conservée.

## 4. Table `prelevements.csv` (une ligne = un lot de bois prélevé)

Lie les flux au capital (volume sorti du sommier) et porte l'essence quand l'écriture de vente ne la porte pas.

| Colonne | Type | Unité | Obligatoire | Règle |
|---|---|---|---|---|
| `id_prelevement` | texte | | oui | unique |
| `id_flux` | texte | | non | écriture de vente associée (`flux.csv`) |
| `date_prelevement` | date ISO | | non | |
| `exercice` | entier | année | oui | |
| `essence` | texte | | oui | code quatre lettres |
| `classe_diametre_cm` | numérique | cm | non | borne inférieure de classe, pas de 5 cm |
| `volume_m3` | numérique > 0 | m³ | oui | volume prélevé, bois fort tige |
| `id_ugf`, `id_parcelle` | texte | | non | comme § 3 |

Si `id_flux` est renseigné, la somme des `volume_m3` des lots liés à une écriture `bois_sur_pied` doit égaler la `quantite` (en `m3`) de l'écriture à 1 % près ; sinon avertissement `nemeton_vr_contrat_volume_incoherent` (jamais corrigé en silence). La ventilation par essence d'un flux sans `essence` vient de ces lots.

## 5. Version du contrat

* `contrat_version` = `MAJEUR.MINEUR`. **Mineur** : ajout de colonnes facultatives ou de valeurs autorisées ; le lecteur v1.x lit tout fichier 1.y, ignore les colonnes inconnues (avertissement) et refuse rien. **Majeur** : changement de sens, de type ou d'unité d'une colonne, retrait ou ajout d'une colonne obligatoire ; le lecteur v1.x **refuse** un fichier 2.x (erreur `nemeton_vr_contrat_version`) plutôt que de le lire de travers.
* Toute évolution est notée dans ce fichier (journal ci-dessous) et dans la NEWS de `nemeton` et de `sommieR`.

## 6. Règles de validation (côté `nemeton`)

Le lecteur valide tout avant de calculer et rend des erreurs de classe nommée ; il ne corrige jamais une valeur.

| Classe d'erreur | Cas |
|---|---|
| `nemeton_vr_contrat_version` | `contrat_version` absente, mal formée ou de majeur inconnu |
| `nemeton_vr_contrat_colonne` | colonne obligatoire absente ou type non convertible |
| `nemeton_vr_contrat_poste` | `poste` inconnu |
| `nemeton_vr_contrat_sens` | `sens` ne correspond pas au poste, ou valeur hors `recette`/`depense` |
| `nemeton_vr_contrat_montant` | `montant_eur` négatif, non fini ou manquant |
| `nemeton_vr_contrat_monnaie` | `monnaie` autre que `EUR` |
| `nemeton_vr_contrat_unite` | `quantite` sans `unite` |
| `nemeton_vr_contrat_doublon` | `id_flux` ou `id_prelevement` dupliqué |
| `nemeton_vr_contrat_date` | date non ISO ou hors bornes (`exercice` hors 1500–2999) |
| `nemeton_vr_contrat_foret` | `id_foret` différent de `foret_id` du manifeste |

Avertissements (le calcul continue, le message est rendu à l'appelant) : colonne inconnue ignorée ; `tiers` ignoré ; `sinistres.csv` ignoré ; volume incohérent entre flux et prélèvements ; `date_operation` hors de l'exercice.

## 7. Exemple minimal (`flux.csv`)

```
id_flux,poste,sens,exercice,date_operation,montant_eur,quantite,unite,essence,id_foret,id_ugf,reference
f001,bois_sur_pied,recette,2026,2026-03-12,18400,320,m3,QUPE,0b9f0c1e-0000-4000-8000-000000000001,ugf_01,TR-2026-014
f002,reboisement,depense,2026,,3200,,,,0b9f0c1e-0000-4000-8000-000000000001,ugf_02,F-118
f003,impots_fonciers,depense,2026,,640,,,,0b9f0c1e-0000-4000-8000-000000000001,,
```

## Journal des versions

* **1.0** (2026-12-05) : première version, flux + prélèvements ; `sinistres.csv` réservé au lot 3.
