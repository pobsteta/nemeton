# Les poids de l'ICD peuvent-ils se caler sur les coupes ? Essai sur l'épicéa

## Réponse

**On ne peut pas conclure sur les poids : on garde ceux de la note.** Et rien n'indique,
dans cet essai, qu'un an avant une coupe les images Sentinel-2 distinguent les épicéas
qui seront coupés de leurs voisins restés debout.

- Sur les forêts prévues pour le contrôle (Isère, Haut-Rhin) : **aucune coupe utilisable**.
- Sur un contrôle de secours (3 carrés jamais utilisés pour caler, 12 coupes au lieu des
  30 exigées) : la note classe bien **50 %** des paires coupé/témoin, soit le hasard ; les
  poids calés, 44 %.
- Le calage repose sur **4 coupes** : les poids obtenus (presque tout sur CIre) n'ont
  aucune valeur et ne doivent pas être repris.
- **Essai peupliers** (coupés à maturité) : la méthode y « voit des malades » un an avant
  (paires classées à 100 %). Il n'y a qu'une coupe et 2 pixels, ce qui ne prouve rien,
  mais n'écarte pas non plus qu'elle mesure la récolte.
- L'avantage vu à l'apprentissage (note 77 %) baisse quand on écarte les pixels déjà
  abîmés avant la date radar (65 %, plus que 2 coupes) : une partie mesurait la coupe
  elle-même, pas la maladie.

## Résultats un an avant la coupe

Part des paires bien classées (0,50 = hasard), intervalle à 95 % par tirage des coupes.

| Jeu | Coupes / pixels | Note | Poids égaux | Poids calés |
|---|---|---|---|---|
| Apprentissage (calage) | 4 / 22 | 0,77 [0,61 ; 0,94] | 0,82 [0,70 ; 0,95] | 0,97 (jugé sur ses propres données) |
| — sans les pixels déjà abîmés | 2 / 18 | 0,65 [0,55 ; 0,75] | 0,77 | 0,93 |
| — série arrêtée 2 mois avant | 2 / 18 | 0,70 [0,65 ; 0,75] | 0,77 | 0,80 |
| Contrôle prévu | 0 / 0 | — | — | — |
| Contrôle de secours | 12 / 80 | 0,50 [0,31 ; 0,71] | 0,46 [0,26 ; 0,66] | 0,44 [0,27 ; 0,64] |
| — sans les pixels déjà abîmés | 10 / 75 | 0,46 [0,25 ; 0,67] | 0,43 | 0,39 |
| — série arrêtée 2 mois avant | 10 / 75 | 0,48 [0,24 ; 0,72] | 0,47 | 0,44 |

« Déjà abîmé » : NBR de l'été précédent inférieur d'au moins 0,1 aux étés d'avant (le
radar date parfois en retard) ; avec un seuil de 0,2, mêmes conclusions. « Série arrêtée
2 mois avant » : les douze mois qui finissent deux mois avant la date radar.

Poids (GRVI, CIre, CRSWIR, CRre, NDVI) : note 0,35 / 0,15 / 0,35 / 0 / 0,15 ; calés
0 / 0,96 / 0 / 0 / 0,04. Deux et trois ans avant : `resultats.csv`.

**Une forêt n'est pas l'autre.** Les coupes de secours viennent presque toutes d'un seul
carré (11 coupes, 79 pixels : note 0,52), l'autre n'en ayant qu'une d'un pixel ; à
l'apprentissage, 1 coupe (15 pixels) et 3 coupes (7 pixels) sur deux carrés. L'intervalle
tire des coupes : **il ne couvre pas la variation d'une forêt à l'autre**.

## Contrôles de la méthode

- **Témoins contre témoins** (attendu 0,50) : 0,54 à 0,61 selon le jeu et les poids ;
  tous les intervalles contiennent 0,50 (`essai_a_vide.csv`).
- **Fausses alertes** (part des témoins sous le seuil ; écart médian juin-octobre, et non
  la règle complète de l'ICD à deux mois consécutifs) :

| Seuil | Note : apprentissage / secours | Calés : apprentissage / secours |
|---|---|---|
| −1,5 | 9,2 % / 3,5 % | 7,8 % / 8,1 % |
| −2 | 6,0 % / 1,6 % | 1,6 % / 2,3 % |
| −3 | 1,4 % / 0,2 % | 0,2 % / 0,2 % |

  Aucun seuil nouveau proposé.
- **DISFOR** (scolytes contre forêts intactes, tuiles 33UVS et 32UNC, essence non donnée,
  surtout en Allemagne ; 28 malades en 20 groupes, 18 intacts) : **pendant** le
  dépérissement, note 0,67 [0,48 ; 0,85], calés 0,67 ; **un an avant**, 0,21 pour les deux.
  Sous 0,50, ce n'est pas un signal utile : la « normale » comprend l'année malade, ce qui
  fait paraître meilleures les années d'avant. Le même effet touche sans doute les
  résultats à deux et trois ans ci-dessus.
- **Peupliers** (un carré tiré en Champagne, BD Forêt V2) : 4 coupes confirmées, **1 coupe
  et 2 pixels** utilisables (2022). Un an avant : 1,00 pour les trois jeux de poids ; deux
  ans : 0,12 à 0,38 ; trois ans : 0 à 0,62. Aucune conclusion possible sur une seule coupe.

## Ce qui n'était pas prévu

- **Contrôle de secours** (carrés 3, 5, 6), règle écrite au journal du pilotage le
  2026-12-29 à 2 h 15, avant tout résultat. Il reste dans les sylvoécorégions
  d'apprentissage : il ne remplace pas un contrôle sur des régions à part.
- **Contrôle prévu vide** : 3 coupes confirmées sur les 4 carrés (BD Forêt V3, version de
  test de l'IGN), aucun pixel à plus de 20 m du bord. Une contre-épreuve optique sans
  radar, faite à part sur deux de ces carrés, n'a trouvé aucune coupe d'épicéa d'au moins
  0,5 ha.
- **Apprentissage réduit** à 3 carrés (1, 4, 8) au lieu de 8.

## Pourquoi si peu de coupes

| Jeu | Coupes confirmées | avec pixels d'épicéa intérieurs et témoins | avec une paire complète |
|---|---|---|---|
| Apprentissage | 93 | 28 | 4 |
| Secours | 44 | 17 | 12 |

Les **coupes de 2020 sont toutes perdues** (23 appariées) : avec des images depuis 2017
et les années d'après coupe retirées, on n'a pas les quatre années de référence.

## Limites

- « Malade » est **supposé** : un pixel coupé n'est pas un arbre reconnu malade.
- Une coupe = pixels radar contigus de la même année, au moins 13 pixels de 20 m,
  confirmée en bloc par une chute médiane du NBR d'au moins 0,2 (choisi en cours de route,
  avant tout résultat, comme la règle « centre à plus de 30 m du premier pixel hors coupe »).
- Hauteur des témoins : FORMS-T, 3 m d'écart au plus. IRECI non calculé. Feux non filtrés
  (pas de masque EFFIS).

## Continuer vers le hêtre et le chêne ?

**Non, pas sous cette forme.** L'épicéa était le cas le plus favorable, et le brief dit de
s'arrêter s'il échoue. Le blocage vient des données, pas du calcul.

- Mesuré : environ 32 minutes de calcul par carré (images 18, coupes 14, 4 cœurs), plus de
  6 h pour 12 carrés (au-delà des 4 h visées), 1,3 Go de disque. Coût d'agent de la
  mission : moins de 4 $.
- Pour atteindre 30 coupes de contrôle au rythme du secours (4 par carré) : au moins
  8 carrés de contrôle, soit environ 9 h par essence avec l'apprentissage, pour un signal
  qui vaut aujourd'hui le hasard.
- À faire plutôt : **demander les placettes du DSF** (des arbres notés malades, avec
  l'essence). Si l'on revient aux coupes : des images dès 2016 ou des coupes à partir
  de 2022, et une normale qui n'inclut pas les années de dépérissement.
