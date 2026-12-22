# Japanese station name signs (駅名標): redraw reference

Researched 2026-12-21.

## How to read this

**Evidence tags**
- **[P]** seen in a Wikimedia Commons photo (file named). Fractions were read by eye from perspective photos, so treat them as **±0.03-0.05**, not as measurements.
- **[W]** stated on ja.wikipedia.
- **[S]** another named source.
- **[GK]** general knowledge, not checked.
- **[?]** unverified.

**Notation**
- `x`, `y` = fraction of panel width / height, origin top-left. `h` = height as a fraction of panel height. Text `y` is the vertical centre.
- "Ratio" = width:height of the real sign.
- Left/right in each section describes the photographed sign. See "Orientation".

**Hexes.** No operator publishes a hex in the sources read. Company and line hexes are ja.wikipedia's community values; many were traced from operator PDFs or websites. Hexes marked `~` are by-eye estimates from photos (lighting-dependent). Tune those against the physical item.

**Adapting to 1.5:1.** Most current signs are wide (about 2.7:1 to 3.6:1). Only the JNR (1.33), JR Hokkaido conventional (~1.4), JR Kyushu conventional (~1.33) and JR Shikoku (~1.8) styles are natively close to a magnet. For the others keep the vertical order and band fractions, enlarge the name block, and let neighbour names condense or wrap.

---

## Orientation: both versions exist

**Yes: one station has signs in both left/right orders.** The neighbour printed on the left is the one physically to your left as you face the sign, so facing the opposite way mirrors it. Photo proof [P]:

| Station | Sign A (left / right) | Sign B (left / right) |
|---|---|---|
| Shin-Kobe (Sanyo Shinkansen) | Shin-Osaka / Nishi-Akashi → (`JR新神戸駅博多方面駅名標.jpg`) | Nishi-Akashi / Shin-Osaka → (`Shin-Kobe Station Sign (JR).jpg`) |
| Imazu (Hanshin) | Nishinomiya / Kusugawa (`阪神今津駅大阪方面駅名標.jpg`) | Kusugawa / Nishinomiya (`阪神今津駅神戸方面駅名標.jpg`) |
| Motomachi (Hanshin) | Nishi-Motomachi / Sannomiya (`Motomachi Station Sign (Hanshin).jpg`) | Kobe-Sannomiya / Nishi-Motomachi (`阪神元町駅1番線駅名標.jpg`) |

(The Imazu file names say which direction the platform serves; their text was read at small size.) No written rule was found; the geometric explanation is inference from these pairs.

**Arrows are a separate setting.** On most operators the arrow marks the *direction of trains from that platform*, not "a neighbour exists" ([W] says this of the JR East notch). Both arrows appear where a platform is used both ways or the design is always symmetric: JR West Kanazawa and Aioi, JR Hokkaido, JR Kyushu, JNR. The Fukui magnet's two arrows are a legitimate variant.

**Recommended app model**
- `leftNeighbour`, `rightNeighbour` (each optional, each allowing 2 names at a junction)
- `arrows: left | right | both | none`
- a **Flip** button that swaps neighbours and arrows together

**Default:** station towards the line's official origin (起点) on the **left**, onward station on the **right**, arrows = both. This matches:
- the Fukui magnet: Awara-Onsen (Tokyo side) left, Echizen-Takefu (Tsuruga side) right
- the ja.wikipedia infobox for Fukui Shinkansen: previous = 芦原温泉, next = 越前たけふ [W]
- JNR and JR Central Numazu: Mishima (Tokyo side) left [P]

**Terminus: general rule.** Omit the missing neighbour *and* its arrow, leave that half empty, and keep the band full width. Per-operator exceptions are below.

---

## JR companies

### JR West: conventional and Shinkansen (Sanyo / Hokuriku) - same layout
[P] `Itoigawa Station JR Shinkansen Ekimeihyo.jpg`, `Kanazawa Station Shinkansen Ekimeihyo 20240429.jpg`, `小松駅駅名標(北陸新幹線).jpg`, `JR Osaka Loopline.jpg`, `Kyoto Station Sign (Sanin Main Line).jpg`, `Hakata-Minami Station sign 20170128.jpg`. [W]: JR West uses one style for both.

- **Ratio** ~3.6. Panel warm white. **Kanji dominant.**
- **JR mark** (blue) x 0.17-0.24, y 0.16, h 0.15: just left of the kanji, *not* in the far corner on real signs. (The magnet puts it top-left.)
- **Kanji** heavy gothic, black, centred, y 0.26, h 0.31, very wide tracking for 2-3 characters (three characters span x 0.31-0.70).
- **Kana + romaji** on *one* line, y 0.59, h 0.17: hiragana left, romaji right, centred as a pair, gap about one character. Black, bold.
- **Band** solid, full bleed, y 0.75-1.00 (magnet: 0.72-1.00). Shinkansen = blue; conventional = line colour (red Osaka Loop, violet San'in/Sagano, brown Nara, teal Kabe).
- **Neighbours** inside the band, white: hiragana y 0.83, romaji y 0.94 (smaller). Left block starts x 0.06, or x 0.12 after an arrow. Right block ends before the arrow at x 0.90.
- **Arrow** white, thin-stroked "→" with open 90° head, h ~0.15, at x 0.92-0.98 (mirror for left).
- **Current station marker:** none.
- **Terminus:** one neighbour and one arrow; the band stays full width with the other side blank.
- **Area badge:** small blue square with one white kanji (京, 阪, 神, 広) at x 0.95, y 0.15 (fare-zone marker). Optional.
- **Numbering:** JR West prints numbers only on *vertical* hiragana signs, not on horizontal ones [W]. Default off.
- **Type:** Japanese heavy gothic, looks like Shin Go [?]. Latin: Frutiger adopted with the route-letter signage refresh [W], and visible at Itoigawa; older signs use a Helvetica-like face [P].

### JR East: conventional
[P] `JREast-Yamanote-line-JY01-Tokyo-...182036.jpg`, `JREast-Keihin-tohoku-line-JK26-Tokyo-...182019.jpg`, `JRE-Station signboard.jpg`, `Gala-Yuzawa Station train station sign 2018.jpg`

- **Ratio** ~3.5. White. **Kanji dominant** (current). The older JR East design was hiragana-dominant and is being replaced [W][S trafficnews].
- **Kanji** centred, y 0.17, h 0.25, black. **Hiragana** tiny, directly under, y 0.40.
- **Band** company green, x 0.05-0.93, y 0.50-0.72. The travel-direction end is a **point** (the whole band becomes an arrow, tip about half a band-height long); the other end is cut square.
- **Current marker:** a **square in the line colour** set into the band at x 0.50, full band height, slightly wider than tall.
- **Neighbours:** **white kanji inside the band** (left x 0.07, right ends x 0.86); black romaji *under* the band at y 0.85. The next station is set larger than the previous.
- **Own romaji** bold, centred under the band at y 0.85.
- **Number badge** left of the kanji (x 0.28-0.36): rounded square, white fill, thick line-colour outline, black two-letter code over a two-digit number.
- **3-letter code:** at major interchanges the badge sits in a larger **black** rounded box with the code (TYO, SJK, SBY, UEN...) in white above it [P][W].
- The next station's badge appears small beside its romaji.
- Fare-zone boxes (山, 区): small outlined squares top right. Chinese/Korean tiny, right of the kanji. Both optional.
- **Junction:** the band forks into two 45° branches, one name in each. **Terminus:** only one side pointed, other side square and blank.
- **Type:** looks like Shin Go + Helvetica [P, ?]. Gona was used in the 1989 Shinjuku sign scheme [W].

### JR East: Shinkansen
[P] `Omiya Station sign, Tohoku Shinkansen.jpg`, `高崎駅名標（新幹線）.jpg`, `JR Karuizawa Sta. - panoramio.jpg`. Same as conventional [W], with **no line-colour square and no number badge**: plain green arrow band, white kanji neighbours in the band, romaji below. Takasaki shows the forked version.

### JR Central: conventional
[P] `Tajimi Station-Running in board CI.jpg`, `Koizumi Station-Running in board.jpg`, `JR東海 三河三谷駅 駅名標 20250211 1246.jpg`

- **Ratio** ~2.7. White. **Hiragana dominant.**
- **JR mark** orange, x 0.03-0.13, y 0.10-0.28, tiny "JR東海" beneath.
- **Hiragana** centred, y 0.21, h 0.27, wide tracking. **Kanji** y 0.45, h 0.14, wide tracking.
- **Band** orange, full bleed, no arrows, y 0.57-0.72, own **romaji in white centred inside it**.
- **Bottom row** (white): neighbours in hiragana y 0.79 with romaji y 0.89, at x 0.04 and right-aligned x 0.96. **Address in parentheses** centred at y 0.81: `（岐阜県多治見市）`. Ward only for designated cities, e.g. 静岡市葵区 [W].
- **No arrow, no current marker.**
- **Number badge** x 0.87-0.97, y 0.27-0.57: square; upper third line colour with white letters (CA, CF, CI), lower part white with black number, thin line-colour border.
- **Terminus:** missing side blank, band unchanged.
- **Type:** Sumi-maru Gothic (スミ丸ゴシック) for hiragana, JNR-L for kanji/Latin [W]. Recent signs show a Frutiger-like Latin [P].

### JR Central: Tokaido Shinkansen
[P] `SN-Toyohashi-station-name-board-002.jpg`, `Mishima Station Sign (Tokaido Shinkansen).jpg`, `Kyoto Station Sign (Tokaido Shinkansen).jpg`

- **Ratio** ~3.5. White. **Kanji dominant**, y 0.23, h 0.24.
- **Hiragana** y 0.44, **romaji** y 0.59, stacked and centred, similar sizes.
- **Line:** thin **orange** (not blue) rule, full width, y 0.69-0.76. Arrow = **single upper barb**: at the travel end the top edge rises in a right-triangle to y ~0.63 while the bottom edge stays straight.
- **Neighbours** black, below the line: hiragana y 0.83, romaji y 0.92.
- **JR mark** orange, x 0.07-0.15, y 0.20. No numbering, no address.
- **Terminus:** [?] expected to be one neighbour only.

### JR Hokkaido: conventional
[P] `Biei-STA Name-board.jpg`, `Asahikawa sta-sign.JPG`

- **Ratio** ~1.4. White. **Hiragana dominant**, y 0.17, h 0.20, very wide tracking. **Kanji** y 0.40, h 0.11.
- **Band** light green, x 0.04-0.96, y 0.52-0.65, **pointed at both ends**, own **romaji white and bold inside**. **White circles** (diameter ~0.7 band height) at x 0.15 and 0.84 represent the *neighbours*. No current marker.
- **Neighbours** black, below: hiragana y 0.79, romaji y 0.88. A second name stacks beneath at a junction.
- **Number badge** x 0.86, y 0.38: **circle**, white fill, coloured ring, black letter over number (F/37, A/28).
- **Terminus:** [?] for conventional signs; copy the Shinkansen rule.
- **Type:** Sumi-maru persists on pillar signs [W]; platform signs look like modern gothic + Helvetica [P].

### JR Hokkaido: Shinkansen
[P] `JR Hokkaido Shinkansen Kikonai Station-name signboard.jpg`, `新函館北斗駅 新幹線駅名標 20240831.jpg`

Ratio ~3.3. Hiragana y 0.19, kanji y 0.44. Green band with a vertical gradient, y 0.56-0.74, white romaji inside, **double white chevrons** cut into each pointed end. Neighbours below. Shinkansen pictogram top left, green JR mark top right. **Terminus:** blank end cut square with no chevrons, one neighbour.

### JR Shikoku
[P] `JR四国 牟岐線 阿波海南駅...jpg`, `Sako Station Sign (JR).jpg`, `Takamatsu Station Sign2019.jpg`

- **Ratio** ~1.8. White. **Kanji dominant**, y 0.33, h 0.21, with **furigana above** (y 0.16). Small bold **romaji below** (y 0.50).
- **JR mark** light blue, x 0.04-0.13, y 0.11.
- **Band** light blue, full bleed, y 0.57-0.81. Neighbours inside in **white hiragana with romaji beneath**, each with a small number circle on the outer side. **Small white triangles** at the extreme edges.
- **Footer** white, y 0.81-1.00: address in parentheses, centred.
- **Number badge** x 0.87, y 0.33: **circle** with coloured ring, black letter over number. Two stack vertically at a junction.
- **Terminus:** one neighbour, one triangle (Awa-Kainan).

### JR Kyushu: conventional
[P] `Akama Station Sign 3.jpg`, `Jigenji Station 3.JPG`, `Tosu Station Sign 2.jpg`

- **Ratio** ~1.33. White. **Hiragana dominant, no band** [W].
- Centred stack: hiragana y 0.19 (h 0.16) → **ROMAJI CAPS** y 0.35 → kanji y 0.45 → address in parentheses y 0.53.
- **Arrows:** long, slim **solid red isosceles triangles** pointing outward, y 0.68, x 0.10-0.31 and 0.68-0.91, height ~1/5 of length.
- **Illustration:** red line-art local symbol in a rounded square, x 0.40-0.60, y 0.62-0.90. Make this a user image/SF Symbol slot.
- **Neighbours** below the arrows: hiragana y 0.80, ROMAJI CAPS y 0.87.
- **Number badge** x 0.03-0.16, y 0.10-0.28: rounded square, red upper part with white letters (JA), white lower part with black number.
- **Terminus:** [?] omit triangle and name.
- **Type:** Shin Go is documented on JR Kyushu signs [W].
- Newer locally themed signs exist (`Aoshima Station Sign 20260612.jpg`).

### Kyushu / Nishi-Kyushu Shinkansen
[P] `Kumamoto Station Sign (Kyushu Shinkansen).jpg`, `Kagoshima-Chuo Station Sign (Kyushu Shinkansen).jpg`. Same idea on a **blue/navy panel with white text and white triangles** [W]. Stack: hiragana, romaji (mixed case), kanji, address. No illustration. Triangles at x 0.08 and 0.85, y ~0.45, neighbours beneath. Nishi-Kyushu: white panel, black text, red arrows [W]. Terminus (Kagoshima-Chuo): one triangle, one name.

---

## Subways

### Tokyo Metro
[P] `TokyoMetro-G13-Kanda-station-sign-20170907-170454.jpg`, `TokyoMetro-G01-Shibuya-...130833.jpg`

- A shallow header (~7.5:1) over a line map. White, black text. Some have a line-colour strip along the top.
- **Centre group in one row:** big **ring badge** (x 0.42-0.51), **kanji** (0.53-0.67), then a two-line column: hiragana over larger **romaji** (0.69-0.83).
- **Next station only**, on the side trains travel towards: small ring + tiny hiragana / kanji / romaji. The black arrow sits under the ring (left) or beside the name (right). The previous station is not shown in the header.
- **Ring:** thick line-colour ring (stroke ~0.16 of diameter), white centre, black letter over larger number.
- **For 1.5:1:** ring + kanji on the top row, hiragana and romaji under it, then a line-colour strip with the neighbours beneath. This is a design adaptation, not a real sign.
- **Terminus:** arrow only on the side with a next station.
- **Type:** Shin Go [S toyokeizai]; Frutiger Latin [W].

### Toei Subway
[P] `Toei-subway-A05-Gotanda-station-sign-20191210-143940.jpg`, `Toei-subway-E07-Kasuga-...jpg`

Close to Tokyo Metro ([W]: signs updated from about 2010 to a similar design). Differences: a **line-colour strip across the full top** (~h 0.15-0.20), a larger black arrow at the far edge, and next-station text *between* arrow and small ring. Order: ring, kanji, then hiragana/romaji column. Romaji omits macrons [W]. **Ring** is visibly thinner than Tokyo Metro's.

### Osaka Metro
[P] `Esaka Station Sign.jpg`, `Noda-Hanshin Station Sign.jpg`, `北花田駅1番線駅名標.jpg`; newer style `Namba Station Sign (Midosuji Line) 3.jpg`

- **Kanji dominant**, y 0.17, small hiragana beneath y 0.33.
- **Badge:** plain **solid line-colour rectangle, square corners, white condensed text on one line** (M11), right of the kanji.
- **Band** line colour, full bleed, y 0.43-0.60, own **romaji white and bold inside**, a **white circle near each end that has a neighbour**.
- **Neighbours** black below: hiragana, romaji, small number rectangles. No arrows, or white `»»` chevrons in the band on some.
- **Terminus:** circle and name only on the live side; band still full width.
- **Newer style:** Ⓜ line logo top left; the thinner band carries numbers (M19 ‹‹ M20 M21); neighbours in kanji. Yumeshima (2025) uses a dark panel with a green line.
- **Type:** [?].

---

## Private railways

### Tokyu
[P] `Tokyu-railway-TY07-Jiyugaoka-...155001.jpg`, `Tokyu-railway-TY04-Yutenji-...jpg`. Ratio ~3.7. **Dark grey panel** (`~#4A4A4E`), white text. **Kanji** y 0.20, romaji y 0.38. **Line-colour band** full width y 0.50-0.63. Own **badge sits on the band** at centre, taller than it: rounded square, line-colour fill, white outline and text (TY/07). Neighbour badges smaller on the band; the greyed previous station may have none. **Hiragana below** the badge, y 0.80. Neighbours below in kanji + romaji; thin white arrow next to the next station; the previous station is dimmed. Shibuya splits the band into two colours at centre.

### Odakyu
[P] `Odakyu-electric-railway-OE02-Chuo-rinkan-...122648.jpg`, `Odakyu Ebina station sign board 20240106 122732.jpg`. Ratio ~3.2. White. **Kanji** y 0.20, romaji y 0.42. **Blue band** full bleed y 0.56-0.69, **pale square at centre** = current station, small white arrow at the travel end. Below: neighbours as kanji + small romaji on one line; **own hiragana centred** y 0.80. **Badge** left of kanji: a "squircle" with thick blue outline, blue text (OE/02).

### Keio
[P] `Keio-railway-KO04-Sasazuka-...160629.jpg`, `Keio-railway-IN08-Meidaimae-...jpg`. Ratio ~4.3. White. **Kanji** y 0.23, hiragana + romaji on one line y 0.45. **Two stacked stripes**, magenta over navy, y 0.58-0.76, ends slanted. **Neighbours sit on the stripes** as upright rounded rectangles at x 0.13 and 0.85: **black = next, grey = previous**, their names above (badge, kanji, romaji). No current marker, no arrow. **Badge:** filled circle, white text. Lettering is dark brown, not black; Shin Go for Japanese and Latin [S sansaibooks]. **Terminus:** stripes stay full width, one marker (Shinjuku).

### Seibu
[P] `Seibu-railway-SI06-Nerima-...083022.jpg`, `Seibu-railway-SS02-Takadanobaba-...jpg`. **Split panel:** white top y 0-0.45; thin **green line** ~0.45-0.50; **blue lower half** to 1.00. Kanji (black) in the white half with furigana **above**, badge to its left. In the blue: own **romaji white, centred, top**; neighbours white (furigana, kanji, romaji) in the lower corners; **large white arrow** beside the next station. **Badge:** rounded square, line-colour fill, letters white on top, number in a white lower box.

### Tobu
[P] `Kita-Senju Station Sign (Tobu Isesaki Line).jpg`, `Tobu-railway-TN56-Kinugawa-onsen-...jpg`; Tojo variant `Narimasu Station sign 20130830.jpg`. White. **Hiragana dominant** y 0.25; kanji + romaji on one line y 0.48. **Orange band** y 0.60-0.70 with a **slanted cut** at the travel end, thin **blue rule** under it, **white circle at centre** = current station. Below: neighbours in hiragana + romaji, **address in parentheses** centred. **Badge** left of name: rounded square, navy double outline, white fill. The Tojo Line uses a different system [W]: kanji-dominant with a blue band.

### Keikyu
[P] `Keikyu-railway-KK18-Zoshiki-...105549.jpg`, `Keikyu-railway-KK20-Keikyu-kawasaki-...jpg`. Ratio ~3.5. **Navy panel** (`~#1B2A6B`), white text. KEIKYU logo top left. **Hiragana above** y 0.11, **kanji** y 0.33 (h 0.28), romaji y 0.54. **Rule:** white with a light-blue edge, full width, y 0.62-0.67. Below: neighbours kanji + romaji; **white arrow in the middle** (x 0.50) pointing to the next station; next station carries a badge. **Badge:** white circle, light-blue ring, navy text. White-panel/navy-text inversion at Haneda (`Haneda Airport Terminal 1·2 Station name sign.jpg`).

### Keisei
[P] `Keisei-railway-KS04-Machiya-...120517.jpg`, `Keisei-railway-KS01-Keisei-ueno-...jpg`. Ratio ~5.5. White. **Thin blue line** at y 0.55 running from the edges and **broken by the name block**. **Own ring badge sits on the line**, large, beside the name. Name block stacked: hiragana, **kanji**, romaji. Neighbours sit above the line (small ring + kanji), romaji below it; small blue arrow beside the next station; previous station greyed. **Terminus (Ueno):** a line stub remains on the dead side with no name.

### Kintetsu
[P] `Fuse Station Sign (Osaka Line).jpg`, `Ise-Nakagawa Station sign 20180923.jpg`. Ratio ~2.9. White. **Kanji** y 0.22, hiragana y 0.43. **Black band** full bleed y 0.53-0.68, white **romaji inside**, white arrow at the travel end. Below: neighbours in kanji + romaji. **Badge:** solid line-colour **rectangle**, white one-line text (D06), large, right of the kanji; small ones by neighbours. Older version adds a red-orange stripe under the black band (Kintetsu-Nara). **Type:** Iwata UD Gothic since about 2009 [W].

### Hankyu
[P] `Rokko Station Sign.jpg`, `Kobe-Sannomiya Station Sign (Hankyu).jpg`. Ratio ~2.1. **Very dark navy panel, large rounded corners, silver frame**, white text. **Hiragana dominant** y 0.22, kanji y 0.42, romaji y 0.55. Thin **white rule** y 0.66. Below: neighbours in hiragana + romaji. **Arrow:** red-orange **dart** (triangle with a notched back) with pale outline, at the travel end only. **Badge:** white circle, line-colour ring and text (HK/13). **Type:** Iwata UD Maru Gothic; formerly Nar [W]. The hiragana-dominant layout is a deliberate, continuing policy [W].

### Hanshin
[P] `阪神元町駅1番線駅名標.jpg`, `Motomachi Station Sign (Hanshin).jpg`. Ratio ~3. **Bright blue panel**, white text ([W]: blue base with white text since 2009). **Kanji** y 0.37 with small furigana above. Thin **white rule** y 0.54 that ends in **triple chevrons ‹‹‹** at the travel end. Romaji **under** the rule y 0.63. Neighbours in hiragana + romaji y 0.83. **Badge:** white circle, blue text (HS/33).

### Keihan
[P] `京阪本線 京橋駅駅名標.jpg`, `Gion-shijo Station Sign.jpg`. Ratio ~2.6. **Blue panel with fine horizontal pinstripes** on the upper half. **Kanji** white y 0.24, hiragana y 0.43. **White band** full width y 0.60-0.71, **cut into arrow-shaped segments** by blue chevrons pointing in the travel direction; own romaji in navy at centre; next station's number at one end, **blue dot** at the previous end. Neighbours white, kanji + romaji below. KEIHAN logo bottom centre. **Badge:** two-part box, "KH" white on black, number black on white.

### Nankai
- **New (2025 onward)** [P] `Nankai Sakaihigashi Sign2026.jpg` [W]: ratio ~2.1. **Charcoal panel** (`~#454A47`), white text. Kanji y 0.24; **hiragana | romaji** on one line split by a green vertical bar, y 0.45. **Line-colour band** y 0.60-0.65 with a halftone fade at one end and a **diagonal slash gap** near the travel end. Own **number in a white circle at centre**, y 0.76; neighbours kanji + romaji with circle badges. **White footer** y 0.90-1.00 with the NANKAI logo.
- **1993-2025** [P] `Nankai Mikkaichicho.jpg`: pale panel. Hiragana dominant, kanji, ROMAJI CAPS. Number in a **black ellipse** top right. Grey strip y 0.72-0.88 with neighbours in kanji and **black arrow in a white circle** at each edge; line-colour strip to 1.00 with neighbour ROMAJI in white.

### Meitetsu
[P] `MT-Chiryū Station-Running in board 2023.jpg`, `Konomiya Station Sign.jpg`, `Meitetsu-Gifu Station Sign (Nagoya Main Line).jpg`. Ratio ~2.3. White, **dark navy text**. Logo top left. **Kanji** y 0.20, hiragana y 0.42, **ROMAJI CAPS** y 0.57. **Tri-colour bar** y 0.66-0.73: light blue / red / blue, all cuts and both ends slanted the same way (like `/`); red is the centre fifth. It is always the same, so it is a company motif, not a line colour or arrow. Neighbours below: kanji + ROMAJI CAPS. **Badge** top right: red rounded square, white letters, number in a white lower box. **Terminus:** bar unchanged, one name.

### Nishitetsu
[P] `Omuta Station Sign (Nishitetsu) 3.jpg`, `Yakuin Station Sign (Nishitetsu).jpg`. White, **blue text**. **Hiragana dominant** y 0.22; kanji and romaji stacked beneath, centred. **Two red bars** from the panel edges towards the centre (y 0.45-0.62), stopping short of the name; a **white triangle** in each shows direction. Neighbours below the bars in hiragana + romaji. **Badge** under the romaji: small box, blue left half with white letter, white right half with number (T|50). At the terminus (Omuta) the dead-side bar stays, without a triangle. Themed purple version at Murasaki.

---

## Historic

### JNR standard (国鉄)
[P] `Numazu Station Sign 19861229.jpg`, `Miyajimaguchi Station-02.jpg`, `Fuchū-Hommachi Station Sign 19861123.jpg`

- **Real sizes** [W]: type 1 = 90 cm H × 120 cm W (**1.33**), type 2 = 80 × 110 (1.375), illuminated type 431 = 75 × 133 (1.77).
- White/cream panel, **all black, no colour**.
- Centred stack: **hiragana** y 0.20 (h 0.21, very wide tracking) → kanji y 0.39, small, very wide → **ROMAJI CAPS** y 0.50 → address in parentheses y 0.62.
- **T-arrow:** thin horizontal rule y 0.70, x 0.06-0.94, with a small solid slim arrowhead at each end; a short **vertical bar** drops from its centre (y 0.72-0.92) and separates the neighbours.
- **Neighbours:** hiragana y 0.78, ROMAJI CAPS y 0.89, each spread across its half.
- **Terminus:** arrowhead only at the live end, vertical bar stays, other half empty (Fuchū-Hommachi).
- **Type:** Sumi-maru Gothic (rounded-corner gothic), standardised 1960 [S toyokeizai]. JR Central holds the rights [W].

### Classic rural / pre-war
[P] `Nirasaki Station in Pre-war Showa era.JPG`, `20120816-西岸駅...jpg`. White board slotted into a **torii-shaped wooden frame**, name in **brush-style hiragana**, black [W]. Pre-war examples read **right to left**. Layout as JNR but less regular, neighbours in a bottom strip. For the app: JNR layout + brush/hand-painted face + optional wood frame, slightly aged cream (`~#F4EFE0`). **Pillar signs** (柱用, 75 × 15 cm): vertical hiragana, white on navy [W]; a possible bonus format.

---

## Colour tables

### Company colours
Column A = ja.wikipedia corporate-colour table (JR) [W]. Column B = `社色` accent in ja.wikipedia station infoboxes (community convention, **not official**) [W].

| Operator | A | B | Notes for signs |
|---|---|---|---|
| JR Hokkaido | #03C13D | #2CB431 | band photographs as `~#6CBF4B` |
| JR East | #378640 | #008000 | band |
| JR Central | #FF7E1C | #F77321 | band photographs redder, `~#E8612C` |
| JR West | #0072BA | #0072BC | JR mark; Shinkansen band |
| JR Shikoku | #00ACD1 | #1CADCA | band photographs as `~#3FA0DC` |
| JR Kyushu | #F62E36 | #FF0000 | triangles photograph as `~#C8202F` |
| Tokyo Metro | "bright blue" [W], no hex found | - | use line colours |
| Toei | - | - | use line colours; #009F40 is only a commented-out value in the article source |
| Osaka Metro | blue [W] | #33328B | use line colours |
| Tokyu | red [W] | #EE0011 | |
| Odakyu | - | #2288CC | line = same |
| Keio | - | #DD0077 | Inokashira #000088 |
| Seibu | - | #3366CC | sign blue `~#1F3FA0` |
| Tobu | - | #0F6CC3 | sign band `~#F39A2D` |
| Keikyu | - | #00BFFF | number text #00386D |
| Keisei | - | #1155CC | number ring #005AAA |
| Kintetsu | - | #CC0033 | sign band black |
| Hankyu | maroon [GK] | #702029 | sign panel `~#14183F`, not maroon |
| Hanshin | - | #1F64B1 | sign panel `~#1550C8` |
| Keihan | - | #5BA094 | sign blue: line hex #1D2088 |
| Nankai | "fine red" + "bright orange" [W] | #FE4D11 | |
| Meitetsu | "Meitetsu Blue" + "Green" [W] | #FF3333 | badge #CE1929 |
| Nishitetsu | blue / yellow / red [W] | #003399 | bars `~#D22630` |
| JNR | none | - | black on white |

### Shinkansen
| Line | Hex | Source |
|---|---|---|
| Tokaido (map colour) | #0072BA | [W]. Sign line is JR Central **orange** |
| Sanyo, Hokuriku (JR West) | #0072BA | [W]. Backlit signs photograph as a deeper `~#1F4FC0` |
| Tohoku, Joetsu, Hokuriku (JR East) | #008000 | [W] |
| Yamagata / Akita | #EE7B28 / #ED4399 | [W] |
| Hokkaido, Kyushu, Nishi-Kyushu | none defined | [W]. Use JR Hokkaido green; navy `~#14206B`; white/red |
| JR East departure-board codes | Tohoku #41934C, Yamagata #F36221, Akita #ED4399, Hokkaido #9ACD32, Joetsu #F58D79, Hokuriku #6A3D98 | [W]. Not used on name signs |

ayaito.net gives simplified alternatives (#0000FF blue group, #008000 green group) without a source. **For the magnet, match the blue to the physical item.**

### Line colours for signs and badges [W]
- **JR East:** JY #9ACD32, JK #00B2E5, JC #F15A22, JB #FFD400, JA #00AC9A, JJ/JL #00B261, JE #C9252F, JM #F15A22, JN #FFD400, JI #FFD400, JH #80C342, JT/JU #F68B1E, JO #0067C0.
- **JR West, Kinki:** Kyoto/Kobe/Biwako #0072BC, Kosei #00ACD1, Nara #AA731C, Sagano/San'in #878DDC, Osaka Higashi #347293, Takarazuka #FFBA00, Gakkentoshi/Tozai #FF1493, Osaka Loop #E80000, Yumesaki #0A318E, Yamatoji #00B178, Hanwa #FF8E1F, Wakayama #F79FBA.
- **JR West, Hiroshima:** Sanyo R #EC3932, G #61B24C, Kure Y #EE8F17, Kabe B #09C0B0, Geibi P #8F7DB9.
- **JR Central:** Tokaido CA #FF7322, Gotemba CB #3F743A, Minobu CC #61379D, Iida CD #65ABDC, Taketoyo CE #89522B, Chuo CF #28709B, Takayama CG #A61E12, Taita CI #CABA4C, Kansai CJ #36BE90.
- **JR Hokkaido:** H #0072BC, A #F7931D, W #954A35, K #8CC63E, AP #00B2EB, S #ED1C23, G #00A54F, T #F6989D, F #AA5EA6, B #EF59A1.
- **JR Shikoku:** Y/U #FBAF18, S #98A9D6, D/K #E25885, T #8AC53E, B #2A6482, G #009257, N #8C2C5F, M #00B5AD.
- **JR Kyushu:** JA/JB #EE3D49, JC #FAAF18, JD/JE/JF #0095D9, JG #36B558, JH #FAAF18, JI #B96F30, JJ/JK #8F3E97.
- **Tokyo Metro** (current set): G #FF9500, M #F62E36, H #B5B5AC, T #009BBF, C #00BB85, Y #C1A470, Z #8F76D6, N #00AC9B, F #9C5E31.
- **Toei:** A #EC6E65, I #006AB8, S #B0BF1E, E #CD045B. (Another article gives A #E83E2F.)
- **Osaka Metro:** M #E5171F, T #522886, Y #0078BA, C #019A66, S #E44D93, K #814721, N #A9CC51, I #EE7B1A, P #00A0DE.
- **Tokyu:** TY #DA0442, MG #009CD2, SH #8A1186, DT #20A288, OM #F18C43, IK #EE86A7, TM #AE0378.
- **Seibu:** SI #FF6600, SS #0099CC, ST #FFCC33, SK #33CC66, SY #FF3333, SW #FF6600.
- **Tobu:** TS #0067C0, TI #ED1A3D, TN orange (#FFA500), TD #00BFFF, TJ #004098.
- **Keisei:** Main #0060B0, Oshiage #CD66FF, Kanamachi #FF0000, Chiba #FF1E56, Matsudo #A97344, Narita Sky Access #FF8620.
- **Kintetsu:** A #D21644, B #FAB202, D #4694D1, E #153F97, M #00B3C1, F #028E46.
- **Hankyu:** Kobe #007AC4, Takarazuka #F26627, Kyoto #2A9B50.
- **Nankai:** Main #0077CE, Koya #11823C, Airport #594BAC, Semboku #99C221.
- **Meitetsu (badge):** NH/TK #CE1929, GN/MU #6558A5, TT/MY #9AAB43, TA #0072BC, CH #6C6D70, KC #00AEEF, IY #07914B, ST #802990, KM #EF59A1.

---

## Typefaces and macOS substitutes

Shin Go, Iwata UD, Sumi-maru and Frutiger are commercial or proprietary and are not known to ship with macOS. Suggestions [GK], to be checked in the font picker:

| Real face | Use instead |
|---|---|
| Shin Go / heavy gothic | Hiragino Sans W6-W8 |
| Iwata UD Maru, Nar | Hiragino Maru Gothic ProN W4 (single weight; add a stroke for bold) |
| Sumi-maru Gothic | Hiragino Sans W7 with slightly rounded outline corners |
| Helvetica | Helvetica / Helvetica Neue Bold |
| Frutiger | Noto Sans or Open Sans SemiBold (SIL OFL; bundle) |
| Brush signs | Hiragino Mincho as a fallback; an OFL brush font is better |

Convert text to outlines on export so the laser software does not need the fonts.

## Shared drawing primitives
- **Badges:** `roundedSquareOutline` (JR East, Tobu), `roundedSquareFilled` (Tokyu), `squircle` (Odakyu), `headerSquare` (JR Central, JR Kyushu, Seibu, Meitetsu: coloured top with letters, white bottom with number), `ring` (Tokyo Metro, Toei, JR Hokkaido, JR Shikoku, Keikyu, Keisei, Hankyu), `disc` (Keio, Hanshin, Nankai), `rect` (Osaka Metro, Kintetsu), `splitBox` (Keihan, Nishitetsu), plus the JR East `codeBox` wrapper.
- **Arrows:** `thinArrow`, `bandPoint`, `halfBarb`, `slimTriangle`, `dart`, `chevrons`, `slantCut`, `none`.
- **Current markers:** `none`, `square`, `circle`, `badgeOnLine`.

## Gaps and cautions
- Not confirmed by photo: JR Central Shinkansen, JR Hokkaido conventional and JR Kyushu conventional termini; Osaka Metro and most private-railway typefaces.
- No Commons photo of the actual Fukui Shinkansen platform sign was found. Its layout is inferred from Komatsu, Kanazawa and Itoigawa (same line and operator).
- Older sign generations coexist with the ones described. Each section describes the newest common type seen in photos.
- JR marks and private-railway logos are trademarks. Consider keeping them optional and user-supplied, especially for anything sold.

## Sources
- ja.wikipedia: [駅名標](https://ja.wikipedia.org/wiki/駅名標), [日本の鉄道ラインカラー一覧](https://ja.wikipedia.org/wiki/日本の鉄道ラインカラー一覧), [駅ナンバリング](https://ja.wikipedia.org/wiki/駅ナンバリング), [サインシステム](https://ja.wikipedia.org/wiki/サインシステム), [新ゴ](https://ja.wikipedia.org/wiki/新ゴ), [ナール](https://ja.wikipedia.org/wiki/ナール), [Frutiger](https://ja.wikipedia.org/wiki/Frutiger), and the operator and station articles
- Photos: [Commons, station signs in Japan by company](https://commons.wikimedia.org/wiki/Category:Train_station_signs_in_Japan_by_company) (open any file as `commons.wikimedia.org/wiki/File:<name>`)
- [trafficnews.jp: JR East hiragana to kanji](https://trafficnews.jp/post/117837)
- [Toyo Keizai: JNR lettering](https://toyokeizai.net/articles/-/251768?display=b), [Toyo Keizai: Tokyo Metro type](https://toyokeizai.net/articles/-/105911?display=b)
- [Sansai Books: Keio signs](https://old.sansaibooks.co.jp/articles/%e9%a7%85%e5%90%8d%e6%a8%99%e3%82%82%e3%81%98%e9%89%84)
- [ayaito.net: JR colour codes](https://ayaito.net/webtips/color_code/164/)
- Further reading, not consulted: 石川祐基『もじ鉄』, a book identifying the typeface of every operator's name signs

## Proposed templates (cover every operator)

| # | Template | Operators | Key parameters |
|---|---|---|---|
| 1 | **BaseBand**: name on white, neighbours inside a solid lower band | JR West (conv. + Shinkansen), JR Shikoku, Seibu | band height (0.28 / 0.24 + footer / 0.50), furigana position |
| 2 | **ArrowBand**: mid band ends in a point, white kanji neighbours in it | JR East (conv. + Shinkansen) | line square on/off, badge, fork |
| 3 | **CaptionBand**: mid band holds own romaji, neighbours below | JR Central conv., JR Hokkaido (conv. + Shinkansen), Osaka Metro, Kintetsu | end shape, circles, address, dominant script |
| 4 | **ThinLine**: slim stripe, everything else black on white | JR Central Shinkansen, Tobu, Meitetsu | half barb / slant + circle / tri-colour |
| 5 | **Triangles**: no continuous band, large arrows | JR Kyushu (conv. + Shinkansen), Nishitetsu | panel colour, illustration slot, bars |
| 6 | **JNR**: black T-arrow | JNR, classic rural | clean / brush, wood frame |
| 7 | **MetroRing**: large ring beside kanji | Tokyo Metro, Toei | ring weight, top strip |
| 8 | **LineDiagram**: markers or badge on the line | Tokyu (dark), Odakyu, Keio, Keisei | marker type, panel colour |
| 9 | **DarkPanel**: white text on a coloured panel with a rule | Keikyu, Hankyu, Hanshin, Keihan, Nankai (new) | rule style, arrow, corner radius |

A custom (non-Japanese) station can use any of them. Templates 1, 3 and 6 need the fewest operator-specific parts.
