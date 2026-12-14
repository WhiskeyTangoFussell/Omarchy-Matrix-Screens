.pragma library

// The color themes, in menu order: "Omarchy Theme" (the active Omarchy
// theme's own colors.toml) and then the 22 palettes of the Windows and macOS
// Matrix screen savers (matrix-screensaver-win, matrix-screensaver-macos),
// with the same names, persisted values and colors. Pure JS so
// `node --test` covers it.
//
// A preset is { id, label, kind, head, background, groups }:
//   kind    "families" (hue families, each light → medium → dark), "solid"
//           (one color) or "rainbow" (the hue sweeps across the screen and
//           slowly over time), as the other versions' ColorScheme
//   groups  the colors (for Rainbow, its 24 hue bins)

var OMARCHY = "omarchy"

function clamp01(x) { return Math.max(0, Math.min(1, x)) }

function hex(rgb) {
  var out = "#"
  for (var i = 0; i < 3; i++) {
    var byte = Math.round(clamp01(rgb[i]) * 255)
    out += (byte < 16 ? "0" : "") + byte.toString(16)
  }
  return out
}

function mixed(a, b, t) { return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t] }
function scaled(a, k) { return [a[0] * k, a[1] * k, a[2] * k] }
var WHITE = [1, 1, 1]

// Fully saturated color for a hue in 0...1 (Rgb.Hue in the other versions).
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

// Hues of both Rainbow Spectrum themes: red → orange → yellow → green →
// cyan → blue → violet → magenta.
var SPECTRUM_DEGREES = [0, 30, 55, 120, 185, 220, 270, 315]

// The full rainbow softened toward pastel by mixing in white.
var PASTEL_RAINBOW = SPECTRUM_DEGREES.map(function (degrees) {
  var h = hue(degrees / 360)
  return [hex(mixed(h, WHITE, 0.6)), hex(mixed(h, WHITE, 0.4)), hex(scaled(mixed(h, WHITE, 0.25), 0.75))]
})

// The same hues at full saturation: a light tint, the pure hue, a deeper shade.
var VIVID_RAINBOW = SPECTRUM_DEGREES.map(function (degrees) {
  var h = hue(degrees / 360)
  return [hex(mixed(h, WHITE, 0.2)), hex(h), hex(scaled(h, 0.7))]
})

// The Rainbow theme's hue bins: one color per bin, chosen by column.
var RAINBOW_BINS = 24
var RAINBOW = (function () {
  var out = []
  for (var i = 0; i < RAINBOW_BINS; i++) out.push([hex(hue(i / RAINBOW_BINS))])
  return out
})()

function solid(r, g, b) { return [[hex([r, g, b])]] }

var PRESETS = [
  { id: OMARCHY, label: "Omarchy Theme" },
  // Neon pink, purple and blue, built around the Tokyo Night editor theme's
  // accent colors (#f7768e, #bb9af7, #7aa2f7).
  { id: "tokyoNight", label: "Tokyo Night (Neon)", groups: [
    ["#ff9ed8", "#ff4fae", "#c2187a"],
    ["#cda8ff", "#a25cff", "#6c2bd9"],
    ["#8cd5ff", "#4d8dff", "#2a52d6"]] },
  { id: "rainbowSpectrum", label: "Rainbow Spectrum (Pastel)", groups: PASTEL_RAINBOW },
  { id: "rainbowVivid", label: "Rainbow Spectrum (Vivid)", groups: VIVID_RAINBOW },
  // TrackPoint pink-red and the logo's deeper red, with mid greys and whites.
  { id: "thinkpad", label: "Thinkpad", groups: [
    ["#ffa8b6", "#ff7088", "#e04862"],
    ["#d8262e", "#aa1520", "#7a0c14"],
    ["#c8c8c8", "#a6a6a6", "#868686"],
    ["#ffffff", "#f0f0f0", "#dcdcdc"]] },
  // Barely visible dark grey, navy, indigo and violet.
  { id: "midnight", label: "Midnight", head: "#4a4a5e", groups: [
    ["#3a3a3a", "#2c2c2c", "#1f1f1f"],
    ["#1c2a4a", "#142038", "#0d1628"],
    ["#22205a", "#191744", "#100f2e"],
    ["#2e1c4a", "#221438", "#170d28"]] },
  // Near-black and dark grey, all just above the black background.
  { id: "blackout", label: "Blackout", head: "#404040", groups: [
    ["#1a1a1a", "#141414", "#0e0e0e"],
    ["#262626", "#1f1f1f", "#181818"],
    ["#333333", "#2a2a2a", "#212121"]] },
  { id: "matrixGreen", label: "Matrix Green", kind: "solid", groups: solid(0.00, 1.00, 0.25) },
  { id: "emerald", label: "Emerald", kind: "solid", groups: solid(0.05, 0.80, 0.45) },
  { id: "lime", label: "Lime", kind: "solid", groups: solid(0.65, 1.00, 0.10) },
  { id: "mint", label: "Mint", kind: "solid", groups: solid(0.55, 1.00, 0.75) },
  { id: "cyan", label: "Cyan", kind: "solid", groups: solid(0.00, 0.95, 1.00) },
  { id: "iceBlue", label: "Ice Blue", kind: "solid", groups: solid(0.60, 0.85, 1.00) },
  { id: "azure", label: "Azure", kind: "solid", groups: solid(0.15, 0.45, 1.00) },
  { id: "violet", label: "Violet", kind: "solid", groups: solid(0.60, 0.30, 1.00) },
  { id: "magenta", label: "Magenta", kind: "solid", groups: solid(1.00, 0.15, 0.90) },
  { id: "pink", label: "Pink", kind: "solid", groups: solid(1.00, 0.45, 0.70) },
  { id: "red", label: "Red", kind: "solid", groups: solid(1.00, 0.12, 0.12) },
  { id: "orange", label: "Orange", kind: "solid", groups: solid(1.00, 0.50, 0.05) },
  { id: "amber", label: "Amber", kind: "solid", groups: solid(1.00, 0.72, 0.00) },
  { id: "gold", label: "Gold", kind: "solid", groups: solid(1.00, 0.88, 0.35) },
  { id: "white", label: "White", kind: "solid", groups: solid(0.92, 0.92, 0.92) },
  { id: "rainbow", label: "Rainbow", kind: "rainbow", groups: RAINBOW }
]

// The preset for a persisted value (case-insensitive, like the other
// versions), or null for Omarchy Theme and anything unknown.
function find(id) {
  var key = String(id === undefined || id === null ? "" : id).trim().toLowerCase()
  for (var i = 1; i < PRESETS.length; i++) {
    if (PRESETS[i].id.toLowerCase() === key) {
      var p = PRESETS[i]
      return { id: p.id, label: p.label, kind: p.kind || "families", head: p.head || "#ffffff",
        background: "#000000", groups: p.groups }
    }
  }
  return null
}

// The persisted value, normalized: a preset's id, or "omarchy".
function normalize(id) {
  var p = find(id)
  return p ? p.id : OMARCHY
}

function label(id) {
  var p = find(id)
  return p ? p.label : PRESETS[0].label
}

// Dropdown options: { value, label }.
function options() {
  return PRESETS.map(function (p) { return { value: p.id, label: p.label } })
}

// A preset's tail_colors string ("a, b, c | d, e, f").
function tailColorsText(preset) {
  return preset.groups.map(function (g) { return g.join(", ") }).join(" | ")
}
