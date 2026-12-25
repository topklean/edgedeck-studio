import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: account
    visible: false
    property var info: ({configured:false, connected:false, has_token:false, login:"", user_id:"", read:false, write:false, follows:false, message:"Vérification du compte…", accounts:[]})
    property var accounts: []
    readonly property int accountCount: accounts ? accounts.length : 0
    property string operation: ""
    property string targetAccountId: ""
    property bool changing: false
    property bool gotResult: false
    property string deviceCode: ""
    property string feedback: ""
    property int revision: 0
    readonly property bool busy: operation !== ""
    readonly property bool canWrite: !changing && info.connected === true && info.write === true && info.user_id.length > 0

    function normalizeAccounts(data) {
        if (data && Array.isArray(data.accounts)) {
            return data.accounts.filter(item => item && typeof item === "object" && typeof item.user_id === "string" && item.user_id.length > 0)
        }
        if (data && data.connected === true && typeof data.user_id === "string" && data.user_id.length > 0) {
            return [{
                user_id: data.user_id,
                login: data.login || "",
                connected: true,
                has_token: data.has_token !== false,
                read: data.read === true,
                write: data.write === true,
                follows: data.follows === true,
                message: data.message || ""
            }]
        }
        return []
    }
    function accountById(id) {
        if (typeof id !== "string" || !id || !Array.isArray(accounts)) return null
        for (let i = 0; i < accounts.length; ++i) {
            if (accounts[i] && accounts[i].user_id === id) return accounts[i]
        }
        return null
    }
    function effectiveAccountId(requestedId) {
        if (typeof requestedId === "string" && requestedId.length > 0) {
            return accountById(requestedId) ? requestedId : ""
        }
        if (Array.isArray(accounts) && accounts.length === 1 && accounts[0] && accounts[0].user_id) {
            return accounts[0].user_id
        }
        return ""
    }
    function effectiveAccount(requestedId) {
        const id = effectiveAccountId(requestedId)
        return id ? accountById(id) : null
    }
    function canWriteFor(requestedId) {
        if (changing) return false
        const acct = effectiveAccount(requestedId)
        return !!acct && acct.connected === true && acct.write === true && acct.user_id.length > 0
    }
    function canFollowsFor(requestedId) {
        if (changing) return false
        const acct = effectiveAccount(requestedId)
        return !!acct && acct.connected === true && acct.follows === true && acct.user_id.length > 0
    }
    function updateInfo(data) {
        let nextAccounts = []
        if (data && Array.isArray(data.accounts)) {
            nextAccounts = data.accounts.filter(item => item && typeof item === "object" && typeof item.user_id === "string" && item.user_id.length > 0)
        } else if (data && data.connected === true && typeof data.user_id === "string" && data.user_id.length > 0) {
            nextAccounts = [{
                user_id: data.user_id,
                login: data.login || "",
                connected: true,
                has_token: data.has_token !== false,
                read: data.read === true,
                write: data.write === true,
                follows: data.follows === true,
                message: data.message || ""
            }]
        }
        const prevSig = JSON.stringify(typeof accounts !== "undefined" && accounts ? accounts : [])
        const nextSig = JSON.stringify(nextAccounts)
        if (info.user_id !== data.user_id || info.connected !== data.connected || info.write !== data.write || info.follows !== data.follows || prevSig !== nextSig) revision++
        accounts = nextAccounts
        info = data
    }
    function start(mode, accountId) {
        if (busy) return
        if (mode !== "status" && mode !== "authorize" && mode !== "add" && mode !== "disconnect") return
        const target = typeof accountId === "string" && /^[0-9]{1,32}$/.test(accountId) ? accountId : ""
        if (mode !== "status") {
            changing = true; revision++; feedback = ""; deviceCode = ""; targetAccountId = target
        } else {
            targetAccountId = ""
        }
        operation = mode; gotResult = false
        const args = ["python3", "-u", Quickshell.shellDir + "/backend/twitch_account.py", mode]
        if (target && (mode === "authorize" || mode === "disconnect")) args.push(target)
        worker.command = args
        // Stop chat workers before acquiring their lifetime locks.
        worker.running = true
    }
    function refresh() { if (!busy) start("status") }
    function cancel() {
        if (operation === "authorize" || operation === "add") { feedback = "Autorisation annulée. Vérification des comptes…"; worker.running = false }
    }
    function receive(data) {
        if (data.type === "device" && (operation === "authorize" || operation === "add") && typeof data.code === "string" && /^[A-Z0-9-]{4,32}$/i.test(data.code)) {
            deviceCode = data.code
        } else if (data.type === "account" && typeof data.login === "string" && typeof data.user_id === "string" && typeof data.connected === "boolean") {
            updateInfo(data); gotResult = true
        } else if (data.type === "error" && typeof data.message === "string") {
            feedback = data.message
        }
    }
    function finish() {
        const was = operation
        operation = ""; deviceCode = ""; targetAccountId = ""
        if (was !== "status") {
            if (!gotResult && !feedback) feedback = "Opération non confirmée."
            // Verify disk state even on cancellation (which may race with commit).
            start("status")
        } else {
            if (!gotResult) updateInfo({configured:false, connected:false, has_token:false, login:"", user_id:"", read:false, write:false, follows:false, message:"Identité non vérifiable. Réessayer.", accounts:[]})
            changing = false
        }
    }
    Process {
        id: worker
        stdout: SplitParser { onRead: line => { try { account.receive(JSON.parse(line)) } catch (e) {} } }
        onExited: (code, status) => Qt.callLater(account.finish)
    }
    Timer { interval: 300000; repeat: true; running: true; onTriggered: account.refresh() }
    Component.onCompleted: refresh()
}
