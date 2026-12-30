import QtQuick
import QtQuick.Layouts

// Lazy-loaded Play Queue ("À suivre") overlay panel.
Rectangle {
    id: queuePanel
    required property var host

    radius: 12
    color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.96)
    border.width: 1
    border.color: host.theme.accent
    MouseArea { anchors.fill: parent }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            MusicIconGlyph { width: 14; height: 14; name: "queue"; ink: host.theme.accent }
            Text {
                Layout.fillWidth: true
                text: host.tr("music.queueHeading", { count: host.playQueue.length }, "FILE « À SUIVRE » · " + host.playQueue.length)
                color: host.theme.accent
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                visible: host.playQueue.length > 0
                btnSize: 32
                danger: true
                caption: host.tr("music.queueClearCaption", null, "Vider")
                captionSize: 11
                tip: host.tr("music.queueClearTip", null, "Vider la file d'attente")
                onClicked: host.clearQueue()
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                btnSize: 32
                glyph: "close"; glyphSize: 15
                tip: host.tr("music.queueCloseTip", null, "Fermer la file")
                onClicked: host.queuePanelOpen = false
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: host.playQueue
            delegate: Rectangle {
                id: qRow
                required property int index
                required property var modelData
                width: ListView.view.width
                height: 44
                radius: 8
                color: qRowArea.containsMouse
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.16)
                    : host.theme.surface
                border.width: 1
                border.color: qRowArea.containsMouse ? host.theme.accent : host.theme.border
                MouseArea {
                    id: qRowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: host.playQueueAtIndex(qRow.index)
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 6
                    spacing: 5
                    Text {
                        text: String(qRow.index + 1)
                        color: host.theme.accent
                        font.pixelSize: 11
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: qRow.modelData.title || qRow.modelData.fileName || host.tr("music.defaultTrack", null, "Piste")
                            color: host.theme.text
                            font.pixelSize: 13
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Text {
                            visible: !!(qRow.modelData.artist)
                            Layout.fillWidth: true
                            text: qRow.modelData.artist || ""
                            color: host.theme.muted
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }
                    MusicPlayerBtn {
                        theme: host.theme
                        preview: host.preview
                        visible: qRow.index > 0
                        btnSize: 32
                        tip: host.tr("music.queueMoveUpTip", null, "Monter dans la file")
                        onClicked: host.moveQueueAt(qRow.index, qRow.index - 1)
                        contentItem: Item {
                            MusicIconGlyph { anchors.centerIn: parent; width: 15; height: 15; name: "up"; ink: host.theme.muted }
                        }
                    }
                    MusicPlayerBtn {
                        theme: host.theme
                        preview: host.preview
                        visible: qRow.index + 1 < host.playQueue.length
                        btnSize: 32
                        tip: host.tr("music.queueMoveDownTip", null, "Descendre dans la file")
                        onClicked: host.moveQueueAt(qRow.index, qRow.index + 1)
                        contentItem: Item {
                            MusicIconGlyph { anchors.centerIn: parent; width: 15; height: 15; name: "down"; ink: host.theme.muted }
                        }
                    }
                    MusicPlayerBtn {
                        theme: host.theme
                        preview: host.preview
                        btnSize: 32
                        tip: host.tr("music.queueRemoveTip", null, "Retirer de la file")
                        onClicked: host.removeQueueAt(qRow.index)
                        contentItem: Item {
                            MusicIconGlyph { anchors.centerIn: parent; width: 15; height: 15; name: "close"; ink: "#ef7777" }
                        }
                    }
                }
            }
        }

        Text {
            visible: host.playQueue.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            color: host.theme.muted
            font.pixelSize: 11
            text: host.tr("music.queueEmpty", null, "File vide.\nClic sur l’icône file d’une piste pour l’ajouter à la suite (clic droit : jouer juste après).")
            textFormat: Text.PlainText
        }
    }
}
