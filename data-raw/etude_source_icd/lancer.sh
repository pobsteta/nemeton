#!/bin/sh
# Depuis la racine du dépôt :
#   systemd-run --user --unit=calcul-379 --working-directory="$PWD" sh data-raw/etude_source_icd/lancer.sh
# 6 processus (ils attendent surtout le réseau) sur 4 cœurs, sous le verrou commun.
C=$HOME/.cache/nemetonplateforme/m379
mkdir -p $C
export C
flock $HOME/.cache/nemetonplateforme/calcul.lock nice -n 15 taskset -c 0-3 sh -c '
  Rscript -e "f<-readRDS(\"~/.cache/nemetonplateforme/m377/forets.rds\")
    ids<-lapply(1:5,function(k)unlist(lapply(c(\"chene\",\"hetre\",\"sapin_epicea\",\"douglas\"),function(e)
      lapply(c(\"reglage\",\"controle\"),function(m)which(sapply(f,function(x)e%in%x\$essences&&x\$moitie==m))[k]))))
    cat(unique(unlist(ids)),sep=\"\\n\")" > $C/liste.txt
  echo "$(date +%T) $(wc -l < $C/liste.txt) forets" >> $C/etat.txt
  xargs -P 6 -I{} sh -c "OMP_NUM_THREADS=1 timeout 14400 Rscript data-raw/etude_source_icd/etude.R foret {} > \$C/foret-{}.log 2>&1 && echo \$(date +%T) OK {} >> \$C/etat.txt || echo \$(date +%T) ECHEC {} >> \$C/etat.txt" < $C/liste.txt
  Rscript data-raw/etude_source_icd/rapport.R > $C/rapport.log 2>&1 || echo ECHEC rapport >> $C/etat.txt
  echo "$(date +%T) FIN" >> $C/etat.txt
'
