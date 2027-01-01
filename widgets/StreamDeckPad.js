.pragma library

function _normalizeSerial(v) {
    return typeof v === "string" ? v.trim().slice(0, 64) : undefined
}

function _normalizeBool(v) {
    return typeof v === "boolean" ? v : undefined
}

var contract = {
    kind: "streamdeck_pad",
    version: 1,
    rules: {
        deviceSerial: _normalizeSerial,
        frameless:    _normalizeBool,
        showHeader:   _normalizeBool,
        showDials:    _normalizeBool
    }
}

function preferences(rawJson) {
    let raw = {}
    try {
        const parsed = typeof rawJson === "string" ? JSON.parse(rawJson) : rawJson
        if (parsed && typeof parsed === "object") raw = parsed
    } catch (_) {}
    return JSON.stringify({
        deviceSerial: typeof raw.deviceSerial === "string" ? raw.deviceSerial.trim().slice(0, 64) : "",
        frameless: raw.frameless === true,
        showHeader: raw.showHeader !== false,
        showDials: raw.showDials !== false
    })
}

function effective(store, wid) {
    const p = JSON.parse(preferences("{}"))
    if (store && typeof store.pluginSetting === "function" && wid) {
        const keys = Object.keys(contract.rules)
        for (let i = 0; i < keys.length; ++i) {
            const k = keys[i]
            const val = store.pluginSetting(wid, contract, k)
            if (val !== undefined) p[k] = val
        }
    }
    return preferences(p)
}
