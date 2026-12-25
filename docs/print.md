# 5. Print

The magnet is clear acrylic, printed on the back. You look through the front, so the picture is mirrored, with white ink behind it and the magnet last.

<GuideFigure name="print" />

## The file

| Setting | Start with | Why |
|---|---|---|
| Format | PNG | Keeps every detail exactly as shown. PDF and SVG are there for other software, with all text turned into shapes |
| Resolution | 720 dpi | Enough for a magnet. 1440 dpi makes larger files |
| Mirror for the back | On | So it reads correctly through the acrylic |
| Bleed | None | For blanks that are already cut. Choose 2 mm if you cut after printing |

With bleed, you can also save the **cut line** as an SVG for a laser cutter.

**The file** at the top left shows exactly what will be printed.

![The file as it prints, reading backwards](/guides/print-file.jpg)

The file's name tells you what's in it: `fukui_60x40mm_720dpi_MIRRORED.png`.

## In xTool Studio

1. Import the PNG and check it measures the size you chose, such as 60 × 40 mm.
2. Choose **Color + White**, so colour prints first and white goes behind it.
3. Leave **Mirror** off. The app has already mirrored it, and twice would turn it back. The text should read backwards on the canvas.
4. Place the acrylic with the side you'll put the magnet on facing up.
5. Print one piece and check it before a batch.

Then stick magnet sheet to the printed side.

::: warning Print a test piece first
These steps come from xTool's own guides and from other people's published results. Your printer, ink and acrylic may need different settings.
:::

## Another printer

Any UV printer that can print colour first and white second will do. If its software mirrors for you, turn off **Mirror for the back** in one of the two.

For paper, stickers or a picture to share, turn off **Mirror for the back**.
