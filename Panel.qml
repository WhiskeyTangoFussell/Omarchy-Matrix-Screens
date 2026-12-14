import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui
import "settings.js" as Settings

// Bar entry for Matrix Screens: a matrix glyph and a panel with a live
// preview, one switch each for the background and the screensaver, then
// the color theme and the rain's settings (SettingsSection.qml). Left click
// opens the panel, right click starts the screensaver now.
//
// The panel keeps its own copy of the settings and theme colors
// (RainSettings.qml, shared with the service through settings.json), and
// asks the service for the rest over IPC (`omarchy-shell matrixscreens`).
Panel {
  id: root

  readonly property string pluginId: "io.github.whiskeytangofussell.matrixscreens"
  moduleName: pluginId
  ipcTarget: pluginId

  RainSettings { id: settings }
  readonly property var rain: settings

  // The service's `status`, while the panel is open: what the settings
  // alone can't tell (whether the rain tile is the selected background,
  // Omarchy's own screensaver switch).
  property var serviceStatus: ({})

  function refreshStatus() {
    if (statusProc.running) statusProc.again = true
    else statusProc.running = true
  }

  Process {
    id: statusProc
    property bool again: false
    command: ["omarchy-shell", "matrixscreens", "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var parsed = JSON.parse(text)
          if (parsed && typeof parsed === "object") root.serviceStatus = parsed
        } catch (e) {
          // The service isn't up yet; the next poll tries again.
        }
      }
    }
    onExited: if (again) {
      again = false
      running = true
    }
  }

  Timer {
    interval: 1000
    repeat: true
    running: root.opened
    triggeredOnStart: true
    onTriggered: root.refreshStatus()
  }

  // Background on/off goes through the service, which selects the tile.
  property bool backgroundOverride: false
  property bool backgroundOverrideOn: false
  readonly property bool backgroundOn: backgroundOverride ? backgroundOverrideOn : !!serviceStatus.backgroundOn
  onServiceStatusChanged: if (backgroundOverride && !!serviceStatus.backgroundOn === backgroundOverrideOn) backgroundOverride = false

  Timer {
    id: backgroundOverrideTimeout
    // Give up on the expected state if the service never reports it.
    interval: 5000
    onTriggered: root.backgroundOverride = false
  }

  function setBackgroundOn(on) {
    backgroundOverrideOn = on
    backgroundOverride = true
    backgroundOverrideTimeout.restart()
    Quickshell.execDetached(["omarchy-shell", "matrixscreens", "set", "background", on ? "on" : "off"])
  }

  readonly property bool screensaverOn: !!rain.config.screensaver
  readonly property bool anyOn: backgroundOn || screensaverOn

  readonly property color fg: bar ? bar.foreground : Color.foreground
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color dim: Qt.darker(fg, 1.4)

  // Keyboard cursor over the rows below.
  readonly property var rows: ["background", "screensaver", "theme"]
  property int cursor: -1

  function activate(name) {
    if (name === "background") setBackgroundOn(!backgroundOn)
    else if (name === "screensaver") rain.setSetting("screensaver", !screensaverOn)
    else if (name === "theme") editor.openTheme()
  }

  function startScreensaver() {
    root.close()
    // Let the panel close first, so it isn't under the screensaver.
    startTimer.restart()
  }

  function paletteLabel() {
    return rain.themeName + " · " + rain.colorThemeLabel
  }

  Timer {
    id: startTimer
    interval: 400
    onTriggered: Quickshell.execDetached(["omarchy-shell", "matrixscreens", "screensaver"])
  }

  onOpenedChanged: {
    if (opened) {
      cursor = -1
    } else {
      editor.closeTheme()
    }
  }

  // `matrix-screens colors` / `omarchy-shell matrixscreens colors`: the
  // service passes it on here.
  IpcHandler {
    target: "matrixscreens-panel"

    function customize(): void {
      root.open()
      themeOpenTimer.restart()
    }
  }

  // Opens the color theme list once the panel is up.
  Timer {
    id: themeOpenTimer
    interval: 300
    onTriggered: editor.openTheme()
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // nf-md-matrix
    text: "\u{F0628}"
    opacity: root.anyOn ? 1.0 : 0.5
    tooltipText: ""
    onPressed: function (b) {
      if (b === Qt.RightButton) root.startScreensaver()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(header.implicitHeight + Style.space(10) + column.implicitHeight, Style.space(1400))

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: editor.dropdownOpen
      onMoveRequested: function (dx, dy) {
        var step = dy !== 0 ? dy : dx
        if (root.cursor < 0) root.cursor = 0
        else root.cursor = (root.cursor + step + root.rows.length) % root.rows.length
      }
      onActivateRequested: if (root.cursor >= 0) root.activate(root.rows[root.cursor])
      onCloseRequested: root.close()
      onTabRequested: function (direction) { root.switchPanel(direction) }
      onTextKey: function (t) {
        if (t === "s" || t === "S") root.startScreensaver()
      }

      // The title and the live preview stay put; everything below scrolls.
      Column {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Style.space(10)

        // The icon, the name with the version and target Omarchy faded
        // beside it, and the theme and color theme in use below.
        Item {
          width: parent.width
          implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight)

          Text {
            id: heroIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            // nf-md-matrix
            text: "\u{F0628}"
            color: root.fg
            opacity: root.anyOn ? 1.0 : 0.5
            font.family: root.fontFamily
            font.pixelSize: Style.font.display
          }

          Column {
            id: heroLabels
            anchors.left: heroIcon.right
            anchors.leftMargin: Style.heroTitleInset(heroIcon.width)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Row {
              width: parent.width
              spacing: Style.space(8)

              Text {
                id: heroName
                textFormat: Text.PlainText
                text: "Matrix Screens"
                color: root.fg
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
                font.bold: true
                elide: Text.ElideRight
                width: Math.min(implicitWidth, parent.width - heroVersion.implicitWidth - parent.spacing)
              }

              Text {
                id: heroVersion
                anchors.baseline: heroName.baseline
                textFormat: Text.PlainText
                text: "v" + Settings.VERSION + " (Omarchy " + Settings.OMARCHY_TARGET + ")"
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: root.paletteLabel().toUpperCase()
              color: root.dim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.2
              elide: Text.ElideRight
            }
          }
        }

        Column {
          width: parent.width
          spacing: Style.space(4)

          // Live preview: the same rain the background and the screensaver
          // draw, as set now. Click it to start the screensaver.
          Rectangle {
            id: preview
            width: parent.width
            height: Math.round(width * 9 / 16)
            color: root.rain.backgroundColor
            radius: Style.cornerRadius
            clip: true
            border.width: 1
            border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.25)

            Loader {
              anchors.fill: parent
              anchors.margins: 1
              active: root.opened
              sourceComponent: Component {
                RainView {
                  rain: root.rain
                  running: root.opened
                }
              }
            }

            MouseArea {
              id: previewMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.startScreensaver()
            }
          }

          Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: "Click to preview full screen"
            color: previewMouse.containsMouse ? root.fg : root.dim
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }
      }

      ScrollView {
        id: scrollArea
        anchors.top: header.bottom
        anchors.topMargin: Style.space(10)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: column.implicitHeight > height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff

        Column {
          id: column
          width: scrollArea.availableWidth
          spacing: Style.space(10)

          PanelSeparator { foreground: root.fg }

          Toggle {
            width: parent.width
            label: "Background"
            description: root.backgroundOn ? "Rain behind your windows" : "Your normal wallpaper"
            checked: root.backgroundOn
            hasCursor: root.cursor === 0
            foreground: root.fg
            fontFamily: root.fontFamily
            onClicked: root.activate("background")
            onHovered: function (isHovered) { if (isHovered) root.cursor = 0 }
          }

          Toggle {
            width: parent.width
            label: "Screensaver"
            description: !root.screensaverOn ? "Omarchy's screensaver runs when idle"
              : (root.serviceStatus.screensaverToggledOff ? "On, but Omarchy's screensaver switch is off" : "Rain when the computer is idle")
            checked: root.screensaverOn
            hasCursor: root.cursor === 1
            foreground: root.fg
            fontFamily: root.fontFamily
            onClicked: root.activate("screensaver")
            onHovered: function (isHovered) { if (isHovered) root.cursor = 1 }
          }

          PanelSeparator { foreground: root.fg }

          // ---------- Theme and the rain's settings ----------
          SettingsSection {
            id: editor
            width: parent.width
            rain: root.rain
            themeCursor: root.cursor === 2
            onThemeHovered: root.cursor = 2
            foreground: root.fg
            fontFamily: root.fontFamily
          }
        }
      }
    }
  }
}
