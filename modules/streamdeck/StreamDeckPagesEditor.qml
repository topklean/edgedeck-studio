import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../../studio" as Studio
import "../../studio/StudioPalette.js" as StudioPalette
import "StreamDeck.js" as SD

// Embedded in StudioPages when a Stream Deck device is selected in the unified device list.
// 3-pane layout matching Deck screens: Pages (left) · Preview + Quick Bar + Action Library (center) · Key Inspector (right).
SplitView {
    id: editor
    orientation: Qt.Horizontal

    property var colors: StudioPalette.fallback
    readonly property var studioThemeScope: ({ colors: colors })
    property var i18n: null
    property real zoom: 1

    // Unified device switcher props (same list as StudioPageList / StudioHeader)
    property var deckDisplays: []
    property string editedDeckDisplay: ""
    signal selectDeviceRequested(var entry)

    // Selected Stream Deck runtime bindings
    property string serial: ""
    property var device: null
    property var deviceCfg: null
    property int configRevision: 0
    property int liveRevision: 0
    property var pluginActions: []
    property var liveStateProvider: null
    property var obsScenesList: []
    property var obsSceneSourcesProvider: null
    property var obsSourceFiltersProvider: null
    property var obsMacrosList: []
    property var audioNodesList: []
    property var deckPagesList: []

    property var setDevicePageReal: null
    property var addPageReal: null
    property var removePageReal: null
    property var renamePageReal: null
    property var setKeyReal: null
    property var clearKeyReal: null
    property var swapKeysReal: null
    property var triggerKeyReal: null

    property int selectedKeyIndex: 0
    property var selectedKeyIndices: [0]
    onSelectedKeyIndexChanged: {
        if (!Array.isArray(selectedKeyIndices) || selectedKeyIndices.indexOf(selectedKeyIndex) < 0)
            selectedKeyIndices = [selectedKeyIndex]
    }
    property string renamingPageId: ""

    function isKeySelected(idx) {
        return Array.isArray(selectedKeyIndices) && selectedKeyIndices.indexOf(idx) >= 0
    }

    function selectKey(idx, modifiers) {
        const total = device ? device.keys : 15
        if (idx < 0 || idx >= total) return
        const ctrl = !!(modifiers & Qt.ControlModifier)
        const shift = !!(modifiers & Qt.ShiftModifier)
        if (ctrl) {
            const next = Array.isArray(selectedKeyIndices) ? selectedKeyIndices.slice() : []
            const pos = next.indexOf(idx)
            if (pos >= 0) {
                if (next.length > 1) next.splice(pos, 1)
            } else {
                next.push(idx)
            }
            next.sort((a, b) => a - b)
            selectedKeyIndices = next
            selectedKeyIndex = next.indexOf(idx) >= 0 ? idx : next[0]
        } else if (shift) {
            const lo = Math.min(selectedKeyIndex, idx)
            const hi = Math.max(selectedKeyIndex, idx)
            const range = []
            for (let i = lo; i <= hi; ++i) range.push(i)
            selectedKeyIndices = range
        } else {
            selectedKeyIndex = idx
            selectedKeyIndices = [idx]
        }
    }

    function isTextEditing() {
        const item = Window.activeFocusItem
        return !!item && (item instanceof TextInput || item instanceof TextEdit)
    }

    // Keyboard shortcuts (active when Stream Deck editor is visible and no text input is focused)
    Shortcut {
        sequences: [StandardKey.Delete, "Backspace"]
        enabled: editor.visible && !editor.isTextEditing() && editor.hasAnySelectedKeyContent
        onActivated: editor.deleteSelectedKey()
    }
    Shortcut {
        sequences: [StandardKey.Copy]
        enabled: editor.visible && !editor.isTextEditing() && editor.hasSelectedKeyContent
        onActivated: editor.copySelectedKey()
    }
    Shortcut {
        sequences: [StandardKey.Paste]
        enabled: editor.visible && !editor.isTextEditing() && editor.clipboardKey !== null
        onActivated: editor.pasteToSelectedKey()
    }
    Shortcut {
        sequence: "Escape"
        enabled: editor.visible && !editor.isTextEditing() && editor.selectedKeyIndices.length > 1
        onActivated: editor.selectedKeyIndices = [editor.selectedKeyIndex]
    }

    // Quick toolbar clipboard
    property var clipboardKey: null

    // Action catalog state
    property string activeCategory: "all"
    property string catalogQuery: ""

    // Drag & drop state (grid-to-grid swap/move OR catalog-to-grid drop)
    property bool dragActive: false
    property int dragSourceIndex: -1
    property string dragCatalogActionId: ""
    property var dragVisual: null
    property int dragTargetIndex: -1
    property real dragX: 0
    property real dragY: 0
    property int justDroppedIndex: -1

    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallback) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params || null, fallback)
        let text = fallback !== undefined ? String(fallback) : String(key)
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    readonly property var activePageObj: {
        void configRevision
        return deviceCfg ? SD.getDevicePage(deviceCfg, deviceCfg.activePageId) : null
    }
    readonly property var activeKeyCfg: {
        void configRevision
        if (!deviceCfg || !activePageObj) return SD.defaultKey()
        return SD.getKeyConfig(deviceCfg, activePageObj.id, selectedKeyIndex)
    }
    readonly property bool hasSelectedKeyContent: activeKeyCfg.actionType !== "none" || !!activeKeyCfg.label || !!activeKeyCfg.iconPath
    readonly property bool hasAnySelectedKeyContent: {
        void configRevision
        if (!deviceCfg || !activePageObj || !Array.isArray(selectedKeyIndices)) return false
        for (let i = 0; i < selectedKeyIndices.length; ++i) {
            const k = SD.getKeyConfig(deviceCfg, activePageObj.id, selectedKeyIndices[i])
            if (k.actionType !== "none" || !!k.label || !!k.iconPath) return true
        }
        return false
    }
    readonly property var unifiedActions: SD.allActions(pluginActions)
    readonly property var activeActionDef: SD.findActionDef(activeKeyCfg.actionType, pluginActions)
    readonly property var currentLiveState: {
        void liveRevision
        void configRevision
        if (typeof liveStateProvider === "function" && serial)
            return liveStateProvider(serial)
        return ({})
    }

    readonly property var filteredCatalogActions: {
        void activeLocale
        const q = catalogQuery.trim().toLowerCase()
        const cat = activeCategory
        return unifiedActions.filter(a => {
            if (!a || a.id === "none") return false
            if (cat !== "all") {
                if (cat === "plugin") {
                    if (!a.isPlugin) return false
                } else if (a.group !== cat) {
                    return false
                }
            }
            if (!q) return true
            const lbl = (a.labelKey ? tr(a.labelKey, null, a.fallback) : a.fallback).toLowerCase()
            const catName = String(a.category || a.group || "").toLowerCase()
            return lbl.indexOf(q) >= 0 || catName.indexOf(q) >= 0 || a.id.toLowerCase().indexOf(q) >= 0
        })
    }
    readonly property var actionSections: {
        void activeLocale
        return SD.groupActionsByCategory(filteredCatalogActions, i18n)
    }

    onSerialChanged: {
        selectedKeyIndex = 0
        selectedKeyIndices = [0]
        renamingPageId = ""
        cancelDrag()
    }

    function updateSelectedKey(patch) {
        if (!serial || !activePageObj || typeof setKeyReal !== "function") return
        const targets = Array.isArray(selectedKeyIndices) && selectedKeyIndices.length > 0 ? selectedKeyIndices : [selectedKeyIndex]
        for (let i = 0; i < targets.length; ++i) {
            const idx = targets[i]
            const base = SD.getKeyConfig(deviceCfg, activePageObj.id, idx)
            const merged = Object.assign({}, base, patch)
            if (patch.params !== undefined) merged.params = Object.assign({}, base.params || {}, patch.params)
            setKeyReal(serial, activePageObj.id, idx, merged)
        }
    }

    function assignActionToKey(targetIndex, actionId, applyToSelection) {
        if (!serial || !activePageObj || typeof setKeyReal !== "function" || !actionId) return
        const targets = (applyToSelection && Array.isArray(selectedKeyIndices) && selectedKeyIndices.length > 1)
            ? selectedKeyIndices : [targetIndex]
        if (!applyToSelection) {
            selectedKeyIndex = targetIndex
            selectedKeyIndices = [targetIndex]
        }
        for (let i = 0; i < targets.length; ++i) {
            setKeyReal(serial, activePageObj.id, targets[i], {
                actionType: actionId,
                label: "",
                iconPath: "",
                bgColor: "",
                activeColor: "",
                params: {}
            })
        }
        triggerDropPulse(targets[0])
    }

    function copySelectedKey() {
        if (!hasSelectedKeyContent) return false
        clipboardKey = JSON.parse(JSON.stringify(activeKeyCfg))
        return true
    }

    function pasteToSelectedKey() {
        if (!clipboardKey || !serial || !activePageObj || typeof setKeyReal !== "function") return false
        const targets = Array.isArray(selectedKeyIndices) && selectedKeyIndices.length > 0 ? selectedKeyIndices : [selectedKeyIndex]
        for (let i = 0; i < targets.length; ++i)
            setKeyReal(serial, activePageObj.id, targets[i], JSON.parse(JSON.stringify(clipboardKey)))
        triggerDropPulse(targets[0])
        return true
    }

    function deleteSelectedKey() {
        if (!hasAnySelectedKeyContent || !serial || !activePageObj || typeof clearKeyReal !== "function") return false
        const targets = Array.isArray(selectedKeyIndices) && selectedKeyIndices.length > 0 ? selectedKeyIndices : [selectedKeyIndex]
        for (let i = 0; i < targets.length; ++i)
            clearKeyReal(serial, activePageObj.id, targets[i])
        return true
    }

    function triggerDropPulse(idx) {
        justDroppedIndex = idx
        dropPulseTimer.restart()
    }

    function cancelDrag() {
        dragActive = false
        dragSourceIndex = -1
        dragCatalogActionId = ""
        dragVisual = null
        dragTargetIndex = -1
    }

    function hitKeyIndexAtCenter(cx, cy) {
        const pt = centerSplit.mapToItem(keyGrid, cx, cy)
        const cols = device ? device.cols : 5
        const rows = device ? device.rows : 3
        const step = previewContainer.tilePx + previewContainer.spacingPx
        if (pt.x < 0 || pt.y < 0 || pt.x > keyGrid.width || pt.y > keyGrid.height) return -1
        const col = Math.floor(pt.x / step)
        const row = Math.floor(pt.y / step)
        if (col < 0 || col >= cols || row < 0 || row >= rows) return -1
        const idx = row * cols + col
        return idx >= 0 && idx < (device ? device.keys : 0) ? idx : -1
    }

    function finishDrag() {
        if (!dragActive) { cancelDrag(); return }
        const target = dragTargetIndex
        const srcIdx = dragSourceIndex
        const catAct = dragCatalogActionId
        cancelDrag()
        if (target < 0 || !serial || !activePageObj) return
        if (catAct) {
            assignActionToKey(target, catAct)
        } else if (srcIdx >= 0 && target !== srcIdx && typeof swapKeysReal === "function") {
            swapKeysReal(serial, activePageObj.id, srcIdx, target)
            selectedKeyIndex = target
            triggerDropPulse(target)
        }
    }

    Timer {
        id: dropPulseTimer
        interval: 240
        repeat: false
        onTriggered: editor.justDroppedIndex = -1
    }

    function optionsForParamSource(source) {
        if (source === "obs_scenes") return Array.isArray(obsScenesList) ? obsScenesList : []
        if (source === "obs_sources") {
            const sc = String(activeKeyCfg.params.sceneName || "")
            return (typeof obsSceneSourcesProvider === "function" && sc) ? obsSceneSourcesProvider(sc) : []
        }
        if (source === "obs_filters") {
            const sr = String(activeKeyCfg.params.sourceName || "")
            return (typeof obsSourceFiltersProvider === "function" && sr) ? obsSourceFiltersProvider(sr) : []
        }
        if (source === "obs_macros") return Array.isArray(obsMacrosList) ? obsMacrosList.map(m => m.wid) : []
        if (source === "audio_nodes") return Array.isArray(audioNodesList) ? audioNodesList.map(n => n.key) : []
        if (source === "deck_pages") return Array.isArray(deckPagesList) ? deckPagesList.map(p => p.pid) : []
        if (source === "sd_pages") return (deviceCfg && Array.isArray(deviceCfg.pages)) ? deviceCfg.pages.map(p => p.id) : []
        return []
    }

    function iconUrlFor(relPath) {
        if (!relPath) return ""
        if (relPath.indexOf("://") >= 0) return relPath
        return Qt.resolvedUrl("../../" + relPath)
    }

    readonly property var colorSwatches: [
        "", "#181b29", "#1f2937", "#251c45", "#3d1620", "#133022", "#332611", "#162d47"
    ]
    readonly property var accentSwatches: [
        "", "#8552f5", "#e5484d", "#30a46c", "#3b82f6", "#f59e0b", "#ec4899", "#06b6d4"
    ]

    handle: Rectangle {
        implicitWidth: 6
        color: (SplitHandle.pressed || SplitHandle.hovered) ? editor.colors.accent : editor.colors.bg
    }

    // Matches StudioCanvasCatalog.CanvasToolButton pixel-for-pixel for visual consistency.
    component ActionToolButton: Button {
        id: toolBtn
        required property string iconFile
        required property string tip
        property bool active: false
        property bool destructive: false
        readonly property color glyphColor: !enabled
            ? editor.colors.disabled
            : active ? editor.colors.accentText
            : (destructive && (hovered || down)) ? editor.colors.danger
            : hovered ? editor.colors.accent : editor.colors.text

        width: 28
        height: 28
        implicitWidth: 28
        implicitHeight: 28
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        Accessible.name: tip
        background: Studio.StudioControlBackground {
            owner: toolBtn
            ink: editor.colors
            selected: toolBtn.active
        }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: 15
                height: 15
                source: Qt.resolvedUrl("../../studio/icons/actions/" + toolBtn.iconFile)
                sourceSize: Qt.size(30, 30)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1
                    colorizationColor: toolBtn.glyphColor
                    autoPaddingEnabled: false
                }
            }
        }
        ToolTip {
            id: toolTip
            visible: toolBtn.hovered && toolBtn.tip.length > 0
            delay: 300
            text: toolBtn.tip
            background: Rectangle {
                color: editor.colors.panel
                border.width: 1
                border.color: editor.colors.border
                radius: 5
            }
            contentItem: Text {
                text: toolTip.text
                color: editor.colors.text
                font.pixelSize: 11
                textFormat: Text.PlainText
            }
        }
    }

    // =========================================================================
    // PANE 1 (LEFT) — Unified Device Selector + Stream Deck Internal Pages
    // =========================================================================
    Rectangle {
        SplitView.preferredWidth: 224
        SplitView.minimumWidth: 210
        SplitView.maximumWidth: 310
        radius: 12
        color: editor.colors.panel
        border.width: 1
        border.color: editor.colors.border

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            Studio.StudioComboBox {
                id: deviceSelectorCombo
                objectName: "sdPagesDeviceCombo"
                visible: Array.isArray(editor.deckDisplays) && editor.deckDisplays.length > 1
                Layout.fillWidth: true
                implicitHeight: 32
                popupZoom: editor.zoom
                model: (Array.isArray(editor.deckDisplays) ? editor.deckDisplays : []).map(d =>
                    (d.label || d.name) + " · " + d.canvasCols + "×" + d.canvasRows
                )
                currentIndex: {
                    const list = Array.isArray(editor.deckDisplays) ? editor.deckDisplays : []
                    const idx = list.findIndex(d => d.name === editor.editedDeckDisplay)
                    return idx >= 0 ? idx : 0
                }
                onActivated: idx => {
                    const list = Array.isArray(editor.deckDisplays) ? editor.deckDisplays : []
                    if (idx >= 0 && idx < list.length) editor.selectDeviceRequested(list[idx])
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    text: editor.tr("streamdeck.pages.heading", null, "PAGES")
                    font.pixelSize: 11
                    font.bold: true
                    color: editor.colors.muted
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                }
                Text {
                    text: editor.device ? (editor.device.cols + "×" + editor.device.rows) : ""
                    font.pixelSize: 11
                    color: editor.colors.muted
                    textFormat: Text.PlainText
                }
            }

            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                ColumnLayout {
                    width: parent.width
                    spacing: 6

                    Repeater {
                        model: editor.deviceCfg && Array.isArray(editor.deviceCfg.pages) ? editor.deviceCfg.pages : []
                        delegate: Rectangle {
                            id: pageRow
                            required property var modelData
                            objectName: "sdPageRow_" + modelData.id
                            Layout.fillWidth: true
                            implicitHeight: 44
                            radius: 8
                            readonly property bool isCurrent: editor.activePageObj && modelData.id === editor.activePageObj.id
                            readonly property bool isRenaming: editor.renamingPageId === modelData.id
                            color: isCurrent ? editor.colors.selected : (pageBtn.hovered ? editor.colors.hover : editor.colors.surface)
                            border.width: isCurrent ? 2 : 1
                            border.color: isCurrent ? editor.colors.accent : editor.colors.border

                            Button {
                                id: pageBtn
                                anchors.fill: parent
                                flat: true
                                hoverEnabled: true
                                focusPolicy: Qt.NoFocus
                                visible: !pageRow.isRenaming
                                background: Item {}
                                contentItem: Item {}
                                onClicked: {
                                    if (editor.serial && typeof editor.setDevicePageReal === "function")
                                        editor.setDevicePageReal(editor.serial, pageRow.modelData.id)
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.NoButton
                                    cursorShape: Qt.PointingHandCursor
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6
                                visible: !pageRow.isRenaming

                                Text {
                                    text: pageRow.modelData.name
                                    font.pixelSize: 13
                                    font.bold: pageRow.isCurrent
                                    color: pageRow.isCurrent ? editor.colors.accentText : editor.colors.text
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    textFormat: Text.PlainText
                                }
                                Studio.StudioButton {
                                    text: "✎"
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    onClicked: editor.renamingPageId = pageRow.modelData.id
                                }
                                Studio.StudioButton {
                                    visible: !!(editor.deviceCfg && editor.deviceCfg.pages && editor.deviceCfg.pages.length > 1)
                                    text: "×"
                                    implicitWidth: 24
                                    implicitHeight: 24
                                    onClicked: {
                                        if (editor.serial && typeof editor.removePageReal === "function")
                                            editor.removePageReal(editor.serial, pageRow.modelData.id)
                                    }
                                }
                            }

                            TextField {
                                visible: pageRow.isRenaming
                                anchors.fill: parent
                                anchors.margins: 5
                                font.pixelSize: 13
                                color: editor.colors.text
                                text: pageRow.modelData.name
                                selectByMouse: true
                                background: Studio.StudioControlBackground {
                                    owner: parent
                                    ink: editor.colors
                                    down: false
                                    focused: parent.activeFocus
                                    radius: 6
                                }
                                onVisibleChanged: if (visible) { forceActiveFocus(); selectAll() }
                                onAccepted: {
                                    if (editor.serial && typeof editor.renamePageReal === "function" && text.trim())
                                        editor.renamePageReal(editor.serial, pageRow.modelData.id, text.trim())
                                    editor.renamingPageId = ""
                                }
                                Keys.onEscapePressed: editor.renamingPageId = ""
                            }
                        }
                    }
                }
            }

            Studio.StudioButton {
                objectName: "sdAddPageBtn"
                Layout.fillWidth: true
                text: "+ " + editor.tr("streamdeck.pages.addNew", null, "Nouvelle page")
                onClicked: {
                    if (editor.serial && typeof editor.addPageReal === "function")
                        editor.addPageReal(editor.serial, "")
                }
            }
        }
    }

    // =========================================================================
    // PANE 2 (CENTER) — Vertical SplitView: Preview + Quick Bar (top) & Action Library (bottom)
    // =========================================================================
    Item {
        id: centerSplit
        SplitView.fillWidth: true
        SplitView.minimumWidth: 340
        clip: true

        SplitView {
            anchors.fill: parent
            orientation: Qt.Vertical
            handle: Rectangle {
                implicitHeight: 6
                color: (SplitHandle.pressed || SplitHandle.hovered) ? editor.colors.accent : editor.colors.bg
            }

            // --- TOP: Quick Action Bar + Interactive Stream Deck Hardware Bezel ---
            Rectangle {
                SplitView.fillHeight: true
                SplitView.minimumHeight: 210
                clip: true
                radius: 12
                color: editor.colors.panel
                border.width: 1
                border.color: editor.colors.border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    // Top bar: Title + Quick Actions (Copier | Coller | Supprimer) + Badge
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: (editor.device ? (editor.device.label || editor.device.name) : "Stream Deck")
                                + (editor.activePageObj ? (" · " + editor.activePageObj.name) : "")
                            font.pixelSize: 15
                            font.bold: true
                            color: editor.colors.text
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                        }

                        // Quick action pill bar: Copy / Paste | Delete (matches Deck CanvasToolButton pill).
                        Rectangle {
                            Layout.preferredHeight: 34
                            implicitWidth: quickBarRow.implicitWidth + 8
                            radius: 9
                            color: editor.colors.panel
                            border.width: 1
                            border.color: editor.colors.border

                            RowLayout {
                                id: quickBarRow
                                anchors.centerIn: parent
                                spacing: 4

                                ActionToolButton {
                                    objectName: "sdCopyKeyBtn"
                                    iconFile: "copy.svg"
                                    tip: editor.tr("streamdeck.toolbar.copy", null, "Copier")
                                    enabled: editor.hasSelectedKeyContent
                                    onClicked: editor.copySelectedKey()
                                }
                                ActionToolButton {
                                    objectName: "sdPasteKeyBtn"
                                    iconFile: "paste.svg"
                                    tip: editor.tr("streamdeck.toolbar.paste", null, "Coller")
                                    enabled: editor.clipboardKey !== null
                                    onClicked: editor.pasteToSelectedKey()
                                }
                                Rectangle {
                                    width: 1
                                    height: 16
                                    color: editor.colors.border
                                    opacity: 0.7
                                }
                                ActionToolButton {
                                    objectName: "sdDeleteKeyBtn"
                                    iconFile: "trash.svg"
                                    destructive: true
                                    tip: editor.tr("streamdeck.toolbar.delete", null, "Supprimer") + " (Suppr)"
                                    enabled: editor.hasAnySelectedKeyContent
                                    onClicked: editor.deleteSelectedKey()
                                }
                            }
                        }

                        Rectangle {
                            radius: 6
                            implicitWidth: modeBadgeTxt.implicitWidth + 10
                            implicitHeight: 22
                            color: editor.colors.surface
                            border.width: 1
                            border.color: editor.colors.border
                            Text {
                                id: modeBadgeTxt
                                anchors.centerIn: parent
                                font.pixelSize: 11
                                color: editor.colors.muted
                                text: editor.device && editor.device.virtual
                                    ? editor.tr("streamdeck.badge.virtual", null, "Virtuel")
                                    : (editor.device && editor.device.connected
                                        ? editor.tr("streamdeck.badge.usb", null, "USB")
                                        : editor.tr("streamdeck.badge.offline", null, "Hors ligne"))
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    // Hardware bezel & draggable LCD key grid
                    Item {
                        id: previewContainer
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        readonly property int cols: editor.device ? editor.device.cols : 5
                        readonly property int rows: editor.device ? editor.device.rows : 3
                        readonly property int spacingPx: cols >= 8 || width < 420 ? 6 : 10
                        readonly property int padPx: width < 420 ? 10 : 18
                        readonly property int tilePx: {
                            const availW = Math.max(80, width - padPx * 2 - spacingPx * (cols - 1))
                            const availH = Math.max(80, height - padPx * 2 - spacingPx * (rows - 1))
                            return Math.max(28, Math.min(96, Math.floor(Math.min(availW / cols, availH / rows))))
                        }

                        Rectangle {
                            id: hardwareBezel
                            anchors.centerIn: parent
                            width: previewContainer.cols * previewContainer.tilePx + (previewContainer.cols - 1) * previewContainer.spacingPx + previewContainer.padPx * 2
                            height: previewContainer.rows * previewContainer.tilePx + (previewContainer.rows - 1) * previewContainer.spacingPx + previewContainer.padPx * 2
                            radius: 16
                            color: "#0b0d14"
                            border.width: 2
                            border.color: editor.colors.border

                            Grid {
                                id: keyGrid
                                anchors.centerIn: parent
                                columns: previewContainer.cols
                                rows: previewContainer.rows
                                spacing: previewContainer.spacingPx

                                Repeater {
                                    model: editor.device ? editor.device.keys : 0
                                    delegate: Rectangle {
                                        id: keyTile
                                        required property int index
                                        objectName: "sdKeyTile_" + index
                                        width: previewContainer.tilePx
                                        height: previewContainer.tilePx
                                        radius: 10
                                        clip: true

                                        readonly property var kCfg: {
                                            void editor.configRevision
                                            return (editor.deviceCfg && editor.activePageObj)
                                                ? SD.getKeyConfig(editor.deviceCfg, editor.activePageObj.id, index)
                                                : SD.defaultKey()
                                        }
                                        readonly property var vis: SD.resolveKeyVisual(kCfg, editor.currentLiveState, editor.colors, editor.i18n, editor.pluginActions)
                                        readonly property bool isSelected: editor.isKeySelected(index)
                                        readonly property bool isPrimarySelected: index === editor.selectedKeyIndex
                                        readonly property bool isDragOrigin: editor.dragActive && editor.dragSourceIndex === index
                                        readonly property bool isDragTarget: editor.dragActive && editor.dragTargetIndex === index && editor.dragSourceIndex !== index
                                        readonly property bool isSettling: editor.justDroppedIndex === index

                                        color: vis.bg
                                        opacity: isDragOrigin ? 0.32 : 1.0
                                        scale: isDragTarget ? 1.06 : (isSettling ? 1.05 : 1.0)
                                        border.width: (isDragTarget || isSelected || vis.active) ? 2 : 1
                                        border.color: isDragTarget ? editor.colors.accent
                                            : isSelected ? editor.colors.accent
                                            : (vis.active ? vis.accent : "#2a3045")

                                        Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                                        Rectangle {
                                            visible: keyTile.vis.actionType !== "none"
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 3
                                            color: keyTile.vis.accent
                                        }

                                        Text {
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.topMargin: 5
                                            anchors.leftMargin: 6
                                            text: String(keyTile.index + 1)
                                            font.pixelSize: 10
                                            color: "#8892b0"
                                            textFormat: Text.PlainText
                                        }

                                        Rectangle {
                                            visible: !!keyTile.vis.badge
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.topMargin: 5
                                            anchors.rightMargin: 5
                                            radius: 4
                                            implicitWidth: tileBadgeTxt.implicitWidth + 6
                                            implicitHeight: 15
                                            color: keyTile.vis.accent
                                            Text {
                                                id: tileBadgeTxt
                                                anchors.centerIn: parent
                                                text: keyTile.vis.badge
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: "#ffffff"
                                                textFormat: Text.PlainText
                                            }
                                        }

                                        Item {
                                            visible: !!keyTile.vis.iconPath
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.verticalCenter: parent.verticalCenter
                                            anchors.verticalCenterOffset: keyTile.vis.label ? -8 : 0
                                            width: Math.max(18, Math.round(keyTile.width * 0.36))
                                            height: width
                                            Image {
                                                id: tileIconImg
                                                anchors.fill: parent
                                                source: editor.iconUrlFor(keyTile.vis.iconPath)
                                                sourceSize: Qt.size(width * 2, height * 2)
                                                fillMode: Image.PreserveAspectFit
                                                visible: false
                                            }
                                            MultiEffect {
                                                anchors.fill: tileIconImg
                                                source: tileIconImg
                                                colorization: 1.0
                                                colorizationColor: keyTile.vis.fg
                                            }
                                        }

                                        Text {
                                            visible: !!keyTile.vis.label
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.margins: 4
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            font.pixelSize: keyTile.width >= 76 ? 11 : 10
                                            font.weight: Font.Medium
                                            color: keyTile.vis.fg
                                            text: keyTile.vis.label
                                            textFormat: Text.PlainText
                                        }

                                        MouseArea {
                                            id: tileMouse
                                            anchors.fill: parent
                                            cursorShape: editor.dragActive ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                            property real pressX: 0
                                            property real pressY: 0
                                            onPressed: mouse => {
                                                pressX = mouse.x
                                                pressY = mouse.y
                                            }
                                            onPositionChanged: mouse => {
                                                if (!(mouse.buttons & Qt.LeftButton)) return
                                                if (keyTile.kCfg.actionType === "none" && !keyTile.kCfg.label) return
                                                const dist = Math.hypot(mouse.x - pressX, mouse.y - pressY)
                                                if (!editor.dragActive && dist >= 8) {
                                                    editor.dragActive = true
                                                    editor.dragSourceIndex = keyTile.index
                                                    editor.dragCatalogActionId = ""
                                                    editor.dragVisual = keyTile.vis
                                                }
                                                if (editor.dragActive) {
                                                    const pt = keyTile.mapToItem(centerSplit, mouse.x, mouse.y)
                                                    editor.dragX = pt.x
                                                    editor.dragY = pt.y
                                                    editor.dragTargetIndex = editor.hitKeyIndexAtCenter(pt.x, pt.y)
                                                }
                                            }
                                            onReleased: mouse => {
                                                if (editor.dragActive) {
                                                    editor.finishDrag()
                                                } else {
                                                    editor.selectKey(keyTile.index, mouse.modifiers)
                                                }
                                            }
                                            onCanceled: editor.cancelDrag()
                                            onDoubleClicked: {
                                                editor.cancelDrag()
                                                editor.selectedKeyIndex = keyTile.index
                                                if (editor.serial && typeof editor.triggerKeyReal === "function")
                                                    editor.triggerKeyReal(editor.serial, keyTile.index)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        font.pixelSize: 11
                        color: editor.colors.muted
                        text: editor.tr("streamdeck.gridHint", null, "Clic : sélectionner · Glisser-déposer : déplacer/échanger · Double-clic : tester l'action.")
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }

            // --- BOTTOM: Actions Library (matches Deck Widgets Library design: search.svg, pills+fade scrollbar, vertical cards) ---
            Rectangle {
                SplitView.preferredHeight: 245
                SplitView.minimumHeight: 170
                clip: true
                radius: 12
                color: editor.colors.panel
                border.width: 1
                border.color: editor.colors.border

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    // Header + search bar with magnifying glass icon and clear button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Text {
                            text: editor.tr("streamdeck.catalog.title", null, "Bibliothèque d'actions")
                            font.pixelSize: 13
                            font.bold: true
                            color: editor.colors.text
                            textFormat: Text.PlainText
                        }
                        Item { Layout.fillWidth: true }
                        Item {
                            Layout.preferredWidth: 220
                            Layout.preferredHeight: 30

                            TextField {
                                id: catalogSearchField
                                objectName: "sdCatalogSearchInput"
                                anchors.fill: parent
                                leftPadding: 30
                                rightPadding: sdClearSearchBtn.visible ? 26 : 10
                                topPadding: 0
                                bottomPadding: 0
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: 12
                                color: editor.colors.text
                                placeholderTextColor: editor.colors.muted
                                selectionColor: editor.colors.accent
                                selectedTextColor: editor.colors.onAccent
                                selectByMouse: true
                                placeholderText: editor.tr("streamdeck.catalog.search", null, "Rechercher une action…")
                                text: editor.catalogQuery
                                onTextChanged: editor.catalogQuery = text
                                background: Rectangle {
                                    radius: 8
                                    color: editor.colors.bg
                                    border.width: catalogSearchField.activeFocus ? 1.5 : 1
                                    border.color: catalogSearchField.activeFocus ? editor.colors.accent : editor.colors.border
                                }
                                Keys.onEscapePressed: event => {
                                    if (text.length > 0) { text = ""; event.accepted = true }
                                }
                            }

                            Image {
                                anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                                width: 14
                                height: 14
                                source: Qt.resolvedUrl("../../studio/icons/actions/search.svg")
                                sourceSize: Qt.size(28, 28)
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                layer.enabled: visible
                                layer.effect: MultiEffect {
                                    colorization: 1
                                    colorizationColor: catalogSearchField.activeFocus ? editor.colors.accent : editor.colors.muted
                                    autoPaddingEnabled: false
                                }
                            }

                            Button {
                                id: sdClearSearchBtn
                                visible: catalogSearchField.text.length > 0
                                anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                width: 20
                                height: 20
                                padding: 0
                                hoverEnabled: true
                                focusPolicy: Qt.NoFocus
                                onClicked: { catalogSearchField.text = ""; catalogSearchField.forceActiveFocus() }
                                background: Rectangle {
                                    radius: 5
                                    color: sdClearSearchBtn.down ? editor.colors.pressed
                                        : sdClearSearchBtn.hovered ? editor.colors.hover : "transparent"
                                }
                                contentItem: Text {
                                    text: "×"
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: sdClearSearchBtn.hovered ? editor.colors.accent : editor.colors.muted
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }

                    // Horizontal scrollable category pills with fade-in/out 4px scrollbar & DragHandler (matches Deck catalog)
                    Item {
                        id: sdPillsStrip
                        readonly property bool canScrollPills: sdPillsFlick.contentWidth > sdPillsFlick.width + 1
                        readonly property bool pillsDragging: sdPillsDragHandler.active || sdPillsScrollBar.pressed
                        Layout.fillWidth: true
                        Layout.preferredHeight: canScrollPills ? 46 : 30
                        Layout.bottomMargin: canScrollPills ? -8 : 0
                        clip: true

                        HoverHandler {
                            id: sdPillsHover
                            cursorShape: sdPillsStrip.pillsDragging ? Qt.ClosedHandCursor
                                : sdPillsStrip.canScrollPills ? Qt.OpenHandCursor : Qt.ArrowCursor
                            onHoveredChanged: if (hovered && sdPillsStrip.canScrollPills) sdPillsScrollBar.reveal()
                        }

                        DragHandler {
                            id: sdPillsDragHandler
                            target: null
                            enabled: sdPillsStrip.canScrollPills
                            xAxis.enabled: true
                            yAxis.enabled: false
                            cursorShape: Qt.ClosedHandCursor
                            grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.CanTakeOverFromHandlersOfDifferentType
                            property real startContentX: 0
                            onActiveChanged: {
                                if (active) startContentX = sdPillsFlick.contentX
                                sdPillsScrollBar.reveal()
                            }
                            onActiveTranslationChanged: {
                                if (!active) return
                                const maxX = Math.max(0, sdPillsFlick.contentWidth - sdPillsFlick.width)
                                sdPillsFlick.contentX = Math.max(0, Math.min(maxX, startContentX - activeTranslation.x))
                                sdPillsScrollBar.reveal()
                            }
                        }

                        Flickable {
                            id: sdPillsFlick
                            anchors {
                                left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom
                                bottomMargin: sdPillsStrip.canScrollPills ? 16 : 0
                            }
                            contentWidth: catPillsRow.implicitWidth
                            contentHeight: height
                            flickableDirection: Flickable.HorizontalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: false
                            clip: true

                            ScrollBar.horizontal: ScrollBar {
                                id: sdPillsScrollBar
                                parent: sdPillsStrip
                                x: 0
                                y: sdPillsFlick.height + Math.round((sdPillsStrip.height - sdPillsFlick.height - height) / 2)
                                width: sdPillsStrip.width
                                height: 4
                                implicitHeight: 4
                                padding: 0
                                leftPadding: 2
                                rightPadding: 2
                                minimumSize: 0.14
                                z: 5
                                hoverEnabled: true
                                policy: ScrollBar.AsNeeded
                                readonly property bool canScroll: sdPillsStrip.canScrollPills && size > 0 && size < 0.999
                                property bool scrollingRecent: false
                                readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed || sdPillsHover.hovered || sdPillsDragHandler.active)
                                visible: canScroll
                                function reveal() {
                                    if (!canScroll) return
                                    scrollingRecent = true
                                    sdPillsHideTimer.restart()
                                }
                                onCanScrollChanged: if (!canScroll) { sdPillsHideTimer.stop(); scrollingRecent = false }
                                onPositionChanged: if (canScroll) reveal()
                                onActiveChanged: if (active && canScroll) reveal()
                                Timer { id: sdPillsHideTimer; interval: 1200; repeat: false; onTriggered: sdPillsScrollBar.scrollingRecent = false }
                                contentItem: Rectangle {
                                    implicitHeight: 4; implicitWidth: 28; radius: 2
                                    color: sdPillsScrollBar.pressed ? editor.colors.accent : editor.colors.muted
                                    opacity: !sdPillsScrollBar.shown ? 0.0 : sdPillsScrollBar.pressed ? 0.68 : sdPillsScrollBar.hovered ? 0.50 : 0.34
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: sdPillsScrollBar.shown ? 130 : 280
                                            easing.type: sdPillsScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad
                                        }
                                    }
                                }
                                background: Rectangle { implicitHeight: 4; radius: 2; color: "transparent" }
                            }

                            RowLayout {
                                id: catPillsRow
                                height: parent.height
                                spacing: 6
                                Repeater {
                                    model: SD.ACTION_CATEGORIES
                                    delegate: Button {
                                        id: catPill
                                        required property var modelData
                                        objectName: "sdCatPill_" + modelData.id
                                        readonly property bool isActive: editor.activeCategory === modelData.id
                                        implicitHeight: 28
                                        leftPadding: 12
                                        rightPadding: 12
                                        hoverEnabled: true
                                        focusPolicy: Qt.NoFocus
                                        onClicked: editor.activeCategory = modelData.id
                                        background: Rectangle {
                                            radius: 14
                                            color: catPill.isActive ? editor.colors.accent
                                                : catPill.hovered ? editor.colors.hover : editor.colors.surface
                                            border.width: 1
                                            border.color: catPill.isActive ? editor.colors.accent : editor.colors.border
                                        }
                                        contentItem: Text {
                                            text: editor.tr(catPill.modelData.labelKey, null, catPill.modelData.fallback)
                                            font.pixelSize: 12
                                            font.bold: catPill.isActive
                                            color: catPill.isActive ? editor.colors.onAccent : editor.colors.text
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Framed grouped actions container (matches Deck widget library Rectangle bg + border + category sections)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 10
                        color: editor.colors.bg
                        border.width: 1
                        border.color: editor.colors.border
                        clip: true

                        ScrollView {
                            id: sdCatalogScroll
                            anchors.fill: parent
                            anchors.margins: 6
                            clip: true
                            contentWidth: availableWidth
                            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                            ScrollBar.vertical: ScrollBar {
                                id: sdCatalogScrollBar
                                readonly property bool canScroll: size > 0 && size < 0.999
                                property bool scrollingRecent: false
                                readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                                parent: sdCatalogScroll
                                x: sdCatalogScroll.width - width
                                y: sdCatalogScroll.topPadding
                                height: sdCatalogScroll.availableHeight
                                z: 5
                                width: 5
                                implicitWidth: 5
                                padding: 0
                                topPadding: 2
                                bottomPadding: 2
                                policy: ScrollBar.AsNeeded
                                visible: canScroll
                                hoverEnabled: true
                                minimumSize: 0.12
                                onCanScrollChanged: if (!canScroll) { sdCatScrollHideTimer.stop(); scrollingRecent = false }
                                onPositionChanged: if (canScroll) { scrollingRecent = true; sdCatScrollHideTimer.restart() }
                                onActiveChanged: if (active && canScroll) { scrollingRecent = true; sdCatScrollHideTimer.restart() }
                                Timer { id: sdCatScrollHideTimer; interval: 450; repeat: false; onTriggered: sdCatalogScrollBar.scrollingRecent = false }
                                contentItem: Rectangle {
                                    implicitWidth: 5; implicitHeight: 24; radius: 2.5
                                    color: sdCatalogScrollBar.pressed ? editor.colors.accent : editor.colors.muted
                                    opacity: !sdCatalogScrollBar.shown ? 0.0 : sdCatalogScrollBar.pressed ? 0.68 : sdCatalogScrollBar.hovered ? 0.50 : 0.30
                                    Behavior on opacity { NumberAnimation { duration: sdCatalogScrollBar.shown ? 110 : 240; easing.type: sdCatalogScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad } }
                                }
                                background: Rectangle { implicitWidth: 5; radius: 2.5; color: "transparent" }
                            }

                            ColumnLayout {
                                width: Math.max(0, sdCatalogScroll.availableWidth - (sdCatalogScrollBar.canScroll ? 8 : 0))
                                spacing: 10

                                // Empty state
                                ColumnLayout {
                                    visible: editor.actionSections.length === 0
                                    Layout.fillWidth: true
                                    Layout.topMargin: 20
                                    spacing: 8

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: editor.catalogQuery.trim().length > 0
                                            ? editor.tr("streamdeck.catalog.emptySearch", { query: editor.catalogQuery.trim() }, "Aucune action ne correspond à « " + editor.catalogQuery.trim() + " »")
                                            : editor.tr("streamdeck.catalog.emptyCategory", null, "Aucune action dans cette catégorie")
                                        font.pixelSize: 12
                                        color: editor.colors.muted
                                        textFormat: Text.PlainText
                                    }

                                    RowLayout {
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 8
                                        Studio.StudioButton {
                                            visible: editor.activeCategory !== "all"
                                            text: editor.tr("streamdeck.catalog.showAll", null, "Voir tous les résultats")
                                            implicitHeight: 28
                                            onClicked: editor.activeCategory = "all"
                                        }
                                        Studio.StudioButton {
                                            visible: editor.catalogQuery.trim().length > 0
                                            text: editor.tr("streamdeck.catalog.clearSearch", null, "Effacer la recherche")
                                            implicitHeight: 28
                                            onClicked: editor.catalogQuery = ""
                                        }
                                    }
                                }

                                // Category sections (icon + title + count + divider + vertical action cards)
                                Repeater {
                                    model: editor.actionSections
                                    delegate: ColumnLayout {
                                        id: catSection
                                        required property var modelData
                                        objectName: "sdCatalogSection_" + modelData.id
                                        Layout.fillWidth: true
                                        spacing: 6

                                        RowLayout {
                                            visible: editor.actionSections.length > 1
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Image {
                                                visible: !!catSection.modelData.icon
                                                Layout.preferredWidth: 13
                                                Layout.preferredHeight: 13
                                                Layout.alignment: Qt.AlignVCenter
                                                source: catSection.modelData.icon ? editor.iconUrlFor(catSection.modelData.icon) : ""
                                                sourceSize: Qt.size(26, 26)
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                opacity: catSection.modelData.brand ? 1.0 : 0.85
                                                layer.enabled: !catSection.modelData.brand
                                                layer.effect: MultiEffect {
                                                    colorization: 1
                                                    colorizationColor: editor.colors.muted
                                                    autoPaddingEnabled: false
                                                }
                                            }

                                            Text {
                                                text: catSection.modelData.title
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: editor.colors.text
                                                textFormat: Text.PlainText
                                            }

                                            Text {
                                                text: String(catSection.modelData.items.length)
                                                font.pixelSize: 10
                                                color: editor.colors.muted
                                                textFormat: Text.PlainText
                                            }

                                            Rectangle {
                                                Layout.fillWidth: true
                                                height: 1
                                                color: editor.colors.border
                                                opacity: 0.55
                                            }
                                        }

                                        GridLayout {
                                            Layout.fillWidth: true
                                            columns: Math.max(2, Math.floor(Math.max(280, sdCatalogScroll.availableWidth - 10) / 150))
                                            columnSpacing: 8
                                            rowSpacing: 8

                                            Repeater {
                                                model: catSection.modelData.items
                                                delegate: Rectangle {
                                                    id: actCard
                                                    required property var modelData
                                                    objectName: "sdCatalogAction_" + modelData.id
                                                    readonly property bool isCurrentAction: editor.activeKeyCfg.actionType === modelData.id
                                                    Layout.fillWidth: true
                                                    Layout.minimumWidth: 120
                                                    Layout.preferredHeight: 82
                                                    implicitHeight: 82
                                                    radius: 10
                                                    color: isCurrentAction ? editor.colors.selected
                                                        : cardArea.containsMouse ? editor.colors.hover : editor.colors.surface
                                                    border.width: isCurrentAction ? 1.5 : 1
                                                    border.color: isCurrentAction ? editor.colors.accent
                                                        : cardArea.containsMouse ? editor.colors.accent : editor.colors.border

                                                    ColumnLayout {
                                                        anchors.fill: parent
                                                        anchors.margins: 9
                                                        spacing: 6

                                                        RowLayout {
                                                            Layout.fillWidth: true
                                                            spacing: 6

                                                            Rectangle {
                                                                width: 30; height: 30; radius: 8
                                                                color: editor.colors.panel
                                                                border.width: 1
                                                                border.color: editor.colors.border
                                                                Item {
                                                                    anchors.centerIn: parent
                                                                    width: 16; height: 16
                                                                    Image {
                                                                        id: actIconImg
                                                                        anchors.fill: parent
                                                                        source: editor.iconUrlFor(actCard.modelData.defaultIcon || "studio/icons/pages/shortcuts.svg")
                                                                        sourceSize: Qt.size(32, 32)
                                                                        fillMode: Image.PreserveAspectFit
                                                                        visible: false
                                                                    }
                                                                    MultiEffect {
                                                                        anchors.fill: actIconImg
                                                                        source: actIconImg
                                                                        colorization: 1.0
                                                                        colorizationColor: editor.colors.accentText
                                                                    }
                                                                }
                                                            }

                                                            Item { Layout.fillWidth: true }

                                                            Rectangle {
                                                                radius: 6
                                                                implicitWidth: cardBadgeTxt.implicitWidth + 8
                                                                implicitHeight: 18
                                                                color: actCard.modelData.isPlugin ? editor.colors.selected : editor.colors.panel
                                                                border.width: 1
                                                                border.color: actCard.modelData.isPlugin ? editor.colors.accent : editor.colors.border
                                                                Text {
                                                                    id: cardBadgeTxt
                                                                    anchors.centerIn: parent
                                                                    text: actCard.modelData.isPlugin
                                                                        ? "Plugin"
                                                                        : String(actCard.modelData.group || "").toUpperCase()
                                                                    font.pixelSize: 9
                                                                    font.bold: true
                                                                    color: actCard.modelData.isPlugin ? editor.colors.accentText : editor.colors.muted
                                                                    textFormat: Text.PlainText
                                                                }
                                                            }
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            text: actCard.modelData.labelKey
                                                                ? editor.tr(actCard.modelData.labelKey, null, actCard.modelData.fallback)
                                                                : actCard.modelData.fallback
                                                            font.pixelSize: 12
                                                            font.bold: true
                                                            color: editor.colors.text
                                                            elide: Text.ElideRight
                                                            textFormat: Text.PlainText
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: cardArea
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: editor.dragActive ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                                        property real pressX: 0
                                                        property real pressY: 0
                                                        onPressed: mouse => { pressX = mouse.x; pressY = mouse.y }
                                                        onPositionChanged: mouse => {
                                                            if (!(mouse.buttons & Qt.LeftButton)) return
                                                            const dist = Math.hypot(mouse.x - pressX, mouse.y - pressY)
                                                            if (!editor.dragActive && dist >= 8) {
                                                                editor.dragActive = true
                                                                editor.dragSourceIndex = -1
                                                                editor.dragCatalogActionId = actCard.modelData.id
                                                                editor.dragVisual = {
                                                                    label: actCard.modelData.labelKey
                                                                        ? editor.tr(actCard.modelData.labelKey, null, actCard.modelData.fallback)
                                                                        : actCard.modelData.fallback,
                                                                    iconPath: actCard.modelData.defaultIcon || "",
                                                                    bg: editor.colors.selected,
                                                                    fg: editor.colors.text,
                                                                    accent: editor.colors.accent
                                                                }
                                                            }
                                                            if (editor.dragActive) {
                                                                const pt = actCard.mapToItem(centerSplit, mouse.x, mouse.y)
                                                                editor.dragX = pt.x
                                                                editor.dragY = pt.y
                                                                editor.dragTargetIndex = editor.hitKeyIndexAtCenter(pt.x, pt.y)
                                                            }
                                                        }
                                                        onReleased: {
                                                            if (editor.dragActive) {
                                                                editor.finishDrag()
                                                            } else {
                                                                editor.assignActionToKey(editor.selectedKeyIndex, actCard.modelData.id, true)
                                                            }
                                                        }
                                                        onCanceled: editor.cancelDrag()
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Smooth floating drag ghost (covers both grid-to-grid moves & catalog-to-grid drops)
        Rectangle {
            id: dragGhost
            visible: editor.dragActive && !!editor.dragVisual
            z: 999
            width: Math.max(56, previewContainer.tilePx)
            height: width
            x: editor.dragX - width / 2
            y: editor.dragY - height / 2
            radius: 10
            opacity: 0.88
            scale: 1.06
            color: editor.dragVisual ? editor.dragVisual.bg : editor.colors.selected
            border.width: 2
            border.color: editor.colors.accent

            Behavior on x { NumberAnimation { duration: 40; easing.type: Easing.OutQuad } }
            Behavior on y { NumberAnimation { duration: 40; easing.type: Easing.OutQuad } }

            Item {
                visible: !!(editor.dragVisual && editor.dragVisual.iconPath)
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -7
                width: Math.round(parent.width * 0.36)
                height: width
                Image {
                    id: ghostIcon
                    anchors.fill: parent
                    source: editor.dragVisual ? editor.iconUrlFor(editor.dragVisual.iconPath) : ""
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectFit
                    visible: false
                }
                MultiEffect {
                    anchors.fill: ghostIcon
                    source: ghostIcon
                    colorization: 1.0
                    colorizationColor: editor.dragVisual ? editor.dragVisual.fg : "#ffffff"
                }
            }

            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 4
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.pixelSize: 10
                font.bold: true
                color: editor.dragVisual ? editor.dragVisual.fg : "#ffffff"
                text: editor.dragVisual ? (editor.dragVisual.label || "") : ""
                textFormat: Text.PlainText
            }
        }
    }

    // =========================================================================
    // PANE 3 (RIGHT) — Dedicated Button / Action Inspector
    // =========================================================================
    Rectangle {
        SplitView.preferredWidth: 332
        SplitView.minimumWidth: 292
        SplitView.maximumWidth: 462
        radius: 12
        color: editor.colors.panel
        border.width: 1
        border.color: editor.colors.border

        ScrollView {
            anchors.fill: parent
            anchors.margins: 12
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                width: parent.width
                spacing: 12

                // Identity header for selected button
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: editor.selectedKeyIndices.length > 1
                                ? editor.tr("streamdeck.inspector.multiTitle", { count: editor.selectedKeyIndices.length }, editor.selectedKeyIndices.length + " touches sélectionnées")
                                : editor.tr("streamdeck.inspector.title", { index: editor.selectedKeyIndex + 1 }, "Touche #" + (editor.selectedKeyIndex + 1))
                            font.pixelSize: 16
                            font.bold: true
                            color: editor.colors.text
                            textFormat: Text.PlainText
                        }
                        Text {
                            text: editor.activeActionDef
                                ? (editor.activeActionDef.labelKey
                                    ? editor.tr(editor.activeActionDef.labelKey, null, editor.activeActionDef.fallback)
                                    : editor.activeActionDef.fallback)
                                : ""
                            font.pixelSize: 11
                            color: editor.colors.muted
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            textFormat: Text.PlainText
                        }
                    }
                    Studio.StudioButton {
                        objectName: "sdTestKeyBtn"
                        text: editor.tr("streamdeck.inspector.test", null, "Tester l'appui")
                        implicitHeight: 30
                        enabled: editor.activeKeyCfg.actionType !== "none"
                        onClicked: {
                            if (editor.serial && typeof editor.triggerKeyReal === "function")
                                editor.triggerKeyReal(editor.serial, editor.selectedKeyIndex)
                        }
                    }
                }

                // Action selector
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text {
                        text: editor.tr("streamdeck.inspector.action", null, "Action")
                        font.pixelSize: 12
                        font.bold: true
                        color: editor.colors.muted
                        textFormat: Text.PlainText
                    }
                    Studio.StudioComboBox {
                        objectName: "sdActionCombo"
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.unifiedActions.map(a => a.labelKey ? editor.tr(a.labelKey, null, a.fallback) : a.fallback)
                        currentIndex: {
                            const idx = editor.unifiedActions.findIndex(a => a.id === editor.activeKeyCfg.actionType)
                            return idx >= 0 ? idx : 0
                        }
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.unifiedActions.length)
                                editor.updateSelectedKey({ actionType: editor.unifiedActions[idx].id })
                        }
                    }
                }

                // OBS Scene
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "obs_scene" || editor.activeKeyCfg.actionType === "obs_source_toggle"
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.param.obsScene", null, "Scène OBS"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: Array.isArray(editor.obsScenesList) && editor.obsScenesList.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.obsScenesList
                        currentIndex: Math.max(0, editor.obsScenesList.indexOf(String(editor.activeKeyCfg.params.sceneName || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.obsScenesList.length)
                                editor.updateSelectedKey({ params: { sceneName: editor.obsScenesList[idx] } })
                        }
                    }
                    TextField {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: editor.colors.text
                        placeholderTextColor: editor.colors.muted
                        placeholderText: editor.tr("streamdeck.param.scenePlaceholder", null, "Nom exact de la scène OBS…")
                        text: String(editor.activeKeyCfg.params.sceneName || "")
                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onEditingFinished: editor.updateSelectedKey({ params: { sceneName: text.trim() } })
                    }
                }

                // OBS Source
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "obs_source_toggle" || editor.activeKeyCfg.actionType === "obs_filter_toggle"
                    Layout.fillWidth: true
                    spacing: 4
                    readonly property var sourcesForScene: {
                        const s = String(editor.activeKeyCfg.params.sceneName || "")
                        return (typeof editor.obsSceneSourcesProvider === "function" && s) ? editor.obsSceneSourcesProvider(s) : []
                    }
                    Text { text: editor.tr("streamdeck.param.obsSource", null, "Source OBS"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: parent.sourcesForScene.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: parent.sourcesForScene
                        currentIndex: Math.max(0, parent.sourcesForScene.indexOf(String(editor.activeKeyCfg.params.sourceName || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < parent.sourcesForScene.length)
                                editor.updateSelectedKey({ params: { sourceName: parent.sourcesForScene[idx] } })
                        }
                    }
                    TextField {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: editor.colors.text
                        placeholderTextColor: editor.colors.muted
                        placeholderText: editor.tr("streamdeck.param.sourcePlaceholder", null, "Nom de la source OBS…")
                        text: String(editor.activeKeyCfg.params.sourceName || "")
                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onEditingFinished: editor.updateSelectedKey({ params: { sourceName: text.trim() } })
                    }
                }

                // OBS Filter
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "obs_filter_toggle"
                    Layout.fillWidth: true
                    spacing: 4
                    readonly property var filtersForSource: {
                        const s = String(editor.activeKeyCfg.params.sourceName || "")
                        return (typeof editor.obsSourceFiltersProvider === "function" && s) ? editor.obsSourceFiltersProvider(s) : []
                    }
                    Text { text: editor.tr("streamdeck.param.obsFilter", null, "Filtre OBS"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: parent.filtersForSource.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: parent.filtersForSource
                        currentIndex: Math.max(0, parent.filtersForSource.indexOf(String(editor.activeKeyCfg.params.filterName || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < parent.filtersForSource.length)
                                editor.updateSelectedKey({ params: { filterName: parent.filtersForSource[idx] } })
                        }
                    }
                    TextField {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: editor.colors.text
                        placeholderTextColor: editor.colors.muted
                        placeholderText: editor.tr("streamdeck.param.filterPlaceholder", null, "Nom du filtre OBS…")
                        text: String(editor.activeKeyCfg.params.filterName || "")
                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onEditingFinished: editor.updateSelectedKey({ params: { filterName: text.trim() } })
                    }
                }

                // OBS Macro
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "obs_macro"
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.param.obsMacro", null, "Macro OBS (widget existant)"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: Array.isArray(editor.obsMacrosList) && editor.obsMacrosList.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.obsMacrosList.map(m => m.title)
                        currentIndex: Math.max(0, editor.obsMacrosList.findIndex(m => m.wid === String(editor.activeKeyCfg.params.macroWid || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.obsMacrosList.length)
                                editor.updateSelectedKey({ params: { macroWid: editor.obsMacrosList[idx].wid, macroName: editor.obsMacrosList[idx].title } })
                        }
                    }
                    Text {
                        visible: !Array.isArray(editor.obsMacrosList) || editor.obsMacrosList.length === 0
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font.pixelSize: 12
                        color: editor.colors.muted
                        text: editor.tr("streamdeck.param.noMacros", null, "Crée un widget Macro OBS dans Pages et widgets pour le sélectionner ici.")
                    }
                }

                // Audio Mute
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "audio_mute"
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.param.audioNode", null, "Périphérique / source PipeWire"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: Array.isArray(editor.audioNodesList) && editor.audioNodesList.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.audioNodesList.map(n => n.label)
                        currentIndex: Math.max(0, editor.audioNodesList.findIndex(n => n.key === String(editor.activeKeyCfg.params.nodeKey || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.audioNodesList.length)
                                editor.updateSelectedKey({ params: { nodeKey: editor.audioNodesList[idx].key, nodeLabel: editor.audioNodesList[idx].label } })
                        }
                    }
                }

                // Deck Page
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "deck_page"
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.param.deckPage", null, "Page EdgeDeck cible"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: Array.isArray(editor.deckPagesList) && editor.deckPagesList.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: editor.deckPagesList.map(p => p.name)
                        currentIndex: Math.max(0, editor.deckPagesList.findIndex(p => p.pid === String(editor.activeKeyCfg.params.pageId || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < editor.deckPagesList.length)
                                editor.updateSelectedKey({ params: { pageId: editor.deckPagesList[idx].pid, pageName: editor.deckPagesList[idx].name } })
                        }
                    }
                }

                // SD internal page
                ColumnLayout {
                    visible: editor.activeKeyCfg.actionType === "sd_page"
                    Layout.fillWidth: true
                    spacing: 4
                    readonly property var sdPages: editor.deviceCfg && Array.isArray(editor.deviceCfg.pages) ? editor.deviceCfg.pages : []
                    Text { text: editor.tr("streamdeck.param.sdPage", null, "Page interne Stream Deck"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        visible: parent.sdPages.length > 0
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: parent.sdPages.map(p => p.name)
                        currentIndex: Math.max(0, parent.sdPages.findIndex(p => p.id === String(editor.activeKeyCfg.params.targetPageId || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < parent.sdPages.length)
                                editor.updateSelectedKey({ params: { targetPageId: parent.sdPages[idx].id, targetPageName: parent.sdPages[idx].name } })
                        }
                    }
                }

                // Declarative auto-generated parameters for M07 plugin actions
                Repeater {
                    model: (editor.activeActionDef && editor.activeActionDef.isPlugin && Array.isArray(editor.activeActionDef.params))
                        ? editor.activeActionDef.params : []
                    delegate: ColumnLayout {
                        id: dynParam
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 4
                        readonly property string pKey: String(modelData.key || "")
                        readonly property string pType: String(modelData.type || "string")
                        readonly property var sourceOpts: modelData.source ? editor.optionsForParamSource(modelData.source) : []
                        readonly property var curVal: editor.activeKeyCfg.params && editor.activeKeyCfg.params[pKey] !== undefined
                            ? editor.activeKeyCfg.params[pKey]
                            : (modelData.default !== undefined ? modelData.default : (pType === "bool" ? false : (pType === "int" ? 0 : "")))

                        function commitParam(val) {
                            const patch = {}
                            patch[pKey] = val
                            editor.updateSelectedKey({ params: patch })
                        }

                        Text {
                            text: String(dynParam.modelData.label || dynParam.pKey)
                            font.pixelSize: 12
                            color: editor.colors.muted
                            textFormat: Text.PlainText
                        }

                        Studio.StudioComboBox {
                            visible: dynParam.pType === "string" && dynParam.sourceOpts.length > 0
                            Layout.fillWidth: true
                            popupZoom: editor.zoom
                            model: dynParam.sourceOpts
                            currentIndex: Math.max(0, dynParam.sourceOpts.indexOf(String(dynParam.curVal || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < dynParam.sourceOpts.length)
                                    dynParam.commitParam(dynParam.sourceOpts[idx])
                            }
                        }

                        TextField {
                            visible: dynParam.pType === "string" || dynParam.pType === "color"
                            Layout.fillWidth: true
                            implicitHeight: 34
                            font.pixelSize: 13
                            color: editor.colors.text
                            placeholderTextColor: editor.colors.muted
                            placeholderText: String(dynParam.modelData.placeholder || "")
                            text: String(dynParam.curVal || "")
                            background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                            onEditingFinished: dynParam.commitParam(text.trim())
                        }

                        Studio.StudioComboBox {
                            visible: dynParam.pType === "select" && Array.isArray(dynParam.modelData.options)
                            Layout.fillWidth: true
                            popupZoom: editor.zoom
                            model: Array.isArray(dynParam.modelData.options) ? dynParam.modelData.options : []
                            currentIndex: Math.max(0, model.indexOf(String(dynParam.curVal || "")))
                            onActivated: idx => {
                                if (idx >= 0 && idx < model.length) dynParam.commitParam(model[idx])
                            }
                        }

                        Studio.StudioSwitch {
                            visible: dynParam.pType === "bool"
                            checked: !!dynParam.curVal
                            onToggled: dynParam.commitParam(checked)
                        }

                        Studio.StudioSlider {
                            visible: dynParam.pType === "int"
                            Layout.fillWidth: true
                            from: Number.isFinite(dynParam.modelData.min) ? dynParam.modelData.min : 0
                            to: Number.isFinite(dynParam.modelData.max) ? dynParam.modelData.max : 100
                            stepSize: 1
                            value: Number(dynParam.curVal) || 0
                            onMoved: dynParam.commitParam(Math.round(value))
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: editor.colors.border }

                // Appearance: Label, Icon, Colors
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.inspector.label", null, "Libellé personnalisé"); font.pixelSize: 12; color: editor.colors.muted }
                    TextField {
                        objectName: "sdKeyLabelInput"
                        Layout.fillWidth: true
                        implicitHeight: 34
                        font.pixelSize: 13
                        color: editor.colors.text
                        placeholderTextColor: editor.colors.muted
                        placeholderText: editor.tr("streamdeck.inspector.labelPlaceholder", null, "Automatique si vide…")
                        text: editor.activeKeyCfg.label || ""
                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                        onEditingFinished: editor.updateSelectedKey({ label: text.trim() })
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.inspector.icon", null, "Icône"); font.pixelSize: 12; color: editor.colors.muted }
                    Studio.StudioComboBox {
                        Layout.fillWidth: true
                        popupZoom: editor.zoom
                        model: SD.ICON_PRESETS.map(p => p.label)
                        currentIndex: Math.max(0, SD.ICON_PRESETS.findIndex(p => p.path === (editor.activeKeyCfg.iconPath || "")))
                        onActivated: idx => {
                            if (idx >= 0 && idx < SD.ICON_PRESETS.length)
                                editor.updateSelectedKey({ iconPath: SD.ICON_PRESETS[idx].path })
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.inspector.bgColor", null, "Couleur de fond"); font.pixelSize: 12; color: editor.colors.muted }
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: editor.colorSwatches
                            delegate: Rectangle {
                                required property string modelData
                                width: 24; height: 24; radius: 6
                                color: modelData || editor.colors.surface
                                border.width: (editor.activeKeyCfg.bgColor || "") === modelData ? 2 : 1
                                border.color: (editor.activeKeyCfg.bgColor || "") === modelData ? editor.colors.accent : editor.colors.border
                                Text { anchors.centerIn: parent; visible: modelData === ""; text: "A"; font.pixelSize: 10; color: editor.colors.muted }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: editor.updateSelectedKey({ bgColor: modelData })
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text { text: editor.tr("streamdeck.inspector.accentColor", null, "Couleur d'accent / actif"); font.pixelSize: 12; color: editor.colors.muted }
                    RowLayout {
                        spacing: 6
                        Repeater {
                            model: editor.accentSwatches
                            delegate: Rectangle {
                                required property string modelData
                                width: 24; height: 24; radius: 6
                                color: modelData || editor.colors.accent
                                border.width: (editor.activeKeyCfg.activeColor || "") === modelData ? 2 : 1
                                border.color: (editor.activeKeyCfg.activeColor || "") === modelData ? editor.colors.text : editor.colors.border
                                Text { anchors.centerIn: parent; visible: modelData === ""; text: "A"; font.pixelSize: 10; color: "#ffffff" }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: editor.updateSelectedKey({ activeColor: modelData })
                                }
                            }
                        }
                    }
                }

                Studio.StudioButton {
                    objectName: "sdClearKeyBtn"
                    Layout.fillWidth: true
                    text: editor.tr("streamdeck.inspector.clear", null, "Vider la touche")
                    onClicked: editor.deleteSelectedKey()
                }
            }
        }
    }
}
