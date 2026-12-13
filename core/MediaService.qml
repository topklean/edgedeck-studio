import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import "Media.js" as Logic

Item {
    id: media
    visible: false
    property bool enabledMedia: false
    property string preferredKey: ""
    property string selectedKey: ""
    readonly property var players: enabledMedia ? Mpris.players.values : []
    // These reads are reactive, including playback state changes.
    readonly property var candidates: {
        let result = []
        for (let p of players) if (p) result.push({key:p.dbusName, name:p.identity || p.dbusName,
            playing:p.isPlaying, paused:p.playbackState === MprisPlaybackState.Paused})
        return result
    }
    function select() { selectedKey = Logic.selectPlayer(candidates || [], selectedKey, preferredKey) }
    onCandidatesChanged: select()
    onPreferredKeyChanged: select()
    Component.onCompleted: select()
    readonly property var player: {
        for (let p of players) if (p && p.dbusName === selectedKey) return p
        return null
    }
    readonly property string artwork: player ? Logic.artUrl(player.trackArtUrl) : ""
    readonly property string appIcon: {
        if (!player || !player.desktopEntry) return ""
        const entry = DesktopEntries.byId(player.desktopEntry)
        const icon = entry && entry.icon ? entry.icon : player.desktopEntry
        return icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, true)
    }
    function can(action) { return Logic.canPerform(player, action) }
    function act(action, expectedKey) {
        if (!player || player.dbusName !== expectedKey) return false
        return Logic.perform(player, action)
    }
}
