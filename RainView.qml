import QtQuick

// The rain, dressed by RainSettings.qml (the service's or the panel's), so
// the background, the screensaver and the panel's preview all draw it with
// the same font, size, speed and colors.
MatrixScreen {
  required property var rain

  display: rain.config
  scheme: rain.scheme
  frameRate: rain.config.frameRate
  fontFamily: rain.fontFamily
  fontPixelSize: rain.fontPixelSize
}
