import QtQuick
import Quickshell
import "lab" as Lab

// Keep the Quickshell import root above the hosts and both plugin directories.
ShellRoot {
    id: root
    readonly property var config: JSON.parse(Quickshell.env("EDGE_LAB") || "null")
    FloatingWindow {
        id: window
        title: root.config ? "EdgeDeck Lab · " + root.config.mode + " · " + root.config.key : "EdgeDeck Lab"
        implicitWidth: root.config ? root.config.width : 1
        implicitHeight: root.config ? root.config.height : 1
        visible: !!root.config
        onClosed: Qt.quit()
        Loader {
            id: surface
            anchors.fill: parent
            focus: true
            active: !!root.config
            sourceComponent: Lab.LabSurface { config: root.config }
        }
        Timer {
            interval: 100
            running: !!surface.item && !!surface.item.view
            onTriggered: {
                console.log("EDGE_LAB_READY")
                if (!root.config.show) Qt.quit()
            }
        }
        Timer {
            interval: 5000
            running: !surface.item || !surface.item.view
            onTriggered: { console.error("EDGE_LAB_LOAD_FAILED"); Qt.quit() }
        }
    }
}
