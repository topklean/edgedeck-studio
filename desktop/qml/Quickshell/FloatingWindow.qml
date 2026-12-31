import QtQuick
import Quickshell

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

    function _applyTargetScreen() {
        if (win.screen) Quickshell.bindWindowToScreen(win, win.screen, false)
    }
    onScreenChanged: _applyTargetScreen()
    Component.onCompleted: Qt.callLater(_applyTargetScreen)

    onClosing: close => {
        close.accepted = false
        closed()
    }
}
