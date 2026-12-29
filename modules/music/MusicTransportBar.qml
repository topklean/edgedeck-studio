import QtQuick
import QtQuick.Layouts

// Unified modern media transport + inline volume bar.
Rectangle {
    id: transportBar
    required property var host
    readonly property real controlsImplicitWidth: transportControlsRow.implicitWidth

    radius: height / 2
    clip: true
    color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.58)
    border.width: 1
    border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.55)

    RowLayout {
        id: transportControlsRow
        anchors.centerIn: parent
        spacing: host.compactHeight ? 5 : 7

        // Shuffle (ghost)
        MusicMediaCtrlBtn {
            theme: host.theme
            isPlaying: host.isPlaying
            variant: "ghost"
            btnSize: host.compactHeight ? 34 : 38
            activeState: host.shuffle
            enabled: !host.preview
            Accessible.name: host.tr("music.shuffleAccessible", null, "Lecture aléatoire")
            onClicked: host.toggleShuffle()
            contentItem: Item {
                MusicIconGlyph {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    name: "shuffle"
                    ink: host.shuffle ? host.theme.accent : host.theme.muted
                }
            }
        }

        // Previous (subtle circular)
        MusicMediaCtrlBtn {
            theme: host.theme
            isPlaying: host.isPlaying
            variant: "subtle"
            btnSize: host.compactHeight ? 34 : 38
            enabled: !host.preview && (host.totalTracksCount > 0 || host.tracks.length > 0 || !!host.currentTrack)
            Accessible.name: host.tr("music.prevAccessible", null, "Piste précédente")
            onClicked: host.playPrevious()
            contentItem: Item {
                MusicIconGlyph {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    name: "prev"
                    ink: host.theme.text
                }
            }
        }

        // Play / Pause (primary circular accent)
        MusicMediaCtrlBtn {
            theme: host.theme
            isPlaying: host.isPlaying
            variant: "primary"
            btnSize: host.compactHeight ? 38 : 46
            enabled: !host.preview && (host.totalTracksCount > 0 || host.tracks.length > 0 || !!host.currentTrack)
            Accessible.name: host.isPlaying
                ? host.tr("music.pauseAccessible", null, "Pause")
                : host.tr("music.playAccessible", null, "Lecture")
            onClicked: host.togglePlayPause()
            contentItem: Item {
                MusicIconGlyph {
                    anchors.centerIn: parent
                    width: host.compactHeight ? 19 : 22
                    height: width
                    name: host.isPlaying ? "pause" : "play"
                    ink: host.theme.black || "#070a10"
                }
            }
        }

        // Next (subtle circular)
        MusicMediaCtrlBtn {
            theme: host.theme
            isPlaying: host.isPlaying
            variant: "subtle"
            btnSize: host.compactHeight ? 34 : 38
            enabled: !host.preview && (host.totalTracksCount > 0 || host.tracks.length > 0 || !!host.currentTrack)
            Accessible.name: host.tr("music.nextAccessible", null, "Piste suivante")
            onClicked: host.playNext(false)
            contentItem: Item {
                MusicIconGlyph {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    name: "next"
                    ink: host.theme.text
                }
            }
        }

        // Repeat (ghost)
        MusicMediaCtrlBtn {
            theme: host.theme
            isPlaying: host.isPlaying
            variant: "ghost"
            btnSize: host.compactHeight ? 34 : 38
            activeState: host.repeatMode !== "none"
            enabled: !host.preview
            Accessible.name: host.tr("music.repeatAccessible", null, "Répétition")
            onClicked: host.cycleRepeatMode()
            contentItem: Item {
                MusicIconGlyph {
                    anchors.centerIn: parent
                    width: 18; height: 18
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

        // Subtle divider between transport and volume
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 20
            color: host.theme.border
            opacity: 0.45
        }

        // Mute toggle
        MusicMediaCtrlBtn {
            theme: host.theme
            isPlaying: host.isPlaying
            variant: "ghost"
            btnSize: host.compactHeight ? 32 : 36
            activeState: host.muted
            enabled: !host.preview
            Accessible.name: host.muted
                ? host.tr("music.unmuteAccessible", null, "Réactiver le son")
                : host.tr("music.muteAccessible", null, "Couper le son")
            onClicked: host.toggleMute()
            contentItem: Item {
                MusicIconGlyph {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    name: "volume"
                    level: host.muted ? 0 : host.volumeLevel
                    ink: host.muted ? "#ef7777" : host.theme.text
                }
            }
        }

        // Modern inline Volume slider
        Item {
            id: volSlider
            Layout.preferredWidth: host.compactHeight ? 62 : 82
            Layout.preferredHeight: 28
            readonly property real visualVol: host.muted ? 0 : host.volumeLevel
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                height: 5
                radius: 3
                color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.55)
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: parent.width * volSlider.visualVol
                    radius: 3
                    color: host.muted ? host.theme.muted : host.theme.accent
                }
            }
            Rectangle {
                width: volMouse.containsMouse || volMouse.pressed ? 13 : 10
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
    }
}
