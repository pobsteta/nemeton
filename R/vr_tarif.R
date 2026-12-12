# Tarif de cubage par essence du lot 2 « Production de valeur » (spec 076, spec-lot2.md par. 4.1,
# mission 236 ; L2-T18, L2-T28, L2-T29). Fonctions internes : production_valeur() les appellera.
# Lecture D51 : le tarif a une entree ne donne que le RAPPORT v(D + 5) / v(D) ; le volume de la
# classe suivante est le volume OBSERVE par tige de la classe c multiplie par ce rapport :
#   v(c + 5) = volume observe par tige de la classe c x v_tarif(c + 5) / v_tarif(c).
# D21 : le rapport est calcule au diametre de chaque arbre (pas aux bornes de classe).
# Aucun tarif n'est invente : une essence sans tarif rend NA (raison `tarif_absent`), jamais 1.

# Pas de diametre du passage de classe (cm), le meme que celui des classes de prix.
.vr_tarif_pas_cm <- 5

# Valide et normalise la table `tarif_volume` : data.frame(essence, type, numero[, t0/t1]).
# Colonne absente, type hors Schaeffer ou numero non fini : erreur `nemeton_vr_prod_tarif_invalide`.
.vr_tarif_lire <- function(tarif_volume) {
  if (is.null(tarif_volume)) {
    return(data.frame(essence = character(), type = character(), numero = numeric(),
                      stringsAsFactors = FALSE))
  }
  manque <- setdiff(c("essence", "type", "numero"), names(tarif_volume))
  if (length(manque)) {
    rlang::abort(sprintf("tarif_volume : colonne(s) absente(s) : %s.", paste(manque, collapse = ", ")),
                 class = "nemeton_vr_prod_tarif_invalide", call = NULL)
  }
  t <- data.frame(essence = as.character(tarif_volume$essence), type = as.character(tarif_volume$type),
                  numero = suppressWarnings(as.numeric(tarif_volume$numero)), stringsAsFactors = FALSE)
  if (any(!t$type %in% .TARIF_TYPES) || any(!is.finite(t$numero))) {
    rlang::abort(sprintf("tarif_volume : type parmi %s et numero fini attendus.",
                         paste(.TARIF_TYPES, collapse = ", ")),
                 class = "nemeton_vr_prod_tarif_invalide", call = NULL)
  }
  if ("inventaire" %in% names(tarif_volume)) t$inventaire <- as.character(tarif_volume$inventaire)
  t
}

# Essences dont le tarif (type, numero) differe entre t0 et t1 : colonne facultative `inventaire`
# (`t0` / `t1`) de `tarif_volume`. Rend le vecteur des essences concernees (raison `tarif_different`).
.vr_tarif_differents <- function(tarif_volume) {
  t <- .vr_tarif_lire(tarif_volume)
  if (!"inventaire" %in% names(t) || !nrow(t)) return(character())
  out <- character()
  for (e in unique(t$essence)) {
    a <- t[t$essence == e & t$inventaire %in% "t0", , drop = FALSE]
    b <- t[t$essence == e & t$inventaire %in% "t1", , drop = FALSE]
    if (nrow(a) && nrow(b) && (a$type[1] != b$type[1] || a$numero[1] != b$numero[1])) out <- c(out, e)
  }
  out
}

# Rapport v(D + 5) / v(D) du tarif de l'essence, au diametre de chaque arbre (D21).
# essence, diametre_cm : vecteurs de meme longueur ; tarif_volume : table de .vr_tarif_lire() ;
# `inventaire` : "t0" / "t1" quand la table distingue les dates (sinon la premiere ligne de l'essence).
# Rend un vecteur : NA si l'essence n'a pas de tarif, ou si v(D) n'est pas strictement positif
# (diametre sous le seuil du tarif : le rapport n'existe pas, jamais zero ni un).
.vr_tarif_rapport <- function(essence, diametre_cm, tarif_volume, inventaire = NULL) {
  t <- .vr_tarif_lire(tarif_volume)
  essence <- as.character(essence)
  d <- as.numeric(diametre_cm)
  out <- rep(NA_real_, length(d))
  for (e in unique(stats::na.omit(essence))) {
    k <- which(essence == e)
    r <- t[t$essence == e, , drop = FALSE]
    if (!is.null(inventaire) && "inventaire" %in% names(r)) {
      ri <- r[r$inventaire %in% inventaire, , drop = FALSE]
      if (nrow(ri)) r <- ri
    }
    if (!nrow(r)) next
    v0 <- volume_tarif_schaeffer(r$numero[1], d[k], r$type[1])
    v1 <- volume_tarif_schaeffer(r$numero[1], d[k] + .vr_tarif_pas_cm, r$type[1])
    ok <- is.finite(v0) & is.finite(v1) & v0 > 0
    out[k[ok]] <- v1[ok] / v0[ok]
  }
  out
}

# Essences de `essence` sans entree dans `tarif_volume` (raison `tarif_absent`, L2-T18).
.vr_tarif_absentes <- function(essence, tarif_volume) {
  t <- .vr_tarif_lire(tarif_volume)
  sort(setdiff(unique(stats::na.omit(as.character(essence))), t$essence))
}

# Volume d'une tige de la classe suivante (D51) : volume observe par tige x rapport du tarif.
# volume_observe_m3 : volume par tige observe a l'inventaire (classe c) ; rapport : sortie de
# .vr_tarif_rapport(). NA si le rapport est NA.
.vr_volume_classe_suivante <- function(volume_observe_m3, rapport) {
  as.numeric(volume_observe_m3) * as.numeric(rapport)
}
