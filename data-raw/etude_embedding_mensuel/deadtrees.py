"""Compte les jeux français de deadtrees.earth d'après leurs pages publiques (métadonnées seules).

    python deadtrees.py <dossier de travail>      # reprenable ; 4 lectures à la fois
"""
import csv, json, re, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

D = Path(sys.argv[1]); D.mkdir(parents=True, exist_ok=True)


def lire(url):
    req = urllib.request.Request(url, headers={"User-Agent": "etude-forestiere"})
    for essai in range(3):
        try:
            return urllib.request.urlopen(req, timeout=60).read().decode("utf-8", "replace")
        except Exception:
            pass
    return ""


def jeu(url):
    m = re.search(r'<script type="application/ld\+json">(\{.*?\})</script>', lire(url), re.S)
    if not m:
        return None
    j = json.loads(m.group(1))
    return [url.rsplit("/", 1)[1], j.get("spatialCoverage", {}).get("name", ""),
            j.get("temporalCoverage", ""), j.get("license", "")]


brut = D / "deadtrees.csv"
faits = {l[0] for l in csv.reader(brut.open())} if brut.exists() else set()
urls = [u for u in re.findall(r"<loc>(https://deadtrees\.earth/dataset/(\d+))</loc>",
                              lire("https://deadtrees.earth/sitemap.xml")) if u[1] not in faits]
with brut.open("a") as f, ThreadPoolExecutor(4) as pool:
    w = csv.writer(f)
    for ligne in pool.map(jeu, [u[0] for u in urls]):
        if ligne:
            w.writerow(ligne); f.flush()
(D / "deadtrees.fin").write_text("fini\n")


# Décompte : France, CC BY, image de 2018 ou après (Sentinel-2 de l'année d'avant).
# L'essence probable vient du seul nom du lieu : c'est une présomption, pas une donnée.
LANDES = ("Saint-Médard-en-Jalles", "Blanquefort", "Mérignac", "Castelnau-de-Médoc", "Houeillès")
MONTAGNE = ("Le Bourg-d'Oisans", "Aiguebelle", "Saint-Laurent-du-Pont", "Maîche", "Mouthe",
            "Saint-Claude", "Pontarlier")
AGGLO = ("Bordeaux", "Lormont", "Carbon-Blanc", "Gradignan", "Pessac", "Le Bouscat", "Cenon",
         "Créon", "La Brède", "Podensac")


def groupe(lieu):
    n = lieu.rsplit(",", 1)[0]
    if n.startswith(LANDES):
        return "pin maritime (présumé)"
    if n.startswith(MONTAGNE):
        return "épicéa ou sapin (présumé)"
    return "indéterminée"


jeux = [l for l in csv.reader(brut.open())]
fr = [l for l in jeux if l[1].endswith(", France")]
ok = sorted((l for l in fr if l[3].rstrip("/").endswith("licenses/by/4.0") and l[2][:4] >= "2018"),
            key=lambda l: (l[1], l[2]))
ici = Path(__file__).parent
with (ici / "deadtrees_france.csv").open("w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["jeu", "lieu", "date", "licence", "essence_probable"])
    w.writerows([l[0], l[1], l[2], "CC BY", groupe(l[1])] for l in ok)
lieux = {}
for l in ok:
    lieux.setdefault(l[1], []).append(l[2])
gironde = sum(l[1].rsplit(",", 1)[0].startswith(AGGLO + LANDES[:4]) for l in ok)
lignes = [f"| {n.rsplit(',', 1)[0]} | {len(d)} | {min(d)} à {max(d)} | CC BY | {groupe(n)} |"
          for n, d in sorted(lieux.items(), key=lambda kv: -len(kv[1]))]
(ici / "DEADTREES.md").write_text(f"""# Arbres morts : ce qu'offre deadtrees.earth en France

Lu dans les pages publiques (sitemap, métadonnées de chaque page), sans aucune image.

- {len(jeux)} jeux lus, **{len(fr)} en France** ({len(fr) / len(jeux):.1%}), bien moins que les
  1 100 estimés par le brief sur 400 tirages.
- Sur ces {len(fr)}, {len(fr) - len(ok)} sont datés d'avant 2018 et écartés ; les {len(ok)} autres, tous sous CC BY, sont
  dans le CSV. Ils couvrent **{len(lieux)} lieux** distincts
  (environ {gironde} autour de Bordeaux et dans le Médoc).
- **Foyers possibles** : au plus quelques centaines, au moins {len(lieux)} lieux à examiner. Le seuil du
  brief (30 foyers dans 10 forêts) paraît atteignable, mais rien ne le prouve encore : une page
  ne dit ni s'il y a du mort groupé sur 10 m, ni l'essence, ni même si le lieu est une forêt.
  Il faut relire les images à l'œil au second temps.
- Les pages ne donnent pas de coordonnées, seulement un nom de lieu. L'essence « présumée »
  vient de ce nom ; la BD Forêt devra la confirmer.

La liste jeu par jeu est dans `deadtrees_france.csv`.

| Lieu | Jeux | Dates | Licence | Essence probable |
|---|---|---|---|---|
""" + "\n".join(lignes) + "\n")
print(len(jeux), len(fr), len(ok), len(lieux), gironde)
