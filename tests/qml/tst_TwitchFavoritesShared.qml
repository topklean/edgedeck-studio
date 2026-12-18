import QtQuick
import QtTest
import QtCore as Core
import "../../modules/twitch" as Twitch

Item {
    id: scene
    Component {
        id: stateComponent
        Twitch.TwitchFavoritesState {
            script: "favorites.py"
            profileScript: "profiles.py"
            stateWorker: QtObject { property bool running: false; property var command: [] }
            profileWorker: QtObject { property bool running: false; property var command: [] }
        }
    }
    Component {
        id: clientComponent
        Twitch.TwitchFavoritesController {
            activePage: true
            inOverview: false
            wantPlayback: false
            property int plays: 0
            property int confirmations: 0
            onPlayRequested: resume => { plays++; wantPlayback = true }
            onRemovalOptOutConfirmed: confirmations++
        }
    }
    TestCase {
        name: "TwitchFavoritesSharedRuntime"
        function reply(state, channels, selected) {
            state.acceptState(JSON.stringify({ok:true, channels:channels, selected:selected}))
            state.stateWorker.running = false
            state.stateExited(0)
        }
        function test_shared_state_and_playback() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const base = decodeURIComponent(String(Core.StandardPaths.writableLocation(Core.StandardPaths.HomeLocation)).replace(/^file:\/\//, ""))
            verify(/\/edge-qml-[^/]+\/home$/.test(base), "Use scripts/test-qml.py components")
            const state = createTemporaryObject(stateComponent, scene)
            verify(!!state)
            const prefs = Core.StandardPaths.writableLocation(Core.StandardPaths.HomeLocation).toString() + "/favorites-test.ini"
            const a = createTemporaryObject(clientComponent, scene, {sharedState:state, widgetId:"first", settingsLocation:prefs})
            const b = createTemporaryObject(clientComponent, scene, {sharedState:state, widgetId:"second", settingsLocation:prefs})
            verify(!!a && !!b)
            a.playbackPrefs.setValue("first", "alpha")
            b.playbackPrefs.setValue("second", "beta")
            a.initialize(); b.initialize()
            compare(state.activeClients.length, 2)
            verify(a.stateWorker === b.stateWorker)
            verify(state.stateWorker.running)
            verify(!a.canUpdate && !b.canUpdate)
            compare(state.stateWorker.command[3], "load")
            reply(state, ["alpha", "beta"], "alpha")
            tryVerify(() => state.profileWorker.running)
            compare(state.profileWorker.command.slice(3).join(","), "alpha,beta")
            state.refreshProfiles(true)
            compare(state.profileWorker.command.slice(3).join(","), "alpha,beta")
            state.acceptProfiles('{"ok":true,"profiles":{"alpha":{"live":true},"beta":{"live":true}}}')
            state.profileWorker.running = false
            state.profilesExited(0)
            verify(state.profilesReady())
            verify(a.canUpdate && b.canUpdate)
            tryCompare(a, "plays", 1)
            tryCompare(b, "plays", 1)
            compare(a.playbackChannel, "alpha")
            compare(b.playbackChannel, "beta")
            compare(a.channels.join(","), b.channels.join(","))
            compare(a.orderedChannels.join(","), "alpha,beta")
            a.updateState("select", "beta")
            b.updateState("select", "alpha")
            compare(state.stateWorker.command[4], "beta")
            reply(state, ["alpha","beta"], "beta")
            compare(a.plays, 2); compare(b.plays, 1)
            b.updateState("select", "alpha")
            reply(state, ["alpha","beta"], "alpha")
            compare(a.playbackChannel, "beta"); compare(b.playbackChannel, "alpha")
            a.rememberPlayback()
            compare(a.playbackPrefs.value("first", ""), "beta")
            a.updateState("import", "42")
            compare(state.stateWorker.command[3], "import")
            reply(state, ["alpha","beta","imported"], "alpha")
            compare(a.plays, 2); compare(b.plays, 2)
            compare(a.playbackChannel, "beta"); compare(b.playbackChannel, "alpha")
            compare(b.channels.join(","), "alpha,beta,imported")
            a.removeFavorite("imported", false)
            reply(state, ["alpha","beta"], "alpha")
            a.removeFavorite("beta", true)
            reply(state, ["alpha"], "alpha")
            compare(a.confirmations, 1); compare(a.playbackChannel, "beta")
            compare(b.channels.join(","), "alpha")
            b.removeFavorite("alpha", false)
            reply(state, [], "")
            compare(a.selected, ""); compare(b.selected, "")
            compare(a.playbackChannel, "beta"); compare(b.playbackChannel, "alpha")
            verify(a.wantPlayback && b.wantPlayback)
            compare(a.plays, 2); compare(b.plays, 2)
            a.updateState("add", "gamma")
            reply(state, ["gamma"], "gamma")
            compare(a.playbackChannel, "gamma"); compare(b.playbackChannel, "alpha")
            b.updateState("select", "gamma")
            b.destroy()
            tryCompare(state, "requester", null)
            reply(state, ["gamma"], "gamma")
            compare(state.activeClients.length, 1)
            compare(a.plays, 3)
            a.sharedState = null
            compare(state.activeClients.length, 0)
            verify(!a.canUpdate)
            verify(!a.updateState("select", "gamma"))
            compare(a.playbackChannel, "gamma")
            a.sharedState = state
            compare(state.activeClients.length, 1)
            compare(a.plays, 3)
            a.activePage = false
            compare(state.activeClients.length, 0)
            verify(!state.profileTimer.running)
            a.destroy()
            wait(0)
        }
    }
}
