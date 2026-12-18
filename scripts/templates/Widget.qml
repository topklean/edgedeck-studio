import QtQuick

Text {
    required property var widgetContext
    text: widgetContext.kind
    color: widgetContext.theme.text
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
}
