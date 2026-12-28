import QtQuick
import QtQuick.Controls
import "Drawer.js" as DrawerLogic
import "Audio.js" as AudioLogic
import "../widgets"
import "../components" as Components
import "../design/Tokens.js" as Tokens
import "../design" as Design

Item {
    id: drawer
    required property var service
    required property var store
    required property var navigation
    readonly property var source: { store.revision; return store.overlaySource() }
    readonly property bool available: source !== null
    readonly property bool shown: available && (opened || progress > 0)
    property bool opened: false
    property real progress: 0
    property bool dragging: false
    property bool dragWasOpen: false
    property real dragStart: 0
    readonly property real panelHeight: source && source.kind === "audio" ? Math.max(0, Math.min(350, height-8)) : Math.min(320,height-20)
    readonly property int audioCount: source && source.kind === "audio" ? AudioLogic.visible(service.audioNodes, source.hiddenJson, source.showInputs, source.showOutputs, source.showApps, source.audioSelectionJson || "").length : 0
    readonly property real panelWidth: source && source.kind==="audio" ? Tokens.audioDrawerWidth(store.theme,width,audioCount) : Math.min(width-32,800)
    readonly property bool topFlare: store.globalSettings.drawerTopFlare
    readonly property bool showBorder: store.globalSettings.drawerShowBorder
    readonly property real flareWidth: Tokens.drawerFlare(width, panelWidth, panelHeight, store.globalSettings.drawerFlareRadius)
    visible: shown && !navigation.inOverview
    enabled: visible
    function setOpened(value) {
        dragging=false
        opened=!!value && available && !navigation.inOverview
        animation.stop()
        let dest=opened?1:0
        if(opened)navigation.forceActiveFocus()
        if(store.globalSettings.animationPercent===0 || Math.abs(progress-dest)<.00001){progress=dest;return}
        animation.from=progress;animation.to=dest;animation.start()
    }
    function beginDrag(closing) {
        if(!available || navigation.inOverview)return
        animation.stop();dragging=true;dragWasOpen=closing;dragStart=progress
    }
    function moveDrag(dy) { if(dragging)progress=DrawerLogic.fraction(dragStart,dy,panelHeight) }
    function finishDrag(dy) { if(dragging)setOpened(DrawerLogic.commit(dragWasOpen,dy,panelHeight)) }
    function cancelDrag() { if(dragging)setOpened(dragWasOpen) }
    function reset() { animation.stop();dragging=false;opened=false;progress=0 }
    onAvailableChanged: if(!available)reset()
    Connections {
        target: navigation
        function onInOverviewChanged(){if(navigation.inOverview)drawer.reset()}
    }
    Connections {
        target: store
        function onGlobalSettingsChanged(){if(!drawer.available)drawer.reset()}
    }
    NumberAnimation {
        id: animation; target:drawer; property:"progress"
        duration:Math.round(Tokens.drawerMs*drawer.store.globalSettings.animationPercent/100)
        easing.type:Easing.OutCubic
    }
    // Modal scrim: underlying widgets stay alive, but do not receive a tap.
    Rectangle { anchors.fill:parent; color:"#000000"; opacity:.42*drawer.progress }
    MouseArea { anchors.fill:parent; onClicked:drawer.setOpened(false); onWheel: wheel=>{wheel.accepted=true} }
    Design.DrawerFlare {
        x: sheet.x - drawer.flareWidth; y: sheet.y
        width: sheet.width + 2 * drawer.flareWidth; height: sheet.height
        flare: drawer.flareWidth; theme: drawer.store.theme
        showBorder: drawer.showBorder
        visible: drawer.topFlare
    }
    Design.EdgeSurface {
        id: sheet
        width:drawer.panelWidth; height:drawer.panelHeight
        x:(drawer.width-width)/2; y:-height+(height+(drawer.topFlare ? 0 : 4))*drawer.progress
        color:drawer.topFlare ? "transparent" : drawer.store.theme.panel; radius:Tokens.drawerRadius; clip:true
        Components.CoqueRim {
            anchors.fill:parent; theme:drawer.store.theme; corner:Tokens.drawerRadius; thickness:Tokens.drawerRim
            visible: !drawer.topFlare && drawer.showBorder
        }
        MouseArea { anchors.fill:parent; onWheel:wheel=>{wheel.accepted=true} }
        Item {
            id: header
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 6
            }
            height: 36
            Rectangle { anchors.horizontalCenter:parent.horizontalCenter; anchors.verticalCenter:parent.verticalCenter; width:44; height:4; radius:2; color:drawer.store.theme.muted }
            // The dark corner inset echoes the reference without reducing the drag area.
            Rectangle {
                anchors.right:parent.right; anchors.rightMargin:52
                anchors.top:parent.top; anchors.topMargin:3
                width:36; height:15; radius:6
                color:Qt.darker(drawer.store.theme.panel,1.35)
                visible:header.width>=220
                enabled:false
                Row {
                    anchors.centerIn:parent; spacing:4
                    Repeater {
                        model: 3
                        Rectangle { width:3; height:7; radius:1; rotation: -28; color:drawer.store.theme.muted; opacity:.85 }
                    }
                }
            }
            DrawerGesture {
                anchors.fill:parent; anchors.rightMargin:46
                controller:drawer; navigation:drawer.navigation; closing:true
            }
            Button {
                id: closeButton
                anchors.right:parent.right; anchors.verticalCenter:parent.verticalCenter
                width:40; height:32; text:"×"; font.pixelSize:Tokens.iconSizeFor(drawer.store.theme,23,30)
                Accessible.name: drawer.service && drawer.service.i18n ? drawer.service.i18n.t("deck.drawer.closeAccessible", null, "Fermer le tiroir") : "Fermer le tiroir"; onClicked:drawer.setOpened(false)
                background: Design.EdgeButtonFace {
                    appearance: drawer.store.theme
                    baseRadius: Tokens.drawerCloseRadius
                    filledColor: drawer.store.theme.surface
                    outlineColor: drawer.store.theme.border
                    focused: closeButton.activeFocus
                    strokeColor: closeButton.activeFocus ? drawer.store.theme.accent : "transparent"
                    strokeWidth: closeButton.activeFocus && outlined ? 1 : 0
                    pressed: closeButton.down
                    pressedColor: Qt.darker(drawer.store.theme.surface,1.2)
                    normalColor: drawer.store.theme.surface
                }
                contentItem: Text {
                    text:closeButton.text; font:closeButton.font; color:Tokens.iconInk(drawer.store.theme,drawer.store.theme.text)
                    horizontalAlignment:Text.AlignHCenter; verticalAlignment:Text.AlignVCenter
                }
            }
        }
        Loader {
            anchors {top:header.bottom;bottom:parent.bottom;left:parent.left;right:parent.right;margins:8}
            active:drawer.shown
            enabled:drawer.opened && !drawer.dragging
            sourceComponent: content
        }
        Component {
            id: content
            WidgetHost {
                service:drawer.service; theme:drawer.store.theme; coqueStyle:true; frameless:true
                kind:drawer.source?drawer.source.kind:"audio"
                widgetId:drawer.source && drawer.source.wid ? drawer.source.wid : ""
                label:drawer.source?drawer.source.label:""; path:drawer.source?drawer.source.path:""
                hiddenJson:drawer.source?drawer.source.hiddenJson:"[]"
                audioSelectionJson: drawer.source && drawer.source.audioSelectionJson ? drawer.source.audioSelectionJson : ""
                audioOrderJson: drawer.store.globalSettings.drawerAudioOrder
                onAudioOrderRequested: order => drawer.store.setGlobal("drawerAudioOrder",order)
                showInputs:drawer.source?drawer.source.showInputs:true
                showOutputs:drawer.source?drawer.source.showOutputs:true
                showApps:drawer.source?drawer.source.showApps:true
                valueSize:drawer.source?drawer.source.fontSize:24
                monitorSpec:drawer.source?drawer.source.spec:null
                monitorOptions:drawer.source?drawer.source.options:({})
                activePage:drawer.shown; navigation:null
            }
        }
    }
}
