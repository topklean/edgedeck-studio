import QtQuick

// A sibling of the editor controls so Delete never bubbles here from a text field.
Item {
    required property var win
    readonly property bool inEditor: win.visible && win.pagesTab

    function restore() {
        if (inEditor) forceActiveFocus(Qt.OtherFocusReason)
    }

    Component.onCompleted: restore()
    onInEditorChanged: if (inEditor) restore()

    Keys.onPressed: event => {
        if (!activeFocus || !inEditor || !win.store.ready) return
        if (win.clipboardKey(event)) return
        const widgetId = win.store.selectedWidget
        if (widgetId) win.deleteKey(event, "widget", widgetId)
        else win.deleteKey(event, "page", win.store.currentPage)
    }
}
