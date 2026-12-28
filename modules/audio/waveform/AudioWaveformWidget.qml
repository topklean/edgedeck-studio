import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Pipewire
import "../../../core/Audio.js" as AudioLogic
import "Waveform.js" as Waveform
import ".." as Audio
import "../../../design/Tokens.js" as Tokens
import "../../../design" as Design

Rectangle {
    id: visualizer
    required property var theme
    property var i18n: null
    readonly property string activeLocale: i18n ? i18n.effectiveLocale : ""
    function tr(key, fallbackText) {
        void activeLocale
        if (i18n && typeof i18n.t === "function") return i18n.t(key, null, fallbackText)
        return fallbackText
    }
    property var audioNodes: []
    property var peakBroker: null
    property string label: ""
    property string preferencesJson: "{}"
    property bool activePage: false
    property bool preview: false
    property bool readOnlyLive: false
    readonly property var prefs: JSON.parse(Waveform.preferences(preferencesJson))
    readonly property var broker: !preview ? peakBroker : null
    readonly property bool captureActive: !preview && !!broker && activePage && visible && (enabled || readOnlyLive)
    readonly property var selectedNodes: !preview ? Waveform.selectNodes(audioNodes || [],prefs.source,AudioLogic.key) : []
    readonly property var eligibleNodes: selectedNodes.filter(n=>n.ready && n.audio && !n.audio.muted && AudioLogic.peakChannelsSupported(n.audio.channels,PwAudioChannel.Mono,PwAudioChannel.FrontLeft,PwAudioChannel.FrontRight))
    property var targetSample: null
    property var animationFrame: null
    function resetSignal() { targetSample=null; animationFrame=null }
    onSelectedNodesChanged: resetSignal()
    onEligibleNodesChanged: resetSignal()
    onCaptureActiveChanged: resetSignal()
    function sample() {
        if (!captureActive) return
        const samples=[]
        for (const node of eligibleNodes) {
            const monitor=broker.monitorFor(node)
            if (monitor && node.audio) samples.push(AudioLogic.peakValues(monitor.channels,monitor.peaks,node.audio.channels.length,PwAudioChannel.Mono,PwAudioChannel.FrontLeft,PwAudioChannel.FrontRight,node.audio.volume))
        }
        targetSample=Waveform.stereo(samples)
        if (targetSample===null) animationFrame=null
    }
    readonly property string sourceLabel: prefs.source ? (selectedNodes.length===1 ? (selectedNodes[0].description || selectedNodes[0].name || prefs.source) : prefs.source) : "Automatique"
    readonly property string status: preview ? "Aperçu de forme · exemple" : !captureActive ? "En pause" : !selectedNodes.length ? (prefs.source ? "Source indisponible ou ambiguë" : "Aucun flux de lecture") : !eligibleNodes.length ? "Source muette ou format incompatible" : targetSample===null ? "Mesure indisponible" : Math.max(targetSample.left,targetSample.right)===0 ? "Silence" : "Signal audio"
    color: Tokens.widgetFill(theme,theme.panel,false)
    border.color: theme.border
    border.width: Tokens.widgetBorder(theme,1,false)
    radius: Tokens.familyRadius(theme,"widgetShape",Tokens.widgetRadius,width,height)
    clip: true

    // No monitor delegate exists in Studio or on inactive/disabled Deck pages.
    Repeater {
        model: visualizer.captureActive ? visualizer.eligibleNodes : []
        Item {
            id: source
            required property var modelData
            visible: false
            PwNodePeakMonitor {
                id: peak
                node: tap.grantedNode
                enabled: visualizer.captureActive && tap.grantedNode===source.modelData && !!source.modelData
            }
            Audio.AudioPeakTap {
                id: tap
                broker: visualizer.broker
                node: source.modelData
                monitor: peak
                wanted: visualizer.captureActive
            }
        }
    }
    Timer { interval: 40; repeat:true; running:visualizer.captureActive && visualizer.eligibleNodes.length>0; onTriggered:visualizer.sample() }
    Timer {
        interval: 20; repeat:true
        running:visualizer.captureActive && Waveform.needsAnimation(visualizer.animationFrame,visualizer.targetSample)
        onTriggered:visualizer.animationFrame=Waveform.advance(visualizer.animationFrame,visualizer.targetSample,interval,visualizer.prefs)
    }
    Design.EdgeRoundedClip {
        anchors.fill: parent
        anchors.margins: visualizer.border.width
        radius: Math.max(0, visualizer.radius - visualizer.border.width)
        ColumnLayout {
            anchors.fill: parent; anchors.margins: 5; spacing: 2
        Text {
            Layout.fillWidth:true; text:visualizer.label || visualizer.tr("widget.waveform.defaultTitle", "WAVEFORM AUDIO"); color:visualizer.theme.accent
            font.pixelSize:13; font.bold:true; textFormat:Text.PlainText; elide:Text.ElideRight
        }
        Canvas {
            id: canvas
            Layout.fillWidth:true; Layout.fillHeight:true; Layout.minimumHeight:1
            readonly property var visualFrame: visualizer.preview ? Waveform.demo(visualizer.prefs) : visualizer.animationFrame
            readonly property var visualPrefs: visualizer.prefs
            readonly property string mode: visualizer.prefs.mode
            readonly property int gain: visualizer.prefs.gain
            readonly property var appearance: visualizer.theme
            onVisualFrameChanged: requestPaint()
            onVisualPrefsChanged: requestPaint()
            onModeChanged: requestPaint()
            onGainChanged: requestPaint()
            onAppearanceChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onAvailableChanged: if (available) requestPaint()
            onPaint: Waveform.draw(getContext("2d"),width,height,visualFrame,mode,appearance,gain,visualPrefs)
        }
        Text {
            Layout.fillWidth:true; text:visualizer.preview ? visualizer.status : visualizer.sourceLabel+" · "+visualizer.status
            color:visualizer.theme.muted; font.pixelSize:11; elide:Text.ElideRight; textFormat:Text.PlainText
        }
        }
    }
}
