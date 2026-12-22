#!/usr/bin/env python3
"""Combine the researched operator tables into data/operators.json.

operators_major.json is hand-designed and used as is. operators_a/b.json describe the smaller
operators in a simple vocabulary, translated here to a template and palette. An operator nobody
has researched gets a neutral middle-band sign in its line colour.
"""
import csv, json, pathlib

DATA = pathlib.Path(__file__).resolve().parent.parent / "data"
TEMPLATE = {"bottom": "jrWest", "middle": "midBand", "top": "topBand", "thin-line": "thinLine", "full": "panel", "none": "jnr"}
BADGE = {"ring": "ring", "square": "header", "rounded-square": "square", "filled-circle": "filledCircle"}


def luminance(hex_):
    c = [int(hex_[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    c = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c]
    return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]


def translate(o):
    background = o["background"].upper()
    return {
        "company_cd": o["company_cd"], "shortJa": o["shortJa"], "shortEn": o["shortEn"],
        "mark": "text", "kind": o["kind"], "confidence": o["confidence"], "source": o.get("source"),
        "styles": [{
            "lineType": None, "template": TEMPLATE[o["band"]], "signColor": o["signColor"],
            "brandColor": o["brandColor"].upper(), "accentColor": (o.get("accentColor") or "").upper() or None,
            "background": background, "textColor": "#1A1A1A" if luminance(background) > 0.4 else "#FFFFFF",
            "markColor": None, "lead": "kana" if o["dominant"] == "hiragana" else "kanji",
            "badge": BADGE.get(o["numbering"]), "showsNumber": o["numbering"] != "none",
        }],
        "lineColorFixes": o.get("lineColorFixes") or {},
    }


def read_csv(name):
    with open(DATA / "raw" / name, encoding="utf-8-sig") as f:
        return [r for r in csv.DictReader(f) if r["e_status"] == "0"]


companies = {c["company_cd"]: c for c in csv.DictReader(open(DATA / "raw/companies.csv", encoding="utf-8-sig"))}
lines = {l["line_cd"]: l for l in read_csv("lines.csv")}
active = {lines[s["line_cd"]]["company_cd"] for s in read_csv("stations.csv") if s["line_cd"] in lines}

merged = {o["company_cd"]: o for o in json.load(open(DATA / "operators_major.json"))}
for part in ("operators_a.json", "operators_b.json"):
    if (DATA / part).exists():
        for o in json.load(open(DATA / part)):
            merged.setdefault(o["company_cd"], translate(o))

unresearched = sorted(active - merged.keys(), key=int)
for cd in unresearched:
    c = companies[cd]
    merged[cd] = translate({
        "company_cd": cd, "shortJa": c["company_name"], "shortEn": c["company_name_en"], "brandColor": "#4A5560",
        "signColor": "line", "band": "middle", "dominant": "kanji", "background": "#FFFFFF", "numbering": "square",
        "kind": "third-sector", "confidence": "guess"})

out = [merged[k] for k in sorted(merged, key=int) if k in active]
(DATA / "operators.json").write_text(json.dumps(out, ensure_ascii=False, indent=1) + "\n")
print(f"{len(out)} operators, {len(unresearched)} with the neutral default: {' '.join(unresearched)}")
