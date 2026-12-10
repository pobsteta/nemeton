# Cache durable des scenes Sentinel-2 decoupees sur l'AOI (mission 110).
#
# Les voies `fenetre` et `archive` ecrivent les scenes decoupees dans
# `<workdir>/s2_download/extracted/<tuile>/`, que `run_reconfort_dieback(
# keep_workdir = FALSE)` supprime en fin de run : le lancement suivant
# retelechargeait et redecoupait tout. Ce cache vit HORS du dossier de travail,
# sous `<racine reconfort_<source>>/reconfort/s2_scenes/` :
#
#   <cache>/<tuile>/<cle>/<item>/<scene>/...   scenes decoupees (jamais une tuile)
#   <cache>/<tuile>/<cle>/<item>/MANIFEST.tsv  fichier, taille, md5 (ecrit en dernier)
#
# `<cle>` = empreinte de la geometrie de l'AOI (dans le CRS cible) + fenetre +
# CRS : une autre AOI, un autre tampon ou un autre CRS ne relit jamais ce cache.
# Une entree sans manifeste, ou dont un fichier manque, a une autre taille ou un
# autre md5, est refaite. Rien n'est supprime hors des entrees invalides.

# Version du format du cache : a incrementer des que la decoupe change
# (resampling, options gdalwarp, fichiers gardes) ; une autre version = une
# autre cle, donc les anciennes entrees ne sont plus relues.
.RECONFORT_SCENES_FORMAT <- 1L

# Cle de cache : version du format + geometrie de l'AOI + fenetre + CRS.
.reconfort_scenes_cle <- function(aoi, win, target_crs) {
  g <- sf::st_union(sf::st_transform(sf::st_geometry(aoi), target_crs))
  substr(rlang::hash(list(
    .RECONFORT_SCENES_FORMAT,
    unname(as.character(sf::st_as_binary(g, EWKB = FALSE))),
    .reconfort_window_key(win, target_crs))), 1L, 16L)
}

.reconfort_scenes_entree <- function(cache, tile, cle, safe) {
  file.path(cache, tile, cle, safe)
}

.reconfort_scenes_fichiers <- function(dir) {
  f <- list.files(dir, recursive = TRUE, all.files = TRUE, no.. = TRUE)
  sort(f[f != "MANIFEST.tsv"])
}

# Entree complete et intacte ? (manifeste present, fichiers = manifeste.)
.reconfort_scenes_valide <- function(entree) {
  man <- file.path(entree, "MANIFEST.tsv")
  if (!file.exists(man)) return(FALSE)
  m <- tryCatch(utils::read.delim(man, stringsAsFactors = FALSE,
                                  colClasses = "character"),
                error = function(e) NULL)
  if (is.null(m) || !nrow(m) || !all(c("fichier", "taille", "md5") %in% names(m)))
    return(FALSE)
  p <- file.path(entree, m$fichier)
  if (!all(file.exists(p))) return(FALSE)
  if (!identical(.reconfort_scenes_fichiers(entree), sort(m$fichier)))
    return(FALSE)
  if (!identical(as.character(file.size(p)), m$taille)) return(FALSE)
  identical(unname(as.character(tools::md5sum(p))), m$md5)
}

# Range des scenes decoupees (dossiers `scene_dirs`) dans le cache. Ecriture
# dans un dossier temporaire puis promotion atomique ; le manifeste est ecrit
# avant la promotion. Un echec n'est jamais fatal (le cache est un confort).
.reconfort_scenes_ranger <- function(entree, scene_dirs) {
  tmp <- paste0(entree, ".tmp")
  ok <- tryCatch({
    unlink(tmp, recursive = TRUE, force = TRUE)
    dir.create(tmp, recursive = TRUE)
    for (sd in scene_dirs) {
      if (!isTRUE(file.copy(sd, tmp, recursive = TRUE)))
        stop("copie impossible")
    }
    f <- .reconfort_scenes_fichiers(tmp)
    p <- file.path(tmp, f)
    utils::write.table(
      data.frame(fichier = f, taille = as.character(file.size(p)),
                 md5 = unname(as.character(tools::md5sum(p)))),
      file.path(tmp, "MANIFEST.tsv"), sep = "\t", quote = FALSE,
      row.names = FALSE)
    .atomic_promote(tmp, entree)
    TRUE
  }, error = function(e) FALSE)
  if (!ok) unlink(tmp, recursive = TRUE, force = TRUE)
  invisible(ok)
}

# Remet les scenes du cache dans `out_dir` (copie dans un dossier de
# preparation, puis promotion scene par scene : jamais de scene a moitie
# ecrite dans extracted/). Renvoie TRUE si tout est en place.
.reconfort_scenes_restituer <- function(entree, out_dir) {
  scenes <- list.dirs(entree, recursive = FALSE, full.names = TRUE)
  if (!length(scenes)) return(FALSE)
  staging <- paste0(entree, ".out")
  on.exit(unlink(staging, recursive = TRUE, force = TRUE), add = TRUE)
  tryCatch({
    unlink(staging, recursive = TRUE, force = TRUE)
    dir.create(staging, recursive = TRUE)
    for (sc in scenes) {
      if (!isTRUE(file.copy(sc, staging, recursive = TRUE))) stop("copie")
    }
    for (sc in scenes) {
      .atomic_promote(file.path(staging, basename(sc)),
                      file.path(out_dir, basename(sc)))
    }
    TRUE
  }, error = function(e) FALSE)
}
