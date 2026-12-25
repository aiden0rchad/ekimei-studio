# Install and first magnet

## What you need

- An Apple silicon Mac (M1 or later) with macOS 15 or later. There is no Intel, Windows or iPhone version.
- To print: a UV printer and clear acrylic blanks. The app was made with the xTool O1 Omni in mind, but it exports ordinary PNG, PDF and SVG files.

You don't need a printer to design signs and export pictures of them.

## Install

1. Download **Ekimei-Studio-1.0.0-arm64.dmg** from the [latest release](https://github.com/aiden0rchad/ekimei-studio/releases/latest).
2. Open it, and drag **Ekimei Studio** onto **Applications**.
3. Open Ekimei Studio from Applications.

### If macOS blocks it {#blocked}

The app isn't notarized by Apple, which needs a paid developer account, so macOS will probably stop it the first time.

1. Try to open the app once, and close the message.
2. Go to **System Settings → Privacy & Security** and scroll down.
3. Click **Open Anyway** beside Ekimei Studio.

You only do this once per version. Apple explains it in [Open a Mac app from an unknown developer](https://support.apple.com/en-gb/102445). If you'd rather not, you can [build it yourself](/development).

### Check the download (optional)

Put `SHA256SUMS` from the release in the same folder as the DMG, then run this in Terminal from that folder:

```sh
shasum -a 256 -c SHA256SUMS
```

It should end in `OK`.

## Your first magnet

This makes the sign for Fukui, which the app opens with.

1. **Station:** the map of Japan is open. Click a prefecture, a city, then a station. Or type `Fukui` in the search field and pick the Hokuriku Shinkansen.
2. Click **Next: Words**. Everything is filled in from the station, so you can go straight on.
3. **Look:** the sign already wears the style of its railway. Try another one, or click a colour.
4. **Size:** keep **60 × 40 mm**, the size of the souvenir magnets.
5. **Print:** click **Export file** and choose where to save it.

You get a file such as `fukui_60x40mm_720dpi_MIRRORED.png`. It reads backwards on purpose, because it prints on the back of clear acrylic. [Print](/print) explains the rest.

## Update

Download the new version and drag it onto Applications again, replacing the old one. Your saved signs and settings stay.

## Remove

Drag Ekimei Studio from Applications to the Bin. To remove your saved signs too, delete `~/Library/Application Support/Ekimei Studio`.
