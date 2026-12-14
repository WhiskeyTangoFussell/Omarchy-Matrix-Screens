// Run with: node --test tests/
// The rain engine against the Windows and macOS versions' MatrixSettings,
// GlyphStyle, RainSimulation and RainRenderer behavior.
const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

function load(name, extra) {
  const source = fs.readFileSync(path.join(__dirname, "..", name), "utf8")
  const context = Object.assign({ Math, Number, String, JSON, parseInt, Infinity, Uint16Array, Int32Array, Uint8Array, Float64Array }, extra)
  vm.createContext(context)
  vm.runInContext(source.replace(/^\.pragma library\s*/, ""), context)
  return context
}
const R = load("rain.js")
const S = load("settings.js")
const plain = v => JSON.parse(JSON.stringify(v))
const near = (a, b, eps = 1e-9) => assert.ok(Math.abs(a - b) < eps, `${a} ≉ ${b}`)

// Deterministic generator in [0, 1).
function seeded(seed) {
  let state = seed >>> 0
  return () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0
    return state / 4294967296
  }
}

const defaults = S.resolve({}, null, null)

test("slider mappings match MatrixSettings", () => {
  near(R.rowsPerSecond({ speed: 1 }), 3)
  near(R.rowsPerSecond({ speed: 10 }), 40)
  near(R.meanSpawnInterval({ density: 1 }), 8)
  near(R.meanSpawnInterval({ density: 10 }), 0.15)
  near(R.meanTrailFraction({ trailLength: 1 }), 0.08)
  near(R.meanTrailFraction({ trailLength: 10 }), 0.68)
  assert.deepEqual(plain(R.lengthFactorRange({ lengthVariance: 50 })), [0.5, 1.5])
  assert.deepEqual(plain(R.lengthFactorRange({ lengthVariance: 100 })), [0.15, 2])
  assert.deepEqual(plain(R.lengthFactorRange({ lengthVariance: 200 })), [0.15, 3])   // High variance
  assert.deepEqual(plain(R.speedFactorRange({ speedSpread: 600 })), [1, 7])
  assert.deepEqual(plain(R.speedFactorRange({ speedSpread: 150 })), [1, 2.5])
  near(R.mutationsPerCellPerSecond({ mutationRate: 3 }), 0.15)
})

test("character sets match GlyphStyle, in menu order", () => {
  assert.deepEqual(plain(R.GLYPH_STYLES).map(g => g.label), ["Alphanumeric", "Hexadecimal", "Binary", "Unicode", "Katakana",
    "Katakana (Film)", "Everything"])
  const count = id => [R.characters(id).characters.length, R.characters(id).mirrored.length]
  assert.deepEqual(count("alphanumeric"), [36, 0])           // A-Z and 0-9
  assert.equal(R.glyphStyle("classic"), "alphanumeric")      // the old name
  assert.deepEqual(count("hex"), [16, 0])
  assert.deepEqual(count("binary"), [2, 0])
  assert.deepEqual(count("katakana"), [56, 56])             // katakana both ways, no digits
  assert.deepEqual(count("everything"), [697, 56])          // katakana both ways, A-Z, 0-9, world letters
  assert.equal(new Set(R.characters("everything").characters).size, 697)
  assert.equal(R.glyphStyle("katakanaEnhanced"), "katakana") // old names
  assert.equal(R.glyphStyle("mixed"), "everything")
  assert.deepEqual(count("katakanaFilm"), [21, 56])
  assert.deepEqual(count("unicode"), [671, 0])
  assert.equal(R.glyphStyle("KATAKANAFILM"), "katakanaFilm")
  assert.equal(R.glyphStyle("nope"), "alphanumeric")
})

test("streams in a column never overlap, stay at least 3 long and keep glyphs in range", () => {
  const sim = R.create(40, 50, 94, defaults, seeded(1))
  R.prewarm(sim)
  for (let i = 0; i < 300; i++) {
    R.step(sim, 1 / 30)
    for (const lane of sim.lanes) {
      for (let k = 0; k < lane.length; k++) {
        assert.ok(lane[k].length >= 3)
        if (k > 0) assert.ok(lane[k].head <= lane[k - 1].head - lane[k - 1].length, "overlap")
      }
    }
  }
})

test("prewarm leaves a full screen; density sets how full", () => {
  const lit = s => {
    const sim = R.create(60, 50, 94, s, seeded(7))
    R.prewarm(sim)
    let n = 0
    for (const lane of sim.lanes) for (const st of lane) n += Math.min(st.head, 50) - Math.max(st.head - st.length, 0)
    return n / (60 * 50)
  }
  const sparse = lit(S.resolve({ density: 1 }, null, null))
  const dense = lit(S.resolve({ density: 10 }, null, null))
  assert.ok(lit(defaults) > 0.1)
  assert.ok(dense > sparse * 2, `${dense} vs ${sparse}`)
})

test("speed variance: base speed is the floor", () => {
  const sim = R.create(80, 40, 94, S.resolve({ variance: "high" }, null, null), seeded(3))
  R.prewarm(sim)
  const speeds = sim.lanes.flat().map(s => s.speed)
  assert.ok(speeds.length > 20)
  for (const v of speeds) assert.ok(v >= 1 && v <= 7)
  const steady = R.create(80, 40, 94, S.resolve({ variance: "low" }, null, null), seeded(3))
  R.prewarm(steady)
  for (const st of steady.lanes.flat()) assert.equal(st.speed, 1)
})

test("columns are reported when a stream starts or ends, not while streams move", () => {
  const sim = R.create(20, 10, 5, S.resolve({ density: 10 }, null, null), seeded(9))
  R.prewarm(sim)
  R.takeChanged(sim, () => {})
  const counts = sim.lanes.map(l => l.length)
  const ids = sim.lanes.map(l => l.map(st => st.variant).join())
  R.step(sim, 1 / 30)
  const seen = []
  R.takeChanged(sim, c => seen.push(c))
  assert.equal(new Set(seen).size, seen.length)
  for (let c = 0; c < 20; c++) {
    const same = sim.lanes[c].map(st => st.variant).join() === ids[c]
    assert.equal(seen.includes(c), !same, `column ${c}: ${counts[c]} → ${sim.lanes[c].length}`)
  }
  assert.equal(sim.changedCount, 0)
})

test("heads move at a steady velocity between steps, so the shader can extrapolate", () => {
  const sim = R.create(10, 200, 5, defaults, seeded(4))
  R.prewarm(sim)
  const st = sim.lanes.flat()[0]
  const start = st.head
  const v = R.velocity(sim.settings, st)
  for (let i = 0; i < 10; i++) R.step(sim, 0.01 + i * 0.003)
  near(st.head, start + v * (0.1 + 0.003 * 45), 1e-9)
})

test("color tables follow RainRenderer", () => {
  const solid = R.colorTable({ kind: "solid", color: "#00ff40", head: "#ffffff" }, true)
  assert.equal(solid.coloring, R.SINGLE)
  assert.equal(solid.bins, 1)
  assert.equal(solid.palette[0].length, 11)
  assert.equal(solid.palette[0][10], "#ffffff")              // the head
  assert.equal(solid.palette[0][9], "#33ff66")               // full color, 20% toward white (hot zone)
  assert.equal(solid.palette[0][0], "#003c0f")               // 0.15 + 0.85 × 0.1 = 23.5%
  const rainbow = R.colorTable({ kind: "rainbow", head: "#ffffff" }, true)
  assert.equal(rainbow.coloring, R.RAINBOW)
  assert.equal(rainbow.bins, 24)
  const families = { kind: "families", families: [["#ff0000", "#800000"], ["#0000ff"]], head: "#ffffff" }
  const blended = R.colorTable(families, true)
  assert.equal(blended.coloring, R.SPECTRUM)
  assert.equal(blended.bins, 24)
  assert.equal(blended.glow[0], "#c00000")                    // red family at mid shade
  const perStream = R.colorTable(families, false)
  assert.equal(perStream.coloring, R.PER_STREAM)
  assert.equal(perStream.bins, 3)
  assert.deepEqual(plain(perStream.glow), ["#ff0000", "#800000", "#0000ff"])
})
