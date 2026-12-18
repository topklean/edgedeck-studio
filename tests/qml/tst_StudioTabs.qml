import QtQuick
import QtTest
import "../../studio" as Studio
import "../../studio/StudioPalette.js" as Palette
import "../../studio/StudioTabs.js" as Tabs

Item {
    id: scene
    width: 1400; height: 600
    property int zoomPercent: 100
    readonly property real uiScale: zoomPercent / 100
    signal hideRequested()
    Studio.StudioHeader {
        id: header
        win: scene
        colors: Palette.resolve(Palette.colors)
    }
    Studio.StudioTabHost {
        id: host
        anchors { top: header.bottom; bottom: parent.bottom; left: parent.left; right: parent.right }
        definition: scene.tabs[0]
        colors: header.colors
        projectRoot: Qt.resolvedUrl("../fixtures/")
        windowVisible: true
        selected: header.currentId === definition.id
    }
    readonly property var tabs: Tabs.contributions({apiVersion:1, plugins:[
        {apiVersion:1, id:"panel", services:[], studioTabs:[
            {id:"sample", title:"Exemple", order:10, view:"Page.qml"}
        ]}
    ]})
    Component {
        id: pageFixture
        Studio.StudioTabHost {
            width: 120; height: 60
            definition: scene.tabs[0]
            colors: header.colors
            selected: true
            windowVisible: true
        }
    }
    TestCase {
        name: "StudioTabs"
        when: windowShown
        function selectTab(id) {
            const button = findChild(header, "studioTab_" + id)
            verify(!!button)
            mouseClick(button)
            tryCompare(header, "currentId", id)
        }
        function test_directory_url_data() {
            return [{tag:"with_slash", suffix:"/"}, {tag:"without_slash", suffix:""}]
        }
        function test_directory_url(data) {
            const pageHost = createTemporaryObject(pageFixture, scene, {
                projectRoot:Qt.resolvedUrl("../fixtures" + data.suffix)})
            verify(!!pageHost)
            tryVerify(() => !!pageHost.view)
            compare(pageHost.view.studioContext.tabId, "sample")
            verify(pageHost.view.studioContext.active)
        }
        function test_lazy_page() {
            compare(header.currentId, "pages")
            header.contributions = scene.tabs
            waitForRendering(header)
            for (const id of ["global", "drawer", "accounts", "pages"]) {
                selectTab(id)
                verify(!host.view)
            }
            selectTab("sample")
            tryVerify(function() { return !!host.view })
            const page = host.view
            compare(page.studioContext.tabId, "sample")
            verify(page.studioContext.active)
            verify(!page.studioContext.win && !page.studioContext.store)
            page.draft = "édition"
            host.windowVisible = false
            verify(!page.studioContext.active && !page.studioContext.windowVisible)
            host.windowVisible = true
            selectTab("pages")
            verify(!page.studioContext.active)
            scene.zoomPercent = 125
            selectTab("sample")
            compare(host.view, page)
            compare(page.draft, "édition")
            verify(page.studioContext.active)
        }
    }
}
