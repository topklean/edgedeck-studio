import QtQuick
import QtTest
import "../../plugins/streamdeck"

Item {
    id: scene
    width: 1200
    height: 760

    property var triggeredCalls: []
    property var addedVirtualModels: []
    property var keyUpdates: []

    StreamDeckView {
        id: view
        anchors.fill: parent
        studioContext: ({ tabId: "streamdeck", active: true, windowVisible: true, zoom: 1 })
        devices: [
            {
                serial: "virtual-1",
                model: "mk2",
                name: "Stream Deck MK.2 / Original",
                label: "MK.2 Virtuel",
                cols: 5,
                rows: 3,
                keys: 15,
                keySize: 72,
                connected: false,
                supported: true,
                virtual: true,
                brightness: 80
            }
        ]
        config: ({
            schemaVersion: 1,
            devices: {
                "virtual-1": {
                    serial: "virtual-1",
                    model: "mk2",
                    label: "MK.2 Virtuel",
                    virtual: true,
                    brightness: 80,
                    activePageId: "page-1",
                    pages: [
                        {
                            id: "page-1",
                            name: "Live",
                            keys: {
                                "0": {
                                    actionType: "obs_scene",
                                    label: "Main",
                                    iconPath: "",
                                    bgColor: "",
                                    activeColor: "",
                                    params: { sceneName: "Main" }
                                },
                                "1": {
                                    actionType: "audio_mute",
                                    label: "Mic",
                                    iconPath: "",
                                    bgColor: "",
                                    activeColor: "",
                                    params: { nodeKey: "in:mic-1", nodeLabel: "Mic" }
                                }
                            }
                        }
                    ]
                }
            }
        })
        workerStatus: ({ available: false, missing: ["python-elgato-streamdeck"], udevWarning: false, error: "" })
        liveStateProvider: function(_serial) {
            return {
                obs: { obs_connected: true, current_scene: "Main" },
                audioMutedByKey: { "in:mic-1": true },
                musicPlaying: false,
                deckCurrentPage: "page-1",
                sdCurrentPageId: "page-1"
            }
        }
        addVirtualReal: function(modelId, _label) {
            scene.addedVirtualModels.push(modelId)
            return "virtual-2"
        }
        setKeyReal: function(serial, pageId, idx, patch) {
            scene.keyUpdates.push({ serial: serial, pageId: pageId, idx: idx, actionType: patch.actionType })
        }
        triggerKeyReal: function(serial, idx) {
            scene.triggeredCalls.push({ serial: serial, idx: idx })
            return true
        }
    }

    TestCase {
        name: "StreamDeckView"
        when: windowShown

        function test_renders_virtual_grid_and_selects_keys() {
            verify(view.activeDevice !== null)
            compare(view.effectiveSerial, "virtual-1")
            compare(view.activeDevice.keys, 15)

            const tile0 = findChild(view, "sdKeyTile_0")
            const tile1 = findChild(view, "sdKeyTile_1")
            verify(tile0 !== null)
            verify(tile1 !== null)
            compare(tile0.vis.badge, "PGM")
            compare(tile1.vis.badge, "MUTE")

            mouseClick(tile1)
            compare(view.selectedKeyIndex, 1)
        }

        function test_triggers_action_from_test_button() {
            scene.triggeredCalls = []
            view.selectedKeyIndex = 0
            const testBtn = findChild(view, "sdTestKeyBtn")
            verify(testBtn !== null)
            verify(testBtn.enabled)
            mouseClick(testBtn)
            compare(scene.triggeredCalls.length, 1)
            compare(scene.triggeredCalls[0].serial, "virtual-1")
            compare(scene.triggeredCalls[0].idx, 0)
        }

        function test_adds_virtual_device() {
            scene.addedVirtualModels = []
            const addBtn = findChild(view, "sdAddVirtualBtn")
            verify(addBtn !== null)
            mouseClick(addBtn)
            compare(scene.addedVirtualModels.length, 1)
            compare(scene.addedVirtualModels[0], "mk2")
        }
    }
}
