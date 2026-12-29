import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design" as Design
import "../../widgets/MusicPlayer.js" as MusicLogic

// Virtualized sparse track ListView + touch drag-and-drop reorder overlay.
Item {
    id: trackListRoot
    required property var host

    property alias contentY: innerList.contentY
    readonly property alias contentHeight: innerList.contentHeight
    readonly property alias count: innerList.count
    function positionViewAtIndex(index, mode) {
        innerList.positionViewAtIndex(index, mode)
    }

    visible: host.addingTracksMode || host.viewMode === "tracks"

    Timer {
        id: dragAutoScroll
        interval: 30
        repeat: true
        running: host.trackDragActive && innerList.contentHeight > innerList.height
        onTriggered: {
            const edge = 30
            const maxY = Math.max(0, innerList.contentHeight - innerList.height)
            if (host.dragPointerY < edge && innerList.contentY > 0) {
                innerList.contentY = Math.max(0, innerList.contentY - 6)
            } else if (host.dragPointerY > innerList.height - edge && innerList.contentY < maxY) {
                innerList.contentY = Math.min(maxY, innerList.contentY + 6)
            }
            host.dragTrackTo = MusicLogic.dropIndexForY(innerList.contentY + host.dragPointerY, host.trackRowPitch, host.tracks.length)
        }
    }

    ListView {
        id: innerList
        anchors.fill: parent
        anchors.rightMargin: host.showAzRail ? 20 : 0
        clip: true
        spacing: 3
        interactive: !host.trackDragActive && !host.viewReloadFrozen
        opacity: host.viewReloadFrozen ? 0.38 : 1.0
        Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        boundsBehavior: Flickable.StopAtBounds
        model: host.tracksListCount
        property bool barEngaged: false
        Timer {
            id: trackBarHide
            interval: 450
            repeat: false
            onTriggered: innerList.barEngaged = false
        }
        onContentYChanged: {
            if (!host._restoringScroll && host.liveBound && !host.addingTracksMode && host.viewMode === "tracks" && contentHeight > 0) {
                host.musicService.saveScrollPosition(host.currentTracksScrollKey(), contentY)
            }
            if (contentHeight > height + 1) {
                barEngaged = true
                trackBarHide.restart()
                if (!host._restoringScroll && !host.addingTracksMode && host.isIndexedPlaylist && !host.loadingTracksView) {
                    host.ensureVisibleTracksLoaded()
                }
            }
        }
        ScrollBar.vertical: ScrollBar {
            id: trackVBar
            readonly property bool canScroll: size > 0 && size < 0.999
            readonly property bool reveal: canScroll && (active || hovered || pressed || innerList.barEngaged)
            visible: canScroll
            width: 5
            padding: 0
            policy: ScrollBar.AsNeeded
            minimumSize: 0.14
            contentItem: Rectangle {
                implicitWidth: 4
                implicitHeight: 24
                radius: 2
                color: trackVBar.pressed ? host.theme.accent : host.theme.muted
                opacity: !trackVBar.reveal ? 0 : trackVBar.pressed ? 0.68 : trackVBar.hovered ? 0.48 : 0.30
                Behavior on opacity { NumberAnimation { duration: trackVBar.reveal ? 110 : 240; easing.type: Easing.OutCubic } }
            }
            background: Item {}
        }
        delegate: Rectangle {
            id: row
            required property int index
            readonly property var modelData: {
                void(host.tracksPagesRev)
                return host.resolveTrackAt(index)
            }
            readonly property bool isPlaceholder: !modelData || !modelData.path
            onIsPlaceholderChanged: if (isPlaceholder) host.ensureTrackForIndex(index)
            Component.onCompleted: if (isPlaceholder) host.ensureTrackForIndex(index)
            readonly property int origIdx: modelData.originalIndex !== undefined ? modelData.originalIndex : index
            readonly property bool isCurrent: host.demoPreview ? (index === 0) : (!host.addingTracksMode && origIdx === host.currentIndex)
            readonly property bool isDragSource: host.trackDragActive && host.dragTrackFrom === row.origIdx
            readonly property bool alreadyInPlaylist: host.addingTracksMode && !!(modelData && modelData.path && host.currentTrackPathsSet[modelData.path])
            readonly property bool isFavorite: !host.preview && MusicLogic.isFavoriteTrack(host.favoritesMap, modelData)
            width: Math.max(0, innerList.width - 9)
            height: host.trackRowHeight
            radius: 9
            opacity: (isDragSource || isPlaceholder) ? 0.35 : 1.0
            color: isCurrent
                ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.20)
                : (!isPlaceholder && rowMouse.containsMouse)
                    ? Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.08)
                    : Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.24)
            border.width: isDragSource ? 1.5 : (isCurrent ? 1 : 0)
            border.color: isDragSource ? host.theme.accent : Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.45)

            // Left vertical accent pill on active track
            Rectangle {
                visible: row.isCurrent
                anchors.left: parent.left
                anchors.leftMargin: 3
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: Math.max(14, parent.height - 16)
                radius: 2
                color: host.theme.accent
            }

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                enabled: !host.preview && !row.isPlaceholder
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if (!host.addingTracksMode && row.modelData && row.modelData.path)
                            host.openTrackMenu(row.modelData, row.origIdx)
                        return
                    }
                    if (host.addingTracksMode) {
                        if (row.modelData && row.modelData.path)
                            host.addSingleTrackToPlaylist(host.currentPlaylistId, row.modelData.path)
                    } else if (row.isCurrent) {
                        host.togglePlayPause()
                    } else {
                        host.playIndex(row.origIdx, true)
                    }
                }
                onPressAndHold: {
                    if (!host.addingTracksMode && row.modelData && row.modelData.path)
                        host.openTrackMenu(row.modelData, row.origIdx)
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 7
                spacing: 6

                Rectangle {
                    id: rowThumbBox
                    visible: !host.demoPreview && !!(row.modelData.coverUrl) && rowThumbImg.status === Image.Ready
                    Layout.preferredWidth: host.zPx(34)
                    Layout.preferredHeight: host.zPx(34)
                    radius: 4
                    color: host.theme.surface
                    border.width: row.isCurrent ? 1 : 0
                    border.color: host.theme.accent
                    clip: true
                    Design.EdgeRoundedClip {
                        anchors.fill: parent
                        radius: 4
                        Image {
                            id: rowThumbImg
                            anchors.fill: parent
                            source: !host.demoPreview && row.modelData.coverUrl ? row.modelData.coverUrl : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                            mipmap: true
                            cache: true
                            sourceSize: Qt.size(128, 128)
                        }
                    }
                }

                Item {
                    visible: !rowThumbBox.visible
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 22
                    MusicIconGlyph {
                        visible: row.isCurrent
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: host.isPlaying ? "pause" : "play"
                        ink: host.theme.accent
                    }
                    Text {
                        visible: !row.isCurrent
                        anchors.centerIn: parent
                        text: String(row.origIdx + 1)
                        color: host.theme.muted
                        font.pixelSize: 11
                        textFormat: Text.PlainText
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        Layout.fillWidth: true
                        text: row.modelData.title || row.modelData.fileName || host.tr("music.defaultTrack", null, "Piste")
                        color: row.isCurrent ? host.theme.accent : host.theme.text
                        font.pixelSize: host.zFont(12)
                        font.bold: row.isCurrent
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    Text {
                        visible: !!(row.modelData.artist)
                        Layout.fillWidth: true
                        text: row.modelData.artist || ""
                        color: host.theme.muted
                        font.pixelSize: host.zFont(10)
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                Text {
                    visible: (row.modelData.playCount || 0) > 0
                    text: "×" + row.modelData.playCount
                    color: host.theme.accent
                    font.pixelSize: 10
                    font.bold: true
                    textFormat: Text.PlainText
                }

                Text {
                    visible: host.prefs.showFormatBadge && !!(row.modelData.format)
                    text: row.modelData.format || ""
                    color: row.modelData.lossless ? host.theme.accent : host.theme.muted
                    font.pixelSize: 10
                    font.bold: !!row.modelData.lossless
                    textFormat: Text.PlainText
                }

                Text {
                    visible: (row.modelData.duration || 0) > 0
                    text: MusicLogic.formatTime((row.modelData.duration || 0) * 1000)
                    color: host.theme.muted
                    font.pixelSize: 11
                    textFormat: Text.PlainText
                }

                Rectangle {
                    visible: !host.preview && host.addingTracksMode
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    radius: 12
                    color: row.alreadyInPlaylist
                        ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.22)
                        : "transparent"
                    border.width: 1
                    border.color: row.alreadyInPlaylist ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.6)
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        name: row.alreadyInPlaylist ? "check" : "plus"
                        ink: row.alreadyInPlaylist ? host.theme.accent : host.theme.text
                    }
                }

                Rectangle {
                    visible: !host.preview && !host.addingTracksMode && !!(row.modelData && row.modelData.path)
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: 16
                    color: queueRowArea.containsMouse
                        ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.18)
                        : "transparent"
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 18; height: 18
                        name: "queue"
                        ink: queueRowArea.containsMouse ? host.theme.accent : host.theme.muted
                        opacity: queueRowArea.containsMouse || rowMouse.containsMouse ? 0.92 : 0.48
                    }
                    MouseArea {
                        id: queueRowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {
                            if (!row.modelData || !row.modelData.path) return
                            if (mouse.button === Qt.RightButton)
                                host.enqueueTrackNext(row.modelData)
                            else
                                host.enqueueTrackLast(row.modelData)
                        }
                    }
                }

                Rectangle {
                    visible: !host.preview && !host.addingTracksMode && !!(row.modelData && row.modelData.path)
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: 16
                    color: favRowArea.containsMouse
                        ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.16)
                        : "transparent"
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 18; height: 18
                        name: row.isFavorite ? "heartFilled" : "heart"
                        ink: row.isFavorite ? host.theme.accent : host.theme.muted
                        opacity: row.isFavorite ? 1.0 : (favRowArea.containsMouse || rowMouse.containsMouse ? 0.88 : 0.44)
                    }
                    MouseArea {
                        id: favRowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (row.modelData && row.modelData.path)
                                host.toggleFavoriteTrack(row.modelData.path)
                        }
                    }
                }

                Rectangle {
                    visible: !host.preview && !host.addingTracksMode && !!(row.modelData && row.modelData.path)
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: 16
                    color: quickAddArea.containsMouse
                        ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.20)
                        : "transparent"
                    border.width: quickAddArea.containsMouse ? 1 : 0
                    border.color: host.theme.accent
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 18; height: 18
                        name: "plus"
                        ink: quickAddArea.containsMouse ? host.theme.accent : host.theme.muted
                    }
                    MouseArea {
                        id: quickAddArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (row.modelData && row.modelData.path) {
                                const lbl = row.modelData.title || row.modelData.fileName || host.tr("music.ctxOneTrack", null, "1 piste")
                                host.requestAddTracks([row.modelData.path], lbl)
                            }
                        }
                    }
                }

                Rectangle {
                    visible: !host.preview && !host.addingTracksMode && !!(row.modelData && row.modelData.path)
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: 16
                    color: moreRowArea.containsMouse
                        ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.18)
                        : "transparent"
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 19; height: 19
                        name: "more"
                        ink: moreRowArea.containsMouse ? host.theme.accent : host.theme.muted
                        opacity: moreRowArea.containsMouse || rowMouse.containsMouse ? 0.95 : 0.50
                    }
                    MouseArea {
                        id: moreRowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: host.openTrackMenu(row.modelData, row.origIdx)
                    }
                }

                Item {
                    id: dragHandle
                    visible: host.canReorderTracks
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 32
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 18; height: 18
                        name: "grip"
                        ink: dragHandleArea.pressed || dragHandleArea.containsMouse ? host.theme.accent : host.theme.muted
                        opacity: dragHandleArea.pressed || dragHandleArea.containsMouse ? 0.95 : 0.52
                    }
                    MouseArea {
                        id: dragHandleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        onPressed: mouse => {
                            const pt = mapToItem(trackListRoot, mouse.x, mouse.y)
                            host.dragTrackFrom = row.origIdx
                            host.dragTrackTo = row.origIdx
                            host.dragPointerY = pt.y
                            host.dragTrackTitle = row.modelData.title || row.modelData.fileName || "Piste"
                        }
                        onPositionChanged: mouse => {
                            if (!host.trackDragActive) return
                            const pt = mapToItem(trackListRoot, mouse.x, mouse.y)
                            host.dragPointerY = Math.max(0, Math.min(trackListRoot.height, pt.y))
                            host.dragTrackTo = MusicLogic.dropIndexForY(innerList.contentY + host.dragPointerY, host.trackRowPitch, host.tracks.length)
                        }
                        onReleased: {
                            const from = host.dragTrackFrom
                            const to = host.dragTrackTo
                            host.dragTrackFrom = -1
                            host.dragTrackTo = -1
                            host.dragTrackTitle = ""
                            if (from >= 0 && to >= 0 && from !== to)
                                host.commitTrackReorder(from, to)
                        }
                        onCanceled: {
                            host.dragTrackFrom = -1
                            host.dragTrackTo = -1
                            host.dragTrackTitle = ""
                        }
                    }
                }

                Item {
                    visible: !host.preview && !host.addingTracksMode && host.currentPlaylistEditable
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 32
                    MusicIconGlyph {
                        anchors.centerIn: parent; width: 18; height: 18; name: "close"
                        ink: removeTrackArea.containsMouse ? "#ef7777" : host.theme.muted
                        opacity: removeTrackArea.containsMouse ? 1 : 0.70
                    }
                    MouseArea {
                        id: removeTrackArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: host.removeTrackFromCurrent(row.origIdx)
                    }
                }
            }
        }
    }

    Rectangle {
        id: dropIndicator
        visible: host.trackDragActive && host.dragTrackTo >= 0 && host.dragTrackTo !== host.dragTrackFrom
        x: 2
        width: Math.max(0, innerList.width - 13)
        height: 2
        radius: 1
        z: 8
        color: host.theme.accent
        readonly property real targetY: {
            const idx = host.dragTrackTo
            const offset = host.dragTrackTo > host.dragTrackFrom ? (host.trackRowHeight + 1) : -1
            return idx * host.trackRowPitch + offset - innerList.contentY
        }
        y: Math.max(0, Math.min(trackListRoot.height - 2, targetY))
        Rectangle { width: 6; height: 6; radius: 3; anchors.verticalCenter: parent.verticalCenter; x: -2; color: host.theme.accent }
    }

    Rectangle {
        id: dragGhost
        visible: host.trackDragActive
        x: 2
        width: Math.max(0, innerList.width - 13)
        height: 34
        y: Math.max(0, Math.min(trackListRoot.height - height, host.dragPointerY - height / 2))
        z: 9
        radius: 5
        color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.94)
        border.width: 1.5
        border.color: host.theme.accent
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8; anchors.rightMargin: 8
            spacing: 6
            MusicIconGlyph { width: 14; height: 14; name: "grip"; ink: host.theme.accent }
            Text {
                Layout.fillWidth: true
                text: host.dragTrackTitle
                color: host.theme.accent
                font.pixelSize: 12
                font.bold: true
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }
    }
}
