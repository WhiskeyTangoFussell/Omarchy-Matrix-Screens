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
const tokyo = {
  background: "#1a1b26", foreground: "#a9b1d6", accent: "#7aa2f7",
  green: "#9ece6a", bright_green: "#73daca", cyan: "#7dcfff", blue: "#7aa2f7",
  yellow: "#e0af68", magenta: "#bb9af7", red: "#f7768e"
}
const shellFallbacks = { foreground: "#ffffff", background: "#000000", accent: "#00ff00", urgent: "#ff0000" }

test("the version shown in the panel is manifest.json's", () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "manifest.json"), "utf8"))
  assert.equal(S.VERSION, manifest.version)
  assert.match(S.OMARCHY_TARGET, /^\d+\.\d+\.\d+$/)
})

test("defaults", () => {
  const r = S.resolve({}, null, null)
  assert.equal(r.colorTheme, "omarchy")
  assert.equal(r.fontFamily, "CaskaydiaCove Nerd Font Mono")
  assert.equal(r.fontSize, 16)
  assert.equal(r.glyphStyle, "alphanumeric")
  assert.equal(r.speed, 4)
  assert.equal(r.density, 4)
  assert.equal(r.variance, "medium")
  assert.equal(r.screensaver, false)
})

test("settings.json beats the defaults; anything else in it is ignored", () => {
  const r = S.resolve({ font_size: 20, glyph_style: "katakana", screensaver: true,
    trail_length: 9, mutation_rate: 1, glow: false, opacity: 0.2, fontSize: 12 }, null, null)
  assert.equal(r.fontSize, 20)
  assert.equal(r.glyphStyle, "katakana")
  assert.equal(r.screensaver, true)
  assert.equal(r.trailLength, 4)
  assert.equal(r.mutationRate, 5)
  assert.equal(r.glow, true)
  assert.equal(r.opacity, undefined)
})

test("values are typed, clamped and rounded to the panel's steps", () => {
  const r = S.resolve({ speed: "99", density: 0, font_size: 100, variance: "extreme" }, null, null)
  assert.equal(r.speed, 4)
  assert.equal(S.resolve({ speed: 2.4 }, null, null).speed, 2)
  assert.equal(r.density, 2)
  assert.equal(S.resolve({ density: 3.5 }, null, null).density, 4)
  assert.equal(r.fontSize, 20)
  assert.deepEqual([8, 13, 15, 17.5, 19, 24].map(v => S.resolve({ font_size: v }, null, null).fontSize), [12, 12, 14, 18, 18, 20])
  assert.equal(r.variance, "medium")
  assert.equal(S.resolve({ variance: "Low" }, null, null).variance, "low")
})

test("variance sets speed and length spread, trail length and glyph changes", () => {
  const v = level => {
    const r = S.resolve({ variance: level }, null, null)
    return [r.speedSpread, r.lengthVariance, r.trailLength, r.mutationRate]
  }
  assert.deepEqual(v("low"), [0, 0, 3, 3])
  assert.deepEqual(v("medium"), [300, 100, 4, 5])
  assert.deepEqual(v("high"), [600, 200, 5, 7])
})

test("the power source sets gliding, glow and frame rate", () => {
  const r = S.resolve({}, null, null)
  const plugged = S.withPower(r, false)
  const battery = S.withPower(r, true)
  assert.deepEqual([plugged.glidingMotion, plugged.glow, plugged.frameRate], [true, true, 60])
  assert.deepEqual([battery.glidingMotion, battery.glow, battery.frameRate], [false, false, 30])
  assert.equal(battery.speed, r.speed)
})

test("flat toml reader handles the value shapes a theme file uses", () => {
  const parsed = S.parseFlatToml(["# comment", "[section]", 'mode = "dark"', "n = 4", "x = true # trailing",
    'color = "#549e6a"', "opacity = 0.9"].join("\n"))
  assert.deepEqual(plain(parsed), { mode: "dark", n: 4, x: true, color: "#549e6a", opacity: 0.9 })
})

test("colors accept theme color names and hex literals, and fall back sanely", () => {
  assert.equal(S.palette(S.resolve({}, { color: "cyan" }, null), osakaJade, shellFallbacks)[1], "#2DD5B7")
  assert.equal(S.palette(S.resolve({}, { color: "#123456" }, null), osakaJade, shellFallbacks)[1], "#123456")
  assert.equal(S.palette(S.resolve({}, { color: "chartreuse" }, null), osakaJade, shellFallbacks)[1], "#549e6a")
  assert.equal(S.palette(S.resolve({}, { head_color: "#F7E8B2" }, null), osakaJade, shellFallbacks)[0], "#F7E8B2")
  // No colors.toml at all: use what the shell's Color singleton knows.
  const p = plain(S.palette(S.resolve({}, { tail_colors: "" }, null), {}, shellFallbacks))
  assert.deepEqual(p, ["#ffffff", "#00ff00"])
  assert.equal(S.ansi(osakaJade, "black", shellFallbacks), "#111c18")
})

test("Omarchy Theme: the theme's own colors (accent, green, cyan tails; foreground heads)", () => {
  const r = S.resolve({}, null, null)
  const p = plain(S.palette(r, tokyo, shellFallbacks))
  assert.equal(p[0], "#a9b1d6")
  assert.equal(p[1], "#7aa2f7")
  // accent | bright_green, green | bright_cyan (missing, falls back to cyan), cyan
  assert.deepEqual(p.slice(S.TAIL_SLOT), ["#7aa2f7", "#73daca", "#9ece6a", "#7dcfff", "#7dcfff"])
  assert.deepEqual(plain(S.scheme(r, p, null)), { kind: "families", head: "#a9b1d6",
    families: [["#7aa2f7"], ["#73daca", "#9ece6a"], ["#7dcfff", "#7dcfff"]] })
  assert.equal(S.backgroundColor(r, tokyo, shellFallbacks), "#1a1b26")
})

test("a color theme replaces every color, whatever the theme says", () => {
  const preset = P.find("thinkpad")
  const r = S.resolve({ tail_colors: "#020202", head_color: "#030303" }, { head_color: "#123456", tail_colors: "#010101" }, preset)
  assert.equal(r.colorTheme, "thinkpad")
  const p = plain(S.palette(r, tokyo, shellFallbacks))
  assert.equal(p[0], "#ffffff")
  assert.equal(p[1], "#ffa8b6")
  assert.deepEqual(p.slice(S.TAIL_SLOT), plain(preset.groups).flat())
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
    for (const c of S.palette(r, tokyo, shellFallbacks)) assert.match(c, /^#[0-9a-f]{6}$/)
  }
})

test("tile arguments follow the resolved palette", () => {
  const r = S.resolve({}, { head_color: "#ffffff", tail_colors: "#aa0000, #bb0000 | #00cc00" }, null)
  const p = S.palette(r, tokyo, shellFallbacks)
  assert.deepEqual(plain(S.tileArgs(r, p, "#1a1b26")), ["#1a1b26", "#aa0000 #bb0000|#00cc00", "#ffffff"])
  const single = S.resolve({}, { tail_colors: "", color: "green" }, null)
  assert.equal(S.tileArgs(single, S.palette(single, tokyo, shellFallbacks), "#000000")[1], "#9ece6a")
})

test("withSetting sets or removes one key without touching the original", () => {
  const a = { screensaver: true }
  const b = S.withSetting(a, "font_size", 18)
  assert.deepEqual(plain(a), { screensaver: true })
  assert.deepEqual(plain(b), { screensaver: true, font_size: 18 })
  assert.deepEqual(plain(S.withSetting(b, "screensaver", undefined)), { font_size: 18 })
})

test("a theme's matrix_* keys in colors.toml are its rain colors with Omarchy Theme", () => {
  const colors = { background: "#0b0b12", foreground: "#e0e0ff", accent: "#ff2bd6",
    matrix_head_color: "#ffffff", matrix_tail_colors: "#ff1f3d | #00ff4c" }
  const rain = S.themeRainDefaults(colors)
  assert.deepEqual(plain(rain), { head_color: "#ffffff", tail_colors: "#ff1f3d | #00ff4c" })
  assert.equal(S.themeRainDefaults({ accent: "#fff" }), null)
  const r = S.resolve({}, rain, null)
  const p = plain(S.palette(r, colors, {}))
  assert.deepEqual(p.slice(S.TAIL_SLOT), ["#ff1f3d", "#00ff4c"])
  assert.equal(p[0], "#ffffff")
})
