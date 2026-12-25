# Ekimei Studio

A Mac app for making Japanese station signs (駅名標) as magnets.

Find a station on a map of Japan and its sign appears in the style of the railway that runs it, with the right line colour and neighbouring stations. Change anything, or write a sign for a place of your own, then export a file for a UV printer.

![Rail map around Shibuya](docs/screenshots/rail-shibuya.png)

| | |
|---|---|
| ![Finding a prefecture](docs/screenshots/hover-prefecture.png) | ![Checking the words](docs/screenshots/words.png) |
| ![Choosing a size](docs/screenshots/size.png) | ![Ready to print](docs/screenshots/print.png) |

## How it works

1. **Station:** go from Japan to a prefecture, a city and a rail map, or search by name or station number.
2. **Words:** check the names and the next stations.
3. **Look:** choose a railway's style, colours and type.
4. **Size:** a 60 × 40 mm magnet, a long platform sign, or any size.
5. **Print:** export PNG, PDF or SVG, mirrored for the back of clear acrylic. A print sheet fills the printer bed with many signs.

It was made with the xTool O1 Omni in mind. Colours are close matches, so print a test piece first.

## Build it

You need macOS 15 or later and Swift 6 (Xcode or the Command Line Tools).

```sh
scripts/make_app.sh   # dist/Ekimei Studio.app
scripts/make_dmg.sh   # dist/Ekimei Studio.dmg
```

## Data and credits

- Stations and lines: [TinyKitten](https://github.com/TinyKitten), MIT licence, in [data/raw](data/raw/LICENSE).
- Prefecture and city outlines: 国土数値情報（行政区域データ）（国土交通省）を加工して作成. Made by processing National Land Numerical Information (administrative areas) from Japan's Ministry of Land, Infrastructure, Transport and Tourism, as simplified by [SmartNews Media Research Institute](https://github.com/smartnews-smri/japan-topography).
- Romanised city names: Japan Post's postcode file.

This is an unofficial project, not connected with or endorsed by any railway. Railway names, logos and sign designs belong to their owners.
