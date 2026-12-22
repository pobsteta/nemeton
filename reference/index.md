# Package index

## API stable

Couverte par le contrat d’API 1.0 (spec 057 §4.3) : une rupture passe
par une version majeure. Indicateurs, familles, NDP, normalisation,
chargeurs, echantillonnage et API consommee par nemetonshiny.

### Gestion des donnees

Creer et gerer les unites spatiales et les couches

- [`nemeton_units()`](https://pobsteta.github.io/nemeton/reference/nemeton_units.md)
  : Create nemeton_units object
- [`nemeton_layers()`](https://pobsteta.github.io/nemeton/reference/nemeton_layers.md)
  : Create nemeton_layers object
- [`massif_demo_units`](https://pobsteta.github.io/nemeton/reference/massif_demo_units.md)
  : Massif Demo - Example Forest Dataset
- [`massif_demo_layers()`](https://pobsteta.github.io/nemeton/reference/massif_demo_layers.md)
  : Load Massif Demo Spatial Layers

### Workflow principal

Fonctions principales pour le calcul d’indicateurs

- [`nemeton_compute()`](https://pobsteta.github.io/nemeton/reference/nemeton_compute.md)
  : Calculate Nemeton indicators for spatial units
- [`list_indicators()`](https://pobsteta.github.io/nemeton/reference/list_indicators.md)
  : List available indicators
- [`extract_indicator_value()`](https://pobsteta.github.io/nemeton/reference/extract_indicator_value.md)
  : Extract an indicator's value column from its result

### Table des familles d’indicateurs

Source canonique des 12 familles et de leurs indicateurs (codes, noms
FR/EN, colonnes produites, libelles). A lire depuis l’aval plutot que de
redeclarer la liste.

- [`indicator_families()`](https://pobsteta.github.io/nemeton/reference/indicator_families.md)
  : Indicator family table
- [`indicator_labels()`](https://pobsteta.github.io/nemeton/reference/indicator_labels.md)
  : Indicator table (long format)
- [`get_famille_col()`](https://pobsteta.github.io/nemeton/reference/get_famille_col.md)
  : Family score column name from family code
- [`get_famille_code()`](https://pobsteta.github.io/nemeton/reference/get_famille_code.md)
  : Family code from family score column name

### Famille C : Carbone & Vitalite

Stockage de carbone et vitalite de la vegetation

- [`indicateur_c1_biomasse()`](https://pobsteta.github.io/nemeton/reference/indicateur_c1_biomasse.md)
  : Carbon Stock via Biomass and Allometric Models (C1)
- [`indicateur_c2_ndvi()`](https://pobsteta.github.io/nemeton/reference/indicateur_c2_ndvi.md)
  : NDVI Mean and Trend Analysis (C2)

### Famille B : Biodiversite

Protection, diversite structurelle et connectivite ecologique

- [`indicateur_b1_protection()`](https://pobsteta.github.io/nemeton/reference/indicateur_b1_protection.md)
  : Calculate Protected Area Coverage (B1)
- [`indicateur_b2_structure()`](https://pobsteta.github.io/nemeton/reference/indicateur_b2_structure.md)
  : Calculate Structural Diversity (B2)
- [`indicateur_b3_connectivite()`](https://pobsteta.github.io/nemeton/reference/indicateur_b3_connectivite.md)
  : Calculate Ecological Connectivity (B3)
- [`indicateur_b4_div_spectrale()`](https://pobsteta.github.io/nemeton/reference/indicateur_b4_div_spectrale.md)
  : Indicator B4 — Spectral alpha diversity (family B)
- [`indicateur_b5_stratification()`](https://pobsteta.github.io/nemeton/reference/indicateur_b5_stratification.md)
  : B5: Vertical stratification from the LiDAR point cloud
- [`simulate_density_sensitivity()`](https://pobsteta.github.io/nemeton/reference/simulate_density_sensitivity.md)
  : Sensitivity of B5 to the density of the LiDAR point cloud

### Famille W : Regulation de l’eau

Regulation hydrologique et zones humides

- [`indicateur_w1_reseau()`](https://pobsteta.github.io/nemeton/reference/indicateur_w1_reseau.md)
  : Hydrographic Network Density (W1)
- [`indicateur_w2_zones_humides()`](https://pobsteta.github.io/nemeton/reference/indicateur_w2_zones_humides.md)
  : Wetland Coverage (W2)
- [`indicateur_w3_humidite()`](https://pobsteta.github.io/nemeton/reference/indicateur_w3_humidite.md)
  : Topographic Wetness Index (W3)

### Famille A : Air & Microclimat

Couverture arboree et qualite de l’air

- [`indicateur_a1_couverture()`](https://pobsteta.github.io/nemeton/reference/indicateur_a1_couverture.md)
  : Calculate Tree Coverage Buffer Index (A1)
- [`indicateur_a2_qualite_air()`](https://pobsteta.github.io/nemeton/reference/indicateur_a2_qualite_air.md)
  : Calculate Air Quality Index (A2)

### Famille F : Fertilite des sols

Qualite du sol et risque d’erosion

- [`indicateur_f1_fertilite()`](https://pobsteta.github.io/nemeton/reference/indicateur_f1_fertilite.md)
  : Soil Fertility Class (F1)
- [`indicateur_f2_erosion()`](https://pobsteta.github.io/nemeton/reference/indicateur_f2_erosion.md)
  : Soil Fertility Index (F2)

### Famille L : Paysage

Structure du paysage et connectivite

- [`indicateur_l1_effet_lisiere()`](https://pobsteta.github.io/nemeton/reference/indicateur_l1_effet_lisiere.md)
  : Sylvosphere - Edge Effect (L1)
- [`indicateur_l2_morcellement()`](https://pobsteta.github.io/nemeton/reference/indicateur_l2_morcellement.md)
  : Landscape Fragmentation (L2)
- [`indicateur_l3_het_spectrale()`](https://pobsteta.github.io/nemeton/reference/indicateur_l3_het_spectrale.md)
  : Indicator L3 — Spectral beta diversity / landscape heterogeneity
  (family L)

### Famille T : Dynamique temporelle

Anciennete des peuplements, changements d’occupation et vitalite
dynamique

- [`indicateur_t1_anciennete()`](https://pobsteta.github.io/nemeton/reference/indicateur_t1_anciennete.md)
  : Calculate Stand Age Index (T1)
- [`indicateur_t2_changement()`](https://pobsteta.github.io/nemeton/reference/indicateur_t2_changement.md)
  : Calculate Canopy Stability (T2)
- [`indicateur_t3_coupes_rases()`](https://pobsteta.github.io/nemeton/reference/indicateur_t3_coupes_rases.md)
  : Calculate Clear-cut Pressure Index (T3)
- [`indicateur_t4_vitalite()`](https://pobsteta.github.io/nemeton/reference/indicateur_t4_vitalite.md)
  : Calculate dynamic vitality (T4)

### Famille R : Risques & Resilience

Vulnerabilite aux incendies, tempetes et secheresse

- [`indicateur_r1_feu()`](https://pobsteta.github.io/nemeton/reference/indicateur_r1_feu.md)
  : Calculate Fire Risk Index (R1)
- [`indicateur_r2_tempete()`](https://pobsteta.github.io/nemeton/reference/indicateur_r2_tempete.md)
  : Calculate Storm Vulnerability Index (R2)
- [`indicateur_r3_secheresse()`](https://pobsteta.github.io/nemeton/reference/indicateur_r3_secheresse.md)
  : Calculate Drought Stress Index (R3)
- [`indicateur_r4_abroutissement()`](https://pobsteta.github.io/nemeton/reference/indicateur_r4_abroutissement.md)
  : Calculate Game Browsing Pressure Index (R4)
- [`indicateur_r5_deperissement()`](https://pobsteta.github.io/nemeton/reference/indicateur_r5_deperissement.md)
  : Compute the R5 dieback indicator (unified FORDEAD / RECONFORT)
- [`compute_game_pressure_index()`](https://pobsteta.github.io/nemeton/reference/compute_game_pressure_index.md)
  : Compute Game Browsing Pressure Index by Department
- [`download_hunting_data()`](https://pobsteta.github.io/nemeton/reference/download_hunting_data.md)
  : Download Hunting Statistics from data.gouv.fr
- [`get_game_pressure_raster()`](https://pobsteta.github.io/nemeton/reference/get_game_pressure_raster.md)
  : Get Game Pressure Raster for R4 Indicator

### Famille S : Social & Usages

Distance routes, distance bati et proximite population

- [`indicateur_s1_routes()`](https://pobsteta.github.io/nemeton/reference/indicateur_s1_routes.md)
  : S1: Distance to Roads Indicator
- [`indicateur_s2_bati()`](https://pobsteta.github.io/nemeton/reference/indicateur_s2_bati.md)
  : S2: Distance to Buildings Indicator
- [`indicateur_s3_population()`](https://pobsteta.github.io/nemeton/reference/indicateur_s3_population.md)
  : S3: Population Proximity Indicator

### Famille P : Production & Economie

Volume bois, productivite station et qualite bois d’oeuvre

- [`indicateur_p1_volume()`](https://pobsteta.github.io/nemeton/reference/indicateur_p1_volume.md)
  : P1: Standing Timber Volume Indicator

- [`indicateur_p2_station()`](https://pobsteta.github.io/nemeton/reference/indicateur_p2_station.md)
  : P2: Site Productivity Index Indicator

- [`indicateur_p3_qualite_bois()`](https://pobsteta.github.io/nemeton/reference/indicateur_p3_qualite_bois.md)
  : P3: Timber Quality Score Indicator

- [`indicateur_p4_rendement_net()`](https://pobsteta.github.io/nemeton/reference/indicateur_p4_rendement_net.md)
  : P4 - net yield after hazards (spec 072)

- [`p4_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_parametres.md)
  : Read and validate the P4 parameter file

- [`p4_valider_parametres()`](https://pobsteta.github.io/nemeton/reference/p4_valider_parametres.md)
  : Validate a P4 parameter list

- [`p4_prix_reference()`](https://pobsteta.github.io/nemeton/reference/p4_prix_reference.md)
  : Reference prices of standing timber, by species (P4)

- [`p4_prix_par_essence()`](https://pobsteta.github.io/nemeton/reference/p4_prix_par_essence.md)
  : Named price vector for the P4 parameters

- [`p4_synthese_foret()`](https://pobsteta.github.io/nemeton/reference/p4_synthese_foret.md)
  : P4 summary at forest scale (spec 072, section 7)

- [`p4_ruine_foret()`](https://pobsteta.github.io/nemeton/reference/p4_ruine_foret.md)
  : Ruin risk at forest scale (spec 072, section 7 bis)

- [`p4_pareto()`](https://pobsteta.github.io/nemeton/reference/p4_pareto.md)
  : Pareto status of units on P4 and chosen axes (spec 072, section 8)

- [`p4_selectionner_axes()`](https://pobsteta.github.io/nemeton/reference/p4_selectionner_axes.md)
  : Choose the axes to cross with P4 (spec 072, section 8)

- [`p4_regles_actions()`](https://pobsteta.github.io/nemeton/reference/p4_regles_actions.md)
  : Read and validate the P4 action rules

- [`p4_valider_regles_actions()`](https://pobsteta.github.io/nemeton/reference/p4_valider_regles_actions.md)
  : Validate a P4 rules list

- [`p4_actions_candidates()`](https://pobsteta.github.io/nemeton/reference/p4_actions_candidates.md)
  :

  Candidate actions per unit from the P4 diagnosis (spec 072,
  `actions.md`)

- [`p4_options()`](https://pobsteta.github.io/nemeton/reference/p4_options.md)
  :

  Costed options per unit: keep, intervene, convert (spec 072,
  `actions.md`)

- [`p4_prioriser()`](https://pobsteta.github.io/nemeton/reference/p4_prioriser.md)
  :

  Deterministic priority of the units (spec 072, `actions.md`, brief B5)

- [`p4_contexte_llm()`](https://pobsteta.github.io/nemeton/reference/p4_contexte_llm.md)
  : Structured context for the language-model stage (spec 072, brief B7)

- [`volume_mobilisable()`](https://pobsteta.github.io/nemeton/reference/volume_mobilisable.md)
  : Mobilisable timber volume for road-network sizing

### References IFN par essence x sylvoecoregion (spec 040)

Volume sur pied et prelevement issus de l’inventaire forestier national,
avec cascade de repli SER -\> GRECO -\> national declarant le niveau
atteint

- [`ifn_volume_essence_ser()`](https://pobsteta.github.io/nemeton/reference/ifn_volume_essence_ser.md)
  : IFN standing volume by species and sylvoecoregion

- [`ifn_volume_reference()`](https://pobsteta.github.io/nemeton/reference/ifn_volume_reference.md)
  : Reference standing volume, with a SER -\> GRECO -\> national
  fallback

- [`ifn_prelevement_essence_ser()`](https://pobsteta.github.io/nemeton/reference/ifn_prelevement_essence_ser.md)
  : IFN harvest by species and sylvoecoregion

- [`ifn_taux_prelevement()`](https://pobsteta.github.io/nemeton/reference/ifn_taux_prelevement.md)
  : Reference harvest rate, with a SER -\> GRECO -\> national fallback

- [`ifn_espar_correspondance()`](https://pobsteta.github.io/nemeton/reference/ifn_espar_correspondance.md)
  : Species-code correspondence across the project's three nomenclatures

- [`resoudre_espar()`](https://pobsteta.github.io/nemeton/reference/resoudre_espar.md)
  :

  Resolve any species code to the IFN `espar` code

- [`resoudre_espar_bdforet()`](https://pobsteta.github.io/nemeton/reference/resoudre_espar_bdforet.md)
  : ESPAR code of a BD Forêt essence label

- [`infradensite_espar()`](https://pobsteta.github.io/nemeton/reference/infradensite_espar.md)
  : Basic wood density (infradensity) of IFN species

- [`completer_volume_ifn()`](https://pobsteta.github.io/nemeton/reference/completer_volume_ifn.md)
  : Fill missing P1 volumes with the IFN regional reference

### Production IFN par petits domaines (Fay-Herriot)

Production biologique recalculee depuis les donnees brutes IFN (IR5),
par sylvoecoregion et campagne, estimee par Fay-Herriot avec son
incertitude (spec 054, ADR-016)

- [`estimer_fay_herriot()`](https://pobsteta.github.io/nemeton/reference/estimer_fay_herriot.md)
  : Fay-Herriot area-level estimator (EBLUP and its MSE)
- [`ifn_production_ser()`](https://pobsteta.github.io/nemeton/reference/ifn_production_ser.md)
  : IFN biological production by sylvoecoregion and campaign
- [`ifn_production_reference()`](https://pobsteta.github.io/nemeton/reference/ifn_production_reference.md)
  : Reference biological production to apply to a stand
- [`ifn_production_domaines()`](https://pobsteta.github.io/nemeton/reference/ifn_production_domaines.md)
  : IFN production of user-defined domains
- [`ifn_covariables_domaines()`](https://pobsteta.github.io/nemeton/reference/ifn_covariables_domaines.md)
  : Covariates of user-defined domains for the IFN production model
- [`ifn_taux_prelevement_production()`](https://pobsteta.github.io/nemeton/reference/ifn_taux_prelevement_production.md)
  : Harvest to production ratio by sylvoecoregion
- [`ecart_croissance_libre()`](https://pobsteta.github.io/nemeton/reference/ecart_croissance_libre.md)
  : Compare a stand with the same stand left to grow freely
- [`ifn_accroissement_diametre()`](https://pobsteta.github.io/nemeton/reference/ifn_accroissement_diametre.md)
  : IFN diameter increment by species and diameter class (healthy trees)
- [`ifn_mortalite()`](https://pobsteta.github.io/nemeton/reference/ifn_mortalite.md)
  : IFN mortality by species and SER, from the revisit state of the
  trees
- [`localiser_ser()`](https://pobsteta.github.io/nemeton/reference/localiser_ser.md)
  : Attach each unit to its sylvoecoregion (SER)

### Acces aux donnees brutes IFN

Telechargement et chargement de l’export annuel de l’IGN (Licence
Ouverte Etalab v2.0)

- [`ifn_campagne_disponible()`](https://pobsteta.github.io/nemeton/reference/ifn_campagne_disponible.md)
  : Latest available French NFI campaign
- [`ifn_telecharger()`](https://pobsteta.github.io/nemeton/reference/ifn_telecharger.md)
  : Download the raw French NFI export
- [`ifn_charger()`](https://pobsteta.github.io/nemeton/reference/ifn_charger.md)
  : Load raw French NFI tables

### Famille E : Energie & Climat

Potentiel bois-energie et evitement carbone

- [`indicateur_e1_bois_energie()`](https://pobsteta.github.io/nemeton/reference/indicateur_e1_bois_energie.md)
  : E1: Fuelwood Potential Indicator
- [`indicateur_e2_evitement()`](https://pobsteta.github.io/nemeton/reference/indicateur_e2_evitement.md)
  : E2: Carbon Emission Avoidance Indicator

### Famille N : Naturalite

Distance infrastructures, continuite forestiere et indice wilderness

- [`indicateur_n1_distance()`](https://pobsteta.github.io/nemeton/reference/indicateur_n1_distance.md)
  : N1: Infrastructure Distance Indicator
- [`indicateur_n2_continuite()`](https://pobsteta.github.io/nemeton/reference/indicateur_n2_continuite.md)
  : N2: Forest Continuity Indicator
- [`indicateur_n3_naturalite()`](https://pobsteta.github.io/nemeton/reference/indicateur_n3_naturalite.md)
  : N3: Composite Naturalness Index

### CHM et indice de station (spec 005)

Nettoyage d’un Canopy Height Model et estimation de l’indice de station
H0

- [`sanitize_chm()`](https://pobsteta.github.io/nemeton/reference/sanitize_chm.md)
  : Sanitize a Canopy Height Model raster
- [`extract_h_dom()`](https://pobsteta.github.io/nemeton/reference/extract_h_dom.md)
  : Extract dominant height from a CHM for a set of spatial units
- [`compute_site_index()`](https://pobsteta.github.io/nemeton/reference/compute_site_index.md)
  : Estimate the site index from a dominant height and a stand age
- [`list_site_index_species()`](https://pobsteta.github.io/nemeton/reference/list_site_index_species.md)
  : List species covered by the site-index curves
- [`read_site_index_curves()`](https://pobsteta.github.io/nemeton/reference/read_site_index_curves.md)
  : Read the site-index reference curves

### Houppiers (couche `houppier` de Marculus)

Segmentation des couronnes sur un MNH : une entite par houppier, avec la
hauteur de son apex, pour pre-remplir la hauteur d’une tige au martelage

- [`segment_houppiers()`](https://pobsteta.github.io/nemeton/reference/segment_houppiers.md)
  : Segment tree crowns on a Canopy Height Model

### Systeme NDP (Niveau De Precision)

Ponderation Fibonacci et confiance phi

- [`ndp_table()`](https://pobsteta.github.io/nemeton/reference/ndp_table.md)
  : NDP levels as a data.frame
- [`get_ndp_level()`](https://pobsteta.github.io/nemeton/reference/get_ndp_level.md)
  : Get NDP level configuration
- [`get_ndp_name()`](https://pobsteta.github.io/nemeton/reference/get_ndp_name.md)
  : Get NDP level name
- [`get_ndp_weight()`](https://pobsteta.github.io/nemeton/reference/get_ndp_weight.md)
  : Get NDP Fibonacci weight
- [`get_ndp_confidence()`](https://pobsteta.github.io/nemeton/reference/get_ndp_confidence.md)
  : Get NDP confidence ratio
- [`compute_general_index()`](https://pobsteta.github.io/nemeton/reference/compute_general_index.md)
  : Compute the general index (uniform NDP)
- [`compute_general_index_mixed()`](https://pobsteta.github.io/nemeton/reference/compute_general_index_mixed.md)
  : Compute general index with mixed NDP per indicator
- [`detect_ndp()`](https://pobsteta.github.io/nemeton/reference/detect_ndp.md)
  : Detect NDP level and ML augmentation from data
- [`canopy_provenance()`](https://pobsteta.github.io/nemeton/reference/canopy_provenance.md)
  : Canonical canopy-structure provenance from NDP augmented flags

### Configuration essences (ADR-007)

Classification d’essences par region biogeographique

- [`get_species_config()`](https://pobsteta.github.io/nemeton/reference/get_species_config.md)
  : Get species configuration for a region
- [`list_species_classes()`](https://pobsteta.github.io/nemeton/reference/list_species_classes.md)
  : Get species classes for a region
- [`list_species_regions()`](https://pobsteta.github.io/nemeton/reference/list_species_regions.md)
  : List available species regions
- [`map_bdforet_essence()`](https://pobsteta.github.io/nemeton/reference/map_bdforet_essence.md)
  : Map BD Foret essence to NMT species class
- [`map_oso_class()`](https://pobsteta.github.io/nemeton/reference/map_oso_class.md)
  : Map OSO class to possible NMT species classes
- [`get_allometric_key()`](https://pobsteta.github.io/nemeton/reference/get_allometric_key.md)
  : Get allometric key for a species class

### Sources de donnees (ADR-002)

Abstraction des sources par pays

- [`get_country_config()`](https://pobsteta.github.io/nemeton/reference/get_country_config.md)
  : Get country data source configuration
- [`get_data_source()`](https://pobsteta.github.io/nemeton/reference/get_data_source.md)
  : Get data source URL or configuration
- [`get_layer_service()`](https://pobsteta.github.io/nemeton/reference/get_layer_service.md)
  : Get service URL for a layer
- [`get_national_crs()`](https://pobsteta.github.io/nemeton/reference/get_national_crs.md)
  : Get national CRS for a country
- [`get_metric_crs()`](https://pobsteta.github.io/nemeton/reference/get_metric_crs.md)
  : Get metric CRS for a country
- [`get_storage_crs()`](https://pobsteta.github.io/nemeton/reference/get_storage_crs.md)
  : Get storage CRS (pan-European)
- [`list_countries()`](https://pobsteta.github.io/nemeton/reference/list_countries.md)
  : List available countries

### Analyse temporelle

Analyse multi-periodes et detection de changements

- [`nemeton_temporal()`](https://pobsteta.github.io/nemeton/reference/nemeton_temporal.md)
  : Create Multi-Period Temporal Dataset
- [`calculate_change_rate()`](https://pobsteta.github.io/nemeton/reference/calculate_change_rate.md)
  : Calculate Change Rates Between Periods

### Analyse inter-familles

Correlations et hotspots multi-criteres

- [`compute_family_correlations()`](https://pobsteta.github.io/nemeton/reference/compute_family_correlations.md)
  : Compute Correlation Matrix Between Family Indices
- [`identify_hotspots()`](https://pobsteta.github.io/nemeton/reference/identify_hotspots.md)
  : Identify Multi-Criteria Hotspots
- [`plot_correlation_matrix()`](https://pobsteta.github.io/nemeton/reference/plot_correlation_matrix.md)
  : Plot Correlation Matrix Heatmap

### Analyse multi-criteres avancee

Optimisation Pareto, clustering et trade-offs

- [`identify_pareto_optimal()`](https://pobsteta.github.io/nemeton/reference/identify_pareto_optimal.md)
  : Identify Pareto Optimal Solutions
- [`cluster_parcels()`](https://pobsteta.github.io/nemeton/reference/cluster_parcels.md)
  : Cluster Parcels by Multi-Family Profiles
- [`plot_tradeoff()`](https://pobsteta.github.io/nemeton/reference/plot_tradeoff.md)
  : Plot Trade-off Analysis Between Two Objectives

### Normalisation & Agregation

Transformer et combiner les indicateurs

- [`normalize_indicators()`](https://pobsteta.github.io/nemeton/reference/normalize_indicators.md)
  : Normalize indicator values
- [`normalize_indicator()`](https://pobsteta.github.io/nemeton/reference/normalize_indicator.md)
  : Normalize a single indicator to 0-100 scale
- [`create_composite_index()`](https://pobsteta.github.io/nemeton/reference/create_composite_index.md)
  : Create composite index from multiple indicators
- [`create_family_index()`](https://pobsteta.github.io/nemeton/reference/create_family_index.md)
  : Create Family Composite Indices
- [`aggregate_family_scores()`](https://pobsteta.github.io/nemeton/reference/aggregate_family_scores.md)
  : Aggregate family scores over a set of units
- [`invert_indicator()`](https://pobsteta.github.io/nemeton/reference/invert_indicator.md)
  : Invert indicator values
- [`migrer_colonnes_l()`](https://pobsteta.github.io/nemeton/reference/migrer_colonnes_l.md)
  : Rename legacy landscape (L) columns

### Visualisation

Cartes et graphiques

- [`plot_indicators_map()`](https://pobsteta.github.io/nemeton/reference/plot_indicators_map.md)
  : Create thematic maps for indicators
- [`plot_comparison_map()`](https://pobsteta.github.io/nemeton/reference/plot_comparison_map.md)
  : Create comparison map (before/after or scenarios)
- [`plot_difference_map()`](https://pobsteta.github.io/nemeton/reference/plot_difference_map.md)
  : Create difference map (change visualization)
- [`nemeton_radar()`](https://pobsteta.github.io/nemeton/reference/nemeton_radar.md)
  : Create radar chart for indicator profile
- [`plot_temporal_trend()`](https://pobsteta.github.io/nemeton/reference/plot_temporal_trend.md)
  : Plot Temporal Trend (Time-Series)
- [`plot_temporal_heatmap()`](https://pobsteta.github.io/nemeton/reference/plot_temporal_heatmap.md)
  : Plot Temporal Heatmap

### Internationalisation

Support multi-langues

- [`nemeton_set_language()`](https://pobsteta.github.io/nemeton/reference/nemeton_set_language.md)
  : Set language manually

### Methodes S3

Methodes print et summary pour les objets nemeton

- [`print(`*`<nemeton_units>`*`)`](https://pobsteta.github.io/nemeton/reference/print.nemeton_units.md)
  : Print method for nemeton_units
- [`print(`*`<nemeton_layers>`*`)`](https://pobsteta.github.io/nemeton/reference/print.nemeton_layers.md)
  : Print method for nemeton_layers
- [`print(`*`<nemeton_temporal>`*`)`](https://pobsteta.github.io/nemeton/reference/print.nemeton_temporal.md)
  : Print Method for nemeton_temporal Objects
- [`summary(`*`<nemeton_units>`*`)`](https://pobsteta.github.io/nemeton/reference/summary.nemeton_units.md)
  : Summary method for nemeton_units
- [`summary(`*`<nemeton_layers>`*`)`](https://pobsteta.github.io/nemeton/reference/summary.nemeton_layers.md)
  : Summary method for nemeton_layers
- [`summary(`*`<nemeton_temporal>`*`)`](https://pobsteta.github.io/nemeton/reference/summary.nemeton_temporal.md)
  : Summary Method for nemeton_temporal Objects

### Utilitaires

Fonctions de traitement parallele

- [`smart_map()`](https://pobsteta.github.io/nemeton/reference/smart_map.md)
  : Smart Map with Adaptive Parallelization
- [`get_global_cache_dir()`](https://pobsteta.github.io/nemeton/reference/get_global_cache_dir.md)
  : Get global shared cache directory
- [`get_family_name()`](https://pobsteta.github.io/nemeton/reference/get_family_name.md)
  : Get Family Name from Code

### Indicateurs microclimatiques et climatiques

A3, A4, W4 et R6 lisent un objet `micro` precalcule ; A5 et R7 sont
conditionnes a leur source (LST, Tmin)

- [`indicateur_a3_microclimat()`](https://pobsteta.github.io/nemeton/reference/indicateur_a3_microclimat.md)
  : A3 — summer under-canopy maximum temperature (regeneration
  microclimate)
- [`indicateur_a4_tamponnement()`](https://pobsteta.github.io/nemeton/reference/indicateur_a4_tamponnement.md)
  : A4 — canopy thermal buffering (regeneration microclimate)
- [`indicateur_a5_rafraichissement()`](https://pobsteta.github.io/nemeton/reference/indicateur_a5_rafraichissement.md)
  : Calculate Urban Cooling Index (A5)
- [`indicateur_a6_pouvoir_tampon()`](https://pobsteta.github.io/nemeton/reference/indicateur_a6_pouvoir_tampon.md)
  : A6: Thermal buffering power from the microclimate slope raster
- [`indicateur_b6_refuge_microclimatique()`](https://pobsteta.github.io/nemeton/reference/indicateur_b6_refuge_microclimatique.md)
  : B6: Microclimatic refuge, area of cool patches of a minimal size
- [`indicateur_r6_sensibilite()`](https://pobsteta.github.io/nemeton/reference/indicateur_r6_sensibilite.md)
  : R6 — microsite climate sensitivity (heatwave vs average year)
- [`indicateur_r7_gel()`](https://pobsteta.github.io/nemeton/reference/indicateur_r7_gel.md)
  : Late-frost risk indicator (R7)
- [`indicateur_w4_vpd()`](https://pobsteta.github.io/nemeton/reference/indicateur_w4_vpd.md)
  : W4 — summer under-canopy vapour-pressure deficit (regeneration)
- [`a5_applicabilite()`](https://pobsteta.github.io/nemeton/reference/a5_applicabilite.md)
  : Can A5 urban cooling be computed here?
- [`climate_ombrothermic_indices()`](https://pobsteta.github.io/nemeton/reference/climate_ombrothermic_indices.md)
  : Gaussen-Bagnouls dry months and De Martonne aridity index

### Diversite spectrale

- [`compute_spectral_diversity()`](https://pobsteta.github.io/nemeton/reference/compute_spectral_diversity.md)
  : Compute spectral diversity rasters (alpha & beta) via biodivMapR

### Chargeurs de sources

Acquisition des couches publiques (WMS/WFS, COG, STAC, CDS)

- [`load_raster_source()`](https://pobsteta.github.io/nemeton/reference/load_raster_source.md)
  : Load a raster datasource as a SpatRaster
- [`load_theia_source()`](https://pobsteta.github.io/nemeton/reference/load_theia_source.md)
  : Load a THEIA datasource as a SpatRaster
- [`charger_forms_t_hauteurs()`](https://pobsteta.github.io/nemeton/reference/charger_forms_t_hauteurs.md)
  : Load a FORMS-T canopy-height time series over an area
- [`load_eobs_source()`](https://pobsteta.github.io/nemeton/reference/load_eobs_source.md)
  : Acquire E-OBS per-year summer fields (Tmax / precipitation) for an
  AOI
- [`eobs_cached_file()`](https://pobsteta.github.io/nemeton/reference/eobs_cached_file.md)
  : Path of the cached E-OBS daily series
- [`eobs_last_complete_year()`](https://pobsteta.github.io/nemeton/reference/eobs_last_complete_year.md)
  : Last complete year covered by an E-OBS version
- [`load_foret_ancienne_source()`](https://pobsteta.github.io/nemeton/reference/load_foret_ancienne_source.md)
  : Acquire the IGN historical-forest (~1850 état-major) layer for an
  AOI
- [`load_onf_parcelles_source()`](https://pobsteta.github.io/nemeton/reference/load_onf_parcelles_source.md)
  : Acquire the ONF public-forest parcel layer for an AOI
- [`load_insee_population_source()`](https://pobsteta.github.io/nemeton/reference/load_insee_population_source.md)
  : French population grid (INSEE Filosofi)
- [`get_datasource_product()`](https://pobsteta.github.io/nemeton/reference/get_datasource_product.md)
  : Get a sub-product of a multi-product datasource
- [`stac_search_s2()`](https://pobsteta.github.io/nemeton/reference/stac_search_s2.md)
  : Search Sentinel-2 L2A scenes via STAC
- [`theia_stac`](https://pobsteta.github.io/nemeton/reference/theia_stac.md)
  : THEIA STAC resolver
- [`theia_source_status()`](https://pobsteta.github.io/nemeton/reference/theia_source_status.md)
  : Report whether a THEIA datasource is usable over an AOI
- [`probe_ign_lidar_tiles()`](https://pobsteta.github.io/nemeton/reference/probe_ign_lidar_tiles.md)
  : Batch-probe a vector of IGN LiDAR HD tile URLs

### Projet : couches, MNT, CHM et LiDAR

- [`resolve_project_dem()`](https://pobsteta.github.io/nemeton/reference/resolve_project_layers.md)
  [`resolve_project_chm()`](https://pobsteta.github.io/nemeton/reference/resolve_project_layers.md)
  : Discover the best available DEM / CHM raster in a Nemeton project
- [`compute_dtm_chm_from_laz()`](https://pobsteta.github.io/nemeton/reference/compute_dtm_chm_from_laz.md)
  : Derive DTM and CHM rasters from IGN LiDAR HD point clouds
- [`traiter_nuage_points()`](https://pobsteta.github.io/nemeton/reference/traiter_nuage_points.md)
  : Derive DTM, DSM and CHM rasters from a point cloud
- [`get_ndp_augmented()`](https://pobsteta.github.io/nemeton/reference/get_ndp_augmented.md)
  : Extract augmentation flags from a detect_ndp() result
- [`run_memory_capped()`](https://pobsteta.github.io/nemeton/reference/run_memory_capped.md)
  : Run a heavy pipeline in a memory-capped child process
- [`capped_run_alive()`](https://pobsteta.github.io/nemeton/reference/capped_run_alive.md)
  : Is a capped run still alive?
- [`stop_memory_capped()`](https://pobsteta.github.io/nemeton/reference/stop_memory_capped.md)
  : Stop a capped run
- [`format_duration()`](https://pobsteta.github.io/nemeton/reference/format_duration.md)
  : Format a duration as hours, then minutes, then seconds

### Inventaire synthetique et croissance

Inventaire derive du CHM, densite maximale, derive de croissance

- [`ensure_inventory_fields()`](https://pobsteta.github.io/nemeton/reference/ensure_inventory_fields.md)
  : Fill in missing inventory fields from a CHM
- [`estimate_synthetic_inventory()`](https://pobsteta.github.io/nemeton/reference/estimate_synthetic_inventory.md)
  : Estimate a synthetic stand inventory per unit
- [`estimate_dq_from_hdom()`](https://pobsteta.github.io/nemeton/reference/estimate_dq_from_hdom.md)
  : Estimate a quadratic mean diameter from dominant height
- [`n_max_selfthinning()`](https://pobsteta.github.io/nemeton/reference/n_max_selfthinning.md)
  : Maximum stand density under self-thinning (Charru 2012)
- [`charru_selfthinning_table()`](https://pobsteta.github.io/nemeton/reference/charru_selfthinning_table.md)
  : Charru 2012 self-thinning coefficients table
- [`bai_drift_factor()`](https://pobsteta.github.io/nemeton/reference/bai_drift_factor.md)
  : Species BAI drift factor (Charru 2017)
- [`charru_bai_drift_table()`](https://pobsteta.github.io/nemeton/reference/charru_bai_drift_table.md)
  : Charru 2017 BAI drift lookup table
- [`site_index_reference_points()`](https://pobsteta.github.io/nemeton/reference/site_index_reference_points.md)
  : Published calibration points for the site-index curves
- [`enrich_parcels_bdforet()`](https://pobsteta.github.io/nemeton/reference/enrich_parcels_bdforet.md)
  : Enrich Parcels with BD Forêt V2 Data
- [`bdforet_v2_mapping()`](https://pobsteta.github.io/nemeton/reference/bdforet_v2_mapping.md)
  : BD Forêt v2 -\> CV context mapping
- [`map_tfv_to_species_class()`](https://pobsteta.github.io/nemeton/reference/map_tfv_to_species_class.md)
  : Map BD Forêt v2 TFV codes to NMT species classes
- [`units_add_species_from_raster()`](https://pobsteta.github.io/nemeton/reference/units_add_species_from_raster.md)
  : Add a dominant-species column from a classification raster
- [`build_foret_ancienne_mask()`](https://pobsteta.github.io/nemeton/reference/build_foret_ancienne_mask.md)
  : Build an ancient-forest polygon layer for N2 continuity

### Sols

- [`cec_to_fertility_score()`](https://pobsteta.github.io/nemeton/reference/cec_to_fertility_score.md)
  : Map SoilGrids CEC values to a 0-100 fertility score
- [`texture_to_fertility_score()`](https://pobsteta.github.io/nemeton/reference/texture_to_fertility_score.md)
  : Map soil texture to a 0-100 fertility score
- [`texture_to_erosion_resistance()`](https://pobsteta.github.io/nemeton/reference/texture_to_erosion_resistance.md)
  : Map soil texture to a 0-100 erosion-resistance score
- [`read_uts_fertility_table()`](https://pobsteta.github.io/nemeton/reference/read_uts_fertility_table.md)
  : Read the UTS → fertility crosswalk shipped with the package

### Echantillonnage et plans de placettes

- [`sampling_plan`](https://pobsteta.github.io/nemeton/reference/sampling_plan.md)
  : Sampling Plan Generator (GRTS + stratification)

- [`create_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_sampling_plan.md)
  : Generate a forest sampling plan (GRTS with graceful fallback)

- [`create_trend_sanitary_plan()`](https://pobsteta.github.io/nemeton/reference/create_trend_sanitary_plan.md)
  :

  Create a SANITARY plot plan on the multi-year `trend` (spec 025)

- [`create_validation_sampling_plan()`](https://pobsteta.github.io/nemeton/reference/create_validation_sampling_plan.md)
  : Create a validation sampling plan over an alert raster (spec 014 A3)

- [`plan_calibration_lidar()`](https://pobsteta.github.io/nemeton/reference/plan_calibration_lidar.md)
  : Draw the plan of a LiDAR calibration campaign

- [`compute_sample_size()`](https://pobsteta.github.io/nemeton/reference/compute_sample_size.md)
  : Sample size for a target relative error and a given CV

- [`cv_typology()`](https://pobsteta.github.io/nemeton/reference/cv_typology.md)
  : CV typology reference table

- [`cv_lookup()`](https://pobsteta.github.io/nemeton/reference/cv_lookup.md)
  : Read a CV value from the typology table

- [`cv_from_bdforet()`](https://pobsteta.github.io/nemeton/reference/cv_from_bdforet.md)
  : Compute an area-weighted CV from a BD Forêt v2 coverage

### Terrain : QGIS, QField et donnees de placettes

- [`field_schema`](https://pobsteta.github.io/nemeton/reference/field_schema.md)
  : Field Data Schema for QField Integration
- [`get_placette_schema()`](https://pobsteta.github.io/nemeton/reference/get_placette_schema.md)
  : Get the placette layer schema
- [`get_arbre_schema()`](https://pobsteta.github.io/nemeton/reference/get_arbre_schema.md)
  : Get the arbre layer schema
- [`qgis_export`](https://pobsteta.github.io/nemeton/reference/qgis_export.md)
  : QGIS Project Export
- [`create_qgis_project()`](https://pobsteta.github.io/nemeton/reference/create_qgis_project.md)
  : Create a QGIS project from a sampling plan
- [`qgis_import`](https://pobsteta.github.io/nemeton/reference/qgis_import.md)
  : QGIS Project Import and Aggregation
- [`import_qgis_gpkg()`](https://pobsteta.github.io/nemeton/reference/import_qgis_gpkg.md)
  : Read placettes + arbres layers from a field-returned GPKG
- [`validate_field_data()`](https://pobsteta.github.io/nemeton/reference/validate_field_data.md)
  : Validate field data against placette + arbre schemas
- [`tag_field_data_sources()`](https://pobsteta.github.io/nemeton/reference/tag_field_data_sources.md)
  : Tag an sf object with field-data NDP attributes
- [`attach_field_data_to_units()`](https://pobsteta.github.io/nemeton/reference/attach_field_data_to_units.md)
  : Attach per-plot field aggregates to a units sf
- [`aggregate_plot_metrics()`](https://pobsteta.github.io/nemeton/reference/aggregate_plot_metrics.md)
  : Compute per-plot aggregates from field data

### Series Sentinel-2 et zones de monitoring

Ingestion des scenes, series par pixel, zones et caches de suivi

- [`monitoring_ingest`](https://pobsteta.github.io/nemeton/reference/monitoring_ingest.md)
  : Sentinel-2 Time Series Ingestion (E6 monitoring)
- [`ingest_sentinel2_timeseries()`](https://pobsteta.github.io/nemeton/reference/ingest_sentinel2_timeseries.md)
  : Ingest a Sentinel-2 time series for the plots of a monitoring zone
- [`s2_source_resoudre()`](https://pobsteta.github.io/nemeton/reference/s2_source_resoudre.md)
  : Sentinel-2 source of a health-monitoring method
- [`s2_dossier_source()`](https://pobsteta.github.io/nemeton/reference/s2_dossier_source.md)
  : Source-specific folder of a health-monitoring cache or result
- [`s2_disposition_projet()`](https://pobsteta.github.io/nemeton/reference/s2_disposition_projet.md)
  : Tell which folder layout a project uses
- [`s2_dossiers_par_source()`](https://pobsteta.github.io/nemeton/reference/s2_dossiers_par_source.md)
  : Switch of the per-source folder layout
- [`s2_migrer_dossiers_source()`](https://pobsteta.github.io/nemeton/reference/s2_migrer_dossiers_source.md)
  : Migrate existing health-monitoring folders to the per-source layout
- [`s2_dossier_methode()`](https://pobsteta.github.io/nemeton/reference/s2_dossier_methode.md)
  : Folder of a health-monitoring method in the per-method layout
- [`s2_disposition_methode()`](https://pobsteta.github.io/nemeton/reference/s2_disposition_methode.md)
  : Tell whether a project uses the per-method folder layout
- [`s2_migrer_dossiers_methode()`](https://pobsteta.github.io/nemeton/reference/s2_migrer_dossiers_methode.md)
  : Migrate the health-monitoring folders to the per-method layout
- [`reconfort_resultat_existant()`](https://pobsteta.github.io/nemeton/reference/reconfort_resultat_existant.md)
  : Latest existing RECONFORT result of a zone and year
- [`reconfort_reprise_possible()`](https://pobsteta.github.io/nemeton/reference/reconfort_reprise_possible.md)
  : Can a RECONFORT run resume without re-ingesting Sentinel-2?
- [`build_ndvi_season_composite()`](https://pobsteta.github.io/nemeton/reference/build_ndvi_season_composite.md)
  : Season NDVI composite from cached Sentinel-2 scenes
- [`build_index_stack()`](https://pobsteta.github.io/nemeton/reference/build_index_stack.md)
  : Build a multi-temporal NDVI or NBR stack from cached Sentinel-2
  bands
- [`read_s2_band_raster()`](https://pobsteta.github.io/nemeton/reference/read_s2_band_raster.md)
  : Read a single cached Sentinel-2 band as a SpatRaster
- [`read_s2_band_stack()`](https://pobsteta.github.io/nemeton/reference/read_s2_band_stack.md)
  : Read a multi-temporal stack for one Sentinel-2 band
- [`extract_pixel_timeseries()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_timeseries.md)
  : Extract a per-pixel NDVI / NBR time series at one geographic point
- [`smooth_pixel_series()`](https://pobsteta.github.io/nemeton/reference/smooth_pixel_series.md)
  : Robustly smooth a per-pixel spectral series (spec 026)
- [`create_monitoring_zone()`](https://pobsteta.github.io/nemeton/reference/create_monitoring_zone.md)
  : Create a monitoring zone (geometry only, no placettes)
- [`register_monitoring_zone()`](https://pobsteta.github.io/nemeton/reference/register_monitoring_zone.md)
  : Register a monitoring zone and its plots in the database
- [`build_project_monitoring_zones()`](https://pobsteta.github.io/nemeton/reference/build_project_monitoring_zones.md)
  : Build a project's monitoring zones from UGF x BD Forêt v2 strata
- [`find_zone_by_project()`](https://pobsteta.github.io/nemeton/reference/find_zone_by_project.md)
  : Find the monitoring zone bound to a project UUID
- [`find_zones_by_project()`](https://pobsteta.github.io/nemeton/reference/find_zones_by_project.md)
  : List the monitoring zones bound to a project UUID
- [`prune_orphan_zone_caches()`](https://pobsteta.github.io/nemeton/reference/prune_orphan_zone_caches.md)
  : Remove cache directories of monitoring zones that no longer exist

### Base de donnees et verrous de projet

- [`db`](https://pobsteta.github.io/nemeton/reference/db.md) : Database
  Connection and Migration Helpers (E6 monitoring)
- [`db_connect()`](https://pobsteta.github.io/nemeton/reference/db_connect.md)
  : Connect to the monitoring database
- [`db_disconnect()`](https://pobsteta.github.io/nemeton/reference/db_disconnect.md)
  : Disconnect from the monitoring database
- [`db_migrate()`](https://pobsteta.github.io/nemeton/reference/db_migrate.md)
  : Apply pending SQL migrations
- [`project_lock_acquire()`](https://pobsteta.github.io/nemeton/reference/project_lock_acquire.md)
  : Acquire the edit lock on a project
- [`project_lock_heartbeat()`](https://pobsteta.github.io/nemeton/reference/project_lock_heartbeat.md)
  : Refresh the heartbeat on a held project lock
- [`project_lock_release()`](https://pobsteta.github.io/nemeton/reference/project_lock_release.md)
  : Release a project lock
- [`project_lock_status()`](https://pobsteta.github.io/nemeton/reference/project_lock_status.md)
  : Inspect the lock state of a project

## API experimentale

Peut changer a toute version, sans depreciation (spec 057 §4.3) : RAG,
biophysique Sentinel-2, suivi sanitaire FORDEAD / RECONFORT et sa
validation terrain, regeneration.

### UGF depuis le parcellaire ONF (spec 058)

Parcelles cadastrales de la foret publique, calage elastique de l’ONF,
proprietaires DGFiP

- [`construire_ugf_onf()`](https://pobsteta.github.io/nemeton/reference/construire_ugf_onf.md)
  : Build the management units (UGF) of a public forest from the
  cadastre
- [`caler_onf_sur_cadastre()`](https://pobsteta.github.io/nemeton/reference/caler_onf_sur_cadastre.md)
  : Rubber-sheet the ONF forest parcels onto cadastral boundaries
- [`load_parcelles_personnes_morales()`](https://pobsteta.github.io/nemeton/reference/load_parcelles_personnes_morales.md)
  : Parcels owned by legal entities (DGFiP), for one or more communes

### Inventaire video Groma (spec 061)

Placette circulaire mesuree par video au smartphone : GeoPackage de
terrain, numerotation, hauteurs par houppier, rapprochement provisoire
vers definitif, import et client du serveur Groma

- [`inventaire_video`](https://pobsteta.github.io/nemeton/reference/inventaire_video.md)
  : Video Inventory (Groma)
- [`schema_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/schema_inventaire_video.md)
  : Video inventory GeoPackage schema
- [`creer_projet_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/creer_projet_inventaire_video.md)
  : Create the video inventory field project
- [`numeroter_arbres()`](https://pobsteta.github.io/nemeton/reference/numeroter_arbres.md)
  : Number the trees of a circular plot (Groma rule)
- [`affecter_hauteur_houppier()`](https://pobsteta.github.io/nemeton/reference/affecter_hauteur_houppier.md)
  : Assign tree heights from segmented crowns
- [`rapprocher_arbres()`](https://pobsteta.github.io/nemeton/reference/rapprocher_arbres.md)
  : Reconcile provisional and definitive trees of one plot
- [`valider_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/valider_inventaire_video.md)
  : Validate a video inventory
- [`importer_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/importer_inventaire_video.md)
  : Import a video inventory into the project field data
- [`renvoyer_inventaire_video()`](https://pobsteta.github.io/nemeton/reference/renvoyer_inventaire_video.md)
  : Send video-inventory trees back to the field
- [`groma_etat_placettes()`](https://pobsteta.github.io/nemeton/reference/groma_etat_placettes.md)
  [`groma_telecharger_resultats()`](https://pobsteta.github.io/nemeton/reference/groma_etat_placettes.md)
  : Groma server client
- [`groma_envoyer_projet()`](https://pobsteta.github.io/nemeton/reference/groma_envoyer_projet.md)
  : Publish the video inventory QField project on the Groma server

### Tournee DEPERIS (echange deperis.gpkg avec Ramulus, mission 061)

Ecrire le fichier de depart d’une tournee de notation DEPERIS et
importer le paquet rendu par Ramulus (tout ou rien, rejouable, classe
recalculee)

- [`creer_tournee_deperis()`](https://pobsteta.github.io/nemeton/reference/creer_tournee_deperis.md)
  :

  Write the starting file of a DEPERIS round (`deperis.gpkg`)

- [`importer_deperis()`](https://pobsteta.github.io/nemeton/reference/importer_deperis.md)
  : Import a DEPERIS round returned by Ramulus

### Carte de station (contrat station-gradients-v1, mission 310)

Valider le contrat JSON d’une carte de station (GeoTIFF a bandes
nommees) et en faire la moyenne par UGF, avec la couverture.

- [`valider_station_gradients()`](https://pobsteta.github.io/nemeton/reference/valider_station_gradients.md)
  :

  Read and validate a `station-gradients-v1` contract

- [`moyenne_station_ugf()`](https://pobsteta.github.io/nemeton/reference/moyenne_station_ugf.md)
  : Mean of a station raster per management unit (UGF), with coverage

### Tarifs Schaeffer par essence x sylvoecoregion (spec 062)

Numeros de tarif Schaeffer calcules depuis les arbres IFN (methode
PPtools), par SER, GRECO et France, a l’echelle d’une foret, et export
des tables embarquees par Marculus

- [`numero_tarif_schaeffer()`](https://pobsteta.github.io/nemeton/reference/numero_tarif_schaeffer.md)
  [`volume_tarif_schaeffer()`](https://pobsteta.github.io/nemeton/reference/numero_tarif_schaeffer.md)
  : Schaeffer tariff number of a tree, and volume of a tariff
- [`calculer_tarifs_schaeffer()`](https://pobsteta.github.io/nemeton/reference/calculer_tarifs_schaeffer.md)
  : Schaeffer tariff numbers from IFN trees
- [`ifn_tarif_schaeffer_ser()`](https://pobsteta.github.io/nemeton/reference/ifn_tarif_schaeffer_ser.md)
  : IFN Schaeffer tariff numbers by species and ecoregion
- [`ifn_tarif_schaeffer_reference()`](https://pobsteta.github.io/nemeton/reference/ifn_tarif_schaeffer_reference.md)
  : Reference Schaeffer tariff number of a species (SER, GRECO, France)
- [`communes_ser()`](https://pobsteta.github.io/nemeton/reference/communes_ser.md)
  : Communes and their ecoregions
- [`tarif_schaeffer_local()`](https://pobsteta.github.io/nemeton/reference/tarif_schaeffer_local.md)
  : Schaeffer tariff numbers of a forest
- [`exporter_tarifs_marculus()`](https://pobsteta.github.io/nemeton/reference/exporter_tarifs_marculus.md)
  : Export the Schaeffer tariff tables for Marculus

### Valeur et risque (spec 076)

Lecture et validation du paquet de flux au contrat 1.0 (sommier,
Frictionless Data Package)

- [`lire_paquet_flux()`](https://pobsteta.github.io/nemeton/reference/lire_paquet_flux.md)
  : Read a flux package (contract 1.0 or 1.1)

- [`lire_deflateur_ipc()`](https://pobsteta.github.io/nemeton/reference/lire_deflateur_ipc.md)
  : Read the CPI deflator (spec 076)

- [`inventaire_depuis_projet()`](https://pobsteta.github.io/nemeton/reference/inventaire_depuis_projet.md)
  : Inventory table of the "Value & risk" tab, from a project's plots

- [`tarif_schaeffer_ifn()`](https://pobsteta.github.io/nemeton/reference/tarif_schaeffer_ifn.md)
  : Schaeffer tariff of the IFN as a volume function (spec 076, spec
  062)

- [`valider_inventaire_vr()`](https://pobsteta.github.io/nemeton/reference/valider_inventaire_vr.md)
  : Validate an inventory table (spec 076, section 7)

- [`bilan_valeur_risque()`](https://pobsteta.github.io/nemeton/reference/bilan_valeur_risque.md)
  : Value-and-risk balance sheet of a forest over a period

- [`production_valeur()`](https://pobsteta.github.io/nemeton/reference/production_valeur.md)
  : Value production of a forest (spec 076, lot 2)

- [`risque_valeur()`](https://pobsteta.github.io/nemeton/reference/risque_valeur.md)
  : Risk of a forest: lambda, d, loss given a disaster and the decision
  rule (spec 076, lot 3)

- [`temps_rotation_capital()`](https://pobsteta.github.io/nemeton/reference/temps_rotation_capital.md)
  : Capital rotation time, in volume and in value, gross and net of risk
  (spec 076, lot 3)

- [`temps_rotation_blocs()`](https://pobsteta.github.io/nemeton/reference/temps_rotation_blocs.md)
  : Capital rotation time by block of UGF (spec 076, lot 3)

- [`coefficient_climatique()`](https://pobsteta.github.io/nemeton/reference/coefficient_climatique.md)
  :

  Climate growth coefficient `k_climat` (spec 076, lot 4)

- [`vr_groupe_pi()`](https://pobsteta.github.io/nemeton/reference/vr_groupe_pi.md)
  : Price-drop group of a species code (spec 076, lot 4, D112)

- [`test_de_crise()`](https://pobsteta.github.io/nemeton/reference/test_de_crise.md)
  : Crisis test: a disaster and a price drop at the same time (spec 076,
  lot 4)

- [`simulation_rotation()`](https://pobsteta.github.io/nemeton/reference/simulation_rotation.md)
  : Simulation of the rotation time of the capital under hazards (spec
  076, lot 4)

- [`tableau_regret()`](https://pobsteta.github.io/nemeton/reference/tableau_regret.md)
  : Regret table between management options (spec 076, lot 4)

- [`bilan_elargi()`](https://pobsteta.github.io/nemeton/reference/bilan_elargi.md)
  : Extended balance sheet: carbon in euros and biodiversity without
  monetisation

### Modeles de fondation et N5 (spec 064)

Embeddings de modeles de fondation (AlphaEarth, fournis par le paquet
amont alphaearthnemeton) : resume par UGF, distance a une reference
regularisee Ledoit-Wolf, et indicateur conditionnel N5

- [`embeddings`](https://pobsteta.github.io/nemeton/reference/embeddings.md)
  : Foundation-model embeddings: generic per-unit tools (spec 064)
- [`embedding_summary()`](https://pobsteta.github.io/nemeton/reference/embedding_summary.md)
  : Summarise a pixel-embedding raster per spatial unit
- [`distance_reference()`](https://pobsteta.github.io/nemeton/reference/distance_reference.md)
  : Distance of embeddings to a reference set
- [`indicateur_n5_distance_reference()`](https://pobsteta.github.io/nemeton/reference/indicateur_n5_distance_reference.md)
  : N5: Distance to a low-disturbance reference (foundation-model
  embedding)
- [`aef_clusters()`](https://pobsteta.github.io/nemeton/reference/aef_clusters.md)
  : Fixed cluster dictionary of AlphaEarth embeddings (B4/L3 embedding
  mode)
- [`embedding_regress()`](https://pobsteta.github.io/nemeton/reference/embedding_regress.md)
  : Predict a stand variable from foundation-model embeddings (NDP 0)
- [`probe_indicator()`](https://pobsteta.github.io/nemeton/reference/probe_indicator.md)
  : What foundation models see: probe indicators with an embedding

### Itineraires sylvicoles (spec 065)

Catalogue d’itineraires source, admissibilite par UGF avec la raison de
chaque exclusion, comparaison qualitative ponderee par profil

- [`itineraires_catalogue()`](https://pobsteta.github.io/nemeton/reference/itineraires_catalogue.md)
  : Catalogue of silvicultural itineraries
- [`valider_catalogue_itineraires()`](https://pobsteta.github.io/nemeton/reference/valider_catalogue_itineraires.md)
  : Validate a catalogue of silvicultural itineraries
- [`itineraires_admissibles()`](https://pobsteta.github.io/nemeton/reference/itineraires_admissibles.md)
  : Admissible silvicultural itineraries per unit
- [`comparer_itineraires()`](https://pobsteta.github.io/nemeton/reference/comparer_itineraires.md)
  : Compare silvicultural itineraries under an actor profile
- [`profils_poids()`](https://pobsteta.github.io/nemeton/reference/profils_poids.md)
  : Family weights of the actor profiles
- [`effet_gestion()`](https://pobsteta.github.io/nemeton/reference/effet_gestion.md)
  : Effects of management estimated from the project's own units
- [`calibrer_finn()`](https://pobsteta.github.io/nemeton/reference/calibrer_finn.md)
  : Calibrate FINN on revisited plots
- [`predire_finn()`](https://pobsteta.github.io/nemeton/reference/predire_finn.md)
  : Predict basal area with a calibrated FINN model
- [`conformer_finn()`](https://pobsteta.github.io/nemeton/reference/conformer_finn.md)
  : Conformal residuals of a FINN calibration
- [`corriger_finn()`](https://pobsteta.github.io/nemeton/reference/corriger_finn.md)
  : Growth and recruitment correction of a FINN calibration
- [`surmortalite_finn()`](https://pobsteta.github.io/nemeton/reference/surmortalite_finn.md)
  : Excess mortality against a FINN baseline
- [`accroissement_hdom_finn()`](https://pobsteta.github.io/nemeton/reference/accroissement_hdom_finn.md)
  : Dominant-height increment expected by FINN
- [`simuler_itineraire()`](https://pobsteta.github.io/nemeton/reference/simuler_itineraire.md)
  : Simulate stand trajectories under a silvicultural itinerary
- [`densite_max_ifn()`](https://pobsteta.github.io/nemeton/reference/densite_max_ifn.md)
  : Maximum stand density by dominant species from inventory plots
- [`parametres_filiere_bois()`](https://pobsteta.github.io/nemeton/reference/parametres_filiere_bois.md)
  : Parameters of the wood chain for harvested carbon and substitution

### Corpus de connaissances et RAG

- [`rag`](https://pobsteta.github.io/nemeton/reference/rag.md) : RAG
  knowledge base for AI perspectives (E7 / spec 009)
- [`enable_rag()`](https://pobsteta.github.io/nemeton/reference/enable_rag.md)
  : Enable the RAG knowledge base schema (opt-in migration)
- [`embed_query()`](https://pobsteta.github.io/nemeton/reference/embed_query.md)
  : Embed a query string into a numeric vector
- [`ingest_knowledge_document()`](https://pobsteta.github.io/nemeton/reference/ingest_knowledge_document.md)
  : Ingest a document into the RAG knowledge base
- [`ingest_knowledge_reference()`](https://pobsteta.github.io/nemeton/reference/ingest_knowledge_reference.md)
  : Ingest a reference-only document into the RAG knowledge base
- [`retrieve_knowledge()`](https://pobsteta.github.io/nemeton/reference/retrieve_knowledge.md)
  : Retrieve the most relevant knowledge chunks for a query
- [`list_knowledge_documents()`](https://pobsteta.github.io/nemeton/reference/list_knowledge_documents.md)
  : List the documents in the RAG knowledge base
- [`delete_knowledge_document()`](https://pobsteta.github.io/nemeton/reference/delete_knowledge_document.md)
  : Delete a document and its chunks from the knowledge base
- [`format_citations()`](https://pobsteta.github.io/nemeton/reference/format_citations.md)
  : Format retrieved chunks as a citation block
- [`knowledge-corpus`](https://pobsteta.github.io/nemeton/reference/knowledge-corpus.md)
  : Knowledge-corpus manifest and ingestion orchestration (spec 009.2)
- [`build_knowledge_corpus()`](https://pobsteta.github.io/nemeton/reference/build_knowledge_corpus.md)
  : Build (or grow) the RAG knowledge base from the manifest
- [`knowledge_manifest_path()`](https://pobsteta.github.io/nemeton/reference/knowledge_manifest_path.md)
  : Resolve the path to the knowledge-corpus manifest
- [`knowledge_manifest_vocab()`](https://pobsteta.github.io/nemeton/reference/knowledge_manifest_vocab.md)
  : Controlled vocabularies for the knowledge-corpus manifest
- [`read_knowledge_manifest()`](https://pobsteta.github.io/nemeton/reference/read_knowledge_manifest.md)
  : Read the knowledge-corpus manifest
- [`write_knowledge_manifest()`](https://pobsteta.github.io/nemeton/reference/write_knowledge_manifest.md)
  : Write the knowledge-corpus manifest
- [`reset_knowledge_manifest()`](https://pobsteta.github.io/nemeton/reference/reset_knowledge_manifest.md)
  : Reset the writable knowledge manifest to the packaged corpus
- [`validate_knowledge_manifest()`](https://pobsteta.github.io/nemeton/reference/validate_knowledge_manifest.md)
  : Validate the knowledge-corpus manifest

### Variables biophysiques Sentinel-2 (spec 043)

Gouvernance de l’augmentation biophysique (LAI/fAPAR/FCOVER/CCC) dans le
systeme NDP ; production amont dans le package biophysnemeton

- [`biophys_gating()`](https://pobsteta.github.io/nemeton/reference/biophys_gating.md)
  : Gate the Sentinel-2 biophysical augmentation flag, per unit
- [`biophys_gating_thresholds()`](https://pobsteta.github.io/nemeton/reference/biophys_gating_thresholds.md)
  : Default gating thresholds for the Sentinel-2 biophysical
  augmentation
- [`lai_sentinel2()`](https://pobsteta.github.io/nemeton/reference/lai_sentinel2.md)
  : LAI from Sentinel-2 via PROSAIL inversion — NDP-0 canopy fallback
  (spec 033)
- [`biophysique_sentinel2()`](https://pobsteta.github.io/nemeton/reference/biophysique_sentinel2.md)
  : Biophysical variable from Sentinel-2 via PROSAIL inversion (spec
  042)

### Suivi sanitaire resineux — FORDEAD et alertes FAST (spec 008)

- [`fordead_pipeline`](https://pobsteta.github.io/nemeton/reference/fordead_pipeline.md)
  : FORDEAD Dieback Detection Pipeline (E6.c.1, spec 008)
- [`run_fordead_dieback()`](https://pobsteta.github.io/nemeton/reference/run_fordead_dieback.md)
  : Run the FORDEAD dieback detection pipeline on a monitoring zone
- [`fordead_python`](https://pobsteta.github.io/nemeton/reference/fordead_python.md)
  : FORDEAD Python Environment Helpers (E6.c.1, spec 008)
- [`fordead_postprocess`](https://pobsteta.github.io/nemeton/reference/fordead_postprocess.md)
  : FORDEAD Post-Processing: Rasters to Alert Clusters (E6.c.2, spec
  008)
- [`classify_disturbance()`](https://pobsteta.github.io/nemeton/reference/classify_disturbance.md)
  : Tag each alert with the disturbance type it most likely reflects
  (G2)
- [`list_alerts()`](https://pobsteta.github.io/nemeton/reference/list_alerts.md)
  : List alerts of a zone with G1 default filtering
- [`FORDEAD_CLASSES`](https://pobsteta.github.io/nemeton/reference/FORDEAD_CLASSES.md)
  : Canonical ordered FORDEAD anomaly classes
- [`FORDEAD_CONFIDENCE_WEIGHTS`](https://pobsteta.github.io/nemeton/reference/FORDEAD_CONFIDENCE_WEIGHTS.md)
  : Confidence weights from the ONF/DSF FORDEAD validation report
- [`fordead_alert_mask()`](https://pobsteta.github.io/nemeton/reference/fordead_alert_mask.md)
  : Extract an alert mask from a categorical 0-4 raster (spec 014 A1)
- [`read_fordead_dieback_mask()`](https://pobsteta.github.io/nemeton/reference/read_fordead_dieback_mask.md)
  : Read the FORDEAD dieback classified raster for a zone
- [`read_fordead_layer()`](https://pobsteta.github.io/nemeton/reference/read_fordead_layer.md)
  : Read an auxiliary FORDEAD diagnostic raster (model bundle)
- [`fordead_pixel_series`](https://pobsteta.github.io/nemeton/reference/fordead_pixel_series.md)
  : FORDEAD pixel CRSWIR diagnostic (spec 008 section 14.4, L2)
- [`read_fordead_pixel_series()`](https://pobsteta.github.io/nemeton/reference/read_fordead_pixel_series.md)
  : Read the FORDEAD CRSWIR pixel diagnostic series
- [`FORDEAD_VALIDITY_DEPARTMENTS`](https://pobsteta.github.io/nemeton/reference/FORDEAD_VALIDITY_DEPARTMENTS.md)
  : Department codes covered by the FORDEAD calibration validity zone
- [`FORDEAD_VALIDITY_SPECIES`](https://pobsteta.github.io/nemeton/reference/FORDEAD_VALIDITY_SPECIES.md)
  : Conifer species considered valid by the FORDEAD calibration
- [`load_fordead_validity_zones()`](https://pobsteta.github.io/nemeton/reference/load_fordead_validity_zones.md)
  : Load the FORDEAD validity zones layer
- [`check_fordead_validity()`](https://pobsteta.github.io/nemeton/reference/check_fordead_validity.md)
  : Check whether an AOI lies within the FORDEAD calibration domain
- [`r5_applicabilite()`](https://pobsteta.github.io/nemeton/reference/r5_applicabilite.md)
  : Can R5 dieback be computed here, and by which method?
- [`compute_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/compute_fast_alert_mask.md)
  : Compute and persist a FAST alert mask on the 0-4 categorical scale
- [`read_fast_alert_mask()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_mask.md)
  : Read the most recent FAST alert mask for a monitoring zone
- [`read_fast_alert_raster()`](https://pobsteta.github.io/nemeton/reference/read_fast_alert_raster.md)
  : FAST alert raster at native S2 pixel resolution (spec 013)
- [`extract_pixel_trend()`](https://pobsteta.github.io/nemeton/reference/extract_pixel_trend.md)
  : Per-pixel trend diagnostic at a point (composites + Theil-Sen / MK)
- [`extract_trend_series()`](https://pobsteta.github.io/nemeton/reference/extract_trend_series.md)
  : Zone-level trend trajectory (yearly composite series + Theil-Sen
  fit)
- [`prepare_pixel_dieback_series()`](https://pobsteta.github.io/nemeton/reference/prepare_pixel_dieback_series.md)
  : Prepare the derived series for the pixel-dieback plot (CRswir +
  CRre)

### Suivi sanitaire feuillus — RECONFORT (spec 021)

Domaine de validite de la methode RECONFORT (dieback feuillus,
Centre-Val de Loire). Garde-fou G3 : avertit, ne bloque pas.

- [`RECONFORT_VALIDITY_DEPARTMENTS`](https://pobsteta.github.io/nemeton/reference/RECONFORT_VALIDITY_DEPARTMENTS.md)
  : Department codes covered by the RECONFORT calibration validity zone
- [`RECONFORT_VALIDITY_SPECIES`](https://pobsteta.github.io/nemeton/reference/RECONFORT_VALIDITY_SPECIES.md)
  : Tree species considered valid by the RECONFORT calibration
- [`load_reconfort_validity_zones()`](https://pobsteta.github.io/nemeton/reference/load_reconfort_validity_zones.md)
  : Load the RECONFORT validity zones layer
- [`check_reconfort_validity()`](https://pobsteta.github.io/nemeton/reference/check_reconfort_validity.md)
  : Check whether an AOI lies within the RECONFORT calibration domain
- [`run_reconfort_dieback()`](https://pobsteta.github.io/nemeton/reference/run_reconfort_dieback.md)
  : Run the RECONFORT broadleaf-dieback map production end-to-end
- [`RECONFORT_CLASSES`](https://pobsteta.github.io/nemeton/reference/RECONFORT_CLASSES.md)
  : Canonical RECONFORT classes by target species
- [`RECONFORT_ALERT_CLASSES`](https://pobsteta.github.io/nemeton/reference/RECONFORT_ALERT_CLASSES.md)
  : Default trustworthy RECONFORT classes for garde-fou G1
- [`RECONFORT_CONFIDENCE_WEIGHTS`](https://pobsteta.github.io/nemeton/reference/RECONFORT_CONFIDENCE_WEIGHTS.md)
  : Provisional RECONFORT confidence weights (garde-fou G1)
- [`read_reconfort_pixel_series()`](https://pobsteta.github.io/nemeton/reference/read_reconfort_pixel_series.md)
  : Read the RECONFORT CRswir/CRre pixel diagnostic series
- [`read_reconfort_alert_mask()`](https://pobsteta.github.io/nemeton/reference/read_reconfort_alert_mask.md)
  : Read the RECONFORT broadleaf-classification raster for a zone
- [`read_reconfort_layer()`](https://pobsteta.github.io/nemeton/reference/read_reconfort_layer.md)
  : Read a RECONFORT output raster, masked to the UGF zone by default
  (L7)
- [`reconfort_cache_manifest()`](https://pobsteta.github.io/nemeton/reference/reconfort_cache_manifest.md)
  : Discover the persisted RECONFORT display layers from the cache (L6)
- [`reconfort_layer_manifest()`](https://pobsteta.github.io/nemeton/reference/reconfort_layer_manifest.md)
  : RECONFORT layer manifest: describe a run's displayable outputs (L6)
- [`reconfort_latest_complete_year()`](https://pobsteta.github.io/nemeton/reference/reconfort_latest_complete_year.md)
  : Most recent RECONFORT \`s2_year\` whose season is already complete
- [`reconfort_year_bounds()`](https://pobsteta.github.io/nemeton/reference/reconfort_year_bounds.md)
  : Bounds for a RECONFORT \`s2_year\` picker

### RECONFORT : spike de re-entrainement et noyau Rust (spec 070)

Indices CRswir/CRre (noyau Rust, repli R), etiquettes DEPERIS au format
amont propagees Y-2..Y+2, masques chenaie et coupes rases, Random Forest
ranger en validation croisee spatiale. Essai, hors production.

- [`nemeton_rust_disponible()`](https://pobsteta.github.io/nemeton/reference/nemeton_rust_disponible.md)
  : Is the Rust core of nemeton available?
- [`reconfort_indices()`](https://pobsteta.github.io/nemeton/reference/reconfort_indices.md)
  : RECONFORT spectral indices CRswir and CRre
- [`reconfort_classe()`](https://pobsteta.github.io/nemeton/reference/reconfort_classe.md)
  : Class of a DEPERIS dieback share
- [`reconfort_etiquettes()`](https://pobsteta.github.io/nemeton/reference/reconfort_etiquettes.md)
  : RECONFORT field labels, checked and propagated from Y-2 to Y+2
- [`reconfort_coupe_encoder()`](https://pobsteta.github.io/nemeton/reference/reconfort_coupe_encoder.md)
  : Encode a date as a SUFOSAT \`YYDDD\` code
- [`reconfort_coupe_decoder()`](https://pobsteta.github.io/nemeton/reference/reconfort_coupe_decoder.md)
  : Decode a SUFOSAT \`YYDDD\` clear-cut date
- [`reconfort_masquer()`](https://pobsteta.github.io/nemeton/reference/reconfort_masquer.md)
  : Remove pixels outside the oak stands or clear-cut
- [`reconfort_entrainer()`](https://pobsteta.github.io/nemeton/reference/reconfort_entrainer.md)
  : Train the RECONFORT-style dieback classifier (spike)
- [`reconfort_predire()`](https://pobsteta.github.io/nemeton/reference/reconfort_predire.md)
  : Predict RECONFORT classes with a trained spike model
- [`reconfort_comparer_amont()`](https://pobsteta.github.io/nemeton/reference/reconfort_comparer_amont.md)
  : Pixel-by-pixel agreement of a class map with the upstream RECONFORT
  map
- [`reconfort_carte_spike()`](https://pobsteta.github.io/nemeton/reference/reconfort_carte_spike.md)
  : Class map of the RECONFORT spike model on the grid of a template map
- [`reconfort_sharkrf_lire()`](https://pobsteta.github.io/nemeton/reference/reconfort_sharkrf_lire.md)
  : Read a SharkRF random-forest model file (RECONFORT)
- [`reconfort_sharkrf_predire()`](https://pobsteta.github.io/nemeton/reference/reconfort_sharkrf_predire.md)
  : Apply a SharkRF model: votes per class
- [`reconfort_caracteristiques_v3()`](https://pobsteta.github.io/nemeton/reference/reconfort_caracteristiques_v3.md)
  : RECONFORT v3 feature stack (CRswir then CRre over a date grid)

### Suivi sanitaire - indicateur composite de decoloration ICD (spec 071)

Quatrieme methode du suivi sanitaire, a comparer a FAST : composites
mensuels Sentinel-2, anomalies z, ICD aux poids modifiables, classes et
niveaux 0 a 4, serie d’un pixel, comparaison avec FAST.

- [`run_icd_decoloration()`](https://pobsteta.github.io/nemeton/reference/run_icd_decoloration.md)
  : Composite discoloration indicator (ICD) for a monitoring zone
- [`icd_indices()`](https://pobsteta.github.io/nemeton/reference/icd_indices.md)
  : ICD spectral indices (GRVI, CIre, CRSWIR, CRre, NDVI)
- [`icd_poids_defaut()`](https://pobsteta.github.io/nemeton/reference/icd_poids_defaut.md)
  : Default weights of the ICD formula
- [`icd_poids_valider()`](https://pobsteta.github.io/nemeton/reference/icd_poids_valider.md)
  : Validate and normalise the ICD weights
- [`read_icd_raster()`](https://pobsteta.github.io/nemeton/reference/read_icd_raster.md)
  : Read an ICD result raster
- [`read_icd_pixel_series()`](https://pobsteta.github.io/nemeton/reference/read_icd_pixel_series.md)
  : Series of one pixel for the ICD charts
- [`comparer_fast_icd()`](https://pobsteta.github.io/nemeton/reference/comparer_fast_icd.md)
  : Compare FAST and the ICD on a zone and a year

### Validation terrain du suivi sanitaire

- [`get_health_validation_schema()`](https://pobsteta.github.io/nemeton/reference/get_health_validation_schema.md)
  : QGIS form schema for the health-validation \`placette\` layer

- [`HEALTH_VALIDATION_CAUSES`](https://pobsteta.github.io/nemeton/reference/HEALTH_VALIDATION_CAUSES.md)
  : Free-form causes proposed in the QGIS form

- [`HEALTH_VALIDATION_CAUSES_FEUILLUS`](https://pobsteta.github.io/nemeton/reference/HEALTH_VALIDATION_CAUSES_FEUILLUS.md)
  :

  Free-form causes proposed in the **broadleaf** validation form

- [`HEALTH_VALIDATION_STADES`](https://pobsteta.github.io/nemeton/reference/HEALTH_VALIDATION_STADES.md)
  : DSF-aligned dieback stages used by the terrain validation form

- [`HEALTH_VALIDATION_STADES_FEUILLUS`](https://pobsteta.github.io/nemeton/reference/HEALTH_VALIDATION_STADES_FEUILLUS.md)
  : DSF DEPERIS broadleaf dieback stages (RECONFORT, spec 021 G4)

- [`ingest_health_validation()`](https://pobsteta.github.io/nemeton/reference/ingest_health_validation.md)
  : Ingest a health-validation GPKG and update \`alert\` rows

- [`generate_health_validation_plots()`](https://pobsteta.github.io/nemeton/reference/generate_health_validation_plots.md)
  : Draw a stratified sample of alerts to be validated in the field

### Regeneration : essences, bilan hydrique et microclimat (spec 027)

- [`indice_priorite_regen()`](https://pobsteta.github.io/nemeton/reference/indice_priorite_regen.md)
  : Regeneration priority index (spec 027 L3)

- [`regen_species_choices()`](https://pobsteta.github.io/nemeton/reference/regen_species_choices.md)
  : Species choices for the reGénération target-species selector

- [`regeneration_tolerances()`](https://pobsteta.github.io/nemeton/reference/regeneration_tolerances.md)
  : Regeneration tolerance table (per species)

- [`european_species_tolerances()`](https://pobsteta.github.io/nemeton/reference/european_species_tolerances.md)
  : European tree-species regeneration tolerances

- [`regen_rank_species()`](https://pobsteta.github.io/nemeton/reference/regen_rank_species.md)
  : Rank the top-N regeneration species per management unit

- [`regen_tmin_decennale()`](https://pobsteta.github.io/nemeton/reference/regen_tmin_decennale.md)
  : Station winter cold (ten-year minimum) from E-OBS

- [`regen_sensibilite()`](https://pobsteta.github.io/nemeton/reference/regen_sensibilite.md)
  : Microclimate exposure per unit — microclimf engine (spec 027 L1)

- [`regen_bilan_hydrique()`](https://pobsteta.github.io/nemeton/reference/regen_bilan_hydrique.md)
  : Soil water balance per unit — BILJOU engine (spec 027 L2)

- [`build_biljou_soil()`](https://pobsteta.github.io/nemeton/reference/build_biljou_soil.md)
  : Build the BILJOU soil object(s) for management units

- [`load_biljou_forcing()`](https://pobsteta.github.io/nemeton/reference/load_biljou_forcing.md)
  : Acquire the BILJOU daily meteorological forcing for an AOI

- [`awc_saxton_rawls()`](https://pobsteta.github.io/nemeton/reference/awc_saxton_rawls.md)
  : Available water capacity from soil texture — Saxton & Rawls (2006)

- [`ewm_depuis_soilgrids()`](https://pobsteta.github.io/nemeton/reference/ewm_depuis_soilgrids.md)
  :

  Maximum extractable water (`ewm`) per unit, from SoilGrids

- [`pai_depuis_nuage()`](https://pobsteta.github.io/nemeton/reference/pai_depuis_nuage.md)
  : Plant Area Index from a LiDAR-HD point cloud (spec 027 L1)

- [`lai_max_depuis_pai()`](https://pobsteta.github.io/nemeton/reference/lai_max_depuis_pai.md)
  :

  Per-unit canopy `lai_max` from a LiDAR PAI raster (spec 035 D5)

- [`microclimate_detect_years()`](https://pobsteta.github.io/nemeton/reference/microclimate_detect_years.md)
  : Detect the average / heatwave reference years for R6 (spec 027
  §6bis)

- [`metrics_microclimat()`](https://pobsteta.github.io/nemeton/reference/metrics_microclimat.md)
  : Structure metrics (Hmax, PAI, VCI) for the forest microclimate model

- [`microclimat_coefs()`](https://pobsteta.github.io/nemeton/reference/microclimat_coefs.md)
  : Coefficient set of the forest microclimate slope model

- [`microclimat_pente()`](https://pobsteta.github.io/nemeton/reference/microclimat_pente.md)
  : Slope of the forest microclimate model, and its class

- [`microclimat_scenario()`](https://pobsteta.github.io/nemeton/reference/microclimat_scenario.md)
  : What-if scenario on the microclimate metrics (cut, thinning)

### Climat estival E-OBS et grille meteoland (spec 034, 036)

- [`eobs_summer_series()`](https://pobsteta.github.io/nemeton/reference/eobs_summer_series.md)
  : Summer E-OBS series at a point (year -\> value)
- [`eobs_monthly_climatology()`](https://pobsteta.github.io/nemeton/reference/eobs_monthly_climatology.md)
  : Monthly E-OBS climatology at a point (month -\> value)
- [`eobs_trend_fit()`](https://pobsteta.github.io/nemeton/reference/eobs_trend_fit.md)
  : Linear trend of an E-OBS summer series (per decade)
- [`build_safran_stations()`](https://pobsteta.github.io/nemeton/reference/build_safran_stations.md)
  : Build the SAFRAN pseudo-station grid for meteoland (spec P4)
- [`meteoland_daily_grid()`](https://pobsteta.github.io/nemeton/reference/meteoland_daily_grid.md)
  : Downscale a daily meteoland variable to a fine raster stack

### Contexte climatique estival sur un cercle (spec 063)

- [`climat_ete_series()`](https://pobsteta.github.io/nemeton/reference/climat_ete_series.md)
  : Summer climate series on a circle around the project (E-OBS, CHELSA,
  SAFRAN)
- [`climat_tendance_bivariee()`](https://pobsteta.github.io/nemeton/reference/climat_tendance_bivariee.md)
  : Bivariate summer-trend map on the project circle (L'IF n° 49 method)
- [`climat_nuages_annuels()`](https://pobsteta.github.io/nemeton/reference/climat_nuages_annuels.md)
  : Yearly summer point clouds on the project circle

## Documentation interne

Pages de documentation du package et pages internes

- [`nemeton-package`](https://pobsteta.github.io/nemeton/reference/nemeton-package.md)
  [`nemeton`](https://pobsteta.github.io/nemeton/reference/nemeton-package.md)
  : nemeton: Systemic Forest Analysis Using the Nemeton Method
- [`NDP_LEVELS`](https://pobsteta.github.io/nemeton/reference/NDP_LEVELS.md)
  : NDP level definitions
- [`ndp`](https://pobsteta.github.io/nemeton/reference/ndp.md) : NDP
  System (Niveau De Precision)
- [`datasources`](https://pobsteta.github.io/nemeton/reference/datasources.md)
  : Data Source Configuration by Country
- [`family-system`](https://pobsteta.github.io/nemeton/reference/family-system.md)
  : Multi-Family Indicator System
- [`species-config`](https://pobsteta.github.io/nemeton/reference/species-config.md)
  : Species Configuration by Region (ADR-007)
- [`temporal`](https://pobsteta.github.io/nemeton/reference/temporal.md)
  : Multi-Temporal Analysis Infrastructure
- [`indicators-families`](https://pobsteta.github.io/nemeton/reference/indicators-families.md)
  : Indicator Family Functions - v0.2.0 Extension
- [`indicators-energy`](https://pobsteta.github.io/nemeton/reference/indicators-energy.md)
  : Energy & Climate Services Indicators (Family E)
- [`indicators-naturalness`](https://pobsteta.github.io/nemeton/reference/indicators-naturalness.md)
  : Naturalness & Wilderness Character Indicators (Family N)
- [`indicators-productive`](https://pobsteta.github.io/nemeton/reference/indicators-productive.md)
  : Productive & Economic Services Indicators (Family P)
- [`indicators-social`](https://pobsteta.github.io/nemeton/reference/indicators-social.md)
  : Social & Recreational Services Indicators (Family S)

## Application Shiny

L’application interactive est dans le package separe nemetonshiny.
Installez-le avec remotes::install_github(“pobsteta/nemetonshiny”) puis
lancez nemetonshiny::run_app(language = “fr”).
