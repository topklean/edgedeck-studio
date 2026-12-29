import QtQuick
import QtQuick.Layouts

// Full-width floating glassmorphic transport dock bar:
// Left: Favorite + compact mini-track return pill (when Library is open)
// Center: Shuffle, Prev, Play/Pause, Next, Repeat
// Right: Volume, Play Queue, Quick Backdrop menu, Library toggle
Rectangle {
    id: transportBar
    required property var host
    readonly property real controlsImplicitWidth: transportControlsRow.implicitWidth
    readonly property bool compactBar: parent ? parent.width < 560 : width < 560
    readonly property bool ultraCompact: parent ? parent.width < 420 : width < 420

    implicitWidth: barContentRow.implicitWidth + (ultraCompact ? 16 : 26)
    radius: Math.min(height / 2, 24)
    clip: true
    color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.74)
    border.width: 1
    border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.14)

    RowLayout {
        id: barContentRow
        anchors.centerIn: parent
        spacing: transportBar.ultraCompact ? 4 : 7

        // DRAG GRIP ("sabot de déplacement") — first control, drag to reposition dock, double-click to recenter
        Item {
            id: dockDragGrip
            visible: !host.preview
            Layout.preferredWidth: 18
            Layout.preferredHeight: 30
            opacity: dockDragArea.containsMouse || dockDragArea.pressed ? 0.95 : 0.45
            Behavior on opacity { NumberAnimation { duration: 120 } }

            Grid {
                anchors.centerIn: parent
                columns: 2
                rowSpacing: 3
                columnSpacing: 3
                Repeater {
                    model: 6
                    Rectangle {
                        width: 2.5; height: 2.5; radius: 1.5
                        color: dockDragArea.pressed ? host.theme.accent : host.theme.text
                    }
                }
            }

            MouseArea {
                id: dockDragArea
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real grabOffsetX: 0
                property real grabOffsetY: 0
                onPressed: mouse => {
                    host.wakeChrome()
                    if (!transportBar.parent) return
                    const curX = transportBar.x
                    const curY = transportBar.y
                    const pt = mapToItem(transportBar.parent, mouse.x, mouse.y)
                    grabOffsetX = pt.x - curX
                    grabOffsetY = pt.y - curY
                    host.updateDockDrag(curX, curY, transportBar.width, transportBar.height)
                    host.dockDragging = true
                }
                onPositionChanged: mouse => {
                    if (!pressed || !transportBar.parent) return
                    const pt = mapToItem(transportBar.parent, mouse.x, mouse.y)
                    host.updateDockDrag(pt.x - grabOffsetX, pt.y - grabOffsetY, transportBar.width, transportBar.height)
                }
                onReleased: {
                    if (!host.dockDragging) return
                    host.dockDragging = false
                    host.commitDockPosition()
                }
                onCanceled: {
                    host.dockDragging = false
                }
                onDoubleClicked: {
                    host.dockDragging = false
                    host.resetDockPosition()
                }
            }
        }

        // LEFT: Favorite heart + mini now-playing return pill when Library is open
        RowLayout {
            spacing: 5

            MusicMediaCtrlBtn {
                id: nowPlayingFavBtn
                theme: host.theme
                isPlaying: host.isPlaying
                variant: "ghost"
                btnSize: host.compactHeight ? 28 : 34
                activeState: host.isCurrentFavorite
                enabled: !host.preview && !!host.currentTrack
                Accessible.name: host.isCurrentFavorite
                    ? host.tr("music.removeFavorite", null, "Retirer des Favoris")
                    : host.tr("music.addFavorite", null, "Ajouter aux Favoris")
                onClicked: if (host.currentTrack && host.currentTrack.path) host.toggleFavoriteTrack(host.currentTrack.path)
                contentItem: Item {
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: host.isCurrentFavorite ? "heartFilled" : "heart"
                        ink: host.isCurrentFavorite ? "#ff5b7f" : host.theme.muted
                    }
                }
            }

            // Compact mini now-playing pill visible when browsing Library to return to Now Playing
            Rectangle {
                id: miniNowPlayingPill
                visible: host.libraryOpen && !transportBar.compactBar && !!host.currentTrack
                Layout.maximumWidth: 175
                implicitHeight: 30
                implicitWidth: Math.min(175, miniRow.implicitWidth + 12)
                radius: 15
                color: miniArea.containsMouse
                    ? Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.12)
                    : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.45)
                border.width: 1
                border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.40)
                RowLayout {
                    id: miniRow
                    anchors.fill: parent
                    anchors.leftMargin: 4
                    anchors.rightMargin: 8
                    spacing: 6
                    Rectangle {
                        width: 22; height: 22; radius: 5
                        color: host.theme.panel
                        clip: true
                        Image {
                            anchors.fill: parent
                            source: host.currentCoverUrl
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(64, 64)
                            visible: status === Image.Ready
                        }
                        MusicIconGlyph {
                            anchors.centerIn: parent
                            width: 11; height: 11
                            name: "playlist"
                            ink: host.theme.accent
                            visible: !host.currentCoverUrl
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: host.currentTitle
                        color: host.theme.text
                        font.pixelSize: 11
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }
                MouseArea {
                    id: miniArea
                    anchors.fill: parent
                    enabled: !host.preview
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: host.libraryOpen = false
                }
            }

            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 18
                color: host.theme.border
                opacity: 0.35
            }
        }

        // CENTER: Core transport controls
        RowLayout {
            id: transportControlsRow
            Layout.alignment: Qt.AlignVCenter
            spacing: host.compactHeight ? 4 : 6

            MusicMediaCtrlBtn {
                visible: !transportBar.ultraCompact
                theme: host.theme
                isPlaying: host.isPlaying
                variant: "ghost"
                btnSize: host.compactHeight ? 28 : 34
                activeState: host.shuffle
                enabled: !host.preview
                Accessible.name: host.tr("music.shuffleAccessible", null, "Lecture aléatoire")
                onClicked: host.toggleShuffle()
                contentItem: Item {
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: "shuffle"
                        ink: host.shuffle ? host.theme.accent : host.theme.muted
                    }
                }
            }

            MusicMediaCtrlBtn {
                theme: host.theme
                isPlaying: host.isPlaying
                variant: "subtle"
                btnSize: host.compactHeight ? 28 : 34
                enabled: !host.preview && (host.totalTracksCount > 0 || host.tracks.length > 0 || !!host.currentTrack)
                Accessible.name: host.tr("music.prevAccessible", null, "Piste précédente")
                onClicked: host.playPrevious()
                contentItem: Item {
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: "prev"
                        ink: host.theme.text
                    }
                }
            }

            MusicMediaCtrlBtn {
                theme: host.theme
                isPlaying: host.isPlaying
                variant: "primary"
                btnSize: host.compactHeight ? 34 : 40
                enabled: !host.preview && (host.totalTracksCount > 0 || host.tracks.length > 0 || !!host.currentTrack)
                Accessible.name: host.isPlaying
                    ? host.tr("music.pauseAccessible", null, "Pause")
                    : host.tr("music.playAccessible", null, "Lecture")
                onClicked: host.togglePlayPause()
                contentItem: Item {
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: host.compactHeight ? 17 : 19
                        height: width
                        name: host.isPlaying ? "pause" : "play"
                        ink: host.theme.black || "#070a10"
                    }
                }
            }

            MusicMediaCtrlBtn {
                theme: host.theme
                isPlaying: host.isPlaying
                variant: "subtle"
                btnSize: host.compactHeight ? 28 : 34
                enabled: !host.preview && (host.totalTracksCount > 0 || host.tracks.length > 0 || !!host.currentTrack)
                Accessible.name: host.tr("music.nextAccessible", null, "Piste suivante")
                onClicked: host.playNext(false)
                contentItem: Item {
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: "next"
                        ink: host.theme.text
                    }
                }
            }

            MusicMediaCtrlBtn {
                visible: !transportBar.ultraCompact
                theme: host.theme
                isPlaying: host.isPlaying
                variant: "ghost"
                btnSize: host.compactHeight ? 28 : 34
                activeState: host.repeatMode !== "none"
                enabled: !host.preview
                Accessible.name: host.tr("music.repeatAccessible", null, "Répétition")
                onClicked: host.cycleRepeatMode()
                contentItem: Item {
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: "repeat"
                        ink: host.repeatMode !== "none" ? host.theme.accent : host.theme.muted
                    }
                    Text {
                        visible: host.repeatMode === "one"
                        anchors.centerIn: parent
                        text: "1"
                        color: host.theme.accent
                        font.pixelSize: 9
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                }
            }
        }

        // RIGHT: Volume + Queue + Quick Backdrop + Library toggle
        RowLayout {
            spacing: transportBar.compactBar ? 4 : 6

            Rectangle {
                Layout.preferredWidth: 1
                Layout.preferredHeight: 18
                color: host.theme.border
                opacity: 0.35
            }

            // Mute toggle
            MusicMediaCtrlBtn {
                visible: !transportBar.ultraCompact
                theme: host.theme
                isPlaying: host.isPlaying
                variant: "ghost"
                btnSize: host.compactHeight ? 28 : 32
                activeState: host.muted
                enabled: !host.preview
                Accessible.name: host.muted
                    ? host.tr("music.unmuteAccessible", null, "Réactiver le son")
                    : host.tr("music.muteAccessible", null, "Couper le son")
                onClicked: host.toggleMute()
                contentItem: Item {
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: "volume"
                        level: host.muted ? 0 : host.volumeLevel
                        ink: host.muted ? "#ef7777" : host.theme.text
                    }
                }
            }

            // Inline Volume slider
            Item {
                id: volSlider
                visible: !transportBar.compactBar
                Layout.preferredWidth: host.compactHeight ? 54 : 70
                Layout.preferredHeight: 28
                readonly property real visualVol: host.muted ? 0 : host.volumeLevel
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 4
                    radius: 2
                    color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.55)
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: parent.width * volSlider.visualVol
                        radius: 2
                        color: host.muted ? host.theme.muted : host.theme.accent
                    }
                }
                Rectangle {
                    width: volMouse.containsMouse || volMouse.pressed ? 12 : 9
                    height: width
                    radius: width / 2
                    y: (parent.height - height) / 2
                    x: Math.max(0, Math.min(parent.width - width, volSlider.visualVol * parent.width - width / 2))
                    color: host.theme.text
                    border.width: 1.5
                    border.color: host.muted ? host.theme.muted : host.theme.accent
                    Behavior on width { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    id: volMouse
                    anchors.fill: parent
                    enabled: !host.preview
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    function apply(mx) { host.setVolume(mx / Math.max(1, width)) }
                    onPressed: mouse => apply(mouse.x)
                    onPositionChanged: mouse => { if (pressed) apply(mouse.x) }
                }
            }

            // Play Queue toggle with counter badge
            Rectangle {
                id: queueToggleBtn
                visible: !host.preview
                Layout.preferredHeight: 28
                implicitWidth: queueToggleRow.implicitWidth + 12
                radius: 14
                color: host.queuePanelOpen
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.24)
                    : (queueBtnArea.containsMouse ? Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.10) : "transparent")
                border.width: 1
                border.color: host.queuePanelOpen ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.40)
                RowLayout {
                    id: queueToggleRow
                    anchors.centerIn: parent
                    spacing: 4
                    MusicIconGlyph {
                        Layout.preferredWidth: 14; Layout.preferredHeight: 14
                        name: "queue"
                        ink: (host.queuePanelOpen || host.playQueue.length > 0) ? host.theme.accent : host.theme.muted
                    }
                    Text {
                        visible: host.playQueue.length > 0
                        text: String(host.playQueue.length)
                        color: host.theme.accent
                        font.pixelSize: 10
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                }
                MouseArea {
                    id: queueBtnArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        host.backdropMenuOpen = false
                        host.targetPickerOpen = false
                        host.genrePickerOpen = false
                        host.queuePanelOpen = !host.queuePanelOpen
                    }
                }
            }

            // Discrete Quick Backdrop button
            MusicMediaCtrlBtn {
                id: backdropQuickBtn
                visible: !host.preview
                theme: host.theme
                isPlaying: host.isPlaying
                variant: "ghost"
                btnSize: host.compactHeight ? 28 : 30
                activeState: host.backdropMenuOpen
                Accessible.name: host.tr("music.backdropQuickTip", null, "Changer le fond d’écran")
                onClicked: {
                    host.queuePanelOpen = false
                    host.targetPickerOpen = false
                    host.genrePickerOpen = false
                    host.backdropMenuOpen = !host.backdropMenuOpen
                }
                contentItem: Item {
                    MusicIconGlyph {
                        anchors.centerIn: parent
                        width: 15; height: 15
                        name: "backdrop"
                        ink: host.backdropMenuOpen ? host.theme.accent : host.theme.muted
                    }
                }
            }

            // Library <-> Now Playing toggle pill
            Rectangle {
                id: libraryToggleBtn
                Layout.preferredHeight: 30
                implicitWidth: libToggleRow.implicitWidth + (transportBar.compactBar ? 14 : 16)
                radius: 15
                color: host.libraryOpen
                    ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.28)
                    : (libBtnArea.containsMouse
                        ? Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.14)
                        : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.55))
                border.width: 1
                border.color: host.libraryOpen ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.50)
                RowLayout {
                    id: libToggleRow
                    anchors.centerIn: parent
                    spacing: 5
                    MusicIconGlyph {
                        Layout.preferredWidth: 14; Layout.preferredHeight: 14
                        name: host.libraryOpen ? "back" : "library"
                        ink: host.libraryOpen ? host.theme.accent : host.theme.text
                    }
                    Text {
                        visible: !transportBar.compactBar
                        text: host.libraryOpen
                            ? host.tr("music.nowPlayingBtn", null, "Lecture")
                            : host.tr("music.libraryBtn", null, "Bibliothèque")
                        color: host.libraryOpen ? host.theme.accent : host.theme.text
                        font.pixelSize: 11
                        font.bold: true
                        textFormat: Text.PlainText
                    }
                }
                MouseArea {
                    id: libBtnArea
                    anchors.fill: parent
                    enabled: !host.preview
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        host.backdropMenuOpen = false
                        host.libraryOpen = !host.libraryOpen
                    }
                }
            }
        }
    }
}
