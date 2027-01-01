import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../../design" as Design
import "../../studio" as Studio
import "../../studio/StudioPalette.js" as StudioPalette
import "../../studio/PageReorder.js" as PageReorder
import "StreamDeck.js" as SD

// Embedded in StudioPages when a Stream Deck device is selected in the unified device list.
// 3-pane layout matching Deck screens (StudioPageList · StudioCanvasCatalog · StudioWidgetProperties):
// collapsible Pages column · Top Toolbar + Preview + collapsible Action Library · dockable Fold Inspector.
SplitView {
    id: editor
    orientation: Qt.Horizontal

    property var colors: StudioPalette.fallback
    readonly property var studioThemeScope: ({ colors: colors })
    property var i18n: null
    property var win: null
    property real zoom: 1

    // Unified device switcher props (same list as StudioPageList / StudioHeader)
    property var deckDisplays: []
    property bool hideDeviceSelector: false
    property bool inlineEmbedded: false
    property string editedDeckDisplay: ""
    property bool showBackToDeck: false
    signal selectDeviceRequested(var entry)
    signal backToDeckRequested()

    // Selected Stream Deck runtime bindings
    property string serial: ""
    property var device: null
    property var deviceCfg: null
    property int configRevision: 0
    property int liveRevision: 0
    property var pluginActions: []
    property bool canUndo: false
    property bool canRedo: false
    property int undoCount: 0
    property int redoCount: 0
    property var liveStateProvider: null
    property bool pickingImage: false
    signal pickImageRequested(string fieldName, string currentPath)
    property var obsScenesList: []
    property var obsInputsList: []
    property var obsCollectionsList: []
    property var obsProfilesList: []
    property var cameraDevicesList: []
    property var cameraPresetsProvider: null
    property var obsSceneSourcesProvider: null
    property var obsSourceFiltersProvider: null
    property var obsMacrosList: []
    property var sharedMacrosList: []
    property var createMacroReal: null
    property var updateMacroReal: null
    property var deleteMacroReal: null
    property var openMacroEditorReal: null
    property var confirmDeleteHandler: null
    property var audioNodesList: []
    property var deckPagesList: []
    property var profilesList: []

    property var setDevicePageReal: null
    property var addPageReal: null
    property var duplicatePageReal: null
    property var movePageReal: null
    property var movePageToReal: null
    property var removePageReal: null
    property var renamePageReal: null
    property var setKeyReal: null
    property var setKeysBatchReal: null
    property var clearKeyReal: null
    property var clearKeysBatchReal: null
    property var swapKeysReal: null
    property var triggerKeyReal: null
    property var setDialReal: null
    property var clearDialReal: null
    property var triggerDialTurnReal: null
    property var triggerDialPressReal: null
    property var undoReal: null
    property var redoReal: null
    readonly property bool lightChrome: StudioPalette.luminance(colors.bg) > 0.45
    readonly property int hoverActionsDelayMs: (win && typeof win.pageHoverActionsDelayMs === "number" && isFinite(win.pageHoverActionsDelayMs))
        ? Math.max(0, Math.min(10000, Math.round(win.pageHoverActionsDelayMs)))
        : 2000

    // Shared layout state (mirrors StudioPages / StudioCanvasCatalog / StudioWidgetProperties)
    readonly property int collapsedPagesWidth: 48
    property real expandedPagesWidth: 224
    property real animatedPagesWidth: 224
    property bool pagesCollapsed: !!(win && win.pageListCollapsed)
    property bool pagesAnimating: false
    property bool inspectorOnLeft: !!(win && win.inspectorOnLeft)
    property bool inspectorMovedToLeft: false
    property bool localCanvasMaximized: false
    readonly property bool canvasMaximized: win && typeof win.canvasMaximized === "boolean" ? win.canvasMaximized : localCanvasMaximized
    property bool catalogCollapsed: !!(win && win.catalogCollapsed)
    property bool catalogCompactMode: !!(win && win.catalogCompactMode)
    property bool localAutoCollapse: false
    readonly property int collapsedCatalogHeight: 38
    readonly property int scrollBarWidth: 5
    readonly property int scrollGutter: 10

    // Selection state (supports empty selection, single selection, multi-selection)
    property int selectedKeyIndex: 0
    property var selectedKeyIndices: [0]
    onSelectedKeyIndexChanged: {
        if (selectedKeyIndex < 0) {
            if (Array.isArray(selectedKeyIndices) && selectedKeyIndices.length > 0)
                selectedKeyIndices = []
        } else if (!Array.isArray(selectedKeyIndices) || selectedKeyIndices.indexOf(selectedKeyIndex) < 0) {
            selectedKeyIndices = [selectedKeyIndex]
        }
    }
    readonly property int selectedCount: Array.isArray(selectedKeyIndices) ? selectedKeyIndices.length : 0
    readonly property bool hasSelection: selectedCount > 0 && selectedKeyIndex >= 0
    readonly property bool multiSelected: selectedCount > 1

    // Stream Deck+ rotary dial selection (mutually exclusive with key selection)
    readonly property int dialCount: editor.device && editor.device.dials > 0 ? editor.device.dials : 0
    property int selectedDialIndex: -1
    readonly property bool hasDialSelection: dialCount > 0 && selectedDialIndex >= 0 && selectedDialIndex < dialCount
    readonly property var activeDialCfg: {
        void configRevision
        if (!deviceCfg || !activePageObj || !hasDialSelection) return SD.defaultDial()
        return SD.getDialConfig(deviceCfg, activePageObj.id, selectedDialIndex)
    }

    // Page list UI state
    property string renamingPageId: ""
    property bool editingPageTitle: false
    property string pageSearchQuery: ""
    property string pageHoverActionsPid: ""

    // Quick toolbar clipboard (multi-key with relative grid offsets)
    property var clipboardKeys: []
    readonly property bool hasClipboardKeys: Array.isArray(clipboardKeys) && clipboardKeys.length > 0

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
    property real dragGrabX: 0
    property real dragGrabY: 0
    property int justDroppedIndex: -1

    // Discreet overlay toast on the Stream Deck preview (fade in/out + auto timeout)
    property string deckToastText: ""
    property bool deckToastVisible: false

    function showDeckToast(message, durationMs) {
        if (!message) return
        deckToastText = String(message)
        deckToastVisible = true
        deckToastTimer.interval = (typeof durationMs === "number" && durationMs > 0) ? durationMs : 2600
        deckToastTimer.restart()
    }

    Timer {
        id: deckToastTimer
        interval: 2600
        repeat: false
        onTriggered: editor.deckToastVisible = false
    }

    // Marquee selection state on preview canvas
    property bool marqueeActive: false
    property real marqueeStartX: 0
    property real marqueeStartY: 0
    property real marqueeEndX: 0
    property real marqueeEndY: 0

    Component.onCompleted: {
        animatedPagesWidth = pagesCollapsed ? collapsedPagesWidth : expandedPagesWidth
        if (inspectorOnLeft && !inspectorMovedToLeft) {
            editor.moveItem(2, 1)
            inspectorMovedToLeft = true
        }
    }

    function setCanvasMaximized(next) {
        const val = !!next
        if (win && typeof win.canvasMaximized === "boolean") win.canvasMaximized = val
        else localCanvasMaximized = val
    }

    function togglePagesCollapsed() {
        const nextCollapsed = !pagesCollapsed
        if (nextCollapsed && pagesPane.width >= 224)
            expandedPagesWidth = Math.max(224, Math.min(310, Math.round(pagesPane.width)))
        pagesWidthAnim.stop()
        pagesAnimating = true
        pagesCollapsed = nextCollapsed
        if (win && typeof win.pageListCollapsed === "boolean")
            win.pageListCollapsed = nextCollapsed
        pagesWidthAnim.from = pagesPane.width > 0 ? pagesPane.width : animatedPagesWidth
        pagesWidthAnim.to = nextCollapsed ? collapsedPagesWidth : expandedPagesWidth
        pagesWidthAnim.restart()
    }

    function toggleInspectorSide() {
        const nextLeft = !inspectorOnLeft
        const oldInspectorX = inspectorPane.x
        const oldCenterX = centerPane.x
        inspectorFlipAnim.stop()
        inspectorShift.x = 0
        centerShift.x = 0

        if (nextLeft && !inspectorMovedToLeft) {
            editor.moveItem(2, 1)
            inspectorMovedToLeft = true
        } else if (!nextLeft && inspectorMovedToLeft) {
            editor.moveItem(1, 2)
            inspectorMovedToLeft = false
        }
        inspectorOnLeft = nextLeft
        if (win && typeof win.inspectorOnLeft === "boolean")
            win.inspectorOnLeft = nextLeft

        Qt.callLater(function() {
            const dxInspector = oldInspectorX - inspectorPane.x
            const dxCenter = oldCenterX - centerPane.x
            if (Math.abs(dxInspector) < 1 && Math.abs(dxCenter) < 1) return
            inspectorShiftAnim.from = dxInspector
            centerShiftAnim.from = dxCenter
            inspectorShift.x = dxInspector
            centerShift.x = dxCenter
            inspectorFlipAnim.restart()
        })
    }

    function toggleCatalogCollapsed() {
        const next = !catalogCollapsed
        catalogCollapsed = next
        if (win && typeof win.catalogCollapsed === "boolean")
            win.catalogCollapsed = next
    }

    function setCatalogCompactMode(compact) {
        const next = !!compact
        catalogCompactMode = next
        if (win && typeof win.catalogCompactMode === "boolean")
            win.catalogCompactMode = next
    }

    NumberAnimation {
        id: pagesWidthAnim
        target: editor
        property: "animatedPagesWidth"
        duration: 210
        easing.type: Easing.OutCubic
        onFinished: editor.pagesAnimating = false
    }

    ParallelAnimation {
        id: inspectorFlipAnim
        NumberAnimation { id: inspectorShiftAnim; target: inspectorShift; property: "x"; to: 0; duration: 240; easing.type: Easing.OutCubic }
        NumberAnimation { id: centerShiftAnim; target: centerShift; property: "x"; to: 0; duration: 240; easing.type: Easing.OutCubic }
    }

    function isKeySelected(idx) {
        return Array.isArray(selectedKeyIndices) && selectedKeyIndices.indexOf(idx) >= 0
    }

    function clearSelection() {
        selectedKeyIndices = []
        selectedKeyIndex = -1
        selectedDialIndex = -1
    }

    function selectDial(idx) {
        if (idx < 0 || idx >= dialCount) return
        selectedKeyIndices = []
        selectedKeyIndex = -1
        selectedDialIndex = idx
    }

    function updateSelectedDial(patch) {
        if (!serial || !activePageObj || !hasDialSelection || typeof setDialReal !== "function") return
        const base = SD.getDialConfig(deviceCfg, activePageObj.id, selectedDialIndex)
        const merged = Object.assign({}, base, patch)
        if (patch.params !== undefined) merged.params = Object.assign({}, base.params || {}, patch.params)
        setDialReal(serial, activePageObj.id, selectedDialIndex, merged)
    }

    function selectAllKeys() {
        const total = device ? device.keys : 0
        if (total <= 0) return
        const all = []
        for (let i = 0; i < total; ++i) all.push(i)
        selectedKeyIndices = all
        selectedKeyIndex = 0
    }

    function selectKey(idx, modifiers) {
        const total = device ? device.keys : 15
        if (idx < 0 || idx >= total) return
        selectedDialIndex = -1
        const ctrl = !!(modifiers & Qt.ControlModifier)
        const shift = !!(modifiers & Qt.ShiftModifier)
        if (ctrl) {
            const next = Array.isArray(selectedKeyIndices) ? selectedKeyIndices.slice() : []
            const pos = next.indexOf(idx)
            if (pos >= 0) next.splice(pos, 1)
            else next.push(idx)
            next.sort((a, b) => a - b)
            selectedKeyIndices = next
            selectedKeyIndex = next.length === 0 ? -1 : (next.indexOf(idx) >= 0 ? idx : next[0])
        } else if (shift && selectedKeyIndex >= 0) {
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

    function moveSelectionByArrow(dCol, dRow, swapWithNeighbor) {
        const cols = device ? device.cols : 5
        const rows = device ? device.rows : 3
        const total = device ? device.keys : (cols * rows)
        if (total <= 0) return
        if (!hasSelection) {
            selectKey(0, 0)
            return
        }
        const cur = selectedKeyIndex
        const c = cur % cols
        const r = Math.floor(cur / cols)
        const nc = Math.max(0, Math.min(cols - 1, c + dCol))
        const nr = Math.max(0, Math.min(rows - 1, r + dRow))
        const target = nr * cols + nc
        if (target === cur || target < 0 || target >= total) return
        if (swapWithNeighbor && serial && activePageObj && typeof swapKeysReal === "function") {
            swapKeysReal(serial, activePageObj.id, cur, target)
            selectedKeyIndex = target
            selectedKeyIndices = [target]
            triggerDropPulse(target)
        } else {
            selectedKeyIndex = target
            selectedKeyIndices = [target]
        }
    }

    function isTextEditing() {
        const item = Window.activeFocusItem
        return !!item && (item instanceof TextInput || item instanceof TextEdit)
    }

    // Keyboard shortcuts matching Deck Pages & widgets
    Shortcut {
        sequences: ["Ctrl+Z"]
        enabled: editor.visible && !editor.isTextEditing() && editor.canUndo
        onActivated: if (typeof editor.undoReal === "function") editor.undoReal()
    }
    Shortcut {
        sequences: ["Ctrl+Shift+Z"]
        enabled: editor.visible && !editor.isTextEditing() && editor.canRedo
        onActivated: if (typeof editor.redoReal === "function") editor.redoReal()
    }
    Shortcut {
        sequences: [StandardKey.Delete, "Backspace"]
        enabled: editor.visible && !editor.isTextEditing() && editor.hasAnySelectedKeyContent
        onActivated: editor.deleteSelectedKey()
    }
    Shortcut {
        sequences: [StandardKey.Copy]
        enabled: editor.visible && !editor.isTextEditing() && editor.hasAnySelectedKeyContent
        onActivated: editor.copySelectedKey()
    }
    Shortcut {
        sequences: [StandardKey.Paste]
        enabled: editor.visible && !editor.isTextEditing() && editor.hasClipboardKeys && editor.hasSelection
        onActivated: editor.pasteToSelectedKey()
    }
    Shortcut {
        sequences: ["Ctrl+A"]
        enabled: editor.visible && !editor.isTextEditing() && !!(editor.device && editor.device.keys > 0)
        onActivated: editor.selectAllKeys()
    }
    Shortcut {
        sequence: "Escape"
        enabled: editor.visible && !editor.isTextEditing() && (editor.selectedCount > 0 || editor.canvasMaximized)
        onActivated: {
            if (editor.selectedCount > 0) editor.clearSelection()
            else if (editor.canvasMaximized) editor.setCanvasMaximized(false)
        }
    }
    Shortcut {
        sequence: "Left"
        enabled: editor.visible && !editor.isTextEditing()
        onActivated: editor.moveSelectionByArrow(-1, 0, false)
    }
    Shortcut {
        sequence: "Right"
        enabled: editor.visible && !editor.isTextEditing()
        onActivated: editor.moveSelectionByArrow(1, 0, false)
    }
    Shortcut {
        sequence: "Up"
        enabled: editor.visible && !editor.isTextEditing()
        onActivated: editor.moveSelectionByArrow(0, -1, false)
    }
    Shortcut {
        sequence: "Down"
        enabled: editor.visible && !editor.isTextEditing()
        onActivated: editor.moveSelectionByArrow(0, 1, false)
    }
    Shortcut {
        sequence: "Shift+Left"
        enabled: editor.visible && !editor.isTextEditing() && editor.hasSelectedKeyContent
        onActivated: editor.moveSelectionByArrow(-1, 0, true)
    }
    Shortcut {
        sequence: "Shift+Right"
        enabled: editor.visible && !editor.isTextEditing() && editor.hasSelectedKeyContent
        onActivated: editor.moveSelectionByArrow(1, 0, true)
    }
    Shortcut {
        sequence: "Shift+Up"
        enabled: editor.visible && !editor.isTextEditing() && editor.hasSelectedKeyContent
        onActivated: editor.moveSelectionByArrow(0, -1, true)
    }
    Shortcut {
        sequence: "Shift+Down"
        enabled: editor.visible && !editor.isTextEditing() && editor.hasSelectedKeyContent
        onActivated: editor.moveSelectionByArrow(0, 1, true)
    }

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

    readonly property var pagesList: (deviceCfg && Array.isArray(deviceCfg.pages)) ? deviceCfg.pages : []
    readonly property var activePageObj: {
        void configRevision
        return deviceCfg ? SD.getDevicePage(deviceCfg, deviceCfg.activePageId) : null
    }
    readonly property int activePageIndex: {
        void configRevision
        if (!activePageObj) return -1
        return pagesList.findIndex(p => p && p.id === activePageObj.id)
    }
    readonly property var activeKeyCfg: {
        void configRevision
        if (!deviceCfg || !activePageObj || !hasSelection) return SD.defaultKey()
        return SD.getKeyConfig(deviceCfg, activePageObj.id, selectedKeyIndex)
    }
    readonly property bool hasSelectedKeyContent: hasSelection && !SD.isKeyEmpty(activeKeyCfg)
    readonly property bool hasAnySelectedKeyContent: {
        void configRevision
        if (!deviceCfg || !activePageObj || !Array.isArray(selectedKeyIndices) || selectedKeyIndices.length === 0) return false
        for (let i = 0; i < selectedKeyIndices.length; ++i) {
            const k = SD.getKeyConfig(deviceCfg, activePageObj.id, selectedKeyIndices[i])
            if (!SD.isKeyEmpty(k)) return true
        }
        return false
    }
    readonly property var pageActionCounts: {
        void configRevision
        const map = Object.create(null)
        if (!activePageObj || !activePageObj.keys) return map
        const slots = Object.keys(activePageObj.keys)
        for (let i = 0; i < slots.length; ++i) {
            const k = activePageObj.keys[slots[i]]
            if (k && k.actionType && k.actionType !== "none")
                map[k.actionType] = (map[k.actionType] || 0) + 1
        }
        return map
    }
    readonly property var unifiedActions: SD.allActions(pluginActions)
    readonly property var activeActionDef: SD.findActionDef(activeKeyCfg.actionType, pluginActions)
    readonly property string selectedCommonActionType: {
        void configRevision
        if (!hasSelection || !deviceCfg || !activePageObj) return ""
        if (!multiSelected) return activeKeyCfg.actionType || "none"
        let first = ""
        for (let i = 0; i < selectedKeyIndices.length; ++i) {
            const k = SD.getKeyConfig(deviceCfg, activePageObj.id, selectedKeyIndices[i])
            const t = (k && k.actionType) ? k.actionType : "none"
            if (i === 0) first = t
            else if (t !== first) return "__mixed__"
        }
        return first || "none"
    }
    readonly property bool selectedActionHasParams: selectedCommonActionType !== ""
        && selectedCommonActionType !== "none"
        && selectedCommonActionType !== "__mixed__"
        && SD.actionHasParams(activeActionDef)
    readonly property var currentLiveState: {
        void liveRevision
        void configRevision
        if (typeof liveStateProvider === "function" && serial)
            return liveStateProvider(serial)
        return ({})
    }

    readonly property var categoryPills: {
        void activeLocale
        return SD.buildCategoryPills(unifiedActions, catalogQuery, i18n)
    }
    readonly property int catalogTotalCount: categoryPills.length > 0 ? categoryPills[0].count : 0
    readonly property bool catalogSearchActive: catalogQuery.trim().length > 0
    readonly property var filteredCatalogActions: {
        void activeLocale
        const q = catalogQuery.trim().toLowerCase()
        const cat = activeCategory
        return unifiedActions.filter(a => {
            if (!a || a.id === "none" || a.legacy) return false
            if (cat !== "all" && SD.categoryIdForAction(a) !== cat) return false
            if (!q) return true
            const meta = SD.describeAction(a, i18n)
            const lbl = meta.title.toLowerCase()
            const catName = String(a.category || a.group || "").toLowerCase()
            const desc = meta.subtitle.toLowerCase()
            return lbl.indexOf(q) >= 0 || catName.indexOf(q) >= 0 || desc.indexOf(q) >= 0 || a.id.toLowerCase().indexOf(q) >= 0
        })
    }
    readonly property var actionSections: {
        void activeLocale
        return SD.groupActionsByCategory(filteredCatalogActions, i18n, activeCategory)
    }

    readonly property bool showDeckDisplaySelector: !hideDeviceSelector && Array.isArray(deckDisplays) && deckDisplays.length > 1
    readonly property bool useDeckDisplayCombo: {
        if (!showDeckDisplaySelector) return false
        const avail = Math.max(120, pagesPane.width - 18)
        let needed = (deckDisplays.length - 1) * 4
        for (let i = 0; i < deckDisplays.length; ++i) {
            const lbl = String(deckDisplays[i].label || deckDisplays[i].name || "")
            needed += Math.max(66, lbl.length * 8 + 20)
        }
        return needed > avail
    }
    readonly property string editedDeckDisplayLabel: {
        const list = Array.isArray(deckDisplays) ? deckDisplays : []
        const found = list.find(d => d && d.name === editedDeckDisplay)
        return found && found.label ? String(found.label) : editedDeckDisplay
    }

    function cycleDeckDisplay() {
        const list = Array.isArray(deckDisplays) ? deckDisplays : []
        if (list.length < 2) return
        const idx = list.findIndex(d => d && d.name === editedDeckDisplay)
        const next = list[(idx + 1 + list.length) % list.length]
        if (next) selectDeviceRequested(next)
    }

    onPagesCollapsedChanged: {
        if (pagesCollapsed) {
            renamingPageId = ""
            pageHoverActionsPid = ""
            sdPageListWrap.cancelDragImmediately()
        }
    }

    onVisibleChanged: {
        if (!visible) {
            renamingPageId = ""
            pageHoverActionsPid = ""
            sdPageListWrap.cancelDragImmediately()
        }
    }

    onSerialChanged: {
        selectedKeyIndex = 0
        selectedKeyIndices = [0]
        selectedDialIndex = -1
        renamingPageId = ""
        editingPageTitle = false
        pageSearchQuery = ""
        pageHoverActionsPid = ""
        sdPageListWrap.cancelDragImmediately()
        cancelDrag()
    }

    function updateSelectedKey(patch) {
        if (!serial || !activePageObj || !hasSelection) return
        const targets = selectedKeyIndices
        if (targets.length > 1 && typeof setKeysBatchReal === "function") {
            const updates = []
            for (let i = 0; i < targets.length; ++i) {
                const idx = targets[i]
                const base = SD.getKeyConfig(deviceCfg, activePageObj.id, idx)
                const merged = Object.assign({}, base, patch)
                if (patch.params !== undefined) merged.params = Object.assign({}, base.params || {}, patch.params)
                updates.push({ index: idx, key: merged })
            }
            setKeysBatchReal(serial, activePageObj.id, updates)
            return
        }
        if (typeof setKeyReal !== "function") return
        for (let i = 0; i < targets.length; ++i) {
            const idx = targets[i]
            const base = SD.getKeyConfig(deviceCfg, activePageObj.id, idx)
            const merged = Object.assign({}, base, patch)
            if (patch.params !== undefined) merged.params = Object.assign({}, base.params || {}, patch.params)
            setKeyReal(serial, activePageObj.id, idx, merged)
        }
    }

    function findFirstEmptyKeyIndex() {
        if (!deviceCfg || !activePageObj) return -1
        const total = device ? (device.keys || 0) : SD.deviceModelInfo(deviceCfg).keys
        for (let i = 0; i < total; ++i) {
            if (SD.isKeyEmpty(SD.getKeyConfig(deviceCfg, activePageObj.id, i)))
                return i
        }
        return -1
    }

    function assignActionFromLibrary(actionId) {
        if (!serial || !activePageObj || !actionId) return
        // Multi-selection: fill only empty keys in the selection, never overwrite occupied ones
        if (selectedCount > 1) {
            const emptyInSel = []
            for (let i = 0; i < selectedKeyIndices.length; ++i) {
                const idx = selectedKeyIndices[i]
                if (SD.isKeyEmpty(SD.getKeyConfig(deviceCfg, activePageObj.id, idx)))
                    emptyInSel.push(idx)
            }
            if (emptyInSel.length > 0) {
                const blank = Object.assign(SD.defaultKey(), { actionType: actionId, params: {} })
                if (emptyInSel.length > 1 && typeof setKeysBatchReal === "function") {
                    setKeysBatchReal(serial, activePageObj.id, emptyInSel.map(idx => ({ index: idx, key: Object.assign({}, blank, { params: {} }) })))
                } else if (typeof setKeyReal === "function") {
                    for (let j = 0; j < emptyInSel.length; ++j)
                        setKeyReal(serial, activePageObj.id, emptyInSel[j], Object.assign({}, blank, { params: {} }))
                }
                selectedKeyIndex = emptyInSel[0]
                selectedKeyIndices = emptyInSel
                triggerDropPulse(emptyInSel[0])
                if (emptyInSel.length < selectedCount) {
                    showDeckToast(tr("streamdeck.toast.placedEmptySelection", { count: emptyInSel.length }, "{count} touche(s) ajoutée(s) — touches occupées préservées"))
                }
                return
            }
            const nextEmpty = findFirstEmptyKeyIndex()
            if (nextEmpty >= 0) {
                assignActionToKey(nextEmpty, actionId, false)
                showDeckToast(tr("streamdeck.toast.placedNextEmpty", { key: nextEmpty + 1 }, "Ajoutée sur la touche libre #{key}"))
            } else {
                showDeckToast(tr("streamdeck.toast.pageFull", null, "Page pleine — glisse le widget sur une touche pour la remplacer"), 3200)
            }
            return
        }

        // Single selection on an empty key -> place directly
        if (hasSelection && SD.isKeyEmpty(SD.getKeyConfig(deviceCfg, activePageObj.id, selectedKeyIndex))) {
            assignActionToKey(selectedKeyIndex, actionId, false)
            return
        }

        // Selected key is already configured (or no selection) -> place on first empty slot
        const emptyIdx = findFirstEmptyKeyIndex()
        if (emptyIdx >= 0) {
            const wasOccupied = hasSelection
            assignActionToKey(emptyIdx, actionId, false)
            if (wasOccupied) {
                showDeckToast(tr("streamdeck.toast.placedNextEmpty", { key: emptyIdx + 1 }, "Ajoutée sur la touche libre #{key}"))
            }
        } else {
            showDeckToast(tr("streamdeck.toast.pageFull", null, "Page pleine — glisse le widget sur une touche pour la remplacer"), 3200)
        }
    }

    function assignActionToKey(targetIndex, actionId, applyToSelection) {
        if (!serial || !activePageObj || !actionId) return
        let targets
        if (applyToSelection && selectedCount > 1) {
            targets = selectedKeyIndices
        } else {
            const idx = targetIndex >= 0 ? targetIndex : 0
            selectedKeyIndex = idx
            selectedKeyIndices = [idx]
            targets = [idx]
        }
        const blank = Object.assign(SD.defaultKey(), { actionType: actionId, params: {} })
        if (targets.length > 1 && typeof setKeysBatchReal === "function") {
            setKeysBatchReal(serial, activePageObj.id, targets.map(idx => ({ index: idx, key: Object.assign({}, blank, { params: {} }) })))
        } else if (typeof setKeyReal === "function") {
            for (let i = 0; i < targets.length; ++i)
                setKeyReal(serial, activePageObj.id, targets[i], Object.assign({}, blank, { params: {} }))
        }
        triggerDropPulse(targets[0])
    }

    function copySelectedKey() {
        if (!deviceCfg || !activePageObj || !hasAnySelectedKeyContent) return false
        const meta = SD.deviceModelInfo(deviceCfg)
        const cols = Math.max(1, meta.cols)
        const sorted = selectedKeyIndices.slice().sort((a, b) => a - b)
        const raw = []
        let minCol = 1e9
        let minRow = 1e9
        for (let i = 0; i < sorted.length; ++i) {
            const idx = sorted[i]
            const cfg = SD.getKeyConfig(deviceCfg, activePageObj.id, idx)
            if (SD.isKeyEmpty(cfg)) continue
            const c = idx % cols
            const r = Math.floor(idx / cols)
            if (c < minCol) minCol = c
            if (r < minRow) minRow = r
            raw.push({ col: c, row: r, key: JSON.parse(JSON.stringify(cfg)) })
        }
        if (raw.length === 0) return false
        clipboardKeys = raw.map(it => ({
            dCol: it.col - minCol,
            dRow: it.row - minRow,
            key: it.key
        }))
        showDeckToast(tr("streamdeck.toast.copiedCount", { count: raw.length },
            raw.length === 1 ? "1 touche copiée" : (raw.length + " touches copiées")))
        return true
    }

    function pasteToSelectedKey() {
        if (!hasClipboardKeys || !serial || !activePageObj || !hasSelection || !deviceCfg) return false
        const meta = SD.deviceModelInfo(deviceCfg)
        const cols = Math.max(1, meta.cols)
        const rows = Math.max(1, meta.rows)
        const total = Math.max(0, meta.keys)
        const targets = selectedKeyIndices.slice().sort((a, b) => a - b)
        const updates = []
        let skipped = 0

        if (clipboardKeys.length === 1) {
            const srcKey = clipboardKeys[0].key
            for (let i = 0; i < targets.length; ++i) {
                const idx = targets[i]
                if (idx < 0 || idx >= total) continue
                if (!SD.isKeyEmpty(SD.getKeyConfig(deviceCfg, activePageObj.id, idx))) {
                    skipped++
                    continue
                }
                updates.push({ index: idx, key: JSON.parse(JSON.stringify(srcKey)) })
            }
        } else if (targets.length === 1) {
            const anchor = targets[0]
            const aCol = anchor % cols
            const aRow = Math.floor(anchor / cols)
            for (let i = 0; i < clipboardKeys.length; ++i) {
                const item = clipboardKeys[i]
                const tc = aCol + item.dCol
                const trRow = aRow + item.dRow
                if (tc < 0 || tc >= cols || trRow < 0 || trRow >= rows) continue
                const tIdx = trRow * cols + tc
                if (tIdx < 0 || tIdx >= total) continue
                if (!SD.isKeyEmpty(SD.getKeyConfig(deviceCfg, activePageObj.id, tIdx))) {
                    skipped++
                    continue
                }
                updates.push({ index: tIdx, key: JSON.parse(JSON.stringify(item.key)) })
            }
        } else {
            const limit = Math.min(clipboardKeys.length, targets.length)
            for (let i = 0; i < limit; ++i) {
                const idx = targets[i]
                if (idx < 0 || idx >= total) continue
                if (!SD.isKeyEmpty(SD.getKeyConfig(deviceCfg, activePageObj.id, idx))) {
                    skipped++
                    continue
                }
                updates.push({ index: idx, key: JSON.parse(JSON.stringify(clipboardKeys[i].key)) })
            }
        }

        if (updates.length === 0) {
            showDeckToast(tr("streamdeck.toast.pasteNoEmpty", null, "Aucun emplacement libre — les touches existantes n’ont pas été écrasées"), 3000)
            return false
        }
        if (updates.length > 1 && typeof setKeysBatchReal === "function") {
            setKeysBatchReal(serial, activePageObj.id, updates)
        } else if (typeof setKeyReal === "function") {
            for (let i = 0; i < updates.length; ++i)
                setKeyReal(serial, activePageObj.id, updates[i].index, updates[i].key)
        } else {
            return false
        }
        selectedKeyIndex = updates[0].index
        selectedKeyIndices = updates.map(u => u.index)
        triggerDropPulse(updates[0].index)
        if (skipped > 0) {
            showDeckToast(tr("streamdeck.toast.pastedPartial", { pasted: updates.length, skipped: skipped },
                updates.length + " collée(s) · " + skipped + " occupée(s) préservée(s)"))
        } else {
            showDeckToast(tr("streamdeck.toast.pastedCount", { count: updates.length },
                updates.length === 1 ? "1 touche collée" : (updates.length + " touches collées")))
        }
        return true
    }

    function requestDeletePage(pageObj) {
        if (!serial || !pageObj || !pageObj.id || pagesList.length <= 1 || typeof removePageReal !== "function") return false
        const targetSerial = serial
        const targetPid = pageObj.id
        const doRemove = function() { removePageReal(targetSerial, targetPid) }
        if (typeof confirmDeleteHandler === "function") {
            const keysObj = pageObj.keys && typeof pageObj.keys === "object" ? pageObj.keys : ({})
            const count = Object.keys(keysObj).filter(k => !SD.isKeyEmpty(keysObj[k])).length
            confirmDeleteHandler({
                kind: "page",
                id: targetPid,
                pageName: String(pageObj.name || targetPid),
                label: String(pageObj.name || targetPid),
                count: count
            }, doRemove)
            return true
        }
        doRemove()
        return true
    }

    function deleteSelectedKey() {
        if (!hasAnySelectedKeyContent || !serial || !activePageObj) return false
        const targetSerial = serial
        const targetPid = activePageObj.id
        const targetPageName = String(activePageObj.name || targetPid)
        const targets = selectedKeyIndices.slice()
        const doClear = function() {
            if (targets.length > 1 && typeof clearKeysBatchReal === "function") {
                clearKeysBatchReal(targetSerial, targetPid, targets)
                return
            }
            if (typeof clearKeyReal !== "function") return
            for (let i = 0; i < targets.length; ++i)
                clearKeyReal(targetSerial, targetPid, targets[i])
        }
        if (typeof confirmDeleteHandler === "function") {
            const occupied = targets.filter(idx => !SD.isKeyEmpty(SD.getKeyConfig(deviceCfg, targetPid, idx)))
            if (occupied.length === 0) return false
            if (occupied.length === 1) {
                const k = SD.getKeyConfig(deviceCfg, targetPid, occupied[0])
                const def = SD.findActionDef(k.actionType, pluginActions)
                const lbl = (k.label && k.label.trim()) ? k.label.trim() : SD.describeAction(def, i18n).title
                confirmDeleteHandler({
                    kind: "widget",
                    label: lbl || ("#" + (occupied[0] + 1)),
                    pageName: targetPageName
                }, doClear)
            } else {
                confirmDeleteHandler({
                    kind: "widgets",
                    count: occupied.length,
                    pageName: targetPageName
                }, doClear)
            }
            return true
        }
        doClear()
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
        dragGrabX = 0
        dragGrabY = 0
    }

    function hitKeyIndexAtCenter(cx, cy) {
        const pt = centerPane.mapToItem(keyGrid, cx, cy)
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
            assignActionToKey(target, catAct, false)
        } else if (srcIdx >= 0 && target !== srcIdx && typeof swapKeysReal === "function") {
            swapKeysReal(serial, activePageObj.id, srcIdx, target)
            selectedKeyIndex = target
            selectedKeyIndices = [target]
            triggerDropPulse(target)
        }
    }

    function applyMarqueeSelection() {
        const rx = Math.min(marqueeStartX, marqueeEndX)
        const ry = Math.min(marqueeStartY, marqueeEndY)
        const rw = Math.abs(marqueeEndX - marqueeStartX)
        const rh = Math.abs(marqueeEndY - marqueeStartY)
        if (rw < 6 && rh < 6) {
            clearSelection()
            return
        }
        const cols = device ? device.cols : 5
        const rows = device ? device.rows : 3
        const total = device ? device.keys : (cols * rows)
        const step = previewContainer.tilePx + previewContainer.spacingPx
        const tl = previewContainer.mapToItem(keyGrid, rx, ry)
        const br = previewContainer.mapToItem(keyGrid, rx + rw, ry + rh)
        const hit = []
        for (let i = 0; i < total; ++i) {
            const c = i % cols
            const r = Math.floor(i / cols)
            const kx = c * step
            const ky = r * step
            const kw = previewContainer.tilePx
            const kh = previewContainer.tilePx
            if (kx + kw >= tl.x && kx <= br.x && ky + kh >= tl.y && ky <= br.y)
                hit.push(i)
        }
        if (hit.length > 0) {
            selectedKeyIndices = hit
            selectedKeyIndex = hit[0]
        } else {
            clearSelection()
        }
    }

    Timer {
        id: dropPulseTimer
        interval: 240
        repeat: false
        onTriggered: editor.justDroppedIndex = -1
    }

    function optionsForMacroStepSource(source, stepParams) {
        const sp = stepParams && typeof stepParams === "object" ? stepParams : ({})
        const wrap = arr => (Array.isArray(arr) ? arr : []).map(v => ({ value: String(v), label: String(v) }))
        if (source === "obs_scenes") return wrap(obsScenesList)
        if (source === "obs_inputs") return wrap(obsInputsList)
        if (source === "obs_collections") return wrap(obsCollectionsList)
        if (source === "obs_profiles") return wrap(obsProfilesList)
        if (source === "obs_sources") return wrap(typeof obsSceneSourcesProvider === "function" ? obsSceneSourcesProvider(String(sp.sceneName || "")) : [])
        if (source === "obs_filters") return sp.sourceName && typeof obsSourceFiltersProvider === "function" ? wrap(obsSourceFiltersProvider(String(sp.sourceName))) : []
        if (source === "audio_nodes") return (Array.isArray(audioNodesList) ? audioNodesList : []).map(n => ({ value: n.key, label: n.label }))
        if (source === "deck_pages") return (Array.isArray(deckPagesList) ? deckPagesList : []).map(p => ({ value: p.pid, label: p.name }))
        if (source === "profiles") return [{ value: "", label: tr("streamdeck.param.profileNext", null, "Profil suivant (cycle)") }]
            .concat((Array.isArray(profilesList) ? profilesList : []).map(p => ({ value: p.id, label: p.name })))
        if (source === "camera_devices") return [{ value: "", label: tr("camera.param.autoCamera", null, "Caméra active (auto)") }]
            .concat((Array.isArray(cameraDevicesList) ? cameraDevicesList : []).map(c => ({ value: c.id, label: c.label })))
        if (source === "camera_presets") {
            const list = typeof cameraPresetsProvider === "function" ? cameraPresetsProvider(String(sp.cameraId || "")) : []
            return (Array.isArray(list) ? list : []).map(p => ({ value: p.id, label: p.label }))
        }
        return []
    }

    function optionsForParamSource(source) {
        if (source === "obs_scenes") return Array.isArray(obsScenesList) ? obsScenesList : []
        if (source === "obs_inputs") return Array.isArray(obsInputsList) ? obsInputsList : []
        if (source === "obs_collections") return Array.isArray(obsCollectionsList) ? obsCollectionsList : []
        if (source === "obs_profiles") return Array.isArray(obsProfilesList) ? obsProfilesList : []
        if (source === "obs_sources") {
            const sc = String(activeKeyCfg.params.sceneName || "")
            return typeof obsSceneSourcesProvider === "function" ? obsSceneSourcesProvider(sc) : []
        }
        if (source === "obs_filters") {
            const sr = String(activeKeyCfg.params.sourceName || "")
            return (typeof obsSourceFiltersProvider === "function" && sr) ? obsSourceFiltersProvider(sr) : []
        }
        if (source === "obs_macros") return Array.isArray(obsMacrosList) ? obsMacrosList.map(m => m.wid) : []
        if (source === "audio_nodes") return Array.isArray(audioNodesList) ? audioNodesList.map(n => n.key) : []
        if (source === "deck_pages") return Array.isArray(deckPagesList) ? deckPagesList.map(p => p.pid) : []
        if (source === "sd_pages") return pagesList.map(p => p.id)
        if (source === "camera_devices") return Array.isArray(cameraDevicesList) ? cameraDevicesList.map(c => c.id) : []
        if (source === "camera_presets") {
            const cid = String(activeKeyCfg.params.cameraId || "")
            const list = typeof cameraPresetsProvider === "function" ? cameraPresetsProvider(cid) : []
            return Array.isArray(list) ? list.map(p => p.id) : []
        }
        return []
    }

    function iconUrlFor(relPath) {
        if (!relPath || relPath === "none") return ""
        if (relPath.indexOf("://") >= 0) return relPath
        if (relPath.startsWith("/")) return "file://" + relPath
        return Qt.resolvedUrl("../../" + relPath)
    }

    function isSvgPath(relPath) {
        return typeof relPath === "string" && relPath.toLowerCase().endsWith(".svg")
    }

    function shouldTintSvg(relPath) {
        return isSvgPath(relPath) && !relPath.startsWith("/") && relPath.indexOf("icons/brands/") < 0
    }

    function fileNameOf(p) {
        if (!p || p === "none") return ""
        const s = String(p)
        const idx = s.lastIndexOf("/")
        return idx >= 0 ? s.slice(idx + 1) : s
    }

    function normalizeHexInput(raw) {
        const s = String(raw || "").trim()
        if (!s) return ""
        const withHash = s.startsWith("#") ? s : ("#" + s)
        return /^#[0-9a-fA-F]{6}$/.test(withHash) ? withHash.toLowerCase() : null
    }

    readonly property var colorSwatches: SD.COLOR_SWATCHES
    readonly property var accentSwatches: SD.ACCENT_SWATCHES

    handle: Rectangle {
        readonly property bool isPagesHandle: !editor.inlineEmbedded && x <= pagesPane.x + pagesPane.width + 14
        readonly property bool lockHandle: editor.canvasMaximized || ((editor.pagesCollapsed || editor.pagesAnimating) && isPagesHandle)
        readonly property bool activeHandle: !lockHandle && (SplitHandle.pressed || SplitHandle.hovered)
        implicitWidth: 12
        visible: !editor.canvasMaximized
        enabled: !lockHandle
        color: editor.colors.bg

        Rectangle {
            visible: parent.activeHandle
            anchors.centerIn: parent
            width: 3
            height: parent.height
            radius: 1.5
            color: editor.colors.accent
        }
    }

    // Shared icon tool button matching StudioCanvasCatalog.CanvasToolButton pixel-for-pixel
    component ActionToolButton: Button {
        id: toolBtn
        required property string iconFile
        required property string tip
        property bool active: false
        property bool destructive: false
        property string badgeText: ""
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
            Row {
                anchors.centerIn: parent
                spacing: 3
                Image {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 15
                    height: 15
                    source: Qt.resolvedUrl("../../studio/icons/actions/" + toolBtn.iconFile)
                    sourceSize: Qt.size(30, 30)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    layer.enabled: toolBtn.visible
                    layer.effect: MultiEffect {
                        colorization: 1
                        colorizationColor: toolBtn.glyphColor
                        autoPaddingEnabled: false
                    }
                }
                Text {
                    visible: toolBtn.badgeText.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: toolBtn.badgeText
                    color: toolBtn.glyphColor
                    font.pixelSize: 11
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
        }
        Design.EdgeToolTip {
            palette: editor.colors
            uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
            id: toolTip
            visible: toolBtn.hovered && toolBtn.tip.length > 0
            delay: 300
            text: toolBtn.tip
        }
    }

    // Small hover action icon button on page rows (matches StudioPageList.RowOverlayAction)
    component RowOverlayAction: Button {
        id: overlayBtn
        required property string iconFile
        required property string tip
        property bool destructive: false
        readonly property color glyphColor: !enabled
            ? editor.colors.disabled
            : (destructive && (hovered || down)) ? editor.colors.danger
            : hovered ? editor.colors.accent : editor.colors.text
        width: 21; height: 21; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
        Accessible.name: tip
        opacity: enabled ? 1.0 : 0.42
        background: Rectangle {
            radius: 4
            color: overlayBtn.down ? editor.colors.pressed : overlayBtn.hovered ? editor.colors.hover : "transparent"
        }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                width: 12; height: 12
                source: Qt.resolvedUrl("../../studio/icons/actions/" + overlayBtn.iconFile)
                sourceSize: Qt.size(24, 24)
                fillMode: Image.PreserveAspectFit
                smooth: true
                layer.enabled: overlayBtn.visible
                layer.effect: MultiEffect { colorization: 1; colorizationColor: overlayBtn.glyphColor; autoPaddingEnabled: false }
            }
        }
        Design.EdgeToolTip {
            palette: editor.colors
            uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
            id: overlayTip
            visible: overlayBtn.hovered && overlayBtn.tip.length > 0
            delay: 300
            text: overlayBtn.tip
        }
    }

    // =========================================================================
    // PANE 1 (LEFT) — Collapsible Pages Column (matches StudioPageList)
    // =========================================================================
    Studio.StudioSection {
        id: pagesPane
        theme: editor.colors
        visible: !editor.inlineEmbedded && !editor.canvasMaximized
        clip: true
        SplitView.preferredWidth: editor.animatedPagesWidth
        SplitView.minimumWidth: (editor.pagesCollapsed || editor.pagesAnimating) ? editor.collapsedPagesWidth : 224
        SplitView.maximumWidth: (!editor.pagesAnimating && editor.pagesCollapsed) ? editor.collapsedPagesWidth : 310

        // --- Collapsed icon rail (matches StudioPageList.collapsedPagesRail) ---
        Item {
            anchors.fill: parent
            opacity: editor.pagesCollapsed ? 1.0 : 0.0
            visible: opacity > 0.01
            enabled: editor.pagesCollapsed
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 4
                spacing: 5

                ActionToolButton {
                    objectName: "sdExpandPagesBtn"
                    Layout.alignment: Qt.AlignHCenter
                    iconFile: "panel-expand-right.svg"
                    tip: editor.tr("studio.pages.expandColumn", null, "Afficher la colonne des pages")
                    onClicked: editor.togglePagesCollapsed()
                }

                Button {
                    id: collapsedDevBtn
                    visible: editor.showDeckDisplaySelector
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 32; implicitHeight: 26; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                    onClicked: editor.cycleDeckDisplay()
                    background: Studio.StudioControlBackground { owner: collapsedDevBtn; ink: editor.colors; selected: true }
                    contentItem: Text {
                        text: "SD"
                        color: editor.colors.accentText
                        font.pixelSize: 11; font.bold: true
                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        textFormat: Text.PlainText
                    }
                    Design.EdgeToolTip {
                        palette: editor.colors
                        uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                        id: collapsedDevTip
                        visible: collapsedDevBtn.hovered; delay: 120
                        text: editor.editedDeckDisplayLabel + " · " + editor.tr("streamdeck.pages.switchDevice", null, "cliquer pour basculer")
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.leftMargin: 4; Layout.rightMargin: 4; height: 1; color: editor.colors.border; opacity: 0.55 }

                ScrollView {
                    Layout.fillWidth: true; Layout.fillHeight: true; clip: true; contentWidth: availableWidth
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    ColumnLayout {
                        width: parent.width; spacing: 3
                        Repeater {
                            model: editor.pagesList
                            delegate: Button {
                                id: railBtn
                                required property var modelData
                                required property int index
                                readonly property bool isCur: editor.activePageObj && modelData.id === editor.activePageObj.id
                                Layout.fillWidth: true; implicitHeight: 30; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                onClicked: if (editor.serial && typeof editor.setDevicePageReal === "function") editor.setDevicePageReal(editor.serial, modelData.id)
                                background: Studio.StudioControlBackground { owner: railBtn; ink: editor.colors; flat: true; selected: railBtn.isCur }
                                contentItem: Item {
                                    Image {
                                        anchors.centerIn: parent; width: 16; height: 16
                                        source: Qt.resolvedUrl("../../studio/icons/actions/page.svg")
                                        sourceSize: Qt.size(32, 32); fillMode: Image.PreserveAspectFit; smooth: true
                                        layer.enabled: railBtn.visible
                                        layer.effect: MultiEffect {
                                            colorization: 1
                                            colorizationColor: railBtn.isCur ? editor.colors.accentText : (railBtn.hovered ? editor.colors.text : editor.colors.muted)
                                            autoPaddingEnabled: false
                                        }
                                    }
                                }
                                Design.EdgeToolTip {
                                    palette: editor.colors
                                    uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                                    id: railBtnTip
                                    visible: railBtn.hovered; delay: 120
                                    x: railBtn.width + 6; y: Math.round((railBtn.height - height) / 2)
                                    text: railBtn.modelData.name + " · " + Object.keys(railBtn.modelData.keys || {}).length + "/" + (editor.device ? editor.device.keys : 0)
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- Expanded Pages Column ---
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 9
            spacing: 6
            opacity: editor.pagesCollapsed ? 0.0 : 1.0
            visible: opacity > 0.01
            enabled: !editor.pagesCollapsed
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }

            // Adaptive device switcher (matches StudioPageList.deckDisplaySelector)
            ColumnLayout {
                visible: editor.showDeckDisplaySelector
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true; spacing: 4
                    Text {
                        Layout.fillWidth: true
                        text: editor.tr("studio.pages.deckDisplaysTitle", null, "ÉCRANS DECK")
                        color: editor.colors.muted; font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText
                    }
                    Text {
                        text: editor.tr("studio.pages.deckDisplaysActive", { count: editor.deckDisplays.length }, editor.deckDisplays.length + " actifs")
                        color: editor.colors.accentText; font.pixelSize: 10; font.bold: true; textFormat: Text.PlainText
                    }
                }

                RowLayout {
                    visible: !editor.useDeckDisplayCombo
                    Layout.fillWidth: true; spacing: 4
                    Repeater {
                        model: editor.deckDisplays
                        delegate: Studio.StudioButton {
                            required property var modelData
                            Layout.fillWidth: true; implicitHeight: 30; leftPadding: 6; rightPadding: 6; topPadding: 4; bottomPadding: 4
                            font.pixelSize: 12
                            text: modelData.label || modelData.name
                            highlighted: modelData.name === editor.editedDeckDisplay
                            onClicked: editor.selectDeviceRequested(modelData)
                        }
                    }
                }

                Studio.StudioComboBox {
                    objectName: "sdPagesDeviceCombo"
                    visible: editor.useDeckDisplayCombo
                    Layout.fillWidth: true; implicitHeight: 32; font.pixelSize: 12; popupZoom: editor.zoom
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

                Rectangle { Layout.fillWidth: true; Layout.topMargin: 2; height: 1; color: editor.colors.border; opacity: 0.7 }
            }

            // Header: PAGES + collapse button
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                Studio.StudioHeading { Layout.fillWidth: true; theme: editor.colors; text: editor.tr("studio.pages.heading", null, "PAGES") }
                Button {
                    id: collapsePagesBtn
                    objectName: "sdCollapsePagesBtn"
                    width: 24; height: 24; implicitWidth: 24; implicitHeight: 24; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                    onClicked: editor.togglePagesCollapsed()
                    background: Rectangle { radius: 4; color: collapsePagesBtn.down ? editor.colors.pressed : collapsePagesBtn.hovered ? editor.colors.hover : "transparent" }
                    contentItem: Item {
                        Image {
                            anchors.centerIn: parent; width: 15; height: 15
                            source: Qt.resolvedUrl("../../studio/icons/actions/panel-collapse-left.svg")
                            sourceSize: Qt.size(30, 30); fillMode: Image.PreserveAspectFit; smooth: true
                            layer.enabled: collapsePagesBtn.visible
                            layer.effect: MultiEffect { colorization: 1; colorizationColor: collapsePagesBtn.hovered ? editor.colors.accent : editor.colors.muted; autoPaddingEnabled: false }
                        }
                    }
                    Design.EdgeToolTip {
                        palette: editor.colors
                        uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                        id: collapsePagesTip
                        visible: collapsePagesBtn.hovered; delay: 300
                        text: editor.tr("studio.pages.collapseColumn", null, "Rétracter la colonne des pages")
                    }
                }
            }

            // Page search field (matches StudioPageList.pageSearchField)
            Item {
                Layout.fillWidth: true; Layout.preferredHeight: 32
                TextField {
                    id: sdPageSearchField
                    objectName: "sdPageSearchField"
                    anchors.fill: parent
                    font.pixelSize: 12; leftPadding: 30; rightPadding: clearPageSearchBtn.visible ? 26 : 10
                    topPadding: 0; bottomPadding: 0; verticalAlignment: TextInput.AlignVCenter
                    color: editor.colors.text; placeholderTextColor: editor.colors.muted
                    selectionColor: editor.colors.accent; selectedTextColor: editor.colors.onAccent; selectByMouse: true
                    placeholderText: editor.tr("studio.pages.searchPlaceholder", null, "Rechercher une page…")
                    text: editor.pageSearchQuery
                    onTextChanged: editor.pageSearchQuery = text
                    background: Rectangle {
                        radius: 8; color: editor.colors.bg
                        border.width: sdPageSearchField.activeFocus ? 1.5 : 1
                        border.color: sdPageSearchField.activeFocus ? editor.colors.accent : editor.colors.border
                    }
                    Keys.onEscapePressed: event => {
                        if (text.length > 0) { text = ""; event.accepted = true }
                    }
                }
                Image {
                    anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                    width: 14; height: 14
                    source: Qt.resolvedUrl("../../studio/icons/actions/search.svg")
                    sourceSize: Qt.size(28, 28); fillMode: Image.PreserveAspectFit; smooth: true
                    layer.enabled: visible
                    layer.effect: MultiEffect { colorization: 1; colorizationColor: sdPageSearchField.activeFocus ? editor.colors.accent : editor.colors.muted; autoPaddingEnabled: false }
                }
                Button {
                    id: clearPageSearchBtn
                    visible: sdPageSearchField.text.length > 0
                    anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    width: 20; height: 20; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                    onClicked: { sdPageSearchField.text = ""; sdPageSearchField.forceActiveFocus() }
                    background: Rectangle { radius: 5; color: clearPageSearchBtn.down ? editor.colors.pressed : clearPageSearchBtn.hovered ? editor.colors.hover : "transparent" }
                    contentItem: Text { text: "×"; font.pixelSize: 13; font.bold: true; color: clearPageSearchBtn.hovered ? editor.colors.accent : editor.colors.muted; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
            }

            // Quick page action toolbar (5 icon buttons matching StudioPageList.pageActionBar)
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                ActionToolButton {
                    objectName: "sdAddPageBtn"
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "page-add.svg"
                    tip: editor.tr("studio.pages.newPage", null, "Nouvelle page")
                    enabled: !!editor.serial && editor.pagesList.length < 32
                    onClicked: if (editor.serial && typeof editor.addPageReal === "function") editor.addPageReal(editor.serial, "")
                }
                ActionToolButton {
                    objectName: "sdDuplicatePageBtn"
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "page-duplicate.svg"
                    tip: editor.tr("studio.pages.duplicatePage", null, "Dupliquer la page")
                    enabled: !!editor.serial && !!editor.activePageObj && editor.pagesList.length < 32
                    onClicked: if (editor.serial && editor.activePageObj && typeof editor.duplicatePageReal === "function") editor.duplicatePageReal(editor.serial, editor.activePageObj.id)
                }
                ActionToolButton {
                    objectName: "sdMovePageUpBtn"
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "arrow-up.svg"
                    tip: editor.tr("studio.pages.moveUp", null, "Monter la page")
                    enabled: !!editor.serial && editor.activePageIndex > 0
                    onClicked: if (editor.serial && editor.activePageObj && typeof editor.movePageReal === "function") editor.movePageReal(editor.serial, editor.activePageObj.id, -1)
                }
                ActionToolButton {
                    objectName: "sdMovePageDownBtn"
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "arrow-down.svg"
                    tip: editor.tr("studio.pages.moveDown", null, "Descendre la page")
                    enabled: !!editor.serial && editor.activePageIndex >= 0 && editor.activePageIndex < editor.pagesList.length - 1
                    onClicked: if (editor.serial && editor.activePageObj && typeof editor.movePageReal === "function") editor.movePageReal(editor.serial, editor.activePageObj.id, 1)
                }
                ActionToolButton {
                    objectName: "sdDeletePageBtn"
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "trash.svg"; destructive: true
                    tip: editor.tr("studio.pages.deletePage", null, "Supprimer la page")
                    enabled: !!editor.serial && !!editor.activePageObj && editor.pagesList.length > 1
                    onClicked: editor.requestDeletePage(editor.activePageObj)
                }
            }

            // Draggable, searchable page list — exact same ListView + StudioDragGrip + PageReorder.js architecture as StudioPageList
            Item {
                id: sdPageListWrap
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true

                readonly property int rowHeight: 54
                readonly property int rowSpacing: 6
                readonly property int rowStride: rowHeight + rowSpacing
                property bool dragActive: false
                property bool dragMoved: false
                property bool settling: false
                property bool settleCommit: false
                property bool suppressShiftAnim: false
                property bool suppressMoveTransition: false
                property string dragPid: ""
                property string dragName: ""
                property var dragKeys: ({})
                property int dragFromIndex: -1
                property int lastOriginIndex: 0
                property int dragTargetIndex: -1
                property real dragStartY: 0
                property real dragPointerY: 0
                property real dragPressOffsetY: 20

                readonly property bool dragSelected: dragPid !== "" && !!(editor.activePageObj && dragPid === editor.activePageObj.id)
                readonly property int dragUsedKeys: dragKeys ? Object.keys(dragKeys).length : 0
                readonly property int dragTotalKeys: editor.device ? editor.device.keys : 15

                readonly property int dragTargetVisualSlot: PageReorder.targetVisualSlot(dragFromIndex, dragTargetIndex)
                readonly property bool dragVisualActive: (dragActive && dragMoved) || settling
                readonly property bool hasDistinctTarget: dragVisualActive && dragTargetIndex >= 0 && dragTargetIndex !== dragFromIndex
                readonly property bool listScrollable: sdPageListView.contentHeight > sdPageListView.height + 1
                readonly property real rowWidth: Math.max(0, sdPageListView.width - 9)
                readonly property real originSlotY: (dragFromIndex >= 0 ? dragFromIndex : lastOriginIndex) * rowStride - sdPageListView.contentY
                readonly property real targetSlotY: dragTargetVisualSlot >= 0 ? (dragTargetVisualSlot * rowStride - sdPageListView.contentY) : 0

                function clampGhostY(rawY) {
                    return PageReorder.clampGhostY(rawY, editor.pagesList.length, dragVisualActive, rowHeight, rowSpacing, height, sdPageListView.contentY)
                }

                function updateDropTarget(pointerY) {
                    const count = editor.pagesList.length
                    const ghostTop = clampGhostY(pointerY - dragPressOffsetY)
                    if (!settling) sdPageDragGhost.y = ghostTop
                    dragTargetIndex = PageReorder.targetIndexForTopY(ghostTop + sdPageListView.contentY, count, rowStride, dragFromIndex)
                }

                function beginDrag(pageObj, index, pointerY, offsetY) {
                    if (editor.pagesList.length <= 1 || editor.pageSearchQuery.trim()) return false
                    if (settling) { sdPageSettleAnim.stop(); completeSettle() }
                    editor.renamingPageId = ""
                    editor.pageHoverActionsPid = ""
                    sdPageDragStartAnim.stop()
                    dragActive = true
                    dragMoved = false
                    settling = false
                    settleCommit = false
                    dragPid = pageObj.id
                    dragName = pageObj.name
                    dragKeys = pageObj.keys || ({})
                    dragFromIndex = index
                    lastOriginIndex = index
                    dragTargetIndex = index
                    dragStartY = pointerY
                    dragPointerY = pointerY
                    dragPressOffsetY = Math.max(0, Math.min(rowHeight, offsetY))
                    sdPageDragGhost.y = clampGhostY(index * rowStride - sdPageListView.contentY)
                    sdPageDragGhost.scale = 1.0
                    sdPageDragGhost.opacity = 0.0
                    return true
                }

                function moveDrag(pointerY) {
                    if (!dragActive) return
                    dragPointerY = pointerY
                    if (!dragMoved && Math.abs(pointerY - dragStartY) >= 4) {
                        dragMoved = true
                        sdPageDragStartAnim.restart()
                    }
                    if (dragMoved) updateDropTarget(pointerY)
                }

                function finishDrag(commit) {
                    if (!dragActive) return
                    const pid = dragPid
                    const moved = dragMoved
                    if (!moved) {
                        resetDragState()
                        if (commit && pid && editor.serial && typeof editor.setDevicePageReal === "function")
                            editor.setDevicePageReal(editor.serial, pid)
                        return
                    }
                    sdPageDragStartAnim.stop()
                    dragActive = false
                    settling = true
                    settleCommit = commit
                    if (!commit) dragTargetIndex = dragFromIndex
                    const destSlot = PageReorder.targetVisualSlot(dragFromIndex, dragTargetIndex)
                    sdPageSettleYAnim.to = clampGhostY(destSlot * rowStride - sdPageListView.contentY)
                    sdPageSettleAnim.restart()
                }

                function completeSettle() {
                    if (!settling && !dragActive) return
                    const doMove = settleCommit && dragTargetIndex >= 0 && dragTargetIndex !== dragFromIndex
                    const pid = dragPid
                    const target = dragTargetIndex
                    suppressShiftAnim = true
                    suppressMoveTransition = true
                    resetDragState()
                    if (doMove && editor.serial && typeof editor.movePageToReal === "function")
                        editor.movePageToReal(editor.serial, pid, target)
                    const maxNormalY = Math.max(0, editor.pagesList.length * rowStride - rowSpacing - sdPageListView.height)
                    if (sdPageListView.contentY > maxNormalY) sdPageListView.contentY = maxNormalY
                    Qt.callLater(function() {
                        sdPageListWrap.suppressShiftAnim = false
                        sdPageListWrap.suppressMoveTransition = false
                    })
                }

                function cancelDragImmediately() {
                    sdPageDragStartAnim.stop()
                    sdPageSettleAnim.stop()
                    if (settling) {
                        completeSettle()
                    } else {
                        resetDragState()
                    }
                }

                function resetDragState() {
                    dragActive = false; dragMoved = false; settling = false; settleCommit = false
                    dragPid = ""; dragName = ""; dragKeys = ({}); dragFromIndex = -1; dragTargetIndex = -1
                    sdPageDragGhost.opacity = 0.0; sdPageDragGhost.scale = 1.0
                }

                Timer {
                    id: sdAutoScrollTimer
                    interval: 16; repeat: true
                    running: sdPageListWrap.dragActive && sdPageListWrap.dragMoved && sdPageListWrap.listScrollable
                    onTriggered: {
                        const maxY = Math.max(0, sdPageListView.contentHeight - sdPageListView.height)
                        const delta = PageReorder.autoScrollDelta(sdPageListWrap.dragPointerY, sdPageListView.height, 26)
                        if (delta === 0) return
                        const nextY = Math.max(0, Math.min(maxY, sdPageListView.contentY + delta))
                        if (nextY !== sdPageListView.contentY) {
                            sdPageListView.contentY = nextY
                            sdPageListWrap.updateDropTarget(sdPageListWrap.dragPointerY)
                        }
                    }
                }

                ParallelAnimation {
                    id: sdPageDragStartAnim
                    NumberAnimation {
                        target: sdPageDragGhost
                        property: "opacity"
                        to: 0.55
                        duration: 100
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: sdPageDragGhost
                        property: "scale"
                        from: 1.0
                        to: 0.94
                        duration: 150
                        easing.type: Easing.OutBack
                        easing.overshoot: 2.2
                    }
                }

                ParallelAnimation {
                    id: sdPageSettleAnim
                    NumberAnimation {
                        id: sdPageSettleYAnim
                        target: sdPageDragGhost
                        property: "y"
                        duration: 120
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: sdPageDragGhost
                        property: "scale"
                        to: 1.0
                        duration: 140
                        easing.type: Easing.OutBack
                        easing.overshoot: 1.8
                    }
                    NumberAnimation {
                        target: sdPageDragGhost
                        property: "opacity"
                        to: 1.0
                        duration: 110
                        easing.type: Easing.OutCubic
                    }
                    onFinished: sdPageListWrap.completeSettle()
                }

                // Tinted darker (non-black) origin backdrop behind dimmed original card
                Rectangle {
                    objectName: "sdPageOriginShadow"
                    z: 0
                    width: sdPageListWrap.rowWidth; height: sdPageListWrap.rowHeight
                    y: sdPageListWrap.originSlotY; radius: 10
                    color: editor.lightChrome
                        ? StudioPalette.mix(editor.colors.bg, editor.colors.border, 0.25)
                        : StudioPalette.mix(editor.colors.panel, editor.colors.bg, 0.72)
                    border.width: 1; border.color: editor.colors.border
                    opacity: sdPageListWrap.dragVisualActive ? 0.65 : 0.0
                    visible: opacity > 0.01
                    Behavior on opacity { enabled: !sdPageListWrap.suppressShiftAnim; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                }

                // Shaded target drop slot indicator
                Rectangle {
                    objectName: "sdPageTargetShadow"
                    z: 1
                    width: sdPageListWrap.rowWidth; height: sdPageListWrap.rowHeight
                    y: sdPageListWrap.targetSlotY; radius: 6
                    color: editor.colors.bg; border.width: 1.5; border.color: editor.colors.accent
                    opacity: sdPageListWrap.hasDistinctTarget ? 0.90 : 0.0
                    visible: opacity > 0.01
                    Behavior on opacity { enabled: !sdPageListWrap.suppressShiftAnim; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: opacity > 0.05 && !sdPageListWrap.suppressShiftAnim; NumberAnimation { duration: 105; easing.type: Easing.OutCubic } }
                    Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 5; color: "#30000000" }
                    Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 5; color: editor.colors.accent; opacity: 0.12 }
                }

                ListView {
                    id: sdPageListView
                    z: 2
                    anchors.fill: parent
                    clip: true
                    model: editor.pagesList
                    spacing: sdPageListWrap.rowSpacing
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: !sdPageListWrap.dragActive && !sdPageListWrap.settling && sdPageListWrap.listScrollable
                    footer: Item { width: 1; height: sdPageListWrap.dragVisualActive ? sdPageListWrap.rowStride : 0 }

                    move: Transition {
                        enabled: !sdPageListWrap.suppressMoveTransition
                        NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutBack; easing.overshoot: 0.8 }
                    }
                    moveDisplaced: Transition {
                        enabled: !sdPageListWrap.suppressMoveTransition
                        NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic }
                    }

                    ScrollBar.vertical: ScrollBar {
                        id: sdPagesScrollBar
                        readonly property bool canScroll: size > 0 && size < 0.999
                        property bool scrollingRecent: false
                        readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                        parent: sdPageListView; x: sdPageListView.width - width; y: 0; height: sdPageListView.height
                        z: 5; width: editor.scrollBarWidth; implicitWidth: editor.scrollBarWidth; padding: 0; policy: ScrollBar.AsNeeded; visible: canScroll; hoverEnabled: true; minimumSize: 0.14
                        onPositionChanged: if (canScroll) { scrollingRecent = true; sdPagesScrollTimer.restart() }
                        Timer { id: sdPagesScrollTimer; interval: 450; repeat: false; onTriggered: sdPagesScrollBar.scrollingRecent = false }
                        contentItem: Rectangle {
                            implicitWidth: editor.scrollBarWidth; implicitHeight: 24; radius: 2.5
                            color: sdPagesScrollBar.pressed ? editor.colors.accent : editor.colors.muted
                            opacity: !sdPagesScrollBar.shown ? 0.0 : sdPagesScrollBar.pressed ? 0.68 : sdPagesScrollBar.hovered ? 0.50 : 0.30
                            Behavior on opacity { NumberAnimation { duration: sdPagesScrollBar.shown ? 110 : 240; easing.type: Easing.OutCubic } }
                        }
                        background: Item {}
                    }

                    delegate: Item {
                        id: pageRow
                        required property var modelData
                        required property int index
                        objectName: "sdPageRow_" + modelData.id
                        readonly property bool matchesFilter: !editor.pageSearchQuery.trim()
                            || String(modelData.name || "").toLowerCase().indexOf(editor.pageSearchQuery.trim().toLowerCase()) >= 0
                        readonly property bool isCurrent: editor.activePageObj && modelData.id === editor.activePageObj.id
                        readonly property bool isRenaming: editor.renamingPageId === modelData.id
                        readonly property bool isDragged: sdPageListWrap.dragVisualActive && sdPageListWrap.dragPid === modelData.id
                        readonly property bool canReorder: editor.pagesList.length > 1 && !isRenaming && !editor.pageSearchQuery.trim()
                        readonly property int usedKeys: modelData.keys ? Object.keys(modelData.keys).length : 0
                        readonly property int totalKeys: editor.device ? editor.device.keys : 15
                        readonly property real visualShiftY: sdPageListWrap.dragVisualActive
                            ? PageReorder.rowShiftY(index, sdPageListWrap.dragFromIndex, sdPageListWrap.dragTargetIndex, sdPageListWrap.rowStride)
                            : 0
                        readonly property bool hoverEligible: rowHover.hovered && !isRenaming && !sdPageListWrap.dragActive && !sdPageListWrap.settling
                        readonly property bool quickActionsOpen: editor.pageHoverActionsPid === modelData.id && !isRenaming && !sdPageListWrap.dragActive && !sdPageListWrap.settling
                        readonly property bool hoverActionsVisible: quickActionsOpen || (hoverActionsShown && editor.pageHoverActionsPid === "")
                        property bool hoverActionsShown: false

                        visible: matchesFilter
                        width: sdPageListWrap.rowWidth
                        height: matchesFilter ? sdPageListWrap.rowHeight : 0

                        HoverHandler { id: rowHover }

                        // Right-click reveals the hover action bar immediately & hides other rows' bars
                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            enabled: !pageRow.isRenaming && !sdPageListWrap.dragActive && !sdPageListWrap.settling
                            onTapped: {
                                sdRowHoverTimer.stop()
                                editor.renamingPageId = ""
                                editor.pageHoverActionsPid = pageRow.modelData.id
                                pageRow.hoverActionsShown = true
                            }
                        }

                        onHoverEligibleChanged: {
                            if (!hoverEligible) {
                                hoverActionsShown = false
                                if (editor.pageHoverActionsPid === pageRow.modelData.id) editor.pageHoverActionsPid = ""
                            }
                        }

                        Timer {
                            id: sdRowHoverTimer
                            interval: editor.hoverActionsDelayMs
                            repeat: false
                            running: pageRow.hoverEligible && !pageRow.hoverActionsVisible && editor.pageHoverActionsPid === ""
                            onTriggered: if (pageRow.hoverEligible && editor.pageHoverActionsPid === "") pageRow.hoverActionsShown = true
                        }

                        // Shiftable visual body
                        Item {
                            id: rowVisual
                            z: 1
                            x: 0; y: pageRow.visualShiftY
                            width: pageRow.width; height: pageRow.height
                            opacity: pageRow.isDragged ? 0.62 : 1.0
                            layer.enabled: pageRow.isDragged
                            layer.smooth: true
                            layer.effect: MultiEffect {
                                saturation: -0.75
                                brightness: editor.lightChrome ? -0.05 : -0.06
                                autoPaddingEnabled: false
                            }
                            Behavior on y {
                                enabled: !sdPageListWrap.suppressShiftAnim
                                NumberAnimation { duration: 115; easing.type: Easing.OutCubic }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: pageRow.isDragged
                                    ? (editor.lightChrome
                                        ? StudioPalette.mix(editor.colors.bg, editor.colors.border, 0.22)
                                        : StudioPalette.mix(editor.colors.panel, editor.colors.bg, 0.72))
                                    : pageRow.isCurrent ? editor.colors.selected
                                    : (rowHover.hovered ? editor.colors.hover : editor.colors.surface)
                                border.width: pageRow.isDragged ? 1 : (pageRow.isCurrent ? 2 : 1)
                                border.color: pageRow.isDragged
                                    ? editor.colors.border
                                    : (pageRow.isCurrent ? editor.colors.accent : editor.colors.border)
                                Behavior on color { ColorAnimation { duration: 110 } }
                                Behavior on border.color { ColorAnimation { duration: 110 } }

                                MouseArea {
                                    anchors.fill: parent
                                    visible: !pageRow.isRenaming
                                    acceptedButtons: Qt.LeftButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        editor.pageHoverActionsPid = ""
                                        editor.renamingPageId = ""
                                        if (editor.serial && typeof editor.setDevicePageReal === "function")
                                            editor.setDevicePageReal(editor.serial, pageRow.modelData.id)
                                    }
                                    onDoubleClicked: {
                                        editor.pageHoverActionsPid = ""
                                        editor.renamingPageId = pageRow.modelData.id
                                    }
                                }

                                // Shared 6-dot drag grip on the left (matches StudioPageList)
                                Studio.StudioDragGrip {
                                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom; leftMargin: 4 }
                                    canReorder: pageRow.canReorder
                                    active: sdDragHandle.containsMouse || pageRow.isDragged
                                    rowHovered: rowHover.hovered
                                    activeColor: editor.colors.accent
                                    mutedColor: editor.colors.muted
                                }

                                RowLayout {
                                    anchors { fill: parent; leftMargin: 27; topMargin: 8; bottomMargin: 8; rightMargin: 30 }
                                    spacing: 8
                                    visible: !pageRow.isRenaming

                                    // Mini LCD grid thumbnail
                                    Rectangle {
                                        Layout.preferredWidth: 38; Layout.preferredHeight: 34; radius: 6
                                        color: "#0b0d14"; border.width: 1; border.color: pageRow.isCurrent ? editor.colors.accent : editor.colors.border
                                        Grid {
                                            anchors.centerIn: parent
                                            columns: Math.max(1, editor.device ? editor.device.cols : 5)
                                            spacing: 1
                                            readonly property int dotPx: Math.max(2, Math.min(5, Math.floor(28 / Math.max(columns, editor.device ? editor.device.rows : 3))))
                                            Repeater {
                                                model: editor.device ? editor.device.keys : 15
                                                delegate: Rectangle {
                                                    required property int index
                                                    width: parent.dotPx; height: parent.dotPx; radius: 1
                                                    readonly property bool filled: !!(pageRow.modelData.keys && pageRow.modelData.keys[String(index)])
                                                    color: filled ? editor.colors.accent : "#252b3d"
                                                }
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                                        Text {
                                            Layout.fillWidth: true
                                            text: pageRow.modelData.name
                                            font.pixelSize: 13; font.bold: pageRow.isCurrent
                                            color: pageRow.isCurrent ? editor.colors.accentText : editor.colors.text
                                            elide: Text.ElideRight; textFormat: Text.PlainText
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: pageRow.usedKeys + " / " + pageRow.totalKeys + " " + editor.tr("streamdeck.pages.keysUnit", null, "touches")
                                            font.pixelSize: 10; color: editor.colors.muted
                                            elide: Text.ElideRight; textFormat: Text.PlainText
                                        }
                                    }
                                }

                                // Timed hover / right-click floating overlay quick action bar (matches StudioPageList)
                                Rectangle {
                                    id: pageQuickOverlay
                                    objectName: "sdPageHoverActions_" + pageRow.modelData.id
                                    z: 6
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 30 }
                                    height: 27
                                    width: sdOverlayRow.implicitWidth + 8
                                    radius: 6
                                    color: editor.colors.panel
                                    border.width: 1; border.color: editor.colors.border
                                    opacity: pageRow.hoverActionsVisible ? 0.92 : 0.0
                                    visible: opacity > 0.01
                                    enabled: pageRow.hoverActionsVisible
                                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutQuad } }

                                    Row {
                                        id: sdOverlayRow
                                        anchors.centerIn: parent
                                        spacing: 2
                                        RowOverlayAction {
                                            iconFile: "page-duplicate.svg"
                                            tip: editor.tr("studio.pages.duplicateThis", null, "Dupliquer cette page")
                                            enabled: editor.pagesList.length < 32
                                            onClicked: {
                                                editor.pageHoverActionsPid = ""
                                                if (editor.serial && typeof editor.duplicatePageReal === "function")
                                                    editor.duplicatePageReal(editor.serial, pageRow.modelData.id)
                                            }
                                        }
                                        RowOverlayAction {
                                            iconFile: "arrow-down.svg"
                                            tip: editor.tr("studio.pages.moveThisDown", null, "Descendre cette page")
                                            enabled: pageRow.index < editor.pagesList.length - 1
                                            onClicked: {
                                                editor.pageHoverActionsPid = ""
                                                if (editor.serial && typeof editor.movePageToReal === "function")
                                                    editor.movePageToReal(editor.serial, pageRow.modelData.id, pageRow.index + 1)
                                            }
                                        }
                                        RowOverlayAction {
                                            iconFile: "arrow-up.svg"
                                            tip: editor.tr("studio.pages.moveThisUp", null, "Monter cette page")
                                            enabled: pageRow.index > 0
                                            onClicked: {
                                                editor.pageHoverActionsPid = ""
                                                if (editor.serial && typeof editor.movePageToReal === "function")
                                                    editor.movePageToReal(editor.serial, pageRow.modelData.id, pageRow.index - 1)
                                            }
                                        }
                                        RowOverlayAction {
                                            iconFile: "trash.svg"; destructive: true
                                            tip: editor.tr("studio.pages.deleteThis", null, "Supprimer cette page")
                                            enabled: editor.pagesList.length > 1
                                            onClicked: {
                                                editor.pageHoverActionsPid = ""
                                                editor.requestDeletePage(pageRow.modelData)
                                            }
                                        }
                                    }
                                }

                                // Subtle inline-rename trigger icon on the right of each page row
                                Button {
                                    id: sdEditPageBtn
                                    z: 5
                                    visible: !pageRow.isRenaming && opacity > 0.01
                                    enabled: !sdPageListWrap.dragActive && !sdPageListWrap.settling && !pageRow.isRenaming
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 4 }
                                    width: 24; height: 24; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                    opacity: (sdPageListWrap.dragActive || sdPageListWrap.settling) ? 0.0
                                        : sdEditPageBtn.hovered ? 1.0
                                        : (rowHover.hovered || pageRow.isCurrent) ? 0.62 : 0.24
                                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.InOutQuad } }
                                    onClicked: { editor.pageHoverActionsPid = ""; editor.renamingPageId = pageRow.modelData.id }
                                    background: Rectangle { radius: 4; color: sdEditPageBtn.down ? editor.colors.pressed : sdEditPageBtn.hovered ? editor.colors.hover : "transparent" }
                                    contentItem: Item {
                                        Image {
                                            anchors.centerIn: parent; width: 13; height: 13
                                            source: Qt.resolvedUrl("../../studio/icons/actions/edit.svg")
                                            sourceSize: Qt.size(26, 26); fillMode: Image.PreserveAspectFit; smooth: true
                                            layer.enabled: sdEditPageBtn.visible
                                            layer.effect: MultiEffect { colorization: 1; colorizationColor: sdEditPageBtn.hovered ? editor.colors.accent : editor.colors.muted; autoPaddingEnabled: false }
                                        }
                                    }
                                    Design.EdgeToolTip {
                                        palette: editor.colors
                                        uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                                        id: sdEditPageTip
                                        visible: sdEditPageBtn.hovered; delay: 350
                                        text: editor.tr("studio.pages.renameTip", null, "Renommer la page")
                                    }
                                }

                                TextField {
                                    visible: pageRow.isRenaming
                                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 27; rightMargin: 8 }
                                    height: 28; padding: 4; leftPadding: 6; rightPadding: 6
                                    font.pixelSize: 13; color: editor.colors.text; text: pageRow.modelData.name; selectByMouse: true
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 6 }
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

                        // Stationary drag handle MouseArea above rowVisual so coordinates never drift & ListView never steals the grab
                        MouseArea {
                            id: sdDragHandle
                            objectName: "sdPageDragHandle_" + pageRow.modelData.id
                            z: 10
                            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; leftMargin: 4 }
                            width: 20
                            enabled: pageRow.canReorder
                            hoverEnabled: true
                            preventStealing: true
                            acceptedButtons: Qt.LeftButton
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            onPressed: mouse => {
                                const pt = sdDragHandle.mapToItem(sdPageListWrap, mouse.x, mouse.y)
                                const rowPt = sdDragHandle.mapToItem(pageRow, mouse.x, mouse.y)
                                sdPageListWrap.beginDrag(pageRow.modelData, pageRow.index, pt.y, rowPt.y)
                            }
                            onPositionChanged: mouse => {
                                if (!sdPageListWrap.dragActive) return
                                const pt = sdDragHandle.mapToItem(sdPageListWrap, mouse.x, mouse.y)
                                sdPageListWrap.moveDrag(pt.y)
                            }
                            onReleased: mouse => {
                                if (!sdPageListWrap.dragActive) return
                                const pt = sdDragHandle.mapToItem(sdPageListWrap, mouse.x, mouse.y)
                                sdPageListWrap.moveDrag(pt.y)
                                sdPageListWrap.finishDrag(true)
                            }
                            onCanceled: { if (sdPageListWrap.dragActive) sdPageListWrap.finishDrag(false) }
                        }
                    }
                }

                // Complete translucent (~55%) floating page drag ghost matching StudioPageList
                Rectangle {
                    id: sdPageDragGhost
                    objectName: "sdPageDragGhost"
                    z: 20
                    x: 0
                    visible: sdPageListWrap.dragVisualActive
                    width: sdPageListWrap.rowWidth
                    height: sdPageListWrap.rowHeight
                    transformOrigin: Item.Center
                    radius: 10
                    opacity: 0.0
                    scale: 1.0
                    color: sdPageListWrap.dragSelected ? editor.colors.selected : editor.colors.surface
                    border.width: 1.5
                    border.color: editor.colors.accent

                    Studio.StudioDragGrip {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; leftMargin: 4 }
                        canReorder: true; active: true; rowHovered: true
                        activeColor: editor.colors.accent; mutedColor: editor.colors.muted
                    }

                    RowLayout {
                        anchors { fill: parent; leftMargin: 27; topMargin: 8; bottomMargin: 8; rightMargin: 8 }
                        spacing: 8
                        Rectangle {
                            objectName: "sdPageDragGhostThumb"
                            Layout.preferredWidth: 38; Layout.preferredHeight: 34; radius: 6
                            color: "#0b0d14"; border.width: 1; border.color: sdPageListWrap.dragSelected ? editor.colors.accent : editor.colors.border
                            Grid {
                                anchors.centerIn: parent
                                columns: Math.max(1, editor.device ? editor.device.cols : 5)
                                spacing: 1
                                readonly property int dotPx: Math.max(2, Math.min(5, Math.floor(28 / Math.max(columns, editor.device ? editor.device.rows : 3))))
                                Repeater {
                                    model: editor.device ? editor.device.keys : 15
                                    delegate: Rectangle {
                                        required property int index
                                        width: parent.dotPx; height: parent.dotPx; radius: 1
                                        readonly property bool filled: !!(sdPageListWrap.dragKeys && sdPageListWrap.dragKeys[String(index)])
                                        color: filled ? editor.colors.accent : "#252b3d"
                                    }
                                }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                            Text {
                                Layout.fillWidth: true; text: sdPageListWrap.dragName
                                font.pixelSize: 13; font.bold: true
                                color: sdPageListWrap.dragSelected ? editor.colors.accentText : editor.colors.text
                                elide: Text.ElideRight; textFormat: Text.PlainText
                            }
                            Text {
                                Layout.fillWidth: true
                                text: sdPageListWrap.dragUsedKeys + " / " + sdPageListWrap.dragTotalKeys + " " + editor.tr("streamdeck.pages.keysUnit", null, "touches")
                                font.pixelSize: 10
                                color: editor.colors.muted
                                elide: Text.ElideRight; textFormat: Text.PlainText
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // PANE 2 (CENTER) — Top Toolbar (outside card) + Preview + Collapsible Library
    // =========================================================================
    Item {
        id: centerPane
        SplitView.fillWidth: true
        SplitView.minimumWidth: 360
        clip: true
        transform: Translate { id: centerShift; x: 0 }

        ColumnLayout {
            anchors.fill: parent
            spacing: 8

            // --- Vertical SplitView: Preview (top) & Collapsible Action Library (bottom) ---
            SplitView {
                id: verticalSplit
                Layout.fillWidth: true
                Layout.fillHeight: true
                orientation: Qt.Vertical
                handle: Rectangle {
                    readonly property bool activeHandle: !editor.canvasMaximized && !editor.catalogCollapsed && (SplitHandle.pressed || SplitHandle.hovered)
                    implicitHeight: editor.canvasMaximized ? 0 : 12
                    visible: !editor.canvasMaximized
                    enabled: !editor.canvasMaximized && !editor.catalogCollapsed
                    color: editor.colors.bg

                    Rectangle {
                        visible: parent.activeHandle
                        anchors.centerIn: parent
                        width: parent.width
                        height: 3
                        radius: 1.5
                        color: editor.colors.accent
                    }
                }

                // TOP: Stream Deck Header + Hardware Bezel unified inside StudioSection
                Studio.StudioSection {
                    id: previewSection
                    theme: editor.colors
                    SplitView.fillHeight: true
                    SplitView.minimumHeight: 230
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        // --- Unified Canvas Toolbar (inside preview card, matches StudioCanvasCatalog) ---
                        RowLayout {
                            id: sdShortcutBar
                            objectName: "sdShortcutBar"
                            Layout.fillWidth: true
                            spacing: 6

                            // Inline-editable page title (StudioHeading + edit.svg + TextField + check.svg)
                            RowLayout {
                                spacing: 4
                                Studio.StudioHeading {
                                    visible: !editor.editingPageTitle
                                    Layout.maximumWidth: Math.max(90, Math.min(240, centerPane.width * 0.28))
                                    theme: editor.colors
                                    text: editor.activePageObj ? editor.activePageObj.name : (editor.device ? (editor.device.label || editor.device.name) : "Stream Deck")
                                }
                                Button {
                                    id: titleRenameBtn
                                    objectName: "sdPageTitleRenameBtn"
                                    visible: !editor.editingPageTitle && !!editor.activePageObj
                                    width: 24; height: 24; implicitWidth: 24; implicitHeight: 24; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                    opacity: hovered ? 1.0 : 0.62
                                    onClicked: editor.editingPageTitle = true
                                    background: Rectangle { radius: 6; color: titleRenameBtn.down ? editor.colors.pressed : titleRenameBtn.hovered ? editor.colors.hover : "transparent" }
                                    contentItem: Item {
                                        Image {
                                            anchors.centerIn: parent; width: 14; height: 14
                                            source: Qt.resolvedUrl("../../studio/icons/actions/edit.svg")
                                            sourceSize: Qt.size(28, 28); fillMode: Image.PreserveAspectFit; smooth: true
                                            layer.enabled: titleRenameBtn.visible
                                            layer.effect: MultiEffect { colorization: 1; colorizationColor: titleRenameBtn.hovered ? editor.colors.accent : editor.colors.muted; autoPaddingEnabled: false }
                                        }
                                    }
                                    Design.EdgeToolTip {
                                        palette: editor.colors
                                        uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                                        id: titleRenameTip
                                        visible: titleRenameBtn.hovered; delay: 300
                                        text: editor.tr("studio.catalog.renamePage", null, "Renommer la page")
                                    }
                                }
                                TextField {
                                    id: titleEditField
                                    visible: editor.editingPageTitle
                                    Layout.preferredWidth: 170; implicitHeight: 28; leftPadding: 8; rightPadding: 8
                                    font.pixelSize: 14; font.bold: true; color: editor.colors.text; selectByMouse: true
                                    background: Rectangle { radius: 7; color: editor.colors.bg; border.width: 1.5; border.color: editor.colors.accent }
                                    onVisibleChanged: if (visible) { text = editor.activePageObj ? editor.activePageObj.name : ""; forceActiveFocus(); selectAll() }
                                    onAccepted: {
                                        if (editor.serial && editor.activePageObj && typeof editor.renamePageReal === "function" && text.trim())
                                            editor.renamePageReal(editor.serial, editor.activePageObj.id, text.trim())
                                        editor.editingPageTitle = false
                                    }
                                    onActiveFocusChanged: if (!activeFocus && editor.editingPageTitle) editor.editingPageTitle = false
                                    Keys.onEscapePressed: { editor.editingPageTitle = false; event.accepted = true }
                                }
                                Button {
                                    id: titleConfirmBtn
                                    visible: editor.editingPageTitle
                                    width: 24; height: 24; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                    onClicked: {
                                        if (editor.serial && editor.activePageObj && typeof editor.renamePageReal === "function" && titleEditField.text.trim())
                                            editor.renamePageReal(editor.serial, editor.activePageObj.id, titleEditField.text.trim())
                                        editor.editingPageTitle = false
                                    }
                                    background: Rectangle { radius: 6; color: titleConfirmBtn.down ? editor.colors.pressed : titleConfirmBtn.hovered ? editor.colors.hover : "transparent" }
                                    contentItem: Item {
                                        Image {
                                            anchors.centerIn: parent; width: 14; height: 14
                                            source: Qt.resolvedUrl("../../studio/icons/actions/check.svg")
                                            sourceSize: Qt.size(28, 28); fillMode: Image.PreserveAspectFit; smooth: true
                                            layer.enabled: titleConfirmBtn.visible
                                            layer.effect: MultiEffect { colorization: 1; colorizationColor: editor.colors.accent; autoPaddingEnabled: false }
                                        }
                                    }
                                }
                            }

                            // Device mode badge
                            Rectangle {
                                radius: 6
                                implicitWidth: modeBadgeTxt.implicitWidth + 10
                                implicitHeight: 22
                                color: editor.colors.surface
                                border.width: 1; border.color: editor.colors.border
                                Text {
                                    id: modeBadgeTxt
                                    anchors.centerIn: parent; font.pixelSize: 11; color: editor.colors.muted; textFormat: Text.PlainText
                                    text: editor.device && editor.device.virtual
                                        ? editor.tr("streamdeck.badge.virtual", null, "Virtuel")
                                        : (editor.device && editor.device.connected
                                            ? editor.tr("streamdeck.badge.usb", null, "USB")
                                            : editor.tr("streamdeck.badge.offline", null, "Hors ligne"))
                                }
                            }

                            // Compact Stream Deck page pills when embedded inline inside Deck Pages view
                            Row {
                                visible: editor.inlineEmbedded && editor.pagesList.length > 0
                                spacing: 4
                                Repeater {
                                    model: editor.inlineEmbedded ? editor.pagesList : []
                                    delegate: Button {
                                        id: inlineSdPagePill
                                        required property var modelData
                                        required property int index
                                        readonly property bool isCurrent: !!(editor.activePageObj && editor.activePageObj.id === modelData.id)
                                        implicitHeight: 24
                                        leftPadding: 8; rightPadding: 8
                                        hoverEnabled: true; focusPolicy: Qt.NoFocus
                                        onClicked: if (editor.serial && typeof editor.setDevicePageReal === "function") editor.setDevicePageReal(editor.serial, modelData.id)
                                        background: Rectangle {
                                            radius: 6
                                            color: inlineSdPagePill.isCurrent ? editor.colors.selected
                                                : inlineSdPagePill.hovered ? editor.colors.hover : editor.colors.surface
                                            border.width: 1
                                            border.color: inlineSdPagePill.isCurrent ? editor.colors.accent : editor.colors.border
                                        }
                                        contentItem: Text {
                                            text: String(inlineSdPagePill.modelData.name || ("P" + (inlineSdPagePill.index + 1)))
                                            color: inlineSdPagePill.isCurrent ? editor.colors.accentText : editor.colors.muted
                                            font.pixelSize: 11
                                            font.bold: inlineSdPagePill.isCurrent
                                            verticalAlignment: Text.AlignVCenter
                                            horizontalAlignment: Text.AlignHCenter
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                                Button {
                                    id: inlineSdAddPageBtn
                                    visible: editor.inlineEmbedded && editor.pagesList.length < 32 && typeof editor.addPageReal === "function"
                                    width: 24; height: 24; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                    onClicked: if (editor.serial && typeof editor.addPageReal === "function") editor.addPageReal(editor.serial, "")
                                    background: Rectangle {
                                        radius: 6
                                        color: inlineSdAddPageBtn.hovered ? editor.colors.hover : editor.colors.surface
                                        border.width: 1; border.color: editor.colors.border
                                    }
                                    contentItem: Text {
                                        text: "+"; font.pixelSize: 13; font.bold: true
                                        color: inlineSdAddPageBtn.hovered ? editor.colors.accent : editor.colors.muted
                                        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    }
                                    Design.EdgeToolTip {
                                        palette: editor.colors
                                        uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                                        visible: inlineSdAddPageBtn.hovered; delay: 300
                                        text: editor.tr("studio.pages.newPage", null, "Nouvelle page")
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Dedicated quick-nav pill: Return to Deck page (placed just before Undo/Redo/Delete)
                            Rectangle {
                                objectName: "sdBackToDeckPill"
                                visible: editor.showBackToDeck
                                Layout.preferredHeight: 34; implicitWidth: sdBackRow.implicitWidth + 8
                                radius: 9; color: editor.colors.surface; border.width: 1; border.color: editor.colors.accent
                                RowLayout {
                                    id: sdBackRow
                                    anchors.centerIn: parent; spacing: 4
                                    ActionToolButton {
                                        objectName: "sdBackToDeckBtn"
                                        iconFile: "arrow-left.svg"
                                        active: true
                                        tip: editor.tr("streamdeck.backToDeckTip", null, "Retourner sur la page du Deck")
                                        onClicked: editor.backToDeckRequested()
                                    }
                                }
                            }

                            // Pill 1: Undo / Redo | Delete (matches Deck history pill)
                            Rectangle {
                                Layout.preferredHeight: 34; implicitWidth: historyPillRow.implicitWidth + 8
                                radius: 9; color: editor.colors.surface; border.width: 1; border.color: editor.colors.border
                                RowLayout {
                                    id: historyPillRow
                                    anchors.centerIn: parent; spacing: 4
                                    ActionToolButton {
                                        objectName: "sdUndoBtn"
                                        iconFile: "undo.svg"
                                        enabled: editor.canUndo
                                        tip: editor.canUndo
                                            ? editor.tr("studio.catalog.undoCount", { count: editor.undoCount }, "Annuler (" + editor.undoCount + "/10) · Ctrl+Z")
                                            : editor.tr("studio.catalog.undo", null, "Annuler · Ctrl+Z")
                                        onClicked: if (typeof editor.undoReal === "function") editor.undoReal()
                                    }
                                    ActionToolButton {
                                        objectName: "sdRedoBtn"
                                        iconFile: "redo.svg"
                                        enabled: editor.canRedo
                                        tip: editor.canRedo
                                            ? editor.tr("studio.catalog.redoCount", { count: editor.redoCount }, "Refaire (" + editor.redoCount + "/10) · Ctrl+Shift+Z")
                                            : editor.tr("studio.catalog.redo", null, "Refaire · Ctrl+Shift+Z")
                                        onClicked: if (typeof editor.redoReal === "function") editor.redoReal()
                                    }
                                    Rectangle { width: 1; height: 16; color: editor.colors.border; opacity: 0.7 }
                                    ActionToolButton {
                                        objectName: "sdDeleteKeyBtn"
                                        iconFile: "trash.svg"; destructive: true
                                        enabled: editor.hasAnySelectedKeyContent
                                        tip: editor.multiSelected
                                            ? editor.tr("streamdeck.toolbar.deleteMany", { count: editor.selectedCount }, "Supprimer les " + editor.selectedCount + " touches sélectionnées (Suppr)")
                                            : editor.tr("streamdeck.toolbar.delete", null, "Supprimer") + " (Suppr)"
                                        onClicked: editor.deleteSelectedKey()
                                    }
                                }
                            }

                            // Pill 2: Copy / Paste | Transfer to another profile
                            Rectangle {
                                Layout.preferredHeight: 34; implicitWidth: clipPillRow.implicitWidth + 8
                                radius: 9; color: editor.colors.surface; border.width: 1; border.color: editor.colors.border
                                RowLayout {
                                    id: clipPillRow
                                    anchors.centerIn: parent; spacing: 4
                                    ActionToolButton {
                                        objectName: "sdCopyKeyBtn"
                                        iconFile: "copy.svg"
                                        enabled: editor.hasAnySelectedKeyContent
                                        tip: editor.multiSelected
                                            ? editor.tr("streamdeck.toolbar.copyMany", { count: editor.selectedCount }, "Copier les " + editor.selectedCount + " touches (Ctrl+C)")
                                            : editor.tr("streamdeck.toolbar.copy", null, "Copier") + " (Ctrl+C)"
                                        onClicked: editor.copySelectedKey()
                                    }
                                    ActionToolButton {
                                        objectName: "sdPasteKeyBtn"
                                        iconFile: "paste.svg"
                                        active: editor.hasClipboardKeys
                                        enabled: editor.hasClipboardKeys && editor.hasSelection
                                        tip: editor.tr("streamdeck.toolbar.paste", null, "Coller (emplacements libres uniquement)") + " (Ctrl+V)"
                                        onClicked: editor.pasteToSelectedKey()
                                    }
                                    Rectangle {
                                        visible: !!(editor.win && typeof editor.win.openProfileTransfer === "function")
                                        width: 1; height: 16; color: editor.colors.border; opacity: 0.7
                                    }
                                    ActionToolButton {
                                        objectName: "sdTransferProfileBtn"
                                        visible: !!(editor.win && typeof editor.win.openProfileTransfer === "function")
                                        iconFile: "transfer.svg"
                                        readonly property bool hasMultipleProfiles: {
                                            const pm = editor.win && editor.win.service ? editor.win.service.profiles : null
                                            if (!pm) return false
                                            pm.revision
                                            return Array.isArray(pm.profiles) && pm.profiles.length > 1
                                        }
                                        enabled: hasMultipleProfiles
                                        tip: hasMultipleProfiles
                                            ? editor.tr("studio.header.profileTransfer", null, "Copier / déplacer vers un autre profil")
                                            : editor.tr("studio.inspector.transferNeedProfile", null, "Crée un second profil pour transférer des widgets")
                                        onClicked: if (editor.win && editor.win.openProfileTransfer) editor.win.openProfileTransfer({ section: "widgets" })
                                    }
                                }
                            }

                            // Pill 3: Studio Zoom (− 100 % +) (matches StudioCanvasCatalog.canvasZoomPill)
                            Rectangle {
                                objectName: "sdZoomPill"
                                visible: !!(editor.win && typeof editor.win.changeZoom === "function")
                                Layout.preferredHeight: 34; implicitWidth: sdZoomRow.implicitWidth + 8
                                radius: 9; color: editor.colors.surface; border.width: 1; border.color: editor.colors.border
                                RowLayout {
                                    id: sdZoomRow
                                    anchors.centerIn: parent; spacing: 2
                                    Button {
                                        id: sdZoomOut; width: 24; height: 24; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                        enabled: !!(editor.win && editor.win.zoomPercent > 75)
                                        onClicked: if (editor.win && editor.win.changeZoom) editor.win.changeZoom(Math.max(75, editor.win.zoomPercent - 10))
                                        background: Rectangle { radius: 6; color: sdZoomOut.down ? editor.colors.pressed : sdZoomOut.hovered ? editor.colors.hover : "transparent" }
                                        contentItem: Text { text: "−"; font.pixelSize: 14; font.bold: true; color: sdZoomOut.enabled ? editor.colors.text : editor.colors.disabled; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                    }
                                    Button {
                                        id: sdZoomReset; implicitHeight: 24; leftPadding: 6; rightPadding: 6; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                        onClicked: if (editor.win && editor.win.changeZoom) editor.win.changeZoom(100)
                                        background: Rectangle { radius: 6; color: sdZoomReset.down ? editor.colors.pressed : sdZoomReset.hovered ? editor.colors.hover : "transparent" }
                                        contentItem: Text { text: (editor.win ? editor.win.zoomPercent : 100) + " %"; font.pixelSize: 11; font.bold: true; color: editor.colors.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                    }
                                    Button {
                                        id: sdZoomIn; width: 24; height: 24; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                        enabled: !!(editor.win && editor.win.zoomPercent < 200)
                                        onClicked: if (editor.win && editor.win.changeZoom) editor.win.changeZoom(Math.min(200, editor.win.zoomPercent + 10))
                                        background: Rectangle { radius: 6; color: sdZoomIn.down ? editor.colors.pressed : sdZoomIn.hovered ? editor.colors.hover : "transparent" }
                                        contentItem: Text { text: "+"; font.pixelSize: 14; font.bold: true; color: sdZoomIn.enabled ? editor.colors.text : editor.colors.disabled; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                    }
                                }
                            }

                            // Pill 4: Maximize / Restore preview (matches StudioCanvasCatalog.canvasMaximizePill)
                            Rectangle {
                                objectName: "sdMaximizePill"
                                Layout.preferredHeight: 34; implicitWidth: sdMaxBtn.implicitWidth + 8
                                radius: 9; color: editor.colors.surface; border.width: 1
                                border.color: editor.canvasMaximized ? editor.colors.accent : editor.colors.border
                                ActionToolButton {
                                    id: sdMaxBtn
                                    objectName: "sdMaximizeBtn"
                                    anchors.centerIn: parent
                                    iconFile: editor.canvasMaximized ? "canvas-restore.svg" : "canvas-maximize.svg"
                                    active: editor.canvasMaximized
                                    tip: editor.canvasMaximized
                                        ? editor.tr("studio.catalog.restoreTip", null, "Quitter l’aperçu maximisé et restaurer les panneaux Studio")
                                        : editor.tr("studio.catalog.maximizeTip", null, "Maximiser l’aperçu dans toute la fenêtre Studio")
                                    onClicked: editor.setCanvasMaximized(!editor.canvasMaximized)
                                }
                            }
                        }


                        Rectangle {
                            id: sdPreviewStage
                            objectName: "sdPreviewStage"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: editor.colors.bg
                            border.width: 1
                            border.color: editor.colors.border
                            clip: true

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 6

                        Item {
                            id: previewContainer
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true

                            // Non-blocking overlay toast centered over the Stream Deck preview (fade in/out + auto timeout)
                            Rectangle {
                                id: deckOverlayToast
                                objectName: "sdOverlayToast"
                                z: 950
                                anchors.centerIn: parent
                                width: Math.min(parent.width - 28, deckToastRow.implicitWidth + 36)
                                height: Math.max(40, deckToastRow.implicitHeight + 20)
                                radius: 12
                                color: "#eb0d1018"
                                border.width: 2
                                border.color: editor.colors.accent
                                opacity: editor.deckToastVisible ? 1.0 : 0.0
                                visible: opacity > 0.01
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: editor.deckToastVisible ? 160 : 280
                                        easing.type: Easing.OutCubic
                                    }
                                }
                                RowLayout {
                                    id: deckToastRow
                                    anchors.centerIn: parent
                                    width: Math.min(implicitWidth, deckOverlayToast.width - 28)
                                    spacing: 10
                                    Rectangle {
                                        Layout.preferredWidth: 9; Layout.preferredHeight: 9; radius: 5
                                        color: editor.colors.accent
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: editor.deckToastText
                                        font.pixelSize: 14; font.weight: Font.DemiBold
                                        color: "#ffffff"
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }
                            }

                            readonly property int cols: editor.device ? editor.device.cols : 5
                            readonly property int rows: editor.device ? editor.device.rows : 3
                            readonly property bool hasDials: editor.dialCount > 0
                            readonly property int spacingPx: cols >= 8 || width < 420 ? 6 : 10
                            readonly property int padPx: width < 420 ? 10 : 18
                            readonly property int touchStripH: hasDials ? Math.max(42, Math.min(62, Math.round(height * 0.17))) : 0
                            readonly property int dialRowH: hasDials ? Math.max(38, Math.min(54, Math.round(height * 0.15))) : 0
                            readonly property int extraPlusH: hasDials ? (touchStripH + dialRowH + spacingPx * 2) : 0
                            readonly property int tilePx: {
                                const availW = Math.max(80, width - padPx * 2 - spacingPx * (cols - 1))
                                const availH = Math.max(60, height - padPx * 2 - extraPlusH - spacingPx * (rows - 1))
                                return Math.max(22, Math.min(104, Math.floor(Math.min(availW / cols, availH / rows))))
                            }

                            // Background marquee / click-to-deselect MouseArea
                            MouseArea {
                                id: marqueeMouse
                                anchors.fill: parent
                                onPressed: mouse => {
                                    editor.marqueeStartX = mouse.x
                                    editor.marqueeStartY = mouse.y
                                    editor.marqueeEndX = mouse.x
                                    editor.marqueeEndY = mouse.y
                                    editor.marqueeActive = true
                                }
                                onPositionChanged: mouse => {
                                    if (!editor.marqueeActive) return
                                    editor.marqueeEndX = mouse.x
                                    editor.marqueeEndY = mouse.y
                                }
                                onReleased: {
                                    if (!editor.marqueeActive) return
                                    editor.marqueeActive = false
                                    editor.applyMarqueeSelection()
                                }
                                onCanceled: editor.marqueeActive = false
                            }

                            Rectangle {
                                id: hardwareBezel
                                anchors.centerIn: parent
                                width: previewContainer.cols * previewContainer.tilePx + (previewContainer.cols - 1) * previewContainer.spacingPx + previewContainer.padPx * 2
                                height: previewContainer.rows * previewContainer.tilePx + (previewContainer.rows - 1) * previewContainer.spacingPx + previewContainer.extraPlusH + previewContainer.padPx * 2
                                radius: 16
                                color: "#0b0d14"
                                border.width: 2
                                border.color: editor.colors.border

                                Column {
                                    anchors.centerIn: parent
                                    spacing: previewContainer.spacingPx

                                Grid {
                                    id: keyGrid
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    columns: Math.max(1, previewContainer.cols)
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
                                            readonly property var vis: SD.resolveKeyVisual(kCfg, editor.currentLiveState, editor.colors, editor.i18n, editor.pluginActions, editor.serial + ":" + (editor.activePageObj ? editor.activePageObj.id : "") + ":" + index)
                                            readonly property bool isSelected: editor.isKeySelected(index)
                                            readonly property bool isDragOrigin: editor.dragActive && editor.dragSourceIndex === index
                                            readonly property bool isDragTarget: editor.dragActive && editor.dragTargetIndex === index && editor.dragSourceIndex !== index
                                            readonly property bool isSettling: editor.justDroppedIndex === index
                                            readonly property bool isHovered: keyHover.hovered && !isSelected && !isDragOrigin && !isDragTarget && !editor.dragActive && !editor.marqueeActive

                                            color: vis.bg
                                            opacity: isDragOrigin ? 0.32 : 1.0
                                            scale: isDragTarget ? 1.06 : (isSettling ? 1.05 : 1.0)
                                            border.width: (isDragTarget || isSelected || vis.active) ? 2 : (isHovered ? 1.5 : 1)
                                            border.color: isDragTarget ? editor.colors.accent
                                                : isSelected ? editor.colors.accent
                                                : isHovered ? Qt.rgba(editor.colors.accent.r, editor.colors.accent.g, editor.colors.accent.b, 0.68)
                                                : (vis.active ? vis.accent : "#2a3045")

                                            Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                            Behavior on border.color { ColorAnimation { duration: 110 } }

                                            HoverHandler {
                                                id: keyHover
                                                enabled: !editor.dragActive && !editor.marqueeActive
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: keyTile.radius
                                                z: 2
                                                color: "#ffffff"
                                                opacity: keyTile.isHovered ? 0.07 : 0.0
                                                Behavior on opacity { NumberAnimation { duration: 110 } }
                                            }

                                            Design.EdgeRoundedClip {
                                                anchors.fill: parent
                                                anchors.margins: keyTile.border.width
                                                radius: Math.max(0, keyTile.radius - keyTile.border.width)
                                                visible: !!keyTile.vis.bgImagePath

                                                Image {
                                                    anchors.fill: parent
                                                    source: editor.iconUrlFor(keyTile.vis.bgImagePath)
                                                    fillMode: Image.PreserveAspectCrop
                                                    asynchronous: true
                                                    smooth: true
                                                }

                                                Rectangle {
                                                    visible: !!keyTile.vis.label
                                                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                                    height: Math.max(20, Math.round(keyTile.height * 0.34))
                                                    gradient: Gradient {
                                                        GradientStop { position: 0.0; color: "#00000000" }
                                                        GradientStop { position: 1.0; color: "#b8000000" }
                                                    }
                                                }
                                            }

                                            Text {
                                                anchors { top: parent.top; left: parent.left; topMargin: 4; leftMargin: 5 }
                                                text: String(keyTile.index + 1); font.pixelSize: 10
                                                color: keyTile.vis.bgImagePath ? "#d0ffffff" : "#8892b0"
                                                textFormat: Text.PlainText
                                            }

                                            Rectangle {
                                                visible: !!keyTile.vis.badge
                                                anchors { top: parent.top; right: parent.right; topMargin: 4; rightMargin: 5 }
                                                radius: 4; implicitWidth: tileBadgeTxt.implicitWidth + 6; implicitHeight: 15
                                                color: keyTile.vis.accent
                                                Text { id: tileBadgeTxt; anchors.centerIn: parent; text: keyTile.vis.badge; font.pixelSize: 9; font.bold: true; color: "#ffffff"; textFormat: Text.PlainText }
                                            }

                                            Item {
                                                visible: !!keyTile.vis.iconPath
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.verticalCenterOffset: keyTile.vis.label ? -8 : 0
                                                width: Math.max(18, Math.round(keyTile.width * 0.40)); height: width
                                                readonly property bool tintSvg: editor.shouldTintSvg(keyTile.vis.iconPath)
                                                Image {
                                                    id: tileIconImg; anchors.fill: parent
                                                    source: editor.iconUrlFor(keyTile.vis.iconPath)
                                                    sourceSize: Qt.size(width * 2, height * 2); fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                    visible: !parent.tintSvg
                                                }
                                                MultiEffect {
                                                    visible: parent.tintSvg
                                                    anchors.fill: tileIconImg; source: tileIconImg
                                                    colorization: 1.0; colorizationColor: keyTile.vis.fg
                                                }
                                            }

                                            Text {
                                                visible: !!keyTile.vis.label
                                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 }
                                                horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                                font.pixelSize: keyTile.width >= 76 ? 11 : 10; font.weight: Font.Medium
                                                color: keyTile.vis.fg; text: keyTile.vis.label; textFormat: Text.PlainText
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: editor.dragActive ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                                property real pressX: 0
                                                property real pressY: 0
                                                onPressed: mouse => { pressX = mouse.x; pressY = mouse.y }
                                                onPositionChanged: mouse => {
                                                    if (!(mouse.buttons & Qt.LeftButton)) return
                                                    if (SD.isKeyEmpty(keyTile.kCfg)) return
                                                    const dist = Math.hypot(mouse.x - pressX, mouse.y - pressY)
                                                    if (!editor.dragActive && dist >= 8) {
                                                        const pt = keyTile.mapToItem(centerPane, mouse.x, mouse.y)
                                                        editor.dragX = pt.x
                                                        editor.dragY = pt.y
                                                        editor.dragGrabX = pressX
                                                        editor.dragGrabY = pressY
                                                        editor.dragSourceIndex = keyTile.index
                                                        editor.dragCatalogActionId = ""
                                                        editor.dragVisual = keyTile.vis
                                                        editor.dragTargetIndex = editor.hitKeyIndexAtCenter(pt.x, pt.y)
                                                        editor.dragActive = true
                                                        return
                                                    }
                                                    if (editor.dragActive) {
                                                        const pt = keyTile.mapToItem(centerPane, mouse.x, mouse.y)
                                                        editor.dragX = pt.x; editor.dragY = pt.y
                                                        editor.dragTargetIndex = editor.hitKeyIndexAtCenter(pt.x, pt.y)
                                                    }
                                                }
                                                onReleased: mouse => {
                                                    if (editor.dragActive) editor.finishDrag()
                                                    else editor.selectKey(keyTile.index, mouse.modifiers)
                                                }
                                                onCanceled: editor.cancelDrag()
                                                onDoubleClicked: {
                                                    editor.cancelDrag()
                                                    editor.selectKey(keyTile.index, 0)
                                                    if (editor.serial && typeof editor.triggerKeyReal === "function")
                                                        editor.triggerKeyReal(editor.serial, keyTile.index)
                                                }
                                            }
                                        }
                                    }
                                }

                                // Stream Deck+ live LCD touch strip (4 x 200x100 zones)
                                Rectangle {
                                    id: touchStripPreview
                                    objectName: "sdTouchStrip"
                                    visible: previewContainer.hasDials
                                    width: keyGrid.width
                                    height: previewContainer.touchStripH
                                    radius: 8
                                    color: "#0f121d"
                                    border.width: 1.5
                                    border.color: editor.hasDialSelection ? editor.colors.accent : "#252b3d"
                                    clip: true

                                    Row {
                                        anchors.fill: parent
                                        Repeater {
                                            model: editor.dialCount
                                            delegate: Rectangle {
                                                id: touchSeg
                                                required property int index
                                                objectName: "sdTouchSlot_" + index
                                                width: touchStripPreview.width / Math.max(1, editor.dialCount)
                                                height: touchStripPreview.height
                                                readonly property bool isHovered: touchSegHover.hovered && editor.selectedDialIndex !== index && !editor.dragActive && !editor.marqueeActive
                                                color: editor.selectedDialIndex === index
                                                    ? Qt.rgba(editor.colors.accent.r, editor.colors.accent.g, editor.colors.accent.b, 0.14)
                                                    : isHovered ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
                                                Behavior on color { ColorAnimation { duration: 110 } }

                                                HoverHandler {
                                                    id: touchSegHover
                                                    enabled: !editor.dragActive && !editor.marqueeActive
                                                }

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: 6
                                                    z: 2
                                                    color: "transparent"
                                                    border.width: touchSeg.isHovered ? 1.5 : 0
                                                    border.color: Qt.rgba(editor.colors.accent.r, editor.colors.accent.g, editor.colors.accent.b, 0.65)
                                                }

                                                readonly property var dCfg: {
                                                    void editor.configRevision
                                                    return (editor.deviceCfg && editor.activePageObj)
                                                        ? SD.getDialConfig(editor.deviceCfg, editor.activePageObj.id, index)
                                                        : SD.defaultDial()
                                                }
                                                readonly property var dVis: SD.resolveDialVisual(dCfg, editor.currentLiveState, editor.colors, editor.i18n)

                                                Rectangle { visible: touchSeg.index > 0; anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 6; bottomMargin: 6 } width: 1; color: "#252b3d" }
                                                Rectangle { visible: touchSeg.dVis.actionType !== "none"; anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 6; rightMargin: 6; topMargin: 2 } height: 2; radius: 1; color: touchSeg.dVis.accent }

                                                RowLayout {
                                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: 6; topMargin: 7 }
                                                    spacing: 4
                                                    Text {
                                                        Layout.fillWidth: true; text: touchSeg.dVis.title
                                                        font.pixelSize: 10; font.bold: true; color: touchSeg.dVis.fg
                                                        elide: Text.ElideRight; textFormat: Text.PlainText
                                                    }
                                                    Text {
                                                        visible: !!(touchSeg.dVis.badge || touchSeg.dVis.valueText)
                                                        text: touchSeg.dVis.badge || touchSeg.dVis.valueText
                                                        font.pixelSize: 9; font.bold: true
                                                        color: touchSeg.dVis.badge ? touchSeg.dVis.accent : "#98a2bd"
                                                        textFormat: Text.PlainText
                                                    }
                                                }

                                                Rectangle {
                                                    visible: touchSeg.dVis.fraction >= 0
                                                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 7; rightMargin: 7; bottomMargin: 7 }
                                                    height: 5; radius: 3; color: "#202638"
                                                    Rectangle {
                                                        width: Math.round(parent.width * Math.max(0, Math.min(1, touchSeg.dVis.fraction)))
                                                        height: parent.height; radius: 3; color: touchSeg.dVis.accent
                                                    }
                                                }

                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: editor.selectDial(touchSeg.index)
                                                    onDoubleClicked: {
                                                        editor.selectDial(touchSeg.index)
                                                        if (editor.serial && typeof editor.triggerDialPressReal === "function")
                                                            editor.triggerDialPressReal(editor.serial, touchSeg.index)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Stream Deck+ 4 physical rotary encoders
                                Row {
                                    id: dialRowPreview
                                    visible: previewContainer.hasDials
                                    width: keyGrid.width
                                    height: previewContainer.dialRowH
                                    Repeater {
                                        model: editor.dialCount
                                        delegate: Item {
                                            id: dialCell
                                            required property int index
                                            width: dialRowPreview.width / Math.max(1, editor.dialCount)
                                            height: dialRowPreview.height
                                            readonly property int knobSize: Math.max(30, Math.min(46, Math.round(Math.min(width - 10, height - 4))))

                                            Rectangle {
                                                id: dialKnob
                                                objectName: "sdDialBtn_" + dialCell.index
                                                anchors.centerIn: parent
                                                width: dialCell.knobSize; height: dialCell.knobSize; radius: width / 2
                                                readonly property bool isDialSelected: editor.selectedDialIndex === dialCell.index
                                                readonly property bool isDialHovered: dialHover.hovered && !isDialSelected && !editor.dragActive && !editor.marqueeActive
                                                color: isDialSelected ? "#22273a" : (isDialHovered ? "#1d2233" : "#151926")
                                                border.width: isDialSelected ? 2 : 1.5
                                                border.color: isDialSelected
                                                    ? editor.colors.accent
                                                    : isDialHovered
                                                        ? Qt.rgba(editor.colors.accent.r, editor.colors.accent.g, editor.colors.accent.b, 0.68)
                                                        : "#343b54"
                                                Behavior on color { ColorAnimation { duration: 110 } }
                                                Behavior on border.color { ColorAnimation { duration: 110 } }

                                                HoverHandler {
                                                    id: dialHover
                                                    enabled: !editor.dragActive && !editor.marqueeActive
                                                }

                                                Rectangle {
                                                    anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 4 }
                                                    width: 3; height: 7; radius: 1.5
                                                    color: editor.selectedDialIndex === dialCell.index ? editor.colors.accent : "#6c7694"
                                                }
                                                Text {
                                                    anchors.centerIn: parent; anchors.verticalCenterOffset: 3
                                                    text: "D" + (dialCell.index + 1)
                                                    font.pixelSize: 10; font.bold: true
                                                    color: editor.selectedDialIndex === dialCell.index ? editor.colors.accentText : "#98a2bd"
                                                    textFormat: Text.PlainText
                                                }
                                                MouseArea {
                                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                    onClicked: editor.selectDial(dialCell.index)
                                                    onDoubleClicked: {
                                                        editor.selectDial(dialCell.index)
                                                        if (editor.serial && typeof editor.triggerDialPressReal === "function")
                                                            editor.triggerDialPressReal(editor.serial, dialCell.index)
                                                    }
                                                    onWheel: wheel => {
                                                        editor.selectDial(dialCell.index)
                                                        if (editor.serial && typeof editor.triggerDialTurnReal === "function")
                                                            editor.triggerDialTurnReal(editor.serial, dialCell.index, wheel.angleDelta.y > 0 ? 1 : -1)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                }
                            }

                            // Marquee rubber-band overlay
                            Rectangle {
                                visible: editor.marqueeActive && (Math.abs(editor.marqueeEndX - editor.marqueeStartX) > 4 || Math.abs(editor.marqueeEndY - editor.marqueeStartY) > 4)
                                x: Math.min(editor.marqueeStartX, editor.marqueeEndX)
                                y: Math.min(editor.marqueeStartY, editor.marqueeEndY)
                                width: Math.abs(editor.marqueeEndX - editor.marqueeStartX)
                                height: Math.abs(editor.marqueeEndY - editor.marqueeStartY)
                                radius: 4
                                color: Qt.rgba(editor.colors.accent.r, editor.colors.accent.g, editor.colors.accent.b, 0.16)
                                border.width: 1.5
                                border.color: editor.colors.accent
                                z: 50
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: 11; color: editor.colors.muted; elide: Text.ElideRight; textFormat: Text.PlainText
                            text: editor.tr("streamdeck.gridHint", null, "Clic : sélectionner · Ctrl/Shift/Glisser : multi-sélection · Glisser touche : échanger · Double-clic : tester.")
                        }
                            }
                        }
                    }
                }

                // BOTTOM: Collapsible Actions Library (matches StudioCanvasCatalog widget library)
                Studio.StudioSection {
                    id: librarySection
                    theme: editor.colors
                    visible: !editor.canvasMaximized
                    SplitView.preferredHeight: editor.catalogCollapsed ? editor.collapsedCatalogHeight : 250
                    SplitView.minimumHeight: editor.catalogCollapsed ? editor.collapsedCatalogHeight : 170
                    SplitView.maximumHeight: editor.catalogCollapsed ? editor.collapsedCatalogHeight : 9999
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: editor.catalogCollapsed ? 6 : 10
                        spacing: 8

                        // Header: Title + Count Badge (click to fold) + Search + Cards/Compact toggle + Fold button
                        RowLayout {
                            id: sdCatalogHeaderRow
                            Layout.fillWidth: true
                            spacing: 8

                            Item {
                                implicitWidth: sdCatTitleRow.implicitWidth
                                implicitHeight: 26
                                RowLayout {
                                    id: sdCatTitleRow
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Studio.StudioHeading {
                                        theme: editor.colors
                                        text: editor.tr("streamdeck.catalog.title", null, "Bibliothèque de widgets")
                                    }
                                    Rectangle {
                                        implicitWidth: Math.max(26, sdCatCountTxt.implicitWidth + 10)
                                        implicitHeight: 20; radius: 10
                                        readonly property bool filtered: editor.catalogSearchActive || editor.activeCategory !== "all"
                                        color: filtered ? editor.colors.selected : editor.colors.surface
                                        border.width: 1
                                        border.color: filtered ? editor.colors.accent : editor.colors.border
                                        Text {
                                            id: sdCatCountTxt
                                            anchors.centerIn: parent
                                            text: (editor.catalogSearchActive || editor.activeCategory !== "all")
                                                ? (editor.filteredCatalogActions.length + " / " + editor.catalogTotalCount)
                                                : String(editor.catalogTotalCount)
                                            font.pixelSize: 11; font.bold: true
                                            color: (editor.catalogSearchActive || editor.activeCategory !== "all") ? editor.colors.accentText : editor.colors.muted
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: editor.toggleCatalogCollapsed()
                                }
                            }

                            // Collapsed prompt
                            Item {
                                visible: editor.catalogCollapsed
                                Layout.fillWidth: true; Layout.preferredHeight: 26
                                Text {
                                    anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 4 }
                                    text: editor.tr("studio.catalog.clickToOpen", null, "Cliquer pour ouvrir le catalogue")
                                    font.pixelSize: 11; color: editor.colors.muted; textFormat: Text.PlainText
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editor.toggleCatalogCollapsed() }
                            }

                            Item { visible: !editor.catalogCollapsed; Layout.fillWidth: true }

                            // Search field
                            Item {
                                visible: !editor.catalogCollapsed
                                Layout.preferredWidth: Math.min(260, Math.max(140, librarySection.width * 0.34))
                                Layout.preferredHeight: 30
                                TextField {
                                    id: catalogSearchField
                                    objectName: "sdCatalogSearchInput"
                                    anchors.fill: parent; leftPadding: 30; rightPadding: sdClearSearchBtn.visible ? 26 : 10
                                    topPadding: 0; bottomPadding: 0; verticalAlignment: TextInput.AlignVCenter
                                    font.pixelSize: 12; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    selectionColor: editor.colors.accent; selectedTextColor: editor.colors.onAccent; selectByMouse: true
                                    placeholderText: editor.tr("streamdeck.catalog.search", null, "Rechercher un widget…")
                                    text: editor.catalogQuery
                                    onTextChanged: editor.catalogQuery = text
                                    background: Rectangle {
                                        radius: 8; color: editor.colors.bg
                                        border.width: catalogSearchField.activeFocus ? 1.5 : 1
                                        border.color: catalogSearchField.activeFocus ? editor.colors.accent : editor.colors.border
                                    }
                                    Keys.onEscapePressed: event => { if (text.length > 0) { text = ""; event.accepted = true } }
                                }
                                Image {
                                    anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
                                    width: 14; height: 14
                                    source: Qt.resolvedUrl("../../studio/icons/actions/search.svg")
                                    sourceSize: Qt.size(28, 28); fillMode: Image.PreserveAspectFit; smooth: true
                                    layer.enabled: visible
                                    layer.effect: MultiEffect { colorization: 1; colorizationColor: catalogSearchField.activeFocus ? editor.colors.accent : editor.colors.muted; autoPaddingEnabled: false }
                                }
                                Button {
                                    id: sdClearSearchBtn
                                    visible: catalogSearchField.text.length > 0
                                    anchors { right: parent.right; rightMargin: 4; verticalCenter: parent.verticalCenter }
                                    width: 20; height: 20; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                    onClicked: { catalogSearchField.text = ""; catalogSearchField.forceActiveFocus() }
                                    background: Rectangle { radius: 5; color: sdClearSearchBtn.down ? editor.colors.pressed : sdClearSearchBtn.hovered ? editor.colors.hover : "transparent" }
                                    contentItem: Text { text: "×"; font.pixelSize: 14; font.bold: true; color: sdClearSearchBtn.hovered ? editor.colors.accent : editor.colors.muted; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                }
                            }

                            // Density toggle: Cards vs Compact list (matches StudioCanvasCatalog)
                            RowLayout {
                                visible: !editor.catalogCollapsed
                                spacing: 3
                                Button {
                                    id: sdCardsModeBtn
                                    objectName: "sdCatalogViewCardsBtn"
                                    width: 28; height: 28; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                    onClicked: editor.setCatalogCompactMode(false)
                                    background: Studio.StudioControlBackground { owner: sdCardsModeBtn; ink: editor.colors; selected: !editor.catalogCompactMode }
                                    contentItem: Item {
                                        readonly property color ink: !editor.catalogCompactMode ? editor.colors.accentText : (sdCardsModeBtn.hovered ? editor.colors.accent : editor.colors.muted)
                                        Grid {
                                            anchors.centerIn: parent; columns: 2; spacing: 2
                                            Repeater { model: 4; Rectangle { width: 5; height: 5; radius: 1; color: parent.parent.ink } }
                                        }
                                    }
                                    Design.EdgeToolTip {
                                        palette: editor.colors
                                        uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                                        id: sdCardsTip
                                        visible: sdCardsModeBtn.hovered; delay: 300
                                        text: editor.tr("studio.catalog.cardsViewTip", null, "Affichage en cartes")
                                    }
                                }
                                Button {
                                    id: sdCompactModeBtn
                                    objectName: "sdCatalogViewCompactBtn"
                                    width: 28; height: 28; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                                    onClicked: editor.setCatalogCompactMode(true)
                                    background: Studio.StudioControlBackground { owner: sdCompactModeBtn; ink: editor.colors; selected: editor.catalogCompactMode }
                                    contentItem: Item {
                                        readonly property color ink: editor.catalogCompactMode ? editor.colors.accentText : (sdCompactModeBtn.hovered ? editor.colors.accent : editor.colors.muted)
                                        Column {
                                            anchors.centerIn: parent; spacing: 3
                                            Repeater { model: 3; Rectangle { width: 12; height: 2; radius: 1; color: parent.parent.ink } }
                                        }
                                    }
                                    Design.EdgeToolTip {
                                        palette: editor.colors
                                        uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                                        id: sdCompactTip
                                        visible: sdCompactModeBtn.hovered; delay: 300
                                        text: editor.tr("studio.catalog.compactViewTip", null, "Affichage en liste dense")
                                    }
                                }
                            }

                            // Collapse catalog button
                            ActionToolButton {
                                objectName: "sdCatalogCollapseBtn"
                                iconFile: editor.catalogCollapsed ? "arrow-up.svg" : "arrow-down.svg"
                                tip: editor.catalogCollapsed
                                    ? editor.tr("studio.catalog.showCatalog", null, "Afficher le catalogue")
                                    : editor.tr("studio.catalog.collapseCatalogTip", null, "Replier le catalogue pour agrandir l'aperçu")
                                onClicked: editor.toggleCatalogCollapsed()
                            }
                        }

                        // Horizontal scrollable category pills (icon + count + WheelHandler + DragHandler + 4px fade scrollbar)
                        Item {
                            id: sdPillsStrip
                            visible: !editor.catalogCollapsed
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
                                target: null; enabled: sdPillsStrip.canScrollPills; xAxis.enabled: true; yAxis.enabled: false
                                cursorShape: Qt.ClosedHandCursor
                                grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.CanTakeOverFromHandlersOfDifferentType
                                property real startContentX: 0
                                onActiveChanged: { if (active) startContentX = sdPillsFlick.contentX; sdPillsScrollBar.reveal() }
                                onActiveTranslationChanged: {
                                    if (!active) return
                                    const maxX = Math.max(0, sdPillsFlick.contentWidth - sdPillsFlick.width)
                                    sdPillsFlick.contentX = Math.max(0, Math.min(maxX, startContentX - activeTranslation.x))
                                    sdPillsScrollBar.reveal()
                                }
                            }

                            Flickable {
                                id: sdPillsFlick
                                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom; bottomMargin: sdPillsStrip.canScrollPills ? 16 : 0 }
                                contentWidth: catPillsRow.implicitWidth; contentHeight: height
                                flickableDirection: Flickable.HorizontalFlick; boundsBehavior: Flickable.StopAtBounds; interactive: false; clip: true

                                WheelHandler {
                                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                    onWheel: event => {
                                        const delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y
                                        sdPillsFlick.contentX = Math.max(0, Math.min(Math.max(0, sdPillsFlick.contentWidth - sdPillsFlick.width), sdPillsFlick.contentX - delta * 0.5))
                                        sdPillsScrollBar.reveal()
                                        event.accepted = true
                                    }
                                }

                                ScrollBar.horizontal: ScrollBar {
                                    id: sdPillsScrollBar
                                    parent: sdPillsStrip
                                    x: 0; y: sdPillsFlick.height + Math.round((sdPillsStrip.height - sdPillsFlick.height - height) / 2)
                                    width: sdPillsStrip.width; height: 4; implicitHeight: 4; padding: 0; leftPadding: 2; rightPadding: 2; minimumSize: 0.14; z: 5; hoverEnabled: true; policy: ScrollBar.AsNeeded
                                    readonly property bool canScroll: sdPillsStrip.canScrollPills && size > 0 && size < 0.999
                                    property bool scrollingRecent: false
                                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed || sdPillsHover.hovered || sdPillsDragHandler.active)
                                    visible: canScroll
                                    function reveal() { if (!canScroll) return; scrollingRecent = true; sdPillsHideTimer.restart() }
                                    onCanScrollChanged: if (!canScroll) { sdPillsHideTimer.stop(); scrollingRecent = false }
                                    onPositionChanged: if (canScroll) reveal()
                                    onActiveChanged: if (active && canScroll) reveal()
                                    Timer { id: sdPillsHideTimer; interval: 1200; repeat: false; onTriggered: sdPillsScrollBar.scrollingRecent = false }
                                    contentItem: Rectangle {
                                        implicitHeight: 4; implicitWidth: 28; radius: 2
                                        color: sdPillsScrollBar.pressed ? editor.colors.accent : editor.colors.muted
                                        opacity: !sdPillsScrollBar.shown ? 0.0 : sdPillsScrollBar.pressed ? 0.68 : sdPillsScrollBar.hovered ? 0.50 : 0.34
                                        Behavior on opacity { NumberAnimation { duration: sdPillsScrollBar.shown ? 130 : 280; easing.type: sdPillsScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad } }
                                    }
                                    background: Rectangle { implicitHeight: 4; radius: 2; color: "transparent" }
                                }

                                RowLayout {
                                    id: catPillsRow
                                    height: parent.height; spacing: 6
                                    Repeater {
                                        model: editor.categoryPills
                                        delegate: Button {
                                            id: catPill
                                            required property var modelData
                                            objectName: "sdCatPill_" + modelData.id
                                            readonly property bool isActive: editor.activeCategory === modelData.id
                                            readonly property int displayCount: editor.catalogSearchActive ? modelData.matchCount : modelData.count
                                            readonly property bool dimmed: editor.catalogSearchActive && displayCount === 0 && !isActive
                                            implicitHeight: 30; leftPadding: 11; rightPadding: 11; topPadding: 0; bottomPadding: 0
                                            hoverEnabled: true; focusPolicy: Qt.NoFocus; opacity: dimmed ? 0.42 : 1.0
                                            onClicked: {
                                                editor.activeCategory = modelData.id
                                                if (sdCatalogScroll.contentItem) sdCatalogScroll.contentItem.contentY = 0
                                            }
                                            HoverHandler {
                                                cursorShape: sdPillsStrip.pillsDragging ? Qt.ClosedHandCursor
                                                    : sdPillsStrip.canScrollPills ? Qt.OpenHandCursor : Qt.PointingHandCursor
                                            }
                                            background: Rectangle {
                                                radius: 9
                                                color: catPill.isActive ? editor.colors.accent
                                                    : catPill.down ? editor.colors.pressed
                                                    : catPill.hovered ? editor.colors.hover : editor.colors.surface
                                                border.width: 1
                                                border.color: (catPill.isActive || catPill.hovered) ? editor.colors.accent : editor.colors.border
                                                Behavior on color { ColorAnimation { duration: 110 } }
                                            }
                                            contentItem: RowLayout {
                                                spacing: 6
                                                Image {
                                                    visible: !!catPill.modelData.icon
                                                    Layout.preferredWidth: 14; Layout.preferredHeight: 14; Layout.alignment: Qt.AlignVCenter
                                                    source: catPill.modelData.icon ? editor.iconUrlFor(catPill.modelData.icon) : ""
                                                    sourceSize: Qt.size(28, 28); fillMode: Image.PreserveAspectFit; smooth: true
                                                    layer.enabled: !catPill.modelData.brand && catPill.visible
                                                    layer.effect: MultiEffect {
                                                        colorization: 1
                                                        colorizationColor: catPill.isActive ? editor.colors.onAccent : (catPill.hovered ? editor.colors.text : editor.colors.muted)
                                                        autoPaddingEnabled: false
                                                    }
                                                }
                                                Text {
                                                    text: catPill.modelData.label + " (" + catPill.displayCount + ")"
                                                    font.pixelSize: 12; font.bold: catPill.isActive
                                                    color: catPill.isActive ? editor.colors.onAccent : (catPill.hovered ? editor.colors.text : editor.colors.muted)
                                                    verticalAlignment: Text.AlignVCenter; textFormat: Text.PlainText
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Framed grouped actions container (matches Deck widget library)
                        Rectangle {
                            visible: !editor.catalogCollapsed
                            Layout.fillWidth: true; Layout.fillHeight: true
                            radius: 10; color: editor.colors.bg; border.width: 1; border.color: editor.colors.border; clip: true

                            ScrollView {
                                id: sdCatalogScroll
                                anchors.fill: parent; anchors.margins: 6; clip: true; contentWidth: availableWidth
                                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                                ScrollBar.vertical: ScrollBar {
                                    id: sdCatalogScrollBar
                                    readonly property bool canScroll: size > 0 && size < 0.999
                                    property bool scrollingRecent: false
                                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                                    parent: sdCatalogScroll; x: sdCatalogScroll.width - width; y: sdCatalogScroll.topPadding; height: sdCatalogScroll.availableHeight
                                    z: 5; width: editor.scrollBarWidth; implicitWidth: editor.scrollBarWidth; padding: 0; topPadding: 2; bottomPadding: 2; policy: ScrollBar.AsNeeded; visible: canScroll; hoverEnabled: true; minimumSize: 0.12
                                    onCanScrollChanged: if (!canScroll) { sdCatScrollHideTimer.stop(); scrollingRecent = false }
                                    onPositionChanged: if (canScroll) { scrollingRecent = true; sdCatScrollHideTimer.restart() }
                                    onActiveChanged: if (active && canScroll) { scrollingRecent = true; sdCatScrollHideTimer.restart() }
                                    Timer { id: sdCatScrollHideTimer; interval: 450; repeat: false; onTriggered: sdCatalogScrollBar.scrollingRecent = false }
                                    contentItem: Rectangle {
                                        implicitWidth: editor.scrollBarWidth; implicitHeight: 24; radius: 2.5
                                        color: sdCatalogScrollBar.pressed ? editor.colors.accent : editor.colors.muted
                                        opacity: !sdCatalogScrollBar.shown ? 0.0 : sdCatalogScrollBar.pressed ? 0.68 : sdCatalogScrollBar.hovered ? 0.50 : 0.30
                                        Behavior on opacity { NumberAnimation { duration: sdCatalogScrollBar.shown ? 110 : 240; easing.type: sdCatalogScrollBar.shown ? Easing.OutCubic : Easing.InOutQuad } }
                                    }
                                    background: Rectangle { implicitWidth: editor.scrollBarWidth; radius: 2.5; color: "transparent" }
                                }

                                ColumnLayout {
                                    id: sdSectionsCol
                                    width: Math.max(0, sdCatalogScroll.availableWidth - (sdCatalogScrollBar.canScroll ? editor.scrollGutter : 0))
                                    spacing: 10

                                    // Empty state
                                    ColumnLayout {
                                        visible: editor.actionSections.length === 0
                                        Layout.fillWidth: true; Layout.topMargin: 20; spacing: 8
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: editor.catalogSearchActive
                                                ? editor.tr("streamdeck.catalog.emptySearch", { query: editor.catalogQuery.trim() }, "Aucun widget ne correspond à « " + editor.catalogQuery.trim() + " »")
                                                : editor.tr("streamdeck.catalog.emptyCategory", null, "Aucun widget dans cette catégorie")
                                            font.pixelSize: 13; color: editor.colors.muted; textFormat: Text.PlainText
                                        }
                                        RowLayout {
                                            Layout.alignment: Qt.AlignHCenter; spacing: 8
                                            Studio.StudioButton {
                                                visible: editor.activeCategory !== "all"
                                                text: editor.tr("streamdeck.catalog.showAll", null, "Voir tous les résultats")
                                                implicitHeight: 28
                                                onClicked: editor.activeCategory = "all"
                                            }
                                            Studio.StudioButton {
                                                visible: editor.catalogSearchActive
                                                text: editor.tr("streamdeck.catalog.clearSearch", null, "Effacer la recherche")
                                                implicitHeight: 28
                                                onClicked: editor.catalogQuery = ""
                                            }
                                        }
                                    }

                                    // Category sections (UPPERCASE muted header + (count) + divider + Cards / Compact grid)
                                    Repeater {
                                        model: editor.actionSections
                                        delegate: ColumnLayout {
                                            id: catSection
                                            required property var modelData
                                            objectName: "sdCatalogSection_" + modelData.id
                                            Layout.fillWidth: true
                                            spacing: 5

                                            RowLayout {
                                                visible: editor.actionSections.length > 1 || !!catSection.modelData.isSubgroup
                                                Layout.fillWidth: true; spacing: 6
                                                Image {
                                                    visible: !!catSection.modelData.icon
                                                    Layout.preferredWidth: 13; Layout.preferredHeight: 13; Layout.alignment: Qt.AlignVCenter
                                                    source: catSection.modelData.icon ? editor.iconUrlFor(catSection.modelData.icon) : ""
                                                    sourceSize: Qt.size(26, 26); fillMode: Image.PreserveAspectFit; smooth: true
                                                    opacity: catSection.modelData.brand ? 1.0 : 0.85
                                                    layer.enabled: !catSection.modelData.brand && catSection.visible
                                                    layer.effect: MultiEffect { colorization: 1; colorizationColor: editor.colors.muted; autoPaddingEnabled: false }
                                                }
                                                Text {
                                                    text: catSection.modelData.title.toUpperCase()
                                                    font.pixelSize: 11; font.bold: true; font.letterSpacing: 0.5
                                                    color: editor.colors.muted; textFormat: Text.PlainText
                                                }
                                                Text {
                                                    text: "(" + catSection.modelData.items.length + ")"
                                                    font.pixelSize: 10; color: editor.colors.muted; opacity: 0.8; textFormat: Text.PlainText
                                                }
                                                Rectangle { Layout.fillWidth: true; height: 1; color: editor.colors.border; opacity: 0.45 }
                                            }

                                            GridLayout {
                                                id: sdCatGrid
                                                readonly property real availW: Math.max(168, sdSectionsCol.width)
                                                readonly property int gridCols: editor.catalogCompactMode
                                                    ? Math.max(1, Math.floor((availW + 8) / 240))
                                                    : Math.max(1, Math.floor((availW + 8) / 176))
                                                readonly property int cardWidth: editor.catalogCompactMode
                                                    ? Math.max(120, Math.floor((availW - (gridCols - 1) * 8) / gridCols))
                                                    : 168
                                                Layout.alignment: Qt.AlignLeft
                                                columns: gridCols
                                                columnSpacing: 8
                                                rowSpacing: editor.catalogCompactMode ? 4 : 8

                                                Repeater {
                                                    model: catSection.modelData.items
                                                    delegate: Rectangle {
                                                        id: actCard
                                                        required property var modelData
                                                        objectName: "sdCatalogAction_" + modelData.id
                                                        readonly property var meta: {
                                                            void editor.activeLocale
                                                            return SD.describeAction(modelData, editor.i18n)
                                                        }
                                                        readonly property int onPageCount: editor.pageActionCounts[modelData.id] || 0
                                                        readonly property bool onPage: onPageCount > 0
                                                        readonly property bool isCurrentAction: editor.hasSelection && editor.activeKeyCfg.actionType === modelData.id

                                                        Layout.fillWidth: false
                                                        Layout.preferredWidth: sdCatGrid.cardWidth
                                                        Layout.minimumWidth: sdCatGrid.cardWidth
                                                        Layout.maximumWidth: sdCatGrid.cardWidth
                                                        Layout.preferredHeight: editor.catalogCompactMode ? 36 : 86
                                                        implicitWidth: sdCatGrid.cardWidth
                                                        implicitHeight: editor.catalogCompactMode ? 36 : 86
                                                        radius: editor.catalogCompactMode ? 7 : 10
                                                        color: cardArea.pressed ? editor.colors.pressed
                                                            : isCurrentAction ? editor.colors.selected
                                                            : cardArea.containsMouse ? editor.colors.hover : editor.colors.surface
                                                        border.width: (isCurrentAction || cardArea.containsMouse) ? 1.5 : 1
                                                        border.color: (isCurrentAction || cardArea.containsMouse) ? editor.colors.accent : editor.colors.border
                                                        Behavior on color { ColorAnimation { duration: 110 } }
                                                        Behavior on border.color { ColorAnimation { duration: 110 } }

                                                        // Cards layout (matches StudioCanvasCatalog.CatalogWidgetCard)
                                                        ColumnLayout {
                                                            visible: !editor.catalogCompactMode
                                                            anchors.fill: parent; anchors.margins: 10; spacing: 6

                                                            RowLayout {
                                                                Layout.fillWidth: true; spacing: 6
                                                                Rectangle {
                                                                    Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 8
                                                                    color: cardArea.containsMouse ? editor.colors.selected : editor.colors.bg
                                                                    border.width: 1; border.color: cardArea.containsMouse ? editor.colors.accent : editor.colors.border
                                                                    Image {
                                                                        anchors.centerIn: parent; width: 17; height: 17
                                                                        source: editor.iconUrlFor(actCard.meta.iconPath)
                                                                        sourceSize: Qt.size(34, 34); fillMode: Image.PreserveAspectFit; smooth: true
                                                                        layer.enabled: actCard.visible
                                                                        layer.effect: MultiEffect {
                                                                            colorization: 1
                                                                            colorizationColor: cardArea.containsMouse ? editor.colors.accentText : editor.colors.text
                                                                            autoPaddingEnabled: false
                                                                        }
                                                                    }
                                                                }
                                                                Item { Layout.fillWidth: true }
                                                                Rectangle {
                                                                    visible: actCard.onPage
                                                                    Layout.alignment: Qt.AlignTop
                                                                    implicitWidth: Math.max(26, cardBadgeTxt.implicitWidth + 10)
                                                                    implicitHeight: 20; radius: 6
                                                                    color: editor.colors.accent
                                                                    border.width: 1
                                                                    border.color: editor.colors.accent
                                                                    Text {
                                                                        id: cardBadgeTxt; anchors.centerIn: parent
                                                                        text: "×" + actCard.onPageCount
                                                                        font.pixelSize: 10; font.bold: true
                                                                        color: editor.colors.onAccent
                                                                        textFormat: Text.PlainText
                                                                    }
                                                                }
                                                            }

                                                            ColumnLayout {
                                                                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                                                                Text {
                                                                    Layout.fillWidth: true; text: actCard.meta.title
                                                                    font.pixelSize: 13; font.bold: true; color: editor.colors.text
                                                                    elide: Text.ElideRight; textFormat: Text.PlainText
                                                                }
                                                                Text {
                                                                    Layout.fillWidth: true; text: actCard.meta.subtitle
                                                                    font.pixelSize: 11; color: editor.colors.muted
                                                                    elide: Text.ElideRight; textFormat: Text.PlainText
                                                                }
                                                            }
                                                        }

                                                        // Compact dense row layout (matches StudioCanvasCatalog compact row)
                                                        RowLayout {
                                                            visible: editor.catalogCompactMode
                                                            anchors.fill: parent; anchors.margins: 6; spacing: 7
                                                            Rectangle {
                                                                Layout.preferredWidth: 22; Layout.preferredHeight: 22; radius: 5
                                                                color: cardArea.containsMouse ? editor.colors.selected : editor.colors.bg
                                                                border.width: cardArea.containsMouse ? 1 : 0; border.color: editor.colors.accent
                                                                Image {
                                                                    anchors.centerIn: parent; width: 14; height: 14
                                                                    source: editor.iconUrlFor(actCard.meta.iconPath)
                                                                    sourceSize: Qt.size(28, 28); fillMode: Image.PreserveAspectFit; smooth: true
                                                                    layer.enabled: actCard.visible
                                                                    layer.effect: MultiEffect {
                                                                        colorization: 1
                                                                        colorizationColor: cardArea.containsMouse ? editor.colors.accentText : editor.colors.text
                                                                        autoPaddingEnabled: false
                                                                    }
                                                                }
                                                            }
                                                            Text {
                                                                Layout.fillWidth: true; Layout.minimumWidth: 0; text: actCard.meta.title
                                                                font.pixelSize: 12; font.bold: true; color: editor.colors.text; elide: Text.ElideRight; textFormat: Text.PlainText
                                                            }
                                                            Text {
                                                                visible: actCard.width >= 240 && actCard.meta.subtitle.length > 0
                                                                text: actCard.meta.subtitle; font.pixelSize: 11; color: editor.colors.muted; elide: Text.ElideRight; textFormat: Text.PlainText
                                                            }
                                                            Rectangle {
                                                                visible: actCard.onPage
                                                                implicitWidth: Math.max(24, compBadgeTxt.implicitWidth + 8); implicitHeight: 18; radius: 5
                                                                color: editor.colors.accent
                                                                border.width: 1; border.color: editor.colors.accent
                                                                Text {
                                                                    id: compBadgeTxt; anchors.centerIn: parent
                                                                    text: "×" + actCard.onPageCount
                                                                    font.pixelSize: 10; font.bold: true
                                                                    color: editor.colors.onAccent; textFormat: Text.PlainText
                                                                }
                                                            }
                                                            Text {
                                                                text: "+"; font.pixelSize: 13; font.bold: true; color: editor.colors.accent
                                                                opacity: cardArea.containsMouse ? 1.0 : 0.35
                                                                Behavior on opacity { NumberAnimation { duration: 110 } }
                                                            }
                                                        }

                                                        MouseArea {
                                                            id: cardArea
                                                            anchors.fill: parent; hoverEnabled: true
                                                            cursorShape: editor.dragActive ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                                            property real pressX: 0; property real pressY: 0
                                                            onPressed: mouse => { pressX = mouse.x; pressY = mouse.y }
                                                            onPositionChanged: mouse => {
                                                                if (!(mouse.buttons & Qt.LeftButton)) return
                                                                const dist = Math.hypot(mouse.x - pressX, mouse.y - pressY)
                                                                if (!editor.dragActive && dist >= 8) {
                                                                    const pt = actCard.mapToItem(centerPane, mouse.x, mouse.y)
                                                                    const half = Math.max(56, previewContainer.tilePx) / 2
                                                                    editor.dragX = pt.x
                                                                    editor.dragY = pt.y
                                                                    editor.dragGrabX = half
                                                                    editor.dragGrabY = half
                                                                    editor.dragSourceIndex = -1
                                                                    editor.dragCatalogActionId = actCard.modelData.id
                                                                    editor.dragVisual = {
                                                                        label: actCard.meta.title,
                                                                        iconPath: actCard.meta.iconPath,
                                                                        bg: editor.colors.selected,
                                                                        fg: editor.colors.text,
                                                                        accent: editor.colors.accent
                                                                    }
                                                                    editor.dragTargetIndex = editor.hitKeyIndexAtCenter(pt.x, pt.y)
                                                                    editor.dragActive = true
                                                                    return
                                                                }
                                                                if (editor.dragActive) {
                                                                    const pt = actCard.mapToItem(centerPane, mouse.x, mouse.y)
                                                                    editor.dragX = pt.x; editor.dragY = pt.y
                                                                    editor.dragTargetIndex = editor.hitKeyIndexAtCenter(pt.x, pt.y)
                                                                }
                                                            }
                                                            onReleased: {
                                                                if (editor.dragActive) editor.finishDrag()
                                                                else editor.assignActionFromLibrary(actCard.modelData.id)
                                                            }
                                                            onCanceled: editor.cancelDrag()
                                                        }

                                                        Design.EdgeToolTip {
                                                            palette: editor.colors
                                                            uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                                                            id: actCardTip
                                                            visible: cardArea.containsMouse && !editor.dragActive && actCard.meta.tooltip.length > 0
                                                            delay: 500; text: actCard.meta.tooltip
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
        }

        // Smooth floating drag ghost (grid-to-grid moves & catalog-to-grid drops)
        Rectangle {
            id: dragGhost
            visible: editor.dragActive && !!editor.dragVisual
            z: 999
            width: Math.max(56, previewContainer.tilePx); height: width
            x: editor.dragX - editor.dragGrabX; y: editor.dragY - editor.dragGrabY
            radius: 10; opacity: 0.88; scale: 1.06
            color: editor.dragVisual ? editor.dragVisual.bg : editor.colors.selected
            border.width: 2; border.color: editor.colors.accent

            Design.EdgeRoundedClip {
                anchors.fill: parent
                anchors.margins: 2
                radius: 8
                visible: !!(editor.dragVisual && editor.dragVisual.bgImagePath)
                Image {
                    anchors.fill: parent
                    source: editor.dragVisual ? editor.iconUrlFor(editor.dragVisual.bgImagePath) : ""
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                }
            }
            Item {
                visible: !!(editor.dragVisual && editor.dragVisual.iconPath)
                anchors.horizontalCenter: parent.horizontalCenter; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -7
                width: Math.round(parent.width * 0.38); height: width
                readonly property bool tintSvg: !!(editor.dragVisual && editor.shouldTintSvg(editor.dragVisual.iconPath))
                Image { id: ghostIcon; anchors.fill: parent; source: editor.dragVisual ? editor.iconUrlFor(editor.dragVisual.iconPath) : ""; sourceSize: Qt.size(width * 2, height * 2); fillMode: Image.PreserveAspectFit; smooth: true; visible: !parent.tintSvg }
                MultiEffect { visible: parent.tintSvg; anchors.fill: ghostIcon; source: ghostIcon; colorization: 1.0; colorizationColor: editor.dragVisual ? editor.dragVisual.fg : "#ffffff" }
            }
            Text {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 4 }
                horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                font.pixelSize: 10; font.bold: true; color: editor.dragVisual ? editor.dragVisual.fg : "#ffffff"
                text: editor.dragVisual ? (editor.dragVisual.label || "") : ""; textFormat: Text.PlainText
            }
        }
    }

    // =========================================================================
    // PANE 3 (RIGHT/LEFT) — Dockable Key Inspector with StudioFold (matches StudioWidgetProperties)
    // =========================================================================
    Studio.StudioSection {
        id: inspectorPane
        theme: editor.colors
        visible: !editor.canvasMaximized
        SplitView.preferredWidth: 332
        SplitView.minimumWidth: 292
        SplitView.maximumWidth: 462
        transform: Translate { id: inspectorShift; x: 0 }

        readonly property QtObject inspectorFoldController: QtObject {
            id: foldController
            readonly property bool autoCollapse: (editor.win && typeof editor.win.inspectorAutoCollapse === "boolean") ? editor.win.inspectorAutoCollapse : editor.localAutoCollapse
            signal expandAllRequested()
            signal collapseAllRequested()
            signal sectionOpened(var source)
            signal singleOpenEnforced(var token)
            function setAutoCollapse(enabled) {
                if (editor.win && typeof editor.win.inspectorAutoCollapse === "boolean") editor.win.inspectorAutoCollapse = enabled
                else editor.localAutoCollapse = enabled
            }
            function notifyOpened(fold) { if (autoCollapse && fold) sectionOpened(fold) }
            function expandAll() { if (autoCollapse) setAutoCollapse(false); expandAllRequested() }
            function collapseAll() { collapseAllRequested() }
            function toggleAutoCollapse() {
                const next = !autoCollapse
                setAutoCollapse(next)
                if (next) singleOpenEnforced({ kept: false })
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 7

            // Header: sliders.svg + StudioHeading + dock-left/dock-right button
            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Image {
                    Layout.preferredWidth: 16; Layout.preferredHeight: 16
                    source: Qt.resolvedUrl("../../studio/icons/actions/sliders.svg")
                    sourceSize: Qt.size(32, 32); fillMode: Image.PreserveAspectFit; smooth: true
                    layer.enabled: inspectorPane.visible
                    layer.effect: MultiEffect { colorization: 1; colorizationColor: editor.colors.accentText; autoPaddingEnabled: false }
                }
                Studio.StudioHeading {
                    Layout.fillWidth: true; theme: editor.colors
                    text: editor.hasDialSelection
                        ? editor.tr("streamdeck.dial.title", { index: editor.selectedDialIndex + 1 }, "Molette #" + (editor.selectedDialIndex + 1))
                        : editor.multiSelected
                            ? editor.tr("streamdeck.inspector.multiTitle", { count: editor.selectedCount }, editor.selectedCount + " touches sélectionnées")
                            : (editor.hasSelection
                                ? editor.tr("streamdeck.inspector.title", { index: editor.selectedKeyIndex + 1 }, "Touche #" + (editor.selectedKeyIndex + 1))
                                : editor.tr("streamdeck.inspector.heading", null, "Propriétés du widget"))
                }
                Button {
                    id: toggleSideBtn
                    objectName: "sdToggleInspectorSideBtn"
                    width: 26; height: 26; padding: 0; hoverEnabled: true; focusPolicy: Qt.NoFocus
                    onClicked: editor.toggleInspectorSide()
                    background: Rectangle { radius: 5; color: toggleSideBtn.down ? editor.colors.pressed : toggleSideBtn.hovered ? editor.colors.hover : "transparent" }
                    contentItem: Item {
                        Image {
                            anchors.centerIn: parent; width: 15; height: 15
                            source: Qt.resolvedUrl("../../studio/icons/actions/" + (editor.inspectorOnLeft ? "dock-right.svg" : "dock-left.svg"))
                            sourceSize: Qt.size(30, 30); fillMode: Image.PreserveAspectFit; smooth: true
                            layer.enabled: toggleSideBtn.visible
                            layer.effect: MultiEffect { colorization: 1; colorizationColor: toggleSideBtn.hovered ? editor.colors.accent : editor.colors.muted; autoPaddingEnabled: false }
                        }
                    }
                    Design.EdgeToolTip {
                        palette: editor.colors
                        uiScale: editor.win && editor.win.uiScale ? editor.win.uiScale : 1
                        id: toggleSideTip
                        visible: toggleSideBtn.hovered; delay: 300
                        text: editor.inspectorOnLeft
                            ? editor.tr("studio.inspector.dockRight", null, "Déplacer l’inspecteur à droite")
                            : editor.tr("studio.inspector.dockLeft", null, "Déplacer l’inspecteur à gauche")
                    }
                }
            }

            // Inspector action bar (matches StudioWidgetProperties.inspectorActionBar)
            RowLayout {
                Layout.fillWidth: true; spacing: 4
                ActionToolButton {
                    objectName: "sdTestKeyBtn"
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "../pages/shortcuts.svg"
                    enabled: editor.hasSelection && editor.activeKeyCfg.actionType !== "none"
                    tip: editor.tr("streamdeck.inspector.test", null, "Tester l'appui")
                    onClicked: {
                        if (editor.serial && typeof editor.triggerKeyReal === "function")
                            editor.triggerKeyReal(editor.serial, editor.selectedKeyIndex)
                    }
                }
                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 18; Layout.leftMargin: 2; Layout.rightMargin: 2; color: editor.colors.border }
                ActionToolButton {
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "expand-all.svg"
                    enabled: editor.hasSelection
                    tip: editor.tr("studio.inspector.expandAll", null, "Tout déplier")
                    onClicked: foldController.expandAll()
                }
                ActionToolButton {
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "collapse-all.svg"
                    enabled: editor.hasSelection
                    tip: editor.tr("studio.inspector.collapseAll", null, "Tout replier")
                    onClicked: foldController.collapseAll()
                }
                ActionToolButton {
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "accordion.svg"
                    active: foldController.autoCollapse
                    enabled: editor.hasSelection
                    tip: foldController.autoCollapse
                        ? editor.tr("studio.inspector.autoCollapseOn", null, "Repli automatique activé (une section à la fois)")
                        : editor.tr("studio.inspector.autoCollapseOff", null, "Repli automatique (une section à la fois)")
                    onClicked: foldController.toggleAutoCollapse()
                }
                Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 18; Layout.leftMargin: 2; Layout.rightMargin: 2; color: editor.colors.border }
                ActionToolButton {
                    objectName: "sdClearKeyBtn"
                    Layout.fillWidth: true; implicitHeight: 30
                    iconFile: "trash.svg"; destructive: true
                    badgeText: editor.multiSelected ? String(editor.selectedCount) : ""
                    enabled: editor.hasAnySelectedKeyContent
                    tip: editor.tr("streamdeck.inspector.clear", null, "Vider la touche") + " (Suppr)"
                    onClicked: editor.deleteSelectedKey()
                }
            }

            Studio.StudioSmallText {
                visible: editor.clipboardKey !== null
                theme: editor.colors
                text: editor.tr("streamdeck.inspector.clipboardNote", null, "Presse-papiers prêt · Ctrl+V pour coller")
            }

            // Empty selection state (matches StudioWidgetProperties emptySelection)
            Studio.StudioSmallText {
                visible: !editor.hasSelection && !editor.hasDialSelection
                theme: editor.colors
                text: editor.tr("streamdeck.inspector.emptySelection", null, "Sélectionne une touche (Ctrl+clic pour ajouter/retirer, Shift+clic pour une plage, ou glisse un rectangle).")
            }
            Item { Layout.fillHeight: true; visible: !editor.hasSelection && !editor.hasDialSelection }

            // Stream Deck+ Rotary Dial Inspector
            ScrollView {
                id: sdDialInspectorScroll
                visible: editor.hasDialSelection
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true; contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                ColumnLayout {
                    width: Math.max(0, sdDialInspectorScroll.availableWidth - 6)
                    spacing: 8

                    Studio.StudioFold {
                        title: editor.tr("streamdeck.dial.section", null, "Action de la molette")
                        expanded: true

                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 8

                            Studio.StudioComboBox {
                                objectName: "sdDialActionCombo"
                                Layout.fillWidth: true; popupZoom: editor.zoom
                                model: SD.DIAL_ACTION_TYPES.map(a => a.labelKey ? editor.tr(a.labelKey, null, a.fallback) : a.fallback)
                                currentIndex: Math.max(0, SD.DIAL_ACTION_TYPES.findIndex(a => a.id === editor.activeDialCfg.actionType))
                                onActivated: idx => {
                                    if (idx >= 0 && idx < SD.DIAL_ACTION_TYPES.length)
                                        editor.updateSelectedDial({ actionType: SD.DIAL_ACTION_TYPES[idx].id })
                                }
                            }

                            // PipeWire audio node for audio_volume
                            ColumnLayout {
                                visible: editor.activeDialCfg.actionType === "audio_volume"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.param.audioNode", null, "Périphérique / source PipeWire"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    visible: Array.isArray(editor.audioNodesList) && editor.audioNodesList.length > 0
                                    Layout.fillWidth: true; popupZoom: editor.zoom; model: editor.audioNodesList.map(n => n.label)
                                    currentIndex: Math.max(0, editor.audioNodesList.findIndex(n => n.key === String(editor.activeDialCfg.params.nodeKey || "")))
                                    onActivated: idx => { if (idx >= 0 && idx < editor.audioNodesList.length) editor.updateSelectedDial({ params: { nodeKey: editor.audioNodesList[idx].key, nodeLabel: editor.audioNodesList[idx].label } }) }
                                }
                            }

                            // OBS audio input for obs_input_volume
                            ColumnLayout {
                                visible: editor.activeDialCfg.actionType === "obs_input_volume"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.dial.obsInput", null, "Source audio OBS"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    visible: Array.isArray(editor.obsInputsList) && editor.obsInputsList.length > 0
                                    Layout.fillWidth: true; popupZoom: editor.zoom; model: editor.obsInputsList
                                    currentIndex: Math.max(0, editor.obsInputsList.indexOf(String(editor.activeDialCfg.params.inputName || "")))
                                    onActivated: idx => { if (idx >= 0 && idx < editor.obsInputsList.length) editor.updateSelectedDial({ params: { inputName: editor.obsInputsList[idx] } }) }
                                }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: editor.tr("streamdeck.param.sourcePlaceholder", null, "Nom de la source OBS…")
                                    text: String(editor.activeDialCfg.params.inputName || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedDial({ params: { inputName: text.trim() } })
                                }
                            }

                            // Step slider for volume / OBS dB / brightness
                            ColumnLayout {
                                visible: editor.activeDialCfg.actionType === "audio_volume" || editor.activeDialCfg.actionType === "obs_input_volume" || editor.activeDialCfg.actionType === "sd_brightness"
                                Layout.fillWidth: true; spacing: 4
                                readonly property int maxStep: editor.activeDialCfg.actionType === "obs_input_volume" ? 12 : 25
                                readonly property int defStep: editor.activeDialCfg.actionType === "obs_input_volume" ? 2 : 5
                                Text {
                                    text: editor.tr("streamdeck.dial.step", null, "Pas par cran") + " (" + Math.round(Number(editor.activeDialCfg.params.step) || parent.defStep) + (editor.activeDialCfg.actionType === "obs_input_volume" ? " dB)" : "%)")
                                    font.pixelSize: 12; color: editor.colors.muted
                                }
                                Studio.StudioSlider {
                                    Layout.fillWidth: true; from: 1; to: parent.maxStep; stepSize: 1
                                    value: Math.max(1, Math.min(parent.maxStep, Math.round(Number(editor.activeDialCfg.params.step) || parent.defStep)))
                                    onMoved: editor.updateSelectedDial({ params: { step: Math.round(value) } })
                                }
                            }

                            // Camera dial options (camera selector + press action)
                            ColumnLayout {
                                visible: editor.activeDialCfg.actionType === "camera_pan" || editor.activeDialCfg.actionType === "camera_tilt" || editor.activeDialCfg.actionType === "camera_zoom"
                                Layout.fillWidth: true; spacing: 6
                                Text { text: editor.tr("camera.dial.pressAction", null, "Action à l’appui"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    Layout.fillWidth: true; implicitHeight: 34; popupZoom: editor.zoom
                                    model: [
                                        editor.tr("camera.ptz.center", null, "Centrer"),
                                        editor.tr("camera.dial.pressTracking", null, "Basculer Suivi IA")
                                    ]
                                    currentIndex: String(editor.activeDialCfg.params.pressAction || "center") === "tracking" ? 1 : 0
                                    onActivated: idx => editor.updateSelectedDial({ params: { pressAction: idx === 1 ? "tracking" : "center" } })
                                }
                            }

                            // Test turn (- / Press / +)
                            RowLayout {
                                visible: editor.activeDialCfg.actionType !== "none"
                                Layout.fillWidth: true; spacing: 4
                                Studio.StudioButton {
                                    Layout.fillWidth: true; implicitHeight: 30; text: "−"
                                    onClicked: if (editor.serial && typeof editor.triggerDialTurnReal === "function") editor.triggerDialTurnReal(editor.serial, editor.selectedDialIndex, -1)
                                }
                                Studio.StudioButton {
                                    Layout.fillWidth: true; implicitHeight: 30; text: editor.tr("streamdeck.dial.press", null, "Appui")
                                    onClicked: if (editor.serial && typeof editor.triggerDialPressReal === "function") editor.triggerDialPressReal(editor.serial, editor.selectedDialIndex)
                                }
                                Studio.StudioButton {
                                    Layout.fillWidth: true; implicitHeight: 30; text: "+"
                                    onClicked: if (editor.serial && typeof editor.triggerDialTurnReal === "function") editor.triggerDialTurnReal(editor.serial, editor.selectedDialIndex, 1)
                                }
                            }
                        }
                    }

                    Studio.StudioFold {
                        title: editor.tr("streamdeck.inspector.appearance", null, "Apparence")
                        expanded: true
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 8
                            Text { text: editor.tr("streamdeck.inspector.label", null, "Libellé personnalisé"); font.pixelSize: 12; color: editor.colors.muted }
                            TextField {
                                Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                placeholderText: editor.tr("streamdeck.inspector.labelPlaceholder", null, "Automatique si vide…")
                                text: editor.activeDialCfg.label || ""
                                background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                onEditingFinished: editor.updateSelectedDial({ label: text.trim() })
                            }
                            Text { text: editor.tr("streamdeck.inspector.accentColor", null, "Couleur d'accent / actif"); font.pixelSize: 12; color: editor.colors.muted }
                            RowLayout {
                                spacing: 6
                                Repeater {
                                    model: editor.accentSwatches
                                    delegate: Rectangle {
                                        required property string modelData
                                        width: 24; height: 24; radius: 6
                                        color: modelData || editor.colors.accent
                                        border.width: (editor.activeDialCfg.accentColor || "") === modelData ? 2 : 1
                                        border.color: (editor.activeDialCfg.accentColor || "") === modelData ? editor.colors.text : editor.colors.border
                                        Text { anchors.centerIn: parent; visible: modelData === ""; text: "A"; font.pixelSize: 10; color: "#ffffff" }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editor.updateSelectedDial({ accentColor: modelData }) }
                                    }
                                }
                            }
                            Studio.StudioButton {
                                Layout.fillWidth: true; implicitHeight: 30
                                text: editor.tr("streamdeck.dial.clear", null, "Vider la molette")
                                enabled: editor.activeDialCfg.actionType !== "none" || !!editor.activeDialCfg.label
                                onClicked: if (editor.serial && editor.activePageObj && typeof editor.clearDialReal === "function") editor.clearDialReal(editor.serial, editor.activePageObj.id, editor.selectedDialIndex)
                            }
                        }
                    }
                }
            }

            // Inspector ScrollView with custom 5px fade vertical ScrollBar
            ScrollView {
                id: sdInspectorScroll
                visible: editor.hasSelection
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true; contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                ScrollBar.vertical: ScrollBar {
                    id: sdInspScrollBar
                    readonly property bool canScroll: size > 0 && size < 0.999
                    property bool scrollingRecent: false
                    readonly property bool shown: canScroll && (scrollingRecent || hovered || pressed)
                    parent: sdInspectorScroll; x: sdInspectorScroll.width - width; y: sdInspectorScroll.topPadding; height: sdInspectorScroll.availableHeight
                    z: 5; width: editor.scrollBarWidth; implicitWidth: editor.scrollBarWidth; padding: 0; topPadding: 2; bottomPadding: 2; policy: ScrollBar.AsNeeded; visible: canScroll; hoverEnabled: true; minimumSize: 0.14
                    onPositionChanged: if (canScroll) { scrollingRecent = true; sdInspScrollTimer.restart() }
                    Timer { id: sdInspScrollTimer; interval: 450; repeat: false; onTriggered: sdInspScrollBar.scrollingRecent = false }
                    contentItem: Rectangle {
                        implicitWidth: editor.scrollBarWidth; implicitHeight: 24; radius: 2.5
                        color: sdInspScrollBar.pressed ? editor.colors.accent : editor.colors.muted
                        opacity: !sdInspScrollBar.shown ? 0.0 : sdInspScrollBar.pressed ? 0.68 : sdInspScrollBar.hovered ? 0.50 : 0.30
                        Behavior on opacity { NumberAnimation { duration: sdInspScrollBar.shown ? 110 : 240; easing.type: Easing.OutCubic } }
                    }
                    background: Item {}
                }

                ColumnLayout {
                    width: Math.max(0, sdInspectorScroll.availableWidth - (sdInspScrollBar.canScroll ? editor.scrollGutter : 0))
                    spacing: 8

                    // Selected action identity card (matches StudioWidgetProperties.selectedWidgetCard)
                    Rectangle {
                        id: selectedActionCard
                        objectName: "sdInspectorActionCard"
                        readonly property bool isMixed: editor.selectedCommonActionType === "__mixed__"
                        readonly property bool isEmpty: !isMixed && (editor.selectedCommonActionType === "" || editor.selectedCommonActionType === "none")
                        readonly property var actionMeta: {
                            void editor.activeLocale
                            return (!isMixed && !isEmpty) ? SD.describeAction(editor.activeActionDef, editor.i18n) : null
                        }
                        readonly property string cardIcon: isMixed
                            ? "studio/icons/actions/grid.svg"
                            : isEmpty
                                ? "studio/icons/pages/shortcuts.svg"
                                : (actionMeta && actionMeta.iconPath ? actionMeta.iconPath : "studio/icons/pages/shortcuts.svg")
                        readonly property string cardTitle: isMixed
                            ? editor.tr("streamdeck.inspector.mixedActions", null, "Widgets multiples")
                            : isEmpty
                                ? editor.tr("streamdeck.inspector.emptyKey", null, "Touche vide")
                                : (actionMeta ? actionMeta.title : "")
                        readonly property string cardSubtitle: isMixed
                            ? editor.tr("streamdeck.inspector.multiTitle", { count: editor.selectedCount }, editor.selectedCount + " touches sélectionnées")
                            : isEmpty
                                ? editor.tr("streamdeck.inspector.emptyKeyHint", null, "Cliquez ou glissez un widget depuis la bibliothèque")
                                : SD.categoryLabelForAction(editor.activeActionDef, editor.i18n)

                        Layout.fillWidth: true
                        implicitHeight: 54
                        radius: 10
                        color: editor.colors.bg
                        border.width: 1
                        border.color: editor.colors.border

                        RowLayout {
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 8
                                color: editor.colors.surface
                                border.width: 1; border.color: editor.colors.border
                                Image {
                                    anchors.centerIn: parent; width: 18; height: 18
                                    source: editor.iconUrlFor(selectedActionCard.cardIcon)
                                    sourceSize: Qt.size(36, 36); fillMode: Image.PreserveAspectFit; smooth: true
                                    opacity: selectedActionCard.isEmpty ? 0.55 : 1.0
                                    layer.enabled: selectedActionCard.visible
                                    layer.effect: MultiEffect {
                                        colorization: 1
                                        colorizationColor: selectedActionCard.isEmpty ? editor.colors.muted : editor.colors.accentText
                                        autoPaddingEnabled: false
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    text: selectedActionCard.cardTitle
                                    font.pixelSize: 14; font.bold: true
                                    color: selectedActionCard.isEmpty ? editor.colors.muted : editor.colors.text
                                    elide: Text.ElideRight; textFormat: Text.PlainText
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: selectedActionCard.cardSubtitle
                                    font.pixelSize: 11
                                    color: editor.colors.muted
                                    elide: Text.ElideRight; textFormat: Text.PlainText
                                }
                            }
                        }
                    }

                    Studio.StudioSmallText {
                        visible: editor.multiSelected
                        theme: editor.colors
                        text: editor.tr("streamdeck.inspector.multiHint", null, "Les modifications ci-dessous s'appliquent à toutes les touches sélectionnées.")
                    }

                    // Fold 1: Action parameters (shown only when the configured action has parameters)
                    Studio.StudioFold {
                        objectName: "sdActionParamsFold"
                        visible: editor.selectedActionHasParams
                        title: editor.tr("streamdeck.inspector.params", null, "Paramètres")
                        expanded: true

                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 8

                            // OBS Scene
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "obs_scene" || editor.activeKeyCfg.actionType === "obs_source_toggle"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.param.obsScene", null, "Scène OBS"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    visible: Array.isArray(editor.obsScenesList) && editor.obsScenesList.length > 0
                                    Layout.fillWidth: true; popupZoom: editor.zoom; model: editor.obsScenesList
                                    currentIndex: Math.max(0, editor.obsScenesList.indexOf(String(editor.activeKeyCfg.params.sceneName || "")))
                                    onActivated: idx => { if (idx >= 0 && idx < editor.obsScenesList.length) editor.updateSelectedKey({ params: { sceneName: editor.obsScenesList[idx] } }) }
                                }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: editor.tr("streamdeck.param.scenePlaceholder", null, "Nom exact de la scène OBS…")
                                    text: String(editor.activeKeyCfg.params.sceneName || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { sceneName: text.trim() } })
                                }
                            }

                            // OBS Source
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "obs_source_toggle" || editor.activeKeyCfg.actionType === "obs_filter_toggle"
                                Layout.fillWidth: true; spacing: 4
                                readonly property var sourcesForScene: {
                                    const s = editor.activeKeyCfg.actionType === "obs_filter_toggle"
                                        ? ""
                                        : String(editor.activeKeyCfg.params.sceneName || "")
                                    return typeof editor.obsSceneSourcesProvider === "function" ? editor.obsSceneSourcesProvider(s) : []
                                }
                                Text { text: editor.tr("streamdeck.param.obsSource", null, "Source OBS"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    visible: parent.sourcesForScene.length > 0; Layout.fillWidth: true; popupZoom: editor.zoom; model: parent.sourcesForScene
                                    currentIndex: Math.max(0, parent.sourcesForScene.indexOf(String(editor.activeKeyCfg.params.sourceName || "")))
                                    onActivated: idx => { if (idx >= 0 && idx < parent.sourcesForScene.length) editor.updateSelectedKey({ params: { sourceName: parent.sourcesForScene[idx] } }) }
                                }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: editor.tr("streamdeck.param.sourcePlaceholder", null, "Nom de la source OBS…")
                                    text: String(editor.activeKeyCfg.params.sourceName || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { sourceName: text.trim() } })
                                }
                            }

                            // OBS Filter
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "obs_filter_toggle"
                                Layout.fillWidth: true; spacing: 4
                                readonly property var filtersForSource: {
                                    const s = String(editor.activeKeyCfg.params.sourceName || "")
                                    return (typeof editor.obsSourceFiltersProvider === "function" && s) ? editor.obsSourceFiltersProvider(s) : []
                                }
                                Text { text: editor.tr("streamdeck.param.obsFilter", null, "Filtre OBS"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    visible: parent.filtersForSource.length > 0; Layout.fillWidth: true; popupZoom: editor.zoom; model: parent.filtersForSource
                                    currentIndex: Math.max(0, parent.filtersForSource.indexOf(String(editor.activeKeyCfg.params.filterName || "")))
                                    onActivated: idx => { if (idx >= 0 && idx < parent.filtersForSource.length) editor.updateSelectedKey({ params: { filterName: parent.filtersForSource[idx] } }) }
                                }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: editor.tr("streamdeck.param.filterPlaceholder", null, "Nom du filtre OBS…")
                                    text: String(editor.activeKeyCfg.params.filterName || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { filterName: text.trim() } })
                                }
                            }

                            // OBS Macro
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "obs_macro"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.param.obsMacro", null, "Macro OBS (widget existant)"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    visible: Array.isArray(editor.obsMacrosList) && editor.obsMacrosList.length > 0
                                    Layout.fillWidth: true; popupZoom: editor.zoom; model: editor.obsMacrosList.map(m => m.title)
                                    currentIndex: Math.max(0, editor.obsMacrosList.findIndex(m => m.wid === String(editor.activeKeyCfg.params.macroWid || "")))
                                    onActivated: idx => { if (idx >= 0 && idx < editor.obsMacrosList.length) editor.updateSelectedKey({ params: { macroWid: editor.obsMacrosList[idx].wid, macroName: editor.obsMacrosList[idx].title } }) }
                                }
                                Text {
                                    visible: !Array.isArray(editor.obsMacrosList) || editor.obsMacrosList.length === 0
                                    Layout.fillWidth: true; wrapMode: Text.WordWrap; font.pixelSize: 12; color: editor.colors.muted
                                    text: editor.tr("streamdeck.param.noMacros", null, "Crée un widget Macro OBS dans Pages et widgets pour le sélectionner ici.")
                                }
                            }

                            // Audio Mute
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "audio_mute"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.param.audioNode", null, "Périphérique / source PipeWire"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    visible: Array.isArray(editor.audioNodesList) && editor.audioNodesList.length > 0
                                    Layout.fillWidth: true; popupZoom: editor.zoom; model: editor.audioNodesList.map(n => n.label)
                                    currentIndex: Math.max(0, editor.audioNodesList.findIndex(n => n.key === String(editor.activeKeyCfg.params.nodeKey || "")))
                                    onActivated: idx => { if (idx >= 0 && idx < editor.audioNodesList.length) editor.updateSelectedKey({ params: { nodeKey: editor.audioNodesList[idx].key, nodeLabel: editor.audioNodesList[idx].label } }) }
                                }
                            }

                            // Deck Page
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "deck_page"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.param.deckPage", null, "Page EdgeDeck cible"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    visible: Array.isArray(editor.deckPagesList) && editor.deckPagesList.length > 0
                                    Layout.fillWidth: true; popupZoom: editor.zoom; model: editor.deckPagesList.map(p => p.name)
                                    currentIndex: Math.max(0, editor.deckPagesList.findIndex(p => p.pid === String(editor.activeKeyCfg.params.pageId || "")))
                                    onActivated: idx => { if (idx >= 0 && idx < editor.deckPagesList.length) editor.updateSelectedKey({ params: { pageId: editor.deckPagesList[idx].pid, pageName: editor.deckPagesList[idx].name } }) }
                                }
                            }

                            // SD internal page / folder
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sd_page" || editor.activeKeyCfg.actionType === "sd_folder"
                                Layout.fillWidth: true; spacing: 6
                                Text { text: editor.tr("streamdeck.param.sdPage", null, "Page interne Stream Deck"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    visible: editor.pagesList.length > 0; Layout.fillWidth: true; popupZoom: editor.zoom; model: editor.pagesList.map(p => p.name)
                                    currentIndex: Math.max(0, editor.pagesList.findIndex(p => p.id === String(editor.activeKeyCfg.params.targetPageId || "")))
                                    onActivated: idx => { if (idx >= 0 && idx < editor.pagesList.length) editor.updateSelectedKey({ params: { targetPageId: editor.pagesList[idx].id, targetPageName: editor.pagesList[idx].name } }) }
                                }
                                Studio.StudioSwitch {
                                    visible: editor.activeKeyCfg.actionType === "sd_folder"
                                    Layout.fillWidth: true
                                    text: editor.tr("streamdeck.param.autoBack", null, "Bouton Retour auto en case 1")
                                    checked: editor.activeKeyCfg.params.autoBack !== false
                                    onToggled: editor.updateSelectedKey({ params: { autoBack: checked } })
                                }
                            }

                            // SD Page indicator click behavior
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sd_page_indicator"
                                Layout.fillWidth: true; spacing: 4
                                readonly property var modes: [
                                    { id: "next", label: editor.tr("streamdeck.param.indicatorNext", null, "Page suivante au clic") },
                                    { id: "home", label: editor.tr("streamdeck.param.indicatorHome", null, "Accueil au clic") },
                                    { id: "none", label: editor.tr("streamdeck.param.indicatorNone", null, "Affichage seul") }
                                ]
                                Text { text: editor.tr("streamdeck.param.onPress", null, "Action au clic"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    Layout.fillWidth: true; popupZoom: editor.zoom; model: parent.modes.map(m => m.label)
                                    currentIndex: Math.max(0, parent.modes.findIndex(m => m.id === String(editor.activeKeyCfg.params.onPress || "next")))
                                    onActivated: idx => { if (idx >= 0 && idx < parent.modes.length) editor.updateSelectedKey({ params: { onPress: parent.modes[idx].id } }) }
                                }
                            }

                            // SD Profile switch
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sd_profile"
                                Layout.fillWidth: true; spacing: 4
                                readonly property var opts: [{ id: "", name: editor.tr("streamdeck.param.profileNext", null, "Profil suivant (cycle)") }].concat(Array.isArray(editor.profilesList) ? editor.profilesList : [])
                                Text { text: editor.tr("streamdeck.param.profile", null, "Profil EdgeDeck cible"); font.pixelSize: 12; color: editor.colors.muted }
                                Studio.StudioComboBox {
                                    Layout.fillWidth: true; popupZoom: editor.zoom; model: parent.opts.map(p => p.name)
                                    currentIndex: Math.max(0, parent.opts.findIndex(p => p.id === String(editor.activeKeyCfg.params.profileId || "")))
                                    onActivated: idx => {
                                        if (idx >= 0 && idx < parent.opts.length)
                                            editor.updateSelectedKey({ params: { profileId: parent.opts[idx].id, profileName: parent.opts[idx].id ? parent.opts[idx].name : "" } })
                                    }
                                }
                            }

                            // SD Brightness step (+/-)
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sd_brightness_up" || editor.activeKeyCfg.actionType === "sd_brightness_down"
                                Layout.fillWidth: true; spacing: 4
                                Text {
                                    text: editor.tr("streamdeck.param.brightStep", null, "Pas de luminosité") + " (" + Math.round(Number(editor.activeKeyCfg.params.step) || 15) + "%)"
                                    font.pixelSize: 12; color: editor.colors.muted
                                }
                                Studio.StudioSlider {
                                    Layout.fillWidth: true; from: 5; to: 50; stepSize: 5
                                    value: Math.max(5, Math.min(50, Math.round(Number(editor.activeKeyCfg.params.step) || 15)))
                                    onMoved: editor.updateSelectedKey({ params: { step: Math.round(value) } })
                                }
                            }

                            // SD Brightness set / cycle presets
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sd_brightness_set"
                                Layout.fillWidth: true; spacing: 6
                                Text {
                                    text: editor.tr("streamdeck.param.brightLevel", null, "Niveau fixe") + " (" + SD.clampBrightness(editor.activeKeyCfg.params.level !== undefined ? editor.activeKeyCfg.params.level : 75) + "%)"
                                    font.pixelSize: 12; color: editor.colors.muted
                                }
                                Studio.StudioSlider {
                                    Layout.fillWidth: true; from: 0; to: 100; stepSize: 5
                                    value: SD.clampBrightness(editor.activeKeyCfg.params.level !== undefined ? editor.activeKeyCfg.params.level : 75)
                                    onMoved: editor.updateSelectedKey({ params: { level: Math.round(value) } })
                                }
                                Text { text: editor.tr("streamdeck.param.brightPresets", null, "Ou paliers cycliques (optionnel)"); font.pixelSize: 12; color: editor.colors.muted }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: "25,75,100"
                                    text: String(editor.activeKeyCfg.params.presets || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { presets: text.trim() } })
                                }
                            }

                            // SD Sleep (single device or all Stream Decks with grouped wake)
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sd_sleep"
                                Layout.fillWidth: true; spacing: 4
                                Studio.StudioSwitch {
                                    Layout.fillWidth: true
                                    text: editor.tr("streamdeck.param.sleepAllDevices", null, "Éteindre tous les Stream Deck")
                                    checked: !!editor.activeKeyCfg.params.allDevices
                                    onToggled: editor.updateSelectedKey({ params: { allDevices: checked } })
                                }
                            }

                            // SD Timer
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sd_timer"
                                Layout.fillWidth: true; spacing: 6
                                readonly property int curSec: Math.max(1, Math.round(Number(editor.activeKeyCfg.params.durationSec) || 60))
                                Text {
                                    text: editor.tr("streamdeck.param.timerDuration", null, "Durée") + " (" + SD.formatDuration(parent.curSec) + ")"
                                    font.pixelSize: 12; color: editor.colors.muted
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    Repeater {
                                        model: [30, 60, 300, 600]
                                        delegate: Studio.StudioButton {
                                            required property int modelData
                                            Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 11
                                            text: SD.formatDuration(modelData)
                                            highlighted: Math.max(1, Math.round(Number(editor.activeKeyCfg.params.durationSec) || 60)) === modelData
                                            onClicked: editor.updateSelectedKey({ params: { durationSec: modelData } })
                                        }
                                    }
                                }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: editor.tr("streamdeck.param.timerSecondsPlaceholder", null, "Durée en secondes (ex. 90)…")
                                    text: String(parent.curSec)
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: {
                                        const v = Math.max(1, Math.min(86400, Math.round(Number(text) || 60)))
                                        editor.updateSelectedKey({ params: { durationSec: v } })
                                    }
                                }
                            }

                            // SD Clock
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sd_clock"
                                Layout.fillWidth: true; spacing: 4
                                Studio.StudioSwitch {
                                    Layout.fillWidth: true
                                    text: editor.tr("streamdeck.param.showSeconds", null, "Afficher les secondes")
                                    checked: !!editor.activeKeyCfg.params.showSeconds
                                    onToggled: editor.updateSelectedKey({ params: { showSeconds: checked } })
                                }
                                Studio.StudioSwitch {
                                    Layout.fillWidth: true
                                    text: editor.tr("streamdeck.param.showDate", null, "Afficher la date")
                                    checked: !!editor.activeKeyCfg.params.showDate
                                    onToggled: editor.updateSelectedKey({ params: { showDate: checked } })
                                }
                            }

                            // SD Weather (live Tenor weather key)
                            ColumnLayout {
                                id: sdWeatherParamsBox
                                visible: editor.activeKeyCfg.actionType === "sd_weather"
                                Layout.fillWidth: true; spacing: 6
                                readonly property var weatherSvc: (editor.win && editor.win.service && editor.win.service.weatherService) ? editor.win.service.weatherService : null
                                property var searchResults: []
                                property bool searching: false
                                property bool searchedOnce: false

                                Connections {
                                    target: editor
                                    function onSelectedKeyIndexChanged() {
                                        sdWeatherParamsBox.searchResults = []
                                        sdWeatherParamsBox.searchedOnce = false
                                    }
                                }

                                Studio.StudioFieldLabel {
                                    theme: editor.colors
                                    text: editor.tr("streamdeck.param.weatherCity", null, "Ville (Open-Meteo)")
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    Studio.StudioPropertyInput {
                                        id: sdWeatherCityInput
                                        Layout.fillWidth: true
                                        placeholderText: editor.tr("studio.weather.citySearchPlaceholder", null, "Ex. Paris, Lyon, Montréal…")
                                        text: String(editor.activeKeyCfg.params.cityName || "Paris")
                                        Keys.onReturnPressed: sdWeatherSearchBtn.clicked()
                                    }
                                    Studio.StudioButton {
                                        id: sdWeatherSearchBtn
                                        enabled: !!sdWeatherParamsBox.weatherSvc && !sdWeatherParamsBox.searching && sdWeatherCityInput.text.trim().length >= 2
                                        text: sdWeatherParamsBox.searching
                                            ? editor.tr("studio.weather.searching", null, "…")
                                            : editor.tr("studio.weather.searchBtn", null, "Chercher")
                                        onClicked: {
                                            if (!sdWeatherParamsBox.weatherSvc) return
                                            sdWeatherParamsBox.searching = true
                                            sdWeatherParamsBox.searchedOnce = false
                                            const lang = (editor.i18n && editor.i18n.effectiveLocale && editor.i18n.effectiveLocale.startsWith("fr")) ? "fr" : "en"
                                            sdWeatherParamsBox.weatherSvc.searchCity(sdWeatherCityInput.text.trim(), lang, function(list) {
                                                sdWeatherParamsBox.searching = false
                                                sdWeatherParamsBox.searchedOnce = true
                                                sdWeatherParamsBox.searchResults = Array.isArray(list) ? list : []
                                            })
                                        }
                                    }
                                }
                                Studio.StudioSmallText {
                                    visible: sdWeatherParamsBox.searchedOnce && !sdWeatherParamsBox.searching && sdWeatherParamsBox.searchResults.length === 0
                                    theme: editor.colors
                                    text: editor.tr("studio.weather.noCityResults", null, "Aucune ville trouvée.")
                                }
                                ColumnLayout {
                                    visible: sdWeatherParamsBox.searchResults.length > 0
                                    Layout.fillWidth: true; spacing: 4
                                    Repeater {
                                        model: sdWeatherParamsBox.searchResults
                                        delegate: Studio.StudioButton {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            text: modelData.name
                                                + (modelData.admin1 ? (" · " + modelData.admin1) : "")
                                                + (modelData.country ? (" (" + modelData.country + ")") : "")
                                            onClicked: {
                                                const label = modelData.name + (modelData.countryCode ? (", " + modelData.countryCode) : "")
                                                editor.updateSelectedKey({
                                                    params: {
                                                        cityName: label,
                                                        lat: Number(modelData.lat),
                                                        lon: Number(modelData.lon)
                                                    }
                                                })
                                                sdWeatherCityInput.text = label
                                                sdWeatherParamsBox.searchResults = []
                                                sdWeatherParamsBox.searchedOnce = false
                                            }
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        Studio.StudioFieldLabel { theme: editor.colors; text: editor.tr("studio.weather.latitude", null, "Latitude") }
                                        Studio.StudioPropertyInput {
                                            Layout.fillWidth: true
                                            text: String(editor.activeKeyCfg.params.lat !== undefined ? editor.activeKeyCfg.params.lat : 48.8566)
                                            onEditingFinished: {
                                                const v = Number(text)
                                                if (Number.isFinite(v)) editor.updateSelectedKey({ params: { lat: Math.max(-90, Math.min(90, v)) } })
                                            }
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        Studio.StudioFieldLabel { theme: editor.colors; text: editor.tr("studio.weather.longitude", null, "Longitude") }
                                        Studio.StudioPropertyInput {
                                            Layout.fillWidth: true
                                            text: String(editor.activeKeyCfg.params.lon !== undefined ? editor.activeKeyCfg.params.lon : 2.3522)
                                            onEditingFinished: {
                                                const v = Number(text)
                                                if (Number.isFinite(v)) editor.updateSelectedKey({ params: { lon: Math.max(-180, Math.min(180, v)) } })
                                            }
                                        }
                                    }
                                }
                                Studio.StudioFieldLabel {
                                    theme: editor.colors
                                    text: editor.tr("streamdeck.param.weatherUnits", null, "Unités")
                                }
                                Studio.StudioComboBox {
                                    id: sdWeatherUnitsCombo
                                    Layout.fillWidth: true
                                    popupZoom: editor.zoom
                                    readonly property var ids: ["metric", "imperial"]
                                    model: [
                                        editor.tr("studio.weather.unitsMetric", null, "Métrique (°C, km/h)"),
                                        editor.tr("studio.weather.unitsImperial", null, "Impérial (°F, mph)")
                                    ]
                                    currentIndex: editor.activeKeyCfg.params.units === "imperial" ? 1 : 0
                                    onActivated: editor.updateSelectedKey({ params: { units: ids[currentIndex] } })
                                }
                                Studio.StudioSwitch {
                                    Layout.fillWidth: true
                                    text: editor.tr("streamdeck.param.weatherShowCity", null, "Afficher le nom de la ville")
                                    checked: editor.activeKeyCfg.params.showCity !== false
                                    onToggled: editor.updateSelectedKey({ params: { showCity: checked } })
                                }
                                Studio.StudioSwitch {
                                    Layout.fillWidth: true
                                    text: editor.tr("streamdeck.param.weatherShowMinMax", null, "Afficher min / max en badge")
                                    checked: !!editor.activeKeyCfg.params.showMinMax
                                    onToggled: editor.updateSelectedKey({ params: { showMinMax: checked } })
                                }
                            }

                            // Shared profile Macro / Macro Switch (Lot 3 unified editor)
                            Studio.StudioMacroEditor {
                                objectName: "sdSharedMacroEditor"
                                visible: editor.activeKeyCfg.actionType === "macro_run" || editor.activeKeyCfg.actionType === "macro_switch"
                                macrosList: editor.sharedMacrosList
                                pluginActions: editor.pluginActions
                                selectedMacroId: String(editor.activeKeyCfg.params.macroId || "")
                                isSwitch: editor.activeKeyCfg.actionType === "macro_switch"
                                i18n: editor.i18n
                                popupZoom: editor.zoom
                                optionsProvider: (source, sp) => editor.optionsForMacroStepSource(source, sp)
                                onSelectMacroRequested: (mid, mname) => editor.updateSelectedKey({ params: { macroId: mid, macroName: mname } })
                                onCreateMacroRequested: mode => {
                                    if (typeof editor.createMacroReal !== "function") return
                                    const created = editor.createMacroReal("", mode)
                                    if (created && created.id) editor.updateSelectedKey({ params: { macroId: created.id, macroName: created.name } })
                                }
                                onUpdateMacroRequested: macroObj => {
                                    if (typeof editor.updateMacroReal === "function") editor.updateMacroReal(macroObj)
                                }
                                onDeleteMacroRequested: mid => {
                                    if (typeof editor.deleteMacroReal === "function") editor.deleteMacroReal(mid)
                                }
                                onOpenFullEditorRequested: mid => {
                                    if (typeof editor.openMacroEditorReal === "function") editor.openMacroEditorReal(mid)
                                }
                            }

                            // SD Multi-action & Multi-switch steps
                            ColumnLayout {
                                id: multiActionEditor
                                visible: editor.activeKeyCfg.actionType === "sd_multi_action" || editor.activeKeyCfg.actionType === "sd_multi_switch"
                                Layout.fillWidth: true; spacing: 6
                                readonly property bool isSwitch: editor.activeKeyCfg.actionType === "sd_multi_switch"
                                property bool editingStateB: false
                                readonly property string activeParamKey: isSwitch ? (editingStateB ? "stepsBJson" : "stepsAJson") : "stepsJson"
                                readonly property var stepCandidates: editor.unifiedActions.filter(a => a && a.id !== "none" && a.id !== "sd_multi_action" && a.id !== "sd_multi_switch")
                                readonly property var currentSteps: SD.parseMultiSteps(editor.activeKeyCfg.params[activeParamKey])

                                function saveSteps(nextArr) {
                                    const patch = {}
                                    patch[activeParamKey] = JSON.stringify(nextArr)
                                    editor.updateSelectedKey({ params: patch })
                                }

                                RowLayout {
                                    visible: multiActionEditor.isSwitch
                                    Layout.fillWidth: true; spacing: 4
                                    Studio.StudioButton {
                                        Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 12
                                        text: editor.tr("streamdeck.param.stateA", null, "État A (OFF)")
                                        highlighted: !multiActionEditor.editingStateB
                                        onClicked: multiActionEditor.editingStateB = false
                                    }
                                    Studio.StudioButton {
                                        Layout.fillWidth: true; implicitHeight: 28; font.pixelSize: 12
                                        text: editor.tr("streamdeck.param.stateB", null, "État B (ON)")
                                        highlighted: multiActionEditor.editingStateB
                                        onClicked: multiActionEditor.editingStateB = true
                                    }
                                }

                                TextField {
                                    visible: multiActionEditor.isSwitch
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: multiActionEditor.editingStateB
                                        ? editor.tr("streamdeck.param.labelB", null, "Libellé État B…")
                                        : editor.tr("streamdeck.param.labelA", null, "Libellé État A…")
                                    text: String(editor.activeKeyCfg.params[multiActionEditor.editingStateB ? "labelB" : "labelA"] || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: {
                                        const patch = {}
                                        patch[multiActionEditor.editingStateB ? "labelB" : "labelA"] = text.trim()
                                        editor.updateSelectedKey({ params: patch })
                                    }
                                }

                                Repeater {
                                    model: multiActionEditor.currentSteps
                                    delegate: RowLayout {
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true; spacing: 4
                                        Studio.StudioComboBox {
                                            Layout.fillWidth: true; popupZoom: editor.zoom
                                            model: multiActionEditor.stepCandidates.map(a => a.labelKey ? editor.tr(a.labelKey, null, a.fallback) : a.fallback)
                                            currentIndex: Math.max(0, multiActionEditor.stepCandidates.findIndex(a => a.id === modelData.actionType))
                                            onActivated: idx => {
                                                if (idx < 0 || idx >= multiActionEditor.stepCandidates.length) return
                                                const next = multiActionEditor.currentSteps.slice()
                                                next[index] = Object.assign({}, next[index], { actionType: multiActionEditor.stepCandidates[idx].id })
                                                multiActionEditor.saveSteps(next)
                                            }
                                        }
                                        TextField {
                                            Layout.preferredWidth: 56; implicitHeight: 32; font.pixelSize: 12; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                            placeholderText: "ms"
                                            text: String(modelData.delayMs || 0)
                                            background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 6 }
                                            onEditingFinished: {
                                                const next = multiActionEditor.currentSteps.slice()
                                                next[index] = Object.assign({}, next[index], { delayMs: Math.max(0, Math.min(30000, Math.round(Number(text) || 0))) })
                                                multiActionEditor.saveSteps(next)
                                            }
                                        }
                                        Studio.StudioButton {
                                            implicitWidth: 28; implicitHeight: 32; text: "×"; font.pixelSize: 13
                                            onClicked: {
                                                const next = multiActionEditor.currentSteps.slice()
                                                next.splice(index, 1)
                                                multiActionEditor.saveSteps(next)
                                            }
                                        }
                                    }
                                }

                                Studio.StudioButton {
                                    Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12
                                    text: "+ " + editor.tr("streamdeck.param.addStep", null, "Ajouter une étape")
                                    enabled: multiActionEditor.currentSteps.length < 16
                                    onClicked: {
                                        const next = multiActionEditor.currentSteps.slice()
                                        next.push({ actionType: "music_play_pause", params: {}, delayMs: 0 })
                                        multiActionEditor.saveSteps(next)
                                    }
                                }
                            }

                            // System: Hotkey
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sys_hotkey"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.param.hotkey", null, "Raccourci clavier"); font.pixelSize: 12; color: editor.colors.muted }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: "ctrl+shift+m"
                                    text: String(editor.activeKeyCfg.params.keys || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { keys: text.trim() } })
                                }
                            }

                            // System: Hotkey Switch (A / B)
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sys_hotkey_switch"
                                Layout.fillWidth: true; spacing: 6
                                Text { text: editor.tr("streamdeck.param.hotkeyA", null, "Raccourci A"); font.pixelSize: 12; color: editor.colors.muted }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: "ctrl+shift+1"
                                    text: String(editor.activeKeyCfg.params.keysA || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { keysA: text.trim() } })
                                }
                                Text { text: editor.tr("streamdeck.param.hotkeyB", null, "Raccourci B"); font.pixelSize: 12; color: editor.colors.muted }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: "ctrl+shift+2"
                                    text: String(editor.activeKeyCfg.params.keysB || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { keysB: text.trim() } })
                                }
                            }

                            // System: Text
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sys_text"
                                Layout.fillWidth: true; spacing: 6
                                Text { text: editor.tr("streamdeck.param.text", null, "Texte à saisir"); font.pixelSize: 12; color: editor.colors.muted }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: editor.tr("streamdeck.param.textPlaceholder", null, "Texte prédéfini…")
                                    text: String(editor.activeKeyCfg.params.text || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { text: text } })
                                }
                                Studio.StudioSwitch {
                                    Layout.fillWidth: true
                                    text: editor.tr("streamdeck.param.pressEnter", null, "Appuyer sur Entrée après saisie")
                                    checked: !!editor.activeKeyCfg.params.pressEnter
                                    onToggled: editor.updateSelectedKey({ params: { pressEnter: checked } })
                                }
                            }

                            // System: Open app / file
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sys_open"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.param.openTarget", null, "Application ou fichier"); font.pixelSize: 12; color: editor.colors.muted }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: "firefox / ~/Documents/notes.md"
                                    text: String(editor.activeKeyCfg.params.target || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { target: text.trim() } })
                                }
                            }

                            // System: Open URL
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sys_url"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.param.url", null, "Adresse web (URL)"); font.pixelSize: 12; color: editor.colors.muted }
                                TextField {
                                    Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: "https://..."
                                    text: String(editor.activeKeyCfg.params.url || "")
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                    onEditingFinished: editor.updateSelectedKey({ params: { url: text.trim() } })
                                }
                            }

                            // System: Command / script
                            ColumnLayout {
                                visible: editor.activeKeyCfg.actionType === "sys_command"
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.param.command", null, "Commande / script"); font.pixelSize: 12; color: editor.colors.muted }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    TextField {
                                        Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                        placeholderText: "notify-send 'Hello'"
                                        text: String(editor.activeKeyCfg.params.command || "")
                                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                        onEditingFinished: editor.updateSelectedKey({ params: { command: text.trim() } })
                                    }
                                    Studio.StudioButton {
                                        objectName: "sdAppPickerButton"
                                        visible: !!(editor.win && typeof editor.win.openAppPicker === "function")
                                        implicitHeight: 34; font.pixelSize: 12
                                        text: editor.tr("studio.appPicker.button", null, "Applications…")
                                        onClicked: {
                                            editor.win.openAppPicker({ allowApplyMeta: true, applyNameAndIcon: true, prefer64: true }, function(app, applyMeta) {
                                                if (!app || !app.exec) return
                                                const patch = { params: { command: String(app.exec) } }
                                                if (applyMeta) {
                                                    if (app.name) patch.label = String(app.name)
                                                    const chosenIcon = String(app.resolvedIconPath || app.icon64Path || app.iconPath || "")
                                                    if (chosenIcon) patch.iconPath = chosenIcon
                                                }
                                                editor.updateSelectedKey(patch)
                                            })
                                        }
                                    }
                                }
                            }

                            // Declarative M07 plugin params
                            Repeater {
                                model: (editor.activeActionDef && editor.activeActionDef.isPlugin && Array.isArray(editor.activeActionDef.params))
                                    ? editor.activeActionDef.params : []
                                delegate: ColumnLayout {
                                    id: dynParam
                                    required property var modelData
                                    Layout.fillWidth: true; spacing: 4
                                    readonly property string pKey: String(modelData.key || "")
                                    readonly property string pType: String(modelData.type || "string")
                                    readonly property var sourceOpts: modelData.source ? editor.optionsForParamSource(modelData.source) : []
                                    readonly property var curVal: editor.activeKeyCfg.params && editor.activeKeyCfg.params[pKey] !== undefined
                                        ? editor.activeKeyCfg.params[pKey]
                                        : (modelData.default !== undefined ? modelData.default : (pType === "bool" ? false : (pType === "int" ? 0 : "")))
                                    function commitParam(val) { const patch = {}; patch[pKey] = val; editor.updateSelectedKey({ params: patch }) }
                                    Text { text: SD.paramLabel(dynParam.modelData, editor.i18n); font.pixelSize: 12; color: editor.colors.muted; textFormat: Text.PlainText }
                                    Studio.StudioComboBox {
                                        visible: dynParam.pType === "string" && dynParam.sourceOpts.length > 0
                                        Layout.fillWidth: true; popupZoom: editor.zoom; model: dynParam.sourceOpts
                                        currentIndex: Math.max(0, dynParam.sourceOpts.indexOf(String(dynParam.curVal || "")))
                                        onActivated: idx => { if (idx >= 0 && idx < dynParam.sourceOpts.length) dynParam.commitParam(dynParam.sourceOpts[idx]) }
                                    }
                                    TextField {
                                        visible: dynParam.pType === "string" || dynParam.pType === "color"
                                        Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                        placeholderText: SD.paramPlaceholder(dynParam.modelData, editor.i18n); text: String(dynParam.curVal || "")
                                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                        onEditingFinished: dynParam.commitParam(text.trim())
                                    }
                                    Studio.StudioComboBox {
                                        visible: dynParam.pType === "select" && Array.isArray(dynParam.modelData.options)
                                        Layout.fillWidth: true; popupZoom: editor.zoom
                                        readonly property var rawOpts: Array.isArray(dynParam.modelData.options) ? dynParam.modelData.options : []
                                        model: rawOpts.map(o => SD.paramOptionLabel(dynParam.pKey, o, editor.i18n))
                                        currentIndex: Math.max(0, rawOpts.indexOf(String(dynParam.curVal || "")))
                                        onActivated: idx => { if (idx >= 0 && idx < rawOpts.length) dynParam.commitParam(rawOpts[idx]) }
                                    }
                                    Studio.StudioSwitch { visible: dynParam.pType === "bool"; checked: !!dynParam.curVal; onToggled: dynParam.commitParam(checked) }
                                    Studio.StudioSlider {
                                        visible: dynParam.pType === "int"; Layout.fillWidth: true
                                        from: Number.isFinite(dynParam.modelData.min) ? dynParam.modelData.min : 0
                                        to: Number.isFinite(dynParam.modelData.max) ? dynParam.modelData.max : 100
                                        stepSize: 1; value: Number(dynParam.curVal) || 0
                                        onMoved: dynParam.commitParam(Math.round(value))
                                    }
                                }
                            }
                        }
                    }

                    // Fold 2: Appearance (Label, Icon, Colors)
                    Studio.StudioFold {
                        title: editor.tr("streamdeck.inspector.appearance", null, "Apparence")
                        expanded: true

                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 8

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.inspector.label", null, "Libellé personnalisé"); font.pixelSize: 12; color: editor.colors.muted }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    TextField {
                                        objectName: "sdKeyLabelInput"
                                        Layout.fillWidth: true; implicitHeight: 34; font.pixelSize: 13; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                        enabled: !editor.activeKeyCfg.hideLabel
                                        opacity: editor.activeKeyCfg.hideLabel ? 0.5 : 1.0
                                        placeholderText: editor.activeKeyCfg.hideLabel
                                            ? editor.tr("streamdeck.inspector.labelHidden", null, "Titre masqué")
                                            : editor.tr("streamdeck.inspector.labelPlaceholder", null, "Automatique si vide…")
                                        text: editor.activeKeyCfg.label || ""
                                        background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 8 }
                                        onEditingFinished: editor.updateSelectedKey({ label: text.trim() })
                                    }
                                    Rectangle {
                                        id: hideLabelBtn
                                        objectName: "sdHideLabelBtn"
                                        Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 8
                                        readonly property bool hidden: !!editor.activeKeyCfg.hideLabel
                                        color: hidden ? editor.colors.accent : (hideLabelMa.containsMouse ? editor.colors.hover : editor.colors.surface)
                                        border.width: 1
                                        border.color: hidden ? editor.colors.accent : editor.colors.border
                                        Image {
                                            id: hideLabelEyeImg
                                            anchors.centerIn: parent; width: 16; height: 16
                                            source: editor.iconUrlFor("studio/icons/actions/eye.svg")
                                            sourceSize: Qt.size(32, 32); fillMode: Image.PreserveAspectFit; visible: false
                                        }
                                        MultiEffect {
                                            anchors.fill: hideLabelEyeImg; source: hideLabelEyeImg
                                            colorization: 1.0; colorizationColor: hideLabelBtn.hidden ? "#ffffff" : editor.colors.muted
                                        }
                                        // Diagonal slash overlay when title is hidden
                                        Rectangle {
                                            visible: hideLabelBtn.hidden
                                            anchors.centerIn: parent
                                            width: 18; height: 2; radius: 1
                                            rotation: -45; color: "#ffffff"
                                        }
                                        MouseArea {
                                            id: hideLabelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: editor.updateSelectedKey({ hideLabel: !hideLabelBtn.hidden })
                                        }
                                        ToolTip.visible: hideLabelMa.containsMouse
                                        ToolTip.delay: 350
                                        ToolTip.text: hideLabelBtn.hidden
                                            ? editor.tr("streamdeck.inspector.showLabelTooltip", null, "Afficher le titre sur le bouton")
                                            : editor.tr("streamdeck.inspector.hideLabelTooltip", null, "Masquer le titre sur le bouton")
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.inspector.bgColor", null, "Couleur de fond (inactif)"); font.pixelSize: 12; color: editor.colors.muted }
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
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editor.updateSelectedKey({ bgColor: modelData }) }
                                        }
                                    }
                                }
                                TextField {
                                    objectName: "sdKeyBgHexInput"
                                    Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: "#181b29"
                                    text: editor.activeKeyCfg.bgColor || ""
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 7 }
                                    onEditingFinished: {
                                        const hex = editor.normalizeHexInput(text)
                                        if (hex !== null) editor.updateSelectedKey({ bgColor: hex })
                                        else text = editor.activeKeyCfg.bgColor || ""
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.inspector.activeBgColor", null, "Couleur de fond (actif)"); font.pixelSize: 12; color: editor.colors.muted }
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
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: editor.updateSelectedKey({ activeColor: modelData }) }
                                        }
                                    }
                                }
                                TextField {
                                    objectName: "sdKeyActiveBgHexInput"
                                    Layout.fillWidth: true; implicitHeight: 30; font.pixelSize: 12; color: editor.colors.text; placeholderTextColor: editor.colors.muted
                                    placeholderText: "#8552f5"
                                    text: editor.activeKeyCfg.activeColor || ""
                                    background: Studio.StudioControlBackground { owner: parent; ink: editor.colors; down: false; focused: parent.activeFocus; radius: 7 }
                                    onEditingFinished: {
                                        const hex = editor.normalizeHexInput(text)
                                        if (hex !== null) editor.updateSelectedKey({ activeColor: hex })
                                        else text = editor.activeKeyCfg.activeColor || ""
                                    }
                                }
                            }

                            // Background image (Idle)
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.inspector.bgImageIdle", null, "Image de fond (inactif)"); font.pixelSize: 12; color: editor.colors.muted }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    Rectangle {
                                        Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 6
                                        color: editor.colors.surface; border.width: 1; border.color: editor.colors.border; clip: true
                                        Design.EdgeRoundedClip {
                                            anchors.fill: parent; anchors.margins: 1; radius: 5
                                            visible: !!(editor.activeKeyCfg.bgImagePath)
                                            Image { anchors.fill: parent; source: editor.iconUrlFor(editor.activeKeyCfg.bgImagePath); fillMode: Image.PreserveAspectCrop; smooth: true }
                                        }
                                        Text { anchors.centerIn: parent; visible: !editor.activeKeyCfg.bgImagePath; text: "—"; font.pixelSize: 11; color: editor.colors.muted }
                                    }
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideMiddle; font.pixelSize: 11
                                        color: editor.activeKeyCfg.bgImagePath ? editor.colors.text : editor.colors.muted
                                        text: editor.activeKeyCfg.bgImagePath ? editor.fileNameOf(editor.activeKeyCfg.bgImagePath) : editor.tr("streamdeck.inspector.noImage", null, "Aucune")
                                        textFormat: Text.PlainText
                                    }
                                    Studio.StudioButton {
                                        objectName: "sdBgImagePickBtn"
                                        text: editor.tr("streamdeck.inspector.chooseImage", null, "Choisir…")
                                        enabled: !editor.pickingImage
                                        onClicked: editor.pickImageRequested("bgImagePath", editor.activeKeyCfg.bgImagePath || "")
                                    }
                                    Studio.StudioButton {
                                        objectName: "sdBgImageClearBtn"
                                        visible: !!(editor.activeKeyCfg.bgImagePath)
                                        text: "×"
                                        onClicked: editor.updateSelectedKey({ bgImagePath: "" })
                                    }
                                }
                            }

                            // Background image (Active)
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.inspector.bgImageActive", null, "Image de fond (actif)"); font.pixelSize: 12; color: editor.colors.muted }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    Rectangle {
                                        Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 6
                                        color: editor.colors.surface; border.width: 1; border.color: editor.colors.border; clip: true
                                        Design.EdgeRoundedClip {
                                            anchors.fill: parent; anchors.margins: 1; radius: 5
                                            visible: !!(editor.activeKeyCfg.activeBgImagePath)
                                            Image { anchors.fill: parent; source: editor.iconUrlFor(editor.activeKeyCfg.activeBgImagePath); fillMode: Image.PreserveAspectCrop; smooth: true }
                                        }
                                        Text { anchors.centerIn: parent; visible: !editor.activeKeyCfg.activeBgImagePath; text: "—"; font.pixelSize: 11; color: editor.colors.muted }
                                    }
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideMiddle; font.pixelSize: 11
                                        color: editor.activeKeyCfg.activeBgImagePath ? editor.colors.text : editor.colors.muted
                                        text: editor.activeKeyCfg.activeBgImagePath ? editor.fileNameOf(editor.activeKeyCfg.activeBgImagePath) : editor.tr("streamdeck.inspector.sameAsIdle", null, "Identique")
                                        textFormat: Text.PlainText
                                    }
                                    Studio.StudioButton {
                                        objectName: "sdActiveBgImagePickBtn"
                                        text: editor.tr("streamdeck.inspector.chooseImage", null, "Choisir…")
                                        enabled: !editor.pickingImage
                                        onClicked: editor.pickImageRequested("activeBgImagePath", editor.activeKeyCfg.activeBgImagePath || editor.activeKeyCfg.bgImagePath || "")
                                    }
                                    Studio.StudioButton {
                                        objectName: "sdActiveBgImageClearBtn"
                                        visible: !!(editor.activeKeyCfg.activeBgImagePath)
                                        text: "×"
                                        onClicked: editor.updateSelectedKey({ activeBgImagePath: "" })
                                    }
                                }
                            }

                            // Center icon (Idle)
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.inspector.iconIdle", null, "Icône (inactif)"); font.pixelSize: 12; color: editor.colors.muted }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    Studio.StudioComboBox {
                                        Layout.fillWidth: true; popupZoom: editor.zoom
                                        model: { void editor.activeLocale; return SD.ICON_PRESETS.map(p => SD.iconPresetLabel(p, editor.i18n)) }
                                        currentIndex: Math.max(0, SD.ICON_PRESETS.findIndex(p => p.path === (editor.activeKeyCfg.iconPath || "")))
                                        onActivated: idx => { if (idx >= 0 && idx < SD.ICON_PRESETS.length) editor.updateSelectedKey({ iconPath: SD.ICON_PRESETS[idx].path }) }
                                    }
                                    Studio.StudioButton {
                                        objectName: "sdIconPickBtn"
                                        text: editor.tr("streamdeck.inspector.chooseFile", null, "Fichier…")
                                        enabled: !editor.pickingImage
                                        onClicked: editor.pickImageRequested("iconPath", editor.activeKeyCfg.iconPath || "")
                                    }
                                    Studio.StudioButton {
                                        visible: !!(editor.activeKeyCfg.iconPath && editor.activeKeyCfg.iconPath.startsWith("/"))
                                        text: "×"
                                        onClicked: editor.updateSelectedKey({ iconPath: "" })
                                    }
                                }
                                Text {
                                    visible: !!(editor.activeKeyCfg.iconPath && editor.activeKeyCfg.iconPath.startsWith("/"))
                                    Layout.fillWidth: true; elide: Text.ElideMiddle; font.pixelSize: 11; color: editor.colors.muted
                                    text: editor.fileNameOf(editor.activeKeyCfg.iconPath)
                                    textFormat: Text.PlainText
                                }
                            }

                            // Center icon (Active)
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 4
                                Text { text: editor.tr("streamdeck.inspector.iconActive", null, "Icône (actif)"); font.pixelSize: 12; color: editor.colors.muted }
                                RowLayout {
                                    Layout.fillWidth: true; spacing: 6
                                    Studio.StudioComboBox {
                                        Layout.fillWidth: true; popupZoom: editor.zoom
                                        model: { void editor.activeLocale; return SD.ICON_PRESETS.map((p, i) => i === 0 ? editor.tr("streamdeck.inspector.sameAsIdle", null, "Identique") : SD.iconPresetLabel(p, editor.i18n)) }
                                        currentIndex: Math.max(0, SD.ICON_PRESETS.findIndex(p => p.path === (editor.activeKeyCfg.activeIconPath || "")))
                                        onActivated: idx => { if (idx >= 0 && idx < SD.ICON_PRESETS.length) editor.updateSelectedKey({ activeIconPath: SD.ICON_PRESETS[idx].path }) }
                                    }
                                    Studio.StudioButton {
                                        objectName: "sdActiveIconPickBtn"
                                        text: editor.tr("streamdeck.inspector.chooseFile", null, "Fichier…")
                                        enabled: !editor.pickingImage
                                        onClicked: editor.pickImageRequested("activeIconPath", editor.activeKeyCfg.activeIconPath || editor.activeKeyCfg.iconPath || "")
                                    }
                                    Studio.StudioButton {
                                        visible: !!(editor.activeKeyCfg.activeIconPath)
                                        text: "×"
                                        onClicked: editor.updateSelectedKey({ activeIconPath: "" })
                                    }
                                }
                                Text {
                                    visible: !!(editor.activeKeyCfg.activeIconPath && editor.activeKeyCfg.activeIconPath.startsWith("/"))
                                    Layout.fillWidth: true; elide: Text.ElideMiddle; font.pixelSize: 11; color: editor.colors.muted
                                    text: editor.fileNameOf(editor.activeKeyCfg.activeIconPath)
                                    textFormat: Text.PlainText
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
