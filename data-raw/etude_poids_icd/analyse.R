# Calage, mesure et essais à vide (appelé par `etude.R analyser`). Trois jeux,
# jamais mélangés : apprentissage (1, 4, 8), contrôle prévu (9 à 12, V3),
# contrôle de secours (3, 5, 6 ; décidé avant tout résultat, jamais calés).
JEUX <- list(apprentissage = c(1, 4, 8), controle_prevu = 9:12, secours = c(3, 5, 6))

# Pour un carré : paires, écarts à 1, 2, 3 ans, contamination par la date et
# écarts sur les douze mois finissant deux mois avant la coupe.
lire_carre <- function(n) {
  f <- file.path(CACHE, sprintf("carre%02d", n), "pixels.rds")
  x <- if (file.exists(f)) readRDS(f)
  if (is.null(x)) return(NULL)
  d <- dossier(n); g <- grille_carre(n); p <- x$paires
  cp <- readRDS(file.path(d, "coupes.rds"))
  dt <- values(project(rast(cp$fichiers[["dates"]])[[1]], g, method = "near"), mat = FALSE)
  px <- unique(c(p$cas, p$temoin))
  date <- as.Date(rep(NA, length(px)))
  ok <- !is.na(dt[px]) & dt[px] > 0
  date[ok] <- .icd_yyddd_vers_date(dt[px][ok])
  fichiers <- list.files(file.path(d, "composites"), "tif$", full.names = TRUE)
  noms <- sub(".tif$", "", basename(fichiers))
  V <- lapply(fichiers, function(f) as.matrix(rast(f)[px]))
  pile <- function(ix, m) sapply(ANNEES, function(a) {
    i <- match(sprintf("%d-%02d", a, m), noms)
    if (is.na(i)) rep(NA_real_, length(px)) else V[[i]][, ix]
  })
  nbr <- simplify2array(lapply(MOIS, function(m) pile("NBR", m)))
  ete <- apply(nbr, c(1, 2), stats::median, na.rm = TRUE)
  cas <- match(p$cas, px); tem <- match(p$temoin, px)
  chute <- sapply(c(0.1, 0.2), function(s) nbr_deja_chute(ete[cas, , drop = FALSE], ANNEES, p$annee, s))
  # fenêtre : mêmes mois pour le témoin que pour son pixel coupé
  # écarts refaits depuis les composites (pixels.rds ne sert qu'aux paires)
  Z <- ecarts_paires(pile, cas, tem, date[cas], ANNEES, MOIS)
  e <- lapply(1:3, function(lag) resumer_paires(Z, saison_avant(ANNEES, MOIS, p$annee, lag)))
  # fenêtre : mêmes mois pour le témoin que pour son pixel coupé
  e[[4]] <- resumer_paires(Z, fenetre_avant(ANNEES, MOIS, date[cas]))
  # fausse coupe : un témoin sain prend la place du pixel coupé, avec sa date,
  # face aux autres témoins du groupe
  set.seed(375 + n)
  groupes <- split(seq_len(nrow(p)), paste(p$coupe, p$cas))
  joueur <- unlist(lapply(groupes, function(i) rep(i[sample.int(length(i), 1)], length(i))))
  lignes <- unlist(groupes); autres <- lignes != joueur
  joueur <- joueur[autres]; lignes <- lignes[autres]
  faux <- resumer_paires(ecarts_paires(pile, tem[joueur], tem[lignes], date[cas][lignes], ANNEES, MOIS),
                         saison_avant(ANNEES, MOIS, p$annee[lignes], 1))
  e[[5]] <- faux
  p$carre <- n; p$chute1 <- chute[, 1]; p$chute2 <- chute[, 2]
  p$cas <- paste(p$coupe, p$cas)
  pf <- p[lignes, ]
  list(p = p, pf = pf, e = e)
}

assembler <- function(nums) {
  l <- Filter(Negate(is.null), lapply(nums, lire_carre))
  if (!length(l)) return(NULL)
  list(p = do.call(rbind, lapply(l, `[[`, "p")), pf = do.call(rbind, lapply(l, `[[`, "pf")),
       e = lapply(1:5, function(k) list(
    Xc = do.call(rbind, lapply(l, function(x) x$e[[k]]$Xc)),
    Xt = do.call(rbind, lapply(l, function(x) x$e[[k]]$Xt)))))
}

# Les variantes : (écarts, filtre des groupes)
VARIANTES <- list(
  un_an = list(k = 1, garde = function(p) rep(TRUE, nrow(p))),
  un_an_sans_chute = list(k = 1, garde = function(p) p$chute1 %in% FALSE),
  un_an_sans_chute_0.2 = list(k = 1, garde = function(p) p$chute2 %in% FALSE),
  arret_2_mois_sans_chute = list(k = 4, garde = function(p) p$chute1 %in% FALSE),
  deux_ans = list(k = 2, garde = function(p) rep(TRUE, nrow(p))),
  trois_ans = list(k = 3, garde = function(p) rep(TRUE, nrow(p))))

mesurer <- function(s, v, w) {
  ok <- v$garde(s$p) & complete.cases(s$e[[v$k]]$Xc) & complete.cases(s$e[[v$k]]$Xt)
  if (!any(ok)) return(NULL)
  list(Xc = s$e[[v$k]]$Xc[ok, , drop = FALSE], Xt = s$e[[v$k]]$Xt[ok, , drop = FALSE],
       p = s$p[ok, ])
}

ligne <- function(m, w) {
  set.seed(375)
  ic <- ic_par_coupes(m$p$coupe, function(i, g)
    part_bien_classee(m$Xc[i, , drop = FALSE], m$Xt[i, , drop = FALSE], g, w))
  data.frame(part = part_bien_classee(m$Xc, m$Xt, m$p$coupe, w), ic_bas = ic[1], ic_haut = ic[2],
             coupes = length(unique(m$p$coupe)), pixels = length(unique(m$p$cas)))
}

analyser <- function() {
  S <- lapply(JEUX, assembler)
  note <- icd_poids_defaut(); note <- unlist(note[note$essence == "sapin_epicea", .ICD_INDICES])
  egaux <- setNames(rep(0.2, 5), .ICD_INDICES)
  G <- en_groupes(S$apprentissage$p, S$apprentissage$e[[1]])
  cale <- caler_poids(G$X, G$g, G$cas, G$coupe)
  P <- list(note = note, egaux = egaux, cales = cale)
  res <- gains <- carres_ <- list()
  for (jeu in names(S)) for (nv in names(VARIANTES)) {
    s <- S[[jeu]]; if (is.null(s)) next
    m <- mesurer(s, VARIANTES[[nv]]); if (is.null(m)) next
    for (w in names(P)) res[[length(res) + 1]] <- cbind(jeu = jeu, variante = nv, poids = w, ligne(m, P[[w]]))
    for (ref in c("note", "egaux")) {
      set.seed(375)
      d <- function(i, g) part_bien_classee(m$Xc[i, , drop = FALSE], m$Xt[i, , drop = FALSE], g, cale) -
        part_bien_classee(m$Xc[i, , drop = FALSE], m$Xt[i, , drop = FALSE], g, P[[ref]])
      ic <- ic_par_coupes(m$p$coupe, d)
      gains[[length(gains) + 1]] <- data.frame(jeu = jeu, variante = nv, contre = ref,
        gain = d(seq_len(nrow(m$p)), m$p$coupe), ic_bas = ic[1], ic_haut = ic[2],
        coupes = length(unique(m$p$coupe)))
    }
    if (nv %in% c("un_an", "un_an_sans_chute")) for (n in unique(m$p$carre)) {
      i <- m$p$carre == n
      for (w in names(P)) carres_[[length(carres_) + 1]] <- data.frame(jeu = jeu, variante = nv,
        carre = n, poids = w,
        part = part_bien_classee(m$Xc[i, , drop = FALSE], m$Xt[i, , drop = FALSE], m$p$coupe[i], P[[w]]),
        coupes = length(unique(m$p$coupe[i])), pixels = length(unique(m$p$cas[i])))
    }
  }
  res <- do.call(rbind, res); gains <- do.call(rbind, gains); carres_ <- do.call(rbind, carres_)
  verdicts <- do.call(rbind, lapply(c("controle_prevu", "secours"), function(jeu)
    do.call(rbind, lapply(names(VARIANTES)[1:4], function(nv) {
      g <- gains[gains$jeu == jeu & gains$variante == nv, ]
      n <- if (nrow(g)) g$coupes[1] else 0L
      data.frame(jeu = jeu, variante = nv, coupes = n,
                 verdict = verdict(n, g$ic_bas[g$contre == "note"], g$ic_bas[g$contre == "egaux"]))
    }))))
  # essai à vide et fausses alertes, jeu par jeu
  vide <- alertes <- list()
  for (jeu in names(S)) {
    s <- S[[jeu]]; if (is.null(s)) next
    X <- s$e[[1]]$Xt; p <- s$p
    m <- list(Xc = s$e[[5]]$Xc, Xt = s$e[[5]]$Xt, p = s$pf)
    ok <- complete.cases(m$Xc) & complete.cases(m$Xt)
    m <- list(Xc = m$Xc[ok, , drop = FALSE], Xt = m$Xt[ok, , drop = FALSE], p = m$p[ok, ])
    for (w in names(P)) vide[[length(vide) + 1]] <- cbind(essai = "fausse_coupe_temoin", jeu = jeu,
                                                          poids = w, ligne(m, P[[w]]))
    t1 <- X[!duplicated(paste(p$carre, p$temoin, p$annee)) & complete.cases(X), , drop = FALSE]
    for (sl in c(-1.5, -2, -3)) alertes[[length(alertes) + 1]] <- data.frame(jeu = jeu, seuil = sl,
      note = mean(drop(t1 %*% note) < sl), cales = mean(drop(t1 %*% cale) < sl), temoins = nrow(t1))
  }
  sortie <- function(x, f) write.csv(x, file.path("data-raw/etude_poids_icd", f), row.names = FALSE)
  sortie(res, "resultats.csv"); sortie(gains, "gains.csv"); sortie(carres_, "par_carre.csv")
  sortie(verdicts, "verdicts.csv"); sortie(do.call(rbind, vide), "essai_a_vide.csv")
  sortie(do.call(rbind, alertes), "fausses_alertes.csv")
  sortie(data.frame(indice = .ICD_INDICES, note = note, egaux = egaux, cales = cale), "poids.csv")
}
analyser()
