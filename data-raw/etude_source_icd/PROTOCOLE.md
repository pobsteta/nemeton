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
