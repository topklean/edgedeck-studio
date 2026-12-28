.pragma library

function _normalizeActionId(v) {
    return typeof v === "string" ? v.trim().slice(0, 64) : undefined
}

function _normalizeParamsJson(v) {
    if (typeof v !== "string") return undefined
    return JSON.stringify(parseParams(v))
}

function _normalizeIconPath(v) {
    return typeof v === "string" ? v.trim().slice(0, 240) : undefined
}

function _normalizeHex(v) {
    if (typeof v !== "string") return undefined
    const s = v.trim()
    if (s === "") return ""
    return /^#[0-9a-fA-F]{6}$/.test(s) ? s : undefined
}

var contract = {
    kind: "plugin_action",
    version: 1,
    rules: {
        actionId:    _normalizeActionId,
        paramsJson:  _normalizeParamsJson,
        iconPath:    _normalizeIconPath,
        bgColor:     _normalizeHex,
        activeColor: _normalizeHex
    }
}

function parseParams(raw) {
    if (typeof raw !== "string" || !raw.trim()) return {}
    try {
        const parsed = JSON.parse(raw)
        return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : {}
    } catch (_) {
        return {}
    }
}

function preferences(rawJson) {
    let raw = {}
    try {
        const parsed = typeof rawJson === "string" ? JSON.parse(rawJson) : rawJson
        if (parsed && typeof parsed === "object") raw = parsed
    } catch (_) {}
    const bg = typeof raw.bgColor === "string" && /^#[0-9a-fA-F]{6}$/.test(raw.bgColor) ? raw.bgColor : ""
    const ac = typeof raw.activeColor === "string" && /^#[0-9a-fA-F]{6}$/.test(raw.activeColor) ? raw.activeColor : ""
    return JSON.stringify({
        actionId: typeof raw.actionId === "string" ? raw.actionId.trim().slice(0, 64) : "",
        paramsJson: JSON.stringify(parseParams(raw.paramsJson)),
        iconPath: typeof raw.iconPath === "string" ? raw.iconPath.trim().slice(0, 240) : "",
        bgColor: bg,
        activeColor: ac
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
