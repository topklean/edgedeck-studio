import QtQuick
import Quickshell
import qs.plugins.devices.runtime as DevicePlugin
import qs.modules.streamdeck.runtime as StreamDeckPlugin
import qs.modules.camera.runtime as CameraPlugin

// Use the same named module as the shell, regardless of the Loader URL.
DevicesView {
    id: nativePage
    readonly property var deviceRuntime: DevicePlugin.DeviceRuntime.instance
    readonly property bool runtimeReady: !!deviceRuntime
        && typeof deviceRuntime.scan === "function" && typeof deviceRuntime.apply === "function"
        && typeof deviceRuntime.decide === "function" && typeof deviceRuntime.cancel === "function"
    screens: runtimeReady ? deviceRuntime.screens : []
    probeResult: runtimeReady ? deviceRuntime.result : null
    probeState: runtimeReady ? deviceRuntime.scanState : "unavailable"
    probeBusy: runtimeReady && (deviceRuntime.scanBusy || deviceRuntime.writing)
    writeState: runtimeReady ? deviceRuntime.writeState : "idle"
    realAvailable: runtimeReady && deviceRuntime.available
    scanAvailable: realAvailable
    applyReal: (kind, value, code) => realAvailable && deviceRuntime.apply(kind, value, code)
    decideReal: keep => runtimeReady && deviceRuntime.decide(keep)
    onScanRevisionChanged: if (enabled && scanAvailable) deviceRuntime.scan()
    onEnabledChanged: if (!enabled && runtimeReady) deviceRuntime.cancel()
    onWriteStateChanged: if (!enabled && runtimeReady && writeState === "confirm") deviceRuntime.cancel()
    configuredOutput: studioContext && studioContext.activeDeckOutput ? studioContext.activeDeckOutput : (Quickshell.env("EDGE_OUTPUT") || "DP-3")
    activeDeckOutput: configuredOutput
    configuredStudio: studioContext && studioContext.preferredStudioOutput ? studioContext.preferredStudioOutput : (Quickshell.env("EDGE_STUDIO_OUTPUT") || "DP-1")
    activeDisplays: studioContext && studioContext.activeDisplays ? studioContext.activeDisplays : ({})
    activeProfileName: studioContext && studioContext.activeProfileName ? studioContext.activeProfileName : ""
    setDisplayDeckEnabledReal: studioContext && typeof studioContext.setDisplayDeckEnabled === "function" ? studioContext.setDisplayDeckEnabled : null
    setDisplayFullscreenReal: studioContext && typeof studioContext.setDisplayFullscreen === "function" ? studioContext.setDisplayFullscreen : null
    setDisplayGridReal: studioContext && typeof studioContext.setDisplayGrid === "function" ? studioContext.setDisplayGrid : null
    setDisplayZoomReal: studioContext && typeof studioContext.setDisplayZoom === "function" ? studioContext.setDisplayZoom : null
    setDisplayLabelReal: studioContext && typeof studioContext.setDisplayLabel === "function" ? studioContext.setDisplayLabel : null

    readonly property var sdRuntime: StreamDeckPlugin.StreamDeckRuntime.instance
    readonly property bool sdReady: !!sdRuntime && typeof sdRuntime.allDevices === "function"
    streamDeckDevices: sdReady ? (sdRuntime.configRevision, sdRuntime.physicalDevices, sdRuntime.allDevices()) : []
    streamDeckWorkerStatus: sdReady ? sdRuntime.workerStatus : ({ available: false, missing: [], udevWarning: false, error: "" })
    sdRescanReal: sdReady ? (() => sdRuntime.rescan()) : null
    sdAddVirtualReal: sdReady ? ((modelId, label, cols, rows) => sdRuntime.addVirtualDevice(modelId, label, cols, rows)) : null
    sdRemoveVirtualReal: sdReady ? (serial => sdRuntime.removeVirtualDevice(serial)) : null
    sdRemoveOfflineReal: sdReady ? (serial => sdRuntime.removeOfflineDevice(serial)) : null
    sdSetLabelReal: sdReady ? ((serial, label) => sdRuntime.setDeviceLabel(serial, label)) : null
    sdSetBrightnessReal: sdReady ? ((serial, b) => sdRuntime.setDeviceBrightness(serial, b)) : null
    sdSetEnabledReal: sdReady ? ((serial, en) => sdRuntime.setDeviceEnabled(serial, en)) : null
    sdSetGridReal: sdReady ? ((serial, cols, rows) => sdRuntime.setDeviceGrid(serial, cols, rows)) : null
    sdOpenEditorReal: studioContext && typeof studioContext.openStreamDeckEditor === "function" ? studioContext.openStreamDeckEditor : null
    confirmDeleteHandler: studioContext && typeof studioContext.confirmDelete === "function" ? studioContext.confirmDelete : null

    readonly property var camService: CameraPlugin.CameraService.instance
    readonly property bool camReady: !!camService && typeof camService.allCameras === "function"
    camerasList: camReady ? (camService.configRevision, camService.liveRevision, camService.allCameras()) : []
    cameraWorkerStatus: camReady ? camService.workerStatus : ({ available: false, ready: false, error: "" })
    cameraLastError: camReady ? camService.lastError : ""
    cameraObsSources: sdReady && typeof sdRuntime.obsInputs === "function" ? sdRuntime.obsInputs() : []
    cameraPreviewCameraId: camReady ? camService.previewCameraId : ""
    cameraPreviewOwnerId: camReady ? camService.previewOwnerId : ""
    cameraPreviewMode: camReady ? camService.previewMode : "none"
    cameraPreviewRemainingSec: camReady ? camService.previewRemainingSec : 0
    cameraObsPreviewImageData: camReady ? (camService.obsPreviewRevision, camService.obsPreviewImageData) : ""
    cameraObsConnected: !!(camReady && camService.host && camService.host.obs && camService.host.obs.obs_connected === true)
    camRescanReal: camReady ? (() => camService.rescan()) : null
    camAcquirePreviewReal: camReady ? ((cid, owner, mode) => camService.acquirePreview(cid, owner, mode)) : null
    camReleasePreviewReal: camReady ? (cid => camService.releasePreview(cid)) : null
    camSetPowerReal: camReady ? ((cid, powerOn) => camService.setCameraPower(cid, powerOn)) : null
    camSetEnabledReal: camReady ? ((cid, en) => camService.setCameraEnabled(cid, en)) : null
    camQuickDiagnosticReal: camReady ? (cid => camService.runQuickDiagnostic(cid)) : null
    camRenameReal: camReady ? ((cid, lbl) => camService.setCameraLabel(cid, lbl)) : null
    camSetObsSourceReal: camReady ? ((cid, src) => camService.setObsSource(cid, src)) : null
    camSetAutoReleaseReal: camReady ? ((cid, sec) => camService.setAutoReleaseSec(cid, sec)) : null
    camSetPtzTapStepReal: camReady ? ((cid, pct) => camService.setPtzTapStepPct(cid, pct)) : null
    camSetPtzHoldStepReal: camReady ? ((cid, pct) => camService.setPtzHoldStepPct(cid, pct)) : null
    camToggleTrackingReal: camReady ? (cid => camService.toggleTracking(cid)) : null
    camSetFramingReal: camReady ? ((cid, fr) => camService.setFraming(cid, fr)) : null
    camSetTrackingSpeedReal: camReady ? ((cid, spd) => camService.setTrackingSpeed(cid, spd)) : null
    camSetModeReal: camReady ? ((cid, m) => camService.setMode(cid, m)) : null
    camTogglePrivacyReal: camReady ? (cid => camService.togglePrivacy(cid)) : null
    camToggleGesturesReal: camReady ? (cid => camService.toggleGestures(cid)) : null
    camSetGestureMaskReal: camReady ? ((cid, mask) => camService.setGestureMask(cid, mask)) : null
    camCenterPtzReal: camReady ? (cid => camService.centerPtz(cid)) : null
    camStepPtzReal: camReady ? ((cid, axis, delta) => camService.stepPtz(cid, axis, delta)) : null
    camSetControlReal: camReady ? ((cid, ctrl, val) => camService.setControl(cid, ctrl, val)) : null
    camResetImageControlsReal: camReady ? (cid => camService.resetImageControls(cid)) : null
    camSavePresetReal: camReady ? ((cid, name) => camService.saveCurrentAsPreset(cid, name)) : null
    camRecallPresetReal: camReady ? ((cid, pid) => camService.recallPreset(cid, pid)) : null
    camRenamePresetReal: camReady ? ((cid, pid, name) => camService.updatePresetName(cid, pid, name)) : null
    camOverwritePresetReal: camReady ? ((cid, pid) => camService.overwritePresetWithCurrent(cid, pid)) : null
    camDeletePresetReal: camReady ? ((cid, pid) => camService.deletePreset(cid, pid)) : null
    camRemoveOfflineReal: camReady ? (cid => camService.removeOfflineCamera(cid)) : null
}
