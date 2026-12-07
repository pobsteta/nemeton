# SOURCES - déflateur IPC (mission 167, relu par la mission 177)

> Le fichier livré est `deflateur_ipc.csv`, dans ce même dossier (colonnes `annee`, `indice`, `serie_id`, `source`, `url`, `date_extraction`). Il remplace le `ipc_insee.csv` de travail de la mission 167, qui n'est pas dans le dépôt. **Relecture contre l'API de l'Insee faite le 2026-12-06 (mission 169) : 0 écart sur les 36 années.** Les prix des bois ne sont pas décrits ici : ils sont sourcés ligne à ligne dans `p4_prix_reference.csv` (colonnes `source`, `page`, `licence`, `url`).

Propriétaire : Pascal. Date de lecture : 2026-12-06. Décision éclairée : déflater les valeurs en euros constants (spec 076 § 4.3) et savoir quels prix la mission 169 peut utiliser sans en inventer (§ 6).

## 1. IPC annuel moyen, Insee (fichier livré : `deflateur_ipc.csv`)

| Question | Réponse |
|---|---|
| Pourquoi | Ramener des euros d'années différentes à une année de référence (euros constants). Seuls les rapports entre années servent : la base (2015=100) importe peu. |
| Qui | Insee, pour mesurer l'évolution des prix payés par les ménages. |
| Quoi | idBank **001764363**, « Indice annuel des prix à la consommation - Base 2015 - Ensemble des ménages - France - Ensemble - Séries arrêtées ». Moyenne arithmétique des 12 indices mensuels. 36 années, 1990 à 2025. |
| Comment | Lu par l'API SDMX ouverte de la BDM (sans clé), le 2026-12-06. |
| Où | France (y compris Dom hors Mayotte selon la définition Insee de l'IPC ; à confirmer dans la fiche méthode, non lu ici), ensemble des ménages, ensemble des produits (tabac compris). |
| Quand | Dernière mise à jour 2026-01-15. Série arrêtée en décembre 2025. 2025 est la dernière année complète en base 2015. |
| Combien | 2 décimales déclarées ; les valeurs de 1990 à 2005 sont arrivées avec 1 décimale (précision de l'Insee pour ces années, ou arrondi à la lecture : non tranché). Écart d'arrondi sans effet sur un déflateur (< 0,1 %). |
| Licence | Licence Ouverte / Open Licence 2.0 (Etalab), mention « Source : Insee » et date de dernière mise à jour. Vérifiée sur https://www.insee.fr/fr/information/2008466 (mentions légales, mise à jour 13/04/2026). |
| URL | https://bdm.insee.fr/series/sdmx/data/SERIES_BDM/001764363?startPeriod=1990&endPeriod=2026 ; page : https://www.insee.fr/fr/statistiques/serie/001764363 |

Pièges rencontrés :
- 001763852 est « Ensemble **hors tabac** » (mensuel), pas l'ensemble : ne pas l'utiliser.
- 001759970 est la série **mensuelle** de l'ensemble (base 2015, 1990-2025) : sert de contrôle, pas de série annuelle.
- Changement de base : depuis l'IPC de janvier 2026, l'Insee publie en base 2025=100 (série 011814630 selon le jeu data.gouv.fr de l'Épicycle, non vérifiée par moi). Pour 2026 et après, il faudra ou bien la nouvelle série (avec un coefficient de raccord pris chez l'Insee, jamais calculé par nous), ou bien la série de raccord publiée par l'Insee. Décision à prendre à la release suivant la publication de la moyenne 2026 (janvier 2027).
- Le jeu data.gouv.fr « Indice des prix à la consommation - Base 2015 - Ensemble des ménages - France IPC » (62de9a202f1e7ddee9c7d19d) est produit par **Épicycle**, pas par l'Insee, sous **CC BY-SA** (share-alike) : à ne pas recopier dans nemeton. Le jeu Insee « jeu de données principal » (6983dff81f90da358ccf74d8, LO 2.0) est dans un format d'archive non standard : non exploité.

### Comparaison (deux chemins, un même producteur)
1. Série annuelle 001764363 (publiée par l'Insee).
2. Moyenne des 12 mois de la série mensuelle 001759970 (432 observations lues, 1990-01 à 2025-12), recalculée à la main pour 5 années :

| Année | Moyenne mensuelle recalculée | Série annuelle | Écart |
|---|---|---|---|
| 1990 | 67,426 | 67,4 | arrondi |
| 2008 | 93,205 | 93,21 | arrondi |
| 2015 | 99,999 | 100,0 | arrondi |
| 2022 | 112,008 | 112,01 | arrondi |
| 2025 | 120,952 | 120,95 | arrondi |

Troisième repère indépendant : l'Insee (Informations rapides, moyennes annuelles 2025) publie +0,9 % en 2025 et +2,0 % en 2024 ; les valeurs lues donnent 120,95/119,82 = +0,94 % et 119,82/117,47 = +2,00 %. Concordance.

Limites honnêtes : les 31 autres années n'ont pas été recalculées à la main ; les deux chemins ont le même producteur (Insee), donc une erreur de méthode Insee ne serait pas vue. Le risque de transcription est levé : le CSV livré a été relu contre l'API (0 écart, 2026-12-06). Aucun écart relevé entre sources.

Rafraîchir : une fois par an, en janvier-février (moyennes annuelles publiées en janvier). Relire l'idBank annuel de la série de base 2025 (ou la série de raccord de l'Insee), ajouter l'année, dater la lecture. Commande de contrôle : `curl "https://bdm.insee.fr/series/sdmx/data/SERIES_BDM/001764363?startPeriod=1990&endPeriod=2026"`.
