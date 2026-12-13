import QtQuick
import QtQuick.Controls
import "StudioPalette.js" as StudioPalette

Button {
    id: nav
    readonly property var editorColors: StudioPalette.forItem(nav)
    implicitHeight: 36
    hoverEnabled: true
    property bool selected: false
    // selected is bound to the owning selection; clicks do not toggle it locally.
    font.pixelSize: 13
    leftPadding: 12; rightPadding: 6
    contentItem: Text {
        text: nav.text; font: nav.font
        color: !nav.enabled ? nav.editorColors.disabled : nav.selected ? nav.editorColors.accentText : nav.editorColors.text
        verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight; textFormat:Text.PlainText
    }
    background: StudioControlBackground {
        owner: nav
        ink: nav.editorColors
        flat: true
        selected: nav.selected
        Rectangle { visible:nav.selected; width:3; height:parent.height-10; radius:1.5; anchors.verticalCenter:parent.verticalCenter; color:nav.editorColors.accent }
    }
}
