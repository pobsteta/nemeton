# Embedding mensuel de la forêt : essence et hauteur (mission 378)

## La réponse

**Non : Presto, tel quel, ne fait pas mieux qu'AlphaEarth sur des massifs qu'il n'a pas vus.**

- **Essence** : AlphaEarth 0,37, Presto 0,34 (0,36 avec météo), témoin 0,30. L'écart entre
  Presto et AlphaEarth n'est pas distinguable de zéro. Les trois restent faibles : moins d'un
  pixel sur deux bien classé sur des massifs nouveaux.
- **Hauteur** : AlphaEarth se trompe de 4,7 m, Presto de 6,6 m, le témoin de 7,4 m. L'avance
  d'AlphaEarth est nette.
- **Suite proposée**, selon la règle du brief : on s'arrête pour l'essence et la hauteur. Cet
  essai ne dit rien du dépérissement ni des coupes (second temps), où le mois compte et où
  AlphaEarth, annuel, ne peut pas répondre.

Application de la règle :

- **Essence** : **Presto n'est pas retenu**, et le témoin ne dépasse pas non plus AlphaEarth : rien ne justifie d'aller plus loin.
- **Hauteur** : **Presto n'est pas retenu**, et le témoin ne dépasse pas non plus AlphaEarth : rien ne justifie d'aller plus loin.

## Essence — exactitude équilibrée (plus haut = mieux)

2892 pixels d'apprentissage, 2211 de contrôle sur 12 massifs, 9 classes apprises (8 présentes au contrôle).

| Entrée | Score [IC 95 %] | Exactitude brute | Étiquettes mélangées | Peu de mois vides | Beaucoup de mois vides |
|---|---|---|---|---|---|
| AlphaEarth | 0.370 [0.307 ; 0.547] | 0.468 | 0.168 | 0.462 | 0.360 |
| Presto sans météo | 0.338 [0.273 ; 0.546] | 0.483 | 0.100 | 0.432 | 0.303 |
| Presto avec météo | 0.363 [0.287 ; 0.571] | 0.498 | 0.112 | 0.441 | 0.317 |
| Témoin simple | 0.295 [0.248 ; 0.365] | 0.335 | 0.146 | 0.279 | 0.359 |
| Altitude et position seules | 0.163 [0.118 ; 0.305] | 0.241 | 0.149 | 0.219 | 0.161 |

Gain (positif = le premier fait mieux), mêmes tirages de massifs :

| Comparaison | Gain | IC 95 % |
|---|---|---|
| Presto sans météo sur AlphaEarth | -0.032 | [-0.099 ; +0.059] |
| Presto sans météo sur Témoin simple | +0.044 | [-0.032 ; +0.236] |
| Presto sans météo sur Altitude et position seules | +0.176 | [+0.085 ; +0.325] |
| Presto avec météo sur AlphaEarth | -0.007 | [-0.069 ; +0.079] |
| Presto avec météo sur Témoin simple | +0.068 | [-0.020 ; +0.254] |
| Presto avec météo sur Altitude et position seules | +0.200 | [+0.107 ; +0.351] |
| Témoin simple sur AlphaEarth | -0.076 | [-0.236 ; -0.021] |
| Témoin simple sur Altitude et position seules | +0.132 | [-0.010 ; +0.211] |

Rappel par essence au contrôle :

| Essence | Pixels | AlphaEarth | Presto sans météo | Presto avec météo | Témoin simple | Altitude et position seules |
|---|---|---|---|---|---|---|
| Châtaignier | 26 | 0.00 | 0.04 | 0.00 | 0.38 | 0.00 |
| Chênes décidus | 514 | 0.42 | 0.46 | 0.47 | 0.63 | 0.00 |
| Douglas | 128 | 0.10 | 0.22 | 0.30 | 0.32 | 0.00 |
| Hêtre | 361 | 0.71 | 0.73 | 0.72 | 0.34 | 0.82 |
| Pin laricio ou noir | 239 | 0.77 | 0.28 | 0.40 | 0.29 | 0.00 |
| Pin sylvestre | 418 | 0.06 | 0.16 | 0.09 | 0.06 | 0.02 |
| Robinier | 31 | 0.23 | 0.00 | 0.06 | 0.03 | 0.00 |
| Sapin ou épicéa | 494 | 0.67 | 0.81 | 0.85 | 0.30 | 0.46 |

## Hauteur dominante — RMSE en m (plus bas = mieux)

3200 pixels d'apprentissage, 2400 de contrôle sur 12 massifs.

| Entrée | Score [IC 95 %] | R² | Étiquettes mélangées | Peu de mois vides | Beaucoup de mois vides |
|---|---|---|---|---|---|
| AlphaEarth | 4.73 [4.14 ; 5.28] | 0.673 | 8.26 | 4.24 | 5.41 |
| Presto sans météo | 6.56 [5.74 ; 7.31] | 0.370 | 8.28 | 5.81 | 7.60 |
| Presto avec météo | 6.94 [5.96 ; 7.89] | 0.296 | 8.45 | 6.07 | 8.13 |
| Témoin simple | 7.36 [6.32 ; 8.33] | 0.207 | 8.47 | 6.99 | 7.91 |
| Altitude et position seules | 7.84 [6.73 ; 8.86] | 0.101 | 8.29 | 7.48 | 8.37 |

Gain (positif = le premier fait mieux), mêmes tirages de massifs :

| Comparaison | Gain | IC 95 % |
|---|---|---|
| Presto sans météo sur AlphaEarth | -1.837 | [-2.396 ; -1.306] |
| Presto sans météo sur Témoin simple | +0.800 | [-0.075 ; +1.465] |
| Presto sans météo sur Altitude et position seules | +1.278 | [+0.486 ; +2.097] |
| Presto avec météo sur AlphaEarth | -2.214 | [-2.895 ; -1.499] |
| Presto avec météo sur Témoin simple | +0.422 | [-0.465 ; +1.186] |
| Presto avec météo sur Altitude et position seules | +0.901 | [-0.065 ; +1.947] |
| Témoin simple sur AlphaEarth | -2.636 | [-3.549 ; -1.582] |
| Témoin simple sur Altitude et position seules | +0.479 | [-0.357 ; +1.284] |

## Coût mesuré

28 massifs (16 d'apprentissage, 12 de contrôle tirés), 5600 pixels, 2.6 h de lecture des données (médiane 339 s par massif). Part des mois sans image Sentinel-2 claire : 9.9% (de 0.0% à 27.4% selon le massif).

## Limites

- **Presto tel quel** : entraîné sur le monde entier, à partir d'images Google Earth Engine.
  Ici Sentinel-2 et Sentinel-1 viennent du Planetary Computer (le radar y est corrigé du
  relief, « RTC », et non le GRD d'origine) et l'altitude de Copernicus 30 m au lieu de SRTM.
  Un échec condamne ce modèle avec ces entrées, pas l'idée d'un embedding mensuel.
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

## Refaire

Voir `PROTOCOLE.md` et l'en-tête de `etude.py`. `predictions.csv` donne, pixel par pixel,
la vérité et la réponse de chaque entrée : les scores se refont sans les scripts.
