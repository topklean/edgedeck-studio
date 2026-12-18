import QtQuick
import QtTest
import "../../plugins/devices" as Devices
import "../../studio/StudioPalette.js" as Palette

Item {
    id: scene
    width: 900; height: 600
    property bool active: true
    property var colors: Palette.fallback
    QtObject {
        id: first
        property string name: "DP-3"
        property int width: 2560
        property int height: 720
    }
    readonly property var second: ({name:"DP-1", width:1920, height:1080})
    readonly property var third: ({name:"HDMI-A-1", width:1280, height:360})
    Devices.DevicesView {
        id: page
        anchors.fill: parent
        studioContext: ({tabId:"devices", colors:scene.colors, active:scene.active, windowVisible:scene.active})
        configuredOutput: "DP-3"
        configuredStudio: "DP-1"
        screens: [first, scene.second, scene.third]
    }
    TestCase {
        name: "DevicesView"
        when: windowShown
        function test_association_and_loss() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            compare(page.currentDeck.status, "resolved")
            verify(page.checks.ready)
            const button = findChild(page, "choose_HDMI-A-1")
            verify(!!button)
            verify(button.height >= 44)
            // Ensure the visual delegate performs the same guarded action.
            mouseClick(button)
            compare(page.requestedOutput, "HDMI-A-1")
            compare(page.currentDeck.outputName, "DP-3")
            page.screens = [first, scene.second]
            compare(page.candidate.status, "missing")
            compare(page.requestedOutput, "HDMI-A-1")
            verify(!page.checks.ready)
            verify(!page.choose("HDMI-A-1"))
            page.screens = [first, scene.second, scene.third, scene.third]
            compare(page.candidate.status, "ambiguous")
            verify(!page.choose("HDMI-A-1"))
            page.screens = [first, scene.second, scene.third]
            compare(page.candidate.status, "resolved")
            scene.active = false
            verify(!page.choose("DP-3"))
            page.resetChoice()
            compare(page.requestedOutput, "HDMI-A-1")
            scene.active = true
            page.resetChoice()
            compare(page.requestedOutput, "DP-3")
            first.width = 0
            compare(page.currentDeck.target.capabilities.width, null)
            verify(!page.checks.ready)
            first.width = 2560
            verify(page.checks.ready)
            scene.colors = Palette.resolve({bg:"#f0f0f0",panel:"#eeeeee",surface:"#dddddd",border:"#aaaaaa",accent:"#005555",text:"#111111",muted:"#444444",secondary:"#555555"})
            compare(page.colors.text, scene.colors.text)
            compare(findChild(page, "choose_HDMI-A-1").editorColors.text, scene.colors.text)
        }
    }
}
