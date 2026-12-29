import QtQuick
import QtQuick.Controls

// Harmonized Design System tooltip respecting global UI scale (Studio win.uiScale or Deck zoom).
ToolTip {
    id: tip
    required property var palette
    property real uiScale: 1.0
    readonly property real _s: Math.max(0.75, Math.min(2.5, Number.isFinite(uiScale) && uiScale > 0 ? uiScale : 1.0))
    readonly property color _bg: palette && (palette.surface || palette.panel) ? (palette.surface || palette.panel) : "#141925"
    readonly property color _accent: palette && palette.accent ? palette.accent : "#7c6bff"
    readonly property color _text: palette && palette.text ? palette.text : "#eef2f8"

    delay: 280
    padding: 0
    background: Rectangle {
        color: tip._bg
        border.width: 1
        border.color: Qt.rgba(Qt.color(tip._accent).r, Qt.color(tip._accent).g, Qt.color(tip._accent).b, 0.72)
        radius: Math.max(6, Math.round(7 * tip._s))
    }
    contentItem: Text {
        leftPadding: Math.round(10 * tip._s)
        rightPadding: Math.round(10 * tip._s)
        topPadding: Math.round(6 * tip._s)
        bottomPadding: Math.round(6 * tip._s)
        text: tip.text
        color: tip._text
        font.pixelSize: Math.max(12, Math.round(13 * tip._s))
        font.bold: true
        textFormat: Text.PlainText
    }
}
