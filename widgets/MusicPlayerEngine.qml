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
    property bool userMuted: false
    property string sourceUrl: ""

    readonly property bool playing: player.playbackState === MediaPlayer.PlayingState
    readonly property bool paused: player.playbackState === MediaPlayer.PausedState
    readonly property int playbackState: player.playbackState
    readonly property real position: player.position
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
    readonly property var coverArt: player.metaData ? (player.metaData.value(MediaMetaData.CoverArtImage) || player.metaData.value(MediaMetaData.ThumbnailImage) || null) : null

    signal trackEnded()
    signal errorOccurred(string message)

    function loadAndPlay(url, autoPlay) {
        if (!url) return
        if (sourceUrl === url && String(player.source) === url) {
            player.position = 0
        } else {
            sourceUrl = url
            player.source = url
        }
        if (autoPlay !== false) player.play()
    }
    function play() { if (sourceUrl || String(player.source)) player.play() }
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
            volume: Math.max(0, Math.min(1, engine.volume))
            userMuted: engine.userMuted
            volumeWriter: function(lvl) {
                engine.volume = Math.max(0, Math.min(1, lvl))
            }
            onRouteChanged: {
                if (route && route.selectedId)
                    engine.reopenOnRouteChange(route.selectedId)
            }
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia)
                engine.trackEnded()
        }
        onErrorOccurred: (error, errorString) => {
            console.warn("[EdgeDeck music] playback error:", error, errorString, "source:", player.source)
            engine.errorOccurred(errorString || "Lecture impossible")
        }
    }
}
