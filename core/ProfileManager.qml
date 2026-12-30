import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: manager
    visible: false
    property string rootDir: ""
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }

    property string activeProfileId: ""
    property string activeProfileName: "Principal"
    property string activeProfileIcon: ""
    property string activeProfileAvatarPath: ""
    property string activeProfileAvatarVersion: ""
    property string activeProfileDir: ""
    property string activeDashboardPath: ""
    property string activeAccountsDir: ""
    property var activeDisplays: ({})
    property var profiles: []
    property bool ready: false
    property bool busy: worker.running
    property bool pickingAvatar: avatarPicker.running
    property string busyAction: ""
    property string lastMessage: ""
    property bool lastError: false
    property bool migratedOnStartup: false
    property int revision: 0

    signal aboutToSwitchProfile()
    signal aboutToFlushActiveProfile()
    signal profileDeleted(string deletedDashboardPath)
    signal profileActivated(string profileId, string profileDir, string dashboardPath, bool initialLoad)
    signal activeProfileMutated(bool layoutChanged, bool accountsChanged, bool playlistsChanged, string message)
    signal displayLayoutReady(string output, string dashboardPath, bool primary)
    signal displayGridUpdated(string output, string dashboardPath, bool primary)
    signal profileInspected(string profileId, var inventory)
    signal transferCompleted(bool ok, string message, var warnings, var counts)
    signal operationFinished(string action, bool ok, string message)
    signal avatarPhotoPicked(string targetKey, bool ok, string path, string message)

    property string scriptPath: Quickshell.shellDir + "/backend/profiles.py"
    property string imagePickerScriptPath: Quickshell.shellDir + "/backend/pick_image.py"
    property var fileBrowser: null
    property var _queued: null
    property string _pendingStdin: ""
    property var _inspectQueue: []
    property string _inspectingId: ""
    property bool _hadInitialActivation: false

    function _baseCmd(subArgs) {
        const cmd = ["python3", scriptPath]
        if (rootDir && rootDir.length > 0) cmd.push("--root", rootDir)
        return cmd.concat(subArgs)
    }

    function _run(action, subArgs, isSwitchLike, needsFlush, stdinLine) {
        if (worker.running) {
            _queued = { action: action, subArgs: subArgs, isSwitchLike: !!isSwitchLike, needsFlush: !!needsFlush, stdinLine: stdinLine || "" }
            return
        }
        if (needsFlush || isSwitchLike) aboutToFlushActiveProfile()
        if (isSwitchLike) aboutToSwitchProfile()
        busyAction = action
        _pendingStdin = stdinLine || ""
        worker.stdinEnabled = _pendingStdin.length > 0
        worker.handled = false
        worker.lastRaw = ""
        worker.command = _baseCmd(subArgs)
        worker.running = true
    }

    function _applyPayload(payload) {
        if (!payload || typeof payload !== "object") return
        const prevPath = activeDashboardPath
        const prevId = activeProfileId
        const isInitial = !_hadInitialActivation

        if (Array.isArray(payload.profiles)) profiles = payload.profiles
        if (typeof payload.activeProfileId === "string" && payload.activeProfileId) activeProfileId = payload.activeProfileId
        if (typeof payload.activeProfileName === "string" && payload.activeProfileName) activeProfileName = payload.activeProfileName
        if (typeof payload.activeProfileIcon === "string") activeProfileIcon = payload.activeProfileIcon
        if (typeof payload.activeProfileAvatarPath === "string") activeProfileAvatarPath = payload.activeProfileAvatarPath
        if (typeof payload.activeProfileAvatarVersion === "string") activeProfileAvatarVersion = payload.activeProfileAvatarVersion
        if (typeof payload.activeProfileDir === "string" && payload.activeProfileDir) activeProfileDir = payload.activeProfileDir
        if (typeof payload.activeDashboardPath === "string" && payload.activeDashboardPath) activeDashboardPath = payload.activeDashboardPath
        if (typeof payload.activeAccountsDir === "string") activeAccountsDir = payload.activeAccountsDir
        if (payload.activeDisplays && typeof payload.activeDisplays === "object") activeDisplays = payload.activeDisplays
        if (payload.migrated === true) migratedOnStartup = true

        ready = activeDashboardPath.length > 0
        lastError = !payload.ok
        lastMessage = typeof payload.message === "string" ? payload.message : ""
        revision++

        const switched = isInitial || (activeDashboardPath !== prevPath) || (activeProfileId !== prevId)
        if (ready && switched) {
            _hadInitialActivation = true
            profileActivated(activeProfileId, activeProfileDir, activeDashboardPath, isInitial)
        }
        if (payload.action === "transfer") {
            if (payload.ok && payload.affectedActive) {
                activeProfileMutated(!!payload.layoutChanged, !!payload.accountsChanged, !!payload.playlistsChanged, lastMessage)
            }
            transferCompleted(!!payload.ok, lastMessage, Array.isArray(payload.warnings) ? payload.warnings : [], payload.counts || ({}))
        } else if (payload.action === "ensure-display-layout") {
            if (payload.ok && payload.output && payload.dashboardPath)
                displayLayoutReady(String(payload.output), String(payload.dashboardPath), !!payload.primary)
        } else if (payload.action === "set-display-grid" || payload.action === "set-display-zoom") {
            if (payload.ok && payload.output && payload.dashboardPath)
                displayGridUpdated(String(payload.output), String(payload.dashboardPath), !!payload.primary)
        }
        operationFinished(String(payload.action || busyAction || ""), !!payload.ok, lastMessage)
    }

    function init() {
        _run("init", ["init"], false, false)
    }

    function refresh() {
        _run("list", ["list"], false, true)
    }

    function switchProfile(profileId) {
        if (!profileId || profileId === activeProfileId) return
        _run("switch", ["switch", "--id", String(profileId)], true, true)
    }

    function createProfile(name, description, switchNow, icon, avatarPath) {
        const clean = String(name || "").trim()
        if (!clean) return
        const args = ["create", "--name", clean]
        if (description !== undefined && description !== null && String(description).trim().length > 0)
            args.push("--description", String(description).trim())
        if (typeof icon === "string" && icon.trim().length > 0)
            args.push("--icon", icon.trim())
        if (typeof avatarPath === "string" && avatarPath.trim().length > 0)
            args.push("--avatar", avatarPath.trim())
        if (switchNow) args.push("--switch")
        _run("create", args, !!switchNow, !!switchNow)
    }

    function cloneProfile(sourceId, name, description, options, switchNow) {
        if (!sourceId) return
        const opts = options || ({})
        const args = ["clone", "--source", String(sourceId)]
        if (name !== undefined && name !== null && String(name).trim().length > 0)
            args.push("--name", String(name).trim())
        if (description !== undefined && description !== null && String(description).trim().length > 0)
            args.push("--description", String(description).trim())
        args.push("--include-layout", opts.layout === false ? "0" : "1")
        args.push("--include-twitch", opts.twitch === false ? "0" : "1")
        args.push("--include-obs", opts.obs === false ? "0" : "1")
        args.push("--include-playlists", opts.playlists === false ? "0" : "1")
        if (switchNow) args.push("--switch")
        _run("clone", args, !!switchNow, true)
    }

    function renameProfile(profileId, name, description) {
        if (!profileId || !String(name || "").trim()) return
        const args = ["rename", "--id", String(profileId), "--name", String(name).trim()]
        if (description !== undefined && description !== null)
            args.push("--description", String(description).trim())
        _run("rename", args, false, false)
    }

    function setProfileAvatar(profileId, iconId, avatarPath, clearAvatar) {
        if (!profileId) return
        const args = ["set-avatar", "--id", String(profileId)]
        if (iconId !== undefined && iconId !== null)
            args.push("--icon", String(iconId).trim())
        if (typeof avatarPath === "string" && avatarPath.trim().length > 0)
            args.push("--avatar", avatarPath.trim())
        if (clearAvatar)
            args.push("--clear-avatar")
        _run("set-avatar", args, false, false)
    }

    function pickAvatarPhoto(targetKey) {
        const key = String(targetKey || "")
        if (manager.fileBrowser && typeof manager.fileBrowser.open === "function") {
            manager.fileBrowser.open({
                target: "studio",
                mode: "file",
                title: manager.tr("studio.profiles.pickAvatarTitle", null, "Choisir une photo de profil"),
                startDir: "",
                extensions: [".jpg", ".jpeg", ".png", ".webp"],
                thumbnails: true,
                contextKey: "profile_avatar"
            }, function(paths) {
                if (Array.isArray(paths) && paths.length > 0 && paths[0])
                    manager.avatarPhotoPicked(key, true, paths[0], "")
                else
                    manager.avatarPhotoPicked(key, false, "", "")
            }, function() {
                manager.avatarPhotoPicked(key, false, "", "")
            })
            return true
        }
        if (avatarPicker.running) return false
        avatarPicker.targetKey = key
        avatarPicker.command = ["python3", imagePickerScriptPath]
        avatarPicker.running = true
        return true
    }

    function displayDashboardPath(output, primary) {
        if (primary) return activeDashboardPath
        if (activeDisplays && output && activeDisplays[output] && activeDisplays[output].dashboardPath)
            return activeDisplays[output].dashboardPath
        if (activeProfileDir && output)
            return activeProfileDir + "/displays/" + output + ".json"
        return ""
    }

    function setDisplayDeck(output, enabled, primary, cols, rows) {
        const clean = String(output || "").trim()
        if (!clean) return false
        const args = ["set-display-deck", "--output", clean, "--enabled", enabled ? "1" : "0", "--primary", primary ? "1" : "0"]
        if (Number.isInteger(cols) && cols >= 12) args.push("--cols", String(cols))
        if (Number.isInteger(rows) && rows >= 12) args.push("--rows", String(rows))
        _run("set-display-deck", args, false, false)
        return true
    }

    function ensureDisplayLayout(output, primary, cols, rows) {
        const clean = String(output || "").trim()
        if (!clean) return false
        const args = ["ensure-display-layout", "--output", clean, "--primary", primary ? "1" : "0"]
        if (Number.isInteger(cols) && cols >= 9) args.push("--cols", String(cols))
        if (Number.isInteger(rows) && rows >= 9) args.push("--rows", String(rows))
        _run("ensure-display-layout", args, false, true)
        return true
    }

    function setDisplayGrid(output, primary, cols, rows) {
        const clean = String(output || "").trim()
        if (!clean || !Number.isFinite(cols) || !Number.isFinite(rows)) return false
        const args = ["set-display-grid", "--output", clean, "--primary", primary ? "1" : "0", "--cols", String(Math.round(cols)), "--rows", String(Math.round(rows))]
        _run("set-display-grid", args, false, true)
        return true
    }

    function setDisplayFullscreen(output, fullscreen, primary, cols, rows) {
        const clean = String(output || "").trim()
        if (!clean) return false
        const args = ["set-display-fullscreen", "--output", clean, "--fullscreen", fullscreen ? "1" : "0", "--primary", primary ? "1" : "0"]
        if (Number.isInteger(cols) && cols >= 9) args.push("--cols", String(cols))
        if (Number.isInteger(rows) && rows >= 9) args.push("--rows", String(rows))
        _run("set-display-fullscreen", args, false, false)
        return true
    }

    function setDisplayZoom(output, zoomPercent, primary, cols, rows) {
        const clean = String(output || "").trim()
        if (!clean || !Number.isFinite(zoomPercent) || !Number.isFinite(cols) || !Number.isFinite(rows)) return false
        const args = ["set-display-zoom", "--output", clean, "--zoom", String(Math.round(zoomPercent)), "--primary", primary ? "1" : "0", "--cols", String(Math.round(cols)), "--rows", String(Math.round(rows))]
        _run("set-display-zoom", args, false, true)
        return true
    }

    function setDisplayLabel(output, label, primary, cols, rows) {
        const clean = String(output || "").trim()
        if (!clean) return false
        const args = ["set-display-label", "--output", clean, "--label", String(label || ""), "--primary", primary ? "1" : "0"]
        if (Number.isInteger(cols) && cols >= 9) args.push("--cols", String(cols))
        if (Number.isInteger(rows) && rows >= 9) args.push("--rows", String(rows))
        _run("set-display-label", args, false, false)
        return true
    }

    function deleteProfile(profileId) {
        if (!profileId) return
        const target = profileById(profileId)
        if (target && target.dashboardPath) profileDeleted(target.dashboardPath)
        const deletingActive = (profileId === activeProfileId)
        _run("delete", ["delete", "--id", String(profileId)], deletingActive, deletingActive)
    }

    function inspectProfile(profileId) {
        if (!profileId) return
        if (profileId === activeProfileId) aboutToFlushActiveProfile()
        if (inspector.running) {
            if (_inspectQueue.indexOf(profileId) < 0 && _inspectingId !== profileId)
                _inspectQueue = _inspectQueue.concat([profileId])
            return
        }
        _startInspect(profileId)
    }

    function _startInspect(profileId) {
        _inspectingId = profileId
        inspector.handled = false
        inspector.lastRaw = ""
        inspector.command = _baseCmd(["inspect", "--id", String(profileId)])
        inspector.running = true
    }

    function transferElements(spec) {
        if (!spec || typeof spec !== "object") return
        const line = JSON.stringify(spec) + "\n"
        _run("transfer", ["transfer", "--stdin"], false, true, line)
    }

    function profileById(profileId) {
        revision
        if (!Array.isArray(profiles)) return null
        for (let i = 0; i < profiles.length; ++i) {
            if (profiles[i] && profiles[i].id === profileId) return profiles[i]
        }
        return null
    }

    Component.onCompleted: init()

    Process {
        id: worker
        property bool handled: false
        property string lastRaw: ""

        onStarted: {
            if (manager._pendingStdin.length > 0) {
                write(manager._pendingStdin)
                manager._pendingStdin = ""
            }
        }

        function consume(raw) {
            if (handled) return
            const trimmed = String(raw || "").trim()
            if (!trimmed) return
            handled = true
            try {
                manager._applyPayload(JSON.parse(trimmed))
            } catch (e) {
                manager.lastError = true
                manager.lastMessage = manager.tr("profiles.invalidResponse", null, "Réponse invalide du gestionnaire de profils.")
                manager.operationFinished(manager.busyAction, false, manager.lastMessage)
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
                    manager.lastError = true
                    manager.lastMessage = manager.tr("profiles.managerError", { code: code }, "Erreur du gestionnaire de profils (code " + code + ").")
                    if (manager.busyAction === "transfer")
                        manager.transferCompleted(false, manager.lastMessage, [], ({}))
                    manager.operationFinished(manager.busyAction, false, manager.lastMessage)
                }
                manager.busyAction = ""
                manager._pendingStdin = ""
                if (manager._queued) {
                    const next = manager._queued
                    manager._queued = null
                    manager._run(next.action, next.subArgs, next.isSwitchLike, next.needsFlush, next.stdinLine)
                }
            })
        }
    }

    Process {
        id: inspector
        property bool handled: false
        property string lastRaw: ""

        function consume(raw) {
            if (handled) return
            const trimmed = String(raw || "").trim()
            if (!trimmed) return
            handled = true
            try {
                const payload = JSON.parse(trimmed)
                if (payload && payload.ok && payload.inventory)
                    manager.profileInspected(String(payload.profileId || manager._inspectingId), payload.inventory)
            } catch (e) {}
        }

        stdout: SplitParser {
            onRead: data => {
                inspector.lastRaw = data
                inspector.consume(data)
            }
        }

        onExited: () => {
            Qt.callLater(function() {
                if (!inspector.handled && inspector.lastRaw) inspector.consume(inspector.lastRaw)
                manager._inspectingId = ""
                if (manager._inspectQueue.length > 0) {
                    const nextId = manager._inspectQueue[0]
                    manager._inspectQueue = manager._inspectQueue.slice(1)
                    manager._startInspect(nextId)
                }
            })
        }
    }

    Process {
        id: avatarPicker
        property string targetKey: ""
        command: ["python3", manager.imagePickerScriptPath]
        stdout: StdioCollector {
            onStreamFinished: {
                const key = avatarPicker.targetKey
                try {
                    const res = JSON.parse(text)
                    if (res && res.ok && typeof res.path === "string" && res.path.length > 0) {
                        manager.avatarPhotoPicked(key, true, res.path, "")
                    } else if (res && res.cancelled) {
                        manager.avatarPhotoPicked(key, false, "", "")
                    } else {
                        const msg = res && typeof res.message === "string" ? res.message : manager.tr("studio.profiles.avatarPickError", null, "Impossible de sélectionner cette image.")
                        manager.avatarPhotoPicked(key, false, "", msg)
                    }
                } catch (e) {
                    manager.avatarPhotoPicked(key, false, "", manager.tr("studio.profiles.avatarPickError", null, "Impossible de sélectionner cette image."))
                }
            }
        }
    }
}
