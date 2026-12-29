import QtQuick
import QtQuick.Controls
import "../../design" as Design

// Modern circular/ghost media transport button for the music player.
Button {
    id: mbtn
    required property var theme
    property bool isPlaying: false
    property string variant: "ghost" // "primary" | "subtle" | "ghost"
    property bool activeState: false
    property int btnSize: 32
    property string tip: ""
    readonly property string effectiveTip: tip.length > 0 ? tip : (Accessible.name || "")
    readonly property color accentCol: theme.accent
    readonly property color surfaceCol: theme.surface
    readonly property color borderCol: theme.border
    readonly property color textCol: theme.text
    implicitWidth: btnSize
    implicitHeight: btnSize
    padding: 0
    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    background: Item {
        Rectangle {
            visible: mbtn.variant === "primary" && (mbtn.hovered || mbtn.isPlaying)
            anchors.centerIn: parent
            width: parent.width + 6
            height: parent.height + 6
            radius: width / 2
            color: mbtn.accentCol
            opacity: mbtn.down ? 0.28 : 0.16
        }
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: mbtn.variant === "primary"
                ? (mbtn.down ? Qt.darker(mbtn.accentCol, 1.16) : mbtn.hovered ? Qt.lighter(mbtn.accentCol, 1.07) : mbtn.accentCol)
                : mbtn.variant === "subtle"
                    ? (mbtn.down ? Qt.rgba(mbtn.accentCol.r, mbtn.accentCol.g, mbtn.accentCol.b, 0.24)
                       : mbtn.hovered ? Qt.rgba(mbtn.accentCol.r, mbtn.accentCol.g, mbtn.accentCol.b, 0.14)
                       : Qt.rgba(mbtn.surfaceCol.r, mbtn.surfaceCol.g, mbtn.surfaceCol.b, 0.85))
                    : (mbtn.down ? Qt.rgba(mbtn.accentCol.r, mbtn.accentCol.g, mbtn.accentCol.b, 0.22)
                       : mbtn.activeState ? Qt.rgba(mbtn.accentCol.r, mbtn.accentCol.g, mbtn.accentCol.b, 0.16)
                       : mbtn.hovered ? Qt.rgba(mbtn.textCol.r, mbtn.textCol.g, mbtn.textCol.b, 0.09)
                       : "transparent")
            border.width: mbtn.variant === "primary" ? 0 : (mbtn.hovered || mbtn.activeState || mbtn.variant === "subtle" ? 1 : 0)
            border.color: (mbtn.hovered || mbtn.activeState)
                ? Qt.rgba(mbtn.accentCol.r, mbtn.accentCol.g, mbtn.accentCol.b, mbtn.hovered ? 0.72 : 0.45)
                : Qt.rgba(mbtn.borderCol.r, mbtn.borderCol.g, mbtn.borderCol.b, 0.65)
            scale: mbtn.down ? 0.93 : 1.0
            Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        }
        Rectangle {
            visible: mbtn.variant === "ghost" && mbtn.activeState
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            width: 4; height: 4; radius: 2
            color: mbtn.theme.accent
        }
    }
    Design.EdgeToolTip {
        palette: mbtn.theme
        uiScale: 1.05
        visible: mbtn.hovered && mbtn.enabled && mbtn.effectiveTip.length > 0
        delay: 300
        text: mbtn.effectiveTip
    }
}
