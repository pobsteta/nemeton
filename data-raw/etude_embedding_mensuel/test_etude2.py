"""Tests sur données fabriquées : python -m pytest data-raw/etude_embedding_mensuel/test_etude2.py"""
from datetime import date

import numpy as np

from fonctions2 import (alerte, choisir_seuil, ecart, fenetre, juste, mensuel_abs, mois_abs, mois_lus,
                        score_quand)


def test_douze_mois_autour_d_une_date():
    e = mois_abs(date(2020, 2, 14))
    assert mois_abs(date(2019, 12, 31)) + 2 == e
    m = mois_lus(e, 4)
    assert len(m) == 12 and m[4] == e and m[0] == mois_abs(date(2019, 10, 1))
    f = fenetre(m[0])
    assert len(f) == 12 and f[-1] == m[0] and f[0] == mois_abs(date(2018, 11, 1))   # rien après


def test_mensuel_range_chaque_date_dans_son_mois():
    mois = [mois_abs(date(2019, 12, 30)), mois_abs(date(2020, 1, 2)), mois_abs(date(2020, 1, 20))]
    v = np.array([[1.0], [2.0], [4.0]], "float32")
    s = mensuel_abs(v, mois, np.arange(mois[0], mois[0] + 3))
    assert s[0, 0] == 1 and s[1, 0] == 3 and np.isnan(s[2, 0])


def test_ecart_en_mois():
    p = np.zeros(12)
    p[7] = 0.9
    assert ecart(p, 0.5, 5) == 2 and ecart(p, 0.5, 9) == -2
    assert alerte(p, 0.95) is None and ecart(p, 0.95, 5) is None
    assert juste(p, 0.5, 5, True) == 1 and juste(p, 0.5, 4, True) == 0
    assert juste(p, 0.5, 5, False) == 0 and juste(p, 0.95, 5, False) == 1
    assert score_quand([1, 0, 1, 1], [True, True, False, False]) == 0.75


def test_seuil_entre_intacts_et_evenements():
    ev = np.r_[np.full(12, 0.2), np.full(12, 0.2)].reshape(2, 12)
    ev[0, 5:] = 0.8
    s = choisir_seuil(ev, [5, 5], [True, False])
    assert 0.2 < s <= 0.8
