# Spec 075, etape 2 : masque de geometrie (rio.clip) natif contre rioxarray, 300 cas (polygones, dont tournes).
# usage (depuis la racine du depot) :
#   ~/.virtualenvs/nemeton-fordead/bin/python -I specs/075-fordead-moteur-natif/mesures/etape2_masque_geometrie.py /tmp/m152_cas.json
#   Rscript specs/075-fordead-moteur-natif/mesures/etape2_masque_geometrie.R /tmp/m152_cas.json
suppressMessages(pkgload::load_all(".", quiet = TRUE))
cas <- jsonlite::read_json(commandArgs(TRUE)[1])
ko <- 0L; cellules <- 0; na_rio <- 0; hors <- 0L; erreurs <- 0L
for (i in seq_along(cas)) {
  c <- cas[[i]]
  if (!is.null(c$err)) { erreurs <- erreurs + 1L; next }
  b <- unlist(c$bornes); names(b) <- c("xmin", "ymin", "xmax", "ymax")
  g <- .fordead_natif_grille_zone(b, 10, geometrie = sf::st_as_sfc(c$wkt, crs = 32631), crs = "EPSG:32631")
  nan <- do.call(rbind, lapply(c$nan, function(l) unlist(l))) == 1
  ok <- isTRUE(all.equal(c(g$x0, g$y0, g$nx, g$ny), c(c$x0, c$y0, c$nx, c$ny))) && identical(dim(nan), dim(g$masque))
  d <- if (ok) sum(nan != !g$masque) else NA
  if (!ok || d > 0) ko <- ko + 1L
  if (ok) { cellules <- cellules + length(nan); na_rio <- na_rio + sum(nan); hors <- hors + d }
}
cat(sprintf("cas: %d  erreurs rioxarray: %d  differents: %d  cellules: %.0f  NaN rioxarray: %.0f  cellules differentes: %d\n",
            length(cas), erreurs, ko, cellules, na_rio, hors))
