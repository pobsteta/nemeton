# ADR 0004 — RECONFORT classé par un moteur natif (R + Rust), IOTA² et conda retirés à terme

> **Proposition** rédigée dans `nemeton` (spec 074), à reporter dans
> `nemetonplateforme/docs/adr/0004-reconfort-moteur-natif.md` par une session de ce dépôt :
> une session `nemeton` n'écrit pas dans un dépôt frère (règle 11 de `nemeton/CLAUDE.md`).

- **Date :** 2026-11-29
- **Statut :** proposée (Pascal tranche)
- **Proposée par :** Claude (session `nemeton`)
- **Tranchée par :** Pascal

## La décision en une phrase

La voie THEIA de RECONFORT gagne un moteur natif dans nemeton (gap-filling à la règle OTB,
prédiction du modèle v3 en Rust avec repli R pur), qui remplace IOTA² et l'environnement conda
**seulement** quand il reproduit une sortie IOTA² de référence au seuil fixé par Pascal.

## Contexte

- La voie validée (spec 021) classe par IOTA² dans un environnement conda (IOTA², OTB 10,
  Shark, dask). C'est la cause des pannes du suivi feuillus : `Too many open files` et OOM du
  cgroup sur un seul run du 2026-11-29 (zone 76, 269 dates), réparations d'environnement
  (défauts iota2 n° 11 et 12), runs de 20 h perdus.
- Le calcul est simple et presque réécrit : lecteur et prédicteur SharkRF, grille de 67 dates,
  pile de 134 caractéristiques, indices en Rust, sorties au format IOTA² (mission 095, voie
  Sen2Cor indicative).
- L'étude 093 mesure **19,6 %** de pixels de classe différente entre le prototype hors IOTA²
  et IOTA², sur les mêmes réflectances MAJA : l'écart vient de la préparation des séries, pas
  du modèle. Le code d'IOTA² et d'OTB, installé localement, montre trois différences
  probables : bicubique au lieu du plus proche voisin, série interpolée arrondie en `int16`,
  masque `CLM_R1 + SAT_R1 + EDG_R1` (spec 074 § 4).

## Options

| | Option | Pour | Contre |
|---|---|---|---|
| A | garder IOTA² et conda, durcir (plafonds, `prlimit`, verdicts) | rien à valider | les pannes restent liées à une pile qu'on ne maîtrise pas ; le pic mémoire grandit avec les dates |
| B | moteur natif R + Rust, IOTA² gardé jusqu'à l'équivalence mesurée | plus de conda ; mémoire bornée par bloc ; une seule pile à maintenir | 5 à 6 jours ; fidélité à prouver ; une seule référence au départ |
| C | basculer sur la voie Sen2Cor en R | déjà écrite | **24,3 %** de pixels qui changent de classe (étude 093) : non validée |
| D | ré-entraîner un modèle propre (spec 070) | maîtrise complète | aucune vérité terrain DEPERIS disponible |

**Proposée : B.**

## Conséquences

- `run_reconfort_dieback()` gagne `moteur = c("iota2", "natif")` ; `"iota2"` reste le défaut
  jusqu'à l'équivalence.
- Équivalence mesurée sur tous les pixels du masque OSO de la zone 63 (Couchey, 2025), puis de
  la zone 76 : seuils proposés ≥ 99 % de classes identiques, ≤ 5 votes sur 1000 d'écart moyen
  (spec 074 § 6). Contrôle étape par étape (masque, bandes, votes).
- Prédicteur et gap-filling dans le crate `src/rust/` (ADR 0003), avec un repli R aux votes
  identiques et un test qui compare les deux.
- Bascule en trois phases (choix, défaut, retrait). Le retrait d'IOTA², de
  `inst/python/reconfort/` et de conda suit la règle de rupture de la spec 057 § 8.
- Fidélité à IOTA², pas justesse terrain : le statut scientifique du v3 ne change pas.

## Test du successeur

Un successeur sans conda lance le moteur natif sur la zone 63, retrouve le rapport
d'équivalence, et lit ici pourquoi IOTA² a été quitté et à quelle condition.
