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
    property var coreDaemon: null
    readonly property bool useCoreChat: !!(coreDaemon && coreDaemon.ready && Quickshell.env("EDGE_LEGACY_CHAT") !== "1")
    onUseCoreChatChanged: {
        if (useCoreChat) {
            if (chatProc.running) chatProc.running = false
            chatForKey = ""
            chatSync.restart()
        }
    }
    property var i18n: null
    function tr(key, fallbackText) {
        if (typeof i18n !== "undefined" && i18n && typeof i18n.t === "function") return i18n.t(key, null, fallbackText)
        return fallbackText
    }

    property bool visited: false
    onActivePageChanged: if (activePage) visited = true
    Component.onCompleted: {
        if (activePage) visited = true
        if (desiredChat) chatSync.restart()
    }
    readonly property bool sameChatAccount: !accountId || !ownChatAccountId || accountId === ownChatAccountId
    readonly property bool ownChannel: sameChatAccount && selected.length > 0 && selected === ownChatChannel.toLowerCase()
    readonly property string desiredChat: (visited || activePage || wantPlayback) && !ownChannel && !accountChanging ? selected : ""
    readonly property string desiredKey: desiredChat ? (accountId + "|" + desiredChat) : ""
    property string chatFor: ""
    property string chatForKey: ""
    property string chatStatus: tr("twitch.chatCtrl.selectChannel", "Sélectionne une chaîne.")
    property var pinnedMessage: null
    readonly property ListModel chatMessages: ListModel { id: messages }

    function pinMessage(sender, body, systemMessage, noticeColor, isAnnouncement) {
        const s = String(sender || "").trim()
        const b = String(body || "").trim()
        const sys = String(systemMessage || "").trim()
        if (!s && !b && !sys) return
        pinnedMessage = {
            sender: s,
            body: b,
            systemMessage: sys,
            noticeColor: String(noticeColor || ""),
            announcement: isAnnouncement === true
        }
    }
    function clearPinnedMessage() { pinnedMessage = null }

    function changeChannel() {
        const prev = chatFor
        messages.clear()
        pinnedMessage = null
        chatStatus = tr("shell.chatConnecting", "Connexion au chat…")
        chatFor = ""
        chatForKey = ""
        if (typeof useCoreChat !== "undefined" && useCoreChat && prev && prev.toLowerCase() !== desiredChat.toLowerCase()) {
            coreDaemon.rpcCall("twitch.chat.disconnect", { channel: prev }, function() {})
        }
        if (chatProc.running) chatProc.running = false
        chatSync.restart()
    }
    onDesiredKeyChanged: changeChannel()
    Component.onDestruction: {
        if (useCoreChat && chatFor && coreDaemon) {
            coreDaemon.rpcCall("twitch.chat.disconnect", { channel: chatFor }, function() {})
        }
    }

    function reconcileChat() {
        if (typeof useCoreChat !== "undefined" && useCoreChat) {
            if (chatProc.running) chatProc.running = false
            if (desiredChat && chatForKey !== desiredKey) {
                const prev = chatFor
                chatFor = desiredChat
                chatForKey = desiredKey
                messages.clear()
                chatStatus = tr("shell.chatConnecting", "Connexion au chat…")
                if (prev && prev.toLowerCase() !== chatFor.toLowerCase()) {
                    coreDaemon.rpcCall("twitch.chat.disconnect", { channel: prev }, function() {})
                }
                const targetCh = chatFor
                coreDaemon.rpcCall("twitch.chat.connect", { channel: targetCh, accountId: accountId || "" }, function(r) {
                    if (controller.chatFor !== targetCh) return
                    const res = r && r.result ? r.result : r
                    if (res && res.ok && res.connected) chatStatus = "#" + targetCh
                })
            }
            return
        }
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
                    noticeType: data.notice_type || "",
                    systemMessage: data.system_message || "",
                    noticeColor: data.notice_color || "",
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
    readonly property Connections coreChatConn: Connections {
        target: controller.coreDaemon
        enabled: controller.useCoreChat
        function onCoreEvent(ev, data) {
            if (!data) return
            if (ev === "twitch.chat.status") {
                if (!controller.chatFor) return
                if (data.connected === true && !data.lastError) {
                    controller.chatStatus = "#" + controller.chatFor
                } else if (data.lastError) {
                    controller.chatStatus = "#" + controller.chatFor + " • " + String(data.lastError)
                } else {
                    controller.chatStatus = controller.tr("shell.chatConnecting", "Connexion au chat…")
                }
                return
            }
            if (ev !== "twitch.chat.message") return
            if (!controller.chatFor || String(data.channel || "").toLowerCase() !== controller.chatFor.toLowerCase()) return
            const tsVal = Number(data.ts)
            const msgDate = (Number.isFinite(tsVal) && tsVal > 1000000000000) ? new Date(tsVal) : new Date()
            const hh = String(msgDate.getHours()).padStart(2, "0")
            const mm = String(msgDate.getMinutes()).padStart(2, "0")
            const noticeType = String(data.noticeType || "")
            const systemMessage = String(data.systemMessage || "")
            const noticeColor = String(data.noticeColor || "")
            messages.append({
                messageId: String(data.messageId || ""),
                replySender: String(data.replySender || ""),
                sender: String(data.user || (noticeType ? "" : "viewer")),
                body: String(data.text || ""),
                stamp: hh + ":" + mm,
                nameColor: String(data.color || controller.fallbackColor),
                noticeType: noticeType,
                systemMessage: systemMessage,
                noticeColor: noticeColor,
                fragmentsJson: JSON.stringify(Array.isArray(data.fragments) ? data.fragments : []),
                badgesJson: JSON.stringify(Array.isArray(data.badges) ? data.badges : [])
            })
            if (messages.count > 100) messages.remove(0)
            if (noticeType === "announcement" && data.historical !== true) {
                controller.pinMessage(data.user || "", data.text || "", systemMessage, noticeColor, true)
            }
        }
    }
    readonly property Process worker: Process {
        id: chatProc
        stdout: SplitParser { onRead: line => controller.acceptLine(line) }
        onExited: controller.chatExited()
    }
}
