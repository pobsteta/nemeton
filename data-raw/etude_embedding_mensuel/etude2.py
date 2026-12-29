"""Second temps (voir PROTOCOLE-2.md) : coupes et dépérissement de DISFOR. Reprenable.

    export PYTHONPATH=<dépôt presto>:<ce dossier>
    python etude2.py points           # tirage (graine 389) -> points2.csv
    python etude2.py donnees [lieu]   # un fichier par lieu
    python etude2.py rapport          # Presto, lecture, mesures

Travail dans ~/.cache/nemetonplateforme/m389 (variable ETUDE_DOSSIER). DISFOR : labels.parquet,
samples.parquet (huggingface.co/datasets/JR-DIGITAL/DISFOR) et pixel_data.parquet.
"""
import json, os, sys, time, urllib.parse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

os.environ.setdefault("ETUDE_DOSSIER", str(Path.home() / ".cache/nemetonplateforme/m389"))

import numpy as np
import pandas as pd
import geopandas as gpd
import planetary_computer
import rasterio
from rasterio.warp import transform as reprojeter
from rasterio.windows import Window

from etude import catalogue, index_aef, lire_url
from fonctions2 import mois_abs, mois_lus

D = Path(os.environ["ETUDE_DOSSIER"])
ICI = Path(__file__).parent
GRAINE = 389
PIXELS = Path(os.environ.get("DISFOR_PIXELS", Path.home() / ".cache/nemetonplateforme/m375/disfor/pixel_data.parquet"))


def points():
    rng = np.random.default_rng(GRAINE)
    lab = pd.read_parquet(D / "disfor/labels.parquet")
    for c in ("start", "end"):
        lab[c] = pd.to_datetime(lab[c].astype(str), utc=True)
    lab = lab.sort_values(["sample_id", "start"])
    lab["avant"] = lab.groupby("sample_id")["label"].shift()
    lab["fin_avant"] = lab.groupby("sample_id")["end"].shift()
    s = gpd.read_parquet(D / "disfor/samples.parquet")
    pays = gpd.read_file(D / "disfor/ne.geojson")[["ADMIN", "geometry"]]
    s = gpd.sjoin(s, pays, predicate="within").drop_duplicates("sample_id")
    m = s.geometry.to_crs(3035)
    s["lieu"] = [f"{int(x // 20000)}_{int(y // 20000)}" for x, y in zip(m.x, m.y)]
    s["lon"], s["lat"] = s.geometry.x, s.geometry.y
    infos = s.set_index("sample_id")[["ADMIN", "lieu", "s2_tile", "lon", "lat"]]

    ev = lab[lab.label.isin([211, 231]) & lab.avant.isin([110, 121, 122])].drop_duplicates("sample_id")
    ev = ev.assign(precision=(ev.start - ev.fin_avant).dt.days)
    ev = ev[ev.start.dt.year.between(2018, 2024) & (ev.precision <= 62)]
    ev = ev.join(infos, on="sample_id", how="inner").sample(frac=1, random_state=GRAINE)
    ev["cible"] = np.where(ev.label == 211, "coupe", "deperissement")
    ev = ev[ev.groupby(["cible", "lieu"]).cumcount() < np.where(ev.cible == "coupe", 3, 8)]
    ev = pd.concat([ev[ev.cible == "coupe"].head(250), ev[ev.cible != "coupe"]])

    sains = lab[lab.label == 110].join(infos, on="sample_id", how="inner")
    pris, lignes = set(ev.sample_id), []
    for e in ev.itertuples():
        an = e.start.year
        c = sains[(sains.start <= pd.Timestamp(f"{an}-02-01", tz="UTC"))
                  & (sains.end >= pd.Timestamp(f"{an}-11-30", tz="UTC")) & ~sains.sample_id.isin(pris)]
        for champ in ("lieu", "s2_tile", "ADMIN"):
            d = c[c[champ] == getattr(e, champ)]
            if len(d):
                break
        else:
            continue
        t = d.iloc[rng.integers(len(d))]
        pris.add(t.sample_id)
        commun = dict(cible=e.cible, date=e.start.date(), precision=int(e.precision), paire=int(e.sample_id),
                      place=int(rng.integers(3, 9)))
        for p, evenement in ((e, 1), (t, 0)):
            lignes.append(dict(sample_id=int(p.sample_id), evenement=evenement, pays=p.ADMIN, lieu=p.lieu,
                               lon=round(p.lon, 5), lat=round(p.lat, 5), **commun))
    x = pd.DataFrame(lignes)
    lieux = x.drop_duplicates("lieu")[["lieu", "pays"]].sort_values("lieu")
    camp = {}
    for _, g in lieux.groupby("pays"):
        ordre = rng.permutation(g.lieu.to_numpy())
        debut = int(rng.integers(2))
        camp.update({l: ("apprentissage" if (i + debut) % 2 == 0 else "controle") for i, l in enumerate(ordre)})
    x["camp"] = x.lieu.map(camp)
    x.to_csv(ICI / "points2.csv", index=False)
    print(x.groupby(["cible", "camp", "evenement"]).agg(n=("sample_id", "size"), lieux=("lieu", "nunique"),
                                                        pays=("pays", "nunique")))


def bornes(p):
    """Premier et dernier rang de mois à lire pour un point (année civile et douze mois glissants)."""
    d = pd.Timestamp(p.date)
    lus = mois_lus(mois_abs(d), p.place)
    return min(lus[0] - 12, d.year * 12), max(lus[-1], d.year * 12 + 11)


def jour(rang):
    return f"{rang // 12}-{rang % 12 + 1:02d}-01"


def chercher(bbox, debut, fin):
    for essai in range(4):
        try:
            return list(catalogue().search(collections=["sentinel-1-rtc"], bbox=bbox,
                                           datetime=f"{jour(debut)}/{jour(fin + 1)}").items())
        except Exception:
            if essai == 3:
                raise
            time.sleep(10 * 2 ** essai)


def lire_points(href, lon, lat):
    """Valeur du pixel à chaque point d'un COG (NaN hors image ou sans donnée)."""
    with rasterio.open(href) as src:
        xs, ys = reprojeter("EPSG:4326", src.crs, list(lon), list(lat))
        v = np.full(len(lon), np.nan, "float32")
        for i, (x, y) in enumerate(zip(xs, ys)):
            lig, col = src.index(x, y)
            if 0 <= lig < src.height and 0 <= col < src.width:
                a = src.read(1, window=Window(col, lig, 1, 1))[0, 0]
                if a > 0:
                    v[i] = a
    return v


def radar(g):
    """{colonne : (rang de mois, vv, vh)} : un seul sens d'orbite, 2 passages par mois au plus."""
    debut = min(bornes(p)[0] for p in g.itertuples())
    fin = max(bornes(p)[1] for p in g.itertuples())
    voulus = set()
    for p in g.itertuples():
        voulus.update(range(bornes(p)[0], bornes(p)[1] + 1))
    bbox = [g.lon.min() - 0.001, g.lat.min() - 0.001, g.lon.max() + 0.001, g.lat.max() + 0.001]
    items = [i for i in chercher(bbox, debut, fin) if "vv" in i.assets and "vh" in i.assets
             and mois_abs(i.datetime) in voulus]
    sens = pd.Series([i.properties.get("sat:orbit_state") for i in items]).mode().iloc[0]
    dates = {}
    for i in items:
        if i.properties.get("sat:orbit_state") == sens:
            dates.setdefault((i.datetime.date(), i.properties.get("sat:relative_orbit")), []).append(i)
    mois = {}
    for (d, _), its in sorted(dates.items(), key=lambda kv: kv[0][0]):
        mois.setdefault(mois_abs(d), []).append(its)
    choisis = [(m, l[k]) for m, l in mois.items()
               for k in np.unique(np.linspace(0, len(l) - 1, min(2, len(l))).astype(int))]

    def une(c):
        m, its = c
        v = np.full((len(g), 2), np.nan, "float32")
        for it in its:
            for j, b in enumerate(("vv", "vh")):
                trous = np.isnan(v[:, j])
                if trous.any():
                    try:
                        v[trous, j] = lire_points(planetary_computer.sign(it.assets[b].href),
                                                  g.lon[trous], g.lat[trous])
                    except Exception:
                        pass
        return m, v

    with ThreadPoolExecutor(12) as pool:
        lus = list(pool.map(une, choisis))
    return np.array([m for m, _ in lus]), np.stack([v for _, v in lus], axis=1), sens


def relief(g):
    """(points, 2) : altitude (m) et pente (degrés), Copernicus 30 m."""
    bbox = [g.lon.min() - 0.01, g.lat.min() - 0.01, g.lon.max() + 0.01, g.lat.max() + 0.01]
    out = np.full((len(g), 2), np.nan, "float32")
    for it in catalogue().search(collections=["cop-dem-glo-30"], bbox=bbox).items():
        with rasterio.open(it.assets["data"].href) as src:
            for i, (x, y) in enumerate(zip(g.lon, g.lat)):
                lig, col = src.index(x, y)
                if np.isnan(out[i, 0]) and 0 < lig < src.height - 1 and 0 < col < src.width - 1:
                    a = src.read(1, window=Window(col - 1, lig - 1, 3, 3)).astype("float32")
                    dx = src.res[0] * 111320 * np.cos(np.radians(y))
                    gy, gx = np.gradient(a)
                    out[i] = a[1, 1], np.degrees(np.arctan(np.hypot(gx[1, 1] / dx, gy[1, 1] / (src.res[1] * 111320))))
    return out


def meteo(lat, lon, debut, fin):
    """(rangs de mois, (n, 2)) : température moyenne (K) et pluie journalière moyenne (m), ERA5."""
    q = dict(latitude=f"{lat:.2f}", longitude=f"{lon:.2f}", start_date=jour(debut),
             end_date=str(pd.Timestamp(jour(fin + 1)).date() - pd.Timedelta(days=1)),
             daily="temperature_2m_mean,precipitation_sum", models="era5_seamless")
    t = pd.DataFrame(json.loads(lire_url(
        "https://archive-api.open-meteo.com/v1/archive?" + urllib.parse.urlencode(q), essais=7))["daily"])
    d = pd.to_datetime(t.pop("time"))
    g = t.groupby((d.dt.year * 12 + d.dt.month - 1).to_numpy()).mean()
    return g.index.to_numpy(), np.stack([g.temperature_2m_mean + 273.15, g.precipitation_sum / 1000],
                                        axis=1).astype("float32")


def alphaearth(g, ix):
    annees = pd.to_datetime(g.date).dt.year.to_numpy()

    def une(i):
        lon, lat, an = g.lon[i], g.lat[i], annees[i]
        cand = ix[(ix.year == an) & (ix.wgs84_west <= lon) & (ix.wgs84_east >= lon)
                  & (ix.wgs84_south <= lat) & (ix.wgs84_north >= lat)]
        for _, t in cand.iterrows():
            chemin = str(t.path).replace("s3://", "/vsicurl/https://data.source.coop/").replace(
                "us-west-2.opendata.source.coop/", "")
            with rasterio.open(chemin) as src:
                xs, ys = reprojeter("EPSG:4326", src.crs, [lon], [lat])
                col, lig = (int(np.floor(v)) for v in ~src.transform * (xs[0], ys[0]))
                if 0 <= col < src.width and 0 <= lig < src.height:
                    a = src.read(window=Window(col, lig, 1, 1))[:, 0, 0].astype("float32")
                    if a[0] != -128:
                        return (a / 127.5) ** 2 * np.sign(a)
        return np.full(64, np.nan, "float32")

    with ThreadPoolExecutor(8) as pool:
        return np.stack(list(pool.map(une, range(len(g)))))


def donnees(lieu, g, ix):
    f = D / "lieux" / f"{lieu}.npz"
    if f.exists():
        return
    t0 = time.time()
    g = g.reset_index(drop=True)
    debut = min(bornes(p)[0] for p in g.itertuples())
    fin = max(bornes(p)[1] for p in g.itertuples())
    aef = alphaearth(g, ix)
    z = relief(g)
    mmet, met = meteo(g.lat.mean(), g.lon.mean(), debut, fin)
    mois1, s1, sens = radar(g)
    tmp = f.with_suffix(".tmp.npz")
    np.savez_compressed(tmp, sample_id=g.sample_id, paire=g.paire, aef=aef, relief=z, mois_meteo=mmet,
                        meteo=met, mois_s1=mois1, s1=s1)
    tmp.rename(f)
    print(lieu, len(g), "points", len(mois1), "passages", sens, round(time.time() - t0, 1), "s", flush=True)


if __name__ == "__main__":
    etape, reste = sys.argv[1], sys.argv[2:]
    if etape == "points":
        points()
    elif etape == "donnees":
        os.environ.update(GDAL_HTTP_TIMEOUT="60")
        (D / "lieux").mkdir(exist_ok=True)
        x = pd.read_csv(ICI / "points2.csv")
        ix = index_aef()
        lieux = [l for l in x.lieu.unique() if not reste or l in reste]
        def un(lieu):
            try:
                donnees(lieu, x[x.lieu == lieu], ix)
            except Exception as e:
                print(lieu, "ÉCHEC", type(e).__name__, str(e).split("?")[0][:200], flush=True)

        with ThreadPoolExecutor(2) as pool:                      # deux lieux à la fois
            for i, _ in enumerate(pool.map(un, lieux)):
                (D / "etat.txt").write_text(f"données : {i + 1}/{len(lieux)} lieux vus\n")
    else:
        from rapport2 import rapport
        rapport()
