# CRSWIR et masques par date du moteur FORDEAD natif (spec 075, etape 2).
#
# Reproduit fordead 2.1.1 : formule evaluee comme `simplestac.utils.apply_formula` (eval numpy en
# float64 ; division par zero -> Inf/NaN sans erreur ; NaN se propage) et masques de
# `fordead/config.py:17-23`. Fonctions internes, distinctes de `rust_cr_swir` de RECONFORT
# (constantes differentes, spec 075 § 5.1). Les bandes sont des matrices numeric (ny x nx) lues par
# `.fordead_natif_lire_bande()` (NA = nodata ou hors geometrie).

# Comparaison a la numpy : une comparaison avec NaN vaut FALSE (en R, elle vaut NA).
.fordead_natif_cmp <- function(x, test) {
  r <- test(x)
  r[is.na(r)] <- FALSE
  r
}

# CRSWIR = B11 / (B8A + ((B12 - B8A) / (2185.7 - 864)) * (1610.4 - 864))  (fordead/preprocess.py:12)
# Meme ordre d'operations que la formule Python ; double precision. Denominateur nul : Inf ou NaN
# (comme numpy), jamais d'erreur ni de remplacement.
.fordead_natif_crswir <- function(b8a, b11, b12) {
  b11 / (b8a + ((b12 - b8a) / (2185.7 - 864)) * (1610.4 - 864))
}

# Masques d'une date (fordead/config.py:17-23), egalites strictes (piege 6) :
#  - nuage_ombre : (B02 > 700) | (B02 <= 0) | (B12 <= 0)
#  - indice_invalide : (CRSWIR < 0.25) | (CRSWIR > 2) | isnull(CRSWIR)   (NaN seulement, pas Inf)
#  - pixel_invalide : union des deux (la formule de fordead teste `> 0` sur des booleens)
#  - stop : B05 > 700
# `bandes` : liste nommee de matrices (B02, B05, B8A, B11, B12). Retourne une liste nommee, avec
# aussi `crswir` (double). Un NA/NaN de bande donne FALSE pour chaque comparaison, comme numpy.
.fordead_natif_masques <- function(bandes) {
  crswir <- .fordead_natif_crswir(bandes$B8A, bandes$B11, bandes$B12)
  nuage_ombre <- .fordead_natif_cmp(bandes$B02, function(x) x > 700) |
    .fordead_natif_cmp(bandes$B02, function(x) x <= 0) |
    .fordead_natif_cmp(bandes$B12, function(x) x <= 0)
  indice_invalide <- .fordead_natif_cmp(crswir, function(x) x < 0.25) |
    .fordead_natif_cmp(crswir, function(x) x > 2) | is.na(crswir)
  list(crswir = crswir, nuage_ombre = nuage_ombre, indice_invalide = indice_invalide,
       pixel_invalide = nuage_ombre | indice_invalide,
       stop = .fordead_natif_cmp(bandes$B05, function(x) x > 700))
}
