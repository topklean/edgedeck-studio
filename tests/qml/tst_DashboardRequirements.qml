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
    QtObject {
        id: secondaryFixture
        property int revision: 0
        property var kinds: []
        readonly property var widgets: ({
            get count() { return secondaryFixture.kinds.length },
            get: i => ({kind: secondaryFixture.kinds[i]})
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
        for (const obsKind of ["obs_scene", "obs_scene_grid", "obs_source", "obs_source_show", "obs_source_hide", "obs_filter_show", "obs_filter_hide", "obs_filter_toggle", "obs_macro"]) {
            fixture.kinds.length = 0
            fixture.kinds.push(obsKind)
            fixture.revision++
            compare(flags.needsObs, true)
            compare(flags.needsTwitch, false)
        }
        fixture.kinds.length = 0
        fixture.revision++
        compare(flags.needsChat, false)
        compare(flags.needsTwitch, false)
        compare(flags.needsObs, false)
        compare(flags.needsMedia, false)
    }
    function test_extra_stores_keep_services_active() {
        fixture.kinds.length = 0
        fixture.kinds.push("favorites")
        fixture.revision++
        secondaryFixture.kinds.length = 0
        flags.extraStores = [secondaryFixture]
        flags.extraRevision++
        compare(flags.needsChat, true)
        compare(flags.needsSystem, false)
        // Adding a monitor widget on secondary screen activates needsSystem while preserving primary needsChat.
        secondaryFixture.kinds.push("monitor")
        flags.extraRevision++
        compare(flags.needsSystem, true)
        compare(flags.needsChat, true)
        // Reset
        secondaryFixture.kinds.length = 0
        flags.extraStores = []
        flags.extraRevision++
        fixture.kinds.length = 0
        fixture.revision++
        compare(flags.needsSystem, false)
        compare(flags.needsChat, false)
    }
}
