import QtQuick
import Quickshell

Window {
    id: panel
    property var screen: null
    readonly property PanelAnchors anchors: PanelAnchors {}
    property int exclusionMode: 0
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "#090b10"
    visible: false
    width: (screen && typeof screen.width === "number" && screen.width > 0) ? screen.width : 1280
    height: (screen && typeof screen.height === "number" && screen.height > 0) ? screen.height : 720

    function _applyTargetScreen() {
        if (panel.screen) Quickshell.bindWindowToScreen(panel, panel.screen, true)
    }
    onScreenChanged: _applyTargetScreen()
    Component.onCompleted: Qt.callLater(_applyTargetScreen)
}
