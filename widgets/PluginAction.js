.pragma library

var contract = {
    kind: "plugin_action",
    version: 1,
    fields: {
        actionId:    { type: "string", default: "" },
        paramsJson:  { type: "string", default: "{}" },
        iconPath:    { type: "string", default: "" },
        bgColor:     { type: "string", default: "" },
        activeColor: { type: "string", default: "" }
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
    if (!store || typeof store.pluginSetting !== "function" || !wid) return preferences("{}")
    const obj = {}
    const keys = Object.keys(contract.fields)
    for (let i = 0; i < keys.length; ++i) {
        const k = keys[i]
        obj[k] = store.pluginSetting(wid, contract, k)
    }
    return preferences(obj)
}
