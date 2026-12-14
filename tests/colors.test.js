// Run with: node --test tests/
const test = require("node:test")
const assert = require("node:assert/strict")
const fs = require("node:fs")
const path = require("node:path")
const vm = require("node:vm")

function loadLibrary(name) {
  const source = fs.readFileSync(path.join(__dirname, "..", name), "utf8")
  const context = { Math, Number, String, RegExp, JSON, parseInt }
  vm.createContext(context)
  vm.runInContext(source.replace(/^\.pragma library\s*/, ""), context)
  return context
}
const plain = v => JSON.parse(JSON.stringify(v))
const C = loadLibrary("colors.js")

test("typefaces: fc-list output becomes a clean, sorted family list", () => {
  const fc = "Liberation Mono\nCaskaydiaCove Nerd Font Mono,CaskaydiaCove NFM\nCaskaydiaCove Nerd Font Mono,CaskaydiaCove NFM,CaskaydiaCove NFM Light\nNoto Color Emoji\nomarchy\nadwaita Mono\n\n"
  assert.deepEqual(plain(C.monoFamilies(fc)), ["adwaita Mono", "CaskaydiaCove Nerd Font Mono", "Liberation Mono"])
})

test("slider values snap to their steps", () => {
  assert.equal(C.snap(0.49676513671875, 0.05), 0.5)
  assert.equal(C.snap(2.83, 0.5), 3)
  assert.equal(C.snap(11.96, 0.5), 12)
  assert.equal(C.snap(137, 25), 125)
})
