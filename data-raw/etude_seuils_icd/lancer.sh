#!/bin/sh
# Depuis la racine :
#   setsid nohup sh data-raw/etude_seuils_icd/lancer.sh > ~/.cache/nemetonplateforme/m377/lancer.log 2>&1 &
# 6 processus (ils attendent surtout le réseau) confinés sur 4 cœurs.
# Suivre : tail ~/.cache/nemetonplateforme/m377/etat.txt ; reprendre : relancer la même commande.
C=$HOME/.cache/nemetonplateforme/m377
E=data-raw/etude_seuils_icd/etude.R
export C E
flock $HOME/.cache/nemetonplateforme/calcul.lock nice -n 15 taskset -c 0-3 sh -c '
  Rscript $E forets > $C/forets.log 2>&1 || { echo ECHEC forets >> $C/etat.txt; exit 1; }
  N=$(Rscript -e "cat(length(readRDS(\"$C/forets.rds\")))")
  echo "$(date +%T) $N forets" >> $C/etat.txt
  seq 1 $N | xargs -P 6 -I{} sh -c "OMP_NUM_THREADS=1 timeout 3600 Rscript \$E foret {} > \$C/foret-{}.log 2>&1 && echo \$(date +%T) OK {} >> \$C/etat.txt || echo \$(date +%T) ECHEC {} >> \$C/etat.txt"
  Rscript $E rapport > $C/rapport.log 2>&1 || echo ECHEC rapport >> $C/etat.txt
  echo "$(date +%T) FIN" >> $C/etat.txt
'
