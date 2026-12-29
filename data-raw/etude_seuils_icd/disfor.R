# DISFOR (JR-DIGITAL/DISFOR, CC BY 4.0) : part des placettes à scolytes (label 231) que la règle
# annuelle sapin-épicéa met en alerte à -2 et au seuil réglé. Essence non donnée par le jeu.
# Depuis la racine : Rscript data-raw/etude_seuils_icd/disfor.R <labels et samples> <pixel_data.parquet>
suppressPackageStartupMessages({library(arrow); pkgload::load_all(".", quiet = TRUE)})
source("data-raw/etude_seuils_icd/calculs.R")
a <- commandArgs(TRUE)
lab <- as.data.frame(read_parquet(file.path(a[1], "labels.parquet")))
mal <- lab[lab$label == 231, ]
mal <- mal[order(mal$sample_id, mal$start), ]; mal <- mal[!duplicated(mal$sample_id), ]
pix <- as.data.frame(read_parquet(a[2]))
pix <- pix[pix$sample_id %in% mal$sample_id & !pix$SCL %in% c(.ICD_SCL_MASQUE, NA), ]
# données retirées à partir du label qui suit le 231
fin <- as.Date(as.POSIXct(as.numeric(mal$start_next_label), origin = "1970-01-01", tz = "UTC"))
f <- fin[match(pix$sample_id, mal$sample_id)]
pix <- pix[is.na(f) | as.Date(pix$timestamps) < f, ]
bandes <- c("B03", "B04", "B05", "B06", "B07", "B08", "B8A", "B11", "B12")
m <- as.matrix(pix[, bandes]); m[m == 0] <- NA
ind <- as.matrix(icd_indices(as.data.frame(m / 10000)))
ANNEES <- 2016:2024; ids <- mal$sample_id
an <- as.integer(format(pix$timestamps, "%Y")); mo <- as.integer(format(pix$timestamps, "%m"))
w <- unlist(subset(icd_poids_defaut(), essence == "sapin_epicea")[, .ICD_INDICES])
mois <- .ICD_MOIS$sapin_epicea
I <- lapply(mois, function(mm) {
  z <- lapply(setNames(.ICD_INDICES, .ICD_INDICES), function(ix) {
    k <- mo == mm
    X <- tapply(ind[k, ix], list(factor(pix$sample_id[k], ids), factor(an[k], ANNEES)),
                stats::median, na.rm = TRUE)
    as.vector(.icd_z(unclass(X), ANNEES, .ICD_PLANCHERS[[ix]]))
  })
  matrix(.icd_icd(z, w), length(ids))
})
annee <- as.integer(format(mal$start, "%Y"))
ech <- as.data.frame(read_parquet(file.path(a[1], "samples.parquet")))
ech <- ech[match(ids, ech$sample_id), ]
# cluster_id vaut pour tout le jeu : un groupe à cheval sur deux tuiles n'en fait qu'un
# les placettes sans cluster_id forment un seul groupe : l'intervalle le plus large des deux
groupe <- ifelse(is.na(ech$cluster_id), "sans", paste("groupe", ech$cluster_id))
cat("placettes sans cluster_id :", sum(is.na(ech$cluster_id)), "\n")
print(table(ech$s2_tile))
res <- do.call(rbind, lapply(c(pendant = 0, un_an_avant = 1), function(lag) {
  j <- match(annee - lag, ANNEES)
  M <- sapply(I, function(x) x[cbind(seq_along(ids), j)])
  s <- c(-2, with(utils::read.csv("data-raw/etude_seuils_icd/resultats.csv"), seuil[essence == "sapin_epicea"]))
  al <- sapply(s, function(v) en_alerte(M, mois, v))
  ok <- !is.na(al[, 1])
  # les placettes d'un même groupe se ressemblent : intervalle par tirage des groupes
  g <- split(which(ok), groupe[ok])
  set.seed(377)
  b <- replicate(2000, {
    i <- unlist(g[sample.int(length(g), replace = TRUE)])
    colMeans(al[i, , drop = FALSE])
  })
  ic <- apply(b, 1, stats::quantile, c(0.025, 0.975))
  q <- if (lag) "un_an_avant" else "pendant"
  mois_note <- ifelse(as.integer(format(mal$start, "%m")) >= 9, "septembre_decembre", "janvier_aout")
  for (p in unique(mois_note)) cat(q, p, ": en alerte à", s, "=", colSums(al[ok & mois_note == p, ]),
                                   "sur", sum(ok & mois_note == p), "\n")
  data.frame(quand = q, seuil = s, placettes = sum(ok), groupes = length(g),
             detectees = colSums(al[ok, , drop = FALSE]), part = colMeans(al[ok, , drop = FALSE]),
             ic_bas = ic[1, ], ic_haut = ic[2, ])
}))
print(res, row.names = FALSE)
utils::write.csv(res, "data-raw/etude_seuils_icd/disfor.csv", row.names = FALSE)
