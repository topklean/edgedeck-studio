pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../Camera.js" as Cam

// M05 singleton service for Insta360 Link / Link 2 / Link 2C cameras.
// Owns the persistent M06 Python worker, per-profile cameras.json config,
// single-consumer preview lock + auto-release timer, and M07 action dispatch.
QtObject {
    id: service
    readonly property var instance: service

    property var host: null
    property bool started: false
    property var config: Cam.defaultConfig()
    property var physicalCameras: []
    property int configRevision: 0
    property int liveRevision: 0
    property var workerStatus: ({ available: false, ready: false, error: "" })
    property string lastError: ""

    // Single-consumer preview lock (used by Lot 2 widget & camera.release_preview)
    property string previewCameraId: ""
    property string previewOwnerId: ""
    property string previewMode: "none" // "none" | "direct" | "obs"
    property int previewRemainingSec: 0
    property string obsPreviewImageData: ""
    property int obsPreviewRevision: 0

    property bool _configDirty: false
    property bool _configSaving: false
    property bool _pendingReload: false

    readonly property bool useCoreCameraHal: !!(host && host.coreDaemon && host.coreDaemon.ready && Quickshell.env("EDGE_LEGACY_CAMERA") !== "1")

    function startup(shellHost) {
        host = shellHost || host
        if (started) return
        started = true
        loadConfig()
        if (Quickshell.env("EDGE_LEGACY_CAMERA") === "1" || !(host && host.coreDaemon)) {
            startWorker()
        } else if (host.coreDaemon.ready) {
            _probeCamerasViaCore()
        }
    }

    function _probeCamerasViaCore() {
        if (!host || !host.coreDaemon || !host.coreDaemon.ready) return
        host.coreDaemon.rpcCall("hal.camera.list", {}, function(resp) {
            if (!resp || !resp.ok || !resp.result) {
                startWorker()
                return
            }
            const raw = Array.isArray(resp.result.cameras) ? resp.result.cameras : []
            if (Cam.hasInsta360InCoreList(raw)) {
                startWorker()
                return
            }
            // No Insta360 XU camera connected: stay zero-Python with Tenor V4L2 HAL.
            if (worker.running) {
                _sendWorker({ type: "quit" })
                worker.running = false
            }
            service.workerStatus = { available: true, ready: true, error: "", engine: "tenor-hal" }
            service.physicalCameras = []
            service.liveRevision += 1
        })
    }

    function shutdown() {
        autoReleaseTimer.stop()
        obsMirrorTimer.stop()
        busyPollTimer.stop()
        saveDebounce.stop()
        releasePreview()
        flushConfig()
        if (worker.running) {
            _sendWorker({ type: "quit" })
            worker.running = false
        }
        started = false
    }

    function reloadForProfile() {
        releasePreview()
        if (_configSaving) {
            _pendingReload = true
            return
        }
        loadConfig()
    }

    function flushConfig() {
        saveDebounce.stop()
        if (_configDirty) _saveConfigNow()
    }

    function allCameras() {
        void configRevision
        void liveRevision
        void physicalCameras
        void previewCameraId
        return Cam.mergeDevicesAndConfig(physicalCameras, config, previewCameraId)
    }

    function activeCameras() {
        return allCameras().filter(c => c && c.enabled !== false)
    }

    function cameraById(cameraId, includeDisabled) {
        const list = includeDisabled ? allCameras() : activeCameras()
        if (cameraId) {
            for (let i = 0; i < list.length; ++i)
                if (list[i].id === cameraId) return list[i]
            return null
        }
        for (let j = 0; j < list.length; ++j)
            if (list[j].online) return list[j]
        return list.length > 0 ? list[0] : null
    }

    function defaultCameraId() {
        const c = cameraById("")
        return c ? c.id : ""
    }

    function presetsForCamera(cameraId) {
        const c = cameraById(cameraId)
        return c && Array.isArray(c.presets) ? c.presets : []
    }

    function allPresetsList(cameraId) {
        if (cameraId) return presetsForCamera(cameraId)
        const list = allCameras()
        const out = []
        for (let i = 0; i < list.length; ++i) {
            const cam = list[i]
            const ps = Array.isArray(cam.presets) ? cam.presets : []
            for (let j = 0; j < ps.length; ++j) {
                out.push({
                    id: ps[j].id,
                    name: ps[j].name,
                    cameraId: cam.id,
                    cameraLabel: cam.label
                })
            }
        }
        return out
    }

    // -----------------------------------------------------------------------
    // Per-profile config mutations (profiles/<id>/cameras.json)
    // -----------------------------------------------------------------------
    function _ensureConfigEntry(cameraId) {
        const cid = String(cameraId || "").trim()
        if (!cid) return null
        const next = Object.assign({}, config || Cam.defaultConfig())
        const cams = Object.assign({}, next.cameras || {})
        let phys = null
        for (let i = 0; i < physicalCameras.length; ++i) {
            if (physicalCameras[i] && physicalCameras[i].id === cid) { phys = physicalCameras[i]; break }
        }
        cams[cid] = Cam.normalizeCameraConfig(cid, cams[cid], phys ? phys.model : "insta360_generic", "")
        next.cameras = cams
        config = next
        return cams[cid]
    }

    function _markConfigDirty() {
        configRevision += 1
        _configDirty = true
        saveDebounce.restart()
    }

    function setCameraLabel(cameraId, label) {
        const entry = _ensureConfigEntry(cameraId)
        if (!entry) return false
        entry.label = String(label || "").trim().slice(0, 64)
        _markConfigDirty()
        return true
    }

    function setCameraEnabled(cameraId, enabled) {
        const cid = String(cameraId || "").trim()
        if (!cid) return false
        const entry = _ensureConfigEntry(cid)
        if (!entry) return false
        const nextEnabled = !!enabled
        entry.enabled = nextEnabled
        if (!nextEnabled) {
            if (previewCameraId === cid) releasePreview(cid)
            // Put camera into hardware sleep (Privacy ON) ONLY if no other app is using it
            const cam = cameraById(cid, true)
            const isBusy = !!(cam && cam.state && cam.state.busy)
            const hasXu = !!(cam && cam.capabilities && cam.capabilities.xuAvailable)
            const alreadyAsleep = !!(cam && cam.state && cam.state.privacy)
            if (cam && cam.online && hasXu && !isBusy && !alreadyAsleep) {
                setPrivacy(cid, true)
            }
        } else if (!worker.running) {
            rescan()
        }
        _markConfigDirty()
        liveRevision += 1
        if (host && host.streamDeckRuntime && typeof host.streamDeckRuntime.scheduleSyncKeys === "function")
            host.streamDeckRuntime.scheduleSyncKeys()
        return true
    }

    function setObsSource(cameraId, sourceName) {
        const entry = _ensureConfigEntry(cameraId)
        if (!entry) return false
        entry.obsSource = String(sourceName || "").trim().slice(0, 128)
        _markConfigDirty()
        return true
    }

    function setAutoReleaseSec(cameraId, seconds) {
        const entry = _ensureConfigEntry(cameraId)
        if (!entry) return false
        entry.autoReleaseSec = Cam.clampAutoRelease(seconds)
        _markConfigDirty()
        return true
    }

    function setPtzTapStepPct(cameraId, pct) {
        const entry = _ensureConfigEntry(cameraId)
        if (!entry) return false
        entry.ptzTapStepPct = Cam.clampStepPct(pct, 0.25, 5.0, Cam.DEFAULT_PTZ_TAP_STEP_PCT)
        _markConfigDirty()
        return true
    }

    function setPtzHoldStepPct(cameraId, pct) {
        const entry = _ensureConfigEntry(cameraId)
        if (!entry) return false
        entry.ptzHoldStepPct = Cam.clampStepPct(pct, 0.25, 3.0, Cam.DEFAULT_PTZ_HOLD_STEP_PCT)
        _markConfigDirty()
        return true
    }

    function saveCurrentAsPreset(cameraId, presetName) {
        const cam = cameraById(cameraId)
        if (!cam) return ""
        const entry = _ensureConfigEntry(cam.id)
        if (!entry) return ""
        const pid = Cam.uniquePresetId(entry.presets)
        const cleanName = String(presetName || "").trim().slice(0, 48) || ("Preset " + (entry.presets.length + 1))
        const st = cam.state || {}
        const nextPresets = entry.presets.slice()
        nextPresets.push({
            id: pid,
            name: cleanName,
            pan: Math.round(Number(st.pan) || 0),
            tilt: Math.round(Number(st.tilt) || 0),
            zoom: Math.round(Number(st.zoom) || 100),
            tracking: !!st.tracking,
            mode: String(st.mode || "normal")
        })
        entry.presets = nextPresets
        _markConfigDirty()
        return pid
    }

    function updatePresetName(cameraId, presetId, newName) {
        const entry = _ensureConfigEntry(cameraId)
        if (!entry || !presetId) return false
        const clean = String(newName || "").trim().slice(0, 48)
        if (!clean) return false
        const next = entry.presets.map(p => p.id === presetId ? Object.assign({}, p, { name: clean }) : p)
        entry.presets = next
        _markConfigDirty()
        return true
    }

    function overwritePresetWithCurrent(cameraId, presetId) {
        const cam = cameraById(cameraId)
        if (!cam || !presetId) return false
        const entry = _ensureConfigEntry(cam.id)
        if (!entry) return false
        const st = cam.state || {}
        entry.presets = entry.presets.map(p => p.id === presetId ? Object.assign({}, p, {
            pan: Math.round(Number(st.pan) || 0),
            tilt: Math.round(Number(st.tilt) || 0),
            zoom: Math.round(Number(st.zoom) || 100),
            tracking: !!st.tracking,
            mode: String(st.mode || "normal")
        }) : p)
        _markConfigDirty()
        return true
    }

    function deletePreset(cameraId, presetId) {
        const entry = _ensureConfigEntry(cameraId)
        if (!entry || !presetId) return false
        entry.presets = entry.presets.filter(p => p.id !== presetId)
        _markConfigDirty()
        return true
    }

    function removeOfflineCamera(cameraId) {
        const cid = String(cameraId || "").trim()
        if (!cid || !config || !config.cameras || !config.cameras[cid]) return false
        const next = Object.assign({}, config)
        const cams = Object.assign({}, next.cameras)
        delete cams[cid]
        next.cameras = cams
        config = next
        _markConfigDirty()
        return true
    }

    // -----------------------------------------------------------------------
    // Hardware commands (M06 worker dispatch)
    // -----------------------------------------------------------------------
    function rescan() {
        if (useCoreCameraHal && !worker.running) {
            _probeCamerasViaCore()
            return true
        }
        if (!worker.running) {
            startWorker()
            return true
        }
        return _sendWorker({ type: "rescan" })
    }

    function setPtz(cameraId, pan, tilt, zoom, immediate) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        const msg = { type: "set_ptz", cameraId: cid, immediate: !!immediate }
        if (pan !== undefined && pan !== null) msg.pan = Math.round(Number(pan))
        if (tilt !== undefined && tilt !== null) msg.tilt = Math.round(Number(tilt))
        if (zoom !== undefined && zoom !== null) msg.zoom = Math.round(Number(zoom))
        return _sendWorker(msg)
    }

    function stepPtz(cameraId, axis, delta, step, fine) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        if (axis === "center") return centerPtz(cid)
        const msg = { type: "step_ptz", cameraId: cid, axis: String(axis || ""), delta: Number(delta) || 0, fine: !!fine }
        if (step !== undefined && Number(step) > 0) {
            msg.step = Math.round(Number(step))
        } else if (axis === "pan" || axis === "tilt") {
            const cam = cameraById(cid)
            if (cam) {
                msg.stepPct = fine ? (cam.ptzHoldStepPct || Cam.DEFAULT_PTZ_HOLD_STEP_PCT) : (cam.ptzTapStepPct || Cam.DEFAULT_PTZ_TAP_STEP_PCT)
            }
        }
        return _sendWorker(msg)
    }

    function centerPtz(cameraId) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "center", cameraId: cid })
    }

    function setTracking(cameraId, enabled) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "set_tracking", cameraId: cid, enabled: !!enabled })
    }

    function toggleTracking(cameraId) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "toggle_tracking", cameraId: cid })
    }

    function setFraming(cameraId, framing) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "set_framing", cameraId: cid, framing: String(framing || "half_body") })
    }

    function setTrackingSpeed(cameraId, speed) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "set_tracking_speed", cameraId: cid, speed: String(speed || "normal") })
    }

    function cycleTrackingSpeed(cameraId) {
        const cam = cameraById(cameraId)
        if (!cam || !cam.online) return false
        const order = ["slow", "normal", "fast"]
        const cur = cam.state && cam.state.trackingSpeed ? String(cam.state.trackingSpeed) : "normal"
        const idx = order.indexOf(cur)
        return setTrackingSpeed(cam.id, order[(idx >= 0 ? idx + 1 : 1) % order.length])
    }

    function cycleFraming(cameraId) {
        const cam = cameraById(cameraId)
        if (!cam || !cam.online) return false
        const order = ["head", "half_body", "full_body"]
        const cur = cam.state && cam.state.framing ? String(cam.state.framing) : "half_body"
        const idx = order.indexOf(cur)
        return setFraming(cam.id, order[(idx >= 0 ? idx + 1 : 1) % order.length])
    }

    function setMode(cameraId, mode) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "set_mode", cameraId: cid, mode: String(mode || "normal") })
    }

    function cycleMode(cameraId) {
        const cam = cameraById(cameraId)
        if (!cam || !cam.online) return false
        const caps = cam.capabilities || {}
        const modes = ["normal"]
        if (caps.deskView !== false) modes.push("deskview")
        if (caps.whiteboard !== false) modes.push("whiteboard")
        if (caps.overhead === true) modes.push("overhead")
        const curRaw = cam.state && cam.state.mode ? String(cam.state.mode) : "normal"
        const cur = curRaw === "tracking" ? "normal" : curRaw
        const idx = modes.indexOf(cur)
        const next = modes[(idx >= 0 ? idx + 1 : 1) % modes.length]
        return setMode(cam.id, next)
    }

    function setPrivacy(cameraId, enabled) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "set_privacy", cameraId: cid, enabled: !!enabled })
    }

    function togglePrivacy(cameraId) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "toggle_privacy", cameraId: cid })
    }

    function setCameraPower(cameraId, powerOn) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        if (!powerOn && previewCameraId === cid) {
            releasePreview(cid)
        }
        return setPrivacy(cid, !powerOn)
    }

    function runQuickDiagnostic(cameraId) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        if (!worker.running) {
            return rescan()
        }
        _sendWorker({ type: "poll_state" })
        return _sendWorker({ type: "check_busy" })
    }

    function setGestureMask(cameraId, mask) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "set_gesture_mask", cameraId: cid, mask: Number(mask) & 0x0E })
    }

    function toggleGestures(cameraId) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "toggle_gestures", cameraId: cid })
    }

    function setControl(cameraId, control, value) {
        const cid = cameraId || defaultCameraId()
        if (!cid || !control) return false
        return _sendWorker({ type: "set_control", cameraId: cid, control: String(control), value: value })
    }

    function resetImageControls(cameraId) {
        const cid = cameraId || defaultCameraId()
        if (!cid) return false
        return _sendWorker({ type: "reset_image_controls", cameraId: cid })
    }

    function recallPreset(cameraId, presetId) {
        const cam = cameraById(cameraId)
        if (!cam || !presetId) return false
        const ps = Array.isArray(cam.presets) ? cam.presets : []
        for (let i = 0; i < ps.length; ++i) {
            if (ps[i].id === presetId || ps[i].name === presetId) {
                return _sendWorker({ type: "recall_preset", cameraId: cam.id, preset: ps[i] })
            }
        }
        return false
    }

    // -----------------------------------------------------------------------
    // Single-consumer preview lock & auto-release (ready for Lot 2)
    // -----------------------------------------------------------------------
    function acquirePreview(cameraId, ownerId, mode) {
        const cam = cameraById(cameraId)
        if (!cam || !cam.online) return false
        const requested = String(mode || "auto")
        let resolvedMode = requested
        if (requested === "auto") {
            const obsOk = !!(host && host.obs && host.obs.obs_connected === true && cam.obsSource)
            resolvedMode = (cam.status === "busy" && obsOk) ? "obs" : "direct"
        }
        previewCameraId = cam.id
        previewOwnerId = String(ownerId || "default")
        previewMode = resolvedMode
        previewRemainingSec = cam.autoReleaseSec || Cam.DEFAULT_AUTO_RELEASE_SEC
        obsPreviewImageData = ""
        if (previewMode === "direct") {
            obsMirrorTimer.stop()
            autoReleaseTimer.restart()
        } else if (previewMode === "obs") {
            autoReleaseTimer.stop()
            obsMirrorTimer.restart()
            _requestObsMirrorFrame()
        } else {
            autoReleaseTimer.stop()
            obsMirrorTimer.stop()
        }
        liveRevision += 1
        return true
    }

    function _requestObsMirrorFrame() {
        if (previewMode !== "obs" || !previewCameraId || !host || typeof host.requestObsPreviewFrame !== "function") return
        const cam = cameraById(previewCameraId)
        if (!cam || !cam.obsSource) return
        host.requestObsPreviewFrame(cam.obsSource, 480)
    }

    function touchPreviewActivity() {
        if (!previewCameraId || previewMode !== "direct") return
        const cam = cameraById(previewCameraId)
        previewRemainingSec = cam ? (cam.autoReleaseSec || Cam.DEFAULT_AUTO_RELEASE_SEC) : Cam.DEFAULT_AUTO_RELEASE_SEC
    }

    function releasePreview(cameraId) {
        if (cameraId && previewCameraId && cameraId !== previewCameraId) return false
        if (!previewCameraId && previewMode === "none") return false
        autoReleaseTimer.stop()
        obsMirrorTimer.stop()
        previewCameraId = ""
        previewOwnerId = ""
        previewMode = "none"
        previewRemainingSec = 0
        obsPreviewImageData = ""
        liveRevision += 1
        if (worker.running) _sendWorker({ type: "check_busy" })
        return true
    }

    // -----------------------------------------------------------------------
    // M07 unified command entry point (Deck, Stream Deck, Stream Deck+)
    // -----------------------------------------------------------------------
    function saveOrUpdatePreset(cameraId, presetIdOrName) {
        const cam = cameraById(cameraId)
        if (!cam) return false
        const target = String(presetIdOrName || "").trim()
        if (target) {
            const ps = Array.isArray(cam.presets) ? cam.presets : []
            for (let i = 0; i < ps.length; ++i) {
                if (ps[i] && (ps[i].id === target || ps[i].name.toLowerCase() === target.toLowerCase())) {
                    return overwritePresetWithCurrent(cam.id, ps[i].id)
                }
            }
        }
        return !!saveCurrentAsPreset(cam.id, target)
    }

    function executeCommand(command, params) {
        const p = params && typeof params === "object" ? params : {}
        const cid = String(p.cameraId || "").trim()
        const target = cameraById(cid)
        if (!target) return false
        if (command === "camera.toggle_tracking") return toggleTracking(target.id)
        if (command === "camera.cycle_tracking_speed") return cycleTrackingSpeed(target.id)
        if (command === "camera.cycle_framing") return cycleFraming(target.id)
        if (command === "camera.toggle_privacy") return togglePrivacy(target.id)
        if (command === "camera.toggle_gestures") return toggleGestures(target.id)
        if (command === "camera.recall_preset") return recallPreset(target.id, String(p.presetId || ""))
        if (command === "camera.save_preset") return saveOrUpdatePreset(target.id, String(p.presetId || p.presetName || ""))
        if (command === "camera.ptz_step") {
            const spec = Cam.directionSpec(String(p.direction || "center"))
            if (!spec) return false
            if (spec.axis === "center") return centerPtz(target.id)
            return stepPtz(target.id, spec.axis, spec.delta, p.step)
        }
        if (command === "camera.set_mode") {
            const m = String(p.mode || "cycle").trim().toLowerCase()
            if (!m || m === "cycle") return cycleMode(target.id)
            return setMode(target.id, m)
        }
        if (command === "camera.release_preview") return releasePreview(target.id)
        if (command === "camera.step_axis") return stepPtz(target.id, String(p.axis || ""), Number(p.delta) || 0, p.step)
        if (command === "camera.center") return centerPtz(target.id)
        return false
    }

    // -----------------------------------------------------------------------
    // Worker & config I/O
    // -----------------------------------------------------------------------
    function startWorker() {
        if (worker.running) return
        worker.running = true
    }

    function _sendWorker(obj) {
        if (!worker.running) return false
        try {
            worker.write(JSON.stringify(obj) + "\n")
            return true
        } catch (_) {
            return false
        }
    }

    function _applyCameraUpdate(cam) {
        if (!cam || !cam.id) return
        const list = physicalCameras.slice()
        let replaced = false
        for (let i = 0; i < list.length; ++i) {
            if (list[i] && list[i].id === cam.id) {
                list[i] = cam
                replaced = true
                break
            }
        }
        if (!replaced) list.push(cam)
        physicalCameras = list
        liveRevision += 1
        if (host && host.streamDeckRuntime && typeof host.streamDeckRuntime.scheduleSyncKeys === "function")
            host.streamDeckRuntime.scheduleSyncKeys()
    }

    function loadConfig() {
        if (host && host.coreDaemon && host.coreDaemon.ready && typeof host.coreDaemon.rpcCall === "function") {
            host.coreDaemon.rpcCall("hal.camera.config.load", {}, function(resp) {
                if (resp && resp.ok && resp.result && resp.result.exists && resp.result.config) {
                    service.config = resp.result.config
                    service.configRevision += 1
                }
            })
            return
        }
        if (configLoader.running) return
        configLoader._buf = ""
        configLoader.running = true
    }

    function _saveConfigNow() {
        if (_configSaving) return
        _configSaving = true
        _configDirty = false
        if (host && host.coreDaemon && host.coreDaemon.ready && typeof host.coreDaemon.rpcCall === "function") {
            host.coreDaemon.rpcCall("hal.camera.config.save", { config: config || Cam.defaultConfig() }, function() {
                service._configSaving = false
                if (service._pendingReload) {
                    service._pendingReload = false
                    service.loadConfig()
                } else if (service._configDirty) {
                    service._saveConfigNow()
                }
            })
            return
        }
        configSaver.payload = JSON.stringify(config || Cam.defaultConfig()) + "\n"
        configSaver._buf = ""
        configSaver.running = false
        configSaver.running = true
    }

    property var _saveTimer: Timer {
        id: saveDebounce
        interval: 350
        repeat: false
        onTriggered: service._saveConfigNow()
    }

    property var _busyTimer: Timer {
        id: busyPollTimer
        interval: 1500
        repeat: true
        running: service.started && service.physicalCameras.length > 0 && service.activeCameras().length > 0
        onTriggered: service._sendWorker({ type: service.previewMode === "direct" ? "poll_state" : "check_busy" })
    }

    property var _autoRelTimer: Timer {
        id: autoReleaseTimer
        interval: 1000
        repeat: true
        onTriggered: {
            if (!service.previewCameraId || service.previewMode !== "direct") {
                stop()
                return
            }
            if (service.previewRemainingSec <= 1) {
                service.releasePreview()
            } else {
                service.previewRemainingSec -= 1
                service.liveRevision += 1
            }
        }
    }

    property var _obsMirrorTimer: Timer {
        id: obsMirrorTimer
        interval: 200
        repeat: true
        onTriggered: service._requestObsMirrorFrame()
    }

    property var _coreCameraConns: Connections {
        target: service.host && service.host.coreDaemon ? service.host.coreDaemon : null
        ignoreUnknownSignals: true
        function onDaemonReady() {
            if (!service.started || Quickshell.env("EDGE_LEGACY_CAMERA") === "1") return
            service.loadConfig()
            service._probeCamerasViaCore()
        }
    }

    property var _hostConns: Connections {
        target: service.host
        ignoreUnknownSignals: true
        function onOverviewOpenChanged() {
            if (service.host && service.host.overviewOpen && service.previewMode === "direct") {
                service.releasePreview()
            }
        }
        function onObsScreenshotRevisionChanged() {
            if (service.previewMode !== "obs" || !service.previewCameraId || !service.host) return
            const cam = service.cameraById(service.previewCameraId)
            if (!cam || !cam.obsSource) return
            if (service.host.obsScreenshotSource === cam.obsSource && service.host.obsScreenshotData) {
                service.obsPreviewImageData = service.host.obsScreenshotData
                service.obsPreviewRevision += 1
            }
        }
    }

    property var _workerProc: Process {
        id: worker
        command: ["python3", Quickshell.shellDir + "/modules/camera/camera_worker.py"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (!line || !line.trim()) return
                let msg = null
                try { msg = JSON.parse(line) } catch (_) { return }
                if (!msg || typeof msg !== "object") return
                if (msg.type === "worker_ready") {
                    service.workerStatus = { available: true, ready: true, error: "" }
                    service.physicalCameras = Array.isArray(msg.cameras) ? msg.cameras : []
                    service.liveRevision += 1
                    if (service.host && service.host.streamDeckRuntime && typeof service.host.streamDeckRuntime.scheduleSyncKeys === "function")
                        service.host.streamDeckRuntime.scheduleSyncKeys()
                } else if (msg.type === "cameras_state") {
                    service.physicalCameras = Array.isArray(msg.cameras) ? msg.cameras : []
                    service.liveRevision += 1
                    if (service.host && service.host.streamDeckRuntime && typeof service.host.streamDeckRuntime.scheduleSyncKeys === "function")
                        service.host.streamDeckRuntime.scheduleSyncKeys()
                } else if (msg.type === "camera_update") {
                    service._applyCameraUpdate(msg.camera)
                } else if (msg.type === "command_result" && msg.ok === false && msg.error) {
                    service.lastError = String(msg.error)
                } else if (msg.type === "error" && msg.error) {
                    service.lastError = String(msg.error)
                }
            }
        }
        onExited: (code, status) => {
            if (service.started) {
                service.workerStatus = { available: false, ready: false, error: "worker_exited:" + code }
            }
        }
    }

    property var _cfgLoader: Process {
        id: configLoader
        property string _buf: ""
        command: ["python3", Quickshell.shellDir + "/modules/camera/camera_config.py", "load"]
        stdout: SplitParser {
            onRead: line => {
                if (!line || !line.trim()) return
                configLoader._buf = line
                configLoader._consume(line)
            }
        }
        function _consume(raw) {
            if (!raw) return
            let msg = null
            try { msg = JSON.parse(raw) } catch (_) { return }
            if (msg && msg.type === "camera_config" && msg.ok && msg.config) {
                service.config = msg.config
                service.configRevision += 1
            }
        }
        onExited: () => {
            if (configLoader._buf) {
                const raw = configLoader._buf
                configLoader._buf = ""
                Qt.callLater(() => configLoader._consume(raw))
            }
        }
    }

    property var _cfgSaver: Process {
        id: configSaver
        property string payload: ""
        property string _buf: ""
        command: ["python3", Quickshell.shellDir + "/modules/camera/camera_config.py", "save"]
        stdinEnabled: true
        onStarted: {
            if (payload) write(payload)
        }
        stdout: SplitParser {
            onRead: line => {
                if (line && line.trim()) configSaver._buf = line
            }
        }
        onExited: () => {
            service._configSaving = false
            if (service._pendingReload) {
                service._pendingReload = false
                service.loadConfig()
            } else if (service._configDirty) {
                service._saveConfigNow()
            }
        }
    }
}
