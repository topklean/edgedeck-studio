import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../design/Tokens.js" as Tokens
import "Deletion.js" as Deletion

Popup {
    id: box
    required property var store
    required property var theme
    property var i18n: null
    function tr(key, params, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    function localizedTitle(target) {
        if (!target) return ""
        if (!i18n || typeof i18n.t !== "function") return target.title || ""
        if (target.kind === "favorite") return tr("deletion.favoriteTitle", null, target.title)
        if (target.kind === "widgets") return tr("deletion.widgetsTitle", { count: target.count || (target.ids ? target.ids.length : 0) }, target.title)
        if (target.kind === "widget") return tr("deletion.widgetTitle", null, target.title)
        if (target.kind === "page") return tr("deletion.pageTitle", null, target.title)
        return target.title || ""
    }
    function localizedDetail(target) {
        if (!target) return ""
        if (!i18n || typeof i18n.t !== "function") return target.detail || ""
        if (target.kind === "favorite") return tr("deletion.favoriteDetail", { channel: target.id }, target.detail)
        if (target.kind === "widgets") return tr("deletion.widgetsDetail", { count: target.count || (target.ids ? target.ids.length : 0), page: target.pageName || "" }, target.detail)
        if (target.kind === "widget") return tr("deletion.widgetDetail", { label: target.label || "", page: target.pageName || "" }, target.detail)
        if (target.kind === "page") return i18n.tn("deletion.pageDetail", target.count || 0, { name: target.pageName || target.label || "" })
        return target.detail || ""
    }
    property real zoomFactor: 1
    property var pending: null
    property QtObject favoriteOwner: null
    property var customCallback: null
    readonly property real unit: Math.min(zoomFactor, Math.max(.5, ((parent ? parent.width : 436) - 16) / 420),
                                          Math.max(.5, ((parent ? parent.height : 296) - 16) / 280))
    parent: Overlay.overlay
    width: Math.round(420 * unit)
    padding: Math.round(18 * unit)
    modal: true
    focus: true
    dim: true
    closePolicy: Popup.CloseOnEscape
    property bool userMoved: false
    function recenter() {
        userMoved = false
        const cw = parent ? parent.width : 1280
        const ch = parent ? parent.height : 800
        const dw = width > 0 ? width : implicitWidth
        const dh = height > 0 ? height : implicitHeight
        x = Math.max(0, Math.round((cw - dw) / 2))
        y = Math.max(0, Math.round((ch - dh) / 2))
    }
    onAboutToShow: { recenter(); Qt.callLater(recenter) }
    onWidthChanged: if (visible && !userMoved) recenter()
    onHeightChanged: if (visible && !userMoved) recenter()
    Overlay.modal: Rectangle { color: "#99000000" }
    background: Rectangle {
        color: box.theme.panel
        radius: Tokens.cardRadius * box.unit
        border.color: box.theme.border
        MouseArea {
            anchors.fill: parent
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real startX: 0
            property real startY: 0
            property real origX: 0
            property real origY: 0
            onPressed: function(mouse) {
                if (!box.parent) return
                const pt = mapToItem(box.parent, mouse.x, mouse.y)
                startX = pt.x; startY = pt.y
                origX = box.x; origY = box.y
            }
            onPositionChanged: function(mouse) {
                if (!pressed || !box.parent) return
                const pt = mapToItem(box.parent, mouse.x, mouse.y)
                const maxX = Math.max(0, box.parent.width - box.width)
                const maxY = Math.max(0, box.parent.height - box.height)
                box.x = Math.max(0, Math.min(maxX, Math.round(origX + (pt.x - startX))))
                box.y = Math.max(0, Math.min(maxY, Math.round(origY + (pt.y - startY))))
                box.userMoved = true
            }
            onDoubleClicked: box.recenter()
        }
    }

    function request(kind, id, overview) {
        present(Deletion.capture(store, kind, id, !!overview), null, null)
    }
    function requestCustom(target, callback) {
        if (!target || typeof callback !== "function") return
        present(target, null, callback)
    }
    function favorite(owner, channel) {
        if (!owner || !owner.canRemoveFavorite(channel)) return
        present({kind:"favorite", id:channel, title:"Retirer ce favori ?",
                 detail:"Retirer « " + channel + " » des favoris Twitch ?"}, owner, null)
    }
    function present(target, owner, callback) {
        if (visible || pending || !target || !store.ready) return
        pending = target
        favoriteOwner = owner
        customCallback = callback || null
        skip.checked = false
        if (store.globalSettings.confirmDeletion === false) commit()
        else open()
    }
    function commit() {
        const target = pending
        const owner = favoriteOwner
        const cb = customCallback
        const remember = skip.checked
        pending = null
        favoriteOwner = null
        customCallback = null
        if (visible) close()
        if (!target || !store.ready) return
        if (typeof cb === "function") {
            cb()
            if (remember) store.setGlobal("confirmDeletion", false)
        } else if (target.kind === "favorite") {
            if (owner && owner.canRemoveFavorite(target.id))
                owner.removeFavorite(target.id, remember)
        } else if (Deletion.apply(store, target) && remember) {
            store.setGlobal("confirmDeletion", false)
        }
    }
    onOpened: cancelButton.forceActiveFocus()
    onClosed: {
        pending = null
        favoriteOwner = null
        customCallback = null
        skip.checked = false
    }

    component ActionButton: Button {
        id: action
        property bool destructive: false
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.preferredHeight: Tokens.studioTrackRowHeight * box.unit
        font.pixelSize: Math.round(15 * box.unit)
        contentItem: Text {
            text: action.text
            color: action.destructive ? (box.theme.dangerText || "#ffffff") : box.theme.text
            font: action.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: Tokens.buttonRadius * box.unit
            color: action.destructive ? (action.down ? (box.theme.dangerPressed || "#821b30") : (box.theme.danger || "#b42340"))
                                      : action.down ? box.theme.bg : box.theme.surface
            border.width: action.activeFocus ? 2 : 1
            border.color: action.activeFocus ? box.theme.accent : box.theme.border
        }
    }

    contentItem: ColumnLayout {
        spacing: 8 * box.unit
        Text {
            Layout.fillWidth: true
            text: box.localizedTitle(box.pending)
            textFormat: Text.PlainText
            color: box.theme.text
            font.bold: true
            font.pixelSize: Math.round(20 * box.unit)
        }
        Text {
            Layout.fillWidth: true
            text: box.localizedDetail(box.pending)
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.pixelSize: Math.round(15 * box.unit)
            color: box.theme.text
        }
        Text {
            visible: !!box.pending && box.pending.kind !== "favorite"
            text: box.tr("deletion.irreversible", null, "Cette action est irréversible.")
            color: box.theme.muted
            font.pixelSize: Math.round(14 * box.unit)
        }
        CheckBox {
            id: skip
            objectName: "skipDeletionConfirmation"
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.studioTrackRowHeight * box.unit
            text: box.tr("deletion.skipLabel", null, "Ne plus afficher")
            Accessible.description: box.tr("deletion.skipAccessible", null, "Désactiver les confirmations pour les pages, les widgets et les favoris.")
            indicator: Rectangle {
                width: Tokens.studioTrackIndicatorSize * box.unit
                height: width
                anchors.verticalCenter: parent.verticalCenter
                radius: 5 * box.unit
                color: skip.checked ? box.theme.accent : box.theme.bg
                border.color: skip.activeFocus ? box.theme.accent : box.theme.muted
                border.width: skip.activeFocus ? 2 : 1
                Text {
                    anchors.centerIn: parent
                    visible: skip.checked
                    text: "✓"
                    color: box.theme.bg
                    font.pixelSize: Math.round(17 * box.unit)
                }
            }
            contentItem: Text {
                leftPadding: 32 * box.unit
                wrapMode: Text.WordWrap
                text: skip.text + " " + box.tr("deletion.skipSuffix", null, "(pages, widgets, favoris)")
                color: box.theme.text
                font.pixelSize: Math.round(15 * box.unit)
                verticalAlignment: Text.AlignVCenter
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 10 * box.unit
            ActionButton {
                id: cancelButton
                objectName: "cancelDeletion"
                text: box.tr("deletion.cancel", null, "Annuler")
                onClicked: box.close()
            }
            ActionButton {
                objectName: "acceptDeletion"
                text: box.pending && box.pending.kind === "favorite"
                    ? box.tr("deletion.remove", null, "Retirer")
                    : box.tr("deletion.delete", null, "Supprimer")
                destructive: true
                onClicked: box.commit()
            }
        }
    }
}
