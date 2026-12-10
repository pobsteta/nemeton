# Fixtures partagees des tests de la lecture fenetree (missions 071, 110).


.fen_nom <- "SENTINEL2A_20230614-105805-472_L2A_T31TCN_C_V4-0"

# Fabrique une scene "archive" (dossier extrait) : FRE (10 m ou 20 m),
# ATB, masques, XML ; plus une copie "COG" compressee/tuilee des memes valeurs,
# referencee par un item STAC fabrique. Renvoie list(archive, feature, aoi).
.fen_decor <- function(env = parent.frame(), sans = character(0)) {
  root <- withr::local_tempdir(.local_envir = env)
  arc  <- file.path(root, "archive", .fen_nom)
  cog  <- file.path(root, "cog")
  dir.create(file.path(arc, "MASKS"), recursive = TRUE)
  dir.create(cog)
  mk <- function(res, tipo, seed) {
    n <- as.integer(2000 / res)
    r <- terra::rast(nrows = n, ncols = n, xmin = 500000, xmax = 502000,
                     ymin = 5400000, ymax = 5402000, crs = "EPSG:32631")
    set.seed(seed)
    terra::values(r) <- if (tipo == "int") sample(0:9000, n * n, TRUE) else
      sample(0:3, n * n, TRUE)
    r
  }
  cles <- c(.RECONFORT_FENETRE_BANDES, .RECONFORT_FENETRE_MASQUES,
            .RECONFORT_FENETRE_OPTIONNELS)
  assets <- list(); k <- 0L
  for (cle in cles) {
    k <- k + 1L
    r10 <- grepl("_R1$", cle) || cle %in% c("B02", "B03", "B04", "B08")
    r <- mk(if (r10) 10 else 20, if (grepl("^B", cle)) "int" else "msk", k)
    suf <- if (grepl("^B", cle)) paste0("FRE_B", sub("^B0?", "", cle)) else cle
    nom <- sprintf("%s_%s.tif", .fen_nom, suf)
    dt <- if (grepl("^B", cle)) "INT2S" else "INT1U"
    rel <- if (cle %in% .RECONFORT_FENETRE_MASQUES) file.path("MASKS", nom) else nom
    terra::writeRaster(r, file.path(arc, rel), datatype = dt)
    terra::writeRaster(r, file.path(cog, nom), datatype = dt,
                       gdal = c("COMPRESS=DEFLATE", "TILED=YES"))
    if (!cle %in% sans) assets[[cle]] <- list(href = file.path(cog, nom))
  }
  xml <- sprintf("%s_MTD_ALL.xml", .fen_nom)
  writeLines("<meta/>", file.path(arc, xml))
  writeLines("<meta/>", file.path(cog, xml))
  assets$MD <- list(href = file.path(cog, xml))
  # Verite terrain de l'AOI : un carre de 400 m autour de (501000, 5401000).
  pt <- sf::st_sfc(sf::st_point(c(501000, 5401000)), crs = 32631)
  aoi <- sf::st_buffer(sf::st_transform(pt, 2154), 200)
  list(root = root, archive = arc,
       feature = list(id = .fen_nom, assets = assets,
                      properties = list(datetime = "2023-06-14T10:58:05.472000Z",
                                        `grid:code` = "MGRS-31TCN")),
       aoi = aoi)
}
