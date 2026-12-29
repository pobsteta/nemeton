# Étude des seuils ICD par essence : résultat et reproduction

Résultat : `RAPPORT.md`. Depuis la racine du dépôt. `C=~/.cache/nemetonplateforme/m377`.

- **Lancer ou reprendre** : `setsid nohup sh data-raw/etude_seuils_icd/lancer.sh > $C/lancer.log 2>&1 &`
  (une forêt finie est sautée, une forêt commencée reprend à l'année suivante).
- **Suivre** : `tail $C/etat.txt` (une ligne par forêt, `FIN` au bout) ; détail dans `$C/foret-<n>.log`.
- **Arrêter** : `timeout` met chaque forêt dans son propre groupe ; tuer le groupe du lanceur ne
  suffit pas, il faut aussi arrêter par leur numéro les processus `etude.R foret <n>` restants.
- **Résultat** : le lanceur finit par `etude.R rapport`, qui écrit `resultats.csv`, `par_foret.csv`,
  `par_annee.csv` ici et les tableaux dans `$C/rapport.log`.

DISFOR : `Rscript data-raw/etude_seuils_icd/disfor.R <dossier de labels et samples> <pixel_data.parquet>`,
après le rapport ; écrit `disfor.csv`.
