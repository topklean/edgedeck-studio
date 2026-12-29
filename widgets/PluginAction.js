.pragma library

function _normalizeActionId(v) {
    return typeof v === "string" ? v.trim().slice(0, 64) : undefined
}

function _normalizeParamsJson(v) {
    if (typeof v !== "string") return undefined
    return JSON.stringify(parseParams(v))
}

function _normalizeIconPath(v) {
    if (typeof v !== "string") return undefined
    const s = v.trim()
    if (s === "" || s === "none") return s
    return s.slice(0, 512)
}

function _normalizeImagePath(v) {
    if (typeof v !== "string") return undefined
    let s = v.trim()
    if (s === "") return ""
    if (s.indexOf("file://") === 0) s = s.slice(7)
    if (s.indexOf("/") !== 0 || s.length > 512 || /[\x00-\x1f\x7f]/.test(s)) return undefined
    if (!/\.(?:png|jpe?g|webp|svg)$/i.test(s)) return undefined
    return s
}

function _normalizeHex(v) {
    if (typeof v !== "string") return undefined
    const s = v.trim()
    if (s === "") return ""
    return /^#[0-9a-fA-F]{6}$/.test(s) ? s : undefined
}

function _normalizeBool(v) {
    return typeof v === "boolean" ? v : undefined
}

var contract = {
    kind: "plugin_action",
    version: 1,
    rules: {
        actionId:          _normalizeActionId,
        paramsJson:        _normalizeParamsJson,
        hideLabel:         _normalizeBool,
        iconPath:          _normalizeIconPath,
        activeIconPath:    _normalizeIconPath,
        bgColor:           _normalizeHex,
        activeColor:       _normalizeHex,
        bgImagePath:       _normalizeImagePath,
        activeBgImagePath: _normalizeImagePath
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
    const bgImg = _normalizeImagePath(raw.bgImagePath)
    const activeBgImg = _normalizeImagePath(raw.activeBgImagePath)
    return JSON.stringify({
        actionId: typeof raw.actionId === "string" ? raw.actionId.trim().slice(0, 64) : "",
        paramsJson: JSON.stringify(parseParams(raw.paramsJson)),
        hideLabel: raw.hideLabel === true,
        iconPath: typeof raw.iconPath === "string" ? raw.iconPath.trim().slice(0, 512) : "",
        activeIconPath: typeof raw.activeIconPath === "string" ? raw.activeIconPath.trim().slice(0, 512) : "",
        bgColor: bg,
        activeColor: ac,
        bgImagePath: bgImg !== undefined ? bgImg : "",
        activeBgImagePath: activeBgImg !== undefined ? activeBgImg : ""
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
