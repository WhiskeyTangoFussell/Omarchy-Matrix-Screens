.pragma library

// The bar panel's helpers: slider snapping, speed conversions and the
// typeface list. Pure JS so `node --test` covers it.

function clamp(x, lo, hi) { return Math.max(lo, Math.min(hi, x)) }

function copy(value) { return JSON.parse(JSON.stringify(value)) }

// A slider's raw drag position, snapped to its step (and tidied to 2 decimals).
function snap(value, step) {
  return Math.round(Math.round(Number(value) / step) * step * 100) / 100
}

// ---- speed and typeface ------------------------------------------------------

// The rain steps every update_delay * 10 ms; the slider shows steps per
// second instead, so faster is to the right.
var MIN_RATE = 3.5
var MAX_RATE = 50

function rateFromDelay(delay) {
  var d = Number(delay)
  if (!(d > 0)) return MAX_RATE
  return clamp(100 / d, MIN_RATE, MAX_RATE)
}

function delayFromRate(rate) {
  return Math.round(100 / clamp(Number(rate) || MIN_RATE, MIN_RATE, MAX_RATE) * 1000) / 1000
}

// Font families from `fc-list :spacing=mono family`: the first name on each
// line, without duplicates, icon and emoji fonts, sorted.
function monoFamilies(fcText) {
  var seen = {}
  var out = []
  var lines = String(fcText || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var name = lines[i].split(",")[0].trim()
    if (!name || seen[name]) continue
    if (/emoji|signwriting/i.test(name) || name === "omarchy") continue
    seen[name] = true
    out.push(name)
  }
  out.sort(function (a, b) { return a.toLowerCase() < b.toLowerCase() ? -1 : a.toLowerCase() > b.toLowerCase() ? 1 : 0 })
  return out
}
