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
            function renamePage(value, id){
                const pid = id === undefined ? currentPage : id
                const i = pageIndex(pid)
                if (i < 0 || !value || !value.trim()) return false
                pages.setProperty(i, "name", value.trim())
                revision++
                return true
            }
            function duplicatePage(id){
                const pid = id === undefined ? currentPage : id
                const i = pageIndex(pid)
                if (i < 0 || pages.count >= 10) return ""
                const newPid = "copy" + pages.count
                pages.insert(i + 1, {pid: newPid, name: pages.get(i).name + " (copie)"})
                currentPage = newPid
                selectedWidget = ""
                revision++
                return newPid
            }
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
                revision++
                return true
            }
            function movePage(delta){
                return movePageTo(currentPage, pageIndex(currentPage) + delta)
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
            const row1Visual = findChild(panel, "pageRowVisual_" + p1)
            const originShadow = findChild(panel, "pageOriginShadow")
            const targetShadow = findChild(panel, "pageTargetShadow")
            const hoverOverlay = findChild(panel, "pageHoverActions_" + p0)
            const hoverTimer = hoverOverlay ? hoverOverlay.hoverDelayTimer : null
            verify(!!handle)
            verify(!!row1Visual)
            verify(!!originShadow)
            verify(!!targetShadow)
            verify(!!hoverOverlay)
            verify(!!hoverTimer)
            compare(hoverTimer.interval, 2000)
            compare(originShadow.visible, false)
            compare(targetShadow.visible, false)

            mousePress(handle, handle.width / 2, handle.height / 2, Qt.LeftButton)
            // Start dragging: origin slot becomes shaded immediately.
            mouseMove(handle, handle.width / 2, handle.height / 2 + 8)
            tryVerify(() => originShadow.visible && originShadow.opacity > 0.5)
            // Move past 50% of slot 1 (y >= 23): row 1 visibly shifts up by -46 and target slot 1 opens.
            mouseMove(handle, handle.width / 2, handle.height / 2 + 30)
            tryVerify(() => targetShadow.visible && targetShadow.opacity > 0.5)
            tryCompare(targetShadow, "y", 46)
            tryCompare(row1Visual, "y", -46)
            // Hover actions must remain hidden during drag.
            compare(hoverOverlay.enabled, false)
            mouseRelease(handle, handle.width / 2, handle.height / 2 + 30, Qt.LeftButton)

            // Wait for smooth settle-to-target animation to finish and commit reorder.
            tryVerify(() => host.store.pages.get(0).pid === p1 && host.store.pages.get(1).pid === p0)
            compare(host.store.pages.get(2).pid, p2)
            tryCompare(originShadow, "visible", false)
            tryCompare(targetShadow, "visible", false)
        }
        function test_inline_rename_and_duplicate_toolbar() {
            while (host.store.pages.count < 2) host.store.addPage()
            const pid = host.store.pages.get(0).pid
            const renameBtn = findChild(panel, "pageRenameButton_" + pid)
            const inlineField = findChild(panel, "pageInlineRenameField_" + pid)
            verify(!!renameBtn)
            verify(!!inlineField)
            compare(inlineField.visible, false)

            mouseClick(renameBtn)
            tryCompare(inlineField, "visible", true)
            inlineField.text = "Stream OBS"
            keyClick(Qt.Key_Return)
            tryCompare(inlineField, "visible", false)
            compare(host.store.pages.get(0).name, "Stream OBS")

            host.store.choosePage(pid)
            const before = host.store.pages.count
            const dupBtn = findChild(panel, "duplicatePageButton")
            verify(!!dupBtn)
            mouseClick(dupBtn)
            compare(host.store.pages.count, before + 1)
            compare(host.store.pages.get(1).name, "Stream OBS (copie)")
        }
    }
}
