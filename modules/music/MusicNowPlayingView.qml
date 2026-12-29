import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../widgets/MusicPlayer.js" as MusicLogic

// Clean, full-frame Now Playing view:
// Always visible: Large rounded square album art on the left + tall frameless waveform on the right.
// Auto-fading chrome (with idle timeout): Info pills (playlist, format/HD, track number, Up Next)
// placed neatly underneath the cover art, plus track title/artist/times on the right.
Item {
    id: nowPlayingRoot
    required property var host

    function requestWaveformPaint() {
        waveView.requestPaint()
    }

    readonly property bool narrowLayout: width < 460
    readonly property int padH: narrowLayout ? 12 : (host.compactHeight ? 16 : 24)
    readonly property int padV: host.compactHeight ? 8 : 16
    readonly property int coverTargetSize: {
        const infoReserve = host.compactHeight ? 36 : 58
        const availH = Math.max(84, height - padV * 2 - infoReserve)
        const availW = narrowLayout ? Math.max(84, width * 0.34) : Math.max(110, width * 0.36)
        return Math.round(Math.max(84, Math.min(availH, availW, 300)))
    }
    readonly property real chromeTargetOpacity: host.chromeActive ? 1.0 : 0.0

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: nowPlayingRoot.padH
        anchors.rightMargin: nowPlayingRoot.padH
        anchors.topMargin: nowPlayingRoot.padV
        anchors.bottomMargin: nowPlayingRoot.padV
        spacing: nowPlayingRoot.narrowLayout ? 14 : 24

        // LEFT COLUMN: Large square album art (always visible) + info pills & Up Next below (auto-fade)
        ColumnLayout {
            Layout.preferredWidth: nowPlayingRoot.coverTargetSize
            Layout.alignment: Qt.AlignVCenter
            spacing: host.compactHeight ? 6 : 10

            // Large rounded square album artwork with soft elevation shadow
            Item {
                Layout.preferredWidth: nowPlayingRoot.coverTargetSize
                Layout.preferredHeight: nowPlayingRoot.coverTargetSize
                Layout.alignment: Qt.AlignHCenter

                Rectangle {
                    id: coverShadowSource
                    anchors.fill: parent
                    radius: nowPlayingRoot.coverTargetSize >= 170 ? 18 : 12
                    color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.72)
                    border.width: 1
                    border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.16)
                    clip: true

                    Image {
                        id: coverArtImage
                        anchors.fill: parent
                        source: host.currentCoverUrl
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(512, 512)
                        mipmap: true
                        smooth: true
                        asynchronous: true
                        cache: true
                        visible: status === Image.Ready
                    }

                    // Clean glass fallback when no cover art is available
                    Item {
                        anchors.fill: parent
                        visible: coverArtImage.status !== Image.Ready
                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.22) }
                                GradientStop { position: 1.0; color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.85) }
                            }
                        }
                        MusicIconGlyph {
                            anchors.centerIn: parent
                            width: Math.round(parent.width * 0.36)
                            height: width
                            name: "playlist"
                            ink: host.theme.accent
                            opacity: 0.72
                        }
                    }

                    // Subtle hover veil
                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, coverClickArea.containsMouse ? 0.08 : 0.0)
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    MouseArea {
                        id: coverClickArea
                        anchors.fill: parent
                        enabled: !host.preview && !!host.currentTrack
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            host.wakeChrome()
                            host.locateCurrentTrackInLibrary()
                        }
                    }
                }

                // Soft drop shadow around cover art
                MultiEffect {
                    source: coverShadowSource
                    anchors.fill: coverShadowSource
                    shadowEnabled: true
                    shadowColor: Qt.rgba(0, 0, 0, 0.48)
                    shadowBlur: 0.75
                    shadowVerticalOffset: 8
                    shadowHorizontalOffset: 0
                    autoPaddingEnabled: true
                    z: -1
                }
            }

            // Info pills & Up Next directly underneath the cover art (auto-fades on idle)
            ColumnLayout {
                id: underCoverInfo
                Layout.fillWidth: true
                spacing: 5
                opacity: nowPlayingRoot.chromeTargetOpacity
                enabled: host.chromeActive
                Behavior on opacity {
                    NumberAnimation {
                        duration: host.chromeActive ? 180 : 480
                        easing.type: Easing.InOutCubic
                    }
                }

                // Flow of compact pills: Playlist · Format/Quality · Track number · Locate
                Flow {
                    Layout.fillWidth: true
                    spacing: 5

                    // Active playlist pill
                    Rectangle {
                        id: activePlaylistBadge
                        height: 21
                        width: Math.min(nowPlayingRoot.coverTargetSize, plBadgeRow.implicitWidth + 12)
                        radius: 10
                        color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, plBadgeArea.containsMouse ? 0.74 : 0.50)
                        border.width: 1
                        border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                        RowLayout {
                            id: plBadgeRow
                            anchors.centerIn: parent
                            spacing: 4
                            MusicIconGlyph {
                                Layout.preferredWidth: 10; Layout.preferredHeight: 10
                                name: "playlist"
                                ink: host.theme.accent
                            }
                            Text {
                                Layout.maximumWidth: Math.max(48, nowPlayingRoot.coverTargetSize - 30)
                                text: host.activePlaylistName
                                color: host.theme.text
                                font.pixelSize: 10
                                font.bold: true
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                        }
                        MouseArea {
                            id: plBadgeArea
                            anchors.fill: parent
                            enabled: !host.preview && host.chromeActive
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: host.openPlaylistDrawer()
                        }
                    }

                    // Format / Quality HD pill
                    Rectangle {
                        id: nowPlayingFormatPill
                        visible: host.prefs.showFormatBadge && host.currentFormatLabel.length > 0
                        height: 21
                        width: fmtPillRow.implicitWidth + 12
                        radius: 10
                        color: host.currentTrackLossless
                            ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.24)
                            : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.50)
                        border.width: 1
                        border.color: host.currentTrackLossless
                            ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.65)
                            : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                        RowLayout {
                            id: fmtPillRow
                            anchors.centerIn: parent
                            spacing: 4
                            MusicIconGlyph {
                                visible: host.currentTrackLossless
                                Layout.preferredWidth: 10; Layout.preferredHeight: 10
                                name: "hd"
                                ink: host.theme.accent
                            }
                            Text {
                                text: host.currentFormatLabel
                                color: host.currentTrackLossless ? host.theme.accent : host.theme.muted
                                font.pixelSize: 10
                                font.bold: true
                                textFormat: Text.PlainText
                            }
                        }
                    }

                    // Track counter pill (e.g. "3 / 42")
                    Rectangle {
                        id: trackCounterPill
                        visible: !host.preview && (host.totalTracksCount > 0 || host.tracks.length > 0)
                        height: 21
                        width: trackCounterTxt.implicitWidth + 12
                        radius: 10
                        color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.48)
                        border.width: 1
                        border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.40)
                        Text {
                            id: trackCounterTxt
                            anchors.centerIn: parent
                            text: (host.currentIndex >= 0 ? (host.currentIndex + 1) : 0) + " / " + (host.totalTracksCount > 0 ? host.totalTracksCount : host.tracks.length)
                            color: host.theme.muted
                            font.pixelSize: 10
                            font.bold: true
                            textFormat: Text.PlainText
                        }
                    }

                    // Locate current album button
                    MusicPlayerBtn {
                        id: nowPlayingLocateBtn
                        theme: nowPlayingRoot.host.theme
                        preview: nowPlayingRoot.host.preview
                        visible: !host.preview && !!host.currentTrack
                        btnSize: 21
                        glyph: "grid"
                        glyphSize: 11
                        tip: host.tr("music.locateCurrentTip", null, "Afficher cet album dans la bibliothèque")
                        onClicked: host.locateCurrentTrackInLibrary()
                    }
                }

                // Subtle clickable "À suivre" (Next) indicator under the pills
                RowLayout {
                    id: upNextRow
                    visible: !host.compactHeight && host.upNextText.length > 0
                    Layout.fillWidth: true
                    spacing: 5
                    MusicIconGlyph {
                        Layout.preferredWidth: 11; Layout.preferredHeight: 11
                        name: "queue"
                        ink: (host.upNextInfo && host.upNextInfo.source === "queue") ? host.theme.accent : host.theme.muted
                        opacity: (host.upNextInfo && host.upNextInfo.source === "queue") ? 0.95 : 0.72
                    }
                    Text {
                        Layout.fillWidth: true
                        text: host.upNextText
                        color: (host.upNextInfo && host.upNextInfo.source === "queue") ? host.theme.accent : host.theme.muted
                        font.pixelSize: 10
                        font.bold: !!(host.upNextInfo && host.upNextInfo.source === "queue")
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        MouseArea {
                            anchors.fill: parent
                            enabled: !host.preview && host.chromeActive
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                host.backdropMenuOpen = false
                                host.queuePanelOpen = !host.queuePanelOpen
                            }
                        }
                    }
                }
            }
        }

        // RIGHT COLUMN: Title/Artist (auto-fade) + Tall frameless Waveform (always visible) + Times (auto-fade)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignVCenter
            spacing: host.compactHeight ? 4 : 8

            Item { Layout.fillHeight: true; Layout.maximumHeight: 10 }

            // Track title & Artist/Album (auto-fades on idle so only Cover + Waveform remain)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                opacity: nowPlayingRoot.chromeTargetOpacity
                enabled: host.chromeActive
                Behavior on opacity {
                    NumberAnimation {
                        duration: host.chromeActive ? 180 : 480
                        easing.type: Easing.InOutCubic
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: host.currentTitle
                    color: host.theme.text
                    font.pixelSize: nowPlayingRoot.narrowLayout ? 16 : (host.compactHeight ? 18 : 24)
                    font.bold: true
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: artistAlbumTxt.implicitHeight
                    Text {
                        id: artistAlbumTxt
                        anchors.left: parent.left
                        anchors.right: parent.right
                        text: host.currentSubtitle
                        color: artistAlbumClickArea.containsMouse ? host.theme.accent : host.theme.muted
                        font.pixelSize: nowPlayingRoot.narrowLayout ? 12 : (host.compactHeight ? 13 : 15)
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    MouseArea {
                        id: artistAlbumClickArea
                        anchors.fill: parent
                        enabled: !host.preview && host.chromeActive && !!host.currentTrack
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: host.locateCurrentTrackInLibrary()
                    }
                }
            }

            // Wide tall frameless scrubbable waveform (ALWAYS visible at full opacity)
            MusicWaveformView {
                id: waveView
                host: nowPlayingRoot.host
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: host.compactHeight ? 72 : 130
                Layout.maximumHeight: 300
            }

            // Elapsed / Duration row (auto-fades on idle)
            RowLayout {
                Layout.fillWidth: true
                opacity: nowPlayingRoot.chromeTargetOpacity
                Behavior on opacity {
                    NumberAnimation {
                        duration: host.chromeActive ? 180 : 480
                        easing.type: Easing.InOutCubic
                    }
                }
                Text {
                    text: MusicLogic.formatTime(host.positionMs)
                    color: host.theme.muted
                    font.pixelSize: 11
                    textFormat: Text.PlainText
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: MusicLogic.formatTime(host.durationMs)
                    color: host.theme.muted
                    font.pixelSize: 11
                    textFormat: Text.PlainText
                }
            }

            Item { Layout.fillHeight: true; Layout.maximumHeight: 10 }
        }
    }
}
