import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../widgets/MusicPlayer.js" as MusicLogic

// Clean, full-frame Now Playing view:
// Large rounded square album art on the left, track metadata + wide scrubbable waveform on the right.
Item {
    id: nowPlayingRoot
    required property var host

    function requestWaveformPaint() {
        waveView.requestPaint()
    }

    readonly property bool narrowLayout: width < 460
    readonly property int padH: narrowLayout ? 12 : (host.compactHeight ? 16 : 24)
    readonly property int padV: host.compactHeight ? 10 : 18
    readonly property int coverTargetSize: {
        const availH = Math.max(88, height - padV * 2)
        const availW = narrowLayout ? Math.max(88, width * 0.34) : Math.max(110, width * 0.38)
        return Math.round(Math.max(88, Math.min(availH, availW, 320)))
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: nowPlayingRoot.padH
        anchors.rightMargin: nowPlayingRoot.padH
        anchors.topMargin: nowPlayingRoot.padV
        anchors.bottomMargin: nowPlayingRoot.padV
        spacing: nowPlayingRoot.narrowLayout ? 14 : 24

        // LEFT: Large rounded square album artwork with soft elevation shadow
        Item {
            Layout.preferredWidth: nowPlayingRoot.coverTargetSize
            Layout.preferredHeight: nowPlayingRoot.coverTargetSize
            Layout.alignment: Qt.AlignVCenter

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
                    onClicked: host.locateCurrentTrackInLibrary()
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

        // RIGHT: Track metadata + wide tall frameless waveform + times + Up Next
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignVCenter
            spacing: host.compactHeight ? 4 : 8

            Item { Layout.fillHeight: true; Layout.maximumHeight: 8 }

            // Subtle top row: active playlist pill + format/HD pill + locate button
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    id: activePlaylistBadge
                    Layout.maximumWidth: 200
                    implicitHeight: 22
                    implicitWidth: Math.min(200, plBadgeRow.implicitWidth + 14)
                    radius: 11
                    color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, plBadgeArea.containsMouse ? 0.72 : 0.48)
                    border.width: 1
                    border.color: Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.45)
                    RowLayout {
                        id: plBadgeRow
                        anchors.centerIn: parent
                        spacing: 5
                        MusicIconGlyph {
                            width: 11; height: 11
                            name: "playlist"
                            ink: host.theme.accent
                        }
                        Text {
                            Layout.maximumWidth: 165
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
                        enabled: !host.preview
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: host.openPlaylistDrawer()
                    }
                }

                // Inline format/HD badge
                Rectangle {
                    id: nowPlayingFormatPill
                    visible: host.prefs.showFormatBadge && host.currentFormatLabel.length > 0
                    implicitHeight: 22
                    implicitWidth: fmtPillRow.implicitWidth + 12
                    radius: 11
                    color: host.currentTrackLossless
                        ? Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.22)
                        : Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.48)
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
                            width: 11; height: 11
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

                Item { Layout.fillWidth: true }

                // Subtle locate current album/artist button
                MusicPlayerBtn {
                    id: nowPlayingLocateBtn
                    theme: nowPlayingRoot.host.theme
                    preview: nowPlayingRoot.host.preview
                    visible: !host.preview && !!host.currentTrack
                    btnSize: 24
                    glyph: "grid"
                    tip: host.tr("music.locateCurrentTip", null, "Afficher cet album dans la bibliothèque")
                    onClicked: host.locateCurrentTrackInLibrary()
                }
            }

            // Track title (clean, bold, generous typography)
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

            // Artist & Album subtitle (clickable to open album in library)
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
                    enabled: !host.preview && !!host.currentTrack
                    hoverEnabled: true
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: host.locateCurrentTrackInLibrary()
                }
            }

            // Wide tall frameless scrubbable waveform
            MusicWaveformView {
                id: waveView
                host: nowPlayingRoot.host
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: host.compactHeight ? 68 : 120
                Layout.maximumHeight: 280
            }

            // Time & track counter row
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: MusicLogic.formatTime(host.positionMs)
                    color: host.theme.muted
                    font.pixelSize: 11
                    textFormat: Text.PlainText
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: !host.preview && (host.totalTracksCount > 0 || host.tracks.length > 0)
                    text: (host.currentIndex >= 0 ? (host.currentIndex + 1) : 0) + " / " + (host.totalTracksCount > 0 ? host.totalTracksCount : host.tracks.length)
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

            // Subtle clickable "À suivre" indicator
            RowLayout {
                id: upNextRow
                visible: !host.compactHeight && host.upNextText.length > 0
                Layout.fillWidth: true
                spacing: 6
                MusicIconGlyph {
                    width: 12; height: 12
                    name: "queue"
                    ink: (host.upNextInfo && host.upNextInfo.source === "queue") ? host.theme.accent : host.theme.muted
                    opacity: (host.upNextInfo && host.upNextInfo.source === "queue") ? 0.95 : 0.72
                }
                Text {
                    Layout.fillWidth: true
                    text: host.upNextText
                    color: (host.upNextInfo && host.upNextInfo.source === "queue") ? host.theme.accent : host.theme.muted
                    font.pixelSize: 11
                    font.bold: !!(host.upNextInfo && host.upNextInfo.source === "queue")
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    MouseArea {
                        anchors.fill: parent
                        enabled: !host.preview
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            host.backdropMenuOpen = false
                            host.queuePanelOpen = !host.queuePanelOpen
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true; Layout.maximumHeight: 8 }
        }
    }
}
