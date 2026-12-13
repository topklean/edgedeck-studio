import QtQuick
import QtQuick.Controls
import "../design/Tokens.js" as Tokens
import "../design" as Design

// A real Button keeps the historical touch target, keyboard focus and click.
// The caller owns the mute state and action; previews never access PipeWire.
Button {
    id: control
    required property var theme
    property bool muted: false
    readonly property string actionLabel: muted ? "Réactiver le son" : "Couper le son"
    readonly property var iconAppearance: Object.assign({}, theme, {
        iconColor: muted ? "muted" : (theme.iconColor && theme.iconColor !== "original" ? theme.iconColor : "accent")
    })
    implicitWidth: 48; implicitHeight: 28
    padding: 2
    hoverEnabled: true
    Accessible.name: actionLabel
    Accessible.description: muted ? "Son coupé" : "Son actif"
    ToolTip.visible: hovered && enabled
    ToolTip.text: actionLabel
    contentItem: Item {
        Design.EdgeCommandIcon {
            anchors.centerIn: parent
            width: Tokens.iconSizeFor(control.theme,20,Math.min(parent.width,parent.height))
            height: width
            appearance: control.iconAppearance
            source: Qt.resolvedUrl("../pages/icons/"+Tokens.iconPath(control.iconAppearance, control.muted ? "volume-off" : "volume-on"))
            opacity: control.enabled ? 1 : 0.4
        }
    }
    background: Design.EdgeButtonFace {
        appearance: control.theme
        baseRadius: Tokens.buttonRadius
        normalColor: "transparent"
        filledColor: control.theme.panel
        pressedColor: control.theme.border
        pressed: control.down
        focused: control.activeFocus
        strokeColor: control.activeFocus ? control.theme.accent : "transparent"
        outlineColor: control.theme.border
        strokeWidth: control.activeFocus ? 1 : 0
    }
}
