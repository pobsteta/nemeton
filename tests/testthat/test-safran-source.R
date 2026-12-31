# Mission 429 : GéoSAS muet -> relais Météo-France. Aucun réseau.

# Extrait SIM fabriqué : 4 mailles (Lambert II étendu, hectomètres) autour de
# (lon 5, lat 45), valeurs qui codent la maille.
.sim_point <- function(lon, lat) {
  as.numeric(sf::st_coordinates(sf::st_transform(
    sf::st_sfc(sf::st_point(c(lon, lat)), crs = 4326), 27572)))
}

.sim_fixture <- function(dest, annee, fin = sprintf("%d-12-31", annee),
                         debut = sprintf("%d-01-01", annee)) {
  p <- .sim_point(5, 45)
  x0 <- round(p[1] / 100); y0 <- round(p[2] / 100)
  mailles <- data.frame(x = x0 + c(0, 80, 0, 80), y = y0 + c(0, 0, 80, 80))
  d <- seq(as.Date(debut), as.Date(fin), by = "day")
  df <- do.call(rbind, lapply(1:4, function(k) data.frame(
    LAMBX = mailles$x[k], LAMBY = mailles$y[k], DATE = format(d, "%Y%m%d"),
    PRENEI = 0.5, PRELIQ = k, T = 10 + k, FF = 2.5, Q = 1, SSI = 1234.5,
    HU = 80, ETP = 1.2, TINF_H = -1.5 - k, TSUP_H = 20 + k)))
  con <- gzfile(dest, "w")
  on.exit(close(con))
  utils::write.table(df, con, sep = ";", row.names = FALSE, quote = FALSE)
}

.local_safran <- function(option = "auto", envir = parent.frame()) {
  nemeton:::.geosas_reinitialiser()
  withr::defer(nemeton:::.geosas_reinitialiser(), envir = envir)
  withr::local_envvar(NEMETON_CACHE_DIR = withr::local_tempdir(.local_envir = envir),
                      .local_envir = envir)
  withr::local_options(nemeton.safran_source = option,
                       nemeton.safran_delais = list(sonde = 1, silence = 1,
                                                    total = 2),
                       .local_envir = envir)
}

.pts <- function(n = 3) {
  data.frame(id = seq_len(n), lon = rep(5, n), lat = rep(45, n))
}

.csv_edr <- function(dest) {
  writeLines(c("time,T_Q", "2018-01-01T00:00:00Z,3"), dest)
  list(ok = TRUE, panne = FALSE)
}

test_that("a mute server is detected within the probe delay and remembered", {
  skip_if_not_installed("curl")
  .local_safran()
  # Faux serveur muet : la connexion TCP aboutit, rien n'est jamais répondu.
  port <- NULL
  for (p in sample(20000:40000, 20)) {
    srv <- tryCatch(serverSocket(p), error = function(e) NULL)
    if (!is.null(srv)) { port <- p; break }
  }
  skip_if(is.null(port), "no free port")
  on.exit(close(srv))
  local_mocked_bindings(.GEOSAS_SONDE_URL = sprintf("http://127.0.0.1:%d/", port))
  t <- system.time(expect_false(nemeton:::.geosas_disponible()))[["elapsed"]]
  expect_lt(t, 10)
  t <- system.time(expect_false(nemeton:::.geosas_disponible()))[["elapsed"]]
  expect_lt(t, 0.5)
  # Le même serveur muet sur une requête de données : abandon, raison sans adresse.
  nemeton:::.geosas_reinitialiser()
  r <- nemeton:::.geosas_lire(sprintf("http://127.0.0.1:%d/secret/path", port))
  expect_null(r$df)
  expect_false(grepl("secret/path", r$raison))
})

test_that("HTTP 5xx and error bodies count as outages, 4xx does not", {
  .local_safran()
  reponse <- list(ok = FALSE, panne = FALSE, raison = "HTTP status 404")
  local_mocked_bindings(.geosas_http = function(url, dest, sonde = FALSE) reponse)
  for (i in 1:3) nemeton:::.geosas_lire("u")
  expect_false(nemeton:::.geosas_en_panne())
  local_mocked_bindings(.geosas_http = function(url, dest, sonde = FALSE) {
    writeLines('{"code": "error"}', dest)
    list(ok = TRUE, panne = FALSE)
  })
  nemeton:::.geosas_lire("u")
  expect_false(nemeton:::.geosas_en_panne())
  nemeton:::.geosas_lire("u")
  expect_true(nemeton:::.geosas_en_panne())
})

test_that("a server falling midway switches the whole series to Météo-France", {
  .local_safran()
  appels <- 0
  local_mocked_bindings(
    .geosas_disponible = function() TRUE,
    .geosas_http = function(url, dest, sonde = FALSE) {
      appels <<- appels + 1
      if (appels == 1) return(.csv_edr(dest))
      list(ok = FALSE, panne = TRUE, raison = "timeout")
    },
    .sim_min_mailles = function() 4L,
    .sim_telecharger = function(url, dest, emit, annee) .sim_fixture(dest, annee))
  res <- suppressMessages(nemeton:::.biljou_forcing_safran(
    .pts(6), 2018, params = nemeton:::.SAFRAN_METEOLAND_PARAMS))
  expect_equal(appels, 3)
  expect_identical(attr(res, "source"), "meteo_france")
  expect_identical(attr(res, "annees"), 2018L)
  expect_length(Filter(Negate(is.null), res), 6)
})

test_that("relay: nearest cell, GéoSAS columns and units, machine cache", {
  .local_safran("meteo_france")
  n <- 0
  local_mocked_bindings(
    .sim_min_mailles = function() 4L,
    .sim_telecharger = function(url, dest, emit, annee) {
      n <<- n + 1
      .sim_fixture(dest, annee)
    })
  vus <- character(0)
  res <- suppressMessages(nemeton:::.biljou_forcing_safran(
    .pts(1), 2018, emit = function(p) vus <<- c(vus, p$current),
    params = nemeton:::.SAFRAN_METEOLAND_PARAMS))
  d <- res[["1"]]
  expect_named(d, c("time", "DATE", nemeton:::.SAFRAN_METEOLAND_PARAMS))
  expect_equal(nrow(d), 365)
  expect_equal(d$T_Q[1], 11)          # maille la plus proche : k = 1
  expect_equal(d$TINF_H_Q[1], -2.5)
  expect_equal(d$SSI_Q[1], 1234.5)
  expect_true("safran:mise_en_cache" %in% vus)
  m <- nemeton:::.safran_to_meteoland(d)
  expect_equal(m$Precipitation[1], 1.5)
  expect_equal(m$Radiation[1], 12.345)
  # Année finie : relue du cache, sans nouveau téléchargement, même ancienne.
  Sys.setFileTime(nemeton:::.sim_chemin(2018), Sys.time() - 1e7)
  nemeton:::.biljou_forcing_safran(.pts(1), 2018)
  expect_equal(n, 1)
  expect_identical(list.files(nemeton:::.sim_dir()), "sim_2018.rds")
})

test_that("the current year expires and keeps the stale copy if the refresh fails", {
  .local_safran("meteo_france")
  annee <- as.integer(format(Sys.Date(), "%Y"))
  n <- 0
  local_mocked_bindings(
    .sim_min_mailles = function() 4L,
    .sim_telecharger = function(url, dest, emit, an) {
      n <<- n + 1
      if (n > 4) stop("offline")
      if (grepl("latest", url)) {
        .sim_fixture(dest, an, debut = sprintf("%d-01-02", an),
                     fin = sprintf("%d-01-03", an))
      } else {
        .sim_fixture(dest, an, fin = sprintf("%d-01-02", an))
      }
    })
  s <- suppressMessages(nemeton:::.sim_annee(annee))
  expect_length(s$dates, 3)               # année + `latest`
  nemeton:::.sim_annee(annee)
  expect_equal(n, 2)                      # encore fraîche
  Sys.setFileTime(nemeton:::.sim_chemin(annee), Sys.time() - 2 * 86400)
  suppressMessages(nemeton:::.sim_annee(annee))
  expect_equal(n, 4)                      # périmée
  Sys.setFileTime(nemeton:::.sim_chemin(annee), Sys.time() - 2 * 86400)
  expect_length(suppressMessages(nemeton:::.sim_annee(annee))$dates, 3)
})

test_that("a truncated file is refused and leaves nothing behind", {
  .local_safran("meteo_france")
  local_mocked_bindings(
    .sim_min_mailles = function() 4L,
    .sim_telecharger = function(url, dest, emit, annee) {
      plein <- withr::local_tempfile()
      .sim_fixture(plein, annee)
      l <- readLines(plein)
      con <- gzfile(dest, "w"); on.exit(close(con))
      writeLines(l[seq_len(length(l) - 40)], con)
    })
  expect_error(suppressMessages(nemeton:::.sim_annee(2018)), "Truncated")
  expect_length(list.files(nemeton:::.sim_dir()), 0)
})

test_that("outside France is said without downloading; failures warn without URL", {
  .local_safran("meteo_france")
  local_mocked_bindings(.sim_telecharger = function(...) {
    stop("cannot open https://example.org/a/b?c=1")
  })
  res <- nemeton:::.biljou_forcing_safran(
    data.frame(id = 1, lon = 30, lat = 60), 2018)
  expect_match(attr(res, "erreurs")[["1"]], "metropolitan France")
  skip_if_not_installed("terra")
  aoi <- sf::st_transform(sf::st_sfc(sf::st_point(c(5, 45)), crs = 4326), 2154)
  aoi <- sf::st_sf(geometry = sf::st_buffer(aoi, 500))
  dem <- terra::rast(terra::ext(terra::vect(aoi)) + 20000, ncols = 10,
                     nrows = 10, crs = "EPSG:2154", vals = 300)
  w <- testthat::capture_warnings(suppressMessages(
    expect_null(build_safran_stations(aoi, 8000, 2018, dem))))
  expect_length(w, 1)
  expect_false(grepl("https://", w))
  expect_warning(suppressMessages(build_safran_stations(aoi, 8000, 2018, dem)),
                 class = "nemeton_warning_safran_indisponible")
})

test_that("map: fails at once without the whole cache, relays when it has it", {
  .local_safran()
  appels <- 0
  local_mocked_bindings(
    .geosas_http = function(url, dest, sonde = FALSE) {
      appels <<- appels + 1
      list(ok = FALSE, panne = TRUE, raison = "timeout")
    },
    .sim_min_mailles = function() 4L,
    .sim_telecharger = function(url, dest, emit, annee) .sim_fixture(dest, annee))
  aoi <- sf::st_transform(sf::st_sfc(sf::st_point(c(5, 45)), crs = 4326), 2154)
  aoi <- sf::st_sf(geometry = sf::st_buffer(aoi, 500))
  serie <- function() {
    climat_ete_series(aoi, "safran", rayon_km = 10, annees = 2018:2019)
  }
  expect_warning(s <- serie(), class = "nemeton_warning_safran_indisponible")
  expect_identical(s$meta$status, "indisponible")
  expect_match(s$meta$message, "SAFRAN unavailable")
  expect_equal(appels, 1)                       # la sonde seule
  suppressMessages(for (a in 2018:2019) nemeton:::.sim_annee(a))
  s <- serie()
  expect_identical(s$meta$status, "ok")
  expect_identical(s$meta$serveur, "meteo_france")
  expect_identical(s$meta$annees, 2018:2019)
  expect_equal(appels, 1)
  expect_true(any(terra::values(s$tx) == 21, na.rm = TRUE))
})

test_that("load_biljou_forcing says where the series come from, or warns", {
  skip_if_not_installed("biljouR")
  .local_safran("meteo_france")
  local_mocked_bindings(
    .sim_min_mailles = function() 4L,
    .sim_telecharger = function(url, dest, emit, annee) {
      if (annee != 2018) stop("offline")
      .sim_fixture(dest, annee)
    })
  pts <- .pts(2)
  m <- suppressMessages(load_biljou_forcing(NULL, 2018, points = pts))
  expect_identical(attr(m, "source"), "meteo_france")
  expect_identical(attr(m, "annees"), 2018L)
  expect_warning(
    expect_null(suppressMessages(load_biljou_forcing(NULL, 2019, points = pts))),
    class = "nemeton_warning_safran_indisponible")
})
