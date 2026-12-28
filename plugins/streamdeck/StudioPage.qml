import QtQuick
import qs.plugins.streamdeck.runtime as StreamDeckPlugin

// Connects StreamDeckView to the unique shell-lifetime M05 StreamDeckRuntime singleton.
StreamDeckView {
    id: page
    readonly property var sdRuntime: StreamDeckPlugin.StreamDeckRuntime.instance
    readonly property bool runtimeReady: !!sdRuntime
        && typeof sdRuntime.allDevices === "function"
        && typeof sdRuntime.triggerKey === "function"

    devices: runtimeReady ? (sdRuntime.configRevision, sdRuntime.physicalDevices, sdRuntime.allDevices()) : []
    config: runtimeReady ? sdRuntime.config : ({ schemaVersion: 1, devices: {} })
    configRevision: runtimeReady ? sdRuntime.configRevision : 0
    liveRevision: runtimeReady ? sdRuntime.liveRevision : 0
    workerStatus: runtimeReady ? sdRuntime.workerStatus : ({ available: false, missing: [], udevWarning: false, error: "" })
    liveStateProvider: runtimeReady ? (serial => sdRuntime.liveStateSnapshot(serial)) : null

    obsScenesList: runtimeReady ? (sdRuntime.liveRevision, sdRuntime.obsScenes()) : []
    obsSceneSourcesProvider: runtimeReady ? (sceneName => sdRuntime.obsSceneSources(sceneName)) : null
    obsSourceFiltersProvider: runtimeReady ? (sourceName => sdRuntime.obsSourceFilters(sourceName)) : null
    obsMacrosList: runtimeReady ? (sdRuntime.liveRevision, sdRuntime.obsMacros()) : []
    audioNodesList: runtimeReady ? (sdRuntime.liveRevision, sdRuntime.audioNodesList()) : []
    deckPagesList: runtimeReady ? (sdRuntime.liveRevision, sdRuntime.deckPagesList()) : []

    rescanReal: runtimeReady ? (() => sdRuntime.rescan()) : null
    addVirtualReal: runtimeReady ? ((modelId, label) => sdRuntime.addVirtualDevice(modelId, label)) : null
    removeVirtualReal: runtimeReady ? (serial => sdRuntime.removeVirtualDevice(serial)) : null
    setDeviceLabelReal: runtimeReady ? ((serial, label) => sdRuntime.setDeviceLabel(serial, label)) : null
    setDeviceBrightnessReal: runtimeReady ? ((serial, b) => sdRuntime.setDeviceBrightness(serial, b)) : null
    setDevicePageReal: runtimeReady ? ((serial, pid) => sdRuntime.setDevicePage(serial, pid)) : null
    addPageReal: runtimeReady ? ((serial, name) => sdRuntime.addPage(serial, name)) : null
    removePageReal: runtimeReady ? ((serial, pid) => sdRuntime.removePage(serial, pid)) : null
    renamePageReal: runtimeReady ? ((serial, pid, name) => sdRuntime.renamePage(serial, pid, name)) : null
    setKeyReal: runtimeReady ? ((serial, pid, idx, patch) => sdRuntime.setKey(serial, pid, idx, patch)) : null
    clearKeyReal: runtimeReady ? ((serial, pid, idx) => sdRuntime.clearKey(serial, pid, idx)) : null
    triggerKeyReal: runtimeReady ? ((serial, idx) => sdRuntime.triggerKey(serial, idx)) : null
}
