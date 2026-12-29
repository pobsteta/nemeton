# Protocole : un seuil d'alerte ICD par essence (mission 377)

Écrit le 2026-12-29, avant tout calcul. Tout changement s'ajoute en bas, daté, avec sa raison.
Rien ne change dans `R/`.

## Forêts
- Essences : chêne, hêtre, sapin-épicéa, Douglas (codes `.ICD_TFV`, BD Forêt V2, peuplements purs).
- Une « forêt » est une fenêtre de 1 km × 1 km. Graine 377. Points tirés au hasard, uniformément,
  sur les sylvoécorégions de métropole, dans l'ordre du tirage.
- Une fenêtre compte pour une essence si elle en porte au moins 125 pixels de 20 m (5 ha) à plus de
  20 m du bord. Une même fenêtre peut servir à plusieurs essences.
- Régions : blocs de 100 km (Lambert 93), partagés au sort (graine 377) en « réglage » et
  « contrôle ». Par essence et par moitié : 11 forêts (au moins 10 exigées après le tri).
- Au plus 500 pixels par forêt et par essence (tirés au sort).

## Pixel « sain » une année N (2018 à 2024)
- Indice de stabilité : NBR = (B8A − B12)/(B8A + B12), médiane par mois puis médiane de juin à
  septembre, notée S(année). Le tri ne lit jamais l'ICD ni une de ses anomalies.
- Sain si S(N−1) ≥ 0,40, S(N+1) ≥ S(N−1) − 0,10 et S(N+2) ≥ S(N−1) − 0,10. Une valeur absente exclut.
  Une coupe rase ou un feu en N, N+1 ou N+2 fait tomber S bien au-delà de 0,10.
- Surfaces brûlées connues : EFFIS (Copernicus) en plus, si le service répond.
- Bandes partagées : B8A et B12 servent aussi au CRSWIR de l'ICD. Le tri regarde N+1 et N+2, pas N,
  mais il écarte les anomalies qui durent : la part en alerte peut en être sous-estimée, d'autant
  plus que le poids du CRSWIR est fort (Douglas 0,25, sapin-épicéa 0,35).

## Mesure
- Composites, normale de chaque pixel (autres années 2017-2026, repli sur les voisins), ICD et
  classe annuelle : les fonctions du paquet (`.icd_composite_mois`, `.icd_z_repli`, `.icd_icd`,
  `.icd_classe_annuelle`), poids `icd_poids_defaut()`, mois `.ICD_MOIS` (deux mois consécutifs).
- Autre seuil s : la série est multipliée par `.ICD_SEUIL_ALERTE / s` avant `.icd_classe_annuelle()`.
- Part en alerte : pixels-années sains en alerte / pixels-années sains évaluables.
- Années sèches (2018, 2019, 2020, 2022) données à part. Le seuil se règle sur 2021, 2023, 2024.

## Seuil et décision
- Seuil proposé : sur les forêts de réglage, la valeur (pas de 0,05) dont la part est la plus proche
  de 5 %. Surveillance = 0,75 × s et alerte forte = 1,5 × s.
- Intervalle à 95 % : 1000 tirages avec remise des forêts (graine 377).
- Proposé seulement si : au moins 10 forêts de réglage et 10 de contrôle ; part au contrôle au
  nouveau seuil entre 3 et 7 % ; part au contrôle à −2 hors de 3-7 %. Sinon on garde −2.
- Sapin-épicéa : part des malades de DISFOR (label 231) encore en alerte au nouveau seuil ; si elle
  baisse de plus de 10 points, rien n'est proposé.

## Ajouts datés

**2026-12-29, après le tirage et avant tout résultat.**
- Tirage : 84 forêts en 1 840 points, les 8 quotas de 11 remplis.
- Temps mesuré sur une forêt : environ 23 min pour un processus (lecture réseau ; processeur
  occupé à 24 %). En 4 processus : environ 8 h, au-delà des 6 h. Plutôt que de réduire les forêts,
  12 processus confinés sur 4 cœurs : environ 3 h estimées. Disque : quelques dizaines de Mo.
- EFFIS n'est finalement pas utilisé : le tri sur le NBR écarte déjà les coupes et les feux de
  N à N+2 ; aucune couche externe de coupes ou de feux n'entre dans l'étude.

**2026-12-29, avant tout résultat.** Lecture des images changée : découpe côté serveur de Planetary
Computer (`/item/crop`, résolution native, plus proche voisin) au lieu de la lecture des COG.
Raison : la lecture directe saturait la liaison (plus de 10 h estimées). Vérifié sur 2 scènes et
10 bandes : écart maximal nul. Les premières années de 12 forêts, lues directement, sont gardées.
6 processus sur 4 cœurs ; environ 3 h estimées, 11 forêts par moitié conservées.

**2026-12-29, à la conclusion.** DISFOR : toutes les placettes au label 231 (188 évaluables),
normale propre seule (points isolés, pas de voisins), année du début du label et année d'avant.

**2026-12-29, après les résultats, sur relecture.**
- Les fenêtres de contrôle 74 et 77 (hêtre) se recouvrent à 92 % : le tirage ne l'interdisait pas.
  La 74 est gardée, la 77 retirée (10 forêts de contrôle). Aucune autre paire ne se recouvre.
  Règle ajoutée au tirage et au rapport : une fenêtre qui en recouvre une déjà retenue est écartée.
  Le tirage en cache n'est pas refait. Les quatre décisions ne changent pas.
- Ajouts au rapport, hors règle de décision : années sèches une à une, sensibilité du seuil du
  chêne, DISFOR par groupes (`cluster_id`) et par mois de notation.
