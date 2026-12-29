import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

// Corsair iCUE-inspired horizontal visual device selector bar for Pages & widgets.
// Displays each active Deck screen and Stream Deck with dedicated hardware artwork,
// live connection dot, and collapsible compact mode.
Rectangle {
    id: bar
    objectName: "studioVisualDeviceBar"

    property var devices: []
    property string activeDeviceName: ""
    property var i18n: null
    property bool collapsed: false
    // Ready for Style 2: switch to "png" when photorealistic cutouts are added in studio/icons/devices/
    property string artworkExt: "svg"

    signal selectDeviceRequested(var entry)
    signal toggleCollapsedRequested()

    readonly property var colors: StudioPalette.forItem(bar)
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""

    function tr(key, params, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    function artworkFileFor(entry) {
        if (!entry) return "deck-screen." + artworkExt
        if (typeof entry.artworkPath === "string" && entry.artworkPath.length > 0) return entry.artworkPath
        if (entry.deviceKind === "streamdeck") {
            const m = String(entry.sdModel || "").toLowerCase()
            if (m === "xl") return "streamdeck-xl." + artworkExt
            if (m === "plus") return "streamdeck-plus." + artworkExt
            if (m === "mini") return "streamdeck-mini." + artworkExt
            if (m === "neo") return "streamdeck-neo." + artworkExt
            return "streamdeck-mk2." + artworkExt
        }
        return "deck-screen." + artworkExt
    }

    function artworkUrlFor(entry) {
        const f = artworkFileFor(entry)
        if (f.indexOf("://") >= 0) return f
        if (f.indexOf("/") === 0) return "file://" + f
        return Qt.resolvedUrl("icons/devices/" + f)
    }

    function subtitleFor(entry) {
        if (!entry) return ""
        if (entry.deviceKind === "streamdeck") {
            const k = Number(entry.keys) || ((Number(entry.canvasCols) || 5) * (Number(entry.canvasRows) || 3))
            const d = Number(entry.dials) || 0
            if (d > 0) {
                return tr("studio.deviceBar.keysAndDials", { keys: k, dials: d }, k + " touches · " + d + " molettes")
            }
            return tr("streamdeck.keysCount", { count: k }, k + " touches")
        }
        const cols = Number(entry.canvasCols) || 64
        const rows = Number(entry.canvasRows) || 18
        return tr("studio.deviceBar.deckGrid", { cols: cols, rows: rows }, "Deck " + cols + "×" + rows)
    }

    function statusColorFor(entry) {
        const okCol = colors.ok || "#30a46c"
        if (!entry) return colors.muted
        if (entry.deviceKind === "streamdeck") {
            if (entry.virtual) return colors.accent
            return entry.connected ? okCol : colors.muted
        }
        return okCol
    }

    function statusTipFor(entry) {
        if (!entry) return ""
        if (entry.deviceKind === "streamdeck") {
            if (entry.virtual) return tr("streamdeck.badge.virtual", null, "Virtuel")
            return entry.connected
                ? tr("streamdeck.badge.usb", null, "USB")
                : tr("streamdeck.badge.offline", null, "Hors ligne")
        }
        return tr("studio.deviceBar.activeScreen", null, "Écran actif")
    }

    readonly property var activeEntry: {
        const list = Array.isArray(devices) ? devices : []
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].name === activeDeviceName) return list[i]
        }
        return list.length > 0 ? list[0] : null
    }

    Layout.fillWidth: true
    implicitHeight: collapsed ? 36 : 82
    radius: 10
    color: colors.panel
    border.width: 1
    border.color: colors.border
    clip: true

    Behavior on implicitHeight {
        NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
    }

    RowLayout {
        anchors { fill: parent; leftMargin: 10; rightMargin: 8; topMargin: 6; bottomMargin: 6 }
        spacing: 8

        // Collapsed summary strip (when user folded the visual bar)
        RowLayout {
            visible: bar.collapsed
            Layout.fillWidth: true
            spacing: 8

            Image {
                Layout.preferredWidth: 32; Layout.preferredHeight: 20
                source: bar.artworkUrlFor(bar.activeEntry)
                sourceSize: Qt.size(64, 40)
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
            Text {
                text: bar.tr("studio.deviceBar.heading", null, "PÉRIPHÉRIQUES")
                font.pixelSize: 10; font.bold: true; font.letterSpacing: 0.6
                color: bar.colors.muted; textFormat: Text.PlainText
            }
            Rectangle { width: 1; height: 14; color: bar.colors.border }
            Repeater {
                model: bar.devices
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isSelected: modelData && modelData.name === bar.activeDeviceName
                    implicitWidth: compactRow.implicitWidth + 14
                    implicitHeight: 24
                    radius: 6
                    color: isSelected ? bar.colors.selected : (compactMa.containsMouse ? bar.colors.hover : "transparent")
                    border.width: 1
                    border.color: isSelected ? bar.colors.accent : "transparent"

                    RowLayout {
                        id: compactRow
                        anchors.centerIn: parent
                        spacing: 5
                        Rectangle {
                            width: 6; height: 6; radius: 3
                            color: bar.statusColorFor(modelData)
                        }
                        Text {
                            text: String(modelData.label || modelData.name || "")
                            font.pixelSize: 12; font.bold: isSelected
                            color: isSelected ? bar.colors.accentText : bar.colors.text
                            textFormat: Text.PlainText
                        }
                    }
                    MouseArea {
                        id: compactMa
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: bar.selectDeviceRequested(modelData)
                    }
                }
            }
            Item { Layout.fillWidth: true }
        }

        // Expanded visual cards strip (iCUE-style)
        Flickable {
            id: cardsFlick
            visible: !bar.collapsed
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: cardsRow.implicitWidth
            contentHeight: height
            clip: true
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds

            Row {
                id: cardsRow
                height: cardsFlick.height
                spacing: 8

                Repeater {
                    model: bar.devices
                    delegate: Rectangle {
                        id: devCard
                        required property var modelData
                        objectName: "deviceBarCard_" + String(modelData.name || "")
                        readonly property bool isSelected: modelData && modelData.name === bar.activeDeviceName
                        width: 212
                        height: cardsRow.height
                        radius: 9
                        color: isSelected
                            ? bar.colors.selected
                            : (cardMa.containsMouse ? bar.colors.hover : bar.colors.surface)
                        border.width: isSelected ? 1.5 : 1
                        border.color: isSelected
                            ? bar.colors.accent
                            : (cardMa.containsMouse ? bar.colors.muted : bar.colors.border)

                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        // Subtle bottom accent bar on active device (iCUE touch)
                        Rectangle {
                            visible: devCard.isSelected
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 12; rightMargin: 12 }
                            height: 2; radius: 1
                            color: bar.colors.accent
                        }

                        RowLayout {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 10; topMargin: 6; bottomMargin: 6 }
                            spacing: 9

                            // Hardware artwork frame (no forced tint -> ready for Style 2 PNG cutouts)
                            Rectangle {
                                Layout.preferredWidth: 74
                                Layout.preferredHeight: 48
                                radius: 6
                                color: bar.colors.bg
                                border.width: 1
                                border.color: devCard.isSelected ? Qt.alpha(bar.colors.accent, 0.55) : bar.colors.border

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    source: bar.artworkUrlFor(devCard.modelData)
                                    sourceSize: Qt.size(148, 96)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    asynchronous: false
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Rectangle {
                                        Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 3.5
                                        color: bar.statusColorFor(devCard.modelData)
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: String(devCard.modelData.label || devCard.modelData.name || "")
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: devCard.isSelected ? bar.colors.accentText : bar.colors.text
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: bar.subtitleFor(devCard.modelData)
                                    font.pixelSize: 11
                                    color: bar.colors.muted
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: bar.statusTipFor(devCard.modelData)
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    color: bar.statusColorFor(devCard.modelData)
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                            }
                        }

                        MouseArea {
                            id: cardMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bar.selectDeviceRequested(devCard.modelData)
                        }
                    }
                }
            }
        }

        // Collapse / expand toggle button
        Button {
            id: collapseBtn
            objectName: "deviceBarCollapseBtn"
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: 26; implicitHeight: 26
            padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
            onClicked: bar.toggleCollapsedRequested()
            background: Rectangle {
                radius: 6
                color: collapseBtn.down ? bar.colors.pressed : (collapseBtn.hovered ? bar.colors.hover : "transparent")
            }
            contentItem: Item {
                Image {
                    anchors.centerIn: parent; width: 14; height: 14
                    source: Qt.resolvedUrl("icons/actions/" + (bar.collapsed ? "arrow-down.svg" : "arrow-up.svg"))
                    sourceSize: Qt.size(28, 28); fillMode: Image.PreserveAspectFit; smooth: true
                    layer.enabled: collapseBtn.visible
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: collapseBtn.hovered ? bar.colors.accent : bar.colors.muted
                        autoPaddingEnabled: false
                    }
                }
            }
            ToolTip {
                id: collapseTip
                visible: collapseBtn.hovered; delay: 300
                text: bar.collapsed
                    ? bar.tr("studio.deviceBar.expandTip", null, "Afficher les aperçus des périphériques")
                    : bar.tr("studio.deviceBar.collapseTip", null, "Réduire le bandeau des périphériques")
                background: Rectangle { color: bar.colors.panel; border.width: 1; border.color: bar.colors.border; radius: 5 }
                contentItem: Text { text: collapseTip.text; color: bar.colors.text; font.pixelSize: 11 }
            }
        }
    }
}
