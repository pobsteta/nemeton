# Spec 075, etape 6 : run_fordead_dieback() moteur "python" puis "natif" sur la zone du Jura (niveau iv),
# base de TEST seulement, meme cache S2, chaque run dans un cgroup plafonne (run_memory_capped()).
#
# Usage (depuis la racine du depot ; NEMETON_DB_URL_TEST obligatoire, jamais la prod) :
#   Rscript specs/075-fordead-moteur-natif/mesures/etape6_run_nemeton.R [SORTIE_DIR] [DEBUT_SUIVI] [FIN_SUIVI] [MEMOIRE]
# Defauts : SORTIE_DIR = ~/.cache/nemeton/etape6_jura ; apprentissage 2017-01-01 -> 2018-12-31 ;
# suivi 2019-01-01 -> 2019-12-31 ; MEMOIRE = "12G".
# Variables : NEMETON_ETAPE6_CENTRE_LON/LAT (6.08/46.55), NEMETON_ETAPE6_LARGEUR_PX (686, pixels de 10 m ;
#   mettre 20 pour un essai de fumee), NEMETON_ETAPE6_APPRENTISSAGE_FIN (2018-12-31).
# Reprise : le cache S2 (SORTIE_DIR/cache_s2) est partage et conserve : un second lancement ne
#   retelecharge rien. Les deux zones (une par moteur, pour que `replace` d'un run n'efface pas les alertes
#   de l'autre) sont reutilisees par leur nom. Le code teste est celui du depot (installe dans une
#   bibliotheque temporaire : l'enfant plafonne charge le paquet installe, pas load_all()).
# Pic memoire : echantillonne chaque seconde (somme des VmRSS des processus de l'enfant), donc un
#   minorant du pic reel ; le verdict OOM reste celui de journalctl.
# Sorties : SORTIE_DIR/etape6_comparaison.tsv, etape6_alertes.tsv, etape6_resume.txt ; rien dans une reference.
args <- commandArgs(TRUE)
arg <- function(i, def) if (length(args) >= i && nzchar(args[i])) args[i] else def
sortie  <- path.expand(arg(1, "~/.cache/nemeton/etape6_jura"))
suivi_d <- arg(2, "2019-01-01")
suivi_f <- arg(3, "2019-12-31")
memoire <- arg(4, "12G")
appr_f  <- Sys.getenv("NEMETON_ETAPE6_APPRENTISSAGE_FIN", "2018-12-31")
lon <- as.numeric(Sys.getenv("NEMETON_ETAPE6_CENTRE_LON", "6.08"))
lat <- as.numeric(Sys.getenv("NEMETON_ETAPE6_CENTRE_LAT", "46.55"))
larg_px <- as.integer(Sys.getenv("NEMETON_ETAPE6_LARGEUR_PX", "686"))

# --- garde-fous base : test seulement -------------------------------------------------------
url_test <- Sys.getenv("NEMETON_DB_URL_TEST", "")
url_prod <- Sys.getenv("NEMETON_DB_URL", "")
if (!nzchar(url_test)) stop("NEMETON_DB_URL_TEST non defini : refus (base de test seulement).")
if (nzchar(url_prod) && identical(url_test, url_prod))
  stop("NEMETON_DB_URL_TEST == NEMETON_DB_URL : refus d'ecrire dans la base de production.")
for (r in c("reference-fordead")) if (grepl(r, sortie, fixed = TRUE))
  stop("SORTIE_DIR ne doit pas etre dans un dossier de reference.")
dir.create(sortie, recursive = TRUE, showWarnings = FALSE)

suppressMessages(pkgload::load_all(".", quiet = TRUE))
con <- db_connect(url_test)
on.exit(try(db_disconnect(con), silent = TRUE), add = TRUE)
tables <- DBI::dbListTables(con)
if (length(intersect(c("projects", "users", "parcels"), tables)) &&
    !identical(toupper(Sys.getenv("NEMETON_DB_URL_TEST_ALLOW_DESTRUCTIVE")), "TRUE"))
  stop("La base pointee porte des tables applicatives : ce n'est pas une base de test jetable.")
if (!"monitoring_zone" %in% tables) db_migrate(con)

# --- code teste installe dans une bibliotheque temporaire --------------------------------------
lib <- file.path(sortie, "lib_r")
dir.create(lib, showWarnings = FALSE)
st <- system2(file.path(R.home("bin"), "R"), c("CMD", "INSTALL", "--no-docs", "--no-test-load",
                                               "--library", shQuote(lib), shQuote(normalizePath("."))),
              stdout = FALSE, stderr = FALSE)
if (st != 0) stop("Installation du depot dans la bibliotheque temporaire echouee.")
.libPaths(c(lib, .libPaths()))

# --- zone : boite de la reference (larg_px pixels de 10 m centres sur lon/lat) -------------------
pt <- sf::st_transform(sf::st_sfc(sf::st_point(c(lon, lat)), crs = 4326), 32631)
xy <- sf::st_coordinates(pt)[1, ]; h <- larg_px * 10 / 2
poly <- sf::st_as_sfc(sf::st_bbox(c(xmin = xy[[1]] - h, ymin = xy[[2]] - h, xmax = xy[[1]] + h,
                                    ymax = xy[[2]] + h), crs = sf::st_crs(32631)))
zone_de <- function(moteur) {
  nom <- sprintf("etape6_jura_%s_%dpx", moteur, larg_px)
  d <- DBI::dbGetQuery(con, "SELECT id FROM monitoring_zone WHERE name = $1", list(nom))
  if (nrow(d)) as.integer(d$id[1]) else create_monitoring_zone(con, nom, sf::st_sf(geometry = poly))
}

cache_s2 <- file.path(sortie, "cache_s2")
dir.create(cache_s2, showWarnings = FALSE)

# --- echantillonneur de pic : somme des VmRSS des processus dont la ligne de commande porte le marqueur ---
echantillonneur <- function(marqueur, fichier) {
  sh <- sprintf(paste0("m=0; while true; do s=0; for p in $(pgrep -f %s); do ",
                       "r=$(awk '/VmRSS/{print $2}' /proc/$p/status 2>/dev/null); s=$((s+${r:-0})); done; ",
                       "[ $s -gt $m ] && m=$s && echo $m > %s; sleep 1; done"),
                shQuote(marqueur), shQuote(fichier))
  processx::process$new("bash", c("-c", sh), supervise = TRUE)
}

lancer <- function(moteur) {
  zid <- zone_de(moteur)
  work <- file.path(sortie, moteur); unlink(work, recursive = TRUE); dir.create(work)
  pic_f <- file.path(work, "pic_ko.txt")
  sampler <- echantillonneur("capped_run_fordead_dieback_", pic_f)
  on.exit(sampler$kill(), add = TRUE)
  t0 <- Sys.time()
  res <- run_memory_capped(
    "run_fordead_dieback",
    args = list(zone_id = zid, cache_dir = cache_s2,
                dates_training = c("2017-01-01", appr_f), dates_monitoring = c(suivi_d, suivi_f),
                output_dir = file.path(work, "out"), mask_cache_dir = file.path(work, "masques"),
                keep_output = TRUE, replace = TRUE, verbose = FALSE, moteur = moteur),
    db_url = url_test, memory_max = memoire, log_path = file.path(work, "enfant.log"))
  duree <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  pic <- if (file.exists(pic_f)) as.numeric(readLines(pic_f, n = 1)) / 1024^2 else NA_real_ # Go
  list(moteur = moteur, zone_id = zid, res = res, duree = duree, pic_go = pic, work = work)
}

cat("== run python ==\n"); rp <- lancer("python")
cat("== run natif (meme cache S2) ==\n"); rn <- lancer("natif")
for (r in list(rp, rn)) if (!identical(r$res$status, "success"))
  stop(sprintf("run %s : statut %s (%s)", r$moteur, r$res$status, r$res$message))

# --- comparaison : classes 0-4, date de premier deperissement, alertes, run_meta -------------------
trouver <- function(r, motif) sort(list.files(file.path(r$work, "masques"), motif, recursive = TRUE,
                                              full.names = TRUE), decreasing = TRUE)[1]
mp <- terra::rast(trouver(rp, "^dieback_mask_.*\\.tif$")); mn <- terra::rast(trouver(rn, "^dieback_mask_.*\\.tif$"))
fp <- terra::rast(trouver(rp, "^first_anomaly\\.tif$")); fn <- terra::rast(trouver(rn, "^first_anomaly\\.tif$"))
stopifnot(terra::compareGeom(mp, mn, stopOnError = FALSE), terra::compareGeom(fp, fn, stopOnError = FALSE))
differe <- function(x, y) sum(xor(is.na(x), is.na(y)) | (!is.na(x) & !is.na(y) & x != y))
vmp <- as.vector(terra::values(mp)); vmn <- as.vector(terra::values(mn))
vfp <- as.vector(terra::values(fp)); vfn <- as.vector(terra::values(fn))

lire_alertes <- function(zid) DBI::dbGetQuery(con, paste(
  "SELECT trigger_date, geom_wkt, n_pixels, area_m2, confidence_class, stress_index, value_before, value_after, delta",
  "FROM alert WHERE zone_id = $1 AND alert_type = 'fordead_dieback' ORDER BY trigger_date, geom_wkt, n_pixels"),
  list(zid))
ap <- lire_alertes(rp$zone_id); an <- lire_alertes(rn$zone_id)
alertes_identiques <- nrow(ap) == nrow(an) && isTRUE(all.equal(ap, an, tolerance = 1e-5, check.attributes = FALSE))

meta <- function(r) jsonlite::read_json(trouver(r, "^run_meta\\.json$"))
mep <- meta(rp); men <- meta(rn)
cles <- setdiff(intersect(names(mep), names(men)), c("run_id", "zone_id", "fordead_version"))
meta_diff <- cles[!vapply(cles, function(k) identical(mep[[k]], men[[k]]), logical(1))]

tab <- data.frame(
  controle = c("pixels", "classes 0-4 differentes", "dates de premier deperissement differentes",
               "alertes python (nb)", "alertes natif (nb)", "alertes identiques (tol 1e-5)",
               "run_meta : cles communes differentes", "duree python (s)", "duree natif (s)",
               "pic python (Go, echantillonne)", "pic natif (Go, echantillonne)"),
  valeur = c(length(vmp), differe(vmp, vmn), differe(vfp, vfn), nrow(ap), nrow(an), alertes_identiques,
             paste(meta_diff, collapse = ","), round(rp$duree, 1), round(rn$duree, 1),
             round(rp$pic_go, 2), round(rn$pic_go, 2)))
utils::write.table(tab, file.path(sortie, "etape6_comparaison.tsv"), sep = "\t", quote = FALSE, row.names = FALSE)
avec_moteur <- function(m, a) if (nrow(a)) cbind(moteur = m, a) else NULL # 0 alerte : rien a ecrire
utils::write.table(rbind(avec_moteur("python", ap), avec_moteur("natif", an)),
                   file.path(sortie, "etape6_alertes.tsv"), sep = "\t", quote = FALSE, row.names = FALSE)
print(tab, row.names = FALSE)
cat("Sorties dans", sortie, "\n")
