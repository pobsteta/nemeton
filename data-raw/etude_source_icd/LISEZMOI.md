# Theia 2A contre Sen2Cor : lancer, suivre, reprendre

Depuis la racine du dépôt, avec les clés `TLD_*` dans `.Renviron`. `C=~/.cache/nemetonplateforme/m379`.

- **Lancer ou reprendre** : `systemd-run --user --unit=calcul-379 --working-directory="$PWD" sh data-raw/etude_source_icd/lancer.sh`
  (une forêt finie est sautée, une forêt commencée reprend à l'année suivante ; après un arrêt en
  échec, `systemctl --user reset-failed calcul-379` d'abord).
- **Suivre** : `tail $C/etat.txt` (une ligne par forêt, `FIN` au bout) ; détail dans `$C/foret-<n>.log`.
- **Arrêter** : `systemctl --user stop calcul-379`.
- **Résultat** : à la fin, `rapport.R` écrit `resultats.csv`, `secondaires.csv`, `lecture.csv` ici, et les compléments de relecture (`complements.csv`, `communes.csv`, `chutes_communes.csv`).
  Lecture des chiffres : `RAPPORT.md`.
