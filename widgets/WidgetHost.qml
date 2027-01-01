import QtQuick
import "../pages"
import "../modules/audio/waveform" as Wave
import "../modules/twitch" as Twitch
import "../core/Layout.js" as Layout
import "../design/Tokens.js" as Tokens
import "../design" as Design
import "ObsSource.js" as ObsSource
import "ObsFilter.js" as ObsFilter
Item {
    id: host
    required property var service
    required property var theme
    property var store: null
    readonly property var i18n: (service && service.i18n) ? service.i18n : null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    required property string kind
    required property string widgetId
    property string label: ""
    property string path: ""
    property string hiddenJson: "[]"
    property string audioSelectionJson: ""
    property string favoritePrefs: "{}"
    property string waveformPrefs: "{}"
    property string obsScenePrefs: "{}"
    property string obsSceneGridPrefs: "{}"
    property string obsSourcePrefs: "{}"
    property string obsFilterPrefs: "{}"
    property string obsMacroPrefs: "{}"
    property string groupFramePrefs: "{}"
    property string musicPlayerPrefs: "{}"
    property int musicLibraryRevision: 0
    signal musicPlaylistRequested(string playlistId)
    signal musicSettingRequested(string key, var value)
    signal musicLibraryChanged()
    property string titleVAlign: ""
    property bool showTitle: true
    signal favoritePrefsRequested(string value)
    property string audioOrderJson: "[]"
    signal audioOrderRequested(string order)
    property bool showInputs: true
    property bool showOutputs: true
    property bool showApps: true
    property int valueSize: 24
    property bool activePage: false
    property string latencyProfile: "low"
    property string twitchAccountId: ""
    property bool twitchToolbarShowBorder: true
    property int twitchToolbarOpacity: 90
    property bool twitchToolbarEnabled: true
    property var twitchToolbarPreview: null
    readonly property var twitchView: kind === "favorites" && loader.item ? loader.item.twitchView : null
    readonly property var playlistDrawer: kind === "music_player" && loader.item ? loader.item.playlistDrawer : null
    property var navigation: null
    property bool coqueStyle: false
    property bool frameless: false
    property var monitorSpec: null
    property var monitorOptions: ({})
    property var monitorDemoValue: null
    clip: true
    readonly property string resolvedTwitchAccountId: {
        if (service && service.twitchAccount) service.twitchAccount.revision
        return service && typeof service.twitchAccountIdFor === "function"
            ? service.twitchAccountIdFor(twitchAccountId)
            : (service && service.twitchAccount && typeof service.twitchAccount.effectiveAccountId === "function"
                ? service.twitchAccount.effectiveAccountId(twitchAccountId) : "")
    }
    readonly property var resolvedTwitchAccount: {
        if (service && service.twitchAccount) service.twitchAccount.revision
        return service && typeof service.twitchAccountInfoFor === "function"
            ? service.twitchAccountInfoFor(twitchAccountId)
            : (service && service.twitchAccount && typeof service.twitchAccount.effectiveAccount === "function"
                ? service.twitchAccount.effectiveAccount(twitchAccountId) : null)
    }
    readonly property var resolvedFavorites: {
        if (service && service.twitchAccount) service.twitchAccount.revision
        return service && typeof service.favoritesForAccount === "function"
            ? service.favoritesForAccount(twitchAccountId)
            : service.twitchFavorites
    }
    readonly property var resolvedStream: {
        if (service && service.twitchAccount) service.twitchAccount.revision
        return service && typeof service.streamForAccount === "function"
            ? service.streamForAccount(twitchAccountId)
            : service.stream
    }
    readonly property string primaryChatAccountId: service && typeof service.primaryChatAccountId === "function" ? service.primaryChatAccountId() : ""
    readonly property bool twitchAccountUnselected: !!service && !!service.twitchAccount && service.twitchAccount.accountCount > 1 && !resolvedTwitchAccount
    readonly property bool usesSecondaryOwnChat: !twitchAccountUnselected && resolvedTwitchAccountId.length > 0 && resolvedTwitchAccountId !== primaryChatAccountId && !!resolvedTwitchAccount && !!resolvedTwitchAccount.login
    function metric(k,suffix) { let v=service.metrics[k];return v===null||v===undefined?"—":String(v)+(suffix||"") }
    function streamVal(k) { let v=resolvedStream[k];return v===null||v===undefined?"—":String(v) }
    function pct(k) { let v=service.metrics[k];return v===null||v===undefined?-1:v/100 }
    function elapsed(seconds) { if(!Number.isFinite(seconds)||seconds<0)return "—";return Math.floor(seconds/3600)+"h "+String(Math.floor(seconds/60)%60).padStart(2,"0")+"m" }
    function metricData() {
        let m=service.metrics,s=resolvedStream,k=kind
        const loc = i18n ? i18n.qtLocale : null
        const isEn = !!(i18n && i18n.effectiveLocale === "en")
        const gbUnit = isEn ? " GiB" : " Gio"
        const rateUnit = isEn ? " MB/s" : " Mo/s"
        switch(k){
        case "cpu":return ["CPU",metric(k," %"),"Temp. "+metric("temp"," °C"),pct(k)]
        case "ram":return ["RAM",metric(k," %"),metric("ram_used",gbUnit)+" / "+metric("ram_total",gbUnit),pct(k)]
        case "gpu":return ["GPU",metric(k," %"),m.gpu_name||"",pct(k)]
        case "vram":return ["VRAM",metric(k,gbUnit),tr("widget.metric.vramTotal",{value:metric("vram_total",gbUnit)},metric("vram_total",gbUnit)+" total"),m.vram_total>0?m.vram/m.vram_total:-1]
        case "temp":return [tr("widget.metric.tempLabel",null,"TEMPÉRATURE CPU"),metric(k," °C"),tr("widget.metric.tempDetail",null,"Capteurs hwmon"),-1]
        case "disk":return [tr("widget.metric.diskLabel",null,"DISQUE /"),metric(k," %"),tr("widget.metric.diskFree",{value:metric("disk_free",gbUnit)},metric("disk_free",gbUnit)+" libres"),pct(k)]
        case "rx":return [tr("widget.metric.rxLabel",null,"RÉCEPTION"),metric(k,rateUnit),tr("widget.metric.interfaces",null,"Interfaces cumulées"),-1]
        case "tx":return [tr("widget.metric.txLabel",null,"ÉMISSION"),metric(k,rateUnit),tr("widget.metric.interfaces",null,"Interfaces cumulées"),-1]
        case "uptime":return [tr("widget.metric.uptimeLabel",null,"UPTIME"),elapsed(m.uptime),tr("widget.metric.sinceBoot",null,"Depuis le démarrage"),-1]
        case "viewers":return [tr("widget.metric.viewersLabel",null,"SPECTATEURS"),streamVal("viewers"),s.channel||s.message||"Helix",-1]
        case "peak":return [tr("widget.metric.peakLabel",null,"PIC OBSERVÉ"),streamVal("peak"),tr("widget.metric.sessionCollected",null,"Session collectée"),-1]
        case "average":return [tr("widget.metric.averageLabel",null,"MOYENNE OBSERVÉE"),streamVal("average"),tr("widget.metric.samples",{count:streamVal("samples")},streamVal("samples")+" échantillons"),-1]
        case "duration":return [tr("widget.metric.durationLabel",null,"DURÉE LIVE"),s.started?elapsed((service.now.getTime()-Date.parse(s.started))/1000):"—",s.channel||"",-1]
        case "streamtitle":return [s.channel||"TWITCH",s.title||s.message||"—",s.category||"",-1]
        case "clock":return [tr("widget.clock.label",null,"HEURE"),loc ? loc.toString(service.now,"HH:mm:ss") : Qt.formatTime(service.now,"HH:mm:ss"),"",-1]
        case "date":return [tr("widget.date.label",null,"DATE"),loc ? loc.toString(service.now, isEn ? "ddd, MMM d, yyyy" : "ddd d MMM yyyy") : Qt.formatDate(service.now,"ddd d MMM yyyy"),"",-1]
        case "text":return ["",label||tr("widget.text.defaultLabel",null,"Note"), "",-1]
        default:return ["", "—", "",-1]
        }
    }
    // M01 is supplied by the embedding Deck, never by a dashboard field.
    property var contributionRegistry: null
    property var contributionSettings: ({})
    property var contributionSnapshots: ({})
    property var contributionNavigation: null
    readonly property bool nativeKind: !!Layout.spec(kind)
    Loader {
        anchors.fill: parent
        active: !host.nativeKind && !host.frameless
        sourceComponent: ContributionHost {
            registry: host.contributionRegistry
            kind: host.kind
            widgetId: host.widgetId
            theme: host.theme
            activePage: host.activePage
            settings: host.contributionSettings
            snapshots: host.contributionSnapshots
            navigate: host.contributionNavigation
        }
    }
    Loader {
        id: loader;
        active: host.nativeKind; anchors.fill:parent
        anchors.margins: host.monitorSpec && (host.monitorSpec.monitor || host.monitorSpec.summary) ? 2 : 0
        sourceComponent: host.monitorSpec && host.monitorSpec.media ? mediaComp : host.kind==="audio"?audioComp:host.kind==="audio_waveform"?waveformComp:host.kind==="favorites"?favComp:host.kind==="twitch_favorites"?favoriteListComp:host.kind==="twitch"?twitchComp:host.kind==="stream_status"?streamStatusComp:host.kind==="obs_scene"?obsSceneComp:host.kind==="obs_scene_grid"?obsSceneGridComp:host.kind==="obs_source_show"||host.kind==="obs_source_hide"||host.kind==="obs_source"?obsSourceComp:host.kind==="obs_filter_show"||host.kind==="obs_filter_hide"||host.kind==="obs_filter_toggle"?obsFilterComp:host.kind==="obs_macro"?obsMacroComp:host.kind==="group_frame"?groupFrameComp:host.kind==="plugin_action"?pluginActionComp:host.kind==="streamdeck_pad"?streamDeckPadComp:host.kind==="camera_control"?cameraControlComp:host.kind==="camera_image"?cameraImageComp:host.kind==="weather"?weatherComp:host.kind==="music_player"?musicPlayerComp:host.kind==="video"?videoComp:host.kind==="system"?systemComp:host.kind==="chat"?chatComp:host.kind==="image"?imageComp:host.monitorSpec && host.monitorSpec.summary?summaryComp:host.monitorSpec && host.monitorSpec.monitor?monitorComp:metricComp
    }
    Component { id:mediaComp
        MediaWidget { frameless:host.frameless; media:host.service.mediaService; theme:host.theme; i18n:host.i18n; kind:host.kind; label:host.label; valueSize:host.valueSize; navigation:host.navigation }
    }
    Component { id:summaryComp
        MonitorSummary { frameless:host.frameless; theme:host.theme; i18n:host.i18n; service:host.service; spec:host.monitorSpec; options:host.monitorOptions; customTitle:host.label; valueSize:host.valueSize; navigation:host.navigation }
    }
    Component { id:monitorComp
        MonitorWidget { frameless:host.frameless; theme:host.theme; i18n:host.i18n; service:host.service; spec:host.monitorSpec; options:host.monitorOptions; customTitle:host.label; valueSize:host.valueSize; navigation:host.navigation; demoValue:host.monitorDemoValue }
    }
    Component { id:metricComp
        MetricWidget { frameless:host.frameless; property var values:host.metricData(); theme:host.theme; label:host.kind==="text"?"":host.label||values[0]; value:values[1]; detail:values[2]; fraction:values[3]; valueSize:host.valueSize; titleVAlign:host.titleVAlign; showTitle:host.showTitle; history:host.kind==="cpu"?host.service.cpuHistory:[] }
    }
    Component { id:audioComp
        AudioMixer { frameless:host.frameless; coqueStyle:host.coqueStyle; navigation:host.navigation; theme:host.theme; i18n:host.i18n; nodes:host.service.audioNodes; keyFor:host.service.audioKey; hiddenJson:host.hiddenJson; selectionJson:host.audioSelectionJson; orderJson:host.audioOrderJson; onOrderRequested: order => host.audioOrderRequested(order); showInputs:host.showInputs; showOutputs:host.showOutputs; showApps:host.showApps; peakActive:host.activePage; peakBroker:host.service.audioPeakBroker || null }
    }
    Component { id:waveformComp
        Wave.AudioWaveformWidget { audioNodes:host.service.audioNodes; peakBroker:host.service.audioPeakBroker || null; theme:host.theme; i18n:host.i18n; label:host.label; preferencesJson:host.waveformPrefs; activePage:host.activePage }
    }
    Component { id:chatComp
        Item {
            Twitch.TwitchChatController {
                id: secondaryChat
                coreDaemon: host.service ? host.service.coreDaemon : null
                i18n: host.i18n
                selected: host.usesSecondaryOwnChat && host.resolvedTwitchAccount ? host.resolvedTwitchAccount.login : ""
                ownChatChannel: ""
                accountId: host.usesSecondaryOwnChat ? host.resolvedTwitchAccountId : ""
                activePage: host.activePage && host.usesSecondaryOwnChat
                wantPlayback: false
                accountChanging: !!(host.service.twitchAccount && host.service.twitchAccount.changing)
                fallbackColor: host.theme.secondary
            }
            ListModel { id: emptyChatModel }
            ChatWidget {
                anchors.fill: parent
                navigation: host.navigation; theme: host.theme; i18n: host.i18n
                messages: host.twitchAccountUnselected ? emptyChatModel : (host.usesSecondaryOwnChat ? secondaryChat.chatMessages : host.service.chatModel)
                channel: host.twitchAccountUnselected ? "" : (host.usesSecondaryOwnChat ? secondaryChat.chatFor : host.service.chatChannel)
                status: host.twitchAccountUnselected ? host.tr("widget.twitch.selectAccount", null, "Sélectionne un compte Twitch dans Studio.") : (host.usesSecondaryOwnChat ? secondaryChat.chatStatus : host.service.chatStatus)
            }
        }
    }
    Component { id:streamStatusComp
        StreamStatusWidget { frameless:host.frameless; theme:host.theme; i18n:host.i18n; label:host.label; obs:host.service.obs; valueSize:host.valueSize; preview:false }
    }
    Component { id:obsSceneComp
        ObsSceneWidget { frameless:host.frameless; theme:host.theme; i18n:host.i18n; label:host.label; preferencesJson:host.obsScenePrefs; titleVAlign:host.titleVAlign; obs:host.service.obs; obsBusy:host.service.obsBusy; obsError:host.service.obsCommandError; valueSize:host.valueSize; preview:false; onSceneRequested: name => host.service.switchObsScene(name) }
    }
    Component { id:obsSceneGridComp
        ObsSceneGridWidget { frameless:host.frameless; theme:host.theme; i18n:host.i18n; label:host.label; preferencesJson:host.obsSceneGridPrefs; obs:host.service.obs; obsBusy:host.service.obsBusy; obsError:host.service.obsCommandError; valueSize:host.valueSize; preview:false; onSceneRequested: name => host.service.switchObsScene(name) }
    }
    Component { id:obsSourceComp
        ObsSourceWidget { frameless:host.frameless; theme:host.theme; i18n:host.i18n; label:host.label; preferencesJson:host.obsSourcePrefs; actionMode:ObsSource.actionModeFor(host.kind); titleVAlign:host.titleVAlign; obs:host.service.obs; obsBusy:host.service.obsBusy; obsError:host.service.obsCommandError; valueSize:host.valueSize; preview:false; onVisibilityRequested: (scene, source, visible) => host.service.setObsSceneItem(scene, source, visible) }
    }
    Component { id:obsFilterComp
        ObsFilterWidget { frameless:host.frameless; theme:host.theme; i18n:host.i18n; label:host.label; preferencesJson:host.obsFilterPrefs; actionMode:ObsFilter.actionModeFor(host.kind); titleVAlign:host.titleVAlign; obs:host.service.obs; obsBusy:host.service.obsBusy; obsError:host.service.obsCommandError; valueSize:host.valueSize; preview:false; onFilterVisibilityRequested: (source, filter, visible) => host.service.setObsSourceFilter(source, filter, visible); onFilterToggleRequested: (source, filter) => host.service.toggleObsSourceFilter(source, filter) }
    }
    Component { id:obsMacroComp
        ObsMacroWidget { frameless:host.frameless; theme:host.theme; i18n:host.i18n; widgetId:host.widgetId; label:host.label; preferencesJson:host.obsMacroPrefs; titleVAlign:host.titleVAlign; obs:host.service.obs; obsBusy:host.service.obsBusy; obsMacro:host.service.obsMacro; valueSize:host.valueSize; preview:false; onRunRequested: (wid, steps) => host.service.runObsMacro(wid, steps); onCancelRequested: host.service.cancelObsMacro() }
    }
    Component { id:groupFrameComp
        GroupFrameWidget { frameless:host.frameless; theme:host.theme; label:host.label; preferencesJson:host.groupFramePrefs; titleVAlign:host.titleVAlign; valueSize:host.valueSize; preview:false }
    }
    Component { id:musicPlayerComp
        MusicPlayerWidget {
            frameless:host.frameless; theme:host.theme; i18n:host.i18n; audioRouting:host.service.audioRouting; widgetId:host.widgetId
            musicService:host.service.musicService
            label:host.label; folderPath:host.path
            preferencesJson:host.musicPlayerPrefs; libraryRevision:host.musicLibraryRevision
            activePage:host.activePage; navigation:host.navigation; preview:false
            onActivePlaylistSelected: plId => host.musicPlaylistRequested(plId)
            onSettingRequested: (key, val) => host.musicSettingRequested(key, val)
            onLibraryChanged: host.musicLibraryChanged()
        }
    }
    Component { id:imageComp
        Rectangle {
            id: imgTile
            color:host.frameless ? host.theme.panel : Tokens.widgetFill(host.theme, host.theme.panel, false); border.color:host.theme.border; border.width:Tokens.widgetBorder(host.theme, 1, host.frameless); radius:host.frameless ? Tokens.widgetRadius : Tokens.familyRadius(host.theme, "widgetShape", Tokens.widgetRadius, width, height); clip:true
            Design.EdgeRoundedClip {
                anchors.fill: parent
                anchors.margins: imgTile.border.width > 0 ? Math.max(1, imgTile.border.width) : 0
                radius: Math.max(0, imgTile.radius - (imgTile.border.width > 0 ? Math.max(1, imgTile.border.width) : 0))
                Image { id:photo; anchors.fill:parent; anchors.margins:3; source:host.path.startsWith("/")?"file://"+host.path:host.path.startsWith("file://")?host.path:""; sourceSize: Qt.size(1280, 720); fillMode:Image.PreserveAspectFit; asynchronous:true; smooth:true }
            }
            Text { anchors.centerIn:parent; width:parent.width-8; horizontalAlignment:Text.AlignHCenter; wrapMode:Text.Wrap; visible:photo.status!==Image.Ready; text:host.tr("widget.image.empty", null, "Choisis une image locale dans Studio"); color:host.theme.muted; font.pixelSize:12 }
        }
    }
    Component { id:pluginActionComp
        PluginActionWidget { theme:host.theme; service:host.service; store:host.store; widgetId:host.widgetId; title:host.label; preview:false; navigation:host.navigation; i18n:host.i18n }
    }
    Component { id:streamDeckPadComp
        StreamDeckPadWidget { theme:host.theme; service:host.service; store:host.store; widgetId:host.widgetId; title:host.label; preview:false; navigation:host.navigation; i18n:host.i18n }
    }
    Component { id:cameraControlComp
        CameraControlWidget { theme:host.theme; service:host.service; store:host.store; widgetId:host.widgetId; title:host.label; preview:false; activePage:host.activePage; i18n:host.i18n }
    }
    Component { id:cameraImageComp
        CameraImageWidget { theme:host.theme; service:host.service; store:host.store; widgetId:host.widgetId; title:host.label; preview:false; i18n:host.i18n }
    }
    Component { id:weatherComp
        WeatherWidget { theme:host.theme; service:host.service; store:host.store; widgetId:host.widgetId; title:host.label; preview:false; activePage:host.activePage; i18n:host.i18n }
    }
    // Composite legacy widgets retain the original coordinate system and native player.
    Component { id:favoriteListComp
        TwitchFavoritesWidget { favorites:host.resolvedFavorites; theme:host.theme; i18n:host.i18n; label:host.label; activePage:host.activePage; navigation:host.navigation; twitchAccount:host.service.twitchAccount; twitchAccountId:host.twitchAccountId; preferencesJson:host.favoritePrefs; onPreferencesRequested: value => host.favoritePrefsRequested(value) }
    }
    Component { id:favComp
        Item { property alias twitchView: favoritesView; FavoritesPage { id: favoritesView; coreDaemon:host.service ? host.service.coreDaemon : null; sharedFavorites:host.resolvedFavorites; audioRouting:host.service.audioRouting; widgetId:host.widgetId; anchors.fill:parent; theme:host.theme; i18n:host.i18n; activePage:host.activePage; latencyProfile:host.latencyProfile; twitchAccountId:host.twitchAccountId; ownChatAccountId:host.primaryChatAccountId; twitchToolbarShowBorder:host.twitchToolbarShowBorder; twitchToolbarOpacity:host.twitchToolbarOpacity; twitchToolbarEnabled:host.twitchToolbarEnabled; twitchToolbarPreview:host.twitchToolbarPreview; navigation:host.navigation; twitchAccount:host.service.twitchAccount; ownChatChannel:host.service.chatChannel; ownChatModel:host.service.chatModel; ownChatStatus:host.service.chatStatus } }
    }
    Component { id:twitchComp
        Item {
            Twitch.TwitchChatController {
                id: secondaryTwitchChat
                coreDaemon: host.service ? host.service.coreDaemon : null
                i18n: host.i18n
                selected: host.usesSecondaryOwnChat && host.resolvedTwitchAccount ? host.resolvedTwitchAccount.login : ""
                ownChatChannel: ""
                accountId: host.usesSecondaryOwnChat ? host.resolvedTwitchAccountId : ""
                activePage: host.activePage && host.usesSecondaryOwnChat
                wantPlayback: false
                accountChanging: !!(host.service.twitchAccount && host.service.twitchAccount.changing)
                fallbackColor: host.theme.secondary
            }
            ListModel { id: emptyTwitchChatModel }
            TwitchPage {
                navigation:host.navigation; anchors.fill:parent; theme:host.theme; i18n:host.i18n
                streamData:host.resolvedStream
                chatModel:host.twitchAccountUnselected ? emptyTwitchChatModel : (host.usesSecondaryOwnChat ? secondaryTwitchChat.chatMessages : host.service.chatModel)
                chatStatus:host.twitchAccountUnselected ? host.tr("widget.twitch.selectAccount", null, "Sélectionne un compte Twitch dans Studio.") : (host.usesSecondaryOwnChat ? secondaryTwitchChat.chatStatus : host.service.chatStatus)
                chatChannel:host.twitchAccountUnselected ? "" : (host.usesSecondaryOwnChat ? secondaryTwitchChat.chatFor : host.service.chatChannel)
            }
        }
    }
    Component { id:systemComp
        Item { SystemPage { anchors.fill:parent; theme:host.theme; i18n:host.i18n; metrics:host.service.metrics; history:host.service.cpuHistory } }
    }
    Component { id:videoComp
        Item { VideoPage { audioRouting:host.service.audioRouting; widgetId:host.widgetId; anchors.fill:parent; theme:host.theme; i18n:host.i18n; folderPath:host.path.startsWith("/")?host.path:host.service.videosDir; activePage:host.activePage; navigation:host.navigation } }
    }
}
