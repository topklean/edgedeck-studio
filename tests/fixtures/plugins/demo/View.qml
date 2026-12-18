import QtQuick

Item {
    required property var widgetContext
    readonly property string instanceId: widgetContext.wid
    Text {
        anchors.centerIn: parent
        text: "CPU " + (parent.widgetContext.services?.metrics?.cpu ?? "—") + " %"
        color: parent.widgetContext.theme?.accent ?? "transparent"
    }
}
