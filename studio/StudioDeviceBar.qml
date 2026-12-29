import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "StudioPalette.js" as StudioPalette
import "PageReorder.js" as PageReorder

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
    signal reorderDeviceRequested(int fromIndex, int toIndex)

    readonly property int cardWidth: 224
    readonly property int cardSpacing: 8
    readonly property int cardStride: cardWidth + cardSpacing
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

        // Expanded visual cards strip (iCUE-style) with animated horizontal drag & drop reorder
        Item {
            id: cardsDragWrap
            visible: !bar.collapsed
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            property bool dragActive: false
            property bool settling: false
            readonly property bool dragVisualActive: dragActive || settling
            property bool suppressShiftAnim: false
            property int dragFromIndex: -1
            property int dragTargetIndex: -1
            property var dragEntry: null
            property real dragPointerX: 0
            property real dragGrabOffsetX: 0
            property real ghostX: 0
            property real ghostScale: 1.0
            readonly property int targetVisualSlot: PageReorder.targetVisualSlot(dragFromIndex, dragTargetIndex)

            function clampedGhostX(rawX) {
                const count = Array.isArray(bar.devices) ? bar.devices.length : 0
                return PageReorder.clampGhostY(rawX, count, dragVisualActive, bar.cardWidth, bar.cardSpacing, cardsFlick.width, cardsFlick.contentX)
            }

            function syncDragTarget() {
                const count = Array.isArray(bar.devices) ? bar.devices.length : 0
                if (!dragActive || count < 2) return
                const rawGhost = dragPointerX - dragGrabOffsetX
                ghostX = clampedGhostX(rawGhost)
                const contentLeftX = ghostX + cardsFlick.contentX
                dragTargetIndex = PageReorder.targetIndexForTopY(contentLeftX, count, bar.cardStride, dragFromIndex)
            }

            function beginDrag(index, entry, pointerInWrapX, grabOffsetX) {
                const count = Array.isArray(bar.devices) ? bar.devices.length : 0
                if (count < 2 || index < 0 || index >= count || settling) return
                ghostSettleAnim.stop()
                ghostScaleAnim.stop()
                suppressShiftAnim = false
                dragFromIndex = index
                dragTargetIndex = index
                dragEntry = entry
                dragGrabOffsetX = grabOffsetX
                dragPointerX = pointerInWrapX
                ghostScale = 1.0
                dragActive = true
                syncDragTarget()
                ghostScaleAnim.to = 0.90
                ghostScaleAnim.duration = 150
                ghostScaleAnim.easing.type = Easing.OutBack
                ghostScaleAnim.restart()
            }

            function updateDrag(pointerInWrapX) {
                if (!dragActive) return
                dragPointerX = pointerInWrapX
                syncDragTarget()
            }

            function finishDrag() {
                if (!dragActive) return
                const fromIdx = dragFromIndex
                const toIdx = dragTargetIndex
                dragActive = false
                settling = true
                ghostScaleAnim.stop()
                ghostScaleAnim.to = 1.0
                ghostScaleAnim.duration = 135
                ghostScaleAnim.easing.type = Easing.OutCubic
                ghostScaleAnim.restart()
                const targetX = PageReorder.targetVisualSlot(fromIdx, toIdx) * bar.cardStride - cardsFlick.contentX
                ghostSettleAnim.to = Math.round(targetX)
                ghostSettleAnim.restart()
            }

            function cancelDragImmediately() {
                ghostSettleAnim.stop()
                ghostScaleAnim.stop()
                dragActive = false
                settling = false
                dragFromIndex = -1
                dragTargetIndex = -1
                dragEntry = null
                ghostScale = 1.0
            }

            NumberAnimation {
                id: ghostScaleAnim
                target: cardsDragWrap
                property: "ghostScale"
                duration: 150
                easing.type: Easing.OutBack
                easing.overshoot: 0.9
            }

            NumberAnimation {
                id: ghostSettleAnim
                target: cardsDragWrap
                property: "ghostX"
                duration: 135
                easing.type: Easing.OutCubic
                onFinished: {
                    const fromIdx = cardsDragWrap.dragFromIndex
                    const toIdx = cardsDragWrap.dragTargetIndex
                    cardsDragWrap.suppressShiftAnim = true
                    cardsDragWrap.settling = false
                    cardsDragWrap.dragFromIndex = -1
                    cardsDragWrap.dragTargetIndex = -1
                    cardsDragWrap.dragEntry = null
                    if (fromIdx >= 0 && toIdx >= 0 && fromIdx !== toIdx)
                        bar.reorderDeviceRequested(fromIdx, toIdx)
                    Qt.callLater(function() { cardsDragWrap.suppressShiftAnim = false })
                }
            }

            Timer {
                id: autoScrollTimer
                interval: 16
                repeat: true
                running: cardsDragWrap.dragActive
                onTriggered: {
                    const maxScroll = Math.max(0, cardsFlick.contentWidth - cardsFlick.width)
                    if (maxScroll <= 0) return
                    const delta = PageReorder.autoScrollDelta(cardsDragWrap.dragPointerX, cardsFlick.width, 36)
                    if (delta === 0) return
                    const nextX = Math.max(0, Math.min(maxScroll, cardsFlick.contentX + delta))
                    if (nextX !== cardsFlick.contentX) {
                        cardsFlick.contentX = nextX
                        cardsDragWrap.syncDragTarget()
                    }
                }
            }

            Connections {
                target: bar
                function onCollapsedChanged() { if (bar.collapsed) cardsDragWrap.cancelDragImmediately() }
                function onVisibleChanged() { if (!bar.visible) cardsDragWrap.cancelDragImmediately() }
            }

            Flickable {
                id: cardsFlick
                anchors.fill: parent
                contentWidth: Math.max(
                    cardsRow.implicitWidth,
                    Math.max(0, (Array.isArray(bar.devices) ? bar.devices.length : 0) + (cardsDragWrap.dragVisualActive ? 1 : 0)) * bar.cardStride - bar.cardSpacing
                )
                contentHeight: height
                clip: true
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds
                interactive: !cardsDragWrap.dragActive && !cardsDragWrap.settling

                // Animated drop target indicator opened between shifted cards
                Rectangle {
                    id: dropTargetSlot
                    objectName: "deviceBarDropSlot"
                    visible: cardsDragWrap.dragVisualActive && cardsDragWrap.dragTargetIndex !== cardsDragWrap.dragFromIndex
                    x: cardsDragWrap.targetVisualSlot * bar.cardStride
                    y: 0
                    width: bar.cardWidth
                    height: cardsFlick.height
                    radius: 9
                    z: 1
                    color: Qt.rgba(bar.colors.accent.r, bar.colors.accent.g, bar.colors.accent.b, 0.10)
                    border.width: 1.5
                    border.color: Qt.rgba(bar.colors.accent.r, bar.colors.accent.g, bar.colors.accent.b, 0.70)
                    Behavior on x {
                        enabled: !cardsDragWrap.suppressShiftAnim
                        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                    }
                }

                Row {
                    id: cardsRow
                    height: cardsFlick.height
                    spacing: bar.cardSpacing
                    z: 2

                    Repeater {
                        model: bar.devices
                        delegate: Item {
                            id: devCard
                            required property var modelData
                            required property int index
                            objectName: "deviceBarCard_" + String(modelData.name || "")
                            readonly property bool isSelected: modelData && modelData.name === bar.activeDeviceName
                            readonly property bool isDragged: cardsDragWrap.dragVisualActive && cardsDragWrap.dragFromIndex === index
                            readonly property bool canReorder: Array.isArray(bar.devices) && bar.devices.length > 1
                            readonly property bool showRatioScreen: bar.isDeckScreen(modelData) && !bar.hasCustomArtwork(modelData)
                            readonly property var fittedBox: bar.fittedScreenSize(modelData, 68, 42)
                            readonly property real visualShiftX: cardsDragWrap.dragVisualActive
                                ? PageReorder.rowShiftY(index, cardsDragWrap.dragFromIndex, cardsDragWrap.dragTargetIndex, bar.cardStride)
                                : 0
                            width: bar.cardWidth
                            height: cardsRow.height

                            Rectangle {
                                id: cardVisual
                                x: devCard.visualShiftX
                                y: 0
                                width: devCard.width
                                height: devCard.height
                                radius: 9
                                opacity: devCard.isDragged ? 0.45 : 1.0
                                color: devCard.isDragged
                                    ? StudioPalette.mix(bar.colors.panel, bar.colors.bg, 0.65)
                                    : devCard.isSelected
                                        ? bar.colors.selected
                                        : (cardMa.containsMouse && !cardsDragWrap.dragVisualActive ? bar.colors.hover : bar.colors.surface)
                                border.width: devCard.isDragged ? 1 : (devCard.isSelected ? 1.5 : 1)
                                border.color: devCard.isDragged
                                    ? bar.colors.border
                                    : devCard.isSelected
                                        ? bar.colors.accent
                                        : (cardMa.containsMouse && !cardsDragWrap.dragVisualActive ? bar.colors.muted : bar.colors.border)

                                layer.enabled: devCard.isDragged
                                layer.smooth: true
                                layer.effect: MultiEffect {
                                    saturation: -0.75
                                    brightness: -0.06
                                    autoPaddingEnabled: false
                                }

                                Behavior on x {
                                    enabled: !cardsDragWrap.suppressShiftAnim
                                    NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                                }
                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }

                                Rectangle {
                                    visible: devCard.isSelected && !devCard.isDragged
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
                                    preventStealing: draggingCard
                                    cursorShape: draggingCard ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    property bool leftDown: false
                                    property bool draggingCard: false
                                    property real pressWrapX: 0
                                    property real pressLocalX: 0

                                    onPressed: mouse => {
                                        if (mouse.button === Qt.RightButton) {
                                            leftDown = false
                                            draggingCard = false
                                            bar.editArtworkRequested(devCard.modelData)
                                            return
                                        }
                                        leftDown = true
                                        draggingCard = false
                                        pressLocalX = mouse.x
                                        pressWrapX = cardVisual.mapToItem(cardsDragWrap, mouse.x, mouse.y).x
                                    }
                                    onPositionChanged: mouse => {
                                        if (!leftDown || !devCard.canReorder) return
                                        const pt = cardVisual.mapToItem(cardsDragWrap, mouse.x, mouse.y)
                                        if (!draggingCard && Math.abs(pt.x - pressWrapX) >= 6) {
                                            draggingCard = true
                                            cardsDragWrap.beginDrag(devCard.index, devCard.modelData, pt.x, pressLocalX)
                                            return
                                        }
                                        if (draggingCard) cardsDragWrap.updateDrag(pt.x)
                                    }
                                    onReleased: mouse => {
                                        if (mouse.button === Qt.RightButton) return
                                        const wasDragging = draggingCard
                                        leftDown = false
                                        draggingCard = false
                                        if (wasDragging) cardsDragWrap.finishDrag()
                                        else bar.selectDeviceRequested(devCard.modelData)
                                    }
                                    onCanceled: {
                                        leftDown = false
                                        if (draggingCard) {
                                            draggingCard = false
                                            cardsDragWrap.cancelDragImmediately()
                                        }
                                    }
                                }

                                // Hover button to customize/download device artwork
                                Button {
                                    id: editArtBtn
                                    objectName: "deviceBarEditArt_" + String(devCard.modelData.name || "")
                                    visible: !cardsDragWrap.dragVisualActive && (cardMa.containsMouse || editArtBtn.hovered)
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
            }

            // Floating dragged card ghost with gentle scale-in and subtle desaturation
            Rectangle {
                id: dragGhost
                objectName: "deviceBarDragGhost"
                visible: cardsDragWrap.dragVisualActive && !!cardsDragWrap.dragEntry
                x: cardsDragWrap.ghostX
                y: 0
                width: bar.cardWidth
                height: cardsFlick.height
                radius: 9
                z: 12
                scale: cardsDragWrap.ghostScale
                transformOrigin: Item.Center
                color: bar.colors.selected
                border.width: 1.5
                border.color: bar.colors.accent

                readonly property var entry: cardsDragWrap.dragEntry
                readonly property bool showRatioScreen: bar.isDeckScreen(entry) && !bar.hasCustomArtwork(entry)
                readonly property var fittedBox: bar.fittedScreenSize(entry, 68, 42)

                layer.enabled: cardsDragWrap.dragActive
                layer.smooth: true
                layer.effect: MultiEffect {
                    saturation: -0.28
                    brightness: 0.02
                    autoPaddingEnabled: false
                }

                RowLayout {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 10; topMargin: 6; bottomMargin: 6 }
                    spacing: 9

                    Rectangle {
                        Layout.preferredWidth: 84
                        Layout.preferredHeight: 56
                        radius: 7
                        color: "#0e121b"
                        border.width: 1
                        border.color: Qt.alpha(bar.colors.accent, 0.75)
                        clip: true

                        Image {
                            visible: !dragGhost.showRatioScreen && !!dragGhost.entry
                            anchors.fill: parent
                            anchors.margins: 6
                            source: (!dragGhost.showRatioScreen && dragGhost.entry) ? bar.artworkUrlFor(dragGhost.entry) : ""
                            sourceSize: Qt.size(168, 112)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            cache: false
                        }

                        Rectangle {
                            visible: dragGhost.showRatioScreen
                            anchors.centerIn: parent
                            width: dragGhost.fittedBox.width
                            height: dragGhost.fittedBox.height
                            radius: 4
                            color: "#151d2e"
                            border.width: 1.5
                            border.color: bar.colors.accent

                            RowLayout {
                                visible: dragGhost.fittedBox.ratio >= 1.15
                                anchors.fill: parent; anchors.margins: 3; spacing: 2
                                Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 2; color: "#1e2e4d"; border.width: 1; border.color: "#3b82f6" }
                                Rectangle { Layout.fillWidth: true; Layout.fillHeight: true; radius: 2; color: "#2b2149"; border.width: 1; border.color: "#8552f5" }
                                Rectangle { visible: dragGhost.fittedBox.ratio >= 2.2; Layout.fillWidth: true; Layout.fillHeight: true; radius: 2; color: "#173429"; border.width: 1; border.color: "#30a46c" }
                            }
                            ColumnLayout {
                                visible: dragGhost.fittedBox.ratio < 1.15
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
                            Rectangle { Layout.preferredWidth: 7; Layout.preferredHeight: 7; radius: 3.5; color: bar.statusColorFor(dragGhost.entry) }
                            Text {
                                Layout.fillWidth: true
                                text: dragGhost.entry ? String(dragGhost.entry.label || dragGhost.entry.name || "") : ""
                                font.pixelSize: 13; font.bold: true
                                color: bar.colors.accentText
                                elide: Text.ElideRight; textFormat: Text.PlainText
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: bar.subtitleFor(dragGhost.entry)
                            font.pixelSize: 11; color: bar.colors.muted
                            elide: Text.ElideRight; textFormat: Text.PlainText
                        }

                        Text {
                            Layout.fillWidth: true
                            text: bar.statusTipFor(dragGhost.entry)
                            font.pixelSize: 10; font.weight: Font.Medium
                            color: bar.statusColorFor(dragGhost.entry)
                            elide: Text.ElideRight; textFormat: Text.PlainText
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
