# Spec 074 — Rapport d'equivalence du moteur natif RECONFORT

Rapport tenu etape par etape (spec 074, section 8). Les donnees de reference ne sont pas
versionnees ; les mesures le sont (`mesures/`).

## Etape 1 — Masque par date (mission 140, 2026-12-02)

**Resultat : seuil tenu.** Le masque natif est identique a `MASKS/*_BINARY_MASK.tif` d'IOTA2
sur **100 % des pixels, pour chacune des 263 dates** (0 pixel different au total).

- **Reference** : zone 76, tuile T31TFN, v3, 2026 (copie figee du run `20261202T184943`, projet
  `20261008_212542_uywc`), 263 scenes MAJA L2A du 2025-01-01 au 2026-11-17.
- **Regle mesuree** : `CLM_R1 + SAT_R1 + EDG_R1`, somme brute, toute valeur non nulle masque, puis
  plus proche voisin sur la grille de reference (B2 de la premiere date, EPSG:2154, 10 m, 886 x 1150
  pixels, 1 018 900 pixels par date). Fonction `.reconfort_natif_masque_scene()`
  (`R/reconfort_natif_masque.R`), lecture par fenetres de 256 lignes.
- **Convention de valeurs** (lue dans la reference) : 1 = pixel masque, 0 = pixel utilisable. Les
  `*_BINARY_MASK.tif` declarent `NoData=0` : GDAL/terra lit donc les 0 comme NA ; la mesure remet NA a 0.
- **Mesure** : `mesures/etape1_masque.R` (environ 3 min), sortie brute
  `mesures/etape1_zone76.tsv`. Tous les pixels de la grille, pas un echantillon.
- **Le test n'est pas trivial** : 17 dates entierement utilisables, 180 entierement masquees, 66
  partielles.

| Mesure | Valeur |
|---|---|
| Dates comparees | 263 |
| Part de pixels identiques : minimum | 100,000 % |
| Part de pixels identiques : mediane | 100,000 % |
| Dates sous 99,9 % | 0 |
| Pixels differents (toutes dates) | 0 |

**Regles alignees sur le code d'IOTA2 (lecture seule, sans copie).** Le masque est reprojete sur
la grille de reference par OTB `Superimpose` avec `interpolator = nn` et sans `fv`
(`iota2/sensors/sentinel2.py`, etape du masque binaire) ; le defaut de `fv` est 0
(`share/otb/description/Superimpose.txt`). Donc une cellule de la grille hors emprise du masque
vaut 0 (utilisable), et un masque dans un autre CRS est reprojete en plus proche voisin :
la fonction fait de meme (un test couvre une scene UTM 31N sur une grille 2154).

**Limites.** (1) La mesure ne departage les regles que sur **83 dates** (66 partielles, 17 entierement
claires) : les 180 dates entierement masquees le sont par SAT/EDG avec CLM nul, ce qui ne distingue
pas la somme brute d'un masque CLM seul. Les 263 dates partagent aussi la grille de leur tuile :
le plus proche voisin n'a rien a reechantillonner ici ; le cas d'une autre grille ou d'un autre
CRS (UTM) n'est couvert que par les tests synthetiques. (2) Une seule tuile-annee ; la zone 63
reste a mesurer si elle est retrouvee ou relancee. (3) Seul le masque binaire est mesure : les bandes
reprojetees (etape 2) et les votes (etapes 3 a 5) ne le sont pas.

### Tableau par date

| Date | Scene | Pixels masques (natif) | Pixels masques (IOTA2) | Pixels differents | Part identique |
|---|---|---:|---:|---:|---:|
| 20250101 | SENTINEL2A_20250101-104753-241 | 1015111 | 1015111 | 0 | 100.000 % |
| 20250111 | SENTINEL2A_20250111-104749-690 | 120809 | 120809 | 0 | 100.000 % |
| 20250113 | SENTINEL2B_20250113-103755-290 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250114 | SENTINEL2A_20250114-105743-499 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250116 | SENTINEL2B_20250116-104751-172 | 1009474 | 1009474 | 0 | 100.000 % |
| 20250118 | SENTINEL2A_20250118-103754-725 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250119 | SENTINEL2B_20250119-105745-551 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250121 | SENTINEL2C_20250121-104821-549 | 671853 | 671853 | 0 | 100.000 % |
| 20250128 | SENTINEL2C_20250128-103823-715 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250215 | SENTINEL2B_20250215-104757-438 | 914196 | 914196 | 0 | 100.000 % |
| 20250217 | SENTINEL2C_20250217-103818-797 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250218 | SENTINEL2B_20250218-105750-202 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250223 | SENTINEL2C_20250223-105808-687 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250302 | SENTINEL2C_20250302-104817-417 | 691770 | 691770 | 0 | 100.000 % |
| 20250304 | SENTINEL2B_20250304-103759-152 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250305 | SENTINEL2C_20250305-105809-740 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250307 | SENTINEL2B_20250307-104755-972 | 7188 | 7188 | 0 | 100.000 % |
| 20250317 | SENTINEL2A_20250317-105758-196 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250317 | SENTINEL2B_20250317-104755-163 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250319 | SENTINEL2C_20250319-103819-593 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250320 | SENTINEL2B_20250320-105748-432 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250327 | SENTINEL2A_20250327-105753-598 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250327 | SENTINEL2B_20250327-104755-145 | 866939 | 866939 | 0 | 100.000 % |
| 20250331 | SENTINEL2A_20250331-103806-113 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250401 | SENTINEL2C_20250401-104815-751 | 108171 | 108171 | 0 | 100.000 % |
| 20250403 | SENTINEL2A_20250403-104804-528 | 13048 | 13048 | 0 | 100.000 % |
| 20250403 | SENTINEL2B_20250403-103754-889 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250404 | SENTINEL2C_20250404-105808-546 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250406 | SENTINEL2A_20250406-105758-066 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250406 | SENTINEL2B_20250406-104753-615 | 0 | 0 | 0 | 100.000 % |
| 20250408 | SENTINEL2C_20250408-103818-924 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250409 | SENTINEL2B_20250409-105747-545 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250410 | SENTINEL2A_20250410-103809-206 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250411 | SENTINEL2C_20250411-104815-254 | 0 | 0 | 0 | 100.000 % |
| 20250420 | SENTINEL2A_20250420-103809-425 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250428 | SENTINEL2C_20250428-103818-053 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250429 | SENTINEL2B_20250429-105747-116 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250429 | SENTINEL2B_20250429-105753-949 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250430 | SENTINEL2A_20250430-103810-183 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250501 | SENTINEL2C_20250501-104814-700 | 123638 | 123638 | 0 | 100.000 % |
| 20250503 | SENTINEL2A_20250503-104806-589 | 943665 | 943665 | 0 | 100.000 % |
| 20250503 | SENTINEL2B_20250503-103757-990 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250508 | SENTINEL2C_20250508-103815-619 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250509 | SENTINEL2B_20250509-105746-968 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250510 | SENTINEL2A_20250510-103808-768 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250511 | SENTINEL2C_20250511-104811-328 | 85972 | 85972 | 0 | 100.000 % |
| 20250514 | SENTINEL2C_20250514-105802-347 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250516 | SENTINEL2A_20250516-105800-495 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250516 | SENTINEL2B_20250516-104753-265 | 0 | 0 | 0 | 100.000 % |
| 20250518 | SENTINEL2C_20250518-103813-384 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250523 | SENTINEL2A_20250523-104809-540 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250530 | SENTINEL2A_20250530-103813-144 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250531 | SENTINEL2C_20250531-104813-439 | 159915 | 159915 | 0 | 100.000 % |
| 20250609 | SENTINEL2A_20250609-103811-834 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250612 | SENTINEL2A_20250612-104807-990 | 98703 | 98703 | 0 | 100.000 % |
| 20250613 | SENTINEL2C_20250613-105805-202 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250617 | SENTINEL2C_20250617-103814-808 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250618 | SENTINEL2B_20250618-105744-152 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250618 | SENTINEL2B_20250618-105747-513 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250619 | SENTINEL2A_20250619-103809-152 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250628 | SENTINEL2B_20250628-105747-819 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250628 | SENTINEL2B_20250628-105752-621 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250629 | SENTINEL2A_20250629-103812-804 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250630 | SENTINEL2C_20250630-104814-538 | 0 | 0 | 0 | 100.000 % |
| 20250702 | SENTINEL2A_20250702-104810-561 | 5820 | 5820 | 0 | 100.000 % |
| 20250702 | SENTINEL2B_20250702-103759-152 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250705 | SENTINEL2A_20250705-105803-722 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250705 | SENTINEL2B_20250705-104756-412 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250709 | SENTINEL2A_20250709-103814-873 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250710 | SENTINEL2C_20250710-104816-092 | 12824 | 12824 | 0 | 100.000 % |
| 20250712 | SENTINEL2A_20250712-104812-197 | 0 | 0 | 0 | 100.000 % |
| 20250712 | SENTINEL2B_20250712-103759-638 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250713 | SENTINEL2C_20250713-105808-641 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250715 | SENTINEL2A_20250715-105804-801 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250717 | SENTINEL2C_20250717-103819-277 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250725 | SENTINEL2B_20250725-104754-822 | 1016272 | 1016272 | 0 | 100.000 % |
| 20250807 | SENTINEL2B_20250807-105747-173 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250808 | SENTINEL2A_20250808-103810-979 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250811 | SENTINEL2A_20250811-104806-554 | 13736 | 13736 | 0 | 100.000 % |
| 20250811 | SENTINEL2B_20250811-103758-155 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250812 | SENTINEL2C_20250812-105804-556 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250814 | SENTINEL2A_20250814-105758-383 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250814 | SENTINEL2B_20250814-104755-317 | 0 | 0 | 0 | 100.000 % |
| 20250816 | SENTINEL2C_20250816-103815-447 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250817 | SENTINEL2B_20250817-105747-934 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250818 | SENTINEL2A_20250818-103809-595 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250819 | SENTINEL2C_20250819-104812-557 | 771816 | 771816 | 0 | 100.000 % |
| 20250824 | SENTINEL2A_20250824-105759-970 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250826 | SENTINEL2C_20250826-103815-352 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250831 | SENTINEL2A_20250831-104807-398 | 1007730 | 1007730 | 0 | 100.000 % |
| 20250831 | SENTINEL2B_20250831-103756-629 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250903 | SENTINEL2A_20250903-105759-497 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250903 | SENTINEL2B_20250903-104743-095 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250903 | SENTINEL2B_20250903-104752-505 | 449282 | 449282 | 0 | 100.000 % |
| 20250905 | SENTINEL2C_20250905-103812-924 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250906 | SENTINEL2B_20250906-105744-680 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250907 | SENTINEL2A_20250907-103808-888 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250910 | SENTINEL2A_20250910-104804-736 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250910 | SENTINEL2B_20250910-103754-860 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250917 | SENTINEL2A_20250917-103810-109 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250918 | SENTINEL2C_20250918-104805-564 | 0 | 0 | 0 | 100.000 % |
| 20250920 | SENTINEL2A_20250920-104807-825 | 0 | 0 | 0 | 100.000 % |
| 20250920 | SENTINEL2B_20250920-103754-276 | 1018900 | 1018900 | 0 | 100.000 % |
| 20250928 | SENTINEL2C_20250928-104808-530 | 892587 | 892587 | 0 | 100.000 % |
| 20250930 | SENTINEL2A_20250930-104808-505 | 1016601 | 1016601 | 0 | 100.000 % |
| 20251001 | SENTINEL2C_20251001-105800-974 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251007 | SENTINEL2A_20251007-103811-519 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251008 | SENTINEL2C_20251008-104807-035 | 530275 | 530275 | 0 | 100.000 % |
| 20251010 | SENTINEL2A_20251010-104807-927 | 23004 | 23004 | 0 | 100.000 % |
| 20251010 | SENTINEL2B_20251010-103754-456 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251011 | SENTINEL2C_20251011-105758-456 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251013 | SENTINEL2A_20251013-105759-723 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251013 | SENTINEL2B_20251013-104752-235 | 1003213 | 1003213 | 0 | 100.000 % |
| 20251015 | SENTINEL2C_20251015-103807-075 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251016 | SENTINEL2B_20251016-105745-390 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251017 | SENTINEL2A_20251017-103810-079 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251018 | SENTINEL2C_20251018-104804-049 | 202330 | 202330 | 0 | 100.000 % |
| 20251105 | SENTINEL2B_20251105-105741-628 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251107 | SENTINEL2C_20251107-104804-848 | 265470 | 265470 | 0 | 100.000 % |
| 20251122 | SENTINEL2B_20251122-104747-364 | 10696 | 10696 | 0 | 100.000 % |
| 20251127 | SENTINEL2C_20251127-104802-120 | 960765 | 960765 | 0 | 100.000 % |
| 20251209 | SENTINEL2A_20251209-104807-375 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251209 | SENTINEL2B_20251209-103753-377 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251215 | SENTINEL2B_20251215-105743-547 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251217 | SENTINEL2C_20251217-104800-998 | 1014628 | 1014628 | 0 | 100.000 % |
| 20251225 | SENTINEL2B_20251225-105744-725 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251226 | SENTINEL2A_20251226-103815-885 | 1018900 | 1018900 | 0 | 100.000 % |
| 20251230 | SENTINEL2C_20251230-105752-737 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260103 | SENTINEL2C_20260103-103802-473 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260119 | SENTINEL2C_20260119-105745-960 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260202 | SENTINEL2C_20260202-103755-115 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260205 | SENTINEL2C_20260205-104753-046 | 931437 | 931437 | 0 | 100.000 % |
| 20260207 | SENTINEL2A_20260207-103817-960 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260207 | SENTINEL2B_20260207-103750-473 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260208 | SENTINEL2C_20260208-105746-378 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260227 | SENTINEL2B_20260227-103754-171 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260302 | SENTINEL2B_20260302-104751-404 | 199304 | 199304 | 0 | 100.000 % |
| 20260304 | SENTINEL2C_20260304-103756-123 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260305 | SENTINEL2B_20260305-105743-934 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260309 | SENTINEL2A_20260309-104812-819 | 3608 | 3608 | 0 | 100.000 % |
| 20260309 | SENTINEL2B_20260309-103754-094 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260312 | SENTINEL2A_20260312-105806-002 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260312 | SENTINEL2B_20260312-104750-532 | 866492 | 866492 | 0 | 100.000 % |
| 20260315 | SENTINEL2B_20260315-105742-328 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260317 | SENTINEL2C_20260317-104755-320 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260319 | SENTINEL2A_20260319-104814-271 | 0 | 0 | 0 | 100.000 % |
| 20260319 | SENTINEL2B_20260319-103751-565 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260320 | SENTINEL2C_20260320-105747-788 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260327 | SENTINEL2C_20260327-104754-698 | 704706 | 704706 | 0 | 100.000 % |
| 20260405 | SENTINEL2A_20260405-103818-898 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260406 | SENTINEL2C_20260406-104751-668 | 19443 | 19443 | 0 | 100.000 % |
| 20260408 | SENTINEL2A_20260408-104812-969 | 0 | 0 | 0 | 100.000 % |
| 20260408 | SENTINEL2B_20260408-103754-574 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260409 | SENTINEL2C_20260409-105742-830 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260414 | SENTINEL2B_20260414-105743-215 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260415 | SENTINEL2A_20260415-103815-134 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260418 | SENTINEL2A_20260418-104811-594 | 245214 | 245214 | 0 | 100.000 % |
| 20260418 | SENTINEL2B_20260418-103752-886 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260419 | SENTINEL2C_20260419-105745-145 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260421 | SENTINEL2A_20260421-105803-367 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260421 | SENTINEL2B_20260421-104749-058 | 11564 | 11564 | 0 | 100.000 % |
| 20260423 | SENTINEL2C_20260423-103756-373 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260424 | SENTINEL2B_20260424-105741-164 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260425 | SENTINEL2A_20260425-103815-321 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260426 | SENTINEL2C_20260426-104753-717 | 0 | 0 | 0 | 100.000 % |
| 20260501 | SENTINEL2A_20260501-105800-363 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260501 | SENTINEL2B_20260501-104749-768 | 6352 | 6352 | 0 | 100.000 % |
| 20260508 | SENTINEL2A_20260508-104805-760 | 14650 | 14650 | 0 | 100.000 % |
| 20260508 | SENTINEL2B_20260508-103753-041 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260509 | SENTINEL2C_20260509-105745-694 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260514 | SENTINEL2B_20260514-105742-242 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260523 | SENTINEL2C_20260523-103754-194 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260524 | SENTINEL2B_20260524-105741-063 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260525 | SENTINEL2A_20260525-103812-386 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260526 | SENTINEL2C_20260526-104750-299 | 5723 | 5723 | 0 | 100.000 % |
| 20260528 | SENTINEL2A_20260528-104809-486 | 0 | 0 | 0 | 100.000 % |
| 20260528 | SENTINEL2B_20260528-103750-499 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260529 | SENTINEL2C_20260529-105742-486 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260607 | SENTINEL2A_20260607-104808-490 | 170498 | 170498 | 0 | 100.000 % |
| 20260607 | SENTINEL2B_20260607-103753-270 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260613 | SENTINEL2B_20260613-105743-716 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260614 | SENTINEL2A_20260614-103811-591 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260615 | SENTINEL2C_20260615-104752-722 | 0 | 0 | 0 | 100.000 % |
| 20260617 | SENTINEL2A_20260617-104808-968 | 300234 | 300234 | 0 | 100.000 % |
| 20260617 | SENTINEL2B_20260617-103754-381 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260618 | SENTINEL2C_20260618-105745-284 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260620 | SENTINEL2A_20260620-105801-932 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260620 | SENTINEL2B_20260620-104751-323 | 8300 | 8300 | 0 | 100.000 % |
| 20260622 | SENTINEL2C_20260622-103755-600 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260623 | SENTINEL2B_20260623-105743-910 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260624 | SENTINEL2A_20260624-103813-868 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260625 | SENTINEL2C_20260625-104752-242 | 0 | 0 | 0 | 100.000 % |
| 20260627 | SENTINEL2A_20260627-104809-510 | 6140 | 6140 | 0 | 100.000 % |
| 20260627 | SENTINEL2B_20260627-103753-950 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260628 | SENTINEL2C_20260628-105744-439 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260702 | SENTINEL2C_20260702-103754-507 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260703 | SENTINEL2B_20260703-105742-965 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260704 | SENTINEL2A_20260704-103811-971 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260705 | SENTINEL2C_20260705-104752-221 | 18588 | 18588 | 0 | 100.000 % |
| 20260708 | SENTINEL2C_20260708-105745-430 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260710 | SENTINEL2A_20260710-105801-143 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260710 | SENTINEL2B_20260710-104751-884 | 15282 | 15282 | 0 | 100.000 % |
| 20260712 | SENTINEL2C_20260712-103756-602 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260713 | SENTINEL2B_20260713-105745-112 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260714 | SENTINEL2A_20260714-103815-085 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260717 | SENTINEL2A_20260717-104809-853 | 201038 | 201038 | 0 | 100.000 % |
| 20260720 | SENTINEL2A_20260720-105802-916 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260720 | SENTINEL2B_20260720-104753-331 | 10684 | 10684 | 0 | 100.000 % |
| 20260722 | SENTINEL2C_20260722-103757-594 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260723 | SENTINEL2B_20260723-105746-131 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260724 | SENTINEL2A_20260724-103813-760 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260725 | SENTINEL2C_20260725-104754-605 | 1018116 | 1018116 | 0 | 100.000 % |
| 20260727 | SENTINEL2A_20260727-104810-831 | 844982 | 844982 | 0 | 100.000 % |
| 20260727 | SENTINEL2B_20260727-103756-637 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260728 | SENTINEL2C_20260728-105747-008 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260802 | SENTINEL2B_20260802-105745-742 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260804 | SENTINEL2C_20260804-104753-713 | 350622 | 350622 | 0 | 100.000 % |
| 20260806 | SENTINEL2A_20260806-104810-165 | 968053 | 968053 | 0 | 100.000 % |
| 20260806 | SENTINEL2B_20260806-103755-557 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260807 | SENTINEL2C_20260807-105745-670 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260809 | SENTINEL2A_20260809-105802-306 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260809 | SENTINEL2B_20260809-104751-923 | 349515 | 349515 | 0 | 100.000 % |
| 20260811 | SENTINEL2C_20260811-103755-362 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260812 | SENTINEL2B_20260812-105743-966 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260813 | SENTINEL2A_20260813-103812-070 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260814 | SENTINEL2C_20260814-104753-460 | 633400 | 633400 | 0 | 100.000 % |
| 20260819 | SENTINEL2A_20260819-105800-223 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260819 | SENTINEL2B_20260819-104749-394 | 154 | 154 | 0 | 100.000 % |
| 20260821 | SENTINEL2C_20260821-103752-930 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260822 | SENTINEL2B_20260822-105742-024 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260823 | SENTINEL2A_20260823-103810-744 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260824 | SENTINEL2C_20260824-104750-253 | 910239 | 910239 | 0 | 100.000 % |
| 20260902 | SENTINEL2A_20260902-103810-907 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260903 | SENTINEL2C_20260903-104750-773 | 1015528 | 1015528 | 0 | 100.000 % |
| 20260906 | SENTINEL2C_20260906-105743-149 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260908 | SENTINEL2A_20260908-105759-890 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260908 | SENTINEL2B_20260908-104750-052 | 0 | 0 | 0 | 100.000 % |
| 20260910 | SENTINEL2C_20260910-103753-485 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260912 | SENTINEL2A_20260912-103812-359 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260915 | SENTINEL2A_20260915-104806-296 | 3608 | 3608 | 0 | 100.000 % |
| 20260915 | SENTINEL2B_20260915-103754-059 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260922 | SENTINEL2A_20260922-103809-448 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260923 | SENTINEL2C_20260923-104753-383 | 2 | 2 | 0 | 100.000 % |
| 20260925 | SENTINEL2A_20260925-104806-503 | 80422 | 80422 | 0 | 100.000 % |
| 20260925 | SENTINEL2B_20260925-103755-458 | 1018900 | 1018900 | 0 | 100.000 % |
| 20260926 | SENTINEL2C_20260926-105746-294 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261002 | SENTINEL2A_20261002-103809-197 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261005 | SENTINEL2B_20261005-103755-644 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261006 | SENTINEL2C_20261006-105746-911 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261012 | SENTINEL2A_20261012-103807-737 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261015 | SENTINEL2A_20261015-104803-948 | 991884 | 991884 | 0 | 100.000 % |
| 20261015 | SENTINEL2B_20261015-103754-546 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261016 | SENTINEL2C_20261016-105746-286 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261028 | SENTINEL2B_20261028-104753-518 | 959304 | 959304 | 0 | 100.000 % |
| 20261030 | SENTINEL2C_20261030-103753-392 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261031 | SENTINEL2B_20261031-105746-335 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261101 | SENTINEL2A_20261101-103801-952 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261102 | SENTINEL2C_20261102-104749-216 | 981287 | 981287 | 0 | 100.000 % |
| 20261104 | SENTINEL2A_20261104-104758-847 | 0 | 0 | 0 | 100.000 % |
| 20261104 | SENTINEL2B_20261104-103756-768 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261114 | SENTINEL2A_20261114-104758-341 | 0 | 0 | 0 | 100.000 % |
| 20261114 | SENTINEL2B_20261114-103756-488 | 1018900 | 1018900 | 0 | 100.000 % |
| 20261117 | SENTINEL2A_20261117-105750-981 | 1018900 | 1018900 | 0 | 100.000 % |

## Etape 2 — Reechantillonnage des bandes (mission 141, 2026-12-03, reprise 1)

**Verdict : `terra` cubic + troncature vers 0 egale `Superimpose bco` d'OTB hors de la bande de bord
(3 pixels) ; la bande de bord (1,2 % des pixels de la tuile) differe. Pas de portage du noyau en
Rust.** Sur les 89 dates de la zone 76 qui ont des donnees, hors bord : 99,998 a 100 % de pixels
identiques, ecart maximal de 1 (unite de reflectance x 10 000). Sur la bande de bord : 2 a 4 % de
pixels identiques, ecart moyen de 16 a 26. L'orchestrateur en rend compte a Pascal.

**Reference.** Les bandes reprojetees par IOTA2 sont les `*_FRE_STACK.tif` de la copie figee
(`s2_download/extracted/T31TFN/<scene>/`, 263 fichiers, Int16, 1150 x 886, EPSG:2154, NoData
-10000, produits par OTB 9.1.0), sur la grille
`features/T31TFN/tmp/Sentinel2_T31TFN_reference.tif`. Ordre des couches
(`iota2/sensors/sentinel2.py`) : B4 = 3, B5 = 4, B6 = 5, B8A = 8, B11 = 9, B12 = 10. La mesure lit la
valeur brute (le NoData -10000 n'est pas converti en NA cote reference).

**Fonction** : `.reconfort_natif_bandes_scene()` (`R/reconfort_natif_bandes.R`), bandes B4, B5, B6,
B8A, B11, B12 sur la grille de la 140 (886 x 1150, EPSG:2154, 10 m), `terra::resample(method =
"cubic")` sur une fenetre elargie de 3 pixels source, lecture par fenetres de 256 lignes, masque de
la 140 applique (pixels masques a NA), **troncature vers 0** puis ecriture en int16. La troncature
est celle d'OTB (conversion du flottant en int16) : avec `round()`, seuls 49,4 % des pixels de
B5 a B12 etaient identiques (biais de +1 sur l'autre moitie). Un CRS different est reprojete
(`terra::project`, cubic).

**Mesure** : `mesures/etape2_bandes.R`, **toutes les dates avec donnees** (89 sur 263 ; les 174
autres sont entierement `NoData`, tuile hors passage), 6 bandes, tous les pixels (89,6 millions
hors bord et 1,08 million en bord par bande). Sorties : `mesures/etape2_zone76.tsv` (par date, bande
et zone) et `etape2_zone76_synthese.tsv`. Duree : environ 10 minutes.

| Bande | Zone | Pixels identiques | Ecart moyen | 99e centile | Ecart max |
|---|---|---:|---:|---:|---:|
| B4 (10 m) | hors bord | 100 % | 0 | 0 | 0 |
| B4 (10 m) | bord | 100 % | 0 | 0 | 0 |
| B5 | hors bord | 99,9991 % | 0,0000085 | 0 | 1 |
| B5 | bord | 3,4 % | 17,1 | 106 | 609 |
| B6 | hors bord | 99,9984 % | 0,0000156 | 0 | 1 |
| B6 | bord | 2,2 % | 22,4 | 114 | 998 |
| B8A | hors bord | 99,9985 % | 0,0000150 | 0 | 1 |
| B8A | bord | 1,9 % | 26,0 | 128 | 613 |
| B11 | hors bord | 99,9985 % | 0,0000147 | 0 | 1 |
| B11 | bord | 3,0 % | 18,4 | 98 | 584 |
| B12 | hors bord | 99,9991 % | 0,0000088 | 0 | 1 |
| B12 | bord | 3,9 % | 16,4 | 91 | 549 |

(Unite : reflectance x 10 000. « Bord » = les 3 premiers et derniers rangs et colonnes de la tuile,
1,2 % des pixels ; 12 180 pixels par date. Aucun pixel valide d'un cote et NoData de l'autre.)

**Description de l'ecart.**
- *B4* : meme grille que la reference, aucun reechantillonnage ; identique partout, bord compris.
- *Hors bord* : 1 pixel sur 65 000 environ differe, toujours de 1 (fin de troncature en flottant).
  L'hypothese du voisinage de `NoData`, avancee dans la premiere version, est abandonnee : les
  ecarts d'environ 200 etaient sur le 3e pixel depuis le bord.
- *Bord* : la regle de bord d'OTB differe de celle de GDAL (support du noyau tronque a la
  fenetre) ; les 3 pixels de bord de la tuile ne sont pas reproduits. Ecart moyen 16 a 26, maximum
  550 a 1000. Les cellules concernees sont celles dont le noyau de rayon 2 sort de la tuile ; cote
  produit, le bord d'une tuile est recouvert par la tuile voisine et la zone d'etude est en general
  loin du bord, mais aucun test n'a ete fait dans ce sens.

**Cout de la branche reprojection (fenetre de 256 lignes).** Bande B11 de la zone 76 copiee en UTM
31N : une fenetre de 256 lignes en `terra::project(method = "cubic")` prend 0,33 s, contre 0,05 s
sans changement de CRS. Une date complete (six bandes, toute la tuile en 2154, sans reprojection) :
environ 1,5 a 2 s. Aucune optimisation dans cette mission.

**Limites.** (1) Une seule tuile-annee, tuile deja en 2154 a 10 m : la branche reprojection n'est
couverte que par les tests synthetiques et le chronometrage ci-dessus, pas par une mesure contre
IOTA2. (2) Les bandes B5 a B12 sont sur 20 m source ; un rapport de grille different de 2 n'est pas
mesure. (3) Le § 4 de la spec (« arrondies ») ne decrit pas la troncature : a faire corriger par
Pascal (porte par l'orchestrateur).

**Annexe : premiere version de la mesure (abandonnee).** Elle comparait `terra` cubic arrondi a un
noyau de Keys ecrit a part, faute d'avoir repere les `*_FRE_STACK.tif` ; elle ne prouvait rien sur
OTB et est dans l'historique (commit 603015c). Son hypothese sur le NoData est fausse.

## Etape 3 — Gap-filling lineaire (mission 142, 2026-12-03, reprise 1)

**Verdict : les trois seuils du § 6 sont tenus sur l'echantillon de 1000 pixels** (classe identique
99,7 % pour 99 % exige ; ecart moyen des votes 1,17 pour 5 ; repartition 0,2 point au pire pour 0,5).
La premiere version de ce rapport concluait a 64,4 % et « cause non identifiee » : elle etait fausse,
l'ecart venait d'un **bogue du lecteur SharkRF** (mission 095), pas du gap-filling.

**Cause du premier ecart.** La ligne des classes d'un arbre du modele s'ecrit : numero, nombre de
feuilles L, **un 0**, les L classes, puis 134 (« 0 0 » de plus pour le 1er arbre). `reconfort_sharkrf_lire()`
lisait les classes a partir du 3e jeton, donc prenait le 0 de tete : chaque feuille recevait la classe de sa
voisine. Corrige a partir du 4e jeton (`R/reconfort_sharkrf.R`), commentaire de format et controle de
longueur compris ; la fixture des tests, qui avait la meme erreur, est refaite au vrai format. Verifie
par le relecteur : le predicteur R egale `otbcli_ImageClassifier` a 100 %, et le gap-filling egale
`otbcli_ImageTimeSeriesGapFilling` a 100 % (fenetre 80 x 80 de la zone 76). **Consequence** : les sorties de
la voie `acquisition = "sen2cor"` produites avant ce correctif sont fausses et sont a refaire.

**Fonctions** (internes, non branchees sur `run_reconfort_dieback()`) : `.reconfort_natif_gapfill()`
(`R/reconfort_natif_gapfilling.R`) choisit le noyau Rust `rust_gapfill_lineaire` (`src/rust/src/gapfill.rs`)
s'il est compile, le repli R `.reconfort_natif_gapfill_r()` sinon (`NEMETON_NO_RUST=1` ou
`options(nemeton.rust = FALSE)`). Regles de la spec § 4 telles quelles. R et Rust rendent des matrices
**identiques** (`expect_identical`, 300 pixels x 40 dates, trois modes de conversion, un pixel sans date
valide). `.reconfort_natif_caracteristiques()` enchaine gap-filling des six bandes puis
`reconfort_caracteristiques_v3()` (134 variables, `min_obs = 2L` explicite) ; **c'est le script de mesure**
(`mesures/etape3_gapfilling.R`), et non cette fonction, qui appelle `reconfort_sharkrf_predire()`.

**Mesure** : `mesures/etape3_gapfilling.R`, resultats bruts `mesures/etape3_zone76.tsv`. Echantillon : 1000
pixels tires avec la graine 93 parmi les 520 591 pixels du masque OSO de la zone 76 ayant un vote IOTA2.
Entrees : `*_FRE_STACK.tif` et `*_BINARY_MASK.tif` d'IOTA2 (« iota2_entrees », etape isolee), ou chaine
native des etapes 1 et 2 (« natif », de bout en bout). 263 dates d'entree dans la serie ; **76 ont au moins
une donnee utilisable sur l'echantillon** (la tuile entiere en compte 89 : ce sont deux perimetres
differents, 76 pour les 1000 pixels, 89 pour la tuile), 67 dates de sortie (20250101 a 20261023, celles de
`Sentinel2_T31TFN_interpolation_dates.txt`), modele `model_1_seed_0.txt` du run. Verite :
`final/ProbabilityMap_seed_0.tif` (votes sur 1000, classes 1, 2, 3), classe = argmax. Aucun des 1000
pixels n'est a moins de 3 pixels du bord : « tuile entiere » et « hors bord de 3 pixels » donnent les memes
chiffres, et la bande de bord n'est pas evaluee. Pas de calcul en tuile entiere (1 M de pixels x 1000
arbres en repli R, au-dela des 30 minutes).

| Variante | Classe identique | Ecart abs. moyen des votes (sur 1000) | Classes 1 / 2 / 3 : IOTA2 -> natif (%) | Ecart de repartition max |
|---|---:|---:|---|---:|
| Entrees IOTA2, troncature (etape isolee) | 99,7 % | 1,17 | 66,5 -> 66,7 ; 8,6 -> 8,5 ; 24,9 -> 24,8 | 0,2 pt |
| Chaine native complete, troncature (bout en bout) | 99,7 % | 1,17 | 66,5 -> 66,7 ; 8,6 -> 8,5 ; 24,9 -> 24,8 | 0,2 pt |
| Entrees IOTA2, arrondi | 99,6 % | 1,17 | 66,5 -> 66,7 ; 8,6 -> 8,4 ; 24,9 -> 24,9 | 0,2 pt |
| Entrees IOTA2, sans conversion entiere | 100 % | 0,00 | identique | 0 pt |

Seuils : classe identique >= 99 %, ecart moyen <= 5, repartition <= 0,5 point par classe : tous tenus.
Au defaut retenu (« aucune » conversion entiere) : **100 %**, **0**, **0 point**. En troncature (variante
mesuree, non retenue) : 99,7 %, 1,17, 0,2 point. Intervalle de confiance a 95 % de l'identite en troncature (Wilson, n = 1000) : environ
99,1 a 99,9 % ; le seuil de 99 % est donc tenu au point, pas avec une grande marge.

**Effet de chaque correction, une a une** (depuis la chaine native complete) :

| Correction retiree | Classe identique | Ecart moyen des votes |
|---|---:|---:|
| bicubique -> plus proche voisin (prototype 093) | **90,7 %** (-9,0 points) | 22,7 |
| troncature int16 -> flottant | 100 % (+0,3 point) | 0,00 |
| troncature -> arrondi | 99,6 % (-0,1 point) | 1,17 |
| masque natif -> masque du prototype (CLM R1 et R2, EDG R1, SAT R1 et R2) | 99,6 % (-0,1 point) | 1,31 |

Le **bicubique** est la correction qui compte (9 points de classe). Le masque pese peu (0,1 point) sur cet
echantillon. **Troncature, arrondi ou flottant** : la troncature (celle d'OTB, etape 2) et l'arrondi
donnent 99,7 et 99,6 % ; **sans aucune conversion entiere, le resultat est identique a IOTA2 sur les 1000
pixels (100 %, ecart 0)**. **Etabli** (decision de Pascal du 2026-12-03, lecture du code installe d'IOTA2 et essai) : IOTA2 calcule les
indices en float32 en memoire ; l'int16 n'est que le type d'ecriture (`sensors/sentinel2.py:895-907`,
`write_outputs` a False, `common/raster_utils.py:1544`, `ExportImage` en float32). Le defaut de
`.reconfort_natif_gapfill()` est donc **`"aucune"`** (flottant) ; `"trunc"` et `"round"` restent disponibles.
La troncature de l'etape 2 (bandes) ne change pas : les `FRE_STACK` sont bien ecrits en int16. La spec 074
§ 4 et § 5.1 sont corrigees en consequence.

**Limites** : une seule tuile-annee ; 1000 pixels ; bande de bord de 3 pixels et tuile entiere non mesurees ;
branche de reprojection non couverte par une mesure contre IOTA2.

## Etape 4 — Predicteur Rust du modele v3 (mission 143, 2026-12-03)

Le crate gagne `rust_sharkrf_votes` (`src/rust/src/sharkrf.rs`) : il prend le modele lu par
`reconfort_sharkrf_lire()` (pas de second lecteur) et une matrice de 134 caracteristiques, rend les votes
sur 1000 ; `reconfort_sharkrf_predire()` l'utilise quand le noyau est compile (et l'option `nemeton.rust`
n'est pas `FALSE`), sinon le repli R, inchange. Meme regle de descente (`x <= seuil` a gauche) ; la classe
reste l'argmax des votes (`max.col(, "first")`, egalite -> premiere colonne), cote R comme cote Rust.

**Egalite exacte des votes R / Rust** (tests `test-reconfort-sharkrf.R`, `expect_identical` sur la matrice
entiere) : foret fabriquee de 25 arbres (valeurs placees exactement sur des seuils), et vrai v3 sur 3000
pixels aleatoires (variable `NEMETON_TEST_V3_MODELE`). Sur 100 000 pixels du script de mesure, l'empreinte
des votes (colonne 1, un pixel sur 997) est la meme voie R et voie Rust (44 252).

**Simple precision** : un test d'une ligne convertit `x` en float32 (aller-retour 4 octets) et compare les
classes ; sur la foret fabriquee la classe est inchangee sauf valeur a moins de 1e-7 d'un seuil (seuil du test
99 %). Le modele de reference (OTB, ci-dessous) recoit des caracteristiques flottantes. **Comparaison a OTB
(relecture du 2026-12-03, mission 144)** : le predicteur Rust, egal au repli R, egale `otbcli_ImageClassifier` a
**100 %** (classes et votes, 16 400 pixels dont 6 400 reels de la zone 76), caracteristiques passees en float32 ;
en double, 0,01 % des pixels different d'un vote (classes identiques). Le test avait ete saute dans la mission 143
parce que le script `otbcli` du conda fait `source otbenv.profile` sous `/bin/sh` et echoue en silence : il faut
`PATH=$E/bin:$PATH OTB_APPLICATION_PATH=$E/lib/otb/applications` (`E=~/miniforge3/envs/nemeton-reconfort`).

**Mesure** (vrai v3, 1000 arbres, caracteristiques synthetiques uniformes 0,2-1,5, graine 1, machine de
developpement, un seul fil, `mesures/etape4_predicteur.R` sous `/usr/bin/time -v`) :

| Voie | Pixels | Temps de prediction | Pic memoire du processus |
|---|---:|---:|---:|
| Rust | 1 000 000 | 163,0 s | 3,77 Go (le script de mesure : `runif` + `matrix`, soit 1,07 Go la matrice d'entree ; le modele compact pese ~0,1 Go et la sortie 12 Mo) |
| Rust | 100 000 | 14,4 s | 1,11 Go |
| R pur | 100 000 | 88,3 s | 1,26 Go |

Rapport R / Rust : **6,1 fois** a 100 000 pixels. La voie R n'a pas ete lancee sur 1 M (extrapolation lineaire
d'environ 880 s, non mesuree). La lecture du modele (fichier de 205 Mo) prend 19 a 29 s, hors du temps de
prediction. Mesure, pas promesse (§ 7) : donnees synthetiques, un pixel de la tuile reelle descend moins
profondement que ces valeurs uniformes (a mesurer a l'etape 5).

**Optimisation retenue** : boucle d'arbres en exterieur et sous-blocs de 512 pixels recopies ligne par ligne
(variables d'un pixel contigues) : la premiere version (pixels en exterieur, 1000 arbres par pixel) a ete
mesuree a 40,8 s pour 100 000 pixels apres inversion des boucles ; le sous-bloc ramene a 14,4 s (2,8 fois).


## Etape 5 — Moteur natif dans `run_reconfort_dieback()` (mission 144, 2026-12-03)

**Livre** : argument `moteur = c("iota2", "natif")` (defaut `"iota2"`) ; `.reconfort_carte_natif()` calcule la
carte par blocs de lignes (taille de bloc deduite d'un budget memoire de 1500 Mo et du nombre de dates, `budget_mo`). Par bloc : masque OSO, puis pour
chaque date (une seule ouverte) les trois masques R1 (etape 1) et, si au moins un pixel est utilisable, les six
bandes bicubiques (etape 2) ; gap-filling lineaire et caracteristiques (etape 3) ; passage en float32 ; votes
(etape 4) ; ecriture des cinq rasters de la voie IOTA2 bloc par bloc. La memoire est celle d'un bloc (pixels du
masque x dates x six bandes, ~13 Ko par pixel pour 263 dates), pas celle de la tuile.

**Choix tranches (delegation du 2026-11-18)** : grille de reference = B2 de la premiere date (comme IOTA2) ;
**toutes les scenes ingerees**, sans borne a la grille de dates du modele (IOTA2 interpole avec ses 263 dates
d'entree, dont les 8 apres le 2026-10-23 : `Sentinel2_T31TFN_input_dates.txt` finit au 20261117), dedoublonnees
par nom de scene ; taille de bloc deduite d'un budget memoire (`budget_mo`, 1500 Mo) divise par le cout par pixel
(nombre de dates compris), donc un pic independant du nombre de dates ; sorties alignees sur IOTA2 : Byte, Byte,
Int16 x 3 et **NoData = 0** sur les cinq fichiers (un 0 se lit NA) ; `run_meta.json` : `moteur` seulement pour
`natif`.

**Questions de sens (historique)** : la carte brute a 0 hors du masque OSO (IOTA2 classe toute l'image, le masque
n'est applique qu'aux fichiers `masked`) etait ouverte ici ; **tranchee par Pascal le 2026-12-04**, voir la section
« Mission 148 » plus bas (carte brute comme IOTA2). Les deux autres questions (plusieurs tuiles, diagnostic pixel) ont
ete tranchees par Pascal le 2026-12-03, voir ci-dessous.

**Quatrieme seuil (masque binaire par date >= 99,9 %)** : mesure a l'etape 1 sur les 263 masques
`*_BINARY_MASK.tif` de la zone 76 : **100 % de pixels identiques pour chacune des 263 dates** (0 pixel different,
voir « Etape 1 »). La regle n'a pas change depuis ; l'etape 5 la reutilise telle quelle.

**Controle de bout en bout sur une petite fenetre (mission 144, avant la mesure complete).** Fenetre de 20 x 60
cellules de la zone 76 (390 pixels du masque OSO), 263 scenes, bloc par defaut :
classe identique **100 %**, ecart moyen des votes **0**, parts des classes 1/2/3 identiques (94,87 / 5,13 /
0 %), 74 s, pic RSS 974 Mo. C'est un controle que le script tourne, pas la mesure du par. 6.

**Mesures du par. 6 sur la zone 76 entiere : a produire.** Calcul complet (tous les pixels du masque
`mask_oso_deciduous_compress.tif`, 520 591 pixels) lance par l'orchestrateur sous controle de charge :

```
R=~/.cache/nemetonplateforme/reference-reconfort/zone76-2026-run20261202T184943
/usr/bin/time -v Rscript specs/074-reconfort-moteur-natif/mesures/etape5_carte.R \
  $R/s2_download/extracted \
  $R/results/iota2_results_classif_labels-z76-S2_2026/final \
  <model_1_seed_0.txt du v3> $R/masks/mask_oso_deciduous_compress.tif <sortie_dir>
```

Le script (lecture seule sur la reference) ecrit la carte native et `<sortie_dir>/etape5.tsv` : pixels du masque,
nombre de scenes, classe identique (seuil >= 99 %), ecart absolu moyen des votes (<= 5), parts et ecarts des
classes 1/2/3 (<= 0,5 point), temps, pic RSS (cible <= 4 Go, **relevee a <= 5 Go par Pascal le 2026-12-04** : depuis la mission 148 le natif classe toute l'image comme IOTA2, soit environ deux fois les pixels du masque OSO sur la zone 76 ; l'ancienne cible de 4 Go et la mesure a 3,4 Go de la section « Mission 148 » restent lisibles ; `/usr/bin/time -v` fait foi). Les votes sont lus dans
`ProbabilityMap_seed_0.tif` (brut, comme a l'etape 3) : `Final_Proba_map_masked2026.tif` declare NoData = 0 et lit
NA les 75 pixels du masque a 0 vote ; dans les deux cartes NA est ramene a 0. **Aucun resultat complet n'est
annonce ici tant que ce calcul n'est pas fait.**

### Troisieme passe (2026-12-03) : plusieurs tuiles et diagnostic pixel

**Plusieurs tuiles (choix « b » de Pascal).** Plus d'erreur « une seule tuile ». Chaque tuile a sa grille (B2 de sa
premiere date), ses scenes et le meme modele, par blocs ; la carte de la zone est assemblee comme IOTA2. Lu dans
IOTA2 (lecture seule, AGPL, rien copie) : `validation/classification_shaping.py` appelle
`file_utils.assemble_tile_merge()`, un `gdalwarp` par fichier (`-srcnodata 0 -tr 10 -10`, sans `-t_srs` ni `-te`,
meme type que l'entree ; ordre des rasters = ordre du systeme de fichiers, `file_utils.py:132-146` et `498-513`, correction mission 148 ; le natif trie par nom de tuile). Consequences reproduites par `.reconfort_natif_assembler()` :
projection de la premiere tuile, emprise = union, origine au coin haut-gauche de l'union, plus proche voisin,
**derniere tuile non nulle gagnante sur le recouvrement**, un 0 ne remplace rien ; *« couche par couche pour les
probabilites » est remplace par la mission 148 : c'est le pixel entier (toutes les bandes) qui est remplace des qu'une
bande est non nulle, voir « Mission 148 »*. Teste sur deux petites tuiles synthetiques qui se chevauchent (priorite, 0 qui n'ecrase pas, grille
de sortie 12 x 6 a 10 m, cinq fichiers aux memes noms) ; `run_meta.json` liste les tuiles. **Non mesure** : le
recouvrement reel de deux tuiles de la zone 76 n'existe pas (une seule tuile), le comportement n'est donc verifie
que sur des donnees synthetiques et sur la lecture du code d'IOTA2.

**Diagnostic pixel (choix « a »).** `features_bundle` n'est plus NA en natif : meme enumeration des scenes
(`.enumerate_reconfort_s2_scenes()` sur `s2_download/extracted`), meme ecriture (`.write_reconfort_features_bundle()`),
meme emplacement (`zone_<id>/run_<run_id>/`) que la voie IOTA2, donc lisible par `read_reconfort_pixel_series()`
(appel de `nemetonshiny`, relu en lecture seule : `mod_monitoring_reconfort_map.R`) sans rien changer cote application.
Test : run natif de bout en bout, bundle relu par le lecteur existant, memes champs et meme nombre de couches que le
bundle construit par le code de la voie IOTA2 sur les memes scenes.

**Carte brute a 0 hors du masque OSO** : tranche le 2026-12-04, voir « Mission 148 » plus bas.

### Carte complete de la zone 76 (orchestrateur, sha c531581a5) et diagnostic (mission 144, quatrieme passe)

**Resultat de la mesure complete** (19 min, pic memoire 3,3 Go, ≤ 4 Go tenu) : classe identique **99,15 %**
(seuil ≥ 99 % tenu), ecart absolu moyen des votes **2,82** (≤ 5 tenu), part de la classe 1 a **0,514 point** d'ecart
(seuil ≤ 0,5 : **non tenu**). Merge refuse en l'etat.

**Diagnostic de l'orchestrateur** : 4 441 pixels du masque OSO (525 032 sur la grille native) etaient classes par le
natif (2 700 classe 1, 280 classe 2, 1 461 classe 3) et valent 0 (NoData) dans `Classif_Seed_0.tif` d'IOTA2 ; hors de
ces pixels, le natif egale IOTA2 sur 520 589 pixels sur 520 591 (2 ecarts = egalites de votes). Ecart de fidelite, pas
de precision.

**Cause (lue dans le code d'IOTA2, lecture seule)** : IOTA2 ne classe que les cellules du masque de classification
`MASK_region_1_T31TFN.tif`, c'est-a-dire l'empreinte de la tuile **erodee de 4 pixels** (`sampling/tile_envelope.py:179-195`,
`erode_unit = 4`), voir spec 074 § 5.1 point 9. Verifie sur la reference : ce masque est vide (NoData) sur exactement
les 4 441 pixels, `nbView` y vaut 47 a 60 dates (donc pas une regle de validite), et `PixelsValidity.tif` n'est vide
la que parce que la classe y est 0. Le masque OSO de la reference (`mask_oso_deciduous_compress.tif`, grille decalee de
quelques metres) compte 525 032 cellules une fois ramene a la grille d'IOTA2, dont 520 591 dans le masque de
classification.

**Correction** : le natif ne classe que les cellules dans l'empreinte erodee de `erosion_px = 4` pixels
(`.reconfort_natif_dans_empreinte()` : lignes et colonnes `e` a `n - e`, base 1) ; les autres valent 0 dans les cinq
sorties. Regle mesuree sur le masque d'IOTA2 : sur les 525 032 cellules OSO, elle redonne 520 541 cellules gardees
contre 520 591 : **326 cellules en desaccord (0,06 %)**, toutes sur les lignes 4 et 883 et leurs colonnes voisines : l'empreinte
de la zone 76 est un rectangle exact (`envelope/T31TFN.shp` = la grille rentree de 40 m), le residu vient de la
rasterisation OTB de l'enveloppe, qui laisse des bords flous (ligne 4 : 842 cellules sur 1 143 ; colonne 4 : 863 sur
878 ; ligne 883 : 497 ; colonne 1147 : 7). La regle 4..n-4 est le meilleur ajustement rectangulaire (326 desaccords,
contre 913 pour 5..n-4) ; la rasterisation OTB n'est pas reproduite. L'emprise d'IOTA2 est l'union des empreintes des
dates (`sensors/sentinel2.py:618`) puis `keep_biggest_area` et l'erosion de 4 pixels (`tile_envelope.py:179-195`) ; le
natif prend le rectangle de la grille : equivalent ici, pas pour une AOI au bord d'une orbite (limite connue, hors
mission). `PixelsValidity.tif` n'est pas produit par le natif (hors des cinq
fichiers de la fiche).

**Controle sur une petite fenetre contenant ces pixels** (lignes 1 a 40, colonnes 161 a 240 de la zone 76, bord haut
inclus, empreinte de la grille entiere) : 3 110 pixels du masque, **27 pixels vides d'un cote seulement**
(bords flous de la ligne 4), classe identique 99,13 %, ecart des votes 2,89. Ce controle ne vaut pas mesure du § 6 : la
mesure complete est a relancer par l'orchestrateur avec la meme commande. Le script compte maintenant
`vide_un_cote_seulement` (pixel du masque a 0 d'un cote et classe de l'autre, compte comme different).

### Mission 148 (2026-12-04) : assemblage fidele, carte brute, resultats de la carte complete

**Resultats de la carte complete de la zone 76 apres l'erosion de 4 pixels** (orchestrateur, commentaire sur nemeton #753) :
525 032 pixels du masque OSO, 263 scenes, classe identique **99,94 %**, ecart absolu moyen des votes **0,21**, parts de
classes −0,005 / +0,001 / −0,006 point (classes 1 / 2 / 3), **326 pixels vides d'un seul cote** (bords flous de la
rasterisation OTB, voir plus haut), 3,4 Go de pic memoire, 18 min. La mesure precedente (sans erosion) etait de
0,514 point sur la classe 1, a cause des 4 441 pixels du cadre. Seuils : classe identique ≥ 99 % tenu, votes ≤ 5 tenu,
parts ≤ 0,5 point tenu.

**Assemblage multi-tuiles (`.reconfort_natif_assembler()`).**
- *Pixel entier* : un pixel d'une tuile suivante remplace tout le pixel (toutes les bandes) des qu'une bande est non nulle,
  comme le `gdalwarp` 3.9.3 de l'environnement d'IOTA2 ; vide seulement si toutes les bandes valent 0. Compare au
  `gdalwarp` 3.9.3 d'IOTA2 (env. conda, comparaison exacte) sur deux tuiles synthetiques a trois bandes. **Observe** : le
  `gdalwarp` 3.11 du systeme remplace en plus un zero d'un pixel valide par −1 ; le 3.9.3 d'IOTA2 non, le natif non plus
  (la CI, sans l'env. conda, compare la structure en ramenant −1 a 0).
- *Ordre* : IOTA2 suit l'ordre du systeme de fichiers (`file_utils.py:132-146`, `498-513`), pas l'ordre des noms comme la
  spec le disait ; le natif trie par nom de tuile (`order(names(rasters))`), independant de l'ordre de l'appelant.
- *Projections differentes* : reprojection sur la premiere tuile (emprise de l'union calculee dans sa projection) au lieu de l'erreur. **Ecart connu** : la reprojection du natif s'ecarte de celle du `gdalwarp` 3.9.3 d'IOTA2 d'une colonne et de 5 pixels sur 718 301 (bords de l'image reprojetee).

**Carte brute comme IOTA2 (decision de Pascal du 2026-12-04).** Le natif classe toute l'image dans l'empreinte
(`masque_path = NULL`), `classif` et `probability` sont bruts ; le masque OSO s'applique ensuite par
`.reconfort_natif_appliquer_masque()` (meme regle que `mask_and_compress_rasters.py`, phase 7) sur les trois fichiers
masques. Test : sortie masquee identique a l'etape Python d'IOTA2 (env. conda `nemeton-reconfort`) sur un jeu synthetique.
**Mesure sur la zone 76, carte complete sur toute l'image** (orchestrateur, commentaire sur nemeton #754, main
22a98799e) : 
- *masque OSO* : 525 032 pixels, classe identique **99,94 %**, ecart des votes **0,21**, **326** pixels vides d'un seul
  cote, parts de classes −0,005 / +0,001 / −0,006 point ;
- *toute l'image* : 1 018 900 pixels, classe identique **99,92 %**, ecart des votes **0,27**, **820** pixels vides d'un
  seul cote. Les metriques « image » comptent les pixels a 0 des deux cotes (comme identiques) ;
- **16 min 39 s**, **pic memoire 4,5 Go (4 545 Mo)**, sous la nouvelle cible de 5 Go (relevee par Pascal le
  2026-12-04, voir plus haut) ; la cible de 4 Go d'origine aurait ete depassee, ce que la classification de toute
  l'image (environ deux fois les pixels du masque OSO) explique.

**Emprise (point 5).** IOTA2 prend l'union des empreintes des dates (`sensors/sentinel2.py:618`) ; le natif prend le rectangle
de la grille (B2 de la premiere date). Equivalent sur la zone 76, different pour une AOI au bord d'une orbite : **note, non
traite** (aurait demande de lire les empreintes de chaque date et de reproduire `keep_biggest_area`, hors d'un correctif
simple).

**Fragilites traitees** : `natif_tuiles/` supprime apres assemblage ; le repli par position `extracted[[i]]` est remplace par
une erreur explicite ; l'enumeration des scenes du bundle natif est bornee aux dossiers des tuiles du run.

## Seconde tuile-annee : Marsannay-la-Cote, zone 67, 2025 (mission 145, 2026-12-04)

**Reference** (decision de Pascal du 2026-12-04, en lieu et place de Couchey/zone 63 et de Sombernon) : foret
communale de Marsannay-la-Cote, tuile T31TFN, v3, annee 2025, **203 scenes MAJA** (copie figee du run IOTA2
`20261204T144736`, 1 h 35, pic 10 Go, base de test), grille 1 028 x 916 pixels (941 648 pixels), meme modele
`model_1_seed_0.txt` que la zone 76 (octet pour octet). **Remarque** : les scenes vont de janvier 2024
a decembre 2025 (la fiche disait « novembre 2024 ») ; la grille de dates du modele 2025 commence au 2024-01-01,
donc toutes servent. Meme tuile que la zone 76, autres dates, autres nuages : 72 dates sur 203 ont des donnees dans
l'echantillon de l'etape 2, contre 89 sur 263 pour la zone 76.

**Scripts** : `mesures/etape5_carte.R` prend maintenant l'annee en 7e argument (defaut 2026, zone 76 inchangee ;
chaine vide en 6e pour toute l'image) ; `mesures/etape3_gapfilling.R` prend `ETAPE_ZONE` et `ETAPE_ANNEE` (defauts 76
et 2026) et remet a 0 les votes IOTA2 lus NA (NoData = 0), ce qui ne change rien sur la zone 76 (aucun pixel de
l'echantillon concerne) mais donnait `NA` partout sur la zone 67 (pixels a vote nul dans une classe). Sorties versionnees :
`etape1_zone67.tsv`, `etape2_zone67.tsv`, `etape2_zone67_synthese.tsv`, `etape3_zone67.tsv`.

### Tableau des deux tuiles-annees

| Mesure (seuil du § 6) | Zone 76, 2026 | Zone 67, 2025 |
|---|---|---|
| Etape 1 : masque par date identique (>= 99,9 %) | 100 % sur 263 dates, 0 pixel different | **100 % sur 203 dates, 0 pixel different** (4 dates entierement utilisables, 138 entierement masquees, 61 partielles) |
| Etape 2 : bandes hors bord (identiques) | 99,998 a 100 %, ecart max 1 (89 dates, toutes) | **99,993 a 100 %** (72 dates, toutes) ; ecart max 1 sur B4, jusqu'a 5 530 sur les autres bandes, tous le 2024-08-29 |
| Etape 2 : bande de bord (3 pixels) | 2 a 4 % identiques, ecart moyen 16 a 26 (B4 : 100 %) | 1,7 a 4,1 % identiques, ecart moyen 17 a 29 (B4 : 100 %) |
| Etape 3 : classe identique (>= 99 %), chaine reelle (`"aucune"`) | **100 %** (1000 px) | **99,2 %** (1000 px) |
| Etape 3 : idem, variante troncature de sortie (`natif_complet`) | 99,7 % | 99,0 % : tenu de justesse |
| Etape 3 : ecart moyen des votes (<= 5), chaine reelle | **0,0007** | **1,87** (max 47) |
| Etape 3 : idem, variante troncature de sortie | 1,17 | 2,71 (max 47) |
| Etape 3 : ecart des parts de classe (<= 0,5 point) | 0,2 au pire | **0,3** au pire (classes 2 et 3) |
| Etape 4 : predicteur Rust egal au repli R, egal a OTB | 100 % | meme modele, meme code : non refait (mesure synthetique, independante de la tuile) |
| Etape 5 : carte complete, classe identique | 99,94 % (masque OSO), 99,92 % (image) | **99,24 %** (masque OSO, 376 014 px), **99,49 %** (image, 941 648 px) |
| Etape 5 : ecart absolu moyen des votes (<= 5) | 0,21 (masque OSO), 0,27 (image) | **2,12** (masque OSO), **1,60** (image) |
| Etape 5 : parts de classes 1 / 2 / 3 (<= 0,5 point) | -0,005 / +0,001 / -0,006 | **-0,053 / +0,028 / +0,030** |
| Etape 5 : pixels vides d'un seul cote | 326 (masque OSO), 820 (image) | 219 (masque OSO), 730 (image) |
| Etape 5 : temps, pic memoire (<= 5 Go) | 16 min 39 s, 4,5 Go | **12 min 24 s, 4,1 Go** (4 126 Mo) |

### Ecarts par etape (zone 67)

- **Etape 1** : identique a la zone 76, a l'octet pres. La regle `CLM + SAT + EDG` tient sur 203 dates et une autre annee.
- **Etape 2** : meme resultat que la zone 76 hors bord (un pixel sur 70 000 differe d'une unite) ; la bande de bord
  de 3 pixels differe comme avant (ecart connu, non corrige). Mesure sur **les 72 dates** qui ont des donnees, comme
  la zone 76 (une premiere passe sur 20 dates avait donne 99,9985 a 100 % et un ecart max de 1). **Hors bord, les
  72 dates donnent 99,993 % a 100 % de pixels identiques, et un ecart max de 1 seulement sur B4** : sur les cinq
  autres bandes, la date du 2024-08-29 compte environ 3 850 pixels differents par bande (706 866 pixels, 703 014
  identiques en B5) avec des ecarts jusqu'a 5 530 ; les 71 autres dates ont un ecart max de 1, comme la zone 76. La
  cause de cette date n'est pas etablie ici (mesure, non diagnostique). Bande de bord : B4 a 100 % sur les deux
  zones, 1,7 a 4,1 % identiques sur les cinq autres (zone 76 : 1,9 a 3,9 %).
- **Etape 3** (1 000 pixels du masque OSO tires au hasard, graine 93, parmi 371 615 ; 63 dates sur 203 ont un pixel
  utilisable dans l'echantillon) : **99,0 % de classes identiques**, ecart moyen des votes **2,71**, classe 1
  50,2 % des deux cotes, classe 2 7,1 contre 7,4, classe 3 42,7 contre 42,4. Les trois seuils sont tenus, mais la
  marge est faible sur la classe identique (99,0 pour 99 exige) et l'ecart des votes est plus de deux fois celui
  de la zone 76 (2,71 contre 1,17). Lecture : meme avec les **entrees d'IOTA2 elles-memes** (bandes et masques
  d'IOTA2, sans rien du natif), la chaine R donne 99,0 % (troncature) et 99,2 % (arrondi ou sans conversion) :
  l'ecart ne vient donc pas du masque ni du reechantillonnage natifs ; il vient de la chaine de calcul en aval des
  bandes (conversion, interpolation, predicteur), non isolee ici : hypothese, a verifier. Sans le reechantillonnage
  bicubique le resultat s'effondre (91,5 %, ecart 26,9) : la correction de la mission 141 reste necessaire.
  **Variante `natif_sans_int16` : 99,2 % et ecart 1,87**, meilleure que `natif_complet` (99,0 / 2,71) comme sur
  la zone 76 : c'est la **chaine reelle** (defaut `"aucune"`), pas une variante (mission 158).
  **Note** : la mission 145 et sa relecture avaient presente la variante tronquee comme le natif ; la decision de
  bascule (mission 157) reposait sur la carte complete (99,24 %), qui portait deja sur la chaine reelle, et n'en
  est pas touchee.
- **Etape 5, carte complete** (orchestrateur, sha f233ef458, 203 scenes, `etape5_carte.R ... "" 2025`, 12 min 24 s,
  pic 4 126 Mo sous la cible de 5 Go ; `mesures/etape5_zone67.tsv`) : sur le **masque OSO** (376 014 pixels), classe
  identique **99,24 %**, ecart des votes **2,12**, parts de classes -0,053 / +0,028 / +0,030 point, 219 pixels vides
  d'un seul cote ; sur **toute l'image** (941 648 pixels), **99,49 %**, votes **1,60**, 730 pixels vides d'un seul
  cote. **Les quatre seuils du § 6 sont tenus sur la seconde tuile-annee.** Ecart avec la zone 76 (99,94 % sur le
  masque OSO, votes 0,21) : 0,70 point de classes identiques et un ecart de votes dix fois plus grand ici, mesures
  telles quelles, sans explication etablie. Le controle sur une petite fenetre (40 x 80 cellules, 3 054 pixels du
  masque : 99,44 %, votes 1,61, 27 s, pic 1 091 Mo) est joint dans `mesures/etape5_zone67_fenetre.tsv`.

Commande de la mesure (aussi dans l'en-tete du script) :

```
R=~/.cache/nemetonplateforme/reference-reconfort/zone67-marsannay-2025-run20261204T144736
/usr/bin/time -v Rscript specs/074-reconfort-moteur-natif/mesures/etape5_carte.R \
  $R/s2_download/extracted \
  $R/results/iota2_results_classif_labels-z67-S2_2025/final \
  $R/models/v3/model_1_seed_0.txt $R/masks/mask_oso_deciduous_compress.tif <sortie_dir> "" 2025
```

### Performance (§ 7)

Carte complete : zone 67, **12 min 24 s, pic 4,1 Go** (4 126 Mo) ; zone 76, 16 min 39 s, 4,5 Go ; cible de pic 5 Go
tenue sur les deux. Reference IOTA2 de la zone 67 : 1 h 35, pic 10 Go (run de reference, base de test). Le rapport
de temps et de memoire face a IOTA2 est donc de l'ordre de 7,7 fois en temps et 2,4 fois en memoire sur cette
tuile-annee, sur la meme machine mais sans protocole commun (mesure, pas promesse, § 7).

### Ce qui reste ouvert

Mise a jour de la mission 157 (decision de Pascal du 2026-12-04, **`moteur = "natif"` devient le defaut**) :

1. **Juger sur l'echantillon ou sur la carte** : sans objet, la carte complete tient les seuils (99,24 % zone 67,
   99,94 % zone 76) ; signale a Pascal le 2026-12-04.
2. **Licence du gap-filling d'OTB** : **levee le 2026-12-04**. Le module `temporalgapfilling` de Jordi Inglada (module
   distant d'OTB) est sous **AGPL-3.0** : fichier `LICENSE` du depot
   `https://gitlab.orfeo-toolbox.org/jinglada/temporalgapfilling` (commit d8acc00, 2026-02-20 : « This is free software
   under the GNU Affero General Public License v3.0 ») et cookbook OTB (Remote Modules) ; un depot Zenodo de 2016
   (record 45572) annoncait la GPL-2.0, version anterieure. Le natif (`R/reconfort_natif_gapfilling.R` et son noyau
   Rust) reecrit l'interpolation **lineaire** d'apres le comportement documente de `ImageTimeSeriesGapFilling`, sans
   copie de code : aucun identifiant repris de `otbTemporalGapFilling.h` (`LinearGapFillingFunctor`,
   `find_valid_bounds`...), pas de spline ni de dependance a GSL ; le crate Rust ne depend que d'`extendr-api`. Le droit
   d'auteur porte sur le code, pas sur l'algorithme ; meme dans le pire cas (oeuvre derivee), l'AGPL-3.0 est compatible
   avec la GPL-3 de nemeton. Aucun brevet signale (pas de recherche dediee). Verification : orchestrateur et agent
   `acquereur` de nemetonplateforme ; decision de lever la reserve deleguee par Pascal (« fais ce qu'il y a de plus
   juste »).
3. **Modeles `v3_early_may`, `v3_chestnut`, `v3_pine`** : hors perimetre, non mesures (inchange).
4. **Bande de bord de 3 pixels** (etape 2) et **emprise au bord d'une orbite** (etape 5) : ecarts connus, non traites (inchange).
5. **Variante `natif_sans_int16`** : la variante int16 part en **mission 158** ; le defaut mesure reste inchange.
   **Date du 2024-08-29** (etape 2) : cause non etablie (inchange).
6. **Phase B** : **decidee par Pascal le 2026-12-04**, natif par defaut, `iota2` disponible sans avertissement ; la
   phase A est sautee. **Repli Sen2Cor** (`R/reconfort_pipeline.R`, voie `acquisition = "sen2cor"` et repli de voie) :
   inchange, reste indicatif (non cale sur MAJA) ; le natif ne s'y applique pas et ne le modifie pas.

## Mission 158 — l'int16 de la serie interpolee (2026-12-04)

**Verdict : rien a changer dans le code.** La question « le natif tronque a tort en int16 avant
l'interpolation ? » repose sur une lecture inexacte de la variante `natif_sans_int16`, et le defaut
du natif est deja la chaine fidele a IOTA2. Preuves (lecture seule, sans copie ; IOTA2 est AGPL) :

1. **Les bandes reechantillonnees sont bien ecrites en int16 avant l'interpolation, par defaut.**
   `iota2/sensors/sentinel2.py:376-379` : `Superimpose` par bande (`inr`, `inm`, `ram`, pas de `pixType`) ;
   `:382` et `:395-403` : si `write_dates_stack`, `ConcatenateImages` avec `"pixType": "int16"` ecrit la
   pile de la date ; `:414` rend ce fichier. Defaut du drapeau : `True`
   (`iota2/configuration_files/sections/sensors_sections.py:77-78`, `:148-149`, `:200-201`).
   `get_time_series` (`sentinel2.py:720-728`) relit alors ces piles. Les bandes int16 du natif
   (`R/reconfort_natif_bandes.R`, troncature vers 0) sont donc fideles, et la mesure de l'etape 2
   (zone 67 : 99,993 a 100 % hors bord, sauf le 2024-08-29, ecarts jusqu'a 5 530, cause non etablie ; zone 76 :
   99,998 a 100 %) le confirme.
2. **L'interpolation ne convertit pas, et son resultat n'est pas converti avant les caracteristiques.**
   `sentinel2.py:895-907` : `ImageTimeSeriesGapFilling` (`it = linear`) avec `"pixType": "int16"` ;
   `write_outputs` vaut `False` par defaut (`iota2/configuration_files/sections/other_sections.py:265-266`),
   donc la serie interpolee reste en memoire (`sentinel2.py:865-866`, `:965`) et les indices sont calcules en
   flottant sur la sortie non arrondie.
3. **Ce que mesure la variante `natif_sans_int16`** : dans `mesures/etape3_gapfilling.R:80-83` et `:148-150`,
   le 3e element est la **conversion appliquee a la sortie du gap-filling** (`conv`), pas aux bandes ;
   `natif_sans_int16` passe les memes bandes int16 (`b_nat`) et ne tronque pas la sortie interpolee.
   Les variantes `iota2_entrees_aucune` et `natif_sans_int16` donnent le meme resultat sur chaque zone : **zone 76 : 100 %, votes 0,0007 ; zone 67 : 99,2 %, votes 1,87**
   (`mesures/etape3_zone76.tsv`, `etape3_zone67.tsv`).
4. **Le defaut du code est deja `"aucune"`** : `R/reconfort_natif_gapfilling.R:19`, `:90`, `:123`, et la carte
   complete appelle `.reconfort_natif_caracteristiques(obs, valide, dates, dates_grille)` sans conversion
   (`R/reconfort_natif_carte.R:196`). Les 99,24 % / 99,94 % de la carte complete sont donc deja ceux de la
   variante « sans arrondi ». `natif_complet` (trunc ; renomme `natif_trunc_sortie` dans le script, les TSV gardent l'ancien nom) n'etait
   qu'une variante de mesure de l'etape 3.
5. **Lecture en flottant** : `iota2/common/raster_utils.py:1544` (`ExportImage` puis
   `GetVectorImageAsNumpyArray`, flottant par defaut), appuye par `iota2_entrees_aucune` = 100 % sur la zone 76.

**Hypothese (non verifiee), zone 76** : l'ecart 99,7 % -> 100 % de l'echantillon de l'etape 3 venait de la
conversion `"trunc"` de la sortie interpolee (99,7 % / 1,17 en tronque, 100 % / 0,0007 sans conversion).

**Question ouverte, zone 67** : la conversion n'explique pas tout l'ecart. La chaine reelle (`"aucune"`) donne
**99,2 % et des votes a 1,87** (tronque : 99,0 % / 2,71), et `iota2_entrees_aucune`, avec les entrees d'IOTA2
elles-memes, donne aussi 99,2 % / 1,87. Il reste donc un ecart propre a cette zone, present meme avec les
entrees d'IOTA2, donc en aval des bandes (gap-filling, caracteristiques ou predicteur ; lien eventuel avec les
dates de 2024, dont le 2024-08-29). Cause non etablie ; on ne conclut pas.

**Cartes completes** : inutile de les relancer. Le code de la carte n'a pas change et ses mesures (99,94 % zone 76,
99,24 % zone 67) portent deja sur la chaine reelle.
