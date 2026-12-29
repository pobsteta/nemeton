"""Étude de l'embedding mensuel, premier temps (voir PROTOCOLE.md). Tout est reprenable.

    export PYTHONPATH=<dépôt presto>
    python etude.py massifs            # tirage au sort (graine 378)
    python etude.py donnees [id ...]   # un fichier par massif
    python etude.py rapport            # Presto, lecture, mesures, RAPPORT.md

Travail dans ~/.cache/nemetonplateforme/m378 (variable ETUDE_DOSSIER).
"""
import io, json, os, sys, time, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
import pandas as pd
import geopandas as gpd
import planetary_computer
import pystac_client
import rasterio
from rasterio.enums import Resampling
from rasterio.features import rasterize
from rasterio.transform import from_origin
from rasterio.vrt import WarpedVRT
from rasterio.windows import Window
from shapely.geometry import Point, box

from fonctions import S2, en_db, mensuel, reflectance, indices

D = Path(os.environ.get("ETUDE_DOSSIER", Path.home() / ".cache/nemetonplateforme/m378"))
ICI = Path(__file__).parent
GRAINE, COTE, RES = 378, 256, 10
WFS = "https://data.geopf.fr/wfs/ows"
os.environ.update(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR", GDAL_HTTP_MAX_RETRY="4",
                  GDAL_HTTP_RETRY_DELAY="2", GDAL_HTTP_TIMEOUT="90")


def lire_url(url, essais=4):
    for essai in range(essais):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "etude-forestiere"})
            return urllib.request.urlopen(req, timeout=180).read()
        except Exception:
            if essai == essais - 1:
                raise
            time.sleep(5 * 2 ** essai)


def wfs(couche, bbox=None, epsg=2154):
    q = dict(SERVICE="WFS", VERSION="2.0.0", REQUEST="GetFeature", TYPENAMES=couche,
             OUTPUTFORMAT="application/json", SRSNAME=f"EPSG:{epsg}", COUNT=5000)
    if bbox is not None:
        q["BBOX"] = ",".join(f"{v:.0f}" for v in bbox) + f",urn:ogc:def:crs:EPSG::{epsg}"
    j = json.loads(lire_url(WFS + "?" + urllib.parse.urlencode(q)))
    if not j["features"]:
        return gpd.GeoDataFrame(geometry=[], crs=epsg)
    return gpd.GeoDataFrame.from_features(j["features"], crs=epsg)


# Peuplements purs de la BD Forêt V2 (code TFV) -> classe.
CLASSES = {"FF1G01-01": "Chênes décidus", "FF1-06-06": "Chênes sempervirents", "FF1-09-09": "Hêtre",
           "FF1-10-10": "Châtaignier", "FF1-14-14": "Robinier", "FF2-51-51": "Pin maritime",
           "FF2-52-52": "Pin sylvestre", "FF2G53-53": "Pin laricio ou noir", "FF2-57-57": "Pin d'Alep",
           "FF2G58-58": "Pin à crochets ou cembro", "FF2G61-61": "Sapin ou épicéa",
           "FF2-63-63": "Mélèze", "FF2-64-64": "Douglas"}


def purs(bbox):
    g = wfs("LANDCOVER.FORESTINVENTORY.V2:formation_vegetale", bbox)
    if len(g):
        g["classe"] = g["code_tfv"].map(CLASSES)
        g = g[g["classe"].notna()]
        g = gpd.clip(g, box(*bbox))
    return g


def massifs():
    regions = wfs("ADMINEXPRESS-COG.LATEST:region", epsg=2154)
    regions = regions[~regions["code_insee"].astype(str).isin(["01", "02", "03", "04", "06", "94"])]
    noms = sorted(regions["code_insee"].astype(str))
    rng = np.random.default_rng(GRAINE)
    ordre = rng.permutation(noms)
    camp = {r: ("apprentissage" if i < len(ordre) // 2 else "controle") for i, r in enumerate(ordre)}
    voulu = {"apprentissage": 16, "controle": 12}
    pris, essais = [], 0
    x0, y0, x1, y1 = regions.total_bounds
    cote = COTE * RES
    while any(sum(m["camp"] == c for m in pris) < n for c, n in voulu.items()) and essais < 6000:
        essais += 1
        x = np.floor(rng.uniform(x0, x1) / RES) * RES
        y = np.floor(rng.uniform(y0, y1) / RES) * RES
        r = regions[regions.contains(Point(x + cote / 2, y + cote / 2))]
        if not len(r):
            continue
        region = str(r["code_insee"].iloc[0])
        c = camp[region]
        if sum(m["camp"] == c for m in pris) >= voulu[c]:
            continue
        bbox = (x, y, x + cote, y + cote)
        try:
            g = purs(bbox)
            if not len(g) or g.area.sum() < 100e4:
                continue
            meta = wfs("IGNF_LIDAR-HD_METADONNEE:metadata", bbox)
        except Exception as e:
            print("essai", essais, type(e).__name__, flush=True)
            continue
        if not len(meta) or meta.union_all().intersection(box(*bbox)).area < 0.95 * cote ** 2:
            continue
        an = int(meta["date_fin_acquisition"].astype(str).str[:4].mode().iloc[0])
        if not 2021 <= an <= 2024:
            continue
        pris.append(dict(id=f"m{len(pris):02d}", camp=c, region=region, x=int(x), y=int(y), annee=an,
                         ha_purs=round(g.area.sum() / 1e4)))
        print(essais, pris[-1], flush=True)
    pd.DataFrame(pris).to_csv(ICI / "massifs.csv", index=False)


def pixels(m, rng):
    """Jusqu'à 200 pixels de peuplements purs rognés de 20 m, à parts égales entre essences."""
    tr = from_origin(m.x, m.y + COTE * RES, RES, RES)
    g = purs((m.x, m.y, m.x + COTE * RES, m.y + COTE * RES))
    g = g.assign(geometry=g.buffer(-20))
    g = g[~g.is_empty]
    classes = sorted(g["classe"].unique())
    grille = rasterize(((geom, classes.index(c) + 1) for geom, c in zip(g.geometry, g["classe"])),
                       out_shape=(COTE, COTE), transform=tr, dtype="uint8")
    places = {c: rng.permutation(np.flatnonzero(grille.ravel() == i + 1)) for i, c in enumerate(classes)}
    quota = {c: 0 for c in classes}
    reste = 200
    while reste and any(quota[c] < len(places[c]) for c in classes):
        for c in classes:
            if reste and quota[c] < len(places[c]):
                quota[c] += 1
                reste -= 1
    lin = np.concatenate([places[c][:quota[c]] for c in classes])
    noms = np.concatenate([[c] * quota[c] for c in classes])
    lig, col = np.divmod(lin, COTE)
    return tr, lig, col, noms


def hauteur(m, lig, col):
    """95e centile du MNH LiDAR HD (lu à 1 m) dans chaque pixel de 10 m."""
    cote = COTE * RES
    q = dict(SERVICE="WMS", VERSION="1.3.0", REQUEST="GetMap", STYLES="", CRS="EPSG:2154",
             LAYERS="IGNF_LIDAR-HD_MNH_ELEVATION.ELEVATIONGRIDCOVERAGE.LAMB93", FORMAT="image/geotiff",
             BBOX=f"{m.x},{m.y},{m.x + cote},{m.y + cote}", WIDTH=cote, HEIGHT=cote)
    with rasterio.open(io.BytesIO(lire_url("https://data.geopf.fr/wms-r/wms?" + urllib.parse.urlencode(q)))) as s:
        a = s.read(1).astype("float32")
    a[(a < -5) | (a > 80)] = np.nan
    blocs = a.reshape(COTE, 10, COTE, 10).transpose(0, 2, 1, 3).reshape(COTE, COTE, 100)
    v = blocs[lig, col]
    plein = np.isfinite(v).mean(axis=1) >= 0.9
    h = np.full(len(lig), np.nan, "float32")
    h[plein] = np.nanpercentile(v[plein], 95, axis=1)
    return h


def sur_grille(href, tr, reechantillonnage=Resampling.bilinear):
    with rasterio.open(href) as src, WarpedVRT(src, crs="EPSG:2154", transform=tr, width=COTE,
                                               height=COTE, resampling=reechantillonnage) as v:
        return v.read(1)


def catalogue():
    return pystac_client.Client.open("https://planetarycomputer.microsoft.com/api/stac/v1",
                                     modifier=planetary_computer.sign_inplace)


def chercher(collection, bbox4326, annee, **plus):
    for essai in range(4):
        try:
            return list(catalogue().search(collections=[collection], bbox=bbox4326,
                                           datetime=f"{annee}-01-01/{annee}-12-31", **plus).items())
        except Exception:
            if essai == 3:
                raise
            time.sleep(10 * 2 ** essai)


def lire_date(items, bandes, tr, lig, col, methodes):
    """Une date : mosaïque des items aux pixels ; None si tout manque."""
    out = np.zeros((len(lig), len(bandes)), "float32")
    for it in items:
        for j, b in enumerate(bandes):
            trous = out[:, j] == 0
            if not trous.any():
                continue
            try:
                v = sur_grille(planetary_computer.sign(it.assets[b].href), tr, methodes.get(b, Resampling.bilinear))
            except Exception:
                return None
            out[trous, j] = v[lig[trous], col[trous]]
    return out


def sentinel2(m, bbox4326, tr, lig, col):
    items = chercher("sentinel-2-l2a", bbox4326, m.annee, query={"eo:cloud_cover": {"lt": 80}})
    dates = {}
    for it in sorted(items, key=lambda i: i.properties["eo:cloud_cover"]):
        dates.setdefault(it.datetime.date(), []).append(it)
    # Au plus 5 dates par mois, les moins nuageuses.
    par_mois = {}
    for d, its in sorted(dates.items(), key=lambda kv: kv[1][0].properties["eo:cloud_cover"]):
        if len(par_mois.setdefault(d.month, [])) < 5:
            par_mois[d.month].append(its)

    def une(its):
        scl = lire_date(its, ["SCL"], tr, lig, col, {"SCL": Resampling.nearest})
        if scl is None:
            return None
        clair = np.isin(scl[:, 0], [4, 5, 7])
        if clair.mean() < 0.02:
            return None
        v = lire_date(its, ["B02", "B03", "B04", "B05", "B06", "B07", "B08", "B8A", "B11", "B12"],
                      tr, lig, col, {})
        if v is None:
            return None
        v = reflectance(v, its[0].properties.get("s2:processing_baseline", "05.00"))
        v[~clair] = np.nan
        return its[0].datetime.month, v

    with ThreadPoolExecutor(4) as pool:
        lus = [r for r in pool.map(une, [x for l in par_mois.values() for x in l]) if r]
    return np.stack([v for _, v in lus]), np.array([mo for mo, _ in lus])


def sentinel1(m, bbox4326, tr, lig, col):
    items = chercher("sentinel-1-rtc", bbox4326, m.annee)
    dates = {}
    for it in items:
        if "vv" in it.assets and "vh" in it.assets:
            dates.setdefault((it.datetime.date(), it.properties.get("sat:relative_orbit")), []).append(it)
    par_mois = {}
    for (d, orb), its in sorted(dates.items(), key=lambda kv: kv[0][0]):
        par_mois.setdefault(d.month, []).append(its)
    # Au plus 6 passages par mois, répartis sur le mois.
    choisis = [l[i] for l in par_mois.values() for i in np.unique(np.linspace(0, len(l) - 1, min(6, len(l))).astype(int))]

    def une(its):
        v = lire_date(its, ["vv", "vh"], tr, lig, col, {})
        if v is None:
            return None
        v[v <= 0] = np.nan
        return its[0].datetime.month, v

    with ThreadPoolExecutor(4) as pool:
        lus = [r for r in pool.map(une, choisis) if r]
    return np.stack([v for _, v in lus]), np.array([mo for mo, _ in lus])


def relief(bbox4326, tr, lig, col):
    items = list(catalogue().search(collections=["cop-dem-glo-30"], bbox=bbox4326).items())
    z = np.full((COTE, COTE), np.nan, "float32")
    for it in items:
        with rasterio.open(it.assets["data"].href) as src, WarpedVRT(
                src, crs="EPSG:2154", transform=tr, width=COTE, height=COTE, nodata=-32767,
                dtype="float32", resampling=Resampling.bilinear) as v:
            a = v.read(1)
        trous = np.isnan(z) & (a != -32767)
        z[trous] = a[trous]
    gy, gx = np.gradient(z, RES)
    pente = np.degrees(np.arctan(np.hypot(gx, gy)))
    return np.stack([z[lig, col], pente[lig, col]], axis=1)


def meteo(lat, lon, annee):
    """(12, 2) : température moyenne (K) et pluie journalière moyenne (m), ERA5 (Open-Meteo)."""
    q = dict(latitude=f"{lat:.2f}", longitude=f"{lon:.2f}", start_date=f"{annee}-01-01",
             end_date=f"{annee}-12-31", daily="temperature_2m_mean,precipitation_sum", models="era5_seamless")
    j = json.loads(lire_url("https://archive-api.open-meteo.com/v1/archive?" + urllib.parse.urlencode(q)))["daily"]
    t = pd.DataFrame(j)
    g = t.groupby(t["time"].str[5:7]).mean(numeric_only=True)
    return np.stack([g["temperature_2m_mean"] + 273.15, g["precipitation_sum"] / 1000], axis=1).astype("float32")


def index_aef():
    f = D / "aef_index.parquet"
    if not f.exists():
        f.write_bytes(lire_url("https://data.source.coop/tge-labs/aef/v1/annual/aef_index.parquet"))
    return pd.read_parquet(f)


def alphaearth(m, points4326, points):
    ix = index_aef()
    lon, lat = points4326.x.to_numpy(), points4326.y.to_numpy()
    cand = ix[(ix.year == m.annee) & (ix.wgs84_west <= lon.max()) & (ix.wgs84_east >= lon.min())
              & (ix.wgs84_south <= lat.max()) & (ix.wgs84_north >= lat.min())]
    out = np.full((len(points), 64), np.nan, "float32")
    for _, t in cand.iterrows():
        xy = points.to_crs(t.crs)
        chemin = str(t.path).replace("s3://", "/vsicurl/https://data.source.coop/").replace(
            "us-west-2.opendata.source.coop/", "")
        with rasterio.open(chemin) as src:
            col, lig = ~src.transform * (xy.x.to_numpy(), xy.y.to_numpy())
            col, lig = np.floor(col).astype(int), np.floor(lig).astype(int)
            ok = (col >= 0) & (col < src.width) & (lig >= 0) & (lig < src.height) & np.isnan(out[:, 0])
            if not ok.any():
                continue
            c0, r0 = col[ok].min(), lig[ok].min()
            a = src.read(window=Window(c0, r0, col[ok].max() - c0 + 1, lig[ok].max() - r0 + 1))
        v = a[:, lig[ok] - r0, col[ok] - c0].T.astype("float32")
        bon = v[:, 0] != -128
        v = (v / 127.5) ** 2 * np.sign(v)
        out[np.flatnonzero(ok)[bon]] = v[bon]
    return out


def donnees(m):
    f = D / f"{m.id}.npz"
    if f.exists():
        return
    t0, temps = time.time(), {}
    def chrono(nom, valeur):
        temps[nom] = round(time.time() - t0 - sum(temps.values()), 1)
        return valeur
    tr, lig, col, essence = pixels(m, np.random.default_rng([GRAINE, int(m.id[1:])]))
    points = gpd.GeoSeries(gpd.points_from_xy(*(tr * (col + 0.5, lig + 0.5))), crs=2154)
    p4326 = points.to_crs(4326)
    bbox4326 = list(gpd.GeoSeries([box(m.x, m.y, m.x + COTE * RES, m.y + COTE * RES)], crs=2154)
                    .to_crs(4326).total_bounds)
    h = chrono("lidar", hauteur(m, lig, col))
    aef = chrono("alphaearth", alphaearth(m, p4326, points))
    z = chrono("relief", relief(bbox4326, tr, lig, col))
    met = chrono("meteo", meteo(p4326.y.mean(), p4326.x.mean(), m.annee))
    s2, mois2 = chrono("sentinel2", sentinel2(m, bbox4326, tr, lig, col))
    s1, mois1 = chrono("sentinel1", sentinel1(m, bbox4326, tr, lig, col))
    s2m = mensuel(s2, mois2)
    s1db = en_db(mensuel(s1, mois1, np.nanmean))
    ind = indices(s2)
    temoin = np.concatenate([mensuel(ind, mois2, np.nanmean), mensuel(ind, mois2, np.nanstd),
                             mensuel(en_db(s1), mois1, np.nanmean), mensuel(en_db(s1), mois1, np.nanstd)],
                            axis=2).reshape(len(lig), -1)
    temps["total"] = round(time.time() - t0, 1)
    np.savez_compressed(f.with_suffix(".tmp.npz"), essence=essence, hauteur=h, aef=aef, relief=z, meteo=met,
                        s2=s2m, s1=s1db, temoin=temoin, latlon=np.stack([p4326.y, p4326.x], axis=1))
    f.with_suffix(".tmp.npz").rename(f)
    (D / f"{m.id}.temps.json").write_text(json.dumps(temps))
    print(m.id, len(lig), "pixels, mois sans image claire",
          round(float(np.isnan(s2m[:, :, 0]).mean()), 3), temps, flush=True)


if __name__ == "__main__":
    etape, reste = sys.argv[1], sys.argv[2:]
    if etape == "massifs":
        massifs()
    elif etape == "donnees":
        for m in pd.read_csv(ICI / "massifs.csv").itertuples():
            if reste and m.id not in reste:
                continue
            try:
                donnees(m)
            except Exception as e:
                print(m.id, "ÉCHEC", type(e).__name__, str(e).split("?")[0][:200], flush=True)
    else:
        from rapport import rapport
        rapport()
