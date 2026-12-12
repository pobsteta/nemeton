# Brief vers nemeton — Temps de rotation du capital : référence par l'IFN, net du risque, et simulation

> De : session Claude de Pascal, le 2026-12-12, sur la demande de Pascal du même jour (« Le graphique me paraît très important avec la traîne et son explication. Dépose un brief dans nemeton. »).
> Suite de : `brief-nemeton-controle-afi-psdrf.md` (indicateur « temps de rotation du capital », section 5.2) et `brief-nemetonplateforme-onglet-economique.md` (décisions 6 et 9 du 2026-12-05).
> Rattachement proposé : spec 076 de `nemeton`, **lot 3** (risque, calage IFN) pour les parties A et B, **lot 4** (scénarios, simulation) pour les parties C et D.
> Statut : proposé. Aucune mission n'est ouverte. Les choix laissés à Pascal sont en section 9 ; le filtre de l'accroissement est tranché (arbres sains, 2026-12-12).
> Brief **entrant**, déposé ici à la demande de Pascal du 2026-12-12 (l'espace d'échange `~/dev/briefs/vers-nemeton/` n'est pas accessible à la session qui écrit). Copie de référence : `nemetonplateforme/pilotage/briefs/brief-nemeton-rotation-capital-simulation.md` ; en cas d'écart, elle fait foi. Les briefs cités sans chemin sont dans ce même dossier de `nemetonplateforme`.

## 1. Objet

Donner au propriétaire une réponse à la question : **en combien d'années ma forêt produit-elle l'équivalent de son propre capital ?**

Trois lectures de la même grandeur, de la plus simple à la plus complète :

1. **de référence** : avec un seul inventaire, en prenant la croissance dans les données de l'IGN ;
2. **nette du risque** : en retirant les pertes attendues ;
3. **simulée** : en tirant au hasard les aléas, pour montrer la dispersion et non plus une moyenne.

La troisième est celle que Pascal retient comme la plus parlante : la moyenne cache une longue traîne de mauvaises histoires, et c'est cette traîne qu'il faut montrer et expliquer.

## 2. D'où vient l'idée

- Max Bruciamacchie, exposé de Montpellier (Pro Silva France, 2023), propos oraux non publiés : une forêt à toutes dimensions refait son volume en 35 à 40 ans, et sa valeur en moins de 30 ans si l'accroissement est porté par les meilleures tiges. Il en tire que le temps d'une forêt n'est pas celui d'un arbre, et que c'est à cette échelle que le changement climatique se compare. **Repère de lecture, pas seuil à coder.**
- Lien avec le taux : un temps de rotation est l'inverse d'un taux. 35 ans, c'est environ 3 % par an.

## 3. Ce qui existe déjà : ne pas recréer

Relevé dans `nemeton` sur `main` le 2026-12-12 (version 2026.12.9.9000, commit 64915e5).

| Besoin | Déjà en place | Où |
|---|---|---|
| Télécharger les données brutes de l'IGN | `ifn_campagne_disponible()`, `ifn_telecharger()`, `ifn_charger()` : la dernière campagne est cherchée sur le serveur de l'IGN, l'archive est mise en cache | `R/ifn_source.R` (spec 057) |
| Production annuelle en volume et en surface terrière | `ifn_production_ser()`, `ifn_production_reference()` : production recalculée depuis l'accroissement radial sur 5 ans (IR5), par sylvoécorégion et par campagne, avec son incertitude (Fay-Herriot) ; contrôle national à 97 % du chiffre publié par l'IGN | `R/ifn_production.R` (spec 054) |
| Production ramenée à une UGF | `ifn_production_domaines()`, `ifn_covariables_domaines()` : modèle par hauteur et altitude | `R/ifn_production_domaines.R` |
| Prélèvement de référence | `ifn_taux_prelevement()`, `ifn_taux_prelevement_production()` | `R/ifn_tables.R`, `R/ifn_production.R` |
| Volume par essence et sylvoécorégion | `ifn_volume_essence_ser()`, `ifn_volume_reference()` | `R/ifn_tables.R` |
| Capital, gain, pertes par aléa, rendement net | `indicateur_p4_rendement_net()` : `p4_capital`, `p4_gain_valeur`, `p4_rendement_brut`, `p4_perte_<alea>`, `p4_pertes_attendues`, `P4`, `p4_rendement_geometrique` | spec 072 |
| Perte en cas de sinistre, portée de l'aléa | `p4_ruine_foret()` : `perte_sinistre_eur`, `part_capital`, `annees_gain_net`, `probabilite_horizon` ; portée `systemique` ou `localisee` et `p_max` dans `p4_parametres.yml` | `R/p4_foret.R` |
| Taux du propriétaire, bilan entre deux inventaires | `bilan_valeur_risque()` | `R/vr_bilan.R` (spec 076, lot 1) |

**Ce qui manque**, vérifié par recherche dans `R/` :

1. **L'accroissement sur le diamètre par essence et par classe de diamètre.** La production existe par sylvoécorégion et par groupe (feuillus, résineux), pas par essence et classe. Or la formule du gain en valeur en a besoin (section 5).
2. **La mortalité de référence.** Aucune fonction ne lit les arbres morts ni les chablis de l'IGN. `ifn_charger()` sait pourtant charger la table `BOIS_MORT`, et la décision 6 du 2026-12-05 prévoit déjà ce calage « par SER et essence ».
3. **Le temps de rotation lui-même**, sous aucune de ses trois lectures.
4. **La simulation.** La spec 072 la laisse en question ouverte n° 9 ; la spec 076 la place au lot 4.

## 4. Partie A — Temps de rotation de référence (un seul inventaire)

### 4.1 En volume : faisable dès maintenant

`temps_rotation_volume = volume sur pied (m³/ha) / production annuelle (m³/ha/an)`

- Volume : celui de l'UGF, au niveau de précision disponible.
- Production : `ifn_production_domaines()` pour l'UGF, à défaut `ifn_production_reference()` pour sa sylvoécorégion.
- L'incertitude de la production se propage : le résultat est une fourchette.
- Lire le champ `nature` avant d'utiliser l'estimation : une valeur synthétique est une prédiction de modèle, pas une mesure. Le dire dans le statut.

### 4.2 En valeur : demande la table manquante

`temps_rotation_valeur = valeur de consommation (€/ha) / gain annuel en valeur (€/ha/an)`

Le gain en valeur de `p4_gain_valeur` convient s'il existe. Sinon, à l'arbre ou à la classe, avec la formule confirmée par Max Bruciamacchie le 2026-12-06 (voir `brief-nemeton-controle-afi-psdrf.md`, sections 4.5 e et 4.7) :

`gain = valeur de consommation × accroissement sur le diamètre × (variation relative du prix unitaire + variation relative du volume)`

L'accroissement sur le diamètre vient de la nouvelle table de la section 5.

### 4.3 Statut et vocabulaire

La valeur s'appelle temps de rotation **« de référence »** et porte sa source. Elle est remplacée par un temps **« mesuré »** dès qu'un second inventaire existe (`bilan_valeur_risque()` a alors les deux états). L'écart entre les deux est une information : il dit si la forêt pousse mieux ou moins bien que sa région.

## 5. Les deux tables de référence à tirer de l'IGN

### 5.1 Accroissement sur le diamètre par essence et classe

- Source : table `ARBRE`, colonnes `IR5`, `C13`, `ESPAR`, poids `W`, déjà lues par `R/ifn_production.R`.
- Sortie : accroissement annuel sur le diamètre (cm/an) par essence × classe de diamètre de 5 cm × sylvoécorégion, avec le nombre d'arbres et un repli en cascade (sylvoécorégion, grande région écologique, national) quand l'effectif est faible, comme `.ifn_cascade()` le fait déjà.
- **Piège déjà documenté dans le dépôt** (spec 054 § 3.a) : depuis 2014, l'IGN ne carotte qu'un arbre par essence et catégorie de dimension ; environ 47 % de la surface terrière n'a pas d'IR5. Reprendre l'imputation existante, ne pas en écrire une seconde.
- **Filtre : les arbres sains, comme Max Bruciamacchie (décision de Pascal du 2026-12-12).** Ne sont gardés que les arbres vivants, sans accident, avec moins de 25 % de branches mortes et en pleine lumière : c'est la définition du paquet PPtools (`IFNacctD()`). Deux raisons. La croissance d'un arbre sain est celle qu'une gestion suivie peut attendre des tiges qu'elle garde. Et le dépérissement n'est alors compté qu'une fois : dans les pertes (mortalité, aléas), pas en plus dans une croissance moyenne déjà freinée par les arbres malades.
- **Conséquences à écrire dans la documentation et dans le statut.** C'est une croissance de « bons » arbres, donc une borne haute : le temps de rotation de référence qui en sort est le plus court possible, surtout dans un peuplement serré où beaucoup de tiges sont dominées. Elle ne se compare pas directement à `ifn_production_ser()`, calculée sur tous les arbres : l'écart entre les deux est attendu et se mesure (critère d'acceptation). Les colonnes de l'export IGN qui portent l'accident, les branches mortes et l'éclairement sont à vérifier dans l'export actuel.
- Licence : PPtools est en GPL-2, `nemeton` en GPL-3. **Aucun code repris** : seule la définition du filtre est citée.

### 5.2 Mortalité de fond par essence

- Source : arbres morts de l'inventaire (mort sur pied, mort sur pied cassé, chablis), avec le code qui dit si la mort date de cinq ans ou moins.
- Sortie : taux annuel de mortalité en volume par essence × sylvoécorégion = volume des arbres morts depuis cinq ans ou moins / 5 / volume vivant, avec effectif et repli en cascade. Les chablis sont comptés à part.
- **Ordre de grandeur, à ne pas coder** : un calcul rapide de la session sur une copie ancienne des données (2008-2019, embarquée dans le paquet DataForet de Max Bruciamacchie) donne 0,31 % par an toutes essences, de 0,10 % pour le hêtre à 0,46 % pour l'épicéa et 1,11 % pour le châtaignier. Ce calcul n'a pas été confronté aux publications de l'IGN et s'arrête avant la crise des scolytes.
- **Deux biais à écrire dans la documentation** : seuls les arbres morts encore sur pied sont comptés, donc un arbre dépérissant récolté avant le passage n'apparaît pas ; le taux est sous-estimé, surtout pour l'épicéa. Et le nom exact des tables et des colonnes dans l'export actuel est à vérifier (la copie lue datait de 2019).

## 6. Partie B — Temps de rotation net du risque

`temps_rotation_net = capital / (gain annuel − pertes annuelles attendues)`

C'est l'inverse du rendement net du risque que P4 calcule déjà (`P4`). Aucun calcul nouveau, seulement une présentation.

Trois règles :

1. **Pas de double compte.** La mortalité de fond de l'IGN contient déjà une partie des morts par sécheresse et par maladie. Elle ne s'ajoute pas telle quelle à l'aléa `secheresse_sanitaire` de P4. La décision 6 fait de cette mortalité un **calage** des paramètres de P4, pas un terme en plus : s'y tenir.
2. **Volume et valeur séparés.** Un bois sinistré perd plus en valeur qu'en volume. Les deux temps de rotation nets se calculent chacun avec sa part perdue.
3. **L'abroutissement à part.** Il touche les semis, pas le capital sur pied. Il reste dans P4 tel qu'il est, mais la documentation dit qu'il compromet le renouvellement plutôt qu'il n'allonge la rotation.

## 7. Partie C — Simulation

### 7.1 Principe

On tire un grand nombre d'histoires possibles. Dans chacune, année après année :

- la forêt produit son gain brut (somme sur les UGF de `capital × rendement brut × surface`) ;
- chaque aléa **systémique** survient ou non pour toute la forêt, avec sa probabilité annuelle ; s'il survient, toutes les UGF perdent leur perte de sinistre ;
- chaque aléa **localisé** survient ou non **UGF par UGF**, indépendamment ;
- on cumule gain moins pertes ; le temps de rotation de l'histoire est l'année où ce cumul atteint le capital de départ.

Tout vient de ce que P4 calcule déjà : capital, rendement brut, dommage par aléa et par UGF, `p_max`, portée. La perte de sinistre d'une UGF est celle de `p4_ruine_foret()`.

### 7.2 Sorties

- le temps de rotation sans aucun sinistre (borne basse) ;
- la **médiane** ;
- le temps de rotation au **seuil de prudence** choisi par le propriétaire (section 9, point 3) ;
- la part des histoires **sans aucun sinistre systémique** avant la fin de la rotation ;
- la médiane selon le nombre de sinistres systémiques subis (0, 1, 2, 3 et plus) ;
- la distribution complète, pour le graphique.

### 7.3 Illustration sur le jeu de référence de la spec 072

Calcul de la session du 2026-12-12 sur les cinq UGF fictives du § 10 de la spec 072 (468 000 € de capital), 200 000 histoires. **Illustration, pas valeurs de test** : elles dépendent du tirage.

| | Temps de rotation |
|---|---|
| Sans aucun sinistre (brut) | 26 ans |
| Net du risque, en moyenne (inverse de P4) | 38 ans |
| Médiane simulée | 37 ans |
| Une histoire sur dix fait mieux que | 27 ans |
| Une histoire sur dix fait pire que | 54 ans |
| Une histoire sur vingt fait pire que | 61 ans |

| Tempêtes ou sécheresses avant la fin de la rotation | Part des histoires | Rotation médiane |
|---|---|---|
| Aucune | 24 % | 27 ans |
| Une | 26 % | 33 ans |
| Deux | 19 % | 39 ans |
| Trois ou plus | 30 % | 45 ans et plus |

Distribution, qui est le graphique demandé en partie D :

| Temps de rotation | Part des histoires |
|---|---|
| 26 à 29 ans | 21,6 % |
| 30 à 34 ans | 22,6 % |
| 35 à 39 ans | 17,9 % |
| 40 à 44 ans | 13,2 % |
| 45 à 49 ans | 9,0 % |
| 50 à 54 ans | 6,0 % |
| 55 à 59 ans | 3,7 % |
| 60 à 69 ans | 3,8 % |
| 70 ans et plus | 2,1 % |

La forme est dissymétrique : un mur à gauche (on ne peut pas faire mieux que 26 ans), le plus gros des histoires entre 26 et 35 ans, puis une traîne qui s'étire au-delà de 70 ans.

Lecture : trois histoires sur quatre connaissent au moins un sinistre majeur avant que le capital ait tourné une fois, et chaque sinistre systémique ajoute environ six ans.

### 7.4 Hypothèses à afficher avec le résultat

Toutes simplifient, et toutes dans le même sens : la réalité est probablement plus dispersée.

- les années sont indépendantes, alors que les sécheresses s'enchaînent ;
- les aléas sont indépendants entre eux, alors qu'une sécheresse favorise l'incendie et les scolytes ;
- la croissance reste la même après un sinistre, alors qu'un peuplement abîmé pousse moins ;
- les prix ne bougent pas, alors qu'ils chutent après une tempête ;
- les probabilités sont constantes, alors que le climat les fait évoluer ;
- les paramètres de P4 sont provisoires (`provisoire: true`).

### 7.5 Contraintes de réalisation

- Graine fixée et rendue avec le résultat, pour qu'un même appel redonne les mêmes chiffres.
- Nombre d'histoires en paramètre ; le calcul de l'illustration prend moins d'une seconde en vectoriel.
- Aucune dépendance nouvelle : `stats` suffit.
- Horizon de simulation borné, et part des histoires qui n'atteignent pas la rotation rendue plutôt que tue.
- Résultat `NA` avec un statut quand P4 est `NA`, sans erreur.

## 8. Partie D — Le graphique et son explication (pendant vers nemetonshiny)

`nemeton` rend la distribution ; l'affichage relève de `nemetonshiny`, par un brief après la release du cœur. Ce que Pascal demande d'y voir :

- un **histogramme** des temps de rotation, par tranches de cinq ans ;
- trois repères sur l'axe : sans sinistre, médiane, seuil de prudence ;
- **la traîne visible**, sans la tronquer : une dernière tranche « 70 ans et plus » plutôt qu'un axe coupé ;
- une explication en trois phrases, du type : « Le cas le plus fréquent est meilleur que la moyenne. Mais une histoire sur cinq dépasse 45 ans, parce qu'une tempête ou une sécheresse emporte d'un coup plusieurs années de gain. Un propriétaire prudent raisonne sur la durée qu'il a neuf chances sur dix de tenir, pas sur la moyenne. » ;
- le tableau « nombre de sinistres, part des histoires, rotation médiane », qui dit d'où vient la traîne.

Vocabulaire : distinguer l'**aléa** (l'événement, sur lequel le forestier n'agit pas), la **vulnérabilité** (le score R), l'**enjeu** (le capital) et le **risque** (leur produit, la perte possible).

## 9. Choix laissés à Pascal

1. **Rattachement.** Parties A et B au lot 3 de la spec 076, parties C et D au lot 4 ; ou une spec à part.
2. **Filtre de l'accroissement de référence** (5.1) : **tranché par Pascal le 2026-12-12, les arbres sains, comme Max Bruciamacchie.** La session proposait la croissance moyenne de tous les arbres vivants ; elle n'est pas retenue.
3. **Seuil de prudence** par défaut. Proposition : 10 % (la durée tenue neuf fois sur dix), présenté comme une convention et réglable par le propriétaire, comme son taux. Pour mémoire, sur l'illustration : 44 ans à 25 %, 54 ans à 10 %, 61 ans à 5 %, 77 ans à 1 %.
4. **Volume, valeur, ou les deux.** Proposition : les deux, la valeur n'étant affichée que si la table 5.1 et une mercuriale par classe et qualité existent.
5. **Dépendance entre années et entre aléas.** Rester sur l'indépendance pour une première version, ou demander dès maintenant des années groupées ; aucune source n'est proposée ici pour les corrélations.
6. **Niveau.** Forêt entière seulement, ou aussi par bloc d'UGF au sens de la compensation.

## 10. Critères d'acceptation

- Sans aléa (toutes probabilités à zéro), la simulation redonne exactement `capital / gain`.
- Sur un grand nombre d'histoires, la moyenne du gain net simulé par an rejoint `gain − pertes attendues` de P4 à la tolérance du tirage.
- Un aléa systémique et un aléa localisé de même probabilité et de même perte totale donnent la même moyenne et des dispersions différentes : le test le vérifie.
- La même graine redonne les mêmes sorties.
- Le temps de rotation de référence en volume se recalcule à la main sur une UGF du jeu de test.
- La table d'accroissement par essence et classe, calculée sur les arbres sains, donne une production supérieure ou égale à celle de `ifn_production_ser()` sur une sylvoécorégion, et l'écart est rendu (une vraie donnée lue une fois avant la fusion, `docs/spec.md` § 5).
- Aucun chiffre de la section 7.3 ni de la section 5.2 n'est codé en dur.

## 11. Hors périmètre

- L'affichage : brief vers `nemetonshiny` après la release du cœur.
- Le temps de rotation mesuré entre deux inventaires : il découle de `bilan_valeur_risque()` et des placettes permanentes (`brief-nemeton-controle-afi-psdrf.md`).
- Le coefficient climatique sur la croissance, le test de crise et le tableau de regret : autres éléments du lot 4.
- La valeur potentielle et l'écriture du risque dans cette valeur : en attente de la réponse de Max Bruciamacchie au mail du 2026-12-06.
