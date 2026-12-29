# Signature mensuelle, second temps : arbres morts, coupes, dépérissement

## Réponse

**Pas encore de réponse pour les coupes ni le dépérissement : le calcul tourne** (voir
`LISEZMOI-2.md`). Aucun score n'a été lu. **Les arbres morts sont abandonnés** : trop peu de forêts.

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
