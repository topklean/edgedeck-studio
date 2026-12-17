import QtQuick

Item {
    required property var widgetContext
    readonly property string instanceId: widgetContext.wid
}
