type Rect = { x: number; y: number; width: number; height: number }
type Mark = { rect: Rect; circle: [number, number]; target: [number, number]; caption: string; accent?: boolean }
type GuideFigure = {
  title: string
  description: string
  image: string
  imageWidth: number
  imageHeight: number
  crop: Rect
  circleRadius: number
  gutter: number
  arrowSize: number
  numberFontSize: number
  marks: Mark[]
}

// Coordinates are in points of the app's 1320 × 820 window.
const page = { imageWidth: 1320, imageHeight: 820, crop: { x: 0, y: 0, width: 1320, height: 820 }, circleRadius: 19, gutter: 54, arrowSize: 13, numberFontSize: 21 }

const left = (x: number, y: number, width: number, height: number, caption: string): Mark =>
  ({ rect: { x, y, width, height }, circle: [-28, y + height / 2], target: [x, y + height / 2], caption })
const right = (x: number, y: number, width: number, height: number, caption: string): Mark =>
  ({ rect: { x, y, width, height }, circle: [1348, y + height / 2], target: [x + width, y + height / 2], caption })
const below = (x: number, y: number, width: number, height: number, caption: string): Mark =>
  ({ rect: { x, y, width, height }, circle: [x + width / 2, 848], target: [x + width / 2, y + height], caption })

export const guideFigures = {
  prefecture: {
    ...page,
    title: 'The map, one prefecture in',
    description: 'Tokyo on the map with its cities and wards, the path at the top, the search panel and the sign card.',
    image: 'map-prefecture.jpg',
    marks: [
      left(16, 92, 312, 36, 'The path. Click Japan to go back out, or jump to the rail map of your station.'),
      left(28, 278, 742, 374, 'Click a city, town or ward to go in. Dimmed ones have no station.'),
      right(946, 169, 351, 42, 'Search instead, in English, kanji, kana or by station number.'),
      right(946, 221, 351, 36, 'Browse famous stations, the whole line, every railway, or areas.'),
      below(682, 596, 224, 205, 'Your sign so far. Click it to go on to the words.'),
    ],
  },
  'rail-map': {
    ...page,
    title: 'The rail map',
    description: 'Lines around Ginza as straight and diagonal tracks, with a line key at the left and the station list at the right.',
    image: 'rail-ginza.jpg',
    marks: [
      left(16, 140, 206, 618, 'The line key. Point at a line to pick it out, or click it to change to it.'),
      left(16, 773, 186, 32, 'Zoom, or show the whole map.'),
      below(523, 418, 143, 38, 'You are here. Click any other station to make its sign instead.'),
      right(946, 320, 190, 20, 'The same station on its other lines. Each line has its own sign.'),
      right(1274, 274, 22, 22, 'Add every station of the line to the print sheet.'),
    ],
  },
  words: {
    ...page,
    title: 'Words',
    description: 'The Fukui sign with the panel for its name, reading, romaji and next stations.',
    image: 'words.jpg',
    marks: [
      left(57, 156, 810, 540, 'Click any part of the sign to jump to its field.'),
      left(125, 722, 672, 54, 'Your place on the line. Click a neighbour to make its sign.'),
      right(946, 225, 334, 122, 'The name in kanji, its reading in kana, and romaji.'),
      right(946, 438, 334, 236, 'Where each side goes. Pick another station, the end of the line, or your own words.'),
      right(946, 682, 334, 36, 'Swap the sides for the opposite platform, or change the arrows.'),
    ],
  },
  colour: {
    ...page,
    title: 'Look, Colour',
    description: 'The Fukui sign recoloured pink, with main colour swatches and a colour for each part.',
    image: 'look-colour.jpg',
    marks: [
      left(670, 95, 235, 32, 'Go back to the original sign, or undo and redo one change at a time.'),
      right(946, 169, 351, 36, 'Three tabs: whole styles, colours, and the operator mark and fonts.'),
      right(946, 252, 334, 142, 'One click recolours the whole sign. The train marks the original colour, and + is any colour.'),
      right(946, 488, 334, 200, 'Set one part by itself, with an exact hex value. An orange dot means it was changed.'),
    ],
  },
  size: {
    ...page,
    title: 'Size',
    description: 'A 60 by 40 millimetre magnet beside the outlines of a bank card and a 100 yen coin.',
    image: 'size.jpg',
    marks: [
      left(44, 336, 336, 236, 'Your sign, to scale with the bank card and the ¥100 coin.'),
      right(946, 206, 351, 94, 'A magnet, the long sign over a platform, or any size.'),
      right(946, 355, 351, 166, 'Ready-made sizes for that shape.'),
      right(946, 574, 351, 76, 'Square corners, unless you enter a radius. Save a size to use it again.'),
    ],
  },
  print: {
    ...page,
    title: 'Print',
    description: 'The layers of a finished magnet, with checks, file settings and steps for xTool Studio.',
    image: 'print.jpg',
    marks: [
      left(20, 96, 178, 34, 'See how the magnet is built, or the file exactly as it will print.'),
      right(946, 205, 334, 68, 'Checks for text and lines that are too small to print well.'),
      right(946, 294, 334, 36, 'Keep the sign in My signs, or print it with others.'),
      right(946, 385, 334, 144, 'The file: format, resolution, mirroring and bleed.'),
      below(1157, 765, 139, 41, 'Save the file. The steps for xTool Studio are just above.'),
    ],
  },
  sheet: {
    ...page,
    title: 'Print sheet',
    description: 'Seventeen signs laid out on a 330 by 420 millimetre printer bed, with a quantity for each.',
    image: 'sheet.jpg',
    marks: [
      left(204, 100, 516, 657, 'The printer bed, to scale. Signs are packed for you.'),
      right(946, 212, 334, 352, 'How many of each. Right-click a sign to open, move or remove it.'),
      right(946, 640, 334, 98, 'Columns, gap and margin.'),
      below(1075, 768, 98, 36, 'An SVG of pockets that hold the blanks in place.'),
      below(1184, 765, 112, 41, 'Save one file per sign, or one per page.'),
    ],
  },
} satisfies Record<string, GuideFigure>

export type GuideFigureName = keyof typeof guideFigures
