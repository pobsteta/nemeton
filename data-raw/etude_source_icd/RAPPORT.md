# Theia contre Sen2Cor : qui alerte le plus à tort ? (mission 379, 2026-12-30)

## La réponse

Sur les 37 forêts saines lues, au seuil −2, un projet lu avec Theia alerte à tort **autant** qu'avec Sen2Cor : environ 5 pixels sains sur 100 par an dans les deux cas.
Essence par essence, ce n'est établi que pour le **sapin-épicéa (autant)**.
Pour le **chêne, le hêtre et le Douglas, on ne peut pas dire**.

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

## À regarder de près

**Sapin-épicéa en années sèches.** L'intervalle ne contient pas zéro (Theia alerte un peu moins), et pourtant le mot est « on ne peut pas dire ». La règle le veut : l'écart (1,3 point avec le tri Sen2Cor, 1,8 avec le tri Theia) reste sous les 2 points exigés pour « moins », et l'intervalle descend au-delà de −2 points, ce qui interdit « autant ». On voit un sens, pas une taille : l'écart peut être négligeable ou dépasser 2 points.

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
- **Chutes d'un seul mois** (ICD d'avril à octobre, seuil −2, 2018-2024, tri Sen2Cor) : Theia en montre moins pour les quatre essences. Elles ne sont pas appariées, et Theia perd plus de mois : or une chute n'est comptée que si les deux mois voisins sont lus. Une partie de la différence peut venir de là ; l'étude ne la sépare pas.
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

- **Rien sur la détection des malades** : DISFOR n'en a aucun en France. Alerter autant à tort ne veut pas dire repérer aussi bien.
- Rien hors des forêts lues (France, 37 fenêtres de 1 km, quatre essences) ni hors des années 2018-2024.
- Les pixels « sains » le sont **d'après les images**, pas d'après le terrain.
- Rien sur les synthèses THEIA 3A (`ACCES.md`), ni sur FAST, FORDEAD ou RECONFORT.
- Rien sur un projet en particulier, Couchey et Marsannay compris : ce sont des moyennes sur d'autres forêts.

## Ce qu'on en fait (proposition)

1. Ne rien changer dans `R/`. Le seuil −2 pour toutes les essences reste : c'est la décision de Pascal.
2. Pour un projet lu avec Theia, garder ce seuil : sur l'ensemble, rien n'indique qu'il alerte plus à tort. Pour un projet de chêne, de hêtre ou de Douglas, ne pas présenter cela comme établi.
3. Si la réponse par essence compte, lire les 47 autres forêts de la 377 (environ une journée de calcul), en notant au protocole que l'ajout est décidé après avoir vu ces résultats.

## Refaire

Voir `LISEZMOI.md`. Chiffres : `resultats.csv`, `secondaires.csv`, `lecture.csv` (ni position ni nom de forêt).
