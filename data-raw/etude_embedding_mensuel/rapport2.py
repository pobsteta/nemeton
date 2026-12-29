"""Second temps : Presto, lecture, mesures. Écrit predictions2.csv, gains2.csv et resultats2.md."""
import numpy as np
import pandas as pd
import torch
from sklearn.base import clone
from sklearn.model_selection import GroupKFold

from etude2 import D, GRAINE, ICI, PIXELS
from fonctions import S2, en_db, entrees_presto, exactitude_equilibree, gain, ic_par_massif, indices, mensuel
from fonctions2 import (choisir_seuil, ecart, fenetre, juste, mensuel_abs, mois_abs, mois_lus, score_quand)
from lecture import apprendre

NOMS = {"aef": "AlphaEarth", "presto_sans": "Presto sans météo", "presto_avec": "Presto avec météo",
        "indices": "Indices mensuels", "plancher": "Altitude et position seules"}
JUGEE = "presto_sans"
BANDES = ["B02", "B03", "B04", "B05", "B06", "B07", "B08", "B8A", "B11", "B12"]
assert len(BANDES) == len(S2)


def charger():
    x = pd.read_csv(ICI / "points2.csv")
    pix = pd.read_parquet(PIXELS)
    pix = pix[pix.sample_id.isin(x.sample_id) & pix.SCL.isin([4, 5, 7])]
    d = pd.to_datetime(pix.timestamps)
    pix = pix.assign(mois=(d.dt.year * 12 + d.dt.month - 1).to_numpy())
    s2 = {i: (g.mois.to_numpy(), g[BANDES].to_numpy("float32")) for i, g in pix.groupby("sample_id")}
    lieux = {}
    for f in (D / "lieux").glob("*.npz"):
        if not f.name.endswith(".tmp.npz"):
            z = dict(np.load(f))
            for i, s in enumerate(z["sample_id"]):
                lieux[int(s)] = (z, i)
    avant = len(x)
    x = x[x.sample_id.isin(lieux) & x.sample_id.isin(s2)].reset_index(drop=True)
    print(f"{len(x)} points lus sur {avant}")
    pts = []
    for p in x.itertuples():
        z, i = lieux[p.sample_id]
        mois, v = s2[p.sample_id]
        v = np.where(v == 0, np.nan, v)
        pts.append(dict(mois2=mois, s2=v, ind=indices(v), mois1=z["mois_s1"], s1=z["s1"][i], mmet=z["mois_meteo"],
                        meteo=z["meteo"], relief=z["relief"][i], aef=z["aef"][i], latlon=[p.lat, p.lon]))
    return x, pts, avant


def entrees(q, voulus, avec):
    s2 = mensuel_abs(q["s2"], q["mois2"], voulus, np.nanmedian)
    s1 = en_db(mensuel_abs(q["s1"], q["mois1"], voulus))
    met = mensuel_abs(q["meteo"], q["mmet"], voulus)
    return entrees_presto(s1[None], s2[None], met, q["relief"][None], avec)


def signatures(enc, pts, fenetres, avec):
    """fenetres : liste de (numéro du point, douze rangs de mois)."""
    e = [entrees(pts[i], f, avec) for i, f in fenetres]
    x, m = (torch.from_numpy(np.concatenate([a[j] for a in e])) for j in (0, 1))
    latlon = torch.tensor(np.array([pts[i]["latlon"] for i, _ in fenetres]), dtype=torch.float32)
    depart = torch.tensor([int(f[0]) % 12 for _, f in fenetres])
    out = []
    with torch.no_grad():
        for k in range(0, len(x), 512):
            s = slice(k, k + 512)
            out.append(enc(x[s], dynamic_world=torch.full((len(x[s]), 12), 9, dtype=torch.long),
                           latlons=latlon[s], mask=m[s], month=depart[s]).numpy())
    return np.concatenate(out)


def annuelles(enc, x, pts):
    annee = [np.arange(12) + pd.Timestamp(d).year * 12 for d in x.date]
    fen = list(enumerate(annee))
    temoin = []
    for q, mois in zip(pts, annee):
        db = en_db(q["s1"])
        temoin.append(np.concatenate([mensuel_abs(q["ind"], q["mois2"], mois),
                                      mensuel_abs(q["ind"], q["mois2"], mois, np.nanstd),
                                      mensuel_abs(db, q["mois1"], mois),
                                      mensuel_abs(db, q["mois1"], mois, np.nanstd)], axis=1).ravel())
    return {"aef": np.stack([q["aef"] for q in pts]), "presto_sans": signatures(enc, pts, fen, False),
            "presto_avec": signatures(enc, pts, fen, True), "indices": np.stack(temoin),
            "plancher": np.array([[q["relief"][0], *q["latlon"]] for q in pts])}


def mensuelles(enc, x, pts):
    """{entrée : (points, 12 mois lus, valeurs)} ; au mois m, rien après m."""
    lus = [mois_lus(mois_abs(pd.Timestamp(p.date)), p.place) for p in x.itertuples()]
    fen = [(i, fenetre(m)) for i, l in enumerate(lus) for m in l]
    out = {k: signatures(enc, pts, fen, a).reshape(len(x), 12, -1)
           for k, a in (("presto_sans", False), ("presto_avec", True))}
    temoin = []
    for q, l in zip(pts, lus):
        v = [np.concatenate([mensuel_abs(q["ind"], q["mois2"], m, np.nanmedian),
                             en_db(mensuel_abs(q["s1"], q["mois1"], m))], axis=1) for m in (l, l - 12)]
        temoin.append(np.concatenate([v[0], v[0] - v[1]], axis=1))
    out["indices"] = np.stack(temoin)
    return out


def quoi(x, X, melanger=False):
    appr = (x.camp == "apprentissage").to_numpy()
    y = x.evenement.to_numpy().copy()
    if melanger:
        y[appr] = np.random.default_rng(GRAINE).permutation(y[appr])
    return {k: apprendre("essence", v[appr], y[appr], x.lieu[appr]).predict(v[~appr]) for k, v in X.items()}


def quand(x, X):
    """{entrée : (justes, écarts)} sur les lieux de contrôle."""
    appr = np.flatnonzero(x.camp == "apprentissage")
    ctrl = np.flatnonzero(x.camp == "controle")
    ev, places = x.evenement.to_numpy().astype(bool), x.place.to_numpy()
    d = np.arange(12)[None] - places[:, None]
    y = (ev[:, None] & (d >= 0)).astype(int)
    garde = ~ev[:, None] | (d <= 5)
    groupes = np.repeat(x.lieu.to_numpy()[:, None], 12, axis=1)
    sorties = {}
    for k, v in X.items():
        modele = apprendre("essence", v[appr][garde[appr]], y[appr][garde[appr]], groupes[appr][garde[appr]])
        croise = np.zeros((len(appr), 12))
        for a, b in GroupKFold(5).split(appr, groups=x.lieu.to_numpy()[appr]):
            i = appr[a]
            m = clone(modele).fit(v[i][garde[i]], y[i][garde[i]])
            croise[b] = m.predict_proba(v[appr[b]].reshape(len(b) * 12, -1))[:, 1].reshape(len(b), 12)
        seuil = choisir_seuil(croise, places[appr], ev[appr])
        pr = modele.predict_proba(v[ctrl].reshape(len(ctrl) * 12, -1))[:, 1].reshape(len(ctrl), 12)
        j = np.array([juste(p, seuil, places[i], ev[i]) for p, i in zip(pr, ctrl)])
        e = np.array([np.nan if (r := ecart(p, seuil, places[i])) is None else r for p, i in zip(pr, ctrl)])
        sorties[k] = (j, e, seuil)
    return sorties


def juger(titre, cible, c, preds, score, y, lignes, gains):
    t = ic_par_massif(y, preds, c.lieu, score, graine=GRAINE)
    lignes += [f"\n### {titre}\n",
               f"{int(c.evenement.sum())} événements, {int((c.evenement == 0).sum())} intacts, "
               f"{c.lieu.nunique()} lieux de contrôle, {c.pays.nunique()} pays.\n",
               "| Entrée | Score | Intervalle 95 % |", "|---|---|---|"]
    for k, p in preds.items():
        b, h = np.percentile(t[k], [2.5, 97.5])
        lignes.append(f"| {NOMS[k]} | {score(y, p):.3f} | {b:.3f} à {h:.3f} |")
    lignes += ["", "| Gain de Presto sans météo sur | Gain | Intervalle 95 % |", "|---|---|---|"]
    for k in preds:
        if k != JUGEE:
            b, h = gain(t, JUGEE, k)
            g = score(y, preds[JUGEE]) - score(y, preds[k])
            lignes.append(f"| {NOMS[k]} | {g:+.3f} | {b:+.3f} à {h:+.3f} |")
            gains.append(dict(cible=cible, question=titre, contre=k, gain=g, bas=b, haut=h,
                              lieux=c.lieu.nunique(), pays=c.pays.nunique()))
    if c.lieu.nunique() < 10 or c.pays.nunique() < 2:
        lignes.append("\n**Indicatif, sans verdict.**")


def rapport():
    from presto import Presto
    torch.set_num_threads(4)
    enc = Presto.load_pretrained().encoder.eval()
    x, pts, prevus = charger()
    lignes, gains, sorties = [f"# Chiffres du second temps\n\n{len(x)} points lus sur {prevus} tirés."], [], []
    annee, mensuel_ = annuelles(enc, x, pts), mensuelles(enc, x, pts)
    for cible in ("coupe", "deperissement"):
        k = np.flatnonzero(x.cible == cible)
        c = x.iloc[k].reset_index(drop=True)
        X = {n: v[k] for n, v in annee.items()}
        ctrl = (c.camp == "controle").to_numpy()
        preds = quoi(c, X)
        juger(f"{cible} : quoi (exactitude équilibrée)", cible, c[ctrl], preds, exactitude_equilibree,
              c.evenement[ctrl].to_numpy(), lignes, gains)
        hasard = {n: round(exactitude_equilibree(c.evenement[ctrl], p), 3) for n, p in quoi(c, X, True).items()}
        lignes.append(f"\nContre-épreuve, étiquettes mélangées : {hasard}")
        s = c[ctrl][["sample_id", "cible", "lieu", "pays", "evenement"]].assign(**{f"quoi_{n}": p for n, p in preds.items()})

        fin = (c.precision <= 31).to_numpy()
        c2 = c[fin].reset_index(drop=True)
        sq = quand(c2, {n: v[k][fin] for n, v in mensuel_.items()})
        t = c2[c2.camp == "controle"].reset_index(drop=True)
        juger(f"{cible} : quand (score à ±2 mois)", cible, t, {n: v[0] for n, v in sq.items()},
              lambda y, p: score_quand(p, y), t.evenement.to_numpy(), lignes, gains)
        lignes += ["", "| Entrée | Seuil | ±1 mois | ±2 mois | Écart médian | Trop tôt (< 0) | Manqués | Intacts en fausse alerte |",
                   "|---|---|---|---|---|---|---|---|"]
        ev = t.evenement.to_numpy().astype(bool)
        for n, (j, e, seuil) in sq.items():
            a = e[ev]
            lignes.append(f"| {NOMS[n]} | {seuil:.2f} | {np.mean(np.abs(a) <= 1):.2f} | {np.mean(np.abs(a) <= 2):.2f} | "
                          f"{np.nanmedian(a) if np.isfinite(a).any() else float('nan'):+.0f} | {np.mean(a < 0):.2f} | "
                          f"{np.isnan(a).mean():.2f} | {np.isfinite(e[~ev]).mean():.2f} |")
            s = s.merge(pd.DataFrame({"sample_id": t.sample_id, f"ecart_{n}": e, f"juste_{n}": j}), how="left")
        sorties.append(s)
    pd.concat(sorties).to_csv(ICI / "predictions2.csv", index=False)
    pd.DataFrame(gains).to_csv(ICI / "gains2.csv", index=False)
    (ICI / "resultats2.md").write_text("\n".join(lignes) + "\n")
    print("\n".join(lignes))
