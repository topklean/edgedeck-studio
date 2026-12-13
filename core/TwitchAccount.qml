import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: account
    visible: false
    property var info: ({configured:false, connected:false, has_token:false, login:"", user_id:"", read:false, write:false, follows:false, message:"Vérification du compte…"})
    property string operation: ""
    property bool changing: false
    property bool gotResult: false
    property string deviceCode: ""
    property string feedback: ""
    property int revision: 0
    readonly property bool busy: operation !== ""
    readonly property bool canWrite: !changing && info.connected === true && info.write === true && info.user_id.length > 0
    function updateInfo(data) {
        if (info.user_id !== data.user_id || info.connected !== data.connected || info.write !== data.write) revision++
        info = data
    }
    function start(mode) {
        if (busy) return
        if (mode !== "status" && mode !== "authorize" && mode !== "disconnect") return
        if (mode !== "status") {
            changing = true; revision++; feedback = ""; deviceCode = ""
        }
        operation = mode; gotResult = false
        worker.command = ["python3", "-u", Quickshell.shellDir + "/backend/twitch_account.py", mode]
        // Stop both chat workers before acquiring their lifetime locks.
        worker.running = true
    }
    function refresh() { if (!busy) start("status") }
    function cancel() {
        if (operation === "authorize") { feedback = "Autorisation annulée. Vérification du compte…"; worker.running = false }
    }
    function receive(data) {
        if (data.type === "device" && operation === "authorize" && typeof data.code === "string" && /^[A-Z0-9-]{4,32}$/i.test(data.code)) {
            deviceCode = data.code
        } else if (data.type === "account" && typeof data.login === "string" && typeof data.user_id === "string" && typeof data.connected === "boolean") {
            updateInfo(data); gotResult = true
        } else if (data.type === "error" && typeof data.message === "string") {
            feedback = data.message
        }
    }
    function finish() {
        const was = operation
        operation = ""; deviceCode = ""
        if (was !== "status") {
            if (!gotResult && !feedback) feedback = "Opération non confirmée."
            // Verify disk state even on cancellation (which may race with commit).
            start("status")
        } else {
            if (!gotResult) updateInfo({configured:false, connected:false, has_token:false, login:"", user_id:"", read:false, write:false, follows:false, message:"Identité non vérifiable. Réessayer."})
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
