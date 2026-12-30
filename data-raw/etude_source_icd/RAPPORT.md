# Theia contre Sen2Cor : qui alerte le plus à tort ? (mission 379, 2026-12-30)

## La réponse

Sur les 37 forêts saines lues, au seuil −2 et **sur les mois lus par les deux sources**, un projet lu avec Theia alerte à tort **autant** qu'avec Sen2Cor : environ 5 pixels sains sur 100 par an dans les deux cas.
Essence par essence, ce n'est établi que pour le **sapin-épicéa (autant)**.
Pour le **chêne, le hêtre et le Douglas, on ne peut pas dire**.

Deux réserves, ajoutées à la relecture (calculs **faits après avoir vu les résultats** ; les mots du protocole ne changent pas) :

- Le « autant » du sapin-épicéa **ne résiste pas** si chaque source garde tous ses mois : écart −1,21 point, intervalle −2,90 à +0,55, « on ne peut pas dire ». L'ensemble reste « autant ».
- **Autant d'alertes, pas les mêmes** : 2 738 pixels-années sont en alerte avec les deux sources, sur 4 838 pour Sen2Cor et 5 007 pour Theia. Un taux égal ne prouve pas que les cartes se valent.

Les mots sont ceux fixés avant le calcul (`PROTOCOLE.md`) : « plus » ou « moins » demandent un intervalle entièrement d'un côté de zéro **et** un écart d'au moins 2 points ; sinon « autant » demande un intervalle tenant entre −2 et +2 points ; sinon « on ne peut pas dire ».

## Mesure principale : part de pixels-années sains en alerte au seuil −2, 2018-2024

Pixels sains triés avec les images Sen2Cor. Écart = Theia − Sen2Cor, apparié par forêt.

| Essence | Sen2Cor | Theia | Écart (points) | Intervalle à 95 % | Mot | Forêts | Pixels-années |
|---|---|---|---|---|---|---|---|
| Chêne | 4,7 % | 4,9 % | +0,2 | −1,74 à +2,18 | on ne peut pas dire | 10 | 23 224 |
| Hêtre | 3,9 % | 4,4 % | +0,5 | −0,92 à +2,08 | on ne peut pas dire | 10 | 29 250 |
| Sapin-épicéa | 6,4 % | 5,9 % | −0,5 | −1,41 à +0,57 | autant | 11 | 25 156 |
| Douglas | 5,4 % | 5,9 % | +0,5 | −1,59 à +2,48 | on ne peut pas dire | 10 | 18 371 |
| **Ensemble** | 5,0 % | 5,2 % | +0,2 | −0,70 à +1,04 | autant | 37 | 96 001 |

Une forêt qui porte plusieurs essences compte dans chacune.

### Et si le tri des pixels sains est fait avec Theia ?

| Essence | Sen2Cor | Theia | Écart (points) | Intervalle à 95 % | Mot | Forêts | Pixels-années |
|---|---|---|---|---|---|---|---|
| Chêne | 4,7 % | 4,9 % | +0,3 | −1,72 à +2,21 | on ne peut pas dire | 10 | 23 367 |
| Hêtre | 3,9 % | 4,4 % | +0,5 | −0,92 à +2,09 | on ne peut pas dire | 10 | 29 219 |
| Sapin-épicéa | 6,4 % | 5,7 % | −0,7 | −1,65 à +0,41 | autant | 11 | 27 111 |
| Douglas | 5,4 % | 5,9 % | +0,5 | −1,59 à +2,53 | on ne peut pas dire | 10 | 18 491 |
| **Ensemble** | 5,1 % | 5,2 % | +0,1 | −0,77 à +0,97 | autant | 37 | 98 188 |

Les mots ne changent pas. Le tri n'explique donc pas le résultat.

## Années sèches et autres années, à part

Années sèches (2018, 2019, 2020, 2022), tri Sen2Cor :

| Essence | Sen2Cor | Theia | Écart (points) | Intervalle à 95 % | Mot | Forêts | Pixels-années |
|---|---|---|---|---|---|---|---|
| Chêne | 1,3 % | 1,9 % | +0,7 | −0,13 à +2,14 | on ne peut pas dire | 10 | 13 104 |
| Hêtre | 6,4 % | 7,1 % | +0,7 | −1,78 à +3,48 | on ne peut pas dire | 10 | 16 678 |
| Sapin-épicéa | 7,8 % | 6,5 % | −1,3 | −2,29 à −0,12 | on ne peut pas dire | 11 | 14 300 |
| Douglas | 6,0 % | 6,5 % | +0,5 | −2,92 à +4,47 | on ne peut pas dire | 10 | 10 395 |
| **Ensemble** | 5,5 % | 5,6 % | +0,1 | −1,05 à +1,36 | autant | 37 | 54 477 |

Années sèches, tri Theia :

| Essence | Sen2Cor | Theia | Écart (points) | Intervalle à 95 % | Mot | Forêts | Pixels-années |
|---|---|---|---|---|---|---|---|
| Chêne | 1,2 % | 1,9 % | +0,7 | −0,12 à +2,16 | on ne peut pas dire | 10 | 13 173 |
| Hêtre | 6,4 % | 7,1 % | +0,7 | −1,78 à +3,51 | on ne peut pas dire | 10 | 16 648 |
| Sapin-épicéa | 8,0 % | 6,2 % | −1,8 | −2,87 à −0,43 | on ne peut pas dire | 11 | 15 388 |
| Douglas | 6,0 % | 6,5 % | +0,6 | −2,89 à +4,58 | on ne peut pas dire | 10 | 10 436 |
| **Ensemble** | 5,5 % | 5,5 % | −0,0 | −1,27 à +1,30 | autant | 37 | 55 645 |

Autres années (2021, 2023, 2024), tri Sen2Cor :

| Essence | Sen2Cor | Theia | Écart (points) | Intervalle à 95 % | Mot | Forêts | Pixels-années |
|---|---|---|---|---|---|---|---|
| Chêne | 9,2 % | 8,8 % | −0,4 | −4,46 à +3,53 | on ne peut pas dire | 10 | 10 120 |
| Hêtre | 0,6 % | 0,8 % | +0,2 | +0,05 à +0,41 | autant | 10 | 12 572 |
| Sapin-épicéa | 4,6 % | 5,3 % | +0,7 | −0,68 à +2,26 | on ne peut pas dire | 11 | 10 856 |
| Douglas | 4,6 % | 5,0 % | +0,4 | −3,16 à +4,02 | on ne peut pas dire | 10 | 7 976 |
| **Ensemble** | 4,5 % | 4,7 % | +0,3 | −1,06 à +1,45 | autant | 37 | 41 524 |

Autres années, tri Theia :

| Essence | Sen2Cor | Theia | Écart (points) | Intervalle à 95 % | Mot | Forêts | Pixels-années |
|---|---|---|---|---|---|---|---|
| Chêne | 9,1 % | 8,8 % | −0,3 | −4,41 à +3,55 | on ne peut pas dire | 10 | 10 194 |
| Hêtre | 0,6 % | 0,8 % | +0,2 | +0,05 à +0,41 | autant | 10 | 12 571 |
| Sapin-épicéa | 4,4 % | 5,1 % | +0,7 | −0,57 à +2,25 | on ne peut pas dire | 11 | 11 723 |
| Douglas | 4,6 % | 5,1 % | +0,5 | −3,15 à +4,04 | on ne peut pas dire | 10 | 8 055 |
| **Ensemble** | 4,4 % | 4,7 % | +0,3 | −0,99 à +1,46 | autant | 37 | 42 543 |

## Compléments faits après avoir vu les résultats

Demandés à la relecture. Tri Sen2Cor, 2018-2024, seuil −2. Ils ne changent pas les mots du tableau principal.

### Sans retirer les mois lus par une seule source

Le tableau principal ne garde que les mois d'ICD lus par les deux sources. Ici chaque source garde les siens.

| Essence | Sen2Cor | Theia | Écart (points) | Intervalle à 95 % | Mot | Forêts | Pixels-années |
|---|---|---|---|---|---|---|---|
| **Ensemble** | 5,4 % | 5,3 % | −0,12 | −1,16 à +0,87 | autant | 37 | 96 041 |
| Chêne | 4,7 % | 4,9 % | +0,22 | −1,75 à +2,16 | on ne peut pas dire | 10 | 23 224 |
| Hêtre | 3,9 % | 4,4 % | +0,49 | −0,93 à +2,07 | on ne peut pas dire | 10 | 29 250 |
| Sapin-épicéa | 7,3 % | 6,1 % | −1,21 | −2,90 à +0,55 | on ne peut pas dire | 11 | 25 196 |
| Douglas | 5,9 % | 5,9 % | −0,02 | −2,76 à +2,21 | on ne peut pas dire | 10 | 18 371 |

### Autant d'alertes, pas les mêmes

Sur les mois communs.

| Essence | Alertes Sen2Cor | Alertes Theia | Communes | Part des alertes Sen2Cor vues par Theia |
|---|---|---|---|---|
| **Ensemble** | 4 838 | 5 007 | 2 738 | 56,6 % |
| Chêne | 1 093 | 1 146 | 560 | 51,2 % |
| Hêtre | 1 143 | 1 287 | 813 | 71,1 % |
| Sapin-épicéa | 1 612 | 1 496 | 901 | 55,9 % |
| Douglas | 990 | 1 078 | 464 | 46,9 % |

Forêt par forêt, l'écart Theia − Sen2Cor va de −5,7 à +6,8 points ; il atteint au moins 2 points dans 19 forêts sur 37 (10 où Theia alerte plus, 9 où c'est Sen2Cor). La moyenne proche de zéro vient en partie d'écarts qui se compensent.

### Sans la forêt 17

Voir « Ce que l'étude ne dit pas » pour la raison. Avec le retrait des mois non communs :

| Essence | Sen2Cor | Theia | Écart (points) | Intervalle à 95 % | Mot | Forêts | Pixels-années |
|---|---|---|---|---|---|---|---|
| **Ensemble** | 5,1 % | 5,3 % | +0,19 | −0,69 à +1,03 | autant | 36 | 94 354 |
| Chêne | 4,7 % | 4,9 % | +0,23 | −1,74 à +2,18 | on ne peut pas dire | 10 | 23 224 |
| Hêtre | 3,9 % | 4,4 % | +0,49 | −0,92 à +2,08 | on ne peut pas dire | 10 | 29 250 |
| Sapin-épicéa | 6,6 % | 6,2 % | −0,43 | −1,53 à +0,73 | autant | 10 | 23 509 |
| Douglas | 5,4 % | 5,9 % | +0,48 | −1,59 à +2,48 | on ne peut pas dire | 10 | 18 371 |

Sans ce retrait :

| Essence | Sen2Cor | Theia | Écart (points) | Intervalle à 95 % | Mot | Forêts | Pixels-années |
|---|---|---|---|---|---|---|---|
| **Ensemble** | 5,4 % | 5,3 % | −0,16 | −1,20 à +0,79 | autant | 36 | 94 354 |
| Chêne | 4,7 % | 4,9 % | +0,22 | −1,75 à +2,16 | on ne peut pas dire | 10 | 23 224 |
| Hêtre | 3,9 % | 4,4 % | +0,49 | −0,93 à +2,07 | on ne peut pas dire | 10 | 29 250 |
| Sapin-épicéa | 7,7 % | 6,2 % | −1,44 | −3,29 à +0,45 | on ne peut pas dire | 10 | 23 509 |
| Douglas | 5,9 % | 5,9 % | −0,02 | −2,76 à +2,21 | on ne peut pas dire | 10 | 18 371 |

L'ensemble reste « autant » dans les deux cas. Le sapin-épicéa reste « autant » avec le retrait et « on ne peut pas dire » sans : la forêt 17 n'est pas la cause de cette fragilité.

## À regarder de près

**Sapin-épicéa en années sèches.** L'intervalle ne contient pas zéro (Theia alerte un peu moins), et pourtant le mot est « on ne peut pas dire ». La règle le veut : l'écart (1,3 point avec le tri Sen2Cor, 1,8 avec le tri Theia) reste sous les 2 points exigés pour « moins », et l'intervalle descend au-delà de −2 points, ce qui interdit « autant ». C'est un indice, à confirmer : l'écart peut être négligeable ou dépasser 2 points.

**Le seuil propre ne tient pas d'une moitié à l'autre.** Réglé pour 5 % sur les forêts de réglage, il donne sur les forêts de contrôle de 2,1 % à 14,7 % (tableau ci-dessous ; 13,0 % et 14,7 % en sapin-épicéa). Ces seuils ne sont donc pas à reprendre, et ils ne départagent pas les deux sources.

**Dix forêts par essence, c'est peu** (onze en sapin-épicéa), cinq par moitié. C'est la raison probable des « on ne peut pas dire » : les intervalles débordent la marge de 2 points.

**Les années sèches ne sont pas celles qui alertent le plus partout** : en chêne, la part en alerte est bien plus haute les autres années. C'est vrai des deux sources ; l'étude ne l'explique pas.

## Mesures secondaires

| Essence | Source | Seuil pour 5 % (réglage) | Part au contrôle à ce seuil | Chutes d'un seul mois (pour 100 pixels-années) | Pixels-mois perdus |
|---|---|---|---|---|---|
| Chêne | Sen2Cor | −2,30 | 7,5 % | 34,9 | 3,3 % |
| Chêne | Theia | −2,15 | 9,9 % | 18,5 | 9,0 % |
| Hêtre | Sen2Cor | −0,90 | 6,2 % | 23,4 | 2,7 % |
| Hêtre | Theia | −1,20 | 2,1 % | 17,2 | 6,0 % |
| Sapin-épicéa | Sen2Cor | −1,35 | 13,0 % | 24,1 | 4,3 % |
| Sapin-épicéa | Theia | −1,35 | 14,7 % | 16,3 | 7,5 % |
| Douglas | Sen2Cor | −1,90 | 5,8 % | 26,6 | 2,6 % |
| Douglas | Theia | −1,65 | 12,6 % | 16,7 | 6,4 % |

- Seuil réglé et vérifié sur 2021, 2023 et 2024, tri Sen2Cor.
- **Chutes d'un seul mois** (ICD d'avril à octobre, seuil −2, 2018-2024, tri Sen2Cor). Le tableau laisse à chaque source ses mois, or une chute n'est comptée que si les deux mois voisins sont lus. Sur les **mois communs** (calculé après avoir vu les résultats), pour 100 pixels-années, Sen2Cor contre Theia : chêne 28,8 contre 18,5; hêtre 17,8 contre 17,2; sapin-épicéa 20,5 contre 15,6; douglas 23,0 contre 16,7. Theia en montre toujours moins, mais l'écart se réduit ; en hêtre il est presque nul.
- **Mois perdus** : part des pixels-mois sains sans ICD. Theia en perd davantage.

## Lecture : volume et temps

| Source | Scènes | Temps cumulé des processus | Par scène | Écrit en cache |
|---|---|---|---|---|
| Sen2Cor | 17 161 | 7,0 h | 1,5 s | 4,0 Go |
| Theia | 17 987 | 70,1 h | 14,0 s | 1,9 Go |

- Theia a demandé environ dix fois plus de temps. Les deux lectures ne passent pas par le même chemin : Sen2Cor est découpé côté serveur (script de la 377), Theia est lu scène par scène par la fonction d'ingestion du paquet, comme un projet. Temps mesurés avec 6 lectures de front.
- « Écrit en cache » est la taille des fichiers déposés sur le disque, pas le volume passé sur le réseau.
- Scènes illisibles : aucune comptée côté Sen2Cor. Côté Theia, **elles ne sont pas comptées** : l'ingestion les saute sans les compter ici, et une partie des mois perdus de Theia peut venir de lectures ratées.
- Les forêts 22 et 65 ont dépassé la limite de 4 h ; elles ont été reprises seules, sans changer le code.

## Ce que l'étude ne dit pas

- **Sen2Cor n'a pas été lu tout à fait comme dans l'application.** L'étude garde une seule image par date, celle de la tuile la plus fréquente (`etude.R`, lignes 80 à 82, comme à la 377) ; l'application garde toutes les tuiles. Theia, lui, a toutes les siennes. L'effet se voit sur la forêt 17 (sapin-épicéa) : 28 % de ses pixels-mois manquent avec Sen2Cor contre 7 % avec Theia, surtout en 2020, 2022, 2023 et 2026. Le résultat sans elle est donné plus haut. L'effet sur les autres forêts n'a pas été mesuré.
- **Rien sur la détection des malades** : DISFOR n'en a aucun en France. Alerter autant à tort ne veut pas dire repérer aussi bien.
- Rien hors des forêts lues (France, 37 fenêtres de 1 km, quatre essences) ni hors des années 2018-2024.
- Les pixels « sains » le sont **d'après les images**, pas d'après le terrain.
- Rien sur les synthèses THEIA 3A (`ACCES.md`), ni sur FAST, FORDEAD ou RECONFORT.
- Rien sur un projet en particulier, Couchey et Marsannay compris : ce sont des moyennes sur d'autres forêts.

## Ce qu'on en fait

**Décision de Pascal (2026-12-30) : l'ICD garde Sen2Cor, son réglage par défaut, pour la rapidité de lecture.** Rien ne change dans `R/`, et le seuil −2 pour toutes les essences reste.

Pour un projet lu quand même avec Theia : sur l'ensemble, rien n'indique qu'il alerte plus à tort, mais ce ne sont pas les mêmes pixels ; par essence, ne pas présenter l'égalité comme établie. Si la réponse par essence compte un jour, lire les 47 autres forêts de la 377 (environ une journée de calcul), en notant au protocole que l'ajout est décidé après avoir vu ces résultats.

## Refaire

Voir `LISEZMOI.md`. Chiffres : `resultats.csv`, `secondaires.csv`, `lecture.csv`, et pour les compléments `complements.csv`, `communes.csv`, `chutes_communes.csv` (ni position ni nom de forêt).
