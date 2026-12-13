import QtQuick
import QtTest
import "../../studio" as Studio

Item {
    width: 400; height: 200
    QtObject {
        id: host
        property bool visible: true
        property bool pagesTab: true
        property var store: QtObject {
            property bool ready: true
            property string selectedWidget: ""
            property string currentPage: "p1"
        }
        property string target: ""
        function deleteKey(event, kind, id) {
            if (event.key === Qt.Key_Delete) target = kind + "/" + id
        }
    }
    TextInput { id: field; text: "abc" }
    Studio.StudioSelectionFocus { id: selection; win: host }
    TestCase {
        name: "StudioSelectionFocus"
        when: windowShown
        function test_keyboard() {
            tryCompare(selection, "activeFocus", true)
            keyClick(Qt.Key_Delete)
            compare(host.target, "page/p1")
            host.target = ""
            field.forceActiveFocus()
            field.cursorPosition = 0
            keyClick(Qt.Key_Delete)
            compare(field.text, "bc")
            compare(host.target, "")
            host.pagesTab = false
            keyClick(Qt.Key_Delete)
            compare(host.target, "")
            host.store.selectedWidget = "w1"
            host.pagesTab = true
            tryCompare(selection, "activeFocus", true)
            keyClick(Qt.Key_Delete)
            compare(host.target, "widget/w1")
            host.visible = false
            field.forceActiveFocus()
            host.visible = true
            tryCompare(selection, "activeFocus", true)
            host.target = ""
            host.store.ready = false
            keyClick(Qt.Key_Delete)
            compare(host.target, "")
        }
    }
}
