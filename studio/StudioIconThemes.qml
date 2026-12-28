import QtQuick
import Quickshell
import Quickshell.Io
import "PageIconLogic.js" as Logic

Item {
    id: manager
    visible: false
    required property var store
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    property var themes: []
    property var categories: [
        {id: "all", label: "Toutes"},
        {id: "general", label: "Général"},
        {id: "stream", label: "Stream & Vidéo"},
        {id: "audio", label: "Audio & Musique"},
        {id: "monitoring", label: "Monitoring & Matériel"},
        {id: "productivity", label: "Productivité"}
    ]
    property var taxonomy: []
    property bool loaded: false
    property bool busy: worker.running || picker.running
    property string busyAction: ""
    property string busyThemeId: ""
    property string statusMessage: ""
    property bool statusError: false
    property int revision: 0

    readonly property string scriptPath: Quickshell.shellDir + "/backend/icon_themes.py"
    readonly property string activeThemeId: (store && store.globalSettings && store.globalSettings.pageIconTheme)
        ? String(store.globalSettings.pageIconTheme)
        : "builtin"
    readonly property var activeTheme: {
        revision
        return Logic.activeTheme(themes, activeThemeId)
    }

    property var _queuedAction: null
    property bool _autoActivateAfterInstall: false
    property bool _pickMonochrome: false

    function _applyPayload(payload) {
        if (!payload || typeof payload !== "object") return
        if (Array.isArray(payload.themes)) themes = payload.themes
        if (Array.isArray(payload.categories) && payload.categories.length > 0) categories = payload.categories
        if (Array.isArray(payload.taxonomy)) taxonomy = payload.taxonomy
        loaded = true
        if (payload.message) {
            statusMessage = String(payload.message)
            statusError = !payload.ok
        } else if (payload.ok) {
            statusError = false
        }
        if (payload.ok && payload.action === "install" && _autoActivateAfterInstall && payload.themeId) {
            _autoActivateAfterInstall = false
            activateTheme(payload.themeId)
        } else if (payload.ok && payload.action === "uninstall" && payload.themeId === activeThemeId) {
            if (store && store.setGlobal) store.setGlobal("pageIconTheme", "builtin")
        } else if (payload.ok && payload.action === "import" && payload.themeId) {
            activateTheme(payload.themeId)
        }
        revision++
    }

    function _run(action, themeId, args) {
        if (worker.running) {
            _queuedAction = {action: action, themeId: themeId, args: args}
            return
        }
        busyAction = action
        busyThemeId = themeId || ""
        worker.handled = false
        worker.lastRaw = ""
        worker.command = ["python3", scriptPath].concat(args)
        worker.running = true
    }

    function refresh() {
        _run("list", "", ["list"])
    }

    function previewTheme(themeId, force) {
        if (!themeId) return
        statusMessage = tr("iconThemes.loadingPreview", null, "Chargement de l’aperçu…")
        statusError = false
        const args = ["preview", "--theme", themeId]
        if (force) args.push("--force")
        _run("preview", themeId, args)
    }

    function installTheme(themeId, force, autoActivate) {
        if (!themeId) return
        _autoActivateAfterInstall = !!autoActivate
        statusMessage = tr("iconThemes.downloadingInstalling", null, "Téléchargement et installation du thème…")
        statusError = false
        const args = ["install", "--theme", themeId]
        if (force) args.push("--force")
        _run("install", themeId, args)
    }

    function uninstallTheme(themeId) {
        if (!themeId || themeId === "builtin") return
        statusMessage = tr("iconThemes.uninstalling", null, "Désinstallation du thème…")
        statusError = false
        _run("uninstall", themeId, ["uninstall", "--theme", themeId])
    }

    function activateTheme(themeId) {
        const target = Logic.findTheme(themes, themeId)
        if (!target || !target.installed) return false
        if (store && store.setGlobal) {
            store.setGlobal("pageIconTheme", target.id)
            statusMessage = tr("iconThemes.activeTheme", { name: target.name }, "Thème actif : " + target.name)
            statusError = false
            revision++
            return true
        }
        return false
    }

    function importFromPath(sourcePath, monochrome) {
        if (!sourcePath) return
        statusMessage = tr("iconThemes.importingLocal", null, "Importation du thème local…")
        statusError = false
        const args = ["import", "--source", sourcePath]
        if (monochrome) args.push("--monochrome")
        _run("import", "", args)
    }

    function pickAndImport(mode, monochrome) {
        if (picker.running || worker.running) return
        _pickMonochrome = !!monochrome
        picker.handled = false
        picker.lastRaw = ""
        picker.command = ["python3", scriptPath, "pick-source", "--mode", mode === "zip" ? "zip" : "dir"]
        picker.running = true
    }

    function resolveIcon(iconKey) {
        revision
        return Logic.resolvePageIcon(themes, activeThemeId, iconKey)
    }

    function pickerIcons() {
        revision
        return Logic.activeIconsForPicker(themes, activeThemeId)
    }

    function findTheme(themeId) {
        revision
        return Logic.findTheme(themes, themeId)
    }

    Component.onCompleted: refresh()

    Process {
        id: worker
        property bool handled: false
        property string lastRaw: ""

        function consume(raw) {
            if (handled) return
            const trimmed = String(raw || "").trim()
            if (!trimmed) return
            handled = true
            try {
                const payload = JSON.parse(trimmed)
                manager._applyPayload(payload)
            } catch (e) {
                manager.statusMessage = manager.tr("iconThemes.invalidResponse", null, "Réponse invalide du gestionnaire de thèmes d’icônes.")
                manager.statusError = true
            }
        }

        stdout: SplitParser {
            onRead: data => {
                worker.lastRaw = data
                worker.consume(data)
            }
        }

        onExited: (code, status) => {
            Qt.callLater(function() {
                if (!worker.handled && worker.lastRaw) worker.consume(worker.lastRaw)
                if (!worker.handled && code !== 0) {
                    manager.statusMessage = manager.tr("iconThemes.managerError", { code: code }, "Erreur du gestionnaire de thèmes d’icônes (code " + code + ").")
                    manager.statusError = true
                }
                manager.busyAction = ""
                manager.busyThemeId = ""
                if (manager._queuedAction) {
                    const next = manager._queuedAction
                    manager._queuedAction = null
                    manager._run(next.action, next.themeId, next.args)
                }
            })
        }
    }

    Process {
        id: picker
        property bool handled: false
        property string lastRaw: ""

        function consume(raw) {
            if (handled) return
            const trimmed = String(raw || "").trim()
            if (!trimmed) return
            handled = true
            try {
                const payload = JSON.parse(trimmed)
                if (payload.ok && payload.path) {
                    manager.importFromPath(payload.path, manager._pickMonochrome)
                } else if (!payload.cancelled && payload.message) {
                    manager.statusMessage = String(payload.message)
                    manager.statusError = true
                }
            } catch (e) {
                manager.statusMessage = manager.tr("iconThemes.pickerError", null, "Erreur lors de la sélection du thème local.")
                manager.statusError = true
            }
        }

        stdout: SplitParser {
            onRead: data => {
                picker.lastRaw = data
                picker.consume(data)
            }
        }

        onExited: () => {
            Qt.callLater(function() {
                if (!picker.handled && picker.lastRaw) picker.consume(picker.lastRaw)
            })
        }
    }
}
