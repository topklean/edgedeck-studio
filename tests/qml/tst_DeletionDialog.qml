import QtQuick
import QtTest
import "../../core" as Core
import "../../core/Layout.js" as LayoutModel
import "../../studio/StudioPalette.js" as StudioPalette

Item {
    id: fixture
    width: 900; height: 600
    property int calls: 0
    property bool remember: false
    property bool valid: true
    property bool ready: true
    property var globalSettings: ({confirmDeletion:true})
    function canRemoveFavorite(channel) { return valid && channel === "test" }
    function removeFavorite(channel, skip) { calls++; remember = skip }
    Core.DeletionDialog {
        id: prompt
        store: fixture
        theme: StudioPalette.colors
    }
    TestCase {
        name: "DeletionDialog"
        when: windowShown
        function init() {
            failOnWarning(/Binding loop detected|Unable to assign|ReferenceError|TypeError/)
            fixture.calls = 0
            fixture.valid = true
            fixture.remember = false
            fixture.globalSettings = {confirmDeletion:true}
        }
        function cleanup() {
            prompt.close()
            tryCompare(prompt, "visible", false)
        }
        function showPrompt() {
            prompt.favorite(fixture, "test")
            tryCompare(prompt, "opened", true)
            tryCompare(findChild(prompt.contentItem, "cancelDeletion"), "activeFocus", true)
            verify(prompt.width <= prompt.parent.width && prompt.height <= prompt.parent.height)
        }
        function test_cancel_and_escape() {
            showPrompt()
            const skip = findChild(prompt.contentItem, "skipDeletionConfirmation")
            mouseClick(skip)
            verify(skip.checked)
            keyClick(Qt.Key_Escape)
            tryCompare(prompt, "visible", false)
            compare(fixture.calls, 0)
            verify(fixture.globalSettings.confirmDeletion)
            showPrompt()
            verify(!skip.checked)
            mouseClick(findChild(prompt.contentItem, "cancelDeletion"))
            tryCompare(prompt, "visible", false)
            compare(fixture.calls, 0)
        }
        function test_confirm_once() {
            showPrompt()
            mouseClick(findChild(prompt.contentItem, "skipDeletionConfirmation"))
            mouseClick(findChild(prompt.contentItem, "acceptDeletion"))
            tryCompare(prompt, "visible", false)
            prompt.commit()
            compare(fixture.calls, 1)
            verify(fixture.remember)
        }
        function test_invalidated_target() {
            showPrompt()
            fixture.valid = false
            prompt.commit()
            compare(fixture.calls, 0)
        }
        function test_disabled() {
            fixture.globalSettings = {confirmDeletion:false}
            prompt.favorite(fixture, "test")
            compare(prompt.visible, false)
            compare(fixture.calls, 1)
        }
        function test_palettes_and_zoom() {
            for (const colors of LayoutModel.themes.concat([StudioPalette.colors])) {
                prompt.theme = colors
                for (const scale of [.75,1,1.25,1.5,2]) {
                    prompt.zoomFactor = scale
                    showPrompt()
                    prompt.close()
                    tryCompare(prompt, "visible", false)
                }
            }
        }
    }
}
