# Protocole — signature mensuelle, second temps (mission 389)

Fixé avant tout score. Brief : `brief-alphaearthnemeton-embedding-mensuel.md`.

## Cibles

- **Arbres morts debout : abandonnée au comptage** (voir `RAPPORT-2.md`) : au plus 9 forêts
  métropolitaines avec du mort dans les jeux publiés, sous le seuil de 10.
- **Coupe** : DISFOR, classe 211 (coupe rase). Les coupes sanitaires (220) sont écartées.
- **Dépérissement** : DISFOR, classe 231 (scolytes).
- **Intact** : DISFOR, classe 110.

## Points (graine 389)

- Événement : premier segment 211 ou 231 d'un point, précédé d'un segment sain (110, 121, 122),
  commencé de 2018 à 2024, avec au plus **62 jours** entre la dernière image saine et la première
  image de l'événement. La date de DISFOR est le début du segment.
- **Lieu** : maille de 20 km (EPSG:3035).
- Au plus 3 coupes et 8 dépérissements par lieu ; 250 coupes au plus.
- Un intact par événement, couvert toute l'année de l'événement par un segment 110 : du même lieu
  si possible, sinon de la même tuile Sentinel-2, sinon du même pays ; jamais repris. Il reçoit la
  même date fictive que son événement.
- Lieux partagés au sort, moitié apprentissage, moitié contrôle, pays par pays ; le même partage
  pour les deux cibles.

## Images

- Sentinel-2 : les séries de DISFOR (**L2A**, valeurs sans le décalage de 1000), dates SCL 4, 5, 7.
  Un mois sans image claire est masqué. Pas d'essai en L1C.
- Sentinel-1 RTC (Planetary Computer), **un seul sens d'orbite** par lieu (le plus fourni), au plus
  4 passages par mois, moyenne mensuelle, en dB.
- Altitude et pente Copernicus 30 m ; météo ERA5 (Open-Meteo) ; AlphaEarth de l'année.

## Question « quoi »

Événement ou intact, sur l'année civile de l'événement (douze mois, donc aussi des images
postérieures à l'événement, comme AlphaEarth). Entrées : AlphaEarth ; Presto sans météo (jugée) et
avec ; indices mensuels (moyenne et écart-type de NDVI, NDMI, NBR, VV, VH) ; altitude, latitude,
longitude. Lecture : `lecture.apprendre`, logistique à classes équilibrées, pénalité choisie par
lieu sur l'apprentissage. Mesure : exactitude équilibrée.

## Question « quand »

- Seuls les événements à **31 jours** au plus de précision, et leurs intacts.
- Douze mois lus par point. Le mois de DISFOR y est placé au sort entre le 4e et le 9e, pour que
  la place ne dise rien.
- Au mois m, aucune image postérieure à m. Presto : signature des douze mois finissant à m. Indices :
  NDVI, NDMI, NBR, VV, VH du mois m et leur écart au même mois de l'année d'avant.
- Lecture mensuelle apprise sur l'apprentissage : positifs, les mois 0 à +5 après l'événement ;
  négatifs, les mois d'avant et tous les mois des intacts.
- **Règle du mois** : premier mois dont la probabilité atteint un seuil. Le seuil (0,05 à 0,95) est
  choisi sur l'apprentissage seul (prédictions croisées par lieu) pour rendre maximal le score
  ci-dessous.
- **Score** : moyenne de la part des événements signalés à ±2 mois et de la part des intacts sans
  aucune alerte sur les douze mois. Donnés à côté : part à ±1 mois, écart médian, alertes trop tôt,
  événements manqués, fausses alertes sur les intacts. AlphaEarth, annuel, n'est pas jugé.

## Règle de décision

Intervalle à 95 % des gains par tirage avec remise des **lieux** de contrôle (2000 tirages, graine
389). « Quoi » : Presto est retenu s'il fait mieux qu'AlphaEarth **et** que les indices, les deux
intervalles au-dessus de zéro. « Quand » : même règle contre les indices seuls. Si les indices font
aussi bien, les garder ; si rien ne dépasse AlphaEarth, arrêter. Une cible jugée sur moins de 10
lieux de contrôle, ou sur un seul pays, est **indicative**, sans verdict. Contre-épreuve : étiquettes
d'apprentissage mélangées, le score « quoi » doit tomber près de 0,5.

## Note du 2026-12-29 (avant tout score)

Essai sur un lieu : la lecture du radar et d'AlphaEarth est bornée par le débit. Pour tenir sous
6 heures, le radar est lu à **2 passages par mois** au plus (et non 4). Rien d'autre ne change.
