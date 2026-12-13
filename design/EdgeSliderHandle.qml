import QtQuick
import "Tokens.js" as Tokens

// Fader knob appearance only. Caller owns the position and hit target.
EdgeSurface {
    id: handle
    property color markColor: "transparent"
    property string handleStyle: "original"
    property color accentColor: markColor
    readonly property bool proFace: Tokens.audioProStyle(handleStyle)
    readonly property bool softFace: handleStyle === "soft-b"
    readonly property bool consoleFace: handleStyle === "console"
    readonly property bool metalFace: handleStyle === "metal"
    readonly property bool rubberFace: handleStyle === "rubber"
    readonly property bool styledFace: consoleFace || metalFace || rubberFace
    width: Tokens.audioFaderHandleWidth(handleStyle, height)
    height: Tokens.audioFaderHandleHeight(handleStyle, Tokens.audioProHandleHeight / 0.6)
    border.width: 0
    radius: Tokens.audioHandleRadius
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, handle.radius-1)
        visible: handle.styledFace
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(handle.color, handle.metalFace ? 1.65 : handle.rubberFace ? 1.08 : 1.35) }
            GradientStop { position: 0.26; color: Qt.lighter(handle.color, handle.metalFace ? 1.25 : 1.04) }
            GradientStop { position: 0.72; color: Qt.darker(handle.color, handle.rubberFace ? 1.28 : 1.10) }
            GradientStop { position: 1; color: Qt.darker(handle.color, handle.metalFace ? 1.65 : handle.rubberFace ? 1.25 : 1.55) }
        }
        border.width: 0
    }
    // Grip grooves, deliberately inside the unchanged 34 x 20 px face.
    Repeater {
        model: handle.rubberFace ? 3 : handle.consoleFace ? 2 : 0
        Rectangle {
            required property int index
            anchors.horizontalCenter: parent.horizontalCenter
            y: handle.rubberFace ? handle.height/2 - 5 + index*4 : handle.height/2 - 5 + index*8
            width: handle.rubberFace ? 20 : 24
            height: 1
            color: Qt.darker(handle.color, 1.18)
        }
    }
    Rectangle {
        visible: !handle.proFace && !handle.softFace
        anchors.centerIn: parent
        width: handle.consoleFace ? 26 : handle.metalFace ? 24 : 18
        height: 2
        color: handle.markColor
    }
    Rectangle {
        anchors.fill: parent
        visible: handle.softFace
        radius: handle.radius
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.lighter(handle.color, 1.25) }
            GradientStop { position: 1; color: Qt.darker(handle.color, 1.12) }
        }
        Column {
            anchors.centerIn: parent; spacing: 3
            Repeater {
                model: 2
                Rectangle { width: Math.min(14, handle.width * .55); height: 1.5; radius: .75; color: handle.accentColor }
            }
        }
    }
    Image {
        anchors.fill: parent
        visible: handle.proFace
        source: handle.proFace ? Qt.resolvedUrl("faders/" + handle.handleStyle + ".svg") : ""
        fillMode: Image.PreserveAspectFit
        sourceSize.width: Math.max(1, Math.ceil(width * 3))
        sourceSize.height: Math.max(1, Math.ceil(height * 3))
    }
    Rectangle {
        // SVG face is fixed; Precision alone uses the current theme accent.
        visible: handle.handleStyle === "precision"
        anchors.centerIn: parent
        width: handle.width * 24 / Tokens.audioProHandleWidth
        height: handle.height * 2 / Tokens.audioProHandleHeight
        radius: height / 2
        color: handle.accentColor
    }
}
