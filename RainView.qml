import QtQuick

// The rain, dressed by the Rain service. The desktop background, the lock
// screen and the screensaver all draw this, inside the shell, so all three
// have the same font, cell size, speed and colors.
MatrixScreen {
  required property var rain

  display: rain.config
  scheme: rain.scheme
  frameRate: rain.effectiveFrameRate
  rainOpacity: rain.config.opacity
  fontFamily: rain.fontFamily
  fontPixelSize: rain.fontPixelSize
  boldFont: rain.config.fontFamily.length > 0
}
