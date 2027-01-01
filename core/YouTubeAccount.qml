import Quickshell
import Quickshell.Io
import QtQuick

Item {
    id: ytAccount
    visible: false
    property var i18n: null
    function tr(key, fallbackText) {
        if (typeof i18n !== "undefined" && i18n && typeof i18n.t === "function") return i18n.t(key, null, fallbackText)
        return fallbackText
    }
    property var info: ({
        configured: false,
        client_id_hint: "",
        has_secret: false,
        auth_method: "browser",
        connected: false,
        has_token: false,
        channel_id: "",
        title: "",
        handle: "",
        read: false,
        write: false,
        message: tr("youtubeAccount.checking", "Vérification du compte YouTube…"),
        accounts: []
    })
    property var accounts: []
    readonly property int accountCount: accounts ? accounts.length : 0
    property string operation: ""
    property string targetAccountId: ""
    property bool changing: false
    property bool gotResult: false
    property string authUrl: ""
    property string deviceCode: ""
    property string verificationUrl: ""
    property string feedback: ""
    property int revision: 0
    property var pendingPayload: null
    signal authUrlReady(string url)
    readonly property bool busy: operation !== ""
    readonly property bool authorizing: operation === "authorize" || operation === "add" || operation === "authorize-device" || operation === "add-device"
    readonly property bool deviceFlowActive: operation === "authorize-device" || operation === "add-device" || (authorizing && info && info.auth_method === "device")
    readonly property bool canWrite: !changing && info.connected === true && info.write === true && info.channel_id.length > 0

    function accountById(id) {
        if (typeof id !== "string" || !id || !Array.isArray(accounts)) return null
        for (let i = 0; i < accounts.length; ++i) {
            if (accounts[i] && accounts[i].channel_id === id) return accounts[i]
        }
        return null
    }

    function effectiveAccountId(requestedId) {
        if (typeof requestedId === "string" && requestedId.length > 0) {
            return accountById(requestedId) ? requestedId : ""
        }
        if (Array.isArray(accounts) && accounts.length === 1 && accounts[0] && accounts[0].channel_id) {
            return accounts[0].channel_id
        }
        return ""
    }

    function effectiveAccount(requestedId) {
        const id = effectiveAccountId(requestedId)
        return id ? accountById(id) : null
    }

    function updateInfo(data) {
        let nextAccounts = []
        if (data && Array.isArray(data.accounts)) {
            nextAccounts = data.accounts.filter(item => item && typeof item === "object" && typeof item.channel_id === "string" && item.channel_id.length > 0)
        } else if (data && data.connected === true && typeof data.channel_id === "string" && data.channel_id.length > 0) {
            nextAccounts = [{
                channel_id: data.channel_id,
                title: data.title || "",
                handle: data.handle || "",
                connected: true,
                has_token: data.has_token !== false,
                read: data.read === true,
                write: data.write === true,
                message: data.message || ""
            }]
        }
        const prevSig = JSON.stringify(typeof accounts !== "undefined" && accounts ? accounts : [])
        const nextSig = JSON.stringify(nextAccounts)
        if (info.channel_id !== data.channel_id || info.connected !== data.connected || info.configured !== data.configured || info.write !== data.write || prevSig !== nextSig) {
            revision++
        }
        accounts = nextAccounts
        info = data
        if (typeof data.feedback === "string" && data.feedback.length > 0) {
            feedback = data.feedback
        }
    }

    function start(mode, arg) {
        if (busy) return
        if (mode !== "status" && mode !== "save-config" && mode !== "import-config" && mode !== "clear-config" && mode !== "authorize" && mode !== "add" && mode !== "authorize-device" && mode !== "add-device" && mode !== "disconnect") return
        const isConfigOp = (mode === "save-config" || mode === "import-config" || mode === "clear-config")
        const target = !isConfigOp && typeof arg === "string" && /^[A-Za-z0-9_-]{4,64}$/.test(arg) ? arg : ""
        pendingPayload = ((mode === "save-config" || mode === "import-config") && arg && typeof arg === "object") ? arg : null
        if (mode !== "status") {
            changing = true
            revision++
            feedback = ""
            authUrl = ""
            deviceCode = ""
            verificationUrl = ""
            targetAccountId = target
        } else {
            targetAccountId = ""
        }
        operation = mode
        gotResult = false
        worker.stdinEnabled = (mode === "save-config" || mode === "import-config")
        const args = ["python3", "-u", Quickshell.shellDir + "/backend/youtube_account.py", mode]
        if (target && (mode === "authorize" || mode === "authorize-device" || mode === "disconnect")) args.push(target)
        worker.command = args
        worker.running = true
    }

    function refresh() { if (!busy) start("status") }

    function saveConfig(clientId, clientSecret, keepSecret, authMethod, keepClientId) {
        start("save-config", {
            client_id: String(clientId || ""),
            client_secret: String(clientSecret || ""),
            keep_secret: keepSecret === true,
            keep_client_id: keepClientId === true,
            auth_method: authMethod === "device" ? "device" : "browser"
        })
    }

    function importConfigFile(filePath, authMethod) {
        start("import-config", {
            path: String(filePath || ""),
            auth_method: authMethod === "device" ? "device" : "browser"
        })
    }

    function clearConfig() {
        start("clear-config")
    }

    function cancel() {
        if (authorizing) {
            feedback = tr("youtubeAccount.authCancelled", "Autorisation YouTube annulée. Vérification des comptes…")
            worker.running = false
        }
    }

    function receive(data) {
        if (!data || typeof data !== "object") return
        if (data.type === "auth_url" && authorizing && typeof data.url === "string" && data.url.indexOf("https://accounts.google.com/") === 0) {
            authUrl = data.url
            authUrlReady(data.url)
        } else if (data.type === "device" && authorizing && typeof data.code === "string" && /^[A-Z0-9-]{4,32}$/i.test(data.code)) {
            deviceCode = data.code
            verificationUrl = (typeof data.url === "string" && data.url.indexOf("https://") === 0) ? data.url : "https://www.google.com/device"
        } else if (data.type === "account" && typeof data.connected === "boolean") {
            updateInfo(data)
            gotResult = true
        } else if (data.type === "error" && typeof data.message === "string") {
            feedback = data.message
        }
    }

    function finish() {
        const was = operation
        operation = ""
        authUrl = ""
        deviceCode = ""
        verificationUrl = ""
        targetAccountId = ""
        pendingPayload = null
        worker.stdinEnabled = false
        if (was !== "status") {
            if (!gotResult && !feedback) feedback = tr("youtubeAccount.opUnconfirmed", "Opération YouTube non confirmée.")
            start("status")
        } else {
            if (!gotResult) {
                updateInfo({
                    configured: false,
                    client_id_hint: "",
                    has_secret: false,
                    auth_method: "browser",
                    connected: false,
                    has_token: false,
                    channel_id: "",
                    title: "",
                    handle: "",
                    read: false,
                    write: false,
                    message: tr("youtubeAccount.identityUnverifiable", "Identité YouTube non vérifiable. Réessayer."),
                    accounts: []
                })
            }
            changing = false
        }
    }

    Process {
        id: worker
        onStarted: {
            if ((ytAccount.operation === "save-config" || ytAccount.operation === "import-config") && ytAccount.pendingPayload) {
                write(JSON.stringify(ytAccount.pendingPayload) + "\n")
                ytAccount.pendingPayload = null
            }
        }
        stdout: SplitParser { onRead: line => { try { ytAccount.receive(JSON.parse(line)) } catch (e) {} } }
        stderr: SplitParser { onRead: line => {
            const msg = String(line || "").trim()
            if (msg && !ytAccount.feedback) ytAccount.feedback = msg
        } }
        onExited: (code, status) => Qt.callLater(ytAccount.finish)
    }

    Timer { interval: 300000; repeat: true; running: true; onTriggered: ytAccount.refresh() }
    Component.onCompleted: refresh()
}
