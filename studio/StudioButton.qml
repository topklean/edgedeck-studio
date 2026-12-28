import QtQuick
import QtQuick.Controls
import "StudioPalette.js" as StudioPalette

Button {
    id: control
    readonly property var editorColors: StudioPalette.forItem(control)
    property bool primary: false
    implicitWidth: Math.max(34, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(34, implicitContentHeight + topPadding + bottomPadding)
    leftPadding:12; rightPadding:12; topPadding:6; bottomPadding:6
    hoverEnabled:true
    font.pixelSize:13
    font.bold: primary || highlighted || checked
    contentItem:Text {
        text:control.text; font:control.font
        color:!control.enabled ? control.editorColors.disabled
            : control.primary ? control.editorColors.onAccent
            : (control.highlighted || control.checked) ? control.editorColors.accentText : control.editorColors.text
        horizontalAlignment:Text.AlignHCenter; verticalAlignment:Text.AlignVCenter
        elide:Text.ElideRight; textFormat:Text.PlainText
    }
    background: StudioControlBackground {
        owner: control
        ink: control.editorColors
        selected: control.highlighted || control.checked
        color: control.primary
            ? (control.down ? control.editorColors.pressed : control.editorColors.accent)
            : StudioPalette.controlFill(control.editorColors, control.enabled, control.down, control.highlighted || control.checked, control.hovered, false)
        border.color: control.visualFocus ? control.editorColors.focus
            : (control.primary || control.highlighted || control.checked) && control.enabled ? control.editorColors.accent
            : control.editorColors.border
        opacity: control.primary && !control.enabled ? 0.5 : (control.primary && control.hovered && !control.down ? 0.92 : 1.0)
    }
}
