import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design/Tokens.js" as Tokens
import "../../design" as Design

Button {
    id: iconControl
    required property var page
    property string glyph: "play"
    property bool selectedMode: false
    implicitWidth: Tokens.iconButtonSize
    implicitHeight: Tokens.iconButtonSize
    padding: Math.min(4, width / 10)
    Accessible.name: text
    hoverEnabled: true
    ToolTip.visible: hovered && !down
    ToolTip.delay: 650
    ToolTip.text: text
    contentItem: Item {
        Design.EdgeCommandIcon {
            appearance: page.theme
            anchors.centerIn: parent
            width: Tokens.iconSizeFor(page.theme, Tokens.iconSize, Math.min(parent.width,parent.height)); height: width
            source: page.iconSource(iconControl.glyph)
            opacity: iconControl.enabled ? 1 : 0.4
        }
    }
    background: Design.EdgeButtonFace {
        appearance: page.theme
        baseRadius: Tokens.buttonRadius
        pressed: iconControl.down
        selected: iconControl.selectedMode
        pressedColor: page.shade("#334762","border")
        selectedColor: page.shade("#23454e","surface")
        normalColor: "transparent"
        filledColor: page.shade("#253248","surface")
        focused: iconControl.activeFocus
        strokeColor: page.shade("#63e6e2","accent")
        outlineColor: page.shade("#40516a","border")
        strokeWidth: iconControl.activeFocus ? 1 : 0
    }
}
