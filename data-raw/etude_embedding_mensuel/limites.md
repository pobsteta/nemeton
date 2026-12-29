## Limites

- **Presto tel quel** : entraîné sur le monde entier, à partir d'images Google Earth Engine.
  Ici Sentinel-2 et Sentinel-1 viennent du Planetary Computer (le radar y est corrigé du
  relief, « RTC », et non le GRD d'origine) et l'altitude de Copernicus 30 m au lieu de SRTM.
  Un échec condamne ce modèle avec ces entrées, pas l'idée d'une signature mensuelle.
- **L1C contre L2A** : Presto a appris sur du Sentinel-2 **L1C** (`openmapflow`, collection
  `COPERNICUS/S2`), l'étude lui donne du **L2A**. La relecture a essayé des décalages
  constants par bande, choisis par elle — **pas du vrai L1C** : sans météo, essence 0,354 au
  lieu de 0,339 et hauteur 6,40 m au lieu de 6,56 m ; avec météo, 0,370 et 6,56 m.
  AlphaEarth reste à 0,370 et 4,73 m. Le verdict ne changerait sans doute pas ; seul un essai
  en vrai L1C le prouverait. Ces chiffres ne sont pas refaits par les scripts de l'étude.
- **Composites mensuels** : le radar est ici moyenné sur les deux sens d'orbite, alors que
  Presto prend la médiane d'un seul sens ; son Sentinel-2 est aussi composé autrement
  (mosaïque et non médiane).
- **Châtaignier (26 pixels) et robinier (31)** viennent chacun d'un seul massif de contrôle,
  le même, et pèsent pourtant 2/8 du score d'essence.
- **Régions réellement couvertes** : 4 pour apprendre (Centre-Val de Loire, Normandie,
  Nouvelle-Aquitaine, Occitanie) et 5 pour contrôler (Île-de-France, Bourgogne-Franche-Comté,
  Grand Est, Auvergne-Rhône-Alpes, Provence-Alpes-Côte d'Azur), et non 6 et 6.
- **Pénalité en bord de grille** : la pénalité du modèle de lecture tombe au bord de la grille
  essayée (relevé par la relecture) ; une grille plus large pourrait déplacer un peu les scores.
- **Essence** : BD Forêt V2, plus ancienne que les images, photo-interprétée ; sapin et
  épicéa confondus ; peuplements purs seulement. La V3 de test n'a pas été utilisée.
- **Pixels** : 200 au plus par massif, à parts égales entre essences : les scores ne disent
  pas la part de bonnes réponses sur une carte réelle.
- **AlphaEarth** résume l'année entière ; ses auteurs l'ont construit avec, entre autres,
  des hauteurs mesurées par satellite (GEDI), ce qui l'avantage sur la hauteur.
- **Images** : au plus 5 dates Sentinel-2 et 6 passages radar par mois.
- **Petit modèle de lecture linéaire** : « altitude et position seules » est un plancher
  linéaire ; un modèle non linéaire en tirerait peut-être davantage.
- **Intervalles** : ils viennent du tirage des massifs de contrôle seulement ; ils ne disent
  rien de ce qu'aurait donné un autre lot de massifs d'apprentissage.
- **Barres d'incertitude de l'essence** : un tirage de massifs peut ne pas porter toutes les
  essences, ce qui décale vers le haut l'intervalle de chaque score pris seul. Les intervalles
  des gains, sur les mêmes tirages, sont ceux qui jugent.
- **Mois vides** : « peu » et « beaucoup » séparent aussi des massifs et des essences ; la
  comparaison entre ces deux colonnes ne dit pas l'effet des nuages seuls.
- **Temps de lecture** : 28 massifs en 1 h 10 environ à trois à la fois ; le premier, seul, a pris
  3 min 14 s. Lecture et mesures : 13 min sur 4 cœurs. Disque : 1,9 Go, surtout l'environnement.

## Sources et licences

Licences lues à la source le 2026-12-29.

| Source | Licence | Attribution ou mention |
|---|---|---|
| Presto (code et poids, dépôt `nasaharvest/presto`) | MIT | © 2024 Presto Authors |
| AlphaEarth (miroir Source Cooperative `tge-labs/aef`) | CC BY 4.0 | « The AlphaEarth Foundations Satellite Embedding dataset is produced by Google and Google DeepMind. » |
| IGN BD Forêt et LiDAR HD (fiches data.gouv.fr) | Licence Ouverte 2.0 | Source : IGN |
| Copernicus Sentinel-2 et Sentinel-1 (avis juridique Sentinel) | accès libre, complet et ouvert | « Contains modified Copernicus Sentinel data 2021-2024 » |
| Produit radar RTC du Planetary Computer (fiche de la collection) | CC BY 4.0 | texte d'attribution : non vérifié |
| Altitude Copernicus 30 m (licence COP-DEM GLO-30) | gratuite, avec mention | « produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved » |
| ERA5 (catalogue Copernicus CDS), servi par Open-Meteo | CC BY 4.0 (les deux) | « Contains modified Copernicus Climate Change Service information » ; Weather data by Open-Meteo.com |
| deadtrees.earth (métadonnées de chaque page) | CC BY 4.0 pour les jeux listés | deadtrees.earth et les auteurs de chaque jeu ; conditions d'utilisation du site : non vérifiées |

## Refaire

Voir `PROTOCOLE.md`, l'en-tête de `etude.py` et `requirements.txt` (versions figées). `predictions.csv` donne, pixel par pixel,
la vérité et la réponse de chaque entrée : les scores se refont sans les scripts.
