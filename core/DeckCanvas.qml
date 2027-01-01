import QtQuick
import QtQuick.Controls
import "../modules/audio/waveform/Waveform.js" as Waveform
import "../widgets/ObsScene.js" as ObsScene
import "../widgets/ObsSceneGrid.js" as ObsSceneGrid
import "../widgets/ObsSource.js" as ObsSource
import "../widgets/ObsFilter.js" as ObsFilter
import "../widgets/ObsMacro.js" as ObsMacro
import "../widgets/GroupFrame.js" as GroupFrame
import "../widgets/MusicPlayer.js" as MusicPlayer
import "Swipe.js" as SwipeLogic
import "Overview.js" as OverviewLogic
import "Drawer.js" as DrawerLogic
import "../widgets"

Item {
    id: canvasRoot
    required property var service
    required property var deckStore
    required property string deckOutputName
    property bool windowedMode: false
    readonly property var i18n: (service && service.i18n) ? service.i18n : null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    anchors.fill: parent

    function openStudio() {
        if (!canvasRoot.service) return
        if (typeof canvasRoot.service.openStudioFromDeck === "function")
            canvasRoot.service.openStudioFromDeck(canvasRoot.deckOutputName)
        else {
            canvasRoot.service.overviewOpen = false
            canvasRoot.service.studioOpen = true
        }
    }
    function toggleWindowedMode() {
        if (!canvasRoot.service || typeof canvasRoot.service.setDisplayFullscreen !== "function" || !canvasRoot.deckOutputName) return false
        const cols = canvasRoot.deckStore ? canvasRoot.deckStore.canvasCols : 64
        const rows = canvasRoot.deckStore ? canvasRoot.deckStore.canvasRows : 18
        return canvasRoot.service.setDisplayFullscreen(canvasRoot.deckOutputName, canvasRoot.windowedMode, cols, rows)
    }

    Item {
        id:canvas
        width:canvasRoot.deckStore.canvasCols*20; height:canvasRoot.deckStore.canvasRows*20; anchors.centerIn:parent
        scale:Math.min(parent.width/width,parent.height/height)
        clip:true
        Rectangle {
            anchors.fill: parent
            z: -10
            visible: !!(canvasRoot.deckStore && canvasRoot.deckStore.theme && canvasRoot.deckStore.theme.bgGradient)
            gradient: Gradient {
                GradientStop { position: 0.0; color: canvasRoot.deckStore && canvasRoot.deckStore.theme ? canvasRoot.deckStore.theme.bg : "#090e18" }
                GradientStop { position: 1.0; color: (canvasRoot.deckStore && canvasRoot.deckStore.theme && canvasRoot.deckStore.theme.bgGradient) ? canvasRoot.deckStore.theme.bgGradient : "#090e18" }
            }
        }
        palette.window: canvasRoot.deckStore.theme.bg
        palette.base: canvasRoot.deckStore.theme.panel
        palette.text: canvasRoot.deckStore.theme.text
        palette.windowText: canvasRoot.deckStore.theme.text
        palette.button: canvasRoot.deckStore.theme.surface
        palette.buttonText: canvasRoot.deckStore.theme.text
        palette.highlight: canvasRoot.deckStore.theme.accent
        palette.highlightedText: canvasRoot.deckStore.theme.bg
        // Keep the existing delegates alive, moving them as a strip.
        property real pagePosition: 0
        property int committedIndex: -1
        property string committedPage: ""
        property int knownCount: 0
        property bool dragging: false
        property int swipeAxis: 0
        property point swipeOrigin
        property real swipeStartPos: 0
        property var swipeSamples: []
        property real lastSwipeVelocity: 0
        property real overviewProgress: canvasRoot.service.overviewOpen ? 1 : 0
        Behavior on overviewProgress { NumberAnimation { duration: Math.round(230*canvasRoot.deckStore.globalSettings.animationPercent/100); easing.type: Easing.InOutCubic } }
        readonly property bool wrapPages: canvasRoot.deckStore.globalSettings.wrapPages
        readonly property bool chromeAutoHideEnabled: canvasRoot.deckStore.globalSettings.chromeAutoHide === true
        readonly property int chromeAutoHideMs: Math.max(1000, Math.min(15000, (canvasRoot.deckStore.globalSettings.chromeAutoHideSeconds || 2) * 1000))
        readonly property bool showOverviewButtonEnabled: canvasRoot.deckStore.globalSettings.showOverviewButton === true
        readonly property bool showPageIndicatorEnabled: canvasRoot.deckStore.globalSettings.showPageIndicator === true
        property bool chromeAwake: true
        readonly property bool chromeIndicatorsVisible: !chromeAutoHideEnabled || chromeAwake || dragging || inOverview || (drawer && drawer.shown)
        property real _lastHoverX: -1
        property real _lastHoverY: -1
        function wakeChrome() {
            chromeAwake = true
            chromeHideTimer.interval = chromeAutoHideMs
            if (chromeAutoHideEnabled) chromeHideTimer.restart()
            else chromeHideTimer.stop()
        }
        Timer {
            id: chromeHideTimer
            interval: canvas.chromeAutoHideMs
            repeat: false
            onTriggered: {
                if (canvas.chromeAutoHideEnabled && !canvas.dragging && !canvas.inOverview && !(drawer && drawer.shown))
                    canvas.chromeAwake = false
            }
        }
        onChromeAutoHideEnabledChanged: wakeChrome()
        onChromeAutoHideMsChanged: if (chromeAutoHideEnabled) wakeChrome()
        onShowOverviewButtonEnabledChanged: if (showOverviewButtonEnabled) wakeChrome()
        onShowPageIndicatorEnabledChanged: if (showPageIndicatorEnabled) wakeChrome()
        onDraggingChanged: wakeChrome()
        onInOverviewChanged: wakeChrome()
        onCommittedIndexChanged: wakeChrome()
        onCommittedPageChanged: wakeChrome()
        onKnownCountChanged: wakeChrome()
        // Passive hover observer: ignore stationary synthetic hover updates triggered by child repaints/relayouts.
        HoverHandler {
            acceptedDevices: PointerDevice.AllDevices
            onHoveredChanged: if (!hovered) { canvas._lastHoverX = -1; canvas._lastHoverY = -1 }
            onPointChanged: {
                if (!hovered) return
                const px = point.scenePosition.x
                const py = point.scenePosition.y
                if (canvas._lastHoverX < 0 || Math.abs(px - canvas._lastHoverX) >= 2 || Math.abs(py - canvas._lastHoverY) >= 2) {
                    canvas._lastHoverX = px
                    canvas._lastHoverY = py
                    canvas.wakeChrome()
                }
            }
        }
        readonly property real topGestureStripHeight: DrawerLogic.edgeHeight(canvasRoot.deckStore.globalSettings.gestureStripHeight,drawer.available)
        readonly property alias drawerController: drawer
        property int dockRevision: 0
        readonly property var topDockRects: {
            canvasRoot.deckStore.revision; dockRevision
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
            canvasRoot.deckStore.revision; dockRevision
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
                    canvasRoot.deckStore.choosePage(item.pid)
                    return true
                }
            }
            if (accountId && typeof canvasRoot.service.favoritesForAccount === "function") {
                const sourceFav = canvasRoot.service.favoritesForAccount(accountId)
                if (sourceFav && sourceFav.profileLive(channel)) {
                    for (let i=0; i<widgetRepeater.count; i++) {
                        const item = widgetRepeater.itemAt(i)
                        if (item && item.requestExternalFavoritePlayback(channel)) {
                            canvasRoot.deckStore.choosePage(item.pid)
                            return true
                        }
                    }
                }
            }
            return false
        }
        onWrapPagesChanged: {
            dragging=false;swipeAxis=0;if(settle)settle.stop();pagePosition=Math.max(0,canvasRoot.deckStore.pageIndex(canvasRoot.deckStore.currentPage))
        }
        function stripIndex(index) {return SwipeLogic.displayIndex(index,pagePosition,knownCount,wrapPages)}
        readonly property bool inOverview: canvasRoot.service.overviewOpen || overviewProgress > 0
        readonly property var overviewGrid: OverviewLogic.layout(canvasRoot.deckStore.pages.count,width,height)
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
            store: canvasRoot.deckStore
            theme: canvasRoot.deckStore.theme
            i18n: canvasRoot.i18n
            zoomFactor: canvas.scale
        }
        readonly property alias deletionDialog: deletion
        property var removalSelection: null
        function selectRemoval(kind, id) {
            if (!canvasRoot.service.overviewOpen || threeFinger.active || deletion.visible) return
            if (kind === "page" && canvasRoot.deckStore.pages.count <= 1) {
                overviewHint = canvasRoot.tr("deck.overview.keepOnePage", null, "Conserver au moins une page")
                return
            }
            const label = kind === "page" ? canvasRoot.deckStore.pages.get(canvasRoot.deckStore.pageIndex(id)).name
                : canvasRoot.deckStore.widget(id).label || canvasRoot.deckStore.spec(canvasRoot.deckStore.widget(id).kind).name
            removalSelection = {kind:kind, id:id, label:label}
            forceActiveFocus()
        }
        function deleteSelection() {
            const item = removalSelection
            if (!item || !canvasRoot.service.overviewOpen || threeFinger.active || dragPageId || dragWidgetId) return
            removalSelection = null
            deletion.request(item.kind, item.id, true)
        }
        onWidgetModeChanged: removalSelection = null
        Keys.onPressed: event => {
            if (event.key === Qt.Key_S && (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier)) {
                event.accepted = true
                if (!event.isAutoRepeat) canvasRoot.openStudio()
                return
            }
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
            if(!canvasRoot.service.overviewOpen || overviewProgress<0.99 || !widgetMode || threeFinger.active || dragWidgetId!=="")return false
            let w=canvasRoot.deckStore.widget(id)
            if(!w)return false
            let r=cardRect(canvasRoot.deckStore.pageIndex(w.pid)),unit=r.w/canvasRoot.deckStore.canvasCols
            dragWidgetId=id;widgetOrigin=p;widgetAnchor=Qt.point((p.x-r.x)/unit-w.gx,(p.y-r.y-r.title)/unit-w.gy)
            overviewHint="";return true
        }
        function moveWidget(p) {
            if(!dragWidgetId)return
            let w=canvasRoot.deckStore.widget(dragWidgetId)
            if(!w){resetWidgetDrag();return}
            let dx=p.x-widgetOrigin.x,dy=p.y-widgetOrigin.y
            if(!widgetDragging)widgetDragging=OverviewLogic.isDrag(dx,dy)
            if(!widgetDragging)return
            widgetOffset=Qt.point(dx,dy)
            let d=OverviewLogic.widgetDrop(overviewGrid,p.x,p.y,widgetAnchor.x,widgetAnchor.y,w.gw,w.gh,canvasRoot.deckStore.canvasCols,canvasRoot.deckStore.canvasRows)
            widgetDrop=d
            widgetDropValid=!!(d && canvasRoot.deckStore.canMoveWidgetTo(dragWidgetId,canvasRoot.deckStore.pages.get(d.index).pid,d.gx,d.gy))
        }
        function finishWidget(p) {
            if(!dragWidgetId)return
            moveWidget(p)
            let id=dragWidgetId,w=canvasRoot.deckStore.widget(id),d=widgetDrop,valid=widgetDropValid,moving=widgetDragging
            resetWidgetDrag()
            if(!w)return
            if(moving){
                if(valid && d && canvasRoot.deckStore.moveWidgetTo(id,canvasRoot.deckStore.pages.get(d.index).pid,d.gx,d.gy))overviewHint=canvasRoot.tr("deck.overview.widgetMoved", null, "Widget déplacé")
                else overviewHint=canvasRoot.tr("deck.overview.moveCanceled", null, "Emplacement indisponible : déplacement annulé")
            }else{
                canvasRoot.deckStore.choosePage(w.pid);canvasRoot.deckStore.selectedWidget=id;canvasRoot.service.overviewOpen=false
            }
        }
        function cardRect(i) { return OverviewLogic.card(overviewGrid,Math.max(0,i)) }
        function resetCardDrag() {
            dragPageId=""; dragOffset=Qt.point(0,0); cardDragging=false; dropIndex=-1
        }
        function beginCard(id, p) {
            if (!canvasRoot.service.overviewOpen || overviewProgress < 0.99 || threeFinger.active || dragPageId!=="") return false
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
            if(moving){if(dest>=0)canvasRoot.deckStore.movePageTo(id,dest)}
            else if(dest!==-2 && OverviewLogic.hit(overviewGrid,p.x,p.y)===canvasRoot.deckStore.pageIndex(id)){
                canvasRoot.deckStore.choosePage(id);canvasRoot.service.overviewOpen=false
            }
        }
        Connections {
            target:canvasRoot.service
            function onOverviewOpenChanged() {
                canvas.removalSelection = null
                if (deletion) deletion.close()
                canvas.resetCardDrag()
                canvas.resetWidgetDrag()
                canvas.overviewHint=""
                if(canvasRoot.service.overviewOpen)canvas.widgetMode=false
                canvas.cancelSwipe()
                settle.stop()
                canvas.pagePosition=Math.max(0,canvasRoot.deckStore.pageIndex(canvasRoot.deckStore.currentPage))
                if(canvasRoot.service.overviewOpen)canvas.forceActiveFocus()
            }
        }
        Keys.onEscapePressed: { if(drawer.shown)drawer.setOpened(false);else if(canvasRoot.service.overviewOpen)canvasRoot.service.overviewOpen=false }
        DragHandler {
            id: threeFinger
            enabled: canvasRoot.deckStore.globalSettings.overviewGesture
            target: null
            acceptedDevices: PointerDevice.TouchScreen
            minimumPointCount: 3
            maximumPointCount: 3
            grabPermissions: PointerHandler.CanTakeOverFromAnything | PointerHandler.ApprovesCancellation
            property bool triggered: false
            property bool wasOpen: false
            onActiveChanged: {
                if(active){canvas.removalSelection=null;triggered=false;wasOpen=canvasRoot.service.overviewOpen;topDrawerGesture.cancelGesture();drawer.reset();canvas.cancelSwipe();canvas.resetCardDrag();canvas.resetWidgetDrag()}
            }
            yAxis.onActiveValueChanged: {
                if(threeFinger.active && !threeFinger.triggered && OverviewLogic.gesture(threeFinger.activeTranslation.x,threeFinger.activeTranslation.y,threeFinger.wasOpen,canvasRoot.deckStore.globalSettings.overviewThreshold)) {
                    threeFinger.triggered=true;canvasRoot.service.overviewOpen=!threeFinger.wasOpen
                }
            }
        }
        NumberAnimation {
            id: settle
            target: canvas
            property: "pagePosition"
            easing.type: Easing.OutQuint
            duration: 230
            onFinished: canvas.pagePosition = Math.max(0,canvas.committedIndex)
        }
        function animateTo(index) {
            settle.stop()
            const vx = lastSwipeVelocity
            lastSwipeVelocity = 0
            const ms=SwipeLogic.duration(pagePosition-index,canvasRoot.deckStore.globalSettings.animationPercent,vx,width)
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
            let next = Math.max(0, canvasRoot.deckStore.pageIndex(canvasRoot.deckStore.currentPage))
            let count = canvasRoot.deckStore.pages.count
            if (next === committedIndex && committedPage === canvasRoot.deckStore.currentPage && count === knownCount) return
            let initial = committedIndex < 0
            let structural = count !== knownCount || (committedPage === canvasRoot.deckStore.currentPage && next !== committedIndex)
            const previous=committedIndex
            // External commands during a settling animation start from a canonical page.
            if(settle.running){settle.stop();pagePosition=Math.max(0,previous)}
            const target=SwipeLogic.transitionTarget(previous,next,canvasRoot.deckStore.navigationStep,count,wrapPages)
            dragging = false
            swipeAxis = 0
            committedIndex = next
            committedPage = canvasRoot.deckStore.currentPage
            knownCount = count
            if (inOverview || initial || structural || Math.abs(previous-target)>1 || Math.abs(pagePosition-target)>1.01) {
                settle.stop()
                pagePosition = next
            } else animateTo(target)
        }
        function beginSwipe(point) {
            if (inOverview || threeFinger.active || dragging || canvasRoot.deckStore.pages.count < 2) return false
            if (settle.running) {
                settle.stop()
                swipeStartPos = pagePosition
            } else {
                swipeStartPos = committedIndex
            }
            swipeOrigin = point
            swipeAxis = 0
            swipeSamples = [{ x: point.x, t: Date.now() }]
            lastSwipeVelocity = 0
            dragging = true
            return true
        }
        function moveSwipe(point) {
            if (!dragging) return
            const now = Date.now()
            swipeSamples.push({ x: point.x, t: now })
            if (swipeSamples.length > 8) swipeSamples.shift()
            let dx = point.x - swipeOrigin.x
            let dy = point.y - swipeOrigin.y
            if (swipeAxis === 0) swipeAxis = SwipeLogic.axis(dx, dy)
            if (swipeAxis === 1) pagePosition = SwipeLogic.position(swipeStartPos, dx, width, knownCount, wrapPages)
        }
        function endSwipe() {
            if (!dragging) return
            const vx = swipeAxis === 1 ? SwipeLogic.velocity(swipeSamples, Date.now()) : 0
            lastSwipeVelocity = vx
            let dest = swipeAxis === 1 ? SwipeLogic.destination(committedIndex, pagePosition, knownCount, canvasRoot.deckStore.globalSettings.swipeThreshold, wrapPages, vx, width) : committedIndex
            dragging = false
            swipeAxis = 0
            swipeSamples = []
            if (dest !== committedIndex) canvasRoot.deckStore.choosePage(canvasRoot.deckStore.pages.get(SwipeLogic.canonical(dest,knownCount)).pid,dest-committedIndex)
            else animateTo(committedIndex)
        }
        function cancelSwipe() {
            if (!dragging) return
            dragging = false
            swipeAxis = 0
            swipeSamples = []
            lastSwipeVelocity = 0
            animateTo(committedIndex)
        }
        Connections {
            target: canvasRoot.deckStore
            function onCurrentPageChanged() { canvas.removalSelection = null; if (deletion) deletion.close(); canvas.syncPage() }
            function onRevisionChanged() { canvas.removalSelection = null; canvas.syncPage(); if(canvas.dragPageId || canvas.dragWidgetId){canvas.resetCardDrag();canvas.resetWidgetDrag()} }
        }
        Component.onCompleted: { syncPage(); wakeChrome() }
        SwipeSurface { navigation: canvas; enabled: !canvas.inOverview && canvasRoot.deckStore.pages.count > 0 }
        // Empty display state when a newly activated secondary screen has 0 pages yet.
        Column {
            anchors.centerIn: parent
            spacing: 6
            visible: canvasRoot.deckStore.pages.count === 0 && !canvas.inOverview
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: canvasRoot.tr("deck.emptyTitle", { output: canvasRoot.deckOutputName }, "Écran " + canvasRoot.deckOutputName + " · Mode Deck actif")
                color: canvasRoot.deckStore.theme.text
                font.pixelSize: 22
                font.bold: true
                textFormat: Text.PlainText
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: canvasRoot.tr("deck.emptyDetail", null, "Aucune page configurée dans ce profil — ajoute des pages dans Studio.")
                color: canvasRoot.deckStore.theme.muted
                font.pixelSize: 14
                textFormat: Text.PlainText
            }
        }
        // Frames underneath the existing live widgets (no duplicate players).
        Repeater {
            model: canvasRoot.deckStore.pages
            delegate: Rectangle {
                required property int index
                required property string pid
                readonly property var r: canvas.cardRect(index)
                readonly property bool moving: canvas.cardDragging && canvas.dragPageId===pid
                x:r.x+(moving?canvas.dragOffset.x:0); y:r.y+r.title+(moving?canvas.dragOffset.y:0)
                width:r.w; height:r.h; radius:6
                color:canvasRoot.deckStore.theme.panel; border.color:pid===canvasRoot.deckStore.currentPage?canvasRoot.deckStore.theme.accent:canvasRoot.deckStore.theme.border
                border.width:2; visible:canvas.overviewProgress>0; opacity:canvas.overviewProgress
                z:moving?3:1
            }
        }
        Repeater {
            id: widgetRepeater
            model:canvasRoot.deckStore.widgets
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
                readonly property int pageIndex: { canvasRoot.deckStore.revision; return canvasRoot.deckStore.pageIndex(pid) }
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
                visible: pageIndex >= 0 && (canvas.inOverview || pid === canvasRoot.deckStore.currentPage || Math.abs(canvas.stripIndex(pageIndex) - canvas.pagePosition) < 1)
                enabled: !canvas.inOverview && !drawer.shown && pid === canvasRoot.deckStore.currentPage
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
                    anchors.fill:parent; service:canvasRoot.service; store:canvasRoot.deckStore; theme:canvasRoot.deckStore.theme
                    kind:widget.kind; widgetId:widget.wid; label:widget.label; path:widget.path; hiddenJson:widget.hiddenJson
                    favoritePrefs:widget.favoritePrefs
                    waveformPrefs:{ canvasRoot.deckStore.revision; return widget.kind==="audio_waveform" ? Waveform.effective(canvasRoot.deckStore,widget.wid,widget.waveformPrefs) : "{}" }
                    obsScenePrefs:{ canvasRoot.deckStore.revision; return widget.kind==="obs_scene" ? ObsScene.effective(canvasRoot.deckStore,widget.wid) : "{}" }
                    obsSceneGridPrefs:{ canvasRoot.deckStore.revision; return widget.kind==="obs_scene_grid" ? ObsSceneGrid.effective(canvasRoot.deckStore,widget.wid) : "{}" }
                    obsSourcePrefs:{ canvasRoot.deckStore.revision; return ObsSource.isSourceKind(widget.kind) ? ObsSource.effective(canvasRoot.deckStore,widget.wid,widget.kind) : "{}" }
                    obsFilterPrefs:{ canvasRoot.deckStore.revision; return ObsFilter.isFilterKind(widget.kind) ? ObsFilter.effective(canvasRoot.deckStore,widget.wid,widget.kind) : "{}" }
                    obsMacroPrefs:{ canvasRoot.deckStore.revision; return widget.kind==="obs_macro" ? ObsMacro.effective(canvasRoot.deckStore,widget.wid) : "{}" }
                    groupFramePrefs:{ canvasRoot.deckStore.revision; return widget.kind==="group_frame" ? GroupFrame.effective(canvasRoot.deckStore,widget.wid) : "{}" }
                    musicPlayerPrefs:{ canvasRoot.deckStore.revision; return widget.kind==="music_player" ? MusicPlayer.effective(canvasRoot.deckStore,widget.wid) : "{}" }
                    musicLibraryRevision: canvasRoot.deckStore.musicLibraryRevision
                    onMusicPlaylistRequested: plId => canvasRoot.deckStore.setPluginSetting(widget.wid, MusicPlayer.contract, "activePlaylist", plId)
                    onMusicSettingRequested: (key, val) => canvasRoot.deckStore.setPluginSetting(widget.wid, MusicPlayer.contract, key, val)
                    onMusicLibraryChanged: canvasRoot.deckStore.notifyMusicLibraryChanged()
                    titleVAlign:widget.titleVAlign
                    showTitle:!widget.monitorHideTitle
                    onFavoritePrefsRequested: value => canvasRoot.deckStore.setOption(widget.wid,"favoritePrefs",value)
                    audioOrderJson:widget.audioOrderJson
                    onAudioOrderRequested: order => canvasRoot.deckStore.setOption(widget.wid,"audioOrderJson",order)
                    showInputs:widget.showInputs; showOutputs:widget.showOutputs; showApps:widget.showApps
                    valueSize:widget.fontSize; activePage:widget.pid===canvasRoot.deckStore.currentPage
                    latencyProfile:widget.latencyProfile
                    twitchAccountId:widget.twitchAccountId
                    twitchToolbarShowBorder:widget.twitchToolbarShowBorder
                    twitchToolbarOpacity:widget.twitchToolbarOpacity
                    twitchToolbarEnabled:widget.twitchToolbarEnabled
                    twitchToolbarPreview:canvasRoot.deckStore.twitchToolbarPreview && canvasRoot.deckStore.twitchToolbarPreview.wid===widget.wid ? canvasRoot.deckStore.twitchToolbarPreview.alpha : null
                    monitorSpec: canvasRoot.deckStore.spec(widget.kind)
                    monitorOptions: ({monitorSource:widget.monitorSource,monitorStyle:widget.monitorStyle,monitorInterval:widget.monitorInterval,monitorHistory:widget.monitorHistory,monitorMin:widget.monitorMin,monitorMax:widget.monitorMax,monitorWarn:widget.monitorWarn,monitorCritical:widget.monitorCritical,monitorColor:widget.monitorColor,monitorWarnColor:widget.monitorWarnColor,monitorCriticalColor:widget.monitorCriticalColor,monitorBg:widget.monitorBg,monitorBorder:widget.monitorBorder,monitorRadius:widget.monitorRadius,monitorBorderWidth:widget.monitorBorderWidth,monitorTransparent:widget.monitorTransparent,monitorUseGlobalDesign:widget.monitorUseGlobalDesign,monitorHideTitle:widget.monitorHideTitle,monitorStats:widget.monitorStats,monitorUnit:widget.monitorUnit,monitorLegend:widget.monitorLegend})
                    monitorDemoValue: canvasRoot.deckStore.monitorSimulationPreview && canvasRoot.deckStore.monitorSimulationPreview.wid===widget.wid ? canvasRoot.deckStore.monitorSimulationPreview.value : null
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
                horizontalAllowed:canvasRoot.deckStore.globalSettings.gestureStripHeight>0
                openOnCenterTap:true
            }
            Rectangle {
                objectName: "topDrawerHandle"
                visible:drawer.available && !drawer.shown
                anchors.horizontalCenter:parent.horizontalCenter; anchors.top:parent.top; anchors.topMargin:3
                width:44; height:3; radius:2; color:canvasRoot.deckStore.theme.muted
                opacity: canvas.chromeIndicatorsVisible ? 0.7 : 0.0
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
        }
        WidgetDrawer { id:drawer; anchors.fill:parent; z:120; service:canvasRoot.service; store:canvasRoot.deckStore; navigation:canvas; onShownChanged: canvas.wakeChrome() }
        FileBrowserOverlay {
            id: deckFileBrowser
            z: 130
            browserService: canvasRoot.service ? canvasRoot.service.fileBrowser : null
            theme: canvasRoot.deckStore ? canvasRoot.deckStore.theme : null
            i18n: canvasRoot.i18n
            targetName: "deck"
            uiScale: 1.0
        }
        // Small alternative entry point for mice or compositor-intercepted gestures.
        Button {
            objectName: "overviewEntryButton"
            z:110; visible:!canvas.inOverview && canvasRoot.deckStore.globalSettings.showOverviewButton
            enabled: canvas.chromeIndicatorsVisible || opacity > 0.05
            x: DrawerLogic.overviewButtonX(canvas.width, canvas.topDockRects)
            anchors.top:parent.top; anchors.topMargin:3
            width:28; height:24; text:"▦"; font.pixelSize:15
            opacity: canvas.chromeIndicatorsVisible ? 0.72 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Accessible.name: canvasRoot.tr("deck.overview.entryAccessible", null, "Vue d’ensemble des pages")
            onClicked: { canvas.wakeChrome(); canvasRoot.service.overviewOpen=true }
        }
        // Optional non-interactive page indicator, no gesture interception.
        Rectangle {
            objectName: "pageIndicatorPill"
            z:105; visible:!canvas.inOverview && !canvas.chatKeyboardVisible && canvasRoot.deckStore.globalSettings.showPageIndicator && canvasRoot.deckStore.pages.count>1
            anchors.bottom:parent.bottom; anchors.horizontalCenter:parent.horizontalCenter; anchors.bottomMargin:3
            width:pageDots.width+12; height:18; radius:9; color:canvasRoot.deckStore.theme.panel
            opacity: canvas.chromeIndicatorsVisible ? 0.88 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Row {
                id:pageDots; anchors.centerIn:parent; spacing:5
                Repeater {
                    model:canvasRoot.deckStore.pages.count
                    delegate: Rectangle {
                        required property int index
                        width:index===canvas.committedIndex?12:5; height:5; radius:3
                        color:index===canvas.committedIndex?canvasRoot.deckStore.theme.accent:canvasRoot.deckStore.theme.muted
                    }
                }
            }
        }
        // Passive top-level pointer observer: wakes chrome on any click/tap over widgets without stealing input.
        Item {
            objectName: "chromePointerObserver"
            anchors.fill: parent
            z: 190
            visible: !canvas.inOverview
            PointHandler {
                acceptedButtons: Qt.AllButtons
                grabPermissions: PointerHandler.ApprovesTakeOverByAnything
                onActiveChanged: if (active) canvas.wakeChrome()
                onPointChanged: if (active) canvas.wakeChrome()
            }
        }
        Item {
            anchors.fill:parent; z:200; visible:canvas.inOverview
            opacity:canvas.overviewProgress
            // Block activation of controls inside live previews.
            MouseArea { anchors.fill:parent; acceptedButtons:Qt.AllButtons }
            Repeater {
                model:canvasRoot.deckStore.pages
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
                            color:canvasRoot.deckStore.theme.surface
                            Text { anchors.fill:parent; anchors.leftMargin:7; anchors.rightMargin:7; verticalAlignment:Text.AlignVCenter; elide:Text.ElideRight; text:(cardHit.index+1)+"  ·  "+cardHit.name; color:cardHit.pid===canvasRoot.deckStore.currentPage?canvasRoot.deckStore.theme.accent:canvasRoot.deckStore.theme.text; font.pixelSize:13; font.bold:true; textFormat:Text.PlainText }
                        }
                        Rectangle {
                            anchors.fill:parent; color:"transparent"; radius:5
                            border.width:cardHit.moving || (canvas.cardDragging && canvas.dropIndex===cardHit.index)?3:1
                            border.color:cardHit.moving || (canvas.cardDragging && canvas.dropIndex===cardHit.index) || cardHit.pid===canvasRoot.deckStore.currentPage?canvasRoot.deckStore.theme.accent:canvasRoot.deckStore.theme.border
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
                model: canvasRoot.deckStore.widgets
                delegate: Item {
                    id: widgetHit
                    required property string wid
                    required property string pid
                    required property real gx; required property real gy; required property real gw; required property real gh
                    readonly property var r: { canvasRoot.deckStore.revision; return canvas.cardRect(canvasRoot.deckStore.pageIndex(pid)) }
                    readonly property real unit: r.w/canvasRoot.deckStore.canvasCols
                    x:r.x+gx*unit; y:r.y+r.title+gy*unit; width:gw*unit; height:gh*unit
                    visible:canvas.widgetMode && canvas.inOverview; z:4
                    Rectangle {
                        x:canvas.widgetDragging && canvas.dragWidgetId===widgetHit.wid?canvas.widgetOffset.x:0
                        y:canvas.widgetDragging && canvas.dragWidgetId===widgetHit.wid?canvas.widgetOffset.y:0
                        width:parent.width; height:parent.height; color:"transparent"; border.width:1
                        border.color:canvasRoot.deckStore.theme.accent; radius:2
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
                readonly property real unit:r?r.w/canvasRoot.deckStore.canvasCols:0
                visible:canvas.widgetDragging && r!==null
                x:r?r.x+canvas.widgetDrop.gx*unit:0; y:r?r.y+r.title+canvas.widgetDrop.gy*unit:0
                width:r?canvas.widgetDrop.gw*unit:0; height:r?canvas.widgetDrop.gh*unit:0
                z:5; color:"transparent"; border.width:3; border.color:canvas.widgetDropValid?canvasRoot.deckStore.theme.accent:"#ef7777"
            }
            Rectangle {
                anchors.top:parent.top; anchors.left:parent.left; anchors.right:parent.right
                height:40; color:canvasRoot.deckStore.theme.panel; z:6
                Text {
                    id: overviewTitle
                    anchors.left:parent.left; anchors.leftMargin:14; anchors.verticalCenter:parent.verticalCenter
                    text: canvasRoot.tr("deck.overview.title", { count: canvasRoot.deckStore.pages.count }, "VUE D’ENSEMBLE  ·  " + canvasRoot.deckStore.pages.count + " pages")
                    font.pixelSize:15; font.bold:true; color:canvasRoot.deckStore.theme.accent
                    textFormat:Text.PlainText
                }
                Button {
                    visible: !!canvas.removalSelection
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: overviewTitle.right; anchors.leftMargin: 12
                    anchors.right: overviewActionsRow.left; anchors.rightMargin: 12
                    height: 34
                    text: canvas.removalSelection ? canvasRoot.tr("deck.overview.deleteSelection", { label: canvas.removalSelection.label }, "Supprimer · " + canvas.removalSelection.label) : ""
                    background: Rectangle { radius: 6; color: canvasRoot.deckStore.theme.surface; border.color: canvasRoot.deckStore.theme.accent }
                    contentItem: Text { text: parent.text; textFormat: Text.PlainText; color: canvasRoot.deckStore.theme.text; font.pixelSize: 13; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    onClicked: canvas.deleteSelection()
                }
                Text {
                    visible: !canvas.removalSelection
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: overviewTitle.right; anchors.leftMargin: 12
                    anchors.right: overviewActionsRow.left; anchors.rightMargin: 12
                    horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    text: canvas.overviewHint || (canvas.widgetMode ? canvasRoot.tr("deck.overview.hintWidgets", null, "Glisser pour déplacer · Appui long pour sélectionner") : canvasRoot.tr("deck.overview.hintPages", null, "Toucher pour ouvrir · Glisser · Appui long pour sélectionner"))
                    font.pixelSize: 13; color: canvasRoot.deckStore.theme.text; textFormat: Text.PlainText
                }
                Row {
                    id: overviewActionsRow
                    anchors.right:parent.right; anchors.rightMargin:8; anchors.verticalCenter:parent.verticalCenter; spacing:6
                    Button {
                        objectName: "overviewOpenStudioButton"
                        width: 74; height: 30; text: canvasRoot.tr("deck.overview.studioButton", null, "Studio")
                        Accessible.name: canvasRoot.tr("deck.overview.studioAccessible", null, "Ouvrir EdgeDeck Studio")
                        background: Rectangle { radius: 5; color: parent.down ? canvasRoot.deckStore.theme.accent : canvasRoot.deckStore.theme.surface; border.width: 1; border.color: canvasRoot.deckStore.theme.accent }
                        contentItem: Text { text: parent.text; textFormat: Text.PlainText; font.pixelSize: 13; font.bold: true; color: parent.down ? canvasRoot.deckStore.theme.bg : canvasRoot.deckStore.theme.accent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        onClicked: canvasRoot.openStudio()
                    }
                    Button {
                        objectName: "overviewToggleWindowedButton"
                        visible: canvasRoot.deckOutputName.length > 0 && !!canvasRoot.service && typeof canvasRoot.service.setDisplayFullscreen === "function"
                        width: 92; height: 30
                        text: canvasRoot.windowedMode ? canvasRoot.tr("deck.overview.fullscreenButton", null, "Plein écran") : canvasRoot.tr("deck.overview.windowedButton", null, "Fenêtre")
                        Accessible.name: canvasRoot.windowedMode ? canvasRoot.tr("deck.overview.fullscreenAccessible", null, "Passer ce Deck en plein écran") : canvasRoot.tr("deck.overview.windowedAccessible", null, "Passer ce Deck en mode fenêtre")
                        background: Rectangle { radius: 5; color: parent.down ? canvasRoot.deckStore.theme.border : canvasRoot.deckStore.theme.surface; border.width: 1; border.color: canvasRoot.deckStore.theme.border }
                        contentItem: Text { text: parent.text; textFormat: Text.PlainText; font.pixelSize: 13; color: canvasRoot.deckStore.theme.text; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                        onClicked: canvasRoot.toggleWindowedMode()
                    }
                    Button { width:72; height:30; text:canvasRoot.tr("deck.overview.pagesMode", null, "Pages"); highlighted:!canvas.widgetMode; onClicked:{canvas.resetWidgetDrag();canvas.resetCardDrag();canvas.widgetMode=false;canvas.overviewHint=""} }
                    Button { width:78; height:30; text:canvasRoot.tr("deck.overview.widgetsMode", null, "Widgets"); highlighted:canvas.widgetMode; onClicked:{canvas.resetWidgetDrag();canvas.resetCardDrag();canvas.widgetMode=true;canvas.overviewHint=""} }
                    Button { width:74; height:30; text:canvasRoot.tr("deck.overview.close", null, "Fermer"); onClicked:canvasRoot.service.overviewOpen=false }
                }
            }
        }
    }
}
