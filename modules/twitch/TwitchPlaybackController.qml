import QtQml
import QtMultimedia
import Quickshell.Io
import "PlaybackStats.js" as Stats

QtObject {
    id: controller
    required property string selected
    required property string quality
    required property string latencyProfile
    required property string widgetId
    required property string script
    required property var video
    required property var audio
    signal frameConfirmed()

    function statistics(pane, windowSize, now, fps, t) {
        return Stats.read(controller, video, pane, now, fps, windowSize, t)
    }
    // Snapshot the options for each new source; changing Studio does not interrupt a live.
    property string appliedLatencyProfile: "low"
    readonly property bool resolving: resolveProc.running && !receivedResolve
    property bool relayActive: false
    property bool directFallback: false
    property real relayBps: 0
    property double attemptStarted: 0
    property double sourceStarted: 0
    property double frameStarted: 0
    property bool waitingForFrame: false
    property double playingStarted: 0
    property int sinkEvents: 0
    readonly property bool loggedPlaying: playingStarted > 0
    property bool loggedLoaded: false
    function timing(stage) {
        if (!attemptStarted) return
        const now = Date.now()
        console.log("[EdgeDeck latency] " + stage + " channel=" + selected
            + " profile=" + appliedLatencyProfile + " attempt=" + (retryCount + 1)
            + " transport=" + (relayActive ? "streamlink" : directFallback ? "fallback" : "direct")
            + " total_ms=" + Math.max(0, now - attemptStarted)
            + (sourceStarted ? " source_ms=" + Math.max(0, now - sourceStarted) : ""))
    }
    function videoDiagnostic(stage) {
        const size = video.videoSink.videoSize
        timing(stage + " qt_status=" + player.mediaStatus
            + " buffer_pct=" + Math.round(player.bufferProgress * 100)
            + " position_ms=" + player.position
            + " has_video=" + player.hasVideo + " has_audio=" + player.hasAudio
            + " sink_events=" + sinkEvents + " sink_size=" + size.width + "x" + size.height
            + (playingStarted ? " since_playing_ms=" + Math.max(0, Date.now() - playingStarted) : ""))
    }
    readonly property Timer diagnostics: Timer {
        interval: 5000
        repeat: true
        running: controller.wantPlayback && controller.waitingForFrame && controller.sourceStarted > 0
        onTriggered: controller.videoDiagnostic("waiting_video")
    }
    function firstFrame() {
        if (!wantPlayback || !waitingForFrame || !sourceStarted) return
        sinkEvents++
        const size = video.videoSink.videoSize
        if (!size || size.width <= 0 || size.height <= 0) return
        waitingForFrame = false
        frameStarted = Date.now()
        frameConfirmed()
        timing("first_video_frame")
        videoDiagnostic("video_received")
        playbackTimeout.stop()
        videoStatus = ""
    }
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (typeof i18n !== "undefined" && i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        let text = typeof fallbackText === "string" ? fallbackText : key
        if (params && typeof params === "object") {
            for (const k in params) text = text.split("{" + k + "}").join(String(params[k]))
        }
        return text
    }
    property string actualQuality: ""
    property string videoStatus: tr("twitch.playback.selectChannel", null, "Sélectionne une chaîne pour démarrer.")
    property bool wantPlayback: false
    property int generation: 0
    property int retryCount: 0
    property int resolvingGeneration: -1
    property bool receivedResolve: false
    property bool resettingPlayer: false
    function stopPlayback() {
        wantPlayback = false
        waitingForFrame = false
        attemptStarted = 0; sourceStarted = 0; frameStarted = 0
        generation++
        resolvingGeneration = -1
        relayActive = false; directFallback = false; relayBps = 0
        retry.stop(); resolveSoon.stop(); resolveTimeout.stop(); playbackTimeout.stop()
        if (resolveProc.running) resolveProc.running = false
        player.stop(); player.source = ""
        actualQuality = ""
    }
    function startPlayback(keepMute) {
        if (!selected) return
        stopPlayback()
        // Explicit new playback always starts with sound; a quality-only
        // change preserves a mute chosen during the current stream.
        if (!keepMute) audio.userMuted = false
        retryCount = 0
        wantPlayback = true
        videoStatus = tr("twitch.playback.resolving", null, "Recherche du flux…")
        resolveStream()
    }
    function resolveStream() {
        if (!wantPlayback || !selected) return
        if (resolveProc.running) { resolveSoon.restart(); return }
        resolvingGeneration = generation
        receivedResolve = false
        appliedLatencyProfile = latencyProfile === "stable" || latencyProfile === "ultra" ? latencyProfile : "low"
        relayActive = appliedLatencyProfile !== "stable" && !directFallback
        relayBps = 0
        attemptStarted = Date.now(); sourceStarted = 0; frameStarted = 0
        playingStarted = 0; sinkEvents = 0; loggedLoaded = false; waitingForFrame = false
        timing("resolve_start")
        resolveProc.command = ["python3", "-u", script, relayActive ? "relay" : "resolve", selected, quality]
        resolveProc.running = true
        resolveTimeout.restart()
    }
    function retryPlayback(message) {
        if (!wantPlayback) return
        if (retry.running || resettingPlayer) return
        playbackTimeout.stop(); resolveTimeout.stop()
        timing("retry_or_failure")
        waitingForFrame = false; sourceStarted = 0; frameStarted = 0
        resettingPlayer = true
        resolvingGeneration = -1
        if (resolveProc.running) resolveProc.running = false
        player.stop(); player.source = ""; actualQuality = ""
        resettingPlayer = false
        if (relayActive) {
            relayActive = false; directFallback = true; relayBps = 0
            videoStatus = tr("twitch.playback.hlsFallback", null, "Repli sur le flux HLS direct…")
            resolveSoon.restart()
            return
        }
        if (retryCount >= 3) {
            wantPlayback = false; videoStatus = tr("twitch.playback.manualRetry", { message: message }, message + " • Relance manuellement.")
            return
        }
        retryCount++
        retry.interval = 5000 * retryCount
        videoStatus = tr("twitch.playback.retryIn", { message: message, seconds: retry.interval/1000 }, message + " • Nouvel essai dans " + retry.interval/1000 + " s")
        retry.restart()
    }
    readonly property Timer resolveSoonTimer: Timer { id: resolveSoon; interval: 200; onTriggered: controller.resolveStream() }
    readonly property Timer retryTimer: Timer { id: retry; interval: 5000; onTriggered: controller.resolveStream() }
    readonly property Timer resolveTimeoutTimer: Timer { id: resolveTimeout; interval: 35000; onTriggered: { if (resolveProc.running) { controller.resolvingGeneration = -1; resolveProc.running = false; controller.retryPlayback(controller.tr("twitch.playback.resolveTimeout", null, "Recherche trop longue")) } } }
    readonly property Timer playbackTimeoutTimer: Timer { id: playbackTimeout; interval: controller.relayActive ? 15000 : 45000; onTriggered: controller.retryPlayback(controller.tr("twitch.playback.firstFrameTimeout", null, "Délai première image dépassé")) }
    readonly property Process resolver: Process {
        id: resolveProc
        stdout: SplitParser {
            onRead: line => {
                if (!controller.wantPlayback || controller.resolvingGeneration !== controller.generation) return
                try {
                    const data = JSON.parse(line)
                    if (data.event === "rate") {
                        if (controller.relayActive && controller.receivedResolve && Number.isFinite(data.bps))
                            controller.relayBps = Math.max(0, data.bps)
                        return
                    }
                    if (controller.receivedResolve) return
                    controller.receivedResolve = true; resolveTimeout.stop()
                    if (controller.relayActive && (!data.ok || !data.relay)) {
                        controller.retryPlayback(controller.tr("twitch.playback.relayUnavailable", null, "Relais indisponible"))
                        return
                    }
                    if (!data.ok) { controller.wantPlayback = false; controller.videoStatus = data.message; return }
                    controller.actualQuality = data.quality; controller.videoStatus = controller.tr("twitch.playback.connectingVideo", null, "Connexion vidéo…")
                    controller.timing("resolve_done")
                    video.clearOutput()
                    controller.sourceStarted = Date.now()
                    controller.waitingForFrame = true
                    controller.timing("source_set")
                    playbackTimeout.restart()
                    player.source = data.url
                    if (controller.waitingForFrame && controller.resolvingGeneration === controller.generation) player.play()
                } catch (e) { controller.retryPlayback(controller.tr("twitch.playback.invalidResponse", null, "Réponse vidéo invalide")) }
            }
        }
        onExited: (code, status) => {
            if (controller.resolvingGeneration === controller.generation && controller.wantPlayback && (!controller.receivedResolve || controller.relayActive)) {
                resolveTimeout.stop(); controller.retryPlayback(controller.tr("twitch.playback.serviceUnavailable", null, "Service vidéo indisponible"))
            }
        }
    }
    readonly property MediaPlayer mediaController: MediaPlayer {
        id: player
        audioOutput: controller.audio
        videoOutput: video
        playbackOptions.playbackIntent: controller.appliedLatencyProfile === "stable" ? PlaybackOptions.Playback : PlaybackOptions.LowLatencyStreaming
        playbackOptions.probeSize: controller.appliedLatencyProfile === "ultra" ? 524288 : controller.appliedLatencyProfile === "low" && controller.retryCount === 0 ? 1048576 : -1
        onErrorOccurred: (error, errorString) => { if (controller.wantPlayback && !retry.running) controller.retryPlayback("Lecture HLS impossible") }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia && controller.wantPlayback) controller.retryPlayback("Fin du flux")
            if (controller.wantPlayback && controller.sourceStarted && !controller.loggedLoaded && (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferingMedia || mediaStatus === MediaPlayer.BufferedMedia)) {
                controller.loggedLoaded = true
                controller.timing("media_ready")
            }
        }
        onPlaybackStateChanged: {
            if (controller.wantPlayback && controller.sourceStarted && !controller.loggedPlaying && playbackState === MediaPlayer.PlayingState) {
                controller.playingStarted = Date.now()
                controller.timing("playing_state")
            }
        }
    }
    readonly property Connections frameEvents: Connections {
        target: controller.waitingForFrame ? video.videoSink : null
        function onVideoFrameChanged() { controller.firstFrame() }
    }
}
