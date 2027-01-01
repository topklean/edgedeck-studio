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

    property string _boundScreenName: ""
    function _applyTargetScreen() {
        if (!panel.screen) return
        const name = String(panel.screen.name || "")
        if (panel.visible && name && name === _boundScreenName) return
        _boundScreenName = name
        Quickshell.bindWindowToScreen(panel, panel.screen, true)
    }
    onScreenChanged: Qt.callLater(_applyTargetScreen)
    Component.onCompleted: Qt.callLater(_applyTargetScreen)
}
