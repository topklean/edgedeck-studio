import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design
import "ObsSceneGrid.js" as ObsSceneGrid

Item {
    id: root
    required property var theme
    property var i18n: null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, params, fallbackText) {
        void activeLocale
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
    property int valueSize: 16
    property bool frameless: false
    property bool preview: false
    signal sceneRequested(string sceneName)

    readonly property var prefs: JSON.parse(ObsSceneGrid.preferences(preferencesJson))
    readonly property string layoutMode: prefs.layoutMode
    readonly property int configuredColumns: prefs.columns
    readonly property bool showHeader: prefs.showHeader !== false
    readonly property bool showStatusBadges: prefs.showStatusBadges !== false
    readonly property bool compactPref: prefs.compact === true
    readonly property string hiddenScenesJson: prefs.hiddenScenesJson

    readonly property var sourceData: {
        void activeLocale
        return preview ? ObsSceneGrid.demoSnapshot(i18n) : (obs || ({}))
    }
    readonly property bool obsConnected: sourceData.obs_connected === true
    readonly property bool obsDisconnected: !preview && !obsConnected
    readonly property var allScenes: Array.isArray(sourceData.scenes) ? sourceData.scenes : []
    readonly property var visibleScenes: ObsSceneGrid.filterVisibleScenes(allScenes, hiddenScenesJson)
    readonly property string currentScene: typeof sourceData.current_scene === "string" ? sourceData.current_scene : ""
    readonly property string previewScene: typeof sourceData.preview_scene === "string" ? sourceData.preview_scene : ""
    readonly property bool studioModeActive: obsConnected && previewScene.length > 0

    readonly property color panelColor: theme.panel
    readonly property bool isLightTheme: (0.2126 * panelColor.r + 0.7152 * panelColor.g + 0.0722 * panelColor.b) > 0.55
    readonly property bool dense: compactPref || width < 210 || height < 130
    readonly property bool headerVisible: showHeader && height >= 84

    readonly property color programFill: isLightTheme ? "#c92a2a" : "#d63638"
    readonly property color programBorder: isLightTheme ? "#a61e22" : "#ff6b6b"
    readonly property color programInk: "#ffffff"
    readonly property color previewAccent: isLightTheme ? "#1d8f4e" : "#2ecc71"
    readonly property color previewFill: isLightTheme
        ? Qt.rgba(0.11, 0.56, 0.31, 0.14)
        : Qt.rgba(0.18, 0.80, 0.44, 0.16)
    readonly property color previewBadgeInk: isLightTheme ? "#ffffff" : "#071a0e"

    readonly property int outerMargin: dense ? 6 : 9
    readonly property int tileGap: dense ? 5 : 7
    readonly property int titleFontPx: Math.max(10, Math.min(18, Math.round(valueSize * (dense ? 0.68 : 0.78))))
    readonly property int headerFontPx: Math.max(10, Math.min(14, Math.round(dense ? 11 : 12)))
    readonly property int badgeFontPx: Math.max(9, Math.min(11, Math.round(dense ? 9 : 10)))
    readonly property string headerTitle: label && label.trim().length > 0 ? label.trim() : root.tr("widget.obs.sceneGridTitle", null, "Scènes OBS")

    Rectangle {
        id: card
        objectName: "obsSceneGridCard"
        anchors.fill: parent
        color: Tokens.widgetFill(root.theme, root.theme.panel, root.frameless)
        border.color: root.theme.border
        border.width: Tokens.widgetBorder(root.theme, 1, root.frameless)
        radius: root.frameless ? Tokens.widgetRadius : Tokens.familyRadius(root.theme, "widgetShape", Tokens.widgetRadius, width, height)
        clip: true
        opacity: root.obsDisconnected ? Tokens.obsDisconnectedOpacity : 1.0
        layer.enabled: root.obsDisconnected
        layer.smooth: true
        layer.effect: MultiEffect {
            saturation: -1.0
            contrast: -0.15
            autoPaddingEnabled: false
        }

        Design.EdgeRoundedClip {
            anchors.fill: parent
            anchors.margins: card.border.width > 0 ? Math.max(1, card.border.width) : 0
            radius: Math.max(0, card.radius - (card.border.width > 0 ? Math.max(1, card.border.width) : 0))

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.outerMargin
                spacing: root.dense ? 5 : 7

                // Compact top header (title, live/studio indicators, scene counter)
                RowLayout {
                    id: headerBar
                    objectName: "obsSceneGridHeader"
                    visible: root.headerVisible
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        width: 7
                        height: 7
                        radius: 4
                        color: root.obsConnected ? root.previewAccent : root.theme.muted
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: root.headerTitle
                        color: root.theme.text
                        font.pixelSize: root.headerFontPx
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Rectangle {
                        objectName: "obsSceneGridStudioPill"
                        visible: root.studioModeActive && root.showStatusBadges && root.width >= 190
                        implicitWidth: studioPillText.implicitWidth + 10
                        implicitHeight: 16
                        radius: 4
                        color: root.previewFill
                        border.width: 1
                        border.color: root.previewAccent
                        Text {
                            id: studioPillText
                            anchors.centerIn: parent
                            text: "STUDIO"
                            color: root.previewAccent
                            font.pixelSize: 9
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                    }

                    Rectangle {
                        objectName: "obsSceneGridCountPill"
                        implicitWidth: countText.implicitWidth + 10
                        implicitHeight: 17
                        radius: 8
                        color: root.theme.surface
                        border.width: 1
                        border.color: root.theme.border
                        Text {
                            id: countText
                            anchors.centerIn: parent
                            text: String(root.visibleScenes.length)
                            color: root.theme.muted
                            font.pixelSize: 10
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                    }
                }

                // Main scrollable scene matrix / list area
                Item {
                    id: viewport
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    readonly property int effectiveCols: root.layoutMode === "list"
                        ? 1
                        : ObsSceneGrid.computeColumns(width, root.configuredColumns, root.visibleScenes.length, root.dense)
                    readonly property int rowCount: Math.max(1, Math.ceil(root.visibleScenes.length / Math.max(1, effectiveCols)))
                    readonly property int minTileHeight: root.layoutMode === "list"
                        ? (root.dense ? 30 : 38)
                        : (root.dense ? 36 : 46)
                    readonly property int tileWidth: root.layoutMode === "list"
                        ? Math.max(1, Math.floor(width))
                        : Math.max(1, Math.floor((width - root.tileGap * Math.max(0, effectiveCols - 1)) / Math.max(1, effectiveCols)))
                    readonly property int fittedTileHeight: root.layoutMode === "list"
                        ? minTileHeight
                        : Math.max(minTileHeight, Math.floor((height - root.tileGap * Math.max(0, rowCount - 1)) / Math.max(1, rowCount)))

                    Flickable {
                        id: sceneFlick
                        objectName: "obsSceneGridFlick"
                        anchors.fill: parent
                        visible: root.visibleScenes.length > 0
                        clip: true
                        interactive: !root.preview && contentHeight > height + 1
                        flickableDirection: Flickable.VerticalFlick
                        boundsBehavior: Flickable.StopAtBounds
                        contentWidth: width
                        contentHeight: matrixGrid.implicitHeight

                        ScrollBar.vertical: ScrollBar {
                            policy: sceneFlick.contentHeight > sceneFlick.height + 1 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                            width: 4
                            contentItem: Rectangle {
                                implicitWidth: 4
                                radius: 2
                                color: root.theme.border
                                opacity: 0.75
                            }
                            background: Item {}
                        }

                        Grid {
                            id: matrixGrid
                            objectName: "obsSceneGridMatrix"
                            width: sceneFlick.width
                            columns: viewport.effectiveCols
                            columnSpacing: root.tileGap
                            rowSpacing: root.tileGap

                            Repeater {
                                id: sceneRepeater
                                objectName: "obsSceneGridRepeater"
                                model: root.visibleScenes

                                delegate: Button {
                                    id: sceneBtn
                                    required property string modelData
                                    required property int index

                                    readonly property bool isCurrent: root.obsConnected && root.currentScene === modelData
                                    readonly property bool isPreview: root.obsConnected && !isCurrent && root.previewScene === modelData
                                    readonly property bool canActivate: !root.preview && root.obsConnected && !isCurrent && !root.obsBusy
                                    readonly property color inkColor: isCurrent
                                        ? root.programInk
                                        : (root.obsConnected || root.preview ? root.theme.text : root.theme.muted)

                                    objectName: "obsSceneGridTile"
                                    width: viewport.tileWidth
                                    height: viewport.fittedTileHeight
                                    padding: 0
                                    focusPolicy: Qt.NoFocus
                                    enabled: canActivate
                                    hoverEnabled: !root.preview

                                    Accessible.name: isCurrent
                                        ? root.tr("widget.obs.sceneGridActiveAccessible", { name: modelData }, "Scène OBS active : " + modelData)
                                        : (isPreview
                                            ? root.tr("widget.obs.sceneGridPreviewAccessible", { name: modelData }, "Scène OBS en aperçu : " + modelData + " — activer")
                                            : root.tr("widget.obs.sceneGridActivateAccessible", { name: modelData }, "Activer la scène OBS " + modelData))

                                    onClicked: {
                                        if (canActivate && !isCurrent) root.sceneRequested(modelData)
                                    }

                                    background: Design.EdgeButtonFace {
                                        id: tileFace
                                        appearance: root.theme
                                        selectedFirst: true
                                        selected: sceneBtn.isCurrent
                                        pressed: sceneBtn.down
                                        focused: sceneBtn.activeFocus || sceneBtn.isPreview
                                        normalColor: sceneBtn.isPreview ? root.previewFill : Tokens.widgetFill(root.theme, root.theme.surface, false)
                                        filledColor: sceneBtn.isPreview ? root.previewFill : Tokens.widgetFill(root.theme, root.theme.surface, false)
                                        selectedColor: root.programFill
                                        pressedColor: root.theme.border
                                        strokeWidth: sceneBtn.isCurrent || sceneBtn.isPreview ? 2 : 1
                                        strokeColor: sceneBtn.isCurrent
                                            ? root.programBorder
                                            : (sceneBtn.isPreview ? root.previewAccent : root.theme.border)
                                        outlineColor: root.theme.border
                                        baseRadius: Math.min(10, Math.max(4, Tokens.familyRadius(root.theme, "buttonShape", 8, width, height)))
                                    }

                                    contentItem: Item {
                                        anchors.fill: parent

                                        // Mode Liste : indicateur à gauche, titre aligné à gauche, badge à droite
                                        RowLayout {
                                            visible: root.layoutMode === "list"
                                            anchors.fill: parent
                                            anchors.leftMargin: root.dense ? 8 : 10
                                            anchors.rightMargin: root.dense ? 8 : 10
                                            spacing: 8

                                            Rectangle {
                                                width: 7
                                                height: 7
                                                radius: 4
                                                color: sceneBtn.isCurrent
                                                    ? root.programInk
                                                    : (sceneBtn.isPreview ? root.previewAccent : root.theme.border)
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                Layout.minimumWidth: 0
                                                text: sceneBtn.modelData
                                                color: sceneBtn.inkColor
                                                font.pixelSize: root.titleFontPx
                                                font.bold: sceneBtn.isCurrent || sceneBtn.isPreview
                                                elide: Text.ElideRight
                                                verticalAlignment: Text.AlignVCenter
                                                textFormat: Text.PlainText
                                            }

                                            Rectangle {
                                                visible: root.showStatusBadges && (sceneBtn.isCurrent || sceneBtn.isPreview)
                                                implicitWidth: listBadgeLabel.implicitWidth + 10
                                                implicitHeight: 17
                                                radius: 4
                                                color: sceneBtn.isCurrent ? Qt.rgba(0, 0, 0, 0.28) : root.previewAccent
                                                Text {
                                                    id: listBadgeLabel
                                                    anchors.centerIn: parent
                                                    text: sceneBtn.isCurrent ? "PGM" : "PRV"
                                                    color: sceneBtn.isCurrent ? root.programInk : root.previewBadgeInk
                                                    font.pixelSize: root.badgeFontPx
                                                    font.bold: true
                                                    textFormat: Text.PlainText
                                                }
                                            }
                                        }

                                        // Mode Grille : nom centré multi-ligne + badge PGM/PRV discret en haut à droite
                                        Item {
                                            visible: root.layoutMode !== "list"
                                            anchors.fill: parent
                                            anchors.margins: root.dense ? 5 : 7

                                            Rectangle {
                                                id: gridStatusBadge
                                                objectName: sceneBtn.isCurrent ? "obsSceneGridPgmBadge" : (sceneBtn.isPreview ? "obsSceneGridPrvBadge" : "")
                                                visible: root.showStatusBadges && (sceneBtn.isCurrent || sceneBtn.isPreview) && sceneBtn.width >= 68
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                width: gridBadgeText.implicitWidth + 8
                                                height: 15
                                                radius: 4
                                                color: sceneBtn.isCurrent ? Qt.rgba(0, 0, 0, 0.30) : root.previewAccent
                                                Text {
                                                    id: gridBadgeText
                                                    anchors.centerIn: parent
                                                    text: sceneBtn.isCurrent ? "PGM" : "PRV"
                                                    color: sceneBtn.isCurrent ? root.programInk : root.previewBadgeInk
                                                    font.pixelSize: root.badgeFontPx
                                                    font.bold: true
                                                    textFormat: Text.PlainText
                                                }
                                            }

                                            Rectangle {
                                                visible: root.showStatusBadges && (sceneBtn.isCurrent || sceneBtn.isPreview) && sceneBtn.width < 68
                                                anchors.top: parent.top
                                                anchors.right: parent.right
                                                width: 7
                                                height: 7
                                                radius: 4
                                                color: sceneBtn.isCurrent ? root.programInk : root.previewAccent
                                            }

                                            Text {
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                anchors.verticalCenterOffset: gridStatusBadge.visible && sceneBtn.height >= 54 ? 6 : 0
                                                text: sceneBtn.modelData
                                                color: sceneBtn.inkColor
                                                font.pixelSize: root.titleFontPx
                                                font.bold: sceneBtn.isCurrent || sceneBtn.isPreview
                                                horizontalAlignment: Text.AlignHCenter
                                                verticalAlignment: Text.AlignVCenter
                                                wrapMode: Text.Wrap
                                                maximumLineCount: sceneBtn.height >= 56 ? 2 : 1
                                                elide: Text.ElideRight
                                                textFormat: Text.PlainText
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Empty / offline state when no scene is visible
                    Column {
                        objectName: "obsSceneGridEmpty"
                        visible: root.visibleScenes.length === 0
                        anchors.centerIn: parent
                        width: Math.max(0, parent.width - 16)
                        spacing: 4

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            text: root.obsDisconnected
                                ? root.tr("widget.obs.waitingObs", null, "En attente d'OBS Studio…")
                                : (root.allScenes.length > 0 ? root.tr("widget.obs.allScenesHidden", null, "Toutes les scènes sont masquées") : root.tr("widget.obs.noScenesDetected", null, "Aucune scène OBS détectée"))
                            color: root.theme.muted
                            font.pixelSize: Math.max(11, Math.min(14, root.titleFontPx))
                            font.bold: true
                            textFormat: Text.PlainText
                        }

                        Text {
                            visible: root.obsConnected && root.allScenes.length > 0
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            text: root.tr("widget.obs.reenableScenesHint", null, "Réactive des scènes dans les propriétés Studio.")
                            color: root.theme.muted
                            font.pixelSize: 11
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
        }
    }

    ObsDisconnectedBadge {
        visible: root.obsDisconnected
        theme: root.theme
        i18n: root.i18n
        compact: root.width < 150 || root.height < 90
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: root.dense ? 5 : 7
        anchors.rightMargin: root.dense ? 5 : 7
        z: 10
    }
}
