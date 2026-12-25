<div align="center">
  <img src="docs/public/icon.png" width="96" alt="Ekimei Studio icon: a small station sign with a blue band">

# Ekimei Studio

**Every station in Japan, on your fridge.**

A Mac app for making Japanese station signs (駅名標) as magnets.

[![CI](https://github.com/aiden0rchad/ekimei-studio/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/aiden0rchad/ekimei-studio/actions/workflows/ci.yml)
[![Docs](https://github.com/aiden0rchad/ekimei-studio/actions/workflows/docs.yml/badge.svg?branch=main)](https://aiden0rchad.github.io/ekimei-studio/)
[![Release](https://img.shields.io/github/v/release/aiden0rchad/ekimei-studio?display_name=tag&sort=semver&color=ec7124)](https://github.com/aiden0rchad/ekimei-studio/releases/latest)
[![Mac only](https://img.shields.io/badge/macOS_15+-Apple_silicon-2f2a7b?logo=apple)](https://aiden0rchad.github.io/ekimei-studio/getting-started)
[![License: noncommercial](https://img.shields.io/badge/license-noncommercial-2f2a7b)](LICENSE)

**[Download for Mac](https://github.com/aiden0rchad/ekimei-studio/releases/latest)** · [User guide](https://aiden0rchad.github.io/ekimei-studio/) · [Examples](https://aiden0rchad.github.io/ekimei-studio/examples) · [FAQ](https://aiden0rchad.github.io/ekimei-studio/faq) · [Releases](https://github.com/aiden0rchad/ekimei-studio/releases)

</div>

It started with a little acrylic magnet of Fukui Station: white above, blue below, an arrow to the next stop each way. The gift shop doesn't have one for every station. This app does.

Find a station on the map and its sign appears finished, in the style of the railway that runs it, with the right colour, number and neighbours. Change whatever you like, then export a file for your UV printer.

![Ekimei Studio showing a rail map around Shibuya, with the finished sign in the corner](docs/screenshots/rail-shibuya.png)

## What you can make

**The real thing.** 10,587 stations on 602 lines, in the styles of 162 railways.

![Twelve signs, among them Fukui, Shinjuku, Kyoto, Ginza, Jiyugaoka, Gion-shijo and a wooden country station](docs/public/examples/looks.png)

**A place that never had a station.** Your street, your desk, your home town, in any alphabet.

![San Francisco, between Millbrae and Oakland, in the styles of JR West, JR East, Tokyo Metro and Hankyu](docs/public/examples/own-words.png)

**The long sign over the platform.** Laid out again for the wide shape, never stretched.

![Fukui, Shinjuku, Ginza and Rokko as long platform signs](docs/public/examples/long.png)

There are more on the [examples page](https://aiden0rchad.github.io/ekimei-studio/examples), with [all 30 styles](docs/gallery/default.png).

## Install

You need a Mac with Apple silicon (M1 or later) and **macOS 15 or later**. There's no Intel, Windows or iPhone version.

1. Download **Ekimei-Studio-1.0.0-arm64.dmg** from the [latest release](https://github.com/aiden0rchad/ekimei-studio/releases/latest).
2. Open it and drag **Ekimei Studio** onto **Applications**.
3. Open the app. If macOS blocks it, go to **System Settings → Privacy & Security** and click **Open Anyway**.

That last step is there because the app is ad-hoc signed and **not notarized by Apple**. The [install guide](https://aiden0rchad.github.io/ekimei-studio/getting-started) has the details, and how to check the download. You can also [build it yourself](#build-it-yourself).

## From the map to the magnet

The app is five stops on one line. Go through them in order, or jump to any of them.

### 1. Station

Click a prefecture, then a city, then a station. The map turns into a rail map of the lines around it, like the printed ones in Japanese stations. Or search by `Shibuya`, `渋谷`, `しぶや` or `JY20`.

| Japan | Prefecture | City |
|---|---|---|
| ![Hokkaido lit up yellow on the map of Japan](docs/screenshots/hover-country.png) | ![Kyoto Prefecture with the city of Kyoto lit up](docs/screenshots/hover-prefecture.png) | ![Stations in Shinjuku ward](docs/screenshots/map-city.png) |

### 2. Words

Everything is filled in from the station. Click any part of the sign to change it, or choose which stations are next door.

![The Fukui sign beside fields for its name, reading, romaji and next stations](docs/screenshots/words.png)

### 3. Look

Keep the real style, or dress Fukui as the Tokyo Metro. One click recolours the whole sign. You can set each part by hex value, change fonts, and drop in your own mark.

| Any railway's style | Any colour |
|---|---|
| ![Choosing a style](docs/screenshots/look.png) | ![Fukui in pink](docs/screenshots/look-colour.png) |

### 4. Size

The souvenir size, 60 × 40 mm, is ready to go. So is anything from 20 × 15 mm to 400 × 320 mm, drawn to scale beside a bank card and a ¥100 coin.

![A 60 by 40 millimetre magnet drawn to scale beside a bank card and a coin](docs/screenshots/size.png)

### 5. Print

You print on the back of clear acrylic and look through the front. The app mirrors the file, checks that nothing is too small to print, and lists the steps for xTool Studio.

| How it's built | A full bed |
|---|---|
| ![The layers: clear acrylic, colour, white ink, magnet](docs/screenshots/print.png) | ![Seventeen signs on one print sheet](docs/screenshots/sheet.png) |

Files are PNG, PDF or SVG at exact size, with optional bleed and cut line. The print sheet packs many signs onto the bed, adds a whole line at once, and exports a jig to hold the blanks.

## User guide

| Start | Make a sign | Make several | Look things up |
|---|---|---|---|
| [Install and first magnet](https://aiden0rchad.github.io/ekimei-studio/getting-started) | [Station](https://aiden0rchad.github.io/ekimei-studio/station) | [My signs](https://aiden0rchad.github.io/ekimei-studio/my-signs) | [Shortcuts](https://aiden0rchad.github.io/ekimei-studio/shortcuts) |
| [Examples](https://aiden0rchad.github.io/ekimei-studio/examples) | [Words](https://aiden0rchad.github.io/ekimei-studio/words) | [Print sheet](https://aiden0rchad.github.io/ekimei-studio/print-sheet) | [FAQ](https://aiden0rchad.github.io/ekimei-studio/faq) |
| | [Look](https://aiden0rchad.github.io/ekimei-studio/look) | | [Troubleshooting](https://aiden0rchad.github.io/ekimei-studio/troubleshooting) |
| | [Size](https://aiden0rchad.github.io/ekimei-studio/size) | | [Your files](https://aiden0rchad.github.io/ekimei-studio/privacy) |
| | [Print](https://aiden0rchad.github.io/ekimei-studio/print) | | |

## A few things to know

- **Print a test piece first.** The colours are close matches, not official values. The printing steps come from xTool's guides and other people's results, and your printer may need something else.
- **The signs are redrawn, not copied.** Smaller railways share a general layout in their own colours. If one is wrong, [tell me](https://github.com/aiden0rchad/ekimei-studio/issues/new?template=wrong_sign.yml).
- **Busy areas are busy.** Around central Tokyo and Osaka, a few names on the rail map sit close together. Zoom in.
- **It stays on your Mac.** No account, no analytics, no internet connection. It works in light and dark mode.

## Build it yourself

With Apple's Command Line Tools and Swift 6:

```sh
git clone https://github.com/aiden0rchad/ekimei-studio.git
cd ekimei-studio
scripts/make_app.sh
open "dist/Ekimei Studio.app"
```

There are no third-party packages. `scripts/test.sh` runs the tests. The [development page](https://aiden0rchad.github.io/ekimei-studio/development) covers the source layout, the command-line tool and rebuilding the station data.

## Bugs and contributions

[Open an issue](https://github.com/aiden0rchad/ekimei-studio/issues/new/choose) if something breaks or a sign doesn't match the real one. Pull requests are welcome, and [CONTRIBUTING.md](.github/CONTRIBUTING.md) lists the checks to run. Please report security problems privately, as [SECURITY.md](.github/SECURITY.md) explains.

If you enjoy the app, you can [buy me a coffee](https://www.buymeacoffee.com/aiden0rchad).

## Licence and credits

Ekimei Studio is free for **noncommercial use** under the [PolyForm Noncommercial License 1.0.0](LICENSE). You can use it, change it and share it, but not to make money.

- **Stations and lines:** [TrainLCD StationAPI](https://github.com/TrainLCD/StationAPI), © 2019 TinyKitten, MIT licence.
- **Prefecture and city outlines:** 国土数値情報（行政区域データ）（国土交通省）を加工して作成. National Land Numerical Information from Japan's Ministry of Land, Infrastructure, Transport and Tourism, simplified by [SmartNews Media Research Institute](https://github.com/smartnews-smri/japan-topography).
- **Romanised city names:** Japan Post.

This is an unofficial hobby project, not connected with or endorsed by any railway. Railway names, logos and sign designs belong to their owners. See the [third-party notices](docs/THIRD_PARTY_NOTICES.md).
