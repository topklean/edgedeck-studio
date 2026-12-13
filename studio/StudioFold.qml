import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

ColumnLayout {
    id: section
    readonly property var editorColors: StudioPalette.forItem(section)
    property string title: ""
    property bool expanded: true
    default property alias fields: body.data
    Layout.fillWidth:true; spacing:6
    Rectangle { Layout.fillWidth:true; height:1; color:section.editorColors.border }
    Button {
        id: disclosure
        Layout.fillWidth:true; implicitHeight:34; hoverEnabled:true
        text:section.title
        Accessible.name:section.title + (section.expanded ? " — replier" : " — déplier")
        onClicked:section.expanded=!section.expanded
        contentItem:RowLayout {
            Text { Layout.fillWidth:true; text:section.title; font.pixelSize:13; font.bold:true; color:disclosure.enabled ? section.editorColors.text : section.editorColors.disabled; elide:Text.ElideRight }
            Text { text:section.expanded?"⌄":"›"; color:section.editorColors.muted; font.pixelSize:17 }
        }
        background: StudioControlBackground {
            owner: disclosure
            ink: section.editorColors
            flat: true
        }
    }
    ColumnLayout {
        id: body
        Layout.fillWidth:true; visible:section.expanded; spacing:7
    }
}
