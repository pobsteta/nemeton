# BD Forêt V3 (version de test de l'IGN) des départements de contrôle, et tirage
# des 4 carrés (2 par département). L'adresse de téléchargement porte un
# paramètre d'accès : elle est lue à l'exécution dans le script de
# référence d'alphaearthnemeton (lecture seule), jamais écrite ni affichée.
suppressPackageStartupMessages(library(sf))
CACHE <- path.expand("~/.cache/nemetonplateforme/m375")
dep_dir <- file.path(CACHE, "v3"); dir.create(dep_dir, showWarnings = FALSE)
src <- system2("git", c("-C", path.expand("~/dev/alphaearthnemeton"), "show",
                        "origin/main:inst/scripts/reference_bdforet_v3.R"), stdout = TRUE)
i <- grep("^URL <- paste0", src); j <- i + which(grepl("\\)\\s*$", src[i:length(src)]))[1] - 1
env <- new.env(); eval(parse(text = src[i:j]), env)
options(timeout = 1800)
polys <- list()
for (d in c("038", "068")) {
  gp <- function() Sys.glob(file.path(dep_dir, sprintf("*D%s*", d), "data", "*.gpkg"))
  if (!length(gp())) {
    z <- file.path(dep_dir, sprintf("D%s.7z", d))
    ok <- tryCatch(suppressWarnings(utils::download.file(sprintf(env$URL, d, d), z, mode = "wb", quiet = TRUE)) == 0,
                   error = function(e) FALSE)
    if (!ok) stop("téléchargement BD Forêt V3 D", d, " : échec", call. = FALSE)
    cat("D", d, ":", round(file.size(z) / 1e6), "Mo\n")
    # décompression par py7zr, dans un environnement Python propre à l'étude
    py <- file.path(CACHE, "venv/bin/python")
    stopifnot(file.exists(py), system2(py, c("-I", "-m", "py7zr", "x", z, dep_dir)) == 0)
    unlink(z)
  }
  g <- st_read(gp()[1], quiet = TRUE)
  g <- st_make_valid(st_transform(g[which(g$code_essence == "62"), ], 2154))
  polys[[d]] <- st_sf(dep = d, geometry = st_geometry(g))
}
x <- do.call(rbind, polys)
st_write(x, file.path(CACHE, "epicea_v3.gpkg"), quiet = TRUE, delete_dsn = TRUE)
# carrés d'apprentissage : aucun ne doit être refait en contrôle
app <- st_read(file.path(CACHE, "carres.gpkg"), quiet = TRUE)
set.seed(375)
ctl <- do.call(rbind, lapply(names(polys), function(d) {
  p <- polys[[d]]
  cen <- st_coordinates(st_centroid(st_geometry(p)))
  a <- tapply(as.numeric(st_area(p)), paste(cen[, 1] %/% 5000, cen[, 2] %/% 5000), sum) / 1e4
  a <- head(sort(a, decreasing = TRUE), 20)
  k <- matrix(as.numeric(unlist(strsplit(names(a), " "))), ncol = 2, byrow = TRUE) * 5000
  g <- st_sfc(lapply(seq_len(nrow(k)), function(r) st_polygon(list(rbind(
    k[r, ], k[r, ] + c(5000, 0), k[r, ] + 5000, k[r, ] + c(0, 5000), k[r, ])))), crs = 2154)
  libre <- lengths(st_relate(g, app, pattern = "2********")) == 0
  s <- st_sf(dep = d, epicea_ha = as.numeric(a), geometry = g)[libre, ]
  s[sample.int(nrow(s), 2), ]
}))
st_write(ctl, file.path(CACHE, "carres_controle.gpkg"), quiet = TRUE, delete_dsn = TRUE)
print(st_drop_geometry(ctl))
