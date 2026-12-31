import QtQuick
import QtMultimedia
import "../modules/audio" as Audio

// Isolated QtMultimedia audio playback engine; instantiated only on live Deck pages (never in Studio previews).
Item {
    id: engine
    visible: false
    property var audioRouting: null
    property string widgetId: ""
    property real volume: 0.75
    property real gainFactor: 1.0
    Behavior on gainFactor { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    property bool userMuted: false
    property string sourceUrl: ""

    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property bool paused: player.playbackState === MediaPlayer.PausedState
    readonly property int playbackState: player.playbackState
    property real _pendingSeekMs: -1
    property bool _pendingAutoPlay: false
    readonly property real position: (_pendingSeekMs >= 0 && player.position <= 0) ? _pendingSeekMs : player.position
    readonly property real duration: player.duration
    readonly property bool seekable: player.seekable
    readonly property bool routeBlocked: routedAudio.routeBlocked
    readonly property string metaTitle: {
        const v = player.metaData ? player.metaData.stringValue(MediaMetaData.Title) : ""
        return v || ""
    }
    readonly property string metaArtist: {
        const v = player.metaData ? player.metaData.stringValue(MediaMetaData.ContributingArtist) : ""
        const a = player.metaData ? player.metaData.stringValue(MediaMetaData.AlbumArtist) : ""
        return v || a || ""
    }
    readonly property string metaAlbum: {
        const v = player.metaData ? player.metaData.stringValue(MediaMetaData.AlbumTitle) : ""
        return v || ""
    }

    signal trackEnded()
    signal errorOccurred(string message)

    function loadAndPlay(url, autoPlay) {
        if (!url) return
        _pendingSeekMs = -1
        _pendingAutoPlay = false
        if (sourceUrl === url && String(player.source) === url) {
            player.position = 0
        } else {
            sourceUrl = url
            player.source = url
        }
        if (autoPlay !== false) player.play()
    }
    function loadAtPosition(url, positionMs, autoPlay) {
        if (!url) return
        const target = (Number.isFinite(positionMs) && positionMs > 0) ? Math.round(positionMs) : 0
        _pendingSeekMs = target > 0 ? target : -1
        _pendingAutoPlay = autoPlay === true
        sourceUrl = url
        player.source = url
        if (_pendingAutoPlay) player.play()
        else if (target > 0 && (player.seekable || player.duration > 0)) {
            player.position = Math.min(player.duration > 0 ? player.duration : target, target)
            _pendingSeekMs = -1
        }
    }
    function play() {
        if (!sourceUrl && !String(player.source)) return
        const savedSeek = _pendingSeekMs
        player.play()
        if (savedSeek > 0 && (player.seekable || player.duration > 0)) {
            player.position = Math.min(player.duration > 0 ? player.duration : savedSeek, savedSeek)
            _pendingSeekMs = -1
        }
    }
    function pause() { player.pause() }
    function stop() { player.stop() }
    function seek(ms) {
        if (!player.seekable && player.duration <= 0) return
        const target = Math.max(0, Math.min(player.duration > 0 ? player.duration : ms, Math.round(ms)))
        player.position = target
    }

    property string _lastSelectedDeviceId: ""
    property bool _reopeningForRoute: false

    Component.onDestruction: {
        player.stop()
        player.source = ""
    }

    function reopenOnRouteChange(newSelectedId) {
        if (!newSelectedId || newSelectedId === _lastSelectedDeviceId) return
        const hadPrevious = _lastSelectedDeviceId.length > 0
        _lastSelectedDeviceId = newSelectedId
        if (!hadPrevious || _reopeningForRoute) return
        if (player.playbackState === MediaPlayer.PlayingState || player.playbackState === MediaPlayer.PausedState) {
            const wasPlaying = player.playbackState === MediaPlayer.PlayingState
            const resumePos = player.position
            const url = sourceUrl || String(player.source)
            if (!url) return
            _reopeningForRoute = true
            player.stop()
            Qt.callLater(() => {
                player.source = url
                if (resumePos > 0) player.position = resumePos
                if (wasPlaying) player.play()
                _reopeningForRoute = false
            })
        }
    }

    MediaPlayer {
        id: player
        audioOutput: Audio.RoutedAudioOutput {
            id: routedAudio
            route: engine.audioRouting ? engine.audioRouting.routeFor(engine.widgetId) : ({ device: null, blocked: false, state: "unavailable", requestedId: "", selectedId: "" })
            routingService: engine.audioRouting
            widgetId: engine.widgetId
            // Perceptual cubic/logarithmic volume curve so 50% sounds half as loud (not -6 dB).
            volume: {
                const v = Math.max(0, Math.min(1, engine.volume))
                return Math.max(0, Math.min(1, Math.pow(v, 2.2) * engine.gainFactor))
            }
            userMuted: engine.userMuted
            volumeWriter: function(lvl) {
                const f = engine.gainFactor > 0.05 ? engine.gainFactor : 1.0
                const lin = Math.max(0, Math.min(1, lvl / f))
                engine.volume = Math.max(0, Math.min(1, Math.pow(lin, 1.0 / 2.2)))
            }
            onRouteChanged: {
                if (route && route.selectedId)
                    engine.reopenOnRouteChange(route.selectedId)
            }
        }
        onDurationChanged: {
            if (engine._pendingSeekMs > 0 && player.duration > 0) {
                const target = Math.min(player.duration, engine._pendingSeekMs)
                if (player.seekable || player.playbackState !== MediaPlayer.StoppedState) {
                    player.position = target
                    engine._pendingSeekMs = -1
                }
            }
        }
        onMediaStatusChanged: {
            if ((mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) && engine._pendingSeekMs > 0) {
                const target = player.duration > 0 ? Math.min(player.duration, engine._pendingSeekMs) : engine._pendingSeekMs
                player.position = target
                engine._pendingSeekMs = -1
                if (engine._pendingAutoPlay) {
                    engine._pendingAutoPlay = false
                    player.play()
                }
            }
            if (mediaStatus === MediaPlayer.EndOfMedia)
                engine.trackEnded()
        }
        onErrorOccurred: (error, errorString) => {
            console.warn("[EdgeDeck music] playback error:", error, errorString, "source:", player.source)
            engine.errorOccurred(errorString || "Lecture impossible")
        }
    }
}
