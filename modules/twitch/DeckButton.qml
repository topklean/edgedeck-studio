import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design/Tokens.js" as Tokens
import "../../design" as Design

Button {
    id: control
    required property var page
    property bool selectedMode: false
    property real faceOpacity: 1
    readonly property color faceTone: page.shade("#253248","surface")
    readonly property color translucentFace: Qt.rgba(faceTone.r, faceTone.g, faceTone.b, faceTone.a * faceOpacity)
    implicitHeight: page.controlHeight
    implicitWidth: Math.max(50, caption.implicitWidth + 16)
    font.pixelSize: 12
    padding: 5
    contentItem: Text {
        id: caption
        text: control.text; font: control.font
        color: control.selectedMode ? page.shade("#091019","bg") : page.shade("#e2edf9","text")
        opacity: control.enabled ? 1 : 0.45
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: Design.EdgeButtonFace {
        appearance: page.theme
        baseRadius: Tokens.compactRadius
        selected: control.selectedMode
        pressed: control.down
        selectedFirst: true
        selectedColor: page.shade("#63e6e2","accent")
        pressedColor: page.shade("#334762","border")
        normalColor: control.translucentFace
        filledColor: control.translucentFace
        focused: control.activeFocus
        strokeWidth: 1
        strokeColor: control.activeFocus ? page.shade("#63e6e2","accent") : page.shade("#40516a","border")
        outlineColor: page.shade("#40516a","border")
    }
}
