// Schema 1: keep unrecognised data out of ListModel and out of view contexts.
function record(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

function owns(object, key) {
    return Object.prototype.hasOwnProperty.call(object, key)
}

function extras(source, known) {
    const result = Object.create(null)
    if (record(source)) {
        for (const key of Object.keys(source))
            if (!owns(known, key)) result[key] = source[key]
    }
    return result
}

function preferences(text) {
    try { return JSON.parse(text) } catch (error) { return null }
}

// Validation preserves row order. Subsequent joins always use stable IDs.
function capture(source, model) {
    const global = extras(source.globalSettings, model.globalSettings)
    delete global.twitchToolbarShowBorder // historical input consumed by validation
    const pages = Object.create(null), widgets = Object.create(null)
    model.pages.forEach((page, i) => {
        pages[page.pid] = extras(source.pages[i], page)
    })
    model.widgets.forEach((widget, i) => {
        const original = source.widgets[i]
        const fields = extras(original, widget)
        // Waveform compatibility role is read-only: keep the exact incoming field opaque.
        if (owns(original, "waveformPrefs")) fields.waveformPrefs = original.waveformPrefs
        widgets[widget.wid] = {
            kind: widget.kind,
            fields: fields,
            prefs: extras(preferences(original.favoritePrefs), preferences(widget.favoritePrefs))
        }
    })
    return JSON.stringify({root: extras(source, model), global: global, pages: pages, widgets: widgets},
        function(key, value) {
            if (typeof value === "number" && (!Number.isFinite(value) ||
                    (Number.isInteger(value) && !Number.isSafeInteger(value))))
                throw Error("Nombre hors précision JSON")
            return value
        })
}

function rowFor(data, wid, kind) {
    if (!data.widgets || !owns(data.widgets, wid)) return null
    const row = data.widgets[wid]
    return row.kind === kind ? row : null
}

// Both arguments are private: a fresh canonical snapshot and a serialized sidecar in memory.
function restore(model, preserved) {
    const data = JSON.parse(preserved)
    if (!data.root) return model
    model.globalSettings = Object.assign(data.global, model.globalSettings)
    model.pages = model.pages.map(page => owns(data.pages, page.pid)
        ? Object.assign(data.pages[page.pid], page) : page)
    model.widgets = model.widgets.map(widget => {
        const row = rowFor(data, widget.wid, widget.kind)
        // Never introduce or rewrite the legacy Waveform field; only M04 settings are edited.
        delete widget.waveformPrefs
        if (!row) return widget
        if (row.prefs && Object.keys(row.prefs).length)
            widget.favoritePrefs = JSON.stringify(Object.assign(row.prefs, preferences(widget.favoritePrefs)))
        return Object.assign(row.fields, widget)
    })
    return Object.assign(data.root, model)
}

// Trusted, local JS rules supplied by the owner of the kind, never by the file.
// A rule returns a normalized scalar, or undefined to reject. No implicit defaults.
function scalar(value) {
    return typeof value === "string" || typeof value === "boolean" ||
        (Number.isFinite(value) && Math.abs(value) <= Number.MAX_SAFE_INTEGER)
}

function normalize(rule, value) {
    if (!scalar(value)) return undefined
    const result = rule(value)
    return scalar(result) ? result : undefined
}

function setting(preserved, wid, kind, contract, key, write, value) {
    if (typeof wid !== "string" || !wid || typeof kind !== "string" || !kind ||
            !contract || contract.kind !== kind || contract.version !== 1 ||
            !record(contract.rules) || typeof key !== "string" ||
            !/^[a-zA-Z][a-zA-Z0-9_]*$/.test(key) || !owns(contract.rules, key) ||
            typeof contract.rules[key] !== "function") return undefined
    const data = JSON.parse(preserved)
    if (!data.root) return undefined
    if (!owns(data.widgets, wid) && write)
        Object.defineProperty(data.widgets, wid, {value:{kind:kind, fields:{}}, enumerable:true})
    const row = rowFor(data, wid, kind)
    if (!row) return undefined
    const fields = row.fields
    const settings = owns(fields, "pluginSettings") ? fields.pluginSettings : {version:1, values:{}}
    if (!record(settings) || settings.version !== 1 || !record(settings.values)) return undefined
    const values = settings.values
    try {
        const rule = contract.rules[key]
        const exists = owns(values, key)
        const current = exists ? normalize(rule, values[key]) : undefined
        if (!write) return current
        if (exists && current === undefined) return undefined
        const next = normalize(rule, value)
        if (next === undefined) return undefined
        if (exists && current === next) return preserved
        values[key] = next
        fields.pluginSettings = settings
        return JSON.stringify(data)
    } catch (error) { return undefined }
}

function extractWidgetData(preserved, wid, kind) {
    if (typeof preserved !== "string" || !wid || !kind) return null
    try {
        const data = JSON.parse(preserved)
        const row = rowFor(data, wid, kind)
        if (!row) return null
        return JSON.stringify({
            fields: row.fields || {},
            prefs: row.prefs || {}
        })
    } catch (error) { return null }
}

function cloneWidgetData(preserved, sourceData, newWid, kind) {
    if (typeof preserved !== "string" || typeof sourceData !== "string" || !newWid || !kind)
        return preserved
    try {
        const data = JSON.parse(preserved)
        const parsed = JSON.parse(sourceData)
        if (!data.root || !record(parsed)) return preserved
        if (!record(data.widgets)) data.widgets = Object.create(null)
        const fields = record(parsed.fields) ? parsed.fields : {}
        const prefs = record(parsed.prefs) ? parsed.prefs : {}
        Object.defineProperty(data.widgets, newWid, {
            value: {kind: kind, fields: fields, prefs: prefs},
            enumerable: true
        })
        return JSON.stringify(data)
    } catch (error) { return preserved }
}
