.pragma library

var contract = {
    pluginId: "camera_image",
    schemaVersion: 1,
    defaults: {
        cameraId: ""
    },
    rules: {
        cameraId: { type: "string", maxLength: 96 }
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
