"""Fonctions pures de l'étude : mise en forme des entrées et écart entre deux méthodes."""
import numpy as np

S2 = ["B2", "B3", "B4", "B5", "B6", "B7", "B8", "B8A", "B11", "B12"]
# Ordre des colonnes que Presto attend après normalisation (BANDS sans B9).
PRESTO = ["VV", "VH"] + S2 + ["temperature_2m", "total_precipitation", "elevation", "slope", "NDVI"]


def reflectance(valeurs, traitement):
    """Comptes Sen2Cor -> échelle 1e4 « harmonisée » (décalage de 1000 retiré depuis la 04.00)."""
    v = valeurs.astype("float32")
    v[valeurs == 0] = np.nan
    if float(traitement) >= 4:
        v = np.clip(v - 1000, 0, None)
    return v


def mensuel(valeurs, mois, fn=np.nanmedian):
    """(dates, pixels, bandes) -> (pixels, 12, bandes) ; NaN quand le mois n'a rien de clair."""
    n, p, b = valeurs.shape
    sortie = np.full((p, 12, b), np.nan, "float32")
    for m in range(12):
        sel = valeurs[np.asarray(mois) == m + 1]
        if len(sel):
            vu = np.isfinite(sel).any(axis=0)
            if vu.any():
                sortie[:, m, :][vu] = fn(sel[:, vu], axis=0)
    return sortie


def en_db(lineaire):
    return 10 * np.log10(np.clip(lineaire, 1e-5, None))


def entrees_presto(s1_db, s2, meteo, relief, avec_meteo):
    """Entrées Presto normalisées (mêmes constantes que son S1_S2_ERA5_SRTM) et masque (1 = absent).

    s1_db (pixels,12,2) en dB ; s2 (pixels,12,10) en échelle 1e4 ; meteo (12,2) en K et en m
    par jour ; relief (pixels,2) en mètres et degrés.
    """
    p = len(relief)
    x = np.zeros((p, 12, len(PRESTO)), "float32")
    x[:, :, 0:2] = (s1_db + 25) / 25
    x[:, :, 2:12] = s2 / 1e4
    x[:, :, 12] = (meteo[:, 0] - 272.15) / 35
    x[:, :, 13] = meteo[:, 1] / 0.03
    x[:, :, 14] = (relief[:, 0] / 2000)[:, None]
    x[:, :, 15] = (relief[:, 1] / 50)[:, None]
    b8, b4 = x[:, :, PRESTO.index("B8")], x[:, :, PRESTO.index("B4")]
    with np.errstate(invalid="ignore", divide="ignore"):
        x[:, :, 16] = np.where(b8 + b4 > 0, (b8 - b4) / (b8 + b4), 0)
    masque = ~np.isfinite(x)
    masque[:, :, 16] |= masque[:, :, PRESTO.index("B8")] | masque[:, :, PRESTO.index("B4")]
    if not avec_meteo:
        masque[:, :, 12:14] = True
    x[masque] = 0
    return x, masque.astype("float32")


def indices(s2):
    """(..., 10 bandes) -> NDVI, NDMI, NBR."""
    nir, nir2, rouge = s2[..., S2.index("B8")], s2[..., S2.index("B8A")], s2[..., S2.index("B4")]
    swir1, swir2 = s2[..., S2.index("B11")], s2[..., S2.index("B12")]
    with np.errstate(invalid="ignore", divide="ignore"):
        return np.stack([(nir - rouge) / (nir + rouge), (nir2 - swir1) / (nir2 + swir1),
                         (nir2 - swir2) / (nir2 + swir2)], axis=-1).astype("float32")


def exactitude_equilibree(y, pred):
    y, pred = np.asarray(y), np.asarray(pred)
    return float(np.mean([np.mean(pred[y == c] == c) for c in np.unique(y)]))


def rmse(y, pred):
    return float(np.sqrt(np.mean((np.asarray(y) - np.asarray(pred)) ** 2)))


def ic_par_massif(y, predictions, massif, score, n=2000, graine=378):
    """Scores de chaque méthode sur les mêmes tirages de massifs : {nom: tableau de n scores}."""
    y, massif = np.asarray(y), np.asarray(massif)
    rng = np.random.default_rng(graine)
    groupes = [np.flatnonzero(massif == m) for m in np.unique(massif)]
    sorties = {k: np.empty(n) for k in predictions}
    for i in range(n):
        idx = np.concatenate([groupes[j] for j in rng.integers(0, len(groupes), len(groupes))])
        for k, p in predictions.items():
            sorties[k][i] = score(y[idx], np.asarray(p)[idx])
    return sorties


def gain(tirages, a, b, sens=1):
    """Gain de a sur b (sens = -1 quand le plus petit score est le meilleur) : bornes à 95 %."""
    d = sens * (tirages[a] - tirages[b])
    return float(np.percentile(d, 2.5)), float(np.percentile(d, 97.5))
