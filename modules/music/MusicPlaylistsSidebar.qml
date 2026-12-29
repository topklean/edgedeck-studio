import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../widgets/MusicPlayer.js" as MusicLogic

// Sleek Spotify/Apple Music style translucent glass left sidebar for playlists & smart views.
Rectangle {
    id: sidebar
    required property var host

    radius: 14
    color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.54)
    border.width: 1
    border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.10)
    clip: true

    function iconForPlaylist(pl) {
        if (!pl) return "playlist"
        const pid = String(pl.id || "")
        if (pid === "__folder__") return "folder"
        if (pid === "__favorites__" || pl.smartKind === "favorites") return "heartFilled"
        if (pid === "__lossless__" || pl.smartKind === "lossless") return "hd"
        if (pl.smart || pid.startsWith("__")) return "queue"
        return "playlist"
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 8

        // Sidebar top heading
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            MusicIconGlyph {
                Layout.preferredWidth: 14; Layout.preferredHeight: 14
                name: "library"
                ink: host.theme.accent
            }
            Text {
                Layout.fillWidth: true
                text: host.tr("music.playlistsHeading", { count: host.playlists.length }, "PLAYLISTS · " + host.playlists.length)
                color: host.theme.text
                opacity: 0.78
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 0.8
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                btnSize: 24
                glyph: "refresh"
                glyphSize: 13
                tip: host.tr("music.refreshLibraryTip", null, "Actualiser la bibliothèque")
                onClicked: host.refreshLibrary()
            }
        }

        // Scrollable playlists list
        ListView {
            id: sidebarList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 3
            boundsBehavior: Flickable.StopAtBounds
            model: host.playlists
            ScrollBar.vertical: ScrollBar {
                width: 4
                policy: ScrollBar.AsNeeded
                contentItem: Rectangle {
                    implicitWidth: 3; implicitHeight: 20; radius: 2
                    color: host.theme.muted; opacity: 0.35
                }
                background: Item {}
            }

            delegate: Rectangle {
                id: plItem
                required property var modelData
                readonly property bool isCurrent: modelData.id === host.currentPlaylistId
                readonly property bool isEditable: !!modelData.editable
                readonly property bool isConfirming: host.confirmDeleteId === modelData.id
                readonly property bool isRenaming: host.renamingPlaylistId === modelData.id

                width: sidebarList.width
                height: isConfirming ? 56 : (isRenaming ? 40 : 34)
                radius: 9
                color: isCurrent
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.20)
                    : (itemHover.containsMouse
                        ? Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.08)
                        : "transparent")
                border.width: isCurrent ? 1 : 0
                border.color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.45)
                Behavior on color { ColorAnimation { duration: 120 } }

                // Left accent indicator pill on active playlist
                Rectangle {
                    visible: plItem.isCurrent
                    anchors.left: parent.left
                    anchors.leftMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: Math.max(12, parent.height - 16)
                    radius: 2
                    color: host.theme.accent
                }

                MouseArea {
                    id: itemHover
                    anchors.fill: parent
                    enabled: !host.preview && !plItem.isRenaming
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        host.confirmDeleteId = ""
                        host.renamingPlaylistId = ""
                        host.selectPlaylist(plItem.modelData.id)
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    anchors.topMargin: 4
                    anchors.bottomMargin: 4
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 7

                        MusicIconGlyph {
                            Layout.preferredWidth: 14; Layout.preferredHeight: 14
                            name: sidebar.iconForPlaylist(plItem.modelData)
                            ink: plItem.isCurrent
                                ? host.theme.accent
                                : (plItem.modelData.id === "__favorites__" ? "#ff5b7f" : host.theme.muted)
                        }

                        // Inline rename field
                        Rectangle {
                            visible: plItem.isRenaming
                            Layout.fillWidth: true
                            Layout.preferredHeight: 26
                            radius: 6
                            color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.78)
                            border.width: 1
                            border.color: host.theme.accent
                            TextInput {
                                id: sbRenameInput
                                anchors.fill: parent
                                anchors.leftMargin: 6; anchors.rightMargin: 6
                                verticalAlignment: TextInput.AlignVCenter
                                color: host.theme.text
                                font.pixelSize: 11
                                clip: true
                                maximumLength: 80
                                text: plItem.modelData.name
                                onVisibleChanged: if (visible) { text = plItem.modelData.name; forceActiveFocus(); selectAll() }
                                Keys.onReturnPressed: {
                                    if (text.trim().length > 0) host.commitRenamePlaylist(plItem.modelData.id, text.trim())
                                }
                                Keys.onEscapePressed: host.renamingPlaylistId = ""
                            }
                        }

                        Text {
                            visible: !plItem.isRenaming
                            Layout.fillWidth: true
                            text: plItem.modelData.name
                            color: plItem.isCurrent ? host.theme.text : host.theme.muted
                            font.pixelSize: 12
                            font.bold: plItem.isCurrent
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }

                        // Count badge (hidden while hovering editable item actions)
                        Text {
                            visible: !plItem.isRenaming && !(plItem.isEditable && (itemHover.containsMouse || plItem.isCurrent))
                            text: String(plItem.modelData.count || 0)
                            color: plItem.isCurrent ? host.theme.accent : host.theme.muted
                            opacity: 0.72
                            font.pixelSize: 10
                            textFormat: Text.PlainText
                        }

                        // Discrete inline actions on hover/active for editable playlists
                        RowLayout {
                            visible: !plItem.isRenaming && !plItem.isConfirming && plItem.isEditable && (itemHover.containsMouse || plItem.isCurrent)
                            spacing: 2

                            MusicPlayerBtn {
                                theme: host.theme; preview: host.preview
                                btnSize: 22; glyph: "plus"; glyphSize: 11
                                tip: host.tr("music.addTracksTip", null, "Ajouter des morceaux à cette playlist")
                                onClicked: host.openBuiltInTrackPickerFor(plItem.modelData.id)
                            }
                            MusicPlayerBtn {
                                theme: host.theme; preview: host.preview
                                btnSize: 22; glyph: "edit"; glyphSize: 11
                                tip: host.tr("music.renameTip", null, "Renommer")
                                onClicked: {
                                    host.confirmDeleteId = ""
                                    host.renamingPlaylistId = plItem.modelData.id
                                }
                            }
                            MusicPlayerBtn {
                                theme: host.theme; preview: host.preview
                                btnSize: 22; glyph: "trash"; glyphSize: 11; danger: true
                                tip: host.tr("music.deleteTip", null, "Supprimer la playlist")
                                onClicked: {
                                    host.renamingPlaylistId = ""
                                    host.confirmDeleteId = plItem.modelData.id
                                }
                            }
                        }
                    }

                    // Inline delete confirmation row
                    RowLayout {
                        visible: plItem.isConfirming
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
                            btnSize: 20; danger: true
                            caption: host.tr("common.yes", null, "Oui")
                            captionSize: 10
                            onClicked: {
                                host.confirmDeleteId = ""
                                host.deletePlaylist(plItem.modelData.id)
                            }
                        }
                        MusicPlayerBtn {
                            theme: host.theme; preview: host.preview
                            btnSize: 20
                            caption: host.tr("common.no", null, "Non")
                            captionSize: 10
                            onClicked: host.confirmDeleteId = ""
                        }
                    }
                }
            }
        }

        // Inline new playlist creation form
        RowLayout {
            visible: host.creatingPlaylist
            Layout.fillWidth: true
            spacing: 4
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: 8
                color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                border.width: 1
                border.color: sbNewPlInput.activeFocus ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.5)
                TextInput {
                    id: sbNewPlInput
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 8
                    verticalAlignment: TextInput.AlignVCenter
                    color: host.theme.text
                    font.pixelSize: 11
                    clip: true
                    maximumLength: 80
                    Keys.onReturnPressed: sbCreateBtn.clicked()
                    Keys.onEscapePressed: { text = ""; host.creatingPlaylist = false }
                    Text {
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        text: host.tr("music.newPlaylistPlaceholder", null, "Nom de la playlist (.m3u8)…")
                        color: host.theme.muted
                        font.pixelSize: 11
                        visible: !sbNewPlInput.text
                        textFormat: Text.PlainText
                    }
                }
            }
            MusicPlayerBtn {
                id: sbCreateBtn
                theme: host.theme; preview: host.preview
                btnSize: 28; primary: true
                caption: "OK"; captionSize: 10
                onClicked: {
                    const name = sbNewPlInput.text.trim()
                    if (!name) return
                    sbNewPlInput.text = ""
                    host.creatingPlaylist = false
                    host.createPlaylist(name)
                }
            }
        }

        // Bottom "+ Nouvelle playlist" subtle glass button
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: 9
            color: newPlBtnArea.containsMouse
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.22)
                : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.42)
            border.width: 1
            border.color: newPlBtnArea.containsMouse
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.60)
                : Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.10)
            RowLayout {
                anchors.centerIn: parent
                spacing: 5
                MusicIconGlyph {
                    Layout.preferredWidth: 12; Layout.preferredHeight: 12
                    name: "plus"
                    ink: newPlBtnArea.containsMouse ? host.theme.accent : host.theme.text
                }
                Text {
                    text: host.tr("music.newPlaylistShort", null, "Nouvelle playlist")
                    color: newPlBtnArea.containsMouse ? host.theme.accent : host.theme.text
                    font.pixelSize: 11
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
            MouseArea {
                id: newPlBtnArea
                anchors.fill: parent
                enabled: !host.preview
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    host.creatingPlaylist = !host.creatingPlaylist
                    host.confirmDeleteId = ""
                    if (host.creatingPlaylist) sbNewPlInput.forceActiveFocus()
                }
            }
        }

        // Mini Now Playing card at bottom of sidebar: 1-tap return to Now Playing + quick Play/Pause
        Rectangle {
            id: sidebarNowPlayingCard
            visible: !!host.currentTrack
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            radius: 10
            color: sbNowArea.containsMouse
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.22)
                : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.52)
            border.width: 1
            border.color: sbNowArea.containsMouse
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.60)
                : Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.12)
            Behavior on color { ColorAnimation { duration: 120 } }

            MouseArea {
                id: sbNowArea
                anchors.fill: parent
                enabled: !host.preview
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: host.libraryOpen = false
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: 34; Layout.preferredHeight: 34
                    radius: 7
                    color: host.theme.panel
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: host.currentCoverUrl
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(96, 96)
                        visible: status === Image.Ready
                    }
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        name: "playlist"
                        ink: host.theme.accent
                        visible: !host.currentCoverUrl
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: host.currentTitle
                        color: host.theme.text
                        font.pixelSize: 11
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: host.currentSubtitle
                        color: host.theme.muted
                        font.pixelSize: 9
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                MusicPlayerBtn {
                    theme: host.theme
                    preview: host.preview
                    btnSize: 26
                    primary: host.isPlaying
                    glyph: host.isPlaying ? "pause" : "play"
                    glyphSize: 12
                    onClicked: host.togglePlayPause()
                }
            }
        }
    }
}
