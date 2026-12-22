# Spec 051 — Houppiers par LSMS (OTB), cadré sur AOI

**Statut :** cadrée puis **implémentée le 2026-08-27** (v0.191.0). Décisions
D1-D5 tranchées par Pascal sur mesures réelles (§4). **Amendée le 2026-12-22 (§9) :
LSMS sans OTB, moteurs natifs Rust et R ; §10 : tuilage ; §11 : mesure sur la
forêt de Marsannay-la-Côte.** Deux points du cadrage se
sont révélés faux à l'implémentation — corrigés en §8.

**Origine :** brief `2026-08-24-houppiers-sans-lidar-otb-lsms.md` (session
`nemetonshiny`), étude de faisabilité. Ce document en reprend les conclusions
utiles, en corrige deux, et **cadre le sujet à l'emprise que le coût autorise**.

---

## 1. Ce que le brief avait raison de dire

- **La prémisse « pas de LiDAR » était fausse.** Ce cas est déjà couvert par le
  CHM prédit d'Open-Canopy. Le vrai cas non couvert est « aucun modèle de
  hauteur », et LSMS n'y répond pas — il segmente une image, il ne mesure pas
  une hauteur.
- **Le défaut du CookBook OTB sur-segmente massivement.** Confirmé : à
  `5/15/50`, on segmente des facettes de houppier, pas des arbres.
- **`h_max` se récupère par zonale, pas par LSMS.** Confirmé et mesuré :
  `-imfield` ne calcule que moyenne et écart-type par région, or `h_max` est un
  apex. `terra::extract(chm, segments, fun = max)` place **876 segments sur
  886** dans la plage 1–70 m qu'exige Marculus, avec une médiane identique à
  celle de la voie CHM (35,5 m).
- **`-mode.vector.out` en `.gpkg` échoue** (`Unable to commit transaction for
  OGR layer`), le `.shp` passe. Non re-testé ici, repris tel quel.

## 2. Les deux corrections

### 2.1 Le coût : un facteur 18 d'écart avec le brief

Le brief annonçait **~9 s** pour l'enchaînement complet sur 1000 × 1000 px, et
refusait — à juste titre — d'extrapoler. Mesuré ici sur une fenêtre de même
taille en pixels :

| Fenêtre | Pixels | LSMS (`15/20/500`) | Voie CHM |
|---|---|---|---|
| 200 × 200 m (4 ha) | 1,0 Mpx | **160,5 s** | **2,3 s** |
| 400 × 400 m (16 ha) | 4,0 Mpx | **716 s** | — |

La **vectorisation** coïncide au dixième de seconde (1,05 s ici, 1,1 s au
brief) : tout l'écart est dans la segmentation. **LSMS est ~70× plus lent que la
voie CHM à surface égale.**

**Hypothèse sur l'écart, non vérifiable** : le mean-shift converge selon le
*contenu*, pas seulement selon le nombre de pixels. La fenêtre mesurée ici est le
peuplement le plus haut du massif — 89 % de couvert, h_max médian 35,5 m,
maximum de texture. Le brief ne dit pas quel couvert avait la sienne, et le
projet qu'il a mesuré **n'existe plus** (le Couchey de référence a été remplacé
le 2026-08-25 par l'import CSV destructif de l'app, v0.133.0). L'écart est donc
constaté, pas expliqué.

**Conséquence directe** : sur l'emprise entière de Fordead (292 Mpx, 1 170 ha),
l'extrapolation donne **13 à 20 h**. LSMS n'est pas un algorithme d'emprise.

### 2.2 Le filtre par hauteur : un mécanisme juste, non validé ici

Une segmentation **partitionne** l'image ; la voie CHM **sélectionne** des
houppiers au-dessus de `hmin`. Filtrer les segments sur `h_max >= hmin` devrait
donc rapprocher les comptes. **Mesuré : il ne retire que 3 %** — la fenêtre étant
fermée à 89 %, il n'y a presque pas de sol à écarter. Le mécanisme reste juste et
nécessaire, mais **sa valeur n'est démontrée que sur un peuplement clair**, qui
reste à mesurer.

## 3. Périmètre retenu — LSMS est un outil d'AOI

`segment_houppiers()` gagne un algorithme `"lsms"` **borné par un budget de
calcul**, décision de Pascal : *« une surface acceptable, jusqu'à 10 min de
calcul »*.

### 3.1 Le garde-fou porte sur les PIXELS, pas sur les hectares

C'est le point de conception central. Le coût suit le nombre de pixels ; la
surface qu'il achète dépend donc de la résolution de l'ortho, et l'écart est d'un
facteur 6 :

| Budget | Pixels | Emprise à **0,20 m** | Emprise à **0,50 m** |
|---|---|---|---|
| 1 min | 0,40 Mpx | 1,6 ha (127 × 127 m) | 10,0 ha |
| 5 min | 1,79 Mpx | 7,1 ha (267 × 267 m) | 44,6 ha |
| **10 min** | **3,40 Mpx** | **13,6 ha** (369 × 369 m) | **84,9 ha** |
| 30 min | 9,40 Mpx | 37,6 ha | 235,0 ha |

Modèle : `t = 160,5 × P^1,0787` (P en Mpx, t en s), qui reproduit les deux points
mesurés à la seconde près.

**Ce que ce modèle n'est pas** : une prédiction. Il est calé sur **deux points**,
tous deux sur la fenêtre la plus texturée du massif, à `spatialr = 15`. C'est un
**majorant** — une futaie claire ira plus vite — et il ne vaut pas pour un autre
`spatialr` (§3.3). Le garde-fou doit donc *avertir avec une estimation*, pas
promettre une durée.

**Le rééchantillonnage est le seul levier d'ordre de grandeur** : passer l'ortho
de 0,20 à 0,50 m multiplie l'emprise atteignable par 6. Il se paie en détail
spectral — précisément ce qui justifie LSMS. À **exposer** (`resolution_image`),
pas à trancher en dur.

### 3.2 Deux usages séparés (D2)

Marculus ignore toute entité sans hauteur lisible. D'où deux chemins explicites,
et aucun entre-deux silencieux :

- **`usage = "martelage"` (défaut)** — le CHM est **obligatoire**. Sans lui, la
  fonction **refuse** plutôt que de rendre une couche que le téléphone ignorerait
  sans un mot. `h_max` est renseigné par zonale et les entités hors `h_range`
  sont écartées, comme sur la voie CHM.
- **`usage = "couvert"`** — assume de ne produire **aucune hauteur** : surface de
  houppier, densité de tiges, taux de couvert. La colonne `h_max` est absente
  (pas `NA` : absente, pour qu'aucun consommateur ne croie à une mesure
  manquante). Utilisable sans CHM.

### 3.3 Réglage par défaut (D3) — calibré sur mesure

Cible : la voie CHM sur la même fenêtre — **596 houppiers, 149/ha, diamètre
équivalent médian 8,04 m**.

| `spatialr`/`ranger`/`minsize` | Durée | Segments | /ha | Diam. médian | Écart |
|---|---|---|---|---|---|
| 15 / 20 / 500 | 160 s | 886 | 222 | 7,02 m | −1,02 m |
| **15 / 20 / 700** | **167 s** | **698** | **174** | **7,88 m** | **−0,15 m** |
| 15 / 20 / 900 | 178 s | 559 | 140 | 8,86 m | +0,82 m |
| 15 / 20 / 1200 | 183 s | 417 | 104 | 10,45 m | +2,42 m |
| 20 / 20 / 900 | 321 s | 540 | 135 | 9,11 m | +1,07 m |
| 20 / 25 / 1200 | 337 s | 415 | 104 | 10,28 m | +2,24 m |

**Défaut retenu : `spatialr = 15`, `ranger = 20`, `minsize = 700`.** Le diamètre
médian tombe à 2 % de la cible ; le compte reste 12 % au-dessus. Aucun réglage
mesuré ne satisfait les deux à la fois — `minsize = 900` inverse l'arbitrage
(−10 % sur le compte, +0,82 m sur le diamètre). Le diamètre est privilégié parce
qu'il porte la forme de l'objet, que le compte hérite ensuite.

**`spatialr = 20` est à la fois plus lent et moins bon** : 321 s contre 178 s à
`minsize` égal, pour un diamètre plus éloigné de la cible. Il n'y a pas
d'arbitrage à faire là — 15 domine. Et `20/25/1200` (337 s) ne fait pas mieux
que `15/20/1200` (183 s) : 10,28 m contre 10,45 m pour **1,8× le temps**.
`spatialr` est le poste de coût dominant du balayage, et il n'achète rien.

**Portée de cette calibration** : **une fenêtre, un peuplement** — futaie mature
fermée à 89 %. Le brief notait qu'un taillis dense et une futaie de chênes
n'appellent pas le même `spatialr`, comme `ws` côté `lmf` ; rien ici ne le
contredit ni ne le confirme. Le défaut est un point de départ documenté, pas une
valeur validée.

## 4. Décisions

- **D1** ✅ **LSMS entre comme algorithme d'AOI, pas d'emprise.** Le coût mesuré
  (~70× la voie CHM) l'interdit sur un massif entier.
- **D2** ✅ **Deux usages séparés** : `"martelage"` exige le CHM et refuse sans
  lui ; `"couvert"` assume l'absence de hauteur et n'expose pas `h_max`.
- **D3** ✅ **Défaut `15/20/700`**, calibré sur la voie CHM (écart −0,15 m sur le
  diamètre équivalent médian). Mono-peuplement, à reprendre sur un taillis et une
  futaie claire.
- **D4** ✅ **Garde-fou en pixels**, budget par défaut **10 min ≈ 3,4 Mpx**.
  Au-delà, la fonction refuse et dit quoi faire : réduire l'AOI, ou
  rééchantillonner l'ortho (le tableau §3.1 chiffre les deux).
- **D5** ✅ **OTB détecté, dégradation propre en son absence.** Sortie en `.shp`
  puis relecture (le pilote GPKG d'OTB 9.1.1 échoue). *Amendé §8.1 : « en
  `Suggests` » était faux.*

## 5. Interface visée

```r
segment_houppiers(chm, aoi = NULL, ws = 5, hmin = 5,
                  algorithme = c("dalponte", "silva", "watershed", "lsms"),
                  image      = NULL,        # ortho IRC/RVB, exigée par "lsms"
                  usage      = c("martelage", "couvert"),
                  lsms       = list(spatialr = 15, ranger = 20, minsize = 700),
                  resolution_image = NULL,  # reechantillonnage avant LSMS
                  budget_s   = 600,         # garde-fou de duree (D4)
                  ...)
```

- `algorithme = "lsms"` **exige** `image` ; `usage = "martelage"` **exige** en
  plus `chm`.
- Le budget est vérifié **avant** l'appel OTB, à partir du nombre de pixels de
  l'AOI après `resolution_image`.
- LSMS délimite ; `terra::zonal(chm, segments, "max")` renseigne `h_max` — le
  cœur fait déjà exactement cela.

## 6. Ce qui n'est pas mesuré, et qu'il ne faut pas supposer

> **Amendement du 2026-08-27 — les points 1 et 4 sont bloqués par la donnée, pas
> par la méthode.** Inventaire des quatre projets du poste : **un seul jeu
> ortho haute résolution + CHM existe**, celui de Fordead. Les `irc.tif` des
> `cache/layers/` sont des vues WMS à **~3,7 m/pixel** — un houppier de 8 m y
> fait deux pixels, LSMS n'a rien à y segmenter. L'ortho à 0,20 m de Fordead est
> un **sous-produit du run Open-Canopy**, pas une couche de projet, et Fordead
> est le seul projet à porter un dossier `opencanopy/`. Les quatre sont en
> `chm_source: lidar_hd`.
>
> Mesurer le coût sur un peuplement clair et la stabilité du défaut entre
> peuplements demande donc **d'acquérir une BD ORTHO IGN à 0,20 m** sur une autre
> emprise (Reconfort a un MNH LiDAR sain, −0,60 à 40,15 m, et rien à segmenter),
> ou de relancer Open-Canopy ailleurs. Ce n'est pas à portée de clavier.


1. **Le coût sur un peuplement clair.** Toutes les mesures viennent d'une futaie
   fermée à 89 %. Si le coût suit la texture, un taillis clair pourrait être
   nettement moins cher — ce qui déplacerait tout le tableau §3.1.
2. **La valeur du filtre `h_max >= hmin`** (§2.2), invisible ici faute de sol
   dans la fenêtre.
3. **Le gain qualitatif annoncé** — séparer deux houppiers voisins de même
   hauteur mais d'essences différentes — n'a **pas** été vérifié. C'est
   l'argument central du sujet et il reste une hypothèse.
4. **La stabilité du défaut entre peuplements** (§3.3).
5. Le pilote GPKG d'OTB 9.1.1, repris du brief sans re-test.

## 7. Ce que ce cadrage ne fait pas

Il ne remplace pas la voie CHM, qui reste l'algorithme d'emprise et le seul
capable de couvrir un massif. LSMS est une **délimitation alternative sur une
AOI**, à valider sur son propre argument (point 3 ci-dessus) avant d'être
proposée à un utilisateur.


---

## 8. Corrections apportées en implémentant (v0.191.0)

Deux affirmations de ce cadrage étaient fausses. Elles sont conservées ici, avec
leur correction, plutôt que réécrites en silence.

### 8.1 OTB n'est pas un `Suggests`

Le §4 D5 annonçait « OTB en `Suggests`, détecté comme `dessertR`/`reticulate` le
sont ». **OTB n'est pas un paquet R** : c'est un binaire externe, installé hors
gestionnaire de paquets R. Il ne peut donc figurer ni en `Suggests` ni en
`Imports`, et `requireNamespace()` ne le voit pas.

Détection retenue : variable d'environnement **`OTB_DIR`** d'abord, puis chemins
usuels — même idiome que la détection GRASS déjà présente dans le cœur
(`GRASS_DIR`, `R/indicators-families.R`). C'est la variable qui est la voie
normale, les candidats un confort.

### 8.2 Le lanceur d'OTB ne se configure pas seul

`otbcli_LargeScaleMeanShift` délègue à `otbcli`, dont le shebang est
`#!/bin/sh` mais qui source `otbenv.profile` avec **`source`**, un mot-clé bash.
Appelé sans environnement préalable, il échoue en deux temps :

```
otbcli: 96: .../otbenv.profile: source: not found
ERROR: Could not find application "LargeScaleMeanShift"
```

L'environnement doit donc être posé **par l'appelant**. Le cœur invoque
`bash -c '. <otb_dir>/otbenv.profile && otbcli_LargeScaleMeanShift …'`.

### 8.3 Le modèle de coût intègre `spatialr`

Le §3.1 ne modélisait que le nombre de pixels. Le balayage §3.3 montre que
`spatialr` est le **poste de coût dominant** : 178 s à 15 contre 321 s à 20, à
`minsize` égal, soit un coût en **carré du rayon** (exposant mesuré 2,04, sur
deux points). Le modèle implémenté est donc
`t = 160,5 × (P/1e6)^1,0787 × (spatialr/15)^2,04`.

### 8.4 Le couplage LSMS + Open-Canopy n'est pas testable aujourd'hui

Question posée le 2026-08-27 : *peut-on coupler LSMS et Open-Canopy sur Fordead
pour obtenir une couche `houppier` avec `h_max` ?* **Non**, et c'est mesuré :

| CHM utilisé pour la hauteur | `h_max` médian | max | Segments retenus (1–70 m) |
|---|---|---|---|
| **Open-Canopy** | 0,000 m | 0,094 m | **0 / 698** |
| **LiDAR MNH** | 35,83 m | 44,67 m | **692 / 698** |

Le CHM Open-Canopy du projet plafonne à **0,1879 m sur ses 292 millions de
cellules** — vérifié sur le raster entier via `minmax(compute = TRUE)`, pas sur
un échantillon, et sans facteur d'échelle en cause. Les deux fichiers
(`chm_predicted_0_2m.tif`, `chm_vegetation_0_2m.tif`) portent la même donnée
morte, le second étant une version masquée du premier. Le couplage rendrait une
couche **vide**.

La couche `houppier` avec `h_max` **existe pourtant sur Fordead** : par
LSMS + MNH LiDAR, ce que valide le §8.5. Le projet est d'ailleurs en
`chm_source: lidar_hd` — Open-Canopy y a échoué et le LiDAR a pris le relais.

**Défaut mis au jour par cette question, et il dépasse LSMS :** un CHM mort
produit une couche **vide sans que rien ne le dise**. Vérifié — la voie CHM
classique sur ce raster rend `0 houppiers` et l'attribut `chm_suspect` est
**absent**. Le garde-fou existe (`R/synthetic_inventory.R`) mais vit sur le
chemin de l'inventaire synthétique, pas dans `segment_houppiers()`. Une
clairière légitime et une prédiction en panne rendent donc le même objet, et
c'est exactement la confusion « 0 n'est pas NA » que les v0.186/v0.187 ont
soldée ailleurs. **À porter dans `segment_houppiers()`**, pour les quatre
algorithmes.

### 8.5 Ce que la validation de bout en bout a confirmé

Sur la fenêtre de calibration, `segment_houppiers()` reproduit le balayage
manuel **à moins de 1 %** :

| | Balayage manuel | `segment_houppiers()` |
|---|---|---|
| Segments | 698 | 692 *(après filtre 1–70 m)* |
| Densité | 174/ha | 173/ha |
| Diamètre équivalent médian | 7,88 m | 7,92 m |

`h_max` médian 35,9 m, tous dans la plage, CRS 2154 propre. **C'était le risque
principal** : le `.prj` écrit par OTB hérite d'un CRS dégénéré quand l'entrée en
a un, et ces rasters en ont un. Le ré-estampillage depuis l'image
(`.normalize_crs()`) tient.

`usage = "couvert"` rend 698 segments **sans colonne `h_max`** — les six de plus
que `martelage` sont exactement ceux que le filtre de hauteur écarte.

L'estimation de coût annonçait 160 s pour 143 s réelles : le modèle
sur-estime, ce qui est le bon sens d'erreur pour un garde-fou.

---

## 9. LSMS sans OTB : moteurs natifs (2026-12-22)

Décision de Pascal du 2026-12-22 : ajouter au cœur une segmentation des houppiers
qui n'utilise pas le LiDAR HD. La voie LSMS le permettait déjà avec
`usage = "couvert"`, mais exigeait OTB ; or OTB 10.0.0 a sorti la segmentation de
son dépôt principal (« Move segmentation code in a remote module », notes de
version), ce qui prolonge le constat du cadrage (§3) sur le build conda.

### 9.1 Ce qui est porté

Source lue : OTB **9.1.1**, Apache-2.0.

| Étape OTB | Port | Détail qui compte |
|---|---|---|
| MeanShiftSmoothing | Rust + R | norme jointe, noyau uniforme, seuil 0,1, 100 itérations, sans mode search |
| LSMSSegmentation | Rust + R | reçoit la **moitié** de `spatialr` et de `ranger` ; compare les déplacements, pas les positions |
| SmallRegionsMerging | Rust + R | moyennes de l'image **d'origine** ; choix sur les statistiques de début de passe |
| LSMSVectorization | terra | contours des pixels ; moyennes et variances par bande non reprises |

L'image est traitée par tuiles (§10). Les pixels manquants, qu'OTB ignore,
sont exclus du voisinage et de la sortie.

### 9.2 Moteurs et coût

Fenêtre de 4 ha, IRC IGN 0,20 m, EPSG:2154 846000-846200 / 6684000-6684200,
réglage 15/20/700, machine à 2 cœurs :

| Moteur | Mesure | Modèle du garde-fou (majorant) |
|---|---|---|
| `rust` | 21 s pour 1 Mpx ; 62,5 s pour 3 Mpx (2 fils) | 50 s / Mpx / fil |
| `r` | 244 s pour 0,16 Mpx | 1 700 s / Mpx |
| `otb` | 160,5 s pour 1 Mpx (§2.1, autre image, autre machine) | inchangé |

Le repli R rend les mêmes étiquettes que Rust (160 000 pixels réels et cas
synthétiques des tests). C'est la voie Windows : 10 min y valent 0,35 Mpx, soit
1,4 ha à 0,20 m ou 8,8 ha à 0,50 m.

### 9.3 Qualité : la mise en garde tient

Même fenêtre, houppiers de référence tirés du MNH LiDAR HD par watershed, après
recalage de 4,5 m. Part retrouvée avec un IoU > 0,5, selon la taille de fenêtre
des apex :

| Méthode | Retrouvés | Segments décalés au hasard |
|---|---|---|
| LSMS 15/20/700 | 4 à 7 % | 3 à 4 % |
| LSMS, meilleur de 36 autres réglages | 7 à 10 % | 5 % |
| Watershed sur PIR lissé (0,8 m) | 33 à 35 % | 6 à 7 % |

- LSMS rend 692 régions et un diamètre équivalent médian de **8,02 m**, presque la
  cible de calage (8,04 m, §3.3), alors que les contours ne correspondent pas :
  **le diamètre médian ne valide pas une segmentation.**
- Biais en défaveur de LSMS : la référence est elle-même un watershed, le recalage
  s'appuie sur le PIR, et LSMS met les ombres à part. Une seule fenêtre, sans
  vérité terrain.
- L'argument central du §6 point 3 (séparer deux voisins d'essences différentes)
  reste non vérifié.

### 9.4 Reste à faire

1. **Parité avec OTB** : exécuter `otbcli_LargeScaleMeanShift` 9.1.1 en 15/20/700
   sur la fenêtre de Fordead et comparer polygone par polygone. Non fait.
2. **Vérité terrain** : houppiers détourés à la main ou relevés au GNSS.
3. **Décalage ortho / MNH LiDAR** (4,5 m ici) : `usage = "martelage"` lit `h_max`
   sous des contours d'ortho sans recaler, et peut prendre la hauteur du voisin.
   Un MNH prédit depuis la même ortho (Open-Canopy) ne devrait pas avoir ce défaut.

## 10. Tuilage exact (2026-12-22)

Décision de Pascal du 2026-12-22 : tuiler tout de suite. Le résultat ne dépend ni
du côté des tuiles (`lsms$tuile`, 2 000 pixels par défaut) ni de la marge lue.

| Étape | Par tuile | Ce qui garantit l'identité |
|---|---|---|
| Lissage | fenêtre = tuile + marge (10 × `spatialr`) | positions en coordonnées de l'image ; un mode qui sort de la fenêtre fait relire la tuile avec une marge plus que doublée |
| Segmentation | tuile + 1 pixel à droite et en bas | le pixel de débord, vu par deux tuiles, réunit leurs régions |
| Fusion | aucune image, la table des régions seulement | régions renumérotées dans l'ordre de lecture de l'image avant la fusion |
| Vectorisation | raster d'étiquettes sur disque, puis terra | — |

Vérifié : mêmes étiquettes au pixel près sur 1 Mpx d'ortho réelle, en tuiles de
1 000, 400 et 150 pixels ; et, dans les tests, avec des marges de 0 et 2 pixels qui
forcent les relectures, en Rust et en R. Avec des valeurs non entières, les sommes
par région s'ajoutent dans un autre ordre : l'égalité ne tient alors qu'aux
arrondis près.

Les pixels hors de l'AOI agrandie de `marge_m` sont masqués (moteurs natifs
seulement) : ni calculés, ni comptés dans le budget. `max_cells` ne s'applique pas
à LSMS.

## 11. Mesure sur une forêt entière : Marsannay-la-Côte (2026-12-22)

50 parcelles ONF (517 ha) prises comme UGF ; IRC IGN 0,20 m de septembre 2023 ;
MNH LiDAR HD 0,5 m, vol de janvier 2025. Mean-shift 15/20/700 ; référence :
`segment_houppiers()` sur le MNH, réglages par défaut (`dalponte`, `ws = 5`).
MNH recalé par UGF sur l'ortho (0,5 à 3,5 m sur 46 UGF ; peu fiable sur 43 à 46).

**Coût** : 62 min sur 2 cœurs partagés avec d'autres calculs, pic mémoire 4,6 Go.

| | Mean-shift | LiDAR HD |
|---|---|---|
| Houppiers ou régions dans les UGF | 87 352 | 90 957 |
| Densité par UGF | 112 à 183 / ha | 39 à 231 / ha |
| Houppiers LiDAR retrouvés (IoU > 0,5) | 3,2 % (hasard 2,0 %) | — |
| Watershed sur PIR lissé, même mesure | 15,9 % (hasard 4,2 %) | — |

- **Le total est proche (−4 %), mais par construction** : `minsize` fixe la densité.
  Sur l'UGF 26, 293, 175 et 93 régions/ha pour 350, 700 et 1 400 pixels. Sur les
  46 UGF boisées, l'erreur moyenne de densité est celle d'une valeur constante
  (16,5 contre 16,6 / ha).
- **UGF 43 à 46** : pelouses et friches ouvertes. LSMS y rend 112 à 137
  régions/ha contre 39 à 53 houppiers : il découpe l'herbe.
- 40 % des régions ne contiennent aucune cime LiDAR, 33 % une seule, 27 % plusieurs.
- Biais en défaveur de LSMS : la référence est une segmentation, pas un relevé ;
  LiDAR hors feuillaison, 16 mois après l'ortho ; recalage calculé sur le PIR ;
  22 % des houppiers LiDAR font moins de 28 m², la taille minimale des régions.

**Conclusion** : avec ce réglage, `usage = "couvert"` ne donne ni une densité de
tiges ni un taux de couvert utilisables. À réserver à la cartographie de zones de
teinte homogène, ou à des houppiers isolés vérifiés à l'œil.
