# Brief nemetonshiny — passer `source_s2` aux appels FAST (cœur 2026.11.53)

**Émetteur** : session `nemeton` (cœur), 2026-11-29.
**Destinataire** : session `nemetonshiny`.
**Prérequis** : `nemeton (>= 2026.11.53)`.

## Constat

Projet `20261008_212542_uywc`, zone 76, FAST lancé sur THEIA le 2026-11-29 :
les cartes sont bien calculées sur `cache/layers/sentinel2_theia/`, mais **aucun
raster FAST ne dit de quelle source il vient**. Ni le COG continu
(`cache/layers/fast_alert/zone_76/fast_*.tif`) ni le masque 0-4
(`cache/layers/fast_alert_mask/zone_76/fast_alert_*.tif`) ne portent le tag
GeoTIFF `source_s2` (vérifié avec `gdalinfo`).

Cause : l'app appelle `nemeton::compute_fast_alert_mask()` avec le dossier déjà
résolu (`.source_s2_dossier_lecture(...)` → `sentinel2_theia`), **sans argument
`source_s2`**. Le cœur ne grave le tag que lorsqu'il connaît la source.

Seule trace aujourd'hui : `cache/layers/sentinel2/app_source_s2_fast.json`, qui
décrit le **dernier** lancement du projet, pas chaque fichier.

## Ce que le cœur offre depuis 2026.11.53

- `compute_fast_alert_mask(..., source_s2 = NULL)` : nouvel argument, transmis à
  `read_fast_alert_raster()`.
  - COG continu : tag `source_s2` gravé à l'écriture ; un COG déjà en cache
    **sans** tag est retagué au premier appel qui donne la source (même nom de
    fichier, rien à recalculer).
  - Masque 0-4 : tag `source_s2` gravé ; la source entre dans le nom adressé
    par contenu, donc un masque Sen2Cor et un masque THEIA ne partagent jamais
    un fichier.
  - Sans `source_s2` : comportement, noms et fichiers **inchangés**.
- `read_fast_alert_mask()` : quand le fichier porte le tag, le raster rendu a
  `attr(r, "source_s2")` (`"sen2cor"` ou `"theia"`).
- `read_fast_alert_raster()` : déjà `attr(r, "source_s2")` quand la source est
  donnée.

Passer `cache_dir = <…>/sentinel2_theia` **et** `source_s2 = "theia"` est sûr :
la résolution du dossier est idempotente (pas de `sentinel2_theia_theia`).

## Ce qui est demandé à l'app

Lu sur l'app installée `nemetonshiny 2026.11.6.9032` (le clone local de
`../nemetonshiny` date du 26 et ne contient pas ces fonctions) :

1. **`.compute_fast_mask()`** (`R/mod_monitoring_fast_alerts.R`) : ajouter un
   paramètre `source_s2` et le passer à `nemeton::compute_fast_alert_mask()`.
   Ses deux appelants dans `mod_monitoring_fast_alerts_server` (carte affichée,
   et pré-chauffage des tendances) lui passent la source **effective** du
   lancement FAST : `source_s2` de `app_source_s2_fast.json` s'il existe (il
   tient compte d'un repli THEIA → Sen2Cor), sinon `project_source_s2(proj$metadata)`.
2. **`.resolve_alert_raster()`** (plan de tirage de validation, dossier
   `fast_sampling/`) :
   - passer la même source à `compute_fast_alert_mask()` ;
   - **risque réel aujourd'hui** : la fonction commence par
     `read_fast_alert_mask(con, zone_id, cache_dir = cd)` et rend le masque le
     plus récent du dossier, **quelle que soit sa source**. Après un
     changement de source du projet, le tirage peut donc partir d'un masque de
     l'autre source. Avec 2026.11.53 : si `attr(r, "source_s2")` existe et
     diffère de la source voulue, ne pas réutiliser ce masque et recalculer.
     Un masque sans attribut (écrit avant 2026.11.53) est à traiter comme de
     source inconnue : recalculer avec la source donne un fichier tagué.
3. **Affichage (facultatif)** : la ligne « Source : … » de la carte FAST
   (`.source_s2_ligne_ui`) peut lire `attr(r, "source_s2")` du raster affiché
   plutôt que le seul JSON du dernier lancement.

## Critères d'acceptation

- Après un lancement FAST sur THEIA, `gdalinfo` sur le COG continu et sur le
  masque 0-4 de `zone_76` affiche `source_s2=theia` ; idem `sen2cor` après un
  lancement Sen2Cor.
- Les COG FAST existants (non tagués) prennent le tag au premier réaffichage,
  sans recalcul (même nom de fichier).
- Le plan de tirage de validation ne réutilise jamais un masque d'une autre
  source que celle du projet.
- Sans changement de source, rien ne se recalcule de plus qu'aujourd'hui.
