import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design" as Design
import "../../widgets/MusicPlayer.js" as MusicLogic

// Albums / Folders cover-art GridView (virtualized sparse model, zoomable covers & text).
GridView {
    id: albumFolderGrid
    required property var host

    visible: !host.addingTracksMode && host.viewMode !== "tracks" && !host.activeGroup && host.groupsLayout !== "list"
    clip: true
    interactive: !host.viewReloadFrozen
    opacity: host.viewReloadFrozen ? 0.38 : 1.0
    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    boundsBehavior: Flickable.StopAtBounds
    readonly property int targetTileW: Math.max(100, Math.round(122 * host.zf))
    readonly property int cols: Math.max(1, Math.floor((width - 8) / targetTileW))
    cellWidth: Math.max(100, Math.floor((width - 8) / cols))
    cellHeight: cellWidth + host.zPx(44)
    model: host.groupsGridCount
    onContentYChanged: {
        if (!host._restoringScroll && host.liveBound && host.viewMode !== "tracks" && !host.activeGroup && host.groupsLayout !== "list" && contentHeight > 0) {
            host.musicService.saveScrollPosition(host.currentGroupsScrollKey(), contentY)
        }
        if (!host._restoringScroll && host.isIndexedPlaylist && !host.loadingGroupsView && contentHeight > height + 1) {
            host.ensureVisibleGroupsLoaded()
        }
    }
    ScrollBar.vertical: ScrollBar {
        id: gridVBar
        readonly property bool canScroll: size > 0 && size < 0.999
        visible: canScroll
        width: 5
        padding: 0
        policy: ScrollBar.AsNeeded
        contentItem: Rectangle {
            implicitWidth: 4; implicitHeight: 24; radius: 2
            color: gridVBar.pressed ? host.theme.accent : host.theme.muted
            opacity: gridVBar.pressed ? 0.68 : 0.34
        }
        background: Item {}
    }
    delegate: Item {
        id: gCell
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
        width: albumFolderGrid.cellWidth
        height: albumFolderGrid.cellHeight
        opacity: isPlaceholder ? 0.38 : 1.0

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: 12
            color: !gCell.isPlaceholder && (gCardArea.containsMouse || gCell.isGroupNow)
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, gCell.isGroupNow ? 0.20 : 0.13)
                : Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.46)
            border.width: gCell.isGroupNow ? 1.5 : 1
            border.color: !gCell.isPlaceholder && (gCardArea.containsMouse || gCell.isGroupNow)
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.72)
                : Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.10)

            MouseArea {
                id: gCardArea
                anchors.fill: parent
                enabled: !host.preview && !gCell.isPlaceholder
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: host.selectGroupAction(gCell.modelData.key, gCell.modelData)
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 6
                spacing: 5

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 9
                    color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.55)
                    clip: true
                    Design.EdgeRoundedClip {
                        anchors.fill: parent
                        radius: 5
                        Image {
                            id: gCoverImg
                            anchors.fill: parent
                            source: !host.demoPreview && gCell.modelData.coverUrl ? gCell.modelData.coverUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                            mipmap: true
                            cache: true
                            sourceSize: Qt.size(512, 512)
                            visible: status === Image.Ready
                        }
                    }
                    MusicIconGlyph {
                        visible: gCoverImg.status !== Image.Ready
                        anchors.centerIn: parent
                        width: 30; height: 30
                        name: host.viewMode === "folders" ? "folder" : (host.viewMode === "artists" ? "artist" : "grid")
                        ink: host.theme.accent
                        opacity: 0.55
                    }
                    Rectangle {
                        visible: !!gCell.modelData.allLossless
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 4
                        implicitWidth: 24; implicitHeight: 15
                        radius: 4
                        color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.88)
                        border.width: 1
                        border.color: host.theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: "HD"
                            color: host.theme.accent
                            font.pixelSize: 9
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                    }
                    Rectangle {
                        visible: !host.preview && host.viewMode === "folders" && gCardArea.containsMouse && !!(gCell.modelData.folderPath)
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: 4
                        width: 30; height: 30; radius: 15
                        color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.90)
                        border.width: 1
                        border.color: hideFolderCardArea.containsMouse ? "#ef7777" : host.theme.border
                        MusicIconGlyph {
                            anchors.centerIn: parent
                            width: 16; height: 16
                            name: "eyeOff"
                            ink: hideFolderCardArea.containsMouse ? "#ef7777" : host.theme.muted
                        }
                        MouseArea {
                            id: hideFolderCardArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: host.excludeFolderAction(gCell.modelData.folderPath)
                        }
                    }
                    Rectangle {
                        id: cardPlayBadge
                        visible: !host.preview && !gCell.isPlaceholder && (gCardArea.containsMouse || gCell.isGroupNow)
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 5
                        width: 36; height: 36; radius: 18
                        color: host.theme.accent
                        MusicIconGlyph {
                            anchors.centerIn: parent
                            width: 18; height: 18
                            name: gCell.isGroupPlaying ? "pause" : "play"
                            ink: host.theme.black || "#070a10"
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (gCell.isGroupNow) host.togglePlayPause()
                                else host.playGroupCard(gCell.modelData)
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: gCell.isPlaceholder ? "…" : (gCell.modelData.title || "")
                    color: host.theme.text
                    font.pixelSize: host.zFont(13)
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Text {
                    Layout.fillWidth: true
                    text: gCell.isPlaceholder ? "" : ((gCell.modelData.subtitle ? (gCell.modelData.subtitle + " · ") : "") + MusicLogic.formatPlaylistMeta(gCell.modelData.count, gCell.modelData.totalDuration, ""))
                    color: host.theme.muted
                    font.pixelSize: host.zFont(11)
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
