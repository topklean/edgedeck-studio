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
            function pageIndex(id){return pages.count-1}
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
    }
}
