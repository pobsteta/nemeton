# Spec 075, etape 1 : ecart, par date et par bande, entre la lecture native et la pile de fordead.
# Prealable : etape1_pile_fordead.py a ecrit la pile dans /tmp/m151_pile (hors reference).
# usage (depuis la racine du depot) : Rscript specs/075-fordead-moteur-natif/mesures/etape1_lecture.R [REFERENCE] [PILE] [SORTIE.tsv]
args <- commandArgs(TRUE)
ref  <- if (length(args) >= 1) args[1] else path.expand("~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser")
pile <- if (length(args) >= 2) args[2] else "/tmp/m151_pile"
sortie <- if (length(args) >= 3) args[3] else "specs/075-fordead-moteur-natif/mesures/etape1_lecture.tsv"
suppressMessages(pkgload::load_all(".", quiet = TRUE))
meta <- jsonlite::read_json(file.path(pile, "pile.json"), simplifyVector = TRUE)
scenes <- meta$scenes
grille <- .fordead_natif_grille(meta$origin[1], meta$origin[2], meta$res, 686, 686, crs = "EPSG:32631")
res <- list()
t0 <- Sys.time()
invisible(.fordead_natif_lire_pile(file.path(ref, "data_31TGM_1372"), scenes, grille, function(s, bandes) {
  for (b in names(bandes)) {
    py <- terra::as.matrix(terra::rast(file.path(pile, paste0(s$date, "_", b, ".tif"))), wide = TRUE)
    nat <- bandes[[b]]
    both <- !is.na(py) & !is.na(nat)
    res[[length(res) + 1L]] <<- data.frame(
      date = s$date, bande = b, decalage = .fordead_natif_decalage_boa(s$baseline),
      px = length(py), na_py = sum(is.na(py)), na_diff = sum(is.na(py) != is.na(nat)),
      valeurs_diff = sum(py[both] != nat[both]),
      ecart_max = if (any(both)) max(abs(py[both] - nat[both])) else 0)
  }
  NULL
}))
tab <- do.call(rbind, res)
utils::write.table(tab, sortie, sep = "\t", quote = FALSE, row.names = FALSE)
cat("dates:", length(unique(tab$date)), " bandes x dates:", nrow(tab), "\n")
cat("pixels compares:", sum(tab$px), " NA differents:", sum(tab$na_diff),
    " valeurs differentes:", sum(tab$valeurs_diff), " ecart max:", max(tab$ecart_max), "\n")
cat("duree_s:", round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1), "\n")
