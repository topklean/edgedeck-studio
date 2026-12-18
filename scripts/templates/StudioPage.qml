import QtQuick

Text {
    required property var studioContext
    text: studioContext.tabId
    color: studioContext.colors.text
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
}
