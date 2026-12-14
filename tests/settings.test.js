// Run with: node --test tests/
const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

function loadLibrary(name) {
  const source = fs.readFileSync(path.join(__dirname, "..", name), "utf8")
  const context = { Math, Number, String, RegExp }
  vm.createContext(context)
  vm.runInContext(source.replace(/^\.pragma library\s*/, ""), context)
  return context
}

function plain(value) { return JSON.parse(JSON.stringify(value)) }

const S = loadLibrary("settings.js")
const P = loadLibrary("presets.js")

const osakaJade = {
  background: "#111c18", foreground: "#C1C497", accent: "#509475",
  green: "#549e6a", blue: "#509475", yellow: "#459451", cyan: "#2DD5B7", magenta: "#D2689C", red: "#FF5345"
}
const shellFallbacks = { foreground: "#ffffff", background: "#000000", accent: "#00ff00", urgent: "#ff0000" }

test("settings.json beats the defaults, in either key style", () => {
  const merged = S.merge({ updateDelay: 2, bold: "partial", asynchronous: true }, null, null)
  assert.equal(merged.update_delay, 2)
  assert.equal(merged.bold, "partial")
  assert.equal(merged.asynchronous, true)
  assert.equal(merged.charset, "ascii")
  assert.equal(S.merge({}, null, null).on_battery, "slow")
  assert.equal(S.merge({}, null, null).color_theme, "omarchy")
})

test("resolve types and clamps every knob", () => {
  const r = S.resolve({ update_delay: "99", opacity: 4, charset: "klingon", on_battery: "PAUSE", start: "full" }, null, null)
  assert.equal(r.updateDelay, 30)   // clamped to the slowest (300 ms a step)
  assert.equal(r.opacity, 1)
  assert.equal(r.charset, "ascii")
  assert.equal(r.onBattery, "pause")
  assert.equal(r.start, "full")
  assert.equal(r.boldLevel, 2)   // default "all"
  assert.equal(S.resolve({ bold: "none" }, null, null).boldLevel, 0)
  assert.equal(S.resolve({ bold: "partial" }, null, null).boldLevel, 1)
  assert.equal(S.resolve({ bold: "B" }, null, null).boldLevel, 2)
  assert.equal(S.resolve({ start: "sideways" }, null, null).start, "wake")
  assert.equal(S.resolve({ pause_when_covered: "false" }, null, null).pauseWhenCovered, false)
})

test("ncurses pairs map to the terminal's ANSI slots from colors.toml", () => {
  const p = plain(S.palette(S.resolve({}, { color: "green", tail_colors: "", head_color: "white" }, null), osakaJade, shellFallbacks))
  assert.deepEqual(p, ["#C1C497", "#549e6a", "#549e6a", "#509475", "#111c18", "#459451", "#2DD5B7", "#D2689C"])
})

test("colors accept ANSI names and hex literals, and fall back sanely", () => {
  assert.equal(S.palette(S.resolve({}, { color: "cyan" }, null), osakaJade, shellFallbacks)[1], "#2DD5B7")
  assert.equal(S.palette(S.resolve({}, { color: "#123456" }, null), osakaJade, shellFallbacks)[1], "#123456")
  assert.equal(S.palette(S.resolve({}, { color: "chartreuse" }, null), osakaJade, shellFallbacks)[1], "#549e6a")
  assert.equal(S.palette(S.resolve({}, { head_color: "#F7E8B2" }, null), osakaJade, shellFallbacks)[0], "#F7E8B2")
  // No colors.toml at all: use what the shell's Color singleton knows.
  const p = plain(S.palette(S.resolve({}, { tail_colors: "" }, null), {}, shellFallbacks))
  assert.equal(p[0], "#ffffff")
  assert.equal(p[1], "#00ff00")
  assert.equal(p[4], "#000000")
  assert.equal(S.ansi(osakaJade, "black", shellFallbacks), "#111c18")
})

// ---- Matrix Screens additions ------------------------------------------------

const tokyo = {
  background: "#1a1b26", foreground: "#a9b1d6", accent: "#7aa2f7",
  green: "#9ece6a", bright_green: "#73daca", cyan: "#7dcfff", blue: "#7aa2f7",
  yellow: "#e0af68", magenta: "#bb9af7", red: "#f7768e"
}

test("Omarchy Theme: the theme's own colors (accent, green, cyan tails; foreground heads)", () => {
  const r = S.resolve({}, null, null)
  assert.equal(r.colorTheme, "omarchy")
  assert.equal(r.columnHue, false)
  const p = plain(S.palette(r, tokyo, shellFallbacks))
  assert.equal(p[0], "#a9b1d6")
  assert.equal(p[1], "#7aa2f7")
  // accent | bright_green, green | bright_cyan (missing, falls back to cyan), cyan
  assert.deepEqual(p.slice(8), ["#7aa2f7", "#73daca", "#9ece6a", "#7dcfff", "#7dcfff"])
  assert.deepEqual(plain(S.tailGroups(r.tailColors)), [[8], [9, 10], [11, 12]])
  assert.equal(r.tailFade, 0.5)
  assert.equal(r.tailHueShift, 6)
  assert.equal(S.backgroundColor(r, tokyo, shellFallbacks), "#1a1b26")
})

test("a color theme replaces every color, whatever settings.json or the theme says", () => {
  const preset = P.find("thinkpad")
  const themeRain = { head_color: "#123456", tail_colors: "#010101", tail_fade: 0.85 }
  const r = S.resolve({ tail_colors: "#020202", head_color: "#030303" }, themeRain, preset)
  assert.equal(r.colorTheme, "thinkpad")
  const p = plain(S.palette(r, tokyo, shellFallbacks))
  assert.equal(p[0], "#ffffff")
  assert.equal(p[1], "#ffa8b6")
  assert.deepEqual(p.slice(8), plain(preset.groups).flat())
  assert.deepEqual(plain(S.tailGroups(r.tailColors)), [[8, 9, 10], [11, 12, 13], [14, 15, 16], [17, 18, 19]])
  assert.equal(S.backgroundColor(r, tokyo, shellFallbacks), "#000000")
  // The theme's fade and hue shift still apply; they're display settings.
  assert.equal(r.tailFade, 0.85)
})

test("every preset fits the shader: 24 tail colors at most", () => {
  for (const o of P.options()) {
    const preset = P.find(o.value)
    if (!preset) continue
    const r = S.resolve({}, null, preset)
    assert.equal(plain(r.tailColors).flat().length, plain(preset.groups).flat().length, o.value)
    assert.ok(plain(r.tailColors).flat().length <= S.MAX_TAIL_COLORS, o.value)
    const p = S.palette(r, tokyo, shellFallbacks)
    for (const c of p.slice(8)) assert.match(c, /^#[0-9a-f]{6}$/)
  }
  assert.equal(S.resolve({}, null, P.find("rainbow")).columnHue, true)
})

test("tile arguments follow the resolved palette", () => {
  const r = S.resolve({}, { head_color: "#ffffff", tail_colors: "#aa0000, #bb0000 | #00cc00", tail_fade: 0.5 }, null)
  const p = S.palette(r, tokyo, shellFallbacks)
  assert.deepEqual(plain(S.tileArgs(r, p, "#1a1b26")), ["#1a1b26", "#aa0000 #bb0000|#00cc00", "#ffffff", "0.5", "6"])
  const plainR = S.resolve({}, { tail_colors: "", color: "green" }, null)
  assert.equal(S.tileArgs(plainR, S.palette(plainR, tokyo, shellFallbacks), "#000000")[1], "#9ece6a")
})

test("plugin entry is found in plugins[] or in the bar layout, and settings are written there", () => {
  const id = "io.github.whiskeytangofussell.matrixscreens"
  assert.deepEqual(plain(S.pluginEntry({ plugins: [{ id, screensaver: true }] }, id)), { id, screensaver: true })
  const config = { plugins: [{ id: "other" }], bar: { layout: { left: [], center: [], right: ["omarchy.clock", id] } } }
  assert.deepEqual(plain(S.pluginEntry(config, id)), {})
  assert.equal(S.setPluginSetting(config, id, "lock_screen", false), true)
  assert.deepEqual(plain(config.bar.layout.right[1]), { id, lock_screen: false })
  assert.equal(S.pluginEntry(config, id).lock_screen, false)
  assert.equal(S.setPluginSetting({ plugins: [] }, id, "x", 1), false)
  assert.equal(S.resolve({}, null, null).lockScreen, false)   // off until switched on
  assert.equal(S.resolve({}, null, null).screensaver, false)
})

test("setting a key to undefined removes it from the entry", () => {
  const id = "io.github.whiskeytangofussell.matrixscreens"
  const config = { bar: { layout: { right: [{ id, update_delay: 5, font_family: "" }] } } }
  S.setPluginSetting(config, id, "update_delay", undefined)
  assert.deepEqual(Object.keys(config.bar.layout.right[0]).sort(), ["font_family", "id"])
})

test("settings.json helpers: set/remove keys, migrate a legacy shell.json entry", () => {
  const id = "io.github.whiskeytangofussell.matrixscreens"
  const a = { screensaver: true }
  const b = S.withSetting(a, "font_size", 18)
  assert.deepEqual(plain(a), { screensaver: true })        // not mutated
  assert.deepEqual(plain(b), { screensaver: true, font_size: 18 })
  assert.deepEqual(plain(S.withSetting(b, "screensaver", undefined)), { font_size: 18 })
  const config = { bar: { layout: { right: [{ id, screensaver: true, lock_screen: false }] } } }
  assert.deepEqual(plain(S.legacySettings(S.pluginEntry(config, id))), { screensaver: true, lock_screen: false })
  S.stripPluginEntry(config, id)
  assert.deepEqual(plain(config.bar.layout.right[0]), { id })
  assert.equal(S.legacySettings(S.pluginEntry(config, id)), null)
})

test("a theme's matrix_* keys in colors.toml are its rain defaults with Omarchy Theme; your settings still win", () => {
  const colors = { background: "#0b0b12", foreground: "#e0e0ff", accent: "#ff2bd6",
    matrix_head_color: "#ffffff", matrix_tail_colors: "#ff1f3d | #00ff4c", matrix_tail_fade: 0.85, matrix_tail_hue_shift: 3 }
  const rain = S.themeRainDefaults(colors)
  assert.deepEqual(plain(rain), { head_color: "#ffffff", tail_colors: "#ff1f3d | #00ff4c", tail_fade: 0.85, tail_hue_shift: 3 })
  assert.equal(S.themeRainDefaults({ accent: "#fff" }), null)
  // Theme default
  let r = S.resolve({}, rain, null)
  assert.deepEqual(plain(S.palette(r, colors, {})).slice(8), ["#ff1f3d", "#00ff4c"])
  assert.equal(r.tailFade, 0.85)
  assert.equal(r.tailHueShift, 3)
  assert.equal(S.palette(r, colors, {})[0], "#ffffff")
  // Your settings beat everything
  assert.equal(S.resolve({ tail_fade: 0.2 }, rain, null).tailFade, 0.2)
})
