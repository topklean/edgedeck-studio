import QtQuick
import QtQuick.Controls
import "StudioPalette.js" as StudioPalette

Button {
    id: control
    readonly property var editorColors: StudioPalette.forItem(control)
    implicitWidth: Math.max(34, implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(34, implicitContentHeight + topPadding + bottomPadding)
    leftPadding:10; rightPadding:10; topPadding:6; bottomPadding:6
    hoverEnabled:true
    font.pixelSize:13
    contentItem:Text {
        text:control.text; font:control.font
        color:!control.enabled ? control.editorColors.disabled : control.highlighted || control.checked ? control.editorColors.accentText : control.editorColors.text
        horizontalAlignment:Text.AlignHCenter; verticalAlignment:Text.AlignVCenter
        elide:Text.ElideRight; textFormat:Text.PlainText
    }
    background: StudioControlBackground {
        owner: control
        ink: control.editorColors
        selected: control.highlighted || control.checked
    }
}
