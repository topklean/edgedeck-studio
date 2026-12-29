import QtQuick
import "../../widgets/MusicPlayer.js" as MusicLogic

// Scrubbable waveform canvas + quick style switcher pill.
Rectangle {
    id: waveContainer
    required property var host

    radius: 8
    color: Qt.rgba(host.surfaceCol.r, host.surfaceCol.g, host.surfaceCol.b, 0.55)
    border.width: 1
    border.color: host.scrubbing ? host.theme.accent : Qt.rgba(host.borderCol.r, host.borderCol.g, host.borderCol.b, 0.65)
    clip: true

    function requestPaint() {
        waveCanvas.requestPaint()
    }

    Canvas {
        id: waveCanvas
        anchors.fill: parent
        anchors.margins: 2
        readonly property var renderBars: host.demoPreview ? MusicLogic.demoWaveform(96) : host.waveformBars
        readonly property real renderProg: host.progressRatio
        readonly property string renderStyle: host.activeWaveformStyle
        readonly property string renderMode: host.prefs.waveformMode
        readonly property var renderTheme: host.theme
        onRenderBarsChanged: requestPaint()
        onRenderProgChanged: requestPaint()
        onRenderStyleChanged: requestPaint()
        onRenderModeChanged: requestPaint()
        onRenderThemeChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onAvailableChanged: if (available) requestPaint()
        onPaint: MusicLogic.drawWaveform(
            getContext("2d"), width, height,
            renderBars, renderProg, renderStyle, renderMode,
            renderTheme, host.isPlaying, host.liveLevel, host.livePhase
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

    MouseArea {
        id: scrubArea
        anchors.fill: parent
        enabled: !host.preview && host.durationMs > 0
        preventStealing: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        function updateRatio(mx) {
            host.scrubRatio = Math.max(0, Math.min(1, mx / Math.max(1, width)))
            waveCanvas.requestPaint()
        }
        onPressed: mouse => {
            host.scrubbing = true
            updateRatio(mouse.x)
        }
        onPositionChanged: mouse => {
            if (host.scrubbing) updateRatio(mouse.x)
        }
        onReleased: mouse => {
            if (!host.scrubbing) return
            updateRatio(mouse.x)
            const targetMs = MusicLogic.computeSeekPosition(mouse.x, width, host.durationMs)
            host.scrubbing = false
            host.seekTo(targetMs)
            waveCanvas.requestPaint()
        }
        onCanceled: {
            host.scrubbing = false
            waveCanvas.requestPaint()
        }
    }

    // Quick waveform style switcher pill in top-right corner
    Rectangle {
        id: waveStyleChip
        visible: !host.preview && waveContainer.height >= 40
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
