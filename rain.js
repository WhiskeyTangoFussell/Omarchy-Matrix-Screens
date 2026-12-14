.pragma library

// The rain engine of the Windows and macOS Matrix screen savers
// (matrix-screensaver-win, matrix-screensaver-macos), ported to JS: the same
// settings, defaults and slider mappings (MatrixSettings), characters
// (GlyphStyle), stream simulation (RainSimulation) and color tables
// (RainRenderer). MatrixScreen.qml draws it on the GPU. Pure JS so
// `node --test` covers it.

// ---- settings ----------------------------------------------------------------

// Ranges, as in MatrixSettings (settings.js holds the defaults).
var LEVEL_RANGE = [1, 10]
var MUTATION_RANGE = [0, 10]
// Length variance and speed spread go to twice the other versions' maximums
// (the High variance, settings.js VARIANCES).
var VARIANCE_RANGE = [0, 200]
var SPREAD_RANGE = [0, 600]

function clamp(x, lo, hi) { return Math.max(lo, Math.min(hi, x)) }

// How many rows per second a stream's head travels at speed factor 1.
// Exponential so the slow end has fine control: 1 → 3, 4 ≈ 7, 10 → 40.
function rowsPerSecond(s) { return 3 * Math.pow(40 / 3, (s.speed - 1) / 9) }

// Mean seconds a column waits before launching its next stream, once the
// previous one has cleared the top row: density 1 ≈ 8 s, 10 ≈ 0.15 s.
function meanSpawnInterval(s) { return 8 * Math.pow(0.15 / 8, (s.density - 1) / 9) }

// Mean trail length as a fraction of the screen height.
function meanTrailFraction(s) { return 0.08 + (s.trailLength - 1) / 9 * 0.6 }

// A stream's length multiplier range, e.g. 50% → 0.5...1.5. The low end
// stays above zero so 100% never yields empty streams.
function lengthFactorRange(s) {
  var v = clamp(s.lengthVariance, VARIANCE_RANGE[0], VARIANCE_RANGE[1]) / 100
  return [Math.max(1 - v, 0.15), 1 + v]
}

// A stream's speed multiplier range. The base speed is the floor, so spread
// only ever adds speed: 150% → 1.0...2.5.
function speedFactorRange(s) { return [1, 1 + clamp(s.speedSpread, SPREAD_RANGE[0], SPREAD_RANGE[1]) / 100] }

// How often per second any single cell swaps to a new glyph (the shader
// works the changes out per cell).
function mutationsPerCellPerSecond(s) { return s.mutationRate * 0.05 }

// ---- characters ----------------------------------------------------------------

// Menu order and names, as in GlyphStyle.
var GLYPH_STYLES = [
  { id: "alphanumeric", label: "Alphanumeric" },
  { id: "hex", label: "Hexadecimal" },
  { id: "binary", label: "Binary" },
  { id: "unicode", label: "Unicode" },
  { id: "katakana", label: "Katakana" },
  { id: "katakanaFilm", label: "Katakana (Film)" },
  { id: "everything", label: "Everything" }
]

// Earlier names: Classic (all printable ASCII) is Alphanumeric now,
// Katakana (Enhanced) is Katakana, and Katakana (Combined) is Everything.
var GLYPH_STYLE_ALIASES = { classic: "alphanumeric", katakanaenhanced: "katakana", mixed: "everything" }

function glyphStyle(id) {
  var key = String(id === undefined || id === null ? "" : id).trim().toLowerCase()
  if (GLYPH_STYLE_ALIASES.hasOwnProperty(key)) return GLYPH_STYLE_ALIASES[key]
  for (var i = 0; i < GLYPH_STYLES.length; i++) if (GLYPH_STYLES[i].id.toLowerCase() === key) return GLYPH_STYLES[i].id
  return "alphanumeric"
}

function span(first, last) {
  var out = []
  for (var c = first; c <= last; c++) out.push(String.fromCharCode(c))
  return out
}

var HALF_WIDTH_KATAKANA = span(0xFF66, 0xFF9D)
var DIGITS = "0123456789".split("")
var LATIN_CAPITALS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".split("")
var SYMBOLS = ":.\"=*+-<>|¦".split("")
// Letters from Latin (accented), Greek, Cyrillic, Hebrew, Arabic, Armenian,
// Georgian and Runic: the standalone letters only (Unicode categories Lu,
// Ll and Lo), as the other versions filter them.
var WORLD_LETTERS = (
  "\u00c0\u00c1\u00c2\u00c3\u00c4\u00c5\u00c6\u00c7\u00c8\u00c9\u00ca\u00cb\u00cc\u00cd\u00ce\u00cf" +
  "\u00d0\u00d1\u00d2\u00d3\u00d4\u00d5\u00d6\u00d8\u00d9\u00da\u00db\u00dc\u00dd\u00de\u00df\u00e0" +
  "\u00e1\u00e2\u00e3\u00e4\u00e5\u00e6\u00e7\u00e8\u00e9\u00ea\u00eb\u00ec\u00ed\u00ee\u00ef\u00f0" +
  "\u00f1\u00f2\u00f3\u00f4\u00f5\u00f6\u00f8\u00f9\u00fa\u00fb\u00fc\u00fd\u00fe\u00ff\u0100\u0101" +
  "\u0102\u0103\u0104\u0105\u0106\u0107\u0108\u0109\u010a\u010b\u010c\u010d\u010e\u010f\u0110\u0111" +
  "\u0112\u0113\u0114\u0115\u0116\u0117\u0118\u0119\u011a\u011b\u011c\u011d\u011e\u011f\u0120\u0121" +
  "\u0122\u0123\u0124\u0125\u0126\u0127\u0128\u0129\u012a\u012b\u012c\u012d\u012e\u012f\u0130\u0131" +
  "\u0132\u0133\u0134\u0135\u0136\u0137\u0138\u0139\u013a\u013b\u013c\u013d\u013e\u013f\u0140\u0141" +
  "\u0142\u0143\u0144\u0145\u0146\u0147\u0148\u0149\u014a\u014b\u014c\u014d\u014e\u014f\u0150\u0151" +
  "\u0152\u0153\u0154\u0155\u0156\u0157\u0158\u0159\u015a\u015b\u015c\u015d\u015e\u015f\u0160\u0161" +
  "\u0162\u0163\u0164\u0165\u0166\u0167\u0168\u0169\u016a\u016b\u016c\u016d\u016e\u016f\u0170\u0171" +
  "\u0172\u0173\u0174\u0175\u0176\u0177\u0178\u0179\u017a\u017b\u017c\u017d\u017e\u017f\u0391\u0392" +
  "\u0393\u0394\u0395\u0396\u0397\u0398\u0399\u039a\u039b\u039c\u039d\u039e\u039f\u03a0\u03a1\u03a3" +
  "\u03a4\u03a5\u03a6\u03a7\u03a8\u03a9\u03aa\u03ab\u03ac\u03ad\u03ae\u03af\u03b0\u03b1\u03b2\u03b3" +
  "\u03b4\u03b5\u03b6\u03b7\u03b8\u03b9\u03ba\u03bb\u03bc\u03bd\u03be\u03bf\u03c0\u03c1\u03c2\u03c3" +
  "\u03c4\u03c5\u03c6\u03c7\u03c8\u03c9\u0400\u0401\u0402\u0403\u0404\u0405\u0406\u0407\u0408\u0409" +
  "\u040a\u040b\u040c\u040d\u040e\u040f\u0410\u0411\u0412\u0413\u0414\u0415\u0416\u0417\u0418\u0419" +
  "\u041a\u041b\u041c\u041d\u041e\u041f\u0420\u0421\u0422\u0423\u0424\u0425\u0426\u0427\u0428\u0429" +
  "\u042a\u042b\u042c\u042d\u042e\u042f\u0430\u0431\u0432\u0433\u0434\u0435\u0436\u0437\u0438\u0439" +
  "\u043a\u043b\u043c\u043d\u043e\u043f\u0440\u0441\u0442\u0443\u0444\u0445\u0446\u0447\u0448\u0449" +
  "\u044a\u044b\u044c\u044d\u044e\u044f\u0450\u0451\u0452\u0453\u0454\u0455\u0456\u0457\u0458\u0459" +
  "\u045a\u045b\u045c\u045d\u045e\u045f\u05d0\u05d1\u05d2\u05d3\u05d4\u05d5\u05d6\u05d7\u05d8\u05d9" +
  "\u05da\u05db\u05dc\u05dd\u05de\u05df\u05e0\u05e1\u05e2\u05e3\u05e4\u05e5\u05e6\u05e7\u05e8\u05e9" +
  "\u05ea\u0621\u0622\u0623\u0624\u0625\u0626\u0627\u0628\u0629\u062a\u062b\u062c\u062d\u062e\u062f" +
  "\u0630\u0631\u0632\u0633\u0634\u0635\u0636\u0637\u0638\u0639\u063a\u063b\u063c\u063d\u063e\u063f" +
  "\u0641\u0642\u0643\u0644\u0645\u0646\u0647\u0648\u0649\u064a\u0531\u0532\u0533\u0534\u0535\u0536" +
  "\u0537\u0538\u0539\u053a\u053b\u053c\u053d\u053e\u053f\u0540\u0541\u0542\u0543\u0544\u0545\u0546" +
  "\u0547\u0548\u0549\u054a\u054b\u054c\u054d\u054e\u054f\u0550\u0551\u0552\u0553\u0554\u0555\u0556" +
  "\u0560\u0561\u0562\u0563\u0564\u0565\u0566\u0567\u0568\u0569\u056a\u056b\u056c\u056d\u056e\u056f" +
  "\u0570\u0571\u0572\u0573\u0574\u0575\u0576\u0577\u0578\u0579\u057a\u057b\u057c\u057d\u057e\u057f" +
  "\u0580\u0581\u0582\u0583\u0584\u0585\u0586\u10d0\u10d1\u10d2\u10d3\u10d4\u10d5\u10d6\u10d7\u10d8" +
  "\u10d9\u10da\u10db\u10dc\u10dd\u10de\u10df\u10e0\u10e1\u10e2\u10e3\u10e4\u10e5\u10e6\u10e7\u10e8" +
  "\u10e9\u10ea\u10eb\u10ec\u10ed\u10ee\u10ef\u10f0\u10f1\u10f2\u10f3\u10f4\u10f5\u10f6\u10f7\u10f8" +
  "\u10f9\u10fa\u16a0\u16a1\u16a2\u16a3\u16a4\u16a5\u16a6\u16a7\u16a8\u16a9\u16aa\u16ab\u16ac\u16ad" +
  "\u16ae\u16af\u16b0\u16b1\u16b2\u16b3\u16b4\u16b5\u16b6\u16b7\u16b8\u16b9\u16ba\u16bb\u16bc\u16bd" +
  "\u16be\u16bf\u16c0\u16c1\u16c2\u16c3\u16c4\u16c5\u16c6\u16c7\u16c8\u16c9\u16ca\u16cb\u16cc\u16cd" +
  "\u16ce\u16cf\u16d0\u16d1\u16d2\u16d3\u16d4\u16d5\u16d6\u16d7\u16d8\u16d9\u16da\u16db\u16dc\u16dd" +
  "\u16de\u16df\u16e0\u16e1\u16e2\u16e3\u16e4\u16e5\u16e6\u16e7\u16e8\u16e9\u16ea"
).split("")

// { characters, mirrored }: the glyphs a style rains, and those also drawn
// flipped left to right (Enhanced shows katakana both ways; Film mirrors
// them all, like the movie).
function characters(style) {
  var chars
  switch (glyphStyle(style)) {
  // Katakana only: each one either way round (mirrored below), no digits.
  case "katakana": chars = HALF_WIDTH_KATAKANA; break
  // Every letter the other sets have: katakana (both ways), A-Z, 0-9 and
  // Unicode's world letters.
  case "everything": chars = HALF_WIDTH_KATAKANA.concat(LATIN_CAPITALS, DIGITS, WORLD_LETTERS); break
  case "katakanaFilm": chars = DIGITS.concat(SYMBOLS); break
  case "unicode": chars = WORLD_LETTERS.concat(HALF_WIDTH_KATAKANA, DIGITS); break
  case "binary": chars = ["0", "1"]; break
  case "hex": chars = DIGITS.concat("ABCDEF".split("")); break
  default: chars = LATIN_CAPITALS.concat(DIGITS)
  }
  var s = glyphStyle(style)
  return { characters: chars, mirrored: s === "katakana" || s === "katakanaFilm" || s === "everything" ? HALF_WIDTH_KATAKANA : [] }
}

// Horizontal pitch between columns, in glyph widths: cmatrix leaves a blank
// terminal column between streams; 1.5 keeps that airy look.
var COLUMN_PITCH = 1.5

// ---- simulation ----------------------------------------------------------------

function defaultRandom() { return Math.random() }

// A COLUMNS x ROWS grid of glyph indices plus the streams falling through
// each column. `s` is a resolved settings object (Settings.resolve()).
// The simulation decides when streams start, how long and fast they are,
// and moves them; the shader works out everything per cell from that: which
// stream lights it, how brightly, and its glyph (a new one each time a head
// passes, changing at the glyph-change rate), as the other versions' cells do.
//
// random() returns a float in [0, 1).
function create(columns, rows, glyphCount, s, random) {
  columns = Math.max(columns | 0, 1)
  rows = Math.max(rows | 0, 1)
  var sim = {
    columns: columns,
    rows: rows,
    glyphCount: Math.max(glyphCount | 0, 1),
    settings: s,
    random: random || defaultRandom,
    lanes: [],
    cooldowns: new Float64Array(columns),
    // Columns whose streams started or ended since the renderer last looked.
    changed: new Int32Array(columns),
    changedFlags: new Uint8Array(columns),
    changedCount: 0,
    time: 0
  }
  // Stagger the first wave so the screen fills in like cmatrix does.
  var stagger = Math.max(meanSpawnInterval(s), 1.5)
  for (var c = 0; c < columns; c++) {
    sim.lanes.push([])
    sim.cooldowns[c] = sim.random() * stagger
  }
  return sim
}

function randomInt(sim, n) { return Math.floor(sim.random() * n) }

function markChanged(sim, c) {
  if (sim.changedFlags[c]) return
  sim.changedFlags[c] = 1
  sim.changed[sim.changedCount++] = c
}

// Hands the renderer the columns whose streams changed since the last call.
function takeChanged(sim, fn) {
  for (var i = 0; i < sim.changedCount; i++) {
    var c = sim.changed[i]
    sim.changedFlags[c] = 0
    fn(c)
  }
  sim.changedCount = 0
}

// Rows per second a stream travels at.
function velocity(s, stream) { return rowsPerSecond(s) * stream.speed }

// Advances the simulation by dt seconds.
function step(sim, dt) {
  var s = sim.settings
  var distance = rowsPerSecond(s) * dt
  for (var c = 0; c < sim.columns; c++) advance(sim, c, distance, dt)
  sim.time += dt
}

// Fixed step for prewarming.
var FIXED_STEP = 1 / 30

// Fast-forwards until the rain reaches a steady state, so it starts with a
// full screen instead of an empty one filling from the top.
function prewarm(sim) {
  var s = sim.settings
  var stagger = Math.max(meanSpawnInterval(s), 1.5)
  var longestTrail = sim.rows * meanTrailFraction(s) * lengthFactorRange(s)[1]
  var seconds = Math.min(stagger + (sim.rows + longestTrail) / rowsPerSecond(s), 120)
  var steps = Math.floor(seconds / FIXED_STEP)
  for (var i = 0; i < steps; i++) step(sim, FIXED_STEP)
}

function advance(sim, c, distance, dt) {
  var s = sim.settings
  var lane = sim.lanes[c]
  var rows = sim.rows
  for (var k = 0; k < lane.length; k++) lane[k].head += distance * lane[k].speed
  // Streams never overlap, so the oldest is always the lowest and leaves first.
  while (lane.length > 0 && lane[0].head - lane[0].length >= rows) {
    lane.shift()
    markChanged(sim, c)
  }

  var topIsClear = lane.length === 0 || lane[lane.length - 1].head - lane[lane.length - 1].length >= 1
  if (!topIsClear) return
  sim.cooldowns[c] -= dt
  if (sim.cooldowns[c] > 0) return

  var range = speedFactorRange(s)
  var speed = range[0] + sim.random() * (range[1] - range[0])
  if (lane.length > 0) speed = Math.min(speed, maxFollowSpeed(sim, lane[lane.length - 1]))
  lane.push({
    // Gliding heads start one row up so the first cell fades in.
    head: s.glidingMotion ? -1 : 0,
    length: randomLength(sim),
    speed: speed,
    // Picks the stream's colors and, with its cells, its glyphs.
    variant: randomInt(sim, 65536)
  })
  markChanged(sim, c)
  sim.cooldowns[c] = -meanSpawnInterval(s) * Math.log(1 - sim.random())
}

// The fastest a new stream can go without reaching the tail of `ahead`
// before that tail leaves the screen.
function maxFollowSpeed(sim, ahead) {
  var tail = ahead.head - ahead.length
  var remaining = sim.rows - tail
  if (remaining <= 0) return Infinity
  return ahead.speed * (1 + (tail - 1) / remaining)
}

function randomLength(sim) {
  var s = sim.settings
  var mean = sim.rows * meanTrailFraction(s)
  var range = lengthFactorRange(s)
  return Math.max(3, Math.floor(mean * (range[0] + sim.random() * (range[1] - range[0]))))
}

// ---- colors --------------------------------------------------------------------

// Trail brightness steps; palette level LEVELS is the head.
var LEVELS = 10
var RAINBOW_BINS = 24
var SPECTRUM_BINS = 24

// How a stream's cells pick their color bin (the shader's `coloring`).
var SINGLE = 0
var RAINBOW = 1
var PER_STREAM = 2
var SPECTRUM = 3

function rgb(hex) {
  var h = String(hex || "#000000").replace("#", "")
  return [parseInt(h.substr(0, 2), 16) / 255, parseInt(h.substr(2, 2), 16) / 255, parseInt(h.substr(4, 2), 16) / 255]
}

function toHex(c) {
  var out = "#"
  for (var i = 0; i < 3; i++) {
    var byte = Math.round(clamp(c[i], 0, 1) * 255)
    out += (byte < 16 ? "0" : "") + byte.toString(16)
  }
  return out
}

function mixed(a, b, t) { return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t] }
function scaled(a, k) { return [a[0] * k, a[1] * k, a[2] * k] }

function hue(h) {
  var h6 = (h - Math.floor(h)) * 6
  var x = 1 - Math.abs(h6 % 2 - 1)
  switch (Math.floor(h6)) {
  case 0: return [1, x, 0]
  case 1: return [x, 1, 0]
  case 2: return [0, 1, x]
  case 3: return [0, x, 1]
  case 4: return [x, 0, 1]
  default: return [1, 0, x]
  }
}

function lerpColors(colors, t) {
  if (colors.length === 1) return colors[0]
  var position = clamp(t, 0, 1) * (colors.length - 1)
  var i = Math.min(Math.floor(position), colors.length - 2)
  return mixed(colors[i], colors[i + 1], position - i)
}

// Bilinear sample of a family grid: hue 0...1 runs from the first family to
// the last, shade 0...1 from light to dark within one.
function sample(families, h, shade) {
  return lerpColors(families.map(function (f) { return lerpColors(f, shade) }), h)
}

// Trail shades from dim to bright, then the head color.
function shades(color, head) {
  var out = []
  for (var level = 0; level < LEVELS; level++) {
    var t = (level + 1) / LEVELS
    var c = scaled(color, 0.15 + 0.85 * t)
    out.push(t > 0.85 ? mixed(c, [1, 1, 1], 0.2) : c)   // hot zone just behind the head
  }
  out.push(head)
  return out
}

// Shades for one point of a blended spectrum: light near the head, the
// family's dark shade toward the tail, with a gentler brightness fade.
function spectrumShades(families, h, head) {
  var out = []
  for (var level = 0; level < LEVELS; level++) {
    var t = (level + 1) / LEVELS
    out.push(scaled(sample(families, h, 1 - t), 0.35 + 0.65 * t))
  }
  out.push(head)
  return out
}

// The color table for a scheme: { coloring, bins, palette: hex per
// [bin][level] (LEVELS + 1 levels, the last the head), glow: hex per bin }.
// scheme: { kind: "solid"|"rainbow"|"families", color, families: [[hex]],
// head: hex }.
function colorTable(scheme, blendColors) {
  var head = rgb(scheme.head || "#ffffff")
  var coloring, bases, table
  if (scheme.kind === "rainbow") {
    coloring = RAINBOW
    bases = []
    for (var i = 0; i < RAINBOW_BINS; i++) bases.push(hue(i / RAINBOW_BINS))
    table = bases.map(function (b) { return shades(b, head) })
  } else if (scheme.kind === "families" && scheme.families && scheme.families.length > 0) {
    var families = scheme.families.map(function (f) { return f.map(rgb) })
    if (blendColors) {
      coloring = SPECTRUM
      bases = []
      table = []
      for (var k = 0; k < SPECTRUM_BINS; k++) {
        var h = k / (SPECTRUM_BINS - 1)
        bases.push(sample(families, h, 0.5))
        table.push(spectrumShades(families, h, head))
      }
    } else {
      coloring = PER_STREAM
      bases = [].concat.apply([], families)
      table = bases.map(function (b) { return shades(b, head) })
    }
  } else {
    coloring = SINGLE
    bases = [rgb(scheme.color || (scheme.families && scheme.families[0] && scheme.families[0][0]) || "#00ff40")]
    table = [shades(bases[0], head)]
  }
  return {
    coloring: coloring,
    bins: table.length,
    palette: table.map(function (row) { return row.map(toHex) }),
    glow: bases.map(toHex)
  }
}
