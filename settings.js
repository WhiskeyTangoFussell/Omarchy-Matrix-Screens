.pragma library

// Matrix Screens settings: how the plugin's settings.json, the color theme
// and the built-in defaults combine, and how color names map
// onto the active theme's colors.toml. Pure JS so `node --test` covers it.
//
// Derived from omatrix's settings.js (© 0x1ocean, GPL-3.0-or-later).

// Everything except colors. The text and display settings and their
// defaults are the Windows and macOS Matrix screen savers' (MatrixSettings;
// see rain.js for what they mean), with Caskaydia Cove bundled.
//
// Only your own settings change these: the plugin's settings.json. Both
// snake_case and the other versions' camelCase names work.
var DEFAULTS = {
  // The rain's colors: "omarchy" for the active theme's own colors, or one
  // of the presets in presets.js (the Windows and macOS versions' palettes).
  color_theme: "omarchy",
  // "" = Omarchy's monospace font.
  font_family: "CaskaydiaCove Nerd Font Mono",
  // One of SIZE_LEVELS.
  font_size: 16,
  glyph_style: "classic",
  // 1-4.
  speed: 4,
  // How much streams differ in speed and length: "low", "medium", "high"
  // (VARIANCES).
  variance: "medium",
  // One of DENSITY_LEVELS.
  density: 4,

  opacity: 1.0,
  backdrop_opacity: 0.0,
  pause_when_covered: true,
  pause_when_locked: true,
  // On battery: "run" (at 30 fps, without the glow) or "pause".
  on_battery: "run",

  // When the rain is the desktop background: "tile" while a rain tile is the
  // selected background, "always" under every background, "off" never.
  background: "tile",
  // Write a rain tile for the active theme into the background switcher.
  background_tile: true,
  // Start the rain as the screensaver when the computer goes idle.
  screensaver: false,
  // Close the screensaver when the mouse moves, not just on a key press.
  screensaver_dismiss_on_mouse: true
}

// The text and display settings the panel edits (and resets).
var DISPLAY_KEYS = ["font_family", "font_size", "glyph_style", "speed", "variance", "density"]

var SPEED_RANGE = [1, 4]

// Font size steps in pixels (the panel labels them 1-5); other values round
// to the nearest one.
var SIZE_LEVELS = [12, 14, 16, 18, 20]

function nearestLevel(value, levels) {
  var best = levels[0]
  for (var i = 1; i < levels.length; i++) if (Math.abs(levels[i] - value) < Math.abs(best - value)) best = levels[i]
  return best
}

// Density steps (the panel labels them 1-4); other values round to one.
var DENSITY_LEVELS = [2, 3, 4, 5]

// The Variance setting: speed spread (how much faster than the base speed a
// stream may fall, %), length variance (± % of the mean trail length), the
// trail length itself and the glyph-change rate (the other versions' 1-10
// and 0-10 scales). Medium's spreads
// are the Windows and macOS versions' maximums; Low takes them away, High
// doubles them.
var VARIANCE_LEVELS = ["low", "medium", "high"]
var VARIANCES = {
  low: { speedSpread: 0, lengthVariance: 0, trailLength: 3, mutationRate: 3 },
  medium: { speedSpread: 300, lengthVariance: 100, trailLength: 4, mutationRate: 5 },
  high: { speedSpread: 600, lengthVariance: 200, trailLength: 5, mutationRate: 7 }
}

// Not a setting: 60 frames a second when plugged in, 30 on battery.
var FRAME_RATE_PLUGGED_IN = 60
var FRAME_RATE_ON_BATTERY = 30

// The color keys. They come from the color theme only: a preset's fixed
// colors, or for Omarchy Theme the active theme's colors.toml.
var COLOR_KEYS = ["color", "tail_colors", "head_color", "background_color"]

// Omarchy Theme: the theme's own colors. Heads in the foreground color,
// tails in its accent, green and cyan (bright and normal shades), unless the
// theme ships matrix_* keys of its own (themeRainDefaults).
var THEME_COLORS = {
  color: "accent",
  tail_colors: "accent | bright_green, green | bright_cyan, cyan",
  head_color: "foreground",
  background_color: "background"
}

function camel(key) {
  return key.replace(/_([a-z])/g, function (_, c) { return c.toUpperCase() })
}

function lookup(source, key) {
  if (!source) return undefined
  if (source[key] !== undefined && source[key] !== null) return source[key]
  var alt = camel(key)
  if (source[alt] !== undefined && source[alt] !== null) return source[alt]
  return undefined
}

// Precedence: settings.json > the theme's matrix_* defaults > DEFAULTS.
// Colors come from the color theme alone: `preset` (presets.js find()) when
// one is chosen, else the theme's matrix_* keys, else THEME_COLORS. Both
// snake_case (TOML style) and camelCase (JSON style) keys are accepted.
// themeRain: the theme's own rain defaults (themeRainDefaults()), or null.
function merge(userSettings, themeRain, preset) {
  var theme = themeRain || {}
  var out = {}
  var key
  for (key in DEFAULTS) out[key] = pick(userSettings, key, DEFAULTS[key])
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

// A theme can ship its own rain defaults as extra keys in its colors.toml:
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

function pick(userSettings, key, fallback) {
  var value = lookup(userSettings, key)
  return value === undefined ? fallback : value
}

function number(value, fallback, minimum, maximum) {
  var n = Number(value)
  if (!isFinite(n)) n = fallback
  return Math.max(minimum, Math.min(maximum, n))
}

function bool(value, fallback) {
  if (typeof value === "boolean") return value
  if (value === "true" || value === 1) return true
  if (value === "false" || value === 0) return false
  return fallback
}

function oneOf(value, allowed, fallback) {
  var text = String(value === undefined || value === null ? "" : value).trim().toLowerCase()
  return allowed.indexOf(text) !== -1 ? text : fallback
}

// The 16-color mapping Omarchy's terminal templates use, so cmatrix's
// COLOR_GREEN is the theme's `green` and COLOR_WHITE its `foreground`. Any
// other colors.toml key (accent, bright_cyan, orange, ...) works by name too.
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

var HEX = /^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$/

function resolveColor(themeColors, value, fallbackName, fallbacks) {
  var text = String(value === undefined || value === null ? "" : value).trim()
  if (HEX.test(text)) return text
  return ansi(themeColors, text, fallbacks) || ansi(themeColors, fallbackName, fallbacks)
}

// Palette slots as cmatrix.js numbers them: COLOR_HEAD, COLOR_MATRIX, then
// the rainbow pairs green, blue, black, yellow, cyan, magenta, then from
// slot 8 the tail colors.
function palette(settings, themeColors, fallbacks) {
  // Accepts either a merged (snake_case) or a resolved (camelCase) object.
  var head = settings.headColor !== undefined ? settings.headColor : settings.head_color
  var tails = settings.tailColors !== undefined ? settings.tailColors : tailColors(settings.tail_colors)
  var out = [
    resolveColor(themeColors, head, "white", fallbacks),
    resolveColor(themeColors, settings.color, "green", fallbacks),
    ansi(themeColors, "green", fallbacks),
    ansi(themeColors, "blue", fallbacks),
    ansi(themeColors, "black", fallbacks),
    ansi(themeColors, "yellow", fallbacks),
    ansi(themeColors, "cyan", fallbacks),
    ansi(themeColors, "magenta", fallbacks)
  ]
  for (var i = 0; i < tails.length; i++) {
    for (var k = 0; k < tails[i].length; k++) out.push(resolveColor(themeColors, tails[i][k], "green", fallbacks))
  }
  return out
}

function backgroundColor(settings, themeColors, fallbacks) {
  var value = settings.backgroundColor !== undefined ? settings.backgroundColor : settings.background_color
  return resolveColor(themeColors, value, "black", fallbacks)
}

// Palette slots 8.. hold the tail colors (hue families).
var TAIL_SLOT = 8
var MAX_TAIL_COLORS = 24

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

// The engine's view of tailColors: the same groups as palette slot numbers.
function tailGroups(groups) {
  var out = []
  var slot = TAIL_SLOT
  for (var i = 0; i < (groups || []).length; i++) {
    var group = []
    for (var k = 0; k < groups[i].length; k++) group.push(slot++)
    out.push(group)
  }
  return out
}

// Everything the renderer needs, typed and clamped.
// preset: the chosen color theme (presets.js find()), null for Omarchy Theme.
function resolve(userSettings, themeRain, preset) {
  var s = merge(userSettings, themeRain, preset)
  var variance = oneOf(s.variance, VARIANCE_LEVELS, DEFAULTS.variance)
  return {
    colorTheme: preset ? preset.id : "omarchy",
    fontFamily: String(s.font_family === undefined || s.font_family === null ? "" : s.font_family).trim(),
    fontSize: nearestLevel(number(s.font_size, DEFAULTS.font_size, 0, 1000), SIZE_LEVELS),
    glyphStyle: String(s.glyph_style || DEFAULTS.glyph_style),
    speed: Math.round(number(s.speed, DEFAULTS.speed, SPEED_RANGE[0], SPEED_RANGE[1])),
    variance: variance,
    speedSpread: VARIANCES[variance].speedSpread,
    density: Math.round(number(s.density, DEFAULTS.density, DENSITY_LEVELS[0], DENSITY_LEVELS[DENSITY_LEVELS.length - 1])),
    trailLength: VARIANCES[variance].trailLength,
    lengthVariance: VARIANCES[variance].lengthVariance,
    mutationRate: VARIANCES[variance].mutationRate,
    // Not a setting: on when plugged in, off on battery (withPower).
    glidingMotion: true,
    // Not settings: always on (they cost nothing measurable).
    brightHeads: true,
    fadeTrails: true,
    // Not a setting: on when plugged in, off on battery (withPower).
    glow: true,
    // Not a setting: always on.
    blendColors: true,
    color: s.color,
    tailColors: tailColors(s.tail_colors),
    headColor: s.head_color,
    backgroundColor: s.background_color,
    opacity: number(s.opacity, 1, 0, 1),
    backdropOpacity: number(s.backdrop_opacity, 0, 0, 1),
    pauseWhenCovered: bool(s.pause_when_covered, true),
    pauseWhenLocked: bool(s.pause_when_locked, true),
    // Earlier versions' "slow" and "ignore" both run now.
    onBattery: oneOf(s.on_battery, ["pause"], "run"),
    background: oneOf(s.background, ["tile", "always", "off"], "tile"),
    backgroundTile: bool(s.background_tile, true),
    screensaver: bool(s.screensaver, false),
    screensaverDismissOnMouse: bool(s.screensaver_dismiss_on_mouse, true),
    raw: s
  }
}

// The resolved settings for the power source: on battery the head glow and
// gliding motion are off and the rain runs at 30 frames a second, to save
// power; plugged in, glow, gliding and 60.
function withPower(config, onBattery) {
  var out = {}
  for (var k in config) out[k] = config[k]
  out.glow = !onBattery
  out.glidingMotion = !onBattery
  out.frameRate = effectiveFrameRate(config, onBattery)
  return out
}

function effectiveFrameRate(config, onBattery) {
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
  var tails = config.tailColors || []
  for (var i = 0; i < tails.length; i++) {
    var f = []
    for (var k = 0; k < tails[i].length; k++) f.push(palette[slot++])
    families.push(f)
  }
  if (families.length === 0) return { kind: "solid", color: palette[1], head: head }
  return { kind: "families", families: families, head: head }
}

// The arguments bin/matrix-screens tile takes for this palette: background,
// tail groups as "a b c|d e", head color, fade and hue shift (the tile's
// stand-ins for Fade Trails and Blend Colors).
function tileArgs(config, palette, background) {
  var groups = []
  var slot = TAIL_SLOT
  var tails = config.tailColors || []
  for (var i = 0; i < tails.length; i++) {
    var shades = []
    for (var k = 0; k < tails[i].length; k++) shades.push(palette[slot++])
    groups.push(shades.join(" "))
  }
  if (groups.length === 0) groups.push(palette[1])
  return [String(background), groups.join("|"), String(palette[0]), config.fadeTrails ? "0.85" : "0", config.blendColors ? "3" : "0"]
}

// The plugin's entry in shell.json. A service sits in plugins[]; a plugin
// with a bar widget is enabled by its place in bar.layout instead, as a bare
// id string or an object. Returns {} when there is none.
function pluginEntry(config, id) {
  if (!config || typeof config !== "object") return {}
  var i
  var plugins = Array.isArray(config.plugins) ? config.plugins : []
  for (i = 0; i < plugins.length; i++) {
    if (plugins[i] && typeof plugins[i] === "object" && String(plugins[i].id || "") === id) return plugins[i]
  }
  var layout = config.bar && config.bar.layout ? config.bar.layout : null
  var sections = ["left", "center", "right"]
  for (var k = 0; layout && k < sections.length; k++) {
    var entries = Array.isArray(layout[sections[k]]) ? layout[sections[k]] : []
    for (i = 0; i < entries.length; i++) {
      if (entries[i] && typeof entries[i] === "object" && String(entries[i].id || "") === id) return entries[i]
    }
  }
  return {}
}

// Writes one setting into the plugin's entry, in place (for
// shell.mutateShellConfig); undefined removes it. A bare id string in the
// bar becomes an object. Returns false when the plugin has no entry.
function setPluginSetting(config, id, key, value) {
  if (!config || typeof config !== "object") return false
  var i
  var plugins = Array.isArray(config.plugins) ? config.plugins : []
  for (i = 0; i < plugins.length; i++) {
    if (plugins[i] && typeof plugins[i] === "object" && String(plugins[i].id || "") === id) {
      if (value === undefined) delete plugins[i][key]
      else plugins[i][key] = value
      return true
    }
  }
  var layout = config.bar && config.bar.layout ? config.bar.layout : null
  var sections = ["left", "center", "right"]
  for (var k = 0; layout && k < sections.length; k++) {
    var entries = Array.isArray(layout[sections[k]]) ? layout[sections[k]] : []
    for (i = 0; i < entries.length; i++) {
      if (entries[i] === id) entries[i] = { id: id }
      if (entries[i] && typeof entries[i] === "object" && String(entries[i].id || "") === id) {
        if (value === undefined) delete entries[i][key]
        else entries[i][key] = value
        return true
      }
    }
  }
  return false
}

// ---- the plugin's own settings file ------------------------------------------
//
// ~/.config/omarchy/matrix-screens/settings.json holds every setting; the
// plugin's shell.json entry is only its bare { id } (which enables it).

// A copy of the settings object with one key set; undefined removes it.
function withSetting(settings, key, value) {
  var out = {}
  for (var k in settings || {}) out[k] = settings[k]
  if (value === undefined) delete out[key]
  else out[key] = value
  return out
}

// Settings left in a shell.json plugin entry by older versions (everything
// but the id), to move into settings.json.
function legacySettings(entry) {
  var out = {}
  var any = false
  for (var k in entry || {}) {
    if (k === "id") continue
    out[k] = entry[k]
    any = true
  }
  return any ? out : null
}

// Strips the plugin's shell.json entry back to its id, in place (for
// shell.mutateShellConfig).
function stripPluginEntry(config, id) {
  var entry = pluginEntry(config, id)
  for (var k in entry) if (k !== "id") delete entry[k]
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
