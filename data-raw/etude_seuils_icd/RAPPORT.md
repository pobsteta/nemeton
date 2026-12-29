# Faut-il un seuil d'alerte ICD par essence ?

## Résumé

L'ICD met aujourd'hui un pixel en alerte sous **−2** deux mois de suite, pour toutes les essences.
On a cherché le seuil qui mettrait en alerte à tort **5 % des pixels supposés sains par an**
(1 hectare sain sur 20), hors années sèches. **Rien n'est changé dans le paquet.**

| Essence | Alertes à tort à −2 (contrôle) | La règle du protocole dit | Seuil (intervalle à 95 %) | Au nouveau seuil, au contrôle |
|---|---|---|---|---|
| Chêne | 8,1 % [3,3 ; 13,9] | proposer **−2,45** | [−3,30 ; −1,15] | 5,1 % [1,6 ; 9,3] |
| Hêtre | 1,8 % [0,2 ; 3,5] | proposer **−1,05** | [−1,40 ; −0,80] | 5,6 % [2,6 ; 8,8] |
| Sapin-épicéa | 5,1 % [3,2 ; 7,5] | **garder −2** | (réglage : −1,70 [−2,20 ; −1,20]) | 7,4 % : hors 3-7 % |
| Douglas | 5,8 % [2,9 ; 9,8] | **garder −2** | (réglage : −2,20 [−2,50 ; −1,85]) | sans objet : −2 est déjà dans 3-7 % |

Chaque essence repose sur 11 forêts de réglage et 11 de contrôle (au moins 10 exigées). Les
quatre ont donc assez de forêts au sens du protocole, mais **les intervalles restent larges** :
les forêts se ressemblent peu (à −2, certaines n'ont aucune alerte, d'autres 13 à 33 % ; 8 % au
plus pour le hêtre).

**Ce que l'étude permet de dire, essence par essence :**

- **Hêtre** : le résultat le plus net. À −2, le hêtre sain n'est presque jamais en alerte (il
  n'est suivi que deux mois, qui doivent être bas tous les deux). Mais passer à −1,05 rend
  l'alerte bien plus facile : **trois à cinq fois plus d'alertes hors années sèches, et 13 %
  des pixels sains en alerte les années sèches** (contre 4 % à −2).
- **Chêne** : la règle passe, **de justesse**. L'intervalle du seuil contient −2 et celui de la
  part à −2 contient 5 % : on ne distingue pas vraiment −2,45 de −2. D'une année à l'autre, la
  part à −2 va de 0,4 % à 12 %.
- **Sapin-épicéa** et **Douglas** : on garde −2.

**Avis :** ne rien changer pour le chêne sans plus de forêts. Pour le hêtre, ne passer à −1,05
que si l'on accepte plus d'alertes en année sèche, et après avoir vérifié sur des hêtres malades
(cette étude n'en a aucun). C'est à Pascal de trancher.

Si un seuil changeait, « surveillance » et « alerte forte » suivraient dans la même proportion :
chêne −1,84 et −3,68 ; hêtre −0,79 et −1,58.

**Ce que cela ne prouve pas :** que l'ICD voit mieux la maladie. Un seuil plus sévère (chêne)
manque plus de malades ; un seuil moins sévère (hêtre) alerte plus souvent.

## Détail par essence (pixels-années sains, hors années sèches)

| | Chêne | Hêtre | Sapin-épicéa | Douglas |
|---|---|---|---|---|
| Forêts réglage / contrôle | 11 / 11 | 11 / 11 | 11 / 11 | 11 / 11 |
| Pixels suivis (20 m) | 8 209 | 8 503 | 9 556 | 6 284 |
| Part des pixels-années jugés sains | 95 % | 99 % | 88 % | 91 % |
| Pixels-années réglage / contrôle | 10 527 / 13 013 | 11 560 / 13 867 | 11 860 / 13 454 | 9 466 / 7 831 |
| Part à −2, réglage | 7,0 % | 1,0 % | 3,5 % | 6,4 % |
| Part à −2, contrôle | 8,1 % | 1,8 % | 5,1 % | 5,8 % |
| Seuil réglé | −2,45 | −1,05 | −1,70 | −2,20 |
| Part au seuil réglé, réglage / contrôle | 4,9 / 5,1 % | 5,1 / 5,6 % | 4,9 / 7,4 % | 5,0 / 4,6 % |
| Années sèches à −2 | 2,2 % | 4,2 % | 7,6 % | 5,6 % |
| Années sèches au seuil réglé | 1,4 % | 13,2 % | 11,0 % | 4,3 % |

Les années sèches (2018, 2019, 2020, 2022) ne font pas toujours plus d'alertes : la normale de
chaque pixel est la médiane des autres années, sèches comprises. Par année : `par_annee.csv` ;
par forêt (sans localisation) : `par_foret.csv`.

## Sapin-épicéa : les malades de DISFOR

188 placettes notées « scolytes » (DISFOR, CC BY 4.0), règle complète de l'application :

| | à −2 | à −1,7 |
|---|---|---|
| En alerte l'année notée | 55 (29 %) | 64 (34 %) |
| En alerte l'année d'avant | 1 (0,5 %) | 2 (1,1 %) |

La règle des 10 points (ne rien proposer si la détection baisse) n'est pas en jeu : −1,7 en
détecterait un peu plus. Le refus vient du contrôle (7,4 %). L'essence des placettes n'est pas
donnée ; leur normale est la leur seule, sans le repli sur les voisins.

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
- Trois années seulement pour régler le seuil, dont 2023 très différente des autres chez le chêne.
- Sapin et épicéa ne sont pas séparés par la BD Forêt V2.
- Aucun malade connu pour le chêne, le hêtre et le Douglas : on ne sait pas ce qu'un nouveau
  seuil gagne ou perd en détection.
