import QtQuick
import QtTest
import "../../modules/streamdeck"
import "../../studio" as StudioUI

Item {
    id: scene
    width: 1200
    height: 760

    property var triggeredCalls: []
    property var selectedDevices: []
    property var addedVirtualModels: []
    property var configureCalls: []
    property var setKeyCalls: []
    property var clearKeyCalls: []
    property var clearBatchCalls: []
    property var swapKeyCalls: []
    property var selectedDeviceNames: []

    // 1. Devices section + Hardware panel (as embedded in Périphériques)
    StreamDeckDevicesSection {
        id: devicesSec
        x: 0; y: 0; width: 300; height: 340
        selectedSerial: "virtual-1"
        devices: [
            {
                serial: "virtual-1",
                model: "mk2",
                name: "Stream Deck MK.2 / Original",
                label: "MK.2 Virtuel",
                cols: 5, rows: 3, keys: 15, keySize: 72,
                connected: false, supported: true, virtual: true, enabled: true, brightness: 80
            }
        ]
        onDeviceSelected: serial => scene.selectedDevices.push(serial)
        onAddVirtualRequested: modelId => scene.addedVirtualModels.push(modelId)
    }

    StreamDeckHardwarePanel {
        id: hwPanel
        x: 310; y: 0; width: 500; height: 340
        device: devicesSec.devices[0]
        workerStatus: ({ available: false, missing: ["python-elgato-streamdeck"], udevWarning: false, error: "" })
        onConfigureKeysRequested: serial => scene.configureCalls.push(serial)
    }

    // 2. Pages & widgets 3-pane editor (as embedded in StudioPages)
    StreamDeckPagesEditor {
        id: pagesEditor
        x: 0; y: 350; width: 1200; height: 410
        serial: "virtual-1"
        device: devicesSec.devices[0]
        deviceCfg: ({
            serial: "virtual-1",
            model: "mk2",
            label: "MK.2 Virtuel",
            virtual: true,
            enabled: true,
            brightness: 80,
            activePageId: "page-1",
            pages: [
                {
                    id: "page-1",
                    name: "Live",
                    keys: {
                        "0": { actionType: "obs_scene", label: "Main", iconPath: "", bgColor: "", activeColor: "", params: { sceneName: "Main" } },
                        "1": { actionType: "audio_mute", label: "Mic", iconPath: "", bgColor: "", activeColor: "", params: { nodeKey: "in:mic-1", nodeLabel: "Mic" } }
                    }
                }
            ]
        })
        deckDisplays: [
            { name: "DP-3", label: "XENEON EDGE", canvasCols: 64, canvasRows: 18 },
            { name: "sd:virtual-1", label: "MK.2 Virtuel", canvasCols: 5, canvasRows: 3 }
        ]
        editedDeckDisplay: "sd:virtual-1"
        liveStateProvider: function(_serial) {
            return {
                obs: { obs_connected: true, current_scene: "Main" },
                audioMutedByKey: { "in:mic-1": true },
                musicPlaying: false,
                deckCurrentPage: "page-1",
                sdCurrentPageId: "page-1"
            }
        }
        setKeyReal: function(serial, pageId, idx, patch) {
            scene.setKeyCalls.push({ serial: serial, pageId: pageId, idx: idx, actionType: patch.actionType })
        }
        clearKeyReal: function(serial, pageId, idx) {
            scene.clearKeyCalls.push({ serial: serial, pageId: pageId, idx: idx })
        }
        clearKeysBatchReal: function(serial, pageId, indices) {
            scene.clearBatchCalls.push({ serial: serial, pageId: pageId, indices: indices })
        }
        swapKeysReal: function(serial, pageId, fromIdx, toIdx) {
            scene.swapKeyCalls.push({ serial: serial, pageId: pageId, fromIdx: fromIdx, toIdx: toIdx })
        }
        triggerKeyReal: function(serial, idx) {
            scene.triggeredCalls.push({ serial: serial, idx: idx })
            return true
        }
    }

    StudioUI.StudioDeviceBar {
        id: deviceBar
        x: 0; y: 660; width: 900; height: 82
        devices: [
            { name: "HDMI-A-1", label: "Deck Principal", pixelWidth: 2560, pixelHeight: 720, canvasCols: 64, canvasRows: 18 },
            { name: "sd:XL-1", serial: "XL-1", deviceKind: "streamdeck", sdModel: "xl", keys: 32, dials: 0, connected: true, virtual: false, label: "Stream Deck XL" },
            { name: "sd:PLUS-1", serial: "PLUS-1", deviceKind: "streamdeck", sdModel: "plus", keys: 8, dials: 4, connected: true, virtual: false, label: "Stream Deck+" }
        ]
        activeDeviceName: "HDMI-A-1"
        onSelectDeviceRequested: entry => { scene.selectedDeviceNames.push(entry.name); activeDeviceName = entry.name }
        onToggleCollapsedRequested: collapsed = !collapsed
    }

    TestCase {
        name: "StreamDeckUnifiedViews"
        when: windowShown

        function test_devices_section_selects_and_adds_virtual() {
            scene.selectedDevices = []
            scene.addedVirtualModels = []
            const chooseBtn = findChild(devicesSec, "chooseSd_virtual-1")
            verify(chooseBtn !== null)
            mouseClick(chooseBtn)
            compare(scene.selectedDevices.length, 1)
            compare(scene.selectedDevices[0], "virtual-1")

            const addBtn = findChild(devicesSec, "sdAddVirtualBtn")
            verify(addBtn !== null)
            mouseClick(addBtn)
            compare(scene.addedVirtualModels.length, 1)
            compare(scene.addedVirtualModels[0], "mk2")
        }

        function test_hardware_panel_opens_key_editor() {
            scene.configureCalls = []
            const cfgBtn = findChild(hwPanel, "sdConfigureKeysBtn")
            verify(cfgBtn !== null)
            mouseClick(cfgBtn)
            compare(scene.configureCalls.length, 1)
            compare(scene.configureCalls[0], "virtual-1")
        }

        function test_pages_editor_grid_selection_and_test_trigger() {
            scene.triggeredCalls = []
            const tile0 = findChild(pagesEditor, "sdKeyTile_0")
            const tile1 = findChild(pagesEditor, "sdKeyTile_1")
            verify(tile0 !== null)
            verify(tile1 !== null)
            compare(tile0.vis.badge, "PGM")
            compare(tile1.vis.badge, "MUTE")

            mouseClick(tile1)
            compare(pagesEditor.selectedKeyIndex, 1)

            pagesEditor.selectedKeyIndex = 0
            const testBtn = findChild(pagesEditor, "sdTestKeyBtn")
            verify(testBtn !== null)
            mouseClick(testBtn)
            compare(scene.triggeredCalls.length, 1)
            compare(scene.triggeredCalls[0].serial, "virtual-1")
            compare(scene.triggeredCalls[0].idx, 0)
        }

        function test_quick_toolbar_copy_paste_delete_and_catalog() {
            scene.setKeyCalls = []
            scene.clearKeyCalls = []
            pagesEditor.selectedKeyIndex = 0
            const copyBtn = findChild(pagesEditor, "sdCopyKeyBtn")
            const pasteBtn = findChild(pagesEditor, "sdPasteKeyBtn")
            const delBtn = findChild(pagesEditor, "sdDeleteKeyBtn")
            verify(copyBtn !== null && pasteBtn !== null && delBtn !== null)
            verify(copyBtn.enabled && !pasteBtn.enabled && delBtn.enabled)

            mouseClick(copyBtn)
            verify(pasteBtn.enabled)

            pagesEditor.selectedKeyIndex = 3
            mouseClick(pasteBtn)
            compare(scene.setKeyCalls.length, 1)
            compare(scene.setKeyCalls[0].idx, 3)
            compare(scene.setKeyCalls[0].actionType, "obs_scene")

            pagesEditor.selectedKeyIndex = 0
            mouseClick(delBtn)
            compare(scene.clearKeyCalls.length, 1)
            compare(scene.clearKeyCalls[0].idx, 0)

            // Category filter + catalog card assign
            compare(pagesEditor.activeCategory, "all")
            verify(pagesEditor.actionSections.length >= 4)
            verify(findChild(pagesEditor, "sdCatalogSection_obs") !== null)

            const musicPill = findChild(pagesEditor, "sdCatPill_music")
            verify(musicPill !== null)
            mouseClick(musicPill)
            compare(pagesEditor.activeCategory, "music")
            verify(pagesEditor.filteredCatalogActions.length === 3)

            // Multi-selection + keyboard Delete shortcut triggers a single batch call (single undo entry)
            scene.clearKeyCalls = []
            scene.clearBatchCalls = []
            pagesEditor.selectKey(0, 0)
            pagesEditor.selectKey(1, Qt.ControlModifier)
            compare(pagesEditor.selectedKeyIndices.length, 2)
            pagesEditor.forceActiveFocus()
            keyClick(Qt.Key_Delete)
            compare(scene.clearKeyCalls.length, 0)
            compare(scene.clearBatchCalls.length, 1)
            compare(scene.clearBatchCalls[0].indices.length, 2)
            compare(scene.clearBatchCalls[0].indices[0], 0)
            compare(scene.clearBatchCalls[0].indices[1], 1)

            // Hover/right-click overlay quick bar exists on page row
            verify(findChild(pagesEditor, "sdPageHoverActions_page-1") !== null)

            // Layout parity controls: Ctrl+A, Escape clearSelection, collapse catalog, compact mode, collapse pages, maximize
            pagesEditor.selectAllKeys()
            compare(pagesEditor.selectedKeyIndices.length, 15)
            pagesEditor.clearSelection()
            compare(pagesEditor.selectedCount, 0)
            verify(!pagesEditor.hasSelection)

            pagesEditor.moveSelectionByArrow(1, 0, false)
            compare(pagesEditor.selectedKeyIndex, 0)
            pagesEditor.moveSelectionByArrow(1, 0, false)
            compare(pagesEditor.selectedKeyIndex, 1)

            pagesEditor.setCatalogCompactMode(true)
            verify(pagesEditor.catalogCompactMode)
            pagesEditor.setCatalogCompactMode(false)
            verify(!pagesEditor.catalogCompactMode)

            pagesEditor.toggleCatalogCollapsed()
            verify(pagesEditor.catalogCollapsed)
            pagesEditor.toggleCatalogCollapsed()
            verify(!pagesEditor.catalogCollapsed)

            pagesEditor.setCanvasMaximized(true)
            verify(pagesEditor.canvasMaximized)
            pagesEditor.setCanvasMaximized(false)
            verify(!pagesEditor.canvasMaximized)
        }

        function test_safe_library_click_preserves_occupied_keys_and_shows_toast() {
            scene.setKeyCalls = []
            // Keys 0 and 1 are already configured, first empty slot is index 2
            pagesEditor.selectKey(0, 0)
            pagesEditor.assignActionFromLibrary("music_next")
            compare(scene.setKeyCalls.length, 1)
            // Must NOT overwrite keys 0 or 1: placed on first empty key (index 2)
            compare(scene.setKeyCalls[0].idx, 2)
            compare(scene.setKeyCalls[0].actionType, "music_next")
            compare(pagesEditor.selectedKeyIndex, 2)
            verify(pagesEditor.deckToastVisible)
            verify(findChild(pagesEditor, "sdOverlayToast") !== null)

            // When all keys are occupied, nothing is overwritten and page-full toast is shown
            const origCfg = pagesEditor.deviceCfg
            const fullKeys = {}
            for (let i = 0; i < 15; ++i) fullKeys[String(i)] = { actionType: "sd_home", label: "K" + i, params: {} }
            pagesEditor.deviceCfg = {
                serial: "virtual-1", model: "mk2", label: "MK.2 Virtuel", virtual: true, enabled: true, brightness: 80,
                activePageId: "page-1",
                pages: [{ id: "page-1", name: "Page 1", keys: fullKeys }]
            }
            pagesEditor.configRevision += 1
            scene.setKeyCalls = []
            pagesEditor.deckToastVisible = false
            pagesEditor.selectKey(0, 0)
            pagesEditor.assignActionFromLibrary("music_prev")
            compare(scene.setKeyCalls.length, 0)
            verify(pagesEditor.deckToastVisible)
            pagesEditor.deviceCfg = origCfg
            pagesEditor.configRevision += 1
        }

        function test_simplified_inspector_hides_action_combo_and_shows_params_only_when_needed() {
            // No legacy action selector combo in inspector
            compare(findChild(pagesEditor, "sdActionCombo"), null)
            verify(findChild(pagesEditor, "sdInspectorActionCard") !== null)
            const paramsFold = findChild(pagesEditor, "sdActionParamsFold")
            verify(paramsFold !== null)

            // Key 0 is obs_scene (has params) -> params fold visible
            pagesEditor.selectKey(0, 0)
            compare(pagesEditor.selectedCommonActionType, "obs_scene")
            verify(pagesEditor.selectedActionHasParams)
            verify(paramsFold.visible)

            // Key 2 is empty (none) -> params fold hidden
            pagesEditor.selectKey(2, 0)
            compare(pagesEditor.selectedCommonActionType, "none")
            verify(!pagesEditor.selectedActionHasParams)
            verify(!paramsFold.visible)

            // Mixed multi-selection (key 0 obs_scene + key 1 audio_mute) -> params fold hidden
            pagesEditor.selectKey(0, 0)
            pagesEditor.selectKey(1, Qt.ControlModifier)
            compare(pagesEditor.selectedCommonActionType, "__mixed__")
            verify(!pagesEditor.selectedActionHasParams)
            verify(!paramsFold.visible)
        }

        function test_visual_device_bar_artwork_selection_and_collapse() {
            compare(deviceBar.artworkFileFor(deviceBar.devices[0]), "deck-screen.svg")
            compare(deviceBar.artworkFileFor(deviceBar.devices[1]), "streamdeck-xl.jpg")
            compare(deviceBar.artworkFileFor(deviceBar.devices[2]), "streamdeck-plus.jpg")
            compare(deviceBar.artworkFileFor({ artworkPath: "/tmp/custom-plus.png" }), "/tmp/custom-plus.png")

            // True aspect-ratio calculation for Deck screens (ultrawide vs 16:9 vs vertical)
            const ultra = deviceBar.fittedScreenSize({ pixelWidth: 2560, pixelHeight: 720 }, 68, 42)
            const fhd = deviceBar.fittedScreenSize({ pixelWidth: 1920, pixelHeight: 1080 }, 68, 42)
            const vert = deviceBar.fittedScreenSize({ pixelWidth: 1080, pixelHeight: 1920 }, 68, 42)
            verify(ultra.width > fhd.height && ultra.height < fhd.height)
            verify(vert.height > vert.width)
            compare(deviceBar.subtitleFor(deviceBar.devices[0]), "2560×720")

            // Custom artwork override takes precedence over default fallback
            deviceBar.customArtworks = { "sd:XL-1": "/tmp/user-xl.png" }
            compare(deviceBar.artworkFileFor(deviceBar.devices[1]), "/tmp/user-xl.png")
            deviceBar.customArtworks = ({})

            scene.selectedDeviceNames = []
            const plusCard = findChild(deviceBar, "deviceBarCard_sd:PLUS-1")
            verify(plusCard !== null)
            mouseClick(plusCard)
            compare(scene.selectedDeviceNames.length, 1)
            compare(scene.selectedDeviceNames[0], "sd:PLUS-1")
            compare(deviceBar.activeDeviceName, "sd:PLUS-1")

            const collapseBtn = findChild(deviceBar, "deviceBarCollapseBtn")
            verify(collapseBtn !== null)
            verify(!deviceBar.collapsed)
            mouseClick(collapseBtn)
            verify(deviceBar.collapsed)
            mouseClick(collapseBtn)
            verify(!deviceBar.collapsed)
        }

        function test_streamdeck_delete_respects_confirmation_handler() {
            const pendingDeletes = []
            pagesEditor.confirmDeleteHandler = function(target, onConfirm) {
                pendingDeletes.push({ target: target, confirm: onConfirm })
            }
            scene.clearKeyCalls = []
            pagesEditor.selectKey(0, 0)
            pagesEditor.deleteSelectedKey()
            // Must NOT delete immediately before user confirms
            compare(scene.clearKeyCalls.length, 0)
            compare(pendingDeletes.length, 1)
            compare(pendingDeletes[0].target.kind, "widget")
            // Confirming invokes the actual clear
            pendingDeletes[0].confirm()
            compare(scene.clearKeyCalls.length, 1)
            compare(scene.clearKeyCalls[0].idx, 0)

            pagesEditor.confirmDeleteHandler = null
        }

        function test_device_bar_drag_reorder_animation_and_signal() {
            const reorders = []
            const handler = function(fromIdx, toIdx) { reorders.push({ from: fromIdx, to: toIdx }) }
            deviceBar.reorderDeviceRequested.connect(handler)

            const deckCard = findChild(deviceBar, "deviceBarCard_HDMI-A-1")
            const ghost = findChild(deviceBar, "deviceBarDragGhost")
            const dropSlot = findChild(deviceBar, "deviceBarDropSlot")
            verify(deckCard !== null)
            verify(ghost !== null)
            verify(dropSlot !== null)
            verify(!ghost.visible)

            // Drag first card across two slots to the right (index 0 -> 2)
            mousePress(deckCard, 60, 30, Qt.LeftButton)
            mouseMove(deckCard, 80, 30)
            verify(ghost.visible)
            mouseMove(deckCard, 720, 30)
            verify(dropSlot.visible)
            mouseRelease(deckCard, 720, 30, Qt.LeftButton)

            tryCompare(reorders, "length", 1, 500)
            compare(reorders[0].from, 0)
            compare(reorders[0].to, 2)
            verify(!ghost.visible)

            deviceBar.reorderDeviceRequested.disconnect(handler)
        }

        function test_streamdeck_pad_props_label_and_ready_reload() {
            const comp = Qt.createComponent("../../studio/StudioStreamDeckPadProperties.qml")
            compare(comp.status, Component.Ready)
            const mockWin = Qt.createQmlObject(`
                import QtQuick
                QtObject {
                    property real uiScale: 1
                    property var selected: ({ wid: "w-pad-1", kind: "streamdeck_pad" })
                    property var store: QtObject {
                        property bool ready: false
                        property int revision: 1
                        property int canvasCols: 64
                        property int canvasRows: 18
                        function pluginSetting(wid, contract, key) {
                            if (!ready || wid !== "w-pad-1") return undefined
                            if (key === "deviceSerial") return "virt-stream"
                            if (key === "frameless") return true
                            if (key === "showHeader") return false
                            return undefined
                        }
                        function setPluginSetting() { return true }
                    }
                    property var service: QtObject {
                        property var streamDeckRuntime: QtObject {
                            property int configRevision: 1
                            property var config: ({
                                devices: {
                                    "virt-stream": {
                                        label: "Mon Pad Streaming",
                                        model: "custom",
                                        customCols: 10,
                                        customRows: 3,
                                        virtual: true,
                                        enabled: true,
                                        pages: [{ id: "p1", name: "Page 1", keys: {}, dials: {} }]
                                    }
                                }
                            })
                        }
                    }
                }
            `, scene)
            const props = comp.createObject(scene, { win: mockWin, width: 320 })
            verify(props !== null)

            // Before store.ready becomes true, defaults apply
            compare(props.prefs.deviceSerial, "")
            // Once store.ready flips to true (even without another edit), prefs & combo sync immediately
            mockWin.store.ready = true
            compare(props.prefs.deviceSerial, "virt-stream")
            compare(props.prefs.frameless, true)
            compare(props.prefs.showHeader, false)

            const combo = findChild(props, "streamDeckPadDeviceCombo")
            verify(combo !== null)
            compare(combo.currentIndex, 1)
            verify(String(props.deviceOptions[1].label).indexOf("Mon Pad Streaming") === 0)
            verify(String(props.deviceOptions[1].label).indexOf("10×3") > 0)

            props.destroy()
            mockWin.destroy()
        }
    }
}
