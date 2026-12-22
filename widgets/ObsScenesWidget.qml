import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "../design" as Design

Rectangle {
    id: tile
    required property var theme
    property var obs: ({})
    property bool obsBusy: false
    property string obsError: ""
    property string label: ""
    property int valueSize: 16
    property bool frameless: false
    property bool preview: false
    signal sceneRequested(string sceneName)

    readonly property var sourceData: preview
        ? ({status:"idle", obs_connected:true, scenes:["Intro", "Jeu", "Discussion", "Pause"], current_scene:"Jeu", preview_scene:"", message:"Aperçu OBS WebSocket"})
        : (obs || ({}))
    readonly property bool obsConnected: sourceData.obs_connected === true
    readonly property var sceneList: Array.isArray(sourceData.scenes) ? sourceData.scenes : []
    readonly property string currentScene: typeof sourceData.current_scene === "string" ? sourceData.current_scene : ""
    readonly property string previewScene: typeof sourceData.preview_scene === "string" ? sourceData.preview_scene : ""
    readonly property bool compact: width < 220 || height < 110
    readonly property int columns: width >= 420 ? 3 : width >= 200 ? 2 : 1
    readonly property int buttonFont: Math.max(12, Math.min(20, Math.round(valueSize * 0.72)))
    readonly property color accentColor: theme.accent
    readonly property color onAccentColor: (0.2126 * accentColor.r + 0.7152 * accentColor.g + 0.0722 * accentColor.b > 0.53 ? "#10151d" : "#ffffff")
    readonly property string emptyMessage: {
        if (!obsConnected)
            return typeof sourceData.message === "string" && sourceData.message.length > 0 ? sourceData.message : "OBS Studio hors ligne"
        return "Aucune scène OBS détectée"
    }

    radius: frameless ? Tokens.widgetRadius : Tokens.familyRadius(theme, "widgetShape", Tokens.widgetRadius, width, height)
    color: Tokens.widgetFill(theme, theme.panel, frameless)
    border.width: Tokens.widgetBorder(theme, 1, frameless)
    border.color: theme.border
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: tile.compact ? 6 : 10
        spacing: tile.compact ? 5 : 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Text {
                Layout.fillWidth: true
                text: tile.label || "SCÈNES OBS"
                color: tile.theme.accent
                font.pixelSize: tile.compact ? 10 : 12
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            Rectangle {
                radius: Tokens.compactRadius
                color: tile.theme.surface
                border.width: 1
                border.color: tile.obsConnected ? Tokens.liveColor : tile.theme.border
                Layout.preferredHeight: tile.compact ? 18 : 20
                Layout.preferredWidth: statusRow.implicitWidth + 10
                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 5
                    Rectangle {
                        width: 7
                        height: 7
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: tile.obsConnected ? Tokens.liveColor : tile.theme.muted
                    }
                    Text {
                        text: tile.obsConnected ? "Connecté" : "Déconnecté"
                        color: tile.theme.text
                        font.pixelSize: tile.compact ? 9 : 10
                        font.bold: true
                        textFormat: Text.PlainText
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Flickable {
                id: sceneScroll
                anchors.fill: parent
                visible: tile.obsConnected && tile.sceneList.length > 0
                contentWidth: width
                contentHeight: sceneGrid.implicitHeight
                flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds
                interactive: !tile.preview && contentHeight > height
                clip: true

                GridLayout {
                    id: sceneGrid
                    width: sceneScroll.width
                    columns: tile.columns
                    columnSpacing: tile.compact ? 4 : 6
                    rowSpacing: tile.compact ? 4 : 6

                    Repeater {
                        model: tile.sceneList
                        Button {
                            id: sceneBtn
                            required property string modelData
                            readonly property bool isCurrent: modelData === tile.currentScene
                            readonly property bool isPreview: !isCurrent && modelData === tile.previewScene
                            objectName: "obsSceneButton"
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.preferredHeight: 44
                            enabled: !tile.preview && tile.obsConnected && !tile.obsBusy
                            focusPolicy: Qt.NoFocus
                            padding: 8
                            Accessible.name: "Activer la scène OBS " + modelData
                            onClicked: if (!isCurrent) tile.sceneRequested(modelData)

                            contentItem: RowLayout {
                                spacing: 6
                                Rectangle {
                                    width: 7
                                    height: 7
                                    radius: 4
                                    visible: sceneBtn.isCurrent || sceneBtn.isPreview
                                    color: sceneBtn.isCurrent ? tile.onAccentColor : tile.theme.accent
                                }
                                Text {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: sceneBtn.modelData
                                    color: sceneBtn.isCurrent ? tile.onAccentColor : tile.theme.text
                                    font.pixelSize: tile.buttonFont
                                    font.bold: sceneBtn.isCurrent
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                    textFormat: Text.PlainText
                                }
                            }
                            background: Design.EdgeButtonFace {
                                appearance: tile.theme
                                selectedFirst: true
                                selected: sceneBtn.isCurrent
                                pressed: sceneBtn.down
                                normalColor: tile.theme.surface
                                filledColor: tile.theme.surface
                                selectedColor: tile.theme.accent
                                pressedColor: tile.theme.border
                                strokeWidth: 1
                                focused: sceneBtn.activeFocus || sceneBtn.isPreview
                                strokeColor: sceneBtn.isCurrent || sceneBtn.isPreview ? tile.theme.accent : tile.theme.border
                                outlineColor: tile.theme.border
                                baseRadius: Tokens.buttonRadius
                            }
                        }
                    }
                }
            }

            Text {
                objectName: "obsScenesEmpty"
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 12)
                visible: !tile.obsConnected || tile.sceneList.length === 0
                text: tile.emptyMessage
                color: tile.theme.muted
                font.pixelSize: tile.compact ? 11 : 13
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }
        }

        Text {
            objectName: "obsScenesError"
            visible: !tile.preview && tile.obsError.length > 0
            Layout.fillWidth: true
            text: tile.obsError
            color: "#ff7979"
            font.pixelSize: 11
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }
}
