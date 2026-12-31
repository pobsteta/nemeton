# Références — sources scientifiques et réglementaires

Bibliographie des sources de données et méthodes intégrées au package `nemeton`.

## Essences européennes — tolérances au repeuplement (spec 027)

Table `european_species_tolerances()` /
`inst/extdata/european_species_tolerances.csv`.

### Réglementaire (statut FRM)
- **Directive 1999/105/CE** du Conseil du 22 décembre 1999 concernant la
  commercialisation des matériels forestiers de reproduction — Annexe I
  (liste des essences réglementées).
- Proposition **COM(2023)415** de règlement FRM ; position du Parlement
  européen **A9-0142/2024** ; **accord politique du 8 décembre 2025** (ajouts
  Annexe I, non encore consolidés — statut `frm_2025`).

### Dendroflore / aires de répartition
- **San-Miguel-Ayanz, J., de Rigo, D., Caudullo, G., Houston Durrant, T.,
  Mauri, A. (eds.) (2016)**. *European Atlas of Forest Tree Species*.
  Publication Office of the European Union, Luxembourg.
- **Caudullo, G., Welk, E., San-Miguel-Ayanz, J. (2017)**. Chorological maps
  for the main European woody species. *Data in Brief* 12: 662–666.

### Tolérances écophysiologiques (axes sécheresse / ombre / engorgement)
- **Niinemets, Ü., Valladares, F. (2006)**. Tolerance to shade, drought, and
  waterlogging of temperate Northern Hemisphere trees and shrubs.
  *Ecological Monographs* 76(4): 521–547.
- **Münchinger, I. K. et al. (2023)** — tolérances hydriques.
- **Visakorpi, K. et al. (2024)** — les tolérances foliaires des semis ne
  prédisent pas toujours l'aire adulte (prudence d'usage).
- **EUFORGEN** — European Forest Genetic Resources Programme.
- **Valeurs indicatrices d'Ellenberg** (affinités écologiques).
- **ClimEssences** (RMT AFORCE) — compatibilité climatique des essences pour
  la France ; modèle IKS (sécheresse / froid hivernal / cumul de chaleur).
  <https://climessences.fr/>

### Prudence d'usage
1. La **provenance** prime souvent sur l'espèce.
2. Toujours **croiser avec la station** (sol, réserve en eau, exposition,
   altitude).
3. Les lignes `confidence = "faible"` (statut `atlas_jrc`) sont **dérivées par
   règle** — canevas de départ, à valider avant tout usage opérationnel.
4. La présence d'un taxon `invasif` dans la table **n'est pas une
   recommandation** de plantation.

## Références IFN par essence × sylvoécorégion (spec 040, lots 2-3)

Tables `inst/extdata/ifn_volume_essence_ser.csv` (volume **sur pied**, m³/ha) et
`inst/extdata/ifn_prelevement_essence_ser.csv` (**prélèvement**, m³/ha/an),
exposées par `ifn_volume_essence_ser()` / `ifn_volume_reference()` et
`ifn_prelevement_essence_ser()` / `ifn_taux_prelevement()`. Construites par
`data-raw/build_ifn_tables.R`.

### Source des données

**IGN — Inventaire forestier national français, Données brutes, campagnes
annuelles 2005 et suivantes**, <https://inventaire-forestier.ign.fr/dataIFN/>,
site consulté le 22/07/2026. Export **2005-2024** (le plus récent servi au
moment de la construction). **Licence Ouverte Etalab v2.0** — réutilisation
libre, citation demandée ci-dessus.

Les données sont téléchargées directement chez l'IGN par les fonctions
`ifn_campagne_disponible()` / `ifn_telecharger()` / `ifn_charger()`, réécrites
dans `nemeton` (`R/ifn_source.R`) — le package n'a **aucune dépendance** vers un
package tiers pour cela.

### Crédits méthodologiques

- **Max Bruciamacchie** (AgroParisTech Nancy) — méthode d'agrégation du volume
  par essence × SER, d'après `PPtools::CarteEssenceSer()`
  (<https://github.com/Bruciamacchie/PPtools>,
  <https://github.com/Bruciamacchie/DataForet>). Ces packages sont sous
  **GPL-2** ; autorisation explicite de reprise sous **GPL-3** donnée **par
  courriel le 22 juillet 2026**. La première version de la table a été
  construite depuis leurs `.rda` (campagnes 2005-2019) avant d'être refaite
  depuis la source IGN. La même autorisation couvre **tout `PPtools`** : les
  numéros de tarif Schaeffer par essence × SER (spec 062,
  `ifn_tarif_schaeffer_ser.csv`) reprennent `TarifFindSch()` et `TarifIFN()`,
  le tampon forestier `ExtractPlac()`.
- **Jérémy Borderieux** (AgroParisTech) — `FrenchNFIfindeR`
  (<https://github.com/Jeremy-borderieux/FrenchNFIfindeR>, **GPL-3**) : accès
  programmatique à l'export brut de l'IGN, et le raccord `(IDP, A)` entre ligne
  de revisite et ligne de première visite, sans lequel le prélèvement est
  inexploitable. La capacité est **réécrite** ici, pas importée — cf. les cinq
  différences documentées dans `?ifn_charger`.

### Part de houppier (spec 062)

- **Projet ANR EMERGE** — équations de volume tige et houppier bois fort,
  coefficients `ListTarEmerge` (version « mai2 ») du package **gftools**
  (Pascal Obstétar, GPL-3), extraits dans `inst/extdata/emerge_coefficients.csv` ;
  mêmes équations que `gftools::TarEmerge()` et que le tarif EMERGE de Marculus.
  Modèle, pas mesure : l'IFN ne mesure pas les branches.

### Contours communaux (spec 062)

- **Etalab — contours administratifs 2026**, `communes-100m`
  (<https://etalab-datasets.geo.data.gouv.fr/contours-administratifs/2026/>),
  dérivé d'**ADMIN EXPRESS** (IGN), Licence Ouverte : part de chaque commune
  dans chaque SER (`communes_ser.csv`).

### Méthode

- **Volume sur pied** — par placette et par essence, `somme(V × W)` sur les
  arbres vivants (`VEGET == "0"`), `W` étant le poids d'extrapolation à
  l'hectare du plan de sondage IFN.
- **Prélèvement** — arbres dont l'état à la revisite est `VEGET5 == "6"`
  (*coupé vidangé*). Le code `7` (*coupé non vidangé*) est **exclu** : ce bois
  reste en forêt et ne circule jamais sur la desserte.
- Trois échelons emboîtés dans la même table : **SER** (86), **GRECO** (première
  lettre du code SER) et **national**.

### Prudence d'usage
1. **Volume sur pied ≠ prélèvement.** Le premier est un *stock*, le second un
   *flux*. Ne pas substituer l'un à l'autre.
2. Le prélèvement décrit **ce qui a été récolté**, pas ce qu'il faudrait
   récolter. Dimensionner une desserte dessus suppose « la gestion continue
   comme avant ».
3. **Deux colonnes par table, à ne pas confondre** : `*_present` (moyenne sur
   les seules placettes où l'essence est présente — figure de peuplement) et
   `*_maille` (contribution de l'essence à la maille, moyennée sur *toutes* ses
   placettes — figure de ressource). L'écart atteint un facteur 150 sur le
   peuplier cultivé.
4. **Deux approximations assumées sur le prélèvement** : le volume récolté est
   celui mesuré à la *première* visite (l'arbre a crû avant d'être coupé ; 92 %
   des arbres coupés ont une telle mesure), et la récolte observée sur
   l'intervalle de 5 ans est divisée par 5 — c'est une moyenne, pas un
   calendrier.
5. **Profondeur d'échantillonnage très inégale.** Filtrer sur
   `n_plac_presence`, ou passer par les fonctions à cascade, qui descendent
   l'échelon SER → GRECO → national et **déclarent le niveau atteint**.
6. **Contrôle d'ordre de grandeur** : la somme du prélèvement national sur
   toutes les essences donne **2,84 m³/ha/an**, cohérent avec l'ordre de
   grandeur publié pour la récolte française. Un test le vérifie.
7. Millésime **2005-2024** : rejouer `data-raw/build_ifn_tables.R` pour
   actualiser — le script découvre seul la campagne la plus récente.

## Correspondance des codes essence (spec 040, D9)

Table `inst/extdata/ifn_espar_correspondance.csv` (193 lignes), exposée par
`ifn_espar_correspondance()` et `resoudre_espar()`.

- **Source** : référentiel `espar-cdref13.csv` de l'export IGN (Licence Ouverte
  Etalab v2.0), qui donne pour chaque `espar` le nom latin (`lib_cdref`).
- **Pivot** : le **nom latin**, croisé avec `ifn_volume_equations.csv`
  (codes P1 à quatre lettres) et `european_species_tolerances.csv` (codes
  snake-case). Jamais d'heuristique sur les libellés français.
- **Autonyme** : l'IGN descendant souvent au rang infraspécifique
  (*Picea abies* subsp. *abies*), l'appariement retient aussi la sous-espèce ou
  variété nominale, taxonomiquement équivalente à l'espèce.

### Prudence d'usage
1. **Couverture inégale par construction.** `code_p1` n'est renseigné que pour
   les essences présentes dans `ifn_volume_equations.csv` (20 sur 22 essences
   réelles) ; un `NA` signifie « pas de tarif IFN spécifique », pas « essence
   inconnue » — P1 bascule alors sur le genre.
2. **Pas de repli arbitraire.** Là où l'IGN ne publie que des variétés sans
   autonyme (*Pinus nigra* : *calabrica*, *corsicana*, *salzmannii*), la ligne
   reste `NA`. Idem pour les libellés non latins (`POSP`, « Populus cultive »).
3. **Zéros non significatifs** : les codes sont alignés sur la convention
   d'`ARBRE.csv` (`"09"`, pas `"9"`), afin qu'un code résolu apparie
   effectivement les tables `ifn_*_essence_ser`. Un test le verrouille.

### Correction apportée à une table préexistante
`ifn_volume_equations.csv` portait `PIME | Pinus menziesii` ; le douglas est
***Pseudotsuga* menziesii**. Corrigé le 22/07/2026. Le calcul de P1 n'était pas
affecté (`lookup_ifn_equation()` apparie sur le code), mais le nom scientifique
publié était erroné.

Audit 1.0 : la ligne `PIME` faisait doublon avec la ligne `PSME` (deux tarifs
Douglas divergents, a = 0,000044 contre 0,000045) et, prise en premier par le
pont, donnait `code_p1 = PIME` alors que tout le code emploie `PSME`
(`resoudre_espar("PSME")` rendait NA). Elle est supprimée ; `PSME` est le seul
code Douglas de `ifn_volume_equations.csv`, `wood_density.csv`,
`productivity_tables.csv` et `ifn_espar_correspondance.csv`. La ligne conservée
est celle que P1 consommait déjà : aucun des deux tarifs ne se rattache à une
publication IGN distincte (tous deux étiquetés `IFN_tarifs_2016`, tarif à
facteur de forme `V = a·D²·H`), garder `PSME` laisse P1 inchangé.

---

## SUFOSAT — coupes rases par Sentinel-1 (spec 030, indicateur T3)

### Référence de méthode
PLANELLS, Milena (CNES). 2024. *Suivi des forêts par satellite — Projet SuFoSat,
rapport final.* ADEME, contrat 2003C0077, 133 p. Coordination CESBIO
(Université Toulouse III), avec CNPF-IDF, DYNAFOR et GLOBEO.
En ligne : <https://librairie.ademe.fr/>.
Copie locale : `data-raw/references/sufosat Suivi des forets par satelite RF.pdf`.

La cartographie des coupes rases est la **tâche 2.3** (GLOBEO, p. 35-40) :
adaptation aux forêts tempérées de la méthode **TropiSCO** (<https://www.tropisco.org>),
elle-même publiée dans Bouvet et al. 2018, Mermoz et al. 2021 et Doblas et al. 2023.

### Méthode (résumé)
Détection des **ombres radar** apparaissant à la lisière entre forêt intacte et
coupe. Le rapport signal/bruit y est très bas, ce qui rend la détection peu
sensible aux conditions environnementales et à l'état du sol — là où les
méthodes optiques produisent des faux positifs et subissent les retards liés à
la couverture nuageuse. Pour chaque polygone :

1. détermination des orbites Sentinel-1 concernées, puis traitement **par orbite** ;
2. filtrage temporel de Quegan & Yu (2001) sur les images acquises autour de la
   date de coupe ;
3. **Radar Change Ratio** (Tanase et al. 2018) : rapport entre les 3 à 6 images
   suivant la date et 6 mois à 1 an d'images la précédant — la moyenne longue
   amortit le speckle et les effets saisonniers (perte de feuille) ;
4. détection d'anomalies dans un rayon de 500 m autour du centroïde, puis
   reconstruction en image d'anomalies cumulées ;
5. fusion des orbites.

### Limites documentées
- **Taille minimale de détection 0,1 ha**, pixel de 10 m.
- La méthode suppose des ombres, donc des **arbres de plus de 15 m** ; une part
  non négligeable des forêts françaises est plus basse. Les coupes franches y
  sont malgré tout détectées (perte de signal forte sur parcelles bien
  nettoyées), mais ces détections ne sont pas de vraies ombres et varient
  davantage dans le temps après la coupe.
- Validation sur 403 parcelles de peupliers photo-interprétées (Haute-Garonne,
  Grand-Est, Loire, 2017-2022) et 967 polygones dessinés manuellement (48 %
  feuillus, 52 % conifères), comparée à Hansen et al. 2013/2016.

### Prudence d'usage
Le cœur `nemeton` **consomme** le produit SUFOSAT, il ne le recalcule pas :
`indicateur_t3_coupes_rases()` prend en entrée les rasters `dates` (YYDDD) et
`proba` (%) publiés par le producteur. Reproduire la chaîne demanderait
l'archive Sentinel-1 GRD dense, une implémentation du filtrage multitemporel et
une recalibration des seuils sur des données de validation équivalentes — pour
dupliquer un produit déjà validé. La visionneuse Earth Engine
(<https://ee-sufosatclearcuts.projects.earthengine.app/view/sufosat-clearcuts-fr>)
sert à l'exploration visuelle ; l'accès aux données passe par le catalogue Theia
(collection STAC `sufosat`, cf. `inst/datasources/FR.json`).


## Production IFN par petits domaines — Fay-Herriot (spec 054, lot 1)

### Référence de méthode
Onwunji I.C., Vega C., Durrieu S., Korhonen L., Tokola T., Massey A., Cordonnier
T., Bouriaud O., Besic N., Belhoul S., Renaud J.-P. (2026). *Leveraging GEDI and
NFI to inform on forest productivity at the level of the management units.*
Annals of Forest Science 83:46. doi:10.1186/s13595-026-01358-2 (CC-BY 4.0).

Fay R.E., Herriot R.A. (1979). Estimates of income for small places: an
application of James-Stein procedures to census data. JASA 74:269-277.
Rao J.N.K., Molina I. (2015). *Small Area Estimation*, 2ᵉ éd., Wiley.

### Sources des données
- IGN, données brutes de l'inventaire forestier 2005-2024 (Licence Ouverte
  Etalab v2.0) ; variable `IR5` documentée dans `IGN_DB_doc_arbre.pdf` v2.4.
- IGN, *La production annuelle en volume*, édition 2024 (référence nationale
  5,4 m³/ha/an) ; *Méthodologie 2023* (recrutement à 7,5 cm, carottage
  partiel depuis 2014).
- Schwartz M. et al. (2023). FORMS-T, hauteur de canopée 2019-2024, Zenodo
  15489231 (CC-BY 4.0).
- Sylvoécorégions : couche `inrae:ser_l93` (WFS INRAE, IGN).
- Altitude : WMS IGN `ELEVATION.ELEVATIONGRIDCOVERAGE`.

### Prudence d'usage
La PV est calculée à forme et hauteur constantes : elle sous-estime la
production d'environ 20 % au niveau national (78 % de la référence IGN). La
valeur d'une UGF est celle de sa **SER**, pas de sa station. La colonne `nature`
distingue une estimation Fay-Herriot, une prédiction synthétique et une
estimation directe : seule la dernière est une pure mesure d'échantillon.

### Structure verticale et productivité (B2, spec 054 §7.5)
L'article d'Onwunji et al. (2026) montre que l'hétérogénéité de hauteur de la
canopée (écart-type du rh98 GEDI) explique la productivité à l'échelle des unités
territoriales ONF. Elle est aussi retenue par l'AIC dans les modèles Fay-Herriot
de PG et de PV du lot 1 (`h_sd`). C'est la justification empirique de la
composante CV(CHM) d'`indicateur_b2_structure()`. Voir aussi Cordonnier et al.
(2018) et Bouvier et al. (2015), cités par l'article.

### Prix du bois sur pied (P4, mission 118)
- France Bois Forêt, Observatoire économique (2026). *Indicateur 2026 du prix de vente
  des bois sur pied en forêt privée* (prix 2025).
  <https://franceboisforet.fr/wp-content/uploads/2026/05/FBF_PRIX_PIED_2026_11_web.pdf>.
  Réutilisation autorisée par France Bois Forêt (accord obtenu par Pascal Obstétar, 2026-11-29).
- Généré B. (2025). Les ventes de bois des forêts publiques en 2024. *Revue forestière
  française* 76(4), p. 380-389, annexe 1 (p. 388). CC BY 4.0.
  <https://revueforestierefrancaise.agroparistech.fr/article/download/9868/51332>.

Les chiffres sont annuels et provisoires. Ni le mélèze, ni les « autres » essences, ni les prix
bord de route ne sont repris : aucune source libre ne les donne en prix sur pied par essence.

### Segmentation LSMS d'une orthophoto (spec 051)
- Michel J., Youssefi D., Grizonnet M. (2015). Stable Mean-Shift Algorithm and Its
  Application to the Segmentation of Arbitrarily Large Remote Sensing Images. *IEEE
  Transactions on Geoscience and Remote Sensing* 53(2), p. 952-964.
  doi:10.1109/TGRS.2014.2330857.
- Orfeo ToolBox 9.1.1 (CNES, Apache-2.0), application `LargeScaleMeanShift`, dont
  `src/rust/src/meanshift.rs` et `R/houppiers_lsms_natif.R` sont un portage.
  <https://github.com/orfeotoolbox/OTB>. Licence et mentions : `inst/licenses/`.

## SAFRAN : SIM quotidienne (relais Météo-France)

Source : **Météo-France**, « Données changement climatique, SIM quotidienne »,
<https://www.data.gouv.fr/datasets/donnees-changement-climatique-sim-quotidienne>,
Licence Ouverte 2.0. Chaîne SAFRAN-ISBA-MODCOU, grille de 8 km (Lambert II
étendu), 1958 à aujourd'hui. Mêmes données que la collection `safran-isba`
servie par GéoSAS (INRAE), qui reste lue en premier. Unités : fichier
`SIM_QUOTIDIENNE_parametres.pdf` du même jeu.
