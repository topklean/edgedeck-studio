import Quickshell
import Quickshell.Io
import QtQuick
import "ChatDraft.js" as Draft

Item {
    id: composer
    required property var page
    readonly property string channel: page.chatChannel
    readonly property var account: page.twitchAccount
    readonly property var activeAccount: page.resolvedAccount !== undefined ? page.resolvedAccount : (account ? account.info : null)
    readonly property int accountRevision: account ? account.revision : 0
    readonly property string senderId: account && !account.changing && activeAccount && activeAccount.connected === true && activeAccount.write === true && activeAccount.user_id ? activeAccount.user_id : ""
    readonly property string senderLogin: account && !account.changing && activeAccount && activeAccount.connected === true ? (activeAccount.login || "") : ""
    readonly property bool available: senderId.length > 0 && page.activePage && page.chatVisible && channel.length > 0 && !(page.navigation && page.navigation.inOverview)
    property string replyId: ""
    property string replySender: ""
    property string replyBody: ""
    property string feedback: ""
    property bool sending: false
    property bool gotResult: false
    property var request: null
    property int contextRevision: 0
    property bool keyboard: false
    readonly property bool keyboardVisible: keyboardOverlay.visible
    property bool capitals: false
    property bool symbols: false
    readonly property int count: draft ? Array.from(draft.text).length : 0
    readonly property bool validDraft: !!draft && count > 0 && count <= 500 && draft.text.trim().length > 0 && !/[\x00-\x1f\x7f]/.test(draft.text)
    function hideKeyboard() {
        keyboard = false
        if (draft) draft.focus = false
    }
    function insertReaction(text) {
        insertText((draft.text.length && !/\s$/.test(draft.text.slice(0,draft.selectionStart)) ? " " : "") + text + " ")
    }
    function tr(key, fallbackText) {
        if (typeof page !== "undefined" && page && typeof page.tr === "function") return page.tr(key, null, fallbackText)
        return fallbackText
    }
    function clearReply() { replyId = ""; replySender = ""; replyBody = "" }
    function openFor(id, sender, body, reaction) {
        if (!available || sending) return
        replyId = id; replySender = sender; replyBody = body
        feedback = reaction ? tr("twitch.composer.pickReaction", "Choisis une réaction, puis envoie la réponse.") : ""
        keyboard = true
        draft.forceActiveFocus()
    }
    function insertText(text) {
        if (!available || sending) return
        const start = draft.selectionStart, end = draft.selectionEnd
        draft.remove(start, end)
        draft.insert(start, text)
        draft.cursorPosition = start + text.length
        draft.forceActiveFocus()
    }
    function erase() {
        if (!available || sending) return
        Draft.erase(draft)
        draft.forceActiveFocus()
    }
    function submit() {
        if (!available || sending || !validDraft) return
        request = { channel: channel, message: draft.text.trim(), reply: replyId, revision: contextRevision, expected_user_id: senderId }
        feedback = tr("twitch.composer.sending", "Envoi en cours…"); sending = true; gotResult = false
        senderProc.running = true
    }
    function acceptResult(data) {
        gotResult = true
        if (request && request.revision === contextRevision && request.channel === channel) {
            feedback = data.message
            if (data.ok === true) { draft.text = ""; clearReply() }
        }
    }
    function resetContext() {
        contextRevision++
        hideKeyboard()
        capitals = false; symbols = false
        if (draft) draft.text = ""
        clearReply(); feedback = ""
    }
    onChannelChanged: resetContext()
    onAccountRevisionChanged: resetContext()
    onSenderIdChanged: resetContext()
    onAvailableChanged: if (!available) hideKeyboard()
    Process {
        id: senderProc
        command: ["python3", "-u", Quickshell.shellDir + "/backend/chat_send.py"]
        stdinEnabled: true
        onStarted: write(JSON.stringify(composer.request) + "\n")
        stdout: SplitParser {
            onRead: line => {
                try {
                    const data = JSON.parse(line)
                    if (typeof data.ok === "boolean" && typeof data.message === "string") composer.acceptResult(data)
                } catch (e) { /* No content logged. */ }
            }
        }
        onExited: (code, status) => {
            Qt.callLater(function() {
                if (!composer.gotResult && composer.request && composer.request.revision === composer.contextRevision)
                    composer.feedback = composer.tr("twitch.composer.sendUnconfirmed", "Envoi non confirmé : vérifier le chat avant de réessayer.")
                composer.sending = false; composer.request = null
            })
        }
    }
    height: bar.height
    property alias draft: bar.editor
    ChatComposerBar {
        id: bar
        page: composer.page; controller: composer
        anchors { left: parent.left; right: parent.right; top: parent.top }
    }
    // Reparent only the visual keyboard to the widget canvas. The editor,
    // draft, identity, and worker remain in the chat footer.
    VirtualKeyboardOverlay {
        id: keyboardOverlay
        parent: composer.page
        page: composer.page
        controller: composer
        width: composer.page.videoPaneWidth
        anchors { left: parent.left; bottom: parent.bottom }
        z: 6.5
        visible: composer.available && composer.keyboard && width > 0 && height > 0
    }
}
