// Run with: node --test tests/
// When windows count as covering a monitor (the background rain pauses).
const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

const context = { Math, JSON }
vm.createContext(context)
vm.runInContext(fs.readFileSync(path.join(__dirname, "..", "coverage.js"), "utf8").replace(/^\.pragma library\s*/, ""), context)
const C = context
const plain = v => JSON.parse(JSON.stringify(v))

// A 2880x1800 panel at 1.6 (1800x1125 logical), a 30 px bar on top.
const monitor = (extra = {}) => Object.assign({ name: "eDP-1", x: 0, y: 0, width: 2880, height: 1800, scale: 1.6,
  transform: 0, reserved: [0, 30, 0, 0], activeWorkspace: { id: 1 }, specialWorkspace: { id: 0 } }, extra)
const win = (ws, x, y, w, h, extra = {}) => Object.assign({ workspace: { id: ws }, at: [x, y], size: [w, h], mapped: true, hidden: false }, extra)

test("one tiled window with gaps covers the screen", () => {
  assert.deepEqual(plain(C.covered([win(1, 12, 42, 1776, 1071)], [monitor()])), { "eDP-1": true })
})

test("two tiled windows side by side cover it; a gap between them doesn't matter", () => {
  const clients = [win(1, 12, 42, 883, 1071), win(1, 905, 42, 883, 1071)]
  assert.deepEqual(plain(C.covered(clients, [monitor()])), { "eDP-1": true })
})

test("an empty workspace, a small floating window or a window elsewhere doesn't", () => {
  assert.deepEqual(plain(C.covered([], [monitor()])), {})
  assert.deepEqual(plain(C.covered([win(1, 400, 300, 800, 500)], [monitor()])), {})
  assert.deepEqual(plain(C.covered([win(2, 12, 42, 1776, 1071)], [monitor()])), {})
  assert.deepEqual(plain(C.covered([win(1, 12, 42, 1776, 1071, { hidden: true })], [monitor()])), {})
})

test("half the screen isn't covered", () => {
  assert.deepEqual(plain(C.covered([win(1, 12, 42, 883, 1071)], [monitor()])), {})
})

test("an open special workspace counts", () => {
  const m = monitor({ activeWorkspace: { id: 2 }, specialWorkspace: { id: -98 } })
  assert.deepEqual(plain(C.covered([win(-98, 12, 42, 1776, 1071)], [m])), { "eDP-1": true })
})

test("each monitor on its own, at its own position and rotation", () => {
  const right = monitor({ name: "DP-1", x: 1800, width: 1920, height: 1080, scale: 1, reserved: [0, 0, 0, 0], activeWorkspace: { id: 5 } })
  const clients = [win(5, 1810, 10, 1900, 1060)]
  assert.deepEqual(plain(C.covered(clients, [monitor(), right])), { "DP-1": true })
  const portrait = monitor({ name: "DP-2", transform: 1, width: 1920, height: 1080, scale: 1, reserved: [0, 0, 0, 0] })
  assert.deepEqual(plain(C.covered([win(1, 0, 0, 1080, 1920)], [portrait])), { "DP-2": true })
})
