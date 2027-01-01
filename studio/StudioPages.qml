import QtQuick
import "StudioPalette.js" as StudioPalette
import "../modules/streamdeck" as StreamDeckUI
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: editorPage
    readonly property var editorColors: StudioPalette.forItem(editorPage)
    required property var win
    required property real viewportHeight
    signal deletePageRequested()
    signal resetRequested()

    readonly property int collapsedPagesWidth: 48
    property real expandedPagesWidth: 224
    property real animatedPagesWidth: 224
    property bool pagesCollapsed: !!(win && win.pageListCollapsed)
    property bool inspectorOnLeft: !!(win && win.inspectorOnLeft)
    readonly property bool canvasMaximized: !!(win && win.canvasMaximized)
    readonly property var sdRuntime: win && win.service ? win.service.streamDeckRuntime : null
    readonly property string editingStreamDeckSerial: {
        if (!win || !win.service || typeof win.service.editingStreamDeckSerial !== "function") return ""
        if (win.service.profiles) win.service.profiles.revision
        if (sdRuntime) { sdRuntime.configRevision; sdRuntime.physicalDevices }
        return String(win.service.editingStreamDeckSerial() || "")
    }
    readonly property bool isEditingStreamDeck: editingStreamDeckSerial.length > 0
    readonly property string inlineStreamDeckSerial: win && win.inlineStreamDeckSerial ? String(win.inlineStreamDeckSerial) : ""
    readonly property bool isInlineStreamDeck: !isEditingStreamDeck && inlineStreamDeckSerial.length > 0
    readonly property var inlineStreamDeckObj: {
        if (!isInlineStreamDeck || !sdRuntime) return null
        sdRuntime.configRevision; sdRuntime.physicalDevices
        const all = sdRuntime.allDevices()
        return all.find(d => d && d.serial === inlineStreamDeckSerial) || null
    }
    readonly property var inlineStreamDeckCfg: {
        if (!isInlineStreamDeck || !sdRuntime || !sdRuntime.config || !sdRuntime.config.devices) return null
        sdRuntime.configRevision
        return sdRuntime.config.devices[inlineStreamDeckSerial] || null
    }
    readonly property var unifiedDeckDisplays: {
        if (!win || !win.service || typeof win.service.activeDeckDisplayList !== "function") return []
        if (win.service.profiles) win.service.profiles.revision
        if (sdRuntime) { sdRuntime.configRevision; sdRuntime.physicalDevices }
        const list = win.service.activeDeckDisplayList()
        return Array.isArray(list) ? list : []
    }
    readonly property var orderedUnifiedDevices: {
        const list = unifiedDeckDisplays
        if (!Array.isArray(list) || list.length <= 1) return list
        let order = []
        try {
            const raw = win && typeof win.deviceBarOrderJson === "string" ? win.deviceBarOrderJson : "[]"
            const parsed = JSON.parse(raw)
            if (Array.isArray(parsed)) order = parsed.map(x => String(x || ""))
        } catch (e) { order = [] }
        if (order.length === 0) return list
        const byName = Object.create(null)
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].name) byName[String(list[i].name)] = list[i]
        }
        const out = []
        const seen = Object.create(null)
        for (let i = 0; i < order.length; ++i) {
            const k = order[i]
            if (k && byName[k] && !seen[k]) {
                seen[k] = true
                out.push(byName[k])
            }
        }
        for (let i = 0; i < list.length; ++i) {
            const k = list[i] && list[i].name ? String(list[i].name) : ""
            if (!k || !seen[k]) out.push(list[i])
        }
        return out
    }
    function reorderDevice(fromIndex, toIndex) {
        const list = orderedUnifiedDevices
        if (!Array.isArray(list) || fromIndex < 0 || toIndex < 0 || fromIndex >= list.length || toIndex >= list.length || fromIndex === toIndex)
            return
        const names = list.map(d => String(d && d.name ? d.name : "")).filter(Boolean)
        if (fromIndex >= names.length || toIndex >= names.length) return
        const moved = names.splice(fromIndex, 1)[0]
        names.splice(toIndex, 0, moved)
        if (win && typeof win.deviceBarOrderJson === "string")
            win.deviceBarOrderJson = JSON.stringify(names)
    }
    readonly property var editedStreamDeckObj: {
        if (!isEditingStreamDeck || !sdRuntime) return null
        sdRuntime.configRevision; sdRuntime.physicalDevices
        const all = sdRuntime.allDevices()
        return all.find(d => d && d.serial === editingStreamDeckSerial) || null
    }
    readonly property var editedStreamDeckCfg: {
        if (!isEditingStreamDeck || !sdRuntime || !sdRuntime.config || !sdRuntime.config.devices) return null
        sdRuntime.configRevision
        return sdRuntime.config.devices[editingStreamDeckSerial] || null
    }
    property bool pagesAnimating: false
    property bool inspectorMovedToLeft: false
    property bool deviceBarCollapsed: false
    readonly property string activeUnifiedDeviceName: {
        if (isEditingStreamDeck) return "sd:" + editingStreamDeckSerial
        if (win && win.service && typeof win.service.editingDisplay === "function") {
            if (win.service.profiles) win.service.profiles.revision
            return String(win.service.editingDisplay() || "")
        }
        return unifiedDeckDisplays.length > 0 ? String(unifiedDeckDisplays[0].name || "") : ""
    }

    Component.onCompleted: {
        animatedPagesWidth = pagesCollapsed ? collapsedPagesWidth : expandedPagesWidth
        if (inspectorOnLeft && !inspectorMovedToLeft) {
            pagesSplit.moveItem(2, 1)
            inspectorMovedToLeft = true
        }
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
        const oldCanvasX = canvasPane.x
        inspectorFlipAnim.stop()
        inspectorShift.x = 0
        canvasShift.x = 0

        if (nextLeft && !inspectorMovedToLeft) {
            pagesSplit.moveItem(2, 1)
            inspectorMovedToLeft = true
        } else if (!nextLeft && inspectorMovedToLeft) {
            pagesSplit.moveItem(1, 2)
            inspectorMovedToLeft = false
        }
        inspectorOnLeft = nextLeft
        if (win && typeof win.inspectorOnLeft === "boolean")
            win.inspectorOnLeft = nextLeft

        Qt.callLater(function() {
            const dxInspector = oldInspectorX - inspectorPane.x
            const dxCanvas = oldCanvasX - canvasPane.x
            if (Math.abs(dxInspector) < 1 && Math.abs(dxCanvas) < 1) return
            inspectorShiftAnim.from = dxInspector
            canvasShiftAnim.from = dxCanvas
            inspectorShift.x = dxInspector
            canvasShift.x = dxCanvas
            inspectorFlipAnim.restart()
        })
    }

    NumberAnimation {
        id: pagesWidthAnim
        target: editorPage
        property: "animatedPagesWidth"
        duration: 210
        easing.type: Easing.OutCubic
        onFinished: editorPage.pagesAnimating = false
    }

    ParallelAnimation {
        id: inspectorFlipAnim
        NumberAnimation {
            id: inspectorShiftAnim
            target: inspectorShift
            property: "x"
            to: 0
            duration: 240
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            id: canvasShiftAnim
            target: canvasShift
            property: "x"
            to: 0
            duration: 240
            easing.type: Easing.OutCubic
        }
    }

    spacing: 12

    StudioDeviceBar {
        id: visualDeviceBar
        visible: !editorPage.canvasMaximized && editorPage.orderedUnifiedDevices.length > 1
        devices: editorPage.orderedUnifiedDevices
        activeDeviceName: editorPage.activeUnifiedDeviceName
        customArtworks: editorPage.sdRuntime ? (editorPage.sdRuntime.deviceArtworksRevision, editorPage.sdRuntime.deviceArtworks) : ({})
        i18n: editorPage.win ? editorPage.win.i18n : null
        collapsed: editorPage.deviceBarCollapsed
        onToggleCollapsedRequested: editorPage.deviceBarCollapsed = !editorPage.deviceBarCollapsed
        onEditArtworkRequested: entry => { if (entry) deviceArtworkDialog.openForDevice(entry) }
        onReorderDeviceRequested: (fromIndex, toIndex) => editorPage.reorderDevice(fromIndex, toIndex)
        onSelectDeviceRequested: entry => {
            if (editorPage.win && typeof editorPage.win.closeInlineStreamDeck === "function")
                editorPage.win.closeInlineStreamDeck()
            if (entry && editorPage.win && editorPage.win.service && typeof editorPage.win.service.editDisplayInStudio === "function")
                editorPage.win.service.editDisplayInStudio(entry.name, entry.canvasCols || 64, entry.canvasRows || 18)
        }
    }

    StudioDeviceArtworkDialog {
        id: deviceArtworkDialog
        popupZoom: editorPage.win ? editorPage.win.uiScale : 1
        sdRuntime: editorPage.sdRuntime
        i18n: editorPage.win ? editorPage.win.i18n : null
    }

    Item {
        id: pagesWorkspace
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true

        SplitView {
            id: pagesSplit
            objectName: "studioPagesSplit"
            anchors.fill: parent
            visible: !editorPage.isEditingStreamDeck
            orientation: Qt.Horizontal
            handle: Rectangle {
                readonly property bool isPagesHandle: x <= pagesPane.x + pagesPane.width + 14
                readonly property bool lockHandle: editorPage.canvasMaximized || ((editorPage.pagesCollapsed || editorPage.pagesAnimating) && isPagesHandle)
                readonly property bool activeHandle: !lockHandle && (SplitHandle.pressed || SplitHandle.hovered)
                implicitWidth: 12
                visible: !editorPage.canvasMaximized
                enabled: !lockHandle
                color: editorPage.editorColors.bg

                Rectangle {
                    visible: parent.activeHandle
                    anchors.centerIn: parent
                    width: 3
                    height: parent.height
                    radius: 1.5
                    color: editorPage.editorColors.accent
                }
            }
            StudioPageList {
                id: pagesPane
                win: editorPage.win
                hideDeviceSelector: true
                visible: !editorPage.canvasMaximized
                collapsed: editorPage.pagesCollapsed
                onCollapseToggled: editorPage.togglePagesCollapsed()
                onDeletePageRequested: editorPage.deletePageRequested()
                SplitView.preferredWidth: editorPage.animatedPagesWidth
                SplitView.minimumWidth: (editorPage.pagesCollapsed || editorPage.pagesAnimating) ? editorPage.collapsedPagesWidth : 224
                SplitView.maximumWidth: (!editorPage.pagesAnimating && editorPage.pagesCollapsed) ? editorPage.collapsedPagesWidth : 310
            }
            StudioCanvasCatalog {
                id: canvasPane
                win: editorPage.win; viewportHeight: editorPage.viewportHeight
                visible: !editorPage.isInlineStreamDeck
                SplitView.fillWidth: true; SplitView.minimumWidth: 400
                transform: Translate { id: canvasShift; x: 0 }
            }
            StudioWidgetProperties {
                id: inspectorPane
                win: editorPage.win
                visible: !editorPage.canvasMaximized && !editorPage.isInlineStreamDeck
                inspectorOnLeft: editorPage.inspectorOnLeft
                onToggleSideRequested: editorPage.toggleInspectorSide()
                SplitView.preferredWidth:332; SplitView.minimumWidth:292; SplitView.maximumWidth:462
                transform: Translate { id: inspectorShift; x: 0 }
            }
            StreamDeckUI.StreamDeckPagesEditor {
                id: inlineStreamDeckEditor
                objectName: "inlineStreamDeckEditor"
                visible: editorPage.isInlineStreamDeck
                inlineEmbedded: true
                SplitView.fillWidth: true
                SplitView.minimumWidth: 520
                colors: editorPage.editorColors
                i18n: editorPage.win ? editorPage.win.i18n : null
                win: editorPage.win
                zoom: editorPage.win ? editorPage.win.uiScale : 1
                hideDeviceSelector: true
                deckDisplays: editorPage.unifiedDeckDisplays
                editedDeckDisplay: editorPage.isInlineStreamDeck ? ("sd:" + editorPage.inlineStreamDeckSerial) : ""
                showBackToDeck: true
                onBackToDeckRequested: {
                    if (editorPage.win && typeof editorPage.win.closeInlineStreamDeck === "function")
                        editorPage.win.closeInlineStreamDeck()
                }
                serial: editorPage.inlineStreamDeckSerial
                device: editorPage.inlineStreamDeckObj
                deviceCfg: editorPage.inlineStreamDeckCfg
                configRevision: editorPage.sdRuntime ? editorPage.sdRuntime.configRevision : 0
                liveRevision: editorPage.sdRuntime ? editorPage.sdRuntime.liveRevision : 0
                pluginActions: editorPage.sdRuntime ? editorPage.sdRuntime.pluginActions : []
                canUndo: editorPage.sdRuntime ? editorPage.sdRuntime.canUndo : false
                canRedo: editorPage.sdRuntime ? editorPage.sdRuntime.canRedo : false
                undoCount: editorPage.sdRuntime ? editorPage.sdRuntime.undoCount : 0
                redoCount: editorPage.sdRuntime ? editorPage.sdRuntime.redoCount : 0
                liveStateProvider: editorPage.sdRuntime ? (s => editorPage.sdRuntime.liveStateSnapshot(s)) : null
                obsScenesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.obsScenes()) : []
                obsInputsList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.obsInputs()) : []
                obsCollectionsList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.obsCollections()) : []
                obsProfilesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.obsProfiles()) : []
                cameraDevicesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.cameraDevicesList()) : []
                cameraPresetsProvider: editorPage.sdRuntime ? (cid => editorPage.sdRuntime.cameraPresetsList(cid)) : null
                obsSceneSourcesProvider: editorPage.sdRuntime ? (sc => editorPage.sdRuntime.obsSceneSources(sc)) : null
                obsSourceFiltersProvider: editorPage.sdRuntime ? (sr => editorPage.sdRuntime.obsSourceFilters(sr)) : null
                obsMacrosList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.win && editorPage.win.store ? editorPage.win.store.revision : 0, editorPage.sdRuntime.obsMacros()) : []
                sharedMacrosList: editorPage.sdRuntime ? (editorPage.sdRuntime.macrosRevision, editorPage.sdRuntime.macrosList()) : []
                createMacroReal: editorPage.sdRuntime ? ((n, m) => editorPage.sdRuntime.createMacro(n, m)) : null
                updateMacroReal: editorPage.sdRuntime ? (obj => editorPage.sdRuntime.updateMacro(obj)) : null
                deleteMacroReal: editorPage.sdRuntime ? (id => editorPage.sdRuntime.deleteMacro(id)) : null
                openMacroEditorReal: (editorPage.win && typeof editorPage.win.openMacroEditor === "function")
                    ? (mid => editorPage.win.openMacroEditor(mid)) : null
                audioNodesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.audioNodesList()) : []
                deckPagesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.win && editorPage.win.store ? editorPage.win.store.revision : 0, editorPage.sdRuntime.deckPagesList()) : []
                profilesList: editorPage.sdRuntime ? (editorPage.win && editorPage.win.service && editorPage.win.service.profiles ? editorPage.win.service.profiles.revision : 0, editorPage.sdRuntime.profilesList()) : []
                setDevicePageReal: editorPage.sdRuntime ? ((s, pid) => editorPage.sdRuntime.setDevicePage(s, pid)) : null
                addPageReal: editorPage.sdRuntime ? ((s, n) => editorPage.sdRuntime.addPage(s, n)) : null
                duplicatePageReal: editorPage.sdRuntime ? ((s, pid) => editorPage.sdRuntime.duplicatePage(s, pid)) : null
                movePageReal: editorPage.sdRuntime ? ((s, pid, d) => editorPage.sdRuntime.movePage(s, pid, d)) : null
                movePageToReal: editorPage.sdRuntime ? ((s, pid, idx) => editorPage.sdRuntime.movePageTo(s, pid, idx)) : null
                removePageReal: editorPage.sdRuntime ? ((s, pid) => editorPage.sdRuntime.removePage(s, pid)) : null
                confirmDeleteHandler: (editorPage.win && typeof editorPage.win.requestCustomDeletion === "function")
                    ? ((target, onConfirm) => editorPage.win.requestCustomDeletion(target, onConfirm))
                    : null
                renamePageReal: editorPage.sdRuntime ? ((s, pid, n) => editorPage.sdRuntime.renamePage(s, pid, n)) : null
                setKeyReal: editorPage.sdRuntime ? ((s, pid, idx, p) => editorPage.sdRuntime.setKey(s, pid, idx, p)) : null
                setKeysBatchReal: editorPage.sdRuntime ? ((s, pid, updates) => editorPage.sdRuntime.setKeysBatch(s, pid, updates)) : null
                clearKeyReal: editorPage.sdRuntime ? ((s, pid, idx) => editorPage.sdRuntime.clearKey(s, pid, idx)) : null
                clearKeysBatchReal: editorPage.sdRuntime ? ((s, pid, indices) => editorPage.sdRuntime.clearKeysBatch(s, pid, indices)) : null
                swapKeysReal: editorPage.sdRuntime ? ((s, pid, fromIdx, toIdx) => editorPage.sdRuntime.swapKeys(s, pid, fromIdx, toIdx)) : null
                triggerKeyReal: editorPage.sdRuntime ? ((s, idx) => editorPage.sdRuntime.triggerKey(s, idx)) : null
                setDialReal: editorPage.sdRuntime ? ((s, pid, idx, p) => editorPage.sdRuntime.setDial(s, pid, idx, p)) : null
                clearDialReal: editorPage.sdRuntime ? ((s, pid, idx) => editorPage.sdRuntime.clearDial(s, pid, idx)) : null
                triggerDialTurnReal: editorPage.sdRuntime ? ((s, idx, d) => editorPage.sdRuntime.triggerDialTurn(s, idx, d)) : null
                triggerDialPressReal: editorPage.sdRuntime ? ((s, idx) => editorPage.sdRuntime.triggerDialPress(s, idx)) : null
                undoReal: editorPage.sdRuntime ? (() => editorPage.sdRuntime.undo()) : null
                redoReal: editorPage.sdRuntime ? (() => editorPage.sdRuntime.redo()) : null
                pickingImage: !!(editorPage.sdRuntime && editorPage.sdRuntime.pickingImage)
                onPickImageRequested: (fieldName, currentPath) => {
                    if (editorPage.sdRuntime && inlineStreamDeckEditor.activePageObj && inlineStreamDeckEditor.selectedKeyIndex >= 0) {
                        editorPage.sdRuntime.pickImageForKey(
                            editorPage.inlineStreamDeckSerial,
                            inlineStreamDeckEditor.activePageObj.id,
                            inlineStreamDeckEditor.selectedKeyIndex,
                            fieldName,
                            currentPath
                        )
                    }
                }
            }
        }

        StreamDeckUI.StreamDeckPagesEditor {
            id: streamDeckPagesEditor
            anchors.fill: parent
            visible: editorPage.isEditingStreamDeck
            colors: editorPage.editorColors
            i18n: editorPage.win ? editorPage.win.i18n : null
            win: editorPage.win
            zoom: editorPage.win ? editorPage.win.uiScale : 1
            hideDeviceSelector: true
            deckDisplays: editorPage.unifiedDeckDisplays
            editedDeckDisplay: editorPage.isEditingStreamDeck ? ("sd:" + editorPage.editingStreamDeckSerial) : ""
            showBackToDeck: editorPage.unifiedDeckDisplays.some(d => d && d.name && !String(d.name).startsWith("sd:"))
            onBackToDeckRequested: {
                if (editorPage.win && typeof editorPage.win.returnToDeckFromStreamDeck === "function")
                    editorPage.win.returnToDeckFromStreamDeck()
            }
            onSelectDeviceRequested: entry => {
                if (entry && editorPage.win && editorPage.win.service && typeof editorPage.win.service.editDisplayInStudio === "function")
                    editorPage.win.service.editDisplayInStudio(entry.name, entry.canvasCols || 64, entry.canvasRows || 18)
            }
            serial: editorPage.editingStreamDeckSerial
            device: editorPage.editedStreamDeckObj
            deviceCfg: editorPage.editedStreamDeckCfg
            configRevision: editorPage.sdRuntime ? editorPage.sdRuntime.configRevision : 0
            liveRevision: editorPage.sdRuntime ? editorPage.sdRuntime.liveRevision : 0
            pluginActions: editorPage.sdRuntime ? editorPage.sdRuntime.pluginActions : []
            canUndo: editorPage.sdRuntime ? editorPage.sdRuntime.canUndo : false
            canRedo: editorPage.sdRuntime ? editorPage.sdRuntime.canRedo : false
            undoCount: editorPage.sdRuntime ? editorPage.sdRuntime.undoCount : 0
            redoCount: editorPage.sdRuntime ? editorPage.sdRuntime.redoCount : 0
            liveStateProvider: editorPage.sdRuntime ? (s => editorPage.sdRuntime.liveStateSnapshot(s)) : null
            obsScenesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.obsScenes()) : []
            obsInputsList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.obsInputs()) : []
            obsCollectionsList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.obsCollections()) : []
            obsProfilesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.obsProfiles()) : []
            cameraDevicesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.cameraDevicesList()) : []
            cameraPresetsProvider: editorPage.sdRuntime ? (cid => editorPage.sdRuntime.cameraPresetsList(cid)) : null
            obsSceneSourcesProvider: editorPage.sdRuntime ? (sc => editorPage.sdRuntime.obsSceneSources(sc)) : null
            obsSourceFiltersProvider: editorPage.sdRuntime ? (sr => editorPage.sdRuntime.obsSourceFilters(sr)) : null
            obsMacrosList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.win && editorPage.win.store ? editorPage.win.store.revision : 0, editorPage.sdRuntime.obsMacros()) : []
            sharedMacrosList: editorPage.sdRuntime ? (editorPage.sdRuntime.macrosRevision, editorPage.sdRuntime.macrosList()) : []
            createMacroReal: editorPage.sdRuntime ? ((n, m) => editorPage.sdRuntime.createMacro(n, m)) : null
            updateMacroReal: editorPage.sdRuntime ? (obj => editorPage.sdRuntime.updateMacro(obj)) : null
            deleteMacroReal: editorPage.sdRuntime ? (id => editorPage.sdRuntime.deleteMacro(id)) : null
            openMacroEditorReal: (editorPage.win && typeof editorPage.win.openMacroEditor === "function")
                ? (mid => editorPage.win.openMacroEditor(mid)) : null
            audioNodesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.sdRuntime.audioNodesList()) : []
            deckPagesList: editorPage.sdRuntime ? (editorPage.sdRuntime.liveRevision, editorPage.win && editorPage.win.store ? editorPage.win.store.revision : 0, editorPage.sdRuntime.deckPagesList()) : []
            profilesList: editorPage.sdRuntime ? (editorPage.win && editorPage.win.service && editorPage.win.service.profiles ? editorPage.win.service.profiles.revision : 0, editorPage.sdRuntime.profilesList()) : []
            setDevicePageReal: editorPage.sdRuntime ? ((s, pid) => editorPage.sdRuntime.setDevicePage(s, pid)) : null
            addPageReal: editorPage.sdRuntime ? ((s, n) => editorPage.sdRuntime.addPage(s, n)) : null
            duplicatePageReal: editorPage.sdRuntime ? ((s, pid) => editorPage.sdRuntime.duplicatePage(s, pid)) : null
            movePageReal: editorPage.sdRuntime ? ((s, pid, d) => editorPage.sdRuntime.movePage(s, pid, d)) : null
            movePageToReal: editorPage.sdRuntime ? ((s, pid, idx) => editorPage.sdRuntime.movePageTo(s, pid, idx)) : null
            removePageReal: editorPage.sdRuntime ? ((s, pid) => editorPage.sdRuntime.removePage(s, pid)) : null
            confirmDeleteHandler: (editorPage.win && typeof editorPage.win.requestCustomDeletion === "function")
                ? ((target, onConfirm) => editorPage.win.requestCustomDeletion(target, onConfirm))
                : null
            renamePageReal: editorPage.sdRuntime ? ((s, pid, n) => editorPage.sdRuntime.renamePage(s, pid, n)) : null
            setKeyReal: editorPage.sdRuntime ? ((s, pid, idx, p) => editorPage.sdRuntime.setKey(s, pid, idx, p)) : null
            setKeysBatchReal: editorPage.sdRuntime ? ((s, pid, updates) => editorPage.sdRuntime.setKeysBatch(s, pid, updates)) : null
            clearKeyReal: editorPage.sdRuntime ? ((s, pid, idx) => editorPage.sdRuntime.clearKey(s, pid, idx)) : null
            clearKeysBatchReal: editorPage.sdRuntime ? ((s, pid, indices) => editorPage.sdRuntime.clearKeysBatch(s, pid, indices)) : null
            swapKeysReal: editorPage.sdRuntime ? ((s, pid, fromIdx, toIdx) => editorPage.sdRuntime.swapKeys(s, pid, fromIdx, toIdx)) : null
            triggerKeyReal: editorPage.sdRuntime ? ((s, idx) => editorPage.sdRuntime.triggerKey(s, idx)) : null
            setDialReal: editorPage.sdRuntime ? ((s, pid, idx, p) => editorPage.sdRuntime.setDial(s, pid, idx, p)) : null
            clearDialReal: editorPage.sdRuntime ? ((s, pid, idx) => editorPage.sdRuntime.clearDial(s, pid, idx)) : null
            triggerDialTurnReal: editorPage.sdRuntime ? ((s, idx, d) => editorPage.sdRuntime.triggerDialTurn(s, idx, d)) : null
            triggerDialPressReal: editorPage.sdRuntime ? ((s, idx) => editorPage.sdRuntime.triggerDialPress(s, idx)) : null
            undoReal: editorPage.sdRuntime ? (() => editorPage.sdRuntime.undo()) : null
            redoReal: editorPage.sdRuntime ? (() => editorPage.sdRuntime.redo()) : null
            pickingImage: !!(editorPage.sdRuntime && editorPage.sdRuntime.pickingImage)
            onPickImageRequested: (fieldName, currentPath) => {
                if (editorPage.sdRuntime && streamDeckPagesEditor.activePageObj && streamDeckPagesEditor.selectedKeyIndex >= 0) {
                    editorPage.sdRuntime.pickImageForKey(
                        editorPage.editingStreamDeckSerial,
                        streamDeckPagesEditor.activePageObj.id,
                        streamDeckPagesEditor.selectedKeyIndex,
                        fieldName,
                        currentPath
                    )
                }
            }
        }
    }
}
