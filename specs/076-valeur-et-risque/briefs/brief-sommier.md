# Brief vers sommieR — paquet de flux du bilan « Valeur & risque » (contrat 1.0, révision 5)

> Émis le 2026-12-07 par la mission 177 de nemeton (spec 076, lot 1, annexe B n° 11 à 14). Copie de référence : `nemeton/specs/076-valeur-et-risque/` (`spec.md` annexes B et C, `contrat-flux.md`). Ce brief est une notification de travail, pas la source de vérité.

## Contexte

`nemeton` livre `bilan_valeur_risque()` (lot 1). Il lit un **paquet de flux** (Frictionless Data Package, contrat 1.0) que `sommieR` doit exporter. `nemeton` ne dépend jamais de `sommieR`. Règle commune : nouveaux champs et nouveaux postes seulement ; **jamais** de réécriture d'une entrée existante (le hachage du registre reste valable) ; toute correction passe par `corrige_id`.

## Demandes (ordre de la spec, annexe B)

1. **N° 11 — postes dédiés : TROIS, pas quatre** (décision de Pascal du 2026-12-06, amendement du 2026-12-07). Créer `assurances`, `desserte_equipements`, `foncier` dans `SOMMIER_POSTES_COMPTABLES` (sens `depense`, rubrique à fixer par vous). **Ne pas créer `reboisement_investissement`** : `reboisement` (déjà au registre 7) reste le poste de tout reboisement, compté par `nemeton` en investissement durable. Tant que les trois postes manquent, `nemeton` replie `autres_frais` (assurances, foncier) et `equipement` (desserte) avec l'avertissement `nemeton_vr_poste_de_repli`.
2. **N° 12 — essence, volume, lien vente ↔ lot, date d'exploitation.** Ajouter `essence` (code à quatre lettres) et `quantite`/`unite` (`m3`) aux **futures** écritures de vente du registre 7 ; exporter les lots (`prelevements.csv`) avec `id_flux` (clé étrangère : un lot dont l'`id_flux` est absent de `flux` est refusé) et `date_exploitation`. Fixer la sémantique de `date_evenement` (pièce ou paiement ?) et de `montant_eur` pour `bois_delivres`. Attendu par `nemeton` : `montant_eur` = **taxe d'affouage encaissée**, `date_evenement` = **date de délivrance**, `quantite` en `m3` = volume délivré. À confirmer ou à contredire dans la PR.
3. **N° 13 — régime de TVA par forêt** : `ht` / `ttc` / `inconnu` (défaut `inconnu`), porté dans le descripteur. `inconnu` donne l'avertissement `nemeton_vr_tva_inconnue`.
4. **N° 14 — export du paquet** : `flux.csv`, `prelevements.csv`, `correspondance_ugf.csv`, `datapackage.json` (corrections, drapeau de reprise, `ndp`, `statut_foret` `privee`/`publique`). `tiers` n'est **pas exporté**. Montants toujours positifs, le sens vient de `sens`.

## Ce qu'il faut savoir de la lecture côté nemeton

* Le lecteur suit le **descripteur** (ressources, chemins, champs obligatoires), jamais les noms de fichiers ; répertoire ou `.zip`.
* Les entrées remplacées (`corrige_id`) sont écartées ; aucune valeur n'est corrigée.
* Un prélèvement compte dans la période par sa `date_exploitation`. Une vente sur pied sans lot est supposée exploitée avant `t1` ; dans les deux ans avant `t1`, le bilan devient « indicatif ».
* Monnaie : `EUR` seulement.

## Retour attendu

Une PR dans `sommieR` par mission (11 à 14), selon le `CLAUDE.md` de `sommieR`. Dire dans la PR du n° 12 la sémantique retenue pour `date_evenement` et `bois_delivres`. Déplacer ce brief dans `~/dev/briefs/traites/` une fois traité.
