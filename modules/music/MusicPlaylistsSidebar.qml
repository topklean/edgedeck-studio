import QtQuick
import QtQuick.Layouts

// Translucent glass left sidebar for playlists & smart views (wide screens >= 580px).
Rectangle {
    id: sidebar
    required property var host

    function focusNewPlaylistInput() {
        playlistListContent.focusNewPlaylistInput()
    }

    radius: 14
    color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.54)
    border.width: 1
    border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.10)
    clip: true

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
                opacity: 0.82
                font.pixelSize: 11
                font.bold: true
                font.letterSpacing: 1
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                btnSize: 32
                glyph: "refresh"
                glyphSize: 15
                tip: host.tr("music.refreshLibraryTip", null, "Actualiser la bibliothèque")
                onClicked: host.refreshLibrary()
            }
        }

        // Shared playlist creation form & scrollable list
        MusicPlaylistListContent {
            id: playlistListContent
            host: sidebar.host
            compact: true
            Layout.fillWidth: true
            Layout.fillHeight: true
        }

        // Bottom "+ Nouvelle playlist" subtle glass button
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: 10
            color: newPlBtnArea.containsMouse
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.22)
                : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.42)
            border.width: 1
            border.color: newPlBtnArea.containsMouse
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.60)
                : Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.10)
            RowLayout {
                anchors.centerIn: parent
                spacing: 6
                MusicIconGlyph {
                    Layout.preferredWidth: 14; Layout.preferredHeight: 14
                    name: "plus"
                    ink: newPlBtnArea.containsMouse ? host.theme.accent : host.theme.text
                }
                Text {
                    text: host.tr("music.newPlaylistShort", null, "Nouvelle playlist")
                    color: newPlBtnArea.containsMouse ? host.theme.accent : host.theme.text
                    font.pixelSize: 12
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
                    if (host.creatingPlaylist) playlistListContent.focusNewPlaylistInput()
                }
            }
        }

        // Mini Now Playing card at bottom of sidebar: 1-tap return to Now Playing + quick Play/Pause
        Rectangle {
            id: sidebarNowPlayingCard
            visible: !!host.currentTrack
            Layout.fillWidth: true
            Layout.preferredHeight: 54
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
                    Layout.preferredWidth: 38; Layout.preferredHeight: 38
                    radius: 8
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
                        width: 16; height: 16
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
                        font.pixelSize: 12
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        text: host.currentSubtitle
                        color: host.theme.muted
                        font.pixelSize: 11
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                MusicPlayerBtn {
                    theme: host.theme
                    preview: host.preview
                    btnSize: 34
                    primary: host.isPlaying
                    glyph: host.isPlaying ? "pause" : "play"
                    glyphSize: 15
                    onClicked: host.togglePlayPause()
                }
            }
        }
    }
}
