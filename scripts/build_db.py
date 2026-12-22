#!/usr/bin/env python3
"""Build Sources/StationKit/Resources/stations.sqlite from data/raw/*.csv, operators.json and topology.json.

  build_db.py                  validate everything, then write the database
  build_db.py --check          rebuild in memory and compare with the database on disk
  build_db.py --topology FILE  use another topology file (also --operators, --out)

Exits non-zero, writing nothing, if any validation fails. See docs/specs/01-stationkit.md.
"""
import argparse, csv, json, os, pathlib, re, sqlite3, sys, unicodedata
from collections import Counter, defaultdict

ROOT = pathlib.Path(__file__).resolve().parent.parent
RAW = ROOT / "data/raw"
OUT = ROOT / "Sources/StationKit/Resources/stations.sqlite"
SCHEMA_VERSION = "2"

SCHEMA = """
CREATE TABLE meta(key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE operator(id INTEGER PRIMARY KEY, name_ja, name_en, short_ja, short_en, kind, mark, sort INTEGER, long_vowels INTEGER);
CREATE TABLE style(operator_id, line_id INTEGER NULL, line_type INTEGER NULL, template, sign_color, brand_color,
  accent_color, background, text_color, mark_color, lead, badge, shows_number INTEGER);
CREATE TABLE line(id INTEGER PRIMARY KEY, operator_id, name_ja, name_kana, name_en, type INTEGER, color, loop INTEGER,
  sort INTEGER);
CREATE TABLE station(id INTEGER PRIMARY KEY, group_id, line_id, sign_operator_id, kanji, kana, romaji,
  symbol, number, code, badge_shape, badge_color, pref INTEGER, locality, lat REAL, lon REAL, seq INTEGER, romaji_long);
CREATE TABLE edge(from_id INTEGER, to_id INTEGER, through INTEGER, PRIMARY KEY(from_id,to_id));
"""

BADGES = {"ring", "square", "filledSquare", "header", "filledCircle", "rect", "split"}
PREFECTURES = ("北海道 青森県 岩手県 宮城県 秋田県 山形県 福島県 茨城県 栃木県 群馬県 埼玉県 千葉県 東京都 神奈川県 新潟県 富山県 "
               "石川県 福井県 山梨県 長野県 岐阜県 静岡県 愛知県 三重県 滋賀県 京都府 大阪府 兵庫県 奈良県 和歌山県 鳥取県 島根県 "
               "岡山県 広島県 山口県 徳島県 香川県 愛媛県 高知県 福岡県 佐賀県 長崎県 熊本県 大分県 宮崎県 鹿児島県 沖縄県").split()


# ---------------------------------------------------------------- names

BRACKETED = re.compile(r"\s*(?:（[^）]*）|\([^)]*\)|〈[^〉]*〉|＜[^＞]*＞|<[^>]*>|`[^`]*`)\s*")
KATAKANA_RUN = re.compile(r"[ァ-ヴー]{2,}")  # two or more: the ノ of 一ノ関 is read as plain hiragana


def strip_subtitle(s):
    return BRACKETED.sub("", s).strip() or s.strip()


def half_width(s):
    return "".join(chr(ord(c) - 0xFEE0) if "！" <= c <= "～" and c not in "（）＜＞" else c for c in s)


def hiragana(s):
    return "".join(chr(ord(c) - 0x60) if "ァ" <= c <= "ヶ" else c for c in s)


def big_kana(s):
    return s.translate(str.maketrans("ァィゥェォャュョッヮ", "アイウエオヤユヨツワ"))


# Signs keep leading letters as letters: JRなんば, YRPのび, Jヴィレッジ.
SPELLED = {"JR": "ジェイアール", "YRP": "ワイアールピー", "J": "ジェイ"}


def kana_reading(kanji, reading):
    """Hiragana, except where the station's own name is written in katakana (ニセコ, 天王洲アイル)."""
    letters = re.match(r"[A-Z]*", kanji)[0]
    if reading.startswith(SPELLED.get(letters, "\0")):
        return letters + kana_reading(kanji[len(letters):], reading[len(SPELLED[letters]):])
    out, pos, folded = "", 0, big_kana(reading)
    for run in KATAKANA_RUN.findall(kanji):
        at = folded.find(big_kana(run), pos)
        if at >= 0:
            out += hiragana(reading[pos:at]) + reading[at:at + len(run)]
            pos = at + len(run)
    return out + hiragana(reading[pos:])


def plain_latin(s):
    s = "".join(c for c in unicodedata.normalize("NFD", s) if not unicodedata.combining(c))
    return s.replace("’", "'").replace("・", "-").replace("･", "-")


SYLLABLES = {}
for _row, _cons in zip("アイウエオ カキクケコ サシスセソ タチツテト ナニヌネノ ハヒフヘホ マミムメモ ラリルレロ ガギグゲゴ ザジズゼゾ ダヂヅデド バビブベボ パピプペポ".split(),
                       ["", "k", "s", "t", "n", "h", "m", "r", "g", "z", "d", "b", "p"]):
    SYLLABLES.update({k: _cons + v for k, v in zip(_row, "aiueo")})
SYLLABLES.update({"シ": "shi", "チ": "chi", "ツ": "tsu", "フ": "fu", "ジ": "ji", "ヂ": "ji", "ヅ": "zu",
                  "ヤ": "ya", "ユ": "yu", "ヨ": "yo", "ワ": "wa", "ヲ": "o", "ン": "n", "ヴ": "vu", "・": "-"})


def spell(katakana):
    """Letter by letter, long vowels still written out: トウキョウ -> toukyou."""
    out = ""
    for i, c in enumerate(katakana):
        if c in "ャュョ":
            out = out[:-1] + {"ャ": "ya", "ュ": "yu", "ョ": "yo"}[c]
            out = re.sub(r"(sh|ch|j)y", r"\1", out)
        elif c in "ァィゥェォ":
            out = out[:-1] + "aiueo"["ァィゥェォ".index(c)]
        elif c == "ッ":
            out += "*"
        elif c != "ー":
            out += SYLLABLES[c]
    out = re.sub(r"\*(ch)", r"t\1", out)
    out = re.sub(r"\*(.)", r"\1\1", out)
    return out


def hepburn(katakana):
    out = re.sub(r"n(?=[bmp])", "m", spell(katakana))
    return re.sub(r"ou|oo", "o", re.sub(r"uu", "u", out)).capitalize()


def source_long(s, romaji):
    """The dataset's own marked spelling, where it is the same name."""
    marked = strip_subtitle(s["station_name_r"] or "").replace("・", "-").translate(str.maketrans("ôûÔÛ", "ōūŌŪ"))
    return marked if marked.translate(str.maketrans("ōūŌŪ", "ouOU")) == romaji else romaji


def long_vowels(romaji, katakana):
    """Add the bars JR signs print: ('Tokyo', 'トウキョウ') -> 'Tōkyō'. None when the name isn't a plain reading (Narita Airport)."""
    for letters, spelled in SPELLED.items():
        if katakana.startswith(spelled) and re.match(rf"{letters}\b", romaji):
            rest = long_vowels(romaji[len(letters):], katakana[len(spelled):])
            return rest and letters + rest
    try:
        full = re.sub(r"[^a-z]", "", spell(katakana))
    except KeyError:
        return None
    out, j = "", 0
    for i, c in enumerate(romaji):
        a = c.lower()
        if not a.isalpha():
            out += c
            continue
        if full[j:j + 1] != a and not (a == "m" and full[j:j + 1] == "n"):
            return None
        rest = re.sub(r"[^a-z]", "", romaji[i + 1:].lower())
        long = a in "ou" and full[j + 1:j + 2] in ({"o", "u"} if a == "o" else {"u"}) and full[j + 1] != rest[:1]
        # Three in a row: かみおおおか is Kami-ō-oka, but ながとおおい is Nagato-Ōi.
        if full[j:j + 3] == a * 3 and rest[:1] == a:
            long = a == "u" or romaji[i + 1].isalpha()
        if full[j:j + 3] == "ouu" and rest[:1] == "u":  # そううん is Sō-un
            long = True
        out += c.translate(str.maketrans("ouOU", "ōūŌŪ")) if long else c
        j += 2 if long else 1
    return out if j == len(full) else None


# ---------------------------------------------------------------- places

# Municipalities whose own name contains 市, 町, 村 or 郡 before the final character.
TRICKY = re.compile("四日市市|廿日市市|市川市|市原市|野々市市|町田市|十日町市|大町市|村上市|村山市|東村山市|武蔵村山市|田村市|羽村市|"
                    "大村市|郡山市|大和郡山市|郡上市|蒲郡市|小郡市")
TRICKY_TOWN = "玉村町|大町町|村田町"
DESIGNATED = ("札幌市 仙台市 さいたま市 千葉市 横浜市 川崎市 相模原市 新潟市 静岡市 浜松市 名古屋市 京都市 大阪市 堺市 神戸市 "
              "岡山市 広島市 北九州市 福岡市 熊本市").split()


def locality(pref, address):
    """'東京都' + '東京都新宿区新宿三丁目' -> '東京都新宿区'. Prefecture only when unparseable."""
    rest = re.sub(r"\s", "", address)
    rest = rest[len(pref):] if rest.startswith(pref) else rest
    if m := TRICKY.match(rest):
        return pref + m[0]
    if m := re.match(rf"(?:余市郡|高市郡|[^市区町村郡]{{1,5}}郡)(?:{TRICKY_TOWN}|[^区]{{1,6}}?[町村])", rest):
        return pref + m[0]
    if m := re.match(r"[^市区町村郡]{1,6}市", rest):
        ward = re.match(r"[^市区町村郡0-9０-９]{1,5}区", rest[m.end():]) if m[0] in DESIGNATED else None
        return pref + m[0] + (ward[0] if ward else "")
    if m := re.match(r"[^市区町村郡]{1,5}[区町村]", rest):
        return pref + m[0]
    return pref


# ---------------------------------------------------------------- signs

def badge_shape(style, raw):
    if style.get("badge"):
        return style["badge"]
    if raw in ("ROUND", "ROUND_HORIZONTAL", "MONOCHROME_ROUND"): return "ring"
    if raw in ("SQUARE", ""): return "square"
    if raw.startswith("HALF_SQUARE"): return "header"
    if raw == "KINTETSU": return "rect"
    if raw in ("NISHITETSU", "KEIHAN"): return "split"
    if raw.startswith("REVERSED_ROUND"): return "filledCircle"
    return "filledSquare"


def pick_style(operator, line):
    """A style naming the line, then one for its type, then the operator's default."""
    styles = operator["styles"]
    ids = [s for s in styles if int(line["line_cd"]) in map(int, s.get("lineIds") or [])]
    types = [s for s in styles if not s.get("lineIds") and s.get("lineType") == int(line["line_type"])]
    plain = [s for s in styles if not s.get("lineIds") and s.get("lineType") is None]
    return (ids + types + plain + [{}])[0]


def station_number(station, line):
    """(symbol, number, colour, shape) from the first filled of the four slots; slot N pairs with the line's symbol N.

    東武伊勢崎線 has TI in slot 1 and TS in slot 2, so 浅草 has only a second number: TS01.
    """
    for n in "1234":
        raw, symbol = station["station_number" + n].strip(), line["line_symbol" + n]
        if raw:  # the symbol may be empty: JR 札幌 is plain "01"
            m = re.match(r"([A-Za-z]+)-?(\d.*)$", raw)
            return *(m.groups() if m else (symbol, raw)), line[f"line_symbol{n}_color"], line[f"line_symbol{n}_shape"]
    return "", "", line["line_symbol1_color"], line["line_symbol1_shape"]


# ---------------------------------------------------------------- build

def fail(problems):
    for p in problems:
        print("error:", p, file=sys.stderr)
    sys.exit(f"{len(problems)} problem(s); nothing written")


def load_json(path):
    if not path.exists():
        fail([f"{path} is missing"])
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except ValueError as e:
        fail([f"{path} is not valid JSON: {e}"])


def read_csv(name):
    with open(RAW / name, encoding="utf-8-sig", newline="") as f:
        return [r for r in csv.DictReader(f)]


def components(nodes, links):
    parent = {n: n for n in nodes}

    def find(n):
        while parent[n] != n:
            parent[n] = parent[parent[n]]
            n = parent[n]
        return n
    for a, b in links:
        parent[find(a)] = find(b)
    return len({find(n) for n in nodes})


def build(topology_path, operators_path):
    topo, ops = load_json(topology_path), load_json(operators_path)
    bad, notes = [], []
    operators = {int(o["company_cd"]): o for o in ops}
    companies = {int(c["company_cd"]): c for c in read_csv("companies.csv")}
    excluded_lines = {int(k) for k in topo.get("excludeLines", {})}
    excluded = {int(k) for k in topo.get("excludeStations", {})}
    lines = {int(l["line_cd"]): l for l in read_csv("lines.csv")
             if l["e_status"] == "0" and int(l["line_cd"]) not in excluded_lines}
    on_line = defaultdict(list)
    for s in read_csv("stations.csv"):
        if s["e_status"] == "0" and int(s["line_cd"]) in lines:
            on_line[int(s["line_cd"])].append(s)
    lines = {k: l for k, l in lines.items() if on_line[k]}
    for rows in on_line.values():
        rows.sort(key=lambda s: (int(s["e_sort"]), int(s["station_cd"])))
    raw_stations = {int(s["station_cd"]): s for rows in on_line.values() for s in rows}
    stations = {k: s for k, s in raw_stations.items() if k not in excluded}
    name = lambda i: f"{i} {raw_stations[i]['station_name']}" if i in raw_stations else f"{i} (no such station)"

    # Operators and styles
    overrides = {int(k): int(v) for k, v in topo.get("operatorOverrides", {}).items()}
    fixes = {int(k): v for k, v in (load_json(ROOT / "data/name_fixes.json") | topo.get("nameFixes", {})).items()}
    bad += [f"operatorOverrides: {name(k)}" for k in overrides if k not in stations]
    bad += [f"nameFixes: {name(k)}" for k in fixes if k not in stations]
    bad += [f"excludeStations: {name(k)}" for k in excluded
            if k not in raw_stations and not any(s["station_cd"] == str(k) for s in read_csv("stations.csv"))]
    active = {int(l["company_cd"]) for l in lines.values()} | set(overrides.values())
    templates = set(re.findall(r"\b[a-z]\w*", " ".join(
        re.findall(r"^\s*case ([\w, ]+)$", (ROOT / "Sources/SignKit/TemplateID.swift").read_text(), re.M))))
    operator_rows, style_rows = [], []
    colour = lambda v, where: v.upper() if re.fullmatch(r"#[0-9A-Fa-f]{6}", v or "") else bad.append(f"{where}: bad colour {v!r}")
    for cd in sorted(active):
        o, c = operators.get(cd), companies.get(cd)
        if not o or not c:
            bad.append(f"operator {cd} is not in {'operators.json' if c else 'companies.csv'}")
            continue
        if not any(s.get("lineType") is None and not s.get("lineIds") for s in o["styles"]):
            bad.append(f"operator {cd} {o['shortEn']} has no default style")
        if o["mark"] not in ("jr", "text", "none"):
            bad.append(f"operator {cd}: unknown mark {o['mark']!r}")
        for fix in o.get("lineColorFixes") or {}:
            if not any(l["line_name"] == fix and int(l["company_cd"]) == cd for l in lines.values()):
                bad.append(f"operator {cd}: lineColorFixes names an unknown line {fix}")
        operator_rows.append((cd, c["company_name"], c["company_name_en"], o["shortJa"], o["shortEn"], o["kind"], o["mark"], int(c["e_sort"]),
                              int(o["mark"] == "jr" or bool(o.get("longVowels")))))
        for s in o["styles"]:
            where = f"style of operator {cd} {o['shortEn']}"
            if s["template"] not in templates: bad.append(f"{where}: unknown template {s['template']}")
            if s["signColor"] not in ("line", "brand"): bad.append(f"{where}: signColor {s['signColor']}")
            if s["lead"] not in ("kanji", "kana"): bad.append(f"{where}: lead {s['lead']}")
            if s.get("badge") and s["badge"] not in BADGES: bad.append(f"{where}: badge {s['badge']}")
            accent, mark = s.get("accentColor"), s.get("markColor")
            for line_id in s.get("lineIds") or [None]:
                if line_id is not None and int(line_id) not in lines: bad.append(f"{where}: unknown line {line_id}")
                style_rows.append((
                    cd, line_id and int(line_id), None if line_id else s.get("lineType"), s["template"], s["signColor"],
                    colour(s["brandColor"], where), accent if accent in (None, "line") else colour(accent, where),
                    colour(s["background"], where), colour(s["textColor"], where), mark and colour(mark, where),
                    s["lead"], s.get("badge"), int(s["showsNumber"])))
    if bad:
        fail(bad)

    # Topology. Cuts and joins are written against the full station list; exclusions apply afterwards.
    line_topo = {int(k): v for k, v in topo["lines"].items()}
    bad += [f"topology names an unknown line {k}" for k in line_topo if k not in lines and k not in excluded_lines]
    edges = {}
    for cd in sorted(lines):
        ids, t = [int(s["station_cd"]) for s in on_line[cd]], line_topo.get(cd, {})
        own = dict.fromkeys(zip(ids, ids[1:]))
        for a, b in t.get("cut", []):
            if (int(a), int(b)) in own: del own[int(a), int(b)]
            else: bad.append(f"line {cd}: cut {name(int(a))} -> {name(int(b))} is not a baseline edge")
        for a, b in t.get("join", []):
            if int(a) not in ids or int(b) not in ids: bad.append(f"line {cd}: join {name(int(a))} -> {name(int(b))} leaves the line")
            own[int(a), int(b)] = None
        if t.get("loop"):
            own[ids[-1], ids[0]] = None
        edges.update(dict.fromkeys(own, 0))
    linked = defaultdict(lambda: defaultdict(list))  # line -> foreign station -> own stations continuing to it
    for c in topo.get("continuations", []):
        a, b = int(c["from"]), int(c["to"])
        if c["side"] not in ("next", "prev"): bad.append(f"continuation {name(a)}: side {c['side']!r}")
        # through: 0 = both on one line; else bit 1 = `to` is shown after `from`, bit 2 = `from` is shown before `to`.
        # Not simply symmetric: 直江津 comes after 春日山 on one line and after 黒井 on another.
        edge, bit = ((a, b), 1) if c["side"] == "next" else ((b, a), 2)
        if edges.get(edge) != 0:
            edges[edge] = edges.get(edge, 0) | bit
        if a in stations: linked[int(stations[a]["line_cd"])][b].append(a)
    for a, b in edges:
        if a not in stations or b not in stations: bad.append(f"edge {name(a)} -> {name(b)} has an excluded or missing end")
        elif a == b: bad.append(f"edge from {name(a)} to itself")
    if bad:
        fail(bad)
    for cd in lines:
        ids = [int(s["station_cd"]) for s in on_line[cd] if int(s["station_cd"]) in stations]
        own = [e for e, through in edges.items() if not through and int(stations[e[0]]["line_cd"]) == cd]
        if components(ids, own) > 1 and not line_topo.get(cd, {}).get("disconnected"):
            # A stop recorded only on a parallel line may bridge the gap (三角線 runs through 西熊本).
            bridges = [(v[0], x) for v in linked[cd].values() for x in v[1:]]
            if components(ids, own + bridges) > 1: bad.append(f"line {cd} {lines[cd]['line_name']} falls into {components(ids, own)} pieces")
            else: notes.append(f"line {cd} {lines[cd]['line_name']} is joined up only through a parallel line's station")

    # Lines and stations
    line_rows, station_rows = [], []
    for cd, l in sorted(lines.items()):
        op = int(l["company_cd"])
        line_colour = colour((operators[op].get("lineColorFixes") or {}).get(l["line_name"]) or l["line_color_c"], f"line {cd}")
        line_rows.append((cd, op, half_width(l["line_name"]), hiragana(l["line_name_k"]), plain_latin(l["line_name_rn"]), int(l["line_type"]),
                          line_colour, int(bool(line_topo.get(cd, {}).get("loop"))), int(l["e_sort"])))
        for seq, s in enumerate(s for s in on_line[cd] if int(s["station_cd"]) in stations):
            i, fix = int(s["station_cd"]), fixes.get(int(s["station_cd"]), {})
            kanji = fix.get("kanji") or half_width(strip_subtitle(s["station_name"]))
            reading = strip_subtitle(s["station_name_k"])
            if strip_subtitle(s["station_name"]) != s["station_name"]:
                reading = reading.split("\u3000")[0]
            reading = reading.replace("\u3000", "")
            if "kana" in fix:
                reading = "".join(chr(ord(c) + 0x60) if "ぁ" <= c <= "ゖ" else c for c in fix["kana"])
            kana = fix.get("kana") or kana_reading(kanji, reading)
            romaji = fix.get("romaji") or plain_latin(strip_subtitle(s["station_name_rn"] or ""))
            if not romaji:
                romaji = hepburn(reading)
                notes.append(f"{name(i)}: romaji derived from kana: {romaji}")
            if not (kanji and kana and romaji): bad.append(f"{name(i)}: empty name")
            sign_op = overrides.get(i, op)
            symbol, number, badge_colour, shape = station_number(s, l)
            number = fix.get("number", number)
            pref = int(s["pref_cd"])
            place = locality(PREFECTURES[pref - 1], s["address"])
            if place in PREFECTURES: notes.append(f"{name(i)}: no municipality in address {s['address']!r}")
            station_rows.append((
                i, int(s["station_g_cd"]), cd, sign_op, kanji, kana, romaji, symbol, number, s["three_letter_code"],
                badge_shape(pick_style(operators[sign_op], l), shape),
                colour(badge_colour or line_colour, f"badge of line {cd}"), pref, place, float(s["lat"]), float(s["lon"]), seq,
                long_vowels(romaji, reading) or (romaji if fix.get("romaji") else source_long(s, romaji))))
    if bad:
        fail(bad)

    db = sqlite3.connect(":memory:")
    db.executescript(SCHEMA)
    commit = (RAW / "SOURCE_COMMIT.txt").read_text().split()[0]
    for table, rows in [("meta", [("schema_version", SCHEMA_VERSION), ("source_commit", commit)]), ("operator", operator_rows),
                        ("style", style_rows), ("line", line_rows), ("station", station_rows),
                        ("edge", sorted((a, b, t) for (a, b), t in edges.items()))]:
        db.executemany(f"INSERT INTO {table} VALUES({','.join('?' * len(rows[0]))})", rows)
    db.commit()
    for n in notes:
        print("note:", n)
    return db


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--topology", type=pathlib.Path, default=ROOT / "data/topology.json")
    ap.add_argument("--operators", type=pathlib.Path, default=ROOT / "data/operators.json")
    ap.add_argument("--out", type=pathlib.Path, default=OUT)
    a = ap.parse_args()
    db = build(a.topology, a.operators)
    if a.check:
        if not a.out.exists():
            sys.exit(f"{a.out} does not exist")
        disk = sqlite3.connect(f"{a.out.resolve().as_uri()}?mode=ro", uri=True)
        if list(disk.iterdump()) != list(db.iterdump()):
            sys.exit(f"{a.out} is out of date: run scripts/build_db.py")
        print("up to date")
        return
    a.out.parent.mkdir(parents=True, exist_ok=True)
    temp = a.out.with_suffix(".tmp")
    temp.unlink(missing_ok=True)
    db.execute("VACUUM INTO ?", (str(temp),))
    os.replace(temp, a.out)
    print(", ".join(f"{db.execute(f'SELECT count(*) FROM {t}').fetchone()[0]} {t}" for t in ("operator", "style", "line", "station", "edge")),
          f"-> {a.out} ({a.out.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    main()
