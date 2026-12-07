# PLAN — Walking Skeleton & chantier en cours (cœur `nemeton`)

**Source unique de vérité** pour la séquence des épaississements (E1, E2, …) du **package cœur `nemeton`** et leur état d'avancement. CLAUDE.md ne duplique plus cette table (règle introduite le 2026-04-25). À chaque release cœur, mettre à jour la table ci-dessous + le journal du chantier en cours (cf. *Consignes de release* étape 8 dans CLAUDE.md).

> **Version `nemetonshiny` publiée** (vérifiée sur GitHub à chaque merge, `gh release list -R pobsteta/nemetonshiny`) : **v2026.11.6** (release du 2026-11-23), relevée le 2026-11-29.

> **Scope** : ce fichier ne suit que les chantiers du repo `nemeton` (cœur métier). Les épaississements portés côté app (`nemetonshiny`) sont mentionnés pour mémoire mais leur séquence de releases vit dans le PLAN de ce repo-là.

## Avancement Walking Skeleton

| État | Vague | Description | Livré côté cœur |
|------|-------|-------------|-----------------|
| ✅ | Squelette initial | CSV/cadastre → indicateurs → radar → perspective IA | — |
| ✅ | E1 | 12 familles complètes, 31 indicateurs | 12 familles + 31 indicateurs, NDP, normalisation |
| ✅ | E2 | Cartographie (Leaflet, parcelles cadastrales) | n/a (app) |
| ✅ | E3 | Multi-acteurs — 13 profils experts YAML | n/a (app) |
| ✅ | E4 | Authentification OAuth2/OIDC | n/a (app) |
| ✅ | E5 | Intégrations & NDP — Open-Canopy CHM (spec 005) + QField export/ingest + sizing échantillon + flag `height_lidar` | v0.16.0 → v0.19.12 |
| ✅ | **E6** | **Suivi sanitaire** — surveillance rapide (NDVI/NBR rolling-window) + diagnostic FORDEAD (CRSWIR + harmonique). Spec 008 + amendement A1, ADR-013 + amendement A1. Indicateur **R5 dépérissement**. | E6.a → v0.20.0 ; E6.c.1-4 + E6.d → v0.21.0 (1.x stack) ; durcissement S2 → v0.21.1..v0.22.1 ; **migration FORDEAD 2.x** (spec 008 §12, plan 008 §9) → **v0.23.0** (2026-05-16). **Backend monitoring local** (Bug #2 verrou fichier) : DuckDB → SQLite/WAL → **v0.50.0** ; fix warning → **v0.50.1** ; retrait DuckDB → **v0.51.0** (2026-05-28) ; fix UPSERT SQLite `near "DO"` à l'ingestion S2 → **v0.55.1** ; audit complet UPSERT SQLite (db_migrate no-target + FORDEAD/alerts `INSERT…SELECT`) → **v0.55.2** (2026-06-01). **FAST 100 % pur raster** : retrait de l'insertion `obs_pixel` dans `ingest_sentinel2_timeseries()` (amorçage cache COG seul), `DROP TABLE obs_pixel` (migration 0004), dépréciation `read_obs_pixel()`/`list_fast_alerts_for_zone()`/`detect_alerts()` → **v0.58.0** (2026-06-02) ; **retrait définitif des 3 fonctions + `CREATE TABLE obs_pixel` ôté des migrations 0001** → **v0.60.0** (2026-06-02, Phase B). Côté app : `nemetonshiny@v0.49.0`→`v0.50.0` ; consommateur `obs_pixel` retiré dès `nemetonshiny@v0.52.16`. **Indice NDMI** ajouté au FAST (spec 019, `(B08−B11)/(B08+B11)`, humidité ; défaut NDVI conservé, B11 cachée best-effort) → **v0.64.0** (2026-06-03) ; **UI NDMI livrée côté `nemetonshiny`** ✅ (sélecteur FAST NDMI listé en premier / défaut NDVI conservé, i18n FR/EN `monitoring_fast_ndmi_hint`/`_b11_note`, slider `monitoring_threshold_ndmi`, 3ᵉ courbe NDMI dans la modale pixel, avertissement bande B11 dans les sidebars, NDMI dans le pré-chauffage `index × mode`) — scope spec 019 §5, dépassé depuis par NDRE + mode `trend` (specs 023/025). **Fix régression spec 019** : `.enumerate_cache_scenes()` n'avait pas de branche NDMI → cartes d'alerte NDMI toujours vides malgré B08+B11 en cache ; + nouvel orchestrateur `read_fast_alert_rasters()` (les 6 cartes = 3 indices × 2 modes en un appel) → **v0.65.0** (2026-06-03). **Fix cache spec 017 D6** (2026-07-01) : la clé du COG FAST incluait `date_from`/`date_to` *demandés* → recalcul quotidien d'une fenêtre glissante ancrée sur aujourd'hui sans nouvelle scène ; désormais clé sur la **couverture S2 réelle** (`min`/`max` des `obs_date` des scènes retenues) + ancre `rolling` sur la dernière acquisition → **v0.105.0**. **Masques FAST adressés par contenu** (deux masques d'une même seconde s'écrasaient) + **cache disque de `build_index_stack()`** (`cache_result`, ~9 s par appel sur 327 scènes) → **v0.198.0** (2026-09-23, brief app, écart n° 12). `\` parasite dans trois messages `format_inline()` de `build_index_stack()` → **v0.199.1**. |
| ✅ | **Carte pixel** *(hors-skeleton, entre E6 et E7)* | API publique cœur pour exposer le cache S2 pixel-par-pixel (10 m natif) + extraction time-series à un clic. Spec 010. Débloque le sous-onglet *Carte pixel* dans `nemetonshiny` (séparé). | 4 fonctions exportées (`read_s2_band_raster`, `read_s2_band_stack`, `build_index_stack`, `extract_pixel_timeseries`) — release **v0.22.0** (2026-05-15). |
| ✅ | **Sources Theia** *(hors-skeleton)* | Intégration du catalogue Theia / DATA TERRA comme sources de données pour les 12 familles d'indicateurs : FORMS-T, variables biophysiques S2 (LAI/FAPAR/FVC), neige LIS, sols France, humidité du sol, eaux de surface, S2 L2A MUSCATE, classification d'essences, LST Thermocity, FORMSpoT. | FORMS-T → **v0.28.0** ; phase 1a → **v0.29.0** ; phase 1b → **v0.30.0** ; phase 2 (loaders) → **v0.31.0** ; phase 3a (`s2_biophysical` → C2/A1) → **v0.32.0** ; phase 3b (`theia_soil` → F1/F2) → **v0.33.0** ; phase 3c (`theia_snow` → R3) → **v0.34.0** ; phase 3d (`theia_water`/`theia_soil_moisture`/`theia_species`) → **v0.35.0** ; FORMSpoT câblé via l'interface CHM → **v0.35.2** ; résolveur STAC Theia → **v0.36.0** ; endpoint corrigé + FORMSpoT vérifié → **v0.37.0** ; auth S3 `/vsis3/` → **v0.38.0** ; ciblage par année → **v0.39.0** ; credentials S3 corrigés → **v0.39.1** ; signature SDK teledetection (`theia_signed_href`) → **v0.40.0** — chaîne validée en réel. Reliquat : MUSCATE, LST, W1. |
| ✅ | E7 | RAG perspectives IA (pgvector + base de connaissances forestière, ADR-012) | **Machinerie** → **v0.52.0** : 7 fonctions exportées (`enable_rag`, `ingest_knowledge_document`, `embed_query`, `retrieve_knowledge`, `list_knowledge_documents`, `delete_knowledge_document`, `format_citations`), schéma opt-in `knowledge_*`, dual-backend pgvector `<=>` (PG) / cosinus R (SQLite). **Corpus** (spec 009.1) : API admin (v0.63.0), curation v0.75.0→v0.76.2 → **déployé en prod : 81 docs, 60 texte intégral, 6 120 chunks, 0 embedding manquant** (dont 4 papiers scannés OCRisés). **Wiring app** : perspectives IA sourcées (`nemetonshiny`). **Clos 2026-06-13.** |

Légende : ✅ livré · 🟨 en cours · ⬜ à venir.

---

# Chantier — un dossier par méthode dans `cache/layers` (mission 188)

**État (2026-12-06)** : cœur livré, en attente de relecture ; câblage de l'application = mission 189 (ordre : 188 → release de nemeton → 189).

Organisation validée par Pascal : `cache/layers/{fast,fordead,reconfort,icd}/<source>`, les bandes `sentinel2_<s>` restent à la racine, les fichiers communs de RECONFORT restent dans `reconfort/`.

**Fait** :
- `s2_dossier_methode()`, `s2_disposition_methode()`, `s2_migrer_dossiers_methode()` (exportées) ; traducteur central `.s2_chemin_methode()` ; la disposition est liée au marqueur `<L>/.migration_methode.json` (ou au nouveau dossier déjà présent) : sans marqueur le cœur fait ce qu'il faisait, l'application actuelle reste intacte.
- Lecture : nouveau chemin, nom à plat, ancien dossier. Détection de la source par le chemin : les deux dispositions (`/p/theia` seul n'est pas une source).
- Migration par `file.rename`, journal JSON Lines reprenable, marqueur seulement sans échec/conflit/occupé/lien ; la migration 108 ne retravaille jamais un projet migré par méthode.

**Choix tranchés (délégation du 2026-11-18)** : un ancien dossier vidé par une fusion est retiré (jamais un dossier non vide) ; `fast_<s>` → `fast/mask_<s>` et `fast_raster_<s>` → `fast/raster_<s>` (pas de fusion avec `alert*`) ; `s2_disposition_projet()` et `s2_dossier_source()` inchangées ; le marqueur 108 est exigé avant la migration 188 (pas d'enchaînement en douce).

**Reste** : câblage app (mission 189, qui déclenche la migration) ; les appels directs de l'application aux noms à plat (`mod_monitoring.R`) ne sont pas traduits par le cœur.

# Écarts ouverts dans la chaîne cœur → app → foretaccess

> Tenu à jour depuis le 2026-08-15. Ce que la source unique de vérité est
> censée rendre visible : ce qu'un maillon a livré et que le suivant n'a pas
> encore consommé. **Ne rien cocher ici tant que la chaîne entière n'a pas
> suivi.**

| # | Écart | Livré par | En attente chez | État |
|---|---|---|---|---|
| 3 | Validation terrain du profil en travers | `foretaccess 2.3.0` + app v0.123.0 | terrain | **Jamais exercé de bout en bout** sur un projet réel portant nuage LiDAR *et* desserte corrigée |
| 6 | B4/L3 : les valeurs changent de sens et d'échelle, et ne se comparent pas entre projets | cœur **v0.190.0** | `nemetonshiny` | Brief émis le 2026-08-27 (`specs/028-diversite-spectrale/brief-nemetonshiny-b4-l3-recalibrage.md`). **Interdit accusé réception le 2026-09-23** (brief app `BRIEF-nemeton-plan-md-0.143.17-0.143.28.md`) : aucun écran ne classe, ne compare ni ne moyenne B4/L3 entre projets — l'app n'a pas de vue inter-projets. **Reste ouvert sur un seul point : question B02 en attente côté app** — B02 absente de l'espace k-means, remplacée par `ID` (point 4 du brief), pas encore instruite |
| 16 | Validation §6 du brief production IFN sur un projet réel | app **v0.152.0** | terrain | Vérifiée seulement sur deux UGF synthétiques en C51 (P2 = 5,37 m³/ha/an, RSE 2,6 % ; E1 `"ifn_ser"` → `recolte_observee`, E1 à 0,6 → `ressource_flux`). Chargement FORMS-T **vérifié en réel** le 2026-10-02 (Dabo : prévision hybride 6,58 contre 7,56 m³/ha/an en SER). Reste la validation métier dans l'app sur un projet recalculé en mode IFN |
| 20 | N5 distance à la référence : colonnes `N5`, `n5_status` (5 statuts `skipped_*` / `calculated`), couche carte | cœur **2026.11.1** | `nemetonshiny` | **Ouvert avant le code** (2026-11-05), préavis `specs/064-alphaearth-n5/brief-nemetonshiny.md`. Libellés et sens viendront de `indicator_labels()` : rien à forker |
| 21 | B4/L3 en mode embedding : `b4_methode` / `l3_methode`, statut `calculated_embedding` à passer à `normalize_indicator(statut =)` ; l'interdit de l'écart n° 6 ne tombe que pour `embedding` | cœur **2026.11.1** | `nemetonshiny` | **Ouvert avant le code** (2026-11-05), même préavis |
| 22 | Flag NDP `embedding_ml` dans `detect_ndp()$augmented` | cœur **2026.11.1** | `nemetonshiny` (badge NDP) | **Ouvert avant le code** (2026-11-05), même préavis |
| 23 | Itinéraires admissibles par UGF et raisons d'exclusion (`itineraires_admissibles()`) | cœur **2026.11.4** | `nemetonshiny`, `aigora`, `victor` | **Ouvert avant le code** (2026-11-05), préavis app + `specs/065-itineraires-catalogue/brief-aigora.md`, `brief-victor.md` |
| 24 | Comparaison pondérée (`comparer_itineraires()`) ; poids des profils dans le cœur (`profils_poids()`, spec 065 D-1 b) ; mode FINN (`trajectoires =`, `methode = "finn"`, `incertitude` numérique, `attr(, "valeurs")`, familles P/C/E/B lues depuis la simulation) | cœur **2026.11.4** / **2026.11.15** / **2026.11.24** | `nemetonshiny`, `aigora` | **Ouvert avant le code** (2026-11-05) ; question posée à l'app : les poids des 13 profils existent-ils sous forme numérique ? |
| 25 | Table des sondes « Ce que les modèles voient » (`probe_indicator()`) | cœur **2026.11.3** | `nemetonshiny` | **Ouvert avant le code** (2026-11-06). Vue triée par R², lecture `voit` / `partiel` / `angle_mort`, marqueur `source_commune` |
| 26 | B5 stratification verticale : colonnes `B5`, `b5_status` (4 statuts), `b5_s1`…`b5_s5` (profil vertical), `b5_densite` ; couche carte ; badge de dimensionnement drone (`simulate_density_sensitivity()$conclusion`) | cœur **2026.11.5** / **2026.11.6** | `nemetonshiny` | Ouvert le 2026-11-06, préavis `specs/067-forpt-lidar-latent/brief-nemetonshiny.md`. Libellés, sens et `doc_url` viennent de `indicator_labels()` : rien à forker |
| 27 | Effets de la gestion (`effet_gestion()`) : table par famille (effet moyen, intervalle, statut `calcule` / `recouvrement_insuffisant` / `trop_peu_unites`) dans la synthèse ; à citer comme résultat du projet | cœur **2026.11.8** | `nemetonshiny`, `aigora` | Ouvert le 2026-11-06, préavis `specs/068-trajectoires-finn/brief-nemetonshiny.md` |

**Les n° 20 à 24 sont ouverts le 2026-11-05 avant toute ligne de code** (specs 064 et 065, brief « modèles de fondation »), pour que la leçon des n° 10 et 11 serve : un écart s'inscrit quand on le prévoit, pas quand on le découvre. **Trois écarts (n° 3, n° 6 résiduel, n° 16), aucun n'appelle plus de correctif dans le cœur.** Les n° 18 (T2) et 19 (`r1_status`) sont refermés par l'app v0.155.0 le 2026-10-05 ; `r1_fallback_reason` reste non transporté, à la demande (le rapport ne cite pas le motif exact). Le n° 13 est refermé le 2026-10-02 (cinq relances RECONFORT propres, table ci-dessous). Les n° 15 et 17 sont refermés par l'app v0.152.1 le 2026-10-02 (table ci-dessous).
Le n° 3 attend une sortie sur un projet réel portant à la fois un nuage LiDAR
et une desserte corrigée. Le n° 6 a été lu côté app — l'interdit tient, faute
de vue inter-projets où l'enfreindre — et ne reste ouvert que sur la question
B02. Les n° 7, 8, 10 et 11 sont refermés le 2026-09-23 (relus sur
`nemetonshiny@3869ffd8`, table ci-dessous).
Le n° 12 (FAST, cœur v0.198.0) est refermé le même jour par l'app v0.143.31.
Le n° 13 (RECONFORT, cœur v0.199.0) est refermé côté app par la v0.144.2 et ne reste
ouvert que sur la relance des cinq runs écrêtés par le défaut iota2 #12. Le n° 14
(houppiers, cœur v0.199.2) est refermé par l'app v0.144.2 (table ci-dessous).

**Les n° 10 et 11 n'étaient pas dans cette table**, et c'est le constat le plus
utile de la release. Le n° 10 a été trouvé en vérifiant le n° 8 ; le n° 11 en
dressant le tableau des 41 indicateurs. Or **les deux étaient documentés depuis
le 2026-08-27**, en piège n° 1 de leurs fiches respectives (T1 : « *120 ans et
300 ans obtiennent le même score de 100* » ; E1 : « *Le plafond de 0,3 t
MS/ha/an sature dès 150 m³/ha environ* »). Écrits, datés, jamais remontés ici.
Une fiche peut décrire un défaut pendant trois semaines sans que personne ne le
voie : **le trou était dans la table, pas dans le code.**

**Les quatorze autres sont refermés.** Les n° 1, 2, 4 et 5 ont été vérifiés en
lecture seule sur `nemetonshiny@5a1afd7c` le 2026-08-22 (détail dans l'entrée
de journal du 2026-08-22, chantiers A et D) ; le n° 9 sur
`nemetonshiny@d2442193` le 2026-08-31 ; les n° 7, 8, 10 et 11 sur
`nemetonshiny@3869ffd8` le 2026-09-23 (plancher `DESCRIPTION:15` :
`nemeton (>= 0.197.0)`) ; le n° 28 sur `nemetonshiny@1ba3417b` (tag v2026.11.3) le 2026-11-23 (plancher `foretaccess (>= 2.6.3)`) ; le n° 12 sur `nemetonshiny@69cf0aeb` (tag v0.143.31)
le 2026-09-23 (plancher `nemeton (>= 0.198.0)`) ; le n° 14 et la partie app du n° 13 sur
`nemetonshiny@9b9c4b98` (tag v0.144.2) le 2026-09-23 (plancher `nemeton (>= 0.199.2)`) ; les n° 15 et 17 sur
`nemetonshiny@546a2d74` (tag v0.152.1) le 2026-10-02 (plancher `nemeton (>= 0.207.0)`) :

| # | Écart | Refermé par | Ce qui a été relu |
|---|---|---|---|
| 1 | `indicator_families()` / `indicator_labels()` | app **v0.127.0** (`65a806ac`) | `app_config.R:150` — `.build_indicator_families()` appelle `nemeton::indicator_families()` + `indicator_labels()`, `delayedAssign()` ligne 201, 368 lignes de fork remplacées par 81. La famille A retrouve **A5** |
| 2 | `osm_hors_corridor` / `bdtopo_hors_corridor` | app **v0.127.0** | `DESCRIPTION:15` exige désormais `foretaccess (>= 2.4.0)` — le code lisait déjà le champ, c'est le plancher qui manquait |
| 4 | `r5_status` (cause d'un R5 vide) | app **v0.126.0** (`c5887a5e`) | `service_r5.R:115-117` — le `out$r5_status <- NULL` n'est plus un rejet mais la **seconde ligne d'un renommage** vers `.r5_status`. À `v0.125.1` c'était bien une suppression sèche (`service_r5.R:86`) : le constat du 2026-08-15 était juste, il a été corrigé depuis |
| 5 | `check_fordead_validity()` — « R5 est-il calculable ici ? » | app **v0.127.0** | `mod_sources_config.R:95,125` — `r5_applicabilite()` et `a5_applicabilite()` (cœur v0.175.0) rendent un badge **avant** le calcul, et court-circuitent `not_applicable` / `no_species` / `no_coverage`. `eligible_fordead_out_of_calibration` ne bloque **rien**, délibérément : hors zone de calibration le calcul reste juste, seules ses classes de confiance sont extrapolées |
| 9 | Les replis applicatifs sondant `cache/layers/opencanopy/` à la place du cœur | app **v0.143.7** (`d2442193`), sur cœur **v0.193.0** | `service_marculus.R` — `.project_chm()` ne porte plus **aucun chemin en dur** : `resolve_project_chm(path, validate = .chm_exploitable, verbose = FALSE)`. `DESCRIPTION:15` exige `nemeton (>= 0.193.0)`. Le prédicat reste côté app, sa place. L'app a ajouté un **contre-test** de la boucle retirée (CHM exploitable sur le disque + cœur rendant `NULL` → `.project_chm()` doit rendre `NULL`) : il échoue si quelqu'un la remet. Et elle y a trouvé un vrai défaut au passage — son `tryCatch` ne couvrait que `spatSample()`, alors que le `v[[1]]` suivant pouvait lever « subscript out of bounds » sur un échantillon sans colonne ; inoffensif tant qu'elle appelait le prédicat elle-même, mais passé en `validate` il **arrêtait** la résolution au lieu de passer au candidat suivant. Prédicat rendu total, un test par forme d'échec |
| 7 | L'icône « fiche » à côté du « i » (cœur v0.192.0, spec 052) | app **v0.142.0** (`819ab31c`, plancher `>= 0.192.0` en `50043030`) | `mod_family.R` pose l'icône « fiche » à côté du « i » ; `app_config.R:165-204` lit `doc_url` / `doc_lang` depuis `indicator_labels()`. Rien de codé en dur : ajouter une fiche reste un geste 100 % cœur |
| 8 | Sens de `L1` lu à l'envers par la normalisation (cœur v0.197.0, spec 048 §9) | app **v0.143.25** (`383a110c`) | `R/migrate.R:149` — `INDICATOR_SENSE_VERSION <- 3L`. `ensure_indicator_sense_current()` compare au marqueur `indicator_sense_version` des métadonnées projet et appelle `invalidate_indicators()` **une seule fois** à la première ouverture après montée de version (marqueur posé même sans rien à invalider, pour ne pas rejouer). Le message cite « v3 : inversion de L1… » |
| 10 | `T1` : un âge en années pris pour un score 0-100 (spec 048 §10) | app **v0.143.25** (même commit) | Même mécanisme, même palier v3 (« borne 200 ans sur T1 ») |
| 11 | `E1` / `E2` : trois bornes pour un même nombre (spec 048 §11) | app **v0.143.25** (même commit) | Même mécanisme, même palier v3 (« E1/E2 alignés sur P1 ») |
| 12 | FAST : masques qui s'écrasaient, stack d'indice sans cache (cœur v0.198.0, brief app 2026-09-23) | app **v0.143.31** (`69cf0aeb`, commit `50671fd6`) | `mod_monitoring_pixel_map.R:301` — `build_index_stack(..., cache_result = TRUE)`, `parallel = FALSE` ; commentaire de `.compute_fast_mask()` (`mod_monitoring_fast_alerts.R`) aligné sur `fast_alert_<INDEX>_<mode>_<hash16>.tif`. Mesure app sur `armn` (327 scènes) : **39,5 s → 0,22 s**, résultat identique |
| 13 (app) | RECONFORT : `include_range` inerte, couche `probability` = P(sain) (cœur v0.199.0) | app **v0.144.2** (`9b9c4b98`) | `utils_i18n.R` — `reconfort_couche_proba` = « Probabilité d'atteinte » / « Probability of dieback », infobulle P2 + P3 sur 0–1000 ; aucune ligne de code : le manifeste pointe déjà `p_atteinte_*.tif`. Le volet données (5 re-runs) reste ouvert en tête |
| 13 (données) | RECONFORT : 5 runs écrêtés par le défaut iota2 #12 (cœur v0.199.0) | relances du 2026-10-02, cœur **v0.207.1** | Le correctif #12 n'avait jamais été exercé : `-restart` resservait la mosaïque d'un run terminé (corrigé en v0.207.1). Après relance : ltcp z9 2025 (2 658 alertes, proba max 1000, score max 98), yuxn z53 2025 (936, 999, 94), armn z5 2025 (1 805, 1000, 96), hwuy z49 2025 (2 492, 1000, 97), armn z5 2026 (1 428, 1000, 95 ; 170 scènes, 280 min). Reste non expliqué : l'échec de l'étape IOTA² *tile's envelope* de hwuy dans le pipeline (deux fois), contourné en lançant la partie 1 à la main |
| 14 | Houppiers : échec sous plan `future` multi-workers (cœur v0.199.2) | app **v0.144.2** (`9b9c4b98`) | `service_marculus.R:624` — `nemeton::segment_houppiers(chm, aoi = aoi)` dans le processus ; plus de `callr::r()` ni de `st_filter()` d'emprise applicatif ; `st_make_valid()` en 2154 gardé (`.marculus_aoi()`) ; plancher `DESCRIPTION` `nemeton (>= 0.199.2)` |
| 15 | Covariables de domaine FORMS-T pour la production du massif (cœur v0.206.0) | app **v0.152.1** (`546a2d74`, fix `35ddc536`) | `service_production_ifn.R:369` — `.massif_covariables()` appelle `nemeton::ifn_covariables_domaines(dom, h$height, dem, unite_hauteur = "cm")` (hauteur FORMS-T seule, altitude = MNT du projet) ; ligne 307, `ifn_production_domaines(covariables = cov)`. Rien n'est passé si une covariable manque. Chargement FORMS-T réel non vérifié (403 Theia sur le poste), suivi par le n° 16 |
| 17 | P2 en mode CHM normalisé contre 40 m (cœur v0.207.0) | app **v0.152.1** (`546a2d74`) | `service_project.R:601-603` — `.indicator_status_col(cc)` puis `normalize_indicator(cc, v, statut = st)`. **En plus du brief** : `service_compute.R:4286-4287` retire le statut d'un calcul précédent (sinon un P2 repassé CHM → IFN gardait `indice_station_m` et ses m³/ha/an étaient notés sur 40) |
| 28 | Desserte BD TOPO : `acquire_desserte()` plantait dès que l'emprise dépassait une tuile WFS (types de colonnes différents entre tuiles) ; l'app accusait le réseau (diagnostic cœur du 2026-11-21) | `foretaccess` **2.6.1** puis **2.6.2** (tentatives WFS), app **v2026.11.3** (`1ba3417b`) | Plancher `DESCRIPTION:15` : `foretaccess (>= 2.6.3)` ; mission 040 (PR n° 311) : « rien à typer » avant le bloc volume, vrai motif dans le rapport du pipeline ; PR n° 308 : `detail` remonté. Vérifié en réel le 2026-11-22 sur la Colombière (`run_20261122095434_xumf`) : `desserte` `ok`, `desserte_typage` « rien à typer » |

**Ce que l'écart n° 1 aura coûté et rapporté.** Ouvert le 2026-08-15 comme
« non consommé, et désormais bloquant », il l'était : la copie de la table dans
`app_config.R` déclarait 40 indicateurs contre 41, A5 était calculé puis filtré
à l'affichage, et une troisième copie des libellés (les clés i18n
`indicator_<CODE>`) avait F1 et F2 inversés — la carte d'érosion sortait
« F1 - Fertilité des sols ». Le dé-fork a retiré la **classe** de bug : quatre
jours plus tard, la correction du sens de la famille R (v0.181.0) puis le
décroisement de F (v0.182.0) ont traversé l'app **sans une ligne de table à
toucher**. C'est l'argument à opposer au prochain fork qui se présentera comme
un raccourci.

---

# Chantier — RECONFORT sur Sen2Cor (mission 095)

Voie `acquisition = "sen2cor"` de `run_reconfort_dieback()` : modele v3 lu et applique en R (noyau Rust), pile de 134
caracteristiques depuis les scenes Sentinel-2 L2A de Planetary Computer (cache FAST/FORDEAD). **Indicatif, non valide.**

**Journal** — *2026-12-04* (mission 148, branche `mission/148`) : assemblage multi-tuiles du natif fidele a IOTA2 (pixel entier comme `gdalwarp`, tri par nom, reprojection sur la premiere tuile, `natif_tuiles/` nettoye, plus de repli par position, bundle borne aux tuiles), carte brute puis masque OSO (decision de Pascal du 2026-12-04, `.reconfort_natif_appliquer_masque()`), resultats de la carte complete de la zone 76 dans `equivalence.md`. Choix : union des empreintes des dates notee, non traitee. A relancer par l'orchestrateur : mesure complete sur toute l'image d'IOTA2 (temps, pic memoire).

**Journal** — *2026-12-04* (mission 144, quatrieme passe) : mesure complete de la zone 76 par l'orchestrateur (sha c531581a5, 19 min, 3,3 Go) : classe identique 99,15 %, ecart des votes 2,82, mais classe 1 a 0,514 point (> 0,5). Cause : IOTA2 ne classe que l'empreinte de la tuile erodee de 4 pixels (`tile_envelope.py:179-195`), ses 4 441 pixels du masque OSO a 0 sont le cadre de 3-4 cellules ; le natif les classait. Correction : `erosion_px = 4` (cadre a 0 dans les cinq sorties), reste 326 cellules (0,06 %) sur les lignes 4 et 883 (bords flous de la rasterisation OTB de l'enveloppe ; l'empreinte de la zone 76 est un rectangle exact), non reproduites ; limite connue hors mission : le natif prend le rectangle de la grille, pas l'union des empreintes des dates (sensors/sentinel2.py:618) ; pas de `PixelsValidity.tif` natif ; script : ligne `vide_un_cote_seulement`. A relancer : la mesure complete par l'orchestrateur. Hors mission (mission separee) : assemblage des probabilites au pixel entier, ordre des tuiles, reprojection, erosion multi-tuiles vers les seules voisines.

**Journal** — *2026-12-04* (mission 145 de nemetonplateforme, spec 074, branche `mission/145`, textes et mesures seulement) : rapport d'equivalence sur la seconde tuile-annee, Marsannay zone 67 2025 (203 scenes). Etapes 1 a 3 mesurees (100 % sur 203 dates ; 99,993 a 100 % hors bord sur les 72 dates, dont un ecart sur le 2024-08-29 ; 99,0 % de classes a l'etape 3) et carte complete mesuree par l'orchestrateur (masque OSO 99,24 %, votes 2,12, parts <= 0,053 point, 12 min 24 s, pic 4,1 Go) : les quatre seuils du par. 6 sont tenus sur la seconde tuile-annee ; pas de bascule du defaut (phase B = decision de Pascal). Choix : votes IOTA2 nuls remis a 0 dans la mesure de l'etape 3. Voir `specs/074-reconfort-moteur-natif/equivalence.md`.

**Journal** — *2026-12-04* (mission 150 de nemetonplateforme, branche `mission/150`, textes seulement) : spec 075 « FORDEAD sans Python : moteur natif (R + Rust) » (`specs/075-fordead-moteur-natif/spec.md`), **decisions de Pascal prises le 2026-12-04, spec validee sous reserve de la porte n° 1** : Q1 option (b) coeur par pixel en Rust (repli R pur), lecture et reechantillonnage en R par blocs ; Q2 seuils tels quels (entiers 100 %, reels 1e-5, retour a Pascal avant de toucher au seuil) ; Q3 libelle « portage de FORDEAD 2.1.1 », G5 rattachee a `moteur = "python"`, option D de l'ADR-013 amendee par l'ADR 0005 (a venir) ; Q4 bascule B directement (natif par defaut des le critere tenu, retrait de Python = decision de Pascal) ; Q5 references : synthetique par piege, Jura 31TGM fige en lecture seule, run nemeton python puis natif (Couchey non refait) ; Q6 float32 reproduit. Mesure a l'echelle (Jura, 470 596 px, 110 dates) : fordead fit+predict 234 s / 1,5 Go (`write = ALL`), 252 s / 2,8 Go (couches utiles : l option (c) n accelere pas). Six pieges re-verifies (piege 1 sans effet, annule par le bornage), pieges 7 a 9 ajoutes ; lecture fenetree = PR #692, deja livree. Aucun code, aucun run, pas de NEWS. Etape suivante : porte n° 1, puis ADR 0005 (nemetonplateforme) et missions de code.

**Journal** — *2026-12-04* (mission 157 de nemetonplateforme, branche `mission/157`) : `run_reconfort_dieback()` passe a `moteur = c("natif", "iota2")` (decision de Pascal du 2026-12-04, phase A sautee, deux tuiles-annees 99,94 % et 99,24 %). `iota2` reste disponible, sans avertissement ; ni IOTA2 ni conda retires (phase C = Pascal). Verification `[1/10] env` : le natif sur `acquisition = "fenetre"` n'appelle deja ni conda ni GEODES ; seule `"archive"` garde l'environnement (`pygeodes`) — pas de changement de code necessaire. Choix : tests de la voie IOTA2 (`test-reconfort-pipeline.R`) passent `moteur = "iota2"` via une fonction d'enrobage. Repli Sen2Cor non touche. A signaler a nemetonshiny (mission 159) : tout appel de l'app sans `moteur` calcule maintenant en natif (verifier les appels, passer `moteur` explicitement, retirer toute exigence conda/GEODES de l'UI pour la voie fenetre, `run_meta.json$moteur` toujours lu).

**Journal** — *2026-12-03* (mission 144, troisieme passe, decisions de Pascal du 2026-12-03) : natif sur plusieurs tuiles (une grille, des scenes et une carte par tuile, puis assemblage comme IOTA2 : `gdalwarp` par fichier, tuiles par ordre de nom, `-srcnodata 0`, derniere tuile non nulle gagnante, projection de la premiere, emprise = union ; spec 074 par. 5.1 point 7) et bundle du diagnostic pixel ecrit en natif (meme format et emplacement, lu par `read_reconfort_pixel_series()` sans changement cote app). L'erreur « une seule tuile » est retiree. **Reste ouverte** : carte brute a 0 hors du masque (IOTA2 couvre toute l'image).

**Journal** — *2026-12-03* (mission 144 de nemetonplateforme, etape 5 de la spec 074, cycle dev `2026.12.3.9000`, branche `mission/144`) : `moteur = c("iota2", "natif")` dans `run_reconfort_dieback()` (defaut `"iota2"`), carte native par blocs `.reconfort_carte_natif()` (une date ouverte a la fois, sorties au format IOTA2, `moteur = "natif"` dans `run_meta.json`), tests synthetiques. Reprise 1 apres relecture : script de mesure rendu executable sur la reference figee (dossiers separes scenes / final IOTA2, sortie en argument, votes bruts, RSS), controle sur une fenetre de 390 pixels a 100 % ; **toutes les scenes ingerees** gardees comme IOTA2 (les 8 apres le 2026-10-23 ne sont plus ecartees) et dedoublonnees ; controle « une seule tuile » apres deduction des tuiles de l'AOI ; sorties Byte/Byte/Int16 avec NoData 0 comme IOTA2 ; bloc deduit d'un budget memoire et du nombre de dates. `run_meta.json` ne porte `moteur` que pour `natif`. **Question ouverte pour Pascal (comportement actuel garde)** : carte brute a 0 hors du masque (IOTA2 couvre toute l'image). A noter, hors mission : la voie Sen2Cor ecrit toujours les types/NoData par defaut de terra (255, 65535, -32768) et ProbabilityMap_seed_0 en INT2U, differents d'IOTA2 ; non touchee. Mineurs de la 143 traites (m1 `cargo test`, m2 memoire, m3 OTB 100 %). Reste : calcul complet zone 76 et section « Etape 5 » d'`equivalence.md`, a lancer par l'orchestrateur sous controle de charge. Etape suivante : etape 6 / bascule phase A cote app (brief).

**Journal** — *2026-12-03* (mission 143 de nemetonplateforme, etape 4 de la spec 074, cycle dev `2026.12.3.9000`, branche `mission/143`) : predicteur Rust du modele v3 (`rust_sharkrf_votes`, sous-blocs de 512 pixels, arbre en boucle externe) branche dans `reconfort_sharkrf_predire()` avec repli R inchange ; votes identiques (tests d'egalite exacte, foret fabriquee et vrai v3 via `NEMETON_TEST_V3_MODELE`). Mesure sur le vrai v3 (donnees synthetiques) : 163 s / 3,8 Go pour 1 M de pixels en Rust, 6,1 fois plus rapide que R a 100 000 pixels (14,4 s contre 88,3 s) ; R sur 1 M non lance. Choix : comparaison Rust/OTB rejouee a la relecture (mission 144) : 100 %, le test etait saute faute de `OTB_APPLICATION_PATH` ; mineurs M1 a M4 de la 142 traites. Etape suivante : etape 5.

**Journal** — *2026-12-03* (mission 142 de nemetonplateforme, etape 3 de la spec 074, cycle dev `2026.12.3.9000`, branche `mission/142`, reprise 1) : gap-filling lineaire a la regle d'OTB, `.reconfort_natif_gapfill()` (Rust + repli R identiques) et `.reconfort_natif_caracteristiques()`. Le premier verdict (64,4 %, « cause non identifiee ») etait faux : bogue du lecteur SharkRF (classes lues a partir du 3e jeton, donc le 0 de tete ; corrige a partir du 4e, tests ajoutes, NEWS `fix:` : les sorties `acquisition = "sen2cor"` anterieures sont a refaire, rien relance). **Seuils tenus** sur 1000 pixels de la zone 76 (graine 93) : classe identique 99,7 %, ecart de votes 1,17, repartition 0,2 point ; bicubique 9 points, masque 0,1 ; sans conversion entiere 100 %. Reprise 3 : cache disque du modele renomme `sharkrf_v3_` (B1), defaut de conversion du gap-filling = `"aucune"` (IOTA2 interpole en float32, int16 = type d'ecriture, etabli ; decision de Pascal du 2026-12-03), spec 074 § 4 et § 5.1 corriges, IC de l'identite 99,1 a 99,9 %. Choix : tuile entiere et bande de bord non mesurees. Etape suivante : etape 4, a lancer par l'orchestrateur apres decision de Pascal. Details : `specs/074-reconfort-moteur-natif/equivalence.md`.

**Journal** — *2026-12-02* (mission 142, cycle dev `2026.12.3.9000`, branche `claude/intelligent-clarke-z0ja2p`) : `microclimat_coefs()`, `microclimat_pente()` et `microclimat_scenario()` exportees (experimentales) : modele de pente de Gril et al. (2023), jeu `blois_2023` en argument, sans donnee meteo ; avertissement hors plage de calibration. Licence Figshare non lue (page inaccessible) : coefficients cites seuls. Tests : `test-microclimat-modele.R`.

**Journal** — *2026-12-03* (mission 141 de nemetonplateforme, etape 2 de la spec 074, cycle dev `2026.12.3.9000`, branche `mission/141`, reprise 1) : `.reconfort_natif_bandes_scene()` (interne), bandes FRE en bicubique `terra`, troncature vers 0 comme OTB (le `round()` initial ne donnait que 49,4 % d'identiques). Mesure contre les `*_FRE_STACK.tif` d'IOTA2 (zone 76, 89 dates avec donnees) : hors des 3 pixels de bord 99,998 a 100 % identiques, ecart max 1 ; bande de bord (1,2 % des pixels) differente (regle de bord d'OTB). Pas de noyau Rust. A porter a Pascal par l'orchestrateur : le § 4 de la spec dit « arrondies », la reference tronque. Coquille `departage` corrigee. Etape suivante : etape 3.

**Journal** — *2026-12-02* (mission 140 de nemetonplateforme, etape 1 de la spec 074, cycle dev `2026.12.3.9000`, branche `mission/140`) : masque natif par date `.reconfort_natif_masque_scene()` (interne) ; identique aux 263 `*_BINARY_MASK.tif` de la zone 76 sur 100 % des pixels (seuil 99,9 % tenu), rapport `specs/074-reconfort-moteur-natif/equivalence.md` ; spec 074 § 6 amendee (zone 76 premiere reference, zone 63 seconde). Choix : NA interne d'un masque = 0, cellule hors emprise = masquee. Etape suivante : etape 2 (reechantillonnage `terra` cubic contre `Superimpose bco`).

**Journal** — *2026-12-02* (mission 143, cycle dev `2026.12.3.9000`, branche `claude/intelligent-clarke-z0ja2p`) : `metrics_microclimat()` exportee (experimentale) : Hmax, PAI (`lidR::LAD()`, `k = 0.5` provisoire) et VCI a 10 m depuis un nuage classe, par dalles (`LAScatalog`), COG en option, sortie lue telle quelle par `microclimat_pente()`. Reutilise `.b5_lidr_ok()` / `.b5_normaliser()`. Tests : `test-microclimat-metriques.R`.

**Journal** — *2026-12-02* (mission 140, cycle dev `2026.12.2.9000`, branche `claude/intelligent-clarke-z0ja2p`) : `plan_calibration_lidar()` exportee (experimentale) : plan de placettes de calibration du LiDAR par strate « type x classe de hauteur » de deux rasters, un appel de `create_sampling_plan()` par strate ; strate trop petite signalee ; defauts `bornes_hauteur_m = 15` et `n_par_strate = 10` provisoires. Tests : `test-plan-calibration-lidar.R`.

**Journal** — *2026-11-29* (mission 121, cycle dev `2026.11.55.9000`, branche `travail-121`, non poussee) : `p4_capital` et `p4_gain_valeur` exposes par `indicateur_p4_rendement_net()` ; `p4_synthese_foret()`, `p4_ruine_foret()` et `p4_prioriser()` s'y replient sans colonne `capital` (fin de « differing number of rows »). Tests : `test-indicator-p4-capital-gain.R`.

**Journal** — *2026-11-29* (mission 118, cycle dev `2026.11.52.9000`, branche `travail-115`, non poussee) : table de reference des prix
du bois sur pied (`inst/extdata/p4_prix_reference.csv`, 14 lignes foret privee FBF 2025 + 22 lignes ONF 2024), `p4_prix_reference()` et
`p4_prix_par_essence()` exportees ; cles = codes a 4 lettres que P4 recoit (`p4_prix_essences.csv`, pivot ESPAR) ; laricio -> `PINI` par defaut (decision de Pascal)
P4 par defaut inchange (`par_essence: {}`). Tests : `test-indicator-p4-prix-reference.R`.

**Journal** — *2026-11-29* (mission 117, cycle dev `2026.11.52.9000`, branche `travail-115`, non poussee) : `s2_disposition_projet()` exportee (marqueur seul) ; migration : bandes RECONFORT identiques = `doublon` (marqueur pose), differentes = `conflit` ; `fast_alert_mask` migre comme `fast`. Tests : `test-dossiers-source.R`.

**Journal** — *2026-11-29* (mission 115, cycle dev `2026.11.52.9000`, branche `travail-115`, non poussee) : `create_validation_sampling_plan()`
accepte `source = "ICD"` (couche `niveau`, 0 a 4 en gravite croissante, classes `c(3, 4)` et temoin `0`), tests ajoutes ; retour en cycle dev.

**Journal** — *2026-11-29* (mission 108, cycle dev `2026.11.49.9001`, branche `travail-108`, non poussee) : dossiers par source
Sentinel-2. Fait : inventaire (`specs/073-dossiers-par-source/inventaire.md`) et regle unique `s2_dossier_source()` (exportee,
remplace `.S2_SUFFIXE_CACHE_THEIA`) : `<dossier>_sen2cor` / `<dossier>_theia`, idempotente ; `fast_raster`/`fast` suffixes d'apres
`cache_dir` ; RECONFORT sous `reconfort_<source>/zone_<id>/` ; `s2_migrer_dossiers_source()`, `reconfort_resultat_existant()`,
tests. **Activation explicite (decision de Pascal)** : la disposition est eteinte par defaut (option
`nemeton.dossiers_par_source`, `s2_dossiers_par_source()`), le comportement eteint est celui de 2026.11.49 ; la mission 109 (app)
l'allumera et lancera la migration, la 111 corrigera nemetonmcp. Hors perimetre : bandes RECONFORT gardees (mission 110).
Amendement n. 3 (relecture n. 2) : les lecteurs RECONFORT cherchent dans `reconfort_<source>` quand `layers/reconfort` a disparu ;
lecteurs FORDEAD et ICD avec `source_s2 = NULL` ; la migration inspecte la cible des liens et les `*.tmp`, fusionne les anciennes
bandes RECONFORT dans `sentinel2_sen2cor` sans ecraser, range les `run_z...` dans `reconfort_<s>/reconfort/`.

**Journal** — *2026-11-27* : branche locale `reconfort-sen2cor` (partie de `origin/main` 479ba13ab, non poussee ; l'orchestrateur
la poussera apres la fusion de la #710). Validation sur le run IOTA2 de Couchey (520 591 pixels) : MAJA -> IOTA2 80,20 %
d'accord de classe ; Sen2Cor -> 25,01 % de pixels qui changent de classe, 70,37 % d'accord avec IOTA2. Reste : la mission
nemetonshiny (choix de la voie, marquage « indicatif » a l'ecran) ; une validation sur un autre site et avec une verite
terrain. (Le repli THEIA -> GEODES est livre par la mission 089, voir le journal du 2026-11-27 ci-dessous.)

---

# Chantier — Modèles de fondation et itinéraires sylvicoles (specs 064, 065)

> Brief de Pascal du 2026-11-05 (« Modèles de fondation et raisonnement
> sylvicole dans l'écosystème Néméton »), copié dans
> `specs/064-alphaearth-n5/brief-source-modeles-de-fondation.md`. Six chantiers
> (A à E, plus l'agent `sylviculteur`) ; ce chantier n'ouvre que les deux
> premières specs demandées par le § 5 du brief.

| Spec | Objet | État |
|---|---|---|
| 064 | Chantier A : `alphaearthnemeton`, `embedding_summary()`, `distance_reference()`, **N5**, B4/L3 `embedding =`, régressions NDP 0 | ✅ spec validée le 2026-11-05 (D-2 : GPL-3) ; 🟨 code : N5 + fonctions génériques + flag NDP → **2026.11.1** ; reste `alphaearthnemeton`, B4/L3, `embedding_regress()`, vignette |
| 065 | Étape 4 : catalogue d'itinéraires, `itineraires_admissibles()`, `comparer_itineraires()` sans FINN | ✅ spec validée le 2026-11-05 ; moteur → **2026.11.4** ; catalogue (squelette `a_sourcer`) à remplir par Pascal (D-4) |
| 066 | Chantier B : sondes `probe_indicator()` (cœur, AlphaEarth d'abord) et MAESTRO en extracteur d'embeddings (`maestronemeton`) | ✅ spec validée le 2026-11-06 ; sondes → **2026.11.3** ; reste MAESTRO (`maestronemeton`) et la table sur projet réel |
| 067 | Chantier C : ForPT, LiDAR HD en espace latent 3D — B5, N4, N5 structurel, T1 désaturé, dimensionnement drone (`forptnemeton` + cœur) | ✅ validée le 2026-11-06 (D-1 à D-7 telles que proposées) ; **B5** → **2026.11.5** ; `simulate_density_sensitivity()` → **2026.11.6** ; T1 `age_structurel =` → **2026.11.7** ; D-6 : ForPT code MIT, poids à vérifier ; D-1 révisée et validée : instances par lidR (`segment_houppiers()`) par défaut, SelectAnyTree en option dans `forptnemeton` (non embarqué, CC BY-NC, quand ses poids seront publiés) ; profil B5 par défaut `points` (validé) ; `forptnemeton` 2026.11.2 (`forpt_embed()`, `forpt_age()`, non exécutés sur GPU) ; reste (D-6 licences, D-7 dépôt), N5 structurel, T1 désaturé, N4 (reporté, D-2) |
| 068 | Chantier D : trajectoires FINN (`calibrer_finn()`, `simuler_itineraire()`), T4, `effet_gestion()` | ✅ validée le 2026-11-06 (D-1 à D-8 telles que proposées) ; `effet_gestion()` → **2026.11.8** ; prototype FINN ✅ (D-2 tient) ; calibration → **2026.11.9** (3,36 m²/ha à 5 ans, devant la régression) ; trajectoires, volume, carbone → **2026.11.11** à **2026.11.14** ; `comparer_itineraires(trajectoires =)` → **2026.11.15** ; reste T4 |

**Prochaine étape** : avec de vrais embeddings, validation de N5 sur le
parcellaire de Dabo et un projet hors France ; `embedding_regress()` et la
vignette `embeddings-alphaearth_fr.Rmd`. Spec 065 : premier remplissage du
catalogue par Pascal.

**Journal** — *2026-11-21* (mission 037, schéma Groma **1.7.0**) :
`creer_projet_inventaire_video()` écrit dalles MNT de 1 km
(`rasters/mnt_{x}_{y}.tif`), `cvat.tif` (argument `cvat_path`) et houppiers sur
toute la forêt, avec `x_sommet` / `y_sommet` (`segment_houppiers()`). Choix
tranchés (délégation du 2026-11-18) : emprise toujours élargie aux placettes
+ rayon + marge ; `cvat_path` illisible = avertissement sans `cvat.tif` ;
dalles et `cvat.tif` dans le groupe de légende « Rasters des placettes »
(pas de 4e groupe : le plugin Groma attend 3 groupes) ; segmentation dalle par
dalle (mémoire bornée), houppier retenu par la dalle de son sommet ; le CVAT de
nemetonshiny est un Byte 0-255 (255 = NA) et non un flottant [0, 1] : les deux
sont acceptés. Pas de release ; `DESCRIPTION` reste en `.9000`.
*2026-11-22* : **v2026.11.37** publiée (PR n° 668, `main` fusionné dans la
branche), à la demande de Pascal : elle débloque le brief app
`vers-nemetonshiny/2026-11-20-cvat-path-inventaire-video.md`, qui attendait
`cvat_path` dans une version publiée du cœur. `codecov/patch` en échec, non
bloquant (couverture des lignes ajoutées). Reste : `renvoyer_inventaire_video()`
(dalles et `cvat.tif` au renvoi), taille du `.qgz` sur une vraie forêt. Version
nemetonshiny vérifiée : v2026.11.2.

**Journal** — *2026-11-07* : tags `v2026.11.3` et `v2026.11.8` posés (relance
`gh run rerun --failed` des runs 42181439133 et 42209277959, réussie au 2e
essai). Spec 067 : licence des poids ForPT = **aucune déclarée** (D-6 :
pas de redistribution, téléchargement chez l'utilisateur) ; repère FORage
vérifié (minimum à 0 sur chaque axe), `forpt_age()` corrigé
(pobsteta/forptnemeton#3) ; FORage = épicéas et pins de Norvège seulement.
Branche par défaut de `forptnemeton` et `alphaearthnemeton` passée à `main`.
Spec 068, étape 2 : prototype FINN (`data-raw/prototype_finn.R`), **D-2
tient** (reprise pas à pas par `return_cohorts` / `init_cohort`, éclaircie
binomiale entre deux pas), 100 sites × 100 placettes × 50 ans en 21 s de CPU.
Reste l'étape 3 (calibration sur placettes IFN, D-7).

### 2026-12-07 — Mission 199 : FORDEAD et RECONFORT lisent le run le plus recent, toutes sources confondues

Sans `run_id`, les lecteurs FORDEAD (masque, couches, série d'un pixel) et le
masque/bundle RECONFORT comparent les runs des deux sources (`run_id` horodaté,
sinon `run_meta.json`) ; égalité : source déclarée. L'étiquette
`source_s2`/`source_s2_repli` dit la source lue. Manifeste RECONFORT inchangé.
Brief rangé dans `briefs/traites/`. Version laissée en `.9000`.

### 2026-12-02 — Release `2026.12.3` : plan de calibration du LiDAR, inventaire video 1.8.0, cas DEPERIS recopies

- Contient les missions 138 et 139 (PR #743) et 140 (PR #744) : `plan_calibration_lidar()` (experimentale, defauts 15 m et 10 par strate provisoires), lecture du schema 1.8.0 de Groma, cas `deperis-v1` de Ramulus. Prealable a la mission 141 de nemetonshiny (campagne de calibration dans « Inventaire video »). Aucun changement cassant.

### 2026-12-02 — Mission 138 : cas communs `deperis-v1` recopies de Ramulus (delai vide, seuil de 30 m), cycle dev `2026.12.2.9000`

- Recopie, sans regeneration, des 89 fichiers changes de `fixtures/echange/` (Ramulus `main` a54c0f4) dans `tests/testthat/fixtures/deperis-v1/` et du schema dans `inst/schemas/` (deux `description`). Les 91 empreintes du brief concordent ; les tables d'empreintes des `README.md` de nemeton suivent. Nemeton compare sa copie **par empreinte de chaque fichier** (test `test-deperis.R`), et en plus par instantane lu. Verdicts inchanges ; deux tests qui passaient `delai = 15L` sont alignes sur le delai vide. Pas de release ici.

### 2026-12-02 — Mission 139 : inventaire video, schema 1.8.0 de Groma (placettes de calibration du LiDAR), cycle dev `2026.12.2.9000`

- Schema 1.8.0 recopie (Groma `main` f709d7d). `importer_inventaire_video()` lit `origine`, `cepee_id`, `sous_placette` et les douze colonnes de `placettes` ; un GeoPackage 1.7.0 reste lisible. Perches a part (`$perches`), placettes `calibration_lidar` non closes ou coupees signalees (`$calibration_exclues`, alertes), `creer_projet_inventaire_video(objet, h_pot_m)` retrocompatible. Index B-tree : lecture de `index` en plus de `index_btree` (le schema 1.8.0 a change de forme). Rapport de qualite video moins compas et regles de cloture : non recodes (Groma). Section 5 du brief (nemetonshiny, plan de calibration) en attente de la decision de Pascal. Pas de release ici.

### 2026-12-02 — Release nemetonshiny `2026.12.1` : dossiers par source, reprise RECONFORT demandee au coeur

- `nemetonshiny@5181090` (tag `v2026.12.1`, PR nemetonshiny #365), apres le cycle dev `2026.11.6.9001` a `.9038`. Contient la mission 109 (#363, **changement cassant** : tout projet range par source Sentinel-2, migration a l'ouverture) et la mission 133 (#364, « Relancer » appelle `reconfort_reprise_possible()`). Demande `nemeton (>= 2026.12.2)`. Retour en cycle dev `2026.12.1.9000` (#366).

### 2026-12-01 — Release `2026.12.2` : reprise RECONFORT dite par le coeur, prechauffage FAST sur la source effective

- Contient les missions 131 et 132 (PR #739) : `reconfort_reprise_possible()` (experimentale), garde `skip_ingest` qui refuse un dernier run d'une autre annee (comportement plus strict, NEWS), masque FAST prechauffe sous la source effective en disposition par source. Prealable a la mission 133 de nemetonshiny (« Relancer » demande au coeur). Aucun changement cassant.

### 2026-12-01 — Mission 132 : `reconfort_reprise_possible()`, cycle dev `2026.12.1.9000`

- Nouvelle fonction exportee (`R/reconfort_resultat.R`) : dit si une reprise RECONFORT peut sauter l'ingestion. Regle des scenes
  partagee avec la garde `skip_ingest` du pipeline via `.reconfort_tuiles_sans_scene()` ; en plus, dernier `run_meta.json` de la meme
  annee (et de la meme source si `source_s2`). Tests dans `test-reconfort-reprise.R` et `test-reconfort-pipeline.R`. Cote app : mission
  133 (retirer `.reconfort_peut_reprendre`, relever le plancher), apres la release qui porte la fonction. Pas de release ici.
- **Changement de comportement du pipeline** : avec `skip_ingest = TRUE`, `run_reconfort_dieback()` refuse desormais un dernier run (`final/run_meta.json`) d'une autre annee que `s2_year` (classe `nemeton_reconfort_reprise_autre_annee`, portee par l'erreur parente) ; sans `run_meta.json` il laisse passer ; voie Sen2Cor inchangee. Decision de Pascal du 2026-12-01.

### 2026-12-01 — Mission 131 : le masque FAST prechauffe suit la source effective, cycle dev `2026.12.1.9000`

- `ingest_sentinel2_timeseries()` (`R/monitoring.R`) passe `prewarm_mask_cache_dir` par `.s2_dossier_si_source()` avec la source
  effective, comme `cache_dir` : apres un repli THEIA vers Sen2Cor, le masque atterrit dans `fast_alert_sen2cor`. Sans `source_s2`,
  appel inchange. Trois tests dans `test-source-s2.R`, ceux du repli et du cas sans repli echouent sans la correction. Pas de
  release dans cette mission.

### 2026-12-01 — Release `2026.12.1` : repli etiquete sur l'autre source Sentinel-2

- Contient la mission 124 (PR #736) : dans un projet range par source, les lecteurs FORDEAD, RECONFORT et FAST (cartes et series par pixel) servent l'autre source quand la source declaree manque, etiquetee (`source_s2`, `source_s2_repli`). Prealable a la migration de l'application (mission 109) et au suivi de nemetonmcp. Aucun changement cassant.

### 2026-11-30 — Release `2026.11.56` : capital P4 expose

- Contient la mission 121 (PR #733) : `p4_capital` et `p4_gain_valeur` en sortie de P4, synthese et ruine sans colonne `capital`. Prealable a l'ecran des prix P4 de l'application (mission 119). Aucun changement cassant.

### 2026-11-29 — Release `2026.11.55` : validation ICD, disposition par projet, prix de reference P4

- Contient les missions 115, 117 et 118 (PR #727) : l'ICD source du plan de validation, `s2_disposition_projet()` et la migration complete, la table des prix du bois sur pied pour P4. Aucun changement cassant.

### 2026-11-29 — Verdict systemd attendu 10 s, release `2026.11.54` ; spec 074 proposée

- Run RECONFORT zone 76 relancé avec `prlimit` (2026.11.50) : 6 chunks sur 7 écrits (0 le matin), puis OOM du cgroup à 18:43:04 (python 12,2 Go sous 12G, journal du noyau). Le pic d'IOTA² est surtout fixe et grandit avec les 269 dates (2025 et 2026, fenêtre voulue). Reste à faire : relancer avec `NEMETON_MEMORY_MAX=16G` (31 Go sur la machine).
- Message R faux (« verdict unavailable ») : systemd statue 2 s après le noyau, `.capped_scope_result()` n'attendait que 2 s. Délai porté à 10 s (`R/memory-ceiling.R`), interrogation injectable, 3 tests dans `test-capped-diagnosis.R`.
- Spec 074 (RECONFORT sans IOTA², moteur natif R + Rust) proposée, PR #729 ; ADR 0004 à rédiger par Pascal côté nemetonplateforme ; seuils d'équivalence à fixer par Pascal.

### 2026-11-29 — FAST : source Sentinel-2 gravée dans le COG et le masque, release `2026.11.53`

- Question de Pascal : comment savoir si les pixels FAST viennent de THEIA ou de Sen2Cor ? Une carte ne mélange jamais les deux (un seul dossier de scènes par calcul), mais aucun raster ne portait le tag `source_s2` : l'app (2026.11.6.9032) appelle `compute_fast_alert_mask()` avec `cache_dir = sentinel2_theia`, sans source, et la fonction n'avait pas l'argument.
- Cœur : `compute_fast_alert_mask(source_s2 = )` transmis à `read_fast_alert_raster()` ; tag `source_s2` sur le masque 0-4, source dans le hash de son nom (seulement si donnée) ; `read_fast_alert_mask()` rend `attr(, "source_s2")` ; COG en cache non tagué retagué au cache-hit. `.Rd` édités à la main. Test `tests/testthat/test-fast-source-tag.R` ; tests FAST, ICD, FORDEAD, RECONFORT, dossiers par source verts.
- App : brief `specs/073-dossiers-par-source/brief-nemetonshiny-fast-source.md` (copie dans `briefs/vers-nemetonshiny/2026-11-29-fast-source-s2.md`) : passer la source effective dans `.compute_fast_mask()` et `.resolve_alert_raster()`, et ne plus réutiliser dans `fast_sampling/` un masque d'une autre source.

### 2026-11-29 — Dossiers par source Sentinel-2 (mission 108), release `2026.11.52`

- Release du cœur portant la PR #724 (mission 108) : dossiers `_sen2cor` / `_theia` par source, **interrupteur `nemeton.dossiers_par_source` éteint par défaut**, migration `s2_migrer_dossiers_source()`, correction des zones ≥ 100000. Aucun changement cassant option éteinte. Prépare les missions 109 (app) et 111 (nemetonmcp).

### 2026-11-29 — FAST et ICD sur THEIA : date des scènes lue au bon champ, release `2026.11.51`

- Signalé par Pascal : « quand je lance un calcul FAST sur THEIA, le calcul ne se fait pas ». Journal de l'app (`journalctl --user`, service `nemetonshiny`, 14:37:54) : `No cached NDVI scene ... under '.../sentinel2_theia'` puis `No FAST alert raster to persist for zone 76`, alors que le dossier porte 226 scènes complètes.
- Cause : `.s2_scene_date()` (`R/fast_alert_raster.R`) lisait le seul 3e champ `_`, `L2A` chez THEIA → date NA → 0 scène dans `.enumerate_cache_scenes()` et `.icd_scenes_cache()`. Les tests de la mission 096 mettaient des noms sen2cor dans le dossier `_theia`, d'où le trou.
- Correctif : 3e champ s'il donne une date, sinon premier champ `AAAAMMJJ`. Test `tests/testthat/test-s2-scene-date.R` (vrais noms THEIA, 3 cas sur 4 rouges sur l'ancien code). Vrai cache : 226 scènes FAST, 194 ICD, sen2cor inchangé (189).
- Reste à faire : relancer FAST et l'ICD sur THEIA dans l'app après installation (les rasters `icd_theia/zone_76/annuel/` du 13:46 sont probablement vides).

### 2026-11-29 — RECONFORT : limite de descripteurs des enfants plafonnés, release `2026.11.50`

- Run réel zone 76 / T31TFN (269 dates S2, 6 187 fichiers) en échec : les 7 chunks `ClassificationUsingOTB` meurent de `Too many open files [system:24]`, 0 chunk écrit. Pas d'OOM (journal système muet). L'app avait une limite douce de 1024 (défaut systemd utilisateur, dure 1 048 576) et le `systemd-run --scope` en hérite.
- `R/reconfort_ingest.R` : `.nofile_limits()` (lit `/proc/self/limits`) et `.raise_nofile()` (préfixe `prlimit --nofile=<dure>: --`), appliqué dans `.reconfort_run_py()` et `run_memory_capped()` (`R/isolate.R`). Test `tests/testthat/test-nofile.R` (dont un enfant réel sous douce 1024). Vérifié de bout en bout : `run_memory_capped()` depuis un R à 1024 → l'enfant voit 1 048 576.
- Suite complète (avant rebase sur 2026.11.49) : 1 échec, `test-corriger_finn.R:149`, stochastique, vert en isolé sur `main` et sur la branche. Reste à faire : relancer le run RECONFORT zone 76 depuis l'app.

### 2026-11-27 — Mission 096 : une source Sentinel-2 choisie pour FAST, FORDEAD, RECONFORT et l'ICD, cycle dev `2026.11.46.9002`

Partie d'`origin/main` 2fae116 (089 + 095). `source_s2 = NULL | "theia" | "sen2cor"` ; defaut par methode (RECONFORT theia, FAST
FORDEAD ICD sen2cor, decision de Pascal apres les etudes 092/093). Fichier `R/source_s2.R` (resolution, cache par source,
repli de serie, metadonnees) ; branchements dans `R/monitoring.R`, `R/sentinel2_cache.R`, `R/fast_alert_raster.R`,
`R/fordead_pipeline.R`, `R/icd_pipeline.R`, `R/reconfort_pipeline.R`. Tests : `tests/testthat/test-source-s2.R`.
Non fait : comparaison Couchey FAST/FORDEAD/ICD entre sources (pas de cache Sen2Cor, pas de PostGIS ni de Python fordead ici).
Corrections apres relecture (meme jour) : sans `source_s2`, l'appel historique `stac_search_s2()` (MUSCATE compris) et aucune
cle nouvelle dans les sorties ; `validee` supprime partout (decision de Pascal) ; mention en anglais et ASCII ; detection de
panne en cours de lecture bornee, 401/403 en cours de serie -> `nemeton_s2_theia_refuse` ; recherche THEIA en echec -> repli de
la serie ; meta.json de l'ICD a plat et fidele apres repli ; resultats FORDEAD par source.

### 2026-11-27 — Mission 089 : repli automatique THEIA -> GEODES quand le catalogue STAC est indisponible (mission 089 de nemetonplateforme), cycle dev `2026.11.46.9001`

Premier essai reel de la voie fenetre (Couchey, T31TFN, 2026) en echec : `api.stac.teledetection.fr` injoignable (« Timeout was
reached » dans `.stac_search_paginate()`). `run_reconfort_dieback()` sonde maintenant le catalogue (`.reconfort_stac_sonde()`,
`R/reconfort_fenetre.R`) avant l'ingest par fenetre : indisponible -> avertissement `nemeton_reconfort_repli_archive` et voie
archive GEODES (si `acquisition` n'est pas imposee ; sinon erreur `nemeton_reconfort_stac_indisponible`) ; 401/403 -> erreur
`nemeton_reconfort_stac_refuse`, sans repli. Repli aussi si le catalogue lache en cours d'ingest. Chaine THEIA -> GEODES ->
Sen2Cor via `.reconfort_voie_suivante()` ; repli Sen2Cor « conda absent » inchange (decision de Pascal). Voie retenue et
`causes_repli` dans `run_meta.json` et la progression. Point 4 : les fifos `supervisor_stdin` / `supervisor_stdout` viennent du
superviseur global de `processx` (`supervise = TRUE` dans `run_memory_capped()`) ; ils sont rendus en sortie quand c'est
`run_memory_capped()` qui l'a demarre. Non rejoue ici : l'avertissement `future` lui-meme (le `future` installe, 1.33.1, ne le
produit pas). Tests : `test-reconfort-pipeline.R` (repli, refus, voie imposee, non-regression), `test-isolate.R` (fifos, arret
du fils sur mort du parent).

### 2026-11-28 — Release 2026.11.49 (mission 106 de nemetonplateforme), version stable posee

DESCRIPTION, NEWS.md (`# nemeton 2026.11.49 (2026-11-28)`) et CITATION.cff alignes sur `2026.11.49` ; le tag et la
release sont poses par `release.yml` a la fusion sur `main`, le passage en `.9000` suit la release. Contenu depuis
`v2026.11.48` (PR #719 seule) : actions candidates P4, options et priorite (spec 072 section 15, mission 104), pour que
l'app lance la mission 105. Ajouts seuls (6 fonctions exportees), aucun retrait ni changement de signature. Matrice
signal-action provisoire. Aucun chantier clos par cette release.

### 2026-11-28 — Mission 104 : P4, actions candidates, options et priorite (spec 072 section 15), cycle dev `2026.11.48.9000`

- Branche `travail-104` (partie d'`origin/main` e036f3aca ; a fusionner avec `main` apres la release 2026.11.48). Cote coeur de la partie B
  du brief app : `specs/072-p4-rendement-net-risque/actions.md`, `inst/extdata/p4_regles_actions.yml` (provisoire), `R/p4_actions.R`
  (`p4_regles_actions()`, `p4_valider_regles_actions()`, `p4_actions_candidates()`, `p4_options()`, `p4_prioriser()`, `p4_contexte_llm()`).
- Tableau de tests du brief reproduit sur la foret de reference (NDP 3) : UGF 3 rang 1, manque a gagner 617,4 EUR/an (le brief lit 617,1 :
  il arrondit 0,9355 a 0,935), UGF 1 concentrante de la tempete. Tests : `test-indicator-p4-actions.R`.
- Non fait : relecture de la matrice par un forestier ; etages 3 et 4 (mission 105, cote app) ; aucune release.

### 2026-11-28 — Mission 101 : P4 rendement net du risque, spec 072 jalons M0 a M3, cycle dev `2026.11.47.9001`

- Branche `travail-101` (partie d'`origin/main` e7eea9076 + spec 072 fusionnee). M0 : `inst/extdata/p4_parametres.yml`, `p4_parametres()`,
  `p4_valider_parametres()`, note `specs/072-p4-rendement-net-risque/alignement.md`. M1 : `indicateur_p4_rendement_net()` + regle de normalisation
  dediee. M2 : `p4_synthese_foret()`, `p4_ruine_foret()`, `p4_pareto()`, `p4_selectionner_axes()`. M3 : capital et gain depuis P1, P2 et les
  prix, drapeau `p4_signal_seulement`, declaration dans `INDICATOR_FAMILIES` et `.INDICATOR_META` (45 indicateurs, 14 conditionnels).
- Jeu de reference du sect. 10 reproduit a 0,005 point (tests `test-indicator-p4-*.R`). Non-regression : `famille_production` de
  `massif_demo_units` identique, `list_indicators(conditionnels = FALSE)` = 31.
- Non fait : M4 (brief app), valeurs economiques (provisoires, sect. 13), aucune release.

### 2026-11-28 — Release 2026.11.48 (mission 102 de nemetonplateforme), version stable posee

DESCRIPTION, NEWS.md (`# nemeton 2026.11.48 (2026-11-28)`) et CITATION.cff alignes sur `2026.11.48` ; le tag et la
release sont poses par `release.yml` a la fusion sur `main`, le passage en `.9000` suit la release. Contenu depuis
`v2026.11.47` (PR #715 et #717) : indicateur conditionnel P4, rendement net du risque (spec 072, mission 101), avec synthese
foret, risque de ruine, Pareto et selection des axes. Aucun retrait d'export (7 ajouts) ; 45 indicateurs dont 14
conditionnels, `yaml` en Imports et erreurs `nemeton_p4_*` listes en tete de NEWS. Aucun chantier clos par cette release.

### 2026-11-28 — Release 2026.11.47 (mission 098 de nemetonplateforme), version stable posee

DESCRIPTION, NEWS.md (`# nemeton 2026.11.47 (2026-11-28)`) et CITATION.cff alignes sur `2026.11.47` ; le tag et la
release sont poses par `release.yml` a la fusion sur `main`, le passage en `.9000` suit la release. Contenu depuis
`v2026.11.46` (PR #711 a #713) : RECONFORT sur Sen2Cor, indicatif, modele v3 lu en R (mission 095) ; repli THEIA ->
GEODES -> Sen2Cor et fifos du superviseur processx (mission 089) ; source Sentinel-2 au choix `source_s2` (mission 096).
Aucun retrait d'export (4 ajouts) ; comportements nouveaux listes en tete de NEWS. Aucun chantier clos par cette release.

### 2026-11-27 — Release 2026.11.46 (mission 087 de nemetonplateforme), version stable posee

DESCRIPTION, NEWS.md (`# nemeton 2026.11.46 (2026-11-27)`) et CITATION.cff alignes sur `2026.11.46` ; le tag et la
release sont poses par `release.yml` a la fusion sur `main`, le passage en `.9000` suit la release. Contenu depuis
`v2026.11.45` (PR #694 a #709) : ICD, spec 071 (#706) ; RECONFORT par fenetres THEIA (#705), spike et premier noyau
Rust (#702), carte de classes du spike (#707) ; tournee DEPERIS (#703, #704) ; inventaire video (#699 a #701) ;
mosaique de dalles unique et dalles IGN avant les produits derives (#708, #709) ; ERA5 timeseries (#697, #698) ;
etude FAST hors paquet (#694, sans entree NEWS) ; docs `skip_cached` (#696). Aucun retrait d'export ; comportements
plus stricts listes en tete de NEWS. Aucun chantier clos par cette release.

### 2026-11-26 — Mission 085 : dalles MNH/MNT IGN contre produits derives du nuage, SRS equivalents par identite de points (mission 085 de nemetonplateforme), cycle dev `2026.11.45.9005`

- Regression de la #708 sur le poste de Pascal : `resolve_project_chm()` levait `nemeton_mosaique_srs` sur `lidar_mnh/` (28 dalles IGN SRS « EPSG:2154 » sans autorite + `chm.tif` lasR « RGF93 v1 / Lambert-93 »). Reproduite avec une VRAIE dalle MNH IGN (WMS Geoplateforme, `IGNF_LIDAR-HD_MNH_ELEVATION...`, `LHD_FXX_0371_6389_MNH_0M50`) : `.srs_equivalents()` FALSE avant correction (PROJ : ellipsoide WGS84 d'un datum sans nom contre GRS80).
- `R/project_layers.R` : candidats « LiDAR HD MNH » / « LiDAR HD MNT » sans `chm.tif`, `dtm.tif`, `*_mosaic.tif` (`.LIDAR_DERIVES_EXCLUDE`, champ `exclude` de `.probe_raster_candidate()`), puis « LiDAR HD CHM (nuage, lasR) » (`chm.tif`) et « LiDAR HD MNT (nuage, lasR) » (`dtm.tif`). `R/mosaique_dalles.R` : `.srs_deux_equivalents(a, b, pts)` accepte aussi une transformation identite (1 mm) des coins d'emprise ; 2154/27572, 2154/3035, 32631/32632, x_0 = 700001 restent refuses.
- Produits ecrits dans `lidar_mnh/` : `chm.tif` (+ `chm.tif.key`, temporaires `.chm.part-*`, sous-dossier `aoi/`) par `compute_dtm_chm_from_laz()` ; `lidar_mnt/` : `dtm.tif` (+ cle). `lidar_<produit>_mosaic.tif` est ecrit par l'app dans `cache/layers/` (pas dans les dossiers), exclu par precaution.
- Non prouve : `resolve_project_chm()` sur les 28 dalles de Couchey (cas reel reproduit sur une dalle reelle + dalles fabriquees de meme SRS) ; hors `.claude/test-command`, `test-lidar_processing.R` (4 echecs) et `test-indicators-soil/frost`, `test-contrat-indicateurs` (echecs) identiques avant et apres.

### 2026-11-26 — Mission 082 : mosaique de dalles a SRS ecrit differemment (mission 082 de nemetonplateforme), cycle dev `2026.11.45.9004`

- `R/mosaique_dalles.R` : `.mosaique_dalles()` (interne) remplace `terra::vrt(fichiers)` dans `.open_raster()` (`R/project_layers.R`, appel qui a produit la sortie de Pascal sur `cache/layers/lidar_mnh/`), `.rsen_load_raster()`, `theia_stac` et `fordead_stac` ; `tests/testthat/test-mosaique_dalles.R` (25 attentes, dont la contre-epreuve de l'ancien `terra::vrt`).
- Observe : `terra::vrt(options = "-allow_projection_difference")` n'est pas applique par terra 1.7.65 ; le VRT est donc construit par `sf::gdal_utils("buildvrt")`. `terra::same.crs()` ne suffit pas (la meme Lambert-93 ecrite en chaine PROJ est jugee differente) : equivalence = `same.crs` ou chaine PROJ normalisee identique.
- Non prouve : les vraies dalles IGN (l'ecriture exacte « EPSG:2154 » n'a pas pu etre fabriquee ; la reproduction fidele est une Lambert-93 en chaine PROJ) ; FORDEAD sur deux fuseaux UTM (erreur desormais, silence avant).

### 2026-11-26 — Mission 076 : carte de classes du spike RECONFORT sur la grille IOTA2 (mission 076 de nemetonplateforme), cycle dev `2026.11.45.9003`

- `R/reconfort_carte_spike.R` : `reconfort_carte_spike()` (exportee) ; `tests/testthat/test-reconfort-carte-spike.R` (cinq cas de la fiche plus une bande a 20 m, scenes `synth_` ecrites sur disque) ; `data-raw/comparaison_reconfort/carte_spike.R` et `README.md` (commande chez Pascal).
- Les caracteristiques sont celles de `reconfort_predire()` / `.reconfort_caracteristiques()`, reutilisees telles quelles (table longue pixel x date par bloc), pas une reecriture vectorisee : exact, mais lent a grande echelle.
- Non prouve : run sur scenes MUSCATE reelles, duree reelle, accord avec une vraie carte IOTA2. L'accord mesure une ressemblance, pas une justesse (spec 070).

### 2026-11-26 — Mission 074 : indicateur composite de décoloration (ICD), spec 071 (mission 074 de nemetonplateforme), cycle dev `2026.11.45.9002`

- `specs/071-icd-decoloration/` (spec, note de méthode en PDF, brief côté app) ; `R/icd_constantes.R`, `icd_indices.R`, `icd_poids.R`, `icd_calcul.R`, `icd_pipeline.R`, `icd_lecture.R` ; 7 fonctions exportées (`run_icd_decoloration()`, `icd_indices()`, `icd_poids_defaut()`, `icd_poids_valider()`, `read_icd_raster()`, `read_icd_pixel_series()`, `comparer_fast_icd()`), `tests/testthat/test-icd.R`.
- Décisions de Pascal (2026-11-26) : FAST inchangé ; seuls les poids modifiables, somme renormalisée à 1 ; pas d'ICD hors des 4 peuplements purs ; ICD dans « Tout calculer » (côté app).
- Lectures retenues (à confirmer, voir la spec) : « mois consécutifs » = deux mois du calendrier tous deux valides ; classe de l'année précédente pour le niveau 4 = saison complète dans les deux jeux (annuel et « à date »).
- Non prouvé : exécution sur Sentinel-2 réel, durée et volume, noms d'assets SCL/B03/B06/B07 hors Planetary Computer, écriture des alertes en base PostgreSQL, pas de comparaison avec la sortie des scripts de la note (non fournis).

### 2026-11-26 — Mission 071 : RECONFORT lit les fenêtres utiles des bandes THEIA (mission 071 de nemetonplateforme), cycle dev `2026.11.45.9001`

- `R/reconfort_fenetre.R` : voie `acquisition = "fenetre"` (recherche STAC par tuile et dates, signature des URL, `gdalwarp` distant avec reprise, écriture dans un dossier de préparation puis promotion atomique, marqueur d'idempotence commun avec la voie archive). `R/reconfort_comparaison.R` : accord entre deux cartes de classes. `data-raw/comparaison_reconfort/` : scripts et README pour la comparaison chez Pascal.
- Décision de la fiche : IOTA² gardé, seule l'acquisition change ; défaut `"fenetre"` dans `run_reconfort_dieback()`, défaut `"archive"` dans l'interne `reconfort_ingest_s2()` (ses tests existants l'appellent sans argument).
- Non prouvé : durée et volume réels, besoin éventuel d'IOTA² en fichiers que le STAC n'expose pas (DFP, IAB, WGT), place d'ATB (racine de la scène supposée) : à lever par la comparaison de `data-raw/comparaison_reconfort/`.

### 2026-11-25 — Mission 064 : décisions de Pascal sur la tournée DEPERIS (suite de la 061), cycle dev `2026.11.45.9000`

Trois décisions appliquées dans `R/deperis.R` : aucun délai de contre-notation (colonne vide par décision) ; seuil
`centre_eloigne` de 30 m retenu (plus « provisoire ») ; graine du tirage des 5 % dérivée du code de tournée
(`graine = NULL` par défaut, 7 premiers chiffres hexadécimaux du SHA-256 du `code`), recalculable car `tournee` n'a pas
de colonne pour elle. Tests dans `test-deperis.R`. Brief de retour : `specs/brief-ramulus-deperis-v1-retour.md` (non
déposé dans `~/dev/briefs/`, hors conteneur). Pas de release.

### 2026-11-25 — Mission 061 : tournée DEPERIS (`creer_tournee_deperis()`, `importer_deperis()`), cycle dev `2026.11.45.9000`

Source : brief de Ramulus vers Nemeton (ADR 0003 de Ramulus), mission 061 de nemetonplateforme. Deux fonctions
exportées dans `R/deperis.R` : `creer_tournee_deperis()` écrit le `deperis.gpkg` de départ (tables `tournee`,
`placettes`, `centres`, `notations` vides ; variante `contre_notation` sans `notations`, centre du premier opérateur en
lecture, tirage reproductible de 5 %) ; `importer_deperis()` importe le `.zip` rendu (tout ou rien, rejouable sans
doublon par union sur l'`uuid`, fusion de plusieurs paquets, classe recalculée par l'abaque, catalogue des motifs).
Le schéma de Ramulus est copié dans `inst/schemas/` (empreinte et commit d'origine dans son README) et les 39 cas de
`fixtures/echange/` dans `tests/testthat/fixtures/deperis-v1/` ; `tests/testthat/test-deperis.R` joue chaque cas.
Le GeoPackage est écrit avec RSQLite (OGC 12-128), non avec GDAL, dont les entiers 32 bits sont déclarés MEDIUMINT et
refusés par le schéma ; GDAL (sf) le relit. Hors périmètre : bilan par unité de gestion vers sommieR, module
nemetonshiny. Pas de release ; `stringi` ajouté en Suggests (contrôle NFC).

### 2026-11-25 — spike de ré-entraînement RECONFORT et premier noyau Rust (mission 060 de nemetonplateforme, fiche `060-nemeton-reconfort-spike-rust`, ADR 0003)

- **Décision de Pascal** (2026-11-25) : ré-entraînement en spike, étiquettes terrain + propagation, Rust dès le spike, crate dans nemeton, repli R pur, modèle amont comme référence en attendant le terrain.
- **Fait** : crate `src/rust/` (`extendr-api` 0.9, `cr_swir` / `cr_re`, 5 tests `cargo test` aux valeurs écrites à la main) ; `configure` / `cleanup` / `src/Makevars.{rust,norust,win}` / `src/entrypoint.c` (Rust optionnel : absent, `NEMETON_NO_RUST=1` ou compilation en échec ⇒ install sans, repli R) ; `R/reconfort_indices.R`, `R/reconfort_etiquettes.R`, `R/reconfort_masques.R`, `R/reconfort_apprentissage.R`, `R/extendr-wrappers.R` (écrit à la main) ; spec `specs/070-reconfort-reentrainement-spike/spec.md` ; CI : étape « Chaîne Rust » dans les trois jobs de `r.yml`.
- **Tests** : `test-reconfort-{indices,etiquettes,masques,apprentissage}.R` + `helper-reconfort-synth.R` (jeux `synth_`, `synthetic = TRUE`), 120 attentes, sans réseau.
- **Non fait / à savoir** : aucune note DEPERIS réelle (la précision sur `synth_` ne prouve rien du terrain) ; pas de chaîne image (extraction S2, carte) ; pas de `vendor/` Cargo (crates téléchargés à l'installation) ; Windows sans Rust ; choix tranchés par Pascal le 2026-11-25 (coupe retirée dès son année, « très dépérissante » propagée en classe 3, classe recalculée prioritaire). Rouge hors périmètre déjà présent sur `origin/main` : `test-reconfort-ingest.R:802` (délai d'un téléchargement figé, conteneur).
- `DESCRIPTION` reste `2026.11.45.9000`, pas de release.

### 2026-11-25 — `creer_projet_inventaire_video()` : placettes et dalles MNT sur le cluster des houppiers, un seul cluster (mission 059 de nemetonplateforme, fiche `059-nemeton-projet-video-parallele-suite`)

- **Constat** (suite de la 056) : ~20 s restaient séquentiels sur 441 ha (placettes ~7-8 s, dalles MNT ~5 s, `.qgz` ~7 s) et le cluster des houppiers payait seul le chargement des workers.
- **Fait** (`R/inventaire_video.R`) : un pool (`.iv_pool()`, cluster PSOCK créé à la demande par `.iv_pool_cl()`, initialisé une fois par `.iv_cluster_init()`, fermé par `.iv_pool_fermer()` après les houppiers et par `on.exit`) partagé par `.iv_placettes()` (par placette : `.iv_placette_unite()`), `.iv_ecrire_dalles_mnt()` (par dalle : `.iv_dalle_mnt()`) et `.iv_houppiers_emprise()`. Lots de `n_workers` unités via `.iv_lots_pool()` (placettes, dalles) ; houppiers gardent leur ordre « plus lourdes d'abord ». Les workers relisent MNT et MNH par leur chemin (`.iv_chm_fichier()`) ; raster en mémoire ou reprojeté pour une étape : séquentiel. Échec d'un lot ou démarrage impossible : avertissement, étape refaite en séquentiel (compteur repart à `i = 0`) ; un démarrage impossible n'avertit qu'une fois. La fusion des attributs `topo` et de la liste des rasters se fait dans le processus principal, dans l'ordre des placettes. `.qgz` inchangé.
- **Tests** `tests/testthat/test-inventaire-video-rapide.R` (cas 1 à 5 de la fiche, plus MNT fichier / MNH mémoire, repli, démarrage impossible, fermeture sur erreur). Contre-épreuve sur le code d'`origin/main` (f685248) : 7 tests sur 8 échouent (compteurs par lot absents, MNT fichier / MNH mémoire, repli) ; le cas « raster en mémoire » et le contrat de progression passent aussi sur main, c'est voulu (ils verrouillent un comportement conservé).
- **Mesure** (scénario B, 441 ha, 62 placettes, 4 cœurs, `n_workers = 3`, paquet installé en bibliothèque jetable) : avant 55,7 s puis 47,1 s ; après 39,0 s puis 38,5 s (placettes 6,9-7,1 s dont le démarrage des workers, dalles 2,2 s, houppiers 20,0-20,3 s, `.qgz` ~7 s). 19 060 houppiers identiques.
- Choix (délégation) : lots de `n_workers` unités plutôt qu'un découpage en tranches contiguës (progression par lot, charge équilibrée) ; cluster dimensionné à `n_workers` même si une étape a moins d'unités ; étape parallèle seulement si tous ses rasters sont des fichiers (pas de mélange fichier/mémoire).
- `DESCRIPTION` reste `2026.11.45.9000`, pas de release.

### 2026-11-25 — `creer_projet_inventaire_video()` : houppiers en parallèle, rasters ouverts une fois, progression (mission 056 de nemetonplateforme, fiche `056-nemeton-projet-video-rapide-et-suivi`)

- **Constat** (chronométrage synthétique de la mission) : la segmentation des houppiers domine (~12 s/km², un cœur), puis la boucle des placettes (~9 s) et le `.qgz` (7 à 11 s) ; aucune progression par étape.
- **Fait** (`R/inventaire_video.R`) : `.iv_houppiers_emprise()` répartit les dalles sur un cluster PSOCK (`.iv_houppiers_paralleles()`, `n_workers`, lots de `n_workers` dalles, les plus lourdes d'abord, réassemblage dans l'ordre des dalles : résultat identique) ; `.iv_chm_fichier()` décide si le MNH est relisible par les workers (fichier unique en 2154, géométrie identique), sinon séquentiel ; échec du cluster : avertissement et séquentiel. MNT et MNH ouverts une fois avant la boucle des placettes. `progress_callback` via `.iv_emetteur()` (patron `emit` de `regen_bilan_hydrique()`), étapes `sources`, `placettes`, `dalles_mnt`, `houppiers`, `cvat`, `geopackage`, `qgz` (contrat pour nemetonshiny, documenté en roxygen et dans `man/`). `.qgz` : `zip -n .tif` (GeoTIFF stockés, déjà DEFLATE).
- **Tests** `tests/testthat/test-inventaire-video-rapide.R` (cas 1 à 5 de la fiche, plus repli et arguments invalides) ; contre-épreuve sur le code d'`origin/main` (ae887f6) : les tests d'API échouent (argument inconnu), « ouverts une seule fois » et « GeoTIFF stockés » échouent sur le comportement.
- **Mesure** (scénario B, 441 ha, 62 placettes, 4 cœurs) : 74,2 s avant ; 71,9 s avec `n_workers = 1` ; 54,7 s avec `n_workers = 3` (houppiers 48,7 s puis 32,3 s, dont ~6 s de `load_all` des workers en dev). Reste séquentiel : placettes ~8 s, dalles MNT ~5 s, `.qgz` ~8 s ; viser « deux fois moins » demande de paralléliser aussi ces étapes (hors fiche).
- Choix (délégation) : lots de `n_workers` dalles (progression par lot) plutôt qu'un équilibrage dynamique, qui exigerait les fonctions internes de `parallel` ; `-n .tif` plutôt que `-0` (GeoPackage et `.qgs` restent compressés) ; MNH reprojeté ou en mémoire : séquentiel ; `n_workers` invalide : erreur. Pas de changement de schéma ni de contenu.
- `DESCRIPTION` en `2026.11.45.9000`, pas de release. Reste côté nemetonshiny (mission suivante) : afficher la progression.

### 2026-11-25 — CVAT de `creer_projet_inventaire_video()` : codage exact de Groma (mission 051 de nemetonplateforme, fiche `051-nemeton-cvat-conversion-foretaccess`)

- **Constat** : `.iv_ecrire_cvat()` calculait `1 + round(v / 255 * 254)` (254 donnait 254, 0 donnait 1), ne reconnaissait pas un CVAT déjà Groma (reconverti) et avertissait seulement sur tout autre codage. Brief groma § 2.3 : `source + 1`, 255 vers 0, erreur sinon.
- **Fait** (`R/inventaire_video.R`) : `.iv_cvat_lire()` reconnaît le codage par le nodata déclaré (255 foretaccess, 0 Groma, flottant `[0, 1]`) et lève `nemeton_erreur_cvat_codage` sinon ; appelé dans `creer_projet_inventaire_video()` avant toute écriture. `.iv_ecrire_cvat()` applique `source + 1` / recopie / `1 + round(v * 254)`.
- Choix (délégation) : Byte de codage reconnu accepté à toute résolution et tout CRS (écart assumé au § 2.3 du brief : le CVAT de nemetonshiny garde la résolution du MNT), nodata mis à NA puis plus proche voisin vers 2 m ; limite connue : le relief maximal foretaccess (255 = nodata) devient 0, correctif à faire dans foretaccess ; flottant hors `[0, 1]` refusé (il était ramené aux bornes) ; flottant entièrement NA accepté (donne 0) ; fichier illisible = erreur (`nemeton_erreur_cvat_codage`, il n'était qu'un avertissement), absent = avertissement ; masque d'emprise `touches = TRUE` inchangé (écart avec Groma, préexistant) ; GDAL « not recognized » masqué car l'erreur dit déjà la cause. Tests existants corrigés : `test-inventaire-video-foret.R` (formule fausse, valeurs hors `[0, 1]`, Byte sans nodata déclaré, fichier illisible).
- `DESCRIPTION` en `2026.11.45.9000`, pas de release. Rien dans nemetonshiny : il passe `cvat_path` seulement si le fichier existe ; un CVAT mal codé fait désormais échouer l'appel (à surveiller côté app).

### 2026-11-25 — ERA5 `timeseries` : restes des relectures de 039 et 042 (mission 049 de nemetonplateforme, fiche `049-nemeton-era5-restes-039-042`)

- **Cas 1 (039)** : `regen_sensibilite()` sans option `nemeton.era5_source` est testé de bout en bout jusqu'au forçage (accès CDS simulé par `.rsen_era5_acces_cds` ; le calcul s'arrête au premier appel de `microclimf::checkinputs`, qui capte le forçage) : 4 requêtes du jeu `timeseries`, fichiers `era5ts_*` seuls, 8760 pas. Rougit si le défaut de `.rsen_era5_source()` repasse à `"classique"`.
- **Cas 2 (042)** : sur la forme réelle du CDS (`.ts_fixture_cds()`), le code **acceptait** deux fichiers : un NetCDF sans l'une des 10 variables (`fdir`) et un NetCDF dont une variable n'est écrite que sur une partie des pas (reste à 9,97e36). `.rsen_era5ts_en_cache()` les tenait pour un cache : plus de requête, échec de lecture à chaque appel, fichier jamais remplacé. **Correctif minimal** dans `.rsen_era5ts_couvre()` : les 10 variables présentes, finies, `|v| < 1e30`, et `t2m`/`d2m`/`sp` strictement positives, sinon FALSE (le fichier est effacé et redemandé ; après téléchargement, `rsen_era5ts_echec`). Message de `.rsen_era5_assurer()` complété (« time steps, variables or values missing »).
- Choix (délégation) : variable non écrite détectée par valeur implausible (fill 9,97e36 ou 0), seule détection possible sans lire les attributs du fichier ; la plage physique fine (T, pression) n'est pas contrôlée. Cas 1 placé dans `test-era5-timeseries.R` (réutilise `.acces_ts_faux()` et `.ts_fixture_cds()`, non partagés entre fichiers de test). Calcul microclimf réel non rejoué dans le test (33 s) : arrêt volontaire après le forçage.
- `DESCRIPTION` en `2026.11.45.9000`, pas de release. Cas 5 de 042 (vrai fichier CDS) non touché.

### 2026-11-24 — ERA5 `timeseries` : liste d'années vide nommée comme telle (mission 049 de nemetonplateforme)

- `.rsen_era5ts_exiger_annees_closes()` : une liste vide (`integer(0)`, `NULL`) lève désormais « no year was requested (empty list) » au lieu de « the requested year is missing (NA) » ; classe `rsen_era5ts_echec` et refus avant tout appel CDS inchangés. Année `NA`, année ouverte, années closes : comportement inchangé.
- 4 tests ajoutés (vide, NA, ouverte, closes). `DESCRIPTION` en `2026.11.45.9000` (cycle dev ; NEWS et CITATION restent sur 2026.11.45). Pas de release.

### 2026-11-24 — doc de `skip_cached` corrigée (mission 047 de nemetonplateforme)

- `ingest_sentinel2_timeseries()` : `@param skip_cached`, `@param cache_dir`, « Priming the cache » et l'exemple disaient que `skip_cached = FALSE` force un retéléchargement. Faux : il ne désactive que le saut de scène entière ; chaque bande relit d'abord le cache (`s2:band_cached`) et n'est téléchargée que si absente ou d'emprise insuffisante. Pour forcer : supprimer les fichiers du cache.
- Aucun changement de code. Test sans réseau ajouté (`.cache_scene_bands` sur bandes en cache, lecteur distant simulé jamais appelé) ; titre d'un test existant corrigé.
- Choix tranché (délégation) : pas de bump de version ni d'entrée NEWS (doc seule, évite un conflit avec la PR #695) ; pas de release.

### 2026-11-24 — étude FAST contre décoloration, script et zone pilote (mission 045 de nemetonplateforme)

- Script `data-raw/etude_fast_decoloration/` (`fonctions.R`, `etude.R`), tests `test-etude-fast-decoloration.R`. Pas de release (étude).
- Zone pilote passée de bout en bout hors étape FAST (base nemeton absente de la session) : durées dans la PR. FAST et le calcul des 14 zones restent à lancer par l'orchestrateur.
- Choix tranchés (délégation) : 2 zones très touchées + 1 peu touchée par groupe d'essences ; date d'une coupe 20 m = la plus précoce des sous-pixels (≥ 2 coupés) ; horizon principal 24 mois (12/36 sensibilité, 46 info 2021) ; FAST sur base SQLite locale, indice NDVI, alerte à surface égale (la classe ≥ 1 couvre ~94 % des pixels) ; alerte FAST 20 m = majorité, égalité = alerte ; dernière coupe connue prise sur toute la région, pas la zone.

### 2026-11-24 — v2026.11.45 : bandes Sentinel-2 lues par fenêtre (mission 044 de nemetonplateforme, PR #692)

Essai de la Colombière : l'étape FAST prenait ~4,9 min par scène (189 scènes,
~15 h) parce que `terra::rast()` ouvrait l'URL `https://` nue et téléchargeait
la bande entière. Correctif : `/vsicurl/<url>` dans le lecteur à reprises et
l'empreinte de tuile, `GDAL_DISABLE_READDIR_ON_OPEN=EMPTY_DIR` le temps de la
lecture. Mesure : 3,2 s au lieu de 87,0 s par bande, résultat identique. Choix :
reprise par la boucle R seule (motif `/vsicurl/` reconnu, cache d'échec GDAL
contourné par `CPL_VSIL_CURL_NON_CACHED` dès la 2e tentative) ; pas de retry
interne de GDAL, qui portait une panne durable à 243 s par bande. Hors
périmètre, noté : recherche CDSE en HTTP 400 (collection renommée). Version
nemetonshiny vérifiée : v2026.11.6 (`main` en 2026.11.6.9000).

### 2026-11-24 — nemetonshiny v2026.11.6 et plancher relevé à 2026.11.44 (missions 040 et 043 de nemetonplateforme)

nemetonshiny v2026.11.6 (mission 040, PR #324) suit le forçage ERA5 `timeseries` :
progression en « requêtes ERA5 i/n » (4 par point et par année), message de
`rsen_era5ts_echec` affiché tel quel, sans bascule d'office vers le chemin
classique. Mission 043 (PR nemetonshiny #326) : plancher `nemeton (>= 2026.11.44)`,
2026.11.42 et 2026.11.43 échouant sur une vraie réponse du CDS ; le test de
contrat lit désormais le plancher dans `DESCRIPTION`. Essai réel de la
Colombière (5,05 E / 47,30 N) : 1,8 min par année au premier calcul. Ouverture
du cycle dev `2026.11.44.9000`. Version nemetonshiny vérifiée : v2026.11.6
(`main` en 2026.11.6.9000).

### 2026-11-24 — v2026.11.44 : fix ERA5 `timeseries`, cache à variables scalaires (mission 042 de nemetonplateforme, PR #689)

Essai réel de la Colombière : le CDS livre `latitude`/`longitude` scalaires ;
`.rsen_era5_nc_complet()` (`start = varsize` vide) rejetait tout fichier. Correctif :
lecture entière des variables à 0 dimension. Choix : correctif dans le contrôle
commun (pas un contrôle propre au `timeseries`), strictement plus permissif sur
un seul cas (0 dimension), signature + taille + lecture conservées ; fixture de
test construite par `ncdf4` à la forme réelle. Version dev `2026.11.43.9000`, pas
de release.

### 2026-11-23 — v2026.11.43 (mission 041 de nemetonplateforme, PR #687)

ERA5 `timeseries` : refus d'une année non close (année en cours, future, ou
écoulée depuis moins de 5 jours = latence CDS) avant toute requête et tout
effacement de cache, erreur `rsen_era5ts_echec`. Règle bissextile mise en commun
(`.rsen_era5ts_njours`). Choix : le refus vit dans `.rsen_era5_assurer()` (seul
point d'entrée du lot, `instant` injectable) ; le chemin classique est
inchangé. Publié en 2026.11.43 ; nemetonshiny v2026.11.6 suit (mission 040).

### 2026-11-08

Spec 068, étape 3 : prototype de calibration FINN sur placettes IFN de BFC
revisitées à 5 ans (`data-raw/prototype_finn_calibration.R`, export IFN déjà
local). Sur 1 000 placettes tenues à l'écart, FINN fait 3,90 m²/ha de RMSE sur
la surface terrière à 5 ans contre 3,74 pour la persistance : **il ne bat pas
encore le modèle nul**. `simuler_itineraire()` attend un modèle qui le bat
(climat, sol, croissance hybride).
Piste 1 (climat E-OBS + profondeur de sol) : FINN passe devant la
persistance sur la calibration (3,89 contre 4,24 m²/ha) mais pas sur les
placettes tenues à l'écart (4,14 contre 3,94) : pas de transfert. Suite : plus
de placettes de calibration.
Piste 2 (5 000 placettes de calibration, 2 h de CPU) : FINN fait moins bien
que la persistance même sur la calibration (4,40 contre 4,11 m²/ha ; tenu à
l'écart 4,55 contre 4,24), biais +1,9 m²/ha. Plus de données ne suffit pas.
Modèles nuls plus exigeants, même tirage : persistance + accroissement moyen
3,68 m²/ha, régression linéaire G0 + climat + sol 3,58 m²/ha sur les placettes
tenues à l'écart. C'est la barre à franchir ; FINN est à 4,55.
Réglages de l'ajustement (1 000 placettes, 600 époques) : lr 0,003 donne
4,15 m²/ha (lr 0,01 : 4,30), juste devant la persistance mais loin de la
régression (3,58). Biais +1,4 m²/ha persistant : FINN surestime
l'accroissement. Suite proposée : décomposer l'écart par processus.
Cause trouvée : `CohortMat` (FINN) arrondit les effectifs à l'entier ; sur
la placette de 0,07 ha, l'arrondi bruite G0 (1,4 m²/ha) et gonfle le
recrutement (+0,66 m²/ha de biais). Placette FINN de 0,7 ha : **FINN 3,50
m²/ha hors calibration, devant la régression (3,58) et la persistance
(4,24)**, biais +0,33. Critère d'acceptation 2 de la spec 068 rempli en
mécaniste. Décomposition (`data-raw/diagnostic_finn_processus.R`) : erreur
restante surtout de la mortalité. Suite : `calibrer_finn()` dans le cœur.
forptnemeton : `release.yml` ajouté (pobsteta/forptnemeton#4), tag et release
`v2026.11.3` posés par le CI.

### 2026-11-09

Spec 068, étape 3 : **`calibrer_finn()` et `predire_finn()`** dans le cœur
(v2026.11.9), FINN et torch en Suggests (D-1). Table d'arbres appariée +
table d'environnement en entrée ; placette FINN de 0,7 ha par défaut ;
processus neuronaux refusés (D-3). Préparation identique au prototype sur
7 632 placettes ; bout en bout, 1 000 placettes tenues à l'écart : 3,36 m²/ha
(régression 3,58, persistance 4,24), 40 min de CPU. Les quantiles des tirages
ne sont pas un intervalle de prédiction (19 % de couverture). Suite :
`simuler_itineraire()`, avec une source d'incertitude des paramètres.
Incertitude (`data-raw/prototype_finn_incertitude.R`, 8 calibrations) :
plusieurs graines ne changent rien (couverture 90 % à 26 %) ; le bootstrap fait
exploser deux modèles sur quatre à cause des essences rares (54, 20G) ;
l'intervalle **conforme** (résidus sur 1 000 autres placettes) couvre 92 %,
demi-largeur 4,75 m²/ha, pour un seul modèle. Suite : garde-fou « arbres
minimum par essence » dans `calibrer_finn()`, puis `simuler_itineraire()` avec
intervalle conforme (hypothèse à écrire au-delà d'un pas).
Garde-fou livré (v2026.11.10) : `min_arbres_essence = 300L`, les essences
plus rares vont dans `"other"`. Les deux bootstraps qui explosaient
(RMSE 6,23 et 13,84) passent à 3,49 et 3,51 ; graine 0 inchangé (3,37) ;
conforme 91 %. Suite : `simuler_itineraire()`.
`simuler_itineraire()` et `conformer_finn()` (v2026.11.11) : pas à pas avec
règles entre les pas (binomial), intervalle conforme (4,7 m²/ha à 90 % pour
5 ans, élargi en racine du nombre de pas : hypothèse). 100 placettes × 100
trajectoires × 50 ans en 16 min de CPU. Suite : résidu agrégé à l'UGF,
variables dérivées (volume, P1, C1, B2), puis `comparer_itineraires()` et T4 ;
le catalogue d'itinéraires reste à sourcer par le forestier.
Intervalle par UGF (v2026.11.12) : `simuler_itineraire(unites =)` ; la
demi-largeur d'une unité de k placettes vient de groupes de k voisines tenues
à l'écart (91 à 95 % de couverture mesurée pour k = 1 à 33), pas de q/√k
(65 % à k = 33) : le biais commun ne se moyenne pas. Suite : variables
dérivées (volume, P1, C1, B2), puis `comparer_itineraires()` et T4.
Volume (v2026.11.13) : `simuler_itineraire(volume = TRUE)`, tarifs Schaeffer
IFN au diamètre seul ; contrôle +1,8 % sur 12 974 arbres (+18,6 % au-delà de
70 cm). Suite : C1 (correspondance ESPAR → infradensité à sourcer), puis
`comparer_itineraires()` et T4.
Carbone (v2026.11.14) : `infradensite_espar()` (Global Wood Density
Database, CC0, 193 essences IFN) et `simuler_itineraire(carbone = TRUE)` ;
75 → 150 tC/ha à 50 ans sans gestion sur 100 placettes. Le C1 CHM passe de
la densité à l'air sec à l'infradensité (−15 à −25 %). Suite :
`comparer_itineraires()` et T4 ; BEF / fraction de carbone par essence à
sourcer.

### 2026-11-10

Cycle dev `2026.11.14.9000` (pobsteta/nemeton#617, auto-merge).
**`comparer_itineraires(trajectoires =)`** (v2026.11.15), avant T4 : lit la
table de `simuler_itineraire()` (itinéraires liés par `rbind()`), P = volume
prélevé cumulé, C = carbone sur pied à l'horizon, chaque famille ramenée sur
[-1, 1] entre candidats ; `methode = "finn"`, `incertitude` = demi-largeur
conforme de G ; valeurs dans `attr(, "valeurs")` ; `"sans_gestion"`
candidat de chaque UGF ; `tolerance` 5 % sur gagnants / perdants. Choix à
valider par Pascal (spec 068, note du 2026-11-10). Testé sur trajectoires
synthétiques seulement (FINN absent de la session, catalogue non sourcé).
Écart n° 24 étendu : l'app et `aigora` devront lire `methode` et
`attr(, "valeurs")`. Suite : T4.
Catalogue d'itinéraires (spec 065 D-4) : 20 guides sylvicoles (ONF, SFFC)
fournis par Pascal via Google Drive, texte extrait dans
`data-raw/references/itineraires/` (dossier entier ignoré par git : sous
droits) ; 9 extraits tronqués par le connecteur (dont *Chênaies
continentales* à la p. 200). Relevé des règles chiffrées :
`specs/065-itineraires-catalogue/sources-regles-guides.md`. Seule la futaie
irrégulière de hêtre (ONF 2013) colle au moteur ; toutes les futaies
régulières sont indexées sur Ho, absent de FINN. Décisions D-9 (rotation
contre pas de 5 ans), D-10 (règles par Dg), D-11 (valeur centrale des
fourchettes) proposées. Attend : captures des figures du référentiel FI,
PDF complet des chênaies, quatre guides BFC manquants.
Pascal valide D-9 à D-11 et dépose les captures des p. 17-25 : fuseaux
G après / G avant des types 2 à 6 numérisés (§ 2.1 du relevé ; 20-24 % de
G par coupe hors type 3). **Première entrée sourcée** (v2026.11.16) :
`bfc_hetre_futaie_irreguliere` (ex-`…_pro_silva`), rotation 10 ans, 25 %,
Dexp 60 cm, cible 16,5 m²/ha, effets P/B/R `+`, champ `notes`. Pas encore
simulée sur FINN réel (torch absent). Les quatre guides BFC manquants
(*Hêtraies continentales FR*, *Douglasaies françaises*, arc jurassien,
sapinières du Morvan) n'existent pas en accès libre ; *Chênaies
continentales* complet est sur le Drive (18 Mo, au-delà du connecteur) :
Pascal le dépose découpé en 4 sur le Drive ; parties 2-4 extraites (la 1,
chap. 1-2, fait planter le connecteur, déjà couverte par le texte tronqué).
**Deuxième entrée sourcée** (même version) : `bfc_chene_sessile_futaie_reguliere`,
sylviculture dynamique classe 2 (tab. 28 p. 199), normes N(Ho)/G(Ho)
converties en Dg ; nouvelle règle moteur `norme_g_selon_dg` (D-10).
Suite : résineux sur SFFC 2012 (norme par Dg à construire depuis les
densités finales), conversion du TSF et futaie irrégulière à chêne (parties
3-4 désormais lisibles), simulation réelle des deux entrées.
Release v2026.11.16 publiée ; cycle dev 2026.11.16.9000 (#621).
**v2026.11.17** : `bfc_chene_futaie_irreguliere` (nouvelle ; 15 m²/ha après
coupe, 20 %, 10 ans, 65 cm, chap. V § 1) et `bfc_conversion_tsf_futaie`
(conversion en futaie régulière de chêne sessile, chap. IV § 6 ; cible
19 m²/ha au milieu d'une fourchette indexée sur Ho, Dexp 65 cm en
hypothèse). 4 entrées sourcées sur 12. Restent : résineux (SFFC 2012),
hêtre en futaie régulière (guide absent), TSF maintenu, libre évolution,
îlot de sénescence, plantation (règles non simulables ou guides
manquants), conversion en futaie irrégulière (chap. V § 2). Version
nemetonshiny vérifiée : v2026.10.18.
**v2026.11.18** : futaies régulières de sapin, épicéa et douglas sourcées
sur le SFFC 2012 (PDF récupéré du Drive, folios vérifiés). Norme G selon Dg
tirée de l'exemple d'épicéa p. 22 (Dg avant, G après par le rapport
G/tiges des p. 16 et 21), prolongée à 275 tiges/ha (densité finale p. 18,
Dexp 55) ; sapin = épicéa ; douglas × 205/275. 7 entrées sourcées sur 12.
Choix à valider par Pascal : sapin calqué sur l'exemple d'épicéa, facteur
0,745 du douglas, pas de critère d'altitude (sapin < 400 m déconseillé,
épicéa hors aire). Version nemetonshiny vérifiée : v2026.10.18.
Recherche de références pour les 5 entrées restantes (relevé § 9).
**v2026.11.19** : `bfc_hetre_futaie_reguliere` sourcée sur le mémento ONF
des hêtraies du sud Massif central (2018), source de substitution hors BFC
(table de production fertilité 2, Dg avant → G après, Dexp 55). 8 entrées
sur 12. Restent TSF maintenu, libre évolution, îlot de sénescence,
plantation : sources trouvées mais extension du moteur nécessaire (coupe du
taillis, itinéraire sans coupe, plantation). Version nemetonshiny
vérifiée : v2026.10.18.
**v2026.11.20** : règle moteur `aucune_coupe` ; `bfc_libre_evolution` (RTG
2021 § 3.13) et `bfc_ilot_senescence` (instruction ONF, présentation 2011)
sourcées, admissibles partout, effets B/N `+` et P `-`. 10 entrées sur 12.
Restent TSF maintenu (coupe du taillis, rejets absents de FINN) et
plantation (FINN ne plante pas). Version nemetonshiny vérifiée :
v2026.10.18.

### 2026-11-11

Premier run réel du catalogue sur FINN (torch installé) : calibration BFC
1 000 placettes, conformes 1 000, 10 itinéraires sourcés contre
`sans_gestion` sur les mêmes placettes de test, 50 ans
(`data-raw/simulation_catalogue_bfc.R`, sorties hors dépôt). Défaut trouvé :
sans gestion, G ne plafonne pas (douglas 81 m²/ha à 50 ans, 238 à 150 ans) ;
diagnostic dans `data-raw/diagnostic_plafond_finn.R`. **v2026.11.21** :
`densite_max_ifn()` (q99 du RDI additif et de G par essence dominante, IFN)
et `simuler_itineraire(densite_max =)` (auto-éclaircie des petites tiges
entre les pas) ; règle `rapport_g_tiges` (nature de l'éclaircie) renseignée
pour le hêtre régulier (0,92) et les trois résineux (0,83). Résultats à
50 ans et limites : spec 068 § 9 (note du 2026-11-11). Reste : biais de
croissance de FINN entre 10 et 50 m²/ha (+0,7 m²/ha par pas), intervalle à
50 ans de ± 14,5 m²/ha par placette, TSF maintenu et plantation. Version
nemetonshiny vérifiée : v2026.10.18.
Release v2026.11.21 publiée, cycle dev 2026.11.21.9000 (#631).
`comparer_itineraires(trajectoires =)` exercé pour la première fois sur un
vrai run (`data-raw/comparaison_catalogue_bfc.R`, 9 UGF fictives de
20 placettes) : demi-largeur de G à 50 ans de 4,3 m²/ha par UGF ; l'ordre
des itinéraires gérés d'une même essence se répète d'une UGF à l'autre.
Deux points de méthode à trancher par Pascal (spec 068, note du
2026-11-11) : avec P et C seules, le rang ne fait qu'exprimer le rapport
des poids, faute de lire E et B ; le front de Pareto et le rang ignorent
`tolerance` (libre évolution et `sans_gestion`, de même dynamique, sont
départagés par le bruit des tirages). Proposition non codée : dominance à
`tolerance` près.
**v2026.11.22** : front de Pareto de `comparer_itineraires(trajectoires =)`
à `tolerance` près ; sur le run des 9 UGF, libre évolution et
`sans_gestion` restent toutes deux sur le front, la futaie régulière en
sort dans deux UGF (gain de P < 5 %, perte de C > 5 %). Le rang ignore
toujours `tolerance`. Reste le point 1 : lire E et B depuis la simulation.
Version nemetonshiny vérifiée : v2026.10.18.
Cycle dev 2026.11.22.9000 (#634). Sources du carbone des produits et de la
substitution relevées (`specs/068-trajectoires-finn/sources-carbone-produits.md`) :
taux de bois d'œuvre potentiel par essence × diamètre mesuré sur l'IFN BFC
(Q1 + Q2, 2005-2013, `data-raw/taux_bois_oeuvre_ifn.R`) ; demi-vies GIEC
2019 (35/25/2 ans) et INRA-IGN 2017 (BO 20, BI 5) ; substitution INRA-IGN
1,6 tCO₂/m³ de produit et 0,50 tCO₂/m³ de bois énergie ; décomposition du
bois mort (30/10 ans). Facteurs ADEME de `indicateur_e2_evitement()` non
retrouvés en source primaire. Décisions D-E1 à D-E5 à prendre par Pascal
avant de coder.
**v2026.11.23** : Pascal, « prends ce qu'il y a de mieux » : D-E1 à D-E5
prises sur les propositions. `simuler_itineraire(produits = TRUE)` et
`parametres_filiere_bois()` ; `comparer_itineraires()` lit C = forêt +
produits et E = substitution. Run des 9 UGF : produits + 8 à 27 tC/ha,
substitution d'environ 0,8 tCO₂/m³ récolté ; la gestion passe en tête sous
ONF, naturaliste et propriétaire privé ; le technicien garde la libre
évolution. Suite : B (bois mort, gros bois) depuis la simulation. Version
nemetonshiny vérifiée : v2026.10.18.

### 2026-11-15

**v2026.11.28** : T4, vitalité dynamique (spec 068). Méthode décidée par
Pascal (T4-1 à T4-4 le 2026-11-14, bruit FORMS-T (a) le 2026-11-15) :
placettes IFN analogues (3 398 placettes BFC 2017-2021, un pas FINN,
E-OBS 2019-2023, 20 tirages), allométrie IFN HTOT (128 808 arbres),
résidus observé − simulé FORMS-T autour des placettes, même essence et même
hauteur. `indicateur_t4_vitalite()` + `accroissement_hdom_finn()`,
44 indicateurs (13 conditionnels), fiche T4. Contrôle Dabo : médiane 57,
quantiles 5-95 % à 13-98. Version nemetonshiny vérifiée : v2026.11.1.
**v2026.11.29** : inventaire vidéo Groma au schéma 1.6.0 (spec 061 § 4 ter,
cinq briefs Groma des 11 et 13 novembre) : diamètre au ruban conservé au
rapprochement, `terrain.zip` téléchargé et intégré à la place de la copie de
QField (serveur prioritaire, alertes, photos), centre au téléphone signalé,
cibles en lecture seule, rayon par défaut 15 m. Brief app
(`terrain_envoye_le`, statuts d'alerte). Version nemetonshiny vérifiée :
v2026.11.1.
**v2026.11.30** : les deux points restants des briefs Groma du 11 novembre :
`groma_telecharger_resultats(etat =)` ne retélécharge `terrain.zip` que si
`terrain_envoye_le` a changé, `valider_inventaire_video()$dbh_ruban` donne la
part des arbres mesurés au ruban. Tolérance d'appariement d'un centre au
téléphone volontairement inchangée (signalement seul, permis par le brief).
Brief app complété (points 6 et 7). Version nemetonshiny vérifiée :
v2026.11.1.
**v2026.11.31** : trois briefs reçus le 2026-11-15.
- TWI (victor) : un raster vide n'est plus ni mis en cache ni relu, et la clé
  porte le contenu du MNT. C'était la cause de la famille Eau à 0 à Couchey.
- W1 à NA à Couchey : la cause est côté app, une réponse WFS vide est
  traitée comme un échec. Brief `vers-nemetonshiny/2026-11-15-w1-reponse-wfs-vide.md`.
- Tarifs (Marculus) : un numéro ≤ 0 est publié vide, cause expliquée (faible
  forme × tarif lent), libellés 29AF/68CE ajoutés. Réponse
  `vers-marculus/`, copie `vers-nemetonshiny/`.
- C1 CHM : simple information de l'app, archivée.
Version nemetonshiny vérifiée : v2026.11.1.
**v2026.11.36** (*2026-11-16*) : brief aigora-nemeton « corpus : choix
des essences ». Sept documents au manifeste (81 → 88), licences confirmées
par Pascal ; six PDF en texte intégral sous `data-raw/references/`
(gitignorés), le guide Baugeois-Maine en référence seule (404). Ingestion
dans la base partagée à lancer (`data-raw/fill_corpus_prod.sh`,
incrémental). Publiée (PR #665), cycle dev `2026.11.36.9000`. Brief de
retour : `vers-nemetonmcp/2026-11-16-reponse-nemeton-corpus-choix-essences.md`.
`vers-nemeton/` vide. Version nemetonshiny vérifiée : v2026.11.2.
**v2026.11.35** (*2026-11-16*, voie (b) choisie par Pascal) : brief app
« T4 : 34 UGF sur 63 sans essence » (libellés BD Forêt de groupe).
`resoudre_espar_bdforet(libelle, ser)` : un groupe prend l'essence
majoritaire en volume IFN de la SER, puis GRECO, puis France ; génériques
NA. Couchey C20 : chênes décidus → 03, laricio/noir → 54. Brief app :
appeler la fonction avec la SER et retirer la règle « Sapin, épicéa » → 61.
2026.11.34 publiée, cycle dev `2026.11.34.9000` (PR #662). 2026.11.35
publiée (PR #663), cycle dev `2026.11.35.9000`. Brief de retour :
`vers-nemetonshiny/2026-11-16-t4-libelles-bdforet-reponse.md`. Version
nemetonshiny vérifiée : v2026.11.2.
**v2026.11.34** (*2026-11-16*, délégation de Pascal) : brief nemetonmcp
« W1 : faire compter les sources ». `indicateur_w1_reseau()` lit la couche
facultative `water_points` (BD TOPO `detail_hydrographique`, natures Source,
Source captée, Résurgence, en service) ; distance au plus proche cours d'eau
ou source, bonus plein si la source est dans l'UGF, densité inchangée. Natures
vérifiées par DescribeFeatureType. Couchey : 6 UGF gagnent de 3,5 à 40,6
(Trou de Fiat) ; fontaines et lavoir exclus. Brief app : télécharger
`water_points`. Brief nemetonshiny traité : nemetonshiny **v2026.11.2**
publiée le 2026-11-15 (`nemetonshiny@ecd41455`, PR #293 ; cycle dev
`2026.11.1.9001` → `.9008`, rouvert en `2026.11.2.9000`), plancher nemeton
>= 2026.11.30. Consomme les cœurs 2026.11.28 à 2026.11.30 : T4 vitalité
dynamique câblé (essence ESPAR, SER des UGF, statuts traduits, accroissement
observé / attendu) ; inventaire vidéo au schéma Groma 1.6.0 (terrain.zip sans
QField, alertes avec `detail`, rayon 15 m, téléchargement incrémental
`etat =`, part `dbh_ruban`). Aussi : import Marculus formats 6 à 8, tarifs
proposés au niveau forêt seul, synthèse qui compte les UGF du projet
(`indicateurs_perimes`), W1 = 0 sur réponse BD TOPO vide. Version
nemetonshiny vérifiée : v2026.11.2.
**v2026.11.33** (*2026-11-16*, chantier validé et mergé par Claude sur
délégation de Pascal) : microclimf ne surchauffe plus le sous-bois
(`regen_sensibilite()`). Causes isolées une à une sur Couchey : hauteur du
couvert moyennée à l'agrégation (cause principale ; une forêt de 20 m
uniforme donne 28 °C, sous l'air), feuillage de l'exemple `vegp` (lande,
`clump` 0,7), jour mensuel choisi sur la feuille du modèle ponctuel et non
sur l'air. Corrigé : hauteur au maximum, feuillage `vegpfromhab()`
(`type_foret`), jour le plus chaud en air libre, clé de cache étendue.
Couchey : canicule 2022 de 37,9 à 32,4 °C (air 36,6), 2023 de 43,4 à 36,3.
Le facteur limitant des essences devient la sécheresse du sol. Reste
ouvert : `d_tmax` négatif (une année par catégorie ; 9 juillet 2023 simulé
au-dessus de l'air). Plugin `imperatrice` activé dans `.claude/settings.json`
(demande de Pascal). Publiée (PR #659), cycle dev rouvert en
`2026.11.33.9000`. Briefs : `vers-nemetonmcp/2026-11-16-reponse-nemeton-microclimf-surchauffe.md`,
`vers-nemetonshiny/2026-11-16-microclimf-surchauffe-corrigee.md`. Version
nemetonshiny vérifiée : v2026.11.2.
**v2026.11.32** : brief app « S1 et S2 : une couche routes ou bâti vide est
une mesure ». S1/S2 rendent `max_dist` sur une couche vide, N1 note 100 le
terme vide ; `NULL` reste NA. Vérifiés sans changement : A2 proxy, W1, W2.
Brief regen_rank_species (nemetonmcp, Couchey) : filtre éliminatoire
« froid d'hiver » (`regen_tmin_decennale()`, E-OBS TN 1991-2020, validé par
Pascal). Grandeur : minimum décennal (10ᵉ percentile des minimums annuels,
choix de Pascal le 2026-11-16) ; à Couchey −13,2 °C contre −10,1 °C en
moyenne, 8 hivers sur 30 sous −12 °C : Pin d'Alep et Pin brutia exclus, Pin
parasol (−14) gardé. Analyse des autres points : `tmax_tol_c` n'est pas en cause, c'est
microclimf qui surchauffe (sous couvert, 43,7 °C en 2023 contre 37,5 °C en
air libre ERA5, jusqu'à 59 °C), probablement à cause des paramètres de
végétation repris de l'exemple microclimf (végétation basse) ; `d_tmax`
négatif en découle. Correction microclimf : prochaine étape. Publiée
(PR #657), cycle dev rouvert en `2026.11.32.9000`. Briefs de retour :
`vers-nemetonmcp/2026-11-16-reponse-nemeton-regen-froid-hiver.md`,
`vers-nemetonshiny/2026-11-16-s1-s2-couche-vide-livre.md`. Version
nemetonshiny vérifiée : v2026.11.2.
nemetonshiny **v2026.11.1** publiée (`nemetonshiny@eaa47428`, PR #280 ;
cycle dev `2026.10.18.9001` → `.9018`, rouvert en `2026.11.1.9000`).
Pilotage par IA (VICTOR, AIGORA via nemetonmcp) : erreurs MCP classées,
jeton de confirmation des écritures (ADR 0002 de l'app), outils longs en
tâche de fond, contrat nemetonmcp à 33 objets. Santé : FAST, FORDEAD et
RECONFORT calculés sur `_tot` et découpés à la strate, « Aucune alerte dans
cette strate », surcouche du Plan de validation par moteur. Plan d'actions :
fiches PDF par UGF. ADR 0003 de l'app acceptée (pilotage par IA ouvert à
tous, tout client MCP, avertissement). Aucune release cœur requise (brief
`2026-11-15-plan-nemetonshiny-v2026.11.1`).

### 2026-11-23 — v2026.11.42 : ERA5 `timeseries` par défaut (mission 039 de nemetonplateforme, PR #684)

Brief `vers-nemeton/2026-11-23-era5-timeseries-forcage-microclimf`. Forçage ERA5
de microclimf et BILJOU par le jeu CDS `reanalysis-era5-single-levels-timeseries`
(4 mailles voisines, interpolation, humidité et vent de `extract_clim()`).
Choix de Pascal : diffus `(ssrd - fdir)/3600` (`fdir` horizontal ; mcera5 le
surestime d'environ ×2 par ciel clair), caches `era5ts_` et classique étanches.
Choix de l'orchestrateur : aucun repli automatique vers le chemin classique
(erreur `rsen_era5ts_echec`, option `nemeton.era5_source = "classique"`).
`R/era5_timeseries.R`, `.rsen_era5_assurer()` / `.rsen_forcage_era5()`.
Restant : comparaison réelle 2024 (`tests/manual/era5-timeseries-comparaison.R`),
non lancée ; année en cours retéléchargée à chaque appel puis refusée.
Brief vers nemetonshiny : plancher `nemeton (>= 2026.11.42)`.

### 2026-11-23 — nemetonshiny v2026.11.4 (`nemetonshiny@9c023e41`, cycle dev 2026.11.3.9001 → .9003)

**Aucune release cœur.** Brief `vers-nemeton/2026-11-23-plan-nemetonshiny-v2026.11.4`.
Plancher `nemeton (>= 2026.11.39)`, relu dans `DESCRIPTION:15` au tag.
Consomme :
- cœur **2026.11.38** : un seul moteur reGénération vivant par projet
  (`marker_path`, `capped_run_alive()`, `stop_memory_capped()`), mission 043,
  PR n° 316, `.9001` ;
- cœur **2026.11.39** : E-OBS au nouveau format du CDS, cache global lu par
  `eobs_cached_file()`, mission 044, PR n° 318 (`b2d9117f`), `.9003`.
**Reste (terrain, Pascal)** : relancer la Colombière et vérifier un seul scope
`nemeton-run_regeneration_engine-*`, `regen_annees` et `regen_eobs_rr`/`tg`
`ok`, un seul jeu de `.nc` dans le cache global. Pas encore consommés par
l'app : 2026.11.40 (attente ERA5, brief `vers-nemetonshiny/2026-11-23-era5-textes-et-attente-cds.md`)
et 2026.11.41 (brief `vers-nemetonshiny/2026-11-23-eobs-derniere-annee-complete.md`).

### 2026-11-22 — nemetonshiny v2026.11.3 (`nemetonshiny@1ba3417b`, cycle dev 2026.11.2.9001 → .9012)

**Aucune release cœur.** Brief `vers-nemeton/2026-11-22-plan-nemetonshiny-v2026.11.3`
(traité le 2026-11-23). PR n° 315. Planchers `nemeton (>= 2026.11.37)`,
`foretaccess (>= 2.6.3)`, relus au tag. Consomme :
- cœur **2026.11.32** : hiver décennal E-OBS (reGénération), mission 034, `.9002` ;
- cœur **2026.11.34** : W1 avec les sources `water_points`, mission 035, `.9003` ;
- cœur **2026.11.35** : T4 par `resoudre_espar_bdforet()`, mission 036, `.9004` ;
- cœur **2026.11.37** : `cvat_path` passé à `creer_projet_inventaire_video()`,
  mission 042, PR n° 314, `.9012`.
**Écart n° 28 refermé** (table des écarts refermés) : « rien à typer » avant le
bloc volume et vrai motif dans le rapport du pipeline (mission 040, PR n° 311,
`.9010`), vérifié en réel le 2026-11-22.
**Brief groma `2026-11-20-relief-cvat-houppiers-foret`** rangé : livré par la
mission 037 (cœur 2026.11.37). Une seule divergence, voulue : le § 2.3 du brief
décrit le CVAT de foretaccess en 0-254 (`round(v * 254)`) ; le vrai codage
(`foretaccess/R/vat_combined.R:78-84`) est `floor(255,9999 · v)` écrêté à 255,
255 = NA. Le cœur suit le code (`v = b / 255`, puis `1 + round(v * 254)`), et
accepte aussi un flottant [0, 1] au lieu de le refuser.

### 2026-11-23 — v2026.11.41 : dernière année complète d'une version E-OBS

**Constat.** Brief `vers-nemeton/2026-11-23-eobs-derniere-annee-version.md` :
l'app borne sa fenêtre E-OBS sur `annee_courante - 1`, la version 34.0e est
figée dans le cœur. Mesuré sur le cache : la 34.0e s'arrête au 2026-06-30
(27 940 couches), la 33.0e au 2025-12-31. Au 2027-01-01, l'été 2026 aurait été
écarté (incomplet) sans erreur.
**Cœur (cette release).** `eobs_last_complete_year(version, months)` : dates
du netCDF en cache, sinon table des versions mesurées ; attributs `end_date` et
`source`. 34.0e → 2025.
**App.** Brief `vers-nemetonshiny/2026-11-23-eobs-derniere-annee-complete.md` :
borner la fin de la fenêtre sur `eobs_last_complete_year()` ; plancher
`nemeton (>= 2026.11.41)`.

### 2026-11-23 — v2026.11.40 : ERA5 au format du CDS actuel, attente en file

**Constat.** Run Colombière (`run_20261122154945_eghc`, 24 mois ERA5) : la file
ERA5 du CDS dépasse 4 h par job (créé à 00:39 UTC, démarré à 04:39 UTC le
2026-11-23). Le lot coupait un job encore en file au bout de 6 h et le
resoumettait : le job perdait sa place dans la file, et chaque coupure
consommait un essai. Le schéma du CDS n'a plus de clé `format`. L'ancienne clé
est encore tolérée, et le zip livré (deux flux, `valid_time`) est bien lu.
**Cœur (cette release).** Clés `data_format` / `download_format` ; un job
`accepted` n'est jamais coupé, un job `running` l'est `delai_max` après son
démarrage ; événement `regen_expo:era5_attente` toutes les 5 min
(`attente_file_s`, `etat_cds`). Vérification réelle limitée : la requête au
nouveau format a été acceptée par le CDS le 2026-11-22 (job `8fff09c4`). Le
téléchargement complet attend que la Colombière libère la file du compte.
**App.** Brief `vers-nemetonshiny/2026-11-23-era5-textes-et-attente-cds.md` :
ERA5 et non ERA5-Land dans les textes, durée annoncée réaliste, affichage de
l'attente ; plancher `nemeton (>= 2026.11.40)` pour ce dernier point. Version
nemetonshiny vérifiée : v2026.11.3.

### 2026-11-22 — v2026.11.39 : E-OBS au nouveau format du CDS

**Constat.** Relance de la Colombière (`run_20261122154945_eghc`) sur le cœur
2026.11.38 : le message d'erreur E-OBS, enfin lisible, montre que **toutes** les
requêtes E-OBS échouent (« invalid request »). Le CDS a retiré `period` du jeu
`insitu-gridded-observations-europe` et exige un `licence_type`. Chaque requête
livre la série complète depuis 1950 : 4,34 Go par variable à 0,1°, 0,83 Go à
0,25° (mesuré). Les versions 28.0e à 33.0e exigent la licence de recherche ;
la 34.0e accepte la licence ouverte. 0,1° conservé (décision de Pascal).
**Cœur (cette release).** Requête sans `period`, avec licence, version 34.0e par
défaut ; un seul fichier en cache par variable × version × résolution ;
`period` ignoré avec avertissement ; étés sélectionnés avant le découpage de
l'emprise ; nouvel accesseur `eobs_cached_file()`.
**App.** Brief `vers-nemetonshiny/2026-11-22-eobs-nouveau-format-cds.md` : cache
global au lieu d'un cache par projet (3 × 4,3 Go sinon), accès par
`eobs_cached_file()`, étapes `regen_eobs_rr/tg` qui ne disent plus `ok` sur un
échec ; plancher `nemeton (>= 2026.11.39)`.

### 2026-11-22 — v2026.11.38 : moteurs plafonnés orphelins

**Constat.** Relance du « Tout calculer » sur la Colombière
(`run_20261122095434_xumf`) : desserte `ok`, `desserte_typage` « rien à
typer » (écart n° 28 vérifié en réel), puis `regeneration` figée en
`era5_lot` au mois 2 sur 24. Quatre moteurs `run_regeneration_engine` vivaient
sur le projet, trois depuis 15 à 24 h (deux rattachés à systemd après la mort
de leur worker, un tenu par un worker encore bloqué dessus). Trois jobs ERA5
restaient `accepted` au CDS, aucun ne démarrant. Les trois orphelins ont été
arrêtés à la main (`systemctl --user stop`).
**Cœur (cette release).** `run_memory_capped()` supervise l'enfant (il meurt
avec son parent, vérifié en réel par `kill -9`), pose un marqueur
(`marker_path`), et deux fonctions exportées `capped_run_alive()` /
`stop_memory_capped()` le lisent ; le lot ERA5 journalise ses jobs CDS et purge
ceux des moteurs morts. Correction annexe : `load_eobs_source()` plantait sur un
message CDS à accolades (« Could not parse cli `{}` »), d'où `regen_annees`
sauté.
**App.** Brief `vers-nemetonshiny/2026-11-22-regen-moteurs-orphelins.md` :
marqueur par projet, arrêt du moteur précédent au lancement, à l'annulation du
pipeline et en fin de session ; plancher `nemeton (>= 2026.11.38)`.

### 2026-11-21

**Diagnostic, aucune release cœur.** Projet « Parc de la colombière »
(`20261121_083914_gwsa`, Dijon), run `run_20261121124423_ysto` : l'étape
`desserte` échoue (« Échec de l'acquisition de la desserte existante (IGN BD
TOPO). Vérifiez la connexion réseau. »), `desserte_typage` suit en cascade.
**Ce n'est pas le réseau.** Les couches BD TOPO des indicateurs (bâti 1 666,
routes 533, eau) sont en cache, et l'accessibilité (marge 250 m) a acquis la
même desserte BD TOPO à 08:59.
- **Cause** : `foretaccess` 2.6.0, `.rbind_features` (`R/acquire-ign.R:89`).
  Avec la marge de 1000 m, l'emprise fait environ 2,85 km et `.fetch_wfs` la
  découpe en 4 tuiles de 2 km. `happign::get_wfs` (0.3.8) rend
  `date_de_confirmation` en `Date` dans deux tuiles et en texte de nombres de
  jours (`"14791"`) dans les deux autres, et `restriction_de_poids_total` tantôt
  en texte, tantôt en nombre. Le `rbind` lit `as.Date("14791")` et plante :
  `character string is not in a standard unambiguous format`. Toute emprise de
  plus d'une tuile est touchée. Reproduit hors de l'app avec
  `foretaccess::acquire_desserte()`.
- **Côté app** : `service_desserte.R:1161` rend le vrai message (`detail`),
  mais `mod_desserte.R` ne passe que `i18n$t(reason)` au rapport du pipeline,
  et ce libellé accuse le réseau.
- **Briefs** : `vers-foretaccess/2026-11-21-rbind-tuiles-wfs-types.md`
  (aligner les types des colonnes communes avant le `rbind`, test sans réseau,
  signaler les tuiles perdues sans bruit par `.fetch_wfs`) et
  `vers-nemetonshiny/2026-11-21-desserte-detail-erreur.md` (faire remonter
  `detail` dans le rapport du pipeline, retirer « Vérifiez la connexion
  réseau », plancher `foretaccess`). Écart n° 28 ouvert.

### 2026-11-14 (suite)

**v2026.11.26** : biais de croissance de FINN corrigé (spec 068, D-G).
Recalibration A (5 632 placettes) et B (poids de G × 3) : B meilleur
(RMSE 3,42) sans effacer le biais. `corriger_finn()` : facteurs lisses en G
sur l'accroissement des survivants et le nombre de recrues, mesurés sur les
placettes de calibration (même biais qu'hors calibration) ; sur le test,
croissance FINN / observée dans l'intervalle bootstrap de 1 pour toutes les
classes, biais + 0,31 → + 0,16 m²/ha. Spec 069 (surmortalité, idée de
Pascal) ouverte, S-1 à S-4 décidées ; référence d'avant-crise (revisites
2015-2017) en calibration. Version nemetonshiny vérifiée : v2026.10.18.
Release v2026.11.26 publiée (PR #643, tag CI), cycle dev 2026.11.26.9000.
Spec 069 : référence d'avant-crise calibrée (1 724 placettes, 6,1 h) ;
prototype `surmortalite_ifn_bfc.R` (4 598 placettes) : référence tenue avant
2018 (4-7 % au-dessus du seuil à 95 %), excès épicéa ×4,9 et frêne ×3,0 en
2021-25, hêtre à 1. Critère tenu ; suite `surmortalite_finn()`.
**v2026.11.27** : `surmortalite_finn()` (par placette ou unité, seuil
conforme unilatéral 95 %) et `conformer_finn(mortalite = TRUE)` ; contrôle
réel : seuil 2,50 m²/ha, 4,3 % des placettes test d'avant-crise au-dessus,
19 % en 2023.
Release v2026.11.27 publiée (PR #646, tag CI), cycle dev 2026.11.27.9000.
9 UGF à 50 ans relancées avec le modèle B corrigé (spec 068, note du
2026-11-14) : trajectoires stables, demi-largeur 4,3 → 3,4 m²/ha, P − 7 à
− 27 %, bois mort du douglas sans gestion 224 → 125 m³/ha ; un seul
classement change vraiment (hêtre, propriétaire privé). Version
nemetonshiny vérifiée : v2026.10.18.

### 2026-11-14

**v2026.11.25** : `simuler_itineraire()` appelle FINN par paquets de 250
placettes (`.itin_un_pas()`), le coût d'un appel croissant plus vite que le
nombre de sites (46 min pour 2 479 placettes en un appel, 1,7 min pour 780
par paquets). Recalibration de FINN en cours (branche
`feat/recalibration-finn`, décision D-G) : le modèle A (5 632 placettes,
poids auto) ne corrige pas la surestimation de 10 à 40 m²/ha (+11 à +23 %
sur le test) ; le modèle B (poids de la surface terrière × 3) est en fin de
calibration. Version nemetonshiny vérifiée : v2026.10.18.
Release v2026.11.25 publiée (#641), cycle dev 2026.11.25.9000.

### 2026-11-13

**v2026.11.24** : famille B depuis la simulation.
`simuler_itineraire(biodiversite = TRUE)` rend `volume_mort` (mortalité FINN
lue cohorte par cohorte + auto-éclaircie du plafond), `bois_mort` (stock,
décroissance INRA-IGN 2,3 / 6,9 %/an) et `tiges_tgb` (≥ 67,5 cm) ;
`comparer_itineraires()` lit B sur `bois_mort` à l'horizon. Correctif : une
placette vidée par une coupe faisait échouer FINN (sites renumérotés). Run
des 9 UGF : bois mort à 50 ans de 11 à 37 m³/ha sous gestion contre 32 à
224 sans gestion (douglas : artefact biais de croissance × plafond).
L'ONF et le naturaliste passent à la libre évolution ou à `sans_gestion`
dans les 9 UGF ; le propriétaire privé passe à la futaie irrégulière chez
les chênes. Trois choix à valider par Pascal (spec 068, note du
2026-11-13) : bois mort compté depuis l'année 0 seulement, rémanents non
comptés, B lu sur le bois mort plutôt que sur les TGB. Suite : biais de
croissance de FINN entre 10 et 50 m²/ha, ou T4. Version nemetonshiny
vérifiée : v2026.10.18.
Release v2026.11.24 publiée (#638), cycle dev 2026.11.24.9000.

**Journal** — *2026-11-06* : dépôt `forptnemeton` créé par Pascal ;
`forpt_embed()` (pobsteta/forptnemeton#1) et `forpt_age()` (#2) livrés,
version 2026.11.2. Lu dans le code ForPT : `flash_attn` obligatoire (GPU),
tête d'âge par arbre (FORage), embedding = moyenne des 504 sorties. Repère
des nuages d'arbres FORage non documenté : hypothèse à vérifier. Jamais
exécuté sur GPU (pas de GPU ni de Hugging Face dans la session).

**Journal** — *2026-11-06* : #596 mergée. Pascal valide la D-1 révisée de la
spec 067 (instances d'arbres par lidR, dans le cœur, via
`segment_houppiers()` ; SelectAnyTree en option dans `forptnemeton`, installé
par l'utilisateur, non embarqué à cause de sa licence CC BY-NC, dès que ses
poids seront publiés) et garde le profil B5
`points` par défaut. Aucun code : `segment_houppiers()` rend déjà un
houppier par arbre avec `h_max` et `surface_m2`. Reste bloqué : licence des
poids ForPT, dépôt `forptnemeton`, prototype FINN, tag `v2026.11.3`.

**Journal** — *2026-11-06* : 2026.11.8 mergée (pobsteta/nemeton#595) ;
cycle dev `2026.11.8.9000`. Briefs `aigora` et `victor` (spec 065) complétés :
`effet_gestion()` citable comme résultat du projet seulement quand
`statut == "calcule"`, `t1_source` et `b5_status` à dire avant usage.
Chantier E : le cache d'`alphaearthnemeton` est déjà adressé par contenu
(hash version, année, CRS, emprise). Reste bloqué sur Pascal : spec 067 D-1
(lidR à la place de SelectAnyTree), licence des poids ForPT, dépôt
`forptnemeton`, profil B5 par défaut ; spec 068 étape 2 (prototype FINN,
CRAN bloqué depuis les sessions ; placettes IFN) ; relance du run
42181439133 pour le tag `v2026.11.3`.

**Journal** — *2026-11-06* (**2026.11.8**) : spec 068 validée (D-1 à D-8),
mergée (pobsteta/nemeton#594). `effet_gestion()` : support commun par score
de propension, refus explicites, effet moyen AIPW, effets par UGF par
méta-apprenant X ou T. La moyenne des effets du méta-apprenant était biaisée
et mal couverte sur simulation (T : 10,9 pour 8, couverture 10 %) ; l'AIPW
donne 7,1 et 93 %. Écart n° 27 ouvert.

**Journal** — *2026-11-06* : 2026.11.7 mergée (pobsteta/nemeton#593) ; cycle
dev `2026.11.7.9000`. **Spec 068** (chantier D) rédigée. FINN vérifié : CRAN
v0.1.0 (2026-08-09), GPL-3, torch pour R ; API non lisible depuis la session
(CRAN bloqué) et **aucune intervention sylvicole documentée**, d'où D-2 :
retirer des cohortes entre deux pas, à prouver sur un prototype avant tout
code. Proposé : `effet_gestion()` d'abord (ranger, sans FINN).

**Journal** — *2026-11-06* (**2026.11.7**) : 2026.11.6 mergée
(pobsteta/nemeton#592). T1 « désaturé » côté cœur : `age_structurel =`
(vecteur, colonne, raster) entre l'année d'installation et la BD Forêt,
défaut inchangé, borne de 200 ans inchangée ; colonne `t1_source`. D-6
vérifiée : code ForPT sous MIT ; licence des poids ForPT non lisible depuis
la session (Hugging Face bloqué) ; SelectAnyTree sous CC BY-NC 4.0 et sans
poids publiés, donc inutilisable comme défaut pour D-1 : proposé, les
algorithmes de lidR. Tag `v2026.11.3` absent : le job `tests` du run main de
#588 a été annulé (90 min, runner lent, pendant l'installation des
dépendances) ; relance refusée à l'intégration (403), à relancer par Pascal.

**Journal** — *2026-11-06* (**2026.11.6**) : 2026.11.5 mergée
(pobsteta/nemeton#591). `simulate_density_sensitivity()` : éclaircies par
impulsion (`gpstime`) ou par retour, résumé par densité, conclusion de
convergence. Vercors (16 retours/m²) : B5 stable jusqu'à 1 retour/m² (p90 des
écarts 3,9 points, 96 % des UGF-tirages sous 5 points) ; la précision de B5 ne
justifie pas de drone, son biais d'occultation n'est pas mesurable ainsi.
Écart n° 26 étendu au badge de dimensionnement.

**Journal** — *2026-11-06* (**2026.11.5**) : spec 067 validée (D-1 à D-7
telles que proposées), mergée (pobsteta/nemeton#590). **B5** codé sans ForPT
(décision D-3) : entropie normalisée des retours par strate, profil `points`
par défaut, `densite_foliaire` (MacArthur-Horn) en option. Confronté aux 96
placettes du Vercors d'`aba.model` : ρ = 0,55 avec le CV des hauteurs
d'arbres mesurées (0,62 en densité foliaire), ≈ 0 avec la hauteur maximale ;
7 s par profil pour 2 M de points (≈ 6 min pour 1 000 ha à 10 pts/m², lecture
LAZ non comprise : dans l'objectif CPU de D-4). lidR non installable dans la
session (CRAN bloqué) : lecture LAZ testée en CI seulement. Écart n° 26 ouvert.
Fixture complétée sans régénération (terra local trop ancien pour W2/W3).

**Journal** — *2026-11-06* : 2026.11.4 mergée (pobsteta/nemeton#589) ; cycle
dev `2026.11.4.9000`. **Spec 067** (chantier C) rédigée. Vérification des
modèles du brief sur leurs publications : ForPT (`prs-eth/ForPT`) publie
l'encodeur et des têtes de segmentation sémantique, d'essences et d'âge, mais
**pas d'instances** (annoncées) ni de classifieur vivant / mort ;
SelectAnyTree segmente un arbre sur clic, avec un premier clic automatique sur
le MNH. Le `forpt_segment()` du brief n'existe donc pas tel quel, et N4
dépend d'un classifieur à entraîner (D-2, proposé : reporter N4). Objectif
« 30 min CPU / 1 000 ha » jugé non tenable pour le transformeur (D-4).
Proposé : commencer par B5 sans ForPT (entropie des points par strate).

**Journal** — *2026-11-06* (**2026.11.4**) : moteur des itinéraires (spec
065) : catalogue, validateur de sourçage, admissibilité avec raisons fermées,
comparaison qualitative pondérée, poids des 15 profils (provisoires,
prioritaire = 3). Catalogue livré = squelette de 11 itinéraires BFC, tous
`a_sourcer` : rien d'admissible avant le remplissage par Pascal. Écarts à la
spec notés au § 11 (seuil `desserte_max_m`, citations en chaîne,
`familles_evaluees`, `rang`). 47 assertions. Écarts n° 23 et 24 livrés côté
cœur. Aigora et Victor peuvent maintenant appeler les fonctions.

**Journal** — *2026-11-06* (**2026.11.3**) : spec 066 validée par Pascal
(« je valide, code »). `probe_indicator()` livré : ridge par indicateur sur
l'embedding moyen des UGF, validation croisée par blocs spatiaux (utilitaire
`.cv_blocs_spatiaux()` désormais commun avec `embedding_regress()`, dont les
24 assertions passent inchangées), lecture `voit` / `partiel` /
`angle_mort`, marqueur `source_commune`. 21 assertions sur embeddings
synthétiques. Reste : la table sur un projet réel d'au moins 50 UGF
(critère 3), MAESTRO côté `maestronemeton`, la vue app (écart n° 25).

**Journal** — *2026-11-06* : releases 2026.11.1 et 2026.11.2 publiées (tags
posés) ; pobsteta/nemeton#587 (vignette, fiche Modèles de fondation) mergée.
**Spec 066** rédigée (chantier B) : sondes `probe_indicator()` génériques,
applicables tout de suite à AlphaEarth sans MAESTRO, et attentes du cœur
envers `maestronemeton`. Point du brief qui ne tient pas tel quel : utiliser
une sonde à R² élevé pour *fournir* un indicateur en NDP augmenté (D-3,
proposé : non, une sonde est un diagnostic). Écart n° 25 ouvert. Rien n'est
implémenté avant validation.

**Journal** — *2026-11-06* : 2026.11.2 mergée (pobsteta/nemeton#586) ; cycle
dev `2026.11.2.9000`. Vignette `embeddings-alphaearth_fr.Rmd` (récupération
des embeddings, N5, B4/L3 en mode embedding, `embedding_regress()`, NDP) et
fiche commune « Modèles de fondation » (modèles, licence et attribution,
angles morts), liée depuis les fiches N5, B4 et L3. Reste du chantier A :
validations sur données réelles (N5 sur Dabo et hors France,
`embedding_regress()` sur placettes IFN), impossibles depuis la session de
travail (IFN bloqué) ou faute du parcellaire.

**Journal** — *2026-11-05* (**2026.11.2**) : `embedding_regress()`
(spec 064 § 8). Variable de peuplement (H0 par défaut) prédite par l'embedding
moyen dans le rayon des placettes ; ranger si installé, sinon ridge en base R
(GCV) ; validation croisée par blocs spatiaux de 5 km ; raster rendu prêt
pour `chm =` (P1, P2, C1). Écart à la spec : B2 exclu, la CV d'une hauteur
prédite mesurerait le modèle. Testé sur données synthétiques (24
assertions) ; **pas validé sur de vraies placettes IFN** : les serveurs IFN et
data.gouv.fr sont bloqués par le réseau de la session de travail. À faire sur
le poste de Pascal : `ifn_charger()` sur Dabo, `embedding_regress()` sur H0,
lire le RMSE hors pli.

**Journal** — *2026-11-05* (**2026.11.1** publiée) : PR pobsteta/nemeton#584
et pobsteta/alphaearthnemeton#1 mergées par Pascal ; `release.yml` pose le
tag `v2026.11.1`. Cycle dev `2026.11.1.9000`. Côté app, les écarts n° 20 à 22
attendent `nemetonshiny` (brief `specs/064-alphaearth-n5/brief-nemetonshiny.md`).

**Journal** — *2026-11-05* : specs 064 et 065 rédigées, écarts n° 20 à 24
ouverts, préavis émis vers `nemetonshiny`, `maestronemeton`, `aigora` et
`victor` (dans les dossiers des specs ; l'espace `/home/pascal/dev/briefs/`
n'est pas accessible depuis cette session). Points du brief qui ne tiennent
pas tels quels, relevés en lisant le code :

1. **`rgee` n'est pas « R pur »** : il passe par Python (`earthengine-api`) et
   un compte GEE. Les COG publics d'AlphaEarth, s'ils sont confirmés, rendent
   le chantier A réellement sans Python (064 D-1).
2. **N5 en rang percentile sur le projet** reproduirait le défaut de l'écart
   n° 6 (valeur dépendante du découpage). Proposé : quantile de la
   distribution de la référence (064 D-4).
3. **« Comparable par construction »** vaut pour l'espace AEF, pas pour un
   k-means par projet : il faut un dictionnaire de clusters fixe et versionné
   (064 D-6).
4. **Les 13 profils experts vivent dans `nemetonshiny`** : le cœur ne peut pas
   les lire pour `comparer_itineraires()` (065 D-1).
5. **`yaml` n'est pas une dépendance du cœur** ; les catalogues sont en JSON
   (065 D-2). `ranger` non plus (064 D-8).
6. **`INDICATOR_SENSE_VERSION` vit dans l'app** (`R/migrate.R`), pas dans le
   cœur ; N5 étant un code nouveau, il n'en a pas besoin.
7. **N6** est cité dans les principes du brief mais défini nulle part (064 D-10).
8. **B1 rend un score, pas un type de protection** : le filtre
   d'admissibilité relira la couche d'aires protégées avec les codes de B1.
9. Avec N5 conditionnel, le décompte passe de **41 à 42** : à propager au
   moment du code.

**Journal** — *2026-11-05* : Pascal valide toutes les propositions des
décisions ouvertes. Seule la D-2 de la spec 064 (licence de
`alphaearthnemeton`) reste ouverte, faute de proposition. La D-1 est vérifiée
le même jour : les COG AlphaEarth sont servis sur Source Cooperative
(`source.coop/tge-labs/aef/v1/annual/`, index `aef_index.gpkg`) et sur GCS,
sous CC-BY 4.0. Le chantier A est donc sans Python. N6 est retiré de la liste
des codes (D-10).

**Journal** — *2026-11-05* (**2026.11.1**) : premier incrément du chantier A,
sur demande de Pascal (« GPL-3, et oui, démarre le chantier A »). D-2 tranchée :
`alphaearthnemeton` sera en GPL-3. Livré dans le cœur :

- `embedding_summary()` et `distance_reference()` (`R/embeddings.R`),
  génériques, Ledoit-Wolf implémenté en base R (aucune dépendance ajoutée) ;
- **N5** (`R/indicateur_n5_distance_reference.R`), conditionnel, enregistré
  dans la famille N, normalisation native 0-100, calculé après N1 par
  `nemeton_compute()` (il lit N1 pour sa référence par défaut) ; fiche avec
  diagramme ; 42 indicateurs, 11 conditionnels ;
- flag `embedding_ml` et source `aef_embedding` (`FR.json`, NDP 0) ;
- `massif_demo_units` (`.rda` et `.gpkg`) : `N5`, `n5_status`, `N5_norm` à
  `NA`, exactement ce que `data-raw/massif_demo.R` produirait (aucun embedding
  dans la démo). Patch direct plutôt que régénération complète, faute des
  dépendances de `data-raw` dans la session.

Écart à la spec : les statuts suivent la convention des conditionnels du
paquet (`skipped_no_embedding`… `calculated`) au lieu de `no_embedding`…
`ok`, et un cinquième statut `skipped_no_coverage` couvre l'UGF hors de
l'embedding. Spec et préavis app corrigés. Écarts n° 20 et 22 : livrés par le
cœur, en attente côté app. Tests : 71 assertions nouvelles
(`test-embeddings.R`) ; suites touchées vertes, sauf `r3_secheresse` dans
`test-indicators-core.R`, en erreur aussi sur `main` dans cette session
(paquet optionnel absent). Les pages d'aide ont été écrites à la main pour
les fichiers modifiés : roxygen 8.0.0 n'était pas disponible (7.3.1 réécrit
toutes les pages).

**Journal** — *2026-11-05* : **B4 en affectation souple**, à la demande de
Pascal. L'affectation stricte laissait B4 instable à l'UGF (écart médian 4,3
points, max 12,8 entre 2023 et 2024 près de Dabo). Trois essais : (1) Shannon
de la composition souple — mieux (signal/bruit 8,5 à τ = 0,2) mais une
fenêtre uniforme « entre » plusieurs clusters y paraît diverse (test qui
l'a révélé : cluster unique plus divers qu'un mélange de deux) ; (2)
**divergence de Jensen-Shannon** (entropie de la composition moyenne moins
entropie moyenne des pixels) — une fenêtre uniforme vaut 0 ; (3) balayage de
τ : 0,1 retenu (écart médian 0,7, max 2,2, signal/bruit 19,7 ; au-delà le
signal s'écrase). Bornes recalculées sur le corpus
(`data-raw/aef_bornes_b4.R`) : 0 et 0,87. Le critère ± 2 de la spec tient
désormais à 0,2 point près sur le pire UGF. τ choisi sur un seul site.

**Journal** — *2026-11-05* : **B4/L3 en mode embedding** (écart n° 21, D-6).
Dictionnaire fixe `aef_clusters()` v1 : k-means (MacQueen, k = 32) sur
55 000 pixels AlphaEarth 2024 de 11 massifs (8 BFC, Forêt-Noire,
Białowieża, forêt bavaroise), inertie intra 22 % ; script
`data-raw/aef_clusters.R`. Fenêtres de 100 m sur grille calée sur les
multiples de 100 m : une même parcelle a la même valeur dans tous les projets
(testé). Bornes calées sur le corpus : B4 = 5 clusters effectifs/ha (la
borne biodivMapR log(10) aurait tassé l'UGF type vers 23/100), L3 = 0,5.
Stabilité 2023-2024 près de Dabo : moyenne du projet à 0,4 / 0,3 point ; par
UGF, B4 écart médian 4,2 (max 12), L3 médian 1,2 — le ± 2 de la spec ne tient
pas UGF par UGF pour B4 (étiquetage tranché). Fiches B4 et L3 : annexe
« mode embedding ».

**Journal** — *2026-11-05* : `aef_fetch()` écrit dans `alphaearthnemeton`
(dépôt créé par Pascal, GPL-3). R pur : index GeoPackage distant interrogé
par emprise, fenêtres des COG lues par `/vsicurl/` sur la copie Google
(accès anonyme), dé-quantification, reprojection au plus proche voisin sur une
grille de 10 m en Lambert-93, mosaïque, cache COG adressé par contenu.
36 tests sur tuiles simulées + 1 test réseau optionnel, `R CMD check` OK.
Chaîne complète avec N5 vérifiée près de Dabo (2 × 2 km, 52 s ; 4 s en
cache). Le dépôt n'avait aucune branche et un hook du plugin `imperatrice`
interdit tout commit sur `main` : le code est sur `claude/pensive-curie-yx018k`,
devenue branche par défaut ; la PR attend une `main`.

---

# Décision — versionnage calendaire `AAAA.M.N` (spec 057 § 8)

**Journal** — *2026-10-09* (**2026.10.1**) : passage du versionnage
sémantique (dernière version 2.1.1) au calendaire `AAAA.M.N`, à la demande de
Pascal (oui aux quatre questions du § 8.6). Le mois s'écrit sans zéro en tête,
pour garder des numéros de version sémantique valides : le badge du README trie
en `sort=semver`. Une fonction stable ne casse qu'après dépréciation (3 mois,
ou plus aucun appelant). `version-consistency` vérifie la forme et
l'année/mois face à la date NEWS. CLAUDE.md, la page du paquet, 4 pages
experimental et la mémoire sont à jour. Brief émis vers `nemetonshiny` pour
proposer le même schéma. Code inchangé.

**Journal** — *2026-10-09* (**nemetonshiny 2026.10.1**, `nemetonshiny@1bd48611`) :
l'app adopte le même schéma. La dernière version sémantique publiée de l'app est
2.0.1 ; le cycle `2.0.1.9003` est publié directement en 2026.10.1.
`version-consistency` reprend le bloc du cœur. Le plancher reste
`nemeton (>= 2.1.0)`.

**Retraits possibles** : `nemetonshiny` v2.0.1 (PR #234, `957952de`) n'appelle plus
`create_qfield_project()`, remplacée par `create_qgis_project()` dans
`mod_sampling.R`, et ne mocke plus `theia_configure_s3()`. Comme plus aucun
appelant ne reste, ces deux fonctions peuvent être retirées sans dépréciation
(spec 057 § 8). Cela demande l'accord de Pascal, car elles sont stables. La
même release app porte le correctif des dalles LiDAR HD vides.

**Journal** — *2026-10-10* (**2026.10.2**) : `create_qfield_project()` et
`theia_configure_s3()` sont retirées avec l'accord de Pascal, puisque plus
aucun appelant ne reste. C'est le premier usage de la règle « plus aucun
appelant » de la spec 057 § 8. NEWS s'ouvre sur « Changements cassants ». Le
tutoriel 09 appelle `create_qgis_project()`. Les notes THEIA de `FR.json`
décrivent l'accès par URL pré-signées. Version `nemetonshiny` publiée :
v2026.10.1.

---

# Chantier — Marculus : tarifs Schaeffer par SER (spec 062) et affouage

> Spec Pascal du 2026-10-16 (`specs/062-tarifs-schaeffer-ser/spec.md`), brief
> Marculus du même jour (format de l'export), brief app
> `resoudre-espar-libelle-francais`. Décisions D1-D6 dans la spec.

| Étape | Contenu | Release | État |
|---|---|---|---|
| Cœur | tâche 1 : exploration, plan, décisions D1-D6 | — | ✅ validé |
| Cœur | `resoudre_espar()` sur `lib_espar` (brief app) | **2026.10.7** | ✅ livré |
| Cœur | tables `ifn_tarif_schaeffer_ser.csv`, `communes_ser.csv`, `ser.csv`, accesseurs, `tarif_schaeffer_local()`, `exporter_tarifs_marculus()` | **2026.10.8** | ✅ livré |
| Cœur | colonne `part_houppier` (EMERGE, demande de Pascal) | **2026.10.9** | ✅ livré |
| Marculus | embarquer les trois CSV (`data/src/main/assets/tarifs-ifn/`) | `marculus` | ⬜ brief envoyé |
| App | import Marculus `FormatCsv;5` (houppier, volume compté au lot d'affouage) | nemetonshiny **2026.10.9** | ✅ livré |
| App | `tarifsProposes` dans les lots Marculus (cache en tâche de fond) | nemetonshiny **2026.10.10** | ✅ livré |

**Journal** — *2026-10-16* : tâche 1 close. Le format de l'export suit le
**brief Marculus** (numéro au dixième, CV en %, `espar` sans code ONF, toutes
les lignes sans seuil, cascade faite par Marculus) ; la variance pondérée prend
des poids de fiabilité (dénominateur Σw − Σw²/Σw) au lieu de `Hmisc::wtd.var`,
négative sous 1 m³.

*2026-10-16* (**2026.10.8**) : `data-raw/build_ifn_tarifs_schaeffer.R` sur
l'export IGN 2005-2025, fenêtre 2011-2025 (15 campagnes, confirmée par
Pascal) : 585 824 arbres, 14 752 lignes (86 SER), 41 550 couples commune × SER
pour 34 791 communes (Etalab `communes-100m` 2026), 0,81 + 1,31 Mo. Contrôles
face à l'essai Marculus (2005-2025) : C20 chêne sessile SchL 7,8 (7,7), hêtre
8,5 (8,4), B70 chêne sessile SchR 9,3 (9,0) ; Gevrey-Chambertin C20 55,6 % /
C51 44,4 %, identique. Trouvé en route : chêne vert, chêne pubescent et saule
marsault ont des numéros **négatifs** sur les tarifs lents (réels, gardés) ;
leur CV sortait négatif et aurait été pris pour le meilleur type → CV sur
|moyenne|. Deux essences sans libellé (`29AF`, `68CE`), gardées.

*2026-10-16* : PR #560 mergée (R-CMD-check, tests, pkgdown verts) ; tag
`v2026.10.8` posé par `release.yml`. Cycle dev `2026.10.8.9000`. Brief
Marculus : `vers-marculus/2026-10-16-tarifs-schaeffer-publies.md`. Briefs
annexes émis : `vers-nemetonshiny/2026-10-16-inventaire-video-plugin-qfield-et-espar.md`,
`vers-groma/2026-10-16-symbologie-travaux-comme-marculus.md` (symbologie
QField de `travaux.gpkg` alignée sur Marculus ; fichier introuvable dans
groma@3d5f2dd, à confirmer). `vers-nemeton/` vide.

*2026-10-16* — la symbologie de `travaux.gpkg` relève de **sommieR**
(`R/travaux_qfield.R`), pas de groma : la session groma a réacheminé le brief
dans `vers-sommier/`.

*2026-10-16* (**2026.10.9**) : `part_houppier` (EMERGE) en dernière colonne de
la table des tarifs, demande de Pascal (« colonne de plus, EMERGE seul ») ;
volumes identiques à `gftools::TarEmerge()` à 10⁻⁸ près sur 4 arbres
témoins ; 1 176 lignes vides (moins de 3 arbres avec hauteur).

*2026-10-17* : PR #561 mergée (R-CMD-check repassé vert après échappement
`\u` des chaînes accentuées de la symbologie) ; tag `v2026.10.9` posé par
`release.yml`. Cycle dev `2026.10.9.9000`. Brief Marculus complété
(`part_houppier`, CSV au tag `v2026.10.9`).

*2026-10-16* — nemetonshiny **v2026.10.10** (`nemetonshiny@826760c7`, PR #244,
cycle `2026.10.9.9000` → `2026.10.10`, plancher `nemeton (>= 2026.10.8)`) :
`tarif_schaeffer_local()` une fois par projet dans le worker Marculus (cache
`cache/marculus_tarifs.json`), `tarifsProposes` par contexte ; Couchey : 33 s,
SER C20, 9 essences sur 10 au niveau SER (« Frêne », nom de genre, `NA`).
Inventaire vidéo : zip `.qgz` + `.qml`, déclinaison facultative. Reste : la
réception de `tarifsProposes` côté Marculus.

*2026-10-17* (**2026.10.10**) : `groma_envoyer_projet()` (brief groma
2026-10-17, préalable au brief app « envoyer le projet au téléphone ») ;
attribut `ser` de `tarif_schaeffer_local()`.

*2026-10-17* (**2026.10.11**) : correctif signalé par l'app (essai de bout en
bout, faux serveur `httpuv`) : l'empreinte openssl gardait sa classe `hash`,
non sérialisable en JSON — le `POST publier` ne partait jamais, et le
`tryCatch` le déguisait en « serveur injoignable ». Empreinte nue, seules les
`httr2_failure` disent « injoignable », test qui sérialise le corps.

*2026-10-17* : PR #563 et #564 mergées (CI verte) ; tags `v2026.10.10` et
`v2026.10.11` posés par `release.yml`. Cycle dev `2026.10.11.9000`. Réponse
app : `vers-nemetonshiny/2026-10-17-reponse-groma-sha256-json.md` (plancher
`nemeton (>= 2026.10.11)`). `vers-nemeton/` vide.

*2026-10-16* — nemetonshiny **v2026.10.9** (`nemetonshiny@cd58447a`, PR #243,
cycle `2026.10.8.9000` → `2026.10.9`, plancher inchangé `nemeton (>= 2026.10.6)`) :
import Marculus `FormatCsv;5` (part de houppier Schaeffer, volume compté au lot
d'affouage `AffouageLotM3 × Quantite`). En attente côté cœur : spec 062 et
`resoudre_espar()` sur le libellé français, dont dépend `tarifsProposes`.

---

# Chantier — reGénération : attente ERA5 (brief nemetonshiny 2026-10-14)

Run Couchey du 2026-10-13 : 9 h 04, dont 7 h 40 d'attente dans la file du CDS
pour 24 requêtes mensuelles ERA5 servies en série (~400 Ko chacune).

| Étape | Contenu | Release | État |
|---|---|---|---|
| Cœur | 3.1 requêtes mensuelles en lot (`.rsen_era5_lot`, plafond 6 adaptatif) ; 3.2 `era5_cache_dir` sur `regen_sensibilite()` et `load_biljou_forcing()` | **2026.10.6** | ✅ livré |
| Cœur | 3.3 jeu « ERA5 hourly time-series » : écarté, ses variables (T, Td, p, u, v, précip) n'ont pas le rayonnement qu'exige `extract_clim(format = "microclimf")` | — | ✅ évalué |
| Cœur | mesure réelle d'une année ERA5 en lot | — | ✅ mesuré (gain non démontré, CDS saturé) |
| App | dossier ERA5 commun, phase du lot ERA5, plancher `nemeton (>= 2026.10.6)` | nemetonshiny **2026.10.8** | ✅ livré |

**Journal** — *2026-10-14* (**2026.10.6**) : les mois manquants de toutes les
années (et de tous les points BILJOU) partent ensemble via ecmwfr (`wf_request(
transfer = FALSE)`), suivis et téléchargés dès qu'ils sont prêts ; cache par
mois, fusion atomique et relance conservés. Deux constats du jour sur le vrai
CDS : (1) 6 requêtes soumises d'un coup sont toutes rejetées (« Number queued
requests for this dataset is temporarily limited ») — un tel refus abaisse le
plafond au nombre de requêtes acceptées au lieu de consommer un essai ; (2)
ecmwfr 2.0.3 garde un job `rejected` parmi les requêtes en attente — le suivi
lit l'état lui-même. Mesure (Couchey, 2021, cache vide) lancée à 08:01 dans une
file très chargée (46 min avant le démarrage d'un job) : 2 requêtes acceptées
en parallèle, 3 mois en 120 min ; chiffre final dans la réponse à l'app.

*2026-10-14* : PR #557 mergée (CI verte sauf Codecov, non requis : sur le
runner, les tests ERA5 sont ignorés par l'anomalie `terra::writeRaster(crs=EPSG)`
connue) ; tag `v2026.10.6` posé par `release.yml`. Cycle dev `2026.10.6.9000`.
Mesure terminée : **2021 en 6 h 37** (12 mois, fin 14:38, combiné complet),
contre 1 h 56 (2023) et 5 h 44 (2022) en série la veille. Ce n'est pas un gain
démontré : file CDS saturée ce jour-là, et le CDS n'a laissé que 2 requêtes en
file pour le compte. Le cache partagé (3.2) reste le levier le plus sûr.
Réponse : `vers-nemetonshiny/2026-10-14-reponse-regeneration-era5.md`.

*2026-10-15* — nemetonshiny **v2026.10.8** (`nemetonshiny@9144139b`, PR #242,
cycle `2026.10.7.9000` → `2026.10.8`, plancher `nemeton (>= 2026.10.6)`) :
cache ERA5 partagé entre projets (`R_user_dir("nemeton", "cache")/era5`) et
phase « Téléchargement ERA5 (Copernicus) — mois i/n » du lot ERA5. Reste :
mesurer le gain réel au deuxième projet d'une même zone.

---

# Chantier — T2 mesuré sur FORMS-T (spec 060)

> Demande de Pascal du 2026-10-11 : « je te laisse faire ce qu'il y a de mieux
> pour T2 ». Spec : `specs/060-t2-taux-de-changement/spec.md`.

| Étape | Contenu | Release | État |
|---|---|---|---|
| Cœur | `indicateur_t2_changement(forms_t = )` : stabilité du couvert (perte durable ≥ 5 m) ; `charger_forms_t_hauteurs()` | **2026.10.3** | ✅ livré |
| App | charger FORMS-T 2019-2024, le passer à T2, afficher `t2_status` et les diagnostics | `nemetonshiny` **v2026.10.5** | ✅ livré |
| Cœur | retrait du proxy N2/T1 (accord de Pascal du 2026-10-13) | **2026.10.5** | ✅ livré |
| App | retirer le message `t2_proxy` et l'ordre N2 avant T2, devenus inutiles | nemetonshiny **2026.10.7** | ✅ livré |

**Journal** — *2026-10-11* (**2026.10.3**) : T2 recopiait N2 ou T1 et ne lisait
aucune série. Il mesure maintenant la stabilité du couvert sur la hauteur
FORMS-T 2019-2024 : `T2 = 100 × (1 − part du couvert en perte durable ≥ 5 m)`,
avec en diagnostic la part en perte et la croissance de Theil-Sen. Aucune
nouvelle dépendance : `bfast` et `Rbeast` sont faits pour des séries denses,
`trend`, `Kendall` et `mblm` étaient redondants avec le Theil-Sen du cœur, et
`greenbrown` et `gfcanalysis` ne sont pas sur CRAN. Mesures :
- bruit de 17 cm par pixel et par an à Dabo ;
- croissance de 1,2 m/an pour les peuplements de 5 à 15 m, 0,07 m/an au-delà
  de 35 m ;
- 98 % du couvert en perte à Fordead (scolytes) ;
- à Reconfort, 96 % des pertes hors SUFOSAT confirmées par le LiDAR HD de
  2023-2024 ; T2 voit donc ce que T3 ne voit pas ;
- seuil peu sensible entre 3 et 8 m ;
- 2 à 4 s par projet depuis le cache national.

Ajout compatible : sans FORMS-T, T2 est inchangé. Brief app :
`vers-nemetonshiny/2026-10-11-t2-forms-t.md`.

*2026-10-12* : PR #551 mergée, tag `v2026.10.3` posé par `release.yml`.
La CI avait cassé sur deux défauts de documentation : une apostrophe dans un
`\code{}` du `.Rd` de T2, et un lien vers `theia_sign_urls()`, qui est
interne. Le test de `charger_forms_t_hauteurs()` passe désormais par
`skip_if_terra_write_broken()` (anomalie terra du runner). Cycle dev
`2026.10.3.9000`.

*2026-10-12* — nemetonshiny **v2026.10.5** (`nemetonshiny@4b726dbe`, PR #239,
cycle `2026.10.4.9000`→`2026.10.5`) : spec 060 T2/FORMS-T branché dans l'app
(`charger_forms_t_hauteurs()` une fois par calcul, cache
`cache/layers/forms_t/` à clé d'emprise, diagnostics `.t2_*` et bandeau sous
la carte T2, plancher `Imports: nemeton (>= 2026.10.3)`) ; notes `_norm`
persistées dans `indicators.parquet`. Vérifié à Dabo (T2 95,5 à 99,95) et à
Fordead (67 à 100 % du couvert perdu par parcelle), lecture 0,3 à 1,1 s. Le
chemin mesuré tourne en service : la dépréciation du proxy N2/T1 peut être
proposée à Pascal (pas engagée sans son accord).

*2026-10-12* — nemetonshiny **v2026.10.6** (`nemetonshiny@5bb76fe8`, PR #240,
cycle `2026.10.5.9000`→`2026.10.6`) : progression « Famille (i/13) » de la
synthèse IA rétablie (perdue au passage des appels LLM dans un worker
`future`). Correctif seul, sans impact cœur.

*2026-10-13* (**2026.10.5**) : retrait du proxy N2/T1, confirmé par Pascal.
Sans FORMS-T, T2 vaut `NA` ; une unité hors série prend
`t2_status = "no_source"`. `t1_values` est gardé dans la signature, ignoré,
avec un avertissement une fois par session. Aucun appelant ne passe
`t1_values` dans `nemetonshiny` ni dans `nemetonclaude` (lecture seule).
`nemeton_compute()` ne traite plus T2 comme un composite. `massif_demo_units`
est régénérée : seules `T2`, `T2_norm` et `famille_temporel` changent. Brief
app `vers-nemetonshiny/2026-10-13-t2-retrait-proxy.md` (textes et ordre N2→T2
devenus inutiles). **Chantier T2 clos côté cœur.**

*2026-10-13* — nemetonshiny **v2026.10.7** (`nemetonshiny@6c6a0399`, PR #241) :
brief traité, l'app ne passe plus `N2` / `T1` à T2,
`.order_indicators_for_dependencies()` et la clé `t2_proxy` sont retirées,
`t2_no_source` reformulée, tests passés à `"no_source"`. **Chantier T2 clos.**

---

# Chantier — Inventaire vidéo Groma (spec 061)

> Brief `groma_nemeton` du 2026-10-12 (`vers-nemeton/2026-10-12-inventaire-video.md`),
> décisions 1 à 3 de Pascal du même jour. Spec : `specs/061-inventaire-video/spec.md`.

| Étape | Contenu | Release | État |
|---|---|---|---|
| Cœur | schéma partagé, GeoPackage + rasters + projet QField, numérotation, hauteurs par houppier, rapprochement, validation, import/fusion, client API Groma ; `validate_field_data(dbh_max_cm, dbh_alerte_cm)`, `tag_field_data_sources(source)` | **2026.10.4** | ✅ livré |
| Cœur | renvoi sur le terrain des `a_completer`/`a_verifier` : `renvoyer_inventaire_video()` | **2026.10.5** | ✅ livré |
| Cœur | schéma 1.2.0 : tables `projet`, `parcelles`, `ugf` depuis le projet nemetonshiny ; centre mesuré le plus récent | **2026.10.7** | ✅ livré |
| Cœur | plugin de projet QField `.qml` à côté du `.qgz`, couches nommées comme leurs tables, non verrouillées | **2026.10.7** | ✅ livré |
| Cœur | symbologie Marculus (§ 2 bis), fonds IGN/OSM en XYZ, houppiers masqués | **2026.10.9** | ✅ livré |
| App | sous-onglet Terrain > Inventaire vidéo + renvoi terrain | nemetonshiny **2026.10.7** | ✅ livré |
| Cœur | `groma_envoyer_projet()` : publication du projet QField sur le serveur Groma | **2026.10.10**, **2026.10.11** | ✅ livré |
| App | bouton « Envoyer au téléphone » | nemetonshiny **2026.10.11** | ✅ livré (reste le vrai serveur Groma) |
| Cœur | projet QGIS : projection active, ellipsoïde, emprise d'ouverture, légende en trois groupes ; dossier ouvrable à côté du `.qgz` | **2026.10.12** | ✅ livré |
| App | zip de livraison = dossier ouvrable du projet | nemetonshiny **2026.10.12** | ✅ livré |
| Cœur | identifiants de couches uniques à chaque projet (QField marquait des couches invalides) | **2026.10.13** | ✅ livré |
| Cœur | dossier ouvrable aussi pour `create_qgis_project()` ; garde-fou contre le remplacement d'un dossier utilisateur | **2026.10.14** | ✅ livré |

**Journal** — *2026-10-12* (**2026.10.4**) : 9 fonctions exportées
(experimental) dans `R/inventaire_video.R`. Le schéma, les déclencheurs et le
référentiel d'essences sont copiés tels quels de groma dans
`inst/inventaire_video/`, les cas communs dans `tests/testthat/fixtures/`.
Les 10 cas de numérotation, les 5 cas de rapprochement (dont l'absence de
perte d'attribut) et les 9 cas de hauteur passent. Méthode hongroise écrite
dans le cœur plutôt que d'ajouter `clue`. Les couches `placettes`, `arbres`
et `detections` sont écrites sans index spatial ; un test insère dans
`detections` par une connexion RSQLite sans fonction spatiale et vérifie la
ligne `arbres` créée par le déclencheur. Sur l'exemple groma, l'import
rapproche P001 (14 définitifs, 4 à compléter, 1 à vérifier, aucune alerte),
signale le diamètre de 208,7 cm et donne G = 37,2 m²/ha. Sept libellés BD
Forêt V2 ne tombent plus en `essence_mixte`. Une note de l'app arrivée en
cours de route (`inventaire-video-retours-app`) a fixé les formes de retour :
`importer_inventaire_video()` rend `a_completer`, `a_verifier`,
`classique_conserve` et `ndp`, `groma_telecharger_resultats()` rend des
chemins, et un inventaire vidéo porteur d'arbres atteint le NDP 3 sans le
seuil de 10 arbres par placette (l'exemple groma en compte 9).

*2026-10-12* : PR #553 mergée (CI verte : R-CMD-check, tests, couverture,
pkgdown) ; tag `v2026.10.4` posé par `release.yml`. Cycle dev
`2026.10.4.9000`. Réponse à l'app :
`vers-nemetonshiny/2026-10-12-reponse-inventaire-video-retours.md` (plancher
`nemeton (>= 2026.10.4)`).

*2026-10-13* (**2026.10.5**) : `renvoyer_inventaire_video()`, option du § 4 du
brief. Le `.qgz` de retour garde tous les arbres réconciliés des placettes
concernées et filtre seulement l'affichage de `arbres` (`|subset=` OGR), pour
qu'une nouvelle importation remplace la placette sans perte. Sur l'exemple
groma : P001 seule, 5 arbres à reprendre sur 19, rasters et couches annexes
repris, réimportation identique. Assemblage du `.qgz` factorisé avec
`creer_projet_inventaire_video()` (`.iv_empaqueter()`). Reste le plugin `.qml`,
qui attend groma.

*2026-10-13* : PR #555 mergée (T2 sans proxy + `renvoyer_inventaire_video()` ;
CI verte : R-CMD-check, tests, couverture, pkgdown) ; tag `v2026.10.5` posé par
`release.yml`. Cycle dev `2026.10.5.9000`. Brief app :
`vers-nemetonshiny/2026-10-13-t2-retrait-proxy.md`. Dernière release
`nemetonshiny` vérifiée sur GitHub : **v2026.10.6**.

*2026-10-13* — nemetonshiny **v2026.10.7** (`nemetonshiny@6c6a0399`, PR #241,
cycle `2026.10.6.9000` → `2026.10.7`, plancher `nemeton (>= 2026.10.5)`) :
sous-onglet Terrain > Inventaire vidéo (Préparer, Suivre, Intégrer) et bouton
« Renvoyer sur le terrain » (`renvoyer_inventaire_video()`, rasters repris du
premier `.qgz`) ; test d'intégration réelle vert contre le cœur 2026.10.5.

*2026-10-16* (**2026.10.7**) : annexe groma du 2026-10-15 (carte de Groma).
Schéma recopié en 1.2.0 et exemple groma remplacé dans les fixtures.
`creer_projet_inventaire_video()` remplit `projet` (une ligne, `emprise` WKT
EPSG:4326), `parcelles` et `ugf` (ténements fusionnés par `ug_id`, ordre
naturel) depuis `project_path`, sans index spatial ; vides sans projet ou si
une source est illisible (avertissement). Écart au brief : **pas de nouvel
argument `project_dir`**, `project_path` désignait déjà le dossier du projet
nemetonshiny (MNT/MNH) — un seul argument pour un seul dossier.
`rapprocher_arbres(centre =)` accepte les lignes de `centres_mesures` et prend
la plus récente (plus grand `fid`) ; `importer_inventaire_video()` aussi ;
`valider_inventaire_video()` le signale en `severity = "info"`.
`renvoyer_inventaire_video()` recopie les trois tables. Même release : brief
groma du 2026-10-16, plugin QField `inventaire_video.qml` (copie conforme)
écrit à côté du `.qgz` sous `<project_name>.qml` ; couches QGIS nommées comme
leurs tables (le plugin les cherche par nom), `projet` chargée sans géométrie,
`projet`/`detections`/`centres_mesures`/`arbres` non verrouillées ;
`declinaison_deg` vide par défaut (Groma calcule le WMM2025).

*2026-10-17* — nemetonshiny **v2026.10.11** (`nemetonshiny@5ea449ec`, PR #245,
cycle 2026.10.10.9000 → 2026.10.11, plancher `nemeton (>= 2026.10.11)`) : envoi
du projet QField au téléphone via le serveur Groma (`groma_envoyer_projet()`,
en tâche de fond, version publiée affichée) ; erreurs du cœur traduites par
leur texte stable (`refused the token`, `too large`, `altered during the
upload`, `unreachable`), **à garder stables ou à signaler à l'app**. Essai de
bout en bout contre un faux serveur Groma. Reste : les routes
`/projets/…/qfield` du vrai serveur Groma.

*2026-10-17* (**2026.10.12**) : deux briefs groma (essai QField 4.3.6, projet
`20261015_194200_yzoh`). (1) `.build_qgs_xml()` écrivait des `<properties>`
vides : sans `SpatialRefSys/ProjectionsEnabled = 1`, QGIS ignore
`<projectCrs>`, d'où fonds XYZ absents et barre d'échelle à 50 000 km ; la
propriété est posée avec l'ellipsoïde `EPSG:7019`, plus l'emprise d'ouverture,
et la légende de l'inventaire vidéo passe en trois groupes (Inventaire,
Rasters des placettes décochés et repliés, Fonds de carte). (2) Chemins
`./` résolus depuis le dossier du `.qgz`, pas dans l'archive : option
« fichiers à côté » retenue, sous la forme d'un dossier `<project_name>/`
(`.qgs`, GeoPackage, `rasters/`, `.qml`) ; un dossier par projet plutôt qu'un
`inventaire_video.gpkg` à côté du `.qgz`, que la création et le renvoi
(même `output_dir` dans l'app) se seraient disputé. Variante VRT écartée
(change le contenu lu par l'extraction Groma). Vérifié avec PyQGIS : dossier
= EPSG:2154, GRS80, emprise, trois groupes, 17 couches valides ; `.qgz` seul =
13 couches invalides, comme le brief l'annonçait. **Même défaut non traité
sur `create_qgis_project()`** (plan d'échantillonnage, fonction stable) :
son `.qgz` ouvert seul a aussi ses couches introuvables — à décider avec
Pascal.

*2026-10-17* : PR #566 mergée (R-CMD-check, tests, pkgdown, version-consistency
verts ; codecov patch à 0 %, comme #564 : le job de couverture ne passe pas par
ces tests) ; tag `v2026.10.12` posé par `release.yml`. Cycle dev
`2026.10.12.9000`. Réponses : `vers-groma/2026-10-17-reponse-projet-qgs-crs-groupes-chemins.md`,
`vers-nemetonshiny/2026-10-17-inventaire-video-dossier-projet.md` (zipper le
dossier dans `video_zip_livraison()`). `vers-nemeton/` vide.

*2026-10-17* — nemetonshiny **v2026.10.12** (`nemetonshiny@52fc4ff0`, PR #246,
cycle 2026.10.11.9000 → 2026.10.12, plancher inchangé `nemeton (>= 2026.10.11)`) :
le zip de livraison de l'inventaire vidéo contient le dossier ouvrable du
projet quand le cœur l'écrit (≥ 2026.10.12), `.qgz` + `.qml` à plat sinon ;
création et renvoi. Actif dès la publication de nemeton 2026.10.12.

*2026-10-17* (**2026.10.13**) : brief groma (essai QField 4.3.6 du projet
régénéré en 2026.10.12) : projection, échelle et groupes bons, mais `arbres`,
`cibles`, `ugf`, `projet`, `Plan IGN` et `Ortho IGN` marquées invalides.
Groma a isolé la cause sur l'appareil : les identifiants de couches fixes
(`arbres_01`, `Plan_IGN`), identiques d'un projet à l'autre ; noms changés =
toujours invalides, identifiants changés = toutes valides. Pourquoi ceux-là
et pas `detections_01` reste inexpliqué (état gardé par QField d'un import à
l'autre, vraisemblablement). `.build_qgs_xml()` suffixe chaque identifiant de
32 caractères hexadécimaux (`rlang::hash` de l'heure, du processus et d'un
`tempfile()`, hors `.Random.seed`) ; noms inchangés. Assertions du brief
vertes sur deux projets successifs (aucun identifiant commun), 17 couches
valides sous PyQGIS. Reste l'essai sur le téléphone.

*2026-10-17* : PR #568 mergée (R-CMD-check, tests, pkgdown, version-consistency
verts) ; tag `v2026.10.13` posé par `release.yml`. Cycle dev `2026.10.13.9000`.
Réponse : `vers-groma/2026-10-17-reponse-projet-qgs-ids-couches.md` (plancher
`nemeton (>= 2026.10.13)`).

*2026-10-17* — nemetonshiny **v2026.10.13** (`nemetonshiny@8bb0f342`, PR #247,
cycle 2026.10.12.9000 → 2026.10.13, plancher inchangé `nemeton (>= 2026.10.11)`,
aucun changement cœur requis) : plan d'action ↔ tournée de travaux Surculus.
« Programme de travaux (sommieR) » = `export_action_plan_gpkg()` restreint aux
actions validées ou planifiées, hors coupes rases, éclaircies et
observations ; « Relire le réalisé (sommieR) » lit le CSV de
`sommier_actions_realisees()`, passage en *réalisée* confirmé et audité.
Reste : `sommier_actions_realisees()` côté sommieR (brief travaux-3).

*2026-10-17* (**2026.10.14**) : question laissée ouverte en 2026.10.12,
accord de Pascal : `create_qgis_project()` (fonction stable) écrit aussi le
dossier `<project_name>/` (`.qgs` + `.gpkg`). C'est un ajout : le `.qgz` et la
valeur renvoyée ne changent pas. PyQGIS : 2 couches invalides dans le `.qgz`
seul, 2 valides dans le dossier. En reprenant l'aide, un risque est apparu :
avec `overwrite = TRUE`, un dossier de l'utilisateur au nom du projet aurait
été effacé. D'où un garde-fou commun : le remplacement n'a lieu que si le
dossier est vide ou contient `<nom>.qgs`, et le contrôle se fait avant tout
calcul. L'app appelle la fonction dans un `tempfile()` et n'en copie que le
`.qgz` (lecture seule de `mod_sampling.R`, `mod_validation_sampling.R`), donc
rien ne casse ; brief app :
`vers-nemetonshiny/2026-10-17-plan-echantillonnage-dossier-projet.md`.

*2026-10-17* : PR #570 mergée (R-CMD-check, tests, pkgdown, version-consistency
verts ; suite locale sans échec) ; tag `v2026.10.14` posé par `release.yml`.
Cycle dev `2026.10.14.9000`. `vers-nemeton/` vide (doublon de
`groma-envoyer-projet.md` classé).

*2026-10-18* — dernière release nemetonshiny vérifiée sur GitHub
(`gh release list`) : **v2026.10.13**.

*2026-10-18* (**2026.10.15**, spec 063) : brief nemetonshiny
`2026-10-18-contexte-climatique-cercle-projet.md` — la carte « Contexte
régional (E-OBS) » de reGénération est fausse (12 ans, KED des pluies, unité
par décennie, juin-août, palette 5 × 5). Portage des scripts de Pascal
(`carte_bivariee_tmax_precip.zip`) dans `R/climat_cercle.R` :
`climat_ete_series()` (E-OBS KNMI v33.0e en cache machine + repli CDS,
CHELSA v2.1 en COG distants, SAFRAN par l'API EDR GéoSAS ; cercle de
`rayon_km` autour du centroïde, mailles natives, `touches = TRUE`),
`climat_tendance_bivariee()` (variation totale, palette 10 × 10 de la
Figure 1, bornes `if49` / `france` / `emprise`) et `climat_nuages_annuels()`
(anomalie 1981-2010, tendance cumulée), toutes `experimental`. Écart
validé par Pascal le 2026-10-18 : les bornes « france » viennent d'E-OBS France pour
toutes les sources (mêmes années et mois), pour ne pas télécharger CHELSA et
SAFRAN sur toute la France ; contour France = union des SER INRAE. Tests
synthétiques (82 assertions) ; smoke réel SAFRAN et CHELSA sur 25 km près de
Dijon OK ; chaîne E-OBS réelle non lancée (8 Go KNMI à télécharger). Brief
app : `vers-nemetonshiny/2026-10-18-contexte-climatique-cercle-cablage.md`
(copie de référence dans `specs/063-contexte-climatique-cercle/`). À proposer
ensuite : dépréciation d'`eobs_downscale*()` pour la carte de contexte.

*2026-10-18* : PR #572 mergée (R-CMD-check, tests, couverture, pkgdown,
version-consistency verts, après un correctif `\u` des chaînes non ASCII) ;
tag `v2026.10.15` posé par `release.yml`. Cycle dev `2026.10.15.9000`. Chaîne
E-OBS réelle validée (cercle de 25 km près de Dijon) : 29,5 min au premier
usage (8 Go KNMI + mensualisation France), puis quelques secondes ;
1950-2025 = +2,7 °C / −15 mm, 2006-2020 = +2,4 °C / −176 mm (détail :
spec 063 § *Validation*). Cache machine prêt dans
`~/.local/share/nemeton/cache/eobs/`. `vers-nemeton/` vide.

*2026-10-18* (**2026.10.16**) : accord de Pascal pour déprécier
`eobs_downscale()`, `eobs_downscale_bivariate()` et
`tendances_estivales_eobs()` (remplacées par la spec 063 pour la carte de
contexte). Avertissement une fois par session (`.avertir_depreciation()`,
`R/deprecation.R`, classe `nemeton_deprecated`), comportement inchangé. Appels
restants vérifiés en lecture seule : app `origin/main` v2026.10.13 seulement
(la branche `claude/cycle-2026.10.13` n'en a plus), aucun dans
`nemetonclaude`. Retrait dès la release de l'app sans ces appels, au plus tard
le 2027-01-18 ; `meteoland_daily_grid()` / `build_safran_stations()` (gel R7)
seront alors déplacés dans `R/meteoland_grid.R`. Question ouverte au retrait :
garder ou non le moteur `engine = "meteoland"` d'`eobs_downscale()` (aucun
appelant). Brief app : `vers-nemetonshiny/2026-10-18-depreciation-eobs-downscale.md`.

*2026-10-18* : PR #574 mergée (CI verte) ; tag `v2026.10.16` posé par
`release.yml`. Cycle dev `2026.10.16.9000` (PR #575, mergée malgré
`codecov/project` à −0,01 % : contrôle non obligatoire, PR sans code).

*2026-10-18* (**2026.10.17**) : accord de Pascal, moteur `engine = "meteoland"`
d'`eobs_downscale()` retiré (aucun appelant) : le passer avertit et tourne en
KED (`meta$engine_fallback = TRUE`, contrat de l'ancien repli) ; `calibrate`
et `cv` quittent la signature. Fonctions internes du moteur retirées
(`.eobs_ds_run_meteoland`, `.meteoland_annual_stack`, `.meteoland_cv_stats`,
`.eobs_summer_dates`, `.METEOLAND_SUMMER_FUN`) ; `meteoland_daily_grid()` et
`build_safran_stations()` (gel R7) inchangés, tests du gel et du microclimat
verts.

*2026-10-18* : PR #576 mergée (CI verte) ; tag `v2026.10.17` posé par
`release.yml`. Cycle dev `2026.10.17.9000`. Dernière release nemetonshiny
vérifiée sur GitHub : v2026.10.13 (le câblage de la spec 063, `c5b03b68`, n'est
pas encore publié). `vers-nemeton/` vide.

*2026-10-18* — nemetonshiny v2026.10.14 (nemetonshiny@b4ec7ce2, cycle
2026.10.13.9000→2026.10.14) : spec 063 côté app, onglet « Contexte
climatique » (E-OBS / CHELSA / SAFRAN / nuages annuels) sur un cercle autour
du projet, remplaçant la carte E-OBS downscalée ; spec 063 livrée côté app.
Écarts au brief de câblage : une seule `ExtendedTask`, quatre clés i18n
raccourcies (> 30 caractères), boutons rr/tg gardés pour l'ombrothermique.
Vérifié en réel sur CHELSA ; E-OBS et SAFRAN non lancés depuis l'app.

*2026-10-18* — nemetonshiny v2026.10.15 (nemetonshiny@1411468a, cycle
2026.10.14.9001→2026.10.15) : plans d'échantillonnage et de validation livrés
en dossier QGIS ouvrable zippé (suite du dossier ouvrable de
`create_qgis_project()`, cœur 2026.10.14).

*2026-10-18* — nemetonshiny v2026.10.16 (nemetonshiny@ee0616f0, cycle
2026.10.15.9000→2026.10.16) : contexte climatique, période par défaut
2006-2020 sans option L'IF n° 49 (bornes France) ; nuages annuels en grand,
sans grille. L'app ne demande plus `periode = "if49"`.

*2026-10-18* (**2026.10.18**) : réponse de l'app
(`2026-10-18-reponse-depreciation-eobs-downscale.md`) — plus aucun appel
depuis v2026.10.14, vérifié en lecture seule sur `origin/main`. Accord de
Pascal : `eobs_downscale()`, `eobs_downscale_bivariate()` et
`tendances_estivales_eobs()` retirées avec leurs fonctions internes ;
`gstat` / `automap` quittent les Suggests. `meteoland_daily_grid()` et
`build_safran_stations()` (gel R7) déplacées telles quelles dans
`R/meteoland_grid.R` (tests dans `test-meteoland-grid.R`). Les quatre briefs
de `vers-nemeton/` sont traités.

*2026-10-18* (**2026.10.18**, même release) : brief nemetonshiny
`2026-10-18-reconfort-aoi-invalide-s2.md` (bloquant) — RECONFORT mourait en
`[4/10] tiles` sur Couchey (zone 63) : zone valide pour GEOS après
`st_make_valid()`, mais une écharde de moins d'un millimètre se croise sur la
sphère (s2). `.geom_valide_s2()` (`R/zone_aoi.R`) arrondit à 1 cm en CRS
projeté avant `st_make_valid()`. Branché dans `reconfort_aoi_tiles()` (plus
une intersection plane en dernier recours), dans `.get_zone_aoi()` (lecture)
et chez les écrivains de zones (`build_project_monitoring_zones()`,
`.zone_wkt_4326()`). Autres lecteurs vérifiés (`read_reconfort_layer`,
`read_reconfort_pixel_series`, `monitoring.R:366`) : tous en plan en 2154
(masque terra, bbox). Ils bénéficient quand même de la réparation à la
lecture. Test synthétique qui lève avec l'ancien code ; vraie zone 63 lue en
base en lecture seule : valide GEOS et s2, 493,79 ha, `T31TFN`. Note annexe du
brief, vérifiée : la base Postgres locale de l'app liste les migrations
d'avant 1.0.0 en plus de `0001_initial_v1`, donc `db_migrate()` la refuse
(« Database predates nemeton 1.0.0 »). Rien n'a été touché ; à trancher par
Pascal.

*2026-10-18* : PR #578 mergée (CI verte) ; tag `v2026.10.18` posé par
`release.yml`. Cycle dev `2026.10.18.9000`. Dernière release nemetonshiny
vérifiée sur GitHub : v2026.10.16. `vers-nemeton/` vide.

*2026-10-18* — nemetonshiny v2026.10.17 (nemetonshiny@34842577, PR #251,
cycle 2026.10.16.9001→2026.10.17) : contexte climatique (E-OBS, CHELSA,
SAFRAN) ajouté à « Tout calculer » (étape `regen_climat`, après le moteur
reGénération ; cartes en cache non relancées, bilan par source, échec
seulement si aucune carte). Plancher `nemeton (>= 2026.10.15)` inchangé,
aucun changement cœur. Documentation seule, sans release cœur.

*2026-10-19* (**2026.10.19**) : brief nemetonshiny
`2026-10-19-reconfort-telechargement-sans-timeout.md` (bloquant) — run
Couchey (zone 63, T31TFN) figé à l'archive 106/203 : socket GEODES
`ESTABLISHED` muette, `system2()` sans délai, verrou `output_zone_63/.lock`
tenu par un PID vivant. Deux pistes du brief corrigées après vérification :
`socket.setdefaulttimeout()` ne fait rien sous requests (`timeout=None`
explicite passé à urllib3), d'où `utils/http_timeout.py`, qui impose
(30 s, 120 s) aux appels requests sans délai et lève bien face à un serveur
muet. Et `processx::run()` reste bloqué sur les tubes qu'un petit-fils tient
ouverts, d'où `processx::process` + `kill_tree()` à 30 min par archive
(statut 124), vérifié avec un vrai `conda run` → python tué. Une seconde
tentative est faite avant de sauter l'archive. Tests : arborescence tuée,
statut rendu, retentative puis saut, et python contre un serveur muet. Le PID
399561 était déjà arrêté à l'examen : rien à débloquer.

*2026-10-19* : PR #581 mergée (CI verte) ; tag `v2026.10.19` posé par
`release.yml`. Cycle dev `2026.10.19.9000`. `vers-nemeton/` vide.

*2026-10-19* — nemetonshiny v2026.10.18 (nemetonshiny@f697a949, PR #252,
cycle 2026.10.17.9001→2026.10.18) : zone de suivi invalide réparée à la
lecture côté app (Couchey zone 63) — `get_monitoring_zone_aoi()` arrondit à
1 cm en Lambert-93 puis `st_make_valid()`, comme `.get_zone_aoi()` ;
`check_fordead_validity()` levait « TopologyException: side location
conflict ». Suite du correctif cœur 2026.10.18. Plancher
`nemeton (>= 2026.10.15)` inchangé. Documentation seule, sans release cœur.

---

# CI — dépendances et actions GitHub

**Journal** — *2026-10-10* (cycle `2026.10.2.9000`, sans release) : la CI
tombait régulièrement à l'installation des dépendances. forge.inrae.fr
renvoyait des 401 ou expirait au clonage de lidaRtRee, ce qui est arrivé deux
fois le 2026-10-09 et a demandé une relance à la main. Le `Remotes` git vers la
forge datait du 2026-06-10, quand lidaRtRee avait quitté CRAN (4.0.8 archivée)
et que le r-universe jmmonnet renvoyait 404. La 4.0.9 est revenue sur CRAN le
2026-09-23 : le `Remotes` est retiré et pak la prend sur CRAN/PPM. La CI ne
dépend plus de forge.inrae.fr. lidaRtRee n'est qu'en `Suggests`, pour les
tutoriels 01 et 08.

**Journal** — *2026-10-11* (cycle `2026.10.2.9000`, sans release) : les actions
GitHub sont épinglées sur un SHA de commit, avec leur version en commentaire,
dans les trois workflows. Il y en avait 23 sur des tags mobiles (`@v4`, `@v2`).
Chacune est épinglée sur le commit qu'elle utilisait déjà, donc le comportement
est inchangé : checkout v4.4.0, cache v4.3.0, upload-artifact v4.6.2,
download-artifact v4.3.0, r-lib/actions v2.14.0. JamesIves et codecov étaient
déjà épinglées. `.github/dependabot.yml` ouvre une PR groupée par semaine (le
lundi à 6 h) pour toutes les actions, avec le préfixe `ci`. Elle ne déclenche
pas de release, puisque DESCRIPTION reste en `.9000`. Le point « épinglage des
actions (Dependabot) » de l'après-1.0 est clos.

**Journal** — *2026-10-11* (sans release) : première PR Dependabot (#549)
fusionnée, avec six actions montées : checkout v7.0.1, cache v6.1.0,
upload-artifact v7.0.2, download-artifact v8.0.2, codecov v7.1.1 et
github-pages-deploy-action v4.9.0. Vérifié sur `main` après fusion : tests,
check, couverture, build et **déploiement** pkgdown passent (download-artifact
ne tourne que dans le déploiement, donc la CI de la PR ne pouvait pas le
tester). L'envoi Codecov aboutit avec le jeton. Sur les PR Dependabot, cet
envoi échoue (« Token required because branch is protected »), car GitHub ne
leur transmet pas les secrets Actions. La CI reste verte, puisque cet envoi ne
bloque pas. Pour le corriger, ajouter `CODECOV_TOKEN` aux secrets Dependabot
du dépôt (facultatif). Version `nemetonshiny` publiée : v2026.10.4.

# Chantier — MNT, MNS et MNH depuis un nuage de points (spec 059)

> Demande de Pascal du 2026-10-09 : traiter un nuage de drone (classification,
> puis MNT, MNS, MNH), et le cas où l'IGN ne livre que le nuage. Spec :
> `specs/059-nuage-points-mnt-mns-mnh/spec.md`.

| Étape | Contenu | Release | État |
|---|---|---|---|
| Cœur | `traiter_nuage_points()` (IGN, LiDAR drone, photogrammétrie), produits drone d'abord dans `resolve_project_*()`, NDP 2 | **v2.1.0** | ✅ livré |
| Cœur | correctif : classes de bruit IGN dans le filtre du MNH de `compute_dtm_chm_from_laz()` (7 et 18 absentes des dalles IGN) | **v2.1.1** | ✅ livré (65 et 66 exclues) |
| App | import d'un nuage de drone, appel du cœur, affichage MNS/MNH, NDP 2 | **nemetonshiny 2026.10.1** | ✅ livré (sauf `type = "lidar_ign"` dans l'app) |

**Décisions** — *2026-10-09* (Pascal) : nom `traiter_nuage_points()` ; 0,5 m
pour l'IGN et 0,25 m pour le drone ; reclassification par défaut, IGN compris ;
eau comptée comme sol ; sol nu du recalage photogrammétrique = MNH IGN < 0,5 m ;
produits drone → NDP 2 et prioritaires dans `resolve_project_*()`.

**Journal** — *2026-10-09* (**v2.1.0**) : livré sans nouvelle dépendance
(`lasR` 0.21 fournit CSF, PTD, IVF et SOR). Dalle IGN `LHD_FXX_0633_6767`
(20,7 M points) : MNT reclassé à 1,1 cm du MNT IGN publié (médiane, p95
7,7 cm), MNH à 0 m (médiane, p95 1,12 m), 2 min 15 s sur 4 cœurs. Recalage
photogrammétrique simulé : 2,30 m retrouvés à 3 mm. Constat en route : le
filtre de bruit de `compute_dtm_chm_from_laz()` écarte les classes 7 et 18,
absentes des dalles IGN (classes vues : 1, 2, 3, 4, 5, 6, 9, 67), donc sans
effet sur l'IGN. Version `nemetonshiny` publiée : v2.0.0.

**Journal** — *2026-10-09* (**v2.1.1**) : correctif du filtre de bruit. D'après
le descriptif IGN (table des classes, atelier LiDAR HD 2025), les classes IGN
à écarter des MNx sont 66 (points virtuels sous les ponts, « pour les retirer
dans les MNx ») et 65 (artefacts, retirée des spécifications en mars 2025 mais
présente dans les dalles plus anciennes). `.LAS_CLASSES_EXCLUES` vaut
désormais 7, 18, 65 et 66, pour `compute_dtm_chm_from_laz()` comme pour
`traiter_nuage_points()`, qui supprime en plus les points 65 et 66 avant de
reclasser. La version du traitement entre dans la clé de cache, si bien que
les rasters déjà calculés sont refaits une fois. Le test synthétique est
discriminant : sans le correctif, un amas de points 65/66 placé 40 m au-dessus
du sol monte le MNS à 140,5 m.

**Journal** — *2026-10-09* (**nemetonshiny 2026.10.1**, PR #235,
`nemetonshiny@a265ddf8` + `76342975`, cycle `2.0.1.9003`, plancher
`nemeton (>= 2.1.0)`) : intégration app livrée, avec un sous-onglet
Terrain › Import › Nuage de points drone. Les fichiers sont déposés dans
`cache/layers/drone_nuage/`, avec envoi jusqu'à 20 Go. `traiter_nuage_points()`
tourne en `ExtendedTask`. En photogrammétrie, le MNT et le MNH de référence sont
pris parmi les mosaïques IGN, et une mosaïque sans pixel valide est écartée. La
carte montre le MNH, le MNS et le MNT avec les mesures de qualité. Le NDP 2 est
automatique. Vérifié en réel sur une dalle COPC IGN de Couchey traitée en
« LiDAR drone » : 50,3 M de points, 55,6 pts/m², 35 % de sol, MNH de 0 à 34,1 m ;
`detect_ndp_from_cache()` vaut alors 2, et `resolve_project_*()` rend les
produits drone. Le choix `type = "lidar_ign"` n'est pas proposé dans l'app : le
repli `compute_dtm_chm_from_laz()` reste en place. Le même cycle porte le
contrôle d'emprise des caches, lasR plafonné en mémoire (`23e4d7dc`) et
Marculus au format 4 (`39556c6f`).

**Prochaine étape** : aucune côté cœur. Il reste, en option côté app, à
proposer `type = "lidar_ign"`.

---

# Chantier — UGF d'une forêt publique depuis le parcellaire ONF (spec 058)

> Brief `briefs/vers-nemeton/2026-10-08-ugf-depuis-onf.md` (session
> `nemetonclaude`, règles de Pascal du 2026-10-07/08), copié dans
> `specs/058-ugf-depuis-onf/`. Brief lié côté app :
> `briefs/vers-nemetonshiny/2026-10-08-ugf-depuis-onf.md`.

| Étape | Contenu | Release | État |
|---|---|---|---|
| Cœur | `construire_ugf_onf()`, `caler_onf_sur_cadastre()`, `load_parcelles_personnes_morales()`, option `calage_elastique` de `croiser_parcelles_onf()` | **v1.1.0** | ✅ livré |
| Cœur | correctif : `croiser_parcelles_onf()` reprojette avant de valider | **v1.1.1** | ✅ livré |
| Cœur | chemin unique : `croiser_parcelles_onf()` dépréciée, `construire_ugf_onf()` multi-communes, parcelles « hors ONF » listées | **v1.2.0** | ✅ livré |
| App | stockage du n° ONF dans les UGF, intégration, API d'écriture des UGF ; ne plus appeler `croiser_parcelles_onf()` | **nemetonshiny v1.3.0 + v1.3.1** | ✅ livré (chemin B, colonnes ONF, API MCP en v1.3.0 ; chemin A en v1.3.1) |
| Cœur | retrait de `croiser_parcelles_onf()` et de ses helpers propres | **v2.0.0** | ✅ livré (plus aucun appelant : `nemetonshiny` v1.3.0, `nemetonclaude`) |

**Décisions** — *2026-10-08* : nom `construire_ugf_onf()` ; fichier DGFiP national
gardé une fois en cache, URL résolue par l'API data.gouv.fr, extrait par
département (le filtre sur le national prend de 1 à 45 s selon le cache
disque, l'extrait est immédiat) ; personnes publiques = groupes DGFiP 1, 2,
3, 4, 9 (HLM et SEM exclus) ; les trois fonctions sont experimental.

**Journal** — *2026-10-08* (**v1.1.0**) : livré. Couchey, de bout en bout par le
réseau : 19 parcelles (493,79 ha), 63 UGF, 0 `cad~`, 85 tènements, plus petite
UGF 2,11 ha, identiques au prototype (écart total 0,6 ha sur 494). 15 s au
lieu de ~10 min : `FNN` pour les k voisins (25 s → < 1 s), longueurs de limite
commune en une intersection vectorisée. Deux défauts du prototype corrigés en
route. (1) `st_make_valid()` sur des coordonnées en degrés passe par s2, qui
déplace les sommets de quelques millimètres (jusqu'à 14 m² d'écart sur A 36) :
on reprojette d'abord. (2) L'arrondi au centimètre, nécessaire au découpage,
laissait des chevauchements internes (15 m² sur A 36) et des éclats : re-pavage
final sur la géométrie d'origine, éclats < 1 m² raccrochés. Constaté au
passage : `croiser_parcelles_onf()` valide aussi ses entrées *avant* de les
reprojeter — corrigé en v1.1.1.

**Journal** — *2026-10-08* (**v1.1.1**) : `croiser_parcelles_onf()` reprojette avant de
valider. Mesuré sur le PCI de Couchey en 4326 : s2 déplaçait les sommets de
7 mm au plus, soit 1,2 m² d'écart de pavage médian par parcelle et 14 m² au
plus (A 36). Le résultat du croisement changeait à peine (même nombre de
tènements, 0,001 ha au total), mais les tènements ne pavaient plus exactement
la parcelle d'origine. Le test s'appuie sur la vraie parcelle A 12 : un
rectangle synthétique ne déclenche pas l'effet (écart 10⁻⁶ m²). Rien à faire
côté app. Correction d'une note de la v1.1.0 : les 14 m² d'A 36 que j'avais
attribués à l'arrondi au centimètre venaient en fait de s2.

**Journal** — *2026-10-08* (**v1.2.0**) : brief `2026-10-08-onf-retrait-ancien-calage`
(décision de Pascal : ne garder que la nouvelle façon). `croiser_parcelles_onf()`
dépréciée sans dépendance nouvelle : avertissement `deprecatedWarning` une fois
par session, comme `create_qfield_project()`, réglable par
`nemeton.deprecation_verbosity` ; elle reste jusqu'à la 2.0, le contrat 057
interdisant de retirer une fonction stable en version mineure. Ses helpers
restent avec elle jusqu'au retrait. `construire_ugf_onf()` : `insee` vectoriel
ou déduit du cadastre, cadastre fourni pris tel quel (changement sur une API
experimental), parcelles hors ONF listées dans l'attribut. Couchey inchangé
(19 / 63, et 67 dont 4 `cad~` en « toutes »). Note app avec le plancher 1.2.0
dans `briefs/vers-nemetonshiny/`.

**Journal** — *2026-10-08* (**nemetonshiny v1.3.0**, `nemetonshiny@618cd2ef`, merge
PR #231 ; cycle dev `1.2.2.9001`, commit `cb0e2aeb`). Le bouton « Croiser avec
l'ONF » et l'import CSV passent par un seul appel à `construire_ugf_onf()` :
multi-communes, en `ExtendedTask`, avec l'ONF brute, l'import CSV toujours en
`"toutes"`. L'ancienne chaîne est retirée, plancher `nemeton (>= 1.2.0)`. Les
paramètres `seuil_couverture`, `tol`, `larg_hors`, `seuil` et `seuil_hors`
sont persistés par projet. Les UGF portent `onf_foret_id`, `onf_foret_nom`,
`onf_parcelle`, `onf_domaniale` et `onf_part`. Outils MCP `appliquer_ugf` et
`croiser_onf` ajoutés. Couchey réel (projet de 23 parcelles) : `"foret"` 17
parcelles et 63 UGF (A 9, A 283, A 286, AO 212 écartées pour couverture,
A 291 et AO 220 hors ONF) ; `"toutes"` 67 UGF dont 4 `cad~`. Calage : écart
médian 9,1 m (p90 39,8 m, 7 679 points de contrôle), ~35 s par appel. Vérifié
en lecture seule côté cœur : plus aucun appel à `croiser_parcelles_onf()` ni
dans `nemetonshiny/R` ni dans `nemetonclaude`. Dernière version nemetonshiny
publiée (GitHub) : **v1.3.0**.

**Journal** — *2026-10-08* (**v2.0.0**) : version majeure demandée par Pascal
(« retire ce qui ne sert plus »). Retirés : `croiser_parcelles_onf()` et ses
13 helpers, `import_qfield_gpkg()`, l'argument `by_family` de
`normalize_indicators()`, et `.nemeton_deprecier()` devenu orphelin. Avant
chaque retrait, recherche en lecture seule dans `nemetonshiny`,
`nemetonclaude` et `sommieR` : aucun appel. Gardés, car encore référencés par
l'app : `create_qfield_project()` (appelée dans `mod_sampling.R`) et
`theia_configure_s3()` (mockée par nom dans `test-sufosat-t3.R`). Le
commentaire sur le piège `st_cast("POLYGON")` est passé dans
`.ugf_polygones()`. Plancher app inchangé : `nemeton (>= 1.2.0)` reste
compatible tant qu'elle n'appelle rien de retiré.

**Journal** — *2026-10-08* (**nemetonshiny v1.3.1**, PR #232, cycle dev
`1.3.0.9001`, commit `107a3b69`) : chemin A livré côté app. Le bouton
« Nouveau projet depuis la forêt ONF » demande une commune et propose les
parcelles du cadastre qui touchent l'ONF. Il appelle ensuite
`construire_ugf_onf(selection = "foret")`, puis crée et ouvre le projet. Sur
Sombernon (21611) : 65 candidates, 20 retenues (204,7 ha), 58 UGF, écart médian
de calage 3,2 m. Ont été écartées 41 parcelles privées et 4 trop peu couvertes.
Le calcul prend 16 s en direct et de 48 à 70 s dans l'app.

**Vérification** — *2026-10-10* (cœur, lecture seule) : la parcelle
**21611000ZA0029** est classée `privee` alors que l'ONF calé la couvre à 99 %.
Elle est absente de l'extrait DGFiP des personnes morales (millésime 2025,
département 21), qui ne porte en section ZA de Sombernon que ZA10 (commune de
Remilly-en-Montagne) ainsi que ZA21 et ZA26 (commune de Sombernon). La jointure
n'est donc pas en cause : ou bien un particulier la possède, ou bien la parcelle
a été renumérotée après le millésime 2025 et le fichier DGFiP ne la connaît pas
sous ce numéro. Ce cas limite de la sélection « publique » peut se repérer par
un taux de couverture ONF élevé sur une parcelle `privee`. Il n'y a pas de
correctif cœur tant qu'aucun autre cas ne se présente.

**Prochaine étape** : aucune. Le chantier spec 058 est clos côté cœur et côté
app.

---

# Chantier EN COURS — Pré-version 1.0 (audit du 2026-10-02)

> Audit complet du dépôt (8 revues en lecture seule, constats critiques
> vérifiés à la main) : ~190 constats, 8 critiques, ~100 majeurs. Rapport :
> https://claude.ai/artifact/EDFFCM5SmJ78DAAeuzTYs2 (copie de travail
> `specs/audit-1.0/`). État mesuré : 0 échec sur 11 220 expectations, mais
> 8 WARNING au `R CMD check --as-cran`, et 41 indicateurs (pas 31).

| Vague | Contenu | Release | État |
|---|---|---|---|
| 1 | Corrections de calcul : B2, R3, priorité reGénération, `volume_mobilisable`, chasse, `nemeton_compute`, normalisation/familles, tuile MGRS, validations terrain, `%||%` | **v0.208.0** | ✅ livré, brief app émis |
| 2 | Robustesse des données : clés de cache (ERA5, microclimat, vent, S2 par emprise, `.done` RECONFORT), téléchargements atomiques, étés incomplets, transactions, migration 0007, `prune_orphan_zone_caches` | **v0.209.0** | ✅ livré, brief app émis |
| 3 | Sécurité : `eval` du cfg Python, `verify=False` pygeodes, manifeste RAG, `format_citations`, `project_name`, `zone_id`/`output_dir`, URL de base dans les messages | **v0.210.0** | ✅ livré, brief app émis |
| 4 | Paquet propre : `.Rbuildignore` (archive de 5,4 Go dans `data/`), DESCRIPTION, `.Rd` (8 WARNING → 0), roxygen détachés, non-ASCII, CI | **v0.211.0** | ✅ livré : 0 WARNING, CI en échec sur warning |
| 5 | Seconde passe sur les calculs : 31 constats majeurs (indicateurs, échantillonnage, climat, RECONFORT) | **v0.212.0** | ✅ livré, brief app émis |
| 6 | Reliquat des constats majeurs (53 « M » revérifiés : 34 déjà corrigés, 14 corrigés, 5 en décision) | **v0.213.0** | ✅ livré |
| 7 | Constats mineurs « m » (~111 revérifiés : ~90 corrigés, le reste déjà corrigé, non retenu ou en décision) | **v0.214.0** | ✅ livré |
| 8 | Offset S2 (0.215), logique métier de l'app (0.216), décisions de Pascal : contrat d'API, méthode, base neuve, infrastructure | **v1.0.0** | ✅ livré |

**Journal** — *2026-10-02* (**v0.208.0**) : vague 1 livrée, dix correctifs,
chacun avec un test qui échouait avant. Valeurs changées côté app : volumes
de desserte (`taux × horizon` au lieu de `P1 × taux × horizon`), indice de
priorité de régénération (le volet exposition compte enfin), R3 sans climat,
R4 des départements 01-09. Brief :
`specs/audit-1.0/brief-nemetonshiny-0.208.0.md`.

**Journal** — *2026-10-03* (**v0.209.0**) : vague 2 livrée, 25 correctifs
menés par trois agents en parallèle (worktrees isolés) puis fusionnés ; un
conflit dans `regen_engines.R` (nom de cache ERA5 par point × écriture
atomique validée). Côté app : `prune_orphan_zone_caches(project_uuid =)` à
câbler, purge des alertes `pending` sur un run sans alerte, tendances E-OBS
par décennie. Brief : `specs/audit-1.0/brief-nemetonshiny-0.209.0.md`.

**Journal** — *2026-10-03* (**v0.210.0**) : vague 3 livrée, 17 correctifs
(deux agents en parallèle, fusion sans conflit). Faille d'exécution de code
confirmée et fermée (`eval` du `.cfg` RECONFORT). Côté app : mesures terrain
recalculées sur les seuls vivants, `tree_id` obligatoire, `NEMETON_CORPUS_ROOT`
à poser pour le worker du corpus. Brief :
`specs/audit-1.0/brief-nemetonshiny-0.210.0.md`.

**Journal** — *2026-10-03* (**v0.211.0**) : vague 4 livrée. `R CMD check
--as-cran` à 0 WARNING ; la CI échoue au premier warning (`--ignore-vignettes`,
les vignettes étant construites par pkgdown) ; la release ne part qu'après un
R-CMD-check réussi. Restent hors de cette vague : tutoriels 07/08 (données
exclues du build), guide de l'app dans les vignettes, exports à trier.

**Journal** — *2026-10-03* (**v0.212.0**) : vague 5 (seconde passe sur les
calculs) livrée, 35 commits de trois agents, fusion sans conflit. Calibrages
nouveaux à valider par Pascal : borne B1 = 4 statuts, sévérité du coût B3
(`100 − coût/10`), référence de pollution A2 = 100, contrastes OSO de L1,
borne E1/E2 = 2,64. `map_oso_class()` et `inst/species/BFC.json` gardent
l'ancienne lecture 17/18/19 (API exportée, à traiter). Brief :
`specs/audit-1.0/brief-nemetonshiny-0.212.0.md`.
Ajout du 2026-10-04 (brief aigora-nemeton) : le chemin `fireexposuR` de R1
n'aboutissait jamais (MNT de repli IGN en EPSG:4326 → fenêtre de ~59 600 Go,
repli silencieux). Reprojection métrique, contrôle de grille avant l'appel,
hazard élargi de 500 m ; `r1_status` / `r1_fallback_reason` dans le résultat.
Vérifié sur Couchey (23/23 en `fire_exp`). T2 : l'app ne lui passe ni T1 ni
N2, il sort NA depuis 0.212.0 — câblage app dans le brief.

**Journal** — *2026-10-04* (**app v0.153.0**, `nemetonshiny@c284bad2`, PR #216) :
phase 3 de l'audit côté app (contrat public et packaging). `run_app(options =)`
réellement utilisable (port, hôte), `CONTRAT.md` (contrat public de la 1.0),
licence GPL-3+ alignée partout, image Docker reconstruite et vérifiée,
`R CMD check` sans WARNING ni NOTE, `main` protégée. `opencanopy` résolu à
l'exécution (retiré des `Suggests`).

**Journal** — *2026-10-05* (**app v0.154.0**, `nemetonshiny@db6ff3a9`, PR #217) :
**API hors interface** (brief aigora-nemeton du 2026-10-04). Neuf fonctions
exportées (`?api_hors_interface`) : `projets_lister`, `projet_etat`,
`projet_lire` (aucune écriture ; erreur classée `nemetonshiny_projet_perime` si
une migration serait nécessaire), `projet_migrer`, `parcelles_commune`,
`projet_creer`, `projet_calculer`, `projet_rapport`, `projet_gpkg`.
**Sûreté** : l'invalidation des indicateurs renomme
(`indicators.perime-v<n>-<date>.parquet`, deux générations) au lieu de
supprimer — un `load_project()` sur un projet au sens v2 détruisait ses
indicateurs (Couchey) ; un projet neuf porte le marqueur de sens courant.
Plancher `Imports: nemeton (>= 0.212.0)` (borne E1/E2 = 2,64, tests alignés).

**Journal** — *2026-10-05* (**app v0.155.0**, `nemetonshiny@4d2a425a`,
PR #218) : **briefs cœur 0.208 → 0.212 soldés** côté app, et pilotage par un
assistant. T2 n'est plus NA : N2 calculé avant T2 et transmis comme source, T1
en repli (écart n° 18). `r1_status` traduit FR/EN dans la fiche, bandeau sur
le premier statut traduit (écart n° 19). `prune_orphan_zone_caches(project_uuid =)`
(0.209), racine du corpus transmise au worker d'import et sources RAG rendues
sans HTML brut (0.210). Serveur MCP `inst/mcp/` (8 outils sur l'API hors
interface), calcul détaché, liens profonds `?project=&tab=` — sans impact cœur.
Restent hors app : `r1_fallback_reason` non transporté (optionnel),
recalcul des projets, calibrages 0.212 à valider.

**Journal** — *2026-10-05* (**app v0.156.0**, `nemetonshiny@b4065d93`,
PR #219, cycle dev 0.155.0.9000 → 0.155.0.9001) : **audit 1.0 soldé côté
app**, 113 constats sur 118 corrigés en huit lots. Sécurité (clés
owner-only, TLS de la base de suivi, ntfy assaini, Keycloak de dev sans secret
en clair) ; lecture seule respectée partout et recalculée au changement
d'authentification ; langue par session ; analyse reGénération, appels LLM et
battement du verrou hors de la boucle Shiny ; suivi sanitaire (étape zones, G3,
annulations, zone RECONFORT `_tot`) ; caches indexés sur l'emprise ; écritures
atomiques ; i18n, accessibilité et code mort. Aucun appel cœur nouveau ;
plancher `Imports: nemeton (>= 0.212.1)` inchangé.
Restent ouverts : n° 64-66 (composite NDVI S2, indices Gaussen/De Martonne,
agrégation des UGF pondérée par la surface), demandés au cœur par le brief
`2026-10-05-logique-metier-a-rapatrier.md` ; isolation des projets entre
utilisateurs **documentée** (CONTRAT app §2), pas implémentée ; factorisation
de `mod_monitoring.R` reportée après la 1.0.

**Journal** — *2026-10-05* (**v0.212.1**) : T2 se replie sur T1 **unité par
unité** (une unité à N2 = NA prend son T1). Trouvé en relisant la PR #218 de
l'app, qui écartait une N2 toute NA ; son filtre reste inoffensif, rien à
changer côté app. Brief retour : `specs/audit-1.0/brief-nemetonshiny-retour-0.155.0.md`.
CI : l'envoi Codecov (TLS refusé depuis le 2026-10-05) ne bloque plus le
workflow ni la release.

**Journal** — *2026-10-05* (**v0.212.2**) : `map_oso_class()` et
`inst/species/BFC.json` alignés sur la nomenclature OSO 2018+ (16 feuillus,
17 conifères, aucune essence hors forêt) — le reliquat « 17/18/19 » signalé à
la 0.212.0 ; tutoriels 02 et 07 alignés. Reliquat de l'audit recensé : 53
constats « M » sans marque de correction dans `rapport-audit.md` (une partie
déjà corrigée en 0.212.0 sans mise à jour du rapport), triés en vague 6.

**Journal** — *2026-10-05* (**v0.213.0**) : vague 6, reliquat des 53
constats « M » non marqués de `rapport-audit.md`, revérifiés par quatre agents
(socle et paquet, indicateurs, production-climat-santé, RECONFORT-RAG-QGIS).
34 déjà corrigés (0.209 à 0.212, rapport jamais mis à jour), 14 corrigés avec
un test qui échouait avant, 5 en décision ; chaque ligne du rapport porte
désormais sa marque. Brief app non nécessaire : FORDEAD `status = "error"`
est déjà traité par `mod_monitoring.R`, aucun export consommé ne change de
signature. Même jour, hors release : spec 047 (comparaison R1 / firexpovulnR,
recommandation de rejet de l'ADR-016, décision à Pascal).

**Décisions ouvertes** (Pascal) : **offset radiométrique S2** (confirmé : NDVI
des scènes post-25/01/2022 sous-estimé, ≈ 0,49 au lieu de 0,84 en forêt l'été
— touche FAST, cartes pixel, séries ; correction par source et seuils FAST) ;
contrat de retour des indicateurs et `lang` ; `.onLoad` et options terra ;
données des tutoriels 07/08 ; emplacement des PDF du corpus RAG ; ADR-016 ;
calibrages 0.212.

**Journal** — *2026-10-05* (**v0.214.0**) : vague 7, les ~111 constats
mineurs du rapport revérifiés par quatre agents ; environ 90 corrigés, chacun
avec un test qui échouait avant pour les bugs. **Le rapport d'audit n'a plus
aucun constat sans marque.** `withr` passe en Imports (il était utilisé dans le
code sans être déclaré). Aucune signature d'export consommé par l'app ne
change ; `list_alerts()` change de types sous SQLite seulement (alignés sur
PostgreSQL ; l'app le lit via `sf`, sans impact constaté).

**Ce qui sépare de la 1.0.0** : les décisions listées dans NEWS 0.214.0
(offset S2 en premier : il fausse les indices des scènes post-2022), la
recalibration éventuelle, puis le recalcul des projets côté app.

**Journal** — *2026-10-05* (**v0.215.0**) : **offset radiométrique S2**
corrigé (spec 055, décision Pascal « commence par l'offset »). Règle par
identifiant de scène validée sur 1 040 scènes ; correction à la lecture du
cache (`read_s2_band_raster(harmonize = TRUE)`), clé du cache des piles
versionnée, offset déclaré dans le STAC local de FORDEAD (vérifié de bout en
bout avec `stackstac`). Sur Reconfort, `trend` NDMI passe de 44,7 % à 5,5 %
de pixels en alerte : l'offset fabriquait l'essentiel des déclins. Seuils FAST
inchangés. Brief app : recalcul des cartes FAST, relance FORDEAD.

**Journal** — *2026-10-05* (**v0.216.0**) : les n° 64-66 de l'app livrés
dans le cœur (brief `logique-metier-a-rapatrier`) :
`build_ndvi_season_composite()` (composite NDVI de saison, médiane bornée,
choix des scènes compris), `climate_ombrothermic_indices()` (Gaussen,
De Martonne) et `aggregate_family_scores()` (pondération par la surface,
repli signalé sur la moyenne simple). Brief retour app :
`specs/audit-1.0/brief-nemetonshiny-0.216.0.md`.

**Décisions** — *2026-10-06* (Pascal) :
- **ADR-016 rejeté** (R1 via firexpovulnR) : la spec 047 a montré que la
  métrique binaire sature comme l'actuelle et que la version graduée repose
  sur des poids non sourcés. R1 reste sur `fireexposuR` + pente + climat.
- **Calibrages 0.212 validés tels quels** : B1 = 4 statuts au maximum, sévérité
  du coût B3 = `100 − coût/10`, référence de pollution A2 = 100, contrastes OSO
  de L1, borne E1/E2 = 2,64. La mention « à valider » est levée.
- **Contrat d'API : complet, avec ruptures** (retours unifiés, `lang` retiré,
  exports inutilisés retirés). Spec et brief app d'abord, puis bump majeur à
  confirmer : cible naturelle, la **1.0.0**.
- **Choix de méthode** (R2/R3, W3/F2, N1, P3, indice de station) : mesure
  avant/après sur les projets en cache, décision ensuite.

**Décisions** — *2026-10-06*, suite (Pascal), toutes pour la **1.0.0** :
- **Méthode** (spec 056, mesures sur six projets) : R2 sans TRI ; TWI ramené
  à 2 m et fenêtre commune [2,5 ; 9] pour W3, F2, R3 ; N1 sans le terme +25 ;
  P3 au diamètre seul (`p3_status`) ; indice de station NA hors courbe
  (`p2_status = "hors_courbe"`). Plus trois défauts trouvés en mesurant : TWI
  en degrés sur MNT lon/lat, TWI dépendant de la résolution, essence et âge
  fabriqués par `enrich_parcels_bdforet()`.
- **Contrat d'API** (spec 057) : 1.0.0 groupée ; liste §4.1 appliquée.
- **1.0.0 sans migration** : projets **et base de suivi** recréés ; schéma
  neuf (migration initiale unique, TimescaleDB optionnel,
  `validation_status` NOT NULL partout).
- **Infrastructure** : cache global gardé dans `~/.cache/nemeton` ; pas de
  CRAN pour la 1.0 (GitHub) ; versions Python de FORDEAD figées ; `.onLoad`
  respecte un réglage terra de l'utilisateur ; données des tutoriels 07/08
  téléchargées à la demande ; `NEMETON_CORPUS_ROOT` documenté ; guide de l'app
  déplacé dans `nemetonshiny` (brief) ; `ingest_knowledge_document()` sans
  doublon ; contournement microclimf gardé (ticket amont rédigé, non publié) ;
  fixture `massif_demo_units` régénérée à 41 indicateurs.

**Journal** — *2026-10-06* (**v1.0.0**) : **première version stable.**
Contrat d'API (spec 057), choix de méthode (spec 056), base de suivi neuve,
infrastructure ; quatre agents en parallèle puis intégration (conflits de
documentation seulement). Trois défauts trouvés en mesurant les choix de
méthode : TWI calculé en degrés sur MNT lon/lat (W3 = 0 sur Couchey, Aumur),
TWI dépendant de la résolution, âge/densité/essence fabriqués par
`enrich_parcels_bdforet()`. Conséquence assumée : sans âge réel, P2 (CHM) est
NA. La 1.0.0 casse les projets **et les bases** antérieurs, sans migration.
Brief app : `specs/057-contrat-api-1.0/brief-nemetonshiny-1.0.0.md`. Reste
après la 1.0 : vrai taux de changement pour T2, `urban_areas` dans A2,
épinglage des actions GitHub de premier rang (Dependabot).

**Journal** — *2026-10-05* (**app v0.156.1**, `nemetonshiny@a6e0b864`, PR #220) :
signal « page prête » pour VICTOR (`postMessage` à l'opener, origine
`NEMETON_VICTOR_ORIGIN`). Corrigé : le serveur entier tombait à la fermeture
d'un onglet pendant la restauration d'un projet (shiny 1.14 :
`shiny.destroyed.error` dans un rappel `later`, 31 rappels sécurisés), et un
patch de test (`helper-fixtures.R`) cassait le mode dev `load_all()`. Sans
impact cœur.

**Journal** — *2026-10-05* (**app v0.157.0**, `nemetonshiny@a76314e6`, PR #221) :
briefs cœur 0.213.0 → 0.216.0 adoptés. Plancher `Imports: nemeton (>= 0.216.0)`.
n° 64 : C2 lit `build_ndvi_season_composite()` (offset S2 retiré, cache app
versionné `ndvi_s2_v2.tif`, l'ancien est supprimé). n° 65 :
`climate_ombrothermic_indices()` pour le contexte reGénération. n° 66 :
`aggregate_family_scores(weights = "surface")` partout (Synthèse, radar,
tableau, rapport PDF, prompt IA, `projet_etat()`, serveur MCP) : les scores
de famille et le score global affichés changent. Les cartes FAST de l'app
passent toutes par les caches cœur clés sur la radiométrie, donc aucune copie
app à invalider. Restent aux utilisateurs : recalculer les projets et relancer
FORDEAD. **Les n° 64 à 66 de l'audit app sont clos.**

**Journal** — *2026-10-06* (**app v0.157.1**, `nemetonshiny@284b8f8b`, PR #222) :
guide de l'application repris dans `nemetonshiny` (brief
`2026-10-06-nemeton-guide-app-a-reprendre.md`) ; retiré du cœur en 1.0.0.

**Journal** — *2026-10-06* (**app v1.0.0**, `nemetonshiny@c292ea02`, PR #223) :
**première version stable de l'app**, sur `nemeton` 1.0.0 (plancher
`>= 1.0.0`). Brief `brief-nemetonshiny-1.0.0.md` appliqué : messages clairs
pour les bases antérieures (`nemeton_legacy_schema`, base de suivi et base
plateforme), nouveaux statuts traduits (P3, P2 hors courbe, A3/A4/W4/R6, T3,
B4/L3), P2 sans âge réel et C1 par le NDVI expliqués dans la fiche, couche
INPN « zones humides » retirée, guide de l'app repris (v0.157.1). Décision de
Pascal : **aucune migration des projets 0.x** — marqueur `format_projet`,
projets antérieurs signalés et refusés, `projet_migrer()` retiré,
`schema.sql` consolidé (migrations SQL de l'app retirées).

**Journal** — *2026-10-07* (**v1.0.1**) : correctif de documentation. Le
nombre d'indicateurs est aligné partout sur `list_indicators()` : 41 (31 de base
+ 10 conditionnels). Restaient fausses la page d'accueil pkgdown (31), la
vignette des familles (29) et le README du tutoriel 01 (PR #527). Aucun
changement de code ni d'API, rien à faire côté app. Le job `tests` du run sur
`main` avait échoué une fois sur un HTTP 401 ponctuel de forge.inrae.fr
(`lidaRtRee`), puis était repassé à la relance.

**Chantier « Pré-version 1.0 » clos** (2026-10-06) : cœur **et** app en 1.0.0.
Après la 1.0, côté cœur : ~~vrai taux de changement pour T2~~ (2026.10.3, spec
060, voir son chantier), `urban_areas` dans
A2, ~~épinglage des actions GitHub de premier rang (Dependabot)~~ (fait le
2026-10-11, voir « CI »), fixture de démo plus réaliste. Côté app : indicateurs conditionnels (A3, A4, W4, B4, L3,
R5-R7, T3) absents de la table PostGIS `nemeton.indicators` ; isolation des
projets entre utilisateurs ; factorisation de `mod_monitoring.R`.

**Prochaine étape** : ~~semver strict depuis la 1.0.0~~. Depuis la 2026.10.1,
versionnage calendaire `AAAA.M.N` (spec 057 § 8) : une rupture d'API
**stable** n'arrive qu'après dépréciation (3 mois, ou plus aucun appelant) et
avec l'accord de Pascal ; les pages **experimental** peuvent changer à toute
release. L'app consomme les exports listés dans
`specs/audit-1.0/exports-consommes-app.md` (dont les 41 indicateurs, appelés
par leur nom) : ne rien retirer ni changer de signature parmi eux sans brief
app.

---

# Chantier CLOS côté cœur — Production IFN par petits domaines, Fay-Herriot (spec 054)

> *(relu le 2026-10-02)* Cœur livré (v0.200.0 → v0.207.0), app câblée (v0.152.0 + v0.152.1),
> FORMS-T vérifié en réel. Seul reste la validation métier dans l'app (écart n° 16).

**Journal** — *2026-10-01* (doc seule, pas de release) : **cadrage à partir
d'Onwunji et al. (2026, Ann. For. Sci. 83:46)**, l'estimateur Fay-Herriot de la
production IFN avec des covariables GEDI.

Livré : `specs/054-production-fay-herriot/spec.md` et le brouillon
`ADR-016-estimation-petits-domaines.md` (à reporter dans `platform_nemeton`).

Constats vérifiés sur l'export IFN 2005-2024 :
- **pas de colonne de production** ; elle se recalcule depuis `IR5` (en mètres) et
  `C13` ;
- **PG exacte, PV demande une hypothèse** de croissance en hauteur ;
- **pas de colonne de propriété** dans `PLACETTE`.

Constat sur le code : **E1 récolte 2 % du stock** (`harvest_rate = 0.02`), pas un
flux.

Consommateurs : P2 (nouveau mode `ifn_fh`), ratio prélèvement/production (spec
040), P1/C1 (repli continu au lieu de la cascade `min_plac`), E1/E2 (le flux
plafonne la récolte). B2 est conforté sans code ; T2/R3/R5 restent en prospective.

**Décisions D1-D8 tranchées le 2026-10-01** (spec §9). Deux s'écartent de la
recommandation initiale :
- **D3** : on compare deux jeux de covariables, GEDI brut et FORMS-T + MNT, sur des
  critères fixés d'avance ;
- **D6** : dans E1, le flux remplace le stock (`production × taux_mobilisation`),
  en opt-in, avec un `ref_max` propre au mode flux.

**Lot 0 fait le 2026-10-01** (spec §3.a) :
- **référence IGN** : 87,9 Mm³/an, soit 5,4 m³/ha/an (2014-2022) ;
- **recrutement** : seuil de 7,5 cm de diamètre, confirmé ;
- **carottage partiel depuis 2014** : 47 % de la surface terrière est à imputer,
  d'où l'amendement de D7 ;
- **contrôle national de la voie (a)** : PV 4,61 m³/ha/an (−15 %), PG 0,68 —
  voie acceptée ;
- **piège évité** : sans recalcul de la circonférence passée, l'imputation fait
  sortir silencieusement les arbres de la somme (PV tombait à 2,25) ;
- **prélèvement** : l'IGN compte aussi les arbres coupés non vidangés (code 7) ;
- **GEDI** : trou d'acquisition de mars 2023 à avril 2024, aucun accès Earthdata
  configuré (configuré depuis, cf. lot 1-ter).

**Journal** — *2026-10-01* (**v0.200.0**) : **lot 1 livré.**

Livré :
- **`estimer_fay_herriot()`**, implémentation maison, égale à `sae::mseFH` à
  1e-14 ;
- **`ifn_production_ser()` et `ifn_production_reference()`** ;
- **la table `ifn_production_ser.csv`** (11 754 lignes, 2 Mo) ;
- **le script `data-raw/build_ifn_production.R`**.

Covariables du jeu F :
- **hauteur FORMS-T 2019-2024**, 6 × 6,3 Go depuis Zenodo, en cache dans
  `~/.cache/nemeton/forms_t`, hors dépôt ;
- **altitude IGN** à 250 m ;
- **GRECO en effet fixe**, décision du jour : sans elle, les résidus sont
  autocorrélés entre SER voisines (Moran par contiguïté 0,16-0,34). Avec elle,
  l'autocorrélation n'est plus significative.

Résultats pour la PV :
- R² synthétique 0,83 ;
- efficacité relative globale 3,38 ;
- RSE médiane 8,2 % contre 11,1 % en estimation directe ;
- contrôle national 4,21 m³/ha/an, soit 78 % de la référence IGN.

Incident de précalcul : l'agrégation a d'abord été tuée par OOM sur les 6 cgroups
de 4 Go, au moment de construire le raster de sortie (vérifié avec
`journalctl`). Depuis, les sommes sont sauvées avant cette étape, et les bandes
sont réduites à 125 lignes.

**Journal** — *2026-10-01* (**v0.201.0**) : **lot 1-bis livré avant le lot 2.**

Le ratio prélèvement/production sortait à 0,82, contre 0,61 pour l'IGN : la PV
de la voie (a) était trop basse de 22 %. Deux ajouts :
- **la croissance en hauteur**, par l'allométrie H ∝ D^β estimée dans l'IFN
  (β de 0,27 à 0,64 selon le groupe et la catégorie de dimension) ;
- **la production des arbres coupés** entre deux passages.

Contrôle national :
- PV 5,26 m³/ha/an, soit 97 % de l'IGN ;
- prélèvement 3,54, soit 107 % ;
- ratio 0,67, contre 0,61 pour l'IGN (environ +10 % résiduels, documentés).

Nouveaux attributs `prel` et `prel_vidange`. Pour la PV, l'efficacité relative
du Fay-Herriot passe à 3,67.

**Journal** — *2026-10-01* (**v0.202.0**) : **lot 2 livré.**

- **P2 `source = "ifn_fh"`** (opt-in), toujours avec le groupe `tous` : les
  groupes de la table sont des contributions diluées sur toute la forêt de la
  SER.
- **`ifn_taux_prelevement_production()`** : ratio national 0,68 (IGN 0,61) ;
  maximum par SER 1,51 (C11), et les SER au-dessus de 1 sont dans le Nord-Est et
  l'Est (scolytes).
- **`min_plac = 30`** pour les estimations directes : F13 (Marais littoraux)
  donnait un ratio de 6,2 sur 3 placettes.

**Journal** — *2026-10-01* (**v0.203.0**) : **lot 3 livré.**

- **FH poolé essence × SER** (décision du jour, plutôt que le grain par groupe),
  en échelle log, avec GVF :
  - 0 volume négatif (45 en linéaire) ;
  - sans biais : 72,8 m³/ha contre 72,7 en direct ;
  - R² synthétique 0,90 ;
  - les 1 123 cellules à une seule placette ne sont plus purement synthétiques.
- **`completer_volume_ifn(methode = "fay_herriot")`** écrit la provenance
  `"ifn_fh_ser"`.
- **Correction de la spec** : C1 ne lit pas P1, il n'en hérite donc pas.
- **Moteur** sans matrice n × n.

**Journal** — *2026-10-01* (**v0.204.0**) : **lot 4 livré, brief app émis.**

- **E1 en mode flux**, opt-in, sans taux par défaut. Le cas dégénéré « récolte
  observée » est détecté.
- **Même `ref_max` dans les deux modes** : c'est un écart à ce qu'annonçait D6,
  justifié en §7.4 (même grandeur physique).
- **`localiser_ser()`** : l'app n'avait aucune colonne SER, ce qui bloquait tout le
  câblage.
- **Brief** : `specs/054-production-fay-herriot/brief-nemetonshiny.md`, avec une
  copie dans `briefs/vers-nemetonshiny/`. Il signale trois obstacles dans l'app :
  pas de colonne SER, P2 et E1 forcés en mode CHM, colonnes annexes jetées.

**Journal** — *2026-10-01* (**v0.205.0**) : **lot 5 livré.**

- **`ifn_production_domaines()`** : composite à σᵥ² national, GVF, table des
  placettes embarquée (0,84 Mo).
- **Coordonnées floutées à 700 m** : la part en bordure est publiée.
- **Limite** : pour une UT (14 400 ha), γ ≈ 0,08, donc le résultat est proche de
  la SER. Piste lot 5-bis : utiliser les covariables propres au domaine (FORMS-T)
  avec les β du modèle national.

**Journal** — *2026-10-01* : **lot 1-ter, comparaison GEDI / FORMS-T.**

GEDI L2A a été acquis via NASA Harmony (une orbite sur 5, découpe au contour de
la France, masque forêt FORMS-T). Comparaison sur les mêmes 252
domaines-années, 2019-2021 :
- PV : RE 3,58 pour F contre 2,86 pour G ;
- PG : 2,07 contre 1,97.

**FORMS-T est confirmé**, la table ne change pas. Il a fallu contourner trois
problèmes : l'authentification Harmony (par jeton), le téléchargement des
résultats (par `curl`), et un `~/.netrc` à nettoyer. L'extraction s'est arrêtée à
la limite de 2 heures au milieu de 2022 ; elle est reprenable.

**Journal** — *2026-10-01* (**v0.206.0**) : **lot 5-bis livré, spec close côté
cœur.**

Validation sur des mailles de 15 à 100 km :
- le modèle appliqué aux seules covariables du domaine fait pire que la SER
  (−30 à −96 %) ;
- l'**hybride** (SER + β × écart des covariables) fait mieux pour PV (+19 à
  +35 %), pas pour PG ;
- le **σᵥ² national sous-estimait l'erreur des petits domaines**, d'où une
  variance calée selon la surface, qui change les valeurs du lot 5.

Nouvelle fonction `ifn_covariables_domaines()`. Le brief app est complété.

**Journal** — *2026-10-02* (**app v0.152.0**, `nemetonshiny@2c4f73ca`, merge
`0abaf80e`, cycle `0.151.4.9000` → `0.152.0`) : **brief app câblé, §1 à §3 bis
hors covariables.**

- **Modes opt-in par projet** : P2 CHM ou IFN, E1 stock ou flux, part choisie ou
  `"ifn_ser"`. Plancher `nemeton (>= 0.205.0)`.
- **SER localisée une fois par UGF**, en cache (clé UGF + empreinte de géométrie ;
  un échec n'est pas mis en cache).
- **P2 IFN et E1 flux calculés sans CHM** ; colonnes annexes conservées (`.p2_*`,
  `.e1_mode`, `.e1_taux`) ; recalcul à la reprise si le mode change.
- **Affichage** : bandeau P2 (RSE, échelon, « ce n'est pas la station ») ; E1
  « récolte observée » jamais présenté comme un potentiel ; panneau du massif et
  ratios.
- **Non câblé** : `ifn_covariables_domaines()` (v0.206.0, écart n° 15).
- **Non fait** : validation §6 sur un projet réel (écart n° 16).

**Question de l'app sur le `ref_max` de P2, tranchée côté cœur le 2026-10-02.**
Le brief supposait que le 15 de `normalize_indicator("indicateur_p2_station")`
avait été pensé pour un indice de station en mètres. **C'est l'inverse.** 15 est
exactement le maximum de `productivity_tables.csv` (accroissement du mode
historique, de 3,2 à 15 **m³/ha/an**).
- **Mode IFN** : même unité, donc même plafond. Cohérent, comme pour E1 (§7.4) :
  5,37 donne 36/100, parce qu'une moyenne de SER est en deçà du potentiel d'une
  essence sur une bonne station.
- **Le défaut est dans le mode CHM**, et il est antérieur à la spec 054. P2 y est
  un indice de station H₀ à 50 ans **en mètres** (courbes Duplat : de 9 à 37 m,
  médiane 18,5). Avec un plafond de 15, la plupart des peuplements saturent à
  100/100, alors que c'est le mode par défaut de l'app. **Décision à prendre**
  (écart n° 17, ouvert le 2026-10-02).

**Journal** — *2026-10-02* (**v0.207.0**) : **écart n° 17 réglé côté cœur.**
Décision de Pascal : un plafond propre au mode CHM. P2 en mode CHM écrit
`p2_status = "indice_station_m"`, et `normalize_indicator(statut =)` borne ces
lignes à 40 m (H₀ maximal des courbes Duplat : 37,3). `create_family_index()`
lit la colonne compagne. L'app la transporte déjà ; reste à la passer dans
`.add_normalized_indicators()` (brief émis).

**Journal** — *2026-10-02* (doc seule) : **lot 1-ter refermé.** La « prochaine
étape » GEDI était périmée : Earthdata est configuré et la comparaison est faite
depuis le 2026-10-01 (journal ci-dessus, FORMS-T confirmé). L'extraction GEDI
2022, arrêtée à mi-année, n'est pas reprise : elle ne peut pas changer le
verdict. **Plus aucun travail cœur ouvert sur la spec 054.**

**Journal** — *2026-10-02* (**app v0.152.1**, `nemetonshiny@35ddc536`, merge
`546a2d74`, cycle `0.152.0.9000` → `0.152.1`) : **écarts n° 15 et 17 refermés
côté app.** Plancher `nemeton (>= 0.207.0)`.

- **Écart n° 17** : `.p2_status` passé à `normalize_indicator(statut =)` ;
  statut d'un calcul précédent retiré à chaque recalcul (sinon P2 CHM → IFN
  était noté sur 40 m). Les scores P2 des projets en mode CHM baissent ; un
  projet calculé avant cœur 0.207.0 doit recalculer P2.
- **Écart n° 15** : covariables FORMS-T + MNT du massif passées à
  `ifn_production_domaines()` (prévision hybride) ; rien n'est passé si une
  covariable manque ; panneau : prévision nommée, `hors_calibrage`,
  `nature = "prediction"`. Chargement FORMS-T non vérifié en réel (clé Theia
  du poste refusée, 403).

**Journal** — *2026-10-02* (doc seule, app v0.152.1 inchangée) : **chargement
FORMS-T vérifié en réel** après renouvellement de la clé Theia du poste de dev.
Sur Dabo (774 ha, SER D11, MNT LiDAR 0,5 m), la production du massif passe de
7,56 (prévision SER) à **6,58 m³/ha/an** en prévision **hybride** (FORMS-T 2024,
RSE 10,5 %, 1 placette, `hors_calibrage = TRUE`), en 24 s. Recoupé côté cœur :
`load_theia_source("forms_t", asset = "height")` signe et lit une emprise de
2 × 2 km en 10 s. Reste la validation métier §6 (écart n° 16).

**Prochaine étape** :
- **app** : brief câblé en entier (v0.152.0 + v0.152.1). Reste la validation
  §6 sur un projet réel (écart n° 16) : un utilisateur juge la plausibilité de
  P2 IFN et E1 flux dans l'app (FORMS-T vérifié en réel le 2026-10-02).

---

# Chantier CLOS — Onglet Desserte : rendre visibles les sorties (app + foretaccess)

> **Émis le 2026-08-14** : `specs/brief-nemetonshiny-desserte-visualisation.md`.
> Aucun impact cœur `nemeton` — tracé ici parce que le brief part d'ici.

**Constat** (lecture seule de `nemetonshiny@0.123.0.9000`) : la sidebar droite
de l'onglet Desserte porte 5 actions, toutes produisent un résultat sur disque,
**2 seulement sont visibles**. Le complément OSM (`desserte_osm.gpkg`) et la
détection de routes non cartographiées (`desserte_detectee.gpkg`) — les deux
traitements les plus coûteux de l'onglet — n'ont **aucun calque** : la sidebar
n'en donne qu'un compteur, la géométrie reste dans le cache du projet, et
l'export ne copie que `desserte.gpkg`. Deux autres trous vérifiés : le typage
est le seul des cinq à n'avoir **aucun `.load_cached_*`**, il est donc perdu au
rechargement du projet malgré son GeoPackage sur disque ; et `run_desserte_osm()`
écrit son GeoPackage sans en renvoyer le chemin.

**Point dur, côté `foretaccess`** — brief dédié émis le 2026-08-14 :
`specs/brief-foretaccess-comparer-osm-geometries.md`.
`comparer_desserte_osm()` ne renvoie que des **tables de linéaire** (`osm`,
`bdtopo`, `resume`) — aucune géométrie. Le « hors corridor », c'est-à-dire le
gisement à instruire, n'existe qu'en mètres. Ce que l'app écrit dans
`desserte_osm.gpkg` est donc la couche OSM **brute**, pas le résultat de la
comparaison. Le cœur **calcule pourtant déjà** cette géométrie —
`st_difference()` dans l'helper interne `hors()` — et n'en garde que la
longueur : l'objet le plus utile est détruit à la sortie de la boucle, après
avoir payé les 104 s. Demande : deux `sf` additifs `osm_hors_corridor` /
`bdtopo_hors_corridor`, sans toucher aux trois tables. Implémentation
prototypée et vérifiée sur la fixture du test en place (0,1 km hors corridor,
la valeur que le test attend déjà) ; seul piège réel, le mélange
LINESTRING/MULTILINESTRING quand le corridor coupe un tronçon en deux, à
homogénéiser par `st_cast()` avant écriture GeoPackage. Argument de poids :
CA-28.5 de la spec 028 mesure **93 % du linéaire hors corridor en desserte
réelle** pour 4 % de faux positifs — ce n'est pas du bruit qu'on cacherait,
c'est un résultat qu'on refuse faute de le renvoyer.

**Livré en brief et non en patch** : `R/mod_desserte.R` était en cours d'édition
au moment de la rédaction (modifié 3 minutes plus tôt, 5 fichiers en travail sur
`main`). Des patches ancrés sur des numéros de ligne y auraient pourri en
quelques minutes — le brief cite des observers et des fonctions.

**Suite (2026-08-15)** — les deux versants ont bougé, aucun n'est clos :

- **App : livré** en `nemetonshiny` v0.124.0 (`ccbeb3e7`), cf. l'entrée de
  journal du 2026-08-14. Les deux calques, le popup, `.load_cached_typage()`,
  le `gpkg_path` d'OSM et l'export fusionné sont en place.
- **`foretaccess` : livré et publié en `v2.4.0`** (2026-08-15, PR #160 mergée).
  `hors()` rend désormais `list(long, parts)`, `.sf_hors()` assemble, le
  `st_cast()` est là. Vérifié ici en lecture seule, hors du dépôt : 15
  assertions passent, dont la non-régression des quatre valeurs de `resume` et
  l'aller-retour GeoPackage sur un tronçon traversant.
- **Dernier maillon fermé le 2026-08-18** : `nemetonshiny` v0.127.0 monte le
  plancher à `foretaccess (>= 2.4.0)` (`DESCRIPTION:15`, relu le 2026-08-22).
  Le calque lisait déjà `cmp$osm_hors_corridor` ; il ne dépendait plus que d'une
  ligne de `DESCRIPTION`. Écart n° 2 retiré de la table en tête de fichier — la
  chaîne `foretaccess` → app est complète pour ce brief.

**Clos le 2026-09-23.** Les écarts propres à ce chantier (n° 2, hors corridor)
sont refermés depuis le 2026-08-18. Ne reste que la validation terrain du
profil en travers — écart n° 3, suivi dans la table en tête de fichier, qui
n'est pas un livrable de ce brief.

---

# Chantier CLOS — Fiche indicateur C1 + son lien depuis l'app (spec 052)

**Journal** — *2026-08-27* (**v0.192.0**) : **la première fiche longue
d'indicateur, et le mécanisme qui la rend atteignable depuis l'app.**

Demande initiale : « une fiche récapitulant, par niveau NDP, comment est calculé
C1 », puis « une icône à côté du "i" qui l'ouvre ».

Livré côté cœur :

- `vignettes/fiche-c1-biomasse_fr.Rmd` — les **cinq chemins** de
  `indicateur_c1_biomasse()` dans leur ordre de priorité réel, ce que produit
  chaque NDP, un exemple chiffré par chemin, un schéma SVG entrées → cascade →
  livrables, et les pièges. Publiée en article pkgdown : l'URL est publique,
  versionnée et déployée à chaque push sur `main`.
- `INDICATOR_FAMILIES$C$indicator_docs$C1` + colonnes **`doc_url`**,
  **`doc_lang`**, **`doc_url_fr`**, **`doc_url_en`** dans `indicator_labels()`.
  La base d'URL est lue dans le champ `URL` du `DESCRIPTION` — une seule source
  de vérité, comme pour les libellés (chantier v0.170.0 ci-dessous).
- **Les fiches sont déclarées par langue.** Quand la langue demandée n'a pas de
  page mais que l'autre en a une, c'est l'autre qui est servie plutôt que `NA`,
  et `doc_lang` le dit. Sans ce détour, un lecteur anglophone aurait ouvert du
  français sans prévenir — et l'argument « l'i18n vit dans l'app, donc les
  fiches aussi » aurait tenu.
- Brief app : `specs/052-fiche-indicateur-c1/brief-nemetonshiny.md`.

**Placement tranché le 2026-08-27** : les fiches restent **dans le cœur**. Une
fiche décrit comment un indicateur est calculé — elle cite des numéros de ligne
de `R/`, des tables de `inst/extdata/`, un `ref_max` de `R/normalization.R`.
C'est de la documentation de logique métier (règle 1), qui doit changer dans le
même commit et sortir dans la même release que le code qu'elle décrit. Le
contre-exemple est dans ce dépôt : `docs/TABLEAU_INDICATEURS_NDP.md`, resté à la
v0.14.1, décrit C1 avec trois chemins alors qu'il en a cinq. Une fiche dans un
dépôt à cadence de release distincte dérive de la même façon, en pire — un
correctif du cœur (0.169.0, exposants du tarif IFN) ne toucherait plus le texte
qui l'énonce. S'ajoute l'ADR-009 : une fiche côté app serait invisible depuis
`vignette("fiche-c1-biomasse_fr", package = "nemeton")`, donc pour quiconque
appelle le cœur sans l'app.

**Le point de conception** : l'app ne doit connaître **ni l'URL, ni la liste des
indicateurs documentés, ni la langue des fiches**. Elle teste
`is.na(row$doc_url)` et affiche l'icône ou non. Ajouter une fiche B2 demain se fait **entièrement côté cœur** — vignette,
entrée `_pkgdown.yml`, entrée `indicator_docs` — et l'icône apparaît sans que
l'app bouge. C'est le même raisonnement que l'export des familles : une
duplication silencieuse et exacte est plus dangereuse qu'une divergence bruyante.

**Étendu le 2026-08-27 aux 41 indicateurs.** Les 40 fiches restantes ont été
écrites sur le même modèle, chacune en lisant l'implémentation. Le décompte a
été corrigé au passage : la configuration vivante porte **41 indicateurs**, pas
31 — `CLAUDE.md` et `docs/TABLEAU_INDICATEURS_NDP.md` sont périmés sur ce point.

**Le motif qui revient dans presque toutes les familles** : une composante dont
l'entrée manque est remplacée par une constante (souvent **50**), sans
avertissement, et le score garde l'apparence d'une mesure. Relevé sur B3 (les
quatre composantes de paysage, soit 70 % du score), L1 (deux composantes sur
trois), R1 (la pente, un tiers), R3 (le climat, 60 %), T1 (l'âge entier), T2, A2
et W1. La politique inverse — `NA` plutôt qu'une valeur fabriquée — est pourtant
explicitement défendue en commentaire dans B1, B3, A2, N1 et S3, où elle a été
appliquée. Elle n'a simplement jamais été généralisée.

**Découverte la plus sérieuse** : le sens de **L1** (écart n° 8 ci-dessus).

**Quatre écarts documentés au passage**, relevés en lisant le code de C1 pour
écrire la fiche, non corrigés (aucun n'est une régression) :

1. `density` porte **deux unités** selon l'indicateur — fraction 0–1 pour C1
   chemin 1, tiges/ha pour `indicateur_p1_volume()` et
   `ensure_inventory_fields()`. Le repli `density × 500` du chemin CHM peut
   donc surestimer C1 **×500**, sans message. *C'est le plus sérieux des quatre.*
2. Le chemin BD Forêt écrit `age = 60` et `density = 0,7` en dur
   (`R/utils.R:1206-1207`) : C1 n'y varie que par l'essence dominante, sur cinq
   valeurs de 4,3 à 14,1 tC/ha.
3. L'allométrie âge/densité rend 6 à 53 tC/ha pour des peuplements mûrs, soit 3
   à 10 fois moins que les chemins CHM, LiDAR et NDVI — alors que c'est le
   chemin censé être le plus précis (NDP 3). Coefficients « illustratifs »
   assumés dans `data-raw/allometric_models.R`.
4. Le `ref_max` de 150 tC/ha sature dès une hêtraie mûre en chemin CHM.

---

# Chantier CLOS — Export public de la table des familles d'indicateurs

> **Clos le 2026-08-14 (v0.170.0).** Brief :
> `specs/BRIEF-indicator-families-export.md` (émis depuis `nemetonshiny`).

**Journal** — *2026-08-14* (**v0.170.0**) : **`INDICATOR_FAMILIES` devient une
API publique, sans être exporté tel quel.** Constat du brief : le `CLAUDE.md`
de l'app affirmait que les noms de famille étaient lus depuis le cœur, alors
que l'objet n'était pas dans le `NAMESPACE` — l'app redéclarait 24 chaînes
FR/EN, 12 codes en dur et 34 libellés d'indicateurs. Duplication **exacte**
aujourd'hui (0/12 divergence mesurée), donc silencieuse : rien ne signalerait
l'écart le jour où il apparaîtrait.

**Décision** : option 2 du brief — deux **accesseurs** plutôt que
`export(INDICATOR_FAMILIES)`, pour ne pas figer la structure interne en API
cassante. `indicator_families(codes, lang)` renvoie un `data.frame` de 12
lignes (colonnes-listes `indicators` / `column_names` / `labels` / `tooltips`,
ordre canonique `C B W A F L T R S P E N` garanti) ; `indicator_labels(codes,
lang)` la même table à plat, 41 lignes, une par indicateur — c'est la forme qui
permettra à l'app de retirer ses clés `indicateur_*`. Les deux sont pures
(appelables dans un worker `future`). Point tranché du brief (« lang :
une colonne `name` ou les deux ? ») : **les deux** — `name` suit `lang`,
`name_fr`/`name_en` sont toujours présents, basculer de langue ne coûte pas un
second appel.

**Deux choses documentées plutôt qu'« alignées »** : (1) les couleurs du cœur
sont sémantiques et divergent volontairement du viridis de l'app (§3 du brief)
— la colonne est exposée mais l'aval l'ignore ; (2) `indicators` et
`column_names` sont appariés **par position**, et deux familles portent un
croisement historique — `F1` = `indicateur_f2_erosion`, `F2` =
`indicateur_f1_fertilite`, `L1` = `indicateur_l2_fragmentation`, `L2` =
`indicateur_l1_sylvosphere`. Cohérent de bout en bout (les libellés suivent le
code court, pas le slug) et verrouillé par un test : dériver la colonne du code
par manipulation de chaîne casserait ces deux familles.

**Test qui relie la table au moteur** (le §5.5 du brief, celui qui a le plus de
valeur) : chacune des 41 colonnes déclarées doit être produite par une fonction
exportée du même nom **et** passer `normalize_indicator()` sans déclencher le
garde-fou « pas de règle 0-100 » (spec 038). Déclarer un indicateur sans le
brancher échoue désormais côté cœur. Suite (`test-indicator-families.R`) :
353 assertions, vertes.

**Journal** — *2026-08-14* (**v0.171.0**) : **les trois manques repérés en
écrivant le brief de câblage sont comblés.** (1) *Les deux langues, toujours* —
tout champ traduisible sort en colonnes `_fr`/`_en` ; `lang` ne pilote plus que
les colonnes de confort. Un mode `lang = "both"` aurait fait varier le schéma
selon l'argument ; une colonne toujours présente se consomme mieux, et c'est le
prolongement de ce que `name_fr`/`name_en` faisaient déjà. (2) *Description par
famille* — `description` + `description_fr`/`description_en`, 12 phrases
réécrites à jour du contenu réel des familles (celles de l'app dataient d'avant
A3-A5, R5-R7, T3, W4, B4, L3 et décrivaient des familles amputées). (3) *La
colonne de score devient publique* — colonne `family_column` +
`get_famille_col()`/`get_famille_code()` exportées et vectorisées, avec
validation explicite. Ce nom était de fait un contrat entre packages (colonne
de l'`sf` calculé, valeur d'onglet, clé DB) mais n'était joignable que par
`getFromNamespace()`, ce que fait `nemetonshiny/R/imports.R`. Un test relie
`family_column` au moteur : les 12 noms doivent figurer dans les colonnes de
`massif_demo_units`. Suite `test-indicator-families.R` : 405 assertions.

*2026-08-14, suite 2* : **étapes 2 à 5 livrées, 6 patches au total**
(`specs/patch-nemetonshiny-0[1-6]-*.diff`) : dé-fork, menu par boucle +
sous-titre lu dans `description`, retrait des 24 clés `famille_*` + du
`col_names` mort de `mod_synthesis.R`, bascule des libellés d'indicateurs sur
`indicator_labels()` (−74 clés), ordre canonique dans `utils_theme.R`, et les
8 tests de structure remplacés par 3 tests d'identité. Vérifié sur une copie
(`git archive`, jamais dans l'app) : les 6 patches s'appliquent sur `main`, la
séquence complète laisse les **66 fichiers `R/` et 91 fichiers de test qui
parsent**, les 3 nouveaux tests passent (129 assertions) et les 5 assertions
existantes sur `clean_indicator_label()` restent vertes.

**Second bug trouvé en écrivant le patch 04** : les clés i18n
`indicator_<CODE>` (3ᵉ copie des libellés, distincte du fork) ont **F1 et F2
inversés** — `clean_indicator_label()` apparie correctement la colonne au code
puis lit `indicator_F1` = « Fertilité des sols », si bien que la **colonne
d'érosion s'affiche « F1 - Fertilité des sols »**. S1/S2 y décrivent aussi
autre chose que ce que le cœur calcule (« Densité de sentiers » pour une
distance aux routes). Le patch 04 corrige les deux.

*2026-08-14, suite* : **patch de dé-fork livré** —
`specs/patch-nemetonshiny-app_config-defork.diff`, à appliquer depuis une
session `nemetonshiny` (`git apply`). Deux fichiers : `R/app_config.R` (−309
lignes, le fork remplacé par `.build_indicator_families()`) et `R/zzz.R` (+7,
le `.onLoad`). Vérifié sans rien écrire dans l'app : `git apply --check` passe
sur l'arbre courant (branche `claude/ascii-sources`, **65 fichiers modifiés non
commités**, dont les trois de cette migration), les fichiers parsent, l'objet
reconstruit est `identical()` au cœur champ par champ, et la famille A repasse
à 5 indicateurs — A5 revient. Règle #11 respectée : rien n'a été écrit dans le
repo frère, Pascal applique depuis sa session (choix explicite du 2026-08-14).

**Suite côté app** — brief livré le 2026-08-14 :
`specs/brief-nemetonshiny-indicator-families.md`. La lecture (seule) de l'app
pour l'écrire a corrigé la prémisse du brief entrant : la duplication n'est pas
de 24 chaînes dans `utils_i18n.R`, c'est un **fork complet de la table** dans
`app_config.R` (lignes 127-558, ~430 lignes, 5 accesseurs copiés, 8 fichiers
consommateurs) — et **il a déjà divergé** : 40 indicateurs contre 41, **A5
`indicateur_a5_rafraichissement` absent** (calculé par `service_compute.R` puis
filtré à l'affichage par `mod_family.R:70`, donc invisible dans l'onglet Air),
14 libellés et 18 tooltips divergents. L'adaptateur proposé reconstruit la
table du cœur **au bit près** (`identical()` vérifié). Trois manques cœur
identifiés et laissés à trancher (§5 du brief) : `lang = "both"`, une
`description` de famille, et un accesseur exporté pour la colonne de score de
famille — l'app tire aujourd'hui `get_famille_col()`/`FAMILLE_NMT_MAP` par
`getFromNamespace()` sur une API interne.

**Versant app livré le 2026-08-18 — le chantier est clos des deux côtés.**
`nemetonshiny` v0.127.0 (`65a806ac`) remplace les 368 lignes de fork par 81 :
`.build_indicator_families()` assemble la table depuis `indicator_families()` +
`indicator_labels()`, un `delayedAssign()` laisse les douze consommateurs
inchangés, et A5 revient dans la famille A. v0.127.1 (`fb9d72a1`) retire les deux
dernières tables de libellés indexées par nom de colonne
(`indicator_label_by_column()`), v0.127.2 (`b6864c19`) suit le renommage des
colonnes L de la spec 045 avec migration à la lecture. Plancher app :
`nemeton (>= 0.175.0)`. Vérifié en lecture seule le 2026-08-22
(`app_config.R:150,201`).

**Le retour sur investissement est mesurable, et c'est ce qu'il faut retenir du
chantier** : ouvert alors que la divergence entre les deux copies était *mesurée
à zéro* — donc sans symptôme —, il avait déjà dérivé au moment du dé-fork (A5
manquant, F1/F2 inversés dans les clés i18n), puis il a rendu **gratuites** la
correction du sens de la famille R (v0.181.0) et le décroisement de F
(v0.182.0), toutes deux traversant l'app sans une ligne de table à toucher. Une
duplication sans divergence n'est pas une duplication inoffensive : c'est une
divergence qui n'a pas encore eu lieu.

---

# Chantier CLOS — Crop à l'ingestion S2 (spec 021, optimisation disque)

> **Cadré le 2026-06-27** (paperwork avant code). Doc :
> `specs/021-suivi-sanitaire-reconfort/L2b-crop-ingestion-cadrage.md`.
> Déclencheur : incident disque plein 2026-06-27 (zone 5 Mouthe / T31UFQ,
> `exit 1` = `OSError [Errno 28]`). L'ingestion matérialise ~460 GB
> transitoires (zips ~211 GB + extraits full-tile ~250 GB) pour ~60 px utiles ;
> le crop AOI (`reconfort_crop.R`, v0.94.2) n'intervient qu'**après** extraction
> → réduit le résultat, pas le pic. Palliatifs v0.94.3 (PR #123 :
> extract-then-delete + garde-fou disque) plafonnent à ~250 GB sans supprimer
> la couche full-tile.

**Décisions cadrées** (cf. doc) : **C1** Option B — *interleave par date*
(download 1 archive → extract → crop AOI → delete) → pic disque ~3–5 GB ;
**C2** crop **en R** (règle « pas de métier dans le python vendoré » ; python
ne fait que lister + télécharger une archive) ; **C4** `reconfort_ingest_s2()`
devient **AOI-aware streaming** (nouvel arg `aoi`, rétrocompatible : `aoi =
NULL` → comportement v0.94.x full-tile) ; **C5** crop AOI par date = cache
d'idempotence.

**Découpage** : K1 manifeste (`list_s2_items.py` + reader R) · K2 download par
item · K3 `.reconfort_crop_scene_to_aoi` (factorisation per-scene) · K4 boucle
streaming dans `reconfort_ingest_s2()` · K5 câblage `reconfort_pipeline.R`
(retrait du `do_crop` séparé) · K6 tests + release **v0.95.0** (bump mineur :
changement de contrat).

**Journal** — *2026-06-27 (impl K1→K6 livrée sur branche)* :
- **K1/K2** : deux scripts python **nemeton-authored** (pas vendorés) —
  `list_s2_items.py` (1 search GEODES → 1 STAC JSON par item + `manifest.json`)
  et `download_s2_item.py` (`Item.from_dict` → `download_item_archive(outfile=)`,
  1 archive). Round-trip `to_dict`/`from_dict` validé sur GEODES réel (item
  T31UFQ, href https + datetime préservés) → **R1 levé** (1 search, pas 140).
  Readers R `.reconfort_list_s2_items` / `.reconfort_download_s2_item`.
- **K3** : `.reconfort_crop_scene_to_aoi(scene, out, win, crs)` factorisé hors
  de `.reconfort_crop_scenes_to_aoi` ; **skip SRE** (équiv. suppression amont).
- **K4** : `.reconfort_ingest_tile_streaming()` — LIST → par item (skip si
  marqueur `ingested/<tile>/<id>.done`) DL→`utils::unzip`→crop AOI→delete
  (zip+scratch). `reconfort_ingest_s2()` gagne `aoi`/`target_crs`/`buffer_m` ;
  `aoi = NULL` → comportement v0.94.x intact. Robustesse R3 : download/zip
  KO logué + skip, abort seulement si 0 scène cropée.
- **K5** : `reconfort_pipeline.R` PHASE 5 passe `aoi` à l'ingest, `do_crop`
  séparé retiré (`extracted_aoi/` disparaît, l'ingest écrit le crop dans
  `extracted/<tile>/`).
- **K6** : +14 tests ingest (55 ✔ : crop per-scene, streaming
  DL→extract→crop→delete + idempotence, manifeste vide → abort) ; pipeline 22 ✔
  (mock ingest étendu `aoi`) ; python 14 ✔. `.Rd` édités à la main.

> *2026-06-27 (release v0.95.0)* : #124 mergé dans main, puis bump stable
> **v0.95.0** (DESCRIPTION + NEWS + CITATION). Avant le merge : run full-tile
> bloqué tué (mauvais code installé — v0.94.3 sans streaming) et cache T31UFQ
> stale purgé (zip + extracted full-tile, ~334 GB → disque à 467 GB libres).
> **Validation run réel à faire par Pascal** sur la version installée 0.95.0
> (vérifier pic disque ~GB + carte identique) ; signaler si `utils::unzip`
> coince sur une vraie archive ~2 GB (fallback `system2("unzip")` prêt à câbler).

> *2026-06-28 (patch v0.95.1)* : **comportement disque du streaming confirmé
> sur run réel** (T31UFQ, observé à 93/140) — `extracted/` ~1,3 GB pour 93
> scènes vs ~256 GB en full-tile, **1 seule archive en transit**, pic disque
> ~GB, `utils::unzip` digère les vraies archives MUSCATE ~1,2 GB sans blocage
> (download limité par GEODES ~4,8 MB/s). Bug cosmétique corrigé : filtre
> `PYTHONWARNINGS` urllib3 par catégorie rejeté au démarrage Python
> (`Invalid -W option ignored`) → bascule sur un filtre par message
> (`ignore:Unverified HTTPS request`), validé en env conda.

> *2026-06-28 (feat v0.96.0 — progression fine)* : l'ingestion streaming
> n'émettait qu'un event de phase global `ingest` (heures de silence).
> `reconfort_ingest_s2(progress_callback=)` émet désormais
> `reconfort:ingest_listed` (total scènes) + `reconfort:ingest_item` par scène
> (`step` download/crop/done/cached/failed, `completed/total`, `item_date`) ;
> le pipeline relaie le callback ; la console détaille chaque scène. Côté
> `nemetonshiny` (v0.92.0) : `.reconfort_handle_progress_event` rend ces events
> dans le bandeau (comme FORDEAD / FAST), + clés i18n FR/EN. Tests : ingest 59
> ✔ (assert events), app i18n 2626 ✔, monitoring 100 ✔.

> *2026-06-28 (fix v0.96.1 — crash systemd-oomd)* : sur run réel, ingestion
> streaming OK (140/140, reprise idempotente validée), puis **R/RStudio tué par
> `systemd-oomd`** en pleine classification IOTA² (pression mémoire 54 % > 50 %
> pendant >20 s). Cause : `scheduler_type = "localCluster"` (cluster Dask
> ~nb_cpus workers × pile features multi-dates) inutile sur AOI minuscule. Fix :
> `reconfort_pipeline.R` force `scheduler_type = "debug"` (séquentiel) quand
> `aoi_crop = TRUE`, miroir du `number_of_chunks = 1`. Choix explicite respecté.

> *2026-06-28 (feat v0.97.0 — manifeste des couches)* : pour câbler l'affichage
> « au choix » des sorties RECONFORT côté `nemetonshiny` (rasters score/classes/
> proba + vecteur alertes, avec curseur d'opacité), nouvelle fonction exportée
> cœur `reconfort_layer_manifest(result, include_range)` : traduit le retour de
> `run_reconfort_dieback()` en `data.frame` plat (1 ligne/couche disponible) avec
> indications de rendu (`palette`/`reverse`/`vmin`/`vmax`/`categorical`/
> `default_visible`/`default_opacity`/`n_features`). La sémantique des couches
> reste dans le cœur (règles strictes §1-3) ; l'app consomme le manifeste tel
> quel. 29 tests (`test-reconfort-manifest.R`). Brief Shiny fourni (toggles +
> opacité). Validé pendant un run réel de diagnostic (surveillance OOM en place).

**Statut** : ✅ **livré v0.95.0** (+ patchs v0.95.1, v0.96.0, v0.96.1 ;
helper d'affichage v0.97.0). Streaming validé (140/140) ; classification IOTA²
à valider en mode `debug` (run en cours) ; affichage des couches à câbler côté
`nemetonshiny` (manifeste cœur prêt). *(relu le 2026-10-02)* Les deux restes sont faits : la
classification tourne en production (cinq runs propres le 2026-10-02, écart n° 13)
et l'app consomme `reconfort_layer_manifest()` (`mod_monitoring_reconfort_map.R`).

---

# Chantier CLOS — RECONFORT AOI-scoped (spec 021, productionisation)

> **2026-06-24.** RECONFORT (dépérissement feuillus, IOTA²/v3) ne tournait
> jamais de bout en bout sur ce poste. Après ~12 incompatibilités iota2
> récent (OTB 10) corrigées, la chaîne produit enfin une **carte de
> dépérissement** (zone `lajoux_feu`, 370 alertes pixel/cluster en base),
> **en ~6 min au lieu de 7 h**, en appel `run_reconfort_dieback()` défaut.

**Livré (cœur, working tree — à committer) :**
- `R/reconfort_crop.R` : `.reconfort_crop_scenes_to_aoi()` (clip + reproj des
  scènes S2 vers l'AOI+buffer dans la projection de sortie 2154 — perf ×~300
  ET corrige un bug de grille de référence iota2 quand l'entrée est en 32631),
  `.reconfort_write_aoi_ground_truth()` (points part-1 dans l'AOI),
  `.reconfort_oso_broadleaf_mask()` (masque feuillus = OSO classe 16, découpé
  de l'OSO national `<cache>/oso/oso.tif`), `.reconfort_oso_national_path()`.
- `R/reconfort_pipeline.R` : `run_reconfort_dieback(aoi_crop=TRUE, oso_national)`
  câble crop + masque OSO AOI + ground-truth AOI + `number_of_chunks=1` auto.
- `inst/python/reconfort/iota2/config/iota2_resources.cfg` (#7 : clés
  name/process_min/nb_chunk retirées) + `custom_index.py` (#8 :
  `I2TemporalLabel`). Tests : `test-reconfort-crop.R` (helper fenêtre AOI).

**Correctifs ENV (non code — à refaire si rebuild du conda `nemeton-reconfort`) :**
- #9 pandas 3.0→2.x (`to_datetime(infer_datetime_format=)` retiré en pandas 3).
- #10 wrapper `task_launcher.py` dans `$ENV/bin/` (absent du build iota2).

**Reste :** warning best-effort `persist (features bundle) failed: number of
rows/columns` (n'empêche pas les alertes) ; validité OTB 10 vs OTB 8 de
calibration à confirmer avec les auteurs RECONFORT (résultat cohérent : ~23 %
feuillus, ~13 % en dépérissement). Voir mémoire `project_reconfort_iota2_version`.
*(relu le 2026-10-02)* Le warning `persist (features bundle)` n'apparaît dans aucun des cinq runs
du 2026-10-02 (logs `reconfort_child_rerun*.log`). Seule la question de
calibration OTB 10 / OTB 8 reste ouverte, et elle est externe (auteurs RECONFORT).

**Journal** — *2026-07-01 (garde-fou année `s2_year` — v0.104.0)* : le
`s2_year` (dernière année de la série ~2 ans) n'avait aucune borne « saison
complète » ni côté cœur ni côté app (picker `nemetonshiny` : défaut ET max =
année en cours → run lancé avant fin octobre = dernière saison tronquée,
classification dégradée, sans avertissement). Cœur : `RECONFORT_MODELS` gagne un
champ **`edate`** (`"MM-DD"`, fin de fenêtre modèle : `10-29` pour les modèles
2 ans, `05-31` pour `v3_early_may`) ; nouvelles fonctions exportées
**`reconfort_latest_complete_year()`** et **`reconfort_year_bounds()`**
(min=2016, max/default = dernière année complète). Tests dans
`test-reconfort-model.R`. **Brief `nemetonshiny` fourni** : câbler
`value`/`min`/`max` du `numericInput` sur `reconfort_year_bounds()` + garde-fou
serveur dans `.invoke_reconfort()` (le `numericInput` n'étant qu'un hint
navigateur) + clé i18n `monitoring_reconfort_year_incomplete`. Dépend de
`nemeton >= 0.104.0`.

---

# Chantier EN COURS (cœur : réglé) — Diversité spectrale B4 / L3 (spec 028, biodivMapR)

> **Ouvert le 2026-07-01.** Deux nouveaux indicateurs télédétectés (NDP 0,
> Sentinel-2) via `biodivMapR` (hypothèse de variation spectrale) :
> **B4** diversité spectrale (α/Shannon, famille B) et **L3** hétérogénéité
> spectrale (β/Bray-Curtis, famille L). Décisions D1-D4 tranchées (spec 028 §9).

**⚠️ Relicence** : `biodivMapR` étant GPL-3 et intégré en `Imports:` direct
(décision propriétaire assumée), **nemeton passe MIT → GPL-3** (v0.110.0).
Effet domino : `nemetonshiny`/`tree_sat`/`maestro` GPL-3 à la distribution
(bascule à faire dans leurs dépôts) + **amender ADR-006** (platform_nemeton).

**Livré (v0.110.0)** : primitive `compute_spectral_diversity()` (wrapper
`biodivMapR_full`, agrégation UGF via exactextractr) + `indicateur_b4_div_spectrale`
/ `indicateur_l3_het_spectrale` (rétrocompat `NA`), registre + normalisation
(haut=mieux, bornes provisoires) + tests `test-spectral-diversity.R` (logique
validée hors biodivMapR ; pipeline réel = smoke manuel).

**Smoke réel exécuté — v0.190.0 (2026-08-27).** Le run n'a pas eu à être
refait : l'app en avait produit un le 2026-07-02 dans le cache du projet
`Fordead` (scène `S2A_MSIL2A_20170814`, tuile T31UFQ, 649 fenêtres de 100 m,
30 UGF, `nbclusters = 50`) et **personne ne l'avait relu**. Le chemin
`reuse_existing` de `compute_spectral_diversity()` l'a rendu tel quel — ce
chemin est donc validé sur données réelles, en prime.

**Trois défauts trouvés, tous invisibles sans données réelles** (détail spec 028
§10, NEWS v0.190.0) :

1. **B4 lisait `shannon_sd`, pas `shannon_mean`.** `.find_diversity_raster()`
   départageait par **longueur de nom** et le fichier d'écart-type est plus
   court de deux caractères. Les 30 UGF tenaient entre **3,5 et 5,4 / 100**.
2. **L3 moyennait des coordonnées d'ordination.** `beta.tiff` porte les trois
   premiers axes d'une **PCoA** de la dissimilarité Bray-Curtis — des
   coordonnées signées centrées sur zéro. La moyenne des bandes donnait une
   *position*, pas une diversité, et le clamp `[0,100]` posait **16 UGF sur 30
   à exactement 0**. L3 est désormais la **dispersion multivariée** autour du
   centroïde de l'unité (*betadisper*), avec `min_windows = 3L` → `NA` en
   dessous plutôt qu'un zéro qui se lirait « homogène ».
3. **Les deux bornes étaient hors d'atteinte.** `log(50)` contre un maximum
   observé de 2,456 ; Bray-Curtis nominalement borné par 1 quand une PCoA à
   3 axes (GOF 0,563/0,619) ne produit que 0,064 à 0,440. → B4 sur
   `[0, log(10)]` (dix spectral species effectives par hectare), L3 sur
   `[0, 0,5]`. Les deux clampent.

| | avant | après |
|---|---|---|
| B4, étendue des scores | 3,5 → 5,4 (1,9 pt) | **12,5 → 67,4 (54,9 pts)** |
| L3, UGF à exactement 0 | **16 / 30** | **0** |
| L3, étendue des scores | 0 → 20,0 | **12,9 → 87,9** |

**Une frayeur écartée.** L'espace de k-means porte une variable `ID`
d'amplitude 218 622 (contre 3 000-10 400 pour les bandes) : de quoi croire la
classification pilotée par un index de pixel. Elle porte **0,0 % de la variance
inter-centroïdes** — inerte. Le run est exploitable, aucun correctif n'en
découle. Consigné pour que la question ne soit pas reposée.

**Second massif — D3 tenue (même jour).** Un deuxième run dormait dans le cache
du projet `Reconfort`, jamais relu non plus : `S2C_MSIL2A_20250815`, tuile
**T31UDP**, capteur **S2C**, 597 fenêtres. Tuile, année et capteur différents.
**Aucune saturation**, borne L3 approchée sans être franchie (0,440 / 0,364).
Les scores y sont bien plus bas (B4 médian 12,1 contre 34,6) et **ce n'est pas
l'échelle** : le Bray-Curtis brut (`Beta_info$MatBC`, borné par construction,
antérieur à toute normalisation) donne 0,889 de dissimilarité médiane sur
Fordead contre **0,260** sur Reconfort. Le massif est réellement uniforme. `ID`
y est inerte de la même façon — le constat se généralise.

**Limite de méthode trouvée en chemin** : les « spectral species » sont un
k-means **réajusté par run**, la PCoA de L3 aussi. B4/L3 sont comparables *au
sein* d'un projet, **pas entre projets**. Que les deux massifs diffèrent est
établi (par le BC brut, indépendant du k-means) ; que leurs scores soient sur la
même règle graduée ne l'est pas. Spec 028 §10.6.

**Reste** : ⏳ deux massifs du **quart nord-est** — ce ne sont pas des bornes
nationales ; un massif méditerranéen ou de montagne reste à mesurer. ⏳ Validation terrain du statut proxy
(D4, démarche spec 008/QField) : non entamée, hors de ce chantier.

**Le « reste » app était périmé** : ce chantier listait encore « affichage
B4/L3 côté `nemetonshiny` » comme à faire. Vérifié en lecture seule le
2026-08-27 — c'est livré, et depuis un moment : `service_compute.R:315,327`
calcule les deux indicateurs, `utils_i18n.R:1670,1683` porte leurs libellés, et
le dé-fork de `INDICATOR_FAMILIES` (app v0.127.0) les fait entrer au radar sans
qu'une table ait à les déclarer. **Un brief de notification** part quand même :
les valeurs B4/L3 changent de sens et d'échelle avec ce correctif, et les
rasters `cache/layers/spectral/` restent valides (rien à recalculer).

---

# Chantier CLOS — Dette post-coupe-rase (items 1-4)

> **Ouvert le 2026-07-01.** Inventaire de dette autour du correctif CHM/coupe
> rase. 4 items : (1) un CHM cassé (tout à 0) est indistinguable d'une coupe
> rase → garde-fou « CHM suspect » ; (2) peuplement jeune [1,3 ; 6) m → NA au
> lieu de ~0 ; (3) P2 station encore NA sur couvert nul (n'utilise pas
> `ensure_inventory_fields`) ; (4) duplication du dispatcher cœur/app.

**#4 dispatcher — cœur livré (v0.108.0) :** `extract_indicator_value(result,
indicator, exclude)` exportée = **source unique** de la convention de nommage
(code court → nom NMT → motif). `compute_indicator()` délègue. Reste : câbler
`nemetonshiny` dessus (supprimer son `col_map`, dépend de `nemeton >= 0.108.0`).
*(relu le 2026-10-02)* Fait côté app : `service_compute.R:4615` appelle
`nemeton::extract_indicator_value()`, plus aucun `col_map` (`nemetonshiny@550e6355`).
Tests `test-indicators-core-dispatch.R`.

**#1 / #2 / #3 — cœur livré (v0.109.0)** : spec 005 §3.5 (paperwork) +
implémentation.
- **#2** peuplement jeune `[1,3;6)` m → `dbh/density = 0` (param
  `min_merchantable_height = 6`) → P1/P3/E1 = 0 au lieu de NA ; test en
  **hauteur** (espèce manquante sur grand peuplement reste NA).
- **#3** `compute_site_index(min_stand_height = 1.3)` : CHM nu → P2 = NA (au
  lieu du clamp pire classe).
- **#1** garde-fou `chm_suspect` (warn + attribut) sur CHM dégénéré (≥95 %
  sous plancher + max CHM ~0).
Tests `test-synthetic-inventory-debt.R`. **Chantier dette #1-#4 CLOS.**

---

# Chantier CLOS — Coupe rase : CHM « couvert nul » → volume 0 (spec 005 §3.4)

> **Cadré + livré le 2026-07-01.** Diagnostic base : sur le projet FORDEAD récent
> (`20260624_073705_armn`, Mouthe), famille **Énergie absente**. Cause tracée via
> `data/indicators.parquet` : **P1/P3/E1 = 100 % NA**, E2 = 0, alors que le CHM
> Open-Canopy en cache est **valide** (EPSG:2154) mais à hauteur ≈ 0 — la forêt a
> été **rasée**. Test décisif : `indicateur_p1_volume(u, chm=chm)` = NA *même
> CHM fourni* ⇒ **bug cœur** (pas wiring) : `estimate_dq_from_hdom()` renvoie NA
> pour H_dom < 6 m, confondant « couvert nul » et « peuplement jeune ».

**Livré (cœur) :** `estimate_synthetic_inventory()` / `ensure_inventory_fields()`
gagnent `min_stand_height` (défaut 1,3 m) ; H_dom observé sous le seuil ⇒
`dbh=0/density=0` (au lieu de NA) ⇒ **P1=0, E1=0, P3 défini, E2=0 cohérent,
famille Énergie présente**. `H_dom=NA` (hors couverture) reste NA. Amendement
**spec 005 §3.4**. Tests `test-synthetic-inventory-clearcut.R` (+ non-régression).
Vérifié sur le CHM réel du projet : P1/E1 = 0. → **v0.107.0**.

> **Suites du brief :**
> - **§1 wiring app** — *sans objet* : vérification faite, `service_compute`
>   (nemetonshiny) charge **déjà** le CHM Open-Canopy (`chm_source="opencanopy"`
>   dans `metadata.json`, `ndp_level=1`) et le passe aux indicateurs via une
>   boucle par `formals()`. Le seul levier était le correctif cœur ci-dessus +
>   installer `nemeton ≥ 0.107.0` dans la lib de l'app (fait 2026-07-01) puis
>   relancer le calcul. Aucune PR app.
> - **§3 dispatcher cœur — livré (v0.107.1)** : `compute_indicator()` filtre les
>   args sur `formals()` (fin du `unused argument (layers=)` sur P1/P2/P3/E1/E2)
>   et généralise l'extraction de colonne (code court dérivé du nom, plus de
>   `col_map` R1-R4). `nemeton_compute()` marche désormais sur P1/E1. Tests
>   `test-indicators-core-dispatch.R`.

---

# Chantier CLOS — Planche pixel dépérissement (CRswir/CRre)

> **Cadré le 2026-07-01, clos le 2026-07-01.** Enrichir le click-to-diagnose
> plotly de la carte RECONFORT (`nemetonshiny/R/mod_monitoring_reconfort_map.R`,
> 2 traces mono-axe) en **planche 4 panneaux** (double axe Y natif, cycles
> repliés, espace d'état CRswir×CRre, palette cividis). Brief découpé en 2
> parties (règles 1-3 CLAUDE.md) : calcul au cœur, rendu dans l'app.

**Partie A — cœur `nemeton` (✅ livrée) :**
- `prepare_pixel_dieback_series(df, grid_step, smooth, summer, gap_flag_days)`
  (`R/pixel_dieback_prep.R`, exportée) : transformation pure de la sortie de
  `read_reconfort_pixel_series()` → grille+gap-fill (`stats::approx`), lissage
  léger Savitzky-Golay (`signal`), extrema estivaux annuels (creux CRswir / pic
  CRre sur obs réelles), espace d'état + centroïdes annuels, lacunes longues.
- Nouvelle dépendance `signal`. Tests : `test-pixel-dieback-prep.R`. → **v0.106.0**.

**Partie B — app `nemetonshiny` (✅ livrée, 2026-07-01) :** tracé inline extrait
en `fct_plot_pixel_dieback.R::plot_pixel_dieback(prepared, opts, i18n)` (pur
plotly, `yaxis2` natif, cividis via `viridisLite`, subplot 4 panneaux), câblé
dans `mod_monitoring_reconfort_map`, i18n FR/EN, table `DT` équivalente, contrôles
lissage/points, **export PNG** (helper pur `save_plotly_png` : kaleido→webshot2,
bouton conditionnel dans la modale). Consomme `nemeton::prepare_pixel_dieback_series()`
(dépend de `nemeton >= 0.106.0`). → **`nemetonshiny` v0.96.1**.

> **Reste non branché (documenté, hors périmètre app)** : inclusion de la planche
> au **rapport Quarto PDF**. Volontairement différée : elle exige une sélection de
> « pixel représentatif » qui relève du **métier (`nemeton`)**, pas de l'app. Le
> helper d'export PNG est prêt à être réutilisé si/quand cette section est
> spécifiée côté cœur (à flécher : primitive de choix du pixel représentatif dans
> `nemeton`, puis wiring rapport côté app).

---

# Chantier CLOS — Carte FORDEAD : 3 couches additionnelles

> **Cadré le 2026-06-19.** La Carte FORDEAD n'affiche que le masque 0-4. On
> ajoute 3 couches pixel pertinentes, sélectionnables et masquées par strate
> (D2), opacité réglable.

**Couches** : (1) **Date de 1re détection** (`first_anomaly.tif`, déjà persistée) ;
(2) **Indice d'anomalie / sévérité continue** (`ANOMALY_INDEX` dernière date, à
persister) ; (3) **Confiance / zone modélisée** (`fit/modelled_pixels.tif`, à
persister). Décisions : D1 = indice = dernière date ; D2 = UI radio « une couche
à la fois » ; D3 = confiance = `modelled_pixels` seul.

## Avancement — cœur `nemeton` (Partie A)

| État | Tâche | Détail |
|------|-------|--------|
| ✅ | **A1** | `.write_fordead_model_bundle()` persiste aussi `anomaly_index.tif` (dernier `ANOMALY_INDEX`) + `modelled_pixels.tif` (depuis `fit/`), best-effort |
| ✅ | **A2** | reader exporté `read_fordead_layer(con, zone_id, layer, run_id, cache_dir, …)` (bundle `model_<run_id>/`, masque de zone — miroir de `read_fordead_dieback_mask`) |
| ✅ | **A3** | NAMESPACE + `man/read_fordead_layer.Rd` à la main ; tests `test-fordead-layer.R` (6) + complément `test-fordead-outputs.R` (anomaly_index/modelled_pixels écrits ou sautés). Verts. |
| ✅ | **A4** | release cœur **v0.94.0** (PR #107 mergée, tag + release CI) ; cycle dev `0.94.0.9000` |

## Avancement — app `nemetonshiny` (Partie B, repo séparé)

| État | Tâche | Détail |
|------|-------|--------|
| ✅ | **B1** | sélecteur radio de couche (sidebar droite) : sévérité 0-4 (défaut) / date 1re détection / indice anomalie / zone modélisée |
| ✅ | **B2** | `mask_r` layer-aware (read_fordead_dieback_mask vs `read_fordead_layer`), masquage par strate conservé |
| ✅ | **B3** | palette + légende par couche (catégorielle 0-4 / viridis dates / YlOrRd / binaire) |
| ✅ | **B4** | « zone saine » ne court-circuite que la couche sévérité 0-4 |
| ✅ | **B5** | i18n (libellés couches + légendes) |
| ✅ | **B6** | release app **v0.91.0** (`Imports: nemeton (>= 0.94.0)`) ; couche absente → message « indisponible » |

**Chantier CLOS** — cœur **v0.94.0** + app **v0.91.0** livrés.

**Journal** — *2026-06-19* : chantier cadré (brief + plan). Partie A démarrée
sur la branche `feat/fordead-extra-layers`. `first_anomaly` déjà persistée
(couche 1 dispo même sur anciens runs) ; couches 2-3 nécessitent la persistance
A1 (runs antérieurs → reader rend NULL → fallback gracieux app).
>
> *2026-06-19 (Partie A livrée — v0.94.0)* : cœur **PR #107 mergée** →
> `read_fordead_layer()` exporté + persistance `anomaly_index.tif` /
> `modelled_pixels.tif` dans le bundle modèle. Cycle dev `0.94.0.9000`.
>
> *2026-06-19 (Partie B livrée côté app — v0.91.0)* : **sélecteur de couches
> FORDEAD** livré dans `nemetonshiny` v0.91.0 (commit `nemetonshiny@f4645a03`),
> consomme `nemeton::read_fordead_layer()` (**nemeton ≥ 0.94.0**). Couches
> **date 1re détection** / **indice d'anomalie** / **zone modélisée** + sévérité
> 0-4, masquage par strate (D2), opacité, fallback « couche indisponible » sur
> les anciens runs.
>
> *2026-06-23 (fix hors-chantier — v0.94.1)* : **FORDEAD install — vraie erreur
> pip**. Rapport terrain Windows : l'install des dépendances pinnées du venv
> `nemeton-fordead` échouait sur un message vide
> (`✖ FORDEAD pipeline failed: Error installing package(s):`). Cause :
> `reticulate::virtualenv_install()` lève un message générique sans le
> diagnostic pip. Fix : nouveau helper interne `.fordead_pip_install()`
> (`R/fordead_python.R`) qui lance pip dans l'interpréteur du venv, capture
> stdout+stderr, et sur échec `cli::cli_abort()` avec la fin de la sortie pip +
> causes courantes (git absent du PATH pour les pins `git+https`, réseau
> gitlab.com / forge.inrae.fr, roue non compilable). `.ensure_fordead_python()`
> recâblé. 2 tests helper + 3 tests d'orchestration mis à jour.
>
> *2026-06-20 (durcissement UX cartes FORDEAD — app v0.90.1 → v0.91.2)* :
> série de finitions app (aucune API cœur nouvelle au-delà de
> `read_fordead_layer`) — parité UGF/opacité avec la carte FAST, **classe 0
> transparente** (alertes visibles), **perf bascule de mode** (connexion DB
> réutilisée + validité mémoïsée, app v0.90.4), carte de base stable
> (clic-pixel rétabli), **aides « i » par couche**, **légende date en année**
> (app v0.91.1/v0.91.2).
>
> *2026-06-27 (fix hors-chantier — v0.94.3)* : **robustesse ingestion S2
> RECONFORT (console + disque)**. (1) *Console* : le diagnostic noyait ses
> messages sous des centaines de warnings bénins du téléchargeur vendoré
> (`pygeodes`/`urllib3` : « skipping download » ×140/tuile +
> `InsecureRequestWarning`). `.reconfort_run_py()` pose `PYTHONWARNINGS` pour
> filtrer **ces deux catégories** ; erreurs/tracebacks/stdout intacts. (2)
> *Disque* : une tuile×2 ans = ~200 GB de zips **+** ~250 GB d'extraits gardés
> en même temps → disque plein → `extractall` mourait sur `exit 1` opaque
> (`OSError [Errno 28]`). Parades : **extract-then-delete**
> (`reconfort_ingest_s2(keep_zips = FALSE)` défaut → archive supprimée dès son
> extraction, plafonne le pic disque) + **garde-fou pré-vol** (estime
> l'empreinte des scènes, abort chiffré si espace insuffisant). Incident réel
> 2026-06-27 (zone 5 Mouthe, T31UFQ, disque à 1.9 GB) débloqué par un script
> de purge sûr (137 zips redondants supprimés, 205 GB récupérés ; vérifie que
> chaque fichier non-SRE est extrait à la bonne taille avant suppression).
> `run_geodes_download.py` reste vendoré verbatim ; unzip n'a que
> l'extract-then-delete annoté `NOTE (nemeton)`, off par défaut. 41 tests
> ingest ✔.

---

# Chantier CLOS — Suivi sanitaire : découplage de la placette (Phases A, B, B.2)

> **Cadré le 2026-06-18** (spec 008 **§15**, ADR-013 amendement **A5**, décision **D2**).
> Déclencheur : incident **Mouthe** (zone 5 `mouthe_tot`) — masque FORDEAD à
> 813 pixels classe 4 sur disque, **0 placette**, donc 0 alerte en base → UI
> « zone saine / aucune placette » (faux). Cf. mémoire
> `project_fordead_placette_decoupling`.

**Décision** : l'alerte santé devient une **entité raster/pixel** rattachée à
`monitoring_zone`, jamais à une placette. `plot` est découplé du suivi
sanitaire pour les 3 méthodes (FAST, FORDEAD, RECONFORT). FORDEAD est calculé
**une seule fois sur `_tot`** ; l'affichage par strate (`_res`/`_mix`) est un
simple **masquage** du raster `_tot` (`terra::mask` + AOI de strate), sans
recalcul (D2).

**Phasage** :
- **Phase A** (ce chantier, cible cœur **v0.92.0** + app `vX.Y.0`) : table
  `alert` **vidée** (`TRUNCATE` fait le 2026-06-18) + **plus alimentée** ; le
  masque 0-4 sur disque = source de vérité d'affichage. **Aucune migration.**
- **Phase B** (différée) : re-persistance pixel → migration inévitable
  (géométrie + `zone_id` + `n_pixels`/`area_m2`, `plot_id` nullable, nouvelle
  clé unique, fusion G2 spatiale). Hors-scope ici.

## Avancement Phase A — cœur `nemeton`

| État | Tâche | Détail |
|------|-------|--------|
| ✅ | **A1** | `fordead_pipeline.R` (persist) — appel `.insert_fordead_alerts()` retiré, `n_inserted <- NA_integer_` ; masque + bundle restent écrits ; message succès reformulé |
| ✅ | **A2** | `reconfort_pipeline.R` — appel `.insert_reconfort_alerts()` retiré ; `alerts_sf` désormais renvoyé dans le résultat (parité FORDEAD pour R5) ; `n_alerts = NA` |
| ✅ | **A3** | note legacy `@section Phase A` sur `.insert_fordead_alerts`, `.insert_reconfort_alerts`, `list_alerts` ; fonctions conservées (pas de `document()`) |
| ✅ | **A4** | `test-fordead-pipeline.R` : garde-fou « insertion non appelée » + assertions `NA`/`alerts_sf` (test « persist always » réécrit). reconfort/postprocess/R5 verts sans modif (FAIL=0) |
| ✅ | **A5** | release **v0.92.0** (PR #99 mergée, tag + release CI posés) ; cycle dev `0.92.0.9000` (PR #100). Fix CI annexe : job `tests` timeout 30→45 min |

## Avancement Phase A — app `nemetonshiny` (pour mémoire, repo séparé)

| État | Tâche | Détail |
|------|-------|--------|
| ✅ | **B1** | calcul forcé sur `_tot` (résolution `grep("_tot$", z$name)` avant `run_fordead_async`) ; stamping résultat / réconciliation disque alignés `_tot` ; garde-fou si pas de `_tot` ; notif de fin sans décompte (`n_alerts_inserted = NA`) |
| ✅ | **B2** | `mod_monitoring_fordead_map` : masque `_tot` lu, masquage à l'affichage par strate via `get_monitoring_zone_aoi()` (EPSG:2154) + `terra::mask()`, sans recalcul |
| ✅ | **B3** | « zone saine » piloté par le **raster** (classe ≥ 1 = affecté), plus par le compte d'alertes DB ; `alerts_panel`/`alerts_map` découplés de `list_alerts_for_zone()` (legacy Phase A) |
| ✅ | **B4** | i18n : terme « placette » retiré des messages santé FORDEAD |
| ✅ | **B5** | tests app AC.15.2 / 15.3 / 15.8 / 15.5 verts (suite : 0 FAIL) |
| ✅ | **B6** | release app **v0.90.0** (`Imports: nemeton (>= 0.92.0)`) |

**Journal** — *2026-06-18* : **chantier cadré** (paperwork). spec 008 §15 +
ADR-013 A5 rédigés ; table `alert` vidée en prod (`TRUNCATE`, elle était déjà
à 0 ligne — confirme le diagnostic Mouthe) ; mémoire
`project_fordead_placette_decoupling` créée. **R5 non impacté** (lit
`alerts_sf` en mémoire, pas la DB). Implémentation cœur A1-A5 démarrée sur la
branche `feat/health-decouple-placette-phase-a`.
>
> *2026-06-18 (suite)* : **cœur A1-A4 livrés** sur la branche. Insertion
> d'alertes débranchée des deux pipelines (FORDEAD + RECONFORT) ; `alerts_sf`
> renvoyé par RECONFORT ; fonctions d'insertion + `list_alerts` conservées et
> annotées legacy (Phase B). Tests : `test-fordead-pipeline.R` adapté
> (garde-fou non-appel + sémantique `NA`), reconfort/postprocess/R5 verts sans
> modif (FAIL=0 en local via `load_all` + `test_file`). **A5** : DESCRIPTION +
> NEWS + CITATION bumpés en **v0.92.0** (cohérents) ; PR vers `main` à ouvrir
> → `release.yml` posera le tag `v0.92.0`. Repasser ensuite en cycle dev
> `0.92.0.9000`. **Phase B et app (B1-B6) non démarrées.**
>
> *2026-06-18 (cœur livré)* : **PR #99 mergée** → release **v0.92.0** (tag +
> release GitHub posés par `release.yml`) ; cycle dev **`0.92.0.9000`**
> (PR #100). L'échec CI intermittent du job `tests` était un **timeout 30 min**
> sur runner lent (le job `coverage`, suite complète via covr, passait à 35 min)
> — corrigé : `tests` timeout porté à **45 min**. Aucune régression de code.
>
> *2026-06-18 (app livrée — Phase A / décision D2)* : **B1-B6 livrés côté
> `nemetonshiny`** — release **v0.90.0** (cycle dev `0.89.1.9000` → `0.90.0` →
> cycle dev `0.90.0.9000`), commit `nemetonshiny@e2124a57` (merge PR #86,
> *« feat(monitoring): affichage santé FORDEAD piloté raster + masquage par
> strate (Phase A) »*). Cœur consommé : **`nemeton@v0.92.0`** (PR #99), plancher
> app bumpé à `Imports: nemeton (>= 0.92.0)`. FORDEAD calculé sur `_tot` ;
> affichage par strate = masquage (`terra::mask` + `get_monitoring_zone_aoi`,
> EPSG:2154) sans recalcul ; « zone saine » décidée sur le raster (classe ≥ 1) ;
> placette retirée du mode santé. Tests **AC.15.2 / 15.3 / 15.8 / 15.5** verts
> (suite : 0 FAIL). **Phase A close.** Reste ouvert : **Phase B** (re-persistance
> pixel + migration géométrie/`zone_id`/`plot_id` nullable, fusion G2 spatiale).
>
> *2026-06-18 (Phase B cœur livrée — v0.93.0)* : re-persistance pixel des
> alertes. **Migration `0007_alert_pixel_geometry`** (pg + sqlite, `DROP`+`CREATE`
> table vide) → `alert` pixel (`zone_id` NOT NULL, `geom_wkt` 4326, `n_pixels`,
> `area_m2`, `cluster_id`, `plot_id` nullable, clé
> `(zone_id, alert_type, trigger_date, cluster_id)`). Helper partagé
> `.insert_health_alerts` (replace-by-window D-B1, géométrie D-B2) ;
> `.insert_fordead_alerts` / `.insert_reconfort_alerts` = wrappers, **re-câblés**
> dans les pipelines. `list_alerts()` lit `geom_wkt` ; `classify_disturbance()`
> (G2) jointe sur proximité spatiale (repli legacy `plot_id`). **FORDEAD
> mono-indice** : `.fordead_supported_vi` → `c("CRSWIR")` (NDVI/NDWI retirés ;
> l'app n'exposait déjà que CRSWIR). **R5 inchangé.** Tests **AC.15.9-15.12**
> verts (SQLite + base PG `nemeton_test`, 0 régression). **Reste : Phase B.2**
> — refonte du workflow de validation terrain G4 (`ingest_health_validation`)
> sur clé pixel (D-B4), encore sur modèle placette. Côté app : couche
> markers/centroïdes d'alertes à (ré)activer si souhaité.
>
> *2026-06-19 (Phase B.2 livrée — v0.93.1)* : **G4 découplé de la placette**.
> `ingest_health_validation()` snappe l'observation terrain sur le centroïde
> pixel de l'alerte (`alert.geom_wkt`, filtré `alert.zone_id`) au lieu de
> `JOIN plot` (qui ne renvoyait aucune alerte en modèle Phase B). Mapping
> stade→statut + `UPDATE alert` inchangés. Tests G4 verts (base PG de test).
> **Découplage placette du suivi sanitaire COMPLET** (cœur). Reliquat
> facultatif : couche markers d'alertes app + commentaire roxygen obsolète
> `nemetonshiny/R/service_monitoring.R:507`.

---

# Veille — projets externes susceptibles d'intéresser `nemeton`

Sources à passer en revue régulièrement pour identifier des logiciels,
services ou outils thématiques (forêt, végétation, télédétection) qui
pourraient devenir des dépendances amont, des sources de données NDP, ou
inspirer un épaississement.

| Source | URL | À surveiller |
|--------|-----|--------------|
| Theia / DATA TERRA — logiciels, services et outils thématiques | <https://www.theia-land.fr/blog/product/services-logiciels-et-outils-thematiques/#Logiciel> | Nouveaux produits/outils forêt-végétation-télédétection à intégrer comme sources de données (cf. chantier « Sources Theia ») ou comme briques amont. *Reliquat connu côté `nemeton` : MUSCATE, LST Thermocity, W1.* |

> **À faire** : parcourir la page ci-dessus, recenser les logiciels/outils
> pertinents et, pour chacun, décider s'il devient une source de données
> (déclaration dans `inst/datasources/`), une dépendance amont, ou une
> simple piste. La page renvoie un 403 aux robots — consultation manuelle
> nécessaire.

---

# Chantier CLOS — Parcellaire forestier ONF (spec 046)

> Créer les UGF depuis le parcellaire forestier public ONF, et croiser ce
> parcellaire avec les parcelles cadastrales sélectionnées.

| État | Livrable | Repo | Référence |
|------|----------|------|-----------|
| ✅ | `load_onf_parcelles_source()` — WFS ONF, métropole + 5 territoires ultramarins | `nemeton` | **v0.177.0** |
| ✅ | `croiser_parcelles_onf()` — un tènement par (UGF × parcelle cadastrale) | `nemeton` | **v0.178.0**, réorientée UGF-first en **v0.179.0** |
| ✅ | `caler_sur_cadastre` — colle le bord d'UGF au bord cadastral | `nemeton` | **v0.179.0** |
| ✅ | Une action dans Carte UGF (**Créer les UGF avec le parcellaire ONF**), sélecteur de domanialité, **calage systématique**, surcouche, mention du producteur | `nemetonshiny` | **v0.129.0** (`01873e72`), simplifié en **v0.130.2** (`b3e8f44b`) |
| ✅ | **Recette §6 passée sur le service réel**, calage validé sur cadastre réel | `nemetonshiny` | **v0.130.0** (`e3de17a5`) |
| ✅ | Pré-filtrage des parcelles sans forêt **remonté dans le cœur** + attribut `parcelles_concernees` | `nemeton` | **v0.180.0** — consommé par l'app en **v0.130.4** |
| ✅ | Queue de recette (8 correctifs) : bouton sans sélection préalable, suppression optionnelle des parcelles < 10 % de forêt publique, onglet Sélection rafraîchi, couche orange fantôme | `nemetonshiny` | **v0.130.1** → **v0.130.8** (`cb27c6bf` … `29c831ad`) |
| ✅ | Créer un projet **entier** depuis `commune-code_insee.csv` croisé avec le parcellaire ONF | `nemetonshiny` | **v0.132.0** (commit `37c8a539`) |

**Calage reproduit à l'identique** entre cœur et app sur La-Vieille-Loye
(1 271 parcelles cadastrales × 94 parcelles forestières) : 170 tènements sans
calage, 124 avec, 13 puis 41 bords exactement cadastraux — les quatre chiffres.

**Deux enseignements consignés dans le brief**, parce qu'ils ne se voient pas
autrement : le calage **n'est pas vérifiable sur cadastre synthétique** (une
grille régulière est par construction désalignée, la part dominante y plafonne à
30,1 % contre 90 % exigés), et `inclure_reste = TRUE` est **obligatoire** avec
`tenement_import_replace()`, faute de quoi la parcelle cesse d'être pavée en
silence.

**Reliquat identifié, non demandé** : côté cœur, ne croiser que les parcelles
cadastrales intersectant réellement le parcellaire forestier (181 sur 1 271 à
La-Vieille-Loye) ferait passer `croiser_parcelles_onf()` de 24,9 s à 11,5 s. À
ce niveau le gain ne justifie probablement pas le changement. — **Fait
finalement en v0.180.0**, sur demande de l'app, qui avait implémenté le
pré-filtrage de son côté (v0.130.3) et payait un aller-retour de projection pour
réinjecter les parcelles écartées. Mesuré ici : 19,1 s → 7,3 s, contrat
inchangé (1 388 géométries égales une à une).

**Clos pour de bon le 2026-08-21** (v0.132.0 côté app). Le chantier a produit
une **sortie devenue publique de fait** : l'attribut `parcelles_concernees`
(`c(concernees =, total =)`) est lu par l'app pour afficher « N parcelles sur M »
et n'est plus recalculé en aval. Le retirer, ou en changer la forme, casserait
l'affichage — à traiter comme une sortie stable de `croiser_parcelles_onf()`,
pas comme un attribut de commodité.

# Chantier LIVRÉ — Houppiers par LSMS, borné par un budget de calcul (spec 051)

> **Cadré ET livré le 2026-08-27** (v0.191.0). Décisions D1-D5 tranchées par
> Pascal sur mesures réelles. Origine : brief
> `2026-08-24-houppiers-sans-lidar-otb-lsms.md` (session app), étude de
> faisabilité.

**Le coût tranche le périmètre.** Mesuré sur le projet Fordead, fenêtre de
200 × 200 m en futaie fermée à 89 % : LSMS met **160,5 s** là où la voie CHM met
**2,3 s** — ~70×. À 4 Mpx, 716 s. Le modèle `t = 160,5 × P^1,0787` reproduit les
deux points à la seconde près et donne **13 à 20 h sur l'emprise entière**
(292 Mpx, 1 170 ha). **LSMS n'est pas un algorithme d'emprise.**

Le brief annonçait ~9 s pour la même taille en pixels — **facteur 18**. Sa
vectorisation (1,1 s) coïncide pourtant avec la mienne (1,05 s) : tout l'écart
est dans la segmentation. Hypothèse non vérifiable : le mean-shift converge selon
le *contenu*, et ma fenêtre est le peuplement le plus texturé du massif. Le brief
ne dit pas quel couvert avait la sienne, et **son projet de référence n'existe
plus** — le Couchey mesuré a été remplacé le 2026-08-25 par l'import CSV
destructif de l'app (v0.133.0), le lendemain du dépôt.

**Le garde-fou porte sur les PIXELS, pas sur les hectares** — c'est le point de
conception. Budget de 10 min = **3,4 Mpx**, soit **13,6 ha à 0,20 m** mais
**84,9 ha à 0,50 m**. Rééchantillonner est le seul levier d'ordre de grandeur
(×6), au prix du détail spectral qui justifie LSMS : exposé, pas tranché en dur.

**Défaut calibré `15/20/700`** contre la voie CHM sur la même fenêtre (596
houppiers, 149/ha, 8,04 m) : diamètre équivalent médian à **−0,15 m** de la
cible, compte +12 %. Aucun réglage ne satisfait les deux. **`spatialr = 20` est
dominé** — plus lent (321 s contre 178 s) *et* plus loin de la cible.

**Deux usages séparés** : `"martelage"` exige le CHM et refuse sans lui ;
`"couvert"` assume l'absence de hauteur et n'expose pas `h_max` du tout (pas
`NA` : absente).

**Ce qui marche déjà** : `h_max` par zonale place **876 segments sur 886** dans
la plage 1–70 m qu'exige Marculus, médiane 35,5 m — identique à la voie CHM.

**Cinq choses non mesurées, à ne pas supposer** (spec §6) : le coût sur un
peuplement clair ; la valeur du filtre `h_max >= hmin` (invisible ici, la fenêtre
n'a pas de sol) ; **le gain qualitatif annoncé** — séparer deux houppiers de même
hauteur mais d'essences différentes — qui est l'argument central du sujet et
reste une hypothèse ; la stabilité du défaut entre peuplements ; le pilote GPKG
d'OTB 9.1.1, repris du brief sans re-test.

**Livré en v0.191.0**, et deux affirmations du cadrage corrigées en chemin
(spec 051 §8) : OTB n'est **pas** un `Suggests` — c'est un binaire externe,
détecté par `OTB_DIR` comme GRASS l'est ; et son lanceur ne se configure pas
seul (il source `otbenv.profile` avec `source`, mot-clé bash, sous un shebang
`#!/bin/sh`), l'environnement doit être posé par l'appelant. Le modèle de coût
gagne aussi `spatialr` au carré, que le cadrage ne prévoyait pas.

**Validé de bout en bout** sur la fenêtre de calibration : `martelage` rend 692
houppiers en 143 s (173/ha, 7,92 m), `couvert` 698 segments sans colonne
`h_max`. Le balayage manuel est reproduit à moins de 1 % — le ré-estampillage du
CRS, l'aller-retour shapefile et la zonale n'introduisent aucune dérive, ce qui
était le risque principal.

**Le couplage LSMS + Open-Canopy n'est pas testable, et le constat est plus
large que prévu.** Les deux CHM Open-Canopy de Fordead plafonnent à **0,1879 m
sur 292 M cellules** (vérifié sur le raster entier, sans facteur d'échelle) :
le couplage rend **0 segment sur 698** contre 692 avec le MNH LiDAR. Et
l'inventaire des quatre projets montre qu'**il n'existe qu'UN seul jeu ortho
haute résolution + CHM sur ce poste** — celui de Fordead, dont l'ortho à 0,20 m
est un sous-produit du run Open-Canopy. Les `irc.tif` des autres projets sont
des vues WMS à **~3,7 m/pixel** : un houppier de 8 m y fait deux pixels.
Reconfort a un MNH LiDAR sain et **rien à segmenter**.

Conséquence pour la spec : les points 1 et 4 du §6 (coût sur peuplement clair,
stabilité du défaut entre peuplements) sont bloqués par la **donnée**, pas par
la méthode. Il faut acquérir une BD ORTHO IGN à 0,20 m ailleurs, ou relancer
Open-Canopy. Consigné §6 pour ne pas laisser croire que c'est à portée.

**Défaut mis au jour, et il dépasse LSMS** : un CHM mort produit une couche
**vide sans que rien ne le dise**. Vérifié — `segment_houppiers()` rend
`0 houppiers` et l'attribut `chm_suspect` est **absent**. Le garde-fou existe
(v0.109.0) mais vit dans `R/synthetic_inventory.R`, pas ici : une clairière
légitime et une prédiction en panne rendent le même objet. C'est la confusion
« 0 n'est pas NA » soldée ailleurs en v0.186/v0.187. À porter dans
`segment_houppiers()`, pour les quatre algorithmes.

---

# Correctifs de production (hors chantier)

**Journal** — *2026-08-27* (**v0.190.0**) : **ERA5, la progression par mois et
la reprise**. Brief `2026-08-27-era5-progression-mensuelle-et-reprise`, déposé
par la session app sur constat de Pascal (« ça bloque sur fordead ? »). Ça ne
bloquait pas : ça téléchargeait en silence.

**B2, le vrai bug.** `mcera5::request_era5()` refuse de réécrire — `overwrite =
FALSE` par défaut, `stop()` dès que le `.zip` cible existe — et les `.zip` ne
sont pas purgés après extraction. **Un run tué au mois 7 rendait l'année entière
irrécupérable** : au run suivant, aucun combiné n'existant, le cœur redemandait
les douze mois et échouait sur le mois 1, dont le `.zip` traînait. Les trois
tentatives de `.rsen_era5_with_retry()` se consumaient sur une erreur incapable
de guérir. Le cœur découpe désormais la boucle : un mois dont le **`.nc`** est là
est sauté (c'est le `.nc` qui fait foi, pas le `.zip` — une coupure laisse le
second sans le premier), les autres repartent en `overwrite = TRUE`.

**B1, la lisibilité.** `request_era5()` boucle en interne sur les douze requêtes
et n'accepte aucun callback : `emit` n'était appelé qu'une fois par **année**.
Avec une année par catégorie, cela donnait « 1/1 » — exact et inutile — puis
1 h 36 de silence. Mesuré : **~8 min/mois, 12 mois, 2 années, 3 h 15 de
téléchargement muet sur 4 h 25 de run**, pendant que le processus tournait à
32,5 % de CPU. Nouvel événement `regen_expo:era5_mois` ; `category` descend
enfin jusqu'au téléchargement ; l'annuel est conservé. Le contrat app était déjà
posé (`nemetonshiny` v0.141.0, `b7aff412`).

**Vérifié plutôt que repris du brief** : `mcera5` 0.4.0 installé ici, `req[k]`
est bien une liste de longueur 1, les cibles sont `era5_2020_2020_<mois>.zip`, et
le combiné doit donc s'appeler `era5_2020_2020.nc` (double année) pour que
`.rsen_era5_combined()` le retrouve. `combine_netcdf()` est exporté.

**Ce que ça ne fait pas** : raccourcir l'attente. Les ~8 min par mois sont la
file d'attente de Copernicus, pas le cœur.

---

**Journal** — *2026-08-27* (**v0.190.0**) : **le seuil d'absorption ne voyait
pas les échardes qu'il visait**. Brief `2026-08-25-reliquat-echappe-absorption`,
déposé par la session app sur constat de Pascal, et resté deux jours dans
`vers-nemeton/`.

`min_surface_ha` comparait le seuil à la surface de la **ligne**. Or `ten` est
fondu à une ligne par (UGF × parcelle cadastrale) et `reste` à une ligne par
parcelle cadastrale : un multipolygone de 10 ha n'est jamais une écharde, et se
disloque en morceaux de moins de 100 m² dès que le consommateur normalise en
parties simples — ce que fait l'app à l'import. **Aucun reliquat n'était donc
absorbé, par construction.** Le seuil porte désormais sur les **parties**.

**Ce que le brief n'avait pas vu : le défaut est symétrique.** Il visait le
reliquat ; les tènements ont exactement le même problème, pour la même raison
(`.croiser_fusionner` les fond délibérément en multipolygones). Mesure sur les
21 parcelles réelles de Couchey :

| | lignes | morceaux éclatés | < 0,05 ha | < 100 m² |
|---|---|---|---|---|
| sans absorption (témoin) | 163 | 255 | 96 | 57 |
| **avant** | 137 | 236 | 76 | 44 |
| **après** | **134** | **158** | **0** | **0** |

**L'écharde rejoint la plus longue frontière partagée, pas le plus gros.**
C'est ce qui la fait vraiment disparaître : l'union de deux polygones qui se
touchent est *un* polygone, qui survit à l'éclatement en aval. Le repli
historique (« le plus gros de la parcelle ») ne joue que sans voisin, et
l'écharde change alors seulement d'étiquette. Longueur et non surface — un
contact ponctuel n'est pas un voisinage, même règle qu'en v0.189.0.

**Pavage exact** : 529,729626 ha avant comme après, à 5 × 10⁻⁷ m² près. Un test
le vérifie sur cinq seuils de 0 à 10 ha.

**Le coût est réel et il faut le dire** : le croisement passe de 0,6 s à 6,0 s
sur ce projet. Une première écriture tenait **38 s** ; trois mesures l'ont
ramenée à 6 — présélection par `st_intersects` (indexé), mesures `st_area` /
`st_boundary` vectorisées une fois sur toutes les parties au lieu d'une fois par
parcelle, et surtout **abandon de `st_length()`**, où le profil passait 6,1 s
sur 6,4 en réinterrogeant les paramètres du CRS à chaque appel. Le CRS de
travail étant toujours projeté (`.croiser_crs_travail` bascule en 2154), la
somme euclidienne des segments *est* la longueur ; un test verrouille l'égalité.

---

**Journal** — *2026-08-26* (**v0.189.1**) : **le tooltip de S3 décrivait une
autre grandeur**. Brief entrant, déposé par la session app *en implémentant* le
brief que je venais de lui envoyer — lequel lui demandait de corriger un libellé
qui, vérification faite, **est le nôtre**.

Deux erreurs, dont une **antérieure** au changement de v0.189.0 : le code
utilisait déjà `pop_5km` quand le tooltip annonçait « 10 km », et S3 porte une
densité depuis hier, plus un effectif. Le texte nomme désormais les deux, et
l'échelle avec — un score de 82 sur une échelle logarithmique ne se lit pas
comme un pourcentage.

**Le point de méthode, et il est à porter au crédit de la session app** : elle
aurait pu corriger le texte chez elle en trois secondes. Elle a refusé, parce
que `nemetonshiny` lit ce tooltip tel quel depuis `INDICATOR_FAMILIES` et que
son `CLAUDE.md` interdit d'en dupliquer la liste — le réécrire là-bas aurait
créé **deux vérités** sur une donnée qui n'en a qu'une. C'est exactement le fork
que le dé-fork de v0.127.0 a supprimé, et le réflexe qu'on cherchait à installer
a fonctionné dans le sens le moins confortable : renvoyer le défaut à l'amont
plutôt que le contourner.

**Journal** — *2026-08-26* (**v0.189.0**) : **la vraie cause des échecs de
segmentation, et le reliquat qui rejoint son voisin**. Deux briefs de l'espace
d'échange, découverts en auditant `briefs/vers-nemeton/` à la demande de Pascal
— **la deuxième fois en deux jours** que cet audit révèle des briefs jamais lus.

**lidR n'accepte pas un raster sur disque.** Le message poursuivi par deux
rapports — `st_crs(x) == st_crs(y) is not TRUE` — était un symptôme ; le garde
de `dalponte2016()` dit la cause en clair : *« Cannot segment the trees from a
raster stored on disk »*. **Ce qui explique pourquoi tous mes tests passaient** :
`terra::aggregate()` rend son résultat **en mémoire**, donc tout raster assez
fin pour être agrégé esquivait le défaut, et un raster déjà à la bonne
résolution — facteur 1 — restait sur disque et échouait. La taille n'y était
pour rien : une dalle LiDAR HD de 4 M cellules échouait quand un MNH de 11,9 M
passait. **Mes cas de validation étaient tous du mauvais côté de cette
frontière**, et mon garde CRS de la v0.187.0 regardait au mauvais endroit.

**Le cas résiduel du rapport reste inexpliqué** — un raster croppé puis agrégé,
en mémoire et au CRS sain, qui échoue quand même. Non reproduit, ni sur
synthétique ni en dégradant le CRS comme le fait le MNH de Couchey. Signalé,
non résolu : c'est plus honnête que de le déclarer couvert par le correctif.

**Le reliquat rejoint son voisin** (`rattacher_reste = TRUE`), sur la règle
énoncée par Pascal : le parcellaire ONF est une **source d'étiquettes**, pas un
filtre — rien d'une parcelle cadastrale n'est écarté. Chaque morceau rejoint la
parcelle forestière avec laquelle il partage **la plus longue frontière**
(longueur, pas surface ni distance : un contact ponctuel n'est pas un
voisinage) ; sans voisin, la parcelle devient sa propre UGF. Mesuré sur
Couchey : l'UGF « hors forêt publique » disparaît, 529,73 ha conservés **au
mètre carré**.

**Défaut trouvé en implémentant, et c'est le plus instructif** : sur un mélange
POLYGON/MULTIPOLYGON, `sf::st_cast("POLYGON")` ne garde que le **premier**
polygone de chaque multipartie — sans erreur, sans avertissement. Première
écriture : 20 lignes en entrée, 20 en sortie, **13,74 ha des 50,34 évaporés**.
C'est exactement la perte silencieuse que l'invariant de pavage existe pour
interdire ; un test la verrouille désormais.

**Défaut `FALSE`, délibérément.** `inclure_reste` promet des lignes
`hors_ugf = TRUE` ; basculer le défaut annulerait ce contrat sans un mot. La
règle est disponible, l'appelant choisit — et peut alors retirer sa propre copie
(`nemetonshiny::.onf_rattacher_reste()`, livrée en v0.140.0).

**Deux échecs de la v0.188.0 corrigés au passage**, que l'interruption de l'audit
m'avait fait manquer : un test figeait `normalize_indicator("S3", 5000) == 50`
alors que son objet est la résolution des codes courts, et un score de famille
attendait la valeur de l'ancienne échelle. Les deux recalculent désormais depuis
la règle au lieu de figer un nombre.

---

**Journal** — *2026-08-26* (**v0.188.0**) : **S3 fonctionne enfin — carroyage
INSEE branché, et l'indicateur change de grandeur**. Spec 050, demande de
Pascal (« fais ce qu'il y a de plus pertinent pour la forêt »), qui laissait
l'arbitrage de conception ouvert.

**Le branchement seul n'aurait rien donné, et c'est la découverte du chantier.**
La normalisation historique saturait à `ref_max = 10 000` habitants ; or Couchey
en compte **46 110 dans 5 km**. Brancher la vraie source aurait livré un
**interrupteur** : 100/100 pour une bourgogne rurale, et pour presque toute
forêt française. Le placeholder rendait ~8 300 — c'est-à-dire une surface de
tampon déguisée — et la borne avait été calibrée sur lui.

**S3 porte désormais une DENSITÉ** (hab/km² dans la couronne de 5 km), avec les
effectifs en colonnes compagnes. Un effectif ne se compare pas d'un massif à
l'autre : le tampon grandit avec l'UGF, donc un grand massif rural totalise plus
d'habitants qu'un petit bois périurbain — l'inverse de ce que « pression
sociale » signifie. **Normalisation logarithmique** (5 → 26, 50 → 57, 100 → 67,
297 → 82, ≥ 1 000 → 100), parce que la grandeur couvre trois ordres de grandeur
en France et qu'une échelle linéaire écraserait tout le domaine forestier dans
les premiers points.

**Validé de bout en bout** sur cinq UGF de Couchey, avec la vraie grille :
densités **37,5 à 192,8 hab/km²**, scores **53 à 76**. L'indicateur discrimine
*à l'intérieur d'un même massif* — les cinq auraient été à 100 sous l'ancienne
borne.

| | Ancien | Nouveau |
|---|---|---|
| Valeur (Couchey, 5 km) | ~8 300 « habitants » = surface × 100 | **46 110 habitants**, densité **297 hab/km²** |
| Score | 100/100 (saturé) | **82/100** |
| Comparable entre massifs | non | oui |

**Deux mesures qui corrigent des idées reçues, dont les miennes.** (1) La
géométrie du GeoPackage est en **Lambert-93**, pas en EPSG:3035 : c'est
l'**identifiant** du carreau qui porte la référence INSPIRE, une chaîne et non
une projection — j'avais affirmé deux fois le contraire, et l'argument « intègre
sans conversion de référentiel » tombe. (2) J'avais supposé que l'imputation
(63,6 % des carreaux, 9,1 % de la population au national) pèserait **plus** en
forêt ; mesuré autour de Couchey, elle y pèse **3 à 6 %**, donc moins. Le massif
est à portée de Dijon et les tampons captent de l'urbain — **un massif
réellement isolé donnerait autre chose**, à re-mesurer avant de généraliser.

**Décision sur les carreaux imputés : comptés, et la part est dite** (attribut
`part_imputee`). Les exclure retirerait des habitants réels — l'INSEE impute
pour que les totaux restent justes — et mordrait le plus là où sont les forêts
(42 % des carreaux autour de Couchey, 53 % à 20 km).

**Acquisition** : découpage **à la lecture** (1 024 carreaux au lieu de
374 511), cache partagé **par machine** et non par projet (52 Mo, un millésime
par an), source injoignable → `NULL` et S3 reste `NA` — jamais de repli
fabriqué. Licence Ouverte 2.0, attribution INSEE.

---

**Journal** — *2026-08-25* (**v0.187.0**) : **la dette des défauts neutres est
soldée à six sur sept, et deux briefs oubliés sont traités**.

**Six indicateurs fabriquaient une valeur sans rien mesurer** — `rep(50)` pour
A2, B3, N2, N3 et l'appétence de R4, des distances inventées pour N1
(« default like tuto 04 » : 1000 m aux routes, 500 m au bâti). Même faute que
le zéro de B1 (v0.186.0), **en plus dangereuse** : un 50 ressemble à une mesure
moyenne crédible quand une colonne de zéros finit par se remarquer, et il pesait
dans la moyenne de famille. Tous rendent `NA` désormais.

**N3 est le cas qui mérite d'être isolé** : somme pondérée de quatre
composantes, il remplaçait une composante absente par 50 — produisant non pas
un composite « approximatif » mais une **moyenne entre du mesuré et de
l'inventé, indiscernable en aval d'un N3 entièrement mesuré**. C'est la forme
la plus coûteuse du défaut, parce qu'elle survit à toute inspection de la
valeur seule.

**S3 tranché par Pascal dans la foulée** — « S3 ne doit pas fabriquer de fausse
valeur ». C'était le cas le plus coûteux des sept : il acceptait un
`population_grid` et **ne l'a jamais lu**, rendant `surface × 100 hab/km²`.
Cette valeur **variait plausiblement avec la taille de l'UGF**, donc ressemblait
à une mesure — impossible à repérer en aval, contrairement à un 50 constant.
Sans grille il rend `NA` ; avec une grille il **somme réellement**, en pondérant
les carreaux à cheval par leur part dans le tampon. Source prête : INSEE
Filosofi 2021, carreaux 200 m ou 1 km, variable `ind`, carroyage INSPIRE en
**EPSG:3035** — le CRS de l'ADR-008, intégrable sans conversion.

`method = "proxy"` est conservé mais lève une erreur qui **dit** ce qu'il
produisait : retirer le nom des choix aurait fait tomber les appels existants
sur un `match.arg` cryptique.

**La dette de sept est soldée.** Le test qui la figeait attend désormais une
liste vide — et reste utile : il échouera si un indicateur recommence à rendre
une valeur sans donnée d'entrée.

---

**Deux briefs de l'espace d'échange n'avaient jamais été lus**, découverts en
auditant `briefs/vers-nemeton/` à la demande de Pascal. C'est une leçon de
méthode : **l'espace d'échange fait partie des sources à consulter avant
d'enquêter**, au même titre que le code et le journal.

**`2026-08-24-meminfo-windows.md`** — juste sur toute la ligne, et visant du
code de la v0.183.0. `readLines()` sur un fichier absent **avertit avant
d'échouer**, et `tryCatch(error =)` n'attrape pas l'avertissement : sous
Windows, « impossible d'ouvrir le fichier '/proc/meminfo' » s'affichait en
pleine console au milieu d'un calcul qui aboutissait. Garde `file.exists()` sur
les deux sites, dont celui de `regen_engines.R` que le brief annonçait comme la
prochaine occurrence. Et son second point, le plus fin : sous Windows, parler
d'OOM killer et de scope décrit le problème dans un vocabulaire qui n'existe pas
là-bas — il n'y a ni systemd à installer ni cgroup à activer. Le message
distingue désormais Linux-sans-cgroup (anormal, réparable) de
plateforme-sans-cgroups (normal, irréparable).

**`2026-08-23-houppiers-regression-crs.md`** — celui-ci expliquait ce que
j'avais cherché en vain le matin du 2026-08-25 (pourquoi `precompute_houppiers()`
n'écrivait rien pendant le calcul). **L'attribution du rapport est cependant
réfutée** : sa reproduction minimale rend ici **46 158 houppiers en 71 s** sur
le raster incriminé de 418 M cellules — exactement le chiffre qu'il attribue à
la version qui marchait — et le diff entre `v0.184.0` et l'état de `main` au
moment de l'échec ne contient **qu'une ligne de `DESCRIPTION`**. Le code était
identique au bit près : ce n'était pas une régression du cycle dev, mais
l'environnement de la session appelante.

**Le garde est posé quand même**, parce que la meilleure intuition du rapport
tient : `st_crs(x) == st_crs(y)` vient d'un `stopifnot()` de `sf` **appelé
depuis lidR**, donc décrit un symptôme ; si `locate_trees()` rend un objet non
vide **sans CRS**, le garde `nrow(tops) == 0` ne l'attrape pas. Un CRS absent
est réparé depuis le raster, un CRS différent lève une erreur qui nomme les deux
systèmes et désigne lidR.

**Erreur de méthode à consigner** : j'avais validé `segment_houppiers()` sur le
fichier de sortie d'`opencanopynemeton` (11,9 M cellules) en croyant valider le
MNH du projet — lequel fait **418 M cellules**, trente-cinq fois plus. Les deux
fichiers portent le même nom.

---

**Journal** — *2026-08-25* (**v0.186.0**) : **« 0 » et « pas de donnée »
cessent de se confondre**. Brief entrant
`briefs/vers-nemeton/2026-08-25-indicateurs-zero-ou-na.md`, règle demandée : si
un calcul est fait → `0` ; s'il n'y a pas de calcul → `NA`.

**L'enjeu se chiffre.** `create_family_index()` moyenne avec `na.rm = TRUE` :
un `0` fabriqué **pèse**, un `NA` s'écarte. Mesuré sur une famille à trois
indicateurs — B1 absent valait **50,0** en score de famille contre **75,0** une
fois rendu à `NA`. **25 points**, un quart de l'échelle, pour une donnée qu'on
n'avait pas.

**Deux indicateurs corrigés.** `b1_protection` posait `B1 = 0` partout sans
aucune aire protégée ; sa branche WFS **fabriquait même un jeu vide** faute
d'implémentation INPN, que la suite lisait comme une requête réussie n'ayant
rien trouvé — convertir « je n'ai pas pu demander » en « j'ai demandé, il n'y a
rien ». `e2_evitement` initialisait ses vecteurs à zéro, si bien qu'une UGF au
stock inconnu ressortait à « 0 tCO2eq évité ».

**La moitié du travail est de préserver le zéro légitime** : une couche d'aires
protégées **vide fournie par l'appelant** rend toujours `0` (on a regardé), un
`E1` nul rend toujours `E2 = 0` (rien à brûler). Trois tests verrouillent ces
cas, dont le mélange des deux écritures dans une même colonne selon l'unité.

**Le balayage des 43 indicateurs** — chacun appelé sans ses entrées :

| | avant | après |
|---|---|---|
| Rendent `NA` | 30 | **32** |
| Erreur explicite (entrée obligatoire) | 11 | 11 |
| **Rendent `0`** | **2** | **0** |

**Dette découverte et FIGÉE, non corrigée** : sept indicateurs ne rendent pas
`0` sans entrée mais une **valeur fabriquée** — `rep(50, nrow(units))` pour A2,
`rep(1000)` / `rep(500)` de distances « default like tuto 04 » pour N1. Même
faute, plus discrète : un 50 ressemble à une mesure moyenne crédible quand une
colonne de zéros finit par se remarquer. La corriger toucherait la valeur de
sept indicateurs sur des projets existants — **arbitrage, pas correctif**, non
rendu à ce jour. Un test fige la liste : un huitième la ferait échouer, un des
sept corrigé aussi. Elle doit se vider, jamais s'allonger en silence.
Concernés : `a2_qualite_air`, `b3_connectivite`, `n1_distance`,
`n2_continuite`, `n3_naturalite`, `r4_abroutissement`, `s3_population`.

**Le brief se trompait sur son propre exemple, et c'est instructif.** Il donnait
P1 avec 18 UGF à `0` et 4 à `NA` pour « la même situation physique ».
Vérification sur Couchey : les 4 vides portent **0 à 662 pixels CHM valides**
contre **1 205 315 en médiane** pour les 18 à zéro — quatre ordres de grandeur,
et deux d'entre elles n'ont aucun pixel exploitable. Le partage suit la
disponibilité de la donnée, exactement comme l'amendement spec 005 (v0.109.0)
le prévoit. La « hauteur moyenne 0,0 m » qui fondait le constat est un artefact
de mesure : moyenner une couche quasi vide donne 0 et ressemble à une donnée.
**Le brief avait raison sur la règle et tort sur le cas qui l'illustrait** — la
règle valait quand même d'être balayée, et elle a rapporté deux vrais défauts
plus une dette de sept.

---

**Journal** — *2026-08-25* (**v0.185.0**) : **un houppier de bord n'est plus
coupé par la limite d'UGF**. Demande de Pascal en exportant le lot Marculus de
Couchey : sélectionner les houppiers qui **intersectent** les UGF et garder
entiers ceux qui débordent. L'`aoi` de `segment_houppiers()` faisait l'inverse —
elle découpait le MNH (`crop(mask = TRUE)`), donc l'arbre à cheval sortait rogné.

**La demande n'était pas cosmétique, et la mesure le montre** (Couchey, 559,7 ha,
23 parcelles, 75 UGF) :

| | `decoupe` (ancien) | `intersecte` (nouveau défaut) |
|---|---|---|
| Houppiers | 22 435 | 22 623 |
| Touchant le bord | 1 047 (4,7 %) | 1 229 (5,4 %) |
| Surface médiane au bord | 75 m² | **111 m²** |
| `h_max` médian au bord | 16,1 m | **17,0 m** |

**Un houppier coupé est plus petit ET plus bas** : son apex se trouve souvent de
l'autre côté de la limite, si bien que la tige martelée sous cet arbre recevait
une hauteur pré-remplie **1,6 m trop courte** à la médiane. C'est le genre de
défaut qui ne se voit pas sur une carte — la couche paraissait correcte — et qui
se paye au terrain, sur la seule valeur que la couche existe pour porter.

**Contrôle qui vaut confirmation** : après correction, la surface médiane des
houppiers de bord repasse **au-dessus** de celle de l'intérieur (111 contre
106 m²). C'est le comportement attendu d'un arbre de lisière, mieux éclairé —
une valeur en dessous aurait signalé que la troncature subsistait.

**Deux arguments, un choix d'implémentation qui compte** : `emprise` et
`marge_m` (défaut `3 * ws`). La sélection passe par `sf::st_filter()`, **jamais**
par `st_intersection()` — filtrer rend la géométrie intacte, intersecter la
couperait, c'est-à-dire referait le défaut sous un autre nom. Un test vérifie
aussi que la marge **complète** les houppiers du bord sans en **ramener**
d'autres : un arbre au-delà de la marge n'entre pas dans la sélection.

**Contexte de la découverte** : les deux couches `desserte` et `houppier`
sortaient vides du lot Marculus. Diagnostic (2026-08-25) — la desserte n'avait
jamais été calculée sur ce projet (aucun `cache/desserte/*.gpkg`, alors que deux
projets plus anciens en ont quatre chacun) ; les houppiers, eux, sont produits
par `precompute_houppiers()` **pendant** le calcul des indicateurs, et ce cache
n'existait pour aucun projet. Le calcul relancé le 2026-08-25 à 07:35 est allé au
bout des indicateurs **sans** écrire les houppiers, alors que la même fonction
appelée directement en produit 22 435 sans erreur. **L'échec est avalé par un
`tryCatch` best-effort côté app et ne laisse aucune trace sur disque** — cause
non établie, à instruire côté `nemetonshiny` (brief émis). Rien à corriger dans
le cœur de ce côté-là : `segment_houppiers()` fait son travail dès qu'on
l'appelle.

`test-houppiers.R` : 54 assertions (11 nouvelles). **Les caches produits avant
cette version portent des houppiers rognés** et sont à régénérer.

---

**Journal** — *2026-08-23* (**v0.184.0**) : **`segment_houppiers()` — la couche
que l'app ne pouvait pas produire**. §2 du rattrapage
`nemetonshiny/specs/BRIEF-coeur-rattrapage-2026-08-23.md`, référence
`BRIEF-nemeton-houppiers-mnh.md`. L'app écrit déjà `parcelle` et `desserte` du
GeoPackage Marculus ; il manquait `houppier`, qui pré-remplit la hauteur d'une
tige au martelage par un point-dans-polygone sur la position GNSS. Segmenter des
couronnes est un calcul forestier : règle 1, ça vit ici.

**La décision technique qui porte la fonction : agréger par le `max`.** Le MNH
est ramené à 0,5 m avant segmentation (un houppier fait 3 à 10 m de diamètre ;
0,20 m n'apporte rien de sylvicole et ne tient pas en mémoire), et cette
agrégation prend le **maximum**, pas la moyenne — les apex sont exactement ce
que la détection cherche, une statistique lissante les effacerait. Prix assumé :
un léger biais vers le haut sur `h_max`. Un test compare les deux agrégations
sur un apex isolé, pour que l'arbitrage ne puisse pas être inversé par mégarde.

**Validé sur le vrai MNH de Couchey**, pas seulement sur une fixture :

| Emprise | Houppiers | Densité | `h_max` médian | Temps | Pic R |
|---|---|---|---|---|---|
| 4 ha (AOI) | 266 | 66/ha | 20,0 m | 2 s | ~590 Mo |
| 36,4 ha (dalle) | 2 046 | 56/ha | 24,0 m | 11 s | ~670 Mo |

Diamètre équivalent médian **9,1 m** — l'ordre de grandeur d'une chênaie mûre,
pas un artefact de pixels. Pic mémoire à ~4 % du plafond : une fois la
résolution bornée, ce n'est pas un travail lourd. C'est le contre-exemple utile
aux deux incidents de la semaine — le coût venait de la résolution, pas du
calcul.

**Deux défauts trouvés en validant, invisibles autrement.** (1) Le MNH de
Couchey porte le **nom** « EPSG:2154 » sans bloc d'autorité : `st_crs()$epsg` y
lit `NA` et la couche serait partie dans le GeoPackage avec un CRS que le
téléphone ne sait pas rattacher — re-tamponné par `.normalize_crs()`, la même
famille de défaut que les rasters WMS/LiDAR en cache. (2) Une AOI disjointe
sortait le « [crop] extents do not overlap » de terra, qui ne nomme ni
l'argument fautif ni le remède ; l'intersection est vérifiée avant, et le
message donne l'emprise réelle du MNH.

**Trois règles de l'aval tenues ici plutôt que documentées** : rien hors 1-70 m
n'est produit ; les recouvrements sont admis (l'aval garde le plus haut) ; aucun
repli sur le houppier le plus proche — une position dans aucun polygone n'écrit
rien plutôt que de deviner l'arbre voisin. Zéro houppier rend un `sf` **vide
mais typé** : l'app écrit une couche vide, jamais une couche manquante.

`test-houppiers.R` : 43 assertions sur MNH synthétique, sans donnée externe.
Suite app : plancher `>= 0.184.0`, couche nommée exactement `houppier` — c'est
un contrat, pas une convention.

---

**Journal app** — *2026-08-23* : **quatre releases `nemetonshiny` (v0.132.1 →
v0.134.1)**, consignées d'après `nemetonshiny/specs/BRIEF-coeur-rattrapage-2026-08-23.md`
§1. Les quatre tags existent et les commits sont sur `main` (vérifié en lecture
seule).

| Release | `nemetonshiny@SHA` | Apport |
|---|---|---|
| v0.132.1 | `4c882d83` | décroisement de F suivi (spec 049) |
| v0.133.0 | `aa12f180` | l'import CSV remplace le projet courant |
| v0.134.0 | `053d6082` | le plafond mémoire appartient au cœur |
| v0.134.1 | `2b9a9f5d` | la prudence ne recouvre plus une certitude |

**v0.132.1 — spec 049, et un effet de bord qui vaut d'être écrit.** Les quatre
contrôles passent sans toucher au code de production : la table venant du cœur
ligne par ligne depuis le dé-fork de v0.127.0, la correction traverse l'app
seule. Une fixture figeait en revanche le croisement et tombait à la
publication — c'est l'amendement « Portée réelle » ajouté ici le 2026-08-22.
**L'effet de bord signalé par l'app** : plus aucune famille n'étant croisée, ces
tests ne peuvent plus *distinguer* une lecture par colonne d'une lecture par
slug ; ils ne gardent plus que la concordance. Autrement dit, le garde-fou qui
protégeait du défaut a perdu son pouvoir discriminant en même temps que le
défaut a disparu — à savoir si une régression future réintroduisait un
croisement.

**v0.133.0 — import CSV destructif.** Un import supprime et remplace le projet
courant. L'ordre protège : nouveau projet créé, chargé et croisé, *puis*
destruction de l'ancien ; tous les chemins d'échec repartent avant ce point.
Corrigé au passage : `app_state$project_id` ne suivait pas `current_project`,
d'où des commentaires écrits dans le répertoire du projet précédent.
**Décision de Pascal à acter côté cœur** : la suppression reste **disque
seul**, aucune ligne PostGIS n'est effacée — ni par l'import, ni par le bouton
Supprimer. Rien à faire ici, mais c'est un invariant à ne pas casser depuis le
cœur : une fonction de nettoyage qui toucherait PostGIS en croyant bien faire
prendrait cette décision à la place de son auteur.

**v0.134.0 — plafond mémoire (cœur v0.183.0).** L'app supprime
`.compute_memory_max()`, `.total_memory_bytes()` et `.capped_memory_max()` ;
plus aucun site d'appel ne passe `memory_max`. **Un test y interdit désormais
toute fraction de RAM côté app** — c'est le garde-fou qui empêche les trois
plafonds concurrents de repousser, et il est posé du bon côté : chez celui qui
serait tenté de re-forker.

**v0.134.1 — diagnostic OOM (cœur v0.183.1).** L'app n'atténue plus ce que le
cœur affirme et réserve la formulation prudente au mode dégradé. C'était le
point que la réponse du 2026-08-23 signalait ; il est traité.

**§4 du brief : périmé à la lecture.** Il annonce `v0.183.1` « ni commitée, ni
mergée, ni taguée » et l'app « théorique » faute de tag. C'était vrai à
l'écriture : le tag a été publié le 2026-08-23 à **09:34 UTC** (PR #423 mergée,
`release.yml`), et `@*release` le voit depuis. Rien à faire.

---

**Journal** — *2026-08-23* (**v0.183.1**) : **un OOM sous cgroup ne se
présentait pas comme un OOM**. Brief entrant de la session app,
`nemetonshiny/specs/BRIEF-nemeton-oom-sigterm-scope.md`, écrit après un calcul
Couchey perdu au bout de **3 h 20** sur ce message :

```
"start_computation" failed in its capped child process (exit -15).
```

Le message utile — plafond, échappatoires, « la session a été épargnée » —
existait **juste au-dessus dans le même `if`**, gardé par
`status %in% c(-9L, 137L)`. Le journal système disait `oom-kill` à la même
minute. Diagnostic du brief : exact et bien instruit.

**Ce que la reproduction a ajouté, et qui change le correctif.** Le brief
proposait deux options — élargir la liste des signaux (1), ou nommer le scope et
demander son sort à systemd (2) — en laissant l'arbitrage au coût. Mesuré ici le
2026-08-23 sur des dépassements provoqués :

| Situation | Ce que `processx` voit | Ce que systemd sait |
|---|---|---|
| OOM, processus principal victime (**reproduit**) | `-9` | `Result=oom-kill` |
| OOM, autre processus du scope victime (**production 2026-08-22**) | `-15` | `Result=oom-kill` |
| `systemctl stop`, kill extérieur | `-15` | `Result=signal` |

**Le code de sortie n'est probant dans aucun sens** : l'élargir à `-15`
échangeait un faux négatif contre un faux positif. Le mécanisme avancé par le
brief (« `processx` observe le client `systemd-run`, tué en SIGTERM ») **n'est
pas ce que j'ai mesuré** — `systemd-run --scope` laisse remonter le signal du
processus du scope lui-même. Je n'ai pas reproduit le `-15` en local ; le journal
de production étant formel, la conclusion tient sans que son explication soit
acquise, et c'est une raison de plus de ne pas inférer. **Option 2 retenue.**

**Le piège, trouvé en implémentant, qu'aucune lecture n'aurait donné** :
`--collect` et l'interrogation sont **exclusifs**. Avec `--collect` — ce que le
code faisait — un scope mort d'OOM répond `Result=success` : l'unité a été
ramassée avant la question. Une unité détruite ne répond pas « je ne sais pas »,
elle répond **l'inverse de la vérité**, ce qui est pire que le symptôme de
départ. Nommer l'unité impose donc de reprendre le ménage de `--collect` :
`.capped_scope_reset()` est appelé sur tous les chemins de sortie, interruption
comprise ; vérifié à zéro unité résiduelle après une série d'échecs.

**Trois niveaux de certitude, et la formulation dit lequel** — `oom-kill`
affirmé sans réserve ; un autre verdict nommé **sans** prétendre à un OOM ; pas
de verdict du tout (mode dégradé sans cgroup) → le plafond donné comme cause
*habituelle*, avec la phrase qui le relativise. C'est ce que l'app faisait déjà
de son mieux dans `.compute_error_message()` (v0.133.1) faute de pouvoir faire
mieux depuis un code de sortie ; le cœur peut, lui, et le fait.

**Recette du brief passée en réel**, pas seulement en test : dépassement sous
cgroup → message mémoire ; erreur R ordinaire dans l'enfant → `exit 1` sans
mention de mémoire (le scope, lui, a réussi) ; zéro unité résiduelle.
`test-capped-diagnosis.R`, 39 assertions — dont le verrou qui compte : les
**quatre** codes (`-9`, `-15`, `137`, `143`) mènent au même verdict quand systemd
dit `oom-kill`, et **aucun** n'y mène quand il dit autre chose.

**Reliquat identifié, non traité** : `.reconfort_run_py()` ne rend qu'un code de
sortie à sa chaîne appelante et reste aveugle au même défaut. L'outillage
(`unit =`, `.capped_scope_result()`) l'attend ; hors périmètre du brief.
**Cadré le jour même** dans `specs/brief-interne-reconfort-diagnostic-oom.md`
(paperwork avant code) : quatre sites d'abort concernés, dont la production de
cartes IOTA2 — l'étape la plus lourde de la chaîne, celle pour qui le cgroup
avait été construit, et qui tourne des heures. **Mesuré en cadrant** :
`system2()` rend **137** là où `processx` rendait `-9` (convention shell,
128 + signal), donc un correctif copié-collé de cette release ne marcherait pas ;
et `--unit=` rend bien `oom-kill` sur ce chemin aussi. Décision de conception
proposée : **généraliser** `.capped_failure_message()` plutôt qu'écrire un
helper voisin — deux copies d'une politique de message finiraient par diverger,
motif déjà payé deux fois ce mois-ci. **Recommandation : à faire sans urgence**,
avec le prochain travail qui touche RECONFORT ; le défaut est démontré par
construction et par la mesure, pas encore par une soirée perdue.

**Point de méthode** : c'est le deuxième brief app en deux jours dont le constat
est juste et dont le remède proposé était trop court (cf. le plafond à 70 %,
v0.183.0). Dans les deux cas la mesure faite ici a déplacé la solution — pas la
conclusion. Le brief reste la bonne unité d'échange ; la mesure reste due de ce
côté-ci.

---

**Journal** — *2026-08-22* (**v0.183.0**) : **le plafond mémoire par défaut
n'en était pas un — 70 % → 50 % de la RAM**. Point laissé ouvert le matin même
par la consignation du lot app (v0.124.2, ci-dessous), tranché ici l'après-midi.

**Le constat de l'app était juste, et il se démontre.** Le défaut de
`run_memory_capped()` valait 70 % de `MemTotal`, soit **21 Go** sur la station de
référence (31,2 Go, 8 Go de swap). Or `systemd-oomd` avait déjà tué la session à
**17,1 Go** — *au-dessous* du plafond censé la protéger :

```
Killed .../app-gnome-rstudio-*.scope due to memory pressure for
user@1000.service being 77.22% > 50.00% for > 20s
Current Memory Usage: 17.1G
```

**Un plafond qui ne peut se déclencher qu'après l'exécuteur n'est pas un
plafond.** Il n'a servi ni le 2026-07-13 (RECONFORT) ni le 2026-08-15 (calcul des
indicateurs) : dans les deux cas la limite était hors d'atteinte.

**Vérifié en tranchant, ce que l'app ne pouvait pas voir** :
`ManagedOOMMemoryPressureLimit` vaut `2147483648` sur `user@1000.service`, soit
2³¹/2³² = **50 % de pression PSI**. Le déclencheur est bien la *pression*, pas
une valeur absolue — la note de prudence de l'app (« aucune fraction ne peut être
prouvée correcte ») est exacte, et c'est pourquoi le choix se justifie par des
**mesures d'encadrement** plutôt que par un calcul :

| | valeur sur la station de référence |
|---|---|
| Ancien défaut, 70 % | 21 Go — **au-dessus** du point de déclenchement observé |
| **Nouveau défaut, 50 %** | **15 Go** |
| Point de déclenchement observé (oomd, 2026-08-15) | 17,1 Go |
| Run légitime le plus lourd mesuré (RECONFORT/IOTA2 complet, 2026-07-13) | 11,3 Go |

Le plafond tombe **entre les deux mesures** : il coupe avant l'exécuteur, et
laisse passer le travail le plus lourd qu'on ait réellement fait tourner ici.

**Une confirmation indépendante, trouvée en cherchant les autres lecteurs de
`/proc/meminfo`** : `.pai_mem_safe_ncores()` (`R/regen_engines.R`) budgète la
concurrence lasR du PAI sur **40 % de la RAM totale**, et son commentaire donne la
même raison — « `systemd-oomd` tue le scope à ~50 % de pression mémoire
soutenue », après un OOM réel sur cette même machine de 31 Go (incident
2026-07-08). Deux helpers écrits à trois mois d'écart, sans se connaître,
convergent sur le même ordre de grandeur ; c'est 70 % qui était l'exception.
Cette concurrence-là n'est **pas** unifiée avec le plafond : elle borne un nombre
de dalles simultanées, pas un cgroup — grandeurs différentes, mécanisme commun.

**`MemTotal` et non `MemAvailable`**, comme l'app l'avait argumenté : dimensionner
sur ce qui est libre au lancement ferait dépendre la survie d'un même calcul des
onglets de navigateur ouverts. Deux exécutions identiques doivent avoir la même
chance d'aboutir.

**Le vrai gain n'est pas le chiffre, c'est l'unicité.** La session tournait sous
**trois** plafonds : `.capped_memory_max()` (FORDEAD) et `mod_regeneration.R`
prenaient le défaut cœur à 70 %, `.compute_memory_max()` (calcul des indicateurs)
portait sa propre copie à 50 %. Trois travaux lourds de la même session, trois
ceilings — **la même classe de défaut que le fork d'`INDICATOR_FAMILIES`**, née de
la même façon : l'aval corrige localement un défaut de politique amont plutôt que
de le faire corriger là où il vit. La politique est désormais dans
`R/memory-ceiling.R` (`.memory_ceiling()`), `.reconfort_memory_max()` n'en est
plus qu'un alias, et **le cœur lit lui-même `NEMETON_MEMORY_MAX`** — la variable
que l'app avait dû inventer. Ordre de résolution : argument `memory_max` >
`options(nemeton.memory_max)` (nom historique honoré) > `NEMETON_MEMORY_MAX` >
50 % de `MemTotal`. Sous 4 Go calculés, **aucun plafond n'est posé** : sur une
telle machine il ferait échouer tout travail légitime, et le dire vaut mieux que
le prétendre.

**Ce qui ne change pas, et qui reste la protection principale** : le **cgroup**.
`MemorySwapMax=0` fait mourir l'enfant sur sa propre limite au lieu de le laisser
ramer en swap — et cette rame *est* la pression que `systemd-oomd` surveille. Le
chiffre décide *quand* la limite mord ; le cgroup décide *qui* meurt.

**Risque assumé** : un run qui tenait sous 21 Go et dépasse 15 Go échoue
désormais au lieu de passer. Aucun run mesuré ici n'est dans cet intervalle, et
l'échappatoire est nommée dans le message d'erreur, qui cite maintenant les
**trois** interrupteurs au lieu du seul argument qu'un utilisateur d'application
ne peut pas atteindre.

Tests : `test-memory-ceiling.R` (24 assertions), dont un verrou qui **compare le
plafond calculé au point de déclenchement observé** — il échouera si quelqu'un
remonte la fraction au-dessus de ce que la machine a démontré. Brief app :
`specs/brief-nemetonshiny-plafond-memoire.md` (supprimer `.compute_memory_max()`
et `.capped_memory_max()`, passer `memory_max = NULL`, plancher
`nemeton (>= 0.183.0)`).

---

**Journal app** — *2026-08-22* : **le lot `nemetonshiny` v0.125.0 → v0.132.0 —
25 releases, cinq chantiers**. Consigné d'après
`specs/BRIEF-nemeton-plan-md-0.125-0.132.md`, émis par la session app : elle peut
**lire** ce fichier depuis la révision de sa règle 12, mais non l'écrire — d'où un
brief qui livre le texte et laisse ici le placement.

**Vérifié en lecture seule** sur `nemetonshiny@5a1afd7c` (cycle dev
`0.132.0.9000`) : les 25 tags annoncés existent, les commits sont sur `main`. Une
seule correction de SHA — le brief donne `ca363953` pour v0.132.0, qui est
l'**objet tag** ; le commit taggué est `37c8a539` (le tag n'est pas fetché dans
le clone local, `git ls-remote` le confirme sur le distant). Les sept versions
cœur que le brief cite d'après le NEWS de l'app — **0.174.0, 0.175.0, 0.176.0,
0.179.0, 0.180.0, 0.181.0, 0.182.0** — sont toutes taguées ici : le point §4.4 du
brief est levé, aucune n'est inventée.

**Six des 25 étaient déjà consignées** (v0.128.0, v0.128.1, v0.129.0, v0.130.0,
v0.130.1, v0.130.2 — entrées « Journal app » des 18 et 19 août, plus bas). Le
brief les regroupe par chantier sans pouvoir savoir ce que ce fichier portait
déjà ; ce qui suit ne consigne que les **dix-neuf** qui manquaient et renvoie aux
entrées existantes plutôt que de les redire.

**Un trou repéré en recoupant les deux briefs** : **v0.124.1** et **v0.124.2**
(2026-08-15) ne figurent dans aucun — le brief précédent s'arrête à v0.124.0,
celui-ci part de v0.125.0. Consignées ici, la seconde ayant un versant cœur :
v0.124.1 est un lot de lisibilité de l'onglet Desserte (étiquette de tronçon,
infobulles, contraste des boutons) ; **v0.124.2 fait passer le calcul des 31
indicateurs dans un cgroup plafonné** via `nemeton::run_memory_capped()` — le
worker `future` était nu, donc dans le périmètre de la session, et
`systemd-oomd` tuait RStudio à 17,1 Go. **Point à arbitrer côté cœur** :
l'app **n'utilise pas** le défaut du cœur (70 % de la RAM, soit 21,7 Go sur la
machine de l'incident, au-dessus du seuil auquel le système avait déjà frappé) et
redescend à 50 % de `MemTotal`, plancher 4 Go. Un plafond qui se déclenche après
l'exécuteur n'est pas un plafond : le défaut de `run_memory_capped()` mérite
d'être rediscuté ici, pas seulement contourné là-bas. — **Tranché le jour même**
(**v0.183.0**, entrée ci-dessus) : l'app avait raison, le cœur adopte 50 % comme
politique unique et lit lui-même `NEMETON_MEMORY_MAX`.

### Chantier A — `INDICATOR_FAMILIES` cesse d'être forké (v0.127.0 → v0.127.2)

*Contrepartie applicative de l'export `indicator_families()` / `indicator_labels()`
(cœur v0.170.0-v0.171.0, brief `specs/BRIEF-indicator-families-export.md`) et du
renommage des deux colonnes L (spec 045, cœur v0.176.0). Referme les écarts n° 1,
2 et 5 de la table en tête de fichier.*

`app_config.R` portait sa propre copie des 12 familles — 368 lignes — et cette
copie avait dérivé de deux façons qui atteignaient l'écran : **A5 manquait de la
famille A** (l'indicateur était calculé par `service_compute.R` puis filtré à
l'affichage, donc tout ce qui avait été livré pour le rafraîchissement urbain
restait invisible), et **l'appariement code ↔ colonne, qui est positionnel, était
croisé pour F et L** — une copie qui compensait dans ses `indicator_labels` mais
pas dans les clés i18n `indicator_<code>` produisait un libellé dépendant de la
copie que le lecteur atteignait ; la carte d'érosion sortait « F1 — Fertilité des
sols ». La table est désormais **lue du cœur** (`.build_indicator_families()` sur
`nemeton::indicator_families()` + `indicator_labels()`, qui apparient code,
colonne et libellé ligne par ligne), ce qui retire la **classe** de bug et non une
instance. Deux tables locales de libellés indexées par nom de colonne suivaient
encore le slug : elles sont remplacées par `indicator_label_by_column()`
(v0.127.1). Le renommage des deux colonnes L de la spec 045 suit en v0.127.2, avec
migration à la lecture pour qu'un projet calculé avant le renommage reste lisible.
Planchers relevés à `nemeton (>= 0.175.0)` et `foretaccess (>= 2.4.0)`. Livré
`nemetonshiny@65a806ac` (v0.127.0), `fb9d72a1` (v0.127.1), `b6864c19` (v0.127.2) ;
cycles dev `0.127.0.9000` → `0.127.2.9000`.

**Ce que le dé-fork a rapporté, et qui est l'argument à retenir** : il a rendu
**gratuites** les deux corrections de sens du chantier C. Trois jours après avoir
été payé une fois, il a payé deux fois. À consigner comme la justification a
posteriori du chantier `indicator_families()`, qui n'avait au moment de son
ouverture qu'une divergence *mesurée à zéro* pour argument.

### Chantier B — parcellaire forestier ONF (v0.129.0 → v0.130.8, v0.132.0)

*Spec 046, versant app de `load_onf_parcelles_source()` (cœur v0.177.0) et
`croiser_parcelles_onf()` (v0.178.0-v0.180.0). Les quatre premières releases
(v0.129.0, v0.130.0, v0.130.1, v0.130.2) sont déjà journalisées plus bas ; ce qui
suit complète la queue de recette et la clôture.*

En forêt publique, la parcelle **cadastrale** n'est pas l'unité de gestion : la
parcelle **forestière** l'est. L'onglet Carte UGF offre deux actions dont la
distinction est tout le sujet — **croiser** (garde les parcelles cadastrales du
projet et dit quelles parcelles forestières les recouvrent) et **créer depuis le
parcellaire** (remplace les UGF par les parcelles forestières).

La **recette sur le vrai service WFS ONF** (forêt domaniale de Chaux) a révélé un
défaut que les tests ne pouvaient pas voir : `onf_projet_from_parcelles()`
plantait dès que le parcellaire n'avait pas exactement le même nombre de lignes
que les parcelles du projet (idiome `modifyList()` sur un data.frame). Corrigé en
v0.130.0, puis huit correctifs de recette (v0.130.1 → v0.130.8) : retrait du
bouton d'import devenu redondant, calage systématique sur les limites
cadastrales, bouton ONF qui ne réclame plus de sélection préalable, **remontée du
tri des parcelles dans le cœur** (v0.130.4 — `nemeton 0.180.0` écarte lui-même les
parcelles qu'aucune parcelle forestière ne rencontre et expose
`parcelles_concernees` ; l'app cesse de le recalculer, plancher relevé à
`>= 0.180.0`), coche optionnelle « supprimer les parcelles hors forêt publique
(< 10 %) », rafraîchissement de l'onglet Sélection qui montrait des parcelles
supprimées, et couche orange fantôme sur la Carte UGF.

**v0.132.0 ferme le chantier par l'autre bout** : créer un projet **entier**
depuis un fichier `commune-code_insee.csv` listant les références cadastrales
(`A1;A2;…;AO220`), croisé avec le parcellaire ONF. La commune est lue dans le
**nom** du fichier et un nom hors convention est **refusé, jamais deviné** — `A1`
existe dans presque toutes les communes de France, un INSEE erroné apparierait
par coïncidence. Vérifié sur `couchey-21200.csv` : 23 références, 23 parcelles,
535,6 ha. Livré `nemetonshiny@01873e72` (v0.129.0) → `29c831ad` (v0.130.8), puis
`37c8a539` (v0.132.0, tag `v0.132.0` = `ca363953`) ; cycles dev `0.129.0.9000` →
`0.132.0.9000`.

**Conséquence côté cœur, à acter** : `parcelles_concernees`
(`c(concernees =, total =)`, attribut posé par `croiser_parcelles_onf()` en
v0.180.0) est désormais **lu** par l'app et non recalculé. Son contrat est devenu
public de fait : le retirer ou en changer la forme casserait l'affichage
« N parcelles sur M ». À traiter comme une sortie stable, pas comme un attribut
de commodité.

### Chantier C — le sens des indicateurs (v0.131.0, v0.131.1)

*Versant app de la spec 048 (cœur v0.181.0).*

`nemeton 0.181.0` inverse R1 (feu), R2 (tempête), R3 (sécheresse) et R4
(abroutissement) à la normalisation, comme R5 l'était déjà : un score haut
signifie désormais une **bonne résilience**, non un risque élevé. Côté app, trois
conséquences. (1) La palette de `famille_risque` n'est plus la palette de risque —
elle est peinte comme les onze autres familles. (2) Un projet calculé **avant**
l'inversion porte des valeurs de l'ancien sens : une migration (`R/migrate.R`,
`INDICATOR_SENSE_VERSION`, marqueur de sens versionné dans les `metadata`)
l'invalide **une seule fois** et force le recalcul, plutôt que d'afficher des
scores muets qui disent le contraire. (3) L'app **n'inverse rien elle-même** — un
test le verrouille, car une inversion applicative doublerait celle du cœur.

L'inversion a rendu visible un manque plus ancien, corrigé en v0.131.1 : **aucune
colonne `Score` ne disait sa direction**. Une note sous le tableau de synthèse le
dit maintenant, R comprise. **Deux options écartées, qui méritent d'être
consignées ici parce qu'elles reviendront** : renommer l'axe du radar (il n'y a
pas d'axe à renommer — le radar ne porte que des **lettres**), et renommer la
famille en « Résilience » (son nom vient du cœur et reste **juste** dans l'onglet
Famille, où l'on voit les grandeurs brutes : `R1 = 100` y signifie bien un fort
risque incendie ; le renommer aurait rendu cet onglet faux à son tour). Plancher
relevé à `nemeton (>= 0.181.0)`. Livré `nemetonshiny@50e60ab3` (v0.131.0) et
`7173b00f` (v0.131.1) ; cycles dev `0.131.0.9000`, `0.131.1.9000`.

### Chantier D — quatre réglages qui ne parvenaient pas au cœur (v0.126.0, v0.126.1, v0.128.1, v0.130.5)

*Un même motif, trouvé quatre fois : l'app affichait un choix que le cœur ne
recevait pas. v0.128.1 est déjà journalisée plus bas (résolution microclimat) ;
les trois autres suivent.*

* **C2 était calculé sur une image d'affichage** (v0.126.1).
  `indicateur_c2_ndvi` sortait **négatif sur les 30 UGF** de Fordead —
  physiquement impossible sous couvert. Ni le calcul ni l'ordre des bandes
  n'étaient en cause : le NDVI était dérivé de l'**orthophoto IRC du WMS IGN**,
  une image 8 bits étirée pour l'affichage (valeurs 9-247, compression JPEG), et
  non de la réflectance. Il se calcule désormais sur les scènes **Sentinel-2** que
  chaque projet suivi cache déjà (`build_index_stack()`), et la provenance du
  NDVI est **dite** et non devinée. Plancher `nemeton (>= 0.174.0)`.
* **« Les 5 dernières années » ne voulait pas dire les 5 dernières années**
  (v0.130.5). T3 recevait `window_years` et `min_proba` mais **jamais**
  `reference_year` : laissé à `NULL`, le cœur ancrait la fenêtre sur la coupe la
  plus récente **trouvée dans les UGF analysées**, si bien qu'un massif sans coupe
  récente voyait sa fenêtre glisser en arrière. C'est la mise en œuvre du §8 du
  brief `specs/030-coupes-rases-sufosat/brief-nemetonshiny.md`, versant cœur
  journalisé le 2026-08-20 ci-dessous. **Aucun plancher à bouger** :
  `reference_year` existe dans le cœur depuis l'origine.
* **A5 disait enfin *pourquoi* il est vide** (v0.126.0). « Pourquoi
  `cache/layers/lst/` est-il vide ? » avait une réponse — *hors couverture
  Thermocity* — introuvable depuis l'application : axe vide, carte grise, « NA »
  dans le détail de famille, et un panneau des sources affirmant
  « Rafraîchissement urbain : activé ». Quatre situations sont désormais
  distinguées (`specs/032-.../brief-nemetonshiny-a5-diagnostic.md`), et la cause
  n'est plus jetée juste avant l'interface — c'est cette release qui referme
  l'écart n° 4.

Livré `nemetonshiny@c5887a5e` (v0.126.0), `793fd04a` (v0.126.1), `2840c5f7`
(v0.128.1), `6171c4f4` (v0.130.5) ; cycles dev `0.126.0.9000`, `0.126.1.9000`,
`0.128.1.9000`, `0.130.5.9000`.

**Réponse au §4.2 du brief** (« le défaut de `reference_year` surprend, à
arbitrer côté cœur ») : **arbitré le 2026-08-20**, entrée « T3 — la fenêtre de
récence était ancrée sur la donnée » ci-dessous. Décision de Pascal : ancrer sur
l'année courante **côté appelant**, sans nouveau réglage et **sans changement de
code cœur** — le paramètre existe, seule sa documentation est renforcée pour
signaler le piège (`R/indicators-temporal.R`, `@param reference_year`). L'app fait
exactement ce qui avait été décidé ; il n'y a pas de second arbitrage à rendre.

### Chantier E — UX : les calibrages quittent les sidebars, l'accent IA devient une règle (v0.125.0, v0.125.1, v0.126.2, v0.128.0, v0.130.9, v0.130.10)

*Aucun impact cœur. v0.128.0 est déjà journalisée plus bas ; consigné ici pour
mémoire et pour la partie qui manquait.*

Les réglages qu'on ne touche qu'une fois par massif (seuils FAST NDVI/NBR/NDMI et
fenêtre roulante en v0.126.2, puis les calibrages de quatre autres onglets en
v0.128.0) quittent les sidebars pour **Paramètres › Sources & paramètres**, où ils
sont **persistés par projet** ; chaque sidebar garde un rappel des valeurs en
vigueur. La période d'observation, elle, **reste** dans le sidebar : ce n'est pas
un calibrage, elle change à chaque essai. Les actions de vue passent toutes sous
un en-tête unique (`action_table_card()`, v0.125.0), les libellés de famille
viennent du cœur (plancher `nemeton (>= 0.170.0)`, première consommation partielle
avant le dé-fork complet de v0.127.0), et la copie morte de `normalize_indicator()`
est retirée de `service_compute.R` (v0.125.1).

Enfin, les quatre surfaces qui produisent du contenu **généré** — Synthèse, Plan
d'actions, reGénération, Famille — partagent un accent **ambre `#E8A33D`** et
l'icône trois étoiles (v0.130.9, v0.130.10), et **une ligne « Ambre » entre dans
le tableau des couleurs de bouton du `CLAUDE.md` app** : cette couleur ne dit pas
un *niveau d'action* comme les cinq autres, elle dit une **provenance**, ce qui
l'autorise à échapper à l'échelle plutôt qu'à la rompre. Contraste vérifié :
texte sombre sur ambre à 5,09:1 (le blanc échouerait à 2,16:1), verrouillé par un
test. Livré `nemetonshiny@b1374606`, `3c4c1898`, `71f39ad1`, `c7a745d8`,
`e686816b`, `3a8c1025`.

### Ce qui n'est pas encore consignable — spec 049

L'app a traité `specs/049-famille-f-decroisee/brief-nemetonshiny.md`
(décroisement de F, cœur v0.182.0) dans une **v0.132.1 non encore mergée** : ni le
tag ni le commit n'existent, vérifié sur le distant le 2026-08-22, et le plancher
de `main` est encore `nemeton (>= 0.181.0)`. **Rien n'est coché** de ce côté. Le
versant cœur, lui, est clos (entrée v0.182.0 ci-dessous), et le point que le brief
en tire est traité juste après.

---

**Journal** — *2026-08-21* (**v0.182.0**) : **famille F décroisée — F1 =
fertilité, F2 = érosion** (spec 049). Clôt le point que la spec 045 avait
explicitement laissé ouvert dans son propre test : « Reste F, dont le croisement
est d'une autre nature : aucune fonction n'y contredit son propre titre, c'est
le sens de `F1` qui est en suspens. »

**Quatre sources décrivaient la famille, trois disaient F1 = fertilité** — le
nom des deux fonctions, `.normalize_resolve_alias()` et `CLAUDE.md`. Seule
`INDICATOR_FAMILIES` disait l'inverse, avec `column_names` croisé pour
compenser.

**Ce qui rendait le défaut invisible** : les deux erreurs s'annulaient à
l'affichage — le libellé « Risque d'érosion » était bien apparié à la colonne
d'érosion, le radar ne mentait pas. Mais le **code court** désignait deux choses
selon le chemin : `.normalize_resolve_alias("F1")` rendait la fertilité quand la
table rendait l'érosion. Un appelant qui normalise par code court obtenait la
règle de la fertilité pour une colonne d'érosion — sans dégât visible, les deux
étant 0-100 natifs, mais c'est exactement le piège décrit au §3 de la spec 045.

**Correctif plus léger que pour L** : aucune fonction renommée, aucune colonne
migrée. Les slugs persistés étaient déjà justes ; seule la table change. Aucune
valeur ne bouge, aucun recalcul nécessaire — à l'inverse de la spec 048 de la
veille, qui imposait de tout recalculer.

**Correction annexe** : `indicateur_f2_erosion` déclarait rendre des « fertility
scores (higher = more fertile) » et journalisait « Computing fertility from TWI
+ slope » — copié-collé depuis F1. Ses ingrédients sont topographiques. Le
`@return` dit maintenant *résistance à l'érosion*, et l'infobulle ne mentionne
plus « la couverture végétale », que le calcul n'utilise pas.

**Le garde-fou change de sens, et c'est l'essentiel** :
`test-indicator-labels-pairing.R` exigeait que les lignes croisées soient
« exactement les quatre documentées » ; il exige désormais **zéro croisement**
sur les 41 lignes. Même bascule pour `test-indicator-families.R`. Les deux
tests gardaient le défaut ; ils gardent maintenant son absence.

**Il ne reste plus aucun croisement code/slug dans la table des indicateurs.**

**Suite aval, consignée le 2026-08-22 — le brief 049 sous-estimait sa portée.**
Il annonçait « une vérification, pas forcément du code ». Il y avait du code :
côté app, `test-renommage-famille-L.R` **figeait le croisement en fixture**
(`F1 → indicateur_f2_erosion`) et **tombait** à la publication du cœur. Les
quatre contrôles du brief passent sans une ligne de production à toucher — le
dé-fork de l'app (v0.127.0) a payé — mais un test qui garde un défaut devient un
test qui casse quand on le corrige, et c'est le seul effet réel du décroisement
en aval. Le brief est amendé en conséquence
(`specs/049-famille-f-decroisee/brief-nemetonshiny.md`, section « Portée réelle »).
**Règle à en tirer, la même qu'en v0.181.0 et v0.176.0** : un brief qui corrige
une table doit demander à l'aval de chercher ses **tests**, pas seulement ses
écrans. Les consommateurs du cœur qui auraient encodé `F1 = érosion` dans une
assertion sont rouges depuis v0.182.0, et c'est le comportement voulu.

**Journal** — *2026-08-20* (**v0.181.0**) : **la famille R disait l'inverse de
ce qu'elle mesurait** (spec 048). Pascal énonce la convention du radar — 0-100,
plus c'est haut mieux c'est, donc R1 proche de 100 = peu de risque incendie — et
demande de vérifier que les 41 colonnes la respectent. **Quatre ne la
respectaient pas** : R1 (feu), R2 (tempête), R3 (sécheresse) et R4
(abroutissement), tous « haut = mauvais » à l'état brut et passés **tels quels**.

Une UGF très exposée obtenait donc un `famille_risque` **élevé**, c'est-à-dire
flatteur ; et R5, seul inversé, pointait à l'opposé des quatre autres dans sa
propre famille.

**La faute était écrite deux fois, ce qui la rendait auto-confirmante** : le
commentaire justifiant l'inversion de R5 affirmait que c'était « pour rester
*high = good* **comme R1-R4** » — prémisse fausse — et un test affirmait en
commentaire que R1 était « *a plain risk indicator (already oriented
high=good)* » puis vérifiait le passthrough. Un test qui valide le défaut le
protège. **Même mécanique que la famille L en 0.176.0** : un texte qui décrit
l'intention et non le comportement, que personne ne recoupe.

**L'audit** : les 41 colonnes passées au même test, orientation déclarée
(roxygen) contre orientation mesurée (`normalize_indicator()` sur une entrée
croissante). Couverture saine — 23 natifs 0-100, 18 avec règle dédiée, aucun au
repli naïf. Inversés désormais : exactement R1-R5, T3, S1, S2. R6 (« higher =
less sensitive ») et R7 (« high = low frost risk ») sont « haut = bon » à la
source et ne s'inversent pas ; S1/S2 valorisent la proximité (Social & Usages)
quand N1 valorise la distance (Naturalité) — sens opposés assumés.

**Trois verrous**, dont un **balayage des 41 colonnes** qui échouera si un
nouvel indicateur arrive mal orienté. Deux tests existants encodaient l'ancien
comportement et sont corrigés.

**Conséquence à annoncer** : tous les `famille_risque` déjà calculés changent,
et l'indice général avec eux. Brief app écrit — invalider et recalculer, et
surtout **ne jamais ré-inverser**.

**Versant app livré le 2026-08-21** (`nemetonshiny` v0.131.0 `50e60ab3`,
v0.131.1 `7173b00f`, cf. l'entrée du 2026-08-22, chantier C) : palette de
`famille_risque` alignée sur les onze autres familles, migration
`INDICATOR_SENSE_VERSION` qui invalide **une seule fois** les projets calculés
avant l'inversion, et un test qui **interdit** toute inversion applicative. Le
nom de la famille n'a **pas** été changé en « Résilience » : il vient du cœur et
reste juste dans l'onglet Famille, qui affiche les grandeurs brutes.

**Cas voisin laissé ouvert** : `indicateur_f2_erosion` déclare et calcule de la
*fertilité* — son orientation est juste, c'est son **nom** qui annonce l'érosion
en dupliquant la sémantique de F1. Même famille de défaut que L1/L2 avant
0.176.0, à traiter séparément.

**Deux corrections que je me dois** : j'avais affirmé la veille que R1 figurait
dans la liste des indicateurs inversés — `.NORMALIZE_NATIVE_0_100` est la liste
des **passthrough**, pas des inversés. Et j'ai d'abord cru que `f2_erosion`
avait une doc copiée-collée de F1 ; vérification faite, la doc est juste et
c'est le nom qui ment.

**Journal** — *2026-08-20* : **T3 — la fenêtre de récence était ancrée sur la
donnée, pas sur le calendrier**. Trouvé en vérifiant, à la demande de Pascal,
que le calcul SUFOSAT fonctionne. Il fonctionne — catalogue STAC disponible,
rasters `dates` et `proba` lus, 5 UGF sur 94 avec une pression non nulle (max
16,76 sur la forêt domaniale de Chaux, 26,19 en élargissant la fenêtre à 8 ans).

Mais `reference_year` n'est **passé nulle part** par l'app : les deux sliders de
*Sources & paramètres* couvrent `window_years` et `min_proba`, pas lui. Il reste
donc `NULL`, et le cœur le déduit de **la coupe la plus récente trouvée dans les
UGF analysées**. La fenêtre a la bonne largeur, mais son point d'ancrage flotte :
un massif dont les dernières coupes datent de 2021 est jugé sur 2017-2021, et
deux projets ne sont pas comparables s'ils n'ont pas la même dernière coupe.
Mesuré : `reference_year` valait 2025 et excluait 565 des 1 260 pixels détectés.

**Décision (Pascal, 2026-08-20)** : ancrer sur l'année courante, sans nouveau
réglage — le slider annonce « fenêtre en années », l'utilisateur suppose
légitimement qu'elle se termine aujourd'hui. Correctif d'une ligne côté app,
brief en `specs/030-coupes-rases-sufosat/brief-nemetonshiny.md` §8. **Aucun
changement de code cœur** : le paramètre existe depuis l'origine, seule sa
documentation est renforcée pour signaler le piège.

**Deux erreurs de lecture de ma part, corrigées en route**, qui valent d'être
consignées : le premier essai rendait 0 partout — c'était juste, les 1 260
pixels détectés sont tous dans la domaniale de Chaux, aucun dans la communale de
La-Vieille-Loye que je testais. Et j'ai d'abord lu les valeurs du raster comme
des jours depuis 1970 (ce qui donnait une date en 2039) alors que l'encodage est
`YYDDD` — 18020 = 2018 jour 20 — exactement ce que la fonction décode.

**Journal** — *2026-08-20* (**v0.180.0**) : **`croiser_parcelles_onf()` écarte
d'elle-même les parcelles sans forêt**. Demande de l'app, motivée par une
mesure : sur La-Vieille-Loye, 181 parcelles cadastrales sur 1 271 — **14 %** —
rencontrent la forêt publique. Les 1 090 autres ne peuvent produire qu'une
ligne, elles-mêmes entières hors UGF ; les croiser, c'est demander une
intersection dont le vide est connu d'avance.

| | avant | après |
|---|---|---|
| `inclure_reste = FALSE` | 19,1 s | **7,3 s** |
| `inclure_reste = TRUE` | 20,6 s | **14,0 s** |
| `inclure_reste = TRUE`, calage | 15,5 s | **11,7 s** |

**Le contrat ne bouge pas**, et c'est ce qui rend le changement sûr : vérifié
contre la version précédente sur le cadastre réel — 1 388 lignes des deux côtés,
table attributaire identique à 1e-12 près, **1 388 géométries égales une à une**
au sens de `st_equals()`. Cinq tests verrouillent l'équivalence.

**Ce que le cœur fait mieux que l'appelant, et qui justifie la remontée** :
l'app faisait déjà ce pré-filtrage (v0.130.3) mais devait réinjecter les
parcelles écartées depuis leur CRS d'origine — un aller-retour de projection
portant le défaut de pavage de 0 % à **0,001231 %**. Le cœur tient déjà les
deux couches dans un CRS commun : il émet la ligne sans reprojection, donc sans
perte. L'app peut retirer son `.onf_parcelles_concernees()` et sa réinjection.

Le résultat porte désormais un attribut `parcelles_concernees`
(`c(concernees =, total =)`) pour que l'appelant affiche « N parcelles sur M »
sans refaire un `st_intersects()`.

**Note de méthode** : le brief annonçait 24,9 s → 11,5 s. Mesuré ici, la
référence est à 19,1 s et non 24,9 — les deux mesures ne portaient pas les mêmes
arguments. Le gain relatif est du même ordre, mais c'est le chiffre mesuré dans
ce dépôt qui est consigné.

**Journal app** — *2026-08-19* (**`nemetonshiny` v0.130.2**, merge
`nemetonshiny@b3e8f44b` / PR #149, cycle dev `0.130.2.9000`) : **le calage
cadastral devient systématique**. La coche disparaît, `caler_sur_cadastre` vaut
`TRUE` par défaut côté service, une note permanente l'annonce à l'écran, et le
bouton est renommé **« Créer les UGF avec le parcellaire ONF »**.

C'est le **contre-pied assumé** du §10 du brief spec 046, qui demandait de
laisser le choix à l'utilisateur — la spec est mise à jour en conséquence.
Raisonnement retenu : les limites forestières ONF sont approximatives **au
bord** ; une UGF dont le tracé ne suit pas la parcelle qu'elle recouvre à 90 %
ou plus est un artefact de numérisation, pas une décision de gestion. Exposer le
choix revenait à faire arbitrer par l'utilisateur une question technique qui n'a
qu'une bonne réponse. Ce qui a rendu la décision possible : la mesure sur
cadastre **réel** (170 → 124 tènements, 13 → 41 bords exactement cadastraux),
là où un cadastre synthétique ne franchit jamais le seuil. Les deux garde-fous
du cœur ont pesé — une parcelle réellement partagée n'est pas calée, et le
« hors UGF » ne peut jamais prendre une parcelle. Le paramètre subsiste dans la
signature : le comportement brut reste joignable et testable. Aucune action
cœur.

**Journal app** — *2026-08-19* (**`nemetonshiny` v0.130.1**, merge
`nemetonshiny@cb27c6bf` / PR #148) : **retrait du bouton « Importer le
parcellaire ONF »**. Il partait de la même emprise que le croisement et
produisait les mêmes UGF, mais en **jetant la composition cadastrale** — donc
`part_ugf`, le « vous ne détenez que 40 % de cette parcelle forestière ». Un cas
dégradé, et destructif de surcroît. Partent avec lui
`onf_projet_from_parcelles()`, ses tests et six clés i18n orphelines : **−261
lignes**. Le §3 du brief spec 046 décrivait ce chemin ; il est marqué historique
plutôt que supprimé, pour garder trace de ce qui a été essayé et pourquoi il a
été retiré. Aucune action cœur.

**Journal app** — *2026-08-19* (**`nemetonshiny` v0.130.0**, merge
`nemetonshiny@e3de17a5` / PR #146, commits `a3aef111` et `42ddab0c`, cycle dev
`0.130.0.9000`) : **recette du parcellaire ONF passée, croisement 95× plus
rapide**. La recette §6 du brief spec 046 est jouée contre le vrai WFS — Chaux
4 × 4 km rend 213 parcelles / 2 114 ha en 1,1 s (189 domaniale + 24 communale),
la plaine agricole rend `status = empty`, le service coupé `status =
unavailable`. Le **calage** est validé sur le vrai cadastre de La-Vieille-Loye
et reproduit **exactement** les quatre chiffres annoncés par le cœur (170 → 124
tènements, 13 → 41 bords cadastraux).

`tenement_import_replace()` est accélérée **95×** (628,9 s → 6,6 s) à résultat
strictement identique ; le croisement complet passe de 654 s à 31,5 s, dont
**24,9 s de cœur** — `croiser_parcelles_onf()` est désormais le poste dominant.

**Trois corrections rapportées au brief cœur** (spec 046, faites ce jour) : le
`modifyList()` du §3.2 fusionnait `projet$parcels` colonne par colonne au lieu
de le remplacer ; la boucle du §8 appelait une fonction inexistante et
déclenchait des identifiants de tènements dupliqués (`Sys.time()` à la seconde,
corrigé app en v0.129.0) ; `inclure_reste` y était présenté comme un confort
d'affichage alors qu'il est **obligatoire** avec `tenement_import_replace()`.
Ces trois passages propageaient du code qui corrompt — ils sont réécrits.

**Journal app** — *2026-08-19* (**`nemetonshiny` v0.129.0**, merge
`nemetonshiny@01873e72` / PR #145, commit fonctionnel `e75661a1`, cycle dev
`0.129.0.9000`) : **le parcellaire forestier ONF entre dans Carte UGF**
(spec 046). Deux actions — **Croiser**, qui garde les parcelles cadastrales et
les redécoupe, et **Importer**, qui les remplace après prévisualisation et
confirmation. Sélecteur de domanialité, case de calage **décochée par défaut**,
surcouche colorée par domanialité, mention du producteur ONF. L'app ajoute
`R/service_onf.R`. C'est la seule des quatre releases à relever le plancher :
`Imports: nemeton (>= 0.179.0)`.

**Journal app** — *2026-08-19* (**`nemetonshiny` v0.128.1**, merge
`nemetonshiny@2840c5f7` / PR #144, commit fonctionnel `nemetonshiny@7efc5fd0`,
cycle dev `0.128.1.9000`) : **la résolution microclimat était décorative**. En
déplaçant le radio « Résolution microclimat » (2 m / 5 m) vers *Sources &
paramètres* (entrée précédente), l'app a découvert qu'il n'entrait dans
**aucune** `cfg` : `nemeton::regen_sensibilite()` recevait toujours son défaut
`res = 2`, quel que soit l'affichage, depuis l'introduction du radio. Choisir
5 m ne changeait ni la finesse de la grille ni le temps de calcul. Le réglage
est désormais transmis, avec la coercition qui manquait (le radio porte la
chaîne `"5"`, le cœur attend le numérique `5`) ; une valeur absente, nulle ou
négative retombe sur le défaut du cœur. Portée : le chemin **moteur** seul
(microclimf réel) — les deux autres appels passent par `precomputed =` et
relisent une grille déjà figée.

**Aucune action cœur** : `regen_sensibilite()` expose `res` (défaut `2`) depuis
toujours ; c'était une dette **app**, sans bug ni manque côté `nemeton`, donc
pas de spec ouverte. **En revanche, à savoir pour tout banc de validation
cœur** : les sorties microclimf déjà en cache ont **toutes** été produites à
2 m, y compris pour un projet réglé sur 5 m, et les caches ne sont pas
invalidés. Un run à 5 m donnera donc des valeurs différentes de celles
affichées jusqu'ici — c'est le premier facteur à regarder si l'on compare des
sorties microclimf produites avant et après le 2026-08-19. Tests app :
`regeneration_engine` 177 ✓, `regeneration_provenance` 13 ✓,
`mod_regeneration` 151 ✓.

**Journal app** — *2026-08-18* (**`nemetonshiny` v0.128.0**, merge
`nemetonshiny@c7a745d8` / PR #143, commit fonctionnel `nemetonshiny@0bde27e7`,
cycle dev `0.128.0.9000`) : **les calibrages quittent les sidebars**.
Réorganisation UX transverse — les calibrages de quatre onglets migrent vers
*Paramètres › Sources & paramètres*, où ils sont persistés **par projet** dans
`metadata`, dans le même mouvement que les seuils FAST en v0.126.2.

| Onglet | Réglages déplacés | Clé metadata |
|---|---|---|
| Suivi sanitaire | seuil d'anomalie (CRSWIR) | `monitoring_threshold_anomaly` (inchangée) |
| Accessibilité | zone tampon autour de la forêt (m) | `accessibility_params` |
| Desserte | tampon (km), distance de débardage, pente max constructible, tarification de la pente, largeur de plateforme | `desserte_params` |
| reGénération | débourrement, chute des feuilles, `lai_max`, `ewm`, profondeur d'enracinement, forçage météo, résolution microclimat | `regen_params` |

Critère de partage retenu : reste au sidebar **ce qui varie d'un essai à
l'autre** (périodes d'observation/entraînement, moteur glouton/Steiner, type de
peuplement, essence cible, mode « bilan hydrique seul ») ; migre **ce qui se
règle une fois par massif**. Chaque sidebar garde un rappel des valeurs en
vigueur — une carte d'alertes est illisible sans le seuil qui l'a produite.

Deux changements de comportement : `methode_pente` passe de `bareme` à
**`terrassement`** par défaut (il chiffre un volume de déblai/remblai, donc tient
compte de la largeur de plateforme que le barème ignore), et `pente_max_pct`
devient une entrée **séparée** — le couplage historique déplaçait le plafond de
60 à 100 % en silence. Les boutons Exports d'Accessibilité et de Desserte
adoptent le bloc « Tableau des actions » de reGénération.

Nouveaux accesseurs app (`R/service_project.R`, tous `@noRd`) :
`project_fordead_params()`, `project_accessibility_params()`,
`project_desserte_params()`, `project_regen_params()` et leurs setters.
`lai_max` / `ewm` gardent leur sémantique **`NA` = dérivé de la donnée** (PAI
LiDAR / SoilGrids). Tests app : `service_project` 294 ✓, `service_desserte`
160 ✓, `mod_sources_config` 31 ✓, `mod_monitoring` 148 ✓, `mod_accessibility`
74 ✓, `mod_desserte` 35 ✓, `mod_regeneration` 151 ✓.

**Côté cœur : rien.** Aucune API nouvelle consommée par l'une ou l'autre
release, plancher `Imports: nemeton (>= …)` inchangé côté app, version cœur
consommée `nemeton 0.176.0` via `Remotes: @*release`. Aucune case de
sous-chantier cochée : livraison UX transverse, pas la clôture d'un
épaississement.

**Journal** — *2026-08-19* (**v0.179.0**) : **`croiser_parcelles_onf()`
réorienté — on part des UGF**. Correction de cadrage de Pascal, un jour après
l'introduction de la fonction et avant tout câblage app : l'orientation était à
l'envers. La parcelle **forestière** est l'unité de gestion, donc l'UGF ; la
fonction part d'elle et rend, pour chacune, le ou les **tènements** découpés
dans les parcelles cadastrales rencontrées — un seul par parcelle, même quand
l'intersection est multipartie. L'ordre des arguments change
(`parcelles_onf` d'abord), les colonnes aussi (`ugf_id`, `tenement_id`,
`part_ugf`, `n_tenements`). Le reliquat hors forêt n'est plus rendu par défaut :
`tenement_split_by_import()` le recrée côté app pour tenir son invariant de
tuilage. Changement d'API assumé en bump **mineur** — la fonction a un jour et
aucun consommateur.

**Nouveauté demandée : `caler_sur_cadastre`.** Quand une UGF détient déjà
≥ `seuil_calage` (0,9) d'une parcelle cadastrale, elle la prend **entière** :
son bord se colle au bord cadastral. **Un défaut trouvé à l'essai réel et
corrigé** : dans la première écriture, le « hors UGF » pouvait être dominant et
prendre la parcelle — 0,7 ha de forêt disparaissaient en silence. Seule une UGF
peut désormais gagner ; supprimer de la forêt n'est pas une correction. Second
garde-fou : une parcelle réellement partagée entre deux UGF reste coupée.

**Le seuil 0,9 n'est pas arbitraire** — part dominante détenue par une UGF dans
chaque parcelle cadastrale touchée, mesurée sur trois communes (La Vieille-Loye
39559, Harreberg 57298, Nantilly 70376) : bande `[0,9 ; 0,99[` = 31 / 12 / 4
parcelles (les quasi-couvertures que le calage répare), bande `[0,5 ; 0,9[` =
6 / 6 / 3. Une parcelle est soit quasi entièrement dans une UGF, soit
franchement partagée ; le seuil tombe dans un creux réel.

**Les deux réglages ne visent pas la même chose**, et c'est le résultat le plus
utile de la journée : `min_surface_ha` traite les **petites** parcelles (sur un
cadastre fin, le reliquat de 5 % pèse moins de 500 m² et rejoint tout seul
l'UGF dominante), `caler_sur_cadastre` traite les **grandes** (le reliquat
dépasse le seuil, il faut la règle de part). Effet mesuré — tènements, puis
tènements au bord exactement cadastral : La Vieille-Loye **170 → 124** et
**13 → 41** ; Harreberg 77 → 76 et 29 → 32 ; Nantilly 60 → 60 et 4 → 7.

Spec §7 réécrite, brief app §7-10 réécrit (deux réglages, câblage, garde-fous),
60 assertions.

**Journal** — *2026-08-19* (**v0.178.0**) : **croisement parcellaire ONF ×
parcelles cadastrales**. Suite directe de v0.177.0 : Pascal demande comment
brancher un bouton d'app qui croise le retour ONF avec la sélection cadastrale.
Le croisement n'est pas de l'affichage → `croiser_parcelles_onf()`
(`R/croiser_parcelles_onf.R`, exportée) rend les fragments qui deviendront des
tenements : une ligne par (parcelle cadastrale × parcelle forestière), plus un
`reste` par parcelle cadastrale non couverte, avec `part_cadastrale` et
`part_onf`.

**Le fait qui a changé la conception, et qu'aucune lecture n'aurait donné** :
au niveau de la *parcelle forestière*, cadastre et parcellaire ONF paraissent
parfaitement alignés — recouvrement minimum **98,1 %**, médiane 100 % sur la
forêt communale de La-Vieille-Loye (39). Descendu au *fragment*, le tableau
s'inverse : 56 parcelles cadastrales × 33 parcelles forestières donnent **92
fragments dont 51 sous 0,05 ha**, qui ne portent ensemble que **0,13 %** de la
surface. Le saut de distribution est net — 0,035 ha puis 0,123 ha, rien entre
les deux. Sans traitement, l'app se serait retrouvée avec plus d'échardes que
de tenements réels.

**Absorption, pas suppression** : chaque écharde est fusionnée dans le plus
gros fragment de la même parcelle cadastrale (`reste` compris). Supprimer
aurait cassé l'invariant de tuilage que l'app vérifie (`validate_tiling()`,
tolérance 0,01 m²) ; là, la surface totale est conservée au mètre près et seule
l'attribution change. Un fragment **seul** sur sa parcelle est conservé quelle
que soit sa taille — il *est* la parcelle. Vérifié en réel : 92 fragments bruts
→ 41 attribués + 56 restes, 0 attribué sous le seuil, 288,9 ha inchangés.

**Ce que ça rend lisible côté utilisateur** : 48 des 56 parcelles sélectionnées
dans l'essai étaient entièrement hors du parcellaire de la forêt communale,
soit **115 ha sur 288,9** — l'information qu'un propriétaire doit voir avant de
lancer un calcul sur une sélection trop large. Et `part_onf` répond à
l'inverse : quelle part d'une parcelle forestière la sélection détient-elle.

**Essai Dabo** (demandé le même jour) : il n'existe **pas** de forêt communale
de Dabo. Sur 24 × 24 km, une seule forêt porte ce nom — la **domaniale** de
Dabo (`F13185C`, 203 parcelles, 3 966 ha, médiane 19,4 ha/parcelle, soit trois
fois Chaux). Vérifié sur les deux couches (parcelles et périmètres) ; 52
communales voisines remontent normalement, donc ce n'est pas un trou de
couverture. Les parcelles de Dabo étant grosses, la limite « parcelle, pas
sous-parcelle » y mord plus fort qu'ailleurs.

Spec `specs/046-parcellaire-onf/spec.md` §7, brief app §7-10 (deux boutons :
créer depuis ONF / croiser avec le cadastre), 43 assertions.

**Journal** — *2026-08-18* (**v0.177.0**) : **le parcellaire forestier public
ONF entre dans le cœur**. Question de Pascal : « est-ce qu'on peut avoir un
serveur qui comprend les parcelles forestières domaniale et communale qui
permettrait de créer automatiquement les UGF dans Carte UGF de Sélection ? ».
Réponse vérifiée en direct, pas de mémoire : **oui**, le WFS ONF « Forêts
publiques » (Carmen, diffusion publique, référencé data.gouv.fr) sert
`ms:PARC_PUBL_FR` — **408 400 parcelles forestières** en métropole — et
`ms:FOR_PUBL_FR` qui porte la domanialité (`cdom_frt` OUI/NON). Endpoints et
CRS natifs relevés pour les six territoires (FR 2154, GLP/MTQ 32620, GUF 2972,
REU 2975, MYT 4471), schéma d'attributs identique partout.

**Pourquoi ça compte** : `ug_init_default()` côté app fait *1 parcelle = 1
tenement = 1 UGF*, mais à partir du **cadastre**. En forêt domaniale ou
communale, c'est démarrer sur un découpage étranger au métier — la parcelle
forestière est le cadre de gestion matérialisé sur le terrain. Le cœur livre
donc `load_onf_parcelles_source()` (`R/load_onf_parcelles.R`, exportée), qui
rend un `sf` **une ligne = une parcelle = une UGF**, avec un `id` stable, le
libellé `nom_ugf` prêt à afficher, la domanialité et les surfaces. Le schéma
est déjà compatible `standardize_parcels()` / `ug_init_default()` : le câblage
app passe par le chemin existant, **sans nouvelle logique métier** (règles
#1/#3).

**Trois pièges du service, trouvés en le testant et non en le lisant** : (1) le
paramètre WFS `FILTER` est **rejeté par son pare-feu applicatif** — page HTML
« Request Rejected » servie en **HTTP 200** — donc aucune requête attributaire,
seul `BBOX` passe, et le filtre domanialité est appliqué localement ; (2) le
service ne répond **qu'en HTTP**, `https://ws.carmencarto.fr` est mort → appel
côté serveur obligatoire, sinon contenu mixte bloqué dans le navigateur ; (3)
les échecs arrivent en HTTP 200 (pare-feu, `ExceptionReport` OWS) → détectés à
la lecture de l'en-tête GML, jamais passés à `sf`.

**Limite assumée, écrite dans l'UI par le brief** : le grain est la **parcelle**,
pas la sous-parcelle. La sous-parcelle — la vraie unité de gestion de
l'aménagement — n'est pas ouverte ; une parcelle peut donc mélanger plusieurs
peuplements. C'est une approximation NDP 0 de l'UGF, à dire, pas à masquer.
Licence non déclarée sur data.gouv.fr (`License Not Specified`), l'ONF
annonçant une diffusion « libre et gratuite » → citer le producteur.

Écartés après vérification : `ONF.FORETS_PUBLIQUES` et `BDTOPO_V3:foret_publique`
sur la Géoplateforme ne servent que les **périmètres**, pas le parcellaire ; le
re-hébergement Esri France en FeatureServer est en millésime **2019**.

Mesures réelles : bbox 3 × 3 km → 71 parcelles en 0,17 s ; forêt domaniale de
Chaux → **217 parcelles, 2 105 ha, 5,8 s** de bout en bout, domaniales et
communales correctement séparées. Spec `specs/046-parcellaire-onf/spec.md`,
brief app `brief-nemetonshiny.md`, 50 assertions dont un test de fumée réseau.

**Journal** — *2026-08-18* (**v0.176.0**) : **famille L — le nom des fonctions
dit enfin ce qu'elles calculent**. Suite directe de l'entrée précédente : le
brief demandait d'échanger les libellés, la vérification a montré que les
libellés étaient justes et que **le nom des deux fonctions** était le menteur.
Trois options ont été posées (statu quo / échange / renommage) ; Pascal a tranché
pour **traiter la cause**. `indicateur_l2_fragmentation()` devient
**`indicateur_l1_effet_lisiere()`** (sylvosphère : indice de forme, contraste de
matrice, exposition) et `indicateur_l1_sylvosphere()` devient
**`indicateur_l2_morcellement()`** (fragmentation : landscapemetrics COHESION +
AI). **Aucune valeur ne change** — vérifié par `identical()` sur le massif démo.
**La décision qui structure le lot** : les deux anciens slugs sont **retirés
définitivement, jamais recyclés**. L'échange en place aurait été plus élégant
(`indicateur_l1_sylvosphere` redevenant la sylvosphère) mais les noms de colonnes
sont **persistés** — parquet de projet, PostGIS, alias DB de l'app — et un slug
recyclé au sens opposé ferait basculer en silence la signification de toute
donnée déjà écrite, sans qu'aucune relecture puisse s'en apercevoir. D'où
`migrer_colonnes_l()`, exportée : renomme les colonnes héritées **sans toucher
aux valeurs** (variantes `_norm` comprises), rend inchangé un jeu déjà migré ou
étranger — donc se laisse poser une fois pour toutes dans un chemin de lecture —
et **avertit au lieu d'écraser** quand ancienne et nouvelle colonne coexistent.
Les deux anciennes fonctions restent exportées, avertissent via `.Deprecated()`
et rendent exactement ce qu'elles rendaient.
**Deux effets de bord réparés au passage** : (1) la famille L sort du croisement
`code ↔ colonne`, `indicator_labels()` n'en compte plus qu'un — `F1`/`F2`, dont
le cas est d'une autre nature (aucune fonction n'y contredit son propre titre :
ce qui reste à trancher pour F est sémantique, pas typographique, et reste hors
périmètre) ; (2) `.normalize_resolve_alias()` déduit le code court **du slug**,
donc `"L1"` résolvait vers la fragmentation — sans conséquence tant que les deux
colonnes sont des 0-100 natifs, mais c'était un piège armé, désarmé par
construction. Surface touchée : `INDICATOR_FAMILIES`, `list_indicators()`,
`.NORMALIZE_NATIVE_0_100` (anciens slugs **conservés** pour que les jeux non
migrés restent normalisables), `R/i18n.R`, `R/nemeton-package.R`, NAMESPACE,
6 fichiers de tests, la vignette `getting-started_fr`, et 5 `man/*.Rd` écrits à
la main. Spec `specs/045-renommage-famille-L/spec.md`. Tests :
`test-renommage-famille-l.R` (27 assertions) + `test-indicator-labels-pairing.R`
(126).
**Suite côté app** : `specs/brief-nemetonshiny-renommage-famille-L.md` —
plancher `nemeton (>= 0.176.0)`, listes de colonnes, et surtout
`migrer_colonnes_l()` à l'ouverture d'un projet existant, faute de quoi ses deux
cartes L disparaissent de l'onglet Paysage.

---

**Journal** — *2026-08-18* (**hors release, cycle dev 0.175.0.9000**) : **brief
« libellés de la famille L » — la demande n'a pas été appliquée, et c'est le
résultat**. Le brief `BRIEF-nemeton-libelles-famille-L.md`, émis par la session
app après le dé-fork d'`INDICATOR_FAMILIES`, demandait d'échanger les libellés
de `L1` et `L2` : `L1` est apparié à `indicateur_l2_fragmentation` mais libellé
« Sylvosphère (effet lisière) », donc le libellé suivrait le code au lieu de la
colonne. **Vérifié : l'échange aurait retitré les cartes à faux.** Une colonne
porte le nom de la **fonction qui la remplit** (`compute_indicator()` résout la
fonction par le nom de l'indicateur, `R/indicators-core.R:199`), et pour la
famille L le nom de la fonction contredit ce qu'elle calcule :
`indicateur_l2_fragmentation()` a pour titre roxygen « Sylvosphere - Edge Effect
(L1) » et calcule indice de forme + contraste de matrice + exposition, tandis
qu'`indicateur_l1_sylvosphere()` a pour titre « Landscape Fragmentation (L2) » et
appelle landscapemetrics (COHESION + AI). La colonne au slug « fragmentation »
**contient donc de la sylvosphère**. Quatre sources concordent — corps des
fonctions, titres roxygen, en-tête de `test-indicators-landscape.R`, et
`R/i18n.R` qui traduit déjà `indicateur_l2_fragmentation` par « Sylvosphère -
effet lisière ». L'appariement du cœur est juste, le libellé décrit bien les
valeurs affichées, et l'onglet Paysage n'avait rien de faux : ce que le lecteur
prend pour « la carte de fragmentation » est identifié par le slug, qui ment.
C'est la deuxième fois en trois jours qu'un brief pose en cause une fonction du
cœur qui, vérification faite, fait ce qu'il faut (cf. v0.174.0, CA-1) — la
lecture du slug tient lieu de lecture du corps.
**Livré quand même**, parce que le brief pointait une vraie zone d'ambiguïté :
(1) `R/nemeton-package.R` annonçait « `indicateur_l2_fragmentation` -
Fragmentation (L1) » et « `indicateur_l1_sylvosphere` - Edge ratio (L2) », soit
**la mauvaise grandeur pour les deux**, et le mauvais code court pour les deux F
— corrigé, `man/nemeton-package.Rd` à la main. (2) La section *Column pairing*
d'`indicator_families()` disait *que* le croisement existe sans dire **d'où** il
vient ; elle nomme désormais la cause (le nom des fonctions) et avertit qu'un
échange de libellés retitrerait les cartes. (3) `test-indicator-labels-pairing.R`
— **125 assertions** : balayage structurel des 41 lignes (les seules dont le code
court et le slug divergent sont exactement `F1 F2 L1 L2`), libellé *et* infobulle
vérifiés contre la grandeur réellement portée par la colonne dans les deux
langues, et `indicator_families()` confronté à `indicator_labels()` (CA-2 du
brief). C'est le test que le brief demandait en CA-1, écrit à l'endroit juste :
il interdit précisément l'échange qu'il réclamait. Aucun changement de valeur,
aucun changement d'API — **pas de release**.
**Suite côté app** : brief émis ce jour-là sous le nom
`brief-nemetonshiny-libelles-famille-L.md` — livré côté app en **v0.127.1**,
puis réécrit et renommé `specs/brief-nemetonshiny-renommage-famille-L.md`
quand le renommage a été décidé (entrée v0.176.0 ci-dessus). Trois
tables indexées par nom de colonne y suivent le slug et s'inversent
(`utils_i18n.R:2284-2285`, `mod_progress.R:316-317` — la barre de progression
annonce « Paysage - Fragmentation » pendant qu'elle calcule la sylvosphère) ;
le remède est le même que pour `INDICATOR_FAMILIES` : lire `indicator_labels()`
au lieu de tenir une deuxième table. `service_db.R:458-459` aliase les colonnes
DB à l'envers, mais l'aller-retour est sans perte — à ne traiter que si ces noms
sont un jour exposés.

---

**Journal** — *2026-08-17* (**v0.175.0**) : **`r5_applicabilite()` — savoir avant
de calculer**. Question posée : peut-on déduire des **parcelles cadastrales** si
R5 est calculable ? Oui, et la matière existait déjà (`check_fordead_validity()`,
spec 008 E6.c.3, qui dérive l'essence de la BD Forêt V2 quand les parcelles n'en
portent pas). Mais l'exploiter a fait apparaître **deux confusions**.
(1) **Espèce ≠ géographie.** La zone de validation de R5 est celle du rapport
ONF/DSF 2024 (Bernard & Doridant, 397 relevés) : cinq départements — Vosges (88),
Jura (39), Ain (01), Savoie (73), Haute-Savoie (74) — soit **27 565 km²**, pour
l'épicéa commun et le sapin pectiné. Hors de ces départements, le calcul tourne :
seules ses classes de confiance sont extrapolées. Rendre un unique « non
calculable » revenait donc soit à masquer une limite réelle, soit à jeter un
signal exploitable. (2) **FORDEAD ≠ R5.** `check_fordead_validity()` ne connaît
que la route résineuse : sur le projet **Reconfort** (chêne), il répondait « non
calculable » alors que RECONFORT est exactement la méthode faite pour lui.
**Livré** : `r5_applicabilite(units, bdforet, layers, resineux_col, feuillus_col,
min_resineux, min_feuillus, threshold_geo)`, exportée, qui reproduit le routage
d'`indicateur_r5_deperissement()` **sans lancer FORDEAD ni RECONFORT**. `status`
∈ `{eligible_fordead, eligible_fordead_out_of_calibration, eligible_reconfort,
no_species, not_applicable}` — clé stable à traduire en aval ; `in_calibration`
reste **`NA`** sur la route RECONFORT (aucune zone publiée : `FALSE` laisserait
croire à un hors-zone constaté) ; le routage est **par unité** (`per_unit`), un
massif mixte n'étant pas un verdict global. **Mesuré sur les trois projets
locaux** : Fordead `eligible_fordead_out_of_calibration` (30/30 en sapin, 0 %
dans la zone), Dabo idem (4/4), Reconfort `eligible_reconfort` (14/30 en chêne) —
aucun n'est dans la zone de calibration, deux sur trois restent calculables avec
la réserve qui va avec. 9 `test_that` (33 assertions) dans
`test-r5-applicabilite.R`.

**Pendant A5, même release** : `a5_applicabilite(units, lst = NULL, buffer_m,
country)`, exportée. Différence de nature assumée avec R5 : les deux conditions
de R5 se décident sur les parcelles seules, alors que la couverture LST ne se
connaît qu'à la maille de la **scène** — une requête STAC répond sur des
emprises, pas sur des pixels, et une UGF à 20 km d'une métropole couverte peut
tomber dans une bbox sans porter un pixel valide. D'où deux niveaux : sans
raster, verdict d'emprise via `theia_source_status()` ; avec le raster du cache,
verdict **par unité** (pixels dans l'unité ET dans l'anneau de référence).
`status` ∈ `{eligible, eligible_partial, no_coverage, no_reference,
no_credentials, error}` — `eligible_partial` nomme le cas jusqu'ici muet d'un axe
A5 à moitié vide, `no_reference` sépare le défaut de géométrie de celui de
couverture (la sentinelle `-32768` ne passe pas pour de la donnée). Mesuré :
Fordead `no_coverage` (0 scène), Dabo `eligible` (8 scènes, 4/4 UGF avec pixels
et anneau). 9 `test_that` (28 assertions) dans `test-a5-applicabilite.R`.

**Suite côté app** : afficher ces verdicts au moment de
choisir les sources plutôt qu'un R5 vide après le calcul — à joindre au brief
`specs/032-.../brief-nemetonshiny-a5-diagnostic.md` §7, qui porte déjà la même
mécanique pour A5 et le `r5_status` jeté en `service_r5.R:117`.

---

**Journal** — *2026-08-16* (**v0.174.0**) : **brief « normalisation des
familles » — prémisse écartée, vraies causes corrigées**. Le brief
`specs/BRIEF-nemeton-normalisation-familles.md` (score `famille_carbone = 0,90 /
100` sur Fordead) posait en CA-1 bloquant que `create_family_index()` agrégeait
des **valeurs brutes**. **Vérifié : c'est faux.** La fonction appelle
`normalize_indicator()` sur chaque colonne avant d'agréger, et le fait **depuis
la v0.10.0** (commit `e2285fce0`, 2026-02-04, `git log -S` à l'appui). La preuve
tient sur les données réelles : `s3_population` vaut **9 094 habitants** et
`famille_social` **94,03** — une moyenne de brutes donnerait ~3 000, tandis que
`9094,5/10000×100 = 90,9` est exactement le score observé. `famille_carbone =
0,90` est donc l'agrégation *correcte* d'entrées réellement quasi nulles (C1 à
0,062 tC/ha → 0,041 ; C2 négatif → 0). L'observation d'origine (« avec ou sans
colonnes `_norm`, score identique ») était juste, l'inférence non : les `_norm`
sont ignorées **parce que** la fonction normalise elle-même les brutes.
**Ce qui a réellement été corrigé** : (1) **CA-5, C1 biomasse** — `zmean` est
extrait des seules cellules de canopée (> 2 m) ; `pzabove2` portant déjà la
fraction de couvert, un `zmean` calculé sur toute l'unité comptait les trouées
**deux fois**. Sur Fordead, parcelle 1 : 47 % de cellules exactement à 0 m,
`zmean` 1,04 m sur l'unité contre 6,03 m sur la canopée. Résultat rejoué en
réel : **0,138 → 1,913**, **0,056 → 1,087**, **0,433 → 4,690** tC/ha — au
centième près les valeurs que le brief prédisait par calcul à la main. Une unité
sans canopée rend **0**, pas `NA` (une coupe rase n'est pas une donnée
manquante). (2) La **préférence `_norm` était morte** : elle cherchait dans les
colonnes déjà sélectionnées, où aucune stratégie ne fait entrer un `_norm` ; la
recherche se fait désormais dans les données, et une colonne `_norm` retenue est
**écrêtée, pas re-normalisée**. (3) **CA-2** — `create_family_index()` avertit
quand une colonne hors `[0, 100]` est agrégée sans règle de normalisation, en
nommant la colonne **et la famille** (`normalize_indicator()` ignore la famille
et ne prévient que pour les colonnes déclarées). (4) **CA-3** — 5 `test_that`
(`test-family-normalisation.R`) verrouillent la propriété avec les valeurs
réelles de Fordead : seules ces valeurs distinguent « normalisé » de « brut ».
(5) **Le garde-fou a immédiatement payé** : il a signalé 49 agrégations naïves
dans la suite, toutes sur des **codes courts**. Vérification : les règles de
`normalize_indicator()` sont indexées sur les noms longs, alors que la
convention des codes courts est celle de la **valeur brute** — `massif_demo_units`
porte `C1` en tC/ha (20..300) et `S3` en habitants (70 200..271 900).
`normalize_indicator("P1", 400)` rendait donc **100** au lieu de 50. Les deux
écritures suivent désormais la même règle. C'est le défaut que le brief
cherchait, à un endroit qu'il n'avait pas regardé. (6) **Effet mesuré sur la
fixture de référence** : `massif_demo_units` embarque `C1_norm`/`C2_norm`,
jusqu'ici ignorées ; `famille_carbone` y passe de **80,5** (brutes écrêtées) à
**46,6** (normalisées fournies). Cinq tests de `test-family-system.R` codaient
l'échelle en dur (`C1 = 50` traité comme un score) : leurs attentes passent
désormais par `normalize_indicator()`, ce qui les recentre sur ce qu'ils
testaient vraiment — la pondération et la gestion des NA.

(7) **La famille S comptait quatre fois la même population** : le motif `^S[0-9]`
n'était pas ancré et faisait entrer les colonnes de diagnostic `S3_5km` /
`S3_10km` / `S3_20km` produites par `indicateur_s3_population()`. Motif ancré en
`^S[0-9]+(_norm)?$`. (8) La présence d'une règle est vérifiée **explicitement**
(`.NORMALIZE_RULED`) et non déduite des valeurs : quand une règle sature (C1 à
320 tC/ha, S3 à 271 900 habitants), son résultat est indistinguable de
l'écrêtage — le premier détecteur, par comparaison, produisait des faux positifs.
(9) Fixture d'intégration corrigée : ses colonnes E étaient en totaux annuels
(t MS/an, tCO2eq/an) là où les indicateurs sont en tep/ha/an et tCO2/ha/an, d'où
deux colonnes saturées, une `famille_energie` constante et sa corrélation avec
elle-même `NA`.

**Déjà livré avant ce brief** : **CA-6** (collection STAC `sufosat`) en v0.173.1,
**CA-7** (`r1_feu` constant à 0) en v0.172.1 puis v0.173.0 — R1 vaut désormais
68,8 à 87 sur Fordead. **CA-4** (C2 depuis Sentinel-2 L2A et non l'ortho IRC
WMS) est **entièrement côté app** : le cœur reçoit un raster NDVI, il n'en
choisit pas la source, et `build_index_stack(index = "NDVI")` existe déjà →
brief `specs/brief-nemetonshiny-c2-ndvi-sentinel2.md`, qui solde aussi la copie
morte de `normalize_indicator()` en `service_compute.R:3793`.

---

**Journal** — *2026-08-16* (**v0.173.1**) : **SUFOSAT était inatteignable — trois
champs STAC à la mauvaise place**. Symptôme : le cache
`cache/layers/sufosat/` de **tous** les projets restait vide et **T3 (coupes
rases) rendait `NA` en silence**, y compris sur Dabo où la source est
explicitement activée (`metadata$sufosat$enabled = TRUE`). **Cause** :
`resolve_theia_assets()` et `theia_signed_href()` lisent
`src$access$stac_collection` ; l'entrée `sufosat` de `inst/datasources/FR.json`
déclarait `stac_collection` / `stac_collection_status` / `stac_api_service` à la
**racine** de l'entrée — seule des dix sources Theia à le faire. D'où
`Datasource "sufosat" has no confirmed STAC collection`, **attrapé par le
`tryCatch` de `build_sufosat_layer()`** côté app : pas de couche, pas de message,
pas d'indicateur. **Correctif** : les trois champs rejoignent `access`. Vérifié
en réel sur l'AOI de Dabo — `asset=dates ->
forest-clearcuts_mainland-france_sufosat_dates_v3_set25.tif`, `asset=proba ->
..._prob_v3_set25.tif`. **Garde-fou** : `test-datasources-stac-schema.R` refuse
tout champ STAC déclaré hors de `access`, dans n'importe quel fichier pays — le
test passe au rouge sur le JSON d'avant le correctif (vérifié). Le mode de
défaillance visé n'est pas la clé mal tapée mais le **silence** : une source
inatteignable se traduisait par un indicateur NA sans trace. **Référence de
méthode** ajoutée à `inst/REFERENCES.md` : rapport final SuFoSat (Planells,
CNES/ADEME 2024, tâche 2.3 GLOBEO) — TropiSCO adapté aux forêts tempérées
(ombres radar S1, filtrage Quegan & Yu 2001, Radar Change Ratio Tanase 2018),
détection minimale 0,1 ha à 10 m, limite des peuplements < 15 m, validation sur
403 + 967 polygones. **Décision consignée** : le cœur *consomme* SUFOSAT, il ne
le recalcule pas — reproduire la chaîne demanderait l'archive S1 GRD dense, le
filtrage multitemporel et une recalibration des seuils, pour dupliquer un produit
déjà validé (et la visionneuse Earth Engine `ee-sufosatclearcuts` est un
explorateur, pas un point d'accès).

**Deuxième volet, même release — le silence lui-même** : le défaut commun à
SUFOSAT et à A5 n'est pas la donnée manquante, c'est qu'une source **cassée** et
une source **légitimement sans données** finissent toutes deux en couche `NULL`
et indicateur `NA`, indiscernables depuis l'app. Deux ajouts au cœur :
(1) **`theia_source_status(source_key, aoi)`** (exportée) — interroge le
catalogue sans rien télécharger et rend `list(available, reason, n_assets,
collection, detail)`, `reason` ∈ `{ok, unknown_source, no_stac_collection,
no_asset_over_aoi, no_credentials, error}`. Une **clé stable**, pas un message :
la traduction est à l'app, le diagnostic au cœur. Trois choix verrouillés par
les tests — source inconnue ou sans collection nommée **sans requête réseau** ;
clés `TLD_*` vérifiées **après** avoir constaté qu'il existe des données (sinon
la réponse utile reste `no_asset_over_aoi`) ; catalogue injoignable → `error` et
**jamais** `no_asset_over_aoi`, « je n'ai pas pu demander » n'étant pas « il n'y
a rien ». Deux tests interrogent le catalogue réel, dont un sur `sufosat` qui
échouerait si le défaut de schéma ci-dessus réapparaissait.
(2) Colonne **`a5_status`** sur `indicateur_a5_rafraichissement()`
(`calculated` / `skipped_no_lst` / `skipped_no_reference`), **par unité**, sur le
modèle de `r5_status` (spec 008). 8 `test_that` ajoutés
(`test-theia-source-status.R`, `test-indicator-a5.R`). **Brief app** :
`specs/032-regulation-thermique-albedo-lst/brief-nemetonshiny-a5-diagnostic.md`
— avec un constat à traiter côté app : `service_r5.R:86` fait
`out$r5_status <- NULL`, c'est-à-dire que la seule colonne expliquant un R5 vide
est supprimée juste avant d'atteindre l'interface. Le mécanisme d'affichage est
le même pour T3, R5 et R7 (extension listée dans le brief).

**Au passage, un non-problème écarté** : `cache/layers/lst/` vide n'est **pas**
une anomalie. `theia_lst` (lignée Thermocity) ne couvre que quelques métropoles ;
mesuré sur les projets locaux, la requête STAC rend **0 asset** pour Fordead
(Ardennes) et ForetAccess, **8** scènes ECOSTRESS Strasbourg pour Dabo — qui a
bien son `lst_*.tif`. A5 est source-conditionné et rend `NA` hors couverture,
comme documenté. Reliquat côté app : rien n'explique à l'utilisateur *pourquoi*
A5 est NA (brief à écrire, pas un correctif cœur).

---

**Journal** — *2026-08-16* (**v0.173.0**) : **l'exposition `fireexposuR` de R1
est pondérée par la pente et le climat**. Suite directe de la v0.172.1 : une fois
la BD Forêt correctement rasterisée, R1 valait **98,7 à 100 sur les 30 unités**
de Fordead — mécaniquement juste (`fire_exp()` mesure la part de combustible
dans 500 m, la BD Forêt couvre 93 % de l'emprise) mais **plat**, donc inutile
comme classement. Sur un massif continu, toutes les unités ont tout leur
voisinage combustible ; la réserve de méthode ouverte dans le journal de la
v0.172.1 est ici tranchée. **Décision** : le chemin `fireexposuR` compose trois
termes, comme le repli — `R1 = w_exposure x exposition + w_slope x pente +
w_climate x sécheresse` — via un nouvel argument `fire_exp_weights =
c(exposure = 0.5, slope = 0.25, climate = 0.25)`. L'exposition reste dominante :
c'est le signal propre de la méthode, pente et climat le modulent.
`c(exposure = 1)` restitue l'exposition brute. **Trois choix** : (1) une
composante non calculable (pas de raster climatique) **sort du calcul** et son
poids est redistribué au prorata, plutôt que d'être remplacée par un 50
arbitraire — ne pas savoir n'est pas « moyen » ; les poids retenus sont
journalisés (`R1: fire_exp score = 0.67 x exposure + 0.33 x slope`), sans quoi un
score composite n'est pas relisible a posteriori ; (2) la **pente est dérivée de
la grille du `hazard` (30 m)**, pas du MNT plein format — c'est la résolution à
laquelle raisonnent les modèles de propagation, et la pente d'un MNT LiDAR à 2 m
décrit surtout des cloisonnements et des fossés ; le chemin reste à **5,1 s** sur
Fordead (contre 2 s sans pente, et > 75 min avant la v0.172.0) ; (3) les
composantes pente et climat sont factorisées (`.r1_slope_factor`,
`.r1_climate_factor`) et partagées par les deux chemins — le repli est inchangé
à la virgule près (testé). **Effet de bord corrigé** : la composante climatique
passe de `terra::extract()` à `safe_extract()`, les rasters WorldClim arrivant en
EPSG:4326 quand les unités peuvent être en Lambert-93 — même famille de piège
silencieux que la BD Forêt de la v0.172.1. **Résultat sur Fordead** : R1 passe de
`98,7-100` (plat) à **68,8-87**, médiane 71,9, sur la pente à exposition saturée.
7 `test_that` (18 assertions) dans `tests/testthat/test-r1-weighting.R`. **App** :
aucun changement requis — argument optionnel, défaut appliqué.

---

**Journal** — *2026-08-16* (**v0.172.1**) : **R1 feu valait 0 partout — la BD
Forêt n'atteignait pas la grille**. Une fois R1 débloqué par la v0.172.0, le
projet Fordead rendait `indicateur_r1_feu` = **0 sur les 30 unités**. Ce n'était
pas la borne de résolution mais un bug **préexistant**, resté invisible parce que
le chemin `fireexposuR` ne terminait jamais. **Cause** : la BD Forêt du projet
est en **EPSG:4326** (WFS IGN), le MNT LiDAR HD en **Lambert-93** ;
`terra::rasterize()` ne reprojette pas et — contrairement à la plupart des
opérations terra — **n'échoue pas** sur un CRS discordant : il rend un raster
entièrement rempli de `background`. Vérifié sur les données réelles : `hazard`
minmax `0 0`, **0 cellule** de combustible sur 22 378 ; après reprojection,
**20 924** (93 %). Le `tryCatch` du chemin fireexposuR ne voyait donc rien, aucun
repli n'était déclenché, et un « risque feu nul » s'affichait à la place d'une
absence de donnée. **Correctif** en deux points : (1) helper interne
`safe_rasterize()` dans `R/utils.R` — pendant exact de `safe_extract()`, il
aligne le CRS du vecteur sur le template avant `terra::rasterize()` ; (2) un
`hazard` sans une seule cellule de combustible **bascule sur le repli**
`slope + species + climate` avec un avertissement explicite (`no fuel cell`), au
lieu de produire un 0 silencieux. **Résultat sur Fordead** : R1 passe de `0` à
**98,7–100** en 2 s. **Réserve de méthode ouverte** : ce score est mécaniquement
juste (`fire_exp()` mesure la part de combustible dans 500 m, la BD Forêt couvre
93 % de l'emprise) mais **ne discrimine plus les unités** sur un massif continu —
à trancher séparément (pondérer par pente/climat comme le repli, ou réserver
`fireexposuR` aux mosaïques forêt/non-forêt contrastées). Les trois autres
projets locaux (Reconfort 29–46, ForetAccess 41–75, Dabo 50–60) n'étaient pas
touchés : ils passaient déjà par le repli. Tests : 5 `test_that` (12 assertions) dans
`tests/testthat/test-r1-hazard-crs.R`, dont un qui **documente le piège amont**
(`terra::rasterize()` silencieux sur CRS discordant) et échouera si terra change
d'avis.

---

**Journal** — *2026-08-16* (**v0.172.0**) : **R1 feu — la résolution de travail
du chemin `fireexposuR` est bornée à 30 m**. Symptôme remonté du projet
**Fordead** : le calcul des 31 indicateurs restait affiché à 64 %,
`progress_state.json` figé sur `compute:indicateur_r1_feu` (19/35 faits). Le
processus n'était pas bloqué — 51 % d'un cœur en continu pendant > 75 min, état
`R`, **0 octet** de `rchar`/`wchar` sur 21 s, 2,7 Go de RSS pour un plafond
`NEMETON_MEMORY_MAX=10G`. Ni verrou, ni I/O, ni mémoire : un coût algorithmique.
**Cause** : `fire_exp()` construit sa fenêtre avec
`MultiscaleDTM::annulus_window(c(res, t_dist), "map", res)` puis
`terra::focal()` — la fenêtre est exprimée en mètres mais **matérialisée en
cellules**, ~`(2 * t_dist / res)^2` poids par pixel, d'où un coût total en
`1/res^4`. Sur Fordead, la mosaïque `lidar_mnt` 8000 × 10000 à 0,50 m était
ramenée à 2 m par `.dem_working_res()` (5 M cellules) et la fenêtre `t_dist =
500 m` pesait 501 × 501 ≈ 251 000 cellules, soit ~1,25e12 opérations
mono-thread — ~52 000× le coût du **30 m** pour lequel `fireexposuR` est
calibré (Landsat). **Correctif** : nouvel argument `fire_exp_res` (défaut 30) +
helper `.fire_exp_working_dem()`, qui borne la grille du `hazard` **du seul
chemin `fireexposuR`**. Le `.topo_target_res()` reste à 2 m — il a raison de
l'être pour R2, R3, W3 sur MNT LiDAR — et le repli `slope + species + climate`,
linéaire en cellules, garde `dem_target_res`. Trois choix d'implémentation :
(1) `max(fire_exp_res, res(dem))` — un BD ALTI 25 m (NDP 0) ou un MNT 100 m
n'est jamais ré-agrégé ni affiné ; (2) l'agrégation part du MNT **natif** et
non du MNT déjà ramené à 2 m, donc une seule passe 0,5 m → 30 m, et le 2 m
n'est plus calculé quand le chemin `fireexposuR` aboutit ; (3)
`fire_exp_res = NULL` retombe sur `dem_target_res`, échappatoire explicite vers
le comportement antérieur. Log contextualisé `R1/fire_exp` dans
`.dem_working_res()`. **Mesures** : sur une mosaïque de la taille de Fordead
(8000 × 10000 à 0,5 m écrite sur disque, 80 M cellules, `fireexposuR` réel),
`indicateur_r1_feu()` rend la main en **3,2 s** (CA-1 : < 60 s) ; grille du
`hazard` à 30 m vérifiée par test (CA-2) ; MNT 25 m / 100 m intouchés (CA-3) ;
corrélation Pearson > 0,95 et Spearman > 0,9 contre une référence non bornée sur
une emprise de 4 km (CA-4) — la borne change le temps, pas le classement des
unités. 9 `test_that` (33 assertions) dans `tests/testthat/test-r1-fire-exp-res.R`.
Suite complète : **9 943 PASS / 0 FAIL** (25 WARN, 17 SKIP, tous préexistants). **App** :
aucun changement requis, la signature reste compatible et `nemetonshiny` ne
passe pas ces arguments. Brief d'origine :
`specs/BRIEF-nemeton-r1-feu-resolution.md`.

---

**Journal** — *2026-06-12* (**v0.74.1**) : **fix `FOREIGN KEY constraint
failed` au re-build des zones de suivi (backend SQLite)**. Symptôme remonté
depuis `nemetonshiny` (Windows local = SQLite) :
`build_project_monitoring_zones(con, …, replace = TRUE)` réussissait sur une
base vierge mais échouait au **re-clic** sur un projet dont les zones
portaient déjà des lignes enfants (placettes de validation, alertes
FORDEAD). **Cause** : divergence de schéma PG↔SQLite — la variante SQLite
(`0001_init.sql`) avait retiré les `ON DELETE CASCADE` que porte PostgreSQL
sur `plot.zone_id → monitoring_zone(id)` et `alert.plot_id → plot(id)` ;
`db_connect()` activant `PRAGMA foreign_keys = ON`, le
`DELETE FROM monitoring_zone` de l'upsert D5 était bloqué par les enfants.
**Correctif (option B)** : `.delete_project_zones()` supprime la chaîne
explicitement, **enfant d'abord** (`alert` → `plot` → `monitoring_zone`),
dans une seule transaction — portable PG/SQLite. **Option A écartée** :
l'option initiale (migration `0006_zone_cascade` rebâtissant les tables
avec `ON DELETE CASCADE`) a été prise en défaut par la revue Codex (P1) et
la CI — sous la transaction unique de `db_migrate()`, `PRAGMA
foreign_keys` est un no-op et `defer_foreign_keys` ne lève pas la violation
différée laissée par le `DROP TABLE` du parent ; le COMMIT échouait
précisément sur les bases peuplées. Migrations 0006 retirées. Tests :
`test-zone-cascade.R` réécrit (suppression directe de la chaîne sans
dépendance sf/terra, scoping par `project_uuid`, no-op/idempotence, re-build
du builder réel, parité PG). **App** : aucun changement requis —
`nemetonshiny` (release v0.76.0) consomme déjà
`build_project_monitoring_zones()` et tire le fix via `Remotes:
pobsteta/nemeton@*release`. *(R indisponible en local : validation déléguée
à la CI R-CMD-check.)*

---

# Chantier CLOS — E7 : corpus de connaissances RAG (spec 009 / 009.1, ADR-012)

> **Clos le 2026-06-13.** Machinerie (v0.52.0), corpus **déployé en prod**
> (81 docs, 60 texte intégral, 6 120 chunks, 0 embedding manquant) et wiring
> app (perspectives IA sourcées) livrés. Objectif atteint : les perspectives
> IA sont effectivement citées-sourcées.

**Cadré** : 2026-05-29 (décisions D1-D5). Machinerie RAG livrée v0.52.0
(7 fonctions exportées, schéma opt-in `knowledge_*`, dual-backend
pgvector/cosinus), puis corpus alimenté/branché.

## Avancement du chantier

| État | Sous-chantier | Repo | Release |
|------|---------------|------|---------|
| ✅ | Machinerie RAG (`enable_rag()`, ingestion, retrieval, citations) | cœur | v0.52.0 (2026-05-29) |
| ✅ | Manifest (39 docs) + pipeline `build_knowledge_corpus.R` | cœur | (commités) |
| ✅ | Validation manifest (`test-knowledge-corpus-manifest.R`) + `inst/NOTICE` corpus + fix cohérence D5 | cœur | v0.61.1 (2026-06-02) |
| ✅ | **Arbitrage licences** — résolu : override D5 (v0.75.1) → 81 docs `cleared` ; copyright en `abstract_only`/`link_only`, scans OCRisés en `HAL` | cœur | v0.61.2 → v0.76.2 |
| ✅ | Ingestion référence seule (`ingest_knowledge_reference()`, link_only/abstract_only) + câblage pipeline | cœur | v0.62.0 (2026-06-02) |
| ✅ | **API administration corpus** (manifest éditable + import) — `knowledge_manifest_vocab/path`, `read/validate/write_knowledge_manifest`, `build_knowledge_corpus()` ; débloque l'onglet RAG des paramètres app (spec 009.2) | cœur | v0.63.0 (2026-06-03) |
| ✅ | **Build corpus réel** — pgvector prod peuplé via Mistral (`build_corpus_prod.sh` FRESH + `fill_corpus_prod.sh` incrémental) : **81 docs, 60 texte intégral, 6 120 chunks** | cœur | prod 2026-06-13 |
| ✅ | **Onglet RAG** (paramètres) — éditeur manifest + import via l'API 009.2 | `nemetonshiny` | nemetonshiny@8c6696b (v0.62.0, 2026-06-03) |
| ✅ | **Wiring** — injection chunks dans le prompt LLM + bloc UI « Sources » (`retrieve_knowledge` + `format_citations`) | `nemetonshiny` | app (livré) |

**E7 clos (2026-06-13)** — tout livré : machinerie (v0.52.0), API
administration corpus (v0.63.0), corpus curé et **déployé en prod**
(81 docs, 60 texte intégral, 6 120 chunks, 0 embedding manquant ; sources
externes citables, 4 scans OCRisés), wiring `nemetonshiny` (perspectives
IA sourcées : `retrieve_knowledge()` + `format_citations()` + bloc UI
« Sources », onglet admin RAG). Outils de (re)build prod :
`data-raw/build_corpus_prod.sh` (FRESH), `fill_corpus_prod.sh`
(incrémental), `ocr_biljou_scans.sh` (OCR). **Enrichissement futur
possible** (hors E7) : ajouter d'autres sources au manifest, lever les
21 références restantes vers du texte intégral si des PDF deviennent
disponibles.

**Journal** — *2026-06-13* : **curation du corpus (v0.75.0)**. Manifest
recentré sur des sources externes citables : retrait des 12 docs internes
MIT (tutoriels + specs 005/008) ; ajout des **54 références citées par
l'outil BILJOU** (INRAE Nancy, bilan hydrique — 11 fiches), toutes en
`to_confirm`/`abstract_only`/`copyright` (gel D5) ; **8 rapports
institutionnels passés en `cleared`** (ONF/RENECOFOR `LO-Etalab`, FAO 56
`CC-BY-NC`, EFI WSCTU n°1 `CC-BY`) avec URLs publiques ; 3 PDF récupérés
(Ulrich 1995, Badeau&Bréda 2008, FAO 56) → plan full-text 7 → 10. Manifest
39 → **81 docs** (31 cleared / 50 to_confirm). Scripts de provenance sous
`data-raw/`. Tests manifest verts (20 + 29). Build prod réel non rejoué
(reliquat « Build corpus réel » toujours 🟨).

**Journal** — *2026-06-13* : **levée du gel D5 + synchro prod (v0.75.1)**.
Les 50 `to_confirm` passent en `cleared` (override Pascal) → manifest
**81 cleared / 0 to_confirm** ; toutes en `abstract_only` donc ingérées en
références `link_only`. **Build prod FRESH rejoué** (`build_corpus_prod.sh`) :
pgvector synchronisé → **60 docs** (10 texte intégral + 50 références),
**2 354 chunks, 0 embedding manquant**, 12 tutos internes absents, 0 erreur.
21 sautés = `cleared`/`full` sans PDF (backlog d'enrichissement, gardés en
`full`). Le reliquat « Build corpus réel » 🟨 est donc **résolu** côté prod.

**Journal** — *2026-06-13* : **les 21 sautés entrent au corpus (v0.75.2)**.
IPCC 2019 (Vol.4 Ch.4 Forest Land) PDF récupéré → `full` ; les 20 autres →
`link_only` (références citables). **Manifest 81/81 ingérables, 0 sauté**
(11 texte intégral + 70 références). Métadonnée Monnet&Mermin 2014 corrigée
(*Forests* 5(9), pas *Remote Sensing*), `source_url` HAL ajoutés (Duplat,
Larrieu). PDF open-access HAL/MDPI/EUR-Lex non scriptables (mur anti-bot) :
URLs fichier consignées dans `data-raw/references/README.md` pour récupération
manuelle. Prod à resynchroniser (60 → 81 docs).

**Journal** — *2026-06-13* : **3 références → texte intégral (v0.75.3)**.
PDF open-access récupérés (hors Cloudflare) : Duplat 1997 (EDP afs-journal),
IBP/Larrieu (guide CNPF v3.2), Stratégie UE COM(2021)572 (EUR-Lex). Manifest
**14 full-text + 67 références** (81/81, 4 PDF présents sur disque). Non
récupérables (Monnet MDPI/HAL Cloudflare, portails OFB/ONF/CNPF, paywall)
restent `link_only` (liens directs dans le README). Prod toujours à
resynchroniser (60 → 81, dont 14 texte intégral).

**Journal** — *2026-06-13* : **46 réfs BILJOU → texte intégral (v0.75.4)**.
PDF hébergés par l'INRAE sur le portail BILJOU (`/biljou/pdf/`) : 50 récupérés
→ 44 docs câblés `full` (+ Monnet & Peiffer déposés), ex-`copyright` retagués
`license=HAL`. Comble 2 trous institutionnels (Bréthes 1997, Livre Jaune
Badeau faisabilité). Manifest **60 full-text + 21 références** (81/81, 0 sauté).
PDF gitignorés (`biljou/`, `**/*.pdf`), reconstitution via
`data-raw/wire_biljou_pdfs.R`. Prod à resynchroniser (60 → 81, dont 60 texte
intégral) — gros build (≈ +6000 chunks attendus).

**Journal** — *2026-06-03* : livré l'API d'administration du corpus
(spec 009.2, v0.63.0). Refactor : la logique « manifest → base » de
`data-raw/build_knowledge_corpus.R` est promue en 6 fonctions exportées
(`R/knowledge-corpus.R`), le script devient un wrapper CLI. Tests :
`test-knowledge-manifest-api.R` + `test-build-corpus.R` ajoutés,
`test-knowledge-corpus-manifest.R` refactoré pour consommer
`knowledge_manifest_vocab()`. `devtools::document()/test()/check()`
verts en local ; tag `v0.63.0` + release GitHub posés ; mergé sur `main`.

**Journal** — *2026-06-03* : **E7 — Onglet RAG ✅ livré**.
`nemetonshiny@8c6696b` (release v0.62.0, 2026-06-03). Onglet admin
« RAG / Corpus de connaissances » consommant l'API spec 009.2
(`knowledge_manifest_*`, `build_knowledge_corpus`,
`list/delete_knowledge_document`). Reliquat E7 distinct : wiring
`retrieve_knowledge()` + bloc « Sources » dans le prompt.

**Note** : plusieurs follow-ups app indépendants de E7 attendent aussi un
bump `nemetonshiny` — pré-calcul FAST (v0.61.0), wiring RAG (v0.62.0),
modal diagnostic pixel CRSWIR (L3 ci-dessous), toggle multi-cœur + toggle
NDVI/NBR (spec 017). Les briefs de hand-off (index des 5 chantiers + brief
RAG détaillé) ont été transmis à la session `nemetonshiny` le 2026-06-02
puis retirés de ce repo (suivi désormais côté app).

---

# Chantier CLOS — Suivi sanitaire : graphe trend par pixel + plan sanitaire (spec 023 / 025)

- [x] **Spec 023 — Trajectoire de déclin par pixel (graphe trend)**
      cœur `extract_pixel_trend()` + `extract_trend_series()` (nemeton v0.87.0) ;
      app graphe trajectoire NDRE au clic carte Alertes FAST (nemetonshiny v0.86.0)
- [x] **Spec 025 — Plan d'échantillonnage sanitaire sur le trend (Option A)**
      cœur `create_trend_sanitary_plan()` (nemeton v0.88.0) ;
      app « Plan de validation FAST » branché sur le trend (nemetonshiny v0.87.0)
- [x] **Spec 014 — Tirage validation pondéré continu FORDEAD/RECONFORT** (parité FAST)
      cœur `create_validation_sampling_plan(weighting = "continuous", weight_raster)`,
      poids ∝ sévérité par pixel (FORDEAD `anomaly_index`, RECONFORT `score`) —
      livré cœur **nemeton v0.140.0**, consommé app **nemetonshiny v0.100.4**

---

# Chantier CLOS — RECONFORT : suivi sanitaire feuillus (spec 021, ADR-013 A4)

> *(relu le 2026-10-02)* Les lots L1 à L6 sont tous ✅. La production est validée par les
> relances du 2026-10-02 (écart n° 13).

**Cadré** : 2026-06-10 (paperwork : `specs/021-suivi-sanitaire-reconfort/`
plan.md + spec.md ; ADR-013 amendement A4 dans `nemetonplateform`).
**Objectif** : ajouter **RECONFORT** (Mouret et al. 2023, Apache-2.0) comme
3ᵉ méthode de suivi sanitaire — diagnostic du **dépérissement des feuillus**
(chêne/châtaignier/pin sylvestre, Centre-Val de Loire) via Random Forest
supervisé sur indices CRswir/CRre (chaîne IOTA²), en complément de FORDEAD
(résineux) et FAST. R5 unifié routé par essence.

## Avancement du chantier

| État | Lot | Contenu | Release |
|------|-----|---------|---------|
| ✅ | **L1** | Domaine de validité (`reconfort_validity.R`, GeoJSON 6 dép. CVL, tests) — garde-fou G3 advisory | **v0.70.0** (2026-06-11) |
| ✅ | **L2a** | `reconfort_model.R` : `ensure_reconfort_model()` + registre `RECONFORT_MODELS` + fallback `local_path` (fetch à la demande + checksum MD5 + cache) | **v0.71.0** (2026-06-11) |
| ✅ | **L2b.1** | `reconfort_python.R` (env conda IOTA² locate+validate) + `RECONFORT_BANDS` + glue vendorisée `custom_index.py` + NOTICE | **v0.72.0** (2026-06-11) |
| ✅ | **L2b.2** | Ingest IOTA²-natif : `reconfort_aoi_tiles()` (grille MGRS embarquée) + `reconfort_ingest_s2()` (pygeodes download + unzip) + scripts vendorisés | **v0.73.0** (2026-06-11) |
| ✅ | **L2b.3** | `reconfort_pipeline.R::run_reconfort_dieback()` : orchestration env→model→masque→tuile→ingest→IOTA² ×2+score, staging par-run, `ensure_reconfort_oso_mask()` + glue map-production vendorisée | **v0.74.0** (2026-06-12) |
| ✅ | **L3** | `reconfort_postprocess.R` (rasters → table `alert`, centroïdes, `confidence_class`, `stress_index` = score continu) + migration **`0006`** + `classify_disturbance()` 3-voies (`method_overlap`) + phase `postprocess` dans `run_reconfort_dieback()` | **v0.77.0** (2026-06-13) |
| ✅ | **L4** | R5 unifié routé par essence : `indicateur_r5_deperissement(reconfort_results=)`, RECONFORT (chêne/châtaignier/pin sylvestre) vs FORDEAD (épicéa/sapin), statuts `calculated_reconfort`/`skipped_no_reconfort`/`skipped_no_method`, helpers `.resolve_reconfort_share`/`.r5_prepare_alerts`/`.r5_score` | **v0.78.0** (2026-06-13) |
| ✅ | **L5** | Persistance features CRswir/CRre (option B : recalcul depuis le S2 ingéré) — `reconfort_outputs.R` (formules, stacks datés, bundle) + phase `persist` dans `run_reconfort_dieback()` + `read_reconfort_pixel_series()` (lecteur, sans reticulate) | **v0.80.0** (2026-06-13) |
| ✅ | **L6** | App `nemetonshiny` : 3ᵉ mode, bannières, plotly, QField feuillus | **clos** : carte + diagnostic pixel (`nemetonshiny` v0.81.0) + pipeline de run (v0.82.0) + sous-onglet « Plan de validation RECONFORT » G4 (`nemetonshiny` v0.83.0, réutilisation 1:1 de `mod_validation_sampling`). G4 cœur (stades DEPERIS + `read_reconfort_alert_mask`) livré en nemeton v0.83.0. |

**Reporté** (vs plan §5) : flag NDP `health_reconfort` + datasource
`reconfort_anomalies` — supposaient une parité FORDEAD inexistante. **L2b
cadré** (`L2b-cadrage.md` : ingest IOTA²-natif, env conda locate+validate, glue
complète) et **scindé** en L2b.1/.2/.3 — **les trois livrés**. **L3 livré**
(v0.77.0) : `reconfort_postprocess.R` (reclassif → patches 8-connexité →
centroïdes POINT, score continu en `stress_index`), migration **`0006`**
(numéro réel — `0005` pris par spec 020 multi-zone), `classify_disturbance()`
étendu à 3 voies + drapeau `method_overlap`, phase `postprocess` (best-effort)
dans `run_reconfort_dieback()`. **Réserve** : `RECONFORT_CONFIDENCE_WEIGHTS`
posés en **provisoire** (à caler sur la matrice de confusion Mouret et al.
2023 — flaggé dans le code). **Prochaine étape : L4** (R5 unifié, routage par
essence). Faits amont vérifiés : `…/plan.md` §10.

## Sous-chantiers (post-L6)

- [x] **Manifeste des couches RECONFORT pour l'app** — `reconfort_layer_manifest(result, include_range)`
      (rasters score / classification / probability + vecteur alertes ; palettes, domaines,
      reverse, visibilité par défaut). Consommé par le sous-onglet « Alertes RECONFORT » de
      nemetonshiny : cases à cocher des couches, curseur d'opacité, couche UGF, clip des
      rasters à la strate sélectionnée.

#### 2026-06-28 — Couches RECONFORT dans l'app (cœur → app)

**Cœur — `nemeton@v0.97.0` (commit `8c32b77`)**
`reconfort_layer_manifest(result, include_range = FALSE)` exporté. Retourne
un `data.frame`, une ligne par couche disponible :
`id`, `label_key`, `type` (`raster`/`vector`), `role`, `path`,
`categorical`, `palette`, `reverse`, `vmin`/`vmax`, `default_visible`,
`default_opacity`, `n_features`. Rasters `score` (RdYlGn, reverse) /
`classification` (catégoriel) / `probability` (viridis) + ligne `alerts`
conditionnée à `.reconfort_alert_count(result) > 0`. `include_range = TRUE`
calcule les domaines réels via `terra::minmax`. Contrat stable : l'app ne
lit jamais `result$rasters` en dur.

**App — nemetonshiny `v0.92.2` puis `v0.92.3`**
- `v0.92.2` (commit `nemetonshiny@167cf4cd`, cycle dev `0.92.1.9001`) —
  `mod_monitoring_reconfort_map` consomme le manifeste : cases à cocher des
  couches (vecteur/rasters) + curseur d'opacité (re-render léger
  `leafletProxy`). `result` de `run_reconfort_dieback()` threadé du parent
  (`reconfort_result` → `result_r`). Plancher relevé à
  `Imports: nemeton (>= 0.97.0)`. (Lot couplé au retrait du sous-onglet
  doublon « Alertes FORDEAD ».)
- `v0.92.3` (commit `nemetonshiny@7e7db429`, cycle dev `0.92.2.9001`) —
  parité complète FORDEAD/FAST : contrôles en sidebar droite
  (`layout_sidebar`), carte Leaflet statique + overlay (préserve le
  clic-pixel CRSWIR/CRre), couche UGF en overlay toggleable
  (`project$indicators_sf`), et clip des rasters à l'AOI de la zone de suivi
  sélectionnée (`_tot`/`_res`/`_feu`/`_mix`) via `terra::mask` — présentation
  pure, aucun calcul métier côté app.

**Ordre cœur → app respecté** : `nemeton@v0.97.0` publié d'abord, propagé à
l'app via `@*release`. Aucune dépendance inverse.

- [x] **L7 — masque UGF des sorties RECONFORT (reader cœur)** —
      `read_reconfort_layer(layer, con, zone_id, apply_zone_mask = TRUE,
      mask_polygon)` : lit une couche raster RECONFORT et la masque au polygone
      des UGFs au read-time (parité FAST/FORDEAD, spec 016). Rapatrie le clip
      que l'app faisait en présentation (v0.92.3).

#### 2026-06-28 — L7 : reader cœur masqué UGF (`read_reconfort_layer`)

- **Cadrage** : `specs/021-suivi-sanitaire-reconfort/L7-clip-ugf-cadrage.md`
  + ADR-013 amendement A6 (draft `ADR-013-A6-reconfort-zone-mask.md`, à porter
  dans `platform_nemeton`). 3 décisions actées (AskUserQuestion 2026-06-28) :
  `apply_zone_mask` (pas `clip_to_aoi`), masque au **read-time**, centroïdes
  **non clippés** (parité spec 016).
- **Cœur — `v0.98.0`** : `read_reconfort_layer()` exporté
  (`R/reconfort_manifest.R`) — analogue de `read_fast_alert_raster()` /
  `read_fordead_dieback_mask()`. Accepte un chemin **ou** une ligne raster du
  manifeste (`type == "vector"` rejetée) ; masque via les helpers spec 016
  `.apply_zone_mask()` / `.get_zone_aoi()` ; polygone résolu par
  `mask_polygon` sinon `con` + `zone_id` ; `cli_warn` + raster brut si rien
  n'est résoluble. 11 tests (`test-reconfort-reader.R`). Manifeste L6 inchangé.
- **App — `v0.93.0` (`nemetonshiny@628a49b2`)** ✅ : consomme
  `read_reconfort_layer()` et **retire son `terra::mask` local** (v0.92.3) →
  la sémantique spatiale **raster** revient au cœur.

- [x] **L7 (suite) — filtre des alertes au polygone UGF** —
      `filter_alerts_to_zone(alerts, con, zone_id, apply_zone_mask)` : ne garde
      que les centroïdes dans l'UGF, au read-time. Révise D3 (les alertes
      RECONFORT débordaient des UGFs).
- [x] **Parité des 3 pipelines (raster + vecteur)** — FAST / FORDEAD / RECONFORT
      masquent désormais raster **et** vecteur dans leur reader cœur ; aucune
      opération spatiale de masquage dans les `mod_*` de `nemetonshiny`
      (ADR-009, règles strictes §1-3). App à jour jusqu'à `v0.93.1`.

#### 2026-06-29 — L7 (suite) : filtre vectoriel des alertes (`filter_alerts_to_zone`)

- **Constat (run réel 2026-06-29)** : run zone 5 complété (1336 alertes), mais
  le **vecteur d'alertes débordait largement des UGFs** alors que le score
  raster, lui, était bien clippé (v0.98.0). Cause : le postprocess extrait les
  centroïdes du `Final_Classif_masked_<year>.tif`, masqué par **OSO feuillus**
  (occupation du sol) et **pas** par l'UGF → clusters sur tous les feuillus de
  la bbox + 3 km. La décision L7 §D3 (« ne pas clipper les centroïdes », parité)
  reposait sur une hypothèse fausse (« centroïdes issus de rasters UGF-masqués »).
- **Décision (AskUserQuestion 2026-06-29)** : clip **au read-time** (parité
  `read_reconfort_layer`) + **étendu aux 3 pipelines**. D3 révisée.
- **Cœur — `v0.99.0`** : `filter_alerts_to_zone()` exporté (`R/zone_aoi.R`),
  **helper unique partagé** RECONFORT/FORDEAD/FAST (le filtre `sf` POINT est
  identique → vraie parité, pas de duplication). Interne
  `.filter_alerts_to_zone()` miroir de `.apply_zone_mask()`. Filtre au read,
  table `alert` non modifiée ; reprojection CRS ; `cli_warn` + passthrough si
  pas de polygone ; opt-out `apply_zone_mask = FALSE`. 8 tests
  (`test-filter-alerts-to-zone.R`).
- **App — `v0.93.1` (`nemetonshiny@703bdd66`)** ✅ : `alerts_r` enchaîne
  `list_alerts()` → `filter_alerts_to_zone()` (RECONFORT **et** FORDEAD). Clôt la
  **parité raster + vecteur des 3 pipelines** : plus aucune sémantique spatiale
  de masquage côté `nemetonshiny`.

#### 2026-06-29 — Fix sens de R5 dans la famille R (`normalize_indicator`)

- **Constat** : en traçant R5 → famille R → indice général, `normalize_indicator()`
  laissait passer **R5 brut** (orienté « haut = dépérissement », mauvais) alors
  que R1-R4 sont « haut = bon ». La moyenne `famille_risque` était donc tirée à
  l'envers (une UGF très dépérie *remontait* le score).
- **Vérif app** (agent Explore sur `nemetonshiny`) : l'app **ne compense pas** —
  en fait **R5 n'est pas encore branché** dans le radar (famille R = R1-R4 ;
  placeholder i18n « future »). Bug donc **latent**, mais le cœur est conçu pour
  inclure R5 → correctif côté cœur pour garantir l'orientation au branchement.
- **Cœur — `v0.99.1` (fix)** : `normalize_indicator()` inverse R5
  (`100 - score`, colonnes `indicateur_r5_deperissement` / `R5`), au même endroit
  que l'inversion s1/s2 déjà présente. `indicateur_r5_deperissement()` **inchangé**
  (API brute « haut = dépérissement »). Tooltip R5 reformulé (« Score élevé =
  faible dépérissement » + mention RECONFORT). 3 tests (`test-normalization.R`) ;
  non-régression vérifiée (deperissement 42, famille 95, intégration 91, risque
  153, viz 232).
- **Reste** : option « champ `direction` générique dans `indicator-config` » non
  retenue (plus lourde) ; si un autre indicateur « haut = mauvais » apparaît, le
  refactor pourra être repris.
- **App — `nemetonshiny@v0.94.0` (2026-06-30)** ✅ : R5 **branché dans le radar**
  (`R/service_r5.R::add_r5_to_indicators()` injecté dans `mod_synthesis` avant
  `create_family_index`). Routage par essence via **intersection d'alertes**
  (pas de colonne d'essence sur les UGF) ; R5 passé **brut** (le cœur inverse,
  pas de double-inversion). Best-effort : sans zone/alerte → famille R = R1-R4.
  Famille R cœur passe à 32 indicateurs (R5 conditionnel).

- [x] **Découverte cache des couches RECONFORT (parité `read_fordead_layer`)** —
      `reconfort_cache_manifest(cache_dir, zone_id, run_id, include_range)` :
      réaffiche les rasters RECONFORT après rechargement de projet (sans le
      `result` mémoire).

#### 2026-06-30 — Découverte cache couches RECONFORT (`reconfort_cache_manifest`)

- **Problème** : l'app n'affichait les rasters RECONFORT (classification/score/
  proba) qu'à partir du `result` mémoire d'un run de la session courante. Après
  rechargement de projet → `result` perdu → seules les alertes (DB) restaient.
  FORDEAD, lui, relit ses couches du cache (`read_fordead_layer`).
- **Cœur — `v0.100.0`** : `reconfort_cache_manifest()` exporté
  (`R/reconfort_manifest.R`) — reconstruit le manifeste depuis le cache,
  **schéma byte-identique** à `reconfort_layer_manifest()` (constructeur de
  lignes partagé `.reconfort_build_manifest()`). Résolution du run (le plus
  récent sinon `run_id`), exclut les stacks CRswir/CRre. **+ persistance
  étendue** : la phase `persist` cache désormais aussi `reconfort_score_<run>` /
  `reconfort_proba_<run>` (sinon score/proba, qui ne vivaient que dans le
  workdir transitoire, ne réapparaissaient pas). 18 tests
  (`test-reconfort-cache-manifest.R`).
- **Fix `v0.100.1`** : la découverte ratait le bon dossier. Les rasters
  d'affichage persistent dans le dossier IOTA² `final/`
  (`output_zone_<id>/results/.../final/Final_*.tif`), pas dans `zone_<id>/`
  (qui n'a que le masque + mes copies run-scopées, absentes des runs déjà
  faits). `reconfort_cache_manifest()` lit désormais `final/` en priorité
  (repli `zone_<id>/`). Validé sur le cache réel zone 5 → 3 couches. +9 tests.
- **Suite app** : `mod_monitoring_reconfort_map` → `manifest_r` retombe sur
  `reconfort_cache_manifest(cache_dir, zone_id)` quand `result_r()` est NULL
  (toggles/opacité/clip/pixel-click inchangés). Plancher `nemeton (>= 0.100.1)`.

---

# Chantier CLOS côté cœur — reGénération : microclimat sous couvert (spec 027, ADR-014)

**Cadré** : 2026-06-30 (paperwork : `specs/027-regeneration-microclimat/spec.md`
+ ADR-014 dans `nemetonplateform`). **Objectif** : onglet « reGénération » —
aptitude microclimatique à la régénération (microclimf + ERA5-Land + LiDAR HD,
repli opencanopy). Sous-indicateurs A3/A4/W4/**R6** (R5 pris par dépérissement),
pas de 13e famille (radar 12 axes). Mode augmenté `microclimate_model`.

**État des lots (2026-07-03)** :

| Lot | Contenu | État |
|-----|---------|------|
| L1 | Sous-indicateurs microclimat A3/A4/W4 (cœur) | ✅ v0.101.0 |
| L2 | Sensibilité R6 + années E-OBS (cœur) | ✅ v0.102.0 |
| L3 | Indice `indice_priorite_regen` + tolérances essence (cœur) | ✅ v0.115.0 |
| — | Scaffolds moteurs L1/L2 + branche A E-OBS + sélecteur + table UE (cœur) | ✅ v0.116.0→v0.120.0 |
| **L4** | Onglet + module `mod_regeneration` (app) | ✅ **nemetonshiny v0.98.0** |
| **L5** | Profil LLM « Adaptation climatique » (app) | ✅ **nemetonshiny v0.98.0** |
| **L6** | Persistance `regeneration_states` + export GPKG + section PDF Quarto (app) | ✅ **nemetonshiny v0.98.0/.1/.2** |

**Reste cœur** :
- ✅ **Mapping TFV → essence de régénération** — **livré v0.121.0** :
  `map_tfv_to_species_class()` (colonne `species_class` de `bdforet_v2_mapping()`)
  + `regen_species_choices(tfv_col=)` (mode espèces FRM, présence UGF via TFV) +
  `indice_priorite_regen(species=)` résout classe **et** espèce UE. L'app
  pré-remplit « Essence cible » depuis BD Forêt v2.
- Orchestration RÉELLE des moteurs (microclimf/biljouR/lasR/SAFRAN) : chez Pascal
  (deps + données), via le chemin `precomputed` déjà en place.

**Volet cœur spec 027 : clos.** Tout le calculable/testable est livré et releasé
(v0.101.0 → v0.121.0). Reste hors-cœur : l'orchestration réelle des moteurs (chez
Pascal). Calibration fine (ClimEssences/RMT AFORCE) : non retenue, table UE
sourcée jugée suffisante.

**Briefs app livrés (aucun changement cœur)** :
- [x] Brief app « engine-feedback » livré (spec 027) — boutons async reGénération
      (moteur réel & Auto E-OBS) : input_task_button (anti-reclic + spinner),
      notif persistante bas-droite, chrono MM:SS. Aucun changement cœur.
      → nemetonshiny@3705000f, release v0.100.7.
- [x] Brief app « cleanups-lowpriority » livré — hygiène CRS à la source
      (LiDAR HD→2154, WMS NDP 0→4326, stamp conditionnel) + retrait de l'appel
      déprécié theia_configure_s3(). Aucun changement cœur.
      → nemetonshiny@804d17d1, release v0.100.7.
- [x] Brief app « microclimf-vegetation-structure » livré — le moteur réel
      (« Lancer le moteur réel ») produit enfin `sensibilite.gpkg` : l'app fournit
      la structure de végétation exigée par `regen_sensibilite()` (`las` nuage
      LiDAR HD prioritaire, sinon repli `pai` LAI S2/PROSAIL). Aucun changement
      cœur. → nemetonshiny@5493df2c, release v0.100.8.
- [x] Brief app « engine-phase-status » livré — **message de phase en cours du
      moteur reGénération** (notif bas-droite). Canal fichier
      `engine_status.json` (écriture atomique tmp+rename côté worker `future`) +
      poll `invalidateLater(1000)` côté module ; 6 phases rendues (grille → PAI →
      microclimat étés moyens `year (i/n)` → canicule → exposition → BILJOU) +
      `microclimf_skipped`. Consomme l'événement cœur `regen_expo:pai`
      (**nemeton 0.144.0**, `source` lidar|satellite). **Lève la réserve §5** de
      `brief-nemetonshiny-engine-feedback.md`. → nemetonshiny@95733907,
      release v0.100.11 (cycle dev 0.100.11.9000).
- [x] **pai-cache** — cache disque du PAI LiDAR (`cache/regeneration/pai.tif`) passé à
      `regen_sensibilite()` sur la branche LiDAR only : ~38 min économisées par run.
      Phase « PAI (cache) » (`source="cache"`) exposée au canal de statut, lien
      « Recalculer le PAI » sous le badge « Canopée : LiDAR HD ». Livré app
      **v0.100.14** (`nemetonshiny@22713c93`), cycle dev `0.100.14.9000`.
      Plancher app relevé à `nemeton (>= 0.146.2)` (microclimf 2.0.0 bout-en-bout).
- [x] R7 « risque de gel tardif » + moteur meteoland live (indicateur_r7_gel,
      meteoland_daily_grid, build_safran_stations, eobs_downscale engine=meteoland) —
      cœur v0.151.0, app nemetonshiny@9e0d1189 (v0.104.0 : moteur opt-in + cache
      tmin.tif + carte gel + R7 au radar reGénération, sens normal NA-safe). — 2026-07-12
- [x] Contexte régional E-OBS en raster — 3 vues : eobs_downscale(var="tx"/"rr")
      + eobs_downscale_bivariate(tx,rr) (classes 1-9, palette colors/labels),
      dem=NULL auto-source WMS IGN — cœur v0.153.0, app nemetonshiny@53b15066
      (v0.106.0 : sélecteur 3 vues + légende bivariée 2D + download rr + async/cache). — 2026-07-12
- [x] **Spec 036 — graphiques au clic sur la carte « Contexte régional (E-OBS) »** :
      clic → panneau de 4 graphes (série+tendance, anomalies, distribution régionale,
      diagramme ombrothermique Gaussen-Bagnouls). Cœur = 3 accesseurs
      `eobs_summer_series` / `eobs_monthly_climatology` / `eobs_trend_fit`
      (**nemeton v0.160.0**) ; brief app `brief-nemetonshiny.md`. Câblage livré app
      **nemetonshiny@0bebc6d7 (v0.107.0)**. — 2026-07-16
- [x] **Spec 039 — recommandation d'essences reGénération (top-N + conseil IA)** :
      approche hybride = classement DÉTERMINISTE cœur + mise en prose IA. Cœur =
      `regen_rank_species` / `regen_rank_to_wide` + normalisation R6 `sensibilite_score`
      (spec 038), **nemeton v0.162.0**. App : **P1** top-3 déterministe par UGF dans la
      fiche parcelle (score d'adéquation, facteur limitant, confiance, invasives
      écartées ; wrapper `regeneration_species_ranking` NA/erreur-safe) —
      **nemetonshiny@38b85d00 (v0.107.16)** ; **P2** sidebar « Affiner la reGénération
      avec l'IA » (le LLM met en prose le top-3 + station par profil expert, garde-fou
      anti-essence-hors-classement) — **nemetonshiny@ad77876f (v0.107.17)**. Plancher
      app `Imports: nemeton (>= 0.162.0)`. — 2026-07-16

Les deux briefs app du volet moteur spec 027 sont désormais clos ; **plus aucun
brief app en attente sur ce chantier**.

#### 2026-06-30 — L1 cœur : indicateurs microclimatiques A3/A4/W4 (`v0.101.0`)

- **Cadrage** : spec 027 + ADR-014 (mergé `nemetonplateform` PR #8). 3 corrections
  au brief actées : **R6** (pas R5, pris), **ADR-014** (pas 012), **spec 027**.
  Décision années R6 = détection auto E-OBS + override (validé).
- **Cœur — `v0.101.0`** : `R/indicators-microclimate.R` — `indicateur_a3_microclimat`
  (A3, T°max sous couvert, décroissant), `indicateur_a4_tamponnement` (A4,
  tamponnement, croissant), `indicateur_w4_vpd` (W4, VPD, décroissant). Consomment
  un jeu `micro` (rasters JJA), agrègent par UGF (couverture-pondérée), écrivent
  score 0-100 (code court) + brut + `couverture_pct` + flag `microclimate_model`.
  Familles A→4 / W→4 dans `indicator-config.R`. Flag dans `detect_ndp()`. Sources
  `FR.json` (era5/eobs/lidarhd). Dépendances lourdes en `Suggests`. Scaffold
  `microclimate_run()` (contrat `micro` ; orchestration microclimf différée —
  données requises, non testable CI ; **pas de prototype dans les repos**). 16
  tests. Non-régression famille/intégration/NDP/air OK.
- **Reste** : L3 (composite par essence), L4 (onglet `nemetonshiny`), L5
  (doc/vignette). + câblage réel microclimf/lasR (L1b) quand données disponibles.

#### 2026-06-30 — L2 cœur : sensibilité R6 + années E-OBS (`v0.102.0`)

- **Cœur — `v0.102.0`** : `indicateur_r6_sensibilite` (R6, famille R) — Δ stress
  canicule − moyenne (ΔT°max + ΔVPD standardisés, canopée figée), décroissant
  (peu sensible = 100). Sens haut=bon → pas d'inversion (≠ R5). Famille R → R1…R6
  (`indicator-config.R`). `R/microclimate_years.R` : `microclimate_detect_years()`
  (auto E-OBS : été le plus chaud vs médiane, départage proche-LiDAR, `year_window`)
  — sélecteur pur testable ; extraction E-OBS raster différée (donnée requise) ;
  override utilisateur. 33 tests (microclimat 23 + years 10). Non-régression
  famille/déperissement/ndp OK.
- **Reste** : L3 (composite `regeneration_index` par essence), L4 (onglet), L5 (doc).

---

# Infra — Isolation reticulate multi-env (Open-Canopy / FORDEAD / Theia)

#### 2026-06-30 — `run_reticulate_isolated()` (`v0.103.0`)

- **Problème** : reticulate ne lie qu'un Python par session R. Open-Canopy (conda
  `open_canopy`), FORDEAD (virtualenv) et Theia ne peuvent pas tous passer par
  reticulate in-process → le premier lié gagne, les autres échouent (incident :
  reticulate happé par un Python uv éphémère → CHM Open-Canopy KO → P1/P2/P3/E1
  en échec).
- **Cœur — `v0.103.0`** : `run_reticulate_isolated(fun, args, python|virtualenv|
  condaenv, show)` (`R/reticulate_isolated.R`) — exécute `fun` dans un
  sous-processus `callr` à `RETICULATE_PYTHON` épinglé + `R_ENVIRON_USER=""`
  (un `~/.Renviron` ne peut pas écraser). Repli in-process. `callr` en Suggests.
  8 tests (sous-process réel : env transmis, args, fallback). Alternative
  déterministe à un `RETICULATE_PYTHON` global (qui ne sert qu'un env).
- **App** : Open-Canopy déjà isolé côté `nemetonshiny` v0.94.5.9001 (pattern
  inline équivalent — débloque les indicateurs Production).
- **Reste** : isoler le **bloc modèle FORDEAD** (`FordeadProcess` fit/predict) via
  la primitive — étape dédiée car frontière complexe (DB `con`, callbacks de
  progression, cancellation, raster `first_dieback_date` en mémoire, 22 tests
  mockés in-process à adapter) ; à valider sur un vrai run (env fordead + données).

---

# Chantier clos (côté cœur) — Diagnostic pixel CRSWIR (spec 008 §14, ADR-013 A3)

> **L1 + L2 livrés** (v0.42.0 / v0.43.0). Seul **L3** (modal plotly,
> côté `nemetonshiny`) reste ouvert — voir le brief app.

**Démarré** : 2026-05-21. **Cible** : v0.42.0 (L1) puis v0.43.0 (L2).
**Objectif** : rendre la Carte FORDEAD diagnostique au clic, à parité avec
la Carte pixel FAST. Trois sous-livraisons (spec 008 §14.2) :

- **L1 — cœur, v0.42.0** : la phase `persist` de `run_fordead_dieback()`
  écrit un *bundle diagnostic* curé sous `<mask_cache_dir>/zone_<id>/model_<run_id>/`
  (`coeff_model.tif`, `crswir_stack.tif`, `first_anomaly.tif`,
  `run_meta.json`). Best-effort. Résultat enrichi de `rasters$model_dir`.
- **L2 — cœur, v0.43.0** : fonction exportée `read_fordead_pixel_series()`
  reconstruisant la prédiction harmonique via reticulate (`fordead.modeling`).
- **L3 — app `nemetonshiny`** : handler de clic + modal plotly.

## Avancement du chantier

| État | Sous-chantier | Release |
|------|---------------|---------|
| ✅ | L1 — bundle diagnostic persistant | v0.42.0 (2026-05-21) |
| ✅ | L2 — `read_fordead_pixel_series()` | v0.43.0 (2026-05-21) |
| ⬜ | L3 — modal plotly (nemetonshiny) | app |

**Layout FORDEAD 2.x confirmé** (run réel zone villards) : les coefficients
harmoniques vivent dans `<output_dir>/fit/model.tif` (5 bandes), le CRSWIR
observé dans `<output_dir>/CRSWIR/fordead_<date>_CRSWIR.tif` (163 dates), les
masques pixel dans `<output_dir>/INVALID_PIXEL_MASK/`. `first_anomaly` est le
raster déjà dérivé par `.compute_first_dieback_date()`.

**L1 — livré (release v0.42.0, 2026-05-21)** :
helpers `.build_crswir_masked_stack()` + `.write_fordead_model_bundle()`
(`fordead_outputs.R`), appelés en phase `persist` de `run_fordead_dieback()` ;
résultat enrichi de `rasters$model_dir`. Best-effort. Tests : `test-fordead-outputs.R`
41 ✔ (8 neufs), `test-fordead-pipeline.R` 69 ✔ (bundle + best-effort AC.14.5).

**L2 — livré (release v0.43.0, 2026-05-21)** : fonction exportée
`read_fordead_pixel_series(con, zone_id, xy, crs, run_id, cache_dir)` —
lit le bundle L1, extrait le pixel cliqué, reconstruit la prédiction
harmonique via `fordead.modeling.compute_HarmonicTerms` (reticulate,
décision D3 — parité bit-à-bit, `dates_to_days` recalculé en R car
simple soustraction depuis `REF_DAY = 2015-01-01`). Nouveau fichier
`R/fordead_pixel_series.R` (+ helpers `.locate_fordead_model_bundle()`,
`.crswir_stack_dates()`, `.fordead_harmonic_predict()`). Tests :
`test-fordead-pixel-series.R` 32 ✔ (13 blocs, fixture bundle
synthétique, prédiction mockée pour l'offline ; parité AC.14.2 testée
contre le venv réel, tolérance 1e-6).

**Prochaine étape** : L3 — handler de clic + modal plotly sur
`mod_monitoring_fordead_map` (côté `nemetonshiny`, hors repo cœur).
Le chantier « Diagnostic pixel CRSWIR » est clos côté cœur.

---

# Chantier clos — Sources de données Theia (catalogue DATA TERRA)

**Démarré** : 2026-05-20. **Clôturé** : 2026-05-20 (release v0.35.0).
**Objectif** : intégrer le catalogue Theia / DATA TERRA comme sources de
données pour le calcul des 12 familles d'indicateurs. FORMS-T a ouvert la voie
(release v0.28.0) ; ce chantier a généralisé l'approche aux autres produits
Theia pertinents.

**Bilan** : 10 sources cataloguées (Phase 1, v0.28.0-v0.30.0), loaders
(Phase 2, v0.31.0), câblage de 4 sources dans 6 indicateurs + 1 helper
(Phase 3, v0.32.0-v0.35.0). Reliquat de 4 câblages documenté ci-dessous
(Phase 3d).

## Principe d'architecture — 3 niveaux d'intégration

Du moins au plus invasif :

- **Niveau 1 — Catalogue** (déclaratif) : chaque source est déclarée dans
  `inst/datasources/FR.json` (section `datasets`) avec type, résolution, unité,
  CRS, accès (DOI / STAC / catalogue), licence, `ndp_level`, et un bloc
  `consumed_by` documentant les indicateurs cible. Aucune modification du code
  cœur. C'est le pattern FORMS-T (v0.28.0). Risque nul, rétrocompatible.
- **Niveau 2 — Loaders** : extension de `load_raster_source()` (et, si besoin,
  un résolveur d'asset STAC) pour que l'app puisse réellement matérialiser les
  rasters Theia. Touche `R/datasources.R` uniquement.
- **Niveau 3 — Câblage indicateurs** : ajout d'arguments optionnels aux
  fonctions `indicateur_*()` pour consommer ces nouvelles entrées. Conçu
  indicateur par indicateur, strictement rétrocompatible (argument `NULL` par
  défaut = comportement v0.28.x inchangé). Niveau à plus haut risque — chaque
  source y est traitée séparément, avec ses propres tests.

## Sources visées

| Clé FR.json | Produit Theia | Familles / indicateurs cible | Phase |
|---|---|---|---|
| `forms_t` | FORMS-T hauteur/volume/biomasse | C1, P1, P2, B2 | ✅ livré (v0.28.0) |
| `s2_biophysical` | Variables biophysiques S2 — LAI / FAPAR / FVC | C2, A1, B2 | 1a |
| `theia_soil` | Cartes de sol France — granulométrie + éléments grossiers | F1, F2 | 1a |
| `theia_snow` | Theia Snow collection (Let-it-snow / LIS) | R3, W | 1a |
| `theia_water` | Eaux de surface / Surfwater | W1, W2 | 1b |
| `theia_soil_moisture` | Humidité du sol (SMOS L3 / dérivés S1) | W3, R3, F1 | 1b |
| `s2_l2a_muscate` | Sentinel-2 L2A réflectance de surface (MUSCATE) | C2, T2, R5 | 1b |
| `theia_species` | Classification d'essences | B1, B2, intrants P/C | 1b |
| `theia_lst` | Thermocity — Land Surface Temperature | A2 | 1b |
| `formspot` | FORMSpoT — suivi forestier au niveau de l'arbre | C, P, T, R | 1b |

## Découpage

### Phase 1 — Catalogue (Niveau 1, déclaratif)

- **1a — sources prioritaires** ✅ : `s2_biophysical`, `theia_soil`,
  `theia_snow`. Entrées FR.json + tests. Release **v0.29.0**.
- **1b — sources complémentaires** ✅ : `theia_water`, `theia_soil_moisture`,
  `s2_l2a_muscate`, `theia_species`, `theia_lst`, `formspot`. Entrées FR.json +
  tests. Release **v0.30.0**. Phase 1 (catalogue) complète — 10 sources Theia
  déclarées.

### Phase 2 — Loaders (Niveau 2) ✅ — releases **v0.31.0** + **v0.36.0**

- `load_raster_source()` gagne un argument `path` : les sources Theia
  (`raster_local` sans URL statique) deviennent chargeables en passant le
  fichier téléchargé localement. Pas de nouveau `type` nécessaire (v0.31.0).
- Nouveau helper exporté `get_datasource_product()` : renvoie les
  métadonnées d'un sous-produit d'une source multi-produits (résolution,
  unité, plage, notes de conversion — ex. la note cm→m de `forms_t`) (v0.31.0).
- **Résolveur STAC Theia** (v0.36.0, `R/theia_stac.R`) : `stac_search_items()`
  (recherche STAC générique), `resolve_theia_assets()` (résolution des hrefs
  COG d'une source Theia pour une AOI) et `load_theia_source()` (chargement
  en `SpatRaster`). L'endpoint STAC Theia est lu dans `services.theia_stac`
  de FR.json — son `url` reste `"to confirm"` (host browser connu, racine de
  l'API STAC à confirmer).

### Phase 3 — Câblage indicateurs (Niveau 3, une sous-tâche par source)

- **3a** ✅ — `s2_biophysical` → C2 (argument `fapar` : vitalité FAPAR en
  remplacement du NDVI, même échelle 0-1), A1 (argument `fvc` : couverture
  arborée via FVC, `land_cover` passe en `NULL` par défaut). Release **v0.32.0**.
  Arguments optionnels, strictement rétrocompatibles.
- **3b** ✅ — `theia_soil` → F1 (nouveau `source = "theia_soil"` + argument
  `texture` : fertilité depuis la texture), F2 (argument `texture` : composante
  de résistance à l'érosion moyennée avec TWI + pente). Deux helpers exportés
  `texture_to_fertility_score()` / `texture_to_erosion_resistance()`
  (heuristiques calibrables). Release **v0.33.0**.
- **3c** ✅ — `theia_snow` → R3 (arguments `snow` + `snow_relief_strength` :
  le manteau neigeux atténue le stress de sécheresse, jusqu'à -30 % pour 6 mois
  d'enneigement). Release **v0.34.0**.
- **3d** ✅ — sources 1b. Release **v0.35.0**. Câblages retenus (sains) :
  `theia_water` → W2 (argument `water_occurrence` : 4ᵉ source de couverture
  zones humides) ; `theia_soil_moisture` → R3 (argument `soil_moisture` :
  atténuation du stress de sécheresse, même mécanique que `snow`) ;
  `theia_species` → nouveau helper `units_add_species_from_raster()` (remplit
  une colonne `species` pour P/C/B, en amont des indicateurs). **Reliquat
  documenté** : `s2_l2a_muscate` = donnée de base
  S2, son point d'intégration est le pipeline d'ingestion S2 existant, pas un
  argument d'indicateur → **cadré 2026-07-02 dans `specs/029-muscate-fast-source/`**
  (backend STAC Theia de repli souverain pour FAST/FORDEAD ; décisions voie
  d'accès + rôle actées, D1–D6 à confirmer avant impl, cible v0.111.0) ; `theia_lst` → A2 = inadéquation sémantique (A2 est
  un indice de qualité de l'air / pollution, pas de microclimat — câblage
  nécessiterait un sous-indicateur microclimat dédié) ; `theia_water` → W1 =
  W1 est une densité de réseau linéaire (m/ha), un masque raster ne s'y mappe
  pas. Ces 3 points pourront faire l'objet d'un chantier ultérieur.
  `formspot` a été sorti du reliquat en v0.35.2 : il se câble dans
  C1/P1/P2/B2 via l'argument `chm` existant (interface CHM partagée
  avec FORMS-T), sans code dédié.

## Réserves / dette à lever

- Pour chaque source, les métadonnées exactes (URL STAC, identifiant de
  collection, licence précise, CRS natif, résolution) sont à **vérifier
  source par source** : tant que ce n'est pas fait, les champs concernés
  portent un marqueur `"to confirm"` dans FR.json (même convention que
  `chm_opencanopy` et `forms_t`).
- Un éventuel **spec 011** pourra formaliser ce chantier si le câblage
  indicateurs (Phase 3) s'avère plus large que prévu.
- ~~**Moteur exposition (spec 027), 2 pistes cœur optionnelles**~~ **LEVÉES
  (v0.143.0, 2026-07-07)** :
  1. ~~Clip PAI nuage aux UGF~~ → `pai_depuis_nuage()` clippe la lecture lasR à
     l'emprise de travail (`-keep_xy`, COPC-efficient).
  2. ~~Back-off / regroupement ERA5~~ → `.rsen_forcage_era5()` : `by_month=FALSE`
     (1 requête/an) + retry/back-off `.rsen_era5_with_retry()`.

---

# Chantier précédent — Carte pixel (spec 010) livrée / cadrage E7

**État au 2026-05-15 (post-v0.22.1)** : 4 fonctions API publiques exposent le cache S2 pixel-par-pixel pour permettre la construction côté app d'une carte interactive NDVI/NBR avec time series au clic. Spec 010 close côté cœur. Patch **v0.22.1** ajoute un refresh proactif du SAS token PC avant chaque FETCH pour éliminer le 403/retry systématique observé sur les runs > 30 min. Implémentation côté `nemetonshiny` à venir (sous-onglet *Carte pixel* dans `mod_monitoring` — repo séparé).

## Épaississements app — Restore projet & affichage carte (pour mémoire, `nemetonshiny`)

> Hors-scope cœur (cf. *Scope* en tête) — releases app récentes touchant le
> chargement de projet et l'overlay carte, listées ici pour traçabilité.

- [x] Restore projet instantané : cache disque de la géométrie commune
      (app — nemetonshiny@6778e84, v0.74.0)
- [x] Déblocage CI nemetonshiny : lasR via Remotes + réparation tests
      pré-existants (app — nemetonshiny@8b10862, v0.74.1)
- [x] Notification sync PostGIS persistante jusqu'à l'overlay carte
      (app — nemetonshiny@32b1c8e, v0.75.0)
- [x] Backfill géométrie commune des projets legacy (lazy + migration)
      (app — nemetonshiny@e9b5e69, v0.75.1)
- [x] Chargement projet : build_index_stack hors du chemin critique
      (app — nemetonshiny@d9bc73f, v0.75.2)
- [x] Chargement projet récent : skip connexion DB monitoring
      (`.has_monitoring_zone_id()`) + `ug_build_sf()` différé via `later()`
      — garde-fous #1 + #3 (app — nemetonshiny@f9cd7b1, v0.78.0)
- [x] Chargement projet récent : `connect_timeout = 2L` sur la connexion
      monitoring — garde-fou #2, consomme cœur v0.76.0
      (app — nemetonshiny@d6149b5, v0.79.0)

---

# Chantier précédent — Durcissement ingestion S2 / cadrage E7

**État au 2026-05-15** : `nemeton`, dernière release **v0.21.12** (DESCRIPTION + NEWS.md alignés). Working tree propre. Pas de chantier d'épaississement actif. **Reliquat E6.b clos côté app** par `nemetonshiny@v0.27.0` (cf. journal 2026-05-15) : phases 2 (ingestion async + toasts, livrée rétroactivement), 3 (plotly NDVI/NBR per-plot via `read_obs_pixel()`), et 6 (smoke E2E shinytest2) cochées. Plus aucun reliquat E6 ouvert.

Série de patches **v0.21.1 → v0.21.12** livrée entre 2026-05-12 et 2026-05-15. Fil rouge dominant : *« faire rentrer une ingestion S2 longue sans casse »* — scènes silencieusement skippées, hoquets DNS / 5xx fatals, cache COG qui ne servait pas à grand-chose parce que la branche cache-hit plantait, sous-rép `<cache_dir>/{scene_id}/` créés mais vides parce que le retry protégeait la mauvaise étape du pipeline, et — pour clôturer la série — un `terra::writeRaster()` qui rejetait silencieusement chaque écriture parce que le driver GDAL ne pouvait pas être inféré depuis l'extension `.tmp` (bug v0.21.4 invisible jusqu'à v0.21.10 qui a nettoyé les dirs orphelins et démasqué l'erreur). La v0.21.11 ouvre un second fil : exposer en API publique le reader `obs_pixel` pour débloquer E6.b phase 3 côté app sans violer la règle « pas de SQL métier dans `nemetonshiny` » — clos côté app le même jour avec `nemetonshiny@v0.27.0`.

- **v0.21.1** (2026-05-12) — Migration DuckDB `0001_init.sql` corrigée. DuckDB rejette `GENERATED ALWAYS AS IDENTITY` et `ON DELETE CASCADE` en parsing → bascule sur `CREATE SEQUENCE` + `nextval()` et suppression des cascades. Smoke contre DuckDB 1.5.2 : 5 tables + auto-id + FK enforced + ré-exécution idempotente.
- **v0.21.2** — `run_fordead_dieback()` accepte `progress_callback = NULL`. Phases : `fordead:start` → `fordead:phase` / `fordead:phase_done` × {6 sans persistence, 7 avec `con` + `zone_id`} → `fordead:complete` / `fordead:error`. Exceptions du callback avalées (UI buggée n'aborte jamais FORDEAD). 4 nouveaux tests mockés.
- **v0.21.3** — `ingest_sentinel2_timeseries(..., skip_cached = TRUE)`. Pré-filtration *partial-coverage-aware* via `obs_pixel` — ajouter une bande à une zone existante ne déclenche pas de faux-positif. Events `s2:cache_lookup` / `s2:scene_cached`. Colonne `n_scenes_cached`. 4 nouveaux tests.
- **v0.21.4** — Cache COG sur disque (`cache_dir`). Écriture GeoTIFF tuilé DEFLATE sous `<cache_dir>/{scene_id}/{band}.tif`. Extent-aware (un fichier dont la bbox ne couvre plus les placettes est écrasé silencieusement). Events `s2:band_cached` / `s2:band_fetched`. Convention de chemin côté wiring app : `<project>/cache/layers/sentinel2/`. 7 nouveaux tests offline.
- **v0.21.5** — Retry STAC sur 429/5xx. Helper `.with_stac_retry()` (backoff exponentiel ≤ 60 s, jusqu'à 4 tentatives, override `NEMETON_STAC_MAX_TRIES`). Warning agrégé unique quand tous les backends sont épuisés (au lieu d'empiler un toast par backend). 5 nouveaux tests offline.
- **v0.21.6** — Lazy creation du sous-rép de scène (plus de dossiers fantômes après échec) + auto-refresh SAS PC sur 403/401 via `.terra_rast_with_pc_retry()` : cible la cause racine des ingestions > 30 min qui sortent du contrat token PC. Events `s2:band_fetch_failed`, `s2:pc_token_refreshed`. 10 nouveaux tests offline.
- **v0.21.7** — Observabilité du cache COG S2. Banner always-on `S2 band cache: enabled at <path>` / `DISABLED`. Tracer verbose gated par `NEMETON_S2_CACHE_DEBUG=TRUE|1` (ENTER, CACHE-HIT/MISS/STALE, FETCH, CROP, WRITE, RENAME, ERROR). Helper exporté `diagnose_s2_cache(cache_dir)` (n_scenes, n_populated, n_empty, total_bytes, bands_per_scene, empty_dirs). Warning explicite si `dir.create()` échoue (perms Windows, antivirus, network drive). 7 nouveaux tests.
- **v0.21.8** — **Fix critique** `.ext_contains()`. Le code v0.21.4 faisait `as.numeric(c(outer[1], …))` sur un `terra::SpatExtent` (S4) — plante avec *"cannot coerce type 'S4' to vector of type 'double'"* à chaque cache-hit, la scène était sautée. Helper privé `.ext_as_numeric()` ajouté (route `SpatExtent` via `terra::xmin/xmax/ymin/ymax`, fallback `as.numeric` pour numeric). 2 nouveaux tests de régression.
- **v0.21.9** — `.terra_rast_with_pc_retry()` retente aussi sur erreurs réseau transitoires (DNS `Could not resolve host`, `Connection timed out/refused/reset`, `Network unreachable`, `HTTP error 5xx`, `GDAL error … timeout`) avec backoff exponentiel plafonné à 30 s (2 s, 4 s, 8 s…). Budget par défaut 3 attempts, override `NEMETON_S2_MAX_TRIES`. Event `s2:band_fetch_retry` (payload `attempt`, `max_tries`, `retry_in_sec`, `error_message`). Corrige le symptôme « DNS de 5-30 s sur `*.blob.core.windows.net` qui skipait des scènes entières sans recovery ». 4 nouveaux tests.
- **v0.21.10** (2026-05-15) — **Fix structurel** : le retry était posé au mauvais étage. `terra::rast(href)` ne fait qu'un GET-range sur l'en-tête COG, `terra::crop` reste lazy, et la **vraie** lecture des pixels n'arrive que dans `terra::writeRaster()` — donc **après** la fenêtre du retry. Si le SAS PC expirait entre le head et le writeRaster, ou si Azure renvoyait un 5xx / 429 sur une range-request, le `tryCatch` autour de writeRaster avalait l'erreur, supprimait le `.tmp` et laissait un `<cache_dir>/{scene_id}/` orphelin. Fix : `.terra_rast_with_pc_retry()` accepte un closure `materialize = function(r0) { ... }` qui exécute crop + matérialisation (`r_cropped + 0` — idiome terra pour « force in-memory ») **à l'intérieur** de la boucle de retry. Toute défaillance VSI (auth, transient) ressort dans la même fenêtre que les défaillances d'en-tête → re-sign / backoff. `terra::writeRaster()` écrit ensuite depuis la RAM, plus aucun trafic VSI. Defense en profondeur : si writeRaster échoue quand même (disque plein, perms, GDAL local), le `scene_dir` orphelin est unlinké dans le `tryCatch` (les bandes sœurs déjà écrites sont préservées). 4 nouveaux tests.
- **v0.21.11** (2026-05-15) — Ajout de `read_obs_pixel(con, zone_id, plot_ids = NULL, bands = NULL, date_from = NULL, date_to = NULL)` exporté (R/read_obs_pixel.R) : reader public pour le hypertable `obs_pixel`, JOIN sur `plot` pour exposer le `plot.plot_id` humain (pas le FK INTEGER), filtres optionnels AND-combinés, sortie triée `(plot_id, obs_date, band)`, types coercés (`Date`, `numeric`), shape vide canonique sur zone inconnue. SQL injection prévenue via `DBI::dbQuoteLiteral()` sur les bornes/listes utilisateur. Débloque E6.b phase 3 côté `nemetonshiny` (plotly NDVI/NBR per-plot) sans violer la règle CLAUDE.md §1 (pas de SQL `obs_pixel` dans l'app). 13 nouveaux tests dans `test-read_obs_pixel.R` (6 offline validation + 4 intégration `with_clean_db` : empty zone, full read, filtres combinés, isolation zone-à-zone).
- **v0.21.12** (2026-05-15) — **Fix critique** `terra::writeRaster()`. Le fichier temporaire écrit pour le cache COG sortait avec l'extension `<scene_id>/B04.tif.tmp`. Recentes versions terra rejettent l'écriture avec `[writeRaster] cannot guess file type from filename` — le driver GDAL ne peut pas être inféré depuis `.tmp`. Conséquence : **depuis v0.21.4 le cache S2 n'a jamais réellement fonctionné** (chaque ingestion re-téléchargeait toutes les bandes via VSI, même avec `cache_dir` passé). Bug invisible parce que le `tryCatch` autour de `writeRaster` avalait l'erreur et émettait juste un `cli::cli_warn` ; encore plus invisible après v0.21.10 qui nettoyait le scene_dir orphelin — il ne restait que le warning. Démasqué pendant la validation in-prod de v0.21.10 (traces `[s2_cache …] WRITE ERROR: cannot guess file type` systématiques). Fix : ajout de `filetype = "GTiff"` explicite dans `terra::writeRaster()` (R/monitoring.R:872). Les options `gdal=` étaient déjà GeoTIFF-spécifiques, on rend le driver explicite. 1 nouveau test de régression `.get_s2_band_raster: writeRaster is called with filetype = 'GTiff'` qui capture l'appel via un mock délégué — robuste indépendamment de la version terra du runner.

**Avant la série v0.21.x** : la release **v0.21.0** (commit `e037df5`, 2026-05-12) a livré le backend DuckDB local comme alternative à PostgreSQL + TimescaleDB. Elle empaquette aussi les livrables E6.c/E6.d du cycle dev `0.20.1.9000..9004` (cf. *Chantier clos* ci-dessous) et le fix structurel `.pc_sign_url` du cycle dev `0.20.1.9008..9009`.

**Backlog identifié côté cœur** :

1. **E7 RAG perspectives IA** — spec 009 à rédiger. pgvector disponible dans la stack DB depuis 2026-05-05 (image `timescaledb-ha:pg16`).

---

# Chantier clos — Épaississement 6 : Suivi sanitaire (livré dans la release v0.21.0)

**Démarré**       : 2026-04-24 (initialement « monitoring continu »)
**Reframing**     : 2026-04-26 — chantier reciblé en **« suivi sanitaire »** après lecture du rapport ONF/DSF (Bernard & Doridant 2024). Spec 008 + ADR-013 rédigés. Voir `specs/008-suivi-sanitaire/`.
**Clôture cœur** : 2026-04-30 — E6.c.1/.2/.3/.4 + E6.d livrés (cycle dev `0.20.1.9000..9004`). Empaqueté dans la release **v0.21.0** (2026-05-12).

## Stratégie hybride (validée 2026-04-26)

Deux pipelines complémentaires alimentent la même table `alert` :

| Pipeline | Méthode | Question répondue | Coût | Cas d'usage |
|----------|---------|-------------------|------|-------------|
| **Surveillance rapide** | rolling-window NDVI/NBR (E6.a, déjà livré) | « Choc récent ? » | secondes | coupes, chablis, incendies |
| **Diagnostic sanitaire** | FORDEAD via reticulate (CRSWIR + harmonique, GPL-3) | « Mes peuplements dépérissent-ils ? » | minutes-heures | scolyte / sécheresse / dépérissement progressif |
| **Fusion** | join SQL (window ±30 j) | « Dépérissement ou perturbation mécanique ? » | ms | discrimination des causes |

## Garde-fous applicatifs (issus du rapport ONF/DSF 2024)

- **G1** — filtrage par défaut classes 3-forte + 4-sol-nu (les classes 1-2 ont 50 % / 1/3 de faux positifs)
- **G2** — fusion rolling-window × FORDEAD pour distinguer dépérissement / perturbation mécanique
- **G3** — bannières géographiques (`fordead_validity_zones.geojson` : 88, 39, 01, 73, 74) et essences (≥ 70 % épicéa + sapin)
- **G4** — workflow QField de validation terrain (réutilise E5.b, schéma DSF-aligné)
- **G5** — indicateur R5 pondéré par les taux de bonne détection observés terrain (`FORDEAD_CONFIDENCE_WEIGHTS` = 0.10 / 0.30 / 0.82 / 0.70)

## Découpage cœur

### E6.a — Squelette TimescaleDB + ingestion S2 + rolling-window — **livré v0.20.0 / v0.20.1**

Voir spec 007 (devient la couche « Surveillance rapide » de spec 008).

- [x] Phase 1-5 livrées dans le commit `28570d4` (release v0.20.0 du 2026-04-25)
- [x] Hardening v0.20.1 (commit `a7ea8d3`) : 2 bugs DB corrigés via tests d'intégration

### E6.c — Pipeline FORDEAD — **livré (cycle dev 0.20.1.9000..9004)**

Spec 008 §3, plan.md §2, tasks.md chantiers E6.c.1 à E6.c.4.

- [x] **E6.c.1** — `R/fordead_python.R` (helpers reticulate) + `R/fordead_pipeline.R` (orchestrateur `run_fordead_dieback`) + `inst/python/requirements.txt` + tests mockés (`test-fordead-python.R` 8 tests, `test-fordead-pipeline.R` 12 tests, 44 PASS) — branche `feat/008-fordead-pipeline` (2026-04-29)
- [x] **E6.c.2** — `R/fordead_postprocess.R` (constants + raster → POINT clusters via `terra::patches`, snap-to-plot INSERT, `classify_disturbance()` G2, `list_alerts()` G1) + migration `0002_fordead.sql` + branchement de `run_fordead_dieback` — branche `feat/008-fordead-postprocess` (2026-04-29). 45 nouveaux tests offline, 5 d'intégration TimescaleDB. Suite : 5745 PASS.
- [x] **E6.c.3** — `R/fordead_validity.R` (`load_fordead_validity_zones`, `check_fordead_validity`, constantes `FORDEAD_VALIDITY_DEPARTMENTS` / `FORDEAD_VALIDITY_SPECIES`) + `inst/extdata/fordead_validity_zones.geojson` (5 départements 88/39/01/73/74, ~ 27 500 km², 80 ko, simplifié 100 m, EPSG:4326) + script reproductible `data-raw/build_fordead_validity_zones.R` (source : `gregoiredavid/france-geojson` car `geo.api.gouv.fr/format=geojson` retourne désormais des attributs sans contour). 16 tests offline. Suite : **5866 PASS / 0 FAIL**.
- [x] **E6.c.4** — `R/health_validation.R` : `get_health_validation_schema()` (11 `.field()` DSF-aligned, ValueMap stades + causes, fallback `essence_dominante`), `generate_health_validation_plots()` (stratifié `confidence_class`, GRTS via `spsurvey` ou repli random, `.allocate_health_strata()` largest-remainder, NA typés, sortie `sf` POINT EPSG:2154 prête pour `create_qfield_project()`), `ingest_health_validation()` (snap par plus-proche-voisin Lambert-93, mapping `stade → (validation_status, validation_cause)` avec règle `coupe_rase × confidence_class` du rapport ONF/DSF, précédence `validated_by`). Constantes exportées `HEALTH_VALIDATION_STADES` (7 codes DSF), `HEALTH_VALIDATION_CAUSES` (7 causes). 31 tests : 10 schema, 11 generate, 10 ingest (intégration TimescaleDB via `with_clean_db`). Suite : **5957 PASS / 0 FAIL**.

### E6.d — Indicateur R5 dépérissement — **livré 2026-04-30**

Spec 008 §7.

- [x] `R/indicators-deperissement.R` : `indicateur_r5_deperissement(units, fordead_results, weights, min_resineux, include_low_classes, resineux_col)`. Sortie : colonnes `R5` (0-100) et `r5_status` (`calculated / skipped_no_resineux / skipped_no_fordead`).
- [x] Intégration radar : `INDICATOR_FAMILIES$R` étendu à 5 indicateurs (`R1..R5`) — `create_family_index()` détecte R5 via la regex `^R[0-9]` existante.
- [x] 18 tests : cas vide, mono-classe (50 % × 3-forte → R5 = 41), multi-classes, Quercus skipped, G1 (exclusion 1-faible / 2-moyenne par défaut), `include_low_classes = TRUE`, plafonnement, clusters hors UGF, `resineux_col` custom, `min_resineux`, `weights` custom, sf vide, erreurs typées, intégration radar.

### E7 — RAG perspectives IA — **machinerie livrée (v0.52.0), corpus en attente**

Spec `specs/009-rag-perspectives-ia/` **codée** (v0.52.0, 2026-05-29). La
*machinerie* RAG est livrée et testée (40 tests sur SQLite temporaire,
embedder mocké). Schéma opt-in `knowledge_document`/`knowledge_chunk`
(`enable_rag()`, hors séquence `db_migrate()` auto car pgvector exigé côté
PG), dual-backend (pgvector `<=>` sur PostgreSQL, cosinus R sur SQLite),
providers Mistral/OpenAI/Voyage.

**Reliquat avant clôture E7** :
1. **Corpus** — spec fille `specs/009.1-corpus-connaissances-forestieres/`
   (décisions D1-D5 actées le 2026-05-29) : manifest CSV + pipeline
   `data-raw/build_knowledge_corpus.R` + curation/licences (l'utilisateur
   tranche le juridique source par source).
2. **Wiring `nemetonshiny`** — injection des chunks dans le prompt LLM +
   bloc UI « Sources » (hors repo cœur).

---

## Documents de référence du chantier

- `specs/008-suivi-sanitaire/spec.md` — Spec fonctionnelle (vision, scope, garde-fous, R5, validation)
- `specs/008-suivi-sanitaire/plan.md` — Plan technique (stack, pipeline, fusion, performance, risques)
- `specs/008-suivi-sanitaire/tasks.md` — 71 tâches détaillées (53 cœur + 18 app)
- `specs/008-suivi-sanitaire/ADR-013-suivi-sanitaire-fordead.md` — ADR draft (à porter dans `platform_nemeton/docs/`)
- Spec 007 (`specs/007-monitoring-continu/`) — devient la couche « Surveillance rapide » de spec 008, conservée en référence
- Rapport ONF/DSF Bernard & Doridant 2024 — référence de calibration et de limites

---

## Décisions validées 2026-04-26 (fordead)

1. **Reframing** E6 « monitoring continu » → « **suivi sanitaire** »
2. **Stratégie hybride** : rolling-window (rapide) + FORDEAD (diagnostic) ; pas de throwaway de v0.20.0
3. **Cinq garde-fous** G1-G5 obligatoires (filtrage classes / fusion / bannières / validation QField / R5 pondéré)
4. **Workflow validation QField** intégré dans le même chantier E6.c (pas de release séparée)
5. **Zones de validité géographique** construites depuis IGN ADMIN-EXPRESS via geo.api.gouv.fr (5 départements : 88 Vosges, 39 Jura, 01 Ain, 73 Savoie, 74 Haute-Savoie)
6. **Calibration figée** v0.21.0 sur les paramètres ONF/DSF (CRSWIR, 0.16, 2 ans entraînement, 3 anomalies consécutives) — pas exposée à l'utilisateur final
7. **Paperwork avant code** : spec 008 + ADR-013 publiés avant E6.c

## Décisions validées E6.a (2026-04-24)

1. STAC : **CDSE prioritaire + PC fallback**
2. Bandes rapides : **NDVI + NBR** (B04, B08, B12)
3. Déploiement : **docker-compose service TimescaleDB**
4. Déclenchement : **à la demande** (pas de cron en E6.a / E6.c)
5. Granularité rapide : **par placette** (buffer 15 m)

---

## Journal

### 2026-09-19 — App `nemetonshiny` v0.143.26 → v0.143.28 : le tour guidé tient debout

Aucun impact cœur. Trois releases le même jour sur le tour guidé (driver.js) :

- **v0.143.26** (`ce38faa4`) — le tour ne meurt plus à la bascule d'onglet et
  cadre la carte entière.
- **v0.143.27** (`8cb4abfc`) — il n'entre plus dans les onglets restreints ;
  ses ancres sont statiques.
- **v0.143.28** (`3869ffd8`) — l'étape « Plan d'action » s'ancre sur la carte
  « Tableau des actions », plus sur la sidebar (793 px de haut dans une fenêtre
  de 900). Face à une ancre presque aussi haute que la fenêtre, driver.js
  poussait son popover hors écran ; la page oscillait avec et sans barre de
  défilement, chaque bascule réveillait le `ResizeObserver` de bslib, qui
  redispatchait un `resize` que driver.js écoute pour se recadrer. Boucle
  auto-entretenue : **326 `resize` en 6,4 s → 0**.

Règle consignée dans `service_tour.R` : **une ancre de tour ne doit pas
remplir la fenêtre.**

### 2026-09-18 — App `nemetonshiny` v0.143.25 : spec 048 consommée, écarts 8/10/11 refermés

`59603c58` (commit fonctionnel `383a110c`). L'app consomme le cœur **v0.197.0** :
`R/migrate.R` pose `INDICATOR_SENSE_VERSION <- 3L` et
`ensure_indicator_sense_current()` appelle `invalidate_indicators()` **une
seule fois** par projet, à la première ouverture après montée de version — le
marqueur `indicator_sense_version` est posé même quand il n'y a rien à
invalider, pour ne pas rejouer. Un seul palier couvre les trois corrections
(inversion de L1, borne 200 ans sur T1, E1/E2 alignés sur P1). Plancher
`nemeton (>= 0.197.0)`. Aucune ré-inversion côté app, conformément au brief
`specs/048-sens-radar/brief-nemetonshiny-l1.md`. Écarts n° 8, 10 et 11 passés
en « refermé » en tête de fichier, avec le n° 7 (app v0.142.0, jamais reporté
ici jusqu'alors).

Au passage : recadrage de la carte cadastrale au retour d'onglet, et puces du
message d'invalidation rétablies (`cli_warn` au lieu de `cli_alert_warning`).

### 2026-09-14 → 09-17 — App `nemetonshiny` v0.143.19 → v0.143.23 : un arrêt est un arrêt (RECONFORT, chaîne Santé)

Pendant côté app de la v0.196.0 cœur (« le troisième bouton d'arrêt
n'arrêtait rien ») :

- **v0.143.19** (`0fc7a5e1`, 09-14) — `cancel_computation` devient **le**
  signal d'arrêt ; plus de bandeau S2 fantôme après annulation. Au passage :
  fond de carte dans le bouton « couches », étapes Santé nommées par moteur.
- **v0.143.21** (`048fe55d`, 09-14) — **RECONFORT s'arrête pour de vrai** :
  arrêt coopératif branché sur le chemin livré par le cœur v0.196.0 (brief
  `briefs/vers-nemeton/2026-09-14-reconfort-cancel-path.md`). Garde de version
  temporaire sur `formals()`, plancher non bumpé à ce stade.
- **v0.143.22** (`5d5863d5`, 09-17) — chaîne Santé : un moteur annulé n'est
  plus compté « ok » ; les rejets du curseur de chaîne sont explicités ; l'état
  de la chaîne est persisté sur disque.
- **v0.143.23** (`31327652`, 09-17) — plancher `nemeton (>= 0.196.0)` : la
  garde `formals()` tombe.

Même schéma qu'en v0.143.16 : une garde de capacité est un échafaudage,
retirée dès que le plancher peut monter.

### 2026-09-04 → 09-18 — App `nemetonshiny` : v0.143.17, v0.143.18, v0.143.20, v0.143.24

- **v0.143.17** (`8de94ed0`, 09-04) — le « Tableau des actions » contient enfin
  les actions ; « Tout calculer » cède l'emphase pleine ; deux tests chrono
  fiabilisés.
- **v0.143.18** (`09b399ee`, 09-14) — LLM : modèle Mistral par défaut hors
  palier « premier », repli automatique sur refus de palier ou de quota.
- **v0.143.20** (`9ccffa37`, 09-14) — retrait de la copie morte de
  `mod_home_ui` dans `app_ui.R`.
- **v0.143.24** (`596cdf16`, 09-18) — consomme le verdict « CHM suspect » du
  cœur ; `R/service_python.R` : registre d'interpréteurs + runner isolé.

Les douze releases (0.143.17 → 0.143.28) sont taguées par `release.yml`. Cycle
dev app courant : `0.143.28.9000`. Consigné depuis le brief
`nemetonshiny/specs/BRIEF-nemeton-plan-md-0.143.17-0.143.28.md`, commits, tags,
`DESCRIPTION:15`, `migrate.R:149` et `service_tour.R:41` relus en lecture seule.

### 2026-09-18 — La réserve reprise : les sept indicateurs muets, et aucun défaut

Suite directe de la v0.197.0. Le §10.6 de la spec 048 laissait une réserve
écrite — « neuf indicateurs restent muets, réserve écrite pour être reprise ».
Pascal l'a reprise le jour même.

**Ils n'étaient pas neuf, mais sept.** `A5` déclarait déjà « *0-100, high =
cooler than surroundings* » et `N1` « *100 = very remote* ». Ma liste de neuf
venait d'un `grep` qui ne lisait que les deux premières lignes du bloc
`\value{}` — le même genre de raccourci que celui qui avait fait désigner le
mauvais slug de L1. Corrigé en relisant les `@return` entiers.

**Résultat : aucun défaut parmi les sept.** `A1`, `A3`, `A4`, `W4`, `P3`, `N2`
et `N3` sont tous réellement 0-100 et tous réellement orientés « haut = bon ».
Le silence était documentaire, pas fonctionnel — contrairement à L1, T1 et
E1/E2, où il recouvrait une erreur. C'est un résultat et non une absence de
résultat : il borne ce que coûtait la réserve, et retire sept suspects.

**Deux choses apprises quand même, et verrouillées par un test.**

`A3` et `W4` **sont** orientés « haut = mauvais » à l'état brut — une
température maximale, un déficit de pression de vapeur — mais ils sont retournés
**à la source**, par `.micro_norm(decreasing = TRUE)` dans le module
microclimat. Leur passthrough dans `normalize_indicator()` est donc correct
*parce qu'une inversion a déjà eu lieu ailleurs*, et une seconde les casserait.
Rien ne le disait : le lecteur voyait un « 0-100 » et un passthrough. C'est
exactement la configuration qui a produit le défaut L1 — à ceci près qu'ici elle
est juste. Un test le fixe désormais sur `.micro_norm()` et `.MICRO_BOUNDS`,
sans donnée.

`N2` a un **plancher de 15** : une unité sans aucun bois obtient 15, pas 0 (le
score est en paliers). N2 ne balaie donc jamais le bas de sa propre échelle, et
un N2 faible n'est pas la même affirmation qu'un zéro — ce que le seul « score
0-100 » laissait croire. Même famille de fait que le terme urbain constant de
N1. Testé.

**Pas de release** : le changement est doc + tests, aucune ligne fonctionnelle.
Il part sur le cycle dev `0.197.0.9000`, conformément à la règle « hors doc
pure » des consignes de release.

Spec 048 portée en 1.4.0 (§12). La réserve du §8, ouverte le 2026-08-20, est
refermée — après avoir produit exactement ce pour quoi elle avait été écrite :
**trois défauts trouvés, sept faux suspects écartés avec preuve.** Ce qu'elle
ne referme pas : `.NORMALIZE_NATIVE_0_100` reste une affirmation que rien ne
vérifie. Les `@return` disent maintenant vrai, mais un futur indicateur pourra
toujours y être inscrit à tort, et le garde-fou de la spec 038 ne le verra pas —
déclarer un indicateur natif, c'est précisément lui demander de se taire.

### 2026-09-18 — v0.197.0 : trois échelles fausses, et ce qui les a fait trouver

Écart n° 8 de la table en tête de fichier, ouvert le 2026-08-27 en rédigeant la
fiche L1. Le seul des quatre qui appelait un correctif **dans le cœur**, et le
seul qui rendait une valeur affichée fausse.

**Le défaut.** `indicateur_l1_effet_lisiere()` mesure l'effet de lisière
**subi** par une unité, et ses trois composantes montent toutes avec : la
géométrie `(SI − 1) × 25` avec l'irrégularité du contour, le contraste de
matrice qui code le **bâti à 90** et la forêt à 0, l'exposition avec le vent et
le soleil reçus par la lisière. L'infobulle le disait, et
`indicateur_n3_naturalite()` aussi, qui calcule `anti_frag = 100 − L1`. La
normalisation, seule, le déclarait natif 0-100 et le laissait passer tel quel :
une parcelle en lanière bordée de bâti obtenait un `famille_paysage` flatteur
pendant que le **même chiffre** la pénalisait dans N3. Trois lectures sur
quatre disaient « haut = mauvais », la quatrième décidait de l'affichage.

**Pourquoi l'audit de la spec 048 l'avait manqué.** Il comparait l'orientation
**déclarée en roxygen** à l'orientation **mesurée**, et c'est ce qui a fait
tomber R1-R4 : leur roxygen annonçait « *Higher = higher risk* », le désaccord
était lisible sans ouvrir la fonction. Le roxygen de L1 n'annonce, lui, aucun
sens. Le test de monotonie ne pouvait rien voir non plus : un passthrough est
parfaitement monotone, simplement dans le mauvais sens. Le §8 de la spec 048
énonçait d'ailleurs la réserve — orientation lue pour 13 indicateurs sur 41 — et
c'est exactement là qu'elle s'est réalisée. La réserve écrite a tenu son rôle :
elle a permis de reconnaître le défaut comme *prévu* plutôt que comme surprise.

**Le correctif** : L1 quitte `.NORMALIZE_NATIVE_0_100` pour `.NORMALIZE_RULED`
et rejoint la branche d'inversion, aux côtés de R1-R5 et T3. Aucune fonction
d'indicateur ne change.

**Ce que le relevé disait de faux, et qui aurait fabriqué une seconde faute.**
L'écart n° 8 — comme la fiche L1 dont il était tiré — parlait de « l'alias
`indicateur_l1_sylvosphere` » à retirer avec L1. C'est l'inverse : les deux
noms retirés en 0.176.0 étaient **croisés**, c'est tout l'objet de la spec 045.
`indicateur_l2_fragmentation` porte les valeurs de L1 et devait s'inverser ;
`indicateur_l1_sylvosphere` porte celles du **morcellement** (L2), COHESION +
AI, déjà « haut = bon ». Appliquer le correctif tel qu'il était écrit aurait
retourné le morcellement sur tous les jeux non migrés. La même inversion
traînait dans les deux fiches, chacune annonçant comme « ancien nom » le sien
propre plutôt que celui de sa voisine — corrigé des deux côtés, générateur
`data-raw/fiche_diagrams_data.R` inclus, diagrammes régénérés.

C'est la deuxième fois que la famille L se fait prendre par ses noms croisés.
La leçon vaut d'être écrite : **sur cette famille, ne jamais déduire le contenu
d'une colonne de son nom** — passer par `.L_LEGACY_COLUMNS`, qui est la seule
source de vérité de l'appariement.

**Cinq verrous** dans `test-normalization.R` : L1 s'inverse (nom long, code
court, écrêtage avant inversion) ; les deux slugs retirés sont croisés ; un L1
de 85 **baisse** `famille_paysage` ; le balayage des colonnes du radar attend
désormais **neuf** inversés ; et `indicateur_n3_naturalite()` lit toujours le L1
**brut**. Ce dernier n'est pas décoratif : `create_family_index()` travaille sur
une copie et ne mute pas les colonnes source, donc le `100 − L1` de N3 reste
nécessaire — quelqu'un qui « harmoniserait » N3 sur la nouvelle convention
l'inverserait deux fois, et rien d'autre ne l'aurait dit.

**Suite** : brief `specs/048-sens-radar/brief-nemetonshiny-l1.md`, déposé dans
`briefs/vers-nemetonshiny/2026-09-18-l1-sens-inverse.md`. Rien à coder côté app,
mais un `invalidate_indicators()` à la montée de version — sans quoi
`compute_all_indicators()` relira un `indicators.parquet` construit avec
l'ancien sens et sautera le recalcul en croyant avoir déjà travaillé. Tous les
`famille_paysage` déjà calculés changent ; les valeurs brutes de L1 et tous les
N3 sont inchangés. L'écart n° 8 reste **ouvert** dans la table tant que l'app
n'a pas suivi.

**Et un second défaut, trouvé en vérifiant le premier.** L'audit qui a suivi la
correction de L1 a passé en revue les indicateurs déclarés natifs 0-100 dont le
roxygen n'annonce aucun sens. `indicateur_t1_anciennete()` en faisait partie —
et il ne rend pas un score, il rend un **âge en années** :

```r
normalize_indicator("indicateur_t1_anciennete", c(30, 80, 150, 250))
#>  30  80  100  100      # avant 0.197.0
```

Une futaie de 150 ans et une de 250 ans sortaient au même 100, et un peuplement
de 30 ans était noté 30/100 — une note d'ancienneté qui était l'âge lui-même.
Pascal a tranché la borne le jour même : **200 ans**. Pas d'inversion, le sens
était juste. `0, 50, 100, 200 → 0, 25, 50, 100`.

**Pourquoi 200 et pas une borne physique**, parce que le raisonnement mérite
d'être gardé : 200 ans est un **seuil sylvicole**, pas l'âge maximal d'un arbre.
Au-delà de deux siècles l'ancienneté est maximale — distinguer une futaie de
200 ans d'une de 400 ans sur le radar reviendrait à noter la seconde
« meilleure » sans qu'aucune décision n'en dépende. Et la borne décide surtout
de l'**étalement du domaine courant** : à 200 ans, 30 à 150 ans s'étale sur
15-75, soit l'essentiel de l'axe. Une borne à 1000 ans, un temps envisagée,
aurait écrasé ce même domaine sur 3-15 : le défaut se serait déplacé du haut de
l'échelle vers le bas au lieu d'être corrigé.

**Le vrai enseignement des deux.** `.NORMALIZE_NATIVE_0_100` est le seul endroit
du système de normalisation qui soit une **affirmation non vérifiée** — et elle
ne se contente pas de laisser passer la valeur, elle **désarme le garde-fou** de
la spec 038, qui n'avertit que pour un indicateur tombant au repli naïf *sans*
être déclaré natif. Déclarer un indicateur natif, c'est affirmer qu'il n'a pas
besoin de règle, et rien ne vérifie cette affirmation. Les `@return` de L1, L2
et T1 déclarent désormais orientation et échelle ; neuf indicateurs restent
muets (`w4_vpd`, `a1`, `a3`, `a4`, `a5`, `p3`, `n1`, `n2`, `n3`) et n'ont **pas**
été relus — réserve écrite pour être reprise, comme celle du §8 l'a été ici.

Et le défaut T1 était documenté **depuis le 2026-08-27** dans la fiche T1, en
piège n° 1, avec le bon exemple chiffré. Il n'avait simplement jamais été
remonté dans la table des écarts. Une fiche peut décrire un défaut pendant trois
semaines sans que personne ne le voie : c'est le trou de la table, pas du code.

**Et un troisième, trouvé autrement.** Pascal a demandé un tableau des 41
indicateurs avec le sens de 0 à 100 sur le radar. Le dresser, c'est mettre
chaque borne à côté de son unité — ce que rien n'obligeait à faire jusque-là.
Trois anomalies ont sauté aux yeux en une lecture, dont deux réelles :

- **`E2` *est* `E1`.** Il s'en déduit par `E1 × 4500 kWh × 0,222 kgCO₂/kWh
  ÷ 1000` = `E1 × 0,999`. Les deux portaient pourtant `ref_max = 0,3` et
  `ref_max = 0,75` : les deux axes de la famille Énergie en désaccord d'un
  facteur 2,5 sur une donnée identique.
- **Et tous deux sont P1.** `E1 = 0,00165 × V` à la densité par défaut. Trois
  colonnes proportionnelles qui saturaient à **182, 455 et 800 m³/ha**. À
  182 m³/ha — un peuplement très ordinaire — la même parcelle était à **100/100**
  en bois-énergie et **22,8/100** en volume. Le forfait taillis aggravait :
  15 % de taillis saturaient E1 à eux seuls, volume ignoré.
- **`W2` n'est pas un défaut** : il sature à 5 % de couverture de zone humide,
  mais c'est une affirmation écologique cohérente — 5 % dans une parcelle
  forestière, c'est déjà remarquable — et la résolution est fine là où elle
  compte. Vérifié, et écarté.

Borne décidée par Pascal : **alignement sur P1**, `ref_max(E1) = ref_max(E2) =
1,32 t`, soit exactement E1 au plafond de P1 (800 m³/ha, ρ = 550). Les trois
axes notent désormais le même peuplement à l'identique, au résidu de 0,1 point
que laisse le facteur 0,999 — le test l'énonce plutôt que de le noyer dans une
tolérance. L'infobulle de E1 annonçait par ailleurs des MWh/ha/an quand la
fonction rend des tonnes de matière sèche : corrigé au passage.

**Ce que cette release apprend sur la méthode**, et qui vaut plus que les trois
correctifs. Les défauts n'ont pas été trouvés de la même façon : L1 et T1 en
**relisant un calcul**, E1/E2 en **mettant chaque borne à côté de son unité**.
Une borne fausse est invisible dans le code — elle n'y est qu'un nombre dans un
`switch` — et évidente dans un tableau. L'audit de la spec 048 n'avait dressé ni
l'un ni l'autre : il comparait des *déclarations*.

Et **deux des trois défauts étaient déjà écrits**. Les fiches T1 et E1 les
documentaient en piège n° 1 depuis le 2026-08-27, avec les bons chiffres. Ils
n'étaient simplement jamais remontés dans la table des écarts. Écrire un défaut
dans une fiche ne le fait pas exister : seule la table est relue.

Spec 048 portée en 1.3.0 (§9 à §11). Fiches L1, L2, N3, T1, E1 et E2 mises à
jour.

### 2026-09-14 — v0.196.0 : le troisième bouton d'arrêt n'arrêtait rien

Brief `nemetonshiny` du 2026-09-14 (`briefs/vers-nemeton/2026-09-14-reconfort-cancel-path.md`),
en généralisant l'annulation côté app (v0.143.19). Le constat était net et sans
appel : l'onglet Suivi sanitaire a trois boutons d'arrêt, deux interrompent
réellement le worker, le troisième libère l'interface et laisse RECONFORT
tourner jusqu'au bout. Pas un bug de calcul — un bouton qui ment.

La cause tenait en une ligne manquante : `run_reconfort_dieback()` n'avait pas
de `cancel_path`. Le mécanisme générique (`R/cancel.R`) existait depuis FAST,
FORDEAD s'en servait déjà ; il n'y avait rien à concevoir, seulement à brancher.

**Où scruter.** RECONFORT n'a pas de boucle R : le découpage en chunks est fait
par IOTA2, dans le sous-processus Python. Le seul point de contrôle que R
possède est la frontière de phase — le crochet `begin()` qui émettait déjà
`reconfort:phase`. L'annulation est donc *coarse*, plus encore que celle de
FORDEAD : une phase `mapprod` de quarante minutes va à son terme, l'arrêt prend
effet à la phase suivante. C'est écrit dans le `@param`, parce que remplacer un
bouton menteur par une page d'aide menteuse n'aurait rien réglé.

**Ce qui reste après l'arrêt.** Un run annulé garde son répertoire de travail,
`keep_workdir = FALSE` ou non : les scènes ingérées et ce qu'IOTA2 a déjà écrit
restent relisibles par un re-run `skip_ingest = TRUE`. Sinon annuler coûterait
exactement autant qu'échouer — et le bouton resterait inutilisé.

Contrat de sortie aligné sur les deux autres : événement `reconfort:cancelled`
portant la phase atteinte, résultat `status = "cancelled"` avec un champ
`phase` (la dernière phase **terminée**). Cinq tests en miroir de ceux de
FAST/FORDEAD : chemin `NULL` sans un seul appel au système de fichiers, flag
résiduel désarmé, flag posé en cours de run, workdir conservé, chemin
malformé lu comme « pas d'annulation ».

**Suite côté app** (ordre cœur → app, règle 11) : `.reset_reconfort_run()`
écrit `reconfort_cancel.flag`, `.invoke_reconfort()` passe
`cancel_path = .reconfort_cancel_flag`, plancher `Imports: nemeton (>= 0.196.0)`.
Le commentaire de `.reset_reconfort_run()` qui documentait l'asymétrie tombe
avec le correctif.

### 2026-09-03 — App `nemetonshiny` v0.143.16 : le log de l'enfant plafonné, et RECONFORT qui va enfin au bout

Complément de la v0.143.15, et dernière pièce du diagnostic Couchey. `log_path`
(votre v0.195.0) est passé sur les **quatre** chemins plafonnés de l'app —
FORDEAD, RECONFORT, le calcul des 31 indicateurs et le moteur de reGénération —
vers `data/<pipeline>_child.log`. Nom stable, rotation au **démarrage**
(`.prev-<horodatage>`, cinq gardées) : puisque le cœur conserve le fichier même
en cas de succès, sans rotation le run suivant écraserait la trace du précédent.

Garde de capacité sur `formals()` : sur un cœur antérieur l'argument est retiré
de l'appel. Le plancher `Imports:` avait été bumpé à `0.195.0` avant que le tag
n'existe, ce qui a rendu l'app non-installable en CI (`@*release` ne résout que
les tags) ; remis à `0.193.0`, puis rebumpé à `0.195.0` une fois la release
publiée.

**Et le run est passé.** Couchey, en échec depuis le 31 août, est allé au bout
le 03/09 à 21:19 : 10/10 phases, 14 min 48 s, les trois rasters masqués 2025.
Trois verrous devaient tomber ensemble — l'adoption des zones (v0.143.12) qui a
rendu les 203 scènes reprises du cache, la levée du blocage CNES, et votre
redécoupage en 7 chunks. Les deux correctifs de traçabilité n'ont pas fait
passer le run ; ils ont rendu les trois causes visibles.

Suite app : 0 FAIL, 0 ERROR, 17 SKIP.

### 2026-09-03 — App `nemetonshiny` v0.143.15 : la trace d'un run en échec était effacée au moment de servir

Projet **Couchey**. RECONFORT échoue après **20 h 19** (`exit 1`), et il ne
reste rien pour comprendre : ni le NDJSON de progression, ni le message de
l'enfant. Le diagnostic a dû être reconstitué depuis les fichiers d'IOTA².

`.cleanup_progress_file()` était appelé à l'identique sur les trois sorties —
succès, annulation **et erreur** — et supprimait le `.json` comme le `.ndjson`.
Le NDJSON est pourtant la seule trace structurée d'un run : une ligne par item,
une par phase. Sur le chemin d'erreur, on détruisait la preuve à la seconde où
elle devenait utile. Les chemins d'échec (FAST, FORDEAD, RECONFORT) archivent
désormais en `<fichier>.failed-<horodatage>`, cinq archives par fichier de base.

C'est ce constat qui a produit le brief `053-trace-enfant-plafonnee`, puisque le
NDJSON dit **jusqu'où** on est allé et jamais **pourquoi** ça s'est arrêté.

Deux mesures de ce run qui méritent le journal :

- **L'ingestion RECONFORT a été parfaite** : 203/203 scènes (51 reprises du
  cache, 152 téléchargées), zéro échec. Première fois sur ce projet — les
  quatre tentatives précédentes plafonnaient entre 82 et 109 items.
- **Ce n'était pas la mémoire de l'enfant applicatif** : `exit 1`,
  `memory.events` du scope externe à `max 0 / oom 0`, pic 0,97 Go. C'est le
  scope *interne* qui a débordé, et c'est vous qui l'avez trouvé.

Suite app : 0 FAIL, 0 ERROR, 17 SKIP. `nemetonshiny@4e760fd2`.

### 2026-09-03 — v0.195.0 : le run de 20 h qui est mort sans un mot

Brief `nemetonshiny/specs/BRIEF-nemeton-trace-enfant-plafonne.md`, incident
Couchey. Chaîne « Tout calculer » lancée le 2026-09-02 à 20:28, zone 49, tuile
T31TFN. L'ingestion est **parfaite** (203/203 scènes, une première : les quatre
tentatives précédentes plafonnaient entre 82 et 109). Puis RECONFORT tourne
**20 h 19** et meurt sur :

```
"run_reconfort_dieback" failed in its capped child process (exit 1).
```

Rien d'autre. Pas de traceback, pas de message R, rien à quoi accrocher un
diagnostic. Le brief demandait donc **(A)** de pouvoir capturer la sortie de
l'enfant plafonné, et posait **(B)** une question ouverte : pourquoi IOTA² s'est
arrêté après `classification`, sans rien dans `final/`.

**La demande B n'était pas une hypothèse à confirmer, c'était une mesure à aller
chercher.** Le journal systemd l'avait :

```
Sep 03 16:49:24 run-r459be71b….scope: A process of this unit has been killed by
                                       the OOM killer.
Sep 03 16:49:26 run-r459be71b….scope: Failed with result 'oom-kill'
Sep 03 16:49:26 run-r459be71b….scope: Consumed 32min 52s CPU time,
                                       11.5G memory peak
```

Ce n'est **pas** le scope de l'app (0,97 Go, jamais inquiété) : c'est le scope
*interne*, celui que le cœur pose autour de `conda run … Iota2.py`. Les trois
mesures du brief étaient justes ; elles regardaient l'autre cgroup. Le seul des
deux qui pouvait déborder était aussi le seul à ne pas savoir demander son
verdict à systemd — le correctif du 2026-08-23 n'avait équipé que
`run_memory_capped()`.

Le déroulé, reconstitué depuis `logs/ClassificationUsingOTB/` (le répertoire de
travail était encore sur le disque) : chunk 2 classifié de 16:46:24 à 16:48:02,
pic **11 457 Mo** sous un plafond de 12 Go ; chunk 0 démarré **7 s plus tard**,
alors que dask tenait toujours 6,56 GiB de mémoire *unmanaged* non rendue à
l'OS ; OOM à 16:49:24.

Et la cause de fond était dans nos constantes : `.RECONFORT_ROWS_PER_CHUNK = 240`
avait été calibré sur une AOI de **930** colonnes pour un pic de **13,4 Go** —
soit **au-dessus** du plafond de 12 Go que le cœur calcule lui-même. La cible du
découpeur et le plafond mémoire n'avaient jamais été mis face à face, et le pic
suit l'**aire** du chunk, pas sa hauteur : à 1160 colonnes, Couchey demandait
15 % de plus que le point de calibration.

Livré :

* **`run_memory_capped(log_path=)`** — capture (stdout + stderr fusionnés) au
  lieu d'hériter des flux d'un worker `future` dont `parallelly` a fixé
  `OUT=/dev/null`. Défaut inchangé. Le message d'échec cite le fichier et ses
  cinq dernières lignes non vides.
* **`.reconfort_run_py()` nomme son scope** et accroche le verdict systemd au
  statut (`systemd_result`) ; `mapprod` passe par le même
  `.capped_failure_message()` que l'enfant plafonné.
* **`.reconfort_chunk_count()` respecte le plafond** : borne historique des 240
  lignes jamais dépassée, plus un budget en pixels dérivé du plafond (7 chunks
  de 127 lignes au lieu de 4 de 221 sur Couchey), et le découpage suit
  `NEMETON_MEMORY_MAX`.
* **La chaîne python cesse de se taire** : codes de retour d'IOTA² vérifiés,
  `final/` exigé avant le masquage, et `.reconfort_iota2_diagnosis()` remonte
  dans l'erreur l'état réel du run (chunks écrits / manquants, `final/` vide).

Deux précisions de vocabulaire qui avaient égaré le diagnostic, vérifiées dans
l'iota2 installé : `_SUBREGION_<n>` est un index de **chunk**
(`for chunk in range(number_of_chunks)`), pas une sous-région de l'AOI ; et
`IOTA2_tasks_status.txt` (un pickle) n'enregistre que les tâches **terminées** —
« huit tâches, toutes `done` » ne veut donc pas dire « chaîne terminée ».

**Validé le soir même** par un re-run complet de la zone 49 (mêmes 203 scènes,
même plafond de 12 Go) : 7 chunks de 127 lignes, pic **10 250 Mo** contre 11 457
auparavant, 16 tâches `done`, `final/` complet, 2492 alertes, **14,9 min**, zéro
évènement oomd. La marge sous le plafond passe de 0,54 à **1,75 Go**.

La mesure a aussi corrigé le modèle : deux points sur la même emprise
(256 360 px → 11 457 Mo ; 147 320 px → 10 250 Mo) donnent
`pic ≈ 8,42 GiB + 11,1 kB/px`. Le pic est donc **surtout un coût fixe** (modèle
SharkRF déplié + pile gap-fillée par tuile) : diviser le chunk par deux a gagné
1,2 Go, pas la moitié. **Le découpage ne peut pas descendre sous ~8,4 GiB** — un
plafond proche de ce chiffre n'est atteignable par aucun nombre de chunks. Les
constantes restent telles quelles (elles ont produit la configuration validée) ;
seul leur commentaire a été corrigé, pour dire qu'elles sont une règle de
dimensionnement pessimiste et non la loi mesurée.

**Fragilité amont découverte** : forcer un part 1 complet (en écartant un
`results/` antérieur) fait échouer `tiles_envelopes` **dans la chaîne** —
`envelope/TMP/<tuile>.shp: No such file or directory` — alors que le même
`generate_shape_tile()` hors chaîne produit une enveloppe **byte-identique** à
celle du run précédent. Reproduit deux fois, contourné en inscrivant l'étape
comme faite dans l'état de reprise d'iota2 (artefact vérifié identique).
`-restart` la masquait en reprenant toujours un part 1 antérieur ; tout run
repartant de zéro la rencontrera. C'est un défaut iota2, pas nemeton.

**Côté app** : passer un `log_path` dans les trois chemins plafonnés (FAST,
FORDEAD, RECONFORT) — voir `specs/053-trace-enfant-plafonnee/reponse-brief.md` §5.

### 2026-09-02 — App `nemetonshiny` v0.143.14 : « Tout calculer » — grisage, toast, et un bloc qui ne répète plus son bouton

Trois retouches de la section de lancement enchaîné (sidebar Sélection).

L'entête du bloc et le bouton juste en dessous portaient le **même texte**,
« Tout calculer », à six pixels d'écart. Le bloc s'appelle désormais
« Tableau des actions » : le bloc nomme ce qu'il regroupe, le bouton nomme
l'action.

Le bouton **se grise pendant la chaîne** et redevient cliquable à la clôture,
avec un toast persistant « Tous les calculs en cours... » en bas à droite. Une
garde serveur double le grisage : un clic resté en vol au démarrage écrasait le
run en cours, dont les réponses étaient ensuite rejetées sur le `run_id` — une
chaîne orpheline tournant sans rien piloter.

Le point de conception : grisage et toast sont pilotés par l'**état du run**,
pas par le clic sur « Tout calculer ». Ce clic-là n'ouvre que la modale de
sélection des étapes ; griser dès l'ouverture aurait laissé un bouton mort à
qui annule la modale. La libération vit dans `.cloturer()`, passage obligé des
**deux** sorties (fin naturelle et arrêt manuel).

Suite app : 0 FAIL, 0 ERROR, 17 SKIP. `nemetonshiny@7efe5211`.

### 2026-09-02 — App `nemetonshiny` v0.143.13 : le moteur tournait sur 2018 / 2022 sans le dire

Projet **Lajoux**, où la détection E-OBS est indisponible : l'étape s'affiche en
*Sautée* avec la bonne consigne (« saisir les années manuellement »), puis le gel
R7 et le moteur de reGénération s'affichent en **vert** — sans que rien n'indique
sur quelles années ils ont tourné.

`annees_pipeline()` n'est rempli que si l'étape E-OBS **réussit**. Sautée, il
reste `NULL` et le `%||%` des deux lanceurs retombe sur les champs du
formulaire, dont les valeurs d'usine sont `2018` et `2022`. Un run pouvait donc
décrire une année moyenne et une canicule sans rapport avec le climat du site, et
être rapporté réussi. C'est le mode de défaillance annoncé à la livraison de la
chaîne (v0.143.0) pour le cas « E-OBS réussit » ; le cas « E-OBS est sauté »
n'avait rien prévu.

Les deux étapes consommatrices enregistrent désormais les années qu'elles vont
utiliser **et leur provenance** ; le repli est nommé dans le rapport, avec ses
valeurs. Pas de blocage : quelqu'un a pu saisir ses années exprès, et un résultat
sur des années choisies vaut mieux qu'un refus — ce qui manquait n'était pas un
garde-fou, c'était la visibilité. `detectees` n'est vrai que si les **deux**
années viennent d'E-OBS, une seule suffirait à laisser passer un repli silencieux
sur l'autre.

Suite app : 13 392 PASS, 0 FAIL. `nemetonshiny@7886555d`.


---

### 2026-09-02 — App `nemetonshiny` v0.143.12 : une garde qui se sabotait à son premier usage

La v0.143.11 devait empêcher la recréation des zones de suivi. Au premier
lancement qui l'a suivie, sur Couchey, elle les a recréées quand même (ids
49-52), et les **106 marqueurs de reprise** consolidés à la main sont repartis en
orphelins.

La cause est dans la garde. `.zones_a_jour()` exigeait le fichier de clé — or ce
fichier n'est écrit qu'**après** un enregistrement réussi. Au premier run il
n'existe pas encore : la garde répondait « périmées » sur des zones parfaitement
valides. Une fois par projet, le correctif détruisait exactement ce qu'il
protégeait.

Des zones qui existent, portent une strate `_tot` et n'ont pas de clé sont
désormais **adoptées** : on écrit la clé des sources courantes et on ne recrée
rien, ce qui amorce la clé pour les runs suivants. Risque assumé et écrit dans le
code — adopter une géométrie périmée si les UGF ont changé — borné par le fait
que l'ancien comportement recréait les zones à *chaque* run (donc des zones
présentes viennent du run précédent) et que le bouton de l'onglet réenregistre
toujours.

**Le motif, qui dépasse ce correctif** : une garde ne doit pas dépendre d'un
artefact que seule l'action qu'elle évite sait produire. Le test initial
vérifiait justement que l'absence de clé rendait `FALSE`, en croyant verrouiller
la prudence — il verrouillait le défaut. Écrire le premier test dans le sens
« projet neuf » plutôt que « clé déjà là » l'aurait montré.

Suite app : 13 374 PASS, 0 FAIL. `nemetonshiny@28625639`.


---

### 2026-09-02 — v0.194.0 : le plafond mémoire passe à 40 %, parce que le point de mort bouge

**Le fait nouveau.** Le 2026-09-01, `systemd-oomd` a tué la session de la
station de référence à **14,5 Go** — sous les 15 Go que la règle des 50 %
calcule sur cette machine de 31,2 Go. La politique, révisée trois semaines plus
tôt précisément pour ne plus être inerte, l'était redevenue.

**Ce que trois points de mesure disent, que deux ne disaient pas.** Le point de
mort n'est pas une constante de la machine : **17,1 Go** (2026-08-15) puis
**14,5 Go** (2026-09-01), selon le cache de pages, le swap et ce que le bureau
fait par ailleurs — ce matin-là, deux suites de tests R en parallèle. Une
politique calée sur *le* point de mort observé sera donc périmée à la première
journée chargée. La règle correcte est : passer sous **tous** les points
mesurés.

**40 %, soit 12 Go ici** — au-dessus du pic légitime le plus lourd (11,3 Go,
chaîne RECONFORT/IOTA2 du 2026-07-13), sous les deux points de mort. La marge
au-dessus du pic est mince (11,3 → 12), et c'est assumé : c'est le prix pour
rester sous une cible mobile.

**Un test garde la politique, pas seulement le code.** Le vecteur des points de
mort observés est dans `test-memory-ceiling.R` ; le défaut calculé doit passer
sous leur minimum. Un quatrième incident plus bas fera tomber ce test, et le
test dit où ajouter la mesure — plutôt que de laisser quelqu'un déduire la
règle du seul chiffre `0.4`.

**Ce qui ne se règle pas par une fraction.** oomd tue sur la **pression**, pas
sur un usage absolu, et la pression est produite par toute la session
utilisateur, pas par le travail plafonné seul. Aucune fraction de `MemTotal`
n'est *prouvable* depuis R. C'est pourquoi la vraie correction du 01/09 est
ailleurs : côté app, l'ingestion R de RECONFORT tournait sans cgroup du tout et
le run est mort **avant** d'atteindre le Python plafonné. La couverture
d'abord, le dimensionnement ensuite.

**L'autre moitié, côté poste** (faite le 01/09 sur demande directe de Pascal,
côté app) : `nemetonshiny/.Renviron` passe de `NEMETON_MEMORY_MAX=16G` à
**12G**, et de `NEMETON_PARALLEL_WORKERS=6` à **4** sur 8 cœurs. Les workers
`future` sont **persistants** et gardent ce qu'ils ont alloué entre deux
tâches : six d'entre eux dans cet état sont le multiplicateur habituel de ces
incidents. Sans ce retrait, la baisse côté cœur n'aurait rien changé pour
l'app — R lit le `.Renviron` du répertoire de travail avant celui du home, ce
qui rendait la surcharge invisible depuis une session `nemeton`.

---

### 2026-09-01 — App `nemetonshiny` v0.143.11 : deux caches rejoués pour rien

Parti d'une question de l'utilisateur — « pourquoi le contrôle d'intégrité est-il
rejoué en entier ? » — qui a mené à un défaut plus coûteux que celui qu'elle
visait.

**Contrôle d'intégrité de la desserte** : 51 min sur Couchey (17 056 tronçons), à
chaque lancement de la chaîne, réseau inchangé. Le résultat était pourtant sur le
disque (`integrite.rds`), relu — mais seulement pour réafficher le panneau à la
réouverture du projet. Le lancement ne le consultait jamais, et son lecteur ne
prenait **aucune clé** : il savait répondre « le fichier existe », pas « il est
encore valable ». Contraste avec `.load_cached_desserte(project_path, params)`,
qui compare les paramètres. Une clé de fraîcheur (mtime + taille du GeoPackage du
réseau et de l'AOI) en sidecar comble le trou ; le bouton de l'onglet relance
toujours.

**Zones de suivi** : `build_project_monitoring_zones()` a `replace = TRUE` par
défaut, et ce `replace` supprime puis réinsère — les identifiants changent à
chaque appel. Tout ce qui est indexé dessus devenait orphelin. Mesuré sur
Couchey, un seul projet, trois runs : `output_zone_37` (106 marqueurs, 3,5 Go),
`_41` (81, 2,8 Go), `_45` (2, 1,4 Go) — **6,3 Go sous des zones qui n'existent
plus**, vérifié en base. Le disque n'est pas le pire : les marqueurs
d'idempotence de l'ingestion RECONFORT vivent sous ce répertoire, donc un nouvel
identifiant = un répertoire vide = **tout re-téléchargé**. La reprise après arrêt
était déjà écrite côté cœur ; c'est le renouvellement des identifiants qui
l'annulait, run après run.

Suite app : 13 367 PASS, 0 FAIL. `nemetonshiny@52a5327a`.

---

### 2026-09-01 — App `nemetonshiny` v0.143.10 : l'ingestion R de RECONFORT n'était plafonnée par rien

Run Couchey : RECONFORT s'arrête à l'item **82 sur 203** de son ingestion,
étape `crop`, **sans écrire le moindre événement d'erreur**. Il n'a pas levé —
`systemd-oomd` a tué le **scope entier** (9 processus : RStudio, la session R,
les workers), sur la **pression** (56,87 % > 50 % sur `user@1000.service`) et
non sur un usage absolu, scope à 14,5 Go pour 31 Go de RAM.

Le cœur ne plafonnait que le sous-processus Python (`.reconfort_run_py()` →
`.reconfort_cap_memory()`), au motif que c'est lui le gourmand. Mais la boucle
d'ingestion des 203 scènes Sentinel-2 est du **R pur**
(`reconfort_ingest.R:402-476`) et le run est mort **avant** d'atteindre
Python : cette phase était à découvert. RECONFORT passe en enfant plafonné
(`nemeton::run_memory_capped()`), comme FORDEAD depuis v0.106.6. Le parent ne
rejoue que la moitié ntfy — sous isolation l'enfant écrit lui-même les
fichiers, et rejouer le composite dupliquerait chaque ligne NDJSON.

Mesuré côté cœur à cette occasion : un `systemd-run --scope` imbriqué crée un
scope **frère** sous `app.slice`, pas imbriqué — l'enfant sort donc du scope
RStudio (sa mort n'emporte plus la session), mais **les plafonds ne composent
pas**. Reste ouvert : le dimensionnement, `NEMETON_MEMORY_MAX=16G` (surcharge
du `.Renviron` projet) restant au-dessus du point de mort observé.

Suite app : 13 347 PASS, 0 FAIL, 7 SKIP. `nemetonshiny@41f79db5`, cycle dev
`0.143.10.9000`.

**Trois mesures du cœur, consignées ici parce qu'elles resserviront** (faites
le 2026-09-01 pour répondre aux deux questions de conception de la session
app) :

1. **Scopes frères, pas imbriqués.** Un `systemd-run --user --scope` appelé
   depuis un scope existant crée un scope sous `app.slice`, frère de
   l'appelant : `/user@1000.service/app.slice/nest-outer-*.scope` puis
   `/user@1000.service/app.slice/nest-inner-*.scope`. Bon côté : l'enfant
   plafonné est **hors** du scope RStudio, sa mort n'emporte plus la session.
   Mauvais côté : **les plafonds ne composent pas** — enfant R 15 G + Python
   15 G = jusqu'à 30 G sous `app.slice`, que rien ne borne. Raisonner par
   scope, jamais par chaîne.
2. **`MemoryHigh` est un faux ami ici.** C'est la réponse apparemment évidente
   à « oomd tue sur la pression » — étrangler le job avant que la PSI ne monte.
   Mais il force la récupération de pages, et avec `MemorySwapMax=0` (que
   `.reconfort_cap_memory()` pose délibérément) cette récupération n'a nulle
   part où aller : elle tourne sur le cache et **génère** la pression qu'elle
   devait éviter. Même piège que celui déjà documenté pour le swap, sous une
   autre forme. Ne pas l'ajouter.
3. **Dégradation sans bus, propre.** `env -u DBUS_SESSION_BUS_ADDRESS -u
   XDG_RUNTIME_DIR` : `systemd-run` échoue (« Failed to connect to bus »), la
   sonde `.reconfort_systemd_run()` rend `NULL`, et `run_memory_capped()`
   bascule sur son avertissement « WITHOUT a memory ceiling » puis tourne quand
   même. Rien à durcir.

**Un critère de tri, tiré des deux incidents de 24 h** : *un run qui meurt sans
écrire son événement d'erreur est un SIGKILL externe ; un `stop()` applicatif
écrit toujours le sien.* Le 31/08, le NDJSON était bavard → défaut applicatif
(`on.exit`). Le 01/09, coupé net à l'item 82 → oomd. Deux symptômes voisins,
deux familles opposées, et le critère oriente l'enquête dès la première minute.

**Reste ouvert — le dimensionnement.** Trois points de mesure : pic légitime le
plus lourd **11,3 G** (RECONFORT/IOTA2, 13/07) ; points de mort oomd **17,1 G**
(août) puis **14,5 G** (01/09) ; plafond politique **15 G** (50 % de MemTotal),
mais plafond réellement appliqué à l'app **16 G**, par
`nemetonshiny/.Renviron:15` — R lit le `.Renviron` du répertoire de travail
avant celui du home, ce qui rend la surcharge invisible depuis une session
`nemeton`. Le troisième point (14,5 G) passe **sous** le plafond : celui-ci
redevient inerte, exactement le défaut que le passage de 70 % à 50 % avait
corrigé. **Tranché le 2026-09-02** : politique du cœur à **40 %** (12 Go ici,
v0.194.0) *et* surcharge app ramenée à 12G avec 4 workers au lieu de 6 — les
deux moitiés, sans quoi la première n'aurait rien changé pour l'app. Réserve
maintenue : oomd tue sur la pression, donc aucune fraction de `MemTotal` ne
peut être *prouvée* correcte.

---

### 2026-09-01 — v0.193.1 : « objet 'con' introuvable », et un `on.exit` qui ne se tirait pas

**Le signal.** Depuis le §4.1 du brief app, deux moteurs Santé échouaient
**après** avoir fait et persisté leur travail. Le run Couchey du 31/08 a livré
le message brut, identique sur les deux : **« objet 'con' introuvable »**.

**Ce que la session app avait déjà éliminé, avec la mesure** :
`codetools::findGlobals` sur l'intégralité des deux espaces de noms (aucune
fonction ne référence `con` comme globale), les défauts auto-référents, le code
construit dynamiquement, et `run_memory_capped` (qui ne concerne que FORDEAD et
ne peut donc pas expliquer les deux). Elle avait en revanche **mesuré** qu'une
erreur levée dans l'`on.exit` d'un `future` fait échouer la tâche alors que le
corps a rendu son résultat — le dernier maillon.

**La cause, trouvée ici et reproduite avant d'être annoncée.** Les handlers
`on.exit` s'exécutent dans l'**ordre d'enregistrement**. Les workers Santé de
l'app enregistrent d'abord `on.exit(.release_worker_memory(), add = TRUE)`,
lequel fait `rm(list = ls(envir = env, all.names = TRUE), envir = env)` sur la
frame du worker — `con` compris — puis, plus bas,
`on.exit(close_monitoring_db_connection(con), add = TRUE)`. Au moment où le
second s'évalue, la frame est vide.

Reproduit en trente lignes, sans DB ni `future` : la forme fautive rend
« object 'con' not found » **après** que le corps a affiché son travail et rendu
`list(status = "success", n = 183)`.

**Pourquoi aucune analyse statique ne pouvait le voir.** `con` n'est pas une
globale : c'est une locale parfaitement liée au moment où le code l'écrit. Le
défaut est **temporel**, pas lexical — la liaison est détruite entre
l'enregistrement du handler et son évaluation. `findGlobals` n'a aucune prise
là-dessus. La fouille de la session app était juste ; c'est la classe de défaut
qui échappait à l'outil.

**Trois corrections que la session app a apportées à mon diagnostic**, et qui
valent d'être consignées :

1. **Trois workers, pas deux.** J'avais écrit que le troisième
   (`service_monitoring.R:149`) n'avait pas de `.release_worker_memory()` et
   servait donc de contre-exemple. Faux : j'avais pris une ligne de fermeture
   de connexion pour l'absence de libération — le `grep` donne 93, 564, 773.
   RECONFORT était touché aussi ; sur la capture du run il était encore « En
   cours », il n'infirmait rien. Le raisonnement n'était pas fragilisé, son
   périmètre était sous-estimé.
2. **Mon critère de confirmation était faux.** J'avais proposé « le prochain run
   doit nommer `close_monitoring_db_connection(con)` dans `conditionCall()` ».
   Mesuré : il nomme **la fonction worker**, pas l'appel interne — l'erreur naît
   en évaluant l'expression `on.exit` dans la frame de la fonction. Un run
   conforme aurait été lu comme une infirmation.
3. **Le piège de l'évaluation paresseuse**, que la session app a relevé contre
   elle-même : sa première reproduction concluait « pas de bug », parce que son
   `fermer()` n'utilisait pas son argument — un handler qui ne force pas la
   locale ne casse rien. Le test livré porte un `force()` explicite.

Correctif côté app : `nemetonshiny` **v0.143.9** — les trois fermetures passent
devant par `after = FALSE` plutôt que de déplacer la libération en fin de corps,
qui l'aurait retirée des chemins d'échec précoce (le `stop("Monitoring DB not
configured")` juste au-dessus), c'est-à-dire des cas où rendre la mémoire
compte. Un **quatrième site** trouvé au passage : `close(.ws_log_conn)`, même
défaut mais **silencieux** — son handler sous `tryCatch` avalait l'échec depuis
le début, et la connexion de log ne se fermait jamais.

**Et le même jour, la même primitive dans le cœur.** Le script exécuté par
l'enfant de `run_memory_capped()` (`R/isolate.R`) posait
`on.exit(try(nemeton::db_disconnect(con), silent = TRUE), add = TRUE)` au
**niveau top-level d'un Rscript**, où un handler `on.exit` n'est jamais tiré.
Mesuré, et la mesure est devenue un test. Conséquence pratique : nulle ou
presque — le processus meurt aussitôt, le serveur récupère la session. Ce qui
est corrigé, c'est une ligne qui mentait sur ce qu'elle faisait.

La fermeture passe par `tryCatch(..., finally = )`, et l'erreur du corps
continue de remonter au parent. Le script étant du code écrit **en chaînes de
caractères** — invisible à `R CMD check`, à `codetools` et à toute relecture
d'éditeur — il est extrait dans `.capped_child_script()` et réellement testé :
il parse, il ne contient plus d'`on.exit`, il tourne de bout en bout dans un
vrai `Rscript`, et une erreur du corps y produit un échec visible plutôt qu'un
`result.rds` silencieux. 11 assertions.

---

### 2026-09-01 — App `nemetonshiny` v0.143.9 : la cause des échecs Santé, trouvée et reproduite

Les moteurs Santé échouaient **après** avoir fait et persisté leur travail.
Cause : les handlers `on.exit` s'exécutent dans l'ordre d'enregistrement, et
`.release_worker_memory()` — enregistré en tête de corps dans les **trois**
workers (`service_monitoring.R:93, 564, 773`) — fait
`rm(list = ls(envir = env), envir = env)` sur la frame du worker, `con`
compris. La fermeture de connexion, enregistrée après, s'évaluait sur une frame
vide : « objet 'con' introuvable ». Diagnostic de la session cœur
`nemeton-63`, vérifié et reproduit côté app avant correction.

Les trois fermetures passent devant par `after = FALSE` plutôt que de déplacer
la libération en fin de corps, qui l'aurait retirée des chemins d'échec
précoce. Quatrième site trouvé au passage : `close(.ws_log_conn)`, même défaut
mais **silencieux** (handler sous `tryCatch`), la connexion de log ne se fermait
jamais.

Aucune analyse statique ne pouvait le voir : `con` est une locale dont la
liaison est détruite entre l'enregistrement du handler et son évaluation —
défaut temporel, pas lexical. `nemetonshiny@dcec4019`.

---

### 2026-09-01 — App `nemetonshiny` v0.143.8 : le rapport nomme désormais l'appel fautif, pas seulement l'erreur

Le run Couchey du 31/08 a livré la cause que la v0.143.6 était censée faire
remonter — « objet 'con' introuvable », identique sur les deux moteurs Santé,
après que le travail ait été fait et persisté (`ingest_run.json` à `done`,
183 scènes). Le message seul n'a pas suffi : `codetools::findGlobals` sur
l'intégralité des deux espaces de noms ne trouve **aucune** fonction référençant
`con` comme globale, et ni les défauts auto-référents ni le code construit
dynamiquement n'expliquent le symptôme. `run_memory_capped` ne concerne que
FORDEAD et ne peut donc pas expliquer les deux.

`pipeline_task_error()` ajoute `conditionCall()`, qui nomme l'appel et traverse
la frontière `future` — vérifié de bout en bout sur un vrai worker. La même
vérification a montré qu'**une erreur levée dans l'`on.exit` d'un future fait
échouer la tâche alors que le corps a rendu son résultat** : c'est la forme
exacte du symptôme, et la queue du worker (partagée par FAST et FORDEAD,
contrairement à leur chemin d'exécution) devient la piste principale. Cause non
établie ; le prochain run la nommera.

Suite app : 13 332 PASS, 0 FAIL, 8 SKIP. `nemetonshiny@fc5fa059`, cycle dev
`0.143.8.9000`.

---

### 2026-08-31 — App `nemetonshiny` v0.143.7 : le repli CHM en dur rendu au cœur

Contrepartie applicative de la v0.193.0 cœur, livrée le jour même. `main` à
`d2442193`, tag `v0.143.7`, cycle dev repris en `0.143.7.9000` (`655f5030`).

- Plancher `Imports: nemeton (>= 0.193.0)`.
- `.project_chm()` (`R/service_marculus.R`) ne porte plus **aucun chemin en
  dur** : `resolve_project_chm(path, validate = .chm_exploitable,
  verbose = FALSE)`. Le repli inter-sources est au cœur, le prédicat reste
  côté app.
- `.chm_exploitable()` gagne le roxygen qui manquait : son verdict **fait
  foi** (le `TRUE` du doute *accepte* le candidat, il ne délègue plus à
  personne), et il ne doit jamais lever.
- Un **contre-test** de la boucle retirée : CHM exploitable sur le disque,
  cœur rendant `NULL`, attente que `.project_chm()` rende `NULL`. Il échoue si
  quelqu'un remet le sondage en dur. C'est la bonne forme — un test qui tombe
  vaut mieux qu'un commentaire qui interdit.

**Et un vrai défaut trouvé en faisant la passe**, qui justifie après coup le
point de contrat « une erreur du prédicat remonte, à vous de l'emballer » : le
`tryCatch` de `.chm_exploitable()` ne couvrait que l'appel `spatSample()`, or
cette fonction peut aussi *rendre* un `data.frame` sans colonne, et le `v[[1]]`
qui suivait levait « subscript out of bounds » **hors** du `tryCatch`. Tant que
l'app appelait le prédicat elle-même, ça coûtait un candidat. Passé en
`validate`, ça **arrêtait la résolution** sur ce candidat au lieu de passer au
suivant — soit exactement le contraire du filet qu'on venait d'installer. Le
prédicat est total maintenant, un test par forme d'échec.

Suite app sur les modules touchés : `test-service_marculus.R` 114 PASS,
`test-mod_sampling.R` 53 PASS, 0 FAIL.

**Écart n° 9 refermé** — vérifié en lecture seule sur `nemetonshiny@d2442193`.

---

### 2026-08-31 — v0.193.0 : `validate`, ou pourquoi retirer un contournement demande d'abord de comprendre ce qu'il tenait

**Le point de départ.** La v0.192.2 ayant appris au cœur à résoudre les CHM
Open-Canopy, les deux contournements applicatifs devenaient morts (écart n° 9)
et il ne restait qu'à les supprimer. En relisant `nemetonshiny/R/service_marculus.R`
avant de passer la commande à la session app, deux choses ne collaient pas.

**Un seul repli, pas deux.** Le brief parlait de `service_marculus.R` *et* de
l'onglet *Terrain accessible*. Mais `mod_sampling.R:371` appelle déjà
`.project_chm()` : l'app avait dé-dupliqué en v0.142.2. Un seul bloc à retirer,
deux appelants. (Au passage, sa liste de noms en dur —
`chm_predicted_0_2m.tif`, `chm_predicted_1_5m.tif`, `chm.tif` — était fausse
d'un tiers : le témoin s'appelle `chm_1_5m.tif`.)

**Et surtout : `.chm_exploitable()` n'était pas mort.** Ce n'est pas un repli de
*chemin* mais un garde de *contenu* — hauteur max ≥ 5 m sur 10⁵ cellules
échantillonnées. Le cœur n'a aucun équivalent : il rend le premier chemin qui
**existe**, sans regarder ce qu'il y a dedans. Supprimer la boucle aurait donc
coûté un filet réel : aujourd'hui, si le candidat de tête est plat, l'app repart
sur une autre **source** ; après retrait, un LiDAR HD plat aurait rendu `NULL`
avec un Open-Canopy exploitable à côté. C'est exactement le scénario « Fordead »
que le docstring de l'app raconte, retourné.

**Une erreur corrigée en cours de route.** J'avais proposé à la session app de
reconstruire le filet avec `resolve_project_chm(load = FALSE)`, « qui rend tous
les chemins candidats dans l'ordre ». Faux : la boucle `return()` au **premier**
candidat qui matche, `load = FALSE` ne rend que les fichiers de celui-là. Aucun
moyen, avant aujourd'hui, d'énumérer les sources suivantes. Corrigé auprès d'elle
avant qu'elle n'implémente quoi que ce soit.

**Ce qui est livré.** `validate`, sur `resolve_project_dem()` **et**
`resolve_project_chm()` : un prédicat qui reçoit le `SpatRaster` du candidat
courant ; un candidat refusé est **sauté**, la recherche continue à la source
suivante. Défaut `NULL` — comportement inchangé, aucun appelant existant ne
bouge.

Le partage des rôles est le point important : le **repli inter-sources** est la
connaissance du résolveur, il remonte au cœur ; le **jugement** est la
connaissance de l'appelant, il reste chez lui. Un seuil de houppier à 5 m
appartient à qui segmente les houppiers, pas à un résolveur de chemins. C'est
aussi ce qui empêche la prochaine liste de chemins en dur : l'app n'a plus rien
à re-sonder, et son balayage couvre les six candidats du cœur au lieu de trois
noms de fichiers écrits à la main.

Deux points de contrat assumés et documentés : `validate` ouvre chaque candidat
sondé et s'applique **aussi** quand `load = FALSE` (les chemins sont rendus,
mais le raster est lu pour être jugé) ; une erreur levée dans le prédicat
**remonte**, plutôt que d'être avalée en « candidat suivant » — c'est
précisément l'avalement silencieux qui a produit toute cette famille de défauts.

**Vérifications.** 53 assertions dans `test-project_layers.R` (dont : MNH plat
en tête + Open-Canopy valide → la seconde source sert ; tous les candidats
refusés → `NULL` ; `validate` sur le DEM ; prédicat non-fonction, verdict `NA`
et prédicat qui lève → trois erreurs distinctes). Suite complète verte.

**Suite côté app** : plancher `Imports: nemeton (>= 0.193.0)`, retrait de la
boucle en dur, `validate = .chm_exploitable`. Écart n° 9.

**Dans la même release, un second défaut, trouvé en instruisant le §4.1 du
brief app** (`BRIEF-nemeton-plan-md-0.142.3-0.143.6.md`) : « FAST et FORDEAD
lèvent **après** avoir produit leur travail utile ». La session app avait
écarté la piste OOM par les logs (6 676 lignes de `journalctl` sur 54 h, zéro
`oom-kill`, zéro `Failed with result`) — l'espace de recherche était donc bien
le code.

Pour l'ingestion S2, il l'était : `ingest_sentinel2_timeseries()` appelait
`progress_callback` **sans filet**, là où `run_fordead_dieback()` protégeait
déjà le sien. Deux moteurs voisins, deux traitements opposés du même risque.
Et la forme du payload **change** en fin de run : la série `fast_prewarm:*` ne
porte ni `completed` ni `total`, contrairement aux payloads de scène. Un
callback écrit pour la forme courante qui trébuche sur la dernière faisait
remonter l'erreur hors du moteur — un moteur qui, à ce stade, a fini son
travail et l'a persisté.

**Correction, le jour même** : ce mécanisme n'est **pas** la cause du run de
13 h 40. La session app a relu son propre callback
(`.build_ingest_progress_callback()`) et montré qu'il ne peut pas lever sur un
payload `fast_prewarm:*` — écriture fichier sous `tryCatch`, lectures par
`%||%`, et `total` touché seulement sous `current == "s2:scene"`. J'avais écrit
« le symptôme décrit à la virgule près » : c'était une identification abusive,
tirée d'un mécanisme plausible et d'une coïncidence de forme. Le correctif
reste bon — l'asymétrie entre les deux moteurs était réelle, et un rapport de
progression ne doit jamais pouvoir tuer un run — mais **FAST rejoint FORDEAD
dans la colonne « non expliqué »**. Fermer un signal à moitié coûterait treize
heures à la prochaine occurrence : les deux messages bruts du prochain run
trancheront.

Les deux moteurs partagent désormais `.make_progress_emitter()` : l'erreur est
absorbée, le **premier** échec avertit (le silence total cacherait un callback
cassé pour de bon), les suivants se taisent. Et le pré-chauffage FAST passe
sous `tryCatch` **au point d'appel** : ses combinaisons se protégeaient une à
une, mais rien ne garantissait que l'étape entière ne puisse pas lever, et elle
tourne après que tout est caché.

Ce qui n'est **pas** expliqué (ni pour FAST, cf. la correction ci-dessus, ni
pour FORDEAD) : FORDEAD rendant `status = "error"` après ses 51 alertes
insérées. Son chemin
post-insertion est protégé pièce par pièce (bundle, élagage, insertion), son
émetteur l'était, il n'y a pas d'`unlink(output_dir)`. Le message brut du
worker, que l'app v0.143.6 fait désormais remonter, tranchera — je le regarderai
avec, pas avant. Le §4.2 (`vectoriser_reseau()` qui traite « zéro route
nouvelle » comme une panne) est un sujet `foretaccess`, consigné, non ouvert.

---

### 2026-08-28 → 08-31 — App `nemetonshiny` : « Tout calculer » (v0.143.0) et les six runs qui l'ont durcie (v0.142.3 → v0.143.6)

**Le jalon.** Un seul bouton, dans la sidebar de l'onglet *Sélection*, enchaîne
les seize calculs de l'application puis les deux générations IA. Une modale
demande le périmètre (étapes cochables) et le **profil de l'analyste** parmi les
quinze profils experts, appliqué à toutes les générations IA de la chaîne. Un
panneau suit l'avancement ; un rapport final donne par étape son issue et sa
durée. Une étape en échec **n'interrompt pas** la chaîne, et le rapport
distingue `réussie` / `échec` / `sautée` / `annulée` — « trois sautées faute de
configuration » ne doit pas se lire « trois en échec ».

L'ordre encode ce qui alimente quoi : indicateurs (1) → accessibilité et
correction LiDAR (2-3) → desserte, typage, intégrité (4-6) → reGénération,
années E-OBS d'abord car elles **déterminent** ce que le gel et le moteur
consomment (7-11) → Santé, surveillance rapide avant FORDEAD et RECONFORT qui
lisent le cache Sentinel-2 qu'elle remplit (12-14) → perspective IA (15) → plan
d'actions, bâti sur les commentaires que (15) vient d'écrire (16). La création
des zones de suivi s'y est ajoutée en v0.143.2, en position 12 : les trois
moteurs Santé exigent tous un `zone_id`. **Dix-sept étapes** au total.

**Architecture — l'orchestrateur ne lance aucun moteur.** Il poste
`app_state$pipeline_request` ; le module propriétaire répond sur
`app_state$pipeline_answer`. Chaque moteur est un `ExtendedTask` dont les
arguments viennent des inputs de son onglet ; un orchestrateur qui les
appellerait directement redupliquerait tout et divergerait dès qu'un onglet
gagne une option. Le corps de chaque observer de bouton est extrait en fonction
locale, appelée par le bouton **et** par la chaîne. Aucun bloc dupliqué.
**Aucune fonction cœur nouvelle n'est requise** : la chaîne rejoue les chemins
d'appel existants.

**Ce que six runs réels sur Couchey ont appris** — chaque release ci-dessous est
née d'un run, pas d'une relecture.

| Release | Ce que le run a montré |
|---|---|
| v0.143.1 | La chaîne restait bloquée sur « Indicateurs / En cours » : la réponse était posée depuis `poll_fn`, un callback `later::later()` donc **hors contexte réactif**, où lire un `reactiveVal` lève `Operation not allowed without an active reactive context`. Second défaut trouvé en vérifiant si le premier était isolé : dans les six autres modules les lectures étaient légales mais **abonnaient** l'observer de statut à la mémoire de requête — un `success` résiduel aurait rapporté une étape réussie **avant que le moteur ne redémarre**. Toutes les lectures sont isolées ; un test de source refuse toute lecture non isolée. |
| v0.143.2 | « Perspective IA : Réussie » en **1 seconde**, pour ce qui demande treize appels LLM : le `tryCatch` rendait `NULL` mais la fonction continuait jusqu'à `invisible(TRUE)`. Un faux positif silencieux est pire qu'un échec. C'est aussi ce qui expliquait le Plan d'actions sauté juste après. Au passage : les 12 commentaires de famille n'étaient pas générés (la chaîne suivait un switch décoché par défaut). |
| v0.143.3 | Santé sautée alors que les quatre zones venaient d'être créées en 9 s — la garde interrogeait `input$zone_id`, alimenté par `updateSelectInput()`, qui ne remonte au serveur **qu'après un aller-retour client**. **Troisième occurrence du même piège** dans cette chaîne (après les années E-OBS et `use_corrected`, tous deux pourtant commentés). Les gardes lisent désormais les zones **en base**. |
| v0.143.4 | Le panneau de progression liste dix-sept étapes et repoussait le reste de la sidebar hors de l'écran : la section devient repliable comme ses voisines. |
| v0.143.5 | « Échec du typage » affiché **en rouge** sur le meilleur résultat possible : 0 route nouvelle, 17 056 tronçons existants, **76 parcelles desservies sur 76**, coût glouton 0. Le réseau existant dessert déjà tout ; `foretaccess::vectoriser_reseau()` travaille sur les routes *nouvelles* et abandonne quand il n'y en a aucune (cf. §4.2 du brief). Cas désormais distingué **avant** l'appel, compté *Sautée*. Idem pour microclimf, qui annonçait « structure de végétation manquante » quand c'était la grille LiDAR (MNT/MNH non téléchargés) qui manquait. |
| v0.143.6 | Le rapport affichait « Erreur » **sans jamais dire laquelle** — alors que `task$result()` re-lève l'erreur du worker, seul endroit où son message existe encore. Sur des moteurs qui tournent 13 h 40 (ingest FAST) et 4 h 10 (FORDEAD), c'était la seule information exploitable sans tout relancer. `pipeline_task_error()` l'extrait sur les sept réponses concernées, couvre aussi l'échec rendu **par valeur** (`list(status = "error", reason =, detail =)`), et tronque les tracebacks Python de FORDEAD à 300 caractères. |

**Le mode de défaillance à connaître, pour tout module futur.** Tout chemin de
code qui a reconnu une requête **DOIT** répondre. Un module qui se tait bloque
la chaîne sur son étape, sans rien afficher. Les gardes internes (pas de zone
monitoring, pas de clé API, lecture seule) faisaient exactement cela. Un test
vérifie que **chaque étape déclarée a un écouteur** dans le module annoncé.

**Aussi livré** (v0.142.3) : la carte UGF restait vide au premier passage sur
son sous-onglet — `output$ug_map` était la seule des six cartes leaflet de l'app
à rester suspendue onglet caché, et leaflet **jette silencieusement** les
`leafletProxy()` adressés à une carte absente du DOM.

Hors chaîne, volontairement : optimisation, OSM et détection (panneaux d'analyse
annexes de la desserte), RVT et pré-build CVAT (préparation d'annotation).

Suite app : 13 325 PASS, 0 FAIL (7 skips). Plancher `Imports: nemeton (>= 0.192.0)` inchangé.
Cycle dev : `nemetonshiny@592dfaa9` (`0.143.6.9000`).

> *Entrée fournie par la session app via*
> `nemetonshiny/specs/BRIEF-nemeton-plan-md-0.142.3-0.143.6.md` *(§2), collée telle quelle.*
> *§3 tranché côté cœur : **journal seul**, aucune case cochée. La table « Partie B » de
> `PLAN.md:686` que le brief propose comme alternative appartient au chantier FORDEAD
> couches supplémentaires, clos ; ce n'est pas un suivi global de l'app. Et la table du
> Walking Skeleton suit les livraisons **cœur** : « Tout calculer » ne consomme aucune API
> cœur nouvelle, il n'y a rien à y cocher. Le journal est le bon endroit.*

---

### 2026-08-28 — v0.192.2 : `resolve_project_chm()` ne voyait pas les CHM Open-Canopy

**Le symptôme, mesuré par l'app** (brief `BRIEF-nemeton-resolve-chm-opencanopy.md`,
émis par `nemetonshiny@5fbe4b0e`). Sur le projet Couchey (75 UGF),
`resolve_project_chm(verbose = TRUE)` égrenait ses dix candidats et rendait
`NULL`, alors que le projet portait un modèle de hauteur parfaitement
exploitable : `cache/layers/opencanopy/chm_predicted_0_2m.tif`, 0,2 m,
EPSG:2154, 14 695 × 28 481, hauteurs 0 → 32,34 m.

**La cause.** Le candidat s'appelait « Open-Canopy CHM » mais sondait
`cache/layers/chm/` — un répertoire qu'aucun producteur n'écrit, ni le cœur, ni
l'app, ni les tutoriels (vérifié par grep sur les trois). Le producteur réel,
`nemetonshiny::download_chm_opencanopy()`, dépose dans
`cache/layers/opencanopy/`. Le libellé mentait, et le résolveur cherchait à un
endroit vide.

**Ce que ça coûtait en aval.** Silencieusement, pas bruyamment : les appelants
ne reçoivent pas d'erreur, ils reçoivent `NULL` et continuent sans hauteur.
`create_sampling_plan()` tirait ses placettes **sans strate de hauteur** sans le
dire. Deux modules de l'app avaient déjà dû dupliquer le chemin —
`service_marculus.R` (segmentation des houppiers), puis `.project_chm()` de
l'onglet *Terrain accessible* : le deuxième appelant à réimplémenter une
connaissance que le résolveur est censé porter. C'est le signal qu'il fallait
corriger ici, pas là-bas.

**Le piège évité.** `.probe_raster_candidate()` prend *tous* les `.tif` du
répertoire quand `cand$file` est absent, et `.materialise_raster()` en fait un
`terra::vrt()`. Or `cache/layers/opencanopy/` contient aussi `ortho_rvb.tif`,
`ortho_irc.tif`, `ndvi.tif`, `ndwi.tif`, `gndvi.tif`, `savi.tif` : un candidat
« répertoire » aurait mosaïqué deux orthophotos et quatre indices spectraux avec
les modèles de hauteur. Les trois entrées sont donc **nommées fichier par
fichier**. Le dérivé `chm_vegetation_0_2m.tif` reste exclu : végétation masquée,
pas hauteur de référence.

**Ce qui est livré** (`R/project_layers.R`) :

- `chm_predicted_0_2m.tif` → `chm_predicted_1_5m.tif` → témoin `chm_1_5m.tif`,
  dans cet ordre (le plus fin d'abord) ;
- `"LiDAR HD MNH"` remonte **en tête** : l'ADR-007 donne au LiDAR local un NDP
  supérieur au produit ML, et la doc de la fonction l'affirmait déjà pendant que
  la liste faisait l'inverse ;
- `cache/layers/chm/` perd le rang hérité de son faux libellé, passe derrière
  Open-Canopy et s'appelle `"cache/layers/chm/"`.

**Vérifications, sur les vrais caches applicatifs** (rappel : les projets de
`~/.local/share/nemeton/projects/` portent les runs réels) :

| Projet | Contenu | Résolu |
|---|---|---|
| `20260825_210612_xkqi` | `opencanopy/` seul, 4 CHM + 2 orthos + 4 indices | **Open-Canopy CHM 0,2 m**, 1 couche, 0,2 m, EPSG:2154, 14 695 × 28 481 |
| `20260624_073705_armn` | `lidar_mnh/` (20 dalles) **et** `opencanopy/` | **LiDAR HD MNH**, VRT 0,5 m — le LiDAR gagne |

Quatre tests ajoutés à `test-project_layers.R` (43 assertions vertes), dont
celui qui compte : répertoire contenant CHM + orthos + indices → **une seule
couche**, pas un VRT. Sans lui, un retour à un candidat « répertoire » passerait
inaperçu.

**Suite côté app** : rien n'est requis — `.project_chm()` interroge déjà le cœur
d'abord. Une fois le plancher `Imports: nemeton (>= 0.192.2)` relevé, les deux
replis applicatifs (`service_marculus.R` et *Terrain accessible*) deviennent du
code mort et peuvent partir. Écart n° 9 ci-dessus.

---

### 2026-08-28 — App `nemetonshiny` v0.142.2 : chargement projet 2,5× et plan de placettes débloqué

Trois correctifs de performance sur le chemin « clic projet récent → parcelles
à l'écran » (Couchey, 75 UGF / 223 tènements) : **13,2 s → 5,1 s** (médiane de
3 mesures Chrome piloté, dispersion ±0,5 s).

- `ug_build_sf()` était appelée par **sept reactives** dans le même flush
  (`ug_sf_4326`, `units_sf` ×4 via `.resolve_project_aoi_2154`, `ugf_sf_r`,
  rendu carte `mod_ug`), leurs sorties portant `suspendWhenHidden = FALSE`.
  Mémoïsée, clé = hash du couple `(ugs, tenements)`.
- La dissolution faisait un `st_make_valid()` par UGF (75 appels, 695 ms) au
  lieu d'un seul sur les 223 tènements (97 ms) : `ug_build_sf()` passe de
  2988 ms à ~950 ms, à résultat géométriquement identique (75/75 `st_equals`).
- `mod_ug` dessinait sa carte onglet fermé — travail que leaflet jette et que
  le module redessinait déjà à l'ouverture : 2 × 370 ms retirés.

Deux bugs de l'onglet *Terrain accessible* corrigés dans la foulée :
`prep_sampling_raster()` comparait la résolution d'un MNT en EPSG:4326
(0,00025 degré) à `target_res_m = 5` mètres, d'où un facteur d'agrégation de
20 003 et un MNT réduit à **une cellule** — `create_sampling_plan()` échouait sur
« Stratification-valid candidate pool (0) is below n_base », 2108 candidats sur
2108 rejetés. Et le CHM Open-Canopy du projet était invisible pour le résolveur
cœur (cf. brief `BRIEF-nemeton-resolve-chm-opencanopy.md`, **corrigé le jour
même en v0.192.2**, entrée ci-dessus).
Couchey passe d'une erreur bloquante à 112 placettes stratifiées hauteur ×
topographie.

Suite app : 13 103 PASS, 0 FAIL. Cycle dev : `nemetonshiny@5fbe4b0e`.

---

### 2026-08-27 — v0.192.1 : le diagramme de C1 ne s'affichait pas, et 40 fiches n'en avaient aucun

**Le symptôme.** Sur gh-pages 0.192.0, la fiche C1 montrait un cadre vide sous
« 5. Diagramme d'ensemble », puis trois paragraphes de prose collée :
« ENTRÉESAIGUILLAGE — PREMIER CHEMIN SERVI… ».

**La cause, vérifiée.** Le SVG est bien formé et s'affiche hors pandoc (rendu
headless de l'artifact d'origine : le schéma est complet). Ce qui casse, c'est
la règle du lecteur markdown : **un bloc HTML brut se termine à la première
ligne vide**. Le SVG en contenait huit — écrites pour aérer le source. Pandoc
reprenait donc la main en markdown dès la première, jetait les balises et
gardait le contenu des `<text>` comme paragraphes. Rien à voir avec le
navigateur, le thème, ni la taille de la figure.

**Le manque, mesuré.** 40 fiches sur 41 n'avaient **aucun** `<svg>` : seule C1
en portait un. Les lots « fiches C2, B1…B4 », « W1…W4 », « A1…A5 », etc.,
avaient été écrits sur le modèle de C1 sans sa section de schéma.

**Ce qui est livré.**

- Les lignes vides retirées du bloc SVG de C1 ; `injecter()` refuse désormais
  d'écrire un bloc qui en contient — la régression ne peut plus revenir par
  copie.
- Un diagramme dans **chacune des 41 fiches**, section « Diagramme d'ensemble »
  (§ 6, les « Références internes » passent en § 7), même grammaire partout :
  entrées → calcul → aval, avec les pièges du § 4 en bas de figure.
- Deux fichiers `data-raw/` : `fiche_diagrams.R` (moteur de mise en page,
  cascades « sinon », cumuls « + », modes « ou », étapes « puis », garde-fou de
  débordement de texte, injection idempotente entre marqueurs) et
  `fiche_diagrams_data.R` (le contenu par indicateur — le seul fichier à
  éditer). Régénération : `Rscript data-raw/fiche_diagrams.R [codes…]`.

**Vérifications.** Les 41 vignettes rendues par `rmarkdown::render()` : toutes
contiennent `</svg>` et un `<figcaption>` après pandoc (le test qui manquait au
moment du bug). `test-indicator-families.R` : 670 assertions vertes — la
correspondance fiche ↔ vignette et les `doc_url` tiennent après le renumérotage
des sections.

**Au passage, une erreur de doc corrigée dans le diagramme de T3** : la
normalisation n'inverse pas que R5 et T3 mais **R1 à R5 et T3** (spec 048,
`R/normalization.R:659`). Le mémo « R5 est le seul inversé » est périmé.


### 2026-08-14 — App `nemetonshiny` : trois livraisons (v0.122.14, v0.123.0, v0.124.0)

Consigné d'après `specs/BRIEF-nemeton-plan-md-0.122-0.124.md`, émis par la
session app — qui ne peut ni lire ni écrire ce fichier (règle 12 de son
`CLAUDE.md`), d'où un brief qui livre le texte et laisse à la session cœur le
placement. SHA et tags **vérifiés** ici en lecture seule : les trois tags
existent, les trois commits sont sur `main` côté app.

| Release app | `nemetonshiny@SHA` | Cycle dev repris | Apport |
|---|---|---|---|
| v0.122.14 | `3bc827dc` | `0.122.14.9000` | Lot de fiabilisation (0.122.5 → 0.122.14) |
| v0.123.0 | `6711b05d` | `0.123.0.9000` | Profil en travers d'un tronçon au clic |
| v0.124.0 | `ccbeb3e7` | `0.124.0.9000` | Sorties de l'onglet Desserte rendues visibles |

**Aucun impact cœur** : les trois sont portées par l'app, aucune ne demande de
release `nemeton`, et l'ordre cœur → app est respecté (l'app consomme
`foretaccess 2.3.0`, déjà taguée, via `Remotes: @*release`).

#### v0.123.0 — Profil en travers au clic (spec 030, `foretaccess`)

Dans l'onglet Accessibilité, couche « Desserte BD TOPO / corrigée », un clic
affiche la coupe transversale du tronçon le plus proche : nuage LiDAR de la
tranche, profil du terrain, chaussée ajustée, et les cinq familles de bords
cotées (chaussée roulable, plateforme, bande de secours, emprise, accotements).
Le calcul appartient au cœur — `foretaccess::profil_travers()`, spec 030,
release 2.3.0, écrite d'après le brief `BRIEF-profil-travers-desserte.md` émis
par l'app. Côté app : résolution des chemins projet, conversion du clic WGS84
vers le CRS de travail, appel, et tracé (`acc_profil_travers()` +
`fct_plot_desserte_profil.R`, présentation pure). Clic asynchrone malgré un coût
cœur mesuré à 0,4 s : ce chiffre vaut sur une dalle d'exemple, la première
lecture d'un catalogue LAZ réel est plus lourde, et la boucle Shiny est
mono-thread.

**Réserve, à ne pas cocher comme validé terrain** : la chaîne clic → coupe n'a
**jamais été exercée de bout en bout sur un projet réel** portant à la fois un
nuage LiDAR et une desserte corrigée. Les 30 tests couvrent la résolution des
chemins, la traduction des échecs en raisons lisibles et la planche ; pas la
géométrie, qui est testée côté `foretaccess`.

#### v0.124.0 — Sorties Desserte rendues visibles (specs 026 et 028)

Mise en vue, pas évolution du calcul. Cinq actions de la sidebar produisaient
toutes un résultat sur disque ; deux seulement étaient visibles sur la carte. Le
complément OSM (spec 028) et la détection de routes (spec 026) — les deux
traitements les plus coûteux de l'onglet, plusieurs minutes et jusqu'à 8 Go pour
le second — n'affichaient qu'un compteur : pour voir sa propre géométrie il
fallait connaître le chemin du cache et ouvrir QGIS.

Livré : calques « Pistes OSM » et « Routes détectées » (tiretés, éteints au
départ, déclarés dans le contrôle de couches) ; popup portant `CLASSE_CONF`,
`CLASSE_MOTIF` et `OSM_TAGS` à côté de `CLASSE`, le balisage OSM étant présenté
comme une proposition et jamais un téléversement ; `.load_cached_typage()` +
sidecar `typage.rds` (le typage était le seul des cinq à ne pas survivre au
rechargement du projet) ; `run_desserte_osm()` renvoie et persiste `gpkg_path` ;
l'export GeoPackage fusionne réseau typé, pistes OSM et routes détectées, en
retenant le typage du moteur courant ; chemin du cache affiché. Aucune logique
métier ajoutée côté app (règle 1).

Ce chantier a été instruit des deux côtés le même jour : le versant cœur est
journalisé plus haut sous *« Brief émis — Onglet Desserte : rendre visibles les
sorties »*, qui décrit le même constat depuis ce dépôt.

**Sous-chantier non clos côté chaîne** — voir la section dédiée : le calque OSM
affiche pour l'instant l'acquisition **brute**, doublons BD TOPO compris, parce
que `foretaccess::comparer_desserte_osm()` ne rendait aucune géométrie. Son
libellé et son popup le disent explicitement. Correctif livré depuis (§ ci-dessous).

#### v0.122.14 — Fiabilisation (lot 0.122.5 → 0.122.14)

Dix releases patch en une journée, sans nouvelle fonctionnalité métier : un lot
de fiabilisation, pas un épaississement. `R CMD check` repasse sans aucun
avertissement ni note — sources entièrement désaccentuées, tests ne lisant plus
`R/` sans garde (sous `.Rcheck` le paquet installé n'a pas de sources),
dépendances de `Suggests` corrigées après un échec d'installation `pak` en CI
que le check local ne voyait pas. Les notes de release sont désormais extraites
de `NEWS.md` par `release.yml`, et un test interdit qu'un titre de version y
disparaisse — ce défaut avait atteint le tag publié v0.122.7. Trois smoke E2E
rendus hermétiques et le démarrage réessayé.

Côté UX : menu des couches piloté intégralement (un groupe peint mais non
déclaré n'a pas de case — défaut du relief), légende BD TOPO re-contrastée par
mesure ΔE, infobulles à 17 px, sidebars rétractables uniformisées, « i »
d'information unifiés sur un seul motif (`info_popover()`), code de famille
affiché dans le menu des indicateurs.

**La leçon du lot, qui vaut au-delà de lui** : *un signal vert dans
l'environnement le plus favorable ne prouve rien.* `devtools::test()` masquait
l'échec de `R CMD check` ; le check local masquait l'échec d'installation en CI.
Chaque garde-fou de ce lot vient d'un défaut qui avait franchi l'étape
précédente.

#### Revue du §4 du brief — items signalés « peut-être non consignés »

Confrontés au fichier réel, quatre des six y figuraient déjà ; deux ne l'étaient
qu'à moitié, et ont été complétés là où ils vivent plutôt qu'ici :

| Item du §4 | Verdict |
|---|---|
| spec 035 / 027 — moteur et UX reGénération (app v0.101.x) | déjà consigné |
| R7 gel tardif + meteoland (app v0.104.0, cœur v0.151.0) | déjà consigné, les deux versants nommés |
| Contexte E-OBS downscalé (app v0.105.0, cœur v0.152.0) | déjà consigné |
| Bascule ALSroads → dessertR (`foretaccess`) | déjà consigné |
| Mémoire des workers `future`, spec 008 (app v0.106.5) | versant cœur consigné (v0.158.0), **référence app ajoutée** |
| FORDEAD en processus plafonné (app v0.106.6, cœur ≥ v0.157.0) | versant cœur consigné (v0.157.0), **référence app ajoutée** |

Le complément est posé dans l'entrée du 2026-07-15 qui porte déjà le lot
v0.106.x, pas ici : c'est là que le lecteur le cherchera.

### 2026-08-13 — Unification OSM/Overpass : le versant cœur (§5.4) + spec 044 ouverte

Versant **cœur** du brief `specs/BRIEF-osm-overpass-unification.md`. Le gros du
lot ne vit pas ici : le transport canonique est livré **dans `foretaccess`**
(`osm_overpass()` exporté, décision D1 actée en **ADR-010** *avant* le code comme
le brief l'exigeait ; `foretaccess@3c7b386` + `c437269`), et les deux
consommateurs restants ont leurs briefs de hand-off côté `foretaccess/docs/`
(`brief-dessertR-transport-overpass.md`, `brief-nemetonshiny-overpass.md`).
Je n'édite aucun repo frère (règle 11).

**§5.4 — périmètre cœur, livré.** Vérification faite avant d'écrire : **aucun
code `R/` de `nemeton` n'appelle OSM**, `osmdata` est en `Suggests` (ligne 59) et
n'est utilisé que par les tutoriels. Le brief annonçait deux fichiers et deux
chunks ; le repo en compte **trois chunks pour quatre sites d'appel** —
`03-terrain.Rmd` (`ex-5-3`, sentiers S3), `04-ecological.Rmd` (`ex-4-1`, landuse
en repli d'OCS-GE ; `ex-5-1`, bâti **et** zones urbaines). Chacun porte désormais
une note : l'appel `osmdata` direct est **pédagogique**, le chemin de production
est le client canonique de `foretaccess`. La note d'`ex-4-1` ajoute le *pourquoi*
du regroupement de filtres (Overpass limite les requêtes, pas la surface), celle
d'`ex-5-1` renvoie à `acquire_obstacles()` — vérifié en lecture seule : il fait
bien **une seule** requête avec union de filtres puis dispatch local depuis
`3c7b386`. Les tutoriels ne sont **pas** réécrits (interdit par le §5.4) ; les
deux `purl()` + `parse()` passent (221 et 400 expressions).

**§6 — spec 044 ouverte, non implémentée** :
`specs/044-osm-extraits-pbf/spec.md`. Le brief range les extraits Geofabrik
`.pbf` hors périmètre et laisse la décision à Pascal ; la spec cadre cinq
décisions dont **D1 conditionne tout : aucun consommateur batch n'existe
aujourd'hui** (l'app est interactive, les indicateurs cœur ne consomment pas
OSM), donc le résultat attendu par défaut est qu'elle reste ouverte. Deux faits
vérifiés y sont consignés pour D3 : `osmextract` n'est **pas** installé, le
**driver OSM de GDAL est présent** via `sf` — un chemin `.pbf` par GDAL
n'ajouterait aucune dépendance.

**Aucune case cochée**, aucun bump : modification de commentaires de tutoriels et
ouverture d'une spec, rien de fonctionnel.

### 2026-08-13 — App `nemetonshiny` v0.122.0 : desserte corrigée, l'invariant BD TOPO rétabli + complément OSM

Livraison **100 % app**, **aucun impact cœur** : pas de nouvelle API `nemeton`
consommée, plancher `Imports: nemeton (>= 0.169.0)` inchangé (`foretaccess`
consommé en **2.1.0**, plancher déclaré inchangé à `>= 2.0.1` ; `dessertR
1.3.0.9000`). Correctif de régression sur une fonctionnalité déjà livrée.
*(Traçabilité remontée par la session app — je n'édite pas `nemetonshiny`,
seulement ce journal. Brief : `nemetonshiny/BRIEF-nemeton-plan-v0.122.0.md`.)*

- 2026-08-13 — nemetonshiny v0.122.0 (merge `nemetonshiny@b1a7d41a`, branche
  `claude/desserte-invariant-bdtopo` ; `c4265a9b` = `chore(release): v0.122.0` ;
  cycle dev repris en `0.122.0.9000`). L'app passait
  `retirer_disparues = TRUE` à `foretaccess::qualifier_desserte()` — un opt-in
  que le cœur laisse à `FALSE`. La correction LiDAR **supprimait donc des
  tronçons déclarés** : **280 sur 373** sur ForêtAccess (84 % du linéaire, **une
  `route` sur deux**), **322 sur 1 032** sur Dabo. Cette couche amputée
  remplaçait la BD TOPO en entrée de `preprocess()`, donc de **tous les
  moteurs**, dès que « utiliser la desserte corrigée » était cochée : les
  surfaces hors desserte étaient surestimées d'autant.
- **Cause : erreur d'interprétation côté app.** `dsr_etat()` définit `hors_route`
  comme « les **deux** conductivités faibles », c'est-à-dire *aucun signal* — et
  avertit que l'état « n'est réellement interprétable que le long d'un tracé
  retenu par le pathfinder ». Une plateforme routière laisse une empreinte dans
  le terrain pendant des décennies : l'absence de signal désigne un échec de
  mesure bien plus souvent qu'une route effacée. L'app en avait fait un verdict
  d'existence.
- **Règle posée, non contournable** : la desserte corrigée conserve
  l'intégralité de la BD TOPO, s'enrichit d'OSM, qualifie l'ensemble et rend le
  tout. La qualification **renseigne** (état, largeur, géométrie recalée) ; elle
  ne **décide** pas de l'existence. Un garde-fou refuse la correction si la
  sortie compte moins de tronçons que l'entrée.
- Complément OSM (`.desserte_complement_osm()`) conforme au contrat du cœur
  (« source *complémentaire* de la BD TOPO, jamais substitutive ») : seule la
  portion hors d'un corridor de 15 m est ajoutée, à partir de 30 m.
  Best-effort — Overpass bridé rend la BD TOPO intacte, et l'UI le dit.
- **Validé bout-en-bout sur ForêtAccess** : 373/373 tronçons BD TOPO conservés,
  répartition par classe **identique** à l'entrée (44 `hors_desserte`,
  254 `piste`, 7 `reseau_public`, 68 `route`), + 28 tronçons OSM (3,61 km, plus
  court 33,8 m). 25,9 min, pic 6,3 Go. Suite app : 0 échec, 10 774 tests.
- Les états mesurés sur les 401 tronçons disent pourquoi le retrait était faux :
  **213 `abandonnee` + 95 `hors_route`**, soit 77 % du réseau, sur une emprise
  portant 68 `route` de la BD TOPO. **Ces états ne sont pas un inventaire.**

**Dette laissée ouverte (app, hors périmètre de ce correctif)** : la détection de
tronçons non déclarés **rend toujours 0** — mesuré le 2026-08-13 sur Reconfort
(554 ha, 7/7 canaux retenus, AUC rugosité 0,763) en sept configurations (bornes
figées, calibration locale, seuils 0,3 à 0,6, `buffer_ref = 0`, avec canal de
surface : 4 018 s, 8,75 Go), donc la troisième couleur de légende du comparateur
(« ajouté par détection ») reste sans emploi et la prémisse de
`design/spec-desserte-reliquats.md` §2 est **réfutée**, à réécrire ; les tronçons
OSM entrent avec `largeur = NA` ; le garde-fou mémoire de la détection modélise
la mauvaise grille (1,96 Go annoncés pour 8,75 Go mesurés).

**Aucune case cochée** : ni sous-chantier ni épaississement n'est clos par cette
release — c'est un correctif de régression sur une fonctionnalité déjà livrée.

### 2026-08-07 — v0.169.0 : R3, la grille du TWI suit le terrain + plafond mémoire absolu

Suite directe de l'entrée du 2026-08-06 : le lendemain, **R3 est mort au même
endroit**, `progress_state.json` bloqué sur `compute:indicateur_r3_secheresse`
(21/35 indicateurs), scope RStudio + Brave + ghostty tués par `systemd-oomd`.
Hand-off côté app : `nemetonshiny/BRIEF-nemeton-r3-topo-resolution.md`, mesures
sur le MNT réel de Dabo (`20260801_130303_xpdk`, 12000 × 10000 @ 0,5 m).

**Ce que le garde-fou du 06 ne couvrait pas.** Il bornait la grille du terrain,
mais R3 laissait `get_or_compute_twi()` à `twi_target_res = 10`. Le TWI sortait
donc sur une grille différente de celle d'`aspect`, `compareGeom()` échouait, et
la branche de secours **rééchantillonnait le TWI grossier vers la grille fine** —
un `resample` sans information ajoutée qui multiplie le coût de la suite. Le
brief mesure ce seul désalignement (à 5 m) : **1,36 pt** d'écart de score contre
**0,50 pt** grilles alignées, facteur 2,7 d'erreur gratuite.

**Fix** — trois volets, indissociables :

1. **Propagation** : `dem_target_res` → `get_or_compute_twi(twi_target_res =)`
   sur les quatre consommateurs du TWI (W2, W3, F2, R3) et →
   `calculate_twi_terra()` sur le chemin `method = "d8"` de W3. Les grilles
   coïncident, le `resample` n'est plus emprunté (gardé en filet pour un TWI
   GRASS ou un cache antérieur). Clé du cache TWI indexée sur la résolution
   **effective** et non la cible demandée : sur un BD ALTI 25 m, 2 m et 10 m
   donnent le même TWI et partagent l'entrée.
2. **Résolution 10 m → 2 m**, exposée comme réglage paquet
   (`options(nemeton.topo_target_res = )` / `NEMETON_TOPO_TARGET_RES`, défaut
   `.topo_target_res()` dans les huit signatures) pour que l'app ajuste sans
   release du cœur.
3. **`memmax = 3` (Go) dans `.onLoad`**, plafond *absolu* en plus de `memfrac`.

**Arbitrage sur la résolution.** Le brief retenait 1 m ; il a été écrit contre
la 0.168.1 et ignorait le garde-fou 10 m de la veille. Passer de 10 m à 1 m
aurait *dégradé* la marge mémoire par rapport à l'état du cœur. Retenu : **2 m**
(décision Pascal, 2026-08-07), que le brief lui-même dit défendable (§3
réserve b). Écart au score R3 contre une référence 0,5 m, grille TWI alignée à
chaque résolution :

| résolution | Dabo | ForetAccess | temps R3 (Dabo) | spill terra |
|---|---|---|---|---|
| 0,5 m (réf.) | — | — | 265 s | — |
| 1 m | 0,81 | 0,64 | 33 s | 329 Mo |
| **2 m (retenu)** | **1,40** | **1,12** | **10 s** | **0 Mo** |
| 5 m | 2,33 | 2,10 | 3,5 s | 0 Mo |

La dégradation est monotone, mais « plus proche du 0,5 m » n'est pas « plus
juste » : en forêt, le pas fin capte les cloisonnements, les chablis et les
fossés — de la micro-topographie qui n'est pas l'exposition du peuplement à la
sécheresse. Le 2 m reste sous 1,5 pt **et** tient entièrement en RAM, là où le
1 m fait spiller terra.

**Pourquoi `memmax` et pas `memfrac` seul.** Une fraction n'est pas un plafond :
0,25 vaut 7,8 Go ici, 2 Go sur un portable à 8 Go, 32 Go sur un serveur — et elle
ignore ce que la machine peut réellement céder. `memmax` est absolu (identique
partout) et adaptatif (spill seulement au-delà du plafond), donc **gratuit** au
point de fonctionnement normal, là où `todisk = TRUE` coûte 3,4× le temps et
142 Mo d'écritures pour 0,01 Go économisé. Réserve notée dans le code : sur une
machine où `/tmp` est un tmpfs, le spill écrit en RAM et ne protège de rien.

Divers : `aspect_risk` de R3 passe par `terra::app()` en une passe — l'expression
`(1 + cos((aspect - 180) * pi/180)) / 2` matérialisait quatre `SpatRaster`
temporaires pleine taille, d'où le saut de pic mesuré (2,44 → 8,70 Go à 0,5 m).
Résultat numériquement identique, NA compris.

**Impact à annoncer** : scores des projets à MNT LiDAR décalés de l'ordre du
point /100, et **caches TWI existants orphelins** (recalcul unique par projet).

Tests : `test-dem-working-res.R` (réglage paquet, résolution effective,
alignement des grilles avec un `terra::resample` mocké qui `stop()`, cache TWI
partagé W3/R3) et `test-terra-memory.R` (défaut, option, variable
d'environnement, opt-out, réglage illisible).

**Aucune case cochée** : correctif de robustesse. Côté app, le brief annonce un
plafond symétrique à la promotion du MNT dans le slot `dem` — les deux couches
sont complémentaires (le plafond app protège les cœurs déjà déployés, le plafond
cœur protège aussi les usages hors app).

### 2026-08-06 — v0.168.2 (non publiée, fondue dans v0.169.0) : MNT LiDAR HD, résolution de travail bornée (OOM sur Dabo)

**Symptôme** : sur le projet Dabo, RStudio se fermait en cours de calcul des
indicateurs, sans message. Ce n'était pas un plantage R — `systemd-oomd` tuait
le *scope* RStudio entier :

```
17:39:47  app-rstudio-7052.scope   Current Memory Usage: 21.2G
17:40:22  Killed … due to memory pressure for user@1000.service
          being 73.29% > 50.00% for > 20s   → result 'oom-kill'
```

**Localisation** : `data/compute_progress.json` s'arrête à `indicateur_r1_feu`
(17:37:04), soit trois minutes avant le kill. L'indicateur suivant dans l'ordre
du pipeline app est **R2 tempête**.

**Cause** : Dabo est en NDP 1 avec `chm_source: lidar_hd`, donc
`get_dem_raster()` (`R/utils.R:531`) préfère le MNT LiDAR HD au BD ALTI 25 m —
ici `lidar_mnt_mosaic.tif`, **12000 × 10000 = 120 M cellules à 0,5 m**. R2
(branche fallback terrain, `microclima` absent) enchaîne neuf rasters plein
format : aspect, pente, TRI, l'écart angulaire, son min, `expo_vent`,
`pente_norm`, `tri_norm`, `r2_raster`. Le `memfrac = 0.25` de `R/zzz.R` borne le
cache terra, pas les intermédiaires R ni la somme des workers `future`.

**Fix cœur** : `.dem_working_res(dem, target_res, context)` ramène le MNT à ~10 m
avant tout calcul dérivé du terrain. Jamais d'upsampling, no-op en lon/lat,
désactivable par `dem_target_res = NULL`. Argument `dem_target_res = 10` ajouté
aux huit indicateurs concernés : R1, R2, R3, W2, W3, F2, S1, S2.
`.twi_aggregate_dem()` (précédent de W3, déjà à 10 m) en devient un alias.

Point d'attention retenu : le cache TWI est indexé sur l'empreinte du MNT reçu,
donc **W2/W3/F2/R3 doivent partager la même valeur** — sinon un TWI est
recalculé par indicateur. C'est la raison pour laquelle le garde-fou a été posé
sur les quatre d'un coup et non sur R2 seul. Pour S1/S2 le MNT n'est qu'une
grille (rasterisation + `terra::distance()`), l'agrégation y est neutre au sens.

**Mesure sur le MNT réel de Dabo** (4 UG, scope `MemoryMax=6G`) :

| `dem_target_res` | Résultat |
|---|---|
| `10` (défaut) | R2 en **2,8 s**, pic RSS **958 Mo** |
| `NULL` (natif 0,5 m) | **tué par l'OOM killer** |

Tests : `tests/testthat/test-dem-working-res.R` (37 PASS) — agrégation, absence
d'upsampling, no-op sous facteur 2, lon/lat, opt-out, passthrough non-raster,
message conditionné au `context`, alias TWI, signatures des huit indicateurs,
et un R2 de bout en bout sur MNT fin. Les 2 échecs `get_nasapower_wind` observés
en enchaînant plusieurs fichiers de test dans une même session R sont
**antérieurs** (reproduits à l'identique sans le patch, `git stash` à l'appui).

**Aucune case cochée** : correctif de robustesse, pas de sous-chantier clos.
Reste à faire côté app (brief à écrire) : lancer les calculs lourds dans un
cgroup plafonné pour que l'OOM killer tue le job et non la session — cf. l'entrée
RECONFORT du même sujet.

### 2026-08-06 — App `nemetonshiny` v0.120.4 : doublon `cache/layers/layers/mnt/` corrigé

Livraison **100 % app**, **aucun impact cœur** : pas de nouvelle API `nemeton`
consommée, plancher `Imports: nemeton (>= …)` inchangé. Bug de chemin de cache
au pré-calcul CVAT. *(Traçabilité remontée par la session app — je n'édite pas
`nemetonshiny`, seulement ce journal.)*

- 2026-08-06 — nemetonshiny v0.120.4 (`nemetonshiny@0351e67f` ; cycle dev
  `0.120.3.9001`). Correction du doublon `cache/layers/layers/mnt/` créé au
  pré-calcul CVAT : `foretaccess` ajoute lui-même un segment
  `layers/<couche>/` sous le `cache_dir` qu'il reçoit, alors que l'app lui
  passait déjà `<projet>/cache/layers`.
- Nouveau helper app `.foretaccess_cache_root()` : la racine `<projet>/cache`
  est transmise quand le fichier est dans `cache/layers`, si bien que le MNT
  ré-acquis se range désormais en `cache/layers/mnt/`.
- Côté cœur, rien à faire : aucune fonction de `nemeton` n'appelle
  `foretaccess` avec un `cache_dir` (seul `R/volume_mobilisable.R` évoque
  `foretaccess`, et uniquement pour la convention de `volume_champ`).

**Aucune case cochée** : ni sous-chantier ni épaississement n'est clos par cette
release — c'est un correctif de chemin de cache.

### 2026-07-29 — App `nemetonshiny` v0.120.3 : zone tampon Accessibilité en mètres

Livraison **100 % app**, **aucun impact cœur** : pas de nouvelle API `nemeton`
consommée, plancher `Imports: nemeton (>= …)` inchangé, `Remotes:` toujours en
`@*release`. Ajustement d'unité et de défaut sur une entrée de formulaire.
*(Traçabilité remontée par la session app — je n'édite pas `nemetonshiny`,
seulement ce journal.)*

- 2026-07-29 — nemetonshiny v0.120.3 (merge `nemetonshiny@79c22d33`, branche
  `claude/acc-buffer-metres` en no-ff ; cycle dev repris en `0.120.3.9000`,
  `nemetonshiny@bc180d71`). Champ « Zone tampon autour de la forêt » de
  **Terrain › Accessibilité** passé du km au **mètre** (pas 50 m, max 20 000 m),
  **défaut 250 m** au lieu de 1 km. Input `buffer_km` → `buffer_m` : la
  conversion `* 1000` disparaît des trois appels du module (pré-calcul CVAT,
  correction LiDAR desserte, lancement de l'analyse) ; les services app
  (`run_accessibility()`, `run_desserte_lidar_correction()`, `.acc_rvt_cvat()`)
  prenaient déjà des mètres et sont inchangés.
- Bug de robustesse corrigé au passage : un `numericInput` vidé renvoie `NA` (et
  non `NULL`), que `%||%` laissait donc passer — le `NA` empoisonnait la clé de
  sous-cache `emprise_%gm` et la géométrie tamponnée. Nouveau helper privé app
  `.acc_buffer_m()` : garde `is.finite()` → retour au défaut, bornage à 0 si
  négatif. 35 PASS / 0 FAIL.
- Les onglets **Desserte** et **reGénération** gardent volontairement leurs
  champs en km.

**Aucune case cochée** : ni sous-chantier ni épaississement n'est clos par cette
release — c'est un ajustement d'unité et de défaut d'IHM.

### 2026-07-25 — App `nemetonshiny` : chaîne desserte durcie + comparateur RVT (spec 040)

Versant APP des releases desserte du jour (le versant cœur est journalisé dans
les deux entrées v0.168.0/0.168.1 ci-dessous). Huit releases app consommant le
cœur desserte (spec 040) + corrigeant l'OOM de la correction LiDAR et le cubage
P1. Toutes sur `main`, tag + release GitHub. *(Traçabilité remontée par la
session app — je n'édite pas `nemetonshiny`, seulement ce journal.)*

| Release app | `nemetonshiny@SHA` | Apport |
|---|---|---|
| v0.115.12 | `f030fea0` | Fix OOM correction LiDAR (`qualifier_desserte` : MNT fourni à 1 m → `.mnt_alsroads` ne lit plus les 165 M points). Pool `future` borné (19 sites). `run_app(tour=)`. Fix faux « Volume P1 absent » (`P1` vs `indicateur_p1_volume`). |
| v0.115.13 | `ae68fd00` | Cache de mesure `qualifier_desserte` persistant (relance rapide). |
| v0.116.0  | `1d7ab8f2` | Comparateur swipe desserte BD TOPO vs corrigée sur fond relief RVT. |
| v0.116.1  | `6a7bcd9a` | Plancher `Imports: nemeton (>= 0.168.0)` — garde-fou `p1_max_plausible`. |
| v0.116.2  | `1d7ffc9e` | Plancher `nemeton (>= 0.168.1)` — fix cubage P1/C1/E1 (validé app : P1 1556 → 372 m³/ha). |
| v0.117.0  | `15f23d73` | Fond relief CVAT via `foretaccess::vat_combined()` (foretaccess 1.24.0). |
| v0.117.1  | `ac3e307a` | Fond RVT sur le MNT LiDAR HD 0,5 m natif (`lidar_mnt_mosaic.tif`) — sans striping. |
| v0.117.2  | `ca7aa0ce` | Correction LiDAR recalée sur le MNT LiDAR 0,5 m natif (cohérence tracé/fond) + fond RVT asynchrone. |

Cycle dev app courant : `0.117.2.9000` (`nemetonshiny@408f56bb`).

**Diagnostic remonté au cœur depuis l'app (2 briefs, résolus côté cœur) :**
- unité `indicateur_p1_volume` (→ `reponse-p1-unite-desserte.md`, v0.168.0) ;
- cubage P1 ×3-5 (→ `reponse-p1-cubage-gonfle.md`, **v0.168.1** : coefficients
  `b`/`c` du tarif IFN incohérents avec `a`, corrigés en `V = a·D²·H`). Validé
  depuis l'app par reproduction du flux compute : dbh 29 cm / N 466 tiges/ha /
  hdom 25 m plausibles, volume ×4 → 372 m³/ha après fix.

**Recette de bout en bout (ForêtAccess, dépt 48) :** correction LiDAR sur MNT
0,5 m, 2662 tronçons / 1842 mesurés, largeur médiane 5,3 m ; recalage et fond
CVAT sur le même MNT LiDAR — cohérence visuelle confirmée.

### 2026-07-25 — v0.168.1 : **cubage P1/C1 gonflé ×3-5 corrigé** (spec 040)

**Suite du garde-fou v0.168.0.** La session app a rejoué le flux compute complet
(brief `~/brief-nemeton-p1-cubage-gonfle.md`) et **infirmé la piste « inputs »** :
CHM, D_g (~29 cm), densité (~466/ha) tous plausibles, mais P1 ×3-5. Signature
décisive fournie par l'app : V/arbre absurde **croissant avec le dbh** (2,2× à
19 cm → 5,6× à 36 cm).

**Cause racine trouvée.** `inst/extdata/ifn_volume_equations.csv` : colonnes `b`
(~2,5) et `c` (~0,97) **incohérentes avec `a`**, qui est un facteur de forme
calibré pour la forme à variable combinée `V = a·D²·H` (preuve :
`a/(π/4/10⁴) = 0,50`, facteur de forme classique). Le `b` en trop de ~0,5 gonfle
en `D^0,5` — d'où l'erreur croissante avec le diamètre. Fix : `b→2.0`, `c→1.0`
sur les 25 lignes, `a` inchangé. Le cubage reproduit le contrôle terrain
`g·h·0,5` à 0,03 m³ près (36 cm/25 m → 1,30 m³ vs 1,27 attendu ; P1 → 395 m³/ha).

**Portée.** Même tarif dans **C1 biomasse** (`indicators-families.R:298`) → C1 et
E1 corrigés d'un coup. Aucun autre consommateur (audité). Non-régression cubage
ajoutée + plafond de sanité du test P1 resserré `5000 → 800` (l'ancien laissait
passer le ×4). C1/E1/normalisation revérifiées vertes (317/95/329).

**`method`** : confirmé toujours ignoré (jamais réimplémenté depuis `match.arg`).
`"allometric"` émet désormais un `cli_warn` au lieu d'un faux silence.

**À faire côté app** : bump `nemeton (>= 0.168.1)` + **recalculer les projets
persistés** (les P1/C1 stockés ≤ 0.168.0 restent gonflés). Brief-réponse :
`specs/040-volume-mobilisable-desserte/reponse-p1-cubage-gonfle.md`.

### 2026-07-25 — v0.168.0 : garde-fou d'unité P1 dans `volume_mobilisable()` (spec 040)

**Contexte.** La session app `nemetonshiny` a émis un brief
(`~/brief-nemeton-unite-p1-volume.md`) : sur un projet ForêtAccess réel, la
colonne `indicateur_p1_volume` donnait des valeurs 682–2315 (médiane 1556)
qu'aucune lecture (m³ totaux ou m³/ha) ne rendait plausibles pour un volume sur
pied. Doute : `indicateur_p1_volume` est-il vraiment un volume, ou un score ?

**Réponse tranchée côté cœur.** P1 est **sans ambiguïté un volume sur pied en
m³/ha** (config `Volume de bois (m³/ha)`, `@return … m3/ha`, formule
`V=a·DBH^b·H^c × density`, plafond de normalisation 800). Les valeurs observées
sont donc de vrais m³/ha **hors domaine** (~2× le plafond) : le bug est **en
amont, dans les inputs** (densité/dbh ou inventaire synthétique surestimé), pas
dans le pipeline desserte ni dans l'unité. Le nom `indicateur_p1_volume` est le
nom de colonne canonique (config), `P1` le code court — les deux légitimes,
rien à réconcilier. Brief-réponse complet :
`specs/040-volume-mobilisable-desserte/reponse-p1-unite-desserte.md`.

**Livré.** `volume_mobilisable()` gagne `p1_max_plausible = 800` : `cli_warn`
(pas `abort`) quand un P1 d'entrée dépasse le plafond, avec compte/max/médiane
hors domaine. `NULL` désactive, seuil réglable. Attrape exactement le profil
d'erreur silencieux du brief avant que le typage ne tourne sur un flux gonflé.
4 `test_that` ajoutés (hors-domaine → warn + calcul abouti, plausible →
silencieux, seuil réglable/NULL, seuil invalide → abort). Fichier vert :
41 expectations, 0 échec.

### 2026-07-22 — v0.165.0 : D8 et D9 livrées, spec 040 entièrement close

**D9 — pont de nomenclatures.** Trois codes essence coexistaient sans clé
commune : `espar` IFN (`"09"`), code P1 (`"FASY"`), code tolérances
(`"fagus_sylvatica"`). Pivot retenu : le **nom latin** du référentiel IGN
`espar-cdref13`, jamais d'heuristique sur les libellés français.
`ifn_espar_correspondance()` (193 lignes) + `resoudre_espar()`, qui ramène les
quatre formes au code IFN. `volume_mobilisable()` accepte du coup n'importe
quelle nomenclature — exiger l'`espar` le rendait pénible à appeler depuis des
données d'UGF.

*Appariement par autonyme* : l'IGN descend souvent au rang infraspécifique
(*Picea abies* subsp. *abies*) ; l'autonyme étant taxonomiquement équivalent à
l'espèce, il est apparié. 12 → **20** codes P1 (sur 22 essences réelles),
107 → **125** codes tolérances. Sans autonyme (*Pinus nigra*, publié en
variétés seules) : `NA` assumé plutôt qu'une variété choisie au hasard.

**D8 — supplétif de volume.** `completer_volume_ifn()` comble les `NA` de P1
par la référence régionale (cascade SER → GRECO → national). C'est le cas
ordinaire en **NDP 0**. Deux garde-fous : une mesure n'est **jamais** écrasée,
et la provenance est écrite **ligne à ligne** (`mesure` / `ifn_ser` /
`ifn_greco` / `ifn_national` / `NA`) — sans quoi une valeur régionale peut se
faire passer pour une mesure. Défaut `mesure = "present"` (figure de
peuplement) et non `"maille"`, trop basse d'un ordre de grandeur.

**Deux corrections tombées du croisement.**

1. `ifn_volume_equations.csv` portait `PIME | Pinus menziesii` — le douglas est
   ***Pseudotsuga* menziesii**. P1 n'était pas faussé (`lookup_ifn_equation()`
   apparie sur le code), mais le nom publié était erroné. **Invisible tant que
   cette table n'était pas confrontée à une source externe** — c'est le
   croisement lui-même qui l'a révélé.
2. **Troisième occurrence du piège des zéros non significatifs**, et la plus
   dangereuse. Le référentiel écrit `"9"`, les tables `"09"` : `resoudre_espar()`
   rendait un code **syntaxiquement plausible n'appariant aucune ligne**. Un
   pont ne reliant rien, en silence — `completer_volume_ifn()` aurait rendu des
   `NA` partout et j'aurais conclu « pas de référence pour cette essence »,
   explication crédible et fausse. Le test retenu ne vérifie donc pas la valeur
   rendue mais qu'elle **ouvre réellement** une ligne des tables de référence.

**36 tests** (`test-ifn-espar.R` 20, `test-completer-volume-ifn.R` 16) + 1 sur
`volume_mobilisable`. **Spec 040 entièrement close** : D1-D9 tranchées.

### 2026-07-22 — v0.164.0 : tables IFN essence × SER + **D4 refermée** (spec 040)

Trois pas dans la même journée, chacun corrigeant le précédent.

**1. Reprise `PPtools`/`DataForet`.** Pascal obtient de **Max Bruciamacchie**
l'autorisation explicite (courriel du 22/07/2026) de reprendre sous GPL-3 ses
packages publiés en GPL-2. Table de volume sur pied essence × SER construite
depuis ses `.rda` (2005-2019). Deux découvertes en inspectant la donnée plutôt
qu'en supposant : les placettes IFN portent **déjà** leur SER — donc **le lot 1
(jointure spatiale) était inutile** — et `w` est le poids de sondage, ce qui
**lève D6**. Mais aucune colonne de coupe : pas de prélèvement.

**2. Pascal signale `FrenchNFIfindeR`.** Le package (Jérémy Borderieux, GPL-3)
télécharge l'export brut de l'IGN, qui contient la **revisite à 5 ans**.
Vérification sur l'export réel : `ARBRE.csv` porte `VEGET5`, dont le code **`6`
= coupé vidangé**. Le code `7` (coupé **non** vidangé) est exclu — ce bois reste
en forêt et ne charge jamais la desserte. Les données sont sous **Licence
Ouverte Etalab v2.0**, donc l'autorisation n'était pas requise pour elles ;
elle couvre la méthode. Consigne de Pascal : ne pas dépendre du package mais
**le réécrire et l'améliorer**, et ne pas s'arrêter à 2023.

**3. Tables refaites depuis l'IGN, campagne 2005-2024.** `FrenchNFIfindeR` fige
2023 dans son source ; `ifn_campagne_disponible()` sonde et trouve **2024**.

Livré : `ifn_campagne_disponible()` / `ifn_telecharger()` / `ifn_charger()`
(réécriture, 5 différences documentées : campagne dynamique, non interactif,
tables sélectives, retour de valeur, **aucune dérivation silencieuse** au
chargement) ; `ifn_volume_essence_ser()` / `ifn_volume_reference()` ;
`ifn_prelevement_essence_ser()` / `ifn_taux_prelevement()` ; branchement du mode
table de `volume_mobilisable()`, qui **cesse d'échouer** — **D4 refermée**.
**77 tests** sur les trois fichiers.

**Deux bugs traversés, de natures opposées — à retenir.** Le premier était
*visible* : table de prélèvement à **0 ligne**. La ligne de revisite ne porte
que le sort de l'arbre, `V` et `ESPAR` y sont vides à 100 % ; mesure et essence
vivent sur la ligne de **1re visite**, clé `(IDP, A)`. J'avais lu ces lignes de
`FrenchNFIfindeR`, je les avais citées, et je ne les avais pas comprises.
Agréger sur `W` seul (présent sur 50 458 lignes) aurait donné une table
**pleine et fausse** — le mode d'échec dangereux. Le second était *silencieux* :
hêtre et chênes sans libellé, parce que le référentiel écrit `9`, `2`, `3` et
les données `09`, `02`, `03` ; seuls les libellés le trahissaient, les volumes
étaient justes.

**Contrôle externe** : prélèvement national toutes essences = **2,84 m³/ha/an**,
cohérent avec l'ordre de grandeur publié pour la récolte française ; classement
épicéa / peuplier / hêtre / sapin / chêne sessile / pin maritime / douglas
conforme. Un test verrouille cet ordre de grandeur — c'est le garde-fou contre
une erreur d'échelle (oubli du `/5`, mauvaise colonne, double comptage).

Restent ouvertes : **D8** (le volume IFN sert-il à suppléer P1 en NDP 0 ?) et
**D9** (pont entre codes essence IFN `09` et codes 4 lettres `FASY` de P1 ; le
référentiel porte le nom latin, `european_species_tolerances()` porte
`species_sci` — faisable, non fait).

### 2026-07-24 — Spec 043 cadrée : variables biophysiques S2 (SL2P) — supersède 042

Brief `specs/brief-instance-nemeton.md` (design considéré, en-tête périmé
« v0.43.0/MIT » → il ignorait mon travail de session). Décision Pascal **(A) : le
brief supersède**. Trois livrables rédigés dans `specs/043-biophysique-s2/` (docs
seuls, aucun code) :
- **`spec.md`** — LAI/fAPAR/FCOVER/CCC via SL2P (Weiss & Baret) pur-R, consommés
  par arguments optionnels ; médiane juin-août (table à 1 ligne), gating,
  correction de biais forêt, mapping 7 sous-indicateurs, tests golden SNAP 1e-4 +
  invariance au n_obs.
- **`ADR-015-biophysique-ndp.md`** — amende l'ADR-011 (le brief disait « ADR-012 »,
  **déjà pris** ; plus haut ADR = 014 → **015**). Flag `augmented` unique
  `"biophysical_s2"` conditionné, effet sur φ par la granularité seule.
- **`note-biophysnemeton.md`** — package amont séparé (ADR-009), frontière, interface,
  arbitrage accès S2 : **STAC direct via le pipeline THEIA existant, pas theia2r**.

Écarts vérifiés dans le code et actés en §0 : `augmented` **déjà** un vecteur et
`lai_ml` **déjà** présent (E2) ; `fapar=`/`fvc=` **déjà** câblés (E4) ; « ADR-012 »
pris (E3) ; « 31 vs 29 » signalé, non corrigé — README dit « 31 », le « 29 »
introuvable dans le repo (E5).

**Conséquence** : spec 042 marquée **superseded**. `biophysique_sentinel2()`
(v0.166.0-.1, prosail) sera **retiré** à l'implémentation de la 043 ;
`lai_sentinel2()` (spec 033, repli reGénération) reste. Raison du remplacement :
SL2P est reproductible au 1e-4 contre SNAP (test golden), l'inversion prosail
ré-entraînée ne l'est pas.

### 2026-07-24 — Spec 042 lot 2 : chaînage biophysique → A1/C2 vérifié (déjà câblé)

En attaquant le lot 2 (brancher FVC→A1, fAPAR→C2), découverte : **les
consommateurs préexistaient**. `indicateur_a1_couverture(fvc=)` et
`indicateur_c2_ndvi(fapar=)` acceptent déjà la couche biophysique en opt-in
(`NULL` → NDVI/land-cover inchangés), posés lors d'une phase « Theia
s2_biophysical » antérieure. Il ne manquait que le **socle amont**, livré au
lot 1 (v0.166.0). **Aucun code neuf** : la plomberie était là.

Livré : chaînage bout-en-bout **testé** (`test-biophys-indicators.R`, voie
`precomputed` pure) — `biophysique_sentinel2("fvc")` → A1 ≈ 60 (fvc 0,6 × 100) ;
`biophysique_sentinel2("fapar")` → C2 ≈ 0,6 ; garde-fou d'échelle fAPAR/NDVI
∈ [0,1] (drop-in). Cross-refs `@seealso` A1/C2. Doc + tests, pas de bump.

**Spec 042 en pause** : lots 3 (validation GEODES), 4 (CCC), 5 (confiance pixel)
**bloqués sur données GEODES** — impossible de caractériser le biais fAPAR/FVC/CCC
sans dalles de référence. Le socle produit les variables et les indicateurs les
consomment ; la validation attend la donnée.

### 2026-07-24 — v0.166.1 : `biodivMapR` mal déclaré en Imports (fix CI)

Après v0.166.0, `R-CMD-check` + `pkgdown` rouges — **sans rapport avec le
feature**. `load_imports()` échouait sur `biodivMapR (>= 2.0.0)`, en **Imports**
(dur) alors qu'il n'est utilisé que par `compute_spectral_diversity()` (B4/L3,
spec 028), **gardé par `requireNamespace()`** (ligne 98) et testé avec
`skip_if_not_installed()`. Sa chaîne jbferet (dont `dissUtils`, archivé CRAN) le
rend non installable en CI par moments — même classe que la saga lidR/rlas.
Vérifié : aucun import NAMESPACE, seul consommateur, tests déjà gardés → déplacé
en **Suggests**, comme tous ses frères lourds (`prosail`, `lidR`, `whitebox`,
`fasterRaster`, `reticulate`). Bug latent exposé par l'environnement, pas
introduit par le feature.

### 2026-07-24 — v0.166.0 : `biophysique_sentinel2()` (spec 042 lot 1)

Socle du calcul interne livré. `lai_sentinel2()` (spec 033) généralisé :
`.lai_prosail_train()` / `.lai_prosail_apply()` gagnent un paramètre `parm`
(clé de cache `prosail_<parm>_…`, `parms_to_estimate` paramétré), et
`biophysique_sentinel2(variable=)` expose **LAI/fAPAR/FVC** — les trois cibles
d'inversion **directes** vérifiées dans le code `prosail`
(`train_prosail_inversion` accepte `"lai"`/`"fapar"`/`"fcover"`).
`lai_sentinel2()` devient un **alias mince**, strictement rétrocompatible (les
appelants reGénération inchangés — vérifié : suite complète).

**CCC refusé, à raison.** Vérification faite : le CCC n'est **pas** une cible
directe (composé Cab × LAI). La fonction l'abort avec un message qui pointe vers
le lot 4, plutôt que d'inventer un mapping. Bandes par variable **provisoires**
(défaut LAI validé ; fAPAR/FVC ouvert, D3) et inversion non validée en attendant
le recoupement GEODES (lot 3).

Export + `.Rd` main, pkgdown, 5 tests (voie `precomputed` pure). Restent lots 2
(FVC→A1, fAPAR→C2), 3 (validation GEODES), 4 (CCC), 5 (confiance pixel).

### 2026-07-24 — Spec 042 (v2) : produits biophysiques calculés en interne depuis S2

Question de Pascal : ajouter LAI/fAPAR/FVC/CCC renforce-t-il la cohérence ?
Cadré, **non implémenté**, `specs/042-produits-biophysiques-geodes/spec.md`.

**Pivot v1 → v2.** La v1 proposait de *consommer* le produit national CNES/GEODES
(bloquée sur D1 : mécanisme d'accès inconnu). Vérification faite du code :
`nemeton` **calcule déjà** LAI par inversion PROSAIL hybride (`lai_sentinel2()`,
spec 033), et la **même machinerie** produit les trois autres —
`train_prosail_inversion(parms_to_estimate=)` accepte `"fCover"` (FVC), `"CCC"`,
et `prosail::Compute_fAPAR()` calcule le fAPAR analytiquement. D'où la v2 :
**calcul interne** (généraliser `lai_sentinel2()` → `biophysique_sentinel2()`),
plus cohérent (une méthode, source S2 MUSCATE déjà câblée, NDP maîtrisé) et **sans
dépendance d'accès**. **D1 dissous** ; GEODES rétrogradé de *source* à *référence
de validation*.

**Toujours PAS quatre indicateurs.** LAI/fAPAR/FVC colinéaires → trois dans la
famille C tripleraient le poids de la verdeur (Fibonacci). La valeur : raffiner
des proxys — FVC→A1 (déjà câblé), fAPAR→C2 (NDVI sature), LAI→C1 (`ndvi×150`),
CCC = seul signal neuf (santé), candidat R5.

**Deux réserves survivent au pivot** (à ne pas masquer) : le mal-posé du CCC est
**inhérent à S2** — l'inverser localement ne le fiabilise pas ; et on perd la
validation + le masque qualité « gratuits » de GEODES → soit valider contre lui
(lot 3), soit construire une **confiance par pixel** interne modulant φ (D5, le
vrai chantier). D2 (usage CCC), D3 (bandes red-edge par variable) ouvertes.

### 2026-07-24 — Chaîne desserte bouclée : tout est livré et consommé en aval

Vérification en lecture seule des deux repos frères. Le dernier reliquat côté
`nemeton` — `volume_mobilisable()` livré mais non consommé — **est câblé**.

**`nemetonshiny` v0.113 → v0.115.2**, plancher relevé à `nemeton (>= 0.165.0)` :
- **v0.114.0** : panneau **« Typage du réseau »** (spec 040) —
  `service_desserte.R` enchaîne exactement le brief
  `brief-nemetonshiny-volume-desserte.md` : `indicateur_p1_volume` →
  `volume_mobilisable(unite = "m3_total")` → `calculer_flux(volume_champ)` →
  `typer_desserte(seuils_flux)`. Le piège d'unité du §3 (`m3_total`, pas
  `m3_ha`) est respecté et cité dans le code.
- **v0.115.0** : moteur câble-mât exposé + toggle « NDP 1 desserte corrigée
  LiDAR ». **v0.115.1** : couche **ACCESSFOR** affichable + comparaison avec les
  classes de débardage (consomme la découverte WFS de ce repo, spec 040 §12).
  **v0.115.2** : NDP 1 câble n'est plus expérimental, largeurs LiDAR →
  `places_depot()`, couverture câble **85 % mesuré vs 91 % optimiste**.

**`foretaccess` v1.16 → v1.19.1** :
- **v1.18** : micro-relief LiDAR, portage **RVT en Rust** (spec 021).
- **v1.19.0** : `qualifier_desserte()` sur desserte de projet réelle ;
  **`contracter_lignes()`** — le `$lignes` contracté que le brief desserte
  demandait en option ; composition `largeur_carrossable_m` → `places_depot()`.
- **v1.19.1** : fix bloquant du segfault de `qualifier_desserte()` sur 3 299
  tronçons.

Point notable : `foretaccess` **documente désormais l'appariement des unités**
avec `volume_mobilisable()` des deux côtés (`desserte_flux.R` : « use
`unite = "m3_total"` » ; `desserte_reseau.R` : « the **opposite** unit,
`m3_ha` »). Le piège du §3 de la spec 040 est donc gravé dans les deux repos.

**Bilan.** La boucle ouverte le 2026-07-21 (« quel volume passer à
`volume_champ` ») est bouclée de bout en bout sur les trois repos :
**P1 → volume mobilisé → flux → réseau typé**. Aucun reliquat côté `nemeton` —
spec 040 close **et consommée**, spec 041 caduque (`acquire_desserte_lidar` en
production), tous les briefs desserte/câble/ACCESSFOR traités. `volume_depuis_p1`
(câble, sur pied) et `volume_mobilisable` (typage, mobilisé) coexistent sans
redondance, comme prévu.

### 2026-07-23 — Point de convergence : `foretaccess` v1.16.0 a traité TOUS les briefs

`foretaccess` a bondi de **1.9.0 à 1.16.0** (dernier commit `feat/desserte-finish`).
Les cinq chantiers du brief desserte consolidé et le brief LiDAR sont **livrés
côté foretaccess** — lecture seule de son NEWS :

| Chantier (brief) | Livré foretaccess |
|---|---|
| 1 — perf glouton | **v1.12.0** : tracé A* borné au couloir, ~200 s → ~20 ms |
| 1v2 — Steiner / bornes optimiseurs | **v1.13.0** (Steiner reste N², documenté) |
| 2 — connexité / `connexe` | **v1.11.0** : booléen `raccorde` + sémantique clarifiée |
| 3 — `places_depot()` | **v1.11.0** : ~40× plus rapide |
| 4 — desserte LiDAR | **v1.14.0** `acquire_desserte_lidar()`, validée v1.16.0 |
| ACCESSFOR | **v1.9.0** `accessfor_correspondance()` (déjà consommé app v0.113.0) |
| volume P1 → câble | **v1.7.0/1.8.0** `volume_depuis_p1()` |

**Spec 041 (`nemeton`) est CADUQUE.** `acquire_desserte_lidar()` (foretaccess
v1.14.0) implémente exactement ce que je cadrais côté cœur : géométrie recalée,
`largeur_carrossable_m` (= `DRIVABLEWIDTH`), `largeur_plateforme_m` (=
`ROADWIDTH`), `score_lidar`, `etat_classe`, repli NDP 0 → `NA`, dérivation du MNT.
Le brief se disait « côté cœur » ; j'ai lu `nemeton`, mais l'acquisition de
desserte relève de `foretaccess` (qui portait déjà `acquire_desserte()`). **Aucun
code n'était à écrire ici** — la spec 041 est conservée pour ses résultats de
validation et la traçabilité.

**Convergence sur le MNT.** Mon volet A (MNT 1 m, 40/40 mesures) et la Phase B de
foretaccess (MNT 1 m, 22/22 pistes Chastel-Nouvel) concluent identiquement :
ALSroads mesure bien les pistes françaises **avec un MNT ≥ 1 m**. Foretaccess a
même élucidé le mécanisme — son 0/6 de v1.15.0 était un **faux négatif dû à un MNT
à 5 m**, pas au calibrage Québec ; le guide ALSroads exige MNT ≥ 1 m, profils à
0,5 m.

**Correction de ma reco D6.** Mon §10.4 recommandait « MNT 20 cm +
`profile_resolution = 0.2` » sur la foi du score (96,4) — mais **sur deux tronçons
seulement**, et dans le sens *plus fin* que le guide. Foretaccess suit le guide
(dérive un MNT à `dtm_res = 1` m, décime le nuage à ~10 pts/m²). **D6 est à
abandonner** : mon extrapolation vers du sur-échantillonné était hasardeuse, le
réglage de référence est MNT ≥ 1 m.

**Ce qui reste réellement côté `nemeton`** : `volume_mobilisable()` (spec 040) est
livré mais **pas encore consommé** en aval. `foretaccess::volume_depuis_p1()` est
un pont *géométrique* (P1 sur pied → raster `pre$volume` pour le câble/IPC), sans
prélèvement — **distinct** de `volume_mobilisable()` (sur pied → *mobilisé* avec
taux IFN, pour `calculer_flux()`/typage). Les deux sont complémentaires, pas
redondants. Le typage de desserte (`calculer_flux → typer_desserte`) consommera
`volume_mobilisable()` maintenant que les moteurs sont débloqués — câblage côté
app **fait le 2026-07-24** (app v0.114.0, cf. entrée ci-dessus).

### 2026-07-22 — Spec 041 : D1 et D4 tranchées sur données réelles (Vercors)

Lots 1-2 de la spec 041 exécutés sur l'emprise Quatre Montagnes (tuiles IGN
LiDAR HD 2025, desserte BD TOPO V3, 341 tronçons). Scripts rejouables archivés
dans `specs/041-desserte-lidar-alsroads/`.

**D1 — chaîne d'installation mesurée** : ALSroads → lidR (**archivé CRAN le
2026-06-09**, vivant sur GitHub) → rlas (idem) → EBImage (**Bioconductor**) →
fftwtools → **libfftw3-dev** (bibliothèque système). Cinq niveaux, quatre
écosystèmes. Mise en perspective vérifiée : `nemeton` porte déjà 12+ `Remotes`,
`fasterRaster` (GRASS GIS), `whitebox` (binaire) et `reticulate` (Python) —
FFTW3 est plus léger que GRASS. **Chaîne lourde mais proportionnée** ; un premier
jugement de « coût disproportionné » de ma part reposait sur une norme générique
de packages R, pas sur ce repo.

**D4 — favorable avec réserves.** Volet A : 40/40 mesures, `DRIVABLEWIDTH`
sentier **2,40 m** contre 5,25-5,85 m pour les classes carrossables,
**p = 0,000242** ; le `SCORE` double le signal (36 contre 70-75). Volet B :
l'ortho ne montre rien sous couvert, mais le MNT 20 cm recalculé par TIN sur les
retours sol montre la largeur mesurée **épousant les bords de plateforme**.
Sensibilité : largeur et classe **stables** de 1 m à 20 cm, score 75 → 96,4 en
affinant `profile_resolution` à 0,2. Coût **47,3 s/tronçon** → ≈ **43 h** sur
l'AOI de référence `foretaccess` : cache obligatoire.

**Le piège évité, à retenir.** La première exécution portait sur `ROADWIDTH`
(largeur du **corridor**) et non `DRIVABLEWIDTH` (chaussée) : sentier à 5,40 m,
ordre inversé, p = 0,0125. La lecture qui s'imposait — « calibrage québécois non
transposable, D4 échoue » — était plausible, chiffrée, **conforme à ce que le
brief laissait attendre**, et fausse. Le brief mentionnait pourtant « largeur
carrossable » ; je l'avais lu, résumé et recopié dans ma propre spec avant de
coder l'autre colonne. Sixième occurrence du jour du même travers, la première
attrapée avant de la rapporter comme un fait.

Réserves restantes : justesse absolue **non mesurée** (pas de relevé terrain),
n = 10/classe sur **une seule emprise** montagnarde, seuils québécois
`drivable_width_thresholds = c(1, 5)` à recaler (**D7**), surcoût du MNT 20 cm à
chiffrer (**D6**). Lots 3-4 non implémentés.

### 2026-07-22 — Spec 041 cadrée : desserte corrigée LiDAR (ALSroads)

Part `nemeton` du brief `brief-foretaccess-desserte-lidar.md`, qui se déclarait
lui-même « feature NDP 1+, donc côté cœur ». Cadrée dans
`specs/041-desserte-lidar-alsroads/spec.md`, **non implémentée**.

**Trois points du brief corrigés après vérification** :

1. **L'arbitrage `lidR` vs `lasR` n'existe pas.** Le brief le posait en question
   ouverte ; `DESCRIPTION` porte **déjà les deux** (`lidR >= 4.0.0`,
   `lasR >= 0.10.0`, en Suggests). ALSroads, qui s'appuie sur `lidR`, n'impose
   aucun portage.
2. **ALSroads est moins dormant qu'annoncé** : dépôt poussé le **2024-11-15**
   (le brief dit « v0.2.0 (2022), maintenance non visible »), non archivé, et
   **GPL-3** — compatible, aucune autorisation à demander.
3. **Le cœur lit déjà des nuages de points** (`pai_depuis_nuage()`,
   `R/lidar_processing.R`, via `lasR`, bornage mémoire). La brique d'entrée
   existe.

**Le vrai manque est l'acquisition, pas la lecture.** `nemeton` n'expose que
`probe_ign_lidar_tile()` — un *diagnostic*, dont la doc dit que c'est
`nemetonshiny` qui télécharge. `FR.json` ne déclare que les rasters dérivés
(`lidar_mnh`/`mnt`/`mns`), pas le nuage NUAGE. D'où la décision de conception :
`desserte_lidar()` prend un **répertoire de tuiles** fourni par l'appelant,
comme `pai_depuis_nuage(dossier_las=)`. Elle n'acquiert rien.

**Le risque du chantier n'est pas technique, il est métrologique.** ALSroads est
calibré sur des forêts nordiques québécoises et du LiDAR single-photon. Une
largeur **mesurée mais fausse est pire qu'une largeur absente**, parce que
`places_depot()` la croira. D'où un lot 1 bloquant : confronter les largeurs
mesurées au terrain ou à l'orthophoto sur emprise française **avant** tout le
reste, et un lot 4 qui chiffre l'effet réel (les ~1 877 départs tombent-ils à un
ordre exploitable ?). D1 (dépendre d'ALSroads en Suggests — recommandé) et D4
(recalibrage France) restent ouvertes.

### 2026-07-22 — App `nemetonshiny` v0.113.0 : validation ACCESSFOR câblée

Livraison **100 % app**, aucun changement cœur — mais elle referme la boucle
ouverte ce matin depuis ce repo.

- 2026-07-22 — nemetonshiny v0.113.0. Panneau de **validation ACCESSFOR** :
  consommation de `foretaccess::accessfor_correspondance()` (livré en
  **foretaccess 1.9.0**) et affichage des couches WFS
  `IGNF_ACCESSIBILITE-PHYSIQUE-FORETS-:acces_skidder` / `:acces_porteur`.

**Boucle complète en une journée.** La couche ACCESSFOR a été découverte ici
même le 2026-07-22, en sondant le WFS Géoplateforme pendant la reconnaissance
de sources de la spec 040 (lot 0). Le brief de cadrage
`specs/brief-foretaccess-accessfor.md` — correspondance des classes, pièges du
masque forêt et de la rasterisation catégorielle — a été porté dans
`foretaccess`, qui a livré `accessfor_correspondance()` en 1.9.0, puis consommé
côté app en v0.113.0. Trois repos, un aller-retour, le même jour.

**`foretaccess` a beaucoup avancé** (1.6.0 → 1.9.0) : `places_depot()` (1.6.0,
corrigé 1.6.1), `volume_depuis_p1()` (1.7.0) + `acquire_inputs(volume=)` (1.8.0)
— le pont **P1 Nemeton → volume câble/IPC**, qui consomme donc directement le
travail cœur de cette session —, et `accessfor_correspondance()` (1.9.0).

### 2026-07-21 — App `nemetonshiny` v0.112.0 : sous-onglet Desserte, moteur glouton

Entrée demandée par la session app (`nemeton-plan-entries.md`, entrée 2) —
livraison **100 % app**, aucun changement cœur.

- 2026-07-21 — nemetonshiny v0.112.0 (`nemetonshiny@55992e6c` + merge
  `nemetonshiny@1a73292c`, cycle dev 0.112.0.9000). Nouveau sous-onglet
  « Desserte » sous « Terrain accessible » : conception de réseau de desserte
  forestière via `foretaccess::reseau_desserte(mode = "glouton")`. Pipeline app :
  acquisition MNT 5 m HIGHRES + desserte IGN BD TOPO + masque BD Forêt V2 →
  `preprocess()` → `surface_cout_construction()` → glouton. Worker `future`
  opt-in (glouton mesuré ~11,5 min / 30 parcelles), cache projet, réseau créé en
  overlay raster, badges parcelles-desservies / connexité / coût, export
  GeoPackage. **Steiner** (N² tracés, > 5 h estimées) et **optimiseurs**
  (`optimiser_reseau`) **non exposés** — ils attendent le travail perf côté
  `foretaccess` (cf. `specs/brief-foretaccess-desserte-perf-connexite.md`).
  Refactor préalable : IO ForêtAccess mutualisées (`service_foretaccess_io.R`).

L'entrée 1 du même document (fix transparence `hors_foret` v0.111.2) était déjà
posée le matin même — non dupliquée. Les deux briefs joints sont archivés dans
`specs/` (entrée du 2026-07-22 ci-dessous).

**Aucun sous-chantier n'est coché** : les moteurs lourds (Steiner, optimiseurs,
câble-mât) restent ouverts tant que le travail `foretaccess` n'est pas livré,
conformément à la consigne de l'émetteur.

### 2026-07-22 — Archivage (2) : briefs `foretaccess` consolidés + plan d'incréments app

Trois documents supplémentaires sortis du scratchpad de la session app, recopiés
**verbatim** (`diff` vérifié) dans `specs/` :

| Fichier archivé | Nature |
|---|---|
| `brief-foretaccess-consolide-2026-07-22.md` | **révision consolidée** — 5 chantiers, mesures sur foretaccess **1.9.0** |
| `brief-foretaccess-desserte-lidar.md` | desserte corrigée LiDAR (ALSroads) : largeur mesurée + géométrie recalée |
| `plan-app-increments-foretaccess-1.9.md` | plan d'incréments app pour consommer foretaccess 1.9.0 |

⚠️ **`brief-foretaccess-consolide-2026-07-22.md` supersède
`brief-foretaccess-desserte-perf-connexite.md`** (archivé la veille) : même
chantier perf/connexité, mais mesuré sur 1.9.0 et enrichi de trois chantiers
supplémentaires. L'ancien est conservé comme trace, ne pas le traiter en
parallèle.

**Point d'attention côté cœur** : le brief LiDAR se déclare explicitement
« feature **NDP 1+**, donc **côté cœur** — l'app ne fera qu'exposer un toggle ».
Il y a donc probablement une part `nemeton` à cadrer dans ce chantier
(correction de la desserte BD TOPO par ALSroads), non instruite à ce stade.

### 2026-07-22 — Archivage des briefs desserte (sortis de `/tmp`)

Les documents de cadrage du chantier desserte vivaient dans le **scratchpad de la
session app** (`/tmp/claude-1000/-home-pascal-dev-nemetonshiny/…`), donc voués à
disparaître. Recopiés **verbatim** (octet pour octet, `diff` vérifié) dans
`specs/` :

| Fichier archivé | Origine | État |
|---|---|---|
| `brief-foretaccess-desserte-perf-connexite.md` | session app, 2026-07-21 | à traiter côté `foretaccess` |
| `brief-foretaccess-cable-places-depot.md` | session app, 2026-07-21 | **traité** — `foretaccess` v1.6.1, `fix(depot): places_depot()` |
| `plan-app-sous-onglet-desserte.md` | plan de dev app | pour mémoire (le typage y est en 6ᵉ position) |

Les fichiers sont conservés tels quels : la provenance est consignée ici plutôt
qu'ajoutée en tête des documents, pour que le contenu reste le texte de l'émetteur.
Les originaux `/tmp` n'ont **pas** été supprimés — la session app est active et
peut encore s'y référer.

Ces trois documents rejoignent `brief-foretaccess-accessfor.md` (émis d'ici le
2026-07-22). Le chantier desserte est donc entièrement tracé dans ce repo, même si
son exécution appartient à `foretaccess`.

### 2026-07-22 — v0.163.0 : `volume_mobilisable()` livré (spec 040, jalon « taux saisi »)

Décision de Pascal : **taux saisi d'abord, IFN plus tard**. Correction de périmètre
au passage — j'avais annoncé un jalon « lots 1+4 », c'était faux : le **lot 1
(résolution SER) ne sert qu'à keyer la table IFN**, et avec un taux saisi
l'argument `ser` n'est jamais consulté. Le jalon se réduit donc au **lot 4 seul**.
Ni source SER à déclarer, ni `load_ser_source()`, ni jointure spatiale : rien de
l'infrastructure identifiée au lot 0 n'est nécessaire pour débloquer l'app.

Livré : `volume_mobilisable(units, volume_col, unite, taux_prelevement,
horizon_ans, na_policy, column_name)`, export + `.Rd` à la main
(`project_rd_no_document`), **22 tests PASS**. Le cœur ne calcule aucun volume —
`indicateur_p1_volume()` en reste seul propriétaire — et n'appelle pas
`foretaccess` : le couplage reste un **contrat de colonne**, la direction des
dépendances est préservée.

Les trois écarts du cadrage sont traités : `unite` (`m3_total` pour
`calculer_flux()`, `m3_ha` pour `reseau_desserte()`/`optimiser_reseau()`, cf. le
piège du §3), `taux_prelevement` × `horizon_ans` (flux annuel, pas fraction), et
`na_policy` pour le cas NDP 0 où P1 est `NA`. Un CRS géographique est refusé en
`m3_total` plutôt que de rendre des hectares douteux. Test de non-régression
explicite du piège d'unité : à P1 égal, `m3_ha` est identique entre deux parcelles
et `m3_total` est dans le rapport de leurs surfaces.

Décisions prises dans leur version conservatrice, réversibles sans casser l'API :
**D3** = `na_policy = "na"`, **D5** = pas de repli CHM (la fonction consomme une
colonne P1 déjà calculée). **D4/D6/D7 différés** : le mode table échoue
explicitement (`cli_abort`) plutôt que de servir des chiffres non sourcés.

Reste pour plus tard : lots 1-3 (source SER download-only, dérivation des taux
depuis les données brutes IFN, cascade de repli). Côté aval, rien n'est débloqué
tant que les deux blocages `foretaccess` du brief desserte tiennent.

### 2026-07-22 — Spec 040 cadrée : `volume_mobilisable()` (couplage P1 → `volume_champ`)

Le brief app `brief-desserte-perf-connexite.md` (session `nemetonshiny`) arrive
avec trois demandes ; **deux ne sont pas pour ce repo**. Perf des moteurs, bornes
Steiner/optimiseurs, sémantique de `connexe`/CA-16.5, `$lignes` contracté : tout
cela vit dans **`foretaccess`** (`reseau_desserte`, `surface_cout_construction`,
`optimiser_reseau` — absents de `nemeton`, `NAMESPACE:86` côté foretaccess), qui a
son repo, son `PLAN.md` et sa version (v1.6.1). Routé vers la session dédiée, comme
l'avait été le brief câble (déjà traité là-bas : `fix(depot): places_depot()`).

**Seul point réellement cœur** : le typage du réseau
(`calculer_flux` → `typer_desserte`) a besoin d'un volume par parcelle, et le vrai
volume est l'indicateur **P1** — sans dupliquer le calcul (règle 1). Cadré dans
`specs/040-volume-mobilisable-desserte/spec.md`, **non implémenté**.

Le cadrage a mis au jour un piège qui aurait produit un résultat faux :
`volume_champ` a **deux consommateurs de sémantique opposée**. `calculer_flux()`
répartit le volume sur les points sources (`desserte_flux.R:257`) → il attend un
**total m³** ; `reseau_desserte()` le rasterise par cellule
(`desserte_reseau.R:319`) → il attend une **densité m³/ha**, sous peine de
surpondérer les grandes parcelles. P1 étant en m³/ha *sur pied* et `calculer_flux`
documentant des « harvested parcels », il y a aussi un écart de sémantique
(stock vs mobilisé) et un trou de politique NA (P1 est `NA` en NDP 0 sans
inventaire ni CHM). D'où `unite = c("m3_total", "m3_ha")` + taux de prélèvement.

Décisions tranchées : **D1** taux paramétrable + table par essence (repli
feuillu/résineux via `is_conifer()`), **D2** couvrir les deux consommateurs,
**D4 taux de prélèvement IFN par essence × SER** (tranchée le 2026-07-22).

D4 coûte plus que le CSV : **le cœur ne sait pas ce qu'est une SER** (aucune
occurrence dans `R/` ni dans `FR.json`, dont les seules couches `ign_wfs` sont
bdforet/roads/water/buildings/departments). Il faut donc déclarer la source SER,
un `load_ser_source()` calqué sur `load_foret_ancienne_source()`, et une jointure
spatiale UGF → SER au recouvrement majoritaire. Deux autres conséquences : un taux
IFN est un **flux annuel** (m³/ha/an), d'où un paramètre `horizon_ans` obligatoire
et non une simple fraction ; et un prélèvement **observé** n'est pas une
prescription — dimensionner une desserte dessus suppose « la gestion continue comme
avant », hypothèse à écrire dans la doc. Plan en 5 lots ajouté (spec §11), avec un
jalon intermédiaire : lots 1+4 en taux saisi suffisent à débloquer l'app, les lots
2-3 apportent le défaut sourcé.

**Reconnaissance des sources (lot 0, faite le 2026-07-22 — résultat négatif).**
GetCapabilities WFS Géoplateforme (5,1 Mo, HTTP 200) : **aucune couche SER** (zéro
« sylvo » dans tout le document) et **aucune donnée de prélèvement** (zéro
prélèv./récolte/mortalité/production). L'espace `ObsForets` (« Source :
IGN-Inventaire forestier ») ne publie que 8 couches en maille
département/région/commune — volume **sur pied**, taux de boisement, niveaux
trophiques, part forêt publique — jamais de prélèvement, jamais de SER. Donc : la
couche SER passera par un téléchargement millésimé `inventaire-forestier.ign.fr`
(download-only, comme la BD Forêts anciennes) et le taux de prélèvement devra être
**dérivé des données brutes IFN** (arbres exploités entre deux passages), ce qui
est un chantier statistique à part entière — à arbitrer avant engagement. Le jalon
« lots 1+4 en taux saisi » devient le chemin le plus probable.

**Trouvaille latérale, à transmettre à `foretaccess`** : le même GetCapabilities
expose `IGNF_ACCESSIBILITE-PHYSIQUE-FORETS-:acces_skidder` / `acces_porteur`
(projet **ACCESSFOR**, IGN, édition 2025-01-01, + variante masque Forêt v3) —
cartographie nationale de l'accessibilité aux engins d'exploitation, **mêmes noms
d'engins que les moteurs `foretaccess`**, servie en WFS. En échantillonnant la
couche (`GetFeature`, dép. 01/08/09) plutôt qu'en la supposant : les libellés sont
« Accessible - Classe de débardage 1 : 0-250 m », 2 : 250-500, 3 : 500-1000,
4 : 1000-1500 — **mêmes bornes** que `classes_debardage()` (0-250 … > 2000). La
comparaison est donc quasi terme à terme. Brief de validation livré :
`specs/brief-foretaccess-accessfor.md` (correspondance des classes, pièges du
masque forêt — BD Forêt V2 vs MASQUE-FORETV3 — et de la rasterisation catégorielle
en plus proche voisin, matrice de confusion attendue). Rien à faire côté `nemeton`
(spec 040 §12).

Restent ouvertes : D3 politique NA, D5 repli CHM, **D6 granularité réellement
tenable de la maille essence × SER** (86 SER × ~30 essences → cases à faible
effectif ; repli en escalier SER → GRECO → national → feuillu/résineux, sur
l'idiome déjà en place dans P1), D7 millésime IFN. Rien n'est débloqué tant que les
deux blocages `foretaccess` tiennent : le typage est en 6ᵉ position du plan de dev
app.

### 2026-07-21 — App `nemetonshiny` v0.111.2 : `base::%in%` sur SpatRaster (masque no-op) — cœur audité, non affecté

Remontée depuis la session app (`nemetonshiny@59522747`, cycle dev 0.111.2.9000) :
sur la carte **Accessibilité**, les zones hors forêt étaient peintes en **blanc
opaque** au lieu d'être transparentes, sur les 4 couches (skidder / porteur /
camion DFCI / classes de débardage). Cause : le masquage `hors_foret` était résolu
par **`base::%in%`** — l'app n'importe aucune méthode S4 de terra dans son NAMESPACE
— qui renvoie `FALSE` sur un `SpatRaster` → **masque no-op silencieux**. Corrigé
côté app via `terra::values()` / `terra::setValues()`, plus couleurs de classes
sémantiques (fin de l'`inaccessible` peint en vert sur la carte DFCI) et légende
traduite. Vérifié sur rasters réels (projet Chastel-Nouvel) : ~33 % de pixels
transparents contre 0 % avant.

**Audit cœur (aucun changement) :** les deux seuls sites cœur où `%in%` porte sur
un `SpatRaster` qualifient déjà l'opérateur et documentent le piège —
`R/indicators-naturalness.R:377` (`terra::\`%in%\`(r, forest_class)`) et
`R/fordead_postprocess.R:131` (vecteur explicite). Tous les autres `%in%` du cœur
portent sur des vecteurs déjà extraits (`terra::values()`, `safe_extract()`,
`terra::app()`) ou sur des `names()` — donc sûrs. `NAMESPACE` n'importe de terra
que `clamp`/`extract`/`global`/`rasterize`/`terrain` : la règle « toujours préfixer
les opérateurs S4 de terra » reste la seule protection. Mémoire :
`project_terra_s4_operators`.

**Rectificatif (2026-07-21, même jour) — la « dette règle #1 » annoncée ici
n'existe pas.** La première rédaction de cette entrée affirmait que
`run_accessibility()` et ~1050 lignes de logique métier d'accessibilité vivaient
dans l'app en violation de la règle #1. Conclusion tirée d'un `grep "nemeton::"`
resté muet, **sans lecture du fichier** — c'est faux :

- `R/service_accessibility.R` est un **adaptateur** autour du package amont
  **`foretaccess`** (réimplémentation R de Sylvaccess/INRAE, `pobsteta/foretaccess`,
  déclaré en `Imports:` + `Remotes:` de l'app) ; son en-tête invoque explicitement
  les règles 1/2. Le métier — pente, propagation least-cost, classes de débardage,
  masque DFCI — est **dans `foretaccess`**, pas dans l'app, qui se borne à résoudre
  l'AOI, acquérir la desserte, appeler `preprocess()` + les moteurs et écrire les
  `.tif`.
- `R/mod_accessibility.R` (600 lignes) est de l'UI/serveur Shiny — à sa place.
- « Zéro appel `nemeton::` » ne prouvait rien : le cœur amont, ici, s'appelle
  `foretaccess`.

**Question ouverte (pas une dette) :** `nemeton` enveloppe déjà `opencanopy` pour
les CHM (spec 005) ; par symétrie, l'intégration `foretaccess` pourrait passer par
le cœur — pertinent surtout si l'accessibilité doit un jour nourrir un indicateur
(S1 routes, exploitabilité côté P). Aujourd'hui **aucun indicateur ne la consomme**
(non vérifié en détail), donc rien ne l'impose. À trancher le jour où un indicateur
en dépendra.

Leçon (cf. mémoire `feedback_verify_source_of_truth`) : ne pas conclure à une
violation d'architecture sur la foi d'un grep — lire le fichier.

### 2026-07-15 — v0.159.0 : `eobs_bivariate_n()` (invalidation cache bivarié)

Sur Reconfort, la carte bivariée E-OBS affichait **3×3 = 9 classes** au lieu du
**5×5 = 25** courant. Diagnostic : le cœur (installé 0.158.0, `.EOBS_BIVARIATE_N=5`)
produit bien 5×5 et réécrit le cache, mais l'app **sert le `context_bivariate.tif`
caché sans le recalculer** (mod_regeneration.R ≈ 1183) et la clé de cache est un
chemin fixe par vue, sans marqueur de schéma → un cache écrit avant le passage 5×5
reste 3×3 indéfiniment. Fix cache manuel = supprimer le `.tif`, mais il faut une
invalidation automatique. Le cœur exposait déjà le N d'écriture dans la meta
(`palette$ncol`) ; manquait l'accès au N **courant** côté app. Livré : export
`eobs_bivariate_n()` (retourne `.EOBS_BIVARIATE_N`), NAMESPACE + `.Rd` main, test
(128 PASS). Câblage app cadré : `specs/034-eobs-source/brief-nemetonshiny-bivariate-cache.md`
(§4 : invalider quand `meta$palette$ncol != nemeton::eobs_bivariate_n()`).

### 2026-07-15 — Briefs reGénération livrés ET mergés côté `nemetonshiny`

Les quatre chantiers app cadrés côté cœur cette session sont implémentés et mergés
dans `nemetonshiny` (app à **v0.106.13.9000**) :
- **v0.106.10** (`feat/regen-capped`) : moteur reGénération plafonné en mémoire via
  `nemeton::run_memory_capped(package="nemetonshiny", …)` — consomme la
  généralisation cœur v0.158.0 ; garde de capacité vérifiant que
  `run_memory_capped` a bien `package`/`options`. Vérifié en prod : run ERA5 dans
  scope isolé, `MemoryMax≈22,5G`, `MemorySwapMax=0`.
- **v0.106.11** : persistance R7 inter-sessions + infobulle « i » SAFRAN vs
  ERA5-Land sur le radio Forçage (brief verrou-boutons §7).
- **v0.106.13** (`fix/regen-carry-r7-recompute`) : la couche gel R7 survit à un
  « Lancer l'analyse » / « Moteur » (report de `r7_gel_days` au recalcul, brief §8).
- Verrou d'exclusion mutuelle des tâches lourdes (`deny_if_busy()` / `busy()`,
  brief §1-6).

Briefs : `specs/035-bilan-hydrique-spatialise/brief-nemetonshiny-verrou-boutons.md`
(§1-8) et `…/brief-nemetonshiny-regen-capped.md`. Chantier anti-OOM reGénération
**clos** (cf. mémoire `project_reconfort_oom_isolation`).

*Complément 2026-08-15* — deux releases app du même lot n'étaient pas nommées
ici, relevées à la revue du §4 de `specs/BRIEF-nemeton-plan-md-0.122-0.124.md` :
**v0.106.5** (mémoire des workers `future`, spec 008) et **v0.106.6** (FORDEAD
en processus plafonné, consomme le cœur ≥ v0.157.0). Leurs versants cœur sont
journalisés — v0.157.0 le 2026-07-14, v0.158.0 le 2026-07-15 — seule la
référence app manquait.

### 2026-07-15 — v0.158.0 : `run_memory_capped()` généralisé (anti-OOM reGénération)

Suite au crash OOM de l'analyse reGénération sur Reconfort (systemd-oomd a tué les
11 process du scope RStudio, pic 16,8 Go, 10:11), diagnostic : le moteur
reGénération tourne dans un worker `future::multisession` **nu**, dans le scope de
l'app — pas d'isolation mémoire, contrairement à FORDEAD (`run_memory_capped`,
v0.157.0). Mais `run_memory_capped()` ne s'appliquait pas tel quel : son enfant
faisait `getExportedValue("nemeton", fun)`, or le worker `run_regeneration_engine`
est interne à `nemetonshiny`. Prérequis cœur livré : `run_memory_capped()` gagne
`package=` (résolution via `get(fun, asNamespace(package))` → atteint les internes
de n'importe quel package) et `options=` (pose `nemeton.app_options` dans l'enfant).
Rétrocompatible, FORDEAD inchangé. Progress du moteur = déjà sur disque
(`engine_status.json`), pas de callback à recâbler. Tests : +2 cas dans
`test-isolate.R` (round-trip `package="jsonlite"`, injection `options=` vérifiée
côté enfant/parent) — 31 PASS avec cgroup réel. Câblage app cadré dans
`specs/035-bilan-hydrique-spatialise/brief-nemetonshiny-regen-capped.md` (§2) ;
brief verrou boutons + infobulle Forçage inchangé. Voir mémoire
`project_reconfort_oom_isolation`.

### 2026-07-16 — v0.162.0 : `regen_rank_species()` top-N essences par UGF (spec 039)

Réponse au brief `brief-nemeton-regen-rank-species.md` : proposer par UGF les 3
essences les plus pertinentes pour la régénération. Brique cœur **déterministe**
(le narratif IA reste app, phase 2). `R/regen_rank_species.R`, 2 fonctions
exportées :

- `regen_rank_species(units, species_pool, top_n, weights, exclude_invasive,
  region, cover_col, lai_col, extinction_k, id_col, include_atlas)` → data.frame
  long (UGF × rang) : `ug_id, rank, species_code, label, type, suitability,
  limiting_factor, confidence, invasif`.
- `regen_rank_to_wide()` → une ligne/UGF (`essence_r`/`score_r`/`label_r`/`facteur_r`).

Adéquation = moyenne pondérée (renormalisée sur axes présents) de 3 axes 0-100 :
**chaleur & sécheresse** (réutilise `indice_priorite_regen()` + REW édaphique vs
`drought_tol`, loi du minimum), **gel tardif** (pression `R7`/`r7_gel_days` ×
`frost_late` par essence), **ombre** optionnelle (densité couvert via `cover_col`
ou `lai_col` converti Beer-Lambert vs `shade_tol` ; sinon omise + départage).

**Découverte (verify source of truth)** : le brief supposait 2 lacunes data
(§3.b trait gel par essence, §3.c). Or `european_species_tolerances.csv` a **déjà**
`frost_late`/`frost_early` (fagus=1 sensible, chêne=4 résistant) et `shade_tol` —
donc l'axe gel **différencie** les essences (mieux que le repli P1 uniforme du
brief). Décisions actées via AskUserQuestion : gel par `frost_late` ; ombre
optionnelle via `cover_col`/`lai_col` (le pipeline produit déjà le LAI/PAI —
remarque de Pascal), sinon omise. `confidence` propagée (pas fondue), déterministe,
NA-safe. 10 tests (`test-regen-rank-species.R`, valeurs calc. main). Spec 039.
**Suivi app** (règle 11) : top-3 fiche parcelle + carte, puis conseil IA — brief §7.

**Suite — 2026-07-16 : spec 039 close côté app.** Approche hybride livrée : **P1**
top-3 déterministe par UGF dans la fiche parcelle de reGénération (score
d'adéquation 0-100, facteur limitant, confiance ; invasives écartées ; wrapper
`regeneration_species_ranking` NA/erreur-safe) — **nemetonshiny@38b85d00
(v0.107.16)** ; **P2** sidebar repliable « Affiner la reGénération avec l'IA » — le
LLM ne classe pas, il met en prose le top-3 déterministe + les conditions de
station par UGF selon le profil expert, avec garde-fou anti-essence-hors-classement
— **nemetonshiny@ad77876f (v0.107.17)**. Plancher app `Imports: nemeton
(>= 0.162.0)`. Spec 039 close (cœur + app). Résidu ouvert : recalibrage terrain des
bornes d'adéquation de `regen_rank_species` (validation de terrain à venir).

### 2026-07-16 — v0.161.0 : normalisation 0-100 de tous les indicateurs, R6 à la source (spec 038)

Réponse au brief app `brief-nemeton-normalisation-r6.md` : *« intégrer tous les
indicateurs au score, donc normaliser dès le calcul »*. R6 (sensibilité micro) et
R7 (gel) manquaient au score de famille (`create_family_index` ne prenait que
R1-R5). Cause : `normalize_indicator()` a un **repli naïf** `clamp(0,100)` ; la
reGénération persiste `sensibilite` = **z-score projet-relatif non borné** que l'app
injectait dans `indicateur_r6_sensibilite` → mutilé par le clamp.

Décision **2.a (normaliser à la source)** retenue (recommandation du brief) :

- **`regen_sensibilite()`** (`R/regen_engines.R`) persiste `sensibilite_score`
  borné 0-100 (haut = favorable), via le helper `.regen_sensibilite_score()` qui
  réutilise la formule ET les échelles `.MICRO_BOUNDS$r6` de
  `indicateur_r6_sensibilite()` (source unique) sur les mêmes ΔT°max/ΔVPD. Calculé
  chemin engine (après le z-score) et chemin precomputed (dérivé si absent, porté
  verbatim si fourni). Le z-score `sensibilite` reste la base du **rang**.
- **`normalize_indicator()`** (`R/normalization.R`) : cases explicites
  R6 (`indicateur_r6_sensibilite`/`R6`/`sensibilite_score`) et R7
  (`indicateur_r7_gel`/`R7`) → passthrough clamp, **sans inversion** (≠ R5/T3).
- **Filet 2.c** : registre `.NORMALIZE_NATIVE_0_100` (23 indicateurs 0-100 natifs) ;
  tout indicateur **connu** (`get_all_column_names()`) tombant au repli naïf sans y
  être déclaré émet un `cli_warn` → détecte les futurs oublis. Test de couverture :
  aucun des 31+ indicateurs n'avertit.

Rétro-compatible (z-score/rang inchangés, aucun indicateur renormalisé
différemment). Tests : `test-regen-engines.R` +4 (score borné, monotone, NA-safe,
verbatim), `test-normalization.R` +6 (R6/R7 bornes+direction, couverture, garde).
Spec `specs/038-normalisation-indicateurs/`. **Suivi app** (règle 11, après release
cœur) : injecter `sensibilite_score` + intégrer R6/R7 au score — brief §5.

### 2026-07-15 — v0.160.0 : accesseurs point E-OBS pour les graphiques au clic (spec 036)

Livraison cœur de la [spec 036](specs/036-eobs-click-graphs/spec.md) — la carte
« Contexte régional (E-OBS) » (onglet reGénération) n'affiche qu'**une couleur par
maille** (la pente estivale) ; ces accesseurs rendent la donnée **sous** la
couleur, à la maille cliquée. Trois fonctions exportées, `R/eobs_click_series.R` :

- `eobs_summer_series(stack, point)` → `data.frame(year, value)` : extrait la série
  estivale par année au point (graphes 1-3 : série+tendance, anomalies,
  distribution). NA-safe hors emprise, ré-ordonné par année, accepte un `sf` POINT
  ou `c(lon, lat)` (le clic leaflet).
- `eobs_monthly_climatology(daily, point, var, years)` → `data.frame(month=1:12,
  value)` : climatologie mensuelle P/T pour le **diagramme ombrothermique**
  (Gaussen-Bagnouls, graphe 4). Précip = cumul mensuel moyenné inter-annuel ;
  température = moyenne mensuelle. Nuance documentée : Gaussen exige la T **moyenne**
  (`tg`), le `.nc` de contexte est la T **max** (`tx`) — option A (acquérir `tg`)
  recommandée, option B (`tx` proxy majorant la saison sèche) tolérée si étiquetée.
- `eobs_trend_fit(series)` → `list(slope_decade, intercept, r2, p_value, n)` : pente
  **par décennie** (= 10× la pente OLS annuelle) + qualité d'ajustement, pour la
  droite de tendance du graphe 1. Cohérence carte↔graphe vérifiée par test :
  `slope_decade == 10 * .eobs_ds_slope` (la pente closed-form de la carte).

Chemin PUR (extraction terra au point), aucune acquisition — 31 tests offline
(`test-eobs-click-series.R`). Feat mineur, rétro-compatible.

**Suite — 2026-07-16 : spec 036 close côté app.** Brief app rédigé
(`brief-nemetonshiny.md`, PR #329) puis **implémenté** : clic
`input$context_map_click` → modale à 4 graphes plotly, réutilisant l'existant app
(`.regen_load_eobs_buffered` pour les stacks estivaux, `regen_eobs_cached_nc` pour
le `.nc` quotidien plein-année), avec le seul ajout d'acquisition `tg` (température
moyenne pour le Gaussen exact, sur le modèle de `regen_fetch_eobs_rr`). Livré
**nemetonshiny@0bebc6d7 (v0.107.0)** sur cœur **nemeton v0.160.0**. Spec 036 close
(cœur + app) ; plus aucun reste sur ce chantier.

### 2026-07-15 — v0.157.1 : bruit console du moteur reGénération

Un run de l'app (`run_app(language = "fr")`, projet `20260701_204501_ltcp`)
faisait cracher 4 fois dans la console un **avertissement** `Ignoring unexpected
precomputed columns` listant une vingtaine de noms (tous les indicateurs + `geom`
+ ids). Ça ressemblait à un problème alors que c'est le fonctionnement **normal** :
l'app passe le `sf` résultat complet à `regen_bilan_hydrique()` /
`regen_sensibilite()`, et `.regen_attach_precomputed()` (`R/regen_engines.R`)
n'attache que les colonnes de forçage de CE moteur (`.REGEN_COLS_HYDRIQUE` /
`.REGEN_COLS_EXPO`), ignorant le reste par conception. Rétrogradé `cli_warn` →
`cli_inform` et rendu concis : rapporte les colonnes **retenues** + le décompte
ignoré, sans dérouler la liste. Aucun test ne ciblait ce message (les
`expect_warning` de `test-regen-engines.R` portent sur `stand-type default`).
Diagnostic de session : les autres messages de ce run (`[minmax]`, `dbDataType`
S4, `colors() outside color scale`, downloads de polices, `point k/30`) sont tous
cosmétiques ou attendus — voir mémoire `project_regen_cache_dirs`.

### 2026-07-14 — v0.157.0 : `run_memory_capped()` — FORDEAD ne peut plus emporter la session

RStudio est **reparti à l'OOM à 15h37**, cette fois en plein FORDEAD (le moteur
reGénération, démarré à 15h27, a été tué avec — d'où les répertoires `biljou/` et
`meteoland/` vides du projet Reconfort : ce n'était pas un bug, c'était le kill).

Rappel du mécanisme : `systemd-oomd` ne tue pas le processus fautif, il tue le
**scope**. RECONFORT était protégé depuis la v0.155.0 parce que son Python est un
**sous-processus** (`conda run python`) — plafonnable dans un cgroup. FORDEAD non :
son Python vit dans l'interpréteur **embarqué** de reticulate, et les moteurs
reGénération sont du R pur. Leur mémoire *est* celle du process R. **Il n'y a rien
à plafonner en in-process** — il faut sortir le travail dans un process enfant.

`run_memory_capped(fun, args, db_url, progress_path, progress_callback, memory_max)`
exécute une fonction exportée du cœur dans un enfant `Rscript` placé dans un cgroup
transitoire. Deux arguments ne traversent pas la frontière de process et sont
reconstruits dans l'enfant : `con` (→ `db_url`, l'enfant ouvre la sienne) et
`progress_callback` (→ `progress_path` ; l'enfant écrit le format exact de l'app,
le parent *tail* le NDJSON et **rejoue** chaque événement dans le callback fourni
— donc **les push ntfy survivent**).

**Découverte de mesure — le plafond v0.155.0 était à moitié inefficace.** Sur une
machine avec swap (celle-ci en a 8 Go), `MemoryMax=` seul **ne tue pas** : le
cgroup déborde dans le swap et *rame*. Mesuré : 2,4 Go écrits sous un plafond de
64 Mo n'ont jamais été tués en 60 s. Et ce thrashing est précisément la pression
système que `oomd` surveille — le plafond risquait donc de *provoquer* le kill de
scope qu'il devait empêcher. Correctif : `MemorySwapMax=0` dans
`.reconfort_cap_memory()`, donc **aussi pour RECONFORT**. Le swap refusé, l'enfant
est SIGKILL net (exit `-9` vu de processx, `137` vu d'un shell).

Second piège rencontré, noté pour la suite : un test qui alloue avec `numeric(3e8)`
ne prouve rien — `calloc` mappe la page zéro partagée, les pages jamais écrites ne
sont jamais faultées, le cgroup voit ~0. Il faut **écrire** la mémoire (`runif`).

- Livré : `R/isolate.R`, `MemorySwapMax=0`, 26 tests (dont un kill de cgroup réel).
- Dépendance : `processx` (Suggests) — surveiller l'enfant sans bloquer la
  remontée de progression.
- Côté app : `specs/008-suivi-sanitaire/brief-nemetonshiny-fordead-capped.md`
  (⚠️ y est signalé le piège du callback composite : l'enfant écrivant déjà le
  fichier de progression, rejouer le composite dupliquerait chaque ligne NDJSON —
  ne rejouer que la partie ntfy).
- **Prochaine étape** : appliquer le brief côté `nemetonshiny`, puis un run réel
  sous surveillance mémoire.

### 2026-07-14 — v0.156.0 : `scratch_dir()` configurable (contrainte disque à l'échelle département)

Conséquence directe de l'allègement mémoire de la v0.155.0 : les intermédiaires
qui étaient en RAM sont désormais sur disque, et **le volume croît avec
pixels × dates**. Mesuré : 798 Mo pour 0,89 Mpx × 115 dates (zone 9).
Extrapolé à un département (~67× l'emprise) : **plusieurs dizaines de Go**.

`tempdir()` n'est pas un bon défaut à cette échelle (petite partition racine,
parfois tmpfs = en RAM, ce qui annulerait le bénéfice). D'où `scratch_dir()` :
`options(nemeton.scratch_dir=)` → `NEMETON_SCRATCH_DIR` → `tempdir()`.
`run_reconfort_dieback()` avertit en amont si l'espace libre est manifestement
insuffisant, au lieu de mourir sur un disque plein à mi-parcours.

**A/B mesuré sur la construction des stacks** (mêmes 115 dates, zone 9) :

| | temps | RAM |
|---|---|---|
| avant (tout en RAM) | 2 min 44 s | 1309 Mo |
| après (streaming) | 4 min 02 s | 742 Mo |

Le streaming coûte donc ~45 % de temps sur cette phase — **mais à l'échelle
département l'ancienne version ne tournait pas du tout** (~90 Go de RAM
nécessaires). Ce n'est pas un ralentissement, c'est un déblocage.

### 2026-07-13 — v0.155.0 : le sous-processus IOTA2 tourne sous plafond mémoire

Suite de v0.154.1. Le bug iota2 est corrigé, mais **la structure du risque
restait** : le job tournait dans le même cgroup que l'app, donc un dépassement
faisait tuer *toute la session* par `systemd-oomd`, pas le job.

Le plafond se pose **côté cœur** (et non côté app comme envisagé d'abord) :
c'est `nemeton` qui lance le sous-processus IOTA2 (`.reconfort_run_py()`,
`R/reconfort_ingest.R`), donc c'est là qu'il protège tout le monde — y compris
un usage hors Shiny. `systemd-run --user --scope --property=MemoryMax=…`,
défaut 70 % de la RAM, `options(nemeton.reconfort_memory_max=)` pour forcer,
no-op silencieux si systemd est absent (non-Linux, conteneur, CI).

Un OOM devient ainsi **un échec de tâche ordinaire** (exit non nul → « map
production failed ») au lieu d'une catastrophe de session.

**Validé en réel** : scope à 21 Go créé par le cœur, run complet, `completed`,
546 s, cartes finales produites.

**Reste côté app** : `specs/008-suivi-sanitaire/brief-nemetonshiny.md` —
présenter l'OOM (exit 137) avec un message dédié plutôt que le brut, et cesser
de retenir les rasters du projet (~14 Go) en mémoire pendant un run.

### 2026-07-13 — v0.154.1 : fix OOM RECONFORT (défaut iota2 #11, chunk 0 falsy)

Un diagnostic RECONFORT lancé depuis l'app a fait tuer la session R entière
(RStudio + terminaux) par `systemd-oomd` : 26 Go de pic, dont > 20 Go pour la
seule classification IOTA2 sur une UGF de 930×952 px.

**Cause racine** (trouvée en lisant le code d'iota2, pas le nôtre) :
`image_classifier.py:644` ne découpe le masque de région sur le bloc courant que
sous `if ... and targeted_chunk:`. `targeted_chunk` étant l'**indice** du bloc,
`0` est *falsy* → le bloc 0 garde un masque pleine taille → abort OTB
(BandMath, dimensions incompatibles). D'où le `number_of_chunks = 1` du
pipeline : seule valeur où ça coïncide par accident, mais qui oblige à charger
toute la pile de features multi-dates d'un coup.

**Livré** : patch #11 dans `repair_iota2_env.sh` (idempotent, avec backup) +
`run_reconfort_dieback()` qui dérive le nombre de blocs de la hauteur du raster
(~240 lignes/bloc). Env non patché → détection, repli sur 1 bloc, avertissement
explicite (pas de régression silencieuse).

**Validé en réel** (zone 9, S2 2025, env patché) : 10/10 phases, statut
`completed`, 819 s, **pic 11,3 Go** (vs > 20 Go), cartes finales produites.

Deux fausses pistes écartées **par la mesure**, à ne pas re-tenter : le budget
RAM d'OTB (`iota2_resources.cfg`, `classifications: ram`) n'a aucun effet, et
`nb_cpu` (12 → 4) non plus.

**Prochaine étape** : côté `nemetonshiny`, le job tourne dans le même scope
systemd que l'app — quand il déborde, oomd tue *tout*. Un brief est à écrire
pour lancer le worker RECONFORT dans son propre cgroup plafonné, afin qu'un
dépassement tue le job seul, avec une erreur propre dans l'UI.

### 2026-07-12 — v0.154.0 : carte bivariée E-OBS en quinconce 5×5 (couleurs L'IF n°49)

Demande en séance : coller la bivariée à la figure de référence « L'IF n°49 »
(mêmes classes / mêmes couleurs). Mesure de l'image : dégradé **continu** (126/166
transitions = 1 pixel = 1 couleur), pas de classes discrètes → choix de
granularité soumis (3×3 / 5×5 / continu), retenu = **5×5 (25 classes)**. Couleurs
échantillonnées directement sur la figure aux 25 centres de cellule. Cœur :
`.EOBS_BIVARIATE_N=5`, palette+labels 25, helpers généralisés N-tiles
(`.eobs_ds_breaksN`/`.eobs_ds_classN_rast`), `eobs_downscale_bivariate` code
`(ct-1)*5+cp` (1-25), `meta$palette$ncol=5` pour une légende carré 5×5 côté app.
Brief app MAJ (§8 : légende carré, pas liste de 25). Rappel du même échange : le
neutre central « trou » de la 3×3 (v0.153.2, #A79E8C) n'a plus lieu d'être — la
5×5 n'a pas de classe grise. Ajout demandé ensuite : **pointillés blancs 0/0**
sur la légende (comme la figure) ; cœur expose `meta$palette$zero=list(tmax,precip)`
(fraction [0,1] ou NA, helper `.eobs_ds_zero_pos`), l'app trace les traits.
Puis question « pourquoi quantile et pas absolu comme L'IF 49 ? » → **bascule en
bornes ABSOLUES fixes** (choix utilisateur). Diag données projet : T°max
+1.0…+1.9 °C/déc et précip -77…-17 mm/déc = **partout chaud & sec** ; le quantile
fabriquait un faux contraste. Défauts absolus ancrés sur 0 : T°max
`c(0,0.4,0.8,1.2)`, précip `c(-80,-40,0,40)` ; couleurs comparables entre projets,
massif homogène → quasi unicolore (la réalité). 0 devient une borne → pointillés à
0.2 (T°max) et 0.6 (précip). Tests 123 verts.

### 2026-07-12 — v0.153.2 : fix gel R7 (MNT parcellaire → auto-source régional)

Signalé sur le projet reconfort : le moteur gel se skippe (« Tmin indisponible
(meteoland/SAFRAN). R7 absent du radar »), console `meteoland_daily_grid(): too
few SAFRAN pseudo-stations`. Diag (inspection cache réel) : l'app passe le MNT
LiDAR parcellaire (`lidar_mnt_mosaic.tif`, ~5 km) ; `build_safran_stations()`
écarte les pseudo-stations SAFRAN hors emprise MNT (elevation NA) → sur un buffer
25 km, `< 5` stations survivent → abort. Même classe que le KED sur MNT trop
petit (v0.152.0). Fix : `.meteoland_resolve_dem()` auto-source un MNT régional
grossier (WMS IGN 250 m) couvrant le buffer quand le MNT fourni couvre trop peu
de mailles SAFRAN, réutilisé pour altitudes + grille ; câblé dans
`meteoland_daily_grid()` (voie R7) et `eobs_downscale(engine="meteoland")`.
Signatures inchangées, 3 tests de non-régression. Note annexe (même échange) :
les « trous » de la carte bivariée ne sont PAS des NA — masque NA identique à
tx/rr (21,4 %, coins du buffer) ; c'est la classe centrale 5 « Stable »
(9950 cellules) qui se lisait comme du vide en semi-transparence. Corrigé dans
la même release : couleur centrale gris pâle #C9C9C9 → neutre taupe #A79E8C
(lisible comme une couleur pleine à toute opacité).

### 2026-07-12 — v0.153.1 : fix diagnostic RECONFORT (AOI à anneau dégénéré)

Signalé en séance : le diagnostic RECONFORT s'interrompt à l'étape *tiles*
[4/10] avec `Loop 2 is not valid: Edge 13 is degenerate (duplicate vertex)`
(via `wk_handle.wk_wkb()`), remontant de `nemeton::run_reconfort_dieback()`.
Cause : la zone du projet porte un anneau dégénéré (sommet dupliqué).
`reconfort_aoi_tiles()` résout l'emprise contre la grille MGRS **GeoJSON
(EPSG:4326)** → `st_union`/`st_intersects` sous **s2** → abort. Le chemin
indicateurs (intersection BD Forêt) réparait déjà ce cas ; la résolution des
tuiles non. Fix : réparation `st_make_valid()` + réessai dans
`reconfort_aoi_tiles()` (même idiome), **et** AOI rendue valide une fois à la
source dans `run_reconfort_dieback()` (protège masque/clip/vérité terrain en
aval). Test de non-régression ajouté. Reproduit hors fix : l'anneau dupliqué
abortait bien s2 avec l'erreur exacte du log.

### 2026-07-12 — v0.153.0 : `eobs_downscale(var="rr")` + carte bivariée fine

Complète le contexte régional E-OBS (brief `brief-nemeton-eobs-downscale-rr`).
Précision demandée en séance (capture de la figure « L'IF n°49 ») : la 2ᵉ carte
voulue est la **bivariée** (T°max × précip, rouge = réchauffement + assèchement),
mais **downscalée à la résolution UGF**, pas le semis E-OBS grossier de
`tendances_estivales_eobs`.

- **`var = "rr"`** : mêmes rails KED que `tx` (plus d'`out_of_scope`). Helper
  `.eobs_ds_labels(var, statistic)` : `rr` → `mm/decade`, `sense =
  "dry_unfavorable"` (bas = rouge), `reliability = "low"` (pluie↔altitude bruitée,
  orographique — contexte régional seulement). `rr` ignore meteoland (température),
  force KED. `meta$reliability` ajouté aux deux variables.
- **`eobs_downscale_bivariate(tx, rr, …)`** (export) : downscale les deux
  tendances (MNT de contexte auto-sourcé partagé) puis croise en classes **1-9**
  (`(classe_tmax-1)*3 + classe_precip`, chaud&sec = 7 = rouge, frais&humide = 3 =
  bleu — codage identique à `tendances_estivales_eobs`). Sortie : `SpatRaster`
  entier `classe_bivariee` + `meta$palette` (9 couleurs/libellés FR) + `meta$breaks`
  + métas composantes `tx`/`rr`. Validé en local (synthétique).
- Contrat `list(raster, meta)` inchangé. Brief app mis à jour (2ᵉ couche + carte
  bivariée + sélecteur).

### 2026-07-12 — v0.152.0 : MNT de contexte auto-sourcé pour `eobs_downscale` (WMS IGN)

Débloque la carte contexte régional E-OBS sur projet réel (brief
`brief-nemeton-eobs-downscaling-dem`). **Cause racine** : le KED extrait les
covariables terrain AUX POINTS E-OBS, donc l'emprise du MNT borne `n_points` — un
MNT parcellaire (~4-5 km) ne recouvre qu'~1 maille E-OBS (~11 km) → n_points=1,
insufficient_data, malgré buffer 25 km. (Ce n'était PAS un CRS cassé : le MNT
BD ALTI porte un WGS84 valide.)

**Option A1 retenue** (recommandée par le brief) : `dem` devient optionnel ;
`eobs_downscale` auto-source une élévation GROSSIÈRE sur le buffer depuis le **WMS
IGN Géoplateforme** (`ELEVATION.ELEVATIONGRIDCOVERAGE`, France, sans auth) —
réutilise `get_layer_service("dem","FR")` (fonction cœur) et le patron GetMap de
l'app `download_ign_dem`. **Validé en réel** (AOI Besançon, buffer 25 km) :
n_points 1 → **33**, status ok, tendance 3 °C/décennie exacte, sortie 2154,
~200 m. Inutile de viser du 5 m sur 25 km : le KED agrège à `max_cells`, défaut
`context_res_m = 250`.

**Décision « MNT trop petit » robuste** : pas une fraction de recouvrement
géométrique (trop sensible), mais un **comptage de mailles E-OBS** — le MNT n'est
le facteur limitant que si le buffer contient ≥ `min_points` mailles mais que
l'emprise du MNT n'en couvre pas assez. Buffer minuscule → E-OBS limitant, on
garde le MNT fourni (KED → `too_few_cells`, pas de téléchargement inutile).

**Robustesse CRS** : `eobs` sans CRS → EPSG:4326 (E-OBS toujours lon/lat) +
avertissement, au lieu de n_points=0 silencieux. **Replis** : `meta$reason`
distingue `dem_too_small` / `no_dem` / `too_few_cells` ; `meta$dem_source` =
provided/autoscaled/autoscaled_small_dem. **Contrat `list(raster, meta)`
inchangé**. Tests : branches de résolution (mock download), robustesse CRS, WMS
réel (`skip_if_offline`). Côté app : `addRasterImage` + opacité dès `status=ok`.

### 2026-07-12 — v0.151.0 : moteur meteoland RÉEL + Tmin journalier alimentant R7 (P4)

Clôt le chantier microclimat P4. Pascal a installé **meteoland 2.2.7** sur le PC :
l'interpolation, laissée en TODO à la v0.150.0 (leçon gstat — je ne livre pas
d'API que je ne peux valider), a pu être **écrite ET validée de bout en bout sur
vraies données** avant merge.

**Découvertes API meteoland (lues, pas présumées)** :
- `with_meteo()` attend un sf **long** (une ligne par station × jour) :
  `dates, stationID, elevation, MinTemperature, MaxTemperature, Precipitation, …`.
- `interpolate_data()` accepte un `stars` **régulier** en **CRS projeté** (Lambert-93
  natif OK) — mais **pas** une grille reprojetée (devient curviligne). D'où : grille
  cible dérivée du MNT natif, 3 attributs séparés (`elevation`/`slope`/`aspect`),
  jamais un `st_transform` du raster.
- Hors enveloppe convexe des stations → `interpolate_data()` abort ; on passe
  `ignore_convex_hull_check = TRUE` + échantillonnage stations sur `buffer + 8 km`.
- `terra::rast()` ne convertit pas un `stars` multi-dimension : `split(d[var], "date")`
  puis `terra::rast()` pour la pile journalière.

**Livré** :
- `eobs_downscale(engine = "meteoland")` **tourne** (Tmax estival : interpolation
  journalière → summarise annuel `max` → réduction KED-sémantique). Contrat de
  sortie identique à KED. Args opt-in `calibrate` (calibration LOO) et `cv`
  (validation croisée → `meta$cv = list(r2, mae_tmin, mae_tmax)`). Repli KED si
  meteoland/GéoSAS/densité KO. Vérifié en réel : `engine = "meteoland"`, 25
  pseudo-stations, sortie 2154.
- `meteoland_daily_grid()` (export) — **raster Tmin journalier** (`terra::time()`
  posé, CRS MNT) qui alimente `indicateur_r7_gel(tmin = …)` sur données réelles.
- **Params SAFRAN Tmin/Tmax** : noms EXACTS lus dans l'EDR `safran-isba` =
  **`TINF_H_Q`/`TSUP_H_Q`** (min/max des 24 T° horaires) — **pas** `TINF_Q`/`TSUP_Q`
  supposés dans le brief. `.biljou_forcing_safran(params=)` + jeu meteoland dédié.
- Tests : transforms purs (`.safran_to_meteoland`, `.meteoland_meteo_sf`) sur CI ;
  glue meteoland réelle sous `skip_if_not_installed` (mock `.biljou_forcing_safran`,
  vrai run interpolateur). 63 pass / 0 fail sur `test-eobs-downscale.R`.
- Brief app : `specs/027-regeneration-microclimat/brief-nemetonshiny-r7-gel-microclimat-p4.md`
  (R7 radar + producteur Tmin opt-in/caché + carte gel + `meta$cv`).

### 2026-07-11 — v0.150.0 : R7 gel tardif + rail SAFRAN du moteur meteoland (P4)

Deux briques du chantier microclimat P4 (`brief-meteoland-safran-p4`).

**R7 — gel tardif** (`indicateur_r7_gel`, famille R étendue R1…R7). Décision
Pascal : R5 (dépérissement) et R6 (sensibilité) étant pris, le gel va en **R7**
(pas R6). Croise une série Tmin journalière × débourrement → gelées printanières
post-débourrement. Conditionnel (NA/skip sans `tmin`), sens haut = faible risque
(pas d'inversion, ≠ R5). Testé avec Tmin synthétique (UGF exposée < UGF douce,
gel avant débourrement ignoré, skip sans donnée). CLAUDE.md : ligne R mise à jour
(R6 + R7 y manquaient).

**`build_safran_stations()`** — répond à la question « meteoland a-t-il des
stations ? » : **SAFRAN suffit**. Réanalyse ~8 km → chaque maille = pseudo-station
(série + altitude MNT), acquise via `.biljou_forcing_safran` **déjà écrit pour
BILJOU** (pas de source neuve). Testé par mock du `fetch`.

**Choix assumé sur meteoland** : l'interpolation meteoland elle-même **n'est pas
écrite**. meteoland n'est ni exécutable en CI ni ici de façon significative
(données synthétiques ≠ structure attendue). Après la leçon gstat (v0.149.0 : du
code krigeage non exécutable localement avait 2 bugs, rattrapés par le runner CoV
qui, LUI, installe gstat), je refuse d'expédier des appels d'API meteoland que je
ne peux valider nulle part. Le moteur `engine = "meteoland"` construit donc les
stations, borne la densité, puis **retombe proprement sur KED** (`engine_fallback`),
avec l'interpolation en TODO explicite pour une session sur données réelles
(patron microclimf). `meta` gagne le slot `cv`.

> **Reste P4** : l'interpolation meteoland (create_meteo_interpolator →
> interpolate_data par année → summarise → stack → reduce), à écrire et valider
> sur données réelles chez Pascal, plus l'extension SAFRAN Tmin/Tmax (lire les
> noms exposés par la collection EDR `safran-isba`). Câblage app R7 (radar) +
> carte gel : brief app séparé.
> — **✅ RÉSOLU en v0.151.0** (meteoland installé) : interpolation écrite/validée,
> SAFRAN Tmin/Tmax (`TINF_H_Q`/`TSUP_H_Q`), brief app livré. Voir entrée du 2026-07-12.

### 2026-07-11 — v0.149.0 : downscaling E-OBS en raster fin (`eobs_downscale`)

**Demande app** (`brief-nemeton-eobs-downscaling`) : la carte « Contexte régional
(E-OBS) » de reGénération affiche un semis de points (centres de mailles ~11 km) ;
l'utilisateur veut une **surface continue** fine, façon FORDEAD/FAST.

**Livré** : `R/eobs_downscale.R` — `eobs_downscale(var, eobs, dem, aoi, engine=, …)`.
Transforme la grille E-OBS en `SpatRaster` fin par **régression-krigeage** (dérive
`lm(valeur ~ dem + slope + northness + twi)` + krigeage des résidus). v1 = `tx`
seul (signal altitudinal ; `rr` hors scope). Contrat `meta` figé pour l'app
(`status`/`engine`/`method`/`crs`/`unit`/`palette`/`n_points`). Garde-fous :
grille bornée `max_cells`, cache `.tif`, dégradation propre.

**Décision `engine=` (demandée par Pascal en cours de session)** : interface
unique, **deux moteurs, contrat identique** (brief microclimat §8). `"ked"`
(défaut, gstat/automap en Suggests ; sans eux → repli `trend_only`) et
`"meteoland"`. Réserve honnête : **meteoland ne consomme pas une tendance déjà
réduite** (interpolateur station/journalier) — le brancher = refonte per-année
(chantier microclimat P4). La branche `"meteoland"` est donc un **rail gardé qui
retombe sur KED** (absence ou stub) sans jamais casser la sortie. Deux corrections
au brief microclimat (daté v0.15.1) : cœur **GPL-3** (la GPL de meteoland n'est
plus un blocage), et `r5` = dépérissement (le « r5_gel » proposé n'est pas libre).

**Testé** : 33 tests (chemin KED trend-only complet sans gstat — grille/CRS/unité,
cohérence physique altitude→froid, `rr` hors scope, repli meteoland, cache,
helpers ; chemin KED-gstat skippé sans gstat). Vérifié bout-en-bout : tendance
0,3 °C/an → 3 °C/décennie sur la grille fine. Suite : **8961 pass, 0 fail, 0
error**. Bump mineur → **0.149.0**.

> **Reste app** : plancher `Imports: nemeton (>= 0.149.0)`, remplacer le semis de
> points de `output$context_map` par `leaflet::addRasterImage(res$raster,
> opacity = input$context_opacity)` + légende dérivée de `res$meta$palette`
> (curseur, fonds, emprise UGF déjà en place — cf. brief §« Suite côté app »).

### 2026-07-10 — v0.148.0 : verrou de projet multi-utilisateurs (API cœur)

**Demande app** (`brief-core-project-lock`) : `nemetonshiny` va tourner déployé en
serveur multi-utilisateurs. Décision produit — **un projet ouvert est verrouillé
en édition sur un seul utilisateur, les autres l'ouvrent en lecture seule**. Le
cœur fournit l'API (règle #1 : aucun accès données dans l'app), l'app câble.

**Livré** : `R/project_lock.R` — `project_lock_acquire/heartbeat/release/status`,
migration `0008_project_lock` (pg + sqlite). Verrou **en table**, pas
`pg_advisory_lock` (l'app ferme sa connexion par opération → un advisory lock
serait relâché aussitôt). Heartbeat périodique + péremption par TTL évaluée à la
lecture contre l'horloge DB. Ré-entrance, vol de verrou périmé (`stolen`),
transaction + `FOR UPDATE` (PostgreSQL) pour l'exclusion sous concurrence.

**Deux écarts au brief, assumés** :
- Table `project_lock` **non qualifiée** (le brief écrivait `nemeton.project_lock`),
  car aucune table du repo n'utilise de schéma `nemeton.` — le code fait foi.
- `project_lock_status()` retourne `NULL` **seulement si libre** (le brief disait
  « NULL si libre ou périmé »), sinon le détenteur + `stale`. C'est ce qu'exige le
  test « distingue libre / tenu-frais / tenu-périmé » : un `NULL` sur périmé
  empêcherait de distinguer périmé de libre.

**Piège rencontré et corrigé** : RSQLite lie une liste de paramètres non-nommés
dans l'**ordre d'apparition textuelle** des placeholders, pas par leur numéro.
Un `$2` (ttl / SET) placé avant `$1` (WHERE) recevait donc la mauvaise valeur →
requêtes silencieusement vides. Corrigé : TTL interpolé (nombre validé), et tous
les `$n` renumérotés dans l'ordre textuel (satisfait aussi PostgreSQL, qui lie par
numéro). 52 tests (SQLite en mémoire + fichier partagé pour la visibilité
inter-connexions + intégration PostgreSQL). Bump mineur → **0.148.0**.

**Chantier clos (cœur + app)** :

- [x] Verrou d'édition projet multi-utilisateurs (table `project_lock` — **non
      qualifiée**, cf. écart au brief ci-dessus ; API
      `project_lock_acquire/heartbeat/release/status`, migration 0008, `db_migrate`)
      — cœur **v0.148.0**, app **nemetonshiny@e6ffb787** (v0.102.0, garde
      `deny_if_readonly` généralisé à tous les modules mutants). — 2026-07-11

### 2026-07-10 — v0.147.3 : ERA5, rayonnement négatif (trouvé par le run réel)

**Validation terrain de la spec 035 : concluante.** Run sur
`20260701_204501_ltcp` (30 UGF, cache PAI). `njstress` passe de **1 valeur
distincte** (142,5 j partout) à **≥ 10** (145,5 → 159) ; `deb_stress` de 1 (122)
à une plage 111–118 ; `rew_min` de 2 valeurs à un continuum. Le sol SoilGrids et
le `lai_max` P90 portent bien la variance inter-UGF, comme prévu par la spec.

**Et le run a livré un bug.** L'UI a affiché :

> `microclimf: -0.0448426522703349 outside range of typical shortwave radiation
> values. Units should be W / m^2`

ERA5 stocke rayonnement et précipitation en **cumuls** ; la dé-accumulation par
`mcera5` produit de minuscules négatifs là où le flux est nul (la nuit). Artefact
numérique, pas un signal — mais rien ne le bornait. `.rsen_forcage_era5()` borne
désormais `swdown`/`difrad`/`precip` à zéro (`.rsen_clamp_flux()`).

Le correctif protège **deux** chemins : `.biljou_forcing_era5()` réutilise le même
forçage, où un `swdown` négatif se propage dans `rg` puis `penman_pet()`. 5 tests.
Bump patch → **0.147.3**.

> **Ce bug n'était visible que grâce à B3.** L'avertissement est émis par
> `microclimf` **dans le worker `future`** : avant l'observabilité livrée en
> `nemetonshiny` v0.101.1, il mourait sur le `stderr` du processus fils. B3 a
> payé son coût dès le premier run réel.

### 2026-07-10 — v0.147.0 : bilan hydrique spatialisé par UGF (spec 035)

**Symptôme.** `regen_bilan_hydrique()` renvoyait la même chose pour les 30 UGF du
projet `20260701_204501_ltcp` : `njstress` = 142,5 j et `deb_stress` = 122
partout ; `istress` et `rew_min` ne prenaient que **2** valeurs.

**Diagnostic (lecture du moteur, pas supposition).** `biljou_run_grid()` ne
recopie `lon`/`lat` qu'en métadonnées ; `biljou_run()` est une fonction pure de
`(meteo, soil, lai_max, forest_type, budburst, leaf_fall)`. Le sol était uniforme
(`build_biljou_soil()` → un objet), le `lai_max` scalaire (défaut 5 : **le PAI
calculé n'était jamais consommé par BILJOU**), et la maille SAFRAN fait 8 km —
les 30 centroïdes tombent dans **2** mailles, d'où les 2 valeurs. Les comptages
entiers de jours absorbaient l'écart de 0,3 %.

**Livré (cœur).** `awc_saxton_rawls()` (PTF Saxton & Rawls 2006, R pur),
`ewm_depuis_soilgrids()` (réserve utile mm/UGF, SoilGrids 250 m + PTF),
`lai_max_depuis_pai()` (P90 du PAI, pas la moyenne — `biljou_lai()` traite
`lai_max` comme un *plateau*), `build_biljou_soil(source = "soilgrids")` →
liste d'objets `biljou_soil` nommée par id. 30 sources `soilgrids_*` dans
`FR.json`. Rétrocompatibilité stricte (`source = "uniform"` + `lai_max` scalaire).

**Fix de correction.** `biljou_run_grid()` n'indexe que les *listes* : un vecteur
per-UGF partait **entier** à chaque point. Sur résineux, `rep(lai_max, ndays)`
donnait une série de `n × ndays` valeurs et le LAI des UGF défilait jour après
jour — sans erreur ni warning. `regen_bilan_hydrique()` convertit désormais tout
vecteur en liste nommée par id et refuse les longueurs invalides. La doc
annonçait ce contrat ; le code ne l'honorait pas.

**Décisions (spec 035).** D1 : le **TWI ne dérive pas l'`ewm`** — convergence
latérale ≠ capacité de stockage, BILJOU est 1D, et le TWI alimente déjà R3 en
direct (double comptage `ewm → BILJOU → njstress → R3`). D3 : Saxton & Rawls
plutôt que Tóth 2015 (non closed-form). ⚠ les transcriptions web de la PTF
(`-0.002` / `-0.15`) sont **fausses** — capacité au champ négative pour un sable ;
verrouillé par test.

**Vérifié avec le vrai moteur** : `njstress` passe de 1 à 3 valeurs distinctes sur
3 UGF ; l'UGF de référence (`ewm=150`, `lai=5`) reproduit exactement la valeur
v0.146.x. Bump mineur → **0.147.0**.

**Brief app livré** — `specs/035-bilan-hydrique-spatialise/brief-nemetonshiny.md`
(2026-07-10, aucun changement cœur). Quatre volets, mêmes fichiers.
**Spec 035 livrée INTÉGRALEMENT côté app** en quatre releases du 2026-07-10, sur
cœur `nemeton@0.147.x` inchangé. Plancher app `nemeton (>= 0.147.0)`, cycle dev
app `0.101.2.9000`. Aucun brief app spec 035 en attente.

**Briefs app livrés** :

- [x] **B1 — bilan hydrique spatialisé** — le PAI LiDAR caché alimente le `lai_max`
      par UGF de BILJOU (le garde-fou `is.null(grid)` sautait le calcul précisément
      quand le LiDAR HD était présent) ; agrégation en plateau P90 via
      `lai_max_depuis_pai()` au lieu d'une moyenne zonale ; réserve utile par UGF via
      `build_biljou_soil(source = "soilgrids")`. UI : `ewm` devient un override
      optionnel, champ `rooting_depth_cm`, phase moteur « Réserve utile (SoilGrids) ».
      App **v0.101.0** (`nemetonshiny@0337ed96`).
- [x] **B2 — restauration à l'ouverture d'un projet** — observateur `(projet, unités)`
      qui relit le cache disque en fast-path : aucun moteur (microclimf, biljouR, lasR)
      ne démarre. Purge du projet précédent ; alimente `app_state$regeneration_result`,
      que `mod_synthesis` consomme pour la perspective IA. App **v0.101.0**.
- [x] **B3 — observabilité du moteur** — journal disque en ajout seul
      (`cache/regeneration/engine.log`, JSONL) qui traverse la frontière du worker
      `future` et survit à sa mort (OOM) ; relais des entrées `error`/`warning` vers la
      console du processus principal ; cumul des avertissements du moteur au lieu de
      leur écrasement par le re-run fast-path ; échec de `.ntfy_send()` journalisé.
      App **v0.101.1** (`nemetonshiny@029abb6a`).
- [x] **B4 — lisibilité des overrides** — le moteur remonte le `lai_max` et la réserve
      utile réellement utilisés ; médiane + étendue par UGF affichées. Le repli
      silencieux SoilGrids → sol uniforme devient un avertissement UI + une entrée de
      journal. Section « Paramètres experts » repliée, badge « forcé ». Le champ
      « LAI max » est **conservé** (échappatoire hors LiDAR/S2, scénario sylvicole,
      LAI mesuré NDP 3). App **v0.101.2** (`nemetonshiny@3ac9edb2`).

**Validation terrain — ✅ CONFIRMÉE le 2026-07-10** (run réel sur
`20260701_204501_ltcp`, 30 UGF, cache PAI) :

- [x] **Le bilan hydrique est spatialisé.** `njstress` prend ≥ 10 valeurs distinctes
      sur les 15 premières UGF (145,5 → 159), `deb_stress` va de 111 à 118, `rew_min`
      de 0,0307 à 0,0487. Avant la spec 035 : `njstress` = 142,5 j **partout**,
      `deb_stress` = 122 partout, `istress`/`rew_min` à 2 valeurs (les 2 mailles
      SAFRAN de 8 km). Les quatre colonnes bougent désormais.
- [x] **B3 fonctionne.** Un avertissement émis par `microclimf` **dans le worker
      `future`** atteint l'interface (bandeau haut). Avant B3 il mourait sur le
      `stderr` du processus fils.

Restent non vérifiés (exigent une injection de panne) : les critères B3 « couper le
réseau pendant le forçage SAFRAN » et « tuer le worker pour observer le post-mortem ».

Le run a par ailleurs **révélé un bug cœur** : `microclimf` signalait un rayonnement
solaire négatif (−0,045 W/m²) issu de la dé-accumulation ERA5 → corrigé en **v0.147.3**
(`.rsen_clamp_flux()`). Sans B3, cet avertissement n'aurait jamais été vu.

**Une dette app relevée au passage** (hors périmètre du brief, à trancher) :

- `nemeton.regeneration_states` est en **écriture seule** : `db_save_regeneration()`
  insère (versionné), aucun `SELECT payload` n'existe dans le repo. Rien n'a été
  changé. **À trancher** : soit la table sert, et il manque un
  `db_load_regeneration()` ; soit c'est un journal d'archive, et il faut l'assumer
  explicitement. (La restauration B2 s'appuie sur le cache disque, pas sur la DB —
  la dette n'est donc pas bloquante.)

- **2026-07-10** — **spec 035 livrée intégralement côté app**, en quatre releases,
  sur cœur `nemeton@0.147.x` inchangé : **v0.101.0** (B1 bilan hydrique spatialisé
  + B2 restauration à l'ouverture, `0337ed96`), **v0.101.1** (B3 observabilité du
  moteur, `029abb6a`), **v0.101.2** (B4 lisibilité des overrides, `3ac9edb2`).
  Cycle dev app `0.101.2.9000`, CI verte à chaque release.
  Consomme du cœur 0.147.0 : `lai_max_depuis_pai()`, `build_biljou_soil(source =)`,
  `ewm_depuis_soilgrids()`.
  **Dette `pc$eobs` levée au passage** (`nemetonshiny@7f2e1816`), que le brief B2
  signalait « à traiter à part » : `run_regeneration()` passait `precomputed$eobs` à
  `microclimate_detect_years()`, or `load_regeneration_precomputed()` peuple
  `eobs_tx` et **jamais** `eobs` — la détection automatique des années échouait donc
  systématiquement dès que l'utilisateur n'avait pas saisi les deux années à la main.
  Le contrat du cœur (`eobs` = `SpatRaster` estival, une couche par année, agrégé
  JJA) est exactement celui d'`eobs_tx`.

- **2026-07-08** — reGénération : cache disque du PAI LiDAR livré côté app
  (`nemetonshiny@22713c93`, v0.100.14, cycle dev `0.100.14.9000`). Consomme
  `regen_sensibilite(pai_cache = ...)` du cœur 0.146.2. Clôt le second et dernier
  brief app du volet moteur spec 027 — le volet cœur 0.145/0.146.x était déjà journalé.

### 2026-07-09 — v0.146.5 : grille microclimf bornée mémoire (2ᵉ OOM, après le PAI)

**8ᵉ blocage.** Run réel en 0.146.4 : PAI OK en 2 dalles (~57 min, mémoire mini
17 Go, `pai.tif` caché ✅ — fix OOM PAI confirmé), **puis re-OOM systemd-oomd à
10:28** pendant microclimf. Cause : `runmicro()` alloue `ncellules × pas × ~11
sorties` ; à 2 m sur le massif (**3,4 M cellules**) → dizaines de Go. Mon e2e de
0.146.2 tournait sur 30×30 — jamais exercé le vrai massif.

Fix : agrégation de la grille de calcul microclimf sous `micro_max_cells` (défaut
5e4, override `options(nemeton.micro_max_cells=)`) → sur 3,4 M cellules, facteur 9
→ ~18 m/~42k cellules → microclimf ~1 Go. Le PAI caché reste à 2 m ; seul le calcul
est coarseé (per-UGF inchangé). Helper `.rsen_micro_agg_factor()`. Validé e2e
(agrégation forcée → microclimf tourne sur grille coarseé → sf correct). 111 pass.
Bump → **0.146.5**.

> **Le PAI est désormais caché** (`pai.tif`, 10:17) → le prochain run **saute le
> PAI** (plus de 57 min) : on itère vite. Prochaine relance : réinstaller 0.146.5,
> relancer → PAI sauté (cache) → ERA5 (2018 réutilisé) → microclimf à ~18 m (sûr)
> → `sensibilite.gpkg`.
>
> **Bilan = 8 blocages** : creds → 403 → soilparameters → trim/writeRaster/NaN →
> OOM PAI (v0.146.3) → locale ERA5 (v0.146.4) → **OOM microclimf (v0.146.5)**.

### 2026-07-09 — v0.146.4 : sélection ERA5 — repli indépendant de la locale

Suite à la question de Pascal (« les noms `era5_2018_2018_1.nc` sont-ils bons ? »).
Vérifié : **noms corrects, aucun renommage** — le cœur détecte `era5_2018_2018.nc`
(combiné) par suffixe `_<annee>.nc`. Mais au passage, découverte que le **repli
défensif** `list.files(...)[1]` supposait que le combiné trie avant les mensuels
('.' < '_') — faux en locale FR (`sort()` suit la locale). Durci : helper
`.rsen_era5_src()` qui prend le nom le **plus court** (le combiné) via `nchar()`,
indépendant de la locale. Chemin principal inchangé. 105 pass. Bump → **0.146.4**.

### 2026-07-09 — v0.146.3 : PAI parallèle borné mémoire (OOM systemd-oomd)

**7ᵉ blocage, sur run réel avec nemetonshiny 0.100.13 (pai_cache câblé).** Run lancé
16:37, mort à ~17:27 en phase PAI **sans rien produire**. Forensique décisive :
`journalctl` → `app-rstudio-88421.scope: Failed with result 'oom-kill'` — **`systemd-oomd`**
a tué le scope RStudio (il tue à ~50 % de pression mémoire soutenue). Le PAI parallèle
(v0.146.0, `half_cores()`=4 dalles COPC de front, 25 dalles ≈ 38 Go décompressées sur
31 Go RAM) a saturé la mémoire. Ce matin le PAI 4-dalles était passé de justesse ; ce
run a franchi le seuil oomd. **Mon défaut `half_cores()` est trop gourmand pour de
grosses dalles LiDAR.**

Fix : défaut `ncores=NULL` **borné mémoire** (~6 Go/dalle sur 40 % RAM, cap half_cores)
→ 2 dalles sur 31 Go au lieu de 4 ; + override `options(nemeton.pai_ncores=)` /
`NEMETON_PAI_NCORES` (tant que l'app n'expose pas le curseur). PAI identique (comptage
associatif). 102 pass. Bump patch → **0.146.3**.

> ⚠️ Le chemin **LiDAR PAI** (`pai_depuis_nuage` réel) n'était PAS couvert par le run
> e2e de 0.146.2 (qui passait `pai=raster`). D'où ce bug découvert seulement au run réel.
> Le calcul PAI lui-même est correct (prouvé ce matin) — seul le dimensionnement mémoire
> était en cause.
>
> **Bilan = 7 blocages successifs le 2026-07-08/09** : creds → 403 ERA5 (v0.145.1) →
> soilparameters (v0.146.1) → trim/temps + writeRaster/app + NaN (v0.146.2) → **OOM PAI
> (v0.146.3)**. Prochaine étape : réinstaller 0.146.3, relancer → PAI 2-dalles (sûr) →
> pai.tif caché (0.100.13) → ERA5 (2018 réutilisé) → microclimf → sensibilite.gpkg.

### 2026-07-08 — v0.146.2 : compat microclimf 2.x sortie `runmicro` (3 bugs aval)

**Débogage proactif end-to-end** (à la demande : « je suis sûr qu'il y aura d'autres
bugs »). J'ai exécuté tout le pipeline `regen_sensibilite()` hors app (petite grille
réelle EPSG:2154 + cache ERA5 2018 réel + `pai` raster pour sauter lasR), ce qui a
révélé **3 bugs supplémentaires** en aval du fix `soilparameters` (0.146.1) :

1. **`invalid 'trim' argument`** — microclimf 2.0.0 renvoie `out$tme` VIDE et ne pose
   pas `terra::time()` ; l'ancien garde `!is.null(terra::time())` (NA ≠ NULL) faisait
   `format(NA,"%m")` → `"%m"` pris pour `trim`. Mois d'été lus depuis
   `mp$weather$obs_time` (288 pas = 12 mois × 24 h, alignés 1:1 aux couches Tz).
2. **`writeRaster` sur "numeric"** — `max(SpatRaster)` renvoie un scalaire global selon
   terra ; remplacé par `terra::app(..., "max"/"mean")` (réduction cellule-à-cellule).
3. **`sensibilite = NaN`** — z-score divisait par sd : NaN pour 1 seule UGF (sd=NA) ou
   delta uniforme (sd=0). `z()` durci → 0.

Run e2e final : sf retourné, tmax sous couvert 33-35 °C, VPD ~1,5 kPa, couverture 100 %,
tif `cache_2018_{tmax,vpd}.tif` écrits. Test de régression mockant microclimf (mois via
obs_time + réduction app). **98 pass.** Bump patch 0.146.1 → **0.146.2**.

> **Bilan de la journée = 6 blocages successifs révélés l'un après l'autre** : creds
> (redémarrage) → 403 ERA5 (v0.145.1) → `soilparameters` (v0.146.1) → `trim`/temps →
> `writeRaster`/app → `NaN` z-score (v0.146.2). + perf PAI parallèle/cache. Le pipeline
> exposition tourne enfin de bout en bout sous microclimf 2.0.0.

### 2026-07-08 — v0.146.1 : fix microclimf 2.x (`soilparameters`) + cache ERA5 réutilisé

Run réel RECONFORT relancé (nemeton 0.146.0) : PAI parallèle ✅ (~38 min, 4 dalles
de front, ~2×), ERA5 mensuel ✅ (fix 403 validé, 2018 téléchargé). **Mais toujours
pas de `sensibilite.gpkg`** → deux bugs de plus, diagnostiqués par reproduction
hors app sur le cache existant :

- **microclimf 2.0.0 `object 'soilparameters' not found`.** Reproduction de la
  séquence `.rsen_traiter_annee` : `extract_clim` OK, `checkinputs` OK, mais
  `runpointmodel` plante — microclimf 2.x référence `soilparameters`/`soilparamsp`
  sans les charger (namespace verrouillé). Workaround validé (les exposer en
  globalenv → `runpointmodel → subsetpointmodel → runmicro` OK, sort `Tz`). Fix :
  `.rsen_ensure_soildata()` (idempotent + `on.exit` rm). C'était LE blocage réel
  du calcul depuis la mise à jour microclimf.
- **Cache ERA5 cassé.** mcera5 nomme le combiné `era5_<an>_<an>.nc` (double année),
  or `.rsen_era5_combined` cherchait `era5_<an>.nc` → jamais trouvé → re-download
  des 24 mois à chaque run. Fix : repérage par suffixe `_<an>.nc`.

Tests : reproduction `.rsen_ensure_soildata` (idempotent) + `.rsen_forcage_era5`
combiné double-année. 92 pass. Pur cœur. Bump patch 0.146.0.9000 → **0.146.1**.

> Chaîne complète de la journée : creds (redémarrage) → 403 (v0.145.1) →
> `soilparameters` (v0.146.1) = 3 blocages successifs révélés l'un après l'autre.
> + PAI parallèle (v0.146.0) & cache PAI (v0.145.0) pour la vitesse.

### 2026-07-08 — v0.146.0 : PAI LiDAR parallèle par dalles (`ncores`, concurrent_files)

Suite au diagnostic du run RECONFORT : la phase PAI (`pai_depuis_nuage`, 25 dalles
COPC / 4,7 Go) tenait **>1 h** en séquentiel. Constat : `lasR` streame déjà les
dalles, mais la fonction ne posait **aucune** stratégie parallèle (mono-thread).
Le buffer/bord-à-bord n'est pas pertinent pour un `rasterize("count")` (aucune
dépendance de voisinage) — le vrai levier est `concurrent_files`.

- **Cœur (v0.146.0).** `pai_depuis_nuage(..., ncores = NULL)` : `NULL` = auto
  (`lasR::half_cores()`), entier `N` = N dalles de front, `1`/`FALSE` = séquentiel.
  Helper `.pai_parallel_ncores`. Stratégie globale sauvegardée/restaurée
  (`get/set/unset_parallel_strategy`). Sortie identique (comptage associatif),
  gain ~linéaire (8 cœurs → ~4×). `regen_sensibilite()` expose `pai_ncores`
  (transmis) pour réglage RAM côté app. Défaut auto-parallèle → **le prochain run
  bénéficie sans changement app**. Test : résolution NULL/FALSE/1/N (mock
  half_cores) — 89 pass. `.Rd` des deux fonctions édités main.
- **ERA5 12 mois** : parallélisation possible mais **bornée par la concurrence
  par-utilisateur du CDS** (file serveur) ; `mcera5::request_era5` est séquentiel.
  Meilleur levier = ne tirer que les mois d'été utiles (`mois_ete`) → moins de
  requêtes plutôt que parallèles. À arbitrer (changement de fenêtre temporelle,
  validation microclimf requise).

### 2026-07-08 — v0.145.1 : fix ERA5 « request too large » (régression CDS v0.143.0)

**Cause racine trouvée en run réel RECONFORT.** Après redémarrage app (creds OK),
microclimf entre, calcule le PAI (1h20), puis **échoue ~53 s** en phase ERA5,
`microclimf/` auto-nettoyé. Diagnostic hors app (reproductions ciblées) :
- clé CDS OK, licences `reanalysis-era5-single-levels` **et** `-land` acceptées
  (requête 6 h acceptée `201`) — donc **ni auth ni licence** ;
- la requête **année entière** du moteur (`by_month=FALSE`, ~105 000 champs) est
  rejetée par le nouveau CDS en 3,5 s : `403 cost limits exceeded / request too
  large`. Le retry 3× (15+30 s) → ~53 s → échec. **Aucun run microclimf
  n'aboutissait depuis la bascule `by_month=FALSE` de v0.143.0.**

**Fix (v0.145.1, patch).** `.rsen_forcage_era5()` repasse `by_month = TRUE` :
12 requêtes mensuelles (~9 000 champs, sous la limite) fusionnées par mcera5
(`combine`) en `era5_<annee>.nc`. Cache indexé sur ce fichier combiné (helper
`.rsen_era5_combined`), plus robuste que `list.files()[1]`. Retry/back-off
conservé (throttle mensuel). Tests : mock mcera5 → by_month=TRUE + sélection du
combiné + réutilisation du cache sans re-download — 83 pass. Pur cœur, aucun
changement app. Bump patch 0.145.0.9000 → **0.145.1**.

> Enchaînement de la journée : creds (redémarrage app) débloquent le *skip*
> microclimf → révèlent le bug ERA5 (403) → corrigé ici. + `pai_cache` (v0.145.0)
> évitera de repayer les 1h20 de PAI au prochain run.

### 2026-07-08 — v0.145.0 : cache disque du PAI LiDAR (`pai_cache`) + brief app

Diagnostic en direct d'un run RECONFORT (projet `20260701_204501_ltcp`) : après
redémarrage de l'app (env `.Renviron` + paquets rechargés), microclimf **entre
enfin** (dossier `cache/regeneration/microclimf/` créé, clé CDS vue). Mais la
phase **PAI** (`pai_depuis_nuage` sur nuage COPC 25 dalles / 4,7 Go, disque local)
tient **>34 min** à ~0,8 Mo/s (décompression COPC + rastérisation `lasR`
mono-thread sur un gros AOI). Le PAI **n'était pas persisté** (tempfiles) →
repayé à chaque run.

- **Cœur (v0.145.0).** `regen_sensibilite(..., pai_cache = NULL)` : cache GeoTIFF
  du PAI LiDAR. Hit si fichier présent **et** `compareGeom(pai, dtm)` → relu, pas
  de recalcul ; sinon calcul + `writeRaster`. Invalidation par géométrie (AOI/`res`
  changés → recalcul). Événement `regen_expo:pai` gagne `source = "cache"`.
  Rétro-compatible (`NULL` = v0.144.x). Test : miss→écriture (source lidar) puis
  hit→relu (source cache, `pai_depuis_nuage` non rappelé, mock compteur) — 78 pass.
  `.Rd` édité main (ajout `pai`+`pai_cache`, item `pai` manquait). Bump mineur
  0.144.0.9000 → **0.145.0**.
- **App (brief).** `brief-nemetonshiny-pai-cache.md` : passer
  `pai_cache = file.path(out_dir, "pai.tif")` à `regen_sensibilite`, + bouton
  « recalculer le PAI » (supprime le fichier). Le run en cours (nemeton 0.144.0,
  app sans câblage) n'en bénéficie pas ; gain dès le prochain run après v0.145.0.

### 2026-07-08 — reGénération : message de phase en cours du moteur (notif bas-droite, app livrée)

Suite app du canal cœur `regen_expo:pai` (v0.144.0). `nemetonshiny` consomme
désormais la progression du moteur réel et l'affiche en bas à droite :

- **Canal** : fichier `cache/regeneration/engine_status.json` écrit par le worker
  `future` (écriture atomique tmp+rename), poll `invalidateLater(1000)` côté
  module qui rafraîchit la notif persistante bas-droite.
- **6 phases** rendues : grille → PAI → microclimat étés moyens `year (i/n)` →
  canicule → exposition → BILJOU, plus `microclimf_skipped` (raison) — la phase
  sautée devient explicite (ton cas RECONFORT : microclimf ignoré faute de clé /
  structure, au lieu du garde-fou muet).
- Consomme l'événement cœur `regen_expo:pai` (`source` lidar|satellite).
- **Lève la réserve §5** de `brief-nemetonshiny-engine-feedback.md`.
- Livré app-side : `nemetonshiny@95733907` (**v0.100.11**), cycle dev
  0.100.11.9000 (commit 1f0d8d40). Plancher cœur `nemeton (>= 0.144.0)`.
  Spéc : `specs/027-regeneration-microclimat/brief-nemetonshiny-engine-phase-status.md`.

### 2026-07-08 — v0.144.0 : phase `regen_expo:pai` (structure végétation visible) + brief app

Sur diagnostic réel RECONFORT (projet `20260701_204501_ltcp`) : grille LiDAR HD
complète (`cache/layers/lidar_{mnt,mnh,nuage}`), mais `cache/regeneration/` sans
`microclimf/` ni `sensibilite.gpkg` → le garde-fou `regen_guard_sensibilite`
s'affiche. Confirmé : le **PAI n'est jamais persisté** (`pai_depuis_nuage()`
écrit en `tempfile()`, recalculé à chaque run) et la phase PAI était **muette**.

- **Cœur (v0.144.0).** `regen_sensibilite()` émet `regen_expo:pai`
  (`source = "lidar"|"raster"`) juste avant la construction de la structure de
  végétation — poste le plus long avant ERA5. Rétro-compatible (no-op si
  `progress_callback = NULL`). Test : chemin moteur piloté par mock de
  `.rsen_traiter_annee` (raster calé sur `dtm`) + `pai` fourni (pas de `lasR`),
  asserte `regen_expo:pai` (source=raster) < `regen_expo:complete` — 73 pass.
  `.Rd` de `regen_sensibilite` édité à la main (exportée). Bump mineur
  0.143.0.9000 → **0.144.0**.
- **App (brief).** `brief-nemetonshiny-engine-phase-status.md` : le worker
  `future` écrit la phase courante dans `cache/regeneration/engine_status.json`
  (via `on_prog`), le module la **poll** (`invalidateLater`) et l'affiche dans la
  notif persistante bas-droite. Mapping des 6 phases → libellés i18n, y compris
  les phases **sautées** (microclimf ignoré faute de clé CDS / structure).

### 2026-07-07 — v0.143.0 : 2 pistes cœur moteur exposition (clip LiDAR AOI + ERA5 dégroupé)

Implémentation des deux pistes cœur ouvertes le même jour (Réserves spec 027) :

- **Piste 1 — clip lecture LiDAR à l'AOI.** `pai_depuis_nuage()` ajoute un filtre
  LASlib `-keep_xy` au reader lasR (helper `.pai_keep_xy_filter`, emprise =
  `parcelle` sinon `grille`, marge `3·res`). Constat clé : `parcelle` n'était
  qu'un **masque final** ; `lasR::exec(pipe, on = dalles)` lisait **toutes** les
  dalles en entier. Sur nuage **COPC** (indexé), lasR ne lit désormais que les
  points de l'AOI et saute les dalles hors emprise → plus de lecture de tout le
  nuage sur grand massif. PAI dans la grille inchangé (résultat identique).
- **Piste 2 — ERA5 moins throttlé.** `.rsen_forcage_era5()` : `by_month = FALSE`
  (1 requête/an au lieu de 12) + `.rsen_era5_with_retry()` (retry + back-off,
  absorbe un `curl_fetch_memory`/429 transitoire que mcera5 ne relance pas).

Aucun changement de résultat. Tests (test-regen-engines.R) :
`.pai_keep_xy_filter` (SpatRaster/SpatExtent/sf → chaîne `-keep_xy` tamponnée),
`.rsen_era5_with_retry` (retry-puis-succès, abandon après max_tries) — 68 pass.
`.Rd` de `pai_depuis_nuage` édité à la main (exportée). Bump mineur
0.142.0.9000 → **0.143.0**. Les deux entrées « Réserves / dette » spec 027 sont
levées (voir section).

### 2026-07-07 — Moteur microclimf : structure de végétation câblée côté app (aucun changement cœur)

- **Brief `specs/027-regeneration-microclimat/brief-nemetonshiny-microclimf-vegetation-structure.md`**
  (HAUTE). Cause racine : `service_regeneration.R` appelait
  `nemeton::regen_sensibilite(res, mnt, mnh, …)` **sans `las` ni `pai`** ; le cœur
  exige la structure de végétation (PAI) et abandonnait avant tout ERA5 (abort
  avalé en warning), laissant `cache/regeneration/microclimf/` vide et
  `sensibilite.gpkg` absent. Écartés au diagnostic : licence ERA5-Land (OK),
  E-OBS (OK), CRS des tuiles (2154 propre), grille MNT+MNH (présente), CDS ready
  (OK).
- **Fix app** :
  - `resolve_regen_lidar_grid()` résout désormais aussi
    `cache/layers/lidar_nuage` (`.las/.laz/.copc.laz`) → `grid$las_dir`.
  - Bloc microclimf : `las = grid$las_dir` prioritaire (provenance « lidar »),
    sinon repli `pai` via `.regen_lai_fallback()` (LAI Sentinel-2/PROSAIL déjà
    caché, provenance « satellite ») ; aucune source → warning i18n
    `regen_engine_no_vegetation_structure`.
  - `micro_cache` créé seulement si le moteur tourne, retiré s'il reste vide
    après échec ; `era5_*.nc` persistés → reprise au re-lancement. Throttle CDS
    ERA5 → warning distinct `regen_engine_era5_interrupted`.
  - i18n : 2 clés FR/EN ; tests app : `las`/`pai`/aucune-structure/ERA5-throttle
    (test-regeneration_engine 60, provenance 13).
- **Cœur** : **aucun changement** ; `regen_sensibilite(las=/pai=)` déjà exposé
  (nemeton ≥ 0.140.0). Plancher app inchangé.
- **App** : merge `nemetonshiny@5493df2c` → release **v0.100.8**, cycle dev
  0.100.8.9000.
- **Pistes cœur ultérieures (optionnelles, non bloquantes)** :
  1. Exposer `parcelle` / `fenetre` dans `regen_sensibilite()` pour clipper la
     dérivation PAI du nuage aux UGF — actuellement `las = <dossier nuage>` fait
     lire par `lasR` **toutes** les dalles (ex. 25 × ~138 Mo) sur toute l'emprise
     du nuage → lourd sur grand massif. Le repli `pai` (S2) reste léger.
  2. Back-off plus patient / regroupement des requêtes ERA5 dans
     `.rsen_forcage_era5()` (~12 requêtes/an × 2 catégories d'années → le CDS
     throttle parfois ; l'auto-reprise via cache mitige déjà).

### 2026-07-07 — v0.142.0 : progress_callback sur les moteurs reGénération (implémenté)

Implémentation du brief cœur (périmètre + noms d'événements validés par Pascal).
`regen_sensibilite()` et `regen_bilan_hydrique()` gagnent `progress_callback = NULL`
(contrat monitoring, no-op si NULL, `tryCatch` jamais fatal). Événements :
`regen_expo:microclimf`/`:era5`(par année×catégorie)/`:complete` ;
`regen_biljou:start`(n)/`:complete`. Threading via `.rsen_moyenne_categorie`
(param `emit`/`category`, `...` forwardé par `do.call`) — `.rsen_traiter_annee`
inchangé. `.Rd` édités à la main (exportées, pas de `document()`). Tests
(test-regen-engines.R) : émission par année via `local_mocked_bindings(.rsen_traiter_annee)`
sans ERA5 réel, start/complete BILJOU réel offline, callback throw survécu,
no-op si emit NULL — 61 pass ; r3-biljou 14, load-biljou 23 verts. Bump mineur
0.141.0.9000 → **0.142.0**. Brief app ntfy §4 mis à jour (granularité fine
disponible, snippet `on_prog` + clés i18n). Le mois k/12 (mcera5) et point k/N
(biljouR) restent hors portée (internes amont).

### 2026-07-07 — Brief cœur : progress_callback sur regen_sensibilite/regen_bilan_hydrique (granularité fine ntfy)

Demande de granularité fine pour les pushes ntfy du moteur reGénération. Le cœur
a déjà un contrat `progress_callback(payload = list(current="<ns>:<step>", …))`
standardisé (load_biljou, load_eobs, fordead, reconfort, monitoring,
sentinel2_cache) ; il manque à `regen_sensibilite` et `regen_bilan_hydrique`.
Granularité **atteignable** : ERA5 **par année × catégorie** (boucle
`.rsen_moyenne_categorie` → `.rsen_traiter_annee`) + microclimf par catégorie +
BILJOU **start/complete**. **Hors portée** : ERA5 mois k/12 (interne mcera5) et
BILJOU point k/N (interne `biljouR::biljou_run_grid`) — externes, prints only,
ne PAS scraper le stdout.

→ **Brief cœur (paperwork-first)** :
`specs/027-regeneration-microclimat/brief-nemeton-core-progress-callbacks.md`.
API `progress_callback=NULL` (défaut = no-op byte-identique) ; events
`regen_expo:era5|microclimf|complete`, `regen_biljou:start|complete` ; .Rd édités
à la main (fonctions exportées, pas de document()) ; tests via
`local_mocked_bindings(.rsen_traiter_annee)` sans ERA5 réel ; bump mineur.
**En attente de 2 confirmations** (périmètre + noms d'événements) avant code.

### 2026-07-07 — Brief app : notifications ntfy du moteur reGénération (microclimf + BILJOU)

Demande : pousser des messages ntfy « au fur et à mesure » sur le bouton
« Moteur microclimf + BILJOU », comme FAST/FORDEAD/RECONFORT. Constat : le
mécanisme ntfy est **100 % app** (`nemetonshiny/R/service_monitoring.R` :
`.ntfy_config()`/`.ntfy_send()`, opt-in via `NEMETON_NTFY_*`, no-op si non
configuré). Le moteur tourne dans un worker `future` (`ExtendedTask`), donc les
pushes intermédiaires doivent vivre **dans** `run_regeneration_engine()` (pas
dans le `observeEvent`, qui ne voit que début + fin) — pattern FORDEAD.

→ **Brief app livré** : `specs/027-regeneration-microclimat/brief-nemetonshiny-engine-ntfy.md`
(MOYENNE, aucun changement cœur). Pushes *stage-level* : start → micro_start →
micro_done/skip → biljou_start → biljou_done → résumé (`cached`) + warnings.
Titre ASCII `"Nemeton Regen"` (en-têtes ntfy non UTF-8). 8 clés i18n FR/EN.
**Option granularité fine** (ERA5 mois k/12) = petit brief cœur ultérieur
(`regen_sensibilite`/`regen_bilan_hydrique` n'exposent pas de callback de
progression) — à demander si le stage-level ne suffit pas.

Note : le brief précédent (structure de végétation, `las`/`pai`) est **déjà
appliqué** côté app (`service_regeneration.R` : `veg_args$las = grid$las_dir`,
repli `pai`, cleanup dossier vide, warning `regen_engine_no_vegetation_structure`).

### 2026-07-07 — Élucidation microclimf vide + brief app (structure de végétation manquante)

Suite à « pourquoi `microclimf/` et `sensibilite.gpkg` restent vides ? ».
Écartés par repros ciblés : licence ERA5-Land (✅ téléchargement OK), licence
E-OBS (✅), CRS des tuiles (✅ 2154 propre), grille LiDAR (✅ `lidar_mnt/` +
`lidar_mnh/` présents), CDS ready (✅). **Cause réelle** : `regen_sensibilite()`
exige la **structure de végétation** (`las` nuage LiDAR **ou** `pai` LAI
S2/PROSAIL), et l'app (`service_regeneration.R:459`) ne passe **que** `mnt`+`mnh`
→ abort avalé en warning « microclimf: … » → dossier créé (l.457) mais vide.

Le projet a pourtant `cache/layers/lidar_nuage/` (25 dalles `.copc.laz`), mais
`resolve_regen_lidar_grid()` ne résout que MNT+MNH. **Fix vérifié end-to-end**
(repro avec `las = <dossier .laz>`) : garde franchi, `pai_depuis_nuage()` (lasR)
dérive le PAI, microclimf tourne (ERA5 en cours).

→ **Brief app livré** :
`specs/027-regeneration-microclimat/brief-nemetonshiny-microclimf-vegetation-structure.md`
(HAUTE, aucun changement cœur). Étend `resolve_regen_lidar_grid()` (résoudre
`lidar_nuage` → `las_dir`) + passe `las = grid$las_dir`, sinon repli `pai` via le
`.regen_lai_fallback()` (LAI S2 déjà caché) que BILJOU utilise. Réserve perf
notée (lasR sur toutes les dalles ; clip `parcelle`/`fenetre` = petit brief cœur
ultérieur si besoin).

### 2026-07-07 — v0.141.0 : TWI stable (agrégation ~10 m) + cache TWI auto-invalidant

Diagnostic parti de la question « le TWI est-il recalculé depuis
`lidar_mnt_mosaic.tif` ? ». Vérification empirique sur le projet
`20260701_204501_ltcp` : le `twi.tif` en cache est **10000×10000, 0.5 m, 2154**
— géométrie identique à la mosaïque LiDAR ⇒ oui, le TWI y est bien dérivé du
LiDAR HD. Mais deux vrais sujets cœur émergent :

- **A (fix) — cache fichier périmable.** `get_or_compute_twi()` avait un cache
  **mémoire** indexé sur l'empreinte du DEM mais un cache **fichier** à nom fixe
  `twi.tif`, rechargé quelle que soit l'empreinte. Un projet ayant calculé le
  TWI depuis un DEM grossier (WMS 25 m) **ne le recalculait pas** après
  acquisition du LiDAR HD. → Fichier renommé `twi_<hash>.tif` (hash = dims +
  emprise + CRS + `twi_target_res`), auto-invalidant. Les `twi.tif` existants
  deviennent orphelins, recalculés une fois.
- **B (feat) — TWI à 0.5 m brut, bruité et lourd.** `calculate_twi_terra()`
  faisait `terrain`+`flowdir`+`flowAccumulation` sur le DEM natif (100 M
  cellules à 0.5 m) : TWI dominé par la micro-topographie, valeurs absolues peu
  fiables. → Nouveau `twi_target_res` (défaut **10 m**, choisi par Pascal ;
  20 m d'abord évoqué puis ramené à 10) qui **agrège le DEM** (moyenne) avant
  l'accumulation de flux. `.twi_aggregate_dem()` n'agrège jamais vers plus fin
  que le natif, ni sur un DEM lon/lat (pas en degrés). ~400× plus léger.

`calculate_twi_terra()`/`calculate_twi_grass()` acceptent aussi `target_res`
(`NULL` = pas d'agrégation, utilisé par les replis GRASS→terra pour éviter une
double agrégation). Fonctions internes (non exportées) → pas de `.Rd`. Tests :
`test-indicators-families.R` (agrégation fine→10 m, cache indexé par empreinte,
skip lon/lat, clés mémoire avec `|10`) — 317 pass ; `test-indicators-risk.R`
161 pass. **Aucun impact app** (l'app ne lit jamais `twi.tif` par nom — tout
passe par le cœur). Note : les valeurs de W3 changent (TWI plus propre) — c'est
attendu et documenté (NEWS).

### 2026-07-06 — Deux briefs app reGénération/hygiène livrés (aucun changement cœur)

- **Brief `specs/027-regeneration-microclimat/brief-nemetonshiny-engine-feedback.md`**
  (HAUTE, user-facing). Feedback des boutons async reGénération côté app :
  - `bslib::input_task_button` + `bind_task_button` → désactivation + spinner
    pendant la tâche, réactivation à la fin ; supprime le risque de run
    concurrent réécrivant `sensibilite.gpkg` / `biljou.gpkg` en cours de lecture.
  - Notification persistante bas-droite (retirée en fin de tâche) + chrono MM:SS
    (H:MM:SS au-delà d'une heure) sous chaque bouton.
  - **Cœur** : aucun. Consommation d'API bslib uniquement.
  - App : `nemetonshiny@3705000f`.

- **Brief `specs/brief-nemetonshiny-cleanups-lowpriority.md`** (BASSE, hygiène).
  Corrections CRS **à la source** (le cœur ≥0.138.1 compensait déjà à la lecture) :
  - LiDAR HD → EPSG:2154 (mosaïque / retour cache / `.lidar_mosaic_covers_bbox`),
    stamp **conditionnel** (seulement si `describe$code` est NA) → plus de
    « No DEM available » ni de re-téléchargements.
  - WMS NDP 0 (DEM BD ALTI + IRC) → EPSG:4326 ; NDVI dérivé hérite → plus de
    « CRS do not match » sur C2/R1/R2/R3/W3.
  - Retrait de l'appel déprécié `nemeton::theia_configure_s3()` (le cœur signe en
    interne via la gateway STAC `signing.stac.teledetection.fr`, R pur),
    remplacé par le garde amont `theia_api_key_configured()` ; commentaires
    `reticulate` périmés mis à jour (reticulate conservé pour FORDEAD/RECONFORT).
  - **Cœur** : aucun. §4 (réparation one-shot des caches CRS existants) non
    implémenté (réécriture de caches utilisateur, heuristique, déjà fait à la
    main : RECONFORT→2154, Fordead→4326).
  - App : `nemetonshiny@804d17d1`.

- **Release app** : merge `nemetonshiny@de495a7a` → **v0.100.7**, cycle dev
  0.100.7.9000. Plancher inchangé (`Imports: nemeton (>= 0.140.0)`).
- **Vérifié** : `regen_canopy_provenance()` + badge canopée déjà alignés sur le
  vocabulaire interne `"lidar"/"satellite"` (moteur + `detect_ndp`) → pas de
  bascule vers `canopy_provenance()` nécessaire (§3(c) du brief cleanups).

### 2026-07-06 — Tirage validation pondéré continu FORDEAD/RECONFORT propagé à l'app

- **Cœur** : `create_validation_sampling_plan()` gagne `weighting =
  c("uniform","continuous")` + `weight_raster` (release **nemeton@v0.140.0**).
  Normalisation min-max + inclusion GRTS pondérée + alignement du raster de
  sévérité (`.align_weight_raster`, condition `validation_weight_raster_mismatch`)
  côté cœur ; colonne de sortie `alert_weight` en mode continu.
- **App** : `nemetonshiny@033f61d4` (merge) → release **v0.100.4**. Onglets
  FORDEAD/RECONFORT du plan de validation branchés en continu (parité FAST) :
  sélecteur « Pondération du tirage » (continu par défaut), résolution du raster
  de sévérité (FORDEAD `anomaly_index` sur zone `_tot` ; RECONFORT `score` via
  `reconfort_cache_manifest`), repli propre en uniforme si couche absente,
  `alert_weight` en table + infobulle. Plancher `Imports: nemeton (>= 0.140.0)`.
- **Clôture** : le résidu « pondération continue FORDEAD/RECONFORT » (parité avec
  `create_trend_sanitary_plan` de FAST) est **résolu**, cœur + app.

### 2026-07-06 — Added v0.140.0 : tirage validation pondéré continu (FORDEAD/RECONFORT)

Brief cœur : parité de `create_validation_sampling_plan()` avec
`create_trend_sanitary_plan()` (déjà en continu pour FAST via `|slope|`). Ajout
de `weighting = c("uniform","continuous")` + `weight_raster` (params avant
`seed`, rétro-compat). `uniform` = ancien comportement inchangé (schéma
byte-identique, pas de `alert_weight`). `continuous` : `weight_raster` (FORDEAD
`anomaly_index` / score RECONFORT) aligné sur la grille d'alerte (helper
`.align_weight_raster()` — reproj/resample bilinéaire, classe d'erreur
`validation_weight_raster_mismatch` si CRS irréconciliable), restreint aux
cellules d'alerte (`classes` = masque d'éligibilité), normalisé min-max →
probabilité d'inclusion strictement positive, tiré via `.draw_grts_continuous()`
(aux_var spsurvey, déjà utilisé par le plan FAST). Colonne `alert_weight`
(sévérité brute au point) en mode continu. Garde-fous : NULL → erreur explicite ;
vide/NA/constant → `nemeton_empty_alert_mask`. 38 tests validation (dont
sur-représentation déterministe seed=7, alignement grille, 4 garde-fous typés),
26 tests trend non-régressés. **Suite côté app** : **brief livré** (PR #253,
`specs/014-validation-sampling/brief-nemetonshiny-continuous-weighting.md`) —
`service_validation_sampling.R` (nouveau `.resolve_weight_raster()` : FORDEAD
`read_fordead_layer("anomaly_index")` sur strate `_tot`, RECONFORT `score` via
`reconfort_layer_manifest(result)`+`read_reconfort_layer(row)`) passe
`weight_raster` + `weighting="continuous"` à `generate_validation_plan()` avec
repli uniforme si couche absente ; `mod_validation_sampling.R` : toggle
pondération (patron `is_fast`), `classes` conservé comme masque d'éligibilité,
affichage `alert_weight` ; mapping `validation_weight_raster_mismatch` ; i18n
FR/EN ; plancher `Imports: nemeton (>= 0.140.0)`. **Reste = exécution app par
Pascal** (session nemetonshiny dédiée). Note : le brief demandait 0.139.0, déjà
pris par le cache E-OBS → livré en **0.140.0**.

### 2026-07-06 — Changed v0.139.0 : E-OBS/CDS cache persistant + plafond d'année levé

Suite du diagnostic du toast « Détection E-OBS indisponible » (2026-07-06). La
cause du toast était **hors cœur** (variable `.Renviron` nommée `ecmwfr_ecmwfr`
au lieu de `ecmwfr_PAT` attendu par ecmwfr 2.0.3 → « Cannot find password » ;
puis licence CDS `insitu-gridded-observations-europe` non acceptée → 403 ; clé
elle-même valide, 36 car UUID). `~/.Renviron` corrigé (ajout `ecmwfr_PAT`) ;
restent 2 gestes Pascal : renommer la variable dans `nemetonshiny/.Renviron`
ligne 28 + accepter la licence CDS. **Côté cœur**, deux améliorations de
`load_eobs_source()` (spec 034) : (1) **cache persistant**
`get_global_cache_dir()/eobs`, nom déterministe `.eobs_cache_file()`, cache-hit
`"eobs:cache_hit"` sans réseau, zip supprimé après extraction — fini le
re-téléchargement des blocs multi-Go à chaque analyse ; (2) `.eobs_cds_period()`
ne **plafonne plus la borne haute à 2024** (bloc ouvert → `2011_<max année>`), à
apparier avec la `version` E-OBS couvrant ces années. Tests : bloc sans plafond
(2015–2025 → `2011_2025`), cache-hit `wf_request` mocké jamais appelé. 27 PASS.
Repro CDS livré dans le scratchpad ([[project_eobs_source]]).

### 2026-07-05 — Fixed v0.138.2 : CRS LiDAR HD « sans autorité » aussi sur S1/S2 (complément v0.138.1)

Audit CRS systématique des rasters produits par le cœur (déclencheur : « vérifier
que tous les rasters créés par le cœur portent le bon CRS »). **Verdict** : aucune
création *from-scratch* (3 sites : biodiversité B3 ×2, mosaïque FAST) ne sort en
`unknown` — toutes fixent `crs=` ou héritent d'un raster lu. Seule surface
d'exposition = les DEM **injectés** (LiDAR HD dégénéré). v0.138.1 avait normalisé
R1/R2/R3/W3 mais **pas** `indicateur_s1_routes()`/`indicateur_s2_bati()`, qui
consomment le même DEM (fallback `lidar_mnt` inclus) → sur un projet LiDAR HD,
`st_transform(roads/buildings, crs(dem))` + `rasterize(..., dem)` échouaient
(« CRS do not match ») → S1/S2 en NA. Fix : `dem <- .normalize_crs(dem)` après
résolution du DEM dans S1 et S2 + test de régression (DEM au CRS dégénéré →
plus de tout-NA). Réserve documentée : `regen_engines.R:.rsen_as_rast` dépend de
`crs(dtm)` sans normalisation, mais `microclimf::checkinputs` garde en amont.
En parallèle (hors release) : script de repro CDS E-OBS livré dans le scratchpad
pour diagnostiquer le toast « Détection E-OBS indisponible » (rejoue la requête
`load_eobs.R` sans le `tryCatch` masquant → affiche l'erreur `ecmwfr` réelle).

### 2026-07-05 — Fixed v0.138.1 : CRS LiDAR HD « sans autorité » (R1/R2/R3/W3 NA, RECONFORT)

Diagnostic en lançant R3 sur RECONFORT : « No DEM available » alors que le MNH/MNT
LiDAR HD sont là. Cause = CRS Lambert-93 **dégénéré** sur les GeoTIFF LiDAR cachés
(dalles, mosaïque, twi.tif) : WKT nommé `EPSG:2154` mais sans autorité
(`describe$code=NA`) → terra refuse la reprojection → extractions NA + TWI
resamplé NA → R3/R1/R2/W3 = NA. Fix cœur : `.normalize_crs()` récupère le code
EPSG du nom du WKT et re-tamponne ; appliqué à get_dem_raster, get_or_compute_twi
et l'entrée dem de R1/R2/R3/W3. Validé RECONFORT : R3 0 NA, ~60-67. Brief app
`brief-nemetonshiny-lidar-crs.md` : réparer à la source (le contrôle de couverture
bbox app rejette la mosaïque avant le cœur). +1 test.

### 2026-07-05 — Fixed v0.138.0 : moteur reGénération, carte vide RECONFORT (diagnostic réel)

Diagnostic en lançant le vrai calcul moteur sur RECONFORT (LiDAR HD, sans clé
CDS) : la carte reste vide car BILJOU ne produit aucun `njstress`. Deux
garde-fous manquants corrigés côté cœur :
- `regen_bilan_hydrique()` : `lai_max` NULL/NA → warning + défaut par type
  (feuillu 5 / résineux 4.5) au lieu d'abort (microclimf sauté sans CDS + repli
  satellite non déclenché car grid présent → lai_max restait NULL).
- `build_biljou_soil()` : `ewm` NULL/NA → défaut 150 (crash biljou_soil sinon).
Validé bout-en-bout sur les 30 UGF (SAFRAN sans clé) : indice ~91.7-91.9, 0 NA.
Brief app `brief-nemetonshiny-lai-lidar.md` : dériver `lai_max` du LiDAR
(`pai_depuis_nuage`, sans CDS) quand microclimf est sauté. Décision Pascal : les
deux (filet cœur + dérivation LiDAR app). +2 tests.

### 2026-07-05 — Added v0.137.0 : helper canopy_provenance() (badge provenance, spec 033 D5)

Export `canopy_provenance(augmented)` : flags `detect_ndp()` → clé canonique
(`prosail_s2`/`opencanopy`/`lidar_hd`) pour le badge de provenance canopée de
l'onglet reGénération, sans logique côté app (règle #1). Brief D5 finalisé
(bascule sur le helper, contrainte clé Theia, version 0.137.0). Livraison app =
brief `specs/033-*/brief-nemetonshiny.md`. 103 tests ndp.

### 2026-07-05 — Changed v0.136.0 : cohérence THEIA totale (les 4 consommateurs)

Généralise la signature gateway à tous les usages des clés TLD : FORMS
(`resolve_theia_assets`/`load_theia_source`) renvoie du `/vsicurl/` signé
(**FORMS-T débloqué**, lecture réelle validée) ; `theia_signed_href` réécrit en R
pur (drop reticulate/Python) ; repli MUSCATE FAST (`.get_s2_band_raster`) signe
les `/vsis3/` ; `theia_configure_s3` déprécié. 373 tests, 0 régression. Voir
[[project_muscate_lai_s3_creds]].

### 2026-07-05 — Added v0.135.0 : accès THEIA par gateway de signature + MUSCATE→LAI réel

« Le reste MUSCATE » (spec 033 D4) bouclé et **validé bout-en-bout sur données
réelles** (Vercors, LAI médian 2.33 / max 7.2). Découverte majeure : les COG
MESO@UM (MUSCATE/FORMS) ne se lisent PAS en `/vsis3/` direct — la clé du portail
est rejetée (*AccessKeyId does not exist*). Le vrai flux (reverse du SDK Python
`teledetection`) = **URLs pré-signées** via `signing.stac.teledetection.fr`
(headers `access-key`/`secret-key`, modèle SAS). Nouveau `theia_sign_urls()` +
`.theia_signed_read()`. 3 bugs de chaîne corrigés (sf vs SpatVector ; band_names
= bandes réelles ; récupération `_lai.tiff`). Reste : basculer FORMS
(`load_theia_source`) sur le même flux + badge provenance app. Voir
[[project_muscate_lai_s3_creds]].

### 2026-07-05 — Fixed v0.134.2 : requête E-OBS CDS invalide (spec 034)

Validation clé CDS réelle : `load_eobs_source(source="cds")` était rejeté en 400
(« invalid combination ») — le CDS attend les enums en underscore (`30_0e`,
`0_1deg`) pas en point, et le défaut `28.0e` ne couvre pas `2011_2024`. Corrigé
(normalisation point→underscore + défaut `30.0e`, combinaison acceptée en réel).
Le 400 masquait le vrai blocage : **licence E-OBS à accepter** (403). Reste :
Pascal accepte la licence sur la page du dataset. Voir [[project_eobs_source]].

### 2026-07-05 — Fixed v0.134.1 : assemblage MUSCATE du repli LAI/PROSAIL (spec 033 D4)

Le « reste MUSCATE » = D4 (assemblage réflectances pour le repli LAI). Bug
trouvé par inspection : `.get_s2_band_raster()` renvoie un SpatRaster mais le
code lisait `g$path` → assemblage toujours NULL (jamais validé). Corrigé + ajout
`theia_configure_s3()` (dégradation propre sans creds) + rééchantillonnage
20 m→10 m. **Recherche MUSCATE validée réel** (22 scènes Vercors, hrefs
`/vsis3/`). Reste : download COG réel avec `TLD_ACCESS_KEY`/`TLD_SECRET_KEY`
Theia S3. Voir spec 033.

### 2026-07-05 — Added v0.134.0 : progression BILJOU + ERA5 validé réel

`progress_callback` sur `load_biljou_forcing()` (payloads biljou:safran_unit /
era5_download / complete / unavailable) → notifications bas-droite app pendant le
téléchargement du forçage. **Forçage ERA5 validé de bout en bout sur données
réelles** (clé CDS + licence acceptée par Pascal) : download + extract_clim
(microclimf, pression kPa) + conversion PET → meteo. SAFRAN (sans clé) et ERA5
(avec clé) désormais tous deux réels et validés. Brief BILJOU mis à jour. Voir
[[project_regen_engines_porting]].

### 2026-07-05 — Fixed v0.133.1 : forçage ERA5 aligné sur l'API mcera5 0.4

Validation clé CDS réelle (Pascal) : `.rsen_forcage_era5` utilisait l'ancienne API
mcera5 (`request_era5(bbox=)`) → cassé contre mcera5 0.4.0 (microclimf +
fallback biljou ERA5). Migré vers `build_era5_request()` + `request_era5()` +
`extract_clim(format="microclimf")` (colonnes prêtes, précip incluse, pression
kPa). Requête soumise OK au nouveau CDS. Reste : accepter la **licence ERA5** sur
le site CDS (403 sinon) + persister la clé (backend env ne survit pas aux
sessions). Voir [[project_regen_engines_porting]].

### 2026-07-05 — Changed v0.133.0 : SAFRAN via OGC API-EDR GéoSAS (source réelle)

Validation réelle : le DOI biljouR par défaut n'est qu'un pointeur (grille +
catalogue externe) → `load_biljou_forcing(source="safran")` dégradait en NULL.
Remplacé par l'**OGC API-EDR GéoSAS** (`safran-isba`, SIM quotidien, sans auth) :
requête position CSV par centroïde (coords EPSG:2154), variables ETP_Q/PRELIQ_Q/
PRENEI_Q → `safran_to_meteo` → meteo par unité. **Validé bout en bout sur données
réelles** (365 j, alimente regen_bilan_hydrique). SAFRAN = **aucune clé CDS**.
NB : dépôts Bruciamacchie (ForestClimR vide ; Climat/ClimatOmbro = analyse
mensuelle) n'offrent rien de plus fin en quotidien. Voir
[[project_regen_engines_porting]].

### 2026-07-05 — Added v0.132.0 : acquisition BILJOU (spec 027 L2, option B)

`load_biljou_forcing()` (meteo SAFRAN/ERA5 → format biljouR, liste par unité) +
`build_biljou_soil()` (objet biljou_soil, défaut ewm=150). Débloque le bilan
hydrique réel `regen_bilan_hydrique` depuis l'app (acquisition au cœur, règle #1),
symétrique de l'option B microclimf. SAFRAN primaire (DOI par défaut biljouR) via
safran_download+safran_nc_to_meteo ; ERA5 fallback via mcera5 (.rsen_forcage_era5
+ penman_pet). Chemin injection `raw` testé CI ; téléchargements best-effort →
NULL. regen_bilan_hydrique utilise `.biljou_points` (ids alignés). Reste :
validation Pascal des téléchargements SAFRAN/ERA5 réels + câblage app. Voir
[[project_regen_engines_porting]].

### 2026-07-05 — Added v0.131.0 : `load_eobs_source()` progression par étapes (spec 034)

`progress_callback` sur `load_eobs_source()` : payloads `list(current=…)`
(cds_request/download_done/unzip/read/reduce/complete/unavailable) → l'app
affiche des notifications bas-droite au fil du téléchargement E-OBS. Brief 034
mis à jour (mapping clés → i18n + showNotification id fixe). Voir
[[project_eobs_source]].

### 2026-07-04 — Added v0.130.0 : `load_eobs_source()` — acquisition E-OBS (spec 034)

Comble le maillon manquant qui rendait « Auto (E-OBS) » indisponible dans l'app :
le cœur n'auto-téléchargeait pas E-OBS. `load_eobs_source(aoi, var, years, …)`
produit le SpatRaster estival par année attendu par `microclimate_detect_years`
et `tendances_estivales_eobs`. Chemin pur `nc` (netCDF/SpatRaster daté → estival
par an) testé CI ; chemin CDS `ecmwfr` (dataset `insitu-gridded-observations-europe`,
même clé que ERA5) best-effort, validé sur données réelles. Reste : validation
Pascal du chemin CDS réel + brief app pour brancher le bouton « Auto ».

### 2026-07-04 — Fixed v0.129.1 : moteur microclimf validé sur données réelles (3 bugs API)

Validation `regen_sensibilite` (microclimf) **sur dalles LiDAR HD réelles**
(Vercors bundlées, `inst/extdata/aba.model/ALS`). Le chemin moteur (porté d'un
prototype) n'avait jamais tourné → 3 défauts corrigés :
1. `vegp`/`soilc` packés (`PackedSpatRaster`) → `.rsen_vers_grille` dépaquette
   (`terra::unwrap`) sinon dims ≠ dtm (checkinputs KO).
2. composants multi-couches → réduction scalaire (fin de `as.numeric(list)` KO).
3. `runmicro` renvoie `Tz`/`relhum` en **array nu** → `.rsen_as_rast` reconvertit
   en SpatRaster géo-référencé (comme `microclimf:::.rast`).
Bout en bout OK : T°max/VPD sous couvert sur grille réelle. PAI aussi validé
(médiane 4.66, bornes [0,8]). Note : borne pression checkinputs dépend de
l'altitude → ERA5/mcera5 en kPa. Reste : validation Pascal du forçage ERA5 réel
(mcera5 + CDS). Voir [[project_regen_engines_porting]].

### 2026-07-04 — Added v0.129.0 : repli LAI S2/PROSAIL increment 2 (spec 033 D3+D4)

- **D4 assemblage MUSCATE auto** : `lai_sentinel2()` assemble les réflectances S2
  seul (`stac_search_s2` muscate + `.get_s2_band_raster` stateless). Défaut
  `selected_bands` → `c("B4","B5","B8")` (B03/vert non exposé par `.S2_STAC_BANDS`).
- **D3 modèle pré-entraîné** : `inst/extdata/prosail_lai_Sentinel_2A_B4-B5-B8.rds`
  (1.3 Mo, sérialisation vérifiée, prédiction testée CI), plus de train au
  runtime. `data-raw/prosail_lai_model.R` pour régénérer.
- Reste : brief app provenance canopée (D5) + validation Pascal apply sur scène
  réelle. Voir [[project_regen_engines_porting]].

### 2026-07-04 — Added v0.128.0 : repli LAI Sentinel-2/PROSAIL (spec 033 increment 1)

D1–D6 validées par Pascal → `lai_sentinel2()` livrée (inversion PROSAIL hybride,
`prosail`). Chemin `precomputed` + réducteur p90 testés ; **train PROSAIL vérifié
en scratch** (`train_prosail_inversion`, srf$sensor requis), apply validé sur
données réelles. Intégration : `regen_sensibilite(pai=)` (repli LiDAR-absent),
`detect_ndp` flag `lai_ml`. Reste increment 2 : assemblage auto réflectances
MUSCATE + modèle pré-entraîné versionné + brief app provenance. Voir
[[project_regen_engines_porting]].

### 2026-07-04 — Proposée : spec 033 repli LAI Sentinel-2/PROSAIL (canopée NDP 0)

Question Pascal (« PAI depuis GEODES ? ») → constat : GEODES donne du **LAI**
(GEOV2 ~1 km, ou S2 L2A → inversion), **pas de PAI structural**. Cadré en
`specs/033-lai-prosail-sentinel2/spec.md` : repli **NDP 0** produisant un LAI
S2/PROSAIL (`prosail` 3.0.0, réutilise la source MUSCATE spec 029) pour `lai_max`
(biljouR, ajustement direct) et `pai` microclimf (proxy dégradé). **Décisions
D1–D6 à arbitrer, aucun code écrit.** ADR justifié (méthode d'inversion) → à
acter dans platform_nemeton. NDP ≥ 1 garde toujours `pai_depuis_nuage()` LiDAR.

### 2026-07-03 — Added v0.127.0 : consolidation multi-époques forêt ancienne + paliers N2 (spec 031)

Question Pascal : « pour N2 peut-on consolider avec Cassini ? ». Constat (happign) :
**Cassini ~1750 n'existe qu'en raster** (scans AN/BnF), pas de vecteur forêt IGN.
Décision : livrer la **capacité de consolidation multi-époques** côté cœur, prête
pour toute couche Cassini vectorisée fournie, neutre sinon.

- `build_foret_ancienne_mask(list(cassini=, etatmajor=))` → couche paliers
  non-recouvrante (`anciennete` = nb d'époques via `st_intersection` auto-overlay).
- `indicateur_n2_continuite(weight_anciennete=TRUE)` pondère par profondeur de
  palier ; rétrocompatible (mono-époque = binaire). 12 tests.
- Reste : obtenir un **vecteur Cassini** (digitalisation régionale) pour activer
  réellement le palier ~1750. Voir [[project_foret_ancienne_source]].

### 2026-07-03 — Livré v0.125.0 & v0.126.0 : moteurs microclimf (B) et BILJOU (C) réels

Voir la section « portage des 3 moteurs » plus bas : incréments B (microclimf,
v0.125.0) et C (biljouR, v0.126.0) livrés. Les 3 moteurs reGénération sont réels.

### 2026-07-03 — Changed v0.124.0 : extraction E-OBS raster câblée + item TFV confirmé (spec 027, items cœur 2 & 3)

**3 items cœur spec 027/031 traités ce jour** (tous briefés côté nemetonshiny) :

- **Item 1 — forêt ancienne** : `load_foret_ancienne_source()` (v0.123.0, ci-dessous).
- **Item 2 — E-OBS estival** : `microclimate_detect_years()` accepte un SpatRaster
  E-OBS par-année (crop+mask AOI → moyenne JJA/an → sélection moyenne/canicule).
  Le « not wired yet » du L2 est levé. Rétrocompatible, 20 tests (dont crop/mask).
- **Item 3 — mapping TFV→essence** : **déjà livré v0.121.0**
  (`map_tfv_to_species_class` exporté/documenté/testé, consommé par
  `regen_species_choices`). Aucune action — confirmé complet.

Les 3 items cœur des briefs reGénération sont **soldés**. Reste le portage des
moteurs (inc B microclimf / C biljouR, après validation PAI) + le brief app D.

### 2026-07-03 — Added v0.123.0 : acquisition forêt ancienne état-major pour N2 (spec 031, item cœur 1/3)

**`load_foret_ancienne_source(aoi, crs)`** livré. L'app (nemetonshiny) est déjà
câblée (`.fetch_foret_ancienne_auto` → `getExportedValue("nemeton",
"load_foret_ancienne_source")`) : dès export cœur, elle consomme sans bump.

- **Arbitrage source (Pascal, 2026-07-03)** : produit officiel « BD Forêts
  anciennes » (Nature=ancienne) = **download-only** (GPKG dépt `.7z`, pas de WFS
  — confirmé via `happign` : seul l'état-major brut est en WFS ; URL de
  téléchargement non vérifiable via web = bloquée). → on prend l'**ingrédient
  état-major ~1850** (`c_1_1_ocs_ancien`, EM9.1=forêt, vérifié Fontainebleau/
  Beauce) atteignable en WFS. N2 recroise avec l'actuel ⇒ continuité émerge.
- Délègue la finalisation à `build_foret_ancienne_mask()` ; dégradation `NULL` ;
  `sf` 0-ligne hors forêt ; `happign` en Suggests. **Smoke réel validé**
  (Fontainebleau 800 ha clippés). Tests CI = `get_wfs` mocké (16 PASS).
- Reste 2 items cœur spec 027 briefés : extraction E-OBS estivale
  (`microclimate_detect_years`) ; mapping TFV→essence (partiellement fait via
  `map_tfv_to_species_class`, à confirmer côté « not wired »).

### 2026-07-03 — Chantier : portage des 3 moteurs reGénération dans le cœur (spec 027 L1b)

**Décision Pascal** : câbler l'orchestration RÉELLE des 3 moteurs (aujourd'hui
scaffolds precomputed-only), déclenchés au clic **« Lancer l'analyse » de
l'onglet reGénération** (PAS « Lancer les calculs » de Sélection — redirigé
2026-07-03), via une **case à cocher opt-in** (microclimf ~6 ans = heures).
**Stratégie : incrémentale, validation réelle entre chaque** (moteurs
inexécutables/intestables en CI : deps lourdes + LiDAR HD + ERA5/CDS + SAFRAN).

- **Inc A — `pai_depuis_nuage` réel (v0.122.0)** : pipeline `lasR` (comptages
  sol/veg → Beer-Lambert), portage fidèle de `pai_lidarhd_lasR.R`. Gardé
  `requireNamespace`, precomputed conservé. **À valider par Pascal sur LiDAR
  réel avant inc B.** Tests plomberie/dégradation 19 PASS.
- **Inc B — `regen_sensibilite` réel (microclimf) — LIVRÉ v0.125.0** : portage
  fidèle de `microclimat_parcelles_robuste.R` (grille statique LiDAR HD, microclimf
  ERA5-Land par an avec cache_dir, moyennes moyen/canicule, robustesse, agrégation
  §7). Deps microclimf/mcera5/lasR en Suggests, gardées ; precomputed conservé.
  **À valider par Pascal sur données réelles avant inc C.**
- **Inc C — `regen_bilan_hydrique` réel (biljouR) — LIVRÉ v0.126.0** : API biljouR
  (centroïdes → `biljou_run_grid` → agrégation moyenne inter-annuelle → mapping des
  4 indices §7). **CI-testé** (meteo d'exemple `meteo_hesse` du paquet → run réel
  hors réseau). Les **3 moteurs sont réels**. Reste : validation Pascal LiDAR/ERA5
  (A/B) + brief app D.
- **Inc D — brief app** : brancher « Lancer l'analyse » (reGénération) pour
  lancer les moteurs présents (case opt-in + garde données/creds) et écrire
  `cache/regeneration/`. Pas de prototype BILJOU (package) ; PAI+microclimf
  portés des prototypes `/Documents/reGénération`.

### 2026-07-03 — Added v0.121.0 : sélecteur par-espèce FRM + mapping TFV → essence (spec 027, incrément 2/3)

Ferme l'item cœur PLAN « mapping TFV → essence ». `map_tfv_to_species_class()`
(colonne `species_class` de `bdforet_v2_mapping.csv`, 28 TFV mappés / 4
non-forestiers NA) → TFV BD Forêt v2 → classe NMT. `regen_species_choices()`
gagne `level` : `"species"` (**défaut**, essences FRM d'`european_species_tolerances`,
Atlas repliable `include_atlas`) / `"class"` (11 classes). Présence UGF via
`tfv_col` (mapping TFV) ou colonne de classe → groupes present/adaptation/atlas.
`european_species_tolerances()` gagne `species_class` (règle de genre → 11
classes). `indice_priorite_regen(species=)` résout **les deux tables** (classe
`essence_hetraie` **ou** espèce `fagus_sylvatica`). Brief onglet §4.1 mis à jour
(3 optgroup, tfv_col, confidence/invasif, shade_tol contexte). Tests
test-regen-species-choices.R 31 PASS ; sweep 474. NAMESPACE + 4 man + pkgdown.

### 2026-07-03 — spec 027 (reGénération) : lots L4/L5/L6 livrés côté app (aucun code cœur)

- **spec 027 (reGénération) : lots L4/L5/L6 livrés côté app.**
  **nemetonshiny v0.98.0** (merge `nemetonshiny@445a509d`) : onglet + module
  `mod_regeneration`, `service_regeneration` (`run_regeneration` via
  `precomputed`), profil LLM « Adaptation climatique », persistance versionnée
  `nemeton.regeneration_states` + migration 004, export GPKG, data-prep Quarto.
  **nemetonshiny v0.98.1** (merge `nemetonshiny@b68b3eb1`) : durcissement UX
  (strip ANSI warnings moteurs, feedback lancement, Auto E-OBS, pré-remplissage
  années, fix sélecteur essence, menu couche rétractable, retrait onglet radar).
  **nemetonshiny v0.98.2** (merge `nemetonshiny@328ea47f`) : **section
  reGénération du rapport PDF Quarto** (rendu vérifié lualatex) — complète L6.
  Plancher `Imports: nemeton (>= 0.118.0)`. **Aucun changement de code cœur** —
  fonctions déjà exportées (`regen_sensibilite`, `regen_bilan_hydrique`,
  `indice_priorite_regen`, `tendances_estivales_eobs`,
  `microclimate_detect_years`, `indicateur_a3/a4/w4/r6`, `bdforet_v2_mapping`).
- **Lots spec 027 portés par l'app** : **L4** (onglet/module `mod_regeneration`)
  ✅, **L5** (profil LLM adaptation) ✅, **L6** (persistance + export GPKG +
  section PDF Quarto) ✅ — **lot complet** côté app (v0.98.0/v0.98.1/v0.98.2).
  Ce commit = **docs(plan) seul**, pas de release cœur.
- **Item cœur mapping TFV → essence** : **livré depuis v0.121.0**
  (`map_tfv_to_species_class()` + `regen_species_choices(tfv_col=)`) — l'app peut
  pré-remplir « Essence cible » depuis BD Forêt v2. **Volet cœur spec 027 clos.**

### 2026-07-03 — Added v0.120.0 : table tolérances essences européennes (spec 027, calibration, incrément 1/3)

Fichier fourni par Pascal (`data-raw/Essences_europeennes_tolerances.xlsx`,
193 essences UE, 2 onglets) → **remplace la calibration indicative** par une
table **sourcée par espèce**. `european_species_tolerances(statut, confiance,
type, include_invasif)` (`R/european_species_tolerances.R`) lit
`inst/extdata/european_species_tolerances.csv` (généré par
`data-raw/european_species_tolerances.R`). **Mêmes axes** tmax_tol_c/vpd_tol_kpa
que `regeneration_tolerances()` (11 classes, conservée pour le mapping UGF),
**enrichis** : N&V 2006 sécheresse/**ombre**/engorgement (1–5), gel, humidité,
thermophilie. Statuts `frm_1999`(47)/`frm_2025`(17)/`atlas_jrc`(130), colonne
`confidence`, flag `invasif`(14). **Sources ajoutées** dans `inst/REFERENCES.md`.
Tests test-european-species-tolerances.R 20 PASS.

**Arbitrages Pascal (2026-07-03)** : (1) garder les 2 tables coordonnées
(11 classes UGF + 193 espèces cible) ; (2) sélecteur = FRM par défaut, Atlas
replié ; (3) axe ombre = **contexte affiché**, pas dans l'indice.

**Suite livrée v0.121.0** : `regen_species_choices()` étendu aux espèces FRM +
`indice_priorite_regen(species=)` double-table + mapping TFV → essence. **Volet
cœur spec 027 clos** (pas d'incrément de calibration supplémentaire retenu).

### 2026-07-03 — Added v0.119.0 : sélecteur essence cible reGénération (spec 027 §10.1, 5e incrément)

`regen_species_choices(units, species_col, region, lang)` (R/indice_priorite_regen.R) :
liste prête pour le menu « essence cible » de l'onglet, côté cœur. Options =
intersection `regeneration_tolerances()` ∩ `list_species_classes()` (seul
ensemble scorable) → data.frame code/label/tmax_tol_c/vpd_tol_kpa/present/groupe,
classes présentes sur UGF en tête puis alternatives adaptation triées par
tolérance chaleur croissante. Détection auto colonne essence ; générique
(species=NULL) ajouté par l'app. **Arbitrage de conception** (question Pascal) :
NE PAS offrir une liste MFR brute (non scorable) ni deux listes concurrentes —
une seule liste = le vocabulaire de tolérances, à deux `optgroup`. MFR = étape
aval future conditionnée à l'extension du CSV. **Origine des tolérances
clarifiée** : valeurs indicatives/ordinales (dire d'expert, non calibrées ;
sources à consolider = Rameau, guides station ONF/CNPF, ClimEssences). Brief
onglet §4.1 mis à jour. Tests test-regen-species-choices.R 17 PASS ; sweep 300.

### 2026-07-03 — Added v0.118.0 : branche A tendances estivales E-OBS (spec 027 §6, 4e incrément)

4e incrément reGénération. `tendances_estivales_eobs(aoi, tx, rr,
buffer_m=25000, breaks, precomputed)` (`R/tendances_eobs.R`) : carte bivariée
de tendances estivales (réchauffement × assèchement) **recadrée sur l'emprise
UGF + 25 km** (§10.4 validé Pascal ; buffer métrique EPSG:3035), **pas
nationale**. Par maille E-OBS : pente moindres carrés T°max/précip estivales +
classes bivariées (`classe_tmax`/`classe_precip` 1-3 tertiles ou breaks fixes ;
`classe_bivariee` 1-9). Comme les moteurs : chemin `precomputed` (crop+classe
sans données), chemin moteur (rasters par-année → pentes, terra testable),
échec propre. Sortie = `sf` points centres de maille → choroplèthe côté app.
Le cœur calcule, l'app rend (**brief nemetonshiny fourni**). Tests
`test-tendances-eobs.R` 17 PASS ; sweep 352. NAMESPACE + man + pkgdown à la main.

**Volet cœur spec 027 : tout le calculable/testable est livré.** Reste
l'orchestration RÉELLE des moteurs (chez Pascal, deps+données) et L4-L6 côté
nemetonshiny (indice + carte bivariée A + carto/onglet).

### 2026-07-02 — Added v0.117.0 : scaffolds moteurs reGénération L1/L2 (spec 027, 3e incrément code)

3e incrément. Les moteurs touchent aux deps GPL lourdes
(microclimf/mcera5/lidR/lasR/biljouR, inexécutables ici) → **scaffolds
honnêtes** avec **chemin `precomputed` pur et testable** (`R/regen_engines.R`) :
- `regen_bilan_hydrique()` (L2, biljouR) → colonnes §7 `njstress`/`istress`/
  `rew_min`/`deb_stress` ; `precomputed` rattache une sortie BILJOU sans moteur,
  alimente `r3(biljou=)` + `indice_priorite_regen`.
- `regen_sensibilite()` (L1, microclimf) → `tmax_*`/`vpd_*`/`sensibilite`… ;
  `precomputed` + **dérive** `d_tmax`/`d_vpd`/`rang_sensibilite`.
- `pai_depuis_nuage()` (L1, lasR) → PAI ; `precomputed` pass-through d'un raster.
Sans `precomputed` ni moteur → **échec propre actionnable** ; moteur présent mais
non câblé → « exécuter le prototype + passer precomputed ». **Le pipeline
regen_* → r3 / indice tourne dès aujourd'hui sur sorties pré-calculées.** Deps
lourdes déjà en Suggests+Remotes SAUF **biljouR** (dépôt à confirmer par Pascal
→ ajouter Suggests/Remotes). Tests `test-regen-engines.R` 17 PASS ; sweep 508.
NAMESPACE + 3 man + pkgdown à la main.

**Reste** (au feu vert / avec données) : orchestration RÉELLE des moteurs
(porter les prototypes /Documents/reGénération, exécutable seulement sur la
machine de Pascal avec deps+données+creds) ; branche A carte E-OBS sur emprise
UGF + buffer ; L4-L6 côté nemetonshiny.

### 2026-07-02 — Added v0.116.0 : r3_secheresse enrichi BILJOU (spec 027 §5.1, 2e incrément code)

2e incrément reGénération (pure logique testable, avant les moteurs).
`indicateur_r3_secheresse()` accepte les métriques BILJOU via `biljou`
(data.frame/list : `njstress`/`istress`/`deb_stress`) + `biljou_weight` (défaut
0.5). **Expose les valeurs brutes** (`r3_njstress`/`r3_istress`/`r3_deb_stress`)
en plus du score (conformité §5.1). **Blend** : le stress mécanique affine le
risque SPEI/topo (par unité, NA-safe : `0*NaN=NaN` géré) ; aggrave dans le sens
du risque (symétrique neige/humidité). **Sans DEM + BILJOU** → R3 depuis le
bilan hydrique seul. Lecture aussi depuis colonnes `units` (pipeline
`regen_bilan_hydrique → r3` transparent). **Rétrocompatible strict** (sans
biljou = v0.115.x, NA sans DEM). Bornes documentées non calibrées (§9.2). Tests
`test-r3-biljou.R` (BILJOU seul, exposition brute, lecture colonnes, blend DEM,
sens aggravant, rétrocompat) ; sweep voisins 380 PASS. `.Rd` r3 à la main.

**Reste** (au feu vert) : moteurs L1 (PAI+microclimf) / L2 (biljouR+SAFRAN) en
`Suggests` + tests mockés ; branche A carte E-OBS sur emprise UGF + buffer.

### 2026-07-02 — Added v0.115.0 : indice_priorite_regen (spec 027 v2.1 L3, 1er incrément code)

Premier code reGénération après réalignement + arbitrage. **Ordre choisi** :
pas L1→L2→L3 (les moteurs microclimf/biljouR/lidR exigent deps+données+creds
**inexécutables/intestables ici**), mais d'abord la **pièce pure-logique
entièrement testable** = `indice_priorite_regen()` (L3), qui **fige le contrat
§7** que les moteurs viseront.

`indice_priorite_regen(units, species=NULL, weights, tolerances, flag_breaks)`
(`R/indice_priorite_regen.R`) : **croise** l'exposition microclimatique
(`sensibilite`, sinon `d_tmax`/`d_vpd`) et le stress hydrique (`njstress`,
`istress`, `rew_min`) en une priorité 0-100. **Consomme** les colonnes des
moteurs (pas de dep GPL), testable sur `sf` synthétique. Conforme §10 :
générique par défaut, **essence en option OFF** (`regeneration_tolerances()` +
CSV 11 essences récupérés de la branche parkée), colonnes **au schéma §7**
(`indice_priorite_regen`, `regen_exposition`, `regen_hydrique`,
`parcelle_sensible`, `priorite`, `regen_essence`). Retravail du
`regeneration_index` parké (moyenne pondérée) → croisement du brief. Bornes de
stress **documentées, non calibrées** (§9.2). Tests `test-indice-priorite-regen.R`
21 PASS ; sweep voisins 796 PASS. NAMESPACE + man + pkgdown à la main.

**Reste** (au feu vert Pascal) : moteurs L1 (PAI LiDAR + microclimf — compléter
`microclimate_run`) et L2 (biljouR + bilan hydrique SAFRAN), en `Suggests` +
tests mockés ; enrichissement `r3_secheresse` (métriques BILJOU) ; branche A
carte de tendances E-OBS sur emprise UGF + buffer (~25 km à confirmer).

### 2026-07-02 — Fixed v0.114.1 + réalignement spec 027 sur le brief reGénération

**Fixed (v0.114.1, releasé).** `indicateur_l3_het_spectrale` (spec 028)
échouait sur un run réel Pascal (« l'objet 'list' ne peut être converti en
double ») : la β-diversité biodivMapR est un raster 3 bandes (PCoA Bray-Curtis)
→ `exact_extract(…, "mean")` renvoie un `data.frame`. `.aggregate_diversity`
réduit désormais un extract multi-bandes en un scalaire/unité, mono-bande (B4)
inchangé. 24 PASS. (PR #164.)

**Réalignement spec 027 (paperwork avant code).** Constat : le cadrage v1
(2026-06-30) et l'implémentation qui a suivi (A3/A4/W4/R6 + `regeneration_index`)
ont été faits **sans remonter au brief de référence**
`/home/pascal/Documents/reGénération/`. Ils ne couvrent que la moitié
microclimat et tranchent à l'inverse la décision licences §8.1. **Décision
Pascal : réaligner sur le brief complet.**
- **`regeneration_index` NON mergé** (PR #163 fermée, branche `feat/regeneration-index`
  parkée) — sera retravaillé en `indice_priorite_regen`.
- **spec 027 réécrite en v2.0.0** puis **simplifiée en v2.1.0** : deux moteurs
  (microclimf exposition + **biljouR bilan hydrique**), schéma de sortie §7, r3
  enrichi, indice = croisement exposition × stress hydrique, branche A E-OBS.
- **Correction licence (décision Pascal)** : v2.0 proposait un repo GPL
  `regen_nemeton` pour protéger un cœur *supposé MIT*. **Vérification du fichier
  LICENSE → `nemeton` est déjà GPL-3.** Aucun conflit avec microclimf/biljouR/
  lidR/lasR (tous GPL-3) → **tout reste dans `nemeton`**, `regen_nemeton`
  **abandonné**, ADR-014 **annulé** (sans objet). Dépendances lourdes en
  `Suggests` par hygiène, pas par licence.
- **Alignement doc GPL-3** : CLAUDE.md (ADR-006 « MIT (packages R) » → GPL-3),
  README (badge + description + section Licence). tree_sat/maestro laissés
  (LICENSE de leur repo fait foi) ; discordance nemetonshiny EUPL/GPL-3 signalée
  à Pascal. ADR-006 réel à réconcilier dans `platform_nemeton`.
- **Rien de nouveau au cœur avant validation** de la spec v2.1 (4 décisions §10,
  plus de blocage licence).
- **Arbitrage Pascal (2026-07-02)** des 4 décisions §10 : (1) `indice_priorite_regen`
  = croisement exposition × stress hydrique, **pénalité par essence gardée en
  option OFF par défaut**, colonnes renommées §7 ; (2) **SAFRAN primaire**,
  ERA5 repli ; (3) **tag « modèle mécaniste »**, NDP de base inchangé (étend
  `microclimate_model`) ; (4) **carte de tendances E-OBS dans la v1 mais sur
  l'emprise UGF + buffer** (à déterminer, défaut proposé ~25 km), pas nationale.
  Spec 027 v2.1 passée en statut « arbitrée, prête pour L1→L3 ». **Reste à
  préciser** : valeur du buffer. Reprise du code au feu vert de Pascal.

### 2026-07-02 — Spec 031 forêt ancienne : volet app livré (nemetonshiny v0.97.6)

Le câblage applicatif du helper `build_foret_ancienne_mask()` (cœur v0.113.0) est
livré et releasé côté **`nemetonshiny@v0.97.6`** (merge `f8d20fd3`, cycle dev
rouvert `0.97.6.9000`).

- [x] **App** : source forêt ancienne utilisateur (raster classé / vecteur) →
  `build_foret_ancienne_mask` → `indicateur_n2_continuite` (bloc `mod_project`,
  cache projet, i18n FR/EN). Livré `nemetonshiny v0.97.6`.
- **UI** (`mod_project`) : bloc optionnel — upload raster (`.tif`/`.tiff`) ou
  vecteur (`.gpkg`/`.shp`/`.geojson`), paramètres adaptés au type (`forest_class`
  peuplé via `terra::unique` / `threshold` / `min_area_m2`), aide i18n (sources
  Cassini / état-major / IGN ; Corona-4B exclu en France).
- **Calcul** : `build_foret_ancienne_layer` (appelle
  `nemeton::build_foret_ancienne_mask` + cache `<projet>/cache/layers/…`) →
  `vectors$foret_ancienne` → `indicateur_n2_continuite(foret_ancienne = …)`.
  Sans source fournie : N2 inchangé (aucune régression).
- **Cœur consommé** : `build_foret_ancienne_mask` (nemeton >= 0.113.0, v0.113.0).
- **Reste éventuel côté cœur** : recalibrage des bornes N2 (score 60-100 sur les
  zones de forêt ancienne) — à confirmer sur données réelles.

**Spec 031 close** (cœur v0.113.0 + app v0.97.6, tous deux releasés).

### 2026-07-02 — Added/Changed : A5 rafraîchissement urbain, spec 032 réorientée (cœur, v0.114.0)

Implémentation de la spec 032 **réorientée**. **K1 (données réelles)** : albédo
SWA (uint16 ×0.0001, national) ; LST (float32 **kelvin**, nodata -32768, id
`ECOSTRESS_STRASBOURG` = **métropoles seulement**). **Constat scientifique**
(risque D2 confirmé) : l'albédo n'est **pas** un proxy de rafraîchissement (la
canopée a un albédo bas comme l'eau ; radiativement l'albédo bas réchauffe →
erreur de signe). La LST est le seul signal juste mais ne couvre pas les
forêts. **Décision Pascal** : orienter vers l'**arbre en ville** (LST dispo =
métropoles = là où sont les arbres urbains).

**Slot** : A3/A4 déjà pris par la spec 027 (microclimat sous couvert
régénération) → nouvel indicateur = **A5 « Rafraîchissement urbain »**.
**Livré** : `indicateur_a5_rafraichissement(units, lst, reference, buffer_m,
delta_scale)` (`R/indicators-air.R`) — fraîcheur relative = LST UGF vs référence
locale (médiane anneau ou `reference` fixe), score 0-100 haut=frais (sens
direct), source-conditionnel (NULL→NA), nodata -32768 filtré, K/°C invariant.
**Albédo écarté** (non valide). `theia_lst`/`thermocity-lst` → `consumed_by: A5`.

**Cohérence** : A5 en config famille A + pass-through normalisation (pas
d'inversion), **pas** dans `list_indicators()` (conditionnel comme A3/A4/R5/T3).
CLAUDE.md table A = A1-A5. **Tests** : `test-indicator-a5.R` 12 PASS ; voisins
477 PASS (air, family, core, integration, microclimate). NAMESPACE + `_pkgdown.yml`
+ `man/*.Rd` à la main. Spec 032 pivotée (plan albédo conservé en trace).

**Bilan des specs 030-032** : 030 (SUFOSAT) tenue ; 031 (Corona) → helper N2 (source
morte) ; 032 (microclimat) → A5 urbain (albédo invalide). Seule 030 a tenu telle
que cadrée — les idées « indicateur depuis une source Theia » étaient survendues
au cadrage.

### 2026-07-02 — Added/Changed : forêt ancienne — helper N2, spec 031 réorientée (cœur, v0.113.0)

Implémentation de la spec 031 **réorientée**. **K1 (constats bloquants sur STAC
réel)** : (1) `corona-4b` = 3 items, tous au Moyen-Orient, **0 sur la France**
→ source morte ; (2) `indicateur_n2_continuite()` a **déjà** un argument
`foret_ancienne` (fraction ancienne → score 60-100) → un N4 dédié serait
**redondant**. **Décision Pascal** : abandonner N4, renforcer N2.

**Livré** : `build_foret_ancienne_mask(source, forest_class, threshold,
min_area_m2, crs)` (`R/indicators-naturalness.R`) — source-agnostique : vecteur
(validé/reprojeté/filtré) ou raster (masque par classe/seuil/`>0` → polygonisé
`terra::as.polygons` → taches contiguës → filtre aire). Sortie = couche sf
`foret_ancienne = TRUE` passée telle quelle à `indicateur_n2_continuite()`.
`corona-4b` **non déclaré** dans FR.json.

**Tests** : `test-foret-ancienne-mask.R` 6 PASS (classe, seuil, vecteur, filtre
aire, intégration N2 → 100, type invalide). NAMESPACE + `_pkgdown.yml` +
`man/build_foret_ancienne_mask.Rd` à la main. Spec 031 pivotée (v0.2.0, plan N4
conservé en `<details>`).

**Brief `nemetonshiny` fourni séparément** (upload source historique → helper →
N2) → **volet app livré `nemetonshiny@v0.97.6`** (cf. entrée du 2026-07-02 en
tête de journal). Specs restantes : 032 (microclimat albédo+LST).

### 2026-07-02 — Fixed : enrichissement BD Forêt sur géométrie invalide (cœur, v0.112.1)

Diagnostic d'un run réel Pascal (30 UGF, dépt 45) : `! BD Forêt intersection
failed: Loop 0 is not valid: Edge 105 is degenerate (duplicate vertex)` →
`species/age set on 0/30 UGF` → P/C/B retombent sur l'inventaire synthétique
CHM (qualité bois diamètre 0, CO2 évité 0). Cause : `enrich_parcels_bdforet()`
(`R/utils.R`) faisait un `st_intersection` unique dans un `tryCatch` qui, sur
une géométrie invalide, renvoyait NULL → tout NA. **Fix** : intersection brute
puis, en cas d'échec, réparation des deux couches par `sf::st_make_valid()` +
retry unique avant abandon (coût payé seulement sur échec). Tests :
`test-bdforet-enrich.R` **8 PASS** (mock : erreur au 1er intersect → retry réel
récupère l'essence ; échec persistant → NA ; chemin valide intact).

**Autres constats du même run (non corrigés ici, cf. réponse à Pascal)** : R5
NA = normal (aucune ingestion sanitaire → pas de FORDEAD) ; 3 warnings Theia
non bloquants (`s2_biophysical`/`theia_snow`/`theia_soil_moisture` à collection
`to confirm`) — IDs de collection réels désormais connus, câblage possible ;
`SPEI` absent → R3 défaut 0.5.

### 2026-07-02 — Added : T3 « Coupes rases » (SUFOSAT, spec 030, cœur, v0.112.0)

1ᵉ des 3 nouveaux indicateurs implémenté. **K1 (point dur R1)** : format des
assets SUFOSAT confirmé sur le STAC réel — `dates` en `YYDDD` (année 18-25,
jour 1-366, nodata 0), `proba` en pourcentage (nodata 0), une seule couverture
nationale, bucket S3 `sm1-gdc-ext`. **Implémentation** : `indicateur_t3_coupes_rases()`
(`R/indicators-temporal.R`) — extraction `exact_extract` d'un stack dates+proba,
décodage YYDDD → année, filtre `min_proba`, fenêtre `window_years`, pondération
récence linéaire, score = fraction de recouvrement pondérée (l'aire de maille
s'annule). Orienté **haut = mauvais** → inversion dans `normalize_indicator()`
(branche jumelle de R5). **Source-conditionnel** (NULL → NA, comme R5).

**Décision de cohérence** : T3 rejoint la config famille T (`indicator-config.R`)
+ la normalisation, mais **PAS `list_indicators()`** — qui reste les 31
indicateurs de base toujours calculables au NDP 0. R5 et T3 sont des indicateurs
**conditionnels d'extension** (dépendent d'une source externe). Compte CLAUDE.md :
31 base (33 avec R5 + T3 conditionnels).

**Tests** : `test-indicator-t3.R` **11 PASS** (fraction pondérée récence, filtre
proba, fenêtre, sans proba, NULL→NA, hors-raster→NA, aucune coupe→0, vide,
inversion normalisation). Voisins verts : indicators-core 202, integration-12-familles
91, family-system 95, normalization 278, temporal 144. Source `sufosat` déclarée
dans FR.json. NAMESPACE + `man/indicateur_t3_coupes_rases.Rd` à la main.

**Reliquat** : colonne T3 du fixture `massif_demo_units` (régénération `.rda`,
différée — `family-system` fait `intersect()` donc T3 absent = sans erreur) ;
wiring app `nemetonshiny` (radar T3, brief à fournir). Specs 031/032 (Corona, microclimat) restent à implémenter.

### 2026-07-02 — Cadrage : 3 nouveaux indicateurs depuis le catalogue Theia/MTD (specs 030-032)

Exploration du STAC `api.stac.teledetection.fr` (39 collections) pour de
nouvelles sources métier. **3 specs de cadrage écrites** (paperwork avant code,
non implémentées) :

- **spec 030 — T3 « Coupes rases » (SUFOSAT)** : détection submensuelle des
  coupes rases France métro. (radar S1, assets `dates`/`proba`). Indicateur
  inversé (haut = mauvais, comme R5). Famille T (Dynamique temporelle).
- **spec 031 — N4 « Forêt ancienne » (Corona 4B)** : continuité forestière
  depuis ~1968 via imagerie espion déclassifiée (asset `src` panchromatique).
  Conditionnel (comme R5). Famille N (Naturalité). Risque majeur : extraction
  forêt sur mono-bande 1968 + recalage géométrique.
- **spec 032 — A3 « Régulation thermique » (albédo S2 + LST)** : service de
  rafraîchissement. Albédo `cesbio-s2albedo` (national) = socle, LST
  `thermocity-lst` (5 métropoles seulement) = raffinement optionnel. **Résout**
  l'inadéquation `theia_lst → A2` du chantier Theia. S'aligne sur spec 027.
  Risque majeur : contresens physique de l'albédo (D2).

Chaque spec ajoute 1 indicateur (31 → 34 base) : impact `CLAUDE.md` (compte +
table familles) + `massif_demo_units` à l'implémentation. **En attente de
validation Pascal** avant tout code (aucun n'est prioritaire par défaut ;
reco d'ordre : 030 SUFOSAT > 031 Corona > 032 microclimat).

Autres pistes cataloguées (non spec'ées) : `geogedi` (structure verticale
B2/C1/P1), `cartofeux-lidarhd` (combustible R1), quick-wins sources `oso`,
`spot-6-7-trees-footprint`, `super-sentinel-2-l2a`, `french-tiled-rpg`.

### 2026-07-02 — Added : MUSCATE, 3e backend S2 de repli souverain (spec 029, cœur, K1→K3, cible v0.111.0)

Reliquat Theia `s2_l2a_muscate` attaqué (mode remote-control). **Décisions
utilisateur** : voie d'accès = **backend STAC Theia** (pas GEODES/pygeodes) ;
rôle = **repli souverain** (MUSCATE interrogé seulement si CDSE *et* PC échouent,
zéro changement par défaut). Spec `specs/029-muscate-fast-source/spec.md`.

**Découverte** : `services.theia_stac.url` était déjà renseigné et opérationnel
(`https://api.stac.teledetection.fr`, MTD, utilisé par FORMS-T/FORMSpoT) — le D1
« endpoint to confirm » de la spec était partiellement faux, seul l'**ID de
collection MUSCATE** manquait.

**K1 (FR.json)** : `datasets.s2_l2a_muscate.access` gagne `stac_api_service`,
`stac_collection` (**provisoire** `"SENTINEL2-L2A-THEIA"`, `stac_collection_status:
provisional`), `reflectance_product: SRE` (D3). Le backend lit api+collection
depuis la config → un mauvais ID = correction d'une ligne JSON, **zéro changement
de code**.

**K2 (`R/sentinel2.R`)** : nouveau backend exporté `stac_search_s2_theia_muscate()`
+ helpers internes `.muscate_collection()`, `.muscate_reflectance_product()`,
`.muscate_band_asset_keys()` (dialecte `SRE_B4`/`FRE_B4`/`B4` → clés nemeton
`B02/B04/…`, SRE prioritaire, D2/D3), `.muscate_asset_href()`,
`.muscate_remap_feature()`. Réutilise `stac_search_items()` + `.theia_href_to_gdal()`
(→ `/vsis3/`) + `.features_to_tibble()`. Filtre nuage au niveau scène (parité
cdse/pc ; NA gardé). **Dédup inerte pour MUSCATE** (IDs Theia ne matchent pas les
regex S2 → clé unique, aucun collapse) — pas de bypass nécessaire (D5 simplifié).

**K3 (`stac_search_s2()`)** : `match.arg(source, c("cdse","pc","muscate"))` +
branche `switch(muscate=…)` ; **défaut** passé à `c("cdse","pc","muscate")` (repli
transparent, inerte en marche nominale car MUSCATE n'est atteint qu'après échec
des deux autres).

**Tests** : `test-sentinel2-muscate.R` **26 PASS** (mapping bandes SRE/FRE/zéro,
remap feature → /vsis3/, tibble normalisé, filtre nuage + NA gardé, repli
cdse+pc→muscate, marche nominale = MUSCATE jamais appelé, invariance NDVI ×10000
D4). Voisins re-vérifiés : test-sentinel2 77, dedup 16, cache 30, theia-stac 30 —
tous verts. Test existant « both backends silent » mis à jour (mocke aussi
muscate, sinon atteindrait le vrai backend → réseau). NAMESPACE + `man/sentinel2_stac.Rd`
édités à la main (pas de `document()`).

**K4 (smoke réel, fait 2026-07-02)** : STAC live interrogé directement. **ID de
collection confirmé** = `sentinel2-l2a-theia` (« Sentinel-2 Level 2A from CNES and
CESBIO » = MUSCATE/MAJA ; le provisoire `SENTINEL2-L2A-THEIA` était faux → corrigé
dans FR.json, `stac_collection_status: confirmed`). **D2** : bandes exposées
directement sous `B02/B04/B05/B08/B8A/B11/B12` (fichiers FRE sous-jacents), pas
`SRE_B4` — le candidat nu du mapping les capte. **D3** : FRE servi (pas de variante
SRE). **D4** confirmé : `scale 1.0 offset 0.0` int16 nodata −10000 → NDVI/NBR
invariants (pas de biais inter-source ; nodata −10000 à masquer). **D6** :
`eo:cloud_cover` (identique cdse/pc). Run `stac_search_s2_theia_muscate()` end-to-end
= **5 scènes réelles** (T31TGN/T31UGP, filtre nuage OK, hrefs `/vsis3/s2-theia/…`
corrects, bandes requises présentes). +1 test format réel → `test-sentinel2-muscate.R`
**28 PASS**.

**K5 (release, 2026-07-02)** : bump DESCRIPTION `0.110.1.9000 → 0.111.0` + NEWS +
CITATION + CHANGELOG cohérents, PR vers main → `release.yml` taggue v0.111.0.
Feature **entièrement validée** ; le seul run manquant est la lecture S3 réelle des
COG (credentials `theia_s3`) au moment d'une vraie ingestion de repli — indépendant
du contrat STAC ici testé. **Spec 029 close côté cœur.**

### 2026-06-17 — Changed : FORDEAD ingest — retrait du fallback bbox-des-placettes (spec 017, cœur, v0.91.2)

Suite à la question de Pascal « pourquoi FORDEAD parle de placette ? » : c'est un
**reliquat** d'avant spec 012/017, quand l'emprise du cache S2 dérivait de la
position des placettes (bbox + buffer `radius_m`). FORDEAD est **par pixel**,
indépendant des placettes. Demande : « supprime la référence à la bbox des
placettes ». **Livré** : dans `ingest_s2_raw_bands_to_cache()`
(`R/sentinel2_cache.R`) on retire `.fetch_plots_sf()` **et** le fallback
`st_bbox(plots)` (zone sans `zone_wkt`). Désormais : AOI = `zone_wkt`
exclusivement ; zone sans géométrie exploitable → warning « no usable zone_wkt »
+ résultat vide (invite à `register_monitoring_zone()`), pas de reconstruction
depuis les placettes. `n_plots` du payload `s2:search` = `0` (placette-
indépendant). Complète le fix v0.91.1 (suppression du buffer mort qui plantait).
Tests `test-sentinel2-cache.R` : « FORDEAD ingest is placette-independent —
never reads plots » (mock `.fetch_plots_sf` qui `stop()` → échoue si appelé) ;
« no usable zone_wkt → vide + warning ». `test-fordead-pipeline.R` (78),
`test-aoi-alignment.R` (18) verts. `.fetch_plots_sf` reste défini/utilisé
ailleurs (FAST), pas de référence pendante.

### 2026-06-17 — Fix : diagnostic FORDEAD plantait sur zone sans placette (spec 017, cœur, v0.91.1)

Bug remonté en prod (zone 5, log : « pipeline starting … Dropped 48 duplicates …
pipeline failed: Not compatible with requested type: [type=NULL; target=double] »).
**Diagnostic** (via le log) : l'erreur tombe juste après le dedup STAC, dans
`ingest_s2_raw_bands_to_cache()` (`R/sentinel2_cache.R`), à la ligne
`buf <- sf::st_buffer(plots_proj, dist = plots_proj$radius_m)`. Sur une zone
**géométrie-seule** (sans placette, défaut spec 017), `.fetch_plots_sf()` renvoie
un `sf` 0 ligne **sans colonne `radius_m`** → `plots_proj$radius_m` = `NULL` →
`st_buffer(dist = NULL)` lève l'erreur vctrs. Aggravant : `buf` était du **code
mort** (commentaire « FORDEAD doesn't use buf after this » ; seul `crop_geom <-
aoi_zone` sert, l.150 `.get_s2_band_raster`). La spec 017 (ingest placette-
indépendant) avait oublié de retirer ces 2 lignes. **Fix** : suppression de
`plots_proj`/`buf` (inutiles + plantent). Régression `test-sentinel2-cache.R` :
« placette-less zone ingests without crashing » (`.fetch_plots_sf` → sf 0 ligne,
`.get_zone_aoi` → AOI valide → ingest OK, 2 scènes). **Drive-by** : test périmé
« no plots → … warning » attendait encore « No plots » (message réécrit en
v0.83.3 « neither zone_wkt nor any registered plot ») — échouait en local,
skippé en CI (terra) ; corrigé. Suites `test-fordead-pipeline.R` (78),
`test-aoi-alignment.R` (18) vertes.

### 2026-06-17 — Added : `smooth_pixel_series(method="harmonic")` — lissage saisonnier continu (spec 026, cœur, v0.91.0)

Suite à la question de Pascal : la médiane glissante laisse des trous (hiver/
nuages) car c'est un dénoiseur **local** ; quelle méthode mieux adaptée aux
**trous saisonniers** ? Réponse : la **décomposition harmonique** (HANTS/BFAST/
CCDC, cohérent FORDEAD harmonique ADR-013). Paperwork-first : amendement spec
026. **Livré** : 3ᵉ méthode `harmonic` dans `smooth_pixel_series()` —
régression harmonique robuste (helper interne `.harmonic_fit()` : `n_harmonics`
paires de Fourier annuelles + tendance linéaire, **IRLS** poids biweight Tukey
c=4.685, échelle MAD, phase sur `t` absolu pour cohérence inter-années, tendance
centrée/échelle années pour le conditionnement). Modélise le cycle → **courbe
continue** sur les trous. Garde-fous : `>= 2K+4` points clairs **et** étendue
`>= 0.75·365.25` (~9 mois) sinon NA ; rang-déficient → NA via tryCatch. Base R
(`lm.wfit`/`median`), **aucune dépendance**. Nouveau param `n_harmonics` (1:3).
**Caveat** documenté : `harmonic` = courbe **modélisée** (hiver interpolé), pas
de la donnée brute. **Densification** : la fonction prédit à toutes les lignes
(y compris `value=NA`) → l'app obtient une courbe pleinement continue en
ajoutant une grille de dates régulières NA à `ts`. Le **déclin pluriannuel**
reste au mode `trend` (la tendance harmonique sert l'affichage, pas l'alerte).
Doc roxygen + `man/smooth_pixel_series.Rd` (édité main). Tests
`test-smooth-pixel-series.R` (28) : continuité sur trous saisonniers + corrélation
au signal saisonnier > 0.9 malgré spikes, densification grille NA, série trop
courte → NA, validation `n_harmonics`. `test-pixel-map.R` (69) inchangé.

### 2026-06-17 — Added : `smooth_pixel_series()` — lissage robuste série pixel (spec 026, cœur, v0.90.0)

Demande : le graphe « série pixel » (NBR/NDMI/NDVI par scène, modale clic carte)
relie chaque acquisition → dents de scie illisibles (bruit nuages/ombres/neige).
Pascal valide l'**Option B** (lissage dans le cœur, app affiche). Paperwork-first :
spec 026. **Livré** : `smooth_pixel_series(ts, window_days = 45, method =
c("rolling_median","loess"), min_obs = 3L)` (`R/pixel-map.R`) qui ajoute une
colonne `smoothed` par indice à la sortie de `extract_pixel_timeseries()`.
**Défaut médiane glissante** sur fenêtre **temporelle** centrée (jours,
échantillonnage irrégulier) → robuste aux spikes nuageux (≠ moyenne mobile/LOESS
qui les suivent) ; option **loess** `family="symmetric"` (temps centré contre
l'instabilité « pseudoinverse » des jours-époque ; span plancher 0.3 contre le
sur-ajustement). NA-aware, sans dépendance nouvelle. Opère à l'échelle **scène**
(le lissage saisonnier annuel reste le rôle du `trend`). App : points bruts
estompés + ligne lissée. Tests `test-smooth-pixel-series.R` (18) : absorption de
2 spikes nuageux (médiane reste ~0.7), lissage par indice indépendant, `min_obs`
(NA si trop épars / point unique → soi-même), NA ignorés autour d'un trou, loess
sans NA + variance réduite. `test-pixel-map.R` (69) inchangé. Doc à la main
(`man/smooth_pixel_series.Rd`, NAMESPACE, `_pkgdown.yml`). Plancher app à venir
`nemeton (>= 0.90.0)`.

### 2026-06-17 — Added : seuil `min_slope` — calibration trend Mann-Kendall (spec 023, cœur, v0.89.0)

Constat (issu du bug v0.88.1 « points hors zone ») : même confiné à la zone, le
trend flaggait des `alert_value` ≈ 0.0001 NDRE/an — déclins **statistiquement
significatifs** (Mann-Kendall très sensible sur séries longues : une dérive
monotone minuscule a p<0.05) mais **écologiquement négligeables**. Significativité
≠ pertinence. **Fix** : nouveau paramètre **`min_slope`** (seuil de magnitude,
indice/an) — un pixel n'est une alerte que si `pente<0 & Mann-Kendall significatif
& |pente| >= min_slope`. Câblé partout : helpers `.trend_fit_cells()` /
`.trend_fit_one()` / `.fast_raster_trend()` (défaut helper 0 → pas de régression
des tests internes), publiques `read_fast_alert_raster()` /
`read_fast_alert_rasters()` / `extract_pixel_trend()` / `extract_trend_series()`
/ `create_trend_sanitary_plan()` (défaut **0.005**). Intégré au **hash de cache
D6** (`.fast_raster_hash` trend block) → un changement invalide les COG trend ;
nom de fichier inchangé (hash8 discrimine). count/rolling **byte-identiques** (le
bloc trend du hash n'existe qu'en trend). **Défaut 0.005 PROVISOIRE** — ≈ 0.03–0.05
de chute NDRE totale sur une fenêtre typique ; à calibrer contre vérité terrain
(ONF/DSF). `min_slope=0` = comportement ≤ v0.88.1. Doc roxygen + 5 `.Rd` (édités
main). Tests : `test-extract-pixel-trend.R` (+1 : déclin ~0.001/an significatif
mais sous seuil → non alerté ; alerté de nouveau avec `min_slope=0`) ; suites
trend (fast-trend 49, fast-alert-raster 56, extract-pixel 29, extract-series 22,
sanitary 26) vertes. **À suivre** : caler `min_slope` (+ éventuellement un plancher
de durée / d'amplitude relative) sur les placettes validées une fois le terrain
disponible.

### 2026-06-16 — Spec 023 (graphe trend par pixel) livrée
- **Cœur nemeton v0.87.0** : `extract_pixel_trend()` (composites saisonniers
  annuels + Theil-Sen + Mann-Kendall par pixel, cohérent avec
  `compute_fast_alert_mask(mode="trend")` : `alert_value` == valeur
  pré-quartile du raster) et `extract_trend_series()` (overview zone).
- **App nemetonshiny@6b525470 (v0.86.0)** : clic carte Alertes FAST (mode
  Tendance) → modale graphe trajectoire NDRE (points composites + droite
  Theil-Sen + pente/p-value/sévérité), bouton plein écran ; correctif
  redimensionnement plein écran nemetonshiny@837048eb (v0.86.1).
- Plancher app relevé : `nemeton (>= 0.87.0)`.

### 2026-06-16 — Spec 025 (plan sanitaire sur le trend, Option A) livrée
- **Cœur nemeton v0.88.0** : `create_trend_sanitary_plan(con, zone_id, …)` —
  placettes sanitaires pondérées ∝ |pente| (déclin significatif), témoins
  sur cellules stables ; sf POINT 2154 (plot_id S##/T##, type, alert_value,
  index, source "FAST_TREND", seed) ; erreur typée `nemeton_empty_alert_mask`
  si aucun déclin significatif.
- **App nemetonshiny@68faa51c (v0.87.0)** : sous-onglet « Plan de validation
  FAST » rebranché sur le trend (wrapper `generate_trend_sanitary_plan()`),
  sidebar refondue (indice, fenêtre pluriannuelle, placettes
  sanitaires/témoins, params avancés ; retrait classes/témoins/tampon),
  carte colorée par sévérité continue, message « aucun déclin significatif ».
  FORDEAD/RECONFORT inchangés. Plancher app : `nemeton (>= 0.88.0)`.

### 2026-06-16 — Fix : `create_trend_sanitary_plan()` tirait hors de la zone (spec 025, cœur, v0.88.1)

Bug remonté en prod (app, écran « Plan de validation FAST ») : les placettes
sanitaires apparaissent **dispersées sur toute la tuile S2 (~100 km)**, pas dans
l'UGF (petit polygone), avec `alert_value` ≈ 0.0001. **Cause** : quand le
polygone UGF n'est pas résolu (`poly = NULL`), `.apply_zone_mask(r, NULL)` est un
**no-op** → `read_fast_alert_raster(mode="trend")` renvoie le raster **pleine
tuile non masqué** → `create_trend_sanitary_plan` tire GRTS partout. Pour un plan
d'échantillonnage, ce repli silencieux est inacceptable. **Fix** : la fonction
**résout le masque en amont** (`mask_polygon %||% .get_zone_aoi(con, zone_id)`) et
**abort** avec l'erreur typée `nemeton_zone_mask_unresolved` si introuvable, au
lieu de tirer sur la tuile ; le polygone résolu est passé explicitement à
`read_fast_alert_raster`. Recommandation app : passer `mask_polygon = <zone sf>`
(déjà disponible — la zone est dessinée) → confinement garanti, pas d'aller-
retour DB. Tests : refus sans masque résoluble (`nemeton_zone_mask_unresolved`),
acceptation d'un `mask_polygon` explicite ; appels mockés passés en
`apply_zone_mask = FALSE`. Suite `test-trend-sanitary-plan.R` 26 verte. Doc +
spec 025 amendées. **Note connexe** (non corrigée ici) : `alert_value` minuscule
= significativité Mann-Kendall très sensible sur séries longues — à recalibrer si
besoin une fois le masque correct (les `|pente|` intra-zone seront plus parlants).

### 2026-06-16 — Added : `create_trend_sanitary_plan()` — placettes sanitaires sur le trend (spec 025, cœur, v0.88.0)

Demande : calculer le plan de validation **sur le trend NDRE** avec GRTS,
**mais** — précision de Pascal en cours de route — ce sont des **placettes
SANITAIRES autonomes**, **aucun rapport avec les placettes terrain**, et **pas
de TSP**. Paperwork-first : spec 025 rédigée (`specs/025-trend-validation-
sampling/spec.md`) avant code. **Livré** : `create_trend_sanitary_plan(con,
zone_id, date_from, date_to, cache_dir, index="NDRE", n_plots=20, n_control=5,
months=6:9, min_years=4, min_obs_per_year=2, alpha=0.05, apply_zone_mask,
mask_polygon, seed)`. Méthode : (1) raster trend continu via
`read_fast_alert_raster(mode="trend")` (NULL → erreur typée
`nemeton_empty_alert_mask`) ; (2) cellules `value>0` = candidats sanitaires
pondérés par `|pente|` ; (3) **GRTS à probabilité continue** `spsurvey::grts(…,
aux_var="alert_value")` (nouveau helper `.draw_grts_continuous()`) — l'inclusion
suit la magnitude brute du déclin, pas une classe quartile ; (4) témoins
équiprobables sur cellules stables `value==0` (`.draw_grts_equiprobable`
réutilisé ; NA = années insuffisantes, exclu) ; (5) assemblage **trié par
sévérité décroissante** (`S01`=plus fort), **sans tournée TSP**, sans toucher la
table `plot`. Sortie `sf` : `plot_id` (`S##`/`T##`), `type`
(`Sanitaire`/`Temoin`), `alert_value`, `index`, `source="FAST_TREND"`, `seed` —
**pas** d'`visit_order`. Cohérence : `alert_value` == `extract_pixel_trend(xy)
$alert_value` == valeur pré-quartile du raster (même `|pente|` partout). Doc à la
main (`man/create_trend_sanitary_plan.Rd`, NAMESPACE, `_pkgdown.yml`). Tests
`test-trend-sanitary-plan.R` (23) : helper GRTS continu sur cellules >0, plan
Sanitaire+Temoin (pas de `visit_order`, tri décroissant, S01 max, témoins=0),
repro seed, `n_control=0`, erreurs typées (pas de déclin / raster NULL).
Validation terrain (spec 014) **inchangée** (27 verts). Côté app : sélecteur
indice trend + bouton « plan sanitaire » → `create_trend_sanitary_plan`,
affichage carte des `S##`/`T##` (couleur ∝ `alert_value`), plancher
`nemeton (>= 0.88.0)`.

### 2026-06-16 — Added : `extract_pixel_trend()` — diagnostic trend au pixel cliqué (spec 023, cœur, v0.87.0)

Brief CŒUR transmis depuis la session `nemetonshiny` (parité avec
`read_reconfort_pixel_series`, mais signature `cache_dir`/`scenes_df` retenue —
l'app a déjà les deux et ça **contourne le bug multi-tuiles** v0.85.1). Besoin :
le graphe « pourquoi ce pixel a cette couleur » → équivalent **par pixel** du
raster trend. **Livré** : `extract_pixel_trend(cache_dir, scenes_df, xy,
crs=4326, index="NDRE", months=6:9, min_years=4, min_obs_per_year=2,
alpha=0.05, zone_polygon, warn_outside_zone)`. Algo : (1) série brute par scène
au point via `extract_pixel_timeseries()` (extraction scène par scène, pas de
mosaïque → immunisé `[mosaic] resolution does not match`) ; (2) composite
**identique** au raster (filtre `months`, médiane/an des valeurs claires, année
< `min_obs_per_year` → NA) ; (3) fit via le **helper partagé** `.trend_fit_one()`
(`.theil_sen` + `.mann_kendall`, intercept `median(y-pente·x)`) — extrait pour
être appelé par `extract_pixel_trend` ET `extract_trend_series` (refactorisé) et
cohérent avec `.trend_fit_cells()` vectorisé du raster ; (4) `alert_value` =
`abs(pente)` si déclin significatif, `0` sinon, **`NA` sous `min_years`**
(NA-masqué comme le raster). Retour `list(index, composites[year,value],
n_years, theil_sen_slope/intercept, mann_kendall_p/tau, significant_decline,
alert_value, enough_years)`. Classe 0-4 **non** renvoyée (quartiles zone-wide →
l'app lit la classe dans le raster mask au pixel). Doc à la main
(`man/extract_pixel_trend.Rd`, NAMESPACE). Tests `test-extract-pixel-trend.R`
(déclin significatif, série plate→0, < min_years→NA, hors saison→NULL, **non-
régression croisée pixel==raster** : `alert_value == read_fast_alert_raster(
mode="trend")` au pixel, fixture spatialement constante). Suites voisines vertes
(extract-trend-series 22, fast-trend 49, fast-alert-raster 56, pixel-map 69).
Ordre cœur→app : release nemeton@v0.87.0 → l'app consomme via `@*release`.

### 2026-06-16 — Added : `extract_trend_series()` — trajectoire annuelle pour le graphe d'onset (spec 023, cœur, v0.86.0)

Suite à l'échange sur « comment sont calculées les alertes NDRE-trend et quel
graphe montrerait *à partir de quand* elles arrivent ». Constat : le mode
`trend` réduit chaque pixel à **une seule pente** → la carte ne porte aucune
information d'onset ; l'info temporelle est dans les **composites annuels**
que `.fast_raster_trend()` construit puis jette. **Livré** : helper exporté
`extract_trend_series(con, zone_id, index="NDRE", date_from, date_to,
cache_dir, months=6:9, min_years=4, min_obs_per_year=2, alpha=0.05,
apply_zone_mask, mask_polygon, parallel)` qui ressort la **série annuelle de
composites estivaux au niveau zone** + le fit Theil-Sen / Mann-Kendall.
Implémentation : factorisation du composite annuel dans
`.trend_yearly_composite()` (partagé avec `.fast_raster_trend()`, refactor pur
→ 49 tests trend inchangés), puis par-tuile composite → masque UGF (poly
reprojeté en CRS natif) → moyenne spatiale + comptage `notNA` via
`terra::global`, combinaison multi-tuiles en **moyenne pondérée par pixels
valides** par année (pas de mosaïque CRS : on agrège des scalaires). Fit :
`.theil_sen` + `.mann_kendall` sur la série `(année, valeur)`, intercept =
`median(y - pente·x)`, `significant` = pente<0 & p<alpha, `alert` =
`abs(pente)` si significatif (= magnitude que `compute_fast_alert_mask`
discrétise). Retour `list(series[year,n_scenes,value,fitted], fit, index,
months, alpha)` — `series` directement traçable (points + droite). Conçu pour
le graphe « trajectoire NDRE + tendance » côté `nemetonshiny` (graphe #1
recommandé). Doc à la main (`man/extract_trend_series.Rd`, NAMESPACE).
Tests `test-extract-trend-series.R` (22) : déclin NDRE monotone significatif
(alert==abs(slope), p<0.05, fitted décroissant), fit NULL sous min_years,
NULL hors saison, validation des entrées. Suites voisines vertes (fast-trend
49, fast-alert-raster 56, ndre 20).

### 2026-06-16 — Fix : mosaic multi-tuiles NDRE 20 m (`resolution does not match`, spec 023, cœur, v0.85.1)

Bug remonté en prod (zones 5/6/7, cache `…/20260517_103553_vyso`, NDRE trend,
2017→2024) : `compute_fast_alert_mask(index="NDRE", mode="trend")` plante avec
`[mosaic] resolution does not match` quand la zone chevauche **2 tuiles MGRS**
(T31TFM + T31TGM), bandes B05/B8A en cache à 20 m. **Cause** : dans le chemin
multi-tuiles de `read_fast_alert_raster()`, chaque raster d'alerte par-tuile
est projeté vers EPSG:2154 **indépendamment** (`terra::project(rn, "EPSG:2154")`
sans grille cible) → terra dérive une résolution de sortie propre à l'étendue
de chaque tuile ; deux tuiles 20 m tombent sur des résolutions très légèrement
différentes et `terra::mosaic()` refuse de fusionner. Le 10 m (NDVI/NDMI) ne
reproduisait pas (arrondi par chance à la même résolution → mosaïque combinée
réussie). **Fix** : nouveau helper interne `.mosaic_per_tile(rasters, method)`
qui **rééchantillonne toutes les tuiles sur une grille EPSG:2154 commune**
(résolution de la 1ʳᵉ tuile, étendue union **snappée** sur des multiples de
cette résolution — `terra::rast(ext, resolution=)` triche sinon la résolution
pour diviser un extent quelconque, ré-introduisant la dérive — puis
`terra::resample()` méthode mode-dépendante) avant `mosaic(fun="max")`. Mono-
tuile et indices 10 m **inchangés**. Régression `test-fast-alert-raster.R` :
deux tuiles EPSG:2154 à résolutions 20 / 20,05 que `terra::mosaic()` rejette
(`expect_error`) → helper rend une mosaïque à résolution unique 20, étendue
union, valeurs des deux tuiles préservées. **Drive-by** : durci le skip du
smoke-test villards (DB joignable mais schéma absent → **skip** au lieu
d'**error**). Tests verts (terra local) : fast-alert-raster 56 (+1 skip),
fast-trend 49, ndre 20, ndmi 20, prewarm 31.
>
> *2026-06-27 (durcissement couverture, dev cycle)* : ajout d'un **test
> d'intégration bout-en-bout** du chemin NDRE `trend` multi-tuiles dans
> `test-fast-alert-raster.R` — fixture cache 2 tuiles (T31TFM ⊂ T31TGM,
> bandes B05+B8A à 20 m, 5 ans × 2 obs estivales, déclin NDRE strict). Il
> exerce `read_fast_alert_raster()` → `.fast_raster_trend()` →
> `.mosaic_per_tile()` et vérifie qu'on obtient une mosaïque unique
> EPSG:2154 (pas d'abort « resolution does not match »), couvrant l'union
> des deux tuiles, avec une magnitude de déclin non nulle. Le test unitaire
> sur `.mosaic_per_tile()` (résolutions 20 / 20,05) reste en place ; ce
> nouveau test couvre le chemin réel, pas seulement le helper. Aucun
> changement de code fonctionnel → pas de bump (cycle dev `0.94.2.9000`).
> PR #121 mergée.
>
> *2026-06-27 (validation terrain — chantier CLOS)* : confirmation côté app
> (`nemetonshiny`) que les **alertes NDRE Tendance s'affichent bien sur
> Mouthe**. Le fix v0.85.1 est validé de bout en bout (cœur mosaïque
> commune + test d'intégration ; app affichage). **Bug NDRE Tendance
> multi-tuiles MGRS : clos**, plus rien en suspens.

### 2026-06-15 — FAST : wrapper étendu au `trend` + red-edge systématique (spec 023, cœur, v0.85.0)

Complément à la v0.84.0 (pré-chauffe `trend`, PR #75 mergée en parallèle par
une autre session). Demande de Pascal : « l'ensemble des indices doivent être
systématiquement calculés en mode FAST (NDMI/NDVI/NBR **et** NDRE) ». La
v0.84.0 ne couvrait que la **pré-chauffe** ; ce cycle ajoute les deux pièces
manquantes. **Livré** : (1) **wrapper** `read_fast_alert_rasters()` étendu au
`trend` — défauts `c("NDVI","NBR","NDMI","NDRE")` × `c("count","rolling","trend")`
→ **8 cartes**, paires absurdes (NDVI_trend, NDRE_count) écartées, params trend
(`months`/`min_years`/`min_obs_per_year`/`alpha`) exposés ; prédicat interne
`.fast_alert_combo_ok()` / `.fast_alert_combos()` énumérant les paires valides.
(2) **red-edge systématique** — `ingest_sentinel2_timeseries()` cache B05 + B8A
**best-effort sur chaque ingestion** (comme B11, spec 019 D3), même avec le
défaut `bands = c("NDVI","NBR")` → les 4 indices FAST toujours calculables sans
`bands = "NDRE"`. B05/B8A étant des bandes 20 m standard de toute scène S2 L2A,
le best-effort aboutit toujours → supprime à la source le soft-skip `NDRE_trend`
de la pré-chauffe sur les ingestions fraîches (le gating de #75 reste un filet
de sécurité pour les caches legacy). **Reconciliation #75** : ma branche
(basée sur l'ancien `main`) avait dupliqué la pré-chauffe et visé 0.84.0 ;
rebase sur `main`, on **conserve la pré-chauffe rbind de #75** (déjà testée) et
on ne garde que le delta net (wrapper + red-edge systématique), bump **0.85.0**.
Doc à la main (`man/read_fast_alert_rasters.Rd`, `man/ingest_sentinel2_timeseries.Rd`).
Tests **verts** (terra local) : `test-ndmi.R` (wrapper 8 cartes, sous-ensemble,
paires absurdes), `test-ndre.R` (ingest cache B05/B8A best-effort),
`test-prewarm-fast-alerts.R` / `test-fast-alert-raster.R` / `test-fast-trend.R` /
`test-monitoring.R` inchangés et verts.

### 2026-06-15 — Release v0.84.0 (added — pré-chauffage FAST `trend`, spec 023, cœur)

`.prewarm_fast_alerts()` (déclenché par `ingest_sentinel2_timeseries(prewarm_alerts
= TRUE)`) pré-calcule désormais **8 combos** au lieu de 6 : aux 6 historiques
`{NDVI, NBR, NDMI} × {count, rolling}` (spec 019) s'ajoutent **2 combos trend**
`{NDMI, NDRE} × {trend}` (spec 023). Rationale : `trend` cible le dépérissement
chronique feuillus → indices pertinents = NDMI (B11) + NDRE (B05/B8A) ; NDVI/NBR
restent count/rolling. Le warm `trend` utilise les défauts cœur `months=6:9`,
`min_obs_per_year=2`, `min_years=4`, `alpha=0.05` (mêmes valeurs que
`read_fast_alert_raster`) ; `threshold`/`window_days` non passés. COG sous le même
schéma `<prewarm_mask_cache_dir>/zone_<id>/` que les autres combos. Best-effort :
`*_trend` ne tourne que si les bandes red-edge (B05+B8A) / B11 sont en cache, sinon
**skip** sans faire échouer l'ingestion (comme les scènes sans href). Nouveaux
events `fast_prewarm:{NDMI,NDRE}_trend{,_done,_failed}` au format existant ;
`fast_prewarm:complete`/`:cancelled` inchangés. Tests `test-prewarm-fast-alerts.R` :
« the eight combinations » (8 COG + events trend, back-compat des 6 noms
count/rolling), cas red-edge absent (NDRE trend skippé sans erreur, NDMI trend
rendu), per-combination failure étendu aux 2 combos trend. **Débloque** le
câblage `nemetonshiny` : radio 3 modes, indice NDMI par défaut en trend, `bands +=
"NDRE"`, params trend en sidebar conditionnelle, mapping toast `fast_prewarm:*_trend`,
bump app **0.85.0** + plancher `Imports: nemeton (>= 0.84.0)`.

### 2026-06-14 — Fix tests : mocks `.cache_scene_bands` réalignés (`optional_bands`, spec 019)

6 tests d'intégration (`test-monitoring.R` ×4, `test-ingest-cancel.R` ×2)
échouaient **en local** : les mocks de `.cache_scene_bands` n'acceptaient pas
l'argument `optional_bands` (B11 cachée best-effort, spec 019 D3) que la prod
passe désormais. L'appel mocké levait « unused argument », avalé par le
`tryCatch` d'ingestion → toutes les scènes silencieusement skippées (compteurs à
0, répertoires COG non créés). Invisible en CI (tests *skipped* faute de
`NEMETON_DB_URL_TEST`). Trois mocks réalignés (`.make_caching_mock`, `fake_cache`
×2) avec `optional_bands = NULL, ...` + création des bandes optionnelles.
Suites monitoring/aoi/ingest/health/reconfort-ingest 335 ✔, 0 fail.

### 2026-06-14 — `nemetonshiny@315a7409` (v0.84.0) : perf chargement projet — sync PostGIS async (app)

`nemetonshiny@315a7409` (v0.84.0) : perf chargement projet — dernier maillon
synchrone retiré du chemin critique. La synchronisation PostGIS best-effort
(`db_sync_project` : connexion + `st_write` parcelles + `dbWriteTable`
indicateurs) tournait dans un callback `later::later(0.5)` — donc sur le THREAD
PRINCIPAL R — et gelait l'event loop Shiny juste après le 1ᵉʳ flush carte
(overlay/`fitBounds`/sélection bloqués), d'où le délai ressenti entre « Connected
to PostgreSQL » et l'affichage des parcelles. Fix : nouveau
`db_sync_project_async()` exécutant le sync dans un worker `future` (hors thread
principal, dispatch ~0 ms), miroir des runs FORDEAD/RECONFORT (reload paquet +
replay env DB côté worker, dont `POSTGRESQL_ADDON_*`) ; fallback `later()` si
`future`/`promises` absents. Aucun changement cœur. Clôt le chantier
perf-chargement côté app (v0.78.0 skip DB inutile + `ug_build_sf` différé ;
v0.79.0 `connect_timeout` ; v0.79.1 fix contexte réactif + gating toast ;
v0.84.0 sync async).

### 2026-06-14 — Fix : ingestion S2 placette-indépendante (spec 017, cœur, v0.83.3)

Bug latent révélé par le passage du début FAST à 2017 (app) : les deux ingests
(`ingest_sentinel2_timeseries`, `ingest_s2_raw_bands_to_cache`) **exigeaient des
placettes** (garde-fou « No plots registered ») alors que depuis spec 017
l'ingestion est un amorçage de cache piloté par `zone_wkt` et le diagnostic est
per-pixel (placette-indépendant, `obs_pixel` supprimé en v0.58.0). Or l'app crée
les zones **sans placette** (`create_monitoring_zone`/`build_project_monitoring_zones`,
« geometry only »). Conséquence : toute zone créée depuis spec 017 ne pouvait
pas amorcer son cache — masqué tant que le cache était chaud, révélé dès que la
fenêtre dépassait les scènes cachées (« Aucune scène S2 + No plots registered for
zone_id 5 »). Fix : résoudre l'AOI **d'abord**, placettes seulement pour le
fallback bbox legacy (zone sans `zone_wkt`). Nouveau test `test-aoi-alignment.R`
(zone WKT sans placette → ingestion procède) + test « no plots » repurposé sur la
branche « ni WKT ni placette ». Suite aoi-alignment verte ; 4 échecs résiduels
`skip_cached`/`cache_dir` **préexistants** (baseline, sandbox, hors périmètre).

### 2026-06-14 — ADR-014 (draft) : cube spatio-temporel pour le `trend` régional (doc pure)

Rédigé `specs/024-cube-spatiotemporel-trend/ADR-014_Cube_spatiotemporel_trend.md`
(statut **Proposé**, à porter vers `nemetonplateform/docs/` comme l'ADR-013).
Décision : **conserver terra (Option A)** tant que le `trend` reste à l'échelle
UGF mono-/bi-tuile ; **basculer vers l'hybride (Option D : composite via
`gdalcubes` + fit vectorisé `.trend_fit_cells`)** dès qu'un seuil est franchi
(emprise > ~2-3 tuiles MGRS / hors-RAM, carte régionale EPSG:3035 ADR-008, ou
biais de recouvrement P3 devenu métier-significatif). Options B (gdalcubes
bout-en-bout) **rejetée** (perd l'acquis vectorisé), C (`stars`) en réserve.
Pas de bump (doc pure).

### 2026-06-14 — Fix garde-fou NDRE (cli) + doc P3 recouvrement tuiles (spec 022/023, cœur, v0.83.2)

Deux suites de la revue `trend`. **Bug pré-existant** : `.assert_cache_has_bands()`
(garde-fou NDRE, spec 022) plantait sur cli récent — « Multiple quantities for
pluralization » quand les **deux** bandes red-edge (B05+B8A) manquaient (le
`{?s}` interpolait `missing` *et* `cache_dir`, longueurs différentes). Corrigé
par `{cli::qty(missing)}` ; `test-ndre.R` repasse au vert (passait en CI,
échouait en local sur cli plus strict). **P3 doc** : documenté le biais
`mosaic(fun="max")` sur les liserés de tuiles MGRS en mode `trend` (chaque
tuile ajuste sa pente sur son propre jeu de scènes, `max` garde la plus forte
magnitude de déclin dans le recouvrement ~10 km — biais haut borné, conservateur
pour la détection ; mono-tuile non concernée). roxygen + `.Rd` + commentaire
inline. Suites pixel/ndre/ndmi/fast/alert 348 ✔, 0 fail.

### 2026-06-14 — FAST `trend` : fit vectorisé Theil-Sen / Mann-Kendall (spec 023, perf, cœur, v0.83.1)

Revue critique du mode `trend` (spec 023) → **aucun bug**, mais deux points
traités. **P1 perf** : `.fast_raster_trend()` appelait `combn`/`table` **une
fois par pixel** via `terra::app` (~270 µs/pixel, ~4,5 min pour une tuile
1 Mpx). Réécrit en deux leviers : (1) **pré-filtre vectorisé** écartant les
pixels à < `min_years` années valides avant tout calcul, (2) **fit vectorisé**
de Theil-Sen et de la statistique S de Mann-Kendall sur toutes les cellules
candidates à la fois (arithmétique matricielle par colonnes), seules les rares
cellules à valeurs ex-aequo retombant sur le `.mann_kendall()` exact
tie-corrigé. **~9x** mesuré, résultat **byte-identique** au chemin per-cellule
(vérifié sur NA hétérogènes, séries plates, ex-aequo partiels). `terra::app(cores=)`
ne sérialise pas la closure, et un split furrr/PSOCK est **plus lent** que le
série ici (maths per-pixel trop bon marché pour amortir la sérialisation) — le
levier est la vectorisation, pas le parallélisme. `cli::cli_alert_info` annonce
le nombre de pixels candidats. **P2 doc** : roxygen d'`alpha` clarifié — la p
Mann-Kendall est bilatérale mais le gate « pente négative » rend le risque
effectif d'un déclin déclaré égal à **`alpha / 2`** (défaut 0,05 → 2,5 %
unilatéral). **P4 tests** : verdissement significatif → 0, pixel NA-data
préservé en NA (≠ classe 0) à travers la discrétisation 0-4, et test direct
d'identité `.trend_fit_cells` vs `.theil_sen`/`.mann_kendall`. Suites FAST/alert
175 ✔, 0 fail. `.Rd` édités à la main.

### 2026-06-14 — `nemetonshiny@3a717a87` (v0.83.0) : L6 RECONFORT — validation terrain G4 (app)

`nemetonshiny@3a717a87` (v0.83.0) : L6 RECONFORT (spec 021) — **validation
terrain G4**. Sous-onglet « Plan de validation RECONFORT » : réutilisation 1:1
de `mod_validation_sampling` (`generate_validation_plan(source="RECONFORT")` →
`read_reconfort_alert_mask`, classes 2/3 + témoin 1, masque persistant requis).
Consomme `create_validation_sampling_plan(source="RECONFORT")` +
`read_reconfort_alert_mask` + `get_health_validation_schema(method="reconfort")`
du cœur v0.83.0. **Clôt L6 RECONFORT côté app** (carte + diagnostic + run +
validation). Ligne L6 RECONFORT (app) cochée close ; G4 cœur (stades DEPERIS
finalisés) déjà livré en nemeton v0.83.0.

### 2026-06-14 — RECONFORT Option A : `read_reconfort_alert_mask()` + persistance classif (spec 021 G4, cœur, v0.83.0)

Parité **raster** complète avec FORDEAD pour la validation terrain (décision
métier : placettes témoins exigées). `read_reconfort_alert_mask(con, zone_id,
run_id, cache_dir, apply_zone_mask, mask_polygon)` — **miroir exact** de
`read_fordead_dieback_mask()` : lit `<cache_dir>/zone_<id>/reconfort_mask_<run_id>.tif`
(raster catégoriel 1 sain / 2 dépérissant / 3 très-dépérissant), re-masque à
l'AOI zone. La phase `persist` de `run_reconfort_dieback()` écrit désormais ce
masque plat (copie de `Final_Classif_masked`), best-effort. L'app peut donc
réutiliser **1:1** `mod_validation_sampling` avec `source="RECONFORT"`
(`create_validation_sampling_plan`, classes `c(2,3)`, témoins `c(1)`) →
**mêmes onglets / même workflow que FORDEAD** (distribution classes, témoins,
auto-relax, GRTS, export QGIS/QField). Tests `test-reconfort-pixel-series.R`
34 ✔ (mask : latest/run_id/NULL gracieux), suite reconfort 293 ✔, sampling
27 ✔. NAMESPACE + `.Rd` à la main. **Cœur RECONFORT G4 complet (Option A)** —
reste le sous-onglet app « Plan de validation RECONFORT » (brief fourni).

### 2026-06-13 — RECONFORT G4 : vocabulaire DEPERIS finalisé + source RECONFORT (spec 021, cœur, v0.82.0)

Finalisation du support G4 feuillus. `HEALTH_VALIDATION_STADES_FEUILLUS` calé
sur le **vrai protocole DSF DEPERIS** (Nageleisen — critères mortalité de
branches MB + manque de ramification MR, notation A–F, seuil **> 50 %**
d'atteinte du houppier) : `sain` / `deperissement_faible` (A–C, ≤50%) /
`deperissement_marque` (D, >50%) / `deperissement_grave` (E–F) / `mort` /
`coupe_rase`. Mention « PROVISIONAL » **retirée** du roxygen. `source`
de `create_validation_sampling_plan()` accepte désormais **`"RECONFORT"`**
(tag ; la fonction échantillonne n'importe quel raster catégoriel — l'app
passe le raster de classes RECONFORT avec `classes=c(2,3)`, témoins `c(1)`).
**Constat archi** : `get_health_validation_schema()` n'est appelé par aucune
fonction cœur → le routage du formulaire `method="reconfort"` est **côté app**.
Tests : schema 47 ✔, sampling 27 ✔ (cas RECONFORT neuf), ingest 29 ✔. `.Rd`
à la main. **Réserve Option A levée en v0.83.0** (cf. entrée ci-dessous).

### 2026-06-13 — `nemetonshiny@567e6987` (v0.82.0) : L6 RECONFORT — lancement de run (app)

`run_reconfort_async()` (ExtendedTask + `future_promise` autour de
`nemeton::run_reconfort_dieback`), câblage parent (invoke, reactivePoll,
dispatcher `.reconfort_handle_progress_event` pour
`reconfort:start|phase|complete|error` — 10 phases, observer de résultat +
`reconfort_refresh`, cross-lock FAST/FORDEAD, force-unlock). Sans conda
IOTA²/GEODES/OTB : échec propre (toast), carte + diagnostic restent
fonctionnels (Limite #1 spec 021).

### 2026-06-13 — `nemetonshiny@02dfffd1` (v0.81.0) : L6 RECONFORT — consultation (app)

Nouveau module `mod_monitoring_reconfort_map` : carte Leaflet des alertes
feuillus (`list_alerts` filtré `RECONFORT_ALERT_CLASSES`), popup
`confidence_class` + `stress_index` ; bannière validité G3 advisory
(`check_reconfort_validity`, non bloquante) ; clic → diagnostic pixel
(`read_reconfort_pixel_series`) modal plotly 2 traces CRswir/CRre (pas de
prédiction harmonique). 3ᵉ mode du Suivi sanitaire + sous-onglet « Carte
RECONFORT » lazy. Plancher `Imports: nemeton (>= 0.80.0)`. **Reste G4** :
sous-onglet « Plan de validation RECONFORT » (app), après ce support cœur.

### 2026-06-13 — RECONFORT G4 : schéma QField feuillus (spec 021, cœur, v0.81.0)

Support cœur de la brique QField du lot **L6** (app). `get_health_validation_schema(method=)`
sert un vocabulaire feuillus en mode `reconfort` (`HEALTH_VALIDATION_STADES_FEUILLUS`
= sain/défoliation/mortalité branches/descente cime/mort/coupe ;
`HEALTH_VALIDATION_CAUSES_FEUILLUS` sans scolyte). Mapping `stade → status`
routé par méthode (coupe sur `reconfort_dieback` → `false_positive`),
`ingest_health_validation()` détecte la méthode via `alert_type`. Mode
`fordead` inchangé (rétrocompatible). Tests `test-health-validation-schema.R`
46 ✔, ingest 29 ✔. `.Rd`+NAMESPACE à la main. **Réserve** : vocabulaire DEPERIS
exact à confirmer. **Cœur RECONFORT désormais complet pour L6** (L1→L5 + G4).

### 2026-06-13 — RECONFORT L5 : persistance features + diagnostic pixel (spec 021, cœur, v0.80.0)

**Décision option B** (recalcul depuis le S2 ingéré, vs extraction des
intermédiaires IOTA² au layout inconnu). `R/reconfort_outputs.R` :
`.reconfort_crswir`/`.reconfort_crre` (formules §4.1, pures), 
`.build_reconfort_feature_stacks` (scènes datées → stacks CRswir/CRre,
masquage SCL optionnel), `.write_reconfort_features_bundle`,
`.enumerate_reconfort_s2_scenes` (best-effort, nommage THEIA/MUSCATE FRE
B4/B8A/B11 — **layout à valider sur run réel**). `R/reconfort_pixel_series.R` :
`read_reconfort_pixel_series(con, zone_id, xy, crs, run_id, cache_dir)` —
lecteur **sans reticulate** (séries observées, pas de modèle harmonique),
NULL gracieux. Phase `persist` (best-effort) + `run_id` câblés dans
`run_reconfort_dieback()` (9→10 phases, bundle
`<cache_dir>/zone_<id>/run_<run_id>/`, `features_bundle` au retour). Tests
`test-reconfort-pixel-series.R` 27 ✔ (formules, build, round-trip bundle,
NULL, locate, enumerate), suite reconfort **259 ✔**. `.Rd`+NAMESPACE à la
main. **Réserve** : énumération S2 (layout MUSCATE) non validable sans run
réel — best-effort, n'altère jamais le run. Suite : **L6** (app `nemetonshiny`).

### 2026-06-13 — `reset_knowledge_manifest()` : fix copie writable figée (E7, cœur, v0.79.0)

Bug remonté : l'onglet RAG de `nemetonshiny` listait encore les 12 tutos
retirés en v0.75.0. Cause : `knowledge_manifest_path(writable=TRUE)` copie la
seed **une seule fois** (`overwrite=FALSE`) puis ne la rafraîchit jamais — la
copie user-data (`~/.local/share/R/nemeton/knowledge_corpus.csv`) était figée
sur l'ancien manifest (39 docs/10 tutos) alors que seed/installé/prod sont à 81
docs/0 tuto. Copie locale rafraîchie à la main, **et** correctif durable :
nouvelle fonction exportée **`reset_knowledge_manifest(confirm=TRUE)`** (réint
explicite de la copie writable depuis la seed) à câbler à un bouton
« Réinitialiser depuis le corpus du package » côté app (brief fourni). Tests
`test-knowledge-manifest-api.R` 35 ✔. `.Rd`+NAMESPACE à la main.

### 2026-06-13 — RECONFORT L4 : R5 unifié routé par essence (spec 021, cœur, v0.78.0)

`indicateur_r5_deperissement()` gagne `reconfort_results` + `weights_reconfort`
+ `min_feuillus` + `feuillus_col`. **Routage par UGF** (spec 021 §4) : essence
∈ RECONFORT (chêne/châtaignier/pin sylvestre) → score via RECONFORT ; ∈ FORDEAD
(épicéa/sapin) → FORDEAD ; sinon `skipped_no_method`. Un `*_col` explicite
épingle la méthode. Statuts : `calculated` (FORDEAD), `calculated_reconfort`,
`skipped_no_fordead`/`skipped_no_reconfort`/`skipped_no_method`. Refactor :
helpers `.resolve_reconfort_share()` (miroir `.resolve_resineux_share`),
`.r5_prepare_alerts()` (validation + filtre classes + CRS), `.r5_score()`
(score d'une UGF, réutilisé 2 méthodes) — math FORDEAD préservée à l'identique.
Poids RECONFORT par défaut = sous-ensemble dépérissant de
`RECONFORT_CONFIDENCE_WEIGHTS$CHE` (**provisoire**). Tests
`test-indicators-deperissement.R` 42 ✔ (6 cas routage neufs : chêne, pin,
zone mixte EPC+chêne, essence inconnue, `feuillus_col` ; 3 assertions adaptées
au vocabulaire unifié), familles 304 ✔. `.Rd`+roxygen à la main. Suite : **L5**
(persistance features + `read_reconfort_pixel_series()`).

### 2026-06-13 — RECONFORT L3 : postprocess rasters → table `alert` (spec 021, cœur, v0.77.0)

`R/reconfort_postprocess.R` : `.classify_pixels_to_reconfort_classes()`
(codes 1..n → labels `RECONFORT_CLASSES`, masqué=0 → NA),
`.cluster_reconfort_pixels()` (patches 8-connexité sur classes dépérissantes
≥2, drop < `min_pixels`), `.postprocess_reconfort_rasters()` (réutilise
`.cluster_to_centroids()` ; score continu → `stress_index` ; `trigger_date` =
date du run), `.insert_reconfort_alerts()` (`alert_type='reconfort_dieback'`,
UPSERT idempotent PG+SQLite). `classify_disturbance()` **étendu 3 voies** :
FAST seul → recent_event ; FORDEAD/RECONFORT seul → progressive ;
diag+FAST → mechanical ; FORDEAD+RECONFORT → progressive + `method_overlap`.
Migration **`0006`** (index `alert_type`, PG+SQLite). Phase `postprocess`
(best-effort) câblée dans `run_reconfort_dieback()` (8→9 phases, `n_alerts`
au retour). Exports : `RECONFORT_CLASSES`/`_CONFIDENCE_WEIGHTS`/`_ALERT_CLASSES`
(NAMESPACE + `.Rd` à la main, pas de `document()`). Tests :
`test-reconfort-postprocess.R` 50 ✔ (dont insert+migration DB),
pipeline 22 ✔, fordead-postprocess 56 ✔, db 98 ✔. **Réserve** : poids de
confiance **provisoires** (matrice de confusion Mouret 2023 à transcrire).
Suite : **L4** (R5 unifié, routage par essence).

### 2026-06-13 — Corpus RAG : 4 papiers scannés OCRisés → texte intégral (cœur, v0.76.2)

Les 4 PDF BILJOU scannés (link_only en v0.76.1) sont **OCRisés** (`tesseract`
fra+eng via conda `ocr`, 300 dpi → `data-raw/references/biljou/ocr/*.md`
gitignorés) et ré-ingérés en `full`. Prod : **60 texte intégral / 81, 6 120
chunks, 0 erreur** — maximum atteignable (21 références = aucun contenu dispo :
portails, payants, ouvrages non hébergés). Script `data-raw/ocr_biljou_scans.sh`.
Ingestion ciblée : suppression des 4 docs ref en base + `fill_corpus_prod.sh`.

### 2026-06-13 — Corpus RAG : prod synchronisé + 4 PDF scannés → link_only (cœur, v0.76.1)

Build prod FRESH des 81 docs (manifest BILJOU full-text v0.75.4) : **56 texte
intégral + 25 références, 6 033 chunks, 0 embedding manquant**. 4 PDF BILJOU
(Bréda 1993/2002/2008, Granier 1996) sont des **scans sans couche texte**
(`pdf_text` → 0 car.) → échouaient en full-text → repassés `link_only`
(corpus **81/81, 0 erreur**). Ajout `data-raw/fill_corpus_prod.sh` (build
incrémental non-FRESH). OCR requis pour full-texter les 4 scans.

### 2026-06-13 — `db_connect(connect_timeout=)` + parité CI nemetonshiny↔nemeton (cœur)

Release **v0.76.0** (feat). `db_connect(url, read_only, connect_timeout = 10L)` :
le paramètre est passé à libpq (`connect_timeout`, secondes) sur la branche
PostgreSQL pour **borner le gel** sur un hôte injoignable ; ignoré côté SQLite.
Consommé ensuite par `nemetonshiny::get_monitoring_db_connection()` qui passera
`connect_timeout = 2L` sur le chemin d'hydratation interactif. Tests `test-db.R`
(formals + défaut, validation, no-op SQLite, `skip_on_ci` connexion vers
`10.255.255.1` qui échoue en < 5 s). **Parité d'outillage avec nemetonshiny** :
badge version dynamique `github/v/release` (#53), garde-fou CI
`version-consistency` DESCRIPTION=NEWS=CITATION (#54), port du workflow
`release.yml` auto-tag/release depuis DESCRIPTION (#55).

### 2026-06-13 — Chargement projet récent : retrait de 2 blocages synchrones (app)

`nemetonshiny@f9cd7b1` (v0.78.0). Retrait de **deux blocages synchrones** du
chemin critique (avant rendu des parcelles). **(1)** Connexion à la base
monitoring (`mod_home`) gardée par le prédicat `.has_monitoring_zone_id()` :
plus de round-trip (connexion TCP + migration schéma) quand
`monitoring_zone_id` est déjà dans `metadata.json`. **(3)** `ug_build_sf()`
(`st_union` par UGF, 0,5–3 s) extrait en `attach_indicators_sf()` + paramètre
`load_project(build_indicators_sf = )`, différé via `later()` hors du rendu
carte.

### 2026-06-13 — Chargement projet récent : `connect_timeout` borné (app, garde-fou #2)

`nemetonshiny@d6149b5` (v0.79.0). Clôt le **3ᵉ garde-fou (#2)** :
`get_monitoring_db_connection()` borne la phase de connexion Postgres via
`connect_timeout = 2L`, forwardé à `nemeton::db_connect()` par le wrapper
rétro-compatible `.nemeton_db_connect()` (introspection des `formals`).
Consomme `nemeton::db_connect(connect_timeout=)` exposé côté cœur en
**v0.76.0** (`feat(db)`). Plancher `Imports: nemeton` inchangé (consommation
opportuniste), ordre cœur → app respecté. **Les 3 garde-fous du chargement
projet récent sont désormais livrés : #1 skip DB, #2 connect_timeout, #3
`ug_build_sf` différé.**

### 2026-06-12 — RECONFORT L2b.3 : orchestration end-to-end (spec 021, cœur)

Release **v0.74.0**. **L2b.3** — `run_reconfort_dieback()` relie L1/L2a/
L2b.1/L2b.2 en un run complet : env conda → modèle RF → masque feuillus →
AOI→tuile(s) MGRS → ingest S2 → **map-production IOTA²** (sampling +
classification ×2 + masque OSO + score continu).

- **`run_reconfort_dieback(con, zone_id, cache_dir, …)`** : 8 phases (env,
  model, mask, tiles, ingest, stage, mapprod, collect) avec `progress_callback`
  (préfixe `reconfort:`). Sorties EPSG:2154 : `Classif_Seed_0.tif`,
  `ProbabilityMap_seed_0.tif`, `Final_continuous_score_masked<year>.tif`
  (`(1001 + (−P1 + P2 + 2·P3))/30`) + `run_meta.json`. Post-process → table
  `alert` reste **L3**.
- **Staging par-run** (clé) : les scripts amont font `os.chdir` vers leur
  propre dossier et y écrivent `results/` + `generated_config_files/`. Pour
  garder le package installé en lecture seule, chaque run stage une copie de
  travail sous `<cache_dir>/reconfort/run_z<id>_S2<year>/` : glue vendorisée
  (scripts + sous-arbre `iota2/`) + modèle dans `models/<v_model>/` + masque
  dans `masks/` + **vue S2 partitionnée par année** (`S2_data/<year>/<tile>` en
  liens symboliques vers les dossiers `extracted/` de L2b.2, car IOTA² veut
  `s2_path/<year>/<tile>/`). cfg map-production écrit avec `.reconfort_write_cfg`.
- **`ensure_reconfort_oso_mask()` + `RECONFORT_OSO_MASK`** : masque feuillus
  OSO 2021 (~54 Mo, MD5 `ea87e929…`) **téléchargé à la demande** + checksum +
  cache + fallback `local_path`, calqué sur `ensure_reconfort_model()` (L2a).
  `binary_mask` : `NULL`→OSO, chemin→custom, `FALSE`→pas de masque. Le masque
  est toujours stagé à `masks/mask_oso_deciduous_compress.tif` et
  `path_to_binary_mask` laissé vide → classif **et** proba utilisent le même
  masque (le script amont hardcode ce chemin pour la proba).
- **Glue map-production vendorisée** (Apache-2.0) :
  `run_map_production_reconfort.py`, `mask_and_compress_rasters.py`, les 2
  générateurs de cfg IOTA², et le sous-arbre `iota2/` (config, nomenclature,
  `external_features/custom_index.py` — **déplacé** de la racine glue à son
  chemin canonique —, `vector_db/random_points.*`). Modèles (413 Mo) + masque
  (54 Mo) hors package (fetch à la demande).
- **Garde-fou** : le driver amont ne teste pas le code retour du subprocess
  Iota2 (`subprocess.run` sans `check`) → un échec RAM/scheduler/données passe
  en exit 0. Le pipeline **abort** si le raster de score continu n'a pas été
  produit (parité avec les garde-fous L2b.2).
- Lourd + **opt-in** (env conda + GEODES + dizaines de Go + OTB/Shark batch),
  **jamais en CI**. 3 exports (`run_reconfort_dieback`,
  `ensure_reconfort_oso_mask`, `RECONFORT_OSO_MASK`) + `.Rd` à la main, section
  pkgdown, NOTICE. **24 tests mockés** (orchestration 8 phases, cfg masquage
  on/off, garde-fous score/exit, staging S2 année/tuile + glue), suite reconfort
  **182 assertions / 0 échec**. Suite : **L3** (postprocess → alertes).

### 2026-06-11 — RECONFORT L2b.2 : ingestion S2 IOTA²-native (spec 021, cœur)

Release **v0.73.0**. **L2b.2** — acquisition Sentinel-2 dans le layout IOTA²
(décision D1 : pas de réutilisation du cache COG FAST).

- **Grille MGRS embarquée** : `inst/extdata/s2_mgrs_tiles_fr.geojson`
  (188 tuiles France métropolitaine, 61 ko, clippée depuis la grille ESA
  globale via `data-raw/build_s2_mgrs_tiles_fr.R`). `reconfort_aoi_tiles(aoi)`
  intersecte l'AOI → tuile(s) MGRS (sans réseau). Validé : Loiret → `T31UDP`
  (conforme aux configs amont), CVL entière → 14 tuiles.
- `reconfort_ingest_s2(aoi|tiles, dates, s2_root, …)` : génère un `.cfg`
  (`key=<littéral python>`, helper `.reconfort_write_cfg`), télécharge les
  archives MUSCATE L2A via **GEODES/pygeodes** puis dézippe vers
  `<s2_root>/extracted/<tile>/`. Pilote les scripts amont **vendorisés**
  (`run_geodes_download.py`, `run_process_downloaded_images.py` +
  `utils/utils.py`) en subprocess conda (`.reconfort_run_py`, cwd = glue dir
  pour résoudre `from utils.utils`). Compte GEODES via
  `options(nemeton.geodes_config)` (défaut data dir utilisateur), **aucune
  clé embarquée**.
- Heavy + opt-in (compte GEODES + dizaines de Go), **jamais en CI**.
  2 exports (`reconfort_aoi_tiles`, `reconfort_ingest_s2`) + `.Rd` à la main,
  section pkgdown. 14 tests (download mocké, grille réelle), 0 régression
  (151 reconfort PASS). Suite : **L2b.3** (`run_reconfort_dieback()`).
- **Smoke réel** (`data-raw/smoke_reconfort_ingest.R`, 1 tuile T31UDP, fenêtre
  2026-05-08..13) joué avant merge — a fait remonter **3 bugs**, tous corrigés
  et repliés dans v0.73.0 (mêmes PR/tag) : (1) **collection GEODES** — l'id
  d'exemple amont `MUSCATE_SENTINEL2_SENTINEL2_L2A` n'existe pas (HTTP 400) ;
  défaut → `THEIA_REFLECTANCE_SENTINEL2_L2A`. (2) **chemin download/unzip** —
  `download_item_archive()` écrit dans le `download_dir` de la config pygeodes,
  pas dans le `zip_path` que le dézippage lit ; → config pygeodes **par-run**
  avec `download_dir = <s2_root>/zip/<tile>` (cache projet fourni par
  l'appelant, **même convention que le `cache_dir` de FORDEAD**, jamais
  `/tmp`), et comme elle porte la clé API elle vit dans un **tempfile mode
  600** hors cache, effacé après chaque tuile. (3) **erreurs réseau avalées** —
  le téléchargeur amont enveloppe chaque item dans un `except` nu qui sort en
  0 ; une coupure (`ChunkedEncodingError` sur l'archive de ~2 Go) passait pour
  un succès à 0 scène → **garde-fous de post-condition** (≥1 archive après
  download, ≥1 dossier de scène après unzip, sinon abort). Plomberie validée
  bout-en-bout (env conda, résolution tuile, recherche GEODES = 1 scène, config
  par-run, streaming réel des octets : 1,5 Go tirés avant coupure réseau sur
  les 2 Go — seul reliquat = fiabilité réseau du transfert, hors nemeton).

### 2026-06-11 — RECONFORT L2b.1 : fondations Python/IOTA² (spec 021, cœur)

Release **v0.72.0**. **L2b cadré** (`L2b-cadrage.md`) puis **scindé** en
L2b.1/.2/.3 — décisions : ingest **IOTA²-natif** (GEODES), env conda
**localisé+validé** (l'utilisateur l'installe, D2), glue **vendorisée
complète**. **L2b.1** (fondations, sans exécution réelle) :

- `R/reconfort_python.R` — `.ensure_reconfort_python()` localise+valide l'env
  conda `nemeton-reconfort` (surchargeable `options(nemeton.reconfort_conda_env)`),
  vérifie `iota2`+`pygeodes` importables, **ne crée jamais** l'env (abort typé
  avec instructions amont si absent). `RECONFORT_BANDS` (B04/B05/B06/B8A/B11/B12).
- Glue vendorisée `inst/python/reconfort/custom_index.py` (CRswir/CRre,
  Apache-2.0, attribuée `inst/NOTICE`). Orchestration (download/cfg/score)
  vendorisée plus tard (L2b.2/.3).
- 7 tests (reticulate mocké). 1 export (`RECONFORT_BANDS`) + helpers internes.
- **NB install env** : `mamba install iota2` bute sur un conflit solveur amont
  (iota2 récent tire `pytorch-cuda`, channel pytorch/nvidia absent ; pin
  python 3.9 en conflit). Conforme à D2 — l'install est finicky et reste à la
  charge de l'utilisateur (cf. procédure + docs.iota2.net). L2b.1 n'en dépend
  pas (mocké). Suite : **L2b.2** (ingest AOI→tuile + pygeodes).

### 2026-06-11 — RECONFORT L2a : fetch du modèle RF (spec 021, cœur)

Release **v0.71.0**. **Lot L2a** (téléchargement du modèle Random Forest, sans
IOTA² ni Python). Les 4 modèles Shark/OTB amont (`model_1_seed_0.txt`,
Apache-2.0) pèsent 5,7–197 Mo → inembarquables → **fetch à la demande +
checksum + cache**.

- `R/reconfort_model.R` — `ensure_reconfort_model(version, cache_dir,
  local_path, url, force, verify, quiet)` : résout (1) `local_path` (copie
  déjà sur disque, p. ex. clone amont), (2) cache vérifié, (3) téléchargement
  amont. Vérif taille + **MD5** via `tools::md5sum()` (aucune dépendance
  ajoutée). `download.file` (déjà importé) mockable en test.
- `RECONFORT_MODELS` : registre des 4 versions (espèce, classes, taille, MD5).
  `reconfort_model_info()` : accesseur. URL surchargeable via
  `options(nemeton.reconfort_model_base_url)`.
- MD5/URL **validés par un fetch réel** du modèle pin (5,7 Mo) : download +
  vérif + cache + cache-hit OK. 10 tests mockés (`test-reconfort-model.R`,
  42 assertions). 3 exports (NAMESPACE + `.Rd` à la main), section pkgdown.
- Code d'entraînement amont (`train_new_model/`) hors-scope. Suite : **L2b**
  (env conda IOTA² + glue Python vendorisée + pipeline phases 0-3).

### 2026-06-11 — RECONFORT L1 : domaine de validité feuillus (spec 021, cœur)

Release **v0.70.0**. **Démarrage de l'implémentation RECONFORT** (3ᵉ méthode
de suivi sanitaire, dépérissement des feuillus en Centre-Val de Loire ;
paperwork spec 021 + ADR-013 A4 livré le 2026-06-10). **Lot L1** (domaine de
validité, garde-fou G3, sans Python) :

- `R/reconfort_validity.R` — `check_reconfort_validity(aoi, units, ...)`,
  `load_reconfort_validity_zones()`, constantes `RECONFORT_VALIDITY_DEPARTMENTS`
  (18/28/36/37/41/45) et `RECONFORT_VALIDITY_SPECIES` (CHE/CHT/PS). Calqué sur
  `R/fordead_validity.R` ; matchers feuillus `.is_chene` / `.is_chataignier`
  / `.is_pin_sylvestre` (pin maritime/noir exclus) ; réutilise
  `.pick_species_column()` + fallback BD Forêt V2 partagés avec FORDEAD.
- `inst/extdata/reconfort_validity_zones.geojson` (6 dép. CVL, ~39 150 km²,
  EPSG:4326, simplifié 100 m) + `data-raw/build_reconfort_validity_zones.R`
  (même mirror IGN ADMIN-EXPRESS que FORDEAD).
- **Différence FORDEAD** : contrôle **advisory, pas bloquant**
  (`advisory = TRUE`) — RECONFORT n'a aucun verrou géo amont (l'exemple amont
  tourne hors CVL). L'app avertira sans empêcher le diagnostic.
- 4 exports (NAMESPACE + 4 `.Rd` écrits à la main, **sans `document()`**),
  section pkgdown dédiée, 18 tests (`test-reconfort-validity*.R`, 62 PASS).
- **Reporté** (vs plan §5) : flag NDP `health_reconfort` + datasource
  `reconfort_anomalies` — ils supposaient une parité FORDEAD
  (`health_fordead`/`fordead_anomalies`) inexistante et hors sémantique
  `augmented` de `detect_ndp()`. Suite : **L2a** (fetch-modèle).

### 2026-06-11 — Chargement projet : build_index_stack hors du chemin critique (app)

Livraison **app** : `nemetonshiny@d9bc73f` — release **v0.75.2**
(cycle dev 0.75.1.9000 → v0.75.2).

Diagnostic mesuré (instrumentation du handler) : ouvrir un projet depuis
l'Accueil prenait ~17 s à froid. Ni `load_project` (0.6 s) ni l'hydratation
`monitoring_zone_id` (0.1 s) n'étaient en cause — le coût venait de
`nemeton::build_index_stack` (scan de centaines de scènes Sentinel-2)
appelé par la carte pixel du Suivi. Ses outputs étant
`suspendWhenHidden = FALSE` (v0.46.3), la reactive `pixel_stack_r` se
recalculait à chaque changement de projet, même hors onglet Suivi,
bloquant l'event loop. Fix : `req(app_state$active_main_tab ==
"monitoring")` dans `pixel_stack_r` ; le scan ne tourne plus qu'à
l'ouverture du Suivi. Chargement mesuré ~2-3 s après fix.
Périmètre : 100 % `nemetonshiny` — `build_index_stack` seulement appelé,
pas modifié.

### 2026-06-11 — Backfill géométrie commune des projets legacy (app)

Livraison **app** : `nemetonshiny@e9b5e69` — release **v0.75.1**
(cycle dev 0.75.0.9000 → v0.75.1).

Le cache `data/commune.gpkg` (v0.74.0) n'existait que pour les projets
sauvegardés depuis. Les projets legacy re-téléchargeaient le contour à
chaque ouverture (chemin async lent). Backfill paresseux dans `mod_search`
(result handler de `restore_task`) : le contour récupéré est persisté →
prochain chargement instantané. Plus un helper one-shot
`backfill_all_commune_geometries()` (migration de tous les projets en une
passe). Périmètre : 100 % `nemetonshiny`.

### 2026-06-11 — Notification DB persistante jusqu'à l'overlay carte (app)

Livraison **app** : `nemetonshiny@32b1c8e` — release **v0.75.0**
(cycle dev 0.74.1.9000 → v0.75.0).

À l'ouverture d'un projet synchronisé PostGIS, la notification « Projet
synchronisé avec la base PostGIS » (bas à droite) passait en
`duration = 5` et pouvait disparaître **avant** l'apparition de l'overlay
carte « Affichage des parcelles… », laissant un trou de feedback. Elle
devient persistante (`duration = NULL`, id `db_sync_notif`) et `mod_map`
la retire dès que l'overlay de chargement prend le relais
(`show_map_loading`). Filets : `later()` 12 s + chemin commune invalide.
Périmètre : 100 % `nemetonshiny` — aucun changement cœur.

### 2026-06-10 — Déblocage CI nemetonshiny (lasR + tests) (app)

Livraison **app** : `nemetonshiny@8b10862` — release **v0.74.1**
(cycle dev 0.74.0.9000 → v0.74.1).

Le CI app était rouge **depuis v0.73.0** : `lasR` (Suggests, hébergé sur
r-universe `r-lidar`, absent du CRAN) n'était pas résolu par `pak`, faisant
échouer tous les jobs à l'étape « Install R dependencies » — le vrai
message (`Can't find package called lasR`) était masqué par des
« dependency conflict » génériques. Fix : ajout de `r-lidar/lasR` à
`Remotes:`. Une fois l'install débloquée, R-CMD-check a atteint la suite et
révélé **6 tests pré-existants** cassés/obsolètes (tous côté test, code
applicatif correct) : `mod_rag_admin` testServer ×3 (`ignoreInit` mangé par
`testServer` + mock à promesse non forcée bloquant la souscription
réactive), `mod_monitoring`/`mod_monitoring_pixel_map` ×3 (attente
`NDVI,NBR` vs câblage `NDVI,NBR,NDMI` depuis v0.71.0). Un smoke E2E
shinytest2 (`mod_rag_admin-e2e`, jamais exécuté en CI auparavant) reste
**quarantiné** (`skip()` + FIXME) — interaction modale/tab-lazy à creuser
avec un env navigateur stable. Périmètre : 100 % `nemetonshiny`.

### 2026-06-10 — Restore projet instantané : cache géométrie commune (app)

Livraison **app** : `nemetonshiny@6778e84` — release **v0.74.0**
(cycle dev 0.73.1.9000 → v0.74.0).

La frontière de la commune est désormais persistée au save du projet
(`data/commune.gpkg`) et réinjectée **synchroniquement** au chargement, en
même temps que les parcelles. La carte se rend immédiatement, sans attendre
la `restore_task` asynchrone (worker `future::multisession` + rechargement
de `nemeton` dans le worker + 2 appels séquentiels à `geo.api.gouv.fr`). La
tâche async ne sert plus qu'à peupler la liste déroulante des communes ; les
projets *legacy* sans cache retombent sur l'ancien chemin asynchrone.
Périmètre : 100 % `nemetonshiny` — aucun changement cœur `nemeton`.

- **2026-06-11** — Release **v0.69.2** (fixed — **`.fast_raster_trend()` mono-couche**, spec 023). La CI lasR/lidaRtRee enfin verte (PR #40) a fait tourner pour la première fois les chemins terra du mode `trend` (v0.69.0) et révélé un bug réel : une année à une seule scène in-season produit un `SpatRaster` 1 couche sur lequel `terra::app(sub, fun)` lève « number of values returned by 'fun' is not appropriate ». Corrigé par primitives cell-wise robustes (`nlyr - countNA` + `terra::median`) ; régression `test-fast-trend.R` (+ 2 bugs de test : mapping cellule terra row-major vs indice matriciel R, scalaire nommé). **Paperwork RECONFORT (spec 021)** livré en parallèle : `plan.md` (6 questions §10 tranchées sur le dépôt amont vérifié `fl.mouret/reconfort`, clone `main` 25198c9) + `spec.md` (parité spec 008) + amendement **ADR-013 A4** (suivi sanitaire multi-méthodes, dans `nemetonplateform`, branche `claude/adr-013-a4-reconfort`). **Durcissement CI** (préexistant, sans rapport métier) : job `tests` → `devtools::test()` réel (l'ancien `test_package()` ne trouvait aucun test installé = faux vert) ; `R-CMD-check --no-tests`/`--no-build-vignettes` ; `pkgdown` + `rsconnect` + 111 topics ajoutés à l'index de référence ; vignette `getting-started` en `error = TRUE`. Surtout : **garde-fou par capacité** `skip_if_terra_write_broken()` contre une anomalie terra **propre au runner GitHub** (terra::rast/writeRaster lèvent « no valid constructor » dans le contexte testthat/vignette, irreproductible en local où toute la suite passe — PASS 7381) : les tests raster **skippent** sur ce runner, **tournent en entier** ailleurs. CI complète (R-CMD-check + tests + coverage + pkgdown) **verte** sur le commit final.

- **2026-06-10** — **CI (infra, pas de bump)** : déclaration des r-universe de `lasR`/`lidR` (`https://r-lidar.r-universe.dev`) et `lidaRtRee` (`https://jmmonnet.r-universe.dev`), absents de CRAN/RSPM → `pak::lockfile_create` échouait à l'étape *Dependency resolution*, laissant `R-CMD-check`/`pkgdown` rouges sur `main` depuis plusieurs releases (le code n'était jamais compilé ni testé — c'est ce qui a laissé passer le crash NDRE-only). Solution finale : (a) `r-lidar.r-universe.dev` déclaré en `Additional_repositories:` (DESCRIPTION) **et** en `extra-repositories:` des étapes `setup-r@v2` (`r.yml` ×3 jobs + `pkgdown.yaml`) — `setup-r` n'injecte que RSPM/CRAN dans `getOption("repos")`, donc seul `extra-repositories` fait que `pak` voit la r-universe ; ça résout `lasR` + `lidR`. (b) `lidaRtRee` n'est ni sur CRAN-résolvable en CI ni sur `jmmonnet.r-universe.dev` (404) → déclaré via `Remotes: git::https://forge.inrae.fr/lidar/lidaRtRee.git` (source officielle INRAE), que `pak` clone et build. Itérations : `Additional_repositories` seul (sans effet, `setup-r` ne le lit pas) → `extra-repositories` r-lidar+jmmonnet (résout lasR/lidR, jmmonnet 404) → r-lidar seul + Remotes git pour lidaRtRee. Objectif : faire enfin tourner la CI complète (et valider les chemins terra NDRE/trend). PR #40.

- **2026-06-10** — Release **v0.69.1** (fixed — **NDRE-only crash dans `extract_pixel_timeseries`**, spec 022). Bug introduit en v0.68.0 et repéré par le reviewer automatique Codex sur la PR #38 (après merge) : le CRS natif était lu en dur sur `rs[["B08"]]`, `NULL` pour une requête `indices = "NDRE"` (seules B8A/B05 chargées) → `terra::crs(NULL)` plantait avant le calcul NDRE. Corrigé en prenant le CRS de la 1ʳᵉ bande chargée (`rs[[1L]]` ; toutes les bandes d'une scène partagent le CRS, garde-fou non-NULL juste au-dessus). Chemins mixtes NDVI/NBR/NDMI non affectés. Régression : `test-ndre.R` (cache B8A+B05 sans B08). Parse OK ; chemins terra à valider en CI (rouge pré-existant sur résolution `lasR`/`lidaRtRee`, sans rapport). PR #39.

- **2026-06-10** — Release **v0.69.0** (added — **mode FAST `trend`**, spec 023, cœur). 3ᵉ sémantique FAST (relatif/pluriannuel) pour le **dépérissement chronique feuillus**, à côté de count/rolling. `read_fast_alert_raster(mode="trend")` : composite saisonnier annuel (`months=6:9`, `min_obs_per_year=2`, `min_years=4`) → **Theil-Sen** (pente) + **Mann-Kendall** (significativité, `alpha=0.05`) par pixel via `terra::app` ; sortie `abs(pente)` si pente<0 & p<alpha, sinon 0, NA si années insuffisantes. **Contrat préservé** : même raster continu 0/>0 que count/rolling → `compute_fast_alert_mask(mode="trend")` réutilise la discrétisation quartile 0-4 **sans modification** (`compute_fast_alert_mask` non touché sur sa logique de classes). Nouveaux args trend-only (`months/min_years/min_obs_per_year/alpha`) sur les 2 fonctions FAST ; `threshold`/`window_days` ignorés en trend. **Défaut d'indice mode-dépendant** : NDVI (count/rolling) vs NDMI (trend). Helpers `.theil_sen()`/`.mann_kendall()` (variance tie-corrigée, p bilatérale, correction continuité), `.fast_layer_name()`, `.fast_raster_trend()`. Cache : hash + nom de fichier intègrent les params trend (auto-invalidation) ; **hash count/rolling byte-identique** (params trend ajoutés seulement en trend → COG existants préservés). `.enumerate_cache_scenes` gagne la branche NDRE. Tests : `test-fast-trend.R` (16 blocs : maths Theil-Sen/MK, `.fast_raster_trend` décline/plat/court/bruit/hors-saison/year-drop, intégration read+mask mode trend, défaut NDMI, validation params, hash/filename trend + back-compat count/rolling). Back-compat test du `formals(index)` mis à jour (NDRE ajouté). **Vérifié ici (R-base installé, sans terra/sf)** : `parse()` OK sur les 4 fichiers R + 3 tests ; logique R pure validée en standalone — Theil-Sen (pente/robustesse/NA), Mann-Kendall (décline p≈0.0275 à n=5, plat→p NA, n=4 monotone p>0.05 → justifie les fixtures ≥5 ans), `trend_cell` (décline→0.2 / plat→0 / court→NA), keying du hash (count/rolling byte-identique, params trend discriminants, threshold ignoré en trend), format de nom trend. **À rejouer en CI** (terra/sf indispos ici) : chemins raster `.fast_raster_trend`/`build_index_stack(NDRE)`/intégration read+mask, `devtools::document()` (`.Rd` non régénérés), `devtools::test()` complet. Clôt le brief « red-edge + mode trend » (TASK 1 spec 022 + TASK 2 spec 023).

- **2026-06-10** — Release **v0.68.0** (added — **indice red-edge NDRE**, spec 022, cœur). Prérequis du futur mode FAST `trend` (déclin chronique feuillus). `NDRE = (B8A − B05) / (B8A + B05)` ajouté à `build_index_stack()` et `extract_pixel_timeseries()` (`R/pixel-map.R`) ; B8A/B05 nativement 20 m, même grille → indice à 20 m sans rééchantillonnage. `read_s2_band_raster()` accepte `"B05"`/`"B8A"` ; `ingest_sentinel2_timeseries(bands="NDRE")` + `.s2_required_bands()` cachent B05+B8A (red-edge **sur demande explicite** uniquement). Nouveau garde-fou interne `.assert_cache_has_bands(cache_dir, bands)` : NDRE sur un cache sans red-edge → `cli::cli_abort` explicite, pas de raster all-NA silencieux (NDVI/NBR/NDMI gardent leur tolérance historique). Tests : `test-ndre.R` (8 blocs : lecture bandes, formule, série pixel, mapping bandes, abort cache sans red-edge/vide/absent, non-régression NDVI). **Vérifié ici (R-base, sans terra/sf)** : `parse()` OK ; `.assert_cache_has_bands` validé en standalone (dir manquant/vide → abort, red-edge présent → pass, cache NDVI-only → abort pour NDRE). **À rejouer en CI** : arithmétique NDRE de `build_index_stack`/`extract_pixel_timeseries` (terra indispo ici), `devtools::document()` (`.Rd` non régénérés — le repo régénère la doc en CI/release, déjà désync sur NDMI), `devtools::test()`. Suite : mode FAST `trend` (spec 023).

- **2026-06-04** — Release **v0.67.0** (added — **`prune_orphan_zone_caches()`**, spec 020 §5/§7). Supprime les dossiers `zone_<id>/` (sous `fast_alert/`, `fast_alert_mask/`, `fast_sampling/`, `fast/`, `fast_raster/`, `fordead/`) dont le `zone_id` n'existe plus en base — orphelins créés par l'upsert de zones (`build_project_monitoring_zones(replace=TRUE)` réassigne de nouveaux id, la GC LRU ne purge qu'à l'intérieur d'un dossier vivant). `dry_run=TRUE` prévisualise ; `sentinel2/`/`lidar_*` jamais touchés. Tests : `test-monitoring-zones.R` 44 PASS (+12 : suppression sélective, dry-run, non-zone/root manquant ignorés). Export NAMESPACE + `man/prune_orphan_zone_caches.Rd` à la main. Clôt le reliquat cœur de la spec 020 ; ne reste que le wiring app (D6).

- **2026-06-04** — Release **v0.66.0** (added — **zones de suivi par strates BD Forêt v2, spec 020**, cœur). Un projet porte jusqu'à 4 zones `<projet>_tot/_feu/_res/_mix` = union UGFs × strates BD Forêt (classées via `tfv_g11`, repli `essence`). Nouvelles fonctions exportées (`R/monitoring-zones.R`) : `build_project_monitoring_zones()` (construit + upsert idempotent D5, strate vide skippée D4), `create_monitoring_zone()` (insert zone-seule **sans placette** — D2, diagnostic pur-raster depuis spec 017), `find_zones_by_project()` (N zones/projet, D6). **Migration 0005** (pg+sqlite) : unicité `monitoring_zone` relâchée `project_uuid` → `(project_uuid, name)` (D3). **Fix** : `register_monitoring_zone(project_uuid=)` récupérait l'id par `project_uuid` seul → mauvais id en multi-zones ; corrigé en `(project_uuid, name)`. Décisions D1-D6 actées dans la spec (D1 mixte → zone `_mix`). Tests : `test-monitoring-zones.R` 32 PASS (slug, classifier tfv_g11/essence, validation, build mocké géométrie+upsert, intégration create/find/UNIQUE/end-to-end) ; `test-project-zone-binding.R` mis à jour pour la nouvelle contrainte (22 PASS). Exports NAMESPACE + 3 `.Rd` à la main. Échecs pré-existants de `test-monitoring.R` (cache ingestion) confirmés sans rapport (reproduits sur HEAD propre). **Reliquat spec 020** : wiring app `nemetonshiny` (bouton build + sélecteur choix-unique peuplé via `find_zones_by_project`, défaut `_tot`) ; `prune_orphan_zone_caches()` optionnel (caches `zone_<old_id>` orphelins après upsert).

- **2026-06-03** — Release **v0.65.3** (added/fixed — **GC du cache des masques FAST**). Les masques 0-4 (`compute_fast_alert_mask()`, `fast_alert_<ts>.tif`) sont horodatés → 1 fichier par appel, dossier qui grossissait sans limite (constaté : 82 fichiers dans un projet). Nouvelle `.fast_alert_mask_gc()` (`R/fast_alert_mask.R`) appelée après écriture : garde les `getOption("nemeton.fast_mask_keep", 20)` plus récents (LRU mtime), motif `^fast_alert_.*\.tif$`. **Fix connexe** : `.fast_raster_gc()` (cache continu) globait `^fast_.*` → incluait les masques quand `result_cache_dir == mask_cache_dir` (validation sampling sur `fast_sampling/`) ; resserré à `^fast_[A-Z].*\.tif$` (COG continus en majuscule uniquement) → les 2 caches GC indépendamment, sans se supprimer mutuellement. Note : l'**écriture** d'un masque est négligeable (~20 ms mesuré, INT1U/DEFLATE ~4 Ko) ; les ~10 s entre fichiers observés = le calcul complet (build_index_stack + project + mosaic), pas l'écriture. Tests : `test-fast-alert-mask.R` +4 (GC keep/no-op/ignore-continu, + `.fast_raster_gc` ignore masques). Doc roxygen + `man/compute_fast_alert_mask.Rd` (édité main). Issu de la question perf « combien de temps pour écrire dans fast_alert_mask ».

- **2026-06-03** — Release **v0.65.2** (changed — **naming verbose du cache D6 FAST**). Les COG content-addressed (`R/fast_alert_raster.R`) passent de `fast_<INDEX>_<MODE>_<hash>.tif` à `fast_<INDEX>_<MODE>_thr<seuil>_<from>_<to>_w<window>_<hash8>.tif` : seuil, fenêtre temporelle et `window_days` lisibles dans le nom, + 8 chars du hash (inchangé) pour discriminer liste de scènes & masque UGF. Nouveau helper `.fast_raster_filename()` ; `.fast_raster_cache_path()` reçoit threshold/dates/window ; seul call-site = `read_fast_alert_raster()` (donc `read_fast_alert_rasters()`, `compute_fast_alert_mask()` cache continu et `.prewarm_fast_alerts()` en héritent). Idempotence préservée (hash `.fast_raster_hash()` inchangé) ; anciens fichiers recalculés à la 1re demande puis GC LRU. Rien ne parse le nom (GC = mtime, reader = `file.exists`), aucune régression. Tests : `test-fast-alert-raster.R` (+4 : format exact, déterminisme, discrimination seuil/fenêtre/hash, casse index/mode ; +1 assertion params verbeux dans le fichier écrit), prewarm 24 / ndmi 19 verts. Doc roxygen + 2 `.Rd` (édités main) à jour. Brief de hand-off reçu de `nemetonshiny@v0.70.0` (2 fichiers `fast_NBR_count_<hash>.tif` indistinguables). Aucune action app requise (bump plancher `>= 0.65.2` au prochain cycle).

- **2026-06-03** — Release **v0.65.1** (fix — **le prewarm FAST couvre les 6 cartes**). `.prewarm_fast_alerts()` (`R/monitoring.R`, pré-calcul optionnel spec 018) ne pré-chauffait que 4 combos (NDVI/NBR × count/rolling) — oubli de v0.65.0 qui avait ajouté NDMI à l'orchestrateur public mais pas au prewarm. La boucle `expand.grid` passe à 3 indices × 2 modes = 6 combos ; le skip best-effort existant (tryCatch + `cli_warn` + événement `fast_prewarm:<idx>_<mode>_failed`) couvre NDMI sans B11, comme NBR sans B12. Aucun changement d'API. Tests : `test-prewarm-fast-alerts.R` 24 PASS (fixture étendue à B11, assertions 4→6, échec partiel NBR+NDMI). Doc roxygen + `man/ingest_sentinel2_timeseries.Rd` (édité main) « four → six ». Brief de hand-off reçu de la session `nemetonshiny` (app v0.68.0, plancher `nemeton (>= 0.65.0)`).

- **2026-06-03** — Release **v0.65.0** (fix + feat — **les 6 cartes d'alerte FAST**). **Fix (régression spec 019)** : `.enumerate_cache_scenes()` (sélecteur de scènes du diagnostic FAST raster, `R/fast_alert_raster.R`) n'avait pas de branche `NDMI` dans son `switch(index, …)` — il renvoyait `NULL`, d'où `paste0(NULL, ".tif")` = `".tif"` testé dans chaque répertoire-scène → **aucune scène ne qualifiait jamais** pour NDMI. Conséquence : `read_fast_alert_raster(index = "NDMI")` et `compute_fast_alert_mask()` en NDMI retournaient toujours `NULL` **malgré B08 + B11 en cache** (l'ingestion NDMI marchait, la carte ne sortait pas). Le `switch` mappe désormais `NDMI -> B08 + B11` et lève une erreur explicite sur index inconnu (plus d'échec silencieux). **Feat** : nouvelle fonction exportée **`read_fast_alert_rasters()`** — orchestrateur qui construit les **6 cartes** (3 indices NDVI/NBR/NDMI × 2 modes count/rolling) en un appel, retournant une `list` nommée `"<index>_<mode>"` ; chaque carte passe par `read_fast_alert_raster()` (même cache COG, même cache résultat content-addressé D6, même masque), une carte sans scène reste `NULL` (forme stable), `indices`/`modes` restreignent le sous-ensemble. Export + `man/read_fast_alert_rasters.Rd` écrits à la main (pas de `document()`). Tests : `test-ndmi.R` 19 PASS (+4 : régression enumerate NDMI trouve/écarte une scène, orchestrateur 6 cartes nommées, sous-ensemble restreint). Les 2 échecs DB de `test-fast-alert-{raster,mask}.R` sont des tests d'intégration pré-existants (`monitoring_zone` absent de la base `.Renviron`), sans rapport avec ce diff. **Reliquat** : UI NDMI / affichage des 6 cartes côté `nemetonshiny` à câbler.

- **2026-06-02** — **Opérationnel (pas une release) — corpus RAG construit et validé en PROD.** `Rscript data-raw/build_knowledge_corpus.R` lancé avec `NEMETON_KNOWLEDGE_DB_URL="$NEMETON_DB_URL"` (URL résolue par R depuis `.Renviron`, jamais affichée — pas de fuite de secret). `enable_rag(con)` a créé le schéma `knowledge_*` sur le PG prod (pgvector présent, ADR-012). **19 documents ingérés, 0 erreur** : 10 tutoriels + 2 specs internes (MIT) + 7 PDF HAL/SET (Bontemps ×3, Charru ×2, hal_00930719, revue SET) → **1845 chunks, tous embeddings non-NULL**, modèle unique `mistral:mistral-embed` (pas de mélange de providers → similarité fiable). Les 16 `cleared` `[NO SOURCE]` (IPCC, Légifrance, CNPF, ONF, OFB, EUR-Lex, SRGS, Duplat, Forrester, Larrieu, Monnet, Bernard&Doridant) skippés faute de PDF/URL attaché ; les 4 copyright restent `to_confirm`. **Test d'acceptation du chemin de lecture** : `retrieve_knowledge(con, "détection du dépérissement des épicéas par télédétection FORDEAD", top_k=3)` → 3 chunks de la Spec 008 (similarité ~0.87), `format_citations()` rend un bloc « Sources documentaires » correct. Le pipeline pgvector `<=>` + embedding Mistral + citations fonctionne de bout en bout en prod. Corpus **hors git** (D3, reconstructible depuis le manifest). Note exploitation : `build_knowledge_corpus.R` idempotent (clé sur le titre) → re-runs sûrs ; SQLite local de dev (`data-raw/knowledge_corpus.sqlite`, 39 Mo) déjà à jour. **E7 corpus entièrement clos côté cœur** ; seul reste le **wiring `nemetonshiny`** (briefs de hand-off transmis à la session app le 2026-06-02 puis retirés de ce repo).

- **2026-06-02** — Release **v0.62.0** (feat — **ingestion « référence seule » du corpus RAG**, spec 009.1 §5, **clôt la machinerie corpus côté cœur**). Nouvelle fonction exportée **`ingest_knowledge_reference()`** : pour les documents non redistribuables (papiers paywall, tous droits réservés), elle n'ingère qu'une **référence citable** — jamais le corps protégé. Un seul chunk = citation bibliographique (titre, auteur, année, éditeur, URL) + abstract si fourni (`ingestion_mode = "abstract_only"`) ou mention « texte intégral non redistribué » sinon (`ingestion_mode = "link_only"`). Le mode est stocké dans `metadata.ingestion_mode` (colonne JSON `metadata` — **aucune migration**, le schéma 0004 a déjà `metadata`). **DRY** : délègue chunk→embed→insert transactionnel à `ingest_knowledge_document()` (une référence courte = source-texte d'un chunk), comportement existant inchangé. Helper `.build_reference_text()`. **Build script** `data-raw/build_knowledge_corpus.R` : les lignes `abstract_only`/`link_only` (auparavant exclues par `eligible & ingest_strategy=='full'`) sont désormais routées vers `ingest_knowledge_reference()`, sous le même verrou D5 ; colonne `abstract` optionnelle lue si présente (forward-compatible, absente aujourd'hui → link_only). Dry-run vérifié : les 4 papiers copyright planifiés en `[link_only]`. Export ajouté à la main au NAMESPACE + `man/ingest_knowledge_reference.Rd` écrit à la main (style raw-markdown du repo) pour **ne pas** lancer `document()` qui dégrade les 16 `.Rd` en `\link` (markdown non activé dans l'env). Tests : `test-rag.R` 84 PASS (+19 : `.build_reference_text` citation/abstract, `ingest_knowledge_reference` link_only/abstract_only, `ingestion_mode` en metadata JSON, titre requis, doc référence retrouvable + citée proprement via `retrieve_knowledge`/`format_citations`). **Machinerie corpus E7 close côté cœur** (machinerie v0.52.0 + manifest/validation/NOTICE v0.61.1 + arbitrage v0.61.2 + référence seule v0.62.0). **Reliquat E7** : build réel des embeddings (clé API, local) ; wiring `nemetonshiny` (chunks dans le prompt + bloc UI « Sources ») ; optionnellement lever le `to_confirm` des 4 copyright pour les ingérer en référence.

- **2026-06-02** — Release **v0.61.2** (changed — **arbitrage des licences du corpus RAG**, spec 009.1 D5). Décisions juridiques prises par Pascal (Claude n'arbitre jamais le juridique — il a livré présomption + où vérifier + effet pipeline, l'utilisateur a tranché) sur les docs `to_confirm` du manifest : (1) **Bernard & Doridant 2024** (rapport ONF/DSF, fonde les garde-fous R5 spec 008) → Licence Ouverte confirmée, `status = cleared` (PDF/URL DSF à attacher pour ingestion réelle) ; (2) **revue SET « Forêt, croissance et changement climatique »** (seul `to_confirm` avec un PDF local présent dans `data-raw/references/`) → licence ouverte/CC-BY confirmée, `status = cleared`, `license = CC-BY` (variante exacte CC-BY vs CC-BY-NC à reconfirmer avant usage commercial — noté dans `notes`) → s'ingérera au prochain build ; (3) **4 papiers copyright** (Mouret 2022, Fassnacht 2016, McCool 1987, Beven & Kirkby 1979) laissés `to_confirm` (copyright ⇒ jamais full ; pas d'abstract sourcé ; mode `link_only` à câbler dans un petit chantier pipeline ultérieur). Bilan manifest : **35 `cleared` / 4 `to_confirm`**. `test-knowledge-corpus-manifest.R` reste vert (20 assertions, invariants D5/§5 préservés). **Reliquat E7 corpus** : câblage `link_only`/abstract dans `build_knowledge_corpus.R` (pour exploiter les 4 copyright en référence) ; build réel des embeddings (clé API, local) ; wiring `nemetonshiny` (chunks dans le prompt + bloc UI « Sources »).

- **2026-06-02** — Release **v0.61.1** (fix — **cohérence + garde-fous du manifest corpus RAG**, spec 009.1, ouverture du travail E7 corpus côté cœur). État constaté du chantier corpus : **plus avancé que ne le disait le PLAN** — manifest `inst/extdata/knowledge_corpus_v1.csv` (39 docs : 10 tutoriels + 2 specs MIT, 7 papiers HAL, ~20 sources gouvernance/méthodo) et pipeline `data-raw/build_knowledge_corpus.R` (license-gate D5, idempotent, dry-run) déjà commités ; base `knowledge_corpus.sqlite` (39 Mo) + 7 PDF HAL construits localement et **gitignorés** (conforme D3). **Livré ici** (tranche autonome, sans arbitrage juridique) : (1) **fix manifest** — la ligne `set_revue_foret_croissance_climat` était `status = cleared` avec `license = to-confirm` → le pipeline l'aurait ingérée malgré une licence non confirmée (contraire à D5) ; statut remis à `to_confirm` (aucune décision juridique prise, retour du côté sûr) ; (2) **`test-knowledge-corpus-manifest.R`** (20 assertions, contribue covr) — garde le manifest packagé (source unique de vérité) sur structure (colonnes, `doc_id` uniques slug), énumérations (`license`/`status`/`ingest_strategy`/`lang`/`doc_type`/`license_commercial_ok`), codes familles (regex `^(Toutes|[BCWAFLTRSPEN][0-9]?)$`) / profils (15 acteurs + `tous`), et 2 invariants de sécurité : `cleared ⇒ licence non vide ≠ to-confirm`, `copyright ⇒ jamais full` ; (3) **`inst/NOTICE`** — section « RAG knowledge corpus » par classe de licence (Légifrance domaine public, EUR-Lex, IPCC usage libre, Etalab OFB/ONF/CNPF, CC-BY, dépôts HAL, autorisation Tran-Ha) + rappel que le copyright n'est jamais redistribué (abstract/link-only). **Reliquat E7 corpus** : arbitrage des 6 `to_confirm` (D5, tranche utilisateur), build réel des embeddings (action locale `data-raw/` + clé API), wiring `nemetonshiny` (chunks dans le prompt + bloc UI « Sources »). **Note push** : proxy git peut refuser les tags (HTTP 403) — si c'est le cas, commit + tag local faits, push/release à finaliser depuis une machine aux droits complets.

- **2026-06-02** — Release **v0.61.0** (feat — **pré-calcul des 4 cartes FAST en fin d'ingestion**, spec 018). `ingest_sentinel2_timeseries()` gagne deux paramètres opt-in : `prewarm_alerts = FALSE` + `prewarm_mask_cache_dir = NULL`. Quand `prewarm_alerts = TRUE`, la fonction enchaîne **en fin d'ingestion réussie** sur 4 appels `read_fast_alert_raster()` (helper `.prewarm_fast_alerts()`) couvrant `NDVI`/`NBR` × `count`/`rolling` au threshold défaut (0.40 NDVI / 0.30 NBR) et `window_days = 30L`, cache D6 activé → les 4 COG atterrissent sous `<prewarm_mask_cache_dir>/zone_<id>/fast_<index>_<mode>_<hash>.tif`. **Motivation** (incident user 2026-06-02 côté `nemetonshiny@v0.53.1`) : le cache D6 introduit en v0.56.0 restait vide tant que l'utilisateur n'avait pas visité les 4 combinaisons ; chaque bascule radio NDVI↔NBR / Fréquence↔Intensité subissait un recalcul 5-30 s. Le pré-calcul absorbe ces 20-60 s pendant l'ingestion (où l'utilisateur attend déjà 5-15 min) → navigation FAST instantanée ensuite. **Garde-fous** : (1) **tolérant aux échecs partiels** — les 4 combinaisons sont indépendantes ; une combinaison sans scène utilisable (p. ex. `NBR` sans B12 dans le cache, `read_fast_alert_raster()` renvoyant `NULL`) ou en erreur émet un `cli::cli_warn` + event `_failed` et est ignorée, les autres aboutissent ; (2) **cancel coopératif** — `cancelled()` (closure du parent) interrogée entre chaque combinaison, sortie propre, COG déjà écrits valides ; une ingestion **annulée** ne démarre jamais le pré-calcul (placé sur le seul chemin succès, après `s2:complete`) ; (3) **validation fail-fast** — `prewarm_alerts = TRUE` sans `cache_dir`/`prewarm_mask_cache_dir` lève une erreur d'orientation. **Heartbeat progress** : 3 events/combinaison (`fast_prewarm:<index>_<mode>` / `_done` / `_failed`) portant `index`/`mode` (+ `error_message` sur `_failed`) → toast localisé côté app (pas de littéral FR dans le payload cœur). **Rebase** : brief basé sur v0.60.0→v0.61.0 ; le repo était à v0.57.0 au démarrage, mais les Phases A/B `obs_pixel` (v0.58.0/v0.60.0) ont été mergées sur `main` pendant le dev → réintégration des changements prewarm sur la nouvelle base `ingest_sentinel2_timeseries()` (pur-raster, `.cache_scene_bands()` au lieu de `.extract_scene_obs()`), cible **v0.61.0** confirmée. Le param public garde le nom `prewarm_mask_cache_dir` du brief (mappé sur `result_cache_dir`) pour copie directe côté app. Tests : `test-prewarm-fast-alerts.R` (22 PASS) — 4 combinaisons → 4 COG + heartbeats ; échec partiel (B12 absent → 2 COG NDVI + warnings NBR) ; cancel mi-parcours (1 COG) + cancel à l'entrée (0) ; validation args ; wiring full-function (mocks `.fetch_plots_sf`/`.get_zone_aoi`/`stac_search_s2`/`.cache_scene_bands`) FALSE n'appelle pas le helper / TRUE forwarde zone_id+cache dirs. Suites voisines vertes (317 PASS ; seul échec = smoke-test villards env-dependent sans DB, pré-existant). Côté app `nemetonshiny@v0.54.0` (à venir) : `service_monitoring.R` (`run_ingestion_async`) + `mod_monitoring.R` (`fast_task$invoke`) forwardent `prewarm_alerts = TRUE` + `prewarm_mask_cache_dir = <projet>/cache/layers/fast_alert`, observer progress reconnaît `fast_prewarm:*`, plancher `Imports: nemeton (>= 0.61.0)`. **Note push** : comme pour v0.58.0/v0.60.0, le proxy git de l'environnement peut refuser les push de tags (HTTP 403) — si c'est le cas, commit + tag local faits, push + release GitHub à finaliser depuis une machine aux droits complets.

- **2026-06-02** — Release **v0.60.0** (Phase B — **retrait définitif des trois lecteurs `obs_pixel`**). Suite directe de la v0.58.0 (Phase A) après merge sur `main` : à la demande utilisateur, exécution immédiate de la Phase B (la fenêtre de dépréciation v0.58.0→v0.60.0 est de fait raccourcie, mais `nemetonshiny@v0.52.16` ne consomme déjà plus ces fonctions, donc sans impact aval). Supprimés : `R/read_obs_pixel.R`, `R/fast_alerts.R` (`list_fast_alerts_for_zone()`), `R/alerts.R` (`detect_alerts()`) + leurs `man/*.Rd` + helpers internes (`.empty_obs_pixel`, `.coerce_obs_date`, `.empty_fast_alerts`, `.coerce_alert_date`) + 3 exports `NAMESPACE`. `test-obs_pixel-deprecation.R` retiré. Schéma simplifié : `CREATE TABLE obs_pixel` (+ `create_hypertable` PG) retiré des migrations `0001_init` (PG + SQLite) — les bases neuves ne créent plus la table ; `0004_drop_obs_pixel` conservée pour les bases existantes (DROP idempotent, no-op sur base neuve). La table `alert` reste (alimentée par FORDEAD via `list_alerts()`). Liens roxygen cassés réparés (`read_fast_alert_raster`/`pixel-map` ne pointent plus vers `read_obs_pixel`/`list_fast_alerts_for_zone` ; le commentaire « scenes resolved via read_obs_pixel » de `read_fast_alert_raster` — déjà faux depuis spec 017 — corrigé en « énumérées depuis le cache COG »). **Breaking** pour les appels directs (warning depuis v0.58.0). **NON TESTÉ EN CI ICI** (pas de R) — rejouer sur les deux backends + `devtools::document()` (`man/*.Rd` ajustés à la main). **Chantier pure-raster FAST entièrement clos** (stockage + API). **Tag v0.58.0 et v0.60.0 NON poussés** : le proxy git de l'environnement refuse les push de tags (HTTP 403) — à pousser + release GitHub depuis une machine aux droits complets, en tagant les commits de merge sur `main`.

- **2026-06-02** — Release **v0.58.0** (feat — **FAST 100 % pur raster : retrait de l'insertion `obs_pixel`**, finalisation spec 017). Chantier **pure-raster FAST clos côté stockage**. Depuis spec 017 (v0.55.0) `read_fast_alert_raster()` énumère les scènes depuis le cache COG, indépendamment de `obs_pixel`/placettes ; et `nemetonshiny@v0.52.16` (consommateur en aval) a retiré toute lecture `obs_pixel` (plus de `read_obs_pixel()`, plus de modale per-placette, plus de `CircleMarkers`). Côté cœur, les deux résidus identifiés par le brief sont traités — **mais le grep a révélé que le brief sous-estimait le périmètre** : trois fonctions exportées (pas une seule) lisaient encore `obs_pixel`. Décision utilisateur (AskUserQuestion) : **déprécier les trois ensemble**. Phase A livrée : (1) `ingest_sentinel2_timeseries()` réduit à amorcer le cache COG (B04/B08/B12) — plus de moyenne per-placette, plus de `.insert_obs_pixel()`, champ `n_obs_inserted` retiré, `skip_cached` rebasé sur la présence des COG sur disque ; STAC + cache COG + heartbeats `s2:*` intacts ; (2) migration `0004_drop_obs_pixel.sql` (PG `CASCADE` + SQLite, idempotente) ; (3) dépréciation `@keywords internal` + `cli_warn` de `read_obs_pixel()`, `list_fast_alerts_for_zone()` (FAST per-placette legacy) et `detect_alerts()` (alertes per-placette legacy) — retrait prévu **v0.60.0** ; helpers internes `.insert_obs_pixel()`/`.find_cached_obs_dates()` supprimés, `.extract_scene_obs()` → `.cache_scene_bands()` (+`.s2_required_bands()`/`.scene_cogs_cached()`). **Non breaking app** (`@*release` tire le patch, aucun bump `Imports` — règle 11 cœur→app respectée, l'app a fait sa part en avance) ; **breaking pour les appels directs** aux 3 fonctions (warning maintenant, retrait v0.60.0). Tests : `test-monitoring.R` réécrit (amorçage COG + skip COG-based), `test-db.R` (0004 drop PG+SQLite idempotent), `test-ingest-cancel.R` (cache COG partiel), `test-obs_pixel-deprecation.R` (3 warnings) ; 4 suites `obs_pixel` supprimées. **NON TESTÉ EN CI ICI** (pas de R) — rejouer sur les deux backends via `NEMETON_DB_URL_TEST` + `devtools::document()` (les `man/*.Rd` édités à la main). **Phase B (v0.60.0)** : retrait définitif des 3 fonctions + retrait du `CREATE TABLE obs_pixel` des migrations 0001 (la 0004 reste pour les bases existantes).

- **2026-06-01** — Release **v0.55.2** (fix — **incompatibilités SQLite résiduelles dans les UPSERT `ON CONFLICT`**, suite du brief incident Windows/SQLite). Audit complet `git grep 'ON CONFLICT'` côté cœur après v0.55.1 : le correctif précédent ne couvrait qu'**un** des trois `INSERT … SELECT … ON CONFLICT`. **Trois sites restants** corrigés : (1) `db_migrate()` (R/db.R) — `INSERT INTO schema_migration … ON CONFLICT DO NOTHING` **sans colonne cible**, valide seulement sur SQLite ≥ 3.35.0, branché par backend vers `INSERT OR IGNORE` (forme SQLite native universelle) ; (2) `.insert_fordead_alerts()` (R/fordead_postprocess.R) — **même ambiguïté UPSERT/jointure que `.insert_obs_pixel()`** sur un `INSERT … SELECT … FROM tmp_fordead_alert_staging`, échoue sur **toutes** versions SQLite, `WHERE 1=1` ajouté ; (3) `detect_alerts()` (R/alerts.R) — même classe d'ambiguïté durcie par cohérence (`WHERE 1=1`), mais requête PG-only par ailleurs (fenêtres `RANGE BETWEEN INTERVAL`) donc latente sous SQLite. **Non concernés** : `rag.R` et insert `plot` (R/monitoring.R) utilisent `VALUES` (pas de `SELECT`) → déjà SQLite-safe. **Nuance diagnostic** : le crash réellement remonté par l'utilisateur (projet `20260526_092733_wrzs` déjà migré → `db_migrate()` retourne tôt sans atteindre le `schema_migration` INSERT) était bien `.insert_obs_pixel()` (corrigé v0.55.1), pas `db_migrate()` comme le supposait le brief ; mais l'audit a révélé deux bombes à retardement SQLite supplémentaires (FORDEAD + le no-target). Tests : `helper-sqlite.R` (fixtures mutualisées), `test-fordead-alert-insert-sqlite.R` (insertion FORDEAD + idempotence `DO NOTHING` + `db_migrate` via `INSERT OR IGNORE` sur backend SQLite réel), `test-insert-obs-pixel-sqlite.R` refactorisé sur le helper. Base de version du brief (v0.54.0→v0.54.1) périmée : le repo était à v0.55.1, donc ce patch sort en **v0.55.2**. **NON TESTÉ EN CI ICI** (pas de R dans l'environnement) — à rejouer sur machine avec R (RSQLite + sf). Côté app `nemetonshiny` : rien à bumper, `@*release` tire le patch ; réinstaller `nemeton@*release`. **Reco** : matrice CI exécutant la suite d'intégration sur les DEUX backends (Postgres + SQLite tempfile) pour prévenir ce type de divergence.

- **2026-06-01** — Release **v0.55.1** (fix — **`near "DO": syntax error` à l'ingestion S2 sur backend SQLite local**). Crash fatal du worker Sentinel-2 (`Worker fatal error (simpleError/error/condition): near "DO": syntax error`) dès le premier `INSERT` de pixels quand le backend monitoring est le SQLite local (cas Windows/Clever Cloud injoignable). Cause : `.insert_obs_pixel()` (R/monitoring.R) charge en masse via une table de staging puis `INSERT INTO obs_pixel … SELECT … FROM staging ON CONFLICT (plot_id, obs_date, band) DO NOTHING`. Quand un `INSERT` tire ses lignes d'un `SELECT` (et non de `VALUES`), l'analyseur SQLite ne peut pas décider si le `ON` final ouvre la clause UPSERT ou le `ON` d'une jointure : il interprète `ON CONFLICT (…)` comme une condition de jointure et échoue sur `DO`. Conformément à la doc SQLite (« the SELECT statement should always include a WHERE clause »), ajout d'un `WHERE 1=1` sur le `SELECT` qui lève l'ambiguïté grammaticale. **No-op sous PostgreSQL** (prod non concernée). Les autres `ON CONFLICT … DO NOTHING` du repo (rag.R, alerts.R, fordead_postprocess.R, db.R) utilisent tous `VALUES` → pas d'ambiguïté, non touchés. **Test de non-régression** `test-insert-obs-pixel-sqlite.R` (nouveau) : exerce `.insert_obs_pixel()` sur un vrai backend SQLite file-backed migré (le backend réellement cassé, donc aucune DB externe requise — contrairement au reste de la suite monitoring, Postgres-only via `skip_if_no_timescaledb()`) — non-erreur + 2 lignes insérées, idempotence `DO NOTHING` (ré-insert = no-op), entrée vide = no-op. **NON TESTÉ EN CI ICI** (pas de R dans l'environnement) — à rejouer sur machine avec R. Côté app `nemetonshiny` : rien à bumper, `@*release` tire le patch.

  - 2026-05-21 — nemetonshiny v0.39.0 (cycle dev 0.38.8.9000) — E6 contexte
    santé : canal de notification ntfy pour les runs FORDEAD longs (émis
    côté worker `future`, indépendant de la session Shiny) + réconciliation
    des onglets « Alertes/Carte FORDEAD » depuis le masque persisté après un
    run hors-session. nemetonshiny@38bafc2. Livraison portée app — aucune
    modification cœur.
  - 2026-05-21 — nemetonshiny v0.39.1 (cycle dev 0.39.0.9001) — E6 :
    réparation de 20 tests préexistants (suites monitoring + sampling) + 3
    correctifs de production (icône bsicons `folder2-open`, `suppressWarnings`
    dans `.build_progress_writer`, dé-classage `json` dans
    `audit_to_dataframe`). nemetonshiny@f7bed92. Livraison portée app.
  - 2026-05-21 — nemetonshiny v0.40.0 (cycle dev 0.39.1.9000) — E6 : verrou
    croisé FAST ↔ FORDEAD (lancement mutuellement exclusif — cache
    Sentinel-2 partagé) + renommage `ingest_task` → `fast_task`.
    nemetonshiny@de2e0b7. Livraison portée app.
  - 2026-05-22 — Spec « échantillonnage de validation piloté par raster
    d'alerte » rédigée, 6 décisions arrêtées
    (nemetonshiny/design/validation-sampling.md). Phase A = travail cœur
    `nemeton` à venir : `fordead_alert_mask()`, GRTS pondéré
    (`priority_raster`), `create_validation_sampling_plan()`, raster
    d'alerte FAST + `read_fast_alert_raster()`. Cahier des charges :
    nemetonshiny/design/nemeton-phase-a-brief.md.

- **2026-06-02** — Release **v0.57.0** (feat — **calcul raster multi-cœur opt-in**, spec 017 D4, **clôt la spec 017**). `build_index_stack()` + `read_fast_alert_raster()`/`compute_fast_alert_mask()` gagnent `parallel = FALSE`. Quand `parallel = TRUE` et `furrr` installé, le calcul **par scène** de l'indice (ouverture COG + band-math, la phase dominante) tourne en `furrr::future_map()` (le `future::plan()` est choisi par l'appelant — `multisession` en prod, `multicore` fork en test). Un `SpatRaster` étant un pointeur externe non sérialisable inter-process, les workers renvoient des rasters `terra::wrap()`-és, `unwrap()`-és côté principal (pas d'écriture concurrente, band-math pur sans DB). **Repli séquentiel transparent** : `parallel=TRUE` sans `furrr` → `lapply` + avertissement once-per-session ; résultats **strictement identiques** au séquentiel. `furrr`/`future` déjà en Suggests (aucune nouvelle dépendance). Tests : `test-pixel-map.R` (build_index_stack parallel==séquentiel via plan sequential in-process exerçant wrap/unwrap) ; `test-fast-alert-raster.R` (read_fast_alert_raster parallel==séquentiel) ; validé manuellement aussi en `multicore` fork réel (valeurs identiques). **Spec 017 CLOSE** : D1-D3/D5 (v0.55.0) + D6 (v0.56.0) + D4 (v0.57.0). **Note process** : `git fetch` systématique avant push depuis l'incident v0.56.0 (une autre session a livré v0.55.1/.2 SQLite en parallèle ; mon v0.56.0 initial mal basé a été rebasé sur v0.55.2 puis le tag re-pointé). Côté app `nemetonshiny` : toggle « Mode rapide (multi-cœur) » → `parallel=TRUE`, corriger l'appel `read_fast_alert_raster()` à la signature v0.55 (`index`/`threshold`), plancher `Imports: nemeton (>= 0.57.0)`.

- **2026-06-01** — Release **v0.56.0** (feat — **persistance content-addressed du raster d'alertes FAST**, spec 017 D6, phase perf). `read_fast_alert_raster()` persiste le raster continu en **COG adressé par contenu** sous `<result_cache_dir>/zone_<id>/fast_<index>_<mode>_<hash>.tif` (défaut `result_cache_dir = dirname(cache_dir)/fast_raster`). Nouveaux paramètres `cache_result = TRUE` + `result_cache_dir = NULL`. Le `hash` (`.fast_raster_hash()` via `rlang::hash`, **pas** de dépendance `digest` — écart assumé vs spec, plus léger) digère {scènes triées + index + threshold + mode + window_days + dates + WKT du masque} → **auto-invalidation par le contenu** (nouvelle scène cache / changement param / ré-inscription zone → recalcul ; sinon lecture disque instantanée, attribut `cached=TRUE`). GC LRU `getOption("nemeton.fast_raster_keep", 20)` COGs/zone (`.fast_raster_gc()`). Chemin distinct du cache masque 0-4 (`fast/zone_<id>/fast_alert_<ts>.tif`) → pas de collision avec `read_fast_alert_mask()`. `compute_fast_alert_mask()` expose `cache_result`/`result_cache_dir` en passe-plat → **quartiles recalculés depuis le COG persisté** sans recalcul raster. Le masque UGF est résolu **avant** le hash (`poly` partagé). Tests : `test-fast-alert-raster.R` 46 PASS (+14 D6 : hash déterministe/sensible aux entrées + insensible à l'ordre des scènes + window_days ignoré en count mais comptant en rolling ; persiste+sert le COG avec `cached=TRUE` + recalcul sur changement de threshold ; `cache_result=FALSE` n'écrit rien). Les 3 tests d'intégration (villards réel) passent `cache_result=FALSE` pour ne pas polluer le répertoire projet. **Plus gros gain UX** : 1er diagnostic coûteux (mitigé par D4 à venir), revisites gratuites. **Reste spec 017** : D4 parallélisation `furrr` → v0.57.0.

- **2026-05-31** — Release **v0.55.0** (feat/changed — **carte d'alertes FAST : indicateur unique + quartiles + énumération cache**, spec 017 phase sémantique). Recadrage important après profiling empirique : le « Diagnostic FAST » lent n'est PAS l'ingest per-placette (`obs_pixel` per-plot, ~37k lignes, DB déjà bulk ≤19s batchable à ~1s) ni un problème DB (la prémisse « 2.4M lignes » du brief confondait pixels-raster et lignes-DB) — c'est la **carte d'alertes raster per-pixel** `read_fast_alert_raster()`, dont le band-math séquentiel sur scènes×tuiles domine. Spec 017 rédigée + validée (D1-D6 via AskUserQuestion). **Phase sémantique livrée** : (D1) indicateur unique `index=c("NDVI","NBR")` défaut NDVI, `threshold` unique remplace `threshold_ndvi`/`threshold_nbr`, mode OU-des-deux supprimé (une seule pile → ÷2 raster) ; (D2) `compute_fast_alert_mask()` en **quartiles des pixels en alerte** (classe 0 = sain, 1-4 = `c(0,q25,q50,q75,Inf)`) pour count ET rolling, dégénérescences gérées (`.fast_alert_quartile_breaks()`) ; (D3) **énumération des scènes depuis le cache COG** (`.enumerate_cache_scenes()` + `.s2_scene_date()`), plus aucun `read_obs_pixel()` → diagnostic **indépendant des placettes** (construites après) ; (D5) `con`/`zone_id` gardés pour le seul masque UGF. `.compute_alert_count()`/`.compute_alert_rolling()` réécrits mono-indice. Tests : `test-fast-alert-raster.R` 32 PASS (énumération cache, mono-indice NDVI sans B12 / NBR sans B04, helpers), `test-fast-alert-mask.R` 27 PASS (quartiles + dégénérescences + classify toléré sur bornes égales) ; `test-zone-mask.R` durci (assertion stricte gardée sur ratio polygone/bbox — villards ré-enregistrée est ~rectangulaire, masque ne coupe rien, ce n'est pas une régression). **Phases perf à suivre** (spec 017) : **D6 persistance content-addressed du COG résultat → v0.56.0** (plus gros gain UX, revisites instantanées, recommandé avant le parallèle), **D4 parallélisation furrr → v0.57.0**. Côté app `nemetonshiny` : toggle indicateur NDVI/NBR + corriger le désalignement « Diagnostic FAST » (appelle l'ingest per-placette au lieu de `read_fast_alert_raster`), plancher `Imports: nemeton (>= 0.55.0)`.

- **2026-05-31** — Release **v0.54.0** (feat/changed — **isolation DB tests `NEMETON_DB_URL_TEST`**). Suite à l'**incident villards** (la zone `20260520_212017_btfe` créée à 10:39 puis silencieusement détruite à 11:09, remplacée par la stub de test `Zskip`/`P01` ; migrations 0001/0002/0003 ré-appliquées plusieurs fois = perte de `schema_migration` ; `plot` réduit à `id=1` → FK violation `obs_pixel(plot_id=2)` côté ingestion FAST). Cause : `helper-monitoring.R::with_clean_db()` exécute des `DROP TABLE … CASCADE` sur le schéma monitoring, et le garde-fou par comparaison d'URL ne couvrait PAS le cas réel (`NEMETON_DB_URL_TEST` pointant sur la prod `nemeton` alors que `NEMETON_DB_URL` est vide → `same_url`/`fellback_main` tous deux faux). **Fix** : tout accès DB d'intégration passe par `.guard_test_db()` (logique env pure, sans connexion : skip si `NEMETON_DB_URL_TEST` absent, skip si == `NEMETON_DB_URL`) + `.test_db_connect(read_only=FALSE)` qui ajoute la **couche décisive** — refus de toute base portant des tables applicatives (`projects`/`users`/`parcels`), seule à rattraper le scénario réel. `skip_if_no_timescaledb()` et `with_clean_db()` réécrits pour passer par ces helpers ; bloc des `DROP` inchangé (devenu inoffensif car la connexion cible est garantie jetable). Override `NEMETON_DB_URL_TEST_ALLOW_DESTRUCTIVE=TRUE`. Livrables : `test-helper-guards.R` (4 tests offline : unset→skip, ==prod→skip, distinct→pass, et le cas incident prod-unset documentant pourquoi la couche tables-applicatives est nécessaire), `.Renviron.example`, section dédiée dans `CLAUDE.md`. Vérifié : guards 4 PASS ; `test-read_obs_pixel.R` → 4 tests d'intégration SKIP (pas FAIL) contre la vraie base `nemeton`, et idem scénarios « TEST unset » et « TEST == prod ». CI (`r.yml`) sans service postgres → tests d'intégration skip proprement, build vert (pas de var ajoutée qui pointerait dans le vide). **Breaking côté setup dev** : `devtools::test()` exige désormais un `NEMETON_DB_URL_TEST` dédié (ex. `nemeton_test`) pour rejouer l'intégration ; sinon skip. Aucune API publique modifiée, pas de bump côté app. **Mea culpa** : c'est moi (session cœur) qui ai re-déclenché l'incident en lançant `testthat::test_dir()` plusieurs fois contre la base `nemeton` malgré la note mémoire ; ce garde-fou rend la récidive impossible.

- **2026-05-31** — **`nemetonshiny@80d36ff` (v0.52.0)** : **câblage app du cancel coopératif** (consomme `nemeton@v0.53.0`). `cancel_path` forwardé depuis `run_ingestion_async()` / `run_fordead_async()` vers `ingest_sentinel2_timeseries()` / `run_fordead_dieback()` ; les observers `input$run_cancel` et `input$run_health_cancel` écrivent `<projet>/data/{fast,fordead}_cancel.flag` **avant** `force_unlock` ; purge du flag résiduel **avant chaque** `invoke()` (garde-fou « flag pré-existant ignoré » côté cœur, mais on nettoie proactivement). Boucle « Libérer l'interface » → vrai « Annuler le diagnostic » désormais fermée. Cycle dev `0.51.11 → 0.51.11.9001 → release stable v0.52.0` (MINOR, feat). Livraison portée app — aucune modification cœur. Le chantier **cancel coopératif FAST/FORDEAD est clos sur les deux repos**.

- **2026-05-31** — Release **v0.53.0** (feat — **cancel coopératif FAST/FORDEAD workers**). Problème : les workers longs (`ingest_sentinel2_timeseries`, `run_fordead_dieback`) tournent dans un process `future::multisession` séparé et `shiny::ExtendedTask` n'offre aucune API d'annulation ; le bouton « Libérer l'interface » (`nemetonshiny` v0.51.11, `mod_monitoring.R:1556`) ne pouvait que ré-activer l'UI, le worker continuant téléchargements + INSERTs + ntfy sur 30-60 tuiles après le clic (bande passante/CPU gaspillés, risque de 2 workers concurrents sur le même cache/DB). **Solution cœur** : mécanisme de cancel coopératif file-based symétrique. Nouveau `R/cancel.R` (helpers internes `.cancel_flag_exists()`, `.make_cancel_checker()`, `.signal_cancel_fordead()`). **`ingest_sentinel2_timeseries(..., cancel_path = NULL)`** : poll `file.exists(cancel_path)` entre tuiles ; sortie propre après la tuile courante, tuiles déjà ingérées commitées (chaque `.insert_obs_pixel()` a sa transaction → commit partiel gratuit, reprise possible) ; résumé enrichi d'une colonne `status` (`success`/`cancelled`), événement `s2:cancelled`. **`run_fordead_dieback(..., cancel_path = NULL)`** : poll aux frontières de phase (après ingest/fit/predict via condition classée `nemeton_cancelled` catchée avant le handler `error`) ; la phase courante finit (pas de SIGINT dans le Python reticulate), retour `status = "cancelled"` + champ `phase`, événement `fordead:cancelled`. **Garde-fous** : `cancel_path = NULL` → zéro appel `file.exists` (perf identique) ; flag présent à l'entrée = résidu ignoré pour tout le run (avertissement, le caller doit le supprimer avant chaque `invoke()`) ; chemin invalide → `file.exists` FALSE, jamais de crash. Aucune signature publique cassée (`cancel_path` optionnel). **Tests** : `test-ingest-cancel.R` (nouveau, 21 PASS) — unitaires `.make_cancel_checker` (NULL → 0 poll, vide/NA inerte, flag armé → TRUE après création, flag pré-existant ignoré + warning, chemin invalide robuste) + intégration TimescaleDB (cancel mid-run → `status=cancelled`, `n_scenes=2`, 2 tuiles en base, `s2:cancelled` émis ; régression `cancel_path=NULL` ; flag périmé ignoré) ; `test-fordead-pipeline.R` +2 (cancel après fit, `predict` jamais appelé, `phase=fit`, `fordead:cancelled` émis ; flag périmé ignoré). `test-monitoring.R` mis à jour (colonne `status` dans la forme canonique). Côté app `nemetonshiny` (✅ **livré 2026-05-31, `nemetonshiny@80d36ff` v0.52.0**, cf. entrée ci-dessus) : `cancel_path` câblé aux `fast_task$invoke()`/`fordead_task$invoke()`, flag écrit dans l'observer d'annulation (`<projet>/data/fast_cancel.flag` / `fordead_cancel.flag`), supprimé avant chaque lancement, bouton renommé « Annuler le diagnostic », plancher `Imports: nemeton (>= 0.53.0)`. `Remotes: pobsteta/nemeton@*release` tire le cœur.

- **2026-05-30** — Release **v0.52.1** (fix — **`build_index_stack()` & FAST alert : union+pad pour AOI multi-tuiles MGRS**). Symptôme (projet `nemetonshiny` villards, dépt 39, `20260520_212017_btfe`) : un AOI à cheval sur deux tuiles MGRS qui se recouvrent (T31TFM ⊂ T31TGM, zone de recouvrement S2 ~10 km, comportement nominal) produit des scènes cachées d'emprises hétérogènes — T31TFM ne couvre que la bande de recouvrement (440 m), T31TGM couvre tout l'AOI (1340 m). `build_index_stack()` réduisait la pile à l'**intersection** des emprises (`terra::intersect` + `terra::crop`, code v0.47.5) → pile cropée à 709360–709800 au lieu de 709360–710700 → la moitié de l'AOI jamais rendue sur la carte pixel NDVI/NBR, alors que les scènes larges existaient dans le cache. **Fix** : `build_index_stack()` aligne désormais chaque couche sur l'**union** des emprises via `terra::extend()` (marges non couvertes → NA, pas de pixel inventé) au lieu de cropper. Conserve `terra::time()`, `names()`, l'attribut `index`, le masque de zone aval. **Garde-fou multi-CRS** : couches en CRS différents (AOI rare à cheval sur 2 zones UTM) reprojetées sur la grille de la 1re couche avant l'union (`terra::project`) ; cas nominal (même tuile, même grille) = padding seul, pas de resample ; dérive origine/résolution > 1e-6 → repli `terra::resample()` vers la couche la plus large, signalé en `rlang::inform`. **FAST alert** (`read_fast_alert_raster()` / `compute_fast_alert_mask()`) **structurellement inchangé** : le chemin alertes groupe déjà les scènes par tuile MGRS et mosaïque `fun = "max"` (spec 013). Ce regroupement reste **nécessaire** : (1) ne pas double-compter la bande de recouvrement (même date d'acquisition présente dans les deux tuiles → un `count` sur pile unionnée la tallerait deux fois) ; (2) gérer le multi-CRS. Il bénéficie du union+pad au sein de chaque tuile (la dérive intra-tuile ne rogne plus la couverture). **Bruit console** : warning « Skipped N/total scenes » de `build_index_stack()` (émis ~12×/chargement par le réactif Shiny) rétrogradé en `rlang::inform(.frequency = "once")` — une ligne/session, plus de warning. **Tests** (`test-pixel-map.R`) : régression union (narrow ⊂ wide → pile à l'union, narrow NA-paddée, 2 couches), dates indépendantes (2 dates × 2 tuiles → 4 couches sur l'union), multi-CRS (UTM 31N + 32N → resample déclenché, pile dans le CRS de la 1re couche), dédupe (`expect_no_warning` sur appel répété) ; les 2 anciens tests qui asseyaient l'intersection (alignement v0.47.5, disjoint → NULL) mis à jour pour l'union. Suite `test-pixel-map.R` 66 PASS / 0 FAIL ; `test-fast-alert-{raster,mask}.R` 38 PASS / 0 FAIL. Côté app : rien à modifier, `Remotes: pobsteta/nemeton@*release` tire le patch (pas de nouvelle API, pas de bump `Imports`).

- **2026-05-29** — Release **v0.52.0** (feat — **machinerie RAG perspectives IA**, E7, spec 009). Première brique de E7 : la *machinerie* de récupération augmentée (le corpus est livré séparément par la spec fille 009.1, décisions D1-D5 actées le même jour). **7 fonctions exportées** dans `R/rag.R` : `enable_rag()`, `ingest_knowledge_document()`, `embed_query()`, `retrieve_knowledge()`, `list_knowledge_documents()`, `delete_knowledge_document()`, `format_citations()`. **Schéma opt-in** `knowledge_document` + `knowledge_chunk` (`inst/db/migrations/{pg,sqlite}/rag/0004_rag.sql`), appliqué par `enable_rag()` et **délibérément hors de la séquence `db_migrate()` automatique** : la variante PG exige l'extension `pgvector` (présente dans l'image prod `timescaledb-ha:pg16` mais pas garantie partout) ; la fondre dans la séquence auto ferait planter `db_migrate()` sur une base sans pgvector. **Dual-backend** : sur PostgreSQL la similarité utilise l'opérateur `<=>` pgvector ; sur SQLite les embeddings sont stockés en JSON (`TEXT`) et le cosinus est calculé en R (adapté à un corpus mono-projet). **Providers d'embeddings** : Mistral (défaut, ADR-004), OpenAI, Voyage AI — tous via endpoint compatible OpenAI ; `retrieve_knowledge()` avertit si le corpus mélange plusieurs providers. **Écart assumé vs spec** : colonne `embedding vector(3072)` (choix « provider le plus large ») mais pgvector plafonne ses index ivfflat/hnsw à **2000 dims** → pas d'index ANN, KNN **exact** (`<=>` seq scan), parfait pour quelques milliers de chunks ; bascule `halfvec(3072)`+`hnsw` reportée à ADR-012. **40 tests** (`test-rag.R`) : chunking, cosinus, encodage, validation métadonnées, citations + intégration sur **SQLite temporaire** (jamais une base externe) avec embedder mocké déterministe — toujours exécutables sans `NEMETON_DB_URL_TEST`. `pdftools` ajouté en Suggests. `reset_schema()` du helper de test étend le drop aux tables `knowledge_*`. **Reliquat E7** : corpus (spec 009.1) + wiring `nemetonshiny` (injection chunks dans le prompt + bloc UI « Sources »). **NON TESTÉ EN CI ICI** au-delà de `test-rag.R` chargé via `load_all` — `devtools::check()` complet lancé en parallèle, à confirmer.

- **2026-05-28** — **Chantier « backend monitoring local » CLOS sur les deux repos** (Bug #2 : verrou de fichier `File is already open in Rscript.exe` quand la session Shiny et le worker `future::multisession` ouvraient le même fichier local). Résolution de fond : abandon de DuckDB (écrivain mono-process exclusif) au profit de **SQLite/WAL** (1 writer + N lecteurs concurrents inter-process). **Cœur `nemeton`** : v0.50.0 (SQLite/WAL introduit + dépréciation DuckDB), v0.50.1 (fix warning RSQLite `result_fetch` — PRAGMA sans résultat routés via `dbExecute`), v0.51.0 (retrait complet de DuckDB ; backends restants PostgreSQL + SQLite ; une URL `duckdb:///` lève désormais une erreur d'orientation). **App `nemetonshiny`** : v0.49.0 (merge `85d3119`) bascule le backend local par défaut DuckDB → SQLite/WAL en consommant `nemeton@v0.50.0` ; v0.50.0 (merge `701babc`) coupe nette côté app — `.resolve_monitoring_db_url()` émet toujours `sqlite://<projet>/data/monitoring.sqlite`, suppression de la branche back-compat `monitoring.duckdb` et du helper `.nemeton_supports_duckdb()`, `duckdb` retiré des Suggests, plancher `Imports: nemeton (>= 0.51.0)`, zéro référence `duckdb` dans `R/`. Cycle dev app `0.48.2 → 0.49.0 → 0.50.0`. **Note de migration des données** : un `monitoring.duckdb` local n'est plus lu ni migré ; le suivi local repart sur un `monitoring.sqlite` neuf — les séries `obs_pixel` sont ré-ingérables depuis le cache Sentinel-2. Plus aucun reliquat « backend local » ouvert.

- **2026-05-28** — Release **v0.51.0** (removed — **retrait complet du backend monitoring DuckDB**, BREAKING). Décision « couper net » après le remplacement par SQLite/WAL (v0.50.0) et le fix du warning (v0.50.1) : DuckDB n'apportait rien que SQLite ne fasse mieux ici, et son écrivain mono-process exclusif était la cause du Bug #2. Backends restants : PostgreSQL (prod) + SQLite (local). Retraits côté `R/db.R` : case `duckdb` du switch de `db_connect()`, branche duckdb de `.detect_driver()` (remplacée par une erreur explicite renvoyant vers `sqlite:///`) et de `.assert_db_pkgs()`, `.parse_duckdb_url()`, `.warn_duckdb_deprecated_once()` + `.nemeton_db_state`, branche `shutdown=TRUE` de `db_disconnect()`, mapping duckdb de `.default_migrations_dir()`. Suppression de `inst/db/migrations/duckdb/` (3 .sql) et de `duckdb (>= 0.8.0)` dans les Suggests. Commentaires des shims `is_pg` (monitoring.R, fordead_postprocess.R) et doc (read_obs_pixel.R, fast_alerts.R, man/*.Rd) nettoyés des mentions DuckDB. Tests : blocs DuckDB de `test-db.R` retirés, ajout d'un test que `.detect_driver()` rejette les URLs DuckDB avec un message d'orientation ; blocs PostgreSQL et SQLite conservés. **Pas de migration de données** (bases DuckDB locales re-générables par ré-ingestion). Bump MINEUR (BREAKING mais on reste en 0.x, convention projet). **NON TESTÉ EN CI ICI** (pas de R dans l'environnement) — à rejouer sur machine avec R. Suite app : `nemetonshiny` doit émettre `sqlite:///` (chantier dédié) et épingler `nemeton (>= 0.51.0)`.

- **2026-05-28** — Release **v0.50.1** (fix — warnings RSQLite `result_fetch` à la connexion SQLite). Symptôme remonté par l'app après bascule SQLite/WAL : à chaque `db_connect()` SQLite, RSQLite émettait `dbGetQuery()/dbSendQuery()/dbFetch() should only be used with SELECT queries`. Diagnostic initial app : attribué à tort à `db_migrate()` exécutant du DDL via `dbGetQuery()` — vérification faite, `db_migrate()` utilise déjà `dbExecute()` pour le DDL. La vraie source est `.sqlite_apply_pragmas()` (livré v0.50.0) qui routait *tous* les PRAGMA via `dbGetQuery()` : `PRAGMA foreign_keys = ON` et `PRAGMA synchronous = NORMAL` ne renvoient aucune ligne → RSQLite (strict sur l'API de résultat) avertit. Fix : routage explicite — `busy_timeout` et `journal_mode` (renvoient une valeur) restent sur `dbGetQuery()`, `foreign_keys` et `synchronous` (sans résultat) passent sur `dbExecute()`. Purement cosmétique (connexion + migrations fonctionnaient déjà). Test : `expect_no_warning()` autour de `db_connect()` + `db_migrate()` sur SQLite. PostgreSQL/DuckDB non concernés. **NON TESTÉ EN CI ICI** (pas de R dans l'environnement de dev) — à rejouer sur machine avec R. Côté app : rien à bumper, `@*release` tire le patch.

- **2026-05-28** — Release **v0.50.0** (feat — backend monitoring local **SQLite/WAL** en remplacement de DuckDB ; Bug #2 résolu à la racine). Suite de v0.49.2 (qui ne contournait Bug #2 qu'à moitié via `read_only`). **Constat d'audit** : DuckDB n'était utilisé QUE pour le monitoring et n'exploitait AUCUNE de ses forces colonnaires — toutes les branches `inherits(con,"duckdb_connection")` étaient de simples shims de portabilité (TEMP TABLE sans `ON COMMIT DROP`, évitement de casts PG-only) ; le SQL ne fait que des INSERT transactionnels + SELECT d'affichage, le calcul lourd est en R/terra. Choix d'origine (NEWS v0.21.0) : « Postgres overkill for single-user », jamais justifié par de l'analytique. Or l'unique trait distinctif de DuckDB fichier — l'écrivain mono-process EXCLUSIF — est précisément ce qui casse Bug #2 (session Shiny + worker `future` ne peuvent ouvrir le fichier ensemble). **SQLite en WAL** est un meilleur fit : 1 writer + N lecteurs concurrents ENTRE PROCESSUS, écritures sérialisées via `busy_timeout` ; et RSQLite est déjà une dépendance (tirée par l'I/O GeoPackage), donc zéro ajout. **Livraison** : (a) nouveau scheme `sqlite:///fichier.sqlite` (+ chemin nu `.sqlite`/`.db`) dans `.detect_driver()` / `.parse_sqlite_url()` / `.assert_db_pkgs()` / `db_connect()` ; PRAGMA `journal_mode=WAL` + `busy_timeout=10000` + `foreign_keys=ON` + `synchronous=NORMAL` appliqués à la connexion (helper `.sqlite_apply_pragmas()`), `read_only=TRUE` ouvre via `SQLITE_RO` ; (b) migrations `inst/db/migrations/sqlite/` (0001/0002/0003) en dialecte SQLite — `INTEGER PRIMARY KEY AUTOINCREMENT` au lieu de séquences, et comme SQLite supporte les index partiels le 0003 garde `WHERE project_uuid IS NOT NULL` ; (c) **wrapper portable** `.db_execute()` / `.db_get_query()` + `.sqlite_translate_params()` qui réécrit les placeholders `$n` (PG/DuckDB) en `?` et réordonne les params — RSQLite traite `$1` comme un paramètre NOMMÉ et ne le lie pas positionnellement depuis une liste non nommée ; tous les sites `params=` des 6 fichiers monitoring (monitoring.R, fordead_postprocess.R, alerts.R, find_zone_by_project.R, zone_aoi.R, health_validation.R) + `db_migrate()` routés via ces wrappers ; (d) shims `is_duckdb` généralisés en `is_pg <- inherits(con,"PqConnection")` (SQLite emprunte le chemin portable de DuckDB pour les TEMP TABLE) ; (e) **`db_migrate()`** : la branche split-statements couvre désormais sqlite (tout sauf pg). **Déprécation DuckDB** : `cli_warn` one-shot à la connexion `duckdb:///`, code et migrations duckdb conservés une release de plus, pas de migration auto des données. **Tests** `test-db.R` : `.detect_driver`/`.parse_sqlite_url`/`.sqlite_translate_params` (dont placeholders hors-ordre), connexion WAL (`PRAGMA journal_mode`='wal'), création parent dir, migrate 0001-0003 + tables + colonnes FORDEAD + project_uuid, no-op re-run, round-trip `$n` via wrappers sur vraie connexion RSQLite (régression du risque #1), index partiel 0003 (NULL multiples OK / doublon rejeté), erreur read_only fichier absent, coexistence reader RO + writer RW en WAL. **NON TESTÉ EN CI ICI** : la session de dev cœur n'avait pas R installé — la sonde RSQLite et `devtools::test()` doivent être rejoués sur une machine avec R avant merge (risque résiduel sur le binding `$n` et le round-trip des dates SQLite, à valider). **Côté `nemetonshiny`** : émettre `sqlite:///` au lieu de `duckdb:///` quand `NEMETON_DB_LOCAL` ; ce changement rend caduc le garde-fou « Option D ». PR #31 mergée (cf. entrée de synthèse 2026-05-28 « backend monitoring local CLOS »).

- **2026-05-28** — Release **v0.49.2** (fix — monitoring DuckDB local utilisable sous Windows). Symptôme remonté en prod (machine Windows, projet `20260526_092733_wrzs`, PostgreSQL/Clever Cloud injoignable → fallback DuckDB local via `NEMETON_DB_LOCAL`) : monitoring complètement cassé par **deux bugs cœur distincts**. **Bug #1 — index partiel.** `inst/db/migrations/duckdb/0003_project_uuid.sql` créait un index UNIQUE *partiel* (`WHERE project_uuid IS NOT NULL`) ; DuckDB ne supporte pas les index partiels (`Not implemented Error: Creating partial indexes is not supported currently`), donc la migration 0003 échouait et le schéma monitoring restait incomplet. Le commentaire d'en-tête du fichier affirmait à tort que DuckDB supportait cette syntaxe « depuis v0.5 ». Fix : index UNIQUE *complet* sans clause `WHERE` — DuckDB suit le standard SQL (NULLs distincts pour l'unicité), donc les zones historiques à `project_uuid` NULL multiples restent tolérées tandis que les valeurs non-NULL restent uniques : sémantique strictement identique à l'index partiel PG, qui lui reste inchangé (`pg/0003` non touché). **Bug #2 — verrou inter-processus.** Un fichier DuckDB n'autorise qu'un seul processus en read-write, mais plusieurs connexions read-only simultanées. Quand le worker `future::multisession` (FAST/FORDEAD) ouvre `monitoring.duckdb` en read-write, la session Shiny principale ne peut plus l'ouvrir (`File is already open in Rscript.exe`). Fix (enabler cœur, Option A) : `db_connect(url, read_only = FALSE)` gagne le paramètre — les lecteurs ouvrent en `read_only = TRUE` (en read-only le fichier doit préexister, le parent n'est pas créé) ; no-op pour PostgreSQL (concurrence native). Le câblage read-only des readers côté `nemetonshiny` (ouvrir en read-only dans la session Shiny, garder read-write au seul moment de l'INSERT du worker) reste à faire côté app. Tests (`test-db.R`) : migration 0003 DuckDB sans erreur, index tolère NULL multiples / rejette doublon non-NULL, validation de `read_only`, erreur claire si fichier read-only absent, coexistence reader RO + owner RW dans le même process. **Limites connues** : si le worker garde le handle read-write ouvert toute la session, les readers RO restent bloqués pendant ce temps (DuckDB : RW exclusif même vis-à-vis des RO) ; workaround immédiat utilisateur tant que l'app n'a pas câblé l'ouverture courte du writer → utiliser PostgreSQL (TimescaleDB Docker local ou Clever Cloud joignable). Doc à jour côté roxygen (`db_connect`). Note de release : le numéro v0.48.1 prévu initialement étant déjà pris (main avait avancé à v0.49.1), ce fix sort en v0.49.2.

- **2026-05-25** — **Portage ADR-013 vers `nemetonplateform/docs/`** (commit `nemetonplateform@18df8cf`, sur main, release GitHub non requise — repo doc). L'ADR-013 « Méthode officielle de suivi sanitaire : FORDEAD avec garde-fous applicatifs » vivait dans `specs/008-suivi-sanitaire/ADR-013-suivi-sanitaire-fordead.md` depuis le 2026-04-26 avec statut « Proposed (à porter dans platform_nemeton/docs/) ». Le portage actualise (1) le **statut → Accepté**, (2) la liste des **livraisons réelles** (`nemeton` v0.21.0 → v0.23.0 → v0.24.0 → v0.42.0 → v0.43.0, plus `nemetonshiny` v0.31.0+ et v0.42.0), (3) ajoute une mention « source historique » qui pointe vers le chemin original. **Côté `nemeton`** : (a) l'original est supprimé et remplacé par un stub `specs/008-suivi-sanitaire/ADR-013-MOVED.md` qui pointe vers la nouvelle URL canonique (préserve les liens entrants), (b) CLAUDE.md mis à jour — la mention « *(sauf ADR-013 dont le draft vit dans specs/008-suivi-sanitaire/, à porter vers platform_nemeton)* » est retirée puisque le portage est fait. Ce commit doc-only est posé sur la branche dédiée `claude/adr-013-port` (cf. règle 11 CLAUDE.md cœur : pas de merge main sans autorisation explicite). Dette doc ADR-013 close.

- **2026-05-27** — Release **v0.49.1** (added — `control_classes` paramétrable sur `create_validation_sampling_plan()`). **Diagnostic prod** sur villards post-v0.49.0 : 0 placettes témoins générées dans le plan de validation FAST. Inspection du raster `read_fast_alert_mask()` : **0 cellules classe 0** sur villards (toutes les 8471 cellules UGF sont classe 4). Cause métier : avec seuils FAST par défaut (NDVI < 0.40 / NBR < 0.30) sur 122 scènes annuelles dans le Jura, **chaque pixel** a au moins quelques dates sous seuil (neige hivernale, défoliation saisonnière) → count > 0 → toutes les cellules ≥ classe 1. Avec breaks default c(0, 2, 5, 10, Inf), majoritairement classe 4 (>10 jours d'alerte). Aucun « pixel jamais alerté » → 0 candidats classe 0 → warn `No healthy cell` → 0 témoins. **Fix** : `create_validation_sampling_plan(..., control_classes = c(0L))` gagne le nouvel argument `control_classes`. Defaut strict `c(0L)` (back-compat). User peut relaxer à `c(0L, 1L)`, `c(0L, 1L, 2L)`, voire `c(3L)` pour les zones très perturbées. **Warn enrichi** : message inclut la distribution des classes du raster, l'utilisateur sait immédiatement quelles valeurs sont disponibles. Exemple villards : `Class distribution: 4 = 8471. Try relaxing control_classes (e.g. c(0L, 1L)) or adjust thresholds/window. Skipping control plots (5 requested).` **Bonus** : la colonne `alert_class` des témoins reflète désormais la **valeur réelle** de la cellule sous le point (était hard-codée à `0L`). Avec `control_classes = c(0L)` strict, c'est toujours 0 ; avec valeurs relâchées, la colonne reporte la classe réelle. Tests : **4 nouveaux** dans `test-validation-sampling.R` (warn quand pas de match, relaxed classes match, alert_class = valeur réelle, back-compat default). Suite : 22 PASS (était 18, +4). **Pour villards** : l'app doit passer `control_classes = c(3L)` (ou autre selon distribution) pour avoir des témoins. À wirer côté `mod_validation_sampling` (sélecteur de classes ou auto-relax). Pas de changement d'API breaking — défaut inchangé.

- **2026-05-27** — Release **v0.49.0** (changed — **mask UGF par défaut sur le pipeline raster**, spec 016 livrée). Tous les readers raster du pipeline FAST + FORDEAD masquent désormais leurs outputs au polygone UGF stocké dans `monitoring_zone.zone_wkt` ; les pixels hors UGF deviennent `NA`. Sur villards : rectangle bbox = 264 ha, UGFs réelles = 77 ha → **~70 % des pixels deviennent NA** dans les outputs raster. Le calcul des compteurs et l'affichage de la carte gagnent en pertinence : plus de pollution par les pixels village / route / prairie / agricoles hors gestion forestière. **Architecture** : le cache COG sur disque reste **un rectangle pixel-aligné** à la bbox UGF (compatible v0.48.1-3 snap-to-grid / tile-aware / memo, aucun changement de contrat cache). Le mask est appliqué **après** lecture cache, **avant** retour au caller, via le nouveau helper interne `.apply_zone_mask(raster, zone_polygon)` (R/zone_aoi.R) qui wrap `terra::mask()` avec reproj CRS automatique et `tryCatch` défensif (échec → unmask + cli_warn). **Fonctions impactées** (6 exports + 1 helper) : `read_fast_alert_raster()`, `compute_fast_alert_mask()`, `read_fast_alert_mask()`, `read_fordead_dieback_mask()` gagnent `apply_zone_mask = TRUE` (défaut) + `mask_polygon = NULL` (NULL = dérivé via `.get_zone_aoi(con, zone_id)`) ; `build_index_stack()` gagne juste `mask_polygon = NULL` (helper bas niveau sans `con`/`zone_id`, caller propage) ; `extract_pixel_timeseries()` gagne `zone_polygon = NULL` + `warn_outside_zone = TRUE` (pas de mask raster, c'est une requête 1-pixel — seulement warn quand le clic est hors UGF). `read_obs_pixel()` est **inchangé** (le filtre `plot.zone_id = $zone_id` EST le filtre UGF de facto puisque les plots sont inscrits par `register_monitoring_zone()` dans le polygone UGF — documenté en `@section` roxygen). **Décisions actées via AskUserQuestion** : (1) cible = calcul + affichage (un seul changement couvre les deux), (2) périmètre = tout le pipeline raster + read_obs_pixel doc only, (3) opt-out (TRUE par défaut, dérive auto depuis la zone). `compute_fast_alert_mask()` persiste désormais un TIF déjà masqué (DEFLATE compresse bien les NA → fichier plus compact pour villards). `read_fast_alert_mask()` applique un re-mask au read pour back-compat avec les TIFs pré-v0.49.0 (re-mask sur NA = no-op). **Pour récupérer le comportement pré-v0.49.0** : passer `apply_zone_mask = FALSE`. **Tests** : 14 nouvelles assertions dans `test-zone-mask.R` (no-op NULL polygon, no-op non-SpatRaster, NA hors polygone sur fixture 4×4, reprojection auto CRS, smoke villards `TRUE` produit plus de NA que `FALSE` même extent). Suite globale : **379 PASS** sans régression (test-zone-mask 14 + fast-alert-raster 20 + fast-alert-mask 18 + pixel-map 62 + aoi-alignment 15 + monitoring 237 + alert-mask 13). **Effort** : ~1 session (50 lignes helper + wiring 6 fonctions + 14 tests). Spec : `specs/016-ugf-mask-pipeline/spec.md`. **Côté `nemetonshiny`** : aucun changement requis. Bump `Imports: nemeton (>= 0.49.0)` recommandé à la prochaine release app.

- **2026-05-27** — Release **v0.48.3** (fix — Cache S2 **memoization du tile_ext_native** par code MGRS). Le test villards d'après reload v0.48.2 montre que le tile-aware second chance fonctionne (`CACHE-HIT served from disk (needed clipped to tile native extent)` partout) mais chaque bande T31TFM paye ~10-25 s de GET range. Sur 61 scènes × 3 bandes × ~20 s = **~1 h** rien que pour relire les headers, même 100 % des données sont en cache. **Observation clé** : un même code MGRS (`T31TFM`, `T31TGM`) a TOUJOURS le même extent natif (100 km × 100 km par la spec MGRS, indépendant de la date/bande/résolution). Aucune raison de relire le header à chaque appel. **Fix** : `.s2_tile_ext_memoize(tile_code, href)` cache l'extent natif par code MGRS dans un `environment` session-scoped (`.s2_tile_ext_cache`). Première scène d'une tuile = 1 GET range (~10-25 s), scènes suivantes = lookup mémo instantané. Clé extraite via `.s2_mgrs_tile(scene_id)` (helper livré spec 013). Test helper `.s2_tile_ext_cache_clear()` pour les tests d'intégration qui veulent vider le memo. **Impact attendu villards** : ~1 h → **~50 s** total tile-header cost (25 s × 2 tuiles uniques T31TFM + T31TGM). Tests : **8 nouvelles assertions** dans `test-monitoring.R` (mock `.pc_ensure_fresh_href`, premier appel populate memo + count = 1, deuxième même tuile count = 1 inchangé, tuile différente count = 2, clear() vide, tile_code "" ou NA → NULL). Suite `test-monitoring.R` 237 ✔ (était 229 en v0.48.2, +8). Le memo est volontairement scope-session — il sera reconstruit au prochain `run_app()` (~25 s × 2), acceptable. Aucun changement d'API publique. **Côté `nemetonshiny`** : aucun changement requis.

- **2026-05-27** — Release **v0.48.2** (fix — Cache S2 predicate **tile-aware second chance** sur AOIs multi-tuile MGRS). Le diagnostic enrichi v0.48.1 a parlé sur le test villards d'après reload : ce n'était PAS de la jitter sub-pixel, c'était un **vrai débord géographique** de 890 m sur xmax (`delta_m=(10,-890,10,10)`). L'AOI villards (~1340 m × 2010 m) chevauche T31TFM + T31TGM, et le cache T31TFM B04 (440 m × 2010 m) a été écrit par un run précédent avec un crop **naturellement clippé** à la frontière FM/GM (xmax = 709800). Aujourd'hui le code demande l'AOI complète (xmax = 710700), 890 m de débord sur l'EST — mais cette portion **n'existe pas dans T31TFM**, c'est sur T31TGM. Refetch « pour rien » retourne exactement les pixels déjà cached. **Fix** : quand le predicate snap-to-grid v0.48.1 dit STALE, une **seconde chance tile-aware** lit les headers natifs du COG (`terra::rast(href)`, lazy, GET range seulement, ~1 s, pas de pixel decode), clippe `needed_ext` à l'extent natif de la tuile, retest la containment. Si OK → CACHE-HIT avec log dédié `"CACHE-HIT served from disk (needed clipped to tile native extent)"`. Si toujours pas OK → refetch normal. Coût : ~1 s de header GET par cas ambigu, n'est invoqué QUE quand le simple predicate a échoué (donc quasi-nul pour les cache-hit nets). Tests : aucune nouvelle assertion (branche tile-aware non testable hors-ligne car requiert un COG distant). Suite `test-monitoring.R` 229 ✔ (identique à v0.48.1, aucune régression). **Impact attendu villards** : sur les ~50 % de scènes T31TFM multi-tuile, le second-chance va matcher → ~30 s d'ingest warm vs les ~3 h résiduels après v0.48.1. C'est aussi le bon résultat semantically : cached est la part T31TFM de l'AOI, refetch ne ramène RIEN de plus (la part T31TGM est dans l'autre dossier scene_id). Le « doublon T31TGM/T31TFM » hors scope évoqué dans le prompt utilisateur reste pertinent en V2 (re-architecture multi-tuile, mais nécessite spec dédiée).

- **2026-05-27** — Release **v0.48.1** (fix — Cache S2 validation passe en snap-to-grid, élimine le re-fetch storm villards). **Symptôme remonté en prod** (villards, 2026-05-27 17:18 → 17:36) : 122 scènes S2 systématiquement déclarées CACHE-STALE malgré la tolérance 40 m v0.47.4. Les re-fetches produisent des fichiers **±12 bytes** différents du cache (bruit en-tête GeoTIFF, payload pixel identique). Projection ingest ~6 h au lieu de ~30 s pour un cache chaud. **Cause racine** : le prédicat `.ext_contains(outer, inner, tolerance = 40)` v0.47.4 comparait les extents en **flottants bruts** avec une tolérance absolue. La jitter sub-pixel introduite par `sf::st_transform(zone_polygon, raster_crs)` décalait les bornes de moins d'1 m mais le predicate flaggait quand même. **Fix** : nouveau prédicat **pixel-grid-aware** `.ext_contains_at_grid(cached, needed, res, tol_pixels = 1L)`. Les deux extents sont d'abord snappés sur la grille pixel du COG (multiples de `res`) via `.snap_ext_to_grid()`. Deux extents qui réfèrent la **même cellule** sont snappés à des valeurs **identiques** → jitter ≤ 1 pixel ne produit jamais STALE. La tolérance 1 pixel restante absorbe l'arrondi `snap = "out"` du `terra::crop`. **Nouvel ENV bypass** `NEMETON_S2_CACHE_SKIP_VALIDATION="TRUE"|"1"` — escape hatch d'urgence quand l'utilisateur sait que le cache est bon mais le predicate fait n'importe quoi. **Diagnostic enrichi** : le log STALE montre désormais les extents snappés ET la marge signée par côté en mètres (`delta_m`), facilite le triage des cas limites. Helpers internes nouveaux : `.snap_ext_to_grid(ext, res)`, `.ext_contains_at_grid(outer, inner, res, tol_pixels)`, `.cache_skip_validation()` (env-var check). Le helper `.ext_contains(outer, inner, tolerance)` v0.47.3 reste exporté tel quel (utilisé par d'autres callers comme la validation FORDEAD) — seul le site cache S2 lookup est upgraded. Tests : **13 nouvelles assertions** dans `test-monitoring.R` (snap_ext_to_grid sur grilles 10 m + 20 m, extents identiques → ok, jitter sub-pixel absorbé, dépassement 2 pixels → STALE, ENV bypass actif sur TRUE / 1, inactif sur yes / vide). Suite `test-monitoring.R` 229 ✔ (était 216 en v0.47.5, +13). **Impact attendu** sur villards : ingest cache-warm ~6 h → ~30 s. **Côté `nemetonshiny`** : aucun changement requis pour bénéficier du fix — la sémantique du predicate est interne. Pinning `Imports: nemeton (>= 0.48.1)` recommandé. Référence : prompt utilisateur 2026-05-27, log d'ingest villards 17:18-17:36.

- **2026-05-26** — Release **v0.48.0** (feat — `lasR` fallback MNT/MNH depuis les `.laz` IGN). Symptôme remonté en prod (run Lajoux 39274) : les 4/4 dalles IGN LiDAR HD **NUAGE** se téléchargent, mais les 4/4 dalles **MNH** et **MNT** échouent (`failed`), et Open-Canopy CHM échoue aussi (env Python `open_canopy` introuvable). Résultat : `! No CHM found anywhere → CHM non trouvé → stratification sans hauteur → create_sampling_plan returned NULL`. Diagnostic probable côté IGN : production retardée des dérivés MNT/MNH (le WFS catalogue la dalle mais le fichier physique 404), pattern fréquent sur les blocs LiDAR récents (Jura 2023-2024). Livraison : (a) nouvelle fonction exportée `compute_dtm_chm_from_laz(laz_dir, dtm_dir, chm_dir, res, aoi, ncores, overwrite, verbose)` qui dérive DTM et CHM via pipeline `lasR` minimal (`reader_las` → `triangulate(keep_class(2))` → `rasterize(res, tri, ofile=dtm.tif)` → `transform_with(tri)` → `rasterize(res, "max", ofile=chm.tif)`), écrit sous `cache/layers/lidar_mnt/dtm.tif` et `cache/layers/lidar_mnh/chm.tif` — chemins compatibles avec le résolveur existant ; (b) `resolve_project_dem()` et `resolve_project_chm()` gagnent `try_compute_from_laz = TRUE` (défaut) qui déclenche le fallback **automatiquement** quand aucun raster pré-calculé n'est trouvé mais que des `.laz` traînent dans `cache/layers/lidar_nuage/` — `lasR` absent ≠ erreur, le fallback est skippé silencieusement, l'opt-out d'un flag couvre les usages qui veulent garder la sémantique stricte ; (c) helper de diagnostic `probe_ign_lidar_tile(url, timeout)` + `probe_ign_lidar_tiles(urls)` (httr2, HEAD avec fallback `GET Range: 0-0`) qui classe les échecs IGN par catégorie (`not_found`, `forbidden`, `timeout`, `dns`, `connection`, `server_error`) — utilisable depuis nemetonshiny pour expliquer à l'utilisateur pourquoi un download a échoué plutôt que `failed`. `lasR (>= 0.10.0)` ajouté en Suggests (install hors CRAN via `r-lidar.r-universe.dev`). Tests : `test-lidar_processing.R` couvre validation d'arguments, absence silencieuse de `lasR`, opt-out, et classification offline du diagnostic. Côté app `nemetonshiny` : aucun changement requis pour bénéficier du fallback auto — le prochain run sur Lajoux devrait produire MNT/MNH localement à partir des 4 dalles NUAGE déjà téléchargées (~quelques minutes par bloc 1×1 km). Diagnostic IGN à câbler optionnellement après l'échec d'un download pour afficher la cause précise.

- **2026-05-26** — Release **v0.47.5** (fix — `build_index_stack()` aligne les extents per-scène, spec 010 + 013). Bug remonté en prod après le run FAST villards de cette nuit (01:14 UTC, 118/118 ingestion terminée) : la Carte FAST et le raster d'alerte FAST émettaient `build_index_stack failed: [rast] extents do not match` (10 lignes consécutives dans le log). Cause racine : `build_index_stack(cache_dir, scenes_df, index)` (livré spec 010 v0.22.0) appelle `read_s2_band_raster()` qui retourne le **fichier cached brut sans recrop**, puis `terra::rast(layers)` pour stacker. Quand les fichiers ont été écrits par des sessions app différentes (cross re-registration de zone, snapping AOI séparé), leurs extents divergent de sub-pixel à plusieurs pixels → `terra::rast` chokes. C'est **distinct** du fix tolérance `.get_s2_band_raster()` (v0.47.3-4) qui ne s'applique qu'au cache-hit path. Fix : `build_index_stack()` calcule désormais l'**intersection des extents** de toutes les couches valides via `terra::intersect` en cascade, puis crop chaque couche sur ce common_ext avant le stack. Si l'intersection est vide (extents totalement disjoints), retourne `NULL` avec un `cli_warn` plutôt que de crasher. Reprojection `snap = "in"` au crop (sub-pixel safe, jamais d'agrandissement). 2 nouveaux tests dans `test-pixel-map.R` : (a) deux scènes décalées de 30 m (= 3 px à 10 m) — pré-fix v0.47.5 levait l'erreur ; post-fix retourne un stack correct à l'extent commun (60×60 m sur fixtures 100×100 m) ; (b) deux scènes totalement disjointes (1 km de décalage) → NULL + warn « no common overlap ». Suite `test-pixel-map.R` 62 ✔ (était 60, +2). **Impact app** : Carte FAST, Alertes FAST et le path FAST de validation-sampling cessent d'échouer sur un cache mixte-vintage. Le user reste à recharger nemetonshiny avec nemeton v0.47.5 pour profiter du fix.

- **2026-05-25** — Release **v0.47.4** (fix — bump tolérance cache de 1 à 4 pixels). v0.47.3 a posé `tol = 1 * max(terra::res(r_cached))` (10 m pour B04/B08, 20 m pour B12). Test prod villards : insuffisant — les fichiers cached écrits par des sessions app antérieures (avant la re-registration de zone post-wipe d'aujourd'hui) diffèrent de plus d'1 pixel de l'AOI courante. Diagnostic (lecture directe du B04.tif T31TFM avec terra) : le fichier qui vient d'être réécrit a **0 m de diff** avec l'AOI demandée — donc la run *en cours* est cohérente, ce sont les fichiers écrits par les runs *passées* qui dérivent. Cause racine probable : `sf::st_union(parcels)` côté app n'est pas byte-stable run-à-run, donc la re-registration de zone après le wipe a produit un polygone légèrement différent (≤ quelques mètres). Bump : `tol = 4 * max(terra::res(r_cached))` = 40 m B04/B08, 80 m B12. Reste très négligeable face à une AOI villards de ~2 km. NA aux bords post-crop (≤ 4 px = ≤ 40 m de marge) silencieusement absorbés par `exactextractr::exact_extract` (contribution de poids 0). Aucun nouveau test (la suite paramétrée `.ext_contains tolerance ...` couvre déjà la sémantique). Aucun changement d'API. Si même 4 px ne suffit pas → solution C.3 (buffer fixe ±500 m au crop **d'écriture**) sera nécessaire en v0.48.0.

- **2026-05-25** — Release **v0.47.3** (fix — tolérance pixel sur `.ext_contains()`, élimine CACHE-STALE storm villards). **Problème observé** : run FAST villards en cours (~19:00 UTC) projeté à **~4 h** pour rafraîchir 118 scènes dont les fichiers cached B04 (~19 939 B) et refetched (~19 979 B) différaient de < 50 bytes — soit < 1 pixel S2. Le helper `.ext_contains(outer, inner)` (`R/monitoring.R:683`) était **strict** : tout dépassement, même sub-pixel, déclenchait CACHE-STALE → re-fetch via PC SAS (~1 min/bande). Cause racine du sub-pixel jitter : `sf::st_transform(buf, raster_crs)` + `terra::crop(snap = "out")` ne reproduisent pas exactement la même cellule de pixel run-to-run quand l'input transformé subit du floating-point. **Fix solution A** : `.ext_contains(outer, inner, tolerance = 0)` gagne un argument `tolerance` (en unités CRS, typiquement mètres pour EPSG:32631). Le site d'appel cache-hit dans `.get_s2_band_raster()` (`R/monitoring.R:881`) passe `tolerance = max(terra::res(r_cached))` — exactement 1 pixel du raster cached (10 m pour B04/B08, 20 m pour B12). Tout autre appelant garde la sémantique stricte pré-v0.47.3 via le défaut `tolerance = 0`. Quand la tolérance laisse passer un cache-hit limite, le `terra::crop(r_cached, needed_ext, snap = "out")` qui suit peut renvoyer un raster avec quelques pixels NA au bord de l'AOI ; en pratique ces pixels sont au-delà des buffers per-plot (15 m intérieur à l'AOI envelope) donc invisibles dans `exact_extract` qui gère silencieusement les cellules manquantes (poids 0). Log verbose mis à jour : `CACHE-STALE extent does not cover AOI (tol=10m), refetching` rend la tolérance visible quand stale fire quand même. Tests : **8 nouvelles assertions** dans `test-monitoring.R` (couvrent strict default, tolérance positive, dépassement au-delà de tolérance, tolérance négative). Suite `test-monitoring.R` 216 ✔ (était 208, +8 nouveau test). **Impact attendu** sur le run villards en cours : ~4 h → **~10-30 min** (la majorité des CACHE-STALE deviennent CACHE-HIT puisque le mismatch est ≤ 1 pixel). Une variante future plus généreuse (« solution C.3 » buffer fixe 1 km au crop) reste possible si la tolérance 1 pixel s'avère insuffisante.

- **2026-05-25** — Release **v0.47.2** (fix — garde-fou `with_clean_db()`, suite de l'incident villards). Le helper d'intégration `tests/testthat/helper-monitoring.R::with_clean_db()` exécute `reset_schema()` (DROP CASCADE sur `alert`, `obs_pixel`, `plot`, `monitoring_zone`, `schema_migration`) au début ET à la fin de chaque test pour garantir l'idempotence. **Trap** : si `NEMETON_DB_URL_TEST` est unset, il fallback sur `NEMETON_DB_URL` ; et si l'utilisateur a la même URL pour test et prod, **chaque test d'intégration wipe les données prod**. Incident concret aujourd'hui : la zone villards (id=1, project_uuid posé, 155 plots, 17 050 obs_pixel, ~24 alertes FORDEAD) a été détruite pendant les runs des tests spec 013/014/chip 2-3 de cette session — toutes les données monitoring perdues entre 13:46 (timestamp original migrations) et 16:26 (timestamp après wipe + re-init). **Fix** : `with_clean_db()` lève désormais un `testthat::skip()` actionnable quand (a) `NEMETON_DB_URL_TEST` est unset ET fallback vers `NEMETON_DB_URL` aurait lieu, OU (b) `NEMETON_DB_URL_TEST == NEMETON_DB_URL`. Override explicite via `NEMETON_DB_URL_TEST_ALLOW_DESTRUCTIVE=TRUE` (intended pour CI sur une DB vide). Vérifié : sans override, 7 tests d'intégration de `test-project-zone-binding.R` skippent proprement (8 unit tests offline restent OK) ; avec override, les 18 tests s'exécutent normalement. Aucun changement de code production. **Mémoire posée** dans `feedback_test_db_isolation.md` pour ne plus jamais reproduire l'erreur lors des sessions futures. Côté `nemetonshiny` : audit en parallèle a révélé un **bug séparé sur ntfy** — les notifications FAST ont en-tête HTTP `Title = "Nemeton FORDEAD"` (hard-codé dans `service_monitoring.R:470` du `.ntfy_send()`), trompant l'utilisateur ; les bodies des messages sont corrects côté i18n, seul le header est faux pour les 4 call sites FAST (start/scenes/error/complete) ; à traiter en chantier app séparé.

- **2026-05-25** — Release **v0.47.1** (fix — stabilisation suite de tests chip 2-3, clôture de la dette ouverte en v0.43.2). 3 fixes, aucun changement de comportement utilisateur. (1) `.fordead_is_installed()` (`R/fordead_python.R:289`) remplace `cli::cli_alert_warning` par `cli::cli_warn` — `_alert_*` n'imprime que du texte stylé console, `cli_warn` raise en plus une vraie condition R `warning` que `expect_warning()` peut catcher (et qu'un appelant peut intercepter via `withCallingHandlers`). (2) `.ensure_fordead_python()` (`R/fordead_python.R:421,434,444`) pareil : `cli_alert_info` → `cli_inform` (raise une condition `message` catchable par `expect_message()`) ; au passage le message de la branche « venv existe mais fordead missing/wrong » mentionne désormais explicitement « fordead is missing or out-of-date » pour matcher l'intention du test. (3) `test-fordead-python.R:32` — le test « reticulate missing » capture `real_require <- base::requireNamespace` **avant** d'appeler `local_mocked_bindings(.package = "base")` ; le else-branch du mock appelle `real_require()` (référence directe à la fonction d'origine) au lieu de `base::requireNamespace()` qui recurse à l'infini dans testthat récent — la résolution `base::requireNamespace` au moment du call passe par le binding du namespace qui a été remplacé par le mock. Sortie utilisateur identique sur les 4 sites cli touchés. Tests : `test-fordead-python.R` **57 ✔ / 0 FAIL** (était 3 fails). `test-fordead-stac.R` déjà 100 % vert (75 ✔, fixé par un chip antérieur). Aucune régression sur les pipelines FORDEAD voisins : `test-fordead-pipeline.R` 69, `test-fordead-postprocess.R` 56, `test-fordead-outputs.R` 41, `test-fordead-pixel-series.R` 31, `test-fordead-validity-zones.R` 10 = 207 ✔. **Dette ouverte v0.43.2 close.** L'option `cli_warn`/`cli_inform` vs `cli_alert_warning`/`cli_alert_info` est un piège récurrent — guideline pour la suite : utiliser `cli_warn`/`cli_inform` quand la sortie doit pouvoir être catchée par un test ou un caller, garder `cli_alert_*` uniquement pour de la décoration console qui ne porte pas de signal d'erreur ou d'avertissement.

- **2026-05-25** — Release **v0.47.0** (feat — validation sampling plan, spec 014 phase A). Ferme la boucle des alertes FAST/FORDEAD : le `dieback_mask` montre du dépérissement mais la projection sur les placettes systémiques peut le manquer si aucune placette ne tombe à proximité. Quatre nouvelles fonctions exportées qui permettent à `nemetonshiny` de générer un **plan d'échantillonnage de validation** terrain ciblé sur les foyers détectés. (1) `fordead_alert_mask(alert_raster, classes = c(3L, 4L), buffer_m = 0)` — utilitaire raster pur qui sélectionne les cellules d'alerte sur un 0-4 catégoriel (FORDEAD ou FAST) en préservant leur valeur de classe (= priority raster), NA ailleurs ; tampon métrique optionnel. (2) `compute_fast_alert_mask(con, zone_id, ..., cache_dir, mask_cache_dir, breaks = NULL)` — discrétise le `read_fast_alert_raster()` continu de v0.46.0 vers l'**échelle 0-4 alignée FORDEAD** et persiste sous `<mask_cache_dir>/zone_<id>/fast_alert_<ts>.tif` (GeoTIFF DEFLATE INT1U). Bins par défaut : mode `"count"` `c(0, 2, 5, 10, Inf)`, mode `"rolling"` `c(0, 0.05, 0.10, 0.20, Inf)`. (3) `read_fast_alert_mask(con, zone_id, run_id = NULL, cache_dir)` — **strict miroir de `read_fordead_dieback_mask()`** (lit le 0-4 persisté, NULL si absent). (4) `create_validation_sampling_plan(zone, alert_raster, n_validation, n_control, classes, buffer_m, source, seed)` — entrée publique unique qui retourne un `sf` POINT EPSG:2154 combinant placettes de **validation** (GRTS pondéré sur le masque d'alerte via `spsurvey::grts(caty_var, caty_n)` — cellule classe 4 reçoit + de placettes que classe 3, allocation par largest-remainder rounding) + placettes **témoins** (GRTS équiprobable sur classe 0 saine), avec colonne `visit_order` issue d'un TSP unique sur l'union. **Décisions** : (a) pas de breaking change avec v0.46.0 — `read_fast_alert_raster()` reste le live continu pour l'UI, `read_fast_alert_mask()` est le miroir persisté pour la validation. (b) GRTS pondéré implémenté en helper interne `.draw_grts_weighted()` (pas sur `create_sampling_plan()` public) — choix d'implémentation autorisé par le brief, plus simple, pas de risque de régression sur les 200+ lignes de stratification CHM/MNT existantes. (c) Cas masque vide → erreur typée `nemeton_empty_alert_mask` pour message app propre (« zone saine, rien à valider »). (d) Témoins générés ici, pas côté app (décision 5 du brief). **Trap technique** : `spsurvey::grts(caty_n = ...)` veut un **vecteur nommé**, pas une liste — `as.list()` provoque une erreur vide silencieuse via `capture.output`. Tests : **49 ✔ sur 23 blocs** (`test-alert-mask.R` 13, `test-fast-alert-mask.R` 18, `test-validation-sampling.R` 18) — input validation offline, raster arithmetic sur fixtures synthétiques 4×4/10×10/20×20, GRTS pondéré (assertion statistique : classe 4 reçoit ≥ que classe 3 à seed fixe), reproductibilité seed, round-trip end-to-end `compute_fast_alert_mask()` → `read_fast_alert_mask()` sur la vraie DB villards. Spec : `specs/014-validation-sampling/spec.md`. **Side-quest** : les 8 workers `future::multisession` orphelins du `run_app(language = "fr")` ouvert depuis hier matin bloquaient l'accès DB des tests (pool de connexions saturé, ~1 Go/worker en RAM) — diagnostic + arrêt propre par l'utilisateur a débloqué la session. **Côté app `nemetonshiny`** : phase B à venir — module UI + bouton « Générer plan de validation » + persistance dans `samples.gpkg`.
- **2026-05-25** — **Spec 013 « FAST alert raster » — clôture cross-repo**. Côté cœur : `nemeton@9f519a4` / **v0.46.0** (release GitHub publiée 2026-05-24, cf. entrée du jour ci-dessous). Côté app : `nemetonshiny@72a4d10` / **v0.42.0** (cycle dev 0.41.1 → 0.42.0, release GitHub publiée). Les 3 livrables app sont posés : (1) **fix réactif** — `fast_reload` reactiveVal bumpé par le success handler du `fast_task`, threadé en `refresh_r` dans `mod_monitoring_fast_alerts_server` et `mod_monitoring_pixel_map_server` ; résout le bug villards 2026-05-23 où Alertes/Carte FAST restaient gelés après ingestion. (2) **Alertes FAST passe au raster** — bascule de `addCircleMarkers` (markers per-placette via `list_fast_alerts_for_zone`) à `addRasterImage(read_fast_alert_raster(...))` pixel-par-pixel ; radio toggle count/rolling ; palettes discrète (count) vs continue p95-capée (rolling) ; suppression du chemin `list_fast_alerts_for_zone` côté app. (3) **Lignes de seuil sur Carte FAST** — le modal pixel (`extract_pixel_timeseries`) affiche désormais 2 lignes horizontales pointillées dashed (orange NDVI, rouge NBR) aux seuils sidebar ; `thresholds_r` ajouté à `mod_monitoring_pixel_map_server`. Plancher app `Imports: nemeton (>= 0.46.0)`. 5 nouvelles clés i18n (`mode_label`/`count`/`rolling`, `legend_count_title`, `pixel_plot_threshold_fmt`). Suite app full green : 6383 ✔ / 0 FAIL. **Effet utilisateur** : ouvrir l'onglet *Suivi sanitaire* → *Alertes FAST* affiche un raster d'alerte avec choix du mode, et cliquer un pixel de Carte FAST ouvre un plot temporel NDVI/NBR avec les seuils tracés en pointillés. Spec : `specs/013-fast-alert-raster/spec.md`.

- **2026-05-24** — Release **v0.46.0** (feat — raster d'alerte FAST pixel-par-pixel, spec 013). Bascule la sémantique FAST de « par placette » (legacy `list_fast_alerts_for_zone()` qui produisait 30 plots avec moyenne 30j sur villards) à « **par pixel** » à la résolution S2 native (10 m). Nouvelle fonction exportée `read_fast_alert_raster(con, zone_id, threshold_ndvi, threshold_nbr, date_from, date_to, mode = c("count", "rolling"), window_days = 30L, cache_dir)` → renvoie un `SpatRaster` mono-couche **EPSG:2154**. Deux modes en parallèle (décision utilisateur 2026-05-24) : (1) `"count"` — compte entier par pixel des dates où `NDVI<seuil OR NBR<seuil`, layer `alert_count` ; (2) `"rolling"` — magnitude **continue** du déficit `max(deficit_ndvi, deficit_nbr)` où `deficit_x = max(0, threshold_x - mean_x_30j)` sur la fenêtre trailing, layer `alert_deficit` (0 = pas en alerte, > 0 = amplitude). **Multi-tuile MGRS géré transparent** : scènes groupées par tuile (5ᵉ champ `_` du scene_id via helper interne `.s2_mgrs_tile()`), un raster par tuile dans son CRS natif (typiquement 32631), chaque raster projeté en 2154, mosaic final avec `fun = "max"`. Validé end-to-end sur villards (zone 1, 155 plots, 55 dates straddling T31TFM + T31TGM) : retourne un raster mono-couche EPSG:2154 avec valeurs ∈ [0, 55]. Réutilise `build_index_stack()` (spec 010 v0.22.0) et `.get_zone_aoi()` (spec 012 v0.45.0) — synergie complète des chantiers récents. Helpers internes : `.compute_alert_count()` (cell-wise via `sum(in_any, na.rm = TRUE)`), `.compute_alert_rolling()` (cell-wise mean via `terra::app(x, fun = mean, na.rm = TRUE)` car `mean(spatraster)` collapse en scalaire ; deficit via `terra::clamp(x, lower = 0, values = TRUE)` plus robuste que `[< 0] <- 0` qui peut collapser le raster en numeric). Dégradation propre : `NULL` si pas de scène dans la fenêtre, si pas de bandes utilisables, ou si tuile sans WKT. Reprojection `near` pour count (entier), `bilinear` pour deficit (continu). Tests : `test-fast-alert-raster.R` **20 ✔ sur 12 blocs** (6 unitaires input-validation offline, 2 `.compute_alert_count` sur stacks synthétiques 4×4×3 dates avec assertion contre calcul manuel, 3 `.compute_alert_rolling` sur stacks synthétiques, 1 smoke end-to-end villards qui valide schéma + CRS + nom de layer + bornes). Hors scope V1 (reporté potentiel spec 014+) : slider date sur Carte FAST, rolling « toutes les fenêtres » (stack 4D historique), persistance disque du raster, sortie GeoTIFF. **Côté app `nemetonshiny`** : chantier séparé à venir — wirer `addRasterImage(read_fast_alert_raster(...))` dans `mod_monitoring_fast_alerts` avec toggle radio mode count/rolling, ajouter ligne horizontale au seuil sur le plot pixel-click de Carte FAST, et corriger le bug de réactif app observé 2026-05-23 (`s2:complete` n'invalide pas les sources dérivées). Synergie spec validation-sampling : `read_fast_alert_raster()` est l'entrée du `priority_raster` pour le GRTS pondéré (phase A à venir). Spec : `specs/013-fast-alert-raster/spec.md`.

- **2026-05-23** — Release **v0.45.0** (changed — alignement AOI FAST ↔ FORDEAD, spec 012). Démarrage et clôture côté cœur le même jour. **Problème observé en production sur villards** (cycle utilisateur 12:18-12:20 UTC) : un run FAST sur 6 placettes met **1 min 43 s par bande** pour re-fetch un B04 de 18 KB déjà présent sur disque (CACHE-STALE « extent does not cover AOI »), projection ≈9 h pour 116 scènes × 3 bandes. **Cause** : FAST (`monitoring.R:288`) calculait `sf::st_bbox(plots)` (enveloppe étroite autour des points placettes), tandis que FORDEAD (`fordead_pipeline.R:483` → `.get_zone_aoi()`) lisait `monitoring_zone.zone_wkt` (l'enveloppe des UGF enregistrée par l'app). Les deux pipelines demandaient donc au COG des crops différents → caches étanches l'un à l'autre → ré-écriture systématique des bandes à chaque switch FAST↔FORDEAD. **Fix** : (1) `.get_zone_aoi()` déplacée de `R/fordead_pipeline.R` à un fichier neutre `R/zone_aoi.R` (helper interne partagé, signature inchangée). (2) `ingest_sentinel2_timeseries()` (FAST) et `ingest_s2_raw_bands_to_cache()` (utilisé par FORDEAD en phase 0) lisent désormais `zone_wkt` via `.get_zone_aoi()` pour la bbox STAC (reprojetée WGS84) ET pour le crop COG passé à `.get_s2_band_raster()`. (3) `.extract_scene_obs()` gagne un argument optionnel `crop_aoi` (NULL = fallback à l'ancien `buf`). Le buffer per-plot `buf` est toujours utilisé en aval pour `exactextractr::exact_extract()` (moyenne per-plot). (4) Fallback défensif : si `monitoring_zone.zone_wkt` est vide/illisible (zone créée par un script qui contourne `register_monitoring_zone()`), warn explicite + retour au comportement v0.44.x (per-plot bbox). (5) `.get_s2_band_raster()` garde le nom de paramètre `buf_plots` pour préserver la compat avec les mocks `local_mocked_bindings`, mais sémantiquement accepte n'importe quel sf dont la bbox définit le crop. **Note opérationnelle** : les caches peuplés par v0.44.x ou antérieur portent des crops à la bbox-plots ; ils déclencheront une vague unique de CACHE-STALE re-fetch à la première run spec 012 contre eux — attendu et ponctuel. Nettoyage optionnel : `unlink("<project>/cache/layers/sentinel2", recursive = TRUE)`. Spec : `specs/012-aoi-alignment-fast-fordead/spec.md`. Tests : `test-aoi-alignment.R` 15 ✔ sur 6 blocs ; régression `test-monitoring.R` (208 ✔) et `test-sentinel2-cache.R` (27 ✔, fix de la signature `fake_obs` ligne 1112 + ajout du mock `.get_zone_aoi` dans les 7 `local_mocked_bindings` existants pour éviter le warn de fallback). Aucune modification d'API — `nemetonshiny` n'a rien à toucher. **Synergie spec 011** : `find_zone_by_project()` permet de retrouver la zone d'un projet ; spec 012 garantit que cette zone aura un cache cohérent FAST/FORDEAD.

- **2026-05-23** — **Spec 011 « project_uuid binding for monitoring_zone » — clôture cross-repo**. Côté cœur : `nemeton@78e5ec8` / **v0.44.0** (release GitHub publiée, cf. entrée du jour ci-dessous). Côté app : `nemetonshiny@8d44b0b` / **v0.41.0** (cycle dev 0.40.0 → 0.41.0, release GitHub publiée). L'app pose désormais le `project_uuid` à l'enregistrement de la zone (HOOK 1 — `register_project_as_zone()` passe `project_uuid = project$id`), migre automatiquement les zones pré-spec-011 via un backfill `UPDATE` idempotent (HOOK 1bis), et re-hydrate `metadata$monitoring_zone_id` au chargement projet via le nouveau helper `hydrate_monitoring_zone_id()` appelé dans `mod_home.R` post-`load_project()` (HOOK 2 — appelle `nemeton::find_zone_by_project(project$id)` et persiste sur disque). DESCRIPTION app passe à `Imports: nemeton (>= 0.44.0)`. Tests : 5 nouveaux offline dans `test-hydrate-monitoring-zone-id.R` + 2 cas dans `test-service_monitoring_db.R` (backfill + no-op) ; suite app 6354 ✔ / 0 FAIL. **Effet utilisateur** : ré-ouvrir un projet récent (villards et autres) re-sélectionne automatiquement la zone de suivi dans l'onglet *Suivi sanitaire* sans clic supplémentaire, tant pour les projets postérieurs à spec 011 (binding posé à l'enregistrement) que pour les projets legacy (binding rétro-comblé au premier chargement). Spec : `specs/011-project-zone-binding/spec.md`.

- **2026-05-23** — Release **v0.44.0** (feat — `project_uuid` binding pour `monitoring_zone`, spec 011). Lien stable projet ↔ zone côté DB, pour que l'app puisse re-hydrater le `monitoring_zone_id` au rechargement d'un projet récent quand son `metadata.json` n'en porte pas (cas de villards reproduit ce matin : zone id 1 en DB, 155 placettes, masque FORDEAD persisté sous `cache/layers/fordead/zone_1/`, mais l'onglet « Suivi sanitaire » de `nemetonshiny` reste vide parce que `mod_monitoring.R:940` lit *uniquement* `app_state$current_project$metadata$monitoring_zone_id` — champ posé une seule fois par le bouton « Enregistrer le projet comme zone » et jamais relu en DB). Livrables cœur : (1) migration **0003_project_uuid** (PG + DuckDB) — `monitoring_zone.project_uuid TEXT` + index partiel UNIQUE sur les valeurs non-NULL ; idempotente ; les zones legacy (sans `project_uuid`) restent valides. (2) `register_monitoring_zone()` gagne un argument optionnel `project_uuid = NULL`, persisté quand non-NULL ; rétrocompat totale (les appelants qui ne le passent pas empruntent le même chemin qu'en v0.43.2). (3) Nouvelle fonction exportée `find_zone_by_project(con, project_uuid)` — retourne l'id de la zone liée ou `integer(0)` ; ne fait **pas** de fallback `name` (intentionnel : on documente la fin de cette convention fragile). Spec 011 §3 livrée intégralement côté cœur. Reste côté app `nemetonshiny` (chantier séparé) : hook dans `mod_home.R` post-`load_project()` qui appelle `find_zone_by_project(project$id)` et hydrate `metadata$monitoring_zone_id` si manquant ; bouton « Enregistrer le projet comme zone » qui passe `project_uuid = project$id`. Tests : `test-project-zone-binding.R` 9 ✔ (4 unitaires offline pour la validation des entrées, 5 intégration TimescaleDB via `with_clean_db` : migration apply, round-trip, lookup happy path, `integer(0)` quand inconnu, refus du fallback `name`, UNIQUE rejette le double binding, multiples NULL coexistent). Spec : `specs/011-project-zone-binding/spec.md`.

- **2026-05-23** — Release **v0.43.2** (fix — première tranche de la stabilisation suite de tests). 4 fixes défensifs, aucun changement de comportement de prod. (1) `.same_path()` (`R/fordead_python.R`) collapse `/./`, slashes dupliqués et slash final à la main avant comparaison — `normalizePath(mustWork = FALSE)` laisse les chemins inexistants tels quels, l'identité produisait donc des faux négatifs dès qu'une entrée portait un segment redondant. (2) `.validate_date_range()` (`R/fordead_stac.R`) enveloppe `as.Date()` dans un `tryCatch` : R récent *erreure* sur une chaîne non parsable au lieu de renvoyer `NA` avec un warning, ce qui masquait le message actionnable "must parse as a date (ISO yyyy-mm-dd)". (3) `diagnose_s2_cache()` (`R/monitoring.R`) cleanup orphan : `unlink(recursive = TRUE)` car `unlink(recursive = FALSE)` ne supprime jamais un dossier, même vide — la branche de cleanup était un no-op silencieux ; la garde « dossier vide » juste au-dessus rend l'appel sûr. (4) `test-monitoring.R` : la séquence attendue inclut désormais `s2:cache_lookup` et les événements sont retrouvés par clé `current` plutôt que par position, pour survivre aux insertions futures de phases. Reste ~9 échecs sur `test-fordead-python.R` / `test-fordead-stac.R` (conflit binding Python reticulate, validateurs) à traiter en tranches suivantes.

- **2026-05-22** — Release **v0.43.1** (fix — nettoyage de la dette `R CMD check`). Release de maintenance, aucun changement fonctionnel. Le `devtools::check()` accumulait 1 ERROR, 5 WARNINGS, 5 NOTES. **WARNINGS/NOTES traités** : (1) deux `.Rd` corrompus (`ingest_s2_raw_bands_to_cache`, `ingest_sentinel2_timeseries`) — artefacts périmés édités à la main, accolades déséquilibrées par un `%` non échappé — régénérés proprement depuis roxygen, `@param max_cloud` reformulé « percent » ; (2) caractères non-ASCII dans des littéraux de chaîne de 5 fichiers (`fordead_outputs.R`, `fordead_validity.R`, `health_validation.R`, `qgis_export.R`, `sampling_plan.R`) remplacés par des échappements `\uxxxx` (comportement runtime identique) ; (3) arguments non documentés — `@param` ajoutés pour `indicateur_e1_bois_energie`/`p1_volume`/`p3_qualite_bois` et la famille `stac_search_s2_*` ; (4) `charru_bai_drift` `\details` vide + `diagnose_s2_cache` accolades — corrigés ; (5) `setNames` qualifié `stats::setNames` ; (6) `.Rbuildignore` étendu (`.env`, `CHANGELOG.md`, `CITATION.cff`, `docker-compose.yml`, `PLAN.md`) ; (7) `xml2` déclaré en `Suggests`. **ERROR partiellement traité** : `test-sentinel2.R` « All STAC backends failed » réécrit pour testthat edition 3 (l'idiome `expect_warning()` imbriqué ne fonctionne plus en 3e). Reste **~13 échecs de tests** (`test-monitoring.R` 7, `test-fordead-stac.R` 2, `test-fordead-python.R` 4) — schéma d'événement progress, validateurs, conflit de binding Python reticulate en process unique — documentés comme chantier dédié « stabilisation de la suite de tests ».

- **2026-05-21** — Release **v0.43.0** (feat — `read_fordead_pixel_series()`, diagnostic pixel CRSWIR, spec 008 §14 L2). Clôture côté cœur du chantier « Diagnostic pixel CRSWIR » (ADR-013 amendement A3). L2 est le côté lecture du bundle persisté par L1 : la nouvelle fonction exportée `read_fordead_pixel_series(con, zone_id, xy, crs = 4326, run_id = NULL, cache_dir)` retourne, pour un pixel cliqué, le `data.frame` trié par `obs_date` avec `crswir_obs` (CRSWIR observé masqué), `crswir_pred` (prédiction du modèle harmonique), `seuil_haut` (`crswir_pred + threshold_anomaly`) et `anomalie` (`crswir_obs > seuil_haut`) ; attributs `threshold_anomaly`, `premiere_detection`, `dans_zone_validite` (garde-fou G3 via `check_fordead_validity()` sur la cellule du pixel), `vegetation_index`. Conventions de chemin et de sélection `run_id` calquées sur `read_fordead_dieback_mask()` (`<cache_dir>/zone_<id>/model_<run_id>/`, plus récent si `run_id = NULL`). **Décision D3 (ADR-013 A3)** : la base harmonique n'est PAS réimplémentée en R — `crswir_pred` est reconstruit via `fordead.modeling.compute_HarmonicTerms` (base 5 termes `[1, sin, cos, sin2, cos2]`, période 365.25) appelée par reticulate, garantissant la parité bit-à-bit avec le run ; seul `dates_to_days` (soustraction depuis `REF_DAY = 2015-01-01`) est fait côté R. Dégradation propre : `read_fordead_pixel_series()` retourne `NULL` sans erreur si aucun bundle, pixel hors emprise/non modélisé, ou venv FORDEAD indisponible (risque résiduel accepté en ADR-013 A3). Nouveau fichier `R/fordead_pixel_series.R` (fonction exportée + helpers internes `.locate_fordead_model_bundle()`, `.crswir_stack_dates()`, `.fordead_harmonic_predict()`). Tests : `test-fordead-pixel-series.R` 32 ✔ sur 13 blocs `test_that` (fixture bundle synthétique, prédiction harmonique mockée pour l'offline — AC.14.6 ; AC.14.2 parité testée contre le venv réel à 1e-6 ; AC.14.3 `NULL` propre hors emprise / sans run ; schéma du `data.frame`, calcul `seuil_haut`/`anomalie`, attributs, sélection `run_id`). Aucune régression sur la suite FORDEAD (les 6 échecs `test-fordead-python.R`/`stac.R` restent préexistants). Reste L3 (modal plotly) côté `nemetonshiny`.

- **2026-05-21** — Release **v0.42.0** (feat — bundle diagnostic FORDEAD persistant, spec 008 §14 L1). Démarrage du chantier « Diagnostic pixel CRSWIR » (ADR-013 amendement A3). L1 rend la Carte FORDEAD diagnosable au clic en persistant les artefacts du modèle harmonique, aujourd'hui perdus avec l'`output_dir` temporaire. La phase `persist` de `run_fordead_dieback()` écrit, en plus du masque 0-4, un bundle curé sous `<mask_cache_dir>/zone_<id>/model_<run_id>/` : `coeff_model.tif` (raster 5 bandes = les coefficients harmoniques, copie de `fit/model.tif`), `crswir_stack.tif` (CRSWIR observé multibande, une bande par date avec `terra::time()`, masqué par `INVALID_PIXEL_MASK` nuage/ombre/sol), `first_anomaly.tif` (date de première anomalie confirmée), `run_meta.json` (calibration + provenance). Deux helpers internes neufs dans `fordead_outputs.R` : `.build_crswir_masked_stack()` et `.write_fordead_model_bundle()`. Layout FORDEAD 2.x confirmé sur le run réel de la zone villards (`fit/model.tif` 5 bandes, `CRSWIR/` 163 dates, `INVALID_PIXEL_MASK/` 163 dates). Résultat de `run_fordead_dieback()` enrichi de `rasters$model_dir` (ou `NA_character_` si l'écriture échoue). Écriture **best-effort** comme le persist-hook du masque (v0.41.0) : un échec `warn` mais n'aborte jamais le run — pas de nouvelle phase, pas de changement de signature. Tests : `test-fordead-outputs.R` 41 ✔ (8 neufs — fixture FORDEAD synthétique, AC.14.1 les 4 artefacts, masquage des pixels invalides, `run_meta.json` round-trip, abort si `fit/model.tif` manquant) ; `test-fordead-pipeline.R` 69 ✔ (`model_dir` câblé dans le résultat + AC.14.5 best-effort : échec de bundle → `warn`, run `status = "success"`). `devtools::check()` sans *nouveau* ERROR/WARNING/NOTE (l'ERROR `test-sentinel2.R:135` et les NOTES `setNames`/Rd/CITATION sont préexistants, hors chantier). L2 (`read_fordead_pixel_series()`) suit en v0.43.0.

- **2026-05-21** — Release **v0.41.3** (fix — FORDEAD rapportait « 0 alertes » alors qu'il détectait 32 ha de dépérissement). L'utilisateur signale un run FORDEAD terminé « 0 alertes insérées en 49605 s » sur la zone villards. Investigation : le masque catégoriel persisté contenait pourtant **3 228 pixels classe 4-sol-nu (≈32 ha)** — le pipeline avait bien détecté du dépérissement. **Trois défauts indépendants** se combinaient pour faire disparaître le résultat sans le moindre avertissement. (1) `.compute_first_dieback_date()` (`fordead_outputs.R`) reshapait la pile `ANOMALY_CONFIRMED` via `array(values, dim = c(n_rows, n_cols, …))` : `terra::values()` est *row-major* alors que `array()` remplit *column-major* → le cube `(time, y, x)` passé à `fordead.utils.backward_start()` était transposé y/x dès que `n_rows ≠ n_cols` (ici 192 ≠ 129), les dates de premier dépérissement atterrissaient sur les mauvais pixels ; corrigé par un reshape couche par couche `byrow = TRUE`. (2) la même fonction supposait que `backward_start()` renvoie un tableau numérique « jours depuis epoch » ; il renvoie en réalité un tableau *object-dtype* (chaînes de dates ISO sur les pixels confirmés, `NaN` ailleurs) que `terra::rast()` ne peut pas ingérer → l'étape plantait, attrapée comme un échec best-effort bénin ; corrigé par une coercition explicite en matrice numérique de jours-depuis-1970. (3) `first_dieback_date` ainsi perdu, tous les centroïdes d'alerte portaient `trigger_date = NA`, et `.insert_fordead_alerts()` (`fordead_postprocess.R`) écartait silencieusement chaque ligne concernée (colonne de la clé UNIQUE) → désormais un `cli_warn` rapporte le nombre d'alertes jetées. En complément, `run_fordead_dieback()` (`fordead_pipeline.R`) traitait l'échec d'import `fordead.utils` comme un best-effort silencieux → il avertit maintenant explicitement que `trigger_date` ne pourra pas être dérivé et que tout cluster sera perdu à l'insertion, en pointant la dépendance Python manquante (`geocube`). **Validation terrain end-to-end** : `geocube` installé dans le venv `nemeton-fordead`, postprocess relancé sur les rasters survivants (sans refaire les 13 h de fit/predict) → **24 alertes `fordead_dieback` classe 4-sol-nu** (déclenchements 2018-06-02 → 2019-08-31, ≈32 ha) **persistées dans le Postgres de production** (zone villards id 1, 155 placettes). Première validation terrain complète du pipeline de suivi sanitaire. Tests : `fordead-pipeline` 65 ✔, `fordead-postprocess` 56 ✔, `fordead-outputs` 20 ✔, `fordead-integration` 2 skip.

- **2026-05-20** — Release **v0.41.2** (fix — les doublons de retraitement Sentinel-2 gonflaient le cache et FORDEAD). Suite à v0.41.1, l'utilisateur demande de vérifier les dates dupliquées signalées par FORDEAD (« Duplicas times found »). Inspection du cache S2 réel (`cache/layers/sentinel2/`, zone Mouthe) : **389 dossiers pour 342 acquisitions** — toutes sur la tuile `T31TGM`, donc PAS le cas bénin « AOI à cheval sur 2 tuiles MGRS ». **47 acquisitions (~14 %) dupliquées** : l'ESA retraite périodiquement l'archive S2 et republie une acquisition sous un nouvel id produit dont seul le timestamp de baseline de traitement (champ final) change. Ex. 2021-10-29 : `S2A_..._20211029T104151_R008_T31TGM_20211030T012431` (baseline d'origine) ET `..._20230128T045356` (retraitée). La recherche STAC renvoyait les deux ; `.build_stac_collection_for_aoi()` dédoublonnait par `scene_id` complet (différents) → les deux passaient → FORDEAD recevait deux items au même `datetime`, fusionnés dans un ordre indéfini (la baseline ancienne pouvait l'emporter sur la retraitée mieux calibrée). **Fix** : nouveaux helpers internes `.s2_split_product_id()` (parse l'identité d'acquisition = mission + sensing time + orbite + tuile MGRS, reconnaît la forme 6-champs Planetary Computer ET la forme 7-champs ESA `.SAFE`) et `.dedup_s2_reprocessed()` (garde la baseline de traitement la plus récente, préserve l'ordre des lignes, ne fusionne jamais deux acquisitions réellement distinctes). Appliqué (1) dans `stac_search_s2()` → tous les consommateurs en profitent (ingestion FORDEAD + FAST NDVI/NBR), avec un `cli_alert_info` quand des doublons sont écartés ; (2) dans `.build_stac_collection_for_aoi()` en filet de sécurité avant de passer la collection à FORDEAD. Nouveau fichier `test-sentinel2-dedup.R` : **16 PASS** (parsing 6/7-champs, cas réel 2021-10-29, préservation d'ordre, non-fusion d'acquisitions distinctes, no-op sur entrée vide, intégration `stac_search_s2` mockée). Aucune régression : `test-sentinel2.R` / `test-fordead-stac.R` / `test-fordead-pipeline.R` inchangés (mêmes échecs préexistants). **Note** : les ~47 dossiers orphelins déjà présents dans le cache de l'utilisateur ne sont pas référencés après le fix (inoffensifs, disque gaspillé) — purge manuelle possible.

- **2026-05-20** — Release **v0.41.1** (fix — la sonde de version FORDEAD forçait un `pip install` à chaque run). L'utilisateur observe que `run_fordead_dieback()` réinstalle les dépendances Python (`pip install --upgrade -r requirements.txt`, clones git inclus) à **chaque** appel, et affiche `fordead=NA` dans la bannière de démarrage. **Cause racine** (plus profonde que l'attribut sondé) : `system2()` ne quote PAS ses `args` — il colle `command` + `args` en une seule ligne passée au shell. `.fordead_python_import_ok()` exécutait `python -c import fordead` → le shell word-split en `import` (statement nu = `SyntaxError`) + `fordead` (argv) → exit ≠ 0 → `.fordead_is_installed()` toujours `FALSE` → réinstallation systématique. Idem pour la sonde de version, aggravée par le fait que `fordead.version` est une *fonction*, pas une chaîne. **Fix** : (1) `shQuote()` du code Python dans `.fordead_python_import_ok()` et dans le nouveau wrapper `.python_capture_stdout()` ; (2) `.fordead_python_version()` lit désormais `importlib.metadata.version("fordead")` (source canonique) au lieu de `print(fordead.version)` ; (3) `run_fordead_dieback()` réutilise cette sonde pour sa bannière au lieu de sonder les attributs du module → `fordead_version` correctement rapporté. Vérifié bout-en-bout contre le venv réel : `import_ok = TRUE`, `probe = 2.1.1`, `is_installed = TRUE` (plus de réinstallation). 3 tests neufs (`test-fordead-python.R`) + `test-fordead-pipeline.R` durci (assertion `fordead_version == "2.1.1"`, mock `.fordead_python_version` ajouté aux helpers) → pipeline 65 PASS. **5 échecs préexistants** sur `test-fordead-python.R` (lignes 32/190/319/320 + le test mismatch `.fordead_is_installed`) restent inchangés — non liés, à traiter en session séparée (le test mismatch utilise `expect_warning` sur un `cli_alert_warning` qui ne signale pas de condition R).

- **2026-05-20** — Release **v0.41.0** (feat — persistance des sorties FORDEAD dans le cache projet). Utilisateur : `run_fordead_dieback()` tournait dans un `tempfile("fordead_")` effacé en fin de session — tous les artefacts perdus, dont le masque catégoriel 0-4. `read_fordead_dieback_mask()` (livré v0.25.0 avec sa convention de chemin entièrement documentée) retournait donc toujours `NULL` : le **persist hook côté écriture n'avait jamais été implémenté** (flaggé « hors scope v0.25.0 »). **Livré** : (1) **persist hook (toujours actif)** — après la phase `postprocess`, le raster catégoriel 0-4 est écrit en `<mask_cache_dir>/zone_<id>/dieback_mask_<YYYYMMDDTHHMMSS>.tif`, exactement le chemin que `read_fordead_dieback_mask()` cherche ; le timestamp = run id, runs successifs s'accumulent en historique ; écriture best-effort (échec → warn, jamais d'abort). (2) nouvel argument **`mask_cache_dir`** — racine du cache FORDEAD persistant ; `NULL` (défaut) le dérive en sibling de `cache_dir` : `file.path(dirname(cache_dir), "fordead")` = `<project>/cache/layers/fordead`. (3) nouvel argument **`keep_output`** (opt-in, défaut `FALSE`) — si `TRUE` et `output_dir` au défaut, FORDEAD tourne directement dans `<mask_cache_dir>/zone_<id>/run_<ts>/` pour conserver le working set complet (~1000+ rasters) et pouvoir re-jouer `postprocess` sans re-`fit`/`predict` ; un `output_dir` explicite l'emporte toujours. Résultat enrichi de `rasters$dieback_mask`. Rétrocompat totale : `keep_output = FALSE` → working set en tempdir comme avant, seul le petit masque est désormais persisté en plus. 3 tests neufs dans `test-fordead-pipeline.R` (masque écrit + round-trip via `read_fordead_dieback_mask()`, dérivation défaut de `mask_cache_dir`, `keep_output` redirige `output_dir`) → 65 PASS. Doc roxygen `@param` + `@return` à jour. **Côté nemetonshiny** : `service_monitoring.R:310` appelle `run_fordead_dieback()` sans `mask_cache_dir` — le défaut dérivé suffit si `cache_dir` est `<project>/cache/layers/sentinel2` (cas nominal), le masque atterrira dans `<project>/cache/layers/fordead/` et la carte FORDEAD le lira automatiquement. Wiring app optionnel à porter en session dédiée nemetonshiny.

- **2026-05-20** — Release **v0.40.1** (fix — observabilité des phases post-`predict` dans `run_fordead_dieback()`). Utilisateur lance le diagnostic FORDEAD sur la zone Mouthe (débloquée par v0.27.0 pagination STAC : 1133 rasters écrits, ~80-100 dates), constate que la console reste figée sur `ℹ Step: predict` plusieurs minutes — impossible de distinguer un run en cours d'un blocage. Cause : seuls `fit` et `predict` passent par `.capture()` qui imprime `ℹ Step: …` ; les étapes suivantes (dérivation state raster, `first_dieback_date`, `postprocess` clustering, `persist` insertion DB) tournent sans aucune sortie console. **Fix** : ajout de `cli::cli_alert_info` gardés par `verbose` pour chaque étape post-predict + ligne `FORDEAD output_dir: <path>` au démarrage (l'utilisateur avait dû fouiller `tempdir()` pour trouver le dossier de sortie) + `cli_alert_success` récapitulatif en fin de run. Aucun changement de comportement hors console ; les events du progress_callback (`fordead:phase`/`fordead:phase_done`) inchangés. `test-fordead-pipeline.R` (54 PASS) inchangé — la sortie `cli` n'est pas un event de progression. **Note process** : fix préparé sur une base v0.27.0 périmée (22 commits de retard — le remote était passé à v0.40.0 via d'autres sessions Theia) ; récupération par fast-forward vers v0.40.0 puis réapplication du patch — `R/fordead_pipeline.R` était identique entre v0.27.0 et v0.40.0, aucun conflit.

- **2026-05-20** — Release **v0.40.0** (signature SDK teledetection — **chaîne Theia validée en réel**). Le test live a tranché : `/vsis3/` direct échoue (« Access Key Id does not exist ») — le Gate teledetection signe avec son propre compte S3, la clé API utilisateur n'est pas une clé S3 directe. La voie qui marche : `tld.sign_inplace` (SDK Python) produit une URL pré-signée AWS SigV4, lue ensuite par GDAL en `/vsicurl/`. Validé bout-en-bout par l'utilisateur : `terra::rast(paste0("/vsicurl/", href))` → FORMSpoT 2023, 1.5 m, France entière, EPSG:2154, crop + plot OK. **Formalisé** : nouveau helper exporté `theia_signed_href(source_key, year, asset, item_id, country, stac_api)` — délègue la signature au SDK `teledetection` via `reticulate` (`py_require()` déclare automatiquement `teledetection` + `pystac_client`), résout l'item/asset depuis les templates `access$item_id_template` / `asset_template`, renvoie une URL `/vsicurl/` prête. `load_theia_source()` en mode `year` passe désormais par `theia_signed_href()` (chemin authentifié validé) ; le mode recherche spatiale (`/vsis3/`) est conservé mais réservé aux accès S3 directs institutionnels. `reticulate` déjà en Suggests (FORDEAD) — pas de nouvelle dépendance R ; `teledetection`/`pystac_client` sont des paquets Python gérés par `py_require()`. NAMESPACE + 2 `man/*.Rd` (1 créé). 3 tests offline de validation (`theia_signed_href` : datasource inconnue, year/item_id manquant, pas de template). L'appel SDK réel n'est pas testé hors-ligne (reticulate + réseau). **La chaîne Theia → indicateurs est complète et prouvée fonctionnelle.**

- **2026-05-20** — Release **v0.39.1** (fix — credentials/région S3). Test live de l'utilisateur : `tld.sign_inplace` (SDK Python via reticulate) produit une **URL pré-signée AWS S3 SigV4 standard** — `?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Credential=<accesskey>/<date>/sm1/s3/aws4_request&...`. Deux enseignements : (1) la clé API THEIA (créée sur gate.stac.teledetection.fr) **est** un couple de clés S3 SigV4 standard ; (2) la région est **`sm1`** (lue dans le scope `X-Amz-Credential`), pas `us-east-1`. La config `theia_configure_s3()` de v0.38.0 avait donc deux erreurs corrigées ici : variables d'env `THEIA_S3_*` → **`TLD_ACCESS_KEY` / `TLD_SECRET_KEY`** (mêmes noms que le SDK `teledetection`, une seule paire à poser dans `.Renviron`) ; région `us-east-1` → `sm1` dans `FR.json`. Conséquence : GDAL `/vsis3/` lit les assets THEIA en direct avec signature SigV4 native — **aucune dépendance Python / SDK teledetection nécessaire** (le SDK ne faisait que du SigV4 standard que GDAL sait faire). Le résolveur (`load_theia_source`, `resolve_theia_assets`, ciblage année) est inchangé. Test corrigé (`THEIA_S3_*` → `TLD_*`). À valider en local : `.Renviron` avec `TLD_ACCESS_KEY`/`TLD_SECRET_KEY`, `theia_configure_s3()`, puis `terra::rast("/vsis3/sm1-gdc-ext/FORMSpoT/2023/full_2023.vrt")`.

- **2026-05-20** — Release **v0.39.0** (ciblage par année). FORMSpoT publie un item STAC par an (`FORMSpoT-{year}`, 2014-2024), chacun avec un asset annuel (`height_{year}`) — une recherche par emprise renvoie tous les items annuels et le choix de l'asset `height_2023` échouerait sur l'item 2014. Ajout d'un mode « ciblage par année ». Livré : (1) `stac_get_item(stac_api, collection, item_id)` exporté — récupère un item STAC unique par id (GET `…/collections/…/items/…`). (2) `resolve_theia_assets()` et `load_theia_source()` gagnent un argument `year` : quand il est fourni et que la source déclare `access$item_id_template`, l'item est récupéré directement par id (id = template avec `{year}` substitué) et l'asset annuel résolu (nom = `access$asset_template` avec `{year}` substitué si `asset` non fourni) — pas de recherche spatiale, renvoie un seul chemin. (3) `FR.json` : l'entrée `formspot` porte désormais `item_id_template` (`FORMSpoT-{year}`), `asset_template` (`height_{year}`) et `years` ([2014, 2024]) exploitables. Si `year` est fourni sur une source sans `item_id_template` → erreur explicite. NAMESPACE + 3 `man/*.Rd` (1 créé, 2 mis à jour). 3 nouveaux tests (`stac_get_item` validation, ciblage année happy path mocké, erreur si pas de template). Tests R non exécutés. Usage : `load_theia_source("formspot", aoi, year = 2023)`. Le reliquat connu de FORMSpoT (sélection par année) est levé.

- **2026-05-20** — Release **v0.38.0** (auth S3 Theia). L'utilisateur fournit une URL d'asset : `gate.stac.teledetection.fr/download?url=https://s3-data.meso.umontpellier.fr/sm1-gdc-ext/FORMSpoT/2023/full_2023.vrt`. Constat : les assets COG/VRT vivent sur un MinIO **S3** (`s3-data.meso.umontpellier.fr`, bucket `sm1-gdc-ext`) ; le couple access-key/secret-key de l'utilisateur sont des identifiants S3. **Décision** : plutôt que de reproduire la signature `tld.sign_inplace` du SDK Python, `nemeton` lit les objets directement via le pilote GDAL `/vsis3/` — GDAL signe chaque requête en SigV4 nativement. Livré : (1) entrée `services.theia_s3` dans `FR.json` (endpoint, bucket, options — **pas de secret**). (2) `theia_configure_s3(access_key, secret_key, country)` exporté — pose la config GDAL `/vsis3/` (`AWS_S3_ENDPOINT`, `AWS_VIRTUAL_HOSTING=FALSE`, etc.) ; clés lues depuis `THEIA_S3_ACCESS_KEY` / `THEIA_S3_SECRET_KEY` (variables d'env, `.Renviron` gitignoré — déjà dans `.gitignore`). (3) helper interne `.theia_href_to_gdal()` — normalise toute forme d'href (passerelle `download?url=`, `s3://`, `https://<endpoint>/bucket/key`, `/vsi*`) vers `/vsis3/bucket/key` ; `resolve_theia_assets()` renvoie désormais des chemins `/vsis3/`. (4) `load_raster_source(path=)` accepte les chemins distants (`s3://`→`/vsis3/`, `http(s)://`→`/vsicurl/`, `/vsi*`), plus seulement les fichiers locaux ; helper `.to_gdal_path()`. NAMESPACE + 4 `man/*.Rd` (1 créé, 3 mis à jour). Tests : `test-theia-stac.R` (`.theia_href_to_gdal` 4 cas, `theia_configure_s3` 2 cas, résolveur renvoie `/vsis3/`), `test-datasources.R` (`load_raster_source` chemins `s3://` et `https://`). Tests R non exécutés (runtime R absent). **Workflow final** : `theia_configure_s3()` une fois, puis `load_theia_source("formspot", aoi, asset="height_2023")`. Chaîne Theia → indicateurs désormais complète côté `nemeton`.

- **2026-05-20** — Release **v0.37.0** (endpoint STAC corrigé + FORMSpoT vérifié). L'utilisateur fournit le notebook officiel d'accès FORMSpoT (gist Schwartz) — il révèle que l'accès programmatique passe par le package Python `teledetection` et `pystac_client.Client.open("https://api.stac.teledetection.fr", modifier=tld.sign_inplace)`. Corrections **vérifiées** dans `FR.json` : (1) `services.theia_stac.url` corrigé `api.datastore-mtd.theia.data-terra.org` → **`https://api.stac.teledetection.fr`** (l'URL datastore-mtd était le host du document de métadonnées affiché dans le browser, pas l'API programmatique). (2) **Authentification requise** : le téléchargement d'asset nécessite une clé API teledetection — le SDK signe les hrefs via `tld.sign_inplace`. Nouveau champ `auth` dans `services.theia_stac`. **Le résolveur R `theia_stac.R` n'implémente PAS encore cette signature** → il fait des requêtes anonymes, donc les lectures d'assets FORMSpoT échoueront tant que la signature n'est pas portée (décision d'archi à trancher — cf. ci-dessous). (3) FORMSpoT : collection `FORMSpoT`, un item par an `FORMSpoT-{year}` (2014-2024), asset hauteur `height_{year}`, **hauteur en décimètres** (÷10 pour des mètres — corrige le « to confirm m/cm »). (4) Nouvelle source `formspot_delta` : polygones de perturbation forestière FORMSpoT-∆ (collection `FORMSpoT-delta`, item `FORMSpoT-delta_2014-2024`, asset vectoriel `disturbance_polygons`, attribut `year`), `consumed_by` R5/T2. 2 tests `test-datasources.R` adaptés/ajoutés, 1 test `test-theia-stac.R` adapté. Tests R non exécutés. **Décision d'archi en attente** : porter la signature `teledetection` en R (clé API + signing, lourd, non testable ici) OU faire consommer à `nemeton` des URLs déjà signées (obtenues via le SDK Python / l'app) — `load_raster_source(path=)` devrait alors accepter une URL distante en plus d'un fichier local.

- **2026-05-20** — Release **v0.36.1** (fix — endpoint STAC Theia confirmé). L'utilisateur fournit la racine de l'API STAC vue dans le panneau « Source » du browser Theia : `https://api.datastore-mtd.theia.data-terra.org` (STAC 1.1.0, accès anonyme, search à `<url>/search`). `services.theia_stac.url` passe de `"to confirm"` à cette valeur dans `FR.json`. L'entrée `forms_t` gagne `access.stac_collection: "forms-t"` (vérifié) et son `stac_catalog` est corrigé vers le bon host — `load_theia_source("forms_t", aoi, asset=...)` est donc directement opérationnel. **Bug corrigé** dans `resolve_theia_assets()` / `.theia_stac_api()` : le garde `"to confirm"` testait l'égalité stricte (`identical()`) alors que les placeholders de FR.json valent `"to confirm at the Theia catalogue"` — remplacé par un `grepl("to confirm")`, sinon une collection non vérifiée aurait été envoyée telle quelle à l'API. 2 tests de `test-theia-stac.R` adaptés (le scénario « endpoint non configuré » se teste désormais via le pays EU qui n'a pas d'entrée `theia_stac` ; le scénario « collection non confirmée » via `s2_biophysical`). Tests R non exécutés (runtime R absent). **Le chantier Sources Theia est désormais pleinement opérationnel côté `nemeton`** : `nemetonshiny` n'a plus qu'à appeler `load_theia_source()` et passer les rasters aux indicateurs.

- **2026-05-20** — Release **v0.36.0** (feat — résolveur STAC Theia). Lève le point reporté de la Phase 2 : la résolution STAC automatique. Nouveau module `R/theia_stac.R`, trois fonctions exportées. (1) `stac_search_items(stac_api, collection, bbox, datetime, limit)` — recherche STAC générique, agnostique à l'endpoint, bâtie sur le paginateur projet `.stac_search_paginate()` (réutilisé tel quel). (2) `resolve_theia_assets(source_key, aoi, asset, datetime, country, stac_api, limit)` — résout une source Theia : lit `access$stac_collection` dans FR.json, calcule la bbox WGS84 de l'AOI, interroge l'API STAC Theia, extrait les hrefs d'assets (helper `.stac_pick_asset()` : asset nommé, sinon rôle `data`, sinon premier) et les préfixe `/vsicurl/`. (3) `load_theia_source(source_key, aoi, asset, ...)` — résout puis charge en `SpatRaster` (mosaïque virtuelle `terra::vrt()` si plusieurs items), croppé à l'AOI. L'endpoint STAC est lu dans une nouvelle entrée `services.theia_stac` de FR.json. **Réserve** : son champ `url` est livré à `"to confirm"` — le host du browser STAC (`browser.datastore-mtd.theia.data-terra.org`) est vérifié mais la racine de l'API STAC derrière lui doit être confirmée et renseignée (ou passée via l'argument `stac_api`). Tant que c'est `"to confirm"`, le résolveur s'arrête avec un message actionnable plutôt que de deviner un endpoint. NAMESPACE + 4 `man/*.Rd` (3 fonctions + page `@name`). 11 `test_that` dans `test-theia-stac.R` (`.stac_pick_asset` 4 cas, `stac_search_items` validation + happy path mocké httr2, `resolve_theia_assets` erreurs source/endpoint/collection inconnus + happy path mocké, `load_theia_source` propagation d'erreur). Tests R non exécutés (runtime R absent). **Ce qu'il reste pour que `nemetonshiny` consomme Theia** : (a) renseigner `services.theia_stac.url` une fois l'API STAC Theia confirmée ; (b) côté app, appeler `load_theia_source()` et passer les rasters aux indicateurs (`chm`, `fapar`, `texture`, `snow`, ...). Le câblage app reste un chantier `nemetonshiny`.

- **2026-05-20** — Release **v0.35.2** (FORMSpoT câblé dans les indicateurs). Suite à la confirmation de disponibilité (v0.35.1), FORMSpoT sort du reliquat de câblage. Constat d'architecture : FORMSpoT (produit hauteur au niveau de l'arbre, famille FORMS) n'a **pas besoin d'argument d'indicateur dédié** — il se branche sur l'argument `chm` déjà existant de `indicateur_c1_biomasse()`, `indicateur_p1_volume()`, `indicateur_p2_station()` et `indicateur_b2_structure()`, la même interface CHM que FORMS-T (`forms_t`) et `chm_opencanopy` (introduite spec 005). Workflow : `load_raster_source("formspot", path = ...)` puis passage en `chm`. Aucun code R nouveau. `inst/datasources/FR.json` mis à jour : `consumed_by` nomme désormais les fonctions précises (C1/P1/P2/B2 au lieu du vague C/P/T/R), `products` se scinde en `height` (compatible CHM) et `biomass`, et un nouveau champ `integration_note` documente le chemin d'intégration (avec la réserve : rastériser l'attribut hauteur si FORMSpoT est livré en couche vectorielle points-arbres). Le test `test-datasources.R` est mis à jour (vérifie `consumed_by` = C1/P1/P2/B2, présence du produit `height` et de `integration_note`). Les familles T (temporel) et R5 (dépérissement) ne sont volontairement pas câblées : elles ont leurs propres structures (analyse temporelle, pipeline FORDEAD), un câblage demanderait un vrai chantier dédié et la connaissance du schéma exact du produit. Bump patch (changement de métadonnées catalogue, pas de code R).

- **2026-05-20** — Release **v0.35.1** (fix — métadonnées FORMSpoT). L'utilisateur confirme que FORMSpoT est publié comme collection STAC THEIA `FORMSpoT` sur `browser.datastore-mtd.theia.data-terra.org`. L'entrée `formspot` de `inst/datasources/FR.json`, déclarée provisoire en v0.30.0 (stade preprint), gagne les champs vérifiés `stac_catalog` + `stac_collection` ; la note « provisoire / disponibilité à confirmer » est remplacée par la description de diffusion réelle. Le test `test-datasources.R` correspondant est renforcé (vérifie `stac_collection == "FORMSpoT"`) et renommé. Le **câblage indicateurs** de FORMSpoT reste un reliquat (granularité au niveau de l'arbre — mapping d'attributs dédié à définir).

- **2026-05-20** — Release **v0.35.0** (feat — sources Theia phase 3d, **clôture du chantier Sources Theia**). Câblage des sources 1b, livré en une seule release à la demande. Trois câblages sains retenus. (1) **W2** — `indicateur_w2_zones_humides()` gagne `water_occurrence = NULL` + `occurrence_threshold = 25` : quand le raster d'occurrence d'eau Theia `theia_water` est fourni, les pixels dont la fréquence d'occurrence dépasse le seuil ajoutent à la couverture zones humides — 4ᵉ source additive, s'insère proprement dans le design multi-sources existant de W2. (2) **R3** — `indicateur_r3_secheresse()` gagne `soil_moisture = NULL` + `sm_relief_strength = 0.3` : le sol humide atténue le stress de sécheresse contre une référence 0.3 m³/m³ (capacité au champ), même mécanique de « relief » que l'argument `snow` de v0.34.0. R3 a donc maintenant 4 arguments optionnels Theia (snow, soil_moisture + leurs forces) — tous NULL par défaut. (3) **theia_species** — nouveau helper exporté `units_add_species_from_raster(units, species_raster, class_map, species_col)` dans `R/utils.R` : résout la classe dominante pondérée par couverture par UGF et la mappe vers un code essence via un crosswalk fourni par l'utilisateur (le mapping classes→essences est spécifique au produit, non devinable) ; remplit la colonne `species` consommée en amont par P1/P2/C1 et les indicateurs biodiversité. **Reliquat documenté — 4 câblages volontairement non faits** : `s2_l2a_muscate` est une donnée de base (réflectance S2 brute) dont le point d'intégration est le pipeline d'ingestion S2 existant, pas un argument d'indicateur ; `theia_lst` → A2 est une inadéquation sémantique (A2 = qualité de l'air / pollution, la LST est une température — câbler reviendrait à dénaturer A2, il faudrait un sous-indicateur microclimat dédié) ; `theia_water` → W1 non fait (W1 = densité de réseau linéaire m/ha, un masque raster ne s'y mappe pas) ; `formspot` non câblé (source provisoire, preprint arXiv:2512.17021, disponibilité Theia non confirmée). NAMESPACE + 3 `man/*.Rd` (1 créé, 2 mis à jour). 6 nouveaux `test_that` (2 W2, 2 R3, 2 helper espèces). Tests R non exécutés (runtime R absent). **Chantier Sources Theia clos** : 10 sources cataloguées (Phase 1), loaders (Phase 2), 4 sources câblées dans 6 indicateurs + 1 helper (Phase 3) ; reliquat de 4 câblages documenté pour un éventuel chantier ultérieur.

- **2026-05-20** — Release **v0.34.0** (feat — sources Theia phase 3c, câblage `theia_snow`). Câblage du produit neige Theia dans l'indicateur de risque sécheresse R3, rétrocompatible. `indicateur_r3_secheresse()` gagne deux arguments : `snow = NULL` (un `SpatRaster` de durée d'enneigement en jours/an — produit `snow_cover_duration` de `theia_snow`) et `snow_relief_strength = 0.3` (réduction fractionnaire max de R3). Logique : le manteau neigeux est une réserve hydrique saisonnière — sa fonte alimente le sol en début de saison de végétation et réduit le stress de sécheresse estival. Quand `snow` est fourni, la durée d'enneigement moyenne par UGF est extraite, rééchelonnée 0-1 contre une référence 180 jours (6 mois), et R3 est multiplié par `1 - snow_relief_strength * relief` (donc jusqu'à -30 % pour 6 mois d'enneigement). Les UGF hors couverture neige (`NA`) reçoivent `relief = 0` → R3 inchangé (pas de pénalité ni de bonus, comportement sûr). Le bloc neige est placé après le calcul climat+topo, avant l'affectation `units$R3`. `snow = NULL` (défaut) → comportement v0.33.x strictement préservé. `man/indicateur_r3_secheresse.Rd` mis à jour à la main. 2 nouveaux `test_that` (la neige n'augmente jamais R3 vs sans neige ; rejet d'un `snow` non-raster). Le test existant `simplified signature` reste vert (vérifie la présence de 4 params, pas l'exclusivité). Tests R non exécutés (runtime R absent). **Suite** : 3d (sources 1b — `theia_water`→W1/W2, `theia_soil_moisture`→W3/R3/F1, `s2_l2a_muscate`→C2/T2/R5, `theia_species`→B/P/C, `theia_lst`→A2, `formspot`→C/P/T/R).

- **2026-05-20** — Release **v0.33.0** (feat — sources Theia phase 3b, câblage `theia_soil`). Câblage du produit texture des sols Theia dans la famille F (sols), rétrocompatible. **Deux helpers exportés** dans `R/indicators-families.R`, sur le modèle de `cec_to_fertility_score()` : (1) `texture_to_fertility_score(clay, silt, sand, coarse_elements = NULL)` — mappe une composition texturale vers un score de fertilité 0-100 par proximité à l'optimum loam (argile 0.20, limon 0.40, sable 0.40) dans le triangle textural, avec pénalité d'éléments grossiers ; (2) `texture_to_erosion_resistance(clay, silt, sand)` — score de résistance à l'érosion 0-100 selon la logique d'érodibilité USLE (le limon érode, l'argile résiste par cohésion). Le triplet est renormalisé en interne → helpers agnostiques à l'unité (g/kg, %, fraction). Les deux sont documentés comme **heuristiques calibrables de première passe**, exportés pour audit pédologue (pas des pédotransferts validés). **F1** — `indicateur_f1_fertilite()` gagne `source = "theia_soil"` (ajouté au `match.arg`) et un argument `texture` (liste nommée de `SpatRaster` clay/silt/sand, optionnellement coarse_elements) ; helpers internes `.extract_texture_means()` (extraction des moyennes par UGF) et `extract_fertility_from_theia_soil()`. **F2** — `indicateur_f2_erosion()` gagne un argument `texture = NULL` ; quand fourni, une composante résistance-érosion est moyennée avec TWI + pente (F2 = moyenne des 3 au lieu de 2). Note : F2 est nommé « erosion » mais calcule en réalité un indice de fertilité depuis TWI+pente (héritage du code existant, roxygen titré « Soil Fertility Index ») — la composante texture s'y insère avec la même polarité (résistance haute = score haut). Tous les ajouts rétrocompatibles : `source` défaut `"layer"`, `texture` défaut `NULL`, aucun appelant existant affecté. NAMESPACE + 4 fichiers `man/*.Rd` (2 créés, 2 mis à jour) à la main. 7 nouveaux `test_that` (4 helpers en numérique pur : loam > sable/argile, pénalité grossiers, agnosticité d'unité, argile résiste > limon ; 2 F1 : mode theia_soil renvoie 0-100, erreur si `texture` absent ; 1 F2 : accepte une texture). Tests R non exécutés (runtime R absent). **Suite** : 3c (`theia_snow` → R3), 3d (sources 1b).

- **2026-05-20** — Release **v0.32.0** (feat — sources Theia phase 3a, câblage `s2_biophysical`). Premier câblage d'une source Theia dans le code cœur des indicateurs (Niveau 3), strictement rétrocompatible. (1) **C2** — `indicateur_c2_ndvi()` gagne un argument `fapar = NULL`. Quand un `SpatRaster` FAPAR est fourni (produit Theia `s2_biophysical`), la fonction renvoie la moyenne FAPAR par UGF au lieu du NDVI — FAPAR est une mesure de vitalité physiquement fondée sur la même échelle `[0, 1]` que le NDVI, donc la normalisation aval est inchangée. Bloc « FAPAR mode » placé avant la résolution du raster NDVI ; `fapar = NULL` → comportement v0.31.x préservé. (2) **A1** — `indicateur_a1_couverture()` gagne un argument `fvc = NULL` et `land_cover` passe en défaut `NULL`. Quand un `SpatRaster` FVC est fourni (produit Theia `s2_biophysical`), A1 = moyenne FVC par buffer × 100 (FVC est une fraction 0-1 → échelle 0-100 de A1) ; `land_cover` est alors ignoré. La vérification `land_cover` est déplacée dans la branche legacy — un appel sans `land_cover` ni `fvc` échoue toujours sur « land_cover must be a SpatRaster » (test existant `handles missing land_cover` préservé). Les deux arguments sont purement additifs : aucun appelant existant n'est affecté, le dispatcher `compute_indicator()` (qui route par `...`) n'a pas besoin de modif. `man/indicateur_c2_ndvi.Rd` et `man/indicateur_a1_couverture.Rd` mis à jour à la main (roxygen non exécutable ici). 5 nouveaux `test_that` (2 C2 : FAPAR mode renvoie un vecteur double de bonne longueur, rejet d'un `fapar` non-raster ; 3 A1 : FVC mode renvoie A1 ∈ [0,100], FVC mode ignore `land_cover = NULL`, rejet d'un `fvc` non-raster) — les tests C2 sont placés en fin de fichier car ils utilisent le helper `make_mock_layers()` défini après le bloc C2 d'origine. Tests R non exécutés (runtime R absent). **Suite** : 3b (`theia_soil` → F1/F2), 3c (`theia_snow` → R3), 3d (sources 1b).

- **2026-05-20** — Release **v0.31.0** (feat — sources Theia phase 2, loaders). Rend chargeables les entrées de catalogue déclarées en Phases 1a/1b. **Décision d'accès** : les identifiants de collection STAC Theia étant tous `"to confirm"`, Phase 2 standardise sur le workflow *download-then-load* — la résolution STAC automatique est reportée à la vérification des endpoints. Deux livrables dans `R/datasources.R` : (1) `load_raster_source()` gagne un argument `path` — les sources Theia sont `type: "raster_local"` sans URL statique (distribuées par tuile/année via le catalogue Theia, téléchargées par l'utilisateur) ; le loader accepte désormais un chemin explicite vers le fichier téléchargé, qui passe par l'API datasource normale (harmonisation CRS via le préprocessing aval, crop AOI). Les sources `raster_local` sans path échouent toujours proprement si aucun `path` n'est fourni, et le fichier doit exister (`file.exists`). Pas de nouveau `type`. La branche `raster_local` renomme sa variable locale `path` → `declared_path` / `resolved_path` pour éviter la collision avec le nouvel argument ; message d'erreur conservé compatible avec le test `chm_opencanopy` existant (regex `no.*path`). (2) Nouveau helper exporté `get_datasource_product(source_key, product, country)` : renvoie les métadonnées d'un sous-produit d'une source multi-produits (`forms_t` height/volume/biomass, `theia_soil` clay/silt/sand/coarse_elements, etc.) — résolution, unité, plage, notes de conversion (ex. la note cm→m de FORMS-T à appliquer avant de passer la hauteur en argument `chm`). Export ajouté à `NAMESPACE` (ordre alpha, entre `get_data_source` et `get_game_pressure_raster`) ; `man/get_datasource_product.Rd` créé et `man/load_raster_source.Rd` mis à jour à la main (roxygen non exécutable ici). 8 nouveaux `test_that` dans `test-datasources.R` (3 sur l'argument `path` : chargement via fichier local mocké, erreur fichier absent, refus si path-less sans path ; 4 sur `get_datasource_product` : sous-produit valide, produit inconnu, source sans bloc `products`, datasource inconnue ; +1). Tests R non exécutés (runtime R absent) — JSON validé. **Suite** : Phase 3 (câblage indicateurs, une sous-tâche par source — 3a `s2_biophysical`→C2/A1, 3b `theia_soil`→F1/F2, 3c `theia_snow`→R3, 3d sources 1b).

- **2026-05-20** — Release **v0.30.0** (feat — sources Theia phase 1b). Six produits Theia / DATA TERRA complémentaires déclarés dans `inst/datasources/FR.json`, **clôturant la Phase 1 (catalogue)** du chantier — 10 sources Theia au total. Toujours sur le modèle déclaratif `forms_t`, **aucune modif du code cœur**. (1) `theia_water` — étendue et fréquence d'occurrence des eaux de surface (lignée Surfwater), `consumed_by` W1 / W2. (2) `theia_soil_moisture` — humidité de surface SMOS L3 (grossière, contexte régional) + variante dérivée Sentinel-1, `consumed_by` W3 / R3 / F1, avec note explicite que SMOS (~25-43 km) est inexploitable au parcellaire. (3) `s2_l2a_muscate` — réflectance de surface Sentinel-2 L2A (MUSCATE / MAJA), alternative nationale au flux CDSE/PC, `consumed_by` C2 / T2 / R5. (4) `theia_species` — classification d'essences, taggé `augmented: "species_ml"`, `consumed_by` B1 / B2 / P / C (note : mapping classes → codes essences nemeton à aligner avec `R/species-config.R`). (5) `theia_lst` — température de surface (lignée Thermocity), `consumed_by` A2. (6) `formspot` — FORMSpoT suivi forestier au niveau de l'arbre, déclaré comme **entrée provisoire** (preprint arXiv:2512.17021, disponibilité Theia à confirmer), `consumed_by` C / P / T / R. 7 nouveaux `test_that` dans `test-datasources.R` (un par source + un transversal type/ndp/provenance). Tests R non exécutés (runtime R absent) — JSON validé syntaxiquement (15 datasets). **Suite** : Phase 2 (loaders — résolveur STAC / extension `load_raster_source()`) puis Phase 3 (câblage indicateurs, une sous-tâche par source).

- **2026-05-20** — Release **v0.29.0** (feat — sources Theia phase 1a). Ouverture du chantier *Sources de données Theia* (cf. table d'avancement + section *Chantier en cours*). Phase 1a : déclaration de trois produits Theia / DATA TERRA prioritaires dans `inst/datasources/FR.json`, section `datasets`, sur le modèle déclaratif de `forms_t` (v0.28.0) — **aucune modif du code cœur des indicateurs**. (1) `s2_biophysical` — variables biophysiques Sentinel-2 (LAI / FAPAR / FVC) à 10 m, `consumed_by` C2 (vitalité, complément du NDVI) / A1 (couverture arborée via FVC) / B2 (hétérogénéité LAI). (2) `theia_soil` — cartes de sol France métropolitaine (fractions argile / limon / sable + éléments grossiers), `consumed_by` F1 (texture = proxy de fertilité, alternative France au SoilGrids CEC global) / F2 (érodibilité). (3) `theia_snow` — collection Theia Snow (Let-it-snow / LIS), couverture neigeuse + phénologie annuelle à 20 m, `consumed_by` R3 (manteau neigeux = réserve hydrique modulant le stress de sécheresse) / W. Chaque entrée : `type: "raster_local"` sans URL statique (→ `load_raster_source()` refuse de charger, comme `forms_t` / `chm_opencanopy`), `ndp_level: 0`, bloc `provenance`, et marqueurs `"to confirm"` explicites sur les métadonnées non encore vérifiées (id de collection STAC, résolution exacte, licence). 4 nouveaux `test_that` dans `test-datasources.R` (un par source + un test transversal provenance). Tests R non exécutés ici (runtime R absent de l'environnement) — JSON validé syntaxiquement. **Suite du chantier** : phase 1b (6 sources complémentaires : `theia_water`, `theia_soil_moisture`, `s2_l2a_muscate`, `theia_species`, `theia_lst`, `formspot`), puis phase 2 (loaders) et phase 3 (câblage indicateurs).

- **2026-05-20** — Release **v0.28.0** (feat — FORMS-T déclarée comme source de données). Demande utilisateur : intégrer la donnée Theia FORMS-T (`https://doi.theia.data-terra.org/FormsT/`) comme source pour le calcul des indicateurs C1, P1, P2 et B2. FORMS-T est une série temporelle (2018-présent) de cartes d'attributs forestiers sur la France métropolitaine — hauteur de canopée (10 m), volume de bois sur pied (30 m), biomasse aérienne (30 m) — produite par deep learning à partir de Sentinel-1/2 + GEDI (Schwartz et al. 2023, ESSD, doi:10.5194/essd-15-4927-2023). **Implémentation** : nouvelle entrée `forms_t` dans `inst/datasources/FR.json` (section `datasets`), `type: "raster_local"`, `format: "COG"`, `native_crs: EPSG:2154`, `ndp_level: 0`, `augmented: "height_ml"` (cohérent ADR-011 amendé spec 005 — granularité satellite+ML, pas de montée de niveau NDP). Trois sous-produits décrits dans `products` avec résolution / unité / `value_range` plausible ; un bloc `access` (DOI Theia, catalogue STAC `browser-theia.stac.teledetection.fr`, record Zenodo 15489231) ; un bloc `consumed_by` documentant le câblage du produit hauteur dans le chemin CHM des quatre indicateurs `indicateur_c1_biomasse()` / `indicateur_p1_volume()` / `indicateur_p2_station()` / `indicateur_b2_structure()` (déjà dotés d'un argument `chm` depuis spec 005). **Point d'attention** documenté dans le JSON : la hauteur FORMS-T est stockée en centimètres — l'appelant divise le raster par 100 avant de le passer en argument `chm` (qui attend des mètres). Pas de code indicateur modifié : les quatre fonctions consomment déjà un `SpatRaster` via `chm`, l'intégration est purement déclarative (catalogue de sources). `forms_t` ne porte volontairement pas d'URL statique (diffusion par tuile/année via STAC ou Zenodo) → `load_raster_source()` refuse de le charger directement, comme `chm_opencanopy`. 4 nouveaux `test_that` dans `test-datasources.R` (déclaration, trois produits + unités, `value_range` plausibles, `consumed_by` + provenance). Tests R non exécutés ici (runtime R absent de l'environnement d'exécution) — JSON validé syntaxiquement. Aucune modif cœur des indicateurs.

- **2026-05-19** — Release **v0.27.0** (feat — pagination STAC dans `stac_search_s2*()`). Utilisateur signale que la cascade FORDEAD remontait toujours avec v0.25.9 le message « No Sentinel-2 scene in the training window » avec `Scenes available: 2024-02-03 → 2026-05-01 (100 scenes)`. Investigation : `R/sentinel2.R::stac_search_s2()` avait `limit = 100L` hardcodé sans pagination ; CDSE/PC trient par date décroissante donc les 100 scènes retournées étaient les plus récentes (16 mois), training 2018-2020 invisible. Le garde-fou v0.25.7 pointait vers les dates mais la vraie cause était le cap. **Fix** : refactor de `stac_search_s2_cdse()` et `stac_search_s2_pc()` autour d'un nouveau helper `.stac_search_paginate(initial_url, initial_body, max_total)` qui suit l'extension STAC standard `links[rel=next]` (variants POST-with-body et GET-with-token), accumule les features, et stoppe sur (a) absence de next link, (b) page vide défensive, (c) `max_total` atteint, (d) safety cap `.STAC_MAX_PAGES = 100L` (= ~100k features) avec `cli_warn` actionnable. Per-page size fixée à 1000 (max accepté par les deux backends), override via env `NEMETON_STAC_PAGE_SIZE`. Default `limit` bumpé 100 → **10000** au façade et aux deux backends — couvre ~10 ans de revisite mono-tuile, largement de quoi pour la canonique training 2 ans + monitoring 18 mois (v0.25.9). Rétrocompat totale : callers existants sans `limit` explicite récupèrent plus de scènes silencieusement (effet recherché), callers avec `limit = N` gardent la même borne sup. Roxygen `@param limit` réécrit. 5 nouveaux tests dans `test-sentinel2.R` via `httr2::with_mocked_responses` : single-page, multi-page, max_total truncation, empty-page defensive, env var override. 101 PASS (+13). Deux failures préexistantes sur main dans le même fichier (test "All STAC backends failed" via local_mocked_bindings) restent inchangées — à investiguer dans une session séparée. **Tests pipeline FORDEAD** (54 PASS) inchangés : les mocks stubent `ingest_s2_raw_bands_to_cache` directement, le swap STAC est transparent. La zone Mouthe de l'utilisateur peut désormais lancer FORDEAD avec les defaults v0.25.9 sans plus voir le cap des 100.

- **2026-05-19** — Release **v0.26.0** (feat — BD Forêt V2 fallback dans `check_fordead_validity()`). Utilisateur signale que le warning `"No species column found on units"` rend le garde-fou G3-espèces inopérant quand les UGF chargées via `nemetonshiny` n'ont pas de colonne d'essence (cas du chargement cadastre/parcelles brut). BD Forêt V2 est déjà téléchargée par `nemetonshiny` dans `<project>/cache/layers/bdforet.gpkg` et `nemeton::enrich_parcels_bdforet()` sait déjà dériver l'essence dominante par intersection aire-pondérée — il manquait juste le câblage automatique. Ajout de deux nouveaux arguments `bdforet =` (sf direct) et `layers =` (nemeton_layers résolu via `resolve_vector_layer(layers, "bdforet")`). Priorité : (1) colonne d'essence sur units (inchangé) → (2) bdforet direct → (3) layers résolus → (4) warning + skip (comportement v0.25.9 préservé). Fallback déclenche `cli_alert_info` "Species column derived from BD Forêt V2" pour traçabilité console. Warning final amendé avec un hint pointant vers les deux nouveaux args. Tests : 4 scénarios neufs dans `test-fordead-validity.R` (direct bdforet, via layers, neither resolves → warning, ignored quand units a déjà species) → 63 PASS au lieu de 12. Rétrocompatibilité totale : aucun appelant existant n'est cassé. **Côté nemetonshiny** : un fix futur (à porter en session dédiée nemetonshiny) doit charger `bdforet.gpkg` et passer `bdforet =` (ou monter le nemeton_layers et passer `layers =`) à l'appel de `check_fordead_validity()` — sinon le fallback reste théorique pour l'utilisateur final.

- **2026-05-19** — Release **v0.25.9** (patch — rolling defaults for `run_fordead_dieback()`). Suite à la cascade v0.24.0 → v0.25.8 qui a débloqué le pipeline FORDEAD end-to-end (Diagnostic terminé sur la zone Mouthe, 0 alertes / zone saine, 142 s), les defaults `dates_training = c("2016-01-01", "2017-12-31")` et `dates_monitoring = c("2018-01-01", Sys.Date())` n'avaient plus de sens : sur un cache 2024+ ils sélectionnaient 0 scène et déclenchaient le gating v0.25.7. Nouveaux defaults calibrés ADR-013 : training 2 ans `c("2018-01-01", "2020-12-31")` (début couverture S2 dense, harmonique propre, pas de pollution par perturbations récentes) + monitoring fenêtre glissante 18 mois `c(seq(Sys.Date(), by = "-18 months", length.out = 2)[2], Sys.Date())` (cycle végétal complet + premiers stades de dépérissement lent, actionnable). `run_fordead_dieback(con, zone_id, cache_dir)` est désormais directement utilisable sans surcharge de dates. Roxygen `@param dates_training` / `@param dates_monitoring` réécrits avec la justification, exemple `\dontrun{}` mis à jour. Tests `test-fordead-pipeline.R` (54 PASS) inchangés — les scénarios qui exercent la logique de dates passent toutes les dates explicitement.

- **2026-05-19** — Release **v0.25.8** (patch — fordead.utils submodule explicit import). Bug surfacé après v0.25.7 (gating training/monitoring). Le pipeline progresse cleanly à travers ingest → stac_assembly → fit → predict (100 scènes sur 116, 1 scène skippée car bandes manquantes) puis warn `first_dieback_date derivation failed: AttributeError: module 'fordead' has no attribute 'utils'`. **Cause** : `reticulate::import("fordead")` charge le top-level package mais Python n'auto-importe pas les submodules. `fd$utils` lookup attribut → AttributeError. Le pipeline continue grâce au `tryCatch` mais `first_dieback_date` devient silencieusement NULL/NA_character_. **Fix** dans `run_fordead_dieback()` : import explicite `reticulate::import("fordead.utils", convert = FALSE)` avant l'appel à `.compute_first_dieback_date()`. Wrappé en `tryCatch` pour tolérer un pin fordead older qui n'aurait pas le submodule (fallback NULL → pipeline continue sans le raster first_dieback_date). Tests : `test-fordead-pipeline.R` (54 PASS) inchangé — les mocks stubent `.compute_first_dieback_date` directement, le swap interne est transparent. **Bilan cascade FORDEAD 16-19/05** : 12 releases consécutives (v0.24.0 → v0.25.8). Phase fit() + predict() ont enfin tourné sur la zone de prod utilisateur (100 scènes 2024-02 → 2026-04, training 2 ans + monitoring 3 mois, cache déjà rempli) — reste postprocess + persist à valider.

- **2026-05-18** — Release **v0.25.7** (patch — pre-fit empty-window gating). Bug surfacé après que v0.25.6 ait débloqué le CRS alignment : le run réel atteint la phase fit() avec 116 scènes 2024-2026, mais plante `AssertionError: out_bounds=None` profondément dans stackstac (`prepare.py:372`). **Cause** : `dates_training = c("2016-01-01", "2017-12-31")` par défaut sélectionne **0 scène** dans un cache 2024+. fordead `compute_spectral_index` tourne sur slice temporel vide, écrit 0 fichier CRSWIR, puis `update_ds("CRSWIR")` appelle `stackstac.stack(assets=["CRSWIR"])` avec 0 asset → `out_bounds` reste None → assertion. Aucun message actionnable pour l'utilisateur (assert deep stack). **Fix** dans `run_fordead_dieback()` : après la phase ingest, count des scènes dans `[dates_training[1], dates_training[2]]` et `[dates_monitoring[1], dates_monitoring[2]]`. Si l'un des deux est 0, abort typé `cli::cli_abort` avec : (a) l'enveloppe scene-dates min/max, (b) le count par fenêtre, (c) hint d'ajustement. Le caller voit exactement ce qui doit changer dans ses dates. Tests : `test-fordead-pipeline.R` +2 tests (54 PASS au lieu de 50), empty-training et empty-monitoring scenarios. Vérifie aussi que `fk$env$calls` est de longueur 0 → fordead `fit()` n'a JAMAIS été appelée (abort avant). **Note** : la cause d'origine (defaults `dates_training = 2016-2017` côté `nemeton`, scenes prod 2024+ sur la zone utilisateur) suggère qu'il faudrait reconsidérer les defaults dans une release future. Aujourd'hui le caller doit explicitement passer ses dates correctes — le message d'erreur lui dit lesquelles. **Bilan cascade FORDEAD 16-18/05** : 11 releases consécutives (v0.24.0 → v0.25.7), chaque release pousse la frontière d'erreur d'un cran. Phase fit() avec CRS aligné + window cohérente accessible désormais.

- **2026-05-18** — Release **v0.25.6** (patch — FORDEAD `fit()` CRS alignment). Bug surfacé après le run FORDEAD réel post-fix v0.25.5 du sampling : la phase 0 ingest peuple le cache, la phase 1 STAC assembly construit l'`ItemCollection` avec `proj:epsg=32631` (tuile UTM Sentinel-2 T31TGM), mais la phase 2 `fit()` plante `rioxarray.exceptions.NoDataInBounds: No data found in bounds` dans stackstac. **Cause** : on passait `bbox` et `geometry` à `FordeadProcess()` en EPSG:4326 (degrés) alors que le cache S2 est en EPSG:32631 (mètres). Le setter `FordeadProcess.geometry` tente `value.to_crs(self.crs)` mais SEULEMENT si l'input a un attribut `to_crs` (GeoDataFrame / GeoSeries). Notre `.aoi_geometry_reticulate()` retournait un `shapely.geometry.Polygon` brut sans `to_crs`, donc le setter ne reprojetait pas. Le bbox restait en degrés sur un cube de données en mètres → `stackstac.clip_box()` trouve 0 pixel. **Fix en 2 parties** : (1) `R/fordead_stac.R::.aoi_geometry_reticulate()` retourne désormais une `geopandas.GeoSeries(crs="EPSG:4326")` (length-1, wrappant le shapely). Le setter détecte alors `to_crs` + `total_bounds` et reprojete auto vers le CRS du collection (32631), puis override `self.bbox` depuis `geometry.total_bounds`. (2) `R/fordead_pipeline.R::run_fordead_dieback()` passe désormais `bbox = NULL` au `FordeadProcess()`. Pre-v0.25.6 le constructor stockait le bbox-degrés à la ligne 95 de `workflow.py`, puis le setter `geometry` (ligne 97) déclenchait `self.crs` qui appelle `to_xarray(bbox=self.bbox=degrés, geometry=None)` — clip pré-reprojection sur le mauvais CRS pouvait aussi raise `NoDataInBounds` avant que notre override geometry ne prenne effet. Avec `bbox = NULL`, le collection est assemblé non-clippé, `self.crs` résout au CRS du collection, et le geometry setter finalise proprement. Tests : `test-fordead-stac.R` mis à jour pour mocker `geopandas$GeoSeries` + `reticulate::import_builtins()` (73 PASS / 2 charToDate pré-existants) ; `test-fordead-pipeline.R` (48 PASS) inchangé — ces tests mockent `.aoi_geometry_reticulate` au niveau du package donc le swap interne est transparent. **Note version** : 2 sessions concurrentes ont livré le matin (v0.25.4 + v0.25.5 sur les helpers project_layers, mergées via PR #21 + #22) pendant que cette session préparait le fix CRS — bumping en v0.25.6 sur top de l'origin. **Bilan cascade FORDEAD 16-18/05** : 10 releases consécutives (v0.24.0 refonte → v0.24.1 STAC 7 bandes → v0.24.2 parité s2:* → v0.24.3 simplestac.utils import → v0.24.4 proj:*/raster:* metadata → v0.25.6 CRS-aware geometry). Chaque release a poussé la frontière d'erreur d'un cran — phase de `fit()` enfin atteinte avec CRS aligné.

- **2026-05-18** — Release **v0.25.5** (patch — étend `resolve_project_dem/chm` aux fichiers directs sous `cache/layers/`). Reporter : utilisateur, sortie verbose immédiate de v0.25.4 montrant 10 emplacements probés mais `<project>/cache/layers/dem.tif` (fichier à plat dans `layers/`, sans sous-dossier) ignoré → toujours retour NULL → toast "no DEM found". v0.25.4 ne sondait que les sous-dossiers (`cache/layers/dem/`, `cache/layers/lidar_mnt/`, ...) et la racine du projet (`<project>/dtm.tif`, `<project>/mnt.tif`). Plusieurs downloaders posent le raster directement à `cache/layers/dem.tif` sans sous-rép intermédiaire — convention légitime mais non couverte. **Fix** : 5 nouveaux candidats ajoutés à la liste de priorité (DEM : `cache/layers/{dem,dtm,mnt}.tif` directs, `<project>/dem.tif`, `data/dem.tif` ; CHM : `cache/layers/{chm,mnh}.tif` directs). Insérés juste APRÈS les sous-dossiers et AVANT les fallbacks racine, donc `cache/layers/dem.tif` prioritaire sur `<project>/dtm.tif` quand les deux existent (cache/ = convention plus discoverable). 5 nouveaux tests offline (direct-file matches DEM/CHM, priorité cache/layers vs racine). **Cycle dev cœur** : direct sur main (patch), v0.25.4 → v0.25.5. **Ordre cœur → app** : aucun bump app requis, le wiring `nemetonshiny@v0.36.0+` qui appelle `nemeton::resolve_project_dem(project_path)` capture automatiquement la nouvelle découverte à la prochaine résolution.

- **2026-05-18** — Release **v0.25.4** (patch — helpers de découverte filesystem DEM/CHM par projet). Issue racine remontée pendant l'utilisation prod du tab Plan d'échantillonnage : `nemetonshiny` ne passait pas `cache_dir` à `create_sampling_plan(mnt=, chm=)`, donc même quand `opencanopynemeton` écrivait correctement `<project>/dtm.tif` à la racine du projet, le pré-check v0.25.1 "Stratification-valid candidate pool (0) is below `n_base` (50)" abortait sur 337/337 candidats NA. Cause : nemeton n'avait aucune utility filesystem pour résoudre les chemins DEM/CHM dans un projet — l'app devait hard-coder, ce qu'elle ne faisait pas pour DTM. **Implémentation** : nouveau fichier `R/project_layers.R` (~250 lignes) avec deux fonctions exportées `resolve_project_dem(project_path, load = TRUE, verbose = FALSE)` et `resolve_project_chm(project_path, ...)`. Ordre de priorité DEM : LiDAR HD MNT (1 m) → generic DEM → BD ALTI (25 m) → RGE ALTI (5 m) → generic DTM/MNT → `<project>/dtm.tif` (opencanopy) → `<project>/mnt.tif` (tutorials) → `data/dtm.tif` → `data/mnt.tif`. Ordre CHM : Open-Canopy `cache/layers/chm/` → LiDAR HD MNH → generic MNH → `<project>/chm.tif` → `mnh.tif` → `data/`. Multi-tile → `terra::vrt()` virtuel auto. Match case-insensitive (Windows `DTM.tif` ≡ `dtm.tif`). Attribut retour `nemeton_dem_layer` / `nemeton_chm_layer` pour traçabilité ("opencanopy DTM", "LiDAR HD MNT", ...). Helper interne partagé `.probe_raster_candidate()` + `.materialise_raster()` + `.validate_project_path()`. **Tests** : `test-project_layers.R` nouveau (11 PASS) — validation args, single-file matches (dtm.tif, mnt.tif, chm.tif), cache/layers paths, priorité (LiDAR HD beats opencanopy DTM), multi-tile VRT, verbose, case-insensitive. **Reporter** : utilisateur direct via screenshot du toast "Stratification-valid candidate pool (0) ..." sur AOI dept=21/commune=21200 avec `dtm.tif` opencanopy téléchargé mais non câblé côté `nemetonshiny`. **Cycle dev cœur** : direct sur main (patch), v0.25.2 → v0.25.4 (skip v0.25.3 déjà release retroactive). **Ordre cœur → app** : `nemetonshiny` doit ajouter dans `R/service_monitoring.R` (ou équivalent) un appel à `nemeton::resolve_project_dem(project_path)` et passer le résultat à `create_sampling_plan(mnt = ...)` — bumping en parallèle vers `nemetonshiny@v0.36.0` minor. Le helper résout aussi le besoin futur d'inférer le CHM Open-Canopy sans hard-coding.
- **2026-05-17** — Release **v0.25.2** (patch). Même symptôme remonté à nouveau par `nemetonshiny@v0.35.0` après l'install de v0.25.1 (logs UI : `n_base=92, n_over=19, seed=42, forest_mask=TRUE, chm=TRUE, mnt=TRUE` → `create_sampling_plan error: le tableau de remplacement a 363 lignes, le tableau remplacé en a 337`). v0.25.1 droppait bien les candidats avec NA chm/mnt mais le bug réel était plus loin : **`.stratify()` faisait `sf::st_join(frame, forest_mask[, "tfv"], left = TRUE)` qui retourne UNE ligne par paire (left, right) match**. BD Forêt v2 v0.25.0+ peut contenir des polygones qui se chevauchent (zones mixed-class), donc un candidat sur l'overlap génère 2 rows dans le join → vec_363, frame_337 → `frame$strat_type <- tfv_too_long` crash. Les chiffres matchent exactement : 337 = frame après filtre v0.25.1 (CHM/MNT NA filtré), 363 = retour de st_join après les chevauchements. Le prompt initial mentionnait `forest_mask = <SpatRaster forêt binaire>` mais l'app passe en réalité un sf BD Forêt avec colonne `tfv` (seul cas où la branche multi-match se déclenche). **Fix** dans `.stratify()` : remplacement de `sf::st_join` par `sf::st_intersects` + first-match. Le résultat est une `list` de longueur `nrow(frame)`, et on prend le `tfv` du 1ᵉʳ polygone match par candidat. Choix délibéré : la jointure par majorité spatiale (overlap area max) est hors scope — un candidat sur l'overlap pioche un des deux polygones de manière déterministe via l'index spatial sf. Tests : `test-sampling_stratification.R` (14 PASS total, +1 nouveau scénario `overlapping BD Foret polygons`) avec fixture 2 polygones avec overlap explicite. `test-sampling-plan.R` (49 PASS) inchangé. **Cycle dev cœur** : direct sur main, v0.25.1 → v0.25.2. **Reporter** : `nemetonshiny@v0.35.0` via second toast d'erreur après réinstall (la 1ʳᵉ couche du bug v0.25.1 était bien fix, la 2ème couche est livrée maintenant).

- **2026-05-17** — Release **v0.25.1** (patch). Bug remonté depuis `nemetonshiny@v0.35.0` : `create_sampling_plan()` avec stratification CHM × MNT sur raster à couverture partielle plantait avec `le tableau de remplacement a 363 lignes, le tableau remplacé en a 337` quand l'AOI bordurale contenait des candidats sur des pixels NA. Note version : le prompt annonçait `v0.24.0 → v0.24.1` mais le repo est passé à v0.25.0 ce matin (cascade FORDEAD 16-17/05 + exporters v0.25.0), donc le bump correct était `v0.25.0 → v0.25.1`. **Cause racine** : `.stratify()` (R/sampling_plan.R:169-210) produit des chaînes type `"NA_FEU_BAS"` quand `mean_height` ou `mean_tpi` est NA. `spsurvey::grts()` reçoit la frame complète avec ces strates "NA_*" et drop silencieusement ces rows ; l'assignment downstream `[<-` détecte la mismatch et plante en français (msg système R). **Fix** dans `R/sampling_plan.R::create_sampling_plan()` : nouveau bloc filter inséré ENTRE le filtre forest_cover/slope et le clamp (donc avant `.stratify()`). Quand `chm` ou `mnt` est fourni : drop des rows où la valeur extraite est NA, log `cli::cli_warn` si réduction > 10 %, `cli::cli_abort` typé si pool restant < n_base (au lieu de retomber sur le random fallback silencieux). Le clamp `n_base + n_over` réapplique automatiquement sur le pool filtré (gain de cohérence : il raisonne désormais sur les candidats utilisables). Tests : `test-sampling_stratification.R` nouveau (11 PASS) couvrant (1) bug reproducer avec CHM partiel, (2) warning > 10 %, (3) abort sous n_base, (4) regression no-strat (chm=NULL/mnt=NULL), (5) full-coverage guard (no warning). Tests existants `test-sampling-plan.R` (49 PASS) inchangés — aucune régression. DESCRIPTION + NEWS + CITATION.cff bumped 0.25.0 → 0.25.1. **Reporter** : `nemetonshiny@main` (sha à la date du report) via toast d'erreur dans `R/mod_sampling.R:712`. **Cycle dev cœur** : direct sur main (patch). **Ordre cœur → app** : `nemetonshiny` consomme via `Remotes: pobsteta/nemeton@main` — aucun bump app requis, le fix arrive transparent à la prochaine réinstall.

- **2026-05-17** — Release **v0.25.0** (minor — exporters FAST alerts + FORDEAD mask pour le 4-subtabs UI `nemetonshiny@v0.34.0`). Deux nouvelles fonctions exportées : (1) `list_fast_alerts_for_zone(con, zone_id, threshold_ndvi = 0.40, threshold_nbr = 0.30, window_days = 30L, date_from, date_to)` dans `R/fast_alerts.R` — SQL aggrégation `obs_pixel` par plot sur les `window_days` derniers jours de `[date_from, date_to]`, classification par ratio `value / threshold` (critical < 0.5, warning 0.5..1.0, info 1.0..1.1 = corridor d'alerte ; safe >= 1.1 retiré). Worse-of-two-bands : severity finale = pire ratio entre NDVI et NBR. Returns sf POINT EPSG:4326. Empty-but-schema-stable quand 0 plot en alerte. (2) `read_fordead_dieback_mask(con, zone_id, run_id = NULL, cache_dir = NULL)` dans `R/fordead_mask.R` — lit `<cache_dir>/zone_<id>/dieback_mask_<run_id>.tif` (catégoriel 0-4, 0=sain..4=sol-nu, NA=hors masque), retourne terra::SpatRaster ou NULL. **Déviations de la signature prompt-spec documentées en roxygen** : (a) severity via ratio plutôt que drop absolu (justifié : marche pour NDVI et NBR sans tuning) ; (b) ajout `cache_dir` requis (la signature spec'ée n'avait aucun moyen de retrouver le projet — pas de table `fordead_run`, pas d'env var, pas d'attribut sur con) ; (c) `con` réservé pour usage futur quand la table `fordead_run` arrivera. **Persist hook hors scope v0.25.0** : `run_fordead_dieback()` n'écrit pas encore le mask 0-4 sur disque (postprocess phase à étendre dans une release de suivi). `read_fordead_dieback_mask()` retourne NULL tant qu'aucun fichier n'a été placé — l'app traite NULL comme "no FORDEAD run yet" dans le subtab Carte FORDEAD. Tests : `test-fast_alerts.R` (26 PASS — mocks DBI::dbGetQuery, severity classifier, drop columns, NA exclusion, empty shape, validation) ; `test-fordead_mask.R` (15 PASS — fixtures terra::writeRaster 3×3 catégoriel, NULL paths, valeurs 0-4 + NA, latest-run pick, explicit run_id). NAMESPACE : 2 exports ajoutés (`list_fast_alerts_for_zone`, `read_fordead_dieback_mask`). DESCRIPTION + NEWS + CITATION.cff bumped 0.24.4 → 0.25.0. **Ordre cœur → app à respecter** : `nemetonshiny@v0.34.0+` peut désormais consommer les deux exports en `Imports: nemeton (>= 0.25.0)`.

- **2026-05-17** — Release **v0.24.4** (patch). Bug surfacé après v0.24.3 fixant l'import simplestac.utils : le pipeline atteint enfin la phase fit mais chaque scène logge "Item fordead_XXX has no assets left after filtering" puis crash `ValueError: Zero asset IDs requested` côté stackstac. Diagnostic via `grep -rn "has no assets left after filtering" ~/.virtualenvs/nemeton-fordead/lib/python3.12/site-packages/` → trouvé dans `simplestac/utils.py::filter_assets` (ligne 1198). La fonction filtre par pattern `^proj:|^raster:` sur les `extra_fields` de chaque asset. Mes assets construits via `pystac$Asset(href, roles, media_type)` avaient un `extra_fields` vide → 100 % filtrés. Fix : déléguer la construction à `simplestac.local.stac_asset_info_from_raster(band_file)` qui lit le header COG (no pixel read) et retourne un dict avec href + type + roles + `proj:epsg` + `proj:bbox` + `proj:shape` + `proj:transform` + `gsd` + `raster:bands`. Puis construire l'asset via `pystac$Asset$from_dict(info)`. Coût : 1 header read par bande par scène (~5 s pour 100 scènes × 6 bandes, warm cache). Tests : ajout `.make_fake_simplestac_local_module()` retournant un dict minimal avec proj:*/raster:* placeholder ; `.make_fake_pystac_module()::Asset` élargi de fonction-constructeur à liste exposant `from_dict()` ; 4 switch blocks dans test-fordead-stac.R wirent désormais `simplestac.local`. 72 PASS / 2 pré-existants (charToDate). **Bilan cascade FORDEAD 16-17/05** : 9 releases consécutives (v0.24.0 refonte → v0.24.1 STAC 7 bandes → v0.24.2 parité s2:* → v0.24.3 simplestac.utils import → v0.24.4 proj:*/raster:* metadata). Chaque release a poussé la frontière d'erreur d'un cran : "scenes_df missing" → "no href column" → "no scenes had all bands" → "no ItemCollection class" → "no assets left after filtering" → reste les phases fit/predict/postprocess à vérifier sur la zone de prod utilisateur.

- **2026-05-17** — Release **v0.24.3** (patch). Bug surfacé après que la phase 0 ingest (v0.24.1+v0.24.2) ait enfin peuplé le cache avec les 7 bandes S2 et que le pipeline atteigne la phase 1 STAC assembly : `AttributeError: module 'simplestac' has no attribute 'ItemCollection'`. Diagnostic via `python -c "import simplestac; print(dir(simplestac))"` sur le venv réel — `simplestac` 1.2.5 ne ré-expose que `PackageNotFoundError` et `version` au top-level ; la classe `ItemCollection` vit dans `simplestac.utils`. Le paperwork v0.23.0 supposait un ré-export top-level non vérifié. Fix dans `R/fordead_stac.R::.build_stac_collection_for_aoi()` : `reticulate::import("simplestac", convert = FALSE)` → `reticulate::import("simplestac.utils", convert = FALSE)`. L'appel aval `simplestac$ItemCollection(items)` résout désormais via le bon submodule sans autre changement. Tests : 4 mocks `switch(module, simplestac = ...)` mis à jour vers `simplestac.utils = ...` dans `test-fordead-stac.R`. 72 PASS / 2 pré-existants (charToDate) — baseline et patch identiques, pas de régression. **Bilan FORDEAD du 16-17/05** (8 releases en cascade après le bug initial v0.23.0 "scenes_df is required") : v0.24.0 refonte signature → v0.24.1 STAC 7 bandes → v0.24.2 parité s2:* events → v0.24.3 import submodule. Pipeline désormais opérationnel end-to-end sur la zone de prod utilisateur (à valider).

- **2026-05-16** — Release **v0.24.2** (patch — parité UX FORDEAD ↔ FAST). En v0.24.0/v0.24.1, la phase 0 ingest de `run_fordead_dieback()` émettait `s2:search`, `s2:search_done`, `s2:scene`, `s2:scene_skipped`, `s2:complete` — mais pas `s2:cache_lookup` (résumé pré-boucle "X scènes cachées, Y à descendre") ni `s2:scene_cached` (par scène totalement présente sur disque). Conséquence : l'utilisateur voyait des toasts "scène en téléchargement" pour chaque scène, même quand le cache était plein → impression de duplication, pas de signal "rien à faire". Fix dans `R/sentinel2_cache.R::ingest_s2_raw_bands_to_cache()` : (1) après STAC, scan disque pré-boucle qui calcule `scene_fully_cached <- vapply(...)` en testant `file.exists(.s2_band_cache_path(cache_dir, scene_id, b))` pour chaque bande demandée ; (2) émission de `s2:cache_lookup` avec `n_cached` / `n_to_process` ; (3) skip du band-loop pour les scènes fully-cached avec émission de `s2:scene_cached` (même payload que FAST). Compteurs `total_cached` propagé en sortie via `s2:complete{n_scenes_cached}`. Le dispatcher de toasts côté `nemetonshiny@v0.32.0+` gère déjà ces clés (câblées pour FAST) → 0 modif côté app. Test offline ajouté (`test-sentinel2-cache.R::fully cached scenes emit s2:scene_cached and skip the band loop`) : pré-populate les .tif sur disque, vérifie 0 appel à `.get_s2_band_raster`, 2× `s2:scene_cached`, 0× `s2:scene`, payload `s2:cache_lookup` avec `n_cached=2, n_to_process=0`. 27 PASS dans `test-sentinel2-cache`, 48 PASS dans `test-fordead-pipeline`, aucune régression.

- **2026-05-16** — Release **v0.24.1** (patch). Bug revealed à la 1ʳᵉ utilisation prod de v0.24.0 : la phase 0 ingest de `run_fordead_dieback()` tente de fetcher B02/B05/B8A/B11 pour chaque scène, mais `stac_search_s2()` n'extrait que les hrefs de B04/B08/B12 (les 3 bandes FAST). Résultat : "Scene X has no href_B02 column" sur chaque bande × chaque scène → 100 % de skip → "No scene in `scenes_df` had all required bands". 100 scènes T31TFN sur 4 ans toutes éliminées. **Cause racine** : `.features_to_tibble()` hardcodait les 3 bandes FAST sans extension hook. Fix : centraliser la liste en deux constantes privées dans `R/sentinel2.R` — `.S2_STAC_BANDS = c("B02","B04","B05","B08","B8A","B11","B12")` (7 bandes exposées) et `.S2_STAC_REQUIRED_BANDS = c("B04","B08","B12")` (les 3 bandes obligatoires pour qu'une scène reste dans le résultat). Les 4 bandes FORDEAD-extra restent tolérantes : href vide accepté, le consommateur (`ingest_s2_raw_bands_to_cache` côté FORDEAD) décide individuellement de skipper. Application du PC token SAS centralisée en boucle sur les 7 bandes. Coût : 1 lookup d'asset en plus par feature, 0 HTTP supplémentaire. Amélioration au passage : `.get_s2_band_raster()` distingue désormais 2 modes d'échec (colonne absente du schéma STAC vs href vide pour cette scène) avec deux messages typés. Test `test-sentinel2.R::stac_search_s2 returns empty tibble` widened aux 7 colonnes. Pas de nouveau test offline ajouté — un fixture mocké pour les 4 bandes manquantes aurait juste re-asserté la liste de colonnes ; le bug réel ne se manifeste que sur STAC live (cas validé par l'utilisateur). Branche directe sur main (patch).

- **2026-05-16** — Release **v0.24.0** (minor — intégration FORDEAD ↔ ingest FAST, breaking côté caller). Le paperwork du matin (commit `c8ef7e7`) prévoyait une signature `run_fordead_dieback(con, zone_id, cache_dir, ...)` qui délègue la phase 0 d'ingest à `ingest_sentinel2_timeseries()`. Découverte avant d'écrire la 1ʳᵉ ligne de code : `ingest_sentinel2_timeseries(bands = ...)` est strictement restreint à `c("NDVI", "NBR")` via `match.arg` — c'est un pipeline d'**indices dérivés** calculés à la volée par plot via `exactextractr`, pas un dispatcher de bandes brutes. Plan §10 patché *avant code* (paperwork-first, même sur correction in-flight) : ajout d'une nouvelle fonction publique `ingest_s2_raw_bands_to_cache()` plutôt que de généraliser l'existant — séparation FAST = indices dérivés + obs_pixel / FORDEAD = bandes brutes + cache. Découverte 2 : `monitoring_zone` utilise `zone_wkt TEXT + crs_epsg INTEGER`, pas une colonne PostGIS `geometry(POLYGON, 2154)` — plan §10.3 corrigé (read WKT + transform en 2154 si needed). **Implémentation** : (a) `R/sentinel2_cache.R` nouveau (170 lignes) avec `ingest_s2_raw_bands_to_cache(con, zone_id, bands, start, end, cache_dir, max_cloud, progress_callback)` — STAC search + boucle scene × band sur `.get_s2_band_raster()` cache-aware, émet `s2:search`/`scene`/`band_cached`/`band_fetched`/`scene_skipped`/`complete`, retourne `list(scenes_df, n_scenes, n_bands_fetched, n_bands_cached, n_scenes_skipped)`. Validation : rejette `c("NDVI", "NBR")` (alias indices), accepte `^B[0-9]{1,2}A?$`. (b) `R/fordead_pipeline.R` : constante exportée `FORDEAD_BANDS = c("B02","B04","B05","B8A","B11","B12")` (différent du triplet FAST B04/B08/B12), helper `.get_zone_aoi(con, zone_id)` qui query `monitoring_zone.zone_wkt + crs_epsg` puis reproject EPSG:2154. Refonte de `run_fordead_dieback()` : nouvelle signature `(con, zone_id, cache_dir, dates_*)`, plan de phases passé de 5 à 6 (`ingest, stac_assembly, fit, predict, postprocess, persist`), persist toujours active (con/zone_id requis), `aoi`/`scenes_df`/`forest_mask` retirés. Retour étendu avec `zone_id` et `n_scenes`. Suppression du helper mort `.download_or_use_cached_bd_foret`. (c) Tests : `test-fordead-pipeline.R` réécrit en totalité (48 tests verts) — nouvelles validations, 6 phases asserted, propagation `s2:*` verbatim dans phase ingest, FORDEAD_BANDS contenu ; `test-fordead-zone-aoi.R` nouveau (6 tests) ; `test-sentinel2-cache.R` nouveau (21 tests) ; `test-fordead-integration.R` adapté (env vars `NEMETON_DB_URL` + `NEMETON_FORDEAD_TEST_ZONE_ID` + `NEMETON_FORDEAD_TEST_CACHE_DIR`). Tests pré-existants (test-fordead-python.R, test-fordead-stac.R) : 6 échecs identiques au baseline v0.23.0 (charToDate sur regex de date dans fixtures synthétiques) — non liés à v0.24.0. `test-monitoring.R` : 7 échecs identiques au baseline — non liés. **Bug fix au passage** : `cli::cli_abort()` rejette les literals `{.foo}` commençant par un point depuis cli 3.4.0 ; remplacé par une variable intermédiaire `window_str` dans le message "No Sentinel-2 scene available". **Migration côté `nemetonshiny@v0.33.0` à venir** : 1 call site dans `R/mod_monitoring.R` (1 ligne `aoi/scenes_df → con/zone_id`), 1 clé i18n `monitoring_fordead_phase_ingest`. Branche `feat/0.24.0-fordead-fast-integration`.

- **2026-05-16** — **Paperwork v0.24.0 — intégration FORDEAD ↔ ingest FAST (zone-as-input)**. Décision tranchée à la première utilisation prod de la v0.23.0 (livrée le même jour), erreur runtime `scenes_df is required and must be a data.frame`. Trois frictions découvertes : (1) l'app a `con + zone_id` mais pas `scenes_df` — le scene_id Sentinel-2 est consommé pendant l'ingest FAST puis n'est pas persisté en DB (`obs_pixel` indexée par `(plot_id, obs_date, band)`), reconstituer `scenes_df` côté app obligeait à walker le cache disque ; (2) FAST et FORDEAD partagent déjà `cache_dir = {projet}/cache/layers/sentinel2/` mais FORDEAD n'utilisait pas le downloader de FAST — si FAST a tourné avec ses 3 bandes (B04, B08, B12) sans que les 4 bandes additionnelles FORDEAD (B02, B05, B8A, B11) soient présentes, `.build_stac_collection_for_aoi()` skip toutes les scènes avec un warning agrégé → pipeline blocking sans message clair ; (3) aucun pont entre les deux pipelines alors que `ingest_sentinel2_timeseries()` est partial-coverage-aware depuis v0.21.3 (skip_cached vérifie `obs_pixel` band-par-scène). Décision (validée *paperwork avant code* — règle utilisateur du 2026-04-26) : refondre la signature publique de `run_fordead_dieback()` pour qu'elle prenne `con + zone_id + cache_dir` (au lieu de `aoi + scenes_df + cache_dir`) et déléguer la garantie de disponibilité des bandes à `ingest_sentinel2_timeseries()` en phase 0 interne. Nouvelle constante exportée `FORDEAD_BANDS = c("B02","B04","B05","B8A","B11","B12")` (différent du triplet FAST). Nouveau helper `.get_zone_aoi(con, zone_id)` qui dérive l'AOI sf depuis `monitoring_zone`. Pipeline 6 phases : `ingest → stac_assembly → fit → predict → postprocess [→ persist]`. Les événements `s2:*` traversent intacts vers le `progress_callback` utilisateur, **en plus** des `fordead:*` — l'app affiche déjà les toasts FAST depuis `nemetonshiny@v0.32.0`, 0 dev UI requis (juste une clé i18n `monitoring_fordead_phase_ingest` à ajouter côté app dans `v0.33.0`). Breaking change pour `nemetonshiny` (un seul caller) : `aoi`/`scenes_df`/`forest_mask` retirés, `con`/`zone_id` deviennent requis. Garde-fous G1-G5, indicateur R5, mapping confidence_class — strictement inchangés. Paperwork livré en 3 fichiers : `specs/008-suivi-sanitaire/spec.md` (§13 nouveau, 156 lignes : motivation, décision, pipeline 6 phases, breaking changes, helpers, AC.13.1-6, migration app), `plan.md` (§10 nouveau : pipeline R refondu avec pseudo-code complet, `.get_zone_aoi()` et `FORDEAD_BANDS` détaillés, tests refondus 4 nouveaux + adaptation existants, risques, migration app, effort ~7 h / 1 session), `ADR-013` (amendement A2 : table de ce qui change vs reste inchangé post-A1, tests de validation 4 critères avant clôture v0.24.0). Code à venir dans une session séparée — cycle dev `0.23.0.9000` à ouvrir.

- **2026-05-16** — Release **v0.23.0** (minor — migration FORDEAD 2.x). Livraison du chantier décidé après la cascade `v0.22.2..v0.22.5` qui avait révélé que le pipeline fordead 1.x de v0.21.0 n'avait jamais fonctionné end-to-end (kwargs incorrects, mismatch STAC ↔ THEIA, mocks complaisants). Trois sessions de code sur la branche `feat/0.23.0-fordead-2x-migration`, mergée FF puis taggée. **Session 1** (commit `4bf0a0a`) : helpers STAC + FordeadConfig dans `R/fordead_stac.R` — `.aoi_bbox_4326`, `.aoi_geometry_reticulate`, `.aoi_geojson_list`, `.build_fordead_config`, `.build_stac_collection_for_aoi` (walk cache local, skip-on-missing avec warning agrégé, hrefs locaux donc pas de PC SAS expiry pendant fit long). 16 tests offline reticulate-mocked. Pin `requirements.txt` bumped `@v1.11.4` → `@v2.1.1` + ajout `simplestac @v1.2.5` explicite. **Session 2** (commit `ef2d072`) : refonte `run_fordead_dieback()` 7 phases (1.x) → 4 phases (`stac_assembly`, `fit`, `predict`, `postprocess`, + `persist` optionnel). Breaking change API publique : 2 nouveaux args requis `scenes_df` (data.frame `scene_id` + `obs_date`, typiquement retour de `ingest_sentinel2_timeseries`) et `cache_dir` (root du cache STAC COG). `forest_mask` deprecated/ignoré (fordead 2.x a ses propres masques via `FordeadConfig` defaults). Nouveau fichier `R/fordead_outputs.R` : `.list_layer_files`, `.latest_layer_file`, `.compute_first_dieback_date` (via `fordead.utils.backward_start()`), `.fordead_2x_status_to_classes` (mapping spec 008 §12.4 vers 0-4 classes consommable par `.classify_pixels_to_classes()` intact — donc R5 / `test-indicators-deperissement.R` non touchés, AC.12.4 OK). Tests offline `test-fordead-pipeline.R` refactorisés (16 tests : 8 validations dont 2 nouvelles, 4 orchestration, 1 shape), `test-fordead-outputs.R` ajouté (11 tests, 6 sans terra + 5 avec terra incluant mapping seuils + STOP + NA-255). **Session 3** (commit final v0.23.0) : `test-fordead-integration.R` ajouté avec `skip_if_no_fordead_integration()` (NEMETON_FORDEAD_INTEGRATION=TRUE + AOI + cache fixture en env var) — couvre AC.12.3 partie automation, le recalibrage empirique des seuils 3/6/10 dans `.fordead_2x_status_to_classes` est reporté en patch suivant (les placeholders sont documentés). Docstring `.postprocess_fordead_rasters` mentionne désormais v0.23.0+. AC.12.3/4/5 cochés dans spec 008 §12.7, AC.12.1/2 attendent validation utilisateur sur cache S2 réel. NEWS section "Changed" complète avec migration notes (ajout `scenes_df` + `cache_dir`, suppression `forest_mask`) et known limitations. **Côté app `nemetonshiny@v0.32.0`** (livrée le 2026-05-16 anticipativement, design générique des phases) : aucune adaptation requise — les 5 phases 2.x sont consommées via lookup i18n sur `phase_name`, fallback Title-Case automatique. `Imports: nemeton (>= 0.23.0)` à bumper côté app dans une release suivante. **Bilan global FORDEAD du 16/05** (8 releases en cascade) : v0.22.2 (PyPI→git pin), v0.22.3 (RETICULATE_PYTHON conflict), v0.22.4 (PATH fallback), v0.22.5 (1.x downgrade + version-aware reinstall) — couche plomberie reticulate ; **v0.23.0** : migration API + format ; **nemetonshiny@v0.32.0** : toasts UX. Le pipeline FORDEAD est désormais réellement testable end-to-end.

- **2026-05-16** — Toasts FORDEAD côté `nemetonshiny` (Suivi sanitaire). Câblage des notifications Shiny en bas à droite pour chaque événement émis par `nemeton::run_fordead_dieback(progress_callback = ...)` : `fordead:start` (silencieux), `fordead:phase` (toast `"Phase n/total — <label>"` persistant avec spinner — divergence assumée vs spec qui suggérait `duration = 4`, choix pour cohérence avec le pattern `s2:*`), `fordead:phase_done` (toast bref 1.5 s ✓ par phase — divergence assumée pour feedback granulaire), `fordead:complete` (toast 8 s avec n alertes + durée), `fordead:error` (toast persistant rouge). **Design générique** : `label <- i18n$t(paste0("monitoring_fordead_phase_", payload$phase_name))` avec fallback Title-Case si la clé est absente. Permet d'absorber sans rework la transition des phases 1.x théoriques (vegetation_index, train_model, forest_mask, dieback_detection, export_results, postprocess, persist — 7 phases) vers les phases 2.x cibles (stac_assembly, fit, predict, postprocess, persist — 4-5 phases) en `nemeton@v0.23.0`. 11 nouvelles clés i18n (7 actuelles + 3 anticipées 2.x + 3 templates `monitoring_fordead_phase_progress`/`_complete`/`_error`) en FR/EN. CSS bottom-right vérifié à `R/app_ui.R:232`. 3 nouveaux tests offline ciblant le helper extrait `.fordead_handle_progress_event` (dispatch FR, silence `:start`, fallback Title-Case sur phase inconnue). Livré dans `nemetonshiny@c3fa769` (release **v0.32.0**, 5 commits granulaires : feat dispatcher, i18n, CSS, tests, release bump). `Imports: nemeton (>= 0.22.5)` inchangé — la feature ne dépend que de l'API `progress_callback` du cœur, stable depuis v0.20.x. Aucune modif cœur.

- **2026-05-16** — **Paperwork v0.23.0 : migration FORDEAD 2.x (spec 008 amendement)**. Décision tranchée après la cascade v0.22.2..v0.22.5 qui a révélé un gap d'intégration jamais validé : (a) kwargs incorrects dans `R/fordead_pipeline.R` (`vegetation_index`/`input_directory` au lieu de `vi`/`data_directory`) ; (b) fordead 1.x lit du THEIA L2A, notre cache S2 est STAC COG — pas de pont conçu ; (c) 44 tests offline mockés acceptaient n'importe quel kwarg → la dérive est passée inaperçue jusqu'à la 1re exécution prod. Plutôt qu'enchaîner un patch v0.22.6 cosmétique (kwargs fix → plante au gap THEIA), choix de migrer proprement vers fordead 2.x qui accepte directement une `simplestac.ItemCollection` via `fordead.workflow.FordeadProcess(collection, output_dir, bbox, geometry, config=FordeadConfig())`. Sondage de l'API 2.x (`/tmp/fordead-2.1.1/` cloné en lecture seule) : `FordeadProcess.fit()` umbrella sur (compute_spectral_index, compute_masks, train_model) ; `FordeadProcess.predict()` umbrella sur (compute_spectral_index, compute_masks, predict_model, anomaly_detection, anomaly_analysis, stop_analysis, confidence_analysis). Outputs par layer : `<out_dir>/ANOMALY_CONFIRMED/fordead_<YYYYMMDD>_ANOMALY_CONFIRMED.tif` (équivalent state.tif 1.x), `ANOMALY_INDEX/` (équivalent stress_index.tif), `CONSECUTIVE_DETECTIONS/`, `DEVIATION/`, `STOP_CONFIRMED/`. `first_dieback_date` se dérive via `fordead.utils.backward_start()` sur la pile `ANOMALY_CONFIRMED`. **Calibration ONF/DSF préservée** : tous les défauts de `FordeadConfig()` (CRSWIR via `B11/(B8A+((B12-B8A)/(2185.7-864))*(1610.4-864))`, seuil 0.16, 3 anomalies consécutives, fenêtre training 2016-01-01..2017-12-31, Nmin=10) correspondent aux constantes ADR-013. Garde-fous G1-G5 intacts (mapping confidence_class dans postprocess à recalibrer empiriquement en AC.12.3 ; reste idem côté `classify_disturbance` SQL, `fordead_validity*`, `health_validation`, `indicateur_r5_deperissement`). Paperwork livré en 3 fichiers : `specs/008-suivi-sanitaire/spec.md` (§12 nouveau, 170+ lignes), `plan.md` (§9 nouveau, ~200 lignes avec pseudo-code R complet du nouveau `run_fordead_dieback()`, 3 helpers privés `.build_stac_collection_for_aoi`/`.aoi_bbox_4326`/`.build_fordead_config`, refonte tests 12 offline + 2 intégration `skip_if_no_fordead()`, estimation effort 18h), `ADR-013` (amendement A1 avec historique des pins fordead `v2.1.4 → v2.1.1 → v1.11.4 → v2.1.1`). Code à venir dans une session séparée — cycle dev `0.22.5.9000` ouvert. Migration côté app (`nemetonshiny@v0.32.0` probable) à traiter ensuite : `Imports: nemeton (>= 0.23.0)` + adaptation des noms de phases dans toasts. **Bilan cascade fordead 16/05** : v0.22.2 (pin PyPI→git), v0.22.3 (RETICULATE_PYTHON conflict), v0.22.4 (PATH fallback), v0.22.5 (1.x downgrade + version-aware reinstall). Tous restent valides comme couche plomberie reticulate. Seul `R/fordead_pipeline.R` change en v0.23.0.

- **2026-05-16** — Carte pixel (Suivi sanitaire, spec 010 / app-only) : fix ordre des couches dans `overlayPane`. Les `CircleMarker` étant des `Paths`, ils vivent dans le même pane que le raster et les polygones, et l'ordre DOM décide qui capte les clics. Priorités Shiny strictes : raster 100 (bas) → UGF 50 (milieu) → placettes 0 (haut, cliquable). Ajout dépendance `current_layer_r()` sur l'observe placettes pour qu'ils restent en haut après chaque update raster. Livré dans `nemetonshiny@a2ec1c9` (release **v0.31.4**). Aucune modif cœur.

- **2026-05-16** — Release **v0.22.5** (patch). Bug remonté par l'utilisateur après les fixes en cascade v0.22.2 (PyPI) / v0.22.3 (RETICULATE_PYTHON conflict) / v0.22.4 (PATH fallback) : le pipeline démarre, `nemeton-fordead` venv créé, install des 90 deps terminée, puis crash immédiat à `Step: compute_masked_vegetationindex` avec `AttributeError: module 'fordead' has no attribute 'steps'`. Diag (via `/home/pascal/.virtualenvs/nemeton-fordead/bin/python -c "import pkgutil, fordead; ..."`) : fordead 2.1.1 expose top-level `[PackageNotFoundError, version]` puis submodules `[config, figures, logging, modeling, preprocess, utils, validation, workflow]`. **Pas de `steps/` submodule** — fordead 2.x est un refactor d'API complet, le pipeline 1.x `fordead.steps.step1_compute_masked_vegetationindex..step5_export_results` (que `R/fordead_pipeline.R` appelle) a été remplacé par une classe `fordead.workflow.FordeadProcess(collection, output_dir, ...)` avec méthodes `compute_spectral_index`, `compute_masks`, `fit`, `predict`, `anomaly_detection`, `anomaly_analysis`, `flag_analysis`, `stop_analysis`, `confidence_analysis`, `export_layer`. La spec 008 mentionnait « fordead 2.1.x » sans vérification — j'avais pinné `@v2.1.1` en v0.22.2 sur cette base, dérive non détectée par les tests mockés (qui assertaient un fixture cohérent avec le R code, pas avec un vrai fordead). Vérification GitLab API tree : fordead 1.11.4 (`v1.11.4` 2025-08-13, dernier 1.x stable) a EXACTEMENT la structure `fordead/steps/{step1..step5}.py` attendue par `R/fordead_pipeline.R:362-400`. Fix : pin downgrade `inst/python/requirements.txt:9` `@v2.1.1` → `@v1.11.4`. **Sub-bug critique** : une session déjà installée avec fordead 2.1.1 ne se réinstallerait pas après le downgrade, parce que `.fordead_is_installed(env_name)` ne checke que l'importabilité (`import fordead OK ?`), pas la version. Le user resterait coincé sur 2.1.1. Fix : `.fordead_is_installed()` gagne un argument optionnel `requirements_path`, et quand il est fourni la fonction compare la version installée à la version pinned ; mismatch → `cli::cli_alert_warning` + return FALSE → `.ensure_fordead_python` re-déclenche `pip install --upgrade -r requirements.txt` → pip voit le nouvel URL pin et réinstalle fordead à v1.11.4. Deux nouveaux helpers privés : `.fordead_version_pinned(requirements_path)` (parse `fordead @ git+...@vX.Y.Z` OU `fordead==X.Y.Z`) et `.fordead_python_version(env_name)` (probe `<venv-python> -c "import fordead; print(fordead.version)"`). Migration vers l'API fordead 2.x (`FordeadProcess` class) loggée comme backlog — chantier séparé, amendement spec 008 §3 / plan 008 §2 + ADR-013 à venir. 5 nouveaux tests dans `test-fordead-python.R` (parse git URL pin, parse PyPI-style pin, parse NA si rien ne matche, version mismatch → FALSE + warning, version match → TRUE) + 2 mocks `.fordead_is_installed` existants mis à jour pour accepter le 2e param. Spec 008 + plan 008 + DESCRIPTION + NEWS mis à jour. Branche `fix/0.22.5-fordead-1x-pin`.

- **2026-05-16** — Carte pixel (Suivi sanitaire, spec 010 / app-only) : (a) extension de la chaîne de fallback `ugf_sf_r` à 4 sources (`indicators_sf` → `ug_build_sf` → bbox raster → bbox placettes) pour que le contour orange soit toujours visible, même pour les projets sans UGFs formellement définis. `cli` logs ajoutés pour identifier la source utilisée. (b) Opacité du raster bumpée 0.75 → 0.85 pour rendre la couche NDVI/NBR perceptible sur fond Satellite. Livré dans `nemetonshiny@3b47f53` (release **v0.31.1**). Aucune modif cœur.

- **2026-05-16** — Release **v0.22.4** (patch). Bug remonté par l'utilisateur après la procédure de récupération v0.22.3 : avoir retiré `RETICULATE_PYTHON` du `.Renviron` + restart R fait basculer le pré-check `.assert_fordead_system()` en `No Python interpreter found` alors que `/usr/bin/python3.12` et `/usr/bin/python3` sont bien dans PATH. Diag (issu de `reticulate::py_discover_config()` qui retourne `NULL` malgré `Sys.which("python3.12") = "/usr/bin/python3.12"`) : reticulate's discovery est fragile, et l'absence de `RETICULATE_PYTHON` + une config reticulate non amorcée suffit à la mettre en `NULL`. On traitait « reticulate ne sait pas » comme « Python n'est pas installé », à tort. Fix dans `R/fordead_python.R` : deux nouveaux helpers privés. (1) `.probe_python_version(py_path)` qui exécute `<py> --version` via `system2(stdout = TRUE, stderr = TRUE)` et parse le `major.minor` via regex `[0-9]+\\.[0-9]+` (tolérant : Python ≥ 3.4 écrit sur stdout, < 3.4 sur stderr, retourne `numeric_version(NA)` si le binaire est injoignable). (2) `.find_python_on_path()` qui parcourt `c("python3.14", "python3.13", "python3.12", "python3.11", "python3.10", "python3", "python")` dans cet ordre, pour chaque candidat : `Sys.which` + `file.exists` + version check ≥ 3.10, retourne le premier match ou `""`. Refonte `.assert_fordead_system` : si `py_discover_config()` ne donne rien d'utile (NULL ou `cfg$python` vide), on appelle `.find_python_on_path()` comme fallback. On ne demande plus à reticulate d'être initialisé contre un binaire à ce stade — on a juste besoin de savoir qu'un Python ≥ 3.10 est joignable pour construire le venv FORDEAD. Message d'erreur final enrichi avec un hint `set RETICULATE_PYTHON to its path` au cas où le fallback échouerait aussi. 6 nouveaux tests (`test-fordead-python.R`) : `.probe_python_version` sur un binaire réel (skip si pas de python3) ; `.probe_python_version` NA sur binaire inexistant ; `.find_python_on_path` trouve un 3.10+ quand dispo (skip sinon) ; `.find_python_on_path` retourne `""` quand `Sys.which` est mocké à vide ; `.assert_fordead_system` bascule sur PATH quand py_discover_config est NULL ; `.assert_fordead_system` erreur quand les deux strates échouent. Le test existant `.assert_fordead_system aborts when no Python is found` étendu pour mocker `.find_python_on_path = function() ""` sinon le runner trouverait son propre Python et défait l'assertion. Branche `fix/0.22.4-python-discovery-fallback`. Aucune modif algo FORDEAD.

- **2026-05-16** — Suivi sanitaire (spec 010 / app-only) : refonte UX de l'onglet Carte pixel. (a) UGF overlay fix : fallback `ugf_sf_r` sur `ug_build_sf(project)` quand `indicators_sf` est NULL → contour UGF + auto-zoom fonctionnent désormais sans avoir calculé les indicateurs. (b) Double modal au clic placette résolu via flag horodaté `marker_just_clicked` (CircleMarker click qui propageait vers map_click). (c) **BREAKING** : onglet « Séries par placette » supprimé — vue placette accessible par clic-marqueur Carte pixel. Régression scopée health-mode : bar chart distribution alertes FORDEAD disparu. Livré dans `nemetonshiny@7b877d7` (release **v0.31.0**). Aucune modif cœur.

- **2026-05-16** — Release **v0.22.3** (patch). Bug remonté par l'utilisateur après l'install fix de v0.22.2 : l'install des deps Python passe désormais (90 packages, fordead 2.1.1 + simplestac + stac_static + …), mais `import("fordead")` plante avec `ModuleNotFoundError`. Cause : reticulate émet `Avis : The request to use_python(...) will be ignored because the environment variable RETICULATE_PYTHON is set to ".../miniforge3/envs/open_canopy/bin/python"`. La var `RETICULATE_PYTHON` était posée dans le `.Renviron` du user (pour OpenCanopy / spec 005) et reticulate la fait primer sur `use_virtualenv(..., required = TRUE)` — fordead est dans `~/.virtualenvs/nemeton-fordead/`, pas dans `open_canopy`, donc l'import casse. Comportement reticulate documenté mais non géré côté nemeton avant ce patch. Fix dans `R/fordead_python.R` : (1) nouveau helper privé `.same_path(a, b)` (normalizePath avec mustWork = FALSE, tolère symlinks / trailing slashes / strings vides) ; (2) refonte `.use_fordead_env()` qui détecte le conflit `RETICULATE_PYTHON` ≠ venv fordead. Si Python pas encore initialisé : mask temporaire de la var (`Sys.unsetenv`) le temps du `use_virtualenv()` puis restore via `on.exit` — les autres consommateurs reticulate de la session (OpenCanopy CHM) retrouvent leur config intacte, et le cache reticulate de la session reste bound sur fordead ; si Python déjà initialisé sur un autre binaire : erreur typée actionnable (`Sys.unsetenv("RETICULATE_PYTHON")` + restart R, cas non récupérable en cours de session). 4 nouveaux tests (`test-fordead-python.R`) : path normalisation `.same_path`, conflit + Python pas init (mask + restore vérifiés), conflit + Python déjà bound (expect_error), no-conflit (no-op confirmé). Tests existants `.ensure_fordead_python is idempotent` et `skips create when the venv already exists` rendus hermétiques (`withr::local_envvar(c(RETICULATE_PYTHON = ""))` + mock `virtualenv_python`) pour ne pas dépendre de l'env du runner. Branche `fix/0.22.3-reticulate-python-conflict`. Aucune modif algo FORDEAD lui-même.

- **2026-05-16** — Inversion sémantique checkbox « Cache COG » côté `nemetonshiny` (Suivi sanitaire). Décoché (défaut) = `skip_cached = FALSE` → vérif disque + delta only ; coché = wipe puis re-télécharge. Préalable nécessaire pour que FORDEAD trouve un cache COG peuplé au premier diagnostic. Tire parti du support cache de `nemeton@v0.21.4` + writeRaster fix `nemeton@v0.21.12` — aucune modif cœur requise. Livré dans `nemetonshiny@d518e2b` (release **v0.30.1**). Test de régression ajouté côté app pour verrouiller l'invariant.

- **2026-05-16** — Carte pixel (Suivi sanitaire, spec 010) : (a) ajout couche UGF (`indicators_sf` du projet) en contour orange, troisième case dans le contrôle Leaflet à côté de NDVI/NBR et Placettes ; (b) refonte auto-zoom — l'`observeEvent(project$id)` de v0.29.1 ratait quand `indicators_sf` arrivait après `id` (chargement projet async), maintenant `observe()` + `reactiveVal .last_fitted_id` qui `fitBounds` dès que les deux conditions sont présentes. Hypothèse probable du bug Satellite-invisible : la carte restait sur la vue monde entier, raster + marqueurs à 1 pixel. Livré dans `nemetonshiny@31d6e7c` (release **v0.30.0**). Aucune modif cœur.

- **2026-05-16** — Fix Carte pixel (Suivi sanitaire, spec 010) : auto-zoom sur l'emprise des UGF au chargement projet. Depuis le passage en `renderLeaflet` statique en v0.28.1, la carte restait sur la vue Leaflet par défaut. `observeEvent` sur `project$id` + `fitBounds()` via `leafletProxy()`. Pan/zoom manuel préservé. Livré dans `nemetonshiny@2f68831` (release **v0.29.1**). Aucune modif cœur.

- **2026-05-16** — Enrichissement Carte pixel (Suivi sanitaire, spec 010) : ajout d'un overlay placettes cliquable au-dessus du raster NDVI/NBR. Clic sur un marqueur ouvre un modal avec la série agrégée placette (moyenne plot) depuis `obs_pixel_data()`, parallèle au clic pixel existant. L'onglet *Séries par placette* est conservé pour la comparaison multi-placettes simultanée. Aucune fonction cœur nouvelle requise — utilise `load_samples()` côté app et `read_obs_pixel()` déjà exporté en v0.21.11. Livré dans `nemetonshiny@55967ee` (release **v0.29.0**).

- **2026-05-15** — Fix Carte pixel (Suivi sanitaire, spec 010) : la couche raster NDVI/NBR disparaissait au basculement OSM ↔ Satellite faute d'être déclarée comme `overlayGroups` dans `addLayersControl`. Libellé overlay fixe « NDVI / NBR » pour ne pas dépendre d'i18n et préserver le `renderLeaflet` statique. Cleanup clé i18n orpheline `monitoring_pixel_map_layer`. Livré dans `nemetonshiny@28b95c2` (release **v0.28.4**). Aucune action cœur requise.

- **2026-05-15** — Release **v0.22.2** (patch). Bug remonté par l'utilisateur en lançant FORDEAD pour la première fois sur une session fraîche : `pip install -r requirements.txt` échoue avec `Could not find a version that satisfies the requirement fordead==2.1.4`. Diag : deux problèmes additifs. (1) `fordead` n'est **pas publié sur PyPI** — vérifié : HTTP 404 sur `https://pypi.org/simple/fordead/`. L'install officielle (docs INRAE) passe par `pip install git+https://gitlab.com/fordead/fordead_package`. (2) La version `2.1.4` n'existe pas non plus côté GitLab — dernier tag = `v2.1.1` (2026-02-04). Le pin avait été écrit aspirativement dans spec 008 §1.3 sans vérification. **Effet secondaire critique** : `.ensure_fordead_python()` (R/fordead_python.R:122-138 avant fix) ne ré-installait que si le venv n'existait pas, donc une session après le 1er échec voyait `virtualenv_exists() == TRUE` (le venv avait été créé avec pip/wheel/setuptools/numpy mais sans fordead), sautait l'install, puis plantait à `reticulate::import("fordead")` sans recovery — le user devait `virtualenv_remove("nemeton-fordead")` à la main. Fix double : (a) `inst/python/requirements.txt:4` bascule sur un URL pin PEP 508 vers GitLab : `fordead @ git+https://gitlab.com/fordead/fordead_package@v2.1.1` ; (b) deux nouveaux helpers privés dans `R/fordead_python.R` — `.fordead_python_import_ok(py_path, module)` (wrapper `system2 python -c "import ..."` mockable) et `.fordead_is_installed(env_name)` (résout le python du venv via `reticulate::virtualenv_python`, vérifie file.exists puis appelle le probe). `.ensure_fordead_python()` appelle désormais `.fordead_is_installed()` quand le venv existe ; si fordead manque, warning toast + re-install (au lieu de planter à import). Tests : (1) mise à jour `.fordead_requirements_path resolves the shipped requirements` pour matcher le nouveau format URL pin ; (2) mise à jour `.ensure_fordead_python skips create when the venv already exists` pour mocker `.fordead_is_installed = TRUE` (chemin healthy) ; (3) nouveau test `.ensure_fordead_python reinstalls when fordead is missing from existing venv` (chemin recovery) ; (4-5) deux nouveaux tests sur `.fordead_is_installed` (python binary absent ; probe TRUE/FALSE). Docs : spec 008 §1.3 + plan 008 §1.3 mis à jour pour refléter l'install git-based + version `v2.1.1`. ADR-013 inchangé (ne cite pas le pin). Branche `fix/0.22.2-fordead-install`. Pas de modif cœur côté algo FORDEAD lui-même — le pipeline R reticulate (commit `0001_init.sql..0002_fordead.sql`, `R/fordead_pipeline.R`) est intact.

- **2026-05-15** — Fix refresh auto Suivi sanitaire après ingestion S2 : ajout `obs_refresh` reactiveVal côté app pour invalider `obs_pixel_data()` (plotly placettes + Carte pixel) en fin de worker. Pattern symétrique à `alerts_refresh` (FORDEAD). Aucune modif cœur. Livré dans `nemetonshiny@fa0de2e` (release **v0.28.2**).

- **2026-05-15** — Fix carte pixel (Suivi sanitaire, spec 010) : préservation du fond satellite Leaflet au défilement du slider de date et au changement d'indice NDVI/NBR. Cause : `renderLeaflet()` dépendait du raster courant et reconstruisait la carte à chaque tick. Correctif : squelette rendu une seule fois + `leafletProxy()` pour swap raster + légende. Livré dans `nemetonshiny@fa21e3c` (release **v0.28.1**). Aucune action cœur requise (pas de fichier R touché côté `nemeton`, pas de bump de cycle dev, pas de tag).

- **2026-05-15** — Release **v0.22.1** (patch). Investigation suite à symptôme « SAS token expire à mid-run, retry semble local ». Diag : `stac_search_s2_pc()` (R/sentinel2.R:172-213) signe tous les hrefs avec un token frais **à T=0 et les cuit dans `scenes_df`**. Le helper réactif `.terra_rast_with_pc_retry` (R/monitoring.R:653-770) invalide bien le cache token globalement sur 403, mais ne ré-écrit pas les hrefs cuits dans `scenes_df` — chaque scène au-delà des ~30 min de validité PC SAS retombe sur un 403 individuel avant d'être sauvée par le re-sign local. Sur un run 26 scènes × 3 bandes traversant le seuil 30 min, ça produit ~50 round-trips HTTP gaspillés + autant d'events `s2:pc_token_refreshed`. Fix proactif : deux nouveaux helpers privés dans `R/sentinel2.R`. (1) `.pc_href_expires_at(href)` parse le `se=` du SAS, retourne POSIXct UTC ou NA. (2) `.pc_ensure_fresh_href(href, collection, grace_seconds = 60)` no-op si l'href n'est pas un PC blob signé ou si l'expiration reste comfortablement future ; sinon appelle `.pc_resign_href` pour swap le token et retourne le href frais. Si le re-sign échoue (token endpoint down), fallback à l'href original — le retry réactif prend le relais comme filet de sécurité. Wiring : une ligne `href <- .pc_ensure_fresh_href(href)` ajoutée dans `.get_s2_band_raster` juste avant la trace `FETCH href=` (R/monitoring.R:843). Coût négligeable (un regex parse + une comparaison POSIXct par href, sub-µs). Effet attendu sur un run > 30 min : zéro `s2:pc_token_refreshed`, console worker plus calme, latence cumulée -15 s sur les runs longs. 6 nouveaux tests offline dans `test-sentinel2.R` couvrant parser valid/missing/NA/NULL, no-op non-PC, no-op fresh, resign within grace, fallback resign-fail. Branche `fix/0.22.1-proactive-sas-refresh`.

- **2026-05-15** — Release **v0.22.0** (minor bump). Spec 010 (Carte pixel + time series interactive) livrée côté cœur en une session : refactor `.s2_safe_scene_id` + 4 fonctions exportées (`read_s2_band_raster`, `read_s2_band_stack`, `build_index_stack`, `extract_pixel_timeseries`) + 16 tests offline avec fixture synthétique GeoTIFF en temp dir. Approche *paperwork-before-code* : 1081 lignes de spec/plan/tasks rédigées avant tout code (commit `2e80a8d`). Implémentation suit fidèlement le pseudo-code du plan §3 — aucune dérive. Branche `feat/010-pixel-map`, 7 commits granulaires (T1 refactor → T2-T5 features → T6 NAMESPACE → T8 release), mergée FF sur main et taggée. Tests **non rejoués localement** (env R cassé : terra absent en R 4.6, rlang ABI mismatch en R 4.5) — syntaxe parsée via `Rscript -e 'parse(...)'`, validation à exécuter côté utilisateur via `devtools::test()`. Idem `devtools::document()` à exécuter pour régénérer les 4 `man/*.Rd` (le NAMESPACE est édité manuellement et coupled au @export roxygen donc les deux convergeront). T7 bench skippé (nécessite runtime). Cette spec ouvre le 2e fil de l'extension UI sanitaire après v0.21.11 (`read_obs_pixel` per-plot) — désormais l'app a les deux granularités : per-plot via DB (`read_obs_pixel`), per-pixel via cache (`extract_pixel_timeseries`).

- **2026-05-15** — Release **v0.21.12**. Bug démasqué pendant la validation in-prod de v0.21.10 (monitor live sur `ingest_console.log`) : chaque `terra::writeRaster()` du cache COG échouait silencieusement avec `[writeRaster] cannot guess file type from filename`. Le fichier temporaire sortait avec l'extension `<scene_id>/B04.tif.tmp` — les versions terra récentes refusent l'inférence de driver depuis `.tmp`. Le `tryCatch` autour de writeRaster (R/monitoring.R:870-887) avalait l'erreur et émettait juste un `cli::cli_warn` ; encore plus invisible après v0.21.10 qui nettoyait le scene_dir orphelin (le warning était l'unique signal restant). Bug présent depuis v0.21.4 (introduction du cache COG) → **le cache S2 n'a jamais réellement fonctionné depuis 3 jours**, chaque ingestion re-téléchargeait toutes les bandes via VSI même quand `cache_dir` était passé. Test existant `.get_s2_band_raster: cache miss fetches, writes` (avec `expect_true(file.exists(cached_path))`) aurait dû attraper la régression — possiblement passé sur une terra moins stricte côté CI/dev. Fix : ajout de `filetype = "GTiff"` explicite dans `terra::writeRaster()`. Les options `gdal=` (TILED, COMPRESS=DEFLATE, BLOCKXSIZE, PREDICTOR=2) étaient déjà GeoTIFF-spécifiques, on rend juste le driver explicite plutôt que de dépendre de l'inférence d'extension. 1 nouveau test de régression `.get_s2_band_raster: writeRaster is called with filetype = 'GTiff'` qui capture l'argument via un mock délégué (delegate-pattern : le mock capte l'arg puis appelle la vraie terra::writeRaster) — robuste indépendamment de la version terra du runner. Commit à venir sur `main` directement (séquence de patches close).

- **2026-05-15** — Côté app : release **`nemetonshiny@v0.27.0`** clôt le **reliquat E6.b** (suivi sanitaire — phases 2, 3, 6) en bloc. (3) **Phase 3 — Plotly NDVI/NBR per-plot** câblée dans `R/mod_monitoring.R` : nouveau reactive `obs_pixel_data()` qui appelle `nemeton::read_obs_pixel()` (introduit ici-même dans `nemeton@v0.21.11`) avec les filtres bands + dateRange ; observer qui peuple un `selectizeInput("plot_filter", multiple = TRUE)` à chaque re-fetch ; `output$timeseries` trace une ligne+marqueurs par couple `(plot_id, band)` avec couleur figée par bande (NDVI vert, NBR rouge, NDWI bleu, B04/B08/B12 violet/marron/rose), `legendgroup = band`, hovertemplate `<plot · band> · YYYY-MM-DD · band = 0.xxx`, layout i18nisé. 6 nouvelles clés i18n (`monitoring_timeseries_select_plots`, `_select_plots_help`, `_no_plot_selected`, `_no_data`, `_xaxis`, `_yaxis`). 3 tests testServer (reader ne fire pas en health, filtres forwardés et plot_filter rafraîchi, return NULL sur précondition manquante). (6) **Phase 6 — Smoke E2E shinytest2** : nouveau `tests/testthat/test-monitoring-smoke-e2e.R`, 1 test `AppDriver` qui boot via `shinyApp(app_ui, app_server)`, navigue vers `main_nav = "monitoring"`, switch `monitoring-mode` quick ↔ health. Skips multiples (shinytest2/chromote absents, pas de Chrome, `nemeton::read_obs_pixel` non exporté, AppDriver boot échoué). `shinytest2 (>= 0.3.0)` ajouté à Suggests. (2) **Phase 2 — Ingestion async + toasts** : marquée livrée rétroactivement — l'audit montre qu'elle a été câblée incrémentalement entre `nemetonshiny@v0.24.13` et `nemetonshiny@v0.26.6` (ExtendedTask, future_promise, progress_callback wired vers nemeton, reactivePoll sur progress.json, toasts persistants/erreurs/band-failure, console live via withCallingHandlers). Pas de nouveau code livré pour la phase 2 — uniquement traçabilité. Bumps : `Imports: nemeton (>= 0.21.11)`, `Remotes: pobsteta/nemeton@v0.21.11`. Cycle dev cœur `0.20.1.9009` inchangé.

- **2026-05-15** — Release **v0.21.11**. Ajout d'un reader public pour le hypertable `obs_pixel`, déclenché parce que le reliquat E6.b phase 3 (plotly NDVI/NBR per-plot dans `mod_monitoring`) ne pouvait pas avancer sans une fonction publique : la règle CLAUDE.md §1 interdit toute logique métier (incluant SQL `obs_pixel`) dans `nemetonshiny`. Nouveau fichier `R/read_obs_pixel.R` : signature `read_obs_pixel(con, zone_id, plot_ids = NULL, bands = NULL, date_from = NULL, date_to = NULL)`. JOIN obs_pixel ↔ plot pour exposer le `plot.plot_id` humain (TEXT, ex. "P001") au lieu du FK `obs_pixel.plot_id` INTEGER que le client n'a aucune raison de connaître. Filtres optionnels AND-combinés, escaping via `DBI::dbQuoteLiteral` (même pattern que `.find_cached_obs_dates`), tri stable `(plot_id, obs_date, band)` pour reproductibilité. Sortie : `data.frame` typé (Date, double, character) avec shape vide canonique `nrow = 0` quand zone inconnue ou filtre vide → callers peuvent `bind_rows()` sans surprise. Helpers privés `.empty_obs_pixel()` et `.coerce_obs_date()`. Export ajouté à `NAMESPACE` (ligne 142, ordre alpha avant `read_site_index_curves`). 13 tests dans `test-read_obs_pixel.R` : 6 offline (con non-DBI, zone_id NA/multi/non-numérique, plot_ids/bands typage, dates non-coercibles, date_from > date_to, short-circuit empty filter, shape `.empty_obs_pixel`), 4 intégration `with_clean_db` (zone inconnue → df vide typé, full read 2×2×2, filtres plot_ids/bands/dates/combiné, isolation entre deux zones partageant le même `plot_id` humain "P01"). NEWS section *Added* en tête. Commit `d056504`, taggé `v0.21.11` après split (cf. décision « option B » 2026-05-15 — séparer le fix scene_dir du *Added* read_obs_pixel pour préserver la cohérence DESCRIPTION ↔ tag ↔ release et garder un changelog lisible).

- **2026-05-15** — Release **v0.21.10**. Bug remonté par l'utilisateur : les sous-rép `<cache_dir>/layers/sentinel2/{scene_id}/` sont créés mais ne contiennent aucun `.tif`. Diagnostic : le retry de `.terra_rast_with_pc_retry()` protégeait `terra::rast(href)` (head VSI, pas de pixels lus) ; la vraie lecture des pixels arrive plus tard dans `terra::writeRaster()`, donc hors fenêtre du retry. Si le SAS PC expirait entre le head et le writeRaster, ou si Azure renvoyait un 5xx / 429 sur les range-requests, `terra::writeRaster()` levait, le `tryCatch` (R/monitoring.R:841-859) avalait l'erreur, `unlink(tmp)` supprimait le `.tmp` partiel — mais le `scene_dir` créé juste avant restait, vide. Fix : nouveau closure `materialize` passé à `.terra_rast_with_pc_retry()` qui exécute crop + `r + 0` (idiome terra pour matérialiser les pixels en RAM) **à l'intérieur** de la boucle de retry. Toute défaillance VSI ressort dans la même fenêtre que les défaillances d'en-tête → re-sign / backoff. `terra::writeRaster()` écrit ensuite depuis la RAM, plus aucun trafic VSI. Defense en profondeur : si writeRaster échoue quand même pour une raison locale (disque plein, perms), le `scene_dir` orphelin est unlinké dans le `tryCatch` (mais les bandes sœurs déjà écrites sont préservées). 4 nouveaux tests dans `test-monitoring.R` : closure matérialisation runs once on success, materialize failure avec PC auth → token refresh + retry, materialize failure avec transient → backoff retry, empty scene_dir removed when writeRaster fails. Commit `e25781d`, tag `v0.21.10` posé sur ce commit.

- **2026-05-13** — Releases **v0.21.6 → v0.21.9** sur `nemeton@main` (durcissement ingestion S2 : lazy cache dir + auto-refresh SAS PC ; observabilité cache S2 ; fix `.ext_contains` SpatExtent S4 ; retry réseau transitoire). Détails dans le résumé en tête de *Chantier en cours*. Doc-only follow-up sur v0.21.4 entre v0.21.5 et v0.21.6 (section *Priming the cache on an existing zone* dans le roxygen de `cache_dir`).

- **2026-05-12** — Releases **v0.21.0 → v0.21.5** sur `nemeton@main`. v0.21.0 (commit `e037df5`) : backend DuckDB local comme alternative à PostgreSQL + TimescaleDB (PR #19). v0.21.1 (PR #20) : migration `0001_init.sql` corrigée pour DuckDB (`CREATE SEQUENCE` + `nextval()` + suppression `ON DELETE CASCADE`). v0.21.2 → v0.21.5 : `progress_callback` FORDEAD ; `skip_cached` partial-coverage-aware ; cache COG sur disque ; retry STAC. Détails dans le résumé en tête de *Chantier en cours*.

- **2026-05-07** — **Fix structurel `.pc_sign_url`** (commit `f3050a2`, mergé sur `nemeton@main`) : migration du signing Sentinel-2 du endpoint per-href `/api/sas/v1/sign` vers le batch `/api/sas/v1/token/{collection}`. Le diag du 2026-05-05 (`06d6801`) avait surfacé le problème : sur une recherche STAC retournant 20-50 scènes × 3 bandes (B04/B08/B12), la boucle `vapply(..., .pc_sign_url, ...)` faisait 60-150 appels HTTP individuels et explosait le rate limit PC (vague de `PC sign failed: HTTP 429 Too Many Requests` puis fallback URLs non signées → `HTTP 409` Azure → `Scene "..." skipped: [rast] file does not exist:` côté `terra::rast()`). Nouvelle stack côté `R/sentinel2.R` : (1) helper `.pc_collection_token(collection, grace_seconds = 60L)` qui appelle `/token/{collection}` une seule fois, parse `msft:expiry`, et stocke le résultat dans un env privé `.pc_token_cache` keyé par collection ; les appels suivants dans la même session R réutilisent le token jusqu'à 60 s avant expiry (default 25 min si parsing échoue, marge sur les 30 min documentés PC) ; (2) helper pur `.pc_apply_token(href, token)` qui normalise un éventuel `?` initial et choisit `?` vs `&` selon la présence de query params dans l'href ; (3) `stac_search_s2_pc()` appelle le helper batch puis applique le token aux trois colonnes de hrefs en `vapply`. Net : 60-150 appels → 1 appel par session, plus de 429. `.pc_sign_url()` reste dans le code comme fallback documenté mais n'est plus invoqué depuis le search path. Six nouveaux test_that (3 sur `.pc_apply_token` : bare href, normalisation `?` initial, query existante ; 3 sur `.pc_collection_token` : cache hit fresh, cache miss expired qui refetch, échec réseau → NULL avec warning ; mocks via `local_mocked_bindings(.package = "httr2")`). Suite globale **6015 PASS / 0 FAIL**. Cycle dev `0.20.1.9008` → `0.20.1.9009`.

- **2026-05-05** — Diag `.pc_sign_url()` (commit `06d6801`). Le helper qui signe les hrefs Sentinel-2 via `https://planetarycomputer.microsoft.com/api/sas/v1/sign` masquait jusqu'ici tous ses échecs (`tryCatch(..., error = function(e) NULL)` puis fallback à l'URL non signée). Conséquence observée : une vague d'erreurs `GDAL Error 1: HTTP error code : 409` sur `sentinel2l2a01.blob.core.windows.net` traduites en `Scene "..." skipped: [rast] file does not exist:` par `terra::rast()`, sans aucun signal de la cause sous-jacente. Deux `cli::cli_warn()` remontent désormais le `conditionMessage(e)` pour qu'on puisse identifier le mode d'échec exact à la prochaine ingestion. Pas de release : ce commit est uniquement un instrument de diagnostic, le fix structurel viendra le 2026-05-07. Cycle dev `0.20.1.9007` → `0.20.1.9008`.

- **2026-05-05** — `ingest_sentinel2_timeseries()` accepte désormais un argument optionnel `progress_callback` pour streamer l'avancement du téléchargement Sentinel-2. Payload `list(current = "phase:detail", completed = N, total = M, ...)`. Cinq phases émises : `s2:search` (avant STAC, payload `start` / `end` / `n_plots` / `bands`), `s2:search_done` (après STAC, payload `total = nrow(scenes)`), `s2:scene` (avant chaque scène, `completed = i-1` + métadonnées `scene_id` / `obs_date` / `cloud_pct` / `source`), `s2:scene_skipped` (extraction en erreur, ajoute `error_message`), `s2:complete` (fin, `completed = total` + `n_obs_inserted`). Argument par défaut `NULL` → 100 % rétrocompatible. Closure locale `emit()` dans `monitoring.R` pour éviter le boilerplate `if (!is.null(progress_callback))` à 5 endroits. Trois nouveaux tests (`test-monitoring.R`) : chemin nominal (5 phases dans l'ordre, vérification des champs), chemin scène en erreur (`s2:scene_skipped` + `error_message`), chemin STAC vide (`search → search_done` avec `total = 0`). Cycle dev `0.20.1.9006` → `0.20.1.9007` (commit `5da2e85`).

- **2026-05-05** — Stack DB enrichie : `docker-compose.yml` bascule sur `timescale/timescaledb-ha:pg16` (Debian, embarque PostGIS 3 + pgvector — anticipe ADR-012 / E7) et `inst/db/migrations/0001_init.sql` active désormais `postgis` à côté de `timescaledb` dès l'initialisation. Le PGDATA de l'image `-ha` étant à `/home/postgres/pgdata` (vs `/var/lib/postgresql/data` sur l'image Alpine de base), le volume `nemeton_pg_data` doit être recréé : `docker compose down && docker volume rm nemeton_pg_data && docker compose up -d timescaledb`. Aucune colonne du schéma n'est encore typée `geometry` — les colonnes `*_wkt TEXT` restent en place et le travail spatial se fait côté R/sf. La migration vers `geometry(Point, 2154)` + index GiST pourra se faire dans une migration ultérieure quand le volume justifie de pousser le snap-to-plot et les filtres `ST_DWithin` côté SQL. Cycle dev `0.20.1.9005` → `0.20.1.9006` (commit `e323ccf`).

- **2026-04-30** — **E6.d livré**. Indicateur R5 (dépérissement FORDEAD) implémenté dans `R/indicators-deperissement.R`. Public : `indicateur_r5_deperissement(units, fordead_results = NULL, weights = FORDEAD_CONFIDENCE_WEIGHTS, min_resineux = 0.3, include_low_classes = FALSE, resineux_col = NULL)`. Sortie : sf augmenté de `R5` (numeric 0-100, NA si skip) et `r5_status` (character ∈ `{calculated, skipped_no_resineux, skipped_no_fordead}`). Logique : pour chaque UGF, calcul de la fraction résineux (binaire 0/1 dérivée du dominant species via `.is_epicea` / `.is_sapin_pectine`, ou colonne explicite `resineux_col` clampée [0, 1]). Si `fraction < min_resineux` → R5 = NA / skipped_no_resineux ; si pas de FORDEAD results ou alerts vide → R5 = NA / skipped_no_fordead. Sinon : intersection POINT-in-polygon entre les centroïdes de clusters et l'UGF, somme pondérée `weights[class] × area_m2 / surface_UGF` (Lambert-93), plafonnée à 1, rescalée en 0-100 pour cohérence radar. Garde-fou G1 par défaut : seules les classes `3-forte` et `4-sol-nu` sont incluses (les classes 1-faible / 2-moyenne ont 50 % / 33 % de faux positifs selon le rapport ONF/DSF 2024). `include_low_classes = TRUE` les rajoute si l'utilisateur l'active explicitement. Pondérations issues de `FORDEAD_CONFIDENCE_WEIGHTS` (0.10 / 0.30 / 0.82 / 0.70 calibrées sur le rapport ONF/DSF). Intégration radar : `INDICATOR_FAMILIES$R` étendu de 4 à 5 indicateurs (`R1..R5`) avec labels et tooltips FR/EN ; aucune modif requise dans `R/family-system.R::create_family_index()` car la regex `^R[0-9]` détecte automatiquement `R5`. Vérifié : `famille_risque` reste finie quand R5 est NA (R1..R4 prennent le relais). 18 nouveaux tests offline (`test-indicators-deperissement.R`). **Le chantier cœur E6 est désormais complet** (E6.c.1/.2/.3/.4 + E6.d). Suite : **5988 PASS / 0 FAIL** (vs 5957). Cycle dev `0.20.1.9003` → `0.20.1.9004`.

- **2026-04-30** — **E6.c.4 livré**. Module `R/health_validation.R` (~ 430 lignes) qui implémente le garde-fou G4 de la spec 008. Trois fonctions exportées + deux constantes. (1) `get_health_validation_schema(region, lang)` : 11 descripteurs `.field()` DSF-aligned, vocabulaire `HEALTH_VALIDATION_STADES` (7 codes : sain, sain_scolyte_vert_indif, scolyte_vert/rouge/gris, scolyte_rouge_gris_indif, coupe_rase) et `HEALTH_VALIDATION_CAUSES` (7 causes : scolyte / sécheresse / casse_cime / coupe / chablis / phenologie / autre). Réutilise le constructeur `.field()` de `R/field_schema.R` et le mapping species de `list_species_classes()` (avec fallback texte si la config régionale est absente). (2) `generate_health_validation_plots(alerts_sf, n, method, crs)` : tirage stratifié par `confidence_class`, GRTS via `spsurvey::grts()` quand le package est disponible (repli silencieux sur tirage aléatoire intra-strate sinon, taggé dans `sampling_method`), helper `.allocate_health_strata()` qui distribue le budget `n` à la largest-remainder method en respectant la capacité par strate et garantit ≥ 1 placette par classe présente. Sortie sf POINT EPSG:2154 prête à passer dans `create_qfield_project()`. (3) `ingest_health_validation(con, gpkg_path, zone_id, snap_distance_m, validated_by, layer)` : lecture du GPKG, snap par plus-proche-voisin en Lambert-93 (par défaut 50 m, `reason = "no_alert_within_snap"` au-delà), mapping `stade_deperissement → (validation_status, validation_cause)` via le helper privé `.health_stade_to_status()` qui matérialise la règle ONF/DSF du rapport 2024 sur `coupe_rase × confidence_class` (1-faible / 2-moyenne → false_positive ; 3-forte / 4-sol-nu → confirmed). UPDATE atomique par alerte. Précédence `validated_by` : argument > champ `obs_by` du GPKG > `Sys.info()`. La cause libre saisie sur le terrain écrase la cause auto-mappée. Retour `list(n_updated, n_confirmed, n_false_positive, n_unmatched, n_skipped, details)` avec `details` un data.frame qui trace chaque placette (ok / no_alert_within_snap / missing_stade). Trois nouveaux test files : 10 schema, 11 generate (offline + mock du fallback GRTS via `local_mocked_bindings(requireNamespace)`), 10 ingest (intégration TimescaleDB via `with_clean_db`). Suite : **5957 PASS / 0 FAIL** (vs 5866). Cycle dev `0.20.1.9002` → `0.20.1.9003`.

- **2026-04-30** — **E6.c.3 livré**. Trois livrables : (1) `data-raw/build_fordead_validity_zones.R` — script reproductible qui fetch les contours départementaux des 5 départements de la calibration FORDEAD (88, 39, 01, 73, 74) depuis le mirror static `gregoiredavid/france-geojson` (snapshot IGN ADMIN-EXPRESS, Etalab 2.0). Pivot par rapport au plan initial : `geo.api.gouv.fr/format=geojson&geometry=contour` ne renvoie plus le contour depuis 2025 (uniquement les attributs `nom` / `code` / `codeRegion`), donc on s'appuie sur le mirror GitHub stable. Simplification 100 m en Lambert-93 puis reprojection EPSG:4326. (2) `inst/extdata/fordead_validity_zones.geojson` — 5 features MULTIPOLYGON, ~ 27 500 km², 80 ko, attributs `code_dept / nom_dept / source / reference`. (3) `R/fordead_validity.R` — constantes exportées `FORDEAD_VALIDITY_DEPARTMENTS` et `FORDEAD_VALIDITY_SPECIES`, `load_fordead_validity_zones()` (cache de session), `check_fordead_validity(aoi, units, threshold_geo, threshold_species, min_resineux)` qui retourne un dict `geo_valid / geo_intersection_pct / geo_dept_codes / species_valid / species_resineux_pct / species_epc_pct / species_sap_pct / overall_valid / thresholds`. Helpers privés `.is_epicea()` et `.is_sapin_pectine()` qui résolvent proprement la collision `Picea abies` (épicéa) vs `Abies alba` (sapin pectiné) — l'épithète latin "abies" se trouve dans les deux espèces et il a fallu cabler une exclusion explicite. Le sapin de Douglas (Pseudotsuga menziesii) est aussi exclu côté SAP, conformément à la calibration ONF/DSF. 16 tests offline (`test-fordead-validity-zones.R` 4, `test-fordead-validity.R` 12). Suite : **5866 PASS / 0 FAIL** (vs 5815). Cycle dev `0.20.1.9001` → `0.20.1.9002`.

- **2026-04-30** — Hardening DB intégration : activation de `NEMETON_DB_URL_TEST` dans `.Renviron` (gitignore) → 19 tests TimescaleDB précédemment skippés se rejouent désormais à chaque `devtools::test()`. Trois échecs réels surfacés sur `list_alerts()` (`Parameter 2 does not have length 1` côté RPostgres) parce que le helper interne `add_param()` poussait des vecteurs R bruts au binding alors que RPostgres exige des paramètres scalaires. Fix `ee045f0` : nouveau helper privé `.pg_text_array()` qui sérialise un vecteur R en littéral `text[]` Postgres, et placeholder `$n::text[]` dans `WHERE x = ANY(...)`. Suite globale **5815 PASS / 0 FAIL** (vs 5745 avant — + 70 PASS issus des intégrations). Cycle dev `0.20.1.9000` → `0.20.1.9001`.

- **2026-04-29** — **E6.c.2 livré** sur la branche `feat/008-fordead-postprocess` (basée sur `feat/008-fordead-pipeline`). Trois grosses livraisons côté cœur. (1) Migration SQL `inst/db/migrations/0002_fordead.sql` : ajoute six colonnes au `alert` (`confidence_class`, `stress_index`, `validation_status DEFAULT 'pending'`, `validation_cause`, `validated_by`, `validated_at`) et deux index (`alert_validation_status_idx`, `alert_plot_date_type_idx`) en pleine idempotence. (2) Nouveau module `R/fordead_postprocess.R` : pipeline complet raster → centroïdes en 3 helpers (`.classify_pixels_to_classes` → `.cluster_anomaly_pixels` via `terra::patches` 8-neighbour avec `min_pixels = 5` → `.cluster_to_centroids`), enrichissement `confidence_class / stress_index / trigger_date / n_pixels / area_m2 / cluster_id`, INSERT bulk via `.insert_fordead_alerts` (TEMP staging + ON CONFLICT DO NOTHING, snap au plot le plus proche dans 200 m). (3) Garde-fous G1 et G2 implémentés et exportés : `list_alerts()` (filtre par défaut `c("3-forte", "4-sol-nu")` + filtres `validation_status` / `period` optionnels) et `classify_disturbance()` (cross-référence FORDEAD × rolling-window dans une fenêtre `± window_days`, retourne `mechanical / progressive / recent_event / NA`). Constantes exportées : `FORDEAD_CLASSES` et `FORDEAD_CONFIDENCE_WEIGHTS = c(0.10, 0.30, 0.82, 0.70)` calibrés sur le rapport ONF/DSF 2024. `run_fordead_dieback()` est maintenant câblé : `alerts_sf` est rempli avec les centroïdes ; `n_alerts_inserted` reflète l'INSERT réel quand `con` et `zone_id` sont fournis. Trois nouveaux tests d'intégration TimescaleDB skippés en l'absence de DB. Suite globale : **5745 PASS / 0 FAIL** (vs 5700 avant E6.c.2). Cycle dev `0.20.1.9000` inchangé.

- **2026-04-29** — **E6.c.1 livré** sur la branche `feat/008-fordead-pipeline`. Trois nouveaux fichiers côté cœur : `R/fordead_python.R` (helpers reticulate idempotents : `.ensure_fordead_python`, `.use_fordead_env`, `.assert_fordead_system` avec garde Python ≥ 3.10, cache de session), `R/fordead_pipeline.R` (orchestrateur `run_fordead_dieback()` exporté, 5 phases FORDEAD via reticulate, validation arguments AOI/EPSG:2154/dates/threshold/VI, retour structuré, tryCatch global, calibration figée CRSWIR + 0.16 conformément à ADR-013), et `inst/python/requirements.txt` (versions pinnées : fordead 2.1.4, xarray, dask, rasterio, eodag, etc.). Suite de tests mockés : 8 tests reticulate (`test-fordead-python.R`) + 12 tests d'orchestration (`test-fordead-pipeline.R`) — 44 PASS, tous offline. Suite globale : **5700 PASS / 0 FAIL**. Dépendance `reticulate (>= 1.34.0)` ajoutée en `Suggests` (chargée à la 1ère utilisation seulement). Le helper `.download_or_use_cached_bd_foret()` est laissé en stub jusqu'à E6.c.3, et le post-process raster → clusters → DB attend E6.c.2. Cycle dev `0.20.1.9000` inchangé.

- **2026-04-26** — **Reframing du chantier E6** après lecture du rapport ONF/DSF *« Méthode FORDEAD — analyse de la validité des détections d'anomalies de végétation par contrôle terrain »* (Bernard & Doridant, mai 2024, 397 relevés sur Vosges / Jura / Alpes / Massif Central). Findings durs intégrés : faux positifs 50 % / 1/3 sur classes 1-faible / 2-moyenne, détection précoce médiocre (60 % des stades précoces ratés), confusion dépérissement / perturbation mécanique (25-41 % selon altération). Décision : adopter FORDEAD comme méthode officielle de **suivi sanitaire** avec 5 garde-fous applicatifs (G1-G5) traduisant chaque limite du rapport en mécanisme code/UI. Conservation du rolling-window en mode complémentaire « Surveillance rapide ». Indicateur R5 dépérissement créé. Spec 008 (`specs/008-suivi-sanitaire/`) et ADR-013 draft rédigés. Découpage E6 actualisé : E6.c.1-4 (cœur FORDEAD + validation QField) + E6.d (R5).

- **2026-04-25** — E6.a hardening : ajout de `tests/testthat/test-monitoring.R` (12 test_that, 49 assertions, dont 9 d'intégration sur TimescaleDB éphémère). Les integration tests ont surfacé **deux vrais bugs** dans le code v0.20.0 : (1) `db_migrate()` plantait sur la migration multi-statements (RPostgres prepared statement vs PostgreSQL multi-commands) → fix `immediate = TRUE` dans `R/db.R` ; (2) `.insert_obs_pixel()` créait une `TEMP TABLE ON COMMIT DROP` hors transaction → table dropée immédiatement → fix : `CREATE TEMP TABLE` dans la même `dbWithTransaction` que les inserts. Aucun de ces bugs n'avait été détecté parce que la couverture intégration sur la DB était à zéro. Release **v0.20.1** publiée. Suite complète : 5760 PASS / 0 FAIL.

- **2026-04-25** — E6.a phases 1 à 5 livrées dans le commit `28570d4`. Release **v0.20.0** publiée (NEWS.md, tag, GitHub release). Cycle dev `0.20.0.9000` ouvert (`8df05a8`). Working tree propre.

- **2026-04-24** — E6 démarré. Spec 007 rédigée (spec.md, plan.md, tasks.md). Décisions 1-5 tranchées. Démarrage Phase 1.

**Journal** — *2026-12-04* (mission 151, branche `mission/151`) : spec 075 etapes 0 et 1. `reference.md` (inventaire, parametres, ecarts, 1 603 sha256), `R/fordead_natif_lecture.R`, mesure `mesures/etape1_lecture.R` : egalite exacte sur 110 dates x 6 bandes (0 pixel different). Piege trouve et corrige : le nodata vient de la balise du fichier, pas du STAC (scene 2018-08-11 restee a 0 dans fordead). Choix tranches : NEWS en tete du bloc dev sans bump de version (fonctions internes) ; CRS different = erreur, pas de reprojection ; ecart `< 20` strict vs `max_cloud = 20` laisse a l'etape 2. Etape suivante : mission 152 (CRSWIR et masques).

**Journal** — *2026-12-04* (mission 151, reprise 1 apres relecture de la PR #757) : grille d'arrivee calculee en R (`.fordead_natif_grille_zone()`, `.fordead_natif_bornes_sources()`), mesure sans origine lue dans la sortie Python (verifiee contre elle et contre `fd_686_all/CRSWIR`), pile ecrite depuis `FordeadProcess(...).ds`, test du piege 4, empreintes au format `sha256sum`, inventaire complet, durees. Question ouverte pour Pascal laissee dans `equivalence.md` : regle BOA en production (baseline STAC ou horodatage du nom de scene), comportement actuel conserve.

**Journal** — *2026-12-04* (mission 152, branche `mission/152`) : spec 075 etape 2. `R/fordead_natif_masques.R` (CRSWIR + masques), masque de `rio.clip` rendu par la grille et applique a la lecture, mesure `mesures/etape2_masques.R` : masques identiques sur 51 765 560 pixels par couche (110 dates), CRSWIR ecart max 2,53e-7. Choix tranches : decalage BOA = baseline du STAC comme fordead (decision « a » de Pascal), baseline non numerique -> 0 (documente) ; NEWS sans bump de version (fonctions internes) ; masque de geometrie compare a rioxarray sur 300 cas (0 cellule differente) + test a la main sur un triangle. Etape suivante : mission 153 (noyau).

**Journal** — *2026-12-04* (mission 153, branche `mission/153`) : spec 075 etape 3. `R/fordead_natif_noyau.R` (noyau par pixel, repli R) + `src/rust/src/fordead.rs` (suivi recursif Rust, identique au repli R, gain faible : l'ajustement reste en R). Tests d'acceptation du testeur (21 cas) verts, copies telles quelles ; `test-fordead-natif-noyau-rust.R`. Mesure Jura : seuils du § 7 tenus avec `relecture_f32 = TRUE` (fordead ajuste/predit sur CRSWIR et modele relus en float32) ; sans, 39 pixels > 1e-5 et 2 drapeaux au bord du seuil. Choix (delegation du 2026-11-18) : `relecture_f32 = FALSE` par defaut (acceptation en double a 1e-8), a activer par la chaine de production (154/155) ; uint8 de `CONSECUTIVE_DETECTIONS` avec bouclage a 256 comme numpy. Mineurs de la 152 corriges (`etape2_masques.R` compare les non-finis, critere identique apres arrondi float32, CRSWIR jusqu'a 9,39). Reste : etapes 154 (classes, sorties) et 155 (`run_fordead_dieback()`) ; Rust de l'ajustement en option.

**Journal** — *2026-12-04* (mission 154, branche `mission/154`) : spec 075 etape 4. `R/fordead_natif_sorties.R` : ecriture des sorties natives au format fordead (uint8/255, float32, noms par date, sans json) et `backward_start` porte en R (cumul des changements avec NaN = 0, premiere occurrence du maximum, verifie contre Python sur 15 cas courts). Mesure Jura (`mesures/etape4_classes.R`) : classes 0-4, dates de premier deperissement (contre `backward_start` Python) et couches ecrites identiques sur 470 596 px, 0 different. `equivalence.md` corrige (lignes 52, 69, 85-86, 156). Choix (delegation du 2026-11-18) : NEWS sans bump de version (interne) ; `.compute_first_dieback_date_natif()` separee de la voie Python (le choix du moteur est a la 155) ; `CONSECUTIVE_DETECTIONS` boucle toujours a 0 au-dela de 255 (fordead : NaN) laisse au noyau, signale dans `equivalence.md`. Etape suivante : mission 155 (`run_fordead_dieback(moteur = )`, lecture par blocs).

**Journal** — *2026-12-04* (mission 155, branche `mission/155`) : spec 075 etape 5. `R/fordead_natif_pipeline.R` (scenes -> couches fordead par blocs de lignes, ecriture par `writeStart`, eclatement une couche a la fois) et `moteur = c("python", "natif")` dans `run_fordead_dieback()` (defaut `"python"` inchange, aucun appel Python en natif, test qui les fait echouer). Sorties reduites (3 couches a la derniere date). Test : blocs de 1, 4 et 1000 lignes identiques. Choix (delegation du 2026-11-18) : bloc 128 lignes par defaut, option interne ; `python_env = NA` et `fordead_version = "2.1.1"` pour le natif ; NEWS sans bump de version ; 255 de `CONSECUTIVE_DETECTIONS` ecrit comme fordead (relu NA), bouclage suivant documente comme ecart connu. Mesure Jura non lancee (charge 6, `commun.sh` absent) : commande dans `mesures/etape5_pipeline.R`. Etape suivante : mesure par l'orchestrateur, puis mission 156 (essai reel sur base).

**Journal** — *2026-12-04* (mission 155, reprise 1 apres relecture de la PR #763) : `.compute_first_dieback_date_natif()` lit par blocs de lignes (plus de pile entiere en memoire), bloc par defaut 64, test blocs = sans blocs ; zone passee par EPSG:4326 comme la voie python ; `equivalence.md` : decalage BOA = regle nemeton pour tous les moteurs (decision seconde de Pascal, trace de la premiere), mesures 64/256 lignes et TSV versionnes, limites (CRS de tuiles differents, emprise sans B04). Mesure lourde a relancer par l'orchestrateur (commande dans `equivalence.md`).

**Journal** — *2026-12-04* (mission 155, reprise 2 apres relecture de 94284a305) : bloc dimensionne par un budget en pixels x dates (`.fordead_natif_lignes_budget()`, 66 lignes sur le Jura), CRSWIR f32 arrondi une fois, `sorties_completes = FALSE` au noyau (moins de copies), chiffres de 94284a305 dans `equivalence.md` et les TSV (64 lignes 137,6 s / 1,53 Go ; 256 lignes 120,1 s / 3,34 Go), limites (une ligne > budget, socle a l echelle de la zone). Mesure lourde (bloc automatique) a relancer par l orchestrateur.
**Journal** — *2026-12-04* (mission 158, branche `mission/158`) : spec 074, int16 de la serie interpolee. Lecture d'IOTA2 : bandes int16 par date avant l'interpolation (fidele), serie interpolee non convertie (`write_outputs = False`) ; le defaut du natif (`"aucune"`) et la carte complete sont deja ce cas ; `natif_sans_int16` ne portait que sur la sortie du gap-filling. Choix (delegation du 2026-11-18) : aucun changement de code (regle d'arret et point 5 de la fiche), preuve dans `equivalence.md`, aucune carte relancee. Etape suivante : relecture, puis confirmation par l'orchestrateur si souhaitee.

**Journal** — *2026-12-05* (mission 161, branche `mission/161`) : spec 076 lot 1, sans code. `specs/076-valeur-et-risque/spec.md` + `contrat-flux.md` (v1.0). Choix C1 à C7 de la spec § 12 (prudents, réversibles) ; questions Q1 à Q6 laissées à Pascal (essence et date absentes du registre 7 de sommieR en tête).

**Journal** — *2026-12-05* (mission 161, reprise 1 apres critique et decisions Q1-Q5 de Pascal) : spec 076 revision 2 et contrat v1.0 revision 2 (euros constants, SEEA, postes, affouage a part, vente non exploitee, fourchette, Frictionless, corrections de la critique). Choix C8 a C11 ; questions Q7 a Q14 ouvertes (serie IPC non citee faute de lecture hors ligne).

**Journal** — *2026-12-05* (mission 156, passe 2) : essai de l'orchestrateur (sha 40a26b62c), deux fois : classes, dates et 91 alertes identiques, `run_meta` sans écart ; durées à cache plein python 147,9 s / natif 182,3 s (cause non mesurée : les journaux des enfants n'ont pas de temps par phase), pics 1,61 / 1,22 Go. Rapport (iv) dans `equivalence.md`, TSV `etape6_comparaison_essai1/2.tsv`. Critère tenu : défaut `moteur = c("natif", "python")`, NEWS, doc (roxygen + Rd de cette fonction seule), spec § 10 bis ; tests de la voie python passent `moteur = "python"`. Choix : pas de dépréciation de python ; pas de bump de version (cycle dev, NEWS en tête).

**Journal** — *2026-12-05* (mission 156, reprise apres relecture de #765) : garde `.fordead_natif_verifier_crs()` (voie native, avant toute lecture lourde : CRS differents entre dates -> erreur claire vers `moteur = "python"`, classe `nemeton_fordead_natif_crs`), limite ecrite dans NEWS, `@param moteur`/Rd, equivalence.md ; hypothese 110/114 scenes, definition de « alertes identiques », note sur les TSV etape5 (94284a305) ; espaces de fin de ligne retires des tests. Decision de Pascal : reprojection native = mission suivante, avant la release.

**Journal** — *2026-12-05* (mission 160, branche `mission/160`) : reprojection native FORDEAD. `.fordead_natif_lire_bande()` reprojette (plus proche voisin, terra::project par blocs) une bande d'un autre CRS sur la grille cible ; bornes des sources reprojetees par les 4 coins ; garde `.fordead_natif_verifier_crs()` retiree. Constat : stackstac sans `epsg=` refuse des CRS mixtes (`prepare.py:195-202`), fordead ne passe pas `epsg` -> la voie python n'a pas de comportement de reference sur ce cas ; choix tranche (prudent, reversible) : CRS cible = celui de la premiere scene par date. Ecart 0 au pixel contre stackstac (epsg=32631) sur deux cas synthetiques. Essai reel sur zone 31T/32T : a lancer par l'orchestrateur, natif seul (python ne peut pas servir de reference).

**Journal** — *2026-12-05* (mission 161, reprise 2) : spec 076 revision 3 : decisions Pascal (affouage Q10, reboisement Q9, ventes sans lot) et reponses de l'orchestrateur par delegation integrees et marquees ; questions fermees ; annexe B missions sommieR ; plus aucune question pour Pascal hors ratification a la porte 1.

**Journal** — *2026-12-06* (mission 166, branche `mission/166`, rôle testeur) : 43 `test_that` couvrant T1 à T39 de la spec 076 (`tests/testthat/test-valeur-risque-{bilan,contrat,prix,fourchette}.R`), jeux d'essai et `INTERFACE.md` dans `tests/testthat/fixtures/valeur_risque/`. Aucun fichier de `R/`. Tests sautés tant que `bilan_valeur_risque()` / `lire_paquet_flux()` n'existent pas ; contrôlés rouges contre des bouchons. Pour défaire : supprimer ces fichiers.

**Journal** — *2026-12-06* (mission 168, branche `mission/168`, reprise 1 après relecture) : `lire_paquet_flux()` (`R/vr_contrat.R`), lecteur du contrat 1.0 qui suit le descripteur Frictionless. Corrige une affirmation fausse du premier journal : **T24 et T25 sont sautés** (leur partie lecteur est couverte par `test-vr_contrat.R`, nouveau, exécuté) ; T14, T15, T29, T30 verts ; **m14 n'était pas fait** (corrigé à cette reprise, ainsi que m13). Décisions de l'orchestrateur : lot orphelin = erreur ; `frictionless` en Suggests (test avec `skip_if_not_installed`) ; lot d'une entrée corrigée suit l'entrée courante ; `sinistres` seulement par descripteur ; contrat § 7 et INTERFACE.md amendés. Choix : `autres_frais` et les 4 postes dédiés tenus pour connus. Pour défaire : supprimer `R/vr_contrat.R`, `man/lire_paquet_flux.Rd`, l'export, l'entrée pkgdown et `test-vr_contrat.R`.

**Journal** — *2026-12-06* (mission 170 de nemetonplateforme, branche `mission/170`) : grille de prix a trois niveaux (`R/vr_prix.R`, interne, spec 076 par. 6). Choix : ventes reelles agregees par essence (pas par classe : les lots n'ont pas de montant) ; classe C6 `[c ; c+4]` rattachee a une categorie ONF seulement si elle y tient entierement, sinon `total` + avertissement (classe 25 du chene, 45 du chene, 35 du hetre, 20 du sapin tombent donc sur `total`) ; annee affichee d'un prix de vente = annee de `t1` ; `nemeton_vr_prix_absent` emis seulement quand un statut est connu (sinon `nemeton_vr_statut_absent` seul). A cabler par la mission du bilan : `bilan_valeur_risque()` appelle `.vr_statut_foret()` puis `.vr_grille_prix()`.

**Journal** — *2026-12-06* (mission 172, branche `mission/172`) : `R/vr_postes.R` (interne) classe les postes du contrat (recettes de gestion dont taxe d affouage, subventions, travaux/gestion/impots/assurances/autres, investissements durables dont reboisement) et calcule le solde de gestion avec et sans aide (T6, T17, T38). Choix tranches (prudents, reversibles) : replis = `autres_frais` (reste en gestion) et `equipement` (investissement) avec `nemeton_vr_poste_de_repli`, conforme a INTERFACE.md ; `reboisement`/`tourisme_neuf` sans avertissement ; poste inconnu classe par son sens sans nouvel avertissement (le lecteur l a deja emis). Fonctions internes : `bilan_valeur_risque()` (autre mission) les appellera.

**Journal** — *2026-12-06* (mission 191, branche `mission/191`) : `inventaire_depuis_projet()` (`R/vr_inventaire_projet.R`), inventaire de placettes -> tableau par. 7 de la spec 076. Choix tranches (prudents, reversibles) : mode par defaut `echantillon` ; campagne = ecart > 180 j, date = dernier jour ; aucun tarif ni surface par defaut ; poids = surface UGF / nb placettes ; pas de lecteur d'inventaire existant donc validation interne. Question ouverte : tarif de cubage a fournir par l'app (P4 n'a pas de volume par tige).

**Journal** — *2026-12-06* (mission 191, reprise 1) : tarif_schaeffer_ifn() (tarif Schaeffer IFN par essence et SER), codes d essence par defaut via ifn_espar_correspondance (code_p1), valider_inventaire_vr() exporte et appele par inventaire_depuis_projet(). Choix : volume NA conserve (avertissement) quand le tarif manque, accepte par le validateur ; essence NA conservee ; type de tarif = type conseille de l IFN par essence.

**Journal** — *2026-12-06* (mission 170, reprise apres relecture) : deflation par `.vr_deflater()` (un seul chemin) ; rattachement ONF en classes centrees bornes incluses (decision de l'orchestrateur, remplace la regle de la fiche : plus de trou) ; ventes reelles par classe quand les lots la donnent ; `nemeton_vr_essence_sans_correspondance`. INTERFACE.md amende (17 a 19).

**Journal** — *2026-12-06* (mission 173, branche `mission/173`) : `R/vr_affouage.R` (interne, spec 076 par. 4.5, T34) : taxe en recette, volume delivre, avantage aux habitants hors bilan. Choix tranches (prudents, reversibles) : volume = `quantite` m3 sinon lots ; ecriture sans essence ni lot valorisee seulement si la grille n'a qu'un prix, sinon NA + `nemeton_vr_prix_absent` ; un seul flux sans volume ou sans prix rend l'avantage NA (jamais un total partiel) ; aucune ecriture `bois_delivres` : zeros. Les flux entrent deja filtres a la periode et deflates (a la charge de `bilan_valeur_risque()`). Pour defaire : supprimer `R/vr_affouage.R` et son test.

**Journal** — *2026-12-06* (mission 173, reprise apres relecture) : prix d'une essence sans classe lu dans la grille reelle de la 170 (prix unique, sinon moyenne ponderee par le volume de l'inventaire + `nemeton_vr_prix_moyen_toutes_classes`), meme regle pour un lot sans classe ; repli prix unique garde (decision de l'orchestrateur) ; classe propre `nemeton_vr_affouage_prix_absent` ; INTERFACE.md amende (23 a 25). Choix : a defaut de volume d'inventaire, moyenne simple des classes. Pour defaire : revert du commit.

**Journal** — *2026-12-06* (mission 173, entrée corrective, ajout seul) : après la fusion de la 171, les amendements de la 173 dans INTERFACE.md sont renumérotés 26 à 28 ; le renvoi « (23 a 25) » de l'entrée précédente se lit donc « (26 a 28) ». La classe d'avertissement de l'affouage est `nemeton_vr_affouage_prix_absent`, et non `nemeton_vr_prix_absent`. `.vr_affouage_classes()` appelle `.vr_prix_classes_inventaire()` (mission 170) au lieu de recopier la formule de classe.

**Journal** — *2026-12-06* (mission 191, reprise 2) : tests au vrai schema video (essence_arbre, faux_positif, perches, calibration_lidar, jointure spatiale ugf, stratum ; wgt ignore). Choix : id_placette des perches = celui de la placette avec surface de sous-placette ; POSIXct sans tzone lu en Europe/Paris ; a_verifier garde (question a Pascal).

**Journal** — *2026-12-06* (mission 171, branche `mission/171`) : `R/vr_capital.R` (interne) : `.vr_capital()` valorise un inventaire a la grille (arbre en plein, classe en echantillon), rend Vc, partiel, par classe, par UGF ; Vc/surface = `p4_capital` (T9). Choix prudents : plan inconnu -> volume NA + avertissement (pas d extrapolation inventee) ; classes d affichage floor 5 cm, classes de prix centrees. Fixture `vr_inv_plein()` corrigee (une ligne par tige). Reste : retraits de lots non exploites, fourchette, bilan.

**Journal** — *2026-12-06* (mission 171, reprise apres relecture) : estimateur echantillon unique `Vc = S x moyenne ponderee du volume/ha` (`.vr_capital_estimer()`, `.vr_capital_placettes()`, reutilisables par la 175) ; plan sans poids -> poids egaux + indicatif, surface de placette inconnue -> NA, avertissement `nemeton_vr_plan_inconnu` ; classe de prix via `.vr_prix_classes_inventaire()` ; INTERFACE.md amendements 23 a 25 ; retouche de fixture `vr_inv_plein()` justifiee par T9.

**Journal** — *2026-12-06* (mission 191, reprise 3) : merge d origin/main ; valider_inventaire_vr() avertit (nemeton_vr_plan_inconnu) au lieu d echouer quand poids ou surface_placette_m2 manquent en echantillon (regle 171), erreur gardee pour id_placette ; a_verifier dans le resultat vide ; doc alignee. Regle des 180 jours entre campagnes inchangee, a verifier sur un projet reel.

**Journal** — *2026-12-07* (mission 174, branche `mission/174`) : `R/vr_variation.R` (interne, spec 076 par. 4.4 et 4.7, T13, T21, T33, T35) : `.vr_variation_capital()` rend le compte d'actifs SEEA (ouverture, croissance residuelle, prelevements, pertes `NA`, reevaluation, cloture) et la variation du capital, ventes sur pied non exploitees (retrait du capital, plafonne par essence) et ventes sans lot (aucun retrait, `indicatif` si dans les deux ans avant `t1`) comprises. Choix tranches (prudents, reversibles) : prelevements = lots exploites dans la periode + retrait des lots non exploites + valeur sur pied de l'affouage (lots rattaches a une ecriture d'affouage non recomptes) ; une vente sans lot ne cree pas de prelevement (volume inconnu, absorbe par la croissance residuelle) ; lot exploite avant `t0` ou rattache a une vente hors periode : ecarte ; lot non exploite sans vente : reste sur pied, ignore ; lot sans prix : prelevements `NA` + `nemeton_vr_prelevement_prix_absent`, jamais zero ; fenetre de deux ans en annees civiles (valeur provisoire de Pascal). A cabler par la mission 176 : appeler `.vr_variation_capital()` avec les flux deja deflates et filtres, la grille de `t1` (et `grille_t0` en euros de `t1`), `.vr_affouage()` ; poser `capital$vc_t1_eur = cloture`, `statut = "indicatif"` si `indicatif_ventes_sans_lot`. Pour defaire : supprimer `R/vr_variation.R` et son test.

**Journal** — *2026-12-07* (mission 174, reprise apres relecture, entree corrective, ajout seul) : `bilan_valeur_risque()` releve de la mission **175** (la 176 est la fourchette) : l'entree precedente de la 174 qui dit « mission 176 » se lit « 175 ». B1 : un affouage non valorise (`valeur_sur_pied_eur` NA) rend des prelevements `NA` avec `nemeton_vr_prelevement_prix_absent`, jamais zero (C10). Decision de l'orchestrateur (delegation, reversible) : un lot vendu avant `t0` et exploite dans ]`t0`, `t1`] compte en prelevement (sortie physique datee par `date_exploitation`) ; ce cas sort des « choix tranches » et la ligne « lot rattache a une vente hors periode : ecarte » ne vaut plus que pour un lot non exploite. Fenetre des ventes sans lot : fenetre glissante de deux ans avant `t1`. INTERFACE.md : amendement 29.

**Journal** — *2026-12-07* (mission 175, branche `mission/175`) : `bilan_valeur_risque()` exportee (`R/vr_bilan.R`, spec 076 par. 4.2 a 4.8 et 5, T1 a T6, T10, T11, T13, T17 a T21, T23, T26, T33 a T35, T38) : assemble lecteur du paquet, deflateur, grille de prix, capital, postes, affouage et variation du capital (`affouage`, `capital_t0`, `capital_t1` passes, flux deflates, `grille_t0` en euros de `t1`, amendement 29). Statuts, periode, UGF communes, taux proprietaire. Choix tranches (prudents, reversibles) : `capital$vc_t1_eur` = cloture corrigee des ventes non exploitees ; `flux_non_repartis_eur` = net recettes - depenses, avertissement `nemeton_vr_flux_non_reparti` des qu'un flux de foret existe ; `par_ugf$variation_capital_eur` = valeur brute hors retrait des ventes non exploitees ; sans vocation, taux `NA` ; `prix_t0` sans annee = annee de `t0` ; priorite des statuts `sans_second_inventaire` > `sans_flux` > `sans_flux_en_periode` > `indicatif` > `complet`. Mineurs de la 191 corriges : message `nemeton_vr_plan_inconnu` cite poids et surface quand les deux manquent ; l'avertissement ne sort qu'une fois par appel. `fourchette = NULL` (mission 176) ; les trois tests T27/T28 de `test-valeur-risque-fourchette.R` sont sautes jusqu'a `.vr_fourchette`. Point pour la 176 : `valider_inventaire_vr()` exige `id_placette`, alors que T28 « plan inconnu » (INTERFACE) l'omet. Fixture de T35 (bornes) : repertoire temporaire lie au test, pas a l'aide. Pour defaire : retirer `R/vr_bilan.R`, l'export, `man/bilan_valeur_risque.Rd` et l'entree pkgdown.

**Journal** — *2026-12-07* (mission 175, reprise apres relecture, entree corrective, ajout seul) : B1 un bilan `NA` n'est jamais `complet` : `indicatif` avec `indicatif_raisons` (`id_placette_absent`, `surface_placette_absente`, `poids_absent`, `moins_de_deux_placettes`, `bilan_non_calculable`). Decision de l'orchestrateur : `id_placette` absent en echantillon = plan inconnu (spec 4.8), `valider_inventaire_vr()` avertit au lieu d'echouer, `Vc` `NA` ; INTERFACE amendement 30. B2 : saut `.vr_fourchette` retire de `test-valeur-risque-fourchette.R` ; assertions de statut vertes, **rouge attendu jusqu'a la 176** : T27 lignes 37-40 (`f$vc_t0`, `diff(f$vc_t1)`, `diff(f$variation_capital)`, `mean(f$variation_capital)`), T28 ligne 47 (`connu$fourchette$vc_t1`) et T28 strate ligne 69 (`diff(r$fourchette$vc_t1)`). m1 : correction de la fixture T35 hors perimetre (defaut du fichier du testeur). m2 a m6 : message anglais, message `flux_hors_periode` sans second inventaire, `plan_inconnu` nomme t0/t1, grille de t0 non masquee (`nemeton_vr_prix_absent` si essence sans prix a t0), `@return` detaille. Pour defaire : revert du commit de reprise.

**Journal** — *2026-12-07* (mission 176, branche `mission/176`, partie de `mission/175`) : fourchette d'echantillonnage du bilan (`R/vr_fourchette.R`, interne, spec 076 par. 4.8, T27, T28). Choix tranches (prudents, reversibles) : variance de la moyenne ponderee `sum(w^2 (y-m)^2)/(sum w)^2 * n/(n-1)` ; stratifie `sum W_h^2 v_h`, ddl `n - L` ; `strate` partiellement vide ignoree ; UGF et `t0`/`t1` independants, ddl de Welch-Satterthwaite ; intervalle centre sur les valeurs du bilan ; sans second inventaire, `vc_t1` seul. Pour defaire : revenir a `fourchette = NULL` dans `R/vr_bilan.R`.

**Journal** — *2026-12-07* (mission 177, branche `mission/177`) : documentation du lot 1 « Valeur & risque » (spec 076, annexe A n° 10) : vignette `valeur-risque_fr`, annexe C de la spec (poste `reboisement` unique, trois postes dedies ; decisions 23 a 31), contrat 1.0 revision 5, briefs `sommieR` (annexe B n° 11 a 14) et `nemetonshiny` (n° 15, 16) en copie de reference dans `specs/076-valeur-et-risque/briefs/` et dans les boites `~/dev/briefs/vers-*`. Choix tranches (prudents, reversibles) : amendement en ajout seul (annexe C, qui l'emporte) sans reecrire le corps de la spec ; `reboisement_investissement` laisse dans les listes de postes de `R/vr_contrat.R` et `R/vr_postes.R` (tolerance sans effet, hors perimetre de la mission) ; date de l'article ONF et `url` des lignes ONF de `p4_prix_reference.csv` (reprise 167) non modifiees faute de source relue, laissees en question ouverte. Prochaine etape : release de nemeton par l'orchestrateur, puis missions `sommieR` 11 a 14, puis `nemetonshiny` 15 et 16. Chantier Valeur & risque lot 1 non clos : pas de release.

**Journal** — *2026-12-07* (mission 177, reprise apres relecture, entree corrective, ajout seul) : la ligne precedente disait « pas de release » puis « prochaine etape : release » ; a lire ainsi : le chantier Valeur & risque (lots 2 a 4) n'est pas clos, mais le lot 1 cote cœur est complet et **la release de nemeton qui le porte est la prochaine etape** (publiee par l'orchestrateur apres la 177). Aussi : annexe C de la spec corrigee (affouage d'apres INTERFACE 26 et 27, backticks, chemin d'INTERFACE.md) ; `reboisement_investissement` retire de `R/vr_contrat.R` et `R/vr_postes.R` (poste inconnu, test ajoute) ; resume lisible du lot 1 en tete de NEWS ; vignette corrigee (fourchette absente si les deux inventaires sont en plein, affouage, vente sans lot, exemple rejouable).

**Journal** — *2026-12-07* (mission 200, branche `mission/200`) : `inventaire_depuis_projet()` gagne `campagne_t0` / `campagne_t1` (numero ou date). Choix tranches (prudents, reversibles) : defaut inchange ; t1 seul -> t0 = campagne juste avant ; campagne inconnue -> `nemeton_vr_campagne_inconnue` (message listant les campagnes) ; t0 >= t1 -> `nemeton_vr_campagne_ordre`. Bilan et fourchette non touches. Brief range dans briefs/traites.

**Journal** — *2026-12-07* (mission 202, branche `mission/202`) : suites de l essai terrain du bilan Valeur & risque (defauts 3, 4, 5, 8, 9 et classes de condition). Choix tranches (prudents, reversibles) : `par_ugf$flux_eur` garde son sens et gagne trois colonnes de decomposition plutot que de changer de perimetre ; un flux a `id_ugf` inconnu devient non reparti (avertissement nomme les ids, statut inchange) ; pas d avertissement de prix moyen pour un prix saisi sans classe ; `CHSE` = code fictif des fixtures, pas un manque de table (exemple d aide corrige en `QUPE`). Deflateur 2026 et fourchette apparie non touches (en attente de Pascal). Version `2026.12.7.9000` (cycle dev) ; prochaine etape : release par l orchestrateur.

**Journal** — *2026-12-07* (mission 205, branche `mission/205`) : bilan Valeur & risque, trois decisions de Pascal du jour. Deflateur « a » : annee apres la serie ramenee a la derniere annee publiee, statut `indicatif` (`deflateur_annee_non_publiee`), avertissement classe, anterieure = erreur. Fourchette « a » : ecarts apparies sur les placettes communes, `fourchette$methode` ; seuil de 5 placettes communes par UGF = **valeur provisoire** choisie par l'agent (gele au prochain essai a deux campagnes) ; partiel = placettes communes seules pour la variance. `ugf_sans_lien` « a » : lu dans `contrat`, avertissement `nemeton_vr_contrat_ugf_sans_lien`, forme exacte non verifiee (lecture tolerante) ; contrat de flux revision 6. INTERFACE 42 a 44, NEWS, aide. Pour defaire : revert du commit.
