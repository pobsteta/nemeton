# Protocole : quelle source Sentinel-2 pour l'ICD ? (mission 379)

Écrit avant tout calcul. Brief de la mission 379 ; accès : `ACCES.md`. Calculs : `calculs.R`.

## Sources
- A : Sen2Cor image par image (celle d'aujourd'hui). B : THEIA 2A (MAJA). C (3A) : écartée, voir
  `ACCES.md` ; si elle redevient lisible, ajout daté, avec « deux mois de suite » puis des mois sans
  recouvrement.
- Une seule source par série, jamais de mélange.

## Pixels et mois
- Forêts, moitiés « réglage » et « contrôle », pixels sains, années 2018-2024 et graine : ceux de la
  377 (`../etude_seuils_icd/PROTOCOLE.md`). Le tri des pixels sains reste celui de A.
- Seuls les pixels-mois lisibles dans toutes les sources comptent ; la part de mois perdus par chaque
  source est donnée à part. Composites, normale et ICD : fonctions du paquet, `R/` inchangé.

## Mesures
- Seuil propre à chaque source, réglé sur les forêts de réglage : 5 % de pixels-années sains en alerte
  (pas de 0,05). Jamais le seuil −2 commun.
- Sur les forêts de contrôle : part en alerte (tenue du seuil), chutes d'un seul mois, part de malades
  détectés, mois de la première alerte, temps de lecture et volume.
- Intervalle à 95 % : 1000 tirages avec remise des forêts, gain calculé apparié (mêmes forêts).

## Malades
- DISFOR n'a aucun malade dans l'emprise de THEIA 2A. La détection n'est jugée que s'il existe en
  France des morts groupés, datés et relus à l'œil (deadtrees.earth) : au moins 100 pixels sur au
  moins 10 sites. Sinon elle est dite « non jugée ».

## Règle de décision
On propose de changer de source si, sur les forêts de contrôle :
- la nouvelle détecte plus de malades que Sen2Cor à 5 % de fausses alertes, et l'intervalle à 95 % du
  gain exclut zéro ;
- ou elle en détecte autant (pas plus de 5 points de moins, intervalle compris) avec au moins un tiers
  de chutes d'un seul mois en moins ;
- et, dans les deux cas, sa première alerte n'arrive pas plus d'un mois après.

Sinon, l'ICD reste sur Sen2Cor. Les deux branches demandent des malades : détection non jugée = pas
de changement. Pascal tranche.

## Ajout daté 2026-12-29 (reprise 1, avant tout calcul) : étude réduite

Question : au seuil −2 commun, un projet lu avec THEIA 2A alerte-t-il à tort plus, moins ou autant
qu'avec Sen2Cor ? La détection des malades et les synthèses 3A sortent de l'étude ; la « Règle de
décision » ci-dessus, qui demande des malades, ne s'applique plus.

- **Mesure principale** : part de pixels-années sains en alerte à −2, années 2018-2024, par essence et
  ensemble (somme des pixels-années), A et B ; écart B − A apparié par forêt ; intervalle à 95 % par
  1000 tirages de forêts avec remise (graine 379). Toutes les forêts retenues comptent : rien n'est
  réglé à −2.
- **Lecture** : A comme à la 377 (Planetary Computer, une scène par date). B comme un projet
  `source_s2 = "theia"` : `ingest_s2_raw_bands_to_cache()` (catalogue MAJA, masque CLM tenant lieu de
  SCL), toutes les scènes gardées, nuages ≤ 70 %. Seule la géométrie de zone est donnée sans base.
- **Appariement** : mêmes pixels sains ; un pixel-mois d'ICD absent d'une source est retiré des deux.
- **Ce qui sera dit** (écart B − A, par essence et ensemble) :
  - « plus » : intervalle entièrement au-dessus de 0 et écart d'au moins 2 points ;
  - « moins » : intervalle entièrement au-dessous de 0 et écart d'au moins 2 points ;
  - « autant » : sinon, si l'intervalle tient dans [−2, +2] points ;
  - « on ne peut pas dire » : dans les autres cas.
- **Secondaires** : seuil propre à chaque source pour 5 % (réglé sur « réglage », années 2021, 2023,
  2024, tenue dite sur « contrôle ») ; chutes d'un seul mois à −2 ; mois perdus ; années sèches (2018,
  2019, 2020, 2022) à part.
- **Biais du tri** : mêmes mesures en triant les pixels sains avec le NBR de B (même règle), sur toutes
  les forêts lues.
- **Échantillon** : les 84 forêts de la 377 si le temps mesuré sur un carré le permet ; sinon, dans
  chaque essence et chaque moitié, les premières dans l'ordre du tirage de la 377, taille fixée après
  le carré (temps et volume seuls, aucune part d'alerte regardée).

### Taille fixée (2026-12-29, après un carré, temps et volume seuls)
2017, forêt 1 : A 130 s, B 292 s, soit environ 70 min par forêt ; les 84 forêts demanderaient une
quinzaine d'heures à 6 lectures de front. On garde **les 5 premières forêts de chaque essence et de
chaque moitié** (37 forêts). Les chutes d'un seul mois se comptent sur l'ICD d'avril à octobre (les
mois de l'alerte sont trop courts pour le hêtre).
