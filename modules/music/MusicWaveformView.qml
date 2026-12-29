import QtQuick
import "../../widgets/MusicPlayer.js" as MusicLogic

// Scrubbable frameless waveform canvas + quick style switcher pill.
Item {
    id: waveContainer
    required property var host

    clip: true
    property real playheadOpacity: host.chromeActive ? 1.0 : 0.0
    Behavior on playheadOpacity {
        NumberAnimation {
            duration: host.chromeActive ? 180 : 480
            easing.type: Easing.InOutCubic
        }
    }
    onPlayheadOpacityChanged: waveCanvas.requestPaint()

    function requestPaint() {
        waveCanvas.requestPaint()
    }

    Canvas {
        id: waveCanvas
        anchors.fill: parent
        readonly property var renderBars: host.demoPreview ? MusicLogic.demoWaveform(96) : host.waveformBars
        readonly property real renderProg: host.progressRatio
        readonly property string renderStyle: host.activeWaveformStyle
        readonly property string renderMode: host.prefs.waveformMode
        readonly property string renderPlayheadStyle: host.prefs.playheadStyle || "needle"
        readonly property bool renderPlayheadEngaged: host.scrubbing || scrubArea.containsMouse
        readonly property var renderTheme: host.theme
        onRenderBarsChanged: requestPaint()
        onRenderProgChanged: requestPaint()
        onRenderStyleChanged: requestPaint()
        onRenderModeChanged: requestPaint()
        onRenderPlayheadStyleChanged: requestPaint()
        onRenderPlayheadEngagedChanged: requestPaint()
        onRenderThemeChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onAvailableChanged: if (available) requestPaint()
        onPaint: MusicLogic.drawWaveform(
            getContext("2d"), width, height,
            renderBars, renderProg, renderStyle, renderMode,
            renderTheme, host.isPlaying, host.liveLevel, host.livePhase,
            waveContainer.playheadOpacity,
            renderPlayheadStyle,
            renderPlayheadEngaged
        )
    }

    Text {
        visible: !host.preview && host.waveformLoading
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.margins: 5
        text: host.tr("music.analyzing", null, "Analyse…")
        color: host.theme.muted
        font.pixelSize: 10
        textFormat: Text.PlainText
    }

    // Dedicated hit zone ONLY around the vertical playhead guide (±18 px)
    readonly property real _padX: 5
    readonly property real _innerW: Math.max(1, width - 2 * _padX)
    readonly property real _playheadX: _padX + Math.max(0, Math.min(1, host.progressRatio)) * _innerW

    Item {
        id: playheadHandle
        x: Math.max(0, Math.min(waveContainer.width - width, waveContainer._playheadX - width / 2))
        y: 0
        width: 36
        height: parent.height
        z: 2

        MouseArea {
            id: scrubArea
            anchors.fill: parent
            enabled: !host.preview && host.durationMs > 0
            hoverEnabled: true
            preventStealing: true
            cursorShape: enabled ? (pressed ? Qt.ClosedHandCursor : Qt.SizeHorCursor) : Qt.ArrowCursor
            function updateFromEvent(mouse) {
                const pt = mapToItem(waveContainer, mouse.x, 0)
                const ratio = (pt.x - waveContainer._padX) / waveContainer._innerW
                host.scrubRatio = Math.max(0, Math.min(1, ratio))
                waveCanvas.requestPaint()
            }
            onPressed: mouse => {
                host.wakeChrome()
                host.scrubbing = true
                updateFromEvent(mouse)
            }
            onPositionChanged: mouse => {
                if (host.scrubbing) updateFromEvent(mouse)
            }
            onReleased: mouse => {
                if (!host.scrubbing) return
                updateFromEvent(mouse)
                const targetMs = Math.round(host.scrubRatio * host.durationMs)
                host.scrubbing = false
                host.seekTo(targetMs)
                waveCanvas.requestPaint()
            }
            onCanceled: {
                host.scrubbing = false
                waveCanvas.requestPaint()
            }
        }
    }

    // Quick waveform style switcher pill in top-right corner (auto-fades with chrome)
    Rectangle {
        id: waveStyleChip
        opacity: host.chromeActive ? 1.0 : 0.0
        visible: !host.preview && waveContainer.height >= 40 && opacity > 0.01
        Behavior on opacity {
            NumberAnimation {
                duration: host.chromeActive ? 180 : 480
                easing.type: Easing.InOutCubic
            }
        }
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 4
        z: 3
        implicitWidth: styleChipTxt.implicitWidth + 10
        implicitHeight: 17
        radius: 8
        color: styleChipArea.containsMouse
            ? Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.92)
            : Qt.rgba(host.panelCol.r, host.panelCol.g, host.panelCol.b, 0.62)
        border.width: 1
        border.color: styleChipArea.containsMouse ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.5)
        Text {
            id: styleChipTxt
            anchors.centerIn: parent
            text: {
                void host.activeLocale
                return MusicLogic.styleShortLabel(host.activeWaveformStyle, host.i18n)
            }
            color: styleChipArea.containsMouse ? host.theme.accent : host.theme.muted
            font.pixelSize: 9
            font.bold: true
            textFormat: Text.PlainText
        }
        MouseArea {
            id: styleChipArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: host.cycleWaveformStyleAction()
        }
    }
}
