import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "core"
import "modules/audio" as Audio
import "modules/audio/waveform/Waveform.js" as Waveform
import "widgets/ObsScene.js" as ObsScene
import "widgets/ObsSceneGrid.js" as ObsSceneGrid
import "widgets/ObsSource.js" as ObsSource
import "widgets/ObsFilter.js" as ObsFilter
import "widgets/ObsMacro.js" as ObsMacro
import "widgets/GroupFrame.js" as GroupFrame
import "widgets/MusicPlayer.js" as MusicPlayer
import "modules/twitch" as Twitch
import "core/Swipe.js" as SwipeLogic
import "core/Overview.js" as OverviewLogic
import "core/Drawer.js" as DrawerLogic
import "studio"
import qs.plugins.devices.runtime as DevicePlugin
import "widgets"

ShellRoot {
    id: root
    property string outputName: Quickshell.env("EDGE_OUTPUT") || "DP-3"
    property string studioOutput: Quickshell.env("EDGE_STUDIO_OUTPUT") || "DP-1"
    function defaultDeckOutput() { return Quickshell.env("EDGE_OUTPUT") || "DP-3" }
    function setDeckOutput(name) {
        const clean = typeof name === "string" ? name.trim() : ""
        if (!clean) {
            outputName = defaultDeckOutput()
            return true
        }
        const matches = []
        for (let s of Quickshell.screens)
            if (s && s.name === clean) matches.push(s)
        if (matches.length !== 1) return false
        outputName = clean
        return true
    }
    property string videosDir: Quickshell.env("EDGE_VIDEOS") || Quickshell.env("HOME")+"/Videos/EdgeDeck"
    property string configDir: Quickshell.env("EDGE_STUDIO_CONFIG") || Quickshell.env("HOME")+"/.config/edge-deck-studio"
    property bool overviewOpen: false
    property bool studioOpen: Quickshell.env("EDGE_STUDIO_OPEN") === "1"
    property alias metrics: collectors.metrics
    property alias stream: collectors.stream
    property alias obs: collectors.obs
    property alias obsBusy: collectors.obsBusy
    property alias obsCommandError: collectors.obsCommandError
    property alias obsMacro: obsMacroRunner.state
    function switchObsScene(sceneName) { return collectors.switchObsScene(sceneName) }
    function setObsSceneItem(sceneName, sourceName, enabled) { return collectors.setObsSceneItem(sceneName, sourceName, enabled) }
    function setObsSourceFilter(sourceName, filterName, enabled) { return collectors.setObsSourceFilter(sourceName, filterName, enabled) }
    function toggleObsSourceFilter(sourceName, filterName) { return collectors.toggleObsSourceFilter(sourceName, filterName) }
    function runObsMacro(wid, steps) { return obsMacroRunner.run(wid, steps) }
    function cancelObsMacro() { return obsMacroRunner.cancel("") }
    function reconnectObs() { return collectors.reconnectObs() }
    property alias cpuHistory: collectors.cpuHistory
    property date now: new Date()
    property string chatStatus: "Connexion au chat…"
    property string chatChannel: ""
    property alias chatModel: messages
    property alias twitchAccount: twitchAccountService
    TwitchAccount { id: twitchAccountService }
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
            return {status:"offline", channel:acct.login, message:"Aucun live en cours."}
        }
        if (twitchAccountService && twitchAccountService.accountCount > 1)
            return {status:"unselected", channel:"", message:"Sélectionne un compte Twitch dans Studio."}
        return collectors.stream
    }
    function primaryChatAccountId() {
        return chatProc ? chatProc.accountId : ""
    }
    property alias obsAccount: obsAccountService
    ObsAccount { id: obsAccountService }
    property alias twitchFavorites: twitchFavoritesService
    Twitch.TwitchFavoritesService { id: twitchFavoritesService }
    ListModel { id: messages }
    property var targets: {
        let a=[];for(let s of Quickshell.screens)if(s.name===root.outputName)a.push(s)
        return a.length===1?a:[]
    }
    property var editorScreen: {
        let fallback=null;for(let s of Quickshell.screens){if(s.name===root.outputName)continue;if(s.name===root.studioOutput)return s;if(!fallback)fallback=s}return fallback
    }
    // Compatibility facade: consumers keep the same node objects and key function.
    Audio.AudioService { id: audioService }
    property alias audioNodes: audioService.audioNodes
    property alias audioPeakBroker: audioService.peakBroker
    Audio.AudioRoutingService {
        id: audioRoutingService
        widgetModel: dashboard.widgets
        widgetRevision: dashboard.revision
        routeStore: dashboard
    }
    property alias audioRouting: audioRoutingService
    function audioKey(node) { return audioService.audioKey(node) }
    property alias profiles: profileManager
    ProfileManager {
        id: profileManager
        rootDir: root.configDir
        onAboutToFlushActiveProfile: { dashboard.flushToDisk(); musicPlayerService.flushSessionState() }
        onAboutToSwitchProfile: { dashboard.flushToDisk(); musicPlayerService.flushSessionState() }
        onProfileDeleted: deletedDashboardPath => dashboard.forgetHistoryForPath(deletedDashboardPath)
        onProfileActivated: (profileId, profileDir, dashboardPath, initialLoad) => root.applyActivatedProfile(profileId, profileDir, dashboardPath, initialLoad)
        onActiveProfileMutated: (layoutChanged, accountsChanged, playlistsChanged, message) => root.applyActiveProfileMutation(layoutChanged, accountsChanged, playlistsChanged, message)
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
            collectors.restartProfileCollectors()
            Qt.callLater(root.syncOwnChat)
        }
        if (playlistsChanged) dashboard.notifyMusicLibraryChanged()
        if (message) dashboard.status = message
    }
    function applyActivatedProfile(profileId, profileDir, dashboardPath, initialLoad) {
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
            dashboard.notifyMusicLibraryChanged()
        }
        twitchAccountService.refresh()
        obsAccountService.refresh()
        collectors.restartProfileCollectors()
        Qt.callLater(root.syncOwnChat)
    }
    DashboardStore { id: dashboard; configPath: "" }
    DashboardRequirements { id: requirements; store: dashboard }
    function needs(kinds) { return requirements.needs(kinds) }
    readonly property bool needsSystem: requirements.needsSystem
    readonly property bool needsMedia: requirements.needsMedia
    property alias mediaService: media
    MediaService { id: media; enabledMedia: root.needsMedia }
    property alias musicService: musicPlayerService
    MusicService {
        id: musicPlayerService
        readonly property var _activeMeta: {
            dashboard.revision
            const curPid = dashboard.currentPage
            let firstAny = null
            let onActive = null
            for (let i = 0; i < dashboard.widgets.count; i++) {
                const w = dashboard.widgets.get(i)
                if (!w || w.kind !== "music_player") continue
                if (!firstAny) firstAny = { wid: w.wid, path: w.path || "" }
                if (w.pid === curPid && !onActive) onActive = { wid: w.wid, path: w.path || "" }
            }
            return onActive || firstAny || { wid: "", path: "" }
        }
        readonly property bool _anyOnCurrentPage: {
            dashboard.revision
            const curPid = dashboard.currentPage
            for (let i = 0; i < dashboard.widgets.count; i++) {
                const w = dashboard.widgets.get(i)
                if (w && w.kind === "music_player" && w.pid === curPid) return true
            }
            return false
        }
        readonly property var _activePrefs: {
            dashboard.revision
            const wid = _activeMeta.wid
            return wid ? JSON.parse(MusicPlayer.effective(dashboard, wid)) : JSON.parse(MusicPlayer.preferences("{}"))
        }
        audioRouting: audioRoutingService
        enabled: root.needs(["music_player"])
        activeWidgetId: _activeMeta.wid
        fallbackFolderPath: _activeMeta.path
        resumeSession: _activePrefs.resumeSession
        continueOffPage: _activePrefs.continueOffPage
        defaultShuffle: _activePrefs.shuffle
        defaultRepeatMode: _activePrefs.repeatMode
        anyWidgetActivePage: _anyOnCurrentPage
        externalActivePlaylist: _activePrefs.activePlaylist
        libraryRevision: dashboard.musicLibraryRevision
        onLibraryChanged: dashboard.notifyMusicLibraryChanged()
    }
    readonly property bool needsTwitch: requirements.needsTwitch
    readonly property bool needsObs: requirements.needsObs
    readonly property bool obsActive: needsObs || !!(obsAccountService.info && obsAccountService.info.configured === true)
    readonly property bool needsChat: requirements.needsChat
    Timer { interval:1000; repeat:true; running:true; onTriggered:root.now=new Date() }
    DashboardCollectors {
        id: collectors
        needsSystem: root.needsSystem
        needsTwitch: root.needsTwitch
        needsObs: root.obsActive
    }
    ObsMacroRunner {
        id: obsMacroRunner
        obsCollectors: collectors
    }
    Process {
        id:chatProc
        property string accountId: ""
        command:["python3","-u",Quickshell.shellDir+"/backend/chat.py"]
        stdout:SplitParser { onRead:line=>{
            if(root.twitchAccount.changing)return; try{let d=JSON.parse(line);if(d.type==="status"){root.chatStatus=d.message;if(d.channel&&d.channel!==root.chatChannel){messages.clear();root.chatChannel=d.channel}}
            else if(d.type==="message"){messages.append({messageId:d.message_id||"",replySender:d.reply_sender||"",sender:d.sender,body:d.body,stamp:d.stamp,nameColor:d.color||"#b7a0ff",fragmentsJson:JSON.stringify(d.fragments||[]),badgesJson:JSON.stringify(d.badges||[])});if(messages.count>100)messages.remove(0)}}catch(e){console.warn("EdgeDeck: invalid chat sample")}
        } }
        onExited:(code,status)=>{if(code!==0)root.chatStatus="Chat arrêté • vérifier l'autorisation OAuth"}
    }
    // Do not repeatedly restart chat on permanent authorization failures.
    function syncOwnChat() {
        if (!chatProc) return
        if (twitchAccount.changing) { chatProc.running = false; messages.clear(); root.chatStatus = "Changement de compte…" }
        else {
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
    Process {
        id:tray; command:["python3","-u",Quickshell.shellDir+"/backend/tray.py"]
        running:true
        stdout:SplitParser { onRead:line=>{
            if(line==="studio")root.studioOpen=true
            else if(line==="hide")root.studioOpen=false
            else if(line==="overview")root.overviewOpen=!root.overviewOpen
            else if(line==="prev")dashboard.nextPage(-1)
            else if(line==="next")dashboard.nextPage(1)
            else if(line==="quit"){dashboard.save();Qt.quit()}
            else if(line==="notray"){console.warn("EdgeDeck: hôte tray indisponible");root.studioOpen=true}
        } }
        onExited:(code,status)=>{if(code!==0){console.warn("EdgeDeck: tray indisponible; configuration ouverte");root.studioOpen=true}}
    }
    IpcHandler {
        target:"edgedeck"
        function studio():void { root.studioOpen=true }
        function overview():void { root.overviewOpen=!root.overviewOpen }
        function hide():void { root.studioOpen=false }
        function next():void { dashboard.nextPage(1) }
        function previous():void { dashboard.nextPage(-1) }
        function quit():void { musicPlayerService.flushSessionState();dashboard.save();Qt.quit() }
        function audioOutputs():string { return audioRoutingService.snapshot() }
        function audioRoute(playerTarget:string, deviceId:string):string { return audioRoutingService.setRoute(playerTarget, deviceId) }
        function audioReset(playerTarget:string):string { return audioRoutingService.setRoute(playerTarget, "") }
    }
    Component.onCompleted:{
        DevicePlugin.DeviceRuntime.instance.startup()
        for(let s of Quickshell.screens)console.log("EdgeDeck écran:",s.name,s.model,s.width,s.height)
        if(targets.length!==1){console.warn("EdgeDeck: écran cible absent; vérifier EDGE_OUTPUT");studioOpen=true}
        collectors.checkCollectors()
        if(needsChat)syncOwnChat()
    }
    StudioWindow { store:dashboard; service:root; screen:root.editorScreen; visible:root.studioOpen; onHideRequested:root.studioOpen=false }
    Variants {
        model:root.targets
        PanelWindow {
            id:panel
            required property var modelData
            screen:modelData
            anchors {top:true;bottom:true;left:true;right:true}
            exclusionMode:ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            color:dashboard.theme.bg
            Item {
                anchors.fill:parent
                Item {
                    id:canvas
                    width:1280; height:360; anchors.centerIn:parent
                    scale:Math.min(parent.width/width,parent.height/height)
                    clip:true
                    palette.window: dashboard.theme.bg
                    palette.base: dashboard.theme.panel
                    palette.text: dashboard.theme.text
                    palette.windowText: dashboard.theme.text
                    palette.button: dashboard.theme.surface
                    palette.buttonText: dashboard.theme.text
                    palette.highlight: dashboard.theme.accent
                    palette.highlightedText: dashboard.theme.bg
                    // Keep the existing delegates alive, moving them as a strip.
                    property real pagePosition: 0
                    property int committedIndex: -1
                    property string committedPage: ""
                    property int knownCount: 0
                    property bool dragging: false
                    property int swipeAxis: 0
                    property point swipeOrigin
                    property real overviewProgress: root.overviewOpen ? 1 : 0
                    Behavior on overviewProgress { NumberAnimation { duration: Math.round(230*dashboard.globalSettings.animationPercent/100); easing.type: Easing.InOutCubic } }
                    readonly property bool wrapPages: dashboard.globalSettings.wrapPages
                    readonly property real topGestureStripHeight: DrawerLogic.edgeHeight(dashboard.globalSettings.gestureStripHeight,drawer.available)
                    property int dockRevision: 0
                    readonly property var topDockRects: {
                        dashboard.revision; dockRevision
                        if (!widgetRepeater) return []
                        const rects = []
                        for (let i=0; i<widgetRepeater.count; i++) {
                            const item = widgetRepeater.itemAt(i)
                            if (item && item.dockedToolbarRect) rects.push(item.dockedToolbarRect)
                        }
                        return rects
                    }
                    // Only the active, enabled Twitch widget may hide the page indicator.
                    readonly property bool chatKeyboardVisible: {
                        dashboard.revision; dockRevision
                        if (!widgetRepeater) return false
                        for (let i=0; i<widgetRepeater.count; i++) {
                            const item = widgetRepeater.itemAt(i)
                            if (item && item.chatKeyboardVisible) return true
                        }
                        return false
                    }
                    // Explicit request from the separate favorites list; never create a player.
                    function playFavorite(channel, accountId) {
                        if (inOverview || drawer.shown) return false
                        for (let i=0; i<widgetRepeater.count; i++) {
                            const item = widgetRepeater.itemAt(i)
                            if (item && item.requestFavoritePlayback(channel)) {
                                dashboard.choosePage(item.pid)
                                return true
                            }
                        }
                        if (accountId && typeof root.favoritesForAccount === "function") {
                            const sourceFav = root.favoritesForAccount(accountId)
                            if (sourceFav && sourceFav.profileLive(channel)) {
                                for (let i=0; i<widgetRepeater.count; i++) {
                                    const item = widgetRepeater.itemAt(i)
                                    if (item && item.requestExternalFavoritePlayback(channel)) {
                                        dashboard.choosePage(item.pid)
                                        return true
                                    }
                                }
                            }
                        }
                        return false
                    }
                    onWrapPagesChanged: {
                        dragging=false;swipeAxis=0;if(settle)settle.stop();pagePosition=Math.max(0,dashboard.pageIndex(dashboard.currentPage))
                    }
                    function stripIndex(index) {return SwipeLogic.displayIndex(index,pagePosition,knownCount,wrapPages)}
                    readonly property bool inOverview: root.overviewOpen || overviewProgress > 0
                    readonly property var overviewGrid: OverviewLogic.layout(dashboard.pages.count,width,height)
                    property string dragPageId: ""
                    property point dragOrigin
                    property point dragOffset: Qt.point(0,0)
                    property bool cardDragging: false
                    property int dropIndex: -1
                    property bool widgetMode: false
                    property string dragWidgetId: ""
                    property point widgetOrigin
                    property point widgetAnchor
                    property point widgetOffset: Qt.point(0,0)
                    property bool widgetDragging: false
                    property var widgetDrop: null
                    property bool widgetDropValid: false
                    property string overviewHint: ""
                    DeletionDialog {
                        id: deletion
                        store: dashboard
                        theme: dashboard.theme
                        zoomFactor: canvas.scale
                    }
                    readonly property alias deletionDialog: deletion
                    property var removalSelection: null
                    function selectRemoval(kind, id) {
                        if (!root.overviewOpen || threeFinger.active || deletion.visible) return
                        if (kind === "page" && dashboard.pages.count <= 1) {
                            overviewHint = "Conserver au moins une page"
                            return
                        }
                        const label = kind === "page" ? dashboard.pages.get(dashboard.pageIndex(id)).name
                            : dashboard.widget(id).label || dashboard.spec(dashboard.widget(id).kind).name
                        removalSelection = {kind:kind, id:id, label:label}
                        forceActiveFocus()
                    }
                    function deleteSelection() {
                        const item = removalSelection
                        if (!item || !root.overviewOpen || threeFinger.active || dragPageId || dragWidgetId) return
                        removalSelection = null
                        deletion.request(item.kind, item.id, true)
                    }
                    onWidgetModeChanged: removalSelection = null
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Delete && event.modifiers === Qt.NoModifier &&
                                canvas.activeFocus && canvas.removalSelection && !deletion.visible) {
                            event.accepted = true
                            if (!event.isAutoRepeat) canvas.deleteSelection()
                        }
                    }
                    function resetWidgetDrag() {
                        dragWidgetId="";widgetOffset=Qt.point(0,0);widgetDragging=false;widgetDrop=null;widgetDropValid=false
                    }
                    function beginWidget(id, p) {
                        if(!root.overviewOpen || overviewProgress<0.99 || !widgetMode || threeFinger.active || dragWidgetId!=="")return false
                        let w=dashboard.widget(id)
                        if(!w)return false
                        let r=cardRect(dashboard.pageIndex(w.pid)),unit=r.w/64
                        dragWidgetId=id;widgetOrigin=p;widgetAnchor=Qt.point((p.x-r.x)/unit-w.gx,(p.y-r.y-r.title)/unit-w.gy)
                        overviewHint="";return true
                    }
                    function moveWidget(p) {
                        if(!dragWidgetId)return
                        let w=dashboard.widget(dragWidgetId)
                        if(!w){resetWidgetDrag();return}
                        let dx=p.x-widgetOrigin.x,dy=p.y-widgetOrigin.y
                        if(!widgetDragging)widgetDragging=OverviewLogic.isDrag(dx,dy)
                        if(!widgetDragging)return
                        widgetOffset=Qt.point(dx,dy)
                        let d=OverviewLogic.widgetDrop(overviewGrid,p.x,p.y,widgetAnchor.x,widgetAnchor.y,w.gw,w.gh)
                        widgetDrop=d
                        widgetDropValid=!!(d && dashboard.canMoveWidgetTo(dragWidgetId,dashboard.pages.get(d.index).pid,d.gx,d.gy))
                    }
                    function finishWidget(p) {
                        if(!dragWidgetId)return
                        moveWidget(p)
                        let id=dragWidgetId,w=dashboard.widget(id),d=widgetDrop,valid=widgetDropValid,moving=widgetDragging
                        resetWidgetDrag()
                        if(!w)return
                        if(moving){
                            if(valid && d && dashboard.moveWidgetTo(id,dashboard.pages.get(d.index).pid,d.gx,d.gy))overviewHint="Widget déplacé"
                            else overviewHint="Emplacement indisponible : déplacement annulé"
                        }else{
                            dashboard.choosePage(w.pid);dashboard.selectedWidget=id;root.overviewOpen=false
                        }
                    }
                    function cardRect(i) { return OverviewLogic.card(overviewGrid,Math.max(0,i)) }
                    function resetCardDrag() {
                        dragPageId=""; dragOffset=Qt.point(0,0); cardDragging=false; dropIndex=-1
                    }
                    function beginCard(id, p) {
                        if (!root.overviewOpen || overviewProgress < 0.99 || threeFinger.active || dragPageId!=="") return false
                        dragPageId=id;dragOrigin=p;return true
                    }
                    function moveCard(p) {
                        if(!dragPageId)return
                        let dx=p.x-dragOrigin.x,dy=p.y-dragOrigin.y
                        if(widgetMode){if(OverviewLogic.isDrag(dx,dy))dropIndex=-2;return}
                        if(!cardDragging)cardDragging=OverviewLogic.isDrag(dx,dy)
                        if(cardDragging){dragOffset=Qt.point(dx,dy);dropIndex=OverviewLogic.hit(overviewGrid,p.x,p.y)}
                    }
                    function finishCard(p) {
                        if(!dragPageId)return
                        moveCard(p)
                        let id=dragPageId, moving=cardDragging, dest=dropIndex
                        resetCardDrag()
                        if(moving){if(dest>=0)dashboard.movePageTo(id,dest)}
                        else if(dest!==-2 && OverviewLogic.hit(overviewGrid,p.x,p.y)===dashboard.pageIndex(id)){
                            dashboard.choosePage(id);root.overviewOpen=false
                        }
                    }
                    Connections {
                        target:root
                        function onOverviewOpenChanged() {
                            canvas.removalSelection = null
                            if (deletion) deletion.close()
                            canvas.resetCardDrag()
                            canvas.resetWidgetDrag()
                            canvas.overviewHint=""
                            if(root.overviewOpen)canvas.widgetMode=false
                            canvas.cancelSwipe()
                            settle.stop()
                            canvas.pagePosition=Math.max(0,dashboard.pageIndex(dashboard.currentPage))
                            if(root.overviewOpen)canvas.forceActiveFocus()
                        }
                    }
                    Keys.onEscapePressed: { if(drawer.shown)drawer.setOpened(false);else if(root.overviewOpen)root.overviewOpen=false }
                    DragHandler {
                        id: threeFinger
                        enabled: dashboard.globalSettings.overviewGesture
                        target: null
                        acceptedDevices: PointerDevice.TouchScreen
                        minimumPointCount: 3
                        maximumPointCount: 3
                        grabPermissions: PointerHandler.CanTakeOverFromAnything | PointerHandler.ApprovesCancellation
                        property bool triggered: false
                        property bool wasOpen: false
                        onActiveChanged: {
                            if(active){canvas.removalSelection=null;triggered=false;wasOpen=root.overviewOpen;topDrawerGesture.cancelGesture();drawer.reset();canvas.cancelSwipe();canvas.resetCardDrag();canvas.resetWidgetDrag()}
                        }
                        yAxis.onActiveValueChanged: {
                            if(threeFinger.active && !threeFinger.triggered && OverviewLogic.gesture(threeFinger.activeTranslation.x,threeFinger.activeTranslation.y,threeFinger.wasOpen,dashboard.globalSettings.overviewThreshold)) {
                                threeFinger.triggered=true;root.overviewOpen=!threeFinger.wasOpen
                            }
                        }
                    }
                    NumberAnimation {
                        id: settle
                        target: canvas
                        property: "pagePosition"
                        easing.type: Easing.OutCubic
                        duration: 230
                        onFinished: canvas.pagePosition = Math.max(0,canvas.committedIndex)
                    }
                    function animateTo(index) {
                        settle.stop()
                        const ms=SwipeLogic.duration(pagePosition-index,dashboard.globalSettings.animationPercent)
                        if (Math.abs(pagePosition - index) < 0.00001 || ms===0) {
                            pagePosition = Math.max(0,committedIndex)
                            return
                        }
                        settle.from = pagePosition
                        settle.to = index
                        settle.duration = ms
                        settle.start()
                    }
                    function syncPage() {
                        let next = Math.max(0, dashboard.pageIndex(dashboard.currentPage))
                        let count = dashboard.pages.count
                        if (next === committedIndex && committedPage === dashboard.currentPage && count === knownCount) return
                        let initial = committedIndex < 0
                        let structural = count !== knownCount || (committedPage === dashboard.currentPage && next !== committedIndex)
                        const previous=committedIndex
                        // External commands during a settling animation start from a canonical page.
                        if(settle.running){settle.stop();pagePosition=Math.max(0,previous)}
                        const target=SwipeLogic.transitionTarget(previous,next,dashboard.navigationStep,count,wrapPages)
                        dragging = false
                        swipeAxis = 0
                        committedIndex = next
                        committedPage = dashboard.currentPage
                        knownCount = count
                        if (inOverview || initial || structural || Math.abs(previous-target)>1 || Math.abs(pagePosition-target)>1.01) {
                            settle.stop()
                            pagePosition = next
                        } else animateTo(target)
                    }
                    function beginSwipe(point) {
                        if (inOverview || threeFinger.active || dragging || settle.running || dashboard.pages.count < 2) return false
                        swipeOrigin = point
                        swipeAxis = 0
                        dragging = true
                        return true
                    }
                    function moveSwipe(point) {
                        if (!dragging) return
                        let dx = point.x - swipeOrigin.x
                        let dy = point.y - swipeOrigin.y
                        if (swipeAxis === 0) swipeAxis = SwipeLogic.axis(dx, dy)
                        if (swipeAxis === 1) pagePosition = SwipeLogic.position(committedIndex, dx, width, knownCount, wrapPages)
                    }
                    function endSwipe() {
                        if (!dragging) return
                        let dest = swipeAxis === 1 ? SwipeLogic.destination(committedIndex, pagePosition, knownCount, dashboard.globalSettings.swipeThreshold, wrapPages) : committedIndex
                        dragging = false
                        swipeAxis = 0
                        if (dest !== committedIndex) dashboard.choosePage(dashboard.pages.get(SwipeLogic.canonical(dest,knownCount)).pid,dest-committedIndex)
                        else animateTo(committedIndex)
                    }
                    function cancelSwipe() {
                        if (!dragging) return
                        dragging = false
                        swipeAxis = 0
                        animateTo(committedIndex)
                    }
                    Connections {
                        target: dashboard
                        function onCurrentPageChanged() { canvas.removalSelection = null; if (deletion) deletion.close(); canvas.syncPage() }
                        function onRevisionChanged() { canvas.removalSelection = null; canvas.syncPage(); if(canvas.dragPageId || canvas.dragWidgetId){canvas.resetCardDrag();canvas.resetWidgetDrag()} }
                    }
                    Component.onCompleted: syncPage()
                    SwipeSurface { navigation: canvas; enabled: !canvas.inOverview }
                    // Frames underneath the existing live widgets (no duplicate players).
                    Repeater {
                        model: dashboard.pages
                        delegate: Rectangle {
                            required property int index
                            required property string pid
                            readonly property var r: canvas.cardRect(index)
                            readonly property bool moving: canvas.cardDragging && canvas.dragPageId===pid
                            x:r.x+(moving?canvas.dragOffset.x:0); y:r.y+r.title+(moving?canvas.dragOffset.y:0)
                            width:r.w; height:r.h; radius:6
                            color:dashboard.theme.panel; border.color:pid===dashboard.currentPage?dashboard.theme.accent:dashboard.theme.border
                            border.width:2; visible:canvas.overviewProgress>0; opacity:canvas.overviewProgress
                            z:moving?3:1
                        }
                    }
                    Repeater {
                        id: widgetRepeater
                        model:dashboard.widgets
                        onItemAdded: canvas.dockRevision++
                        onItemRemoved: canvas.dockRevision++
                        delegate:Item {
                            id:widget
                            required property string pid
                            required property string wid
                            required property string kind
                            required property string label
                            required property string titleVAlign
                            required property string path
                            required property string hiddenJson
                            required property string audioOrderJson
                            required property bool showInputs
                            required property bool showOutputs
                            required property bool showApps
                            required property real gx; required property real gy; required property real gw; required property real gh
                            required property int fontSize
                            required property string latencyProfile
                            required property string twitchAccountId
                            required property bool twitchToolbarShowBorder
                            required property int twitchToolbarOpacity
                            required property bool twitchToolbarEnabled
                            required property string favoritePrefs
                            required property string waveformPrefs
                            required property string monitorSource
                            required property string monitorStyle
                            required property int monitorInterval
                            required property int monitorHistory
                            required property int monitorMin
                            required property int monitorMax
                            required property int monitorWarn
                            required property int monitorCritical
                            required property string monitorColor
                            required property string monitorWarnColor
                            required property string monitorCriticalColor
                            required property string monitorBg
                            required property string monitorBorder
                            required property int monitorRadius
                            required property int monitorBorderWidth
                            required property bool monitorTransparent
                            required property bool monitorUseGlobalDesign
                            required property bool monitorHideTitle
                            required property bool monitorStats
                            required property string monitorUnit
                            required property bool monitorLegend
                            readonly property int pageIndex: { dashboard.revision; return dashboard.pageIndex(pid) }
                            readonly property var card: canvas.cardRect(pageIndex)
                            readonly property bool moving: canvas.cardDragging && canvas.dragPageId===pid
                            readonly property bool movingWidget: canvas.widgetDragging && canvas.dragWidgetId===wid
                            readonly property real miniScale: card.w/canvas.width
                            transformOrigin: Item.TopLeft
                            scale: OverviewLogic.lerp(1,miniScale,canvas.overviewProgress)
                            x: OverviewLogic.lerp((canvas.stripIndex(pageIndex)-canvas.pagePosition)*canvas.width+gx*20,card.x+gx*20*miniScale,canvas.overviewProgress)+(moving?canvas.dragOffset.x:0)+(movingWidget?canvas.widgetOffset.x:0)
                            y: OverviewLogic.lerp(gy*20,card.y+card.title+gy*20*miniScale,canvas.overviewProgress)+(moving?canvas.dragOffset.y:0)+(movingWidget?canvas.widgetOffset.y:0)
                            width: gw * 20; height: gh * 20
                            z: movingWidget?5:moving?4:(widget.kind==="group_frame"?1:2)
                            visible: pageIndex >= 0 && (canvas.inOverview || pid === dashboard.currentPage || Math.abs(canvas.stripIndex(pageIndex) - canvas.pagePosition) < 1)
                            enabled: !canvas.inOverview && !drawer.shown && pid === dashboard.currentPage
                            readonly property bool chatKeyboardVisible: visible && enabled && !!widgetHost.twitchView && widgetHost.twitchView.chatKeyboardVisible
                            // Bind transforms explicitly: mapToItem alone does not track ancestor geometry.
                            function requestFavoritePlayback(channel) {
                                const view = widgetHost.twitchView
                                return !!view && view.requestLive(channel) === true
                            }
                            function requestExternalFavoritePlayback(channel) {
                                const view = widgetHost.twitchView
                                return !!view && typeof view.requestExternalLive === "function" && view.requestExternalLive(channel) === true
                            }
                            function ownsFavoriteEdge(point) {
                                const view = widgetHost.twitchView
                                if (!visible || !enabled || !view || !view.favoriteDrawer) return false
                                const area = view.favoriteDrawer
                                const p = area.mapFromItem(canvas, point.x, point.y)
                                return area.available && p.x >= 0 && p.x < area.width &&
                                       p.y >= 0 && p.y < (area.opened ? area.height : area.edgeHeight)
                            }
                            function ownsPlaylistEdge(point) {
                                const area = widgetHost.playlistDrawer
                                if (!visible || !enabled || !area) return false
                                const p = area.mapFromItem(canvas, point.x, point.y)
                                return area.available && p.x >= 0 && p.x < area.width &&
                                       p.y >= 0 && p.y < (area.opened ? area.height : area.edgeHeight)
                            }
                            readonly property var dockedToolbarRect: {
                                const view = widgetHost.twitchView
                                if (!visible || !enabled || !view || !view.toolbarShown || !view.toolbarPinned) return null
                                const bar = view.toolbarItem
                                if (!bar) return null
                                const geometry = [x,y,scale,width,height,view.x,view.y,view.scale,bar.x,bar.y,bar.width,bar.height]
                                return bar.mapToItem(canvas,0,0,bar.width,bar.height)
                            }
                            WidgetHost {
                                id: widgetHost
                                anchors.fill:parent; service:root; theme:dashboard.theme
                                kind:widget.kind; widgetId:widget.wid; label:widget.label; path:widget.path; hiddenJson:widget.hiddenJson
                                favoritePrefs:widget.favoritePrefs
                                waveformPrefs:{ dashboard.revision; return widget.kind==="audio_waveform" ? Waveform.effective(dashboard,widget.wid,widget.waveformPrefs) : "{}" }
                                obsScenePrefs:{ dashboard.revision; return widget.kind==="obs_scene" ? ObsScene.effective(dashboard,widget.wid) : "{}" }
                                obsSceneGridPrefs:{ dashboard.revision; return widget.kind==="obs_scene_grid" ? ObsSceneGrid.effective(dashboard,widget.wid) : "{}" }
                                obsSourcePrefs:{ dashboard.revision; return ObsSource.isSourceKind(widget.kind) ? ObsSource.effective(dashboard,widget.wid,widget.kind) : "{}" }
                                obsFilterPrefs:{ dashboard.revision; return ObsFilter.isFilterKind(widget.kind) ? ObsFilter.effective(dashboard,widget.wid,widget.kind) : "{}" }
                                obsMacroPrefs:{ dashboard.revision; return widget.kind==="obs_macro" ? ObsMacro.effective(dashboard,widget.wid) : "{}" }
                                groupFramePrefs:{ dashboard.revision; return widget.kind==="group_frame" ? GroupFrame.effective(dashboard,widget.wid) : "{}" }
                                musicPlayerPrefs:{ dashboard.revision; return widget.kind==="music_player" ? MusicPlayer.effective(dashboard,widget.wid) : "{}" }
                                musicLibraryRevision: dashboard.musicLibraryRevision
                                onMusicPlaylistRequested: plId => dashboard.setPluginSetting(widget.wid, MusicPlayer.contract, "activePlaylist", plId)
                                onMusicSettingRequested: (key, val) => dashboard.setPluginSetting(widget.wid, MusicPlayer.contract, key, val)
                                onMusicLibraryChanged: dashboard.notifyMusicLibraryChanged()
                                titleVAlign:widget.titleVAlign
                                showTitle:!widget.monitorHideTitle
                                onFavoritePrefsRequested: value => dashboard.setOption(widget.wid,"favoritePrefs",value)
                                audioOrderJson:widget.audioOrderJson
                                onAudioOrderRequested: order => dashboard.setOption(widget.wid,"audioOrderJson",order)
                                showInputs:widget.showInputs; showOutputs:widget.showOutputs; showApps:widget.showApps
                                valueSize:widget.fontSize; activePage:widget.pid===dashboard.currentPage
                                latencyProfile:widget.latencyProfile
                                twitchAccountId:widget.twitchAccountId
                                twitchToolbarShowBorder:widget.twitchToolbarShowBorder
                                twitchToolbarOpacity:widget.twitchToolbarOpacity
                                twitchToolbarEnabled:widget.twitchToolbarEnabled
                                twitchToolbarPreview:dashboard.twitchToolbarPreview && dashboard.twitchToolbarPreview.wid===widget.wid ? dashboard.twitchToolbarPreview.alpha : null
                                monitorSpec: dashboard.spec(widget.kind)
                                monitorOptions: ({monitorSource:widget.monitorSource,monitorStyle:widget.monitorStyle,monitorInterval:widget.monitorInterval,monitorHistory:widget.monitorHistory,monitorMin:widget.monitorMin,monitorMax:widget.monitorMax,monitorWarn:widget.monitorWarn,monitorCritical:widget.monitorCritical,monitorColor:widget.monitorColor,monitorWarnColor:widget.monitorWarnColor,monitorCriticalColor:widget.monitorCriticalColor,monitorBg:widget.monitorBg,monitorBorder:widget.monitorBorder,monitorRadius:widget.monitorRadius,monitorBorderWidth:widget.monitorBorderWidth,monitorTransparent:widget.monitorTransparent,monitorUseGlobalDesign:widget.monitorUseGlobalDesign,monitorHideTitle:widget.monitorHideTitle,monitorStats:widget.monitorStats,monitorUnit:widget.monitorUnit,monitorLegend:widget.monitorLegend})
                                monitorDemoValue: dashboard.monitorSimulationPreview && dashboard.monitorSimulationPreview.wid===widget.wid ? dashboard.monitorSimulationPreview.value : null
                                navigation: canvas
                            }
                        }
                    }
                    // Edge gesture: vertical opens the global drawer, horizontal retains page swipe.
                    Item {
                        z: 100
                        anchors { top: parent.top; left: parent.left; right: parent.right }
                        height: canvas.topGestureStripHeight
                        visible: !canvas.inOverview && height>0
                        QtObject {
                            id: topGestureMask
                            function contains(point: point): bool {
                                for (let i=0; i<widgetRepeater.count; i++) {
                                    const item = widgetRepeater.itemAt(i)
                                    if (item && item.ownsFavoriteEdge(point)) return false
                                    if (item && item.ownsPlaylistEdge(point)) return false
                                }
                                return DrawerLogic.topGestureAllows(point, canvas.width, canvas.topGestureStripHeight, canvas.topDockRects)
                            }
                        }
                        SwipeSurface { navigation: canvas; enabled: !drawer.available; containmentMask: topGestureMask }
                        DrawerGesture {
                            id: topDrawerGesture; anchors.fill:parent
                            containmentMask: topGestureMask
                            controller:drawer; navigation:canvas
                            enabled:!canvas.inOverview && drawer.available && !drawer.opened
                            horizontalAllowed:dashboard.globalSettings.gestureStripHeight>0
                            openOnCenterTap:true
                        }
                        Rectangle {
                            visible:drawer.available && !drawer.shown
                            anchors.horizontalCenter:parent.horizontalCenter; anchors.top:parent.top; anchors.topMargin:3
                            width:44; height:3; radius:2; color:dashboard.theme.muted; opacity:.7
                        }
                    }
                    WidgetDrawer { id:drawer; anchors.fill:parent; z:120; service:root; store:dashboard; navigation:canvas }
                    // Small alternative entry point for mice or compositor-intercepted gestures.
                    Button {
                        z:110; visible:!canvas.inOverview && dashboard.globalSettings.showOverviewButton
                        x: DrawerLogic.overviewButtonX(canvas.width, canvas.topDockRects)
                        anchors.top:parent.top; anchors.topMargin:3
                        width:28; height:24; text:"▦"; font.pixelSize:15; opacity:0.72
                        Accessible.name:"Vue d’ensemble des pages"
                        onClicked:root.overviewOpen=true
                    }
                    // Optional non-interactive page indicator, no gesture interception.
                    Rectangle {
                        z:105; visible:!canvas.inOverview && !canvas.chatKeyboardVisible && dashboard.globalSettings.showPageIndicator && dashboard.pages.count>1
                        anchors.bottom:parent.bottom; anchors.horizontalCenter:parent.horizontalCenter; anchors.bottomMargin:3
                        width:pageDots.width+12; height:18; radius:9; color:dashboard.theme.panel; opacity:0.88
                        Row {
                            id:pageDots; anchors.centerIn:parent; spacing:5
                            Repeater {
                                model:dashboard.pages.count
                                delegate: Rectangle {
                                    required property int index
                                    width:index===canvas.committedIndex?12:5; height:5; radius:3
                                    color:index===canvas.committedIndex?dashboard.theme.accent:dashboard.theme.muted
                                }
                            }
                        }
                    }
                    Item {
                        anchors.fill:parent; z:200; visible:canvas.inOverview
                        opacity:canvas.overviewProgress
                        // Block activation of controls inside live previews.
                        MouseArea { anchors.fill:parent; acceptedButtons:Qt.AllButtons }
                        Repeater {
                            model:dashboard.pages
                            delegate:Item {
                                id: cardHit
                                required property int index
                                required property string pid
                                required property string name
                                readonly property var r:canvas.cardRect(index)
                                readonly property bool moving:canvas.cardDragging && canvas.dragPageId===pid
                                x:r.x; y:r.y; width:r.w; height:r.h+r.title
                                z:moving?3:1
                                Item {
                                    x:cardHit.moving?canvas.dragOffset.x:0; y:cardHit.moving?canvas.dragOffset.y:0
                                    width:parent.width; height:parent.height
                                    Rectangle {
                                        width:parent.width; height:cardHit.r.title-2; radius:4
                                        color:dashboard.theme.surface
                                        Text { anchors.fill:parent; anchors.leftMargin:7; anchors.rightMargin:7; verticalAlignment:Text.AlignVCenter; elide:Text.ElideRight; text:(cardHit.index+1)+"  ·  "+cardHit.name; color:cardHit.pid===dashboard.currentPage?dashboard.theme.accent:dashboard.theme.text; font.pixelSize:13; font.bold:true; textFormat:Text.PlainText }
                                    }
                                    Rectangle {
                                        anchors.fill:parent; color:"transparent"; radius:5
                                        border.width:cardHit.moving || (canvas.cardDragging && canvas.dropIndex===cardHit.index)?3:1
                                        border.color:cardHit.moving || (canvas.cardDragging && canvas.dropIndex===cardHit.index) || cardHit.pid===dashboard.currentPage?dashboard.theme.accent:dashboard.theme.border
                                    }
                                }
                                MouseArea {
                                    anchors.fill:parent; acceptedButtons:Qt.LeftButton
                                    cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
                                    property bool ownsCard: false
                                    property bool held: false
                                    function mapped(m){return mapToItem(canvas,m.x,m.y)}
                                    onPressed: m => {
                                        held = false
                                        canvas.removalSelection = null
                                        ownsCard = canvas.beginCard(cardHit.pid, mapped(m))
                                        if (!ownsCard) m.accepted = false
                                    }
                                    onPressAndHold: held = ownsCard && !canvas.widgetMode && !canvas.cardDragging
                                    onPositionChanged: m => { if (pressed && ownsCard) canvas.moveCard(mapped(m)) }
                                    onReleased: m => {
                                        if (!ownsCard) return
                                        ownsCard = false
                                        if (held) canvas.moveCard(mapped(m))
                                        if (held && !canvas.cardDragging && canvas.dragPageId === cardHit.pid) {
                                            canvas.resetCardDrag()
                                            canvas.selectRemoval("page", cardHit.pid)
                                        } else canvas.finishCard(mapped(m))
                                    }
                                    onCanceled: { if (ownsCard) canvas.resetCardDrag(); ownsCard = false; held = false }
                                }
                            }
                        }
                        // Widget hitboxes exist only in the dedicated edit mode, not on normal pages.
                        Repeater {
                            model: dashboard.widgets
                            delegate: Item {
                                id: widgetHit
                                required property string wid
                                required property string pid
                                required property real gx; required property real gy; required property real gw; required property real gh
                                readonly property var r: { dashboard.revision; return canvas.cardRect(dashboard.pageIndex(pid)) }
                                readonly property real unit: r.w/64
                                x:r.x+gx*unit; y:r.y+r.title+gy*unit; width:gw*unit; height:gh*unit
                                visible:canvas.widgetMode && canvas.inOverview; z:4
                                Rectangle {
                                    x:canvas.widgetDragging && canvas.dragWidgetId===widgetHit.wid?canvas.widgetOffset.x:0
                                    y:canvas.widgetDragging && canvas.dragWidgetId===widgetHit.wid?canvas.widgetOffset.y:0
                                    width:parent.width; height:parent.height; color:"transparent"; border.width:1
                                    border.color:dashboard.theme.accent; radius:2
                                }
                                MouseArea {
                                    anchors.fill:parent; acceptedButtons:Qt.LeftButton; cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
                                    property bool ownsWidget: false
                                    property bool held: false
                                    function mapped(m){return mapToItem(canvas,m.x,m.y)}
                                    onPressed: m => {
                                        held = false
                                        canvas.removalSelection = null
                                        ownsWidget = canvas.beginWidget(widgetHit.wid, mapped(m))
                                        if (!ownsWidget) m.accepted = false
                                    }
                                    onPressAndHold: held = ownsWidget && !canvas.widgetDragging
                                    onPositionChanged: m => { if (pressed && ownsWidget) canvas.moveWidget(mapped(m)) }
                                    onReleased: m => {
                                        if (!ownsWidget) return
                                        ownsWidget = false
                                        if (held) canvas.moveWidget(mapped(m))
                                        if (held && !canvas.widgetDragging && canvas.dragWidgetId === widgetHit.wid) {
                                            canvas.resetWidgetDrag()
                                            canvas.selectRemoval("widget", widgetHit.wid)
                                        } else canvas.finishWidget(mapped(m))
                                    }
                                    onCanceled: { if (ownsWidget) canvas.resetWidgetDrag(); ownsWidget = false; held = false }
                                }
                            }
                        }
                        Rectangle {
                            readonly property var r:canvas.widgetDrop?canvas.cardRect(canvas.widgetDrop.index):null
                            readonly property real unit:r?r.w/64:0
                            visible:canvas.widgetDragging && r!==null
                            x:r?r.x+canvas.widgetDrop.gx*unit:0; y:r?r.y+r.title+canvas.widgetDrop.gy*unit:0
                            width:r?canvas.widgetDrop.gw*unit:0; height:r?canvas.widgetDrop.gh*unit:0
                            z:5; color:"transparent"; border.width:3; border.color:canvas.widgetDropValid?dashboard.theme.accent:"#ef7777"
                        }
                        Rectangle {
                            anchors.top:parent.top; anchors.left:parent.left; anchors.right:parent.right
                            height:40; color:dashboard.theme.panel; z:6
                            Text { anchors.left:parent.left; anchors.leftMargin:14; anchors.verticalCenter:parent.verticalCenter; text:"VUE D’ENSEMBLE  ·  "+dashboard.pages.count+" pages"; font.pixelSize:15; font.bold:true; color:dashboard.theme.accent }
                            Button {
                                visible: !!canvas.removalSelection
                                anchors.centerIn: parent
                                width: 420; height: 36
                                text: canvas.removalSelection ? "Supprimer · " + canvas.removalSelection.label : ""
                                background: Rectangle { radius: 6; color: dashboard.theme.surface; border.color: dashboard.theme.accent }
                                contentItem: Text { text: parent.text; textFormat: Text.PlainText; color: dashboard.theme.text; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                                onClicked: canvas.deleteSelection()
                            }
                            Text { visible: !canvas.removalSelection; anchors.centerIn:parent; width:440; horizontalAlignment:Text.AlignHCenter; elide:Text.ElideRight; text:canvas.overviewHint || (canvas.widgetMode?"Glisser pour déplacer · Appui long pour sélectionner":"Toucher pour ouvrir · Glisser · Appui long pour sélectionner"); font.pixelSize:13; color:dashboard.theme.text }
                            Row {
                                anchors.right:parent.right; anchors.rightMargin:8; anchors.verticalCenter:parent.verticalCenter; spacing:6
                                Button { width:82; height:30; text:"Pages"; highlighted:!canvas.widgetMode; onClicked:{canvas.resetWidgetDrag();canvas.resetCardDrag();canvas.widgetMode=false;canvas.overviewHint=""} }
                                Button { width:82; height:30; text:"Widgets"; highlighted:canvas.widgetMode; onClicked:{canvas.resetWidgetDrag();canvas.resetCardDrag();canvas.widgetMode=true;canvas.overviewHint=""} }
                                Button { width:82; height:30; text:"Fermer"; onClicked:root.overviewOpen=false }
                            }
                        }
                    }
                }
            }
        }
    }
}
