.pragma library

function _normalizeCameraId(v) {
    return typeof v === "string" ? v.trim().slice(0, 96) : undefined
}

function _normalizeBool(v) {
    return typeof v === "boolean" ? v : undefined
}

var contract = {
    kind: "camera_image",
    version: 1,
    rules: {
        cameraId: _normalizeCameraId,
        showTitle: _normalizeBool
    }
}

function defaults() {
    return {
        cameraId: "",
        showTitle: true
    }
}

function effective(store, wid) {
    const out = defaults()
    if (store && typeof store.pluginSetting === "function" && wid) {
        const keys = Object.keys(contract.rules)
        for (let i = 0; i < keys.length; ++i) {
            const k = keys[i]
            const val = store.pluginSetting(wid, contract, k)
            if (val !== undefined) out[k] = val
        }
    }
    return JSON.stringify(out)
}
