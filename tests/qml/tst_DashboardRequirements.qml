import QtQuick
import QtTest
import "../../core" as Core

TestCase {
    name: "DashboardRequirements"
    QtObject {
        id: fixture
        property int revision: 0
        property var kinds: []
        readonly property var widgets: ({
            get count() { return fixture.kinds.length },
            get: i => ({kind: fixture.kinds[i]})
        })
        function has(kind) { return kinds.indexOf(kind) !== -1 }
        function isMonitor(kind) { return kind === "monitor" }
        function isSummary(kind) { return kind === "summary" }
    }
    Core.DashboardRequirements { id: flags; store: fixture }
    SignalSpy { id: changed; target: flags; signalName: "needsSystemChanged" }
    function test_revision() {
        compare(flags.needsSystem, false)
        changed.clear()
        // Mutate the same array so revision alone invalidates the bindings.
        fixture.kinds.push("monitor", "favorites")
        fixture.revision++
        compare(flags.needsSystem, true)
        compare(flags.needsChat, true)
        compare(flags.needsTwitch, false)
        compare(flags.needsObs, false)
        fixture.kinds[0] = "media_info"
        fixture.kinds[1] = "twitch"
        fixture.kinds.push("stream_status")
        fixture.revision++
        compare(flags.needsMedia, true)
        compare(flags.needsSystem, false)
        compare(flags.needsTwitch, true)
        compare(flags.needsObs, true)
        compare(changed.count, 2)
        fixture.kinds.length = 0
        fixture.kinds.push("obs_scene")
        fixture.revision++
        compare(flags.needsObs, true)
        compare(flags.needsTwitch, false)
        fixture.kinds.length = 0
        fixture.kinds.push("obs_source")
        fixture.revision++
        compare(flags.needsObs, true)
        compare(flags.needsTwitch, false)
        fixture.kinds.length = 0
        fixture.kinds.push("obs_macro")
        fixture.revision++
        compare(flags.needsObs, true)
        compare(flags.needsTwitch, false)
        fixture.kinds.length = 0
        fixture.revision++
        compare(flags.needsChat, false)
        compare(flags.needsTwitch, false)
        compare(flags.needsObs, false)
        compare(flags.needsMedia, false)
    }
}
