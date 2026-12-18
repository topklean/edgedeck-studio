import QtQuick
import QtTest
import "../../widgets" as Widgets

Item {
    id: root
    width: 400; height: 200
    property var plugin: ({apiVersion:1, id:"demo", services:["metrics"],
        widgets:[{kind:"demo_meter", view:"View.qml", preview:"View.qml"}]})
    property var calls: []
    Component {
        id: fixture
        Widgets.ContributionHost {
            width: 120; height: 60
            projectRoot: Qt.resolvedUrl("../fixtures/")
            registry: ({apiVersion:1, plugins:[root.plugin]})
            kind: "demo_meter"
            activePage: true
            theme: ({accent:"red"})
            snapshots: ({metrics:{cpu:5}, stream:{title:"hidden"}})
            navigate: function(wid, delta) {
                root.calls.push([wid, delta])
                return delta === 1
            }
        }
    }
    TestCase {
        name: "ContributionHost"
        when: windowShown
        function make(wid) {
            const h = createTemporaryObject(fixture, root, {widgetId:wid})
            verify(h !== null)
            tryVerify(function() { return !!h.view })
            return h
        }
        function test_instances() {
            root.calls = []
            const a = make("one"), b = make("two")
            const original = a.view
            compare(b.view.instanceId, "two")
            verify(a.view !== b.view)
            verify(!a.view.widgetContext.services.stream)
            a.view.widgetContext.services.metrics.cpu = 77
            compare(a.snapshots.metrics.cpu, 5)
            compare(b.view.widgetContext.services.metrics.cpu, 5)
            const ask = a.view.widgetContext.requestPage
            verify(!ask(2))
            verify(ask(1))
            verify(!ask(-1))
            a.activePage = false
            verify(!ask(1))
            verify(!a.view.widgetContext.active)
            a.activePage = true
            a.enabled = false
            verify(!ask(1))
            a.enabled = true
            a.width = 180
            a.x = 8
            a.snapshots = {metrics:{cpu:42}}
            compare(a.view.widgetContext.services.metrics.cpu, 42)
            compare(a.view.width, 180)
            verify(a.view === original)
            a.widgetId = "new"
            tryCompare(a.view, "instanceId", "new")
            verify(!ask(1))
            a.preview = true
            verify(!a.view.widgetContext.active)
            verify(!a.view.widgetContext.requestPage(1))
            compare(JSON.stringify(root.calls), '[["one",1],["one",-1]]')
        }
        function test_directory_url_data() {
            return [{tag:"with_slash", suffix:"/"}, {tag:"without_slash", suffix:""}]
        }
        function test_directory_url(data) {
            const h = createTemporaryObject(fixture, root, {
                widgetId:"directory", projectRoot:Qt.resolvedUrl("../fixtures" + data.suffix)})
            verify(!!h)
            tryVerify(() => !!h.view)
            compare(h.view.instanceId, "directory")
            h.preview = true
            tryVerify(() => !!h.view && h.view.widgetContext.preview)
            verify(!h.view.widgetContext.active)
        }
        function test_failClosed() {
            const h = make("one")
            const oldRequest = h.view.widgetContext.requestPage
            h.registry = {apiVersion:1, plugins:[root.plugin, root.plugin]}
            tryCompare(h, "view", null)
            h.registry = {apiVersion:1, plugins:[root.plugin]}
            tryVerify(function() { return !!h.view })
            verify(!oldRequest(1))
            h.snapshots = {}
            tryCompare(h, "view", null)
        }
    }
}
