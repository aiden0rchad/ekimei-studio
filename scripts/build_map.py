#!/usr/bin/env python3
"""Builds Sources/StationKit/Resources/map.json: outlines of prefectures and municipalities, and the municipality of every station.

Outlines: National Land Numerical Information (administrative areas), MLIT, simplified by SmartNews Media Research Institute.
English names: Japan Post's romaji postcode file.
"""
import csv, json, re, sqlite3
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data/raw/boundaries"
OUT = ROOT / "Sources/StationKit/Resources"
UNIT = 1e-4  # degrees per step in the output

topo = json.loads((RAW / "municipalities.topo.json").read_text())
(sx, sy), (tx, ty) = topo["transform"]["scale"], topo["transform"]["translate"]
arcs = []
for arc in topo["arcs"]:
    x = y = 0
    points = []
    for dx, dy in arc:
        x += dx; y += dy
        points.append((x * sx + tx, y * sy + ty))
    arcs.append(points)


def ring_points(ring):
    out = []
    for i in ring:
        part = arcs[i] if i >= 0 else arcs[~i][::-1]
        out += part[1:] if out else part
    return out


def area(r):
    return abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(r, r[1:] + r[:1]))) / 2


def simplify(points, tolerance):
    """Douglas-Peucker on a closed ring, split at its farthest point."""
    if len(points) < 6:
        return points
    def run(p):
        keep, stack = {0, len(p) - 1}, [(0, len(p) - 1)]
        while stack:
            a, b = stack.pop()
            (ax, ay), (bx, by) = p[a], p[b]
            dx, dy = bx - ax, by - ay
            n = (dx * dx + dy * dy) ** 0.5
            best, at = 0, None
            for i in range(a + 1, b):
                px, py = p[i][0] - ax, p[i][1] - ay
                d = abs(px * dy - py * dx) / n if n else (px * px + py * py) ** 0.5
                if d > best: best, at = d, i
            if best > tolerance:
                keep.add(at); stack += [(a, at), (at, b)]
        return [p[i] for i in sorted(keep)]
    far = max(range(len(points)), key=lambda i: (points[i][0] - points[0][0]) ** 2 + (points[i][1] - points[0][1]) ** 2)
    return run(points[: far + 1])[:-1] + run(points[far:])


def inside(x, y, rings):
    hit = False
    for r in rings:
        j = len(r) - 1
        for i in range(len(r)):
            (xi, yi), (xj, yj) = r[i], r[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi: hit = not hit
            j = i
    return hit


def encode(ring):
    """Whole steps, each point relative to the one before."""
    out, px, py = [], 0, 0
    for x, y in ring[:-1] if ring[0] == ring[-1] else ring:
        qx, qy = round(x / UNIT), round(y / UNIT)
        if out and (qx, qy) == (px, py): continue
        out += [qx - px, qy - py]; px, py = qx, qy
    return out


# MARK: names

def plain(s): return s.replace("　", "").replace(" ", "").replace("ヶ", "ケ")

def fold(en, ja):
    """OOSAKA -> OSAKA, CHUUOU -> CHUO, but Katsuura, Toyooka and Setouchi, where the vowels belong to different characters."""
    if "浦" in ja[1:]: en = en.replace("URA", "|URA")
    if "岡" in ja[1:]: en = en.replace("OOKA", "O|OKA")
    if "内" in ja[1:]: en = en.replace("OUCHI", "O|UCHI")
    return re.sub("UU", "U", re.sub("O[OU]", "O", en)).replace("|", "")

romaji = {}
for row in csv.DictReader(open(RAW / "municipality_names.csv", encoding="utf-8")):
    ja, en = row["municipality"], row["romaji"]
    head = ja.split("　")[0]
    if head.endswith("市") and "　" in ja:  # a ward of a big city
        en, ja = en.split(" SHI ")[0] + " SHI", head
    en = re.sub(r"^.* GUN ", "", en)
    romaji[plain(row["prefecture"] + ja)] = fold(re.sub(r" (SHI|KU|CHO|CHOU|MACHI|SON|MURA)$", "", en), ja).title().replace(" ", "-")
# Written with another character there, or on islands.
romaji |= {"高知県高岡郡梼原町": "Yusuhara", "福岡県糟屋郡須恵町": "Sue", "東京都三宅支庁三宅村": "Miyake", "東京都八丈支庁八丈町": "Hachijo", "大阪府箕面市": "Minoh", "栃木県真岡市": "Moka", "鹿児島県曽於市": "Soo"}

cities = {}
for g in topo["objects"][next(iter(topo["objects"]))]["geometries"]:
    p, code = g["properties"], g["properties"]["N03_007"]
    if not code: continue  # islands nobody has assigned to a municipality
    polygons = g["arcs"] if g["type"] == "MultiPolygon" else [g["arcs"]]
    # N03_003 is the city, or the district a town belongs to.
    name = p["N03_004"] or p["N03_003"]
    c = cities.setdefault(code, {"pref": int(code[:2]), "ja": name, "full": plain(p["N03_001"] + ((p["N03_003"] or "") if p["N03_004"] else "") + name), "short": plain(p["N03_001"] + name), "polygons": []})
    c["polygons"] += polygons
missing = []
for code, c in cities.items():
    c["en"] = romaji.get(c["full"]) or romaji.get(c["short"])
    if not c["en"]: missing.append((code, c["full"]))

# MARK: stations

for c in cities.values():
    c["rings"] = [ring_points(r) for polygon in c["polygons"] for r in polygon]
    xs = [x for r in c["rings"] for x, _ in r]; ys = [y for r in c["rings"] for _, y in r]
    c["box"] = (min(xs), min(ys), max(xs), max(ys))
db = sqlite3.connect(OUT / "stations.sqlite")
station_city, strays = {}, []
by_pref = defaultdict(list)
for code, c in cities.items(): by_pref[c["pref"]].append(code)
for sid, pref, lat, lon, locality in db.execute("SELECT id, pref, lat, lon, locality FROM station"):
    # The address says it best; the map decides when the address doesn't name a municipality we know.
    named = [k for k in by_pref[pref] if plain(locality or "").startswith(cities[k]["full"]) or plain(locality or "").startswith(cities[k]["short"])]
    found = max(named, key=lambda k: len(cities[k]["ja"]), default=None)
    if not found:
        near = [k for k in by_pref[pref] if cities[k]["box"][0] <= lon <= cities[k]["box"][2] and cities[k]["box"][1] <= lat <= cities[k]["box"][3] and inside(lon, lat, cities[k]["rings"])]
        found = near[0] if near else min(by_pref[pref], key=lambda k: min((x - lon) ** 2 + (y - lat) ** 2 for r in cities[k]["rings"] for x, y in r))
        strays.append((sid, locality, cities[found]["ja"]))
    station_city[sid] = found
used = Counter(station_city.values())

# MARK: prefectures, from the arcs only one of their municipalities uses

def outline(pref):
    count = Counter()
    for code in by_pref[pref]:
        for polygon in cities[code]["polygons"]:
            for r in polygon:
                for i in r: count[i if i >= 0 else ~i] += 1
    edge = {i for i, n in count.items() if n == 1}
    directed = [i for code in by_pref[pref] for polygon in cities[code]["polygons"] for r in polygon for i in r if (i if i >= 0 else ~i) in edge]
    start = defaultdict(list)
    ends = lambda i: (arcs[i][0], arcs[i][-1]) if i >= 0 else (arcs[~i][-1], arcs[~i][0])
    for i in directed: start[ends(i)[0]].append(i)
    rings, left = [], set(directed)
    for first in directed:
        if first not in left: continue
        ring, at = [first], ends(first)[1]; left.discard(first)
        while at != ends(first)[0]:
            step = next((i for i in start[at] if i in left), None)
            if step is None: break
            ring.append(step); left.discard(step); at = ends(step)[1]
        rings.append(ring_points(ring))
    return rings


def keep(rings, smallest): return [r for r in rings if area(r) > smallest and len(r) > 3]

prefs = []
for pref in sorted(by_pref):
    rings = outline(pref)
    biggest = max(rings, key=area)
    coarse = [simplify(r, 0.008) for r in keep(rings, 0.0015)] or [biggest]
    prefs.append({"id": pref, "far": [encode(r) for r in coarse if len(r) > 3], "near": [encode(simplify(r, 0.0006)) for r in keep(rings, 0.00002)]})

out = {
    "unit": UNIT,
    "prefectures": prefs,
    "cities": [{"id": int(k), "pref": c["pref"], "ja": c["ja"], "en": c["en"] or c["ja"], "rings": [encode(simplify(r, 0.0004)) for r in keep(c["rings"], 0.00001 if used[k] else 0.0001) or [max(c["rings"], key=area)]]}
               for k, c in sorted(cities.items())],
    "stations": {str(k): int(v) for k, v in sorted(station_city.items())},
}
(OUT / "map.json").write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")))
points = lambda items, key: sum(len(r) // 2 for i in items for r in i[key])
print(f"{len(prefs)} prefectures ({points(prefs, 'far')} / {points(prefs, 'near')} points), {len(cities)} municipalities ({points(out['cities'], 'rings')} points), "
      f"{len(used)} with stations; {(OUT / 'map.json').stat().st_size // 1024} KB")
print(f"no English name: {missing}")
print(f"placed by map rather than address: {len(strays)}", strays[:12])
