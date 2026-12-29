"""Fonctions pures du second temps : douze mois autour d'une date, écart en mois."""
import numpy as np


def mois_abs(date):
    """Rang du mois : janvier 2018 et février 2018 se suivent, décembre et janvier aussi."""
    return date.year * 12 + date.month - 1


def mois_lus(evenement, place):
    """Les douze mois lus, le mois de l'événement étant à la place `place` (0 à 11)."""
    return np.arange(evenement - place, evenement - place + 12)


def fenetre(fin):
    """Les douze mois qui finissent à `fin` : aucune image postérieure."""
    return np.arange(fin - 11, fin + 1)


def mensuel_abs(valeurs, mois, voulus, fn=np.nanmean):
    """(dates, bandes) + rang de mois de chaque date -> (len(voulus), bandes) ; NaN si rien."""
    mois = np.asarray(mois)
    sortie = np.full((len(voulus), valeurs.shape[1]), np.nan, "float32")
    for i, m in enumerate(voulus):
        sel = valeurs[mois == m]
        vu = np.isfinite(sel).any(axis=0)
        if vu.any():
            sortie[i, vu] = fn(sel[:, vu], axis=0)
    return sortie


def alerte(proba, seuil):
    """Place du premier mois dont la probabilité atteint le seuil, ou None."""
    k = np.flatnonzero(np.asarray(proba) >= seuil)
    return int(k[0]) if len(k) else None


def ecart(proba, seuil, place):
    """Écart en mois entre l'alerte et la date (négatif : trop tôt), ou None sans alerte."""
    a = alerte(proba, seuil)
    return None if a is None else a - place


def juste(proba, seuil, place, evenement):
    """1 si le point est bien traité : événement signalé à ±2 mois, intact sans alerte."""
    e = ecart(proba, seuil, place)
    return float(e is not None and abs(e) <= 2) if evenement else float(e is None)


def score_quand(justes, evenement):
    """Moyenne des deux parts : événements justes et intacts justes."""
    justes, evenement = np.asarray(justes, float), np.asarray(evenement, bool)
    return float(np.mean([justes[c].mean() for c in (evenement, ~evenement) if c.any()]))


def choisir_seuil(probas, places, evenement, grille=np.arange(0.05, 0.951, 0.01)):
    """Seuil de meilleur score, sur l'apprentissage seul (probas : points x 12)."""
    notes = [score_quand([juste(p, s, k, e) for p, k, e in zip(probas, places, evenement)], evenement)
             for s in grille]
    return float(grille[int(np.argmax(notes))])
