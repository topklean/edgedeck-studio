import QtQuick
import QtTest
import "../../studio" as Studio

Item {
    width: 400; height: 620
    QtObject {
        id: host
        property bool visible: true
        property bool pagesTab: true
        property var store: QtObject {
            property bool ready: true
            property int revision: 1
            property var globalSettings: ({confirmDeletion:true})
            property var pages: ListModel { ListElement {pid:"p1";name:"One"} }
            function addPage(){appendPage("normal")}
            function addMonitoringPreset(){appendPage("monitor")}
            function appendPage(prefix){
                if(pages.count>=3)return
                currentPage=prefix+pages.count
                pages.append({pid:currentPage,name:currentPage})
                selectedWidget=""
            }
            function renamePage(value){}
            function pageIndex(id){
                for (let i = 0; i < pages.count; ++i)
                    if (pages.get(i).pid === id) return i
                return -1
            }
            function choosePage(id){
                if (pageIndex(id) >= 0) currentPage = id
            }
            function movePageTo(id, to){
                const from = pageIndex(id)
                if (!ready || from < 0 || to < 0 || to >= pages.count || from === to) return false
                pages.move(from, to, 1)
                return true
            }
            function widget(id){return {pid:"p1",label:"test"}}
            function items(pid){return [1]}
            property string selectedWidget: ""
            property string currentPage: "p1"
        }
        property string target: ""
        function pageName(){return store.currentPage}
        function restoreSelectionFocus() { selectionFocus.restore() }
        function deleteKey(event,kind,id) {
            if (event.key === Qt.Key_Delete) target = kind + "/" + id
        }
    }
    Studio.StudioSelectionFocus { id: selectionFocus; win: host }
    Studio.StudioPageList { id: panel; anchors.fill: parent; win: host }
    TestCase {
        name: "StudioPageCreation"
        when: windowShown
        function add(label, expected) {
            host.target = ""
            const button = findChild(panel, label)
            verify(!!button)
            button.forceActiveFocus()
            mouseClick(button)
            compare(selectionFocus.activeFocus, expected !== "")
            keyClick(Qt.Key_Delete)
            compare(host.target, expected)
        }
        function test_creation() {
            host.store.selectedWidget = "previous"
            add("newPageButton", "page/normal1")
            add("monitoringPageButton", "page/monitor2")
            add("newPageButton", "")
        }
        function test_drag_handle_reorder_and_indicator() {
            while (host.store.pages.count < 3) host.store.addPage()
            const p0 = host.store.pages.get(0).pid
            const p1 = host.store.pages.get(1).pid
            const p2 = host.store.pages.get(2).pid
            const handle = findChild(panel, "pageDragHandle_" + p0)
            const indicator = findChild(panel, "pageDropIndicator")
            verify(!!handle)
            verify(!!indicator)
            compare(indicator.visible, false)

            mousePress(handle, handle.width / 2, handle.height / 2, Qt.LeftButton)
            // Drag row 0 past row 1 into the gap between row 1 and row 2 (slot 2 -> target index 1).
            mouseMove(handle, handle.width / 2, handle.height / 2 + 72)
            tryVerify(() => indicator.visible && indicator.opacity > 0.5)
            // Centered in the 6px gap between [46..86] and [92..132]: center y=89, height=6 => y=86.
            tryCompare(indicator, "y", 86)
            mouseRelease(handle, handle.width / 2, handle.height / 2 + 72, Qt.LeftButton)

            compare(host.store.pages.get(0).pid, p1)
            compare(host.store.pages.get(1).pid, p0)
            compare(host.store.pages.get(2).pid, p2)
            tryCompare(indicator, "visible", false)
        }
    }
}
