import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: obsAccount
    visible: false
    property var i18n: null
    function tr(key, fallbackText) {
        if (i18n && typeof i18n.t === "function") return i18n.t(key, null, fallbackText)
        return fallbackText
    }
    property var info: ({configured:false, host:"127.0.0.1", port:4455, has_password:false, auto_reconnect:true, reconnect_attempts:5, message:tr("obsAccount.checking", "Vérification OBS WebSocket…")})
    property string operation: ""
    property bool gotResult: false
    property string feedback: ""
    property bool testOk: false
    property string testMessage: ""
    property var pendingPayload: null
    readonly property bool busy: operation !== ""

    function start(mode, payload) {
        if (busy) return
        if (mode !== "status" && mode !== "save" && mode !== "clear" && mode !== "test") return
        operation = mode
        gotResult = false
        pendingPayload = mode === "save" ? (payload || {}) : null
        if (mode !== "status") feedback = ""
        if (mode === "test") { testOk = false; testMessage = tr("obsAccount.testing", "Test de connexion OBS WebSocket…") }
        worker.stdinEnabled = (mode === "save")
        worker.command = ["python3", "-u", Quickshell.shellDir + "/backend/obs_config.py", mode]
        worker.running = true
    }

    function refresh() { if (!busy) start("status") }

    function save(host, port, password, keepPassword, autoReconnect, reconnectAttempts) {
        start("save", {
            host: String(host || ""),
            port: String(port || ""),
            password: String(password || ""),
            keep_password: keepPassword === true,
            auto_reconnect: autoReconnect !== false,
            reconnect_attempts: reconnectAttempts === undefined || reconnectAttempts === null ? 5 : reconnectAttempts
        })
    }

    function clear() { start("clear") }
    function testConnection() { start("test") }

    function receive(data) {
        if (!data || typeof data !== "object") return
        if (data.type === "obs_config" && typeof data.configured === "boolean") {
            info = data
            gotResult = true
            if (operation === "save") feedback = tr("obsAccount.saved", "Configuration OBS enregistrée (chmod 600).")
            else if (operation === "clear") feedback = data.message || tr("obsAccount.cleared", "Configuration OBS effacée.")
        } else if (data.type === "obs_test" && typeof data.ok === "boolean" && typeof data.message === "string") {
            testOk = data.ok
            testMessage = data.message
            gotResult = true
        } else if (data.type === "error" && typeof data.message === "string") {
            feedback = data.message
            gotResult = true
        }
    }

    function finish() {
        const was = operation
        operation = ""
        pendingPayload = null
        if (!gotResult) {
            if (was === "test") { testOk = false; testMessage = tr("obsAccount.testUnconfirmed", "Test OBS non confirmé.") }
            else if (was !== "status") feedback = tr("obsAccount.opUnconfirmed", "Opération OBS non confirmée.")
        }
    }

    Process {
        id: worker
        onStarted: {
            if (obsAccount.operation === "save" && obsAccount.pendingPayload) {
                write(JSON.stringify(obsAccount.pendingPayload) + "\n")
                obsAccount.pendingPayload = null
            }
        }
        stdout: SplitParser { onRead: line => { try { obsAccount.receive(JSON.parse(line)) } catch (e) {} } }
        onExited: (code, status) => Qt.callLater(obsAccount.finish)
    }

    Component.onCompleted: refresh()
}
