import QtQuick
import QtQuick.Layouts
import "../../widgets/MusicPlayer.js" as MusicLogic

// Album / Artist / Folder track list (the group header is merged into the unified Library top bar).
ColumnLayout {
    id: groupDetailView
    required property var host
    property alias trackList: groupDetailTrackList

    visible: !host.addingTracksMode && host.viewMode !== "tracks" && !!host.activeGroup
    spacing: 0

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
            height: host.zPx(46)
            radius: 8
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
                anchors.leftMargin: 10; anchors.rightMargin: 6
                spacing: 8
                Item {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    MusicIconGlyph {
                        visible: gTrackRow.isCurrent
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: host.isPlaying ? "pause" : "play"
                        ink: host.theme.accent
                    }
                    Text {
                        visible: !gTrackRow.isCurrent
                        anchors.centerIn: parent
                        text: (gTrackRow.modelData.trackNumber || 0) > 0 ? String(gTrackRow.modelData.trackNumber) : String(gTrackRow.index + 1)
                        color: host.theme.muted
                        font.pixelSize: 12
                        textFormat: Text.PlainText
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: gTrackRow.modelData.title || gTrackRow.modelData.fileName || host.tr("music.defaultTrack", null, "Piste")
                    color: gTrackRow.isCurrent ? host.theme.accent : host.theme.text
                    font.pixelSize: host.zFont(13)
                    font.bold: gTrackRow.isCurrent
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Text {
                    visible: (gTrackRow.modelData.duration || 0) > 0
                    text: MusicLogic.formatTime((gTrackRow.modelData.duration || 0) * 1000)
                    color: host.theme.muted
                    font.pixelSize: 12
                    textFormat: Text.PlainText
                }
                Rectangle {
                    Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 18
                    color: "transparent"
                    MusicIconGlyph {
                        anchors.centerIn: parent; width: 19; height: 19
                        name: gTrackRow.isFavorite ? "heartFilled" : "heart"
                        ink: gTrackRow.isFavorite ? host.theme.accent : host.theme.muted
                        opacity: gTrackRow.isFavorite ? 1.0 : 0.52
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: if (gTrackRow.modelData && gTrackRow.modelData.path) host.toggleFavoriteTrack(gTrackRow.modelData.path)
                    }
                }
                Rectangle {
                    Layout.preferredWidth: 36; Layout.preferredHeight: 36; radius: 18
                    color: "transparent"
                    MusicIconGlyph { anchors.centerIn: parent; width: 20; height: 20; name: "more"; ink: host.theme.muted }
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
