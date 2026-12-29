# Reprendre l'étude (mission 375)

Tout est dans `~/.cache/nemetonplateforme/m375/` (600 Mo au départ, 5 Go au plus).

1. `Rscript data-raw/etude_poids_icd/controle.R` : déjà fait (4 carrés de contrôle tirés).
2. `sh ~/.cache/nemetonplateforme/m375/lancer.sh 8 9 11 10 12 2 3 5 6 7` :
   environ 18 min par carré ; ce qui est fait n'est pas refait. Carrés 1 et 4 finis.
   Ordre : les contrôles (9 à 12) d'abord, ils décident du verdict.
3. `Rscript data-raw/etude_poids_icd/etude.R analyser` : écrit les CSV et le verdict.
4. Rédiger `RAPPORT.md` (deux pages au plus), journal de `PLAN.md`, `.claude/test-command`,
   PR. Le `relecteur` refait le verdict sans le script.

Prérequis : copie de `nemetonsar` dans le cache (faite), `venv/` avec py7zr,
cache FORMS-T (`~/.cache/nemeton/forms_t`), lecture de `alphaearthnemeton`.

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
- IRECI : pas calculé. DISFOR et peupliers : à faire.

## État au 2026-12-29, 1 h 30

- Carrés extraits : 1 (0 pixel), 4 (20 pixels, 12 coupes), 8 (158 pixels, 80 coupes).
  Carré 9 (premier contrôle) en cours.
- L'analyse tourne de bout en bout sur ces carrés (aucun résultat retenu : pas de
  contrôle). L'essai à vide est à surveiller sur l'échantillon complet : il doit
  rendre 0,5 dans son intervalle.
- 1 h 36 : le carré 9 a ses images (45 mois attendus), ses coupes restent à faire. L'échec
  noté au journal vient d'une modification de `etude.R` pendant l'exécution
  (`Rscript` lit le fichier au fil de l'eau) : **ne pas le modifier pendant un calcul**.
  Relancer : `sh ~/.cache/nemetonplateforme/m375/lancer.sh 9 11 10 12 2 3`.
