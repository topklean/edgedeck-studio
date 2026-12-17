import QtQuick

Item {
    required property var studioContext
    property string draft: ""
    Text {
        anchors.centerIn: parent
        text: "Exemple M03 · " + parent.studioContext.tabId
        color: parent.studioContext.colors.text
    }
}
