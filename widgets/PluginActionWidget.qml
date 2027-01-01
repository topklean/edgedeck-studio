import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import "../core/Swipe.js" as SwipeLogic
import "../design" as Design
import "../design/Tokens.js" as Tokens
import "../modules/streamdeck/StreamDeck.js" as SD
import "PluginAction.js" as PluginAction

// M02 <-> M07 Deck button widget: triggers any native or plugin M07 action via M05/M06.
// Strictly read-only when preview === true (Studio canvas never triggers live actions).
Button {
    id: control
    required property var theme
    property var service: null
    property var store: null
    property string widgetId: ""
    property string title: ""
    property bool preview: false
    property var navigation: null
    property var i18n: null

    readonly property var drawerCtrl: navigation && navigation.drawerController ? navigation.drawerController : null

    readonly property var sdRuntime: service && service.streamDeckRuntime ? service.streamDeckRuntime : null
    readonly property var prefs: {
        if (store) { store.ready; store.revision }
        return JSON.parse(PluginAction.effective(store, widgetId))
    }
    readonly property var actionParams: PluginAction.parseParams(prefs.paramsJson)
    readonly property var pluginActions: sdRuntime && Array.isArray(sdRuntime.pluginActions) ? sdRuntime.pluginActions : []
    readonly property var liveState: {
        if (sdRuntime) { sdRuntime.liveRevision; sdRuntime.configRevision }
        return sdRuntime && typeof sdRuntime.liveStateSnapshot === "function" ? sdRuntime.liveStateSnapshot("") : ({})
    }
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    readonly property var vis: {
        void activeLocale
        return SD.resolveKeyVisual({
            actionType: prefs.actionId || "none",
            label: title || "",
            hideLabel: !!prefs.hideLabel,
            iconPath: prefs.iconPath || "",
            activeIconPath: prefs.activeIconPath || "",
            bgColor: prefs.bgColor || "",
            activeColor: prefs.activeColor || "",
            bgImagePath: prefs.bgImagePath || "",
            activeBgImagePath: prefs.activeBgImagePath || "",
            params: actionParams
        }, liveState, theme, i18n, pluginActions, widgetId ? ("widget:" + widgetId) : "")
    }

    function iconUrlFor(relPath) {
        if (!relPath || relPath === "none") return ""
        if (relPath.indexOf("://") >= 0) return relPath
        if (relPath.indexOf("/") === 0) return "file://" + relPath
        return Qt.resolvedUrl("../" + relPath)
    }

    function isSvgPath(relPath) {
        return typeof relPath === "string" && relPath.toLowerCase().endsWith(".svg")
    }

    function triggerNow() {
        if (preview) return
        if (sdRuntime && typeof sdRuntime.triggerAction === "function" && prefs.actionId)
            sdRuntime.triggerAction(prefs.actionId, actionParams, { widgetId: widgetId })
    }

    hoverEnabled: !preview
    focusPolicy: preview ? Qt.NoFocus : Qt.StrongFocus
    padding: 0
    onClicked: triggerNow()

    background: Design.EdgeButtonFace {
        appearance: control.theme
        baseRadius: Tokens.cardRadius
        normalColor: control.theme.surface
        filledColor: control.theme.surface
        pressedColor: control.theme.border
        pressed: !control.preview && ((actionGesture.pressed && actionGesture.axis === 0) || control.down)
        focused: !control.preview && control.activeFocus
        strokeColor: control.vis.active ? control.vis.accent : (control.activeFocus ? control.theme.accent : control.theme.border)
        outlineColor: control.theme.border
        strokeWidth: control.vis.active ? 2 : 1
    }

    contentItem: Item {
        anchors.fill: parent
        clip: true
        readonly property int innerPad: Math.min(
            Math.floor(Math.min(width, height) * 0.35),
            Number.isFinite(Number(control.prefs.buttonPadding)) ? Math.max(0, Math.min(32, Math.round(Number(control.prefs.buttonPadding)))) : 10
        )

        // Inner padded plate: includes background color, background image, badge, icon & label
        Rectangle {
            id: btnInnerBg
            anchors.fill: parent
            anchors.margins: Math.max(1, parent.innerPad)
            radius: Math.max(4, Tokens.cardRadius - Math.max(1, Math.round(parent.innerPad * 0.45)))
            color: control.vis.bg
            clip: true

            // Background image (idle/active) clipped to padded inner plate
            Design.EdgeRoundedClip {
                visible: !!control.vis.bgImagePath
                anchors.fill: parent
                radius: btnInnerBg.radius
                Image {
                    anchors.fill: parent
                    source: control.vis.bgImagePath ? control.iconUrlFor(control.vis.bgImagePath) : ""
                    sourceSize: Qt.size(512, 512)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }
            }

            // Live state badge
            Rectangle {
                visible: !!control.vis.badge
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 5
                anchors.rightMargin: 5
                radius: 4
                implicitWidth: badgeText.implicitWidth + 8
                implicitHeight: 16
                color: control.vis.accent
                Text {
                    id: badgeText
                    anchors.centerIn: parent
                    text: control.vis.badge
                    font.pixelSize: 10
                    font.bold: true
                    color: "#ffffff"
                    textFormat: Text.PlainText
                }
            }

            // Centered icon (auto-hidden when bgImagePath is set unless explicit iconPath)
            Item {
                readonly property int contentSpan: Math.max(16, Math.min(parent.width, parent.height) - 8)
                visible: !!control.vis.iconPath
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: (!control.vis.hideLabel && control.vis.label) ? -Math.round(contentSpan * 0.14) : 0
                width: Math.max(16, Math.min(52, Math.round(contentSpan * ((!control.vis.hideLabel && control.vis.label) ? 0.50 : 0.64))))
                height: width
                readonly property bool tintSvg: control.isSvgPath(control.vis.iconPath) && control.vis.iconPath.indexOf("/") !== 0 && control.vis.iconPath.indexOf("icons/brands/") < 0
                Image {
                    id: btnIcon
                    anchors.fill: parent
                    source: control.iconUrlFor(control.vis.iconPath)
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    visible: !parent.tintSvg
                }
                MultiEffect {
                    visible: parent.tintSvg
                    anchors.fill: btnIcon
                    source: btnIcon
                    colorization: 1.0
                    colorizationColor: control.vis.fg
                }
            }

            // Label (hidden when hideLabel is true)
            Text {
                visible: !control.vis.hideLabel
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                anchors.bottomMargin: 6
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.pixelSize: Math.max(11, Math.min(15, Math.round(Math.min(control.width, control.height) * 0.14)))
                font.weight: Font.Medium
                color: control.vis.fg
                text: control.vis.label || (control.i18n ? control.i18n.t("widget.pluginAction.unconfigured", null, "Choisir un widget") : "Choisir un widget")
                textFormat: Text.PlainText
            }
        }
    }

    MouseArea {
        id: actionGesture
        anchors.fill: parent
        z: 10
        enabled: !control.preview
        acceptedButtons: Qt.LeftButton
        preventStealing: false
        scrollGestureEnabled: false
        cursorShape: control.preview ? Qt.ArrowCursor : Qt.PointingHandCursor
        property point origin
        property int axis: 0
        property bool ownsSwipe: false
        property bool ownsDrawer: false
        function mapped(mouse) { return mapToItem(control.navigation || actionGesture, mouse.x, mouse.y) }
        function update(mouse) {
            const p = mapped(mouse)
            const dx = p.x - origin.x
            const dy = p.y - origin.y
            const old = axis
            axis = SwipeLogic.lockedAxis(axis, dx, dy)
            if (old === 0 && axis === 1 && control.navigation) {
                ownsSwipe = control.navigation.beginSwipe(origin)
            } else if (old === 0 && axis === -1 && dy > 0 && control.drawerCtrl && control.drawerCtrl.available && !control.drawerCtrl.opened) {
                control.drawerCtrl.beginDrag(false)
                ownsDrawer = true
            }
            if (ownsSwipe && control.navigation) control.navigation.moveSwipe(p)
            else if (ownsDrawer && control.drawerCtrl) control.drawerCtrl.moveDrag(dy)
        }
        onPressed: mouse => { origin = mapped(mouse); axis = 0; ownsSwipe = false; ownsDrawer = false }
        onPositionChanged: mouse => { if (pressed) update(mouse) }
        onReleased: mouse => {
            update(mouse)
            const p = mapped(mouse)
            const swipe = ownsSwipe
            const drawerDrag = ownsDrawer
            const tap = axis === 0 && mouse.x >= 0 && mouse.x <= width && mouse.y >= 0 && mouse.y <= height
            ownsSwipe = false; ownsDrawer = false; axis = 0
            if (swipe && control.navigation) control.navigation.endSwipe()
            else if (drawerDrag && control.drawerCtrl) control.drawerCtrl.finishDrag(p.y - origin.y)
            else if (tap) control.triggerNow()
        }
        onCanceled: {
            const swipe = ownsSwipe
            const drawerDrag = ownsDrawer
            ownsSwipe = false; ownsDrawer = false; axis = 0
            if (swipe && control.navigation) control.navigation.cancelSwipe()
            else if (drawerDrag && control.drawerCtrl) control.drawerCtrl.cancelDrag()
        }
        Component.onDestruction: {
            if (ownsSwipe && control.navigation) control.navigation.cancelSwipe()
            else if (ownsDrawer && control.drawerCtrl) control.drawerCtrl.cancelDrag()
        }
    }
}
