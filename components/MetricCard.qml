import QtQuick
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
Rectangle {
    id: card
    property var theme
    function shade(original,role) { return Tokens.shade(theme, original, role) }
    property string label: ""
    property string value: "—"
    property string detail: ""
    property color accent: card.shade("#63e6e2","accent")
    property real fraction: -1
    property var history: []
    property real historyMax: 100
    radius: Tokens.cardRadius; color: card.shade("#121c2c","panel"); border.color: card.shade("#26364d","border")
    ColumnLayout {
        anchors.fill: parent; anchors.margins: 15; spacing: 6
        Text { text: card.label; color: card.accent; font.pixelSize: 14; font.bold: true; font.letterSpacing: 1 }
        Text { text: card.value; color: card.shade("#f1f6ff","text"); font.pixelSize: 35; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
        Text { text: card.detail; color: card.shade("#9baec8","muted"); font.pixelSize: 13; Layout.fillWidth: true; elide: Text.ElideRight }
        Item { Layout.fillHeight: true }
        Rectangle {
            visible: card.fraction >= 0; Layout.fillWidth: true; Layout.preferredHeight: 7
            radius: 4; color: card.shade("#26364d","border")
            Rectangle { width: parent.width * Math.max(0,Math.min(1,card.fraction)); height: parent.height; radius: 4; color: card.accent }
        }
        Item {
            visible: card.history.length > 0; Layout.fillWidth: true; Layout.preferredHeight: 38
            Row {
                anchors.fill: parent; spacing: 2
                Repeater {
                    model: card.history
                    Rectangle {
                        required property var modelData
                        width: Math.max(1,(parent.width-2*(card.history.length-1))/Math.max(1,card.history.length))
                        height: Math.max(2,parent.height * Math.min(1,modelData/Math.max(1,card.historyMax)))
                        y: parent.height-height; color: card.accent; radius: 1; opacity: 0.75
                    }
                }
            }
        }
    }
}
