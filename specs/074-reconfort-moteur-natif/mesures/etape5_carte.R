# Mesure etape 5 (mission 144) : carte native d'une tuile et criteres du par. 6.
#
# Usage :
#   Rscript etape5_carte.R <scenes> <final_iota2> <modele> <masque_oso> <sortie_dir> [fenetre] [annee]
#     <scenes>       dossier des scenes MAJA (un seul : `<ref>/s2_download/extracted`)
#     <final_iota2>  `final/` d'IOTA2 (`<ref>/results/iota2_results_classif_labels-z76-S2_2026/final`)
#     <modele>       model_1_seed_0.txt du v3
#     <masque_oso>   `<ref>/masks/mask_oso_deciduous_compress.tif` (525 032 cellules sur la grille native, dont 520 591 classees par IOTA2)
#     <sortie_dir>   dossier de sortie (carte native + `etape5.tsv`), cree s'il manque
#     [fenetre]      optionnel `ligne0,nlignes,col0,ncols` (en cellules) : petite fenetre de controle
#                    (chaine vide pour toute l'image si on donne l'annee)
#     [annee]        annee de la grille de dates du modele (defaut 2026 ; 2025 pour Marsannay, zone 67)
#
# Zone 67 (Marsannay, 2025, mission 145) : meme commande, avec la reference suivante, "" pour
# toute l'image et l'annee en 7e argument :
#   R=~/.cache/nemetonplateforme/reference-reconfort/zone67-marsannay-2025-run20261204T144736
#   /usr/bin/time -v Rscript specs/074-reconfort-moteur-natif/mesures/etape5_carte.R \
#     $R/s2_download/extracted \
#     $R/results/iota2_results_classif_labels-z67-S2_2025/final \
#     $R/models/v3/model_1_seed_0.txt $R/masks/mask_oso_deciduous_compress.tif <sortie_dir> "" 2025
#
# Commande exacte de la mesure complete (zone 76), a lancer par l'orchestrateur sous controle
# de charge ; /usr/bin/time -v reste la reference du pic memoire :
#   R=~/.cache/nemetonplateforme/reference-reconfort/zone76-2026-run20261202T184943
#   /usr/bin/time -v Rscript specs/074-reconfort-moteur-natif/mesures/etape5_carte.R \
#     $R/s2_download/extracted \
#     $R/results/iota2_results_classif_labels-z76-S2_2026/final \
#     <model_1_seed_0.txt v3> $R/masks/mask_oso_deciduous_compress.tif <sortie_dir>
#
# Choix : les scenes sont celles du pipeline (`.reconfort_natif_scenes()`, toutes les dates,
# dedoublonnees, sans borne) ; les votes sont lus dans `ProbabilityMap_seed_0.tif` (brut,
# comme a l'etape 3) car `Final_Proba_map_masked2026.tif` declare NoData = 0 et lit NA les
# pixels sans vote ; dans les deux cartes, NA est ramene a 0. Lecture seule sur la reference.
# Les donnees de reference ne sont pas versionnees. Mesure, pas promesse (spec 074 7).
a <- commandArgs(TRUE)
if (length(a) < 5L) stop("usage : voir l'en-tete du script")
suppressMessages(devtools::load_all(quiet = TRUE))
dir.create(a[[5]], recursive = TRUE, showWarnings = FALSE)
modele <- reconfort_sharkrf_lire(a[[3]], cache_dir = tempdir())
scenes <- .reconfort_natif_scenes(a[[1]])
grille <- terra::rast(.reconfort_natif_fichier_bande(scenes$dossier[[1]], "B2"))
annee <- if (length(a) >= 7L && nzchar(a[[7]])) as.integer(a[[7]]) else 2026L
grille_complete <- grille   # l'erosion de l'empreinte (IOTA2, 4 pixels) se fait sur la grille entiere
if (length(a) >= 6L && nzchar(a[[6]])) {
  w <- as.integer(strsplit(a[[6]], ",")[[1]])  # ligne0, nlignes, col0, ncols
  rx <- terra::res(grille)[1]; ry <- terra::res(grille)[2]; e <- terra::ext(grille)
  grille <- terra::crop(grille, terra::ext(
    e[1] + (w[3] - 1) * rx, e[1] + (w[3] - 1 + w[4]) * rx,
    e[4] - (w[1] - 1 + w[2]) * ry, e[4] - (w[1] - 1) * ry))
}
sortie <- file.path(a[[5]], "final")
# Carte BRUTE (masque_path = NULL) comme IOTA2 : toute l'image dans l'empreinte (mission 148).
t <- system.time(r <- .reconfort_carte_natif(scenes, modele, grille, NULL, annee, "v3",
                                             sortie, empreinte = grille_complete,
                                             quiet = TRUE))[["elapsed"]]
# Pic memoire du processus (VmHWM), en Mo.
hwm <- grep("^VmHWM", readLines("/proc/self/status"), value = TRUE)
pic_mo <- as.numeric(gsub("[^0-9]", "", hwm)) / 1024

# Comparaison aux sorties d'IOTA2 sur tous les pixels du masque OSO.
ref <- function(f) terra::crop(terra::rast(file.path(a[[2]], f)), terra::ext(grille))
cl_n <- terra::values(terra::rast(r$classif), mat = FALSE)
cl_i <- terra::values(ref("Classif_Seed_0.tif"), mat = FALSE)
pr_n <- terra::values(terra::rast(r$probability))
pr_i <- terra::values(ref("ProbabilityMap_seed_0.tif"))
cl_n[is.na(cl_n)] <- 0; cl_i[is.na(cl_i)] <- 0; pr_n[is.na(pr_n)] <- 0; pr_i[is.na(pr_i)] <- 0
oso <- terra::values(terra::project(terra::rast(a[[4]]), terra::rast(grille), method = "near"),
                     mat = FALSE)
oso <- !is.na(oso) & oso != 0
n <- sum(oso)
# Pixels du masque vides (0) d'un cote seulement : classes par le natif et non par IOTA2, ou
# l'inverse. Ils comptent comme differents dans `classe_identique_pct`.
vide_un_cote <- sum(oso & ((cl_n == 0) != (cl_i == 0)))
res <- c(pixels_masque = n, scenes = nrow(scenes), vide_un_cote_seulement = vide_un_cote,
         classe_identique_pct = 100 * mean(cl_n[oso] == cl_i[oso]),
         ecart_votes_moyen = mean(abs(pr_n[oso, ] - pr_i[oso, ])),
         # Toute l'image (carte brute des deux cotes), pas seulement le masque OSO.
         image_pixels = length(cl_n),
         image_vide_un_cote_seulement = sum((cl_n == 0) != (cl_i == 0)),
         image_classe_identique_pct = 100 * mean(cl_n == cl_i),
         image_ecart_votes_moyen = mean(abs(pr_n - pr_i)),
         temps_s = t, pic_rss_mo = pic_mo)
for (k in 1:3) {
  res[sprintf("part_classe%d_native_pct", k)] <- 100 * mean(cl_n[oso] == k)
  res[sprintf("part_classe%d_iota2_pct", k)] <- 100 * mean(cl_i[oso] == k)
  res[sprintf("ecart_classe%d_points", k)] <- res[sprintf("part_classe%d_native_pct", k)] -
    res[sprintf("part_classe%d_iota2_pct", k)]
}
# Masque binaire par date : mesure a l'etape 1 (263 masques), inchangee ici.
write.table(data.frame(mesure = names(res), valeur = unname(res)),
            file.path(a[[5]], "etape5.tsv"), sep = "\t", quote = FALSE, row.names = FALSE)
print(res)
