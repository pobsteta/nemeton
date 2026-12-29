"""Presto, lecture, mesures et tableaux, à partir des fichiers par massif."""
import json, os, warnings
from pathlib import Path

import numpy as np
import pandas as pd
import torch

from fonctions import entrees_presto, exactitude_equilibree, rmse, ic_par_massif, gain
from lecture import apprendre

ICI = Path(__file__).parent
D = Path(os.environ.get("ETUDE_DOSSIER", Path.home() / ".cache/nemetonplateforme/m378"))
NOMS = {"aef": "AlphaEarth", "presto_sans": "Presto sans météo", "presto_avec": "Presto avec météo",
        "temoin": "Témoin simple", "plancher": "Altitude et position seules"}
JUGEE = "presto_sans"


def embedding(d, encodeur, avec_meteo):
    x, m = entrees_presto(d["s1"], d["s2"], d["meteo"], d["relief"], avec_meteo)
    n = len(x)
    with torch.no_grad():
        e = encodeur(torch.from_numpy(x), dynamic_world=torch.full((n, 12), 9, dtype=torch.long),
                     latlons=torch.from_numpy(d["latlon"].astype("float32")),
                     mask=torch.from_numpy(m), month=0)
    return e.numpy()


def charger():
    from presto import Presto
    torch.set_num_threads(4)
    enc = Presto.load_pretrained().encoder.eval()
    massifs = pd.read_csv(ICI / "massifs.csv")
    lignes, X = [], {k: [] for k in NOMS}
    infos = []
    for m in massifs.itertuples():
        f = D / f"{m.id}.npz"
        if not f.exists():
            continue
        d = dict(np.load(f))
        n = len(d["essence"])
        vide = np.isnan(d["s2"][:, :, 0]).mean(axis=1)
        X["aef"].append(d["aef"])
        X["presto_avec"].append(embedding(d, enc, True))
        X["presto_sans"].append(embedding(d, enc, False))
        X["temoin"].append(d["temoin"])
        X["plancher"].append(np.column_stack([d["relief"][:, 0], d["latlon"]]))
        lignes.append(pd.DataFrame(dict(massif=m.id, camp=m.camp, essence=d["essence"],
                                        hauteur=d["hauteur"], part_mois_vides=vide)))
        temps = D / f"{m.id}.temps.json"
        infos.append(dict(id=m.id, pixels=n, part_mois_vides=round(float(vide.mean()), 3),
                          secondes=json.loads(temps.read_text())["total"] if temps.exists() else np.nan))
    return pd.concat(lignes, ignore_index=True), {k: np.vstack(v) for k, v in X.items()}, pd.DataFrame(infos), massifs


def evaluer(cible, t, X, melanger=False):
    """Apprend sur les massifs d'apprentissage, prédit sur ceux de contrôle."""
    appr, ctrl = (t.camp == "apprentissage").to_numpy(), (t.camp == "controle").to_numpy()
    if cible == "essence":
        haut = ~(t.hauteur < 5).to_numpy()
        n = t[appr & haut].groupby("essence").massif.nunique()
        garde = haut & t.essence.isin(n[n >= 2].index).to_numpy()
        y = t.essence.to_numpy()
    else:
        garde = np.isfinite(t.hauteur.to_numpy())
        y = t.hauteur.to_numpy()
    tr, te = appr & garde, ctrl & garde
    y_tr = np.random.default_rng(378).permutation(y[tr]) if melanger else y[tr]
    pred = {k: apprendre(cible, v[tr], y_tr, t.massif.to_numpy()[tr]).predict(v[te]) for k, v in X.items()}
    return y[tr], y[te], pred, t[te]


def tableau(entete, lignes):
    return "\n".join(["| " + " | ".join(entete) + " |", "|" + "---|" * len(entete)]
                     + ["| " + " | ".join(l) + " |" for l in lignes])


def rapport():
    warnings.filterwarnings("ignore")
    t, X, infos, massifs = charger()
    infos.to_csv(ICI / "par_massif.csv", index=False)
    scores, gains, preds, blocs, verdicts = [], [], [], [], []
    for cible in ("essence", "hauteur"):
        y_tr, y, pred, te = evaluer(cible, t, X)
        _, _, hasard, _ = evaluer(cible, t, X, melanger=True)
        score = exactitude_equilibree if cible == "essence" else rmse
        sens = 1 if cible == "essence" else -1
        tir = ic_par_massif(y, pred, te.massif.to_numpy(), score)
        vides = te.part_mois_vides.to_numpy()
        peu = vides <= np.median(vides)
        lignes = []
        for k, p in pred.items():
            autre = (float(np.mean(p == y)) if cible == "essence"
                     else float(1 - np.mean((p - y) ** 2) / np.var(y)))
            ic = np.percentile(tir[k], [2.5, 97.5])
            s = dict(cible=cible, methode=k, score=score(y, p), bas=ic[0], haut=ic[1], second=autre,
                     melange=score(y, hasard[k]), peu_de_vides=score(y[peu], p[peu]),
                     beaucoup_de_vides=score(y[~peu], p[~peu]))
            scores.append(s)
            f = lambda v: f"{v:.3f}" if cible == "essence" else f"{v:.2f}"
            lignes.append([NOMS[k], f"{f(s['score'])} [{f(ic[0])} ; {f(ic[1])}]", f"{autre:.3f}",
                           f(s["melange"]), f(s["peu_de_vides"]), f(s["beaucoup_de_vides"])])
        g_lignes, passe = [], {}
        for a in ("presto_sans", "presto_avec", "temoin"):
            for b in ("aef", "temoin", "plancher"):
                if a == b:
                    continue
                g = sens * (score(y, pred[a]) - score(y, pred[b]))
                bas, hautg = gain(tir, a, b, sens)
                passe[a, b] = (bas, hautg)
                gains.append(dict(cible=cible, de=a, sur=b, gain=g, bas=bas, haut=hautg))
                g_lignes.append([f"{NOMS[a]} sur {NOMS[b]}", f"{g:+.3f}", f"[{bas:+.3f} ; {hautg:+.3f}]"])
        retenu = passe[JUGEE, "aef"][0] > 0 and passe[JUGEE, "temoin"][0] > 0
        verdicts.append((cible, retenu, passe))
        preds.append(pd.DataFrame(dict(cible=cible, massif=te.massif, verite=y,
                                       part_mois_vides=vides.round(3), **pred)))
        titre = ("Essence — exactitude équilibrée (plus haut = mieux)" if cible == "essence"
                 else "Hauteur dominante — RMSE en m (plus bas = mieux)")
        tete = (f"{len(y_tr)} pixels d'apprentissage, {len(y)} de contrôle sur {te.massif.nunique()} massifs"
                + (f", {len(np.unique(y_tr))} classes apprises ({len(np.unique(y))} présentes au contrôle)."
                   if cible == "essence" else "."))
        blocs.append(f"## {titre}\n\n{tete}\n\n"
                     + tableau(["Entrée", "Score [IC 95 %]", "Exactitude brute" if cible == "essence" else "R²",
                                "Étiquettes mélangées", "Peu de mois vides", "Beaucoup de mois vides"], lignes)
                     + "\n\nGain (positif = le premier fait mieux), mêmes tirages de massifs :\n\n"
                     + tableau(["Comparaison", "Gain", "IC 95 %"], g_lignes))
        if cible == "essence":
            eff = pd.DataFrame({"classe": y, **{k: p == y for k, p in pred.items()}}).groupby("classe")
            blocs.append("Rappel par essence au contrôle :\n\n" + tableau(
                ["Essence", "Pixels"] + list(NOMS.values()),
                [[c, str(len(g))] + [f"{g[k].mean():.2f}" for k in NOMS] for c, g in eff]))
    pd.DataFrame(scores).round(4).to_csv(ICI / "resultats.csv", index=False)
    pd.DataFrame(gains).round(4).to_csv(ICI / "gains.csv", index=False)
    pd.concat(preds).to_csv(ICI / "predictions.csv", index=False, float_format="%.3f")
    reponse = []
    for cible, retenu, passe in verdicts:
        if retenu:
            r = "**Presto est retenu** : il dépasse AlphaEarth et le témoin, intervalle au-dessus de zéro"
        elif passe[JUGEE, "aef"][0] <= 0 and passe["temoin", "aef"][0] <= 0:
            r = "**Presto n'est pas retenu**, et le témoin ne dépasse pas non plus AlphaEarth : la règle fixée d'avance dit d'arrêter"
        else:
            r = "**Presto n'est pas retenu**"
        reponse.append(f"- **{cible.capitalize()}** : {r}.")
    nb = massifs.camp.value_counts()
    limites = (ICI / "limites.md").read_text() if (ICI / "limites.md").exists() else ""
    (ICI / "RAPPORT.md").write_text(
        "# Signature (*embedding*) mensuelle de la forêt : essence et hauteur (mission 378)\n\n## La réponse\n\n"
        + ((ICI / "reponse.md").read_text() + "\nApplication de la règle :\n\n" if (ICI / "reponse.md").exists() else "")
        + "\n".join(reponse) + "\n\n" + "\n\n".join(blocs)
        + f"\n\n## Coût mesuré\n\n{len(infos)} massifs ({nb.get('apprentissage', 0)} d'apprentissage, "
        f"{nb.get('controle', 0)} de contrôle tirés), {infos.pixels.sum()} pixels, "
        f"{infos.secondes.sum() / 3600:.1f} h de lecture des données (médiane {infos.secondes.median():.0f} s "
        f"par massif). Part des mois sans image Sentinel-2 claire : {np.average(infos.part_mois_vides, weights=infos.pixels):.1%} "
        f"(de {infos.part_mois_vides.min():.1%} à {infos.part_mois_vides.max():.1%} selon le massif).\n\n" + limites)
    print("\n".join(reponse))
