import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design
import "ObsSource.js" as ObsSource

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
    property string actionMode: "toggle"
    property string titleVAlign: ""
    property int valueSize: 16
    property bool frameless: false
    property bool preview: false
    signal visibilityRequested(string sceneName, string sourceName, bool visible)

    readonly property bool isShowMode: actionMode === "show"
    readonly property bool isHideMode: actionMode === "hide"
    readonly property var prefs: JSON.parse(ObsSource.preferences(preferencesJson))
    readonly property string targetScene: prefs.scene
    readonly property string targetSource: prefs.source
    readonly property string iconId: prefs.icon
    readonly property string customImageUrl: ObsSource.imageUrl(prefs.imagePath)
    readonly property bool hasCustomImage: customImageUrl.length > 0
    readonly property bool showTitle: prefs.showTitle !== false
    readonly property string effectiveVAlign: titleVAlign === "top" || titleVAlign === "center" || titleVAlign === "bottom"
        ? titleVAlign
        : (hasCustomImage && customPhoto.status === Image.Ready ? "bottom" : "center")
    readonly property bool configured: targetScene.length > 0 && targetSource.length > 0

    readonly property var sourceData: preview
        ? ({obs_connected:true, scene_items:({})})
        : (obs || ({}))
    readonly property bool obsConnected: sourceData.obs_connected === true
    readonly property bool obsDisconnected: !preview && !obsConnected
    readonly property var matchedItem: preview ? null : ObsSource.findItem(sourceData.scene_items, targetScene, targetSource)
    readonly property bool itemFound: preview || !!matchedItem
    readonly property bool itemVisible: preview ? !isHideMode : (obsConnected && !!matchedItem && matchedItem.enabled === true)
    readonly property bool itemHidden: !preview && obsConnected && configured && !!matchedItem && matchedItem.enabled === false
    readonly property bool itemMissing: !preview && obsConnected && configured && !matchedItem
    readonly property bool canToggle: !preview && obsConnected && configured && !!matchedItem && !obsBusy
    readonly property bool tileHighlighted: preview ? !isHideMode : (configured && obsConnected && !itemMissing && (isHideMode ? itemHidden : itemVisible))
    readonly property bool compact: width < 110 || height < 92

    readonly property string iconRelPath: ObsSource.iconFile(iconId, isHideMode || (!isShowMode && itemHidden))
    readonly property string badgeIconPath: isHideMode ? "icons/obs/eye-off.svg"
        : (isShowMode ? "icons/obs/eye.svg" : (itemHidden ? "icons/obs/eye-off.svg" : "icons/obs/eye.svg"))
    readonly property color accentColor: theme.accent
    readonly property color onAccentColor: (0.2126 * accentColor.r + 0.7152 * accentColor.g + 0.0722 * accentColor.b > 0.53 ? "#10151d" : "#ffffff")
    readonly property color contentInk: hasCustomImage ? "#ffffff"
        : (tileHighlighted ? onAccentColor
        : (obsConnected && configured && !itemMissing ? theme.text : (preview ? theme.text : theme.muted)))
    readonly property color glyphInk: tileHighlighted ? onAccentColor
        : (obsDisconnected || (!preview && itemHidden && !isHideMode) ? theme.muted : (configured || preview ? theme.accent : theme.muted))
    readonly property color subInk: hasCustomImage ? "#e2edf9"
        : (tileHighlighted ? onAccentColor : theme.muted)
    readonly property string displayTitle: label || targetSource || (preview ? (isShowMode ? tile.tr("widget.obs.showSource", null, "Afficher source") : (isHideMode ? tile.tr("widget.obs.hideSource", null, "Masquer source") : tile.tr("widget.obs.sourceDefault", null, "Source OBS"))) : tile.tr("widget.obs.pickSource", null, "Choisir un objet"))
    readonly property string statusText: {
        if (preview) return isShowMode ? tile.tr("widget.obs.stateShow", null, "Afficher") : (isHideMode ? tile.tr("widget.obs.stateHide", null, "Masquer") : tile.tr("widget.obs.stateVisible", null, "Visible"))
        if (obsDisconnected) return ""
        if (!configured) return ""
        if (itemMissing) return tile.tr("widget.obs.stateMissing", null, "Introuvable")
        if (isShowMode) return itemVisible ? tile.tr("widget.obs.stateVisible", null, "Visible") : tile.tr("widget.obs.stateShow", null, "Afficher")
        if (isHideMode) return itemHidden ? tile.tr("widget.obs.stateHidden", null, "Masqué") : tile.tr("widget.obs.stateHide", null, "Masquer")
        return itemVisible ? tile.tr("widget.obs.stateVisible", null, "Visible") : tile.tr("widget.obs.stateHidden", null, "Masqué")
    }
    readonly property int iconPixelSize: Math.round(Tokens.iconSizeFor(theme, Math.max(18, Math.min(54, Math.min(width, height) * (!showTitle ? 0.50 : (compact ? 0.34 : 0.36)))), Math.max(16, Math.min(width, height) * 0.58)))
    readonly property int titleFont: Math.max(11, Math.min(20, Math.round(valueSize * (compact ? 0.60 : 0.70))))
    readonly property int stateFont: Math.max(9, Math.min(13, Math.round(titleFont * 0.74)))

    Button {
        id: keyButton
        objectName: "obsSourceKey"
        anchors.fill: parent
        padding: tile.frameless ? 0 : keyFace.border.width
        focusPolicy: Qt.NoFocus
        enabled: tile.canToggle
        opacity: tile.obsDisconnected ? Tokens.obsDisconnectedOpacity : 1.0
        layer.enabled: tile.obsDisconnected
        layer.smooth: true
        layer.effect: MultiEffect {
            saturation: -1.0
            contrast: -0.15
            autoPaddingEnabled: false
        }
        Accessible.name: tile.obsDisconnected
            ? (tile.configured ? tile.tr("widget.obs.sourceOfflineNamed", { source: tile.targetSource, scene: tile.targetScene }, tile.targetSource + " dans " + tile.targetScene + " (OBS déconnecté)") : tile.tr("widget.obs.sourceOffline", null, "Objet OBS (OBS déconnecté)"))
            : (tile.configured
                ? (tile.isShowMode ? tile.tr("widget.obs.sourceShowAccessible", { source: tile.targetSource, scene: tile.targetScene }, "Afficher " + tile.targetSource + " dans " + tile.targetScene)
                    : tile.isHideMode ? tile.tr("widget.obs.sourceHideAccessible", { source: tile.targetSource, scene: tile.targetScene }, "Masquer " + tile.targetSource + " dans " + tile.targetScene)
                    : (tile.itemVisible ? tile.tr("widget.obs.sourceHideAccessible", { source: tile.targetSource, scene: tile.targetScene }, "Masquer " + tile.targetSource + " dans " + tile.targetScene)
                        : tile.tr("widget.obs.sourceShowAccessible", { source: tile.targetSource, scene: tile.targetScene }, "Afficher " + tile.targetSource + " dans " + tile.targetScene)))
                : tile.tr("widget.obs.sourceUnconfigured", null, "Objet OBS non configuré"))
        onClicked: {
            if (tile.isShowMode) {
                if (tile.canToggle) tile.visibilityRequested(tile.targetScene, tile.targetSource, true)
            } else if (tile.isHideMode) {
                if (tile.canToggle) tile.visibilityRequested(tile.targetScene, tile.targetSource, false)
            } else {
                if (tile.canToggle) tile.visibilityRequested(tile.targetScene, tile.targetSource, !tile.itemVisible)
            }
        }

        background: Design.EdgeButtonFace {
            id: keyFace
            appearance: tile.theme
            selectedFirst: true
            selected: tile.tileHighlighted
            pressed: keyButton.down
            normalColor: Tokens.widgetFill(tile.theme, tile.theme.panel, tile.frameless)
            filledColor: Tokens.widgetFill(tile.theme, tile.theme.surface, tile.frameless)
            selectedColor: tile.theme.accent
            pressedColor: tile.theme.border
            strokeWidth: Tokens.widgetBorder(tile.theme, tile.tileHighlighted ? 2 : 1, tile.frameless)
            focused: keyButton.activeFocus
            strokeColor: tile.tileHighlighted ? tile.theme.accent : tile.theme.border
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
                opacity: (!tile.preview && tile.obsConnected && tile.itemMissing) ? 0.60 : 1.0

                Image {
                    id: customPhoto
                    objectName: "obsSourceCustomImage"
                    visible: tile.hasCustomImage
                    anchors.fill: parent
                    source: tile.customImageUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    opacity: tile.itemHidden ? 0.38 : 1.0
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
                    height: Math.min(parent.height, sourceCol.implicitHeight + (tile.compact ? 8 : 12))
                    color: "#a6000000"
                }

                // Top-right visibility or offline status badge.
                Rectangle {
                    visible: tile.hasCustomImage && ((tile.configured && tile.obsConnected && !tile.itemMissing) || tile.preview)
                    anchors.centerIn: statusBadge
                    width: statusBadge.width + 8
                    height: statusBadge.height + 8
                    radius: width / 2
                    color: "#99000000"
                }
                Item {
                    id: statusBadge
                    objectName: "obsSourceStatusBadge"
                    anchors {
                        right: parent.right
                        top: parent.top
                        topMargin: tile.hasCustomImage ? 7 : 0
                        rightMargin: Math.max(tile.hasCustomImage ? 7 : 0, clippedContent.cornerInsetX)
                    }
                    width: tile.compact ? 12 : 15
                    height: width
                    visible: (tile.configured && tile.obsConnected && !tile.itemMissing) || tile.preview
                    Image {
                        anchors.fill: parent
                        source: Qt.resolvedUrl(tile.badgeIconPath)
                        sourceSize: Qt.size(24, 24)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1
                            colorizationColor: tile.subInk
                            autoPaddingEnabled: false
                        }
                    }
                }

                Rectangle {
                    id: offlineDot
                    objectName: "obsSourceOfflineDot"
                    anchors {
                        right: parent.right
                        top: parent.top
                        topMargin: tile.hasCustomImage ? 6 : 0
                        rightMargin: Math.max(tile.hasCustomImage ? 6 : 0, clippedContent.cornerInsetX)
                    }
                    width: tile.compact ? 7 : 9
                    height: width
                    radius: width / 2
                    visible: !tile.preview && tile.obsConnected && tile.itemMissing
                    color: tile.theme.muted
                }

                ColumnLayout {
                    id: sourceCol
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
                    spacing: tile.compact ? 2 : 4

                    Item {
                        visible: tile.iconRelPath.length > 0 && (!tile.hasCustomImage || customPhoto.status !== Image.Ready)
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: tile.iconPixelSize
                        Layout.preferredHeight: tile.iconPixelSize
                        opacity: tile.itemHidden && tile.iconId !== "eye" ? 0.55 : 1.0
                        Image {
                            id: sourceIcon
                            objectName: "obsSourceIcon"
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
                        id: sourceTitle
                        objectName: "obsSourceTitle"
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

                    Text {
                        id: sourceStatus
                        objectName: "obsSourceStatusText"
                        visible: tile.showTitle && !tile.compact && tile.statusText.length > 0
                        Layout.fillWidth: true
                        text: tile.statusText
                        color: tile.subInk
                        opacity: 0.85
                        font.pixelSize: tile.stateFont
                        horizontalAlignment: Text.AlignHCenter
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
