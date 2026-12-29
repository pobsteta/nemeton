"""Tests sur données fabriquées : python -m pytest data-raw/etude_embedding_mensuel/test_etude.py"""
import io
import tarfile
from pathlib import Path

import numpy as np
import pytest

from fonctions import (PRESTO, S2, en_db, entrees_presto, exactitude_equilibree, gain, ic_par_massif,
                       indices, mensuel, reflectance, rmse)
from lecture import apprendre


def test_reflectance_retire_le_decalage_depuis_la_04():
    v = np.array([0, 1500, 800], "uint16")
    np.testing.assert_allclose(reflectance(v, "05.10")[1:], [500, 0])
    np.testing.assert_allclose(reflectance(v, "03.01")[1:], [1500, 800])
    assert np.isnan(reflectance(v, "05.10")[0])


def test_mensuel_mediane_et_mois_vide():
    v = np.array([[[1.0]], [[3.0]], [[np.nan]]], "float32")
    s = mensuel(v, [1, 1, 2])
    assert s[0, 0, 0] == 2 and np.isnan(s[0, 1:, 0]).all()


def test_entrees_presto_echelles_et_masque():
    s1 = en_db(np.full((1, 12, 2), 0.1, "float32"))          # -10 dB
    s2 = np.full((1, 12, 10), 1000, "float32")
    s2[0, :, PRESTO.index("B8") - 2] = 3000
    s2[0, 5] = np.nan                                        # juin sans image claire
    meteo = np.tile([283.15, 0.003], (12, 1))
    x, m = entrees_presto(s1, s2, meteo, np.array([[1000.0, 10.0]]), avec_meteo=True)
    np.testing.assert_allclose(x[0, 0, [0, 2, 12, 13, 14, 15, 16]],
                               [0.6, 0.1, 11 / 35, 0.1, 0.5, 0.2, 0.5], rtol=1e-5)
    assert m[0, 0].sum() == 0
    assert m[0, 5, 2:12].all() and m[0, 5, 16] == 1 and m[0, 5, 0] == 0
    _, sans = entrees_presto(s1, s2, meteo, np.array([[1000.0, 10.0]]), avec_meteo=False)
    assert sans[0, :, 12:14].all()


def test_indices():
    s2 = np.arange(1, 11, dtype="float32")
    np.testing.assert_allclose(indices(s2)[0], (7 - 3) / (7 + 3))


def test_scores_et_gain_entre_deux_methodes():
    massif = np.repeat(np.arange(10), 20)
    y = np.tile([0, 1], 100)
    juste, faux = y.copy(), np.zeros_like(y)
    assert exactitude_equilibree(y, faux) == 0.5 and rmse([1, 3], [0, 0]) == np.sqrt(5)
    t = ic_par_massif(y, {"a": juste, "b": faux}, massif, exactitude_equilibree, n=200)
    assert gain(t, "a", "b") == (0.5, 0.5) and gain(t, "b", "a") == (-0.5, -0.5)
    assert gain(t, "b", "a", sens=-1) == (0.5, 0.5)


def test_contre_epreuve_etiquettes_melangees():
    rng = np.random.default_rng(1)
    massif = np.repeat(np.arange(8), 100)
    y = rng.integers(0, 4, 800)
    X = np.eye(4)[y] + rng.normal(0, 0.3, (800, 4))
    tr, te = massif < 5, massif >= 5
    vrai = apprendre("essence", X[tr], y[tr], massif[tr]).predict(X[te])
    mele = apprendre("essence", X[tr], rng.permutation(y[tr]), massif[tr]).predict(X[te])
    assert exactitude_equilibree(y[te], vrai) > 0.9
    assert exactitude_equilibree(y[te], mele) < 0.4                       # hasard : 0,25


def test_entrees_presto_egales_a_la_normalisation_de_presto():
    """Même exemple, mêmes bandes dans le même ordre : l'écart avec Presto doit être nul."""
    pipeline = pytest.importorskip("presto.dataops.pipelines.s1_s2_era5_srtm")
    archive = Path(pipeline.__file__).parents[3] / "data" / "dw_144_mini_shard_44.tar"
    if not archive.exists():
        pytest.skip("exemple de Presto absent")
    with tarfile.open(archive) as t:                       # lu en mémoire, rien n'est extrait
        nom = sorted(n for n in t.getnames() if n.endswith("SRTM_2020_2021.npy"))[0]
        brut = np.load(io.BytesIO(t.extractfile(nom).read()))[:20, :12]

    assert [b for b in pipeline.BANDS if b != "B9"] == PRESTO
    attendu = pipeline.S1_S2_ERA5_SRTM.normalize(brut.copy())
    col = pipeline.BANDS.index
    for i, pixel in enumerate(brut):
        x, masque = entrees_presto(pixel[None, :, :2].astype("float32"),
                                   pixel[None][:, :, [col(b) for b in S2]].astype("float32"),
                                   pixel[:, [col("temperature_2m"), col("total_precipitation")]],
                                   pixel[:1, [col("elevation"), col("slope")]], avec_meteo=True)
        assert not masque.any()
        np.testing.assert_allclose(x[0], attendu[i], rtol=0, atol=1e-6)     # arrondi float32
