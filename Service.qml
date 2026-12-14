import QtQuick

// Matrix Screens: the matrix rain as the desktop background and the
// screensaver, each switched on and off on its own. Everything lives in
// Rain.qml; this is its host. The session lock is Omarchy's own: the rain
// only reads whether it's locked, to pause the background and close the
// screensaver.
Item {
  id: root

  // Injected by the Omarchy service-plugin host.
  property var shell: null
  property var manifest: null
  property string omarchyPath: ""

  readonly property var rain: rainService

  Rain {
    id: rainService
    shell: root.shell
    manifest: root.manifest
    lockedNow: !!(root.shell && root.shell.sessionLocked)
  }
}
