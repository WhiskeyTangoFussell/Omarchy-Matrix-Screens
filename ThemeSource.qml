import Quickshell
import Quickshell.Io
import QtQuick
import "settings.js" as Settings
import "presets.js" as Presets

// Reads the active Omarchy theme and works out what the rain should look
// like: its name, its colors.toml, the chosen color theme (presets.js;
// "Omarchy Theme" takes the colors from colors.toml) and the bundled font. Used by the desktop
// background (Service.qml) and the screensaver, so it needs nothing from the
// Omarchy shell itself.
Item {
  id: root

  // The plugin's settings.json; overrides everything else.
  property var userSettings: ({})
  // Used when colors.toml lacks a color (hex strings).
  property var fallbacks: ({ foreground: "#ffffff", background: "#000000", accent: "#00ff00", urgent: "#ff0000" })
  // Monospace face for font_family = "" (the bundled face is the default).
  property string systemFontFamily: "monospace"
  property int systemFontPixelSize: 12

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/omarchy/current"
  readonly property string pluginDir: decodeURIComponent(Qt.resolvedUrl(".").toString().replace(/^file:\/\//, "").replace(/\/$/, ""))

  property string themeName: ""
  property var themeColors: ({})
  property bool colorsLoaded: false

  // ------------------------------------------------------------ palette

  // The color theme: a preset from presets.js, or null for Omarchy Theme.
  readonly property var preset: Presets.find(Settings.lookup(userSettings, "color_theme"))
  readonly property string colorTheme: preset ? preset.id : Presets.OMARCHY
  readonly property string colorThemeLabel: Presets.label(colorTheme)
  readonly property string paletteSource: preset ? "preset" : (themeRain ? "theme" : "theme-colors")

  // The theme's own rain defaults, from matrix_* keys in its colors.toml.
  readonly property var themeRain: Settings.themeRainDefaults(themeColors)
  readonly property var config: Settings.resolve(userSettings, themeRain, preset)
  readonly property var palette: Settings.palette(config, themeColors, fallbacks)
  readonly property var tailGroups: Settings.tailGroups(config.tailColors)
  readonly property color backgroundColor: Settings.backgroundColor(config, themeColors, fallbacks)
  readonly property var tileArgs: Settings.tileArgs(config, palette, backgroundColor)
  // What the renderer colors with (rain.js colorTable's input).
  readonly property var scheme: Settings.scheme(config, palette, preset)

  // What the rain would draw with another color theme (the panel's preview
  // of an unsaved choice).
  function previewFor(colorTheme) {
    var p = Presets.find(colorTheme)
    var c = Settings.resolve(userSettings, themeRain, p)
    var pal = Settings.palette(c, themeColors, fallbacks)
    return {
      palette: pal,
      scheme: Settings.scheme(c, pal, p),
      background: String(Settings.backgroundColor(c, themeColors, fallbacks))
    }
  }

  function reloadThemeFiles() {
    colorsFile.reload()
  }

  // ---------------------------------------------------------------- font

  FontLoader { id: regularFont; source: "fonts/CaskaydiaCoveNerdFontMono-Regular.ttf" }
  FontLoader { id: boldFont; source: "fonts/CaskaydiaCoveNerdFontMono-Bold.ttf" }

  readonly property string bundledFontFamily: regularFont.status === FontLoader.Ready ? regularFont.name : ""
  readonly property string fontFamily: config.fontFamily.length > 0 ? config.fontFamily : systemFontFamily
  readonly property int fontPixelSize: config.fontSize

  // ---------------------------------------------------------- watchers

  // theme.name is rewritten in place by omarchy-theme-set after the theme
  // directory has been swapped, so it is the reliable trigger; the files
  // under current/theme/ live on a fresh inode after every switch.
  FileView {
    path: root.stateDir + "/theme.name"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      root.themeName = String(text() || "").trim()
      root.reloadThemeFiles()
    }
    onLoadFailed: root.themeName = ""
  }

  FileView {
    id: colorsFile
    path: root.stateDir + "/theme/colors.toml"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      root.themeColors = Settings.parseFlatToml(text())
      root.colorsLoaded = true
    }
    onLoadFailed: root.themeColors = ({})
  }
}
