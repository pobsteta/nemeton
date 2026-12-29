# Signature mensuelle, second temps : arbres morts, coupes, dépérissement

## Réponse

**Non : selon la règle écrite d'avance au protocole, la signature mensuelle de Presto n'est retenue
nulle part.** Elle ne fait mieux, de façon démontrée, ni que la signature annuelle d'AlphaEarth ni
que de simples indices mensuels. Pour **dater les coupes**, elle fait moins bien que les indices comparés à l'année d'avant ; c'est cette
comparaison, que Presto ne reçoit pas, qui fait leur avance (voir « Vérifié à la relecture »).

| Question | Presto sans météo | Comparé à | Gain (intervalle à 95 %) | Lecture |
|---|---|---|---|---|
| Coupe : quoi | 0,808 | AlphaEarth 0,815 | −0,008 (−0,058 à +0,042) | pas de gain démontré |
| | | Indices 0,781 | +0,027 (−0,022 à +0,074) | pas de gain démontré |
| Coupe : quand | 0,711 | Indices 0,796 | −0,084 (−0,155 à −0,017) | **moins bien** |
| Dépérissement : quoi | 0,862 | AlphaEarth 0,877 | −0,015 (−0,069 à +0,036) | pas de gain démontré |
| | | Indices 0,856 | +0,006 (−0,060 à +0,074) | pas de gain démontré |
| Dépérissement : quand | 0,627 | Indices 0,645 | −0,018 (−0,154 à +0,120) | pas de gain démontré |

« Pas de gain démontré » ne veut pas dire « démontré sans gain » : les intervalles laissent encore
possible un gain d'environ 0,04 sur AlphaEarth, 0,07 sur les indices pour dire quoi, et 0,12 pour
dater le dépérissement (comme une perte de 0,15).

**Recommandation : ne pas ajouter Presto à la plateforme ; garder AlphaEarth pour dire quoi et les
indices mensuels pour dater les coupes.** Changerait l'avis : un modèle mensuel (ajusté à la forêt,
ou nourri en L1C) qui dépasse à la fois AlphaEarth et les indices sur des lieux de contrôle, avec des
intervalles au-dessus de zéro. **Les arbres morts sont abandonnés** : trop peu de forêts.

## Ce que donnent les dates

- Coupes (108 événements, 105 intacts, 66 lieux) : à deux mois près, les indices en signalent 65 %,
  Presto 55 % ; manquées 16 % contre 24 % ; intacts alertés à tort 6 % contre 12 %.
- Dépérissement (32 événements, 45 intacts, 20 lieux) : faible pour tous, 47 % à deux mois près avec
  les indices (18 % de fausses alertes sur les intacts), 34 % avec Presto (9 %).

Tous les tableaux : `resultats2.md`. 734 points lus sur 734 (un lieu en échec, rattrapé à la
seconde passe).

## Contrôle : étiquettes mélangées

Coupe : 0,47 à 0,54, proche du hasard. Dépérissement : 0,49 à **0,58**, au-dessus de 0,5. Avec 131
points de contrôle groupés en 25 lieux et des entrées qui se ressemblent, c'est **compatible avec du
bruit de petit échantillon**. La relecture l'a confirmé avec vingt mélanges (voir plus bas). Les
petits écarts du dépérissement restent à lire avec prudence.

## Limites

- Images en **L2A** alors que Presto a appris sur du **L1C** : aucun essai en L1C.
- Dépérissement surtout en Allemagne (événements de contrôle : Allemagne 50, Tchéquie 4).
- **2 passages radar par mois** au plus.
- Pour le « quand », Presto ne reçoit pas l'écart à l'année d'avant que les indices reçoivent.
- La question « quoi » voit des images postérieures à l'événement.
- Presto tel quel, avec une lecture linéaire ; dates de DISFOR à 31 jours près pour le « quand ».

- Au dépérissement, l'altitude et la position seules atteignent déjà **0,683** (0,552 à 0,817) : une
  part des 0,86 à 0,88 peut venir du lieu, pas de l'arbre. À la coupe, ce témoin reste à 0,488.
- « Quand » du dépérissement : 31 événements de contrôle sur 32 sont allemands ; indicatif seulement.
  Rien n'est dit du chêne ni de la France.
- Un intact est jugé couvert du 1er février au 30 novembre, pas « toute l'année » comme l'écrit le
  protocole ; sans les deux intacts de contrôle touchés, −0,084 devient −0,089.

Licences de Presto et d'AlphaEarth : `RAPPORT.md`, « Sources et licences ».

## Vérifié à la relecture (2026-12-29)

Calculs du relecteur, **après coup et hors protocole**, sur les mêmes données ; ils éclairent la
réponse, ils ne la fondent pas.

- Scores et gains refaits avec un autre code : identiques, bornes à 0,01 près.
- Vingt mélanges d'étiquettes : moyenne 0,51 à 0,54 au dépérissement (étendue 0,18 à 0,79), 5 à 7 sur
  vingt atteignent 0,58 ; c'est du bruit, pas une fuite.
- Score « quand », selon que l'entrée reçoit ou non l'écart à l'année d'avant :

| Entrée | Coupe | Dépérissement |
|---|---|---|
| Indices avec l'écart (protocole) | 0,796 | 0,645 |
| Indices sans l'écart | 0,656 | 0,461 |
| Presto sans météo (protocole) | 0,711 | 0,627 |
| Presto avec l'écart | 0,735 | 0,685 |
| Presto avec tous les indices | 0,782 | 0,648 |

Ajouté à tous les indices, Presto n'apporte rien de démontré : −0,014 (−0,049 à +0,021) à la coupe,
+0,002 (−0,103 à +0,093) au dépérissement. **La recommandation tient.**

## Arbres morts debout : cible abandonnée

- Les pages de deadtrees.earth ne donnent qu'un nom de lieu, ni coordonnées ni contours.
- Ses jeux **publiés** (Hugging Face, `ayushi3536/deadtree.earth-aerial-train_cc_by` et
  `-aerial-bench`, CC BY 4.0, sans compte) donnent le centre de chaque orthophoto, des tuiles
  GeoTIFF et des masques de mortalité (dessinés par modèle, relus par des experts orthophoto par
  orthophoto).
- Sur **2 196 orthophotos**, **10** sont en France métropolitaine avec du mort (plus de 0,1 % d'au
  moins une tuile), soit **9 lieux distincts au plus** (à 1 km près) : Limousin (3), Vosges (3),
  Landes (1), Médoc (1), Royans (1). Le seuil est de 30 foyers dans **10 forêts** : il est hors
  d'atteinte, quel que soit le nombre de foyers. Aucune vignette n'a donc été relue.
- Refaire le compte : `deadtrees2.py`.
- Non exploré : les autres jeux français du site (contours accessibles seulement par son interface
  interne, à clé : pas essayé) et les images de l'entrepôt Recherche Data Gouv citées par
  certaines pages (en maintenance le 2026-12-29).

## DISFOR : ce qu'il offre, ce qui manque

DISFOR (JR-DIGITAL, CC BY 4.0), 3 823 pixels de 10 m suivis par Sentinel-2.

| Classe | Points | Surtout | Précédé d'un sain, à 31 jours près |
|---|---|---|---|
| Coupe rase (211) | 557, 16 tuiles | Suède 216, Finlande 118, France 93 | 391 |
| Dépérissement à scolytes (231) | 250, 7 tuiles | **Allemagne 218**, Tchéquie 29 | 85 |
| Intact (110) | 3 516, 21 tuiles | Allemagne 614, Espagne 574, Suède 531 | — |

- Les années des événements vont de 2015 à 2024 (coupes surtout 2018 à 2021, dépérissement surtout
  2019).
- La date est celle de la première image où l'événement se voit ; sa précision est l'écart avec la
  dernière image saine (médiane : 15 jours pour les coupes, 53 pour le dépérissement).
- **Manquent** : le radar, la météo, l'altitude et AlphaEarth, lus à part. L'essence n'est pas
  donnée.
- **Version des images** : L2A (classe SCL fournie) ; les valeurs n'ont pas le décalage de 1000
  (constaté sur les minima par année). Presto a appris sur du **L1C** : aucun essai en L1C n'a été
  fait ici (le seau public de Google le permettrait peut-être, non vérifié). C'est une limite.

## Points tirés (`points2.csv`, graine 389)

| Cible | Événements : apprentissage / contrôle | Intacts : apprentissage / contrôle | Lieux de contrôle (événements) |
|---|---|---|---|
| Coupe | 113 / 130 | 113 / 130 | 72, 14 pays |
| Dépérissement | 70 / 54 | 47 / 77 | 15, 2 pays |

Le dépérissement compte moins d'intacts que d'événements du côté apprentissage : un intact pris
hors du lieu de son événement suit le camp de son propre lieu.
