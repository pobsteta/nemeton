# Rejouer l'étude (mission 375)

Le rapport est `RAPPORT.md`. Caches : `~/.cache/nemetonplateforme/m375/`.

1. `etude.R carres`, `controle.R`, puis `etude.R images|coupes|extraire <carré>` (environ
   30 min par carré ; ne pas modifier `etude.R` pendant un calcul).
2. `etude.R analyser` (`analyse.R`) : les CSV et le verdict.
3. `disfor.R <dossier de labels.parquet et samples.parquet>`, avec `pixel_data.parquet`
   dans le cache (`disfor/`).

Prérequis : copie de `nemetonsar` dans le cache, `venv/` avec py7zr, cache FORMS-T
(`~/.cache/nemeton/forms_t`), lecture de `alphaearthnemeton`.

## Choix faits (délégation du 2026-11-18)

- BD Forêt **V3, version de test de l'IGN** pour le contrôle (hors catalogue public).
- « Ceux qui portent le plus d'épicéa » : les 40 premiers (apprentissage), les 20
  premiers de chaque département (contrôle) ; tirage graine 375.
- Une coupe : pixels radar contigus de la même année, au moins 13 pixels de 20 m,
  confirmée en bloc par une chute médiane du NBR d'au moins 0,2. La confirmation
  pixel par pixel trouait les coupes.
- « Plus de 20 m du bord » : centre à plus de 30 m du premier pixel hors coupe ;
  témoins à plus de 60 m (centre à plus de 70 m) de tout pixel radar.
- Hauteur des témoins : FORMS-T de l'année d'avant, écart de 3 m au plus.
- Écart annuel : médiane des écarts mensuels de juin à octobre.
- Au plus 600 pixels coupés par carré.
- IRECI : pas calculé.
- Apprentissage limité aux carrés 1, 4, 8 ; contrôle de secours sur 3, 5, 6 (journal du
  pilotage, 2026-12-29, 2 h 15, avant tout résultat).
- « Déjà abîmé » : NBR de l'été précédent sous la médiane des étés d'avant d'au moins 0,1
  (0,2 en variante). « Série arrêtée 2 mois avant » : douze mois finissant à la date − 2 mois.
- DISFOR : saison de l'année du label 231 (« pendant ») et l'année d'avant ; données
  retirées à partir du label suivant ; tirage par groupe de points (`cluster_id`).
