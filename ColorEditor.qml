import Quickshell
import Quickshell.Io
import QtQuick
import qs.Commons
import qs.Ui
import "colors.js" as Colors
import "settings.js" as Settings
import "rain.js" as Rain

// The bar panel's collapsible Appearance Settings section: font, size,
// characters, speed, variance, density, trails, glyph changes, frame rate
// and effects, from the Windows and macOS screen savers' settings. Every
// change is saved to the plugin's settings.json at once and applies to
// every theme; the panel's preview shows it straight away.
Column {
  id: root

  required property var rain
  // The panel's scrolling Flickable; the sliders hand wheel scrolls to it.
  property var scrollTarget: null
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family

  readonly property string bundledFont: "CaskaydiaCove Nerd Font Mono"
  property var monoFamilies: []

  // Starts collapsed.
  property bool textOpen: false
  // Keyboard cursor on the section header (set by the panel).
  property bool textCursor: false
  signal headerHovered()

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

  // A labeled slider for one setting. The label follows the knob while
  // dragging; the setting is saved when it's let go.
  component SettingSlider: Column {
    id: ss
    property string label: ""
    property string key: ""
    property real minimum: 0
    property real maximum: 1
    property real step: 1
    // Formats a value for the label.
    property var format: function (v) { return String(v) }
    readonly property real saved: Number(root.config[Settings.camel(key)])
    width: parent ? parent.width : 0
    spacing: root.spacing
    Label { text: ss.label + "  " + ss.format(slider.dragging ? Colors.snap(slider.liveValue, ss.step) : ss.saved) }
    NoWheelSlider {
      id: slider
      scrollTarget: root.scrollTarget
      width: parent.width
      minimum: ss.minimum
      maximum: ss.maximum
      step: ss.step
      integer: ss.step >= 1
      value: ss.saved
      trackColor: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.2)
      fillColor: root.foreground
      knobColor: root.foreground
      onReleased: function (v) { root.set(ss.key, Colors.snap(v, ss.step)) }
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
      height: Math.round(Style.font.body * 2.2)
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

  // A labeled on/off switch for one setting.
  component SettingSwitch: Item {
    id: sw
    property string label: ""
    property string key: ""
    readonly property bool on: !!root.config[Settings.camel(key)]
    width: parent ? parent.width : 0
    implicitHeight: Math.max(switchLabel.implicitHeight, toggle.implicitHeight)
    opacity: enabled ? 1 : 0.4
    Text {
      id: switchLabel
      anchors.left: parent.left
      anchors.right: toggle.left
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: sw.label
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
    }
    MouseArea {
      anchors.fill: parent
      cursorShape: sw.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: if (sw.enabled) root.set(sw.key, !sw.on)
    }
    ToggleSwitch {
      id: toggle
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      checked: sw.on
      interactive: sw.enabled
      foreground: root.foreground
      onToggled: root.set(sw.key, !sw.on)
    }
  }

  // A collapsible section header: a chevron and the title.
  component SectionHeader: CursorSurface {
    id: header
    property string title: ""
    property bool expanded: false
    signal toggled()
    signal hoveredHeader()
    width: root.width
    implicitHeight: headerText.implicitHeight + Style.spacing.lg
    foreground: root.foreground

    Text {
      id: headerText
      anchors.left: parent.left
      anchors.leftMargin: Style.space(6)
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: (header.expanded ? "\u{F0140}" : "\u{F0142}") + "  " + header.title
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: if (containsMouse) header.hoveredHeader()
      onClicked: header.toggled()
    }
  }

  component Label: Text {
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    font.bold: true
    textFormat: Text.PlainText
  }

  component Caption: Text {
    width: parent ? parent.width : 0
    wrapMode: Text.WordWrap
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
  }

  SectionHeader {
    title: "Appearance Settings"
    expanded: root.textOpen
    hasCursor: root.textCursor
    onToggled: root.textOpen = !root.textOpen
    onHoveredHeader: root.headerHovered()
  }

  Column {
    id: textSection
    width: parent.width
    spacing: root.spacing
    visible: root.textOpen

    Caption { text: "Used for every theme" }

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

    SettingSlider { label: "SIZE"; key: "font_size"; minimum: 8; maximum: 48; step: 1; format: function (v) { return v.toFixed(0) + " px" } }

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

    StepPicker { label: "SPEED"; key: "speed"; values: [1, 2, 3, 4]; labels: ["1", "2", "3", "4"] }
    // Speed and length variance together (settings.js VARIANCES).
    StepPicker { label: "VARIANCE"; key: "variance"; values: Settings.VARIANCE_LEVELS; labels: ["Low", "Medium", "High"] }
    SettingSlider { label: "DENSITY"; key: "density"; minimum: 1; maximum: 10; step: 0.5; format: function (v) { return v.toFixed(1) } }
    SettingSlider { label: "TRAIL LENGTH"; key: "trail_length"; minimum: 1; maximum: 10; step: 1; format: function (v) { return v.toFixed(0) } }
    SettingSlider { label: "GLYPH CHANGES"; key: "mutation_rate"; minimum: 0; maximum: 10; step: 1; format: function (v) { return v.toFixed(0) } }

    Label { text: "FRAME RATE" }
    Dropdown {
      id: rateDropdown
      width: parent.width
      showLabel: false
      value: String(root.config.frameRate)
      options: Rain.FRAME_RATES.map(function (r) { return { value: String(r), label: r + " fps" } })
      foreground: root.foreground
      fontFamily: root.fontFamily
      onChanged: function (v) {
        root.set("frame_rate", Number(v))
        value = Qt.binding(function () { return String(root.config.frameRate) })
      }
    }

    Label { text: "EFFECTS" }
    SettingSwitch { label: "Gliding Motion"; key: "gliding_motion" }
    SettingSwitch { label: "Bright White Heads"; key: "bright_heads" }
    SettingSwitch { label: "Fade Trails"; key: "fade_trails" }
    SettingSwitch { label: "Glow"; key: "glow" }
    SettingSwitch {
      label: "Blend Colors Along Streams"
      key: "blend_colors"
      // Blending only means something for multi-color themes.
      enabled: !!root.rain && root.rain.scheme.kind === "families"
    }
  }

  readonly property bool dropdownOpen: fontDropdown.popupOpen || glyphDropdown.popupOpen || rateDropdown.popupOpen
}
