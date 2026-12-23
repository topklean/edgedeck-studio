import QtQuick
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design
Design.EdgeSurface {
    id: tile
    required property var theme
    property bool frameless: false
    property string label: ""
    property string value: "—"
    property string detail: ""
    property real fraction: -1
    property int valueSize: 24
    property string titleVAlign: ""
    property bool showTitle: true
    property var history: []
    radius: frameless ? Tokens.widgetRadius : Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height); color: frameless ? theme.panel : Tokens.widgetFill(theme, theme.panel, false); border.color: theme.border; border.width: Tokens.widgetBorder(theme, 1, frameless); clip: true
    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: tile.border.width
        radius: Math.max(0, tile.radius - tile.border.width)
        ColumnLayout {
            anchors.fill: parent; anchors.margins: Math.min(10, tile.height/10); spacing: 3
        Text { Layout.fillWidth: true; visible: tile.showTitle && tile.label.length > 0; text: tile.label; color: tile.theme.accent; font.pixelSize: 13; font.bold: true; textFormat: Text.PlainText; elide: Text.ElideRight }
        Text { Layout.fillWidth: true; Layout.fillHeight: true; text: tile.value; color: tile.theme.text; font.pixelSize: tile.valueSize; fontSizeMode: Text.Fit; minimumPixelSize: 9; font.bold: true; textFormat: Text.PlainText; wrapMode: Text.Wrap; verticalAlignment: tile.titleVAlign === "top" ? Text.AlignTop : tile.titleVAlign === "bottom" ? Text.AlignBottom : Text.AlignVCenter }
        Text { Layout.fillWidth: true; visible: tile.detail.length>0 && tile.height>75; text: tile.detail; color: tile.theme.muted; font.pixelSize: 11; textFormat: Text.PlainText; elide: Text.ElideRight }
        Design.EdgeSliderTrack { visible: tile.fraction>=0; Layout.fillWidth: true; Layout.preferredHeight: 5; radius: Tokens.familyRadius(tile.theme, "sliderShape", Tokens.progressRadius, width, height); color: tile.theme.surface
            fraction: Math.max(0,Math.min(1,tile.fraction)); fillColor: tile.theme.accent
        }
        Item { Layout.fillWidth: true; Layout.preferredHeight: Math.min(25,tile.height/5); visible: tile.history.length>1 && tile.height>100
            Row { anchors.fill: parent; spacing: 1
                Repeater { model: tile.history
                    Rectangle { required property var modelData; width: Math.max(0,(parent.width-(tile.history.length-1))/tile.history.length); height: Math.max(1,parent.height*Math.min(1,Math.max(0,modelData/100))); y: parent.height-height; color: tile.theme.accent; opacity: .7 }
                }
            }
        }
        }
    }
}
