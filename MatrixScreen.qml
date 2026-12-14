import Quickshell
import QtQuick
import "rain.js" as Rain

// The rain of the Windows and macOS Matrix screen savers, rendered on the GPU.
//
//   rain.js        — the simulation: a COLUMNS x ROWS grid of glyphs and the
//                    streams falling through each column, advanced by real
//                    time every frame.
//   cellCanvas     — one small square per cell: R, G = glyph index. Only
//                    cells that got a new glyph are repainted.
//   streamCanvas   — per column, two squares per stream: its head position,
//                    length and random variant. Rewritten every frame; it is
//                    tiny (columns x 2 x streams per column).
//   paletteCanvas  — the color table (rain.js colorTable): a row per color
//                    bin, a square per brightness level, then the glow color.
//   atlasCanvas    — every glyph of the character set drawn once, white,
//                    mirrored copies flipped.
//   effect         — a fragment shader that works out each pixel's cell,
//                    which stream lights it and how brightly, its color bin,
//                    and the head glow, then samples the atlas.
//
// A Canvas allocates its image at item size x the window's device pixel
// ratio and antialiases fills, so a square's edges smear into its neighbours
// on a scaled monitor. Each square is therefore stateCellSize logical pixels,
// and the shader reads the texel at each square's center, which no edge
// touches. Nothing depends on knowing the ratio, which some surfaces (the
// session lock) don't report.
//
// Nothing here depends on the Omarchy shell; RainView.qml binds it to the
// plugin's settings.
Item {
  id: root

  // Resolved text and display settings (Settings.resolve() output, or any
  // object with the same camelCase fields).
  property var display: ({})
  // What to color with: Settings.scheme() output.
  property var scheme: ({ kind: "solid", color: "#00ff40", head: "#ffffff" })
  property int frameRate: 30

  // Bump to restart the rain from outside (IPC).
  property int wakeSerial: 0
  property bool running: true
  property real rainOpacity: 1.0
  property bool profile: false

  // Typography: "" = fallbackFontFamily (Omarchy's font, drawn regular);
  // any named family is drawn bold, like the other versions' default face.
  property string fontFamily: "monospace"
  property int fontPixelSize: 16
  property bool boldFont: true

  readonly property string glyphStyle: Rain.glyphStyle(display.glyphStyle)
  readonly property var colorTable: Rain.colorTable(scheme, display.blendColors !== false)

  // Side of each square in the state canvases, in logical pixels.
  readonly property int stateCellSize: 2
  // Streams per column the shader can see.
  readonly property int streamSlots: 16

  // ------------------------------------------------------------ glyphs

  FontMetrics {
    id: metrics
    font.family: root.fontFamily
    font.pixelSize: root.fontPixelSize
    font.bold: root.boldFont
  }

  // The glyphs this style draws in this font: { glyphs: [{ ch, mirrored }],
  // advance }. Glyphs much wider than the font's '0' (from a fallback font)
  // would widen every column, so they're left out, as in the other versions.
  readonly property var glyphTable: {
    var applied = metrics.font
    var zero = metrics.advanceWidth("0")
    var limit = (zero > 0 ? zero : fontPixelSize * 0.6) * 1.25
    var set = Rain.characters(glyphStyle)
    var out = []
    var widest = 0
    function add(ch, mirrored) {
      var advance = metrics.advanceWidth(ch)
      if (!(advance > 0) || advance > limit) return
      out.push({ ch: ch, mirrored: mirrored, advance: advance })
      if (advance > widest) widest = advance
    }
    for (var i = 0; i < set.characters.length; i++) add(set.characters[i], false)
    for (var k = 0; k < set.mirrored.length; k++) add(set.mirrored[k], true)
    if (out.length === 0) {
      out.push({ ch: "0", mirrored: false, advance: limit / 1.25 })
      widest = limit / 1.25
    }
    return { glyphs: out, advance: widest }
  }

  readonly property int cellWidth: Math.max(1, Math.ceil(glyphTable.advance * Rain.COLUMN_PITCH))
  readonly property int cellHeight: Math.max(1, Math.ceil(metrics.ascent + metrics.descent))
  readonly property real glyphBaseline: cellHeight - metrics.descent

  // Only whole cells fit, so no glyph is ever clipped at an edge; the
  // leftover space is split evenly as margins.
  readonly property int cols: Math.max(1, Math.floor(width / cellWidth))
  readonly property int rows: Math.max(1, Math.floor(height / cellHeight))
  readonly property int originX: Math.floor((width - cols * cellWidth) / 2)
  readonly property int originY: Math.floor((height - rows * cellHeight) / 2)

  readonly property int glyphCount: glyphTable.glyphs.length
  readonly property int atlasColumns: Math.max(1, Math.min(glyphCount, Math.ceil(Math.sqrt(glyphCount * cellHeight / cellWidth))))
  readonly property int atlasRows: Math.max(1, Math.ceil(glyphCount / atlasColumns))

  readonly property Profiler profiler: Profiler {
    enabled: root.profile
    grid: root.cols + "x" + root.rows + " cells " + root.cellWidth + "x" + root.cellHeight
  }

  // ---------------------------------------------------------------- engine

  property var sim: null
  property bool fullRepaint: true
  property real lastStep: 0
  property real time: 0

  function rebuild() {
    if (width <= 0 || height <= 0) return
    var s = root.display
    var next = Rain.create(cols, rows, glyphCount, s)
    Rain.prewarm(next)
    // Everything is painted afresh below.
    Rain.takeDirty(next, function () {})
    sim = next
    time = next.time
    lastStep = Date.now()
    fullRepaint = true
    cellCanvas.requestPaint()
    streamCanvas.requestPaint()
  }

  function step() {
    if (!sim) return
    var now = Date.now()
    // Motion follows real time; a long gap (hidden, suspended) doesn't jump.
    var dt = Math.min(Math.max((now - lastStep) / 1000, 0), 0.25)
    lastStep = now
    var t0 = profiler.now()
    sim.settings = root.display
    Rain.step(sim, dt)
    time = sim.time
    profiler.tick(t0, profiler.now(), profiler.now())
    cellCanvas.requestPaint()
    streamCanvas.requestPaint()
  }

  // Two hex digits per byte, for fillStyle strings.
  readonly property var hexBytes: {
    var out = []
    for (var i = 0; i < 256; i++) out.push((i < 16 ? "0" : "") + i.toString(16))
    return out
  }

  function paintCells(ctx) {
    if (!sim || sim.columns !== cols || sim.rows !== rows) return
    var t0 = profiler.now()
    var s = stateCellSize
    var h = hexBytes
    var cells = sim.cells
    var columns = sim.columns
    var painted = 0
    function paint(index) {
      var glyph = cells[index]
      var c = index % columns
      ctx.fillStyle = "#" + h[glyph & 255] + h[glyph >> 8] + "00"
      ctx.fillRect(c * s, (index - c) / columns * s, s, s)
      painted++
    }
    if (fullRepaint) {
      fullRepaint = false
      Rain.takeDirty(sim, function () {})
      for (var i = 0; i < cells.length; i++) paint(i)
    } else {
      Rain.takeDirty(sim, paint)
    }
    profiler.paint(t0, painted)
  }

  // Per stream: square A = head * 64 + 128 (16 bits, so a gliding head's
  // fraction survives; stepped mode sends the lit row), length low byte;
  // square B = length high byte, variant low byte, then bit 0 the variant's
  // ninth bit and bit 1 "a stream is here". The first empty slot ends a
  // column's list.
  function paintStreams(ctx) {
    if (!sim || sim.columns !== cols) return
    var s = stateCellSize
    var h = hexBytes
    var gliding = root.display.glidingMotion !== false
    var slots = streamSlots
    for (var c = 0; c < sim.columns; c++) {
      var lane = sim.lanes[c]
      var n = Math.min(lane.length, slots)
      for (var k = 0; k < n; k++) {
        var st = lane[k]
        var head = Math.max(0, Math.min(65535, Math.round(((gliding ? st.head : st.litHead) + 2) * 64)))
        var length = Math.min(st.length, 65535)
        ctx.fillStyle = "#" + h[head >> 8] + h[head & 255] + h[length & 255]
        ctx.fillRect(c * s, 2 * k * s, s, s)
        ctx.fillStyle = "#" + h[length >> 8] + h[st.variant & 255] + h[2 | ((st.variant >> 8) & 1)]
        ctx.fillRect(c * s, (2 * k + 1) * s, s, s)
      }
      if (n < slots) {
        ctx.fillStyle = "#000000"
        ctx.fillRect(c * s, (2 * n + 1) * s, s, s)
      }
    }
  }

  function paintPalette(ctx) {
    var table = colorTable
    var s = stateCellSize
    ctx.fillStyle = "#000000"
    ctx.fillRect(0, 0, paletteCanvas.width, paletteCanvas.height)
    for (var b = 0; b < table.bins; b++) {
      for (var level = 0; level <= Rain.LEVELS; level++) {
        ctx.fillStyle = table.palette[b][level]
        ctx.fillRect(level * s, b * s, s, s)
      }
      ctx.fillStyle = table.glow[b]
      ctx.fillRect((Rain.LEVELS + 1) * s, b * s, s, s)
    }
  }

  function paintAtlas(ctx) {
    var glyphs = glyphTable.glyphs
    ctx.clearRect(0, 0, atlasCanvas.width, atlasCanvas.height)
    ctx.fillStyle = "#ffffff"
    ctx.textAlign = "left"
    ctx.textBaseline = "alphabetic"
    ctx.font = (boldFont ? "bold " : "") + fontPixelSize + "px \"" + fontFamily + "\""
    for (var i = 0; i < glyphs.length; i++) {
      var g = glyphs[i]
      var x = (i % atlasColumns) * cellWidth
      var y = Math.floor(i / atlasColumns) * cellHeight
      // Clip to the cell so a wide glyph can never bleed into a neighbour's
      // tile; center it horizontally, so a mirrored copy stays centered.
      ctx.save()
      ctx.beginPath()
      ctx.rect(x, y, cellWidth, cellHeight)
      ctx.clip()
      if (g.mirrored) {
        ctx.translate(x + cellWidth, y)
        ctx.scale(-1, 1)
        ctx.fillText(g.ch, (cellWidth - g.advance) / 2, glyphBaseline)
      } else {
        ctx.fillText(g.ch, x + (cellWidth - g.advance) / 2, y + glyphBaseline)
      }
      ctx.restore()
    }
  }

  onColsChanged: rebuildTimer.restart()
  onRowsChanged: rebuildTimer.restart()
  onGlyphCountChanged: rebuildTimer.restart()
  onGlyphTableChanged: atlasCanvas.requestPaint()
  onWakeSerialChanged: rebuildTimer.restart()
  onCellWidthChanged: atlasCanvas.requestPaint()
  onCellHeightChanged: atlasCanvas.requestPaint()
  onFontFamilyChanged: atlasCanvas.requestPaint()
  onFontPixelSizeChanged: atlasCanvas.requestPaint()
  onColorTableChanged: paletteCanvas.requestPaint()
  Component.onCompleted: rebuildTimer.restart()

  Timer {
    id: rebuildTimer
    interval: 30
    repeat: false
    onTriggered: root.rebuild()
  }

  Timer {
    id: clock
    interval: Math.max(1, Math.round(1000 / Math.max(1, root.frameRate)))
    repeat: true
    running: root.running && root.visible && root.sim !== null
    onRunningChanged: if (running) root.lastStep = Date.now()
    onTriggered: root.step()
  }

  // ------------------------------------------------------------- textures
  //
  // The canvases are hidden; the shader samples them directly as texture
  // providers, so there is no intermediate offscreen pass.

  Canvas {
    id: cellCanvas
    width: root.cols * root.stateCellSize
    height: root.rows * root.stateCellSize
    visible: false
    renderStrategy: Canvas.Immediate
    renderTarget: Canvas.Image
    smooth: false
    onPaint: root.paintCells(getContext("2d"))
    onWidthChanged: root.fullRepaint = true
    onHeightChanged: root.fullRepaint = true
  }

  Canvas {
    id: streamCanvas
    width: root.cols * root.stateCellSize
    height: 2 * root.streamSlots * root.stateCellSize
    visible: false
    renderStrategy: Canvas.Immediate
    renderTarget: Canvas.Image
    smooth: false
    onPaint: root.paintStreams(getContext("2d"))
  }

  Canvas {
    id: paletteCanvas
    width: (Rain.LEVELS + 2) * root.stateCellSize
    height: Math.max(1, root.colorTable.bins) * root.stateCellSize
    visible: false
    renderStrategy: Canvas.Immediate
    renderTarget: Canvas.Image
    smooth: false
    onPaint: root.paintPalette(getContext("2d"))
    onAvailableChanged: if (available) requestPaint()
    onHeightChanged: requestPaint()
  }

  Canvas {
    id: atlasCanvas
    width: root.atlasColumns * root.cellWidth
    height: root.atlasRows * root.cellHeight
    visible: false
    renderStrategy: Canvas.Immediate
    renderTarget: Canvas.Image
    onPaint: root.paintAtlas(getContext("2d"))
    onAvailableChanged: if (available) requestPaint()
  }

  // --------------------------------------------------------------- screen

  ShaderEffect {
    id: effect
    anchors.fill: parent
    visible: root.sim !== null
    opacity: root.rainOpacity
    blending: true

    property vector2d itemSize: Qt.vector2d(width, height)
    property vector2d gridOrigin: Qt.vector2d(root.originX, root.originY)
    property vector2d cellSize: Qt.vector2d(root.cellWidth, root.cellHeight)
    property vector2d gridSize: Qt.vector2d(root.cols, root.rows)
    property vector2d atlasSize: Qt.vector2d(atlasCanvas.width, atlasCanvas.height)
    property real atlasColumns: root.atlasColumns
    property real streamSlots: root.streamSlots
    property real bins: root.colorTable.bins
    property real coloring: root.colorTable.coloring
    property real time: root.time
    // gliding, bright heads, fade trails, glow
    property vector4d flags: Qt.vector4d(root.display.glidingMotion !== false ? 1 : 0, root.display.brightHeads !== false ? 1 : 0,
      root.display.fadeTrails !== false ? 1 : 0, root.display.glow !== false ? 1 : 0)
    property var cellTex: cellCanvas
    property var streamTex: streamCanvas
    property var paletteTex: paletteCanvas
    property var atlasTex: atlasCanvas

    fragmentShader: Qt.resolvedUrl("shaders/matrix.frag.qsb")
  }
}
