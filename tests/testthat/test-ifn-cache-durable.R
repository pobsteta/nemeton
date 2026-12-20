# Mission 308 : cache durable de l'archive IFN, repli hors ligne, lecture unique par session,
# traçabilité de la campagne lue. Aucun réseau, aucune écriture hors dossiers temporaires.
testthat::local_edition(3)
source(testthat::test_path("fixtures", "valeur_risque", "outils-lot3.R"), local = TRUE)

# Zip IFN à dest : ARBRE (arbres de la fixture) + PLACETTE (IDP, SER).
.zip_ifn_arbres <- function(dest, arbres = vr_arbres_t7()) {
  src <- tempfile(); dir.create(src)
  a <- arbres; ser <- unique(a[c("IDP", "SER")]); a$SER <- NULL
  utils::write.table(a, file.path(src, "ARBRE.csv"), sep = ";", row.names = FALSE, quote = FALSE)
  utils::write.table(ser, file.path(src, "PLACETTE.csv"), sep = ";", row.names = FALSE, quote = FALSE)
  old <- setwd(src); on.exit(setwd(old))
  utils::zip(normalizePath(dest, mustWork = FALSE), c("ARBRE.csv", "PLACETTE.csv"), flags = "-q")
}

.vider_memo <- function() rm(list = ls(nemeton:::.ifn_memo), envir = nemeton:::.ifn_memo)

.dispo_2024 <- function() list(campagne = 2024L, millesime = "2005-2024", url = nemeton:::.ifn_url(2024))

test_that("le dossier de cache par défaut est durable, surchargeable par option", {
  withr::local_options(nemeton.ifn_cache = NULL)
  d <- nemeton:::.ifn_cache_dir()
  expect_identical(d, file.path(tools::R_user_dir("nemeton", "cache"), "ifn"))
  expect_false(startsWith(normalizePath(d, mustWork = FALSE), normalizePath(tempdir())))
  withr::local_options(nemeton.ifn_cache = "/tmp/autre_ifn")
  expect_identical(nemeton:::.ifn_cache_dir(), "/tmp/autre_ifn")
})

test_that("une archive en cache n'est pas retéléchargée entre sessions simulées (contre-épreuve : ancien défaut)", {
  skip_if(!nzchar(Sys.which("zip")), "zip utility not available")
  appels <- 0L
  local_mocked_bindings(
    ifn_campagne_disponible = function(...) .dispo_2024(),
    .ifn_download = function(url, dest) { appels <<- appels + 1L; .zip_ifn_arbres(dest) }
  )
  # Défaut durable : 3 « sessions » (R relancé) partagent le même dossier -> 1 téléchargement.
  durable <- withr::local_tempdir()
  withr::local_options(nemeton.ifn_cache = durable)
  for (i in 1:3) ifn_telecharger()
  expect_identical(appels, 1L)
  # Ancien défaut : un tempdir() neuf par session -> 3 téléchargements (le défaut de la veille).
  appels <- 0L
  for (i in 1:3) ifn_telecharger(withr::local_tempdir())
  expect_identical(appels, 3L)
})

test_that("serveur injoignable + archive en cache : l'archive est lue, avec un message", {
  skip_if(!nzchar(Sys.which("zip")), "zip utility not available")
  d <- withr::local_tempdir()
  .zip_ifn_arbres(file.path(d, basename(nemeton:::.ifn_url(2023))))
  .zip_ifn_arbres(file.path(d, basename(nemeton:::.ifn_url(2024))))
  local_mocked_bindings(
    ifn_campagne_disponible = function(...) stop("No IFN export found"),
    .ifn_download = function(url, dest) stop("ne doit pas télécharger")
  )
  expect_message(z <- ifn_telecharger(d), "unreachable", class = "cliMessage")
  expect_identical(attr(z, "campagne"), 2024L)
  expect_true(attr(z, "hors_ligne"))
  expect_s3_class(attr(z, "date"), "POSIXct")
  # Sans archive : l'erreur d'origine, inchangée.
  expect_error(ifn_telecharger(withr::local_tempdir()), "No IFN export found")
  # Archive tronquée : pas un cache valide.
  t <- withr::local_tempdir()
  writeBin(as.raw(1:10), file.path(t, basename(nemeton:::.ifn_url(2024))))
  expect_error(ifn_telecharger(t), "No IFN export found")
})

test_that("mortalité + accroissement ne lisent l'archive qu'une fois et exposent campagne et date", {
  skip_if(!nzchar(Sys.which("zip")), "zip utility not available")
  .vider_memo(); on.exit(.vider_memo(), add = TRUE)
  d <- withr::local_tempdir()
  withr::local_options(nemeton.ifn_cache = d)
  lectures <- 0L
  arb <- vr_arbres_t7()
  for (j in setdiff(c("C13", "IR5"), names(arb))) arb[[j]] <- NA_real_   # colonnes requises par l'accroissement
  local_mocked_bindings(
    ifn_campagne_disponible = function(...) .dispo_2024(),
    .ifn_download = function(url, dest) .zip_ifn_arbres(dest, arb)
  )
  orig <- ifn_charger
  local_mocked_bindings(ifn_charger = function(...) { lectures <<- lectures + 1L; orig(...) })
  m <- ifn_mortalite(min_plac = 1)
  expect_identical(attr(m, "ifn_campagne"), 2024L)
  expect_identical(attr(m, "ifn_millesime"), "2005-2024")
  expect_s3_class(attr(m, "ifn_date"), "POSIXct")
  expect_identical(lectures, 1L)
  # Seconde fonction, même session : pas de nouvelle lecture ni de sonde réseau.
  local_mocked_bindings(ifn_campagne_disponible = function(...) stop("réseau interdit"))
  a <- tryCatch(ifn_accroissement_diametre(sains = FALSE, min_plac = 1),
                error = function(e) e)
  expect_identical(lectures, 1L)
  expect_false(inherits(a, "error"), info = if (inherits(a, "error")) conditionMessage(a))
  expect_identical(attr(a, "ifn_campagne"), 2024L)
  # Archive modifiée sur le disque : la mémo est invalidée.
  Sys.sleep(1.1)
  .zip_ifn_arbres(file.path(d, basename(nemeton:::.ifn_url(2024))), arb)
  local_mocked_bindings(ifn_campagne_disponible = function(...) .dispo_2024())
  ifn_mortalite(min_plac = 1)
  expect_identical(lectures, 2L)
})

test_that("arbres injectés : aucun attribut d'archive", {
  m <- ifn_mortalite(arbres = vr_arbres_t7(), min_plac = 1)
  expect_null(attr(m, "ifn_campagne"))
})
