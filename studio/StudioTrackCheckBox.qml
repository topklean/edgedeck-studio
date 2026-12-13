import QtQuick
import QtQuick.Controls
import "../design/Tokens.js" as Tokens
import "StudioPalette.js" as StudioPalette

// In the scaled Studio canvas: logical dimensions, not multiplied by zoom.
// Keep native CheckBox input, focus, accessibility and toggled semantics.
CheckBox {
    id: control
    readonly property var editorColors: StudioPalette.forItem(control)
    implicitHeight: Math.max(Tokens.studioTrackRowHeight,
                             implicitContentHeight + topPadding + bottomPadding,
                             implicitIndicatorHeight + topPadding + bottomPadding)
    leftPadding: 8; rightPadding: 8; topPadding: 7; bottomPadding: 7
    spacing: 10
    hoverEnabled: true
    font.pixelSize: Tokens.studioTrackFont
    indicator: Rectangle {
        objectName: "trackIndicator"
        implicitWidth: Tokens.studioTrackIndicatorSize
        implicitHeight: Tokens.studioTrackIndicatorSize
        x: control.leftPadding
        y: (control.height - height) / 2
        radius: 5
        color: control.checked ? control.editorColors.accent : control.editorColors.bg
        border.color: control.checked || control.visualFocus ? control.editorColors.accent : control.editorColors.muted
        opacity: control.enabled ? 1 : .55
        Text {
            anchors.centerIn: parent
            text: "✓"
            font.pixelSize: 18; font.bold: true
            color: control.editorColors.onAccent
            visible: control.checked
        }
    }
    contentItem: Text {
        text: control.text; font: control.font
        leftPadding: control.indicator.width + control.spacing
        color: control.enabled ? control.editorColors.text : control.editorColors.disabled
        textFormat: Text.PlainText
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
    background: StudioControlBackground {
        owner: control
        ink: control.editorColors
        flat: true
        selected: control.checked
        outlined: control.checked
    }
}
