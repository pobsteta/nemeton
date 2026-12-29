# Second temps : suivre, reprendre, finir

Le calcul est détaché dans l'unité utilisateur `calcul-389` (`lancer2.sh`). Il attend d'abord le
verrou `~/.cache/nemetonplateforme/calcul.lock`. Durée estimée une fois le verrou pris : **3 à 6 h**
(essai : 70 à 90 s par lieu de 2 points, 189 lieux, deux à la fois). Il lit les scripts de ce
worktree : **ne pas le supprimer avant la fin**.

## Suivre

```sh
systemctl --user status calcul-389
cat ~/.cache/nemetonplateforme/m389/etat.txt      # lieux vus, puis « fini : … »
tail -5 ~/.cache/nemetonplateforme/m389/calcul.log # « ÉCHEC » signale un lieu à refaire
```

## Reprendre (arrêt, redémarrage de la machine)

Depuis la racine du worktree ; les lieux déjà écrits (`m389/lieux/`) sont gardés.

```sh
systemctl --user reset-failed calcul-389 2>/dev/null
systemd-run --user --unit=calcul-389 --working-directory="$PWD" -p CPUQuota=400% sh -c \
  'flock ~/.cache/nemetonplateforme/calcul.lock nice -n 15 sh data-raw/etude_embedding_mensuel/lancer2.sh'
```

## Finir

1. Vérifier « N points lus sur 734 » en tête de `resultats2.md` et les « ÉCHEC » du journal.
2. Vérifier la contre-épreuve (étiquettes mélangées, près de 0,5).
3. Compléter `RAPPORT-2.md` : la réponse d'abord, les tableaux de `resultats2.md`, les limites
   (L2A et non L1C ; dépérissement presque tout en Allemagne ; 2 passages radar par mois ; Presto
   ne reçoit pas, pour le « quand », l'écart à l'année d'avant que les indices reçoivent ; la
   question « quoi » voit des images postérieures à l'événement).
4. Commiter `resultats2.md`, `gains2.csv`, `predictions2.csv`, sortir la PR du brouillon.
