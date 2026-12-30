import QtQuick
import QtQuick.Layouts
import "../../widgets/MusicPlayer.js" as MusicLogic

// Lazy-loaded target-playlist picker overlay when adding tracks to one of multiple playlists.
Rectangle {
    id: targetPlaylistPicker
    required property var host
    signal createNewRequested()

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
            Text {
                Layout.fillWidth: true
                text: host.tr("music.addTargetHeading", { label: host.pendingAddLabel }, "Ajouter « " + host.pendingAddLabel + " » à :")
                color: host.theme.accent
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                btnSize: 32
                tip: host.tr("music.cancel", null, "Annuler")
                onClicked: {
                    host.targetPickerOpen = false
                    host.pendingAddPaths = []
                    host.pendingAddLabel = ""
                }
                contentItem: Item {
                    MusicIconGlyph { anchors.centerIn: parent; width: 15; height: 15; name: "close"; ink: host.theme.muted }
                }
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            model: host.managedPlaylists
            delegate: Rectangle {
                required property var modelData
                width: ListView.view.width
                height: 40
                radius: 8
                color: targetChoiceArea.containsMouse
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.18)
                    : host.theme.surface
                border.width: 1
                border.color: targetChoiceArea.containsMouse ? host.theme.accent : host.theme.border
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    spacing: 6
                    MusicIconGlyph {
                        width: 14; height: 14
                        name: modelData.isFavorites ? "heartFilled" : "playlist"
                        ink: modelData.isFavorites ? host.theme.accent : host.theme.muted
                    }
                    Text {
                        Layout.fillWidth: true
                        text: modelData.name
                        color: host.theme.text
                        font.pixelSize: 13
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        text: MusicLogic.formatPlaylistMeta(modelData.count, modelData.totalDuration, "")
                        color: host.theme.muted
                        font.pixelSize: 11
                        textFormat: Text.PlainText
                    }
                }
                MouseArea {
                    id: targetChoiceArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: host.addTracksToPlaylist(modelData.id, host.pendingAddPaths)
                }
            }
        }

        MusicPlayerBtn {
            theme: host.theme
            preview: host.preview
            Layout.fillWidth: true
            btnSize: 34
            activeState: true
            caption: host.tr("music.createNewPlaylistBtn", null, "+ Créer une nouvelle playlist")
            captionSize: 12
            onClicked: targetPlaylistPicker.createNewRequested()
        }
    }
}
