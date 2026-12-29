# DISFOR (JR-DIGITAL/DISFOR, CC BY 4.0) : dépérissements à scolytes (231) contre
# forêts intactes (110) des tuiles 33UVS et 32UNC, au plus 60 points de chaque.
# Essence non donnée. Usage : Rscript disfor.R <dossier de labels et samples>
# (pixel_data.parquet : dans le cache). Après `etude.R analyser` (poids.csv).
suppressPackageStartupMessages({library(arrow); pkgload::load_all(".", quiet = TRUE)})
source("data-raw/etude_poids_icd/calculs.R")
dos <- commandArgs(TRUE)[1]
lab <- as.data.frame(read_parquet(file.path(dos, "labels.parquet")))
ech <- as.data.frame(read_parquet(file.path(dos, "samples.parquet"),
                                  col_select = c("sample_id", "s2_tile", "cluster_id")))
x <- merge(lab, ech)
x <- x[x$s2_tile %in% c("33UVS", "32UNC") & x$label %in% c(110, 231), ]
x <- x[order(x$sample_id, x$start), ]
set.seed(375)
tirer <- function(code, n = 30L) unlist(lapply(c("33UVS", "32UNC"), function(t) {
  id <- unique(x$sample_id[x$label == code & x$s2_tile == t]); id[sample.int(length(id), min(n, length(id)))]
}))
mal <- x[x$sample_id %in% tirer(231) & x$label == 231, ]; mal <- mal[!duplicated(mal$sample_id), ]
sain <- x[x$sample_id %in% setdiff(tirer(110), mal$sample_id) & x$label == 110, ]
pix <- as.data.frame(read_parquet(file.path(path.expand("~/.cache/nemetonplateforme/m375/disfor"),
                                            "pixel_data.parquet")))
pix <- pix[pix$sample_id %in% c(mal$sample_id, sain$sample_id) &
             !pix$SCL %in% c(.ICD_SCL_MASQUE, NA), ]
bandes <- c("B03", "B04", "B05", "B06", "B07", "B08", "B8A", "B11", "B12")
m <- as.matrix(pix[, bandes]); m[m == 0] <- NA
ind <- as.matrix(icd_indices(as.data.frame(m / 10000)))
ANNEES <- 2016:2024; an <- as.integer(format(pix$timestamps, "%Y")); mo <- as.integer(format(pix$timestamps, "%m"))
ids <- c(mal$sample_id, setdiff(sain$sample_id, mal$sample_id))
# données retirées : à partir du label qui suit le 231 (ou le dernier 110)
fin <- c(mal$start_next_label, tapply(sain$start_next_label, factor(sain$sample_id, ids[-seq_len(nrow(mal))]), max))
fin <- as.Date(as.POSIXct(as.numeric(fin), origin = "1970-01-01", tz = "UTC"))
garder <- is.na(fin[match(pix$sample_id, ids)]) | pix$timestamps < fin[match(pix$sample_id, ids)]
Z <- lapply(setNames(.ICD_INDICES, .ICD_INDICES), function(ix) {
  s <- simplify2array(lapply(6:10, function(mm) {
    k <- garder & mo == mm
    X <- tapply(ind[k, ix], list(factor(pix$sample_id[k], ids), factor(an[k], ANNEES)),
                stats::median, na.rm = TRUE)
    .icd_z(unclass(X), ANNEES, .ICD_PLANCHERS[[ix]])
  }))
  apply(s, c(1, 2), stats::median, na.rm = TRUE) * .ICD_SIGNES[[ix]]
})
poids <- utils::read.csv("data-raw/etude_poids_icd/poids.csv")
res <- do.call(rbind, lapply(c(pendant = 0, un_an_avant = 1), function(lag) {
  paires <- do.call(rbind, lapply(seq_len(nrow(mal)), function(i) {
    a <- as.integer(format(mal$start[i], "%Y")) - lag
    intact <- unique(sain$sample_id[sain$s2_tile == mal$s2_tile[i] &
      sain$start <= as.POSIXct(paste0(a, "-06-01"), tz = "UTC") &
      sain$end >= as.POSIXct(paste0(a, "-10-31"), tz = "UTC")])
    if (!length(intact) || !a %in% ANNEES) return(NULL)
    data.frame(cas = mal$sample_id[i], temoin = intact, a = a, groupe = paste(mal$s2_tile[i], mal$cluster_id[i]))
  }))
  lire <- function(id) sapply(Z, function(z) z[cbind(match(id, ids), match(paires$a, ANNEES))])
  Xc <- lire(paires$cas); Xt <- lire(paires$temoin)
  ok <- complete.cases(Xc) & complete.cases(Xt)
  if (!any(ok)) return(NULL)
  Xc <- Xc[ok, , drop = FALSE]; Xt <- Xt[ok, , drop = FALSE]; paires <- paires[ok, ]
  do.call(rbind, lapply(c("note", "egaux", "cales"), function(w) {
    w_ <- setNames(poids[[w]], poids$indice)
    set.seed(375)
    ic <- ic_par_coupes(paires$groupe, function(i, g)
      part_bien_classee(Xc[i, , drop = FALSE], Xt[i, , drop = FALSE], g, w_))
    data.frame(quand = if (lag) "un_an_avant" else "pendant", poids = w,
               part = part_bien_classee(Xc, Xt, paires$groupe, w_), ic_bas = ic[1], ic_haut = ic[2],
               groupes = length(unique(paires$groupe)), malades = length(unique(paires$cas)),
               intacts = length(unique(paires$temoin)))
  }))
}))
print(res, row.names = FALSE)
utils::write.csv(res, "data-raw/etude_poids_icd/disfor.csv", row.names = FALSE)
