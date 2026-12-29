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
    readonly property var vis: SD.resolveKeyVisual({
        actionType: prefs.actionId || "none",
        label: title || "",
        iconPath: prefs.iconPath || "",
        bgColor: prefs.bgColor || "",
        activeColor: prefs.activeColor || "",
        params: actionParams
    }, liveState, theme, i18n, pluginActions, widgetId ? ("widget:" + widgetId) : "")

    function iconUrlFor(relPath) {
        if (!relPath) return ""
        if (relPath.indexOf("://") >= 0) return relPath
        return Qt.resolvedUrl("../" + relPath)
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

        // Top accent bar
        Rectangle {
            visible: control.vis.actionType !== "none"
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 3
            radius: 2
            color: control.vis.accent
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

        // Centered tinted icon
        Item {
            visible: !!control.vis.iconPath
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: control.vis.label ? -10 : 0
            width: Math.max(20, Math.min(44, Math.round(Math.min(parent.width, parent.height) * 0.36)))
            height: width
            Image {
                id: btnIcon
                anchors.fill: parent
                source: control.iconUrlFor(control.vis.iconPath)
                sourceSize: Qt.size(width * 2, height * 2)
                fillMode: Image.PreserveAspectFit
                visible: false
            }
            MultiEffect {
                anchors.fill: btnIcon
                source: btnIcon
                colorization: 1.0
                colorizationColor: control.vis.fg
            }
        }

        // Label
        Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 8
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            font.pixelSize: Math.max(11, Math.min(15, Math.round(Math.min(parent.width, parent.height) * 0.14)))
            font.weight: Font.Medium
            color: control.vis.fg
            text: control.vis.label || (control.i18n ? control.i18n.t("widget.pluginAction.unconfigured", null, "Choisir une action") : "Choisir une action")
            textFormat: Text.PlainText
        }
    }
}
