// Run with: node --test tests/
// The color themes match matrix-screensaver-win and -macos (Palette.cs, Palette.swift).
const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

const source = fs.readFileSync(path.join(__dirname, "..", "presets.js"), "utf8")
const P = { Math, Number, String }
vm.createContext(P)
vm.runInContext(source.replace(/^\.pragma library\s*/, ""), P)
const plain = v => JSON.parse(JSON.stringify(v))

test("menu order: Omarchy Theme, then the 22 palettes in the other versions' order", () => {
  assert.deepEqual(plain(P.options()).map(o => o.value), ["omarchy",
    "tokyoNight", "rainbowSpectrum", "rainbowVivid", "thinkpad", "midnight", "blackout",
    "matrixGreen", "emerald", "lime", "mint", "cyan", "iceBlue", "azure", "violet",
    "magenta", "pink", "red", "orange", "amber", "gold", "white", "rainbow"])
  assert.equal(P.options()[0].label, "Omarchy Theme")
  assert.equal(P.label("tokyoNight"), "Tokyo Night (Neon)")
  assert.equal(P.label("rainbowSpectrum"), "Rainbow Spectrum (Pastel)")
})

test("persisted values: case-insensitive, unknown means Omarchy Theme", () => {
  assert.equal(P.normalize("TOKYONIGHT"), "tokyoNight")
  assert.equal(P.normalize("nope"), "omarchy")
  assert.equal(P.normalize(undefined), "omarchy")
  assert.equal(P.find("omarchy"), null)
})

test("hardcoded colors match the other versions", () => {
  assert.deepEqual(plain(P.find("tokyoNight").groups[0]), ["#ff9ed8", "#ff4fae", "#c2187a"])
  assert.deepEqual(plain(P.find("thinkpad").groups[3]), ["#ffffff", "#f0f0f0", "#dcdcdc"])
  assert.equal(P.find("midnight").head, "#4a4a5e")
  assert.equal(P.find("blackout").head, "#404040")
  assert.equal(P.find("tokyoNight").head, "#ffffff")
  assert.equal(P.find("tokyoNight").background, "#000000")
  assert.equal(P.find("tokyoNight").kind, "families")
  assert.equal(P.find("gold").kind, "solid")
  // Solid colors: Rgb(0.00, 1.00, 0.25) and friends, rounded to bytes.
  assert.deepEqual(plain(P.find("matrixGreen").groups), [["#00ff40"]])
  assert.deepEqual(plain(P.find("white").groups), [["#ebebeb"]])
  assert.deepEqual(plain(P.find("amber").groups), [["#ffb800"]])
})

test("rainbow spectrums: 8 hues × light/medium/dark, pastel and vivid", () => {
  const pastel = plain(P.find("rainbowSpectrum").groups)
  const vivid = plain(P.find("rainbowVivid").groups)
  assert.equal(pastel.length, 8)
  assert.equal(vivid.length, 8)
  // Red: mixed with white by 0.6 / 0.4, then by 0.25 scaled by 0.75.
  assert.deepEqual(pastel[0], ["#ff9999", "#ff6666", "#bf3030"])
  // Red: tint 0.2, pure, scaled 0.7.
  assert.deepEqual(vivid[0], ["#ff3333", "#ff0000", "#b30000"])
  // 120°: pure green.
  assert.equal(vivid[3][1], "#00ff00")
})

test("rainbow: 24 hue bins swept by column", () => {
  const r = P.find("rainbow")
  assert.equal(r.kind, "rainbow")
  assert.equal(r.groups.length, 24)
  assert.deepEqual(plain(r.groups[0]), ["#ff0000"])
  assert.deepEqual(plain(r.groups[8]), ["#00ff00"])
  assert.deepEqual(plain(r.groups[16]), ["#0000ff"])
})
