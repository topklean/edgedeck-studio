import QtQuick
import "../design/Tokens.js" as Tokens

// Purely decorative, theme-aware double edge. No gesture or layout ownership.
Item {
    id: rim
    required property var theme
    property real corner: Tokens.rimRadius
    property int thickness: Tokens.rimThickness
    property color fillColor: "transparent"
    property bool pressed: false
    enabled: false

    Rectangle {
        anchors.fill: parent
        radius: rim.corner
        antialiasing: true
        color: rim.fillColor
        border.width: rim.thickness
        border.color: Qt.darker(rim.theme.border, rim.pressed ? 1.65 : 1.4)
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: rim.thickness
        radius: Math.max(0, rim.corner-rim.thickness)
        antialiasing: true
        color: "transparent"
        border.width: Tokens.borderWidth
        border.color: Qt.lighter(rim.theme.border, rim.pressed ? 1.0 : 1.26)
    }
}
