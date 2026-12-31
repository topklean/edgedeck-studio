import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Cross-platform Qt 6 native host entry point (Jalon 5 — no Quickshell dependency).
Window {
    id: hostWin
    width: 1120
    height: 680
    visible: true
    title: "EdgeDeck Studio (Native Qt 6 + Tenor Core)"
    color: "#0c0f18"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 14

        Text {
            text: "EdgeDeck Studio — Hôte natif Qt 6 (sans Quickshell)"
            color: "#f8fafc"
            font.pixelSize: 20
            font.bold: true
        }
        Text {
            text: "Daemon Tenor unifié : " + edgeDeckWsUrl + " · Web/PWA : http://127.0.0.1:47620/deck"
            color: "#94a3b8"
            font.pixelSize: 13
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 12
            color: "#141926"
            border.width: 1
            border.color: "#2a334a"
            Text {
                anchors.centerIn: parent
                text: "Prêt pour Linux, Windows et macOS — connecté à edgedeck-core."
                color: "#cbd5e1"
                font.pixelSize: 14
            }
        }
    }
}
