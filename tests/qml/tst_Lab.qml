import QtQuick
import QtTest
import "../../lab" as Lab
import "../../core/LayoutCatalog.js" as Catalog
import "../../studio/StudioPalette.js" as Palette

Item {
    id: scene
    width: 480; height: 240
    Component {
        id: fixture
        Lab.LabSurface {
            width: 400; height: 180
            // Match lab.qml: passing nested arrays as initial properties can turn them into Qt lists.
            required property string payload
            config: JSON.parse(payload)
        }
    }
    TestCase {
        name: "ContributionLab"
        when: windowShown
        function mount(mode, theme) {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            const tab = mode === "tab"
            const plugin = tab
                ? {id:"panel", apiVersion:1, services:[], studioTabs:[
                    {id:"sample", title:"Exemple", order:10, view:"Page.qml"}]}
                : {id:"demo", apiVersion:1, services:["metrics"], widgets:[
                    {kind:"demo_meter", view:"View.qml", preview:"View.qml"}]}
            const config = {fixtures:true, mode:mode, key:tab ? "sample" : "demo_meter",
                            theme:theme, registry:{apiVersion:1, plugins:[plugin]}}
            const surface = createTemporaryObject(fixture, scene, {payload:JSON.stringify(config)})
            verify(!!surface)
            verify(Array.isArray(surface.config.registry.plugins))
            tryVerify(() => !!surface.view)
            return surface
        }
        function test_widget_and_preview() {
            const widget = mount("widget", 0)
            const preview = mount("preview", 7)
            const a = widget.view.widgetContext
            const b = preview.view.widgetContext
            verify(a.active && !a.preview)
            verify(!b.active && b.preview)
            compare(a.services.metrics.cpu, 42)
            verify(!a.services.stream && !a.store && !a.root)
            verify(!a.requestPage(1) && !b.requestPage(1))
            compare(b.theme.name, Catalog.themes[7].name)
            a.services.metrics.cpu = 0
            compare(b.services.metrics.cpu, 42)
        }
        function test_studio() {
            const surface = mount("tab", null)
            const page = surface.view
            compare(page.studioContext.tabId, "sample")
            compare(page.studioContext.colors.bg, Palette.colors.bg)
            verify(!page.studioContext.store && !page.studioContext.services)
            verify(page.studioContext.active)
            surface.visible = false
            verify(!page.studioContext.active)
        }
    }
}
