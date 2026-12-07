# Brief vers nemetonshiny — onglet « Valeur & risque » (spec 076, lot 1)

> Émis le 2026-12-07 par la mission 177 de nemeton (spec 076, annexe A n° 15 et 16). À traiter **après** la release de `nemeton` qui porte `bilan_valeur_risque()` et **après** les missions `sommieR` 11 à 14. Copie de référence : `nemeton/specs/076-valeur-et-risque/spec.md` (§ 7, annexes A et C) et `contrat-flux.md`. Guide de lecture : vignette `valeur-risque_fr` de nemeton.

## Règles de la maison

Aucune logique métier dans `mod_*.R` : l'onglet appelle les fonctions exportées de `nemeton`. Tous les textes passent par `i18n$t("clé")` (FR/EN, `TRANSLATIONS`). Ne rien calculer dans l'app : afficher ce que `bilan_valeur_risque()` rend.

## Demandes

1. **N° 15 — créer l'onglet « Valeur & risque »**, distinct du radar (euros hors radar) :
   * **Capital** : `capital$vc_t1_eur` (et `vc_t0_eur`), répartition `par_classe`, `essences_sans_prix` signalées (valeur partielle `vc_partiel_eur`, jamais zéro).
   * **Taux** saisissable (`taux_proprietaire`, proportion par an dans [0 ; 0,20], erreur `nemeton_vr_taux_invalide`), affiché avec sa source (`taux`).
   * **Prix** avec leur source (saisie, prix réel estimé, référence publique provisoire) et l'année des euros ; **déflateur** affiché (`deflateur` : série, source, base) et modifiable.
   * **Bilan avec et sans aide** (`bilan$bilan_sans_aide_eur`, `bilan_avec_aide_eur`, versions `_ha_an`), recettes, dépenses par ligne, subventions ; **investissements durables** et **avantage aux habitants** (affouage) **à part**, hors du bilan.
   * **Fourchette** à 95 % (`fourchette`) quand elle existe ; sinon dire pourquoi (statut, `indicatif_raisons`).
   * **Statut** visible : `complet`, `indicatif` (avec raisons), `sans_second_inventaire`, `sans_flux`, `sans_flux_en_periode`. Ne jamais présenter un bilan `NA` comme complet.
   * **Inventaire** tiré du projet par `inventaire_depuis_projet()` (volume par tige : `tarif_schaeffer_ifn()` ou colonne `volume_m3`), surface d'UGF fournie par l'app.
   * Avertissements `nemeton_vr_*` : les relayer à l'utilisateur, dans sa langue (clés i18n), sans les avaler.
2. **N° 16 — relire l'export de `sommieR`** : le transport du paquet (fichier, zip, dossier du projet) est **à arrêter par vous avec `sommieR`** ; passer le chemin à `flux =` de `bilan_valeur_risque()`. **Sans sommier** : pas d'erreur, `flux = NULL`, vue Capital seule, **bilan masqué** (`sans_flux`).

## Points d'attention

* Reboisement : un seul poste, `reboisement`, toujours investissement durable (amendement du 2026-12-07). Ne rien afficher sous le nom `reboisement_investissement`.
* Limite du déflateur : la série Insee s'arrête en décembre 2025 ; pour `t1` en 2026 ou après, l'erreur `nemeton_vr_deflateur_manquant` est normale jusqu'en janvier 2027 : l'afficher clairement, ne pas extrapoler.
* Prix de référence : provisoires, exigent un statut privé/public (descripteur, sinon paramètre explicite).
* Terrain : la forêt fictive des fixtures de la mission 166 ; puis un projet réel avec sommier, **à nommer par Pascal**.

## Retour attendu

Une PR dans `nemetonshiny`, selon son `CLAUDE.md`. Déplacer ce brief dans `~/dev/briefs/traites/` une fois traité.
