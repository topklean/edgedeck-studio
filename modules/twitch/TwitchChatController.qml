import QtQml
import QtQml.Models
import Quickshell
import Quickshell.Io

// Incoming messages only. The shell owns the account channel and its model.
QtObject {
    id: controller
    required property string selected
    required property string ownChatChannel
    required property bool activePage
    required property bool wantPlayback
    required property bool accountChanging
    required property var fallbackColor
    property string accountId: ""
    property string ownChatAccountId: ""
    property var i18n: null
    function tr(key, fallbackText) {
        if (typeof i18n !== "undefined" && i18n && typeof i18n.t === "function") return i18n.t(key, null, fallbackText)
        return fallbackText
    }

    property bool visited: false
    onActivePageChanged: if (activePage) visited = true
    Component.onCompleted: if (activePage) visited = true
    readonly property bool sameChatAccount: !accountId || !ownChatAccountId || accountId === ownChatAccountId
    readonly property bool ownChannel: sameChatAccount && selected.length > 0 && selected === ownChatChannel.toLowerCase()
    readonly property string desiredChat: (visited || activePage || wantPlayback) && !ownChannel && !accountChanging ? selected : ""
    readonly property string desiredKey: desiredChat ? (accountId + "|" + desiredChat) : ""
    property string chatFor: ""
    property string chatForKey: ""
    property string chatStatus: tr("twitch.chatCtrl.selectChannel", "Sélectionne une chaîne.")
    readonly property ListModel chatMessages: ListModel { id: messages }

    function changeChannel() {
        messages.clear()
        chatStatus = tr("shell.chatConnecting", "Connexion au chat…")
        chatFor = ""
        chatForKey = ""
        if (chatProc.running) chatProc.running = false
        chatSync.restart()
    }
    onDesiredKeyChanged: changeChannel()

    function reconcileChat() {
        if (chatProc.running && chatForKey !== desiredKey) { chatProc.running = false; chatSync.restart(); return }
        if (!chatProc.running && desiredChat && chatForKey !== desiredKey) {
            chatFor = desiredChat
            chatForKey = desiredKey
            messages.clear()
            chatStatus = tr("shell.chatConnecting", "Connexion au chat…")
            const cmd = ["python3", "-u", Quickshell.shellDir + "/backend/chat.py"]
            if (accountId) cmd.push("--account", accountId)
            cmd.push("--channel", chatFor)
            chatProc.command = cmd
            chatProc.running = true
        }
    }
    function acceptLine(line) {
        if (chatForKey !== desiredKey || !desiredChat) return
        try {
            const data = JSON.parse(line)
            if (data.type === "status") chatStatus = data.message
            else if (data.type === "message") {
                messages.append({
                    messageId: data.message_id || "", replySender: data.reply_sender || "",
                    sender: data.sender, body: data.body, stamp: data.stamp,
                    nameColor: data.color || fallbackColor,
                    fragmentsJson: JSON.stringify(data.fragments || []),
                    badgesJson: JSON.stringify(data.badges || [])
                })
                if (messages.count > 100) messages.remove(0)
            }
        } catch (e) { chatStatus = tr("twitch.chatCtrl.invalidMessage", "Message invalide.") }
    }
    function chatExited() {
        // A permanent failure must not trigger an automatic restart loop.
        if (chatForKey === desiredKey && desiredChat) chatStatus += tr("twitch.chatCtrl.stoppedSuffix", " • Chat arrêté")
        else { chatFor = ""; chatForKey = ""; chatSync.restart() }
    }
    readonly property Timer syncTimer: Timer {
        id: chatSync
        interval: 300
        onTriggered: controller.reconcileChat()
    }
    readonly property Process worker: Process {
        id: chatProc
        stdout: SplitParser { onRead: line => controller.acceptLine(line) }
        onExited: controller.chatExited()
    }
}
