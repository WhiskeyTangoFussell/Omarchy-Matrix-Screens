.pragma library

// Matrix Screens settings: how the plugin's settings.json, the color theme
// and the built-in defaults combine, and how color names map onto the
// active theme's colors.toml. Pure JS so `node --test` covers it.
//
// Derived from omatrix's settings.js (© 0x1ocean, GPL-3.0-or-later).

// Shown beside the name in the panel. Keep in step with manifest.json's
// "version" (a test checks): a plugin's QML cannot read its manifest.
var VERSION = "2.0.0"

// The Omarchy release this version is written and tested against, shown
// beside the version. Update it when retesting on a newer Omarchy.
var OMARCHY_TARGET = "4.6.1"

// Every setting settings.json can hold, with its default. The panel writes
// them; a value back at its default is removed from the file. The Background
// switch is saved too, as background_on (Rain.qml), with no default: until
// it's first set, it follows whether the rain tile is selected.
var DEFAULTS = {
  // The rain's colors: "omarchy" for the active theme's own colors, or one
  // of the color themes in presets.js.
  color_theme: "omarchy",
  // One of SIZE_LEVELS.
  font_size: 16,
  // One of rain.js GLYPH_STYLES.
  glyph_style: "alphanumeric",
  // 1-4.
  speed: 4,
  // One of VARIANCE_LEVELS.
  variance: "medium",
  // One of DENSITY_LEVELS.
  density: 4,
  // Start the rain as the screensaver when the computer goes idle.
  screensaver: false
}

// The rain's only font: the bundled face (fonts/), drawn bold.
var BUNDLED_FONT = "CaskaydiaCove Nerd Font Mono"

// Font size steps in pixels (the panel labels them 1-5); other values round
// to the nearest one.
var SIZE_LEVELS = [12, 14, 16, 18, 20]

// Speed steps (rain.js rowsPerSecond's scale).
var SPEED_LEVELS = [1, 2, 3, 4]

// Density steps (rain.js meanSpawnInterval's scale; the panel labels them
// 1-4); other values round to one.
var DENSITY_LEVELS = [2, 3, 4, 5]

// Variance: how much streams differ in speed (speedSpread: up to that many
// % faster than the base speed) and length (lengthVariance: ± % of the mean
// trail length), with the trail length and the glyph-change rate (rain.js
// meanTrailFraction and mutationsPerCellPerSecond).
var VARIANCE_LEVELS = ["low", "medium", "high"]
var VARIANCES = {
  low: { speedSpread: 0, lengthVariance: 0, trailLength: 3, mutationRate: 3 },
  medium: { speedSpread: 300, lengthVariance: 100, trailLength: 4, mutationRate: 5 },
  high: { speedSpread: 600, lengthVariance: 200, trailLength: 5, mutationRate: 7 }
}

// Frame rate by power source (withPower).
var FRAME_RATE_PLUGGED_IN = 60
var FRAME_RATE_ON_BATTERY = 30

// Omarchy Theme: the theme's own colors. Heads in the foreground color,
// tails in its accent, green and cyan (bright and normal shades), unless the
// theme ships matrix_* keys of its own (themeRainDefaults).
var THEME_COLORS = {
  color: "accent",
  tail_colors: "accent | bright_green, green | bright_cyan, cyan",
  head_color: "foreground",
  background_color: "background"
}

// font_size → fontSize (the resolved settings' names).
function camel(key) {
  return key.replace(/_([a-z])/g, function (_, c) { return c.toUpperCase() })
}

function lookup(source, key) {
  if (!source) return undefined
  var value = source[key]
  return value === undefined || value === null ? undefined : value
}

function nearestLevel(value, levels) {
  var best = levels[0]
  for (var i = 1; i < levels.length; i++) if (Math.abs(levels[i] - value) < Math.abs(best - value)) best = levels[i]
  return best
}

// settings.json over DEFAULTS, plus the colors: from `preset` (presets.js
// find()) when a color theme is chosen, else the theme's matrix_* keys
// (themeRain, themeRainDefaults() output), else THEME_COLORS.
function merge(userSettings, themeRain, preset) {
  var theme = themeRain || {}
  var out = {}
  var key
  for (key in DEFAULTS) {
    var value = lookup(userSettings, key)
    out[key] = value === undefined ? DEFAULTS[key] : value
  }
  if (preset) {
    out.color = preset.groups[0][0]
    out.tail_colors = preset.groups.map(function (g) { return g.join(", ") }).join(" | ")
    out.head_color = preset.head
    out.background_color = preset.background
  } else {
    for (key in THEME_COLORS) out[key] = theme[key] !== undefined ? theme[key] : THEME_COLORS[key]
  }
  return out
}

// A theme can ship its own rain colors as extra keys in its colors.toml:
//   matrix_head_color, matrix_color, matrix_tail_colors, matrix_background_color
// They apply with Omarchy Theme.
var THEME_RAIN_KEYS = ["head_color", "color", "tail_colors", "background_color"]

function themeRainDefaults(themeColors) {
  var out = null
  for (var i = 0; i < THEME_RAIN_KEYS.length; i++) {
    var value = (themeColors || {})["matrix_" + THEME_RAIN_KEYS[i]]
    if (value === undefined || value === null || value === "") continue
    if (!out) out = {}
    out[THEME_RAIN_KEYS[i]] = value
  }
  return out
}

function number(value, fallback, minimum, maximum) {
  var n = Number(value)
  if (!isFinite(n)) n = fallback
  return Math.max(minimum, Math.min(maximum, n))
}

function oneOf(value, allowed, fallback) {
  var text = String(value === undefined || value === null ? "" : value).trim().toLowerCase()
  return allowed.indexOf(text) !== -1 ? text : fallback
}

var HEX = /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/

// A color name from the theme's colors.toml (accent, foreground,
// bright_cyan, ...). The basic names fall back to the shell's own colors
// when the theme lacks them, as Omarchy's terminal templates map them;
// bright_* falls back to the normal shade.
function ansi(themeColors, name, fallbacks) {
  var c = themeColors || {}
  var f = fallbacks || {}
  var key = String(name || "").trim().toLowerCase()
  switch (key) {
  case "white": return c.foreground || f.foreground
  case "black": return c.background || f.background
  case "green": return c.green || f.accent
  case "red": return c.red || f.urgent
  case "blue": return c.blue || f.accent
  case "yellow": return c.yellow || f.accent
  case "cyan": return c.cyan || f.accent
  case "magenta": return c.magenta || f.accent
  }
  if (key && HEX.test(String(c[key] || ""))) return c[key]
  if (key && HEX.test(String(f[key] || ""))) return f[key]
  if (key.indexOf("bright_") === 0) return ansi(themeColors, key.substring(7), fallbacks)
  return undefined
}

function resolveColor(themeColors, value, fallbackName, fallbacks) {
  var text = String(value === undefined || value === null ? "" : value).trim()
  if (HEX.test(text)) return text
  return ansi(themeColors, text, fallbacks) || ansi(themeColors, fallbackName, fallbacks)
}

// The resolved colors as hex: [head, color, then the tail colors from
// TAIL_SLOT on, family by family].
var TAIL_SLOT = 2
var MAX_TAIL_COLORS = 24

function palette(config, themeColors, fallbacks) {
  var out = [
    resolveColor(themeColors, config.headColor, "white", fallbacks),
    resolveColor(themeColors, config.color, "green", fallbacks)
  ]
  var tails = config.tailColors
  for (var i = 0; i < tails.length; i++) {
    for (var k = 0; k < tails[i].length; k++) out.push(resolveColor(themeColors, tails[i][k], "green", fallbacks))
  }
  return out
}

function backgroundColor(config, themeColors, fallbacks) {
  return resolveColor(themeColors, config.backgroundColor, "black", fallbacks)
}

// tail_colors: hue families separated by "|", shades within a family by
// ",", light to dark, e.g. "#f8d,#f2b,#b07 | #d9f,#b4f,#70d". Empty means
// the single `color`.
function tailColors(value) {
  var groups = []
  var total = 0
  var parts = String(value === undefined || value === null ? "" : value).split("|")
  for (var i = 0; i < parts.length; i++) {
    var group = []
    var shades = parts[i].split(",")
    for (var k = 0; k < shades.length && total < MAX_TAIL_COLORS; k++) {
      var shade = shades[k].trim()
      if (!shade) continue
      group.push(shade)
      total++
    }
    if (group.length > 0) groups.push(group)
  }
  return groups
}

// Everything the renderer needs, typed and clamped. preset: the chosen
// color theme (presets.js find()), null for Omarchy Theme.
function resolve(userSettings, themeRain, preset) {
  var s = merge(userSettings, themeRain, preset)
  var variance = oneOf(s.variance, VARIANCE_LEVELS, DEFAULTS.variance)
  var v = VARIANCES[variance]
  return {
    colorTheme: preset ? preset.id : "omarchy",
    fontFamily: BUNDLED_FONT,
    fontSize: nearestLevel(number(s.font_size, DEFAULTS.font_size, 0, 1000), SIZE_LEVELS),
    glyphStyle: String(s.glyph_style || DEFAULTS.glyph_style),
    speed: Math.round(number(s.speed, DEFAULTS.speed, SPEED_LEVELS[0], SPEED_LEVELS[SPEED_LEVELS.length - 1])),
    density: Math.round(number(s.density, DEFAULTS.density, DENSITY_LEVELS[0], DENSITY_LEVELS[DENSITY_LEVELS.length - 1])),
    variance: variance,
    speedSpread: v.speedSpread,
    lengthVariance: v.lengthVariance,
    trailLength: v.trailLength,
    mutationRate: v.mutationRate,
    // Set by withPower.
    glidingMotion: true,
    glow: true,
    color: s.color,
    tailColors: tailColors(s.tail_colors),
    headColor: s.head_color,
    backgroundColor: s.background_color,
    screensaver: s.screensaver === true || s.screensaver === "true"
  }
}

// The resolved settings for the power source: plugged in, gliding heads,
// the head glow and 60 frames a second; on battery, to save power, heads
// that step a row at a time, no glow and 30.
function withPower(config, onBattery) {
  var out = {}
  for (var k in config) out[k] = config[k]
  out.glow = !onBattery
  out.glidingMotion = !onBattery
  out.frameRate = frameRate(onBattery)
  return out
}

function frameRate(onBattery) {
  return onBattery ? FRAME_RATE_ON_BATTERY : FRAME_RATE_PLUGGED_IN
}

// What the renderer colors with (rain.js colorTable's input): the color
// theme's kind, with the resolved colors. palette is palette() output.
function scheme(config, palette, preset) {
  var head = palette[0]
  if (preset && preset.kind === "rainbow") return { kind: "rainbow", head: head }
  if (preset && preset.kind === "solid") return { kind: "solid", color: palette[TAIL_SLOT], head: head }
  var families = []
  var slot = TAIL_SLOT
  var tails = config.tailColors
  for (var i = 0; i < tails.length; i++) {
    var f = []
    for (var k = 0; k < tails[i].length; k++) f.push(palette[slot++])
    families.push(f)
  }
  if (families.length === 0) return { kind: "solid", color: palette[1], head: head }
  return { kind: "families", families: families, head: head }
}

// The arguments bin/matrix-screens tile takes for this palette: background,
// tail groups as "a b c|d e" and the head color.
function tileArgs(config, palette, background) {
  var groups = []
  var slot = TAIL_SLOT
  var tails = config.tailColors
  for (var i = 0; i < tails.length; i++) {
    var shades = []
    for (var k = 0; k < tails[i].length; k++) shades.push(palette[slot++])
    groups.push(shades.join(" "))
  }
  if (groups.length === 0) groups.push(palette[1])
  return [String(background), groups.join("|"), String(palette[0])]
}

// A copy of the settings object with one key set; undefined removes it.
function withSetting(settings, key, value) {
  var out = {}
  for (var k in settings || {}) out[k] = settings[k]
  if (value === undefined) delete out[key]
  else out[key] = value
  return out
}

// Minimal TOML reader for the flat `key = value` files themes ship.
function parseFlatToml(raw) {
  var out = {}
  var lines = String(raw || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].replace(/^\s+|\s+$/g, "")
    if (!line || line.charAt(0) === "#" || line.charAt(0) === "[") continue
    var eq = line.indexOf("=")
    if (eq < 0) continue
    var key = line.substring(0, eq).replace(/^\s+|\s+$/g, "")
    var value = line.substring(eq + 1).replace(/^\s+|\s+$/g, "")
    var quoted = value.match(/^"((?:[^"\\]|\\.)*)"(\s*#.*)?$/)
    if (quoted) {
      out[key] = quoted[1].replace(/\\"/g, "\"")
      continue
    }
    value = value.replace(/\s+#.*$/, "")
    if (value === "true") out[key] = true
    else if (value === "false") out[key] = false
    else if (/^-?\d+(\.\d+)?$/.test(value)) out[key] = Number(value)
    else out[key] = value
  }
  return out
}
