# Accès aux synthèses 3A (étape 1, constaté le 2026-12-29, sans calcul)

**Réponse : la source C (3A) n'est pas lisible pour les années de l'étude (2018-2024). Elle est écartée
de la comparaison ; elle ne peut donc pas être choisie pour l'alerte.**

| Accès | Constat |
|---|---|
| THEIA 3A par `api.stac.teledetection.fr` | pas de collection 3A (seulement les 2A) |
| THEIA 3A par GEODES (CNES) | **non vérifié** : `geodes-portal.cnes.fr` ne répond pas depuis ce poste (délai dépassé) ; l'ancien portail `theia.cnes.fr/atdistrib` ne rend rien |
| DLR, `S2_L3A_WASP` (CC BY 4.0, Allemagne, 2015-2024) | le catalogue répond (une image par mois, au 15, fenêtre d'environ 45 jours), mais **tous les fichiers essayés rendent 404** (8 scènes, 2018 à 2024) |
| DLR, `S2_L3A_WASP_V2` | lecture par fenêtre possible (réponse 206 ; environ 66 Mo par bande, par tuile de 110 km et par mois) ; aux points essayés, rien avant fin 2024 ; licence affichée « proprietary2 », à vérifier |

Délai de publication : non mesuré (un exemple DLR V1 : synthèse d'août 2022 créée le 2022-09-24).

## Et THEIA 2A (source B) ?

`sentinel2-l2a-theia` est lisible sur ce portail, avec ses masques `CLM`, **en France seulement**
(emprise déclarée jusqu'à 10,35° E ; aucune image aux points allemands essayés, 2018 et 2022).
Les 227 malades allemands de DISFOR sont donc hors de portée de B par cet accès, et DISFOR n'en
compte aucun en France. La fenêtre de lecture et la signature n'ont pas été chronométrées.
