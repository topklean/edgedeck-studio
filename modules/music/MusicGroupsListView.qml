import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design" as Design
import "../../widgets/MusicPlayer.js" as MusicLogic

// Albums / Folders horizontal ListView (alternative to cover GridView, zoomable covers & text).
ListView {
    id: albumFolderListView
    required property var host

    visible: !host.addingTracksMode && host.viewMode !== "tracks" && !host.activeGroup && host.groupsLayout === "list"
    clip: true
    spacing: 4
    interactive: !host.viewReloadFrozen
    opacity: host.viewReloadFrozen ? 0.38 : 1.0
    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    boundsBehavior: Flickable.StopAtBounds
    model: host.groupsGridCount
    onContentYChanged: {
        if (!host._restoringScroll && host.liveBound && host.viewMode !== "tracks" && !host.activeGroup && host.groupsLayout === "list" && contentHeight > 0) {
            host.musicService.saveScrollPosition(host.currentGroupsScrollKey(), contentY)
        }
        if (!host._restoringScroll && host.isIndexedPlaylist && !host.loadingGroupsView && contentHeight > height + 1) {
            host.ensureVisibleGroupsLoaded()
        }
    }
    ScrollBar.vertical: ScrollBar {
        id: groupListVBar
        readonly property bool canScroll: size > 0 && size < 0.999
        visible: canScroll
        width: 5
        padding: 0
        policy: ScrollBar.AsNeeded
        contentItem: Rectangle {
            implicitWidth: 4; implicitHeight: 24; radius: 2
            color: groupListVBar.pressed ? host.theme.accent : host.theme.muted
            opacity: groupListVBar.pressed ? 0.68 : 0.34
        }
        background: Item {}
    }
    delegate: Rectangle {
        id: gListRow
        required property int index
        readonly property var modelData: {
            void(host.groupsPagesRev)
            return host.resolveGroupAt(index)
        }
        readonly property bool isPlaceholder: !modelData || !modelData.key
        readonly property bool isGroupNow: !isPlaceholder && host.isGroupCurrent(modelData)
        readonly property bool isGroupPlaying: isGroupNow && host.isPlaying
        onIsPlaceholderChanged: if (isPlaceholder) host.ensureGroupForIndex(index)
        Component.onCompleted: if (isPlaceholder) host.ensureGroupForIndex(index)
        width: Math.max(0, albumFolderListView.width - 9)
        height: host.groupListRowHeight
        radius: 6
        opacity: isPlaceholder ? 0.38 : 1.0
        color: !isPlaceholder && (gListArea.containsMouse || isGroupNow)
            ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, isGroupNow ? 0.16 : 0.10)
            : host.theme.panel
        border.width: isGroupNow ? 1.5 : 1
        border.color: !isPlaceholder && (gListArea.containsMouse || isGroupNow) ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.55)

        MouseArea {
            id: gListArea
            anchors.fill: parent
            enabled: !host.preview && !gListRow.isPlaceholder
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: host.selectGroupAction(gListRow.modelData.key, gListRow.modelData)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 6; anchors.rightMargin: 8
            spacing: 8

            Rectangle {
                readonly property int covSz: Math.max(32, host.groupListRowHeight - 10)
                Layout.preferredWidth: covSz
                Layout.preferredHeight: covSz
                radius: 5
                color: host.theme.surface
                clip: true
                Design.EdgeRoundedClip {
                    anchors.fill: parent
                    radius: 5
                    Image {
                        id: gListCoverImg
                        anchors.fill: parent
                        source: !host.demoPreview && gListRow.modelData.coverUrl ? gListRow.modelData.coverUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        cache: true
                        sourceSize: Qt.size(256, 256)
                        visible: status === Image.Ready
                    }
                }
                MusicIconGlyph {
                    visible: gListCoverImg.status !== Image.Ready
                    anchors.centerIn: parent
                    width: 20; height: 20
                    name: host.viewMode === "folders" ? "folder" : (host.viewMode === "artists" ? "artist" : "grid")
                    ink: host.theme.accent
                    opacity: 0.55
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5
                    Text {
                        Layout.fillWidth: true
                        text: gListRow.isPlaceholder ? "…" : (gListRow.modelData.title || "")
                        color: gListRow.isGroupNow ? host.theme.accent : host.theme.text
                        font.pixelSize: host.zFont(13)
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Rectangle {
                        visible: !gListRow.isPlaceholder && !!gListRow.modelData.allLossless
                        implicitWidth: 24; implicitHeight: 15
                        radius: 4
                        color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.72)
                        border.width: 1
                        border.color: host.theme.border
                        Text {
                            anchors.centerIn: parent
                            text: "HD"
                            color: host.theme.muted
                            font.pixelSize: 9
                            textFormat: Text.PlainText
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: gListRow.isPlaceholder ? "" : ((gListRow.modelData.subtitle ? (gListRow.modelData.subtitle + " · ") : "") + MusicLogic.formatPlaylistMeta(gListRow.modelData.count, gListRow.modelData.totalDuration, ""))
                    color: host.theme.muted
                    font.pixelSize: host.zFont(11)
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            Rectangle {
                visible: !host.preview && !gListRow.isPlaceholder && host.viewMode === "folders" && !!(gListRow.modelData.folderPath)
                Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                color: hideListFolderArea.containsMouse ? Qt.rgba(0.94, 0.47, 0.47, 0.16) : "transparent"
                MusicIconGlyph {
                    anchors.centerIn: parent
                    width: 17; height: 17
                    name: "eyeOff"
                    ink: hideListFolderArea.containsMouse ? "#ef7777" : host.theme.muted
                    opacity: hideListFolderArea.containsMouse || gListArea.containsMouse ? 0.92 : 0.45
                }
                MouseArea {
                    id: hideListFolderArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: host.excludeFolderAction(gListRow.modelData.folderPath)
                }
            }

            Rectangle {
                visible: !host.preview && !gListRow.isPlaceholder
                Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17
                color: gListRow.isGroupNow
                    ? host.theme.accent
                    : (gListPlayArea.containsMouse ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.22) : host.theme.surface)
                border.width: 1
                border.color: (gListRow.isGroupNow || gListPlayArea.containsMouse) ? host.theme.accent : host.theme.border
                MusicIconGlyph {
                    anchors.centerIn: parent
                    width: 17; height: 17
                    name: gListRow.isGroupPlaying ? "pause" : "play"
                    ink: gListRow.isGroupNow ? (host.theme.black || "#070a10") : host.theme.accent
                }
                MouseArea {
                    id: gListPlayArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (gListRow.isGroupNow) host.togglePlayPause()
                        else host.playGroupCard(gListRow.modelData)
                    }
                }
            }
        }
    }
}
