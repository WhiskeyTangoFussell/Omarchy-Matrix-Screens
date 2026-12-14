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
// Theme (the rain's
// colors: the active Omarchy theme's own, or one of the presets the Windows
// and macOS versions have). Both edit a draft; the panel's preview shows it
// while a section is open, and each section's save icon writes it to the
// plugin's settings.json, for every theme.
Column {
  id: root

  required property var rain
  // The panel's scrolling Flickable; the sliders hand wheel scrolls to it.
  property var scrollTarget: null
  property color foreground: Color.foreground
  property string fontFamily: Style.font.family

  // Text and display: settings.json keys (Settings.DISPLAY_KEYS), shared
  // by every theme.
  property var draft: ({})
  property var savedDraft: ({})
  // The color theme: a presets.js id, "omarchy" for the theme's own colors.
  property string draftTheme: Presets.OMARCHY
  property string savedTheme: Presets.OMARCHY

  readonly property string bundledFont: "CaskaydiaCove Nerd Font Mono"
  property var monoFamilies: []

  readonly property bool dirty: textDirty || themeDirty

  // The two collapsible sections; both start collapsed.
  property bool textOpen: false
  property bool themeOpen: false
  readonly property bool anyOpen: textOpen || themeOpen
  // Keyboard cursor on a section header (set by the panel).
  property bool textCursor: false
  property bool themeCursor: false
  signal headerHovered(int which)
  // Which section has unsaved edits.
  readonly property bool textDirty: JSON.stringify(draft) !== JSON.stringify(savedDraft)
  readonly property bool themeDirty: draftTheme !== savedTheme
  // What the preview draws for the draft color theme: { palette, scheme,
  // background }.
  readonly property var previewColors: rain ? rain.previewFor(draftTheme)
    : ({ palette: [], scheme: { kind: "solid", color: "#00ff40", head: "#ffffff" }, background: "#000000" })
  // What the preview draws while customizing: the draft text and display
  // settings, resolved like the real ones.
  readonly property var previewDisplay: Settings.resolve(draft, null, null)
  readonly property string previewFont: previewDisplay.fontFamily.length > 0 ? previewDisplay.fontFamily
    : (rain ? rain.systemFontFamily : "monospace")
  readonly property color dim: Qt.darker(foreground, 1.4)
  readonly property color line: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.35)
  readonly property int swatch: 16
  readonly property color unsavedRed: "#ff3b30"

  spacing: Style.space(10)

  // Reload from what the rain draws now, unless there are unsaved edits.
  readonly property string sourceKey: rain ? JSON.stringify([rain.colorTheme, displayOf(rain.config)]) : ""
  onSourceKeyChanged: load()

  // A resolved config's text and display settings, as settings.json keys.
  function displayOf(c) {
    return {
      font_family: c.fontFamily, font_size: c.fontSize, glyph_style: c.glyphStyle, speed: c.speed,
      speed_spread: c.speedSpread, density: c.density, trail_length: c.trailLength,
      length_variance: c.lengthVariance, mutation_rate: c.mutationRate, frame_rate: c.frameRate,
      gliding_motion: c.glidingMotion, bright_heads: c.brightHeads, fade_trails: c.fadeTrails,
      glow: c.glow, blend_colors: c.blendColors
    }
  }

  function setDraft(key, value) {
    var d = Colors.copy(draft)
    d[key] = value
    draft = d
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
    var font = String(draft.font_family || "")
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

  // What the rain draws now becomes the saved state; the draft follows it,
  // except for a section with unsaved edits, which keeps them.
  function load() {
    if (!rain) return
    var d = displayOf(rain.config)
    if (!themeDirty) draftTheme = rain.colorTheme
    savedTheme = rain.colorTheme
    var keepText = textDirty
    savedDraft = d
    if (!keepText) draft = Colors.copy(d)
  }

  // ---- per section --------------------------------------------------------
  //
  // Both sections save to the plugin's settings.json and apply to every
  // theme.

  function saveText() {
    if (!rain || !textDirty) return
    var keys = Settings.DISPLAY_KEYS
    for (var i = 0; i < keys.length; i++) {
      var key = keys[i]
      if (JSON.stringify(draft[key]) === JSON.stringify(savedDraft[key])) continue
      // A value back at its default is removed, so a later default applies.
      rain.setSetting(key, draft[key] === Settings.DEFAULTS[key] ? undefined : draft[key])
    }
    savedDraft = Colors.copy(draft)
  }

  function undoText() { draft = Colors.copy(savedDraft) }

  // Back to the defaults: removed keys fall back to them.
  function resetText() {
    if (!rain) return
    var d = {}
    var keys = Settings.DISPLAY_KEYS
    for (var i = 0; i < keys.length; i++) d[keys[i]] = Settings.DEFAULTS[keys[i]]
    draft = d
    if (!hasCustomSettings) return
    for (var k = 0; k < keys.length; k++) rain.setSetting(keys[k], undefined)
    savedDraft = Colors.copy(d)
  }

  function saveTheme() {
    if (!rain || !themeDirty) return
    savedTheme = draftTheme
    rain.setSetting("color_theme", draftTheme === Presets.OMARCHY ? undefined : draftTheme)
  }

  function undoTheme() { draftTheme = savedTheme }

  // Back to the active Omarchy theme's own colors.
  function resetTheme() {
    if (!rain) return
    draftTheme = Presets.OMARCHY
    if (savedTheme === Presets.OMARCHY && !hasThemeSetting) return
    savedTheme = Presets.OMARCHY
    rain.setSetting("color_theme", undefined)
  }

  // ---- both sections (dropping unsaved edits when the panel closes) ---------

  function revert() {
    undoText()
    undoTheme()
  }

  readonly property bool hasThemeSetting: !!rain && !!rain.userSettings && rain.userSettings.color_theme !== undefined
  // Any text and display setting set in settings.json (in either key style).
  readonly property bool hasCustomSettings: {
    if (!rain || !rain.userSettings) return false
    var keys = Settings.DISPLAY_KEYS
    for (var i = 0; i < keys.length; i++) if (Settings.lookup(rain.userSettings, keys[i]) !== undefined) return true
    return false
  }

  // A labeled slider for one draft setting, its value shown in the label.
  component DraftSlider: Column {
    id: ds
    property string label: ""
    property string key: ""
    property string readout: ""
    property real minimum: 0
    property real maximum: 1
    property real step: 1
    width: parent ? parent.width : 0
    spacing: root.spacing
    Label { text: ds.label + "  " + ds.readout }
    NoWheelSlider {
      scrollTarget: root.scrollTarget
      width: parent.width
      minimum: ds.minimum
      maximum: ds.maximum
      step: ds.step
      integer: ds.step >= 1
      value: Number(root.previewDisplay[Settings.camel(ds.key)])
      trackColor: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.2)
      fillColor: root.foreground
      knobColor: root.foreground
      onMoved: function (v) { root.setDraft(ds.key, Colors.snap(v, ds.step)) }
    }
  }

  // A labeled on/off switch for one draft setting.
  component DraftSwitch: Item {
    id: dw
    property string label: ""
    property string key: ""
    readonly property bool on: !!root.previewDisplay[Settings.camel(key)]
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
      text: dw.label
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
    }
    MouseArea {
      anchors.fill: parent
      cursorShape: dw.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: if (dw.enabled) root.setDraft(dw.key, !dw.on)
    }
    ToggleSwitch {
      id: toggle
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      checked: dw.on
      interactive: dw.enabled
      foreground: root.foreground
      onToggled: root.setDraft(dw.key, !dw.on)
    }
  }

  // A collapsible section header: chevron and title on the left; save, undo
  // and reset icons for just that section on the right, bright red while
  // the section has unsaved edits, faded when they would do nothing.
  component SectionHeader: CursorSurface {
    id: header
    property string title: ""
    property bool expanded: false
    property bool unsaved: false
    property bool canReset: false
    property string resetTip: "Reset to defaults"
    signal toggled()
    signal hoveredHeader()
    signal saveClicked()
    signal undoClicked()
    signal resetClicked()
    width: root.width
    implicitHeight: Math.max(headerText.implicitHeight, icons.implicitHeight) + Style.spacing.lg
    foreground: root.foreground

    Text {
      id: headerText
      anchors.left: parent.left
      anchors.leftMargin: Style.space(6)
      anchors.right: icons.left
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: (header.expanded ? "\u{F0140}" : "\u{F0142}") + "  " + header.title
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.subtitle
      font.bold: true
    }

    // Below the icons, so clicking an icon doesn't fold the section.
    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: if (containsMouse) header.hoveredHeader()
      onClicked: header.toggled()
    }

    Row {
      id: icons
      anchors.right: parent.right
      anchors.rightMargin: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(10)

      HeaderIcon {
        glyph: "\u{F0193}"          // content-save
        tip: "Save " + header.title.toLowerCase()
        active: header.unsaved
        onClicked: header.saveClicked()
      }
      HeaderIcon {
        glyph: "\u{F054C}"          // undo
        tip: "Undo unsaved changes"
        active: header.unsaved
        onClicked: header.undoClicked()
      }
      HeaderIcon {
        glyph: "\u{F099B}"          // restore
        tip: header.resetTip
        active: header.unsaved || header.canReset
        alert: header.unsaved
        onClicked: header.resetClicked()
      }
    }
  }

  component HeaderIcon: Text {
    id: icon
    property string glyph: ""
    property string tip: ""
    property bool active: false
    // Red while there are unsaved edits (save and undo are only active then).
    property bool alert: active
    signal clicked()
    textFormat: Text.PlainText
    text: glyph
    color: alert ? root.unsavedRed : root.foreground
    opacity: active ? (iconMouse.containsMouse ? 1 : 0.9) : 0.3
    font.family: root.fontFamily
    font.pixelSize: Style.font.subtitle

    MouseArea {
      id: iconMouse
      anchors.fill: parent
      anchors.margins: -4
      hoverEnabled: true
      cursorShape: icon.active ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: if (icon.active) icon.clicked()
    }

    PanelToolTip {
      visible: iconMouse.containsMouse && icon.tip !== ""
      text: icon.tip
      fontFamily: root.fontFamily
    }
  }

  component Label: Text {
    color: root.dim
    font.family: root.fontFamily
    font.pixelSize: Style.font.caption
    font.bold: true
    textFormat: Text.PlainText
  }

  SectionHeader {
    title: "Customize Text & Display"
    expanded: root.textOpen
    hasCursor: root.textCursor
    unsaved: root.textDirty
    canReset: root.hasCustomSettings
    resetTip: "Reset text & display to the defaults"
    onToggled: root.textOpen = !root.textOpen
    onHoveredHeader: root.headerHovered(0)
    onSaveClicked: root.saveText()
    onUndoClicked: root.undoText()
    onResetClicked: root.resetText()
  }

  Column {
    id: textSection
    width: parent.width
    spacing: root.spacing
    visible: root.textOpen

    Text {
      width: parent.width
      wrapMode: Text.WordWrap
      text: "The same settings as the Windows and macOS screen savers, for every theme"
      color: root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }

    Label { text: "FONT" }
    SearchableDropdown {
      id: fontDropdown
      width: parent.width
      showLabel: false
      value: String(root.draft.font_family || "")
      options: root.fontOptions
      placeholderText: "Search fonts..."
      foreground: root.foreground
      fontFamily: root.fontFamily
      onChanged: function (v) { root.setDraft("font_family", v) }
    }

    DraftSlider { label: "SIZE"; key: "font_size"; minimum: 8; maximum: 48; step: 1; readout: root.previewDisplay.fontSize + " px" }

    Label { text: "CHARACTERS" }
    Dropdown {
      id: glyphDropdown
      width: parent.width
      showLabel: false
      value: root.previewDisplay.glyphStyle
      options: Rain.GLYPH_STYLES.map(function (g) { return { value: g.id, label: g.label } })
      foreground: root.foreground
      fontFamily: root.fontFamily
      onChanged: function (v) { root.setDraft("glyph_style", v) }
    }

    DraftSlider { label: "SPEED"; key: "speed"; minimum: 1; maximum: 10; step: 1; readout: root.previewDisplay.speed.toFixed(0) }
    DraftSlider { label: "SPEED VARIANCE"; key: "speed_spread"; minimum: 0; maximum: 300; step: 25; readout: "+" + root.previewDisplay.speedSpread.toFixed(0) + "%" }
    DraftSlider { label: "DENSITY"; key: "density"; minimum: 1; maximum: 10; step: 0.5; readout: root.previewDisplay.density.toFixed(1) }
    DraftSlider { label: "TRAIL LENGTH"; key: "trail_length"; minimum: 1; maximum: 10; step: 1; readout: root.previewDisplay.trailLength.toFixed(0) }
    DraftSlider { label: "LENGTH VARIANCE"; key: "length_variance"; minimum: 0; maximum: 100; step: 10; readout: "±" + root.previewDisplay.lengthVariance.toFixed(0) + "%" }
    DraftSlider { label: "GLYPH CHANGES"; key: "mutation_rate"; minimum: 0; maximum: 10; step: 1; readout: root.previewDisplay.mutationRate.toFixed(0) }

    Label { text: "FRAME RATE" }
    Dropdown {
      id: rateDropdown
      width: parent.width
      showLabel: false
      value: String(root.previewDisplay.frameRate)
      options: Rain.FRAME_RATES.map(function (r) { return { value: String(r), label: r + " fps" } })
      foreground: root.foreground
      fontFamily: root.fontFamily
      onChanged: function (v) { root.setDraft("frame_rate", Number(v)) }
    }

    Label { text: "EFFECTS" }
    DraftSwitch { label: "Gliding Motion"; key: "gliding_motion" }
    DraftSwitch { label: "Bright White Heads"; key: "bright_heads" }
    DraftSwitch { label: "Fade Trails"; key: "fade_trails" }
    DraftSwitch { label: "Glow"; key: "glow" }
    DraftSwitch {
      label: "Blend Colors Along Streams"
      key: "blend_colors"
      // Blending only means something for multi-color themes.
      enabled: root.previewColors.scheme.kind === "families"
    }
  }

  SectionHeader {
    title: "Color Theme"
    expanded: root.themeOpen
    hasCursor: root.themeCursor
    unsaved: root.themeDirty
    canReset: root.savedTheme !== Presets.OMARCHY
    resetTip: "Back to the Omarchy theme's own colors"
    onToggled: root.themeOpen = !root.themeOpen
    onHoveredHeader: root.headerHovered(1)
    onSaveClicked: root.saveTheme()
    onUndoClicked: root.undoTheme()
    onResetClicked: root.resetTheme()
  }

  Column {
    id: themeSection
    width: parent.width
    spacing: root.spacing
    visible: root.themeOpen

    Text {
      width: parent.width
      wrapMode: Text.WordWrap
      text: root.draftTheme === Presets.OMARCHY
        ? "Colors follow the active Omarchy theme (" + (root.rain ? root.rain.themeName : "") + ")"
        : "The same colors on every Omarchy theme"
      color: root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }

    SearchableDropdown {
      id: themeDropdown
      width: parent.width
      showLabel: false
      value: root.draftTheme
      options: Presets.options()
      placeholderText: "Search color themes..."
      foreground: root.foreground
      fontFamily: root.fontFamily
      onChanged: function (v) { root.draftTheme = v }
    }

    // The draft's colors: the head, then every tail color.
    Label { text: "COLORS" }
    Flow {
      width: parent.width
      spacing: 3
      Repeater {
        model: {
          var p = root.previewColors.palette || []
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

  Component.onCompleted: load()
}
