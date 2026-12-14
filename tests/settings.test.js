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

test("settings.json beats the defaults, in either key style (the other versions' names work)", () => {
  const merged = S.merge({ fontSize: 20, glyph_style: "katakana", onBattery: "pause" }, null, null)
  assert.equal(merged.font_size, 20)
  assert.equal(merged.glyph_style, "katakana")
  assert.equal(merged.on_battery, "pause")
  assert.equal(merged.color_theme, "omarchy")
})

test("appearance defaults", () => {
  const r = S.resolve({}, null, null)
  assert.equal(r.fontFamily, "CaskaydiaCove Nerd Font Mono")
  assert.equal(r.fontSize, 16)
  assert.equal(r.glyphStyle, "alphanumeric")
  assert.equal(r.speed, 4)
  assert.equal(r.variance, "medium")
  assert.equal(r.speedSpread, 300)       // the other versions' maximums
  assert.equal(r.density, 4)
  assert.equal(r.trailLength, 4)        // Medium
  assert.equal(S.resolve({ trail_length: 9 }, null, null).trailLength, 4)   // not a setting any more
  assert.deepEqual([3, 5], ["low", "high"].map(v => S.resolve({ variance: v }, null, null).trailLength))
  assert.equal(r.lengthVariance, 100)
  assert.equal(r.mutationRate, 5)        // Medium
  assert.deepEqual([3, 7], ["low", "high"].map(v => S.resolve({ variance: v }, null, null).mutationRate))
  for (const k of ["glidingMotion", "brightHeads", "fadeTrails", "blendColors"]) assert.equal(r[k], true, k)
  const off = S.resolve({ bright_heads: false, fade_trails: false }, null, null)
  assert.deepEqual([off.brightHeads, off.fadeTrails], [true, true])   // not settings any more
})

test("resolve types and clamps every knob", () => {
  const r = S.resolve({ speed: "99", density: 0, font_size: 100, frame_rate: 75, opacity: 4, on_battery: "PAUSE",
    variance: "extreme", mutation_rate: 11, gliding_motion: "false" }, null, null)
  assert.equal(r.speed, 4)             // 1-4
  assert.equal(S.resolve({ speed: 2.4 }, null, null).speed, 2)
  assert.equal(r.density, 2)             // 2-5
  assert.equal(S.resolve({ density: 3.5 }, null, null).density, 4)
  assert.equal(S.resolve({ density: 3.4 }, null, null).density, 3)
  assert.equal(r.fontSize, 20)         // 12-20 in steps of 2
  assert.deepEqual([8, 13, 15, 17.5, 19, 24].map(v => S.resolve({ font_size: v }, null, null).fontSize), [12, 12, 14, 18, 18, 20])
  assert.equal(r.opacity, 1)
  assert.equal(r.onBattery, "pause")
  assert.equal(r.variance, "medium")   // not a level
  const low = S.resolve({ variance: "Low" }, null, null)
  assert.deepEqual([low.speedSpread, low.lengthVariance], [0, 0])
  const high = S.resolve({ variance: "high" }, null, null)
  assert.deepEqual([high.speedSpread, high.lengthVariance], [600, 200])
  assert.equal(r.mutationRate, 5)     // mutation_rate isn't a setting any more
  assert.equal(S.resolve({ pause_when_covered: "false" }, null, null).pauseWhenCovered, false)
})

test("glow and gliding follow the power source, whatever settings.json says", () => {
  const r = S.resolve({ glow: false, gliding_motion: false, blend_colors: false }, null, null)
  assert.equal(S.withPower(r, false).glow, true)
  assert.equal(S.withPower(r, true).glow, false)
  assert.equal(S.withPower(r, false).glidingMotion, true)
  assert.equal(S.withPower(r, true).glidingMotion, false)
  assert.equal(r.blendColors, true)
  assert.equal(S.withPower(r, true).speed, r.speed)
  assert.equal(r.glow, true)            // untouched
})

test("frame rate follows the power source: 60 plugged in, 30 on battery", () => {
  const r = S.resolve({ frame_rate: 144, on_battery: "ignore" }, null, null)
  assert.equal(S.effectiveFrameRate(r, false), 60)
  assert.equal(S.effectiveFrameRate(r, true), 30)
  assert.equal(S.withPower(r, false).frameRate, 60)
  assert.equal(S.withPower(r, true).frameRate, 30)
  assert.equal(r.onBattery, "run")
  assert.equal(S.resolve({ on_battery: "slow" }, null, null).onBattery, "run")
})

test("flat toml reader handles the value shapes a theme file uses", () => {
  const parsed = S.parseFlatToml(["# comment", "[section]", 'mode = "dark"', "n = 4", "x = true # trailing",
    'color = "#549e6a"', "opacity = 0.9"].join("\n"))
  assert.deepEqual(plain(parsed), { mode: "dark", n: 4, x: true, color: "#549e6a", opacity: 0.9 })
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
  const p = plain(S.palette(r, tokyo, shellFallbacks))
  assert.equal(p[0], "#a9b1d6")
  assert.equal(p[1], "#7aa2f7")
  // accent | bright_green, green | bright_cyan (missing, falls back to cyan), cyan
  assert.deepEqual(p.slice(8), ["#7aa2f7", "#73daca", "#9ece6a", "#7dcfff", "#7dcfff"])
  assert.deepEqual(plain(S.tailGroups(r.tailColors)), [[8], [9, 10], [11, 12]])
  assert.deepEqual(plain(S.scheme(r, p, null)), { kind: "families", head: "#a9b1d6",
    families: [["#7aa2f7"], ["#73daca", "#9ece6a"], ["#7dcfff", "#7dcfff"]] })
  assert.equal(S.backgroundColor(r, tokyo, shellFallbacks), "#1a1b26")
})

test("a color theme replaces every color, whatever settings.json or the theme says", () => {
  const preset = P.find("thinkpad")
  const themeRain = { head_color: "#123456", tail_colors: "#010101" }
  const r = S.resolve({ tail_colors: "#020202", head_color: "#030303" }, themeRain, preset)
  assert.equal(r.colorTheme, "thinkpad")
  const p = plain(S.palette(r, tokyo, shellFallbacks))
  assert.equal(p[0], "#ffffff")
  assert.equal(p[1], "#ffa8b6")
  assert.deepEqual(p.slice(8), plain(preset.groups).flat())
  assert.deepEqual(plain(S.tailGroups(r.tailColors)), [[8, 9, 10], [11, 12, 13], [14, 15, 16], [17, 18, 19]])
  assert.equal(S.backgroundColor(r, tokyo, shellFallbacks), "#000000")
  assert.equal(S.scheme(r, p, preset).kind, "families")
  assert.equal(S.scheme(r, p, preset).families.length, 4)
})

test("solid and rainbow color themes give their own scheme kinds", () => {
  const green = P.find("matrixGreen")
  const r = S.resolve({}, null, green)
  assert.deepEqual(plain(S.scheme(r, S.palette(r, tokyo, shellFallbacks), green)), { kind: "solid", color: "#00ff40", head: "#ffffff" })
  const rainbow = P.find("rainbow")
  const rr = S.resolve({}, null, rainbow)
  assert.equal(S.scheme(rr, S.palette(rr, tokyo, shellFallbacks), rainbow).kind, "rainbow")
})

test("every preset resolves to valid colors", () => {
  for (const o of P.options()) {
    const preset = P.find(o.value)
    if (!preset) continue
    const r = S.resolve({}, null, preset)
    assert.equal(plain(r.tailColors).flat().length, plain(preset.groups).flat().length, o.value)
    const p = S.palette(r, tokyo, shellFallbacks)
    for (const c of p.slice(8)) assert.match(c, /^#[0-9a-f]{6}$/)
  }
})

test("tile arguments follow the resolved palette", () => {
  const r = S.resolve({}, { head_color: "#ffffff", tail_colors: "#aa0000, #bb0000 | #00cc00" }, null)
  const p = S.palette(r, tokyo, shellFallbacks)
  assert.deepEqual(plain(S.tileArgs(r, p, "#1a1b26")), ["#1a1b26", "#aa0000 #bb0000|#00cc00", "#ffffff", "0.85", "3"])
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

test("a theme's matrix_* keys in colors.toml are its rain colors with Omarchy Theme", () => {
  const colors = { background: "#0b0b12", foreground: "#e0e0ff", accent: "#ff2bd6",
    matrix_head_color: "#ffffff", matrix_tail_colors: "#ff1f3d | #00ff4c" }
  const rain = S.themeRainDefaults(colors)
  assert.deepEqual(plain(rain), { head_color: "#ffffff", tail_colors: "#ff1f3d | #00ff4c" })
  assert.equal(S.themeRainDefaults({ accent: "#fff" }), null)
  // Theme default
  let r = S.resolve({}, rain, null)
  assert.deepEqual(plain(S.palette(r, colors, {})).slice(8), ["#ff1f3d", "#00ff4c"])
  assert.equal(S.palette(r, colors, {})[0], "#ffffff")
})
