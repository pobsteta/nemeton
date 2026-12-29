# Les poids de l'ICD peuvent-ils se caler sur les coupes ? Essai sur l'épicéa

## Réponse

**On ne peut pas conclure : on garde les poids de la note.** L'essai est trop imprécis pour
dire si Sentinel-2 voit quelque chose un an avant la coupe, ni oui ni non.

- Forêts prévues pour le contrôle (Isère, Haut-Rhin) : **aucune coupe utilisable**.
- Contrôle de secours (carrés jamais utilisés pour caler) : **12 coupes au lieu des 30
  exigées**. La note classe bien 52 % des paires coupé/témoin [33 % ; 71 %], les poids calés
  53 % [35 % ; 72 %] ; 50 % serait le hasard.
- Le calage repose sur **4 coupes** : les poids obtenus n'ont aucune valeur et ne doivent
  pas être repris.
- **Essai peupliers** (coupés à maturité) : la méthode y « voit des malades » un an avant
  (100 %), sur une coupe et 2 pixels. Cela ne prouve rien, mais n'écarte pas qu'elle
  mesure la récolte.

Un biais (le témoin gardait une série plus longue que son pixel coupé, donc une autre
normale) a été trouvé en relecture et corrigé ; tous les chiffres ci-dessous en tiennent
compte (l'essai peupliers, à une seule coupe, n'a pas été recalculé ; DISFOR n'a pas été corrigé).

## Résultats un an avant la coupe

Part des paires bien classées (0,50 = hasard), intervalle à 95 % par tirage des coupes.

| Jeu | Coupes / pixels | Note | Poids égaux | Poids calés |
|---|---|---|---|---|
| Apprentissage (calage) | 4 / 22 | 0,85 [0,71 ; 1,00] | 0,87 [0,73 ; 1,00] | 0,92 (jugé sur ses propres données) |
| — sans les pixels déjà abîmés | 2 / 18 | 0,69 | 0,72 | 0,82 |
| — série arrêtée 2 mois avant | 2 / 18 | 0,59 | 0,64 | 0,65 |
| Contrôle prévu | 0 / 0 | — | — | — |
| Contrôle de secours | 12 / 80 | 0,52 [0,33 ; 0,71] | 0,55 [0,37 ; 0,73] | 0,53 [0,35 ; 0,72] |
| — sans les pixels déjà abîmés | 10 / 75 | 0,46 [0,27 ; 0,66] | 0,47 [0,28 ; 0,66] | 0,48 [0,28 ; 0,68] |
| — série arrêtée 2 mois avant | 10 / 75 | 0,47 [0,23 ; 0,70] | 0,50 [0,29 ; 0,71] | 0,50 [0,29 ; 0,71] |

« Déjà abîmé » : NBR de l'été précédent inférieur d'au moins 0,1 aux étés d'avant (le radar
date parfois en retard). La baisse à l'apprentissage porte sur trop peu de pixels pour dire
si l'avantage mesurait la coupe ou la maladie.

Poids (GRVI, CIre, CRSWIR, CRre, NDVI) : note 0,35 / 0,15 / 0,35 / 0 / 0,15 ; calés
0 / 0,75 / 0 / 0 / 0,25.

**Une forêt n'est pas l'autre** : en secours, 11 des 12 coupes viennent d'un seul carré
(note 0,52), et au moins 4 des 12 coupes n'ont qu'un pixel. Les carrés 1 et 5 ne donnent
aucune paire. L'intervalle tire des coupes et **ne couvre pas la variation d'une forêt à
l'autre** (`par_carre.csv`).

## Contrôles de la méthode

- **Fausse coupe** (un témoin sain reçoit la date de coupe et joue le pixel coupé, face aux
  autres témoins ; attendu 0,50). Les six intervalles contiennent 0,50 :

| Jeu | Note | Poids égaux | Poids calés |
|---|---|---|---|
| Apprentissage | 0,59 [0,38 ; 0,88] | 0,59 [0,38 ; 0,87] | 0,59 [0,38 ; 0,86] |
| Secours | 0,64 [0,49 ; 0,78] | 0,57 [0,45 ; 0,70] | 0,42 [0,26 ; 0,57] |

- **Fausses alertes** (part des témoins sous le seuil ; témoins à la série raccourcie comme
  leur pixel coupé, 78 à l'apprentissage et 310 en secours ; écart médian juin-octobre, pas
  la règle complète de l'ICD à deux mois consécutifs) :

| Seuil | Note : apprentissage / secours | Calés : apprentissage / secours |
|---|---|---|
| −1,5 | 7,6 % / 6,1 % | 11,5 % / 6,4 % |
| −2 | 6,4 % / 3,2 % | 5,1 % / 4,1 % |
| −3 | 2,5 % / 2,2 % | 2,5 % / 2,2 % |

  Aucun seuil nouveau proposé.
- **DISFOR** (scolytes contre forêts intactes, tuiles 33UVS et 32UNC, essence non donnée,
  surtout en Allemagne ; 28 malades, 18 intacts) : **pendant** le dépérissement, note 0,67 et
  poids calés 0,65 ; **un an avant**, 0,21 et 0,20. Ce n'est pas un signal utile : la « normale »
  comprend l'année malade et embellit les années d'avant. Les séries des intacts n'y sont pas
  raccourcies comme celles des malades : le biais corrigé ailleurs peut y subsister.
- **Peupliers** (un carré en Champagne, BD Forêt V2) : 1 coupe, 2 pixels ; 1,00 un an avant
  avec les trois jeux de poids, 0 à 0,62 à deux et trois ans.

## Ce qui n'était pas prévu

- **Contrôle prévu vide** (BD Forêt V3, version de test de l'IGN) : aucune des 3 coupes
  confirmées sur les 4 carrés ne touche l'épicéa de la V3. Une
  contre-épreuve optique sans radar, faite à part sur deux carrés, n'a trouvé aucune coupe
  d'épicéa d'au moins 0,5 ha.
- **Contrôle de secours** (carrés 3, 5, 6), règle écrite au journal du pilotage le
  2026-12-29 à 2 h 15, avant tout résultat. Mêmes régions que l'apprentissage : il ne
  remplace pas un contrôle sur des régions à part.
- **Apprentissage réduit** aux carrés 1, 4, 8.

## Pourquoi si peu de coupes

| Jeu | Coupes confirmées | avec pixels d'épicéa intérieurs et témoins | avec une paire complète |
|---|---|---|---|
| Apprentissage | 93 | 28 | 4 |
| Secours | 44 | 17 | 12 |

Sont perdues les coupes d'avant l'été 2021 : **23 de 2020 et 6 de 2021**. Il faut quatre
années de référence avant la coupe, et l'année jugée ne compte pas dans sa propre normale.
Avec trois années, on aurait 15 et 17 coupes : toujours moins de 30.

## Limites

- « Malade » est **supposé** : un pixel coupé n'est pas un arbre reconnu malade.
- Coupe = pixels radar contigus de la même année, au moins 13 pixels de 20 m, confirmée en
  bloc par une chute médiane du NBR d'au moins 0,2 ; « à plus de 20 m du bord » = centre à
  plus de 30 m du premier pixel hors coupe.
- Témoins : hauteur FORMS-T à 3 m près. IRECI non calculé. Feux non filtrés.

## Continuer vers le hêtre et le chêne ?

**Non, pas sous cette forme** : le brief dit de s'arrêter si l'épicéa échoue, et le blocage
vient des données. Il faudrait **des arbres notés malades, avec leur essence**, ou **des
coupes à partir de l'été 2021, sur davantage de carrés, avec une normale limitée aux années
d'avant**.

Mesuré : environ 32 minutes de calcul par carré (4 cœurs), plus de 6 h pour 12 carrés (au-delà
des 4 h visées), 1,3 Go de disque. Coût d'agent de la mission : environ 4 $.
