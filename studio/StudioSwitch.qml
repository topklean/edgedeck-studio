import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

// Native Switch owns all keyboard, pointer, focus and toggle semantics.
Switch {
    id: control
    readonly property var editorColors: StudioPalette.forItem(control)
    Layout.fillWidth:true
    implicitHeight:Math.max(34,implicitContentHeight+topPadding+bottomPadding)
    leftPadding:2; rightPadding:2; topPadding:5; bottomPadding:5
    spacing:12; hoverEnabled:true; font.pixelSize:14
    indicator:Rectangle {
        implicitWidth:38; implicitHeight:22
        x:control.width-control.rightPadding-width
        y:control.topPadding+(control.availableHeight-height)/2
        radius:height/2
        color:control.checked ? control.editorColors.accent : StudioPalette.controlFill(control.editorColors, control.enabled, control.down, false, control.hovered, false)
        border.width:control.visualFocus ? 2 : 1
        border.color:control.visualFocus ? (control.checked ? control.editorColors.onAccent : control.editorColors.focus) : control.editorColors.border
        opacity:control.enabled?1:.55
        Rectangle {
            width:16; height:16; radius:8; anchors.verticalCenter:parent.verticalCenter
            x:control.checked?parent.width-width-3:3
            color:control.checked?control.editorColors.onAccent:control.editorColors.muted
        }
    }
    contentItem:Text {
        text:control.text; font:control.font; textFormat:Text.PlainText
        rightPadding:control.indicator.width+control.spacing
        color:control.enabled ? control.editorColors.text : control.editorColors.disabled
        verticalAlignment:Text.AlignVCenter; wrapMode:Text.WordWrap
    }
}
