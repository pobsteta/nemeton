# Spec 075, etape 2 : 300 cas aleatoires, grille + MASQUE (NaN) de rio.clip comme simplestac ; sortie JSON lue par etape2_masque_geometrie.R (graine 1, adapte de la relecture de la 151).
import json, sys, math, numpy as np, xarray as xr, rioxarray, geopandas as gpd
from shapely.geometry import Polygon, box
from shapely import affinity
rng = np.random.default_rng(1); res = 10.0; cas = []
for k in range(300):
    xmin = 700000 + rng.uniform(-50, 50); ymin = 5100000 + rng.uniform(-50, 50)
    xmax = xmin + rng.uniform(300, 800); ymax = ymin + rng.uniform(300, 800)
    gx0 = math.floor(xmin/res)*res; gx1 = math.ceil(xmax/res)*res; gy0 = math.floor(ymin/res)*res; gy1 = math.ceil(ymax/res)*res
    nx = round((gx1-gx0)/res); ny = round((gy1-gy0)/res)
    xs = gx0 + res*(np.arange(nx)+0.5); ys = gy1 - res*(np.arange(ny)+0.5)
    da = xr.DataArray(np.ones((ny, nx)), dims=("y","x"), coords=dict(x=xs, y=ys)).rio.write_crs(32631)
    cx = rng.uniform(xmin+100, xmax-100); cy = rng.uniform(ymin+100, ymax-100); w = rng.uniform(20, 300); h = rng.uniform(20, 300)
    g = box(cx-w/2, cy-h/2, cx+w/2, cy+h/2)
    if k % 2: g = affinity.rotate(g, rng.uniform(0, 45))
    if k % 5 == 0: g = box(round(cx/5)*5, round(cy/5)*5, round(cx/5)*5+ w//5*5, round(cy/5)*5 + h//5*5)  # bords sur multiples de 5
    gs = gpd.GeoSeries([g], crs=32631); bb = list(gs.total_bounds)
    try:
        a = da.rio.clip_box(*bb).rio.clip(gs)
        r = dict(x0=float(a.x[0])-res/2, y0=float(a.y[0])+res/2, nx=int(a.sizes["x"]), ny=int(a.sizes["y"]), nna=int(a.isnull().sum()), nan=a.isnull().values.astype(int).tolist())
    except Exception as e:
        r = dict(err=str(e)[:80])
    cas.append(dict(bornes=[xmin, ymin, xmax, ymax], wkt=g.wkt, **r))
json.dump(cas, open(sys.argv[1], "w"))
print(len(cas), sum("err" in c for c in cas), "avec NaN apres clip:", sum(c.get("nna",0)>0 for c in cas))
