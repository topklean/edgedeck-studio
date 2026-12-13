import QtQuick
import "Tokens.js" as Tokens

// Visual only; no gesture handler. Supports horizontal and vertical fills.
EdgeSurface {
    id: track
    property real fraction: 0
    property bool vertical: false
    property bool consoleTrack: false
    property bool softFill: false
    property bool audioFace: false
    // Audio faces only; horizontal metric tracks keep their original fill.
    Gradient {
        id: softGradient
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Qt.darker(track.fillColor, 1.18) }
        GradientStop { position: .5; color: Qt.lighter(track.fillColor, 1.08) }
        GradientStop { position: 1; color: Qt.darker(track.fillColor, 1.08) }
    }
    property color fillColor: "transparent"
    radius: Tokens.audioTrackRadius
    Rectangle {
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        width: track.vertical ? parent.width : parent.width * track.fraction
        visible: !track.consoleTrack
        height: track.vertical ? parent.height * track.fraction : parent.height
        radius: track.radius
        color: track.fillColor
        gradient: track.softFill ? softGradient : null
    }
    Rectangle {
        visible: track.consoleTrack && track.vertical
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: track.audioFace ? parent.width : parent.width / 2
        height: parent.height * track.fraction
        color: track.fillColor
        opacity: .7
        radius: width / 2
    }
    Repeater {
        model: track.consoleTrack && track.vertical ? 11 : 0
        Item {
            required property int index
            x: track.width / 2
            y: index * track.height / 10
            width: 0; height: 0
            Rectangle {
                x: -22; y: -.4
                width: index % 5 === 0 ? 9 : 5; height: .8
                color: "#58687c"; opacity: track.audioFace ? .6 : 1
            }
            Rectangle {
                x: index % 5 === 0 ? 13 : 17; y: -.4
                width: index % 5 === 0 ? 9 : 5; height: .8
                color: "#58687c"; opacity: track.audioFace ? .6 : 1
            }
        }
    }
}
