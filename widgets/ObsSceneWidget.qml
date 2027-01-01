import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design
import "ObsScene.js" as ObsScene

Item {
    id: tile
    required property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property var obs: ({})
    property bool obsBusy: false
    property string obsError: ""
    property string label: ""
    property string preferencesJson: "{}"
    property string titleVAlign: ""
    property int valueSize: 16
    property bool frameless: false
    property bool preview: false
    signal sceneRequested(string sceneName)

    readonly property var prefs: JSON.parse(ObsScene.preferences(preferencesJson))
    readonly property string targetScene: prefs.scene
    readonly property string iconId: prefs.icon
    readonly property string iconRelPath: ObsScene.iconFile(iconId)
    readonly property string customImageUrl: ObsScene.imageUrl(prefs.imagePath)
    readonly property bool hasCustomImage: customImageUrl.length > 0
    readonly property bool showTitle: prefs.showTitle !== false
    readonly property string effectiveVAlign: titleVAlign === "top" || titleVAlign === "center" || titleVAlign === "bottom"
        ? titleVAlign
        : (hasCustomImage && customPhoto.status === Image.Ready ? "bottom" : "center")
    readonly property bool configured: targetScene.length > 0

    readonly property var sourceData: preview
        ? ({obs_connected:true, current_scene:"", preview_scene:""})
        : (obs || ({}))
    readonly property bool obsConnected: sourceData.obs_connected === true
    readonly property bool obsDisconnected: !preview && !obsConnected
    readonly property string currentScene: typeof sourceData.current_scene === "string" ? sourceData.current_scene : ""
    readonly property string previewScene: typeof sourceData.preview_scene === "string" ? sourceData.preview_scene : ""

    readonly property bool isCurrent: !preview && obsConnected && configured && currentScene === targetScene
    readonly property bool isPreview: !preview && obsConnected && configured && !isCurrent && previewScene === targetScene
    // Never trigger activation when the target scene is already active in OBS.
    readonly property bool canActivate: !preview && obsConnected && configured && !isCurrent && !obsBusy
    readonly property bool compact: width < 110 || height < 92

    readonly property color accentColor: theme.accent
    readonly property color onAccentColor: (0.2126 * accentColor.r + 0.7152 * accentColor.g + 0.0722 * accentColor.b > 0.53 ? "#10151d" : "#ffffff")
    readonly property color contentInk: hasCustomImage ? "#ffffff" : (isCurrent ? onAccentColor : (obsConnected || preview ? theme.text : theme.muted))
    readonly property color glyphInk: isCurrent ? onAccentColor : (obsDisconnected ? theme.muted : (configured || preview ? theme.accent : theme.muted))
    readonly property string displayTitle: label || targetScene || (preview ? tile.tr("widget.obs.sceneDefault", null, "Scène OBS") : tile.tr("widget.obs.pickScene", null, "Choisir une scène"))
    readonly property int iconPixelSize: Math.round(Tokens.iconSizeFor(theme, Math.max(20, Math.min(56, Math.min(width, height) * (!showTitle ? 0.52 : (compact ? 0.36 : 0.40)))), Math.max(16, Math.min(width, height) * 0.60)))
    readonly property int titleFont: Math.max(11, Math.min(20, Math.round(valueSize * (compact ? 0.62 : 0.72))))

    Button {
        id: keyButton
        objectName: "obsSceneKey"
        anchors.fill: parent
        padding: tile.frameless ? 0 : keyFace.border.width
        focusPolicy: Qt.NoFocus
        enabled: tile.canActivate
        opacity: tile.obsDisconnected ? Tokens.obsDisconnectedOpacity : 1.0
        layer.enabled: tile.obsDisconnected
        layer.smooth: true
        layer.effect: MultiEffect {
            saturation: -1.0
            contrast: -0.15
            autoPaddingEnabled: false
        }
        Accessible.name: tile.obsDisconnected
            ? (tile.configured
                ? tile.tr("widget.obs.sceneOfflineNamed", { scene: tile.targetScene }, "Scène OBS " + tile.targetScene + " (OBS déconnecté)")
                : tile.tr("widget.obs.sceneOffline", null, "Scène OBS (OBS déconnecté)"))
            : (tile.configured
                ? (tile.isCurrent
                    ? tile.tr("widget.obs.sceneActiveAccessible", { scene: tile.targetScene }, "Scène OBS active : " + tile.targetScene)
                    : tile.tr("widget.obs.sceneActivateAccessible", { scene: tile.targetScene }, "Activer la scène OBS " + tile.targetScene))
                : tile.tr("widget.obs.sceneUnconfigured", null, "Scène OBS non configurée"))
        onClicked: {
            if (tile.canActivate && !tile.isCurrent) tile.sceneRequested(tile.targetScene)
        }

        background: Design.EdgeButtonFace {
            id: keyFace
            appearance: tile.theme
            selectedFirst: true
            selected: tile.isCurrent
            pressed: keyButton.down
            normalColor: Tokens.widgetFill(tile.theme, tile.theme.panel, tile.frameless)
            filledColor: Tokens.widgetFill(tile.theme, tile.theme.surface, tile.frameless)
            selectedColor: tile.theme.accent
            pressedColor: tile.theme.border
            strokeWidth: Tokens.widgetBorder(tile.theme, tile.isCurrent || tile.isPreview ? 2 : 1, tile.frameless)
            focused: keyButton.activeFocus || tile.isPreview
            strokeColor: tile.isCurrent || tile.isPreview ? tile.theme.accent : tile.theme.border
            outlineColor: tile.theme.border
            baseRadius: tile.frameless ? Tokens.widgetRadius : Tokens.familyRadius(tile.theme, "widgetShape", Tokens.widgetRadius, width, height)
        }

        contentItem: Design.EdgeRoundedClip {
            id: clippedContent
            radius: Math.max(0, keyFace.radius - keyButton.padding)
            readonly property int cornerInsetX: Math.min(Math.round(width * 0.22), Math.max(0, Math.round(radius * 0.35)))

            Item {
                anchors.fill: parent
                anchors.margins: tile.hasCustomImage ? 0 : (tile.compact ? 6 : 10)
                clip: true

                Image {
                    id: customPhoto
                    objectName: "obsSceneCustomImage"
                    visible: tile.hasCustomImage
                    anchors.fill: parent
                    source: tile.customImageUrl
                    sourceSize: Qt.size(512, 512)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                }

                Rectangle {
                    visible: tile.hasCustomImage && tile.showTitle && customPhoto.status === Image.Ready
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: tile.effectiveVAlign === "top" ? parent.top : undefined
                        verticalCenter: tile.effectiveVAlign === "center" ? parent.verticalCenter : undefined
                        bottom: tile.effectiveVAlign === "bottom" ? parent.bottom : undefined
                    }
                    height: Math.min(parent.height, sceneTitle.implicitHeight + (tile.compact ? 10 : 14))
                    color: "#a6000000"
                }

                // Top-right live/preview status indicator dot.
                Rectangle {
                    id: statusDot
                    objectName: "obsSceneStatusDot"
                    anchors {
                        right: parent.right
                        top: parent.top
                        topMargin: tile.hasCustomImage ? 6 : 0
                        rightMargin: Math.max(tile.hasCustomImage ? 6 : 0, clippedContent.cornerInsetX)
                    }
                    width: tile.compact ? 7 : 9
                    height: width
                    radius: width / 2
                    visible: tile.isCurrent || tile.isPreview
                    color: tile.isCurrent ? (tile.hasCustomImage ? tile.theme.accent : tile.onAccentColor) : tile.theme.accent
                }

                ColumnLayout {
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: tile.effectiveVAlign === "top" ? parent.top : undefined
                        verticalCenter: tile.effectiveVAlign === "center" ? parent.verticalCenter : undefined
                        bottom: tile.effectiveVAlign === "bottom" ? parent.bottom : undefined
                        leftMargin: Math.max(tile.hasCustomImage ? (tile.compact ? 4 : 6) : 0, Math.round(clippedContent.cornerInsetX * 0.7))
                        rightMargin: Math.max(tile.hasCustomImage ? (tile.compact ? 4 : 6) : 0, Math.round(clippedContent.cornerInsetX * 0.7))
                        topMargin: tile.effectiveVAlign === "top" ? (tile.hasCustomImage ? (tile.compact ? 4 : 6) : 0) : 0
                        bottomMargin: tile.effectiveVAlign === "bottom" ? (tile.hasCustomImage ? (tile.compact ? 4 : 6) : 0) : 0
                    }
                    spacing: tile.compact ? 3 : 6

                    Item {
                        visible: tile.iconRelPath.length > 0 && (!tile.hasCustomImage || customPhoto.status !== Image.Ready)
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: tile.iconPixelSize
                        Layout.preferredHeight: tile.iconPixelSize
                        Image {
                            id: sceneIcon
                            objectName: "obsSceneIcon"
                            anchors.fill: parent
                            source: tile.iconRelPath ? Qt.resolvedUrl(tile.iconRelPath) : ""
                            sourceSize: Qt.size(64, 64)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1
                                colorizationColor: tile.glyphInk
                                autoPaddingEnabled: false
                            }
                        }
                    }

                    Text {
                        id: sceneTitle
                        objectName: "obsSceneTitle"
                        visible: tile.showTitle
                        Layout.fillWidth: true
                        text: tile.displayTitle
                        color: tile.contentInk
                        font.pixelSize: tile.titleFont
                        font.bold: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        maximumLineCount: tile.hasCustomImage ? 2 : (tile.iconRelPath.length > 0 ? 2 : 3)
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }

    ObsDisconnectedBadge {
        visible: tile.obsDisconnected
        i18n: tile.i18n
        anchors {
            right: parent.right
            top: parent.top
            topMargin: tile.compact ? 4 : 6
            rightMargin: Math.max(tile.compact ? 4 : 6, Math.min(Math.round(tile.width * 0.2), Math.round(keyFace.radius * 0.35)))
        }
        theme: tile.theme
        compact: tile.compact
        showLabel: !tile.compact && tile.width >= 120
        onImage: tile.hasCustomImage
    }
}
