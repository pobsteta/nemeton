# Faut-il un seuil d'alerte ICD par essence ?

## Résumé

L'ICD met aujourd'hui un pixel en alerte sous **−2** deux mois de suite, pour toutes les essences.
On a cherché le seuil qui mettrait en alerte à tort **5 % des pixels supposés sains par an**
(1 hectare sain sur 20), hors années sèches. **Rien n'est changé dans le paquet.**

| Essence | Alertes à tort à −2 (contrôle) | La règle du protocole dit | Seuil (intervalle à 95 %) | Au nouveau seuil, au contrôle |
|---|---|---|---|---|
| Chêne | 8,1 % [3,3 ; 13,9] | proposer **−2,45** | [−3,30 ; −1,15] | 5,1 % [1,6 ; 9,3] |
| Hêtre | 1,2 % [0,2 ; 2,6] | proposer **−1,05** | [−1,40 ; −0,80] | 4,7 % [2,2 ; 7,8] |
| Sapin-épicéa | 5,1 % [3,2 ; 7,5] | **garder −2** | (réglage : −1,70 [−2,20 ; −1,20]) | 7,4 % : hors 3-7 % |
| Douglas | 5,8 % [2,9 ; 9,8] | **garder −2** | (réglage : −2,20 [−2,50 ; −1,85]) | sans objet : −2 est déjà dans 3-7 % |

Chaque essence repose sur 11 forêts de réglage et 11 de contrôle, sauf le hêtre : 10 de contrôle,
deux fenêtres tirées se recouvrant (au moins 10 exigées). Les
quatre ont donc assez de forêts au sens du protocole, mais **les intervalles restent larges** :
les forêts se ressemblent peu (à −2, certaines n'ont aucune alerte, d'autres 13 à 33 % ; 8 % au
plus pour le hêtre).

**Ce que l'étude permet de dire, essence par essence :**

- **Hêtre** : le résultat le plus net. À −2, le hêtre sain n'est presque jamais en alerte hors
  années sèches (il n'est suivi que deux mois, qui doivent être bas tous les deux). Passer à
  −1,05 rend l'alerte bien plus facile : environ quatre à cinq fois plus d'alertes hors années
  sèches, et surtout en année sèche. La moyenne des années sèches (13,6 %) cache 2020 :

  | Pixels de hêtre supposés sains en alerte | 2018 | 2019 | **2020** | 2022 |
  |---|---|---|---|---|
  | à −2 | 6,0 % | 2,7 % | **9,3 %** | 0,0 % |
  | à −1,05 | 14,2 % | 6,0 % | **34,0 %** | 0,1 % |

  En 2020, un hêtre supposé sain sur trois serait en alerte.
- **Chêne** : la règle passe, **de justesse**. L'intervalle du seuil contient −2 et celui de la
  part à −2 contient 5 % : on ne distingue pas vraiment −2,45 de −2. Le seuil va de **−1,85 à
  −2,60** selon la forêt de réglage que l'on retire, et vaut **−1,55, −3,30 ou −1,45** si l'on
  règle sur 2021, 2023 ou 2024 seule. D'une année à l'autre, la part à −2 va de 0,4 % à 12 %.
- **Sapin-épicéa** et **Douglas** : on garde −2.

**Avis :** ne rien changer pour le chêne sans plus de forêts. Pour le hêtre, ne passer à −1,05
que si l'on accepte ce que donne une année comme 2020, et après avoir vérifié sur des hêtres malades
(cette étude n'en a aucun). C'est à Pascal de trancher.

Si un seuil changeait, « surveillance » et « alerte forte » suivraient dans la même proportion :
chêne −1,84 et −3,68 ; hêtre −0,79 et −1,58.

**Ce que cela ne prouve pas :** que l'ICD voit mieux la maladie. Un seuil plus sévère (chêne)
manque plus de malades ; un seuil moins sévère (hêtre) alerte plus souvent.

## Détail par essence (pixels-années sains, hors années sèches)

| | Chêne | Hêtre | Sapin-épicéa | Douglas |
|---|---|---|---|---|
| Forêts réglage / contrôle | 11 / 11 | 11 / 10 | 11 / 11 | 11 / 11 |
| Pixels suivis (20 m) | 8 209 | 8 003 | 9 556 | 6 284 |
| Part des pixels-années jugés sains | 95 % | 99 % | 88 % | 91 % |
| Pixels-années réglage / contrôle | 10 527 / 13 013 | 11 560 / 12 368 | 11 860 / 13 454 | 9 466 / 7 831 |
| Part à −2, réglage | 7,0 % | 1,0 % | 3,5 % | 6,4 % |
| Part à −2, contrôle | 8,1 % | 1,2 % | 5,1 % | 5,8 % |
| Seuil réglé | −2,45 | −1,05 | −1,70 | −2,20 |
| Part au seuil réglé, réglage / contrôle | 4,9 / 5,1 % | 5,1 / 4,7 % | 4,9 / 7,4 % | 5,0 / 4,6 % |
| Années sèches à −2 | 2,2 % | 4,5 % | 7,6 % | 5,6 % |
| Années sèches au seuil réglé | 1,4 % | 13,6 % | 11,0 % | 4,3 % |

Les années sèches (2018, 2019, 2020, 2022) ne font pas toujours plus d'alertes : la normale de
chaque pixel est la médiane des autres années, sèches comprises. Par année : `par_annee.csv` ;
par forêt (sans localisation) : `par_foret.csv`.

## Les hêtraies en alerte en 2020 : où aller voir

Par grande région écologique seulement (21 forêts de hêtre, pixels supposés sains, année 2020) :

| Région | Forêts | En alerte à −2 | En alerte à −1,05 | Forêts à moitié ou plus en alerte à −1,05 |
|---|---|---|---|---|
| **Massif central** | 3 | **36 %** | **85 %** | 3 |
| **Pyrénées** | 5 | 6 % | 36 % | 1 |
| Vosges | 1 | 2 % | 41 % | 0 |
| Jura | 1 | 2 % | 31 % | 0 |
| Centre Nord | 2 | 2 % | 18 % | 0 |
| Grand Est | 9 | 2 % | 12 % | 0 |

Une visite vaudrait d'abord dans les hêtraies du **Massif central**, puis des **Pyrénées** : y
chercher des houppiers clairs, des branches mortes, des arbres morts depuis 2020. Ces pixels ont
gardé un NBR stable en 2021 et 2022 : on s'attend plutôt à un coup de sécheresse passager qu'à une
mortalité. Seul le terrain peut le dire. Peu de forêts par région : ce n'est pas une statistique
régionale.

## Sapin-épicéa : les malades de DISFOR

188 placettes notées « scolytes » (DISFOR, CC BY 4.0), en 114 groupes, **surtout hors de France**
(près de neuf sur dix des 249 placettes au label 231 sont sur les tuiles 33UVS et 32UNC). Règle complète de
l'application, intervalles à 95 % par tirage des groupes :

| | à −2 | à −1,7 |
|---|---|---|
| En alerte l'année notée | 55, soit 29 % [22 ; 36] | 64, soit 34 % [27 ; 41] |
| — début noté de janvier à août | 52 sur 141 | 60 sur 141 |
| — début noté de septembre à décembre | 3 sur 47 | 4 sur 47 |
| En alerte l'année d'avant | 1 (0,5 %) | 2 (1,1 %) |

27 placettes sans groupe connu sont tirées comme un seul groupe.

Un dépérissement noté en fin d'été ou en automne n'a presque pas le temps de se voir la même
année : **ce taux mesure aussi la date de notation**, pas seulement ce que voit l'ICD. La règle des
10 points (ne rien proposer si la détection baisse) n'est pas en jeu : −1,7 détecterait un peu
plus. Le refus vient du contrôle (7,4 %). L'essence des placettes n'est pas donnée ; leur normale
est la leur seule, sans le repli sur les voisins.

## Comment c'est fait

- **Images :** Sentinel-2 L2A (Planetary Computer), 2017 à 2026, avril à octobre. 36 842 scènes
  lues, 44 illisibles. Composites, anomalies, poids, mois et règle des deux mois : fonctions du
  paquet.
- **Forêts :** fenêtres de 1 km tirées au hasard en métropole (graine 377), peuplements purs de
  la BD Forêt V2 (au moins 5 ha à plus de 20 m du bord), 500 pixels au plus par essence. Réglage
  et contrôle dans des blocs de 100 km différents.
- **Sain (supposé) :** NBR d'été stable les deux années suivantes, sans regarder l'ICD. Années
  jugées : 2018 à 2024 ; seuil réglé sur 2021, 2023 et 2024.
- **Intervalles :** 1 000 tirages des forêts avec remise. Protocole écrit avant calcul
  (`PROTOCOLE.md`).

## Limites

- « Sain » n'est pas vu sur le terrain. Aucune couche de coupes ou de feux (ni SUFOSAT ni
  FORMSpoT) : seul le tri sur le NBR les écarte.
- Le NBR partage deux bandes (B8A, B12) avec le CRSWIR de l'ICD. En écartant les anomalies qui
  durent, le tri peut sous-estimer les parts en alerte, surtout pour le sapin-épicéa et le Douglas.
- Une coupe ou un feu postérieurs à N+2 ne sont pas vus par le tri : ces pixels restent dans les
  sains et entrent dans la normale des années jugées, ce qui peut la déplacer.
- Le repli sur la normale des voisins est toujours actif dans l'étude, alors qu'il est éteint par
  défaut dans l'application (`repli_voisins = FALSE`).
- Trois années seulement pour régler le seuil, dont 2023 très différente des autres chez le chêne.
- Sapin et épicéa ne sont pas séparés par la BD Forêt V2.
- Aucun malade connu pour le chêne, le hêtre et le Douglas : on ne sait pas ce qu'un nouveau
  seuil gagne ou perd en détection.
