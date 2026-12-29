# Protocole — embedding mensuel de la forêt, premier temps (mission 378)

Fixé avant tout calcul. Brief : `brief-alphaearthnemeton-embedding-mensuel.md` (nemetonplateforme).

## Question

Presto (mensuel, sans réentraînement) reconnaît-il mieux l'essence et la hauteur
qu'AlphaEarth (annuel) et que des statistiques mensuelles simples, sur des massifs
qu'il n'a pas vus ?

## Massifs (graine 378)

- Massif : fenêtre de 2,56 km (256 × 256 pixels de 10 m, Lambert-93), tirée au hasard.
- Les 12 régions de métropole continentale sont partagées au sort : 6 pour apprendre,
  6 pour contrôler. Aucune région ne sert aux deux.
- Un tirage est gardé si la fenêtre porte au moins 100 ha de peuplements purs
  (BD Forêt V2) et un vol LiDAR HD daté de 2021 à 2024.
- Visé : 16 massifs d'apprentissage, 12 de contrôle. Au-delà de 6 h de calcul on
  réduit ; sous 10 massifs de contrôle, on s'arrête.
- Pixels : 200 au plus par massif, tirés au sort dans les peuplements purs rognés de
  20 m, à parts égales entre les essences présentes.
- Année des images : celle du vol LiDAR.

## Vérités

- **Essence** : BD Forêt V2, peuplements purs (sapin et épicéa confondus). La V3 de
  test n'est pas utilisée : une seule référence partout. Pixels de moins de 5 m de
  haut écartés (coupes depuis la V2). Classes jugées : celles présentes dans au moins
  2 massifs d'apprentissage.
- **Hauteur** : MNH LiDAR HD de l'IGN lu à 1 m ; 95e centile dans le pixel de 10 m.

## Entrées (mêmes pixels)

1. **AlphaEarth** annuel, 64 valeurs.
2. **Presto** (commit `11e207a668a34336ced1d8e492a1bd5849b96c4a`, poids fournis), 12 mois,
   128 valeurs : Sentinel-2 L2A (Sen2Cor, médiane des dates claires du mois, SCL 4, 5, 7,
   décalage de 1000 retiré), Sentinel-1 RTC (moyenne du mois, en dB), altitude et pente
   (Copernicus 30 m), position ; un mois sans image claire est **masqué**.
3. **Presto avec météo** : en plus, température moyenne (K) et pluie (moyenne
   journalière du mois, en m), ERA5 par Open-Meteo. « Sans météo » : ces deux-là masquées.
4. **Témoin simple** : par mois, moyenne et écart-type de NDVI, NDMI, NBR et de VV, VH ;
   un mois vide prend la médiane de l'apprentissage.
5. **Plancher** : altitude, latitude, longitude.

## Modèle de lecture (le même pour tous)

Entrées centrées-réduites sur l'apprentissage. Essence : régression logistique, classes
équilibrées. Hauteur : régression ridge. La pénalité est choisie dans une grille commune
par validation croisée **par massif**, sur l'apprentissage seul.

## Mesures et règle

- Essence : exactitude équilibrée (moyenne des rappels). Hauteur : erreur quadratique
  moyenne (RMSE, m). Exactitude brute et R² donnés à titre d'information.
- Intervalle à 95 % du gain par tirage avec remise des massifs de contrôle (2000 tirages,
  graine 378), les deux méthodes sur le même tirage.
- **Presto est retenu** pour une cible s'il fait mieux qu'AlphaEarth **et** que le témoin,
  les deux intervalles du gain au-dessus de zéro. La variante jugée est « sans météo » ;
  « avec météo » est donnée à côté. Si le témoin fait aussi bien, garder le témoin ;
  si rien ne dépasse AlphaEarth, arrêter.
- Contre-épreuve : étiquettes d'apprentissage mélangées, le score doit tomber au hasard.
- Résultat aussi selon la part de mois sans image claire.

## Note du 2026-12-29 (après les calculs)

Le texte ci-dessus n'est pas réécrit. Les autres textes de l'étude disent désormais
« signature » (*embedding*). Écarts constatés à la relecture, détaillés dans les limites de
`RAPPORT.md` : Presto a appris sur du L1C et non du L2A ; son radar vient d'un seul sens
d'orbite ; 4 régions d'apprentissage et 5 de contrôle sont réellement couvertes.
