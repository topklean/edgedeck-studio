import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design

Rectangle {
    id: tile
    required property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property var obs: ({})
    property string label: ""
    property int valueSize: 24
    property bool frameless: false
    property bool preview: false

    readonly property var sourceData: preview
        ? ({status:"live", obs_connected:true, streaming:true, reconnecting:false, bitrate_kbps:6000, fps:60.0, dropped_frames:0, total_frames:3600, duration_ms:5050000, message:tile.tr("widget.obs.streamPreview", null, "Aperçu OBS WebSocket")})
        : (obs || ({}))
    readonly property string statusKey: typeof sourceData.status === "string" ? sourceData.status : "disconnected"
    readonly property bool isLive: statusKey === "live"
    readonly property bool isReconnecting: statusKey === "reconnecting"
    readonly property bool obsConnected: sourceData.obs_connected === true
    readonly property bool obsDisconnected: !preview && !obsConnected
    readonly property bool compact: width < 240 || height < 105
    readonly property bool showFooter: height >= 115

    readonly property string stateLabel: isLive ? tile.tr("widget.obs.connected", null, "Connecté") : isReconnecting ? tile.tr("widget.obs.reconnecting", null, "Reconnexion") : tile.tr("widget.obs.disconnected", null, "Déconnecté")
    readonly property color stateColor: isLive ? Tokens.liveColor : isReconnecting ? "#f6c453" : (statusKey === "auth_error" || statusKey === "error" ? "#ff7979" : theme.muted)

    function formatBitrate(kbps) {
        if (typeof kbps !== "number" || !isFinite(kbps) || kbps < 0) return "—"
        return Math.round(kbps) + " kbps"
    }
    function formatFps(fps) {
        if (typeof fps !== "number" || !isFinite(fps) || fps < 0) return "—"
        const rounded = Math.round(fps * 10) / 10
        return (Math.abs(rounded - Math.round(rounded)) < 0.05 ? String(Math.round(rounded)) : rounded.toFixed(1)) + " FPS"
    }
    function formatDuration(ms) {
        if (typeof ms !== "number" || !isFinite(ms) || ms < 0) return ""
        const totalSec = Math.floor(ms / 1000)
        const h = Math.floor(totalSec / 3600)
        const m = Math.floor((totalSec % 3600) / 60)
        const s = totalSec % 60
        return String(h).padStart(2, "0") + ":" + String(m).padStart(2, "0") + ":" + String(s).padStart(2, "0")
    }
    readonly property string bitrateText: isLive || isReconnecting ? formatBitrate(sourceData.bitrate_kbps) : "—"
    readonly property string fpsText: obsConnected ? formatFps(sourceData.fps) : "—"
    readonly property string footerText: {
        if (preview) return tile.tr("widget.obs.streamPreview", null, "Aperçu OBS WebSocket")
        if (isLive) {
            const parts = []
            const dur = formatDuration(sourceData.duration_ms)
            if (dur) parts.push(dur)
            if (typeof sourceData.dropped_frames === "number" && isFinite(sourceData.dropped_frames))
                parts.push(tile.tr("widget.obs.dropped", { count: Math.round(sourceData.dropped_frames) }, "Perdues : " + Math.round(sourceData.dropped_frames)))
            return parts.length ? parts.join(" · ") : (sourceData.message || tile.tr("widget.obs.liveDefault", null, "OBS Studio · En direct"))
        }
        return typeof sourceData.message === "string" && sourceData.message.length > 0 ? sourceData.message : tile.tr("widget.obs.offlineDefault", null, "OBS Studio hors ligne")
    }
    readonly property int metricFont: Math.max(12, Math.min(valueSize, Math.floor((height - (showFooter ? 58 : 36)) * (compact ? 0.42 : 0.48))))

    radius: frameless ? Tokens.widgetRadius : Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height)
    color: Tokens.widgetFill(theme, theme.panel, frameless)
    border.width: Tokens.widgetBorder(theme, 1, frameless)
    border.color: theme.border
    clip: true
    opacity: obsDisconnected ? Tokens.obsDisconnectedStatusOpacity : 1.0
    layer.enabled: obsDisconnected
    layer.smooth: true
    layer.effect: MultiEffect {
        saturation: -1.0
        contrast: -0.12
        autoPaddingEnabled: false
    }

    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: tile.border.width
        radius: Math.max(0, tile.radius - tile.border.width)
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: tile.compact ? 6 : 10
            spacing: tile.compact ? 4 : 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text {
                Layout.fillWidth: true
                text: tile.label || tile.tr("widget.obs.streamTitle", null, "ÉTAT DU STREAM")
                color: tile.obsDisconnected ? tile.theme.muted : tile.theme.accent
                font.pixelSize: tile.compact ? 10 : 12
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Rectangle {
                id: statusBadge
                objectName: "streamStatusBadge"
                radius: Tokens.compactRadius
                color: tile.theme.surface
                border.width: 1
                border.color: tile.obsDisconnected ? tile.theme.border : tile.stateColor
                Layout.preferredHeight: tile.compact ? 18 : 22
                Layout.preferredWidth: badgeRow.implicitWidth + (tile.compact ? 10 : 14)
                Row {
                    id: badgeRow
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                        visible: !tile.obsDisconnected
                        width: tile.compact ? 7 : 8
                        height: width
                        radius: width / 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: tile.stateColor
                    }
                    Image {
                        objectName: "streamStatusDisconnectedIcon"
                        visible: tile.obsDisconnected
                        width: tile.compact ? 11 : 12
                        height: width
                        anchors.verticalCenter: parent.verticalCenter
                        source: Qt.resolvedUrl("icons/obs/disconnected.svg")
                        sourceSize: Qt.size(24, 24)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: tile.theme.muted
                            autoPaddingEnabled: false
                        }
                    }
                    Text {
                        objectName: "streamStatusState"
                        text: tile.stateLabel
                        color: tile.theme.text
                        font.pixelSize: tile.compact ? 10 : 11
                        font.bold: true
                        textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: tile.compact ? 4 : 8

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Tokens.compactRadius
                color: tile.theme.surface
                border.width: 1
                border.color: tile.isLive ? tile.stateColor : tile.theme.border
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: tile.compact ? 4 : 8
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: tile.tr("widget.obs.bitrate", null, "DÉBIT")
                        color: tile.theme.muted
                        font.pixelSize: tile.compact ? 9 : 11
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        objectName: "streamStatusBitrate"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        verticalAlignment: Text.AlignVCenter
                        text: tile.bitrateText
                        color: tile.isLive || tile.isReconnecting ? tile.theme.text : tile.theme.muted
                        font.pixelSize: tile.metricFont
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Tokens.compactRadius
                color: tile.theme.surface
                border.width: 1
                border.color: tile.theme.border
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: tile.compact ? 4 : 8
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: tile.tr("widget.obs.fps", null, "FPS")
                        color: tile.theme.muted
                        font.pixelSize: tile.compact ? 9 : 11
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        objectName: "streamStatusFps"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        verticalAlignment: Text.AlignVCenter
                        text: tile.fpsText
                        color: tile.obsConnected ? tile.theme.text : tile.theme.muted
                        font.pixelSize: tile.metricFont
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        Text {
            objectName: "streamStatusFooter"
            visible: tile.showFooter
            Layout.fillWidth: true
            text: tile.footerText
            color: tile.theme.muted
            font.pixelSize: 11
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
        }
    }
}
