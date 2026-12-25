# Development

Ekimei Studio is written in Swift and SwiftUI, with no third-party packages.

## Build it

You need an Apple silicon Mac with macOS 15 or later, and Swift 6 with a recent macOS SDK. Apple's Command Line Tools are enough:

```sh
xcode-select --install
```

Then:

```sh
git clone https://github.com/aiden0rchad/ekimei-studio.git
cd ekimei-studio
scripts/make_app.sh
open "dist/Ekimei Studio.app"
```

| Script | Does |
|---|---|
| `scripts/make_app.sh` | Builds `dist/Ekimei Studio.app` |
| `scripts/make_dmg.sh` | Builds the app and packs it into a DMG |
| `scripts/release.sh` | The DMG with its version, and a checksum, in `dist/release` |
| `scripts/test.sh` | Runs the unit tests |

## How it fits together

| Part | Holds |
|---|---|
| `Sources/SignKit` | Draws signs as vector artwork, and exports them. No interface, no database |
| `Sources/StationKit` | The station database and map outlines, and turns a station into a sign |
| `Sources/EkimeiStudio` | The app |
| `Sources/ekimei` | A small command-line tool that draws signs |
| `data` | The source data, and each railway's style |
| `docs/specs` | How each part should behave |

## Check it

```sh
scripts/test.sh
APP="dist/Ekimei Studio.app/Contents/MacOS/EkimeiStudio"
"$APP" --self-test                # uses the real window, behind the desktop picture
"$APP" --launch-check /tmp/checks # opens the app several times
"$APP" --snapshot /tmp/pictures   # a picture of every screen
```

None of them touch your saved signs or settings.

## Draw signs from the command line

```sh
swift run -c release ekimei gallery looks.png
swift run -c release ekimei render jrWest fukui.png --front
swift run -c release ekimei render hankyu san-francisco.svg --custom --front
swift run -c release ekimei render tokyoMetro ginza.pdf --long-sign --bleed 2
```

It draws the example sign of each style. Without `--front`, the file is mirrored for the back of acrylic.

## Rebuild the data

```sh
python3 scripts/build_db.py          # stations.sqlite
python3 scripts/build_db.py --check  # compare with the one in the repository
python3 scripts/build_map.py         # map.json
```

`data/operators.json` holds the look of each railway, and `data/name_fixes.json` corrects names from the source data.

## This website

```sh
npm --prefix docs ci
npm --prefix docs run dev
```
