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
    readonly property int padH: narrowLayout ? 12 : (host.compactHeight ? 16 : 22)
    readonly property int padV: host.compactHeight ? 8 : 16
    readonly property int colGap: narrowLayout ? 14 : 24
    readonly property int coverTargetSize: {
        const availH = Math.max(96, height - padV * 2)
        const availW = narrowLayout ? Math.max(96, width * 0.42) : Math.max(130, width * 0.46)
        return Math.round(Math.max(96, Math.min(availH, availW, 480)))
    }
    readonly property real chromeTargetOpacity: host.chromeActive ? 1.0 : 0.0

    // Periodic 30-second smooth 3D Y-axis cover art flip animation
    property real coverFlipAngle: 0.0
    property real coverFlipScale: 1.0
    readonly property real normalizedFlipAngle: ((coverFlipAngle % 360) + 360) % 360
    readonly property bool showingBackFace: normalizedFlipAngle >= 90 && normalizedFlipAngle < 270

    SequentialAnimation {
        id: coverFlipAnim
        ParallelAnimation {
            NumberAnimation {
                target: nowPlayingRoot
                property: "coverFlipAngle"
                from: nowPlayingRoot.normalizedFlipAngle
                to: nowPlayingRoot.normalizedFlipAngle + 180
                duration: 980
                easing.type: Easing.InOutCubic
            }
            SequentialAnimation {
                NumberAnimation {
                    target: nowPlayingRoot
                    property: "coverFlipScale"
                    to: 0.91
                    duration: 490
                    easing.type: Easing.InQuad
                }
                NumberAnimation {
                    target: nowPlayingRoot
                    property: "coverFlipScale"
                    to: 1.0
                    duration: 490
                    easing.type: Easing.OutQuad
                }
            }
        }
        ScriptAction {
            script: nowPlayingRoot.coverFlipAngle = nowPlayingRoot.normalizedFlipAngle
        }
    }

    Timer {
        id: coverFlipTimer
        interval: 30000
        repeat: true
        running: !host.preview && host.activePage && !host.libraryOpen && host.prefs.coverFlip3d
        onTriggered: if (!coverFlipAnim.running) coverFlipAnim.start()
        onRunningChanged: {
            if (!host.prefs.coverFlip3d) {
                coverFlipAnim.stop()
                nowPlayingRoot.coverFlipAngle = 0
                nowPlayingRoot.coverFlipScale = 1.0
            }
        }
    }

    // FULL-HEIGHT FRAMELESS WAVEFORM LAYER (z: 1 — underneath cover, text and dock, above backdrop only)
    Item {
        id: waveformZone
        anchors.left: coverFlipStage.right
        anchors.leftMargin: nowPlayingRoot.colGap
        anchors.right: parent.right
        anchors.rightMargin: nowPlayingRoot.padH
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        z: 1

        MusicWaveformView {
            id: waveView
            host: nowPlayingRoot.host
            anchors.fill: parent
            anchors.topMargin: host.compactHeight ? 6 : 14
            anchors.bottomMargin: host.compactHeight ? 6 : 14
            opacity: host.lyricsMode === "off" ? 1.0 : (host.lyricsMode === "panel" ? 0.16 : 0.08)
            Behavior on opacity { NumberAnimation { duration: 220 } }
        }
    }

    // LAZY LYRICS / KARAOKE VIEW (panel mode = right of cover, karaoke mode = full-frame)
    Loader {
        id: lyricsLoader
        objectName: "musicLyricsLoader"
        active: host.lyricsMode !== "off"
        visible: active
        z: host.lyricsMode === "karaoke" ? 8 : 5
        anchors.left: host.lyricsMode === "karaoke" ? parent.left : coverFlipStage.right
        anchors.leftMargin: host.lyricsMode === "karaoke" ? 0 : nowPlayingRoot.colGap
        anchors.right: parent.right
        anchors.rightMargin: host.lyricsMode === "karaoke" ? 0 : nowPlayingRoot.padH
        anchors.top: parent.top
        anchors.topMargin: host.lyricsMode === "karaoke" ? 0 : nowPlayingRoot.padV
        anchors.bottom: parent.bottom
        anchors.bottomMargin: host.lyricsMode === "karaoke" ? 0 : nowPlayingRoot.padV
        sourceComponent: Component {
            MusicLyricsView {
                host: nowPlayingRoot.host
            }
        }
    }

    // LEFT: Perfectly vertically centered large rounded square album artwork + 30s 3D flip (z: 4)
    Item {
        id: coverFlipStage
        visible: host.lyricsMode !== "karaoke"
        anchors.left: parent.left
        anchors.leftMargin: nowPlayingRoot.padH
        anchors.verticalCenter: parent.verticalCenter
        width: nowPlayingRoot.coverTargetSize
        height: nowPlayingRoot.coverTargetSize
        z: 4
        scale: nowPlayingRoot.coverFlipScale
        transform: Rotation {
            origin.x: coverFlipStage.width / 2
            origin.y: coverFlipStage.height / 2
            axis { x: 0; y: 1; z: 0 }
            angle: nowPlayingRoot.coverFlipAngle
        }

        // Soft drop shadow rendered from a dedicated solid backing plate (never re-rasterizes the HD cover image)
        Rectangle {
            id: coverShadowPlate
            anchors.fill: parent
            radius: coverShadowSource.radius
            color: "#000000"
            visible: false
        }
        MultiEffect {
            source: coverShadowPlate
            anchors.fill: coverShadowPlate
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.48)
            shadowBlur: 0.75
            shadowVerticalOffset: 8
            shadowHorizontalOffset: 0
            autoPaddingEnabled: true
            z: -1
        }

        Rectangle {
            id: coverShadowSource
            anchors.fill: parent
            radius: nowPlayingRoot.coverTargetSize >= 170 ? 20 : 12
            color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.72)
            border.width: 1
            border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.16)
            clip: true

            // Un-mirror content when showing the back face (90..270 deg) so cover/icon stays upright
            Item {
                anchors.fill: parent
                transform: Scale {
                    origin.x: coverShadowSource.width / 2
                    xScale: nowPlayingRoot.showingBackFace ? -1 : 1
                }

                Image {
                    id: coverArtImage
                    anchors.fill: parent
                    source: host.currentFullCoverUrl || host.currentCoverUrl
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(768, 768)
                    mipmap: true
                    smooth: true
                    asynchronous: true
                    cache: true
                    visible: status === Image.Ready && !(nowPlayingRoot.showingBackFace && backCoverArtImage.status === Image.Ready)
                }

                // Optional real back/rear album cover (back.jpg / rear.jpg / verso.jpg) shown on the 3D flip back face
                Image {
                    id: backCoverArtImage
                    anchors.fill: parent
                    source: host.currentBackCoverUrl || ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(768, 768)
                    mipmap: true
                    smooth: true
                    asynchronous: true
                    cache: true
                    visible: nowPlayingRoot.showingBackFace && status === Image.Ready
                }

                // Clean glass fallback with musical note icon when no cover art is available
                Item {
                    anchors.fill: parent
                    visible: coverArtImage.status !== Image.Ready && !(nowPlayingRoot.showingBackFace && backCoverArtImage.status === Image.Ready)
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(host.accentCol.r, host.accentCol.g, host.accentCol.b, 0.24) }
                            GradientStop { position: 1.0; color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.88) }
                        }
                    }
                    Canvas {
                        id: fallbackMusicNote
                        anchors.centerIn: parent
                        width: Math.round(parent.width * 0.42)
                        height: width
                        property color inkCol: host.theme.accent
                        onInkColChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.save()
                            ctx.scale(width / 48, height / 48)
                            ctx.strokeStyle = inkCol
                            ctx.fillStyle = inkCol
                            ctx.lineWidth = 2.6
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"
                            ctx.beginPath()
                            ctx.moveTo(19, 34); ctx.lineTo(19, 13); ctx.lineTo(35, 9.5); ctx.lineTo(35, 30)
                            ctx.stroke()
                            ctx.beginPath(); ctx.arc(14.5, 34.5, 4.6, 0, Math.PI * 2); ctx.fill()
                            ctx.beginPath(); ctx.arc(30.5, 30.5, 4.6, 0, Math.PI * 2); ctx.fill()
                            ctx.restore()
                        }
                        Component.onCompleted: requestPaint()
                    }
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
                property bool _chromeWasAwake: true
                onPressed: _chromeWasAwake = host.chromeActive
                onClicked: {
                    if (!_chromeWasAwake) {
                        host.wakeChrome()
                        return
                    }
                    host.wakeChrome()
                    host.locateCurrentTrackInLibrary()
                }
            }
        }
    }

    // FLOATING TEXT OVERLAY OVER WAVEFORM (z: 3 — auto-fades on idle so only Cover + Waveform remain)
    Item {
        anchors.left: waveformZone.left
        anchors.right: waveformZone.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        z: 3

        // Top: Track title & Artist/Album
        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: host.compactHeight ? 8 : 16
            spacing: 3
            opacity: nowPlayingRoot.chromeTargetOpacity
            enabled: host.chromeActive
            Behavior on opacity {
                NumberAnimation {
                    duration: host.chromeActive ? 180 : 480
                    easing.type: Easing.InOutCubic
                }
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: titleMainTxt.implicitHeight

                // Soft shadow behind track title for crisp legibility over any backdrop/waveform
                Text {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 2
                    text: titleMainTxt.text
                    color: "#000000"
                    opacity: 0.52
                    font.pixelSize: titleMainTxt.font.pixelSize
                    font.bold: true
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                Text {
                    id: titleMainTxt
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    text: host.currentTitle
                    color: host.theme.text
                    opacity: 0.95
                    font.pixelSize: nowPlayingRoot.narrowLayout ? 16 : (host.compactHeight ? 18 : 24)
                    font.bold: true
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Item {
                    Layout.fillWidth: true
                    implicitHeight: artistAlbumTxt.implicitHeight
                    Text {
                        id: artistAlbumTxt
                        anchors.left: parent.left
                        anchors.right: parent.right
                        text: host.currentSubtitle
                        color: artistAlbumClickArea.containsMouse ? host.theme.accent : host.theme.muted
                        font.pixelSize: nowPlayingRoot.narrowLayout ? 13 : (host.compactHeight ? 13 : 15)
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
                Text {
                    id: nowPlayingFormatPill
                    visible: host.prefs.showFormatBadge && host.currentFormatLabel.length > 0
                    text: host.currentFormatLabel
                    color: host.currentTrackLossless ? host.theme.accent : host.theme.muted
                    font.pixelSize: 11
                    font.bold: host.currentTrackLossless
                    opacity: 0.90
                    textFormat: Text.PlainText
                }
            }
        }

        // Bottom: Elapsed / Duration pills (above floating dock, auto-fades on idle)
        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: host.compactHeight ? 54 : 64
            spacing: 8
            opacity: nowPlayingRoot.chromeTargetOpacity
            Behavior on opacity {
                NumberAnimation {
                    duration: host.chromeActive ? 180 : 480
                    easing.type: Easing.InOutCubic
                }
            }
            Rectangle {
                id: elapsedTimePill
                implicitWidth: elapsedTimeTxt.implicitWidth + 14
                implicitHeight: elapsedTimeTxt.implicitHeight + 6
                radius: 10
                color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.62)
                border.width: 1
                border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.14)
                Text {
                    id: elapsedTimeTxt
                    anchors.centerIn: parent
                    text: MusicLogic.formatTime(host.positionMs)
                    color: host.theme.text
                    font.pixelSize: 12
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                id: durationTimePill
                implicitWidth: durationTimeTxt.implicitWidth + 14
                implicitHeight: durationTimeTxt.implicitHeight + 6
                radius: 10
                color: Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.62)
                border.width: 1
                border.color: Qt.rgba(host.textCol.r, host.textCol.g, host.textCol.b, 0.14)
                Text {
                    id: durationTimeTxt
                    anchors.centerIn: parent
                    text: MusicLogic.formatTime(host.durationMs)
                    color: host.theme.text
                    font.pixelSize: 12
                    font.bold: true
                    textFormat: Text.PlainText
                }
            }
        }
    }
}
