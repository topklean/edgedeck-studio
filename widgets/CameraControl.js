.pragma library

var contract = {
    pluginId: "camera_control",
    schemaVersion: 1,
    defaults: {
        cameraId: "",
        showPreviewArea: true,
        showPresets: true
    },
    rules: {
        cameraId: { type: "string", maxLength: 96 },
        showPreviewArea: { type: "bool" },
        showPresets: { type: "bool" }
    }
}

function defaults() {
    return Object.assign({}, contract.defaults)
}

function effective(store, wid) {
    if (!store || !wid || typeof store.pluginSettings !== "function")
        return JSON.stringify(defaults())
    const raw = store.pluginSettings(wid, contract)
    try {
        const parsed = typeof raw === "string" ? JSON.parse(raw) : raw
        return JSON.stringify(Object.assign(defaults(), parsed || {}))
    } catch (_) {
        return JSON.stringify(defaults())
    }
}
