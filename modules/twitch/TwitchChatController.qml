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

    property bool visited: false
    onActivePageChanged: if (activePage) visited = true
    Component.onCompleted: if (activePage) visited = true
    readonly property bool ownChannel: selected.length > 0 && selected === ownChatChannel.toLowerCase()
    readonly property string desiredChat: (visited || activePage || wantPlayback) && !ownChannel && !accountChanging ? selected : ""
    property string chatFor: ""
    property string chatStatus: "Sélectionne une chaîne."
    readonly property ListModel chatMessages: ListModel { id: messages }

    function changeChannel() {
        messages.clear()
        chatStatus = "Connexion au chat…"
        chatFor = ""
        if (chatProc.running) chatProc.running = false
        chatSync.restart()
    }
    onDesiredChatChanged: changeChannel()

    function reconcileChat() {
        if (chatProc.running && chatFor !== desiredChat) { chatProc.running = false; chatSync.restart(); return }
        if (!chatProc.running && desiredChat && chatFor !== desiredChat) {
            chatFor = desiredChat
            messages.clear()
            chatStatus = "Connexion au chat…"
            chatProc.command = ["python3", "-u", Quickshell.shellDir + "/backend/chat.py", "--channel", chatFor]
            chatProc.running = true
        }
    }
    function acceptLine(line) {
        if (chatFor !== desiredChat || !desiredChat) return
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
        } catch (e) { chatStatus = "Message invalide." }
    }
    function chatExited() {
        // A permanent failure must not trigger an automatic restart loop.
        if (chatFor === desiredChat && desiredChat) chatStatus += " • Chat arrêté"
        else { chatFor = ""; chatSync.restart() }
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
