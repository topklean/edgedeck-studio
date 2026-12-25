import QtQuick
import QtMultimedia
import "../modules/audio" as Audio

// Isolated QtMultimedia audio playback engine; instantiated only on live Deck pages (never in Studio previews).
Item {
    id: engine
    visible: false
    required property var audioRouting
    required property string widgetId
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

    function play() { if (sourceUrl) player.play() }
    function pause() { player.pause() }
    function stop() { player.stop() }
    function seek(ms) {
        if (!player.seekable && player.duration <= 0) return
        const target = Math.max(0, Math.min(player.duration > 0 ? player.duration : ms, Math.round(ms)))
        player.position = target
    }

    onVolumeChanged: routedAudio.volume = Math.max(0, Math.min(1, volume))
    onUserMutedChanged: routedAudio.userMuted = userMuted

    MediaPlayer {
        id: player
        source: engine.sourceUrl
        audioOutput: Audio.RoutedAudioOutput {
            id: routedAudio
            route: engine.audioRouting ? engine.audioRouting.routeFor(engine.widgetId) : null
            routingService: engine.audioRouting
            widgetId: engine.widgetId
            volume: Math.max(0, Math.min(1, engine.volume))
            userMuted: engine.userMuted
            volumeWriter: function(lvl) {
                const clamped = Math.max(0, Math.min(1, lvl))
                engine.volume = clamped
                routedAudio.volume = clamped
            }
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia)
                engine.trackEnded()
        }
        onErrorOccurred: (error, errorString) => {
            engine.errorOccurred(errorString || "Lecture impossible")
        }
    }
}
