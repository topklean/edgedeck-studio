import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQml
import QtQuick
import QtQuick.Controls
import "core"
import "modules/audio" as Audio
import "widgets/MusicPlayer.js" as MusicPlayer
import "modules/twitch" as Twitch
import "modules/weather" as WeatherMod
import "studio"
import qs.plugins.devices.runtime as DevicePlugin
import qs.modules.streamdeck.runtime as StreamDeckPlugin
import qs.modules.camera.runtime as CameraPlugin

ShellRoot {
    id: root
    property string outputName: Quickshell.env("EDGE_OUTPUT") || "DP-3"
    property string studioOutput: Quickshell.env("EDGE_STUDIO_OUTPUT") || "DP-1"
    property string videosDir: Quickshell.env("EDGE_VIDEOS") || Quickshell.env("HOME")+"/Videos/EdgeDeck"
    property string configDir: Quickshell.env("EDGE_STUDIO_CONFIG") || Quickshell.env("HOME")+"/.config/edge-deck-studio"
    property alias i18n: i18nService
    I18n {
        id: i18nService
        configDir: root.configDir
        envLang: Quickshell.env("EDGE_LANG") || Quickshell.env("LC_ALL") || Quickshell.env("LC_MESSAGES") || Quickshell.env("LANG") || ""
        onEffectiveLocaleChanged: {
            if (typeof Quickshell.setTrayLocale === "function") Quickshell.setTrayLocale(effectiveLocale)
            if (tray && tray.running) tray.write("lang:" + effectiveLocale + "\n")
        }
    }
    property bool overviewOpen: false
    property bool studioOpen: Quickshell.env("EDGE_STUDIO_OPEN") === "1"
    property alias metrics: collectors.metrics
    property alias monitorCapabilities: collectors.monitorCapabilities
    property alias stream: collectors.stream
    property alias obs: collectors.obs
    property alias obsBusy: collectors.obsBusy
    property alias obsCommandError: collectors.obsCommandError
    property alias obsMacro: obsMacroRunner.state
    function switchObsScene(sceneName) { return collectors.switchObsScene(sceneName) }
    function setObsSceneItem(sceneName, sourceName, enabled) { return collectors.setObsSceneItem(sceneName, sourceName, enabled) }
    function setObsSourceFilter(sourceName, filterName, enabled) { return collectors.setObsSourceFilter(sourceName, filterName, enabled) }
    function toggleObsSourceFilter(sourceName, filterName) { return collectors.toggleObsSourceFilter(sourceName, filterName) }
    function sendObsAction(action, payload) { return collectors.sendObsAction(action, payload) }
    function requestObsPreviewFrame(sourceName, width) { return collectors.requestObsPreviewFrame(sourceName, width) }
    property alias obsScreenshotSource: collectors.obsScreenshotSource
    property alias obsScreenshotData: collectors.obsScreenshotData
    property alias obsScreenshotRevision: collectors.obsScreenshotRevision
    function runObsMacro(wid, steps) { return obsMacroRunner.run(wid, steps) }
    function cancelObsMacro() { return obsMacroRunner.cancel("") }
    function reconnectObs() { return collectors.reconnectObs() }
    property alias cpuHistory: collectors.cpuHistory
    property date now: new Date()
    property string chatStatus: i18nService.t("shell.chatConnecting", null, "Connexion au chat…")
    property string chatChannel: ""
    property alias chatModel: messages
    property alias twitchAccount: twitchAccountService
    TwitchAccount { id: twitchAccountService; i18n: i18nService }
    function twitchAccountIdFor(requestedId) {
        return twitchAccountService ? twitchAccountService.effectiveAccountId(requestedId) : ""
    }
    function twitchAccountInfoFor(requestedId) {
        return twitchAccountService ? twitchAccountService.effectiveAccount(requestedId) : null
    }
    function favoritesForAccount(requestedId) {
        const id = twitchAccountIdFor(requestedId)
        if (id) return twitchFavoritesService.forAccount(id)
        if (twitchAccountService && twitchAccountService.accountCount > 1) return null
        return twitchFavoritesService
    }
    function streamForAccount(requestedId) {
        const acct = twitchAccountInfoFor(requestedId)
        if (acct && acct.login) {
            const key = acct.login.toLowerCase()
            if (collectors.stream && collectors.stream.by_channel && collectors.stream.by_channel[key])
                return collectors.stream.by_channel[key]
            if (collectors.stream && (collectors.stream.status === "unconfigured" || collectors.stream.status === "loading" || collectors.stream.status === "error"))
                return collectors.stream
            return {status:"offline", channel:acct.login, message:i18nService.t("shell.noLiveStream", null, "Aucun live en cours.")}
        }
        if (twitchAccountService && twitchAccountService.accountCount > 1)
            return {status:"unselected", channel:"", message:i18nService.t("widget.twitch.selectAccount", null, "Sélectionne un compte Twitch dans Studio.")}
        return collectors.stream
    }
    function primaryChatAccountId() {
        return chatProc ? chatProc.accountId : ""
    }
    property alias obsAccount: obsAccountService
    ObsAccount { id: obsAccountService; i18n: i18nService }
    property alias youtubeAccount: youtubeAccountService
    YouTubeAccount { id: youtubeAccountService; i18n: i18nService }
    property alias twitchFavorites: twitchFavoritesService
    Twitch.TwitchFavoritesService { id: twitchFavoritesService; i18n: i18nService }
    ListModel { id: messages }
    QtObject {
        id: deckState
        property string editingDisplayOutput: ""
        property string editingStreamDeckSerial: ""
        property var autoGridApplied: ({})
    }
    readonly property var streamDeckRuntime: StreamDeckPlugin.StreamDeckRuntime.instance
    readonly property var cameraService: CameraPlugin.CameraService.instance
    DeckSecondaryStore {
        id: secondaryStores
        globalSource: dashboard
    }
    Connections {
        target: dashboard
        function onThemeIndexChanged() { secondaryStores.syncGlobals() }
        function onGlobalSettingsChanged() { secondaryStores.syncGlobals() }
        function onReadyChanged() { if (dashboard.ready) secondaryStores.syncGlobals() }
    }
    readonly property var globalDashboard: dashboard
    function profileGlobalStore() {
        return dashboard
    }
    function displayZoomPercent(name) {
        const primary = isPrimaryDisplay(name)
        const defZoom = primary ? 100 : 150
        if (!name || typeof name !== "string") return defZoom
        const displays = profileManager && profileManager.activeDisplays ? profileManager.activeDisplays : null
        if (displays && Object.prototype.hasOwnProperty.call(displays, name) && displays[name] && Number.isFinite(displays[name].zoomPercent))
            return Math.max(75, Math.min(200, Math.round(displays[name].zoomPercent / 5) * 5))
        return defZoom
    }
    function recommendedGridForScreen(screenObj, isPrimary, zoomPercent) {
        const w = screenObj && screenObj.width > 0 ? screenObj.width : 0
        const h = screenObj && screenObj.height > 0 ? screenObj.height : 0
        if (!(w > 0 && h > 0)) return {cols: 64, rows: 18}
        const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, Math.round(v)))
        const defZoom = isPrimary ? 100 : 150
        const z = Number.isFinite(zoomPercent) ? Math.max(75, Math.min(200, Math.round(zoomPercent / 5) * 5)) : defZoom
        const scale = z / 100
        if (isPrimary) {
            const baseCols = w >= h ? 64 : clamp(64 * w / h, 9, 64)
            const baseRows = w >= h ? clamp(64 * h / w, 9, 64) : 64
            return {cols: clamp(baseCols / scale, 9, 256), rows: clamp(baseRows / scale, 9, 256)}
        }
        return {cols: clamp((w / scale) / 20, 9, 256), rows: clamp((h / scale) / 20, 9, 256)}
    }
    function autoFitEmptyDisplayGrids() {
        if (!profileManager || !profileManager.activeProfileId || profileManager.busy) return
        const displays = profileManager.activeDisplays || ({})
        const counts = {}
        for (let s of Quickshell.screens) {
            if (!s || !s.name) continue
            counts[s.name] = (counts[s.name] || 0) + 1
        }
        for (let s of Quickshell.screens) {
            if (!s || !s.name || counts[s.name] !== 1) continue
            if (!(s.width > 0 && s.height > 0)) continue
            if (!Object.prototype.hasOwnProperty.call(displays, s.name)) continue
            const cfg = displays[s.name]
            if (!cfg || cfg.widgetCount > 0) continue
            const primary = isPrimaryDisplay(s.name)
            const liveStore = primary ? dashboard : secondaryStores.storeFor(s.name)
            if (liveStore && liveStore.ready && liveStore.widgets && liveStore.widgets.count > 0) continue
            const rec = recommendedGridForScreen(s, primary, displayZoomPercent(s.name))
            if (cfg.canvasCols === rec.cols && cfg.canvasRows === rec.rows) continue
            const key = profileManager.activeProfileId + "|" + s.name + "|" + rec.cols + "x" + rec.rows
            if (deckState.autoGridApplied[s.name] === key) continue
            deckState.autoGridApplied[s.name] = key
            setDisplayGrid(s.name, rec.cols, rec.rows)
            return
        }
    }
    function syncSecondaryStores() {
        if (!profileManager || !profileManager.activeProfileId) return
        const displays = profileManager.activeDisplays || ({})
        const names = Object.keys(displays)
        for (let i = 0; i < names.length; ++i) {
            const name = names[i]
            const cfg = displays[name]
            if (!cfg || !cfg.enabled || isPrimaryDisplay(name)) continue
            const p = displayLayoutPath(name)
            if (p) secondaryStores.ensureStore(name, p, true)
        }
        const edited = deckState.editingDisplayOutput
        if (edited && !isPrimaryDisplay(edited)) {
            const ep = displayLayoutPath(edited)
            if (ep) secondaryStores.ensureStore(edited, ep, true)
        }
        autoFitEmptyDisplayGrids()
    }
    function studioStore() {
        const edited = editingDisplay()
        if (!edited || isPrimaryDisplay(edited)) return dashboard
        const s = secondaryStores.storeFor(edited)
        return s || dashboard
    }
    function isPrimaryDisplay(name) {
        if (!name || typeof name !== "string") return true
        const displays = profileManager && profileManager.activeDisplays ? profileManager.activeDisplays : null
        if (displays && Object.prototype.hasOwnProperty.call(displays, name) && displays[name] && displays[name].primary === true)
            return true
        return name === root.outputName
    }
    function isDeckOutputEnabled(name) {
        if (!name || typeof name !== "string") return false
        const displays = profileManager && profileManager.activeDisplays ? profileManager.activeDisplays : null
        if (displays && Object.prototype.hasOwnProperty.call(displays, name))
            return !!(displays[name] && displays[name].enabled === true)
        return name === root.outputName
    }
    function isDisplayFullscreen(name) {
        if (!name || typeof name !== "string") return true
        const displays = profileManager && profileManager.activeDisplays ? profileManager.activeDisplays : null
        if (displays && Object.prototype.hasOwnProperty.call(displays, name) && displays[name] && typeof displays[name].fullscreen === "boolean")
            return displays[name].fullscreen
        return isPrimaryDisplay(name)
    }
    function displayLayoutPath(name) {
        if (!profileManager) return ""
        return profileManager.displayDashboardPath(name, isPrimaryDisplay(name))
    }
    function editingDisplay() {
        return deckState.editingStreamDeckSerial ? ("sd:" + deckState.editingStreamDeckSerial) : (deckState.editingDisplayOutput || root.outputName)
    }
    function editingStreamDeckSerial() {
        const s = deckState.editingStreamDeckSerial
        if (!s) return ""
        const sd = StreamDeckPlugin.StreamDeckRuntime.instance
        if (!sd || typeof sd.activeDevices !== "function") return ""
        const active = sd.activeDevices()
        return active.some(d => d && d.serial === s) ? s : ""
    }
    function displayLabel(name) {
        const clean = typeof name === "string" ? name.trim() : ""
        if (!clean) return ""
        const displays = profileManager && profileManager.activeDisplays ? profileManager.activeDisplays : null
        if (displays && Object.prototype.hasOwnProperty.call(displays, clean) && displays[clean] && typeof displays[clean].label === "string") {
            const lbl = displays[clean].label.trim()
            if (lbl.length > 0) return lbl
        }
        return clean
    }
    function activeDeckDisplayList() {
        profileManager.revision
        const sdRt = StreamDeckPlugin.StreamDeckRuntime.instance
        if (sdRt) { sdRt.configRevision; sdRt.physicalDevices }
        const counts = {}
        for (let s of Quickshell.screens) {
            if (!s || !s.name) continue
            counts[s.name] = (counts[s.name] || 0) + 1
        }
        const displays = profileManager && profileManager.activeDisplays ? profileManager.activeDisplays : ({})
        const out = []
        const seen = {}
        const addScreen = (name, screenObj) => {
            if (!name || seen[name]) return
            seen[name] = true
            const cfg = displays && Object.prototype.hasOwnProperty.call(displays, name) ? displays[name] : null
            const primary = root.isPrimaryDisplay(name)
            const rec = root.recommendedGridForScreen(screenObj, primary, root.displayZoomPercent(name))
            out.push({
                name: name,
                label: root.displayLabel(name),
                model: screenObj && screenObj.model ? String(screenObj.model) : "",
                primary: primary,
                fullscreen: root.isDisplayFullscreen(name),
                pixelWidth: screenObj && Number(screenObj.width) > 0 ? Math.round(Number(screenObj.width)) : 0,
                pixelHeight: screenObj && Number(screenObj.height) > 0 ? Math.round(Number(screenObj.height)) : 0,
                canvasCols: cfg && Number.isInteger(cfg.canvasCols) ? cfg.canvasCols : rec.cols,
                canvasRows: cfg && Number.isInteger(cfg.canvasRows) ? cfg.canvasRows : rec.rows
            })
        }
        for (let s of Quickshell.screens) {
            if (!s || !s.name || counts[s.name] !== 1) continue
            if (root.isDeckOutputEnabled(s.name)) addScreen(s.name, s)
        }
        const curEdit = editingDisplay()
        if (curEdit && !curEdit.startsWith("sd:") && !seen[curEdit]) {
            let match = null
            for (let s of Quickshell.screens) if (s && s.name === curEdit) { match = s; break }
            addScreen(curEdit, match)
        }
        if (sdRt && typeof sdRt.activeDevices === "function") {
            const sds = sdRt.activeDevices()
            for (let j = 0; j < sds.length; ++j) {
                const sd = sds[j]
                if (!sd || !sd.serial) continue
                const key = "sd:" + sd.serial
                if (seen[key]) continue
                seen[key] = true
                out.push({
                    name: key,
                    serial: sd.serial,
                    deviceKind: "streamdeck",
                    sdModel: sd.model || "mk2",
                    keys: sd.keys || ((sd.cols || 5) * (sd.rows || 3)),
                    dials: sd.dials || 0,
                    connected: !!sd.connected,
                    virtual: !!sd.virtual,
                    label: sd.label || sd.name,
                    model: sd.name || "Stream Deck",
                    primary: false,
                    fullscreen: true,
                    canvasCols: sd.cols,
                    canvasRows: sd.rows
                })
            }
        }
        return out
    }
    function setDisplayDeckEnabled(name, enabled, cols, rows) {
        const clean = typeof name === "string" ? name.trim() : ""
        if (!clean || !profileManager) return false
        if (enabled) {
            let count = 0
            for (let s of Quickshell.screens) if (s && s.name === clean) count++
            if (count !== 1) return false
        }
        return profileManager.setDisplayDeck(clean, !!enabled, isPrimaryDisplay(clean), cols, rows)
    }
    function setDisplayFullscreen(name, fullscreen, cols, rows) {
        const clean = typeof name === "string" ? name.trim() : ""
        if (!clean || !profileManager) return false
        return profileManager.setDisplayFullscreen(clean, !!fullscreen, isPrimaryDisplay(clean), cols, rows)
    }
    function setDisplayGrid(name, cols, rows) {
        const clean = typeof name === "string" ? name.trim() : ""
        if (!clean || !profileManager) return false
        const primary = isPrimaryDisplay(clean)
        const targetStore = primary ? dashboard : secondaryStores.storeFor(clean)
        if (targetStore && targetStore.ready) {
            if (typeof targetStore.setCanvasGrid === "function")
                targetStore.setCanvasGrid(cols, rows)
            targetStore.flushToDisk()
        }
        return profileManager.setDisplayGrid(clean, primary, cols, rows)
    }
    function setDisplayZoom(name, zoomPercent, cols, rows) {
        const clean = typeof name === "string" ? name.trim() : ""
        if (!clean || !profileManager) return false
        const primary = isPrimaryDisplay(clean)
        const targetStore = primary ? dashboard : secondaryStores.storeFor(clean)
        if (targetStore && targetStore.ready) {
            if (typeof targetStore.setCanvasGrid === "function")
                targetStore.setCanvasGrid(cols, rows)
            targetStore.flushToDisk()
        }
        return profileManager.setDisplayZoom(clean, zoomPercent, primary, cols, rows)
    }
    function setDisplayLabel(name, label, cols, rows) {
        const clean = typeof name === "string" ? name.trim() : ""
        if (!clean || !profileManager) return false
        return profileManager.setDisplayLabel(clean, String(label || ""), isPrimaryDisplay(clean), cols, rows)
    }
    function editDisplayInStudio(name, cols, rows) {
        const clean = typeof name === "string" ? name.trim() : ""
        if (!clean) return false
        if (clean.startsWith("sd:")) {
            const serial = clean.slice(3)
            if (!serial) return false
            deckState.editingStreamDeckSerial = serial
            return true
        }
        deckState.editingStreamDeckSerial = ""
        if (!profileManager) return false
        const primary = isPrimaryDisplay(clean)
        if (primary) {
            deckState.editingDisplayOutput = ""
            return true
        }
        const existing = secondaryStores.storeFor(clean)
        const expectedPath = displayLayoutPath(clean)
        if (existing && expectedPath && existing.configPath === expectedPath) {
            deckState.editingDisplayOutput = clean
            return true
        }
        return profileManager.ensureDisplayLayout(clean, false, cols, rows)
    }
    property var targets: {
        profileManager.revision
        const counts = {}
        for (let s of Quickshell.screens) {
            if (!s || !s.name) continue
            counts[s.name] = (counts[s.name] || 0) + 1
        }
        const a = []
        for (let s of Quickshell.screens) {
            if (!s || !s.name || counts[s.name] !== 1) continue
            if (root.isDeckOutputEnabled(s.name)) a.push(s)
        }
        return a
    }
    onTargetsChanged: autoFitEmptyDisplayGrids()
    function openStudioFromDeck(fromOutput) {
        overviewOpen = false
        // If no screen is free from a WlrLayer.Top fullscreen Deck, drop the caller to windowed mode so Studio is always visible.
        if (!editorScreen && fromOutput && isDeckOutputEnabled(fromOutput) && isDisplayFullscreen(fromOutput)) {
            const targetStore = isPrimaryDisplay(fromOutput) ? dashboard : secondaryStores.storeFor(fromOutput)
            setDisplayFullscreen(fromOutput, false, targetStore ? targetStore.canvasCols : 64, targetStore ? targetStore.canvasRows : 18)
        }
        studioOpen = true
    }
    property var editorScreen: {
        const blocksStudio = name => (name === root.outputName && (typeof root.isDisplayFullscreen !== "function" || root.isDisplayFullscreen(name)))
            || (typeof root.isDeckOutputEnabled === "function" && root.isDeckOutputEnabled(name) && typeof root.isDisplayFullscreen === "function" && root.isDisplayFullscreen(name))
        let fallback=null;for(let s of Quickshell.screens){if(blocksStudio(s.name))continue;if(s.name===root.studioOutput)return s;if(!fallback)fallback=s}return fallback
    }
    function fullscreenDeckOutputs() {
        const out = []
        const seen = {}
        for (let s of Quickshell.screens) {
            if (!s || !s.name || seen[s.name]) continue
            const isDeckFs = (s.name === root.outputName && isDisplayFullscreen(s.name))
                || (isDeckOutputEnabled(s.name) && isDisplayFullscreen(s.name))
            if (isDeckFs) {
                seen[s.name] = true
                out.push(s.name)
            }
        }
        return out
    }
    function preferredLaunchOutput() {
        if (editorScreen && editorScreen.name) return editorScreen.name
        const avoid = fullscreenDeckOutputs()
        for (let s of Quickshell.screens) {
            if (s && s.name && avoid.indexOf(s.name) === -1) return s.name
        }
        return ""
    }
    // Compatibility facade: consumers keep the same node objects and key function.
    Audio.AudioService { id: audioService; coreDaemon: coreDaemonClient }
    property alias audioNodes: audioService.audioNodes
    property alias audioPeakBroker: audioService.peakBroker
    Audio.AudioRoutingService {
        id: audioRoutingService
        i18n: i18nService
        widgetModel: dashboard.widgets
        widgetRevision: dashboard.revision
        extraStores: secondaryStores.stores
        extraRevision: secondaryStores.revision
        routeStore: dashboard
    }
    property alias audioRouting: audioRoutingService
    function audioKey(node) { return audioService.audioKey(node) }
    property alias profiles: profileManager
    ProfileManager {
        id: profileManager
        i18n: i18nService
        fileBrowser: fileBrowserService
        rootDir: root.configDir
        onAboutToFlushActiveProfile: { dashboard.flushToDisk(); secondaryStores.flushAll(); musicPlayerService.flushSessionState(); StreamDeckPlugin.StreamDeckRuntime.instance.flushConfig(); CameraPlugin.CameraService.instance.flushConfig() }
        onAboutToSwitchProfile: { dashboard.flushToDisk(); secondaryStores.flushAll(); musicPlayerService.flushSessionState(); StreamDeckPlugin.StreamDeckRuntime.instance.flushConfig(); CameraPlugin.CameraService.instance.flushConfig() }
        onProfileDeleted: deletedDashboardPath => dashboard.forgetHistoryForPath(deletedDashboardPath)
        onProfileActivated: (profileId, profileDir, dashboardPath, initialLoad) => {
            deckState.editingDisplayOutput = ""
            deckState.editingStreamDeckSerial = ""
            deckState.autoGridApplied = ({})
            secondaryStores.clearAll()
            root.applyActivatedProfile(profileId, profileDir, dashboardPath, initialLoad)
            root.syncSecondaryStores()
        }
        onActiveProfileMutated: (layoutChanged, accountsChanged, playlistsChanged, message) => { root.applyActiveProfileMutation(layoutChanged, accountsChanged, playlistsChanged, message) }
        onDisplayLayoutReady: (output, path, primary) => {
            if (primary) {
                deckState.editingDisplayOutput = ""
            } else {
                secondaryStores.ensureStore(output, path, true)
                deckState.editingDisplayOutput = output
            }
        }
        onDisplayGridUpdated: (output, path, primary) => {
            if (primary) {
                if (dashboard && path && dashboard.configPath === path) {
                    const cfg = profileManager.activeDisplays && profileManager.activeDisplays[output]
                    if (cfg && (dashboard.canvasCols !== cfg.canvasCols || dashboard.canvasRows !== cfg.canvasRows))
                        dashboard.reloadFromPath(path)
                }
            } else {
                const s = secondaryStores.storeFor(output)
                const cfg = profileManager.activeDisplays && profileManager.activeDisplays[output]
                if (s && path && (!cfg || s.canvasCols !== cfg.canvasCols || s.canvasRows !== cfg.canvasRows))
                    secondaryStores.reloadOutput(output, path, true)
            }
        }
        onRevisionChanged: root.syncSecondaryStores()
    }
    function applyActiveProfileMutation(layoutChanged, accountsChanged, playlistsChanged, message) {
        if (layoutChanged && profileManager.activeDashboardPath) {
            dashboard.reloadFromPath(profileManager.activeDashboardPath)
        }
        if (accountsChanged) {
            if (chatProc) {
                chatProc.running = false
                chatProc.accountId = ""
                messages.clear()
                root.chatChannel = ""
                root.chatStatus = "Connexion au chat…"
            }
            twitchFavoritesService.reloadAllForProfile()
            twitchAccountService.refresh()
            obsAccountService.refresh()
            youtubeAccountService.refresh()
            collectors.restartProfileCollectors()
            Qt.callLater(root.syncOwnChat)
        }
        if (playlistsChanged) dashboard.notifyMusicLibraryChanged()
        if (message) dashboard.status = message
    }
    function applyActivatedProfile(profileId, profileDir, dashboardPath, initialLoad) {
        weatherSvc.profileDir = profileDir || ""
        fileBrowserService.profileDir = profileDir || ""
        if (streamDeckRuntime) streamDeckRuntime.profileDir = profileDir || ""
        dashboard.allowEmptyPages = false
        dashboard.reloadFromPath(dashboardPath)
        if (profileManager.lastMessage) dashboard.status = profileManager.lastMessage
        if (!initialLoad) {
            root.overviewOpen = false
            if (chatProc) {
                chatProc.running = false
                chatProc.accountId = ""
                messages.clear()
                root.chatChannel = ""
                root.chatStatus = "Connexion au chat…"
            }
            twitchFavoritesService.reloadAllForProfile()
            musicPlayerService.reloadForProfile()
            StreamDeckPlugin.StreamDeckRuntime.instance.reloadForProfile()
            CameraPlugin.CameraService.instance.reloadForProfile()
            dashboard.notifyMusicLibraryChanged()
        }
        twitchAccountService.refresh()
        obsAccountService.refresh()
        youtubeAccountService.refresh()
        collectors.restartProfileCollectors()
        Qt.callLater(root.syncOwnChat)
    }
    DashboardStore { id: dashboard; i18n: i18nService; configPath: "" }
    DashboardRequirements { id: requirements; store: dashboard; extraStores: secondaryStores.stores; extraRevision: secondaryStores.revision }
    function needs(kinds) { return requirements.needs(kinds) }
    readonly property bool needsSystem: requirements.needsSystem
    readonly property bool needsMedia: requirements.needsMedia
    property alias mediaService: media
    MediaService { id: media; enabledMedia: root.needsMedia }
    property alias weatherService: weatherSvc
    WeatherMod.WeatherService { id: weatherSvc; coreDaemon: coreDaemonClient }
    property alias fileBrowser: fileBrowserService
    FileBrowserService { id: fileBrowserService; i18n: i18nService; coreDaemon: coreDaemonClient }
    property alias coreDaemon: coreDaemonClient
    CoreDaemonClient {
        id: coreDaemonClient
        onReadyChanged: if (ready) root.syncOwnChat()
        onCoreEvent: (eventName, data) => {
            if (eventName === "deck.command" && data) {
                const act = String(data.action || "")
                if (act === "prev") dashboard.nextPage(-1)
                else if (act === "next") dashboard.nextPage(1)
                else if (act === "overview") root.overviewOpen = !root.overviewOpen
                else if (act === "toggle_studio") root.studioOpen = !root.studioOpen
                else if (act === "page" && typeof data.pageId === "string" && data.pageId.length > 0) dashboard.choosePage(data.pageId)
            } else if (eventName === "twitch.chat.message" && data && root.chatChannel && String(data.channel || "").toLowerCase() === root.chatChannel.toLowerCase()) {
                const tsVal = Number(data.ts)
                const msgDate = (Number.isFinite(tsVal) && tsVal > 1000000000000) ? new Date(tsVal) : new Date()
                const hh = String(msgDate.getHours()).padStart(2, "0")
                const mm = String(msgDate.getMinutes()).padStart(2, "0")
                const noticeType = String(data.noticeType || "")
                messages.append({
                    messageId: String(data.messageId || ""),
                    replySender: String(data.replySender || ""),
                    sender: String(data.user || (noticeType ? "" : "viewer")),
                    body: String(data.text || ""),
                    stamp: hh + ":" + mm,
                    nameColor: String(data.color || "#b7a0ff"),
                    noticeType: noticeType,
                    systemMessage: String(data.systemMessage || ""),
                    noticeColor: String(data.noticeColor || ""),
                    fragmentsJson: JSON.stringify(Array.isArray(data.fragments) ? data.fragments : []),
                    badgesJson: JSON.stringify(Array.isArray(data.badges) ? data.badges : [])
                })
                if (messages.count > 100) messages.remove(0)
            } else if (eventName === "twitch.chat.status" && data && root.chatChannel) {
                root.chatStatus = (data.connected === true && !data.lastError)
                    ? ("#" + root.chatChannel)
                    : (data.lastError ? ("#" + root.chatChannel + " • " + String(data.lastError)) : i18nService.t("shell.chatConnecting", null, "Connexion au chat…"))
            }
        }
    }
    property alias musicService: musicPlayerService
    MusicService {
        id: musicPlayerService
        coreDaemon: coreDaemonClient
        i18n: i18nService
        fileBrowser: fileBrowserService
        readonly property var _activeMeta: {
            dashboard.revision
            secondaryStores.revision
            const allStores = [dashboard].concat(secondaryStores.stores || [])
            let firstAny = null
            let onActive = null
            for (let k = 0; k < allStores.length; ++k) {
                const s = allStores[k]
                if (!s || !s.widgets) continue
                const curPid = s.currentPage
                for (let i = 0; i < s.widgets.count; i++) {
                    const w = s.widgets.get(i)
                    if (!w || w.kind !== "music_player") continue
                    if (!firstAny) firstAny = { wid: w.wid, path: w.path || "", owner: s }
                    if (w.pid === curPid && !onActive) onActive = { wid: w.wid, path: w.path || "", owner: s }
                }
            }
            return onActive || firstAny || { wid: "", path: "", owner: dashboard }
        }
        readonly property bool _anyOnCurrentPage: {
            dashboard.revision
            secondaryStores.revision
            const allStores = [dashboard].concat(secondaryStores.stores || [])
            for (let k = 0; k < allStores.length; ++k) {
                const s = allStores[k]
                if (!s || !s.widgets) continue
                const curPid = s.currentPage
                for (let i = 0; i < s.widgets.count; i++) {
                    const w = s.widgets.get(i)
                    if (w && w.kind === "music_player" && w.pid === curPid) return true
                }
            }
            return false
        }
        readonly property var _activePrefs: {
            dashboard.revision
            secondaryStores.revision
            const wid = _activeMeta.wid
            const owner = _activeMeta.owner || dashboard
            return wid ? JSON.parse(MusicPlayer.effective(owner, wid)) : JSON.parse(MusicPlayer.preferences("{}"))
        }
        audioRouting: audioRoutingService
        enabled: root.needs(["music_player"]) || StreamDeckPlugin.StreamDeckRuntime.instance.needsMusic
        activeWidgetId: _activeMeta.wid
        fallbackFolderPath: _activeMeta.path
        resumeSession: _activePrefs.resumeSession
        continueOffPage: _activePrefs.continueOffPage
        volumeNormEnabled: _activePrefs.volumeNormEnabled
        volumeNormMode: _activePrefs.volumeNormMode
        volumeNormTargetLufs: _activePrefs.volumeNormTargetLufs
        defaultShuffle: _activePrefs.shuffle
        defaultRepeatMode: _activePrefs.repeatMode
        anyWidgetActivePage: _anyOnCurrentPage
        externalActivePlaylist: _activePrefs.activePlaylist
        libraryRevision: dashboard.musicLibraryRevision
        onLibraryChanged: dashboard.notifyMusicLibraryChanged()
    }
    readonly property bool needsTwitch: requirements.needsTwitch
    readonly property bool needsObs: requirements.needsObs
    readonly property bool obsActive: needsObs || StreamDeckPlugin.StreamDeckRuntime.instance.needsObs || !!(obsAccountService.info && obsAccountService.info.configured === true)
    readonly property bool needsChat: requirements.needsChat
    Timer { interval:1000; repeat:true; running:true; onTriggered:root.now=new Date() }
    readonly property var _monitorTargetLists: {
        dashboard.revision
        secondaryStores.revision
        const pings = []
        const dns = []
        const seenP = {}
        const seenD = {}
        const scan = function(st) {
            if (!st || !st.widgets) return
            for (let i = 0; i < st.widgets.count; ++i) {
                const w = st.widgets.get(i)
                if (!w || !w.monitorSource) continue
                const tgt = String(w.monitorSource).trim()
                if (!tgt) continue
                if ((w.kind === "ping" || w.kind === "jitter" || w.kind === "packet_loss") && !seenP[tgt] && pings.length < 8) {
                    seenP[tgt] = true; pings.push(tgt)
                } else if (w.kind === "dns_latency" && !seenD[tgt] && dns.length < 8) {
                    seenD[tgt] = true; dns.push(tgt)
                }
            }
        }
        scan(dashboard)
        const extras = secondaryStores && Array.isArray(secondaryStores.stores) ? secondaryStores.stores : []
        for (let s = 0; s < extras.length; ++s) scan(extras[s])
        return { ping: pings, dns: dns }
    }
    DashboardCollectors {
        id: collectors
        i18n: i18nService
        coreDaemon: coreDaemonClient
        needsSystem: root.needsSystem
        needsTwitch: root.needsTwitch
        needsObs: root.obsActive
        pingTargets: root._monitorTargetLists.ping
        dnsTargets: root._monitorTargetLists.dns
    }
    ObsMacroRunner {
        id: obsMacroRunner
        i18n: i18nService
        obsCollectors: collectors
    }
    Process {
        id:chatProc
        property string accountId: ""
        command:["python3","-u",Quickshell.shellDir+"/backend/chat.py"]
        stdout:SplitParser { onRead:line=>{
            if(root.twitchAccount.changing)return; try{let d=JSON.parse(line);if(d.type==="status"){root.chatStatus=d.message;if(d.channel&&d.channel!==root.chatChannel){messages.clear();root.chatChannel=d.channel}}
            else if(d.type==="message"){messages.append({messageId:d.message_id||"",replySender:d.reply_sender||"",sender:d.sender,body:d.body,stamp:d.stamp,nameColor:d.color||"#b7a0ff",noticeType:d.notice_type||"",systemMessage:d.system_message||"",noticeColor:d.notice_color||"",fragmentsJson:JSON.stringify(d.fragments||[]),badgesJson:JSON.stringify(d.badges||[])});if(messages.count>100)messages.remove(0)}}catch(e){console.warn("EdgeDeck: invalid chat sample")}
        } }
        onExited:(code,status)=>{if(code!==0)root.chatStatus=i18nService.t("shell.chatStoppedOAuth", null, "Chat arrêté • vérifier l'autorisation OAuth")}
    }
    // Do not repeatedly restart chat on permanent authorization failures.
    function syncOwnChat() {
        if (!chatProc) return
        if (twitchAccount.changing) { chatProc.running = false; messages.clear(); root.chatStatus = i18nService.t("shell.accountSwitching", null, "Changement de compte…") }
        else {
            const useCoreChat = !!(coreDaemonClient && coreDaemonClient.ready && Quickshell.env("EDGE_LEGACY_CHAT") !== "1")
            if (useCoreChat) {
                if (chatProc.running) chatProc.running = false
                const primaryAcc = twitchAccount.accounts && twitchAccount.accounts.length > 0 ? twitchAccount.accounts[0] : null
                const login = primaryAcc ? String(primaryAcc.login || "").toLowerCase() : ""
                if (needsChat && login) {
                    if (root.chatChannel !== login) {
                        const prev = root.chatChannel
                        messages.clear()
                        root.chatChannel = login
                        root.chatStatus = i18nService.t("shell.chatConnecting", null, "Connexion au chat…")
                        if (prev) coreDaemonClient.rpcCall("twitch.chat.disconnect", { channel: prev }, function() {})
                        const primaryId = primaryAcc && primaryAcc.user_id ? String(primaryAcc.user_id) : ""
                        coreDaemonClient.rpcCall("twitch.chat.connect", { channel: login, accountId: primaryId }, function(r) {
                            const res = r && r.result ? r.result : r
                            if (res && res.ok && res.connected && root.chatChannel === login) root.chatStatus = "#" + login
                        })
                    }
                } else if (!needsChat && root.chatChannel) {
                    const prev = root.chatChannel
                    root.chatChannel = ""
                    coreDaemonClient.rpcCall("twitch.chat.disconnect", { channel: prev }, function() {})
                }
                return
            }
            const primaryId = twitchAccount.accounts && twitchAccount.accounts.length > 0 ? twitchAccount.accounts[0].user_id : ""
            if (chatProc.accountId !== primaryId) {
                chatProc.running = false
                messages.clear()
                root.chatChannel = ""
                chatProc.accountId = primaryId
                chatProc.command = primaryId
                    ? ["python3", "-u", Quickshell.shellDir + "/backend/chat.py", "--account", primaryId]
                    : ["python3", "-u", Quickshell.shellDir + "/backend/chat.py"]
            }
            chatProc.running = needsChat
        }
    }
    onNeedsChatChanged: syncOwnChat()
    Connections {
        target: root.twitchAccount
        function onChangingChanged() { root.syncOwnChat() }
        function onRevisionChanged() { if (!root.twitchAccount.changing) root.syncOwnChat() }
    }
    function handleTrayCommand(line) {
        if (line === "toggle_studio") root.studioOpen = !root.studioOpen
        else if (line === "studio") root.studioOpen = true
        else if (line === "hide") root.studioOpen = false
        else if (line === "overview") root.overviewOpen = !root.overviewOpen
        else if (line === "prev") dashboard.nextPage(-1)
        else if (line === "next") dashboard.nextPage(1)
        else if (line === "quit") {
            CameraPlugin.CameraService.instance.shutdown()
            StreamDeckPlugin.StreamDeckRuntime.instance.shutdown()
            secondaryStores.flushAll()
            dashboard.save()
            Qt.quit()
        }
        else if (line === "notray") {
            console.warn("EdgeDeck: hôte tray indisponible")
            root.studioOpen = true
        }
    }
    Connections {
        target: Quickshell
        enabled: !!Quickshell.nativeTrayAvailable
        function onTrayAction(action) { root.handleTrayCommand(action) }
    }
    Process {
        id:tray; command:["python3","-u",Quickshell.shellDir+"/backend/tray.py","--lang",i18nService.effectiveLocale]
        stdinEnabled:true
        running: !Quickshell.nativeTrayAvailable
        stdout:SplitParser { onRead:line=> root.handleTrayCommand(line) }
        onExited:(code,status)=>{if(code!==0){console.warn("EdgeDeck: tray indisponible; configuration ouverte");root.studioOpen=true}}
    }
    IpcHandler {
        target:"edgedeck"
        function studio():void { root.studioOpen=true }
        function overview():void { root.overviewOpen=!root.overviewOpen }
        function hide():void { root.studioOpen=false }
        function next():void { dashboard.nextPage(1) }
        function previous():void { dashboard.nextPage(-1) }
        function quit():void { CameraPlugin.CameraService.instance.shutdown();StreamDeckPlugin.StreamDeckRuntime.instance.shutdown();musicPlayerService.flushSessionState();secondaryStores.flushAll();dashboard.save();Qt.quit() }
        function audioOutputs():string { return audioRoutingService.snapshot() }
        function audioRoute(playerTarget:string, deviceId:string):string { return audioRoutingService.setRoute(playerTarget, deviceId) }
        function audioReset(playerTarget:string):string { return audioRoutingService.setRoute(playerTarget, "") }
    }
    Component.onCompleted:{
        if (typeof Quickshell.setTrayLocale === "function") Quickshell.setTrayLocale(i18nService.effectiveLocale)
        DevicePlugin.DeviceRuntime.instance.startup()
        CameraPlugin.CameraService.instance.startup(root)
        StreamDeckPlugin.StreamDeckRuntime.instance.startup(root)
        for(let s of Quickshell.screens)console.log("EdgeDeck écran:",s.name,s.model,s.width,s.height)
        if(targets.length<1){console.warn("EdgeDeck: écran cible absent; vérifier EDGE_OUTPUT");studioOpen=true}
        collectors.checkCollectors()
        if(needsChat)syncOwnChat()
    }
    Timer {
        id: studioMemoryTrimTimer
        interval: 400
        repeat: false
        onTriggered: {
            if (!root.studioOpen) {
                gc()
                if (typeof Quickshell.trimMemory === "function") Quickshell.trimMemory()
            }
        }
    }
    onStudioOpenChanged: {
        if (!studioOpen) {
            if (dashboard) {
                dashboard.clearTwitchToolbarPreview()
                dashboard.clearMonitorSimulationPreview()
            }
            studioMemoryTrimTimer.restart()
        } else {
            studioMemoryTrimTimer.stop()
        }
    }
    Instantiator {
        id: studioInstantiator
        active: root.studioOpen
        model: 1
        delegate: StudioWindow {
            store: root.studioStore()
            service: root
            screen: root.editorScreen
            visible: true
            onHideRequested: root.studioOpen = false
            onClosed: root.studioOpen = false
        }
    }
    Variants {
        model: root.targets.filter(s => root.isDisplayFullscreen(s.name))
        PanelWindow {
            id: panel
            required property var modelData
            screen: modelData
            readonly property string deckOutputName: modelData ? modelData.name : ""
            readonly property bool isPrimary: root.isPrimaryDisplay(deckOutputName)
            readonly property var deckStore: isPrimary ? dashboard : secondaryStores.storeFor(deckOutputName)
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            color: panel.deckStore ? panel.deckStore.theme.bg : dashboard.theme.bg
            Loader {
                anchors.fill: parent
                active: !!panel.deckStore
                sourceComponent: DeckCanvas {
                    service: root
                    deckStore: panel.deckStore
                    deckOutputName: panel.deckOutputName
                    windowedMode: false
                }
            }
        }
    }
    Variants {
        model: root.targets.filter(s => !root.isDisplayFullscreen(s.name))
        FloatingWindow {
            id: windowedDeck
            required property var modelData
            screen: modelData
            property bool tearingDown: false
            readonly property string deckOutputName: modelData ? modelData.name : ""
            readonly property bool isPrimary: root.isPrimaryDisplay(deckOutputName)
            readonly property var deckStore: isPrimary ? dashboard : secondaryStores.storeFor(deckOutputName)
            readonly property real displayZoomFactor: root.displayZoomPercent(deckOutputName) / 100
            readonly property real idealW: (deckStore ? deckStore.canvasCols : 64) * 20 * displayZoomFactor
            readonly property real idealH: (deckStore ? deckStore.canvasRows : 18) * 20 * displayZoomFactor
            readonly property real maxInitW: modelData && modelData.width > 0 ? Math.max(480, Math.round(modelData.width * 0.82)) : 1280
            readonly property real maxInitH: modelData && modelData.height > 0 ? Math.max(240, Math.round(modelData.height * 0.82)) : 720
            readonly property real initScale: Math.min(1, maxInitW / Math.max(1, idealW), maxInitH / Math.max(1, idealH))
            title: "EdgeDeck · " + (root.displayLabel(deckOutputName) || deckOutputName || "Deck")
            implicitWidth: Math.max(360, Math.round(idealW * initScale))
            implicitHeight: Math.max(180, Math.round(idealH * initScale))
            minimumSize: Qt.size(320, 160)
            color: windowedDeck.deckStore ? windowedDeck.deckStore.theme.bg : dashboard.theme.bg
            visible: true
            Component.onDestruction: tearingDown = true
            onClosed: {
                if (!tearingDown && deckOutputName && root.isDeckOutputEnabled(deckOutputName) && !root.isDisplayFullscreen(deckOutputName)) {
                    const cols = deckStore ? deckStore.canvasCols : 64
                    const rows = deckStore ? deckStore.canvasRows : 18
                    root.setDisplayDeckEnabled(deckOutputName, false, cols, rows)
                }
            }
            Loader {
                anchors.fill: parent
                active: !!windowedDeck.deckStore
                sourceComponent: DeckCanvas {
                    service: root
                    deckStore: windowedDeck.deckStore
                    deckOutputName: windowedDeck.deckOutputName
                    windowedMode: true
                }
            }
        }
    }
}
