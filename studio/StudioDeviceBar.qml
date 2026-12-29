import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette

// Corsair iCUE-inspired horizontal visual device selector bar for Pages & widgets.
// Displays realistic PNG fallback renders for Stream Decks, true aspect-ratio previews
// for Deck screens, and user-downloaded/custom artwork per device.
Rectangle {
    id: bar
    objectName: "studioVisualDeviceBar"

    property var devices: []
    property string activeDeviceName: ""
    property var customArtworks: ({})
    property var i18n: null
    property bool collapsed: false
    property string artworkExt: "jpg"

    signal selectDeviceRequested(var entry)
    signal toggleCollapsedRequested()
    signal editArtworkRequested(var entry)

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

    function customArtworkFor(entry) {
        if (!entry || !entry.name || !customArtworks || typeof customArtworks !== "object") return ""
        const p = customArtworks[String(entry.name)]
        return typeof p === "string" && p.length > 0 ? p : ""
    }

    function hasCustomArtwork(entry) {
        return customArtworkFor(entry).length > 0
    }

    function isDeckScreen(entry) {
        return !!entry && entry.deviceKind !== "streamdeck"
    }

    function aspectRatioFor(entry) {
        if (!entry) return 64 / 18
        const pw = Number(entry.pixelWidth) || 0
        const ph = Number(entry.pixelHeight) || 0
        if (pw > 0 && ph > 0) return Math.max(0.45, Math.min(4.2, pw / ph))
        const cw = Number(entry.canvasCols) || 64
        const ch = Number(entry.canvasRows) || 18
        return Math.max(0.45, Math.min(4.2, cw / ch))
    }

    function fittedScreenSize(entry, maxW, maxH) {
        const ratio = aspectRatioFor(entry)
        let w = maxW
        let h = w / ratio
        if (h > maxH) {
            h = maxH
            w = h * ratio
        }
        return { width: Math.max(18, Math.round(w)), height: Math.max(12, Math.round(h)), ratio: ratio }
    }

    function artworkFileFor(entry) {
        if (!entry) return "deck-screen.svg"
        const custom = customArtworkFor(entry)
        if (custom) return custom
        if (typeof entry.artworkPath === "string" && entry.artworkPath.length > 0) return entry.artworkPath
        if (entry.deviceKind === "streamdeck") {
            const m = String(entry.sdModel || "").toLowerCase()
            if (m === "xl") return "streamdeck-xl." + artworkExt
            if (m === "plus") return "streamdeck-plus." + artworkExt
            if (m === "mini") return "streamdeck-mini." + artworkExt
            if (m === "neo") return "streamdeck-neo." + artworkExt
            return "streamdeck-mk2." + artworkExt
        }
        return "deck-screen.svg"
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
            if (d > 0)
                return tr("studio.deviceBar.keysAndDials", { keys: k, dials: d }, k + " touches · " + d + " molettes")
            return tr("streamdeck.keysCount", { count: k }, k + " touches")
        }
        const pw = Number(entry.pixelWidth) || 0
        const ph = Number(entry.pixelHeight) || 0
        if (pw > 0 && ph > 0) return pw + "×" + ph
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
    implicitHeight: collapsed ? 36 : 88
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

        // Collapsed summary strip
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
                        Rectangle { width: 6; height: 6; radius: 3; color: bar.statusColorFor(modelData) }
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
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) bar.editArtworkRequested(modelData)
                            else bar.selectDeviceRequested(modelData)
                        }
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
                        readonly property bool showRatioScreen: bar.isDeckScreen(modelData) && !bar.hasCustomArtwork(modelData)
                        readonly property var fittedBox: bar.fittedScreenSize(modelData, 68, 42)
                        width: 224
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

                        Rectangle {
                            visible: devCard.isSelected
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 12; rightMargin: 12 }
                            height: 2; radius: 1
                            color: bar.colors.accent
                        }

                        RowLayout {
                            anchors { fill: parent; leftMargin: 8; rightMargin: 10; topMargin: 6; bottomMargin: 6 }
                            spacing: 9

                            // Hardware artwork frame
                            Rectangle {
                                Layout.preferredWidth: 84
                                Layout.preferredHeight: 56
                                radius: 7
                                color: "#0e121b"
                                border.width: 1
                                border.color: devCard.isSelected ? Qt.alpha(bar.colors.accent, 0.65) : bar.colors.border
                                clip: true

                                // Realistic PNG/JPG or custom user artwork with breathing room
                                Image {
                                    visible: !devCard.showRatioScreen
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    source: !devCard.showRatioScreen ? bar.artworkUrlFor(devCard.modelData) : ""
                                    sourceSize: Qt.size(168, 112)
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    cache: false
                                }

                                // True aspect-ratio Deck screen preview (matches actual pixelWidth / pixelHeight)
                                Rectangle {
                                    visible: devCard.showRatioScreen
                                    anchors.centerIn: parent
                                    width: devCard.fittedBox.width
                                    height: devCard.fittedBox.height
                                    radius: 4
                                    color: "#151d2e"
                                    border.width: 1.5
                                    border.color: devCard.isSelected ? bar.colors.accent : "#4c5770"

                                    RowLayout {
                                        visible: devCard.fittedBox.ratio >= 1.15
                                        anchors.fill: parent; anchors.margins: 3; spacing: 2
                                        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 2; color: "#1e2e4d"; border.width: 1; border.color: "#3b82f6" }
                                        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 2; color: "#2b2149"; border.width: 1; border.color: "#8552f5" }
                                        Rectangle { visible: devCard.fittedBox.ratio >= 2.2; Layout.fillWidth: true; Layout.fillHeight: true; radius: 2; color: "#173429"; border.width: 1; border.color: "#30a46c" }
                                    }
                                    ColumnLayout {
                                        visible: devCard.fittedBox.ratio < 1.15
                                        anchors.fill: parent; anchors.margins: 3; spacing: 2
                                        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 2; color: "#1e2e4d"; border.width: 1; border.color: "#3b82f6" }
                                        Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 2; color: "#2b2149"; border.width: 1; border.color: "#8552f5" }
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Rectangle { Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 3.5; color: bar.statusColorFor(devCard.modelData) }
                                    Text {
                                        Layout.fillWidth: true
                                        text: String(devCard.modelData.label || devCard.modelData.name || "")
                                        font.pixelSize: 13; font.bold: true
                                        color: devCard.isSelected ? bar.colors.accentText : bar.colors.text
                                        elide: Text.ElideRight; textFormat: Text.PlainText
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: bar.subtitleFor(devCard.modelData)
                                    font.pixelSize: 11; color: bar.colors.muted
                                    elide: Text.ElideRight; textFormat: Text.PlainText
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: bar.statusTipFor(devCard.modelData)
                                    font.pixelSize: 10; font.weight: Font.Medium
                                    color: bar.statusColorFor(devCard.modelData)
                                    elide: Text.ElideRight; textFormat: Text.PlainText
                                }
                            }
                        }

                        MouseArea {
                            id: cardMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) bar.editArtworkRequested(devCard.modelData)
                                else bar.selectDeviceRequested(devCard.modelData)
                            }
                        }

                        // Hover button to customize/download device artwork
                        Button {
                            id: editArtBtn
                            objectName: "deviceBarEditArt_" + String(devCard.modelData.name || "")
                            visible: cardMa.containsMouse || editArtBtn.hovered
                            anchors { top: parent.top; right: parent.right; topMargin: 4; rightMargin: 4 }
                            width: 22; height: 22; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                            z: 3
                            onClicked: bar.editArtworkRequested(devCard.modelData)
                            background: Rectangle {
                                radius: 5
                                color: editArtBtn.down ? bar.colors.pressed : (editArtBtn.hovered ? bar.colors.accent : Qt.alpha(bar.colors.panel, 0.92))
                                border.width: 1
                                border.color: editArtBtn.hovered ? bar.colors.accent : bar.colors.border
                            }
                            contentItem: Item {
                                Image {
                                    anchors.centerIn: parent; width: 12; height: 12
                                    source: Qt.resolvedUrl("icons/actions/edit.svg")
                                    sourceSize: Qt.size(24, 24); fillMode: Image.PreserveAspectFit; smooth: true
                                    layer.enabled: editArtBtn.visible
                                    layer.effect: MultiEffect {
                                        colorization: 1
                                        colorizationColor: editArtBtn.hovered ? bar.colors.onAccent : bar.colors.text
                                        autoPaddingEnabled: false
                                    }
                                }
                            }
                            ToolTip {
                                id: editArtTip
                                visible: editArtBtn.hovered; delay: 250
                                text: bar.tr("studio.deviceBar.editArtworkTip", null, "Changer / télécharger le visuel du périphérique")
                                background: Rectangle { color: bar.colors.panel; border.width: 1; border.color: bar.colors.border; radius: 5 }
                                contentItem: Text { text: editArtTip.text; color: bar.colors.text; font.pixelSize: 11 }
                            }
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
