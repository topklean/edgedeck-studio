import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import "../core/Audio.js" as AudioLogic
import "../modules/audio" as Audio
import "../core/Swipe.js" as SwipeLogic
import "../core" as CoreUi
import "../design/Tokens.js" as Tokens
import "../design" as Design
Design.EdgeSurface {
    id: mixer
    required property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    property var nodes: []
    property string hiddenJson: "[]"
    property string selectionJson: ""
    property string orderJson: "[]"
    signal orderRequested(string order)
    property bool showInputs: true
    property bool showOutputs: true
    property bool showApps: true
    property var navigation: null
    property bool coqueStyle: false
    property bool frameless: false
    property bool peakActive: true
    property var peakBroker: null
    readonly property bool showPeakMeter: theme.audioPeakMeter !== false
    property var keyFor
    readonly property var visibleNodes: AudioLogic.ordered(AudioLogic.visible(nodes,hiddenJson,showInputs,showOutputs,showApps,selectionJson),orderJson)
    property int dragIndex: -1
    property int targetIndex: -1
    property real pointerX: 0
    property real pointerStartX: 0
    property real startScrollX: 0
    property real dragStripWidth: 0
    readonly property real dragOffset: dragIndex < 0 ? 0 : pointerX-pointerStartX+scroll.contentX-startScrollX
    function beginOrder(index, x, stripWidth) {
        if (dragIndex >= 0 || visibleNodes.length < 2 || index < 0 || index >= visibleNodes.length || stripWidth <= 0) return false
        scroll.cancelFlick()
        pointerStartX=x; pointerX=x; startScrollX=scroll.contentX; dragStripWidth=stripWidth
        targetIndex=index; dragIndex=index
        return true
    }
    function updateOrder(x) {
        if (dragIndex < 0) return
        pointerX=x
        targetIndex=AudioLogic.reorderTarget(dragIndex*(dragStripWidth+strips.spacing)+dragStripWidth/2+dragOffset,dragStripWidth,strips.spacing,visibleNodes.length)
    }
    function endOrder(commit) {
        if (dragIndex < 0) return
        let next=commit ? AudioLogic.movedOrder(visibleNodes,orderJson,dragIndex,targetIndex) : null
        dragIndex=-1; targetIndex=-1
        if (next !== null) orderRequested(next)
    }
    onVisibleNodesChanged: if (dragIndex >= 0) endOrder(false)
    onEnabledChanged: if (!enabled && dragIndex >= 0) endOrder(false)
    onWidthChanged: if (dragIndex >= 0) endOrder(false)
    Timer {
        interval: 16; repeat: true; running: mixer.dragIndex >= 0
        onTriggered: {
            let x=scroll.mapFromItem(mixer,mixer.pointerX,0).x
            let delta=AudioLogic.reorderScrollStep(x,scroll.width)
            if(delta!==0) {
                scroll.contentX=AudioLogic.scrollOffset(scroll.contentX,-delta,scroll.contentWidth,scroll.width)
                mixer.updateOrder(mixer.pointerX)
            }
        }
    }
    color: Tokens.widgetFill(theme, theme.panel, frameless)
    border.color: theme.border
    border.width: Tokens.widgetBorder(theme, 1, frameless)
    radius: frameless ? (coqueStyle ? Tokens.audioCoqueRadius : Tokens.widgetRadius) : Tokens.familyRadius(theme, "widgetShape", coqueStyle ? Tokens.audioCoqueRadius : Tokens.widgetRadius, width, height); clip: true
    CoreUi.SwipeSurface { navigation: mixer.frameless ? null : mixer.navigation }
    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: mixer.border.width
        radius: Math.max(0, mixer.radius - mixer.border.width)
        ColumnLayout {
            anchors.fill: parent; anchors.margins: mixer.frameless ? 4 : 8; spacing: 5
        RowLayout {
            Layout.fillWidth: true
            visible: !mixer.frameless
            Text { Layout.fillWidth: true; visible: !mixer.frameless; text: mixer.tr("widget.audio.title", { count: mixer.visibleNodes.length }, "MIXEUR AUDIO · " + mixer.visibleNodes.length); color: mixer.theme.accent; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight }
            Button {
                id: prevButton
                visible: !mixer.frameless && scroll.contentWidth > scroll.width + 1
                enabled: scroll.contentX > 1
                text: "‹"; Layout.preferredWidth: 34; Layout.preferredHeight: 26
                onClicked: scroll.contentX = Math.max(0, scroll.contentX - Math.max(70, scroll.width * .75))
                Accessible.name: mixer.tr("widget.audio.prevTracks", null, "Pistes précédentes")
            }
            Button {
                id: nextButton
                visible: !mixer.frameless && scroll.contentWidth > scroll.width + 1
                enabled: scroll.contentX < scroll.contentWidth - scroll.width - 1
                text: "›"; Layout.preferredWidth: 34; Layout.preferredHeight: 26
                onClicked: scroll.contentX = Math.min(scroll.contentWidth - scroll.width, scroll.contentX + Math.max(70, scroll.width * .75))
                Accessible.name: mixer.tr("widget.audio.nextTracks", null, "Pistes suivantes")
            }
        }
        Flickable {
            id: scroll
            Layout.fillWidth: true; Layout.fillHeight: true; clip: true
            contentWidth: Math.max(width, strips.implicitWidth); contentHeight: height
            flickableDirection: Flickable.HorizontalFlick; boundsBehavior: Flickable.StopAtBounds
            // The drawer has no page navigation; blank areas use native horizontal flicking.
            interactive: mixer.frameless && contentWidth > width + 1 && mixer.dragIndex < 0
            onContentWidthChanged: contentX = AudioLogic.scrollOffset(contentX, 0, contentWidth, width)
            onWidthChanged: contentX = AudioLogic.scrollOffset(contentX, 0, contentWidth, width)
            ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded; interactive: true }
            CoreUi.SwipeSurface { navigation: mixer.frameless ? null : mixer.navigation }
            Row {
                id: strips; height: Math.max(0, scroll.height-8); spacing: 5
                Repeater {
                    model: mixer.visibleNodes
                    Rectangle {
                        id: strip
                        required property var modelData
                        required property int index
                        readonly property var node: modelData
                        readonly property bool usable: node && node.ready && node.audio !== null
                        width: Tokens.audioStripWidth(mixer.theme, scroll.width, mixer.visibleNodes.length, strips.spacing)
                        height: strips.height; radius: mixer.coqueStyle ? Tokens.audioCoqueStripRadius : Tokens.audioStripRadius; color: mixer.theme.surface
                        border.width: mixer.frameless ? 0 : 1
                        border.color: mixer.theme.border
                        Rectangle {
                            anchors.fill: parent; radius: strip.radius; color: "transparent"
                            border.width: 2; border.color: mixer.theme.accent; z: 2
                            visible: mixer.dragIndex >= 0 && (strip.index === mixer.dragIndex || strip.index === mixer.targetIndex)
                        }
                        z: index === mixer.dragIndex ? 10 : 0
                        opacity: index === mixer.dragIndex ? .90 : 1
                        transform: Translate { x: strip.index === mixer.dragIndex ? mixer.dragOffset : 0 }
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 4; spacing: 2
                            Text { id: categoryLabel; Layout.fillWidth: true; text: strip.node.isStream ? (strip.node.isSink ? mixer.tr("widget.audio.capture", null, "CAPTURE") : mixer.tr("widget.audio.app", null, "APP")) : strip.node.isSink ? mixer.tr("widget.audio.output", null, "SORTIE") : mixer.tr("widget.audio.input", null, "ENTRÉE"); color: mixer.theme.secondary; font.pixelSize: 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight }
                            Text { id: trackLabel; Layout.fillWidth: true; Layout.preferredHeight: 30; text: strip.node.description || strip.node.nickname || strip.node.name; color: mixer.theme.text; font.pixelSize: 11; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; textFormat: Text.PlainText }
                            Text { Layout.fillWidth: true; text: strip.usable ? Math.round(strip.node.audio.volume*100)+"%" : "—"; color: mixer.theme.accent; font.bold: true; font.pixelSize: 15; horizontalAlignment: Text.AlignHCenter }
                            Item {
                                id: faderGroup
                                Layout.fillHeight: true; Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 48 + (mixer.showPeakMeter ? Tokens.audioMeterWidth + Tokens.audioMeterGap : 0)
                                Layout.minimumHeight: 24
                                readonly property bool inViewport: strip.x + strip.width > scroll.contentX && strip.x < scroll.contentX + scroll.width
                                // Only start the native capture after the tracked channel map is known and supported.
                                readonly property bool monitorCompatible: strip.usable && AudioLogic.peakChannelsSupported(strip.node.audio.channels, PwAudioChannel.Mono, PwAudioChannel.FrontLeft, PwAudioChannel.FrontRight)
                                readonly property bool monitorActive: faderGroup.monitorCompatible && mixer.showPeakMeter && mixer.peakActive && mixer.visible && mixer.enabled && inViewport && strip.usable && !strip.node.audio.muted
                                PwNodePeakMonitor {
                                    id: peakMonitor
                                    enabled: faderGroup.monitorActive && (!mixer.peakBroker || peakTap.grantedNode===strip.node)
                                    node: mixer.peakBroker ? peakTap.grantedNode : (faderGroup.monitorCompatible ? strip.node : null)
                                }
                                Audio.AudioPeakTap {
                                    id: peakTap
                                    broker: mixer.peakBroker
                                    node: faderGroup.monitorCompatible ? strip.node : null
                                    monitor: peakMonitor
                                    wanted: faderGroup.monitorActive
                                }
                                readonly property var sharedMonitor: mixer.peakBroker ? mixer.peakBroker.monitorFor(strip.node) : peakMonitor
                                Design.EdgeStereoMeter {
                                    x: fader.width + Tokens.audioMeterGap
                                    y: fader.handleHeight / 2
                                    width: Tokens.audioMeterWidth; height: fader.travel
                                    visible: mixer.showPeakMeter
                                    mode: faderGroup.monitorCompatible ? strip.node.audio.channels.length : 0
                                    active: faderGroup.monitorActive
                                    levels: active && faderGroup.sharedMonitor ? AudioLogic.peakValues(faderGroup.sharedMonitor.channels, faderGroup.sharedMonitor.peaks, mode, PwAudioChannel.Mono, PwAudioChannel.FrontLeft, PwAudioChannel.FrontRight, fader.level) : []
                                    idleColor: mixer.theme.muted; labelColor: mixer.theme.muted
                                    i18n: mixer.i18n
                                }
                                Item {
                                    id: fader
                                    width: 48; height: faderGroup.height
                                    readonly property real level: strip.usable ? Math.min(1, Math.max(0, strip.node.audio.volume)) : 0
                                    readonly property string handleStyle: mixer.theme.sliderHandleStyle || "original"
                                    readonly property bool proStyle: Tokens.audioProStyle(handleStyle)
                                    readonly property real handleHeight: Tokens.audioFaderHandleHeight(handleStyle, height, mixer.frameless)
                                    readonly property real travel: Math.max(1, height - handleHeight)
                                    activeFocusOnTab: strip.usable
                                    Keys.onUpPressed: if (strip.usable) strip.node.audio.volume = Math.min(1, level + .01)
                                    Keys.onDownPressed: if (strip.usable) strip.node.audio.volume = Math.max(0, level - .01)
                                    Accessible.role: Accessible.Slider
                                    Accessible.name: strip.node.description || strip.node.nickname || strip.node.name
                                    function setAt(y) {
                                        if (strip.usable && Number.isFinite(y) && height > handleHeight) strip.node.audio.volume = SwipeLogic.faderLevel(y, height, handleHeight)
                                    }
                                    Design.EdgeSliderTrack {
                                        x: (fader.width - width)/2; y: fader.handleHeight/2; width: Tokens.audioFaderTrackWidth(mixer.theme, fader.handleStyle); height: fader.travel; radius: Tokens.familyRadius(mixer.theme, "sliderShape", fader.handleStyle === "soft-b" ? width/2 : Tokens.audioTrackRadius, width, height); color: mixer.theme.border
                                        consoleTrack: fader.proStyle
                                        audioFace: true; softFill: fader.handleStyle === "soft-b"
                                        vertical: true
                                        fraction: fader.level
                                        fillColor: strip.usable && strip.node.audio.muted ? mixer.theme.muted : mixer.theme.accent
                                    }
                                    Design.EdgeSliderHandle {
                                        x: (fader.width-width)/2; y: (1-fader.level)*fader.travel; width: Tokens.audioFaderHandleWidth(fader.handleStyle, fader.handleHeight, mixer.frameless); height: fader.handleHeight; radius: Tokens.familyRadius(mixer.theme, "sliderShape", mixer.coqueStyle ? Tokens.audioCoqueHandleRadius : fader.handleStyle === "soft-b" ? 6 : Tokens.audioHandleRadius, width, height)
                                        color: fader.proStyle ? "transparent" : gesture.pressed && gesture.axis === -1 ? mixer.theme.accent : Tokens.sliderInk(mixer.theme, fader.handleStyle === "soft-b" ? mixer.theme.border : mixer.theme.text); border.color: mixer.theme.border
                                        handleStyle: fader.handleStyle
                                        accentColor: mixer.theme.accent
                                        markColor: mixer.theme.sliderStyle === "muted" ? mixer.theme.bg : mixer.theme.panel
                                    }
                                    MouseArea {
                                        id: gesture
                                        anchors.fill: parent
                                        enabled: mixer.dragIndex < 0
                                        acceptedButtons: Qt.LeftButton
                                        // Keep the initial press until the dominant axis is known.
                                        preventStealing: mixer.frameless
                                        scrollGestureEnabled: false
                                        cursorShape: Qt.SizeVerCursor
                                        property point origin
                                        property real startContentX: 0
                                        property int axis: 0
                                        property bool ownsSwipe: false
                                        function mapped(mouse) { return mapToItem(mixer.navigation || mixer, mouse.x, mouse.y) }
                                        function updateGesture(mouse) {
                                            let p = mapped(mouse)
                                            if (axis === 0) {
                                                axis = SwipeLogic.lockedAxis(axis, p.x-origin.x, p.y-origin.y)
                                                if (axis === 1 && !mixer.frameless && mixer.navigation) ownsSwipe = mixer.navigation.beginSwipe(origin)
                                            }
                                            if (axis === 1) {
                                                if (mixer.frameless) scroll.contentX = AudioLogic.scrollOffset(startContentX, p.x-origin.x, scroll.contentWidth, scroll.width)
                                                else if (ownsSwipe && mixer.navigation) mixer.navigation.moveSwipe(p)
                                            } else if (axis === -1) fader.setAt(mouse.y)
                                        }
                                        onPressed: mouse => {
                                            if (mixer.frameless) scroll.cancelFlick()
                                            origin = mapped(mouse); startContentX = scroll.contentX; axis = 0; ownsSwipe = false
                                            if (strip.usable) fader.forceActiveFocus()
                                        }
                                        onPositionChanged: mouse => { if (pressed) updateGesture(mouse) }
                                        onReleased: mouse => {
                                            updateGesture(mouse)
                                            // A tap on the fader changes the volume only on release.
                                            if (axis === 0) fader.setAt(mouse.y)
                                            if (ownsSwipe && mixer.navigation) mixer.navigation.endSwipe()
                                            ownsSwipe = false; axis = 0
                                        }
                                        onCanceled: {
                                            if (ownsSwipe && mixer.navigation) mixer.navigation.cancelSwipe()
                                            ownsSwipe = false; axis = 0
                                        }
                                        Component.onDestruction: if (ownsSwipe && mixer.navigation) mixer.navigation.cancelSwipe()
                                    }
                                }
                            }
                            AudioMuteButton {
                                id: muteButton
                                Layout.fillWidth: true; Layout.preferredHeight: 28; enabled: strip.usable && mixer.dragIndex < 0
                                theme: mixer.theme
                                i18n: mixer.i18n
                                muted: strip.usable && strip.node.audio.muted
                                onClicked: if (strip.usable) strip.node.audio.muted = !strip.node.audio.muted
                            }
                        }
                        MouseArea {
                            id: reorderGesture
                            enabled: mixer.dragIndex < 0 || mixer.dragIndex === strip.index
                            x: 0; y: 0; width: strip.width
                            height: trackLabel.y + trackLabel.height + 4
                            acceptedButtons: Qt.LeftButton
                            preventStealing: true
                            scrollGestureEnabled: false
                            cursorShape: mixer.dragIndex === strip.index ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            Accessible.name: mixer.tr("widget.audio.holdReorder", null, "Maintenir pour déplacer la piste")
                            property point origin
                            property point navOrigin
                            property real initialScroll: 0
                            property int axis: 0
                            property bool ownsSwipe: false
                            property bool ordering: false
                            property real lastX: 0
                            Timer {
                                id: holdTimer; interval: 450
                                onTriggered: if (reorderGesture.pressed && reorderGesture.axis === 0) {
                                    reorderGesture.ordering = mixer.beginOrder(strip.index,reorderGesture.lastX,strip.width)
                                }
                            }
                            function updateHeader(mouse) {
                                let p=mapToItem(mixer,mouse.x,mouse.y)
                                lastX=p.x
                                if (ordering) { mixer.updateOrder(p.x); return }
                                if (axis === 0) {
                                    axis=SwipeLogic.lockedAxis(0,p.x-origin.x,p.y-origin.y)
                                    if(axis!==0)holdTimer.stop()
                                    if(axis===1 && !mixer.frameless && mixer.navigation)ownsSwipe=mixer.navigation.beginSwipe(navOrigin)
                                }
                                if(axis===1) {
                                    if(mixer.frameless)scroll.contentX=AudioLogic.scrollOffset(initialScroll,p.x-origin.x,scroll.contentWidth,scroll.width)
                                    else if(ownsSwipe && mixer.navigation)mixer.navigation.moveSwipe(mapToItem(mixer.navigation,mouse.x,mouse.y))
                                }
                            }
                            onPressed: mouse => {
                                scroll.cancelFlick()
                                origin=mapToItem(mixer,mouse.x,mouse.y); lastX=origin.x
                                navOrigin=mixer.navigation ? mapToItem(mixer.navigation,mouse.x,mouse.y) : origin
                                initialScroll=scroll.contentX; axis=0; ownsSwipe=false; ordering=false
                                holdTimer.restart()
                            }
                            onPositionChanged: mouse => { if(pressed)updateHeader(mouse) }
                            onReleased: mouse => {
                                holdTimer.stop(); updateHeader(mouse)
                                if(ordering) { ordering=false; ownsSwipe=false; axis=0; mixer.endOrder(true); return }
                                else if(ownsSwipe && mixer.navigation)mixer.navigation.endSwipe()
                                ownsSwipe=false; axis=0
                            }
                            onCanceled: {
                                holdTimer.stop()
                                if(ordering)mixer.endOrder(false)
                                if(ownsSwipe && mixer.navigation)mixer.navigation.cancelSwipe()
                                ordering=false; ownsSwipe=false; axis=0
                            }
                            Component.onDestruction: {
                                if(ordering)mixer.endOrder(false)
                                if(ownsSwipe && mixer.navigation)mixer.navigation.cancelSwipe()
                            }
                        }
                    }
                }
            }
            Text { anchors.centerIn: parent; width: parent.width; horizontalAlignment: Text.AlignHCenter; visible:mixer.visibleNodes.length===0; text:mixer.tr("widget.audio.empty", null, "Aucune piste affichée.\nVérifie PipeWire ou les filtres dans Studio."); color:mixer.theme.muted; font.pixelSize:12; wrapMode:Text.Wrap }
        }
        }
    }
}
