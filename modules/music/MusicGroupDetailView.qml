import QtQuick
import QtQuick.Layouts
import "../../design" as Design
import "../../widgets/MusicPlayer.js" as MusicLogic

// Album / Folder detail view when a group card is opened.
ColumnLayout {
    id: groupDetailView
    required property var host
    property alias trackList: groupDetailTrackList

    visible: !host.addingTracksMode && host.viewMode !== "tracks" && !!host.activeGroup
    spacing: 6

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.max(60, host.zPx(60))
        radius: 12
        color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.52)
        border.width: 1
        border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.10)
        RowLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 10

            Rectangle {
                readonly property int detCovSz: Math.max(44, host.zPx(46))
                Layout.preferredWidth: detCovSz
                Layout.preferredHeight: detCovSz
                radius: 8
                color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.6)
                clip: true
                Design.EdgeRoundedClip {
                    anchors.fill: parent
                    radius: 8
                    Image {
                        id: detailCoverImg
                        anchors.fill: parent
                        source: (!host.demoPreview && host.activeGroup && host.activeGroup.coverUrl) ? host.activeGroup.coverUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        cache: true
                        sourceSize: Qt.size(192, 192)
                        visible: status === Image.Ready
                    }
                }
                MusicIconGlyph {
                    visible: detailCoverImg.status !== Image.Ready
                    anchors.centerIn: parent
                    width: 18; height: 18
                    name: host.viewMode === "folders" ? "folder" : (host.viewMode === "artists" ? "artist" : "grid")
                    ink: host.theme.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    Layout.fillWidth: true
                    text: host.activeGroup ? host.activeGroup.title : ""
                    color: host.theme.text
                    font.pixelSize: host.zFont(12)
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    text: host.activeGroup
                        ? ((host.activeGroup.subtitle ? (host.activeGroup.subtitle + " · ") : "") + MusicLogic.formatPlaylistMeta(host.activeGroup.count, host.activeGroup.totalDuration, ""))
                        : ""
                    color: host.theme.muted
                    font.pixelSize: host.zFont(10)
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            MusicPlayerBtn {
                id: detailPlayPauseBtn
                theme: host.theme
                preview: host.preview
                readonly property bool isDetailCurrent: host.isGroupCurrent(host.activeGroup)
                readonly property bool isDetailPlaying: isDetailCurrent && host.isPlaying
                btnSize: 34
                primary: true
                glyph: isDetailPlaying ? "pause" : "play"; glyphSize: 17
                tip: isDetailPlaying
                    ? host.tr("music.pauseGroupTip", null, "Mettre en pause")
                    : host.tr("music.playGroupTip", null, "Lire tout l'album / dossier")
                onClicked: {
                    if (isDetailCurrent) host.togglePlayPause()
                    else if (host.activeGroup) host.playGroupTracks(host.activeGroup.tracks)
                }
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                btnSize: 34
                glyph: "queue"; glyphSize: 17; glyphColor: host.theme.accent
                tip: host.tr("music.enqueueGroupTip", null, "Ajouter tout à la file « À suivre »")
                onClicked: if (host.activeGroup) host.enqueueGroupTracks(host.activeGroup.tracks)
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                btnSize: 34
                glyph: "addTracks"; glyphSize: 17; glyphColor: host.theme.text
                tip: host.tr("music.addGroupToPlaylistTip", null, "Ajouter tout à une playlist")
                onClicked: if (host.activeGroup) host.requestAddTracks(host.activeGroup.tracks.map(t => t.path), host.activeGroup.title)
            }
            MusicPlayerBtn {
                theme: host.theme
                preview: host.preview
                visible: !host.preview && !!(host.activeGroup && host.activeGroup.tracks && host.activeGroup.tracks.length > 0 && host.activeGroup.tracks[0].path)
                btnSize: 34
                glyph: "backdrop"; glyphSize: 17; glyphColor: host.theme.text
                tip: host.tr("music.changeCoverTip", null, "Changer la jaquette (image locale ou en ligne)")
                onClicked: {
                    if (host.activeGroup && host.activeGroup.tracks && host.activeGroup.tracks.length > 0)
                        host.openCoverPickerForTrack(host.activeGroup.tracks[0].path)
                }
            }
            MusicPlayerBtn {
                id: hideGroupFolderBtn
                theme: host.theme
                preview: host.preview
                visible: !host.preview && !!(host.activeGroup && host.activeGroup.folderPath)
                btnSize: 34
                glyph: "eyeOff"; glyphSize: 17
                tip: host.tr("music.hideFolderLibraryTip", null, "Masquer ce dossier de la bibliothèque (sans supprimer les fichiers)")
                onClicked: if (host.activeGroup && host.activeGroup.folderPath) host.excludeFolderAction(host.activeGroup.folderPath)
            }
        }
    }

    ListView {
        id: groupDetailTrackList
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 3
        interactive: !host.viewReloadFrozen
        opacity: host.viewReloadFrozen ? 0.38 : 1.0
        Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        boundsBehavior: Flickable.StopAtBounds
        model: host.activeGroup ? host.activeGroup.tracks : []
        onContentYChanged: {
            if (!host._restoringScroll && host.liveBound && host.activeGroup && contentHeight > 0) {
                host.musicService.saveScrollPosition(host.currentDetailScrollKey(), contentY)
            }
        }
        delegate: Rectangle {
            id: gTrackRow
            required property int index
            required property var modelData
            readonly property int origIdx: modelData.originalIndex !== undefined ? modelData.originalIndex : index
            readonly property bool isCurrent: !host.demoPreview && !!(host.currentTrack && modelData && host.currentTrack.path === modelData.path)
            readonly property bool isFavorite: !host.preview && MusicLogic.isFavoriteTrack(host.favoritesMap, modelData)
            width: Math.max(0, ListView.view.width - 6)
            height: host.zPx(42)
            radius: 5
            color: isCurrent
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.18)
                : gTrackArea.containsMouse ? Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.9) : host.theme.panel
            border.width: 1
            border.color: isCurrent ? host.theme.accent : "transparent"

            MouseArea {
                id: gTrackArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        host.openTrackMenu(gTrackRow.modelData, gTrackRow.origIdx)
                    else if (gTrackRow.isCurrent)
                        host.togglePlayPause()
                    else if (host.activeGroup && Array.isArray(host.activeGroup.tracks))
                        host.playGroupTracks(host.activeGroup.tracks, gTrackRow.index)
                    else
                        host.playIndex(gTrackRow.origIdx, true)
                }
                onPressAndHold: host.openTrackMenu(gTrackRow.modelData, gTrackRow.origIdx)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8; anchors.rightMargin: 6
                spacing: 6
                Item {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    MusicIconGlyph {
                        visible: gTrackRow.isCurrent
                        anchors.centerIn: parent
                        width: 15; height: 15
                        name: host.isPlaying ? "pause" : "play"
                        ink: host.theme.accent
                    }
                    Text {
                        visible: !gTrackRow.isCurrent
                        anchors.centerIn: parent
                        text: (gTrackRow.modelData.trackNumber || 0) > 0 ? String(gTrackRow.modelData.trackNumber) : String(gTrackRow.index + 1)
                        color: host.theme.muted
                        font.pixelSize: 11
                        textFormat: Text.PlainText
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: gTrackRow.modelData.title || gTrackRow.modelData.fileName || host.tr("music.defaultTrack", null, "Piste")
                    color: gTrackRow.isCurrent ? host.theme.accent : host.theme.text
                    font.pixelSize: host.zFont(12)
                    font.bold: gTrackRow.isCurrent
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Text {
                    visible: (gTrackRow.modelData.duration || 0) > 0
                    text: MusicLogic.formatTime((gTrackRow.modelData.duration || 0) * 1000)
                    color: host.theme.muted
                    font.pixelSize: 11
                    textFormat: Text.PlainText
                }
                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                    color: "transparent"
                    MusicIconGlyph {
                        anchors.centerIn: parent; width: 18; height: 18
                        name: gTrackRow.isFavorite ? "heartFilled" : "heart"
                        ink: gTrackRow.isFavorite ? host.theme.accent : host.theme.muted
                        opacity: gTrackRow.isFavorite ? 1.0 : 0.48
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (gTrackRow.modelData && gTrackRow.modelData.path) host.toggleFavoriteTrack(gTrackRow.modelData.path)
                    }
                }
                Rectangle {
                    Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                    color: "transparent"
                    MusicIconGlyph { anchors.centerIn: parent; width: 19; height: 19; name: "more"; ink: host.theme.muted }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: host.openTrackMenu(gTrackRow.modelData, gTrackRow.origIdx)
                    }
                }
            }
        }
    }
}
