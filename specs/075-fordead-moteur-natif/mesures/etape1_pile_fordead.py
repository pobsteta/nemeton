# Spec 075, étape 1 : écrit la pile que fordead 2.1.1 lit (ItemCollection.to_xarray -> stackstac.stack),
# une date et une bande par GeoTIFF Float64 (NaN = sans donnée), dans un dossier HORS du dossier de référence.
# Reprend la construction des items de scripts/run_fordead.py (référence), lecture seule sur la référence.
# usage: ~/.virtualenvs/nemeton-fordead/bin/python -I etape1_pile_fordead.py DATA SORTIE LON LAT SIZE_PX DATE_MIN DATE_MAX
import sys, json, pathlib, datetime as dt
import numpy as np, pystac, geopandas as gpd, rasterio
from rasterio.transform import from_origin
from shapely.geometry import box
from pyproj import Transformer
from simplestac.utils import ItemCollection
from simplestac.local import stac_asset_info_from_raster

data, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
lon, lat, size = float(sys.argv[3]), float(sys.argv[4]), int(sys.argv[5])
d0, d1 = sys.argv[6], sys.argv[7]
BANDS = ["B02", "B04", "B05", "B8A", "B11", "B12"]
scenes = json.loads((data / "scenes.json").read_text())
items, meta, first = [], [], None
for s in scenes:
    d = data / s["id"]; paths = [d / f"{b}.tif" for b in BANDS]
    if not all(p.exists() for p in paths) or not (d0 <= s["date"] <= d1): continue
    off = -1000.0 if (s["baseline"] or "00") >= "04.00" else 0.0   # règle de run_fordead.py
    first = first or paths[0]
    it = pystac.Item(id="fordead_" + s["date"].replace("-", ""), geometry=None, bbox=None,
                     datetime=dt.datetime.fromisoformat(s["date"] + "T00:00:00+00:00"), properties={})
    for b, p in zip(BANDS, paths):
        info = stac_asset_info_from_raster(str(p))
        rbs = info.get("raster:bands") or [{}]
        for rb in rbs:
            rb["offset"] = float(rb.get("offset") or 0) + off
            rb.setdefault("scale", 1.0); rb["scale"] = rb["scale"] or 1.0
            if rb.get("nodata") is None: rb["nodata"] = 0
        info["raster:bands"] = rbs
        it.add_asset(b, pystac.Asset.from_dict(info))
    items.append(it); meta.append(dict(id=s["id"], date=s["date"], baseline=s["baseline"], offset=off))
with rasterio.open(first) as src: crs = src.crs
x, y = Transformer.from_crs(4326, crs, always_xy=True).transform(lon, lat)
h = size * 10 / 2
geom = gpd.GeoSeries([box(x - h, y - h, x + h, y + h)], crs=crs).to_crs(4326)
for it in items:
    it.geometry = geom.iloc[0].__geo_interface__; it.bbox = [float(v) for v in geom.total_bounds]
# Construction de FordeadProcess comme scripts/run_fordead.py : geometry 4326, bbox/reprojection faits par
# FordeadProcess.geometry (workflow.py:221-231) ; la pile ecrite est fp.ds (celle que fordead utilise).
from fordead import config as cfg
from fordead.workflow import FordeadProcess
coll = ItemCollection(items)
c = cfg.FordeadConfig(spectral_index=cfg.SpectralIndexConfig(name="CRSWIR"),
                      fit=cfg.FitConfig(start="2017-01-01", end="2018-12-31"),
                      predict=cfg.PredictConfig(start="2019-01-01", end="2019-12-31", threshold=0.16))
out.mkdir(parents=True, exist_ok=True)
fp = FordeadProcess(collection=coll, output_dir=str(out / "_fp"), bbox=None, geometry=geom, config=c)
ds = fp.ds
print("pile", dict(ds.sizes), flush=True)
xs, ys = ds.x.values, ds.y.values
res = float(xs[1] - xs[0])
tr = from_origin(float(xs[0]) - res / 2, float(ys[0]) + res / 2, res, res)
temps = [str(t)[:10] for t in ds.time.values]
for m in meta:
    i = temps.index(m["date"]); m["time"] = temps[i]
    for b in BANDS:
        a = ds[b].isel(time=i).values.astype("float64")
        f = out / f"{m['date']}_{b}.tif"
        with rasterio.open(f, "w", driver="GTiff", width=a.shape[1], height=a.shape[0], count=1, dtype="float64",
                           crs=crs, transform=tr, nodata=float("nan"), compress="deflate") as dst:
            dst.write(a, 1)
(out / "pile.json").write_text(json.dumps(dict(crs=str(crs), origin=[tr.c, tr.f], res=res, n=[len(temps), len(BANDS), len(ys), len(xs)], scenes=meta), indent=1))
print("ok", len(meta), "dates", flush=True)
