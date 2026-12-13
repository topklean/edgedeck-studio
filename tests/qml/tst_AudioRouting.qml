import QtQuick
import QtTest
import QtMultimedia
import "../../modules/audio" as Audio
import "../../modules/audio/AudioRouting.js" as Routing

Item {
    ListModel { id: widgets }
    QtObject {
        id: fixtureStore
        property int revision: 0
        property bool writable: true
        function setAudioRoute(wid, value) {
            if (!writable) return false
            for(let i=0;i<widgets.count;i++) {
                if(widgets.get(i).wid!==wid)continue
                widgets.setProperty(i,"audioDeviceId",value)
                revision++
                return true
            }
            return false
        }
    }
    Audio.AudioRoutingService { id: routing; widgetModel: widgets; widgetRevision: fixtureStore.revision; routeStore: fixtureStore }
    MediaPlayer {
        id: twitchPlayer
        audioOutput: Audio.RoutedAudioOutput { id: twitchOutput; route: routing.routeFor("tw-1"); volume: 0.50 }
    }
    MediaPlayer {
        id: videoPlayer
        audioOutput: Audio.RoutedAudioOutput { id: videoOutput; route: routing.routeFor("v-1"); volume: 0.35 }
    }
    MediaPlayer {
        id: videoPlayer2
        audioOutput: Audio.RoutedAudioOutput { id: videoOutput2; route: routing.routeFor("v-2"); volume: 0.25 }
    }
    Component {
        id: temporaryOutput
        Audio.RoutedAudioOutput { route: routing.routeFor(widgetId); routingService: routing; widgetId: "v-2" }
    }
    TestCase {
        name: "AudioRoutingRuntime"
        function init() {
            fixtureStore.writable = true
            widgets.clear()
            widgets.append({wid:"tw-1", pid:"p1", kind:"favorites", label:"Twitch", audioDeviceId:""})
            widgets.append({wid:"v-1", pid:"p2", kind:"video", label:"Film 1", audioDeviceId:""})
            widgets.append({wid:"v-2", pid:"p3", kind:"video", label:"Film 2", audioDeviceId:""})
            fixtureStore.revision++
            twitchOutput.userMuted = false
            videoOutput.userMuted = false
            videoOutput2.userMuted = false
        }
        function test_player_controls() {
            const before=videoOutput.volume
            routing.registerOutput("tw-1",twitchOutput,null)
            routing.registerOutput("v-1",videoOutput,null)
            verify(routing.setPlayerVolume("tw-1",0.64))
            verify(Math.abs(twitchOutput.volume-0.64)<0.0001)
            compare(videoOutput.volume,before)
            verify(routing.setPlayerMuted("tw-1",true))
            verify(twitchOutput.userMuted)
            verify(!videoOutput.userMuted)
            routing.registerOutput("tw-1",videoOutput2,null)
            verify(!routing.setPlayerVolume("tw-1",0.1))
            routing.unregisterOutput(videoOutput2)
            verify(routing.setPlayerVolume("tw-1",0.50))
            routing.unregisterOutput(twitchOutput)
            verify(!routing.setPlayerMuted("tw-1",false))
            routing.unregisterOutput(videoOutput)
            twitchOutput.userMuted=false
        }
        function test_registration_lifetime() {
            let obj=temporaryOutput.createObject(null)
            verify(obj !== null)
            tryVerify(function() { return routing.controlFor("v-2") !== null })
            verify(routing.setPlayerMuted("v-2",true))
            verify(obj.userMuted)
            obj.widgetId="v-1"
            tryVerify(function() { return routing.controlFor("v-2") === null })
            tryVerify(function() { return routing.controlFor("v-1") !== null })
            obj.destroy()
            tryVerify(function() { return routing.controlFor("v-1") === null })
        }
        function test_binary_ids() {
            const first = new Uint8Array([0, 15, 128, 255]).buffer
            const second = new Uint8Array([0, 15, 128, 254]).buffer
            const fresh = new Uint8Array([0, 15, 128, 255]).buffer
            compare(Routing.encodeId(first), "hex:000f80ff")
            compare(Routing.encodeId(fresh), "hex:000f80ff")
            compare(Routing.encodeId(second), "hex:000f80fe")
            compare(Routing.encodeId(new ArrayBuffer(0)), "")
            compare(Routing.encodeId({}), "")
            const outputs = [{id:first, description:"Same", isDefault:true},
                             {id:second, description:"Same", isDefault:false}]
            const serialized = JSON.parse(JSON.stringify(Routing.describeOutputs(outputs)))
            compare(serialized[0].id, "hex:000f80ff")
            compare(serialized[1].id, "hex:000f80fe")
            compare(Routing.resolve(outputs, outputs[0], serialized[1].id).state, "selected")
            compare(Routing.resolve(outputs, outputs[0], serialized[1].id).selectedId, "hex:000f80fe")
            compare(Routing.resolve([outputs[0]], outputs[0], serialized[1].id).state, "unavailable-muted")
            compare(Routing.encodeId(Routing.findOutput([{id:fresh}], serialized[0].id).id), serialized[0].id)
        }
        function test_catalogue_ids() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError/)
            const outputs = JSON.parse(routing.snapshot()).outputs
            if (!outputs.length) skip("No real Qt audio outputs in isolated QA")
            for (let i = 0; i < outputs.length; ++i) {
                verify(typeof outputs[i].id === "string")
                verify(outputs[i].id.length > 0)
                verify(JSON.parse(routing.setRoute("twitch", outputs[i].id)).ok)
                compare(Routing.encodeId(twitchOutput.device.id), outputs[i].id)
            }
            verify(JSON.parse(routing.setRoute("twitch", "")).ok)
        }
        function test_default_and_invalid() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError/)
            compare(twitchPlayer.audioOutput, twitchOutput)
            compare(videoPlayer.audioOutput, videoOutput)
            verify(twitchOutput !== videoOutput)
            verify(JSON.parse(routing.setRoute("twitch", "")).ok)
            verify(JSON.parse(routing.setRoute("widget:v-1", "")).ok)
            compare(Routing.encodeId(twitchOutput.device.id), routing.routeFor("tw-1").selectedId)
            compare(Routing.encodeId(videoOutput.device.id), routing.routeFor("v-1").selectedId)
            verify(!JSON.parse(routing.setRoute("invalid-role", "")).ok)
            verify(!JSON.parse(routing.setRoute("widget:v-1", "invalid-test-device-37a2f")).ok)
            compare(routing.routeFor("v-1").requestedId, "")
            verify(Math.abs(twitchOutput.volume - 0.50) < 0.0001)
            verify(Math.abs(videoOutput.volume - 0.35) < 0.0001)
            twitchOutput.userMuted = true
            verify(!videoOutput.muted)
            twitchOutput.userMuted = false
        }
        function test_instances_and_loss() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError/)
            const players = JSON.parse(routing.snapshot()).players
            compare(players.length, 3)
            compare(players[0].target, "widget:tw-1")
            compare(players[1].target, "widget:v-1")
            compare(players[2].target, "widget:v-2")
            compare(JSON.parse(routing.setRoute("video", "")).error, "ambiguous-role")
            compare(JSON.parse(routing.setRoute("widget:missing", "")).error, "unknown-widget")
            // Simulate the retained request of a disconnected device; real Qt default device stays typed.
            verify(fixtureStore.setAudioRoute("v-1", "text:missing-test-id-37a2f"))
            tryCompare(videoOutput, "routeBlocked", true)
            compare(videoOutput.muted, true)
            verify(!videoOutput2.muted)
            verify(!twitchOutput.muted)
            compare(routing.routeFor("v-1").state, "unavailable-muted")
            videoOutput.userMuted = true
            verify(JSON.parse(routing.setRoute("widget:v-1", "")).ok)
            tryCompare(videoOutput, "routeBlocked", false)
            verify(videoOutput.muted) // reset route does not erase the user's mute
            videoOutput.userMuted = false
            verify(!videoOutput.muted)
            verify(fixtureStore.setAudioRoute("v-2", "text:missing-test-id-37a2f"))
            widgets.remove(2)
            fixtureStore.revision++
            tryVerify(function() { return routing.instances.length === 2 })
            compare(Routing.requestFor(routing.requests, "v-2"), "")
            verify(JSON.parse(routing.setRoute("video", "")).ok)
        }
        function test_persisted_request_and_rejected_write() {
            const missing="hex:abcdef0123456789"
            verify(fixtureStore.setAudioRoute("tw-1", missing))
            compare(routing.routeFor("tw-1").requestedId,missing)
            const saved=JSON.stringify({wid:"tw-1",pid:"p1",kind:"favorites",label:"Twitch",audioDeviceId:missing})
            widgets.clear(); widgets.append(JSON.parse(saved)); fixtureStore.revision++
            tryCompare(twitchOutput,"routeBlocked",true)
            compare(routing.outputChoices("tw-1").slice(-1)[0].id,missing)
            fixtureStore.writable=false
            compare(JSON.parse(routing.setRoute("twitch", "")).error,"store-unavailable")
            compare(routing.routeFor("tw-1").requestedId,missing)
            fixtureStore.writable=true
            verify(JSON.parse(routing.setRoute("twitch", "")).ok)
            tryCompare(twitchOutput,"routeBlocked",false)
        }
        function test_distinct_outputs_if_available() {
            const devices = JSON.parse(routing.snapshot()).outputs
            if (devices.length < 2) skip("Two real Qt outputs not available in isolated QA; hardware recipe required")
            verify(JSON.parse(routing.setRoute("twitch", devices[0].id)).ok)
            verify(JSON.parse(routing.setRoute("widget:v-1", devices[1].id)).ok)
            verify(JSON.parse(routing.setRoute("widget:v-2", devices[0].id)).ok)
            compare(Routing.encodeId(twitchOutput.device.id), devices[0].id)
            compare(Routing.encodeId(videoOutput.device.id), devices[1].id)
            compare(Routing.encodeId(videoOutput2.device.id), devices[0].id)
            verify(JSON.parse(routing.setRoute("twitch", "")).ok)
            compare(Routing.encodeId(videoOutput.device.id), devices[1].id)
            verify(JSON.parse(routing.setRoute("widget:v-1", "")).ok)
        }
    }
}
