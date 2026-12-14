import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.Commons
import "settings.js" as Settings
import "presets.js" as Presets
import "coverage.js" as Coverage

// Matrix Screens: the desktop background and the screensaver. Each switches
// on and off on its own.
//
// Background: a RainView on the Wayland `Bottom` layer of every monitor,
// above Omarchy's wallpaper and below every window. It shows while a rain
// tile (matrix-screens.png, or an older omatrix.png) is the selected
// background, so the background switcher turns it on and off. The plugin
// writes the active theme's tile itself, and after a theme switch puts the
// Background switch back the way it was (background_on in settings.json).
//
// Screensaver: a RainView on the `Overlay` layer of every monitor. With
// `screensaver` on, it starts when Omarchy's idle service starts the
// screensaver, and a marker process makes omarchy-launch-screensaver see a
// screensaver running and step aside. It closes on any input, when the idle
// cycle ends, when the session locks, or when another screensaver's window
// appears.
//
// Colors: the chosen color theme; Omarchy Theme (the default) takes the
// active theme's own colors (ThemeSource.qml, presets.js).
Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/omarchy/current"
  readonly property string pluginId: manifest && manifest.id ? String(manifest.id) : "io.github.whiskeytangofussell.matrixscreens"
  readonly property string pluginDir: settings.pluginDir
  readonly property string cli: settings.cli
  readonly property string screensaverClass: "org.omarchy.screensaver"

  property bool runtimeEnabled: true
  property int wakeSerial: 0

  // ------------------------------------------------------------- settings

  // settings.json and the theme's colors (RainSettings.qml). The bar panel
  // keeps a copy of its own.
  RainSettings { id: settings }

  readonly property var theme: settings.themeSource
  readonly property string settingsPath: settings.settingsPath
  readonly property var userSettings: settings.userSettings
  function setSetting(key, value) { settings.setSetting(key, value) }

  // Versions before 0.3.0 kept settings in the plugin's shell.json entry:
  // move them into settings.json and strip the entry back to its id.
  function migrateLegacySettings() {
    var legacy = Settings.legacySettings(Settings.pluginEntry(shell ? shell.shellConfig : null, root.pluginId))
    if (!legacy) return
    settings.settingsMissing = false
    var merged = legacy
    for (var k in settings.userSettings) merged[k] = settings.userSettings[k]
    settings.userSettings = merged
    settings.writeSettings()
    if (shell && typeof shell.mutateShellConfig === "function") {
      var id = root.pluginId
      shell.mutateShellConfig(function (config) { Settings.stripPluginEntry(config, id) })
    }
    console.log("matrix-screens: moved settings from shell.json to " + root.settingsPath)
  }

  Connections {
    target: settings
    function onSettingsMissingChanged() { if (settings.settingsMissing) root.migrateLegacySettings() }
  }

  // shell.json may load after the missing settings file is noticed.
  Connections {
    target: root.shell
    ignoreUnknownSignals: true
    function onShellConfigChanged() { if (settings.settingsMissing) root.migrateLegacySettings() }
  }

  readonly property var config: settings.config
  readonly property string themeName: settings.themeName
  readonly property string paletteSource: settings.paletteSource
  readonly property string colorTheme: settings.colorTheme
  readonly property var palette: settings.palette
  readonly property var scheme: settings.scheme
  readonly property string fontFamily: settings.fontFamily
  readonly property string systemFontFamily: settings.systemFontFamily
  readonly property int systemFontPixelSize: settings.systemFontPixelSize
  readonly property int fontPixelSize: settings.fontPixelSize
  readonly property color backgroundColor: settings.backgroundColor
  readonly property var themeColors: settings.themeColors

  // ---------------------------------------------------------- color theme

  function reloadPalette() { settings.reloadPalette() }

  // Opens the bar panel with its Color Theme section expanded. The panel
  // can't reach this service directly (RainSettings.qml says why), so ask it
  // over IPC.
  function openColorChooser() {
    Quickshell.execDetached(["omarchy-shell", "matrixscreens-panel", "customize"])
  }

  // --------------------------------------------------- background switch

  // Basenames that mean "the rain is the background".
  readonly property var tileNames: ["matrix-screens.png", "omatrix.png"]

  property string backgroundPath: ""
  readonly property bool tileSelected: isTile(backgroundPath)
  // The Background switch. Saved in settings.json (background_on) so it
  // survives theme switches and restarts; until it's first saved, whether
  // the rain tile was selected when the plugin started.
  property bool rainWanted: false
  readonly property var savedBackgroundOn: Settings.lookup(root.userSettings, "background_on")
  readonly property bool backgroundWanted: savedBackgroundOn !== undefined ? !!savedBackgroundOn : rainWanted
  property string settledTheme: ""
  // The background to go back to when the rain is switched off.
  property string lastOtherBackground: ""

  readonly property bool backgroundOn: config.background === "always"
    || (config.background === "tile" && (tileSelected || holdingRain))

  // During a theme switch with the rain on, Omarchy briefly selects the new
  // theme's stock wallpaper before the plugin puts the rain tile back. Hold
  // the rain up across that gap instead of flashing the wallpaper.
  property bool holdingRain: false

  Timer {
    id: holdTimeout
    // Safety net: if the tile never gets selected, stop holding.
    interval: 10000
    onTriggered: root.holdingRain = false
  }

  function isTile(path) {
    return tileNames.indexOf(String(path || "").replace(/^.*\//, "")) !== -1
  }

  // On: select the theme's rain tile (drawing it first if need be). Off:
  // go back to the last other background, or the theme's first one.
  function setBackgroundOn(on) {
    root.rainWanted = on
    if (savedBackgroundOn !== on) setSetting("background_on", on)
    if (on) {
      if (config.background === "off") setSetting("background", "tile")
      if (!tileSelected) runTile(true)
    } else {
      if (config.background === "always") setSetting("background", "tile")
      if (tileSelected) selectOtherBackground(root.lastOtherBackground)
    }
  }

  // Selects `back`, or when it's gone (or "") the active theme's first
  // stock background.
  function selectOtherBackground(back) {
    Quickshell.execDetached(["bash", "-c",
      "b=$1; [[ -f $b ]] || b=$(ls \"$HOME\"/.local/state/omarchy/current/theme/backgrounds/* 2>/dev/null | head -1); "
      + "[[ -n $b ]] && omarchy-theme-bg-set \"$b\"", "matrix-screens", back])
  }

  // omarchy theme set rewrites several files in current/ in a burst (theme,
  // theme.name, background). Wait for it to go quiet, then look.
  FileView {
    path: root.stateDir
    watchChanges: true
    printErrors: false
    onFileChanged: settleTimer.restart()
  }

  Timer {
    id: settleTimer
    interval: 1200
    repeat: false
    onTriggered: if (!readlinkProc.running) readlinkProc.running = true
  }

  Process {
    id: readlinkProc
    // "<1 if the file exists, else 0> <path>", then the theme's name, read
    // together so a theme switch is never mistaken for picking a background.
    command: ["bash", "-c", "p=$(readlink -f \"$1\"); [[ -e $p ]] && echo \"1 $p\" || echo \"0 $p\"; cat \"$2\" 2>/dev/null",
      "matrix-screens", root.stateDir + "/background", root.stateDir + "/theme.name"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var lines = text.split("\n")
        var line = lines[0].trim()
        root.settle(line.substring(2), line.charAt(0) === "1", String(lines[1] || "").trim())
      }
    }
  }

  // Safety net: look again now and then, in case a change slipped past the
  // directory watcher (it is cheap: one readlink).
  Timer {
    interval: 30000
    repeat: true
    running: true
    onTriggered: if (!readlinkProc.running) readlinkProc.running = true
  }

  // A theme switch changes the theme's name first and its background a few
  // seconds later (Omarchy restores the background last used with that
  // theme), so everything that settles this long after a theme change is
  // part of the switch.
  readonly property int themeSwitchMs: 15000
  property real themeSwitchUntil: 0

  function settle(path, exists, themeNow) {
    var first = root.settledTheme === ""
    var themeChanged = !first && themeNow !== "" && themeNow !== root.settledTheme
    var now = Date.now()
    if (themeChanged) root.themeSwitchUntil = now + root.themeSwitchMs
    var switching = now < root.themeSwitchUntil
    var tile = isTile(path)
    var tileMode = config.background === "tile"
    // A selected rain tile that has since been deleted (Omarchy restores a
    // theme's last background even when the file is gone): draw a new one.
    var missingTile = tile && exists === false && tileMode
    // During a theme switch, keep the Background switch the way it was:
    // put the rain tile back, or take it away.
    var restoreOn = missingTile || (tileMode && switching && root.backgroundWanted && !tile)
    var restoreOff = tileMode && switching && !root.backgroundWanted && tile

    // Set the hold before the new path, so the rain never reads as off for
    // even one binding pass (that would hide it and restart it empty).
    if (restoreOn || (switching && root.backgroundWanted)) {
      root.holdingRain = true
      holdTimeout.restart()
    }
    root.backgroundPath = path
    if (themeNow !== "") root.settledTheme = themeNow

    if (restoreOn) {
      // The tile is written first if the theme has none yet.
      runTile(true)
      return
    }
    if (restoreOff) {
      selectOtherBackground("")
      return
    }
    if (!switching) {
      // Anything else is the user picking a background (the switcher, the
      // panel or the command line): that is the Background switch now,
      // saved from the first change on (starting up only reads it).
      root.rainWanted = tile
      var known = root.savedBackgroundOn !== undefined
      if (tileMode && (known ? !!root.savedBackgroundOn !== tile : !first)) setSetting("background_on", tile)
    }
    if (!tile && path) root.lastOtherBackground = path
    // The tile shows now (or the rain is meant to be off): stop holding.
    if (tile || !root.backgroundWanted) {
      root.holdingRain = false
      holdTimeout.stop()
    }
    tileTimer.restart()
  }

  // --------------------------------------------------- the session lock

  // Earlier versions were the lock screen, which switched Omarchy's own
  // lock off. If no lock answers once the shell has settled, switch
  // Omarchy's back on so the session is never left without one. Another
  // lock plugin answers too, and is left alone.
  Timer {
    interval: 20000
    running: true
    onTriggered: lockCheck.running = true
  }

  Process {
    id: lockCheck
    command: ["bash", "-c",
      "omarchy-shell lock status >/dev/null 2>&1 && exit 0; "
      + "sleep 10; omarchy-shell lock status >/dev/null 2>&1 && exit 0; "
      + "omarchy plugin enable omarchy.lock >/dev/null && echo enabled"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (text.trim() === "enabled") console.warn("matrix-screens: no lock screen was enabled; switched Omarchy's lock back on")
    }
  }

  // ---------------------------------------------------------------- tiles

  // Rewrite the theme's tile when its palette changes (the CLI skips the
  // work when the colors are unchanged, and never touches omatrix.png).
  readonly property var tileArgs: theme.tileArgs
  onTileArgsChanged: tileTimer.restart()

  Timer {
    id: tileTimer
    interval: 1500
    repeat: false
    onTriggered: root.runTile(false)
  }

  property bool tileSelectPending: false

  function runTile(select) {
    if (select) root.tileSelectPending = true
    if (!theme.themeName || !theme.colorsLoaded) return
    if (!config.backgroundTile && !root.tileSelectPending) return
    if (tileProc.running) {
      tileProc.again = true
      return
    }
    var args = [root.cli, "tile", theme.themeName].concat(root.tileArgs)
    if (root.tileSelectPending) args.push("--select")
    root.tileSelectPending = false
    tileProc.command = args
    tileProc.running = true
  }

  Process {
    id: tileProc
    property bool again: false
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (text.trim().length > 0) console.warn("matrix-screens tile: " + text.trim())
    }
    onExited: if (again) {
      again = false
      root.runTile(false)
    }
  }

  // --------------------------------------------------------- pause logic

  // Set by Service.qml: Omarchy's session lock is up.
  property bool lockedNow: false
  readonly property bool locked: config.pauseWhenLocked && lockedNow
  readonly property bool onBattery: settings.onBattery
  readonly property bool batteryPaused: onBattery && config.onBattery === "pause"
  readonly property int effectiveFrameRate: settings.effectiveFrameRate

  readonly property bool active: runtimeEnabled && backgroundOn && !batteryPaused && !locked && !screensaverShowing


  // ----------------------------------------------------------- screensaver

  readonly property var idleService: shell && shell.serviceFor ? shell.serviceFor("omarchy.idle") : null

  property bool screensaverShowing: false
  // Bumped on every start, so the rain starts from an empty screen.
  property int screensaverSerial: 0
  property bool screensaverFromIdle: false
  // Omarchy's own on/off switch for the screensaver.
  property bool screensaverToggledOff: false

  function startScreensaver(fromIdle) {
    if (root.screensaverShowing || root.lockedNow) return
    root.screensaverFromIdle = fromIdle
    root.screensaverSerial++
    root.screensaverShowing = true
    // Omarchy's launcher checks `pgrep -f org.omarchy.screensaver` first and
    // steps aside when it matches; this process is what it finds.
    markerProc.running = true
    // The marker file records that the pointer was hidden here, so a shell
    // that dies mid-screensaver can put it back next start (restoreCursor).
    Quickshell.execDetached(["bash", "-c",
      "touch \"$1\"; hyprctl eval 'hl.config({ cursor = { invisible = true } })' >/dev/null 2>&1 || hyprctl keyword cursor:invisible true >/dev/null 2>&1",
      "matrix-screens", root.cursorHiddenMarker])
  }

  function stopScreensaver() {
    if (!root.screensaverShowing) return
    root.screensaverShowing = false
    root.screensaverFromIdle = false
    markerProc.running = false
    root.cursorAt = ""
    Quickshell.execDetached(["bash", "-c",
      "hyprctl eval 'hl.config({ cursor = { invisible = false } })' >/dev/null 2>&1 || hyprctl keyword cursor:invisible false >/dev/null 2>&1; rm -f \"$1\"",
      "matrix-screens", root.cursorHiddenMarker])
  }

  // A shell restart (or crash) while the screensaver runs kills it before
  // stopScreensaver() can show the pointer again, leaving it invisible. On
  // start, if the pointer was hidden here and no screensaver is running,
  // show it. The process check matters for a second instance (the plugin
  // preview) started while the real screensaver is up; the [r] keeps pgrep
  // from matching this command line itself.
  readonly property string cursorHiddenMarker: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/matrix-screens-cursor-hidden"

  function restoreCursor() {
    Quickshell.execDetached(["bash", "-c",
      "[[ -e $1 ]] || exit 0; pgrep -f 'org[.]omarchy[.]screensave[r]' >/dev/null && exit 0; "
      + "hyprctl eval 'hl.config({ cursor = { invisible = false } })' >/dev/null 2>&1 || hyprctl keyword cursor:invisible false >/dev/null 2>&1; rm -f \"$1\"",
      "matrix-screens", root.cursorHiddenMarker])
  }

  Process {
    id: markerProc
    command: ["bash", "-c", "while sleep 3600; do :; done", root.screensaverClass]
    // Killed from outside (omarchy-system-lock, omarchy-screensaver): the
    // screensaver is over.
    onExited: root.stopScreensaver()
  }

  Connections {
    target: root.idleService
    ignoreUnknownSignals: true
    function onScreensaverStartedThisCycleChanged() {
      if (root.idleService.screensaverStartedThisCycle) {
        if (root.config.screensaver && !root.screensaverToggledOff) root.startScreensaver(true)
      } else if (root.screensaverFromIdle) {
        // Activity ended the idle cycle.
        root.stopScreensaver()
      }
    }
  }

  onLockedNowChanged: if (lockedNow) stopScreensaver()

  // Another screensaver opened its window after all: it wins.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!root.screensaverShowing || String(event.name) !== "openwindow") return
      if (String(event.data || "").split(",")[2] === root.screensaverClass) root.stopScreensaver()
    }
  }

  // ~/.local/state/omarchy/toggles/screensaver-off (Omarchy's own switch).
  FileView {
    path: root.home + "/.local/state/omarchy/toggles"
    watchChanges: true
    printErrors: false
    onFileChanged: toggleOffFile.reload()
  }

  FileView {
    id: toggleOffFile
    path: root.home + "/.local/state/omarchy/toggles/screensaver-off"
    printErrors: false
    onLoaded: root.screensaverToggledOff = true
    onLoadFailed: root.screensaverToggledOff = false
  }

  // Ignore input for the first second, while the layer maps and the pointer
  // settles; then any pointer move closes it (polled, so a move on any
  // monitor counts).
  property string cursorAt: ""

  Timer {
    id: armTimer
    interval: 1000
    running: root.screensaverShowing
  }

  Timer {
    interval: 250
    repeat: true
    running: root.screensaverShowing && !armTimer.running && root.config.screensaverDismissOnMouse
    onTriggered: if (!cursorProbe.running) cursorProbe.running = true
  }

  // Pointer input that leaves the cursor where it was (a trackpad touch, a
  // trackpoint nudge while the cursor is hidden) never shows up in the poll
  // above. The compositor's idle notification sees every device, so once
  // armed, going idle and then active again closes the screensaver too.
  IdleMonitor {
    id: inputMonitor
    enabled: root.screensaverShowing && !armTimer.running && root.config.screensaverDismissOnMouse
    timeout: 1
    respectInhibitors: false
    property bool sawIdle: false
    onEnabledChanged: sawIdle = false
    onIsIdleChanged: {
      if (isIdle) sawIdle = true
      else if (sawIdle && enabled) root.stopScreensaver()
    }
  }

  Process {
    id: cursorProbe
    command: ["hyprctl", "cursorpos"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var at = text.trim()
        if (root.cursorAt !== "" && at !== root.cursorAt) root.stopScreensaver()
        else root.cursorAt = at
      }
    }
  }

  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: saverWindow
      required property var modelData

      screen: modelData
      visible: root.screensaverShowing
      anchors { top: true; bottom: true; left: true; right: true }
      color: root.backgroundColor

      WlrLayershell.namespace: "matrix-screens-screensaver"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
      exclusionMode: ExclusionMode.Ignore

      Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: function (event) {
          event.accepted = true
          root.stopScreensaver()
        }

        RainView {
          anchors.fill: parent
          rain: root
          running: saverWindow.visible
          wakeSerial: root.screensaverSerial
        }

        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          cursorShape: Qt.BlankCursor
          onPressed: if (!armTimer.running) root.stopScreensaver()
          onWheel: if (!armTimer.running) root.stopScreensaver()
        }
      }
    }
  }

  // ------------------------------------------------------------------ ipc
  //
  //   omarchy-shell matrixscreens status | pause | resume | toggle | wake | tile
  //   omarchy-shell matrixscreens screensaver | stopScreensaver
  //   omarchy-shell matrixscreens set <background|screensaver> <on|off>

  function setFeature(name, on) {
    if (name === "background") setBackgroundOn(on)
    else if (name === "screensaver") setSetting("screensaver", on)
    else return false
    return true
  }

  IpcHandler {
    target: "matrixscreens"

    function status(): string {
      return JSON.stringify({
        active: root.active,
        backgroundMode: root.config.background,
        backgroundOn: root.backgroundOn,
        tileSelected: root.tileSelected,
        holdingRain: root.holdingRain,
        backgroundPath: root.backgroundPath,
        screensaver: root.config.screensaver,
        screensaverShowing: root.screensaverShowing,
        screensaverToggledOff: root.screensaverToggledOff,
        theme: theme.themeName,
        paletteSource: theme.paletteSource,
        colorTheme: theme.colorTheme,
        colorThemeLabel: theme.colorThemeLabel,
        locked: root.locked,
        onBattery: root.onBattery,
        frameRate: root.effectiveFrameRate,
        glyphStyle: root.config.glyphStyle,
        speed: root.config.speed,
        density: root.config.density,
        trailLength: root.config.trailLength,
        fontFamily: theme.fontFamily,
        bundledFont: theme.bundledFontFamily,
        fontPixelSize: theme.fontPixelSize,
        background: String(theme.backgroundColor),
        palette: theme.palette,
        tileArgs: root.tileArgs,
        screens: screens.instances.map(function (w) {
          return { name: w.modelData.name, covered: w.covered, visible: w.visible }
        })
      })
    }

    function pause(): void { root.runtimeEnabled = false }
    function resume(): void { root.runtimeEnabled = true }
    function toggle(): void { root.runtimeEnabled = !root.runtimeEnabled }
    function wake(): void { root.wakeSerial++ }
    function tile(): void { root.runTile(false) }
    function screensaver(): void { root.startScreensaver(false) }
    function colors(): void { root.openColorChooser() }
    // Sets the color theme by its id (presets.js); "omarchy" for the theme's own colors.
    function colorTheme(name: string): string {
      var id = Presets.normalize(name)
      if (id === Presets.OMARCHY && String(name).trim().toLowerCase() !== Presets.OMARCHY) return "unknown: " + name
      root.setSetting("color_theme", id === Presets.OMARCHY ? undefined : id)
      return "ok"
    }
    function reloadPalette(): void { root.reloadPalette() }
    function stopScreensaver(): void { root.stopScreensaver() }
    function set(name: string, value: string): string {
      return root.setFeature(name, value === "on" || value === "true") ? "ok" : "unknown: " + name
    }
  }

  Component.onCompleted: {
    settleTimer.restart()
    if (!root.screensaverShowing) root.restoreCursor()
  }
  Component.onDestruction: if (screensaverShowing) stopScreensaver()

  // ------------------------------------------------- covered by windows

  // Monitor name → true while windows cover its work area (Coverage.covered).
  // The background rain stops there; the gaps show the rain tile, which
  // looks the same.
  property var coveredMonitors: ({})
  readonly property bool watchCoverage: config.pauseWhenCovered && runtimeEnabled && backgroundOn

  onWatchCoverageChanged: if (watchCoverage) coverageCheck.restart(); else coveredMonitors = ({})

  // Window layout changes arrive as Hyprland events; title and focus
  // changes don't move anything, so they're skipped.
  readonly property var layoutQuietEvents: ["windowtitle", "windowtitlev2", "activewindow", "activewindowv2",
    "urgent", "submap", "screencast", "bell", "minimized", "pin"]

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!root.watchCoverage || root.layoutQuietEvents.indexOf(event.name) !== -1) return
      if (!coverageCheck.running) coverageCheck.start()
    }
  }

  Timer {
    id: coverageCheck
    interval: 120
    onTriggered: if (!coverageProc.running) coverageProc.running = true
  }

  // Resizing a window sends no event: look again now and then.
  Timer {
    interval: 5000
    repeat: true
    running: root.watchCoverage
    onTriggered: if (!coverageProc.running) coverageProc.running = true
  }

  Process {
    id: coverageProc
    command: ["bash", "-c", "printf '{\"clients\":%s,\"monitors\":%s}' \"$(hyprctl -j clients)\" \"$(hyprctl -j monitors)\""]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (!root.watchCoverage) return
        try {
          var state = JSON.parse(text)
          var next = Coverage.covered(state.clients, state.monitors)
          if (JSON.stringify(next) !== JSON.stringify(root.coveredMonitors)) root.coveredMonitors = next
        } catch (e) {
          console.warn("matrix-screens coverage: " + e)
        }
      }
    }
  }

  // ---------------------------------------------------------- background

  Variants {
    id: screens
    model: Quickshell.screens

    PanelWindow {
      id: window
      required property var modelData

      readonly property var hyprMonitor: Hyprland.monitorFor(modelData)
      readonly property bool covered: root.config.pauseWhenCovered
        && (!!(hyprMonitor && hyprMonitor.activeWorkspace && hyprMonitor.activeWorkspace.hasFullscreen)
          || !!root.coveredMonitors[modelData.name])

      screen: modelData
      visible: root.active && !covered
      anchors { top: true; bottom: true; left: true; right: true }
      color: root.backgroundColor

      // Bottom sits above the wallpaper (Background layer) and below windows.
      WlrLayershell.namespace: "matrix-screens"
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      exclusionMode: ExclusionMode.Ignore

      // Click-through: double-clicking the desktop still reaches Omarchy's
      // background picker.
      mask: Region {}

      Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: root.config.backdropOpacity
        visible: root.config.backdropOpacity > 0
      }

      RainView {
        anchors.fill: parent
        rain: root
        running: window.visible
        wakeSerial: root.wakeSerial
      }
    }
  }
}
