import QtQuick
import QtTest
import "../../core/Layout.js" as L
import "../../studio" as Studio

Item {
    id: scene
    width: 900; height: 640
    readonly property var studioThemeScope: controller
    QtObject {
        id: dashboard
        property int themeIndex: 0
        readonly property var themes: L.themes
        readonly property var theme: themes[themeIndex]
        readonly property bool ready: true
        function setTheme(i) { themeIndex=i }
    }
    QtObject {
        id: prefs
        property bool followDashboardTheme: false
        property string themeId: "studio-minimal"
    }
    Studio.StudioTheme { id: controller; store: dashboard; preferences: prefs }
    Studio.StudioThemeSettings {
        id: selectors
        width: 400
        controller: scene.studioThemeScope
        scale: scene.studioThemeScope.zoom
        transformOrigin: Item.TopLeft
    }
    Studio.StudioButton { id: sample; x:820; text:"OK" }
    TestCase {
        name: "StudioTheme"
        when: windowShown
        function init() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            controller.reset()
            dashboard.themeIndex=0
            controller.zoom=1
        }
        function test_matrix() {
            const studio = findChild(selectors,"studioThemePicker")
            const deck = findChild(selectors,"dashboardThemePicker")
            const sync = findChild(selectors,"followDashboardTheme")
            compare(deck.count, 16)
            compare(studio.count, 17)
            let cases=0
            for (const zoom of [.75,1,1.25,1.5,2]) {
                controller.zoom = zoom
                for (let d=0; d<16; ++d) {
                    deck.activated(d)
                    controller.follow(false)
                    for (let s=0; s<17; ++s) {
                        studio.activated(s)
                        compare(studio.currentIndex,s)
                        compare(sample.editorColors.bg,s===0 ? "#0e1018" : L.themes[s-1].bg)
                        compare(deck.currentIndex,d)
                        compare(dashboard.theme.bg,L.themes[d].bg)
                        verify(studio.enabled)
                        cases++
                    }
                    controller.follow(true)
                    verify(sync.checked && !studio.enabled)
                    compare(sample.editorColors.bg,dashboard.theme.bg)
                    compare(studio.currentIndex,d+1)
                    cases++
                }
            }
            compare(cases,1440)
        }
        function test_control_states() {
            const w = sample.width, h = sample.height
            for (let i=0; i<controller.choices.length; ++i) {
                controller.choose(i)
                sample.enabled = true
                scene.forceActiveFocus(Qt.OtherFocusReason)
                sample.forceActiveFocus(Qt.TabFocusReason)
                compare(sample.background.border.width, 2)
                verify(Qt.colorEqual(sample.background.border.color, controller.colors.focus))
                sample.enabled = false
                verify(Qt.colorEqual(sample.contentItem.color, controller.colors.disabled))
                compare(sample.background.border.width, 1)
                compare(sample.width, w)
                compare(sample.height, h)
            }
            sample.enabled = true
        }
        function test_restore() {
            controller.choose(8)
            controller.follow(true)
            dashboard.setTheme(4)
            compare(controller.colors.bg,dashboard.theme.bg)
            controller.choose(2)
            compare(prefs.themeId,"arctic-light")
            controller.follow(false)
            compare(controller.colors.bg,"#e9eef5")
            prefs.themeId="unknown"
            compare(controller.colors.bg,"#0e1018")
            controller.reset()
            compare(dashboard.themeIndex,4)
        }
        function test_switch() {
            const toggle=findChild(selectors,"followDashboardTheme")
            mouseClick(toggle)
            tryCompare(controller,"following",true)
            mouseClick(toggle)
            tryCompare(controller,"following",false)
        }
    }
}
