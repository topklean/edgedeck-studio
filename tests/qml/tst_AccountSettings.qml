import QtQuick
import QtTest
import "../../studio" as Studio

Item {
    id: testRoot
    width: 1100; height: 700
    QtObject {
        id: fakeAccount
        property var info: ({configured:true, connected:true, has_token:true, login:"fixture", user_id:"1", read:true, write:true, follows:false, message:"Fixture locale"})
        property bool changing: false
        property bool busy: false
        property string operation: ""
        property string deviceCode: ""
        property string feedback: ""
        property int refreshCount: 0
        property string lastOperation: ""
        function refresh() { refreshCount++ }
        function start(mode) { lastOperation = mode }
        function cancel() { lastOperation = "cancel" }
    }
    Component {
        id: accountComponent
        Studio.AccountSettings { width: 1000; height: 650; account: fakeAccount }
    }
    TestCase {
        name: "AccountSettingsRuntime"
        when: windowShown
        function test_read_only_property_regression() {
            // Negative control: the historical property assignment must be rejected by Qt.
            let rejected = false
            let obj = null
            try {
                obj = Qt.createQmlObject("import QtQuick; Text { implicitWidth: 350 }", testRoot, "historicalInvalidText")
            } catch (error) {
                rejected = /implicitWidth/.test(String(error))
            }
            if (obj) obj.destroy()
            verify(rejected, "Qt must reject the historical implicitWidth assignment")
        }
        function test_instantiation_and_categories() {
            // Compiling and instantiating the actual component catches the v0.5.9
            // read-only Text.implicitWidth error, even with the dialog closed.
            failOnWarning(/Binding loop detected/)
            let panel = createTemporaryObject(accountComponent, testRoot)
            verify(panel !== null)
            compare(panel.category, "Twitch")
            fakeAccount.refreshCount = 0
            panel.active = true
            compare(fakeAccount.refreshCount, 1)
            panel.category = "OBS Studio"
            compare(panel.category, "OBS Studio")
            panel.category = "Twitch"
            compare(fakeAccount.lastOperation, "")
            let dialog = findChild(panel, "twitchDisconnectDialog")
            verify(dialog !== null, "Disconnect dialog not found")
            dialog.open()
            tryCompare(dialog, "opened", true)
            verify(dialog.availableWidth >= 350)
            verify(dialog.contentItem.implicitHeight > 0)
            dialog.reject()
            tryCompare(dialog, "visible", false)
            compare(fakeAccount.lastOperation, "")
        }
    }
}
