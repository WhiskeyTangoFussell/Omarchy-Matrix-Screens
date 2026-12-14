import Quickshell
import Quickshell.Io
import QtQuick
import qs.Commons
import qs.Ui
import "colors.js" as Colors
import "settings.js" as Settings
import "rain.js" as Rain
import "presets.js" as Presets

// The bar panel's settings: the color theme, font, characters, size,
// speed, density and variance. Every change is saved to the plugin's
// settings.json at once and applies to every Omarchy theme; the panel's
// preview shows it straight away.
Column {
  id: root

  required property var rain
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family

  readonly property string bundledFont: "CaskaydiaCove Nerd Font Mono"
  property var monoFamilies: []

  // Keyboard cursor on the Theme dropdown (set by the panel).
  property bool themeCursor: false
  signal themeHovered()

  function openTheme() { themeDropdown.open() }
  function closeTheme() { themeDropdown.close() }

  readonly property var config: rain ? rain.config : Settings.resolve({}, null, null)
  readonly property color dim: Qt.darker(foreground, 1.4)

  spacing: Style.space(10)

  // Saves one setting; a value back at its default is removed, so a later
  // default applies.
  function set(key, value) {
    if (!rain) return
    rain.setSetting(key, value === Settings.DEFAULTS[key] ? undefined : value)
  }

  // Bundled font, Omarchy's font, then every installed monospace family.
  readonly property var fontOptions: {
    var out = [
      { value: bundledFont, label: "Caskaydia Cove (bundled)" },
      { value: "", label: "Omarchy font" + (rain && rain.systemFontFamily ? " (" + rain.systemFontFamily + ")" : "") }
    ]
    for (var i = 0; i < monoFamilies.length; i++) {
      if (monoFamilies[i] !== bundledFont) out.push({ value: monoFamilies[i], label: monoFamilies[i] })
    }
    // A configured font that isn't installed still shows as selected.
    var font = config.fontFamily
    var known = font === "" || font === bundledFont || monoFamilies.indexOf(font) !== -1
    if (!known) out.push({ value: font, label: font + " (not installed)" })
    return out
  }

  Process {
    running: true
    command: ["fc-list", ":spacing=mono", "family"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.monoFamilies = Colors.monoFamilies(text)
    }
  }

  // A labeled row of choices along a line, e.g. 1 ── 2 ── 3 ── 4. The
  // chosen one has a box around it; clicking another chooses and saves it.
  component StepPicker: Column {
    id: sp
    property string label: ""
    property string key: ""
    // The setting's values, and what each is called on the line.
    property var values: []
    property var labels: []
    readonly property var current: root.config[Settings.camel(key)]
    width: parent ? parent.width : 0
    spacing: root.spacing
    Label { text: sp.label }
    Item {
      id: line
      width: parent.width
      // Just taller than the text, so the values sit as close to their label
      // as a dropdown's border does.
      height: Math.round(Style.font.body * 1.5)
      readonly property real padding: Style.space(8)
      readonly property int count: sp.labels.length

      // Where step i's box sits: the ends flush with the edges, the rest
      // spread evenly between them.
      function boxX(i, boxWidth) {
        if (count < 2) return 0
        var center = boxWidth / 2 + (width - boxWidth) * i / (count - 1)
        if (i === 0) return 0
        if (i === count - 1) return width - boxWidth
        return center - boxWidth / 2
      }

      // The line, in pieces between the values.
      Repeater {
        model: Math.max(0, line.count - 1)
        Rectangle {
          required property int index
          readonly property var from: steps.itemAt(index)
          readonly property var to: steps.itemAt(index + 1)
          visible: !!from && !!to
          x: from ? from.x + from.width + line.padding / 2 : 0
          width: to && from ? Math.max(0, to.x - line.padding / 2 - x) : 0
          height: 1
          y: Math.round(line.height / 2)
          color: root.line
        }
      }

      Repeater {
        id: steps
        model: sp.labels
        Rectangle {
          id: step
          required property string modelData
          required property int index
          readonly property bool chosen: sp.values[index] === sp.current
          width: stepText.implicitWidth + 2 * line.padding
          height: line.height
          x: line.boxX(index, width)
          radius: Style.cornerRadius > 0 ? 4 : 0
          color: stepMouse.containsMouse && !chosen ? Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.08) : "transparent"
          border.width: chosen ? 1 : 0
          border.color: root.foreground
          Text {
            id: stepText
            anchors.centerIn: parent
            text: step.modelData
            color: step.chosen ? root.foreground : root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.body
            font.bold: step.chosen
            textFormat: Text.PlainText
          }
          MouseArea {
            id: stepMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.set(sp.key, sp.values[step.index])
          }
        }
      }
    }
  }

  component Label: Text {
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    font.bold: true
    textFormat: Text.PlainText
  }

  Column {
    width: parent.width
    spacing: root.spacing

    // The rain's colors: Omarchy Theme (the active theme's own) or one of
    // the Windows and macOS screen savers' color themes.
    Label { text: "THEME" }
    Dropdown {
      id: themeDropdown
      width: parent.width
      showLabel: false
      value: root.config.colorTheme
      options: Presets.options()
      hasCursor: root.themeCursor
      foreground: root.foreground
      fontFamily: root.fontFamily
      onChanged: function (v) {
        if (root.rain) root.rain.setSetting("color_theme", v === Presets.OMARCHY ? undefined : v)
        value = Qt.binding(function () { return root.config.colorTheme })
      }
      onHovered: function (isHovered) { if (isHovered) root.themeHovered() }
    }

    Label { text: "FONT" }
    SearchableDropdown {
      id: fontDropdown
      width: parent.width
      showLabel: false
      value: root.config.fontFamily
      options: root.fontOptions
      placeholderText: "Search fonts..."
      foreground: root.foreground
      fontFamily: root.fontFamily
      // Picking sets `value` directly; rebind it (likewise below).
      onChanged: function (v) {
        root.set("font_family", v)
        value = Qt.binding(function () { return root.config.fontFamily })
      }
    }


    Label { text: "CHARACTERS" }
    Dropdown {
      id: glyphDropdown
      width: parent.width
      showLabel: false
      value: Rain.glyphStyle(root.config.glyphStyle)
      options: Rain.GLYPH_STYLES.map(function (g) { return { value: g.id, label: g.label } })
      foreground: root.foreground
      fontFamily: root.fontFamily
      onChanged: function (v) {
        root.set("glyph_style", v)
        value = Qt.binding(function () { return Rain.glyphStyle(root.config.glyphStyle) })
      }
    }

    StepPicker { label: "SIZE"; key: "font_size"; values: Settings.SIZE_LEVELS; labels: ["1", "2", "3", "4", "5"] }
    StepPicker { label: "SPEED"; key: "speed"; values: [1, 2, 3, 4]; labels: ["1", "2", "3", "4"] }
    StepPicker { label: "DENSITY"; key: "density"; values: Settings.DENSITY_LEVELS; labels: ["1", "2", "3", "4"] }
    // Speed and length variance, trail length and glyph changes together
    // (settings.js VARIANCES).
    StepPicker { label: "VARIANCE"; key: "variance"; values: Settings.VARIANCE_LEVELS; labels: ["Low", "Medium", "High"] }
  }

  readonly property bool dropdownOpen: themeDropdown.popupOpen || fontDropdown.popupOpen || glyphDropdown.popupOpen
}
