# Sinistres du contrat des flux 1.1 (spec 076 lot 3, par. 4.5 a 4.7 et 7, mission 251).
# Lecteur de la ressource `sinistres`, perte de chaque sinistre (bilan), calage sur le sommier
# (risque_valeur). nemeton lit, ne depend jamais de sommieR.

.vr_colonnes_sinistres <- c("id_sinistre", "id_evenement", "date_evenement", "alea", "exceptionnel",
                            "ug_uuid", "essence", "surface_ha", "volume_sinistre_m3",
                            "volume_recupere_m3", "mode_vente", "valeur_recuperee_eur",
                            "indemnite_assurance_eur", "id_flux", "corrige_id", "commentaire")
.vr_obligatoires_sinistres <- c("id_sinistre", "date_evenement", "alea", "exceptionnel",
                                "volume_sinistre_m3")
.vr_aleas_sinistres <- c("incendie", "tempete", "secheresse_sanitaire", "autre")

# Booleen du contrat : `true` / `false` (type boolean du descripteur, D87) ; `oui` / `non` acceptes.
.vr_booleen_sinistre <- function(x, nom) {
  v <- tolower(trimws(as.character(x)))
  vrai <- v %in% c("true", "oui")
  faux <- v %in% c("false", "non")
  if (any(is.na(v) | !(vrai | faux))) {
    .vr_erreur("colonne", sprintf("sinistres : '%s' doit valoir true/false (ou oui/non).", nom))
  }
  vrai
}

# Cles `exhaustif` (booleen) et `annees_observees` (D87, D94). sommieR les ecrit sur la RESSOURCE
# `sinistres` du descripteur (`meta`) ; le bloc `contrat` reste lu (forme des fixtures du testeur).
# La ressource l'emporte. `annees_observees` = NOMBRE d'annees (entier >= 1) ; une liste d'annees
# (toutes entre 1500 et 2999) est acceptee et comptee (annees distinctes), gardee dans `annees_liste`.
.vr_contrat_sinistres <- function(contrat, meta = NULL) {
  prend <- function(cle) {
    v <- meta[[cle]]
    if (is.null(v) || !length(v)) v <- contrat[[cle]]
    v
  }
  ex <- prend("exhaustif")
  exhaustif <- if (is.null(ex) || (length(ex) == 1L && is.na(ex))) NA else {
    if (length(ex) != 1L) .vr_erreur("colonne", "sinistres : 'exhaustif' doit valoir true ou false.")
    .vr_booleen_sinistre(unlist(ex)[1], "exhaustif")
  }
  an <- prend("annees_observees")
  if (is.null(an) || !length(an)) {
    return(list(exhaustif = exhaustif, annees_observees = NULL, annees_liste = NULL))
  }
  v <- suppressWarnings(as.numeric(unlist(an)))
  invalide <- function() {
    .vr_erreur("colonne", paste("annees_observees doit etre un nombre d'annees entier >= 1",
                                "(ou une liste d'annees entieres)."))
  }
  if (anyNA(v) || any(v != round(v))) invalide()
  if (length(v) == 1L && v >= 1 && v < 1500) {
    return(list(exhaustif = exhaustif, annees_observees = as.integer(v), annees_liste = NULL))
  }
  if (any(v < 1500 | v > 2999)) invalide()
  liste <- sort(unique(as.integer(v)))
  list(exhaustif = exhaustif, annees_observees = length(liste), annees_liste = liste)
}

# Lecture et validation de la ressource `sinistres` (contrat 1.1). `flux` : flux courants (apres
# corrections) ; `remplace_par` : entrees de flux remplacees -> entree courante ; `ugf` :
# correspondance_ugf. Rend un data.frame (une ligne par sinistre courant) ou NULL.
.vr_lire_sinistres <- function(res, flux, remplace_par = character(), ugf = NULL) {
  if (is.null(res)) return(NULL)
  d <- .vr_lire_table(res, .vr_obligatoires_sinistres, "sinistres", hors_vide = "volume_sinistre_m3")
  d <- .vr_colonnes_inconnues(d, .vr_colonnes_sinistres, "sinistres")
  for (n in setdiff(.vr_colonnes_sinistres, names(d))) d[[n]] <- NA_character_
  d <- d[, .vr_colonnes_sinistres, drop = FALSE]
  if (anyDuplicated(d$id_sinistre)) .vr_erreur("doublon", "sinistres : id_sinistre duplique.")

  dt <- .vr_date_iso(d$date_evenement)
  if (!all(dt$ok)) .vr_erreur("date", "sinistres : date_evenement absente ou non ISO (AAAA-MM-JJ).")
  d$date_evenement <- dt$date
  d$exceptionnel <- .vr_booleen_sinistre(d$exceptionnel, "exceptionnel")
  for (n in c("surface_ha", "volume_sinistre_m3", "volume_recupere_m3", "valeur_recuperee_eur",
              "indemnite_assurance_eur")) {
    v <- .vr_nombre(d[[n]], n, "sinistres")
    if (any(!is.na(v) & (!is.finite(v) | v < 0))) {
      .vr_erreur("colonne", sprintf("sinistres : '%s' doit etre un nombre >= 0.", n))
    }
    d[[n]] <- v
  }
  if (any(!is.na(d$mode_vente) & !d$mode_vente %in% c("sur_pied", "faconne"))) {
    .vr_erreur("colonne", "sinistres : mode_vente doit valoir 'sur_pied' ou 'faconne'.")
  }
  inconnu <- !d$alea %in% .vr_aleas_sinistres
  if (any(inconnu)) {
    .vr_avertir("nemeton_vr_contrat_alea_inconnu",
                sprintf("sinistres : alea inconnu, non cale : %s.", paste(unique(d$alea[inconnu]), collapse = ", ")))
  }
  if (anyNA(d$volume_sinistre_m3)) {
    .vr_avertir("nemeton_vr_sinistre_sans_volume", "sinistres : sinistre sans volume, il ne compte pas.")
  }
  d$volume_recupere_absent <- is.na(d$volume_recupere_m3)
  excede <- !is.na(d$volume_recupere_m3) & !is.na(d$volume_sinistre_m3) &
    d$volume_recupere_m3 > d$volume_sinistre_m3
  if (any(excede)) {
    .vr_erreur("sinistre_volume", "sinistres : volume recupere superieur au volume sinistre.")
  }
  d$volume_recupere_m3[d$volume_recupere_absent] <- 0

  # rattachement : ug_uuid vide = foret ; sinon UUID connu de correspondance_ugf (D44)
  uu <- d$ug_uuid[!is.na(d$ug_uuid)]
  if (any(!grepl("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", uu))) {
    .vr_erreur("colonne", "sinistres : ug_uuid mal forme (UUID attendu).")
  }
  connus <- if (is.null(ugf)) character() else ugf$ug_uuid
  if (!all(uu %in% connus)) .vr_erreur("ugf", "sinistres : ug_uuid sans correspondance dans correspondance_ugf.")
  d$id_ugf <- if (is.null(ugf)) rep(NA_character_, nrow(d)) else ugf$id_ugf[match(d$ug_uuid, ugf$ug_uuid)]

  # id_flux : doit exister dans flux (regle 1) ; suit l'entree courante d'une correction (regle 3)
  for (i in which(!is.na(d$id_flux))) {
    id <- d$id_flux[i]
    while (id %in% names(remplace_par)) id <- remplace_par[[id]]
    d$id_flux[i] <- id
  }
  if (any(!is.na(d$id_flux) & !d$id_flux %in% flux$id_flux)) {
    .vr_erreur("lot_orphelin", "sinistres : id_flux absent de flux (cle etrangere violee).")
  }
  # valeur recuperee vide + id_flux : montant HT du flux (spec 7)
  vide <- is.na(d$valeur_recuperee_eur) & !is.na(d$id_flux)
  d$valeur_depuis_flux <- vide
  d$valeur_recuperee_eur[vide] <- flux$montant_eur[match(d$id_flux[vide], flux$id_flux)]

  # corrections : seule l'entree courante compte (meme mecanique que flux)
  corr <- .vr_corrections(data.frame(id_flux = d$id_sinistre, corrige_id = d$corrige_id,
                                     stringsAsFactors = FALSE))
  d <- d[!d$id_sinistre %in% corr$ecartes, , drop = FALSE]
  d$exercice <- as.integer(format(d$date_evenement, "%Y"))
  rownames(d) <- NULL
  d
}

# --- Perte de chaque sinistre (par. 4.6), euros de t1 --------------------------------------------
# `sin` : sortie de .vr_lire_sinistres() ; `grille` : grille de prix de t1 ; `inv1` : inventaire
# de t1 ; `cap1` : capital de t1. Rend list(table, hors_periode).
.vr_sinistres_pertes <- function(sin, grille, inv1, cap1, deflateur, an1, t0, t1, correspondance) {
  n <- nrow(sin)
  vide <- data.frame(id_sinistre = character(), id_evenement = character(), id_ugf = character(),
                     alea = character(), exceptionnel = logical(), date_evenement = as.Date(character()),
                     essence = character(), volume_sinistre_m3 = numeric(), volume_recupere_m3 = numeric(),
                     valeur_saine_eur = numeric(), valeur_recuperee_eur = numeric(),
                     indemnite_assurance_eur = numeric(), s = numeric(), s_assure = numeric(),
                     perte_totale_eur = numeric(), perte_stock_eur = numeric(), decote_eur = numeric(),
                     perte_stock_m3 = numeric(), en_periode = logical(), statut = character(),
                     stringsAsFactors = FALSE)
  if (!n) return(vide)
  code <- .vr_prix_code_essence(sin$essence, correspondance, avertir = FALSE)
  pu <- vapply(code, function(e) {
    if (is.na(e)) return(NA_real_)
    p <- .vr_affouage_prix(grille$prix, e, NA_real_, inv1)$prix
    if (is.null(p)) NA_real_ else as.numeric(p)
  }, numeric(1), USE.NAMES = FALSE)
  V <- sin$volume_sinistre_m3
  Vr <- sin$volume_recupere_m3
  # seuls les sinistres de la periode sont deflates (comme les flux) ; les autres restent bruts, ecartes du compte
  en_periode <- !is.na(sin$date_evenement) & sin$date_evenement > t0 & sin$date_evenement <= t1
  defl <- function(x) {
    ok <- !is.na(x) & en_periode
    x[ok] <- .vr_deflater(x[ok], sin$exercice[ok], deflateur, an1)
    x
  }
  W <- defl(sin$valeur_recuperee_eur)
  A <- defl(sin$indemnite_assurance_eur)
  # rien recupere : valeur recuperee 0 (rien a vendre)
  W[is.na(W) & !is.na(Vr) & Vr == 0] <- 0
  saine <- V * pu
  # s n'a de sens que si W et Pu sont au meme niveau (bois sur pied) ; faconne : NA (D35)
  compar <- sin$mode_vente %in% "sur_pied" | (!is.na(W) & W == 0 & Vr == 0)
  W_c <- ifelse(compar, W, NA_real_)
  s <- W_c / saine
  A0 <- ifelse(is.na(A), 0, A)
  s_assure <- (W_c + A0) / saine
  perte_totale <- saine - W_c
  perte_stock <- (V - Vr) * pu
  decote <- Vr * pu - W_c
  statut <- vapply(seq_len(n), function(i) {
    st <- character()
    if (is.na(pu[i])) st <- c(st, "prix_absent")
    if (!compar[i]) st <- c(st, "prix_non_comparable")
    if (is.na(V[i])) st <- c(st, "sans_volume")
    if (isTRUE(sin$volume_recupere_absent[i])) st <- c(st, "volume_recupere_absent")
    if (!is.na(A[i]) && A[i] > 0) st <- c(st, "foret_assuree")
    if (!is.na(s[i]) && s[i] > 1) st <- c(st, "s_superieur_a_1")
    paste(st, collapse = ";")
  }, character(1))
  data.frame(id_sinistre = sin$id_sinistre, id_evenement = sin$id_evenement, id_ugf = sin$id_ugf,
             alea = sin$alea, exceptionnel = sin$exceptionnel, date_evenement = sin$date_evenement,
             essence = sin$essence, volume_sinistre_m3 = V, volume_recupere_m3 = Vr,
             valeur_saine_eur = saine, valeur_recuperee_eur = W, indemnite_assurance_eur = A,
             s = s, s_assure = s_assure, perte_totale_eur = perte_totale, perte_stock_eur = perte_stock,
             decote_eur = decote, perte_stock_m3 = V - Vr, en_periode = en_periode, statut = statut,
             stringsAsFactors = FALSE)
}

# Avertissements du calcul (par. 4.6) et stock de l'UGF.
.vr_sinistres_avertir <- function(tab, cap1) {
  if (any(grepl("prix_absent", tab$statut))) {
    rlang::warn("Sinistre sans prix de la grille de t1 : perte NA (jamais zero).",
                class = "nemeton_vr_sinistre_prix_absent")
  }
  if (any(!is.na(tab$s) & tab$s > 1)) {
    rlang::warn("Sinistre dont s > 1 : garde tel quel.", class = "nemeton_vr_sinistre_s_superieur_a_1")
  }
  pu <- cap1$par_ugf
  stock <- ifelse(is.na(tab$id_ugf), sum(pu$volume_m3, na.rm = TRUE),
                  pu$volume_m3[match(tab$id_ugf, pu$id_ugf)])
  if (any(!is.na(stock) & !is.na(tab$volume_sinistre_m3) & tab$volume_sinistre_m3 > stock)) {
    rlang::warn("Volume sinistre superieur au stock de l'UGF a t1.",
                class = "nemeton_vr_sinistre_volume_superieur_stock")
  }
  if (any(!tab$en_periode)) {
    rlang::warn("Sinistre(s) hors de la periode du bilan : ignore(s) du compte d'actifs et listes.",
                class = "nemeton_vr_sinistre_hors_periode")
  }
  invisible()
}

# Mortalite de fond estimee (par. 4.5, D98) : m_fond x V_moyen x D x S par essence, en m3 et en euros
# (V_moyen x S = moyenne des stocks de t0 et t1, de l'essence ; D en annees). `mortalite` : sortie de
# ifn_mortalite() ; la ligne de l'essence est prise au niveau national / GRECO (le bilan ne connait pas
# la SER ; `.vr_ligne_mortalite()` est appele sans SER ni GRECO). Si la sortie n'a pas de colonne `ser`, la
# ligne prise est, parmi celles de l'essence, la premiere par niveau le plus fin (ser, greco, national,
# groupe, autre) puis par le plus de n_placettes. Une essence sans ligne ou sans m_fond : NA (jamais 0). Sans mortalite : NA.
.vr_pertes_naturelles_estimees <- function(cap0, cap1, mortalite, t0, t1) {
  na <- list(eur = NA_real_, m3 = NA_real_)
  if (is.null(mortalite) || is.null(cap0) || !is.data.frame(mortalite)) return(na)
  duree <- as.numeric(t1 - t0) / 365.25
  if (is.na(duree) || duree <= 0) return(na)
  stock <- function(cap, col) tapply(cap$par_classe[[col]], cap$par_classe$essence, function(x) {
    if (anyNA(x)) NA_real_ else sum(x)
  })
  ess <- sort(unique(c(cap0$par_classe$essence, cap1$par_classe$essence)))
  moy <- function(col) {
    a <- stock(cap0, col)[ess]; b <- stock(cap1, col)[ess]
    (ifelse(is.na(a), 0, a) + ifelse(is.na(b), 0, b)) / 2
  }
  v <- moy("volume_m3"); w <- moy("valeur_eur")
  mf <- vapply(ess, function(e) {
    lg <- .vr_ligne_mortalite(mortalite, c(.vr_essence_espar(e), e))$ligne
    if (is.null(lg) || is.na(lg$m_fond)) NA_real_ else as.numeric(lg$m_fond)
  }, numeric(1))
  tot <- function(x) if (anyNA(x)) NA_real_ else sum(x)
  list(eur = tot(mf * w * duree), m3 = tot(mf * v * duree))
}

# Poste "pertes" du compte d'actifs (par. 4.5) : fichier absent ou non exhaustif = NA, jamais 0.
# Pertes naturelles : les sinistres non exceptionnels observes ; si rien n'est observe dans un fichier
# exhaustif, l'estimation `estim` (D98) si la mortalite est fournie, sinon NA, DIMINUEE des sinistres
# observes dans la periode (C-4, D100) : max(0, estimees_m3 - volume_sinistre_m3) et
# max(0, estimees_eur - perte_stock_eur), deux calculs separes. Naturel observe present : il est garde
# tel quel, l'estimation n'est pas ajoutee (pas de double compte).
.vr_sinistres_comptes <- function(tab, exhaustif, estim = NULL) {
  if (is.null(tab) || !isTRUE(exhaustif)) {
    return(list(cat_eur = NA_real_, nat_eur = NA_real_, cat_m3 = NA_real_, nat_m3 = NA_real_,
                nat_source = NA_character_))
  }
  t <- tab[tab$en_periode, , drop = FALSE]
  somme <- function(x) if (!length(x)) 0 else if (anyNA(x)) NA_real_ else sum(x)
  nat <- t[!t$exceptionnel, , drop = FALSE]
  nat_eur <- somme(nat$perte_stock_eur); nat_m3 <- somme(nat$perte_stock_m3); src <- "observe"
  if (!nrow(nat)) {
    est <- if (is.null(estim)) list(eur = NA_real_, m3 = NA_real_) else estim
    # C-4 (D100) : on retire de l'estimation les sinistres observes dans la periode (deux calculs
    # separes : volume sinistre en m3, perte de stock en euros ; jamais des m3 soustraits a des euros)
    retire <- function(estimee, observe) if (is.na(estimee)) NA_real_ else max(0, estimee - observe)
    nat_eur <- retire(est$eur, somme(t$perte_stock_eur))
    nat_m3 <- retire(est$m3, somme(t$volume_sinistre_m3))
    src <- if (is.na(nat_eur) && is.na(nat_m3)) NA_character_ else "estime_ifn"
  }
  list(cat_eur = somme(t$perte_stock_eur[t$exceptionnel]), nat_eur = nat_eur,
       cat_m3 = somme(t$perte_stock_m3[t$exceptionnel]), nat_m3 = nat_m3, nat_source = src)
}

# --- Calage sur le sommier (par. 4.7, D42) --------------------------------------------------------
# Intervalle de Garwood (1936) d'un taux de Poisson : k evenements pour une exposition n.
.vr_garwood <- function(k, n) {
  list(bas = if (k == 0) 0 else stats::qchisq(0.025, 2 * k) / 2 / n,
       haut = stats::qchisq(0.975, 2 * (k + 1)) / 2 / n)
}

# `paquet` : sortie de lire_paquet_flux() ; `bilan` : sortie de bilan_valeur_risque() (pertes par
# sinistre) ou NULL ; `ugf` : tableau P4 (capital, surface_ha, id_ugf) ; `lambda` : lambda par alea ;
# `d` : matrice des dommages de P4 (une ligne par UGF, une colonne par alea) ; `p4`, `vp` : parametres.
# Le d de P4 compare a d_obs est celui de l'UGF touchee (alea localise) ou la moyenne des UGF ponderee
# par leur capital (alea systemique, echelle foret, D48).
# Le calage est RENDU, pas injecte dans ell ni dans la decision (choix prudent, reversible).
.vr_calage_sommier <- function(paquet, bilan, ugf, lambda, d, p4, vp) {
  sans <- list(d_obs = NA_real_, Z_d = NA_real_, d_cal = NA_real_, lambda_obs = NA_real_, Z_lambda = NA_real_,
               lambda_cal = NA_real_, ic_lambda = list(bas = NA_real_, haut = NA_real_), s_obs = NA_real_,
               s_obs_assure = NA_real_, ecart_part_perdue = NA_real_, n_evenements = NA_integer_,
               alea = NA_character_, par_alea = list(), ecartes = character(), statut = "absent",
               raisons = character())
  sin <- paquet$sinistres
  if (is.null(sin)) return(sans)
  r <- sans
  r$statut <- "calage_non_injecte_dans_ell"
  n_an <- paquet$annees_observees          # nombre d'annees observees (D94)
  annees <- paquet$annees_liste            # les annees elles-memes, quand le producteur les donne
  if (is.null(n_an)) {
    r$statut <- c("periode_observation_absente", r$statut)
    r$raisons <- "periode_observation_absente"
  }
  if (!isTRUE(paquet$exhaustif)) r$statut <- c(r$statut, "fichier_non_exhaustif")
  # pertes par sinistre : issues du bilan (grille de prix de t1) ; sans bilan, NA
  perte <- rep(NA_real_, nrow(sin)); W <- A <- saine <- perte
  comp <- rep(TRUE, nrow(sin))             # vente comparable a la grille (sur pied) ; faconne exclu (4.6)
  if (!is.null(bilan$sinistres) && nrow(bilan$sinistres)) {
    j <- match(sin$id_sinistre, bilan$sinistres$id_sinistre)
    perte <- bilan$sinistres$perte_totale_eur[j]; W <- bilan$sinistres$valeur_recuperee_eur[j]
    A <- bilan$sinistres$indemnite_assurance_eur[j]; saine <- bilan$sinistres$valeur_saine_eur[j]
    comp <- !grepl("prix_non_comparable", bilan$sinistres$statut[j], fixed = TRUE)
  } else {
    r$statut <- c(r$statut, "bilan_absent")
  }
  # evenements comptes : exceptionnels, alea calable, dans la periode d'observation
  aleas <- names(p4$aleas)
  garde <- sin$exceptionnel & sin$alea %in% aleas
  hors <- if (is.null(annees)) rep(FALSE, nrow(sin)) else !sin$exercice %in% annees   # liste d'annees connue seulement
  r$ecartes <- sin$id_sinistre[garde & hors]
  if (length(r$ecartes)) r$statut <- c(r$statut, "sinistres_hors_periode_observation")
  garde <- garde & !hors
  ev <- ifelse(is.na(sin$id_evenement), sin$id_sinistre, sin$id_evenement)
  r$n_evenements <- length(unique(paste(sin$alea[garde], ev[garde])))
  if (is.null(n_an)) {
    r$n_evenements <- length(unique(paste(sin$alea[sin$exceptionnel & sin$alea %in% aleas],
                                          ev[sin$exceptionnel & sin$alea %in% aleas])))
    return(r)
  }
  gs <- garde & comp                       # s_obs : ventes comparables seulement (sur pied)
  if (!any(gs) || anyNA(c(W[gs], saine[gs]))) {
    r$s_obs <- r$s_obs_assure <- NA_real_
  } else {
    r$s_obs <- sum(W[gs]) / sum(saine[gs])
    r$s_obs_assure <- (sum(W[gs]) + sum(A[gs], na.rm = TRUE)) / sum(saine[gs])
  }
  if (any(garde & !is.na(A) & A > 0)) r$statut <- c(r$statut, "foret_assuree")

  ids <- if ("id_ugf" %in% names(ugf)) as.character(ugf$id_ugf) else as.character(seq_len(nrow(ugf)))
  vc_u <- as.numeric(ugf$capital) * as.numeric(ugf$surface_ha)       # Vc_avant x S par UGF (EUR)
  nug <- length(unique(ids))
  par_alea <- list()
  for (a in intersect(aleas, unique(sin$alea[garde]))) {
    k <- which(garde & sin$alea == a)
    systemique <- identical(as.character(p4$aleas[[a]]$portee), "systemique")
    # unites de severite : evenement (systemique, echelle foret) ou evenement x UGF (localisee)
    cle <- if (systemique) ev[k] else paste(ev[k], sin$id_ugf[k])
    echelle <- if (systemique) rep(sum(vc_u), length(k)) else vc_u[match(sin$id_ugf[k], ids)]
    if (!systemique && anyNA(echelle)) echelle[is.na(echelle)] <- sum(vc_u)
    # un evenement multi-exercices : meme cle, pertes sommees ; echelle prise une fois par cle
    pt <- tapply(perte[k], cle, function(x) if (anyNA(x)) NA_real_ else sum(x))
    ec <- tapply(echelle, cle, function(x) x[1])
    d_ev <- pt / ec
    n_ev <- length(d_ev)
    d_obs <- if (anyNA(d_ev)) NA_real_ else mean(d_ev)
    Z_d <- n_ev / (n_ev + vp$k_sev)
    # d de P4 : UGF touchee (localise) ou foret ponderee par le capital (systemique)
    d_col <- as.numeric(d[, a])
    d_foret <- if (anyNA(d_col) || sum(vc_u) <= 0) NA_real_ else sum(d_col * vc_u) / sum(vc_u)
    d_p4 <- if (systemique) d_foret else {
      du <- d_col[match(sin$id_ugf[k], ids)]
      du[is.na(sin$id_ugf[k])] <- d_foret     # sinistre rattache a la foret : echelle foret (comme `echelle`)
      if (anyNA(du)) NA_real_ else mean(du[!duplicated(cle)])
    }
    pa <- list(alea = a, portee = if (systemique) "systemique" else "localisee", n_evenements = n_ev,
               d_obs = d_obs, Z_d = Z_d, d_cal = if (is.na(d_obs)) NA_real_ else Z_d * d_obs + (1 - Z_d) * d_p4,
               lambda_obs = NA_real_, Z_lambda = NA_real_, lambda_cal = NA_real_,
               ic_lambda = list(bas = NA_real_, haut = NA_real_))
    if (!systemique) {
      # frequence : UGF-annees touchees / UGF-annees observees (Garwood, hypothese : annees independantes)
      kk <- length(unique(paste(sin$id_ugf[k][!is.na(sin$id_ugf[k])], sin$exercice[k][!is.na(sin$id_ugf[k])])))
      n <- nug * n_an
      Zl <- n / (n + vp$k_freq)
      pa$lambda_obs <- kk / n; pa$Z_lambda <- Zl
      pa$lambda_cal <- Zl * pa$lambda_obs + (1 - Zl) * as.numeric(lambda[[a]])
      pa$ic_lambda <- .vr_garwood(kk, n)
    }
    kp <- k[comp[k]]
    sa <- if (!length(kp) || anyNA(c(W[kp], saine[kp]))) NA_real_ else sum(W[kp]) / sum(saine[kp])
    pa$ecart_part_perdue <- if (is.na(sa)) NA_real_ else (1 - sa) - as.numeric(p4$aleas[[a]]$part_perdue)
    par_alea[[a]] <- pa
  }
  r$par_alea <- par_alea
  if (length(par_alea)) {
    # champs scalaires : convention documentee, l'alea qui compte le plus d'evenements (a egalite,
    # le premier dans l'ordre de P4) ; le detail de chaque alea est dans `par_alea`
    ne <- vapply(par_alea, function(p) p$n_evenements, numeric(1))
    p <- par_alea[[which.max(ne)]]
    for (n in c("d_obs", "Z_d", "d_cal", "lambda_obs", "Z_lambda", "lambda_cal", "ic_lambda",
                "ecart_part_perdue", "alea")) r[[n]] <- if (n == "alea") p$alea else p[[n]]
  }
  r
}
