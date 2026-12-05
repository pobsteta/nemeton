# Spec 075, etape 5 : chaine native par blocs (`.fordead_natif_executer()`) sur le Jura, contre fordead.
# Mesure : duree (lecture + fit + predict + ecriture), classes 0-4 et date de premier deperissement
# contre fd_686_all. Le pic memoire se mesure de l'exterieur, une taille de bloc par processus :
#   for B in 64 256; do /usr/bin/time -v Rscript specs/075-fordead-moteur-natif/mesures/etape5_pipeline.R $B \
#     2> /tmp/natif_bloc_$B.time; grep -E "Maximum resident|Elapsed" /tmp/natif_bloc_$B.time; done
# (lancer sous `commun.sh controle_charge` si disponible ; sorties HORS de la reference.)
# usage : Rscript etape5_pipeline.R [LIGNES_PAR_BLOC] [REFERENCE] [SORTIE_NATIVE] [SORTIE.tsv]
args <- commandArgs(TRUE)
arg <- function(i, def) if (length(args) >= i) args[i] else def
bloc <- as.integer(arg(1, 128))
ref  <- arg(2, path.expand("~/.cache/nemetonplateforme/reference-fordead/jura-31TGM-686-etude-ser"))
sortie <- arg(3, file.path(tempdir(), paste0("natif_pipeline_", bloc)))
tsv  <- arg(4, sprintf("specs/075-fordead-moteur-natif/mesures/etape5_pipeline_bloc%d.tsv", bloc))
stopifnot(!startsWith(normalizePath(sortie, mustWork = FALSE), normalizePath(ref)))
suppressMessages(pkgload::load_all(".", quiet = TRUE))
dossier <- file.path(ref, "data_31TGM_1372")
scenes <- jsonlite::read_json(file.path(dossier, "scenes.json"), simplifyVector = TRUE)
scenes <- scenes[scenes$date >= "2017-01-01" & scenes$date <= "2019-12-31", ]
scenes <- scenes[order(scenes$date), ]
items <- lapply(seq_len(nrow(scenes)), function(i) {
  bandes <- stats::setNames(file.path(dossier, scenes$id[i], paste0(FORDEAD_BANDS, ".tif")), FORDEAD_BANDS)
  list(sid = scenes$id[i], dt = as.Date(scenes$date[i]), band_paths = bandes,
       boa_offset = .fordead_natif_decalage_boa(scenes$baseline[i]))
})
crs <- terra::crs(terra::rast(items[[1]]$band_paths[[1]]))
pt <- sf::st_transform(sf::st_sfc(sf::st_point(c(6.08, 46.55)), crs = 4326), crs)
xy <- sf::st_coordinates(pt)[1, ]; h <- 686 * 10 / 2
boite <- sf::st_as_sfc(sf::st_bbox(c(xmin = xy[[1]] - h, ymin = xy[[2]] - h, xmax = xy[[1]] + h,
                                     ymax = xy[[2]] + h), crs = sf::st_crs(crs)))
aoi <- sf::st_sf(geometry = sf::st_transform(sf::st_transform(boite, 4326), sf::st_crs(crs)))
unlink(sortie, recursive = TRUE)
t0 <- Sys.time()
r <- .fordead_natif_executer(items, aoi, sortie, as.Date("2018-12-31"), lignes_par_bloc = bloc)
duree <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
cat(sprintf("natif par blocs de %d lignes : %.0f s (lecture + fit + predict + ecriture, %d dates, %d x %d px)\n",
            bloc, duree, r$n_dates, r$grille$nx, r$grille$ny))
fd <- file.path(ref, "fd_686_all")
vn <- as.vector(terra::values(.fordead_2x_status_to_classes(sortie)))
vf <- as.vector(terra::values(.fordead_2x_status_to_classes(fd)))
dn <- as.vector(terra::values(.compute_first_dieback_date_natif(sortie)))
df <- as.vector(terra::values(.compute_first_dieback_date_natif(fd)))
differe <- function(x, y) sum(xor(is.na(x), is.na(y)) | (!is.na(x) & !is.na(y) & x != y))
tab <- data.frame(
  controle = c("duree totale (s)", "classes 0-4 differentes", "dates de premier deperissement differentes",
               "lignes par bloc"),
  valeur = c(round(duree, 1), differe(vn, vf), differe(dn, df), bloc),
  pixels = c(NA, length(vf), length(df), NA))
utils::write.table(tab, tsv, sep = "\t", quote = FALSE, row.names = FALSE)
print(tab, row.names = FALSE)
cat("Comparaison : fordead 234 s / 1,5 Go (write = ALL) ; 252 s / 2,8 Go (couches utiles).\n")
