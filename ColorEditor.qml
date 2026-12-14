import Quickshell
import Quickshell.Io
import QtQuick
import qs.Commons
import qs.Ui
import "colors.js" as Colors
import "presets.js" as Presets

// The bar panel's two collapsible sections: Customize Text & Display
// (typeface, size, fade, hue shift, speed) and Color Theme (the rain's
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

  // Tail fade and hue shift (shown with text and display).
  property var draft: ({ fade: 0, shift: 0 })
  property var savedDraft: draft
  // The color theme: a presets.js id, "omarchy" for the theme's own colors.
  property string draftTheme: Presets.OMARCHY
  property string savedTheme: Presets.OMARCHY

  // Speed and typeface: shared by every theme, saved in the plugin's
  // settings.json. update_delay is ms per step / 10; "" = Omarchy's font.
  property real draftDelay: 9.375
  property real savedDelay: 9.375
  property string draftFont: ""
  property string savedFont: ""
  // Glyph size in px; 0 = Omarchy's base size.
  property int draftSize: 0
  property int savedSize: 0
  readonly property int minSize: 8
  readonly property int maxSize: 32
  readonly property int previewSize: draftSize > 0 ? draftSize : (rain ? rain.systemFontPixelSize : 14)
  readonly property string bundledFont: "CaskaydiaCove Nerd Font Mono"
  property var monoFamilies: []

  readonly property bool settingsDirty: draftDelay !== savedDelay || draftFont !== savedFont || draftSize !== savedSize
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
  readonly property bool textDirty: settingsDirty || draft.fade !== savedDraft.fade || draft.shift !== savedDraft.shift
  readonly property bool themeDirty: draftTheme !== savedTheme
  // What the preview draws for the draft color theme: { palette,
  // tailGroups, background, columnHue }.
  readonly property var previewColors: rain ? rain.previewFor(draftTheme)
    : ({ palette: [], tailGroups: [], background: "#000000", columnHue: false })
  // What the preview draws while customizing.
  readonly property string previewFont: draftFont.length > 0 ? draftFont : (rain ? rain.systemFontFamily : "monospace")
  readonly property color dim: Qt.darker(foreground, 1.4)
  readonly property color line: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.35)
  readonly property int swatch: 16
  readonly property color unsavedRed: "#ff3b30"

  spacing: Style.space(10)

  // Reload from what the rain draws now, unless there are unsaved edits.
  readonly property string sourceKey: rain
    ? JSON.stringify([rain.colorTheme, rain.config.tailFade, rain.config.tailHueShift])
    : ""
  onSourceKeyChanged: load()

  readonly property string settingsKey: rain ? JSON.stringify([rain.config.updateDelay, rain.config.fontFamily, rain.config.fontSize]) : ""
  onSettingsKeyChanged: if (!settingsDirty) loadSettings()

  function loadSettings() {
    if (!rain) return
    savedDelay = Number(rain.config.updateDelay)
    draftDelay = savedDelay
    savedFont = String(rain.config.fontFamily || "")
    draftFont = savedFont
    savedSize = Number(rain.config.fontSize) || 0
    draftSize = savedSize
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
    var known = draftFont === "" || draftFont === bundledFont || monoFamilies.indexOf(draftFont) !== -1
    if (!known) out.push({ value: draftFont, label: draftFont + " (not installed)" })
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
    var d = { fade: Number(rain.config.tailFade) || 0, shift: Number(rain.config.tailHueShift) || 0 }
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
    savedDelay = draftDelay
    savedFont = draftFont
    savedSize = draftSize
    savedDraft = Colors.copy(draft)
    // The same speed on battery, so the rain doesn't change pace unplugged.
    rain.setSetting("update_delay", draftDelay)
    rain.setSetting("battery_update_delay", draftDelay)
    rain.setSetting("font_family", draftFont)
    rain.setSetting("font_size", draftSize)
    rain.setSetting("tail_fade", draft.fade)
    rain.setSetting("tail_hue_shift", draft.shift)
  }

  function undoText() {
    draftDelay = savedDelay
    draftFont = savedFont
    draftSize = savedSize
    draft = Colors.copy(savedDraft)
  }

  // Back to the plugin defaults: removed keys fall back to them.
  function resetText() {
    if (!rain) return
    undoText()
    if (!hasCustomSettings) return
    var keys = ["update_delay", "battery_update_delay", "font_family", "font_size", "tail_fade", "tail_hue_shift"]
    for (var i = 0; i < keys.length; i++) rain.setSetting(keys[i], undefined)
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
  // Speed or font set in settings.json (the defaults live in the plugin).
  readonly property bool hasCustomSettings: !!rain && !!rain.userSettings
    && (rain.userSettings.update_delay !== undefined || rain.userSettings.battery_update_delay !== undefined
      || rain.userSettings.font_family !== undefined || rain.userSettings.font_size !== undefined
      || rain.userSettings.tail_fade !== undefined || rain.userSettings.tail_hue_shift !== undefined)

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
      text: "Text settings are saved globally"
      color: root.dim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }

    // ---------- typeface and size (every theme) ----------
    Label { text: "TYPEFACE" }
    SearchableDropdown {
      id: fontDropdown
      width: parent.width
      showLabel: false
      value: root.draftFont
      options: root.fontOptions
      placeholderText: "Search fonts..."
      foreground: root.foreground
      fontFamily: root.fontFamily
      onChanged: function (v) { root.draftFont = v }
    }

    Label {
      text: "SIZE  " + root.previewSize + " px" + (root.draftSize === 0 ? "  (Omarchy's size)" : "")
    }
    NoWheelSlider {
      scrollTarget: root.scrollTarget
      width: parent.width
      minimum: root.minSize
      maximum: root.maxSize
      step: 1
      integer: true
      value: root.previewSize
      trackColor: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.2)
      fillColor: root.foreground
      knobColor: root.foreground
      onMoved: function (v) { root.draftSize = Math.round(v) }
    }

    // ---------- fade, hue shift and speed ----------
    Label { text: "TAIL FADE  " + root.draft.fade.toFixed(2) }
    NoWheelSlider {
      scrollTarget: root.scrollTarget
      width: parent.width
      minimum: 0
      maximum: 1
      step: 0.05
      value: root.draft.fade
      trackColor: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.2)
      fillColor: root.foreground
      knobColor: root.foreground
      onMoved: function (v) { var d = Colors.copy(root.draft); d.fade = Colors.snap(v, 0.05); root.draft = d }
    }

    Label { text: "HUE SHIFT  " + root.draft.shift.toFixed(1) }
    NoWheelSlider {
      scrollTarget: root.scrollTarget
      width: parent.width
      minimum: 0
      maximum: 12
      step: 0.5
      value: root.draft.shift
      trackColor: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.2)
      fillColor: root.foreground
      knobColor: root.foreground
      onMoved: function (v) { var d = Colors.copy(root.draft); d.shift = Colors.snap(v, 0.5); root.draft = d }
    }

    Label { text: "SPEED  " + Colors.rateFromDelay(root.draftDelay).toFixed(1) + " steps/s" }
    NoWheelSlider {
      scrollTarget: root.scrollTarget
      width: parent.width
      minimum: Colors.MIN_RATE
      maximum: Colors.MAX_RATE
      step: 0.5
      value: Colors.rateFromDelay(root.draftDelay)
      trackColor: Qt.rgba(root.foreground.r, root.foreground.g, root.foreground.b, 0.2)
      fillColor: root.foreground
      knobColor: root.foreground
      onMoved: function (v) { root.draftDelay = Colors.delayFromRate(Colors.snap(v, 0.5)) }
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

  Component.onCompleted: {
    load()
    loadSettings()
  }
}
