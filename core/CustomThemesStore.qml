import QtQuick
import Quickshell.Io
import "LayoutCatalog.js" as Catalog
import "ThemeSchema.js" as ThemeSchema

// Native zero-Python JSON store for user custom themes (<configRoot>/themes.json).
Item {
    id: root
    visible: false

    property string configPath: ""
    property bool enabled: true
    property var i18n: null
    property var themes: []
    property bool loaded: false
    property string lastMessage: ""
    property bool lastError: false

    signal themesUpdated()
    signal themeImported(string themeId, string themeName)
    signal themeExported(string filePath)

    function _tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    function deriveThemesPath(cfgPath) {
        if (typeof cfgPath !== "string" || !cfgPath.trim()) return ""
        const p = cfgPath.trim()
        const profilesIdx = p.indexOf("/profiles/")
        if (profilesIdx > 0) return p.slice(0, profilesIdx) + "/themes.json"
        if (p.startsWith("profiles/")) return "themes.json"
        const lastSlash = p.lastIndexOf("/")
        return lastSlash >= 0 ? (p.slice(0, lastSlash) + "/themes.json") : "themes.json"
    }

    readonly property string themesPath: enabled ? deriveThemesPath(configPath) : ""

    function _builtinIds() {
        const out = ["studio-minimal"]
        for (let i = 0; i < Catalog.themes.length; ++i) {
            const t = Catalog.themes[i]
            if (t && t.id) out.push(t.id)
        }
        return out
    }

    function _allExistingIds(excludeId) {
        const out = _builtinIds()
        for (let i = 0; i < themes.length; ++i) {
            const t = themes[i]
            if (t && t.id && t.id !== excludeId) out.push(t.id)
        }
        return out
    }

    function _persist(nextThemes) {
        themes = nextThemes.slice()
        loaded = true
        if (themesPath) {
            storeFile.setText(ThemeSchema.serializeThemesFile(themes))
        }
        themesUpdated()
    }

    function _loadFromDisk() {
        if (!themesPath) {
            themes = []
            loaded = true
            themesUpdated()
            return
        }
        const parsed = ThemeSchema.parseThemesFile(storeFile.text())
        if (!parsed.ok) {
            themes = []
            loaded = true
            lastError = true
            lastMessage = _tr("studio.themes.customLoadError", null, "Impossible de lire themes.json.")
            themesUpdated()
            return
        }
        const reserved = Object.create(null)
        const builtins = _builtinIds()
        for (let i = 0; i < builtins.length; ++i) reserved[builtins[i]] = true
        const clean = []
        for (let i = 0; i < parsed.themes.length; ++i) {
            const t = parsed.themes[i]
            if (!reserved[t.id]) {
                reserved[t.id] = true
                clean.push(t)
            }
        }
        themes = clean
        loaded = true
        themesUpdated()
    }

    function saveCustomTheme(raw, originalId) {
        const res = ThemeSchema.normalizeTheme(raw, { custom: true })
        if (!res.ok) {
            lastError = true
            lastMessage = res.error
            return { ok: false, error: res.error }
        }
        const theme = Object.assign({}, res.theme, { custom: true })
        const editId = typeof originalId === "string" ? originalId.trim().toLowerCase() : ""
        const existingIdx = editId ? themes.findIndex(t => t.id === editId) : -1
        const next = themes.slice()
        if (existingIdx >= 0) {
            theme.id = editId
            next[existingIdx] = theme
        } else {
            theme.id = ThemeSchema.uniqueThemeId(theme.id, _allExistingIds(""))
            next.push(theme)
        }
        _persist(next)
        lastError = false
        lastMessage = _tr("studio.themes.customSaved", { name: theme.name }, "Thème « " + theme.name + " » enregistré.")
        return { ok: true, theme: theme }
    }

    function deleteCustomTheme(id) {
        const cleanId = ThemeSchema.validThemeId(id)
        if (!cleanId) return false
        const next = themes.filter(t => t.id !== cleanId)
        if (next.length === themes.length) return false
        _persist(next)
        lastError = false
        lastMessage = _tr("studio.themes.customDeleted", null, "Thème personnalisé supprimé.")
        return true
    }

    function importFromText(jsonText) {
        const parsed = ThemeSchema.parseThemesFile(jsonText)
        if (!parsed.ok || parsed.themes.length === 0) {
            const err = (parsed.errors && parsed.errors.length > 0)
                ? parsed.errors[0]
                : _tr("studio.themes.importInvalid", null, "Fichier JSON de thème invalide.")
            lastError = true
            lastMessage = err
            return { ok: false, error: err }
        }
        const next = themes.slice()
        let firstImported = null
        let count = 0
        for (let i = 0; i < parsed.themes.length; ++i) {
            const t = Object.assign({}, parsed.themes[i], { custom: true })
            const usedIds = _builtinIds().concat(next.map(x => x.id))
            t.id = ThemeSchema.uniqueThemeId(t.id, usedIds)
            next.push(t)
            if (!firstImported) firstImported = t
            count++
        }
        _persist(next)
        lastError = false
        lastMessage = count === 1
            ? _tr("studio.themes.importSuccessOne", { name: firstImported.name }, "Thème « " + firstImported.name + " » importé.")
            : _tr("studio.themes.importSuccessMany", { count: count }, count + " thèmes importés.")
        if (firstImported) themeImported(firstImported.id, firstImported.name)
        return { ok: true, count: count, theme: firstImported }
    }

    function importFromFile(filePath) {
        if (typeof filePath !== "string" || !filePath.trim()) return false
        importFile.path = ""
        importFile.path = filePath.trim()
        return true
    }

    function exportToFile(themeObj, filePath) {
        if (typeof filePath !== "string" || !filePath.trim()) return false
        const serialized = ThemeSchema.serializeTheme(themeObj)
        if (!serialized) {
            lastError = true
            lastMessage = _tr("studio.themes.exportInvalid", null, "Impossible d’exporter ce thème.")
            return false
        }
        let target = filePath.trim()
        if (!target.toLowerCase().endsWith(".json")) target += ".json"
        exportFile.path = target
        exportFile.setText(serialized)
        lastError = false
        lastMessage = _tr("studio.themes.exportSuccess", { path: target }, "Thème exporté vers " + target)
        themeExported(target)
        return true
    }

    FileView {
        id: storeFile
        path: root.themesPath
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        onLoaded: root._loadFromDisk()
        onLoadFailed: {
            root.themes = []
            root.loaded = true
            root.themesUpdated()
        }
        onSaveFailed: error => {
            root.lastError = true
            root.lastMessage = root._tr("studio.themes.customSaveError", { error: error }, "Échec d’enregistrement des thèmes : " + error)
        }
    }

    FileView {
        id: importFile
        path: ""
        blockLoading: true
        onLoaded: {
            const raw = importFile.text()
            importFile.path = ""
            root.importFromText(raw)
        }
        onLoadFailed: error => {
            importFile.path = ""
            root.lastError = true
            root.lastMessage = root._tr("studio.themes.importReadError", { error: error }, "Impossible de lire le fichier de thème : " + error)
        }
    }

    FileView {
        id: exportFile
        path: ""
        blockWrites: true
        atomicWrites: true
        onSaveFailed: error => {
            root.lastError = true
            root.lastMessage = root._tr("studio.themes.exportWriteError", { error: error }, "Échec de l’export du thème : " + error)
        }
    }
}
