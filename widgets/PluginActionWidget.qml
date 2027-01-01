import QtQuick
import QtQuick.Controls
import QtQuick.Effects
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
    property var i18n: null

    readonly property var sdRuntime: service && service.streamDeckRuntime ? service.streamDeckRuntime : null
    readonly property var prefs: {
        if (store) store.revision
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

    hoverEnabled: !preview
    focusPolicy: preview ? Qt.NoFocus : Qt.StrongFocus
    padding: 0
    onClicked: {
        if (preview) return
        if (sdRuntime && typeof sdRuntime.triggerAction === "function" && prefs.actionId)
            sdRuntime.triggerAction(prefs.actionId, actionParams, { widgetId: widgetId })
    }

    background: Design.EdgeButtonFace {
        appearance: control.theme
        baseRadius: Tokens.cardRadius
        normalColor: control.vis.bg
        filledColor: control.vis.bg
        pressedColor: control.theme.border
        pressed: !control.preview && control.down
        focused: !control.preview && control.activeFocus
        strokeColor: control.vis.active ? control.vis.accent : (control.activeFocus ? control.theme.accent : control.theme.border)
        outlineColor: control.theme.border
        strokeWidth: control.vis.active ? 2 : 1
    }

    contentItem: Item {
        anchors.fill: parent
        clip: true

        // Full-bleed background image (idle/active) clipped to button radius
        Design.EdgeRoundedClip {
            visible: !!control.vis.bgImagePath
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(2, Tokens.cardRadius - 1)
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
            anchors.topMargin: 6
            anchors.rightMargin: 6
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
            visible: !!control.vis.iconPath
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: (!control.vis.hideLabel && control.vis.label) ? -10 : 0
            width: Math.max(20, Math.min(44, Math.round(Math.min(parent.width, parent.height) * 0.36)))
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
            anchors.margins: Math.max(10, Math.round(Math.min(parent.width, parent.height) * 0.10))
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.pixelSize: Math.max(11, Math.min(15, Math.round(Math.min(parent.width, parent.height) * 0.14)))
            font.weight: Font.Medium
            color: control.vis.fg
            text: control.vis.label || (control.i18n ? control.i18n.t("widget.pluginAction.unconfigured", null, "Choisir un widget") : "Choisir un widget")
            textFormat: Text.PlainText
        }
    }
}
