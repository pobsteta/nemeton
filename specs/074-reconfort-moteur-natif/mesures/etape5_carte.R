# Mesure etape 5 (mission 144) : carte native complete d'une tuile et criteres du par. 6.
# Usage (a lancer sous le controle de charge, hors tests) :
#   Rscript etape5_carte.R <ref_iota2> <modele> <masque_oso> <sortie.tsv> [px_bloc]
# <ref_iota2> = dossier de reference fige (zone 76) : contient les scenes d'entree
# (*_FRE_B4.tif ...), `final/Classif_Seed_0.tif`, `final/Final_Proba_map_masked2026.tif`
# et les `*_BINARY_MASK.tif`. Lecture seule : rien n'est ecrit dedans.
# Sous /usr/bin/time -v pour le pic memoire du processus. Les donnees de reference
# ne sont pas versionnees. Mesure, pas promesse (spec 074 7).
a <- commandArgs(TRUE)
suppressMessages(devtools::load_all(quiet = TRUE))
ref <- a[[1]]; px <- if (length(a) >= 5) as.integer(a[[5]]) else 100000L
modele <- reconfort_sharkrf_lire(a[[2]], cache_dir = tempdir())
scenes <- .reconfort_natif_scenes(ref, debut = as.Date("2025-01-01"), fin = as.Date("2026-10-29"))
grille <- .reconfort_natif_fichier_bande(scenes$dossier[[1]], "B2")
sortie <- file.path(tempdir(), "final")
t <- system.time(r <- .reconfort_carte_natif(scenes, modele, grille, a[[3]], 2026L, "v3",
                                             sortie, px_bloc = px, quiet = TRUE))[["elapsed"]]
gc_max <- sum(gc(reset = FALSE)[, 6])
# Comparaison aux sorties d'IOTA2 sur tous les pixels du masque OSO.
cl_n <- terra::values(terra::rast(r$classif), mat = FALSE)
cl_i <- terra::values(terra::rast(file.path(ref, "final", "Classif_Seed_0.tif")), mat = FALSE)
pr_n <- terra::values(terra::rast(r$probability_masked))
pr_i <- terra::values(terra::rast(file.path(ref, "final", "Final_Proba_map_masked2026.tif")))
oso <- terra::values(terra::project(terra::rast(a[[3]]), terra::rast(r$classif), method = "near"),
                     mat = FALSE) != 0 & !is.na(cl_i)
n <- sum(oso)
res <- c(pixels_masque = n,
         classe_identique_pct = 100 * mean(cl_n[oso] == cl_i[oso]),
         ecart_votes_moyen = mean(abs(pr_n[oso, ] - pr_i[oso, ])),
         temps_s = t, pic_R_Mo_gc = gc_max)
for (k in 1:3) {
  res[sprintf("part_classe%d_native_pct", k)] <- 100 * mean(cl_n[oso] == k)
  res[sprintf("part_classe%d_iota2_pct", k)] <- 100 * mean(cl_i[oso] == k)
}
# Masque binaire par date : a comparer aux `*_BINARY_MASK.tif` (mesure de l'etape 1,
# `etape1_masque.R`), inchange ici.
write.table(data.frame(mesure = names(res), valeur = unname(res)), a[[4]],
            sep = "\t", quote = FALSE, row.names = FALSE)
print(res)
