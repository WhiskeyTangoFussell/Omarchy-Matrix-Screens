.pragma library

// Whether windows cover each monitor's work area, from `hyprctl -j clients`
// and `hyprctl -j monitors`. Pure JS so `node --test` covers it.
//
// A grid of sample points over the work area (the monitor less the bar's
// reserved edges) is tested against the mapped windows of the monitor's
// active workspace and its open special workspace. Gaps between tiled
// windows hit a few samples, so a monitor counts as covered at THRESHOLD.

var GRID_COLUMNS = 64
var GRID_ROWS = 40
var THRESHOLD = 0.95

// Monitor name → true for each covered monitor (uncovered ones are left out).
function covered(clients, monitors) {
  var out = {}
  for (var i = 0; i < (monitors || []).length; i++) {
    var m = monitors[i]
    if (m && m.name && monitorCovered(clients || [], m)) out[m.name] = true
  }
  return out
}

function monitorCovered(clients, m) {
  var scale = m.scale > 0 ? m.scale : 1
  var rotated = (m.transform | 0) % 2 === 1
  var w = (rotated ? m.height : m.width) / scale
  var h = (rotated ? m.width : m.height) / scale
  // reserved: [left, top, right, bottom], in logical pixels.
  var r = m.reserved || [0, 0, 0, 0]
  var x0 = m.x + (r[0] || 0)
  var y0 = m.y + (r[1] || 0)
  var x1 = m.x + w - (r[2] || 0)
  var y1 = m.y + h - (r[3] || 0)
  if (!(x1 > x0 && y1 > y0)) return false

  var workspaces = []
  if (m.activeWorkspace && m.activeWorkspace.id !== undefined) workspaces.push(m.activeWorkspace.id)
  if (m.specialWorkspace && m.specialWorkspace.id) workspaces.push(m.specialWorkspace.id)

  var rects = []
  for (var i = 0; i < clients.length; i++) {
    var c = clients[i]
    if (!c || c.mapped === false || c.hidden || !c.workspace || workspaces.indexOf(c.workspace.id) === -1) continue
    if (!c.at || !c.size || !(c.size[0] > 0) || !(c.size[1] > 0)) continue
    rects.push([c.at[0], c.at[1], c.at[0] + c.size[0], c.at[1] + c.size[1]])
  }
  if (rects.length === 0) return false

  var hit = 0
  for (var row = 0; row < GRID_ROWS; row++) {
    var y = y0 + (row + 0.5) * (y1 - y0) / GRID_ROWS
    for (var col = 0; col < GRID_COLUMNS; col++) {
      var x = x0 + (col + 0.5) * (x1 - x0) / GRID_COLUMNS
      for (var k = 0; k < rects.length; k++) {
        var rc = rects[k]
        if (x >= rc[0] && x < rc[2] && y >= rc[1] && y < rc[3]) { hit++; break }
      }
    }
  }
  return hit >= THRESHOLD * GRID_COLUMNS * GRID_ROWS
}
