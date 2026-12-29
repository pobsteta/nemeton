"""Compte les lieux français avec du mort dans les jeux publiés deadtrees.earth (Hugging Face, sans compte).

    PYTHONPATH=<ce dossier> python deadtrees2.py <dossier avec train.parquet, val.parquet, bench.csv>
Sources : ayushi3536/deadtree.earth-aerial-train_cc_by (metadata/) et -aerial-bench (meta.csv).
La position est le centre de l'orthophoto.
"""
import sys
from pathlib import Path

import geopandas as gpd
import pandas as pd

from etude import wfs

D = Path(sys.argv[1])
a = pd.concat([pd.read_parquet(D / "train.parquet"), pd.read_parquet(D / "val.parquet"), pd.read_csv(D / "bench.csv")])
for c in ("lat", "lon", "frac_mortality"):
    a[c] = pd.to_numeric(a[c], errors="coerce")
g = a.groupby("id").agg(lat=("lat", "first"), lon=("lon", "first"), mort=("frac_mortality", "max")).reset_index()
p = gpd.GeoDataFrame(g, geometry=gpd.points_from_xy(g.lon, g.lat), crs=4326).to_crs(2154)
j = gpd.sjoin(p, wfs("ADMINEXPRESS-COG.LATEST:region")[["geometry"]], predicate="within")
j = j[(j.mort > 0.001) & j.lat.between(41, 52)]                        # métropole
# Forêts distinctes, au plus : les orthophotos à moins de 1 km l'une de l'autre n'en font qu'une.
groupes = j.geometry.buffer(500).union_all()
print(f"{a.id.nunique()} orthophotos publiées, {len(j)} en métropole avec du mort, "
      f"{len(getattr(groupes, 'geoms', [groupes]))} lieux distincts à 1 km")
print(j[["id", "lat", "lon", "mort"]].round(3).to_string(index=False))
