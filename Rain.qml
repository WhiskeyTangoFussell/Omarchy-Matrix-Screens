import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import qs.Commons
import "settings.js" as Settings
import "presets.js" as Presets

// Matrix Screens: the desktop background and the screensaver. Each switches
// on and off on its own.
//
// Background: a RainView on the Wayland `Bottom` layer of every monitor,
// above Omarchy's wallpaper and below every window. It shows while the rain
// tile (matrix-screens.png) is the selected background, so the background
// switcher turns it on and off, and stops behind fullscreen windows, under
// the lock and while the screensaver shows. The plugin writes the active
// theme's tile itself, and after a theme switch puts the Background switch
// back the way it was (background_on in settings.json).
//
// Screensaver: a RainView on the `Overlay` layer of every monitor. With
// `screensaver` on, it takes over whenever Omarchy's screensaver starts (so
// Omarchy's idle timing, idle inhibitors and screensaver switch all still
// decide when): it covers the screen and closes Omarchy's, and a marker
// process makes further launches step aside. It closes on any input or when
// the session locks.
//
// Colors: the chosen color theme; Omarchy Theme (the default) takes the
// active theme's own colors (ThemeSource.qml, presets.js).
Item {
  id: root

  property var shell: null
  // Omarchy's session lock is up (set by Service.qml).
  property bool lockedNow: false

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/omarchy/current"
  readonly property string cli: settings.cli
  readonly property string screensaverClass: "org.omarchy.screensaver"

  // ------------------------------------------------------------- settings

  // settings.json and the theme's colors (RainSettings.qml). The bar panel
  // keeps a copy of its own.
  RainSettings { id: settings }

  readonly property var theme: settings.themeSource
  readonly property var userSettings: settings.userSettings
  function setSetting(key, value) { settings.setSetting(key, value) }

  readonly property var config: settings.config
  readonly property var scheme: settings.scheme
  readonly property string fontFamily: settings.fontFamily
  readonly property int fontPixelSize: settings.fontPixelSize
  readonly property color backgroundColor: settings.backgroundColor

  // Opens the bar panel with the Theme list open (the panel's own IPC).
  function openColorChooser() {
    Quickshell.execDetached(["omarchy-shell", "matrixscreens-panel", "customize"])
  }

  // --------------------------------------------------- background switch

  readonly property string tileName: "matrix-screens.png"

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

  readonly property bool backgroundOn: tileSelected || holdingRain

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
    return String(path || "").replace(/^.*\//, "") === tileName
  }

  // On: select the theme's rain tile (drawing it first if need be). Off:
  // go back to the last other background, or the theme's first one.
  function setBackgroundOn(on) {
    root.rainWanted = on
    if (savedBackgroundOn !== on) setSetting("background_on", on)
    if (on && !tileSelected) runTile(true)
    else if (!on && tileSelected) selectOtherBackground(root.lastOtherBackground)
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
    // A selected rain tile that has since been deleted (Omarchy restores a
    // theme's last background even when the file is gone): draw a new one.
    var missingTile = tile && exists === false
    // During a theme switch, keep the Background switch the way it was:
    // put the rain tile back, or take it away.
    var restoreOn = missingTile || (switching && root.backgroundWanted && !tile)
    var restoreOff = switching && !root.backgroundWanted && tile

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
      if (known ? !!root.savedBackgroundOn !== tile : !first) setSetting("background_on", tile)
    }
    if (!tile && path) root.lastOtherBackground = path
    // The tile shows now (or the rain is meant to be off): stop holding.
    if (tile || !root.backgroundWanted) {
      root.holdingRain = false
      holdTimeout.stop()
    }
    tileTimer.restart()
  }

  // ---------------------------------------------------------------- tiles

  // Rewrite the theme's tile when its palette changes (the CLI skips the
  // work when the colors are unchanged).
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

  // ---------------------------------------------------------------- pause

  // The background rain runs while it's the background and nothing hides
  // it: not the lock, not the screensaver (fullscreen windows: below).
  readonly property bool active: backgroundOn && !lockedNow && !screensaverShowing

  // ----------------------------------------------------------- screensaver

  property bool screensaverShowing: false
  // Bumped on every start, so the rain starts from an empty screen.
  property int screensaverSerial: 0
  // Omarchy's own on/off switch for the screensaver.
  property bool screensaverToggledOff: false

  function startScreensaver() {
    if (root.screensaverShowing || root.lockedNow) return
    root.screensaverSerial++
    root.screensaverShowing = true
    // Omarchy's launcher looks for a process named org.omarchy.screensaver
    // first and steps aside when there is one; this is what it finds.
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
    // Killed from outside (omarchy-system-lock): the screensaver is over.
    onExited: root.stopScreensaver()
  }

  onLockedNowChanged: if (lockedNow) stopScreensaver()

  // Omarchy's screensaver writes its pid into this lock file as it starts
  // (it doesn't when it steps aside). Plugins can't reach Omarchy's idle
  // service, so this is how the rain knows the idle screensaver (or a
  // manual launch) is starting: cover the screen, then close Omarchy's.
  readonly property string omarchySaverLock: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/omarchy-screensaver.lock"

  FileView {
    id: omarchySaverWatch
    path: root.omarchySaverLock
    watchChanges: true
    printErrors: false
    onFileChanged: root.takeOverScreensaver()
  }

  function takeOverScreensaver() {
    if (!root.config.screensaver || root.lockedNow) return
    root.startScreensaver()
    Quickshell.execDetached(["pkill", "-f", "[/]usr/lib/omarchy-screensaver/omarchy-screensaver"])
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
    running: root.screensaverShowing && !armTimer.running
    onTriggered: if (!cursorProbe.running) cursorProbe.running = true
  }

  // Pointer input that leaves the cursor where it was (a trackpad touch, a
  // trackpoint nudge while the cursor is hidden) never shows up in the poll
  // above. The compositor's idle notification sees every device, so once
  // armed, going idle and then active again closes the screensaver too.
  IdleMonitor {
    id: inputMonitor
    enabled: root.screensaverShowing && !armTimer.running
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

  Timer {
    id: lockWatchTimer
    interval: 1000
    onTriggered: omarchySaverWatch.reload()
  }

  // ------------------------------------------------------------------ ipc
  //
  //   omarchy-shell matrixscreens status | screensaver | stopScreensaver | colors
  //   omarchy-shell matrixscreens colorTheme <id>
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
        backgroundOn: root.backgroundOn,
        tileSelected: root.tileSelected,
        holdingRain: root.holdingRain,
        backgroundPath: root.backgroundPath,
        screensaver: root.config.screensaver,
        screensaverShowing: root.screensaverShowing,
        screensaverToggledOff: root.screensaverToggledOff,
        theme: theme.themeName,
        colorTheme: theme.colorTheme,
        colorThemeLabel: theme.colorThemeLabel,
        locked: root.lockedNow,
        onBattery: settings.onBattery,
        frameRate: root.config.frameRate,
        glyphStyle: root.config.glyphStyle,
        fontPixelSize: theme.fontPixelSize,
        speed: root.config.speed,
        density: root.config.density,
        variance: root.config.variance,
        fontFamily: theme.fontFamily,
        fontLoaded: theme.fontLoaded,
        background: String(theme.backgroundColor),
        palette: theme.palette,
        tileArgs: root.tileArgs,
        screens: screens.instances.map(function (w) {
          return { name: w.modelData.name, covered: w.covered, visible: w.visible }
        })
      })
    }

    function screensaver(): void { root.startScreensaver() }
    function colors(): void { root.openColorChooser() }
    // Sets the color theme by its id (presets.js); "omarchy" for the theme's own colors.
    function colorTheme(name: string): string {
      var id = Presets.normalize(name)
      if (id === Presets.OMARCHY && String(name).trim().toLowerCase() !== Presets.OMARCHY) return "unknown: " + name
      root.setSetting("color_theme", id === Presets.OMARCHY ? undefined : id)
      return "ok"
    }
    function stopScreensaver(): void { root.stopScreensaver() }
    function set(name: string, value: string): string {
      return root.setFeature(name, value === "on" || value === "true") ? "ok" : "unknown: " + name
    }
  }

  Component.onCompleted: {
    // The lock file only exists once Omarchy's screensaver has run; make it,
    // so it can be watched from the start.
    Quickshell.execDetached(["bash", "-c", "touch -a \"$1\"", "matrix-screens", root.omarchySaverLock])
    lockWatchTimer.start()
    settleTimer.restart()
    if (!root.screensaverShowing) root.restoreCursor()
  }
  Component.onDestruction: if (screensaverShowing) stopScreensaver()

  // ---------------------------------------------------------- background

  Variants {
    id: screens
    model: Quickshell.screens

    PanelWindow {
      id: window
      required property var modelData

      readonly property var hyprMonitor: Hyprland.monitorFor(modelData)
      // A fullscreen window hides the background: stop under it.
      readonly property bool covered: !!(hyprMonitor && hyprMonitor.activeWorkspace && hyprMonitor.activeWorkspace.hasFullscreen)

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

      RainView {
        anchors.fill: parent
        rain: root
        running: window.visible
      }
    }
  }
}
