.pragma library

var SCHEMA_VERSION = 1
var DEFAULT_AUTO_RELEASE_SEC = 60
var DEFAULT_PTZ_TAP_STEP_PCT = 0.75
var DEFAULT_PTZ_HOLD_STEP_PCT = 0.50

var MODES = [
    { id: "normal",     labelKey: "camera.mode.normal",     fallback: "Normal" },
    { id: "deskview",   labelKey: "camera.mode.deskview",   fallback: "DeskView" },
    { id: "whiteboard", labelKey: "camera.mode.whiteboard", fallback: "Whiteboard" },
    { id: "overhead",   labelKey: "camera.mode.overhead",   fallback: "Overhead" }
]

var FRAMINGS = [
    { id: "head",      labelKey: "camera.framing.head",     fallback: "Tête" },
    { id: "half_body", labelKey: "camera.framing.halfBody", fallback: "Buste" },
    { id: "full_body", labelKey: "camera.framing.fullBody", fallback: "Corps entier" }
]

var PTZ_DIRECTIONS = [
    { id: "left",     axis: "pan",  delta: -1, labelKey: "camera.ptz.left",     fallback: "Gauche (Pan −)" },
    { id: "right",    axis: "pan",  delta:  1, labelKey: "camera.ptz.right",    fallback: "Droite (Pan +)" },
    { id: "up",       axis: "tilt", delta:  1, labelKey: "camera.ptz.up",       fallback: "Haut (Tilt +)" },
    { id: "down",     axis: "tilt", delta: -1, labelKey: "camera.ptz.down",     fallback: "Bas (Tilt −)" },
    { id: "zoom_in",  axis: "zoom", delta:  1, labelKey: "camera.ptz.zoomIn",   fallback: "Zoom +" },
    { id: "zoom_out", axis: "zoom", delta: -1, labelKey: "camera.ptz.zoomOut",  fallback: "Zoom −" },
    { id: "center",   axis: "center", delta: 0, labelKey: "camera.ptz.center",  fallback: "Centrer" }
]

function defaultConfig() {
    return { version: SCHEMA_VERSION, cameras: {} }
}

function clampAutoRelease(sec) {
    const n = Math.round(Number(sec))
    if (!Number.isFinite(n)) return DEFAULT_AUTO_RELEASE_SEC
    return Math.max(10, Math.min(600, n))
}

function clampStepPct(val, lo, hi, fallback) {
    const n = Number(val)
    if (!Number.isFinite(n)) return fallback
    return Math.round(Math.max(lo, Math.min(hi, n)) * 100) / 100
}

function normalizeCameraConfig(id, raw, fallbackModel, fallbackLabel) {
    const src = raw && typeof raw === "object" ? raw : {}
    const presets = Array.isArray(src.presets) ? src.presets.map((p, idx) => ({
        id: String((p && p.id) || ("preset_" + (idx + 1))),
        name: String((p && p.name) || ("Preset " + (idx + 1))),
        pan: Number.isFinite(Number(p && p.pan)) ? Math.round(Number(p.pan)) : 0,
        tilt: Number.isFinite(Number(p && p.tilt)) ? Math.round(Number(p.tilt)) : 0,
        zoom: Number.isFinite(Number(p && p.zoom)) ? Math.round(Number(p.zoom)) : 100,
        tracking: !!(p && p.tracking),
        mode: String((p && p.mode) || "normal")
    })) : []
    return {
        id: String(id || src.id || ""),
        label: typeof src.label === "string" ? src.label : (fallbackLabel || ""),
        model: String(src.model || fallbackModel || "insta360_generic"),
        enabled: src.enabled !== false,
        obsSource: typeof src.obsSource === "string" ? src.obsSource : "",
        autoReleaseSec: clampAutoRelease(src.autoReleaseSec !== undefined ? src.autoReleaseSec : DEFAULT_AUTO_RELEASE_SEC),
        ptzTapStepPct: clampStepPct(src.ptzTapStepPct, 0.25, 5.0, DEFAULT_PTZ_TAP_STEP_PCT),
        ptzHoldStepPct: clampStepPct(src.ptzHoldStepPct, 0.25, 3.0, DEFAULT_PTZ_HOLD_STEP_PCT),
        presets: presets
    }
}

function mergeDevicesAndConfig(physicalList, cfg, previewCameraId) {
    const phys = Array.isArray(physicalList) ? physicalList : []
    const cfgCams = (cfg && cfg.cameras && typeof cfg.cameras === "object") ? cfg.cameras : {}
    const out = []
    const seen = {}

    for (let i = 0; i < phys.length; ++i) {
        const p = phys[i]
        if (!p || !p.id) continue
        seen[p.id] = true
        const c = normalizeCameraConfig(p.id, cfgCams[p.id], p.model, "")
        const st = p.state && typeof p.state === "object" ? p.state : {}
        const isEnabled = c.enabled !== false
        const status = !isEnabled
            ? "disabled"
            : ((previewCameraId && previewCameraId === p.id)
                ? "preview"
                : (st.busy ? "busy" : "free"))
        out.push({
            id: p.id,
            label: c.label || p.productName || p.modelName || "Insta360",
            customLabel: c.label,
            productName: p.productName || p.modelName || "Insta360",
            model: p.model || c.model,
            modelName: p.modelName || p.productName || "Insta360",
            devicePath: p.devicePath || "",
            vendorId: p.vendorId || "2e1a",
            productId: p.productId || "",
            serial: p.serial || "",
            busInfo: p.busInfo || "",
            online: true,
            enabled: isEnabled,
            status: status,
            obsSource: c.obsSource,
            autoReleaseSec: c.autoReleaseSec,
            ptzTapStepPct: c.ptzTapStepPct,
            ptzHoldStepPct: c.ptzHoldStepPct,
            presets: c.presets,
            controls: p.controls || {},
            xuUnits: Array.isArray(p.xuUnits) ? p.xuUnits : [],
            xuUnitId: Number(p.xuUnitId) || 0,
            capabilities: p.capabilities || {},
            state: {
                pan: Number(st.pan) || 0,
                tilt: Number(st.tilt) || 0,
                zoom: Number(st.zoom) || 100,
                focus_auto: st.focus_auto !== undefined ? !!st.focus_auto : true,
                focus: Number(st.focus) || 0,
                exposure_auto: st.exposure_auto !== undefined ? !!st.exposure_auto : true,
                exposure: Number(st.exposure) || 166,
                exposure_auto_priority: !!st.exposure_auto_priority,
                gain: Number(st.gain) || 0,
                sharpness: Number(st.sharpness) || 0,
                power_line_frequency: st.power_line_frequency !== undefined ? Number(st.power_line_frequency) : 1,
                backlight_compensation: Number(st.backlight_compensation) || 0,
                wb_auto: st.wb_auto !== undefined ? !!st.wb_auto : true,
                wb_temp: Number(st.wb_temp) || 4500,
                brightness: Number(st.brightness) || 0,
                contrast: Number(st.contrast) || 0,
                saturation: Number(st.saturation) || 0,
                tracking: !!st.tracking,
                framing: String(st.framing || "half_body"),
                trackingSpeed: String(st.trackingSpeed || "normal"),
                mode: String(st.mode || "normal"),
                privacy: !!st.privacy,
                gestureMask: st.gestureMask !== undefined ? (Number(st.gestureMask) & 0x0E) : 0x0E,
                gesturesEnabled: st.gesturesEnabled !== undefined ? !!st.gesturesEnabled : true,
                gestureTracking: st.gestureTracking !== undefined ? !!st.gestureTracking : true,
                gestureZoom: st.gestureZoom !== undefined ? !!st.gestureZoom : true,
                gestureWhiteboard: st.gestureWhiteboard !== undefined ? !!st.gestureWhiteboard : true,
                busy: !!st.busy
            }
        })
    }

    // Keep saved offline cameras so users can still inspect/edit presets or OBS link
    const keys = Object.keys(cfgCams)
    for (let j = 0; j < keys.length; ++j) {
        const cid = keys[j]
        if (seen[cid]) continue
        const c = normalizeCameraConfig(cid, cfgCams[cid], "insta360_generic", "")
        out.push({
            id: cid,
            label: c.label || cid,
            customLabel: c.label,
            productName: c.label || cid,
            model: c.model,
            modelName: c.model,
            devicePath: "",
            vendorId: "2e1a",
            productId: "",
            serial: "",
            busInfo: "",
            online: false,
            enabled: c.enabled !== false,
            status: c.enabled === false ? "disabled" : "offline",
            obsSource: c.obsSource,
            autoReleaseSec: c.autoReleaseSec,
            ptzTapStepPct: c.ptzTapStepPct,
            ptzHoldStepPct: c.ptzHoldStepPct,
            presets: c.presets,
            controls: {},
            xuUnits: [],
            xuUnitId: 0,
            capabilities: {},
            state: { pan: 0, tilt: 0, zoom: 100, tracking: false, framing: "half_body", mode: "normal", privacy: false, busy: false }
        })
    }
    return out
}

function formatAxisPercent(ctrlInfo, value) {
    if (!ctrlInfo || !Number.isFinite(Number(ctrlInfo.min)) || !Number.isFinite(Number(ctrlInfo.max))) {
        return String(Math.round(Number(value) || 0))
    }
    const lo = Number(ctrlInfo.min)
    const hi = Number(ctrlInfo.max)
    const v = Number(value)
    if (hi <= lo) return String(Math.round(v || 0))
    if (lo < 0 && hi > 0) {
        const pct = Math.round((v / Math.max(Math.abs(lo), Math.abs(hi))) * 100)
        return (pct > 0 ? "+" : "") + pct + "%"
    }
    const pct = Math.round(((v - lo) / (hi - lo)) * 100)
    return pct + "%"
}

function axisNormalized(ctrlInfo, value) {
    if (!ctrlInfo) return 0.5
    const lo = Number(ctrlInfo.min)
    const hi = Number(ctrlInfo.max)
    const v = Number(value)
    if (!Number.isFinite(lo) || !Number.isFinite(hi) || hi <= lo) return 0.5
    return Math.max(0, Math.min(1, (v - lo) / (hi - lo)))
}

function statusLabel(status, trFn) {
    const tr = typeof trFn === "function" ? trFn : ((k, p, fb) => fb)
    if (status === "disabled") return tr("camera.status.disabled", null, "Désactivée")
    if (status === "preview") return tr("camera.status.preview", null, "Aperçu direct")
    if (status === "busy") return tr("camera.status.busy", null, "Occupée")
    if (status === "free") return tr("camera.status.free", null, "Libre")
    return tr("camera.status.offline", null, "Hors ligne")
}

function directionSpec(dirId) {
    for (let i = 0; i < PTZ_DIRECTIONS.length; ++i) {
        if (PTZ_DIRECTIONS[i].id === dirId) return PTZ_DIRECTIONS[i]
    }
    return null
}

function uniquePresetId(existingPresets) {
    const used = {}
    const list = Array.isArray(existingPresets) ? existingPresets : []
    for (let i = 0; i < list.length; ++i) {
        if (list[i] && list[i].id) used[list[i].id] = true
    }
    let idx = list.length + 1
    while (used["preset_" + idx]) idx += 1
    return "preset_" + idx
}

function isInsta360CoreEntry(entry) {
    if (!entry || typeof entry !== "object") return false
    const vid = String(entry.vendorId || "").trim().toLowerCase().replace(/^0x/, "")
    if (vid === "2e1a") return true
    const nm = String(entry.label || entry.name || "").toLowerCase()
    return nm.indexOf("insta360") >= 0 || nm.indexOf("link 2") >= 0 || nm.indexOf("link2") >= 0
}

function hasInsta360InCoreList(list) {
    if (!Array.isArray(list)) return false
    for (let i = 0; i < list.length; ++i) {
        if (isInsta360CoreEntry(list[i])) return true
    }
    return false
}

function summarizeDiagnostic(cam, trFn) {
    const tr = typeof trFn === "function" ? trFn : ((k, p, fb) => fb)
    if (!cam || !cam.online) {
        return {
            ok: false,
            v4l2Ok: false,
            xuOk: false,
            summary: tr("camera.test.diagOffline", null, "Caméra hors ligne — vérifie le câble USB et clique sur Scanner.")
        }
    }
    const ctrlCount = cam.controls && typeof cam.controls === "object" ? Object.keys(cam.controls).length : 0
    const v4l2Ok = !!cam.devicePath && ctrlCount > 0
    const xuOk = !!(cam.capabilities && cam.capabilities.xuAvailable) && Number(cam.xuUnitId || 0) > 0
    const st = cam.state && typeof cam.state === "object" ? cam.state : {}
    const parts = [
        v4l2Ok
            ? tr("camera.test.diagV4l2Ok", { count: ctrlCount }, "V4L2 OK (" + ctrlCount + " contrôles)")
            : tr("camera.test.diagV4l2Missing", null, "V4L2 indisponible"),
        xuOk
            ? tr("camera.test.diagXuOk", { unit: Number(cam.xuUnitId || 0) }, "UVC XU OK (unité " + Number(cam.xuUnitId || 0) + ")")
            : tr("camera.test.diagXuMissing", null, "UVC XU indisponible"),
        statusLabel(String(cam.status || "free"), tr),
        st.privacy
            ? tr("camera.power.asleep", null, "En veille")
            : tr("camera.power.awake", null, "Allumée")
    ]
    return {
        ok: v4l2Ok,
        v4l2Ok: v4l2Ok,
        xuOk: xuOk,
        summary: parts.join(" · ")
    }
}
