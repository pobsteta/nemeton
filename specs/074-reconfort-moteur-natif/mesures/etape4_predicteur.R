# Mesure etape 4 (mission 143) : temps du predicteur SharkRF sur 1 M de pixels
# synthetiques. Usage : Rscript etape4_predicteur.R <model_1_seed_0.txt> <rust|r> [n_pixels]
# Lance sous /usr/bin/time -v pour le pic memoire. Mesure, pas promesse (spec 074 7).
a <- commandArgs(TRUE)
suppressMessages(devtools::load_all(quiet = TRUE))
if (a[[2]] == "r") options(nemeton.rust = FALSE)
n <- if (length(a) >= 3) as.integer(a[[3]]) else 1e6L
t_lect <- system.time(m <- reconfort_sharkrf_lire(a[[1]], cache_dir = tempdir()))[["elapsed"]]
set.seed(1)
x <- matrix(stats::runif(n * 134, 0.2, 1.5), n, 134)
t_pred <- system.time(v <- reconfort_sharkrf_predire(m, x))[["elapsed"]]
cat(sprintf("voie=%s rust=%s n=%d lecture=%.1fs prediction=%.1fs somme_votes_ok=%s\n",
            a[[2]], nemeton_rust_disponible(), n, t_lect, t_pred,
            all(rowSums(v) == 1000L)))
cat("empreinte=", sum(as.numeric(v[seq(1L, n, by = 997L), 1L])), "\n")
