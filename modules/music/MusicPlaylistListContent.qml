import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../widgets/MusicPlayer.js" as MusicLogic

// Shared playlist creation form + scrollable playlist list used by both
// MusicPlaylistsSidebar (wide >= 580px) and MusicPlaylistDrawer (narrow < 580px).
ColumnLayout {
    id: playlistContent
    required property var host
    property bool compact: false
    signal playlistPicked(string playlistId)

    function focusNewPlaylistInput() {
        newPlaylistInput.forceActiveFocus()
    }

    spacing: compact ? 6 : 6

    // Inline new playlist form (.m3u8)
    RowLayout {
        visible: host.creatingPlaylist
        Layout.fillWidth: true
        spacing: 5

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            radius: playlistContent.compact ? 8 : 5
            color: playlistContent.compact
                ? Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                : host.theme.surface
            border.width: 1
            border.color: newPlaylistInput.activeFocus
                ? host.theme.accent
                : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.55)

            TextInput {
                id: newPlaylistInput
                anchors.fill: parent
                anchors.leftMargin: 8; anchors.rightMargin: 8
                verticalAlignment: TextInput.AlignVCenter
                color: host.theme.text
                font.pixelSize: playlistContent.compact ? 11 : 12
                clip: true
                maximumLength: 80
                onVisibleChanged: if (visible) forceActiveFocus()
                Keys.onReturnPressed: createPlBtn.clicked()
                Keys.onEscapePressed: { text = ""; host.creatingPlaylist = false }
                Text {
                    anchors.fill: parent
                    verticalAlignment: TextInput.AlignVCenter
                    text: host.tr("music.newPlaylistPlaceholder", null, "Nom de la playlist (.m3u8)…")
                    color: host.theme.muted
                    font.pixelSize: playlistContent.compact ? 11 : 12
                    visible: !newPlaylistInput.text
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
        }

        MusicPlayerBtn {
            id: createPlBtn
            theme: host.theme
            preview: host.preview
            btnSize: 28
            implicitWidth: playlistContent.compact ? 38 : 46
            primary: true
            caption: "OK"
            captionSize: playlistContent.compact ? 10 : 11
            tip: host.tr("music.createPlaylistTip", null, "Créer la playlist")
            onClicked: {
                const name = newPlaylistInput.text.trim()
                if (name.length > 0) {
                    host.createPlaylistAction(name)
                    newPlaylistInput.text = ""
                    host.creatingPlaylist = false
                }
            }
        }
    }

    // Scrollable playlists list
    ListView {
        id: plListView
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: playlistContent.compact ? 3 : 4
        boundsBehavior: Flickable.StopAtBounds
        model: host.playlists

        ScrollBar.vertical: ScrollBar {
            id: plVBar
            readonly property bool canScroll: size > 0 && size < 0.999
            visible: canScroll
            width: playlistContent.compact ? 4 : 5
            padding: 0
            policy: ScrollBar.AsNeeded
            contentItem: Rectangle {
                implicitWidth: playlistContent.compact ? 3 : 4
                implicitHeight: 24
                radius: 2
                color: plVBar.pressed ? host.theme.accent : host.theme.muted
                opacity: plVBar.pressed ? 0.68 : 0.35
            }
            background: Item {}
        }

        delegate: Rectangle {
            id: plItem
            required property var modelData
            readonly property bool active: modelData.id === host.currentPlaylistId
            readonly property bool isManaged: modelData.kind === "managed"
            readonly property bool isFavorites: !!modelData.isFavorites
            readonly property bool isSmart: !!modelData.isSmart
            readonly property bool confirmingDelete: host.confirmDeleteId === modelData.id
            readonly property bool isRenaming: host.renamingPlaylistId === modelData.id
            readonly property bool showCompactActions: !isRenaming && (confirmingDelete || plItemMouse.containsMouse || active)

            width: Math.max(0, plListView.width - (playlistContent.compact ? 2 : 9))
            height: playlistContent.compact
                ? (confirmingDelete ? 58 : (isRenaming ? 40 : 36))
                : 46
            radius: playlistContent.compact ? 9 : 6
            color: active
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.20)
                : (plItemMouse.containsMouse
                    ? (playlistContent.compact
                        ? Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.08)
                        : host.theme.surface)
                    : (playlistContent.compact
                        ? "transparent"
                        : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.52)))
            border.width: (active || isRenaming) ? 1 : 0
            border.color: (active || isRenaming)
                ? (playlistContent.compact ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.50) : host.theme.accent)
                : "transparent"
            Behavior on color { ColorAnimation { duration: 120 } }

            // Left accent indicator pill on active playlist (sidebar)
            Rectangle {
                visible: playlistContent.compact && plItem.active
                anchors.left: parent.left
                anchors.leftMargin: 3
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: Math.max(12, parent.height - 16)
                radius: 2
                color: host.theme.accent
            }

            MouseArea {
                id: plItemMouse
                anchors.fill: parent
                enabled: !host.preview && !plItem.isRenaming
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    host.confirmDeleteId = ""
                    host.renamingPlaylistId = ""
                    host.selectPlaylist(plItem.modelData.id)
                    playlistContent.playlistPicked(plItem.modelData.id)
                }
            }

            // Inline rename mode
            RowLayout {
                visible: plItem.isRenaming
                anchors.fill: parent
                anchors.leftMargin: playlistContent.compact ? 10 : 7
                anchors.rightMargin: 6
                spacing: 4

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 26
                    radius: playlistContent.compact ? 6 : 4
                    color: playlistContent.compact
                        ? Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.78)
                        : host.theme.panel
                    border.width: 1
                    border.color: host.theme.accent
                    TextInput {
                        id: renamePlInput
                        anchors.fill: parent
                        anchors.leftMargin: 6; anchors.rightMargin: 6
                        verticalAlignment: TextInput.AlignVCenter
                        color: host.theme.text
                        font.pixelSize: playlistContent.compact ? 11 : 12
                        clip: true
                        maximumLength: 80
                        text: plItem.modelData.name
                        onVisibleChanged: if (visible) { text = plItem.modelData.name; forceActiveFocus(); selectAll() }
                        Keys.onReturnPressed: {
                            const v = text.trim()
                            if (v.length > 0) host.commitRenamePlaylist(plItem.modelData.id, v)
                        }
                        Keys.onEscapePressed: host.renamingPlaylistId = ""
                    }
                }

                MusicPlayerBtn {
                    theme: host.theme
                    preview: host.preview
                    btnSize: 24
                    primary: true
                    glyph: "check"; glyphSize: 12
                    tip: host.tr("music.confirmRenameTip", null, "Valider le renommage")
                    onClicked: {
                        const v = renamePlInput.text.trim()
                        if (v.length > 0) host.commitRenamePlaylist(plItem.modelData.id, v)
                    }
                }
                MusicPlayerBtn {
                    theme: host.theme
                    preview: host.preview
                    btnSize: 24
                    glyph: "close"; glyphSize: 12
                    tip: host.tr("music.cancel", null, "Annuler")
                    onClicked: host.renamingPlaylistId = ""
                }
            }

            // Standard playlist row
            ColumnLayout {
                visible: !plItem.isRenaming
                anchors.fill: parent
                anchors.leftMargin: playlistContent.compact ? 10 : 8
                anchors.rightMargin: 6
                anchors.topMargin: playlistContent.compact ? 4 : 0
                anchors.bottomMargin: playlistContent.compact ? 4 : 0
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: !playlistContent.compact
                    spacing: playlistContent.compact ? 7 : 5

                    MusicIconGlyph {
                        Layout.preferredWidth: playlistContent.compact ? 14 : 17
                        Layout.preferredHeight: playlistContent.compact ? 14 : 17
                        name: plItem.isFavorites
                            ? "heartFilled"
                            : (plItem.isSmart
                                ? MusicLogic.smartPlaylistIcon(plItem.modelData.smartKind || "")
                                : (plItem.modelData.id === "__folder__" ? "folder" : "playlist"))
                        ink: plItem.active
                            ? host.theme.accent
                            : (plItem.isFavorites ? "#ff5b7f" : (plItem.isSmart ? host.theme.accent : host.theme.muted))
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: plItem.modelData.name
                            color: plItem.active
                                ? (playlistContent.compact ? host.theme.text : host.theme.accent)
                                : (playlistContent.compact ? host.theme.muted : host.theme.text)
                            font.pixelSize: 12
                            font.bold: plItem.active
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        Text {
                            visible: !playlistContent.compact
                            Layout.fillWidth: true
                            text: MusicLogic.formatPlaylistMeta(plItem.modelData.count, plItem.modelData.totalDuration, plItem.modelData.format || "")
                            color: host.theme.muted
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                    }

                    // Compact count badge (hidden while inline actions are shown on hover/active)
                    Text {
                        visible: playlistContent.compact && !(plItem.showCompactActions && (plItem.isManaged || plItemMouse.containsMouse))
                        text: String(plItem.modelData.count || 0)
                        color: plItem.active ? host.theme.accent : host.theme.muted
                        opacity: 0.72
                        font.pixelSize: 10
                        textFormat: Text.PlainText
                    }

                    // Inline actions (add tracks, rename, duplicate, delete)
                    RowLayout {
                        visible: !playlistContent.compact || (plItem.showCompactActions && !plItem.confirmingDelete && (plItem.isManaged || plItemMouse.containsMouse))
                        spacing: playlistContent.compact ? 2 : 3

                        MusicPlayerBtn {
                            theme: host.theme; preview: host.preview
                            visible: plItem.isManaged && !plItem.confirmingDelete
                            btnSize: playlistContent.compact ? 24 : 32
                            glyph: playlistContent.compact ? "plus" : "addTracks"
                            glyphSize: playlistContent.compact ? 12 : 17
                            glyphColor: host.theme.accent
                            tip: host.tr("music.addTracksToPlaylistTip", null, "Ajouter des pistes à cette playlist")
                            onClicked: host.openBuiltInTrackPickerFor(plItem.modelData.id)
                        }

                        MusicPlayerBtn {
                            theme: host.theme; preview: host.preview
                            visible: plItem.isManaged && !plItem.isFavorites && !plItem.confirmingDelete
                            btnSize: playlistContent.compact ? 24 : 32
                            glyph: "edit"
                            glyphSize: playlistContent.compact ? 12 : 17
                            tip: host.tr("music.renamePlaylistTip", null, "Renommer la playlist")
                            onClicked: {
                                host.confirmDeleteId = ""
                                host.renamingPlaylistId = plItem.modelData.id
                            }
                        }

                        MusicPlayerBtn {
                            theme: host.theme; preview: host.preview
                            visible: !plItem.confirmingDelete
                            btnSize: playlistContent.compact ? 24 : 32
                            glyph: "copy"
                            glyphSize: playlistContent.compact ? 12 : 17
                            tip: host.tr("music.duplicatePlaylistTip", null, "Dupliquer en playlist .m3u8")
                            onClicked: host.duplicatePlaylistAction(plItem.modelData.id)
                        }

                        MusicPlayerBtn {
                            theme: host.theme; preview: host.preview
                            visible: plItem.isManaged && (!playlistContent.compact || !plItem.confirmingDelete)
                            btnSize: playlistContent.compact ? 24 : 32
                            implicitWidth: (!playlistContent.compact && plItem.confirmingDelete) ? 68 : (playlistContent.compact ? 24 : 32)
                            danger: playlistContent.compact || plItem.confirmingDelete
                            glyph: (!playlistContent.compact && plItem.confirmingDelete) ? "" : "trash"
                            glyphSize: playlistContent.compact ? 12 : 17
                            caption: (!playlistContent.compact && plItem.confirmingDelete) ? host.tr("music.deleteConfirmCaption", null, "Suppr. ?") : ""
                            captionSize: 10
                            tip: plItem.confirmingDelete
                                ? host.tr("music.deleteConfirmTip", null, "Cliquer pour supprimer la playlist")
                                : host.tr("music.deletePlaylistTip", null, "Supprimer la playlist")
                            onClicked: {
                                if (plItem.confirmingDelete) {
                                    host.deleteManagedPlaylist(plItem.modelData.id)
                                } else {
                                    host.renamingPlaylistId = ""
                                    host.confirmDeleteId = plItem.modelData.id
                                }
                            }
                        }
                    }
                }

                // Inline delete confirmation row for compact sidebar
                RowLayout {
                    visible: playlistContent.compact && plItem.confirmingDelete
                    Layout.fillWidth: true
                    spacing: 4
                    Text {
                        Layout.fillWidth: true
                        text: host.tr("music.confirmDeleteShort", null, "Supprimer ?")
                        color: "#ef7777"
                        font.pixelSize: 10
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                    MusicPlayerBtn {
                        theme: host.theme; preview: host.preview
                        btnSize: 22; danger: true
                        caption: host.tr("common.yes", null, "Oui")
                        captionSize: 10
                        onClicked: host.deleteManagedPlaylist(plItem.modelData.id)
                    }
                    MusicPlayerBtn {
                        theme: host.theme; preview: host.preview
                        btnSize: 22
                        caption: host.tr("common.no", null, "Non")
                        captionSize: 10
                        onClicked: host.confirmDeleteId = ""
                    }
                }
            }
        }
    }
}
