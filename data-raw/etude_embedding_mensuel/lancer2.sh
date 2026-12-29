#!/bin/sh
# Calcul détaché du second temps : données (reprenable, deux passes) puis chiffres. Voir LISEZMOI-2.md.
set -e
ici=$(cd "$(dirname "$0")" && pwd)
export ETUDE_DOSSIER="$HOME/.cache/nemetonplateforme/m389" OMP_NUM_THREADS=4
export PYTHONPATH="$HOME/.cache/nemetonplateforme/m378/presto:$ici"
py="$HOME/.cache/nemetonplateforme/m378/venv/bin/python"
cd "$ici"
exec >>"$ETUDE_DOSSIER/calcul.log" 2>&1
date
"$py" etude2.py donnees
"$py" etude2.py donnees            # seconde passe : les lieux en échec
"$py" etude2.py rapport
echo "fini : resultats2.md, gains2.csv, predictions2.csv" >"$ETUDE_DOSSIER/etat.txt"
date
