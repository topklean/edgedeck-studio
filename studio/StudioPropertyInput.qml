import QtQuick
import "StudioPalette.js" as StudioPalette
import QtQuick.Controls
import QtQuick.Layouts
import "../core/PropertyEdit.js" as EditLogic

TextField {
    id: editor
    readonly property var editorColors: StudioPalette.forItem(editor)
    required property var win
    property string roleName
    property bool numeric: false
    property int low: 0
    property int high: 64
    property string editingId: ""
    property bool dirty: false
    readonly property var modelValue: {
        win.store.revision
        return win.selected ? win.selected[roleName] : numeric ? low : ""
    }
    enabled: !!win.selected
    readOnly: false
    selectByMouse: true
    activeFocusOnPress: true
    inputMethodHints: numeric ? Qt.ImhFormattedNumbersOnly : Qt.ImhNone
    horizontalAlignment: numeric ? TextInput.AlignHCenter : TextInput.AlignLeft
    color: editor.enabled ? editor.editorColors.text : editor.editorColors.disabled
    placeholderTextColor: editor.editorColors.muted
    selectionColor: editor.editorColors.accent
    selectedTextColor: editor.editorColors.onAccent
    font.pixelSize: 15
    background: StudioControlBackground {
        owner: editor
        ink: editor.editorColors
        down: false
        focused: editor.activeFocus
        radius: 4
    }
    function restore() {
        text = modelValue === undefined || modelValue === null ? "" : String(modelValue)
    }
    function finish() {
        if (!dirty) return
        dirty = false
        const id = editingId
        const w = win.store.widget(id)
        if (!w || id !== win.store.selectedWidget) {
            if (typeof win.store.clearPendingSave === "function") win.store.clearPendingSave()
            restore()
            return
        }
        const value = numeric ? EditLogic.integer(text, low, high) : text
        if (value === null) {
            win.store.status = "Valeur invalide : entier entre " + low + " et " + high
            if (typeof win.store.clearPendingSave === "function") win.store.clearPendingSave()
            restore()
            return
        }
        if (["gx", "gy", "gw", "gh"].includes(roleName)) {
            let r = {gx:w.gx, gy:w.gy, gw:w.gw, gh:w.gh}
            r[roleName] = value
            win.store.setGeometry(id, r.gx, r.gy, r.gw, r.gh, true)
        } else win.store.setOption(id, roleName, value)
        if (typeof win.store.clearPendingSave === "function") win.store.clearPendingSave()
        // Reflect the actual accepted geometry, including clamping or collision refusal.
        restore()
    }
    Component.onCompleted: restore()
    onModelValueChanged: if (!dirty) restore()
    onActiveFocusChanged: {
        if (activeFocus) {
            editingId = win.store.selectedWidget
            dirty = false
            restore()
            if (numeric) selectAll()
        } else finish()
    }
    onTextEdited: {
        editingId = win.store.selectedWidget
        dirty = true
        if (typeof win.store.markPendingSave === "function") win.store.markPendingSave()
    }
    onEditingFinished: finish()
    Keys.onEscapePressed: {
        dirty = false
        if (typeof win.store.clearPendingSave === "function") win.store.clearPendingSave()
        restore()
        if (numeric) selectAll()
    }
    Connections {
        target: win.store
        function onSelectedWidgetChanged() {
            editor.dirty = false
            editor.editingId = win.store.selectedWidget
            editor.restore()
        }
    }
}
