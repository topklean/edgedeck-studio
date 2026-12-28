import QtQuick
import "StudioPalette.js" as StudioPalette
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: field
    readonly property var editorColors: StudioPalette.forItem(field)
    required property var win
    property string caption
    property string roleName
    property int low: 0
    property int high: 64
    property bool compact: false
    Layout.fillWidth: true
    spacing: compact ? 6 : 8
    Text {
        text: field.caption
        color: field.compact ? field.editorColors.muted : field.editorColors.text
        Layout.fillWidth: !field.compact
        Layout.preferredWidth: field.compact ? 18 : -1
        font.pixelSize: 12
        font.bold: field.compact
        textFormat: Text.PlainText
    }
    StudioPropertyInput {
        win: field.win
        roleName: field.roleName; numeric: true; low: field.low; high: field.high
        Layout.fillWidth: field.compact
        Layout.preferredWidth: field.compact ? 64 : 100
        Layout.preferredHeight: 32
        Accessible.name: field.caption
    }
}
