import Quickshell
import Quickshell.Io
import "StudioTabs.js" as Tabs
import "../core" as Dashboard
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../widgets" as Widgets
import "../widgets/StreamDeckPad.js" as StreamDeckPad

FloatingWindow {
    id: win
    required property var store
    required property var service
    readonly property var i18n: (win.service && win.service.i18n) ? win.service.i18n : null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    readonly property var globalStore: (win.service && win.service.globalDashboard) ? win.service.globalDashboard : win.store
    implicitWidth: 1400; implicitHeight: 850
    minimumSize: Qt.size(900,600)
    title: "EdgeDeck Studio"
    color: editorTheme.colors.bg
    StudioTheme { id: editorTheme; store: win.globalStore; preferences: studioPrefs; zoom: win.uiScale }
    StudioIconThemes { id: pageIconThemes; store: win.globalStore; i18n: win.i18n }
    readonly property alias iconThemes: pageIconThemes
    function openPageIconPicker(pid) {
        if (pageIconDialog && pid) pageIconDialog.openForPage(pid)
    }
    function openIconThemesSettings() {
        studioHeader.currentId = "global"
        if (globalSettingsView) globalSettingsView.category = "pageIcons"
    }
    function openProfileCreate() {
        if (profileDialog) profileDialog.openCreate()
    }
    function openProfileClone(sourceId) {
        if (profileDialog) profileDialog.openClone(sourceId || "")
    }
    function openProfileManage() {
        if (profileDialog) profileDialog.openManage()
    }
    function openProfileTransfer(preset) {
        if (profileTransferDialog) profileTransferDialog.openTransfer(preset || ({}))
    }
    function openMacroEditor(macroId) {
        studioHeader.selectTabById("macros")
        if (macrosTabView && typeof macrosTabView.openMacroById === "function")
            macrosTabView.openMacroById(macroId || "")
    }
    function openAppPicker(options, callback) {
        if (appPickerDialog) appPickerDialog.openPicker(options || ({}), callback)
    }
    property string returnDeckDisplay: ""
    property string returnDeckPageId: ""
    function resolveStreamDeckSerialForWidget(wid) {
        const sdRuntime = win.service ? win.service.streamDeckRuntime : null
        if (!sdRuntime || !sdRuntime.config || !sdRuntime.config.devices) return ""
        const devices = sdRuntime.config.devices
        let wanted = ""
        if (wid && win.store) {
            try {
                const prefs = JSON.parse(StreamDeckPad.effective(win.store, wid))
                wanted = String(prefs.deviceSerial || "").trim()
            } catch (e) {}
        }
        if (wanted && devices[wanted]) return wanted
        const serials = Object.keys(devices)
        for (let i = 0; i < serials.length; ++i) {
            const d = devices[serials[i]]
            if (d && d.enabled !== false && d.virtual === true) return serials[i]
        }
        for (let i = 0; i < serials.length; ++i) {
            const d = devices[serials[i]]
            if (d && d.enabled !== false) return serials[i]
        }
        return serials.length > 0 ? serials[0] : ""
    }
    function openStreamDeckEditorForWidget(pid, wid) {
        const ser = resolveStreamDeckSerialForWidget(wid)
        if (!ser) return
        openStreamDeckEditorFromDeck(ser, pid)
    }
    function openStreamDeckEditorFromDeck(serial, sourcePageId) {
        const ser = String(serial || "").trim()
        if (!ser) return
        if (win.service && typeof win.service.editingDisplay === "function") {
            const cur = String(win.service.editingDisplay() || "")
            if (cur && !cur.startsWith("sd:")) returnDeckDisplay = cur
        }
        const pid = String(sourcePageId || (win.store && win.store.currentPage ? win.store.currentPage : ""))
        if (pid) returnDeckPageId = pid
        if (win.service && typeof win.service.editDisplayInStudio === "function")
            win.service.editDisplayInStudio("sd:" + ser, 5, 3)
        studioHeader.selectTabById("pages")
    }
    function returnToDeckFromStreamDeck() {
        let target = String(returnDeckDisplay || "")
        if (!target && win.service && typeof win.service.activeDeckDisplayList === "function") {
            const list = win.service.activeDeckDisplayList()
            if (Array.isArray(list)) {
                const hit = list.find(d => d && d.name && !String(d.name).startsWith("sd:"))
                if (hit) target = String(hit.name)
            }
        }
        if (!target && win.service && win.service.outputName)
            target = String(win.service.outputName)
        const savedPage = String(returnDeckPageId || "")
        returnDeckDisplay = ""
        returnDeckPageId = ""
        if (target && win.service && typeof win.service.editDisplayInStudio === "function") {
            let cols = 64, rows = 18
            const activeMap = win.service.profiles && win.service.profiles.activeDisplays ? win.service.profiles.activeDisplays : null
            if (activeMap && activeMap[target]) {
                cols = activeMap[target].canvasCols || cols
                rows = activeMap[target].canvasRows || rows
            }
            win.service.editDisplayInStudio(target, cols, rows)
            if (savedPage) {
                Qt.callLater(function() {
                    if (win.store && typeof win.store.choosePage === "function" && win.store.pageIndex(savedPage) >= 0)
                        win.store.choosePage(savedPage, 0)
                })
            }
        }
    }
    StudioPreferences {
        id: studioPrefs
        configPath: win.store.configPath
    }
    StudioZoomController {
        id: studioZoom
        preferences: studioPrefs
        wheelDebug: Quickshell.env("EDGE_STUDIO_WHEEL_DEBUG") === "1"
    }
    readonly property int zoomPercent: studioZoom.zoomPercent
    readonly property real uiScale: studioZoom.uiScale
    readonly property string zoomModifier: studioZoom.zoomModifier
    readonly property int pageHoverActionsDelayMs: {
        const raw = studioPrefs.hoverActionsDelayMs
        return Number.isFinite(raw) ? Math.max(0, Math.min(10000, Math.round(raw))) : 2000
    }
    property alias inspectorOnLeft: studioPrefs.inspectorOnLeft
    property alias inspectorCollapsed: studioPrefs.inspectorCollapsed
    property alias inspectorAutoCollapse: studioPrefs.inspectorAutoCollapse
    property alias pageListCollapsed: studioPrefs.pageListCollapsed
    property alias galleryShowAllProbes: studioPrefs.galleryShowAllProbes
    property alias canvasGridSize: studioPrefs.canvasGridSize
    property alias headerTabStyle: studioPrefs.headerTabStyle
    property alias canvasGridVisible: studioPrefs.canvasGridVisible
    property alias canvasSnapToGrid: studioPrefs.canvasSnapToGrid
    property alias canvasLivePreview: studioPrefs.canvasLivePreview
    property bool canvasMaximized: false
    property alias catalogCollapsed: studioPrefs.catalogCollapsed
    property alias catalogRailCollapsed: studioPrefs.catalogRailCollapsed
    property alias catalogCompactMode: studioPrefs.catalogCompactMode
    property alias catalogCanvasRatio: studioPrefs.catalogCanvasRatio
    property alias deviceBarOrderJson: studioPrefs.deviceBarOrderJson
    readonly property string effectiveCanvasGridSize: (canvasGridSize === "normal" || canvasGridSize === "double") ? canvasGridSize : "half"
    readonly property string effectiveHeaderTabStyle: (headerTabStyle === "icon" || headerTabStyle === "both") ? headerTabStyle : "label"
    onStoreChanged: {
        if (store) {
            store.editSnapStep = effectiveSnapStep
            store.clearTwitchToolbarPreview()
            store.clearMonitorSimulationPreview()
        }
    }
    readonly property real canvasGridStep: effectiveCanvasGridSize === "double" ? 2.0 : (effectiveCanvasGridSize === "normal" ? 1.0 : 0.5)
    readonly property real effectiveSnapStep: canvasSnapToGrid ? canvasGridStep : 0.05
    function changeCanvasGridSize(size) {
        studioPrefs.canvasGridSize = (size === "normal" || size === "double") ? size : "half"
    }
    function changeHeaderTabStyle(style) {
        studioPrefs.headerTabStyle = (style === "icon" || style === "both") ? style : "label"
    }
    Component.onCompleted: {
        if (store) store.editSnapStep = effectiveSnapStep
    }
    onEffectiveSnapStepChanged: if (store) store.editSnapStep = effectiveSnapStep
    function changeZoom(percent) { studioZoom.changeZoom(percent) }
    function changeZoomModifier(value) { studioZoom.changeZoomModifier(value) }
    readonly property bool pagesTab: studioHeader.currentId === "pages"
    readonly property bool macrosTab: studioHeader.currentId === "macros"
    readonly property bool globalTab: studioHeader.currentId === "global"
    readonly property bool drawerTab: studioHeader.currentId === "drawer"
    readonly property bool accountsTab: studioHeader.currentId === "accounts"
    property var contributions: []
    // Read metadata once, on first opening. Never execute a page for discovery.
    Process {
        id: registry
        property bool startedOnce: false
        command: ["python3", Quickshell.shellDir + "/core/plugin_registry.py"]
        function discover() {
            if (!win.visible || startedOnce) return
            startedOnce = true
            const daemon = win.service && win.service.coreDaemon ? win.service.coreDaemon : null
            if (daemon && daemon.ready && Quickshell.env("EDGE_LEGACY_PLUGINS") !== "1") {
                daemon.rpcCall("plugins.list", {}, function(data) {
                    if (data && data.ok !== false && data.plugins) {
                        win.contributions = Tabs.contributions(data)
                        if (data.errors && Object.keys(data.errors).length) console.warn("Studio : extensions rejetées par le registre")
                    } else {
                        running = true
                    }
                })
                return
            }
            running = true
        }
        Component.onCompleted: discover()
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text)
                    win.contributions = Tabs.contributions(data)
                    if (Object.keys(data.errors).length) console.warn("Studio : extensions rejetées par le registre")
                } catch (error) {
                    console.warn("Studio : registre indisponible")
                }
            }
        }
    }
    Connections {
        target: win
        function onVisibleChanged() { registry.discover() }
    }
    signal hideRequested()
    onClosed: hideRequested()
    onVisibleChanged: if (!visible && store) {
        store.clearTwitchToolbarPreview()
        store.clearMonitorSimulationPreview()
        if (deletion) deletion.close()
        if (favoriteManager) favoriteManager.close()
        if (pageIconDialog) pageIconDialog.close()
        if (profileDialog) profileDialog.close()
        if (profileTransferDialog) profileTransferDialog.close()
    }
    onPagesTabChanged: if (!pagesTab) {
        if (canvasMaximized) canvasMaximized = false
        if (store) {
            store.clearTwitchToolbarPreview()
            store.clearMonitorSimulationPreview()
        }
        if (deletion) deletion.close()
        if (pageIconDialog) pageIconDialog.close()
    }
    onAccountsTabChanged: if (!accountsTab) {
        if (favoriteManager) favoriteManager.close()
    }
    Connections { target: win.store; function onSelectedWidgetChanged() { win.store.clearTwitchToolbarPreview(); win.store.clearMonitorSimulationPreview() } }
    readonly property var selected: { store.revision; return store.widget(store.selectedWidget) }
    readonly property var selectedIds: store.selectedWidgets
    readonly property int selectedCount: selectedIds ? selectedIds.length : 0
    function pageName() { store.revision; let i=store.pageIndex(store.currentPage);return i<0?"":store.pages.get(i).name }
    Rectangle {
        id: studioRoot
        readonly property var studioThemeScope: editorTheme
        readonly property var windowContext: win
        anchors.fill: parent; color:editorTheme.colors.bg
        palette.window: editorTheme.colors.bg
        palette.base: editorTheme.colors.panel
        palette.alternateBase: editorTheme.colors.surface
        palette.placeholderText: editorTheme.colors.muted
        palette.toolTipBase: editorTheme.colors.panel
        palette.toolTipText: editorTheme.colors.text
        palette.text: editorTheme.colors.text
        palette.windowText: editorTheme.colors.text
        palette.button: editorTheme.colors.surface
        palette.buttonText: editorTheme.colors.text
        palette.highlight: editorTheme.colors.accent
        palette.highlightedText: editorTheme.colors.onAccent
        palette.mid: editorTheme.colors.border
        palette.dark: editorTheme.colors.bg
        palette.light: editorTheme.colors.surface
        StudioSelectionFocus { id: selectionFocus; win: studioRoot.windowContext }
        StudioHeader {
            id: studioHeader
            win: studioRoot.windowContext
            colors: editorTheme.colors
            contributions: win.contributions
            visible: !win.canvasMaximized
            onPagesClicked: selectionFocus.restore()
        }
        Flickable {
            id: studioViewport
            anchors { top: win.canvasMaximized ? parent.top : studioHeader.bottom; bottom: win.canvasMaximized ? parent.bottom : studioStatus.top; left: parent.left; right: parent.right; topMargin: 0; rightMargin: 10; bottomMargin: 0 }
            clip: true
            acceptedButtons: Qt.NoButton
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: zoomedUi.width * zoomedUi.scale
            contentHeight: zoomedUi.height * zoomedUi.scale
            ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            Connections { target:studioHeader; function onCurrentIdChanged(){studioViewport.contentX=0;studioViewport.contentY=0} }
            onContentWidthChanged: contentX = Math.max(0, Math.min(contentX, contentWidth-width))
            onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight-height))
            Item {
                id: zoomedUi
                width: Math.max(win.globalTab ? 1080 : win.drawerTab ? 920 : 1000, studioViewport.width / scale)
                height: Math.max(win.pagesTab ? 570 : 490, studioViewport.height / scale)
                scale: win.uiScale
                transformOrigin: Item.TopLeft
                Repeater {
                    model: win.contributions
                    delegate: StudioTabHost {
                        required property var modelData
                        anchors.fill: parent
                        anchors.margins: 12
                        definition: modelData
                        colors: editorTheme.colors
                        selected: studioHeader.currentId === modelData.id
                        windowVisible: win.visible
                        zoom: win.uiScale
                        i18n: win.i18n
                        activeDeckOutput: win.service && win.service.outputName ? win.service.outputName : ""
                        preferredStudioOutput: win.service && win.service.studioOutput ? win.service.studioOutput : ""
                        activeDisplays: win.service && win.service.profiles ? win.service.profiles.activeDisplays : ({})
                        activeProfileName: win.service && win.service.profiles ? win.service.profiles.activeProfileName : ""
                        setDisplayDeckEnabled: (name, enabled, cols, rows) => win.service && typeof win.service.setDisplayDeckEnabled === "function" ? win.service.setDisplayDeckEnabled(name, enabled, cols, rows) : false
                        setDisplayFullscreen: (name, fullscreen, cols, rows) => win.service && typeof win.service.setDisplayFullscreen === "function" ? win.service.setDisplayFullscreen(name, fullscreen, cols, rows) : false
                        setDisplayGrid: (name, cols, rows) => win.service && typeof win.service.setDisplayGrid === "function" ? win.service.setDisplayGrid(name, cols, rows) : false
                        setDisplayZoom: (name, zoomPercent, cols, rows) => win.service && typeof win.service.setDisplayZoom === "function" ? win.service.setDisplayZoom(name, zoomPercent, cols, rows) : false
                        setDisplayLabel: (name, label, cols, rows) => win.service && typeof win.service.setDisplayLabel === "function" ? win.service.setDisplayLabel(name, label, cols, rows) : false
                        openStreamDeckEditor: serial => {
                            if (win.service && typeof win.service.editDisplayInStudio === "function" && serial)
                                win.service.editDisplayInStudio("sd:" + serial, 5, 3)
                            studioHeader.selectTabById("pages")
                        }
                        confirmDelete: (target, onConfirm) => win.requestDeviceDeletion(target, onConfirm)
                    }
                }
                GlobalSettings {
                    id: globalSettingsView
                    editorThemeContext: editorTheme
                    iconThemes: win.iconThemes
                    fileBrowser: win.service ? win.service.fileBrowser : null
                    i18n: win.i18n
                    anchors.fill:parent; anchors.margins:12
                    visible:win.globalTab; store:win.globalStore; zoom:win.zoomPercent
                    onZoomRequested: percent => win.changeZoom(percent)
                    zoomModifier:win.zoomModifier
                    onZoomModifierRequested: modifier => win.changeZoomModifier(modifier)
                    canvasGridSize:win.effectiveCanvasGridSize
                    onCanvasGridSizeRequested: size => win.changeCanvasGridSize(size)
                    headerTabStyle:win.effectiveHeaderTabStyle
                    onHeaderTabStyleRequested: style => win.changeHeaderTabStyle(style)
                    exporting: win.exportingDashboard
                    onExportRequested: win.exportDashboard()
                }
                DrawerSettings {
                    id: drawerSettings
                    i18n: win.i18n
                    popupZoom: win.uiScale
                    anchors.fill:parent; anchors.margins:12
                    visible:win.drawerTab; store:win.globalStore; service:win.service
                }
                AccountSettings {
                    i18n: win.i18n
                    popupZoom: win.uiScale
                    anchors.fill:parent; anchors.margins:12
                    visible:win.accountsTab; account:win.service.twitchAccount; youtubeAccount:win.service.youtubeAccount; obsAccount:win.service.obsAccount; obsState:win.service.obs
                    fileBrowser: win.service ? win.service.fileBrowser : null
                    active:win.accountsTab && win.visible
                    onObsReconnectRequested: win.service.reconnectObs()
                    onManageFavoritesRequested: accountId => win.openFavoriteManager(accountId)
                }
                StudioPages {
                    anchors.fill:parent; anchors.margins:12
                    visible:win.pagesTab
                    win: studioRoot.windowContext
                    viewportHeight: zoomedUi.height
                    onDeletePageRequested: win.requestDeletion("page", win.store.currentPage)
                    onResetRequested: resetDialog.open()
                }
                StudioMacrosTab {
                    id: macrosTabView
                    anchors.fill: parent; anchors.margins: 12
                    visible: win.macrosTab
                    win: studioRoot.windowContext
                }
            }
        }
        Rectangle {
            id: studioStatus
            objectName: "studioStatusBar"
            visible: !win.canvasMaximized
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 28
            color: editorTheme.colors.panel
            Rectangle {
                objectName: "studioStatusSeparator"
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: 1
                color: editorTheme.colors.border
            }
            RowLayout {
                anchors { fill: parent; leftMargin: 14; rightMargin: 14; topMargin: 1 }
                spacing: 10
                Text {
                    objectName: "studioStatusText"
                    Layout.fillWidth: true
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: win.store.status
                    color: editorTheme.colors.muted
                    font.pixelSize: 12
                }
                // S1 global Studio status bar live indicator during music indexing or online enrichment (+ Stop)
                Rectangle {
                    id: statusMusicIndex
                    objectName: "statusMusicIndex"
                    readonly property var musicSvc: (win.service && win.service.musicService) ? win.service.musicService : null
                    readonly property bool active: !!(musicSvc && (musicSvc.indexing || musicSvc.enriching))
                    visible: active
                    Layout.preferredHeight: 20
                    implicitWidth: statusMusicRow.implicitWidth + 12
                    radius: 10
                    color: Qt.rgba(editorTheme.colors.accent.r, editorTheme.colors.accent.g, editorTheme.colors.accent.b, 0.14)
                    border.width: 1
                    border.color: editorTheme.colors.accent
                    RowLayout {
                        id: statusMusicRow
                        anchors.centerIn: parent
                        spacing: 6
                        Rectangle {
                            width: 6; height: 6; radius: 3
                            color: editorTheme.colors.accent
                            SequentialAnimation on opacity {
                                running: statusMusicIndex.active
                                loops: Animation.Infinite
                                NumberAnimation { from: 1.0; to: 0.25; duration: 600 }
                                NumberAnimation { from: 0.25; to: 1.0; duration: 600 }
                            }
                        }
                        Text {
                            verticalAlignment: Text.AlignVCenter
                            textFormat: Text.PlainText
                            text: statusMusicIndex.musicSvc
                                ? ("♫ " + statusMusicIndex.musicSvc.indexStatusText)
                                : win.tr("studio.status.indexing", null, "♫ Indexation…")
                            color: editorTheme.colors.accentText
                            font.pixelSize: 11
                            font.bold: true
                        }
                        Rectangle {
                            width: 34; height: 15; radius: 7
                            color: statusStopMusicArea.containsMouse ? Qt.rgba(0.94, 0.47, 0.47, 0.28) : Qt.rgba(0.94, 0.47, 0.47, 0.14)
                            border.width: 1
                            border.color: "#ef7777"
                            Text {
                                anchors.fill: parent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "Stop"
                                color: "#ef7777"
                                font.pixelSize: 9
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                            MouseArea {
                                id: statusStopMusicArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (statusMusicIndex.musicSvc) statusMusicIndex.musicSvc.cancelBackgroundWork()
                            }
                        }
                    }
                }
                Rectangle {
                    visible: statusMusicIndex.visible
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 12
                    color: editorTheme.colors.border
                }
                Text {
                    objectName: "statusSnapState"
                    visible: win.pagesTab
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                    text: win.canvasSnapToGrid !== false
                        ? win.tr("studio.status.snapOn", null, "Aimant actif")
                        : win.tr("studio.status.freePlace", null, "Placement libre")
                    color: win.canvasSnapToGrid !== false ? editorTheme.colors.accentText : editorTheme.colors.muted
                    font.pixelSize: 11
                }
                Rectangle {
                    visible: win.pagesTab
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 12
                    color: editorTheme.colors.border
                }
                Text {
                    objectName: "statusScreenResolution"
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                    text: "2560 × 720"
                    color: editorTheme.colors.muted
                    font.pixelSize: 11
                }
                Rectangle {
                    visible: win.pagesTab
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 12
                    color: editorTheme.colors.border
                }
                Text {
                    objectName: "statusGridState"
                    visible: win.pagesTab
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                    text: (win.effectiveCanvasGridSize === "double"
                            ? win.tr("studio.status.gridDouble", null, "Grille ×2")
                            : (win.effectiveCanvasGridSize === "normal"
                                ? win.tr("studio.status.gridNormal", null, "Grille 1×")
                                : win.tr("studio.status.gridHalf", null, "Grille ÷2")))
                        + " (" + Math.round(64 / win.canvasGridStep) + " × " + Math.round(18 / win.canvasGridStep) + ")"
                    color: editorTheme.colors.muted
                    font.pixelSize: 11
                }
                Rectangle {
                    visible: win.pagesTab
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 12
                    color: editorTheme.colors.border
                }
                Text {
                    objectName: "statusAutoCollapseState"
                    visible: win.pagesTab
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                    text: win.inspectorAutoCollapse
                        ? win.tr("studio.status.autoCollapseOn", null, "Repli auto : actif")
                        : win.tr("studio.status.autoCollapseOff", null, "Repli auto : inactif")
                    color: win.inspectorAutoCollapse ? editorTheme.colors.accentText : editorTheme.colors.muted
                    font.pixelSize: 11
                }
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 12
                    color: editorTheme.colors.border
                }
                Text {
                    objectName: "statusZoomState"
                    verticalAlignment: Text.AlignVCenter
                    textFormat: Text.PlainText
                    text: win.tr("studio.status.zoom", { percent: win.zoomPercent }, "Zoom " + win.zoomPercent + " %")
                    color: editorTheme.colors.muted
                    font.pixelSize: 11
                }
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 12
                    color: editorTheme.colors.border
                }
                RowLayout {
                    objectName: "statusSaveIndicator"
                    spacing: 5
                    Rectangle {
                        objectName: "statusSaveDot"
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 3
                        color: !win.store.ready || win.store.saveState === "error"
                            ? editorTheme.colors.danger
                            : (win.store.saveState === "pending" || win.store.saveState === "saving")
                                ? editorTheme.colors.accent
                                : editorTheme.colors.muted
                    }
                    Text {
                        objectName: "statusSaveState"
                        verticalAlignment: Text.AlignVCenter
                        textFormat: Text.PlainText
                        text: !win.store.ready
                            ? win.tr("studio.status.saveSuspended", null, "Sauvegarde suspendue")
                            : win.store.saveState === "error"
                                ? win.tr("studio.status.saveError", null, "Échec d’enregistrement")
                                : win.store.saveState === "pending"
                                    ? win.tr("studio.status.savePending", null, "À enregistrer")
                                    : win.store.saveState === "saving"
                                        ? win.tr("studio.status.saving", null, "Enregistrement…")
                                        : win.tr("studio.status.saved", null, "Enregistré")
                        color: !win.store.ready || win.store.saveState === "error"
                            ? editorTheme.colors.danger
                            : (win.store.saveState === "pending" || win.store.saveState === "saving")
                                ? editorTheme.colors.accentText
                                : editorTheme.colors.muted
                        font.pixelSize: 11
                    }
                }
            }
        }
        // Native Qt 6 WheelHandler on studioRoot: receives wheel events from all pointing
        // devices without placing a fullscreen MouseArea overlay that would override item cursors.
        WheelHandler {
            id: studioWheelCapture
            acceptedDevices: PointerDevice.AllDevices
            acceptedModifiers: Qt.KeyboardModifierMask
            blocking: false
            onWheel: function(event) { studioZoom.handleWheel(event) }
        }
    }
    readonly property bool exportingDashboard: exportProc.running
    function exportDashboard() {
        if (!visible || !store || !store.ready || exportProc.running) return false
        exportProc.payload = JSON.stringify(store.snapshot()) + "\n"
        store.status = win.tr("studio.status.exportPick", null, "Sélection du fichier d’export…")
        exportProc.running = true
        return true
    }
    Process {
        id: exportProc
        property string payload: ""
        command: ["python3", "-u", Quickshell.shellDir + "/backend/export_dashboard.py"]
        stdinEnabled: true
        onStarted: write(payload)
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const res = JSON.parse(text)
                    if (res && res.ok && typeof res.path === "string") {
                        win.store.status = win.tr("studio.export.done", { path: res.path }, "Configuration exportée : " + res.path)
                    } else if (res && res.cancelled) {
                        win.store.status = win.tr("studio.export.cancelled", null, "Export annulé")
                    } else if (res && typeof res.message === "string" && res.message) {
                        win.store.status = res.message
                    }
                } catch (e) {
                    win.store.status = win.tr("studio.export.failed", null, "Échec de l’export de la configuration.")
                }
            }
        }
        onExited: exportProc.payload = ""
    }
    function openFavoriteManager(accountId) {
        if (!visible || !accountsTab) return
        favoriteManager.accountId = typeof accountId === "string" ? accountId : ""
        favoriteManager.open()
    }
    Dialog {
        id: favoriteManager
        objectName: "studioFavoriteManager"
        property string accountId: ""
        readonly property var managedAccount: {
            if (win.service && win.service.twitchAccount) win.service.twitchAccount.revision
            if (!win.service || !win.service.twitchAccount) return null
            if (typeof win.service.twitchAccount.accountById === "function")
                return win.service.twitchAccount.accountById(accountId)
            return win.service.twitchAccount.info || null
        }
        readonly property var managedFavorites: {
            if (!win.service || !win.service.twitchFavorites) return null
            if (accountId && typeof win.service.twitchFavorites.forAccount === "function")
                return win.service.twitchFavorites.forAccount(accountId)
            return win.service.twitchFavorites
        }
        parent: studioRoot
        width: Math.max(1, Math.min(1150, parent.width - 32))
        height: Math.max(1, parent.height - 32)
        modal: true; focus: true; padding: 12
        popupType: Popup.Item
        background: Rectangle { color: editorTheme.colors.panel; border.color: editorTheme.colors.border; radius: 10 }
        header: Item {
            implicitHeight: favHeaderTxt.implicitHeight
            StudioDialogDragHandle { anchors.fill: parent; dialog: favoriteManager }
            Text {
                id: favHeaderTxt
                anchors.fill: parent
                text: favoriteManager.managedAccount && favoriteManager.managedAccount.login
                    ? win.tr("studio.favorites.titleAccount", { login: favoriteManager.managedAccount.login }, "Favoris Twitch · @" + favoriteManager.managedAccount.login)
                    : win.tr("studio.favorites.titleGeneric", null, "Gestion des favoris Twitch")
                color: editorTheme.colors.text; font.pixelSize: 22; font.bold: true; padding: 12; elide: Text.ElideRight; textFormat: Text.PlainText
            }
        }
        footer: StudioButton { readonly property var studioThemeScope: editorTheme; text: win.tr("studio.favorites.close", null, "Fermer"); onClicked: favoriteManager.close() }
        contentItem: Widgets.TwitchFavoritesWidget {
            favorites: favoriteManager.managedFavorites
            twitchAccount: win.service.twitchAccount
            twitchAccountId: favoriteManager.accountId
            theme: editorTheme.colors
            i18n: win.i18n
            managementMode: true
            activePage: favoriteManager.visible && win.visible && win.accountsTab
            preferencesJson: '{"sort":"manual","fontSize":18}'
            onPreferencesRequested: value => preferencesJson = value
        }
        onOpened: if (favoriteManager.managedFavorites) favoriteManager.managedFavorites.ensureLoaded()
    }
    function restoreSelectionFocus() { selectionFocus.restore() }
    function requestDeletion(kind, id) {
        if (visible && pagesTab && !resetDialog.visible && !deletion.visible)
            deletion.request(kind, id, false)
    }
    function requestCustomDeletion(target, onConfirm) {
        if (visible && pagesTab && !resetDialog.visible && !deletion.visible)
            deletion.requestCustom(target, onConfirm)
    }
    function requestDeviceDeletion(target, onConfirm) {
        if (visible && !resetDialog.visible && !deletion.visible)
            deletion.requestCustom(target, onConfirm)
    }
    function requestSelectionDeletion() {
        if (!visible || !pagesTab || resetDialog.visible || deletion.visible) return
        const ids = store.selectedWidgets
        if (!ids || ids.length === 0) return
        if (ids.length === 1) deletion.request("widget", ids[0], false)
        else deletion.request("widgets", ids.slice(), false)
    }
    function copySelectedWidget() {
        if (!visible || !pagesTab || !store.ready) return false
        const ids = store.selectedWidgets
        let ok = false
        if (ids && ids.length > 0) ok = store.copyWidgets(ids)
        else if (store.selectedWidget) ok = store.copyWidget(store.selectedWidget)
        if (ok) restoreSelectionFocus()
        return ok
    }
    function pasteWidget() {
        if (visible && pagesTab && store.ready && store.hasClipboardWidget) {
            const pasted = store.pasteWidgets()
            if (pasted && pasted.length > 0) restoreSelectionFocus()
            return pasted
        }
        return []
    }
    function selectAllPageWidgets() {
        if (!visible || !pagesTab || !store.ready) return false
        const ids = store.items(store.currentPage).map(it => it.wid)
        store.setWidgetSelection(ids)
        return ids.length > 0
    }
    function undoAction() {
        if (visible && pagesTab && store.ready && store.canUndo && !resetDialog.visible && !deletion.visible && !favoriteManager.visible)
            return store.undo()
        return false
    }
    function redoAction() {
        if (visible && pagesTab && store.ready && store.canRedo && !resetDialog.visible && !deletion.visible && !favoriteManager.visible && !pageIconDialog.visible && !profileDialog.visible && !profileTransferDialog.visible)
            return store.redo()
        return false
    }
    readonly property bool textInputFocused: !!(activeFocusItem && typeof activeFocusItem.selectAll === "function")
    readonly property bool editingStreamDeck: !!(service && typeof service.editingStreamDeckSerial === "function" && String(service.editingStreamDeckSerial() || "").length > 0)
    Shortcut {
        sequence: "Ctrl+Z"
        enabled: win.visible && win.pagesTab && !win.editingStreamDeck && win.store.ready && !win.textInputFocused && !resetDialog.visible && !deletion.visible && !favoriteManager.visible && !pageIconDialog.visible && !profileDialog.visible && !profileTransferDialog.visible
        onActivated: win.undoAction()
    }
    Shortcut {
        sequence: "Ctrl+Shift+Z"
        enabled: win.visible && win.pagesTab && !win.editingStreamDeck && win.store.ready && !win.textInputFocused && !resetDialog.visible && !deletion.visible && !favoriteManager.visible && !pageIconDialog.visible && !profileDialog.visible && !profileTransferDialog.visible
        onActivated: win.redoAction()
    }
    function clipboardKey(event) {
        if (!visible || !pagesTab || !store.ready || editingStreamDeck || resetDialog.visible || deletion.visible || pageIconDialog.visible || profileDialog.visible || profileTransferDialog.visible) return false
        if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
            if (store.selectedWidgets.length > 0) {
                event.accepted = true
                store.clearSelection()
                return true
            }
            if (canvasMaximized) {
                event.accepted = true
                canvasMaximized = false
                return true
            }
        }
        if ((event.modifiers & Qt.ControlModifier) && !(event.modifiers & Qt.AltModifier) && (event.modifiers & Qt.ShiftModifier)) {
            if (event.key === Qt.Key_Z) {
                event.accepted = true
                if (!event.isAutoRepeat) redoAction()
                return true
            }
        }
        if ((event.modifiers & Qt.ControlModifier) && !(event.modifiers & Qt.AltModifier) && !(event.modifiers & Qt.ShiftModifier)) {
            if (event.key === Qt.Key_Z) {
                event.accepted = true
                if (!event.isAutoRepeat) undoAction()
                return true
            }
            if (event.key === Qt.Key_C && (store.selectedWidgets.length > 0 || store.selectedWidget)) {
                event.accepted = true
                if (!event.isAutoRepeat) copySelectedWidget()
                return true
            }
            if (event.key === Qt.Key_V && store.hasClipboardWidget) {
                event.accepted = true
                if (!event.isAutoRepeat) pasteWidget()
                return true
            }
            if (event.key === Qt.Key_A) {
                event.accepted = true
                if (!event.isAutoRepeat) selectAllPageWidgets()
                return true
            }
        }
        return false
    }
    function nudgeKey(event) {
        if (!visible || !pagesTab || !store.ready || editingStreamDeck || resetDialog.visible || deletion.visible || pageIconDialog.visible || profileDialog.visible || profileTransferDialog.visible) return false
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return false
        const ids = store.selectedWidgets.length > 0 ? store.selectedWidgets : (store.selectedWidget ? [store.selectedWidget] : [])
        if (ids.length === 0) return false
        const unit = canvasSnapToGrid ? canvasGridStep : 0.25
        const step = (event.modifiers & Qt.ShiftModifier) ? unit * 4 : unit
        if (event.key === Qt.Key_Left) { event.accepted = true; store.nudgeWidgets(ids, -step, 0); return true }
        if (event.key === Qt.Key_Right) { event.accepted = true; store.nudgeWidgets(ids, step, 0); return true }
        if (event.key === Qt.Key_Up) { event.accepted = true; store.nudgeWidgets(ids, 0, -step); return true }
        if (event.key === Qt.Key_Down) { event.accepted = true; store.nudgeWidgets(ids, 0, step); return true }
        return false
    }
    function deleteKey(event, kind, id) {
        if (event.key !== Qt.Key_Delete || event.modifiers !== Qt.NoModifier) return
        event.accepted = true
        if (!event.isAutoRepeat) {
            if (kind === "widgets" || (kind === "widget" && store.selectedWidgets.length > 1))
                requestSelectionDeletion()
            else
                requestDeletion(kind, id)
        }
    }
    Dashboard.DeletionDialog {
        id: deletion
        store: win.store
        theme: editorTheme.colors
        i18n: win.i18n
        zoomFactor: win.uiScale
    }
    StudioPageIconDialog {
        id: pageIconDialog
        studioThemeScope: editorTheme
        popupZoom: win.uiScale
        store: win.store
        iconThemes: pageIconThemes
        i18n: win.i18n
        onManageThemesRequested: win.openIconThemesSettings()
    }
    StudioAppPickerDialog {
        id: appPickerDialog
        coreDaemon: win.service ? win.service.coreDaemon : null
        i18n: win.i18n
        popupZoom: win.uiScale
    }
    StudioProfileDialog {
        id: profileDialog
        studioThemeScope: editorTheme
        popupZoom: win.uiScale
        profileManager: win.service && win.service.profiles ? win.service.profiles : null
        store: win.store
        service: win.service
        i18n: win.i18n
    }
    StudioProfileTransferDialog {
        id: profileTransferDialog
        studioThemeScope: editorTheme
        popupZoom: win.uiScale
        profileManager: win.service && win.service.profiles ? win.service.profiles : null
        i18n: win.i18n
    }
    Popup {
        id: studioFileBrowserPopup
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: win.width
        height: win.height
        padding: 0
        margins: 0
        z: 10000
        modal: true
        focus: true
        closePolicy: Popup.NoAutoClose
        background: Item {}
        visible: !!(win.service && win.service.fileBrowser && win.service.fileBrowser.opened && win.service.fileBrowser.target === "studio")
        contentItem: Dashboard.FileBrowserOverlay {
            id: studioFileBrowser
            browserService: win.service ? win.service.fileBrowser : null
            theme: editorTheme.colors
            i18n: win.i18n
            targetName: "studio"
            uiScale: win.uiScale
        }
    }
    Dialog {
        id: resetDialog
        parent: studioRoot
        palette: studioRoot.palette
        scale: win.uiScale
        title: win.tr("studio.resetInvalidTitle", null, "Remplacer la configuration invalide ?")
        standardButtons: Dialog.Yes | Dialog.No
        modal: true
        onAccepted: win.store.resetBroken()
        header: Item {
            implicitHeight: resetDialogTitle.implicitHeight + 16
            StudioDialogDragHandle { anchors.fill: parent; dialog: resetDialog }
            Text {
                id: resetDialogTitle
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
                text: resetDialog.title
                color: editorTheme.colors.text
                font.pixelSize: 15
                font.bold: true
                elide: Text.ElideRight
            }
        }
    }
}
