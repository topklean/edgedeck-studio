import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../design/Tokens.js" as Tokens
import "../../design" as Design

// Pure visual footer; the controller owns the draft lifecycle, identity and send.
Item {
    id: footer
    required property var page
    required property var controller
    function tr(key, params, fallbackText) {
        if (page && typeof page.tr === "function") return page.tr(key, params, fallbackText)
        return typeof fallbackText === "string" ? fallbackText : key
    }
    property alias editor: draft
    height: content.implicitHeight + 10
    Design.EdgeSurface {
        anchors.fill: parent
        radius: 0
        color: footer.page.shade("#121c2c", "panel")
        border.width: 0
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 1
        color: footer.page.shade("#40516a", "border")
    }
    ColumnLayout {
        id: content
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 5 }
        spacing: 4
        Text {
            Layout.fillWidth: true
            text: footer.controller.senderLogin ? (footer.controller.senderId ? "@" : footer.tr("twitch.composer.readOnlyPrefix", null, "Lecture seule · @")) + footer.controller.senderLogin + (footer.controller.channel ? " → #" + footer.controller.channel : "") : footer.tr("twitch.composer.accountHint", null, "Compte Twitch · Studio → Comptes")
            color: footer.page.shade("#63e6e2","accent")
            font.pixelSize: 12; font.bold: true; textFormat: Text.PlainText; elide: Text.ElideRight
        }
        RowLayout {
            Layout.fillWidth: true; visible: footer.controller.available && footer.controller.replyId.length > 0
            Text {
                Layout.fillWidth: true; Layout.minimumWidth: 0
                text: "↪ " + footer.controller.replySender + " : " + footer.controller.replyBody
                textFormat: Text.PlainText; elide: Text.ElideRight
                color: footer.page.shade("#b7a0ff","secondary"); font.pixelSize: 12
            }
            DeckButton {
                page: footer.page; objectName: "chatCancelReply"; text: "×"; Accessible.name: footer.tr("twitch.composer.cancelReply", null, "Annuler la réponse")
                Layout.preferredWidth: 32; Layout.preferredHeight: 28
                focusPolicy: Qt.NoFocus; enabled: !footer.controller.sending; onClicked: footer.controller.clearReply()
            }
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 4; visible: footer.controller.available
            TextField {
                id: draft
                objectName: "chatDraft"
                Accessible.name: footer.tr("twitch.composer.inputAccessible", null, "Message Twitch")
                Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.preferredHeight: 34
                placeholderText: footer.tr("twitch.composer.inputPlaceholder", null, "Écrire dans le chat…")
                placeholderTextColor: footer.page.shade("#8193ad","muted")
                color: footer.page.shade("#e2edf9","text"); font.pixelSize: 14
                selectionColor: footer.page.shade("#63e6e2","accent")
                selectedTextColor: footer.page.shade("#091019","bg")
                selectByMouse: true; persistentSelection: true
                readOnly: footer.controller.sending
                onActiveFocusChanged: if (activeFocus && footer.controller.available && !footer.controller.sending) footer.controller.keyboard = true
                Keys.onReturnPressed: event => { footer.controller.submit(); event.accepted = true }
                Keys.onEnterPressed: event => { footer.controller.submit(); event.accepted = true }
                Keys.onEscapePressed: event => { footer.controller.hideKeyboard(); event.accepted = true }
                background: Design.EdgeSurface {
                    radius: Tokens.compactRadius; color: footer.page.shade("#192437","surface")
                    border.width: 1
                    border.color: draft.activeFocus ? footer.page.shade("#63e6e2","accent") : footer.page.shade("#40516a","border")
                }
            }
            DeckIconButton {
                page: footer.page; objectName: "chatKeyboardToggle"; glyph: "keyboard"; text: footer.controller.keyboard ? footer.tr("twitch.composer.hideKeyboard", null, "Masquer le clavier") : footer.tr("twitch.composer.showKeyboard", null, "Afficher le clavier")
                Layout.preferredWidth: 38; Layout.preferredHeight: 34
                selectedMode: footer.controller.keyboard; focusPolicy: Qt.NoFocus
                enabled: !footer.controller.sending
                onClicked: { if (footer.controller.keyboard) footer.controller.hideKeyboard(); else { footer.controller.keyboard = true; draft.forceActiveFocus() } }
            }
            DeckIconButton {
                page: footer.page; objectName: "chatSend"; glyph: "send"; text: footer.tr("twitch.composer.send", null, "Envoyer le message")
                Layout.preferredWidth: 38; Layout.preferredHeight: 34
                selectedMode: enabled; focusPolicy: Qt.NoFocus
                enabled: footer.controller.available && !footer.controller.sending && footer.controller.validDraft
                onClicked: footer.controller.submit()
            }
        }
    }
}
