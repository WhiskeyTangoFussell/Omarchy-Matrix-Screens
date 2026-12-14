import Quickshell
import Quickshell.Io
import QtQuick
import qs.Commons
import qs.Ui
import "colors.js" as Colors
import "presets.js" as Presets
import "settings.js" as Settings
import "rain.js" as Rain

// The bar panel's two collapsible sections: Customize Text & Display (the
// Windows and macOS screen savers' settings: font, size, characters,
// speed, density, trails, glyph changes, frame rate and effects) and Color
// Theme (the rain's colors: the active Omarchy theme's own, or one of the
// presets the Windows and macOS versions have). Every change is saved to
// the plugin's settings.json at once and applies to every theme; the
// panel's preview shows it straight away.
Column {
  id: root

  required property var rain
  // The panel's scrolling Flickable; the sliders hand wheel scrolls to it.
  property var scrollTarget: null
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family

  readonly property string bundledFont: "CaskaydiaCove Nerd Font Mono"
  property var monoFamilies: []

  // The two collapsible sections; both start collapsed.
  property bool textOpen: false
  property bool themeOpen: false
  readonly property bool anyOpen: textOpen || themeOpen
  // Keyboard cursor on a section header (set by the panel).
  property bool textCursor: false
  property bool themeCursor: false
  signal headerHovered(int which)

  readonly property var config: rain ? rain.config : Settings.resolve({}, null, null)
  readonly property color dim: Qt.darker(foreground, 1.4)
  readonly property color line: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.35)
  readonly property int swatch: 16

  spacing: Style.space(10)

  // Saves one setting; a value back at its default is removed, so a later
  // default applies.
  function set(key, value) {
    if (!rain) return
    rain.setSetting(key, value === Settings.DEFAULTS[key] ? undefined : value)
  }

  function setTheme(id) {
    if (!rain) return
    rain.setSetting("color_theme", id === Presets.OMARCHY ? undefined : id)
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
    title: "Customize Text & Display"
    expanded: root.textOpen
    hasCursor: root.textCursor
    onToggled: root.textOpen = !root.textOpen
    onHoveredHeader: root.headerHovered(0)
  }

  Column {
    id: textSection
    width: parent.width
    spacing: root.spacing
    visible: root.textOpen

    Caption { text: "The same settings as the Windows and macOS screen savers, for every theme" }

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
      onChanged: function (v) { root.set("font_family", v) }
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
      onChanged: function (v) { root.set("glyph_style", v) }
    }

    SettingSlider { label: "SPEED"; key: "speed"; minimum: 1; maximum: 10; step: 1; format: function (v) { return v.toFixed(0) } }
    SettingSlider { label: "SPEED VARIANCE"; key: "speed_spread"; minimum: 0; maximum: 300; step: 25; format: function (v) { return "+" + v.toFixed(0) + "%" } }
    SettingSlider { label: "DENSITY"; key: "density"; minimum: 1; maximum: 10; step: 0.5; format: function (v) { return v.toFixed(1) } }
    SettingSlider { label: "TRAIL LENGTH"; key: "trail_length"; minimum: 1; maximum: 10; step: 1; format: function (v) { return v.toFixed(0) } }
    SettingSlider { label: "LENGTH VARIANCE"; key: "length_variance"; minimum: 0; maximum: 100; step: 10; format: function (v) { return "±" + v.toFixed(0) + "%" } }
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
      onChanged: function (v) { root.set("frame_rate", Number(v)) }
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

  SectionHeader {
    title: "Color Theme"
    expanded: root.themeOpen
    hasCursor: root.themeCursor
    onToggled: root.themeOpen = !root.themeOpen
    onHoveredHeader: root.headerHovered(1)
  }

  Column {
    id: themeSection
    width: parent.width
    spacing: root.spacing
    visible: root.themeOpen

    Caption {
      text: root.config.colorTheme === Presets.OMARCHY
        ? "Colors follow the active Omarchy theme (" + (root.rain ? root.rain.themeName : "") + ")"
        : "The same colors on every Omarchy theme"
    }

    SearchableDropdown {
      id: themeDropdown
      width: parent.width
      showLabel: false
      value: root.config.colorTheme
      options: Presets.options()
      placeholderText: "Search color themes..."
      foreground: root.foreground
      fontFamily: root.fontFamily
      onChanged: function (v) { root.setTheme(v) }
    }

    // The theme's colors: the head, then every tail color.
    Label { text: "COLORS" }
    Flow {
      width: parent.width
      spacing: 3
      Repeater {
        model: {
          var p = root.rain ? root.rain.palette || [] : []
          var out = p.length > 0 ? [p[0]] : []
          return out.concat(p.slice(8))
        }
        Rectangle {
          required property string modelData
          width: root.swatch
          height: root.swatch
          radius: Style.cornerRadius > 0 ? 3 : 0
          color: modelData
          border.width: 1
          border.color: root.line
        }
      }
    }
  }

  readonly property bool dropdownOpen: fontDropdown.popupOpen || themeDropdown.popupOpen
    || glyphDropdown.popupOpen || rateDropdown.popupOpen
}
