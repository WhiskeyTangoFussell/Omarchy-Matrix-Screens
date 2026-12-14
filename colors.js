.pragma library

// The bar panel's helpers: slider snapping and the font list. Pure JS so
// `node --test` covers it.

function clamp(x, lo, hi) { return Math.max(lo, Math.min(hi, x)) }

function copy(value) { return JSON.parse(JSON.stringify(value)) }

// A slider's raw drag position, snapped to its step (and tidied to 2 decimals).
function snap(value, step) {
  return Math.round(Math.round(Number(value) / step) * step * 100) / 100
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
