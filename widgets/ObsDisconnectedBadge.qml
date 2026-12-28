import QtQuick
import QtQuick.Effects

// Visual-only desaturated badge shown over OBS Deck tiles when OBS is offline.
Rectangle {
    id: badge
    objectName: "obsDisconnectedBadge"
    required property var theme
    property var i18n: null
    property bool compact: false
    property bool onImage: false
    property bool showLabel: !compact
    property string text: (i18n && typeof i18n.t === "function") ? i18n.t("widget.obs.disconnected", null, "Déconnecté") : "Déconnecté"
    readonly property color inkColor: onImage ? "#eef2f7" : theme.text

    enabled: false
    height: compact ? 20 : 21
    width: Math.max(height, contentRow.implicitWidth + (compact || !showLabel ? 8 : 12))
    radius: height / 2
    color: onImage ? "#cc151920" : theme.surface
    border.width: 1
    border.color: onImage ? "#73ffffff" : theme.border
    opacity: 0.90
    layer.enabled: true
    layer.smooth: true
    layer.effect: MultiEffect {
        saturation: -1.0
        autoPaddingEnabled: false
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 4

        Image {
            objectName: "obsDisconnectedIcon"
            width: badge.compact ? 11 : 12
            height: width
            anchors.verticalCenter: parent.verticalCenter
            source: Qt.resolvedUrl("icons/obs/disconnected.svg")
            sourceSize: Qt.size(24, 24)
            fillMode: Image.PreserveAspectFit
            smooth: true
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1
                colorizationColor: badge.inkColor
                autoPaddingEnabled: false
            }
        }

        Text {
            objectName: "obsDisconnectedLabel"
            visible: badge.showLabel && badge.text.length > 0
            anchors.verticalCenter: parent.verticalCenter
            text: badge.text
            color: badge.inkColor
            font.pixelSize: 10
            font.bold: true
            textFormat: Text.PlainText
        }
    }
}
