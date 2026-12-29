import QtQuick

// Quick A-Z alphabetical jump rail + floating drag loupe bubble.
Item {
    id: azRoot
    required property var host

    visible: host.showAzRail
    anchors.fill: parent
    z: 6

    Rectangle {
        id: azIndexRail
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: 18
        radius: 9
        color: azRailArea.containsMouse || azRailArea.pressed
            ? Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.85)
            : Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.42)
        border.width: 1
        border.color: azRailArea.pressed ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)

        Column {
            anchors.fill: parent
            anchors.topMargin: 2; anchors.bottomMargin: 2
            Repeater {
                model: host.azLetters
                delegate: Item {
                    required property string modelData
                    width: azIndexRail.width
                    height: Math.max(8, (azIndexRail.height - 4) / host.azLetters.length)
                    readonly property bool isSelected: host._azDragLetter === modelData || (!host._azDragLetter && host.activeWindowLetter === modelData)
                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        color: isSelected ? host.theme.accent : host.theme.muted
                        font.pixelSize: azIndexRail.height < 230 ? 8 : 9
                        font.bold: isSelected
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        MouseArea {
            id: azRailArea
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: Qt.PointingHandCursor
            function letterAtY(py) {
                const ratio = Math.max(0, Math.min(0.9999, py / Math.max(1, height)))
                const idx = Math.floor(ratio * host.azLetters.length)
                return host.azLetters[Math.max(0, Math.min(host.azLetters.length - 1, idx))]
            }
            onPressed: mouse => { host._azDragLetter = letterAtY(mouse.y) }
            onPositionChanged: mouse => { if (pressed) host._azDragLetter = letterAtY(mouse.y) }
            onReleased: {
                const chosen = host._azDragLetter
                host._azDragLetter = ""
                if (chosen) host.jumpToLetterAction(chosen)
            }
            onCanceled: host._azDragLetter = ""
        }
    }

    Rectangle {
        id: azLoupeBubble
        visible: host._azDragLetter.length > 0
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: azIndexRail.left
        anchors.rightMargin: 10
        width: 44; height: 44; radius: 22
        z: 3
        color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.94)
        border.width: 2
        border.color: host.theme.accent
        Text {
            anchors.centerIn: parent
            text: host._azDragLetter
            color: host.theme.accent
            font.pixelSize: 20
            font.bold: true
            textFormat: Text.PlainText
        }
    }
}
