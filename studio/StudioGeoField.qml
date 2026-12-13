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
    Layout.fillWidth: true
    Text { text: field.caption; color: field.editorColors.text; Layout.fillWidth: true; font.pixelSize: 13 }
    StudioPropertyInput {
        win: field.win
        roleName: field.roleName; numeric: true; low: field.low; high: field.high
        Layout.preferredWidth: 100; Layout.preferredHeight: 34
        Accessible.name: field.caption
    }
}
