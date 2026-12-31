import QtQuick

Window {
    id: panel
    property var screen: null
    readonly property PanelAnchors anchors: PanelAnchors {}
    property int exclusionMode: 0
    flags: Qt.Window | Qt.FramelessWindowHint
    visible: true
    x: (screen && typeof screen.x === "number") ? screen.x : 0
    y: (screen && typeof screen.y === "number") ? screen.y : 0
    width: (screen && typeof screen.width === "number" && screen.width > 0) ? screen.width : 1280
    height: (screen && typeof screen.height === "number" && screen.height > 0) ? screen.height : 720
}
