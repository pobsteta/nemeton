# Limite de descripteurs des enfants plafonnés (.raise_nofile, .nofile_limits).
# Incident 2026-11-29 : IOTA2 sur 269 dates S2 meurt de `Too many open files`
# parce que le scope hérite de la limite douce de l'app (1024).

test_that(".nofile_limits lit la ligne « Max open files » de /proc", {
  f <- withr::local_tempfile()
  writeLines(c(
    "Limit                     Soft Limit           Hard Limit           Units",
    "Max cpu time              unlimited            unlimited            seconds",
    "Max open files            1024                 1048576              files",
    "Max locked memory         8388608              8388608              bytes"
  ), f)
  expect_identical(nemeton:::.nofile_limits(f), c(soft = "1024", hard = "1048576"))
  # Fichier absent ou sans la ligne : NULL, jamais d'erreur.
  expect_null(nemeton:::.nofile_limits(file.path(tempdir(), "absent-limits")))
  writeLines("Max cpu time unlimited unlimited seconds", f)
  expect_null(nemeton:::.nofile_limits(f))
})

test_that(".raise_nofile préfixe la commande par prlimit quand la douce est sous la dure", {
  cmd <- list(command = "/usr/bin/systemd-run",
              args = c("--user", "--scope", "--", "Rscript", "run.R"),
              unit = "nemeton-x.scope")
  out <- nemeton:::.raise_nofile(cmd, prlimit = "/usr/bin/prlimit",
                                 limits = c(soft = "1024", hard = "1048576"))
  expect_identical(out$command, "/usr/bin/prlimit")
  expect_identical(out$args[1:2], c("--nofile=1048576:", "--"))
  # La commande d'origine suit, intacte, et l'unité nommée survit.
  expect_identical(out$args[-(1:2)], c(cmd$command, cmd$args))
  expect_identical(out$unit, "nemeton-x.scope")

  # Dure illimitée : la douce monte à « unlimited ».
  out <- nemeton:::.raise_nofile(cmd, prlimit = "/usr/bin/prlimit",
                                 limits = c(soft = "1024", hard = "unlimited"))
  expect_identical(out$args[1], "--nofile=unlimited:")
})

test_that(".raise_nofile laisse la commande intacte quand il n'y a rien à faire", {
  cmd <- list(command = "conda", args = c("run", "-n", "e"))
  # Douce déjà à la dure.
  expect_identical(nemeton:::.raise_nofile(cmd, prlimit = "/usr/bin/prlimit",
    limits = c(soft = "1048576", hard = "1048576")), cmd)
  # Pas de prlimit (non-Linux) ou limites illisibles.
  expect_identical(nemeton:::.raise_nofile(cmd, prlimit = "",
    limits = c(soft = "1024", hard = "4096")), cmd)
  expect_identical(nemeton:::.raise_nofile(cmd, prlimit = "/usr/bin/prlimit",
    limits = NULL), cmd)
  # Valeur non numérique inattendue : on ne fabrique pas d'argument douteux.
  expect_identical(nemeton:::.raise_nofile(cmd, prlimit = "/usr/bin/prlimit",
    limits = c(soft = "?", hard = "4096")), cmd)
})

test_that("un enfant lancé sous une douce de 1024 la voit relevée à la dure", {
  skip_on_os(c("windows", "mac"))
  prl <- unname(Sys.which("prlimit"))
  sh <- unname(Sys.which("sh"))
  skip_if(!nzchar(prl) || !nzchar(sh), "prlimit / sh indisponibles")
  hard <- nemeton:::.nofile_limits()[["hard"]]
  skip_if(is.null(hard) || identical(hard, "1024"), "limite dure trop basse")
  # On reproduit l'app de l'incident : un parent à douce 1024, dure intacte.
  cmd <- nemeton:::.raise_nofile(
    # system2 colle les arguments dans une ligne de shell : on protège le -c.
    list(command = sh, args = c("-c", shQuote("ulimit -Sn"))),
    prlimit = prl, limits = c(soft = "1024", hard = hard))
  out <- system2(prl, c("--nofile=1024:", "--", cmd$command, cmd$args),
                 stdout = TRUE)
  expect_identical(out, hard)
})
