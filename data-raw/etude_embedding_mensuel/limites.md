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
