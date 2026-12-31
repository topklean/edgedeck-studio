import QtQuick

Window {
    id: win
    property size minimumSize: Qt.size(640, 480)
    property var screen: null
    property int implicitWidth: 1400
    property int implicitHeight: 850
    width: implicitWidth
    height: implicitHeight
    minimumWidth: minimumSize.width
    minimumHeight: minimumSize.height
    signal closed()

    onClosing: close => {
        closed()
    }
}
